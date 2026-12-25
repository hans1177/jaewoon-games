#!/usr/bin/env python3
"""캐릭터 디자인부 실행기: char_design.json 에서 이번 차례 인물 per_run 명을 골라 sd-cli(stable-diffusion.cpp)로 컨셉 시트를 뽑는다.
차례는 빌드 번호(GITHUB_RUN_NUMBER)로 돌아가며 정해서 10명이 고르게 나온다. 결과: <out>/<id>.png + meta.json(프롬프트·모델·시드).
사용: python3 char_design.py <char_design.json> <sd-cli> <모델 폴더> <출력 폴더>"""
import json, os, subprocess, sys, time, zlib

cfg, cli, mdir, out = sys.argv[1:5]
d = json.load(open(cfg))
os.makedirs(out, exist_ok=True)
n = int(os.environ.get('GITHUB_RUN_NUMBER', '0'))
subs = d['subjects']
pick = [subs[(n * d['per_run'] + i) % len(subs)] for i in range(d['per_run'])]
budget = float(os.environ.get('CHAR_BUDGET_SEC', '3000'))
t0 = time.time()
meta = []
for s in pick:
    if time.time() - t0 > budget:
        break
    prompt = s['text'] + ', ' + d['always']
    seed = (n * 7919 + zlib.crc32(s["id"].encode())) % 2147483647
    png = os.path.join(out, s['id'] + '.png')
    cmd = [cli, '--diffusion-model', os.path.join(mdir, 'dit.gguf'), '--llm', os.path.join(mdir, 'llm.gguf'), '--vae', os.path.join(mdir, 'vae.safetensors'),
           '-p', prompt, '-n', d['negative'], '--cfg-scale', '1.0', '--steps', '8', '-W', '768', '-H', '512', '-s', str(seed),
           '-t', str(os.cpu_count() or 4), '-o', png]
    t = time.time()
    r = subprocess.run(cmd, capture_output=True, text=True, timeout=max(60, budget - (time.time() - t0)))
    ok = r.returncode == 0 and os.path.exists(png)
    meta.append({'id': s['id'], 'nation': s['nation'], 'prompt': prompt, 'negative': d['negative'], 'seed': seed, 'ok': ok, 'sec': int(time.time() - t), 'model': d['model']})
    print(f"CHAR {s['id']} ok={ok} sec={int(time.time() - t)}", flush=True)
    if not ok:
        print(r.stderr[-1500:])
json.dump(meta, open(os.path.join(out, 'meta.json'), 'w'), ensure_ascii=False, indent=1)
print('CHAR_DONE', sum(1 for m in meta if m['ok']), '/', len(pick))
