#!/usr/bin/env node
// 마레 에센티아 계정 이전 재등록(2026-12-22 오너 "새 계정으로 모두, 사용하는 자산만 다시 제대로 등록").
// 입력: roblox-games/mare-essentia/asset-ledger.json (tools/mare_asset_ledger.py) 의 REUPLOAD·CHECK_RUNTIME·KEEP_PUBLIC 행.
// KEEP_PUBLIC(로블록스 공식 예제)도 옛 계정이 올린 사본이라 새 계정에 다시 올린다 (Studio 진단: rig LOAD_FAILED).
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
import zlib from 'node:zlib';
import os from 'node:os';
import {execFileSync} from 'node:child_process';
import {readFileSync as rfs, existsSync} from 'node:fs';
const require_readFileSync = f => { try { return rfs(f); } catch { return null; } };

const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..');
const GAME = path.join(ROOT, 'roblox-games/mare-essentia');
const LEDGER = path.join(GAME, 'asset-ledger.json');
const STATE = path.join(GAME, 'asset-migration.json');
const REGISTRY = path.join(GAME, 'assets-registered.json');
const IDS = path.join(GAME, 'src/ReplicatedStorage/Shared/AssetIds.luau');
const UNIVERSE_ID = process.env.MARE_UNIVERSE_ID || '10792746752';
const ACCOUNT_LABEL = process.env.MIGRATE_ACCOUNT_LABEL || ('universe-' + UNIVERSE_ID);
const key = process.env.ROBLOX_OPEN_CLOUD_API_KEY || '';

const args = process.argv.slice(2);
const opt = (name, dflt) => { const i = args.indexOf('--' + name); return i >= 0 ? args[i + 1] : dflt; };
const has = name => args.includes('--' + name);
const MIME = {'.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.glb': 'model/gltf-binary', '.fbx': 'model/fbx',
  '.rbxm': 'model/x-rbxm', '.gltf': 'model/gltf+json', '.ogg': 'audio/ogg', '.mp3': 'audio/mpeg'};
// [소리 이전 2026-12-22] --audio: audio/uploaded.json 의 음악·효과음을 'Audio/<이름>' 키로 같은 기록 파일에 올린다.
const AUDIO_DIR = path.join(GAME, 'audio');
const AUDIO_RECEIPTS = path.join(AUDIO_DIR, 'uploaded.json');
const AUDIO_IDS = path.join(GAME, 'src/ReplicatedStorage/Shared/AudioIds.luau');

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


// [업로드 준비] 예전 업로드 도구가 하던 정규화만 한다(형태·텍스처 불변).
//  - GLB: Roblox가 읽지 못하는 KHR_materials_unlit·KHR_texture_transform 확장 표시만 제거
//  - .glb.gz: 압축 해제
//  - 로블록스 공식 참고 원본(https://...zip#member): 내려받아 해당 파일만 꺼냄(원본 보관 해시가 있으면 확인)
const zipCache = new Map();
async function sourceBytes(row) {
  const src = row.source;
  if (/^https:\/\//.test(src)) {
    const [url, member] = src.split('#');
    let file = url;
    if (!zipCache.has(url)) {
      const dir = await fs.mkdtemp(path.join(os.tmpdir(), 'mare-src-'));
      const out = path.join(dir, path.basename(new URL(url).pathname));
      execFileSync('curl', ['-fsSL', '--retry', '3', '-o', out, url]);
      zipCache.set(url, {dir, out});
    }
    const {dir, out} = zipCache.get(url);
    if (!member || !/\.zip$/i.test(out)) return {bytes: await fs.readFile(out), name: path.basename(member || out)};   // 압축 파일이 아니면 받은 파일 그대로
    execFileSync('unzip', ['-o', '-q', out, member, '-d', dir]);
    return {bytes: await fs.readFile(path.join(dir, member)), name: path.basename(member)};
  }
  let bytes = await fs.readFile(path.join(ROOT, src));
  let name = path.basename(src);
  if (name.endsWith('.gz')) { bytes = zlib.gunzipSync(bytes); name = name.slice(0, -3); }
  return {bytes, name, dir: path.dirname(path.join(ROOT, src))};
}
function cleanGlb(bytes, baseDir) {
  // 예전 업로드 도구의 정규화(UniGLTF·Kenney·사이렌 대응)를 일반화: 형태·좌표·재질·텍스처 픽셀은 그대로.
  if (bytes.subarray(0, 4).toString() !== 'glTF') return bytes;
  const jsonLen = bytes.readUInt32LE(12);
  const gltf = JSON.parse(bytes.subarray(20, 20 + jsonLen).toString('utf8'));
  let bin = Buffer.alloc(0);
  const binStart = 20 + jsonLen;
  if (binStart + 8 <= bytes.length && bytes.readUInt32LE(binStart + 4) === 0x004E4942) {
    bin = Buffer.from(bytes.subarray(binStart + 8, binStart + 8 + bytes.readUInt32LE(binStart)));
  }
  const append = buf => {
    const pad = (4 - bin.length % 4) % 4;
    if (pad) bin = Buffer.concat([bin, Buffer.alloc(pad)]);
    const off = bin.length; bin = Buffer.concat([bin, buf]); return off;
  };
  // 1) 읽지 못하는 확장 표시 제거
  const drop = new Set(['KHR_materials_unlit', 'KHR_texture_transform']);
  const strip = o => { if (o && typeof o === 'object') { if (o.extensions) { for (const e of drop) delete o.extensions[e]; if (!Object.keys(o.extensions).length) delete o.extensions; } for (const v of Object.values(o)) strip(v); } };
  strip(gltf.materials); strip(gltf.textures);
  for (const k of ['extensionsUsed', 'extensionsRequired']) if (gltf[k]) { gltf[k] = gltf[k].filter(e => !drop.has(e)); if (!gltf[k].length) delete gltf[k]; }
  // 2) 장면 루트가 다른 노드의 자식으로도 걸린 연결 분리(UniGLTF tmpParent)
  const roots = new Set((gltf.scenes || []).flatMap(sc => sc.nodes || []));
  for (const n of gltf.nodes || []) if (n.children) { n.children = n.children.filter(c => !roots.has(c)); if (!n.children.length) delete n.children; }
  // 3) 외부 텍스처 파일을 GLB 안에 넣기
  for (const img of gltf.images || []) {
    if (img.uri && !img.uri.startsWith('data:') && baseDir) {
      // 같은 폴더에 텍스처가 없으면 같은 팩(Kenney Cube Pets, CC0) 공용 색상표를 쓴다(고양이·코끼리).
      const data = require_readFileSync(path.join(baseDir, decodeURIComponent(img.uri)))
        || (/colormap\.png$/i.test(img.uri) ? require_readFileSync(path.join(ROOT, 'roblox-games/mare-essentia/assets/inbox-hold/Animals/kenney-cube-pets/Textures/colormap.png')) : null);
      if (data) {
        const off = append(data);
        gltf.bufferViews.push({buffer: 0, byteOffset: off, byteLength: data.length});
        img.bufferView = gltf.bufferViews.length - 1;
        img.mimeType = /\.jpe?g$/i.test(img.uri) ? 'image/jpeg' : 'image/png';
        delete img.uri;
      }
    }
  }
  // 4) 인덱스를 16비트로(1바이트·32비트 → 16비트, 65535 이하일 때만)
  const readIdx = (acc) => {
    const view = gltf.bufferViews[acc.bufferView];
    const from = (view.byteOffset || 0) + (acc.byteOffset || 0);
    const size = acc.componentType === 5121 ? 1 : acc.componentType === 5123 ? 2 : 4;
    const out = new Array(acc.count);
    for (let i = 0; i < acc.count; i++) out[i] = size === 1 ? bin[from + i] : size === 2 ? bin.readUInt16LE(from + i * 2) : bin.readUInt32LE(from + i * 4);
    return out;
  };
  const done = new Set();
  for (const m of gltf.meshes || []) for (const pr of m.primitives || []) {
    const ai = pr.indices; if (!Number.isInteger(ai) || done.has(ai)) continue;
    const acc = gltf.accessors[ai]; done.add(ai);
    if (acc.componentType === 5123 || acc.bufferView === undefined) continue;
    const vals = readIdx(acc); if (Math.max(0, ...vals) > 65535) continue;
    const b = Buffer.alloc(vals.length * 2); vals.forEach((v, i) => b.writeUInt16LE(v, i * 2));
    const off = append(b);
    gltf.bufferViews.push({buffer: 0, byteOffset: off, byteLength: b.length, target: 34963});
    acc.bufferView = gltf.bufferViews.length - 1; acc.byteOffset = 0; acc.componentType = 5123;
  }
  // 5) min/max가 숫자 하나로 적힌 접근자를 배열로(사이렌 애니메이션)
  for (const acc of gltf.accessors || []) for (const k of ['min', 'max']) if (typeof acc[k] === 'number') acc[k] = [acc[k]];
  if (gltf.buffers?.length) { gltf.buffers[0].byteLength = bin.length; delete gltf.buffers[0].uri; }
  const json = Buffer.from(JSON.stringify(gltf), 'utf8');
  const pj = Buffer.concat([json, Buffer.alloc((4 - json.length % 4) % 4, 0x20)]);
  const pb = Buffer.concat([bin, Buffer.alloc((4 - bin.length % 4) % 4)]);
  const head = Buffer.alloc(12); head.write('glTF', 0); head.writeUInt32LE(2, 4);
  const jh = Buffer.alloc(8); jh.writeUInt32LE(pj.length, 0); jh.writeUInt32LE(0x4E4F534A, 4);
  const bh = Buffer.alloc(8); bh.writeUInt32LE(pb.length, 0); bh.writeUInt32LE(0x004E4942, 4);
  const out = Buffer.concat([head, jh, pj, ...(pb.length ? [bh, pb] : [])]);
  out.writeUInt32LE(out.length, 8);
  return out;
}

async function upload(row, state, creator) {
  const src = await sourceBytes(row);
  const ext = path.extname(src.name).toLowerCase();
  const sha = crypto.createHash('sha256').update(src.bytes).digest('hex');
  const bytes = ext === '.glb' ? cleanGlb(src.bytes, src.dir) : src.bytes;
  const file = src.name;
  const rec = state.assets[row.key] ||= {ledgerNo: row.ledgerNo, oldAssetId: row.oldAssetId, sha256: sha, status: 'PENDING'};
  if (rec.status === 'DONE' || rec.status === 'GRANTED') return rec;
  if (rec.sha256 !== sha) Object.assign(rec, {sha256: sha, status: 'PENDING', operation: null});
  if (!rec.operation) {
    if (!MIME[ext]) throw new Error('UNSUPPORTED_EXT:' + ext);
    const form = new FormData();
    form.set('request', JSON.stringify({assetType: ['Image', 'Audio'].includes(row.assetType) ? row.assetType : 'Model',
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
    // 보류로 주석 처리된 줄(-- [카드 원화 보류…] ["키"] = …)도 새 ID로 되살린다.
    const re = new RegExp('(?:--[^\\n]*?)?(\\["' + k.replace(/[.*+?^${}()|[\]\\/]/g, '\\$&') + '"\\]\\s*=\\s*)\\d+');
    if (!re.test(ids)) continue;
    ids = ids.replace(re, '$1' + r.newAssetId);
    reg.assets[k].previousAccountAssetId ||= reg.assets[k].assetId;
    reg.assets[k].assetId = r.newAssetId;
    reg.assets[k].usePermissionGranted = true;
    reg.assets[k].accountMigration = ACCOUNT_LABEL;
    n++;
  }
  // [카드 원화 보류] 이 계정에 아직 안 올린 카드 원화는 AssetIds 번호를 그대로 두고 CardArtHeld.luau 목록에 넣는다
  // → CardArt 가 분야 색 임시 일러스트로 대체(권한 오류 없음, 등록 기록·테스트 유지). 올려서 반영되면 목록에서 빠진다.
  const heldKeys = [];
  for (const mo of ids.matchAll(/\["CardArt\/([^"]+)"\]\s*=\s*\d+/g)) {
    if (state.assets['CardArt/' + mo[1]]?.status !== 'GRANTED') heldKeys.push(mo[1]);
  }
  heldKeys.sort();
  await fs.writeFile(path.join(GAME, 'src/ReplicatedStorage/Shared/CardArtHeld.luau'),
    '--!strict\n-- [카드 원화 보류] 새 계정에 아직 안 올린 카드배틀 원화(계정 이전 도구가 생성). AssetIds 번호는 보존하고 화면은 임시 일러스트.\nreturn {\n'
    + heldKeys.map(k => '\t["' + k + '"] = true,\n').join('') + '}\n');
  const held = heldKeys.length;
  console.log('MIGRATE_CARDART_HELD=' + held);
  reg.universeId = UNIVERSE_ID;
  await fs.writeFile(REGISTRY, JSON.stringify(reg, null, 2) + '\n');
  await fs.writeFile(IDS, ids);
  // 소리: AudioIds.luau 의 name="rbxassetid://ID" 와 uploaded.json 영수증을 새 ID로 바꾼다(옛 ID는 previousAccountAssetId).
  const receipts = await readJson(AUDIO_RECEIPTS, {});
  let audioIds = await fs.readFile(AUDIO_IDS, 'utf8').catch(() => '');
  let a = 0;
  for (const [k, r] of Object.entries(state.assets)) {
    if (r.status !== 'GRANTED' || !k.startsWith('Audio/')) continue;
    const name = k.slice(6), rec = receipts[name];
    if (!rec) continue;
    // 이전 대기로 주석 처리된 줄(-- [계정 이전 대기…] name="…")도 새 ID로 되살린다.
    const re = new RegExp('(?:--[^\\n]*?)?(\\b' + name + '\\s*=\\s*"rbxassetid://)\\d+(")');
    if (re.test(audioIds)) audioIds = audioIds.replace(re, '$1' + r.newAssetId + '$2');
    rec.previousAccountAssetId ||= rec.assetId;
    rec.assetId = r.newAssetId;
    rec.granted = true;
    rec.grantedUniverseId = UNIVERSE_ID;
    rec.accountMigration = ACCOUNT_LABEL;
    a++;
  }
  if (a) { await fs.writeFile(AUDIO_RECEIPTS, JSON.stringify(receipts, null, 1) + '\n'); await fs.writeFile(AUDIO_IDS, audioIds); }
  console.log('MIGRATE_APPLIED=' + n + ' AUDIO_APPLIED=' + a);
}

let state = await readJson(STATE, {schema: 1, universeId: UNIVERSE_ID, assets: {}});
// [계정 교체] 기록 파일이 다른 게임(옛 계정) 것이면 보관 파일로 옮기고 새로 시작한다.
if (state.universeId && String(state.universeId) !== String(UNIVERSE_ID)) {
  const archived = STATE.replace(/\.json$/, '-' + state.universeId + '.json');
  await fs.writeFile(archived, JSON.stringify(state, null, 1) + '\n');
  console.log('MIGRATE_STATE_ARCHIVED=' + path.basename(archived));
  state = {schema: 1, universeId: UNIVERSE_ID, assets: {}};
  await save(state);
}
if (has('apply')) { await apply(state); process.exit(0); }
if (!key) throw new Error('ROBLOX_OPEN_CLOUD_API_KEY_MISSING');
let ledger = JSON.parse(await fs.readFile(LEDGER, 'utf8')).assets;
if (has('audio')) {
  const receipts = await readJson(AUDIO_RECEIPTS, {});
  // [음악 줄이기 2026-12-22 오너 "안 쓰는 건 줄여"] 대체 곡(firstReady)으로 충분한 13개는 새 계정에 올리지 않는다.
  const AUDIO_DROP = new Set(["music_nation_egypt", "music_nation_england", "music_nation_germany", "music_nation_spain", "music_market_nation_germany", "music_market_region_europe", "music_history_war", "music_history_trade", "music_history_exploration", "music_history_discovery", "music_history_disaster", "music_wonder_nature", "sfx_cargo_fabric"]);
  ledger = Object.entries(receipts).filter(([name]) => !AUDIO_DROP.has(name) && existsSync(path.join(AUDIO_DIR, 'out', name + '.ogg')))
    .map(([name, r], i) => ({key: 'Audio/' + name, ledgerNo: 'AUD-SND-' + String(i + 1).padStart(4, '0'), group: 'Audio',
      category: 'SND', action: 'REUPLOAD', assetType: 'Audio', oldAssetId: r.assetId, license: 'OWNER_CREATED_AUDIO/CC0-1.0',
      source: 'roblox-games/mare-essentia/audio/out/' + name + '.ogg'}));
}
// [제재 보호 2026-12-22] 예전 계정 제재 원화(nw_01)와 같은 화풍(nw_02~04), 중앙정책 차단 목록은 새 계정에 다시 올리지 않는다.
// [노출 후보 2026-12-25] docs/ART_EXPOSURE_RULE.md 육안 검사에서 맨살 상체가 보인 원화도 새 계정에 올리지 않는다(상의 입은 버전으로 다시 그린 뒤 등록).
const SKIP = new Set(['CardArt/nw_01', 'CardArt/nw_02', 'CardArt/nw_03', 'CardArt/nw_04',
  'CardArt/nw_05', 'CardArt/nw_07', 'CardArt/nw_08', 'CardArt/nw_39', 'CardArt/nw_41',
  'CardArt/af_08', 'CardArt/af_35', 'CardArt/af_36', 'CardArt/af_38',
  'CardArt/sa_05', 'CardArt/sa_14', 'CardArt/sa_38', 'CardArt/sa_41']);
const policy = JSON.parse(await fs.readFile(path.join(ROOT, 'company-learning/platform-release-roadmap.json'), 'utf8'));
const blocked = policy.livingMotionVisualQualityContract?.assetAdaptation?.contentSafety?.blockedAssets || [];
const blockedIds = new Set(blocked.flatMap(b => b.assetIds || []).map(String));
const blockedPaths = new Set(blocked.flatMap(b => b.sourcePaths || []));
const group = opt('group'), category = opt('category'), limit = Number(opt('limit', '50'));
// [카드 원화 보류 2026-12-22 오너] 카드배틀 원화(CardArt)는 새 계정에 지금 올리지 않는다(사냥·조업·농사·공방 구현 먼저). 나중에 --group CardArt 로 직접 지정할 때만 올린다.
// 단, 기존 지식카드(docs/knowledge_card_reconciliation.tsv 의 card_id, 943장)의 도감 원화는 지금 올린다.
// [UI·장면 원화 2026-12-23 Studio 복장 감사 run 51236383324: ui_facility_icons·event_chart_world 로드 실패]
// 보류는 카드배틀 원화만(지역 카드·리더·인물·보스·월드·배틀). UI·이벤트 그림·메뉴·이야기·백과 그림은 바로 옮긴다.
const BATTLE_ART = /^(af|eu|ea|lo|me|nw|sa|world|battle|boss|leader|figure)_/;
const holdCardArt = !args.includes('--include-battle-art');
const knowledgeIds = new Set((await fs.readFile(path.join(GAME, 'docs/knowledge_card_reconciliation.tsv'), 'utf8').catch(() => ''))
  .split('\n').slice(1).map(line => line.split('\t')[0]).filter(Boolean));
const heldCard = r => holdCardArt && r.group === 'CardArt' && !knowledgeIds.has(r.key.slice('CardArt/'.length)) && BATTLE_ART.test(r.key.slice('CardArt/'.length));
const rows = ledger.filter(r => !SKIP.has(r.key) && !heldCard(r) && !blockedIds.has(String(r.oldAssetId)) && !blockedPaths.has(r.source)
  && ['REUPLOAD', 'CHECK_RUNTIME', 'KEEP_PUBLIC'].includes(r.action) && (!group || r.group === group)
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
