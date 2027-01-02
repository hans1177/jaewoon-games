# Tactical hints sourced from Battle.step / apply_spell, not extra effects.
# Rows contain existing card IDs and brief Korean explanations.
extends RefCounted
const Cards = preload("res://scripts/cards.gd")

static func advice(id:String) -> Dictionary:
	if not Cards.CARDS.has(id):return {}
	var c:Array=Cards.CARDS[id]
	var owner:int=c[0]
	var role:String=c[3]
	if id=="cleanse":
		return {"heading":"상대 대비","rows":[["zombie","공격으로 생긴 독 제거"],["mist","6초 독 상태 제거"]]}
	if id=="fire":
		return {"heading":"발동 조건","note":"적 2명 이상일 때 발동\n첫 적 주변 4m 범위 피해"}
	if id=="mist":
		return {"heading":"상대 대비","rows":[["cleanse","상대가 사용하면 독 제거"]]}
	if id=="bless":
		return {"heading":"추천 연계","rows":[["shield","생존 아군에게 보호막"],["archer","생존 아군에게 보호막"]]}
	if id=="order":
		return {"heading":"추천 연계","rows":[["shield","생존 아군 3명 이상이면 강화"],["sword","생존 아군 3명 이상이면 강화"]]}
	if id=="revive" or role=="raise":
		return {"heading":"추천 연계","rows":[["bones","첫 사망 시 영혼 1개"],["bone_shield","영혼 2개로 1명 부활"]]}
	if owner==0:
		if role=="heal":
			return {"heading":"추천 연계","rows":[["shield","부상 아군 중 체력 비율 낮은 대상 치유"],["royal","사거리 6m 안의 부상 아군 치유"]]}
		if role=="tank":
			return {"heading":"추천 연계","rows":[["priest","사거리 안의 부상 아군 치유"],["bless","생존 아군의 보호막 강화"]]}
		if role=="command":
			return {"heading":"추천 연계","rows":[["archer","5m 이내 아군 공격력 15% 증가"],["sword","5m 이내 아군 공격력 15% 증가"]]}
		if role=="spear":
			return {"heading":"상대 대비","rows":[["knight","돌격 대상 우선 선택 · 피해 40% 증가"]]}
		return {"heading":"추천 연계","rows":[["standard","5m 이내 아군 공격력 15% 증가"],["order","생존 3명 이상 · 8초 공격력 20% 증가"]]}
	if owner==1 and int(c[4])>0:
		return {"heading":"추천 연계","rows":[["necromancer","영혼 2개로 쓰러진 아군 1명 부활"],["revive","영혼으로 쓰러진 언데드 최대 3명 부활"]]}
	return {}
