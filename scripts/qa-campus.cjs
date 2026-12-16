// Playwright + Edge. Intercept only model requests; never download the live campus.
const { chromium } = require('playwright')
const assert = require('node:assert/strict')
const base = process.env.WIKI_QA_URL || 'http://127.0.0.1:4194'

function fixture(count) {
  const data = Buffer.from(new Float32Array([-1, 0, 0, 1, 0, 0, 0, 1, 0]).buffer)
  const nodes = Array.from({ length: count }, (_, i) => ({
    name: `part_${i}`, mesh: 0, translation: [i * 2, 0, 0],
  }))
  const json = JSON.stringify({
    asset: { version: '2.0' }, scene: 0, scenes: [{ nodes: nodes.map((_, i) => i) }], nodes,
    meshes: [{ primitives: [{ attributes: { POSITION: 0 } }] }],
    accessors: [{ bufferView: 0, componentType: 5126, type: 'VEC3', count: 3, min: [-1, 0, 0], max: [1, 1, 0] }],
    bufferViews: [{ buffer: 0, byteLength: data.length }], buffers: [{ byteLength: data.length }],
  })
  const meta = Buffer.from(json.padEnd(Math.ceil(json.length / 4) * 4))
  const header = Buffer.from(new Uint32Array([0x46546c67, 2, 28 + meta.length + data.length, meta.length, 0x4e4f534a]).buffer)
  return Buffer.concat([header, meta, Buffer.from(new Uint32Array([data.length, 0x004e4942]).buffer), data])
}

async function main() {
  const browser = await chromium.launch({ channel: 'msedge', args: ['--enable-unsafe-swiftshader'] })
  try {
    const errors = []
    const detail = fixture(1)
    const overview = fixture(7)
    const page = await browser.newPage({ viewport: { width: 390, height: 844 } })
    page.on('pageerror', err => errors.push(err.message))
    const headers = { 'Access-Control-Allow-Origin': '*', 'Cache-Control': 'no-store' }
    const root = page.locator('.campus-scene')
    const wait = (loaded, remaining, state) => page.waitForSelector(
      `[data-loaded-parts="${loaded}"][data-overview-parts="${remaining}"][data-model-state="${state}"]`)
    let mode = 'fail'
    let requests = 0
    const first = Promise.withResolvers()
    const rest = Promise.withResolvers()
    await page.route(/\/(?:latest|manifest)\.json(?:\?.*)?$/, route => route.fulfill({
      headers,
      json: {
        version: 'test',
        overview: mode === 'legacy' ? undefined : { path: 'outline.glb', bytes: overview.length },
        parts: Array.from({ length: 7 }, (_, i) => ({ path: `detail-${i}.glb`, bytes: detail.length })),
      },
    }))
    await page.route('**/*.glb', async route => {
      const url = route.request().url()
      if (url.endsWith('outline.glb')) {
        return route.fulfill({ headers, status: mode === 'missing' ? 404 : 200, body: overview })
      }
      requests++
      if (mode === 'fail') {
        await (url.endsWith('detail-4.glb') ? first : rest).promise
        if (url.endsWith('detail-2.glb')) return route.fulfill({ headers, status: 503 })
      }
      await route.fulfill({ headers, body: detail })
    })
    const start = async () => {
      await page.goto(base + '/campus/map', { waitUntil: 'domcontentloaded' })
      await root.getByText('加载全校园').click()
    }
    await start()
    await wait(0, 7, 'loading')
    await root.getByText('重置视角').click()
    await page.waitForTimeout(250)
    assert.equal(requests, 6)
    first.resolve()
    await wait(1, 6, 'loading')
    rest.resolve()
    await wait(6, 1, 'error')
    assert.equal(requests, 7)
    assert(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth))
    mode = 'success'
    await root.getByText('重试').click()
    await wait(7, 0, 'ready')
    assert.equal(await root.locator('canvas').count(), 1)
    for (mode of ['missing', 'legacy']) {
      await start()
      await wait(7, 0, 'ready')
    }
    assert.deepEqual(errors, [])
    console.log('Campus OK: overview, six downloads, partial failure, retry, 404, legacy, mobile width')
  } finally {
    await browser.close()
  }
}
main().catch(error => { console.error(error); process.exitCode = 1 })
