#!/usr/bin/env python3
"""항구별 3D 꾸밈 묶음(로블록스판 자산 그대로) 자동 생성 + 공용 자산 목록(asset_manifest.json).
오너: "최대한 로블록스 버전 그대로 옮겨와 자동이식", "로블원본이던 고도원본이던 모두 공용사용".
- 항구 전용 자산(<항구>_landmark_full / _plaza_center / _stall_* / _street_lamp)이 있으면 그대로,
  없으면 문화권(CultureRegions) 공용 묶음으로 채운다.
- 영구 제거 목록(permanent-blocklist.json)·눈검사 불량은 절대 넣지 않는다.
사용: python3 port_kits.py <저장소 루트>  → data/port_kits.json, asset_manifest.json"""
import hashlib, json, os, re, sys

root = sys.argv[1]
here = os.path.dirname(os.path.abspath(__file__)); proj = os.path.dirname(here)
town = os.path.join(root, 'roblox-games/mare-essentia/assets/town')
have = {f[:-4] for f in os.listdir(town) if f.endswith('.glb')}
block = {a['key'].split('/', 1)[1] for a in json.load(open(os.path.join(root, 'roblox-games/mare-essentia/permanent-blocklist.json')))['assets'] if a['key'].startswith('Town/')}
qrev = json.load(open(os.path.join(root, 'roblox-games/mare-essentia/asset-quality-review.json')))
fixlist = {k.split('/', 1)[1] for ks in qrev.get('fix', {}).values() for k in ks}
ok = lambda k: k in have and k not in block and k not in fixlist

# PortCultures.PROP_GROUP: Japan has its own shared set; China/Korea stay eastasia.
# New shared props are limited to these already owner-approved project originals.
JAPAN_PROPS = (
    'japan_plaza_center', 'japan_street_lamp', 'japan_stall_barrel',
    'japan_stall_ceramic', 'japan_stall_cloth', 'japan_stall_crate',
    'japan_stall_curio', 'japan_stall_fish',
)
reject = set(qrev.get('reject', {}))
def approved_japan_prop(k):
    if not ok(k) or 'Town/' + k in reject:
        return False
    path = os.path.join(town, k + '.glb')
    try:
        with open(path + '.license.json', encoding='utf-8') as f:
            lic = json.load(f)
        if not isinstance(lic, dict):
            return False
        with open(path, 'rb') as f:
            blob = f.read()
        git_blob = hashlib.sha1(b'blob ' + str(len(blob)).encode('ascii') + b'\0' + blob).hexdigest()
        return (lic.get('targetAssetKey') == 'Town/' + k
                and lic.get('registrationStatus') == 'OWNER_APPROVED_REGISTRATION'
                and lic.get('license') == 'PROJECT_ORIGINAL_ART'
                and lic.get('projectOriginal') is True
                and lic.get('commercialUseAllowed') is True
                and lic.get('bytes') == len(blob)
                and lic.get('sourceSha256') == hashlib.sha256(blob).hexdigest()
                and lic.get('sourceGitBlobSha1') == git_blob)
    except (OSError, ValueError):
        return False
japan_props = {k for k in JAPAN_PROPS if approved_japan_prop(k)}
data = json.load(open(os.path.join(proj, 'data/ports.json')))
regions = data.get('Regions') or json.load(open(os.path.join(proj, 'data/port_regions.json')))

# 문화권 → 공용 묶음 접두어(있는 자산만) · 집 후보
CULT = {
    'north_sea': ('britain', ['london_house_1', 'london_house_2', 'london_house_3', 'london_house_merchant', 'amsterdam_house_2', 'amsterdam_house_3']),
    'atlantic_europe': ('south', ['village-house-1', 'village-house-2', 'village-inn', 'london_house_3', 'london_tavern_1']),
    'mediterranean': ('levant', ['istanbul_trade_1', 'istanbul_trade_2', 'istanbul_trade_3', 'village-house-2']),
    'red_sea': ('levant', ['istanbul_trade_1', 'istanbul_trade_2', 'istanbul_trade_3']),
    'west_africa': ('wafrica', ['wafrica_house_1', 'wafrica_house_2', 'wafrica_house_3']),
    'east_africa': ('tropical', ['wafrica_house_1', 'wafrica_house_3', 'istanbul_trade_2']),
    'americas': ('tropical', ['veracruz_house_1', 'veracruz_house_2', 'veracruz_house_villa', 'veracruz_harbor_1', 'veracruz_scholar_1']),
    'east_asia': ('eastasia', []),  # 동아시아 완성 주택 GLB 없음(모듈 조립은 별도 범위)
    'south_asia': ('tropical', ['istanbul_trade_1', 'wafrica_house_2']),
    'southeast_asia': ('tropical', ['wafrica_house_1', 'istanbul_trade_3']),
}
kits, manifest = {}, set()
for pid in sorted(data['Ports']):
    reg = regions.get(pid, 'atlantic_europe')
    pre, houses = CULT.get(reg, CULT['atlantic_europe'])
    is_japan = reg == 'east_asia' and data['Ports'][pid].get('country') == 'japan'
    def pick(*cands):
        for c in cands:
            if ok(c): return c
        return None
    def shared(slot):
        # Keep the existing exact port preference first, then the approved Japanese original,
        # then the existing regional fallback if a source/approval is absent.
        local = pick(pid + '_' + slot)
        if local:
            return local
        jp = 'japan_' + slot
        if is_japan and jp in japan_props:
            return jp
        return pick(pre + '_' + slot)
    stalls = (sorted(k for k in have if k.startswith(pid + '_stall_') and ok(k))[:6]
              or (sorted(k for k in japan_props if k.startswith('japan_stall_'))[:6] if is_japan else [])
              or sorted(k for k in have if k.startswith(pre + '_stall_') and ok(k))[:6])
    kit = {
        'region': reg,
        # This static kit serves the 1517 start. Canton landmark sidecar explicitly
        # describes the late-eighteenth-century Thirteen Hongs, not a 1517 landmark.
        'landmark': None if pid == 'canton' else pick(pid + '_landmark_full'),
        'plaza': shared('plaza_center'),
        'lamp': shared('street_lamp'),
        'stalls': stalls,
        'houses': [h for h in houses if ok(h)][:5],
        'own': any(k.startswith(pid + '_') for k in have),
    }
    kits[pid] = kit
    for v in (kit['landmark'], kit['plaza'], kit['lamp']):
        if v: manifest.add(v)
    manifest.update(kit['stalls']); manifest.update(kit['houses'])
for extra in ['london_bld_lighthouse']:
    if ok(extra): manifest.add(extra)
naval = ['dock-side', 'crate', 'buoy']  # 부두 소품은 assets/naval 원본
json.dump({'note': 'tools/port_kits.py 가 만든다. 로블록스판 assets/town 원본 키만 쓴다.', 'kits': kits}, open(os.path.join(proj, 'data/port_kits.json'), 'w'), ensure_ascii=False, indent=0)
json.dump({'note': '고도판이 쓰는 공용 원본 자산 목록. 빌드 때 tools/sync_shared_assets.py 가 로블록스 원본에서 assets/shared/ 로 복사(저장소에 사본 안 둠).',
           'town': sorted(manifest), 'naval': naval}, open(os.path.join(proj, 'asset_manifest.json'), 'w'), ensure_ascii=False, indent=1)
own = sum(1 for k in kits.values() if k['own'])
print(f'PORT_KITS ports={len(kits)} own={own} shared_assets={len(manifest)}')
