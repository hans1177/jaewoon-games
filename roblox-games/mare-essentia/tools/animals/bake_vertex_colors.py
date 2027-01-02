#!/usr/bin/env python3
# 파일명: tools/animals/bake_vertex_colors.py
# 동물·몬스터 glb 의 색 텍스처(baseColorTexture)·재질색을 정점색(COLOR_0)으로 굽는다.
# 이유: Roblox 가져오기에서 텍스처 이미지가 빠지면 흰/회색 '장난감' 모습이 된다(정점색이 있는 사슴·곰은 정상).
# 뼈·스킨·애니메이션·UV·재질은 그대로 두고 COLOR_0 만 추가한다. 결정적. 사용: python3 bake_vertex_colors.py in.glb out.glb
import json, struct, sys, io
import numpy as np
from PIL import Image

CT = {5126: np.float32, 5123: np.uint16, 5121: np.uint8, 5125: np.uint32, 5122: np.int16, 5120: np.int8}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}

def load(path):
    b = open(path, 'rb').read()
    assert b[:4] == b'glTF'
    jl = struct.unpack('<I', b[12:16])[0]
    j = json.loads(b[20:20 + jl])
    off = 20 + jl
    binc = b''
    if off < len(b):
        bl = struct.unpack('<I', b[off:off + 4])[0]
        binc = b[off + 8:off + 8 + bl]
    return j, bytearray(binc)

def acc(j, buf, i):
    a = j['accessors'][i]; bv = j['bufferViews'][a['bufferView']]
    n = NC[a['type']]; dt = np.dtype(CT[a['componentType']])
    o = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    stride = bv.get('byteStride') or n * dt.itemsize
    raw = np.frombuffer(bytes(buf), dtype=np.uint8, count=stride * (a['count'] - 1) + n * dt.itemsize, offset=o)
    out = np.empty((a['count'], n), dtype=dt)
    for k in range(a['count']):
        out[k] = np.frombuffer(raw[k * stride:k * stride + n * dt.itemsize].tobytes(), dtype=dt)
    if a.get('normalized'):
        out = out.astype(np.float32) / float(np.iinfo(dt).max)
    return out.astype(np.float32)

def image_of(j, buf, tex_index, cache):
    if tex_index in cache: return cache[tex_index]
    src = j['textures'][tex_index].get('source')
    img = j['images'][src]
    if 'bufferView' in img:
        bv = j['bufferViews'][img['bufferView']]
        data = bytes(buf[bv.get('byteOffset', 0):bv.get('byteOffset', 0) + bv['byteLength']])
    else:
        raise RuntimeError('external image not supported')
    im = Image.open(io.BytesIO(data)).convert('RGB')
    arr = np.asarray(im, dtype=np.float32) / 255.0
    arr = np.where(arr <= 0.04045, arr / 12.92, ((arr + 0.055) / 1.055) ** 2.4)  # sRGB → 선형
    cache[tex_index] = arr
    return arr

def bake(src, dst):
    j, buf = load(src)
    cache = {}
    new_chunks = []
    base = len(buf)
    changed = 0
    for mesh in j.get('meshes', []):
        for p in mesh['primitives']:
            if 'COLOR_0' in p['attributes']: continue
            count = j['accessors'][p['attributes']['POSITION']]['count']
            col = np.ones((count, 3), dtype=np.float32)
            m = j['materials'][p['material']] if 'material' in p else {}
            pbr = m.get('pbrMetallicRoughness', {})
            factor = np.array(pbr.get('baseColorFactor', [1, 1, 1, 1])[:3], dtype=np.float32)
            t = pbr.get('baseColorTexture')
            if t is not None and 'TEXCOORD_%d' % t.get('texCoord', 0) in p['attributes']:
                uv = acc(j, buf, p['attributes']['TEXCOORD_%d' % t.get('texCoord', 0)])
                tr = t.get('extensions', {}).get('KHR_texture_transform')
                if tr:
                    s = tr.get('scale', [1, 1]); o = tr.get('offset', [0, 0])
                    uv = uv * np.array(s) + np.array(o)
                img = image_of(j, buf, t['index'], cache)
                h, w, _ = img.shape
                u = np.mod(uv[:, 0], 1.0); v = np.mod(uv[:, 1], 1.0)
                x = np.clip((u * (w - 1)).round().astype(int), 0, w - 1)
                y = np.clip((v * (h - 1)).round().astype(int), 0, h - 1)
                col = img[y, x]
            col = np.clip(col * factor, 0, 1)
            data = np.concatenate([(col * 255).round().astype(np.uint8), np.full((count, 1), 255, np.uint8)], axis=1).tobytes()
            pad = (-len(data)) % 4
            off = base + sum(len(c) for c in new_chunks)
            new_chunks.append(data + b'\0' * pad)
            j['bufferViews'].append({'buffer': 0, 'byteOffset': off, 'byteLength': len(data)})
            j['accessors'].append({'bufferView': len(j['bufferViews']) - 1, 'componentType': 5121, 'normalized': True,
                                   'count': count, 'type': 'VEC4'})
            p['attributes']['COLOR_0'] = len(j['accessors']) - 1
            changed += 1
    if changed == 0: return 0
    for c in new_chunks: buf += c
    j['buffers'][0]['byteLength'] = len(buf)
    js = json.dumps(j, separators=(',', ':')).encode()
    js += b' ' * ((-len(js)) % 4)
    buf += b'\0' * ((-len(buf)) % 4)
    total = 12 + 8 + len(js) + 8 + len(buf)
    out = b'glTF' + struct.pack('<II', 2, total) + struct.pack('<I', len(js)) + b'JSON' + js + struct.pack('<I', len(buf)) + b'BIN\0' + bytes(buf)
    open(dst, 'wb').write(out)
    return changed

if __name__ == '__main__':
    print('BAKED', sys.argv[1], bake(sys.argv[1], sys.argv[2]))
