import assert from 'node:assert/strict'
import { randomBytes } from 'node:crypto'
import { mkdtempSync, readFileSync, rmSync, rmdirSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import test from 'node:test'
import { CookieJar } from 'tough-cookie'
import { createAcademicStore, ACADEMIC_TTL } from '../server/utils/academic-store.mjs'
import { openAcademicSessionStorage } from '../server/utils/academic-session-storage.mjs'
import { restoreSchoolTeachingSession } from '../server/utils/school-teaching-session.mjs'

const wiki = 'https://wiki.example.org'
const teaching = 'https://bkjx.wust.edu.cn/jsxsd/sso.jsp'
const auth = 'https://auth.wust.edu.cn/lyuapServer'
const gradeTable = '<table><tr><th>课程名称</th><th>成绩</th></tr><tr><td>测试课程</td><td>90</td></tr></table>'
const call = (store, action, token, origin = wiki, resource) => store.handle({
  body: { action, resource, sessionPolicy: 'school' },
  authorization: token ? 'Bearer ' + token : '',
  origin,
})

function fixture(t, fetchImpl) {
  const directory = mkdtempSync(join(tmpdir(), 'wust-academic-test-'))
  const keyFile = join(directory, 'key')
  writeFileSync(keyFile, randomBytes(32), { mode: 0o600 })
  const jar = new CookieJar()
  jar.setCookieSync('JSESSIONID=fixture-old-cookie; Path=/jsxsd; Secure; HttpOnly', teaching)
  let time = 1_000
  let openStore
  t.after(() => {
    openStore?.dispose()
    for (const file of ['key', 'academic-sessions.sqlite', 'academic-sessions.sqlite-wal', 'academic-sessions.sqlite-shm']) {
      rmSync(join(directory, file), { force: true })
    }
    rmdirSync(directory)
  })
  return {
    directory,
    keyFile,
    advance(delta) { time += delta },
    boot() {
      openStore?.dispose()
      openStore = undefined
      openStore = createAcademicStore({
        now: () => time,
        storage: openAcademicSessionStorage(directory, keyFile),
        restoreAdapter: snapshot => restoreSchoolTeachingSession(snapshot, fetchImpl),
        adapterFactory: () => ({
          async start() { return { state: 'waiting', qr: 'synthetic-qr' } },
          async poll() { return { state: 'authenticated' } },
          snapshotTeaching() { return { service: teaching, tgt: 'TGT-fixture-grant', cookies: jar.serializeSync() } },
          close() {},
        }),
      })
      return openStore
    },
  }
}

async function login(store) {
  const token = (await call(store, 'start')).data.sessionToken
  const result = await call(store, 'poll', token)
  assert.equal(result.data.state, 'authenticated')
  return token
}

test('persisted login survives closing the service, renews an expired teaching cookie once, and stays revoked after logout', async t => {
  let ticketRequests = 0
  const testStore = fixture(t, async (url, options) => {
    if (url.endsWith('/cjcx_list')) {
      const cookie = options.headers.get('cookie')
      if (cookie === 'JSESSIONID=fixture-new-cookie') return new Response(gradeTable)
      assert.equal(cookie, 'JSESSIONID=fixture-old-cookie')
      return Response.redirect(auth + '/login')
    }
    if (url === auth + '/login') {
      assert.equal(options.headers.get('cookie'), null)
      return new Response('<title>登录</title>')
    }
    if (url === auth + '/v1/tickets/TGT-fixture-grant') {
      ticketRequests++
      assert.equal(new URLSearchParams(options.body).get('service'), teaching)
      assert.equal(options.headers.get('cookie'), null)
      return new Response('ST-fixture-ticket')
    }
    if (url === teaching + '?ticket=ST-fixture-ticket') {
      return new Response('signed in', { headers: { 'Set-Cookie': 'JSESSIONID=fixture-new-cookie; Path=/jsxsd; Secure; HttpOnly' } })
    }
    assert.fail('unexpected upstream request')
  })
  const initial = testStore.boot()
  const pending = (await call(initial, 'start')).data.sessionToken
  const token = await login(initial)
  testStore.advance(3 * ACADEMIC_TTL)
  let restored = testStore.boot()
  assert.equal((await call(restored, 'inspect', pending)).status, 401)
  assert.equal((await call(restored, 'inspect', token, 'https://different.example.org')).status, 401)
  const restoredView = (await call(restored, 'inspect', token)).data
  assert.equal(restoredView.state, 'authenticated')
  assert.equal(restoredView.schoolManaged, true)
  assert.ok(restoredView.expiresAt > 4 * ACADEMIC_TTL)
  assert.deepEqual((await call(restored, 'query', token, wiki, 'grades')).data.result.courses.map(x => x.name), ['测试课程'])
  assert.equal(ticketRequests, 1)
  restored = testStore.boot()
  assert.equal((await call(restored, 'query', token, wiki, 'grades')).data.state, 'complete')
  assert.equal(ticketRequests, 1)
  for (const file of ['academic-sessions.sqlite', 'academic-sessions.sqlite-wal']) {
    const contents = readFileSync(join(testStore.directory, file))
    for (const forbidden of [token, 'TGT-fixture-grant', 'fixture-new-cookie', '测试课程', 'synthetic-qr']) assert.equal(contents.includes(forbidden), false)
  }
  assert.equal((await call(restored, 'logout', token)).status, 200)
  assert.equal((await call(testStore.boot(), 'inspect', token)).status, 401)
})

test('temporary renewal failure keeps the session, while explicit school re-verification revokes it', async t => {
  let failureStatus = 503
  const testStore = fixture(t, async url => {
    if (url.endsWith('/cjcx_list')) return Response.redirect(auth + '/login')
    if (url === auth + '/login') return new Response('<title>登录</title>')
    if (url.startsWith(auth + '/v1/tickets/')) {
      return failureStatus
        ? new Response('', { status: failureStatus })
        : Response.json({ meta: { success: false }, data: { code: 'TWOVERIFY' } })
    }
    assert.fail('unexpected upstream request')
  })
  const token = await login(testStore.boot())
  const restored = testStore.boot()
  assert.equal((await call(restored, 'query', token, wiki, 'grades')).status, 502)
  assert.equal((await call(restored, 'inspect', token)).status, 200)
  failureStatus = 0
  assert.equal((await call(restored, 'query', token, wiki, 'grades')).status, 401)
  assert.equal((await call(testStore.boot(), 'inspect', token)).status, 401)
})

test('an idle session evicted from memory remains usable and can be revoked directly on disk', async t => {
  const testStore = fixture(t, async () => assert.fail('unexpected upstream request'))
  const store = testStore.boot()
  const first = await login(store)
  for (let i = 0; i < 200; i++) await login(store)
  const second = testStore.boot()
  assert.equal((await call(second, 'inspect', first)).data.schoolManaged, true)
  const third = testStore.boot()
  assert.equal((await call(third, 'logout', first, 'https://different.example.org')).status, 401)
  assert.equal((await call(third, 'logout', first)).status, 200)
  assert.equal((await call(testStore.boot(), 'inspect', first)).status, 401)
})
