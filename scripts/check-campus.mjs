import { readFile } from 'node:fs/promises'
import { resolve } from 'node:path'
import { createHash } from 'node:crypto'
import { gunzipSync } from 'node:zlib'
import assert from 'node:assert/strict'
import { MeshoptDecoder } from 'three/addons/libs/meshopt_decoder.module.js'

const base = resolve(process.argv[2] || 'artifacts/campus-m4-preview')
const manifest = JSON.parse(await readFile(resolve(base, 'latest.json')))
const hash = bytes => createHash('sha256').update(bytes).digest('hex')
await MeshoptDecoder.ready
let buffers = 0
let triangles = 0
let overviewTriangles = 0
const { parts, overview } = manifest
for (const asset of [overview, ...parts]) {
  assert.match(asset.path, /^(overview|part-\d+)-[a-f0-9]+\.glb$/)
  const gzip = await readFile(resolve(base, asset.path))
  assert.equal(hash(gzip), asset.gzip_sha256)
  assert.equal(gzip.length, asset.gzip_bytes)
  const bytes = gunzipSync(gzip)
  assert.equal(hash(bytes), asset.sha256)
  assert.equal(bytes.length, asset.bytes)
  const size = bytes.readUInt32LE(12)
  const gltf = JSON.parse(bytes.subarray(20, 20 + size).toString())
  const bin = bytes.subarray(28 + size)
  for (const view of gltf.bufferViews) {
    const data = view.extensions?.EXT_meshopt_compression
    if (!data) continue
    const { count, byteStride, byteOffset = 0, byteLength, mode, filter } = data
    assert.equal(count * byteStride, view.byteLength)
    MeshoptDecoder.decodeGltfBuffer(new Uint8Array(view.byteLength), count, byteStride,
      bin.subarray(byteOffset, byteOffset + byteLength), mode, filter)
    buffers++
  }
  if (asset === overview) {
    const nodes = gltf.scenes[gltf.scene ?? 0].nodes.map(i => gltf.nodes[i])
    assert.deepEqual(nodes.map(n => n.name).sort(), parts.map((_, i) => `part_${i}`).sort())
    for (const node of nodes) {
      const [primitive] = gltf.meshes[node.mesh].primitives
      overviewTriangles += gltf.accessors[primitive.indices].count / 3
    }
  } else {
    assert.equal(asset.part, parts.indexOf(asset))
    triangles += asset.scene_triangles
  }
}
assert.equal(triangles, manifest.scene_triangles)
assert.equal(parts.reduce((sum, p) => sum + p.gzip_bytes, 0), manifest.gzip_bytes)
console.log({ buffers, overviewTriangles, triangles, totalGzip: manifest.gzip_bytes + overview.gzip_bytes })
