import test from 'node:test'
import assert from 'node:assert/strict'
import { createHmac } from 'node:crypto'
import { once } from 'node:events'
import { mkdtemp, rmdir, unlink, writeFile } from 'node:fs/promises'
import { request } from 'node:http'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { createScheduleServer } from '../server/schedule-service.mjs'
import { createAcademicStore } from '../server/utils/academic-store.mjs'
import { createCourseGradeStats } from '../server/utils/course-grade-stats.mjs'

const origin = 'https://wiki.example.test'
const api = '/api/course-grade-stats'
const captchaId = '1234567890abcdef1234567890abcdef'
const proof = { lot_number: 'sample-verification', captcha_output: 'output', pass_token: 'accepted', gen_time: '1796475377' }
const target = { teacherName: '测试教师', courseName: '线性代数' }
const other = { teacherName: '测试教师', courseName: '线性代数实验' }
const historicTerm = '2025-2026-2'
const historicCourse = { teacherName: '另一教师', courseName: '往期课程' }
const schoolTerms = ['2026-2027-1', historicTerm, '2025-2026-1']
const stats = { available: true, mean: 87.5, passRate: .95, fullGpaRate: .4, sampleSize: 20, median: 90, maxScore: 100 }

test('the service loads credentials from its mounted file and fails safely on invalid configuration', async t => {
  const directory = await mkdtemp(join(tmpdir(), 'course-grade-stats-'))
  const credentialsFile = join(directory, 'credentials.json')
  t.after(async () => { await unlink(credentialsFile); await rmdir(directory) })
  await writeFile(credentialsFile, JSON.stringify({ token: 'wh_gs_from_file', captchaId, captchaKey: 'fixture-key' }))
  const service = createCourseGradeStats({
    credentialsFile,
    token: 'wh_gs_old',
    async fetcher(_url, options) {
      assert.equal(options.headers.Authorization, 'Bearer wh_gs_from_file')
      return Response.json({ code: 200, data: { items: [target] } })
    },
  })
  assert.deepEqual(await service.handle({ body: { action: 'directory', teacherName: target.teacherName }, origin }), {
    status: 200,
    data: { courses: [target] },
  })
  await writeFile(credentialsFile, '{"token":"wh_gs_from_file"}')
  assert.throws(() => createCourseGradeStats({ credentialsFile }), /^Error: Invalid course grade statistics credentials$/)
  await writeFile(credentialsFile, 'wh_gs_from_file')
  assert.throws(() => createCourseGradeStats({ credentialsFile }), /^Error: Could not read course grade statistics credentials$/)
})

async function fixture(t, extraCourses = [], { grades = [], extraHistoryLessons = [], availableTerms = schoolTerms, courseStatsRateLimit } = {}) {
  let time = 1796475377000
  const calls = []
  const scheduleReads = []
  let gradeReads = 0
  const academicStore = createAcademicStore({
    now: () => time,
    adapterFactory: () => ({
      async start() { return { state: 'waiting', qr: 'test' } },
      async poll() { return { state: 'authenticated' } },
      async read(resource, term) {
        if (resource === 'grades') {
          gradeReads++
          return { state: 'complete', result: { provider: 'wust', courses: grades } }
        }
        assert.equal(resource, 'schedule')
        scheduleReads.push(term)
        if (term) return { state: 'complete', result: { schoolYear: term.slice(0, 9), semester: Number(term.at(-1)), schoolTerms: availableTerms, lessons: [
          { name: historicCourse.courseName, teacher: historicCourse.teacherName, location: '测试教室' },
          ...extraHistoryLessons,
        ] } }
        return { state: 'complete', result: { schoolYear: '2026-2027', semester: 1, schoolTerms: availableTerms, lessons: [
          { name: target.courseName, teacher: '测试教师、合教教师', location: '测试教室' },
          { name: target.courseName, teacher: target.teacherName },
        ] } }
      },
      close() {},
    }),
  })
  const courseGradeStats = createCourseGradeStats({
    academicStore, captchaId, captchaKey: 'fixture-captcha-key', token: 'wh_gs_fixture', now: () => time,
    async fetcher(url, options) {
      calls.push({ hostname: url.hostname, params: Object.fromEntries(url.searchParams) })
      if (url.hostname === 'gcaptcha4.geetest.com') {
        assert.equal(url.searchParams.get('captcha_id'), captchaId)
        assert.equal(options.body.get('sign_token'), createHmac('sha256', 'fixture-captcha-key').update(options.body.get('lot_number')).digest('hex'))
        return Response.json({ status: 'success', result: options.body.get('pass_token') === 'accepted' ? 'success' : 'fail' })
      }
      assert.equal(options.headers.Authorization, 'Bearer wh_gs_fixture')
      if (url.searchParams.get('term') === schoolTerms[0]) {
        return Response.json({ code: 200, data: { items: [] } })
      }
      const items = [
        { ...target, ...stats }, { ...other, ...stats },
        { ...target, teacherName: '合教教师', available: false, mean: 0, passRate: 0, fullGpaRate: 0, sampleSize: 2 },
        ...extraCourses.map(course => ({ ...course, ...stats })),
      ]
      // Include adjacent courses and teachers even for a targeted lookup.
      return Response.json({ code: 200, data: { items } })
    },
  })
  const server = createScheduleServer({ origin: 'https://schedule.example.test', allowedOrigins: [origin], academicStore, courseGradeStats, courseStatsRateLimit })
  server.listen(0, '127.0.0.1')
  await once(server, 'listening')
  t.after(() => new Promise(resolve => server.close(resolve)))

  function http(path, body, headers = {}) {
    return new Promise((resolve, reject) => {
      const req = request({ hostname: '127.0.0.1', port: server.address().port, path, method: body ? 'POST' : 'GET', headers: {
        Host: 'schedule.example.test', Origin: origin, 'Content-Type': 'application/json', ...headers,
      } }, async res => {
        const chunks = []
        for await (const chunk of res) chunks.push(chunk)
        const text = Buffer.concat(chunks).toString('utf8')
        resolve({ status: res.statusCode, headers: res.headers, text, json: () => JSON.parse(text) })
      })
      req.on('error', reject)
      req.end(body ? JSON.stringify(body) : undefined)
    })
  }
  return { calls, scheduleReads, gradeReads: () => gradeReads, http, post: (body, headers) => http(api, body, headers), advance: ms => { time += ms } }
}

test('pausing the course statistics rate limit leaves the academic rate limit in effect', async t => {
  const { post, http } = await fixture(t, [], { courseStatsRateLimit: false })
  for (let i = 0; i < 61; i++) {
    assert.equal((await post({ action: 'directory', teacherName: target.teacherName })).status, 200)
  }
  for (let i = 0; i < 180; i++) {
    assert.equal((await http('/api/academic', { action: 'inspect' })).status, 401)
  }
  assert.equal((await http('/api/academic', { action: 'inspect' })).status, 429)
  assert.equal((await post({ action: 'directory', teacherName: target.teacherName })).status, 200)
})

test('the teacher directory returns names only and the verification frame belongs to its Wiki origin', async t => {
  const { calls, http, post } = await fixture(t)
  assert.equal((await post({ action: 'directory', teacherName: '' })).status, 400)
  assert.equal((await post({ action: 'directory', teacherName: target.teacherName }, { Origin: 'https://other.example.test' })).status, 403)
  const directory = await post({ action: 'directory', teacherName: target.teacherName })
  assert.equal(directory.status, 200)
  assert.equal(directory.headers['cache-control'], 'private, no-store')
  assert.deepEqual(directory.json(), { courses: [target, other] })
  assert.deepEqual(calls[0].params, { teacherName: target.teacherName })

  const challenge = (await post({ action: 'challenge', ...target })).json()
  assert.deepEqual(challenge, { challengeId: challenge.challengeId, captchaId })
  const { challengeId } = challenge
  const framePath = parent => `${api}?${new URLSearchParams({ parent, challenge: challengeId })}`
  assert.equal((await http(framePath('https://other.example.test'))).status, 404)
  const frame = await http(framePath(origin))
  assert.equal(frame.status, 200)
  assert.match(frame.headers['content-security-policy'], /frame-ancestors https:\/\/wiki\.example\.test/)
  assert.match(frame.text, /static\.geetest\.com\/v4\/gt4\.js/)
  assert.doesNotMatch(frame.text, /wh_gs_fixture|fixture-captcha-key/)
})

test('a course keyword lists matching courses and their teachers without exposing statistics', async t => {
  const { calls, post } = await fixture(t)
  const directory = await post({ action: 'directory', courseName: '线性代数' })
  assert.equal(directory.status, 200)
  assert.deepEqual(new Set(directory.json().courses), new Set([target, other, { ...target, teacherName: '合教教师' }]))
  assert.deepEqual(calls[0].params, { courseName: '线性代数' })
  assert.deepEqual((await post({ action: 'directory', courseName: '实验' })).json().courses, [other])
  assert.equal((await post({ action: 'directory', courseName: '' })).status, 400)
})

test('ordinary search merges teacher and course matches and deduplicates the same pair', async t => {
  const shared = { ...target, courseName: '测试教师专题' }
  const byCourse = { courseName: '测试教师讲座', teacherName: '其他教师' }
  const { calls, post } = await fixture(t, [shared, byCourse])
  const directory = await post({ action: 'directory', keyword: '测试教师' })
  assert.equal(directory.status, 200)
  assert.equal(directory.json().courses.length, 4)
  assert.deepEqual(new Set(directory.json().courses), new Set([target, other, shared, byCourse]))
  assert.deepEqual(calls.map(call => call.params), [{ teacherName: '测试教师' }, { courseName: '测试教师' }])
  assert.equal((await post({ action: 'directory', keyword: '测试教师', courseName: '线性代数' })).status, 400)
})

test('a teacher followed by a course keyword uses one combined upstream search when it matches', async t => {
  const { calls, post } = await fixture(t)
  const directory = await post({ action: 'directory', keyword: ' 测试教师　 线性代数 ' })
  assert.equal(directory.status, 200)
  assert.deepEqual(directory.json().courses, [target, other])
  assert.deepEqual(calls.map(call => call.params), [{ teacherName: '测试教师', courseName: '线性代数' }])
})

test('reverse combination preserves a multiword course keyword before the teacher name', async t => {
  const englishCourse = { courseName: 'Data Structures and Algorithms', teacherName: '外语教师' }
  const { calls, post } = await fixture(t, [englishCourse])
  const directory = await post({ action: 'directory', keyword: 'Data Structures　外语教师' })
  assert.equal(directory.status, 200)
  assert.deepEqual(directory.json().courses, [englishCourse])
  assert.deepEqual(calls.map(call => call.params), [
    { teacherName: 'Data', courseName: 'Structures　外语教师' }, { teacherName: '外语教师', courseName: 'Data Structures' },
  ])
})

test('an unmatched split falls back to the whole input for course names with spaces', async t => {
  const englishCourse = { courseName: 'Data Structures and Algorithms', teacherName: '外语教师' }
  const { calls, post } = await fixture(t, [englishCourse])
  const directory = await post({ action: 'directory', keyword: 'Data Structures' })
  assert.equal(directory.status, 200)
  assert.deepEqual(directory.json().courses, [englishCourse])
  assert.deepEqual(calls.map(call => call.params), [
    { teacherName: 'Data', courseName: 'Structures' }, { teacherName: 'Structures', courseName: 'Data' },
    { teacherName: 'Data Structures' }, { courseName: 'Data Structures' },
  ])
})

test('a challenge returns one exact course and semester and consumes a verification only once', async t => {
  const { calls, post } = await fixture(t)
  const { challengeId } = (await post({ action: 'challenge', ...target, term: '2025-2026-2' })).json()
  const { challengeId: next } = (await post({ action: 'challenge', ...other })).json()
  assert.equal((await post({ action: 'query', challengeId })).status, 403)
  const results = await Promise.all([
    post({ action: 'query', challengeId, proof, ...other }),
    post({ action: 'query', challengeId, proof }),
  ])
  assert.deepEqual(results.map(result => result.status).sort(), [200, 403])
  assert.deepEqual(results.find(result => result.status === 200).json(), { stats: { status: 'available', mean: 87.5, median: 90, passRate: .95, fullGpaRate: .4 } })
  assert.equal((await post({ action: 'query', challengeId: next, proof })).status, 403)
  assert.equal(calls.length, 2)
  assert.deepEqual(calls[1].params, { ...target, term: '2025-2026-2' })
})

test('failed or expired verification leaves statistics inaccessible', async t => {
  const { calls, post, advance } = await fixture(t)
  const { challengeId } = (await post({ action: 'challenge', ...target })).json()
  assert.equal((await post({ action: 'query', challengeId, proof: { ...proof, pass_token: 'rejected' } })).status, 403)
  assert.deepEqual(calls.map(call => call.hostname), ['gcaptcha4.geetest.com'])
  const { challengeId: expired } = (await post({ action: 'challenge', ...target })).json()
  advance(300_001)
  assert.equal((await post({ action: 'query', challengeId: expired, proof })).status, 403)
  assert.equal(calls.length, 1)
})

test('my courses uses the school session and returns only authenticated timetable pairs', async t => {
  const { calls, http, post } = await fixture(t)
  assert.equal((await post({ action: 'mine', courses: [target] })).status, 401)
  const { sessionToken } = (await http('/api/academic', { action: 'start' })).json()
  const auth = { Authorization: `Bearer ${sessionToken}` }
  assert.equal((await http('/api/academic', { action: 'poll' }, auth)).json().state, 'authenticated')
  const result = await post({ action: 'mine', courses: [other], term: '2025-2026-1' }, auth)
  assert.equal(result.status, 200)
  assert.deepEqual(result.json().result, { kind: 'current', schoolTerm: '2026-2027-1', schoolTerms, courseGradeStats: [
    { ...target, stats: { status: 'available', mean: 87.5, median: 90, passRate: .95, fullGpaRate: .4 } },
    { ...target, teacherName: '合教教师', stats: { status: 'insufficient' } },
  ] })
  assert.deepEqual(calls.map(call => call.params), [{ teacherName: target.teacherName }, { teacherName: '合教教师' }])
  await http('/api/academic', { action: 'logout' }, auth)
  assert.equal((await post({ action: 'mine' }, auth)).status, 401)
})

test('historical course lists use authenticated term-specific timetable reads and leave statistics behind verification', async t => {
  const { calls, scheduleReads, http, post } = await fixture(t)
  const request = { action: 'mine', scheduleTerm: historicTerm }
  assert.equal((await post(request)).status, 401)
  const { sessionToken } = (await http('/api/academic', { action: 'start' })).json()
  const auth = { Authorization: `Bearer ${sessionToken}` }
  assert.equal((await http('/api/academic', { action: 'poll' }, auth)).json().state, 'authenticated')
  assert.equal((await post({ action: 'mine', scheduleTerm: 'wrong-term' }, auth)).status, 400)
  assert.equal((await post({ action: 'mine' }, auth)).json().result.kind, 'current')
  const providerCount = calls.length
  const result = await post(request, auth)
  assert.equal(result.status, 200)
  assert.deepEqual(result.json().result, { kind: 'historical', schoolTerm: historicTerm, schoolTerms, courseGradeStats: [historicCourse] })
  assert.equal((await post({ ...request, scheduleTerm: '2025-2026-1' }, auth)).json().result.schoolTerm, '2025-2026-1')
  assert.equal((await post(request, auth)).json().result.schoolTerm, historicTerm)
  assert.deepEqual(scheduleReads, [undefined, historicTerm, '2025-2026-1'])
  assert.equal(calls.length, providerCount)
  const { challengeId } = (await post({ action: 'challenge', ...historicCourse, term: historicTerm })).json()
  assert.equal((await post({ action: 'query', challengeId })).status, 403)
  await http('/api/academic', { action: 'logout' }, auth)
  assert.equal((await post(request, auth)).status, 401)
})

test('an authenticated timeline pairs official grades by term and keeps historical statistics behind verification', async t => {
  const currentTerm = schoolTerms[0]
  const transcriptCourse = { term: currentTerm, name: target.courseName, code: 'MATH-TEST', score: '88' }
  const { calls, gradeReads, scheduleReads, http, post } = await fixture(t, [historicCourse], {
    grades: [
      transcriptCourse,
      { ...transcriptCourse, score: '92', attempt: '补考' },
      { ...transcriptCourse, term: historicTerm, score: '优秀' },
      { term: historicTerm, name: historicCourse.courseName, code: 'HIST-TEST', score: '未录入' },
      { term: '2025-2026-1', name: '独立修读', score: '通过' },
    ],
    extraHistoryLessons: [
      { name: '无考试课程', teacher: '任课教师' },
      { name: '无教师记录的课程' },
    ],
  })
  const action = { action: 'mine-timeline' }
  assert.equal((await post(action)).status, 401)
  const { sessionToken } = (await http('/api/academic', { action: 'start' })).json()
  const auth = { Authorization: `Bearer ${sessionToken}` }
  await http('/api/academic', { action: 'poll' }, auth)
  const reply = await post(action, auth)
  assert.equal(reply.status, 200)
  assert.equal(reply.headers['cache-control'], 'private, no-store')
  assert.doesNotMatch(reply.text, /MATH-TEST|HIST-TEST|location|测试教室|sampleSize/)
  const report = reply.json().result
  assert.equal(report.kind, 'timeline')
  assert.deepEqual(report.historyTerms, [historicTerm, '2025-2026-1'])
  assert.deepEqual(report.semesters[0].rows[0], {
    ...target, scores: [{ score: '88' }, { score: '92', attempt: '补考' }],
    stats: { status: 'available', mean: 87.5, median: 90, passRate: .95, fullGpaRate: .4 },
  })
  assert.equal(report.semesters[0].statsTerm, '')
  assert.deepEqual(report.semesters[1].rows[0], { courseName: target.courseName, teacherName: null, scores: [{ score: '优秀' }] })
  assert.ok(calls.every(call => !Object.hasOwn(call.params, 'term')))
  const providerCount = calls.length
  const history = (await post({ ...action, scheduleTerm: historicTerm }, auth)).json().result
  assert.equal(history.kind, 'timeline-term')
  assert.deepEqual(history.semester, { term: historicTerm, rows: [
    { ...historicCourse, scores: [{ score: '--' }] },
    { courseName: '无考试课程', teacherName: '任课教师' },
    { courseName: '无教师记录的课程', teacherName: null },
    { courseName: target.courseName, teacherName: null, scores: [{ score: '优秀' }] },
  ] })
  assert.equal(calls.length, providerCount)
  assert.equal(gradeReads(), 1)
  assert.deepEqual(scheduleReads, [undefined, historicTerm])

  const { challengeId } = (await post({ action: 'challenge', ...historicCourse, term: historicTerm })).json()
  assert.equal((await post({ action: 'query', challengeId })).status, 403)
  const verified = (await post({ action: 'query', challengeId, proof })).json()
  assert.deepEqual(verified, { stats: { status: 'available', mean: 87.5, median: 90, passRate: .95, fullGpaRate: .4 } })
  assert.deepEqual(calls.at(-1).params, { ...historicCourse, term: historicTerm })
  await http('/api/academic', { action: 'logout' }, auth)
  assert.equal((await post(action, auth)).status, 401)
})

test('same-term courses sharing a name keep their scores separate when the course IDs differ', async t => {
  const { http, post } = await fixture(t, [], { grades: [
    { term: schoolTerms[0], name: target.courseName, code: 'A', score: '76' },
    { term: schoolTerms[0], name: target.courseName, code: 'B', score: '91' },
  ] })
  const { sessionToken } = (await http('/api/academic', { action: 'start' })).json()
  const auth = { Authorization: `Bearer ${sessionToken}` }
  await http('/api/academic', { action: 'poll' }, auth)
  const rows = (await post({ action: 'mine-timeline' }, auth)).json().result.semesters[0].rows
  assert.equal(rows.filter(row => row.teacherName && row.scores).length, 0)
  assert.deepEqual(rows.filter(row => row.teacherName === null).map(row => row.scores[0].score), ['76', '91'])
})

test('a personal timeline only requests school terms from the earliest transcript term through the current term', async t => {
  const { http, post, scheduleReads } = await fixture(t, [], {
    availableTerms: ['2026-2027-2', ...schoolTerms, '2024-2025-2', '1999-2000-1'],
    grades: [
      { term: '2025-2026-1', name: '已修课程', score: '未录入' },
      { term: '', name: '学期未标注课程', score: '通过' },
    ],
  })
  const { sessionToken } = (await http('/api/academic', { action: 'start' })).json()
  const auth = { Authorization: `Bearer ${sessionToken}` }
  await http('/api/academic', { action: 'poll' }, auth)

  const { result } = (await post({ action: 'mine-timeline' }, auth)).json()
  assert.deepEqual(result.historyTerms, [historicTerm, '2025-2026-1'])
  assert.deepEqual(result.semesters.map(semester => semester.term), [schoolTerms[0], '2025-2026-1', ''])
  for (const scheduleTerm of result.historyTerms) {
    assert.equal((await post({ action: 'mine-timeline', scheduleTerm }, auth)).status, 200)
  }
  assert.deepEqual(scheduleReads, [undefined, historicTerm, '2025-2026-1'])
})

test('a student with no transcript terms can see current courses without querying the school term catalog', async t => {
  const { http, post } = await fixture(t)
  const { sessionToken } = (await http('/api/academic', { action: 'start' })).json()
  const auth = { Authorization: `Bearer ${sessionToken}` }
  await http('/api/academic', { action: 'poll' }, auth)

  const { result } = (await post({ action: 'mine-timeline' }, auth)).json()
  assert.deepEqual(result.historyTerms, [])
  assert.equal(result.semesters[0].rows[0].courseName, target.courseName)
})
