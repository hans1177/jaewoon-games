--!strict
-- 학문 상세에 필요한 기존 결과만 읽는다. 보고·외교·도시 상태를 바꾸지 않는다.
local C = {}

type Discipline = { id: string, open: boolean, governanceReportReady: boolean? }
type Card = { id: string, name: string, found: boolean }
type Presentation = { disc: string, understood: number, jointScholar: string?, jointWait: number, techNext: number? }
type Institution = { id: string, facility: string }
type Port = { id: string, discBy: {Institution}? }
type Snapshot = {
	player: { portId: string }?,
	facilities: {string}?,
	village: { here: Port? }?,
	knowledge: { academy: { present: {Presentation}? }? }?,
	codex: { cards: {Card}? }?,
}
export type Line = { text: string, record: boolean? }

-- 발견된 기존 카드만 표시한다. 문화·정치 기록의 분류표이지 새 해금표가 아니다.
local RECORDS: {[string]: {string}} = {
	art = { "performance_commedia", "culture_festival_observation" },
	anthropology = { "culture_festival_observation", "performance_commedia" },
	political_science = { "institution_venetian_senate" },
	law = { "law_treaty_discovery", "institution_venetian_senate" },
	history = { "institution_venetian_senate", "culture_festival_observation", "org_hanseatic_league" },
	commerce = { "org_hanseatic_league" },
	economics = { "org_hanseatic_league" },
}

function C.lines(disc: Discipline, view: Snapshot): {Line}
	local lines: {Line} = {}
	if not disc.open then return lines end
	local port = view.village and view.village.here
	-- 현재 항구와 일치하는 발전 정보에서만 시설과 공동 발표를 표시한다.
	if not view.player or not port or port.id ~= view.player.portId then return lines end

	local academy = view.knowledge and view.knowledge.academy
	if view.facilities and table.find(view.facilities, "scholar") then
		for _, paper in (academy and academy.present) or {} do
			if paper.disc == disc.id and paper.jointScholar and paper.understood > 0 and paper.jointWait == 0 and paper.techNext then
				table.insert(lines, { text = "공동 발표로 이 항구의 연구 단계가 오르면 항구 발전에 반영돼요. 같은 나라의 다른 항구에도 일부 공유돼요." })
				break
			end
		end
		if disc.governanceReportReady then
			table.insert(lines, { text = "이 학문이 주학문인 발견을 서재에 보고하면 도시의 통치 연구가 쌓여요. 조약이나 외교 관계를 직접 바꾸지는 않아요." })
		end
	end

	for _, institution in port.discBy or {} do
		if institution.id == disc.id and institution.facility ~= "" then
			table.insert(lines, { text = "이 항구에서 열린 시설: " .. institution.facility })
			break
		end
	end

	local ids = RECORDS[disc.id]
	local cards = view.codex and view.codex.cards
	if ids and cards then
		for _, id in ids do
			local found = false
			for _, card in cards do
				if card.id == id and card.found then
					table.insert(lines, { text = "백과 기록: " .. card.name, record = true })
					found = true
					break
				end
			end
			if found then break end
		end
	end
	return lines
end

return C
