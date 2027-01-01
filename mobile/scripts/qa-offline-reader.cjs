// Test the HTML actually bundled in the app. Pass an extracted wiki-reader.zip
// as WIKI_READER_DIR. Only local files and the explicit image retry fixture can respond.
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const { runCheck } = require('../../scripts/qa/browser.cjs')
const origin = 'https://appassets.androidplatform.net'
assert.ok(process.env.WIKI_READER_DIR, 'Set WIKI_READER_DIR to the extracted reader')
const root = fs.realpathSync(process.env.WIKI_READER_DIR)
const mime = { '.js': 'text/javascript', '.wasm': 'application/wasm', '.json': 'application/json',
  '.css': 'text/css', '.html': 'text/html' }

// Runs in the browser. Sample the real animation, including a repeated native
// release callback. A title already revealed must never turn invisible again.
async function trace(reduced) {
  const article = document.querySelector('article.md-tech')
  const heading = article.querySelector('h2, h3')
  const count = heading.getAnimations().filter(a => a.effect.getKeyframes().some(f => f.clipPath)).length
  const offsets = new Set(), layouts = new Set()
  let previous = 100, backwards = 0, hidden = 0, frames = 0
  window.wikiReaderPlay(reduced)
  const start = performance.now()
  do {
    await new Promise(resolve => requestAnimationFrame(resolve))
    const clip = getComputedStyle(heading).clipPath.match(/inset\(0(?:px|%)? ([\d.]+)%/)
    const inset = clip ? Number(clip[1]) : 0
    if (inset > previous + 0.5) backwards++
    previous = inset
    if (getComputedStyle(document.body).opacity === '0' || !heading.offsetHeight) hidden++
    offsets.add(Math.round(heading.getBoundingClientRect().top))
    layouts.add([...article.children].slice(0, 6).map(el => [el.offsetLeft, el.offsetTop, el.offsetWidth].join()).join('|'))
    if (++frames === 5) window.wikiReaderPlay(reduced)
  } while (performance.now() - start < 855)
  return { count, frames, hidden, backwards, top: offsets.size, layouts: layouts.size,
    clipped: previous, overflow: document.documentElement.scrollWidth > innerWidth }
}

runCheck(async ({ browser, errors, watch }) => {
  const page = await browser.newPage({ viewport: { width: 360, height: 728 }, hasTouch: true, isMobile: true, serviceWorkers: 'block' })
  page.setDefaultTimeout(8000)
  const map = '/images/campus/huangjiahu-campus-map.jpg'
  let requests = 0
  const photo = '/images/campus/teach1.png'
  const photoRequests = []
  for (const image of [map, photo]) {
    assert.ok(!fs.existsSync(path.join(root, image)), image + ' should not be bundled')
  }
  watch(page)
  await page.route('**/*', async route => {
    const url = new URL(route.request().url())
    if (url.origin !== origin) return route.abort()
    if (url.pathname === photo || url.pathname === map) {
      if (url.pathname === map) requests++
      else photoRequests.push(url)
      if (!url.searchParams.has('retry')) {
        return route.fulfill({ status: 503, headers: { 'Cache-Control': 'no-store' }, body: '' })
      }
      return route.fulfill({ contentType: url.pathname === map ? 'image/jpeg' : 'image/png',
        path: path.join(__dirname, '../../public', url.pathname) })
    }
    // Local-only builds display a photo while the model is unavailable.
    if (url.pathname === '/models/campus/teach1.glb') return route.fulfill({ status: 503, body: '' })
    let file = path.join(root, decodeURIComponent(url.pathname))
    if (fs.existsSync(file) && fs.statSync(file).isDirectory()) file = path.join(file, 'index.html')
    if (!fs.existsSync(file) || !fs.realpathSync(file).startsWith(root + path.sep)) {
      errors.push(url.pathname)
      return route.abort()
    }
    return route.fulfill({ path: file, contentType: mime[path.extname(file)] })
  })
  const opacity = () => page.evaluate(() => getComputedStyle(document.body).opacity)

  // Block the real Nuxt entry. The pre-rendered text must be ready without
  // forcing Android's timeout path or starting the component bundle early.
  const entry = new URL('/campus/accommodation', origin)
  let release, requested = false
  const gate = new Promise(resolve => { release = resolve })
  const holdModule = async route => {
    requested = true
    await gate
    await route.fallback()
  }
  await page.route('**/_nuxt/*.js*', holdModule)
  const initialLayout = () => {
    const article = document.querySelector('article.md-tech')
    return [...article.children].slice(0, 6).map(el =>
      [el.offsetLeft, el.offsetTop, el.offsetWidth, el.offsetHeight])
  }
  let initial
  try {
    await page.goto(entry.href, { waitUntil: 'commit' })
    await page.waitForFunction(() => window.wikiReaderPrepare?.(true, false))
    assert.equal(await page.evaluate(() => !!document.querySelector('#__nuxt')?.__vue_app__), false)
    assert.equal(await page.locator('head link[rel="prefetch"],head link[rel="modulepreload"]').count(), 0)
    assert.equal(requested, false)
    const started = page.waitForRequest('**/_nuxt/*.js*')
    await page.evaluate(() => window.wikiReaderPlay(true))
    await started
    assert.equal(await opacity(), '1')
    assert.ok(await page.getByRole('heading', { name: '寝室区域概览' }).isVisible())
    initial = await page.evaluate(initialLayout)
  } finally {
    release()
    await page.unroute('**/_nuxt/*.js*', holdModule)
  }
  const dorm = page.locator('a[href="/tools/dorm"]')
  await dorm.waitFor({ state: 'visible' })
  assert.deepEqual(await page.evaluate(initialLayout), initial)
  const table = page.getByRole('button', { name: '表格显示方式' }).first()
  await table.click()
  assert.equal(await table.getAttribute('aria-expanded'), 'true')
  await table.click()
  assert.equal(await table.getAttribute('aria-expanded'), 'false')
  assert.deepEqual(errors, [])
  console.log('PASS offline text precedes Nuxt startup, dorm link and table work after delayed hydration')

  // Android can release the page before app-reader.js has been evaluated.
  // The component loader must recover even without a second play callback.
  await page.addInitScript(() => {
    if (location.hash === '#early-release') window.__wikiReaderStarted = true
  })
  await page.goto(entry.href + '?native#early-release', { waitUntil: 'domcontentloaded' })
  await dorm.waitFor({ state: 'visible' })
  assert.equal(await opacity(), '1')
  assert.equal(await page.locator('head script[data-reader-entry]').count(), 0)
  assert.deepEqual(errors, [])
  console.log('PASS early native release still starts article components')

  for (const name of ['coder', 'coder/blog', 'blog-components', 'previews/example']) {
    const html = fs.readFileSync(path.join(root, name, 'index.html'), 'utf8')
    assert.doesNotMatch(html, /data-reader-entry=/, name)
    assert.match(html, /<script type="module" src="\/_nuxt\//, name)
  }
  console.log('PASS interactive directories and showcases retain their normal entry script')

  for (const mode of ['light', 'dark', 'reduced']) {
    const reduced = mode === 'reduced'
    const colorScheme = mode === 'light' ? 'light' : 'dark'
    await page.emulateMedia({ colorScheme, reducedMotion: reduced ? 'reduce' : 'no-preference' })
    for (let pass = 1; pass <= 2; pass++) {
      for (const article of ['/campus/anti-fraud', '/campus/accommodation', '/campus/apps']) {
        await page.goto(origin + article, { waitUntil: 'domcontentloaded' })
        assert.equal(await opacity(), '0')
        await page.waitForFunction(r => window.wikiReaderPrepare?.(r, false), reduced)
        assert.equal(await opacity(), '0')
        const { frames, ...checks } = await page.evaluate(trace, reduced)
        assert.ok(frames >= 6)
        assert.deepEqual(checks, { count: reduced ? 0 : 1, hidden: 0, backwards: 0, top: 1, layouts: 1, clipped: 0, overflow: false })
        assert.ok(await page.evaluate(mode => document.documentElement.classList.contains(mode), colorScheme))
        if (article.endsWith('accommodation')) {
          await dorm.waitFor({ state: 'visible' })
          assert.equal(await page.locator('.dormitory-lookup-frame').count(), 0)
        }
        assert.deepEqual(errors, [])
        console.log('PASS', mode, pass, article, frames, 'frames')
      }
    }
  }
  assert.equal(requests, 0, 'Unrelated articles must not prefetch the map')
  await page.goto(origin + '/campus/major', { waitUntil: 'domcontentloaded' })
  await page.waitForFunction(() => window.wikiReaderPrepare?.(true, false))
  await page.evaluate(() => window.wikiReaderPlay(true))
  const image = page.locator('img[src*="' + map + '"]')
  assert.equal(await image.getAttribute('loading'), 'lazy')
  assert.ok(await page.locator('article.md-tech').isVisible())
  assert.equal(requests, 0, 'The article can open before the map is in view')
  await image.scrollIntoViewIfNeeded()
  const retry = page.getByRole('button', { name: '图片加载失败，点此重试' })
  await retry.click()
  await page.waitForFunction(path => document.querySelector('img[src*="' + path + '"]')?.naturalWidth > 0, map)
  assert.equal(await retry.count(), 0)
  assert.equal(requests, 2, 'One failed request and one explicit retry')
  assert.ok(await page.locator('a[href="' + map + '"]').isVisible())
  assert.deepEqual(errors, [])
  console.log('PASS offline article, lazy map, failed download, retry and original link')

  assert.equal(photoRequests.length, 0, 'Unrelated articles must not prefetch the photo')
  await page.goto(origin + '/campus/map', { waitUntil: 'domcontentloaded' })
  await page.waitForFunction(() => window.wikiReaderPrepare?.(true, false))
  await page.evaluate(() => window.wikiReaderPlay(true))
  await page.locator('.campus-viewport').waitFor({ state: 'visible' })
  if (fs.readFileSync(path.join(root, 'campus/map/index.html'), 'utf8').includes('src="' + photo + '"')) {
    // ClientOnly swaps out the placeholder, leaving a single actionable retry.
    await page.locator('.campus-scene').getByRole('button', { name: '图片加载失败，点此重试' }).waitFor()
    assert.equal(await retry.count(), 1)
    await retry.click()
    await page.waitForFunction(path => document.querySelector('img[src*="' + path + '"]')?.naturalWidth > 0, photo)
    assert.equal(photoRequests.filter(url => url.searchParams.has('retry')).length, 1)
    assert.equal(await retry.count(), 0)
    console.log('PASS teaching building photo fallback recovers with one retry button')
  } else {
    assert.equal(photoRequests.length, 0)
    assert.ok(await page.getByRole('button', { name: '加载全校园' }).isVisible())
    console.log('PASS model viewer stays idle without requesting the fallback photo')
  }
  assert.deepEqual(errors, [])
})
