--!strict
-- Political ideas and organizations describe institutions; they never apply a policy.
local Layers = {}

Layers.Ideologies = table.freeze({
	liberalism = "자유주의",
	conservatism = "보수주의",
	socialism = "사회주의",
	communism = "공산주의",
})
Layers.OrganizationExamples = table.freeze({
	liberal_party = "자유당",
	communist_party = "공산당",
})

local successionLabels: { [string]: string } = {
	hereditary = "세습",
	election = "기존 국가 선임",
	strongman = "유력자 승계",
	council = "평의회 선임",
}
table.freeze(successionLabels)

-- Only describes the existing AI rules. No ideology, office, party membership or
-- elected government is inferred from a country name, ruler, or succession rule.
function Layers.describe(regimeId: string, regimeName: string, npcSuccession: string)
	return {
		regimeId = regimeId,
		regimeName = regimeName,
		npcSuccession = successionLabels[npcSuccession] or "미정",
		playerElectionAvailable = false,
		partiesAvailable = false,
		enactedIdeology = nil :: string?,
	}
end

function Layers.summary(regimeId: string, regimeName: string, npcSuccession: string): string
	local politics = Layers.describe(regimeId, regimeName, npcSuccession)
	return string.format("통치자 승계: %s · 플레이어 선거 없음", politics.npcSuccession)
end

return Layers
