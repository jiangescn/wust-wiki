import assert from 'node:assert/strict'
import { createServer } from 'node:http'
import { test } from 'node:test'
import { createFoodClient } from '../app/utils/food-client.ts'

async function fixture(t, respond, options = {}) {
  let requests = 0
  const server = createServer((req, res) => respond(req, res, ++requests))
  await new Promise(resolve => server.listen(0, '127.0.0.1', resolve))
  const client = createFoodClient(`http://127.0.0.1:${server.address().port}`, { retryDelayMs: 5, ...options })
  t.after(() => { client.dispose(); server.closeAllConnections(); server.close() })
  return { client, count: () => requests }
}
const success = res => { res.setHeader('Content-Type', 'application/json'); res.end('{"data":[{"id":"canteen-nanyuan"}]}') }

test('a transient gateway error recovers without a user reload', async t => {
  const { client, count } = await fixture(t, (_, res, n) => n === 1 ? res.writeHead(502).end('Bad Gateway') : success(res))
  assert.deepEqual(await client.get('/canteens'), [{ id: 'canteen-nanyuan' }])
  assert.equal(count(), 2)
})

test('a request timeout recovers once', async t => {
  const { client, count } = await fixture(t, (_, res, n) => { if (n > 1) success(res) }, { timeoutMs: 80 })
  assert.equal((await client.get('/canteens')).length, 1)
  assert.equal(count(), 2)
})

test('persistent failures stop after two attempts', async t => {
  const { client, count } = await fixture(t, (_, res) => res.writeHead(503).end('{"error":{"message":"Unavailable"}}'))
  await assert.rejects(client.get('/canteens'), { status: 503 })
  assert.equal(count(), 2)
})

test('a timeout while reading the response body also retries', async t => {
  const { client, count } = await fixture(t, (_, res, n) => {
    if (n === 1) { res.writeHead(200, { 'Content-Type': 'application/json' }); res.write('{"data":') }
    else success(res)
  }, { timeoutMs: 80 })
  assert.equal((await client.get('/canteens')).length, 1)
  assert.equal(count(), 2)
})

test('404 and invalid successful JSON are not retried', async t => {
  for (const status of [404, 200]) {
    const { client, count } = await fixture(t, (_, res) => res.writeHead(status).end('not json'))
    await assert.rejects(client.get('/canteens'), { status, code: 'INVALID_RESPONSE' })
    assert.equal(count(), 1)
  }
})

test('leaving the page aborts the active request and prevents retry', async t => {
  let received
  const started = new Promise(resolve => { received = resolve })
  const { client, count } = await fixture(t, () => received())
  const pending = client.get('/canteens')
  const rejected = assert.rejects(pending, { name: 'AbortError' })
  await started
  client.dispose()
  await rejected
  await assert.rejects(client.get('/canteens'), { name: 'AbortError' })
  assert.equal(count(), 1)
})
