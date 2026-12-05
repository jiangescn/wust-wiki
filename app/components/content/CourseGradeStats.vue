<script setup lang="ts">
import { useSessionStorage } from '@vueuse/core'
import type { AcademicView } from '~/types/academic'
import type { CourseGradeEntry, CourseGradeProof, CourseGradeSemester, CourseGradeStatsValue, CourseGradeTarget } from '~/types/course-grade-stats'

type Lookup = { course: CourseGradeTarget; term: string }
type Challenge = Lookup & { challengeId: string }
type DirectoryState = { keyword: string; term: string; searching: boolean; error: string; courses?: CourseGradeTarget[] }
type GradeRequest =
  | { action: 'directory'; keyword: string }
  | ({ action: 'challenge'; term: string } & CourseGradeTarget)
  | { action: 'query'; challengeId: string; proof: CourseGradeProof }

const tabs = [{ label: '搜索课程', value: 'search' }, { label: '我的课程', value: 'mine' }]
const apiUrl = useRuntimeConfig().public.scheduleApiBase.replace(/\/$/, '') + '/api/course-grade-stats'
const tab = ref<'search' | 'mine'>('search')
const directory = reactive<DirectoryState>({ keyword: '', term: '', searching: false, error: '' })
const personalStatsTerm = ref('')
const statsTerm = computed({
  get: () => tab.value === 'mine' ? personalStatsTerm.value : directory.term,
  set: term => {
    if (tab.value === 'mine') personalStatsTerm.value = term
    else directory.term = term
  },
})
const semesters = shallowRef<CourseGradeSemester[]>()
const historyTerms = shallowRef<string[]>([])
const enteredMine = ref(false)
const lookupError = shallowRef<{ id: string; message: string }>()
const pending = shallowRef<Lookup>()
const challenge = shallowRef<Challenge>()
const verifying = ref(false)
const frame = ref<HTMLIFrameElement>()
const parentOrigin = ref('')
const frameOrigin = ref('')
const cache = useSessionStorage<Record<string, CourseGradeStatsValue>>('wust-wiki:course-grade-stats:v1', {}, { initOnMounted: true, writeDefaults: false })
const date = new Date(Date.now() + 8 * 3_600_000)
const year = date.getUTCFullYear() - (date.getUTCMonth() < 8 ? 1 : 0)
const terms = Array.from({ length: 12 }, (_, index) => year - index).flatMap(start => [`${start}-${start + 1}-2`, `${start}-${start + 1}-1`])
const statsTerms = computed(() => tab.value === 'mine'
  ? [...new Set([...terms, ...(semesters.value ?? []).map(semester => semester.term).filter(Boolean), ...historyTerms.value])].sort().reverse()
  : terms)
const searchRows = computed(() => directory.courses && tableRows(directory.courses, directory.term))
const personalTables = computed(() => (semesters.value ?? [])
  .filter(semester => semester.rows.length)
  .sort((left, right) => right.term.localeCompare(left.term))
  .map(semester => ({
    term: semester.term,
    rows: tableRows(semester.rows, personalStatsTerm.value, semester.statsTerm === personalStatsTerm.value),
  })))
const activeId = computed(() => {
  const target = pending.value ?? challenge.value
  return target ? key(target.course, target.term) : undefined
})
const frameUrl = computed(() => challenge.value && parentOrigin.value
  ? `${apiUrl}?${new URLSearchParams({ parent: parentOrigin.value, challenge: challenge.value.challengeId })}`
  : undefined)
const sandbox = computed(() => frameOrigin.value && frameOrigin.value !== parentOrigin.value ? 'allow-scripts allow-same-origin' : 'allow-scripts')
const verificationOpen = computed({ get: () => !!challenge.value && !verifying.value, set: open => { if (!open) cancelLookup() } })
let directoryRequest: AbortController | undefined
let frameTimer: ReturnType<typeof setTimeout> | undefined

function key(course: CourseGradeTarget, term: string) {
  return JSON.stringify([course.teacherName, course.courseName, term])
}

function labelTerm(value: string) {
  return value ? `${value.slice(0, 9)} 学年 第${value.endsWith('-1') ? '一' : '二'}学期` : '历年汇总'
}

function tableRows(entries: CourseGradeEntry[], term: string, includeLoadedStats = true): (CourseGradeEntry & { id: string })[] {
  return entries.map((row, index) => {
    if (row.teacherName === null) return { ...row, id: JSON.stringify([term, row.courseName, index]) }
    const id = key(row, term)
    const saved = cache.value[id]
    const loaded = includeLoadedStats ? row.stats : undefined
    const stats = loaded?.status === 'available' && (saved?.status !== 'available' || saved.median === undefined)
      ? loaded : saved ?? loaded
    return { ...row, id, stats }
  })
}

function reportLookupError(target: Lookup, message: string) {
  lookupError.value = { id: key(target.course, target.term), message }
}

function request<T>(body: GradeRequest, signal?: AbortSignal) {
  return $fetch<T>(apiUrl, { method: 'POST', body, credentials: 'omit', signal, timeout: 20_000, retry: 0 })
}

function message(error: unknown, fallback: string) {
  const data = error && typeof error === 'object' && 'data' in error ? error.data : undefined
  return data && typeof data === 'object' && 'message' in data && typeof data.message === 'string' && data.message ? data.message : fallback
}

async function search() {
  const keyword = directory.keyword.trim()
  if (!keyword) return
  directoryRequest?.abort()
  const controller = new AbortController()
  directoryRequest = controller
  cancelLookup()
  lookupError.value = undefined
  directory.error = ''
  directory.courses = undefined
  directory.searching = true
  try {
    const result = await request<{ courses: CourseGradeTarget[] }>({ action: 'directory', keyword }, controller.signal)
    if (directoryRequest === controller) directory.courses = result.courses
  } catch (error) {
    if (directoryRequest === controller) directory.error = message(error, '暂时无法查询课程，请稍后重试。')
  } finally {
    if (directoryRequest === controller) {
      directoryRequest = undefined
      directory.searching = false
    }
  }
}

function acceptMine(view: AcademicView) {
  const result = view.result
  if (!result || !('kind' in result)) return
  if (result.kind === 'timeline') {
    semesters.value = result.semesters
    historyTerms.value = result.historyTerms
  } else if (result.kind === 'timeline-term') {
    const term = result.semester.term
    semesters.value = [...(semesters.value ?? []).filter(semester => semester.term !== term), result.semester]
    historyTerms.value = historyTerms.value.filter(value => value !== term)
  }
}

async function lookup(course: CourseGradeTarget, term: string) {
  if (pending.value || challenge.value) return
  const target = { course, term }
  pending.value = target
  lookupError.value = undefined
  try {
    const result = await request<{ challengeId: string }>({ action: 'challenge', courseName: course.courseName, teacherName: course.teacherName, term: target.term })
    if (pending.value !== target) return
    const active = { ...target, challengeId: result.challengeId }
    challenge.value = active
    frameTimer = setTimeout(() => {
      if (challenge.value === active && !verifying.value) {
        cancelLookup()
        reportLookupError(active, '人机验证加载超时，请重试。')
      }
    }, 15_000)
  } catch (error) {
    if (pending.value === target) reportLookupError(target, message(error, '暂时无法开始验证，请稍后重试。'))
  } finally {
    if (pending.value === target) pending.value = undefined
  }
}

function cancelLookup() {
  if (frameTimer) clearTimeout(frameTimer)
  pending.value = undefined
  challenge.value = undefined
  verifying.value = false
}

function resetMine() {
  semesters.value = undefined
  historyTerms.value = []
  personalStatsTerm.value = ''
  if (tab.value === 'mine') cancelLookup()
}

async function receiveProof(event: MessageEvent<unknown>) {
  const active = challenge.value
  const data = event.data
  if (!active || verifying.value || !frame.value || event.source !== frame.value.contentWindow ||
    event.origin !== (frameOrigin.value === parentOrigin.value ? 'null' : frameOrigin.value) ||
    !data || typeof data !== 'object' || !('source' in data) || data.source !== 'course-grade-verification' ||
    !('challengeId' in data) || data.challengeId !== active.challengeId || !('type' in data)) return
  if (frameTimer) clearTimeout(frameTimer)
  if (data.type === 'ready') return
  if (data.type === 'cancelled' || data.type === 'error') {
    cancelLookup()
    if (data.type === 'error') reportLookupError(active, '人机验证暂不可用，请稍后重试。')
    return
  }
  if (data.type !== 'verified' || !('proof' in data) || !data.proof || typeof data.proof !== 'object') return
  const proof = data.proof
  if (!('lot_number' in proof) || typeof proof.lot_number !== 'string' || !('captcha_output' in proof) || typeof proof.captcha_output !== 'string' ||
    !('pass_token' in proof) || typeof proof.pass_token !== 'string' || !('gen_time' in proof) || typeof proof.gen_time !== 'string') return

  verifying.value = true
  try {
    const result = await request<{ stats: CourseGradeStatsValue }>({
      action: 'query', challengeId: active.challengeId,
      proof: { lot_number: proof.lot_number, captcha_output: proof.captcha_output, pass_token: proof.pass_token, gen_time: proof.gen_time },
    })
    if (challenge.value !== active) return
    if (result.stats.status === 'unavailable') {
      reportLookupError(active, '成绩统计暂不可用，请稍后重试。')
      return
    }
    cache.value = { ...cache.value, [key(active.course, active.term)]: result.stats }
  } catch (error) {
    if (challenge.value === active) reportLookupError(active, message(error, '暂时无法查询成绩统计，请稍后重试。'))
  } finally {
    if (challenge.value === active) cancelLookup()
  }
}

watch(tab, value => { if (value === 'mine') enteredMine.value = true })
watch([tab, statsTerm], () => { cancelLookup(); lookupError.value = undefined })
onMounted(() => {
  parentOrigin.value = window.location.origin
  frameOrigin.value = new URL(apiUrl, parentOrigin.value).origin
  window.addEventListener('message', receiveProof)
})
onBeforeUnmount(() => {
  window.removeEventListener('message', receiveProof)
  directoryRequest?.abort()
  directoryRequest = undefined
  cancelLookup()
})
</script>

<template>
  <section class="course-grade-stats not-prose" aria-label="课程成绩统计查询">
    <UTabs v-model="tab" :items="tabs" :content="false" variant="link" />

    <form v-if="tab === 'search'" class="stats-filters stats-search" @submit.prevent="search">
      <UInput v-model="directory.keyword" class="search-field" type="search" autocomplete="off" maxlength="511" icon="i-lucide-search" placeholder="输入教师姓名或课程名" aria-label="教师姓名或课程名" aria-describedby="course-grade-search-hint" />
      <UButton type="submit" :disabled="!directory.keyword.trim()" :loading="directory.searching">查找课程</UButton>
      <span id="course-grade-search-hint" class="stats-muted search-hint">同时搜索时，用空格分隔课程名和教师姓名，顺序不限。</span>
    </form>
    <p v-if="tab === 'search' && directory.error" class="stats-error" role="alert">{{ directory.error }}</p>
    <div v-if="(tab === 'mine' ? personalTables : searchRows)?.length" class="stats-filters">
      <label class="stats-term">
        <span>统计学期</span>
        <select v-model="statsTerm">
          <option value="">历年汇总</option>
          <option v-for="value in statsTerms" :key="value" :value="value">{{ labelTerm(value) }}</option>
        </select>
      </label>
    </div>
    <div v-if="enteredMine" v-show="tab === 'mine'">
      <SchoolAcademicQuery resource="course-grade-stats" :has-result="!!semesters && !historyTerms.length" @result="acceptMine" @logout="resetMine">
        <template #results="{ busy }">
          <p v-if="busy && historyTerms.length" class="stats-muted" role="status">正在读取往年课表…</p>
          <p v-if="semesters && !personalTables.length && !historyTerms.length" class="stats-empty">没有查到课程或成绩记录。</p>
          <CourseGradeStatsTable v-for="semester in personalTables" :key="semester.term"
            :title="semester.term ? labelTerm(semester.term) : '学期未标注'" :term="personalStatsTerm" :rows="semester.rows"
            personal :active-id="activeId" :lookup-error="lookupError" @lookup="lookup" />
        </template>
      </SchoolAcademicQuery>
    </div>
    <p v-if="verifying" role="status" class="sr-only">正在查询成绩统计…</p>
    <p v-if="tab === 'search' && searchRows && !searchRows.length" class="stats-empty">没有查到匹配的课程。</p>
    <CourseGradeStatsTable v-if="tab === 'search' && searchRows?.length" :title="`${labelTerm(directory.term)}课程成绩统计`"
      :term="directory.term" :rows="searchRows" :active-id="activeId" :lookup-error="lookupError" @lookup="lookup" />

    <UModal v-model:open="verificationOpen" title="人机验证" :description="challenge ? `${challenge.course.courseName} · ${challenge.course.teacherName} · ${labelTerm(challenge.term)}` : undefined" fullscreen :overlay="false" :transition="false" :ui="{ content: 'bg-transparent divide-none' }">
      <template #content>
        <iframe v-if="frameUrl" ref="frame" :src="frameUrl" :sandbox="sandbox" title="极验人机验证" class="verification-frame" referrerpolicy="strict-origin" />
      </template>
    </UModal>
  </section>
</template>

<style scoped>
.course-grade-stats { min-width: 0; color: var(--ui-text); font-size: 14px; }
.stats-filters { display: flex; align-items: center; gap: .65rem; flex-wrap: wrap; margin: .85rem 0; }
.stats-search { max-width: 36rem; }
.search-field { flex: 1 1 13rem; min-width: 0; }
.stats-term { display: flex; gap: .4rem; align-items: center; }
.stats-term select { height: 34px; max-width: 100%; padding: 0 .625rem; border: 1px solid var(--ui-border); border-radius: 6px; color: var(--ui-text); background: var(--ui-bg); }
.stats-muted { color: var(--ui-text-muted); font-size: 12px; }
.search-hint { flex-basis: 100%; }
.stats-error { color: var(--ui-error); margin: .65rem 0; }
.stats-empty { padding: 1.5rem .75rem; border: 1px solid var(--ui-border); border-radius: 8px; color: var(--ui-text-muted); text-align: center; }
.verification-frame { display: block; width: 100%; height: 100%; border: 0; background: transparent; color-scheme: light dark; }
</style>
