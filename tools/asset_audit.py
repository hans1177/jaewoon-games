#!/usr/bin/env python3
"""자산 자동 점검 (오너 2026-12-25 "기존자산 점검먼저...사용불가능자산은 영원히 제거해", "자동으로 체크 안돼?").

로블록스판·스팀판 공용. 장부(asset-ledger.json) 한 줄마다 아래를 자동으로 본다.
  1. 장부 폐기(RETIRE)·안 쓰는 자산
  2. 노출 위험: 중앙정책 차단 목록(assetIds·sha256·sourcePaths) + 계정 이전 제외(SKIP) 원화
  3. 원본 파일 없음 / 해시 불일치
  4. GLB 구조 깨짐(glTF 헤더·JSON 청크·버퍼 길이) / 그림 열기 실패
  5. 허용 안 된 라이선스
  6. 눈검사 불량(asset-quality-review.json 의 reject)
1·2·4·6은 사용 불가 → --apply 이면 파일을 지우고 permanent-blocklist.json 에 sha256 을 영구 등록한다.
등록된 sha256 은 어느 경로로 다시 들어와도 --check 에서 실패한다(스팀판 godot-games 도 같이 검사).
3·5는 경고로만 보고한다(장부 정리 대상).
"""
import argparse, hashlib, io, json, os, re, struct, subprocess, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..'))
GAME = 'roblox-games/mare-essentia'
LEDGER = f'{GAME}/asset-ledger.json'
BLOCK = f'{GAME}/permanent-blocklist.json'
QUALITY = f'{GAME}/asset-quality-review.json'  # 눈검사 결과: reject 는 사용 불가
ALLOWED_LICENSES = {'PROJECT_ORIGINAL_ART', 'CC0-1.0', 'ROBLOX_PLATFORM_TEMPLATE', 'CC-BY-3.0', 'CC-BY-4.0', 'PUBLIC-DOMAIN'}
IMG = ('.png', '.jpg', '.jpeg', '.webp')


def read(path):
    p = os.path.join(ROOT, path)
    return open(p, 'rb').read() if os.path.isfile(p) else None


def skip_keys():
    src = (read('tools/mare_account_migrate.mjs') or b'').decode('utf8', 'ignore')
    m = re.search(r'const SKIP = new Set\(\[(.*?)\]\)', src, re.S)
    return set(re.findall(r"'([^']+)'", m.group(1))) if m else set()


def policy_block():
    pol = json.loads(read('company-learning/platform-release-roadmap.json'))
    b = pol.get('livingMotionVisualQualityContract', {}).get('assetAdaptation', {}).get('contentSafety', {}).get('blockedAssets', [])
    ids = {str(i) for x in b for i in x.get('assetIds', [])}
    shas = {s for x in b for s in x.get('sha256', [])}
    paths = {s for x in b for s in x.get('sourcePaths', [])}
    return ids, shas, paths


def glb_ok(data):
    if len(data) < 20 or data[:4] != b'glTF':
        return 'GLB 헤더 없음'
    ver, total = struct.unpack_from('<II', data, 4)
    if ver != 2:
        return f'glTF 버전 {ver}'
    if total != len(data):
        return f'길이 불일치 {total}!={len(data)}'
    clen, ctype = struct.unpack_from('<II', data, 12)
    if ctype != 0x4E4F534A:
        return 'JSON 청크 없음'
    try:
        js = json.loads(data[20:20 + clen])
    except Exception:
        return 'JSON 깨짐'
    if not js.get('meshes'):
        return '메시 없음'
    off = 20 + clen
    binlen = 0
    if off + 8 <= len(data):
        binlen, btype = struct.unpack_from('<II', data, off)
    for buf in js.get('buffers', []):
        if 'uri' not in buf and buf.get('byteLength', 0) > binlen:
            return '버퍼 잘림'
    return None


def img_ok(data):
    try:
        from PIL import Image
        im = Image.open(io.BytesIO(data))
        im.load()
        if im.width < 8 or im.height < 8:
            return '그림 너무 작음'
    except Exception as e:
        return f'그림 열기 실패 {type(e).__name__}'
    return None


def audit():
    ledger = json.loads(read(LEDGER))
    rows = ledger['assets']
    skip = skip_keys()
    bids, bshas, bpaths = policy_block()
    q = json.loads(read(QUALITY) or b'{}')
    qrej = q.get('reject', {})
    dead, warn = [], []
    for r in rows:
        src, key = r.get('source') or '', r.get('key')
        why = []
        if r.get('action') == 'RETIRE':
            why.append('장부 폐기')
        if key in qrej:
            why.append('품질 불량: ' + qrej[key])
        if key in skip:
            why.append('노출 위험(계정 이전 제외 원화)')
        if str(r.get('oldAssetId')) in bids or r.get('sha256') in bshas or src in bpaths:
            why.append('노출 위험(중앙정책 차단)')
        data = read(src) if src else None
        if data is None:
            if not why:
                warn.append((key, src, '원본 파일 없음'))
        else:
            if r.get('sha256') and hashlib.sha256(data).hexdigest() != r['sha256']:
                warn.append((key, src, '해시 불일치'))
            low = src.lower()
            bad = glb_ok(data) if low.endswith('.glb') else img_ok(data) if low.endswith(IMG) else None
            if bad:
                why.append('파일 깨짐: ' + bad)
        if r.get('license') not in ALLOWED_LICENSES:
            warn.append((key, src, f"라이선스 {r.get('license')}"))
        if why:
            dead.append({'key': key, 'source': src, 'sha256': r.get('sha256') or (hashlib.sha256(data).hexdigest() if data else None),
                         'oldAssetId': r.get('oldAssetId'), 'reasons': why, 'hasFile': data is not None})
    return ledger, dead, warn


def blocklist():
    b = read(BLOCK)
    return json.loads(b) if b else {'schema': 1, 'note': '영구 제거 자산. 같은 sha256 은 어느 경로로도 다시 들어오면 안 된다(tools/asset_audit.py --check).', 'assets': []}


def scan_reintroduced(bl):
    shas = {a['sha256'] for a in bl['assets'] if a.get('sha256')}
    hits = []
    for base in (f'{GAME}/assets', 'godot-games'):
        for d, _, fs in os.walk(os.path.join(ROOT, base)):
            for f in fs:
                if f.lower().endswith(('.glb',) + IMG):
                    p = os.path.join(d, f)
                    if hashlib.sha256(open(p, 'rb').read()).hexdigest() in shas:
                        hits.append(os.path.relpath(p, ROOT))
    return hits


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--apply', action='store_true', help='사용 불가 자산을 지우고 영구 차단 목록에 올린다')
    ap.add_argument('--check', action='store_true', help='사용 불가 자산이 남아 있거나 다시 들어오면 실패')
    ap.add_argument('--report', default='')
    a = ap.parse_args()
    ledger, dead, warn = audit()
    bl = blocklist()
    if a.apply and dead:
        known = {x['key'] for x in bl['assets']}
        for x in dead:
            if x['hasFile']:
                os.remove(os.path.join(ROOT, x['source']))
            if x['key'] not in known:
                bl['assets'].append({k: x[k] for k in ('key', 'source', 'sha256', 'oldAssetId', 'reasons')})
        gone = {x['key'] for x in dead}
        ledger['assets'] = [r for r in ledger['assets'] if r['key'] not in gone]
        ledger['summary']['total'] = len(ledger['assets'])
        ledger['summary']['permanentlyRemoved'] = len(bl['assets'])
        acts = {}
        for r in ledger['assets']:
            acts[r['action']] = acts.get(r['action'], 0) + 1
        ledger['summary']['actions'] = acts
        open(os.path.join(ROOT, LEDGER), 'w').write(json.dumps(ledger, ensure_ascii=False, indent=1) + '\n')
        open(os.path.join(ROOT, BLOCK), 'w').write(json.dumps(bl, ensure_ascii=False, indent=1) + '\n')
        dead = []
    back = scan_reintroduced(bl)
    out = {'checked': len(ledger['assets']), 'unusable': len(dead), 'warnings': len(warn), 'permanentlyRemoved': len(bl['assets']),
           'reintroduced': back, 'unusableList': dead, 'warningList': [{'key': k, 'source': s, 'why': w} for k, s, w in warn]}
    if a.report:
        open(a.report, 'w').write(json.dumps(out, ensure_ascii=False, indent=1))
    print('ASSET_AUDIT', json.dumps({k: out[k] for k in ('checked', 'unusable', 'warnings', 'permanentlyRemoved')}, ensure_ascii=False))
    for x in dead[:40]:
        print('  사용불가', x['key'], '|', ', '.join(x['reasons']))
    for k, s, w in warn[:20]:
        print('  경고', k, '|', w)
    for p in back[:40]:
        print('  재유입', p)
    if a.check and (dead or back):
        sys.exit(1)


if __name__ == '__main__':
    main()
