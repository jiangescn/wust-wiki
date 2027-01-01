import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { readFileSync, statSync } from 'node:fs'
import { join, posix } from 'node:path'
import { test } from 'node:test'
import { fileURLToPath } from 'node:url'

const cwd = fileURLToPath(new URL('../', import.meta.url))
const files = new Set(execFileSync('git', ['ls-files', '-co', '--exclude-standard', '-z'], {
  cwd, encoding: 'utf8', maxBuffer: 16 * 1024 * 1024,
}).split('\0').filter(file => file && statSync(join(cwd, file), { throwIfNoEntry: false })?.isFile()))
const documents = [...files].filter(file => file.endsWith('.md'))
const folders = new Set(['.'])
for (const file of files) {
  let parent = posix.dirname(file)
  while (!folders.has(parent)) {
    folders.add(parent)
    parent = posix.dirname(parent)
  }
}

function localLinks(file) {
  const text = readFileSync(join(cwd, file), 'utf8')
  const links = []
  for (const match of text.matchAll(/\]\(([^)\s]+)(?:\s+"[^"]*")?\)/g)) {
    const [target] = match[1].split(/[?#]/, 1)
    if (!target || /^(?:\/|[a-z][\w+.-]*:|\{)/i.test(target)) continue
    links.push(posix.join(posix.dirname(file), decodeURIComponent(target)).replace(/\/$/, ''))
  }
  return links
}

test('维护文档只引用检出后存在的文件和目录，路径大小写一致', () => {
  const missing = []
  for (const file of documents) {
    // Upstream snapshots keep their original links. Content has a separate route check.
    if (/^(?:vendor|content)\//.test(file)) continue
    for (const dest of localLinks(file)) {
      if (!files.has(dest) && !folders.has(dest)) missing.push(file + ' -> ' + dest)
    }
  }
  assert.deepEqual(missing, [])
})

test('归档记录仍可通过维护目录或 Android 版本索引找到', () => {
  const catalog = new Set(localLinks('docs/documentation-catalog.md'))
  const history = new Set(localLinks('mobile/HISTORY.md'))
  const missing = documents.filter(file =>
    (file.startsWith('docs/archive/') && !catalog.has(file)) ||
    (file.startsWith('mobile/migration/archive/') && !history.has(file)))
  assert.deepEqual(missing, [])
})
