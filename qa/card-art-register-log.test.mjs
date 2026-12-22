// [바이브 엔진 v11] 카드 그림 연결 점검 (2026-12-08 오너: "카드보상시 자산연결 제대로")
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
const rd = (p) => fs.readFileSync(p, 'utf8');

test('카드 그림 미등록 기록: 승인됐는데 장부에 없으면 이름으로 남긴다', () => {
  const up = rd('tools/mare-essentia-upload-assets.mjs');
  assert.match(up, /CARD_APPROVED_NOT_REGISTERED count=/);
  assert.match(up, /import \{existsSync\} from 'node:fs'/);
  assert.match(rd('tools/devloop/card_reward_art.py'), /카드 보상 그림 점검/);
});

test('중앙 차단·봉인은 정책 보류, 일반 누락만 미등록으로 집계한다', () => {
  const up = rd('tools/mare-essentia-upload-assets.mjs');
  const start = up.indexOf('  const missingCards = [];');
  const end = up.indexOf('\n}\nif (residentRepairHoldCount)', start);
  assert.ok(start >= 0 && end > start);
  const approved = Object.fromEntries(['blocked_hash','blocked_path','sealed','missing','registered','absent','mixed'].map(n => ['CardArt/' + n, n]));
  const approvedImages = {...approved};
  delete approvedImages['CardArt/sealed'];
  const lines = [];
  const ROOT = 'roblox-games/mare-essentia';
  const file = (n, ext = '.jpg') => path.join(ROOT, 'assets', 'cardart', n + ext);
  const present = new Set(['blocked_hash','blocked_path','sealed','missing','registered','mixed'].map(n => file(n)));
  present.add(file('mixed', '.png'));
  vm.runInNewContext(up.slice(start, end), {
    cardApprovalDocument: {approved}, approvedImages, registry: {assets: {'CardArt/registered': {assetId: '1'}}},
    ROOT, path, existsSync: p => present.has(p), blockedHashes: new Set(['blocked_hash']),
    blockedPaths: new Set([file('blocked_path'), file('mixed')]), failures: ['CardArt/missing: UPLOAD_FAILED'],
    console: {log: line => lines.push(line)}
  });
  assert.match(lines[0], /^CARD_APPROVED_POLICY_HELD count=3 /);
  assert.match(lines[0], /blocked_hash \[CONTENT_SAFETY_BLOCKED\]/);
  assert.match(lines[0], /blocked_path \[CONTENT_SAFETY_BLOCKED\]/);
  assert.match(lines[0], /sealed \[SEALED\]/);
  assert.match(lines[1], /^CARD_APPROVED_NOT_REGISTERED count=2 /);
  assert.match(lines[1], /missing \[CardArt\/missing: UPLOAD_FAILED\]/);
  assert.match(lines[1], /mixed \[/);
  assert.doesNotMatch(lines.join(' '), /registered \[|absent \[/);
});
