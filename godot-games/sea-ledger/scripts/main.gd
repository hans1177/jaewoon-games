extends Node3D
const WardrobeCapture = preload("res://scripts/wardrobe_capture_gate.gd")
const Explore = preload("res://scripts/explore.gd")
const Quests = preload("res://scripts/quests.gd")
const PortCity = preload("res://scripts/port_city.gd")
## 바다의 장부 S1 첫 장면: 바다·하늘·항구·배 조종·입항.
## 데이터는 로블록스판 Luau에서 뽑은 data/ports.json 을 읽는다(숫자를 여기서 고치지 않는다).

# 바다 v2: 큰 너울 → 잔물결 6겹(방향·가파름·파장). 셰이더와 배 부력이 같은 값을 쓴다.
const WAVES := [Vector4(1.0, 0.35, 0.10, 62.0), Vector4(0.7, 0.9, 0.09, 41.0), Vector4(-0.5, 1.0, 0.08, 27.0),
	Vector4(0.2, -1.0, 0.06, 17.0), Vector4(-0.9, -0.3, 0.05, 11.0), Vector4(0.6, -0.6, 0.04, 7.0)]
# S2: 두 항구 사이 왕복 교역(세계 지도·항로는 S3). 위치는 장면 좌표(m).
# S3: 3D 장면에는 지금 머무는 항구 하나만 둔다. 먼 바다 이동은 세계 지도(map_ui)에서 하루씩 진행한다.
const PORTS := [
	{"id": "home", "center": Vector3(0, 0, -260), "houses": ["amsterdam_house_2", "veracruz_house_merchant", "amsterdam_house_3", "veracruz_house_villa", "amsterdam_house_2", "veracruz_house_merchant"]},
]

var ports_data: Dictionary = {}
var ship: Node3D
var ship_speed := 0.0
var ship_heading := 0.0
var ship_length := 20.0
var ship_draft := 0.0
var lean := 0.0              # 키를 돌릴 때 기우는 정도(해전·직접 몰기)
var ship_beam := 8.0
var ocean_mat: ShaderMaterial
var local_environment: Environment
var local_sun: DirectionalLight3D
var local_weather_port := ""
var local_weather_day := -1
var local_weather_id := "clear"
var helm_weather_id := "clear"
var weather_visual: Node3D
var _weather_settings_t := 0.0
var _weather_reduced := false
var trail: Array = []        # 항적 점 [x, z, 생성 시각, 속도]
var trail_timer := 0.0
var bow_spray: CPUParticles3D
var helm_visual := false    # 직접 몰기 화면의 시각 효과만 활성화
var heave_vel := 0.0
var cam: Camera3D
var cam_yaw := 0.0
var hud_title: Label
var hud_panel: PanelContainer
var hud_val := {}
var hud_face: Array = []
var hud_prompt: Label
var port_center := Vector3(0, 0, -260)
var near_port := ""
var last_port := "lisbon"
var market: Control
var shot_market := false
var shot_ledger := false
var shot_map := false
var shot_grow := false
var shot_title := false
var shot_port := false
var shot_battle := false
var shot_choice := false
var shot_quest := false
var shot_quest_scene := ""
var shot_yard := false
var shot_foreign := false
var shot_permit := false
var shot_detail := false
var shot_haggle := ""
var shot_invest := false
var choice_ui: Control
var title_ui: Control
var wardrobe_router: Control
var map_ui: Control
var map_btn: Button
var ledger_ui: Control
var shot_path := ""
var shot_frames := 0
var docked := false
var touch: Control
var quality := "high"

func _ready() -> void:
	get_tree().node_added.connect(func(n): if n is ScrollContainer: load("res://scripts/flip.gd").on.call_deferred(n))   # 넘치는 창은 모두 쪽 넘기기로
	var wardrobe_shot := "--shot-ui=wardrobe" in OS.get_cmdline_user_args()
	if wardrobe_shot:
		var request := WardrobeCapture.inspect(OS.get_cmdline_user_args(), GameState.no_save, DisplayServer.get_name()!="headless")
		if request.has("reason"):
			_wardrobe_capture_refused(request.reason)
			return
		L.lang=request.lang
		L._apply_fonts()
		L.changed.emit()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_path = a.substr(7)
		if a.begins_with("--lang=") and not wardrobe_shot:
			L.set_lang(a.substr(7))
		if a == "--test-events":
			_smoke_events()
			return
		if a == "--test-race":
			load("res://scripts/race_test.gd").run()
			get_tree().quit()
			return
		if a == "--playtest":
			var bot = load("res://scripts/playtest_bot.gd").new()
			add_child(bot)
			var all_ok := true
			for nid in (OS.get_environment("NAT").split(",") if OS.get_environment("NAT") != "" else GameState.data.get("Nations", {}).keys()):
				var res: Dictionary = bot.run(str(nid))
				print("PLAYTEST " + JSON.stringify(res))
				all_ok = all_ok and GameState.quests_done.has("pr_%s_4" % nid)
			print("PLAYTEST_SUMMARY prologue_reachable=%s" % all_ok)
			get_tree().quit()
			return
		if a.begins_with("--port="):
			GameState.port_id = a.substr(7)  # 촬영·검사용: 다른 항구 3D 를 바로 본다
		if a == "--shot-invest":
			shot_invest = true
			shot_market = true
			GameState.new_game("portugal")
		if a.begins_with("--shot-haggle="):
			shot_haggle = a.substr(14)
			shot_market = true
		if a == "--shot-detail":
			shot_detail = true
			shot_market = true
		if a == "--shot-permit":
			shot_permit = true
			shot_market = true
			GameState.new_game("portugal")
		if a == "--shot-foreign":
			shot_foreign = true
			shot_market = true
			GameState.new_game("portugal")
		if a.begins_with("--shot-quest-scene="):
			shot_quest_scene = a.get_slice("=", 1)
			shot_quest = true
			shot_market = true
			GameState.new_game("portugal")
		if a == "--shot-quest":
			shot_quest = true
			shot_market = true
			GameState.new_game("portugal")
		if a == "--shot-yard":
			shot_yard = true
			shot_market = true
			GameState.new_game("portugal")
		if a == "--shot-choice":
			shot_choice = true
			GameState.new_game("portugal")
		if a == "--shot-battle":
			shot_battle = true
			GameState.new_game("portugal")
		if a == "--shot-port":
			shot_port = true
		if a == "--shot-title":
			shot_title = true
		if a == "--shot-grow":
			shot_grow = true
			shot_map = true
		if a == "--shot-map":
			shot_map = true
			GameState.new_game("portugal")
		if a == "--shot-ledger":
			shot_ledger = true
			GameState.new_game("portugal")
		if a == "--shot-market":
			shot_market = true
			GameState.new_game("portugal")  # 촬영은 늘 새 게임 상태로
	ports_data = _load_json("res://data/ports.json")
	_read_quality()   # 도시를 짓기 전에 정해야 폰용 가벼운 도시가 된다
	var material_style: Node = preload("res://scripts/mare_toon_materials.gd").new()
	material_style.name = "MareToonMaterials"
	add_child(material_style)
	load("res://scripts/quiet.gd").apply_art_style()  # style saved independently of resolution
	_build_environment()
	_build_ocean()
	_refresh_local_weather()
	_build_port(GameState.port_id)
	_build_ship()
	_build_camera()
	_build_hud()
	_build_title()
	_apply_quality()
	add_to_group("sea_graphics")
	_apply_sea_graphics()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot-explore="):   # 촬영: 탐험 지형(아직 게임 메뉴에는 연결 안 됨)
			_shot_explore(a.substr(15))
		if a.begins_with("--shot-ui="):   # 촬영: codex·codex_entry·flip·reward·explore·explore_tab
			_shot_ui(a.substr(10))
		if a.begins_with("--gallery="):   # 항구 화보·성능 측정(노트북 GPU)
			var g: Node = load("res://scripts/port_gallery.gd").new()
			g.out = a.substr(10)
			for b in OS.get_cmdline_user_args():
				if b.begins_with("--ports="):
					g.only = b.substr(8).split(",")
			if title_ui:
				title_ui.visible = false
			add_child(g)

# 시작 화면: 촬영 모드(시장·장부·지도)가 아니면 늘 먼저 띄운다.
## 휴대폰 뒤로 가기: 열린 창을 하나 닫는다. 닫을 것이 없으면 두 번 눌러 끝낸다
var _back_t := -9999
func _notification(w: int) -> void:
	if w != NOTIFICATION_WM_GO_BACK_REQUEST: return
	if is_instance_valid(graphics_panel): graphics_panel.queue_free()
	elif is_instance_valid(_look_room): _look_room.closed.emit()
	elif ledger_ui and ledger_ui.open and ledger_ui.is_visible_in_tree(): ledger_ui.set_open(false)
	elif map_ui and map_ui.visible and map_ui.voyage.is_empty(): map_ui.visible = false
	elif market and market.visible and market.go_back(): pass
	elif Time.get_ticks_msec() - _back_t < 2500:
		if not GameState.no_save and not (is_instance_valid(title_ui) and title_ui.visible): GameState.save_game()
		get_tree().quit()
	else:
		_back_t = Time.get_ticks_msec()
		var l := CanvasLayer.new()
		l.layer = 99
		add_child(l)
		var t2 := Label.new()
		t2.text = L.t("BACK_AGAIN")
		t2.add_theme_font_size_override("font_size", 22)
		t2.add_theme_color_override("font_outline_color", Color.BLACK)
		t2.add_theme_constant_override("outline_size", 8)
		l.add_child(t2)
		t2.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 30)
		get_tree().create_timer(2.4).timeout.connect(l.queue_free)

# 시작 화면: 촬영 모드
func _build_title() -> void:
	if shot_path != "" and not shot_title:
		if ledger_ui: ledger_ui.begin_session()
		return
	var tl := CanvasLayer.new()
	tl.layer = 20
	add_child(tl)
	title_ui = load("res://scripts/title_ui.gd").new()
	title_ui.wardrobe_router = wardrobe_router
	tl.add_child(title_ui)
	title_ui.started.connect(func():
		if ledger_ui: ledger_ui.begin_session()
		_set_captain_hud_portrait(wardrobe_router.active_portrait_or(load("res://scripts/faces.gd").hero()) if is_instance_valid(wardrobe_router) else load("res://scripts/faces.gd").hero())
		_snap_captain()
		near_port = GameState.port_id
		_build_port(GameState.port_id)   # 고른 나라의 항구에서 시작
		_refresh_local_weather()
		if market: market.refresh())

# 빠른 검사: 항해 사건 33종 효과를 양 끝 값으로 한 번씩 적용해 값이 망가지지 않는지(빌드 서버에서도 실행)
func _smoke_events() -> void:
	GameState.new_game("portugal")
	var ok := 0
	var bad := 0
	for e in Voyage.EVENT_WEIGHTS:
		for amt in [0.1, 50.0]:
			GameState.apply_voyage_event({"kind": e[0], "amount": amt}, Combat.lcg(7))
			if GameState.hull < 1 or GameState.crew < 1 or GameState.supplies < 0 or GameState.morale < 0 or GameState.morale > 100 or GameState.coins < 0:
				bad += 1
				printerr("SMOKE_BAD ", e[0])
			else:
				ok += 1
	var got: Array = []
	if not GameState.grant_card("zoo_orca", "voyage", got) or GameState.grant_card("zoo_orca", "voyage", got):
		bad += 1  # 처음엔 등록되고 두 번째는 막혀야 한다
		printerr("SMOKE_BAD card")
	GameState.new_game("portugal")
	GameState.hull = 10
	GameState.crew = 5
	GameState.supplies = 0
	var r1: Array = GameState.repair()
	var r2: Array = GameState.resupply("both")
	if r1[0] != "SVC_REPAIR_OK" or GameState.hull <= 10 or GameState.crew <= 5 or GameState.supplies <= 0 or GameState.coins < 0:
		bad += 1
		printerr("SMOKE_BAD services ", r1, " ", r2)
	var dep: Array = []
	GameState.voyage_depart(20, 999, dep)
	GameState.voyage_scurvy(20, "storm", dep)
	# 조선소: 리스본에서 플루트선 = 1800 - floor(0*0.5), 원판 BuyShip
	GameState.new_game("portugal")
	GameState.coins = 3000
	var by: Array = GameState.buy_ship("fluyt")
	if by[0] == "SHIP_BOUGHT" and GameState.coins == 1200 and GameState.ship_id == "fluyt" and GameState.hull == 120:
		ok += 1
	else:
		bad += 1
		print("BAD buy_ship ", by, " coins=", GameState.coins)
	# 항만청 면허: 리스본, 명성 30·돈 300 → 연안 면허(원판 BuyLicense)
	GameState.new_game("portugal")
	GameState.fame = 29
	var l0: Array = GameState.buy_license()
	GameState.fame = 30
	GameState.coins = 300
	var l1: Array = GameState.buy_license()
	if l0[0] == "LIC_FAME" and l1[0] == "LIC_GOT" and GameState.license == 1 and GameState.coins == 0:
		ok += 1
	else:
		bad += 1
		print("BAD license ", l0, l1)
	# 왕궁 알현: 리스본, 명성 49 거절 → 50이면 기사 +300, 판매가는 0.5% 비율만큼(원판 Audience·titleBonus)
	GameState.new_game("portugal")
	GameState.fame = 49
	var a0: Array = GameState.audience()
	GameState.fame = 50
	var c0: int = GameState.coins
	var sp0: int = GameState.sell_price("lisbon", "spice")
	var a1: Array = GameState.audience()
	var sp1: int = GameState.sell_price("lisbon", "spice")
	if a0[0] == "AUD_NEED" and a1[0] == "AUD_GOT" and GameState.title == 1 and GameState.coins == c0 + 300 and sp1 >= sp0:
		ok += 1
	else:
		bad += 1
		print("BAD audience ", a0, a1, " ", sp0, "->", sp1)
	# 항구 투자: 리스본 300+300 → 600 = 교역 거점(500), 명성 +6, 선원 단가 floor(8*0.95)=7, 작위는 투자 300으로도(원판 Invest·cost·courtTitle)
	GameState.new_game("portugal")
	GameState.coins = 1000
	var f0: int = GameState.fame
	GameState.invest(300)
	var iv: Array = GameState.invest(300)
	var bad_amt: Array = GameState.invest(500)
	var aud: Array = GameState.audience()
	if GameState.harbor_level("lisbon") == 2 and GameState.fame == f0 + 6 and GameState.svc_cost(8) == 7 and bad_amt[0][0] == "INV_BAD" and iv.size() == 3 and aud[0] == "AUD_GOT":
		ok += 1
	else:
		bad += 1
		print("BAD invest lv=", GameState.harbor_level("lisbon"), " ", iv, bad_amt, aud)
	# 항구 자연 성장·세금: 리스본 1000 투자 상태로 100일 만에 재입항 → 1517 활력 1.43×파동 ≥0.5 라 성장, 세금 = floor(누적*0.0006*100)
	GameState.new_game("portugal")
	GameState.harbor = {"lisbon": 1000}
	GameState.harbor_seen = {"lisbon": 0}
	GameState._grow_port = "london"
	GameState.port_id = "lisbon"
	GameState.day = 100
	var hc0: int = GameState.coins
	var hm: Array = GameState.harbor_grow()
	var hm2: Array = GameState.harbor_grow()  # 같은 항구에선 다시 안 돎
	var hv: int = int(GameState.harbor.lisbon)
	var keys := hm.map(func(x): return x[0])
	if hv > 1000 and keys.has("HG_GROW") and keys.has("HG_TAX") and GameState.coins == hc0 + int(floor(hv * 0.0006 * 100)) and hm2.is_empty():
		ok += 1
	else:
		bad += 1
		print("BAD harbor_grow ", hm, " inv=", hv, " coins=", GameState.coins - hc0)
	# 우호도·관세·특산품: 포르투갈로 런던(외국) 특산은 잠김 → 판매 관세 5%, 매출/150 만큼 우호도 → 25 되면 열림(원판 Trade)
	GameState.new_game("portugal")
	var lgood := ""
	for g in GameState.port("london").get("produces", []):
		if GameState.data.Goods.has(g):
			lgood = g
			break
	var locked0 := not GameState.buy_lock("london", lgood).is_empty()
	var home_ok := GameState.buy_lock("lisbon", "salt").is_empty()
	GameState.cargo = {"pepper": 10}
	GameState.basis = {"pepper": 1.0}
	var cb: int = GameState.coins
	GameState.sell("london", "pepper", 10)
	var t1: int = GameState.last_tariff
	var rp1: float = GameState.rep_of("london")
	GameState.rep["england"] = 25.0
	var open1 := GameState.buy_lock("london", lgood).is_empty()
	if locked0 and home_ok and t1 > 0 and rp1 > 0.0 and open1 and GameState.coins > cb:
		ok += 1
	else:
		bad += 1
		print("BAD rep_tariff ", lgood, " ", locked0, home_ok, " t=", t1, " r=", rp1, " ", open1, " ", GameState.port("london").get("country"))
	# 길드 허가증: 리스본 명품은 본국이어도 허가증 필요 → 수요품 6개 납품 → 보상 200·명성 8·허가증, 명품은 허가증+(우호도 50 또는 투자 3단계)
	GameState.new_game("portugal")
	var pq: Dictionary = GameState.permit_quest("lisbon")
	var prem := GameState.premium_of("lisbon")
	var pl0 := not GameState.buy_lock("lisbon", prem).is_empty()
	GameState.cargo = {str(pq.goodId): 6}
	var pc0: int = GameState.coins
	var pf0: int = GameState.fame
	var ti: Array = GameState.permit_turn_in()
	var cl: Array = GameState.permit_claim()
	var pl1 := not GameState.buy_lock("lisbon", prem).is_empty()  # 허가증만으론 아직(우호도·투자 조건)
	GameState.harbor = {"lisbon": 2000}
	var pl2 := GameState.buy_lock("lisbon", prem).is_empty()
	var pepper_ok := GameState.buy_lock("lisbon", "pepper").is_empty()  # 튜토리얼 후추
	if pl0 and ti[0] == "PQ_DELIVERED" and cl[0] == "PQ_DONE" and GameState.coins == pc0 + 200 and GameState.fame == pf0 + 8 and pl1 and pl2 and pepper_ok:
		ok += 1
	else:
		bad += 1
		print("BAD permit ", prem, " ", pl0, ti, cl, pl1, pl2, pepper_ok)
	# 경력: 이익 판매 → 교역 경험치 floor(이익/8)+1, 교역 Lv2(60) 넘으면 판매 비율 +0.5%, 전투 승리 경험치(원판 Careers·gainXp)
	GameState.new_game("portugal")
	GameState.cargo = {"pepper": 10}
	GameState.basis = {"pepper": 1.0}
	var sr0: float = GameState.sell_rate("lisbon") if GameState.has_method("sell_rate") else 0.0
	GameState.sell("lisbon", "pepper", 10)
	var txp: int = int(GameState.careers.trade.xp) + (Careers.xp_for_next(1) if int(GameState.careers.trade.level) >= 2 else 0)
	var bmsg: Array = GameState.battle_settle({"winner": "a", "reason": "sunk", "a": {"hull": 80, "crew": 18}}, 1)
	if txp > 0 and int(GameState.careers.battle.xp) == 55 and Careers.sell_bonus(int(GameState.careers.trade.level)) >= 0.0:
		ok += 1
	else:
		bad += 1
		print("BAD careers ", GameState.careers, bmsg, sr0)
	# 치안: 리스본(유럽 70) 순찰 200 → 82, 10일 쿨, 하루 0.5씩 70으로, 판매 보너스 (v-50)*0.0004, 첫 작위는 순찰로도(원판 Order·courtMerit)
	GameState.new_game("portugal")
	GameState.coins = 1000
	var o0: float = GameState.order_current("lisbon")
	var op: Array = GameState.order_patrol()
	var op2: Array = GameState.order_patrol()
	var o1: float = GameState.order_current("lisbon")
	GameState.day += 4
	var o2: float = GameState.order_current("lisbon")
	var oa: Array = GameState.audience()
	if is_equal_approx(o0, 70.0) and op[0] == "ORDER_DONE" and op2[0] == "ORDER_COOLDOWN" and is_equal_approx(o1, 82.0) and is_equal_approx(o2, 80.0) and oa[0] == "AUD_GOT" and is_equal_approx(GameState.order_sell_bonus("lisbon"), 30.0 * 0.0004):
		ok += 1
	else:
		bad += 1
		print("BAD order ", o0, op, op2, o1, " ", o2, oa)
	# 흥정: 리스본 후추 한 번만, 12% 성공 → 다음 구매 합계 floor(합*0.88), 한 번 쓰면 사라짐(원판 HagglePlay·Buy deal)
	GameState.new_game("portugal")
	GameState.coins = 5000
	var hgs1 := GameState.haggle_start("pepper")
	var hgs2 := GameState.haggle_start("pepper")
	GameState.haggle_finish("pepper", 12)
	var hgp: int = GameState.buy_price("lisbon", "pepper")
	var hgc0: int = GameState.coins
	GameState.buy("lisbon", "pepper", 1)
	var hgpaid: int = hgc0 - GameState.coins
	var hgp2: int = GameState.buy_price("lisbon", "pepper")
	var hgc1: int = GameState.coins
	GameState.buy("lisbon", "pepper", 1)
	var hgpaid2: int = hgc1 - GameState.coins
	if hgs1 and not hgs2 and hgpaid == maxi(1, int(floor(hgp * 0.88))) and hgpaid2 == hgp2 and GameState.haggle_deal_pct("pepper") == 0 and TradeMath.reel_grade(3.0) == 12 and TradeMath.reel_grade(1.0) == 0:
		ok += 1
	else:
		bad += 1
		print("BAD haggle ", hgs1, hgs2, " ", hgp, " ", hgpaid, " ", hgpaid2)
	# 퀘스트: 포르투갈 서막 1장(포르투 소금 6 납품) → 2장 열림, 다른 나라 서막·미이식 종류는 안 보임(원판 visible·TurnIn·payout)
	GameState.new_game("portugal")
	var qz := Quests.by_id("pr_portugal_1")
	var qv0 := GameState.quest_visible(Quests.by_id("pr_portugal_2"))
	var qe := GameState.quest_visible(Quests.by_id("pr_england_1"))
	var qu := GameState.quest_visible(Quests.by_id("pr_portugal_4"))
	GameState.port_id = "lisbon"
	var qt0: Array = GameState.quest_turn_in("pr_portugal_1")
	GameState.port_id = "porto"
	GameState.cargo = {"salt": 4}
	var qt1: Array = GameState.quest_turn_in("pr_portugal_1")
	var qc0: Array = GameState.quest_claim("pr_portugal_1")
	GameState.cargo = {"salt": 9}
	var qt2: Array = GameState.quest_turn_in("pr_portugal_1")
	var qcoins := GameState.coins
	var qc1: Array = GameState.quest_claim("pr_portugal_1")
	if qv0 == "Q_NEED_AFTER" and qe == "Q_NEED_NATION" and qu == "Q_NEED_AFTER" and qt0[0] == "Q_NEED_PORT" and qt1[0] == "Q_DELIVERED" and qc0[0] == "Q_NOT_YET" and int(qt2[1].n) == 2 and int(GameState.cargo.get("salt", 0)) == 7 and qc1[0][0] == "Q_DONE_MSG" and GameState.coins == qcoins + int(qz.rewardCoins) and GameState.quest_visible(Quests.by_id("pr_portugal_2")) == "":
		ok += 1
	else:
		bad += 1
		print("BAD quest ", qv0, qe, qu, qt0, qt1, qc0, qt2, qc1)
	# 지식 보고: 처음부터 열린 천문학의 선행 없는 지식 3장 발견(지금 고도판 항해 발견은 지리·동물·신화뿐이라 그 학문들은 원판대로 닫혀 있음) → 서재 보고 → 이해 3·명성=등급표·돈=명성×8, 서막 4장(understand 3) 완수 가능(원판 ReportKnowledge·status)
	GameState.new_game("portugal")
	var kmy: Array = []
	for kn in GameState.Knowledge.data().nodes:
		if str(kn.disc) == "astronomy" and (kn.needs as Array).is_empty() and GameState.Knowledge.discipline_open({}, "astronomy") and kmy.size() < 3:
			kmy.append(str(kn.id))
	for kid in kmy:
		GameState.discovered[kid] = true
	var kf0 := GameState.fame
	var kc0 := GameState.coins
	var kr: Array = GameState.report_knowledge()
	var kexp := 0
	for kid in kmy:
		kexp += int(GameState.Knowledge.data().fame.get(str(GameState.Knowledge.data().rarity.get(kid, "Common")), 3))
	var kq := Quests.by_id("pr_portugal_4")
	if kmy.size() == 3 and kr[0][0] == "KN_HEAD" and GameState.Knowledge.understood_count(GameState.reported) == 3 and GameState.fame - kf0 == kexp and GameState.coins - kc0 == kexp * 8 and GameState.quest_progress(kq) >= 3 and GameState.report_knowledge()[0][0] == "KN_NONE":
		ok += 1
	else:
		bad += 1
		print("BAD knowledge ", kmy, kr, GameState.fame - kf0, kexp)
	for part in [_smoke_story(), _smoke_life(), _smoke_naval()]:
		ok += part[0]
		bad += part[1]
	print("SMOKE_EVENTS ok=%d bad=%d depart_msgs=%d crew=%d morale=%d" % [ok, bad, dep.size(), GameState.crew, GameState.morale])
	GameState.new_game("portugal")
	get_tree().quit(1 if bad > 0 else 0)

# 이야기 엔진 검사: 원판 규칙(빚·단계 보상·동료 자리·호감·항구 이야기·역사 사건·갈래)이 그대로 도는지
func _smoke_story() -> Array:
	var G = GameState
	var S = G.Saga
	var r := [0, 0]
	var check := func(name: String, good: bool, info: Variant = "") -> void:
		if good: r[0] += 1
		else:
			r[1] += 1
			print("BAD story ", name, " ", info)
	for nid in G.data.Nations:   # 열다섯 나라 모두: 오프닝·동료·날짜 사건 10개·길잡이가 비지 않음
		G.new_game(nid)
		S.drama_start("who")
		var j: Array = S.recruit(str(S.data().origin[nid]))
		G.day = 28
		S.settle()
		var g: Dictionary = S.guide()
		check.call("nation " + nid, j[0] == "CR_JOIN" and int(S.drama().debt) == 3000 and S.drama().pending.size() == 10 and int(S.drama().clues) >= 2 and str(g.get("text", "")) != "", [j, S.drama(), g])
	G.new_game("portugal")
	S.drama_start("repay")
	check.call("prologue waits for debt", G.quest_visible(Quests.by_id("pr_portugal_1")) == "Q_NEED_DEBT")
	check.call("debt port and coins", S.pay_block()[0] == "DR_PAY_COIN")
	S.drama()["first_profit"] = 5
	var c0: int = G.coins
	S.settle()
	S.settle()
	check.call("stage reward once", G.coins == c0 + 150, G.coins - c0)
	G.coins = 3100
	var paid: Array = S.pay()
	check.call("pay", paid[0] == "DR_PAID" and G.coins == 100 and G.quest_visible(Quests.by_id("pr_portugal_1")) == "", paid)
	S.recruit("n_portugal")
	check.call("seat match speed", absf(S.speed_mult() - (1.0 + 0.05 * 1.2)) < 1e-6, S.speed_mult())
	S.seat("n_portugal", "gunner")
	check.call("seat mismatch speed", absf(S.speed_mult() - (1.0 + 0.05 * 0.6)) < 1e-6, S.speed_mult())
	S.talk("n_portugal", func(): return 0.0)
	S.talk("n_portugal", func(): return 0.0)
	check.call("talk once a day", S.affinity("n_portugal") == 2)
	# 항구 이야기: 런던 엘리너의 사연 → 한 번만, 돈·명성은 원판 값
	G.port_id = "london"
	G.fame = 10
	var e: Dictionary = S.event("h_england_1")
	var m: Dictionary = S.story_choose("h_england_1", 0)
	check.call("story", S.story_block(e) == "seen" and m.ok and G.fame == 14 and not S.story_choose("h_england_1", 0).ok, m)
	# 역사 사건: 1517년 10월(270일째)에 닥침, 명성 25·두카트 -200, 한 번만
	G.day = 269
	G.saga.auto_port = ""
	var h0: String = S.hist_tick()
	G.day = 270
	G.coins = 500
	var h1: String = S.hist_tick()
	var f0: int = G.fame
	var hr: Dictionary = S.hist_choose(0, func(): return 0.0)
	check.call("history", h0 == "" and h1 == "reformation_95" and hr.ok and G.coins == 300 and G.fame == f0 + 25 and G.saga.history.seen.has("reformation_95"), [h0, h1, hr])
	# 서막을 마치면 본편이 열린다
	var before: int = G.quest_board().size()
	for i in 4:
		G.quests_done["pr_portugal_%d" % (i + 1)] = true
	var after: int = G.quest_board().size()
	check.call("chapters open", after > before + 20, [before, after])
	# 갈래: 고르면 완수, 두 번 고를 수 없음
	var cq: Dictionary = {}
	var LR = load("res://scripts/land_rules.gd")
	var lp: Dictionary = LR.new_player()
	var l3 := [LR.try_move(lp, "rush", 0.0)[1], LR.try_move(lp, "rush", 0.3)[1], LR.try_move(lp, "rush", 0.6)[1], LR.try_move(lp, "rush", 0.9)[1]]
	lp.parry_at = 1.0
	var lh1: Array = LR.take_hit(lp, 20.0, 1.2)
	lp.guard = true
	var lh2: Array = LR.take_hit(lp, 20.0, 2.0)
	LR.try_move(lp, "dodge", 3.0)
	var lh3: Array = LR.take_hit(lp, 20.0, 3.3)
	var le: Dictionary = LR.new_enemy("shield")
	var ld: Array = LR.damage(le, 1.0, {"blocked": true})
	var lb: Dictionary = LR.new_enemy("boss")
	lb.hp = lb.max * 0.3
	# 바다 전설(원판 Boss.luau): 조건 → 수기 → 항적 → 결전 → 정산·다시 만나는 날수
	var LG = GameState.Legends
	var keep: Dictionary = GameState.saga.legends
	var was := [GameState.port_id, GameState.day, int(GameState.careers.battle.level), GameState.hull, GameState.coins, GameState.fame, GameState.crew, GameState.battles_won]
	GameState.saga.legends = {}
	GameState.port_id = "porto"
	GameState.hull = int(GameState.ship_def().hull)
	GameState.careers.battle.level = 7
	var g1: bool = LG.can_read("leviathan") and LG.read("leviathan")[0] == "LG_CLUE" and LG.follow_block("leviathan")[0] == "LG_NEED_CLUE"
	var gm: Array = []
	LG.arrive("porto", "lisbon", gm)
	GameState.port_id = "lisbon"
	var g2: bool = gm.size() == 1 and LG.follow_block("leviathan")[0] == "LG_LEVEL"
	GameState.careers.battle.level = 8
	var gd: int = GameState.day
	var g3: bool = LG.follow_block("leviathan").is_empty() and LG.begin("leviathan", false) and GameState.day == gd + 2
	var gc: int = GameState.coins
	LG.settle("leviathan", {"winner": "a", "reason": "sunk", "a": {"hull": 80, "crew": 18}})
	var g4: bool = GameState.coins >= gc + 1500 and LG.stage("leviathan") == "complete" and LG.follow_block("leviathan")[0] == "LG_WAIT" and LG.phase(0.7) == 2 and LG.phase(0.71) == 1 and LG.phase(0.15) == 4
	check.call("sea_legends", g1 and g2 and g3 and g4)
	GameState.saga.legends = keep
	GameState.port_id = was[0]
	GameState.day = was[1]
	GameState.careers.battle.level = was[2]
	GameState.hull = was[3]
	GameState.coins = was[4]
	GameState.fame = was[5]
	GameState.crew = was[6]
	GameState.battles_won = was[7]
	check.call("land_rules", l3 == [1.0, 1.0, 1.6, 1.0] and lh1 == [0, true] and lh2 == [6, false] and lh3 == [0, false] and is_equal_approx(lp.stamina, 90.0) and LR.enemy_hp("grunt") == 94 and LR.enemy_hp("boss") == 1980 and ld[0] == 3 and LR.boss_grow(lb).size() == 3 and LR.phase(lb) == 3 and LR.category("해군 포수") == "gunner", [l3, lh1, lh2, lh3, ld])
	var CLk = load("res://scripts/captain_look.gd")
	var lk0: Dictionary = load("res://scripts/human.gd").for_nation("korea")
	lk0.dye["hose"] = Color(0.2, 0.3, 0.4)
	var lk1: Dictionary = CLk.clean(JSON.parse_string(JSON.stringify(CLk.pack(lk0))))
	var lk2: Dictionary = CLk.clean({"sex": "../x", "arms": "nuke", "morph": {"jaw": 99}, "height": 9.0, "dye": {"hose": "red"}, "acc": [1, "zzz"], "hair": 3})
	check.call("captain_look", lk1.hair == lk0.hair and lk1.outfit == lk0.outfit and lk1.dye.hose.is_equal_approx(Color(0.2, 0.3, 0.4)) and lk2.sex == "m" and lk2.arms == "" and lk2.morph.jaw == 1.0 and lk2.height <= 1.14 and lk2.dye.is_empty() and lk2.acc.is_empty() and CLk.clean([]).is_empty(), lk2)
	for q in Quests.all():
		if str(q.kind) == "choice" and Quests.unported(q) == "" and q.get("after") == null:
			if q.get("portId") != null: G.port_id = str(q.portId)
			if G.quest_visible(q) == "":
				cq = q
				break
	if not cq.is_empty():
		var c1: Array = G.quest_choose(str(cq.id), 0)
		check.call("choice", c1[0] == "Q_CHOSEN" and G.quest_progress(cq) == 1 and G.quest_choose(str(cq.id), 1)[0] == "Q_CANT", c1)
	# 저장 왕복과 옛 저장
	var js: Variant = JSON.parse_string(JSON.stringify(G.saga))
	var back: Dictionary = S.restore(js)
	check.call("save roundtrip", back.companions == ["n_portugal"] and int(back.drama.debt) == 3000 and back.history.seen.has("reformation_95"), back)
	check.call("old save", S.restore(null).companions.is_empty() and S.restore({"companions": ["없는사람"], "history": 3}).companions.is_empty())
	return r


# 직접 조종 해전 검사: 주사위를 0.5 로 묶고 다 맞히면 원판 자동 해전과 한 칸도 다르지 않아야 한다
func _smoke_naval() -> Array:
	var r := [0, 0]
	var check := func(name: String, good: bool, info: Variant = "") -> void:
		if good: r[0] += 1
		else:
			r[1] += 1
			print("BAD naval ", name, " ", info)
	var half := func() -> float: return 0.5
	var me: Dictionary = GameState.player_fighter()
	me.hull = me.maxHull
	me.crew = me.maxCrew
	var foe: Dictionary = Combat.pirate(3, half)
	var auto: Dictionary = Combat.run(me, foe, half)
	var n = load("res://scripts/naval_rules.gd").new()
	n.setup(me, foe, half, 3)
	var out: Array = []
	for i in Combat.RANGED_ROUNDS:   # 원판과 같은 차례: 나 → 적
		for w in [[n.a, n.b], [n.b, n.a]]:
			var v: Dictionary = n.volley(w[0], w[1], _peek(n, w[0]), 0.5)
			for k in 4:
				n.hit(w[1], v, 4)
			w[1].f.hull = roundf(w[1].f.hull * 1000.0) / 1000.0
			w[1].f.crew = roundf(w[1].f.crew * 1000.0) / 1000.0
		out = n.down()
		if not out.is_empty(): break
	if out.is_empty(): out = n.before_board()
	while out.is_empty():
		n.board_round(_peek(n, n.a, "boarding"), 0.5)
		out = n.board_over()
	check.call("same as original", out[0] == auto.winner and out[1] == auto.reason and absf(float(n.a.f.hull) - float(auto.a.hull)) < 0.01 and absf(float(n.b.f.crew) - float(auto.b.crew)) < 0.01, [out, auto.winner, auto.reason, n.a.f.hull, auto.a.hull, n.b.f.crew, auto.b.crew])
	n.setup(me, foe, half, 3)
	var v2: Dictionary = n.volley(n.a, n.b, "", 1.0)
	check.call("miss does nothing", float(n.b.f.hull) == float(foe.hull))
	n.hit(n.b, v2, 10)
	check.call("one ball of ten", absf(float(foe.hull) - float(n.b.f.hull) - float(v2.hull) / 10.0) < 1e-6)
	# 선단: 화물칸·포·선체 합, 피해 나눔(원판 식), 유지비를 못 내면 한 척이 떠남
	var keep: Array = [GameState.coins, GameState.hull, GameState.ship_id, GameState.saga.get("fleet")]
	var F = GameState.Fleet
	GameState.ship_id = "caravel"
	GameState.hull = 100
	GameState.saga.fleet = {"ships": [{"id": "carrack", "hull": 200}, {"id": "cog", "hull": 100}], "escorts": 1, "form": "crane"}
	check.call("fleet sums", F.cannons() == int((8 + 3) * 0.6) + int(6 * 0.6) and F.hull() == 150 and GameState.player_fighter().hull == 250 and F.speed(7.0) == 5.0 and F.daily() == 65, [F.cannons(), F.hull(), F.daily()])
	check.call("fleet damage", F.share_damage(100, 190.0) == 64 and int(F.st().ships[0].hull) == 176, F.st())
	GameState.coins = 10
	var um: Array = []
	F.upkeep(3, um)
	F.upkeep(3, um)
	check.call("fleet upkeep", um[0][0] == "FL_ESC_GONE" and um[1][0] == "FL_GONE" and F.size() == 1, um)
	GameState.coins = keep[0]
	GameState.hull = keep[1]
	GameState.ship_id = keep[2]
	GameState.saga.fleet = keep[3]
	var SF = load("res://scripts/ship_feel.gd")
	check.call("ship skills", SF.special("geobukseon").id == "dash" and SF.special("junk").id == "guard" and SF.special("ship_of_line").name == "SF_LINE" and SF.wind("geobukseon", -1.0) == 1.0)
	check.call("flee", absf(n.flee_chance() - clampf(0.5 + (float(me.speed) - 7.0) * 0.08, 0.15, 0.9)) < 1e-9)
	return r

## 원판 _pick 은 차례가 올 때 재사용을 먼저 하나 줄이고 고른다 → 줄어든 뒤 준비될 기술
func _peek(n, who: Dictionary, phase := "ranged") -> String:
	for id in who.f.skills:
		var s: Dictionary = Combat.load_data().Skills.get(id, {})
		if not s.is_empty() and (s.phase == "any" or s.phase == phase) and int(who.cd.get(id, 0)) <= 1 and not s.steamOnly:
			return id
	return ""


# 생활 엔진 검사: 원판 추출 표본 대조 + 조업·사냥·요리·공방·농사를 처음부터 끝까지
func _smoke_life() -> Array:
	var G = GameState
	var S = G.Saga
	var F = G.Life
	var r := [0, 0]
	var check := func(name: String, good: bool, info: Variant = "") -> void:
		if good: r[0] += 1
		else:
			r[1] += 1
			print("BAD life ", name, " ", info)
	var miss: Array = F.self_test()
	check.call("original samples", miss.is_empty(), miss.slice(0, 3))
	G.new_game("portugal")
	S.drama_start("repay")
	# 조업: 무리 1(3마리) 완벽 + 무리 2(2마리) 서툼 = 4마리, 같은 무리 두 번·시간 초과는 무효, 하루 세 번
	var run: Dictionary = F.fish_start(1)
	var res: Dictionary = F.fish_finish(run, [{"i": 0, "q": 1.0}, {"i": 0, "q": 1.0}, {"i": 1, "q": 0.5}], 60.0)
	check.call("fish", int(G.cargo.get("fish", 0)) == 4 and F.count("catch", "fish") == 4 and res.n == 2, [res, G.cargo])
	var short: Dictionary = F.fish_finish(run, [{"i": 2, "q": 1.0}, {"i": 3, "q": 1.0}], 4.5)
	check.call("fish time cap", short.n == 1, short)
	F.fish_start(2)
	F.fish_start(3)
	check.call("fish daily", F.fish_start(4).is_empty() and F.left_today("catch") == 0)
	var c0: int = G.coins
	S.settle()
	check.call("gather stage", G.coins == c0 + 150, G.coins - c0)
	# 사냥: 사슴 머리 명중 가죽 2·보급 3
	G.cargo = {}
	G.basis = {}
	var s0: int = G.supplies
	var h: Dictionary = F.hunt_finish({"spawns": ["deer", "quail"]}, [{"i": 0, "head": true}, {"i": 1, "head": false}], 30.0)
	check.call("hunt", int(G.cargo.get("leather", 0)) == 2 and G.supplies == s0 + 4 and F.count("hunt") == 2 and int(G.saga.hunted.deer) == 1, [h, G.cargo])
	# 우편함: 배달·고르기·값 치르기·나라 사업·저장 되살리기
	var PO = G.Post
	var keep := [G.port_id, G.coins, G.day, G.cargo.duplicate(), G.basis.duplicate(), G.quests_done.duplicate()]
	G.saga["post"] = {"box": "깨진 저장", "flags": 3}
	check.call("post restore", PO.st().box.is_empty() and PO.st().flags.is_empty())
	G.port_id = "lisbon"
	check.call("post arrive", PO.arrive("lisbon") == 1 and int(PO.st().box[0].tier) == 1, PO.st().box)
	PO._put("n", "cat", "lisbon", 1)
	var pb: Dictionary = PO.st().box[0]
	G.cargo = {}
	check.call("post lack", PO.choose(pb, 1) == "" and int(pb.st) == 0)
	G.cargo = {"fish": 1}
	check.call("post choose", PO.choose(pb, 1) != "" and G.cargo.is_empty() and int(pb.st) == 2 and PO.st().flags.has("cat") and PO.choose(pb, 0) == "")
	PO.work("portugal")
	for g in PO.data().works.portugal.stages:
		G.cargo = {g[0]: g[1]}
		PO.work_give("portugal", 99)
	check.call("post work", is_equal_approx(PO.work_part("portugal"), 1.0) and int(PO.work("portugal").done) >= 0 and PO.st().flags.has("work") and PO.work_at("lisbon") == "portugal", PO.work("portugal"))
	G.saga.family = ""
	PO.choose_family("fisher")
	G.cargo = {"fish": 9}
	check.call("house open", int(PO.house_st().i) == 0 and not PO.house_ready() and PO.st().box[0].k == "h")
	F.record("catch", "fish", 5)
	check.call("house close", PO.house_ready() and not PO.house_close().is_empty() and PO.house_close().is_empty())
	G.day += 3
	PO._house_mail("lisbon")
	check.call("house give", int(PO.house_st().i) == 1 and PO.house_give() == 4 and int(G.cargo.fish) == 5 and PO.house_ready())
	var kinds := {}
	for hk in PO.houses().houses:   # 서른 장의 목표가 모두 셀 수 있는 것인지
		for hi in 5:
			G.saga.family = hk
			PO._house_open(hi)
			for hg in PO.house_goals():
				kinds[hg.k] = true
				if L.t("PO_G_" + str(hg.k).to_upper()).begins_with("PO_G_"): check.call("house words", false, hg.k)
	check.call("house goals", kinds.size() >= 12, kinds.keys())
	G.saga.drama = {"paid": false}
	PO.father().n = 0
	for fi in 13:
		G.day += 50
		PO._father_mail("lisbon")
	check.call("father letters", int(PO.father().n) == 13 and PO.father_text("f1").length() > 40 and (L.lang != "ko" or PO.father_text("f1").contains("고개를 숙이고")) and PO.my_letter().length() > 80, PO.father())
	var round_trip: Dictionary = G.Saga.restore(JSON.parse_string(JSON.stringify(G.saga)))
	check.call("post save", round_trip.post.flags.has("cat") and round_trip.post.box.size() == PO.st().box.size())
	# 함대전(원판 WARS): 잠금 → 출전 → 파도 → 완수, 이야기 의뢰 진행
	var WR = G.Wars
	check.call("wars data", WR.data().size() == 17 and WR.data().war_ch2.waves.size() == 3)
	G.port_id = "lisbon"
	var hull0: int = G.hull
	G.hull = int(G.ship_def().hull)
	var lv0: int = G.careers.battle.level
	G.careers.battle.level = 1
	check.call("wars lock", WR.block("war_europe")[0] == "WR_LEVEL")
	G.careers.battle.level = 20
	check.call("wars story lock", WR.block("war_ch2")[0] == "WR_STORY")
	var c1: int = G.coins
	check.call("wars begin", WR.begin("war_europe") and str(WR.now().name) == "바르바리 사략선")
	check.call("wars wave", WR.settle({"winner": "a", "reason": "sunk"})[1] == true and WR.settle({"winner": "a", "reason": "sunk"})[1] == true)
	var last_w: Array = WR.settle({"winner": "a", "reason": "sunk"})
	check.call("wars win", last_w[1] == false and G.coins == c1 + 700 and WR.progress(Quests.by_id("q_war_europe")) == 1 and WR.block("war_europe")[0] == "WR_COOL")
	WR.begin("war_w_africa")
	WR.duel_won("rajaraja")
	check.call("duel", WR.progress(Quests.by_id("ch3_3")) == 1 and Quests.unported(Quests.by_id("ch2_3")) == "" and Quests.unported(Quests.by_id("ch8_3")) == "")
	G.careers.battle.level = lv0
	G.hull = hull0
	G.saga.wars = {}
	var SR = load("res://scripts/pairs_rules.gd")
	var rg := RandomNumberGenerator.new()
	rg.seed = 3
	var sd: Dictionary = SR.deal(rg)
	check.call("pairs deal", sd.hand[0].size() == 6 and sd.floor.size() == 6 and sd.pile.size() == 14 and sd.kan.size() == 4 and SR.points([0, 1, 4, 5]) == 3 and SR.points(range(8)) == 8)
	var tally := [0, 0, 0, 0]   # 스스로 60판: 이김·짐·비김, 바닥 최대
	for z in 60:
		var g2: Dictionary = SR.deal(rg)
		var w2 := z % 2
		var done := false
		while not done and not (g2.hand[0].is_empty() and g2.hand[1].is_empty()):
			var th: Array = SR.think(g2, w2, rg)
			g2.hand[w2].erase(th[0])
			SR.drop(g2, w2, th[0], th[1])
			if not g2.pile.is_empty(): SR.drop(g2, w2, g2.pile.pop_back())
			tally[3] = maxi(tally[3], g2.floor.size())
			done = SR.points(g2.got[w2]) >= SR.ENOUGH
			w2 = 1 - w2
		tally[0 if done else 2] += 1
	print("PAIRS ", tally)
	check.call("pairs art", SR.GROUPS.all(func(x): return load("res://scripts/table_game.gd").art_for(x, 4, rg).size() == 4))
	check.call("pairs fit", tally[3] <= 10)
	var TR = load("res://scripts/duel_rules.gd")
	check.call("duel rank", TR.rank(4, 14).k == "legend" and TR.rank(0, 1).k == "pair" and TR.rank(0, 2).k == "match" and TR.rank(2, 14).k == "bust" and TR.rank(18, 19).v > TR.rank(0, 1).v)
	var VG = load("res://scripts/village.gd")
	var ng: Array = [G.nation_id, G.port_id]
	var vb := 0
	for nid in G.Saga.data().opening.nations:
		G.nation_id = nid
		G.port_id = G.start_port(nid)
		for s in VG.steps() + [{"id": "end", "before": VG.data().end.pages, "after": []}]:
			for p in s.before + s.after:
				if VG.say(str(p.text)).contains("{"): vb += 1
			if str(s.id) != "end" and not (ResourceLoader.exists("res://scripts/%s.gd" % VG.job(str(s.id))[0]) and VG.face(str(s.id)) != null): vb += 1
	G.nation_id = ng[0]
	G.port_id = ng[1]
	var broken: Array = []   # 모든 스크립트가 열리는지(글자 하나 틀려도 그 화면은 통째로 안 뜬다)
	for sf in DirAccess.get_files_at("res://scripts"):
		if sf.ends_with(".gd"):
			var sg: Variant = load("res://scripts/" + sf)
			if not sg is GDScript or not (sg as GDScript).can_instantiate(): broken.append(sf)
	if not broken.is_empty(): print("BROKEN ", broken)
	check.call("scripts open", broken.is_empty())
	check.call("village text", vb == 0 and VG.steps().size() == 8)
	VG.begin()
	VG.learn("catch", true)
	VG.learn("cook", false)
	check.call("village steps", VG.live() and VG.at() == 2 and VG.got("catch") and not VG.got("cook"))
	VG.leave()
	check.call("village off", not VG.live())
	G.saga["village"] = {}
	var AB = load("res://scripts/album.gd")
	var sk: String = AB.sketch("lisbon", rg)
	check.call("album", AB.LANDS.all(func(l): return AB.count(l)[1] >= 8) and sk != "" and AB.step(sk) == 1 and AB.hint(sk) != "" and AB.back() == "europe")
	G.saga["album"] = {}
	var LR = load("res://scripts/lineup_rules.gd")
	var ld: Dictionary = {"theme": "size", "hand": [["zoo_elephant"], []], "line": ["am_hummingbird", "zoo_blue_whale"], "pile": ["zoo_komodo"]}
	check.call("lineup", LR.spot(ld, "zoo_elephant") == 1 and LR.hint(ld, "zoo_elephant", rg).has(1) and not LR.put(ld, 0, "zoo_elephant", 0) and ld.hand[0] == ["zoo_komodo"] and LR.put(ld, 0, "zoo_komodo", 1) and ld.line.size() == 3)
	G.saga["post"] = {}
	G.saga.family = ""
	G.saga.drama = {}
	G.port_id = keep[0]
	G.coins = keep[1]
	G.day = keep[2]
	G.cargo = keep[3]
	G.basis = keep[4]
	G.quests_done = keep[5]
	# 의뢰: 시작 전 활동은 안 세고, 시작한 뒤 잡은 것만 센다
	G.port_id = "bergen"
	var q := Quests.by_id("q_life_bergen_cod_1")
	var v0: String = G.quest_visible(q)
	G.quest_start("q_life_bergen_cod_1")
	var p0: int = G.quest_progress(q)
	F.record("catch", "fish", 6)
	check.call("life quest", v0 == "" and p0 == 0 and G.quest_progress(q) == 6 and G.quest_claim("q_life_bergen_cod_1")[0][0] == "Q_DONE_MSG", [v0, p0])
	# 요리: 치즈 우유 수프에 생선 더하기 → 새 레시피, 재료는 줄지 않음, 같은 조합은 거절, 상극은 실패
	G.port_id = "amsterdam"
	G.cargo = {"fish": 1, "wine": 1}
	var d1: Dictionary = F.develop("base:amsterdam", "add", 0, "fish")
	var d2: Dictionary = F.develop("base:amsterdam", "add", 0, "fish")
	var d3: Dictionary = F.develop("base:amsterdam", "add", 0, "wine")
	check.call("cook", d1.ok and d2.why == "CK_KNOWN" and d3.why == "CK_FAIL_CLASH" and int(G.cargo.fish) == 1 and F.count("cook") == 1, [d1, d2, d3])
	# 공방: 런던 연구 → 보고 → 주문 → 양모 4 → 암스테르담 납품 → 정식 공방에서 양모 2로 직물 1
	G.port_id = "london"
	G.cargo = {"wool": 8}
	G.basis = {"wool": 10.0}
	G.coins = 100
	for i in 4:
		F.shop_go()
	var packed: bool = int(G.cargo.wool) == 4 and G.cargo_used() == 6
	G.port_id = "amsterdam"
	F.shop_go()
	G.port_id = "london"
	var mk: Array = F.shop_make("r_cloth_wool", 2)
	var lu: Control = load("res://scripts/ledger_ui.gd").new()
	add_child(lu)
	lu.begin_session()
	var shut: bool = not lu.open
	lu.set_open(true)
	var lc: Button = lu.book.get_node("BookClose")
	lc.pressed.emit()
	check.call("ledger closes", shut and not lu.open and lc.mouse_filter == Control.MOUSE_FILTER_STOP and lu.left.get_parent() is ScrollContainer)
	lu.queue_free()
	var GR = load("res://scripts/greeting.gd")
	check.call("greeting", GR.pick("lisbon", 9, 0.2)[0] == "pt" and GR.pick("busan", 14, 0.2)[0] == "ko" and GR.pick("lisbon", 20, 0.9)[1] == "evening" and GR.data().voice.size() == 11)
	var snd: Array = Sfx.want()
	var no_file: Array = ["title", "battle", "home", "tavern", "sea", "storm", "wild", "sad", "win", "lose", "amb_sea", "amb_port", "amb_storm", "amb_tavern", "amb_forest", "amb_fire"].filter(func(n): return not ResourceLoader.exists("res://assets/audio/%s.ogg" % n))
	for g in GameState.data.Ports:
		for mk2 in [true, false]:
			if not Sfx._has(Sfx.port_music(str(g), mk2)): no_file.append(g)
	for g in Sfx.BETTER: if not ResourceLoader.exists("res://assets/sfx/%s.ogg" % Sfx.BETTER[g]): no_file.append(g)
	check.call("music", no_file.is_empty() and str(snd[0]) != "" and Sfx.streams.has("anvil") and Sfx.streams.has("cannon"), "%s %s" % [snd, no_file])
	check.call("workshop", packed and mk[0] == "WS_MADE" and int(G.cargo.get("p_cloth_wool", 0)) == 2 and not G.cargo.has("wool") and G.coins == 92 and absf(float(G.basis.p_cloth_wool) - 24.0) < 1e-6 and F.count("craft") == 2, [packed, mk, G.cargo, G.coins, G.basis])
	# 농사: 부산 논 — 보기·보고·연구·실습(심기→돌보기→거두기→보고)·내 논
	G.new_game("korea")
	var site: Dictionary = {}
	for f in F.farm_sites():
		if f.id == "busan_rice": site = f
	var steps: Array = []
	for i in 40:
		var st: Dictionary = F.farm_state(site) if not site.is_empty() else {"step": "none"}
		if str(st.step) == "":
			G.day += 1
			continue
		steps.append(st.step)
		F.farm_do(site)
		if steps.count("harvest") == 2: break
	check.call("farm", steps == ["observe", "report", "study", "permit", "plant", "tend", "harvest", "submit", "open", "plant", "tend", "harvest"] and int(G.cargo.get("rice", 0)) == 2 and F.count("harvest", "rice") == 2, [steps, G.cargo])
	var back: Dictionary = S.restore(JSON.parse_string(JSON.stringify(G.saga)))
	# 화면 가운데를 눌러 넘어가는 장면이 정말 넘어가는지(폰에서 의뢰 완료가 막혔던 것)
	for mode in ["start", "end"]:
		var qs: Control = load("res://scripts/quest_scene.gd").new()
		var ql := CanvasLayer.new()
		ql.layer = 90
		add_child(ql)
		ql.add_child(qs)
		qs.play(Quests.all()[0], mode, [["Q_DONE_MSG", {"name": "x", "r": ""}]] if mode == "end" else [])
		var eat: Array = qs.find_children("*", "Control", true, false).filter(func(c): return not c is BaseButton and c.mouse_filter != Control.MOUSE_FILTER_IGNORE)
		check.call("tap through quest " + mode, eat.is_empty() and qs.find_children("*", "Button", true, false).size() == 1, eat)
		ql.free()
	# 내 집(원본 Perk.BuyHome·InstallHomeFacility·ToggleHomeDecor)
	var HM = G.Homes
	var hk := [G.coins, G.fame, G.discovered.duplicate(), G.saga.get("homes", {}).duplicate(true), G.quests_done.duplicate(true)]
	var hp: String = G.start_port(G.nation_id)
	G.saga["homes"] = {}
	G.coins = 20000
	G.fame = 100
	var no_lazy: bool = HM.here(hp).is_empty() and not HM.owned(hp)
	G.quests_done["hm_noble_1"] = true
	var h0: bool = no_lazy and HM.reclaim_family(hp) and HM.owned(hp) and str(HM.here(hp).type) == "father" and HM.install_block(hp, "kitchen")[0] == "HM_SLOTS"
	var h1: Array = HM.buy(hp, "cottage")
	var h2: Array = HM.buy(hp, "stone_house")   # 8000 - 1500
	var h3: Array = HM.install(hp, "beehive")
	var h4: bool = HM.install(hp, "beehive")[0] == "HM_CARDS" and is_equal_approx(HM.perk("sellBonus"), 0.002)
	G.discovered = {"zoo_elk": true}
	var h5: bool = HM.toggle(hp, "antler_head")[0] == "HM_ON" and HM.toggle(hp, "kraken_specimen")[0] == "HM_LOCKED" and HM.toggle(hp, "antler_head")[0] == "HM_OFF"
	check.call("homes", h0 and h1[0] == "HM_BOUGHT" and h2[1].n == 6500 and h3[0] == "HM_BUILT" and h4 and h5 and G.coins == 20000 - 3000 - 6500 - 700, [h0, h1, h2, h3, h4, h5, G.coins])
	G.coins = hk[0]
	G.fame = hk[1]
	G.discovered = hk[2]
	G.saga["homes"] = hk[3]
	G.quests_done = hk[4]
	check.call("life save", int(back.life.harvest["*"]) == 2 and back.farm.parcels.has("busan_rice") and S.restore({"farm": 3, "workshop": {"stage": "licensed"}}).workshop.is_empty(), back.farm)
	# 입문 의뢰: 동료 영입 → 첫 의뢰 완료 → 다음 단계 열림
	S.recruit("n_korea")
	var pet0: int = G.quest_progress(Quests.by_id("intro_tavern_1"))
	G.saga["pet"] = {"name": "몽이", "coat": 1, "day": 1}   # 첫 의뢰는 강아지(보상은 원판 그대로)
	var it: Array = G.quest_claim("intro_tavern_1")
	check.call("starter chain", pet0 == 0 and int(Quests.by_id("intro_tavern_1").rewardCoins) == 50 and S.restore({"pet": {"name": "a"}}).pet.name == "a" and it[0][0] == "Q_DONE_MSG" and G.quest_visible(Quests.by_id("intro_guild_1")) == "Q_NEED_AFTER" and G.quest_visible(Quests.by_id("intro_tavern_2")) == "", it)
	# 축제: 15개국 모두 꾸밈·춤·축제일이 있다
	var FS = load("res://scripts/festival.gd")
	for nq in GameState.data.Nations:
		var fhp: String = GameState.start_port(nq)
		check.call("festival " + str(nq), FS.LOOK.has(nq) and FS.kin(fhp) == str(nq) and not FS._table(fhp).is_empty() and load("res://scripts/work_moves.gd").DANCES.has(FS.look(fhp).dance) and not FS.title(fhp, FS._table(fhp)[0]).begins_with("FEST_"))
	# 세상 살이: 재해·호황, 항해자, 큰 건물
	var keep_live: bool = GameState.Race.live
	GameState.new_game("portugal")
	GameState.Race.live = true
	var wo: Array = []
	var wmin := 9.0
	var wmax := 0.0
	for i in 60:
		GameState.day += 15
		GameState.coins = 5000
		GameState.World.tick(wo)
		check.call("world loss", GameState.coins >= 5000 - 900)
		for g in ["timber", "pepper", "sugar"]:
			var pm: float = float(GameState.buy_price("lisbon", g)) / maxf(1.0, float(GameState.data.Goods[g].basePrice))
			wmin = minf(wmin, pm)
			wmax = maxf(wmax, pm)
	check.call("world events", wo.size() >= 20 and wmin > 0.2 and wmax < 5.0 and wo.all(func(m): return L.t(m[0], m[1]) != str(m[0])))
	var seen := {}
	for i in 400:
		GameState.day += 1
		for v in GameState.World.here():
			var ot: Array = GameState.World.greet(str(v.id))
			if ot.any(func(m): return L.t(m[0], m[1]).contains("{") or L.t(m[0], m[1]) == str(m[0])): seen["bad"] = true
			seen[str(v.id)] = true
	check.call("voyagers", seen.has("v_caleb") and seen.size() >= 3 and not seen.has("bad") and int(GameState.World.st().rival) == 5)
	GameState.harbor["lisbon"] = 999999
	GameState.Academy.st().tech["lisbon"] = {"astronomy": 6, "art": 16}
	GameState.coins = 20000
	for bq in GameState.Academy.BIG: GameState.Academy.build(bq[0])
	check.call("big buildings", GameState.Academy.built("lisbon", "museum") and GameState.Academy.built("lisbon", "observatory") and GameState.Academy.built("lisbon", "hall") and not GameState.Academy.built("lisbon", "laboratory") and GameState.coins == 20000 - 2500 - 3000 - 2500 - 8000 and is_equal_approx(GameState.Academy.speed(), 0.02))
	var js: Variant = GameState.Saga.restore(JSON.parse_string(JSON.stringify(GameState.saga)))
	check.call("world save", js is Dictionary and int(js.world.rival) == 5)
	# 지상전: 물결·화약통·회복약·별
	var lst: Dictionary = (Explore.at("lisbon")[0] as Dictionary).duplicate()
	lst["minLevel"] = 2
	lst["days"] = 1
	var lev = load("res://scripts/explore_view.gd").new()
	add_child(lev)
	lev.open({"site": lst, "card": str(lst.pool[0]), "beast": ""})
	lev.z = lev.goal_z
	lev._go()
	var lw = lev.war
	lw.bot = true
	for i in 400:
		if lw.over: break
		lw._process(0.05)
	check.call("land fights", lw.hits > 0)
	var chained := 0
	for nth in 300:   # 연속기: 합은 원판 한 대와 같고, 막으면 줄고, 패링하면 끊긴다
		var fe: Dictionary = lw.foes[nth % lw.foes.size()]
		if fe.ac.dead: continue
		lw._pattern(fe, false)
		if not fe.chain.is_empty(): chained += 1
		fe.chain = []
	check.call("land chains", chained > 60 and lw.CHAINS.values().all(func(k): return k.all(func(c): return is_equal_approx(c[1].reduce(func(a, b): return a + b[1], 0.0), 1.0))), chained)
	var many := 0
	while not lw.over and many < 9:
		for e in lw.foes:
			if not e.ac.dead: lw._hurt(e, 99.0, 1.0, true, 1, true, 1.0)
		for e in lw.foes:
			if not e.ac.dead: lw._hurt(e, 999.0, 1.0, true, 1, true, 1.0)
		many += 1
		if lw.resting: lw._next_wave()
	check.call("land waves", lw.over and lw.wave == lw.waves and lw.waves >= 2 and int(lw._stars()[0]) in [1, 2, 3], [lw.over, lw.wave, lw.waves, many])
	for i in 4:
		lw.eye.next()
		lw._process(0.05)
	check.call("land views", lw.eye.view < 4 and lw.cam.position.is_finite())
	lev.queue_free()
	GameState.new_game("portugal")
	GameState.Race.live = keep_live
	return r


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_error("데이터 없음: " + path)
		return {}
	var parsed = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}

# ---------- 환경 ----------
func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat := ShaderMaterial.new()   # 구름 하늘(색은 LocalWeatherVisual 이 날씨대로 넣음)
	mat.shader = load("res://shaders/sky_clouds.gdshader")
	mat.set_shader_parameter("outdoor_soft", true)
	mat.set_shader_parameter("fair", load("res://assets/env/sky_sunny.webp"))
	mat.set_shader_parameter("rain", load("res://assets/env/sky_rain.webp"))
	sky.sky_material = mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.86, 0.80, 0.72)
	env.fog_density = 0.0009
	env.fog_aerial_perspective = 0.4
	env.glow_enabled = true
	env.glow_intensity = 0.15
	var we := WorldEnvironment.new()
	we.environment = env
	local_environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-31, 66, 0)   # 옆에서 비춰 집·나무 그림자가 보이게
	sun.light_color = Color(1.0, 0.92, 0.80)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 420.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS   # 네 번 그리던 그림자를 두 번으로
	local_sun = sun
	add_child(sun)

func _build_ocean() -> void:
	var plane := _ocean_grid(110 if quality == "low" else 170)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/ocean.gdshader")
	var wv: Array = []
	for w in WAVES:
		wv.append(w)
	sm.set_shader_parameter("waves", wv)
	sm.set_shader_parameter("foam_tex", load("res://assets/env/foam.webp"))
	sm.set_shader_parameter("port_pos", PORTS[0].center)
	sm.set_shader_parameter("sun_dir", local_sun.global_transform.basis.z)
	sm.set_shader_parameter("ripple_a", _ripple_tex(0.012, 7))
	sm.set_shader_parameter("ripple_b", _ripple_tex(0.03, 21))
	ocean_mat = sm
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = sm
	mi.name = "Ocean"
	add_child(mi)

# 가까이는 촘촘하고 멀수록 성긴 바다 판(같은 정점 수로 잔파도까지 모양이 산다)
func _ocean_grid(n: int) -> ArrayMesh:
	var ax := PackedFloat32Array()
	for i in n + 1:
		var u := lerpf(-1.0, 1.0, float(i) / n)
		ax.append((0.10 * u + 0.90 * u * u * u) * 2200.0)
	var v := PackedVector3Array()
	var nm := PackedVector3Array()
	var uv := PackedVector2Array()
	var tg := PackedFloat32Array()
	var idx := PackedInt32Array()
	for j in n + 1:
		for i in n + 1:
			v.append(Vector3(ax[i], 0, ax[j]))
			nm.append(Vector3.UP)
			uv.append(Vector2(ax[i], ax[j]) * 0.01)
			tg.append_array([1.0, 0.0, 0.0, -1.0])
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			idx.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nm
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TANGENT] = tg
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = AABB(Vector3(-2300, -12, -2300), Vector3(4600, 24, 4600))
	return m

# 파도 크기: 날씨 × 항구에서 떨어진 거리(셰이더 sea_scale 과 같은 식 → 배와 물결이 맞는다). 보이는 것만 바꾸고 항해 계산엔 안 쓴다.
var sea_state := 1.0
func _sea_scale(p: Vector2) -> float:
	var c: Vector3 = PORTS[0].center
	return sea_state * lerpf(0.52, 1.0, smoothstep(60.0, 330.0, p.distance_to(Vector2(c.x, c.z))))

func _refresh_local_weather() -> void:
	# Location-local visuals only; map travel continues with its own departure snapshot.
	var day := int(GameState.day)
	var pid := GameState.port_id
	if local_weather_day == day and local_weather_port == pid:
		return
	var w := Voyage.weather(day,pid)
	local_weather_id = str(w.id)
	LocalWeatherVisual.apply(str(w.id),local_environment,local_sun,ocean_mat)
	sea_state = {"calm": 0.45, "storm": 1.75, "rain": 1.2, "head": 1.15}.get(str(w.id), 0.9)
	ocean_mat.set_shader_parameter("sea_state", sea_state)
	local_weather_day = day
	local_weather_port = pid

func _ripple_tex(freq: float, seed_n: int) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.seed = seed_n
	n.fractal_octaves = 3
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = 6.0
	t.noise = n
	return t

# 나무결: 한 방향으로 길게 늘인 잡음을 세 방향 투영으로 곱해 판자 결과 얼룩을 만든다.
var _wood_grain: NoiseTexture2D
func _wood_tex() -> NoiseTexture2D:
	if _wood_grain:
		return _wood_grain
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_PERLIN
	n.frequency = 0.02
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = 512
	t.height = 128
	t.seamless = true
	t.noise = n
	var g := Gradient.new()
	g.set_color(0, Color(0.70, 0.66, 0.60))
	g.set_color(1, Color(1.08, 1.04, 0.98))
	t.color_ramp = g
	_wood_grain = t
	return t

# ---------- 항구 ----------
func _place(path: String, pos: Vector3, yaw_deg: float, target_size: float, parent: Node3D = null) -> Node3D:
	var scene: PackedScene = load(path)
	if scene == null:
		push_error("모델 없음: " + path)
		return null
	var n: Node3D = scene.instantiate()
	(parent if parent else (port_root if port_root else self)).add_child(n)
	var aabb := _aabb(n)
	var biggest: float = max(aabb.size.x, max(aabb.size.y, aabb.size.z))
	if target_size > 0.0 and biggest > 0.001:
		n.scale = Vector3.ONE * (target_size / biggest)
	n.rotation_degrees.y = yaw_deg
	aabb = _aabb(n)
	n.position = pos - Vector3(0, aabb.position.y - n.position.y, 0)
	return n

# 로블록스용으로 만든 원본은 색을 sRGB 값 그대로 glTF 선형 색칸에 적었다. 고도에서 원래 색으로 보이게 되돌린다.
func _fix_roblox_colors(root: Node) -> void:
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var mat := mi.mesh.surface_get_material(i)
			if mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture == null:
				var dup: StandardMaterial3D = (mat as StandardMaterial3D).duplicate()
				dup.albedo_color = dup.albedo_color.srgb_to_linear()
				dup.roughness = max(dup.roughness, 0.7)
				var nm := String(mat.resource_name).to_lower()
				if nm.begins_with("sail"):
					# 돛: 양면, 리넨 천(빛이 비치는 느낌은 약한 뒷빛)
					dup.cull_mode = BaseMaterial3D.CULL_DISABLED
					dup.roughness = 0.95
					dup.backlight_enabled = true
					dup.backlight = Color(0.35, 0.30, 0.22)
					_grain(dup, "cloth", 0.5)
				elif nm in ["darkwood", "hull", "hull2", "seam", "wood", "pale", "decklight", "deck", "window", "rig", "rope"]:
					_grain(dup, "wood", 0.42)
				elif nm in ["bronze", "gold", "iron"]:
					dup.metallic = 0.75 if nm != "iron" else 0.55
					dup.roughness = 0.38
				else:
					var ac: Color = (mat as StandardMaterial3D).albedo_color
					_grain(dup, "stone" if ac.s < 0.22 else ("wood" if ac.v < 0.62 and ac.h < 0.14 else "plaster"), 0.24)
					dup.metallic = minf(dup.metallic, 0.15)  # 텍스처 없는 건물 재질이 쇠처럼 번쩍이지 않게
				mi.set_surface_override_material(i, dup)

# 사진 재질의 무늬만 세 방향에서 입힌다(원본 UV 없어도 됨). 색은 원본 그대로.
func _grain(m: StandardMaterial3D, kind: String, scale: float) -> void:
	m.albedo_texture = load("res://assets/env/one_%s.webp" % kind)
	m.albedo_color = Color(m.albedo_color.r * 1.36, m.albedo_color.g * 1.36, m.albedo_color.b * 1.36, m.albedo_color.a)   # 무늬 평균(회색)만큼 되돌림
	m.normal_enabled = true
	m.normal_texture = load("res://assets/env/one_%s_n.webp" % kind)
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * scale

func _aabb(root: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var box: AABB = mi.global_transform * mi.get_aabb()
		if first:
			out = box
			first = false
		else:
			out = out.merge(box)
	return out

# [A7 항구 3D 자동 이식] 로블록스판 항구 자산을 그대로: data/port_kits.json(tools/port_kits.py)이
# 항구마다 랜드마크·광장·노점·가로등·주택을 고른다(전용 자산이 없으면 같은 문화권 공용). 입항할 때마다 다시 짓는다.
# Lisbon pilot remains disabled until actual approved native wear/orientation,
# animation envelope, camera and PC/mobile visuals have been reviewed.
const QUAY_NATIVE_WEAR_REVIEWED := false
const QuayPilot=preload("res://scripts/lisbon_quay_pilot.gd")
var quay_pilot:Node3D
var quay_geometry_ready:=false
var quay_growth_ready:=false
var port_root: Node3D
var port_kits := {}
var port_growth_root: Node3D
var rendered_port_id := ""
var rendered_port_level := 0

func _build_port(pid: String) -> void:
	if is_instance_valid(quay_pilot) and quay_pilot.active:
		quay_pilot.leave(false)
	quay_geometry_ready=false
	quay_growth_ready=false
	if port_kits.is_empty():
		var f := FileAccess.open("res://data/port_kits.json", FileAccess.READ)
		port_kits = (JSON.parse_string(f.get_as_text()) as Dictionary).get("kits", {}) if f else {}
	if port_root:
		port_root.queue_free()
	port_root = Node3D.new()
	port_root.name = "Port"
	add_child(port_root)
	var kit: Dictionary = port_kits.get(pid, port_kits.get("lisbon", {}))
	quay_geometry_ready=pid=="lisbon" and kit.get("own")==true and kit.get("region")=="atlantic_europe" and kit.get("plaza")=="lisbon_plaza_center" and kit.get("landmark")=="lisbon_landmark_full" and kit.get("stalls")==["lisbon_stall_pepper","lisbon_stall_porcelain","lisbon_stall_salt","lisbon_stall_sugar"]
	var port_center: Vector3 = PORTS[0].center
	var quay := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(240, 4, 80)
	quay.mesh = box
	var stone := ShaderMaterial.new()
	stone.shader = load("res://shaders/stone_blocks.gdshader")
	PortCity._photo(stone)
	quay.material_override = stone
	quay_ground = stone
	stone.set_shader_parameter("mid", port_center)
	stone.set_shader_parameter("motif", PortCity.ground_motif(pid, str(GameState.port(pid).get("country", "")), str(kit.get("region", "atlantic_europe"))))
	stone.set_shader_parameter("earth", PortCity.earth_of(str(GameState.port(pid).get("country", "")), str(kit.get("region", "atlantic_europe"))))
	quay.position = port_center + Vector3(0, 0.5, -24)
	quay.name = "Quay"
	port_root.add_child(quay)
	var top := port_center.y + 2.5
	port_root.set_meta("lv", clampi(GameState.harbor_level(pid), 1, 5))
	PortCity.build(port_root, pid, str(GameState.port(pid).get("country", "")), str(kit.get("region", "atlantic_europe")), port_center, quality == "low")
	var wc: Array = PortCity.Land.water(PortCity.Land.spec(pid))
	if ocean_mat:
		ocean_mat.set_shader_parameter("deep_color", Color(wc[0]))
		ocean_mat.set_shader_parameter("shallow_color", Color(wc[1]))
		ocean_mat.set_shader_parameter("sss_color", Color(wc[2]))
	var folk: Node3D = load("res://scripts/port_folk.gd").new()
	folk.name = "PortFolk"
	folk.setup(pid, str(GameState.port(pid).get("country", "")), str(kit.get("region", "atlantic_europe")), quality == "low", auto_tier)
	folk.position = port_center + Vector3(0, top, 0)
	port_root.add_child(folk)
	var street: Node3D = load("res://scripts/port_street_life.gd").new()
	street.name = "PortStreetLife"
	folk.add_child(street)
	street.setup(pid, str(GameState.port(pid).get("country", "")), str(kit.get("region", "atlantic_europe")), int(port_root.get_meta("lv")), quality == "low", auto_tier, folk, self, str(PortCity.growth(pid).get("road", "")))
	var T := "res://assets/shared/town/%s.glb"
	# 가운데 광장(노점은 발전도에 맞춰 _refresh_port_growth 에서)
	if kit.get("plaza"):
		var plaza:=_place(T % kit.plaza, port_center + Vector3(0, top, -14), 0.0, 26.0)
		if plaza==null:quay_geometry_ready=false
		else: plaza.visible = false   # 로블록스 기둥 광장은 자리만 남기고 stall_row.gd 의 우물·분수를 보인다
	# 항구 랜드마크(있으면 오른쪽 끝에 크게), 없으면 등대
	if pid == "london" and kit.get("landmark") == "london_landmark_full":
		var site := PortCity.london_bridge_site(port_root, port_center)
		if not site.is_empty():
			var landmark := _place(T % kit.landmark, site.position, site.yaw, site.size)
			if landmark != null: PortCity.london_bridge_landings(port_root, landmark, site, port_center)
	elif kit.get("landmark"):
		var landmark:=_place(T % kit.landmark, port_center + Vector3(98, top, -30), 200.0, 46.0)
		if landmark==null:quay_geometry_ready=false
	else:
		_place(T % "london_bld_lighthouse", port_center + Vector3(118, top, 4), 0.0, 40.0)
	var N := "res://assets/shared/naval/%s.glb"
	for i in 5:
		var dock := _place(N % "dock-side", port_center + Vector3(-60 + i * 30, top - 1.8, 22), 0.0, 14.0)
		if dock==null:quay_geometry_ready=false
		if dock != null:
			# Dock-side는 석축 모듈: 상단을 부두 상단에 맞추고 수평 배치·크기는 유지.
			dock.position.y += top - _aabb(dock).end.y
	_fix_roblox_colors(port_root)
	_refresh_work_site(pid)
	port_growth_root = null
	rendered_port_id = pid
	rendered_port_level = 0
	_refresh_port_growth(pid)
	if auto_tier >= 4:   # 새 항구를 지어도 정한 화질 유지
		for n in get_tree().get_nodes_in_group("extra_detail"):
			(n as Node3D).visible = false

## 나라 사업이 벌어지는 항구: 공사장이 보탠 만큼 자란다(post.gd → work_site.gd)
var work_seen := -1.0
func _refresh_work_site(pid: String) -> void:
	var old := port_root.get_node_or_null("WorkSite")
	var wn: String = GameState.Post.work_at(pid)
	if wn == "" or (old and is_equal_approx(work_seen, GameState.Post.work_part(wn))): return
	if old:
		port_root.remove_child(old)
		old.queue_free()
	work_seen = GameState.Post.work_part(wn)
	var kit: Dictionary = port_kits.get(pid, port_kits.get("lisbon", {}))
	var site: Node3D = load("res://scripts/work_site.gd").new()
	site.name = "WorkSite"
	site.position = PORTS[0].center + Vector3(-64, 2.5, -34)
	port_root.add_child(site)
	site.build(wn, pid, str(GameState.port(pid).get("country", "")), str(kit.get("region", "atlantic_europe")), work_seen)

var quay_ground: ShaderMaterial
func _refresh_port_growth(pid: String) -> void:
	if not is_instance_valid(port_root) or rendered_port_id != pid:
		return
	var level := clampi(GameState.harbor_level(pid),1,5)
	if level == rendered_port_level and is_instance_valid(port_growth_root):
		return
	if is_instance_valid(quay_pilot) and quay_pilot.active:
		quay_pilot.leave(false)
	if int(port_root.get_meta("lv", level)) != level:   # 항구가 자라면 새 필지까지 다시 짓는다
		_build_port.call_deferred(pid)
		return
	quay_growth_ready=pid=="lisbon"
	if is_instance_valid(port_growth_root):
		port_root.remove_child(port_growth_root)
		port_growth_root.queue_free()
	port_growth_root = Node3D.new()
	port_growth_root.name = "PortGrowthVisuals"
	port_root.add_child(port_growth_root)
	var center: Vector3 = PORTS[0].center
	var ground := center + Vector3(0,2.5,0)
	if quay_ground: quay_ground.set_shader_parameter("level", float(level))   # 땅도 발전도만큼 바뀐다
	var row: Node3D = load("res://scripts/stall_row.gd").new()   # 시장 가판대: 발전도만큼 칸이 는다
	row.name = "Stalls"
	port_growth_root.add_child(row)
	row.position = ground
	row.build(pid, level, quality == "low")
	var p := PortVisualGrowth.plan(level)
	for i in int(p.cargo):
		var crate := _place("res://assets/shared/naval/crate.glb",ground+PortVisualGrowth.cargo_offset(i),float(i)*23.0,1.5,port_growth_root)
		if crate: crate.name = "GrowthCargo%d" % i
		else:quay_growth_ready=false
	for i in int(p.buoys):
		var buoy := _place("res://assets/shared/naval/buoy.glb",center+PortVisualGrowth.buoy_offset(i),0.0,4.0,port_growth_root)
		if buoy: buoy.name = "GrowthBuoy%d" % i
		else:quay_growth_ready=false
	_fix_roblox_colors(port_growth_root)
	for c in port_growth_root.get_children():   # 짐 상자: 분홍 장난감 색 대신 나무결
		if str(c.name).begins_with("GrowthCargo"):
			for m in c.find_children("*", "MeshInstance3D", true, false): m.material_override = load("res://scripts/port_folk.gd").wood()
		elif str(c.name).begins_with("GrowthBuoy"):   # 1517년에는 쇠 부표가 없다: 물에 뜬 나무 통으로
			for m in c.find_children("*", "MeshInstance3D", true, false): m.visible = false
			var F = load("res://scripts/port_folk.gd")
			var cask := MeshInstance3D.new()
			cask.mesh = F._thing("cask", "brick")
			cask.material_override = F._stuff_mat("cask")
			c.add_child(cask)
			cask.global_transform = Transform3D(Basis.from_euler(Vector3(0.9, 0.6, 0.35)).scaled(Vector3.ONE * 1.5), c.global_position + Vector3(0, -0.3, 0))
	rendered_port_level = level

# An investment level-up should be visible while the market is still open.
# Defer from the UI's existing transaction/refresh callback; never rebuild
# an active walk/cinematic or a stale port. The normal undock refresh remains.
func _harbor_growth_changed(pid: String, before: int, after: int) -> void:
	if not docked or not is_instance_valid(market) or not market.visible or market.port_id != pid or GameState.port_id != pid or rendered_port_id != pid:
		return
	if not is_instance_valid(port_root) or not is_instance_valid(cam) or get_viewport().get_camera_3d() != cam:
		return
	if is_instance_valid(quay_pilot) and quay_pilot.active or (cinema != null and cinema.active()) or is_instance_valid(market.walk) or is_instance_valid(market.scene_node) or is_instance_valid(market.village_node):
		return
	var level := clampi(GameState.harbor_level(pid), 1, 5)
	if after <= before or level <= rendered_port_level:
		return
	# Reuse the actual city's existing level-specific plot/stall/cargo builder.
	# The overlay stays behind the market until the old root is freed.
	_build_port(pid)
	await get_tree().process_frame
	if not is_instance_valid(market) or not market.visible or not docked or market.port_id != pid or GameState.port_id != pid or rendered_port_id != pid or rendered_port_level != level or get_viewport().get_camera_3d() != cam:
		return
	if is_instance_valid(quay_pilot) and quay_pilot.active or (cinema != null and cinema.active()) or is_instance_valid(market.walk) or is_instance_valid(market.scene_node) or is_instance_valid(market.village_node):
		return
	if market.get_node_or_null("HarborGrowthReveal") != null:
		return
	var view := load("res://scripts/port_growth_reveal.gd").new() as Control
	view.name = "HarborGrowthReveal"
	market.add_child(view)
	view.open(self, cam, market, PORTS[0].center, pid, before, level)


# ---------- 배 ----------
var built_ship := ""
var main_cam_shot := Vector3.ZERO   # 촬영용 카메라 자리

## 배를 사거나 다른 저장을 열면 모델도 바뀐다
func _swap_ship() -> void:
	var at := ship.position if ship else Vector3(0, 0, 60)
	if ship:
		remove_child(ship)
		ship.queue_free()
	_build_ship()
	ship.position = at

func _build_ship() -> void:
	ship = Node3D.new()
	ship.name = "PlayerShip"
	add_child(ship)
	built_ship = GameState.ship_id   # 지금 타는 배의 모델(tools/adopt_assets.py 가 연결). 없는 배만 캐랙으로
	var scene: PackedScene = load(load("res://scripts/ship_feel.gd").model(built_ship))
	var model: Node3D = scene.instantiate()
	ship.add_child(model)
	_fix_roblox_colors(model)
	var aabb := _aabb(model)
	var length: float = max(aabb.size.x, aabb.size.z)
	var s: float = 34.0 / max(length, 0.001)
	model.scale = Vector3.ONE * s
	aabb = _aabb(model)
	# 원본은 X축이 길면 90도 돌려 뱃머리가 -Z(앞)를 보게 한다.
	if aabb.size.x > aabb.size.z:
		model.rotation_degrees.y = 90.0
		aabb = _aabb(model)
	ship_length = max(aabb.size.x, aabb.size.z)
	ship_beam = min(aabb.size.x, aabb.size.z)
	_build_spray()
	model.position -= Vector3(aabb.get_center().x, 0, aabb.get_center().z)
	ship_draft = aabb.position.y + minf(aabb.size.y * 0.10, ship_length * 0.040)   # 돛대가 높은 배가 물에 잠기지 않게 길이로도 묶는다
	model.position.y -= ship_draft
	load("res://scripts/ship_paint.gd").skin(ship)
	ship.position = Vector3(0, 0, 60)

func _wave_height(p: Vector2, t: float) -> Dictionary:
	# 셰이더와 같은 게르스트너 식(배가 파도를 탄다).
	var h := 0.0
	var nx := 0.0
	var nz := 0.0
	var sc := _sea_scale(p)
	for w0: Vector4 in WAVES:
		var w := Vector4(w0.x, w0.y, w0.z * sc, w0.w)
		var k: float = TAU / w.w
		var c: float = sqrt(9.8 / k)
		var d := Vector2(w.x, w.y).normalized()
		var f: float = k * (d.dot(p) - c * t)
		var a: float = w.z / k
		h += a * sin(f)
		nx += d.x * w.z * cos(f)
		nz += d.y * w.z * cos(f)
	return {"h": h, "nx": nx, "nz": nz}

# 뱃머리 물보라: 속도에 비례해 흰 물방울이 튄다(호환 렌더러에서도 도는 CPU 입자).
func _build_spray() -> void:
	bow_spray = CPUParticles3D.new()
	bow_spray.amount = 90
	bow_spray.lifetime = 1.1
	bow_spray.local_coords = false
	bow_spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	bow_spray.emission_box_extents = Vector3(ship_beam * 0.35, 0.2, 0.8)
	bow_spray.direction = Vector3(0, 1, -0.4)
	bow_spray.spread = 35.0
	bow_spray.initial_velocity_min = 2.5
	bow_spray.initial_velocity_max = 5.5
	bow_spray.gravity = Vector3(0, -9.8, 0)
	bow_spray.scale_amount_min = 0.5
	bow_spray.scale_amount_max = 1.3
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.vertex_color_use_as_albedo = true
	var grad := GradientTexture2D.new()
	grad.fill = GradientTexture2D.FILL_RADIAL
	grad.fill_from = Vector2(0.5, 0.5)
	grad.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.95))
	g.set_color(1, Color(1, 1, 1, 0.0))
	grad.gradient = g
	m.albedo_texture = grad
	q.material = m
	bow_spray.mesh = q
	var cr := Gradient.new()
	cr.set_color(0, Color(1, 1, 1, 0.9))
	cr.set_color(1, Color(1, 1, 1, 0.0))
	bow_spray.color_ramp = cr
	bow_spray.position = Vector3(0, 0.4, -ship_length * 0.47)
	ship.add_child(bow_spray)

# ---------- 카메라 ----------
func _hide_hud() -> void:
	for n in [hud_panel, hud_prompt, map_btn, touch] + hud_face:
		if n:
			(n as CanvasItem).visible = false
	if ledger_ui:
		ledger_ui.visible = false

func _build_camera() -> void:
	cam = Camera3D.new()
	cam.fov = 55.0
	cam.far = 2500.0
	add_child(cam)

## 꾸민 선장: 장부에서 다시 꾸미기 → 저장 → 초상 새로 찍기
var _look_room: Control
func _open_captain_look() -> void:
	if is_instance_valid(_look_room): return
	var top := CanvasLayer.new()
	top.layer = 24
	add_child(top)
	_look_room = load("res://scripts/human_room.gd").new()
	top.add_child(_look_room)
	var CL = load("res://scripts/captain_look.gd")
	var now: Dictionary = CL.clean(GameState.saga.get("look", {}))
	_look_room.open(now if not now.is_empty() else load("res://scripts/human.gd").for_nation(GameState.nation_id))
	_look_room.done.connect(func(l):
		GameState.saga["look"] = CL.pack(l)
		GameState.save_game()
		top.queue_free()
		if is_instance_valid(market): market.refresh_home_look()
		_snap_captain())
	_look_room.closed.connect(top.queue_free)

func _snap_captain() -> void:
	var CL = load("res://scripts/captain_look.gd")
	CL.portrait = null
	var l: Dictionary = CL.clean(GameState.saga.get("look", {}))
	if l.is_empty() or DisplayServer.get_name() == "headless": return
	var v = CL.new()
	add_child(v)
	v.shot.connect(func(t):
		_set_captain_hud_portrait(wardrobe_router.active_portrait_or(t) if is_instance_valid(wardrobe_router) else t)
		if is_instance_valid(market) and market.has_method("refresh"): market.refresh())
	v.snap(l)

# Keep ring, layout and other HUD data untouched. Only the verified active
# generated portrait replaces the captain image, not a pending starter draft.
func _set_captain_hud_portrait(texture: Texture2D)->void:
	if hud_face.is_empty() or not is_instance_valid(hud_face[0]): return
	var face:=hud_face[0] as TextureRect
	if face==null:return
	if texture!=null:face.texture=texture
	else:face.texture=load("res://scripts/faces.gd").hero()

func _build_hud() -> void:
	# Hidden until a trusted, pinned production manifest and ownership are supplied.
	var wardrobe_layer := CanvasLayer.new()
	wardrobe_layer.layer = 25
	add_child(wardrobe_layer)
	wardrobe_router = load("res://scripts/wardrobe_access_router.gd").new()
	wardrobe_layer.add_child(wardrobe_router)
	wardrobe_router.active_portrait_changed.connect(_set_captain_hud_portrait)
	wardrobe_router.selection_requested.connect(func(location:String,_selection:Dictionary,_captured:Dictionary):
		# Only verified cabin Apply is an explicit update on this voyage.
		# New starter captures are saved by the existing New writer.
		if location=="cabin":
			GameState.appearance_hint=wardrobe_router.active_appearance_hint()
			GameState.save_game())
	var layer := CanvasLayer.new()
	add_child(layer)
	# 항해 정보판: 가죽판 위에 초상(금테)·항구 이름·아이콘 숫자. 글자만 떠 있어 배경에 묻히던 것을 바꿈
	hud_panel = PanelContainer.new()
	hud_panel.position = Vector2(56, 14)
	hud_panel.add_theme_stylebox_override("panel", UISkin.plate())
	hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(hud_panel.get_theme_stylebox("panel") as StyleBoxTexture).content_margin_left = 58
	layer.add_child(hud_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	hud_panel.add_child(vb)
	hud_title = Label.new()
	hud_title.add_theme_font_size_override("font_size", 22)
	hud_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.52))
	if L.title_font:
		hud_title.add_theme_font_override("font", L.title_font)
	vb.add_child(hud_title)
	for row in [["speed", "compass", "port"], ["coin", "crate"]]:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 5)
		for k in row:
			var p := UISkin.header_counter(k, "", UISkin.small())
			if k in ["coin", "crate"]:   # 누르면 내 돈·화물칸으로(오너 2026-12-28 01:12)
				p.mouse_filter = Control.MOUSE_FILTER_STOP
				for c in p.get_children(): if c is Control: c.mouse_filter = Control.MOUSE_FILTER_IGNORE
				p.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: _hud_info(k))
			hud_val[k] = p.get_node("Row/V")
			hb.add_child(p)
		if row.has("coin"):
			var settings := UISkin.button(L.t("TITLE_SETTINGS"), "gold", Vector2(76, 44))
			UISkin.header_button(settings, UISkin.small())
			settings.custom_minimum_size.x = 96 if not UISkin.small() else 82
			settings.pressed.connect(open_graphics)
			hb.add_child(settings)
		vb.add_child(hb)
	var face := TextureRect.new()
	face.texture = load("res://scripts/faces.gd").hero()
	hud_face.append(face)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.position = Vector2(21, 19)
	face.size = Vector2(76, 76)
	var fm := ShaderMaterial.new()
	fm.shader = Shader.new()
	fm.shader.code = "shader_type canvas_item; void fragment() { float d = distance(UV, vec2(0.5)); COLOR.a *= smoothstep(0.5, 0.485, d); }"
	face.material = fm
	layer.add_child(face)
	var ring := TextureRect.new()
	ring.texture = load("res://assets/ui/kit/ring.png")
	ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ring.position = Vector2(12, 10)
	ring.size = Vector2(94, 94)
	hud_face.append(ring)
	layer.add_child(ring)
	for n in [hud_panel, face, ring]: n.add_to_group("sea_hud")   # 이야기 장면 동안 잠시 사라지는 것들
	# [모바일 대비] 터치 조작 + 마우스 겸용. 터치 기기에서 마우스 흉내 입력을 켠다.
	touch = load("res://scripts/touch_controls.gd").new()
	layer.add_child(touch)
	touch.dock_pressed.connect(_toggle_dock)
	market = load("res://scripts/market_ui.gd").new()
	market.wardrobe_router = wardrobe_router
	quay_pilot=QuayPilot.new()
	add_child(quay_pilot)
	market.quay_offer=_quay_offer
	market.quay_open=_quay_open
	market.wardrobe_docked = func(): return docked and market.visible and market.port_id == GameState.port_id
	market.visible = false
	layer.add_child(market)
	market.closed.connect(_toggle_dock)
	market.captain_look.connect(_open_captain_look)
	market.harbor_growth.connect(_harbor_growth_changed, CONNECT_DEFERRED)
	ledger_ui = load("res://scripts/ledger_ui.gd").new()
	ledger_ui.wardrobe_router = wardrobe_router
	ledger_ui.captain_look.connect(_open_captain_look)
	layer.add_child(ledger_ui)
	map_ui = load("res://scripts/map_ui.gd").new()
	map_ui.visible = false
	layer.add_child(map_ui)
	map_ui.closed.connect(func(): map_ui.visible = false)
	map_ui.arrived.connect(_on_arrived)
	# 항해 중 선택(상선·봉쇄): 지도 위에 띄우고, 고르는 동안 항해를 멈춘다(원판 VoyageChoice)
	choice_ui = load("res://scripts/choice_ui.gd").new()
	layer.add_child(choice_ui)
	choice_ui.finished.connect(func(): map_ui.voyage.erase("paused"))
	map_btn = UISkin.button("", "paper", Vector2(130, UISkin.HEADER_HEIGHT))
	map_btn.icon = UISkin.icon("map")
	UISkin.header_button(map_btn, UISkin.small())
	map_btn.anchor_left = 1.0
	map_btn.anchor_right = 1.0
	map_btn.offset_left = -290
	map_btn.offset_right = -156
	map_btn.offset_top = 14
	map_btn.offset_bottom = 14 + UISkin.HEADER_HEIGHT
	map_btn.pressed.connect(_open_map)
	layer.add_child(map_btn)
	hud_prompt = Label.new()
	hud_prompt.anchor_left = 1.0
	hud_prompt.anchor_right = 1.0
	hud_prompt.anchor_top = 0.45
	hud_prompt.anchor_bottom = 0.45
	hud_prompt.offset_left = -420
	hud_prompt.offset_right = -30
	hud_prompt.offset_top = 78
	hud_prompt.offset_bottom = 110
	hud_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hud_prompt.add_theme_font_size_override("font_size", 17)
	hud_prompt.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	hud_prompt.add_theme_color_override("font_outline_color", Color(0.1, 0.07, 0.04))
	hud_prompt.add_theme_constant_override("outline_size", 6)
	layer.add_child(hud_prompt)
	# Keep pending voyage choices above the exchange after the map closes.
	layer.move_child(choice_ui, -1)

## 이야기 장면이 3D 무대를 쓸 때(scripts/cinema.gd). "" 이면 원래대로
var cinema: Node3D
func cine(kind: String) -> void:
	if ship == null or cam == null:
		return
	if cinema == null:
		cinema = load("res://scripts/cinema.gd").new()
		cinema.main = self
		add_child(cinema)
	if rendered_port_id != GameState.port_id and kind != "":
		_build_port(GameState.port_id)
	cinema.start(kind)

func _toggle_dock() -> void:
	if is_instance_valid(quay_pilot) and quay_pilot.active:return
	docked = not docked
	ship_speed = 0.0
	if docked:
		near_port = GameState.port_id
		GameState.mark_visit(near_port)
		GameState.remember_prices(near_port)
		market.open(near_port)
	else:
		_refresh_port_growth(GameState.port_id)
		if is_instance_valid(port_root): _refresh_work_site(GameState.port_id)
	market.visible = docked

func _open_map() -> void:
	if is_instance_valid(quay_pilot) and quay_pilot.active:return
	if market.visible:
		return
	# 마을 수업 중에 지도부터 열면 다른 항구에서 고향 이야기가 시작된다.
	# 기존의 '마을은 여기까지, 바로 출항' 선택으로 수업을 먼저 마친다.
	if load("res://scripts/village.gd").live():
		if not docked:
			_toggle_dock()
		else:
			market.open(GameState.port_id)
		return
	map_ui.visible = true
	map_ui.open_map()

# 항해를 마치면 도착항에 정박하고, 이야기 뒤 실제 부두에 내린다.
func _on_arrived(pid: String) -> void:
	map_ui.visible = false
	near_port = pid
	_build_port(pid)
	_refresh_local_weather()
	ship.position = Vector3(0, 0, -200)
	ship_heading = 0.0
	ship_speed = 0.0
	docked = true
	GameState.mark_visit(pid)
	GameState.remember_prices(pid)
	market.open(pid, true)
	market.visible = true

# [모바일 대비] 품질 단계: 폰(안드로이드·iOS)이나 --quality=low 면 그림자·파도 격자·안개를 낮춘다.
var graphics_panel: Control
var sea_defaults := {}

func open_graphics() -> void:
	if is_instance_valid(graphics_panel): return
	graphics_panel = load("res://scripts/gfx_panel.gd").new()
	hud_panel.get_parent().add_child(graphics_panel)

# 최저 설정은 글자·터치 좌표를 유지하고 3차원 화면만 줄인다.
func _apply_sea_graphics() -> void:
	var vp := get_viewport()
	var grade := get_node_or_null("Grade") as CanvasLayer
	if load("res://scripts/quiet.gd").gfx() == "minimum":
		if not sea_defaults.is_empty(): return
		sea_defaults = {"scale": vp.scaling_3d_scale, "msaa": vp.msaa_3d, "aa": vp.screen_space_aa, "shadow": local_sun.shadow_enabled, "fps": Engine.max_fps}
		vp.scaling_3d_scale = 0.55
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		local_sun.shadow_enabled = false
		if grade: grade.visible = false
		Engine.max_fps = 30
	elif not sea_defaults.is_empty():
		vp.scaling_3d_scale = sea_defaults.scale
		vp.msaa_3d = sea_defaults.msaa
		vp.screen_space_aa = sea_defaults.aa
		local_sun.shadow_enabled = sea_defaults.shadow
		Engine.max_fps = sea_defaults.fps
		if grade: grade.visible = true
		sea_defaults.clear()

func _apply_quality() -> void:
	# 작은 화면(폰)에서는 글자·버튼이 반으로 줄지 않게 UI 배율을 올린다.
	var vs := Vector2(DisplayServer.window_get_size())
	if OS.has_feature("mobile") or vs.y < 500.0:
		get_tree().root.content_scale_factor = 1.7
	if quality != "low":
		var gl := CanvasLayer.new()   # 화면 색 보정(HUD 아래)
		gl.layer = 0
		gl.name = "Grade"
		var gr := ColorRect.new()
		var gm := ShaderMaterial.new()
		gm.shader = load("res://shaders/grade.gdshader")
		gm.set_shader_parameter("outdoor_soft", true)
		gr.material = gm
		gr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		gr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gl.add_child(gr)
		add_child(gl)
		return
	for n in find_children("*", "DirectionalLight3D", true, false):
		(n as DirectionalLight3D).directional_shadow_max_distance = 120.0
	Engine.max_fps = 30

## Visual weather follows the actual local/helm/cinema state, not an extra weather roll.
func _tick_weather_visual(delta: float) -> void:
	if not is_instance_valid(cam): return
	var fx = preload("res://scripts/continuous_vfx.gd")
	var cinematic: String = str(cinema.kind) if is_instance_valid(cinema) and cinema.active() else ""
	var event: String = fx.route(local_weather_id, cinematic, helm_visual, helm_weather_id)
	if (is_instance_valid(title_ui) and title_ui.visible and not shot_title) or (is_instance_valid(map_ui) and map_ui.visible):
		event = ""
	if not is_instance_valid(weather_visual):
		if event == "": return
		weather_visual = fx.new()
		weather_visual.name = "ContinuousWeatherVisual"
		cam.add_child(weather_visual)
		_weather_settings_t = 0.0
	_weather_settings_t -= delta
	if _weather_settings_t <= 0.0:
		var settings := L._load_settings()
		_weather_reduced = bool(settings.get("reduced_motion",false)) or bool(settings.get("reduce_motion",false))
		_weather_settings_t = 0.5
	weather_visual.configure(event, quality == "low" or UISkin.small(), load("res://scripts/quiet.gd").gfx(), _weather_reduced)
	if event != "": weather_visual.camera_frustum(cam)

# [자동 화질] 느린 기기(내장 그래픽)에서 2초 평균이 45 아래면 티가 덜 나는 것부터 한 단계씩 끈다. 노트북 실측(인텔 UHD 20프레임)으로 만든 순서.
var auto_tier := 0
var _fps_t := -3.0
var _fps_n := 0
func _process(delta: float) -> void:
	_tick_weather_visual(delta)
	if not sea_defaults.is_empty() or (shot_path != "") or auto_tier >= 5:
		return
	_fps_t += delta
	if _fps_t < 0.0:
		return
	_fps_n += 1
	if _fps_t < 2.0:
		return
	var fps := _fps_n / _fps_t
	_fps_t = -0.8   # 바꾼 뒤 잠깐 쉬고 다시 잰다
	_fps_n = 0
	var goal := 26.0 if Engine.max_fps == 30 else 45.0
	if fps < goal:
		_lower_quality()

func _lower_quality() -> void:
	auto_tier += 1
	var vp := get_viewport()
	match auto_tier:
		1:
			var g := get_node_or_null("Grade")
			if g:
				g.queue_free()
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
		2:
			local_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			local_sun.directional_shadow_max_distance = 170.0
		3:
			vp.scaling_3d_scale = 0.8
		4:
			for n in get_tree().get_nodes_in_group("extra_detail"):
				(n as Node3D).visible = false
		5:
			vp.scaling_3d_scale = 0.62
			local_sun.shadow_enabled = false

func _read_quality() -> void:
	if OS.has_feature("mobile"):
		quality = "low"
	quality = str(L._load_settings().get("quality", quality))  # 시작 화면 설정
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			quality = a.substr(10)

func _port_name(pid := "") -> String:
	return GameState.port_name(pid if pid != "" else near_port)

func _physics_process(delta: float) -> void:
	if is_instance_valid(quay_pilot) and quay_pilot.active:
		quay_pilot.tick(delta)
		return
	if is_instance_valid(wardrobe_router) and wardrobe_router.visible:
		return
	if ship == null:
		return
	if choice_ui and not GameState.voyage_choice.is_empty() and not choice_ui.visible:
		if not map_ui.voyage.is_empty():
			map_ui.voyage["paused"] = true
		choice_ui.open(str(GameState.voyage_choice.kind))
	if built_ship != GameState.ship_id and (cinema == null or not cinema.active()):
		_swap_ship()
	var filming: bool = cinema != null and cinema.active()
	if title_ui and title_ui.visible and not shot_title and not filming:
		return  # 시작 화면이 떠 있는 동안 배를 움직이지 않는다
	if map_ui and not map_ui.visible and not filming:
		_refresh_local_weather()
	var t := Time.get_ticks_msec() / 1000.0
	var throttle := Input.get_axis("throttle_down", "throttle_up")
	var rudder := Input.get_axis("rudder_right", "rudder_left")
	if touch and touch.stick != Vector2.ZERO:
		throttle = touch.stick.y
		rudder = -touch.stick.x
	if shot_path != "" and not shot_market and not shot_ledger:
		throttle = 0.8
		rudder = 0.0 if shot_frames < 100 else 0.12
	if filming:
		rudder = 0.0
	elif not docked:
		ship_speed = move_toward(ship_speed, throttle * 14.0, delta * 4.0)
		ship_heading += rudder * delta * 0.5 * clamp(abs(ship_speed) / 6.0, 0.2, 1.0)
	var fwd := Vector3(-sin(ship_heading), 0, -cos(ship_heading))
	ship.position += fwd * ship_speed * delta
	# 바다 판은 배를 따라 움직인다(셰이더가 세계 좌표로 파도를 그려서 이음매가 없다).
	var ocean := get_node_or_null("Ocean") as Node3D
	if ocean:
		ocean.position = Vector3(snappedf(ship.position.x, 2.0), 0, snappedf(ship.position.z, 2.0))
	# [부력 4점] 뱃머리·고물·좌현·우현 수면 높이로 기울기·높이를 정하고, 스프링으로 부드럽게 따라간다.
	var right := Vector3(cos(ship_heading), 0, -sin(ship_heading))
	var half := ship_length * 0.42
	var hb := float(_wave_height(Vector2(ship.position.x + fwd.x * half, ship.position.z + fwd.z * half), t).h)
	var hs := float(_wave_height(Vector2(ship.position.x - fwd.x * half, ship.position.z - fwd.z * half), t).h)
	var hp := float(_wave_height(Vector2(ship.position.x - right.x * ship_beam * 0.5, ship.position.z - right.z * ship_beam * 0.5), t).h)
	var hr := float(_wave_height(Vector2(ship.position.x + right.x * ship_beam * 0.5, ship.position.z + right.z * ship_beam * 0.5), t).h)
	var target_y := (hb + hs + hp + hr) * 0.25
	target_y += (maxf(maxf(hb, hs), maxf(hp, hr)) - target_y) * 0.45   # 물마루가 뱃전을 덮어 가라앉는 것처럼 보이지 않게(오너 2026-12-28 01:12)
	heave_vel += ((target_y - ship.position.y) * 14.0 - heave_vel * 4.5) * delta
	ship.position.y += heave_vel * delta
	var pitch: float = clamp(atan2(hb - hs, half * 2.0) * 0.9, -0.14, 0.14)
	var roll: float = clamp(atan2(hp - hr, ship_beam) * 0.7 - rudder * ship_speed * 0.006 + lean * 0.16, -0.20, 0.20)
	ship.rotation.x = lerp_angle(ship.rotation.x, pitch, clamp(delta * 3.0, 0.0, 1.0))
	ship.rotation.z = lerp_angle(ship.rotation.z, roll, clamp(delta * 2.5, 0.0, 1.0))
	ship.rotation.y = ship_heading
	# [항적] 0.25초마다 배 고물 위치를 기록해 셰이더가 갈라지는 물길·거품을 그린다.
	trail_timer += delta
	if trail_timer >= 0.25:
		trail_timer = 0.0
		var stern := ship.position - fwd * half
		trail.push_front([stern.x, stern.z, t, abs(ship_speed)])
		if trail.size() > 24:
			trail.resize(24)
	var manual_fx := helm_visual or (not filming and not docked and (map_ui == null or not map_ui.visible) and shot_path == "")
	var cruise := clampf(maxf(ship_speed, 0.0) / (22.0 if helm_visual else 14.0), 0.0, 1.0) if manual_fx else 0.0
	var speed_fx := smoothstep(0.0, 1.0, cruise)
	if ocean_mat:
		var pts: Array = []
		for i in 24:
			if i < trail.size():
				var e: Array = trail[i]
				pts.append(Vector4(e[0], e[1], t - float(e[2]), e[3]))
			else:
				pts.append(Vector4(0, 0, -1, 0))
		ocean_mat.set_shader_parameter("trail", pts)
		ocean_mat.set_shader_parameter("ship_pos", ship.position)
		ocean_mat.set_shader_parameter("ship_fwd", Vector2(fwd.x, fwd.z))
		ocean_mat.set_shader_parameter("ship_speed", abs(ship_speed))
		ocean_mat.set_shader_parameter("manual_wake", speed_fx)
		ocean_mat.set_shader_parameter("ship_len", ship_length)
		ocean_mat.set_shader_parameter("ship_beam", ship_beam)
	if bow_spray:
		bow_spray.emitting = abs(ship_speed) > 2.0
		var k: float = clamp(abs(ship_speed) / 14.0, 0.0, 1.0)
		bow_spray.initial_velocity_min = 1.5 + 2.0 * k
		bow_spray.initial_velocity_max = 2.5 + 4.5 * k
		# 기존 물방울 수는 유지, 고속 수동 항해에만 분사 폭·보이는 크기를 늘린다.
		bow_spray.spread = lerpf(35.0, 43.0, speed_fx)
		bow_spray.scale_amount_min = lerpf(0.32, 0.46, speed_fx) if helm_visual else lerpf(0.5, 0.62, speed_fx)
		bow_spray.scale_amount_max = lerpf(0.74, 0.94, speed_fx) if helm_visual else lerpf(1.3, 1.60, speed_fx)
		bow_spray.lifetime = 0.8 if helm_visual else 1.1
	if filming:
		cinema.drive(delta)
		_hide_hud()
		return
	# 카메라: 배 뒤 비스듬히 위에서 부드럽게 따라간다.
	if shot_path == "":
		cam.fov = lerpf(cam.fov, 55.0 + 8.0 * speed_fx, 1.0 - exp(-maxf(delta, 0.0) * 3.0))
	cam_yaw = lerp_angle(cam_yaw, ship_heading, delta * 1.5)
	var back := Vector3(sin(cam_yaw), 0, cos(cam_yaw))
	var want := ship.position + back * ship_length * lerpf(1.6, 1.45, speed_fx) + Vector3(0, ship_length * lerpf(0.44, 0.39, speed_fx) + sin(t * 0.55) * 0.35, 0) + back.cross(Vector3.UP) * ship_length * 0.35
	cam.position = cam.position.lerp(want, clamp(delta * 3.0, 0.0, 1.0)) if cam.position.length() > 1.0 else want
	cam.look_at(ship.position + Vector3(0, ship_length * 0.12, 0) - back * ship_length * 0.4, Vector3.UP)
	var dist := 1e9
	var near := false
	for P in PORTS:
		var d := Vector2(ship.position.x - P.center.x, ship.position.z - P.center.z - 60).length()
		if d < dist:
			dist = d
	near_port = GameState.port_id
	near = dist < 90.0
	hud_title.text = _port_name()
	hud_val.speed.text = "%.1f kn" % (abs(ship_speed) * 1.94)
	hud_val.compass.text = "%03d°" % int(fposmod(-rad_to_deg(ship_heading), 360.0))
	hud_val.port.text = "%d m" % int(dist)
	hud_val.coin.text = str(GameState.coins)
	hud_val.crate.text = "%d/%d" % [GameState.cargo_used(), GameState.cargo_cap()]
	if touch: touch.visible = true
	if ledger_ui: ledger_ui.visible = true
	hud_prompt.visible = true
	hud_prompt.text = L.t("DOCK_PROMPT", {"port": _port_name()}) if near and not docked else (L.t("DOCKED_PROMPT", {"port": _port_name()}) if docked else "")
	if market and market.visible:
		hud_prompt.text = ""
	hud_title.visible = not (market and market.visible) and not (ledger_ui and ledger_ui.open) and not (map_ui and map_ui.visible)
	if map_btn:
		map_btn.text = L.t("MAP_OPEN")
		map_btn.visible = not (market and market.visible) and not (map_ui and map_ui.visible)
	hud_panel.visible = hud_title.visible
	for c in hud_face:
		c.visible = hud_title.visible
	# 교역소가 열려 있으면 장부 버튼을 숨긴다(창의 닫기 버튼과 겹치지 않게, 한 화면 한 창)
	if ledger_ui and ledger_ui.toggle:
		if market and market.visible and ledger_ui.open and shot_path == "": ledger_ui.set_open(false)   # 교역소가 열리면 장부는 덮는다(한 화면 한 창)
		ledger_ui.toggle.visible = not (market and market.visible)
	if touch:
		touch.set_dock_visible((near or docked) and not (market and market.visible), L.t("UNDOCK") if docked else L.t("DOCK"))
	if Input.is_action_just_pressed("dock") and (near or docked):
		_toggle_dock()
	if shot_path != "":
		shot_frames += 1
		if shot_market and shot_frames == 20 and not docked:
			ship.position = Vector3(0, 0, -200)
			GameState.buy("lisbon", "salt", 3)
			_toggle_dock()
		if not shot_market and not shot_ledger and shot_frames == 3 and ledger_ui:
			ledger_ui.set_open(false)
		if shot_invest and shot_frames == 30:
			GameState.coins = 2500
			GameState.invest(1000)
			market.tab = "port"
			market.refresh()
		if shot_haggle != "" and shot_frames == 30:  # 촬영: 흥정 회전판(spin/win/lose)
			var hg = market._open_haggle("pepper")
			if hg:
				hg.call_deferred("debug_state", shot_haggle)
		if shot_detail and shot_frames == 30:  # 촬영: 상품 하나 상세(폰은 격자 대신 상세)
			market.sel_gid = "pepper"
			market.qty = 3
			market.refresh()
		if shot_permit and shot_frames == 30:  # 촬영: 리스본 길드 허가증 의뢰(4개 납품한 상태)
			var pqq: Dictionary = GameState.permit_quest("lisbon")
			GameState.cargo = {str(pqq.goodId): 4}
			GameState.permit_turn_in()
			GameState.cargo[str(pqq.goodId)] = 2
			market.tab = "port"
			market.refresh()
			if DisplayServer.window_get_size().x < 1000:  # 폰 촬영: 의뢰 본문까지 내려서 보이기
				market.scroll.scroll_vertical = 150
		if shot_foreign and shot_frames == 30:  # 촬영: 런던(외국) 교역소 — 특산품 잠금·관세
			GameState.cargo = {"pepper": 10, "salt": 6, "sugar": 3}
			GameState.basis = {"pepper": 30.0, "salt": 13.0, "sugar": 60.0}
			market.open("london")
			GameState.sell("london", "pepper", 4)
			market.refresh()
			market._act("")
		if shot_quest and shot_frames == 30:
			GameState.port_id = "porto"
			GameState.cargo = {"salt": 6}
			market.open("porto")
			market.tab = "quest"
			market.refresh()
			if shot_quest_scene != "":
				var sq := Quests.by_id("pr_portugal_1")
				var sr: Array = []
				if shot_quest_scene == "end":
					GameState.quest_turn_in("pr_portugal_1")
					sr = GameState.quest_claim("pr_portugal_1")
				market._quest_scene(sq, shot_quest_scene, sr)
		if shot_quest_scene != "" and shot_frames == 140 and market.scene_node:
			market.scene_node.finish_now()
		if shot_yard and shot_frames == 30:
			GameState.coins = 3000
			GameState.license = 1
			market.tab = "yard"
			market.refresh()
		if shot_market and shot_frames == 25 and ledger_ui:
			ledger_ui.set_open(false)
		if shot_ledger and shot_frames == 20:
			# 튜토리얼 한 바퀴를 실제 규칙으로 실행: 리스본 후추 5개 → 런던 입항 → 판매
			GameState.buy("lisbon", "pepper", 5)
			GameState.day += 3
			GameState.port_id = "london"
			GameState.mark_visit("london")
			GameState.sell("london", "pepper", 5)
			GameState.grant_card("zoo_orca", "voyage", [])  # 촬영: 도감 한 줄 보이게
			ledger_ui.set_open(true)
			ledger_ui.refresh()
		if shot_map and shot_frames == 15:
			ledger_ui.set_open(false)
			_open_map()
			map_ui.selected = "london"
			map_ui._refresh_text()
			map_ui.queue_redraw()
			if shot_grow:  # 촬영: 100일 만에 리스본 재입항(투자 1000)했을 때 원판 성장·세금 문구
				GameState.harbor = {"lisbon": 1000}
				GameState.harbor_seen = {"lisbon": 0}
				GameState._grow_port = "london"
				GameState.day = 100
				var gl: Array = []
				for m in GameState.harbor_grow():
					gl.append(L.t(m[0], m[1]))
				map_ui.log_label.text = "\n".join(gl)
		if shot_port and shot_frames < 140:
			ship.position = Vector3(10, 0, -175)  # 항구 가까이(항구 3D 검사용)
			ship_speed = 0.0
		if shot_choice and shot_frames == 10:
			ledger_ui.set_open(false)
			_open_map()
			GameState.voyage_choice = {"kind": "merchant", "amount": 85}
		if shot_choice and shot_frames == 60:
			choice_ui._pick(1)
		if shot_battle and shot_frames == 10:
			ledger_ui.set_open(false)
			_open_map()
			map_ui.naval.start(Combat.lcg(4242))
		if shot_battle and shot_frames == 40:
			map_ui.naval.skip_to_end()
		if shot_frames == 150:
			var img := get_viewport().get_texture().get_image()
			img.save_png(shot_path)
			get_tree().quit()

# 촬영 전용: 탐험 장소 한 곳을 눈높이에서 본다. 발견·보상 규칙은 아직 옮기지 않아 게임 메뉴에는 없다.
func _shot_explore(site_id: String) -> void:
	var S = load("res://scripts/explore_scene.gd")
	var site: Dictionary = {}
	for e in Explore.data().sites:
		if str(e.id) == site_id:
			site = e
	if site.is_empty():
		push_error("탐험 장소 없음: " + site_id)
		return
	for c in get_children():
		if c is CanvasLayer and c.name != "Grade":
			(c as CanvasLayer).visible = false
		elif c is Node3D and not (c is Light3D):
			(c as Node3D).visible = false
	set_physics_process(false)
	var ex: Node3D = S.new()
	add_child(ex)
	ex.build(site, PortCity.Land.spec(str(site.port)), quality == "low")
	local_environment.fog_density = 0.005
	local_sun.rotation_degrees = Vector3(-38, 130, 0)
	local_sun.directional_shadow_max_distance = 90.0
	var y: float = ex.ground(ex.path_x(8.0), 8.0)
	cam.fov = 62.0
	cam.position = Vector3(ex.path_x(8.0), y + 2.0, 8.0)
	cam.look_at(Vector3(ex.path_x(-16.0) - 1.5, y + 1.7, -16.0))
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	if shot_path != "":
		get_viewport().get_texture().get_image().save_png(shot_path)
	get_tree().quit()


## 바다에서 위 아이콘을 누르면 그 자리에서 작은 판으로 보여 준다
var info_pop: Control
func _hud_info(k: String) -> void:
	if is_instance_valid(info_pop):
		info_pop.queue_free()
		return
	Sfx.play("paper", -4.0)
	var nar := UISkin.small()
	info_pop = ColorRect.new()
	info_pop.color = Color(0.03, 0.02, 0.01, 0.45)
	info_pop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	info_pop.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: info_pop.queue_free())
	hud_panel.get_parent().add_child(info_pop)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UISkin.card(nar))
	p.custom_minimum_size.x = 340 if nar else 460
	info_pop.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var h := Label.new()
	h.text = L.t("CI_" + k.to_upper())
	h.add_theme_font_size_override("font_size", 19 if nar else 26)
	h.add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
	v.add_child(h)
	var fa: Array = []
	var d: Dictionary = GameState.Saga.drama()
	if k == "coin":
		fa.append(["coin", str(GameState.coins)])
		if not d.is_empty() and not d.paid:
			fa.append(["quest", L.t("CI_DEBT") + " " + str(int(d.debt))])
			fa.append(["day", "D-%d" % maxi(0, int(d.deadline) - GameState.day), int(d.deadline) - GameState.day < 7])
	else:
		fa.append(["crate", "%d / %d" % [GameState.cargo_used(), GameState.cargo_cap()]])
		for g in GameState.cargo: if int(GameState.cargo[g]) > 0: fa.append([load("res://scripts/good_icon.gd").texture3d(str(g), GameState.port_id, false), "%s ×%d" % [GameState.good_name(str(g)), int(GameState.cargo[g])]])
	v.add_child(UISkin.facts(fa))
	var g: Dictionary = GameState.Saga.guide()
	if k == "coin" and not g.is_empty():
		var b := Label.new()
		b.text = str(g.text)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size.x = 300 if nar else 410
		b.add_theme_font_size_override("font_size", 14 if nar else 18)
		b.add_theme_color_override("font_color", Color(0.36, 0.25, 0.14))
		v.add_child(b)
	var x := UISkin.button(L.t("CLOSE"), "paper", Vector2(110, 44))
	x.pressed.connect(func(): info_pop.queue_free())
	v.add_child(x)
	p.reset_size()
	(func(): if is_instance_valid(p): p.position = (info_pop.size - p.size) * 0.5).call_deferred()


func _shot_ui(what: String) -> void:
	if what in ["house_quest_interior", "house_quest_exterior", "room_home", "room_home_edit", "room_home_big"]:
		await _shot_home(what)
		return
	if what == "asset_catalog":
		await _shot_asset_catalog()
		return
	if what=="wardrobe":
		_shot_wardrobe()
		return
	set_physics_process(what in ["drama", "story", "village_end"])
	var ids: Array = Explore.data().cards.keys()
	for i in 260:   # 도감이 어느 정도 찬 상태로
		var id := str(ids[(i * 37) % ids.size()])
		GameState.discovered[id] = true
		GameState.card_origins[id] = {"portId": "lisbon", "day": i * 9, "method": "explore", "siteId": str(Explore.where(id).id)}
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var wait := 40
	if what.begins_with("codex") or what == "flip":
		var c = load("res://scripts/codex_ui.gd").new()
		layer.add_child(c)
		c.open(str(ids[37]) if what != "codex" else "")
		if what == "flip":
			for i in 8:
				await get_tree().process_frame
			c.turning = true
			c.live[1].queue_free()
			var under: Control = c._page(c.at + 1, 1)
			under.position = Vector2(c.pw, 0)
			c.book.add_child(under)
			c.book.add_child(c.flip)
			c.flip.start(await c._snap(c._page(c.at, 1)), await c._snap(c._page(c.at + 1, 0)), true, c.pw)
			c.flip.turn = 0.38
	elif what == "reward":
		var r = load("res://scripts/reward_scene.gd").new()
		layer.add_child(r)
		var k := "site_belem_tower"
		var cd: Dictionary = GameState.card_def(k)
		r.play({"title": L.t("RW_FOUND"), "name": GameState.card_name(k), "rarity": "Legendary", "rarity_name": GameState.rarity_name("Legendary"), "desc": GameState.card_desc(k), "icon": UISkin.icon("column"), "why": Explore.why_at(k, str(Explore.where(k).name)), "coins": int(cd.coins), "fame": int(cd.fame), "xp": 45})
		r.tw.custom_step(30.0)
	elif what.begins_with("explore_walk"):   # 촬영: 함께 걷기(영상). explore_walk_fight 면 끝에서 싸움까지
		GameState.discovered.clear()
		var es: Dictionary = Explore.at("lisbon")[3]
		var ev = load("res://scripts/explore_view.gd").new()
		layer.add_child(ev)
		ev.open(GameState.explore_begin(es, func(): return 0.1))
		GameState.no_fight = not what.ends_with("fight")
		for i in 3: get_tree().create_timer(3.0 + i * 6.0).timeout.connect(func(): if is_instance_valid(ev): ev._go())
		wait = 100000
	elif what == "explore":
		GameState.discovered.clear()
		var s: Dictionary = Explore.at("lisbon")[3]
		var v = load("res://scripts/explore_view.gd").new()
		layer.add_child(v)
		v.open(GameState.explore_begin(s, func(): return 0.1))
		wait = 14
	elif what.begins_with("legend_") and what != "legend_cards":   # 촬영: 바다 전설(legend_<id> · 끝에 _hit 공격 순간 · _long 영상)
		var lid := what.trim_prefix("legend_").trim_suffix("_long").trim_suffix("_hit")
		var turn := 0
		if lid.length() > 3 and lid[-2] == "p" and lid[-3] == "_":   # legend_<id>_p2: 둘째 공격 장면
			turn = int(lid[-1])
			lid = lid.left(-3)
		GameState.no_save = true
		GameState.ship_id = "caravel"
		GameState.hull = int(GameState.ship_def().hull)
		GameState.crew = int(GameState.ship_def().crew)
		GameState.careers.battle.level = 10
		seed(7)
		_open_map()
		await get_tree().process_frame
		map_ui.naval.start_legend(lid, true, Combat.lcg(4242))
		set_physics_process(true)
		var nv: Control = map_ui.naval
		nv.foe.position = ship.position + Vector3(56, 0, -8)
		ship_heading = 0.1
		nv.foe_h = PI * 0.5
		nv.next_hit = 1e9 if not what.contains("_hit") and not what.contains("_long") else 2.6
		var n := 620 if what.contains("_long") else 100
		if turn > 0:
			nv.rules.b.f.hull = float(nv.rules.b.f.maxHull) * [1.0, 0.6, 0.35, 0.12][turn - 1]
			nv.next_hit = 2.4
			n = 165
		for i in n:
			if what.contains("_long") and i % 70 == 69:   # 옆면이 맞으면 쏜다
				nv._down("fire")
			if what.contains("_long") and i % 70 == 30 and nv.hold != "": nv._up("fire")
			if what.contains("_long") and i == 300:
				nv.rules.b.f.hull = float(nv.rules.b.f.maxHull) * 0.38
			if what.contains("_long") and i == 520:
				nv._end(["a", "sunk"])
			if what.contains("_hit") and nv.warn.has("t") and float(nv.warn.t) < 0.10: break
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(shot_path)
		get_tree().quit()
		return
	elif what == "gfx":   # 촬영: 그림 설정 창
		layer.add_child(load("res://scripts/gfx_panel.gd").new())
		wait = 8
	elif what.begins_with("walk"):   # 촬영: walk(VIEW=0~2, AT=x,z, YAW=도, NAT)
		GameState.new_game(OS.get_environment("NAT") if OS.has_environment("NAT") else "portugal")
		set_physics_process(true)
		_build_port(GameState.port_id)
		market.visible = true
		market.open(GameState.port_id)
		market.open_walk()
		var wk: Control = market.walk
		wk.mode = int(OS.get_environment("VIEW"))
		if OS.has_environment("AT"):
			var aw := OS.get_environment("AT").split(",")
			wk.hero.position = Vector3(float(aw[0]), wk.ground(float(aw[0]), float(aw[1])), float(aw[1]))
		wk.yaw = deg_to_rad(float(OS.get_environment("YAW")))
		wk.hero.rotation.y = wk.yaw + PI
		if OS.has_environment("TODO"): wk._todo()
		if OS.has_environment("GO"):   # 검사: 고른 곳까지 저절로 걸어가 닿는가
			for id in OS.get_environment("GO").split(","):
				wk.chosen = id
				wk._aim()
				wk.auto = true
				var n0 := 0
				while wk.auto and n0 < 3000:
					wk._process(0.05)
					n0 += 1
				print("GO ", id, " 걸린 초=", n0 * 0.05, " 닿음=", wk.near.get("id", ""), " ", wk.hero.position)
			get_tree().quit()
			return
		wait = int(OS.get_environment("PAGE")) if OS.has_environment("PAGE") else 50
	elif what.begins_with("fest"):   # 촬영: fest(NAT=나라, JOY=0~1)
		GameState.new_game(OS.get_environment("NAT") if OS.has_environment("NAT") else "portugal")
		set_physics_process(true)
		var fv = load("res://scripts/festival.gd")
		GameState.day = int(fv._table(GameState.port_id)[0].day)
		_build_port(GameState.port_id)
		market.visible = true
		market.open(GameState.port_id)
		var fw: Control = load("res://scripts/festival_view.gd").new()
		market._open_view(fw)
		fw.open(GameState.port_id)
		fw.joy = float(OS.get_environment("JOY")) if OS.has_environment("JOY") else 0.8
		fw.clock = 2.0
		wait = int(OS.get_environment("PAGE")) if OS.has_environment("PAGE") else 40
	elif what.begins_with("world_"):   # 촬영: world_port·world_people — 세상이 켜진 뒤의 항구
		GameState.new_game("portugal")
		GameState.Race.live = true
		GameState.harbor["lisbon"] = 999999
		GameState.Academy.st().tech["lisbon"] = {"astronomy": 6}
		GameState.coins = 9000
		for i in 700:
			GameState.day += 1
			GameState.World.tick([])
			if GameState.World.here().size() >= 1 and GameState.World.active().any(func(a): return GameState.World.can_aid(a)): break
		set_physics_process(true)
		market.visible = true
		market.open("lisbon")
		market.tab = what.get_slice("_", 1)
		market.refresh()
		if OS.has_environment("SCROLL"):
			for i in 4: await get_tree().process_frame
			var sc: Node = market.list
			while sc and not sc is ScrollContainer: sc = sc.get_parent()
			if sc: (sc as ScrollContainer).scroll_vertical = int(OS.get_environment("SCROLL"))
		wait = int(OS.get_environment("PAGE")) if OS.has_environment("PAGE") else 40
	elif what.begins_with("crewboard"):   # 촬영: 동료 배치판
		GameState.new_game("portugal")
		market.visible = true
		market.open("lisbon")
		for q in GameState.Saga.data().companions.slice(3, 6): GameState.saga.companions.append(str(q.id))
		if GameState.saga.companions.size() > 1: GameState.Saga.seat(str(GameState.saga.companions[0]), str(GameState.Saga.data().seat.get(str(GameState.saga.companions[0]), "helm")))
		GameState.Saga.seat(str(GameState.saga.companions[1]), "boatswain")
		var bd: Control = market._board()
		bd.chosen = str(GameState.saga.companions[-1])
		bd._refresh()
	elif what.begins_with("puppy"):   # 촬영: puppy_<몇 틀 뒤>
		GameState.new_game("portugal")
		market.visible = true
		market.open("lisbon")
		var pv: Control = market._puppy()
		for hn in [hud_panel, hud_prompt, map_btn, touch, ledger_ui] + hud_face:
			if hn: hn.visible = false
		if not what.contains("wait"): pv.auto = true
		wait = int(OS.get_environment("PAGE")) if OS.has_environment("PAGE") else 60
	elif what.begins_with("cine_"):   # 촬영: cine_<무대>
		for hn in [hud_panel, hud_prompt, map_btn, touch, ledger_ui] + hud_face:
			if hn: hn.visible = false
		set_physics_process(true)
		cine(what.trim_prefix("cine_"))
		wait = int(OS.get_environment("PAGE")) if OS.has_environment("PAGE") else 150
	elif what.begins_with("room_"):   # 촬영: room_home · room_tavern[_pick]
		for q: String in GameState.data.Ports:
			if what.ends_with("_" + q): GameState.port_id = q
		if not docked: _toggle_dock()
		var rv: Control = market.open_room(what.get_slice("_", 1))   # room_tavern_<항구>
		if what.contains("menu"): rv._menu()
		if what.contains("edit") or what.contains("big"):
			for c in GameState.Homes.data().decor.slice(0, 14): GameState.Homes.here(GameState.port_id).decor.append(str(c.id))
			if what.contains("big"): GameState.Homes.here(GameState.port_id).merge({"type": "timber_house", "facilities": {"kitchen": 2, "garden": 2, "map_table": 2, "display_case": 2, "workbench": 1, "beehive": 3}}, true)
			rv._rebuild()
		if what.contains("edit"): rv._edit()
		if what.contains("pick"): rv.pick(["TB_PAIRS", "TB_DUEL", "TB_LINEUP"], func(_i): pass)
	elif what.begins_with("folk"):   # 촬영: 부두 주민(folk · folk_work · folk_port_<항구> · 끝에 _long 이면 영상)
		if what.contains("_lv"):
			PortCity.force = int(what.get_slice("_lv", 1).left(1))
			_build_port(GameState.port_id)
		for c in get_children():
			if c is CanvasLayer and c.name != "Grade": c.visible = false
		for p in ["korea", "malabar", "china", "ottoman", "japan", "swahili", "england"]:
			if what.contains(p):
				for q in GameState.data.Ports:
					if str(GameState.data.Ports[q].get("country", "")) == p:
						GameState.port_id = q
						_build_port(q)
						break
		for q: String in GameState.data.Ports:   # folk_port_<항구 이름표>_
			if what.contains("port_" + q + "_"): GameState.port_id = q; _build_port(q); break
		if what.contains("great"):   # 촬영: folk_great(_korea …) — 큰 건물 다섯이 선 항구
			GameState.Academy.st()["built"] = {GameState.port_id: {"museum": 1, "observatory": 1, "laboratory": 1, "gallery": 1, "hall": 1}}
			PortCity.force = 4
			_build_port(GameState.port_id)
		var fc := Camera3D.new()
		add_child(fc)
		fc.fov = 42
		fc.current = true
		var at := Vector3(0, 2.5, -260)
		var path := [at + Vector3(-16, 3.2, 21), at + Vector3(-2, 1.0, 4), at + Vector3(2, 3.0, 20), at + Vector3(6, 1.0, 4)]
		if what.contains("work"): path = [at + Vector3(20, 2.2, 13), at + Vector3(27, 0.9, 3), at + Vector3(24, 2.0, 10), at + Vector3(28, 0.9, 3)]
		if what.contains("_lv"):   # 촬영: 발전도
			var lv := int(what.get_slice("_lv", 1).left(1))
			quay_ground.set_shader_parameter("level", float(lv))
			var old: Node = port_growth_root.get_node("Stalls")
			for q in old.get_children(): q.free()
			old.build(GameState.port_id, lv, false)
		if what.contains("air"): path = [at + Vector3(-60, 165, 120), at + Vector3(0, 0, -170), at + Vector3(-60, 165, 120), at + Vector3(0, 0, -170)]   # 하늘에서 도시와 들판 전체
		if what.contains("town"): path = [at + Vector3(-34, 24, -34), at + Vector3(14, 5, -92), at + Vector3(-34, 24, -34), at + Vector3(14, 5, -92)]   # 집과 시설 가까이
		if what.contains("back"): path = [at + Vector3(-110, 60, -150), at + Vector3(20, 5, -300), at + Vector3(-110, 60, -150), at + Vector3(20, 5, -300)]   # 성 밖 들과 내륙 길
		if what.contains("far"): path = [at + Vector3(-70, 40, 95), at + Vector3(6, 4, -70), at + Vector3(-70, 40, 95), at + Vector3(6, 4, -70)]
		if what.contains("wide"): path = [at + Vector3(-34, 13, 30), at + Vector3(2, 0, -8), at + Vector3(-34, 13, 30), at + Vector3(2, 0, -8)]
		if what.contains("shop"): path = [at + Vector3(16.8, 2.3, -8.6), at + Vector3(21.2, 1.0, -15.5), at + Vector3(16.8, 2.3, -8.6), at + Vector3(21.2, 1.0, -15.5)]
		if what.contains("carry"): path = [at + Vector3(-15, 1.7, 14), at + Vector3(-12.5, 1.0, 8), at + Vector3(-5, 1.7, 15), at + Vector3(-2, 1.0, 9)]
		var n := 420 if what.contains("_long") else (150 if what.contains("carry") else 60)
		for f in port_root.get_children():
			if f.name == "PortFolk": f.want = 8 if what.contains("carry") else 18
		if what.contains("see"):   # 일꾼 여섯을 가까이서 한 장에
			var crew: Node3D = port_root.get_node("PortFolk")
			fc.position = at + Vector3(0, 2, 16)
			fc.look_at(at)
			for i in 60: await get_tree().process_frame
			var sheet := Image.create(1920, 1080, false, Image.FORMAT_RGB8)
			var jobs := [0, 3, 4, 6, 8, 9]
			for j in 6:
				for i in 14:
					var m: Node3D = crew.folk[jobs[j]].m
					fc.position = m.global_position + m.global_basis.orthonormalized() * Vector3(2.2, 0, 2.6) + Vector3(0, 1.5, 0)
					fc.look_at(m.global_position + Vector3(0, 0.95, 0))
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				var im := get_viewport().get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				var w := im.get_height() * 640 / 540
				var cut := im.get_region(Rect2i((im.get_width() - w) / 2, 0, w, im.get_height()))
				cut.resize(640, 540)
				sheet.blit_rect(cut, Rect2i(0, 0, 640, 540), Vector2i((j % 3) * 640, (j / 3) * 540))
			sheet.save_png(shot_path)
			get_tree().quit()
			return
		for i in n:
			var k := smoothstep(0.0, 1.0, float(i) / n)
			fc.position = path[0].lerp(path[2], k)
			fc.look_at(path[1].lerp(path[3], k))
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(shot_path)
		get_tree().quit()
		return
	elif what.begins_with("land"):   # 촬영: 지상전(land 무리 · land_boss 두목 · land_long 영상용)
		GameState.saga["pet"] = {"name": "몽이", "coat": 1, "day": 1}
		GameState.discovered.clear()
		GameState.saga.captain = "선장"
		GameState.saga.companions = ["n_korea"]
		GameState.saga["mastery"] = {"rapier": 800}
		var st: Dictionary = (Explore.at("lisbon")[0] as Dictionary).duplicate()
		st["minLevel"] = 3 if what.contains("boss") else 2
		st["days"] = 1
		var vb = load("res://scripts/explore_view.gd").new()
		layer.add_child(vb)
		vb.open({"site": st, "card": str(st.pool[0]), "beast": what.get_slice("_", 1) if what.get_slice("_", 1) in ["wolf", "tiger", "lion", "bear", "jaguar", "boar", "troll", "oni", "minotaur", "cyclops", "golem", "rakshasa", "draugr", "ghoul", "tengu"] else ""})
		vb.z = vb.goal_z
		if str(vb.run.beast) != "": vb.ex.theme = "zoo" if vb.run.beast in ["wolf", "tiger", "lion", "bear", "jaguar", "boar"] else "relic"
		vb._go()
		vb.war.bot = true
		vb.war.ult = 100.0 if what.contains("ult") else 40.0
		wait = 700 if what.contains("long") else (110 if not what.contains("ult") else 100)
		if OS.has_environment("WAIT"): wait = int(OS.get_environment("WAIT"))
		if OS.has_environment("PROF"):   # 검사: 지상전 한 틀에 드는 계산 시간(ms)
			for i in 40: await get_tree().process_frame
			var tell := func(tag: String) -> void:
				var sum := 0.0
				for i in 60:
					await get_tree().process_frame
					sum += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
				print("PROF ", tag, " ", snappedf(sum / 60.0, 0.01), "ms nodes=", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)))
			await tell.call("all")
			var men: Array = [vb.war.hero] + vb.war.foes.map(func(e): return e.man)
			if vb.war.mate.has("man"): men.append(vb.war.mate.man)
			var t0 := Time.get_ticks_usec()
			for i in 30: vb.war._process(0.0001)
			print("PROF war_script ", (Time.get_ticks_usec() - t0) / 30000.0)
			for fn in [["_auto", []], ["_hero", [0.0001]], ["_foe0", []], ["_ally", [0.0001]], ["_dog", [0.0001]], ["_things", [0.0001]], ["_apart", []], ["_eyes", []], ["_ground_life", []], ["_place_cam", [0.1]], ["_panel", []], ["_watch", []]]:
				t0 = Time.get_ticks_usec()
				for i in 30:
					if fn[0] == "_foe0":
						for e in vb.war.foes: vb.war._foe(e, 0.0001)
					else: vb.war.callv(fn[0], fn[1])
				print("PROF   ", fn[0], " ", snappedf((Time.get_ticks_usec() - t0) / 30000.0, 0.001))
			t0 = Time.get_ticks_usec()
			for i in 30: for m in men: if m.has_method("_process"): m._process(0.0001)
			print("PROF men_script ", (Time.get_ticks_usec() - t0) / 30000.0, " n=", men.size())
			t0 = Time.get_ticks_usec()
			for i in 30: for m in men: if m.get("body") and m.body and m.body.has_method("_process"): m.body._process(0.0001)
			print("PROF body ", (Time.get_ticks_usec() - t0) / 30000.0)
			for m in men: m.process_mode = Node.PROCESS_MODE_DISABLED
			await tell.call("men off")
			vb.life.process_mode = Node.PROCESS_MODE_DISABLED
			await tell.call("life off")
			vb.ex.process_mode = Node.PROCESS_MODE_DISABLED
			await tell.call("scene off")
			get_tree().quit()
			return
	elif what == "mylook":   # 촬영: 꾸민 선장의 초상이 화면에 쓰이는지
		var CLs = load("res://scripts/captain_look.gd")
		var lks: Dictionary = load("res://scripts/human.gd").for_nation("ottoman")
		lks.beard = "full"
		GameState.saga["look"] = CLs.pack(lks)
		_snap_captain()
		wait = 40
	elif what.begins_with("captain"):   # 촬영: captain_face·captain_hair… — 선장 꾸미기 화면
		var rm: Control = load("res://scripts/human_room.gd").new()
		layer.add_child(rm)
		var ex := {"captain_hair": {"type": "east_asia", "skin": 1, "hair_col": "black", "hair": "sangtu", "outfit": "joseon", "shoes": "shoes_low"}, "captain_cloth": {"sex": "f", "hair": "braid01", "outfit": "voyager", "hat": "beret"}, "captain_job": {"beard": "full", "arms": "matchlock_musket", "hat": "beret", "outfit": "merchant"}}
		rm.tab = what.get_slice("_", 1)
		rm.zoom_to = 1.0 if rm.tab in ["face", "detail", "hair"] else 0.0
		rm.zoom = rm.zoom_to
		rm.open(ex.get(what, {"beard": "full"}))
		wait = 12
	elif what in ["nation", "drama"]:
		GameState.new_game("korea" if what == "nation" else "venice")
		var op: Control = load("res://scripts/opening_ui.gd").new()
		op.pick = GameState.nation_id
		layer.add_child(op)
		if what == "drama":
			op._start()
			for i in 30:   # 첫 쪽이 다 뜬 뒤에 넘긴다
				await get_tree().process_frame
			var sc: Control = null
			for ch in op.get_children():
				if ch.has_method("_finish_line"):
					sc = ch
			sc._show(int(OS.get_environment("PAGE")) if OS.has_environment("PAGE") else 5)
			sc._finish_line()
			for i in 4:
				await get_tree().process_frame
			if cinema:
				cinema.t = 9.0   # 촬영: 장면이 무르익은 때로
			wait = 14
	elif what.begins_with("found_"):   # 촬영: found_분류-분류-… — 발견 장면을 5.5초씩 이어 튼다
		_show_found(Array(what.trim_prefix("found_").split("-")), layer)
		wait = int(OS.get_environment("PAGE")) if OS.has_environment("PAGE") else 100000
	elif what.begins_with("reveal_"):   # 촬영: reveal_진행(0~1.2) — 지식카드 분류 22가지 발견 연출 모아 보기
		var FX = load("res://scripts/reveal_fx.gd")
		var g := GridContainer.new()
		g.columns = 5
		layer.add_child(g)
		var l: Array = []
		for f in FX.KIND:
			var c := TextureRect.new()
			var v := SubViewport.new()
			v.size = Vector2i(400, 225)
			v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			c.add_child(v)
			c.texture = v.get_texture()
			c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			c.custom_minimum_size = Vector2(252, 141)
			g.add_child(c)
			var bg := ColorRect.new()
			bg.color = Color(0.07, 0.06, 0.09)
			bg.size = v.size
			v.add_child(bg)
			var card := ColorRect.new()
			card.color = Color(0.20, 0.13, 0.09)
			card.size = Vector2(81, 111)
			card.position = Vector2(79, 61)
			v.add_child(card)
			var x = FX.new()
			v.add_child(x)
			x.start(f, Rect2(card.position, card.size))
			v.move_child(x, 1)
			v.add_child(x.front)
			x.set_process(false)
			x.t = float(what.get_slice("_", 1)) * FX.SECONDS
			var t := Label.new()
			t.text = f
			t.add_theme_font_size_override("font_size", 13)
			v.add_child(t)
	elif what.begins_with("chart_"):   # 촬영: chart_경도_위도_폭[_해역번호][_all]
		var a := what.split("_")
		for pid in ["london", "genoa", "istanbul", "alexandria", "elmina", "calicut", "havana"]: GameState.mark_visit(pid)
		if what.ends_with("_all"):
			for pid in GameState.data.Ports: GameState.mark_visit(pid)
		_open_map()
		map_ui.view_center = ChartView.merc(float(a[1]), float(a[2]))
		map_ui.view_span = float(a[3])
		if a.size() > 4 and a[4].is_valid_int():
			map_ui.zone_box.visible = true
			map_ui._pick_zone(int(a[4]))
		map_ui.queue_redraw()
	elif what.begins_with("work_"):   # 촬영: work_<plant|tend|harvest|orchard|craft|cook>_<물건>
		GameState.new_game("korea" if what.ends_with("rice") else "portugal")
		set_physics_process(true)
		market.visible = true
		market.open(GameState.port_id)
		var wk := what.split("_")
		GameState.saga["look"] = load("res://scripts/captain_look.gd").pack(load("res://scripts/persona.gd").look("hero/%s_0%d.webp" % [GameState.nation_id, 5 if wk[1] in ["craft", "tend"] else 1]))
		market._work({"kind": wk[1], "good": wk[2].replace("-", "_"), "from": "timber", "ings": ["fish", "salt", "olive_oil"], "title": "%s · %s" % [L.t("LF_SHOP") if wk[1] == "craft" else L.t("LF_COOK") if wk[1] == "cook" else L.t("FM_" + wk[1].to_upper().replace("ORCHARD", "HARVEST")), GameState.good_name(wk[2])], "life": "harvest", "done": func(): return ["", {}]})
		market.get_child(market.get_child_count() - 1).auto = true
		wait = int(OS.get_environment("PAGE")) if OS.has_environment("PAGE") else 75
	elif what.begins_with("site_"):   # 촬영: site_나라_진행(%) — 나라 사업 공사장
		var sn := what.get_slice("_", 1) if what.count("_") == 2 else what.trim_prefix("site_").rsplit("_", true, 1)[0]
		GameState.new_game(sn)
		GameState.port_id = GameState.start_port(sn)
		var goal := float(what.rsplit("_", true, 1)[1]) / 100.0
		var ws: Array = GameState.Post.data().works[sn].stages
		var wk0: Dictionary = GameState.Post.work(sn)
		wk0.stage = mini(int(goal * 3.0), 3)
		if wk0.stage < 3: wk0.got = int((goal * 3.0 - wk0.stage) * float(ws[wk0.stage][1]))
		_build_port(GameState.port_id)
		for hn in [hud_panel, hud_prompt, map_btn, touch, ledger_ui] + hud_face:
			if hn: hn.visible = false
		var wc := Camera3D.new()
		add_child(wc)
		wc.fov = 50
		wc.current = true
		var wp: Vector3 = PORTS[0].center + Vector3(-64, 2.5, -34)
		wc.position = wp + Vector3(20, 13, 44)
		wc.look_at(wp + Vector3(0, 7, 0))
		wait = 50
	elif what.begins_with("father_"):   # 촬영: father_family(어린 시절) · father_편지번호 · father_mine
		GameState.new_game("korea")
		if what.begins_with("father_house"):   # father_house_집안_장
			GameState.saga.family = what.get_slice("_", 2)
			GameState.Post._house_open(int(what.get_slice("_", 3)))
			GameState.cargo = {"fish": 2}
		elif what != "father_family": GameState.saga["family"] = "craft"
		if what == "father_family":
			layer.queue_free()
			set_physics_process(true)
			var fs := preload("res://scripts/story_scene.gd").new()
			market.get_parent().add_child(fs)
			fs.play(load("res://scripts/opening_ui.gd").family_spec())
			fs.at = 1
			fs._show(1)
			fs._finish_line()
			wait = 60
		else:
			var PF = GameState.Post
			for l in PF.home().letters:
				if not l.replies.is_empty() and (what == "father_mine" or l.id != what.trim_prefix("father_")): PF.father().word[l.id] = 0
			for i in range(1, 11): PF._put("f", "f%d" % i, GameState.port_id, 1)
			if what == "father_mine": PF._put("m", "mine", GameState.port_id, 1)
			market.visible = true
			market.open(GameState.port_id)
			map_btn.visible = false
			ledger_ui.visible = false
			market.open_post()
			var fu: Control = market.get_child(market.get_child_count() - 1)
			for b in PF.st().box:
				if b.id == what.trim_prefix("father_") or (what.begins_with("father_house") and b.k == "h"): fu.open(b)
	elif what.begins_with("post"):   # 촬영: post(이웃) · post_work · post_end(고른 뒤)
		GameState.new_game("korea" if what == "post_work" else "portugal")
		for i in 4: GameState.quests_done["pr_%s_%d" % [GameState.nation_id, i + 1]] = true
		var PO = GameState.Post
		PO.st().flags = {"cat": 1, "son": 1, "wed": 1, "work": 1}
		for q in [["granny", 1], ["net", 2], ["guild", 3], ["map", 5]]: PO._put("n", q[0], GameState.port_id, q[1])
		PO._put("w", GameState.nation_id, GameState.port_id, 4)
		var pq: Dictionary = PO._quest_for(GameState.port_id)
		if not pq.is_empty(): PO._put("q", str(pq.id), GameState.port_id, PO.tier_of(pq))
		if what == "post_work":
			GameState.cargo = {"copper": 3}
			PO.work(GameState.nation_id).merge({"stage": 1, "got": 2, "mine": 5}, true)
		else:
			GameState.cargo = {"fish": 4}
			GameState.saga.tongues.xp["romance"] = 200
		market.visible = true
		market.open(GameState.port_id)
		map_btn.visible = false
		ledger_ui.visible = false
		market.open_post()
		var pu: Control = market.get_child(market.get_child_count() - 1)
		var want: String = GameState.nation_id if what == "post_work" else "granny"
		for b in PO.st().box:
			if b.id == want: pu.open(b)
		if what == "post_end":
			PO.choose(pu.sel, 0)
			pu._refresh()
	elif what.begins_with("table_"):   # 촬영: table_pairs · table_duel · table_lineup[_auto]
		GameState.new_game("portugal")
		market.visible = true
		market.open(GameState.port_id)
		map_btn.visible = false
		ledger_ui.visible = false
		var tv: Control = market._open_table(what.get_slice("_", 1))   # room_tavern_<항구>
		tv.auto = what.ends_with("_auto")
		wait = int(OS.get_environment("PAGE")) if OS.has_environment("PAGE") else 100
	elif what.begins_with("village"):   # 촬영: village_<몇 번째>[_play] · village_end
		GameState.new_game(OS.get_environment("NAT") if OS.has_environment("NAT") else "portugal")
		var VG = load("res://scripts/village.gd")
		VG.begin()
		var vn: int = 8 if what.contains("end") else int(what.get_slice("_", 1))   # room_tavern_<항구>
		for i in vn: VG.learn(str(VG.steps()[i].id), true)
		ledger_ui.visible = false
		map_btn.visible = false
		market.visible = true
		market.open(GameState.port_id)
		await get_tree().process_frame
		var vu: Control = market.open_village()
		if what.ends_with("_play"):
			vu.auto = true
			vu._work(VG.steps()[vn])
		wait = int(OS.get_environment("PAGE")) if OS.has_environment("PAGE") else 60
	elif what.begins_with("album"):   # 촬영: album · album_<대륙> · album_look
		GameState.new_game("portugal")
		ledger_ui.visible = false
		map_btn.visible = false
		var AB = load("res://scripts/album.gd")
		var rr := RandomNumberGenerator.new()
		rr.seed = 5
		for l in AB.LANDS:
			for f in AB.book()[l]:
				for c in AB.book()[l][f]:
					var z := rr.randf()
					if z < 0.55: GameState.discovered[c] = true
					elif z < 0.75: AB.st().sketch[c] = 1
					if z < 0.18: GameState.reported[c] = true
		AB.fresh()
		market.visible = true
		market.open(GameState.port_id)
		var av: Control = market._open_album()
		await get_tree().process_frame
		if what.contains("_"): av._open(what.trim_prefix("album_").trim_prefix("look_"))
		if what.begins_with("album_look"): av._look(AB.book()[av.land][av.field][1])
		wait = 40
	elif what.begins_with("live_"):   # 촬영: 살아난 그림
		market.visible = false
		ledger_ui.visible = false
		map_btn.visible = false
		get_viewport().disable_3d = true
		var bk := ColorRect.new()
		bk.color = Color(0.035, 0.03, 0.03)
		bk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		layer.add_child(bk)
		var la = load("res://scripts/live_art.gd").new()
		var vs := get_viewport().get_visible_rect().size
		la.setup(what.trim_prefix("live_"), Vector2(vs.y * 0.97 * 0.7, vs.y * 0.97))
		la.position = (vs - la.size) * 0.5
		la.demo = true
		layer.add_child(la)
		wait = int(OS.get_environment("PAGE")) if OS.has_environment("PAGE") else 100
	elif what == "war":   # 촬영: 함대전 첫 파도
		GameState.new_game("portugal")
		GameState.careers.battle.level = 20
		set_physics_process(true)
		market.visible = false
		map_btn.visible = false
		ledger_ui.visible = false
		await get_tree().process_frame
		map_ui.naval.start_war("war_europe", Combat.lcg(7))
		for i in 30: await get_tree().process_frame
		map_ui.naval.rules.b.f.hull = 0
		map_ui.naval.skip_to_end()
		for i in 160:
			await get_tree().process_frame
			if map_ui.naval.panel: break
		if OS.has_environment("NEXT"):   # 다음 파도로 이어지는지
			for i in 30: await get_tree().process_frame
			map_ui.naval._close()
		wait = 70
	elif what.begins_with("talk_"):   # 촬영: talk_항구_익힘점수[_quiz]
		var tp := what.split("_")
		GameState.new_game("portugal")
		GameState.port_id = tp[1]
		market.visible = true
		market.open(tp[1])
		market.tab = "talk"
		GameState.saga["tongues"] = {"xp": {GameState.Tongues.of_port(tp[1]): int(tp[2])}, "day": {}}
		var tl: Array = GameState.Tongues.tips(tp[1])
		market._said = {"port": tp[1], "who": tl[1].who, "text": tl[1].text}
		if tp.size() > 3: market._quiz = GameState.Tongues.quiz(tp[1], market._rng_talk())
		market.refresh()
	elif what.begins_with("fish") or what.begins_with("hunt"):   # 촬영: fish·fish_haul·fish_deck·hunt·hunt_kill
		GameState.new_game("portugal")
		set_physics_process(true)
		market.visible = true
		market.open("lisbon")
		market.dim.visible = false
		market.panel_box.visible = false
		var fishing: bool = what.begins_with("fish")
		var v: Control = load("res://scripts/%s_view.gd" % ("fishing" if fishing else "hunt")).new()
		market.add_child(v)
		v.open(GameState.Life.fish_start(1) if fishing else GameState.Life.hunt_start(7))
		for i in 12:
			await get_tree().process_frame
		if OS.has_environment("NOCOACH"): v.coach.skip()
		if OS.has_environment("ARM") and not fishing:
			v.arm = OS.get_environment("ARM")
			v._drop_arm()
			v._gun()
			v.aiming = true
			v.hold = 0.8
		if what == "fishspear":
			v.spear = true
			for q in v.schools: q.kind = "참치"
			v._dart(v._hand(), v._sea(v.schools[0].p))
			v.schools[0].fish[0][0].position = v.dart_b
			for i in 60:
				await get_tree().process_frame
				if v.phase == "haul": break
			v.haul_t = 1.0
			wait = 6
		if what.begins_with("fish_"):
			v.net.throw(v._hand(), v._sea(v.schools[0].p))
			v.phase = "fly"
			for i in 40:
				await get_tree().process_frame
				if v.phase == "haul": break
			for i in (6 if what == "fish_haul" else 1):
				await get_tree().process_frame
			if what == "fish_haul":
				v.haul_t = 1.6
				v.prog = 0.45
				wait = 5
			else:
				v.hauls = [{"i": 0, "q": 1.0}, {"i": 1, "q": 1.0}, {"i": 2, "q": 1.0}, {"i": 3, "q": 1.0}, {"i": 4, "q": 1.0}, {"i": 5, "q": 1.0}]
				v.spent = 60.0
				v._finish()
				wait = 26
		elif what == "hunt":
			v.beasts[0].n.position = Vector3(v.px + 1.5, 0, v.z - 13.0)
			v.beasts[0].t = 99.0
			wait = int(OS.get_environment("PAGE")) if OS.has_environment("PAGE") else 6
		elif what == "hunt_arrow":   # 촬영: 화살이 날아가는 중
			v.hold = 1.0
			var od: Vector3 = v.ex.global_basis.inverse() * -v.cam.global_basis.z
			v._loose(v.ex.to_local(v.cam.global_position), (od + Vector3(0.03, 0.03, 0)).normalized())
			for i in 3: await get_tree().process_frame
			wait = 0
		elif what == "hunt_done":   # 촬영: 사냥 성공 장면
			v.kills = [{"i": 0, "head": true, "id": "bear"}, {"i": 1, "head": false, "id": "wolf"}]
			v.spent = 90.0
			v._end()
			wait = int(OS.get_environment("PAGE")) if OS.has_environment("PAGE") else 40
		elif what == "hunt_kill":
			v.beasts[0].n.position = Vector3(v.px + 2.0, 0, v.z - 14.0)
			v._hit(v.beasts[0], true)
			v.kcam.t = 0.4
			v.stamp_t = -0.05
			wait = 12
	elif what.begins_with("sea"):   # 촬영: sea·sea_fire·sea_warn·sea_board·sea_end
		GameState.new_game("portugal")
		set_physics_process(true)
		seed(7)
		await get_tree().process_frame
		if what == "sea_fleet":
			GameState.saga.fleet = {"ships": [{"id": "carrack", "hull": 200}, {"id": "galleon", "hull": 220}], "escorts": 1, "form": "crane"}
		for lk in ["dusk", "night", "rain", "storm", "fog"]:   # 촬영: sea_fire_storm 처럼 뒤에 붙인다
			if what.ends_with("_" + lk):
				map_ui.naval.look = "battle_" + lk
				what = what.trim_suffix("_" + lk)
		if what.contains("@"):
			GameState.port_id = what.get_slice("@", 1)
			what = what.get_slice("@", 0)
		if what.contains("+"):   # 촬영: sea_gun+galleon
			GameState.ship_id = what.get_slice("+", 1)
			GameState.hull = int(GameState.ship_def().hull)
			what = what.get_slice("+", 0)
		if what.contains("&"):   # 촬영: sea&burn&convoy — 의뢰 무대 소품
			map_ui.naval.props = Array(what.split("&")).slice(1)
			what = what.get_slice("&", 0)
			if map_ui.naval.look == "": map_ui.naval.look = "battle"
		if what == "sea_drill":   # 검사: 모의 해전을 시작부터 결과까지
			var nd = map_ui.naval
			var was := [GameState.coins, GameState.hull, GameState.crew, GameState.fame, int(GameState.careers.battle.xp)]
			nd.start_drill(Combat.lcg(4242))
			for i in 200: nd._drive(0.05)
			print("DRILL phase=", nd.phase, " t=", nd.fight_t)
			for i in 4:
				nd.view_eye.next()
				for k in 3: nd._drive(0.05)
			nd._end(["a", "sunk"])
			nd._result()
			for i in 30: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(shot_path)
			nd._close()
			print("DRILL kept=", was == [GameState.coins, GameState.hull, GameState.crew, GameState.fame, int(GameState.careers.battle.xp)], " idle=", nd.phase == "idle" and not nd.drill)
			get_tree().quit()
			return
		map_ui.naval.start(Combat.lcg(4242))
		var nv: Control = map_ui.naval
		nv.foe.position = ship.position + Vector3(46, 0, -8)
		ship_heading = 0.1
		nv.foe_h = 0.2
		for i in 6:
			await get_tree().process_frame
		if what == "sea_fire":
			nv.hud.t = 9.0
			nv.hud.cue_t = 0.0
			nv._broadside(true, "", 0.9)
			for i in 11: await get_tree().process_frame
			nv.fx.splash(nv.foe.position + Vector3(-9, 0, 15), 1.0)
			nv.fx.splash(nv.foe.position + Vector3(-14, 0, -14), 0.8)
			nv.fx.hit(nv.foe.position + Vector3(-nv.foe_beam * 0.5, 2.6, 3.0), Vector3(-1, 0.1, 0.1), nv.foe)
			for i in 11: await get_tree().process_frame
			wait = 0
		elif what == "sea_crew":   # 검사: 동료 자동 지원
			nv.helpers = []
			for q in [["t_gunner", "gunner"], ["t_helmsman", "helm"], ["t_surgeon", "surgeon"], ["t_mate", "mate"]]: nv.helpers.append({"id": q[0], "st": q[1], "at": 2.0 + nv.helpers.size()})
			nv.reload.L = 5.0
			nv.reload.R = 5.0
			for i in 60:
				await get_tree().process_frame
				if nv.helpers[0].at > 15.0: break
			print("CREW ", nv.helpers, " reload=", nv.reload)
			wait = 12
		elif what == "sea_warn":
			nv.warn = {"t": 0.4, "at": ship.position, "p": Vector3(ship.position.x + 3.0, 0, ship.position.z - 6.0)}
			nv.hold = "-"
			nv.aim = 0.7
			nv.hud.buttons.fire.held = true
			wait = 2
		elif what.begins_with("sea_gun"):   # 배·포별 불꽃 가까이
			nv.hud.cue_t = 0.0
			nv.hud.t = 9.0
			nv.hold = ""
			main_cam_shot = ship.position + Vector3(30, 8, 33)
			nv._broadside(true, "", 1.0)
			for i in 5: await get_tree().process_frame
			wait = 0
		elif what == "sea_items":
			nv.hud.cue_t = 0.0
			nv.hud.t = 9.0
			for k in ["water", "mine", "barrel"]:
				nv._drop(k)
			var spots := [Vector3(-12, 0, -26), Vector3(8, 0, -30), Vector3(24, 0, 20)]
			for i in nv.items.size():
				nv.items[i].n.position = ship.position + spots[i]
			for i in 8: await get_tree().process_frame
			wait = 0
		elif what == "sea_board":
			nv._grapple()
			nv.pause = 0.05
			nv.foe.position = ship.position + Vector3(12, 0, 0)
			wait = 8
		elif what == "sea_end":
			nv.rules.b.f.hull = 0.0
			nv._end(["a", "sunk"])
			nv.end_t = 3.4
			wait = 14
		else:
			wait = 6
	elif what.begins_with("tree"):   # 촬영: tree · tree_<나무> · tree_<나무>_<기술>
		market.visible = true
		market.open(GameState.port_id)
		GameState.Race.live = what.contains("live")
		GameState.day = 700
		GameState.Race.st().day = 0
		GameState.Race.arrive([])
		for tq in ["ast_polaris", "bot_barley", "min_amber"]: GameState.discovered[tq] = true
		var tv: Control = market._open_tree()
		await get_tree().process_frame
		await get_tree().process_frame
		if what.get_slice_count("_") > 1: tv._open(what.get_slice("_", 1))   # room_tavern_<항구>
		if what.get_slice_count("_") > 2:
			tv.pick = what.substr(what.find("_", 5) + 1)
			tv._show()
		wait = 60
	elif what.begins_with("tab_"):   # 촬영: 메뉴 갈래(tab_port · tab_yard · tab_talk …)
		market.visible = true
		market.open(GameState.port_id)
		market.tab = what.substr(4)
		market.refresh()
	elif what == "life":
		GameState.new_game("korea")
		GameState.discovered.clear()
		GameState.cargo = {"fish": 3, "rice": 2, "pepper": 1}
		market.visible = true
		market.open("busan")
		market.tab = "life"
		market.refresh()
	elif what.begins_with("lead_") or what.begins_with("chip_"):   # 촬영: lead_plan · chip_coin …
		GameState.new_game("portugal")
		GameState.Saga.drama_start("who")
		if what != "lead_plan": GameState.Saga.recruit("n_portugal")
		GameState.cargo = {"wine": 6, "salt": 4}
		market.visible = true
		market.open("lisbon")
		if what.begins_with("lead_"):
			market._play(load("res://scripts/lead.gd").spec(what.substr(5)))
			for i in 6: await get_tree().process_frame
			market.scene_node._show(clampi(int(OS.get_environment("PAGE")), 0, market.scene_node.pages.size() - 1))
			market.scene_node._finish_line()
		else: market.chip_info(what.substr(5))
		wait = 14
	elif what == "money":   # 촬영: 돈이 오르는 순간
		market.visible = true
		market.open(GameState.port_id)
		await get_tree().process_frame
		GameState.coins += int(OS.get_environment("GAIN")) if OS.has_environment("GAIN") else 320
		market.refresh()
		wait = 8
	elif what == "helm":
		visible = true
		var hv = load("res://scripts/helm_view.gd").new()
		add_child(CanvasLayer.new())
		get_child(get_child_count() - 1).add_child(hv)
		set_physics_process(true)
		hv.open()
		wait = 60
		if OS.has_environment("RUN"):   # 검사: 부표를 따라 끝까지 몰아 본다
			hv.pad.set_process(false)
			hv.finished.connect(func(all): print("HELM all=", all, " got=", hv.got, " left=", snappedf(hv.left, 0.1)))
			for i in 1700:
				if not is_instance_valid(hv) or hv.done: break
				var to: Vector3 = hv.gates[mini(hv.at, 4)].p - ship.position
				hv.pad.move = Vector2(clampf(-wrapf(atan2(-to.x, -to.z) - ship_heading, -PI, PI) * 3.0, -1, 1), 0.6)
				if hv.at == 3 and i % 40 == 0: get_viewport().get_texture().get_image().save_png(shot_path.replace(".png", "_mid.png"))
				await get_tree().process_frame
			for i in 60: await get_tree().process_frame
	elif what in ["people", "quest", "story"]:
		GameState.new_game("portugal")
		GameState.discovered.clear()
		GameState.Saga.drama_start("who")
		GameState.Saga.recruit("n_portugal")
		if what == "quest":
			GameState.saga.drama.paid = true
			for i in 4:
				GameState.quests_done["pr_portugal_%d" % (i + 1)] = true
		market.visible = true
		market.open("lisbon")
		market.tab = "people" if what != "quest" else "quest"
		market.refresh()
		if what == "story":
			market._play(load("res://scripts/story_scene.gd").of_story(GameState.Saga.stories_here()[0]))
			for i in 6:
				await get_tree().process_frame
			market.scene_node._show(market.scene_node.pages.size() - 1)
			market.scene_node._finish_line()
			wait = 14
	elif what.begins_with("legend_cards"):   # 촬영: 바다 전설 카드(읽기 전 · 단서 · 결전 가능)
		GameState.careers.battle.level = 10
		GameState.saga.legends = {"siren": {"defeated": 0, "last": -1000, "clue": "naples"}, "leviathan": {"defeated": 0, "last": -1000, "clue": "lisbon", "from": "porto", "to": "lisbon"}}
		market.visible = true
		market.open("lisbon")
		market.tab = "explore"
		market.refresh()
		for i in 10: await get_tree().process_frame
		market.scroll.scroll_vertical = 100000
	elif what == "explore_tab":
		market.visible = true
		market.open("lisbon")
		market.tab = "explore"
		market.refresh()
	if market and market.visible:
		if OS.has_environment("POP") and market.fr: market.fr.show_pop(true)
		if map_btn: map_btn.visible = false
		if ledger_ui: ledger_ui.visible = false
	for i in wait:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(shot_path)
	get_tree().quit()

# Existing optional CI screenshot only. Never grant a discovery or activate
# a review model. The panel resolves the exact registered source as usual.
func _shot_asset_catalog() -> void:
	if not GameState.no_save or DisplayServer.get_name() == "headless" or shot_path.is_empty():
		print("ASSET_CATALOG_CAPTURE_NOT_READY test_mode_or_display")
		get_tree().quit(3)
		return
	set_physics_process(false)
	var layer := CanvasLayer.new()
	layer.layer = 30
	add_child(layer)
	var catalog = load("res://scripts/asset_review.gd").new()
	layer.add_child(catalog)
	catalog.setup(1.0)
	await get_tree().process_frame
	catalog._filter("zoo_parrot")
	var at := -1
	for i in catalog.matches.size():
		if catalog.matches[i].id == "zoo_parrot": at = i
	if at < 0:
		print("ASSET_CATALOG_CAPTURE_NOT_READY registered_model_missing")
		get_tree().quit(3)
		return
	catalog._open_match(at)
	await get_tree().process_frame
	if catalog.selected_id != "zoo_parrot" or not is_instance_valid(catalog.view) or catalog.sequence.is_empty():
		print("ASSET_CATALOG_CAPTURE_NOT_READY actual_model_or_motion_missing")
		get_tree().quit(3)
		return
	# Inspect only actual imported motion. Keep the catalog's real clip
	# sequence; stop at the verified flight clip and hold its sampled pose.
	catalog.set_process(false)
	catalog.view.set_process(false)
	var target := -1
	for i in catalog.sequence.size():
		if str(catalog.sequence[i].clip).get_file() == "Fly_Flap": target = i
	if target < 0:
		print("ASSET_CATALOG_CAPTURE_NOT_READY flight_clip_missing")
		get_tree().quit(3)
		return
	for i in catalog.sequence.size():
		if catalog.clip_index == target: break
		catalog._next_clip()
	var entry: Dictionary = catalog.sequence[catalog.clip_index]
	var player: AnimationPlayer = entry.player
	var length := float(entry.length)
	if length <= 0.0 or not is_instance_valid(player):
		print("ASSET_CATALOG_CAPTURE_NOT_READY invalid_motion")
		get_tree().quit(3)
		return
	# First the normal catalog, then the enlarged view in a different
	# authored flight pose, both in this same optional capture invocation.
	for i in 2:
		if i == 1:
			catalog._toggle_enlarged()
			await get_tree().process_frame
		player.play(entry.clip)
		var t := length * (0.22 if i == 0 else 0.69)
		player.seek(t, true)
		player.pause()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var p := shot_path if i == 0 else shot_path.get_basename() + "_enlarged.png"
		var im := get_viewport().get_texture().get_image()
		if im == null or im.is_empty() or im.save_png(p) != OK:
			print("ASSET_CATALOG_CAPTURE_NOT_READY image_write")
			get_tree().quit(3)
			return
		print("ASSET_CATALOG_CAPTURE_REAL id=zoo_parrot clip=", entry.clip, " time=", t, " enlarged=", i == 1, " size=", im.get_size())
	get_tree().quit()


## Capture only the existing game house after a real no-save quest reward.
## The prologue-completed fixture is isolated (not a player's saved game).
func _shot_home(what: String) -> void:
	set_physics_process(false)
	if not GameState.no_save:
		print("HOUSE_CAPTURE_NOT_READY no_save_required")
		get_tree().quit(3)
		return
	GameState.new_game("portugal")
	GameState.Saga.drama_start("who")
	GameState.coins = int(GameState.Saga.drama().debt)
	var paid: Array = GameState.Saga.pay()
	GameState.quests_done["pr_portugal_4"] = true
	var reward: Array = GameState.quest_claim("hm_noble_1")
	var pid := GameState.start_port(GameState.nation_id)
	if paid.is_empty() or paid[0] not in ["DR_PAID", "DR_LATE"] or reward.is_empty() or reward[0][0] != "Q_DONE_MSG" or not GameState.Homes.owned(pid):
		print("HOUSE_CAPTURE_NOT_READY quest_claim")
		get_tree().quit(3)
		return
	if not docked: _toggle_dock()
	market.visible = true
	market.open(pid)
	for hn in [hud_panel, hud_prompt, map_btn, touch, ledger_ui] + hud_face:
		if hn: hn.visible = false
	if what == "house_quest_exterior":
		market.open_walk()
		var h: Node3D = port_root.find_child("PlayerHome_" + pid, true, false)
		if not is_instance_valid(market.walk) or not is_instance_valid(h) or h.get_meta("home_type", "") != "father":
			print("HOUSE_CAPTURE_NOT_READY actual_exterior_missing")
			get_tree().quit(3)
			return
		var w = market.walk
		var qq: Array = PortCity.home_plot(pid)
		var spot: Vector3 = w.spots.filter(func(x): return x.id == "home")[0].at
		w.hero.position = spot + Vector3(0, 0, 11.0)
		w.hero.position.y = w.ground(w.hero.position.x, w.hero.position.z)
		# Existing actual camera faces this saved building, not a background image.
		w.mode = 2
		w.yaw = 0.0
		w.pitch = 0.14
		w.chosen = "home"
		w._aim()
		w._camera(1.0)
		print("HOUSE_CAPTURE_ROUTE exterior ", pid, " plot=", qq, " owned=", h.get_meta("home_type"))
	else:
		var rv: Control = market.open_room("home")
		if not is_instance_valid(rv) or str(rv.home.get("type", "")) != "father":
			print("HOUSE_CAPTURE_NOT_READY actual_room_missing")
			get_tree().quit(3)
			return
		# Legacy optional inspection routes remain isolated; only interior
		# capture above is the actual first-house reward without extra upgrades.
		if what in ["room_home_edit", "room_home_big"]:
			for c in GameState.Homes.data().decor.slice(0, 14): rv.home.decor.append(str(c.id))
			if what == "room_home_big":
				rv.home.merge({"type": "timber_house", "facilities": {"kitchen": 2, "garden": 2, "map_table": 2, "display_case": 2, "workbench": 1, "beehive": 3}}, true)
			rv._rebuild()
			if what == "room_home_edit": rv._edit()
		print("HOUSE_CAPTURE_ROUTE interior ", pid, " owned=", rv.home.get("type"))
	var frames: Array[int] = [0]
	var on_draw := func(): frames[0] += 1
	RenderingServer.frame_post_draw.connect(on_draw)
	var deadline := Time.get_ticks_msec() + 8000
	while frames[0] < 3 and Time.get_ticks_msec() < deadline: await get_tree().process_frame
	RenderingServer.frame_post_draw.disconnect(on_draw)
	var screen := get_viewport().get_texture().get_image()
	if frames[0] < 3 or screen == null or screen.is_empty() or screen.save_png(shot_path) != OK:
		print("HOUSE_CAPTURE_NOT_READY renderer")
		get_tree().quit(3)
		return
	print("HOUSE_CAPTURE_REAL ", what, " ", pid, " ", screen.get_size())
	get_tree().quit()


func _wardrobe_capture_refused(reason:String)->void:
	print("WARDROBE_CAPTURE_NOT_READY ",reason)
	set_physics_process(false)
	get_tree().quit(3)

func _shot_wardrobe()->void:
	set_physics_process(false)
	if not GameState.no_save or not is_instance_valid(wardrobe_router) or not wardrobe_router.real_wardrobe_capture_available():
		_wardrobe_capture_refused("catalog_unavailable")
		return
	if not wardrobe_router.open_initial_free(L.lang,null,false):
		_wardrobe_capture_refused("route_unavailable")
		return
	for i in 3:await get_tree().process_frame
	if not wardrobe_router.focus_real_wardrobe_capture():
		_wardrobe_capture_refused("preview_unavailable")
		return
	var frames:Array[int]=[0]
	var on_draw:=func():frames[0]+=1
	RenderingServer.frame_post_draw.connect(on_draw)
	var deadline:=Time.get_ticks_msec()+3000
	while frames[0]<2 and Time.get_ticks_msec()<deadline:await get_tree().process_frame
	RenderingServer.frame_post_draw.disconnect(on_draw)
	var first:Dictionary=wardrobe_router.real_wardrobe_capture_receipt()
	if frames[0]<2 or first.is_empty():
		_wardrobe_capture_refused("render_unverified")
		return
	var screen:=get_viewport().get_texture().get_image()
	var second:Dictionary=wardrobe_router.real_wardrobe_capture_receipt()
	if second.is_empty() or first.token!=second.token or first.generation!=second.generation or first.rect!=second.rect or not WardrobeCapture.matches_screen(screen,second.image,second.rect,get_viewport().get_visible_rect().size):
		_wardrobe_capture_refused("screen_unverified")
		return
	if not GameState.no_save or not WardrobeCapture.write_new(screen,shot_path):
		_wardrobe_capture_refused("output_refused")
		return
	print("WARDROBE_CAPTURE_OK ",second.token.id," ",second.token.catalog_sha256," ",screen.get_size())
	get_tree().quit()

# Optional quay promenade. Never modifies save, economy, quest, voyage, or ship.
func _quay_other_modal()->bool:
	return (is_instance_valid(title_ui) and title_ui.visible) or (is_instance_valid(wardrobe_router) and wardrobe_router.visible) or is_instance_valid(_look_room) or (is_instance_valid(map_ui) and map_ui.visible) or (is_instance_valid(choice_ui) and choice_ui.visible) or (is_instance_valid(ledger_ui) and ledger_ui.open) or (is_instance_valid(cinema) and cinema.active()) or (is_instance_valid(market) and is_instance_valid(market.scene_node))

func _quay_context()->bool:
	if not QUAY_NATIVE_WEAR_REVIEWED or GameState.no_save or shot_path!="" or _quay_other_modal():return false
	if not docked or near_port!="lisbon" or GameState.port_id!="lisbon" or rendered_port_id!="lisbon" or not quay_geometry_ready or not quay_growth_ready or rendered_port_level!=clampi(GameState.harbor_level("lisbon"),1,5):return false
	if not is_instance_valid(port_root) or not is_instance_valid(market) or market.port_id!="lisbon" or not is_instance_valid(ship) or built_ship!=GameState.ship_id or not is_zero_approx(ship_speed):return false
	# Admit only a genuinely docked, separated hull; freeze native ship input
	# while active. This margin does not certify sea animation or bow spray.
	var hull:=_aabb(ship)
	if hull.size==Vector3.ZERO or not hull.position.is_finite() or not hull.size.is_finite():return false
	var hull_xz:=Rect2(Vector2(hull.position.x,hull.position.z),Vector2(hull.size.x,hull.size.z))
	return not hull_xz.grow(20.0).intersects(Rect2(-12.0,-254.0,24.0,6.0))

func _quay_offer()->bool:
	return is_instance_valid(quay_pilot) and is_instance_valid(market) and market.visible and quay_pilot.can_offer(QUAY_NATIVE_WEAR_REVIEWED,port_root,wardrobe_router,_quay_context)

func _quay_open()->void:
	if not _quay_offer():return
	var controls:Array=[touch,hud_panel,hud_prompt,map_btn,ledger_ui]
	controls.append_array(hud_face)
	quay_pilot.enter(QUAY_NATIVE_WEAR_REVIEWED,port_root,wardrobe_router,cam,market,controls,_quay_context,_quay_restore_market,L.lang)

func _quay_restore_market()->void:
	# Existing market panel, not open() or transactions: no save/economy mutation.
	if docked and near_port=="lisbon" and GameState.port_id=="lisbon" and rendered_port_id=="lisbon" and is_instance_valid(market) and market.port_id=="lisbon" and not _quay_other_modal() and not GameState.no_save:
		market.visible=true

func run_first(v: Node) -> String: return str(v.run.spawns[0])

func _show_found(fields: Array, layer: CanvasLayer) -> void:
	var X = GameState.Explore
	for fl in fields:
		var ids: Array = X.data().cards.keys().filter(func(k): return str(GameState.card_def(str(k)).get("field", "")) == fl and ResourceLoader.exists("res://assets/cards/%s.webp" % k))
		if ids.is_empty(): continue
		var id := str(ids[absi(hash(fl)) % ids.size()])
		var c: Dictionary = GameState.card_def(id)
		var rw = load("res://scripts/reward_scene.gd").new()
		layer.add_child(rw)
		rw.play({"title": L.t("RW_FOUND"), "name": GameState.card_name(id), "rarity": str(c.rarity), "field": fl, "rarity_name": GameState.rarity_name(str(c.rarity)), "desc": GameState.card_desc(id), "icon": X.art(id), "why": X.why_at(id, GameState.port_name("lisbon")), "coins": 0, "fame": 0, "xp": 0})
		await get_tree().create_timer(5.5).timeout
		rw.queue_free()
