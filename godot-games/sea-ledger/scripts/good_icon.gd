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


# ---------- 3D 교역품(목록·회전판) / 큰 원화(팝업) — 2026-12-26 오너 "3D 교역품으로 대체, 상세는 원화 크게 팝업" ----------
static var _map3d := {}
# 도시 특산 술은 따로 만든 3D 가 없어서 같은 술통 모델을 쓴다(값·이름·규칙은 그대로)
const KIN := {"b_bordeaux_vintage_wine": "p_vintage_wine", "b_hamburg_aged_beer": "p_aged_beer", "b_osaka_sake": "p_sake",
	"b_havana_sugar_rum": "p_sugar_rum", "b_bridgetown_sugar_rum": "p_sugar_rum", "b_lisbon_sugar_rum": "p_sugar_rum"}

static func _kin(gid: String) -> String:
	return str(KIN.get(gid, gid)) if not ResourceLoader.exists("res://assets/goods3d_glb/%s.glb" % gid) else gid

## 목록 타일·흥정 회전판: 로블록스판 Cargo 3D 모델을 고도에서 찍은 그림(assets/goods3d, 짝은 data/goods3d.json). 없으면 2D 원화.
static func texture3d(gid: String, pid: String, local_special: bool) -> Texture2D:
	if _map3d.is_empty():
		var f := FileAccess.open("res://data/goods3d.json", FileAccess.READ)
		_map3d = JSON.parse_string(f.get_as_text()) if f else {"_": ""}
	# 교역품 3D 제작부(원판 원화 → TripoSR) 채택분이 있으면 그것 먼저(2026-12-26 오너 "원화 보고 재제작")
	var ai := "res://assets/goods3d_ai/%s.png" % _kin(gid)
	if ResourceLoader.exists(ai):
		return load(ai) as Texture2D
	var m := str(_map3d.get(gid, ""))
	var p := "res://assets/goods3d/%s.png" % m
	if m != "" and ResourceLoader.exists(p):
		return load(p) as Texture2D
	return texture(gid, pid, local_special)

## 팝업: 원판 512px 원화(빌드 때 assets/shared/goods_hd 로 동기화, 288px). 없으면 목록용 원화.
static func texture_hd(gid: String, pid: String, local_special: bool) -> Texture2D:
	var k := key_for(gid, pid, local_special)
	var p := "res://assets/shared/goods_hd/%s.png" % k
	if k != "" and ResourceLoader.exists(p):
		return load(p) as Texture2D
	return texture(gid, pid, local_special)


## 팝업 턴테이블용 3D 모델 경로(빌드 동기화 assets/shared/cargo). 없으면 "".
static func model_path(gid: String) -> String:
	if _map3d.is_empty():
		var f := FileAccess.open("res://data/goods3d.json", FileAccess.READ)
		_map3d = JSON.parse_string(f.get_as_text()) if f else {"_": ""}
	# 교역품 3D 제작부(TripoSR, 원화 기반)에서 채택해 넣은 모델이 있으면 그것 먼저
	var made := "res://assets/goods3d_glb/%s.glb" % _kin(gid)
	if ResourceLoader.exists(made):
		return made
	var m := str(_map3d.get(gid, ""))
	return "res://assets/shared/cargo/%s.glb" % m if m != "" else ""
