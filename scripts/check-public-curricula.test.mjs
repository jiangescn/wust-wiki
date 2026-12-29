import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { mkdirSync, mkdtempDisposableSync, readFileSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { test } from 'node:test'
import { verifyCatalog } from './check-public-curricula.mjs'

function fixture() {
  const body = '%PDF-sample'
  const sha256 = createHash('sha256').update(body).digest('hex')
  const name = sha256.slice(0, 24) + '.pdf'
  const manifest = { [name]: { sha256, bytes: body.length } }
  const doc = { title: '样例', sources: ['https://example.wust.edu.cn/a.pdf'], format: 'PDF', url: '/files/curricula/' + name }
  const catalog = { records: [{ id: 'one', documents: [doc] }], collections: [] }
  return { body, name, manifest, catalog, doc }
}

test('轻量检出可单独核对索引，缺少引用、来源或附件映射会失败', () => {
  const { catalog, manifest, doc } = fixture()
  const check = () => verifyCatalog(catalog, manifest, { indexOnly: true })
  assert.deepEqual(check(), { programs: 1, documents: 1 })
  assert.throws(() => verifyCatalog(catalog, manifest, { stage: 'unused', indexOnly: true }), /仅检查索引/)
  catalog.records[0].documents = []
  assert.throws(check, /未引用/)
  catalog.collections.push(doc)
  check()
  doc.sources = []
  assert.throws(check, /学校来源/)
  doc.provenance = '用户提供／版本待核'
  check()
  doc.url = '/files/curricula/../x.pdf'
  assert.throws(check, /未登记/)
})

test('镜像只复制已核验的公开文件，拒绝覆盖、篡改和额外文件', () => {
  using root = mkdtempDisposableSync(join(tmpdir(), 'wiki-curricula-'))
  const { catalog, manifest, name, body } = fixture()
  const dir = join(root.path, 'source'), stage = join(root.path, 'copy')
  mkdirSync(dir)
  writeFileSync(join(dir, name), body)
  const copy = () => verifyCatalog(catalog, manifest, { dir, stage })
  assert.equal(copy().bytes, body.length)
  assert.equal(readFileSync(join(stage, name), 'utf8'), body)
  assert.throws(copy, { code: 'EEXIST' })
  writeFileSync(join(dir, name), 'X' + body.slice(1))
  assert.throws(copy, /校验失败/)
  writeFileSync(join(dir, 'other'), 'extra')
  assert.throws(copy, /与公开清单不一致/)
})
