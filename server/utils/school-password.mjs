import { createUpstreamClient, form, pngData } from './login-template-http.mjs'
import { createSchoolTeachingSession } from './school-teaching-session.mjs'

import { isNewSchoolLogin, openSchoolLogin } from './school-portal.mjs'

const auth = 'https://auth.wust.edu.cn/lyuapServer'
const teaching = 'https://bkjx.wust.edu.cn/jsxsd/sso.jsp'
// School CAS public key published by its login page.
const modulus = BigInt('0xb5eeb166e069920e80bebd1fea4829d3d1f3216f2aabe79b6c47a3c18dcee5fd22c2e7ac519cab59198ece036dcf289ea8201e2a0b9ded307f8fb704136eaeb670286f5ad44e691005ba9ea5af04ada5367cd724b5a26fdb5120cc95b6431604bd219c6b7d83a6f8f24b43918ea988a76f93c333aa5a20991493d4eb1117e7b1')
const exponent = 65537n
const chunkSize = 2 * (Math.ceil(modulus.toString(16).length / 4) - 1)

function encodeCasValue(value) {
  // CAS packs UTF-16 code units into little-endian 16-bit words before RSA.
  const blocks = []
  for (let start = 0; start < value.length; start += chunkSize) {
    const end = Math.min(start + chunkSize, value.length)
    let base = 0n
    for (let i = end - 1; i >= start; i--) base = (base << 8n) + BigInt(value.charCodeAt(i))
    let result = 1n
    for (let power = exponent; power; power >>= 1n) {
      if (power & 1n) result = result * base % modulus
      base = base * base % modulus
    }
    const hex = result.toString(16)
    blocks.push(hex.padStart(Math.ceil(hex.length / 4) * 4, '0'))
  }
  return blocks.join(' ')
}

const failure = (code, message, status) => ({ state: 'error', code, message, status })
const verificationRequired = () => failure('school_verification_required', '学校要求额外验证，请使用微信扫码或在学校登录页完成。', 422)
const rejected = () => failure('invalid_credentials', '学校未接受账号或密码，请确认后重试。', 401)

export function createSchoolPasswordAdapter(fetchImpl = fetch, now = Date.now) {
  const client = createUpstreamClient([new URL(auth).origin, new URL(teaching).origin], fetchImpl)
  const session = createSchoolTeachingSession(client, teaching)
  let captchaId = ''
  let sms

  async function authenticate(username, password, captchaCode, id) {
    const params = { username, password: encodeCasValue(password), service: teaching, loginType: '' }
    if (id) Object.assign(params, { id, code: captchaCode })
    const options = form(params)
    options.headers['X-Requested-With'] = 'XMLHttpRequest'
    const result = await client.json(auth + '/v1/tickets', options)
    const code = result.data?.code || result.meta?.message
    if (code === 'CODEFALSE') return failure('invalid_captcha', '学校验证码错误或已过期，请换一张。', 422)
    if (['PASSERROR', 'NOUSER', 'USERNOTONLY', 'USERLOCK'].includes(code)) return rejected()
    if (code === 'TWOVERIFY') {
      let challenge = result.data?.data
      if (typeof challenge === 'string') {
        try { challenge = JSON.parse(challenge) } catch { return verificationRequired() }
      }
      const uid = result.data?.uid
      if (typeof challenge?.phone !== 'string' || !challenge.phone || challenge.phone.length > 64 || typeof uid !== 'string' || !uid || uid.length > 256) return verificationRequired()
      sms = { username, phone: challenge.phone, uid, type: challenge.twoVerifyType, ext: challenge.ext, defaultNetwork: Boolean(challenge.isCommonIP) }
      return { state: 'password_sms', message: '学校要求短信验证。' }
    }
    if (result.meta?.success === false || typeof result.ticket !== 'string' || !result.ticket || result.ticket.length > 2048) return verificationRequired()
    const target = new URL(teaching)
    target.searchParams.set('ticket', result.ticket)
    await client.request(target.href)
    session.setGrant(result.tgt)
    const schedule = await session.read('schedule')
    if (schedule.state !== 'complete') return failure('teaching_session_failed', '学校认证返回后未能确认课表读取权限。', 502)
    return { state: 'authenticated', schedule: schedule.result }
  }

  function smsOptions(data, verification = false) {
    const headers = { 'Content-Type': 'application/json', token: encodeCasValue('lyasp' + now()) }
    if (verification) headers.vcodes = sms.uid
    return { method: 'POST', headers, body: JSON.stringify(data) }
  }

  return {
    async startPassword() {
      const page = await openSchoolLogin(client, teaching)
      if (isNewSchoolLogin(page.url)) {
        return failure('school_verification_required', '学校新版登录要求在官方页面完成滑块验证。请使用学校扫码登录，或前往学校登录页。', 422)
      }
      const config = await client.json(auth + '/loginType')
      if (config.meta?.success !== true || !config.data) throw new Error('SCHOOL_LOGIN_CONFIGURATION')
      if (String(config.data.isVerifyCode) !== '1') return { state: 'password_ready', message: '' }
      if (!['1', '2'].includes(String(config.data.captchaType))) return verificationRequired()
      const captcha = await client.json(auth + '/kaptcha?uid=')
      if (typeof captcha.uid !== 'string' || !captcha.uid || captcha.uid === '-1' || captcha.uid.length > 256) return verificationRequired()
      captchaId = captcha.uid
      return { state: 'password_captcha', captcha: pngData(captcha.content), message: '请输入学校图形验证码。' }
    },
    async loginPassword({ username, password, captchaCode }) {
      const id = captchaId
      captchaId = ''
      return authenticate(username, password, captchaCode, id)
    },
    async sendPasswordSms() {
      const result = await client.json(auth + '/login/mobile/generateCode', smsOptions({ username: sms.username, mobile: sms.phone, module: '0' }))
      if (result.meta?.success !== true || !result.data) return failure('sms_send_failed', '学校未能发送短信，请重新登录或使用微信扫码。', 422)
      return { state: 'password_sms_sent', message: '学校已发送验证码。' }
    },
    async verifyPasswordSms({ password, smsCode }) {
      const { username, phone, type, ext, defaultNetwork } = sms
      const result = await client.json(auth + '/login/twoVertify', smsOptions({
        userName: username,
        credential: smsCode,
        principal: phone,
        type: '0',
        service: teaching,
        twoVerifyType: type,
        loginType: '',
        isCommonIP: defaultNetwork ? '0' : '',
        ...(ext ? { ext } : {}),
      }, true))
      sms = undefined
      if (result.meta?.success !== true || !result.data?.flag) return failure('invalid_sms_code', '学校未接受短信验证码，请重新登录。', 422)
      const next = await authenticate(username, password)
      return next.state === 'password_sms' ? verificationRequired() : next
    },
    read: session.read,
    snapshotTeaching: session.snapshotTeaching,
    close() {
      captchaId = ''
      sms = undefined
      session.close()
    },
  }
}
