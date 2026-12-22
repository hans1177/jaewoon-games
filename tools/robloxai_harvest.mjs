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
if (JSON.stringify(current) !== before) {
  const body = Object.keys(current).sort().map(k => `\t${k} = ${current[k]},`).join('\n');
  fs.writeFileSync(IDS, '--!strict\n-- [로블록스 AI 동작 2026-12-23] Studio generate_animation 으로 만든 R15 애니메이션(새 계정 게시본).\n'
    + '-- 이름 → 애니메이션 자산 번호. tools/robloxai_harvest.mjs 가 검사 기록에서 자동으로 채운다.\nreturn {\n' + body + '\n}\n');
}

// 다음 묶음: 번호 없는 동작이 들어 있는 첫 묶음.
const orders = JSON.parse(fs.readFileSync(ORDERS, 'utf8')).orders.map(o => o.id);
const pending = orders.filter(id => !current[id]);
let next = null;
for (const f of fs.readdirSync(path.join(ROOT, SCRIPTS)).filter(f => /^mare-robloxai-motion-\d+\.json$/.test(f)).sort()) {
  const labels = JSON.parse(fs.readFileSync(path.join(ROOT, SCRIPTS, f), 'utf8')).map(s => s.label).filter(Boolean);
  if (labels.some(l => pending.includes(l.replace(/^motion_/, '')))) { next = f; break; }
}
const busy = runs.some(r => r.status !== 'completed' && /mare-robloxai-/.test(r.display_title || ''));
const recent = next && runs.some(r => (r.display_title || '').includes(next) && Date.now() - Date.parse(r.created_at) < 3 * 3600e3);
let dispatched = '';
if (process.argv.includes('--dispatch') && next && !busy && !recent) {
  execFileSync('gh', ['api', '-X', 'POST', `repos/${REPO}/actions/workflows/devloop-studio.yml/dispatches`,
    '-f', 'ref=main', '-f', 'inputs[game]=mare-essentia', '-f', `inputs[script]=${SCRIPTS}/${next}`]);
  dispatched = next;
}
console.log('ROBLOXAI_HARVEST=' + JSON.stringify({harvested, total: Object.keys(current).length, pending: pending.length,
  next, busy, recentlyRun: Boolean(recent), dispatched}));
