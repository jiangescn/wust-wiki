import test from 'node:test'
import assert from 'node:assert/strict'
import { createLoginAdapter } from '../server/utils/login-template-adapters.mjs'
import { createAcademicStore } from '../server/utils/academic-store.mjs'
import { createSchoolPasswordAdapter } from '../server/utils/school-password.mjs'
import { restoreSchoolTeachingSession } from '../server/utils/school-teaching-session.mjs'
import { readPreviewStudentId } from './dev-academic-identity.mjs'

const auth = 'https://auth.wust.edu.cn'
const teaching = 'https://bkjx.wust.edu.cn'
const service = teaching + '/jsxsd/sso.jsp'
const loginPage = '<form id="pwdFromId" method="post"><input type="hidden" name="lt" value="">' +
  '<input type="hidden" name="execution" value="fixture-execution"><input type="hidden" name="dllt" value="generalLogin">' +
  '<input type="hidden" name="_eventId" value="submit"></form>'
const payload = Buffer.from('iVBORw0KGgo=', 'base64')
const token = 'fixture-qrcode-uuid'
const timetable = '<table id="kbtable"><tr><th></th>' +
  [...'一二三四五六日'].map(day => '<th>星期' + day + '</th>').join('') +
  '</tr><tr><th>1-2小节</th>' + '<td><div class="kbcontent"></div></td>'.repeat(7) + '</tr></table>'

function schoolFixture({ denied = false, timetableHtml = timetable } = {}) {
  let scanStatus = '0'
  let studentId = 'demo-001'
  let profileUnavailable = false
  let timetableVisits = 0
  let scheduleExpired = false
  let cookieExpired = false
  let teacherVisits = 0
  let renewals = 0
  return {
    scan(status) { scanStatus = status },
    expireSchedule() { scheduleExpired = true },
    expirePortal() { cookieExpired = true },
    setStudentId(value) { studentId = value },
    setProfileUnavailable(value) { profileUnavailable = value },
    get renewals() { return renewals },
    get teacherVisits() { return teacherVisits },
    get timetableVisits() { return timetableVisits },
    async fetch(url, options) {
      const { origin, pathname, searchParams } = new URL(url)
      const cookie = options.headers.get('cookie') || ''
      if (origin === auth && pathname === '/lyuapServer/login') {
        assert.equal(searchParams.get('service'), service)
        return Response.redirect(auth + '/authserver/login?service=' + encodeURIComponent(service))
      }
      if (origin === auth && pathname === '/authserver/login') {
        assert.equal(searchParams.get('service'), service)
        if (options.method === 'POST') {
          assert.equal(searchParams.get('display'), 'qrLogin')
          assert.match(cookie, /JSESSIONID=school-request/)
          assert.deepEqual(Object.fromEntries(new URLSearchParams(options.body)), {
            lt: '', execution: 'fixture-execution', cllt: 'qrLogin', dllt: 'generalLogin',
            _eventId: 'submit', rmShown: '1', uuid: token,
          })
          return new Response(null, {
            status: 302,
            headers: [
              ['Location', (denied ? teaching + '/jsxsd/other.jsp' : service) + '?ticket=ST-fixture-login'],
              ['Set-Cookie', 'ignored=fixture; Domain=edu.cn; Path=/; Secure'],
              ['Set-Cookie', 'CASTGC=school-grant; Path=/authserver; Secure; HttpOnly'],
            ],
          })
        }
        if (cookie.includes('CASTGC=school-grant')) {
          renewals++
          if (!cookieExpired) return Response.redirect(service + '?ticket=ST-fixture-renewal')
        }
        return new Response(loginPage, { headers: { 'Set-Cookie': 'JSESSIONID=school-request; Path=/authserver; Secure' } })
      }
      if (origin === auth && pathname.startsWith('/authserver/qrCode/')) {
        assert.match(cookie, /JSESSIONID=school-request/)
        if (pathname.endsWith('/getToken')) return new Response(token)
        assert.equal(searchParams.get('uuid'), token)
        return pathname.endsWith('/getCode') ? new Response(payload) : new Response(scanStatus)
      }
      if (origin === teaching) {
        teacherVisits++
        assert.doesNotMatch(cookie, /CASTGC|JSESSIONID=school-request|ignored=/)
        assert.equal(options.method, 'GET')
        if (pathname === '/jsxsd/sso.jsp') {
          assert.match(searchParams.get('ticket'), /^ST-fixture-(login|renewal)$/)
          scheduleExpired = false
          return new Response('', { headers: { 'Set-Cookie': 'JSESSIONID=teaching-session; Path=/jsxsd; Secure' } })
        }
        assert.match(cookie, /JSESSIONID=teaching-session/)
        if (scheduleExpired) return Response.redirect(auth + '/authserver/login?service=' + encodeURIComponent(service))
        if (pathname === '/jsxsd/grxx/xsxx') {
          if (profileUnavailable) return new Response('', { status: 503 })
          return new Response(`<table id="xjkpTable"><tr><td>学号：<span>${studentId}</span></td></tr></table>`)
        }
        if (pathname === '/jsxsd/kscj/cjcx_list') {
          return new Response('<table><tr><th>课程名称</th><th>成绩</th></tr><tr><td>模拟课程</td><td>90</td></tr></table>')
        }
        timetableVisits++
        return new Response(timetableHtml)
      }
      assert.fail('Unexpected upstream route')
    },
  }
}

async function signInToIdentityPreview(t, school) {
  const store = createAcademicStore({
    adapterFactory: () => createLoginAdapter('wust', school.fetch, { authenticateOnly: true, readIdentity: readPreviewStudentId }),
  })
  t.after(() => store.dispose())
  const origin = 'http://localhost:3017'
  const { data: { sessionToken } } = await store.handle({ origin, body: { action: 'start' } })
  const call = (action, resource) => store.handle({ origin, authorization: `Bearer ${sessionToken}`, body: { action, resource } })
  school.scan('1')
  const login = await call('poll')
  assert.equal(login.status, 200)
  assert.equal(login.data.state, 'authenticated')
  assert.doesNotMatch(JSON.stringify(login.data), /demo-001/)
  return call
}

test('identity preview authenticates without parsing the timetable and can read grades after renewal', async t => {
  const school = schoolFixture({ timetableHtml: '<p>Changed timetable format</p>' })
  const call = await signInToIdentityPreview(t, school)
  assert.equal(school.timetableVisits, 0)
  assert.equal((await call('query', 'schedule')).data.state, 'needs_adapter')
  school.expireSchedule()
  const grades = await call('query', 'grades')
  assert.equal(grades.data.result.courses[0].name, '模拟课程')
  assert.equal(school.renewals, 1)
})

test('identity preview never reads grades from a renewed session before checking its account', async t => {
  const school = schoolFixture()
  const call = await signInToIdentityPreview(t, school)
  school.expireSchedule()
  school.setProfileUnavailable(true)
  assert.equal((await call('query', 'grades')).status, 502)
  school.setProfileUnavailable(false)
  school.setStudentId('demo-002')
  const grades = await call('query', 'grades')
  assert.equal(grades.status, 401)
  assert.equal(grades.data.result, undefined)
  assert.equal((await call('inspect')).status, 401)
  assert.equal(school.renewals, 1)
})

test('modern school QR grants a teaching session and renews it from the persisted school cookie', async t => {
  const school = schoolFixture()
  const adapter = createLoginAdapter('wust', school.fetch, { authenticateOnly: true })
  t.after(() => adapter.close())
  const opening = await adapter.start()
  assert.deepEqual(Object.keys(opening).sort(), ['lifetime', 'message', 'qr', 'schoolLoginUrl', 'state'])
  assert.equal(opening.state, 'waiting')
  const schoolLoginUrl = new URL(opening.schoolLoginUrl)
  assert.equal(schoolLoginUrl.origin, auth)
  assert.equal(schoolLoginUrl.pathname, '/authserver/qrCode/qrCodeLogin.do')
  assert.equal(schoolLoginUrl.searchParams.get('uuid'), token)
  assert.equal((await adapter.poll()).state, 'waiting')
  school.scan('2')
  assert.equal((await adapter.poll()).state, 'scanned')
  school.scan('1')
  assert.deepEqual(await adapter.poll(), { state: 'authenticated', message: '' })
  const snapshot = adapter.snapshotTeaching()
  assert.deepEqual(snapshot.cookies.cookies.map(cookie => cookie.key).sort(), ['CASTGC', 'JSESSIONID'])
  const restored = restoreSchoolTeachingSession(snapshot, school.fetch)
  t.after(() => restored.close())
  school.expireSchedule()
  assert.equal((await restored.read('schedule')).state, 'complete')
  assert.ok(school.renewals >= 1)
  school.expireSchedule()
  school.expirePortal()
  assert.equal((await restored.read('schedule')).state, 'needs_action')
})

test('modern QR rejects expiry and never sends a school ticket to an unrelated teaching path', async t => {
  const school = schoolFixture({ denied: true })
  const adapter = createLoginAdapter('wust', school.fetch, { authenticateOnly: true })
  t.after(() => adapter.close())
  await adapter.start()
  school.scan('3')
  assert.equal((await adapter.poll()).state, 'expired')
  await adapter.start()
  school.scan('1')
  assert.equal((await adapter.poll()).state, 'needs_action')
  assert.equal(school.teacherVisits, 0)
})

test('legacy password start requests user verification when the school serves the modern portal', async t => {
  const school = schoolFixture()
  const adapter = createSchoolPasswordAdapter(school.fetch)
  t.after(() => adapter.close())
  const result = await adapter.startPassword()
  assert.equal(result.status, 422)
  assert.equal(result.code, 'school_verification_required')
})
