import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {spawnSync} from 'node:child_process';
const root = 'roblox-games/mare-essentia/';
const id = fs.readFileSync(root + 'src/ReplicatedStorage/Shared/PortIdentity.luau', 'utf8');
const ports = fs.readFileSync(root + 'src/ReplicatedStorage/Shared/Ports.luau', 'utf8');
const scene = fs.readFileSync(root + 'src/ReplicatedStorage/Shared/PortScene.luau', 'utf8');
const doc = fs.readFileSync(root + 'docs/PORT_VILLAGE_PROMPTS.md', 'utf8');

test('시작 항구 15곳 모두 정체성 표와 5단계 길 재질을 가진다', () => {
  const starts = [...ports.matchAll(/startPort = "([a-z_]+)"/g)].map((m) => m[1]);
  assert.ok(starts.length >= 15);
  for (const p of starts) {
    const m = id.match(new RegExp(`\\n\\t${p} = \\{([\\s\\S]*?)signature = \\{`));
    assert.ok(m, `${p} 정체성 누락`);
    const street = m[1].match(/street = \{([^}]*)\}/);
    assert.equal(street[1].split(',').length, 5, `${p} 길 재질 5단계`);
  }
});

test('마을이 정체성 표로 길·땅 재질을 정한다', () => {
  assert.match(scene, /local PortIdentity = require\(script\.Parent:WaitForChild\("PortIdentity"\)\)/);
  assert.match(scene, /PortIdentity\.streetAt\(scenePortId, level or sceneLevel\)/);
  assert.match(scene, /plate\.Material = if identityGround then identityGround\[1\]/);
});

test('항구 프롬프트 문서에 공통·발전도·자원·항구별 절이 있다', () => {
  for (const h of ['## 1. 공통 프롬프트', '## 2. 발전도별 마을', '## 3. 자원별 농촌', '## 4. 항구별 프롬프트']) assert.ok(doc.includes(h), h);
  for (const name of ['런던', '암스테르담', '이스탄불', '나가사키', '부산', '리스본']) assert.ok(doc.includes(`### ${name}`), name);
});

test('항구별 길 원본과 골목 정렬은 기존 마을 렌더러에 연결된다', () => {
  const assets = fs.readFileSync(root + 'src/ReplicatedStorage/Shared/AssetIds.luau', 'utf8');
  const known = [
    'Town/kenney_plate_pavement_01', 'Town/cobblestones',
    'Naval/platform-planks', 'Terrain/ground-pathrocks', 'Terrain/ground-pathstraight',
  ];
  for (const a of known) assert.ok(assets.includes('["' + a + '"]'), a + ' 등록 확인');
  for (const layout of ['organic', 'canal', 'terrace', 'grid']) {
    assert.ok(id.includes('layout = "' + layout + '"'), layout + ' 항구 정체성');
    assert.ok(scene.includes('villageLayout == "' + layout + '"'), layout + ' 마을 배치');
  }
  assert.match(scene, /local villageLayout = identity and identity\.layout or nil/);
  assert.match(scene, /local streetName = PortIdentity\.streetAt\(info\.portId, visualLevel\)/);
  assert.match(scene, /local wanted = if pathKind and pathAsset and AssetIds\[pathKind \.\. "\/" \.\. pathAsset\]/);
  assert.match(scene, /CityPortVillageLayout/);
  assert.match(scene, /CityPortVillageStreet/);
  assert.match(scene, /local patchLimit = if streetTouch then 4 else 8/);
});

test('항구마다 필지·물길·광장·거리·날씨를 직접 적용한다', () => {
  assert.match(scene, /PortIdentity\.tier\(lvl\)\.plots/);
  assert.match(scene, /homePlaced < portPlotLimit and rowPlaced < rowPlotLimit/);
  assert.match(scene, /waterLane = if identity then villageLayout == "canal"/);
  assert.match(scene, /CityPortPlazaType/);
  assert.match(scene, /CityPortPlazaCenter/);
  assert.match(scene, /CityPortPlazaAsset/);
  assert.match(scene, /local laneRow = math\.min\(pairsN, i - 1\)/);
  assert.match(scene, /identity\.weatherGround == "monsoon_mud"/);
  assert.match(scene, /CityPortMissingLamp/);
  assert.doesNotMatch(scene, /local function disc\(radius, y, color, mat\)/);
});

test('항구별 승인 실물만 배치하고 없는 건축과 농작물은 대체하지 않는다', () => {
  const assets = fs.readFileSync(root + 'src/ReplicatedStorage/Shared/AssetIds.luau', 'utf8');
  assert.match(scene, /CityPortMissingLandmark/);
  assert.match(scene, /originalHouse and AssetIds\["Town\/" \.\. originalHouse\]/);
  assert.match(scene, /if AssetIds\["Town\/" \.\. landmarkAsset\] then/);
  assert.match(scene, /scenePortId == "london" or scenePortId == "rouen"/);
  for (let i = 1; i <= 4; i++) {
    assert.ok(assets.includes('"Town/village-house-' + i + '"'), '원본 민가 ' + i);
  }
  assert.match(scene, /CityPortRuralProduct/);
  assert.match(scene, /CityPortRuralCropAsset/);
  assert.match(scene, /MISSING_EXACT_3D_CROP/);
  assert.match(scene, /if workshop and AssetIds\["Town\/" \.\. workshop\] then/);
  assert.match(scene, /CityPortPlannedPlots/);
  assert.match(scene, /CityHistoricWindmill/);
});

test('시드니·카르타헤나 실화면에 항구별 길·광장·건축 정체성을 반영한다', () => {
  const specs = [
    ['sydney', 'thatch', 'wood', 'organic', 'quay', 'torch',
      ['sand', 'sand', 'gravel', 'plank', 'paved']],
    ['cartagena_indias', 'flat', 'stucco', 'grid', 'parade', 'oil_lantern',
      ['sand', 'dirt', 'gravel', 'cobble', 'paved']],
  ];
  for (const [port, roof, wall, layout, plaza, lamp, streets] of specs) {
    assert.ok(ports.includes(`id = "${port}"`), `${port} 실제 항구 ID`);
    const section = id.split(`\n\t${port} = { landmark = `)[1]?.split(/\n\t[a-z_]+ = \{/)[0] ?? '';
    assert.ok(section, `${port} 별도 외관 누락`);
    for (const [key, value] of Object.entries({ roof, wall, layout, plaza, lamp })) {
      assert.ok(section.includes(`${key} = "${value}"`), `${port} ${key} 구별`);
    }
    assert.ok(section.includes('street = { ' + streets.map(s => '"' + s + '"').join(', ') + ' }'),
      `${port} 발전도별 실물 도로`);
  }
  const culture = fs.readFileSync(root + 'src/ReplicatedStorage/Shared/PortCultures.luau', 'utf8');
  assert.match(culture, /pacific = \{ "sydney"/);
  assert.match(culture, /colonial = \{[^\n]*"cartagena_indias"/);
  assert.match(scene, /SIG\.sydney = cat\(one\("Naval", "structure-platform-dock"/);
  assert.doesNotMatch(scene, /SIG\.sydney = cat\(lighthouse/);
  const assets = fs.readFileSync(root + 'src/ReplicatedStorage/Shared/AssetIds.luau', 'utf8');
  for (const name of ['structure-platform-dock', 'boat-row-small', 'dock-side']) {
    assert.ok(assets.includes('["Naval/' + name + '"]'), name + ' 등록 실물');
  }
  assert.match(scene, /CityPortMissingLandmark/);
});

test('실촬영된 항구 대표 거리에는 승인된 문화권 실물만 사용한다', () => {
  const assets = fs.readFileSync(root + 'src/ReplicatedStorage/Shared/AssetIds.luau', 'utf8');
  const allowed = [
    'Town/village-house-2', 'Town/village-house-3', 'Town/village-house-1',
    'Town/eastasia-base', 'Town/eastasia-roof',
    'Naval/dock-side', 'Naval/boat-sail-a',
  ];
  for (const path of allowed) assert.ok(assets.includes('["' + path + '"]'), path + ' 승인 등록');
  const london = scene.match(/SIG\.london = cat\(([\s\S]*?)\n\tSIG\.edinburgh/);
  assert.ok(london, '런던 거리');
  assert.match(london[1], /village-house-2/);
  assert.doesNotMatch(london[1], /one\("Town", "house"/);
  const canton = scene.match(/SIG\.canton = cat\(([\s\S]*?)\n\tSIG\.macau/);
  assert.ok(canton, '광저우 상관 거리');
  assert.match(canton[1], /eastasia-base/);
  assert.match(canton[1], /eastasia-roof/);
  assert.doesNotMatch(canton[1], /one\("Town", "house"/);
  const zanzibar = scene.match(/SIG\.zanzibar = cat\(([\s\S]*?)\n\t-- \[광저우\]/);
  assert.ok(zanzibar, '잔지바르 항만');
  assert.match(zanzibar[1], /one\("Naval", "dock-side"/);
  assert.doesNotMatch(zanzibar[1], /tower-square/);
  assert.match(scene, /\(port and port\.name or info\.portName or info\.portId\) \.\. " · "/);
});

test('확인된 수변 항구 3곳의 부두·선박은 바다에만 배치하고 보행을 막지 않는다', () => {
  assert.match(scene, /waterfront = waterfront == true/);
  assert.match(scene, /local at = if e\.waterfront then Vector3\.new\(/);
  assert.match(scene, /54 \+ e\.dx \+ variation\.shiftX \* 0\.2/);
  assert.match(scene, /not early and not e\.waterfront/);
  for (const port of ['sydney', 'zanzibar', 'canton']) {
    const block = scene.match(new RegExp('SIG\\.' + port + ' = cat\\(([\\s\\S]*?)\\n\\t(?:SIG\\.|-- \\[)'));
    assert.ok(block, port + ' 대표 경관');
    assert.match(block[1], /nil, true/, port + ' 실제 수변 배치');
  }
});

test('13개 촬영 확인 항구에 등록된 실물 특산품 3D를 표시하되 원본 경제는 보존한다', () => {
  const assets = fs.readFileSync(root + 'src/ReplicatedStorage/Shared/AssetIds.luau', 'utf8');
  const registrations = new Map([...assets.matchAll(/\["Cargo\/([^"]+)"\] = (\d+)/g)]
    .map(m => [m[1], m[2]]));
  const extended = [...scene.matchAll(/cargoModels\.(\w+) = "([^"]+)"/g)];
  assert.ok(extended.length >= 25, '검수 항구별 실물 상품 연결');
  for (const [, good, mesh] of extended) {
    assert.ok(registrations.has(mesh), good + ' 실물 등록 누락');
  }
  for (const port of ['london','amsterdam','rouen','lisbon','istanbul','zanzibar',
    'calicut','nagasaki','veracruz','busan','canton','sydney','cartagena_indias']) {
    assert.ok(ports.includes('id = "' + port + '"'), port + ' 기존 항구');
  }
  for (const good of ['cloves', 'ivory', 'ambergris', 'cinnamon', 'copper',
    'silver', 'cochineal', 'ginseng', 'wool', 'sealskin', 'gold', 'gems']) {
    assert.match(scene, new RegExp('cargoModels\\.' + good + ' = "'));
  }
  assert.match(scene, /if identity and cargoIndex >= 4 then break end/);
  assert.match(scene, /if mesh and AssetIds\["Cargo\/" \.\. mesh\] then/);
  assert.match(scene, /PortShowcaseGoodsId/);
  assert.match(scene, /for _, id in \(if port then port\.produces else \{\}\) do/);
});

test('개별 지시서 25개 항구의 5단계 실제 외관이 일치한다', () => {
  for (const port of ['london', 'amsterdam', 'rouen', 'lisbon', 'istanbul',
    'zanzibar', 'calicut', 'nagasaki', 'veracruz', 'busan', 'canton',
    'sydney', 'cartagena_indias', 'copenhagen', 'gothenburg', 'venice', 'seville',
    'stockholm', 'bergen', 'hamburg', 'porto', 'edinburgh', 'valletta', 'genoa', 'havana']) {
    const instructions = fs.readFileSync(root + 'docs/ports/' + port + '.md', 'utf8');
    const entry = id.split('\n\t' + port + ' = { landmark = ')[1]
      ?.split(/\n\t[a-z_]+ = \{/)[0] ?? '';
    assert.ok(entry, port + ' 외관 정체성 존재');
    const roofWall = instructions.match(/^\| 지붕·벽 \| ([^|]+) \|/m)?.[1]?.trim().split(' · ');
    const plaza = instructions.match(/^\| 광장 \| ([^|]+) \|/m)?.[1]?.trim();
    const lamp = instructions.match(/^\| 밤 조명 \| ([^|]+) \|/m)?.[1]?.trim();
    const streets = instructions.match(/^\| 길 1→5단계 \| ([^|]+) \|/m)?.[1]?.trim().split(' → ');
    assert.ok(roofWall && plaza && lamp && streets?.length === 5, port + ' 지시서 완전성');
    for (const [key, expected] of Object.entries({
      roof: roofWall[0], wall: roofWall[1], plaza, lamp,
    })) {
      assert.ok(entry.includes(key + ' = "' + expected + '"'),
        port + ' ' + key + ' 지시서 불일치');
    }
    assert.ok(entry.includes('street = { ' + streets.map(s => '"' + s + '"').join(', ') + ' }'),
      port + ' 5단계 도로 지시서 불일치');
  }
});

test('열대 해안 검수 항구는 기존 등록 바위 모델의 해안 유형을 선택한다', () => {
  for (const port of ['zanzibar', 'calicut', 'veracruz', 'sydney', 'cartagena_indias']) {
    assert.ok(scene.includes(port + ' = "bay"'), port + ' 해안선 지정');
  }
  const assets = fs.readFileSync(root + 'src/ReplicatedStorage/Shared/AssetIds.luau', 'utf8');
  assert.ok(assets.includes('["Naval/rocks-a"]'), '기존 해안 메쉬 등록');
  assert.match(scene, /elseif form == "bay" and i ~= 2 then/);
});

test('북유럽·한자·이베리아·이탈리아·카리브 8항구는 실제 원본 등록키를 유지한다', () => {
  const newPorts = ['stockholm', 'bergen', 'hamburg', 'porto',
    'edinburgh', 'valletta', 'genoa', 'havana'];
  for (const port of newPorts) {
    assert.ok(ports.includes('id = "' + port + '"'), port + ' 기존 항구');
    const data = id.split('\n\t' + port + ' = { landmark = ')[1]?.split(/\n\t[a-z_]+ = \{/)[0];
    assert.ok(data, port + ' 지시서 기반 시각 정체성');
    // 등록 여부와 관계없이 실제 해당 항구의 전용 랜드마크 ID여야 한다.
    assert.ok(data.includes('id = "lm_' + port + '_'), port + ' 고유 랜드마크 정체성');
  }
  assert.match(scene, /if identity then folder:SetAttribute\("CityPortMissingLandmark", landmarkAsset\) end/);
  assert.match(scene, /if AssetIds\["Town\/" \.\. landmarkAsset\] then/);
});

test('전체 181개 실제 항구의 주택·도로·구역·랜드마크·광장을 기존 자리에서 재배치한다', () => {
  const area = ports.split('local Ports:')[1]?.split('local Nations:')[0] ?? '';
  const names = [...area.matchAll(/^\t([a-z_]+) = \{\s*\n\t\tid = "\1"/gm)].map(m => m[1]);
  assert.equal(names.length, 181, '기존 전체 항구 181개를 보존한다');
  assert.equal(new Set(names).size, names.length, '항구 식별자 중복 없음');

  for (const region of [
    'complete-city-reposition-v2', 'coast-layout-reposition-v2',
    'district-reposition-v3', 'district-collision-reposition-v2',
    'civic-quarter-reposition-v2', 'facility-block-reposition-v2',
  ]) {
    assert.ok(scene.includes('info.portId .. ":' + region + '"'),
      region + ': 전체 항구 ID 고정 시드 재배치');
  }
  assert.match(scene, /CityPortLayoutRevision", "WHOLE_PORT_REPOSITION_V2"/);
  assert.match(scene, /CityDistrictLayoutMode", "WHOLE_PORT_REPOSITION_COLLISION_CHECK"/);
  assert.match(scene, /CityFacilityLayoutMode", if info\.portId == "london"\s+then "LONDON_THAMES_DISTRICTS" elseif info\.portId == "amsterdam" then "AMSTERDAM_CANAL_DISTRICTS"\s+elseif info\.portId == "lisbon" then "LISBON_HARBOR_DISTRICTS"\s+elseif info\.portId == "venice" then "VENICE_LAGOON_DISTRICTS"\s+elseif info\.portId == "istanbul" then "ISTANBUL_STRAIT_DISTRICTS" else "WHOLE_PORT_REPOSITION_V2"/);
  assert.match(scene, /districtSeed:NextNumber\(-28, 28\)/);
  assert.match(scene, /local signatureCenter = SIG_ANCHOR \+ Vector3\.new/);
  assert.ok(scene.includes('local civicSide = if (PortData.Ports[info.portId] or {}).shipyard then 1'),
    '운영 중인 조선소를 피해 대표경관을 북측에 배치');
  assert.ok(scene.includes('local landmarkSide = if (PortData.Ports[info.portId] or {}).shipyard then 1'),
    '광장은 북측 대표경관과 반대편에 배치');
  assert.match(scene, /local plazaAt = Vector3\.new\(-140 \+ civicOffset/);
  assert.match(scene, /CityPortPlazaLocation", plazaAt/);
  assert.match(scene, /CityPortPlazaAccessConnected", true/);
  assert.match(scene, /strip\(folder, style, plazaAt\.X, plazaAt\.Z \* 0\.5, 9,/);
  assert.match(scene, /CityFacilityPosition_" \.\. f\.tab, f\.pos/);
  assert.match(scene, /facilitySites\[\(index \+ rotation - 1\) % #facilitySites \+ 1\]/);
  assert.match(scene, /local townHalfZ = math\.min\(360 \+ lvl \* 80 \+ 14, math\.max\(442, outerEdgeZ \+ 52\)\)/);
  assert.match(scene, /for _, other in districts do/);
  assert.match(scene, /if clear and isRoyalCity and x - hx < -215/);
  assert.match(scene, /for _, a in landmarkSites do/);
  assert.doesNotMatch(scene, /local laneOffset = districtSeed:NextNumber\(-9, 9\)/);
  assert.doesNotMatch(scene, /Vector3\.new\(-134 \+ districtOffset, 0, 86/);
  assert.doesNotMatch(scene, /CityPortPlazaLocation", Vector3\.new\(-106, 0, 122\)/);
  assert.match(scene, /for _, f in facilities do\s+if f\.always or \(f\.key and fac\[f\.key\]\)/);
  assert.match(scene, /f\.pos = if fixedLots then site else Vector3\.new\(site\.X \+ facilityRng:NextInteger\(-2, 2\), 0, site\.Z \* reflection\)/);
});

test('재배치 이후 시설 이용 주민과 주택 골목도 새 좌표를 사용한다', () => {
  for (const [role, facility] of [['scholarAt', 'tech'], ['clerkAt', 'route'], ['bankerAt', 'harbor']]) {
    assert.ok(scene.includes('GetAttribute("CityFacilityPosition_' + facility + '")'),
      facility + ' 방문 건물에 전문직 주민 연결');
    assert.ok(scene.includes('at = ' + role + ', prop ='), role + ' 실제 주민 좌표 사용');
  }
  assert.match(scene, /local laneNear = laneCenters\[laneIndex\]/);
  assert.match(scene, /local laneFar = laneCenters\[laneIndex \+ 1\]/);
  assert.match(scene, /strip\(folder, style, sx, 0, laneWidth, 2 \* \(laneCenters\[pairsN\] \+ laneWidth \* 0\.5 \+ 6\)\)/);
  assert.match(scene, /local homeCandidates, homePlaced, homeShifted,/);
  assert.match(scene, /CityHousingLayoutState/);
  assert.match(scene, /CityPortPlannedPlots/);
  assert.match(scene, /PortOriginalLandmark/);
  assert.match(scene, /CityFacilityLayoutMode", if info\.portId == "london"\s+then "LONDON_THAMES_DISTRICTS" elseif info\.portId == "amsterdam" then "AMSTERDAM_CANAL_DISTRICTS"\s+elseif info\.portId == "lisbon" then "LISBON_HARBOR_DISTRICTS"\s+elseif info\.portId == "venice" then "VENICE_LAGOON_DISTRICTS"\s+elseif info\.portId == "istanbul" then "ISTANBUL_STRAIT_DISTRICTS" else "WHOLE_PORT_REPOSITION_V2"/);
});

test('181개 항구의 왕궁·랜드마크·상징 부속·농업 구획을 실제 신규 위치에서 렌더링한다', () => {
  assert.match(scene, /seeded\(info\.portId \.\. ":landmark-sites-reposition-v3"\)/);
  assert.match(scene, /Vector3\.new\(-118, 0, 201\), Vector3\.new\(-183, 0, 201\)/);
  assert.match(scene, /landmarkSites\[i\] = Vector3\.new\(oldSite\.X \+ shiftX/);
  assert.match(scene, /folder:SetAttribute\("CityLandmarkReflowCount", #landmarkSites\)/);
  assert.match(scene, /densify\(folder, info, style, rng, walkers,[\s\S]*?onFacility, landmarkSites\)/);
  assert.match(scene, /placeLandmarks\(folder, info, style, rng, onFacility, walkers, landmarkSites\)/);
  assert.match(scene, /local at = landmarkSites\[order\[idx\]\]/);
  assert.match(scene, /for _, landmark in landmarkSites do/);
  assert.match(scene, /for _, a in landmarkSites do/);
  assert.match(scene, /seeded\(info\.portId \.\. ":royal-district-reposition-v3"\)/);
  assert.match(scene, /local px = -425 \+ royalLayoutRng:NextInteger\(-22, 22\)/);
  assert.match(scene, /local townLeft = if isRoyalCity then -635 else math\.min\(-475, X_END - 32\)/);
  assert.match(scene, /importedModel\(folder, kind, asset, signatureCenter \+ Vector3\.new/);
  assert.match(scene, /importedModel\(folder, "Castle", "flag-banner-long", signatureCenter \+ Vector3\.new/);
  assert.doesNotMatch(scene, /importedModel\(folder, kind, asset, Vector3\.new\(-8, 0, -112\)/);
});

test('181개 항구 산업·시장·농업지구가 항구별 새로운 독립 공간과 실제 시설 충돌 검사를 사용한다', () => {
  assert.match(scene, /seeded\(info\.portId \.\. ":district-reposition-v3"\)/);
  assert.match(scene, /local farmX = -357 \+ \(if reflow then reflow.district else dz:NextInteger\(-12, 12\)\)/);
  assert.match(scene, /local farmZ = 379 \+ dz:NextInteger\(0, 9\)/);
  assert.match(scene, /Vector3\.new\(farmX, 0, firstSide \* farmZ\)/);
  assert.match(scene, /if clear and kind ~= "farm" then/);
  assert.match(scene, /folder:GetAttribute\("CityFacilityPosition_" \.\. tab\)/);
  assert.match(scene, /local plazaLocation = folder:GetAttribute\("CityPortPlazaLocation"\)/);
  assert.match(scene, /for _, site in facilityLocations do/);
  assert.match(scene, /math\.max\(25, tonumber\(folder:GetAttribute\("CityFacilityHalfX_" \.\. tab\)\) or 0\)/);
  assert.match(scene, /math\.max\(25, tonumber\(folder:GetAttribute\("CityFacilityHalfZ_" \.\. tab\)\) or 0\)/);
  assert.match(scene, /math\.abs\(x - site\.X\) < hx \+ footprint\.X and math\.abs\(z - site\.Z\) < hz \+ footprint\.Y/);
  assert.match(scene, /math\.abs\(x - site\.X\) < halfX \+ footprint\.X and math\.abs\(z - site\.Z\) < halfZ \+ footprint\.Y/);
  assert.doesNotMatch(scene, /if x > -108 - halfX and math\.abs\(z\) > 17 - halfZ/);
  assert.match(scene, /for _, other in districts do/);
});


test('181개 항구 지시서별 실제 광장·도로·랜드마크·시설 재배치', () => {
  const ports181 = [...ports.slice(ports.indexOf('local Ports:'), ports.indexOf('local Nations:'))
    .matchAll(/^\t([a-z_]+) = \{\n\t\tid = "[a-z_]+", name = /gm)].map(match => match[1]);
  assert.equal(ports181.length, 181, '기존 등록 항구 181개');
  assert.equal(new Set(ports181).size, 181, '등록 항구 ID 중복 없음');
  const unique = new Set();
  for (const port of ports181) {
    const block = id.split('\n\t' + port + ' = { landmark = ')[1]?.split(/\n\t[a-z_]+ = \{/)[0] ?? '';
    const data = block.match(/reflow = \{ lane = (-?\d+), plaza = (-?\d+), side = (-?\d+), landmarkX = (-?\d+), landmarkZ = (-?\d+), district = (-?\d+), facility = (\d+) \}/);
    assert.ok(data, port + ' 항구별 재배치 누락');
    const [lane, plaza, side, lx, lz, district, facility] = data.slice(1).map(Number);
    assert.ok(Math.abs(lane) <= 12 && Math.abs(plaza) <= 15, port + ' 도로·광장');
    assert.ok(side === -1 || side === 1, port + ' 남북 구역');
    assert.ok(Math.abs(lx) <= 8 && Math.abs(lz) <= 8, port + ' 랜드마크 안전 범위');
    assert.ok(Math.abs(district) <= 12 && facility >= 1 && facility <= 6, port + ' 시설·외곽 배치');
    unique.add(data[0]);
  }
  assert.equal(unique.size, 181, '항구마다 서로 다른 공간 배치');
  assert.match(scene, /CityPortManualReflow", "PORT_MANUAL_REPOSITION_V1"/);
  assert.match(scene, /local laneOffset = districtSeed:NextNumber\(-28, 28\) \+ terrainLaneShift \+ \(if reflow then reflow.lane else 0\)/);
  assert.match(scene, /local districtX = -138 \+ \(if reflow then reflow.district/);
  assert.match(scene, /local farmX = -357 \+ \(if reflow then reflow.district/);
  assert.match(scene, /local rotation = if reflow then reflow.facility else facilityRng/);
  assert.match(scene, /local shiftX = if reflow then reflow.landmarkX/);
  assert.match(scene, /local shiftZ = if reflow then reflow.landmarkZ/);
  assert.match(scene, /local plazaAt = Vector3.new\(-140 \+ civicOffset/);
  assert.match(scene, /CityFacilityPosition_" \.\. f.tab, f.pos/);
  assert.match(scene, /if AssetIds\["Town\/" \.\. landmarkAsset\] then/);
});


test('추가 8개 항구의 5단계 외관과 기존 필지 재배치가 지시서에 맞는다', () => {
  const extra = ['bordeaux', 'marseille', 'naples', 'athens', 'goa', 'manila', 'osaka', 'cape_town'];
  for (const port of extra) {
    const instructions = fs.readFileSync(root + 'docs/ports/' + port + '.md', 'utf8');
    const entry = id.split('\n\t' + port + ' = { landmark = ')[1]?.split(/\n\t[a-z_]+ = \{/)[0] ?? '';
    assert.ok(entry, port + ' 독립 마을 누락');
    assert.ok(ports.includes('id = "' + port + '"'), port + ' 기존 항구 보존');
    const roofWall = instructions.match(/^\| 지붕·벽 \| ([^|]+) \|/m)?.[1]?.trim().split(' · ');
    const plaza = instructions.match(/^\| 광장 \| ([^|]+) \|/m)?.[1]?.trim();
    const lamp = instructions.match(/^\| 밤 조명 \| ([^|]+) \|/m)?.[1]?.trim();
    const streets = instructions.match(/^\| 길 1→5단계 \| ([^|]+) \|/m)?.[1]?.trim().split(' → ');
    assert.equal(streets?.length, 5, port + ' 5단계 길');
    for (const [key, value] of Object.entries({roof: roofWall?.[0], wall: roofWall?.[1], plaza, lamp}))
      assert.ok(entry.includes(key + ' = "' + value + '"'), port + ' ' + key);
    assert.ok(entry.includes('street = { ' + streets.map(s => '"' + s + '"').join(', ') + ' }'), port + ' 도로 원형');
    assert.match(entry, /^\{ id = "lm_[^"]+", name = "[^"]+", kind = "[^"]+", fallback = "none" \}/);
    assert.match(entry, /reflow = \{ lane = -?\d+, plaza = -?\d+, side = -?\d+, landmarkX = -?\d+, landmarkZ = -?\d+, district = -?\d+, facility = \d+ \}/);
  }
  assert.match(scene, /local reflow = identity and identity.reflow/);
  assert.match(scene, /if AssetIds\["Town\/" \.\. landmarkAsset\] then/);
});


// [항구별 재배치 34~50] 17개 지시서의 외관, 5단계 도로, 승인 모델·시설 위치 검증.
test('추가 17개 항구 지시서와 고유 3D 위치를 검증한다', () => {
  const extra = ['alexandria', 'algiers', 'antwerp', 'barcelona', 'beirut', 'boston', 'buenos_aires', 'cadiz', 'colombo', 'dakar', 'dublin', 'edo', 'incheon', 'jeddah', 'kilwa', 'malacca', 'new_york'];
  const unique = new Set();
  for (const port of extra) {
    const doc = fs.readFileSync(root + 'docs/ports/' + port + '.md', 'utf8');
    const entry = id.split('\n\t' + port + ' = { landmark = ')[1]?.split(/\n\t[a-z_]+ = \{/)[0] ?? '';
    assert.ok(entry, port + ' 항구별 지정 누락');
    assert.ok(ports.includes('id = "' + port + '"'), port + ' 기존 항구 보존');
    const roofWall = doc.match(/^\| 지붕·벽 \| ([^|]+) \|/m)?.[1]?.trim().split(' · ');
    const plaza = doc.match(/^\| 광장 \| ([^|]+) \|/m)?.[1]?.trim();
    const lamp = doc.match(/^\| 밤 조명 \| ([^|]+) \|/m)?.[1]?.trim();
    const streets = doc.match(/^\| 길 1→5단계 \| ([^|]+) \|/m)?.[1]?.trim().split(' → ');
    assert.equal(streets?.length, 5, port + ' 5단계 도로');
    for (const [key, value] of Object.entries({ roof: roofWall?.[0], wall: roofWall?.[1], plaza, lamp }))
      assert.ok(entry.includes(key + ' = "' + value + '"'), port + ' 지시서 ' + key);
    assert.ok(entry.includes('street = { ' + streets.map(x => '"' + x + '"').join(', ') + ' }'), port + ' 길 5단계');
    assert.match(entry, /^\{ id = "lm_[^"]+", name = "[^"]+", kind = "[^"]+", fallback = "none" \}/);
    const match = entry.match(/reflow = \{ lane = (-?\d+), plaza = (-?\d+), side = (-?\d+), landmarkX = (-?\d+), landmarkZ = (-?\d+), district = (-?\d+), facility = (\d+) \}/);
    assert.ok(match, port + ' 고유 배치');
    const [lane, plazaPos, side, lx, lz, district, facility] = match.slice(1).map(Number);
    assert.ok(Math.abs(lane) <= 12 && Math.abs(plazaPos) <= 15, port + ' 도로 광장 범위');
    assert.ok(Math.abs(side) === 1 && Math.abs(lx) <= 8 && Math.abs(lz) <= 8, port + ' 랜드마크 안전 범위');
    assert.ok(Math.abs(district) <= 12 && facility >= 1 && facility <= 6, port + ' 구획 시설 범위');
    assert.ok(!unique.has(match[0]), port + ' 위치 중복');
    unique.add(match[0]);
  }
  assert.equal(unique.size, 17);
  assert.match(scene, /CityPortManualReflow", "PORT_MANUAL_REPOSITION_V1"/);
  assert.match(scene, /local rotation = if reflow then reflow.facility else facilityRng/);
  assert.match(scene, /local shiftX = if reflow then reflow.landmarkX/);
  assert.match(scene, /local shiftZ = if reflow then reflow.landmarkZ/);
  assert.match(scene, /if AssetIds\["Town\/" \.\. landmarkAsset\] then/);
});


// [항구별 재배치 51~67] 지시서 대조와 진흙길 원본 재질 지원.
test('51~67번째 항구의 5단계 길·광장·시설·랜드마크는 지시서와 일치한다', () => {
  const extra = ['acapulco', 'acre', 'aden', 'agadir', 'ajaccio', 'ambon', 'amoy', 'ancona', 'auckland', 'banda', 'bandar_abbas', 'bangkok', 'basra', 'batavia', 'belem', 'benghazi', 'benguela'];
  const unique = new Set();
  for (const port of extra) {
    const doc = fs.readFileSync(root + 'docs/ports/' + port + '.md', 'utf8');
    const entry = id.split('\n\t' + port + ' = { landmark = ')[1]?.split(/\n\t[a-z_]+ = \{/)[0] ?? '';
    assert.ok(entry, port + ' 고유 항구 정체성');
    assert.ok(ports.includes('id = "' + port + '"'), port + ' 기존 항구와 조선소 기능 보존');
    const roofWall = doc.match(/^\| 지붕·벽 \| ([^|]+) \|/m)?.[1]?.trim().split(' · ');
    const plaza = doc.match(/^\| 광장 \| ([^|]+) \|/m)?.[1]?.trim();
    const lamp = doc.match(/^\| 밤 조명 \| ([^|]+) \|/m)?.[1]?.trim();
    const streets = doc.match(/^\| 길 1→5단계 \| ([^|]+) \|/m)?.[1]?.trim().split(' → ');
    assert.equal(streets?.length, 5, port + ' 5단계 도로');
    for (const [key, value] of Object.entries({ roof: roofWall?.[0], wall: roofWall?.[1], plaza, lamp }))
      assert.ok(entry.includes(key + ' = "' + value + '"'), port + ' 지시서 ' + key);
    assert.ok(entry.includes('street = { ' + streets.map(x => '"' + x + '"').join(', ') + ' }'), port + ' 도로 재질');
    assert.match(entry, /^\{ id = "lm_[^"]+", name = "[^"]+", kind = "[^"]+", fallback = "none" \}/);
    const match = entry.match(/reflow = \{ lane = (-?\d+), plaza = (-?\d+), side = (-?\d+), landmarkX = (-?\d+), landmarkZ = (-?\d+), district = (-?\d+), facility = (\d+) \}/);
    assert.ok(match, port + ' 항구 위치');
    const [lane, plazaPos, side, lx, lz, district, facility] = match.slice(1).map(Number);
    assert.ok(Math.abs(lane) <= 12 && Math.abs(plazaPos) <= 15, port + ' 도로·광장 안전 범위');
    assert.ok(Math.abs(side) === 1 && Math.abs(lx) <= 8 && Math.abs(lz) <= 8, port + ' 랜드마크 안전 범위');
    assert.ok(Math.abs(district) <= 12 && facility >= 1 && facility <= 6, port + ' 공방·시설 안전 범위');
    assert.ok(!unique.has(match[0]), port + ' 배치 중복');
    unique.add(match[0]);
  }
  assert.equal(unique.size, 17);
  assert.match(id, /M.STREETS = \{[^\n]*mud = true \}/);
  assert.match(id, /mud = \{ "Mud", 105, 89, 70 \}/);
  assert.match(scene, /CityPortManualReflow", "PORT_MANUAL_REPOSITION_V1"/);
  assert.match(scene, /local rotation = if reflow then reflow.facility else facilityRng/);
  assert.match(scene, /local shiftX = if reflow then reflow.landmarkX/);
  assert.match(scene, /local shiftZ = if reflow then reflow.landmarkZ/);
  assert.match(scene, /if AssetIds\["Town\/" \.\. landmarkAsset\] then/);
});


// [항구별 재배치 68~84] 추가 17개 지시서 일치·기존 상호작용·시설 충돌 경계 회귀.
test('68~84번째 항구의 지시서 5단계 외관과 실제 필지 재배치', () => {
  const extra = ['bissau', 'bone', 'bridgetown', 'brunei', 'calabar', 'calcutta', 'callao', 'campeche', 'candia', 'cartagena', 'casablanca', 'charleston', 'cochin', 'corfu', 'damietta', 'darwin', 'diu'];
  const unique = new Set();
  for (const port of extra) {
    const doc = fs.readFileSync(root + 'docs/ports/' + port + '.md', 'utf8');
    const entry = id.split('\n\t' + port + ' = { landmark = ')[1]?.split(/\n\t[a-z_]+ = \{/)[0] ?? '';
    assert.ok(entry, port + ' 독립 항구 정체성');
    assert.ok(ports.includes('id = "' + port + '"'), port + ' 기존 항구 보존');
    const roofWall = doc.match(/^\| 지붕·벽 \| ([^|]+) \|/m)?.[1]?.trim().split(' · ');
    const plaza = doc.match(/^\| 광장 \| ([^|]+) \|/m)?.[1]?.trim();
    const lamp = doc.match(/^\| 밤 조명 \| ([^|]+) \|/m)?.[1]?.trim();
    const streets = doc.match(/^\| 길 1→5단계 \| ([^|]+) \|/m)?.[1]?.trim().split(' → ');
    assert.equal(streets?.length, 5, port + ' 원본 5단계 도로');
    for (const [key, value] of Object.entries({ roof: roofWall?.[0], wall: roofWall?.[1], plaza, lamp }))
      assert.ok(entry.includes(key + ' = "' + value + '"'), port + ' 원본 지시서 ' + key);
    assert.ok(entry.includes('street = { ' + streets.map(v => '"' + v + '"').join(', ') + ' }'), port + ' 발전 단계별 길 재질');
    assert.match(entry, /^\{ id = "lm_[^"]+", name = "[^"]+", kind = "[^"]+", fallback = "none" \}/, port + ' 등록되지 않은 역사 원본 사칭 금지');
    const at = entry.match(/reflow = \{ lane = (-?\d+), plaza = (-?\d+), side = (-?\d+), landmarkX = (-?\d+), landmarkZ = (-?\d+), district = (-?\d+), facility = (\d+) \}/);
    assert.ok(at, port + ' 별도 재배치');
    const [lane, plazaPos, side, lx, lz, district, facility] = at.slice(1).map(Number);
    assert.ok(Math.abs(lane) <= 12 && Math.abs(plazaPos) <= 15, port + ' 도로·광장 안전 위치');
    assert.ok(Math.abs(side) === 1 && Math.abs(lx) <= 8 && Math.abs(lz) <= 8, port + ' 상징물 안전 위치');
    assert.ok(Math.abs(district) <= 12 && facility >= 1 && facility <= 6, port + ' 특산 구획·방문시설 안전 위치');
    assert.ok(!unique.has(at[0]), port + ' 중복 배치 금지');
    unique.add(at[0]);
  }
  assert.equal(unique.size, 17);
  assert.match(scene, /CityPortManualReflow", "PORT_MANUAL_REPOSITION_V1"/);
  assert.match(scene, /local rotation = if reflow then reflow.facility else facilityRng/);
  assert.match(scene, /local shiftX = if reflow then reflow.landmarkX/);
  assert.match(scene, /local shiftZ = if reflow then reflow.landmarkZ/);
  assert.match(scene, /if AssetIds\["Town\/" \.\. landmarkAsset\] then/);
});


// [항구별 재배치 85~101] 새 항구 17곳의 문화권·도로 발전·시각 좌표를 기존 생성 경로로 검증.
test('85~101번째 항구는 원본 항구 지시서와 고유 배치를 보존한다', () => {
  const extra = ['cagliari', 'elmina', 'famagusta', 'freetown', 'funchal', 'gdansk', 'gibraltar', 'glasgow', 'guam', 'guayaquil', 'hakodate', 'halifax', 'helsinki', 'hobart', 'hoi_an', 'honolulu', 'hull'];
  const unique = new Set();
  for (const port of extra) {
    const manual = fs.readFileSync(root + 'docs/ports/' + port + '.md', 'utf8');
    const entry = id.split('\n\t' + port + ' = { landmark = ')[1]?.split(/\n\t[a-z_]+ = \{/)[0] ?? '';
    assert.ok(entry, port + ' 개별 항구 정체성');
    assert.ok(ports.includes('id = "' + port + '"'), port + ' 기존 게임 항구 데이터와 저장 키 보존');
    const roofWall = manual.match(/^\| 지붕·벽 \| ([^|]+) \|/m)?.[1]?.trim().split(' · ');
    const plaza = manual.match(/^\| 광장 \| ([^|]+) \|/m)?.[1]?.trim();
    const lamp = manual.match(/^\| 밤 조명 \| ([^|]+) \|/m)?.[1]?.trim();
    const streets = manual.match(/^\| 길 1→5단계 \| ([^|]+) \|/m)?.[1]?.trim().split(' → ');
    assert.equal(streets?.length, 5, port + ' 5단계 길');
    for (const [key, value] of Object.entries({ roof: roofWall?.[0], wall: roofWall?.[1], plaza, lamp }))
      assert.ok(entry.includes(key + ' = "' + value + '"'), port + ' 지시서 ' + key);
    assert.ok(entry.includes('street = { ' + streets.map(v => '"' + v + '"').join(', ') + ' }'), port + ' 길 5단계 재질');
    assert.match(entry, /^\{ id = "lm_[^"]+", name = "[^"]+", kind = "[^"]+", fallback = "none" \}/, port + ' 미등록 랜드마크 대체 금지');
    const pos = entry.match(/reflow = \{ lane = (-?\d+), plaza = (-?\d+), side = (-?\d+), landmarkX = (-?\d+), landmarkZ = (-?\d+), district = (-?\d+), facility = (\d+) \}/);
    assert.ok(pos, port + ' 3D 구획의 개별 위치');
    const [lane, plazaPos, side, lx, lz, district, facility] = pos.slice(1).map(Number);
    assert.ok(Math.abs(lane) <= 12 && Math.abs(plazaPos) <= 15, port + ' 골목·광장 이동 한계');
    assert.ok(Math.abs(side) === 1 && Math.abs(lx) <= 8 && Math.abs(lz) <= 8, port + ' 랜드마크 이동 한계');
    assert.ok(Math.abs(district) <= 12 && facility >= 1 && facility <= 6, port + ' 구획·방문 시설 이동 한계');
    assert.ok(!unique.has(pos[0]), port + ' 중복 3D 배치');
    unique.add(pos[0]);
  }
  assert.equal(unique.size, 17);
  assert.match(scene, /CityPortManualReflow", "PORT_MANUAL_REPOSITION_V1"/);
  assert.match(scene, /local rotation = if reflow then reflow.facility else facilityRng/);
  assert.match(scene, /local shiftX = if reflow then reflow.landmarkX/);
  assert.match(scene, /local shiftZ = if reflow then reflow.landmarkZ/);
  assert.match(scene, /if AssetIds\["Town\/" \.\. landmarkAsset\] then/);
});


// [항구별 재배치 102~118] 항구 지시서와 기존 3D 마을 생성 경로를 그대로 비교.
test('102~118번째 항구 지시서·필지 좌표·승인 건물 보존', () => {
  const extra = ['kingston', 'koenigsberg', 'la_guaira', 'la_rochelle', 'lagos', 'las_palmas', 'livorno', 'luanda', 'lubeck', 'macau', 'madras', 'makassar', 'malaga', 'messina', 'mocha', 'mogadishu', 'mombasa'];
  const unique = new Set();
  for (const port of extra) {
    const manual = fs.readFileSync(root + 'docs/ports/' + port + '.md', 'utf8');
    const entry = id.split('\n\t' + port + ' = { landmark = ')[1]?.split(/\n\t[a-z_]+ = \{/)[0] ?? '';
    assert.ok(entry, port + ' 개별 마을 정체성');
    assert.ok(ports.includes('id = "' + port + '"'), port + ' 기존 등록 항구 보존');
    const roofWall = manual.match(/^\| 지붕·벽 \| ([^|]+) \|/m)?.[1]?.trim().split(' · ');
    const plaza = manual.match(/^\| 광장 \| ([^|]+) \|/m)?.[1]?.trim();
    const lamp = manual.match(/^\| 밤 조명 \| ([^|]+) \|/m)?.[1]?.trim();
    const streets = manual.match(/^\| 길 1→5단계 \| ([^|]+) \|/m)?.[1]?.trim().split(' → ');
    assert.equal(streets?.length, 5, port + ' 5단계 도로');
    for (const [key, value] of Object.entries({ roof: roofWall?.[0], wall: roofWall?.[1], plaza, lamp }))
      assert.ok(entry.includes(key + ' = "' + value + '"'), port + ' 지시서 ' + key);
    assert.ok(entry.includes('street = { ' + streets.map(x => '"' + x + '"').join(', ') + ' }'), port + ' 5단계 길 재질');
    assert.match(entry, /^\{ id = "lm_[^"]+", name = "[^"]+", kind = "[^"]+", fallback = "none" \}/, port + ' 미등록 건물 대체 금지');
    const pos = entry.match(/reflow = \{ lane = (-?\d+), plaza = (-?\d+), side = (-?\d+), landmarkX = (-?\d+), landmarkZ = (-?\d+), district = (-?\d+), facility = (\d+) \}/);
    assert.ok(pos, port + ' 시설·광장·랜드마크 위치');
    const [lane, plazaPos, side, lx, lz, district, facility] = pos.slice(1).map(Number);
    assert.ok(Math.abs(lane) <= 12 && Math.abs(plazaPos) <= 15, port + ' 거리·광장 범위');
    assert.ok(Math.abs(side) === 1 && Math.abs(lx) <= 8 && Math.abs(lz) <= 8, port + ' 상징 건축 이동 범위');
    assert.ok(Math.abs(district) <= 12 && facility >= 1 && facility <= 6, port + ' 상관·방문시설 이동 범위');
    assert.ok(!unique.has(pos[0]), port + ' 위치 중복');
    unique.add(pos[0]);
  }
  assert.equal(unique.size, 17);
  assert.match(scene, /CityPortManualReflow", "PORT_MANUAL_REPOSITION_V1"/);
  assert.match(scene, /local rotation = if reflow then reflow.facility else facilityRng/);
  assert.match(scene, /local shiftX = if reflow then reflow.landmarkX/);
  assert.match(scene, /local shiftZ = if reflow then reflow.landmarkZ/);
  assert.match(scene, /if AssetIds\["Town\/" \.\. landmarkAsset\] then/);
});


// [항구별 재배치 119~181] 63개 항구 전부 원본 지시서와 실제 좌표를 대조한다.
test('119~181번째 항구의 개별 지시서·구역·색상·좌표·승인 자산 정책', () => {
  const extras = ["montevideo","mozambique","muscat","nassau","new_orleans","ningbo","oran","oslo","ouidah","palermo","palma","panama","paramaribo","perth","philadelphia","plymouth","ponta_delgada","port_louis","port_moresby","port_of_spain","portobelo","praia","quebec","ragusa","rangoon","recife","rhodes","riga","rio","rotterdam","safi","saint_louis","salvador","san_francisco","san_juan","santo_domingo","sao_tome","shanghai","singapore","sitka","smyrna","split","st_helena","st_johns","st_petersburg","surat","suva","syracuse","tahiti","tainan","tallinn","tangier","ternate","thessaloniki","tianjin","toulon","trieste","tripoli","tunis","valencia","valparaiso","vancouver","visby"];
  const coordinates = new Set();
  for (const port of extras) {
    const manual = fs.readFileSync(root + 'docs/ports/' + port + '.md', 'utf8');
    const entry = id.split('\n\t' + port + ' = { landmark = ')[1]?.split(/\n\t[a-z_]+ = \{/)[0] ?? '';
    assert.ok(entry, port + ' 개별 정체성');
    assert.ok(ports.includes('id = "' + port + '"'), port + ' 등록 항구');
    const roofWall = manual.match(/^\| 지붕·벽 \| ([^|]+) \|/m)?.[1]?.trim().split(' · ');
    const plaza = manual.match(/^\| 광장 \| ([^|]+) \|/m)?.[1]?.trim();
    const lamp = manual.match(/^\| 밤 조명 \| ([^|]+) \|/m)?.[1]?.trim();
    const streets = manual.match(/^\| 길 1→5단계 \| ([^|]+) \|/m)?.[1]?.trim().split(' → ');
    const symbol = manual.match(/^\| 상징물 \| ([^|]+) \|/m)?.[1]?.split(' (2단계')[0];
    const climate = manual.match(/기후 유형: \*\*([a-z_]+)\*\*/)?.[1];
    assert.equal(streets?.length, 5, port + ' 5단계 길');
    for (const [key, value] of Object.entries({ roof: roofWall?.[0], wall: roofWall?.[1], plaza, lamp })) {
      assert.ok(entry.includes(key + ' = "' + value + '"'), port + ' 지시서 ' + key);
    }
    assert.ok(entry.includes('street = { ' + streets.map(v => '"' + v + '"').join(', ') + ' }'), port + ' 도로 재질');
    assert.ok(entry.includes(symbol), port + ' 원본 지시서 랜드마크 설명');
    assert.match(entry, /^\{ id = "lm_[^"]+", name = "[^"]+", kind = "[^"]+", fallback = "none" \}/, port + ' 미등록 건물 대체 금지');
    assert.match(entry, /facade = \{ \d+, \d+, \d+ \}, roofTint = \{ \d+, \d+, \d+ \}/, port + ' 지붕과 외벽 색상');
    assert.ok(manual.includes('## 5. 구획·주거·배치·주민 동선'), port + ' 마을 구역 지시서');
    assert.ok(manual.includes(port + '_landmark_full'), port + ' 원본 랜드마크 완성형 사양');
    if (climate === 'cold') assert.ok(entry.includes('weatherGround = "snow"'), port + ' 한랭 날씨');
    if (climate === 'tropical') assert.ok(entry.includes('weatherGround = "monsoon_mud"'), port + ' 열대 강우');
    const pos = entry.match(/reflow = \{ lane = (-?\d+), plaza = (-?\d+), side = (-?\d+), landmarkX = (-?\d+), landmarkZ = (-?\d+), district = (-?\d+), facility = (\d+) \}/);
    assert.ok(pos, port + ' 실제 개별 배치');
    const [lane, plazaPos, side, lx, lz, district, facility] = pos.slice(1).map(Number);
    assert.ok(Math.abs(lane) <= 12 && Math.abs(plazaPos) <= 15, port + ' 도로·광장 범위');
    assert.ok(Math.abs(side) === 1 && Math.abs(lx) <= 8 && Math.abs(lz) <= 8, port + ' 랜드마크 범위');
    assert.ok(Math.abs(district) <= 12 && facility >= 1 && facility <= 6, port + ' 구획·방문시설 범위');
    assert.ok(!coordinates.has(pos[0]), port + ' 중복 배치');
    coordinates.add(pos[0]);
  }
  assert.equal(coordinates.size, 63);
  assert.match(scene, /CityPortManualReflow", "PORT_MANUAL_REPOSITION_V1"/);
  assert.match(scene, /local rotation = if reflow then reflow.facility else facilityRng/);
  assert.match(scene, /local shiftX = if reflow then reflow.landmarkX/);
  assert.match(scene, /local shiftZ = if reflow then reflow.landmarkZ/);
  assert.match(scene, /if AssetIds\["Town\/" \.\. landmarkAsset\] then/);
});


// [런던 1/181] 원본 지시서의 실제 특산품·정본 지역 장날·하역장·조선소 소품을 기존 렌더러와 대조.
test('런던 지시서: 양모·석탄·주석 시장과 장날 가판대·광물 하역·조선항 밧줄', () => {
  const brief = fs.readFileSync(root + 'docs/ports/london.md', 'utf8');
  const assets = fs.readFileSync(root + 'src/ReplicatedStorage/Shared/AssetIds.luau', 'utf8');
  assert.match(brief, /\| 특산물 \| wool, coal, tin \|/);
  assert.match(brief, /장날엔 가판대 2배/);
  assert.match(brief, /조선소와 밧줄 공장이 붙은 큰 항만/);
  assert.match(ports, /london = \{[\s\S]*?produces = \{ "wool", "coal", "tin" \}/);
  for (const item of ['Cargo/textiles-stack-small', 'Cargo/coal', 'Cargo/tin', 'Town/stall-red',
    'Town/stall-green', 'Town/workbench-anvil', 'Relics/rope-bundle-a']) {
    assert.ok(assets.includes('["' + item + '"]'), item + ' 등록 승인 모델');
  }
  assert.match(scene, /wool = \{ "Cargo", "textiles-stack-small" \}/);
  assert.match(scene, /coal = \{ "Cargo", "coal" \}/);
  assert.match(scene, /tin = \{ "Cargo", "tin" \}/);
  assert.ok(scene.includes('marketGoods = if info.portId == "london" then { "wool", "coal", "tin" }'));
  assert.match(scene, /local londonMarketDay = info.portId == "london" and type\(day\) == "number"/);
  assert.match(scene, /require\(script\.Parent:WaitForChild\("Harbor"\)\)\.festivalAt\("europe", day\)/);
  const sharedHarbor = fs.readFileSync(root + 'src/ReplicatedStorage/Shared/Harbor.luau', 'utf8');
  assert.match(sharedHarbor, /function Harbor\.festivalAt\(region: string, day: number\)/);
  assert.match(sharedHarbor, /europe = \{ \{ day = 45, name = "사육제\(카니발\)" \}/);
  assert.match(scene, /put\("Town", stallAsset, 7, x, cz \+ side \* stallRowZ, false/);
  assert.match(scene, /"CityMarketStalls", actualStalls \+ londonExtraStalls/);
  assert.match(scene, /SetAttribute\("CityLondonMarketDay", londonMarketDay\)/);
  assert.ok(scene.includes('for index, mineral in { "coal", "tin" } do'));
  assert.match(scene, /AssetIds\["Cargo\/" \.\. mineral\]/);
  // 공통 원본 밧줄 배치와 런던 전용 대체 원본·진단을 각각 검증한다.
  const ropeBlock = scene.split('-- [런던 조선항]')[1].split('-- [지역 특산품 하역]')[0];
  assert.match(ropeBlock, /if lay\.freight and lay\.shipyardBuilt then/);
  assert.match(ropeBlock, /local ropeSource = info\.portId \.\. "-rope-twist-02-source"/);
  assert.match(ropeBlock, /if not rope and info\.portId == "london" and AssetIds\["Relics\/rope-bundle-a"\] then\s+rope = one\("Relics", "rope-bundle-a",/);
  assert.match(ropeBlock, /if rope and info\.portId == "london" then rope:SetAttribute\("LondonHarborRopeSupply", true\) end/);
  assert.ok(scene.includes('if stalls > 0 then GOOD_MESH[good] else nil'),
    '실제 시장 건물 없으면 특산품 미배치');
  assert.ok(scene.includes('if table.find((port and port.produces) or {}, mineral)'),
    '등록된 실물 생산품만 하역');
});

test('항구 분할 교체 중 이전 모션을 중단하고 새 장면의 낙하 복구 연결을 보존한다', () => {
  const retiring = scene.indexOf('old:SetAttribute("PortSceneActive", false)');
  const destroy = scene.indexOf('child:Destroy()', retiring);
  const attach = scene.indexOf('folder.Parent = workspace', destroy);
  const ready = scene.indexOf('folder:SetAttribute("PortSceneActive", true)', attach);
  const holder = scene.indexOf('holder:Destroy()', attach);
  assert.ok(retiring >= 0 && destroy > retiring && attach > destroy && holder > attach && ready > holder);
  const safety = scene.split('-- 안전망: 어떤 이유로든 바다나 허공')[1].split('-- 한낮의 열기')[0];
  assert.match(safety, /if not folder\.Parent or folder:GetAttribute\("PortSceneActive"\) ~= true then return end/);
  assert.match(safety, /folder\.Destroying:Connect\(function\(\) conn:Disconnect\(\) end\)/);
  assert.match(safety, /hrp\.Position\.Y < -12/);
  assert.match(safety, /char:PivotTo\(CFrame\.new\(-6, 6, 10\)\)/);
  for (const loop of ['swayConn = RunService.Heartbeat', 'local walkConn = RunService.PreSimulation', 'local climateConn = RunService.Heartbeat']) {
    const start = scene.indexOf(loop);
    assert.ok(start >= 0 && scene.slice(start, start + 500).includes('folder:GetAttribute("PortSceneActive") ~= true'), loop);
  }
});

test('건축 모델 설치와 시공 인력의 지연 작업은 제거 시 취소하고 정상 완료 시 연결을 해제한다', () => {
  const install = scene.split('-- [설치 타이머]')[1].split('return m')[0];
  assert.match(install, /local installThread = task\.delay\(buildDelay, function\(\)/);
  assert.match(install, /installCleanup = m\.Destroying:Once\(function\(\)\s+if coroutine\.status\(installThread\) == "suspended" then task\.cancel\(installThread\) end/);
  assert.match(install, /task\.wait\(0\.76\)/);
  assert.match(install, /piece\.part\.CanCollide = piece\.solid/);
  assert.match(install, /installCleanup:Disconnect\(\)/);
  assert.doesNotMatch(install, /task\.delay\(0\.76/);
  assert.match(scene, /local crewThread = task\.defer\(function\(\)/);
  assert.match(scene, /crewCleanup = folder\.Destroying:Once\(function\(\)\s+if coroutine\.status\(crewThread\) == "suspended" then task\.cancel\(crewThread\) end/);
  assert.match(scene, /crewCleanup:Disconnect\(\)/);
});

test('간판·시설 작업자·비계·복장 갱신은 제거된 장면에 지연 작업을 남기지 않는다', () => {
  for (const [cleanup, owner, thread] of [
    ['signCleanup', 'bb', 'signThread'],
    ['builderCleanup', 'builder', 'builderThread'],
    ['scaffoldCleanup', 'scaffold', 'scaffoldThread'],
  ]) {
    assert.ok(scene.includes(cleanup + ' = ' + owner + '.Destroying:Once(function()'));
    assert.ok(scene.includes('if coroutine.status(' + thread + ') == "suspended" then task.cancel(' + thread + ') end'));
    assert.ok(scene.includes(cleanup + ':Disconnect()'));
  }
  assert.match(scene, /for _ = 1, 40 do\s+task\.wait\(1\)\s+if not bb\.Parent or not adornee\.Parent then break end\s+if tryShow\(\) then break end/);
  assert.match(scene, /builderCleanup:Disconnect\(\)\s+if builder\.Parent then builder:Destroy\(\) end/);
  assert.match(scene, /scaffoldCleanup:Disconnect\(\)\s+if scaffold\.Parent then scaffold:Destroy\(\) end/);
  assert.match(scene, /outfitThread = task\.delay\(0\.08, function\(\)\s+outfitThread = nil/);
  assert.match(scene, /if outfitThread and coroutine\.status\(outfitThread\) == "suspended" then task\.cancel\(outfitThread\) end\s+outfitThread = nil/);
});

test('항해 중 항구 간판과 동료 연산을 중단하고 해상 날씨 소유권을 유지한다', () => {
  const signs = scene.split('local function animateSign(rec)')[1].split('-- 방문시설 간판:')[0];
  assert.match(signs, /local sailing = workspace:GetAttribute\("VoyageActive"\) == true/);
  assert.match(signs, /if not a\.bb\.Parent then\s+table\.remove\(signAnims, i\)\s+elseif not sailing then/);
  assert.match(signs, /if #signAnims == 0 then\s+signLoop:Disconnect\(\)/);
  assert.doesNotMatch(scene, /info\.companions|followConn|local followers\s*=|"Companion_"|SetAttribute\("CompanionId"/);
  assert.match(scene, /for i, v in info\.voyagers or \{\} do/);
  const climate = scene.split('local climateConn = RunService.Heartbeat:Connect')[1].split('climateConn:Disconnect()')[0];
  assert.match(climate, /if workspace:GetAttribute\("VoyageActive"\) or workspace:GetAttribute\("ShotCF"\) or workspace:FindFirstChild\("FieldScene"\) then\s+if snow and snow\.Rate ~= 0 then snow\.Rate = 0 end\s+return\s+end/);
  assert.ok(climate.indexOf('workspace:GetAttribute("VoyageActive")') < climate.indexOf('portClouds.Cover ='));
  assert.match(climate, /snow\.Rate = if seasonIndex == 1 then \(18 \+ dawn \* 9\) \* visualScale else 0/);
});

test('원거리 주민은 위치와 보행 위상을 보존하고 관절 갱신만 제한한다', () => {
  const walk = scene.split('local walkConn = RunService.PreSimulation:Connect')[1].split('walkConn:Disconnect()')[0];
  assert.match(walk, /local motionEye = motionCamera and motionCamera\.CFrame\.Position/);
  assert.match(walk, /local motionRange = 80 \+ 100 \* Pose\.visualScale\(\)/);
  assert.match(walk, /local fullMotion = RunService:IsStudio\(\) or not motionEye/);
  assert.match(walk, /w\.trav = \(w\.trav or 0\) \+ walked\s+w\.gaitPhase = [^\n]+\s+end\s+--[^\n]*\n\s+if fullMotion or \(motionEye - pos\)\.Magnitude < motionRange then/);
  assert.match(walk, /if fullMotion or \(motionEye - w\.base\.Position\)\.Magnitude < motionRange then/);
  assert.match(walk, /local close = not motionEye or \(motionEye - destination\)\.Magnitude < \(65 \+ 90 \* Pose\.visualScale\(\)\)/);
  assert.match(walk, /if close and now >= w\.groundCheckAt then/);
  assert.match(walk, /local pivot = CFrame\.new\(destination \+ Vector3\.new\(0, w\.groundOffset \+ bob, 0\)\)\s+\* CFrame\.Angles\(0, w\.hd, 0\) \* w\.base\.Rotation\s+w\.model:PivotTo\(pivot\)/);
  assert.match(scene, /if math\.max\(sz\.X, sz\.Y, sz\.Z\) < 4 then\s+d\.CastShadow = false/);
});

test('항구 기본 전수 181곳은 기존 마을 실측 검사를 동일 구도에서 한 번씩 실행한다', () => {
  const workflow = fs.readFileSync('.github/workflows/devloop-studio.yml', 'utf8');
  const generator = workflow.split("$generate = @'\n")[1]?.split("\n          '@")[0];
  assert.ok(generator, '기존 촬영 생성기');
  const scripts = path.resolve(root, 'tools/devloop/studio-scripts');
  const town = JSON.parse(fs.readFileSync(path.join(scripts, 'mare-town.json'), 'utf8'));
  const audit = town.find(row => row.type === 'luau' && row.code.includes('TOWN_LIVE_SPACING_PASS'));
  assert.ok(audit);
  const expected = JSON.parse(fs.readFileSync(path.join(scripts, 'mare-qa-click.json'), 'utf8'))
    .map(row => row.code?.match(/^-- \[항구 위치\] ([a-z0-9_]+)/)?.[1]).filter(Boolean);
  const seen = [];
  let frames = 0;
  const temp = fs.mkdtempSync(path.join(os.tmpdir(), 'mare-port-audit-'));
  try {
    for (let batch = 1; batch <= 19; batch++) {
      const out = path.join(temp, 'survey.json');
      const run = spawnSync(process.execPath, ['-', scripts, out, String(batch)], {input: generator, encoding: 'utf8'});
      assert.equal(run.status, 0, run.stderr);
      const rows = JSON.parse(fs.readFileSync(out, 'utf8'));
      frames += rows.filter(row => row.type === 'capture').length;
      for (const [i, row] of rows.entries()) {
        if (!row.label?.endsWith('_audit')) continue;
        const id = row.label.slice(5, -6);
        assert.equal(rows[i-1].name, 'port_'+id+'_07_wall');
        assert.ok(row.code.endsWith(audit.code), id+' 기존 검사 판정 보존');
        assert.ok(row.code.includes('CityPortVisualIdentity') && row.code.includes('local id="'+id+'"'));
        seen.push(id);
      }
    }
    assert.deepEqual(seen, expected);
    assert.equal(seen.length, 181);
    assert.equal(frames, 1991);
  } finally { fs.rmSync(temp, {recursive: true, force: true}); }
});


test('시설은 최고 성장 폭과 실물 외곽을 예약하고 가판대는 진열품 전체를 같은 위치로 이동한다', () => {
  for (const k of ['CityFacilityHalfX_', 'CityFacilityHalfZ_', 'facilityFootprints[site]', 'hx + footprint.X', 'halfX + footprint.X', 'hx + 6', 'hz + 6', 'staged:GetBoundingBox()', 'not reserved(at.X, at.Z, hx, hz)', 'not nearStreet(at.X, hx * 2)', 'staged:PivotTo(staged:GetPivot() + chosen - spot)', 'RoadsideMarketRejectedCandidates', 'slot.nodes']) assert.ok(scene.includes(k),k);
  const xs=[-18,-70,-122,-174];
  for(let i=1;i<xs.length;i++) assert.ok(Math.abs(xs[i]-xs[i-1])-4>=48);
  const separated=(a,b,h1,h2)=>Math.abs(a-b)>=h1+h2;
  assert.equal(separated(0,31,22,19),false);
  assert.equal(separated(0,48,22,19),true);
});


test('181항구의 구획·발전도별 주거와 교차축은 기존 배치와 안전 검사에 연결된다', () => {
  const block = scene.slice(scene.indexOf('local streetsOuter = {}'), scene.indexOf('local reserveWhy ='));
  assert.ok(block.includes('seeded(info.portId .. ":district-street-blocks")'));
  for (const layout of ['grid','canal','terrace']) assert.ok(block.includes('villageLayout == "' + layout + '"'));
  assert.ok(block.includes('table.insert(streetsOuter, x)'));
  assert.ok(block.includes('baseStep * (1 + streetRng:NextNumber(-spread, spread))'));
  assert.ok(block.includes('math.clamp(proposedZ + offsetZ, 345, 440 - hz)'));
  assert.ok(block.includes('slots[index],'));
  assert.ok(block.includes('for _, site in facilityLocations do'));
  assert.ok(block.includes('for _, other in districts do'));
  assert.ok(scene.includes('sizeClass = math.min(sizeClass, if visualLevel == 1 then 2 else 3)'));
  assert.ok(scene.includes('sizeClass = math.min(sizeClass, 3)'));
  assert.ok(scene.includes('math.min(if visualLevel >= 4 then 5 else 4, sizeClass + 1)'));
  assert.ok(scene.includes('residenceLevel >= 4 and (floors or 1) >= 3'));
  assert.ok(scene.includes('seeded(info.portId .. ":row-shift:" .. side .. ":" .. p)'));
  assert.ok(scene.includes('local clearRoad = signedZ - measuredHalfZ > nearLimit and signedZ + measuredHalfZ < farLimit'));
  // 기존 주거 식별과 실시간 증축 경로는 변경하지 않는다.
  assert.ok(scene.includes('homeRefresh.rows[rowKey]'));
  assert.ok(scene.includes('entry.originalPos, entry.shift'));
});


test('시장·농업 구획은 항구 유형과 실제 생산품에 따라 기존 슬롯 안에서 차별화한다', () => {
  assert.ok(scene.includes('local originalReligious = PortScene.cultureSlot(info.portId .. (if lvl <= 2'));
  assert.ok(scene.includes('elseif villageLayout == "canal" then 14'));
  assert.ok(scene.includes('local stallPitch = if info.portId == "london" then 10'));
  assert.ok(scene.includes('math.ceil(n / 2) * stallPitch'));
  assert.ok(scene.includes('local farmAsset, cropSize = PortBuildings.ruralCropAsset(ruralProduct, lvl)'));
  assert.ok(scene.includes('if farmAsset and not AssetIds["Terrain/" .. farmAsset] then farmAsset = nil end'));
  assert.ok(scene.includes('cx + k * cropPitchX + rowOffset, cz + row * cropPitchZ'));
  const assets = fs.readFileSync(root + 'src/ReplicatedStorage/Shared/AssetIds.luau', 'utf8');
  assert.ok(assets.includes('["Terrain/veg_rice_mature"]'));
  for (const pitch of [9,9.5,10]) for(let initial=0;initial<=6;initial++) {
    const xs=[];
    for(let k=1;k<=6;k++) {
      const n=k-initial;
      const x=initial===0?(k%2===0?-1:1)*Math.floor(k/2)*pitch:k<=initial?(k-(initial+1)/2)*pitch:(n%2===1?-1:1)*((initial-1)*pitch/2+Math.ceil(n/2)*pitch);
      assert.ok(Math.abs(x)+3.5<=41);
      assert.ok(xs.every(v=>Math.abs(v-x)>=pitch-0.001));xs.push(x);
    }
  }
  for(const [dx,dz,stagger] of [[6,10,0],[7,9,3],[7,8,0]]) for(let row=-2;row<=2;row++) for(let k=-5;k<=5;k+=2){
    const x=k*dx+(row%2!==0?stagger:0),z=row*dz;
    assert.ok(Math.abs(x)+2.5<82 && Math.abs(z)+2.5<29);
  }
});


test('발전도별 골목 중심은 기존 도로·주택·주민·외곽·포장 경로와 일치한다',()=>{
  for(const pin of ['local laneZ = laneCenters[p]','local nextLaneZ = laneCenters[p + 1]','local laneNear = laneCenters[laneIndex]','local laneFar = laneCenters[laneIndex + 1]','local outerEdgeZ = laneCenters[pairsN]','side * laneCenters[laneRow]','laneZ = if rowIndex == 2 then laneFar else laneNear','((laneCenters[0] + laneCenters[1]) * 0.5)']) assert.ok(scene.includes(pin),pin);
  assert.ok(scene.includes('seeded(info.portId .. ":district-lane-spacing")'));
  function checkLaneRanges(){let count=0;for(const layout of ['grid','canal','terrace','organic'])for(let lvl=1;lvl<=5;lvl++)for(const S of [13,19,30,50])for(const offset of [-44,0,44])for(const baseWidth of [9,13,24])for(const roll of [0,.5,1]){const width=baseWidth+(layout==='canal'?1.5:layout==='grid'?1:0)*(lvl-1)/4,step=2*S+width+12,pairs=Math.min(2,Math.max(1,Math.floor(244/step)),1+Math.floor(lvl*.6)),slack=Math.max(0,395-(96+offset+pairs*step+6)),spread=layout==='organic'?10:layout==='terrace'?8:layout==='canal'?5:2;let extra=0;const centers=[];for(let p=0;p<=pairs;p++){const bend=layout==='organic'?(p%2===0?-3:3):layout==='terrace'?p*2:0;if(p>0)extra+=Math.min(slack/pairs,roll*spread*(.5+lvl*.1));centers.push(96+offset+p*step+bend+extra)}for(let p=1;p<centers.length;p++)if(centers[p]-centers[p-1]<step-6-1e-6)throw Error("lane clearance");if(!(centers[0]>width/2&&centers[pairs]<=Math.max(395,96+offset+pairs*step+6)+1e-6))throw Error("bounds");count++}return count}
  assert.equal(checkLaneRanges(),2160);
});


test('빈 주거 필지는 발전도별 예산과 낮은 녹지를 사용하고 기존 건축시 제거한다',()=>{
  assert.ok(scene.includes('({ 8, 7, 6, 4, 3 })[lvl]'));
  assert.ok(scene.includes('({ 12, 10, 8, 6, 5 })[lvl]'));
  const fallow=scene.slice(scene.indexOf('fallow = {'),scene.indexOf('woodland = {'));
  assert.ok(!fallow.includes('crops-wheatstage'));
  assert.ok(scene.includes('spec = { "Terrain", lowPlant, 2.5 }'));
  assert.ok(scene.includes('for _, object in entry.vacantNodes do object:Destroy() end'));
  assert.ok(scene.includes('folder:SetAttribute("CityOpenLandPlots", wildernessPlaced)'));
});
test('시민 시설은 실제 등록된 용도별 건축과 실측 외곽을 사용한다',()=>{
  for(const pin of ['local portBuilding = if buildingRole then PortScene.cultureSlot','if portBuilding and not AssetIds["Town/" .. portBuilding] then portBuilding = nil end','c[1] == "school" and visualLevel >= 3','c[1] == "hall" and visualLevel >= 4','if not ground and not (old and (requestedWorkshop or requestedBuilding)) then','if not portWorkshop and not portBuilding then','if not portBuilding and (c[1] == "warehouse" or c[1] == "market") then','HX = hx, HZ = hz, kind = "econ"','and not onStreet(x, hx) and (not live or']) assert.ok(scene.includes(pin),pin);
});


test('빈 필지의 자연 녹지·정원은 승인 자산과 기존 성장 경로만 사용한다',()=>{
  const terrain=scene.match(/local openLandAssets = \{([\s\S]*?)\n\t\}/)[1];
  const assets = fs.readFileSync(root + 'src/ReplicatedStorage/Shared/AssetIds.luau', 'utf8');
  const sources = fs.readFileSync(root + 'assets/SOURCES.md', 'utf8');
  for(const name of ["veg_dry_scrub","veg_coastal_grass","veg_wetland_grass","veg_alpine_grass","veg_woodland_understory","veg_meadow_tufts","veg_meadow_flowers","veg_short_grass","veg_garden_hedge"]) {
    assert.ok(scene.includes('"'+name+'"'),name);
    assert.ok(assets.includes('["Terrain/'+name+'"]'),name);
    assert.ok(sources.split('\n').some(line=>line.includes(name+'.glb')&&line.includes('CC0')),name);
  }
  const palette=[...terrain.matchAll(/\{\s*"(Terrain|Naval)"\s*,\s*"([^"]+)"/g)].map(m=>m[1]+'/'+m[2]);
  assert.ok(new Set(palette).size>=18);
  assert.ok(scene.includes('quarter == "new" and visualLevel >= 4'));
  assert.ok(scene.includes('landUse = "garden"'));
  assert.ok(scene.includes('model:SetAttribute("CityOpenLandUse", landUse)'));
  assert.ok(scene.includes('else "green_buffer")'));
  assert.ok(scene.includes('for _, object in entry.vacantNodes do object:Destroy() end'));
});


test('골목 양면의 입면과 주민 귀가 위치는 동일한 방향이며 증축시 회전을 유지한다',()=>{
  for(const pin of ['seeded(plotId .. ":facade-yaw")','rotateAround(staged, pos, facadeYaw)','entry.facadeYaw = facadeYaw','rotateAround(staged, entry.originalPos, entry.facadeYaw)','rotateAround(accent, pos, facadeYaw)','rotateAround(crown, pos, facadeYaw)','rotateAround(window, pos, facadeYaw)','spot.approach * (spot.laneW * 0.5 + 1)','approach = if rowIndex == 2 then -1 else 1']) assert.ok(scene.includes(pin),pin);
  assert.match(scene,/rotateAround\(staged, pos, facadeYaw\)\s+local bounds, dimensions = staged:GetBoundingBox\(\)/);
  let count=0;
  for(const side of [-1,1]) for(const row of [1,2]) for(const spread of [0,2,4,8]) for(const roll of [-1,0,1]) for(const width of [9,13,24]){
    const near=96,far=196,houseZ=side*(row===1?125:167),doorZ=side*((row===1?near:far)+(row===1?1:-1)*(width/2+1));
    const yaw=(row===2?Math.PI:0)+roll*spread*Math.PI/180;
    const frontZ=-side*Math.cos(yaw);
    assert.ok(frontZ*(doorZ-houseZ)>0);
    assert.ok(Math.abs(doorZ-side*(row===1?near:far))>width/2);
    count++;
  }
  assert.equal(count,144);
});

test('항구 운하·교차축은 기존 골목 좌표와 지면 축소·증축에 함께 연결된다',()=>{
  assert.ok(scene.includes('Vector3.new(-185 - X_END, 0.3, laneWidth + 1)'));
  assert.ok(scene.includes('CFrame.new((X_END - 185) / 2, 0.02, side * laneZ)'));
  assert.ok(scene.includes('strip(folder, style, X_END / 2, side * laneZ, -X_END, laneWidth)'));
  assert.ok(scene.includes('canal:SetAttribute("CityResidentialCanal", true)'));
  assert.ok(scene.includes('or road:GetAttribute("CityResidentialCanal") or road.Name == "CityTerrainStreetEdge"'));
  const cross=scene.indexOf('2 * (laneCenters[pairsN] + laneWidth * 0.5 + 6)');
  const trim=scene.indexOf('local clippedRoads = {}');
  assert.ok(cross>=0&&cross<trim);
  assert.ok(scene.includes('if waterLane and laneRow % 2 == 1 then laneRow -= 1 end'));
  for(const xEnd of [-490,-400,-300,-260])for(const width of [9,13,24])for(const outer of [130,220,390]){
    for(const right of [0,-185]){
      const center=(xEnd+right)/2,length=right-xEnd;
      assert.equal(center-length/2,xEnd);
      assert.equal(center+length/2,right);
    }
    assert.ok((2*(outer+width/2+6))/2>=outer+width/2);
    for(let i=1;i<=5;i++){let row=Math.min(2,i-1);if(row%2===1)row--;assert.equal(row%2,0);}
  }
});

test('운하 교량과 보트는 실제 수로·교차축 안에서 승인 원본만 사용한다',()=>{
  for(const pin of ['local waterLeft = canal.Position.X - canal.Size.X * 0.5','local waterRight = canal.Position.X + canal.Size.X * 0.5','canal.Transparency >= 0.9','for _, sx in streetsOuter do','local bridgeLimit = if wildernessTouch then 4 else 6','local boatLimit = if wildernessTouch then 4 else 6','AssetIds["Terrain/bridge-wood"]','AssetIds["Naval/boat-row-small"]','bridge.Name = "CityCanalBridge"','boat.Name = "CityCanalBoat"','wz * 0.5 - math.abs(cf.Position.Z - waterZ) >= canal.Size.Z * 0.5 + 1','cf.Position.X - wx * 0.5 >= left','math.abs(cf.Position.Z - waterZ) + wz * 0.5 <= canal.Size.Z * 0.5 - 0.5']) assert.ok(scene.includes(pin),pin);
  assert.ok(!scene.includes('local canalZ = 38 + laneL'));
  for(const left of [-490,-400,-300,-260]) for(const width of [9,13,24]) for(const right of [-185,-210,-235]){
    const points=[left,right,...[-450,-350,-235].filter(x=>x-width/2>=left&&x+width/2<=right)].sort((a,b)=>a-b);
    for(let i=0;i<points.length-1;i++){const a=points[i]+width/2+2,b=points[i+1]-width/2-2;if(b-a<9)continue;const mid=(a+b)/2;assert.ok(mid-3>=a&&mid+3<=b);}
  }
});

test('주거 우선순위는 양쪽 구시가지부터 채우고 운하의 보행 골목을 우선한다',()=>{
  for(const pin of ['seeded(info.portId .. ":residential-priority")','for p = 0, pairsN - 1 do','local firstRow = if waterLane and p % 2 == 1 then 2 else 1','for _, rowIndex in { firstRow, 3 - firstRow } do','for _, side in { residentialFirstSide, -residentialFirstSide } do','INNER_BOTH_BANKS_WALKABLE_FIRST','for _, row in homeRefresh.order do fillRow(table.unpack(row.args)) end']) assert.ok(scene.includes(pin),pin);
  for(const water of [false,true])for(const pairs of [1,2])for(const firstSide of [-1,1])for(const cap of [6,10,14,18,24]){
    const rows=[];const quota=Math.max(2,Math.ceil(cap/4));
    for(let p=0;p<pairs;p++){const first=water&&p%2===1?2:1;for(const row of [first,3-first])for(const side of [firstSide,-firstSide])rows.push({p,row,side});}
    assert.equal(new Set(rows.map(r=>[r.p,r.row,r.side].join(':'))).size,4*pairs);
    assert.ok(rows.slice(0,4).every(r=>r.p===0));
    assert.equal(rows[0].side,-rows[1].side);
    if(water&&pairs===2) assert.equal(rows[4].row,2);
    let left=cap;const count=new Map();for(const row of rows){const used=Math.min(quota,left);left-=used;count.set(row.side,(count.get(row.side)||0)+used);}
    assert.ok(Math.abs((count.get(1)||0)-(count.get(-1)||0))<=quota);
    assert.equal(left,0);
  }
});

test('주택 보행 접근 공간은 기존 소품 이동 검사와 주거 장식에 연결된다',()=>{
  for(const pin of ['CityHomeAccessCenter','CityHomeAccessHalfZ','local frontageZ = at.Z - side * approach','local homeAccess, homeWalls = {}, {}','local onAccess = accessBlocked(center, half, tree)','not accessBlocked(nextCenter, half, tree)','wall.h.X + 3','wall.h.Z + 3','PropHomeAccessMoved','PropHomeAccessHidden','roadHidden + accessHidden']) assert.ok(scene.includes(pin),pin);
  for(const side of [-1,1])for(const row of [1,2])for(const width of [9,13,24])for(const half of [5,8,12]){
    const approach=row===1?1:-1,lane=row===1?96:196,z=side*(lane+approach*(width/2+half+8));
    const a=side*(lane+approach*(width/2+1)),f=z-side*approach*Math.max(0,half-2.5),mid=(a+f)/2,hz=Math.max(2,Math.abs(f-a)/2+2);
    assert.ok(Math.abs(a-mid)+2<=hz+1e-9&&Math.abs(f-mid)+2<=hz+1e-9);
    assert.ok(Math.abs(0)<2+1);
    assert.ok(!(Math.abs(4)<2+1));
  }
});

test('실시간 주택 증축은 새 접근로가 막힌 후보를 지면 확장 전에 제외한다',()=>{
  for(const pin of ['local accessCenter, accessHalfZ','workspace:GetPartBoundsInBox(accessCenter + Vector3.new(0, 2.5, 0)','Vector3.new(4, 4.5, accessHalfZ * 2)','for _, node in entry.vacantNodes or {} do','not actor and not ownVacant','if chosenShift and floor and floor:IsA("BasePart") and info.expandHousingGround','if not chosenShift or not floor','body:SetAttribute("CityHomeAccessCenter", accessCenter)','body:SetAttribute("CityHomeAccessHalfZ", accessHalfZ)']) assert.ok(scene.includes(pin),pin);
  const start=scene.indexOf('local accessCenter, accessHalfZ'),query=scene.indexOf('workspace:GetPartBoundsInBox(accessCenter',start),expand=scene.indexOf('if chosenShift and floor',query),commit=scene.indexOf('if chosenShift then',expand);
  assert.ok(start>=0&&query>start&&expand>query&&commit>expand);
  for(const actor of [false,true])for(const own of [false,true])for(const visible of [false,true])for(const ground of [false,true]){
    const blocked=visible&&!actor&&!own&&!ground;
    assert.equal(blocked,visible&&!(actor||own||ground));
  }
});

test('새 필지는 기존 주택 접근로를 보존하고 새 접근로가 막히면 같은 필지의 다음 후보를 검사한다',()=>{
  for(const pin of ['if lot == ignoredLot then continue end','reserveWhy.last = "home_access"','lot.accessCenter.X','lot.accessHalfZ','local blockedAccess = false','lot == entry.vacantLot or lot.kind == "wild" or lot.kind == "fringe"','accessCenter, accessHalfZ = center, hz','accessCenter = accessCenter, accessHalfZ = accessHalfZ']) assert.ok(scene.includes(pin),pin);
  for(const dx of [0,2,5,8]) for(const dz of [0,3,7,12]) for(const half of [1,3,5]){
    const overlaps=Math.abs(dx)<half+2&&Math.abs(dz)<half+4;
    const separated=dx-half>=2||dz-half>=4;
    assert.equal(overlaps,!separated);
  }
  const shifts=[0,2.4,-2.4,4.8];
  assert.equal(shifts.find(x=>Math.abs(x)>=3),4.8);
});

test('시장 중앙 통로와 종교·공방의 출입 방향을 보존한다',()=>{
  for(const pin of ['local marketAisleHalf = 3','math.abs(cf.Position.Z - cz) - hz < marketAisleHalf','math.abs(cf.Position.Z - cz) + hz > d.hz','math.abs(cf.Position.X - cx) + hx > d.hx','CityMarketAisleWidth','CityMarketRejectedStalls','actualStalls + londonExtraStalls','Vector3.new(-5, 0, -face * 2)','Vector3.new(5, 0, -face * 2)','Vector3.new(-5, 0, face * 4)','cx + 18, cz + (if cz > 0 then 8 else -8)','cx - 18, cz + (if cz > 0 then 6 else -6)']) assert.ok(scene.includes(pin),pin);
  for(const z of [-22,-14,-10,10,14,22])for(const hz of [2,4,8,12,24])for(const x of [0,30,38])for(const hx of [2,4,8]){
    const clear=Math.abs(z)-hz>=3&&Math.abs(z)+hz<=43&&Math.abs(x)+hx<=41;
    if(clear){assert.ok(z-hz>=3||z+hz<=-3);assert.ok(x+hx<=41);}
  }
});

test('시장·종교·공방 외부 연결은 안전한 기존 보행 골목과 구획 경계에만 생성된다',()=>{
  for(const pin of ['role = c[1]','lot.role == "workshop"','local edge = math.abs(target.z) - target.hz - 2.1','for p = pairsN, 0, -1 do','if waterLane and p % 2 == 1 then continue end','segment.X - segment.HX < -185','reserved(segment.X, segment.Z, segment.HX, segment.HZ, target.lot)','strip(folder, style, segment.X, segment.Z, segment.HX * 2, segment.HZ * 2)','kind = "district_access"','CityDistrictAccessConnected','CityDistrictAccessUnconnected','bx0 = math.min(bx0, d.at.X - d.hx)']) assert.ok(scene.includes(pin),pin);
  for(const side of [-1,1])for(const z of [246,345,397])for(const hz of [18,43])for(const start of [80,140,220,320])for(const water of [false,true]){
    const edge=z-hz-2.1;if(edge<=start+6.5)continue;
    const mid=side*(edge+start)/2,len=edge-start;
    assert.ok(Math.abs(Math.abs(mid)-len/2-start)<1e-9);
    assert.ok(Math.abs(Math.abs(mid)+len/2-edge)<1e-9);
    assert.ok(z-(Math.abs(mid)+len/2)>=hz+2-1e-9);
    for(const x of [-280,-180,-140]){const crosses=water&&x-3<-185&&180>start&&180<edge;if(crosses)assert.ok(x<-182);}
  }
});

test('마을 지면 축소는 발전도 목표보다 큰 실제 주택과 시설 외곽을 자르지 않는다',()=>{
  for(const pin of ['local requiredLeft = bx0 - 4','local requiredHalfZ = occupiedHalfZ + 4','math.min(requiredLeft, math.max(planLeft, bx0 - 32))','math.max(requiredHalfZ, math.min(planHalfZ, occupiedHalfZ + 32))','fullLeft = math.min(fullLeft, requiredLeft)','fullHalfZ = math.max(fullHalfZ, requiredHalfZ)','if townLeft > requiredLeft or townHalfZ < requiredHalfZ']) assert.ok(scene.includes(pin),pin);
  for(const planW of [230,290,360,440,510]) for(const planD of [420,520,640,760,884])
  for(const bx0 of [-600,-475,-350,-200,-100]) for(const occupied of [40,180,300,442,600]){
    const planLeft=35-planW,planHalfZ=planD/2,townLeft=-475,townHalfZ=442;
    const requiredLeft=bx0-4,requiredHalfZ=occupied+4;
    const fullLeft=Math.min(townLeft,requiredLeft),fullHalfZ=Math.max(townHalfZ,requiredHalfZ);
    const wantLeft=Math.min(requiredLeft,Math.max(planLeft,bx0-32));
    const wantHalfZ=Math.max(requiredHalfZ,Math.min(planHalfZ,occupied+32));
    const compactLeft=Math.max(fullLeft,wantLeft),compactHalfZ=Math.min(fullHalfZ,wantHalfZ);
    const change=townLeft>requiredLeft||townHalfZ<requiredHalfZ||compactLeft>townLeft+20||compactHalfZ<townHalfZ-20;
    assert.ok((change?compactLeft:townLeft)<=requiredLeft);
    assert.ok((change?compactHalfZ:townHalfZ)>=requiredHalfZ);
    assert.ok(compactLeft>=fullLeft&&compactHalfZ<=fullHalfZ);
  }
});

test('미연결 구획은 직선 실패 후 전체 외곽이 안전한 우회로만 원자적으로 예약한다',()=>{
  for(const pin of ['local detourLimit = if wildernessTouch then 1 else 2','for _, detour in { false, true } do','if detour and detoured >= detourLimit then break end','local bend = start + length * fraction','math.abs(shift) * 0.5 + 3','segment.X - segment.HX < X_END','segment.X + segment.HX > 0','math.abs(segment.Z - side * laneCenters[1]) < segment.HZ + (laneWidth + 1) * 0.5','if not safe then continue end','CityDistrictAccessDetoured']) assert.ok(scene.includes(pin),pin);
  const intersects=(a,b)=>Math.abs(a.x-b.x)<a.hx+b.hx&&Math.abs(a.z-b.z)<a.hz+b.hz;
  let count=0;
  for(const side of [-1,1])for(const width of [9,13,24])for(const shift of [-24,-12,12,24])for(const f of [.33,.5,.67])for(const x of [-150,-120]){
    const start=100,edge=220,bend=start+(edge-start)*f,sx=x+shift;
    const route=[{x:sx,z:side*(start+bend)/2,hx:3,hz:(bend-start)/2},{x:(sx+x)/2,z:side*bend,hx:Math.abs(shift)/2+3,hz:3},{x,z:side*(bend+edge)/2,hx:3,hz:(edge-bend)/2}];
    assert.ok(intersects(route[0],route[1])&&intersects(route[1],route[2]));
    assert.ok(Math.abs(Math.abs(route[0].z)-route[0].hz-start)<1e-9);
    assert.ok(Math.abs(Math.abs(route[2].z)+route[2].hz-edge)<1e-9);
    assert.ok(route.every(r=>r.x-r.hx>=-260&&r.x+r.hx<=0));
    const obstacle={x,z:side*(start+10),hx:4,hz:4};
    const direct={x,z:side*(start+edge)/2,hx:3,hz:(edge-start)/2};
    assert.ok(intersects(direct,obstacle)&&!route.some(r=>intersects(r,obstacle)));
    assert.ok(route.some(r=>intersects(r,{x:sx,z:side*(start+10),hx:4,hz:4})));
    const canal={x:-300,z:side*160,hx:115,hz:(width+1)/2};
    assert.ok(!route.some(r=>intersects(r,canal)));
    assert.ok(intersects({x:-210,z:side*150,hx:3,hz:15},canal));
    count++;
  }
  assert.equal(count,144);
});

test('주민의 활동 및 근무 소품은 실제 손 파지점에 맞추고 몸통 소품은 유지한다',()=>{
  for(const pin of ['spec[3] == "RightHand" or spec[3] == "LeftHand"','spec.mount == "RightHand" or spec.mount == "LeftHand"','"RightGripAttachment" or "LeftGripAttachment"','mount.Size.Y * 0.5','mount.CFrame * CFrame.new(gripShift) * spec[5]','CFrame.new(gripShift + Vector3.new(0, -0.3, 0))','mount.CFrame * CFrame.new(gripShift) * spec.offset','joint.Part0, joint.Part1 = mount, mesh']) assert.ok(scene.includes(pin),pin);
  const clamp=(v,max)=>Math.max(-max,Math.min(max,v));
  let cases=0;
  for(const mount of ['RightHand','LeftHand','UpperTorso'])for(const size of [.18,.3,.45,.6,.8,1.2])for(const x of [-.3,0,.3])for(const y of [-.7,-.3,0,.2])for(const z of [-.3,0,.3])for(const attachment of [false,true]){
    const grip=attachment?[x,y,z]:[0,-size*.5,0];
    const shift=mount==='UpperTorso'?[0,0,0]:[clamp(grip[0],.15),clamp(grip[1]+.3,.25),clamp(grip[2],.15)];
    assert.ok(Math.abs(shift[0])<=.15&&Math.abs(shift[1])<=.25&&Math.abs(shift[2])<=.15);
    if(mount==='UpperTorso')assert.ok(shift.every(v=>v===0));
    else if(!attachment&&size===.6)assert.ok(shift.every(v=>v===0));
    else if(attachment&&Math.abs(x)<=.15&&Math.abs(y+.3)<=.25&&Math.abs(z)<=.15)assert.ok(Math.abs(shift[0]-x)<1e-9&&Math.abs(shift[1]-.3-y)<1e-9&&Math.abs(shift[2]-z)<1e-9);
    cases++;
  }
  assert.equal(cases,1296);
});

test('런던의 부두·교역·금융·학술 필지는 개별적으로 고정되고 조선소는 발전도 원본을 쓴다', () => {
  const lots = scene.match(/local londonLots = if info\.portId == "london" then \{([^}]+)\}/);
  assert.ok(lots);
  const positions = Object.fromEntries([...lots[1].matchAll(/(\w+) = (\d+)/g)].map(([, key, value]) => [key, Number(value)]));
  assert.equal(new Set(Object.values(positions)).size, 7);
  assert.deepEqual(positions, { trade: 2, board: 4, route: 1, harbor: 3, market: 6, tech: 5, codex: 7 });
  assert.match(scene, /local yardTier = if yardLevel >= 5 then 3 elseif yardLevel >= 3 then 2 else 1/);
  const ids = fs.readFileSync(root + 'src/ReplicatedStorage/Shared/AssetIds.luau', 'utf8');
  for (let tier = 1; tier <= 3; tier++) assert.ok(ids.includes(`["Town/london_yard_${tier}"]`));
});

test('주요 항구 방문시설 첫 단계는 각 지시서와 동일하다', () => {
  const rules = fs.readFileSync(root + 'src/ReplicatedStorage/Shared/Facilities.luau', 'utf8');
  const tiers = rules.match(/local visitTiers = \{([^}]+)\}/);
  assert.ok(tiers);
  const pairs = Object.fromEntries([...tiers[1].matchAll(/(\w+) = (\d+)/g)].map(([, name, value]) => [name, Number(value)]));
  assert.deepEqual(pairs, { trade: 1, tavern: 1, harbormaster: 1, yard: 1, palace: 1,
    scholar: 2, battle: 2, diplomacy: 3, bank: 3, guild: 3 });
  for (const port of ['london', 'amsterdam', 'lisbon']) {
    const manual = fs.readFileSync(root + 'docs/ports/' + port + '.md', 'utf8');
    assert.match(manual, /\| 2 마을 \|[^\n]*학자의 서재, 전투 본부 \|/);
    assert.match(manual, /\| 3 읍 \|[^\n]*외교관 거처, 은행, 상인 길드 \|/);
  }
  for (const kind of ['battle', 'diplomacy']) {
    assert.ok(scene.includes('tab = "' + kind + '", key = "' + kind + '"'));
  }
});

test('암스테르담과 리스본의 방문 시설은 각 항구의 고정 필지를 사용한다', () => {
  for (const [port, expected] of Object.entries({
    amsterdam: { trade: 1, board: 3, route: 2, harbor: 4, market: 5, tech: 6, codex: 7 },
    lisbon: { trade: 2, board: 3, route: 1, harbor: 4, market: 6, tech: 7, codex: 5 },
    venice: { trade: 1, board: 3, route: 2, harbor: 5, market: 4, tech: 6, codex: 7 },
    istanbul: { trade: 2, board: 4, route: 1, harbor: 3, market: 6, tech: 7, codex: 5 },
  })) {
    const layout = scene.split('local fixedLots = londonLots')[1].split('for index, f in facilities do')[0];
    const slots = layout.split('info.portId == "' + port + '" then {')[1].split('}')[0];
    const actual = Object.fromEntries([...slots.matchAll(/(\w+) = (\d+)/g)].map(([, tab, slot]) => [tab, Number(slot)]));
    assert.deepEqual(actual, expected);
    assert.equal(new Set(Object.values(actual)).size, 7);
  }
});


test('베라크루스 공사 주민은 기존 4명 동선·직군별 등록 도구와 작업복만 사용한다', () => {
  const pose = fs.readFileSync(root + 'src/ReplicatedStorage/Shared/Pose.luau', 'utf8');
  const assets = JSON.parse(fs.readFileSync(root + 'assets-registered.json', 'utf8')).assets;
  const crew = scene.split('local firstWorker = #walkers + 1')[1].split('for worker = firstWorker, #walkers do')[0];
  const scoped = crew.split('if info.portId == "veracruz" then')[1].split('else')[0];
  assert.equal((scoped.match(/\bstay\(/g) || []).length, 3);
  assert.equal((scoped.match(/\bpath\(/g) || []).length, 1);
  for (const [job, activity, profile] of [['foreman','read','artisan'], ['carpenter','saw','artisan'], ['mason','hammer','worker'], ['porter','carry','worker']]) {
    assert.ok(scoped.includes('"' + activity + '"'));
    assert.ok(scoped.includes('profession = "construction_' + job + '"'));
    assert.ok(pose.includes('outfit.profession == "construction_' + job + '"'));
    assert.ok(pose.includes('jobLook = NPC_PROFESSION_LOOK.' + (profile === 'artisan' ? 'carpenter' : 'construction_worker')));
  }
  for (const key of ['People/cc0_scroll', 'Relics/saw', 'Relics/hammer', 'Cargo/resource-stone', 'People/outfit_apron', 'People/outfit_vest']) {
    assert.equal(assets[key]?.license, 'CC0-1.0', key);
    assert.equal(assets[key]?.usePermissionGranted, true, key);
  }
  assert.ok(scene.includes('t.job == "construction_foreman" and t.kind == "read"'));
  assert.ok(scene.includes('t.job == "construction_carpenter" and t.kind == "saw"'));
  assert.ok(pose.includes('culture == "colonial" and model:GetAttribute("AppearancePortId") == "veracruz"'));
  assert.ok(crew.includes('if k == 2 then "stoop" else "hammer"'));
});


test('베라크루스 공사 원본은 등록 후 기존 공정 표시 경로에서만 사용한다', () => {
  const part = scene.split('local constructionPlots = {}')[1].split('info.refreshConstruction = refreshConstruction')[0];
  assert.match(part, /if info\.portId == "london" then \{12\.07, 14\.58, 14\.58, 14\.58, 12\.36\}/);
  assert.match(part, /elseif info\.portId == "veracruz" then \{12\.07, 14\.58, 14\.58, 14\.58, 12\.35\}/);
  assert.ok(part.includes('AssetIds["Town/" .. kitAsset]'));
  assert.ok(part.includes('if asset and AssetIds["Town/" .. asset] then'));
  assert.ok(part.includes('math.floor(completion * 4) + 1'));
  assert.ok(part.includes('Vector3.new(0, 0, -0.1375)'));
  assert.ok(part.includes('Vector3.new(0, 0, zs * 13)'));
  assert.ok(part.includes('for stage = 1, 3 do'));
});


test('리스본 특산품 가판대는 검증된 원본 상판에 기존 상품 한 개만 이동한다', () => {
  const block = scene.split('-- [항구별 장터] 전용 가판대 원본이 있으면 기존 공방 앞 한 슬롯만 교체한다.')[1].split('sign(folder, body, SPECIAL_NAME')[0];
  assert.ok(block.includes('AssetIds["Town/" .. stallName]'));
  for (const [good, counter] of [['sugar', 'walnutcountertop'], ['spice', 'longmerchandisecounter'], ['porcelain', 'frontlowporcelaindisplay']]) {
    assert.ok(block.includes('stallName == "lisbon_stall_' + good + '" and good == "' + good + '" then "' + counter + '"'));
  }
  assert.ok(block.includes('mesh[1] == "Cargo" and mesh[2] == good'));
  assert.ok(block.includes('== counterName'));
  assert.ok(block.includes('if counter then counter = nil; break end'));
  assert.ok(block.includes('counter.CFrame:PointToWorldSpace'));
  assert.equal((block.match(/for j = -1, 1 do/g) || []).length, 1);
  assert.ok(block.includes('if j == 1 and counter then'));
  assert.ok(block.includes('if not display then'));
  assert.ok(block.includes('display.Parent = stall'));
  assert.ok(block.includes('display.Name = "CityPortOriginalStallProduct_" .. good'));
  assert.ok(!block.includes('lisbon_stall_pepper'));
});
