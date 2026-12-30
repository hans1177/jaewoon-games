--!nonstrict
-- 두 실제 서재 연구와 도시 기술의 좁은 연결. 카드 소유만으로 최초 발견이나 지급을 만들지 않는다.
local R = {}
R.ByTech = {
	guild_accounting = { studyId = "study_pacioli_journal_ledger", portId = "venice", coins = 45 },
	navigation_charts = { studyId = "study_waghenaer_coastal_profile", portId = "amsterdam", coins = 45 },
}
R.ByStudy = {}
for techId, row in R.ByTech do
	R.ByStudy[row.studyId] = { techId = techId, portId = row.portId, coins = row.coins }
end

local function studyProof(state, row, day)
	local origin = type(state.cardOrigins) == "table" and state.cardOrigins[row.studyId]
	return type(state.discovered) == "table" and state.discovered[row.studyId] == true and type(origin) == "table"
		and origin.method == "research" and origin.portId == row.portId and type(origin.day) == "number"
		and origin.day == origin.day and math.floor(origin.day) == day
end

local function validDay(day)
	return type(day) == "number" and day >= 0 and day <= 1e6 and day == math.floor(day)
end

function R.read(state)
	local out = {}
	if type(state) ~= "table" or type(state.researchFirst) ~= "table" then return out end
	for techId, row in R.ByTech do
		local receipt = state.researchFirst[techId]
		if type(receipt) ~= "table" or receipt.studyId ~= row.studyId or receipt.portId ~= row.portId or not validDay(receipt.day) then continue end
		local status = receipt.status
		-- 이미 저장된 종료 영수증은 카드 재정리로 지워지지 않게 한다. 미결 증거만 실제 등록 경로로 검증한다.
		if status == "paid" or status == "other" or (status == "pending" and studyProof(state, row, receipt.day)) then
			out[techId] = { studyId = row.studyId, portId = row.portId, day = receipt.day, status = status }
		end
	end
	return out
end

-- 오직 StudyKnowledgeCard가 실제 완료를 방금 기록한 뒤 호출한다.
function R.queue(state, selected)
	local row = R.ByStudy[selected.id]
	local day = if type(state.day) == "number" then math.floor(state.day) else nil
	if not row or state.portId ~= row.portId or selected.visitPort ~= row.portId or not validDay(day)
		or not selected.reward or selected.reward.coins ~= row.coins then return false end
	local tech = R.ByTech[row.techId]
	if not studyProof(state, tech, day) then return false end
	local receipts = R.read(state)
	if receipts[row.techId] then return false end
	receipts[row.techId] = { studyId = selected.id, portId = row.portId, day = day, status = "pending" }
	state.researchFirst = receipts
	return true
end

function R.pending(state, preferred)
	local rows = R.read(state)
	if preferred ~= nil then
		local finding = rows[preferred]
		if finding and finding.status == "pending" then return preferred, finding end
		return nil, nil
	end
	for _, techId in { "guild_accounting", "navigation_charts" } do
		local finding = rows[techId]
		if finding and finding.status == "pending" then return techId, finding end
	end
	return nil, nil
end

function R.sameEvidence(a, b)
	return a ~= nil and b ~= nil and a.studyId == b.studyId and a.portId == b.portId and a.day == b.day
end

-- 같은 플레이어 DataStore UpdateAsync 안에서 기존 잔액/영수증을 확인한다.
-- 일반 저장으로 지급 완료를 덮어쓰거나, 미결 영수증 없이 코인을 지급할 수 없다.
function R.writeDecision(previous, data, settlement)
	local sameCampaign = type(previous) == "table" and previous.campaignId == data.campaignId
	local old = if sameCampaign then R.read(previous) else {}
	local new = R.read(data)
	local target = settlement and settlement.techId
	if settlement then
		if not R.ByTech[target] or (settlement.status ~= "paid" and settlement.status ~= "other") then return "stale" end
		local before, after = old[target], new[target]
		if not R.sameEvidence(before, after) or after.status ~= settlement.status then return "stale" end
		if before.status == after.status then return "replay" end
		if before.status ~= "pending" then return "stale" end
	end
	for techId, before in old do
		local after = new[techId]
		if not R.sameEvidence(before, after) or (techId ~= target and before.status ~= after.status) then return "stale" end
	end
	for techId, after in new do
		if not old[techId] and after.status ~= "pending" then return "stale" end
	end
	return "write"
end

function R.journal(state, ports, technologies)
	local out = {}
	for techId, row in R.read(state) do
		if row.status == "other" then continue end
		local tech = technologies and technologies[techId]
		local place = ports and ports[row.portId]
		if tech and place then
			table.insert(out, { name = tech.name, port = place.name, year = state.startYear + math.floor(row.day / 365),
				status = row.status, coins = if row.status == "paid" then R.ByTech[techId].coins else nil })
		end
	end
	table.sort(out, function(a, b)
		if a.year ~= b.year then return a.year < b.year end
		return a.name < b.name
	end)
	return out
end

return R
