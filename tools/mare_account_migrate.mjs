#!/usr/bin/env node
// 마레 에센티아 계정 이전 재등록(2026-12-22 오너 "새 계정으로 모두, 사용하는 자산만 다시 제대로 등록").
// 입력: roblox-games/mare-essentia/asset-ledger.json (tools/mare_asset_ledger.py) 의 REUPLOAD·CHECK_RUNTIME 행.
// 동작: 같은 원본 파일을 새 계정(API 키 주인)으로 업로드 → 작업 완료까지 대기 → 새 게임(유니버스)에 사용 권한 25개씩 부여.
// 기록: roblox-games/mare-essentia/asset-migration.json — 키별 {oldAssetId,newAssetId,sha256,status}. 끊겨도 이어서(완료분 건너뜀),
//       같은 원본을 두 번 올리지 않는다(작업 경로를 먼저 저장). 등록 원장·AssetIds 교체는 --apply 로 완료분만.
//
//   node tools/mare_account_migrate.mjs --group Town --category STL --limit 20      # 묶음 업로드
//   node tools/mare_account_migrate.mjs --apply                                     # 완료분을 AssetIds·assets-registered.json 에 반영
// 환경: ROBLOX_OPEN_CLOUD_API_KEY(새 계정 키), MARE_UNIVERSE_ID(새 게임). 사람 승인 게이트 없음(오너 지시), 실패는 기록만 하고 다음으로.
import fs from 'node:fs/promises';
import crypto from 'node:crypto';
import path from 'node:path';

const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..');
const GAME = path.join(ROOT, 'roblox-games/mare-essentia');
const LEDGER = path.join(GAME, 'asset-ledger.json');
const STATE = path.join(GAME, 'asset-migration.json');
const REGISTRY = path.join(GAME, 'assets-registered.json');
const IDS = path.join(GAME, 'src/ReplicatedStorage/Shared/AssetIds.luau');
const UNIVERSE_ID = process.env.MARE_UNIVERSE_ID || '10792605775';
const key = process.env.ROBLOX_OPEN_CLOUD_API_KEY || '';

const args = process.argv.slice(2);
const opt = (name, dflt) => { const i = args.indexOf('--' + name); return i >= 0 ? args[i + 1] : dflt; };
const has = name => args.includes('--' + name);
const MIME = {'.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.glb': 'model/gltf-binary', '.fbx': 'model/fbx',
  '.rbxm': 'model/x-rbxm', '.gltf': 'model/gltf+json'};

const sleep = ms => new Promise(r => setTimeout(r, ms));
async function api(url, options = {}) {
  for (let attempt = 0; attempt < 5; attempt++) {
    const res = await fetch(url, {...options, headers: {...(options.headers || {}), 'x-api-key': key}, signal: AbortSignal.timeout(90000)});
    if (res.status === 429 || res.status >= 500) {
      const wait = Number(res.headers.get('retry-after')) * 1000 || 5000 * 2 ** attempt;
      console.log('MIGRATE_BACKOFF', res.status, wait);
      await sleep(Math.min(wait, 60000));
      continue;
    }
    const data = await res.json().catch(() => ({}));
    if (!res.ok) throw new Error('API_' + res.status + ':' + JSON.stringify(data).slice(0, 240));
    return data;
  }
  throw new Error('API_RETRY_EXHAUSTED');
}

async function creatorId() {
  if (process.env.ROBLOX_CREATOR_USER_ID) return process.env.ROBLOX_CREATOR_USER_ID;
  const info = await api('https://apis.roblox.com/api-keys/v1/introspect', {method: 'POST',
    headers: {'content-type': 'application/json'}, body: JSON.stringify({apiKey: key})});
  if (/^[1-9][0-9]*$/.test(String(info.authorizedUserId || ''))) return String(info.authorizedUserId);   // 키 주인(검증값)
  const ids = new Set();
  for (const s of info.scopes || []) for (const id of s.userIds || []) if (/^[1-9][0-9]*$/.test(String(id))) ids.add(String(id));
  if (ids.size !== 1) throw new Error('CREATOR_FROM_KEY_AMBIGUOUS:' + [...ids].join(','));
  return [...ids][0];
}

const readJson = async (f, d) => { try { return JSON.parse(await fs.readFile(f, 'utf8')); } catch { return d; } };
let saving = Promise.resolve();   // 동시 업로드여도 기록 파일은 한 번에 하나씩 쓴다
const save = st => (saving = saving.then(() => fs.writeFile(STATE, JSON.stringify(st, null, 1) + '\n')));

async function upload(row, state, creator) {
  const file = path.join(ROOT, row.source);
  const ext = path.extname(file).toLowerCase();
  const bytes = await fs.readFile(file);
  const sha = crypto.createHash('sha256').update(bytes).digest('hex');
  const rec = state.assets[row.key] ||= {ledgerNo: row.ledgerNo, oldAssetId: row.oldAssetId, sha256: sha, status: 'PENDING'};
  if (rec.status === 'DONE' || rec.status === 'GRANTED') return rec;
  if (rec.sha256 !== sha) Object.assign(rec, {sha256: sha, status: 'PENDING', operation: null});
  if (!rec.operation) {
    if (!MIME[ext]) throw new Error('UNSUPPORTED_EXT:' + ext);
    const form = new FormData();
    form.set('request', JSON.stringify({assetType: row.assetType === 'Image' ? 'Image' : 'Model',
      displayName: ('Mare ' + row.key).slice(0, 48),
      description: `${row.ledgerNo} ${row.key} · ${row.license} · source ${row.source} · sha256 ${sha.slice(0, 16)}`.slice(0, 1000),
      creationContext: {creator: {userId: Number(creator)}}}));
    form.set('fileContent', new Blob([bytes], {type: MIME[ext]}), path.basename(file));
    const op = await api('https://apis.roblox.com/assets/v1/assets', {method: 'POST', body: form});
    if (!/^operations\//.test(String(op.path))) throw new Error('NO_OPERATION');
    rec.operation = op.path;
    rec.status = 'UPLOADING';
    await save(state);   // 작업 경로를 먼저 저장 → 끊겨도 같은 원본을 다시 올리지 않는다
  }
  for (let n = 0; n < 60 && rec.status === 'UPLOADING'; n++) {
    const op = await api('https://apis.roblox.com/assets/v1/' + rec.operation);
    if (op.error) { rec.status = 'FAILED'; rec.error = JSON.stringify(op.error).slice(0, 200); break; }
    if (op.done) {
      const id = String(op.response?.assetId || op.response?.asset?.assetId || '');
      if (/^[1-9][0-9]*$/.test(id)) { rec.newAssetId = id; rec.status = 'DONE'; } else { rec.status = 'FAILED'; rec.error = 'NO_ASSET_ID'; }
      break;
    }
    await sleep(2000);
  }
  await save(state);
  return rec;
}

async function grant(state) {
  const todo = Object.entries(state.assets).filter(([, r]) => r.status === 'DONE');
  for (let i = 0; i < todo.length; i += 25) {
    const batch = todo.slice(i, i + 25);
    const res = await api('https://apis.roblox.com/asset-permissions-api/v1/assets/permissions', {method: 'PATCH',
      headers: {'content-type': 'application/json'},
      body: JSON.stringify({subjectType: 'Universe', subjectId: UNIVERSE_ID, action: 'Use',
        requests: batch.map(([, r]) => ({assetId: Number(r.newAssetId), grantToDependencies: true}))})});
    const ok = new Set((res.successAssetIds || []).map(String));
    for (const [, r] of batch) if (ok.has(String(r.newAssetId))) r.status = 'GRANTED';
    await save(state);
  }
}

async function apply(state) {
  const reg = JSON.parse(await fs.readFile(REGISTRY, 'utf8'));
  let ids = await fs.readFile(IDS, 'utf8');
  let n = 0;
  for (const [k, r] of Object.entries(state.assets)) {
    if (r.status !== 'GRANTED' || !reg.assets[k]) continue;
    const re = new RegExp('(\\["' + k.replace(/[.*+?^${}()|[\]\\/]/g, '\\$&') + '"\\]\\s*=\\s*)\\d+');
    if (!re.test(ids)) continue;
    ids = ids.replace(re, '$1' + r.newAssetId);
    reg.assets[k].previousAccountAssetId ||= reg.assets[k].assetId;
    reg.assets[k].assetId = r.newAssetId;
    reg.assets[k].usePermissionGranted = true;
    reg.assets[k].accountMigration = '2026-12-22-anyanguy1982';
    n++;
  }
  reg.universeId = UNIVERSE_ID;
  await fs.writeFile(REGISTRY, JSON.stringify(reg, null, 2) + '\n');
  await fs.writeFile(IDS, ids);
  console.log('MIGRATE_APPLIED=' + n);
}

const state = await readJson(STATE, {schema: 1, universeId: UNIVERSE_ID, assets: {}});
if (has('apply')) { await apply(state); process.exit(0); }
if (!key) throw new Error('ROBLOX_OPEN_CLOUD_API_KEY_MISSING');
const ledger = JSON.parse(await fs.readFile(LEDGER, 'utf8')).assets;
// [제재 보호 2026-12-22] 예전 계정 제재 원화(nw_01)와 같은 화풍(nw_02~04), 중앙정책 차단 목록은 새 계정에 다시 올리지 않는다.
const SKIP = new Set(['CardArt/nw_01', 'CardArt/nw_02', 'CardArt/nw_03', 'CardArt/nw_04']);
const policy = JSON.parse(await fs.readFile(path.join(ROOT, 'company-learning/platform-release-roadmap.json'), 'utf8'));
const blocked = policy.livingMotionVisualQualityContract?.assetAdaptation?.contentSafety?.blockedAssets || [];
const blockedIds = new Set(blocked.flatMap(b => b.assetIds || []).map(String));
const blockedPaths = new Set(blocked.flatMap(b => b.sourcePaths || []));
const group = opt('group'), category = opt('category'), limit = Number(opt('limit', '50'));
const rows = ledger.filter(r => !SKIP.has(r.key) && !blockedIds.has(String(r.oldAssetId)) && !blockedPaths.has(r.source)
  && ['REUPLOAD', 'CHECK_RUNTIME'].includes(r.action) && (!group || r.group === group)
  && (!category || r.category === category) && !['DONE', 'GRANTED'].includes(state.assets[r.key]?.status)).slice(0, limit);
const creator = await creatorId();
console.log('MIGRATE_START', JSON.stringify({creator, universe: UNIVERSE_ID, rows: rows.length, group, category}));
const tally = {};
// [빠르게 2026-12-22 오너 "빨리 옮겨"] 동시에 여러 개 업로드(기본 8). 429는 api()가 기다렸다 재시도.
const CONC = Math.max(1, Number(process.env.MIGRATE_CONCURRENCY || 8));
let next = 0, stop = false;
async function worker() {
  while (!stop && next < rows.length) {
    const row = rows[next++];
    try {
      const r = await upload(row, state, creator);
      tally[r.status] = (tally[r.status] || 0) + 1;
      console.log('MIGRATE', r.status, row.ledgerNo, row.key, r.newAssetId || r.error || '');
    } catch (e) {
      (state.assets[row.key] ||= {ledgerNo: row.ledgerNo, oldAssetId: row.oldAssetId}).status = 'FAILED';
      state.assets[row.key].error = String(e.message).slice(0, 200);
      tally.FAILED = (tally.FAILED || 0) + 1;
      console.log('MIGRATE FAILED', row.ledgerNo, row.key, e.message);
      await save(state);
      if (/API_40[13]/.test(e.message)) stop = true;   // 키·권한 문제면 멈춘다
    }
  }
}
await Promise.all(Array.from({length: CONC}, worker));
await grant(state);
const all = Object.values(state.assets);
console.log('MIGRATE_SUMMARY=' + JSON.stringify({batch: tally, granted: all.filter(r => r.status === 'GRANTED').length,
  failed: all.filter(r => r.status === 'FAILED').length, total: all.length}));
