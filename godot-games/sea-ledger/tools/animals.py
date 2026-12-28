#!/usr/bin/env python3
"""사냥터 동물·무기 모델을 게임용으로 가볍게: 원본(roblox-games/mare-essentia/assets, PROJECT_ORIGINAL_ART·CC0)의 뼈대·움직임은 그대로 두고 그림만 512 로 줄인다.
사용: python3 tools/animals.py <저장소 루트>  →  assets/animals/<이름>.glb"""
import hashlib, io, json, os, struct, sys
from PIL import Image
A = os.path.join(sys.argv[1], 'roblox-games/mare-essentia/assets'); here = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = os.path.join(here, 'assets/animals'); os.makedirs(out, exist_ok=True)
sp = json.load(open(os.path.join(here, 'data/life.json')))['species']; tot = 0; lost = []
FISH = ['zoo_herring', 'zoo_cod', 'zoo_mackerel', 'zoo_salmon', 'zoo_tuna', 'zoo_mahi']   # 조업 때 갑판에 쏟아지는 물고기
def lite(src, dst):
    b = open(src, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); body = b[20 + n + 8:]
    views = [bytearray(body[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']]) for v in j['bufferViews']]
    for im in j.get('images', []):
        if 'bufferView' not in im: continue
        p = Image.open(io.BytesIO(bytes(views[im['bufferView']]))); a = p.mode in ('RGBA', 'LA') and p.convert('RGBA').getchannel('A').getextrema()[0] < 250
        p = p.convert('RGBA' if a else 'RGB'); m = max(p.size)
        if m > 512: p = p.resize((p.width * 512 // m, p.height * 512 // m), Image.LANCZOS)
        o = io.BytesIO(); p.save(o, 'PNG' if a else 'JPEG', **({} if a else {'quality': 86})); views[im['bufferView']] = bytearray(o.getvalue()); im['mimeType'] = 'image/png' if a else 'image/jpeg'
    data = bytearray()
    for v, d in zip(j['bufferViews'], views):
        data += b'\0' * (-len(data) % 4); v['byteOffset'] = len(data); v['byteLength'] = len(d); data += d
    data += b'\0' * (-len(data) % 4); j['buffers'] = [{'byteLength': len(data)}]
    js = json.dumps(j, separators=(',', ':'), ensure_ascii=False).encode(); js += b' ' * (-len(js) % 4)
    g = b'glTF' + struct.pack('<II', 2, 28 + len(js) + len(data)) + struct.pack('<I', len(js)) + b'JSON' + js + struct.pack('<I', len(data)) + b'BIN\0' + bytes(data)
    open(dst, 'wb').write(g); return len(g)
READY = json.load(open(os.path.join(here, 'data/animal_ready.json')))   # existing owner approval only
NATIVE_BIRDS = {'pheasant','quail','duck','wildduck','goose','guineafowl','peafowl','turkey','pigeon','seaeagle','flamingo','cflamingo','pelican','macaw','toucan'}
receipt_file = os.path.join(here,'data/bird_native_receipts.json')
try:
    receipts = json.load(open(receipt_file))
except (OSError,ValueError):
    receipts = {}
def native_bird_files(sid):
    """Manual packaging inspection only: native Godot files stay byte-identical, never copy Roblox bird originals."""
    row = receipts.get(sid,{}) if isinstance(receipts,dict) else {}
    if not isinstance(row,dict): return False
    for q in ('pc','mobile'):
        item = row.get(q,{})
        sha = str(item.get('sha256','')).lower() if isinstance(item,dict) else ''
        if len(sha) != 64 or any(c not in '0123456789abcdef' for c in sha): return False
        path = os.path.join(here,'assets','birds_native',sid,f'{q}_{sha}.glb')
        if not os.path.isfile(path) or os.path.getsize(path)<1000: return False
        if hashlib.sha256(open(path,'rb').read()).hexdigest()!=sha: return False
    return True
native_count = 0
for sid in READY:
    if sid in NATIVE_BIRDS:
        if native_bird_files(sid): native_count += 1
        else: lost.append(sid)
# Keep the unrelated current fish and non-bird behavior; never execute this original-copy route for native birds.
for sid, k in [(i, s['key'].split('/')[1]) for i, s in sp.items() if i in READY and i not in NATIVE_BIRDS] + [(f, f) for f in FISH]:
    c = [p for p in (f'{A}/animals/{k}_r2.glb', f'{A}/animals/{k}.glb', f'{A}/inbox-hold/Animals/{k}.glb') if os.path.exists(p) and os.path.getsize(p) > 1000]
    if not c: lost.append(sid); continue
    tot += lite(c[0], f'{out}/{sid}.glb')
print('ANIMALS', len(READY) + len(FISH) - len(lost), '%.1fMB' % (tot / 1e6), 'NATIVE_BIRDS_UNCHANGED', native_count, '없음', lost)
# 전투 무기(CC0). 기존 괴물 모델 15종은 품질 미달로 전부 뺐다(오너 2026-12-26 13:03) → docs/ART_REQUESTS.md
m = 0
os.makedirs(os.path.join(here, 'assets/weapons'), exist_ok=True)
for k in ['weapon-sword', 'weapon-cutlass', 'weapon-dagger', 'weapon-axe', 'weapon-spear', 'weapon-mace', 'weapon-bow', 'weapon-crossbow', 'weapon-flintlock-pistol', 'weapon-bomb', 'shield-round']:
    m += lite(f'{A}/relics/{k}.glb', os.path.join(here, f'assets/weapons/{k}.glb'))
print('WEAPONS', '%.1fMB' % (m / 1e6))
