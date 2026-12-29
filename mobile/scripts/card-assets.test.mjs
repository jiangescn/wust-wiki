import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { test } from 'node:test'

test('一卡通模型、字表与许可在检出后完整可用', () => {
  const read = name => readFileSync(new URL('../../assets/campus-card/' + name, import.meta.url))
  const manifest = JSON.parse(read('manifest.json'))
  for (const [name, expected] of [['common.onnx', manifest.sha256], ['charset.json', manifest.charsetSha256]]) {
    assert.equal(createHash('sha256').update(read(name)).digest('hex'), expected, name)
  }
  assert(read('LICENSE-ddddocr.txt').length > 0)
})
