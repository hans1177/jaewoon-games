--!nonstrict
-- 시작 안내: 교역소에서 이름을 적고(거래 장부), 주점에서 첫 동료를 만나고, 화가에게 초상화를 받는다.
-- 순서: name → companion → portrait → done

return function(D, S)
	local handlers = {}

	local function intro(state)
		state.intro = state.intro or { name = false, companion = false, portrait = false }
		state.captain = state.captain or {}
		return state.intro
	end

	local hasPortraitSet
	local function step(state)
		local i = intro(state)
		if not i.name then
			return "name"
		elseif not i.companion and not i.companionDeferred then
			return "companion"
		elseif not i.portrait then
			return "portrait"
		elseif i.portraitDeferred and hasPortraitSet(state.nationId) then
			return "portrait"
		end
		return "done"
	end

	-- 이름: 앞뒤 공백을 지우고 1~12글자, 제어문자 금지
	local function cleanName(raw)
		if type(raw) ~= "string" then
			return nil
		end
		local s = string.gsub(raw, "^%s+", "")
		s = string.gsub(s, "%s+$", "")
		if string.match(s, "%c") then
			return nil
		end
		local n = utf8.len(s)
		if not n or n < 1 or n > 12 then
			return nil
		end
		return s
	end

	-- 구 저장값은 그대로 읽되 새 선택은 해당 국가의 검증된 개별 6장만 허용한다.
	function hasPortraitSet(ownNation)
		if not D.Ports.Nations[ownNation] then return false end
		local assets, seen = D.AssetIds or {}, {}
		for index = 1, 6 do
			local id = assets[string.format("Portraits/hero_%s_v2_%02d", ownNation, index)]
			if type(id) ~= "number" or id <= 0 or seen[id] then return false end
			seen[id] = true
		end
		return true
	end

	local function validPortrait(p, ownNation)
		if type(p) ~= "string" or not hasPortraitSet(ownNation) then return false end
		local nation = string.match(p, "^hv2:([%w_]+):0[1-6]$")
		return nation == ownNation
	end

	function handlers.IntroName(state, p)
		local i = intro(state)
		if i.name then
			return false, "이미 장부에 올렸어요"
		end
		local name = cleanName(type(p) == "table" and p.name)
		if not name then
			return false, "이름은 1~12글자로 적어 주세요"
		end
		state.captain.name = name
		i.name = true
		return true, string.format("거래 장부에 '%s' 선장이 올랐다", name)
	end

	local function originRoom(state)
		return #state.companions < D.Specialties.slotsFor(S.State.shipDef(state).class)
	end
	function handlers.IntroCompanion(state,p)
		local i=intro(state)
		if not i.name then return false,"먼저 교역소에서 이름을 올려요" end
		if i.companion or i.companionDeferred then return false,"이미 동료 단계를 마쳤어요" end
		local ally=D.Specialties.OriginCompanionByNation[state.nationId]
		if not ally then return false,"고향 동료 정보가 준비되지 않았어요" end
		if table.find(state.companions,ally.id) then
			state.allyJoined=true
			i.companion=true
			return true,"동료가 이미 곁에 있다"
		end
		if type(p)=="table" and p.deferCompanion==true then
			if originRoom(state) then return false,"배에 자리가 있어 지금 고향 동료와 함께할 수 있어요" end
			i.companionDeferred=true
			return true,"배에 자리를 만든 뒤 주점에서 고향 동료를 무료로 만날 수 있어요"
		end
		-- No scene completion unless this exact ally really joins the roster.
		return S.Perk.handlers.Recruit(state,{companionId=ally.id})
	end

	function handlers.IntroPortrait(state, p)
		local i = intro(state)
		if not i.companion and not i.companionDeferred then
			return false, "아직 때가 아니에요"
		end
		if i.portrait and not i.portraitDeferred then
			return false, "이미 초상화를 받았어요"
		end
		if type(p) == "table" and p.deferPortrait == true and p.portrait == nil and not hasPortraitSet(state.nationId) then
			i.portrait = true
			i.portraitDeferred = true
			return true, "초상화 없이 항해를 시작한다"
		end
		local portrait = type(p) == "table" and p.portrait
		if not validPortrait(portrait, state.nationId) then
			return false, "알 수 없는 초상화예요"
		end
		state.captain.portrait = portrait
		i.portrait = true
		i.portraitDeferred = nil
		return true, "초상화가 완성되었다"
	end

	-- Explicit reselection after the painter sequence; don't replay rewards or migrate saves.
	local function changePortrait(state, payload)
		if step(state) ~= "done" or not state.captain.portrait then return false, "먼저 초상화를 받아 주세요" end
		local current = state.captain.portrait
		if payload.previous ~= current then return false, "현재 초상화가 바뀌었어요. 선택창을 다시 열어 주세요" end
		if not validPortrait(payload.portrait,state.nationId) then return false, "선택할 수 없는 초상화예요" end
		if payload.portrait == current then return true, "현재 초상화를 유지했어요", false end
		state.captain.portrait = payload.portrait
		return true, "선장 초상화를 바꿨어요", true
	end

	local function viewOf(state)
		local i = intro(state)
		local c = D.Specialties.OriginCompanionByNation[state.nationId]
		return {
			name = state.captain.name,
			portrait = state.captain.portrait,
			step = step(state),
			companion = c and { id = c.id, name = c.name, role = c.role,
				full=not table.find(state.companions,c.id) and not originRoom(state) } or nil,
		}
	end

	return { handlers = handlers, viewOf = viewOf, step = step, changePortrait = changePortrait }
end
