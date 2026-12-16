--!strict
-- Existing approved Journal: selected opened/completed text only, no quest state mutation.
export type SpeakerLine = {speaker: string, text: string}
export type Scene = {prose: {string}, lines: {SpeakerLine}, goal: string?}
type Entry = {opened: Scene, completed: Scene}

local entries: {[string]: Entry} = {}
local conflicts: {[string]: boolean} = {}
local function add(shard: any)
	for id, e in pairs(shard) do
		if type(id) == "string" and not conflicts[id] then
			if entries[id] then
				entries[id] = nil
				conflicts[id] = true
			elseif type(e) == "table" and type(e.opened) == "table" and type(e.completed) == "table" then
				entries[id] = e :: Entry
			end
		end
	end
end
add(require(script.Parent.ChapterOneQuestNarratives))
add(require(script.Parent.ChapterTwoQuestNarratives))
add(require(script.Parent.PortugalFisheryQuests).Narrative)
add(require(script.Parent.MareJournalMainChapter3Prose))
add(require(script.Parent.EastAsiaChapterNarrative))
add(require(script.Parent.EarlyCampaignWarNarratives))
add(require(script.Parent.EarlyRegionalQuestNarratives))
add(require(script.Parent.StockholmIronEpisode).Scenes)
add(require(script.Parent.RegionalScholarQuestNarratives))

add(require(script.Parent.RouenOrchardJournal).narrative)
add(require(script.Parent.ElminaGoldEpisode).narrative)

local Narrative = {}
function Narrative.forStage(questId: unknown, nodeId: unknown, status: unknown): Scene?
	if type(questId) ~= "string" or nodeId ~= questId then return nil end
	local e = entries[questId]
	if not e then return nil end
	if status == "done" then return e.completed end
	if status == "active" or status == "available" then return e.opened end
	return nil
end
return Narrative
