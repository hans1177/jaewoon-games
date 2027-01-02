# Tactical hints sourced from Battle.step / apply_spell, not extra effects.
# Rows contain existing card IDs and brief Korean explanations.
extends RefCounted
const Cards = preload("res://scripts/cards.gd")

const NEW := { # 새 특수카드: battle.gd 의 실제 조건과 같다
	"ironwall_formation":{"heading":"추천 연계","rows":[["shield","앞줄 2명 이상일 때 최대 4명 방어 강화"],["royal","앞줄 병과에 함께 적용"]]},
	"cavalry_charge":{"heading":"추천 연계","rows":[["cavalry","기병 최대 2기의 다음 공격 강화"],["leon","8초 안의 다음 공격 한 번"]]},
	"arrow_rain":{"heading":"상대 대비","rows":[["bone_archer","뒷줄 적 2명 이상이면 발동"],["necromancer","뒷줄 최대 4명에게 피해"]]},
	"bone_prison":{"heading":"상대 대비","rows":[["cavalry","돌격 병과 최대 2기 이동 묶음"],["cavalry_charge","재돌격 강화 해제"]]},
	"plague_spread":{"heading":"추천 연계","rows":[["zombie","감염된 적 곁으로 역병 확산"],["mist","먼저 독을 퍼뜨리면 잘 번짐"]]},
	"skeleton_legion":{"heading":"추천 연계","rows":[["soul","영혼 3개가 모여야 발동"],["bones","해골검병 3명 소환"]]},
	"earthquake":{"heading":"상대 대비","rows":[["ironwall_formation","뭉친 적을 흩고 진형 해제"]]},
	"silence":{"heading":"상대 대비","rows":[["necromancer","시전자 최대 2명 봉쇄"],["revive","대기 중인 주문 4초 지연"]]},
}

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
		return {"heading":"추천 연계","rows":[["shield","생존 아군 3명 이상이면 공격 속도 상승"],["sword","생존 아군 3명 이상이면 공격 속도 상승"]]}
	if NEW.has(id):return NEW[id]
	if id=="revive" or role=="raise":
		return {"heading":"추천 연계","rows":[["bones","첫 사망 시 영혼 1개"],["bone_shield","영혼 3개로 1명 부활"]]}
	if owner==0:
		if role=="heal":
			return {"heading":"추천 연계","rows":[["shield","부상 아군 중 체력 비율 낮은 대상 치유"],["royal","사거리 6m 안의 부상 아군 치유"]]}
		if role=="tank":
			return {"heading":"추천 연계","rows":[["priest","사거리 안의 부상 아군 치유"],["bless","생존 아군의 보호막 강화"]]}
		if role=="command":
			return {"heading":"추천 연계","rows":[["archer","5m 이내 아군 공격력 25% 증가"],["sword","5m 이내 아군 공격력 25% 증가"]]}
		if role=="spear":
			return {"heading":"상대 대비","rows":[["knight","돌격 대상 우선 선택 · 피해 40% 증가"]]}
		return {"heading":"추천 연계","rows":[["standard","5m 이내 아군 공격력 25% 증가"],["order","생존 3명 이상 · 10초 공격 속도 35% 증가"]]}
	if owner==1 and int(c[4])>0:
		return {"heading":"추천 연계","rows":[["necromancer","영혼 3개로 쓰러진 아군 1명 부활"],["revive","영혼으로 쓰러진 언데드 최대 3명 부활"]]}
	return {}
