import { isLocalLoginRequest } from '../utils/login-template-store.mjs'

export default defineEventHandler(async event => {
  const path = '/api/course-grade-stats'
  const port = process.env.WIKI_ACADEMIC_DEV_PORT || ''
  const method = getMethod(event)
  const query = getQuery(event)
  const origin = method === 'GET' && typeof query.parent === 'string' ? query.parent : getHeader(event, 'origin') || ''
  if (!import.meta.dev || !/^\d{4,5}$/.test(port) || !isLocalLoginRequest({
    enabled: process.env.WIKI_LOGIN_TEMPLATES === '1',
    host: getHeader(event, 'host') || '',
    origin,
    address: event.node.req.socket.remoteAddress || '',
    devTransport: import.meta.dev,
    lanHosts: (process.env.WIKI_LOGIN_LAN_HOSTS || '').split(',').filter(Boolean),
  })) throw createError({ statusCode: 404, statusMessage: 'Local course statistics not enabled' })

  const url = new URL(path, `http://127.0.0.1:${port}`)
  if (method === 'GET' && typeof query.challenge === 'string') {
    url.search = new URLSearchParams({ parent: origin, challenge: query.challenge }).toString()
    const response = await fetch(url, { signal: AbortSignal.timeout(5000) })
    setResponseStatus(event, response.status)
    setResponseHeader(event, 'Cache-Control', 'no-store')
    setResponseHeader(event, 'Content-Type', response.headers.get('Content-Type') || 'text/plain')
    const csp = response.headers.get('Content-Security-Policy')
    if (csp) setResponseHeader(event, 'Content-Security-Policy', csp)
    return response.text()
  }
  if (method !== 'POST') throw createError({ statusCode: 405, statusMessage: 'POST required' })
  if (!getHeader(event, 'content-type')?.startsWith('application/json')) throw createError({ statusCode: 400, statusMessage: 'JSON required' })
  if (Number(getHeader(event, 'content-length') || 0) > 8192) throw createError({ statusCode: 413, statusMessage: 'Request too large' })
  const raw = await readRawBody(event)
  if (!raw || Buffer.byteLength(raw) > 8192) throw createError({ statusCode: 400, statusMessage: 'Invalid request' })
  const response = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Origin: origin, Authorization: getHeader(event, 'authorization') || '' },
    body: raw,
    signal: AbortSignal.timeout(70_000),
  })
  setResponseStatus(event, response.status)
  setResponseHeader(event, 'Cache-Control', 'no-store')
  return response.json()
})
