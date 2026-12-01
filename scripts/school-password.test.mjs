import test from 'node:test'
import assert from 'node:assert/strict'
import { once } from 'node:events'
import { request } from 'node:http'
import { createScheduleServer } from '../server/schedule-service.mjs'
import { createAcademicStore } from '../server/utils/academic-store.mjs'
import { createSchoolPasswordAdapter } from '../server/utils/school-password.mjs'

const origin = 'https://api.example.test'
const wiki = 'https://wiki.example.test'
const service = 'https://bkjx.wust.edu.cn/jsxsd/sso.jsp'
const password = 'fixture-password!'
const encrypted = '48b138c6c7c3735256b396b0190c72589b7fef019bb8bdd68ec7b2483962e2826c6b4249629bce0da16d17ae9f009be098a7adadb68ee2c622ee38eeef89f079459421e83befb0b1156e3c04ffa821bf3cdddd0706ce96a6384202e1a20c9d8ecc2e1dbf206b52346369858edc15f2fba408984d4d6d6efd45641269712a8815'
const captcha = 'data:image/png;base64,iVBORw0KGgo='
const timetable = '<table id="kbtable"><tr><th></th>' +
  [...'一二三四五六日'].map(day => '<th>星期' + day + '</th>').join('') +
  '</tr><tr><th>1-2小节</th>' + '<td><div class="kbcontent"></div></td>'.repeat(7) + '</tr></table>'
const grades = '<table><tr><th>课程名称</th><th>成绩</th><th>学分</th><th>绩点</th></tr><tr><td>测试课程</td><td>90</td><td>2</td><td>4</td></tr></table>'

async function runHttp(t, fetchImpl) {
  const store = createAcademicStore({ passwordAdapterFactory: () => createSchoolPasswordAdapter(fetchImpl) })
  const server = createScheduleServer({ origin, allowedOrigins: [wiki], academicStore: store })
  server.listen(0, '127.0.0.1')
  await once(server, 'listening')
  t.after(() => new Promise(resolve => server.close(resolve)))
  const url = 'http://127.0.0.1:' + server.address().port + '/api/academic'
  return async (body, sessionToken, requestOrigin = wiki) => {
    const headers = { Host: 'api.example.test', Origin: requestOrigin, 'Content-Type': 'application/json' }
    if (sessionToken) headers.Authorization = 'Bearer ' + sessionToken
    return new Promise((resolve, reject) => {
      const encoded = JSON.stringify(body)
      const req = request(url, { method: 'POST', headers: { ...headers, 'Content-Length': Buffer.byteLength(encoded) } }, res => {
        res.setEncoding('utf8')
        let text = ''
        res.on('data', chunk => { text += chunk })
        res.on('error', reject)
        res.on('end', () => {
          try {
            assert.equal(res.headers['cache-control'], 'private, no-store')
            resolve({ status: res.statusCode, data: JSON.parse(text) })
          } catch (err) { reject(err) }
        })
      })
      req.on('error', reject)
      req.end(encoded)
    })
  }
}

function schoolFixture(mode) {
  let attempts = 0
  let textSent = false
  let verified = false
  return async (url, options) => {
    const { pathname, searchParams, hostname } = new URL(url)
    if (pathname === '/lyuapServer/login') {
      assert.equal(searchParams.get('service'), service)
      return new Response('login', { headers: { 'Set-Cookie': 'CASSession=fixture-auth; Path=/lyuapServer; Secure; HttpOnly' } })
    }
    if (pathname.endsWith('/loginType')) return Response.json({ meta: { success: true }, data: { isVerifyCode: '1', captchaType: '1' } })
    if (pathname.endsWith('/kaptcha')) return Response.json({ uid: 'fixture-captcha-id', content: captcha })
    if (pathname.endsWith('/v1/tickets')) {
      assert.equal(hostname, 'auth.wust.edu.cn')
      assert.match(options.headers.get('cookie'), /CASSession=fixture-auth/)
      const form = new URLSearchParams(options.body)
      assert.equal(form.get('service'), service)
      assert.equal(form.get('password'), encrypted)
      assert.equal(form.get('loginType'), '')
      attempts++
      if (attempts === 1) {
        assert.equal(form.get('id'), 'fixture-captcha-id')
        assert.equal(form.get('code'), 'abcd')
      }
      if (mode === 'captcha-error') return Response.json({ data: { code: 'CODEFALSE' } })
      if (mode === 'sms' && !verified) return Response.json({ data: { code: 'TWOVERIFY', uid: 'fixture-verify-id', data: JSON.stringify({ phone: 'fixture-phone', twoVerifyType: '1' }) } })
      return Response.json({ ticket: 'fixture-school-ticket' })
    }
    if (pathname.endsWith('/mobile/generateCode')) {
      assert.equal(JSON.parse(options.body).mobile, 'fixture-phone')
      assert.match(options.headers.get('token'), /^[a-f0-9]+$/)
      textSent = true
      return Response.json({ meta: { success: true }, data: { sent: true } })
    }
    if (pathname.endsWith('/login/twoVertify')) {
      assert.ok(textSent)
      assert.equal(options.headers.get('vcodes'), 'fixture-verify-id')
      assert.equal(JSON.parse(options.body).credential, '123456')
      verified = true
      return Response.json({ meta: { success: true }, data: { flag: true } })
    }
    if (pathname === '/jsxsd/sso.jsp') {
      assert.equal(searchParams.get('ticket'), 'fixture-school-ticket')
      assert.equal(options.headers.get('cookie'), null)
      return new Response('teaching', { headers: { 'Set-Cookie': 'JSESSIONID=fixture-teaching; Path=/jsxsd; Secure; HttpOnly' } })
    }
    if (pathname.endsWith('/xskb_list.do') || pathname.endsWith('/cjcx_list')) {
      assert.equal(options.headers.get('cookie'), 'JSESSIONID=fixture-teaching')
      if (mode === 'no-teaching-session') return Response.redirect('https://auth.wust.edu.cn/lyuapServer/login?service=' + encodeURIComponent(service))
      return new Response(pathname.endsWith('/xskb_list.do') ? timetable : grades)
    }
    assert.fail('Unexpected upstream path ' + pathname)
  }
}

const credentials = { action: 'password_login', username: 'fixture-user', password, captchaCode: 'abcd' }

for (const mode of ['password', 'sms']) {
  test('HTTP ' + mode + ' login uses the same authorized session for timetable and grades', async t => {
    const post = await runHttp(t, schoolFixture(mode))
    const start = await post({ action: 'password_start' })
    assert.equal(start.status, 200)
    assert.equal(start.data.state, 'password_captcha')
    assert.equal(start.data.captcha, captcha)
    const token = start.data.sessionToken
    assert.match(token, /^[a-f0-9]{64}$/)
    assert.equal((await post({ action: 'query', resource: 'grades' }, token)).status, 409)
    assert.equal((await post(credentials, token, origin)).status, 401)
    let login = await post(credentials, token)
    if (mode === 'sms') {
      assert.equal(login.data.state, 'password_sms')
      assert.equal((await post({ action: 'password_verify', password, smsCode: '123456' }, token)).status, 409)
      assert.equal((await post({ action: 'password_send_code' }, token)).data.state, 'password_sms_sent')
      assert.equal((await post({ action: 'password_send_code' }, token)).status, 409)
      login = await post({ action: 'password_verify', password, smsCode: '123456' }, token)
    }
    assert.equal(login.status, 200)
    assert.equal(login.data.state, 'authenticated')
    assert.ok(login.data.expiresAt > start.data.expiresAt)
    for (const response of [start, login]) assert.doesNotMatch(JSON.stringify(response), /fixture-(user|password|school-ticket|captcha-id|phone|teaching)/)
    assert.equal((await post({ action: 'query', resource: 'schedule' }, token)).data.state, 'complete')
    assert.equal((await post({ action: 'query', resource: 'grades' }, token)).data.result.courses[0].name, '测试课程')
    assert.equal((await post({ action: 'logout' }, token)).status, 200)
    assert.equal((await post({ action: 'inspect' }, token)).status, 401)
  })
}

for (const [mode, status, code] of [
  ['captcha-error', 422, 'invalid_captcha'],
  ['no-teaching-session', 502, 'teaching_session_failed'],
]) {
  test('HTTP ' + mode + ' revokes the pending session', async t => {
    const post = await runHttp(t, schoolFixture(mode))
    const token = (await post({ action: 'password_start' })).data.sessionToken
    const result = await post(credentials, token)
    assert.equal(result.status, status)
    assert.equal(result.data.code, code)
    assert.equal((await post({ action: 'inspect' }, token)).status, 401)
  })
}
