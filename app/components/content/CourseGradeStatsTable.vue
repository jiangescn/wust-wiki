<script setup lang="ts">
import type { CourseGradeEntry, CourseGradeStatsValue, CourseGradeTarget } from '~/types/course-grade-stats'

const props = defineProps<{
  title: string
  term: string
  rows: (CourseGradeEntry & { id: string })[]
  personal?: boolean
  activeId?: string
  lookupError?: { id: string; message: string }
}>()
const emit = defineEmits<{ lookup: [course: CourseGradeTarget, term: string] }>()

const columns = [
  { label: '平均分', key: 'mean' },
  { label: '中位数', key: 'median' },
  { label: '及格率', key: 'passRate' },
  { label: '满绩率', key: 'fullGpaRate' },
] as const
const metrics = computed(() => props.personal ? columns : columns.filter(metric => metric.key !== 'median'))
const unavailableText = { insufficient: '样本不足', missing: '暂无数据', unavailable: '暂不可用' }

function formatMetric(stats: CourseGradeStatsValue | undefined, metric: (typeof columns)[number]['key']) {
  const number = stats?.status === 'available' ? stats[metric] : undefined
  if (typeof number !== 'number') return '--'
  return metric === 'mean' || metric === 'median' ? number.toFixed(2) : `${(number * 100).toFixed(1)}%`
}

function needsMedian(row: CourseGradeEntry) {
  return props.personal && row.stats?.status === 'available' && row.stats.median === undefined
}

function lookup(row: CourseGradeEntry) {
  if (row.teacherName) emit('lookup', { courseName: row.courseName, teacherName: row.teacherName }, props.term)
}
</script>

<template>
  <table class="stats-table" :class="{ 'personal-table': personal }" role="table">
    <caption :class="personal ? 'semester-heading' : 'sr-only'">{{ title }}</caption>
    <thead role="rowgroup"><tr role="row">
      <th scope="col" role="columnheader" class="course-heading">课程与教师</th>
      <th v-if="personal" scope="col" role="columnheader" class="personal-heading">我的成绩</th>
      <th v-for="metric in metrics" :key="metric.key" scope="col" role="columnheader" class="metric-heading">{{ metric.label }}</th>
      <th scope="col" role="columnheader" class="action-heading"><span class="sr-only">操作</span></th>
    </tr></thead>
    <tbody role="rowgroup"><tr v-for="row in rows" :key="row.id" role="row">
      <th scope="row" role="rowheader" class="course-cell">
        <strong>{{ row.courseName }}</strong>
        <span v-if="row.teacherName" class="stats-muted">{{ row.teacherName }}</span>
      </th>
      <td v-if="personal" class="personal-cell" role="cell">
        <span class="mobile-label stats-muted">我的成绩</span>
        <template v-if="row.scores?.length">
          <div v-for="(grade, index) in row.scores" :key="index" class="personal-grade">
            <span :class="grade.score === '--' ? 'metric-placeholder' : 'grade-score'">{{ grade.score }}</span>
            <small v-if="grade.attempt" class="stats-muted">{{ grade.attempt }}</small>
          </div>
        </template>
        <span v-else class="metric-placeholder">--</span>
      </td>
      <td v-for="metric in metrics" :key="metric.key" class="metric-cell" role="cell">
        <span class="mobile-label stats-muted">{{ metric.label }}</span>
        <span :class="{ 'metric-placeholder': formatMetric(row.stats, metric.key) === '--' }">{{ formatMetric(row.stats, metric.key) }}</span>
      </td>
      <td class="action-cell" role="cell">
        <span v-if="row.stats && row.stats.status !== 'available'" class="stats-muted">{{ unavailableText[row.stats.status] }}</span>
        <UButton v-if="row.teacherName && (!row.stats || needsMedian(row))"
          size="sm" variant="outline" :disabled="!!activeId" :loading="activeId === row.id"
          :aria-label="`查询${row.teacherName}的${row.courseName}`" @click="lookup(row)">{{ needsMedian(row) ? '补查中位数' : '查询' }}</UButton>
        <p v-if="lookupError?.id === row.id" class="row-error" role="alert">{{ lookupError.message }}</p>
      </td>
    </tr></tbody>
  </table>
</template>

<style scoped>
.stats-table { width: 100%; margin: 0; border-collapse: collapse; table-layout: fixed; }
.personal-table { margin-top: 1rem; }
.semester-heading { padding: .65rem .5rem .35rem; background: var(--ui-bg-elevated); color: var(--ui-text-highlighted); font-weight: 600; text-align: left; }
.stats-table thead th { padding: .6rem .5rem; background: var(--ui-bg-elevated); color: var(--ui-text-muted); font-size: 12px; font-weight: 500; }
.stats-table :is(td, tbody th) { padding: .6rem .5rem; border-bottom: 1px solid var(--ui-border); vertical-align: middle; }
.course-heading, .course-cell { width: 36%; text-align: left; }
.course-cell strong { display: block; background: none; font-weight: 600; color: var(--ui-text-highlighted); overflow-wrap: anywhere; }
.course-cell > span { display: block; margin-top: .2rem; }
.metric-heading, .metric-cell { width: 15%; text-align: right; }
.metric-cell, .personal-cell { font-variant-numeric: tabular-nums; }
.personal-table :is(.course-heading, .course-cell) { width: 34%; }
.personal-table :is(.metric-heading, .metric-cell) { width: 11%; }
.personal-heading, .personal-cell { width: 13%; text-align: right; }
.personal-grade { display: flex; align-items: baseline; justify-content: flex-end; flex-wrap: wrap; column-gap: .25rem; }
.grade-score { font-weight: 600; color: var(--ui-text-highlighted); }
.action-cell { text-align: right; }
.personal-table .action-heading { width: 9%; }
.personal-table .action-cell :deep(button) { white-space: normal; text-align: center; }
.row-error { margin: .3rem 0 0; color: var(--ui-error); font-size: 12px; overflow-wrap: anywhere; }
.stats-muted, .metric-placeholder { color: var(--ui-text-muted); font-size: 12px; }
.mobile-label { display: none; }

@media (max-width: 640px) {
  .stats-table, .stats-table tbody, .semester-heading { display: block; }
  .semester-heading { margin-bottom: .4rem; border-radius: 6px; }
  .stats-table thead { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); }
  .stats-table tbody { display: grid; gap: .4rem; }
  .stats-table tbody tr { display: grid; grid-template-columns: repeat(3, minmax(0, 1fr)) auto; gap: .45rem; padding: .625rem .75rem; border: 1px solid var(--ui-border); border-radius: 8px; }
  .stats-table :is(td, tbody th) { display: block; width: auto; padding: 0; border: 0; }
  .course-cell { grid-column: 1 / 4; }
  .action-cell { grid-column: 4; grid-row: 1; align-self: center; }
  .metric-cell { grid-row: 2; text-align: left; }
  .mobile-label { display: block; margin-bottom: .15rem; }
  .personal-table tbody tr { grid-template-columns: repeat(3, minmax(0, 1fr)); }
  .personal-table :is(.course-cell, .metric-cell) { width: auto; }
  .personal-table .course-cell { grid-column: 1 / 3; }
  .personal-table .action-cell { grid-column: 3; }
  .personal-table .metric-cell { grid-row: auto; }
  .personal-cell { text-align: left; }
  .personal-grade { justify-content: flex-start; }
}
</style>
