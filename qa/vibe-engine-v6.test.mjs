// [바이브 엔진 v6] 기존 검사 강화 + 부서별(기획·스토리·아트·UI·사운드·월드·경제·서버·QA)
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { spawnSync } from 'node:child_process';
const rd = (p) => fs.readFileSync(p, 'utf8');
const chk = rd('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/DevChecks.luau');
const game = rd('roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau');
const ps = rd('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortScene.luau');
const run = rd('roblox-games/mare-essentia/tests/run.sh');
test('기존 검사 강화: 한 번에·판정 예외·영향 줄 단위·장부 자동·추세·정리 강화', () => {
  assert.match(rd('tools/devloop/vibe_check.py'), /검사 한 번에/);
  assert.match(chk, /local seated = act == "sit" or act == "kneel" or act == "lean"/);
  assert.match(chk, /if not studio and fps </);
  assert.match(chk, /Enum\.RaycastFilterType\.Exclude -- \(v6\)/);
  assert.match(rd('tools/devloop/impact_preview.py'), /지운 줄 조각/);
  assert.match(rd('tools/devloop/studio_queue.py'), /LEDGER\.md/);
  assert.ok(fs.existsSync('roblox-games/mare-essentia/docs/data/vibe_trend.jsonl'));
  const reset = game.split('H.devCalls.ResetUI = function()')[1].split('\nend\n')[0];
  assert.match(reset, /gui\.Enabled = true/);
  assert.match(reset, /workspace:SetAttribute\("ShotCF", nil\)/);
});
test('기획·스토리', () => {
  assert.ok(JSON.parse(rd('roblox-games/mare-essentia/docs/data/features.json')).features['주민 생활']);
  assert.match(chk, /function C\.screens\(\)/);
  const bot = rd('roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-playbot.json');
  assert.match(bot, /CallStats/);
  assert.match(rd('tools/devloop/flow_diff.py'), /연출 흐름 차이/);
  assert.match(run, /story_links\.test\.luau/);
  const st = spawnSync('python3', ['tools/devloop/speech_style.py']).stdout.toString();
  assert.match(st, /말투 검사: 동료 \d+명/);
  assert.doesNotMatch(st, /c_harrison/);
});
test('아트·UI', () => {
  assert.match(chk, /function C\.models\(groups/);
  assert.match(chk, /function C\.readable\(\)/);
  assert.match(ps, /GetAttribute\("ForceActivity"\)/);
  const g1 = JSON.parse(rd('roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-pose-gallery.json'));
  const g2 = JSON.parse(rd('roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-pose-gallery-2.json'));
  const caps = [...g1, ...g2].filter((s) => s.type === 'capture').length;
  assert.ok(caps >= 80, String(caps));
  assert.match(rd('tools/devloop/model_table.py'), /부품 12↑/);
});
test('사운드·월드·경제·서버·QA', () => {
  const sl = spawnSync('python3', ['tools/devloop/sound_ledger.py']).stdout.toString();
  assert.match(sl, /소리 장부: 등록 \d+/);
  assert.match(run, /tts_budget\.test\.luau/);
  assert.match(run, /economy_sim\.luau/);
  assert.match(ps, /SetAttribute\("NpcRouteBlockedAt"/);
  assert.match(rd('tools/devloop/block_map.py'), /막힌 주민/);
  assert.match(rd('tools/devloop/port_similarity.py'), /항구 차이 순위/);
  assert.match(rd('roblox-games/mare-essentia/tests/save_compat.test.luau'), /저장 크기/);
  assert.match(game, /H\.callCount\[action\] = \(H\.callCount\[action\] or 0\) \+ 1/);
  assert.match(game, /H\.devCalls\.CallStats = function\(\)/);
  assert.match(rd('tools/devloop/repro_new.py'), /재현 촬영/);
  assert.match(rd('AGENTS.md'), /바이브 엔진 v6/);
});

test('음향 부족과 등록 복구는 구분하고 동적 접두사는 제작하지 않는다', () => {
  const result = spawnSync('python3', ['-c', [
    'import sys',
    'sys.path.insert(0, "tools/devloop")',
    'from sound_ledger import audit_audio',
    'r = audit_audio(required=["sfx_boarding_shout", "sfx_deck_step"])',
    'assert r["rows"]["sfx_boarding_shout"]["state"] == "SOURCE_REQUIRED"',
    'assert r["rows"]["sfx_deck_step"]["state"] == "REGISTERED_RECEIPT_MATCH_RUNTIME_PENDING"',
    'assert r["nativeRuntimeVerified"] is False',
    'assert all(not n.endswith("_") for n in r["missingReferences"])',
    'assert all(not any(n.startswith(p) for p in r["dynamicPrefixes"]) for n in r["unusedCandidates"])',
  ].join('\n')], {encoding:'utf8'});
  assert.equal(result.status, 0, result.stderr);
  assert.match(rd('tools/devloop/assets_wanted.py'), /audio_goal\["status"\] = \("missing" if "SOURCE_REQUIRED" in states/);
});
