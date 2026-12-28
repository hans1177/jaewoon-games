#!/usr/bin/env python3
"""캐릭터 디자인부 실행기: 무료 공개 모델(Z-Image Turbo)을 sd-cli(stable-diffusion.cpp)로 CPU 에서 돌려 컨셉 시트를 뽑는다.
상용 그림 도구처럼 '초안 여러 장 → 자동 채점으로 선택 → 고른 초안을 크게 다시 그림' 순서(2026-12-26).
  ① 384x256 초안 최대 3장(점수 0.9 이상이면 바로 멈춤) ② char_sheet_score.py 로 선택 ③ 고른 초안을 밑그림으로 768x512 본판
  ④ 본판이 초안보다 나쁘면(사람 수가 달라지는 등) 같은 문장으로 처음부터 한 번 더, 둘 중 나은 것
차례: 4시간 칸마다 다음 사람(빌드 번호로 고르면 같은 사람만 다시 나오는 일이 있었음). 결과: <out>/<id>.png + meta.json.
사용: python3 char_design.py <char_design.json> <sd-cli> <모델 폴더> <출력 폴더>"""
import json, os, subprocess, sys, tempfile, time, zlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
try:
    from char_sheet_score import score
except ImportError as e:   # numpy·Pillow 가 없으면 예전처럼 한 장만
    print('CHAR_SCORE_OFF', e); score = None

cfg, cli, mdir, out = sys.argv[1:5]
d = json.load(open(cfg)); os.makedirs(out, exist_ok=True); tmp = tempfile.mkdtemp()
slot = int(os.environ.get('CHAR_SLOT') or time.time() // 14400)
subs = d['subjects']; ITEM = d.get('kind') == 'item'
shard, shards = int(os.environ.get('CHAR_SHARD', '0')), int(os.environ.get('CHAR_SHARDS', '1'))   # 여러 대로 나눠 돌릴 때 서로 다른 것을 맡는다
pick = [subs[((slot * d['per_run'] + i) * shards + shard) % len(subs)] for i in range(d['per_run'])]
pick = list({x['id']: x for x in pick}.values())
budget = float(os.environ.get('CHAR_BUDGET_SEC', '3000')); t0 = time.time()
left = lambda: budget - (time.time() - t0)


def draw(prompt, seed, w, h, png, init=None, threads=None):
    cmd = [cli, '--diffusion-model', os.path.join(mdir, 'dit.gguf'), '--llm', os.path.join(mdir, 'llm.gguf'), '--vae', os.path.join(mdir, 'vae.safetensors'),
           '-p', prompt, '-n', d['negative'], '--cfg-scale', '1.0', '--steps', '8', '-W', str(w), '-H', str(h), '-s', str(seed),
           '-t', str(threads if threads is not None else (os.cpu_count() or 4)), '-o', png] + (['--init-img', init, '--strength', '0.6'] if init else [])
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=max(60, left()))
    except subprocess.TimeoutExpired:
        return False
    if r.returncode or not os.path.exists(png):
        print('CHAR_ENGINE_FAIL code', r.returncode, (r.stderr or r.stdout)[-800:].strip()); return False
    return True



def knowledge_card():
    """Opt-in current missing card only. Existing concept producer, one direct draw, no adoption."""
    import hashlib
    import pathlib
    import resource
    from PIL import Image, ImageDraw

    def sha(path):
        digest = hashlib.sha256()
        with open(path, "rb") as stream:
            for block in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(block)
        return digest.hexdigest()

    if shard != 0 or shards != 1 or len(subs) != 1 or d.get("per_run") != 1:
        raise SystemExit("CARD_REQUIRES_ONE_SHARD_ONE_SUBJECT")
    subject = subs[0]
    card_id = subject["id"]
    if card_id != "min_chalk" or subject.get("field") != "Mineral":
        raise SystemExit("CARD_UNAPPROVED_ID")
    proof_path = os.environ.get("CARD_MISSING_PROOF_FILE")
    if not proof_path:
        raise SystemExit("CARD_MISSING_PROOF_REQUIRED")
    proof = json.loads(pathlib.Path(proof_path).read_text())
    # Preflight must query the exact current canonical source and authenticated review catalog.
    # Local output absence alone is not proof (hosted checkout is sparse).
    source_ref = proof.get("sourceRef", "")
    canonical_blob = proof.get("canonicalBlob", "")
    if not all(isinstance(x, str) and len(x) == 40 and all(c in "0123456789abcdef" for c in x)
               for x in (source_ref, canonical_blob)):
        raise SystemExit("CARD_PROOF_SOURCE_INVALID")
    if (proof.get("id") != card_id or proof.get("canonicalVerified") is not True
            or proof.get("asset404") is not True or proof.get("pendingReview") is not False):
        raise SystemExit("CARD_NOT_MISSING_OR_ALREADY_PENDING")
    project = pathlib.Path(cfg).resolve().parent.parent
    if (project / "assets/cards" / (card_id + ".webp")).exists():
        raise SystemExit("CARD_ALREADY_ACTIVE")
    final = pathlib.Path(out) / (card_id + ".png")
    raw_dir = pathlib.Path(out) / "_raw"
    raw = raw_dir / (card_id + ".png")
    meta_path = pathlib.Path(out) / "meta.json"
    webp = raw_dir / (card_id + ".webp")
    if final.exists() or raw.exists() or meta_path.exists():
        raise SystemExit("CARD_EXISTING_LOCAL_REVIEW_NOT_OVERWRITTEN")
    expected = d["modelHashes"]
    models = {name: sha(pathlib.Path(mdir) / name) for name in expected}
    if models != expected:
        raise SystemExit("CARD_MODEL_HASH_MISMATCH")
    if left() < 300:
        raise SystemExit("CARD_INSUFFICIENT_BUDGET")
    raw_dir.mkdir(parents=True, exist_ok=False)
    prompt = subject["text"] + ", " + d["always"]
    seed = int(d["seed"])
    begin = time.monotonic()
    # Exactly one attempt; no retry, no automatic approval, no quality score.
    ok = draw(prompt, seed, 512, 384, str(raw), threads=min(4, os.cpu_count() or 2))
    elapsed = time.monotonic() - begin
    row = {
        "id": card_id, "field": "Mineral", "nation": subject["nation"],
        "prompt": prompt, "negative": d["negative"], "seed": seed, "ok": False,
        "way": "direct-card-single", "sec": round(elapsed, 3), "drafts": [],
        "score": None, "model": d["model"], "modelHashes": models,
        "runtimeSha256": sha(cli), "runtimeCommit": d["runtimeCommit"],
        "maxChildRssKiB": resource.getrusage(resource.RUSAGE_CHILDREN).ru_maxrss,
        "imageSize": [512, 384], "cfgScale": 1.0, "steps": 8,
        "proof": proof, "decision": "HOLD_REVIEW", "activation": False
    }
    if ok:
        with Image.open(raw) as source:
            if source.size != (512, 384):
                raise SystemExit("CARD_UNEXPECTED_OUTPUT_SIZE")
            frame = source.convert("RGB")
        # Match actual Mineral card convention: thin muted-gold inset frame, never ask model to draw it.
        ImageDraw.Draw(frame).rectangle((7, 7, 504, 376), outline=(181, 155, 91), width=2)
        frame.save(final, format="PNG")
        frame.save(webp, format="WEBP", quality=86, method=6)
        row.update(ok=True, rawSha256=sha(raw), finalSha256=sha(final),
                   candidateWebpSha256=sha(webp), candidateWebpBytes=webp.stat().st_size,
                   candidateWebpPath="_raw/" + card_id + ".webp")
    meta_path.write_text(json.dumps([row], ensure_ascii=False, indent=2))
    print(f"CHAR {card_id} ok={row['ok']} score=None way=direct-card-single sec={elapsed:.1f}", flush=True)
    print(f"CHAR_DONE {int(row['ok'])} / 1", flush=True)
    if not row["ok"]:
        raise SystemExit("CARD_GENERATION_FAILED")


if d.get("kind") == "knowledge_card":
    knowledge_card()
    raise SystemExit(0)


def item_score(png):
    """물건 원화: 배경이 깨끗하고, 잘리지 않고, 가운데 한 덩어리이며, 무늬가 또렷한가(0~1)"""
    import numpy as np
    from PIL import Image
    a = np.asarray(Image.open(png).convert('RGB').resize((256, 256), Image.LANCZOS)).astype(np.float32)
    e = np.concatenate([a[:8].reshape(-1, 3), a[-8:].reshape(-1, 3), a[:, :8].reshape(-1, 3), a[:, -8:].reshape(-1, 3)])
    bg = np.median(e, 0); clean = max(0.0, 1 - float(np.abs(e - bg).mean()) / 40)
    fg = np.abs(a - bg).max(2) > 38; cover = float(fg.mean())
    if cover < 0.05:
        return 0.0
    ys, xs = np.where(fg); mid = 1 - min(1.0, abs(xs.mean() - 128) / 64 + abs(ys.mean() - 128) / 64)
    size = 1 - min(1.0, abs(cover - 0.38) / 0.38)
    g = a.mean(2); det = min(1.0, float(np.abs(np.diff(g, axis=1))[:, :][fg[:, 1:]].mean()) / 12)
    return round(0.35 * clean + 0.2 * mid + 0.2 * size + 0.25 * det, 4)


meta = []
for k, s in enumerate(pick):
    share = left() / (len(pick) - k); ts = time.time(); used = lambda: time.time() - ts
    if left() < 300:
        break
    prompt = s['text'] + ', ' + d['always']; png = os.path.join(out, s['id'] + '.png')
    base = (slot * 7919 + zlib.crc32(s['id'].encode())) % 2147483000
    drafts, best, final = [], None, None
    if ITEM:   # 물건은 정사각 두세 장 중 최고점
        for i in range(3):
            if used() > share * 0.62:
                break
            f = os.path.join(tmp, f"{s['id']}_{i}.png")
            if draw(prompt, base + i, 512, 512, f):
                sc = item_score(f); drafts.append({'seed': base + i, 'score': sc})
                if final is None or sc > final[0]:
                    final = (sc, 'best-of', f); best = (f, sc, base + i)
        if final:
            open(png, 'wb').write(open(final[2], 'rb').read())
    for i in range(3 if score and not ITEM else 0):
        if used() > share * 0.35:
            break
        f = os.path.join(tmp, f"{s['id']}_{i}.png")
        if draw(prompt, base + i, 384, 256, f):
            sc = score(f); drafts.append({'seed': base + i, 'score': sc['total'], 'figures': sc['figures']})
            if best is None or sc['total'] > best[1]:
                best = (f, sc['total'], base + i)
            if sc['total'] >= 0.9:
                break
    cands = []
    if best and not ITEM:
        from PIL import Image
        big = os.path.join(tmp, 'init.png'); Image.open(best[0]).convert('RGB').resize((768, 512), Image.LANCZOS).save(big)
        f = os.path.join(tmp, s['id'] + '_final.png')
        if draw(prompt, best[2], 768, 512, f, big):
            cands.append((score(f)['total'], 'draft-refined', f))
    if not ITEM and (not cands or (cands[0][0] < best[1] - 0.08 and share - used() > 700)):
        f = os.path.join(tmp, s['id'] + '_direct.png')
        if draw(prompt, base + 7, 768, 512, f):
            cands.append((score(f)['total'] if score else 0, 'direct', f))
    if cands:
        final = max(cands); open(png, 'wb').write(open(final[2], 'rb').read())
    meta.append({'id': s['id'], 'nation': s['nation'], 'prompt': prompt, 'negative': d['negative'], 'seed': best[2] if best else base + 7, 'ok': bool(final), 'sec': int(used()),
                 'way': final[1] if final else None, 'score': final[0] if final else None, 'drafts': drafts, 'model': d['model']})
    print(f"CHAR {s['id']} ok={bool(final)} score={final[0] if final else None} way={final[1] if final else None} drafts={[x['score'] for x in drafts]} sec={int(used())}", flush=True)
json.dump(meta, open(os.path.join(out, 'meta.json'), 'w'), ensure_ascii=False, indent=1)
print('CHAR_DONE', sum(1 for m in meta if m['ok']), '/', len(pick))
