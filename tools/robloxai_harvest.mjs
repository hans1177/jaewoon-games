// 파일명: tools/robloxai_harvest.mjs
// [로블록스 AI 자동 수확 2026-12-23 오너 "자동 구현 안 돼? 너가 없어도"]
// 1) 최근 Studio 검사(devloop-studio) 중 로블록스 AI 동작 묶음 실행의 report.json(검사 기록 브랜치)에서
//    generate_animation 결과(라벨 motion_<이름> → publishedAssetId)를 모아 RobloxAiMotionIds.luau 에 합친다.
// 2) 아직 번호가 없는 동작이 들어 있는 다음 묶음을, Studio 실행기가 비어 있고 최근 3시간 안에 같은 묶음을
//    돌리지 않았을 때만 하나 실행한다. 업로드 한도 등으로 실패하면 다음 시간에 다시 시도한다.
// 등록·교체 판단 없이 "만들어진 동작 번호 기록"과 "다음 묶음 실행"만 한다. 게임 연결은 기존 Pose.work 경로.
//   GH_TOKEN=... node tools/robloxai_harvest.mjs [--dispatch]
import fs from 'node:fs';
import path from 'node:path';
import {execFileSync} from 'node:child_process';

const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..');
const GAME = path.join(ROOT, 'roblox-games/mare-essentia');
const REPO = process.env.GITHUB_REPOSITORY || 'hans1177/jaewoon-games';
const IDS = path.join(GAME, 'src/ReplicatedStorage/Shared/RobloxAiMotionIds.luau');
const ORDERS = path.join(GAME, 'docs/assets/robloxai-motion-orders.json');
const SCRIPTS = 'roblox-games/mare-essentia/tools/devloop/studio-scripts';
const gh = (...args) => JSON.parse(execFileSync('gh', ['api', ...args], {encoding: 'utf8', maxBuffer: 64 << 20}));

const current = {};
for (const m of fs.readFileSync(IDS, 'utf8').matchAll(/^\s*([a-z0-9_]+)\s*=\s*(\d+),/gm)) current[m[1]] = m[2];
const before = JSON.stringify(current);

// 최근 실행 50개 중 로블록스 AI 동작 묶음만.
const runs = gh(`repos/${REPO}/actions/workflows/devloop-studio.yml/runs?per_page=50`).workflow_runs;
const motionRuns = runs.filter(r => /mare-robloxai-motion-\d+\.json/.test(r.display_title || ''));
let harvested = 0;
// Current-run receipts only; a stale candidate cannot silently re-activate a removed key.
const newWantedReceipts = new Set();
for (const run of motionRuns.filter(r => r.status === 'completed')) {
  let report;
  try {
    const file = gh(`repos/${REPO}/contents/runs/${run.id}/report.json?ref=mare-essentia-studio-frames`);
    report = JSON.parse(Buffer.from(file.content, 'base64').toString('utf8'));
  } catch { continue; }
  for (const row of report.log || []) {
    const name = String(row.label || '').match(/^motion_([a-z0-9_]+)$/)?.[1];
    const id = String(row.out || '').match(/"publishedAssetId":"rbxassetid:\/\/(\d+)"/)?.[1];
    if (row.mcpTool === 'generate_animation' && name && id && !current[name]) { current[name] = id; harvested++; }
  }
}
// [3D 후보] 모델 묶음(복장·건물·선박 등) 결과는 부품(메시·질감·크기·상대 위치)을 후보 장부에 모은다. 교체는 채점·승인 후.
const CAND = path.join(GAME, 'docs/assets/robloxai-model-candidates.json');
const cand = fs.existsSync(CAND) ? JSON.parse(fs.readFileSync(CAND, 'utf8')) : {schema: 1, note: '로블록스 AI 3D 후보(교체 아님)', models: {}};
const candBefore = JSON.stringify(cand.models);
// [Korea first] Rework the same six registered wearable keys without trusting stale
// generic drafts. A completed exact revised-prompt receipt + its own capture can update
// a candidate; it is still a fit-pending candidate, not a runtime wearable approval.
const KOREA_REWORK = new Set(['People/acc_korea_gat','People/acc_korea_sakkat',
  'People/hair_korea_female','People/hair_korea_male','People/outfit_korea_vest_female','People/outfit_korea_vest_male']);
const REWORK_ORDERS = path.join(GAME, 'docs/assets/robloxai-asset-orders.json');
const revisedPrompts = new Map(fs.existsSync(REWORK_ORDERS)
  ? JSON.parse(fs.readFileSync(REWORK_ORDERS, 'utf8')).orders.filter(o => KOREA_REWORK.has(o.key)
    && typeof o.prompt === 'string' && o.prompt.startsWith('Early Joseon Korea circa 1517')).map(o=>[o.key,o.prompt]) : []);
const validVec = v => Array.isArray(v) && v.length === 3 && v.every(Number.isFinite);
const ANIMAL_REWORK_HOLDS = {
  'Animals/zoo_puffin': 'WRONG_SPECIES_PIRATE_COSTUME',
  'Animals/zoo_stork': 'WRONG_SPECIES_PIRATE_COSTUME',
  'Animals/zoo_sea_lion': 'PIRATE_COSTUME',
  'Animals/zoo_eider': 'SPECIES_PLUMAGE_UNVERIFIED',
  'Animals/zoo_octopus': 'ANIMAL_RIG_AND_ANATOMY_UNVERIFIED',
  'Animals/zoo_chameleon': 'NON_ANIMAL_SHIP_PROPS',
  'Animals/zoo_crane': 'WRONG_SPECIES_SHIP',
  'Animals/zoo_sea_snake': 'NON_ANIMAL_SHIP_PROPS',
  'Animals/zoo_parrot': 'WRONG_SPECIES_PIRATE_COSTUME',
  'Animals/zoo_indian_elephant': 'SPECIES_PLUMAGE_UNVERIFIED',
  'Animals/zoo_pearl_oyster': 'ANIMAL_RIG_AND_ANATOMY_UNVERIFIED',
  'Animals/zoo_koi': 'WRONG_SPECIES_SHIP',
  'Animals/zoo_bird_paradise': 'WRONG_SPECIES_SHIP',
  'Animals/zoo_cormorant': 'ANIMAL_RIG_AND_ANATOMY_UNVERIFIED',
  'Animals/zoo_lobster_blue': 'WRONG_SPECIES_SHIP',
  'Animals/zoo_skate': 'WRONG_SPECIES_SHIP',
  'Animals/zoo_seahorse': 'NON_ANIMAL_SHIP_PROPS',
  'Animals/zoo_blue_whale': 'WRONG_SPECIES_SHIP',
  'Animals/zoo_manta': 'NON_ANIMAL_SHIP_PROPS',
  'Animals/zoo_giant_clam': 'WRONG_SPECIES_ARMORED_PROP',
  'Animals/zoo_cuttlefish': 'WRONG_SPECIES_SHIP',
  'Animals/zoo_sea_cucumber': 'WRONG_SPECIES_SHIP',
  'Animals/zoo_nautilus': 'WRONG_SPECIES_SHIP',
  'Animals/am_iguana': 'NON_ANIMAL_SHIP_PROPS',
  'Animals/am_piranha': 'WRONG_SPECIES_TOY_PROPS',
  'Animals/am_llama': 'PIRATE_COSTUME',
  'Animals/am_manowar_jelly': 'WRONG_SPECIES_SHIP',
  'Animals/am_lobster_spiny': 'WRONG_SPECIES_CLAW_ANATOMY',
  'Animals/pac_giant_tortoise': 'WRONG_SPECIES_SHIP',
  'Animals/pac_humpback': 'NON_ANIMAL_EQUIPMENT',
  'Animals/pac_birdwing': 'WRONG_SPECIES_BIRD',

};
const WANTED = path.join(GAME, 'docs/assets/robloxai-wanted-orders.json');
const wantedOrders = fs.existsSync(WANTED) ? JSON.parse(fs.readFileSync(WANTED,'utf8')).orders : [];
// Material-part architecture orders require an actual visual review; texture presence is not proof.
const materialTownKeys = new Set(wantedOrders.filter(o => o.key.startsWith('Town/') && o.prompt?.includes('physically distinct roof, wall, window and trim material regions')).map(o => o.key));
const animalReworkPrompts=new Map(wantedOrders.filter(o => ANIMAL_REWORK_HOLDS[o.key] &&
  typeof o.prompt === 'string' && o.prompt.includes('no clothing, hats') && !o.prompt.includes('Age of Sail')).map(o=>[o.key,o.prompt]));
const SECOND_REWORK = new Set(['Animals/zoo_chameleon','Animals/zoo_crane','Animals/zoo_sea_snake',
  'Animals/zoo_parrot','Animals/zoo_indian_elephant','Animals/zoo_pearl_oyster']);
const THIRD_REWORK = new Set(['Animals/zoo_koi','Animals/zoo_bird_paradise','Animals/zoo_cormorant','Animals/zoo_lobster_blue','Animals/zoo_skate','Animals/zoo_seahorse']);
const FOURTH_REWORK = new Set(['Animals/zoo_blue_whale','Animals/zoo_manta','Animals/zoo_giant_clam','Animals/zoo_cuttlefish','Animals/zoo_sea_cucumber']);
const FIFTH_REWORK = new Set(['Animals/zoo_nautilus','Animals/am_iguana','Animals/am_piranha','Animals/am_llama','Animals/am_manowar_jelly']);
// Exact rejected wanted23 receipt: a later candidate or approved asset must not be displaced.
const SIXTH_REWORK_RECEIPTS = new Map([
  ['Animals/am_lobster_spiny',{mesh:'rbxassetid://116442333869758',tex:'rbxassetid://92723193904919'}],
  ['Animals/pac_giant_tortoise',{mesh:'rbxassetid://76385613258136',tex:'rbxassetid://130181856229105'}],
  ['Animals/pac_humpback',{mesh:'rbxassetid://81359609874458',tex:'rbxassetid://102684087857112'}],
  ['Animals/pac_birdwing',{mesh:'rbxassetid://125978590058358',tex:'rbxassetid://108710926345379'}]
]);
const animalReworkReady=(key,old)=> Boolean(animalReworkPrompts.has(key) && old?.wanted===true &&
  Number(old.run)===(SIXTH_REWORK_RECEIPTS.has(key)?51495177959:FIFTH_REWORK.has(key)?51495162616:FOURTH_REWORK.has(key)?51495147398:THIRD_REWORK.has(key)?51495132474:SECOND_REWORK.has(key)?51493488141:51493471462) && old.reviewHold===ANIMAL_REWORK_HOLDS[key] &&
  (!SIXTH_REWORK_RECEIPTS.has(key) || (old.parts?.length===1 && old.parts[0].mesh===SIXTH_REWORK_RECEIPTS.get(key).mesh && old.parts[0].tex===SIXTH_REWORK_RECEIPTS.get(key).tex)));
function exactAnimalRework(m,run,report,row,old) {
  if (!animalReworkReady(m.key,old) || !Number.isSafeInteger(Number(run.id)) || Number(run.id)<=Number(old.run) ||
    !Number.isInteger(row.step) || !validVec(m.size) || m.size.some(v=>v<=0) || !Array.isArray(m.parts) || !m.parts.length ||
    !m.parts.every(p=>/^rbxassetid:\/\/\d+$/.test(p.mesh||'')&&/^rbxassetid:\/\/\d+$/.test(p.tex||'')&&
      validVec(p.pos)&&validVec(p.rot)&&validVec(p.size)&&p.size.every(v=>v>0))) return false;
  const suffix=m.key.replace('/','_');
  const expected=animalReworkPrompts.get(m.key);
  return report.log.some(g=>g.step===row.step-3 && String(g.out||'').split(/\r?\n/)[0].trim()==='MareAiReworkBefore='+m.key) &&
    report.log.some(g=>g.step===row.step-2 && g.mcpTool==='generate_mesh' && g.label==='robloxai_animal_rework_'+suffix &&
      g.isError===false && g.args?.textPrompt===expected) &&
    report.log.some(c=>c.step===row.step+2 && c.capture==='animal_rework_'+suffix && Number(c.files)>0) &&
    report.log.some(g=>g.step===row.step+3 && String(g.out||'').split(/\r?\n/)[0].trim()==='MareAiReworkSide='+m.key) &&
    report.log.some(c=>c.step===row.step+5 && c.capture==='animal_rework_'+suffix+'_side' && Number(c.files)>0);
}
function exactKoreaRework(m,run,report,row,old) {
  const expected=revisedPrompts.get(m.key);
  if(!expected||!Number.isSafeInteger(Number(run.id))||Number(run.id)<=Number(old?.run||0)||
    !Array.isArray(report.log)||!Number.isInteger(row.step)||!validVec(m.size)||!validVec(m.orig)||
    m.size.some(v=>v<=0)||m.orig.some(v=>v<=0)||!Array.isArray(m.parts)||!m.parts.length||
    !m.parts.every(p=>/^rbxassetid:\/\/\d+$/.test(p.mesh||'')&&/^rbxassetid:\/\/\d+$/.test(p.tex||'')&&
      validVec(p.pos)&&validVec(p.rot)&&validVec(p.size)&&p.size.every(v=>v>0)))return false;
  const label='robloxai_'+m.key.split('/')[1];
  return report.log.some(g=>g.step===row.step-2&&g.mcpTool==='generate_mesh'&&g.label===label&&
      g.isError===false&&g.args?.textPrompt===expected)
    && report.log.some(c=>c.step===row.step+2&&c.capture===label&&Number(c.files)>0);
}

for (const run of runs.filter(r => r.status === 'completed' && /mare-robloxai-(wardrobe|town|naval|terrain|cargo|animals|relics|castle|interior|monsters|life|wanted|korea|animal-rework)-\d+\.json/.test(r.display_title || ''))) {
  let report;
  try {
    const file = gh(`repos/${REPO}/contents/runs/${run.id}/report.json?ref=mare-essentia-studio-frames`);
    report = JSON.parse(Buffer.from(file.content, 'base64').toString('utf8'));
  } catch { continue; }
  for (const row of report.log || []) {
    const raw = String(row.out || '').match(/ROBLOX_AI_MODEL=(\{.*\})/)?.[1];
    if (!raw) continue;
    try {
      const m = JSON.parse(raw);
      if (/mare-robloxai-animal-rework-\d+\.json/.test(run.display_title||'')) {
        const old=cand.models[m.key];
        if (m.key && exactAnimalRework(m,run,report,row,old)) {
          // Keep the original bad receipt and hold the new mesh for actual visual/rig review.
          cand.models[m.key]={...m, run:run.id, wanted:true, reviewHold:'ANIMAL_REWORK_VISUAL_PENDING',
            previousReceipt:old, reworkPrompt:animalReworkPrompts.get(m.key)};
        }
        continue;
      }
      if (m.key && exactKoreaRework(m,run,report,row,cand.models[m.key])) {
        cand.models[m.key] = {...m, run:run.id, reviewHold:'KOREA_REWORK_FIT_PENDING'};
        continue;
      }
      // The isolated Korea rework is accepted only with the exact revision receipt.
      if (/mare-robloxai-korea-\d+\.json/.test(run.display_title||'') ||
          (KOREA_REWORK.has(m.key) && revisedPrompts.has(m.key))) continue;
      if (m.key && Array.isArray(m.parts) && m.parts.length && !cand.models[m.key]) {
        const fromWanted = /mare-robloxai-wanted-\d+\.json/.test(run.display_title || '');
        // [부족분 자동 연결] 부족 자산 주문에서 나온 후보는 표시를 남겨, 수확 창을 벗어나도 승인·연결이 끊기지 않게 한다.
        cand.models[m.key] = fromWanted
          ? {...m, run:run.id, wanted:true, ...(m.key.startsWith('Animals/') ? {reviewHold:'ANIMAL_GENERATION_VISUAL_PENDING'} : {})}
          : {...m, run:run.id};
        if (fromWanted && materialTownKeys.has(m.key)) cand.models[m.key].reviewHold = 'TOWN_MATERIAL_VISUAL_PENDING';
        // Animal mesh+texture presence is not proof of species, anatomy or a usable skeleton.
        // Existing reviewHold mechanism prevents approval until actual images are inspected.
        if (fromWanted) newWantedReceipts.add(m.key);
      }
    } catch {}
  }
}
if (JSON.stringify(cand.models) !== candBefore) fs.writeFileSync(CAND, JSON.stringify(cand, null, 1) + '\n');

// [자동 승인] 움직이지 않는 소품(교역품·지형·건물·무기·실내·성)만, 조건을 모두 통과하면 게임 교체본(RobloxAiModels.luau)에 넣는다.
// 복장·헤어·악세·동물·몬스터·선박은 몸에 맞추기·뼈대·항해 장치 확인이 필요해 후보로만 둔다.
// 조건: 원본 크기를 읽었고, 모든 부품에 질감이 있고, 길이 비율(정렬한 3축)이 원본과 1.6배 이내.
const AI_MODELS = path.join(GAME, 'src/ReplicatedStorage/Shared/RobloxAiModels.luau');
const FISH_KEYS = new Set(['sardine','anchovy','skipjack','eel','carp','sea_bream','sea_bass','yellow_croaker','herring','cod','mackerel','salmon','tuna','mahi','swordfish','flying_fish'].map(n => 'Animals/zoo_' + n));
const STATIC = new Set(['Cargo', 'Terrain', 'Town', 'Relics', 'Interior', 'Castle']);
const approved = {};
const wantedKeys = new Set(wantedOrders.map(o => o.key));
const prevAi = fs.readFileSync(AI_MODELS, 'utf8');
const prevAiRows = new Set(prevAi.split(/\r?\n/).map(line => line.trim()));
const fmt = v => Number(v).toFixed(4).replace(/\.?0+$/, '');
const luaParts = parts => '{ ' + parts.map(p => `{ mesh = ${JSON.stringify(p.mesh)}, tex = ${JSON.stringify(p.tex)}, size = { ${p.size.map(fmt).join(', ')} }, pos = { ${p.pos.map(fmt).join(', ')} }, rot = { ${p.rot.map(fmt).join(', ')} } }`).join(', ') + ' }';
const validWantedParts = m => Array.isArray(m.parts) && m.parts.length > 0 && m.parts.every(p =>
  /^rbxassetid:\/\/\d+$/.test(p.mesh || '') && /^rbxassetid:\/\/\d+$/.test(p.tex || '') &&
  ['size','pos','rot'].every(field => Array.isArray(p[field]) && p[field].length === 3 && p[field].every(Number.isFinite)) && p.size.every(n => n > 0));
for (const [key, m] of Object.entries(cand.models)) {
  // [생활 소품] Life/* 는 새 자산(원본 없음): 모든 부품에 메시·질감이 있으면 바로 승인해 MareAssets/Life 로 조립된다.
  // [미등록 자산] 부족 자산 장부에서 주문한 키도 원본이 없다 → 질감 있으면 승인(AssetLoader 가 MareAssets/<종류>/<이름> 으로 조립).
  // Pending orders are not the approval ledger. Preserve an exact prior static approval
  // even after it leaves pending orders. A removed prior row is not revived from stale receipts.
  // [부족분 물고기·짐승] 조업·사냥 장면은 고정(Anchored) 모델로만 쓰므로 부족분 주문의 Animals 도 같은 규칙으로 승인한다.
  // [모양 검사 2026-12-24 Studio 녹화: 도미 주문이 범선 모델로 자동 승인돼 바다에 배가 떠다님]
  // 물고기 키는 몸이 길쭉해야 한다(수평 최장축 ≥ 높이×1.6). 아니면 승인하지 않고 보류 표시.
  if (FISH_KEYS.has(key) && Array.isArray(m.size) && !(Math.max(m.size[0], m.size[2]) >= m.size[1] * 1.6)) {
    if (cand.models[key] && cand.models[key].reviewHold !== 'SHAPE_NOT_FISH') { cand.models[key].reviewHold = 'SHAPE_NOT_FISH'; fs.writeFileSync(CAND, JSON.stringify(cand, null, 1) + '\n'); }
    continue;
  }
  if (m.reviewHold) continue;
  if ((STATIC.has(key.split('/')[0]) || (key.startsWith('Animals/') && m.wanted === true)) && !m.orig && validWantedParts(m)) {
    const exactPrior = prevAiRows.has(`[${JSON.stringify(key)}] = { parts = ${luaParts(m.parts)} },`);
    if (exactPrior || (wantedKeys.has(key) && (newWantedReceipts.has(key) || m.wanted === true))) {
      approved[key] = m.parts; continue;
    }
  }
  if (key.startsWith('Life/') && m.parts?.length && !m.parts.some(p => !p.tex || !p.mesh || !p.pos || !p.rot)) { approved[key] = m.parts; continue; }
  // [복장·헤어·악세] 몸에 입히는 자산은 축 순서 그대로(정렬 없이) 원본과 1.3배 이내일 때만 승인한다. 모양이 다르면 후보로만.
  if (key.startsWith('People/')) {
    if (m.reviewHold) continue; // concrete visual hold; leave the registered original in use
    if (!m.orig || !m.parts?.length || m.parts.some(p => !p.tex || !p.mesh || !p.pos || !p.rot)) continue;
    if ([0, 1, 2].every(i => m.orig[i] > 0 && m.size[i] / m.orig[i] < 1.3 && m.size[i] / m.orig[i] > 1 / 1.3)) approved[key] = m.parts;
    continue;
  }
  if (!STATIC.has(key.split('/')[0]) || !m.orig || !m.parts?.length) continue;
  if (m.parts.some(p => !p.tex || !p.mesh || !p.pos || !p.rot)) continue;
  const a = [...m.size].sort((x, y) => x - y), b = [...m.orig].sort((x, y) => x - y);
  if (a[2] <= 0 || b[2] <= 0) continue;
  const ok = [0, 1].every(i => { const r = (a[i] / a[2]) / Math.max(1e-6, b[i] / b[2]); return r > 1 / 1.6 && r < 1.6; });
  if (ok) approved[key] = m.parts;
}
// [오너 승인 장부 2026-12-24] 오너가 시안 사진을 눈으로 보고 승인한 정확한 실행본은 종류(괴물·장비 등)와 상관없이 항상 유지한다.
// 장부: docs/assets/robloxai-owner-approved.json — 승인 취소는 그 항목을 지운다. 자동 수확이 수동 등록을 지우던 문제(#21623) 방지.
{
  const OWNER = path.join(GAME, 'docs/assets/robloxai-owner-approved.json');
  if (fs.existsSync(OWNER)) {
    const owner = JSON.parse(fs.readFileSync(OWNER, 'utf8'));
    for (const [key, m] of Object.entries(owner.models || {})) {
      if (m && m.approvedBy === 'owner' && validWantedParts(m)) approved[key] = m.parts;
    }
  }
}
// Canonical row formatter moved next to the existing approval ledger.
const aiBody = '--!nonstrict\n-- [로블록스 AI 3D 교체 2026-12-23] 자동 승인된 교체본만 들어간다(tools/robloxai_harvest.mjs 가 채운다).\n'
  + '-- 키 → { parts = {...} }. 원래 자산 번호(AssetIds)는 그대로 둔다. 되돌리기: 해당 줄을 지우면 다음 배포부터 원래 자산.\nreturn {\n'
  + Object.keys(approved).sort().map(k => `\t[${JSON.stringify(k)}] = { parts = ${luaParts(approved[k])} },`).join('\n') + (Object.keys(approved).length ? '\n' : '') + '}\n';
if (aiBody !== prevAi && Object.keys(approved).length) fs.writeFileSync(AI_MODELS, aiBody);

if (JSON.stringify(current) !== before) {
  const body = Object.keys(current).sort().map(k => `\t${k} = ${current[k]},`).join('\n');
  fs.writeFileSync(IDS, '--!strict\n-- [로블록스 AI 동작 2026-12-23] Studio generate_animation 으로 만든 R15 애니메이션(새 계정 게시본).\n'
    + '-- 이름 → 애니메이션 자산 번호. tools/robloxai_harvest.mjs 가 검사 기록에서 자동으로 채운다.\nreturn {\n' + body + '\n}\n');
}

// 다음 묶음: 번호 없는 동작이 들어 있는 첫 묶음.
const orders = JSON.parse(fs.readFileSync(ORDERS, 'utf8')).orders.map(o => o.id);
const pending = orders.filter(id => !current[id]);
let next = null; // 미등록 자산 빈자리 먼저 → 동작 → 나머지 3D 묶음
// 같은 묶음을 두 번 돌려도 못 채우면(생성 실패 등) 건너뛰어 다음으로 넘어간다.
const triedTwice = f => runs.filter(r => r.status === 'completed' && (r.display_title || '').includes(f)).length >= 2;
for (const f of fs.readdirSync(path.join(ROOT,SCRIPTS)).filter(f=>/^mare-robloxai-animal-rework-\d+\.json$/.test(f)).sort()) {
  const steps=JSON.parse(fs.readFileSync(path.join(ROOT,SCRIPTS,f),'utf8'));
  const generation=steps.find(s=>s.tool==='generate_mesh' && typeof s.label==='string');
  const marker=steps.find(s=>String(s.code||'').includes('MareAiReworkBefore'));
  const key=String(marker?.code||'').match(/local KEY="([^"]+)"/)?.[1];
  if (key && animalReworkReady(key,cand.models[key]) && generation?.prompt===animalReworkPrompts.get(key) &&
      !triedTwice(f)) { next=f; break; }
}
if (!next) {
  const done = new Set(Object.keys(cand.models));
  for (const f of fs.readdirSync(path.join(ROOT, SCRIPTS)).filter(f => /^mare-robloxai-wanted-\d+\.json$/.test(f)).sort()) {
    const keys = JSON.parse(fs.readFileSync(path.join(ROOT, SCRIPTS, f), 'utf8')).map(s => String(s.code || '').match(/local KEY="([^"]+)"/)?.[1]).filter(Boolean);
    if (keys.some(k => !done.has(k)) && !triedTwice(f)) { next = f; break; }
  }
}
for (const f of fs.readdirSync(path.join(ROOT, SCRIPTS)).filter(f => /^mare-robloxai-motion-\d+\.json$/.test(f)).sort()) {
  const labels = JSON.parse(fs.readFileSync(path.join(ROOT, SCRIPTS, f), 'utf8')).map(s => s.label).filter(Boolean);
  if (!next && labels.some(l => pending.includes(l.replace(/^motion_/, ''))) && !triedTwice(f)) { next = f; break; }
}
if (!next) {
  const meshOrder = ['life', 'wardrobe', 'monsters', 'animals', 'relics', 'cargo', 'naval', 'town', 'castle', 'interior', 'terrain'];
  const done = new Set(Object.keys(cand.models));
  outer: for (const g of meshOrder) for (const f of fs.readdirSync(path.join(ROOT, SCRIPTS)).filter(f => new RegExp(`^mare-robloxai-${g}-\\d+\\.json$`).test(f)).sort()) {
    const keys = JSON.parse(fs.readFileSync(path.join(ROOT, SCRIPTS, f), 'utf8')).map(s => String(s.code || '').match(/local KEY="([^"]+)"/)?.[1]).filter(Boolean);
    if (keys.some(k => !done.has(k)) && !triedTwice(f)) { next = f; break outer; }
  }
}
// 복장·QA 검사가 기다리거나 도는 중이면 제작을 새로 넣지 않고 양보한다(실행기 1대일 때 사진 검수가 밀리지 않게).
const qaWaiting = runs.some(r => r.status !== 'completed' && /studio-scripts\/mare-/.test(r.display_title || '') && !/mare-robloxai-/.test(r.display_title || ''));
const busy = qaWaiting || runs.some(r => r.status !== 'completed' && /mare-robloxai-/.test(r.display_title || ''));
const recent = next && runs.some(r => (r.display_title || '').includes(next) && Date.now() - Date.parse(r.created_at) < 3 * 3600e3);
let dispatched = '';
if (process.argv.includes('--dispatch') && next && !busy && !recent) {
  execFileSync('gh', ['api', '-X', 'POST', `repos/${REPO}/actions/workflows/devloop-studio.yml/dispatches`,
    '-f', 'ref=main', '-f', 'inputs[game]=mare-essentia', '-f', `inputs[script]=${SCRIPTS}/${next}`]);
  dispatched = next;
}
console.log('ROBLOXAI_HARVEST=' + JSON.stringify({harvested, models: Object.keys(cand.models).length, approved: Object.keys(approved).length, total: Object.keys(current).length, pending: pending.length,
  next, busy, recentlyRun: Boolean(recent), dispatched}));
