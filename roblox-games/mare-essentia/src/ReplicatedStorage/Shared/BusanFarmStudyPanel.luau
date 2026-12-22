--!nonstrict
-- Read only the current authoritative view. Opening advice never takes action.
local P = {}
local actions = {
	observe = { role = "harbor", button = "논벼 관찰", action = "FarmObserveBusanRice",
		detail = "농장지기에게 볍씨와 물길을 살펴볼 수 있어요." },
	report = { role = "scholar", button = "부산 논벼 보고", action = "ReportKnowledge",
		detail = "직접 살펴본 부산 논벼를 같은 항구 학자에게 보고하세요." },
	study = { role = "scholar", button = "직파와 물길 연구", action = "StudyKnowledgeCard",
		detail = "같은 항구 서재에서 논의 물길과 농사직설 종도조를 대조하세요." },
}
local allowed = { observe = "canObserve", report = "canReport", study = "canStudy" }

local function exact(view)
	local t = view and view.busanFarmStudy
	local p = view and view.player
	if type(t) == "table" and p and p.portId == "busan" and t.portId == p.portId
		and t.siteId == "busan_rice_paddy_visit" and t.cardId == "bot_busan_paddy_specimen"
		and t.studyId == "bot_busan_paddy_cultivation" then return t end
	return nil
end

function P.guide(view)
	local t = exact(view)
	if not t then return nil end
	local action = actions[t.phase]
	if action then
		local detail = t.notice or action.detail
		if t[allowed[t.phase]] ~= true then return { title = "첫 농장의 운영 장부", detail = detail } end
		return { title = "첫 농장의 운영 장부", detail = detail, tab = action.role,
			page = if action.role == "harbor" then "build" elseif t.phase == "study" then "paper" else "report",
			button = if action.role == "harbor" then "논 견학 열기" else "부산 서재 열기" }
	end
	local farm = view.farmOperator
	if t.phase == "trial" and farm and farm.siteId == "busan_rice" and farm.actionReady == true then
		if farm.owned then return nil end
		if farm.phase == "licensed" and farm.canOpen then
			return { title = "첫 농장의 운영 장부", detail = "농장 운영권을 받았어요. 같은 농장에 첫 운영 자리를 열 수 있어요.",
				tab = "harbor", page = "build", button = "농장 운영 열기" }
		elseif farm.canPermit or (farm.quest and farm.quest.siteId == "busan_rice" and farm.phase ~= "licensed") then
			return { title = "첫 농장의 운영 장부", detail = "재배 연구를 끝냈어요. 농장지기의 실습과 제출을 끝내 운영권을 받으세요.",
				tab = "harbor", page = "build", button = "농장 실습 열기" }
		end
	end
	return nil
end

-- ui.current(): live view (not a saved action), ui.submit/action(): existing actual call.
function P.render(parent, view, role, ui)
	local t = exact(view)
	local a = t and actions[t.phase]
	if not a or a.role ~= role then return end
	local buttons = {}
	if t[allowed[t.phase]] == true then
		table.insert(buttons, { text = a.button, color = ui.gold, onClick = function()
			local now = exact(ui.current())
			if not now or t.phase ~= now.phase or now[allowed[now.phase]] ~= true then return end
			local payload = if now.phase == "observe" then { siteId = now.siteId }
				elseif now.phase == "report" then { scholarId = "port_report", cardId = now.cardId }
				else { cardId = now.studyId }
			ui.submit(a.action, payload)
		end })
	end
	ui.add(function() return ui.row(parent, "첫 농장의 운영 장부", t.notice or a.detail, buttons, 90) end)
end

return P
