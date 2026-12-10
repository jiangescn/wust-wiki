import { createHmac, randomBytes } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { isSchoolTerm } from './school-schedule.mjs'

const upstreamUrl = 'https://port.happylandmc.cc:52145/api/v1/experimental/course-grade-stats'
const verifyUrl = 'https://gcaptcha4.geetest.com/validate'
const challengeTtl = 5 * 60_000
const proofTtl = 15 * 60_000
export const COURSE_GRADE_STATS_PATH = '/api/course-grade-stats'
export const COURSE_GRADE_STATS_BODY_LIMIT = 8192

const ok = data => ({ status: 200, data })
const error = (status, message) => ({ status, data: { state: 'error', message } })
const unavailable = () => error(503, '课程成绩统计暂不可用，请稍后重试。')
const name = (value, maxLength = 255) => typeof value === 'string' && value.trim().length <= maxLength && !/[\u0000-\u001f\u007f]/.test(value) ? value.trim() : ''
const normalizedCourse = value => value.normalize('NFKC').replace(/\s+/g, '')
const pairKey = ({ courseName, teacherName }) => JSON.stringify([teacherName, courseName])

function projectNames(row) {
  const courseName = name(row?.courseName)
  const teacherName = name(row?.teacherName)
  return courseName && teacherName ? { courseName, teacherName } : null
}

function projectStats(row) {
  if (!row) return { status: 'missing' }
  if (row.available === false) return { status: 'insufficient' }
  const { mean, median, passRate, fullGpaRate } = row
  if (row.available !== true || !Number.isFinite(mean) || mean < 0 || mean > 100 ||
    !Number.isFinite(passRate) || passRate < 0 || passRate > 1 ||
    !Number.isFinite(fullGpaRate) || fullGpaRate < 0 || fullGpaRate > 1) return { status: 'unavailable' }
  return { status: 'available', mean, median: Number.isFinite(median) && median >= 0 && median <= 100 ? median : null, passRate, fullGpaRate }
}

function schedulePairs(schedule) {
  const pairs = new Map()
  for (const lesson of schedule.lessons) {
    const courseName = name(lesson?.name)
    if (!courseName || typeof lesson?.teacher !== 'string') continue
    for (const entry of lesson.teacher.split(/[、,，;；\n]/)) {
      const teacherName = name(entry)
      if (!teacherName) continue
      const course = { courseName, teacherName }
      pairs.set(pairKey(course), course)
    }
  }
  return [...pairs.values()]
}

function gradesByTerm(grades) {
  const terms = new Map()
  for (const grade of grades) {
    if (!name(grade?.name)) continue
    const term = isSchoolTerm(grade.term) ? grade.term : ''
    if (!terms.has(term)) terms.set(term, [])
    terms.get(term).push(grade)
  }
  return terms
}

function personalRows(records = [], courses = [], lessons = []) {
  const byName = new Map()
  for (const record of records) {
    const courseName = name(record.name)
    const key = normalizedCourse(courseName)
    if (!byName.has(key)) byName.set(key, new Map())
    const identities = byName.get(key)
    const identity = JSON.stringify([name(record.code), name(record.group)])
    if (!identities.has(identity)) identities.set(identity, { courseName, teacherName: null, scores: [] })
    const score = name(record.score)
    const scores = identities.get(identity).scores
    const attempt = name(record.attempt)
    scores.push({
      score: !score || /^(?:[-—–－]+|暂无成绩|无成绩|未录入|未公布|未出分|无考试|未考试)$/.test(score) ? '--' : score,
      ...(/补考|重修|重考|缓考/.test(attempt) && { attempt }),
    })
  }

  const byClass = new Map()
  const titles = new Map()
  for (const lesson of lessons) {
    const courseName = name(lesson?.name)
    if (!courseName) continue
    const key = normalizedCourse(courseName)
    titles.set(key, courseName)
    const group = normalizedCourse(name(lesson.teachingClass) || name(lesson.group))
    if (!group) continue
    if (!byClass.has(key)) byClass.set(key, new Set())
    byClass.get(key).add(group)
  }
  const namedCourses = new Set(courses.map(course => normalizedCourse(course.courseName)))
  const untaughtPairs = [...titles].filter(([key]) => !namedCourses.has(key)).map(([, courseName]) => ({ courseName, teacherName: null }))
  const attached = new Set()
  const rows = [...courses, ...untaughtPairs].map(course => {
    const key = normalizedCourse(course.courseName)
    const identities = byName.get(key)
    if (identities?.size !== 1 || (byClass.get(key)?.size ?? 0) > 1) return course
    attached.add(key)
    return { ...course, scores: identities.values().next().value.scores }
  })
  // Keep transcript rows visible when a teaching class or course identity cannot be matched.
  for (const [key, identities] of byName) if (!attached.has(key)) rows.push(...identities.values())
  return rows
}

function parseProof(proof) {
  if (!proof || typeof proof !== 'object') return null
  const { lot_number, captcha_output, pass_token, gen_time } = proof
  if (typeof lot_number !== 'string' || !/^[a-z\d_-]{1,64}$/i.test(lot_number) ||
    typeof captcha_output !== 'string' || !captcha_output || captcha_output.length > 7000 ||
    typeof pass_token !== 'string' || !pass_token || pass_token.length > 512 ||
    typeof gen_time !== 'string' || !/^\d{10,13}$/.test(gen_time)) return null
  return { lot_number, captcha_output, pass_token, gen_time }
}

export function createCourseGradeStats({
  academicStore,
  token = process.env.COURSE_GRADE_STATS_TOKEN?.trim(),
  captchaId = process.env.GEETEST_CAPTCHA_ID?.trim(),
  captchaKey = process.env.GEETEST_CAPTCHA_KEY?.trim(),
  credentialsFile = process.env.COURSE_GRADE_STATS_CREDENTIALS_FILE,
  fetcher = fetch,
  now = Date.now,
} = {}) {
  if (credentialsFile) {
    try {
      const credentials = JSON.parse(readFileSync(credentialsFile, 'utf8'))
      token = name(credentials?.token, 4096)
      captchaId = name(credentials?.captchaId)
      captchaKey = name(credentials?.captchaKey)
    } catch {
      throw new Error('Could not read course grade statistics credentials')
    }
  }
  const enabled = /^wh_gs_[\x21-\x7e]+$/.test(token ?? '') && /^[a-f\d]{32}$/i.test(captchaId ?? '') && !!captchaKey
  if (credentialsFile && !enabled) throw new Error('Invalid course grade statistics credentials')
  const challenges = new Map()
  const usedProofs = new Map()

  async function provider(params, signal) {
    const url = new URL(upstreamUrl)
    url.search = new URLSearchParams(params).toString()
    const response = await fetcher(url, {
      headers: { Authorization: `Bearer ${token}`, Accept: 'application/json' },
      redirect: 'error',
      signal: signal ? AbortSignal.any([signal, AbortSignal.timeout(8000)]) : AbortSignal.timeout(8000),
    })
    if (!response.ok) throw new Error('Provider request failed')
    const payload = await response.json()
    if (payload?.code !== 200 || !Array.isArray(payload.data?.items)) throw new Error('Provider response invalid')
    return payload.data.items
  }

  async function directoryPairs(params, signal) {
    const courseKeyword = normalizedCourse(params.courseName ?? '').toLowerCase()
    const pairs = []
    for (const row of await provider(params, signal)) {
      const course = projectNames(row)
      if (!course || (params.teacherName && course.teacherName !== params.teacherName) ||
        (courseKeyword && !normalizedCourse(course.courseName).toLowerCase().includes(courseKeyword))) continue
      pairs.push(course)
    }
    return pairs
  }

  async function directory(body) {
    let pairs
    if (body.keyword !== undefined) {
      const keyword = name(body.keyword, 511)
      if (!keyword || body.teacherName !== undefined || body.courseName !== undefined) return error(400, '请输入教师姓名、课程名或组合关键词。')
      const signal = AbortSignal.timeout(18_000)
      const [, first, afterFirst] = /^(\S+)\s+(.+)$/.exec(keyword) ?? []
      const [, beforeLast, last] = /^(.+)\s+(\S+)$/.exec(keyword) ?? []
      const tried = new Set()
      for (const [teacher, course] of [[first, afterFirst], [last, beforeLast]]) {
        const candidate = { teacherName: name(teacher), courseName: name(course) }
        if (!candidate.teacherName || !candidate.courseName) continue
        const id = pairKey(candidate)
        if (tried.has(id)) continue
        tried.add(id)
        pairs = await directoryPairs(candidate, signal)
        if (pairs.length) break
      }
      if (!pairs?.length && name(keyword)) {
        const matches = await Promise.all([directoryPairs({ teacherName: keyword }, signal), directoryPairs({ courseName: keyword }, signal)])
        pairs = matches.flat()
      }
      if (!pairs) return error(400, '教师姓名和课程名各最多 255 个字符。')
    } else {
      const teacherName = name(body.teacherName)
      const courseName = name(body.courseName)
      if ((body.teacherName !== undefined && !teacherName) || (body.courseName !== undefined && !courseName) || (!teacherName && !courseName)) {
        return error(400, '请输入教师姓名或课程名。')
      }
      pairs = await directoryPairs({ ...(teacherName && { teacherName }), ...(courseName && { courseName }) })
    }
    const unique = new Map(pairs.map(course => [pairKey(course), course]))
    const courses = [...unique.values()].sort((left, right) => left.courseName.localeCompare(right.courseName, 'zh-CN') || left.teacherName.localeCompare(right.teacherName, 'zh-CN'))
    return ok({ courses })
  }

  async function verify(proof) {
    const url = new URL(verifyUrl)
    url.searchParams.set('captcha_id', captchaId)
    const sign_token = createHmac('sha256', captchaKey).update(proof.lot_number).digest('hex')
    const response = await fetcher(url, {
      method: 'POST',
      body: new URLSearchParams({ ...proof, sign_token }),
      redirect: 'error',
      signal: AbortSignal.timeout(8000),
    })
    if (!response.ok) throw new Error('Verification request failed')
    const validation = await response.json()
    return validation?.status === 'success' && validation.result === 'success'
  }

  function sweep() {
    const time = now()
    for (const [id, challenge] of challenges) if (challenge.expiresAt <= time) challenges.delete(id)
    for (const [lot, expiresAt] of usedProofs) if (expiresAt <= time) usedProofs.delete(lot)
  }

  async function currentScheduleStats(courses) {
    const teachers = [...new Set(courses.map(course => course.teacherName))]
    const byTeacher = new Map()
    const signal = AbortSignal.timeout(20_000)
    let index = 0
    await Promise.all(Array.from({ length: Math.min(teachers.length, 3) }, async () => {
      while (index < teachers.length && !signal.aborted) {
        const teacherName = teachers[index++]
        try { byTeacher.set(teacherName, await provider({ teacherName }, signal)) } catch { /* Render unavailable for this teacher. */ }
      }
    }))

    return courses.map(course => {
      const candidates = byTeacher.get(course.teacherName)
      if (!candidates) return { ...course, stats: { status: 'unavailable' } }
      const matches = candidates.filter(row => name(row?.teacherName) === course.teacherName && normalizedCourse(name(row?.courseName)) === normalizedCourse(course.courseName))
      const row = matches.find(row => name(row.courseName) === course.courseName) || (matches.length === 1 ? matches[0] : undefined)
      return { courseName: name(row?.courseName) || course.courseName, teacherName: course.teacherName, stats: projectStats(row) }
    })
  }

  async function mine({ authorization, origin, scheduleTerm, timeline = false }) {
    if (!authorization) return error(401, '请先登录学校统一认证。')
    if (scheduleTerm !== undefined && !isSchoolTerm(scheduleTerm)) return error(400, '请选择有效的课表学期。')
    const session = { authorization, origin }
    const body = { action: 'query', resource: 'schedule', sessionPolicy: 'school', ...(scheduleTerm !== undefined && { term: scheduleTerm }) }
    const reply = await academicStore.handle({ ...session, body })
    const schedule = reply.data?.result
    if (reply.status !== 200 || reply.data?.state !== 'complete' || !Array.isArray(schedule?.lessons)) {
      return error(reply.status === 200 ? 502 : reply.status, reply.data?.message || '暂时无法读取学校课表，请稍后重试。')
    }
    const actualTerm = `${schedule.schoolYear}-${schedule.semester}`
    const schoolTerm = isSchoolTerm(actualTerm) ? actualTerm : ''
    if (scheduleTerm !== undefined && scheduleTerm !== schoolTerm) return error(502, '学校返回的课表学期与所选学期不一致。')
    const schoolTerms = Array.isArray(schedule.schoolTerms) ? [...new Set(schedule.schoolTerms.filter(isSchoolTerm))] : []
    const courses = schedulePairs(schedule)
    const historical = scheduleTerm !== undefined
    let result
    if (timeline) {
      const grades = await academicStore.handle({ ...session, body: { action: 'query', resource: 'grades', sessionPolicy: 'school' } })
      const records = grades.data?.result?.courses
      if (grades.status !== 200 || grades.data?.state !== 'complete' || !Array.isArray(records)) {
        return error(grades.status === 200 ? 502 : grades.status, grades.data?.message || '暂时无法读取教务成绩，请稍后重试。')
      }
      const terms = gradesByTerm(records)
      const includeCurrentStats = !historical && !!schoolTerm
      const current = includeCurrentStats ? await currentScheduleStats(courses) : courses
      const semester = {
        term: schoolTerm,
        ...(includeCurrentStats && { statsTerm: '' }),
        rows: personalRows(terms.get(schoolTerm), current, schedule.lessons),
      }
      if (historical) result = { kind: 'timeline-term', semester }
      else {
        terms.delete(schoolTerm)
        const semesters = [semester, ...[...terms].map(([term, records]) => ({ term, rows: personalRows(records) }))]
        const firstTranscriptTerm = [...terms.keys()].sort().find(Boolean)
        const historyTerms = firstTranscriptTerm ? schoolTerms.filter(term =>
          schoolTerm ? term >= firstTranscriptTerm && term < schoolTerm : terms.has(term),
        ).sort().reverse() : []
        result = { kind: 'timeline', semesters, historyTerms }
      }
    } else {
      const courseGradeStats = historical ? courses : await currentScheduleStats(courses)
      result = { kind: historical ? 'historical' : 'current', courseGradeStats, schoolTerm, schoolTerms }
    }

    // The timetable and provider requests can outlive a concurrent school logout.
    const checked = await academicStore.handle({ ...session, body: { action: 'inspect', sessionPolicy: 'school' } })
    if (checked.status !== 200 || checked.data?.state !== 'authenticated') return error(401, '学校登录已过期，请重新登录。')
    return ok({
      state: 'complete',
      schoolManaged: checked.data.schoolManaged,
      expiresAt: checked.data.expiresAt,
      result,
    })
  }

  return {
    async handle({ body, authorization, origin }) {
      if (!enabled) return unavailable()
      try {
        switch (body?.action) {
          case 'directory': return await directory(body)
          case 'mine': return await mine({ authorization, origin, scheduleTerm: body.scheduleTerm })
          case 'mine-timeline': return await mine({ authorization, origin, scheduleTerm: body.scheduleTerm, timeline: true })
          case 'challenge': {
            const course = projectNames(body)
            const term = body.term ?? ''
            if (!course || (term !== '' && !isSchoolTerm(term))) return error(400, '请确认教师、课程与学期。')
            sweep()
            if (challenges.size >= 1024) return error(429, '当前查询人数较多，请稍后重试。')
            const challengeId = randomBytes(24).toString('hex')
            challenges.set(challengeId, { origin, course, term, expiresAt: now() + challengeTtl })
            return ok({ challengeId, captchaId })
          }
          case 'query': {
            sweep()
            const challenge = challenges.get(body.challengeId)
            const proof = parseProof(body.proof)
            if (!challenge || challenge.origin !== origin || !proof || usedProofs.has(proof.lot_number)) {
              return error(403, '请重新完成人机验证。')
            }
            if (usedProofs.size >= 8192) return error(429, '当前查询人数较多，请稍后重试。')
            // Consume both capabilities before awaiting the verifier, including concurrent submissions.
            challenges.delete(body.challengeId)
            usedProofs.set(proof.lot_number, now() + proofTtl)
            if (!await verify(proof)) return error(403, '人机验证未通过，请重试。')
            const rows = await provider({ ...challenge.course, ...(challenge.term && { term: challenge.term }) })
            const matches = rows.filter(row => name(row?.teacherName) === challenge.course.teacherName && name(row?.courseName) === challenge.course.courseName)
            return ok({ stats: matches.length > 1 ? { status: 'unavailable' } : projectStats(matches[0]) })
          }
          default: return error(400, '无效的课程统计请求。')
        }
      } catch { return unavailable() }
    },
    frame({ origin, challengeId }) {
      const challenge = challenges.get(challengeId)
      if (!challenge || challenge.origin !== origin || challenge.expiresAt <= now()) return null
      return renderCourseGradeVerificationFrame({ origin, captchaId, challengeId })
    },
  }
}

export function renderCourseGradeVerificationFrame({ origin, captchaId, challengeId }) {
  const nonce = randomBytes(18).toString('base64')
  const geetest = 'https://*.geetest.com https://*.geevisit.com'
  return {
    headers: {
      'Content-Type': 'text/html; charset=utf-8',
      'Content-Security-Policy': `default-src 'none'; script-src 'nonce-${nonce}' ${geetest}; style-src 'unsafe-inline' ${geetest}; connect-src ${geetest}; img-src data: blob: ${geetest}; font-src ${geetest}; frame-src ${geetest}; frame-ancestors ${origin}; form-action 'none'; base-uri 'none'`,
    },
    html: `<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>人机验证</title>
<style>html{color-scheme:light dark}html,body{margin:0;background:transparent}</style>
</head><body>
<script nonce="${nonce}">
const send = data => parent.postMessage({ source: 'course-grade-verification', challengeId: ${JSON.stringify(challengeId)}, ...data }, ${JSON.stringify(origin)})
document.addEventListener('keydown', event => {
  if (event.key === 'Escape') {
    event.preventDefault()
    send({ type: 'cancelled' })
  }
})
const script = document.createElement('script')
script.src = 'https://static.geetest.com/v4/gt4.js'
script.onerror = () => send({ type: 'error' })
script.onload = () => {
  try {
    window.initGeetest4({ captchaId: ${JSON.stringify(captchaId)}, product: 'bind', language: 'zho', protocol: 'https://', hideSuccess: true }, captcha => {
      captcha.onReady(() => {
        send({ type: 'ready' })
        captcha.showCaptcha()
      }).onSuccess(() => {
        const proof = captcha.getValidate()
        if (!proof) return send({ type: 'error' })
        const { lot_number, captcha_output, pass_token, gen_time } = proof
        send({ type: 'verified', proof: { lot_number, captcha_output, pass_token, gen_time: String(gen_time) } })
      }).onError(() => send({ type: 'error' })).onClose(() => send({ type: 'cancelled' }))
    })
  } catch { send({ type: 'error' }) }
}
document.head.append(script)
</script></body></html>`,
  }
}
