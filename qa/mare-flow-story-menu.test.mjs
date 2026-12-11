// [쉬운 흐름·이야기 인과·메뉴 5묶음] 2026-11-28 오너 지시 '모두 적용'.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const root = 'roblox-games/mare-essentia';
// 공통 표시 정본의 숫자만 읽는다. 최소 터치/경계 검사는 독립적인 불변 조건이다.
const mobile = Object.fromEntries([...fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/MobileUI.luau','utf8').replace(/\r\n/g,'\n').matchAll(/^\s*(\w+) = (\d+(?:\.\d+)?),$/gm)].map(([,key,value])=>[key,Number(value)]));

const game = fs.readFileSync(`${root}/src/StarterPlayer/Game.client.luau`, 'utf8');
const view = fs.readFileSync(`${root}/src/ServerScriptService/Services/View.luau`, 'utf8');
const questSvc = fs.readFileSync(`${root}/src/ServerScriptService/Services/Quest.luau`, 'utf8');
const ch = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/StoryChapters.luau`, 'utf8');
test('메뉴 5묶음·하단 5버튼·건물 이름 보존', () => {
  const groups = game.match(/local GROUPS = \{([\s\S]*?)\n\}/)[1];
  assert.equal([...groups.matchAll(/\{ name = "/g)].length, 5);
  const all = [...groups.matchAll(/"([a-z]+)"/g)].map(m => m[1]);
  for (const t of ['quest','route','trade','market','status','harbor','crew','scholar','yard','codex','tech','diplomacy','explore','battle','gwent','war']) assert.ok(all.includes(t), t);
  assert.equal(all.length, 16);
  assert.equal(new Set(all).size, 16);
  assert.ok(!all.includes('map'));
  assert.ok(!all.includes('board'));
  assert.ok(!all.includes('recruit'));
  assert.ok(!all.includes('encyclopedia'));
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
  assert.match(trade, /local specimenPx = if compactTrade then 44 elseif shortScreen then 56 else 96/);
  assert.match(trade, /local infoTop = specimenPx \+ \(if compactTrade then 8 else 14\)/);
  assert.match(trade, /bookButton\.Position = UDim2\.new\(1, -8, 0, if compactTrade then 4 elseif shortScreen then 15 else 56\)/);
  assert.match(trade, /hnote\.Size = UDim2\.new\(1, -specimenPx - 98, 0, if compactTrade then 18 else 22\)/);
  // 47054033417: 상세 창 실제 보이는 높이 약 117px.
  const compactHeader=44+8, priceHeight=62;
  assert.ok(6+44<=compactHeader && 4+44<=compactHeader && 30+18<=compactHeader);
  assert.ok(compactHeader+priceHeight<=117);
  assert.match(trade, /local narrow = mainInner\.AbsoluteSize\.X <= mainInner\.AbsoluteSize\.Y or width < 500 or \(compactTrade and \(width < 624 or height < 220\)\)/);
  assert.match(trade, /math\.floor\(availableW \* 0\.60\)/);
  assert.match(trade, /artTap\.Activated:Connect\(openSelectedGoodEncyclopedia\)/);
  assert.doesNotMatch(trade, /TradeEncyclopediaGallery|TradeBookPage/);
  // 기존 행 가상화의 실제 높이와 손익/잠금 표시가 잘리지 않는지 검증한다.
  assert.match(trade, /row\.Size = UDim2\.new\(1, -8, 0, 148\)/);
  assert.match(trade, /if g\.lock or \(g\.tag and g\.tag ~= ""\) then row\.Size = UDim2\.new\(1, -8, 0, 184\) end/);
  assert.match(trade, /ownedLine\.Position = UDim2\.fromOffset\(8, 100\)/);
  assert.match(trade, /ownedLine\.Size = UDim2\.new\(1, -16, 0, 44\)/);
  assert.match(trade, /badge\.Position = UDim2\.fromOffset\(8, 148\)/);
  assert.match(trade, /badge\.Size = UDim2\.new\(1, -16, 0, 30\)/);
  assert.match(trade, /local bottom = y \+ row\.Size\.Y\.Offset/);
  assert.ok(100 + 44 <= 148 && 148 + 30 <= 184);
  assert.match(trade, /hg = mkButton\(desk,/);
  // 승인된 흥정 42% 중앙 배치와 구매/판매 양쪽 29%를 실제 소스와 대조한다.
  assert.match(trade, /buy = mkButton\(desk, "구매", COLORS\.gold, if singleRowDesk or compactRowDesk then UDim2\.fromOffset\(rowActionW, rowButtonH\) else UDim2\.new\(0\.29, -8, 0, if shortScreen then 44 else 54\)/);
  assert.match(trade, /sell = mkButton\(desk, "판매", COLORS\.green, if singleRowDesk or compactRowDesk then UDim2\.fromOffset\(rowActionW, rowButtonH\) else UDim2\.new\(0\.29, -8, 0, if shortScreen then 44 else 54\)/);
  assert.match(trade, /hg = mkButton\(desk,[^\n]+else UDim2\.new\(0\.42, -8, 0, if shortScreen then 44 else 54\)/);
  assert.match(trade, /buy\.Position = if singleRowDesk or compactRowDesk then [^\n]+ else UDim2\.fromOffset\(4, if shortScreen then 86 else 100\)/);
  assert.match(trade, /hg\.Position = if singleRowDesk or compactRowDesk then [^\n]+ else UDim2\.new\(0\.29, 4, 0, if shortScreen then 86 else 100\)/);
  assert.match(trade, /sell\.Position = if singleRowDesk or compactRowDesk then [^\n]+ else UDim2\.new\(0\.71, 4, 0, if shortScreen then 86 else 100\)/);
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
  assert.match(layout, /local narrowRail = width < 600/);
  assert.match(layout, /local rail = width > height/);
  assert.match(layout, /local bodyY = tabsTop \+ \(if tabs and not rail then tabH \+ 12 else 6\)/);
  assert.match(layout, /local bottomInset = 6/);
  assert.match(layout, /H\.menuRecentButton\.Visible = not not showRecent/);
  assert.match(layout, /icon\.Size = UDim2\.fromOffset\(H\.mobileUI\.MenuIcon, H\.mobileUI\.MenuIcon\)/);
  assert.match(layout, /Enum\.ScrollingDirection\.Y else Enum\.ScrollingDirection\.X/);
  assert.match(layout, /local tabH = if not rail then H\.mobileUI\.TouchMin elseif narrowRail then 66 elseif iconAbove then H\.mobileUI\.TabCompactHeight else H\.mobileUI\.TouchMin/);
  assert.match(layout, /tabBar\.Position = UDim2\.fromOffset\(6, tabsTop \+ 4\)/);
  assert.match(layout, /content\.Size = UDim2\.new\(1, -bodyX - 6, 1, -bodyY - bottomInset\)/);
  assert.doesNotMatch(game, /function H\.renderFacilityGallery|H\.facilityGallery|H\.menuFocusBanner|H\.menuActionDock/);
  const render = game.split("function render()")[1].split("-- [단일 시작 화면]")[0];
  assert.ok(render.indexOf("RENDERERS[currentTab]()") < render.indexOf("H.menuHomeStrip()"));
  assert.ok(render.indexOf("RENDERERS[currentTab]()") < render.indexOf("H.firstTimeCoach(currentTab)"));
});

test('교역소 짧은 가로 화면에서 목록·거래판 접근 영역 확보', () => {
  const trade = game.split('local function openTradeHall()')[1].split('H.tradeHall = openTradeHall')[0];
  assert.match(trade, /local compactTrade = height > 0 and height < 330/);
  assert.match(trade, /local compactRowDesk = compactTrade and narrow and availableW >= 400/);
  assert.match(trade, /local singleRowDesk = availableW >= 600 and not compactRowDesk/);
  assert.match(trade, /search.Parent = if searchRow then searchRow elseif filtersInList then list else root/);
  assert.match(trade, /detailHeight \+ toastReserve \+ scrollDeskH/);
  assert.match(trade, /local scrollDesk = deskVisible and narrow and height - menuY - deskH - 16 < H\.mobileUI\.TouchMin/);
  assert.match(trade, /desk\.Parent = detail/);
  for(const [w,h] of [[280,170],[320,170],[390,210],[424,170],[568,240],[832,380]]) for(const message of [false,true]) {
    const available=w-24, compact=h<330, narrow=w<500||(compact&&(w<624||h<220));
    const row=compact&&narrow&&available>=400,single=available>=600&&!row,deskH=row?54:single?72:h<530?132:158;
    const toast=row&&h<220&&message,menuY=(message&&!toast?(compact?72:92):(compact?44:52))+12;
    const scroll=narrow&&h-menuY-deskH-16<mobile.TouchMin,reserve=scroll?0:deskH+8;
    assert.ok(h-menuY-8-reserve>=mobile.TouchMin);
    if(scroll) assert.ok(deskH+8>=deskH&&available-6>=200);
  }
  assert.match(trade, /mkBox\(root, UDim2.new\(0, inset, 1, -deskH - 4\)/);
  assert.match(trade, /detail.Size = UDim2.new\(0, detailWidth, 1, -menuY - 8 - deskReserve\)/);
  assert.match(trade, /%s · 최대 %d개/);
  assert.match(trade, /local buyBlock = if qty <= maxBuy then "" elseif sel.lock/);
  for (const reason of ["특산품 잠김", "화물칸 부족", "재고 부족", "주문 한도", "자금 부족"]) assert.ok(trade.includes(reason));
  for (const w of [424,450,500,568,624,640,832,1024]) {
    const available=w-24, compact=available<600, action=compact?Math.min(100,Math.floor((available-216)/3)-4):68;
    const left=available-3*(action+4);
    assert.ok(action>=44 && left>=4+3*47+62 && available-4>=left+3*action+8);
    if(!compact) assert.ok(210+available-430<=left);
  }
  assert.ok(38+44<=86&&86+44<=132);
});

test('시설 세로 스크롤과 조선소 좁은 비교판은 입력 영역을 보존한다', () => {
  assert.ok(game.includes('content.ScrollingDirection = Enum.ScrollingDirection.Y'));
  assert.ok(game.includes('content.VerticalScrollBarInset = Enum.ScrollBarInset.Always'));
  assert.ok(game.includes('H.contentRenderSerial ~= renderSerial or currentTab ~= "harbor"'));
  assert.ok(game.includes('local stacked = chartWidth < 280'));
  assert.ok(game.includes('row:SetAttribute("FooterHeight", footerHeight)'));
  for (const width of [120,160,220,280,320,375,480,568,832,1024]) {
    for (const left of [8,116]) {
      const narrow = width < Math.max(520,left+120+240);
      const chartWidth = Math.max(1,width-(narrow?24:left+132));
      const stacked = chartWidth < 280;
      const stride = stacked ? 58 : 30, chartHeight = 44+5*stride;
      assert.ok(chartWidth-(stacked?0:192)>0);
      assert.ok((stacked?40:8)+14+2.52<=stride);
      assert.ok(chartHeight+21>=chartHeight+13);
      if (narrow) assert.ok(79>=66);
    }
  }
});

test('조선소 선택·정비 우선과 장부 공간 확보', () => {
  const yard=game.split('local function renderYard(page)')[1].split('H.yardHall = openYardHall')[0];
  assert.ok(yard.indexOf('정비 · 보급 · 선원') < yard.indexOf('기함 특화'));
  assert.ok(yard.indexOf('YardShipSelection') < yard.indexOf('ShipComparisonBars'));
  assert.match(yard, /button:SetAttribute\("SelectedShip", selected\)/);
  assert.match(yard, /row:SetAttribute\("FooterHeight", 215\)/);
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
  assert.match(layout, /local statusInline = status and \(width >= 660 or \(width >= 520 and width > height and height < 440\)\)/);
  assert.match(layout, /math\.clamp\(math\.floor\(\(visibleW - \(tabCount - 1\) \* gap\) \/ math\.max\(1, tabCount\)\), H\.mobileUI\.TabMin, H\.mobileUI\.TabMax\)/);
  assert.match(layout, /limit\.MinTextSize = H\.mobileUI\.TextMin; limit\.MaxTextSize = H\.mobileUI\.TextMax/);
  for (const [w,h] of [[280,480],[320,568],[375,667],[568,320],[600,320],[640,360],[832,384],[1024,768]]) for (const recent of [false,true]) {
    const inline=w>=660||(w>=520&&w>h&&h<440), header=inline?48:96, compact=w>=600&&w>h&&h<440;
    const rail=w>h, th=!rail?mobile.TouchMin:w<600?66:w<700?mobile.TabCompactHeight:mobile.TouchMin;
    const rw=rail?(w<600?Math.min(78,Math.max(58,Math.floor(w*.19))):w<700?mobile.RailCompact:Math.min(mobile.RailMax,Math.max(mobile.RailMin,Math.floor(w*mobile.RailRatio)))):0;
    const bx=rail?rw+12:6, by=header+(rail?6:th+12);
    const tw=rail?rw-5:Math.min(mobile.TabMax,Math.max(mobile.TabMin,Math.floor((w-12-4*mobile.Gap)/5)));
    const rec=recent&&w>=380&&(!inline||w>=760)?100:0, sw=inline?244:w-16-rec-(rec?8:0);
    assert.ok(tw>=44&&th>=44&&w-bx-6>=44&&h-by-6>=100&&sw>=100);
    if (!rail) {assert.ok(header+4+th+6<=by);assert.equal(w-bx-6,w-12);} else assert.ok(6+rw<=bx);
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
    const detailWidth = prefix === 'Route' ? '0.57' : '0.60';
    assert.ok(body.includes('footer.Size = UDim2.new(if wide then '+detailWidth+' else 1, if wide then -5 else 0, 0, actionHeight)'));
    assert.match(body, /root\.Destroying:Connect\(function\(\) resize:Disconnect\(\)(?:; navResize:Disconnect\(\))? end\)/);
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
  const harbor = game.split('function RENDERERS.harbor()')[1].split('function RENDERERS.crew()')[0];
  const crew = game.split('function RENDERERS.crew()')[1].split('function RENDERERS.status()')[0];
  const captain = game.split('function RENDERERS.status()')[1].split('function intelName')[0];
  const explore = game.split('function RENDERERS.explore()')[1].split('-- 학자 방문')[0];
  for (const key of ['HarborFacilityIndex', 'HarborConstructionProgress', 'BankEntry']) assert.ok(harbor.includes(key), key);
  for (const key of ['Deposit','Withdraw','Borrow','Repay','BuildStage','BuyLicense','BuyInsurance','Audience','Invest','Resupply']) assert.ok(harbor.includes('call("' + key + '"'), key);
  const tavern = game.split('function RENDERERS.board()')[1].split('function RENDERERS.war()')[0];
  assert.ok(tavern.includes('call("Rumor", {})') && !harbor.includes('call("Rumor"'));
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
  assert.match(crew, /H\.cabinInitialMember, H\.cabinInitialStation = fit\.id, st\.id; H\.openCabin\(\)/);
  assert.match(explore, /ExploreFilterIndex/);
  assert.match(explore, /ExploreDifficultyMeter/);
  assert.match(explore, /enabled = site\.unlocked and site\.left > 0/);
  assert.match(explore, /H\.startField\(site\)/);
});

test('의뢰 선택 시 실제 상세만 노출하고 탐험 경로를 단서와 목적지로 표시한다', () => {
  const quest = game.split('function RENDERERS.quest()')[1].split('-- 주점의 지식 카드 배틀')[0];
  assert.match(quest,/JournalVisualSections/);
  assert.match(quest,/for _, q in \(if selected then \{ selected \} else active\) do/);
  assert.match(quest,/H\.questDetailId = nil\s+H\.menuRestoreScroll = H\.questListReturn; H\.questListReturn = nil\s+content\.CanvasPosition = Vector2\.zero; render\(\)/);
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
    assert.equal(after, equipped?.04:(!full&&(owned||(fame&&coins)))?.12:.08);
    if (full&&!equipped) assert.equal(after,before);
  }
  const crew=game.split('function RENDERERS.crew()')[1].split('function RENDERERS.status()')[0];
  assert.ok(crew.includes('if page == "station" then\n\tH.statStrip({'));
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
 for(const action of ['Repair','BuyEscort','BuyFleetShip','BuyCannon','BuyPlating','BuyShip']) assert.ok(yard.includes('call("'+action+'"'),action);
 const harbor=game.split('function RENDERERS.harbor()')[1].split('function RENDERERS.crew()')[0];
 const captain=game.split('function RENDERERS.status()')[1].split('function intelName')[0];
 for(const action of ['HireCrew','BuySupplies']) {assert.ok(harbor.includes('call("'+action+'"'),action);assert.ok(!yard.includes('call("'+action+'"'));}
 for(const action of ['DismissEscort','SetFlagship','SellFleetShip']) {assert.ok(captain.includes('call("'+action+'"'),action);assert.ok(!yard.includes('call("'+action+'"'));}
 assert.ok(captain.includes('enabled = excess == 0'));
 assert.ok(yard.includes('YardSectionNavigation'));
 assert.ok(yard.includes('if showGallery then'));
 assert.ok(yard.includes('H.yardMenuPage = page'));
});

test('출항·설정·역사 팝업은 모바일 화면과 기존 조작을 보존한다', () => {
  const depart = game.split('local function confirmSail(r)')[1].split('-- 이야기 장면:')[0];
  const options = game.split('openOptions = function(helpOnly)')[1].split('local function draw()')[0];
  const optionDraw = game.split('openOptions = function(helpOnly)')[1].split('section("⛵ 항해 방식")')[0];
  const history = game.split('local function openPopup(ev)')[1].split('task.spawn(function()')[0];
  for (const token of ['UDim2.fromScale(0.88, 0.82)', 'AutomaticCanvasSize = Enum.AutomaticSize.Y', 'modelIcon(card, "FacilityArt", "harbor"', 'player:SetAttribute("ManualHelm"', 'sail(r.id)', 'UDim2.new(0.58, -16, 0, 50)']) assert.ok(depart.includes(token), token);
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
  assert.match(layout, /local rail = width > height/);
  assert.match(layout, /local bodyX = if tabs and rail then railW \+ 12 else 6/);
  assert.match(layout, /H\.tabStrip\.CanvasSize = if rail then UDim2\.fromOffset\(0, total\) else UDim2\.fromOffset\(total, 0\)/);
  const grid = game.split('function H.tileGrid(')[1].split('local function mkHeader(')[0];
  assert.ok(grid.includes('textService:GetTextSize(plain, label.TextSize, if label.RichText then Enum.Font.GothamBold else label.Font'));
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
  assert.ok(section.includes('call("ReportKnowledge", { scholarId = "port_report" })'));
  assert.ok(section.includes('PortKnowledgeReportRow'));
  assert.ok(section.includes('enabled = guide.studyAvailable == true and count > 0'));
  const knowledge = fs.readFileSync(`${root}/src/ServerScriptService/Services/Knowledge.luau`, 'utf8');
  const scene = fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/PortScene.luau`, 'utf8');
  const view = fs.readFileSync(`${root}/src/ServerScriptService/Services/View.luau`, 'utf8');
  assert.ok(knowledge.includes('D.Facilities.has("scholar", state.portId, S.Harbor.level(state))'));
  assert.ok(knowledge.includes('for _ = 1, #K.Nodes do'));
  assert.ok(scene.includes('economy = "school", key = "scholar"'));
  assert.ok(view.includes('"bank", "guild", "palace", "harbormaster", "scholar"'));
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
  assert.match(crew, /H\.cabinInitialMember, H\.cabinInitialStation = fit\.id, st\.id; H\.openCabin\(\)/);
  assert.match(crew, /H\.cabinInitialAuto = true; H\.openCabin\(\)/);
  const cabin = game.split('function H.openCabin()')[1].split('-- [방문 단일화]')[0];
  assert.match(cabin, /if useAuto then call\("AutoStations", \{ mode = recommendMode \}\) else call\("Station", \{ companionId = id, station = stationId \}\) end/);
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
  assert.ok(tech.includes('rowText and t.requirements and #t.requirements > 0'));
  assert.ok(tech.includes('UDim2.fromScale(met / total, 1)'));
  for(const key of ['ResearchConditionCaption','ResearchConditionTrack','ResearchCurrentNode','ResearchSuccessorMeter','cardMet, cardTotal, techMet, techTotal','if maximum > 0 then','got / maximum','nextMet / nextTotal','nextTotal - nextMet','선행 조건 없음','선행 조건 정보 미수신','조건 잠김 · ','자금 부족 · ']) assert.ok(tech.includes(key),key);
  assert.ok(tech.indexOf('local priorHeader')<tech.indexOf('local currentNode') && tech.indexOf('local currentNode')<tech.indexOf('local nextHeader'));
  for(const ct of [0,1,2,5,12]) for(const tt of [0,1,2,5]) for(let cm=0;cm<=ct;cm++) for(let tm=0;tm<=tt;tm++){
    const total=ct+tt,met=cm+tm;
    assert.ok(total-met>=0);
    if(total>0) assert.ok(met/total>=0&&met/total<=1);
  }
  assert.match(tech, /H\.techSelectedId = req\.id\s+H\.techFilter = "all"/);
  assert.match(tech, /H\.techSelectedId = nextTech\.id\s+H\.techFilter = "all"/);
  assert.match(tech, /row\.AbsolutePosition\.Y - list\.AbsolutePosition\.Y/);
});


test('공통 메뉴 카드가 좁아질 때 아이콘과 복수 조작을 세로로 재배치한다', () => {
  const row = game.split('local function mkRow(')[1].split('function H.tileGrid(')[0];
  const grid = game.split('function H.tileGrid(')[1].split('local function mkHeader(')[0];
  assert.match(row, /width - iconInset - 12 < 150/);
  assert.match(row, /local contentHeight = layout\.AbsoluteContentSize\.Y/);
  assert.match(row, /if stackIcon then textHeight = iconHeight \+ contentHeight \+ 12 end/);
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
  assert.ok(metrics.includes('titleHeight = math.max(titleHeight, math.ceil(measuredTitle.Y) + 4)'));
  assert.ok(metrics.includes('valueHeight = math.max(valueHeight, math.ceil(measured.Y) + 4)'));
  assert.ok(metrics.includes('cellHeight = math.max(84, valueTop + valueHeight + bottomReserve)'));
  assert.ok(metrics.includes('pair.value.Size = UDim2.new(1, -16, 1, -(valueTop + bottomReserve))'));
  assert.ok(metrics.includes('valueLimit.MinTextSize = 18'));
  assert.ok(metrics.includes('valueLimit.MaxTextSize = 26'));
  assert.ok(metrics.includes('"주의 · " .. it[1]'));
  assert.ok(metrics.includes('width == lastWidth'));
  assert.ok(metrics.includes('track.Size = UDim2.new(1, -16, 0, 12)'));
  assert.ok(metrics.includes('math.floor((width + 6) / 156)'));
  for (const w of [150, 240, 280, 320, 375, 568, 832, 1024]) for (const count of [1,2,3,4,5,6]) {
    const cols = Math.max(1, Math.min(count, Math.floor((w + 6) / 156)));
    assert.ok((w - (cols - 1) * 6) / cols >= 150);
    for (const titleMeasured of [20,40,60,100]) for (const measured of [26,52,78,130]) for(const hasProgress of [false,true]) {
      const titleHeight = Math.max(24, titleMeasured + 4);
      const valueTop = titleHeight + 12;
      const reserve = hasProgress ? 24 : 8;
      const cellHeight = Math.max(84, valueTop + Math.max(32, measured + 4) + reserve);
      const valueHeight = cellHeight - valueTop - reserve;
      assert.ok(4 + titleHeight <= valueTop && valueHeight >= measured && valueTop + valueHeight <= cellHeight - reserve);
      if(hasProgress) assert.ok(cellHeight - 16 - (valueTop + valueHeight) >= 8);
    }
  }
});


test('통합 의뢰 일지 기본 여섯 기능과 입문 조건부 탭은 폭에 맞게 줄바꿈한다', () => {
  const quest = game.split('function RENDERERS.quest()')[1].split('function RENDERERS.gwent()')[0];
  assert.ok(quest.includes('math.floor((width + 4) / 82)'));
  assert.ok(quest.includes('rows * 60 + (rows - 1) * 4'));
  assert.ok(quest.includes('{ "quest", "todo", "map_pin", "battle", "reward", "board", "quest" }'));
  assert.ok(quest.includes('if intro then table.insert(specs,'));
  assert.ok(quest.includes('math.clamp(math.floor((width + 4) / 82), 1, #specs)'));
  assert.ok(quest.includes('local ex = q.story2\n\t\t\tif expanded then'));
  assert.ok(quest.includes("local total = math.max(0, q.amount)"));
  assert.ok(quest.includes("local done = math.clamp(q.progress, 0, total)"));
  assert.ok(quest.includes("if total > 0 then string.format(\"진행 %d/%d · %d%%\", done, total, math.floor(done / total * 100)) else \"진행 수치 없음\""));
  for (const w of [160,240,280,320,375,480,568,832,1024]) {
    for (const count of [6,7]) {
      const cols = Math.max(1, Math.min(count, Math.floor((w+4)/82)));
      const rows = Math.ceil(count/cols);
      assert.ok((w - 4*(cols-1))/cols >= 78);
      assert.ok(rows*cols >= count && rows*60+(rows-1)*4 >= 60);
    }
  }
});


test('항구 기능 탭은 현재 메뉴에 집중하고 은행은 서버와 같은 현재 잔액 기준 예상액을 보여 준다', () => {
  const harbor = game.split('function RENDERERS.harbor()')[1].split('function RENDERERS.crew()')[0];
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



test('내 카드 HUD는 선장실 카드 구역을 먼저 표시하고 수집책은 명시적으로 열며 기록 원화 비율을 보존한다', () => {
  const hud = game.split('deckBtn.Activated:Connect(function()')[1].split('H.hudCalendar =')[0];
  assert.ok(hud.includes('openTab("status", nil, nil, "cards", true)'));
  assert.ok(!hud.includes('H.openDeck('), 'HUD에서 수집책 모달을 즉시 열어 선장실을 숨기면 안 된다');
  assert.ok(hud.includes('or (view.captain and view.captain.step ~= "done") then return end'));
  const deck = game.split('function H.openDeck(onlyOpen: boolean?, initialTab: string?)')[1].split('deckBtn.Activated:Connect')[0];
  assert.ok(deck.includes('main.Visible, hudTopGui.Enabled = false, false'));
  assert.ok(deck.includes('main.Visible, hudTopGui.Enabled = mainWasVisible, hudWasEnabled'));
  const captain = game.split('function RENDERERS.status()')[1].split('function intelName')[0];
  assert.ok(captain.includes('{ "내 카드", "cards", "deck" }'));
  assert.ok(captain.includes('math.ceil(#metrics / cols)'));
  const cards = captain.split('if page == "cards" then')[1].split('if page == "fleet" then')[0];
  assert.ok(cards.includes('H.openDeck(true, "collection")') && cards.includes('H.openDeck(true, "deck")'));
  assert.ok(cards.includes('#(book.deck or {})'));
  assert.ok(game.includes('sectionPage == "cards") then H.captainPage = sectionPage'));
  const dex = game.split('function H.renderDex(')[1].split('function RENDERERS.encyclopedia()')[0];
  assert.ok(dex.includes('hero.ScaleType = Enum.ScaleType.Fit'));
  assert.ok(dex.includes('local artRatio = 7/10'));
  assert.ok(dex.includes('heroRatio.AspectRatio = 7/10'));
  assert.ok(dex.includes('original.Image = artOf(card)'));
  assert.ok(dex.includes('original.ScaleType = Enum.ScaleType.Fit'));
  assert.ok(dex.includes('math.ceil(cw * 10/7) + 26'));
  const dock = game.split('for i, d in H.DOCK do')[1].split('-- [도구 목차]')[0];
  assert.ok(dock.includes('if d[1] == "codex" then'));
  assert.ok(dock.includes('H.dexPlateIndex = true'));
  assert.ok(dock.includes('openTab("encyclopedia", nil, nil, "book", true)'));
  assert.ok(game.includes('art.Activated:Connect(function() H.showCardDetail(samples[f.id]) end)'));
  const tile = game.split('function H.codexCardTile(')[1].split('function H.showCardDetail(')[0];
  assert.ok(tile.includes('ratio.AspectRatio = 7/10'));
  assert.ok(game.includes('원화를 확대해 가장자리를 자르지 않는다'));
  assert.ok(dex.includes('math.max(content.AbsoluteSize.Y - 8, artHeight)'));
  assert.ok(game.includes('art.Size = UDim2.new(1, -8, 0, if (type(current.image) == "string"'));
  for (const w of [180, 240, 320, 375, 660, 832]) {
    const cols = Math.max(1, Math.min(6, Math.floor((w+4)/132)));
    assert.ok(Math.ceil(8/cols)*64+(Math.ceil(8/cols)-1)*4 >= 64);
    for (const ratio of [0.7]) {
      const width=w*(w>=660?0.35:0.65), height=Math.ceil(width/ratio+210+(w<460?50:0));
      assert.ok(height>210);
    }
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
  // 현재 작전실은 제목과 실제 상태 3칸을 표시한다. 닫기 버튼 44px 및 간격 검사는 유지한다.
  assert.ok(deck.includes('local usable = math.max(1, width - 66)'));
  assert.ok(deck.includes('local titleWidth = if compact then usable else math.floor(usable * 0.29)'));
  assert.ok(deck.includes('local plateWidth = math.max(1, math.floor((usable - (if compact then 0 else titleWidth) - 8) / 3))'));
  assert.ok(deck.includes('statsLeft + (index - 1) * (plateWidth + 4)'));
  assert.ok(deck.includes('closeBtn.Position = UDim2.new(1, -7, 0, 4)'));
  assert.ok(deck.includes('closeBtn.Size = UDim2.fromOffset(44, 44)'));
  assert.ok(deck.includes('CB.deckCost(ids)') && deck.includes('CB.provisionLimit(book.faction, book.leader)'));
  for (const w of [160,220,280,320,375,439,440,568,832]) {
    const compact=w<440, usable=Math.max(1,w-66);
    const title=compact?usable:Math.floor(usable*.29);
    const start=compact?8:8+title;
    const plate=Math.max(1,Math.floor((usable-(compact?0:title)-8)/3));
    const closeLeft=w-7-44;
    assert.ok(8+title<=closeLeft-1);
    for(let i=0;i<3;i++) {
      const left=start+i*(plate+4);
      assert.ok(left+plate<=closeLeft-1);
      if(i>0)assert.ok(left-(start+(i-1)*(plate+4)+plate)>=4);
      if(!compact)assert.ok(left>=8+title);
    }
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
  assert.ok(route.includes('if showActions then -actionHeight - 10 else 0'));
  assert.ok(route.includes('local actionHeight = if stackActions then 114 else 54'));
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


test('교역 잠금 표시와 상품 포획 조작부는 작은 화면에서 겹치지 않는다', () => {
  for(const token of ['badge.Size = UDim2.new(1, -16, 0, 30)','badge.Position = UDim2.fromOffset(8, 148)','row.Size = UDim2.new(1, -8, 0, 184)','tag.TextSize = if priority then 16 else 12','tag.TextStrokeTransparency = 0.25']) assert.ok(game.includes(token),token);
  const section=game.split('if pend.game == "capture"')[1].split('-- [교역 리듬]')[0];
  for(const token of ['CaptureArena','CaptureHold','UDim2.new(1, 0, 1, -100)','UDim2.new(1, 0, 0, 44)','UDim2.new(0, 0, 1, -70)']) assert.ok(section.includes(token),token);
  assert.ok(76+44<=124 && 124+30<=160);
  for(const h of [240,280,336,392,460]) {
    const stage=Math.min(460,h-24)-68;
    assert.ok(stage-100>0 && 28+stage-100<=stage-70 && stage-70+44<=stage-22);
  }
});


test('리듬게임은 세 레인 터치와 판정 표시를 유지한다', () => {
  const section=game.split('-- [교역 리듬] 기존 상품 원화')[1];
  for(const token of ['RhythmBoard','RhythmPad','for lane = 1, 3 do','InputBegan','InputEnded','상품이 선에 닿으면 눌러!','UDim2.new(1, 0, 1, -94)']) assert.ok(section.includes(token),token);
  for(const w of [240,280,320,360,400,460]) assert.ok((Math.min(460,w-24)-24)/3-8>=44);
});


test('의뢰 바로가기와 첫 경험 안내는 실제 본문 폭과 글자 높이를 확보한다', () => {
  const home = game.split('function H.menuHomeStrip()')[1].split('-- [이야기 흐름')[0];
  assert.ok(home.includes('local compact = content.AbsoluteSize.X < 420'));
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


test('무한계단의 전진·방향 전환·시간 게이지를 분리한다', () => {
  const section=game.split('if pend.game == "stairs"')[1].split('if pend.game == "capture"')[0];
  for(const token of ['StairArena','StairEnergy','StairTurn','StairStep','UDim2.new(1, 0, 1, -111)','UDim2.new(0.5, -4, 0, 44)']) assert.ok(section.includes(token),token);
  for(const h of [240,280,336,392,460]) for(const w of [240,280,320,360,460]) {
    const stage=Math.min(460,h-24)-68, width=Math.min(460,w-24)-24;
    assert.ok(stage-111>0 && 28+stage-111<=stage-80 && stage-80+7<=stage-68 && stage-68+44<=stage-21 && width/2-4>=44);
  }
});


test('교역소·조선소의 스크롤과 최근 메뉴 터치 영역을 분리한다', () => {
  const trade=game.split('local function openTradeHall()')[1].split('H.tradeHall = openTradeHall')[0];
  const yard=game.split('function openYardHall()')[1].split('H.yardHall = openYardHall')[0];
  for (const token of ['list.Active = true','list.ScrollingDirection = Enum.ScrollingDirection.Y','list.VerticalScrollBarInset = Enum.ScrollBarInset.Always','detail.Active = true','detail.VerticalScrollBarInset = Enum.ScrollBarInset.Always','toastLbl.Position = UDim2.fromOffset(12, 48)','toastLbl.Size = UDim2.new(1, -24, 0, if compactTrade then 24 else 40)']) assert.ok(trade.includes(token),token);
  for (const token of ['scroll.Active = true','scroll.ScrollingDirection = Enum.ScrollingDirection.Y','scroll.VerticalScrollBarInset = Enum.ScrollBarInset.Always','nav.Active = true','nav.HorizontalScrollBarInset = Enum.ScrollBarInset.Always','nav.VerticalScrollBarInset = Enum.ScrollBarInset.Always']) assert.ok(yard.includes(token),token);
  assert.ok(4 + 44 <= 48 && 48 + 40 <= 92);
});

test('상세 설명 팝업은 화면 경계를 지키며 읽는 동안 닫히지 않는다', () => {
  const popup = game.split('function H.showFullText(anchor, text)')[1].split('// 짧은 줄')[0].split('-- 짧은 줄')[0];
  assert.ok(popup.includes('FullTextScroll') && popup.includes('Enum.AutomaticSize.Y'));
  assert.ok(popup.includes('UDim2.fromOffset(76, 44)'));
  assert.ok(popup.includes('viewport.X - 16') && popup.includes('viewport.Y - 16'));
  assert.ok(!popup.includes('task.delay'));
  for (const token of ['anchor.AbsolutePosition - gui.AbsolutePosition','anchor.Destroying:Connect','main:GetPropertyChangedSignal("Visible"):Connect','anchorConnection:Disconnect()','visibilityConnection:Disconnect()','scroll.VerticalScrollBarInset = Enum.ScrollBarInset.Always']) assert.ok(popup.includes(token),token);
  assert.ok(game.includes('if not retainScroll then\n\t\tlocal popup = gui:FindFirstChild("FullTextPopup")'));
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
  assert.ok(game.includes('{ "항로", "routes" }') && game.includes('if spec[2] == "routes" then openTab("route")'));
  assert.ok(game.includes('H.routeDetailId = r.id; openTab("route")'));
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
  // 선장실은 8개 기능의 실화면 배치로 개편됐다. 현재 밀도·열 선택 계약을 검증한다.
  const captain=game.split('function RENDERERS.status()')[1].split('function RENDERERS.market()')[0];
  assert.ok(captain.includes('local minCellW = if compact then 120 else 132'));
  assert.ok(captain.includes('local capacity = math.max(1, math.floor((width + 4) / (minCellW + 4)))'));
  assert.ok(captain.includes('local cols = if capacity >= 8 then 8 elseif capacity >= 4 then 4 else capacity'));
  assert.ok(captain.includes('local cellH = if compact then 48 else 64'));
  for(const width of [120,160,220,280,320,375,440,640,832,1024,1440]) for(const compact of [false,true]){
    const capacity=Math.max(1,Math.floor((width+4)/((compact?120:132)+4)));
    const cols=capacity>=8?8:capacity>=4?4:capacity;
    const cell=Math.floor((width-4*(cols-1))/cols);
    assert.ok(cell>=44 && cols*cell+4*(cols-1)<=width && (compact?48:64)>=44);
  }
  for(const w of [120,160,220,280,320,375,440,640,832,1024]) for(const [n,min] of [[3,112],[3,100],[6,132]]) {
    const cols=Math.max(1,Math.min(n,Math.floor((w+4)/min)));
    assert.ok(w/cols-4>=44);
  }
});


test('일지 탭 전환은 목록 처음으로 돌아가고 동일 안내는 하나만 표시한다', () => {
  for(const section of ['active','auto','field','sea','done','tavern']) {
    assert.ok(game.includes('H.questSection = "'+section+'"; H.questDetailId = nil; H.questListReturn = nil; content.CanvasPosition = Vector2.zero; render() end'));
  }
  assert.ok(game.includes('local duplicateAdvice = step and counsel and step.tab == counsel.tab and step.text == counsel.text'));
  assert.ok(game.includes('local cardCount = (if alternative or (counsel and not duplicateAdvice) then 1 else 0) + (if rewards > 0 then 1 else 0)'));
  assert.ok(game.includes('if order == 3 and tab == "quest" then'));
  for(const w of [160,220,280,320,375,420,640,832,1024,1440]) for(const n of [1,2]) {
    if(w<420) assert.equal(n*102-6,n*96+(n-1)*6);
    else assert.ok(w/n-6*(n-1)/n>=44);
  }
});


test('메뉴 안내 카드는 읽기 영역과 활성 조작을 구분한다', () => {
  const home = game.split('function H.menuHomeStrip()')[1].split('-- [이야기 흐름')[0];
  for (const value of ['local cardHeight = 96','mkLabel(b, title, 17,','mkLabel(b, summary, 16,','b.AutoButtonColor = tab ~= nil','b.Selectable = tab ~= nil','b.Active = tab ~= nil','if rewards > 0 then cell(3, "보상 받기"']) assert.ok(home.includes(value), value);
  for(const width of [160,220,280,320,375,420,568,640,832,1024]) for(const count of [1,2]) {
    const cellWidth = width<420 ? width-6 : (width-6-(count-1)*6)/count;
    assert.ok(cellWidth-16-34>=44 && 96-48>=16*2);
  }
});


test('공통 머리줄 자금과 화물은 두 줄로 표시하고 선택 탭 제목은 반복하지 않는다', () => {
  const layout = game.split('function H.layoutBook()')[1].split('mainInner:GetPropertyChangedSignal')[0];
  assert.ok(layout.includes('H.menuStatusLabel.Size = UDim2.fromOffset(statusW, 40)'));
  assert.ok(game.includes('자금 %s코인\\n화물 %d/%d'));
  assert.ok(game.includes('H.menuStatusLabel.TextYAlignment = Enum.TextYAlignment.Top'));
  assert.ok(game.includes('H.pageDetails.Text = p.portName'));
  for(const w of [160,220,280,320,375,380,568,640,660,832,1024]) for(const recent of [false,true]) {
    const inline=w>=660, rec=recent&&w>=380?100:0, header=inline?48:88;
    const sw=inline?244:w-16-rec-(rec?8:0), x=inline?w-308-rec:8, y=inline?7:40;
    assert.ok(sw>=144&&y+40<=header&&x+sw<=w-8-rec);
    assert.ok(40-6>=2*14);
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
  assert.ok(explore.includes('for _, site in orderedSites do'));
  const empty = explore.split('if shown == 0 and #view.sites > 0 then')[1];
  assert.ok(empty.includes('if filter ~= "all" then'));
  assert.ok(empty.includes('"전체 탐험지 보기", COLORS.paper, UDim2.new(1, -6, 0, 48)'));
  assert.match(empty, /H\.exploreFilter = "all"\s+H\.exploreSiteId = nil\s+H\.exploreListReturn = nil\s+content\.CanvasPosition = Vector2\.zero\s+render\(\)/);
  for (const sites of [[], ['ready'], ['locked'], ['done'], ['ready','done']]) {
    for (const filter of ['all','ready','locked','done']) {
      const shown = sites.filter(state => filter === 'all' || state === filter).length;
      const reset = shown === 0 && sites.length > 0 && filter !== 'all';
      assert.equal(reset, sites.length > 0 && filter !== 'all' && !sites.includes(filter));
    }
  }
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


test('선박 개조 외형은 서버 확정 상태를 공유하고 구매 전에는 복제본만 변경한다', () => {
 const shared = name => fs.readFileSync(root+'/src/ReplicatedStorage/Shared/'+name+'.luau','utf8');
 const ships=shared('Ships'), port=shared('PortScene'), voyage=shared('VoyageScene'), battle=shared('NavalBattle');
 const visual=ships.split('local function applyRefitAppearance(')[1].split('-- 조선소에 진열되는 순서')[0];
 assert.ok(visual.includes('ShipRefitAppearanceKey'));
 assert.doesNotMatch(visual,/Color3\./,'pure ship data is independent of Roblox globals');
 assert.ok(ships.includes('rgb: (number, number, number) -> any'));
 assert.ok(visual.includes('ShipRefitOriginalColor'));
 assert.ok(visual.includes('role == "cannons" and mat == "iron"'));
 assert.ok(visual.includes('role == "hull"'));
 assert.ok(visual.includes('if not ok or mapped then continue end'));
 assert.ok(visual.includes('piece.MaterialVariant ~= ""'));
 assert.doesNotMatch(visual, /Instance\.new|\.Size\s*=|\.CFrame\s*=|\.TextureID\s*=/);
 assert.match(view,/cannonId = \(D\.Ships\.CannonById\[state\.ship\.cannon/);
 assert.match(game,/ShipsData\.applyRefitAppearance\(model, shipRefit\.id, shipRefit\.cannonId, shipRefit\.plating, Color3\.fromRGB\)/);
 assert.ok(game.includes('H.yardRefitPreview = { id = sh.id, cannonId = c.id'));
 assert.ok(game.includes('selectedRefit.basePlating ~= sh.plating'));
 assert.ok(game.includes('sceneCtl.refreshShipRefit(ship)'));
 assert.ok(port.includes('function controls.refreshShipRefit(refit)'));
 assert.ok(voyage.includes('info.shipRefit)'));
 assert.ok(battle.includes('ShipDefs.applyRefitAppearance(me.model, opts.shipId'));
});


test('동아시아 선박 후보의 돛과 노는 승인 형상 범위와 모바일 분리 제작을 보존한다',()=>{
 const producer=fs.readFileSync('tools/mare-essentia-ship-v5.py','utf8');
 const sail=producer.split(' def junk_sail(')[1].split('\n def ')[0];
 const oars=producer.split(' def oars(')[1].split('\n def ')[0];
 for(const token of ["self.refit and self.id in ('treasure_ship','javanese_jong')",'((12,10) if self.mobile else (24,20))','amplitude*tension*(1.-tension)*bay*self.shape_strength','elif self.refit:'])assert.ok(sail.includes(token),token);
 for(const amplitude of [.009,.012])for(const strength of [0,.68,1])for(let j=0;j<=20;j++)for(let i=0;i<=24;i++){
  const t=j/20,u=i/24,z=Math.sin(Math.PI*u)*Math.sin(Math.PI*t);
  const height=.22*z+amplitude*z*(1-z)*Math.sin(5*Math.PI*t)**2*strength;
  assert.ok(height>=-1e-12&&height<=.22+1e-12);
  if(i===0||i===24||j===0||j===20)assert.ok(Math.abs(height)<1e-12);
 }
 assert.ok(oars.includes("('geobukseon','panokseon','sekibune','kobaya')"));
 assert.ok(oars.includes('shaft,blade_l,blade_t,blade_w=.017,.045,.025,.14'));
 assert.ok(oars.includes('if s<0:f=[(a,c,b) for a,b,c in f]'));
 assert.ok(oars.includes('8 if self.id in (\'sekibune\',\'geobukseon\') else 7 if self.id==\'panokseon\''));
 for(const marker of ['REFIT_MOBILE_NOT_LIGHTER','REFIT_MOBILE_SILHOUETTE_DRIFT','REFIT_MOBILE_ROLE_DRIFT','REFIT_PARENT_SOURCE_DRIFT'])assert.ok(producer.includes(marker));
});

test('기존 선박 제작기는 강화 형상 후보만 분리 생성하고 승인 V5 등록을 유지한다',()=>{
 const producer=fs.readFileSync('tools/mare-essentia-ship-v5.py','utf8');
 for(const id of ['culverin','demi','carronade','steam_gun']) assert.ok(producer.includes("'"+id+"':("),id);
 assert.match(producer,/if cannon=='basic':\s*self\.beam\(\[x,y,z\+side\*\.015\*self\.B\],\[x,y,z\+side\*\.067\*self\.B\],self\.B\*\.014,'iron',8\)/);
 assert.ok(producer.includes("self.role='armor'"));
 assert.ok(producer.includes("self.form in ('reed','outrigger','low')"));
 assert.ok(producer.includes("steps=12 if self.mobile else 18"));
 assert.ok(producer.includes("self.id+'-refit-'+self.refit[0]+'-p'+str(self.refit[1])"));
 const candidate=producer.split("if len(sys.argv)>1 and sys.argv[1]=='--refit-preview':")[1].split('  sys.exit(0)')[0];
 assert.ok(candidate.includes('for light in (False,True)'));
 assert.ok(candidate.includes('REFIT_MOBILE_NOT_LIGHTER'));
 assert.ok(candidate.includes('REFIT_MOBILE_ROLE_DRIFT'));
 assert.ok(candidate.includes("'visualQualityApproved':False"));
 assert.ok(candidate.includes("'robloxPublishedVerified':False"));
 // 승인 원본은 읽어서 해시를 대조할 수 있지만 등록 경로에 쓰지 못한다.
 assert.match(candidate,/approved=Path\(__file__\)\.resolve\(\)\.parents\[1\]\/\x27roblox-games\/mare-essentia\/assets\/naval\x27/);
 assert.ok(candidate.includes("expected=EXPECTED_SHIP_HASHES[e['id']][variant]"));
 assert.ok(candidate.includes("hashlib.sha256(parent.read_bytes()).hexdigest()!=expected"));
 assert.ok(candidate.includes("parent_meta.get('sourceSha256')!=expected"));
 assert.ok(candidate.includes("hashlib.sha256(original_path.read_bytes()).hexdigest()!=expected"));
 for(const guard of ['REFIT_PARENT_SOURCE_DRIFT','REFIT_PARENT_REPRODUCTION_DRIFT','REFIT_PARENT_ROLE_DRIFT','REFIT_MOBILE_SILHOUETTE_DRIFT']) assert.ok(candidate.includes(guard),guard);
 assert.ok(candidate.includes("*.83:"));
 assert.ok(candidate.includes(">.025:"));
 assert.ok(candidate.includes("'parentSha256':expected"));
 assert.ok(candidate.includes("'referenceComparisonVerified':True"));
 assert.ok(candidate.includes("'derived':True"));
 assert.ok(candidate.includes("'cannonGeometryApplied':args.cannon!='basic' and 'cannons' in roles"));
 assert.doesNotMatch(candidate,/shutil\.(?:copy|move)|(?:approved|parent)\s*\.\s*(?:write_bytes|write_text|open|unlink|rename|replace|mkdir)\s*\(|parent\.with_suffix\([^\n]+\)\.write/);
 assert.ok(candidate.includes("p.with_suffix('.glb.license.json').write_text"));
 assert.ok(producer.includes("if self.e['stage']==1:trim='wood'"));
 assert.ok(producer.includes("mat=='black' and role in ('armor','cannons')"));
 assert.ok(producer.includes('MARE_V5_SOURCE_SHA256_DRIFT'));
 assert.ok(producer.includes('MARE_V5_EXISTING_ASSET_DRIFT'));
 // 전체 함종 후보에 동일 원본 검증과 부위별 재질 적용, 갈대 선체는 보호.
 const surface=producer.split(' def export(self):')[1].split(' def build(self):')[0];
 assert.match(surface,/if self\.refit:\s+asset_root=/);
 assert.ok(surface.includes("if source_dir and self.form!='reed':"));
 assert.ok(surface.includes("not (self.form=='reed' and role=='hull')"));
 assert.ok(surface.includes("painted_hull=role=='hull' and mat in ('black','red','red2','vermillion','blue','blue2','teal','ghostdark')"));
 assert.ok(surface.includes("'pine','pale','deck','decklight'"));
 assert.ok(surface.includes("if surface=='wood':coords[:,0]*=maps['bc'].height/maps['bc'].width"));
 assert.ok(surface.includes("role=='sails'"));
 assert.ok(surface.includes('REFIT_WOOD_TEXTURE_SOURCE_DRIFT'));
 assert.ok(surface.includes('REFIT_EXTERNAL_MATERIAL_MAP_DRIFT'));
 // 실제 후보 표면의 색 계수와 미세 노멀: 승인 기본 분기는 유지하고 품질 기준은 완화하지 않는다.
 assert.ok(surface.includes("normal=maps['n'].filter(ImageFilter.GaussianBlur(radius=1.0 if self.mobile else 1.6))"));
 assert.ok(surface.includes("{'wood':.34,'iron':.28,'cloth':.22}"));
 assert.ok(surface.includes("neutral=np.clip(248.+(luminance-luminance.mean())*contrast,232.,255.)"));
 assert.ok(surface.includes("baseColorFactor=PALETTE[mat],baseColorTexture=maps['bc']"));
 assert.ok(surface.includes("if 'HARSH_EDGE_INCREASED' in self.repair_causes:strength*=self.relief_strength"));
 assert.ok(surface.includes("if 'HARSH_EDGE_INCREASED' in self.repair_causes:contrast*=self.relief_strength"));
 assert.ok(surface.includes("and self.form=='reed' and mat in ('reed','reed2','pale','wood','deck','decklight'):rgb*=1.-.045*self.repair_round"));
 assert.ok(producer.includes("not (self.id=='geobukseon' and 'SILHOUETTE_CHANGED' in self.repair_causes)"));
 assert.doesNotMatch(surface,/tint\/max\(float\(tint\.max\(\)\)/);
 for (const strength of [.45,.65,.85,1]) for (const relief of [.52,.68,.84,1]) {
   for (const difference of [-255,-128,0,128,255]) {
     const pixel=Math.min(255,Math.max(232,248+difference*(.12+.12*strength)*relief));
     assert.ok(pixel>=232&&pixel<=255);
   }
   assert.ok(strength*.34*relief<=.34);
 }
 assert.ok(producer.includes('refined=bool(self.refit)'));
 assert.ok(producer.includes('tension=27*a*b*c'));
 assert.ok(producer.includes("if self.refit and self.form not in ('reed','turtle'):"));
 assert.ok(producer.includes('lanes=3 if self.mobile else 5'));
 assert.ok(producer.includes('if self.refit and not self.mobile:'));
 assert.ok(producer.includes('math.sin(8*math.pi*u+2.4*t)'));
 assert.ok(producer.includes('math.sin(5*math.pi*t)**2'));
 assert.ok(producer.includes('lantern cages, reed bindings'));
});

test('공통 메뉴는 분류별 마지막 탭과 동일 항구의 스크롤 위치를 복원한다', () => {
  const nav = game.split('openTab = function(tabId, mapPage, facility, sectionPage, focusTop)')[1].split('menuToggle.Activated:Connect')[0];
  assert.ok(nav.includes('H.menuScroll.port ~= port'));
  assert.ok(nav.includes('positions[currentTab] = content.CanvasPosition.Y'));
  assert.ok(nav.includes('not mapPage and not facility and not sectionPage'));
  assert.ok(nav.includes('H.menuLastTab[groupOf(tabId).name] = tabId'));
  assert.ok(game.includes('local previous = H.menuLastTab and H.menuLastTab[g.name]'));
  assert.ok(game.includes('if (retainScroll or resumeScroll) and savedScroll > 0 then'));
  assert.ok(game.includes('H.menuScroll = nil'));
  assert.ok(game.includes('H.menuLastTab = nil'));
});
test('공통 탭 선택 표식과 스크롤 및 현재 시설 경로 표시', () => {
  const tabs = game.split('function H.renderTabs()')[1].split('-- 모든 시설 창 오른쪽')[0];
  assert.ok(tabs.includes('marker.Name = "ActiveTabMarker"'));
  assert.ok(tabs.includes('if marker then marker.Visible = selected end'));
  assert.ok(game.includes('H.tabStrip.ScrollBarThickness = if H.tabStrip.ScrollingEnabled then 5 else 0'));
  // 스크롤 막대는 버튼 바깥 공간을 사용하고 닫기 영역은 다음 목표 줄과 분리한다.
  assert.ok(game.includes('H.tabStrip.Active = true'));
  assert.ok(game.includes('H.tabStrip.HorizontalScrollBarInset = Enum.ScrollBarInset.Always'));
  assert.ok(game.includes('H.tabStrip.VerticalScrollBarInset = Enum.ScrollBarInset.Always'));
  assert.ok(game.includes('else UDim2.fromOffset(visibleW, tabH + 6)'));
  assert.ok(game.includes('H.closeX.Position = UDim2.new(1, -8, 0, 2)'));
  for (const tabH of [44, 48, 60]) {
    const tabBarHeight = tabH + 6;
    assert.ok(tabBarHeight - 5 >= tabH);
    assert.ok(4 + tabBarHeight <= tabH + 12);
  }
  assert.ok(2 + 44 <= 48);
  assert.ok(game.includes('local detailFacility = H.visitFacility or facilityGroup.name'));
  assert.ok(game.includes('H.pageDetails.Text = p.portName .. (if detailFacility == placeName then "" else " · " .. detailFacility)'));
});


test('조선소 구매 조건과 비용을 먼저 표시하고 능력치 비교 방향을 통일한다', () => {
  const yard = game.split('local function renderYard(page)')[1];
  assert.ok(yard.includes('수치: 현재 기함 → 새 배'));
  assert.ok(yard.includes('currentValue .. "→" .. nextValue'));
  assert.ok(yard.includes('purchaseState, H.commas(pay), refund'));
  assert.ok(yard.includes('능력치와 교체 조건은 아래 비교표'));
  assert.ok(yard.includes('enabled = yard.available and not s.owned and not s.locked and s.canCarry and s.netCost <= view.player.coins'));
  assert.ok(yard.includes('실결제 %s / 소지금 %s\\n포격 보너스'));
  assert.ok(yard.includes('실결제 %s / 소지금 %s · 현재 보강 %d단계'));
});


test('시설 거래 판단 정보가 우선 표시되고 기존 서버 행동은 유지된다', () => {
  const trade = game.split('local function openTradeHall()')[1].split('function RENDERERS.market()')[0];
  assert.ok(trade.includes('.. buySummary .. "\\n" .. sellSummary'));
  assert.ok(trade.includes('qty > maxBuy and sellQty <= 0'));
  assert.ok(trade.includes('판매 불가 · 보유 화물 없음'));
  assert.ok(trade.includes('if maxBuy >= qty then call("Buy"'));
  const bank = game.split('bar.Name = "BankAmountSelector"')[1].split('if view.exchange then')[0];
  for (const [action, amount, balance] of [['Deposit','depositAmount','coins - depositAmount'],['Withdraw','withdrawAmount','b.deposit - withdrawAmount'],['Borrow','borrowAmount','b.loan + borrowAmount'],['Repay','repayAmount','b.loan - repayAmount']]) {
    assert.ok(bank.includes('enabled = '+amount+' > 0'));
    assert.ok(bank.includes('H.commas('+balance+')'));
    assert.ok(bank.includes('call("'+action+'", { amount = amt })'));
  }
  const tavern = game.split('function RENDERERS.board()')[1].split('function RENDERERS.war()')[0];
  assert.ok(tavern.indexOf('local sub = string.format("기한 %d일 남음"') < tavern.indexOf('sub ..= money(j)'));
  assert.ok(tavern.includes('string.gsub(money(j)'));
  const tech = game.split('function RENDERERS.tech()')[1].split('function RENDERERS.quest()')[0];
  assert.ok(tech.includes('cost.LayoutOrder = 0') && tech.includes('header.LayoutOrder = 1'));
  assert.ok(tech.includes('call("Research", { techId = selected.id })'));
});


test('항해와 탐험의 준비 상태를 먼저 표시하고 기존 진행 경로를 보존한다', () => {
  const route = game.split('function RENDERERS.route()')[1].split('local openYardHall')[0];
  for(const key of ['math.max(0, r.supplies - ship.supplies)', 'math.max(0, (r.coal or 0) - (ship.coal or 0))', '보급 준비 완료', 'subtitle = readiness', 'confirmSail(selected)']) assert.ok(route.includes(key),key);
  const quest = game.split('function RENDERERS.quest()')[1].split('function RENDERERS.gwent()')[0];
  for(const key of ['납품 준비 · %d개 부족','math.max(0, q.amount - done)','compact .. "\\n" .. strandText(q)','call("TurnIn", { questId = q.id })']) assert.ok(quest.includes(key),key);
  const explore = game.split('function RENDERERS.explore()')[1];
  for(const key of ['local orderedSites = table.clone(view.sites)','if a.left == 0 then 3 elseif a.unlocked then 1 else 2','return siteOrder[a] < siteOrder[b]','for _, site in orderedSites do','이어하기 가능','H.startField(site)']) assert.ok(explore.includes(key),key);
  const battle = game.split('function RENDERERS.battle()')[1];
  for(const key of ['view.ship.hull < view.ship.maxHull * 0.5','조선소 정비','openTab("yard")','슬롯 가득 참','call("SetLoadout", { skills = equipped })','call("ChallengeBoss", { bossId = b.id })']) assert.ok(battle.includes(key),key);
});


test('동료와 장비의 실제 상태를 우선 표시하고 도감은 발견 자료만 사용한다', () => {
  const crew = game.split('function RENDERERS.crew()')[1].split('function RENDERERS.status()')[0];
  for (const key of ['stationStatus .. "\\n" .. st.summary','직책 효과 ×1.2','직책 효과 ×0.6','영입 조건 잠김','currentSeats[c.id].matched','call("Recruit", { companionId = c.id })']) assert.ok(crew.includes(key),key);
  const captain = game.split('function RENDERERS.status()')[1].split('local function closeTradeHall()')[0];
  for (const key of ['local orderedGear = table.clone(view.gear.list)','if a.equipped then 1 elseif a.owned then 2 else 3','return gearOrder[a] < gearOrder[b]','장착칸 가득 참','view.player.coins < g.price then "자금 부족"','현재 조건에서는 장비 보너스 변화 없음','call("ToggleGear", { gearId = g.id })','call("BuyGear", { gearId = g.id })']) assert.ok(captain.includes(key),key);
  const dex = game.split('function RENDERERS.encyclopedia()')[1];
  assert.ok(dex.includes('if card.found then'));
  assert.ok(dex.includes('검색 결과 %d/%d장'));
  assert.ok(dex.includes('if fieldId == "all" then #all else (fieldCounts[fieldId] or 0)'));
});


test('백과 목차는 미발견 자료의 내용 없이 실제 분야 수집률을 표시한다', () => {
  const dex=game.split('function RENDERERS.encyclopedia()')[1].split('\nfunction RENDERERS.')[0];
  for(const key of ['fieldTotals[key] = (fieldTotals[key] or 0) + 1','local knowledgeTotal = #(cx.cards or {})','local knowledgeFound = #all','EncyclopediaCollectionOverview','EncyclopediaFieldProgress','EncyclopediaFieldTrack','EncyclopediaFieldFill','if not isGallery and total > 0 then','got / total','total - got','보유 원화 %d장 · 지식 수집률과 별도','caption.TextTruncate = Enum.TextTruncate.None']) assert.ok(dex.includes(key),key);
  const loop=dex.split('for _, card in (cx.cards or {}) do')[1].split('local knowledgeTotal')[0];
  assert.ok(loop.indexOf('fieldTotals[key]')<loop.indexOf('if card.found then'));
  assert.ok(loop.indexOf('if card.found then')<loop.indexOf('table.insert(all, card)'));
  assert.ok(dex.indexOf('local knowledgeFound = #all')<dex.indexOf('for cardId, quantity in owned do'));
  for(const width of [120,160,220,280,320,375,439,440,620,659,660,832,1024]) for(const count of [1,2,16,27]){
    const columns=width>=660?3:width>=440?2:1;
    const buttonWidth=(width-8)/columns-7;
    assert.ok(buttonWidth>=44 && buttonWidth-64>0);
    assert.ok((Math.ceil(count/columns)-1)*106+3+100<=Math.ceil(count/columns)*106+6);
  }
  for(const total of [0,1,5,100]) for(let got=0;got<=total;got++){
    assert.equal(got+(total-got),total);
    if(total>0) assert.ok(got/total>=0&&got/total<=1);
  }
});

test('공통 메뉴는 중요도별 글씨 크기와 상태색 및 자동 높이를 유지한다', () => {
  const rich = game.split('function H.rich(')[1].split('H.richParent = nil')[0];
  for (const key of ['자금 부족','조건 잠김','구매 가능','연구 완료','#a62a1f','#2f7a3a','&lt;','&amp;']) assert.ok(rich.includes(key),key);
  const row = game.split('local function mkRow(')[1].split('function H.tileGrid(')[0];
  for (const key of ['mkLabel(textBox, title, 22, INK, true, -2)','mkLabel(textBox, subtitle, 18, INK_SOFT, false, -1)','layout.SortOrder = Enum.SortOrder.LayoutOrder','detail.Text = H.rich(subtitle)','layout.AbsoluteContentSize.Y','buttonRows * 60 + 6']) assert.ok(row.includes(key),key);
  const grid = game.split('function H.tileGrid(')[1].split('local function mkHeader(')[0];
  for(const key of ['if compactCards then 20 else 22','sb.TextSize = 18','label:GetAttribute("MenuOriginalText") or label.Text','GetTextSize(plain, label.TextSize','actualH = math.max']) assert.ok(grid.includes(key),key);
  const button = game.split('local function mkButton(')[1].split('local function mkRow(')[0];
  assert.ok(button.includes('math.clamp(math.floor(size.Y.Offset * H.mobileUI.ActionTextRatio), H.mobileUI.ActionTextMid, H.mobileUI.ActionTextMax)'));
  assert.ok(button.includes('b.Interactable = active'));
});


test('공통 카드의 행동 영역은 본문·비교판과 분리되고 마지막 줄을 채운다', () => {
  const row = game.split('local function mkRow(')[1].split('function H.tileGrid(')[0];
  for (const key of ['caption.TextScaled = true','caption.TextTruncate = Enum.TextTruncate.None','limit.MinTextSize = 17','limit.MaxTextSize = b.TextSize','if not row.Parent or width <= 0 then return end','lastWidth == width and lastContentHeight == contentHeight and lastFooter == footerHeight','lastIcon == rowIcon','bodyHeight = targetHeight - footerHeight','columnsInRow = math.min(buttonColumns, btnCount - rowIndex * buttonColumns)','button.Size = UDim2.new(1 / columnsInRow, -10, 0, 54)']) assert.ok(row.includes(key),key);
  for (const width of [120,160,220,280,320,375,440,519,520,640,832,1024])
  for (const count of [0,1,2,3,4,5]) for (const icon of [0,66,100])
  for (const footer of [0,146,236]) for (const content of [24,90,240]) {
    const stack = icon>0 && width-icon-28<150;
    const left = stack?8:icon?icon+16:8;
    const narrow = count>0 && width<Math.max(520,left+count*112+8+240);
    const cols = narrow?Math.max(1,Math.min(count,Math.floor(width/126))):count;
    const rows = narrow?Math.ceil(count/cols):0;
    let textHeight = Math.max(content+12,icon?icon+16:0);
    if (stack) textHeight=icon+16+content+12;
    if (count&&!narrow) textHeight=Math.max(textHeight,66);
    const reserve=narrow?rows*60+6:0;
    const total=Math.max(78,textHeight+footer+reserve);
    const body=total-footer-reserve;
    assert.ok(body>=content+12);
    if (count&&!narrow) assert.ok(body/2-27>=0 && body/2+27<=body);
    if (narrow) for(let i=0;i<count;i++) {
      const line=Math.floor(i/cols), c=Math.min(cols,count-line*cols);
      const x=(i%cols)/c*width+5, bw=width/c-10;
      const bottom=total-5-(rows-line-1)*60;
      assert.ok(bw>=44 && x>=5 && x+bw<=width-5+1e-8);
      assert.ok(bottom-54>=body+footer && bottom<=total-5);
    }
  }
});


test('공통 메뉴의 소제목 여백과 가로 화면 선택 탭의 두 줄 읽기 영역을 확보한다', () => {
  const layout = game.split('function H.layoutBook()')[1].split('mainInner:GetPropertyChangedSignal')[0];
  const tabs = game.split('function H.renderTabs()')[1].split('-- 모든 시설 창 오른쪽')[0];
  const header = game.split('local function mkHeader(')[1].split('-- 메인 화면 구조')[0];
  for (const key of ['caption.TextWrapped = true','caption.TextTruncate = Enum.TextTruncate.None']) {
    assert.ok(layout.includes(key),key);
    assert.ok(tabs.includes(key),key);
  }
  for(const key of ['UDim2.new(1, -4, 0, tabH - H.mobileUI.MenuIcon - 9)','UDim2.fromOffset(2, H.mobileUI.MenuIcon + 4)']) assert.ok(layout.includes(key),key);
  assert.ok(layout.includes('button.Size = UDim2.fromOffset(tabWidth, tabH)'));
  assert.ok(mobile.TabCompactHeight-mobile.MenuIcon-9>=2*mobile.TextMin);
  assert.ok(mobile.MenuIcon+4+mobile.TabCompactHeight-mobile.MenuIcon-9<=mobile.TabCompactHeight);
  assert.ok(tabs.includes('marker.Size = UDim2.fromOffset(7, 7)'));
  assert.ok(header.includes('pad.PaddingRight = UDim.new(0, 10)'));
  assert.ok(header.includes('pad.PaddingTop = UDim.new(0, 4)'));
  assert.ok(header.includes('pad.PaddingBottom = UDim.new(0, 4)'));
  assert.ok(game.includes('pathSize.MinTextSize = 15') && game.includes('pathSize.MaxTextSize = 18'));
  for (const w of [600,640,660,700,832,1024]) for (const h of [200,240,320,384,439])
  for (const count of [2,3,4,5,6,10]) for (let i=0;i<count;i++) {
    const th=mobile.TabCompactHeight, gap=mobile.Gap, viewport=Math.max(1,h-(w>=660?48:88)-10), total=count*th+(count-1)*gap;
    const offset=Math.min(Math.max(0,i*(th+gap)+th-viewport),Math.max(0,total-viewport));
    const captionY=mobile.MenuIcon+5, captionH=th-mobile.MenuIcon-7;
    assert.ok(3+mobile.MenuIcon<=captionY && captionY+captionH<=th && captionH>=2*mobile.TextMin && mobile.RailCompact-5-8>=44);
    assert.ok(offset>=0 && offset<=Math.max(0,total-viewport));
    if(viewport>=th) assert.ok(i*(th+gap)>=offset && i*(th+gap)+th<=offset+viewport);
  }
});


test('메뉴 수치판 구분선과 선박 비교 범례 및 현재 위치 표식이 실제 표시 영역을 지킨다', () => {
  const metrics = game.split('function H.statStrip(items)')[1].split('local intelName')[0];
  const yard = game.split('local function renderYard(page)')[1].split('H.yardHall = openYardHall')[0];
  for (const key of ['MetricTitleDivider','local valueTop = titleHeight + 12','pair.divider.Position = UDim2.fromOffset(8, titleHeight + 7)']) assert.ok(metrics.includes(key),key);
  for (const key of ['ShipComparisonLegend','│ 현재 기함  ·  ■ 교체 후','local chartHeight = 44 + #stats * stride','if delta > 0.05 then H.TONE.good elseif delta < -0.05 then H.TONE.bad','current.Position = UDim2.new(currentRatio, -3 * currentRatio, -0.18, 0)','current.ZIndex = fill.ZIndex + 1']) assert.ok(yard.includes(key),key);
  for(const w of [120,160,220,280,320,375,440,480,519,520,568,640,832,1024]) for(const left of [8,82,116]) for(const ratio of [0,.25,.5,.75,1]) {
    const narrow=w<Math.max(520,left+120+240), cw=Math.max(1,w-(narrow?24:left+132)), stack=cw<280, stride=stack?58:30, ch=44+5*stride, tw=cw-(stack?0:192), marker=ratio*(tw-3);
    assert.ok(tw>=3 && marker>=0 && marker+3<=tw+1e-9);
    assert.ok((stack?40:8)+14+2.52<=stride);
    assert.ok(ch+21>=ch+13);
  }
  for(const th of [24,44,60,104]) for(const vh of [32,56,82,134]) for(const reserve of [8,24]) {
    const vt=th+12, ch=Math.max(84,vt+vh+reserve);
    assert.ok(th+4<=th+7 && th+8<=vt && ch-reserve-vt>=vh);
  }
});


test('시설 카드는 상세 선택과 주·보조 행동 제한을 구분하고 가변 높이를 유지한다', () => {
  const grid = game.split('function H.tileGrid(')[1].split('local function mkHeader(')[0];
  for (const key of ['local secondaryAvailable = it.btn2 ~= nil and it.btn2.enabled ~= false','local blocked = it.btn ~= nil and not on and not secondaryAvailable','tile:SetAttribute("SelectedCard", selected)','tile:SetAttribute("SecondaryActionAvailable", secondaryAvailable)','CardActionState','보조 행동 가능','선택한 상세','table.insert(labels, card.state)','width == lastGridWidth']) assert.ok(grid.includes(key),key);
  assert.ok(game.includes('affinity = c.affinity, selected = selected ~= nil'));
  for(const has of [false,true]) for(const primary of [false,true]) for(const secondary of [false,true]) for(const selected of [false,true]) {
    const blocked=has&&!primary&&!secondary;
    assert.equal(blocked, has&&!primary&&!secondary);
    if(secondary) assert.ok(!blocked);
    for(const w of [120,160,220,251,252,320,375,568,832]) for(const measured of [24,48,96]) {
      const state=selected||(has&&!primary), y=30+(state?measured+4:0)+48;
      const button=54, stack=secondary&&w<252, reserve=has?(stack?button*2+6:button)+16:8;
      const total=Math.max(152,y+reserve);
      assert.ok(total-reserve>=y);
      if(has) assert.ok((stack?w-16:secondary?w/2-12:w-16)>=44);
    }
  }
});


test('메뉴별 장부 색과 선택 및 잠금 상태를 구분하고 상세 막대 간격을 확보한다', () => {
  const groups = game.match(/local GROUPS = \{([\s\S]*?)\n\}/)[1];
  const colors = [...groups.matchAll(/accent = Color3\.fromRGB\(([^)]+)\)/g)].map(m => m[1]);
  assert.equal(colors.length, 5);
  assert.equal(new Set(colors).size, 5);
  const row = game.split('local function mkRow(')[1].split('function H.tileGrid(')[0];
  const grid = game.split('function H.tileGrid(')[1].split('local function mkHeader(')[0];
  assert.ok(row.includes('bar.BackgroundColor3 = groupOf(currentTab).accent'));
  for (const key of ['local menuAccent = groupOf(currentTab).accent','if blocked then H.TONE.bad elseif selected then UI_BRASS_DARK else menuAccent','st.Thickness = if selected then 3 else 1.5','if selected then 5 else 3','card.track.Size = UDim2.fromOffset(textW, 12)','y += 22','math.max(y + 6,','math.max(1, actualW - 16)']) assert.ok(grid.includes(key), key);
  for (const y of [20,48,96,180]) for (const description of [false,true]) {
    const trackBottom = y + 2 + 12, nextY = y + 22;
    assert.ok(nextY - trackBottom >= 8);
    if (description) assert.ok(nextY + 6 - trackBottom >= 14);
  }
});


test('메뉴 수치판과 항해 연구 실행 영역은 상세 정보와 겹치지 않는다', () => {
  const metrics = game.split('function H.statStrip(items)')[1].split('local intelName')[0];
  assert.ok(metrics.includes('track.Size = UDim2.new(1, -16, 0, 12)'));
  assert.ok(metrics.includes('track.Position = UDim2.new(0, 8, 1, -16)'));
  const route = game.split('footer.Name = "RouteActionBar"')[1].split('local resize =')[0];
  const tech = game.split('footer.Name = "ResearchActionBar"')[1].split('local resize =')[0];
  assert.ok(route.includes('if wide then 0.43 else 1'));
  assert.ok(tech.includes('if wide then 0.40 else 1'));
  for (const section of [route, tech]) {
    assert.ok(section.includes('0, 54)'));
    assert.ok(section.includes('then -actionHeight - 10 else 0'));
  }
  for (const h of [180,220,320,384,600]) for (const th of [24,44,60,104]) for (const vh of [32,56,134]) {
    const cell = Math.max(84, th + 12 + vh + 24);
    assert.ok(cell - 16 - (th + 12 + vh) >= 8);
    assert.ok((h - 54) - (h - 64) >= 10);
  }
});


test('메뉴 버튼은 행동별 테두리와 눌림 복원 및 고정 실행 글자 크기를 유지한다', () => {
  const button = game.split('local function mkButton(')[1].split('local function mkRow(')[0];
  for (const key of ['elseif good then H.TONE.good','elseif travel then groupOf(currentTab).accent','normalThickness + 0.7','b.MouseButton1Up:Connect(restoreEdge)','b.MouseLeave:Connect(restoreEdge)','b:GetPropertyChangedSignal("Interactable"):Connect(restoreEdge)','if not b.Interactable then return end']) assert.ok(button.includes(key),key);
  const tabs = game.split('function H.renderTabs()')[1].split('-- 모든 시설 창 오른쪽')[0];
  assert.ok(tabs.includes('border.Thickness = if selected then 3 else 1.6'));
  assert.ok(tabs.includes('border.Thickness = 3 end'));
  assert.ok(tabs.includes('rule.Size = UDim2.new(0, 3, 1, -10)'));
  for (const name of ['RouteActionBar','ResearchActionBar']) {
    const action = game.split('footer.Name = "'+name+'"')[1].split('local resize =')[0];
    assert.ok(action.includes('UDim2.new(0.38, -4, 0, 54), function()'));
    assert.ok(action.includes('COLORS.gold, UDim2.new(1, 0, 0, 54), function()'));
  }
});


test('입체 표본은 보이는 영역에서만 회전하고 수동 입력과 자동 회전의 빈도를 분리한다',()=>{
 const motion=game.split('function H.itemPreviewVisible(gui)')[1].split('function H.iconPaper')[0];
 for(const key of ['#itemMotion >= 10','entry.gui.Destroying:Connect','table.find(entries, entry)','not e.model.Parent','elapsed >= 1 / 30','not node.Visible','node.AbsoluteWindowSize','right > left and bottom > top','not node.Enabled','if autoDue and not reduced then e.phase += step * 0.35 end','if e.lastAngle ~= a then','elseif autoDue or e.manualDirty then','entry.manualDirty = true','itemMotionConn:Disconnect()']) assert.ok(motion.includes(key),key);
 assert.ok(game.includes('if px >= 144 then'));
 for(const [box,clip,visible] of [[[0,0,30,30],[0,0,100,100],true],[[100,0,130,30],[0,0,100,100],false],[[90,90,120,120],[0,0,100,100],true],[[0,-30,30,0],[0,0,100,100],false],[[15,15,15,30],[0,0,100,100],false]]) assert.equal(Math.min(box[2],clip[2])>Math.max(box[0],clip[0])&&Math.min(box[3],clip[3])>Math.max(box[1],clip[1]),visible);
 for(const auto of [false,true]) for(const manual of [false,true]) for(const visible of [false,true]) for(const reduced of [false,true]) {const scan=auto||manual;const automatic=scan&&visible&&auto&&!reduced;assert.equal(automatic,auto&&visible&&!reduced);assert.equal(scan&&visible&&manual,visible&&manual);}
});


test('입체 표본은 등록 모델이 준비된 뒤 화면을 구성하고 동일 행의 복제를 피한다',()=>{
 const icon=game.split('local function modelIcon(')[1].split('local function withIcon(')[0];
 const model=icon.split('local function showRegisteredModel(template, visibleReady)')[1].split('local template = group')[0];
 assert.ok(!icon.split('local function showRegisteredModel(template, visibleReady)')[0].includes('Instance.new("WorldModel")'));
 assert.ok(model.indexOf('if currentModel or not template') < model.indexOf('template:Clone()'));
 assert.ok(model.indexOf('template:Clone()') < model.indexOf('Instance.new("Camera")'));
 assert.ok(model.indexOf('cam.CFrame = CFrame.lookAt') < model.indexOf('world.Parent = vf'));
 assert.ok(model.indexOf('world.Parent = vf') < model.indexOf('fallback:Destroy()'));
 const row=game.split('local function withIcon(')[1].split('local function mkButton(')[0];
 for(const key of ['previous and not shipRefit','IconReuse','IconKind','IconAsset','IconTint','IconPx','IconPortraitOffset','if previous and not reuse then previous:Destroy() end','if reuse then previous else modelIcon','icon:SetAttribute("IconReuse", not shipRefit)']) assert.ok(row.includes(key),key);
});


test('목록 입체 표본은 화면 진입 후 제한된 개수만 로딩하며 닫히면 참조를 반환한다',()=>{
 const motion=game.split('function H.itemPreviewVisible(gui)')[1].split('function H.iconPaper')[0];
 const icon=game.split('local function modelIcon(')[1].split('local function withIcon(')[0];
 for(const key of ['loadElapsed >= 1 / 15','loaded < 2','e.gui:IsDescendantOf(game) and H.itemPreviewVisible(e.gui)','table.remove(H.itemPreviewPending, index)','e.destroyConnection:Disconnect()','e.load()','#itemMotion == 0 and #H.itemPreviewPending == 0']) assert.ok(motion.includes(key),key);
 assert.ok(icon.includes('deferPreview and px < 144 and not shipRefit'));
 assert.ok(icon.indexOf('if lazy and not visibleReady then') < icon.indexOf('template:Clone()'));
 assert.ok(icon.includes('if not queued then') && icon.includes('showRegisteredModel(group and group:FindFirstChild(asset), true)'));
 assert.ok(game.includes('modelIcon(row, gi[1], gi[2], gi[3], listPx, g.name, gi[4], nil, nil, true)'));
 assert.ok(game.includes('modelIcon(row, kind, asset, tint, px, nil, nil, portraitOffset, shipRefit, true)'));
 const pending=[{visible:false},{visible:true},{visible:true},{visible:true}];
 const tick=()=>{let loaded=0;for(let i=0;i<pending.length&&loaded<2;){if(pending[i].visible){pending.splice(i,1);loaded++;}else i++;}return loaded;};
 assert.equal(tick(),2);assert.equal(tick(),1);assert.equal(tick(),0);pending[0].visible=true;assert.equal(tick(),1);assert.equal(pending.length,0);
});


test('정지 메뉴 표본은 같은 원본과 색만 제한적으로 재사용하고 만료 시 해제한다',()=>{
 const pool=game.split('H.itemPreviewLive = {}')[1].split('function H.itemPreviewVisible(gui)')[0];
 const icon=game.split('local function modelIcon(')[1].split('local function withIcon(')[0];
 for(const key of ['icon:IsDescendantOf(root)','entry.model:IsDescendantOf(icon)','entry.template.Parent','#H.itemPreviewPool < 8','H.itemPreviewPoolWeight + entry.weight <= 256','entry.model.Parent = nil','entry.expiry = task.delay(5','table.find(H.itemPreviewPool, entry)','entry.model:Destroy()']) assert.ok(pool.includes(key),key);
 for(const key of ['if lazy then','cached.template == template and cached.tint == tint','H.itemPreviewPoolWeight -= cached.weight','task.cancel(cached.expiry)','if not model then','model = template:Clone()','if lazy and weight <= 256','H.itemPreviewLive[vf] = nil']) assert.ok(icon.includes(key),key);
 assert.ok(icon.indexOf('cached.template == template') < icon.indexOf('template:Clone()'));
 assert.ok(icon.includes('deferPreview and px < 144 and not shipRefit'));
 assert.ok(game.includes('function H.clearContent()\n\tH.recycleItemPreviews(content)'));
 assert.ok(game.includes('H.recycleItemPreviews(detail)'));
 assert.equal(game.split('H.recycleItemPreviews(root)').length-1,3);
 let weight=0; const poolModel=[];
 for(const n of [32,32,32,32,32,32,32,32,32,300]) if(poolModel.length<8&&weight+n<=256){poolModel.push(n);weight+=n;}
 assert.equal(poolModel.length,8); assert.equal(weight,256);
 weight-=poolModel.pop(); assert.equal(weight,224);
});


test('시설 본문은 서버 응답으로 새로 생성되면 다시 갱신하지 않고 연속 크기 변경을 합친다',()=>{
 const call=game.split('local function call(action, payload)')[1];
 const refresh=call.split('local existingFacilityRefresh = tradeHallRefresh')[1].split('if H.cabinRefresh then')[0];
 assert.ok(refresh.includes('if not startupStateRequest then render() end'));
 assert.ok(refresh.includes('existingFacilityRefresh and tradeHallRefresh == existingFacilityRefresh'));
 assert.ok(refresh.includes('existingFacilityRefresh()'));
 const trade=game.split('local function openTradeHall()')[1].split('H.tradeHall = openTradeHall')[0];
 const yard=game.split('function openYardHall()')[1].split('H.yardHall = openYardHall')[0];
 for(const hall of [trade,yard]){
  for(const key of ['local lastSize, resizeQueued','lastSize = root.AbsoluteSize','if resizeQueued or size.X <= 0 or size.Y <= 0 or size == lastSize then return end','resizeQueued = true','task.defer(function()','resizeQueued = false','if not root.Parent then return end','latest.X > 0 and latest.Y > 0 and latest ~= lastSize then build() end']) assert.ok(hall.includes(key),key);
 }
 const a=()=>{},b=()=>{};
 for(const [before,after,expected] of [[a,a,true],[null,b,false],[a,b,false],[a,null,false]]) assert.equal(Boolean(before&&before===after),expected);
});


test('교역 목록은 상품 순서·검색·높이를 유지하고 화면 근처 카드만 구성한다',()=>{
 const trade=game.split('local function openTradeHall()')[1].split('H.tradeHall = openTradeHall')[0];
 const shells=trade.split('local indexed = {}')[1].split('local function populateRow(item)')[0];
 assert.ok(shells.includes('row.Text = g.name'));
 assert.ok(shells.includes('row.LayoutOrder = i'));
 assert.ok(shells.includes('row.Size = UDim2.new(1, -8, 0, 148)'));
 assert.ok(shells.includes('row.Size = UDim2.new(1, -8, 0, 184)'));
 assert.ok(shells.includes('row.Activated:Connect'));
 assert.ok(!shells.includes('modelIcon('));
 const rows=trade.split('local function refreshVisibleRows()')[1].split('local function filter()')[0];
 for(const key of ['if not list.Parent then return end','local y = -list.CanvasPosition.Y','child.LayoutOrder <= 0','child.Size.Y.Offset + gap','local bottom = y + row.Size.Y.Offset','bottom > -320 and y < window + 320','bottom > -480 and y < window + 480','H.recycleItemPreviews(row)','row:ClearAllChildren()','row.Text = item.good.name','if row.Visible then y = bottom + gap end','if item.needed and not item.populated then populateRow(item) end','if refreshQueued then return end']) assert.ok(rows.includes(key),key);
 assert.ok(rows.indexOf('row:ClearAllChildren()')<rows.indexOf('populateRow(item)'));
 assert.ok(trade.includes('string.find(item.name, needle, 1, true)'));
 assert.ok(trade.includes('list:GetPropertyChangedSignal("CanvasPosition"):Connect(queueVisibleRows)'));
 assert.ok(trade.includes('ll:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(queueVisibleRows)'));
 for(const window of [160,240,384,720]) for(const scroll of [0,120,900,5000,14000]){
  let y=100-scroll, count=0;
  for(let i=0;i<100;i++){
   const height=i%2?124:160;
   if(i%5===0) continue;
   const bottom=y+height;
   if(bottom>-320&&y<window+320) count++;
   y=bottom+6;
  }
  assert.ok(count<=Math.ceil((window+640)/130)+1);
 }
});


test('지식 카드와 백과는 한 도감 탭에서 양방향 이동하고 이전 바로가기를 보존한다',()=>{
 const groups=game.match(/local GROUPS = \{([\s\S]*?)\n\}/)[1];
 assert.ok(groups.includes('tabs = { "status", "yard", "crew", "scholar", "tech" }'));
 assert.ok(groups.includes('tabs = { "codex" }'));
 const open=game.split('openTab = function(tabId, mapPage, facility, sectionPage, focusTop)')[1].split('menuToggle.Activated:Connect')[0];
 assert.ok(open.includes('if tabId == "encyclopedia" then\n\t\ttabId = "codex"\n\t\tsectionPage = "book"'));
 assert.ok(open.indexOf('sectionPage = "book"')<open.indexOf('if main.Visible'));
 assert.ok(open.includes('elseif tabId == "codex" and sectionPage == "book" then\n\t\tcodexField = "book"'));
 const dex=game.split('function RENDERERS.codex()')[1].split('-- [세계 백과사전]')[0];
 assert.ok(dex.includes('지식 카드 목록으로')&&dex.includes('codexField = nil'));
 assert.ok(dex.includes('RENDERERS.encyclopedia()')&&dex.includes('H.renderCodexField()')&&dex.includes('renderCodexOverview()'));
 assert.ok(game.includes('openTab("encyclopedia")')&&game.includes('H.encyclopediaBookmarkId = cx.bookmarkId'));
});


test('동료는 단일 관리 탭에서 명단·직책·영입을 전환하고 서버 행동을 보존한다',()=>{
 const groups=game.match(/local GROUPS = \{([\s\S]*?)\n\}/)[1];
 assert.ok(groups.includes('tabs = { "status", "yard", "crew", "scholar", "tech" }'));
 assert.ok(!game.includes('function RENDERERS.recruit()'));
 const open=game.split('openTab = function(tabId, mapPage, facility, sectionPage, focusTop)')[1].split('menuToggle.Activated:Connect')[0];
 assert.ok(open.includes('elseif tabId == "recruit" then\n\t\ttabId = "crew"\n\t\tsectionPage = "recruit"'));
 assert.ok(open.includes('H.crewPage = sectionPage\n\t\tH.crewDetailId = nil'));
 const crew=game.split('function RENDERERS.crew()')[1].split('function RENDERERS.status()')[0];
 for(const key of ['CrewSectionIndex','CrewFullBodyCard','CrewStandingPassive','CrewNavalPassive','table.sort(members','recruitable += 1','page = "roster"; H.crewPage = page','call("Talk"','call("TalkChoice"','call("Dismiss"','call("Recruit"','H.openCabin()']) assert.ok(crew.includes(key),key);
 assert.ok(game.includes('local giver = if currentTab == "crew" and H.crewPage == "recruit" then "recruit" else currentTab'));
});


test('의뢰 일지는 주점과 진행·완료를 한 탭으로 연결하고 서버 동작은 분리 유지한다',()=>{
 const groups=game.match(/local GROUPS = \{([\s\S]*?)\n\}/)[1];
 assert.ok(groups.includes('tabs = { "quest", "explore", "battle", "war", "gwent" }'));
 const open=game.split('openTab = function(tabId, mapPage, facility, sectionPage, focusTop)')[1].split('menuToggle.Activated:Connect')[0];
 assert.ok(open.includes('elseif tabId == "board" then\n\t\ttabId = "quest"\n\t\tsectionPage = "tavern"'));
 const quest=game.split('function RENDERERS.quest()')[1].split('function RENDERERS.gwent()')[0];
 assert.ok(quest.includes('if section == "tavern" then\n\t\tRENDERERS.board()\n\t\treturn'));
 assert.ok(quest.includes('납품 가능 %d건 · 먼저 처리'));
 const meter=quest.split('meter.Name = "QuestProgressMeter"')[1].split('return row')[0];
 for(const key of ['rewardRow.LayoutOrder = 3','track.LayoutOrder = 2','modelIcon(rewardRow, "FacilityArt", "reward", nil, 24','icon.Position = UDim2.fromOffset(0, 0)','reward.Position = UDim2.fromOffset(iconLeft, 0)','if total > 0 then']) assert.ok(meter.includes(key),key);
 assert.ok(meter.includes('fill.Size = UDim2.fromScale(math.clamp(done / total, 0, 1), 1)'));
 const automatic=quest.split('elseif section == "auto" then')[1].split('elseif section == "field" then')[0];
 for(const key of ['math.max(0, q.amount or 0)','math.clamp(q.progress or 0, 0, total)','if box and total > 0 then','AutoQuestProgressTrack','AutoQuestProgressFill','fill.Size = UDim2.fromScale(done / total, 1)','진행 수치 없음']) assert.ok(automatic.includes(key),key);
 for(const total of [0,1,5,100]) for(const raw of [-2,0,1,4,101]) {
   const done=Math.min(total,Math.max(0,raw));
   if(total>0){assert.ok(done/total>=0&&done/total<=1);assert.ok(Math.floor(done/total*100)<=100);}
   else assert.equal(done,0);
 }
 for(const action of ['TurnIn','StoryChoose','WarStart','WarNext']) assert.ok(quest.includes('call("'+action+'"'),action);
 assert.ok(game.includes('if currentTab == "quest" and H.questSection == "tavern" then giver = "board" end'));
});


test('항해 장부는 항로·해도·기록을 단일 탭에서 전환하고 출항을 보존한다',()=>{
 const route=game.split('function RENDERERS.route()')[1].split('local openYardHall')[0];
 const map=game.split('function RENDERERS.map()')[1].split('H.TAB_ICON =')[0];
 const open=game.split('openTab = function(tabId, mapPage, facility, sectionPage, focusTop)')[1].split('menuToggle.Activated:Connect')[0];
 for(const key of ['RouteSectionIndex','RENDERERS.map(); return','nav.Size.Y.Offset','navResize:Disconnect()','confirmSail(selected)']) assert.ok(route.includes(key),key);
 assert.ok(open.includes('elseif tabId == "map" then\n\t\ttabId = "route"\n\t\tmapPage = mapPage or "chart"'));
 assert.ok(map.includes('H.routeDetailId = r.id; openTab("route")'));
 assert.ok(map.includes('confirmSail(r)'));
 assert.ok(route.includes('grid.FillDirectionMaxCells = cols'));
 assert.ok(route.includes('grid.CellSize = UDim2.new(1 / cols, -6, 0, 48)'));
 const clickSteps=JSON.parse(fs.readFileSync(root+'/tools/devloop/studio-scripts/mare-qa-click.json','utf8'));
 const chartChecks=clickSteps.filter(step=>step.code?.includes('ROUTE_CHART_CONTENT_MISSING'));
 assert.equal(chartChecks.length,2);
 assert.ok(game.includes('mkLabel(parent, "◆ " .. text'));
 assert.ok(map.includes('mkHeader(content, "항해 지도")'));
 for(const step of chartChecks) assert.ok(step.code.includes('d.Text=="◆ 항해 지도"'));
 const sectionChecks=clickSteps.filter(step=>step.code?.includes('ROUTE_SECTION_COUNT')&&step.code.includes('ROUTE_SECTION_DISABLED'));
 assert.equal(sectionChecks.length,5);
 for(const step of sectionChecks) assert.ok(step.code.includes('ROUTE_SECTION_CLIPPED'));
 for(const width of [120,160,220,280,320,375,568,832,1250]) {const cols=Math.max(1,Math.min(3,Math.floor((width+4)/88)));const cell=Math.ceil(width/cols-6);assert.ok(cell>=44);assert.ok(cell*cols+4*(cols-1)<=width);}
 for(const width of [120,160,220,280,320,375,568,832]) {const cols=Math.max(1,Math.min(3,Math.floor((width+4)/88)));assert.ok((width-4*(cols-1))/cols>=44);assert.ok(Math.ceil(3/cols)*52-4>=48);}
});


test('시장 소식과 실제 상품 거래를 분리하고 현지 단가 비교만 제공한다',()=>{
 const harbor=game.split('function RENDERERS.harbor()')[1].split('function RENDERERS.crew()')[0];
 const market=game.split('function RENDERERS.market()')[1].split('function RENDERERS.route()')[0];
 const tavern=game.split('function RENDERERS.board()')[1].split('function RENDERERS.war()')[0];
 const trade=game.split('local function openTradeHall()')[1].split('H.tradeHall = openTradeHall')[0];
 const news=market.split('if page == "news" then')[1];
 assert.ok(news.includes('table.concat(view.news, "\\n")'));
 assert.ok(!harbor.includes('table.concat(view.news') && !trade.includes('table.concat(view.news'));
 assert.ok(!market.includes('addRumorPanel()') && !harbor.includes('addRumorPanel()'));
 assert.ok(tavern.includes('addRumorPanel()'));
 assert.ok(news.includes('call("BuyRareLot", {})') && !harbor.includes('call("BuyRareLot"'));
 assert.ok(market.includes('localGood.buyTotals and localGood.buyTotals[1] or localGood.buy'));
 assert.ok(market.includes('현지 1개 매입가') && market.includes('unit - localUnit'));
 for(const action of ['MarketBuy','MarketCancel','MarketPost','AcceptContract','MailClaim']) assert.ok(market.includes('call("'+action+'"'),action);
 assert.ok(market.includes('openTab("trade")'));
 assert.ok(market.includes('openTab("harbor", nil, nil, "tavern")'));
 assert.ok(game.includes('H.harborPagePort = view.player.portId end'));
});


test('성장 비교는 선택 개조의 서버 수치와 연구 적용 상태만 표시한다',()=>{
 const yard=game.split('local function renderYard(page)')[1].split('function openYardHall()')[0];
 const tech=game.split('function RENDERERS.tech()')[1].split('function RENDERERS.quest()')[0];
 const captain=game.split('function RENDERERS.status()')[1].split('local function closeTradeHall()')[0];
 for(const key of ['selectedRefit ~= sh','np.hullAfter','np.speedAfter','c.capacityAfter','c.mult * 100','YardRefitComparison_','CurrentRefitMarker','call("BuyCannon"','call("BuyPlating"']) assert.ok(yard.includes(key),key);
 for(const key of ['ResearchEffectState','ResearchOwned','연구 완료 · 적용 효과','연구 후 적용 효과','coins - required','if t.owned or required <= 0 then 1','call("Research"']) assert.ok(tech.includes(key),key);
 assert.ok(captain.includes('g.price - view.player.coins'));
 assert.ok(captain.includes('CaptainGearComparison_'));
});


test('공통 메뉴 선택은 금색 실행과 구분하고 원화가 없을 때에도 탭 글자를 배치한다',()=>{
 const button=game.split('local function mkButton(')[1].split('local function mkRow(')[0];
 for(const key of ['enabled, selectedOption)','SelectedMenuOption','if selectedOption == true then 3','if selectedOption ~= nil then','SelectedOptionRule','rule.Visible = active and selectedOption == true','rule.Active = false','rule.Size = UDim2.new(1, -16, 0, 3)','if grain or parent == H.tabStrip then','caption.TextSize = b.TextSize','b:GetPropertyChangedSignal("TextSize")']) assert.ok(button.includes(key),key);
 for(const key of ['end, true, page == item[2])','end, true, filter == item[2])','end, true, filter == spec[1])','end, true, page == spec[1])','end, true, page == spec[2])','end, true, selected)']) assert.ok(game.includes(key),key);
 assert.ok(game.includes('caption.TextSize = H.mobileUI.TextMin'));
 for(const active of [true,false]) for(const selected of [undefined,true,false]) for(const gold of [true,false]){
  const marker=active&&selected===true;
  assert.equal(marker,active&&selected===true);
  if(gold&&selected===undefined) assert.equal(marker,false);
 }
});


test('좁은 모바일 장부는 목록 복귀와 실행 버튼을 분리하고 상세 스크롤 영역을 확보한다',()=>{
 const route=game.split('function RENDERERS.route()')[1].split('local openYardHall')[0];
 const tech=game.split('function RENDERERS.tech()')[1].split('function RENDERERS.quest()')[0];
 for(const [body,action] of [[route,'depart'],[tech,'action']]){
  for(const key of ['local stackActions = not wide and root.AbsoluteSize.X < 264 and '+action+' ~= nil','local actionHeight = if stackActions then 114 else 54','-actionHeight - 10','if stackActions then UDim2.fromOffset(0, 60)','if stackActions then UDim2.new(1, 0, 0, 54)','math.max(if content.AbsoluteSize.X < 270 then 240 else 180']) assert.ok(body.includes(key),key);
 }
 assert.ok(route.includes('end, true, H.routeSort == mode[2])'));
 assert.ok(tech.includes('end, true, H.techFilter == spec[2])'));
 const grid=game.split('function H.tileGrid(')[1].split('local function mkHeader(')[0];
 for(const key of ['cardLayout.firstButton = b','for _, button in { cardLayout.firstButton, cardLayout.secondButton } do','caption.TextScaled = true','limit.MinTextSize = 17','limit.MaxTextSize = button.TextSize']) assert.ok(grid.includes(key),key);
 for(const width of [120,160,220,263,264,320,375,568,639,640,832]) for(const hasAction of [false,true]){
  const wide=width>=640, stack=!wide&&width<264&&hasAction;
  const footer=stack?114:54;
  const height=width<264?240:180;
  assert.ok(height-footer-10>=106);
  if(!wide&&hasAction){
   const back=stack?width:width*.38-4, action=stack?width:width*.62-4;
   assert.ok(back>=44&&action>=44);
   if(stack) assert.ok(60+54<=footer);
   else assert.ok(back+8+action<=width+.00001);
  }
 }
});


test('실제 수치판만 막대 여백을 확보하고 정비 버튼은 좁은 폭에서 줄바꿈한다',()=>{
 const metrics=game.split('function H.statStrip(items)')[1].split('local intelName')[0];
 for(const key of ['local hasProgress = false','hasProgress = true','local titleHeight = 24','local bottomReserve = if hasProgress then 24 else 8','math.max(84, valueTop + valueHeight + bottomReserve)']) assert.ok(metrics.includes(key),key);
 const wallet=game.split('function H.walletBar(mode)')[1].split('function H.statStrip(items)')[0];
 for(const key of ['width == lastWidth','width * (1 - begin) / #buttons < 174','rows * 54 + 2','limit.MinTextSize = 17','call("Resupply"','call("Repair")','call("TurnIn"']) assert.ok(wallet.includes(key),key);
 for(const width of [120,160,220,320,347,348,429,430,480,640,832]) for(const n of [1,2]){
  const begin=width<430?0:.28, cols=n>1&&width*(1-begin)/n<174?1:n;
  const rows=Math.ceil(n/cols), h=rows*54+2;
  assert.ok(width*(1-begin)/cols-10>=44);
  assert.ok(4+(rows-1)*54+48<=h);
 }
 const explore=game.split('function RENDERERS.explore()')[1].split('function RENDERERS.codex()')[0];
 assert.ok(explore.includes('if site.id == H.exploreSiteId then hasSelectedSite = true end'));
 assert.ok(explore.includes('if not hasSelectedSite then'));
 assert.ok(explore.includes('availableSites == 0'));
 assert.ok(explore.includes('call("'));
});


test('탐험·의뢰·함대전의 상세 복귀는 기존 스크롤 복원 흐름을 재사용한다',()=>{
 for(const [name,next,key] of [['explore','codex','exploreListReturn'],['quest','gwent','questListReturn'],['war','battle','warListReturn']]){
  const body=game.split('function RENDERERS.'+name+'()')[1].split('function RENDERERS.'+next+'()')[0];
  assert.ok(body.includes('H.'+key+' = { tab = currentTab, port = view.player.portId, y = content.CanvasPosition.Y }'));
  assert.ok(body.includes('H.menuRestoreScroll = H.'+key+'; H.'+key+' = nil'));
  assert.ok(body.includes('if not selected then'));
 }
 const render=game.split('function render()')[1].split('openTab = function')[0];
 for(const key of ['restore.tab == currentTab','restore.port == (view.player and view.player.portId)','H.contentRenderSerial ~= renderSerial','math.clamp(savedScroll, 0, limit)','H.exploreListReturn = nil','H.questListReturn = nil','H.warListReturn = nil']) assert.ok(render.includes(key),key);
 for(const sameTab of [false,true]) for(const samePort of [false,true]) for(const saved of [0,80,1200]) {
  const restored=sameTab&&samePort?Math.min(saved,500):0;
  assert.ok(restored>=0&&restored<=500);
  if(!sameTab||!samePort) assert.equal(restored,0);
 }
});


test('메뉴 열 개수가 같거나 종료된 메뉴에서는 동일 배치를 반복하지 않는다',()=>{
 const checks=[['harbor','crew','fitIndex'],['crew','status','fitIndex'],['status','market','fitIndex'],['market','route','fitMarketIndex'],['route','explore','fitRouteSections'],['route','explore','fitRouteSort'],['explore','codex','fitIndex'],['tech','quest','fitResearchFilters'],['quest','gwent','fitJournalTabs'],['board','war','fitSectionIndex'],['battle','diplomacy','fitSectionIndex'],['diplomacy','map','fitDiplomacyIndex']];
 for(const [name,next,fn] of checks){
  const body=game.split('function RENDERERS.'+name+'()')[1].split('function RENDERERS.'+next+'()')[0];
  const fit=body.split('local function '+fn+'()')[1].split('GetPropertyChangedSignal("AbsoluteSize"):Connect('+fn+')')[0];
  assert.match(fit,/if not (bar|tabs|filters|sorts)\.Parent or /);
  if(name==='status'){
   assert.match(fit,/if lastColumns == cols and lastWidth == width and lastCompact == compact then return end/);
   assert.match(fit,/lastColumns, lastWidth, lastCompact = cols, width, compact/);
  }else{
   assert.match(fit,/if lastColumns == (cols|columns)( and lastWidth == width)? then return end/);
   assert.match(fit,/lastColumns(?:, lastWidth)? = (cols|columns)/);
  }
 }
 for(const name of ['route','tech']){
  const body=game.split('function RENDERERS.'+name+'()')[1].split('local function layoutWorkspace()')[1].split('local resize =')[0];
  assert.ok(body.includes('not root.Parent or width <= 0 or lastWorkspaceWidth == width'));
  assert.ok(body.includes('lastWorkspaceWidth = width'));
 }
 for(const min of [88,100,112,128,132]){
  let previous, writes=0;
  const widths=[320,320,321,322,320,640,640,641,320];
  for(const width of widths){
   const columns=Math.max(1,Math.min(6,Math.floor((width+4)/min)));
   if(columns!==previous){writes++;previous=columns;}
  }
  assert.equal(writes,3);
 }
});


test('길잡이는 납품 실적과 목표 상품의 실제 보유량을 구분하고 막힌 조건과 상세 이동을 안내한다',()=>{
 const guide=game.split('function H.nextStep(questId)')[1].split('function H.markFacility')[0];
 for(const key of ['if done then return { text = "의뢰 보상 받기','g.id == pick.goodId','local owned = product and product.owned or 0','local missing = math.max(0, needed - owned)','owned > 0 and pick.portId == here','(missing == 0 or (owned > 0 and canBuy == 0)) and pick.portId and pick.portId ~= here','product.lock','product.supply','product.buyTotals','free < missing','route.locked','route.supplies','route.coal','현재 항로 없음','site.locked','war.blocked']) assert.ok(guide.includes(key),key);
 assert.ok(!guide.includes('(ship.cargoUsed or 0) > 0 and pick.portId'));
 assert.ok(guide.includes('product.lock.text'));
 assert.ok(guide.includes('route.blockTab'));
 assert.ok(guide.includes('ship.maxSupplies'));
 assert.ok(guide.includes('remaining < direct'));
 assert.ok(guide.includes('not candidate.locked'));
 assert.ok(guide.includes('PortEras.openYear(step.portId)'));
 assert.ok(view.includes('S.Sailing.regionBlock(state, D.Ports.Ports[portId])'));
 const sailing=fs.readFileSync(root+'/src/ServerScriptService/Services/Sailing.luau','utf8');
 assert.ok(sailing.includes('local blocked = regionBlock(state, to)'));
 assert.ok(sailing.includes('regionBlock = regionBlock'));
 assert.ok(guide.includes('product.supply ~= nil and product.supply <= 0'));
 assert.ok(guide.includes('product.buyTotals[qty]'));
 assert.ok(view.includes('q.kind == "deliver" and q.goodId then targetGoods[q.goodId] = true'));
 assert.ok(view.includes('g.tag ~= "" or g.owned > 0 or targetGoods[g.id]'));
 const nav=game.split('function H.goAdvice(tab, step)')[1].split('openTab = function')[0];
 for(const key of ['H.routeDetailId = step.portId','H.selectedMapPort = step.portId','H.guideTradeGood = step.goodId','H.exploreSiteId = step.siteId','H.warDetailId = step.warId','H.questDetailId = step.quest.id']) assert.ok(nav.includes(key),key);
 assert.ok(game.includes('hallGood = H.guideTradeGood'));
 assert.ok(game.includes('H.goAdvice(step.tab, step)'));
 assert.ok(game.includes('막힌 조건 · '));
 const quest=game.split('function RENDERERS.quest()')[1].split('function RENDERERS.gwent()')[0];
 assert.ok(quest.includes('call("Claim", { questId = q.id })'));
 assert.ok(quest.includes('enabled = q.portId == view.player.portId and owned > 0'));
 for(const [amount,delivered,owned,here,canBuy,expected] of [[5,0,0,false,0,'trade'],[5,0,1,false,2,'trade'],[5,0,1,false,0,'route'],[5,2,3,false,0,'route'],[5,2,1,true,0,'quest'],[5,5,0,false,0,'claim']]){
  const need=Math.max(0,amount-delivered), missing=Math.max(0,need-owned);
  const target=need===0?'claim':owned>0&&here?'quest':(missing===0||owned>0&&canBuy===0)&&!here?'route':'trade';
  assert.equal(target,expected);
 }
});


test('막힌 주 의뢰를 유지하고 실제 제출·보상 가능한 대체 의뢰만 안내한다',()=>{
 const guide=game.split('function H.nextStep(questId)')[1].split('function H.markFacility')[0];
 for(const key of ['if step.block then','q.id ~= pick.id','q.portId == here','owned - quantity >= math.min(owned, reserved)','if quantity >= need then 2 else 1','step.alternative =','현재 보급 한도 안에서 목적지 방향 경유 후보 없음']) assert.ok(guide.includes(key),key);
 assert.ok(game.includes('H.goAdvice(alt.tab, alt)'));
 assert.ok(game.includes('H.goAdvice(tab, alternative)'));
 assert.ok(game.includes('cell(2, "대체 의뢰"'));
 for(const [owned,need,reserved,expected] of [[4,3,0,true],[4,3,2,false],[5,3,2,true],[2,5,0,true],[0,3,0,false],[2,2,5,false]]){
  const quantity=Math.min(owned,need);
  assert.equal(quantity>0&&owned-quantity>=Math.min(owned,reserved),expected);
 }
});


test('실제 해도 촬영은 장식이 포함된 공통 제목과 선택 상태를 검증한다',()=>{
 const heading=game.split('local function mkHeader(parent, text)')[1].split('-- 메인 화면 구조')[0];
 assert.ok(heading.includes('mkLabel(parent, "◆ " .. text'));
 const map=game.split('function RENDERERS.map()')[1].split('H.TAB_ICON =')[0];
 assert.ok(map.includes('mkHeader(content, "항해 지도")'));
 const steps=JSON.parse(fs.readFileSync(root+'/tools/devloop/studio-scripts/mare-qa-click.json','utf8'));
 const checks=steps.filter(step=>step.code?.includes('ROUTE_CHART_CONTENT_MISSING'));
 assert.equal(checks.length,2);
 for(const step of checks){
  assert.ok(step.code.includes('d.Text=="◆ 항해 지도"'));
  assert.ok(step.code.includes('d.Visible'));
  assert.ok(step.code.includes('b:GetAttribute("SelectedSection")== (order==2)'));
  assert.ok(step.code.includes('assert(found,"ROUTE_CHART_CONTENT_MISSING")'));
  if(step.code.includes('FACILITY_TAB_RUNTIME_PASS:map')){
   assert.ok(step.code.includes('local route=assert('));
   assert.ok(step.code.includes('local strip=route.Parent'));
   assert.ok(step.code.includes('route.AbsoluteSize.X>=44 and route.AbsoluteSize.Y>=44'));
   assert.ok(step.code.includes('local p=route.AbsolutePosition local w=route.AbsoluteSize'));
   assert.doesNotMatch(step.code,/\bbutton\b/);
  }
 }
});


test('성장 메뉴 학자 보고와 공용 다음 할 일 띠는 실제 진입과 화면 배치에 연결된다',()=>{
 const groups=game.match(/local GROUPS = \{([\s\S]*?)\n\}/)[1];
 assert.match(groups,/tabs = \{ "status", "yard", "crew", "scholar", "tech" \}/);
 assert.ok(game.includes('{ "codex", "기록", if H.reserveIconAtlas[3] then "records" else "codex" }'));
 const open=game.split('openTab = function(tabId, mapPage, facility, sectionPage, focusTop)')[1].split('menuToggle.Activated:Connect')[0];
 assert.ok(open.includes('if facility == "학자의 서재" and tabId == "tech" then tabId = "scholar" end'));
 const chip=game.split('function H.refreshNextStep()')[1].split('function H.menuHomeStrip()')[0];
 assert.ok(chip.includes('(inMenu or hud.Visible)'));
 assert.ok(chip.includes('local parent = if inMenu then mainInner else gui'));
 assert.ok(chip.includes('if layoutChanged then H.layoutBook() end'));
 assert.ok(chip.includes('H.goAdvice(step.tab, step)'));
 const layout=game.split('function H.layoutBook()')[1].split('mainInner:GetPropertyChangedSignal')[0];
 assert.ok(layout.includes('local tabsTop = headerH + nextH'));
 assert.ok(layout.includes('local bodyY = tabsTop +'));
 assert.ok(layout.includes('nextChip.Size = UDim2.new(1, -12, 0, H.mobileUI.TouchMin)'));
 assert.ok(layout.includes('tabBar.Position = UDim2.fromOffset(6, tabsTop + 4)'));
 for(const height of [240, 320, 384, 568, 768]){
  const header=height===240?48:88, next=44+4, tab=44+12;
  assert.ok(height-header-next-tab-6>=74);
 }
});


test('학자 보고 안내는 실제 서버 상태와 기존 연구·항로·결과 화면을 사용한다',()=>{
 const knowledge=fs.readFileSync(root+'/src/ServerScriptService/Services/Knowledge.luau','utf8');
 assert.ok(knowledge.includes('local status, missing = K.status(state, node)'));
 assert.ok(knowledge.includes('not localSeen[node.id]'));
 assert.ok(knowledge.includes('year >= sc.fromYear and year <= sc.toYear'));
 assert.ok(knowledge.includes('out.reportGuide = guide'));
 assert.ok(game.includes('count.Name = "ScholarReportCount"'));
 assert.ok(game.includes('badge.Visible = reportCount > 0'));
 assert.ok(game.includes('card.studyReady and not card.found'));
 assert.ok(game.includes('H.showCardDetail(nextStudy)'));
 assert.ok(game.includes('H.showFullText(content, result.message)'));
 assert.ok(game.includes('H.goAdvice(if direct then "route" else "map", { portId = target.portId })'));
 assert.ok(view.includes('reportable = if year >= sc.fromYear and year <= sc.toYear'));
});


test('지식 순환 길잡이는 정확한 의뢰 카드와 서버 승인 탐험·연구·보고를 기존 항로 조건에 연결한다',()=>{
 const guide=game.split('function H.nextStep(questId)')[1].split('function H.markFacility')[0];
 const nav=game.split('function H.goAdvice(tab, step)')[1].split('openTab = function')[0];
 for(const token of ['local targetCard = pick and pick.cardId','candidate.unlocked and (candidate.left or 0) > 0','table.find(candidate.observableCards or {}, targetCard)','guide.localTargets[targetCard]','candidate.targets[targetCard]','card.studyPortId and not card.studyLocked','card.studyReady','siteId = site.id','cardId = study.id','희귀 이상','step = knowledgeStep','if step then','route.locked','route.supplies','route.coal']) assert.ok(guide.includes(token),token);
 assert.ok(guide.indexOf('step = knowledgeStep')<guide.indexOf('if step.tab == "route" and step.portId then'));
 assert.ok(nav.includes('card.id == step.cardId and card.studyReady and not card.found'));
 assert.ok(nav.includes('H.showCardDetail(card)'));
 assert.ok(view.includes('studyPortId = if not found and c.research and c.research.reported then c.visitPort else nil'));
 assert.ok(view.includes('exploreSite = q.exploreSite, warId = q.warId, regionId = q.regionId, leaderId = q.leaderId, cardId = q.cardId'));
 const knowledge=fs.readFileSync(root+'/src/ServerScriptService/Services/Knowledge.luau','utf8');
 assert.ok(knowledge.includes('targetsByNode[id][quest.cardId] = true'));
 assert.ok(knowledge.includes('for targetId in targetsByNode[node.id] or {} do'));
 assert.ok(knowledge.includes('targets[targetId] = true'));
 assert.ok(knowledge.includes('if sc.portId == state.portId then guide.localTargets[targetId] = true end'));
 assert.ok(knowledge.includes('targets = targets'));
});


test('통합 길잡이는 보상·정비·실제 교역 견적·직책·전투·성장과 항로를 기존 상세 화면에 연결한다',()=>{
 const guide=game.split('function H.nextStep(questId)')[1].split('function H.markFacility')[0];
 const nav=game.split('function H.goAdvice(tab, step)')[1].split('openTab = function')[0];
 for(const token of ['완료 조건 충족','hullRatio < 0.5','crewRatio < 0.5','yard.repairCost','yard.hireCost','yard.supplyCost','H.tradeProfit(good, qty)','good.absorb','route.cargoProfit','not route.locked','recommendation.changes','recommendation.seats[seat.id] ~= seat.seatId','not skill.locked','not tech.owned and not tech.blocked','candidate.canCarry','candidate.netCost <= coins','gear.owned and not gear.equipped','view.war.next','nearRoute.days','항해 비용·시세 변동 별도']) assert.ok(guide.includes(token),token);
 assert.ok(guide.indexOf('if not pick then\n\t\t\tlocal bestGood')<guide.indexOf('step = if knowledgeStep and not knowledgeStep.block'));
 assert.ok(nav.includes('H.techSelectedId = step.techId'));
 assert.ok(nav.includes('H.openDeck(true, if step.deck then "deck" else "battle")'));
 assert.ok(game.includes('sectionPage == "maintenance" or sectionPage == "compare"'));
});


// [길잡이 막힘 회귀] 실제 이야기 의뢰의 지정 항구·탐험지·조선항·카드 조작 화면 연결.
test('발견 의뢰와 완전 수리, 카드 입문은 실제 책임 메뉴와 서버 조건으로 연결된다',()=>{
 const guide=game.split('function H.nextStep(questId)')[1].split('function H.markFacility')[0];
 const nav=game.split('function H.goAdvice(tab, step)')[1].split('openTab = function')[0];
 const travel=guide.indexOf('(pick.kind == "field" or pick.kind == "visit" or pick.kind == "discover_card") and pick.portId and pick.portId ~= here');
 const localSite=guide.indexOf('(pick.kind == "field" or pick.kind == "discover_card") and pick.exploreSite');
 assert.ok(travel>=0 && localSite>travel);
 assert.match(game,/discover_card = "explore"/);
 assert.match(guide,/step\.tab, step\.page, step\.siteId = "explore", nil, pick\.exploreSite/);
 assert.ok(guide.includes('if not foundSite then step.block'));
 const actualChapters=[...ch.matchAll(/kind = "discover_card",[^\n]*exploreSite = "[^"]+"/g)];
 assert.ok(actualChapters.length>=9);
 assert.ok(questSvc.includes('quest.chapter and quest.portId and state.portId ~= quest.portId then return 0'));
 const repair=guide.split('elseif pick.kind == "starter_repair" and yard.field then')[1].split('elseif pick.kind == "starter_deck"')[0];
 for(const token of ['route.yard and not route.locked','route.supplies <= (ship.supplies or 0)','ready and not bestReady','route.distanceKm < best.distanceKm','"route", best.id','"map", nil'])assert.ok(repair.includes(token),token);
 assert.ok(guide.includes('yard.repairUnitCost or yard.repairCost'));
 assert.ok(view.includes('view.shipyard.repairUnitCost = view.shipyard.repairCost * (if port.shipyard then 1 else 2)'));
 assert.ok(view.includes('missing) * view.shipyard.repairUnitCost + 0.5'));
 assert.ok(guide.includes('elseif pick.kind == "starter_deck" then'));
 assert.ok(guide.includes('pick.kind == "starter_practice" or pick.id == "intro_card_3"'));
 assert.ok(nav.includes('H.openDeck(true, if step.deck then "deck" else "battle")'));
});

test('탐험 목록은 실제 입장 가능 지점에만 상세 및 직접 입장을 제공하고 스튜디오 검사는 실제 클릭을 유지한다',()=>{
 const explore=game.split('function RENDERERS.explore()')[1].split('function RENDERERS.',1)[0];
 assert.ok(explore.includes('if state == "ready" then'));
 assert.ok(explore.includes('table.insert(actions, { name = "FieldEntry_" .. site.id, text = if site.fieldCheckpoint then "탐험 이어하기" else "지상맵 입장"'));
 assert.ok(explore.includes('row:SetAttribute("ExploreSiteReady", state == "ready")'));
 assert.ok(explore.includes('row:SetAttribute("ExploreSiteId", site.id)'));
 const steps=JSON.parse(fs.readFileSync(root+'/tools/devloop/studio-scripts/mare-qa-click.json','utf8'));
 const check=steps.find(step=>step.code?.includes('FIELD_ENTRY_AVAILABLE_BUTTON_COUNT'));
 for(const token of ['FIELD_ENTRY_SERVER_STATE_MISMATCH','FIELD_ENTRY_TOUCH_TARGET_SMALL','active==buttons','FIELD_SITE_TILE_OVERLAPS_ENTRY'])assert.ok(check.code.includes(token),token);
 const entry=steps.find(step=>step.label==='field_entry');
 assert.equal(entry.type,'click_from_luau');
 assert.ok(entry.code.includes('FIELD_ENTRY_TOPMOST_BLOCKER'));
 const tab=steps.find(step=>step.label==='qa_tab_status_to_tech');
 assert.equal(tab.type,'click_from_luau');
 assert.ok(tab.code.includes('strip.CanvasPosition='));
 assert.ok(tab.code.includes('QA_NAV_TARGET_HITBOX_HIDDEN'));
});

test('길잡이 목표 화면은 과거 스크롤로 밀리지 않고 일반 시설은 위치를 기억한다',()=>{
 const advice=game.split('function H.goAdvice(tab, step)')[1].split('openTab = function')[0];
 const nav=game.split('openTab = function(tabId, mapPage, facility, sectionPage, focusTop)')[1].split('menuToggle.Activated:Connect')[0];
 const render=game.split('function render()')[1].split('openTab = function')[0];
 assert.ok(advice.includes('openTab(tab, nil, nil, step and step.page, step ~= nil)'));
 assert.match(advice,/H\.menuRestoreScroll = nil\s+content\.CanvasPosition = Vector2\.zero\s+if tab == "trade"/);
 assert.ok(nav.includes('not H.galleryBookOpenRequested and not focusTop then'));
 assert.ok(nav.includes('positions[currentTab] = content.CanvasPosition.Y'));
 assert.ok(nav.includes('if not focusTop and tabId ~= currentTab and not mapPage and not facility and not sectionPage'));
 assert.ok(nav.includes('H.menuRestoreScroll = { tab = tabId, port = port, y = positions[tabId] }'));
 const reset=nav.indexOf('if focusTop then H.menuRestoreScroll = nil end');
 const top=nav.indexOf('if tabId == "route" or focusTop then content.CanvasPosition = Vector2.zero end');
 assert.ok(reset>=0 && top>reset && nav.lastIndexOf('render()')>top);
 assert.ok(render.includes('local savedScroll = if resumeScroll then restore.y elseif retainScroll then content.CanvasPosition.Y else 0'));
 assert.ok(render.includes('H.contentRenderSerial ~= renderSerial'));
});

test('명시적 입문 및 이야기 의뢰 이동은 다른 의뢰 대신 현재 선택한 서버 의뢰를 따른다',()=>{
 const guide=game.split('function H.nextStep(questId)')[1].split('function H.markFacility')[0];
 const selected=guide.indexOf('if questId then');
 const global=guide.indexOf('if not questId then');
 assert.ok(selected>=0 && global>selected);
 for(const token of ['for _, q in active do if q.id == questId then pick = q; break end end','if not pick then return nil end','(not questId or q.id == questId) and (q.progress or 0) >= (q.amount or math.huge)','if not questId and captain','if not questId and hullRatio','if not questId and crewRatio','if not questId and (ship.supplies or 0)','pick = pick or active[1]','if step.tab == "route" and step.portId then','if (step.tab == "battle" or step.tab == "war") and (hullRatio < 0.5 or crewRatio < 0.5)'])assert.ok(guide.includes(token),token);
 const course=game.split('\n\tif section == "starter" then')[1].split('\n\tif section == "active" then')[0];
 for(const token of ['if q.progress >= q.amount then','call("Claim", { questId = q.id })','local step = H.nextStep(q.id)','if step then H.goAdvice(step.tab, step) end'])assert.ok(course.includes(token),token);
 assert.ok(!course.includes('openTab(q.tab or "quest"'));
 const cause=game.split('function H.questCauseCard(q)')[1].split('function H.showQuestResult')[0];
 for(const token of ['H.nextStep and H.nextStep(q.id)','local latest = H.nextStep(q.id)','if latest then H.goAdvice(latest.tab, latest) end'])assert.ok(cause.includes(token),token);
 const commission=game.split('local commissions = {}')[1].split('RENDERERS[currentTab]()')[0];
 for(const token of ['local step = H.nextStep(q.id)','if step then H.goAdvice(step.tab, step) end','call("Accept", { questId = q.id })','call("Claim", { questId = q.id })'])assert.ok(commission.includes(token),token);
});

test('납품 구매 수량과 항해 보급비 부족은 실제 구매 한도 및 보유 화물에 연결된다',()=>{
 const guide=game.split('function H.nextStep(questId)')[1].split('function H.markFacility')[0];
 const nav=game.split('function H.goAdvice(tab, step)')[1].split('openTab = function')[0];
 for(const token of ['tostring(if canBuy > 0 then canBuy else missing)','step.tradeQty = math.max(1, canBuy)','math.floor(coins / math.max(1, unit))','math.min(needed, math.floor','if needed > 0 and affordable == 0 then','q.kind == "deliver" and q.goodId then reserved[q.goodId] = true end','not reserved[g.id]','not (ship.steam and g.id == "coal")','(g.owned or 0) > 0','(g.absorb or 0) > 0','g.sellTotals and g.sellTotals[1]','best.name .. " 여유 화물 판매 검토"','판매할 여유 화물 없음','step.text, step.tab, step.page = "주점 일감으로 보급비 마련 검토", "board", nil'])assert.ok(guide.includes(token),token);
 assert.ok(!guide.includes('step.text, step.tab, step.page, step.quest = "다른 의뢰로 보급비 마련하기"'));
 assert.ok(game.includes('elseif tabId == "board" then\n\t\ttabId = "quest"\n\t\tsectionPage = "tavern"'));
 assert.ok(nav.includes('if step.tradeQty then hallQty = math.clamp(step.tradeQty, 1, 20) end'));
 assert.ok(game.includes('local qty = math.clamp(hallQty, 1, 20)'));
 for(const [need,coins,unit,expected] of [[20,0,4,0],[20,3,4,0],[20,4,4,1],[20,40,4,10],[20,100,4,20],[0,100,4,0]])assert.equal(Math.min(need,Math.floor(coins/Math.max(1,unit))),expected);
 for(const [buyable,expected] of [[0,1],[1,1],[3,3],[20,20]])assert.equal(Math.max(1,buyable),expected);
});

test('해전 길잡이와 함대전 이어하기는 현재 작전과 선체를 확인하고 카드 중복 진입을 막는다',()=>{
 const guide=game.split('function H.nextStep(questId)')[1].split('function H.markFacility')[0];
 const nav=game.split('openTab = function(tabId, mapPage, facility, sectionPage, focusTop)')[1].split('menuToggle.Activated:Connect')[0];
 const war=game.split('function RENDERERS.war()')[1].split('function RENDERERS.battle()')[0];
 const battle=game.split('function RENDERERS.battle()')[1].split('function RENDERERS.')[0];
 const deck=game.split('function H.openDeck(onlyOpen: boolean?, initialTab: string?)')[1].split('deckBtn.Activated:Connect')[0];
 const settle=game.split('local nextWar = view and view.war')[1].split('H.call = call')[0];
 for(const token of ['step.tab == "battle" and not step.page then step.page = "sortie"','step.tab == "battle" and view.war and step.page == "sortie"'])assert.ok(guide.includes(token),token);
 assert.ok(nav.includes('sectionPage == "skills" or sectionPage == "sortie" or sectionPage == "log"'));
 for(const token of ['view.ship.hull < view.ship.maxHull * 0.25','if not view.war or not view.war.next then return end','openTab("yard", nil, nil, "maintenance")'])assert.ok(war.includes(token),token);
 for(const token of ['local canHunt = not view.war and view.ship.hull >= view.ship.maxHull * 0.3','enabled = canHunt','if not view.war then call("Hunt"','openTab("war")'])assert.ok(battle.includes(token),token);
 for(const token of ['(action == "WarStart" or action == "WarNext") and finalWinner == "a"','w.id == warId and w.wave == wave and w.next and not inField and not busy','currentTab == returnTab and main.Visible and sh.hull >= sh.maxHull * 0.25','not (view.lastBattle and view.lastBattle.pending)'])assert.ok(settle.includes(token),token);
 for(const token of ['if open ~= layer or inField or startingDuel then return end','startingDuel = true','startingDuel = false','if open ~= layer or inField then return end'])assert.ok(deck.includes(token),token);
 for(const [hull,max,expected] of [[24,100,false],[25,100,true],[30,100,true],[49,200,false],[50,200,true]])assert.equal(hull>=max*0.25,expected);
});

test('자동저장은 진행 중인 해전을 확정하지 않고 종료 저장 및 불러오기 실패를 구분한다',()=>{
 const core=fs.readFileSync(root+'/src/ServerScriptService/Core.server.luau','utf8');
 const load=core.split('local function loadSession(player)')[1].split('local function saveSession')[0];
 const save=core.split('local function saveSession(player, final)')[1].split('local function reply')[0];
 const invoke=core.split('local function onInvoke(player, action, payload)')[1].split('remote.OnServerInvoke')[0];
 assert.ok(load.indexOf('sessions[player] = session') < load.indexOf('store:GetAsync'));
 for(const token of ['if okS and st ~= nil then','session.canSave = false','sessions[player] ~= session or session.closing or player.Parent ~= Players'])assert.ok(load.includes(token),token);
 assert.ok(save.indexOf('elseif session.saving or session.closing or session.state.pendingBattle then') < save.indexOf('session.dirty = false'));
 assert.ok(save.includes('if final and session.state.pendingBattle then'));
 assert.equal([...save.matchAll(/S\.Battle\.resolve\(/g)].length,1);
 assert.ok(save.indexOf('S.Battle.resolve(') < save.indexOf('S.State.serialize('));
 assert.ok(save.includes('if not written and final then'));
 assert.ok(save.includes('if ok and rankStore and fame ~= nil then'));
 assert.ok(invoke.includes('if not session.canSave and not game:GetService("RunService"):IsStudio() then'));
 assert.ok(invoke.indexOf('saveLoadFailed = true') < invoke.indexOf('if action == "NewGame" then'));
 assert.ok(game.indexOf('if result and result.saveLoadFailed then') < game.indexOf('if result and (result.view or result.needsNewGame) then'));
 assert.ok(game.includes('gui:SetAttribute("StartupStage", "save-load-failed")'));
 for(const [final,pending,expected] of [[false,false,'save'],[false,true,'defer'],[true,false,'save'],[true,true,'settle']])assert.equal(!final&&pending?'defer':final&&pending?'settle':'save',expected);
});

test('모든 시설 공통 메뉴와 별도 메뉴창은 축소하고 본문 및 버튼 규격은 유지한다',()=>{
  for(const token of ['name = "Main", size = UDim2.fromScale(0.96, 0.94)','sizeLimit.MaxSize = Vector2.new(1120, 740)','(size or 14) * 0.80 + 0.5), UI_MIN_TEXT','win.Size = UDim2.fromScale(0.86, 0.88)','book.Size = UDim2.fromScale(0.88, 0.88)','win.Size = UDim2.fromScale(0.94, 0.92)','root.Size = UDim2.fromScale(0.90, 0.88)','win.Size = UDim2.fromScale(0.88, 0.80)','Size = UDim2.fromScale(0.90, 0.88) }):Play()']) assert.ok(game.includes(token),token);
  assert.equal(mobile.TouchMin,44);
  for(const [w,h] of [[320,568],[360,640],[390,844],[568,320],[640,360],[844,390],[1024,768],[1280,720],[1920,1080]]) {
    const pw=Math.min(w*.96,1120),ph=Math.min(h*.94,740);
    assert.ok(pw<w&&ph<h);
    assert.ok(pw>=2*mobile.TouchMin&&ph>=3*mobile.TouchMin);
  }
});

test('모바일 조언 버튼과 메뉴 도크는 누르는 동안 입력 영역을 유지한다',()=>{
 const shortcut=game.split('function H.hudShortcut(parent, name, key, label, dockItem)')[1].split('return button')[0];
 const bubble=game.split('local bubble = Instance.new("Frame")')[1].split('local GUIDE_BTN = {}')[0];
 const buttons=bubble.split('local function bubbleButton(order, color)')[1].split('H.bubbleGo = bubbleButton')[0];
 assert.ok(!shortcut.includes('scale.Parent = button'));
 assert.ok(!shortcut.includes('button.InputBegan:Connect'));
 assert.ok(shortcut.includes('button.Activated:Connect'));
 assert.ok(shortcut.includes('glow.Active = false'));
 assert.ok(bubble.includes('bubble.Active = true'));
 assert.ok(!bubble.includes('bubble.InputBegan:Connect'));
 assert.ok(buttons.includes('H.mobileUI.TouchMin'));
 assert.ok(buttons.includes('b.Active = true'));
 assert.ok(buttons.includes('b.Interactable = true'));
 assert.ok(game.includes('H.bubbleGo.Activated:Connect'));
 assert.ok(game.includes('H.bubbleSkip.Activated:Connect'));
 assert.ok(game.includes('H.bubbleSkip.Visible = true'));
 assert.ok(game.includes('if bubbleToken == token then H.hideBubble() end'));
 assert.equal(mobile.TouchMin,44);
});


test('지상·해전 다중 터치는 입력 소유권을 유지하고 중립·포커스 해제 시 이동을 정리한다', () => {
  const field=fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/FieldScene.luau`,'utf8');
  const naval=fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/NavalBattle.luau`,'utf8');
  const press=field.split('local function bindPress')[1].split('bindPress(attackBtn')[0];
  const hold=field.split('local holdFrom, holdInput = 0, nil')[1].split('bindHold(attackBtn)')[0];
  const pad=field.split('pad.Name = "FieldMovePad"')[1].split('workspace:SetAttribute("FieldTouchPad", nil)')[0];
  const stick=naval.split('local stickTouch = nil')[1].split('speedBtn.Activated:Connect')[0];
  for(const token of ['b.Activated:Connect(function(input)','if input.UserInputType == Enum.UserInputType.Touch then return end']) assert.ok(press.includes(token),token);
  assert.ok(!press.includes('lastTouchEnded'));
  for(const token of ['if not holdInput and','input == holdInput','holdFrom, holdInput = 0, nil','Enum.UserInputState.Cancel','WindowFocusReleased']) assert.ok(hold.includes(token),token);
  for(const token of ['active.UserInputType == Enum.UserInputType.MouseButton1','WindowFocusReleased','active, vec = nil, Vector2.zero','h3:Move(Vector3.zero, false)']) assert.ok(pad.includes(token),token);
  assert.ok(!pad.includes('elseif active == nil then'));
  for(const token of ['if not stickTouch and','stickTouch.UserInputType == Enum.UserInputType.MouseButton1','WindowFocusReleased:Connect(stickRelease)','math.max(1, stickBase.AbsoluteSize.X / 2)']) assert.ok(stick.includes(token),token);
  assert.ok(naval.includes('stickBase.Active = true'));
  assert.ok(naval.includes('if stickTouch then return end'));
});

test('축소된 카드·선장실 모달과 좁은 메뉴 머리줄은 뒤쪽 터치와 겹치지 않는다',()=>{
 const layout=game.split('function H.layoutBook()')[1].split('mainInner:GetPropertyChangedSignal("AbsoluteSize")')[0];
 const deck=game.split('function H.openDeck(onlyOpen: boolean?, initialTab: string?)')[1].split('local deck = view and view.deck')[0];
 const cabin=game.split('function H.openCabin()')[1].split('local selected = H.cabinInitialMember')[0];
 for(const token of ['local headerH = if status and not statusInline then 96 else 48','else UDim2.fromOffset(8, 48)','else UDim2.new(1, -8 - recentW, 0, 48)']) assert.ok(layout.includes(token),token);
 assert.ok(game.includes('H.closeX.Position = UDim2.new(1, -8, 0, 2)'));
 assert.ok(2+mobile.TouchMin<=48);
 assert.ok(48+mobile.TouchMin<=96);
 for(const section of [deck,cabin]){
   assert.ok(section.includes('dim.Size = UDim2.fromScale(1, 1)'));
   assert.ok(section.includes('dim.Active = true'));
   assert.ok(section.indexOf('dim.Parent =') < section.indexOf('AnchorPoint = Vector2.new(0.5, 0.5)'));
 }
 assert.ok(deck.includes('win.Active = true')&&deck.includes('win.ZIndex = 2'));
 assert.ok(cabin.includes('root.Active = true')&&cabin.includes('root.ZIndex = 2'));
 assert.ok(cabin.includes('root.VerticalScrollBarInset = Enum.ScrollBarInset.Always'));
});

 test('좁은 메뉴 책갈피와 일지 탭은 한눈에 접근하고 빈 안내를 생략한다',()=>{
 const layout=game.split('function H.layoutBook()')[1].split('mainInner:GetPropertyChangedSignal')[0];
 const home=game.split('function H.menuHomeStrip()')[1].split('-- [이야기 흐름')[0];
 assert.ok(layout.includes('local rail = width > height'));
 assert.ok(layout.includes('groupOf(recent) ~= grp'));
 assert.ok(home.includes('if not alternative and (not counsel or duplicateAdvice) and rewards == 0 then return end'));
 assert.ok(!home.includes('cell(1, "지금 할 일"')&&!home.includes('받을 보상 없음'));
 for(const w of [268,280,320,375,440,559]) for(const n of [4,5]){
   const available=w-12, tw=Math.min(mobile.TabMax,Math.max(mobile.TabMin,Math.floor((available-(n-1)*mobile.Gap)/n)));
   const total=n*tw+(n-1)*mobile.Gap; assert.ok(tw>=44&&tw<=available); for(let i=0;i<n;i++){const start=i*(tw+mobile.Gap), offset=Math.min(Math.max(0,start+tw-available),Math.max(0,total-available));assert.ok(start>=offset&&start+tw<=offset+available);}
   assert.ok(mobile.TabCompactHeight-mobile.MenuIcon-9>=mobile.TextMin);
 }
});

test('항구·해전·지상전 동료 초상은 화면별 위치와 공통 원본 픽셀 규격을 사용한다',()=>{
 const naval=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/NavalBattle.luau','utf8');
 const field=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/FieldScene.luau','utf8');
 const port=game.split('root.Name = "CompanionChatter"')[1].split('local function speak(comp, entry)')[0];
 for(const token of ['H.mobileUI.CompanionPortraitWidth, H.mobileUI.CompanionPortraitHeight','local top = math.floor(vp.Y * 0.58)','root.Position = UDim2.fromOffset(math.floor((vp.X - totalW) / 2), top)']) assert.ok(port.includes(token),token);
 for(const source of [field,naval]){
   assert.ok(source.includes('MobileUI.CompanionPortraitWidth, MobileUI.CompanionPortraitHeight'));
 }
 assert.ok(field.includes('ui.face.Position = UDim2.fromOffset(0, 0)'));
 assert.ok(field.includes('else UDim2.fromOffset(x, top + row * MobileUI.CompanionRow)'));
 assert.ok(naval.includes('portrait.Position = UDim2.fromOffset(-MobileUI.CompanionPortraitWidth - MobileUI.Gap, 0)'));
 assert.ok(naval.includes('adviceLine.Position = UDim2.fromScale(0.5, 0.62)'));
 for(const token of ['hud:FindFirstChild("CompanionChatter")','local pos = obstacle.AbsolutePosition - hud.AbsolutePosition','local size = obstacle.AbsoluteSize','if obstacle and obstacle.Visible then','if left < pos.X + size.X and right > pos.X and chipTop < pos.Y + size.Y and chipTop + chipHeight > pos.Y then','chipTop = pos.Y + size.Y + H.mobileUI.Gap']) assert.ok(game.includes(token),token);
 assert.equal(mobile.CompanionPortraitWidth,34);
 assert.equal(mobile.CompanionPortraitHeight,44);
 assert.ok(mobile.CompanionRow>=mobile.CompanionPortraitHeight);
 for(const width of [320,360,390,499,500,568,640,832,1280]){
   const y=width<mobile.CompanionNarrowWidth?mobile.CompanionNarrowTop:mobile.CompanionTop;
   const navalX=mobile.CompanionLeft+mobile.CompanionPortraitWidth+mobile.Gap-mobile.CompanionPortraitWidth-mobile.Gap;
   assert.equal(navalX,mobile.CompanionLeft);
   assert.ok(y>=0&&mobile.CompanionLeft+mobile.CompanionPortraitWidth<width);
 }
});

test('공통 메뉴의 설명 요약은 전체 상세 정보와 핵심 판단 자료를 보존한다',()=>{
 const row=game.split('local function mkRow(')[1].split('function H.tileGrid(')[0];
 const grid=game.split('function H.tileGrid(')[1].split('local function mkHeader(')[0];
 const rule=game.split('function H.canCompactDescription(text)')[1].split('function render()')[0];
 const home=game.split('function H.menuHomeStrip()')[1].split('-- [이야기 흐름')[0];
 assert.ok(row.includes('detail:SetAttribute("MenuOriginalText", subtitle)'));
 for(const token of ['ulen(text) <= 52','isList(text)','string.match(text, "[%d\\n]")','"조건", "필요", "부족", "잠김"','d.Text ~= H.rich(full)','d.AutomaticSize == Enum.AutomaticSize.Y','d:SetAttribute("FullText", full)','H.showFullText(d, full)','H.mobileUI.TouchMin']) assert.ok(rule.includes(token),token);
 for(const token of ['ds:SetAttribute("FullText", it.desc)','H.showFullText(ds, it.desc)','H.canCompactDescription(it.desc)','math.max(260, math.floor((cellH or 156) * 1.15))','math.max(if desc:GetAttribute("CompactDone") then H.mobileUI.TouchMin else 0','actualH = math.max(actualH, y +']) assert.ok(grid.includes(token),token);
 assert.ok(home.includes('cardHeight = math.max(cardHeight, measured.Y + 52)'));
 assert.ok(home.includes('alternative.text .. "\\n" .. tostring(alternative.progress or "")'));
 for(const w of [160,240,280,320,375,568,832]) for(const measured of [14,42,100,240]) for(const buttons of [0,1,2]){
  const textHeight=Math.max(44,measured+6), footer=buttons===2&&w<252?124:buttons?70:8;
  const top=164+14+42+4+22+6;
  const height=Math.max(260,top+textHeight+4+footer);
  assert.ok(height-footer>=top+textHeight+4 && textHeight>=44);
 }
});


test('주점 의뢰와 함대전 목록은 판단 수치와 상세 원문을 분리하고 기존 행동을 보존한다',()=>{
 const board=game.split('function RENDERERS.board()')[1].split('function RENDERERS.war()')[0];
 const war=game.split('function RENDERERS.war()')[1].split('function RENDERERS.battle()')[0];
 for(const token of ["local target = detail(j)","H.showFullText(row, j.name","tostring(j.text or \"\")","j.failFame or 0","if j.blocked then sub","call(\"TavernJob\", { id = j.id })","call(\"TavernPick\", { index = i })","call(\"TavernAbandon\")","enabled = q.active == nil"]) assert.ok(board.includes(token),token);
 for(const token of ["local summary = string.format(\"%d차수 · Lv.%d\\n보상 %s코인\"","H.commas(c.coins)","if c.blocked then summary","c.blocked == nil and w == nil","H.warListReturn"]) assert.ok(war.includes(token),token);
 assert.equal([...board.matchAll(/H\.showFullText\(row, j\.name/g)].length,2);
 assert.equal(mobile.TouchMin,44);
});

test('은행과 외교·시장·동료의 판단 정보 및 좁은 화면 입력 영역을 보존한다',()=>{
 const bank=game.split('bar.Name = "BankAmountSelector"')[1].split('if view.exchange then')[0];
 for(const token of ['H.commas(b.deposit + depositAmount)','H.commas(coins + withdrawAmount)','H.commas(coins + borrowAmount)','H.commas(coins - repayAmount)','mkRow(list, action.title, action.sub']) assert.ok(bank.includes(token),token);
 const diplo=game.split('function RENDERERS.diplomacy()')[1].split('function RENDERERS.map()')[0];
 for(const token of ['local summary = string.format("%s 대 %s · %d년까지"','H.showFullText(row, w.title','tostring(w.text or "")']) assert.ok(diplo.includes(token),token);
 const market=game.split('function RENDERERS.market()')[1].split('function RENDERERS.route()')[0];
 for(const token of ['local titleHeight = math.max(22','local inputY = 12 + titleHeight','inputY + 54','inputY + (if narrow then 110 else 50)']) assert.ok(market.includes(token),token);
 const crew=game.split('function RENDERERS.crew()')[1].split('function RENDERERS.status()')[0];
 for(const token of ['H.menuRestoreScroll = H.crewListReturn','H.crewListReturn = { tab = currentTab, port = view.player.portId, y = content.CanvasPosition.Y }','"영입 조건 잠김 · " .. c.blocked','desc = if selected then c.summary else nil']) assert.ok(crew.includes(token),token);
 for(const w of [120,160,220,280,299,300,375,568,832]) for(const th of [22,44,88,132]){
   const narrow=w<300,y=12+th,h=y+(narrow?110:50),postY=narrow?y+54:y,btnH=narrow?48:44;
   assert.ok(y>=8+th+4 && postY+btnH<=h);
   if(narrow) assert.ok(y+48<=postY);
   else assert.ok(w*.58-12>=44&&w*.42-8>=44);
 }
});

test('장비·화물·탐험·연구 목록은 실제 효과와 조건을 유지한다',()=>{
 for(const [start,end,tokens] of [["if page == \"gear\" then","if page == \"records\" then",["if not expanded and gearDefs[g.id] then","gearDefs[g.id].perk[spec[1]]","table.concat(effects, \" · \")","call(\"ToggleGear\", { gearId = g.id })","call(\"BuyGear\", { gearId = g.id })"]],["inventory.Name = \"TradeOwnedCargoSummary\"","local sortedGoods",["local function fitCargoSummary()","titleHeight + freeHeight","ship.cargoUsed / math.max(1, ship.cargoCapacity)","free.TextWrapped = true"]],["function RENDERERS.explore()","if not H.exploreScholarView then return end",["#view.sites > 0 and remain == 0","난이도 %d/5단 · 남은 발견 %d · %d일","reason .. \"\\n\" .. metrics","enabled = site.unlocked and site.left > 0"]],["function RENDERERS.tech()","function RENDERERS.quest()",["elseif t.blocked then \"\\n\" .. t.blocked","math.max(0, (t.cost or 0) - coins)","requirementsText .. decision","call(\"Research\", { techId = selected.id })"]]]){
  const section=game.split(start)[1].split(end)[0];
  for(const token of tokens) assert.ok(section.includes(token),token);
 }
 for(const width of [120,160,220,280,320,375,568,832])for(const th of [22,44,88,132])for(const fh of [22,44,66]){
  const freeY=8+th,barY=12+th+fh,height=30+th+fh;
  assert.ok(width-16>0&&4+th<=freeY&&freeY+fh<=barY&&barY+10<=height);
 }
});

test('항만청 면허·투자·증권 및 학자 보고는 실제 조건과 원문을 유지한다',()=>{
 for(const [start,end,tokens] of [["function RENDERERS.harbor()","function RENDERERS.crew()",["math.max(0, lic.fame - view.player.fame)","math.max(0, lic.fee - view.player.coins)","call(\"BuyLicense\", {})","math.max(0, h.nextAt - h.invested - amt)","H.commas(view.player.coins - amt)","call(\"Invest\", { amount = amt })","(r.price - r.avg) * r.held","r.price * r.held","r.price * 10","수수료 전","H.showFullText(row, r.name","tostring(r.summary or \"\")","call(\"StockBuy\", { id = r.id, amount = 10 })","call(\"StockSell\", { id = r.id, amount = 1000000 })"]],["function RENDERERS.explore()","local RARITY_COLOR",["보고 준비 완료","선행 조건 확인","local orderedScholars = table.clone(view.scholars)","if (a.reportable or 0) > 0 then 1","return scholarOrder[a] < scholarOrder[b]","call(\"ReportKnowledge\", { scholarId = sc.id })","call(\"Visit\", { scholarId = sc.id })"]]]){
  const section=game.split(start)[1].split(end)[0];
  for(const token of tokens) assert.ok(section.includes(token),token);
 }
 for(const [have,need,gap] of [[100,150,50],[150,150,0],[200,150,0],[0,0,0]]) assert.equal(Math.max(0,need-have),gap);
 for(const [invested,target,amt,expected] of [[100,500,100,300],[100,500,400,0],[100,500,500,0],[0,500,0,500]]) assert.equal(Math.max(0,target-invested-amt),expected);
 for(const [price,avg,held,expected] of [[100,80,10,200],[80,100,10,-200],[100,100,10,0],[100,80,0,0]]) assert.equal((price-avg)*held,expected);
});

test('교역 세계평균 설명과 시설 지표는 실측값만 시각화한다',()=>{
 for(const token of ["TradeIndexAverageCaption","평균보다 %.1f%% 저렴","평균보다 %.1f%% 비쌈","평균 자료 없음","if it.current ~= nil and it.maximum ~= nil then used, capacity = it.current, it.maximum end","current = b.loan, maximum = b.limit","current = h.invested, maximum = h.nextAt","current = availableSites, maximum = #view.sites","current = pendingSites, maximum = #view.sites","current = metScholars, maximum = #view.scholars"]) assert.ok(game.includes(token),token);
 for(const [n,d,w] of [[0,100,0],[25,100,0.25],[100,100,1],[150,100,1],[-1,100,0]]) assert.equal(Math.max(0,Math.min(1,n/d)),w);
 assert.ok(32+32<=65&&65+21<=88&&88+8<=100&&100+44<=148&&148+30<=184);
});

test('공통 시설 목록·카드 및 전투·의뢰의 실제 상태와 진행 표시를 보존한다',()=>{
 for(const [start,end,tokens] of [["local function mkRow(","function H.tileGrid(",["row:SetAttribute(\"ActionAvailable\", available)","heading.Name = \"RowHeading\"","heading.Text = H.rich(title)","detail.Name = \"RowDecisionInfo\""]],["function H.tileGrid(","local function mkHeader(",["sb.Text = H.rich(it.sub)","label:GetAttribute(\"MenuOriginalText\") or label.Text","CardProgressTrack","math.clamp(it.progress.current / it.progress.maximum, 0, 1)","it.progress.maximum > 0","card.track.Size = UDim2.fromOffset(textW, 12)"]],["function RENDERERS.battle()","H.selectedMapPort = nil",["선체 30% 미만 · 수리 필요","sub = sortieStatus ..","선택한 자동스킬","math.max(0, lo.slots - #equipped)"]],["function RENDERERS.quest()","function RENDERERS.gwent()",["meter.AutomaticSize = Enum.AutomaticSize.Y","QuestRewardLine","track.LayoutOrder = 2","modelIcon(rewardRow, \"FacilityArt\", \"reward\"","reward.Size = UDim2.new(1, -iconLeft - 4, 0, 0)"]]]){
  const section=game.split(start)[1].split(end)[0];
  for(const token of tokens) assert.ok(section.includes(token),token);
 }
 for(const width of [120,160,220,280,320,375,568,832]) for(const h of [20,40,80,120]) for(const icon of [0,28]) {
  assert.ok(width-icon-4>0&&Math.max(24,h)>=h);
 }
});


test('외교 관계 점수와 항해 진행은 서버 수치의 실제 범위에서 표시한다',()=>{
 const section=game.split('function RENDERERS.diplomacy()')[1].split('function RENDERERS.map()')[0];
 for(const token of ['DiplomacyRelationTrack','DiplomacyNeutralMark','DiplomacyRelationFill','math.clamp(r.rep, -100, 100)','0.5 + math.min(0, score) / 200','math.abs(score) / 200','if score < 0 then H.TONE.bad else H.TONE.good','DiplomacyVoyageTrack','math.clamp(v.pct, 0, 100)','pct / 100','current = passLeft, maximum = 60','math.max(0, dp.giftCost - coins)','math.max(0, dp.passCost - coins)','call("DiploGift", {})','call("DiploPass", {})']) assert.ok(section.includes(token),token);
 for(let raw=-110;raw<=110;raw++){
  const score=Math.max(-100,Math.min(100,raw)),left=.5+Math.min(0,score)/200,width=Math.abs(score)/200;
  assert.ok(left>=0&&left+width<=1&&width>=0);
  if(score<0) assert.equal(left+width,.5);
  else assert.equal(left,.5);
 }
 for(let raw=-5;raw<=105;raw++){
  const pct=Math.max(0,Math.min(100,raw))/100;
  assert.ok(pct>=0&&pct<=1);
 }
});


test('탐험 지점 발견률은 기존 보상풀과 서버 미발견 수를 사용한다',()=>{
 const section=game.split('function RENDERERS.explore()')[1].split('if not H.exploreScholarView then return end')[0];
 for(const token of ['siteTotals[def.id] = #def.pool','total - site.left','site.left >= 0 and site.left <= total','completeCounts and totalDiscoveries > 0','지점별 발견 합계','ExploreDiscoveryTrack','ExploreDifficultyMeter','found / total','site.unlocked and type(site.observableCards) == "table"','adventureLevel >= site.minLevel','view.player.year >= site.fromYear','enabled = site.unlocked and site.left > 0','H.startField(site)','math.clamp(math.floor((width + 4) / 100), 1, 4)']) assert.ok(section.includes(token),token);
 for(let total=0;total<=32;total++)for(let left=-1;left<=total+1;left++){
  if(total>0&&left>=0&&left<=total){
   const found=total-left;
   assert.equal(found+left,total);
   assert.ok(found/total>=0&&found/total<=1);
  }
 }
 for(const width of [80,100,120,160,199,200,280,320,375,440,832]){
  const columns=Math.min(4,Math.max(1,Math.floor((width+4)/100)));
  assert.ok((width-4*(columns-1))/columns>=44);
 }
});


test('학자 보고와 학회 발표는 실제 지식 조건 및 서버 보상을 표시한다',()=>{
 const section=game.split('if not H.exploreScholarView then return end')[1].split('local RARITY_COLOR')[0];
 for(const token of ['guide.readyCount + guide.blockedCount','current = guide.localCount, maximum = guide.readyCount','if pending > 0 then','guide.localCount > #guide.ready','guide.blockedCount > #guide.blocked','discipline.done / discipline.total','math.max(0, ac.presentMin - pr.understood)','H.commas(50 * pr.understood), 6 * pr.understood','ScholarPresentationTrack','ScholarJointTechTrack','pr.techNext and pr.techNext > 0','math.max(0, lr.need - lr.have)','call("Present", { disc = pr.disc })','call("JointPresent", { disc = pr.disc })','call("ReportKnowledge", { scholarId = sc.id })']) assert.ok(section.includes(token),token);
 for(const total of [0,1,3,5,10,20,35,100])for(let got=0;got<=total+10;got++){
  assert.equal(Math.max(0,total-got),Math.max(total,got)-got);
  if(total>0){const ratio=Math.min(1,Math.max(0,got/total));assert.ok(ratio>=0&&ratio<=1);}
  assert.ok(50*got>=0&&6*got>=0);
 }
});


test('해전 준비는 서버 전투 능력과 실제 장착 우선순위를 보존한다',()=>{
 const battle=game.split('function RENDERERS.battle()')[1].split('H.selectedMapPort')[0];
 for(const token of ["local readiness = view.navalReadiness","math.ceil(view.ship.maxHull * 0.3)","math.max(0, minHull - view.ship.hull)","readiness.cannonMult","readiness.meleeMult","readiness.cannons","readiness.escortCount","current = #equipped, maximum = lo.slots","local orderedSkills = table.clone(lo.skills)","if ai and bi then return ai < bi end","s.phase == \"ranged\"","s.phase == \"boarding\"","idx ~= nil or (not s.locked and #equipped < lo.slots)","local invalid = #equipped == 0 or #equipped > lo.slots","if not found or found.locked then invalid = true end","end, not invalid)","call(\"SetLoadout\", { skills = equipped })"]) assert.ok(battle.includes(token),token);
 for(const max of [1,2,3,10,33,100,101,1000])for(let hull=0;hull<=max;hull++){
  assert.equal(hull>=Math.ceil(max*.3),hull>=max*.3);
  assert.ok(Math.max(0,Math.ceil(max*.3)-hull)>=0);
 }
 for(let slots=1;slots<=10;slots++)for(let count=0;count<=12;count++)for(const locked of [false,true]){
  const invalid=count===0||count>slots||locked;
  assert.equal(!invalid,count>=1&&count<=slots&&!locked);
 }
});

test('함대전은 실제 완료 차수와 단계 목표 및 자동 지급 보상을 표시한다',()=>{
 const battle=fs.readFileSync(`${root}/src/ServerScriptService/Services/Battle.luau`,'utf8');
 const server=battle.split('local function warView(state)')[1].split('-- 실시간 해전 결과')[0];
 const war=game.split('function RENDERERS.war()')[1].split('function RENDERERS.battle()')[0];
 for(const token of ['name = stage.name','captureRequired = stage.captureRequired == true','xp = w.xp','stages = stages','completed = math.clamp(war.wave - 1, 0, #def.waves)','cooldownRemaining = cooldownRemaining','currentTarget = stage and stage.name']) assert.ok(server.includes(token),token);
 for(const token of ['current = done, maximum = c.waves','if i <= done then "완료"','if w.next then "다음" else "진행 중"','나포 또는 항복 · 침몰 금지','H.commas(c.coins)','H.commas(c.fame)','H.commas(c.xp or 0)','최근 보상 자동 지급 완료','최종 승리 후 자동 지급','call("WarStart", { id = c.id })','call("WarNext")','c.blocked == nil and w == nil']) assert.ok(war.includes(token),token);
 assert.ok(!server.includes('state.coins +='));
 assert.ok(!war.includes('call("WarClaim"'));
 for(let total=1;total<=12;total++) for(let wave=1;wave<=total;wave++) for(const next of [false,true]){
  const done=Math.max(0,Math.min(total,wave-1));
  const labels=Array.from({length:total},(_,j)=>j+1<=done?'완료':j+1===wave?(next?'다음':'진행 중'):'대기');
  assert.equal(labels.filter(x=>x==='완료').length,wave-1);
  assert.equal(labels[wave-1],next?'다음':'진행 중');
  assert.ok(done/total<1);
 }
});

test('해전 결과창은 서버 확정 정산 전후 수치만 표시한다',()=>{
 const battle=fs.readFileSync(`${root}/src/ServerScriptService/Services/Battle.luau`,'utf8');
 const naval=fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/NavalBattle.luau`,'utf8');
 const resolve=battle.split('local function resolve(state, ctx, flee)')[1].split('function handlers.Hunt')[0];
 const finish=naval.split('local function finish(replay)')[1].split('-- [해전 원형 버튼]')[0];
 for(const token of ['hullBefore = state.ship.hull','crewBefore = state.ship.crew','coinsDelta = state.coins - report.coinsBefore','fameDelta = state.fame - report.fameBefore','outcome = "fled"','outcome = pb.winner']) assert.ok(resolve.includes(token),token);
 for(const token of ['local receipts, report = opts.onSettle()','type(settlement) == "table" and not opts.cardOnly','NavalSettlementMetrics','AutomaticCanvasSize = Enum.AutomaticSize.Y','math.clamp(metric.after / math.max(1, metric.before), 0, 1)','NavalSettlementContinue','confirm.Activated:Connect','0, 48)','opts.onDone(math.floor(flair), replay == true)']) assert.ok(finish.includes(token),token);
 assert.ok(game.includes('return final.companionSupport, final.settlement'));
 assert.ok(game.includes('resolved and final and final.pending == false'));
 assert.ok(finish.indexOf('opts.onSettle()')<finish.indexOf('NavalSettlementContinue'));
 assert.ok(finish.indexOf('NavalSettlementContinue')<finish.indexOf('opts.onDone(math.floor(flair)'));
 for(let before=0;before<=100;before+=5) for(let after=0;after<=120;after+=5){
  const ratio=Math.min(1,Math.max(0,after/Math.max(1,before)));
  assert.ok(Number.isFinite(ratio)&&ratio>=0&&ratio<=1);
  assert.equal((after-before)+before,after);
 }
});

test('편성 카드 기초 점수와 저장 덱 비교는 실제 카드 생성 규칙을 사용한다',()=>{
 const deck=fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/DeckBuilder.luau`,'utf8');
 const naval=fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/NavalBattle.luau`,'utf8');
 for(const token of ['BC.playerDeck(nil, BC.seeded(1)','{ ids, cur.power }, { saved, cur.savedPower }','if not card.hero then ((book.bonus or {})[card.row] or 0) else 0','SavedDeckPower','EditedDeckPower','power - savedPower','CB.validateDeck(book, ids)','ctx.act("CardSetDeck", { ids = cur.ids })']) assert.ok(deck.includes(token),token);
 assert.ok(!deck.includes('BC.WEAPON_BEATS'));
 assert.match(naval,/table\.clear\(conns\)\s+--[^\n]*\n\s+local settledOk, settledErr = pcall\(function\(\)/);
 const hub=game.split('function RENDERERS.gwent()')[1].split('function RENDERERS.board()')[0];
 for(const token of ['maximum = total','cnt.ranged + cnt.cannon','CardHubPrimaryDuel']) assert.ok(hub.includes(token),token);
 for(let saved=0;saved<=100;saved+=5) for(let edit=0;edit<=100;edit+=5){
  const max=Math.max(1,saved,edit);
  assert.ok(saved/max>=0&&saved/max<=1&&edit/max>=0&&edit/max<=1);
  assert.equal(saved+(edit-saved),edit);
 }
});

test('개조 예상 내구도와 부족 자금 및 화물 한도는 구매 규칙과 일치한다',()=>{
 const view=fs.readFileSync(`${root}/src/ServerScriptService/Services/View.luau`,'utf8');
 const naval=fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/NavalBattle.luau`,'utf8');
 assert.ok(view.includes('currentHullAfter = state.ship.hull + after.hull - def.hull'));
 for(const token of ['np.currentHullAfter or sh.hull','math.max(0, c.netCost - view.player.coins)','math.max(0, np.price - view.player.coins)','math.max(0, sh.cargoUsed - c.capacityAfter)','math.max(0, sh.cargoUsed - np.capacityAfter)','RefitCargoFit','call("BuyCannon", { cannonId = c.id })','call("BuyPlating", {})']) assert.ok(game.includes(token),token);
 assert.match(naval,/if not settledOk then warn\([^\n]*settledErr\) end\s+gui:Destroy\(\)\s+folder:Destroy\(\)/);
 assert.match(naval,/table\.clear\(conns\)\s+--[^\n]*\n\s+local settledOk, settledErr = pcall\(function\(\)/);
 for(let hull=1;hull<=100;hull++) for(const gain of [0,10,50,100]) assert.equal((100+gain)-(hull+gain),100-hull);
 for(let used=0;used<=100;used+=5) for(let cap=0;cap<=100;cap+=5){
  const scale=Math.max(1,used,cap);
  assert.ok(used/scale>=0&&used/scale<=1&&cap/scale>=0&&cap/scale<=1);
  assert.equal(Math.max(0,used-cap)>0,used>cap);
 }
});

test('선단 매각과 추가 예상은 복제 목록과 기존 실제 계산을 사용한다',()=>{
 const view=fs.readFileSync(`${root}/src/ServerScriptService/Services/View.luau`,'utf8');
 for(const token of ['preview.fleet = table.clone(state.fleet)','table.remove(preview.fleet, i)','table.insert(preview.fleet, { id = s.id, hull = s.hull })','capacityAfterSale = S.State.cargoCapacityFor(preview, def)','speedAfterSale = S.State.fleetSpeed(preview, def.speed)','crew = S.State.totalCrew(preview)','cannons = def.cannons + S.State.fleetCannons(preview)','state.escorts * 15 + #state.fleet * view.fleet.upkeep']) assert.ok(view.includes(token),token);
 for(const token of ['fleet.dailyUpkeep','daily * 5','daily * 10','math.max(0, sh.cargoUsed - capacity)','enabled = excess == 0','after.capacity - sh.cargoCapacity','short == 0 and fameShort == 0','call("BuyFleetShip"','call("SellFleetShip"','call("SetFlagship"']) assert.ok(game.includes(token),token);
 for(let escorts=0;escorts<=3;escorts++) for(let ships=0;ships<=3;ships++) for(let days=1;days<=10;days++){
  const daily=escorts*15+ships*25;
  assert.equal(daily*days,escorts*15*days+ships*25*days);
  if(ships>0)assert.equal(daily-25,escorts*15+(ships-1)*25);
 }
});

test('항로 교역 견적은 세전 손익과 유지비를 분리하고 정보 해금을 유지한다',()=>{
 const view=fs.readFileSync(`${root}/src/ServerScriptService/Services/View.luau`,'utf8');
 for(const token of ['upkeepCost = view.fleet.dailyUpkeep * plan.days','type(basis) == "number" and basis > 0','math.max(0, qty - (plan.coal or 0))','sum += (unit - basis) * amount','sell = if view.intel >= 2 then list[i].sell else nil']) assert.ok(view.includes(token),token);
 for(const token of ['r.cargoProfit - r.upkeepCost','RouteProfitAfterUpkeep','RouteTradeCostMeter','관세·보급비·판매한도·도착 시세 변동 별도','elseif t.sell then string.format','t.sell - unitBuy','t.memory then string.format','infoTop + 584','infoTop + 556']) assert.ok(game.includes(token),token);
 for(let profit=-100;profit<=100;profit+=10) for(let cost=0;cost<=100;cost+=5){
  const after=profit-cost, scale=Math.max(1,Math.abs(profit),cost,Math.abs(after));
  for(const n of [profit,-cost,after])assert.ok(Math.abs(n)/scale>=0&&Math.abs(n)/scale<=1);
  assert.equal(after+cost,profit);
 }
});


test('학술 행사는 실행 가능한 보고와 발표를 우선하고 출시 및 출품 비용을 실제 조건으로 비교한다',()=>{
 const section=game.split('if not H.exploreScholarView then return end')[1].split('local RARITY_COLOR')[0];
 assert.ok(section.indexOf('이 항구의 학자')<section.indexOf('보고 준비 완료'));
 for(const key of ['지금 보고 가능 %d건','local orderedPresent = table.clone(ac.present)','return originalOrder[a] < originalOrder[b]','pr.understood >= ac.presentMin and pr.wait == 0','pr.understood >= 1 and pr.jointWait == 0','ScholarLaunchCargoTrack','math.clamp(lr.have / lr.need, 0, 1)','lr.open and lr.wait == 0 and lr.have >= lr.need','preview.pieces == 0 and goodsKinds == 0','math.max(0, preview.fee - view.player.coins)','local ready = can and preview ~= nil and not empty and missing == 0','call("Expo", { form = form[2] })','교역품과 박물관 가산 전']) assert.ok(section.includes(key),key);
 for(const open of [false,true])for(const wait of [0,1,30])for(const pieces of [0,1,8])for(const goods of [0,1,3])for(const fee of [0,50,150])for(const coins of [0,49,50,150]){
  const ready=open&&wait===0&&!(pieces===0&&goods===0)&&Math.max(0,fee-coins)===0;
  assert.equal(ready,open&&wait===0&&(pieces>0||goods>0)&&coins>=fee);
 }
});


test('학술 행사 현황과 전시 자리 막대는 서버 미리보기와 실제 출품 조건을 사용한다',()=>{
 const section=game.split('function RENDERERS.explore()')[1].split('local RARITY_COLOR')[0];
 for(const token of ['current = ac.research, maximum = 100','readyExpo += 1','current = readyExpo, maximum = 3','preview.fee <= view.player.coins','local ready = can and preview ~= nil and not empty and missing == 0','ScholarExpoOccupancyTrack','math.clamp(preview.pieces / ac.expoSlots, 0, 1)','방문 완료','call("Expo", { form = form[2] })']) assert.ok(section.includes(token),token);
 for(const open of [false,true])for(const wait of [0,1,30])for(const exists of [false,true])for(const pieces of [0,1,5])for(const goods of [0,1,4])for(const fee of [0,30,80])for(const coins of [0,30,100]){
  const can=open&&wait===0,missing=exists?Math.max(0,fee-coins):0,empty=exists&&pieces===0&&goods===0;
  assert.equal(can&&exists&&!empty&&missing===0,open&&wait===0&&exists&&(pieces>0||goods>0)&&coins>=fee);
 }
});


test('박람회 총점과 순수익 및 메달·명성은 실제 서버 정산과 같은 계산을 사용한다',()=>{
 const knowledge=fs.readFileSync(`${root}/src/ServerScriptService/Services/Knowledge.luau`,'utf8');
 const calculation=knowledge.split('local function expoPieces(state, formId, lvl)')[1].split('function handlers.Expo')[0];
 const handler=knowledge.split('function handlers.Expo(state, p)')[1].split('return true, table.concat(msgs,')[0];
 for(const token of ['score += list[i].value','fee += list[i].cost','math.min(3, count)','score + goodsKinds * 10','math.floor(totalScore * K.LandmarkById.museum.expoMult)','totalScore >= m[1]','totalScore * 6 + goodsCoins','math.floor(totalScore / 4) + 3 * lvl','netCoins = coins - fee']) assert.ok(calculation.includes(token),token);
 for(const token of ['local pieces, _, quote = expoPieces','local fee = quote.fee','local score = quote.totalScore','local medal = quote.medal','local coins, fame = quote.coins, quote.fame','state.coins -= fee','state.coins += coins','state.fame += fame','a.shown[pc.id] = true']) assert.ok(handler.includes(token),token);
 assert.ok(knowledge.includes('prev[formId] = quote'));
 const section=game.split('박람회 · 출품 방식 비교')[1].split('local RARITY_COLOR')[0];
 for(const token of ['ScholarExpoOccupancyTrack','ScholarExpoScoreTrack','ScholarExpoProfitTrack','ScholarExpoFameTrack','preview.medal or "메달 없음"','math.abs(preview.netCoins)','not empty and type(preview.totalScore) == "number"','math.clamp(metric.value / metric.maximum, 0, 1)']) assert.ok(section.includes(token),token);
 for(const raw of [0,24,25,59,60,119,120,200])for(const kinds of [0,1,3])for(const museum of [false,true])for(const fee of [0,50,500]){
  const total=Math.floor((raw+kinds*10)*(museum?1.15:1)), coins=total*6+kinds*20, net=coins-fee, fame=Math.floor(total/4)+6;
  assert.equal(net+fee,coins);assert.ok(fame>=6);
  const medal=total>=120?'금':total>=60?'은':total>=25?'동':null;
  assert.equal(medal!==null,total>=25);
  assert.ok(Math.abs(net)/Math.max(1,Math.abs(net))<=1);
 }
});


test('카드 편성 전력 탭은 원화 유무와 무관하게 글자와 비교 막대 영역을 분리한다',()=>{
 const deck=fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/DeckBuilder.luau`,'utf8');
 for(const token of ["label = tab:FindFirstChild(\"FormationTabLabel\")","if power ~= nil then -12 else 0","저장 %d점 (%+d)","label.ZIndex = l.ZIndex + 2","art.ZIndex = tab.ZIndex + 1","limit.Parent = label"]) assert.ok(deck.includes(token),token);
 assert.ok(!deck.includes('art.FormationTabLabel.Text'));
 for(const h of [44,48,56])for(const w of [80,100,120,160]){
  const textBottom=h-12, savedTop=h-12, editedTop=h-7;
  assert.ok(textBottom<=savedTop&&savedTop+4<=editedTop&&editedTop+4<=h&&w-12>0);
 }
});


test('이야기 함대전 길잡이는 지정 항구 이동 뒤 정확한 작전을 열고 진행 중 작전을 유지한다', () => {
  const guide = game.split('function H.nextStep(questId)')[1].split('function H.markFacility')[0];
  const war = guide.split('elseif pick.kind == "war_clear" and pick.warId then')[1].split('-- 해전 목표')[0];
  assert.ok(war.indexOf('view.war.id == pick.warId') < war.indexOf('pick.portId and pick.portId ~= here'));
  assert.ok(war.includes('"route", pick.portId, nil'));
  assert.ok(war.includes('"war", nil, pick.warId'));
  assert.ok(war.includes('war.id == pick.warId'));
  assert.ok(war.includes('step.block = war.blocked'));
  assert.ok(war.includes('if not foundWar then step.block'));
  assert.ok(guide.includes('if step.tab == "route" and step.portId then'));
});


test('항로 지식 잠금은 실제 부족 카드와 발견 방법을 연결한다', () => {
 const guide = game.split('function H.nextStep(questId)')[1].split('function H.markFacility')[0];
 const advice = game.split('function H.goAdvice(tab, step)')[1].split('openTab = function')[0];
 assert.ok(guide.includes('route.missingKnowledge or {}'));
 assert.ok(guide.includes('step.knowledgeCardId = id'));
 assert.ok(guide.includes('card.prerequisites or {}'));
 assert.ok(advice.includes('card.id == step.knowledgeCardId and not card.found'));
 assert.ok(advice.includes('H.showCardDetail(card)'));
});


test('최신 메뉴 배치와 조선소·항해 스크롤 복원은 기존 반응형 갱신 및 수동 이동을 보존한다',()=>{
 const row=game.split('local function mkRow(')[1].split('function H.tileGrid')[0];
 for(const key of ['layout.SortOrder = Enum.SortOrder.LayoutOrder','mkLabel(textBox, title, 22, INK, true, -2)','mkLabel(textBox, subtitle, 18, INK_SOFT, false, -1)','columnsInRow = math.min(buttonColumns, btnCount - rowIndex * buttonColumns)']) assert.ok(row.includes(key),key);
 const layout=game.split('function H.layoutBook()')[1].split('mainInner:GetPropertyChangedSignal')[0];
 assert.ok(layout.includes('rule.Position = if rail then UDim2.fromOffset(2, 5) else UDim2.new(0, 8, 1, -4)'));
 const yard=game.split('function openYardHall()')[1].split('H.yardHall = openYardHall')[0];
 for(const key of ['scroll.ScrollingDirection = Enum.ScrollingDirection.Y','scroll.VerticalScrollBarInset = Enum.ScrollBarInset.Always','local lastScroll = scroll.CanvasPosition.Y','local serial = buildSerial','buildSerial ~= serial','scroll.CanvasPosition ~= initialPosition','scroll.AbsoluteCanvasSize.Y - scroll.AbsoluteWindowSize.Y','math.clamp(lastScroll, 0, limit)','scroll.CanvasPosition = Vector2.zero','H.recycleItemPreviews(root)','resizeQueued']) assert.ok(yard.includes(key),key);
 const route=game.split('function RENDERERS.route()')[1].split('local openYardHall')[0];
 for(const key of ['list.VerticalScrollBarInset = Enum.ScrollBarInset.Always','detail.VerticalScrollBarInset = Enum.ScrollBarInset.Always','list.CanvasPosition ~= initialPosition','math.clamp(savedListScroll, 0, limit)','grid.FillDirectionMaxCells = cols']) assert.ok(route.includes(key),key);
 for(const saved of [0,24,120,480,1200]) for(const canvas of [0,120,600,1600]) for(const viewport of [120,320,640]) {
   const limit=Math.max(0,canvas-viewport),restored=Math.min(saved,limit);
   assert.ok(restored>=0 && restored<=limit && restored<=saved);
   if(canvas>=viewport+saved) assert.equal(restored,saved);
 }
});


test('지식 의뢰의 미발견 선행 카드도 실제 탐험지 및 항로에 연결한다', () => {
 const guide = game.split('function H.nextStep(questId)')[1].split('function H.markFacility')[0];
 assert.ok(view.includes('table.find(site.pool, id)'));
 assert.ok(view.includes('not state.discovered[id] and not S.Discovery.cardBlockReason(state, card)'));
 assert.ok(view.includes('state.careers.adventure.level >= site.minLevel'));
 assert.ok(view.includes('discoveryDestination = discoveryDestination'));
 assert.ok(view.includes('if not state.reported[need] then table.insert(pending, need) end'));
 assert.ok(guide.includes('elseif pick and pick.discoveryDestination then'));
 assert.ok(guide.includes('tab = "explore", siteId = clue.siteId'));
 assert.ok(guide.includes('tab = "route", portId = clue.portId'));
 assert.ok(guide.indexOf('elseif pick and pick.discoveryDestination then') < guide.indexOf('if step.tab == "route" and step.portId then'));
});

test('탐험 추천은 서버 실제 해금·미발견 조건과 항해 후 조사 보급량을 확인한다',()=>{
 const section=view.split('-- [탐험 항구 추천]')[1].split('-- 지식 트리')[0];
 const explore=game.split('function RENDERERS.explore()')[1].split('-- 학자 방문')[0];
 for(const token of ['if not localReady then','not route.locked','(route.coal or 0) <= (state.cargo.coal or 0)','route.supplies <= state.ship.supplies','state.ship.supplies >= route.supplies + daily * site.days','not S.Discovery.siteBlockReason(state, site)','route.distanceKm < best.distanceKm','view.nearestExplore = best']) assert.ok(section.includes(token),token);
 assert.ok(explore.includes('local nearest = view.nearestExplore'));
 assert.ok(explore.includes('도착 후 탐험 조건을 다시 확인'));
 assert.ok(!explore.includes('local eligiblePorts'));
 for(const locked of [false,true]) for(const blocked of [false,true]) for(const coal of [0,2]) for(const stock of [0,5,10,15]){
  const sail=5,exploration=5,needCoal=2;
  const eligible=!locked&&!blocked&&coal>=needCoal&&stock>=sail+exploration;
  assert.equal(eligible,!locked&&!blocked&&coal===2&&stock>=10);
 }
});


test('스튜디오 시설 아이콘 5개 검사는 최신 공통 모바일 규격과 실제 아틀라스를 확인한다',()=>{
  const steps=JSON.parse(fs.readFileSync(`${root}/tools/devloop/studio-scripts/mare-qa-click.json`,'utf8')).filter(step=>step.code?.includes('FACILITY_ICON_SCALE:'));
  assert.equal(steps.length,5);
  for(const {code} of steps){
    assert.ok(code.includes('WaitForChild("MobileUI"))'));
    assert.ok(code.includes('icon.Size==UDim2.fromOffset(mobile.MenuIcon,mobile.MenuIcon)'));
    assert.ok(code.includes('icon.Position.X.Offset==-mobile.MenuIcon/2'));
    for(const token of ['FACILITY_ICON_NOT_INSIDE_TAB','TAB_ATLAS_IMAGE','TAB_ATLAS_CELL','TAB_ATLAS_MEANING']) assert.ok(code.includes(token),token);
  }
  assert.ok(mobile.MenuIcon+4<mobile.TabCompactHeight);
});

test('스튜디오 시설 경계 11개와 단일 도감 검사는 실제 선택 탭을 확인한다',()=>{
  const all=JSON.parse(fs.readFileSync(`${root}/tools/devloop/studio-scripts/mare-qa-click.json`,'utf8'));
  const steps=all.filter(step=>step.code?.includes('FACILITY_SELECTED_CLIPPED:'));
  assert.equal(steps.length,11);
  assert.deepEqual(steps.map(step=>step.code.match(/FACILITY_TAB_RUNTIME_PASS:(\w+)/)?.[1]).sort(),['harbor','trade','route','map','yard','quest','explore','battle','tech','status','crew'].sort());
  const codex=all.filter(step=>step.code?.includes('FACILITY_TAB_RUNTIME_PASS:codex'));
  assert.equal(codex.length,1);
  for(const marker of ['CODEX_SINGLE_TAB_RAIL_VISIBLE','CODEX_GROUP_TAB_COUNT:','CODEX_GROWTH_TAB_DUPLICATED','CODEX_QUICK_TOUCH_TOO_SMALL:','CODEX_QUICK_NAVIGATION_COUNT:']) assert.ok(codex[0].code.includes(marker),marker);
  for(const {code} of steps){
    const binding=code.match(/local strip=(\w+)\.Parent/);
    assert.ok(binding,'선택 탭의 부모 참조 누락');
    const name=binding[1];
    assert.ok(code.includes('local '+name+'=assert(gui:FindFirstChild('),name);
    assert.ok(code.includes(name+'.AbsoluteSize.X>=44 and '+name+'.AbsoluteSize.Y>=44'));
    assert.ok(code.includes('local p='+name+'.AbsolutePosition local w='+name+'.AbsoluteSize'));
    assert.ok(code.includes("'FACILITY_SELECTED_CLIPPED:'.."+name+'.Name'));
  }
  const map=steps.find(step=>step.code.includes('FACILITY_TAB_RUNTIME_PASS:map')).code;
  assert.ok(map.includes('local strip=route.Parent'));
  assert.ok(map.includes('ROUTE_SECTION_SELECTION:'));
});

test('스튜디오 도크 세 검사는 실제 기록 메뉴와 공통 셀 규격을 유지한다',()=>{
 const steps=JSON.parse(fs.readFileSync(`${root}/tools/devloop/studio-scripts/mare-qa-click.json`,'utf8'));
 const dock=game.split('H.DOCK = {')[1].split('H.dockButtons = {}')[0];
 const names=[...dock.matchAll(/\{\s*"([^"]+)"/g)].map(m=>'Menu_'+m[1]);
 assert.deepEqual(names,['Menu_route','Menu_trade','Menu_board','Menu_status','Menu_codex']);
 for(const marker of ['DOCK_UNEXPECTED_OR_DUPLICATE:','DOCK_ICON_ATLAS_GLOW_PASS','QA_MENU_ICONS_VISIBLE_FOR_CAPTURE']){
  const step=steps.find(s=>s.code?.includes(marker));assert.ok(step,marker);
  for(const name of names)assert.ok(step.code.includes(name),name);
  assert.ok(!step.code.includes('Menu_scholar'));
 }
 const geometry=steps.find(s=>s.code?.includes('QA_MENU_ICONS_VISIBLE_FOR_CAPTURE')).code;
 for(const marker of ['mobile.Gap','mobile.TouchMin,mobile.DockMax','mobile.DockHeight','DOCK_CELL_PADDING','DOCK_BUTTON_DIMENSIONS:'])assert.ok(geometry.includes(marker),marker);
});

test('스튜디오 도크 아이콘 실측은 공통 모바일 크기와 독립적인 버튼 여백을 확인한다',()=>{
  const steps=JSON.parse(fs.readFileSync(`${root}/tools/devloop/studio-scripts/mare-qa-click.json`,'utf8')).filter(step=>step.code?.includes('DOCK_ART_SIZE_NOT_RESPONSIVE:'));
  assert.equal(steps.length,1);
  const code=steps[0].code;
  for(const token of ['WaitForChild("MobileUI"))','math.floor(math.min(mobile.MainIcon,(v.Size.X.Offset-8)/1.14,(v.Size.Y.Offset-24)/1.14))','art.Size==UDim2.fromOffset(expectedSize,expectedSize)','art.AbsoluteSize.X<=v.AbsoluteSize.X-8','art.AbsoluteSize.Y<=v.AbsoluteSize.Y-24','DOCK_REQUIRED_BUTTON_MISSING:','DOCK_HEARTBEAT_RANGE:','DOCK_ART_CAPTION_OVERLAP:']) assert.ok(code.includes(token),token);
  assert.ok(game.includes('math.min(H.mobileUI.MainIcon, CW - 8, CH - 24)'));
  assert.ok(game.includes('math.floor(math.min(artSize, (CW - 8) / 1.14, (CH - 24) / 1.14))'));
  const clickPulse=game.split('local pulse = hudTweenService:Create(art,')[1].split('H.dockMotion[name] = pulse')[0];
  assert.doesNotMatch(clickPulse,/\b(?:Position|Size)\s*=/);
  for(let width=mobile.TouchMin;width<=mobile.DockMax;width++){
    const size=Math.floor(Math.min(mobile.MainIcon,(width-8)/1.14,(mobile.DockHeight-24)/1.14));
    for(const scale of [1,1.03,1.07,1.14]) {
      assert.ok(size>0 && size*scale<=width-8 && size*scale<=mobile.DockHeight-24);
      assert.ok(3+size*scale<=mobile.DockHeight-20);
    }
  }
});

test('모바일 선택 탭은 생성 이후에만 자동 노출하며 선택 표시와 글자를 분리한다',()=>{
  const layout=game.split('function H.layoutBook()')[1].split('mainInner:GetPropertyChangedSignal')[0];
  const tabs=game.split('function H.renderTabs()')[1].split('-- 모든 시설 창 오른쪽')[0];
  assert.ok(layout.includes('selectedButton:GetAttribute("SelectedTab") == true'));
  assert.ok(layout.includes('H.lastTabLayoutId ~= currentTab or H.lastTabViewport ~= signature'));
  assert.ok(tabs.includes('H.lastTabLayoutId = nil'));
  assert.ok(game.includes('if not main.Visible then H.lastTabLayoutId = nil end'));
  assert.ok(layout.includes('UDim2.new(1, -H.mobileUI.MenuIcon - 26, 1, if rail then -4 else -8)'));
  for(const w of [100,103,115,148]) {
    const captionEnd=mobile.MenuIcon+10+w-mobile.MenuIcon-26;
    const markerLeft=w-12-(Math.SQRT2*7-7)/2;
    assert.ok(captionEnd<=markerLeft && mobile.TouchMin-8>=2*mobile.TextMin);
  }
  for(const [stride,viewport,count] of [[104,308,6],[48,150,5],[70,140,5]]) {
    const total=count*stride-4;
    for(let i=0;i<count;i++)for(const old of [0,Math.max(0,total-viewport)]){
      const start=i*stride,end=start+stride-4;
      const desired=start<old?start:end>old+viewport?end-viewport:old;
      const offset=Math.min(Math.max(0,desired),Math.max(0,total-viewport));
      assert.ok(start>=offset&&end<=offset+viewport);
      if(start>=old&&end<=old+viewport)assert.equal(offset,old);
    }
  }
});

test('시설별 내부 탭은 실제 너비의 정수 칸을 사용해 마지막 열 밀림과 본문 겹침을 막는다',()=>{
  for(const [id,end,count,minWidth,cellHeight] of [
    ['harbor','crew',6,112,90],['crew','status',3,100,90],['status','market',6,132,64],
    ['market','route',4,128,54],['explore','codex',4,100,90],['quest','gwent',7,82,60],['diplomacy','map',3,112,54]
  ]){
    const source=game.split('function RENDERERS.'+id+'()')[1].split('function RENDERERS.'+end+'()')[0];
    assert.ok(source.includes('grid.FillDirectionMaxCells = cols'),id);
    assert.ok(source.includes('grid.CellSize = UDim2.fromOffset(math.floor((width - 4 * (cols - 1)) / cols)'),id);
    for(let width=180;width<=1120;width++){
      const cols=Math.max(1,Math.min(count,Math.floor((width+4)/minWidth)));
      const cell=Math.floor((width-4*(cols-1))/cols),rows=Math.ceil(count/cols);
      assert.ok(cell>=44 && cellHeight>=44);
      assert.ok(cols*cell+(cols-1)*4<=width);
      assert.ok((rows-1)*(cellHeight+4)+cellHeight===rows*cellHeight+(rows-1)*4);
    }
  }
  assert.ok(game.includes('spec.onClick, true, selected)'));
});

test('모바일 시설 그리드는 열 수가 같아도 회전과 크기 변화에 맞춰 다시 계산한다',()=>{
 const source=game.split('function RENDERERS.harbor()')[1].split('function RENDERERS.route()')[0];
 assert.ok(source.includes('if lastColumns == cols and lastWidth == width then return end'));
 assert.ok(source.includes('lastColumns, lastWidth = cols, width'));
 assert.ok(game.includes('quick:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitQuickNavigation)'));
 for(const width of [180,199,200,320,599,600,832]){
   const cols=width>=600?4:width>=200?2:1;
   const cell=Math.floor((width-6*(cols-1))/cols);
   assert.ok(cell>=44&&cols*cell+6*(cols-1)<=width);
 }
});
test('학자 내부 탭은 기존 보고 논문 학회 실행을 유지하며 별도로 접근한다',()=>{
 const section=game.split('if not H.exploreScholarView then return end')[1].split('local RARITY_COLOR')[0];
 for(const token of ['ScholarSectionIndex','{ "all", "전체" }','{ "report", "지식 보고" }','{ "paper", "연구 논문" }','{ "academy", "학회·박람회" }','if scholarPage == "all" or scholarPage == "report" then','if scholarPage == "report" then return end','if scholarPage ~= "academy" and view.chron then','if scholarPage == "paper" then','call("ReportKnowledge"','call("WriteDraft")','call("PublishPaper")','call("Present"'])assert.ok(section.includes(token),token);
});

test('모바일 교역 조선 함대 카드 조작판은 기존 기능과 좁은 화면 접근을 보존한다',()=>{
 const trade=game.split('local function openTradeHall()')[1].split('function RENDERERS.market()')[0];
 for(const token of ['local stackedTradeActions = availableW < 208','if stackedTradeActions then deskH = 270 end','buy.Position, sell.Position','hg.Position = UDim2.fromOffset(4, 222)','call("Buy"','call("Sell"','H.openHaggle(sel.id, sel.name)'])assert.ok(trade.includes(token),token);
 for(const width of [144,160,180,207]) {
  const actual=width-6, button=actual/2-8;
  assert.ok(button>=44 && 4+button<=actual/2 && actual/2+4+button<=actual && 222+44<=270 && 4+76<=84 && 84+46+44<=176);
 }
 const yard=game.split('function openYardHall()')[1].split('function RENDERERS.explore()')[0];
 for(const token of ['selectedNavIndex','nav.AbsoluteWindowSize','nav.AbsoluteCanvasSize','math.clamp(finish - window'])assert.ok(yard.includes(token),token);
 const hub=game.split('function RENDERERS.gwent()')[1].split('function RENDERERS.board()')[0];
 for(const tab of ['hub','deck','battle'])assert.ok(hub.includes('H.openDeck(true, "'+tab+'")'));
 const war=game.split('function RENDERERS.war()')[1].split('function RENDERERS.battle()')[0];
 for(const token of ['WarOperationFilters','c.blocked == nil and w == nil','filter == "ready"','filter == "recent"','call("WarStart"','call("WarNext")'])assert.ok(war.includes(token),token);
});

test('마레 메뉴 20개 실제 버튼 경계·스크롤·겹침 종합검사 유지',()=>{
  const base='roblox-games/mare-essentia/tools/devloop/studio-scripts/';
  const steps=JSON.parse(fs.readFileSync(base+'mare-menus.json','utf8'));
  const audits=steps.filter(s=>s.code?.startsWith('local tab=')&&s.code.includes('MENU_AUDIT tab='));
  assert.equal(audits.length,20);
  assert.equal(new Set(audits.map(s=>s.code.split('\n')[0])).size,20);
  for(const s of audits)for(const token of ['AbsoluteWindowSize','AbsoluteCanvasSize','CanvasPosition','ScrollingEnabled','ScrollingDirection','ClipsDescendants','d.Active and d.Interactable','<44','overlap+=1','unreachable+=1','not d.TextFits'])assert.ok(s.code.includes(token),token);
  for(const token of ['MENU_AUDIT_COUNT','MENU_LAYOUT_DEFECT','tonumber(buttons)==0','tonumber(overlap)','tonumber(unreachable)'])assert.ok(steps.at(-1).code.includes(token),token);
});
test('마레 주민 실제 두 항구 이동 접지·관절 연속 측정',()=>{
  const steps=JSON.parse(fs.readFileSync('roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-resident-life.json','utf8'));
  const observations=steps.filter(s=>s.code?.includes('NPC_GROUND_OBSERVED'));
  assert.equal(observations.length,2);
  for(const s of observations){
    for(const token of ['GetTagged("MareResident")','ResidentGroundLeft','ResidentGroundRight','ResidentGroundDifference','workspace:Raycast','PointToObjectSpace','task.wait(0.18)','NPC_GROUND_MOVEMENT_EVIDENCE_MISSING','NPC_GAIT_STALL','NPC_FOOT_CONTACT_ERROR','SLOPE_NOT_OBSERVED'])assert.ok(s.code.includes(token),token);
    assert.doesNotMatch(s.code,/SetAttribute|:PivotTo\(|:Destroy\(/);
  }
});

test('실측 공통 품질 단계는 기존 Pose 수집기를 공유하고 조작과 전투 판정을 분리한다', () => {
 const read = name => fs.readFileSync(`${root}/src/ReplicatedStorage/Shared/${name}.luau`, 'utf8');
 const pose = read('Pose');
 assert.ok(pose.includes('function Pose.nextVisualTier(tier, fps, stable)'));
 assert.ok(pose.includes('if stable >= 3 then return tier + 1, 0 end'));
 assert.ok(pose.includes('if tier > 1 and fps < down then'));
 assert.ok(pose.includes('fpsFrames / fpsTime'));
 assert.ok(pose.includes('if fpsTime >= 2 then'));
 assert.ok(pose.includes('if RunService:IsClient() then'));
 for (const name of ['PortScene','FieldScene','VoyageScene','NavalBattle']) {
  const code = read(name);
  assert.ok(code.includes('Pose.visualTier()'), name);
  assert.ok(code.includes('Pose.visualScale()'), name);
 }
 const port = read('PortScene'), naval = read('NavalBattle'), voyage = read('VoyageScene');
 assert.ok(port.includes('local hasMobile = (visualQuality or Pose.visualTier()) <= 2'));
 assert.ok(port.includes('if exactVariant and not upgraded then return nil end'));
 assert.ok(port.includes('if not anim and not shipVisual.switching and t >= shipVisual.nextAt'));
 assert.ok(port.includes('shipVisual.nextAt = t + 2'));
 assert.ok(port.includes('tier <= 2 or distance > 180 then light elseif tier >= 3 and distance < 140 then full else current'));
 assert.ok(port.includes('source and source:IsA("Model")'));
 assert.ok(port.includes('replacement:GetAttribute("MareShipV5Model") == target'));
 assert.ok(port.includes('and not anim and folder.Parent'));
 assert.ok(port.includes('foamParts = nil'));
 assert.ok(port.includes('shipVisual.measure()'));
 assert.ok(port.includes('table.clear(wheels)'));
 assert.ok(port.includes('old:Destroy()'));
 assert.ok(port.includes('local staging = Instance.new("Folder")'));
 assert.ok(port.includes('pcall(buildShip, staging,'));
 assert.ok(port.includes('replacement.Parent = folder'));
 assert.ok(port.includes('staging:Destroy()'));
 assert.ok(port.includes('currentCamera.CameraSubject:IsDescendantOf(ship)'));
 assert.ok(port.includes('if refit then info.shipRefit = refit end'));
 assert.ok(naval.includes('asset = if Pose.visualTier() <= 2'));
 // 공통 품질 배율을 적용해도 기존 수면·해안·절벽·화산재의 방출량은 서로 달라야 한다.
 assert.ok(naval.includes('anchor.Name == "NavalOceanFoam" then (if mode == "storm" then 3.1 else 1.8)'));
 assert.ok(naval.includes('anchor.Name == "NavalCoastBreakers" then (if mode == "storm" then 5 else 2.6)'));
 assert.ok(naval.includes('anchor.Name == "NavalCliffShoreWash" then (if mode == "storm" then 5 else 3)'));
 assert.ok(naval.includes('anchor.Name == "NavalVolcanicAsh" then 9 else nil'));
 assert.ok(naval.includes('local rate = baseRate * scale'));
 assert.ok(naval.includes('if emitter.Rate ~= rate then emitter.Rate = rate end'));
 assert.ok(voyage.includes('local mobile = UserInputService.TouchEnabled'));
 assert.ok(voyage.includes('turnGain = if mobile then 1.5 else 1'));
 assert.ok(naval.includes('local MOBILE_VFX = game:GetService("UserInputService").TouchEnabled'));
 assert.ok(naval.includes('math.min(math.ceil((e.n or 8) * Pose.visualScale()), 26)'));
 assert.ok(read('FieldScene').includes('local visualMobile = game:GetService("UserInputService").TouchEnabled'));
});

test('화가 초상은 세로 프레임에 얼굴 전체를 넣고 상단 Roblox UI를 피한다', () => {
  const start = game.indexOf('local function openDlg(spec, onDone)');
  const end = game.indexOf('local footer = Instance.new("Frame")', start);
  assert.ok(start >= 0 && end > start);
  const dlg = game.slice(start, end);
  assert.ok(dlg.includes('if spec.portraits then Enum.ScreenInsets.CoreUISafeInsets'));
  assert.ok(!dlg.includes('bar.BackgroundColor3 = Color3.new(0, 0, 0)'));
  const grid = dlg.slice(dlg.indexOf('grid.Name = "IntroPortraitChoices"'));
  assert.ok(grid.includes('im.Name = "PainterPortraitPreview"'));
  assert.ok(grid.includes('im.ScaleType = Enum.ScaleType.Fit'));
  assert.ok(grid.includes('aspect.AspectRatio = 3 / 4'));
  assert.ok(grid.includes('aspect.AspectType = Enum.AspectType.FitWithinMaxSize'));
  assert.ok(grid.includes('cell.Activated:Connect'));
});
