--!strict
-- Authoring contract: each evidenceId is a real observation in canton_factories.
-- Engine wiring must consume the exact FieldReturn and selected branch, not counts or a UI click.
-- No direct reward grants, geographic travel, or mandatory battle are authored here.
local Case={
	id = "knowledge_canton_porcelain",
	nation = "china", port = "canton", site = "canton_factories",
	name = "광저우 · 그릇의 흰색을 훔친 사람",
	opening = "상관 거리의 자기는 진열대가 아니라 수리공 미운의 식탁에 놓여 있었다. 손님은 이 집엔 그런 그릇을 살 돈이 없다며 훔친 물건이라 했다. 미운은 그 말에 변명하지 않았다. 대신 바닥에 난 작은 발굽 자국 위로 빛이 갈 때까지 창을 열어 두었다.",
	first = {
		id = "kc_porcelain_form", evidenceId = "relic_ming_vase",
		title = "금이 가기 전에 맺힌 자국",
		cause = "겉의 무늬만으로는 누구 것인지 알 수 없어, 현장에서 명대 자기 기록과 손상 부위를 대조한다.",
		result = "굽 아래의 흔적은 앞면의 푸른 무늬보다 먼저 생겼다. 닮은 겉모양을 근거로 되찾겠다는 사람이 유일한 주인이라고 증명할 수 없게 된다.",
	},
	choice = {
		key = "kc_canton_vessel",
		scene = "미운은 숨겼다는 말을 부인하지 않았다. 다만 훔친 사람이 물건을 숨겼는지, 열어달라고 기다린 사람이 그릇을 여기 두었는지는 아무도 묻지 않았다고 했다.",
	},
	paths = {
		{
			key = "clay", id = "kc_porcelain_clay", evidenceId = "min_kaolin",
			title = "흰 흙을 나눠 가진 집들",
			nextAct = "같은 자리에서 쓰던 흰 흙의 표본을 실제 조사한다.",
			result = "같은 흰 흙이 여러 사람의 작업장으로 들어왔다는 비교 표를 만든다. 희귀한 흙을 썼다는 이유만으로 한 집의 그릇이라고 판정할 수 없다.",
			next = {
				id = "kc_porcelain_workshop_table", action = "local_record",
				title = "이 집의 새 식탁",
				endScene = "손님은 자기 그릇을 찾아가지 않았다. 미운이 망가진 정품이라고 생각한 그릇을 식탁에 늘어놓자, 이웃은 처음으로 손으로 만져볼 수 있게 되었다. 판정문은 범인을 적는 대신, 무엇이 주인의 증거가 될 수 없는지를 적는다.",
			},
		},
		{
			key = "box", id = "kc_porcelain_box", evidenceId = "relic_lacquer_box",
			title = "칠기 상자의 두 자리",
			nextAct = "상관 거리에서 칠기 상자의 틀과 그릇을 받친 자리를 실제 조사한다.",
			result = "상자에는 첫 그릇의 옆자리가 남아 있다. 수리공이 숨겨 둔 게 아니라, 깨진 쪽과 멀쩡한 쪽을 함께 보려는 사람이 둘을 이곳으로 보냈다.",
			next = {
				id = "kc_porcelain_cracked_pair", action = "local_record",
				title = "흠 있는 쌍",
				endScene = "미운은 깨진 그릇을 감추지 않고 온전한 것 옆에 놓았다. 의뢰인은 온전한 한 점만 돌려받으려던 주문을 거둔다. 다음에 자기가 만든 물건을 팔 때는 망가진 첫 견본까지 함께 남기기로 한다.",
			},
		},
	},
}
 
local function restore(saved: any, discovered: any): any
	local raw=type(saved)=="table" and saved[Case.id]
	if type(raw)~="table" or raw.first~=true or not discovered[Case.first.evidenceId] then return nil end
	local out: any={first=true}
	for _,path in Case.paths do
		if path.key==raw.branch and discovered[path.evidenceId] then
			out.branch=path.key
			out.closed=raw.closed==true or nil
			break
		end
	end
	return {[Case.id]=out}
end

return table.freeze({case=Case,restore=restore})
