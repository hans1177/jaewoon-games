-- 퀘스트 원판(Quests.luau) → data/quests.json. 고도판은 지원하는 종류(deliver·visit·win·order_patrol)만 열고,
-- 나머지 종류는 원판에 그 시스템이 아직 없어서 '잠김(미이식)'으로만 보여 준다. 숫자·보상은 원판 그대로.
local Q = require("./Quests")
--@@ENC@@
local F = {"id","name","summary","kind","goodId","portId","amount","rewardCoins","rewardFame","rewardCareer","rewardXp",
	"after","afterAny","nation","afterPrologue","strand","story","result","problem","chapter","speaker","line","rewardPermit",
	"exploreSite","cardId","companionId","starterGiver","cardAcquisitionRegion","cardAcquisitionGoal","needChoice","needNewWorld","storyEventAfter","storyAfter","courtLetter","discoveryClue","techId","questIds","bossId"}
local out = {}
for _, q in Q.Quests do
	local r = {}
	for _, k in F do r[k] = q[k] end
	if r.courtLetter then r.courtLetter = true end
	if r.discoveryClue then r.discoveryClue = true end
	table.insert(out, r)
end
print("QUESTS " .. enc({ quests = out, followups = Q.Followups }))
