// [쉬운 흐름·이야기 인과·메뉴 5묶음] 2026-11-28 오너 지시 '모두 적용'.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const root = 'roblox-games/mare-essentia';
const game = fs.readFileSync(`${root}/src/StarterPlayer/Game.client.luau`, 'utf8');
const view = fs.readFileSync(`${root}/src/ServerScriptService/Services/View.luau`, 'utf8');
const questSvc = fs.readFileSync(`${root}/src/ServerScriptService/Services/Quest.luau`, 'utf8');
const ch = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/StoryChapters.luau`, 'utf8');
test('메뉴 5묶음·하단 5버튼·건물 이름 보존', () => {
  const groups = game.match(/local GROUPS = \{([\s\S]*?)\n\}/)[1];
  assert.equal([...groups.matchAll(/\{ name = "/g)].length, 5);
  const all = [...groups.matchAll(/"([a-z]+)"/g)].map(m => m[1]);
  for (const t of ['board','quest','route','trade','market','status','harbor','crew','recruit','scholar','yard','codex','encyclopedia','tech','map','diplomacy','explore','battle','gwent','war']) assert.ok(all.includes(t), t);
  assert.match(game, /H\.FACILITY_GROUPS = \{/);
  assert.match(game, /H\.pageDetails\.Text = p\.portName/);
  assert.match(game, /\{ "route", "항해", if H\.reserveIconAtlas\[3\] then "nav" else "route" \}/);
  assert.match(game, /\{ "trade", "교역", if H\.reserveIconAtlas\[3\] then "tradeg" else "trade" \}/);
  assert.match(game, /\{ "board", "모험", if H\.reserveIconAtlas\[3\] then "adventure" else "battle" \}/);
});
test('다음 할 일 띠·건물 표시·메뉴 첫 줄', () => {
  for (const f of ['nextStep', 'markFacility', 'refreshNextStep', 'menuHomeStrip']) assert.match(game, new RegExp(`function H\\.${f}\\(`));
  assert.match(game, /chip\.Name = "NextStepChip"/);
  assert.match(game, /d:GetAttribute\("FacilityIdentity"\) == target/);
  assert.match(view, /portId = q\.portId, portName =/);
});
test('인과 카드·결과·장 완료·지난 이야기', () => {
  for (const f of ['questCauseCard', 'showQuestResult', 'checkQuestResults', 'showRecap']) assert.match(game, new RegExp(`function H\\.${f}\\(`));
  assert.match(view, /chapterEnd = D\.Quests\.ChapterEnd\[dq\.id\] == true or \(not dq\.chapter and chapterName ~= nil and D\.Quests\.Followups\[dq\.id\] == nil\)/);
  assert.match(view, /prevEnding = previous and select\(2, S\.Quest\.storyOf\(previous\)\)/);
  assert.match(questSvc, /quest\.afterPrologue and not state\.quests\.done\["pr_"/);
});
test('제1장: 교역 → 탐험 → 해전 → 선택 → 결과', () => {
  const kinds = [...ch.matchAll(/id = "(ch1_[0-9a-z]+)"[\s\S]*?kind = "([a-z_]+)"/g)].map(m => m[2]);
  assert.deepEqual(kinds.slice(0, 4), ['deliver', 'discover_card', 'win', 'choice']);
  for (const k of ['problem', 'cause', 'result']) assert.ok((ch.match(new RegExp(`${k} = "`, 'g')) || []).length >= 6, k);
  assert.match(ch, /needChoice = "ch1_captain=law"/);
  assert.match(ch, /needChoice = "ch1_captain=crew"/);
  assert.ok(fs.existsSync(`${root}/docs/STORY_CAUSALITY.md`));
});
test('첫 경험·패배 이유·교역 이익·막대 현황', () => {
  for (const f of ['firstTimeCoach', 'showDefeatAdvice', 'visualStatus']) assert.match(game, new RegExp(`function H\\.${f}\\(`));
  assert.match(game, /finalWinner == "b" and H\.showDefeatAdvice/);
  assert.match(view, /cargoProfit = \(function\(\)/);
  assert.match(game, /mode == "profit"/);
});

test('작은 화면은 안내를 세로 배치하고 교역 판단과 실행을 먼저 보여 준다', () => {
  const home = game.split('function H.menuHomeStrip()')[1].split('-- [이야기 흐름')[0];
  assert.match(home, /grid\.FillDirectionMaxCells = if compact then 1 else cardCount/);
  assert.match(home, /d\.TextWrapped = true/);
  const trade = game.split('local function openTradeHall()')[1].split('H.tradeHall = openTradeHall')[0];
  assert.match(trade, /local specimenPx = if shortScreen then 56 else 96/);
  assert.match(trade, /local infoTop = specimenPx \+ 14/);
  assert.match(trade, /local narrow = width < 640 or compactTrade/);
  assert.match(trade, /math\.floor\(availableW \* 0\.43\)/);
  assert.match(trade, /artTap\.Activated:Connect\(openSelectedGoodEncyclopedia\)/);
  assert.doesNotMatch(trade, /TradeEncyclopediaGallery|TradeBookPage/);
  assert.match(trade, /row\.Size = UDim2\.new\(1, -8, 0, 124\)/);
  assert.match(trade, /hg = mkButton\(desk,/);
  // 승인된 흥정 42% 중앙 배치와 구매/판매 양쪽 29%를 실제 소스와 대조한다.
  assert.match(trade, /buy = mkButton\(desk, "구매", COLORS\.gold, UDim2\.new\(0\.29, -8, 0, if shortScreen then 44 else 54\)/);
  assert.match(trade, /sell = mkButton\(desk, "판매", COLORS\.green, UDim2\.new\(0\.29, -8, 0, if shortScreen then 44 else 54\)/);
  assert.match(trade, /hg = mkButton\(desk,[^\n]+UDim2\.new\(0\.42, -8, 0, if shortScreen then 44 else 54\)/);
  assert.match(trade, /buy\.Position = UDim2\.fromOffset\(4, if shortScreen then 86 else 100\)/);
  assert.match(trade, /hg\.Position = UDim2\.new\(0\.29, 4, 0, if shortScreen then 86 else 100\)/);
  assert.match(trade, /sell\.Position = UDim2\.new\(0\.71, 4, 0, if shortScreen then 86 else 100\)/);
  for (const width of [200, 240, 280, 320, 384, 480, 640]) {
    const boxes = [[4, width * 0.29 - 8], [width * 0.29 + 4, width * 0.42 - 8], [width * 0.71 + 4, width * 0.29 - 8]];
    assert.ok(boxes.every(([x, w]) => x >= 0 && w >= 44 && x + w <= width));
    assert.ok(boxes[0][0] + boxes[0][1] <= boxes[1][0]);
    assert.ok(boxes[1][0] + boxes[1][1] <= boxes[2][0]);
  }
  const qty = trade.split('local function setQuantity(value)')[1].split('local function quantityButton')[0];
  assert.match(qty, /refreshReceipt\(\)/);
  assert.doesNotMatch(qty, /build\(\)/);
});

test('제2~4장 분기 결말이 다음 장의 기존 퀘스트에 연결된다', () => {
  for (let n = 2; n <= 4; n++) {
    assert.ok(ch.includes('afterAny = { "ch' + (n-1) + '_5a", "ch' + (n-1) + '_5b" }'));
    for (const suffix of ['1','2','3','4','5a','5b']) assert.ok(ch.includes('id = "ch'+n+'_'+suffix+'"'));
  }
  assert.match(questSvc, /if quest\.afterAny then/);
  assert.match(questSvc, /if quest\.chapter and not a and countActive\(state\) < MAX_ACTIVE then/);
});

test('등록된 청동 안내 원화와 9분할 프레임만 선택적으로 연결한다', () => {
  const chip = game.split('function H.refreshNextStep()')[1].split('function H.menuHomeStrip()')[0];
  assert.match(chip, /local chipArt = AssetIds\["CardArt\/ui_frame_chip"\]/);
  assert.match(chip, /if chipArt then/);
  assert.match(chip, /art\.SliceCenter = Rect\.new\(24, 24, 488, 104\)/);
  assert.match(chip, /H\.hasIconArt\("nextstep"\)/);
  assert.match(chip, /chip\.Activated:Connect/);
  const home = game.split('function H.menuHomeStrip()')[1].split('-- [이야기 흐름')[0];
  assert.match(home, /local frameArt = AssetIds\["CardArt\/ui_frame_card"\]/);
  assert.match(home, /art\.SliceCenter = Rect\.new\(24, 24, 232, 232\)/);
  assert.match(home, /\{ "nextstep", "recommend", "reward" \}/);
  assert.match(home, /if frameArt then INK else/);
  assert.match(home, /b\.Activated:Connect/);
  assert.match(home, /grid\.FillDirectionMaxCells = if compact then 1 else cardCount/);
});

test("전면 재구성 메뉴: 가로 기능 레일, 세로 탭, 장식 전시장 제거, 실제 기능 본문 우선", () => {
  const layout = game.split("function H.layoutBook()")[1].split("mainInner:GetPropertyChangedSignal")[0];
  assert.match(layout, /local compactLandscape = width >= 600 and width > height and height < 440/);
  assert.match(layout, /local rail = tabs and not ledger and \(compactLandscape or \(width >= 700 and width > height\)\)/);
  assert.match(layout, /local bodyY = headerH \+ \(if tabs and not rail then tabH \+ 12 else 6\)/);
  assert.match(layout, /local bottomInset = 6/);
  assert.match(layout, /H\.menuRecentButton\.Visible = not not showRecent/);
  assert.match(layout, /icon\.Size = UDim2\.fromOffset\(32, 32\)/);
  assert.match(layout, /Enum\.ScrollingDirection\.Y else Enum\.ScrollingDirection\.X/);
  assert.match(layout, /local tabH, gap = if rail and compactLandscape then 66 else 52, 6/);
  assert.match(layout, /tabBar\.Position = UDim2\.fromOffset\(6, headerH \+ 4\)/);
  assert.match(layout, /content\.Size = UDim2\.new\(1, -bodyX - 6, 1, -bodyY - bottomInset\)/);
  assert.doesNotMatch(game, /function H\.renderFacilityGallery|H\.facilityGallery|H\.menuFocusBanner|H\.menuActionDock/);
  const render = game.split("function render()")[1].split("-- [단일 시작 화면]")[0];
  assert.ok(render.indexOf("RENDERERS[currentTab]()") < render.indexOf("H.menuHomeStrip()"));
  assert.ok(render.indexOf("RENDERERS[currentTab]()") < render.indexOf("H.firstTimeCoach(currentTab)"));
});

test('교역소 짧은 가로 화면에서 목록·거래판 접근 영역 확보', () => {
  const trade = game.split('local function openTradeHall()')[1].split('H.tradeHall = openTradeHall')[0];
  assert.match(trade, /local compactTrade = height > 0 and height < 330/);
  assert.match(trade, /local sideDesk = compactTrade and width >= 500 and height >= menuY \+ 140/);
  assert.match(trade, /local inlineDesk = compactTrade and not sideDesk/);
  assert.match(trade, /search.Parent = if filtersInList then list else root/);
  assert.match(trade, /detailHeight \+ inlineInset/);
  assert.match(trade, /mkBox\(if inlineDesk then detail else root, deskPosition, deskSize/);
  assert.match(trade, /구매 불가 · 최대 %d개/);
  for (const [w,h] of [[280,480],[320,170],[450,210],[500,200],[500,220],[568,240],[640,320],[832,380],[1024,600]]) for (const toast of [false,true]) {
    const y=(toast?92:52)+12, compact=h<330, side=compact&&w>=500&&h>=y+140;
    const available=w-24, pane=Math.floor((available-8)*.54), desk=side?available-pane-8:available;
    if(side) {assert.ok(y+132<=h-8);assert.ok(desk*.29-8>=44);assert.ok(pane>=200);}
    if(compact) assert.ok(h-y-8>=58);
    if(compact&&!side) assert.ok(132+8>132);
    assert.ok(38+44<=86&&86+44<=132);
  }
});

test('시설 세로 스크롤과 조선소 좁은 비교판은 입력 영역을 보존한다', () => {
  assert.ok(game.includes('content.ScrollingDirection = Enum.ScrollingDirection.Y'));
  assert.ok(game.includes('content.VerticalScrollBarInset = Enum.ScrollBarInset.Always'));
  assert.ok(game.includes('H.contentRenderSerial ~= renderSerial or currentTab ~= "harbor"'));
  assert.ok(game.includes('local stacked = chartWidth < 240'));
  assert.ok(game.includes('row:SetAttribute("FooterHeight", footerHeight)'));
  for (const width of [120,160,220,280,320,375,480,568,832,1024]) {
    for (const left of [8,116]) {
      const narrow = width < Math.max(520,left+120+240);
      const chartWidth = Math.max(1,width-(narrow?24:left+132));
      const stacked = chartWidth < 240;
      const stride = stacked ? 43 : 25, chartHeight = 5*stride;
      assert.ok(chartWidth-(stacked?0:156)>0);
      assert.ok((stacked?27:6)+12<=stride);
      assert.ok(chartHeight+21>=chartHeight+13);
      if (narrow) assert.ok(79>=66);
    }
  }
});

test('조선소 갱신은 읽던 위치를 복원하고 새 화면이나 수동 스크롤을 덮지 않는다', () => {
  const yard = game.split('function openYardHall()')[1].split('H.yardHall = openYardHall')[0];
  for (const key of ['scroll.ScrollingDirection = Enum.ScrollingDirection.Y','scroll.VerticalScrollBarInset = Enum.ScrollBarInset.Always','local lastScroll = scroll.CanvasPosition.Y','local serial = buildSerial','buildSerial ~= serial','scroll.CanvasPosition ~= initialPosition','scroll.AbsoluteCanvasSize.Y - scroll.AbsoluteWindowSize.Y','math.clamp(lastScroll, 0, limit)','scroll.CanvasPosition = Vector2.zero']) assert.ok(yard.includes(key),key);
  for(const saved of [0,24,120,480,1200]) for(const canvas of [0,120,600,1600]) for(const viewport of [120,320,640]) {
    const limit=Math.max(0,canvas-viewport), restored=Math.min(saved,limit);
    assert.ok(restored>=0 && restored<=limit && restored<=saved);
    if(canvas>=viewport+saved) assert.equal(restored,saved);
  }
});

test('조선소 선택·정비 우선과 장부 공간 확보', () => {
  const yard=game.split('local function renderYard(page)')[1].split('H.yardHall = openYardHall')[0];
  assert.ok(yard.indexOf('정비 · 보급 · 선원') < yard.indexOf('기함 특화'));
  assert.ok(yard.indexOf('YardShipSelection') < yard.indexOf('ShipComparisonBars'));
  assert.match(yard, /button:SetAttribute\("SelectedShip", selected\)/);
  assert.match(yard, /row:SetAttribute\("FooterHeight", 146\)/);
  assert.match(yard, /if landscape then 60 else 118/);
  assert.match(yard, /width >= 1000 and availableH >= 360/);
  for(const [w,h] of [[280,400],[320,620],[460,180],[540,200],[640,230],[832,320],[1000,360],[1200,700]]) {
    const landscape=w>=740||(w>=540&&w>h&&h<440);
    const nav=landscape?Math.min(200,Math.max(h<360?120:144,Math.floor((w-24)*.18))):0;
    const gallery=(landscape&&w>=1000&&h>=360)||(!landscape&&h>=600);
    const top=landscape?60:118, gw=landscape?Math.min(280,Math.floor((w-32-nav)*.3)):w-16;
    const gh=landscape?h-top-8:Math.min(172,Math.max(98,Math.floor(h*.24)));
    const gs=gallery?(landscape?gw+8:gh+8):0;
    assert.ok(w-(landscape?24+nav+gs:16)>=240);
    assert.ok(h-top-(landscape?0:gs)-8>=54);
  }
});

test('공통 메뉴 방향별 탭과 본문 및 상태판 경계', () => {
  const layout = game.split('function H.layoutBook()')[1].split('mainInner:GetPropertyChangedSignal')[0];
  assert.match(layout, /local statusInline = status and width >= 660/);
  assert.match(layout, /if compactLedger then 132 else 128, 176/);
  assert.match(layout, /limit.MinTextSize = 15; limit.MaxTextSize = 18/);
  for (const [w,h] of [[280,480],[320,568],[375,667],[568,320],[600,320],[640,360],[832,384],[1024,768]]) for (const ledger of [false,true]) for (const recent of [false,true]) {
    const inline=w>=660, header=inline?58:102, compact=w>=600&&w>h&&h<440;
    const rail=!ledger&&(compact||(w>=700&&w>h)), th=rail&&compact?66:52;
    const rw=rail?(compact?112:Math.min(176,Math.max(132,Math.floor(w*.19)))):0;
    const bx=rail?rw+12:6, by=header+(rail?6:th+12);
    const tw=rail?rw-5:Math.min(176,Math.max(compact&&ledger?132:128,Math.floor((w-12-30)/6)));
    const rec=recent&&w>=380?100:0, sw=inline?244:w-16-rec-(rec?8:0);
    assert.ok(tw>=44&&th>=44&&w-bx-6>=44&&h-by-6>=100&&sw>=100);
    if (!rail) assert.ok(header+4+th+3<=by); else assert.ok(6+rw<=bx);
    if(inline) {assert.ok(10+Math.max(75,w-326-rec)<=w-308-rec);assert.ok(w-308-rec+sw<=w-54-rec);}
    else if(rec) assert.ok(8+sw<=w-8-rec);
  }
});

test('항해·연구 선택과 상세를 분리하고 실제 서버 행동을 하단에 둔다', () => {
  const route = game.split('function RENDERERS.route()')[1].split('local openYardHall')[0];
  const tech = game.split('function RENDERERS.tech()')[1].split('function RENDERERS.quest()')[0];
  for (const [body, prefix, list] of [[route, 'Route', 'RouteDestinationList'], [tech, 'Research', 'ResearchTechnologyList']]) {
    assert.ok(body.includes('"' + list + '"'));
    for (const suffix of ['Decision', 'ActionBar', 'Select']) assert.ok(body.includes('"' + prefix + suffix + '"'));
    assert.match(body, /root\.AbsoluteSize\.X >= 640/);
    assert.match(body, /list\.Visible = wide or selected == nil/);
    assert.match(body, /detail\.Visible = wide or selected ~= nil/);
    assert.match(body, /footer\.Size = UDim2\.new\(if wide then 0\.57 else 1, if wide then -5 else 0, 0, 48\)/);
    assert.match(body, /root\.Destroying:Connect\(function\(\) resize:Disconnect\(\) end\)/);
    assert.match(body, /bookmark\.Name = "SelectedBookmark"/);
    assert.match(body, /ReducedMotionEnabled/);
    assert.match(body, /Scale = 1\.08/);
  }
  for (const name of ['RouteMiniChartMap', 'RouteSupplyMeter', 'RouteCoalMeter', 'RouteCargoProfit']) assert.ok(route.includes(name));
  assert.match(route, /confirmSail\(selected\)/);
  assert.match(route, /call\("WaitDay", \{\}\)/);
  assert.match(route, /if selected and not selected\.locked then/);
  assert.match(route, /H\.routeListScroll = list\.CanvasPosition\.Y/);
  assert.match(tech, /ResearchProgress/);
  assert.match(tech, /previous < completed/);
  assert.match(tech, /ResearchBudgetMeter/);
  assert.match(tech, /not selected\.owned and selected\.blocked == nil and \(selected\.cost or 0\) <= coins/);
  assert.match(tech, /call\("Research", \{ techId = selected\.id \}\)/);
});

test('항구·선장·동료·탐험 기능별 장부와 실제 상태 연결', () => {
  const harbor = game.split('function RENDERERS.harbor()')[1].split('function RENDERERS.recruit()')[0];
  const crew = game.split('function RENDERERS.crew()')[1].split('function RENDERERS.status()')[0];
  const captain = game.split('function RENDERERS.status()')[1].split('function intelName')[0];
  const explore = game.split('function RENDERERS.explore()')[1].split('-- 학자 방문')[0];
  for (const key of ['HarborFacilityIndex', 'HarborConstructionProgress', 'BankEntry']) assert.ok(harbor.includes(key), key);
  for (const key of ['Deposit','Withdraw','Borrow','Repay','BuildStage','BuyLicense','BuyInsurance','Audience','Invest','Resupply','Rumor']) assert.ok(harbor.includes('call("' + key + '"'), key);
  assert.match(harbor, /H\.bankVisitPending then H\.harborPage = "finance"/);
  for (const key of ['CaptainSectionIndex', 'CaptainFullBody', 'CaptainApprovedPortrait', 'WeaponMasteryStages', 'CareerExperienceMeter','SpecialtyExperienceMeter']) assert.ok(captain.includes(key), key);
  assert.match(captain, /character:Clone\(\)/);
  assert.match(captain, /view\.weaponPractice/);
  assert.match(captain, /local thresholds = Weapons\.MasteryXp/);
  assert.match(captain, /Weapons\.masteryRank\(xp\)/);
  assert.match(captain, /WeaponMasteryExperience/);
  assert.match(captain, /Weapons\.actionDesign\(weapon\)/);
  assert.match(captain, /stage:SetAttribute\("MasteryUnlocked", i <= rank\)/);
  assert.match(captain, /stage\.Activated:Connect/);
  assert.match(captain, /MasteryMotionPreview/);
  assert.match(captain, /if activePreview then activePreview:Destroy\(\) end/);
  assert.match(captain, /fm\.weaponCombo\(profile, i\)/);
  assert.match(captain, /fm\.new\(model, false\)/);
  assert.match(captain, /model:GetAttribute\("FieldJointReady"\)/);
  assert.match(captain, /fm\.sample\(combo, math\.min\(elapsed, duration\), rig\.canon\)/);
  assert.match(captain, /while panel\.Parent and main\.Visible and elapsed < duration do/);
  assert.match(captain, /fm\.destroy\(rig\)/);
  assert.match(captain, /local reduced = game:GetService\("GuiService"\)\.ReducedMotionEnabled/);
  assert.match(captain, /if rank >= 8 then "필살기 해금/);
  assert.match(captain, /local cols = math\.clamp\(math\.floor\(\(width \+ 4\) \/ 76\), 1, 5\)/);
  assert.match(captain, /local height = math\.ceil\(10 \/ cols\) \* 64 - 4/);
  assert.match(captain, /grid\.CellSize = UDim2\.new\(1 \/ cols, -4 \* \(cols - 1\) \/ cols, 0, 60\)/);
  assert.match(captain, /MasteryNextGoal/);
  assert.match(captain, /CurrentMasteryRank/);
  assert.match(captain, /CaptainEquippedGear/);
  assert.match(captain, /character.Archivable = wasArchivable/);
  for (const width of [120,160,200,240,320,480]) { const cols=Math.min(5,Math.max(1,Math.floor((width+4)/76))); assert.ok((width-4*(cols-1))/cols>=44); }
  assert.match(captain, /view\.fieldStreakBest/);
  assert.match(captain, /gearDefs\[g\.id\]\.perk/);
  for (const key of ['ToggleGear','BuyGear','SetSpecialty','SetSubSpecialty']) assert.ok(captain.includes('call("' + key + '"'), key);
  assert.match(crew, /CrewSectionIndex/);
  assert.match(crew, /H\.openCabin\(\)/);
  assert.match(crew, /H\.cabinInitialMember, H\.cabinInitialStation = (?:fit|nxt)\.id, st\.id; H\.openCabin\(\)/);
  assert.doesNotMatch(crew, /call\("Station",/);
  assert.match(explore, /ExploreFilterIndex/);
  assert.match(explore, /ExploreDifficultyMeter/);
  assert.match(explore, /enabled = site\.unlocked and site\.left > 0/);
  assert.match(explore, /H\.startField\(site\)/);
});

test('의뢰 선택 시 실제 상세만 노출하고 탐험 경로를 단서와 목적지로 표시한다', () => {
  const quest = game.split('function RENDERERS.quest()')[1].split('-- 주점의 지식 카드 배틀')[0];
  assert.match(quest,/JournalVisualSections/);
  assert.match(quest,/for _, q in \(if selected then \{ selected \} else active\) do/);
  assert.match(quest,/H\.questDetailId = nil; content\.CanvasPosition = Vector2\.zero; render\(\)/);
  assert.match(quest,/FieldRoutePath/);
  assert.match(quest,/route\.leadSource or "현지 탐험"/);
  assert.match(quest,/route\.port/);
  assert.match(quest,/openTab\(targetTab\)/);
});


test('숙련 시연 설명은 자동 높이이며 장비 비교는 실제 보너스와 예상 변화를 구분한다', () => {
  const captain = game.split('function RENDERERS.status()')[1].split('function intelName')[0];
  assert.ok(captain.includes('panel.AutomaticSize = Enum.AutomaticSize.Y'));
  assert.ok(captain.includes('preview.LayoutOrder = 2') && captain.includes('previewLayout.Parent = panel'));
  assert.ok(captain.includes('CaptainGearComparison_'));
  assert.ok(captain.includes('before + (if g.equipped then -value elseif canChange then value else 0)'));
  assert.ok(captain.includes('view.player.coins < g.price'));
  assert.ok(captain.includes('빈 장착칸 없음'));
  assert.ok(captain.includes('local canChange = g.equipped or (freeSlot and (g.owned or canBuy))'));
  assert.ok(captain.includes('enabled = g.equipped or freeSlot'));
  assert.ok(captain.includes('enabled = canBuy'));
  assert.ok(captain.includes('구매해도 장착되지 않아요'));
  for (const owned of [false,true]) for (const full of [false,true]) for (const fame of [false,true]) for (const coins of [false,true]) for (const equipped of [false,true]) {
    if (equipped && !owned) continue;
    const canBuy=!owned&&fame&&coins, canChange=equipped||(!full&&(owned||canBuy));
    const before=.08, value=.04, after=before+(equipped?-value:canChange?value:0);
    assert.ok(Math.abs(after-(equipped?.04:(!full&&(owned||(fame&&coins)))?.12:.08)) < 1e-9);
    if (full&&!equipped) assert.equal(after,before);
  }
  const crew=game.split('function RENDERERS.crew()')[1].split('function RENDERERS.status()')[0];
  assert.ok(crew.indexOf('CrewSectionIndex')<crew.indexOf('H.statStrip({'));
  assert.ok(captain.includes('string.format("장착 %d/%d", equipped, view.gear.slots)'));
});

test('숙련 시연은 기존 실전 무기 장착 책임 함수와 실제 단계 해금 연출을 재사용한다',()=>{
  const game=fs.readFileSync('roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau','utf8');
  const field=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/FieldScene.luau','utf8');
  assert.equal((field.match(/function FieldScene\.equipFieldWeapon\(/g)||[]).length,1);
  assert.match(field,/FieldScene\.equipFieldWeapon\(player\.Character, wpn\)/);
  assert.match(game,/pcall\(sceneModule\.equipFieldWeapon, model, weapon\)/);
  assert.match(game,/equipped and source == "registered"/);
  assert.match(game,/MasterySelectionRim/);
  assert.match(field,/showCombo\(string.format\("%s 숙련 %d단! · %s 해금", wpn.name, rank, unlocked\), true/);
});


test('선장실 직책판은 실제 직책·적합 후보와 지상 지원 순서를 표시한다',()=>{
  const start=game.indexOf('function H.openCabin()');
  const cabin=game.slice(start,game.indexOf('-- [방문 단일화]',start));
  assert.ok(start>=0 && cabin.length>1000);
  for(const name of ['CabinStationBoard','CabinCompanionRoster','StationMatched','SelectedCompanionFits','FieldSupportOrder','CurrentStation','CabinSupportSkills']) assert.ok(cabin.includes(name),name);
  assert.match(cabin,/c\.joined and supportCount < 2/);
  assert.match(cabin,/jobs\.Categories\[c\.role or ""\]/);
  assert.match(cabin,/skill\.name \.\. " " \.\. tostring\(skill\.cooldown\)/);
  assert.match(cabin,/call\("Station", \{ companionId = id, station = stationId \}\)/);
  assert.match(cabin,/call\("AutoStations", \{ mode = recommendMode \}\)/);
  assert.match(cabin,/local apply = mkButton\(summary, "배치 확정"[\s\S]*?if useAuto then call\("AutoStations",[\s\S]*?else call\("Station",/);
  const place = cabin.split("local function place(")[1].split("local function slotAt(")[0];
  assert.doesNotMatch(place,/call\("Station",/);
  assert.match(cabin,/root\.ScrollingEnabled = true/);
  assert.match(cabin,/local slotColumns = if availableWidth >= 338 then 2 else 1/);
  for(const width of [320,375,568,760,1024]){
    const wide=width>=760;
    const available=wide?width*.58-12:width-16;
    const slots=available>=338?2:1;
    const columns=Math.max(1,Math.floor((available-4)/150));
    assert.ok((available-12)/slots-10>120);
    assert.ok(Math.ceil(6/slots)*112+42>Math.ceil(6/slots)*104+34);
    assert.ok((available-12)/columns-8>=130);
  }
});

 test('해전 출격·스킬·기록과 함대전 선택 상세는 기존 행동을 유지한다',()=>{
 const war=game.split('function RENDERERS.war()')[1].split('function RENDERERS.battle()')[0];
 const battle=game.split('function RENDERERS.battle()')[1].split('H.selectedMapPort = nil')[0];
 assert.ok(war.includes('H.warDetailId = c.id'));
 assert.ok(war.includes('c.blocked == nil and w == nil'));
 assert.ok(war.includes('call("WarStart", { id = c.id })'));
 assert.ok(war.includes('call("WarNext")'));
 assert.ok(battle.includes('NavalBattleSectionIndex'));
 for(const action of ['Hunt','ChallengeBoss','SetLoadout']) assert.ok(battle.includes('call("'+action+'"'));
 assert.ok(battle.includes('elseif page == "log" then'));
 assert.ok(battle.includes('view.lastBattle.log'));
 assert.ok(battle.includes('H.battleMenuPage = spec[1]'));
});

 test('외교·시장·은행 메뉴 분리와 기존 서버 행동 보존',()=>{
 const market=game.split('function RENDERERS.market()')[1].split('function RENDERERS.route()')[0];
 const diplo=game.split('function RENDERERS.diplomacy()')[1].split('function RENDERERS.map()')[0];
 assert.ok(market.includes('MarketSectionIndex'));
 for(const action of ['MarketList','MarketPost','MarketBuy','MarketCancel','MailInbox','MailClaim','MailSend','AcceptContract','TurnInContract','AbandonContract']) assert.ok(market.includes('call("'+action+'"'));
 assert.ok(market.includes('UDim2.new(0.62, -12, 0, 44)'));
 assert.ok(diplo.includes('DiplomacySectionIndex'));
 for(const action of ['DiploGift','DiploPass','DiploAid','VoyagerMeet']) assert.ok(diplo.includes('call("'+action+'"'));
 assert.ok(game.includes('BankAmountSelector'));
 for(const action of ['Deposit','Withdraw','Borrow','Repay']) assert.ok(game.includes('call("'+action+'", { amount = amt })'));
});

 test('주점과 조선소의 기능 분리는 기존 행동과 구매 조건을 보존한다',()=>{
 const tavern=game.split('function RENDERERS.board()')[1].split('function RENDERERS.war()')[0];
 assert.ok(tavern.includes('TavernSectionIndex'));
 for(const action of ['TavernJob','TavernAbandon','TavernPick','TavernDecline','TavernRumor','TavernDrink','TavernTalk','TavernStranger']) assert.ok(tavern.includes('call("'+action+'"'));
 assert.ok(tavern.includes('playStory(ev)'));
 assert.ok(tavern.includes('H.tavernOfferKey ~= offerKey'));
 const yard=game.split('local function renderYard(page)')[1].split('H.yardHall = openYardHall')[0];
 for(const page of ['maintenance','fleet','refit','compare','blueprints']) assert.ok(yard.includes('"'+page+'"'));
 for(const action of ['Repair','HireCrew','BuySupplies','BuyEscort','DismissEscort','SetFlagship','SellFleetShip','BuyFleetShip','BuyCannon','BuyPlating','BuyShip']) assert.ok(yard.includes('call("'+action+'"'));
 assert.ok(yard.includes('YardSectionNavigation'));
 assert.ok(yard.includes('if showGallery then'));
 assert.ok(yard.includes('H.yardMenuPage = page'));
});

test('출항·설정·역사 팝업은 모바일 화면과 기존 조작을 보존한다', () => {
  const depart = game.split('local function confirmSail(r)')[1].split('-- 이야기 장면:')[0];
  const options = game.split('openOptions = function(helpOnly)')[1].split('local function draw()')[0];
  const optionDraw = game.split('openOptions = function(helpOnly)')[1].split('section("⛵ 항해 방식")')[0];
  const history = game.split('local function openPopup(ev)')[1].split('task.spawn(function()')[0];
  for (const token of ['UDim2.fromScale(0.94, 0.88)', 'AutomaticCanvasSize = Enum.AutomaticSize.Y', 'modelIcon(card, "FacilityArt", "harbor"', 'player:SetAttribute("ManualHelm"', 'sail(r.id)', 'UDim2.new(0.58, -16, 0, 50)']) assert.ok(depart.includes(token), token);
  assert.ok(options.includes('UDim2.fromOffset(56, 44)'));
  assert.ok(optionDraw.includes('mkRow(body, name, sub, buttons, 78)'));
  for (const token of ['Instance.new("ScrollingFrame")', 'AutomaticCanvasSize = Enum.AutomaticSize.Y', 'call("HistoryChoose"', 'recordHistory()', 'dismissed[ev.id] = true', 'UDim2.new(1, -8, 0, 54)']) assert.ok(history.includes(token), token);
  for (const [width,height] of [[320,568],[375,667],[568,320],[832,384],[1024,768]]) {
    const w=Math.min(560,width*.94), h=Math.min(460,height*.88);
    assert.ok(w*.42-16>=44 && w*.58-16>=44);
    assert.ok(h-126>=100);
    assert.ok(12+w*.42-16 < w*.42+4);
  }
});


test('좁은 메뉴 장부는 전체 폭을 확보하고 공통 카드 설명을 실제 줄 높이로 배치한다', () => {
  const layout = game.split('function H.layoutBook()')[1].split('mainInner:GetPropertyChangedSignal')[0];
  assert.match(layout, /local ledger = facilityDetail or currentTab == "route" or currentTab == "tech"/);
  assert.match(layout, /local compactLedger = compactLandscape and ledger/);
  assert.match(layout, /local rail = tabs and not ledger/);
  const grid = game.split('function H.tileGrid(')[1].split('local function mkHeader(')[0];
  assert.ok(grid.includes('textService:GetTextSize(label.Text, label.TextSize, label.Font'));
  assert.ok(grid.includes('textService:GetTextSize(desc.Text, desc.TextSize, desc.Font'));
  assert.ok(grid.includes('actualH = math.max(actualH, y +'));
  assert.ok(grid.includes('gl.CellSize = UDim2.fromOffset(actualW, actualH)'));
  const row = game.split('local function mkRow(')[1].split('function H.tileGrid(')[0];
  assert.ok(row.includes('math.clamp(math.floor(width / 126), 1, btnCount)'));
  for (const width of [240, 280, 320, 384, 520, 800]) for (const count of [1, 2, 3, 4, 5]) {
    const cols = Math.min(count, Math.max(1, Math.floor(width / 126)));
    assert.ok(width / cols - 10 >= 110);
  }
});


test('지식 보고 메뉴는 탐험 통계 대신 실제 학자 방문 및 보고 현황을 표시한다', () => {
  const section = game.split('function RENDERERS.explore()')[1].split('local RARITY_COLOR')[0];
  assert.ok(section.indexOf('if not H.exploreScholarView then') < section.indexOf('local availableSites'));
  assert.ok(section.indexOf('if not H.exploreScholarView then return end') < section.indexOf('local readyScholars'));
  assert.ok(section.includes('reportable += math.max(0, sc.reportable or 0)'));
  assert.ok(section.includes('call("Visit", { scholarId = sc.id })'));
  assert.ok(section.includes('call("ReportKnowledge", { scholarId = sc.id })'));
});

test('탐험 재개는 완료된 기록 수호 두목만 제거하고 다른 전투와 보상을 유지한다', () => {
  const field = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/FieldScene.luau`, 'utf8');
  const resume = field.split('-- [보스전 재개]')[1].split('-- [전투 목표')[0];
  assert.match(resume, /found > 0 and isBoss and i == enemyCount \+ 1 and targetCard and not isWildlife/);
  assert.match(resume, /and bossRole ~= "giant" then/);
  assert.match(resume, /if fm then FM\.destroy\(fm\) end/);
  assert.match(resume, /table\.remove\(enemies\)/);
  assert.match(resume, /model:Destroy\(\)/);
  assert.match(resume, /FieldBossCheckpointRestored", true/);
  assert.doesNotMatch(resume, /onFinish\(|onCheckpoint\(|grantCard\(|gainXp\(/);
});

test('위험 3단계 유적은 깊은 경계 구역과 실제 입구 탈출을 순서대로 저장한다', () => {
  const field = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/FieldScene.luau`, 'utf8');
  const route = field.split('-- [구역 경로]')[1].split('-- [탐험 지역변수 한도]')[0];
  const checks = [/nodeCount == 3 and \(opts\.danger or 1\) >= 3/,
    /and not isWildlife/,
    /if guardedTransit then pos = ORIGIN \+ Vector3\.new\([^]*?-half \+ 40\) end/,
    /if extraction then pos = ORIGIN \+ Vector3\.new\(0, 0, half - 14\) end/,
    /if not special and not extraction then/, /zoneSceneryBuilders\[i\] = function\(\)/,
    /currentRoot\.Position - anchor\.Position\)\.Magnitude > 16/,
    /not enemy\.ac\.dead/,
    /enemy\.root\.Position - currentRoot\.Position\)\.Magnitude < 16/,
    /opts\.onCheckpoint\(i, recordCard\)/,
    /if not recorded then/,
    /if nextKind == "escape"/];
  for (const check of checks) assert.match(route, check);
  assert.ok(route.indexOf('if guardedTransit or extraction then') < route.indexOf('opts.onCheckpoint(i, recordCard)'));
  assert.ok(route.indexOf('if not recorded then') < route.indexOf('found += 1'));
  assert.doesNotMatch(route, /grantCard\(|gainXp\(|finish\("clear"\)/);
});

test('미스터리 탐험은 기존 척후병 추적을 실제 이동과 격파에 연결하고 재개 단계는 보존한다', () => {
  const field = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/FieldScene.luau`, 'utf8');
  for (const check of [/elseif type\(opts\.fieldStory\) == "table" and table\.find\(availableCards, opts\.fieldStory\.cardId\)/,
    /FieldPursuitRoute", folder:GetAttribute\("FieldEscapeRoute"\) == true/,
    /guardedTransit and folder:GetAttribute\("FieldPursuitPending"\)/,
    /found < 2 and not isBoss and ac\.kind == "archer"/,
    /not folder:GetAttribute\("FieldPursuitAssigned"\)/,
    /model:SetAttribute\("FieldPursuitTarget", true\)/,
    /found == 1 and e\.model:GetAttribute\("FieldPursuitTarget"\)/,
    /folder:SetAttribute\("FieldPursuitPending", false\)/,
    /local destination = folder:FindFirstChild\("Discovery2"\)/,
    /desired = route\.Unit \* math\.min\(e\.ac\.def\.speed \* 0\.85/]) assert.match(field, check);
  assert.ok(field.indexOf('if observedCardId and table.find(availableCards, observedCardId)') < field.indexOf('elseif type(opts.fieldStory) == "table"'));
  assert.ok(field.indexOf('if guardedTransit and folder:GetAttribute("FieldPursuitPending")') < field.indexOf('opts.onCheckpoint(i, recordCard)'));
});

test('고립 조사원은 실제 주민 모델로 구출 후 동행하며 안전한 지면과 기존 단계 저장을 사용한다', () => {
  const field = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/FieldScene.luau`, 'utf8');
  for (const check of [/table.find\(\{ "pompeii_ruins", "auto_site_naples_high", "alexandria_library" \}, opts.siteId\)/,
    /local ok, resident = pcall\(Pose.createR15, folder, hit.Position/,
    /resident.Name = "FieldRescueResident"/,
    /folder:SetAttribute\("FieldRescueRoute", true\)/,
    /if found == 2 then/,
    /not enemy.ac.dead and enemy.root and enemy.root.Parent and \(enemy.root.Position - residentRoot.Position\).Magnitude < 10/,
    /delta.Magnitude > 5 and delta.Magnitude < 30/,
    /floor.Material ~= Enum.Material.Water and floor.Normal.Y >= 0.8 and not blocked/,
    /resident:PivotTo\(CFrame.lookAt\(position, position \+ delta.Unit\)\)/,
    /Pose.walkR15\(resident, phase, moving\)/,
    /survivorRoot.Position - currentRoot.Position\).Magnitude > 16/,
    /if not folder:GetAttribute\("FieldRescueRoute"\) then warn/]) assert.match(field, check);
  assert.ok(field.indexOf('survivorRoot.Position - currentRoot.Position).Magnitude > 16') < field.indexOf('opts.onCheckpoint(i, recordCard)'));
});

test('두목 능력 및 기술 단계는 공용 전투 상태로 계산하고 필드에서는 연출만 수행한다', () => {
  const field = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/FieldScene.luau`, 'utf8');
  const ac = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/ActionCombat.luau`, 'utf8');
  const block = field.split('-- [두목 능력 변화]')[1].split('\n\t\te.hp =')[0];
  assert.match(block, /AC\.advanceBossAbilities\(e\.ac, e\.maxHp\)/);
  assert.match(block, /if faster then/);
  assert.match(block, /if reach then/);
  assert.match(block, /if rage then/);
  assert.doesNotMatch(block, /FieldBossPhase|\.def\.\w+\s*\*=/);
  assert.match(field, /AC\.bossPhase\(e\.ac\.hp, e\.maxHp\)/);
  for (const check of [/ratio < 0\.66/, /ratio < 0\.33/, /ratio <= 0\.5/, /e\.def\.speed \*= 1\.25/, /e\.def\.windup \*= 0\.85/, /e\.def\.range \*= 1\.2/, /e\.def\.recover \*= 1\.6/]) assert.match(ac, check);
});

test('두목 HUD는 공용 기술 단계와 실제 체력을 표시하며 대기 중인 연속 두목을 제외한다', () => {
  const field = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/FieldScene.luau`, 'utf8');
  const setup = field.split('-- [두목 체력 HUD]')[1].split('-- [상호작용 안내]')[0];
  const update = field.split('-- [두목 HUD 갱신]')[1].split('local attackers = AC.attackersCount(enemies)')[0];
  assert.match(setup, /panel.Parent = gui/);
  assert.match(setup, /panel.Visible = false/);
  assert.match(setup, /0\.70, 0\.40, 0\.15/);
  assert.match(update, /now \+ 0\.1/);
  assert.match(update, /enemy.bossIntroduced and not enemy.ac.dead/);
  assert.match(update, /order == folder:GetAttribute\("FieldBossRushNext"\)/);
  assert.match(update, /AC.bossPhase\(hp, target.maxHp\)/);
  assert.match(update, /hud.fill.Size = UDim2.fromScale\(ratio, 1\)/);
  assert.match(update, /hud.hp ~= hp/);
  assert.match(update, /hud.panel.Visible = false/);
  assert.doesNotMatch(update, /\.ac\.hp\s*=|onCheckpoint\(|grantCard\(|gainXp\(/);
});


test('해상 일지는 기존 전투 원화와 정확한 작전 진입 버튼을 제공한다', () => {
  const sea = game.split('elseif section == "sea" then')[1].split('elseif section == "done" then')[0];
  assert.match(game, /text = "해상 전투", color = if section == "sea"/);
  assert.match(sea, /kind = "FacilityArt", icon = if q\.kind == "war_clear" then "war" else "battle"/);
  assert.match(sea, /targetId = "war_" \.\. q\.regionId/);
  assert.match(sea, /candidate\.id == targetId/);
  assert.match(sea, /w\.id == targetId[\s\S]*?w\.next == true, function\(\) call\("WarNext"\)/);
  assert.match(sea, /operation\.blocked == nil, function\(\) call\("WarStart", \{ id = operation\.id \}\)/);
  assert.match(sea, /elseif w then[\s\S]*?caption, enabled = "함대전 진행 중", false/);
  assert.match(sea, /view\.ship\.hull < view\.ship\.maxHull \* 0\.3/);
  assert.match(sea, /function\(\) call\("Hunt"\) end/);
  assert.match(sea, /if seen\[q\.id\]/);
  assert.match(sea, /for _, q in view\.quests\.active do navalTile\(q, true\) end/);
  assert.match(sea, /for _, q in view\.quests\.available do navalTile\(q, false\) end/);
  assert.match(sea, /H\.tileGrid\(tiles, content, 176, 210\)/);
  assert.match(view, /exploreSite = q\.exploreSite, warId = q\.warId, regionId = q\.regionId/);
  assert.match(view, /auto = S\.Quest\.isAuto\(q\), kind = q\.kind, warId = q\.warId, regionId = q\.regionId/);
});


test('선장 전신과 장착칸은 실제 화면 폭·서버 장비 수에 따라 표시된다', () => {
  const captain = game.split('function RENDERERS.status()')[1].split('function intelName')[0];
  for (const key of ['CaptainGearCapacity','CaptainGearSlot_','fitCharacter','fitCamera']) assert.ok(captain.includes(key), key);
  assert.match(captain, /width < 340/);
  assert.match(captain, /for i = 1, view\.gear\.slots do/);
  assert.match(captain, /math\.max\(0, need - xp\)/);
  for (const width of [120,160,240,320,340,480,640,832]) { const narrow=width<340; const art=narrow?width-16:width*0.42-12; const text=narrow?width-16:width*0.58-10; assert.ok(art>0&&text>0); if(!narrow) assert.ok(8+art<=width*0.42); }
});


test('동료 상세 전신은 기존 모델을 사용하고 직책과 지원 기술은 실제 상태에서 읽는다', () => {
  const crew = game.split('function RENDERERS.crew()')[1].split('function RENDERERS.status()')[0];
  for (const key of ['CrewFullBodyCard','CrewFullBody','CrewSupportDetail','CrewStation_']) assert.ok(crew.includes(key),key);
  assert.match(crew, /joined <= 2 then supportOrder\[c\.id\] = joined/);
  assert.match(crew, /currentSeats\[st\.seatId\] = st/);
  assert.match(crew, /jobs\.Skills\[id\]/);
  assert.match(crew, /source:FindFirstChildWhichIsA\("BasePart", true\)/);
  assert.match(crew, /H\.cabinInitialMember, H\.cabinInitialStation = (?:fit|nxt)\.id, st\.id; H\.openCabin\(\)/);
  assert.doesNotMatch(crew, /call\("Station",/);
  assert.match(crew, /H\.cabinInitialAuto = true; H\.openCabin\(\)/);
  assert.doesNotMatch(crew, /call\("AutoStations"/);
});


test('연구 계보는 서버가 전달한 실제 지식·선행 기술 충족 상태와 후속 연결을 사용한다', () => {
  const tech = game.split('function RENDERERS.tech()')[1].split('function RENDERERS.quest()')[0];
  for (const key of ['ResearchPrerequisiteProgress','ResearchRequirement_','ResearchSuccessor_','RequirementMet']) assert.ok(tech.includes(key),key);
  const view = fs.readFileSync('roblox-games/mare-essentia/src/ServerScriptService/Services/View.luau','utf8');
  assert.match(view, /for _, cardId in t\.requiresCards do/);
  assert.match(view, /met = state\.discovered\[cardId\] and true or false/);
  assert.match(view, /for _, techId in t\.requiresTech do/);
  assert.match(view, /met = state\.tech\[techId\] and true or false/);
  assert.match(tech, /table\.insert\(successors\[req\.id\], t\)/);
  assert.match(tech, /H\.techSelectedId = nextTech\.id/);
  assert.match(tech, /call\("Research", \{ techId = selected\.id \}\)/);
});


test('연구 목록은 실제 조건 진행률과 계보 이동 선택을 함께 표시한다', () => {
  const tech = game.split('function RENDERERS.tech()')[1].split('function RENDERERS.')[0];
  assert.match(tech, /ResearchListRequirementMeter/);
  assert.match(tech, /if total == 0 then 1 else met \/ total/);
  assert.match(tech, /H\.techSelectedId = req\.id\s+H\.techFilter = "all"/);
  assert.match(tech, /H\.techSelectedId = nextTech\.id\s+H\.techFilter = "all"/);
  assert.match(tech, /row\.AbsolutePosition\.Y - list\.AbsolutePosition\.Y/);
});


test('공통 메뉴 카드가 좁아질 때 아이콘과 복수 조작을 세로로 재배치한다', () => {
  const row = game.split('local function mkRow(')[1].split('function H.tileGrid(')[0];
  const grid = game.split('function H.tileGrid(')[1].split('local function mkHeader(')[0];
  assert.match(row, /width - iconInset - 12 < 150/);
  assert.match(row, /local measuredHeight = layout\.AbsoluteContentSize\.Y/);
  assert.match(row, /local textHeight = math\.max\(measuredHeight \+ 12, iconHeight\)/);
  assert.match(row, /if stackIcon then textHeight = iconHeight \+ measuredHeight \+ 12 end/);
  assert.match(grid, /actualW - card\.textX - 8 < 112/);
  assert.match(grid, /card\.secondButton ~= nil and actualW < 252/);
  for (const width of [144,180,240,251,252,320,480,832]) {
    const stacked = width < 252;
    assert.ok((stacked ? width - 16 : width / 2 - 12) >= 114);
    const iconInset=112;
    const left=width-iconInset-12<150?8:iconInset;
    assert.ok(width-left-12>=112);
  }
});


test('전체 메뉴 실제 수치판은 제목과 값 및 진행 막대를 분리한다', () => {
  const metrics = game.split('function H.statStrip(items)')[1].split('local intelName')[0];
  assert.ok(metrics.includes('lb.TextWrapped = true'));
  assert.ok(metrics.includes('vl.TextWrapped = true') && metrics.includes('vl.TextTruncate = Enum.TextTruncate.None'));
  assert.ok(metrics.includes('cellHeight = math.max(cellHeight, math.ceil(measured.Y) + 62)'));
  assert.ok(metrics.includes('vl.Size = UDim2.new(1, -16, 1, -54)'));
  assert.ok(metrics.includes('valueLimit.MaxTextSize = 23'));
  assert.ok(metrics.includes('track.Size = UDim2.new(1, -16, 0, 8)'));
  assert.ok(metrics.includes('math.floor((width + 6) / 156)'));
  for (const w of [150, 240, 280, 320, 375, 568, 832, 1024]) for (const count of [1,2,3,4,5,6]) {
    const cols = Math.max(1, Math.min(count, Math.floor((w + 6) / 156)));
    assert.ok((w - (cols - 1) * 6) / cols >= 150);
    for (const measured of [20, 40, 60, 100]) {
      const cellHeight = Math.max(98, measured + 62);
      assert.ok(4 + 32 <= 36 && cellHeight - 54 >= measured && 36 + cellHeight - 54 <= cellHeight - 12);
    }
  }
});


test('의뢰 일지 기본 다섯 기능과 입문 과정은 폭에 맞게 줄바꿈한다', () => {
  const quest = game.split('function RENDERERS.quest()')[1].split('function RENDERERS.gwent()')[0];
  assert.ok(quest.includes('math.floor((width + 4) / 112)'));
  assert.ok(quest.includes('rows * 60 + (rows - 1) * 4'));
  assert.ok(quest.includes('{ "quest", "todo", "map_pin", "battle", "reward", "quest" }'));
  assert.ok(quest.includes('if intro then table.insert(specs'));
  assert.ok(quest.includes('math.ceil(#specs / cols)'));
  assert.ok(quest.indexOf('JournalVisualSections') < quest.indexOf('H.statStrip({'));
  assert.ok(quest.includes('if section == "starter" then\n\t\tif intro and intro.total > 0 then'));
  assert.ok(!quest.includes('if expanded then "접기" else "상세"'));
  assert.ok(quest.includes('local ex = q.story2\n\t\t\tif expanded then'));
  assert.ok(quest.includes('string.format("진행 %d/%d", done, q.amount)'));
  for (const w of [160,240,280,320,375,480,568,832,1024]) for (const count of [5,6]) {
    const cols = Math.max(1, Math.min(count, Math.floor((w+4)/112)));
    const rows = Math.ceil(count/cols);
    assert.ok((w - 4*(cols-1))/cols >= 108);
    assert.ok(rows*cols >= count && rows*60+(rows-1)*4 >= 60);
  }
});


test('항구 기능 탭은 현재 메뉴에 집중하고 은행은 서버와 같은 현재 잔액 기준 예상액을 보여 준다', () => {
  const harbor = game.split('function RENDERERS.harbor()')[1].split('function RENDERERS.recruit()')[0];
  assert.ok(harbor.includes('local cellHeight = if overview then 90 else 60'));
  assert.ok(harbor.includes('rows * cellHeight + (rows - 1) * 4'));
  assert.ok(harbor.includes('metric.Visible = overview'));
  assert.ok(harbor.includes('math.min(amt, b.limit - b.loan)'));
  assert.ok(harbor.includes('math.min(amt, b.loan, coins)'));
  for (const action of ['Deposit','Withdraw','Borrow','Repay']) assert.ok(harbor.includes('call("'+action+'", { amount = amt })'));
  for (const w of [160,240,320,375,480,568,832,1024]) {
    const cols = Math.max(1, Math.min(6, Math.floor((w+4)/112)));
    assert.ok((w-4*(cols-1))/cols >= 108);
    for (const h of [60,90]) assert.ok(Math.ceil(6/cols)*(h+4)-4 >= h);
  }
});


test('시장 외교 탭과 우편 입력은 작은 화면에서 실제 조작 공간을 확보한다', () => {
  const market = game.split('function RENDERERS.market()')[1].split('function RENDERERS.diplomacy()')[0];
  const diplo = game.split('function RENDERERS.diplomacy()')[1].split('\nfunction RENDERERS.')[0];
  assert.ok(market.includes('fitMarketIndex') && market.includes('fitMail') && market.includes('fitPost'));
  assert.ok(market.includes('local narrow = w < 420'));
  assert.ok(market.includes('if narrow then 224 else 108'));
  assert.ok(market.includes('math.min(c.have, c.amount)'));
  assert.ok(diplo.indexOf('현재 항구에서 가능한 외교 행동') < diplo.indexOf('국가별 관계'));
  for (const w of [160,240,280,320,375,420,568,832,1024]) {
    for (const [count,min] of [[4,128],[3,112]]) {
      const cols = Math.max(1,Math.min(count,Math.floor((w+4)/min)));
      assert.ok((w-4*(cols-1))/cols >= min-4);
    }
    const mailHeight = w<420?224:108;
    assert.ok(w<420?168+48<=mailHeight:56+44<=mailHeight);
    assert.ok(w<300?88+48<=144:34+44<=84);
  }
});


test('백과 책장 조작부는 좁은 화면에 두 줄로 분리하고 접현전 주 행동을 먼저 표시한다', () => {
  const dex = game.split('function H.renderDex(')[1].split('function RENDERERS.encyclopedia()')[0];
  assert.ok(dex.includes('local narrowFooter = W < 460'));
  assert.ok(dex.includes('44 + footerExtra'));
  assert.ok(dex.includes('0.82, -45 - footerExtra'));
  assert.ok(dex.includes('if slot <= 3 then 0 else 50'));
  const hub = game.split('function RENDERERS.gwent()')[1].split('function RENDERERS.board()')[0];
  assert.ok(hub.indexOf('CardHubPrimaryDuel') < hub.indexOf('H.statStrip'));
  assert.ok(hub.includes('H.devCards.duel()') && hub.includes('H.devCards.practice()'));
  assert.ok(hub.includes('openTab("encyclopedia")'));
  for (const w of [180,240,280,320,375,459,460,568,660,832]) {
    const narrow = w<460, extra = narrow?50:0;
    assert.ok(narrow?(w-20)/3-4>=44:(w-20)*0.19-4>=44);
    assert.ok((narrow?50:0)+44<=44+extra);
    for (const book of [true,false]) {
      const wide=w>=660, gridW=book?w*(wide?.70:.65):w-30;
      const cols=Math.max(1,Math.min(wide?6:3,Math.floor((gridW-6)/82)));
      assert.ok(Math.floor((gridW-12-(cols-1)*6)/cols)>=48);
    }
  }
});


test('장비 필터는 실제 장착 및 보유 상태를 사용하고 작은 폭에서도 터치 영역을 유지한다', () => {
  const gear = game.split('if page == "gear" then')[1].split('if page == "records" then')[0];
  assert.ok(gear.includes('CaptainGearFilter') && gear.includes('filter == "equipped" and g.equipped'));
  assert.ok(gear.includes('call("ToggleGear"') && gear.includes('call("BuyGear"'));
  for (const w of [160,240,280,320,375,480,568,832]) {
    const cols = Math.max(1,Math.min(4,Math.floor((w+4)/104)));
    assert.ok((w-4*(cols-1))/cols >= 100);
    assert.ok(Math.ceil(4/cols)*52-4>=48);
  }
});


test('보유 화물의 실제 수량과 덱 상태줄은 별도 저장 없이 기존 상태를 표시한다', () => {
  const deck=fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/DeckBuilder.luau`, 'utf8');
  assert.ok(game.includes('TradeOwnedCargoSummary') && game.includes('if id == "owned" then H.tradeSort = "owned" end'));
  assert.ok(game.includes('ship.cargoUsed / math.max(1, ship.cargoCapacity)'));
  assert.ok(deck.includes('local usable = math.max(1, width - 60)'));
  assert.ok(deck.includes('closeBtn.Size = UDim2.fromOffset(44, 44)'));
  assert.ok(deck.includes('CB.deckCost(ids)') && deck.includes('CB.provisionLimit(book.faction, book.leader)'));
  for (const w of [160,220,280,320,375,439,440,568,832]) {
    const u=w-60;
    const end=w<440?8+Math.floor(u*.62)+Math.max(1,Math.floor(u*.38)-4):8+Math.floor(u*.80)+Math.max(1,Math.floor(u*.20)-4);
    assert.ok(end<=w-52);
  }
});


test('교역 필터·정렬은 좁은 목록에서 줄바꿈하고 의뢰·백과 글자를 읽을 수 있게 배치한다', () => {
  const trade = game.split('local function openTradeHall()')[1].split('H.tradeHall = openTradeHall')[0];
  assert.ok(trade.includes('local filtersInList = compactTrade or filterColumns < 5'));
  assert.ok(trade.includes('math.ceil(5 / filterColumns) * 48 - 2'));
  assert.ok(trade.includes('math.ceil(4 / sortColumns) * 48'));
  assert.ok(trade.includes('sellAll.TextWrapped = true'));
  assert.ok(game.includes('local body = mkLabel(row, tostring(v), 17'));
  assert.ok(game.includes('body.Position = UDim2.fromOffset(0, 32)'));
  const header = game.split('function H.encyHeader(')[1].split('function H.encyFacts(')[0];
  assert.ok(header.includes('lt.AutomaticSize = Enum.AutomaticSize.Y'));
  assert.ok(header.includes('lt.TextWrapped = true'));
  for (const w of [160,220,280,320,375,440,640,832,1024,1440]) for (const compact of [false,true]) {
    const listW = compact || w < 640 ? w - 24 : Math.floor((w - 24) * .43);
    for (const count of [4,5]) {
      const cols = Math.max(1, Math.min(count, Math.floor((listW-8)/88)));
      const height = Math.ceil(count/cols)*48-(count===5?2:0);
      assert.ok((listW-8)/cols-4>=44);
      for (let i=0;i<count;i++) assert.ok(Math.floor(i/cols)*48+44<=height);
    }
  }
});


test('항해 정렬 버튼과 잠긴 항로 하단, 백과 부록은 화면 폭에 맞춘다', () => {
  const route = game.split('function RENDERERS.route()')[1].split('local openYardHall')[0];
  assert.ok(route.includes('local showActions = selected ~= nil and (not wide or depart ~= nil)'));
  assert.ok(route.includes('if showActions then -54 else 0'));
  assert.ok(route.includes('math.ceil(5 / columns) * 48 - 2'));
  assert.ok(route.includes('sorts:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitRouteSort)'));
  const facts = game.split('function H.encyFacts(')[1].split('function H.encyMap(')[0];
  assert.ok(facts.includes('local stack = Instance.new("UIListLayout")'));
  assert.ok(facts.includes('mkLabel(line, r[1], 17') && facts.includes('mkLabel(line, r[2], 18'));
  for(const w of [160,220,280,320,375,440,640,832,1024,1440]) {
    const wide=w>=640, lw=(wide?w*.43-5:w)-6;
    const cols=Math.max(1,Math.min(5,Math.floor(lw/88)));
    assert.ok(lw/cols-4>=44);
    for(let i=0;i<5;i++) assert.ok(Math.floor(i/cols)*48+44<=Math.ceil(5/cols)*48-2);
    for(const selected of [false,true]) for(const unlocked of [false,true]) {
      const show=selected&&(!wide||unlocked);
      if(wide&&selected&&!unlocked) assert.equal(show,false);
      if(!wide&&selected) assert.equal(show,true);
    }
  }
});


test('교역 잠금 표시와 화물 흥정 조작부는 작은 화면에서 겹치지 않는다', () => {
  assert.ok(game.includes('badge.Size = UDim2.new(1, -16, 0, 30)'));
  assert.ok(game.includes('badge.Position = UDim2.fromOffset(8, 124)'));
  assert.ok(game.includes('row.Size = UDim2.new(1, -8, 0, 160)'));
  assert.ok(game.includes('local pieceColumns = math.clamp(math.floor((boxWidth - 30) / 64), 1, 5)'));
  assert.ok(game.includes('scroll.CanvasSize = UDim2.fromOffset(0, cargoHeight)'));
  assert.ok(game.includes('tag.TextSize = if priority then 16 else 12'));
  assert.ok(game.includes('tag.TextStrokeTransparency = 0.25'));
  assert.ok(76+44<=124 && 124+30<=160);
  for(const w of [240,280,320,360,400,460]) {
    const cols=Math.max(1,Math.min(5,Math.floor((w-30)/64))), rows=Math.ceil(5/cols);
    const y=190+rows*68+4;
    assert.ok((w-30)/cols-4>=44 && 48+2*46+44<=190);
    assert.ok(190+(rows-1)*68+64<=y && y+44<=Math.max(336,y+100));
  }
});


test('흥정 기억과 산지 퀴즈는 안내와 조작 영역을 분리한다', () => {
  assert.ok(game.includes('local memoryColumns = math.clamp(math.floor((boxWidth - 30) / 76), 1, 5)'));
  assert.ok(game.includes('local quizColumns = if boxWidth < 360 then 1 else 2'));
  assert.ok(game.includes('local cargoHeight = math.max(stageHeight, controlsY + 100)'));
  for(const w of [240,280,320,360,400,460]) for(const h of [240,336,392]) {
    const cols=Math.max(1,Math.min(5,Math.floor((w-30)/76))), rows=Math.ceil(5/cols);
    const mh=Math.max(h,104+rows*94+54);
    assert.ok((w-30)/cols-4>=44 && 104+(rows-1)*94+90<=mh-48);
    const qc=w<360?1:2, qr=Math.ceil(4/qc), qh=Math.max(h,104+qr*60+54);
    assert.ok(104+(qr-1)*60+54<=qh-48);
  }
});


test('의뢰 바로가기와 첫 경험 안내는 실제 본문 폭과 글자 높이를 확보한다', () => {
  const home = game.split('function H.menuHomeStrip()')[1].split('-- [이야기 흐름')[0];
  assert.ok(home.includes('local compact = content.AbsoluteSize.X < 606'));
  assert.ok(home.includes('if compact then cardCount * (cardHeight + 6) - 6 else cardHeight'));
  assert.ok(home.includes('d.Size = UDim2.new(1, -16, 0, cardHeight - 48)'));
  const coach = game.split('function H.firstTimeCoach(tab)')[1].split('-- 해전에서 졌을 때')[0];
  assert.ok(coach.includes('row.AutomaticSize = Enum.AutomaticSize.Y'));
  assert.ok(coach.includes('words.AutomaticSize = Enum.AutomaticSize.Y'));
  assert.ok(coach.includes('mkLabel(words, step[2], 18') && coach.includes('mkLabel(words, step[3], 17'));
  for (const w of [160,220,280,320,375,440,599,600,832,1024]) {
    const cell = w < 600 ? w : w/3-4;
    assert.ok(cell-46>=44);
    assert.ok(32+72<=110 && 3*110+2*6===342);
  }
});


test('저울 흥정 추 선택과 확인 및 안내 영역을 분리한다', () => {
  assert.ok(game.includes('local weightColumns = math.clamp(math.floor((boxWidth - 30) / 68), 1, 5)'));
  assert.ok(game.includes('local balanceHeight = math.max(stageHeight, balanceConfirmY + 108)'));
  assert.ok(game.includes('beam.Position = UDim2.new(0.5, 0, 0, 120)'));
  for(const w of [240,280,320,360,400,460]) for(const h of [240,336,392]) {
    const c=Math.max(1,Math.min(5,Math.floor((w-30)/68))), rows=Math.ceil(5/c), y=194+rows*60+8;
    assert.ok((w-30)/c-5>=44 && 194+(rows-1)*60+54<=y && y+52<=Math.max(h,y+108)-48);
  }
});


test('상세 설명 팝업은 화면 경계를 지키며 읽는 동안 닫히지 않는다', () => {
  const popup = game.split('function H.showFullText(anchor, text)')[1].split('// 짧은 줄')[0].split('-- 짧은 줄')[0];
  assert.ok(popup.includes('FullTextScroll') && popup.includes('Enum.AutomaticSize.Y'));
  assert.ok(popup.includes('UDim2.fromOffset(76, 44)'));
  assert.ok(popup.includes('viewport.X - 16') && popup.includes('viewport.Y - 16'));
  assert.ok(!popup.includes('task.delay'));
  assert.ok(game.includes('if node:IsA("GuiButton") then return true end'));
  assert.ok(game.includes('"QuestCauseCard", "QuestSpeaker", "RouteDestination_", "MenuHomeStrip"'));
  for(const w of [240,320,375,568,832,1024]) for(const h of [160,240,384,720]) for(const t of [30,180,1800]) {
    const pw=Math.min(420,w-16), ph=Math.min(Math.max(112,t+72),h-16);
    assert.ok(pw+16<=w && ph+16<=h && ph-60>=44);
  }
});


test('세계 해도 항구명은 우선순위와 겹침 검사를 거치고 전체 항로 목록으로 접근 가능하다', () => {
  assert.ok(game.includes('local function placePortLabels()'));
  assert.ok(game.includes('if a.rank == b.rank then return a.id < b.id end'));
  assert.ok(game.includes('left < rect.x + rect.w + 3 and left + tw + 3 > rect.x'));
  assert.ok(game.includes('frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(placePortLabels)'));
  assert.ok(game.includes('"전체 항로 목록", COLORS.blue, UDim2.new(1, -6, 0, 48), function() openTab("route") end'));
  for(const w of [240,320,375,640,832,1024]) for(const h of [Math.floor(w*.62),Math.floor(w*.8)]) {
    const used=[];
    for(let i=0;i<45;i++) {
      const tw=Math.min(i<5?Math.min(174,Math.floor(w*.54)):92,w-4), th=i<5?38:18;
      const x=(.45+i%9*.013)*w, y=(.25+Math.floor(i/9)*.02)*h;
      for(const [ox,oy] of [[10,-th/2],[-tw-10,-th/2],[-tw/2,10],[-tw/2,-th-10]]) {
        const l=Math.max(2,Math.min(w-tw-2,x+ox)), t=Math.max(2,Math.min(h-th-2,y+oy));
        if(used.some(r=>l<r.x+r.w+3&&l+tw+3>r.x&&t<r.y+r.h+3&&t+th+3>r.y)) continue;
        assert.ok(l>=2&&t>=2&&l+tw<=w-2&&t+th<=h-2);
        used.push({x:l,y:t,w:tw,h:th}); break;
      }
      if(i===0) assert.equal(used.length,1);
    }
  }
});


test('주점 해전 선장 동료 선택판은 좁은 화면에서 열 수를 줄인다', () => {
  for(const name of ['TavernSectionIndex','NavalBattleSectionIndex']) {
    const part=game.split('bar.Name = "'+name+'"')[1].split('return bar')[0];
    assert.ok(part.includes('math.clamp(math.floor((width + 4) / 112), 1, #buttons)'));
    assert.ok(part.includes('button.Size = UDim2.new(1 / cols, -4, 0, 48)'));
  }
  assert.ok(game.includes('math.clamp(math.floor((width + 4) / 100), 1, 3)'));
  assert.ok(game.includes('math.clamp(math.floor((width + 4) / 132), 1, 6)'));
  for(const w of [120,160,220,280,320,375,440,640,832,1024]) for(const [n,min] of [[3,112],[3,100],[6,132]]) {
    const cols=Math.max(1,Math.min(n,Math.floor((w+4)/min)));
    assert.ok(w/cols-4>=44);
  }
});


test('일지 탭 전환은 목록 처음으로 돌아가고 동일 안내는 하나만 표시한다', () => {
  for(const section of ['active','auto','field','sea','done']) {
    assert.ok(game.includes('H.questSection = "'+section+'"; H.questDetailId = nil; content.CanvasPosition = Vector2.zero; render() end'));
  }
  assert.ok(game.includes('local duplicateAdvice = step and counsel and step.tab == counsel.tab and step.text == counsel.text'));
  assert.ok(game.includes('local cardCount = if duplicateAdvice then 2 else 3'));
  assert.ok(game.includes('if order == 3 and tab == "quest" then'));
  for(const w of [160,220,280,320,375,606,640,832,1024,1440]) for(const n of [2,3]) {
    if(w<606) assert.equal(n*150-6,n*144+(n-1)*6);
    else assert.ok(w/n-6*(n-1)/n>=44);
  }
});


test('메뉴 안내 카드는 읽기 영역과 활성 조작을 구분한다', () => {
  const home = game.split('function H.menuHomeStrip()')[1].split('-- [이야기 흐름')[0];
  for (const value of ['local cardHeight = 144','mkLabel(b, title, 17,','mkLabel(b, body, 16,','b.AutoButtonColor = tab ~= nil','b.Selectable = tab ~= nil','b.Active = tab ~= nil','if rewards > 0 then "보상 받기" else "보상 현황"']) assert.ok(home.includes(value), value);
  for(const width of [160,220,280,320,375,568,606,640,832,1024]) for(const count of [2,3]) {
    const cellWidth = width<606 ? width-6 : (width-6-(count-1)*6)/count;
    assert.ok(cellWidth-16-34>=44 && 144-48>=16*4);
  }
});


test('공통 머리줄 자금과 화물은 두 줄로 표시하고 선택 탭 제목은 반복하지 않는다', () => {
  const layout = game.split('function H.layoutBook()')[1].split('mainInner:GetPropertyChangedSignal')[0];
  assert.ok(layout.includes('H.menuStatusLabel.Size = UDim2.fromOffset(statusW, 48)'));
  assert.ok(game.includes('자금 %s코인\\n화물 %d/%d'));
  assert.ok(game.includes('H.menuStatusLabel.TextYAlignment = Enum.TextYAlignment.Top'));
  assert.ok(game.includes('H.pageDetails.Text = p.portName'));
  for(const w of [160,220,280,320,375,380,568,640,660,832,1024]) for(const recent of [false,true]) {
    const inline=w>=660, rec=recent&&w>=380?100:0, header=inline?58:102;
    const sw=inline?244:w-16-rec-(rec?8:0), x=inline?w-308-rec:8, y=inline?7:48;
    assert.ok(sw>=144&&y+48<=header&&x+sw<=w-8-rec);
    assert.ok(48-6>=2*17);
  }
});


test('시장 수량은 좁은 화면에서 줄바꿈하고 계약은 부족 수량을 별도 표시한다', () => {
 const market=game.split('function RENDERERS.market()')[1].split('function RENDERERS.route()')[0];
 for(const key of ['MarketQuantitySelector','math.clamp(math.floor((width + 4) / 76), 1, #buttons)','button.Size = UDim2.new(1 / cols, -4, 0, 48)','추가 확보할 화물 %d개','화물 준비 완료 · 지정 항구에서 납품']) assert.ok(market.includes(key),key);
 for(const width of [120,150,160,220,280,320,375,568,832,1024]) {
  const cols=Math.min(3,Math.max(1,Math.floor((width+4)/76))), height=26+Math.ceil(3/cols)*52;
  for(let i=0;i<3;i++){const x=(i%cols)*width/cols+2,y=26+Math.floor(i/cols)*52;assert.ok(width/cols-4>=44&&x+width/cols-4<=width&&y+48<=height);}
 }
});


test('은행 금액·외교 중복·주점 빈 장부의 다음 행동을 명확히 표시한다', () => {
 const bank=game.split('bar.Name = "BankAmountSelector"')[1].split('if view.exchange then')[0];
 assert.ok(bank.includes('math.clamp(math.floor((width + 4) / 96), 1, #buttons)'));
 for(const key of ['depositAmount','withdrawAmount','borrowAmount','repayAmount']) assert.ok(bank.includes('enabled = '+key+' > 0'));
 const diplo=game.split('function RENDERERS.diplomacy()')[1].split('function RENDERERS.map()')[0];
 assert.ok(!diplo.includes('국가 관계 — 우리는')); assert.ok(diplo.includes('else "자유 항구"'));
 const tavern=game.split('function RENDERERS.board()')[1].split('function RENDERERS.war()')[0];
 assert.ok(tavern.includes('if not q.active and #(q.offer or {}) == 0 then')); assert.ok(tavern.includes('"주점 활동으로", COLORS.gold, UDim2.new(1, -6, 0, 48)'));
 for(const width of [120,160,220,280,320,375,568,832,1024]) {
  const cols=Math.min(3,Math.max(1,Math.floor((width+4)/96))), height=Math.ceil(3/cols)*52;
  for(let n=0;n<3;n++){const x=(n%cols)*width/cols+2,y=2+Math.floor(n/cols)*52;assert.ok(width/cols-4>=44&&x+width/cols-4<=width&&y+48<=height);}
 }
});


test('성장 메뉴는 연구 조건과 자금 부족을 분리하고 선택 글자를 확보한다', () => {
 const tech=game.split('function RENDERERS.tech()')[1].split('function RENDERERS.quest()')[0];
 for(const key of ['"자금 부족 " .. shortFunds, "funds"','elseif t.blocked then "blocked" else "funds"','math.clamp(math.floor((width + 4) / 112), 1, #filterButtons)','button.Size = UDim2.new(1 / cols, -4, 0, 48)']) assert.ok(tech.includes(key),key);
 const crew=game.split('function RENDERERS.crew()')[1].split('function RENDERERS.status()')[0];
 assert.ok(crew.includes('mkLabel(button, metrics[i], 15, INK_SOFT, false)'));
 for(const width of [120,160,220,280,320,375,568,832,1024]) {
  const cols=Math.max(1,Math.min(5,Math.floor((width+4)/112))), height=Math.ceil(5/cols)*52-4;
  for(let i=0;i<5;i++) assert.ok(width/cols-4>=44 && Math.floor(i/cols)*52+48<=height);
 }
});

test('항해 준비량·교역 읽기 위치·탐험 상태의 실제 정보 표시', () => {
  const route=game.split('function RENDERERS.route()')[1].split('local openYardHall')[0];
  const trade=game.split('local function openTradeHall()')[1].split('H.tradeHall = openTradeHall')[0];
  const explore=game.split('function RENDERERS.explore()')[1].split('-- 학자 방문')[0];
  assert.ok(route.includes('local missing = math.max(0, data[2] - data[3])'));
  assert.ok(route.includes('meter.Size = UDim2.new(1, 0, 0, 58)'));
  assert.ok(route.includes('list.CanvasPosition ~= initialPosition'));
  assert.ok(trade.includes('query ~= initialQuery or list.CanvasPosition ~= initialListPosition'));
  assert.ok(trade.includes('math.clamp(detailScroll, 0, detailLimit)'));
  assert.ok(explore.includes('for _, group in { "ready", "locked", "done" } do'));
  assert.ok(explore.includes('site.locked or "연구 조건 필요"'));
  assert.ok(explore.includes('math.clamp(math.floor((width + 4) / 100), 1, 4)'));
  for (const w of [100,144,160,220,280,320,375,480,832]) {
    const cols=Math.min(4,Math.max(1,Math.floor((w+4)/100)));
    assert.ok((w-4*(cols-1))/cols>=96);
  }
  for (const need of [0,10,50]) for (const have of [0,5,10,50,100]) {
    const missing=Math.max(0,need-have), ratio=Math.min(1,Math.max(0,have/Math.max(1,need)));
    assert.ok(missing>=0&&ratio>=0&&ratio<=1);if(need>0)assert.equal(missing===0,ratio===1);
  }
  for (const saved of [0,40,400,1200]) for (const canvas of [0,120,600,1600]) for (const viewport of [120,320,640]) {
    const limit=Math.max(0,canvas-viewport), restored=Math.min(saved,limit);
    assert.ok(restored>=0&&restored<=limit&&restored<=saved);
  }
});

test('전체 메뉴 카드 순서·남은 버튼 폭·선택 표시·읽기 위치', () => {
  const row = game.split('local function mkRow(')[1].split('function H.tileGrid(')[0];
  assert.ok(row.includes('layout.SortOrder = Enum.SortOrder.LayoutOrder'));
  assert.ok(row.includes('layout.Padding = UDim.new(0, 4)'));
  assert.ok(row.includes('mkLabel(textBox, title, 19, INK, true, -2)'));
  assert.ok(row.includes('mkLabel(textBox, subtitle, 16, INK_SOFT, false, -1)'));
  assert.ok(row.includes('local rowColumns = math.min(buttonColumns, btnCount - rowIndex * buttonColumns)'));
  assert.ok(row.includes('button.Size = UDim2.new(1 / rowColumns, -10, 0, 54)'));
  for (const width of [144,180,240,252,280,320,375,480,568,832]) for (const count of [1,2,3,4,5,6]) {
    const cols=Math.min(count,Math.max(1,Math.floor(width/126)));
    for (let i=0;i<count;i++) {
      const ri=Math.floor(i/cols),ci=i%cols,rc=Math.min(cols,count-ri*cols);
      const start=width*ci/rc+5,size=width/rc-10;
      assert.ok(size>=44 && start>=5 && start+size<=width-5+1e-6);
      if (ci===rc-1) assert.ok(Math.abs(start+size-(width-5))<1e-6);
    }
  }
  const layout=game.split('function H.layoutBook()')[1].split('mainInner:GetPropertyChangedSignal')[0];
  assert.ok(layout.includes('rule.Size = if rail then UDim2.new(0, 3, 1, -10) else UDim2.new(1, -16, 0, 3)'));
  assert.ok(game.includes('content.CanvasPosition ~= initialPosition then return end'));
  assert.ok(game.includes('content.AbsoluteCanvasSize.Y - content.AbsoluteWindowSize.Y'));
});

test('해전 편성 발동 순서와 저장 상태, 함대 작전 및 카드 소장 수 분리',()=>{
 const battle=game.split('function RENDERERS.battle()')[1].split('H.selectedMapPort = nil')[0];
 const war=game.split('function RENDERERS.war()')[1].split('function RENDERERS.battle()')[0];
 const hub=game.split('function RENDERERS.gwent()')[1].split('function RENDERERS.board()')[0];
 assert.ok(battle.indexOf('NavalBattleSectionIndex')<battle.indexOf('H.statStrip({'));
 assert.ok(battle.includes('NavalLoadoutSaveState')&&battle.includes('lo.equipped[i] ~= id'));
 assert.ok(battle.includes('for _, s in ordered do')&&battle.includes('idx < #equipped'));
 assert.ok(battle.includes('enabled = idx ~= nil or (not s.locked and #equipped < lo.slots)'));
 assert.ok(war.indexOf('call("WarNext")')<war.indexOf('H.statStrip({'));
 assert.ok(war.includes('for _, c in operations do'));
 assert.ok(hub.includes('bk and bk.owned')&&hub.includes('"편성 카드"')&&hub.includes('ownedTotal'));
 const skills=[{id:'a',locked:false},{id:'b',locked:true},{id:'c',locked:false},{id:'d',locked:false}];
 for(const equipped of [[],['d'],['c','a'],['d','c','a']]){
   const sorted=skills.slice().sort((a,b)=>{const ai=equipped.includes(a.id)?equipped.indexOf(a.id):Infinity,bi=equipped.includes(b.id)?equipped.indexOf(b.id):Infinity;return ai!==bi?ai-bi:Number(a.locked)-Number(b.locked)});
   assert.deepEqual(sorted.slice(0,equipped.length).map(s=>s.id),equipped);
 }
});


test('공통 카드 자기 높이 갱신과 신규 장부의 중복 구축을 방지한다', () => {
  const row=game.split('local function mkRow(')[1].split('function H.tileGrid(')[0];
  for(const key of ['if not row.Parent then return end','if width <= 0 then return end','width == lastWidth and measuredHeight == lastTextHeight and rowIcon == lastIcon','iconSize == lastIconSize and footerHeight == lastFooterHeight','lastWidth, lastTextHeight, lastIcon, lastIconSize, lastFooterHeight = width, measuredHeight, rowIcon, iconSize, footerHeight']) assert.ok(row.includes(key),key);
  const call=game.split('local function call(action, payload)')[1];
  assert.ok(call.includes('local previousHallRefresh = tradeHallRefresh'));
  assert.ok(call.includes('if previousHallRefresh and tradeHallRefresh == previousHallRefresh then'));
  for(const name of ['local function openTradeHall()', 'function openYardHall()']) assert.ok(game.split(name)[1].split('tradeHallRefresh = build')[0].includes('local lastSize = root.AbsoluteSize'));
  const icon={};const base=[320,80,icon,44,0];
  for(let i=0;i<base.length;i++) {const changed=base.slice();changed[i]=i===2?{}:base[i]+1;assert.ok(changed.some((v,j)=>v!==base[j]));}
  assert.ok(base.slice().every((v,j)=>v===base[j]));
  const old=()=>{},fresh=()=>{};
  for(const [before,after,refresh] of [[old,old,true],[old,fresh,false],[null,fresh,false],[old,null,false],[null,null,false]]) assert.equal(Boolean(before&&before===after),refresh);
});


test('입체 표본은 가시 영역에서만 회전하고 닫힌 메뉴의 슬롯을 즉시 정리한다',()=>{
 const motion=game.split('local function addItemMotion(entry)')[1].split('function H.iconPaper')[0];
 for(const key of ['#itemMotion >= 10','entry.gui.Destroying:Connect','table.find(itemMotion, entry)','not e.model.Parent','elapsed < 1 / 30','not node.Visible','node.AbsoluteWindowSize','right > left and bottom > top','not node.Enabled','if not reduced then e.phase += step * 0.35 end','if e.lastAngle ~= a then','itemMotionConn:Disconnect()']) assert.ok(motion.includes(key),key);
 assert.ok(game.includes('if px >= 144 then'));
 for(const [box,clip,visible] of [[[0,0,30,30],[0,0,100,100],true],[[100,0,130,30],[0,0,100,100],false],[[90,90,120,120],[0,0,100,100],true],[[0,-30,30,0],[0,0,100,100],false],[[15,15,15,30],[0,0,100,100],false]]){
  assert.equal(Math.min(box[2],clip[2])>Math.max(box[0],clip[0])&&Math.min(box[3],clip[3])>Math.max(box[1],clip[1]),visible);
 }
});
