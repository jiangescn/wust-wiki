import { readFileSync } from 'node:fs'
import { createHash } from 'node:crypto'
import assert from 'node:assert/strict'

const manifest = JSON.parse(readFileSync('vendor/xupt-wiki/migration-manifest.json', 'utf8'))
// Git may check text files out as CRLF on Windows; the manifest hashes use LF.
const readSource = path => readFileSync(path, 'utf8').replaceAll('\r\n', '\n')
const hash = value => createHash('sha256').update(value).digest('hex')
const styles = value => [...value.matchAll(/<style\b[^>]*>[\s\S]*?<\/style>/g)].map(match => match[0])
for (const entry of manifest.components) {
  const source = readSource(entry.original)
  const runtime = readSource(entry.runtime)
  assert.equal(hash(source), entry.sourceSha256, `Source snapshot changed: ${entry.original}`)
  assert.equal(hash(runtime), entry.runtimeSha256, `Update migration record after reviewing: ${entry.runtime}`)
  assert.deepEqual(styles(runtime), styles(source), `Original styles/animations changed: ${entry.runtime}`)
}
console.log(`XUPT source OK: ${manifest.components.length} components, original styles/animations preserved.`)
