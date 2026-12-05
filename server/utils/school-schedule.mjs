import { parse, parseFragment, serialize } from 'parse5'
import { form } from './login-template-http.mjs'

// Observed in the authenticated xsMain.jsp iframe, not a guessed API.
const timetableUrl = 'https://bkjx.wust.edu.cn/jsxsd/xskb/xskb_list.do'
const attrs = node => Object.fromEntries((node.attrs || []).map(a => [a.name, a.value]))
const nodes = tree => [tree, ...(tree.childNodes || []).flatMap(nodes)]
const plain = node => node.nodeName === '#text' ? node.value : node.tagName === 'br' ? '\n' : ['script', 'style'].includes(node.tagName) ? '' : (node.childNodes || []).map(plain).join('')
const clean = value => value.replace(/[\t\r ]+/g, ' ').trim()
const hasClass = (node, name) => (attrs(node).class || '').split(/\s+/).includes(name)

export function isSchoolTerm(value) {
  return typeof value === 'string' && /^\d{4}-\d{4}-[12]$/.test(value) && Number(value.slice(5, 9)) === Number(value.slice(0, 4)) + 1
}

const selectOptions = select => nodes(select || {}).filter(node => node.tagName === 'option' &&
  !Object.hasOwn(attrs(node), 'disabled') && !(node.parentNode?.tagName === 'optgroup' && Object.hasOwn(attrs(node.parentNode), 'disabled')))
const optionValue = node => attrs(node).value ?? clean(plain(node))

function selectedOptions(select) {
  const options = selectOptions(select)
  const selected = options.filter(node => Object.hasOwn(attrs(node), 'selected'))
  return Object.hasOwn(attrs(select), 'multiple') ? selected : (selected.length ? selected.slice(-1) : options.slice(0, 1))
}

function parseTimetable(all) {
  const table = all.find(n => n.tagName === 'table' && attrs(n).id === 'kbtable')
  if (!table || !/星期一/.test(plain(table)) || !/星期日/.test(plain(table))) return null
  const lessons = []
  const notes = []
  let timetableRows = 0
  for (const row of nodes(table).filter(n => n.tagName === 'tr')) {
    const cells = (row.childNodes || []).filter(n => ['td', 'th'].includes(n.tagName))
    if (/^备注\s*[:：]/.test(clean(plain(cells[0] || {})))) {
      notes.push(...cells.slice(1).flatMap(c => plain(c).split('\n').map(clean).filter(Boolean)))
      continue
    }
    if (!/\d+.*小节/.test(plain(cells[0] || {}))) continue
    if (cells.length !== 8) return null
    timetableRows++
    for (let day = 1; day <= 7; day++) {
      // Ignore kbcontent1 (the compact duplicate); retain separate lab entries.
      for (const content of nodes(cells[day]).filter(n => hasClass(n, 'kbcontent'))) {
        for (const part of serialize(content).split(/-{5,}/)) {
          const fragment = parseFragment(part)
          const lines = plain(fragment).split('\n').map(clean).filter(Boolean)
          if (!lines.length) continue
          const fields = nodes(fragment)
          const field = title => clean(plain(fields.find(n => attrs(n).title === title) || {}))
          const time = field('周次(节次)')
          const match = time.match(/^(.+?)\s*[（(]周[）)]\s*\[([^\]]+)节\]$/)
          if (!match || !/^\d+(?:\s*[-,，]\s*\d+)*$/.test(match[2])) return null
          const sections = match[2].match(/\d+/g).map(Number)
          if (sections.some(n => n < 1 || n > 30)) return null
          lessons.push({ name: lines[0], teacher: field('老师'), teachingClass: field('课堂名称'), location: field('教室'), day,
            start: sections[0], end: sections.at(-1), sections: match[2], weeks: match[1],
            group: lines.slice(1).filter(line => /^[(（]分组/.test(line)).join(' '),
          })
        }
      }
    }
  }
  if (!timetableRows) return null
  const termSelect = all.find(n => n.tagName === 'select' && attrs(n).id === 'xnxq01id')
  const schoolTerms = [...new Set(selectOptions(termSelect).map(optionValue).filter(isSchoolTerm))]
  const term = termSelect && selectedOptions(termSelect).map(optionValue)[0]
  return { provider: 'wust', ...(isSchoolTerm(term) ? { schoolYear: term.slice(0, 9), semester: Number(term.at(-1)) } : {}), schoolTerms, lessons, notes }
}

export function parseSchoolSchedule(html) {
  return parseTimetable(nodes(parse(html)))
}

function timetableForm(page) {
  const element = page.all.find(node => node.tagName === 'form' && attrs(node).id === 'Form1')
  if (!element) return null
  const { action, method } = attrs(element)
  if (method && method.toLowerCase() !== 'post') return null
  let target
  try { target = new URL(action || page.url, page.url) } catch { return null }
  if (target.origin + target.pathname !== timetableUrl || target.username || target.password) return null
  const fields = new URLSearchParams()
  let termOptions = []
  for (const node of nodes(element)) {
    const { name, type, value, disabled, checked } = attrs(node)
    if (!name || disabled !== undefined) continue
    if (node.tagName === 'select') {
      if (name === 'xnxq01id') termOptions = selectOptions(node).map(optionValue)
      for (const option of selectedOptions(node)) fields.append(name, optionValue(option))
    } else if (node.tagName === 'input') {
      const input = type?.toLowerCase()
      if (['file', 'submit', 'reset', 'button', 'image'].includes(input)) continue
      const checkable = input === 'radio' || input === 'checkbox'
      if (!checkable || checked !== undefined) fields.append(name, value ?? (checkable ? 'on' : ''))
    } else if (node.tagName === 'textarea') fields.append(name, plain(node))
  }
  return { url: target.href, fields, termOptions }
}

async function timetablePage(client, url, options) {
  const response = await client.request(url, { ...options, sameOriginOnly: true })
  const html = response.bytes.toString('utf8')
  const received = new URL(response.url)
  if (received.origin !== 'https://bkjx.wust.edu.cn' || received.pathname === '/jsxsd/sso.jsp' || /(?:lyuapServer|authserver)\/login|<title[^>]*>\s*登录/.test(html)) return null
  return { url: received.href, all: nodes(parse(html)) }
}

const scheduleLoginRequired = () => ({ state: 'needs_action', message: '教务系统仍要求登录，未读取课表。请在官方入口检查认证状态。' })

export async function readSchoolSchedule(client, term) {
  let page = await timetablePage(client, timetableUrl)
  if (!page) return scheduleLoginRequired()
  if (term !== undefined) {
    const entry = timetableForm(page)
    const template = entry?.fields.get('kbjcmsid')
    if (!entry || !template) return { state: 'needs_adapter', message: '学校课表表单缺少学期查询所需的字段。' }
    if (!isSchoolTerm(term) || !entry.termOptions.includes(term)) return { state: 'needs_adapter', message: '该学期不在学校提供的课表选项中，请重新选择。' }
    entry.fields.set('xnxq01id', term)
    entry.fields.set('zc', '')
    const submission = form(entry.fields)
    page = await timetablePage(client, entry.url, { ...submission, headers: { ...submission.headers, Referer: page.url, Origin: new URL(page.url).origin } })
    if (!page) return scheduleLoginRequired()
    const returned = timetableForm(page)?.fields
    if (returned?.get('xnxq01id') !== term || returned.get('zc') !== '' || returned.get('kbjcmsid') !== template) {
      return { state: 'needs_adapter', message: '学校返回的课表学期或范围与所选学期不一致。' }
    }
  }
  const result = parseTimetable(page.all)
  if (!result) return { state: 'needs_adapter', message: '教务页面格式与已验证的课表结构不一致，未将其当作空课表。临时认证材料已清除。' }
  return { state: 'complete', message: '已获取学校课表。', result }
}
