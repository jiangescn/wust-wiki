<script setup lang="ts">
import type { AcademicView } from '~/types/academic'

const props = defineProps<{ resource: 'schedule' | 'grades' | 'course-grade-stats'; hasResult?: boolean }>()
const emit = defineEmits<{ result: [data: AcademicView]; logout: [] }>()
const apiBase = useRuntimeConfig().public.scheduleApiBase.replace(/\/$/, '')
const apiUrl = apiBase + '/api/academic'
const storageKey = 'wust-wiki:academic-session:v1:' + (apiBase || 'local')
const view = ref<AcademicView>({ state: 'idle' })
const busy = ref(false), error = ref(''), notice = ref(''), now = ref(Date.now()), loggedIn = ref(false)
const schoolManaged = ref(false)
const pending = computed(() => ['waiting', 'scanned'].includes(view.value.state))
const remaining = computed(() => Math.max(0, Math.ceil(((view.value.expiresAt || 0) - now.value) / 1000)))
const schoolLoginUrl = computed(() => {
  if (props.resource === 'course-grade-stats' || !pending.value || remaining.value === 0 || !view.value.schoolLoginUrl) return
  try {
    const url = new URL(view.value.schoolLoginUrl)
    if (url.origin === 'https://auth.wust.edu.cn' && url.pathname === '/authserver/qrCode/qrCodeLogin.do' && !url.username && !url.password) return url.href
  } catch {}
})
const scanHint = computed(() => {
  if (view.value.state === 'creating') return '正在准备学校认证…'
  if (view.value.state === 'waiting' && view.value.qr) {
    const hint = props.resource === 'course-grade-stats' ? '用微信或企业微信扫码并确认' : '用另一台设备扫码'
    return `${hint} · ${remaining.value} 秒`
  }
  return view.value.message || '等待学校确认登录'
})
const label = computed(() => ({ grades: '成绩', schedule: '课表', 'course-grade-stats': '课程统计' })[props.resource])
let token = '', expiresAt = 0, generation = 0, leaving = false, autoRefresh = true
let activePoll: number | undefined, lastPollStart = -Infinity
let pollTimer: ReturnType<typeof setTimeout> | undefined, ticker: ReturnType<typeof setInterval> | undefined
function stopTimer() { if (pollTimer) clearTimeout(pollTimer); pollTimer = undefined }
function forgetToken() { token = ''; expiresAt = 0; schoolManaged.value = false; loggedIn.value = false; try { localStorage.removeItem(storageKey) } catch {} }
function persist() {
  try { localStorage.setItem(storageKey, JSON.stringify({ token, expiresAt, schoolManaged: schoolManaged.value })) }
  catch { notice.value = '浏览器未允许保存登录态，离开页面后需重新登录。' }
}
function release(value: string) {
  if (value) void fetch(apiUrl, { method: 'POST', credentials: 'omit', headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${value}` }, body: '{"action":"logout"}', keepalive: true, signal: AbortSignal.timeout(10_000) }).catch(() => {})
}
async function call(action: string, ticket: number, scheduleTerm?: string): Promise<AcademicView | null> {
  const courseStats = props.resource === 'course-grade-stats' && action === 'query'
  const data = await $fetch<AcademicView>(courseStats ? apiBase + '/api/course-grade-stats' : apiUrl, {
    method: 'POST',
    credentials: 'omit',
    headers: token && action !== 'start' ? { Authorization: `Bearer ${token}` } : undefined,
    body: courseStats ? { action: 'mine-timeline', ...(scheduleTerm && { scheduleTerm }) } : { action, sessionPolicy: 'school', ...(action === 'query' ? { resource: props.resource } : {}) },
    timeout: courseStats ? 70_000 : 45_000,
    retry: 0,
  })
  if (leaving || ticket !== generation) { if (data.sessionToken) release(data.sessionToken); return null }
  if (data.sessionToken) token = data.sessionToken
  return data
}
function hasRequestStatus(cause: unknown, status: number) {
  return typeof cause === 'object' && cause !== null && (
    ('status' in cause && cause.status === status) || ('statusCode' in cause && cause.statusCode === status)
  )
}
function fail(cause: unknown) {
  autoRefresh = false
  const e = cause as { status?: number; statusCode?: number; data?: { message?: string } }
  if (hasRequestStatus(cause, 401)) { forgetToken(); emit('logout') }
  error.value = e.data?.message || (hasRequestStatus(cause, 429) ? '查询请求较多，请一分钟后重试。' : '暂时无法连接教务查询服务，请稍后重试。')
  if (!loggedIn.value) { release(token); forgetToken() }
  view.value = { state: 'error' }; busy.value = false; stopTimer()
}
async function loadCourseHistory(terms: string[], ticket: number) {
  let failed = false
  for (const term of terms) {
    if (leaving || ticket !== generation) return
    try {
      const data = await call('query', ticket, term)
      if (!data) return
      const result = data.result
      if (data.state === 'complete' && result && 'kind' in result && result.kind === 'timeline-term' && result.semester.term === term) {
        emit('result', data)
      } else failed = true
    } catch (cause) {
      if (hasRequestStatus(cause, 401) || hasRequestStatus(cause, 429)) throw cause
      failed = true
    }
  }
  if (failed && ticket === generation && !leaving) error.value = '部分往年课表暂时无法读取，请刷新课程统计后重试。'
}
async function query(ticket = generation) {
  busy.value = true; error.value = ''
  try {
    const data = await call('query', ticket)
    if (!data) return
    view.value = data
    if (data.schoolManaged && !schoolManaged.value) rememberSession(data)
    if (data.state !== 'complete') { error.value = data.message || '暂无法读取教务数据。'; return }
    emit('result', data)
    const result = data.result
    if (result && 'kind' in result && result.kind === 'timeline') await loadCourseHistory(result.historyTerms, ticket)
  } catch (cause) { if (ticket === generation && !leaving) fail(cause) }
  finally { if (ticket === generation) busy.value = false }
}
function rememberSession(data: AcademicView) {
  loggedIn.value = true
  expiresAt = data.expiresAt ?? 0
  schoolManaged.value = data.schoolManaged === true
  persist()
}
async function accept(data: AcademicView, ticket: number) {
  now.value = Date.now()
  view.value = data
  if (data.state === 'authenticated') {
    rememberSession(data); autoRefresh = false
    await query(ticket)
  } else if (data.state === 'expired') {
    release(token); forgetToken()
  } else if (!['waiting', 'scanned'].includes(data.state)) {
    autoRefresh = false; release(token); forgetToken(); error.value = data.message || '请重新登录。'
  }
}
function poll(ticket: number) {
  if (!pending.value || leaving || ticket !== generation || activePoll === ticket) return
  stopTimer()
  pollTimer = setTimeout(async () => {
    activePoll = ticket
    lastPollStart = performance.now()
    try { const data = await call('poll', ticket); if (data) await accept(data, ticket) }
    catch (cause) { if (ticket === generation && !leaving) fail(cause) }
    finally {
      if (activePoll === ticket) activePoll = undefined
      poll(ticket)
    }
  }, Math.max(0, 3100 - (performance.now() - lastPollStart)))
}
function onVisibilityChange() {
  if (document.hidden || !pending.value) return
  now.value = Date.now()
  if (remaining.value > 0) poll(generation)
}
async function start() {
  if (busy.value || pending.value) return
  if (loggedIn.value) { await query(); return }
  release(token); forgetToken(); autoRefresh = true; error.value = ''; busy.value = true
  const ticket = ++generation
  lastPollStart = -Infinity
  view.value = { state: 'creating' }
  try { const data = await call('start', ticket); if (data) { await accept(data, ticket); poll(ticket) } }
  catch (cause) { if (ticket === generation && !leaving) fail(cause) }
  finally { if (ticket === generation) busy.value = false }
}
function cancel() { ++generation; stopTimer(); autoRefresh = false; release(token); forgetToken(); busy.value = false; view.value = { state: 'idle' }; error.value = '' }
function logout() { cancel(); emit('logout') }
function onStorage(event: StorageEvent) {
  if (event.key !== storageKey && event.key !== null) return
  // Invalidates in-flight responses without deleting another tab's new session.
  ++generation; stopTimer(); if (!loggedIn.value) release(token)
  token = ''; expiresAt = 0; schoolManaged.value = false; loggedIn.value = false; busy.value = false; view.value = { state: 'idle' }; emit('logout')
  void restore(false)
}
async function restore(create = true) {
  const restoreTicket = ++generation
  try {
    const saved = JSON.parse(localStorage.getItem(storageKey) || 'null')
    if (saved && typeof saved.token === 'string' && /^[a-f\d]{64}$/.test(saved.token) && Number.isFinite(saved.expiresAt)) {
      token = saved.token
      expiresAt = saved.expiresAt
      schoolManaged.value = saved.schoolManaged === true
    }
    else if (saved) forgetToken()
  } catch { notice.value = '当前浏览器无法恢复登录态。' }
  if (token) {
    loggedIn.value = true
    if (props.hasResult && !schoolManaged.value && Date.now() < expiresAt) return
    busy.value = true
    const ticket = restoreTicket
    try {
      const data = await call('inspect', ticket)
      if (!data) return
      if (data.state !== 'authenticated') { release(token); forgetToken() }
      else { rememberSession(data); if (!props.hasResult) await query(ticket) }
    } catch (cause) { if (ticket === generation && !leaving) fail(cause) }
    finally { if (ticket === generation) busy.value = false }
  }
  if (create && restoreTicket === generation && !leaving && !loggedIn.value && !props.hasResult && !error.value) void start()
}
function onExit() { ++generation; stopTimer(); if (!loggedIn.value) { release(token); token = '' }; busy.value = false }
function onShow(event: PageTransitionEvent) { if (event.persisted) void restore() }
onMounted(() => {
  void restore()
  window.addEventListener('storage', onStorage); window.addEventListener('pagehide', onExit); window.addEventListener('pageshow', onShow)
  document.addEventListener('visibilitychange', onVisibilityChange)
  ticker = setInterval(() => {
    now.value = Date.now()
    if (pending.value && remaining.value === 0) { const refresh = autoRefresh; cancel(); autoRefresh = refresh; view.value = { state: 'expired' } }
    if (autoRefresh && view.value.state === 'expired' && !document.hidden) void start()
  }, 1000)
})
onBeforeUnmount(() => { document.removeEventListener('visibilitychange', onVisibilityChange); leaving = true; onExit(); if (ticker) clearInterval(ticker); window.removeEventListener('storage', onStorage); window.removeEventListener('pagehide', onExit); window.removeEventListener('pageshow', onShow) })
</script>

<template>
  <section class="academic-query" :aria-label="`${label}查询`">
    <div class="query-toolbar">
      <UButton :loading="busy" :disabled="busy || pending" @click="start">{{ loggedIn ? `刷新${label}` : '学校统一认证' }}</UButton>
      <UButton v-if="pending || (busy && !loggedIn)" color="neutral" variant="outline" @click="cancel">取消登录</UButton>
      <UButton v-if="loggedIn" color="neutral" variant="ghost" @click="logout">退出登录</UButton>
      <slot name="actions" :busy="busy" />
      <a href="https://bkjx.wust.edu.cn/jsxsd/framework/xsMain.jsp" target="_blank" rel="noopener noreferrer">学校教务系统 ↗</a>
    </div>
    <p v-if="resource !== 'course-grade-stats' && loggedIn && !schoolManaged && expiresAt > now" class="session-note">登录保留至 {{ new Date(expiresAt).toLocaleString('zh-CN', { month: 'numeric', day: 'numeric', hour: '2-digit', minute: '2-digit', hour12: false }) }}</p>
    <p v-if="notice" role="status">{{ notice }}</p>
    <p v-if="error" role="alert" class="query-error">{{ error }}</p>
    <div v-if="pending || view.state === 'creating'" class="scan-panel">
      <UButton v-if="schoolLoginUrl" :to="schoolLoginUrl" target="_blank" rel="noopener noreferrer">打开学校认证</UButton>
      <p v-if="schoolLoginUrl && view.state !== 'scanned'">完成学校验证后，回到此页。</p>
      <img v-if="view.qr && pending" :src="view.qr" alt="学校统一认证登录二维码" width="240" height="240" referrerpolicy="no-referrer">
      <p :role="view.state === 'scanned' ? 'status' : undefined">{{ scanHint }}</p>
    </div>
    <slot name="results" :busy="busy" />
  </section>
</template>

<style scoped>
.academic-query { margin: 1rem 0; min-width: 0; }
.query-toolbar { display: flex; align-items: center; flex-wrap: wrap; gap: .65rem; }
.query-toolbar a { font-size: .8rem; color: var(--ui-primary); margin-left: auto; }
.session-note { color: var(--ui-text-muted); font-size: .8rem; }
.query-error { color: var(--ui-error); }
.scan-panel { display: flex; flex-direction: column; align-items: center; gap: .55rem; padding: 1rem; border: 1px solid var(--ui-border); border-radius: 12px; margin-top: 1rem; }
.scan-panel img { width: 264px; max-width: 100%; height: auto; background: white; border: 12px solid white; image-rendering: pixelated; }
.scan-panel p { margin: 0; font-size: .8rem; }
</style>
