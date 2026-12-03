// [이벤트·카드 연출] 2026-11-28 오너 지시: 세계 사건 원화 알림·역사 사건 원화·원더 첫 습득·화려한 카드 습득·부채꼴·+1·세트 완성·영화 띠·촬영 점검.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const root = 'roblox-games/mare-essentia';
const game = fs.readFileSync(`${root}/src/StarterPlayer/Game.client.luau`, 'utf8');
const world = fs.readFileSync(`${root}/src/ServerScriptService/Services/World.luau`, 'utf8');
test('세계 사건이 원화 알림씬으로 연결', () => {
  assert.match(world, /index = i, id = a\.id, title = a\.title/);
  assert.match(game, /if H\.checkWorldEvents then H\.checkWorldEvents\(\) end/);
  assert.match(game, /function H\.showWorldEventScene\(a\)/);
  assert.match(game, /local first = H\.seenWorldEvents == nil/, '첫 화면은 기준선(재접속 중복 방지)');
});
test('역사 사건 창 원화·영화 띠', () => {
  assert.match(game, /banner\.Name = "HistoryEventArt"/);
  assert.match(game, /function H\.eventArtFor\(id, tag, title, kind\)/);
  assert.match(game, /function H\.cinemaBars\(layer, dur\)/);
  assert.match(game, /function H\.typewrite\(label, text, speed\)/);
});
test('카드 습득: 화려한 효과·부채꼴·+1·세트·원더 첫 습득', () => {
  assert.match(game, /pcall\(H\.cardGainFlair, \{/);
  for (const n of ['CardGainFlash', 'CardHoloSheen', 'CardConfetti', 'CardRarityStamp', 'CardRarityPulse', 'LegendRaySpin']) assert.match(game, new RegExp(`Name = "${n}"`), n);
  assert.match(game, /if freshCount >= 3 and H\.showCardFan then/);
  assert.match(game, /found\.card\.isDuplicate and H\.showCardPlusOne/);
  assert.match(game, /H\.checkSetComplete\(found\.card\)/);
  assert.match(game, /WS\.Scenes\[found\.card\.id\] and H\.playWonderScene/);
});
test('움직임 줄이기 존중·촬영 점검', () => {
  const flair = game.split('function H.cardGainFlair')[1].split('\n\tend\n')[0];
  assert.match(flair, /not o\.reduced/);
  assert.match(game, /fx:sub\(1, 8\) == "FxCheck:"/);
  assert.ok(fs.existsSync(`${root}/tools/devloop/studio-scripts/mare-event-card-fx.json`));
});

test('카드 습득: 세로축 양면 회전·큰 원화·기존 음향·수납 큐', () => {
  const gain = game.split('function H.showCardGain(card, moreCount)')[1].split('-- 개발 확인용: workspace 속성 DevSail')[0];
  assert.match(gain, /viewport\.Y \* \(if rarityLevel >= 3 then 0\.72 else 0\.68\)/);
  assert.match(gain, /viewport\.Y \* 0\.92 - 88/);
  assert.match(gain, /revealWidth = math\.floor\(revealHeight \* 0\.7\)/);
  assert.match(gain, /UDim2.fromScale\(0\.5, 0\.46\)/);
  const fieldNotice = gain.split('if inField then')[1].split('-- [등급 광륜]')[0];
  assert.match(fieldNotice, /FieldCardGainNotice/);
  assert.match(fieldNotice, /math\.min\(44, viewport\.Y \* 0\.10\)/);
  assert.match(fieldNotice, /math\.min\(300, viewport\.X - 16\)/);
  assert.match(fieldNotice, /UDim2\.fromScale\(0\.5, 0\.015\)/);
  assert.match(fieldNotice, /FieldCardGainName/);
  assert.match(fieldNotice, /FieldCardGainArt/);
  assert.match(fieldNotice, /task\.delay\(1\.8, function\(\) if g\.Parent then g:Destroy\(\) end end\)\s*return/);
  assert.doesNotMatch(fieldNotice, /DiscoveryHalo|CardGainFlair|CardSealShockwave|CardArchiveProgress/);
  const fan=game.split('function H.showCardFan(batch)')[1].split('function H.showCardPlusOne')[0];
  assert.match(fan, /if inField then w = math.floor\(math.min\(w, vp.Y \* 0\.125, \(vp.X - 16\) \/ \(1\.25 \+ \(#batch - 1\) \* 0\.82\)\)\) end/);
  assert.match(fan, /if inField then 0\.22 else 0\.52/);
  assert.match(fan, /if inField then 0 else math.abs\(t\) \* w \* 0\.12/);
  assert.match(fan, /Rotation = t \* \(if inField then 5 else 9\)/);
  assert.match(fan, /if inField then Enum.EasingStyle.Quad else Enum.EasingStyle.Back/);
  assert.match(gain, /AssetIds\["CardArt\/battle_card_back"\]/);
  assert.match(gain, /local facing = math\.cos\(math\.rad\(spin\)\)/);
  assert.match(gain, /math\.max\(0\.035, math\.abs\(facing\)\)/);
  assert.match(gain, /seal\.Visible = not reducedMotion and facing < 0/);
  assert.doesNotMatch(gain, /frame\.Rotation = spin|seal:Destroy\(\)|pair\[1\]\.Rotation = revolutions/);
  assert.match(gain, /frame\.Rotation = 0/);
  assert.match(gain, /sfx_card_magic/);
  assert.match(gain, /sfx_fanfare/);
  assert.match(gain, /task\.delay\(3\.30/);
  assert.match(game, /H\.showCardGain\(found\.card, found\.extra\)\s*task\.wait\(3\.40\)/);
  for (const h of [320, 384, 720, 900]) for (const w of [320, 400, 832, 1440]) {
    const height = Math.floor(Math.max(80, Math.min(500, h * .72, h * .92 - 88, w * .72 / .7)));
    assert.ok(h * .46 - height / 2 - 41 >= 0, 'caption fits');
    assert.ok(h * .46 + height / 2 + 43 <= h, 'title fits');
    const fieldHeight = Math.floor(Math.min(44, h * .10));
    const fieldWidth = Math.floor(Math.min(300, w - 16));
    assert.ok(h * .015 + fieldHeight <= h * .12, 'field notice stays in top 12%');
    assert.ok(w / 2 - fieldWidth / 2 >= 8 && w / 2 + fieldWidth / 2 <= w - 8, 'field notice horizontal margins');
    assert.ok(fieldHeight >= 32 && Math.floor(fieldHeight * .38) >= 12, 'field title remains legible');
    for (const count of [3,4,5]) {
      const width = Math.floor(Math.min(Math.floor(Math.max(70, Math.min(130, w / (count + 2.2)))), h * .125, (w - 16) / (1.25 + (count - 1) * .82)));
      for(let i=1;i<=count;i++){
        const t=i-(count+1)/2, rad=Math.abs(t*5)*Math.PI/180;
        const halfX=(width*Math.cos(rad)+Math.floor(width/.7)*Math.sin(rad))/2+2;
        const halfY=(Math.floor(width/.7)*Math.cos(rad)+width*Math.sin(rad))/2+2;
        assert.ok(w*.5+t*width*.82-halfX>=0 && w*.5+t*width*.82+halfX<=w,'rotated field card fits horizontally');
        assert.ok(h*.22-halfY>=h*.015+24,'card clears title');
        assert.ok(h*.22+halfY<=h*.35,'rotated field card stays above combat area');
      }
    }
  }
});

test('장 완료 배너와 큰 실행 버튼은 등록 원화만 사용하고 원래 동작 유지', () => {
  const button = game.split('local function mkButton(')[1].split('local function mkRow(')[0];
  assert.match(button, /AssetIds\["CardArt\/ui_button_" \.\. skinKey\]/);
  assert.match(button, /parent ~= H\.tabStrip/);
  assert.match(button, /grain\.SliceCenter = Rect\.new\(24, 24, 232, 72\)/);
  assert.match(button, /if b\.BackgroundColor3 == initialColor then 0 else 1/);
  assert.match(button, /b\.Activated:Connect/);
  assert.match(button, /local skinKey = if not active then nil elseif highlighted then "gold"/);
  assert.match(button, /if active then inkTint else Color3.fromRGB\(56, 51, 46\)/);
  assert.match(button, /grain.ImageTransparency = if not active then 0.86/);
  assert.match(button, /local pad = if size.X.Scale == 0 and size.X.Offset < 90 then 4 else 9/);
  const result = game.split('function H.showQuestResult(d)')[1].split('function H.checkQuestResults')[0];
  assert.match(result, /if chapterEnd then AssetIds\["CardArt\/ui_banner_chapter"\]/);
  assert.match(result, /box\.Size = UDim2\.new\(1, -24, 0, 0\)/);
  assert.match(result, /banner\.Name = "ChapterCompletionBanner"/);
  assert.match(result, /root\.Activated:Connect\(close\)/);
  assert.match(result, /sfx_fanfare/);
});
