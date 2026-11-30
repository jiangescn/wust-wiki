import assert from 'node:assert/strict'
import { readFile } from 'node:fs/promises'
import { join } from 'node:path'
import { parse } from 'parse5'

const source = process.argv[2] || '.output/public'
const live = /^https?:\/\//.test(source)
const site = new URL(live ? source : process.env.NUXT_SITE_URL || 'https://wiki.wustacm.com')
const excluded = [
  '/campus/anecdote', '/campus/feedback', '/study', '/life', '/links',
  '/blog-components', '/components',
]
const redirects = {
  '/study/clubs': '/coder',
  '/study/gpa': '/study/grades',
  '/previews/example': '/blog-components',
}

async function request(url) {
  return fetch(url, { redirect: 'manual', signal: AbortSignal.timeout(15000) })
}

async function read(path, file) {
  if (!live) return readFile(join(source, file), 'utf8')
  const response = await request(new URL(path, site))
  assert.equal(response.status, 200, path + ' should return HTTP 200')
  return response.text()
}

function* nodes(node) {
  yield node
  for (const child of node.childNodes || []) yield* nodes(child)
}

function attr(node, name) {
  return node.attrs?.find(item => item.name === name)?.value
}

async function page(path) {
  const file = path === '/' ? 'index.html' : path.slice(1) + '/index.html'
  const doc = [...nodes(parse(await read(path, file)))]
  return {
    canonical: doc.filter(n => n.tagName === 'link' && attr(n, 'rel') === 'canonical').map(n => attr(n, 'href')),
    robots: doc.filter(n => n.tagName === 'meta' && attr(n, 'name') === 'robots').map(n => attr(n, 'content')),
    metaRefresh: doc.some(n => n.tagName === 'meta' && attr(n, 'http-equiv') === 'refresh'),
    title: doc.find(n => n.tagName === 'title')?.childNodes?.map(n => n.value).join(''),
    description: attr(doc.find(n => n.tagName === 'meta' && attr(n, 'name') === 'description') || {}, 'content'),
    links: doc.filter(n => n.tagName === 'a').map(n => attr(n, 'href')),
  }
}

const xml = await read('/sitemap.xml', 'sitemap.xml')
const urls = [...xml.matchAll(/<url>\s*<loc>([^<]+)<\/loc>(?:\s*<lastmod>([^<]+)<\/lastmod>)?\s*<\/url>/g)]
assert(urls.length > 0, 'sitemap is empty')
assert.equal(new Set(urls.map(([, loc]) => loc)).size, urls.length, 'duplicate sitemap URLs')
const sitemap = new Map()
for (const [, loc, lastmod] of urls) {
  const url = new URL(loc)
  assert.equal(url.origin, site.origin, 'sitemap must use the official domain')
  sitemap.set(url.pathname, lastmod)
}

for (const path of [...excluded, ...Object.keys(redirects)]) {
  assert(!sitemap.has(path), path + ' should be absent from the sitemap')
}
for (const path of ['/campus/accommodation', '/campus/enrollment', '/study/curriculum']) {
  assert(sitemap.has(path), path + ' should remain in the sitemap')
}
for (const [path, file] of [
  ['/campus', 'content/1.campus/1.index.md'],
  ['/life/nearby', 'content/3.life/6.nearby.md'],
  ['/navigation', 'content/navigation.md'],
]) {
  const markdown = await readFile(new URL('../' + file, import.meta.url), 'utf8')
  const lastmod = markdown.match(/^updated:\s*['"]?(\d{4}-\d{2}-\d{2})/m)?.[1]
  assert(lastmod, file + ' has no recorded update date')
  assert.equal(sitemap.get(path), lastmod, path + ' sitemap date must match content')
}

const homepage = await page('/')
assert.match(homepage.title || '', /武汉科技大学百科与新生生活指南.*WUST Wiki/)
assert.match(homepage.description || '', /武科大百科/)
assert.match(homepage.description || '', /非官方/)
for (const path of ['/campus/enrollment', '/campus/accommodation', '/navigation']) {
  assert(homepage.links.includes(path), path + ' should remain linked from the homepage')
}

const checked = new Map([['/', homepage]])
async function fetchPages(paths) {
  for (let i = 0; i < paths.length; i += 5) {
    await Promise.all(paths.slice(i, i + 5).map(async path => checked.set(path, await page(path))))
  }
}
await fetchPages([...sitemap.keys(), ...excluded, '/articles'].filter(path => path !== '/'))
assert(sitemap.has('/'), 'sitemap must include the homepage')
for (const path of [...sitemap.keys(), '/articles']) {
  const entry = checked.get(path)
  assert.equal(entry.canonical.length, 1, path + ' needs one canonical')
  assert.equal(new URL(entry.canonical[0]).href, new URL(path, site).href, path + ' uses a different canonical')
  assert(!entry.metaRefresh, path + ' should serve content')
  assert(!entry.robots.some(rule => /\b(?:noindex|none)\b/i.test(rule)), path + ' should allow indexing')
}
for (const path of excluded) {
  assert(checked.get(path).robots.some(rule => /\bnoindex\b/i.test(rule)), path + ' needs noindex while remaining accessible')
}

if (live) {
  const alias = 'https://wust-wiki.vercel.app'
  for (const [source, destination] of [
    ...Object.entries(redirects).map(([from, to]) => [new URL(from, site), new URL(to, site)]),
    [new URL('/', alias), new URL('/', site)],
    [new URL('/navigation', alias), new URL('/navigation', site)],
    [new URL('/life/nearby', alias), new URL('/life/nearby', site)],
  ]) {
    const response = await request(source)
    assert.equal(response.status, 301, String(source) + ' needs a permanent HTTP redirect')
    assert.equal(new URL(response.headers.get('location'), source).href, destination.href)
  }
}

console.log(JSON.stringify({
  source, sitemapUrls: sitemap.size, withLastmod: [...sitemap.values()].filter(Boolean).length,
  excludedPagesChecked: excluded.length, productionRedirectsChecked: live ? 6 : 0,
}))
