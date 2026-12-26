--!strict
-- Existing approved Journal: selected opened/completed text only, no quest state mutation.
export type SpeakerLine = {speaker: string, text: string}
export type Scene = {prose: {string}, lines: {SpeakerLine}, goal: string?, visual: {painting:string,caption:string,subject:string?}?}
local Early=require(script.Parent.EarlyQuestScenes)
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
add(require(script.Parent.PrologueQuestScenes))

local Narrative = {}
function Narrative.forStage(questId: unknown, nodeId: unknown, status: unknown): Scene?
	if type(questId) ~= "string" or nodeId ~= questId then return nil end
	local e = entries[questId]
	if not e then return nil end
	if status == "done" then return e.completed end
	if status == "active" or status == "available" then return e.opened end
	return nil
end
-- A second source is the existing exact quest writer's opening/ending (never generated fallback).
function Narrative.forQuest(quests: any, id: unknown, status: unknown): Scene?
	local structured=Narrative.forStage(id,id,status)
	if structured then return structured end
	if type(id)~="string" or (status~="done" and status~="active" and status~="available") then return nil end
	if type(quests.AuthoredStory)~="function" then return nil end
	local writer: (string, boolean) -> string? = quests.AuthoredStory
	local passage=writer(id :: string,status=="done")
	if type(passage)~="string" or passage=="" then return nil end
	return Early.quest(quests.ById[id],status=="done",passage) or {prose={passage},lines={}}
end
-- Presentation retains every authored paragraph/dialogue and identifies speakers; never mutates state.
function Narrative.presentation(scene: Scene?): ({string}, {string})
	local lines: {string}, speakers: {string} = {}, {}
	if not scene then return lines, speakers end
	for _, paragraph in scene.prose or {} do
		if type(paragraph) == "string" and paragraph ~= "" then
			table.insert(lines, paragraph)
			table.insert(speakers, "이야기")
		end
	end
	for _, line in scene.lines or {} do
		if type(line.text) == "string" and line.text ~= "" and type(line.speaker) == "string" then
			table.insert(lines, line.text)
			table.insert(speakers, line.speaker)
		end
	end
	return lines, speakers
end
return Narrative
