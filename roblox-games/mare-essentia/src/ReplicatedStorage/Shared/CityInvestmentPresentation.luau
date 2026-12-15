--!nonstrict
-- Existing 항구 투자 rows and optional stage badges on existing real Town models only.
-- Prices, materials, completed stages and effects come from the current server port view.
local Panel = {}
local SECTORS: {[string]: string} = { farm = "농업", workshop = "공방", scholar = "학술", wharf = "부두", civic = "행정" }
local MAX_COUNTER = 1000000000

local function number(value, lo, hi)
	return type(value) == "number" and value == value and value >= lo and value <= hi
end

local function whole(value, lo, hi)
	return number(value, lo, hi) and value == math.floor(value)
end

local function word(value)
	return if type(value) == "string" and value ~= "" then value else nil
end

-- A guide is an optional navigation hint, not an investment choice or a quote.
-- Only the same current harbor view can supply project availability or a locked reason.
type GuideTip = { portId: string, title: string, detail: string, action: string, progress: number?, locked: boolean? }

function Panel.guide(view): GuideTip?
	if type(view) ~= "table" then return nil end
	local p, captain, h = view.player, view.captain, view.harbor
	if type(p) ~= "table" or type(p.portId) ~= "string" or p.portId == ""
		or type(p.day) ~= "number" or not (p.day > 0)
		or type(captain) ~= "table" or captain.step ~= "done"
		or type(h) ~= "table" or type(h.investmentSectors) ~= "table" then return nil end
	local ready, waiting
	for _, row in ipairs(h.investmentSectors) do
		if type(row) == "table" and type(row.id) == "string" and SECTORS[row.id] then
			local work, nextStage = row.project, row.next
			if type(work) == "table" and type(work.name) == "string" and work.name ~= "" then
				local text = work.name .. " · 공사 진행 중"
				if work.paused == true then
					text = work.name .. " · 공사 일시 중지"
				elseif type(work.left) == "number" and work.left >= 1 and work.left <= MAX_COUNTER then
					text = text .. " · " .. tostring(math.floor(work.left)) .. "일 남음"
				elseif work.left == 0 then
					text = work.name .. " · 이 항구에서 완공 상태를 다시 확인하세요."
				end
				local progress = work.progress
				if type(progress) ~= "number" or not (progress >= 0 and progress <= 1) then progress = nil end
				return { portId = p.portId, title = "도시 개발 투자 · 공사 확인", detail = text,
					progress = progress, action = "투자 창 열기", locked = work.paused == true }
			end
			if type(nextStage) == "table" and type(nextStage.name) == "string" and nextStage.name ~= "" then
				if not ready and nextStage.can == true and type(nextStage.cost) == "number"
					and nextStage.cost >= 1 and nextStage.cost <= MAX_COUNTER and nextStage.cost == math.floor(nextStage.cost) then
					ready = nextStage.name .. " · " .. tostring(nextStage.cost) .. "코인"
				elseif not waiting and nextStage.can == false and type(nextStage.why) == "string" and nextStage.why ~= "" then
					waiting = nextStage.name .. " · " .. nextStage.why
				end
			end
		end
	end
	if ready then return { portId = p.portId, title = "도시 개발 투자", detail = ready, action = "투자 창 열기" } end
	if waiting then return { portId = p.portId, title = "도시 개발 투자 · 조건 미충족", detail = waiting,
		action = "투자 조건 보기", locked = true } end
	if #h.investmentSectors == 0 and type(h.options) == "table" and type(h.options[1]) == "number" and h.options[1] > 0 then
		return { portId = p.portId, title = "항구 투자", detail = "이 항구에는 분야별 개발 계획이 없어요. 기본 항구 투자는 투자 창에서 볼 수 있어요.",
			action = "기본 투자 보기", locked = true }
	end
	return nil
end

function Panel.render(parent, sectors, ui)
	if type(sectors) ~= "table" then return end
	local listed = {}
	for _, row in ipairs(sectors) do
		if type(row) == "table" and type(row.id) == "string" and SECTORS[row.id]
			and whole(row.stage, 0, 20) and not listed[row.id] then
			listed[row.id] = true
			local text = {}
			table.insert(text, if row.stage > 0 then string.format("완료 %d단계", row.stage) else "완료된 단계 없음")
			if row.stage > 0 and word(row.effect) then
				table.insert(text, "현재 이용 · " .. row.effect)
			end
			if row.stage > 0 and word(row.assetKey) and ui.visibleStage then
				local visible = ui.visibleStage(row.id, row.assetKey)
				table.insert(text, if visible == row.stage then "현장 시설 · 원본 표시 확인" else "현장 시설 · 아직 확인되지 않음")
				if row.id == "civic" and row.assetKey == "Town/london_palace" and ui.visibleCourtDetail then
					table.insert(text, if ui.visibleCourtDetail(row.stage) then
						"외관 변화 · 왕궁 앞 돌벤치 설치 확인" else "외관 변화 · 아직 확인되지 않음")
				end
			end

			local current = if type(row.project) == "table" then row.project else nil
			local target = if type(row.next) == "table" then row.next else nil
			local buttons = {}
			if current then
				local title = word(current.name) or "투자 공사"
				local progress = if number(current.progress, 0, 1)
					then string.format(" · 진척 %d%%", math.floor(current.progress * 100)) else ""
				local left = if whole(current.left, 1, MAX_COUNTER)
					then string.format(" · %d일 남음", current.left) else ""
				table.insert(text, "공사 중 · " .. title .. progress .. left)
				if word(current.effect) then table.insert(text, "완공 후 · " .. current.effect) end
			elseif target then
				local cost = target.cost
				local price = if whole(cost, 1, MAX_COUNTER) then " · " .. ui.coins(cost) .. "코인" else ""
				table.insert(text, "다음 · " .. (word(target.name) or "투자 단계") .. price)
				if word(target.effect) then table.insert(text, "완공 후 · " .. target.effect) end
				if word(target.materialGoodId) and whole(target.materialQuantity, 1, MAX_COUNTER) then
					local material = ui.goodName(target.materialGoodId)
					if material then
						table.insert(text, string.format("필요 자재 · %s %d개", material, target.materialQuantity))
					end
				end
				if word(target.why) then table.insert(text, target.why) end
				if target.can == true and whole(cost, 1, MAX_COUNTER) then
					table.insert(buttons, {
						text = "이 분야에 투자", color = ui.gold,
						onClick = function() ui.onInvest({ amount = cost, sector = row.id }) end,
					})
				end
			elseif row.stage > 0 then
				table.insert(text, "이 항구에 계획된 다음 단계 없음")
			end

			ui.add(function()
				return ui.row(parent, word(row.name) or SECTORS[row.id], table.concat(text, "\n"), buttons, 58 + #text * 20)
			end)
		end
	end
end

-- No new buildings, collision or labels on blank placeholders. Same-port existing native
-- placement decides if a project model is currently present; a receipt isn't render evidence.
type SignStage = { asset: string, stage: number, title: string }

function Panel.bindStageSigns(folder, portId, facilities, assetIds, putSign)
	local signs, wantedAssets = {}, {}
	local previousStamp, dirty = nil, true
	local permitRoyal = portId == "london" and type(facilities) == "table" and table.find(facilities, "palace") ~= nil

	local function noteNativeChange(child)
		local key = child:GetAttribute("ImportedAsset")
		if key and wantedAssets[key] then dirty = true end
	end
	folder.ChildAdded:Connect(noteNativeChange)
	folder.ChildRemoved:Connect(function(child)
		noteNativeChange(child)
		for sector, record in pairs(signs) do
			if record.model == child then
				if record.gui.Parent then record.gui:Destroy() end
				folder:SetAttribute("CityInvestmentStage_" .. sector, nil)
				folder:SetAttribute("CityInvestmentModel_" .. sector, nil)
				signs[sector] = nil
				dirty = true
			end
		end
	end)

	return function(rows)
		local wanted: {[string]: SignStage} = {}
		local byAsset: {[string]: string} = {}
		local stamps: {string} = {}
		for _, row in ipairs(if type(rows) == "table" then rows else {}) do
			local sector = if type(row) == "table" then row.id else nil
			local asset = sector and row.assetKey
			local stage = if type(row) == "table" then row.stage else nil
			if type(sector) == "string" and SECTORS[sector] and not wanted[sector] and type(asset) == "string"
				and asset:match("^Town/[%w_%-]+$") and not byAsset[asset] and type(stage) == "number" and whole(stage, 1, 20)
				and whole(assetIds[asset], 1, 9007199254740991) then
				-- A registered governor/magistrate model elsewhere is not a royal palace.
				local royal = asset:sub(-7) == "_palace"
				if not royal or (permitRoyal and sector == "civic" and asset == "Town/london_palace") then
					wanted[sector] = { asset = asset, stage = stage, title = if royal then "왕궁" else SECTORS[sector] }
					byAsset[asset] = sector
					table.insert(stamps, sector .. ":" .. asset .. ":" .. tostring(stage))
				end
			end
		end
		table.sort(stamps)
		local stamp = table.concat(stamps, ",")
		if stamp == previousStamp and not dirty then return end
		previousStamp, dirty, wantedAssets = stamp, false, byAsset

		for sector, record in pairs(signs) do
			local nextRow = wanted[sector]
			if not nextRow or nextRow.asset ~= record.asset or nextRow.stage ~= record.stage
				or record.model.Parent ~= folder or not record.gui.Parent then
				if record.gui.Parent then record.gui:Destroy() end
				folder:SetAttribute("CityInvestmentStage_" .. sector, nil)
				folder:SetAttribute("CityInvestmentModel_" .. sector, nil)
				signs[sector] = nil
			end
		end
		if #stamps == 0 then
			folder:SetAttribute("CityInvestmentStagesVisible", 0)
			return
		end

		-- One pass of exact already-present assets after native model changes, not every view tick.
		for _, model in folder:GetChildren() do
			local asset = model:GetAttribute("ImportedAsset")
			local sector = asset and byAsset[asset]
			if sector and not signs[sector] and model:IsA("Model") then
				local mesh
				for _, part in model:GetDescendants() do
					if part:IsA("MeshPart") and part.Transparency < 1 and part.MeshId ~= "" then
						mesh = part
						break
					end
				end
				if mesh then
					local row = wanted[sector]
					local sign = putSign(mesh, string.format("%s · %d단계", row.title, row.stage))
					if sign then
						sign.Name = "CityInvestmentStageSign"
						sign:SetAttribute("InvestmentSector", sector)
						sign:SetAttribute("InvestmentStage", row.stage)
						sign:SetAttribute("InvestmentAssetKey", row.asset)
						folder:SetAttribute("CityInvestmentStage_" .. sector, row.stage)
						folder:SetAttribute("CityInvestmentModel_" .. sector, row.asset)
						signs[sector] = { gui = sign, model = model, asset = row.asset, stage = row.stage }
					end
				end
			end
		end
		local linked = 0
		for _ in pairs(signs) do linked += 1 end
		folder:SetAttribute("CityInvestmentStagesVisible", linked)
	end
end

-- First London civic milestone: one existing local stone courtyard bench beside
-- the original Tudor palace only; do not reshape the palace or invent a model.
local LONDON_COURT = "Town/london_palace"
local COURT_BENCH = "Town/london-curved-stone-bench-source"

function Panel.bindLondonCourtFurnishing(folder, portId, facilities, assetIds, actualCourt, putExactBench)
	if portId ~= "london" or type(facilities) ~= "table" or not table.find(facilities, "palace")
		or not whole(assetIds[LONDON_COURT], 1, 9007199254740991)
		or not whole(assetIds[COURT_BENCH], 1, 9007199254740991) then
		return function() end
	end
	local prop, wanted, loading = nil, false, false
	local function visibleMesh(model)
		for _, part in ipairs(model:GetDescendants()) do
			if part:IsA("MeshPart") and part.Transparency < 1 and part.MeshId ~= "" then return part end
		end
		return nil
	end
	local function hasCourt()
		local model = actualCourt()
		return model and model.Parent == folder and model:IsA("Model")
			and model:GetAttribute("ImportedAsset") == LONDON_COURT and visibleMesh(model) ~= nil
	end
	local function clear()
		local old = prop
		prop = nil
		if old and old.Parent then old:Destroy() end
		folder:SetAttribute("CityInvestmentGeometry_civic", nil)
	end
	return function(rows)
		wanted = false
		if type(rows) == "table" then
			for _, row in ipairs(rows) do
				if type(row) == "table" and row.id == "civic" and row.stage == 1 and row.assetKey == LONDON_COURT then
					wanted = true
					break
				end
			end
		end
		if not wanted or not hasCourt() then clear(); return end
		if (prop and prop.Parent == folder) or loading then return end
		loading = true
		local made = putExactBench(COURT_BENCH)
		loading = false
		if not made then return end
		if not wanted or not hasCourt() or not visibleMesh(made) or made.Parent ~= folder
			or made:GetAttribute("ImportedAsset") ~= COURT_BENCH then
			made:Destroy()
			return
		end
		prop = made
		prop.Name = "LondonInvestedCourtyardBench"
		prop:SetAttribute("BuildAuthority", "VISUAL_ONLY")
		folder:SetAttribute("CityInvestmentGeometry_civic", COURT_BENCH)
	end
end

return Panel
