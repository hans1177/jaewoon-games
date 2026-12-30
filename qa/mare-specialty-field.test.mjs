// [특산품 단계 잠금 + 지상 전투 차별화] 2026-11-28 오너 '추천대로' (A 1·4·10, B 1·2·7·8)
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const root = 'roblox-games/mare-essentia/src';
const trade = fs.readFileSync(`${root}/ServerScriptService/Services/Trade.luau`, 'utf8');
const quests = fs.readFileSync(`${root}/ReplicatedStorage/Shared/Quests.luau`, 'utf8');
const questSvc = fs.readFileSync(`${root}/ServerScriptService/Services/Quest.luau`, 'utf8');
const state = fs.readFileSync(`${root}/ServerScriptService/Services/State.luau`, 'utf8');
const game = fs.readFileSync(`${root}/StarterPlayer/Game.client.luau`, 'utf8');
const ac = fs.readFileSync(`${root}/ReplicatedStorage/Shared/ActionCombat.luau`, 'utf8');
const field = fs.readFileSync(`${root}/ReplicatedStorage/Shared/FieldScene.luau`, 'utf8');
test('특산품 3단계: 일반·특산·명품 잠금 + 구매 차단', () => {
  assert.match(trade, /local SPECIAL_REP, PREMIUM_REP, PREMIUM_LEVEL, SPECIAL_LEVEL = 25, 50, 3, 2/);
  assert.match(trade, /local lock = lockOf\(state, state\.portId, goodId\)/);
  assert.match(trade, /home or permit or rep >= SPECIAL_REP/);
});
test('길드 허가증 의뢰·보상·저장 복원', () => {
  assert.match(quests, /id = "permit_" \.\. portId/);
  assert.match(questSvc, /state\.stats\.permits\[quest\.rewardPermit\] = true/);
  assert.match(state, /saved\.stats\.permits/);
});
test('잠금 이유 표시', () => {
  // 최신 교역소 목록의 잠금 배지와 상세 해금 조건, 실제 구매 제한을 함께 확인한다.
  assert.match(game, /badge\.Name = "TradeAccessBadge"/);
  assert.match(game, /badge\.Text = if g\.lock then tostring\(g\.lock\.tierName or "특산"\) \.\. " 잠김" else g\.tag/);
  assert.match(game, /for n = 1, if g\.lock then 0 else math\.min/);
  assert.match(game, /for n = 1, if sel\.lock then 0 else math\.min/);
  assert.match(game, /if sel\.lock then\s+status = "🔒 " \.\. tostring\(sel\.lock\.text\) \.\. \(if sel\.lock\.quest then " · 여는 의뢰:/);
  assert.match(game, /buy\.Interactable, buy\.Active, buy\.Selectable, buy\.AutoButtonColor = canBuy, canBuy, canBuy, canBuy/);
});
test('지상 전투: 약점·반격·두목 단계·전투 목표', () => {
  assert.match(ac, /function A\.weakness\(e: any, fromFront: boolean, dist: number\)/);
  assert.match(field, /pl\.counterUntil = now \+ 1\.6/);
  assert.match(field, /"두목 분노! · 더 빨라졌다/);
  assert.match(field, /"최후의 일격!/);
  assert.match(field, /pl\.fieldChallenge = \{ kind = pick\.kind/);
  assert.match(field, /" · 약점: " \.\. AC\.WEAK\[ac\.kind\]\.label/);
});
test('퀘스트 대화 연출: 말하는 사람·초상·사연 대화·결과 초상', () => {
  const view = fs.readFileSync(`${root}/ServerScriptService/Services/View.luau`, 'utf8');
  assert.match(view, /talk = \(function\(\)/);
  for (const f of ['portraitFor', 'storyTalk', 'questTalkLines', 'checkQuestTalks']) assert.match(game, new RegExp(`function H\\.${f}\\(`));
  assert.match(game, /if H\.checkQuestTalks then H\.checkQuestTalks\(\) end/);
  assert.match(game, /face\.Name = "ResultSpeaker"/);
  assert.ok(game.includes('string.match(key, "^Portraits/comp_([%w_]+)$")'));
});

test('등록 개별 초상은 기존 동료·주인공·담당자 경로에서 원본 전체를 표시한다', () => {
  assert.match(game, /COMPANION_PORTRAIT\[id\] = \{ atlas = "comp_" \.\. id, offset = Vector2.zero, size = Vector2.zero \}/);
  assert.match(game, /AssetIds\["Portraits\/hero_" \.\. nationId \.\. "_v2_" \.\. key\]/);
  assert.match(game, /if choice == value and H\.capPortraitAsset then return H\.capPortraitAsset\(value\) end/);
  assert.match(game, /local keeperKey = if role == "merchant" then "trade" else role/);
  assert.match(game, /local useAtlas = portraitOffset ~= nil and string.sub\(asset, 1, 5\) ~= "comp_"/);
  assert.match(game, /\(image.size or Vector2.new\(256, 336\)\) \* scale/);
  assert.match(game, /H\.portraitFor\(\{ key = "comp:" \.\. companionId \}, true\)/);
  assert.match(game, /if n\.name == view\.player\.nation then return H\.captainPortraitChoices\(id\) end/);
  assert.ok(game.includes('choices[index] = "hv2:" .. nationId .. ":" .. key'));
  assert.match(game, /if exact then return nil end/);
  assert.match(game, /return H.portraitFor\(\{ key = "keeper:tavern" \}, true\)/);
  assert.match(game, /face.ScaleType = if face.ImageRectSize == Vector2.zero then Enum.ScaleType.Fit/);
});

test('동료 지원 연출은 실제 지원 성공에만 연결하고 게이지와 전투 판정을 보존한다', () => {
  const naval = fs.readFileSync(root + '/ReplicatedStorage/Shared/NavalBattle.luau', 'utf8');
  const perk = fs.readFileSync(root + '/ServerScriptService/Services/Perk.luau', 'utf8');
  const invoke = field.slice(field.indexOf('local function invoke(member, id, ctx, automatic)'), field.indexOf('local ultimate = btn(gui, "필살기 0%"'));
  assert.ok(invoke.indexOf('support.gauge -= cost') < invoke.indexOf('FieldSupportVisualActive'));
  assert.match(invoke, /local cost = if automatic then 35 else 0/);
  assert.match(invoke, /member\.ready\[id\] = now \+ JobSkills\.Skills\[id\]\.cooldown/);
  assert.match(invoke, /member\.pulse\.Scale = 1\.08/);
  assert.match(invoke, /member\.visualUntil = now \+ 2\.8/);
  assert.equal((invoke.match(/castEffect\(/g) || []).length, 1);
  assert.doesNotMatch(invoke, /screenFlash\(/);
  assert.match(field, /if now < member\.visualUntil then/);
  assert.match(field, /SetAttribute\("FieldSupportVisualActive", false\)/);
  assert.match(field, /math\.floor\(pl\.hp - before \+ 0\.5\)/);
  const say = naval.slice(naval.indexOf('local function navalSay('), naval.indexOf('-- [해전 전술 판넬]'));
  assert.match(say, /if not support then return false end/);
  // Manual crew-status taps bypass only idle advice cooldown, never live duty.
  assert.match(say, /elseif adviceLine:GetAttribute\("NavalDutyActive"\) then return false/);
  assert.match(say, /elseif not crew and \(adviceShown\[key\] or 0\) >= 2 then return false end/);
  assert.match(say, /if not dutyField and not crew and now < adviceNext then return false end/);
  assert.match(say, /if not receipt and \(now < \(adviceShown\[key\] or 0\) or now < \(adviceShown\.dutyNext or 0\)\) then return false end/);
  assert.match(say, /adviceShown\.serial == serial/);
  assert.match(say, /adviceShown\[key\] = now \+ \(if dutyField == "speed" then 24 else 12\)/);
  assert.match(say, /adviceShown\.dutyNext = now \+ 3/);
  assert.match(say, /portrait\.DutyPortraitPulse\.Scale = 1\.08/);
  assert.match(say, /\(support\.rate or 0\) \* 100/);
  assert.match(perk, /if pb\.winner ~= "a" or not pb\.duty then return end/);
  assert.match(perk, /state\.lastBattle\.companionSupport = applied/);
  assert.match(perk, /if amount > 0 then\s+table\.insert\(applied/);
  const onSettle = game.slice(game.indexOf('onSettle = function()'), game.indexOf('onDone = function(flairScore)'));
  assert.match(onSettle, /local result = call\("ResolveBattle", \{ flee = false \}\)\s+if result and result\.ok then resolved = true end/);
  assert.match(onSettle, /if resolved and final and final\.pending == false then\s+return final\.companionSupport\s+end/);
  assert.match(naval, /receipt\.amount > 0/);
  assert.match(naval, /navalSay\("settled_" \.\. receipt\.field/);
});

test('지상 동료 지원은 충전 완료 후에도 자동 발동과 실패 재시도가 가능하다', () => {
  const loop = field.slice(field.indexOf('local hits, defense = pl.supportHits'), field.indexOf('ultimate:SetAttribute("UltimateReady"'));
  assert.match(loop, /support\.ultimate = math\.min\(100, support\.ultimate \+ gain\)/);
  assert.match(loop, /local combatActive = ctx\.ranged > 0/);
  assert.doesNotMatch(loop, /manualReserved|manualUntil/);
  assert.match(loop, /\(event or combatActive or pl\.hp < pl\.maxHp\)/);
  assert.doesNotMatch(loop, /support\.gauge < 60 or/);
  assert.match(loop, /support\.failed >= 5 or comboRng:NextNumber\(\) < chance/);
  assert.match(loop, /support\.nextAt = now \+ 0\.75/);
  assert.match(game, /if c\.joined and #allyNames < 2 then/);
  assert.match(game, /allies = allyNames/);
});

test('지상 동료 0명·1명·2명 실기 검사 자동 선택 및 인원별 기대값', () => {
  const base = 'roblox-games/mare-essentia/tools/devloop/studio-scripts/';
  const load = name => JSON.parse(fs.readFileSync(base + name + '.json', 'utf8'));
  const rule = load('_map').rules.find(r => r.match.includes('**/FieldScene.luau'));
  for (const name of ['mare-mob-check','mare-field','mare-fieldcombat']) assert.ok(rule.scripts.includes(name + '.json'));
  const solo = JSON.stringify(load('mare-mob-check'));
  const one = JSON.stringify(load('mare-field'));
  const two = JSON.stringify(load('mare-fieldcombat'));
  assert.ok(solo.includes('allies={}') && solo.includes('FIELD_SOLO_PARTY_PASS'));
  assert.ok(one.includes("allies={{id='t_gunner',name='포수 아나',role='포수'}}") && one.includes('FIELD_SINGLE_PARTY_PASS'));
  for (const script of [one,two]) for (const marker of ['FIELD_SUPPORT_AUTOMATIC_PASS','FIELD_ULTIMATE_CLICK_PASS']) assert.ok(script.includes(marker));
  assert.ok(two.includes('FIELD_PARTY_CARD_COUNT'));
  assert.match(field, /if count >= 2 then break end/);
  assert.match(field, /for _, member in party do/);
});

test('필살기 단일 버튼과 직업별 자동 지원·합동 필살기', () => {
  assert.doesNotMatch(field, /local call = btn\(status, "호출"/);
  assert.equal((field.match(/ultimate\.Name = "FieldUltimate"/g)||[]).length,1);
  assert.match(field, /local limit = if \(pl\.masteryRank or 1\) >= 10 then 2 else 1/);
  assert.match(field, /if \(pl\.masteryRank or 1\) >= 9 then/);
  assert.match(field, /FieldSupportDialogue/);
  assert.match(field, /FieldSupportEffect/);
  for (const name of ['돌격의 맹세','폭풍 포화','성역의 가호','생명의 손길','승리의 항로','황금의 축복','전장의 해석']) assert.ok(field.includes(name));
  assert.doesNotMatch(field, /필살기 8단/);
});

test('start artwork is a single registered full scene with a heading scrim', () => {
  const start = game.slice(game.indexOf('local titleGui = overlayGui("TitleBackdrop", 1)'), game.indexOf('local titlePanel = Instance.new("Frame")'));
  assert.match(start, /AssetIds\["CardArt\/event_title_sea"\]/);
  assert.doesNotMatch(start, /event_title_ship|ship\.Name = "TitleShip"/);
  assert.match(start, /TitleHeadingScrim/);
  assert.doesNotMatch(start, /TitlePaintedShip|TitleForegroundWater/);
});

test('opening action controls sit above content overflow without weakening save confirmation', () => {
  const title = game.slice(game.indexOf('renderTitle = function()'), game.indexOf('H.wasTitle = false'));
  const intro = game.slice(game.indexOf('local function openDlg(spec, onDone)'), game.indexOf('-- [주점 대화] 기존 중앙 인물'));
  assert.match(title, /footer\.Parent = titlePanel/);
  assert.match(title, /selectedSummary\.Name = "TitleSelectedNation"/);
  assert.match(title, /local go = mkButton\(footer,/);
  assert.match(title, /if not H\.titleFirstConfirm and not H\.titleConfirmRestart then\s*if view then H\.titleConfirmRestart = true else H\.titleFirstConfirm = true end\s*H\.titlePendingScroll = 0\s*renderTitle\(\)\s*return/);
  assert.ok(title.indexOf('H.titleConfirmRestart = true') < title.indexOf('H.startNewGame()'));
  assert.match(intro, /scroll\.Parent = win/);
  assert.match(intro, /local go = mkButton\(footer,/);
  assert.match(intro, /face\.BackgroundTransparency = 1/);
  assert.match(intro, /face\.Visible = loaded/);
  assert.match(intro, /face ~= nil and face\.IsLoaded/);
});

test('starter card fan uses the registered back and coin stays with the captain panel', () => {
  const fan = game.slice(game.indexOf('local function miniCard('), game.indexOf('function H.showCardFan('));
  assert.match(fan, /AssetIds\["CardArt\/battle_card_back"\]/);
  assert.match(fan, /art\.Parent = back/);
  assert.match(fan, /art\.IsLoaded/);
  assert.match(game, /H\.hudCoin = hudText\(card, UDim2\.fromOffset\(70, 77\)/);
  assert.match(game, /H\.hudCoin\.Text = H\.commas\(p\.coins\)/);
  assert.doesNotMatch(game, /captainFundsBadge|captainFundsText/);
});
