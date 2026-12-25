class_name GoodIcon
## 상품 그림 고르기 — 원판 Game.client.luau tradeGoodVisual·tradeCaskKey 규칙 그대로(2026-12-26 오너 "술 종류 이미 자산에 있잖아").
## 술(맥주·청주·와인·럼)과 그 가공품·특산 브랜드는 원판처럼 상품 그림 대신 '닫힌 참나무 통' 원화(oak_cask_*)로 보인다.
## 특산(브랜드·숙성품, 또는 이 항구 특산)일 때는 같은 통의 고급판(_reserve)을 쓴다.

const CASK := {"beer": "oak_cask_barley", "sake": "oak_cask_rice", "wine": "oak_cask_grape", "rum": "oak_cask_cane",
	"p_aged_beer": "oak_cask_barley", "p_vintage_wine": "oak_cask_grape", "p_sake": "oak_cask_rice", "p_sugar_rum": "oak_cask_cane",
	"p_beer": "oak_cask_maize", "p_wine": "oak_cask_dried_fruit",
	"b_bordeaux_vintage_wine": "oak_cask_grape", "b_hamburg_aged_beer": "oak_cask_barley", "b_osaka_sake": "oak_cask_rice",
	"b_havana_sugar_rum": "oak_cask_cane", "b_bridgetown_sugar_rum": "oak_cask_cane", "b_lisbon_sugar_rum": "oak_cask_cane"}
const BRAND_RESERVE := {"b_bordeaux_vintage_wine": "oak_cask_grape_reserve", "b_hamburg_aged_beer": "oak_cask_barley_reserve",
	"b_osaka_sake": "oak_cask_rice_reserve", "b_havana_sugar_rum": "oak_cask_cane_reserve",
	"b_bridgetown_sugar_rum": "oak_cask_cane_rope_reserve", "b_lisbon_sugar_rum": "oak_cask_cane_handles_reserve"}
const SPECIAL := {"p_vintage_wine": true, "p_aged_beer": true}  # 원판 restrictedCaskBrands(브랜드는 b_ 로 판정)
const RUM_MARKET := {"havana": "oak_cask_cane_reserve", "bridgetown": "oak_cask_cane_rope_reserve", "lisbon": "oak_cask_cane_handles_reserve"}

static func _has(key: String) -> bool:
	return ResourceLoader.exists("res://assets/goods/%s.png" % key)

## local_special = 이 항구 특산품으로 보일 때
static func key_for(gid: String, pid: String, local_special: bool) -> String:
	if CASK.has(gid):
		var neutral: String = CASK[gid]
		if local_special or SPECIAL.has(gid) or gid.begins_with("b_"):
			var reserve: String = BRAND_RESERVE.get(gid, "")
			if reserve == "" and local_special and neutral == "oak_cask_cane":
				reserve = RUM_MARKET.get(pid, "")
			if reserve == "":
				reserve = neutral + "_reserve"
			if _has(reserve):
				return reserve
		return neutral if _has(neutral) else ""
	return gid if _has(gid) else ""

static func texture(gid: String, pid: String, local_special: bool) -> Texture2D:
	var k := key_for(gid, pid, local_special)
	return load("res://assets/goods/%s.png" % k) as Texture2D if k != "" else null
