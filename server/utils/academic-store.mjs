import { createHmac, randomBytes } from 'node:crypto'
import { createLoginAdapter } from './login-template-adapters.mjs'
import { createSchoolPasswordAdapter } from './school-password.mjs'
import { restoreSchoolTeachingSession } from './school-teaching-session.mjs'
import { isSchoolTerm } from './school-schedule.mjs'

const passwordSteps = new Map([
  ['password_login', ['password_ready', 'password_captcha']],
  ['password_send_code', ['password_sms']],
  ['password_verify', ['password_sms_sent']],
])
export const passwordActions = new Set(['password_start', ...passwordSteps.keys()])
const passwordAction = {
  password_login: 'loginPassword',
  password_send_code: 'sendPasswordSms',
  password_verify: 'verifyPasswordSms',
}

function validInput(value, limit) {
  return typeof value === 'string' && value.length > 0 && value.length <= limit && !/[\u0000-\u001f\u007f]/.test(value)
}

// The school's published RSA encoder handles byte-range characters predictably.
function validPassword(value) {
  return typeof value === 'string' && /^[\x21-\x7e\u00a1-\u00ff]{1,128}$/.test(value) && !/\s/.test(value)
}

function error(status, code, message) {
  return { status, data: { state: 'error', code, message } }
}

export const ACADEMIC_TTL = 24 * 60 * 60 * 1000
// Compatibility for native clients that require a numeric expiresAt.
const SCHOOL_MANAGED_EXPIRY = Date.UTC(9999, 11, 31)
export function createAcademicStore({
  adapterFactory = () => createLoginAdapter('wust', fetch, { authenticateOnly: true }),
  passwordAdapterFactory = () => createSchoolPasswordAdapter(fetch, now),
  now = Date.now,
  storage,
  restoreAdapter = restoreSchoolTeachingSession,
} = {}) {
  const sessions = new Map()
  const accountAttempts = new Map()
  const accountSalt = randomBytes(32)
  function makeRoom() {
    if (sessions.size < 200) return true
    for (const [token, s] of sessions) {
      if (!s.persisted || s.busy) continue
      sessions.delete(token)
      s.adapter.close()
      return true
    }
    return false
  }

  const expired = s => !s.persisted && now() >= s.expiresAt

  function save(token, s) {
    if (!storage || !s.adapter.snapshotTeaching) return
    storage.save(token, { origin: s.origin, expiresAt: s.expiresAt, teaching: s.adapter.snapshotTeaching() })
    s.persisted = true
  }

  function allowAccount(username) {
    const key = createHmac('sha256', accountSalt).update(username.toUpperCase()).digest('hex')
    const previous = accountAttempts.get(key)
    if (previous) {
      if (previous.count >= 5) return false
      previous.count++
      return true
    }
    if (accountAttempts.size >= 2048) return false
    accountAttempts.set(key, { count: 1, until: now() + 900_000 })
    return true
  }
  function remove(token) {
    const s = sessions.get(token)
    if (s?.persisted) storage.remove(token)
    sessions.delete(token)
    s?.adapter.close()
  }
  function sweep() {
    const time = now()
    for (const [token, s] of sessions) if (expired(s)) remove(token)
    for (const [hash, attempt] of accountAttempts) if (time >= attempt.until) accountAttempts.delete(hash)
  }
  const timer = setInterval(() => {
    try { sweep() } catch { /* Retry expiration cleanup on the next sweep. */ }
  }, 10_000)
  timer.unref?.()
  const view = (s, schoolPolicy) => ({
    state: s.state,
    message: s.message || '',
    expiresAt: s.persisted
      ? (s.password || schoolPolicy ? SCHOOL_MANAGED_EXPIRY : now() + ACADEMIC_TTL)
      : s.expiresAt,
    ...(s.persisted ? { schoolManaged: true } : {}),
    ...(s.qr ? { qr: s.qr } : {}),
    ...(s.schoolLoginUrl ? { schoolLoginUrl: s.schoolLoginUrl } : {}),
    ...(s.captcha ? { captcha: s.captcha } : {}),
  })

  function updatePasswordSession(token, s, data, schoolPolicy) {
    if (sessions.get(token) !== s || expired(s)) {
      remove(token)
      return error(401, 'session_expired', '登录已到期，请重新登录。')
    }
    if (data.state === 'error') {
      remove(token)
      return error(data.status, data.code, data.message)
    }
    Object.assign(s, { state: data.state, message: data.message, captcha: data.captcha })
    if (s.state === 'authenticated') {
      const fetchedAt = now()
      s.expiresAt = fetchedAt + ACADEMIC_TTL
      save(token, s)
      s.cache.set('schedule', { at: fetchedAt, data: { state: 'complete', message: '', result: data.schedule, fetchedAt } })
    }
    return { status: 200, data: view(s, schoolPolicy) }
  }

  async function handlePasswordStep(token, s, body, schoolPolicy) {
    if (!passwordSteps.get(body.action).includes(s.state) || s.busy) {
      return error(409, 'invalid_login_state', '当前会话无法执行此登录步骤。')
    }
    const { username, password, captchaCode, smsCode } = body
    if (body.action === 'password_login') {
      if (!validInput(username, 64) || /\s/.test(username) ||
          (s.state === 'password_captcha' && !validInput(captchaCode, 20))) {
        return error(400, 'invalid_input', '请输入有效的学号、密码和图形验证码。')
      }
      if (!validPassword(password)) return error(400, 'unsupported_password_format', '请输入有效密码。当前支持 1–128 个可打印 ASCII 或 Latin-1 字符（不含空白）。')
      if (!allowAccount(username)) {
        remove(token)
        return error(429, 'account_rate_limited', '该账号登录过于频繁，请稍后再试。')
      }
    }
    if (body.action === 'password_verify' && !validPassword(password)) return error(400, 'unsupported_password_format', '当前密码字符格式暂不支持。')
    if (body.action === 'password_verify' && (typeof smsCode !== 'string' || !/^\d{4,8}$/.test(smsCode))) {
      return error(400, 'invalid_input', '请输入密码和短信验证码。')
    }
    s.busy = true
    try {
      return updatePasswordSession(token, s, await s.adapter[passwordAction[body.action]]({ username, password, captchaCode, smsCode }), schoolPolicy)
    } catch {
      remove(token)
      return error(502, 'school_unavailable', '学校认证暂不可用，请重新登录。')
    } finally { s.busy = false }
  }
  return {
    dispose() {
      clearInterval(timer)
      for (const s of sessions.values()) s.adapter.close()
      sessions.clear()
      storage?.close()
    },
    async handle({ body, authorization = '', origin }) {
      try { sweep() } catch { return error(503, 'session_storage_unavailable', '登录会话存储暂不可用。') }
      const reply = (status, data) => ({ status, data })
      if (!body || (!['start', 'poll', 'inspect', 'query', 'logout'].includes(body.action) && !passwordActions.has(body.action))) return reply(400, { message: '无效请求。' })
      if (body.action === 'query' && !['grades', 'schedule'].includes(body.resource)) return reply(400, { message: '无效查询。' })
      const scheduleTerm = body.action === 'query' && body.resource === 'schedule' ? body.term : undefined
      if (scheduleTerm !== undefined && !isSchoolTerm(scheduleTerm)) return reply(400, { message: '请选择有效的课表学期。' })
      const token = /^Bearer ([a-f\d]{64})$/.exec(authorization)?.[1]
      const schoolPolicy = body.sessionPolicy === 'school'
      if (body.action === 'start' || body.action === 'password_start') {
        if (authorization) return reply(400, { message: '请先退出当前会话。' })
        if ([...sessions.values()].filter(s => s.state !== 'authenticated').length >= 20 || !makeRoom()) return reply(503, { message: '当前登录人数较多，请稍后重试。' })
        const next = randomBytes(32).toString('hex')
        const isPassword = body.action === 'password_start'
        const adapter = isPassword ? passwordAdapterFactory() : adapterFactory()
        const s = { origin, adapter, password: isPassword, state: 'creating', expiresAt: now() + (isPassword ? 300_000 : 180_000), lastPoll: -Infinity, cache: new Map() }
        sessions.set(next, s)
        try {
          if (isPassword) {
            const result = updatePasswordSession(next, s, await adapter.startPassword(), schoolPolicy)
            if (result.status === 200) result.data.sessionToken = next
            return result
          }
          const data = await adapter.start()
          if (sessions.get(next) !== s || now() >= s.expiresAt) { remove(next); return reply(401, { message: '会话已过期。' }) }
          Object.assign(s, { state: data.state, message: data.message, qr: data.qr, schoolLoginUrl: data.schoolLoginUrl })
          return reply(200, { ...view(s, schoolPolicy), sessionToken: next })
        } catch {
          remove(next)
          return isPassword ? error(502, 'school_unavailable', '未能创建学校登录会话，请重试。')
            : reply(502, { message: '未能获取学校二维码，请重试。' })
        }
      }
      let s = sessions.get(token)
      if (!s && token && storage) {
        try {
          const saved = storage.load(token)
          if (saved?.origin === origin) {
            if (body.action === 'logout') {
              storage.remove(token)
              return reply(200, { state: 'idle', message: '' })
            }
            if (!makeRoom()) return error(503, 'session_capacity', '当前查询人数较多，请稍后重试。')
            s = {
              origin,
              expiresAt: saved.expiresAt,
              adapter: restoreAdapter(saved.teaching),
              password: !saved.teaching.portal && saved.teaching.service.endsWith('/sso.jsp'),
              state: 'authenticated',
              cache: new Map(),
              persisted: true,
            }
            sessions.set(token, s)
          }
        } catch {
          return error(503, 'session_storage_unavailable', '登录会话存储暂不可用。')
        }
      }
      if (!s || s.origin !== origin) {
        if (passwordSteps.has(body.action)) return error(401, 'session_expired', '登录已到期，请重新登录。')
        return reply(401, { message: '登录已到期，请重新登录。' })
      }
      if (body.action === 'logout') {
        try { remove(token) } catch { return error(503, 'session_storage_unavailable', '暂时无法退出，请重试。') }
        return reply(200, { state: 'idle', message: '' })
      }
      if (body.action === 'inspect') return reply(200, view(s, schoolPolicy))
      if (passwordSteps.has(body.action)) return handlePasswordStep(token, s, body, schoolPolicy)
      if (body.action === 'poll') {
        if (!['waiting', 'scanned'].includes(s.state) || s.busy || now() - s.lastPoll < 3000) return reply(200, view(s, schoolPolicy))
        s.lastPoll = now(); s.busy = true
        try {
          const data = await s.adapter.poll()
          if (sessions.get(token) !== s || expired(s)) { remove(token); return reply(401, { message: '扫码会话已过期，请重试。' }) }
          s.state = data.state; s.message = data.message
          if (!['waiting', 'scanned'].includes(s.state)) {
            delete s.qr
            delete s.schoolLoginUrl
          }
          if (s.state === 'authenticated') {
            s.expiresAt = now() + ACADEMIC_TTL
            save(token, s)
          }
          else if (!['waiting', 'scanned'].includes(s.state)) remove(token)
          return reply(200, view(s, schoolPolicy))
        } catch { remove(token); return reply(502, { message: '学校认证暂不可用，请重新扫码。' }) }
        finally { s.busy = false }
      }
      if (s.state !== 'authenticated') return reply(409, { message: '请先完成登录。' })
      const key = scheduleTerm === undefined ? body.resource : `schedule:${scheduleTerm}`
      const cached = s.cache.get(key)
      if (cached && now() - cached.at < 60_000) return reply(200, { ...view(s, schoolPolicy), ...cached.data })
      if (s.busy) return reply(409, { message: '正在查询，请稍后重试。' })
      s.busy = true
      try {
        const data = await s.adapter.read(body.resource, scheduleTerm)
        if (sessions.get(token) !== s || expired(s)) { remove(token); return reply(401, { message: '登录已到期，请重新登录。' }) }
        if (data.state === 'needs_action') { remove(token); return reply(401, { message: data.message }) }
        save(token, s)
        if (data.state === 'complete') s.cache.set(key, { at: now(), data: { ...data, fetchedAt: now() } })
        return reply(200, { ...view(s, schoolPolicy), ...data, fetchedAt: s.cache.get(key)?.data.fetchedAt })
      } catch { return reply(502, { message: '教务系统暂时无法查询，请稍后重试。' }) }
      finally { s.busy = false }
    },
  }
}
