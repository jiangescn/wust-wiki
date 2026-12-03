import assert from 'node:assert/strict'
import { readFile, access } from 'node:fs/promises'
import { join } from 'node:path'
import { parse } from 'parse5'

const source = process.argv[2] || '.output/public'
const live = /^https?:\/\//.test(source)
const site = new URL(live ? source : process.env.NUXT_SITE_URL || 'https://wiki.wustacm.com')
const listedDrafts = ['/campus/anecdote', '/life/delivery']
const unlistedPages = [
  '/campus/feedback', '/study', '/life', '/links', '/blog-components', '/components',
]
const excluded = [...listedDrafts, ...unlistedPages]
const metadataPages = ['/campus/.navigation', '/study/.navigation', '/life/.navigation', '/coder/.navigation']
const redirects = {
  '/study/labs': '/coder',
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
    mainLinks: doc.filter(n => n.tagName === 'main').flatMap(n => [...nodes(n)]).filter(n => n.tagName === 'a').map(n => attr(n, 'href')),
    articleLinks: doc.filter(n => attr(n, 'class')?.split(' ').includes('wiki-article-list')).flatMap(n => [...nodes(n)]).filter(n => n.tagName === 'a').map(n => attr(n, 'href')),
    text: doc.filter(n => n.nodeName === '#text').map(n => n.value).join(' '),
    headings: doc.filter(n => ['h2', 'h3'].includes(n.tagName)).map(n => [...nodes(n)].filter(n => n.nodeName === '#text').map(n => n.value).join('')),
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

for (const path of [...excluded, ...Object.keys(redirects), ...metadataPages]) {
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
for (const path of [...metadataPages, '/life/delivery', '/campus/anecdote', '/study/labs']) {
  assert(!homepage.mainLinks.includes(path), path + ' must not be promoted on the homepage')
}
const articles = checked.get('/articles')
for (const path of [...metadataPages, ...unlistedPages, ...Object.keys(redirects)]) {
  assert(!articles.articleLinks.includes(path), path + ' must not be listed as an article')
}
for (const path of listedDrafts) {
  assert(articles.articleLinks.includes(path), path + ' draft must remain in the article directory')
}
assert(articles.articleLinks.length > 0, 'article list must remain populated')
assert.equal(articles.articleLinks.at(-1), '/changelog', 'changelog should appear at the end of the directory')
assert.equal(checked.get('/campus/enrollment').headings.filter(text => text === '办理档案移交手续').length, 1)
assert(!/档窄|单虫|报道期间日前/.test(checked.get('/campus/enrollment').text))
for (const path of ['/life/food', '/campus/map', '/study/grades', '/study/status']) {
  assert(checked.get(path).description, path + ' needs a public description')
}
for (const path of metadataPages) {
  if (live) assert.equal((await request(new URL(path, site))).status, 404, path + ' must return HTTP 404')
  else await assert.rejects(access(join(source, path.slice(1), 'index.html')), { code: 'ENOENT' })
}
const rawPages = ['/raw/blog-components.md', '/raw/campus/anecdote.md', '/raw/campus.md', '/raw/life/delivery.md']
if (live) {
  for (const path of rawPages) {
    const response = await request(new URL(path, site))
    assert.equal(response.status, 200, path + ' must remain readable')
    assert.match(response.headers.get('x-robots-tag') || '', /\bnoindex\b/i, path + ' must exclude raw content from indexing')
  }
} else {
  const config = JSON.parse(await readFile(new URL('../vercel.json', import.meta.url), 'utf8'))
  assert(config.headers.some(rule => rule.source === '/raw/:path*' && rule.headers.some(header => header.key.toLowerCase() === 'x-robots-tag' && /\bnoindex\b/.test(header.value))))
  const catalog = JSON.parse(await readFile(new URL('../app/data/curricula.json', import.meta.url), 'utf8'))
  const notes = JSON.parse(await readFile(new URL('../app/data/curricula-reading-notes.json', import.meta.url), 'utf8'))
  const urls = new Set(catalog.records.flatMap(record => record.documents.map(doc => doc.url)))
  for (const url of Object.keys(notes)) assert(urls.has(url), 'Reading note without a catalog document: ' + url)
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
  excludedPagesChecked: excluded.length, metadataPagesChecked: metadataPages.length,
  rawHeadersChecked: live ? rawPages.length : 0, productionRedirectsChecked: live ? 7 : 0,
}))
