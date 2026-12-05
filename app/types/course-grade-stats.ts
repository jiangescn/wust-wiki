export type CourseGradeTarget = { courseName: string; teacherName: string }

export type CourseGradeStatsValue =
  | { status: 'available'; mean: number; median?: number | null; passRate: number; fullGpaRate: number }
  | { status: 'insufficient' | 'missing' | 'unavailable' }

export type CourseGradeStatsRow = CourseGradeTarget & { stats: CourseGradeStatsValue }
export type MyCourseGradeStats = { schoolTerm: string; schoolTerms: string[] } & (
  | { kind: 'current'; courseGradeStats: CourseGradeStatsRow[] }
  | { kind: 'historical'; courseGradeStats: CourseGradeTarget[] }
)
export type PersonalGrade = { score: string; attempt?: string }
export type CourseGradeEntry = { scores?: PersonalGrade[] } & (
  | (CourseGradeTarget & { stats?: CourseGradeStatsValue })
  | { courseName: string; teacherName: null; stats?: never }
)
export type CourseGradeSemester = { term: string; rows: CourseGradeEntry[]; statsTerm?: string }
export type MyCourseGradeTimeline =
  | { kind: 'timeline'; semesters: CourseGradeSemester[]; historyTerms: string[] }
  | { kind: 'timeline-term'; semester: CourseGradeSemester }
export type CourseGradeProof = { lot_number: string; captcha_output: string; pass_token: string; gen_time: string }
