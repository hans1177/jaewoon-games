--!strict
local W = require("./Shared/Weapons")
local J = require("./Shared/JobSkills")
local Sp = require("./Shared/Specialties")
local passed, failed = 0, 0
local function check(name: string, ok: boolean)
	if ok then
		passed += 1
	else
		failed += 1
		print("실패: " .. name)
	end
end
check("무기가 8종 이상", #W.List >= 8)
check("숙련 외형 단계는 기존 4·8단 경계", W.masteryVisualGrade(nil) == 1 and W.masteryVisualGrade(1) == 1
	and W.masteryVisualGrade(3) == 1 and W.masteryVisualGrade(4) == 2 and W.masteryVisualGrade(7) == 2
	and W.masteryVisualGrade(8) == 3 and W.masteryVisualGrade(10) == 3)
check("숙련 외형 범위 제한", W.masteryVisualGrade(-1) == 1 and W.masteryVisualGrade(99) == 3)
local ids: { [string]: boolean } = {}
local dup = false
for _, w in W.List do
	if ids[w.id] then dup = true end
	ids[w.id] = true
end
check("무기 id 중복 없음", not dup)
check("맨손·검·도끼·석궁·활·총 모두 있다", ids.fist and ids.sword and ids.axe and ids.crossbow and ids.bow and ids.gun)
check("원거리는 활·석궁·총", W.get("bow").ranged and W.get("crossbow").ranged and W.get("gun").ranged and not W.get("sword").ranged)
check("없는 id 는 맨손", W.get("nope").id == "fist")
-- [실물 모델] 이름 연결은 보존하되 Roblox 등록·권한 전에는 장착 로더에서 차단한다.
check("철퇴·석궁 전용 실제 모델 이름", W.get("mace").model == "weapon-mace" and W.get("crossbow").model == "weapon-crossbow")
check("기본 총은 임시 모형 대신 기존 등록 권총 외형만 사용", W.get("gun").model == "weapon-flintlock-pistol" and W.get("gun").model == W.get("flintlock_pistol").model)
-- [수석식 실물] 등록·권한 확인된 CC0 모델만 지역 무기에 연결한다. 나머지 총기의 임시 외형은 만들지 않는다.
check("수석식 장총·권총 실제 모델 연결", W.get("flintlock_musket").model == "weapon-flintlock-musket" and W.get("flintlock_pistol").model == "weapon-flintlock-pistol")
check("미등록 지역 총기는 모델 없음", W.get("matchlock_musket").model == nil and W.get("wheellock_pistol").model == nil)
-- [기본 호환] 기존 직업 무기는 모두 존재하고, 등록되지 않은 모델은 임의 참조하지 않는다.
local allOk = true
for catId in J.Categories do
	local w = W.allyWeapon(catId)
	if not w or not w.id or w.power <= 0 then allOk = false end
end
check("직업별 무기 데이터 유효", allOk)
check("성직자·의사는 다른 장비", W.allyWeapon("clergy").id ~= W.allyWeapon("doctor").id)
check("주인공 자유 무기 선택 유지", W.playerChoices() == W.List and ids.bow)
-- [전투 모션 설계 회귀] 실제 등록된 무기별 평타·강타·범위 액션과 원본 R15 단계가 모두 연결되는지 확인.
for _, id in { "fist", "sword", "dagger", "axe", "spear", "mace", "bow", "crossbow", "gun" } do
	local w = W.get(id)
	local style = W.actionDesign(w)
	check("평타·스킬 이름과 기존 무기 동작: " .. id,
		style ~= nil and type(style.basic) == "string" and type(style.heavyName) == "string"
		and type(style.sweepName) == "string" and style.heavyBeat >= 1 and style.heavyBeat <= 5
		and style.sweepBeat >= 1 and style.sweepBeat <= 5)
end
check("지역형 검·활·총의 원본 동작 분리",
	W.get("katana").motion == "KATANA" and W.get("hwando").motion == "SABRE"
	and W.get("japanese_yumi").motion == "LONGBOW" and W.get("matchlock_musket").motion == "RIFLE")
check("맨손 승룡·발차기와 철퇴·창 기술이 검과 다름",
	W.actionDesign(W.get("fist")).heavy ~= W.actionDesign(W.get("sword")).heavy
	and W.actionDesign(W.get("spear")).sweep ~= W.actionDesign(W.get("mace")).sweep)
-- [집안별 탐험 무기] 기존 시작 집안 10종 모두 실제 승인 모델 무기만 사용하고, 전투 능력치와 저장은 건드리지 않는다.
local originExpected = {
	farmer = "axe", noble = "sword", merchant = "dagger", sailor = "sword",
	soldier = "crossbow", scholar = "bow", cook = "dagger", doctor = "mace",
	craftsman = "mace", clergy = "fist",
}
check("집안 기본 무기 10종 모두 정의", #Sp.Origins == 10)
for _, origin in Sp.Origins do
	local choice = W.originWeapon(origin.id, 1517)
	check("집안별 시작 무기: " .. origin.name, choice.id == originExpected[origin.id]
		and (choice.id == "fist" or choice.model ~= nil))
end
check("군인 집안 1517년은 실물 석궁", W.originWeapon("soldier", 1517).id == "crossbow")
check("군인 집안 1680년 이후는 실물 수석총", W.originWeapon("soldier", 1680).id == "flintlock_musket")
check("기존 저장 출신 누락은 기본 검", W.originWeapon(nil, 1700).id == "sword")
check("지역형 무기 20종 이상", #W.Regional >= 20)
local allIds: { [string]: boolean } = {}
local variantOk = true
for _, w in W.List do allIds[w.id] = true end
for _, w in W.Regional do
	if allIds[w.id] or not w.motion or not w.region then variantOk = false end
	allIds[w.id] = true
end
check("지역형 무기 식별자 중복 없음", variantOk)
check("지팡이·방패 무기 없음", not allIds.staff and not allIds.shield)
check("지역형은 기본 피해·사거리 유지",
	W.get("japanese_yumi").power == W.get("bow").power
	and W.get("japanese_yumi").range == W.get("bow").range
	and W.get("matchlock_musket").power == W.get("gun").power
	and W.get("rapier").power == W.get("sword").power)
-- [출신 + 경력 + 시대] 같은 직업이라도 실존 무기 문화와 이력에 따라 다른 장비.
check("일본 무사 = 일본도", W.allyWeapon("warrior", { nation = "japan", job = "낭인 무사" }).id == "katana")
check("조선 수군 = 환도", W.allyWeapon("warrior", { nation = "korea", job = "판옥선 수군" }).id == "hwando")
check("무인 격투 경력 = 맨손", W.allyWeapon("warrior", { nation = "france", background = "권투 선수" }).id == "fist")
check("유럽 학자 = 레이피어", W.allyWeapon("scholar", { nation = "france", job = "학자" }).id == "rapier")
check("일본 탐험 학자 = 일본 화궁", W.allyWeapon("scholar", { nation = "japan", job = "지식 여행자" }).id == "japanese_yumi")
check("조선 탐험 학자 = 각궁", W.allyWeapon("scholar", { nation = "korea", background = "박물학 탐험" }).id == "korean_gakgung")
check("영국 야외 학자 = 장궁", W.allyWeapon("scholar", { nation = "england", background = "박물 탐험" }).id == "english_longbow")
check("오스만 상인 = 샴시르", W.allyWeapon("merchant", { nation = "ottoman", job = "대상 상인" }).id == "shamshir")
check("영국 해상 상인 = 선상도", W.allyWeapon("merchant", { nation = "england", job = "해상 상인" }).id == "cutlass")
check("오스만 호위 출신 상인 = 현지 권총", W.allyWeapon("merchant", { nation = "ottoman", background = "호위 경력", year = 1710 }).id == "ottoman_kubur")
check("결투 경력 상인 = 결투용 권총", W.allyWeapon("merchant", { nation = "france", background = "결투 경력의 퇴역 상인", year = 1740 }).id == "dueling_pistol")
check("일본 초기 포수 = 다네가시마", W.allyWeapon("gunner", { nation = "japan", job = "포수", year = 1570 }).id == "tanegashima")
check("유럽 초기 포수 = 화승총", W.allyWeapon("gunner", { nation = "england", job = "포수", year = 1570 }).id == "matchlock_musket")
check("유럽 후기 포수 = 수석총", W.allyWeapon("gunner", { nation = "england", job = "포수", year = 1740 }).id == "flintlock_musket")
check("성직자 무장 수도회 = 검", W.allyWeapon("clergy", { nation = "france", background = "무장 기사단" }).id == "sword")
check("일반 성직자 = 비무장", W.allyWeapon("clergy", { nation = "france", background = "일반 성직자" }).id == "fist")
check("전직 해군 의사 = 선상도", W.allyWeapon("doctor", { nation = "france", background = "해군 군의관" }).id == "cutlass")
check("순환: 마지막 다음은 처음", W.cycle(W.List[#W.List].id, 1).id == W.List[1].id)
check("순환: 처음 이전은 마지막", W.cycle(W.List[1].id, -1).id == W.List[#W.List].id)
check("빠른 무기는 동작이 짧다", W.swingDuration(W.get("dagger"), 1) < W.swingDuration(W.get("axe"), 1))
check("도끼가 맨손보다 세다", W.damage(W.get("axe"), 10) > W.damage(W.get("fist"), 10))
print(string.format("무기 테스트: 통과 %d, 실패 %d", passed, failed))
if failed > 0 then error("무기 테스트 실패") end
