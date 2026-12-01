import assert from 'node:assert/strict'
import { readFile } from 'node:fs/promises'
import { createHash } from 'node:crypto'

const rows = JSON.parse(await readFile('app/data/competitions-2024.json', 'utf8'))
const rows2025 = JSON.parse(await readFile('app/data/competitions-2025.json', 'utf8'))
const officialUrls = JSON.parse(await readFile('app/data/competition-official-urls.json', 'utf8'))
assert.deepEqual(rows.map(item => item.id), Array.from({ length: 253 }, (_, index) => index + 1))
const counts = Object.fromEntries(['A1', 'A2', 'B1', 'B2', 'C1', 'C2'].map(level => [level, rows.filter(item => item.level === level).length]))
assert.deepEqual(counts, { A1: 3, A2: 17, B1: 88, B2: 65, C1: 61, C2: 19 })
const pageEnds = [12, 25, 37, 49, 61, 73, 86, 100, 114, 128, 141, 153, 166, 180, 193, 206, 219, 232, 246, 253]
for (const item of rows) {
  assert.equal(item.pdfPage, 8 + pageEnds.findIndex(end => item.id <= end))
  assert.equal(item.printedPage, item.pdfPage + 1)
  assert.ok(item.name && item.host && item.organizers.length && item.organizers.every(Boolean), `incomplete row ${item.id}`)
  assert.equal(typeof item.ranked, 'boolean')
  if (item.id >= 109) assert.equal(item.audience, null)
  else assert.ok(['本科生', '研究生', '全校学生'].includes(item.audience))
}
const rowIds = new Set(rows.map(item => String(item.id)))
for (const [id, url] of Object.entries(officialUrls)) {
  assert.ok(rowIds.has(id), `official URL points to unknown row ${id}`)
  assert.match(url, /^https?:\/\/\S+$/, `invalid official URL for row ${id}`)
}
assert.equal(rows[35].level, 'B1')
assert.equal(rows[135].level, 'B2')
assert.equal(rows[44].level, 'B1')
assert.equal(rows[149].level, 'B2')
assert.notEqual(rows[203].host, rows[205].host)
assert.equal(rows[177].name, '全国大学生电化学测量技术')
assert.equal(createHash('sha256').update(await readFile('public/files/competition-catalog-2024.pdf')).digest('hex'), '15aad60fab950635ede78f78cc0a9c4eaa3ed71e601d964ae7f9c3ac5a4054e8')
assert.deepEqual(rows2025.map(item => item.id), Array.from({ length: 224 }, (_, index) => index + 1))
assert.deepEqual(Object.fromEntries(['A1', 'A2', 'B1', 'B2', 'C'].map(level => [level, rows2025.filter(item => item.level === level).length])), { A1: 3, A2: 25, B1: 83, B2: 73, C: 40 })
const pageEnds2025 = [14, 29, 44, 58, 75, 91, 104, 120, 136, 151, 166, 181, 196, 211, 224]
for (const item of rows2025) {
  assert.equal(item.pdfPage, 9 + pageEnds2025.findIndex(end => item.id <= end))
  assert.equal(item.printedPage, item.pdfPage)
  assert.ok(item.name && item.host && item.organizers.length && item.organizers.every(Boolean), `incomplete 2025 row ${item.id}`)
  assert.equal(typeof item.ranked, 'boolean')
  if (item.id >= 112) assert.equal(item.audience, null)
  else assert.ok(['本科生', '研究生', '全校学生'].includes(item.audience))
}
assert.deepEqual(rows2025[140].organizers, ['资源与环境工程学院', '材料学部'])
assert.equal(createHash('sha256').update(await readFile('public/files/competition-catalog-2025.pdf')).digest('hex'), '7104ffcae2725d4433ef792499fa15aa0b1bb7e5fd98696a72b26422c44109b9')
console.log(`Competition sources OK: 2025: 224 rows, five categories, 24-page source; 2024: 253 rows, six categories, ${Object.keys(officialUrls).length} official URL mappings, 27-page source.`)
