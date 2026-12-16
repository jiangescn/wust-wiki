// Local preview of a gzip-encoded release without changing the public manifest.
import { createServer } from 'node:http'
import { readFile, stat } from 'node:fs/promises'
import { createReadStream } from 'node:fs'
import { resolve } from 'node:path'
import { pipeline } from 'node:stream/promises'

const directory = resolve(process.argv[2] || 'artifacts/campus-m4-preview')
const manifest = await readFile(resolve(directory, 'latest.json'))
const { parts, overview } = JSON.parse(manifest)
const files = new Map()
for (const part of [overview, ...parts]) {
  if (!/^(overview|part-\d+)-[a-f0-9]+\.glb$/.test(part.path)) throw new Error('Invalid part name')
  const file = resolve(directory, part.path)
  if ((await stat(file)).size !== part.gzip_bytes) throw new Error(`Size mismatch: ${part.path}`)
  files.set('/' + part.path, file)
}

createServer(async (req, res) => {
  const origin = req.headers.origin
  if (origin && /^http:\/\/(127\.0\.0\.1|localhost):\d+$/.test(origin)) {
    res.setHeader('Access-Control-Allow-Origin', origin)
    res.setHeader('Vary', 'Origin')
  }
  if (req.url === '/latest.json') {
    res.writeHead(200, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' })
    res.end(manifest)
    return
  }
  const file = files.get(req.url)
  if (!file) return res.writeHead(404).end()
  res.writeHead(200, {
    'Content-Type': 'model/gltf-binary',
    'Content-Encoding': 'gzip',
    'Cache-Control': 'public, max-age=31536000, immutable',
  })
  try {
    await pipeline(createReadStream(file), res)
  } catch {
    res.destroy()
  }
}).listen(4195, '127.0.0.1', () => console.log('http://127.0.0.1:4195/latest.json'))
