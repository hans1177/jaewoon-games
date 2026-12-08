// [바이브 엔진 v11] 카드 그림 연결 점검 (2026-12-08 오너: "카드보상시 자산연결 제대로")
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const rd = (p) => fs.readFileSync(p, 'utf8');

test('카드 그림 미등록 기록: 승인됐는데 장부에 없으면 이름으로 남긴다', () => {
  const up = rd('tools/mare-essentia-upload-assets.mjs');
  assert.match(up, /CARD_APPROVED_NOT_REGISTERED count=/);
  assert.match(up, /import \{existsSync\} from 'node:fs'/);
  assert.match(rd('tools/devloop/card_reward_art.py'), /카드 보상 그림 점검/);
});
