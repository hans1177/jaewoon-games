#!/usr/bin/env python3
"""교역품 3D 제작부 결과 반영(한 줄로): 바이브 채점에서 [채택]인 것만 게임에 넣고, 상품별 이긴 설정을 기억한다.
python3 tools/goods3d_adopt.py <풀어 놓은 goods3d_glb.zip 폴더>
- assets/goods3d_glb/<id>.glb·.json, assets/goods3d_ai/<id>.png(정면 썸네일, 여백 잘라 192px)
- data/goods3d_params.json: 상품별 이긴 생성 설정(다음 생성의 첫 시도). 학습 정답이 아니라 생성기 설정 기억일 뿐,
  회사 학습 파이프라인(company-learning) 승격은 사람이 검증한 뒤 기존 절차로."""
import json, os, shutil, sys
from PIL import Image

src = sys.argv[1]
proj = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
score = json.load(open(os.path.join(src, 'goods3d_score.json')))
pp = os.path.join(proj, 'data/goods3d_params.json')
params = json.load(open(pp)) if os.path.isfile(pp) else {}
os.makedirs(os.path.join(proj, 'assets/goods3d_glb'), exist_ok=True)
os.makedirs(os.path.join(proj, 'assets/goods3d_ai'), exist_ok=True)
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
ep = os.path.join(proj, 'data/goods3d_edits.json'); edits = json.load(open(ep)) if os.path.isfile(ep) else {}
if edits:
    from goods3d_edit import apply as apply_edit
adopted, kept = [], []
for gid, v in sorted(score.items()):
    meta_p = os.path.join(src, gid + '.json')
    if not os.path.isfile(meta_p):
        continue
    meta = json.load(open(meta_p))
    if v['verdict'] != '채택':
        kept.append(gid); continue
    shutil.copy(os.path.join(src, gid + '.glb'), os.path.join(proj, 'assets/goods3d_glb', gid + '.glb'))
    shutil.copy(meta_p, os.path.join(proj, 'assets/goods3d_glb', gid + '.json'))
    if gid in edits:   # 사람이 손본 값(밝기·선명·광택)은 다시 만들어도 이어서 입힌다
        try:
            apply_edit(os.path.join(proj, 'assets/goods3d_glb', gid + '.glb'), edits[gid]); print('EDIT_REAPPLIED', gid)
        except Exception as e:
            print('EDIT_FAILED', gid, e)
    th = os.path.join(src, 'thumbs', gid + '.png')
    if os.path.isfile(th):
        im = Image.open(th).convert('RGBA'); bb = im.getchannel('A').point(lambda a: 255 if a > 8 else 0).getbbox()
        if bb:
            x0, y0, x1, y1 = bb; side = int(max(x1 - x0, y1 - y0) * 1.08); cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
            c = Image.new('RGBA', (side, side)); c.paste(im.crop((cx - side // 2, cy - side // 2, cx - side // 2 + side, cy - side // 2 + side)), (0, 0))
            c.resize((192, 192), Image.LANCZOS).save(os.path.join(proj, 'assets/goods3d_ai', gid + '.png'))
    # 생성기 재사용 설정은 실제 채택 완료 후보에만 기록한다. 기존 유지·HOLD는 이전 설정을 보존한다.
    if meta.get('chosen'):
        params[gid] = meta['chosen']
    adopted.append(gid)
json.dump(dict(sorted(params.items())), open(pp, 'w'), ensure_ascii=False, indent=1)
print(f'GOODS3D_ADOPT adopted={len(adopted)} kept={len(kept)} params={len(params)}')
print('KEPT', ' '.join(kept))
