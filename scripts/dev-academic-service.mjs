// Local development only: keep login sessions alive across Nuxt hot updates.
// School cookies stay in this process, never on disk. This file is not packaged for deployment.
import { createServer } from 'node:http'
import { stat } from 'node:fs/promises'
import { createAcademicStore } from '../server/utils/academic-store.mjs'
import { createLoginAdapter } from '../server/utils/login-template-adapters.mjs'
import { readPreviewStudentId } from './dev-academic-identity.mjs'
import { COURSE_GRADE_STATS_BODY_LIMIT, COURSE_GRADE_STATS_PATH, createCourseGradeStats } from '../server/utils/course-grade-stats.mjs'
const gradeModule = new URL('../server/utils/school-grades.mjs', import.meta.url)
const identityPreview = process.env.WIKI_ACADEMIC_IDENTITY_PREVIEW === '1'
const store = createAcademicStore({ adapterFactory: () => createLoginAdapter('wust', fetch, {
  authenticateOnly: true,
  readIdentity: identityPreview ? readPreviewStudentId : undefined,
  async readGrades(client) {
    const version = (await stat(gradeModule)).mtimeMs
    return (await import(`${gradeModule.href}?v=${version}`)).readSchoolGrades(client)
  },
}) })
const port = process.env.PORT || '3017'
const origins = new Set([`http://127.0.0.1:${port}`, `http://localhost:${port}`, ...(process.env.WIKI_LOGIN_LAN_HOSTS || '').split(',').filter(Boolean).map(host => 'http://' + host)])
const courseGradeStats = createCourseGradeStats({ academicStore: store })
const server = createServer(async (req, res) => {
  const send = (status, data) => { res.writeHead(status, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' }); res.end(JSON.stringify(data)) }
  try {
    const url = new URL(req.url, 'http://127.0.0.1')
    const isCourseStats = url.pathname === COURSE_GRADE_STATS_PATH
    if (isCourseStats && req.method === 'GET') {
      const parent = url.searchParams.get('parent')
      const frame = origins.has(parent) && courseGradeStats.frame({ origin: parent, challengeId: url.searchParams.get('challenge') })
      if (!frame) return send(404, {})
      res.writeHead(200, { ...frame.headers, 'Cache-Control': 'no-store' })
      return res.end(frame.html)
    }
    if (req.method !== 'POST' || (!isCourseStats && req.url !== '/api/academic') || !origins.has(req.headers.origin)) return send(403, {})
    const limit = isCourseStats ? COURSE_GRADE_STATS_BODY_LIMIT : 2048
    const chunks = []
    let size = 0
    for await (const chunk of req) {
      size += chunk.length
      if (size > limit) return send(413, {})
      chunks.push(chunk)
    }
    const target = isCourseStats ? courseGradeStats : store
    const reply = await target.handle({ body: JSON.parse(Buffer.concat(chunks).toString('utf8')), authorization: req.headers.authorization, origin: req.headers.origin })
    send(reply.status, reply.data)
  } catch { send(502, { message: '本地查询服务暂不可用。' }) }
})
server.listen(Number(process.env.WIKI_ACADEMIC_DEV_PORT), '127.0.0.1', () => {
  console.log(identityPreview ? 'Local academic identity preview ready' : 'Local academic session service ready')
})
for (const signal of ['SIGINT', 'SIGTERM']) process.on(signal, () => { store.dispose(); server.close(); server.closeAllConnections() })
