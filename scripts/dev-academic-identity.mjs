import { parse } from 'parse5'

// Use the student profile page documented by WUSTFoundation. Only read the account identifier.
const profileUrl = new URL('https://bkjx.wust.edu.cn/jsxsd/grxx/xsxx')
const schoolOrigin = 'https://auth.wust.edu.cn'

function* descendants(node) {
  yield node
  for (const child of node.childNodes ?? []) {
    if (child.tagName !== 'script' && child.tagName !== 'style') yield* descendants(child)
  }
}

function studentIdFromProfile(html) {
  const tables = [...descendants(parse(html))].filter(node =>
    node.tagName === 'table' && node.attrs.some(({ name, value }) => name === 'id' && value === 'xjkpTable'))
  if (tables.length !== 1) return undefined

  const studentIds = []
  for (const cell of descendants(tables[0])) {
    if (cell.tagName !== 'td' && cell.tagName !== 'th') continue
    const value = [...descendants(cell)].filter(node => node.nodeName === '#text').map(node => node.value).join('').trim()
    const match = /^学号\s*[:：]\s*([A-Za-z0-9-]{1,64})$/.exec(value)
    if (match) studentIds.push(match[1])
  }
  if (studentIds.length === 1) return studentIds[0]
}

export async function readPreviewStudentId(client) {
  let response
  try {
    response = await client.request(profileUrl.href, { sameOriginOnly: true })
  } catch (error) {
    if (error.status === 401) return null
    throw error
  }

  const page = new URL(response.url)
  if (page.origin === schoolOrigin || (page.origin === profileUrl.origin && page.pathname === '/jsxsd/sso.jsp')) return null
  if (page.origin !== profileUrl.origin || page.pathname !== profileUrl.pathname) throw new Error('UNEXPECTED_TEACHING_PROFILE_URL')

  const studentId = studentIdFromProfile(response.bytes.toString('utf8'))
  if (!studentId) throw new Error('UNRECOGNIZED_TEACHING_PROFILE')
  return studentId
}
