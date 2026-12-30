-- 퀘스트 원판(Quests.luau) → data/quests.json. 고도판은 지원하는 종류(deliver·visit·win·order_patrol)만 열고,
-- 나머지 종류는 원판에 그 시스템이 아직 없어서 '잠김(미이식)'으로만 보여 준다. 숫자·보상은 원판 그대로.
local Q = require("./Quests")
local P = require("./Ports")
--@@ENC@@
local F = {"id","name","summary","kind","goodId","portId","amount","rewardCoins","rewardFame","rewardCareer","rewardXp",
	"after","afterAny","nation","afterPrologue","strand","story","result","problem","chapter","speaker","line","rewardPermit",
	"exploreSite","cardId","companionId","starterGiver","cardAcquisitionRegion","cardAcquisitionGoal","needChoice","needNewWorld","storyEventAfter","storyAfter","courtLetter","discoveryClue","techId","questIds","bossId","cause","guide","speakerRole","disc",
	"choices","choiceKey","minAffinity","fieldId","fieldBossRoom","rewardCardId","rewardGearId","leaderId","warId","regionId","chapterTitle","loreCardId","difficulty"}
local A = Q.CardAcquisition
local out = {}
for _, q in Q.Quests do
	local r = {}
	for _, k in F do r[k] = q[k] end
	if r.courtLetter then r.courtLetter = true end
	-- 원판 Quest 서비스 storyOf: Quests.Story(퀘스트, 물건 이름, 항구 이름) → 사연(hook)·결말(ending)
	local good = q.goodId and P.Goods[q.goodId]
	local port = q.portId and P.Ports[q.portId]
	local okS, hook, ending = pcall(Q.Story, q, good and good.name, port and port.name)
	if okS then r.hook = hook; r.ending = ending end
	-- 원판 CardAcquisition 판정: 현지 의뢰 여부·연결된 카드 기록 여부·준비 중·옛 의뢰
	r.portRequest = A.isPortRequest(q) or nil
	r.linked = A.isLinkedQuest(q) or nil
	r.paused = (q.cardAcquisitionPaused or q.cardAcquisitionLegacy) and true or nil
	r.join = A.CompanionJoinByQuest[q.id] and true or nil
	table.insert(out, r)
end
print("QUESTS " .. enc({ quests = out, followups = Q.Followups, newWorld = Q.NewWorldPorts }))
