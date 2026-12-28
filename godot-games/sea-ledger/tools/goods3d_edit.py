#!/usr/bin/env python3
"""3D 상품 한 개만 세밀하게 손보기(다시 만들지 않고 그 파일의 텍스처·재질만). 손본 값은 data/goods3d_edits.json 에 남아
다시 생성해도 goods3d_adopt.py 가 같은 손질을 자동으로 다시 입힌다. 되돌리기 = --reset 후 원본 다시 반영.
python3 goods3d_edit.py <상품id> [brightness=1.1] [contrast=1.1] [saturation=1.2] [warmth=0.05] [sharpen=0.5] [roughness=0.4] [metallic=0.2]
python3 goods3d_edit.py <상품id> --reset     (기록만 지움)"""
import io, json, os, struct, sys
import numpy as np
from PIL import Image, ImageFilter

PROJ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REC = os.path.join(PROJ, 'data/goods3d_edits.json')
LIMIT = {'brightness': (0.5, 1.6), 'contrast': (0.6, 1.6), 'saturation': (0, 2), 'warmth': (-0.2, 0.2), 'sharpen': (0, 1), 'roughness': (0.05, 1), 'metallic': (0, 1)}


def apply(path, e):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; g = json.loads(b[20:20 + n]); bn = bytearray(b[28 + n:])
    if not g.get('images'):
        raise ValueError('텍스처가 없는 3D(정점 색)라 손볼 수 없음')
    v = g['bufferViews'][g['images'][0]['bufferView']]; o = v.get('byteOffset', 0)
    im = Image.open(io.BytesIO(bytes(bn[o:o + v['byteLength']]))).convert('RGB')
    if e.get('sharpen'):
        im = im.filter(ImageFilter.UnsharpMask(1.5, int(e['sharpen'] * 100), 2))
    a = np.asarray(im).astype(np.float32) / 255
    a = a * e.get('brightness', 1); a = (a - 0.45) * e.get('contrast', 1) + 0.45
    y = (a @ np.array([0.299, 0.587, 0.114], np.float32))[..., None]; a = y + (a - y) * e.get('saturation', 1)
    a[..., 0] += e.get('warmth', 0); a[..., 2] -= e.get('warmth', 0)
    f = io.BytesIO(); Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(f, 'JPEG', quality=90)
    d = f.getvalue(); d += b'\0' * (-len(bn) % 4)
    while len(bn) % 4:
        bn += b'\0'
    # 새 그림은 끝에 붙이고, 예전 그림 자리는 잘라 낸다(그림이 마지막에 있을 때만)
    if o + v['byteLength'] >= len(bn) - 4:
        bn = bn[:o]
    v['byteOffset'] = len(bn); v['byteLength'] = len(d); bn += d
    while len(bn) % 4:
        bn += b'\0'
    g['images'][0]['mimeType'] = 'image/jpeg'; g['buffers'][0]['byteLength'] = len(bn)
    p = g['materials'][0]['pbrMetallicRoughness']
    if 'roughness' in e:
        p['roughnessFactor'] = e['roughness']
    if 'metallic' in e:
        p['metallicFactor'] = e['metallic']
    j = json.dumps(g, separators=(',', ':')).encode(); j += b' ' * (-len(j) % 4)
    open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(bn)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(bn), b'BIN\0') + bytes(bn))


def main():
    gid = sys.argv[1]; rec = json.load(open(REC)) if os.path.isfile(REC) else {}
    if '--reset' in sys.argv:
        rec.pop(gid, None)
    else:
        e = {}
        for a in sys.argv[2:]:
            k, x = a.split('=')
            if k not in LIMIT:
                sys.exit(f'모르는 항목 {k}: {list(LIMIT)}')
            lo, hi = LIMIT[k]
            if not lo <= float(x) <= hi:
                sys.exit(f'{k} 는 {lo}~{hi} 사이')
            e[k] = float(x)
        # 이미 손본 상품은 원본에서 다시 시작해야 값이 겹쳐 쌓이지 않는다
        if gid in rec:
            sys.exit('이미 손본 상품: --reset 뒤 원본 GLB 를 다시 반영하고 손보기')
        apply(os.path.join(PROJ, 'assets/goods3d_glb', gid + '.glb'), e); rec[gid] = e
    json.dump(dict(sorted(rec.items())), open(REC, 'w'), ensure_ascii=False, indent=1); print('GOODS3D_EDIT', gid, rec.get(gid))


if __name__ == '__main__':
    main()
