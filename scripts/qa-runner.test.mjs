import assert from 'node:assert/strict'
import { EventEmitter } from 'node:events'
import { test } from 'node:test'
import { withBrowser } from './qa/browser.cjs'

test('browser checks isolate page errors, preserve launch flags and close on failure', async (t) => {
  const configured = process.env.WIKI_QA_URL
  t.after(() => {
    if (configured === undefined) delete process.env.WIKI_QA_URL
    else process.env.WIKI_QA_URL = configured
  })
  let closed = 0
  const launches = []
  const chromium = { launch: async options => {
    launches.push(options)
    return { async close() { closed++ } }
  } }
  delete process.env.WIKI_QA_URL
  const options = { port: 4194, args: ['--enable-unsafe-swiftshader'] }
  await assert.rejects(withBrowser(async ({ base, watch, errors }) => {
    assert.equal(base, 'http://127.0.0.1:4194')
    const page = new EventEmitter()
    watch(page)
    page.emit('pageerror', new Error('synthetic'))
    assert.deepEqual(errors, ['synthetic'])
    throw new Error('test failed')
  }, options, chromium), /test failed/)
  assert.equal(closed, 1)
  assert.deepEqual(launches[0], { channel: 'msedge', headless: true, args: options.args })
  process.env.WIKI_QA_URL = 'http://localhost:4711/'
  await withBrowser(async ({ base, errors }) => {
    assert.equal(base, 'http://localhost:4711')
    assert.deepEqual(errors, [])
  }, {}, chromium)
  assert.equal(closed, 2)
})
