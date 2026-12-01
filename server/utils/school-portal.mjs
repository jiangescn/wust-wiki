import { form, pngData } from './login-template-http.mjs'

const schoolAuth = 'https://auth.wust.edu.cn'
const authServer = schoolAuth + '/authserver'
const headers = {
  'User-Agent': 'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 Chrome/132.0 Safari/537.36 Mobile',
  'Accept-Language': 'zh-CN,zh;q=0.9',
}
const xhr = { ...headers, 'X-Requested-With': 'XMLHttpRequest' }
export const schoolSsoService = 'https://bkjx.wust.edu.cn/jsxsd/sso.jsp'
export const isNewSchoolLogin = url => url && new URL(url).pathname === '/authserver/login'

export async function openSchoolLogin(client, service) {
  try {
    return await client.request(schoolAuth + '/lyuapServer/login?service=' + encodeURIComponent(service), { headers })
  } catch (error) {
    if (![404, 410].includes(error.status)) throw error
    return client.request(loginUrl(service).href, { headers })
  }
}

function loginUrl(service, qr = false) {
  const url = new URL(authServer + '/login')
  if (qr) url.searchParams.set('display', 'qrLogin')
  url.searchParams.set('service', service)
  return url
}

function qrFields(html) {
  const forms = [...html.matchAll(/<form\b([^>]*)>([\s\S]*?)<\/form>/gi)]
  const fields = forms.find(([, attrs]) => /\bid=["']qrLoginForm["']/.test(attrs))?.[2]
    || forms.find(([, attrs]) => /\bid=["']pwdFromId["']/.test(attrs))?.[2] || ''
  const values = new Map()
  for (const [input] of fields.matchAll(/<input\b[^>]*>/gi)) {
    const attrs = new Map([...input.matchAll(/([\w-]+)=["']([^"']*)["']/g)].map(([, name, value]) => [name, value]))
    if (attrs.get('type') === 'hidden') values.set(attrs.get('name'), attrs.get('value'))
  }
  const execution = values.get('execution')
  if (!execution || execution.length > 2048 || values.get('_eventId') !== 'submit' || values.get('dllt') !== 'generalLogin') throw new Error('LOGIN_PAGE_CHANGED')
  return { lt: values.get('lt') || '', execution, cllt: 'qrLogin', dllt: 'generalLogin', _eventId: 'submit', rmShown: '1' }
}

export async function startSchoolQr(client, page) {
  const fields = qrFields(page.bytes.toString('utf8'))
  const token = (await client.text(authServer + '/qrCode/getToken?ts=' + Date.now(), { headers: xhr })).trim()
  if (!/^[A-Za-z0-9_-]{16,128}$/.test(token)) throw new Error('LOGIN_PAGE_CHANGED')
  const image = await client.request(authServer + '/qrCode/getCode?uuid=' + encodeURIComponent(token), { headers })
  return {
    context: { ...fields, uuid: token },
    view: {
      state: 'waiting',
      qr: pngData('data:image/png;base64,' + image.bytes.toString('base64')),
      schoolLoginUrl: authServer + '/qrCode/qrCodeLogin.do?uuid=' + encodeURIComponent(token),
      message: '请扫码打开学校统一认证，并在手机上确认登录。',
      lifetime: 180_000,
    },
  }
}

// A school ticket can be redeemed only at the exact, configured teaching service.
async function redeemTeachingRedirect(client, response, service) {
  if (![301, 302, 303].includes(response.status)) return false
  const target = new URL(response.headers.get('location'), response.url)
  const ticket = target.searchParams.get('ticket')
  if (!/^ST-[A-Za-z0-9._~-]{1,2044}$/.test(ticket || '') || target.searchParams.getAll('ticket').length !== 1) return false
  target.searchParams.delete('ticket')
  if (target.href !== service) return false
  target.searchParams.set('ticket', ticket)
  await client.request(target.href, { headers })
  return true
}

export async function pollSchoolQr(client, context) {
  const status = (await client.text(authServer + '/qrCode/getStatus.htl?ts=' + Date.now() + '&uuid=' + encodeURIComponent(context.uuid), { headers: xhr })).trim()
  if (status === '0') return { state: 'waiting', message: '等待学校扫码。' }
  if (status === '2') return { state: 'scanned', message: '已扫码，请在手机上确认登录。' }
  if (status === '3') return { state: 'expired', message: '学校登录二维码已失效，请重新生成。' }
  if (status !== '1') throw new Error('SCHOOL_QR_STATUS_CHANGED')
  const options = form(context)
  const url = loginUrl(schoolSsoService, true)
  const response = await client.request(url.href, {
    ...options,
    headers: { ...headers, ...options.headers, Origin: schoolAuth, Referer: loginUrl(schoolSsoService).href },
    manualRedirect: true,
  })
  if (!await redeemTeachingRedirect(client, response, schoolSsoService)) {
    return { state: 'needs_action', message: '学校扫码已确认，但教务登录还需要在学校认证页完成。' }
  }
  return { state: 'authenticated', message: '' }
}

export async function renewSchoolPortalSession(client) {
  if (!client.hasCookie(authServer + '/login', 'CASTGC')) return false
  try {
    const response = await client.request(loginUrl(schoolSsoService).href, { headers, manualRedirect: true })
    return await redeemTeachingRedirect(client, response, schoolSsoService)
  } catch (error) {
    if (error.status === 401) return false
    throw error
  }
}
