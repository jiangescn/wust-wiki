"""Build a local Meshopt release from the original r091 GLBs. Never uploads."""
import argparse
import gzip
import hashlib
import json
import struct
import subprocess
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from tempfile import TemporaryDirectory


def digest(data):
    return hashlib.sha256(data).hexdigest()


def unpack(data):
    magic, version, length, size, kind = struct.unpack_from('<4sIIII', data)
    if (magic, version, length, kind) != (b'glTF', 2, len(data), 0x4e4f534a):
        raise ValueError('Invalid GLB')
    return json.loads(data[20:20+size]), memoryview(data)[28+size:]


def image_hashes(doc, binary):
    hashes = []
    for image in doc.get('images', []):
        view = doc['bufferViews'][image['bufferView']]
        start = view.get('byteOffset', 0)
        hashes.append(digest(binary[start:start+view['byteLength']]))
    return sorted(hashes)


def triangles(doc):
    total = 0
    for node in doc['nodes']:
        if 'mesh' not in node:
            continue
        attrs = node.get('extensions', {}).get('EXT_mesh_gpu_instancing', {}).get('attributes')
        instances = doc['accessors'][next(iter(attrs.values()))]['count'] if attrs else 1
        for prim in doc['meshes'][node['mesh']]['primitives']:
            if prim.get('mode', 4) != 4:
                raise ValueError('Expected triangles')
            index = prim.get('indices', prim['attributes']['POSITION'])
            total += doc['accessors'][index]['count'] // 3 * instances
    return total


def encode(cli, source, flags):
    with TemporaryDirectory() as temp:
        target = Path(temp) / 'packed.glb'
        completed = subprocess.run(['node', cli, '-i', source, '-o', target, '-cc', '-ce', 'ext', *flags],
                                   check=True, capture_output=True, text=True, encoding="utf8")
        log = (completed.stdout + completed.stderr).strip()
        if log:
            print(source.name, log, flush=True)
        if 'significant error' in log and '-vpf' not in flags:
            return encode(cli, source, [*flags, '-vpf'])
        return target.read_bytes()


def asset(output, name, data):
    zipped = gzip.compress(data, compresslevel=9, mtime=0)
    path = f'{name}-{digest(zipped)[:16]}.glb'
    (output / path).write_bytes(zipped)
    return dict(path=path, bytes=len(data), sha256=digest(data),
                gzip_bytes=len(zipped), gzip_sha256=digest(zipped))


def build_part(part, args):
    i = part['part']
    source = args.source / f'{i}.glb'
    raw = source.read_bytes()
    if digest(raw) != part['sha256']:
        raise ValueError(f'Source SHA mismatch: {i}')
    doc, binary = unpack(raw)
    flags = ['-mi', '-km', '-kv']
    precision = ['-vp', '16', '-vt', '16', '-vn', '12']
    for mode in [precision, ['-noq']]:
        packed = encode(args.cli, source, flags + mode)
        result, payload = unpack(packed)
        if triangles(result) == triangles(doc) and image_hashes(result, payload) == image_hashes(doc, binary):
            break
    else:
        # Some exports contain degenerate triangles that gltfpack drops even with -noq.
        # Preserve the original part when we cannot reproduce its counts exactly.
        mode, packed, result = ['original'], raw, doc
    entry = asset(args.output, f'part-{i:03}', packed)
    print(i, mode[0], entry['gzip_bytes'], flush=True)
    encoding = {'-vp': 'meshopt-q16', '-noq': 'meshopt-float', 'original': 'original'}[mode[0]]
    return dict(part=i, scene_triangles=triangles(result), encoding=encoding, **entry)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path, help='latest.json and uncompressed 0.glb, 1.glb, ...')
    parser.add_argument('output', type=Path)
    parser.add_argument('--cli', type=Path, required=True, help='gltfpack 1.3.0 cli.js')
    parser.add_argument('--jobs', type=int, default=2)
    args = parser.parse_args()
    args.output.mkdir(exist_ok=True, parents=True)
    manifest = json.loads((args.source / 'latest.json').read_bytes())
    parts = manifest['parts']
    if [p['part'] for p in parts] != list(range(len(parts))):
        raise ValueError('Preview requires consecutive part IDs starting at zero')
    with ThreadPoolExecutor(args.jobs) as pool:
        entries = list(pool.map(lambda p: build_part(p, args), parts))
    info = {k: manifest[k] for k in ('version', 'source_sha256', 'material_revision')}
    info.update(parts=entries, part_count=len(entries), format='Meshopt GLB',
                scene_triangles=sum(p['scene_triangles'] for p in entries),
                gzip_bytes=sum(p['gzip_bytes'] for p in entries), bytes=sum(p['bytes'] for p in entries))
    (args.output / 'detail.json').write_text(json.dumps(info, indent=2), encoding='utf8')
    print('Detail bytes', info['gzip_bytes'])


if __name__ == '__main__':
    main()
