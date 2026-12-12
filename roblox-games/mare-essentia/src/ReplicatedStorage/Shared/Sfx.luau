--!nonstrict
-- 파일명: Sfx.luau
-- 음악·효과음 재생기 (클라이언트). ID는 AudioIds.luau(업로드 워크플로가 기록)에서 읽는다. ID가 없으면 조용히 건너뛴다.

local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local IDS = require(script.Parent:WaitForChild("AudioIds"))
-- 불러오기에 실패한 소리(권한 미승인·삭제 등)는 건너뛰고 다음 대체 소리를 쓴다
local broken: { [string]: number } = {} -- 일시적인 로딩 실패만 20초 유예. 영구 음소거 금지
local warned: { [string]: boolean } = {}
local Regions = require(script.Parent:WaitForChild("Regions"))

-- 기본 음량: 지역·스토리 원본의 인코딩 감쇠(0.50~0.64)를 상쇄한다.
-- 기존 음악·효과음의 기본값과 사용자 전체 음량/켜기 설정은 유지한다.
local VOLUME = {
	music_harbor = 0.7, music_sea = 0.75, music_battle = 0.8, music_market = 0.65,
	music_pirate = 0.80,
	music_region_europe = 0.98,
	music_region_new_world = 0.98, music_region_indian = 1.05,
	music_region_far_east = 0.98, music_region_pacific = 0.98,
	music_story_tavern = 0.95, music_story_storm = 1.07, music_story_ruins = 1.07,
	music_story_harbor = 1.00, music_story_palace = 1.08,
	music_history_war = 1.02, music_history_trade = 0.95,
	music_history_exploration = 0.95, music_history_discovery = 0.95,
	music_history_disaster = 1.10,
	music_wonder_temple = 1.12, music_wonder_nature = 1.07,
	music_quest_victory = 0.92, music_quest_defeat = 1.04,
	sfx_waves = 0.5, sfx_wind = 0.35,
}

local Sfx = {}
local group = Instance.new("SoundGroup")
group.Name = "MareAudio"
group.Parent = SoundService
group.Volume = 1 -- [공통 믹서] 기본 0.5 감쇠가 하위 음원 전체에 두 번 적용되지 않도록 고정.
local musicGroup = Instance.new("SoundGroup")
musicGroup.Name = "MareMusic"
musicGroup.Parent = group
local sfxGroup = Instance.new("SoundGroup")
sfxGroup.Name = "MareSfx"
sfxGroup.Parent = group

local musicOn, sfxOn = true, true
-- 사용자가 고르는 전체 크기 (기본 1.5배로 키웠다. 0.4 ~ 3.0)
local musicLevel, sfxLevel = 1.5, 1.5
local currentMusic, currentName = nil, nil
local portMusicKey, portMusicChoice = nil, nil
local ambient = {}
local ambientRetries = {} -- 환경 전환 시 이전 로딩 복구 예약을 즉시 해제한다.
local ambientKey = nil -- 같은 항구 화면을 다시 그릴 때 환경음을 중복 재생하지 않는다
local ambientGain = 1 -- 복구 시 이전 호출이 아닌 최신 환경음 크기 사용
local lastPlayed = {}
local loadingEffects = {} -- 같은 효과음 미로딩 객체는 한 개만 유지한다.
local activeEffects = {}
local activeEffectCount = 0
local pendingEffectCount = 0
-- 전투 타격·방어·포격은 일반 메뉴 효과보다 짧은 재생 허용 시간과 별도 여유를 갖는다.
local IMPACT = {
	sfx_cannon = true, sfx_hit = true, sfx_splash = true, sfx_metal_clash = true,
	sfx_naval_cannon = true, sfx_naval_hull_hit = true, sfx_naval_wood = true,
	sfx_naval_ram = true, sfx_naval_splash = true, sfx_naval_sink = true,
	sfx_boarding_slash = true, sfx_card_blade = true, sfx_card_armor = true,
	sfx_card_swing = true, sfx_card_fire = true, sfx_card_volley = true,
	sfx_skill_rapid = true, sfx_skill_evade = true,
}
-- 기존 등록된 소리만 용도에 맞춰 대체한다. 배경음이나 관계없는 문 소리로 대체하지 않는다.
local EFFECT_FALLBACK = {
	sfx_naval_cannon = "sfx_cannon", sfx_naval_hull_hit = "sfx_hit",
	sfx_naval_wood = "sfx_creak", sfx_naval_ram = "sfx_creak",
	sfx_naval_splash = "sfx_splash", sfx_naval_sink = "sfx_splash",
	sfx_boarding_draw = "sfx_metal_clash", sfx_boarding_slash = "sfx_card_swing",
	sfx_card_blade = "sfx_metal_clash", sfx_card_swing = "sfx_boarding_slash",
	sfx_card_volley = "sfx_rope_release", sfx_card_fire = "sfx_cannon",
	sfx_card_armor = "sfx_metal_clash", sfx_card_ring = "sfx_bell",
	sfx_card_spell = "sfx_card_magic", sfx_card_coin = "sfx_coin",
	sfx_card_place = "sfx_book_turn", sfx_card_deal = "sfx_book_turn",
	sfx_card_page = "sfx_book_turn", sfx_ui_select = "sfx_click",
	sfx_ui_confirm = "sfx_click", sfx_quest_accept = "sfx_contract_stamp",
	sfx_quest_reward = "sfx_coin", sfx_quest_book_close = "sfx_book_turn",
	sfx_treasure_chest = "sfx_creak", sfx_cargo_drop = "sfx_creak",
	sfx_sail_fabric = "sfx_sail", sfx_deck_step_alt = "sfx_deck_step",
	sfx_skill_evade = "sfx_sail_fabric", sfx_skill_rapid = "sfx_naval_cannon",
	sfx_story_storm = "sfx_ambience_storm",
	sfx_coin_pouch = "sfx_coin", sfx_contract_stamp = "sfx_book_turn",
	sfx_ship_cabin_door = "sfx_creak", sfx_equipment_wear = "sfx_card_armor",
	sfx_card_chain = "sfx_metal_clash", sfx_cannon_reload = "sfx_rope_pull",
	sfx_anchor_lower = "sfx_card_chain", sfx_cargo_fabric = "sfx_sail_fabric",
}

local function make(name, parent)
	local id = IDS[name]
	if not id then
		return nil
	end
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = id
	s.Volume = VOLUME[name] or 0.6
	s.SoundGroup = parent
	s.Parent = SoundService
	-- [오디오 실제 로드 진단] Play() 요청만으로는 접근 권한·파일 로딩 성공을 알 수 없다.
	-- 각 음원당 최초 실패 한 번만 기록해 모바일 로그 폭증을 막는다.
	group:SetAttribute("AudioLastRequested", name)
	if not s.IsLoaded then
		-- 로드 완료·객체 제거 시 진단 예약을 즉시 해제해 종료된 음원을 붙잡지 않는다.
		local loadTimeout
		s.Loaded:Once(function()
			if loadTimeout then task.cancel(loadTimeout); loadTimeout = nil end
			if not s.Parent then return end
			broken[name] = nil
			group:SetAttribute("AudioLastLoaded", name)
		end)
		s.Destroying:Once(function()
			if loadTimeout then task.cancel(loadTimeout); loadTimeout = nil end
		end)
		loadTimeout = task.delay(12, function()
			loadTimeout = nil
			if s.Parent and not s.IsLoaded then
				broken[name] = os.clock() + 20
				group:SetAttribute("AudioLastFailed", name)
				if not warned[name] then
					warned[name] = true
					warn("[MareAudio] 음원 로드 실패: 권한·게시 Universe·연결 점검:", name, s.SoundId)
				end
			end
		end)
	end
	return s
end

-- 효과음: 즉시 재생하되 모바일 동시 재생량과 오래된 로딩 요청을 제한한다.
function Sfx.play(name, volume, speed, fallback)
	if not sfxOn or type(name) ~= "string" then return end
	local now = os.clock()
	local backup = if fallback == false then nil else (fallback or EFFECT_FALLBACK[name])
	if not IDS[name] or (broken[name] and now < broken[name]) then
		name, backup = backup, nil
	end
	if not name or not IDS[name] or (broken[name] and now < broken[name]) then return end
	if lastPlayed[name] and now - lastPlayed[name] < 0.05 then return end
	local waiting = loadingEffects[name]
	if waiting and waiting.Parent and not waiting.IsLoaded then
		-- 원본 다운로드 중에도 이미 등록된 다른 효과음은 사용 가능하다.
		if backup and backup ~= name then Sfx.play(backup, volume, speed, false) end
		return
	end
	if waiting then loadingEffects[name] = nil end
	if activeEffectCount >= (if IMPACT[name] then 24 else 18) or (activeEffects[name] or 0) >= 3 then return end
	lastPlayed[name] = now
	local s = make(name, sfxGroup)
	if not s then return end
	if not s.IsLoaded and pendingEffectCount >= 12 then
		s:Destroy()
		if backup and backup ~= name then Sfx.play(backup, volume, speed, false) end
		return
	end
	local counted = false
	local pending = not s.IsLoaded
	if pending then pendingEffectCount += 1 end
	if volume then s.Volume = volume end
	s.PlaybackSpeed = speed or (0.96 + math.random() * 0.08)
	local cleanupTimeout, lateTimeout
	local expired = false
	local deadline = now + (if IMPACT[name] then 0.16 else 0.35)
	s.Ended:Once(function()
		if s.Parent then s:Destroy() end
	end)
	s.Destroying:Once(function()
		if cleanupTimeout then task.cancel(cleanupTimeout); cleanupTimeout = nil end
		if lateTimeout then task.cancel(lateTimeout); lateTimeout = nil end
		if loadingEffects[name] == s then loadingEffects[name] = nil end
		if pending then pending = false; pendingEffectCount = math.max(0, pendingEffectCount - 1) end
		if counted then
			activeEffectCount = math.max(0, activeEffectCount - 1)
			local left = (activeEffects[name] or 1) - 1
			activeEffects[name] = if left > 0 then left else nil
		end
	end)
	if s.IsLoaded then
		if pending then pending = false; pendingEffectCount = math.max(0, pendingEffectCount - 1) end
		counted = true
		activeEffectCount += 1
		activeEffects[name] = (activeEffects[name] or 0) + 1
		s:Play()
	else
		loadingEffects[name] = s
		-- 첫 로딩은 계속 진행시키되 이미 끝난 공격이나 버튼 클릭을 뒤늦게 재생하지 않는다.
		s.Loaded:Once(function()
			if loadingEffects[name] == s then loadingEffects[name] = nil end
			if lateTimeout then task.cancel(lateTimeout); lateTimeout = nil end
			if not s.Parent then return end
			if pending then pending = false; pendingEffectCount = math.max(0, pendingEffectCount - 1) end
			if expired or os.clock() > deadline or not sfxOn then s:Destroy(); return end
			if activeEffectCount >= (if IMPACT[name] then 24 else 18) or (activeEffects[name] or 0) >= 3 then s:Destroy(); return end
			counted = true
			activeEffectCount += 1
			activeEffects[name] = (activeEffects[name] or 0) + 1
			s:Play()
		end)
		-- 원본이 아직 미로딩이면 대체음은 즉시 요청하고 원본은 다음 이벤트를 위해 로딩만 유지한다.
		if backup and backup ~= name then
			expired = true
			Sfx.play(backup, volume, speed, false)
		end
		lateTimeout = task.delay(math.max(0, deadline - os.clock()), function()
			lateTimeout = nil
			if not s.Parent or s.IsLoaded then return end
			expired = true
		end)
	end
	-- 로딩 실패 진단은 기존 12초 흐름을 유지하고 소리 객체만 정리한다.
	cleanupTimeout = task.delay(math.max(34, s.TimeLength + 1, s.TimeLength / math.max(0.1, s.PlaybackSpeed) + 2), function()
		cleanupTimeout = nil
		if s.Parent then s:Destroy() end
	end)
end

-- 배경 음악: 같은 곡이면 그대로, 다르면 서서히 바꾼다
-- 방문 시설(탭)별 입장 소리: 교역소·조선소·항구·서고·선장실 등에서 장소 느낌이 나게 한다.
-- 나중에 오는 소리는 task.delay 로 겹치지 않게 늘어놓는다. 등록 전인 소리는 play 가 알아서 건너뛴다.
local FACILITY_CUES = {
	trade = { { "sfx_bell", 0.4 }, { "sfx_coin_pouch", 0.4, 0.25 } },
	market = { { "sfx_contract_stamp", 0.35 }, { "sfx_coin_pouch", 0.3, 0.25 } },
	yard = { { "sfx_workshop_chop", 0.45 }, { "sfx_rope_pull", 0.35, 0.3 } },
	harbor = { { "sfx_rope_release", 0.35 }, { "sfx_gull", 0.3, 0.2 } },
	scholar = { { "sfx_book_turn", 0.35 }, { "sfx_quest_book_close", 0.25, 0.4 } },
	board = { { "sfx_chart_unfold", 0.3 }, { "sfx_contract_stamp", 0.3, 0.35 } },
	quest = { { "sfx_book_turn", 0.3 } },
	route = { { "sfx_sail_fabric", 0.3 }, { "sfx_waves", 0.2, 0.2 } },
	cards = { { "sfx_card_deal", 0.45, 0, "sfx_book_turn" }, { "sfx_card_page", 0.35, 0.3, "sfx_book_turn" } },
	gwent = { { "sfx_card_deal", 0.5, 0, "sfx_book_turn" } },
	status = { { "sfx_ship_cabin_door", 0.35 }, { "sfx_book_turn", 0.24, 0.3 } },
	crew = { { "sfx_ship_cabin_door", 0.3 } },
	recruit = { { "sfx_ship_cabin_door", 0.3 }, { "sfx_deck_step", 0.2, 0.3 } },
	tech = { { "sfx_book_turn", 0.3 }, { "sfx_workshop_chop", 0.2, 0.4 } },
	codex = { { "sfx_book_turn", 0.3 } },
	encyclopedia = { { "sfx_book_turn", 0.3 } },
	diplomacy = { { "sfx_contract_stamp", 0.3 }, { "sfx_book_turn", 0.22, 0.3 } },
	map = { { "sfx_chart_unfold", 0.3 } },
	explore = { { "sfx_chart_unfold", 0.25 }, { "sfx_gull", 0.2, 0.3 } },
	battle = { { "sfx_metal_clash", 0.35 } },
	war = { { "sfx_horn", 0.35 } },
}
local lastFacility, lastFacilityAt = nil, 0
local facilityRevision = 0
function Sfx.facilityCue(tabId)
	local now = os.clock()
	if lastFacility == tabId and now - lastFacilityAt < 1.5 then
		return -- 같은 시설 화면을 다시 그릴 때 소리가 반복되지 않게
	end
	lastFacility, lastFacilityAt = tabId, now
	-- 빠른 메뉴 이동과 A→B→A 복귀 때 이전 방문의 예약음을 새 시설에 재생하지 않는다.
	facilityRevision += 1
	local revision = facilityRevision
	local cues = FACILITY_CUES[tabId]
	if not cues or not sfxOn then return end
	for _, c in cues do
		if c[3] and c[3] > 0 then
			task.delay(c[3], function()
				if facilityRevision == revision and sfxOn then
					Sfx.play(c[1], c[2], nil, c[4])
				end
			end)
		else
			Sfx.play(c[1], c[2], nil, c[4])
		end
	end
end

function Sfx.currentName()
	return currentName
end

function Sfx.music(name)
	-- [음악 재생 복구] 이전 요청이 로드 실패·정지 상태라면 동일 곡도 다시 시도한다.
	if currentName == name and currentMusic and currentMusic.Parent
		and currentMusic.Playing and not (broken[name] and os.clock() < broken[name]) then
		return
	end
	currentName = name
	local old = currentMusic
	currentMusic = nil
	if old then
		local tw = TweenService:Create(old, TweenInfo.new(1.5), { Volume = 0 })
		tw:Play()
		tw.Completed:Connect(function()
			old:Destroy()
		end)
	end
	if not name or not IDS[name] or (broken[name] and os.clock() < broken[name]) then
		return
	end
	local s = make(name, musicGroup)
	if not s then
		return
	end
	s.Looped = true
	local target = s.Volume
	s.Volume = 0
	if not s.IsLoaded then
		s.Loaded:Once(function()
			if s.Parent and currentMusic == s and not s.Playing then s:Play() end
		end)
	end
	s:Play()
	TweenService:Create(s, TweenInfo.new(2), { Volume = target }):Play()
	currentMusic = s
	-- [배경음 자동 복구] 12초에 로딩 실패로 20초 유예된 음원을 22초에 즉시 재요청하면
	-- 유예에 막혀 currentMusic만 사라지고 영구 무음이 된다. 유예 만료 후 같은 곡일 때만 복구한다.
	local musicRetry
	s.Destroying:Once(function()
		if musicRetry then task.cancel(musicRetry); musicRetry = nil end
	end)
	musicRetry = task.delay(22, function()
		musicRetry = nil
		if currentMusic ~= s or currentName ~= name or not s.Parent or s.IsLoaded then return end
		local retryAfter = math.max(0, (broken[name] or 0) - os.clock()) + 0.2
		musicRetry = task.delay(retryAfter, function()
			musicRetry = nil
			if currentMusic == s and currentName == name and s.Parent and not s.IsLoaded then
				currentName = nil
				Sfx.music(name)
			end
		end)
	end)
end


-- 지역·국가·이벤트 선곡은 기존 음악 재생기로만 처리한다.
-- 음원 ID가 실제 등록되지 않은 이름은 반드시 기존 승인된 곡으로 되돌린다.
local function firstReady(...)
	for i = 1, select("#", ...) do
		local name = select(i, ...)
		if name and IDS[name] and (not broken[name] or os.clock() >= broken[name]) then
			return name
		end
	end
	return nil
end

-- [재생 회복] 로딩 중·일시 통신 실패를 영구 결함으로 기록하지 않는다.
-- 핵심 배경음/효과음부터 먼저 확인한다. 실패가 반복돼도 20초 뒤 다시 재시도 가능하다.
-- 전체 100개 자산을 동시에 프리로드해 모바일 오디오 스트림을 막는 동작은 피한다.
task.spawn(function()
	task.wait(3)
	local ContentProvider = game:GetService("ContentProvider")
	local priority = { "music_harbor", "music_sea", "music_battle", "sfx_wind", "sfx_waves",
		"sfx_card_swing", "sfx_rope_release", "sfx_card_volley", "sfx_card_fire",
		"sfx_hit", "sfx_metal_clash", "sfx_click", "sfx_naval_cannon", "sfx_naval_hull_hit",
		"sfx_naval_splash", "sfx_boarding_slash", "sfx_ui_select", "sfx_ui_confirm",
		"sfx_quest_accept", "sfx_quest_reward", "sfx_card_deal", "sfx_deck_step",
		"sfx_naval_wood", "sfx_naval_ram", "sfx_card_armor", "sfx_card_blade",
		"sfx_treasure_chest", "sfx_card_ring", "sfx_coin", "sfx_ambience_storm" }
	for _, name in priority do
		local id = IDS[name]
		if id then
			local sound = Instance.new("Sound")
			sound.Name = "MareAudioPreload"
			sound.SoundId = id
			sound.Parent = SoundService
			local failed = false
			local ok = pcall(function()
				ContentProvider:PreloadAsync({ sound }, function(contentId, status)
					if contentId == id and status ~= Enum.AssetFetchStatus.Success then failed = true end
				end)
			end)
			sound:Destroy()
			if not ok or failed then
				broken[name] = os.clock() + 20
				if not warned[name] then
					warned[name] = true
					warn("[MareAudio] 원본 음원 로딩 실패, 20초 뒤 재시도:", name)
				end
			else
				broken[name] = nil
			end
		end
		task.wait(0.04)
	end
end)

-- 현재 항구의 나라 → 해역 → 기존 항구·교역소 BGM 순으로 적용.
-- 지역별 교역 전용곡이 없으면 이미 승인된 그 해역의 테마곡을 사용한다.
function Sfx.portMusic(port, market)
	if not port then
		Sfx.music(if market then "music_market" else "music_harbor")
		return
	end
	local region = Regions.of(port).id
	local country = tostring(port.country or "")
	local portId = tostring(port.id or "")
	-- 지역 문화권 공유: 국가별 음원 부족 때문에 국가마다 비슷한 파일을 새로 등록하지 않는다.
	local culture = ({
		ireland = "scotland", new_england = "england", canada = "england",
		prussia = "germany", gujarat = "malabar", bengal = "malabar", coromandel = "malabar",
		hejaz = "ottoman", levant = "ottoman", mesopotamia = "ottoman",
		cuba = "new_spain", new_granada = "new_spain", peru = "new_spain",
		mozambique = "swahili",
	})[country] or country
	local key = portId .. ":" .. tostring(market == true)
	if key == portMusicKey and portMusicChoice and currentName == portMusicChoice
		and currentMusic and currentMusic.Playing
		and not (broken[portMusicChoice] and os.clock() < broken[portMusicChoice]) then
		return
	end
	local preferred, alternate
	if market then
		preferred = firstReady("music_market_port_" .. portId, "music_market_nation_" .. country,
			"music_market_nation_" .. culture, "music_nation_" .. country, "music_nation_" .. culture,
			"music_market_region_" .. region, "music_region_" .. region, "music_market")
		alternate = firstReady("music_nation_" .. country, "music_nation_" .. culture,
			"music_market_region_" .. region, "music_region_" .. region)
	else
		preferred = firstReady("music_port_" .. portId, "music_nation_" .. country,
			"music_nation_" .. culture, "music_region_" .. region, "music_harbor")
		alternate = firstReady("music_region_" .. region, "music_harbor")
	end
	-- 같은 화면의 반복 호출은 선곡을 유지. 실제 장소 전환에만 연속곡 중복을 피한다.
	-- 문화권 전용곡은 다른 일반 테마보다 우선하여 보존한다.
	if key ~= portMusicKey and preferred == currentName and alternate and alternate ~= preferred
		and (preferred == "music_harbor" or preferred == "music_market" or preferred == "music_region_" .. region) then
		preferred = alternate
	end
	portMusicKey, portMusicChoice = key, preferred
	Sfx.music(preferred)
end

-- 항구는 대화와 음악을 가리지 않도록 지역 환경음·파도 반복음을 기존의 18%로 제한한다.
function Sfx.portAmbient(port)
	if not port then
		Sfx.ambient({ "sfx_waves" }, 0.18)
		return
	end
	local region = Regions.of(port).id
	Sfx.ambient({ firstReady("sfx_ambience_port_" .. tostring(port.id or ""),
		"sfx_ambience_nation_" .. tostring(port.country or ""),
		"sfx_ambience_region_" .. region, "sfx_waves") }, 0.18)
end

-- 대사·스토리 장면별 선곡. 해적 사건은 검증된 CC0 원본 기반 음원이 등록되면 우선 사용한다.
function Sfx.storyMusic(ev)
	local art = tostring(ev.art or "harbor")
	local identity = tostring(ev.id or "") .. " " .. tostring(ev.chapter or "")
	if string.find(identity, "pirate", 1, true) or string.find(identity, "해적", 1, true)
		or string.find(identity, "사략", 1, true) then
		return firstReady("music_pirate", "music_battle")
	end
	local base = ({
		tavern = "music_market", storm = "music_battle", palace = "music_harbor",
		library = "music_harbor", observatory = "music_sea", ruins = "music_sea",
		harbor = "music_harbor",
	})[art] or "music_harbor"
	local nation = tostring(ev.nation or "")
	return firstReady("music_story_nation_" .. nation, "music_story_" .. art,
		"music_nation_" .. nation, base)
end

function Sfx.storyCue(ev)
	local art = tostring(ev.art or "harbor")
	local base = ({
		tavern = "sfx_creak", storm = "sfx_horn", palace = "sfx_bell",
		library = "sfx_creak", observatory = "sfx_bell", ruins = "sfx_creak",
		harbor = "sfx_horn",
	})[art] or "sfx_bell"
	return firstReady("sfx_story_" .. art, base)
end

-- 실제 역사 사건의 성격으로 전환한다. 게임 이벤트의 날짜·보상·결과는 바꾸지 않는다.
function Sfx.historyMusic(ev)
	local tag = tostring(ev.tag or "")
	if string.find(tag, "전쟁", 1, true) then
		return firstReady("music_history_war", "music_battle")
	elseif string.find(tag, "재난", 1, true) or string.find(tag, "화재", 1, true) then
		return firstReady("music_history_disaster", "music_battle")
	elseif string.find(tag, "무역", 1, true) or string.find(tag, "경제", 1, true) then
		return firstReady("music_history_trade", "music_market")
	elseif string.find(tag, "학문", 1, true) or string.find(tag, "문화", 1, true) then
		return firstReady("music_history_discovery", "music_harbor")
	elseif string.find(tag, "탐험", 1, true) then
		return firstReady("music_history_exploration", "music_sea")
	end
	return firstReady("music_history", "music_sea")
end

function Sfx.historyCue(ev)
	local tag = tostring(ev.tag or "")
	if string.find(tag, "전쟁", 1, true) then
		return firstReady("sfx_event_war", "sfx_cannon")
	elseif string.find(tag, "재난", 1, true) or string.find(tag, "화재", 1, true) then
		return firstReady("sfx_event_danger", "sfx_horn")
	elseif string.find(tag, "탐험", 1, true) or string.find(tag, "발견", 1, true) then
		return firstReady("sfx_event_discovery", "sfx_fanfare")
	elseif string.find(tag, "경제", 1, true) or string.find(tag, "무역", 1, true) then
		return firstReady("sfx_event_trade", "sfx_coin")
	end
	return firstReady("sfx_event_notice", "sfx_bell")
end

-- 전투·의뢰 결과 직후의 짧은 곡 (없으면 항구 곡으로 돌아간다)
function Sfx.questEndMusic(won)
	return firstReady(if won then "music_quest_victory" else "music_quest_defeat", "music_harbor")
end

-- 불가사의 발견 화면의 특별 곡이 없는 동안은 기존 원더 음악을 보존한다.
function Sfx.wonderMusic(mood, fallback)
	return firstReady("music_wonder_" .. tostring(mood or "temple"), fallback, "music_sea")
end

function Sfx.wonderCue(mood, fallback)
	return firstReady("sfx_wonder_" .. tostring(mood or "temple"), fallback, "sfx_bell")
end


-- 교역소 상인 인사: 자막 없이 한 마디만, 지원되는 현지어 음성으로 들려준다.
-- 지원되지 않는 언어는 임의의 가짜 현지어 음성을 만들지 않고 짧은 공용 인사로 대체한다.
-- 오디오 자산 신규 등록 없이 로블록스 기본 AudioTextToSpeech를 사용한다.
-- [지역 인사 다양화 · 2026-11-29 오너: "교역소에서도 각 지역 언어로 간단하게 인사"]
-- 언어마다 아침·낮·저녁 인사와 '선장' 호칭, 가끔 붙는 짧은 장사 한마디. 항구마다 상인 목소리(남/여)가 다르다.
-- 로블록스 음성이 지원하는 11개 언어만 현지어로 말한다(미지원 언어는 영어 인사, 자막 없음 원칙 유지).
local MERCHANT_VOICE = {
	en = { voices = { "1", "2" }, morning = { "Good morning, Captain!", "Morning! Welcome aboard!" }, day = { "Welcome, Captain!", "Good day to you!", "Ahoy! Come in, come in!" }, evening = { "Good evening, Captain!", "Evening! Still open for you." },
		extra = { "Fresh cargo today.", "Take a look around.", "Best prices in port!" } },
	fr = { voices = { "401", "402" }, morning = { "Bonjour, capitaine !" }, day = { "Bienvenue, capitaine !", "Bonjour ! Entrez donc !" }, evening = { "Bonsoir, capitaine !" },
		extra = { "Regardez, c'est tout frais.", "Les meilleurs prix du port !" } },
	de = { voices = { "201", "202" }, morning = { "Guten Morgen, Kapitän!" }, day = { "Willkommen, Kapitän!", "Guten Tag! Kommen Sie herein!" }, evening = { "Guten Abend, Kapitän!" },
		extra = { "Frische Ware heute.", "Schauen Sie sich um!" } },
	it = { voices = { "301", "302" }, morning = { "Buongiorno, capitano!" }, day = { "Benvenuto, capitano!", "Salve! Prego, entri!" }, evening = { "Buonasera, capitano!" },
		extra = { "Merce fresca oggi!", "Prezzi migliori del porto!" } },
	es = { voices = { "101", "102" }, morning = { "¡Buenos días, capitán!" }, day = { "¡Bienvenido, capitán!", "¡Hola! ¡Pase, pase!" }, evening = { "¡Buenas tardes, capitán!", "¡Buenas noches, capitán!" },
		extra = { "Mercancía fresca hoy.", "¡Los mejores precios del puerto!" } },
	pt = { voices = { "1001", "1002" }, morning = { "Bom dia, capitão!" }, day = { "Bem-vindo, capitão!", "Olá! Entre, entre!" }, evening = { "Boa tarde, capitão!", "Boa noite, capitão!" },
		extra = { "Mercadoria fresca hoje.", "Os melhores preços do porto!" } },
	ar = { voices = { "801", "802" }, morning = { "صباح الخير يا قبطان!" }, day = { "أهلاً وسهلاً يا قبطان!", "مرحباً! تفضل!" }, evening = { "مساء الخير يا قبطان!" },
		extra = { "بضاعة طازجة اليوم.", "أفضل الأسعار!" } },
	hi = { voices = { "601", "602" }, morning = { "सुप्रभात, कप्तान जी!" }, day = { "नमस्ते, कप्तान जी!", "आइए, आइए!" }, evening = { "शुभ संध्या, कप्तान जी!" },
		extra = { "आज ताज़ा माल है।", "सबसे अच्छे दाम!" } },
	zh = { voices = { "501", "502" }, morning = { "船长早上好！" }, day = { "欢迎光临，船长！", "您好！请进请进！" }, evening = { "船长晚上好！" },
		extra = { "今天货很新鲜。", "全港最好的价钱！" } },
	ja = { voices = { "701", "702" }, morning = { "おはようございます、船長！" }, day = { "いらっしゃいませ、船長！", "ようこそ！どうぞどうぞ！" }, evening = { "こんばんは、船長！" },
		extra = { "今日は新しい品が入りましたよ。", "港一番の値段です！" } },
	ko = { voices = { "901", "902" }, morning = { "좋은 아침이오, 선장 나리!" }, day = { "어서 오시오, 선장 나리!", "어서 오시오! 구경하고 가시오!" }, evening = { "저녁에도 문 열었소, 선장 나리!" },
		extra = { "오늘 물건 좋소.", "항구에서 제일 싸게 드리리다!" } },
}
local MERCHANT_LANGUAGE = {
	england = "en", scotland = "en", ireland = "en", new_england = "en",
	canada = "en", newfoundland = "en", pennsylvania = "en", carolina = "en",
	jamaica = "en", barbados = "en", bahamas = "en", australia = "en", tasmania = "en",
	new_zealand = "en", california = "en", pacific_northwest = "en", gibraltar = "en", st_helena = "en",
	france = "fr", new_france = "fr", louisiana = "fr", mauritius = "fr", senegal = "fr",
	germany = "de", austria = "de", prussia = "de", estonia = "de", livonia = "de",
	italy = "it", venice = "it", tuscany = "it", naples = "it", sicily = "it",
	papal = "it", sardinia = "it", corsica = "it", malta = "it", ragusa = "it",
	spain = "es", new_spain = "es", cuba = "es", hispaniola = "es",
	puerto_rico = "es", new_granada = "es", venezuela = "es", panama = "es",
	rio_de_la_plata = "es", peru = "es", chile = "es", quito = "es",
	canary = "es", mallorca = "es", philippines = "es", marianas = "es", trinidad = "es",
	portugal = "pt", brazil = "pt", madeira = "pt", azores = "pt", cape_verde = "pt",
	portuguese_india = "pt", macau = "zh", sao_tome = "pt", angola = "pt", mozambique = "pt",
	egypt = "ar", morocco = "ar", algeria = "ar",
	tunisia = "ar", tripoli = "ar", hejaz = "ar", yemen = "ar",
	oman = "ar", levant = "ar", mesopotamia = "ar",
	gujarat = "hi", bengal = "hi", coromandel = "hi",
	china = "zh", formosa = "zh", japan = "ja", korea = "ko",
}
Sfx.MERCHANT_VOICE, Sfx.MERCHANT_LANGUAGE = MERCHANT_VOICE, MERCHANT_LANGUAGE
-- 지금 시각(항구 시계)·항구에 맞는 인사 한 줄(+가끔 장사 한마디)과 목소리
function Sfx.merchantLine(port, hour: number?, roll: number?)
	local language = MERCHANT_LANGUAGE[tostring(port and port.country or "")] or "en"
	local set = MERCHANT_VOICE[language] or MERCHANT_VOICE.en
	local h = tonumber(hour) or 12
	local list = if h >= 5 and h < 11 then set.morning elseif h >= 18 or h < 5 then set.evening else set.day
	local r = tonumber(roll) or math.random()
	local seed = 0
	local id = tostring(port and port.id or "")
	for k = 1, #id do seed += string.byte(id, k) end
	local line = list[math.floor(r * #list) % #list + 1]
	if r > 0.55 and set.extra then line = line .. " " .. set.extra[math.floor(r * 97) % #set.extra + 1] end
	return line, set.voices[seed % #set.voices + 1], language
end
local lastMerchantVoiceAt = -100
local activeMerchantVoice = nil

function Sfx.merchantGreeting(port)
	if not sfxOn or not port or os.clock() - lastMerchantVoiceAt < 12 then
		return
	end
	local line, voiceId = Sfx.merchantLine(port, game:GetService("Lighting").ClockTime, math.random())
	local phrase = { line, voiceId }
	lastMerchantVoiceAt = os.clock()
	-- 음성 요청량과 중복 재생을 억제한다. 기존 효과음 음량 설정을 그대로 따른다.
	if activeMerchantVoice then
		activeMerchantVoice.speech:Destroy()
		activeMerchantVoice.output:Destroy()
		activeMerchantVoice = nil
	end
	local ok = pcall(function()
		local speech = Instance.new("AudioTextToSpeech")
		speech.Name = "MareMerchantGreeting"
		speech.Text = phrase[1]
		speech.VoiceId = phrase[2]
		speech.AutoLocalize = false -- 입항한 지역의 음성 언어를 유지
		speech.Volume = math.clamp(sfxLevel * 0.55, 0, 1.2) -- 잘 들리게 조금 키움
		speech.Parent = SoundService

		local output = Instance.new("AudioDeviceOutput")
		output.Name = "MareMerchantOutput"
		output.Parent = SoundService

		local wire = Instance.new("Wire")
		wire.SourceInstance = speech
		wire.TargetInstance = output
		wire.Parent = speech

		local playing = { speech = speech, output = output }
		activeMerchantVoice = playing
		local function finish()
			if activeMerchantVoice == playing then
				activeMerchantVoice = nil
			end
			speech:Destroy()
			output:Destroy()
		end
		speech.Ended:Once(finish)
		speech:Play()
		task.delay(10, function()
			if speech.Parent then
				finish()
			end
		end)
	end)
	if not ok and activeMerchantVoice then
		activeMerchantVoice.speech:Destroy()
		activeMerchantVoice.output:Destroy()
		activeMerchantVoice = nil
	end
end

-- 파도·바람 같은 앰비언트 루프. 해전 중에는 gain으로 배경음을 낮춰 포격을 가리지 않는다.
-- names: 목록, nil 이면 끈다. 기본 1은 항해 음량을 보존하고 항구는 portAmbient에서 낮춘다.
function Sfx.ambient(names, gain)
	local level = math.clamp(tonumber(gain) or 1, 0, 1)
	local key = table.concat(names or {}, "|")
	ambientGain = level
	if ambientKey ~= key then
		for retry in ambientRetries do task.cancel(retry) end
		table.clear(ambientRetries)
		ambientKey = key
	end
	local wanted = {}
	for _, name in names or {} do
		if IDS[name] then wanted[name] = true end
	end
	-- 공통 파도·바람은 날씨/음량 변화 및 다른 트랙의 실패에도 계속 재생한다.
	local retained = {}
	local available = {}
	local needsRetry = false
	for _, track in ambient do
		if track.Parent and wanted[track.Name] and not available[track.Name] then
			available[track.Name] = true
			table.insert(retained, track)
			local target = (VOLUME[track.Name] or 0.6) * level
			if math.abs(track.Volume - target) > 0.025 then
				TweenService:Create(track, TweenInfo.new(0.25), { Volume = target }):Play()
			end
			if not track.IsLoaded then
				needsRetry = true
			elseif not track.Playing then
				track:Play()
			end
		elseif track.Parent then
			local tw = TweenService:Create(track, TweenInfo.new(1.2), { Volume = 0 })
			tw:Play()
			tw.Completed:Once(function()
				if track.Parent then track:Destroy() end
			end)
		end
	end
	ambient = retained
	for _, name in names or {} do
		if wanted[name] and not available[name] then
			local track = if not broken[name] or os.clock() >= broken[name] then make(name, sfxGroup) else nil
			if track then
				available[name] = true
				track.Looped = true
				local target = track.Volume * level
				track.Volume = 0
				table.insert(ambient, track)
				if not track.IsLoaded then
					needsRetry = true
					track.Loaded:Once(function()
						if track.Parent and table.find(ambient, track) and not track.Playing then track:Play() end
					end)
				end
				track:Play()
				TweenService:Create(track, TweenInfo.new(1.5), { Volume = target }):Play()
			else
				needsRetry = true
			end
		end
	end
	-- 기존 12초 실패 판정 + 20초 유예 이후 실패한 트랙만 복구. 정상 루프와 최신 음량 유지.
	if needsRetry and next(ambientRetries) == nil then
		local retryNames = table.clone(names or {})
		local retryThread
		retryThread = task.delay(33, function()
			ambientRetries[retryThread] = nil
			if ambientKey ~= key then return end
			for i = #ambient, 1, -1 do
				local track = ambient[i]
				if not track.Parent or not track.IsLoaded then
					table.remove(ambient, i)
					if track.Parent then track:Destroy() end
				end
			end
			Sfx.ambient(retryNames, ambientGain)
		end)
		ambientRetries[retryThread] = true
	end
end

musicGroup.Volume = musicLevel
sfxGroup.Volume = sfxLevel

function Sfx.setMusicEnabled(on)
	musicOn = on
	musicGroup.Volume = if on then musicLevel else 0
end

function Sfx.setSfxEnabled(on)
	sfxOn = on
	sfxGroup.Volume = if on then sfxLevel else 0
	if activeMerchantVoice then
		activeMerchantVoice.speech.Volume = if on then math.clamp(sfxLevel * 0.30, 0, 0.85) else 0
	end
end

-- 음량 단계 조절 (dir: +1 크게, -1 작게). 바뀐 크기를 돌려준다.
function Sfx.stepMusic(dir)
	musicLevel = math.clamp(math.floor((musicLevel + dir * 0.3) * 10 + 0.5) / 10, 0.4, 3.0)
	if musicOn then
		musicGroup.Volume = musicLevel
	end
	return musicLevel
end

function Sfx.stepSfx(dir)
	sfxLevel = math.clamp(math.floor((sfxLevel + dir * 0.3) * 10 + 0.5) / 10, 0.4, 3.0)
	if sfxOn then
		sfxGroup.Volume = sfxLevel
		if activeMerchantVoice then
			activeMerchantVoice.speech.Volume = math.clamp(sfxLevel * 0.30, 0, 0.85)
		end
	end
	return sfxLevel
end

function Sfx.levels()
	return musicLevel, sfxLevel
end

-- 지금 흐르는 배경 음악 이름 (연출이 끝난 뒤 되돌리는 데 쓴다)
function Sfx.current()
	return currentName
end

function Sfx.state()
	return musicOn, sfxOn
end

return Sfx
