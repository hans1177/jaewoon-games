--!nonstrict
-- The existing harbor/guide view supplies only authenticated FarmOperations data.
-- Opening this panel or its guide does not invoke an operation.
local Panel = {}
local steps = {
	assigned = "농장지기: 이름부터 올리진 않아요. 실습을 시작하고 밭이나 가축을 직접 돌본 기록을 남겨 주세요.",
	growing = "다음 게임 날에 다시 와서 한 번 돌보세요. 조급해도 생물이 자라는 시간을 건너뛸 수는 없어요.",
	tended = "돌봄을 끝냈어요. 수확 가능일에 돌아오면 실습 몫 1개가 농장 장부에 남아요.",
	in_escrow = "농장지기: 장부에 실습 몫이 들었네요. 여기에 반납하면 네 이름으로 농장을 열 수 있어요.",
}
local function phaseNote(data)
	local phase = data.quest.phase
	if data.orchard and phase == "growing" then
		return "관리 시작 후 게임 날 이틀이 지나면 보급품 1개로 한 번 돌볼 수 있어요."
	end
	return steps[phase]
end
local function label(data)
	if data.specialty == "livestock" then return "먹이 주기 (보급품 1개)" end
	return if data.orchard then "과수원 돌보기 (보급품 1개)" else "작물 돌보기 (보급품 1개)"
end

local function workNote(data)
	local work = data.farmWork or data.orchardWork
	if type(work) ~= "table" or type(work.daysLeft) ~= "number" then return nil end
	local livestock = data.specialty == "livestock"
	if work.blocked == "supplies" then
		return if livestock then "먹이를 줄 수 있는 날이에요. 보급품 1개를 준비하세요."
			else "오늘 돌볼 수 있어요. 보급품 1개를 준비하세요."
	end
	if work.blocked == "cargo" then
		return string.format("%s %s개를 거두려면 화물칸을 %s칸 더 비우세요.", tostring(data.productName),
			tostring(work.cargoSpaceNeeded), tostring(work.missingCargo or work.cargoSpaceNeeded))
	end
	if work.daysLeft == 0 then
		if data.canGather and work.supervised then return "실습 수확물은 운영권 제출용 장부에 보관돼요." end
		if data.actionReady == true and data.canGather == true then
			return if livestock then "오늘 생산물을 거둘 수 있어요. 화물칸을 확인하세요."
				elseif data.orchard then "오늘 과수원의 수확물을 거둘 수 있어요. 화물칸을 확인하세요."
				else "오늘 수확할 수 있어요. 화물칸을 확인하세요."
		end
		if data.actionReady == true and data.canTend == true then
			return if livestock then "오늘 먹이를 줄 수 있어요. 보급품 1개가 필요해요."
				elseif data.orchard then "오늘 과수원을 돌볼 수 있어요. 보급품 1개가 필요해요."
				else "오늘 작물을 돌볼 수 있어요. 보급품 1개가 필요해요."
		end
		return nil
	end
	if work.phase == "care" then
		return string.format("%s까지 게임 %d일 · %d일째 보급품 1개가 필요해요.",
			if livestock then "먹이 주기" else "돌봄", work.daysLeft, work.targetDay)
	end
	if work.phase == "ripening" then
		return string.format("%s까지 게임 %d일 · %d일째 거둘 수 있어요.",
			if livestock then "생산물 거두기" else "수확", work.daysLeft, work.targetDay)
	end
	return nil
end

function Panel.guide(data)
	if type(data) ~= "table" or not data.siteId then return nil end
	if data.research and data.research ~= "ready" then
		-- Expose the real prerequisite as info only; this has no ownership or claim CTA.
		return if data.observationCard and data.studyCard and data.notice
			then { title = "농장 지식을 얻는 법", detail = data.notice, readOnly = true } else nil
	end
	if data.actionReady ~= true then return nil end
	local workTiming = workNote(data)
	if workTiming then return { title = "농장 작업 일정", detail = workTiming, readOnly = true } end
	if data.canPermit then return { title = "농장 운영권 의뢰", detail = "현지 농장지기의 실습을 끝내 첫 운영권을 받으세요." } end
	if data.quest and data.quest.siteId == data.siteId then
		return { title = "농장 운영권 의뢰", detail = phaseNote(data) or "현재 농장 장부를 확인하세요." }
	end
	if data.canOpen then return { title = "농장 운영", detail = "운영권을 사용해 현재 농장에 자리를 열 수 있어요." } end
	if data.owned and data.canGather then return { title = "농장 운영", detail = "수확할 때가 됐어요. 실제 화물칸을 확인하세요." } end
	return nil
end

function Panel.render(parent, data, ui)
	if type(data) ~= "table" then return end
	if not data.name then
		if data.notice and data.quest then
			ui.add(function() return ui.row(parent, data.quest.title, data.notice .. " 지정 농장: " .. data.quest.siteName, {}, 78) end)
		end
		return
	end
	local title = if data.quest and data.quest.siteId == data.siteId then data.quest.title else data.name
	local text = {}
	-- The current real task comes first; storage and progression counts remain secondary.
	local actionText
	if data.actionReady then
		if data.canReport then actionText="실습 몫 제출"
		elseif data.canGather then actionText=if data.specialty=="livestock" then "생산물 거두기" else "수확"
		elseif data.canTend then actionText=label(data)
		elseif data.canPlant then actionText=if data.specialty=="livestock" then "돌봄 시작" elseif data.orchard then "과수원 관리 시작" else "재배 시작"
		elseif data.canOpen then actionText="농장 열기"
		elseif data.canPermit then actionText="운영권 실습" end
	end
	if actionText then table.insert(text,"지금 할 일 · "..actionText) end
	local workTiming = workNote(data)
	if workTiming then table.insert(text, workTiming) end
	table.insert(text,data.name .. " · " .. tostring(data.specialtyName) .. " · " .. tostring(data.productName))
	table.insert(text,string.format("운영 자리 %d/%d · 농장 경험 %d", data.count, data.unlocked, data.xp))
	if data.nextXp then table.insert(text, "다음 자리 필요 경험 " .. tostring(data.nextXp)) end
	if data.quest then
		if data.quest.siteId == data.siteId and not workTiming and phaseNote(data) then table.insert(text, phaseNote(data))
		elseif data.quest.siteId ~= data.siteId then table.insert(text, "실습 농장: " .. data.quest.siteName) end
	end
	-- [생활 연계] 이 농장 산물의 백과·학문(식물학 등)·요리 안내(읽기 전용, 수확량·보상 불변). 호출자가 ui.links 제공.
	if type(data.product) == "string" and type(ui.links) == "function" then
		local okL, line = pcall(ui.links, data.product)
		if okL and type(line) == "string" and line ~= "" then table.insert(text, "연계 · " .. line) end
	end
	if data.notice then table.insert(text, data.notice) end
	if data.readyDay and not data.canGather and not workTiming then table.insert(text, "수확 가능 게임 날: " .. tostring(data.readyDay)) end
	local options = {}
	local function add(enabled, action, word)
		if enabled ~= true then return end
		table.insert(options, { text = word, color = ui.gold, onClick = function()
			-- Renderer never supplies yield, inventory balance, world date or crop identity.
			ui.submit(action, data.revision, data.siteId)
		end })
	end
	if data.actionReady == true then
		add(data.canPermit, "FarmPermitStart", "운영권 실습 맡기")
		add(data.canOpen, "FarmOpen", "이 농장 열기")
		add(data.canPlant, "FarmStartBatch", if data.specialty == "livestock" then "돌봄 시작" elseif data.orchard then "기존 과수원 관리 시작" else "재배 시작")
		add(data.canTend, "FarmTend", label(data))
		add(data.canGather, "FarmHarvest", if data.specialty == "livestock" then "생산물 거두기" else "수확")
		add(data.canReport, "FarmPermitReport", "실습 몫 제출")
	end
	ui.add(function() return ui.row(parent, title, table.concat(text, "\n"), options, 56 + #text * 21) end)
end

return Panel
