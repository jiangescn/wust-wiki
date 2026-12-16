"""Create one lightweight overview with a named mesh per detail part."""
from io import BytesIO
import json
from pathlib import Path
import struct
import sys
import tempfile

import numpy as np
from PIL import Image

from pack_campus import asset, digest, encode, unpack


def overview_part(source):
    doc, binary = unpack(source)

    def array(index):
        a = doc['accessors'][index]
        view = doc['bufferViews'][a['bufferView']]
        if 'byteStride' in view or 'sparse' in a:
            raise ValueError('Expected packed r091 attributes')
        offset = view.get('byteOffset', 0) + a.get('byteOffset', 0)
        dtype = {5126: '<f4', 5123: '<u2', 5125: '<u4'}[a['componentType']]
        width = {'VEC3': 3, 'VEC4': 4, 'SCALAR': 1}[a['type']]
        return np.frombuffer(binary, dtype, a['count'] * width, offset).reshape(-1, width)

    colors = {}
    def color(index):
        if index in colors:
            return colors[index]
        pbr = doc['materials'][index]['pbrMetallicRoughness']
        rgb = np.array(pbr.get('baseColorFactor', [1, 1, 1])[:3])
        if 'baseColorTexture' in pbr:
            image = doc['textures'][pbr['baseColorTexture']['index']]['source']
            view = doc['bufferViews'][doc['images'][image]['bufferView']]
            start = view.get('byteOffset', 0)
            with Image.open(BytesIO(binary[start:start+view['byteLength']])) as texture:
                mean = np.array(texture.convert('RGB').resize((1, 1), Image.Resampling.BOX))[0, 0]
                rgb = rgb * (mean / 255) ** 2.2
        colors[index] = np.rint(rgb.clip(0, 1) * 255).astype('u1')
        return colors[index]

    chunks = []
    for node in doc['nodes']:
        if 'mesh' not in node:
            continue
        if set(node) - {'mesh', 'extensions', 'name'}:
            raise ValueError('Unexpected transform in batched source')
        attrs = node.get('extensions', {}).get('EXT_mesh_gpu_instancing', {}).get('attributes')
        for prim in doc['meshes'][node['mesh']]['primitives']:
            pos = array(prim['attributes']['POSITION'])
            faces = array(prim['indices']).reshape(-1, 3)
            if attrs:
                # Expand GPU instances in their original world-space frames.
                t, q, s = (array(attrs[key])[:, None] for key in ('TRANSLATION', 'ROTATION', 'SCALE'))
                v = pos * s
                axis = q[:, :, :3]
                cross = 2 * np.cross(axis, v)
                pos = (v + q[:, :, 3:] * cross + np.cross(axis, cross) + t).reshape(-1, 3)
                faces = (faces + np.arange(len(t))[:, None, None] * v.shape[1]).reshape(-1, 3)
            # Cluster vertices on the same grid across all parts. Keep small ground
            # offsets so the lake, paths and ground plane stay at different depths.
            grid = np.rint(pos / 1.5) * 1.5
            low = pos[:, 1] < 1.5
            grid[low, 1] = np.round(pos[low, 1], 2)
            tris = grid[faces]
            normals = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])
            mask = (normals * normals).sum(axis=1) > 0.25
            tris = tris[mask]
            if not len(tris):
                continue
            packed = np.empty((len(tris), 3), dtype=[('p', '<f4', 3), ('rgb', 'u1', 4)])
            packed['p'] = tris
            packed['rgb'][:, :, :3] = color(prim['material'])
            packed['rgb'][:, :, 3] = 255
            chunks.append(packed)
    if not chunks:
        return None
    # Small foliage and facade details often collapse to the same triangle.
    # The preview material is double-sided, so winding does not affect coverage.
    triangles = np.concatenate(chunks)
    coords = np.rint(triangles['p'] * 100).astype('i8')
    _, ids = np.unique(coords.reshape(-1, 3), axis=0, return_inverse=True)
    keys = np.sort(ids.reshape(-1, 3), axis=1)
    _, keep = np.unique(keys, axis=0, return_index=True)
    return triangles[np.sort(keep)].reshape(-1)


def make_glb(parts, source, target):
    doc = dict(asset=dict(version='2.0'), scene=0, scenes=[dict(nodes=[])], nodes=[], meshes=[],
               accessors=[], bufferViews=[], materials=[dict(doubleSided=True,
               pbrMetallicRoughness=dict(metallicFactor=0, roughnessFactor=1))])
    binary = bytearray()
    for part in parts:
        index = part['part']
        data = (source / f'{index}.glb').read_bytes()
        if digest(data) != part['sha256']:
            raise ValueError(f'Wrong source: {index}')
        vertices = overview_part(data)
        if vertices is None:
            continue
        i = len(doc['meshes'])
        doc['scenes'][0]['nodes'].append(i)
        doc['nodes'].append(dict(mesh=i, name=f'part_{index}'))
        doc['meshes'].append(dict(primitives=[dict(material=0, attributes=dict(POSITION=i*2, COLOR_0=i*2+1))]))
        doc['bufferViews'].append(dict(buffer=0, byteOffset=len(binary), byteLength=vertices.nbytes,
                                       byteStride=16, target=34962))
        doc['accessors'].extend([
            dict(bufferView=i, count=len(vertices), componentType=5126, type='VEC3',
                 min=vertices['p'].min(axis=0).tolist(), max=vertices['p'].max(axis=0).tolist()),
            dict(bufferView=i, count=len(vertices), componentType=5121, type='VEC4',
                 byteOffset=12, normalized=True),
        ])
        binary.extend(vertices.tobytes())
        print(index, len(vertices)//3, flush=True)
    doc['buffers'] = [dict(byteLength=len(binary))]
    meta = json.dumps(doc).encode()
    meta += b' ' * (-len(meta) % 4)
    with target.open('wb') as f:
        f.write(struct.pack('<4sIII4s', b'glTF', 2, 28+len(meta)+len(binary), len(meta), b'JSON'))
        f.write(meta)
        f.write(struct.pack('<I4s', len(binary), b'BIN\0'))
        f.write(binary)


def main(source, output, cli):
    original = json.loads((source / 'latest.json').read_bytes())
    detail = json.loads((output / 'detail.json').read_bytes())
    if any(original[k] != detail[k] for k in ('version', 'source_sha256', 'material_revision', 'part_count')):
        raise ValueError('Overview and detail must use identical sources')
    with tempfile.TemporaryDirectory() as temp:
        path = Path(temp) / 'overview.glb'
        make_glb(original['parts'], source, path)
        data = encode(cli, path, ['-kn', '-noq'])
    gltf, _ = unpack(data)
    names = {n.get('name') for n in gltf['nodes'] if 'mesh' in n}
    if names != {f'part_{p["part"]}' for p in detail['parts']}:
        raise ValueError(f'Incomplete overview ({len(names)} parts)')
    detail['overview'] = asset(output, 'overview', data)
    print(detail['overview'])
    (output / 'latest.json').write_text(json.dumps(detail, indent=2), encoding='utf8')


if __name__ == '__main__':
    main(*map(Path, sys.argv[1:]))
