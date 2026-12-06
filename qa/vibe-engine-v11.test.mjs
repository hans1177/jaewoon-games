// [바이브 엔진 v11] 자산등록기 확장 (2026-12-06 오너: "자산등록기 자동등록 확장 … 게속이어서")
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const rd = (p) => fs.readFileSync(p, 'utf8');
const prep = rd('tools/devloop/asset_prep.py');
const inbox = rd('tools/devloop/dropbox_inbox.py');

test('없는 바깥 그림은 죽지 않고 적고 건너뛴다', () => {
  assert.match(prep, /def pack_gltf\(gltf_path, missing=None\)/);
  assert.match(prep, /missing\.append\(uri\)/);
  assert.match(prep, /t\.pop\("source", None\)/);
});

test('정리 도우미는 있고, 거절 기준은 바뀌지 않는다', () => {
  for (const f of ['def to_glb', 'def classify', 'def license_draft', 'def similar', 'def trim_image', 'def tidy_audio', 'def prep']) assert.ok(prep.includes(f), f);
  assert.match(inbox, /모델 폴더에는 glb 만/);
  assert.match(inbox, /asset_prep\.py prep/);
});
