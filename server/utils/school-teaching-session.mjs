import { createUpstreamClient, form } from './login-template-http.mjs'
import { readSchoolSchedule } from './school-schedule.mjs'
import { readSchoolGrades } from './school-grades.mjs'

import { renewSchoolPortalSession } from './school-portal.mjs'

const schoolAuth = 'https://auth.wust.edu.cn'
const teachingHost = 'bkjx.wust.edu.cn'
const services = new Set(['https://bkjx.wust.edu.cn/jsxsd/', 'https://bkjx.wust.edu.cn/jsxsd/sso.jsp'])
const validTgt = value => typeof value === 'string' && /^TGT-[A-Za-z0-9._~-]{1,2044}$/.test(value)
const validTicket = value => typeof value === 'string' && /^ST-[A-Za-z0-9._~-]{1,2044}$/.test(value)

function renewedTicket(text) {
  const trimmed = text.trim()
  if (validTicket(trimmed)) return trimmed
  if (trimmed.startsWith('{')) {
    const response = JSON.parse(trimmed)
    if (validTicket(response.ticket)) return response.ticket
    if (response.meta?.success === false) return null
    if (typeof response.data?.code === 'string') return renewedTicket(response.data.code)
  }
  if (/^(?:TWOVERIFY|NOREGISTER|NOAUTHORIZATION|PENDINGACTIVATE|(?:INVALID|EXPIRED|NOTEXIST)_?(?:TGT|TICKET)|(?:TGT|TICKET)_?(?:INVALID|EXPIRED|NOTEXIST))(?:;|$)/.test(trimmed) || !trimmed) return null
  throw new Error('SCHOOL_TICKET_RESPONSE')
}

export function createSchoolTeachingSession(client, service, { tgt = '', portal = false, readGrades = readSchoolGrades, verifyRenewedIdentity } = {}) {
  if (!services.has(service)) throw new Error('UNKNOWN_TEACHING_SERVICE')
  let grant = validTgt(tgt) ? tgt : ''
  let identityNeedsVerification = false
  const read = (resource, term) => resource === 'schedule' ? readSchoolSchedule(client, term) : readGrades(client)
  const loginRequired = () => ({ state: 'needs_action', message: '学校登录已失效，请重新登录。' })

  async function verifyPendingIdentity() {
    if (!identityNeedsVerification) return true
    if (!await verifyRenewedIdentity()) return false
    identityNeedsVerification = false
    return true
  }

  async function renew() {
    if (portal) {
      identityNeedsVerification = Boolean(verifyRenewedIdentity)
      return await renewSchoolPortalSession(client) && await verifyPendingIdentity()
    }
    if (!grant) return false
    let response
    try {
      response = await client.text(schoolAuth + '/lyuapServer/v1/tickets/' + encodeURIComponent(grant), form({ service, loginToken: 'loginToken' }))
    } catch (err) {
      if ([400, 401, 403, 404, 410].includes(err.status)) return false
      throw err
    }
    const ticket = renewedTicket(response)
    if (!ticket) return false
    const target = new URL(service)
    target.searchParams.set('ticket', ticket)
    await client.request(target.href)
    return true
  }

  return {
    setGrant(value) { grant = validTgt(value) ? value : '' },
    snapshotTeaching() {
      const cookies = client.snapshotCookies(teachingHost)
      if (portal) {
        const portalCookies = client.snapshotCookies(new URL(schoolAuth).hostname).cookies
        cookies.cookies.push(...portalCookies.filter(cookie => cookie.key === 'CASTGC'
          && !cookies.cookies.some(saved => saved.key === cookie.key && saved.domain === cookie.domain && saved.path === cookie.path)))
      }
      return { service, tgt: grant, cookies, ...(portal ? { portal: true } : {}) }
    },
    async read(resource, term) {
      if (!await verifyPendingIdentity()) return loginRequired()
      let result
      try { result = await read(resource, term) } catch (err) {
        if (err.status !== 401) throw err
        result = loginRequired()
      }
      if (result.state !== 'needs_action' || !await renew()) return result
      try { return await read(resource, term) } catch (err) {
        if (err.status !== 401) throw err
        return result
      }
    },
    close() {
      grant = ''
      client.close()
    },
  }
}

export function restoreSchoolTeachingSession({ service, tgt, cookies, portal }, fetchImpl = fetch) {
  const client = createUpstreamClient([schoolAuth, 'https://' + teachingHost], fetchImpl, { cookies })
  return createSchoolTeachingSession(client, service, { tgt, portal })
}
