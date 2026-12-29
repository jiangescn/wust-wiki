// The source spreadsheets are private to the archive maintainer. This check
// covers the complete public contract and also works in a fresh checkout.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { copyFileSync, constants, lstatSync, mkdirSync, readFileSync, readdirSync } from 'node:fs'
import { join, resolve, sep } from 'node:path'
import { parseArgs } from 'node:util'

const prefix = '/files/curricula/'
const archive = 'https://web.archive.org/web/'
const original = '用户提供／版本待核'
const json = file => JSON.parse(readFileSync(file, 'utf8'))

function official(url) {
  const { protocol, hostname } = new URL(url)
  return ['http:', 'https:'].includes(protocol) && hostname.endsWith('.wust.edu.cn')
}

export function checkIndex(catalog, manifest) {
  const names = new Set(Object.keys(manifest))
  assert(names.size && catalog.records.length, '培养方案目录为空')
  for (const [name, item] of Object.entries(manifest)) {
    assert(/^[a-f0-9]{24}\.(pdf|docx?|xlsx?)$/.test(name), `附件文件名无效 ${name}`)
    assert(/^[a-f0-9]{64}$/.test(item.sha256) && name.startsWith(item.sha256.slice(0, 24)), name)
    assert(Number.isSafeInteger(item.bytes) && item.bytes > 0, name)
  }
  const programs = new Set()
  const references = new Set()
  function document(doc) {
    assert(doc.title && Array.isArray(doc.sources), `资料缺少标题或来源字段 ${doc.url}`)
    if (doc.provenance !== original) {
      assert(doc.sources.length && doc.sources.every(official), `学校来源无效 ${doc.title}`)
    }
    if (doc.format === '网页') {
      assert(doc.url.startsWith(archive) || official(doc.url), `网页地址无效 ${doc.title}`)
      return
    }
    const name = doc.url.slice(prefix.length)
    assert(doc.url.startsWith(prefix) && names.has(name), `附件未登记 ${doc.url}`)
    assert(name.endsWith('.' + doc.format.toLowerCase()), `附件格式不符 ${name}`)
    references.add(name)
  }
  for (const record of catalog.records) {
    assert(record.id && !programs.has(record.id), `专业 ID 缺失或重复 ${record.id}`)
    programs.add(record.id)
    record.documents.forEach(document)
  }
  catalog.collections.forEach(document)
  assert.deepEqual([...names].filter(name => !references.has(name)), [], '清单中存在未引用的附件')
  return { programs: programs.size, documents: names.size }
}

function checkFile(file, item) {
  const stat = lstatSync(file)
  assert(stat.isFile() && stat.size === item.bytes, `文件类型或大小不符 ${file}`)
  const hash = createHash('sha256').update(readFileSync(file)).digest('hex')
  assert.equal(hash, item.sha256, `文件校验失败 ${file}`)
}

function checkFiles(dir, manifest) {
  assert(lstatSync(dir).isDirectory(), `附件目录无效 ${dir}`)
  assert.deepEqual(readdirSync(dir).sort(), Object.keys(manifest).sort(), '附件目录与公开清单不一致')
  let bytes = 0
  for (const [name, item] of Object.entries(manifest)) {
    checkFile(join(dir, name), item)
    bytes += item.bytes
  }
  return bytes
}

export function verifyCatalog(catalog, manifest, { dir, stage, indexOnly }) {
  const result = checkIndex(catalog, manifest)
  if (indexOnly) {
    assert(!stage && !dir, '仅检查索引时不能指定附件目录或镜像目录')
    return result
  }
  const source = resolve(dir ?? 'public/files/curricula')
  result.bytes = checkFiles(source, manifest)
  if (stage) {
    // Do not move originals, merge into an existing mirror or change site URLs.
    const target = resolve(stage)
    assert(target !== source && !target.startsWith(source + sep), '镜像目录必须与源目录分开')
    mkdirSync(target)
    for (const name of Object.keys(manifest)) {
      copyFileSync(join(source, name), join(target, name), constants.COPYFILE_EXCL)
    }
    checkFiles(target, manifest)
  }
  return result
}

if (import.meta.main) {
  const { values } = parseArgs({ options: {
    dir: { type: 'string' }, stage: { type: 'string' }, 'index-only': { type: 'boolean' },
  } })
  const result = verifyCatalog(json('app/data/curricula.json'), json('docs/curricula-public-manifest.json'), {
    dir: values.dir, stage: values.stage, indexOnly: values['index-only'],
  })
  const detail = result.bytes ? `${(result.bytes / 1024 / 1024).toFixed(1)} MiB，已核对文件及 SHA-256` : '仅核对索引'
  console.log(`培养方案 · ${result.programs} 条专业记录，${result.documents} 份附件，${detail}${values.stage ? '，镜像校验通过' : ''}`)
}
