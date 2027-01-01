export type LoginProvider = 'chaoxing' | 'wust' | 'helper'
export type LoginView = {
  provider?: LoginProvider
  state: string
  message: string
  qr?: string
  expiresAt?: number
  result?: {
    provider: LoginProvider
    curriculumUuid?: string
    schoolYear?: string
    semester?: number
    currentWeek?: number
    maxWeek?: number
    notes?: string[]
    lessons: { name: string; teacher: string; location: string; day?: number; start?: number; length?: number; end?: number; weeks?: string; sections?: string; group?: string }[]
  }
}
