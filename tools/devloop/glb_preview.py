#!/usr/bin/env python3
"""GLB 바로 미리보기 (바이브 엔진 v8 · 2026-11-29 오너: "렌더링 … 제작에 도움 … 모두 적용").

Studio 를 기다리지 않고 이 컴퓨터(헤드리스 크로미움 + three.js)에서 바로 그린다.
  sheet <glb> [-o 출력.png]                 앞·옆·뒤·위 네 방향 한 장(바닥 격자 1칸 = 1스터드)
  gif <glb> [--anim 이름|all] [-o 폴더]     동작마다 움직이는 사진(GIF)
  far <glb> [-o 출력.png]                   60스터드 거리 실루엣(검정) + 실제 화면에서의 키(픽셀) → 알아볼 수 있는지
  compare <전.glb> <후.glb> [-o 출력.png]   같은 각도로 찍어 나란히
    --registration-evidence -o <새 보관 후보.glb> [--game 게임폴더]  선박 제작 후보의 공통 등록 증빙 생성
    --candidate <후보.glb> 세 번 추가: 동일 강화 조합 네 강도 중 최고 수치 후보 선택
  improve <승인 원본.glb> -o <검증후보.glb> --materials 0:steel [--game 게임폴더] [--size 256] [--rounds 3]
                                             12각도 수치 비교로 재가공 후보 선택(등록·시각 승인 아님)
  all <glb> [-o 폴더]                       sheet + far + 애니 GIF + 검사표(glb_tool inspect) 를 한 폴더에
three.js 는 처음 한 번 npm 으로 캐시 폴더(~/.cache/mare-glb-render)에 받는다(저장소에 안 넣음).
"""
import json
import hashlib
import re
import shutil
from pathlib import Path
import os
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
CACHE = os.environ.get("MARE_THREE_DIR") or os.path.join(os.path.expanduser("~"), ".cache", "mare-glb-render")
THREE_VER = "0.160.0"


def ensure_three():
    mark = os.path.join(CACHE, "node_modules", "three", "package.json")
    if os.path.exists(mark):
        return True
    os.makedirs(CACHE, exist_ok=True)
    r = subprocess.run(["npm", "install", "--no-save", "--no-audit", "--no-fund", "--prefix", CACHE, f"three@{THREE_VER}"], capture_output=True, text=True)
    if r.returncode != 0:
        print("three.js 설치 실패:", (r.stderr or r.stdout)[-300:])
        return False
    return True


def render(glb, out, *args):
    if not ensure_three():
        return None
    env = dict(os.environ, MARE_THREE_DIR=CACHE)
    # playwright 는 전역 설치(require 로 찾음) → NODE_PATH 로 연결
    gp = subprocess.run(["npm", "root", "-g"], capture_output=True, text=True).stdout.strip()
    env["NODE_PATH"] = os.pathsep.join(filter(None, [env.get("NODE_PATH"), gp, os.path.join(CACHE, "node_modules")]))
    r = subprocess.run(["node", os.path.join(HERE, "glb_render.mjs"), glb, out, *args], capture_output=True, text=True, env=env, timeout=600)
    line = (r.stdout.strip().splitlines() or ["{}"])[-1]
    try:
        res = json.loads(line)
    except json.JSONDecodeError:
        print("렌더 실패:", (r.stderr or r.stdout)[-500:])
        return None
    if res.get("errs"):
        print("⚠️ 페이지 오류:", "; ".join(res["errs"])[:300])
    return res


def label(im, text):
    from PIL import ImageDraw, ImageFont
    d = ImageDraw.Draw(im)
    try:
        f = ImageFont.truetype("/usr/share/fonts/truetype/noto/NotoSansCJK-Regular.ttc", 18)
    except Exception:
        try:
            f = ImageFont.truetype("/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc", 18)
        except Exception:
            f = ImageFont.load_default()
    d.rectangle([0, 0, im.width, 26], fill=(40, 34, 28))
    d.text((8, 3), text, fill=(240, 230, 210), font=f)
    return im


def sheet(glb, out):
    from PIL import Image
    tmp = tempfile.mkdtemp()
    res = render(glb, tmp, "--views", "front,side,back,top")
    if not res:
        return None
    names = {"front": "앞", "side": "옆", "back": "뒤", "top": "위"}
    ims = [label(Image.open(p).convert("RGB"), names.get(os.path.basename(p)[5:-4], "")) for p in res["views"]]
    w, h = ims[0].size
    S = Image.new("RGB", (w * 2, h * 2 + 30), (30, 26, 22))
    for i, im in enumerate(ims[:4]):
        S.paste(im, ((i % 2) * w, 30 + (i // 2) * h))
    sz = res["info"]["size"]
    label(S, f"{os.path.basename(glb)}  크기 {sz[0] / 0.28:.1f}×{sz[1] / 0.28:.1f}×{sz[2] / 0.28:.1f} 스터드(1m=1/0.28)  애니 {len(res['info']['anims'])}개")
    S.save(out)
    return out


def gifs(glb, outdir, anim="all"):
    from PIL import Image
    os.makedirs(outdir, exist_ok=True)
    res = render(glb, tempfile.mkdtemp(), "--views", "three", "--anim", anim, "--frames", "16", "--size", "320")
    made = []
    for a in (res or {}).get("anim", []):
        fr = [Image.open(p).convert("P", palette=Image.ADAPTIVE) for p in a["frames"]]
        if not fr:
            continue
        dur = next((d for n, d in res["info"]["anims"] if n == a["name"]), 1.0)
        p = os.path.join(outdir, "anim_" + "".join(ch if ch.isalnum() or ch in "-_." else "_" for ch in a["name"]) + ".gif")
        fr[0].save(p, save_all=True, append_images=fr[1:], duration=max(40, int(dur * 1000 / len(fr))), loop=0)
        made.append(p)
    return made


def far(glb, out):
    from PIL import Image
    import numpy as np
    res = render(glb, tempfile.mkdtemp(), "--views", "front", "--far", "--size", "720")
    if not res or not res.get("far"):
        return None, None
    im = Image.open(res["far"]).convert("L")
    a = np.asarray(im) < 128
    ys = np.where(a.any(axis=1))[0]
    xs = np.where(a.any(axis=0))[0]
    px = int(ys.max() - ys.min() + 1) if len(ys) else 0
    pw = int(xs.max() - xs.min() + 1) if len(xs) else 0
    # 실루엣 판정: 화면 720 높이에서 키 24px 미만이면 60스터드에서 알아보기 어렵다(지시서: 60스터드 거리에서 구분)
    verdict = "알아보기 쉬움" if px >= 48 else ("작음(겨우 보임)" if px >= 24 else "너무 작음(구분 어려움)")
    big = Image.open(res["far"]).convert("RGB")
    label(big, f"60스터드 실루엣: 키 {px}px · 폭 {pw}px (720 화면) → {verdict}")
    big.save(out)
    return out, {"px": px, "w": pw, "verdict": verdict}


def compare(a, b, out, registration_evidence=False, game="roblox-games/mare-essentia", alternatives=(), repair_rounds=0):
    """12각도 실물 비교. 수치 통과 후보만 등록용 보관, 탈락 사진은 진단용으로 분리한다."""
    from PIL import Image
    import numpy as np
    views = "front,side,back,left,frontLeft,frontRight,backLeft,backRight,top,highFront,highBack,lowFront"
    if not 0 <= repair_rounds <= 3 or (repair_rounds and (not registration_evidence or len(alternatives)!=3)):
        raise ValueError('강화 재가공은 네 강도 비교 후 최대 3회만 허용')
    if registration_evidence:
        # 기존 선박 제작 산출물의 승인 원본·등록표를 확인한다. 제작기의 원래 증빙도 보존한다.
        import glb_tool
        repo = Path(__file__).resolve().parents[2]
        game = Path(game).resolve()
        a, b, out = (Path(p).resolve() for p in (a, b, out))
        candidates = [b, *(Path(p).resolve() for p in alternatives)]
        if len(candidates) not in (1, 4) or len(set(candidates)) != len(candidates) or a in candidates or out in candidates:
            raise ValueError("동일 선박의 독립 후보 1개 또는 4개 필요")
        hold = (game / "assets/inbox-hold").resolve()
        paths = [out, Path(str(out) + ".license.json"), Path(str(out) + ".quality.json"), Path(str(out) + ".review"), Path(str(out) + ".diagnostic")]
        if hold not in out.parents or out.suffix != ".glb" or out in (a, b) or any(p.exists() or p.is_symlink() for p in paths):
            raise ValueError("새 보관 후보 경로 필요")
        parent_data = a.read_bytes()
        source_hash = hashlib.sha256(parent_data).hexdigest()
        source = str(a.relative_to(repo))
        parent_proof = json.loads(Path(str(a) + ".license.json").read_text(encoding="utf-8"))
        # 자체 주민 의상·헤어는 미등록 상태에서도 기존 전후 사진 검수 증빙만 생성한다.
        # 등록 권한은 register_asset.py의 중앙정책 검사에서 별도로 결정한다.
        resident = (game == repo / "roblox-games/mare-essentia"
                    and a.parent == game / "assets/people"
                    and a.stem in ("hair_china_female", "hair_china_male", "hair_korea_female", "hair_colonial_female", "hair_nordic_female", "hair_nordic_male", "outfit_italy_vest_male", "outfit_italy_vest_female"))
        # 기존 승인 무기 모델의 외형 가공 후보만 같은 12각도 비교에 연결한다.
        weapon = (game == repo / "roblox-games/mare-essentia"
                  and a.parent == game / "assets/relics"
                  and re.fullmatch(r"weapon-(?:axe|bow|cutlass|dagger|doubleaxe|hammer|spear|sword|mace|crossbow)", a.stem) is not None)
        key = ("People/" if resident else "Relics/" if weapon else "Naval/") + a.stem
        if weapon:
            _, weapon_parent, verified_parent_proof = glb_tool.approved_original(a, game)
            if (len(candidates) != 1 or repair_rounds
                    or hold / "Relics" not in out.parents or out.stem != a.stem + "-refined"
                    or weapon_parent["assetKey"] != key or verified_parent_proof != parent_proof):
                raise ValueError("무기 원본·비교 대상 경로 불일치")
        registry = json.loads((game / "assets-registered.json").read_text(encoding="utf-8"))["assets"]
        registered_row = registry.get(key)
        if resident:
            outer = parent_proof
            parent_proof = outer.get("dropboxOriginalProof", {})
            if (registered_row is not None or len(candidates) != 1 or repair_rounds
                    or game / "assets/inbox-hold/People" not in out.parents
                    or outer.get("sha256") != source_hash
                    or outer.get("source") != "dropbox:/Vibe2Transfer/inbox/People/" + a.name
                    or outer.get("license") != "PROJECT_ORIGINAL_ART"
                    or parent_proof.get("license") != "PROJECT_ORIGINAL_ART"
                    or parent_proof.get("source") != "owner-directed-original-resident-appearance"
                    or parent_proof.get("ownerDirective") != "2026-11-30"
                    or parent_proof.get("projectOriginal") is not True
                    or not parent_proof.get("author")
                    or parent_proof.get("sourceSha256") != source_hash
                    or parent_proof.get("sourceGitBlobSha1") != hashlib.sha1(("blob %d" % len(parent_data)).encode() + bytes(1) + parent_data).hexdigest()
                    or parent_proof.get("bytes") != len(parent_data)
                    or parent_proof.get("reviewStatus") != "HOLD_PENDING_VISUAL_AND_R15_QA"):
                raise ValueError("주민 원본 출처 또는 후보 경로 불일치")
        elif registered_row is None:
            raise ValueError("승인 선박 원본 등록 정보 없음")
        def verify_candidate(b):
            data = b.read_bytes()
            candidate_hash = hashlib.sha256(data).hexdigest()
            proof = json.loads(Path(str(b) + ".license.json").read_text(encoding="utf-8"))
            if resident:
                if (game / "assets/inbox-hold/People" not in b.parents or b.name != a.name
                        or proof.get("license") != "PROJECT_ORIGINAL_ART"
                        or proof.get("source") != parent_proof["source"]
                        or proof.get("author") != parent_proof["author"]
                        or proof.get("ownerDirective") != "2026-11-30"
                        or proof.get("projectOriginal") is not True or proof.get("derived") is not True
                        or proof.get("parentSourceSha256") != source_hash
                        or proof.get("parentSourceGitBlobSha1") != parent_proof["sourceGitBlobSha1"]
                        or proof.get("sourceSha256") != candidate_hash or source_hash == candidate_hash
                        or proof.get("bytes") != len(data)
                        or (a.stem.startswith("outfit_") and (proof.get("originalSourcePreserved") is not True or proof.get("attachmentNodesPreserved") is not True))
                        or (a.stem.startswith("hair_") and proof.get("originalGeometryAndTextureBytesPreserved") is not True)
                        or proof.get("r15FitQa") != "UNVERIFIED" or proof.get("nativeVisualQa") != "UNVERIFIED"
                        or proof.get("visualQualityApproved") is not False):
                    raise ValueError("주민 후보 출처·미검증 상태 불일치")
                actual = glb_tool.inspect(str(b), kind="People")
                if actual["fail"] or not 0 < actual["tris"] <= 10000 or actual["tris"] != proof["triangles"]:
                    raise ValueError("주민 후보 메시 검사 실패")
                return (b, data, candidate_hash, proof)
            if weapon:
                if (b.parent != hold / "Relics" or b.name != a.name
                        or proof.get("derived") is not True or proof.get("license") != "CC0-1.0"
                        or proof.get("source") != parent_proof["source"] or proof.get("author") != parent_proof["author"]
                        or proof.get("sourceSha256") != source_hash or proof.get("sha256") != candidate_hash
                        or proof.get("visualQualityApproved") is not False or proof.get("registrationApproved") is not False
                        or proof.get("nativeRuntimeVerified") is not False
                        or proof.get("bytes") != len(data) or candidate_hash == source_hash
                        or not isinstance(proof.get("originalFiles"), list) or not proof["originalFiles"]
                        or not any(row.get("path") == source for row in proof["originalFiles"])
                        or any(row.get("sha256") != source_hash or row.get("gitBlobSha") != weapon_parent["gitBlobSha1"] for row in proof["originalFiles"])):
                    raise ValueError("무기 후보 출처·해시·미검증 상태 불일치")
                actual = glb_tool.inspect(str(b), kind="Relics")
                if actual["fail"] or not actual["tris"] or actual["tris"] != proof["triangles"]:
                    raise ValueError("무기 후보 메시 검사 실패")
                # 기존 원본 해시와 후보 해시의 서로 다른 의미를 표준 등록 증빙에 맞춘다.
                proof = {**proof, "parentSourceSha256": source_hash, "sourceSha256": candidate_hash}
                return (b, data, candidate_hash, proof)
            variant, ship = proof["variant"], proof["shipBlueprintId"]
            suffix = {"full": "-v5", "mobile": "-v5-mobile"}[variant]
            if (a.parent != game / "assets/naval" or a.stem != ship + suffix
                    or parent_proof.get("shipBlueprintId") != ship or parent_proof.get("variant") != variant
                    or proof.get("parentAsset") != a.name or proof.get("parentSha256") != source_hash
                    or proof.get("approvedReferenceSha256") != source_hash or proof.get("referenceComparisonVerified") is not True
                    or proof.get("derived") is not True or proof.get("sourceSha256") != candidate_hash
                    or source_hash == candidate_hash or parent_proof.get("sourceSha256") != source_hash
                    or registered_row.get("sourceSha256") != source_hash or registered_row.get("source") != source
                    or registered_row.get("assetType") != "Model" or registered_row.get("usePermissionGranted") is not True
                    or not str(registered_row.get("assetId", "")).isdigit() or int(registered_row["assetId"]) <= 0
                    or any(v.get("license") != "PROJECT_ORIGINAL_ART" for v in (registered_row, proof, parent_proof))
                    or not parent_proof.get("author") or not parent_proof.get("source")):
                raise ValueError("선박 승인 원본·후보 증빙 불일치")
            actual = glb_tool.inspect(str(b))
            if actual["fail"] or not actual["tris"] or actual["tris"] != proof["triangles"]:
                raise ValueError("선박 후보 메시 검사 실패")
            return (b, data, candidate_hash, proof)
        verified = [verify_candidate(b) for b in candidates]
        if len(verified) > 1:
            identities = {(p["shipBlueprintId"], p["variant"], p["cannon"], p["plating"], p["triangles"]) for _, _, _, p in verified}
            if len(identities) != 1 or {p.get("surfaceStrength") for _, _, _, p in verified} != {.45, .65, .85, 1.0}:
                raise ValueError("동일 강화 조합의 네 강도 증빙 필요")
    elif alternatives:
        raise ValueError("다중 후보는 등록 증빙 비교 전용")
    with tempfile.TemporaryDirectory() as da, tempfile.TemporaryDirectory() as db:
        flags = ("--quality",) if registration_evidence else ()
        ra = render(str(a), da, "--views", views, "--size", "384", *flags)
        if not ra or ra.get("errs") or len(ra.get("views", [])) != 12:
            return None
        if registration_evidence:
            expected = ["view_" + v + ".png" for v in views.split(",")]
            if ra.get("error") or [Path(p).name for p in ra["views"]] != expected:
                raise ValueError("12각도 촬영 순서 불일치")
            A = []
            for shot in ra["views"]:
                with Image.open(shot) as im:
                    A.append(im.convert("RGBA"))
            attempts, best = [], None
            seen = {}
            pending = list(verified)
            repair_history = []
            repair_stop = 'NOT_REQUESTED' if not repair_rounds else 'ROUND_LIMIT'
            stalled = False
            while pending or repair_rounds:
                if not pending:
                    if best[0][0]:
                        repair_stop = 'QUALIFIED'; break
                    if stalled:
                        repair_stop = 'NO_IMPROVEMENT'; break
                    if len(repair_history) >= repair_rounds: break
                    _, _, _, base_hash, base_proof, _, base_rows, base_score = best
                    causes = set()
                    for row in base_rows:
                        x,y=row['before'],row['after']
                        if row['silhouetteIoU']<.97:causes.add('SILHOUETTE_CHANGED')
                        if y['dark']>x['dark']+.035:causes.add('DARK_AREA_INCREASED')
                        if y['bright']>x['bright']+.035:causes.add('BRIGHT_AREA_INCREASED')
                        if y['harsh']>x['harsh']+.025:causes.add('HARSH_EDGE_INCREASED')
                        if row['rgbDelta']>.25:causes.add('COLOR_DRIFT')
                        if row['gain'] < -3.:causes.add('VIEW_QUALITY_LOSS')
                    if base_score['meanGain']<.15:causes.add('LOW_MEAN_GAIN')
                    if not causes:raise ValueError('재가공 근거 없음')
                    if not Path(os.environ.get('MARE_REFIT_MATERIAL_CANDIDATES','/nonexistent')).is_dir():
                        raise ValueError('재가공에 동일 검증 재질 원본 필요')
                    round_no=len(repair_history)+1
                    trial=Path(db)/('repair-build-%d'%round_no)
                    cmd=[sys.executable,str(repo/'tools/mare-essentia-ship-v5.py'),'--refit-preview','--cannon',base_proof['cannon'],'--plating',str(base_proof['plating']),'--surface-strength',str(base_proof['surfaceStrength']),'--repair-round',str(round_no)]
                    for cause in sorted(causes):cmd.extend(['--repair-cause',cause])
                    cmd.append(base_proof['shipBlueprintId'])
                    subprocess.run(cmd,env={**os.environ,'MARE_V5_BUILD_DIR':str(trial)},check=True,timeout=180)
                    model=trial/('models_mobile' if base_proof['variant']=='mobile' else 'models')/(base_proof['shipBlueprintId']+'-refit-'+base_proof['cannon']+'-p'+str(base_proof['plating'])+'.glb')
                    item=verify_candidate(model)
                    new_proof=item[3]
                    if any(new_proof[k]!=base_proof[k] for k in ('shipBlueprintId','variant','cannon','plating','surfaceStrength')) or new_proof.get('repairRound')!=round_no or new_proof.get('repairCauses')!=sorted(causes):raise ValueError('재가공 증빙 불일치')
                    repair_history.append({'round':round_no,'baseCandidateSha256':base_hash,'candidateSha256':item[2],'causes':sorted(causes)})
                    verified.append(item)
                    if item[2] in seen:
                        repair_history[-1]['duplicate']=True
                        repair_stop='DUPLICATE_CANDIDATE';break
                    pending.append(item)
                b, data, candidate_hash, proof = pending.pop(0)
                index=len(attempts)
                if hashlib.sha256(b.read_bytes()).hexdigest() != candidate_hash:
                    raise ValueError("촬영 중 후보 변경")
                if candidate_hash in seen:
                    seen[candidate_hash].setdefault("equivalentSurfaceStrengths", []).append(proof.get("surfaceStrength"))
                    continue
                dest = Path(db) / str(index)
                dest.mkdir()
                rb = render(str(b), str(dest), "--views", views, "--size", "384", *flags)
                if not rb or rb.get("error") or rb.get("errs") or [Path(p).name for p in rb.get("views", [])] != expected:
                    return None
                B = []
                for shot in rb["views"]:
                    with Image.open(shot) as im:
                        B.append(im.convert("RGBA"))
                render_size = 384
                try:
                    rows = [{"view": angle, **quality_view(x, y)} for angle, x, y in zip(views.split(","), A, B)]
                except ValueError as exc:
                    # 얇은 무기의 특정 각도에서 표본 부족 시 원본·후보를 모두 재촬영.
                    # 기존 12각도·최소 픽셀·실루엣·품질 기준은 변경하지 않는다.
                    if not weapon or str(exc) not in ("물체 렌더 부족", "물체 내부 픽셀 부족"):
                        raise
                    render_size = 768
                    print("MARE_WEAPON_RENDER_SAMPLE_RETRY:", a.stem, str(exc), flush=True)
                    retry_a, retry_b = Path(da) / "retry", dest / "retry"
                    retry_a.mkdir()
                    retry_b.mkdir()
                    retry_results = [
                        render(str(model), str(folder), "--views", views, "--size", str(render_size), *flags)
                        for model, folder in ((a, retry_a), (b, retry_b))
                    ]
                    if any(not result or result.get("error") or result.get("errs")
                           or [Path(p).name for p in result.get("views", [])] != expected
                           for result in retry_results):
                        raise ValueError("무기 고해상도 재촬영 실패")
                    images = []
                    for result in retry_results:
                        shots = []
                        for shot in result["views"]:
                            with Image.open(shot) as im:
                                if im.size != (render_size, render_size):
                                    raise ValueError("무기 재촬영 크기 불일치")
                                shots.append(im.convert("RGBA"))
                        images.append(shots)
                    A, B = images
                    rows = [{"view": angle, **quality_view(x, y)} for angle, x, y in zip(views.split(","), A, B)]
                score = quality_result(rows)
                attempt = {"candidateSha256": candidate_hash, "views": rows, **score}
                if weapon:
                    attempt["renderSize"] = render_size
                if "surfaceStrength" in proof:
                    attempt["surfaceStrength"] = proof["surfaceStrength"]
                if proof.get('repairRound',0):
                    attempt['repairRound']=proof['repairRound'];attempt['repairCauses']=proof['repairCauses']
                attempts.append(attempt)
                seen[candidate_hash] = attempt
                rank = (score["eligible"], score["meanGain"], score["worstGain"], score["minSilhouetteIoU"])
                improved=best is None or rank > best[0]
                if improved:
                    best = (rank, b, data, candidate_hash, proof, B, rows, score)
                if proof.get('repairRound',0):
                    repair_history[-1]['improved']=improved
                    stalled=not improved
            if hashlib.sha256(a.read_bytes()).hexdigest() != source_hash or any(hashlib.sha256(p.read_bytes()).hexdigest() != h for p, _, h, _ in verified):
                raise ValueError("촬영 중 원본·후보 변경")
            _, b, data, candidate_hash, proof, B, rows, score = best
            out.parent.mkdir(parents=True, exist_ok=True)
            report = {"sourceSha256": source_hash, "attempts": attempts,
                      "selected": candidate_hash if score["eligible"] else None,
                      "decision": "NUMERIC_CANDIDATE_ONLY" if score["eligible"] else "KEEP_ORIGINAL",
                      "visualQa": "UNVERIFIED", "nativeVisualQa": "UNVERIFIED",
                      "repairHistory":repair_history,"repairStop":repair_stop}
            if not score["eligible"]:
                # 실패 이유와 실제 사진을 별도 진단 폴더에 보존한다. GLB·권리 증빙·승인표는 생성 금지.
                reasons = []
                for row in rows:
                    x, y = row["before"], row["after"]
                    causes = []
                    if row["silhouetteIoU"] < 0.97: causes.append("SILHOUETTE_CHANGED")
                    if y["dark"] > x["dark"] + 0.035: causes.append("DARK_AREA_INCREASED")
                    if y["bright"] > x["bright"] + 0.035: causes.append("BRIGHT_AREA_INCREASED")
                    if y["harsh"] > x["harsh"] + 0.025: causes.append("HARSH_EDGE_INCREASED")
                    if row["rgbDelta"] > 0.25: causes.append("COLOR_DRIFT")
                    if row["gain"] < -3.0: causes.append("VIEW_QUALITY_LOSS")
                    if causes: reasons.append({"view": row["view"], "causes": causes})
                report["rejectionReasons"] = {"views": reasons, "meanGainBelowMinimum": score["meanGain"] < 0.15}
                created = []
                try:
                    with tempfile.TemporaryDirectory(dir=out.parent) as staging:
                        staged = Path(staging) / "diagnostic"
                        evidence = write_quality_review(staged, A, B, source_hash, candidate_hash)
                        (staged / "REVIEW.md").unlink()
                        (staged / "DIAGNOSTIC.txt").write_text("KEEP_ORIGINAL: diagnostic only; registration forbidden.\n", encoding="utf-8")
                        evidence.update({"scope": "REJECTED_CANDIDATE_DIAGNOSTIC_ONLY", "folder": paths[4].name})
                        paths[4].mkdir(exist_ok=False)
                        created.append(paths[4])
                        for file in staged.iterdir():
                            shutil.copy2(file, paths[4] / file.name)
                    report["diagnosticEvidence"] = evidence
                    with paths[2].open("x", encoding="utf-8") as f:
                        created.append(paths[2])
                        json.dump(report, f, ensure_ascii=False, indent=2)
                except Exception:
                    for target in reversed(created):
                        if target.is_dir():
                            shutil.rmtree(target)
                        else:
                            target.unlink()
                    raise
                return None
            created = []
            try:
                with out.open("xb") as f:
                    created.append(out)
                    f.write(data)
                with tempfile.TemporaryDirectory(dir=out.parent) as staging:
                    staged = Path(staging) / "review"
                    evidence = write_quality_review(staged, A, B, source_hash, candidate_hash)
                    evidence["folder"] = paths[3].name
                    paths[3].mkdir(exist_ok=False)
                    created.append(paths[3])
                    for file in staged.iterdir():
                        shutil.copy2(file, paths[3] / file.name)
                report["reviewEvidence"] = evidence
                meta = {**proof, "producerSource": proof.get("source"), "author": parent_proof["author"], "source": parent_proof["source"],
                        "refinementVersion": 1, "registrationStatus": "HOLD_VISUAL_FIT_QA", "nativeVisualQa": "UNVERIFIED",
                        "originalFiles": [{"repositoryPath": source, "assetKey": key, "license": parent_proof["license"],
                                           "sha256": source_hash, "gitBlobSha1": hashlib.sha1(("blob %d" % len(parent_data)).encode() + bytes(1) + parent_data).hexdigest()}],
                        "visualComparison": {"sourceSha256": source_hash, "candidateSha256": candidate_hash,
                                             **score, "status": "NUMERIC_CANDIDATE_ONLY", "reviewEvidence": evidence}}
                for target, value in ((paths[1], meta), (paths[2], report)):
                    with target.open("x", encoding="utf-8") as f:
                        created.append(target)
                        json.dump(value, f, ensure_ascii=False, indent=2)
            except Exception:
                for target in reversed(created):
                    if target.is_dir():
                        shutil.rmtree(target)
                    else:
                        target.unlink()
                raise
            return str(out)
        rb = render(str(b), db, "--views", views, "--size", "384", *flags)
        if not rb or rb.get("errs") or len(rb.get("views", [])) != 12:
            return None
        A = [Image.open(p).convert("RGB") for p in ra["views"]]
        B = [Image.open(p).convert("RGB") for p in rb["views"]]
        w, h = A[0].size
        S = Image.new("RGB", (w * 4, h * 6 + 30), (30, 26, 22))
        metrics = []
        for i, angle in enumerate(views.split(",")):
            pa, pb = np.asarray(A[i], dtype=float), np.asarray(B[i], dtype=float)
            metrics.append({"view": angle, "meanPixelChange": round(float(np.abs(pa - pb).mean() / 255), 5)})
            x, y = (i % 2) * w * 2, 30 + (i // 2) * h
            S.paste(label(A[i], "전 " + angle), (x, y))
            S.paste(label(B[i], "후 " + angle), (x + w, y))
        label(S, "고치기 전 · 후 12각도 / 실제 Studio 검증은 별도")
        S.save(out)
        with open(str(out) + ".json", "w", encoding="utf-8") as f:
            json.dump({"sourceSha256": hashlib.sha256(open(a, "rb").read()).hexdigest(),
                       "candidateSha256": hashlib.sha256(open(b, "rb").read()).hexdigest(),
                       "views": metrics, "visualQa": "UNVERIFIED", "nativeVisualQa": "UNVERIFIED"}, f, ensure_ascii=False, indent=2)
        return out



# ───────────────────────── 반복 가공 품질 비교 ─────────────────────────
QUALITY_VIEWS = "front,side,back,left,frontLeft,frontRight,backLeft,backRight,top,highFront,highBack,lowFront"


def quality_view(before, after):
    """투명 렌더에서 공통 물체 내부만 비교한다. 화질 수치는 미학/Studio 합격과 구분."""
    import numpy as np
    a, b = (np.asarray(im.convert("RGBA"), dtype=np.float64) / 255 for im in (before, after))
    if a.shape != b.shape or a.ndim != 3 or a.shape[2] != 4:
        raise ValueError("렌더 크기 불일치")
    ma, mb = a[:, :, 3] >= 0.8, b[:, :, 3] >= 0.8
    both, union = ma & mb, ma | mb
    if union.sum() < 300 or both.sum() < 200:
        raise ValueError("물체 렌더 부족")
    # 프레임에 잘린 모델은 점수 계산 제외.
    if any(m[0].any() or m[-1].any() or m[:, 0].any() or m[:, -1].any() for m in (ma, mb)):
        raise ValueError("렌더 잘림")
    inner = both[1:-1, 1:-1] & both[:-2, 1:-1] & both[2:, 1:-1] & both[1:-1, :-2] & both[1:-1, 2:]
    if inner.sum() < 100:
        raise ValueError("물체 내부 픽셀 부족")
    def measure(im):
        y = im[:, :, :3] @ np.array([0.2126, 0.7152, 0.0722])
        v = y[1:-1, 1:-1][inner]
        dx = np.abs(y[1:-1, 2:] - y[1:-1, 1:-1])[inner]
        dy = np.abs(y[2:, 1:-1] - y[1:-1, 1:-1])[inner]
        grad = (dx + dy) / 2
        dark, bright = float((v < 0.075).mean()), float((v > 0.965).mean())
        contrast = float(np.percentile(v, 95) - np.percentile(v, 5))
        detail = float(((grad >= 0.018) & (grad <= 0.18)).mean())
        harsh = float((grad > 0.18).mean())
        # 지나친 밝기·잡음·명암을 보상하지 않는다. 원래 어두운 소재는 자동 밝히지 않는다.
        score = 35 * min(contrast / 0.35, 1) + 35 * min(detail / 0.2, 1) - 25 * dark - 15 * bright - 30 * harsh
        return {"score": score, "dark": dark, "bright": bright, "contrast": contrast, "detail": detail, "harsh": harsh}
    x, y = measure(a), measure(b)
    iou = float(both.sum() / union.sum())
    rgb_delta = float(np.abs(a[:, :, :3] - b[:, :, :3])[both].mean())
    safe = iou >= 0.97 and y["dark"] <= x["dark"] + 0.035 and y["bright"] <= x["bright"] + 0.035 and y["harsh"] <= x["harsh"] + 0.025 and rgb_delta <= 0.25
    return {"before": x, "after": y, "silhouetteIoU": iou, "rgbDelta": rgb_delta, "safe": safe, "gain": y["score"] - x["score"]}


def quality_result(rows):
    import math
    if len(rows) != 12:
        raise ValueError("12각도 비교 누락")
    # 생성 단계와 등록 단계에서 같은 수치 검증을 사용한다.
    # 비정상 수치 또는 문자열 승인 표시는 후보 점수로 인정하지 않는다.
    for row in rows:
        if not isinstance(row, dict) or type(row.get("safe")) is not bool:
            raise ValueError("시각 비교 안전 증빙 오류")
        for key in ("gain", "silhouetteIoU"):
            value = row.get(key)
            if type(value) not in (int, float) or not math.isfinite(value):
                raise ValueError("시각 비교 수치 오류: " + key)
        if not 0 <= row["silhouetteIoU"] <= 1:
            raise ValueError("실루엣 일치율 범위 오류")
    gains = [r["gain"] for r in rows]
    mean = sum(gains) / len(gains)
    worst_iou = min(r["silhouetteIoU"] for r in rows)
    if not math.isfinite(mean):
        raise ValueError("시각 비교 평균 수치 오류")
    return {"eligible": all(r["safe"] is True for r in rows) and worst_iou >= 0.97 and min(gains) >= -3.0 and mean >= 0.15,
            "meanGain": mean, "worstGain": min(gains), "minSilhouetteIoU": worst_iou}



def write_quality_review(folder, baseline, candidate, source_hash, candidate_hash):
    """선택 후보의 실제 전후 사진을 기존 사진 검토 양식에 연결한다."""
    from PIL import Image
    from studio_report import review_sheet
    folder = Path(folder)
    angles = QUALITY_VIEWS.split(",")
    if len(baseline) != len(angles) or len(candidate) != len(angles):
        raise ValueError("검토 사진 12각도 부족")
    folder.mkdir(exist_ok=False)
    files, evidence = [], []
    rows = ["# 원본 가공 후보 사진 검토", "",
            "로컬 모델 렌더이며 Roblox Studio 검증이 아니다. 실제 각도별 비교를 보고 답한다.",
            "", "| 사진 | 볼 것 | 예/아니오 |", "|---|---|---|"]
    for angle, a, b in zip(angles, baseline, candidate):
        if a.size != b.size:
            raise ValueError("검토 사진 크기 불일치")
        w, h = a.size
        pair = Image.new("RGB", (w * 2, h + 26), (80, 80, 80))
        for i, im in enumerate((a, b)):
            rgba = im.convert("RGBA")
            pair.paste(rgba, (i * w, 26), rgba)
        label(pair, "Original / Candidate : " + angle)
        p = folder / ("compare_" + angle + ".png")
        pair.save(p, optimize=True)
        files.append(str(p))
        evidence.append({"view": angle, "file": p.name, "sha256": hashlib.sha256(p.read_bytes()).hexdigest()})
        rows.append(f"| {p.stem} | 원본 대비 형상·색상·소재·세부 무늬가 자연스럽고 깨짐이나 장식 손실이 없다 |  |")
    sheet = folder / "review_sheet.png"
    review_sheet(files, str(sheet), cols=3, w=480, h=240)
    if not sheet.is_file():
        raise ValueError("검토판 생성 실패")
    (folder / "REVIEW.md").write_text("\n".join(rows) + "\n", encoding="utf-8")
    return {"scope": "LOCAL_SOURCE_RENDER_ONLY", "sourceSha256": source_hash, "candidateSha256": candidate_hash,
            "views": evidence, "sheetSha256": hashlib.sha256(sheet.read_bytes()).hexdigest(),
            "visualQa": "UNVERIFIED", "nativeVisualQa": "UNVERIFIED"}


def improve(src, out, game, materials, size=256, rounds=3):
    """같은 승인 원본에서 강도만 바꾼 후보를 제한 반복하고 수치 우수본만 보관한다."""
    from PIL import Image
    import glb_tool
    src, out = Path(src).resolve(), Path(out).resolve()
    hold = (Path(game).resolve() / "assets/inbox-hold").resolve()
    report_path = Path(str(out) + ".quality.json")
    proof_path = Path(str(out) + ".license.json")
    review_path = Path(str(out) + ".review")
    if not 1 <= rounds <= 5 or hold not in out.parents or src == out or out.suffix != ".glb" or any(p.exists() for p in (out, report_path, proof_path, review_path)):
        raise ValueError("새 보관 후보 경로 및 반복 범위 확인")
    raw, original, _ = glb_tool.approved_original(src, game)
    digest = original["sha256"]
    out.parent.mkdir(parents=True, exist_ok=True)
    attempts, best = [], None
    evaluated = set()
    # 원본 1회 렌더, 후보 최대 5회. 임시 가공본은 기존 보관 경로에서만 만들고 정리.
    with tempfile.TemporaryDirectory(prefix="refine-", dir=out.parent) as tmp:
        tmp = Path(tmp)
        def images(path, dest):
            r = render(str(path), str(dest), "--views", QUALITY_VIEWS, "--size", "384", "--quality")
            if not r or r.get("error") or r.get("errs") or len(r.get("views", [])) != 12:
                raise ValueError("12각도 실제 렌더 실패")
            expected = ["view_" + v + ".png" for v in QUALITY_VIEWS.split(",")]
            if [Path(p).name for p in r["views"]] != expected:
                raise ValueError("촬영 순서 불일치")
            result = []
            for p in r["views"]:
                with Image.open(p) as im:
                    result.append(im.convert("RGBA"))
            return result
        baseline = images(src, tmp / "original")
        # 첫 후보가 지나치면 약하게, 부족하면 강하게. 동일 강도 반복 방지.
        remaining = [0.7, 1.0, 0.5, 1.3, 0.85]
        for step in range(rounds):
            strength = remaining.pop(0)
            candidate = tmp / ("candidate%d.glb" % step)
            row = {"round": step + 1, "requestedStrength": strength}
            try:
                meta = glb_tool.refine(src, candidate, game, materials, size, passes=1, surface_strength=strength)
                if meta["originalFiles"][0]["sha256"] != digest or hashlib.sha256(candidate.read_bytes()).hexdigest() != meta["sourceSha256"]:
                    raise ValueError("원본 또는 후보 해시 불일치")
                # 동일 결과물은 다시 렌더하지 않고 다음 가공 강도로 이동한다.
                # 등록기가 선택 해시의 검수 기록을 정확히 하나만 요구하므로 별도 필드로 남긴다.
                if meta["sourceSha256"] in evaluated:
                    row.update({"eligible": False, "duplicateCandidateSha256": meta["sourceSha256"],
                                "decision": "REUSE_IDENTICAL_CANDIDATE_EVIDENCE"})
                    attempts.append(row)
                    continue
                shots = images(candidate, tmp / ("render%d" % step))
                rows = [{"view": v, **quality_view(a, b)} for v, a, b in zip(QUALITY_VIEWS.split(","), baseline, shots)]
                result = quality_result(rows)
                row.update({"candidateSha256": meta["sourceSha256"], "views": rows, **result})
                evaluated.add(meta["sourceSha256"])
                if result["eligible"] and (best is None or result["meanGain"] > best[0]["meanGain"]):
                    best = (row, candidate, meta, shots)
                if not result["eligible"] and any(not r["safe"] or r["gain"] < -3 for r in rows):
                    remaining.sort(key=lambda x: (x >= strength, abs(x - strength)))
                else:
                    remaining.sort(key=lambda x: (x <= strength, abs(x - strength)))
            except (ValueError, OSError, KeyError, TypeError, IndexError, subprocess.SubprocessError) as exc:
                row.update({"eligible": False, "error": str(exc)[:240]})
            attempts.append(row)
        if hashlib.sha256(src.read_bytes()).hexdigest() != digest:
            raise ValueError("가공 중 원본 변경")
        report = {"sourceSha256": digest, "attempts": attempts, "selected": best[0]["candidateSha256"] if best else None,
                  "decision": "NUMERIC_CANDIDATE_ONLY" if best else "KEEP_ORIGINAL", "visualQa": "UNVERIFIED", "nativeVisualQa": "UNVERIFIED"}
        if best:
            row, candidate, meta, shots = best
            data = candidate.read_bytes()
            if hashlib.sha256(data).hexdigest() != row['candidateSha256']:
                raise ValueError('선택 후보 해시 변경')
            staged_review = tmp / 'selected-review'
            evidence = write_quality_review(staged_review, baseline, shots, digest, row['candidateSha256'])
            evidence['folder'] = review_path.name
            report['reviewEvidence'] = evidence
            meta["visualComparison"] = {"sourceSha256": digest, "candidateSha256": row["candidateSha256"],
                                        "meanGain": row["meanGain"], "worstGain": row["worstGain"], "minSilhouetteIoU": row["minSilhouetteIoU"],
                                        "status": "NUMERIC_CANDIDATE_ONLY", "reviewEvidence": evidence}
            # 후보만 쓰고 실패 시 새로 만든 파일만 지운다. 기존 자산은 절대 덮어쓰지 않는다.
            created = []
            try:
                with out.open("xb") as f:
                    created.append(out)
                    f.write(data)
                with proof_path.open("x", encoding="utf-8") as f:
                    created.append(proof_path)
                    json.dump(meta, f, ensure_ascii=False, indent=2)
                with report_path.open("x", encoding="utf-8") as f:
                    created.append(report_path)
                    json.dump(report, f, ensure_ascii=False, indent=2)
                review_path.mkdir(exist_ok=False)
                created.append(review_path)
                for file in staged_review.iterdir():
                    shutil.copy2(file, review_path / file.name)
            except Exception:
                for p in reversed(created):
                    if p.is_dir():
                        shutil.rmtree(p)
                    else:
                        p.unlink()
                raise
        else:
            with report_path.open("x", encoding="utf-8") as f:
                json.dump(report, f, ensure_ascii=False, indent=2)
    return report


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 2
    cmd, glb = argv[0], argv[1]
    o = argv[argv.index("-o") + 1] if "-o" in argv else None
    base = os.path.splitext(os.path.basename(glb))[0]
    if cmd == "sheet":
        print(sheet(glb, o or base + "_sheet.png"))
    elif cmd == "gif":
        print("\n".join(gifs(glb, o or base + "_anim", argv[argv.index("--anim") + 1] if "--anim" in argv else "all")))
    elif cmd == "far":
        p, info = far(glb, o or base + "_far60.png")
        print(p, info)
    elif cmd == "compare":
        registration_evidence = "--registration-evidence" in argv
        try:
            if registration_evidence and not o:
                raise ValueError("검증 보관 후보 출력 경로 필요")
            game = argv[argv.index("--game") + 1] if "--game" in argv else "roblox-games/mare-essentia"
            alternatives = [argv[i + 1] for i, v in enumerate(argv) if v == "--candidate"]
            repair_rounds=int(argv[argv.index("--repair-rounds")+1]) if "--repair-rounds" in argv else 0
            result = compare(glb, argv[2], o or "compare.png", registration_evidence, game, alternatives,repair_rounds)
        except (OSError, ValueError, KeyError, TypeError, IndexError, subprocess.SubprocessError) as exc:
            print("비교 후보 보류:", exc, file=sys.stderr)
            return 1
        print(result or "12각도 렌더 실패 또는 수치 보류")
        if not result:
            return 1
    elif cmd == "improve":
        opt = lambda k, d=None: argv[argv.index(k) + 1] if k in argv else d
        try:
            materials = {int(k): v for k, v in (x.split(":", 1) for x in opt("--materials", "").split(","))}
            if not o:
                raise ValueError("검증 후보 출력 경로 필요")
            report = improve(glb, o, opt("--game", "roblox-games/mare-essentia"), materials, int(opt("--size", 256)), int(opt("--rounds", 3)))
            print(json.dumps({"decision": report["decision"], "selected": report["selected"], "attempts": len(report["attempts"]), "nativeVisualQa": "UNVERIFIED"}, ensure_ascii=False))
            return 0 if report["selected"] else 1
        except (ValueError, OSError, KeyError, TypeError, IndexError, subprocess.SubprocessError) as exc:
            print("반복 가공 보류:", exc, file=sys.stderr)
            return 1
    elif cmd == "all":
        d = o or base + "_preview"
        os.makedirs(d, exist_ok=True)
        print(sheet(glb, os.path.join(d, "sheet.png")))
        p, info = far(glb, os.path.join(d, "far60.png"))
        print(p, info)
        for g in gifs(glb, d):
            print(g)
        r = subprocess.run([sys.executable, os.path.join(HERE, "glb_tool.py"), "inspect", glb], capture_output=True, text=True)
        open(os.path.join(d, "검사표.md"), "w", encoding="utf-8").write(r.stdout + (f"\n- 60스터드 실루엣: {info}\n" if info else ""))
        print(os.path.join(d, "검사표.md"))
    else:
        print(__doc__)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
