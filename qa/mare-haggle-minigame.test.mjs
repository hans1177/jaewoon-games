// 교역 리듬 1차: 기존 흥정·정산 유지, 리듬·상품 포획 출제, 서버 입력 시간 판정.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const root = 'roblox-games/mare-essentia/src';
const read = p => fs.readFileSync(root+'/'+p,'utf8');
const trade = read('ServerScriptService/Services/Trade.luau');
const game = read('StarterPlayer/Game.client.luau');
const view = read('ServerScriptService/Services/View.luau');
const core = read('ServerScriptService/Core.server.luau');
test('교역 리듬·상품 포획 출제 · 40초 · 3초 준비 · 할인 4/8/12',()=>{
  for(const token of ['local HAGGLE_GAMES = { "rhythm", "capture", "stairs" }','duration = 43, countdown = 3','0.72 elseif at < 33 then 0.56 else 0.42','accuracy >= 0.97 and best >= 30','accuracy >= 0.90','accuracy >= 0.75','h.tried[pend.goodId] = true','pct = math.clamp(pct, 0, 12)']) assert.ok(trade.includes(token),token);
  assert.doesNotMatch(trade,/function handlers\.HaggleNext/);
});
test('서버 수신 시간·홀드·입력 순서 판정과 단일 정산',()=>{
  for(const token of ['function handlers.HaggleRhythmInput','now - pend.started - 0.06','pend.judged[index] = 0','pend.held[lane]','pend.breaks[i]','elapsed >= pend.duration','h.pending = nil','score - pend.wrong']) assert.ok(trade.includes(token),token);
  assert.doesNotMatch(trade,/p\.(score|accuracy|combo|timestamp)/);
  assert.ok(core.includes('return { ok = success, message = message or "", rhythm = fieldRunId }'));
  const pending=view.split('pending = (function()')[1].split('end)(),')[0];
  assert.ok(pending.includes('notes = pend.notes'));
  assert.doesNotMatch(pending,/judged =|held =|wrong =/);
});
test('모바일 3레인·실제 상품·터치 유지·종료 정리',()=>{
  const section=game.split('function H.openHaggle(goodId, goodName)')[1].split('-- [퀘스트 대화 연출')[0];
  for(const token of ['RhythmBoard','for lane = 1, 3 do','RhythmPad','Goods/','note.hold','note.double','InputBegan','InputEnded','RenderStepped','HaggleRhythmInput','frameConn:Disconnect()','그냥 사기','finish({})']) assert.ok(section.includes(token),token);
  assert.doesNotMatch(section,/pend\.game == "(coin|quiz|balance|cargo|memory)"/);
});

test('상품 포획은 서버 고정 시간 물리와 동일한 화면 예측을 사용한다',()=>{
  const physics=read('ReplicatedStorage/Shared/TradeMath.luau');
  for(const token of ['CAPTURE_STEP = 0.05','CAPTURE_ROUND_TICKS = 114','CAPTURE_ROUNDS = 7','function TradeMath.captureAdvance','function TradeMath.captureTarget','function TradeMath.captureHalf','s.caught == 7 and s.missed == 0','s.caught >= 5','s.caught >= 3']) assert.ok(physics.includes(token),token);
  for(const token of ['function handlers.HaggleCaptureInput','type(p.held) ~= "boolean"','T.captureAdvance(pend.capture, pend.items, pend.duration - pend.countdown)','pct = T.captureDiscount(pend.capture)']) assert.ok(trade.includes(token),token);
  assert.ok(core.includes('return { ok = success, message = message or "", capture = fieldRunId }'));
  assert.ok(view.includes('items = pend.items'));
  assert.doesNotMatch(view.split('pending = (function()')[1].split('end)(),')[0],/capture = pend\.capture/);
  for(const token of ['CaptureArena','CaptureHold','CaptureZone','CaptureProduct','CaptureProgress','mathTrade.captureAdvance(prediction','HaggleCaptureInput','WindowFocusReleased']) assert.ok(game.includes(token),token);
});

test('무한계단 서버 입력·중복 차단·등록 모델·기존 정산',()=>{
  const physics=read('ReplicatedStorage/Shared/TradeMath.luau');
  for(const token of ['STAIR_DURATION = 45','STAIR_MIN_INPUT = 0.16','seq <= s.seq','s.dir ~= route[s.step + 1]','s.step >= 90','s.step >= 65','s.step >= 40']) assert.ok(physics.includes(token),token);
  for(const token of ['function handlers.HaggleStairInput','T.stairInput(pend.stairs, pend.route','if pend.stairs.done then pct = T.stairDiscount(pend.stairs) end']) assert.ok(trade.includes(token),token);
  assert.ok(core.includes('stairs = fieldRunId'));
  assert.ok(view.includes('route = pend.route'));
  assert.doesNotMatch(view.split('pending = (function()')[1].split('end)(),')[0],/stairs = pend\.stairs/);
  for(const token of ['StairArena','StairEnergy','StairTurn','StairStep','kenney_stairs_wood_01','character:Clone()','HaggleStairInput','frameConn:Disconnect()']) assert.ok(game.includes(token),token);
});

test('무한계단 등록 상품과 기존 관절 움직임',()=>{
  const section=game.split('if pend.game == "stairs"')[1].split('if pend.game == "capture"')[0];
  for(const token of ['FindFirstChild("Cargo")','FindFirstChild(goodId)','StairCargo','motion.new(avatar, false)','motion.step(rig','motion.actor(rig, "KNOCKDOWN"','motion.destroy(rig)','leftHand.Position + rightHand.Position']) assert.ok(section.includes(token),token);
  assert.doesNotMatch(section,/Instance\.new\("(Part|MeshPart|WedgePart)"\)/);
});
