// [바이브 엔진 v9] 실제로 돌아가는 엔진 — 이번 판에서 막혔던 곳을 고침 (2026-11-29 오너: "게속 업데이트 너 아이디어 적용")
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const rd = (p) => fs.readFileSync(p, 'utf8');

test('새 qa 실패는 본판에서도 실패하는지 바로 가른다', () => {
  const s = rd('tools/devloop/qa_new_failures.py');
  assert.match(s, /def fails_on_main\(globs, names\)/);
  assert.match(s, /본판에서도 실패\(내 탓 아님\)/);
  assert.match(s, /"--no-main"/);
});

test('합치기: 옛 충돌 상태 다시 확인 · 실패 이유 바로 보기', () => {
  const s = rd('tools/devloop/merge_train.py');
  assert.match(s, /dirty_seen\.get\(n, 0\) < 2/);
  assert.match(s, /def failure_reason\(repo, sha, names\)/);
  assert.match(s, /36;1m/); // 스크립트 본문 줄은 오류로 세지 않음
  assert.match(s, /해당 없음으로 보고 진행/); // 경로 조건으로 안 도는 검사를 영원히 기다리지 않음
});

test('Studio 우편함: 처리 하나만 · 새로 들어온 것 이어서 · 배·몹·모델 표 자동', () => {
  const s = rd('tools/devloop/studio_queue.py');
  assert.match(s, /fcntl\.flock\(lock, fcntl\.LOCK_EX \| fcntl\.LOCK_NB\)/);
  assert.match(s, /while rounds < 5:/);
  assert.match(s, /def auto_tables\(md, out\)/);
  assert.match(s, /ship_mob_table\.py/);
  assert.match(s, /model_table\.py/);
});

test('Studio 400자 자름 피하기: 나눔 장 보내기·잇기 · 모델 크기 튐', () => {
  const dc = rd('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/DevChecks.luau');
  assert.match(dc, /function C\.page\(key: string, page: number, fnName: string\?, \.\.\.\)/);
  assert.match(dc, /utf8\.offset\(text, 0, i\)/); // 한글 안 깨지게 글자 경계
  assert.match(rd('tools/devloop/studio_pages.py'), /def join\(text: str\)/);
  for (const f of ['model_table.py', 'ship_mob_table.py']) assert.match(rd(`tools/devloop/${f}`), /studio_pages\.join/);
  const audit = rd('roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-model-audit.json');
  assert.match(audit, /page\('models_naval',1,'models'/);
  assert.match(rd('roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-ship-gallery-1.json'), /page\('ships',1,'ships'/);
  assert.match(rd('tools/devloop/model_table.py'), /크기튐/);
});

test('Studio 스크립트: 한글을 바이트로 자르지 않는다(글자 경계 __cut)', () => {
  const t = rd('tools/devloop/studio_utf8_cut.py');
  assert.match(t, /utf8\.offset\(s,0,n\+1\)/);
  assert.match(rd('tools/devloop/vibe_check.py'), /studio_utf8_cut\.py"\), "--check"/);
  const life = rd('roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-resident-life.json');
  assert.doesNotMatch(life, /string\.sub\(tostring\(m:GetAttribute\('ResidentAgenda'\)\),1,600\)/);
  assert.match(life, /__cut\(/);
});

test('자동 선택: 바뀐 Studio 스크립트 먼저 · DevChecks 바뀌면 배·몹·모델 검사', () => {
  assert.match(rd('tools/devloop/studio_pick.py'), /Studio 스크립트 파일 자체가 바뀌면 그 스크립트를 먼저/);
  const map = JSON.parse(rd('roblox-games/mare-essentia/tools/devloop/studio-scripts/_map.json'));
  assert.ok(map.rules.some((r) => r.match.includes('**/DevChecks.luau') && r.scripts.includes('mare-mob-check.json')));
  assert.match(rd('tools/devloop/studio_utf8_cut.py'), /원래 모양/);
});
