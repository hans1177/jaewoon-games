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

def existing_review_source_keys(registry, paths, requested, read_receipt):
    """Only exact already registered review sources, never a live-slot claim.
    Preserve unregistered candidates and manual creator behavior. Reuse the
    committed registry/proof ledger; never rebake or recheck model geometry.
    """
    import hashlib,re
    if not isinstance(registry,dict) or registry.get("schema")!="sea-ledger-native-knowledge-model-registry-v1" or not isinstance(registry.get("models"),dict):
        raise ValueError("exact current review registry unavailable")
    hex64=lambda v:isinstance(v,str) and re.fullmatch(r"[0-9a-f]{64}",v) is not None
    found=set();hold=set()
    for key in sorted(set(requested)&set(registry["models"])):
        row=registry["models"][key]
        if not isinstance(row,dict) or row.get("status")!="ASSET_REGISTERED_REVIEW_HOLD" or row.get("route")!="asset_only":
            continue
        try:
            asset=row["asset"];proof_sha=row["registration_proof_sha256"];candidate=row["candidate_sha256"];source=row["source_sha256"]
            if (not re.fullmatch(r"[a-z][a-z0-9_]{0,100}",key) or asset!=key+"_review"
                or not all(hex64(v) for v in (proof_sha,candidate,source))
                or row.get("production_activation") is not False or row.get("visual_approval") is not False):
                raise ValueError("registry row identity")
            proof_path="tools/registration_evidence/"+key+"_"+proof_sha+".json"
            if "assets/vibe_review/"+asset+".glb" not in paths or proof_path not in paths:
                raise ValueError("registered source proof or asset path missing")
            raw=read_receipt(proof_path)
            if not 0<len(raw)<=2*1024*1024 or hashlib.sha256(raw).hexdigest()!=proof_sha:
                raise ValueError("registered source receipt digest")
            proof=json.loads(raw);d=proof["decision"];native=proof["runtime_proof"]
            if (proof.get("schema")!="sea-ledger-native-knowledge-registration-v1" or proof.get("production_activation") is not False
                or d.get("id")!=key or d.get("source_sha256")!=source or d.get("candidate_sha256")!=candidate
                or d.get("route")!="asset_only" or d.get("status")!="ASSET_TECHNICAL_IMPORT_CANDIDATE_READY"
                or d.get("production_activation") is not False or d.get("visual_approval") is not False
                or native.get("id")!=key or native.get("candidate_sha256")!=candidate
                or native.get("actual_godot_load") is not True or native.get("asset_review_inactive") is not True):
                raise ValueError("registered source proof identity")
        except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError):
            # A broken claimed registration is not ownership or permission to
            # regenerate it; keep only this exact source on repair HOLD.
            hold.add(key);continue
        found.add(key)
    return found,hold

def sd_command(cli, mdir, prompt, negative, seed, w, h, png, init=None):
    """One existing free local model invocation for creature and portrait lanes."""
    return [str(cli), '--diffusion-model', os.path.join(mdir, 'dit.gguf'), '--llm', os.path.join(mdir, 'llm.gguf'), '--vae', os.path.join(mdir, 'vae.safetensors'),
            '-p', prompt, '-n', negative, '--cfg-scale', '1.0', '--steps', '8', '-W', str(w), '-H', str(h), '-s', str(seed),
            '-t', str(os.cpu_count() or 4), '-o', str(png)] + (['--init-img', init, '--strength', '0.6'] if init else [])


# The existing scheduled controller chooses exactly one creator lane.
if len(sys.argv)>1 and sys.argv[1] in ('--card-controller-plan','--card-controller-run','--card-controller-creature-turn'):
    from card_art_controller import cli_entry
    cli_entry(sys.argv[1:], sd_command)
    sys.exit(0)

# Optional source-only card entrypoints remain available to the controller.
if len(sys.argv)>1 and sys.argv[1] in ('--card-plan','--card-stage'):
    from card_art_stage import cli_entry
    cli_entry(sys.argv[1:], sd_command)
    sys.exit(0)

cfg, cli, mdir, out = sys.argv[1:5]
d = json.load(open(cfg)); os.makedirs(out, exist_ok=True); tmp = tempfile.mkdtemp()
slot = int(os.environ.get('CHAR_SLOT') or time.time() // 14400)
subs = d['subjects']; ITEM = d.get('kind') == 'item'
CREATURE = d.get('layout') == 'side_front_rear'
AUTO = CREATURE and os.getenv('VIBE_AUTO') == '1'
CANARY = os.getenv('VIBE_AUTO_CANARY','')
if CANARY and (CANARY != 'turkey' or not AUTO or os.getenv('CHAR_SHARD','0')!='0' or os.getenv('CHAR_SHARDS','1')!='1'):
    raise SystemExit('invalid single-subject turkey AUTO canary')
if CREATURE:
    from pathlib import Path
    if score is not None: from char_sheet_score import creature_score, avian_sheet_score
    game = Path(__file__).resolve().parents[1]
    life = json.loads((game/'data/life.json').read_text(encoding='utf-8'))
    slots = {n for port in life['ports'].values() for field in ('common','rare') for n in port.get(field, [])}
    owned = set(json.loads((game/'assets/beasts/beasts.json').read_text()))
    # Sparse checkout still has the full Git tree. Never assume an unreadable tree is empty.
    clean_git_env={k:v for k,v in os.environ.items() if k not in ("GH_TOKEN","GITHUB_TOKEN")}
    tracked=['assets','tools/beasts/ref','tools/birds/references']
    if AUTO: tracked.append('tools/registration_evidence')
    paths = subprocess.check_output(['git','-C',str(game),'ls-tree','-r','--name-only','HEAD','--',*tracked], text=True, env=clean_git_env)
    owned.update(Path(path).stem for path in paths.splitlines() if path.endswith('.glb') or path.startswith('tools/beasts/ref/') and path.endswith('.png'))
    owned.update(path.stem for path in (game/'assets').rglob('*.glb'))
    owned.update(Path(p).stem.removesuffix('_skin') for p in paths.splitlines() if p.endswith('_skin.jpg'))
    owned.update(Path(p).stem.removesuffix('_reference') for p in paths.splitlines()
                 if p.startswith('tools/birds/references/') and p.endswith('.png'))
    owned.update(os.environ.get('VIBE_READY_SHEETS','').split())
    ready = set(); held = set()
    if os.getenv('VIBE_AUTO') == '1':
        ready = set((Path(out)/'ready.txt').read_text().splitlines())
        hold_file = Path(out)/'hold.txt'
        if hold_file.is_file(): held = set(hold_file.read_text().splitlines()) & {r['id'] for r in d['subjects']}
    aliases = {'wolf_pack_alpha':'wolf','korean_tiger':'tiger','grizzly':'bear','wild_boar':'boar',
               'bengal_tiger':'tiger','lion_pride':'lion','frost_wolf':'wolf','snow_bear':'bear'}
    registered_review=set();registered_review_hold=set()
    if AUTO:
        keys={aliases.get(key,key) for key in (row['id'].removeprefix('cr_').removeprefix('an_') for row in subs)}
        # Existing exact matching only: no invented regional/taxon alias.
        exact={k for key in keys for k in (key,'zoo_'+key)}
        prefix=subprocess.check_output(['git','-C',str(game),'rev-parse','--show-prefix'],text=True,env=clean_git_env).strip()
        if prefix!='godot-games/sea-ledger/':raise ValueError('unexpected canonical Godot source checkout')
        def read_ledger(rel):
            return subprocess.check_output(['git','-C',str(game),'show','HEAD:'+prefix+rel],env=clean_git_env,timeout=15)
        registry=json.loads(read_ledger('data/native_knowledge_models.json'))
        registered_review,registered_review_hold=existing_review_source_keys(registry,set(paths.splitlines()),exact,read_ledger)
        print('VIBE_EXISTING_REVIEW_SOURCE',json.dumps({'preserved':sorted(registered_review),'repair_hold':sorted(registered_review_hold),'live_slot_unchanged':True}),flush=True)
    missing = {}
    for row in subs:
        key = row['id'].removeprefix('cr_').removeprefix('an_')
        key = aliases.get(key,key)
        if {key,'zoo_'+key} & (registered_review|registered_review_hold):
            continue
        if not {key, row['id'], 'zoo_'+key, 'zoo_'+key+'_original'} & owned:
            missing.setdefault(key,row)
    subs = sorted(missing.values(),key=lambda row: row['id'].removeprefix('cr_an_') not in slots)
    if os.getenv('VIBE_AUTO') == '1':
        # 검증된 제작 방식이 있는 빈자리 우선. 다른 종은 이미 공개한 원화를 반복하지 않는다.
        bake = [r for r in subs if r.get('bake') in slots and r['id'] == 'cr_an_'+r['bake'] and r['bake'] in life['species']]
        # The new avian sheet is art-only. Only an exact current canonical
        # missing hunting slot may carry this priority layout request.
        art = [r for r in subs if not r.get('bake') and r['id'] not in ready and r['id'] not in held and
               (not r.get('reference_layout') or (r['id']=='cr_an_turkey' and 'turkey' in slots and 'turkey' in life['species']))]
        priority = [r for r in art if r.get('reference_priority')]
        ordinary = [r for r in art if not r.get('reference_priority')]
        slot = int(os.environ['GITHUB_RUN_ID']) % 1000000007
        start = slot % max(1,len(ordinary))
        subs = bake + priority + ordinary[start:] + ordinary[:start]
        if CANARY:
            # Manual diagnostic uses the exact existing canonical missing-source
            # queue only. No leopard game apply, ordinary substitute or retry of
            # an existing accepted turkey trio. Normal scheduled AUTO unchanged.
            subs = [r for r in subs if r['id']=='cr_an_turkey' and r.get('reference_layout')=='avian_side_front_dorsal' and not r.get('bake')]
    if os.getenv('VIBE_AUTO') == '1' and '--plan' in sys.argv[5:]:
        with open(os.environ['GITHUB_OUTPUT'],'a') as f:
            print('pending='+str(bool(subs)).lower(),file=f)
            print('leopard='+str(any(r.get('bake')=='leopard' for r in subs)).lower(),file=f)
            print('planned_subjects='+str(min(len(subs),d['per_run'])),file=f)
        sys.exit(0)
    if score is None: raise SystemExit('원화 검사 도구 설치 필요')
    print('VIBE_MISSING',len(subs),'of',len(d['subjects']),flush=True)

# The plan runs before weights exist, so it cannot safely infer an identical
# model from mutable URLs. At actual draw entry use the exact local bytes.
failure_keys = {}
if AUTO and os.getenv('VIBE_IMMEDIATE_HANDOFF') == '1' and not CANARY:
    from char_handoff import failure_scope, ordinary_failure_subject, failure_inventory, failure_inputs, failure_key, failure_state
    if failure_scope() and any(ordinary_failure_subject(row) for row in subs):
        try:
            inventory = failure_inventory(Path(out))
            inputs = failure_inputs(d, Path(cli), Path(mdir))
            remaining = []
            for row in subs:
                if ordinary_failure_subject(row):
                    key = failure_key(inputs,row)
                    state = failure_state(inventory,row['id'],key)
                    if state != "NEW":
                        print("VIBE_ORDINARY_NUMERIC_SKIP",row['id'],key,state,flush=True)
                        continue
                    failure_keys[row['id']] = (inputs,key)
                remaining.append(row)
            subs = remaining
        except (ValueError,KeyError,TypeError,OSError,ImportError):
            # Invalid local evidence is not a reason to regenerate an unknown
            # existing terminal; preserve special routes but hold this lane.
            failure_keys = {}
            subs = [row for row in subs if not ordinary_failure_subject(row)]
            print("VIBE_ORDINARY_NUMERIC_INVENTORY_HOLD",flush=True)

shard, shards = int(os.environ.get('CHAR_SHARD', '0')), int(os.environ.get('CHAR_SHARDS', '1'))   # 여러 대로 나눠 돌릴 때 서로 다른 것을 맡는다
if CREATURE:
    # One global rotation, then disjoint slices even when fewer slots than workers remain.
    start = 0 if os.getenv('VIBE_AUTO') == '1' else slot * d['per_run'] * shards % max(1,len(subs))
    ranked = (subs[start:]+subs[:start])[shard::shards]
    pick = ranked[:d['per_run']]
else:
    pick = [subs[((slot * d['per_run'] + i) * shards + shard) % len(subs)] for i in range(d['per_run'])]
    pick = list({x['id']: x for x in pick}.values())
# Only the existing scheduled single runner can use one optional ordinary
# subject. A special bake/reference path may need an extra semantic/native
# step, so it is never an optional subject. Preserve the original two picks.
optional = None
if AUTO and ITEM and shards == 1 and shard == 0 and d['per_run'] == 2 and len(pick) == 2:
    picked_ids = {r['id'] for r in pick}
    optional = next((r for r in ranked[len(pick):] if r['id'] not in picked_ids and
                     not any(r.get(k) for k in ('bake','reference_layout','reference_priority'))), None)
if AUTO:
    print('VIBE_QUEUE_LIMIT', json.dumps({'primary':len(pick),'optional_max':int(optional is not None),
                                         'exposure_reserve_sec':600}), flush=True)
budget = float(os.environ.get('CHAR_BUDGET_SEC', '3000')); t0 = time.time()
# Actual scheduled handoffs are synchronous, but their measured time is separate
# from the existing 5,400s generation quality budget. The real job ceiling still
# applies to every draw and handoff. Manual creator behavior is unchanged.
HANDOFF = AUTO and os.getenv('VIBE_IMMEDIATE_HANDOFF') == '1'
handoff_elapsed = 0.
handoff_failed = False
job_deadline = float('inf')
if HANDOFF:
    from char_handoff import finish_subject, MAX_HANDOFF, DEFAULT_HANDOFF, clean_env
    started = float(os.environ['VIBE_JOB_STARTED_UNIX'])
    if not 0 <= t0-started < 9600: raise SystemExit('scheduled job start evidence unavailable')
    job_deadline = time.monotonic() + (started + 9600 - 720 - t0)   # 120s checkout/startup pad + 600s final publisher/cache tail
left = lambda: budget - (time.time() - t0 - handoff_elapsed)
hard_left = lambda: job_deadline-time.monotonic()
# Local image inference has no per-request provider quota. The runner and subject
# deadlines still bound time. No second image provider is configured/verified.
subject_deadline = float('inf')
draw_events = []
runtime_unavailable = False


def draw(prompt, seed, w, h, png, init=None):
    cmd = sd_command(cli, mdir, prompt, d['negative'], seed, w, h, png, init)
    global runtime_unavailable
    event = {'provider':'local_stable_diffusion_cpp', 'model': d['model'], 'seed':seed,
             'resolution':[w,h], 'fallback':'none_verified', 'refined':init is not None}
    draw_events.append(event)
    start = time.monotonic()
    remaining = min(left(), subject_deadline - time.time(), hard_left()) if AUTO else max(60, left())
    if AUTO and remaining < 60:
        event.update(status='subject_budget_exhausted', sec=0)
        return False
    try:
        r = subprocess.run(cmd, capture_output=True, text=True, timeout=remaining, **({"env":clean_env()} if HANDOFF else {}))
    except subprocess.TimeoutExpired:
        event.update(status='timeout', sec=round(time.monotonic()-start,2))
        print('CHAR_DRAW_TIMEOUT', seed, 'next candidate/subject within budget', flush=True)
        return False
    except OSError as error:
        if not AUTO:
            raise
        runtime_unavailable = True
        event.update(status='runtime_unavailable', error=str(error)[:400], sec=round(time.monotonic()-start,2))
        print('CHAR_ENGINE_UNAVAILABLE', seed, str(error)[:400], flush=True)
        return False
    if r.returncode or not os.path.exists(png):
        # Do not mislabel local engine failures as a free-provider quota.
        event.update(status='engine_error', returncode=r.returncode, error=(r.stderr or r.stdout)[-800:].strip(), sec=round(time.monotonic()-start,2))
        print('CHAR_ENGINE_FAIL code', r.returncode, event['error']); return False
    event.update(status='drawn', sec=round(time.monotonic()-start,2))
    return True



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


def optional_budget(remaining, events, primary_meta, unavailable):
    """Use measured same-run full-size draw times, never a guessed quota or
    tiny preview. Reserve the worst-case existing exposure check (600 s)
    from the existing generation window, so an extra subject cannot extend it.
    The 3.5 multiplier covers the unchanged 0.62 quality-attempt cutoff.
    """
    import math
    exposure_reserve = 600
    if unavailable:
        return 0., 'runtime_unavailable', None
    if len(primary_meta) != 2 or not all(r.get('ok') is True for r in primary_meta):
        return 0., 'primary_not_complete', None
    if any(e.get('status') in ('runtime_unavailable','engine_error','timeout') for e in events):
        return 0., 'prior_engine_failure', None
    observed = [e['sec'] for e in events if e.get('status') == 'drawn' and
                len(e.get('resolution',[])) == 2 and e['resolution'][0] * e['resolution'][1] >= 512*512 and
                isinstance(e.get('sec'),(int,float)) and math.isfinite(e['sec']) and e['sec'] > 0]
    if len(observed) < 2:
        return 0., 'insufficient_full_size_draw_history', None
    required = max(900., math.ceil(3.5*max(observed)+180))
    if remaining < required+exposure_reserve:
        return 0., 'insufficient_reserved_budget', required
    return remaining-exposure_reserve, 'admitted', required

meta = []
# Iterate the fixed primary picks first. The optional candidate is not part of
# their denominator and cannot shrink their original allotted quality budgets.
for k, s in enumerate(pick + ([optional] if optional is not None else [])):
    ts = time.time(); used = lambda: time.time() - ts
    extra = k >= len(pick)
    if extra:
        remaining = min(left(),hard_left())
        share, why, required = optional_budget(remaining, draw_events, meta, runtime_unavailable)
        if handoff_failed: share,why=0., "prior_handoff_hold"
        if HANDOFF and share and hard_left() < share+DEFAULT_HANDOFF: share,why=0., "insufficient_job_handoff_headroom"
        print('VIBE_QUEUE_EXTRA', json.dumps({'id':s['id'],'decision':why,'remaining_sec':round(remaining,2),
                                               'required_generation_sec':required,'admitted_generation_sec':round(share,2),
                                               'exposure_reserve_sec':600}), flush=True)
        if not share:
            break
    else:
        share = left() / (len(pick) - k)
    if left() < 300 or hard_left() < 300 or (AUTO and runtime_unavailable):
        break
    if HANDOFF and not extra and hard_left() < share:
        print('VIBE_PRIMARY_HOLD', s['id'], 'full original generation share no longer fits hard job tail', flush=True)
        break
    subject_deadline = ts + share if AUTO else float('inf')
    event_start = len(draw_events)
    avian = CREATURE and s.get('reference_layout') == 'avian_side_front_dorsal'
    if avian:
        # Do not append the quadruped top-side/bottom-rear default: it would
        # contradict the native-style avian input layout.
        assert s['id']=='cr_an_turkey' and not s.get('bake')
        prompt = s['text'] + ', ' + s['reference_prompt']
    else:
        prompt = s['text'] + ', ' + d['always']
    png = os.path.join(out, s['id'] + '.png')
    base = (slot * 7919 + zlib.crc32(s['id'].encode())) % 2147483000
    drafts, best, final = [], None, None
    if ITEM:   # 물건은 정사각 두세 장 중 최고점
        for i in range(3):
            failed = draw_events[event_start:]
            # Failures of the local process aren't a quality retry. Leave an
            # unavailable installation to the next scheduled recovery; two
            # consecutive engine errors hand control to the next subject.
            if AUTO and (runtime_unavailable or (len(failed)>=2 and all(x['status']=='engine_error' for x in failed[-2:]))):
                break
            if used() > share * 0.62:
                break
            f = os.path.join(tmp, f"{s['id']}_{i}.png")
            attempt = prompt
            if CREATURE and drafts and drafts[-1].get('reject'):
                attempt += (', separate side-left, front-upper-right, overhead dorsal-lower-right, full wings and feet, no repeated angle' if avian else ', separate all three poses with wide blank gutters, no repeated angles, sharp focus, full feet and tail')
            if s.get('bake') and i and drafts and drafts[-1].get('reject'):
                # 한 장에 같은 각도가 반복되면 각 방향을 직접 다시 그린다.
                from PIL import Image
                sheet = Image.new('RGB', (512,512))
                for j,(angle,x,y,w) in enumerate([('left facing side profile, four separate legs',0,0,512),
                                                 ('front facing camera',0,256,256),('rear facing away',256,256,256)]):
                    view = f + '.view.png'
                    if os.path.exists(view): os.unlink(view)
                    if min(left(), subject_deadline - time.time())<90 or not draw(s['text']+', single full body '+angle+', neutral stance, all paws visible, wide margins, plain uniform light gray background, no shadows',base+i*10+j,w,256,view):
                        break
                    with Image.open(view) as v: sheet.paste(v.convert('RGB'),(x,y))
                else:
                    sheet.save(f)
            else:
                w, h = (768,512) if avian else (512,512)
                if not draw(attempt, base + i, w, h, f): continue
            if os.path.isfile(f):
                sc, reject = avian_sheet_score(f) if avian else (creature_score(f) if CREATURE else (item_score(f), []))
                drafts.append({'seed': base + i, 'score': sc, 'reject': reject})
                if reject:
                    print('CHAR_HOLD', s['id'], base + i, reject, flush=True)
                    continue
                if final is None or sc > final[0]:
                    final = (sc, 'best-of', f); best = (f, sc, base + i, attempt)
                if CREATURE and sc >= .90:
                    break
        if CREATURE and final:
            print('CHAR_LAYOUT_OK', s['id'], best[2], final[0])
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
        final = max(cands)
    reference_receipt = None
    if final:
        raw = open(final[2], 'rb').read()
        open(png, 'wb').write(raw)
        if avian:
            import hashlib
            reference_receipt = {'status':s['reference_status'], 'layout':s['reference_layout'],
                                 'source_sha256':hashlib.sha256(raw).hexdigest(), 'bytes':len(raw),
                                 'species':'turkey', 'numeric_layout_pass':True,
                                 'native_adapter_available':False, 'visual_approval':False, 'production_activation':False}
            # Existing runner log/summary only; no blank HOLD assets or added storage.
            print('VIBE_REFERENCE_HOLD', s['id'], json.dumps(reference_receipt), flush=True)
    meta.append({'id': s['id'], 'nation': s['nation'], 'prompt': best[3] if ITEM and best else prompt, 'negative': d['negative'], 'seed': best[2] if best else base + 7, 'ok': bool(final), 'sec': int(used()),
                 'way': final[1] if final else None, 'score': final[0] if final else None, 'drafts': drafts, 'model': d['model'],
                 'draw_events':draw_events[event_start:], 'provider':'local_stable_diffusion_cpp',
                 **({'adaptive_extra':True} if extra else {}),
                 **({'reference_receipt':reference_receipt} if reference_receipt else {})})
    print(f"CHAR {s['id']} ok={bool(final)} score={final[0] if final else None} way={final[1] if final else None} drafts={[x['score'] for x in drafts]} sec={int(used())}", flush=True)
    if AUTO:
        # Auto mode deliberately uploads no Actions artifact; preserve the bounded
        # attempt trace in the existing runner log/step summary without another storage path.
        print('VIBE_DRAW_EVENTS', s['id'], json.dumps(draw_events[event_start:], ensure_ascii=False), flush=True)
    if HANDOFF:
        # Do not consume promised remaining primary generation time. Extra
        # work can use only actual spare job headroom and remains optional.
        reserve = max(0.,left()) if k < len(pick)-1 else 0.
        allowance = max(0.,min(hard_left()-reserve,MAX_HANDOFF.get(s['id'],DEFAULT_HANDOFF)))
        started_handoff=time.monotonic()
        try:
            result=finish_subject(meta[-1],Path(png).resolve(),Path(out).resolve(),allowance,failure_identity=failure_keys.get(s['id']))
            if result.get('status')=='HOLD': handoff_failed=True
        except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as e:
            handoff_failed=True
            print('VIBE_SUBJECT_HANDOFF_ERROR', s['id'], str(e)[:500], flush=True)
        finally:
            handoff_elapsed += time.monotonic()-started_handoff
        # No waiting for scheduled recovery between successful subjects.
json.dump(meta, open(os.path.join(out, 'meta.json'), 'w'), ensure_ascii=False, indent=1)
print('CHAR_DONE', sum(1 for m in meta if m['ok']), '/', len(meta) if AUTO else len(pick))
