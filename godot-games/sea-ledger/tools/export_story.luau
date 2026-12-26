-- 이야기 자료(오프닝·빚 30일 사건·동료·항구 이야기·역사 사건·인물) → data/story.json. 글·값·조건은 원판 그대로.
local O = require("./OpeningDrama")
local H = require("./NationOpeningHistory")
local Sp = require("./Specialties")
local T = require("./CompanionTalk")
local Story = require("./Story")
local E = require("./HistoryEvents")
local People = require("./People")
local PT = require("./PeopleTalk")
local Sch = require("./Scholars")
local Cards = require("./KnowledgeCards")
local Regions = require("./Regions")
local Ports = require("./Ports")
--@@ENC@@
local nations, plan = {}, {}
for id in Ports.Nations do
	nations[id] = O.forNation(id)
	local days = {}
	for _, e in O.eventsFor(id) do table.insert(days, { id = e.id, day = e.day }) end
	plan[id] = days
end
local events = {}
for _, e in O.EVENTS do events[e.id] = e end
for _, v in O.VARIANTS do for _, e in v.list do events[e.id] = e end end
local wanted = {}
local function want(id) if id and Cards.ById[id] then wanted[id] = true end end
local story = {}
for _, e in Story.Events do
	-- 카드 경로·개인 저널·왕궁 서신 전용 장면은 그 시스템이 있어야 열린다(원판 blockReason)
	table.insert(story, { id = e.id, title = e.title, chapter = e.chapter, port = e.portId, art = e.art, npc = e.npc, lines = e.lines, choices = e.choices,
		minFame = e.minFame, minYear = e.minYear, requires = e.requires, requiresCards = e.requiresCards, nation = e.nation,
		special = (e.cardRouteChoice or e.journalOnly or e.id == "royal_1") and true or nil })
	for _, c in e.choices do want(c.effect.cardId) end
end
local hist = {}
for _, e in E.Events do
	table.insert(hist, { id = e.id, year = e.year, month = e.month, title = e.title, tag = e.tag, text = e.text, choices = e.choices, insight = e.insight, people = e.people })
	for _, c in e.choices do for _, id in c.cards or {} do want(id) end end
	for _, id in (e.insight and e.insight.cards) or {} do want(id) end
	if e.insight then want(e.insight.node) end
end
local Q = require("./Quests")
for _, q in Q.Quests do want(q.rewardCardId); want(q.cardId) end
local cards = {}
for id in wanted do
	local c = Cards.ById[id]
	cards[id] = { name = c.name, rarity = c.rarity, field = c.field, description = c.description, coins = c.reward.coins, fame = c.reward.fame, fromYear = c.fromYear }
end
local regions = {}
for id, p in Ports.Ports do regions[id] = Regions.of(p).id end
local people = {}
for _, p in People.Curated do
	table.insert(people, { id = p.id, name = p.name, born = p.born, died = p.died, cat = p.cat, bio = p.bio, legacy = p.legacy, via = p.via, line = PT.Lines[p.id], goods = People.Links[p.id] and People.Links[p.id].goods, disc = People.Links[p.id] and People.Links[p.id].disc, events = People.Links[p.id] and People.Links[p.id].events, ref = People.Links[p.id] and People.Links[p.id].goodsReference or nil })
end
local scholars = {}
for _, s in Sch.Scholars do scholars[s.id] = s.name end
local origin = {}
for n, c in Sp.OriginCompanionByNation do origin[n] = c.id end
print("STORY " .. enc({ opening = { nations = nations, plan = plan, events = events, news = O.News, stages = O.STAGES }, history1517 = H.By1517,
	companions = Sp.Companions, stations = Sp.Stations, seat = Sp.CompanionStation, origin = origin, recruit = Sp.CompanionRecruitment,
	talk = T.Talk, talkStories = T.Stories, talkChoices = T.Choices, story = story, history = hist, people = people, peopleTiers = People.Tiers, peopleCats = People.Cats,
	scholars = scholars, cards = cards, regions = regions }))
