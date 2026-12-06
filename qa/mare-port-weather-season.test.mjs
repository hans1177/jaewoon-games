// [날씨·계절 땅 표현] 2026-11-29 오너: "비·눈 땅에 표현, 날씨 계절 표현 다양하게 제대로"
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
const scene = fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortScene.luau', 'utf8');
const game = fs.readFileSync('roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau', 'utf8');
test('항구 장면에 날씨가 전달된다(예전엔 없음)', () => {
  assert.match(game, /weather = \(function\(\)\n\t\t\tlocal okW, w = pcall\(function\(\) return require\(Shared:WaitForChild\("Voyage"\)\)\.weather/);
});
test('계절·날씨별 땅·길·지붕·나무 표현과 내리는 비·눈·계절 입자', () => {
  for (const look of ['"snow"', '"wet"', '"autumn"', '"spring"', '"dry_summer"', '"monsoon_green"', '"dry_bright"']) assert.ok(scene.includes(look), look);
  for (const n of ['"PortSnowfall"', '"PortRainfall"', '"PortSeasonDrift"', '"PortGroundLook"', '"PortWeatherAudit"']) assert.ok(scene.includes(n), n);
  assert.ok(!scene.includes('PortCultures.REGION'), '정의 안 된 전역 금지');
  assert.match(scene, /source\.CFrame = CFrame\.new\(cam\.CFrame\.Position \+ Vector3\.new\(0, 26, 0\)\)/);
});

test('자산 수입 완료 및 같은 항구 입항 중에는 장면을 강제 재생성하지 않는다', () => {
  const start = game.indexOf('syncScene = function()');
  const end = game.indexOf('function H.measurePortTransition', start);
  assert.ok(start >= 0 && end > start);
  const sync = game.slice(start, end);
  assert.doesNotMatch(sync, /MareAssetsSettled|sceneKey = nil/);
  assert.match(sync, /H\.scenePortId == p\.portId and sceneCtl and sceneCtl\.arriving and sceneCtl\.arriving\(\)/);
  assert.match(sync, /onArrived = function\(\)[\s\S]*?syncScene\(\)/);
  assert.match(scene, /anim = nil\s+if info\.onArrived then task\.defer\(info\.onArrived\) end/);
  assert.match(sync, /PortSceneBuildCount/);
});
test('같은 항구의 날씨 갱신은 기존 장면에서 원래 표면과 입자 연결을 복구한다', () => {
  assert.match(scene, /PortWeatherInput"\) == w and folder:GetAttribute\("PortSeason"\) == season then return end/);
  assert.match(scene, /surface\.Color, surface\.Material, surface\.Reflectance = original\.color, original\.material, original\.reflectance/);
  assert.match(scene, /weatherBase\[d\] = \{ color = d\.Color, material = d\.Material, reflectance = d\.Reflectance \}/);
  assert.match(scene, /if previousSource then previousSource:Destroy\(\) end/);
  assert.match(scene, /source\.Destroying:Connect\(function\(\) follow:Disconnect\(\) end\)/);
  assert.match(scene, /local controls = \{ setDay = updateWeather, refreshConstruction = info\.refreshConstruction, refreshCelebration = info\.refreshCelebration \}/);
  assert.match(game, /if key == sceneKey then[\s\S]*?sceneCtl\.refreshConstruction\(construction, sim\)[\s\S]*?sceneCtl\.setDay\(p\.day\)/);
});

test('경제 수치와 출항 실패가 불필요한 전체 장면 재생성을 유발하지 않는다', () => {
  assert.match(game, /table\.sort\(boostIds\)/);
  assert.match(scene, /math\.min\(5, math\.floor\(math\.clamp\(unemp - 8, 0, 24\) \/ 4\)\)/);
  assert.match(scene, /math\.min\(4, math\.floor\(math\.clamp\(idx - 105, 0, 80\) \/ 20\)\)/);
  assert.match(game, /if econIndex >= 130 then "market"/);
  assert.match(game, /if \(eco\.migration or 0\) >= 25 then "migration"/);
  assert.match(game, /if result and result\.ok then sceneKey = nil end/);
  assert.match(game, /if not PortScene then return end[^\n]*\n\s*if not view then return end/);
});

test('동일 공사 필지의 공정 변경은 기존 모델과 주민을 유지한다', () => {
  assert.match(scene, /local function refreshConstruction\(nextConstruction, nextSim\)/);
  assert.match(scene, /if plot\.phase ~= phase or plot\.settled ~= settled then/);
  assert.match(scene, /if stage > phase then\s+if model and model\.Parent then model:Destroy\(\); changed = true end/);
  assert.match(scene, /elseif not model or not model\.Parent then/);
  assert.match(scene, /ConstructionPlacedPhase", placed/);
  assert.match(scene, /refreshConstruction\(info\.construction, info\.sim\)/);
  assert.match(scene, /info\.refreshConstruction = refreshConstruction/);
  const key = game.split('\n').find(line => line.includes('local key = p.portId'));
  assert.ok(key);
  assert.doesNotMatch(key, /construction|\|C/);
  assert.ok(!game.includes('local constructionSites = {}'));
  assert.ok(scene.includes('if not wanted[i] then'));
  assert.ok(scene.includes('constructionPlots[i] = nil'));
  assert.ok(scene.includes('if not constructionPlots[i] then'));
  assert.ok(scene.includes('for _, worker in plot.workers do'));
  assert.ok(scene.includes('plot.mark:Destroy()'));
  assert.ok(scene.includes('info.auditResidents(plot.workers)'));
  assert.match(game, /sceneCtl\.refreshConstruction\(construction, sim\)/);
  assert.match(scene, /if changed then folder:SetAttribute\("PortWeatherInput", nil\) end/);
});

test('완공 축하 기간 변경은 승인된 깃발만 갱신한다', () => {
  assert.match(scene, /info\.refreshCelebration = function\(celebrate\)/);
  assert.match(scene, /if name == lastName and settled == lastSettled then return end/);
  assert.match(scene, /for _, model in flags do\s+if model\.Parent then model:Destroy\(\) end/);
  assert.match(scene, /if not flags\[i\] or not flags\[i\]\.Parent then/);
  assert.match(scene, /flags\[i\] = importedModel\(folder, "Castle", "flag-banner-short", at, 7, false\)/);
  assert.match(scene, /info\.refreshCelebration\(info\.celebrate\)/);
  assert.match(game, /sceneCtl\.refreshCelebration\(H\.buildCelebrate\)/);
});

// 개별 주민 슬롯과 기존 충돌 검사 연결의 소스 회귀 검사.
test('경제 주민 수 증감은 기존 항구에서 해당 슬롯만 갱신한다', () => {
  const key = game.split('\n').find(line => line.includes('local econBucket ='));
  assert.ok(key);
  assert.doesNotMatch(key, /idleCount|busyCount|unemployment/);
  assert.match(game, /sceneCtl\.refreshEconomyResidents\(eco\.index, eco\.unemployment\)/);
  assert.ok(scene.includes('local slots = { idle = {}, busy = {} }'));
  assert.ok(scene.includes('for i = 5, count + 1, -1 do'));
  assert.ok(scene.includes('table.remove(walkers, index)'));
  assert.ok(scene.includes('if entry.model.Parent then entry.model:Destroy() end'));
  assert.ok(scene.includes('list[i] == nil or (list[i] == false and settled and lastSettled == false)'));
  assert.ok(scene.includes('info.auditResidents({ entry })'));
  assert.ok(scene.includes('for _, walker in candidates or walkers do'));
  assert.ok(scene.includes('controls.refreshEconomyResidents = info.refreshEconomyResidents'));
});

// 기존 랜드마크 건축 해금은 유지하며 소유 표시만 부분 갱신한다.
test('랜드마크 소유 변경은 기존 시설을 유지하고 해당 깃발만 갱신한다', () => {
  assert.ok(!game.includes('table.concat(builtIds'));
  assert.ok(game.includes('sceneCtl.refreshLandmarkOwnership(owned)'));
  assert.ok(scene.includes('info.refreshLandmarkOwnership(info.builtLandmarks)'));
  assert.ok(scene.includes('local ownedFlags = {}'));
  assert.ok(scene.includes('owned[id] == true or (id == "academy" and owned.hall == true)'));
  assert.ok(scene.includes('ownedFlags[id] = nil'));
  assert.ok(scene.includes('existing:Destroy(); changed = true'));
  assert.ok(scene.includes('flag.Name = "LandmarkOwnedFlag_" .. id'));
  assert.ok(scene.includes('folder:GetAttribute("PortNationFlagColor")'));
  assert.ok(scene.includes('lvl >= lm.minLevel and year >= (lm.since or 0) and (not lm.tech or adopted[lm.tech])'));
});

// 기존 인구 표본 규칙 및 동선 검사는 유지하며 골목과 광장의 슬롯을 증감한다.
test('골목·광장 주민 표본은 같은 장면에서 인구에 따라 개별 갱신한다', () => {
  assert.ok(scene.includes('math.clamp(math.floor(nextSim.residents / 6), 0, 14)'));
  assert.ok(scene.includes('math.clamp(math.floor(math.max(0, tonumber(nextSim.residents) or 0) / 12), 0, 4)'));
  for (const name of ['Street', 'Plaza']) {
    assert.ok(scene.includes('info.refresh' + name + 'Residents(info.sim)'));
    assert.ok(game.includes('sceneCtl.refresh' + name + 'Residents(sim)'));
    assert.ok(scene.includes('Port' + name + 'ResidentCount'));
  }
  assert.ok(scene.includes('streetSlots[i] = nil'));
  assert.ok(scene.includes('plazaSlots[i] = nil'));
  assert.ok(scene.includes('info.auditResidents(added)'));
  assert.ok(scene.includes('if sparring then return end'));
  // 직종·궁정·항만 인력도 부분 갱신하므로 인구 숫자만으로 장면을 재생성하지 않는다.
  assert.ok(!game.includes('math.floor(sim.residents / 4)'));
  for (const name of ['HarborPorters', 'RegionalHarborWorkers', 'ScheduledResidents', 'YardResidents', 'SpecialistResidents', 'RoyalResidents']) {
    assert.ok(game.includes('sceneCtl.refresh' + name + '(sim)'), name);
  }
  assert.ok(scene.includes('if touch then math.min(30, 9 + lvl * 4) else math.min(48, 12 + lvl * 8)'));
});

// 실제 항만 고용과 거주민에 맞춰 기존 부두 하역 인력만 증감한다.
test('부두 하역 인력은 기존 고용·인구·모바일 제한을 따라 개별 갱신한다', () => {
  const from = scene.indexOf('info.refreshHarborPorters = function(nextSim)');
  const to = scene.indexOf('-- 낚시: 부두', from);
  assert.ok(from >= 0 && to > from);
  const porters = scene.slice(from, to);
  for (const token of [
    'PortBuildings.harborVisual(lvl, nextSim and nextSim.buildings).porters',
    '(nextSim.jobs.laborer or 0) <= 0 then porters = 0',
    'math.floor(nextSim.residents / 5)',
    'if touchJobs then porters = math.min(porters, 2) end',
    'porterSlots[i] = nil',
    'table.remove(walkers, index)',
    'info.auditResidents({ entry })',
    'holdProp(fig, "Cargo", pick({ "box-open", "barrel", "bag" }), 2.2)',
    'PortHarborPorterCount',
    'info.refreshHarborPorters(info.sim)'
  ]) assert.ok(porters.includes(token), token);
  assert.ok(game.includes('sceneCtl.refreshHarborPorters(sim)'));
});

// 직업별 기존 출퇴근 배정과 고용 상한은 보존하고 실제 슬롯만 교체한다.
test('출퇴근 주민은 최신 고용에 따라 해당 직업 슬롯만 갱신한다', () => {
  const from = scene.indexOf('info.refreshScheduledResidents = function(nextSim)');
  const to = scene.indexOf('-- [지역 물류]', from);
  assert.ok(from >= 0 && to > from);
  const roster = scene.slice(from, to);
  for (const token of [
    'local employment = nextSim and nextSim.jobs',
    'remainingJobs[candidate.job] -= 1',
    'local livingCount = math.min(residents, dayJobCount,',
    'math.min(6, 1 + lvl + math.floor(residents / 24))',
    'math.min(12, 2 + lvl * 2 + math.floor(residents / 16))',
    'entry.job ~= wanted[i].job',
    'scheduledPeople[i] = nil',
    'partner.socialPartner, partner.socialLead = nil, nil',
    'info.auditResidents({ this })',
    'PortScheduledResidentCount',
    'info.refreshScheduledResidents(info.sim)'
  ]) assert.ok(roster.includes(token), token);
  assert.ok(game.includes('sceneCtl.refreshScheduledResidents(sim)'));
});

// 기존 전문 직업 및 궁정 인력 슬롯의 개별 갱신 연결을 유지한다.
test('specialist and royal resident refresh uses existing scene and route audit', () => {
  for (const name of ['Specialist', 'Royal']) {
    assert.ok(scene.includes('info.refresh' + name + 'Residents = function(nextSim)'));
    assert.ok(scene.includes('info.refresh' + name + 'Residents(info.sim)'));
    assert.ok(game.includes('sceneCtl.refresh' + name + 'Residents(sim)'));
  }
  assert.ok(scene.includes('specialistSlots[id] = nil'));
  assert.ok(scene.includes('royalSlots[id] = nil'));
  assert.ok(scene.includes('PortBuildings.royalPopulation(nextSim and nextSim.residents, nextSim and nextSim.prosperity, palaceTier)'));
  assert.ok(scene.includes('then 6 else 12'));
  assert.ok(scene.includes('info.auditResidents({ entry })'));
});

// 완공 시설의 기존 단계 계산 및 개별 교체를 유지한다.
test('방문 시설은 해당 건물만 교체하고 출입구와 다른 장면을 유지한다', () => {
  const from = scene.indexOf('info.refreshFacilities = function(nextSim)');
  const to = scene.indexOf('-- 조선소:', from);
  assert.ok(from >= 0 && to > from);
  const region = scene.slice(from, to);
  for (const token of ['old.tier == facilityTier', 'old.body:SetAttribute("FacilityEconomicCount", count or 0)', 'for _, node in old.nodes do node:Destroy() end', 'for _, node in nodes do node.Parent = folder end', 'entryPrompt.CFrame = CFrame.new(f.pos.X, 3, doorZ)', 'keeper:PivotTo(pivot + Vector3.new', 'info.auditResidents(addedWorkers)', 'info.refreshFacilities(info.sim)']) assert.ok(region.includes(token), token);
  // 기존 건물 보존 및 상태·직업 복식 연동은 같은 갱신 경로에서 확인한다.
  for (const token of ['math.min(facilityTier, math.max(4, completedTier))',
    'nextSim.service[f.economy]', 'nextSim.nationLink', 'FacilityServiceCoverage',
    'FacilityNationOwner', 'FacilityCulture', 'label.Text ~= labelText',
    'profession = profession, year = info.year or currentYear', 'sign = facilitySign']) assert.ok(region.includes(token), token);
  assert.ok(region.indexOf('label.Text ~= labelText') < region.indexOf('for _, node in old.nodes do node:Destroy() end'));
  assert.ok(game.includes('sceneCtl.refreshFacilities(sim)'));
  assert.ok(!game.includes('math.floor(math.sqrt(math.max(0, bld.tavern or 0)))'));
});

// 대형 농지의 기존 작물/고랑만 부분 갱신하고 농장 전체 지형은 유지한다.
test('대형 농지는 실제 농장 수량으로 고랑과 작물 슬롯만 갱신한다', () => {
  const from = scene.indexOf('info.refreshFarmland = function(nextSim)');
  const to = scene.indexOf('-- 상업구역', from);
  assert.ok(from >= 0 && to > from);
  const farm = scene.slice(from, to);
  for (const token of ['nextSim.buildings.farm or 0', 'rural.maxCropRowsTouch else rural.maxCropRowsDesktop', 'plot.rows[rz] = nil', 'entry.furrow.CFrame += delta', 'model:PivotTo(model:GetPivot() + delta)', '(cropCounts[asset] or 0) < 6', 'info.refreshFarmland(info.sim)']) assert.ok(farm.includes(token), token);
  assert.ok(game.includes('sceneCtl.refreshFarmland(sim)'));
  assert.ok(game.includes('math.floor(math.sqrt(math.max(0, bld.farm or 0)))'));
});

// 기존 부두 안전벽과 외형 단계는 유지하고 두 하역 구역의 화물만 개별 증감한다.
test('부두 화물은 기존 경제와 모바일 상한으로 개별 슬롯을 갱신한다', () => {
  for (const [name, slots, tier] of [['refreshHarborCargo', 'cargoSlots', 'growth'], ['refreshQuayCargo', 'quayCargo', 'dockGrowth']]) {
    const start = scene.indexOf('info.' + name + ' = function(nextSim)');
    const end = scene.indexOf('info.' + name + '(info.sim)', start);
    assert.ok(start >= 0 && end > start, name);
    const region = scene.slice(start, end);
    for (const token of ['info.appliedPierLength ~= nextGrowth.pierLength', 'nextSim and nextSim.buildings', 'barrelCount < 6', 'model:Destroy()', slots, 'PortWeatherInput']) assert.ok(region.includes(token), token);
    assert.ok(game.includes('sceneCtl.' + name + '(sim)'));
  }
});

// 기존 항만 단계의 1/2/4/8 경계와 안전벽은 같은 생성 키에서 유지한다.
test('조선소는 선대·골조·자재 슬롯을 기존 경제로 갱신하고 축소 안전을 지킨다', () => {
  const start = scene.indexOf('info.refreshShipyard = function(nextSim)');
  const end = scene.indexOf('info.refreshShipyard(info.sim)', start);
  assert.ok(start >= 0 && end > start);
  const region = scene.slice(start, end);
  for (const token of ['nextSim.buildings.dock', 'ramp.Size, ramp.CFrame = rampSize, rampFrame', 'shipFrames < lastFrames', 'ShipyardGrowthDeferred', 'frameSlots[i] = nil', 'storageSlots[i] = nil', 'PortWeatherInput']) assert.ok(region.includes(token), token);
  assert.ok(game.includes('sceneCtl.refreshShipyard(sim)'));
  assert.ok(!game.includes('harborShape.tier,'));
  assert.ok(game.includes('if pierReady then'));
  assert.ok(!game.includes('harborShape.tier, harborShape.boats, harborShape.hoists, harborShape.signals'));
  assert.ok(scene.includes('local endX = 22 + length'));
});

// 공방·창고 등 기존 경제 시설은 현재 안전한 필지 안에서만 증감한다.
test('경제 시설의 고정 슬롯은 실제 건축량과 기존 안전 경계를 유지한다', () => {
  const from = scene.indexOf('info.refreshCivicSites = function(nextSim)');
  const to = scene.indexOf('info.refreshCivicSites(info.sim)', from);
  assert.ok(from >= 0 && to > from);
  const region = scene.slice(from, to);
  for (const token of ['civicSlots[id]', 'slot.ground:SetAttribute("BuildEconomicCount", count)', 'table.remove(placedLots, lotIndex)', 'not reserved(x, z, hx, hz)', 'townFloor.Size.X', 'workspace:GetPartBoundsInBox', 'for _, node in nodes do node.Parent = folder end', 'CityEconomicSiteDeferred']) assert.ok(region.includes(token), token);
  assert.ok(game.includes('sceneCtl.refreshCivicSites(sim)'));
});

// 주택 신규 건설은 기존 골목·필지 후보를 재사용하고 안전한 빈 땅만 채운다.
test('주거 증축은 기존 필지·실물 외곽·현재 지면 경계를 유지한다', () => {
  const start = scene.indexOf('local homeRefresh =');
  const end = scene.indexOf('-- [도시 외곽 자연 완충지]', start);
  assert.ok(start >= 0 && end > start);
  const region = scene.slice(start, end);
  for (const token of ['row.slots[slotIndex]', 'entry.used = true', 'entry.roll >= nextDensity', 'row.placed = rowPlaced', 'workspace:GetPartBoundsInBox', 'actualHalfX > floor.Size.X * 0.5', 'fillRow(table.unpack(row.args))', 'nextDensity == homeRefresh.density', 'CityHousingIncrementalAdded']) assert.ok(region.includes(token), token);
  assert.ok(game.includes('sceneCtl.refreshHousing(sim)'));
});

test('잔교 통행판과 안전벽은 동일한 갱신 구역에서 안전하게 교체한다', () => {
  const start = scene.indexOf('info.refreshPierGeometry = function(nextSim)');
  const end = scene.indexOf('info.refreshPierGeometry(info.sim)', start);
  assert.ok(start >= 0 && end > start);
  const region = scene.slice(start, end);
  for (const token of ['appliedLength == length', 'HarborPierWalkway', 'HarborPierSafetyWall', 'structure-platform-dock-small', 'if live and not mesh then', 'math.max(appliedLength or 0, length)', 'pierNodes, appliedLength = nodes, length', 'info.appliedPierLength = length', 'HarborPierDeferred']) assert.ok(region.includes(token), token);
  assert.equal((region.match(/if occupied\(\) then/g) || []).length, 2);
  assert.ok(region.indexOf('node.Parent = folder') < region.indexOf('node:Destroy()'));
  assert.ok(game.includes('sceneCtl.refreshPierGeometry(sim)'));
  assert.ok(!game.includes('math.floor(math.sqrt(math.max(0, bld.dock or 0)))'));
});

test('정박선과 항만 설비는 기존 화물 슬롯에서만 개별 갱신한다', () => {
  const from = scene.indexOf('info.refreshHarborCargo = function(nextSim)');
  const to = scene.indexOf('info.refreshHarborCargo(info.sim)', from);
  const side = scene.slice(from, to);
  for (const token of ['wanted["boat:" .. i]', 'wanted["hoist:" .. i]', 'wanted["signal:mast"]', 'math.min(nextGrowth.boats, 5)', 'math.min(nextGrowth.hoists, if touch then 2 else 3)', 'rotateAround(model', 'HarborVisualBoats']) assert.ok(side.includes(token), token);
  const q = scene.indexOf('info.refreshQuayCargo = function(nextSim)');
  const quay = scene.slice(q, scene.indexOf('info.refreshQuayCargo(info.sim)', q));
  for (const token of ['wanted[9]', 'wanted[11]', 'wanted[13]', 'wanted[16]', 'for i = 1, 24 do']) assert.ok(quay.includes(token), token);
  assert.ok(!game.includes('harborShape.boats, harborShape.hoists'));
});

test('항만 단계는 안전벽 적용 후 접안시설·경비탑·간판만 개별 갱신한다', () => {
  const from = scene.indexOf('info.refreshQuayCargo = function(nextSim)');
  const q = scene.slice(from, scene.indexOf('info.refreshQuayCargo(info.sim)', from));
  for (const token of ['wanted[16 + i]', 'wanted[21]', 'wanted[22]', 'towerOccupied(i)', 'towerOccupied(id)', 'model.Parent = folder', 'HarborDefenseDeferred', 'HarborInvestedPierMeshCount', 'label.Text =', 'HarborVisualTier']) assert.ok(q.includes(token), token);
  assert.ok(scene.includes('old:SetAttribute("HarborMarkerX", target)'));
  assert.ok(game.includes('if pierReady and sceneCtl.refreshHarborPorters'));
  assert.ok(!game.includes('harborShape.tier'));
});

// 철거는 해당 필지 소유 노드와 예약만 정리한다.
test('주택 철거와 빈 필지 교체는 기존 장면을 유지한다', () => {
  const region = scene.slice(scene.indexOf('local homeRefresh ='), scene.indexOf('-- [도시 외곽 자연 완충지]'));
  for (const token of ['entry.nodes = staged:GetChildren()', 'entry.vacantLot', 'if live and entry.vacantLot then', 'entry.roll >= nextDensity', 'lot.HX + 8', 'table.remove(houseSpots, spotIndex)', 'entry.used, entry.attempted = false, false', 'CityHousingIncrementalRemoved']) assert.ok(region.includes(token), token);
  const key = game.slice(game.indexOf('local buildStamp = table.concat({'), game.indexOf('local developed =', game.indexOf('local buildStamp = table.concat({')));
  assert.ok(!key.includes('bld.house'));
});

// 길가 시장의 건축량 갱신은 실제 가판대 및 상인 슬롯을 함께 관리한다.
test('길가 시장 고정 필지와 상인은 개별 증감한다', () => {
  const stall = scene.slice(scene.indexOf('info.refreshMarketStalls = function'), scene.indexOf('info.refreshMarketStalls(info.sim)'));
  for (const token of ['nextSim.buildings.market', 'i > stallMax', 'if near then deferred += 1', 'stallSlots[i], stallSpots[i] = nil, nil', 'staged:PivotTo(staged:GetPivot() + chosen - spot)', 'stallSlots[i], stallSpots[i] = { nodes = nodes, footprint = Vector2.new(hx, hz) }, chosen', 'RoadsideMarketDeferred']) assert.ok(stall.includes(token), token);
  const vendor = scene.slice(scene.indexOf('info.refreshMarketVendors = function'), scene.indexOf('info.refreshMarketVendors()'));
  for (const token of ['info.marketStallSpots', 'if not spots[i] then', 'table.remove(walkers, index)', 'model:Destroy()', 'stay(back, spot, "stall"']) assert.ok(vendor.includes(token), token);
  assert.ok(game.includes('sceneCtl.refreshMarketStalls(sim)'));
  assert.ok(game.includes('sceneCtl.refreshMarketVendors()'));
});

// 중앙시장의 최초 배치를 보존하고 장날·창고·진열품만 변경한다.
test('중앙시장 가판대와 장날은 기존 필지에서 개별 갱신한다', () => {
  const a = scene.indexOf('info.refreshDistrictMarket = function');
  const b = scene.indexOf('info.refreshDistrictMarket(info.sim, info.day)', a);
  assert.ok(a >= 0 && b > a);
  const region = scene.slice(a,b);
  for (const token of ['initialStalls', 'marketSlots[k]', 'slot.base:Destroy()', 'slot.extra:Destroy()', 'marketDisplays[i]:Destroy()', 'CityMarketDeferred', 'signature == appliedSignature', 'festivalAt("europe", day)']) assert.ok(region.includes(token), token);
  assert.ok(game.includes('sceneCtl.refreshDistrictMarket(sim, p.day)'));
});

// 플레이어 근처의 주민을 보존하고 슬롯에 빈칸이 생겨도 다음 갱신에서 정리한다.
test('근접 주민 삭제는 해당 슬롯에서 연기한다', () => {
  for (const name of ['ScheduledResidents', 'StreetResidents', 'PlazaResidents', 'EconomyResidents', 'HarborPorters']) {
    const a = scene.indexOf('info.refresh' + name + ' = function(');
    const b = scene.indexOf('\n\t\tinfo.refresh' + name + '(', a);
    assert.ok(a >= 0 && b > a, name);
    const block = scene.slice(a,b);
    const guard = block.indexOf('entry.model.Parent and (not root or (root.Position - entry.model:GetPivot().Position).Magnitude < 30) then continue end');
    assert.ok(guard >= 0 && guard < block.indexOf('table.remove(walkers, index)'), name);
  }
});

// 전문직의 작업 도구 및 궁정·상인도 근접 시 함께 보존한다.
test('전문직 궁정 상인은 근접 삭제를 보류한다', () => {
  for (const [name, guard] of [['MarketVendors', 'model:GetPivot().Position).Magnitude < 30'], ['SpecialistResidents', 'slot.prop:GetPivot().Position).Magnitude < 30'], ['RoyalResidents', 'entry.model:GetPivot().Position).Magnitude < 30']]) {
    const a = scene.indexOf('info.refresh' + name + ' = function(');
    const b = scene.indexOf('\n\t\tinfo.refresh' + name + '(', a);
    assert.ok(a >= 0 && b > a, name);
    const block = scene.slice(a,b);
    assert.ok(block.indexOf(guard) >= 0 && block.indexOf(guard) < block.indexOf('table.remove(walkers, index)'), name);
  }
});

// 지역 직업 표본의 수치와 기존 모션을 유지하며 실제 슬롯만 변경한다.
test('지역 직업 인력의 개별 갱신은 고용과 근접 보호를 유지한다', () => {
  const a = scene.indexOf('info.refreshYardResidents = function(nextSim)');
  const b = scene.indexOf('info.refreshYardResidents(info.sim)', a);
  assert.ok(a >= 0 && b > a);
  const block = scene.slice(a,b);
  for (const token of ['nextSim and nextSim.jobs', 'math.min(cap, residents, math.floor(total))', 'old.job ~= desired.job', 'old.entry.model:GetPivot().Position).Magnitude < 30', 'yardSlots[slot] = nil', 'info.auditResidents({ entry })', 'PortYardResidentCount']) assert.ok(block.includes(token), token);
  assert.ok(game.includes('sceneCtl.refreshYardResidents(sim)'));
});

// 어항·원자재 하역 인력은 해당 필지에서만 갱신한다.
test('항만 지역 인력은 고용과 인구에 따라 개별 갱신한다', () => {
  const a = scene.indexOf('info.refreshRegionalHarborWorkers = function(nextSim)');
  const b = scene.indexOf('info.refreshRegionalHarborWorkers(info.sim)', a);
  assert.ok(a >= 0 && b > a);
  const block = scene.slice(a,b);
  for (const token of ['nextSim and nextSim.jobs', 'nextSim and nextSim.residents', 'if touch then 1 else 2', 'residents >= 5 * (count + 1)', 'if visibleWorkers >= workerLimit then break end', 'entry.model:GetPivot().Position).Magnitude < 30', 'regionalWorkers[job] = nil', 'info.auditResidents({ entry })', 'PortRegionalHarborWorkerCount']) assert.ok(block.includes(token), token);
  assert.ok(game.includes('if pierReady and sceneCtl.refreshRegionalHarborWorkers then sceneCtl.refreshRegionalHarborWorkers(sim) end'));
  assert.ok(block.includes('if entry and not entry.model.Parent then'));
  assert.ok(block.indexOf('if entry and not entry.model.Parent then') < block.indexOf('if not wanted[job] then'));
});

// 승인된 단계별 주택은 동일 필지 안에서만 준비 후 교체한다.
test('주택 원본 등급 교체는 기존 건물과 필지 및 근접 보호를 유지한다', () => {
  const a = scene.indexOf('info.refreshHousing = function(nextSim)');
  const b = scene.indexOf('-- [도시 외곽 자연 완충지]', a);
  assert.ok(a >= 0 && b > a);
  const block = scene.slice(a, b);
  for (const token of ['gradeStamp == homeRefresh.gradeStamp', 'entry.gradeAttempt ~= gradeStamp', 'entry.originalPos', 'entry.originalAsset', 'hx <= entry.measuredHalfX and hz <= entry.measuredHalfZ and decorFits', 'CityResidenceVisualTier', 'CityHousingIncrementalReplaced', 'lot.HX + 8']) assert.ok(block.includes(token), token);
  assert.ok(block.indexOf('newNodes[i].Parent = folder') < block.indexOf('entry.nodes[i]:Destroy()'));
  assert.ok(scene.includes('if currentOriginal ~= nil and (not selectedHouse or selectedHouse == currentOriginal) then return nil end'));
  assert.ok(scene.includes('if currentOriginal ~= nil then return nil end'));
});

// 기존 도로 교차점의 승인 포장만 독립 갱신한다.
test('지역 도로 포장은 고정 교차점과 근접 보호 및 모바일 상한을 유지한다', () => {
  const a = scene.indexOf('info.refreshStreetPaving = function(nextSim)');
  const b = scene.indexOf('info.refreshStreetPaving(info.sim)', a);
  assert.ok(a >= 0 && b > a);
  const block = scene.slice(a,b);
  for (const token of ['PortIdentity.streetAt(info.portId, visualLevel)', 'count < patchLimit', 'pavingSlots[i]', 'root.Position - roadAt).Magnitude < 30', 'CityRegionalStreetPavingCount']) assert.ok(block.includes(token), token);
  assert.ok(block.indexOf('if paving then') < block.indexOf('if old then old:Destroy() end'));
  assert.ok(scene.includes('local patchLimit = if streetTouch then 4 else 8'));
  assert.ok(game.includes('sceneCtl.refreshStreetPaving(sim)'));
});

// 도로 재질 변경은 날씨 복원 뒤, 가로등은 기존 조명 등록 경로에서 처리한다.
test('도로 재질과 가로등은 기존 길과 주야 효과를 보존한다', () => {
  const a = scene.indexOf('info.refreshStreetLanterns = function(nextSim)');
  const b = scene.indexOf('info.refreshStreetLanterns(info.sim)', a);
  assert.ok(a >= 0 && b > a);
  const block = scene.slice(a,b);
  for (const token of ['lampSlots[i]', 'if streetTouch then 2 else 4', 'PortIdentity.tier(visualLevel).lampEvery', 'root.Position - lampAt).Magnitude < 30', 'CityRegionalStreetLanternCount', 'OilLampGlow']) assert.ok(block.includes(token), token);
  assert.ok(game.includes('sceneCtl.refreshStreetLanterns(sim)'));
  assert.ok(scene.indexOf('table.clear(weatherBase)') < scene.indexOf('roadMat(roadLevel), roadColor(style, roadLevel)'));
  assert.ok(scene.includes('folder.DescendantAdded:Connect(registerLight)'));
  assert.ok(scene.includes('surface.Material, surface.Color, surface.Reflectance = material, color, 0'));
});

// 기존 외곽 도로를 보존하고 실제 건축 후보에 필요한 지면만 확장한다.
test('주거 외곽 지면은 기존 범위와 도로를 유지하며 개별 확장한다', () => {
  const a = scene.indexOf('info.expandHousingGround = function(at, hx, hz)');
  const b = scene.indexOf('if outerEdgeZ', a);
  assert.ok(a >= 0 && b > a);
  const block = scene.slice(a,b);
  for (const token of ['at.X - hx < fullLeft', 'math.abs(at.Z) + hz > fullHalfZ', 'math.min(townLeft', 'math.max(townHalfZ', 'for _, entry in clippedRoads do', 'road.Transparency = entry.transparency', 'TownLandIncrementalExpansions', 'PortWeatherInput']) assert.ok(block.includes(token), token);
  assert.ok(scene.includes('if clear then info.expandHousingGround(at, actualHalfX, actualHalfZ) end'));
  assert.ok(scene.includes('road:SetAttribute("CityRoadOutsideTown", true)'));
});

// 실제 시설 외곽과 충돌 확인 뒤에만 기존 지면 확장을 허용한다.
test('경제 시설 발전 단계와 외곽 지면은 기존 슬롯에서 부분 갱신한다', () => {
  const a = scene.indexOf('info.refreshCivicSites = function(nextSim)');
  const b = scene.indexOf('info.refreshCivicSites(info.sim)', a);
  const block = scene.slice(a,b);
  for (const token of ['tonumber(nextSim and nextSim.stage)', 'PortBuildings.decorativeVisual(visualLevel', 'if visualLevel < c[3]', 'if live and not root then return end', 'info.expandHousingGround(at, hx, hz) == true', 'math.abs(root.Position.X - x) >= hx + 8']) assert.ok(block.includes(token), token);
  assert.ok(block.indexOf('workspace:GetPartBoundsInBox') < block.indexOf('info.expandHousingGround(at, hx, hz)'));
  assert.ok(block.indexOf('info.expandHousingGround(at, hx, hz)') < block.indexOf('for _, node in nodes do node.Parent = folder end'));
});

// 등급별 시설 원본은 새 후보가 검증된 이후에만 교체한다.
test('경제 시설 외형 교체는 기존 슬롯 및 충돌 검사와 승인 모델을 보존한다', () => {
  const a = scene.indexOf('info.refreshCivicSites = function(nextSim)');
  const b = scene.indexOf('info.refreshCivicSites(info.sim)', a);
  const block = scene.slice(a,b);
  for (const token of ['old.appearanceStamp == appearanceStamp', 'old.attemptedStamp == appearanceStamp', 'x, z = old.lot.X, old.lot.Z', 'not reserved(x, z, hx, hz, old.lot)', 'hit:IsDescendantOf(node)', 'not (old and (requestedWorkshop or requestedBuilding))', 'CityEconomicSiteReplaced']) assert.ok(block.includes(token), token);
  const attach = block.indexOf('for _, node in nodes do node.Parent = folder end');
  assert.ok(attach >= 0 && attach < block.indexOf('for _, node in old.nodes do node:Destroy() end', attach));
});

// 발전 단계는 기존 골목의 후보·상한·새 주택 외형에만 반영한다.
test('주거 성장 단계는 고정 행과 기존 주택을 보존한다', () => {
  const a = scene.indexOf('info.refreshHousing = function(nextSim)');
  const b = scene.indexOf('-- [도시 외곽 자연 완충지]',a);
  const block = scene.slice(a,b);
  for (const token of ['stock >= homeRefresh.lastStock', 'math.max(homeRefresh.density, nextDensity)', 'PortIdentity.tier(visualLevel).plots', 'rowPlotLimit = if identity then math.max(2, math.ceil(portPlotLimit / 4))', 'fillRow(table.unpack(row.args))']) assert.ok(block.includes(token), token);
  assert.ok(scene.includes('houseSizeBands[visualLevel][sizeClass]'));
  assert.ok(scene.includes('house(staged, pos, ww, dd, fl, style, rng, nil, visualLevel)'));
});
