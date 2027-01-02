extends Control
## 선장의 장부(튜토리얼 겸 기록). GPT·Claude 협의(보드 8056710261·8056731301): 기존 펼침 장부 원화 ency_bg_book 사용.
## 왼쪽 면: 첫 목표 3줄(끝나면 줄 긋기). 오른쪽 면: 실제 거래 손익(고정 숫자 연출 없음, 장부 기록만).
## 열기/닫기는 오른쪽 위 '장부' 버튼(하단 고정 없음). 첫 이익은 금색 잉크로 크게 한 번.

const Explore = preload("res://scripts/explore.gd")
const CareerOverview = preload("res://scripts/career_overview.gd")
var book: TextureRect
var frame: AspectRatioContainer
var left: VBoxContainer
var right: VBoxContainer
var toggle: Button
var flash: Label
var open := true
var _sig := ""
var shown_first_profit := false
var wardrobe_router: Control
var career_overview: Control
var career_codex: Control
signal captain_look
var _session_active := false
var _flash_tween: Tween

const INK := UISkin.MENU_INK
const GOLD_INK := Color(0.49, 0.32, 0.09)
const RED_INK := Color(0.62, 0.14, 0.08)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 원화 비율(1600×1000)을 지키는 상자 안에 장부를 꽉 채워서, 글 위치가 화면 크기와 상관없이 같은 종이 위에 오게 한다.
	var narrow := UISkin.small()
	var touch := UISkin.menu_touch_ratio() if narrow else 1.0
	var pixels := UISkin.window_pixels()
	frame = AspectRatioContainer.new()
	frame.ratio = 2.08 if narrow and pixels.x > pixels.y else 1.6
	frame.anchor_left = 0.01 if narrow else 0.08
	frame.anchor_right = 0.99 if narrow else 0.92
	frame.anchor_top = 0.02 if narrow else 0.06
	frame.anchor_bottom = 0.98 if narrow else 0.94
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	book = TextureRect.new()
	book.texture = load("res://assets/ui/ency_bg_book.jpg")
	book.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	book.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	book.mouse_filter = Control.MOUSE_FILTER_STOP
	frame.add_child(book)
	# 원화 가장자리 삽화(성·새·나침반·배)를 피해 안쪽 빈 종이에만 쓴다.
	left = _page(0.045 if narrow else 0.12, 0.485, true)
	right = _page(0.515, 0.955 if narrow else 0.88, true)
	# 닫기는 책 안에 늘 있다. 전에는 교역소 뒤에서 닫기 단추가 숨어 갇혔다(오너 휴대폰 2026-12-27 20:49)
	var x := UISkin.button(L.t("CLOSE"), "gold", Vector2(120, 48) * touch)
	UISkin.menu_button_skin(x, "ink", 10, 5)
	x.name = "BookClose"
	x.anchor_left = 0.5
	x.anchor_right = 0.5
	x.anchor_top = 1.0
	x.anchor_bottom = 1.0
	x.offset_left = -60 * touch
	x.offset_right = 60 * touch
	x.offset_top = -56 * touch
	x.offset_bottom = -8 * touch
	x.pressed.connect(func(): set_open(false))
	book.add_child(x)
	toggle = UISkin.button("", "paper", Vector2(130, 64) * touch)
	UISkin.menu_button_skin(toggle, "ink", 10, 5)
	toggle.anchor_left = 1.0
	toggle.anchor_right = 1.0
	toggle.offset_left = -150 * touch
	toggle.offset_right = -16 * touch
	toggle.offset_top = 14 * touch
	toggle.offset_bottom = 78 * touch
	toggle.pressed.connect(func(): set_open(not open))
	toggle.icon = UISkin.icon("book")
	add_child(toggle)
	flash = Label.new()
	flash.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	flash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	flash.add_theme_font_size_override("font_size", 56)
	flash.add_theme_color_override("font_color", Color(0.93, 0.66, 0.18))
	flash.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02))
	flash.add_theme_constant_override("outline_size", 10)
	flash.visible = false
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	L.changed.connect(refresh)
	if is_instance_valid(wardrobe_router): wardrobe_router.availability_changed.connect(refresh)
	GameState.changed.connect(refresh)
	set_open(false)
	refresh()

func _page(x0: float, x1: float, scroll_page := false) -> VBoxContainer:
	# The original illustrated book stays behind two clean, spacious reading pages.
	# Each page scrolls independently; footer close remains outside the scroll area.
	var page := PanelContainer.new()
	page.anchor_left = x0
	page.anchor_right = x1
	page.anchor_top = 0.09
	page.anchor_bottom = 0.80
	page.add_theme_stylebox_override("panel", UISkin.menu_surface("card", "normal", 12, 10))
	book.add_child(page)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if scroll_page:
		var sc := ScrollContainer.new()
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		sc.follow_focus = true
		page.add_child(sc)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(v)
	else:
		page.add_child(v)
	return v

func begin_session() -> void:
	_session_active = true
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	flash.hide()
	flash.modulate.a = 1.0
	flash.scale = Vector2.ONE
	shown_first_profit = GameState.first_profit > 0
	set_open(false)   # 저절로 펴지 않는다: 길 안내는 마을 이야기가 맡는다
	refresh()

func set_open(v: bool) -> void:
	if not v and is_instance_valid(career_codex):
		career_codex.queue_free()
		career_codex = null
	if not v and is_instance_valid(career_overview):
		career_overview.queue_free()
		career_overview = null
	if v: _sig = ""
	open = v
	frame.visible = v
	toggle.text = L.t("LEDGER_CLOSE") if v else L.t("LEDGER_OPEN")
	if v: refresh()

func _line(text: String, size: int, color: Color, done := false, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color.lerp(Color(0.50, 0.42, 0.30), 0.6) if done else color)
	if font:
		l.add_theme_font_override("font", font)
	return l

func _sz(n: int) -> int:
	return ceili(maxf(14.0, n * 0.83) * UISkin.menu_touch_ratio()) if UISkin.small() else n

func refresh() -> void:
	toggle.text = L.t("LEDGER_CLOSE") if open else L.t("LEDGER_OPEN")
	if not open and shown_first_profit: return   # 덮여 있으면 다시 쓰지 않는다
	# 내용이 그대로면 단추를 새로 만들지 않는다(누르는 사이에 단추가 바뀌어 안 눌리던 것)
	var sig := str([L.lang, _session_active, GameState.tutorial_goals(), GameState.careers, GameState.career_path(), GameState.profit_rows(7), GameState.total_profit(), GameState.discovered.size(), GameState.first_profit, GameState.Saga.guide()])
	if sig == _sig and left.get_child_count() > 0: return
	_sig = sig
	# Detach old rows immediately so stable button names and touch targets are
	# not duplicated while queue_free waits until the end of the frame.
	for c in left.get_children():
		left.remove_child(c)
		c.queue_free()
	for c in right.get_children():
		right.remove_child(c)
		c.queue_free()
	var GS = GameState
	left.add_child(_line(L.t("LEDGER_TITLE"), _sz(30), INK, false, L.title_font))
	left.add_child(_line(L.t("GOALS"), _sz(20), INK))
	var goals := GS.tutorial_goals()
	for g in goals:
		left.add_child(_line(("■ " if g.done else "□ ") + L.t(g.key, g.args), _sz(19), INK, g.done))
	var gd: Dictionary = GS.Saga.guide()
	if not gd.is_empty():
		left.add_child(_line(L.t("GD_NEXT") + " " + str(gd.text), _sz(19), GOLD_INK))
	# 경력(원판 Careers): 세 경력 레벨과 교역 판매 보너스
	var cr: Dictionary = GS.careers
	right.add_child(_line(L.t("CAREER_LINE", {"t": int(cr.trade.level), "a": int(cr.adventure.level), "b": int(cr.battle.level), "pct": "%.1f" % (Careers.sell_bonus(int(cr.trade.level)) * 100.0)}), _sz(17), INK))
	var career_btn := UISkin.button(CareerOverview.button_text(), "paper", Vector2(0, 46 * (UISkin.menu_touch_ratio() if UISkin.small() else 1.0)))
	career_btn.name = "CareerDirections"
	career_btn.icon = UISkin.icon("crew")
	UISkin.menu_button_skin(career_btn, "paper", 8, 4)
	career_btn.pressed.connect(_open_career_overview)
	right.add_child(career_btn)
	right.add_child(_line(L.t("LEDGER_RECORDS"), _sz(22), INK, false, L.title_font))
	var rows := GS.profit_rows(7)
	if rows.is_empty():
		right.add_child(_line(L.t("LEDGER_EMPTY"), _sz(18), Color(0.40, 0.32, 0.22)))
	for r in rows:
		var sign := "+" if r.profit >= 0 else "-"
		right.add_child(_line(L.t("LEDGER_ROW", {"day": r.day + 1, "port": GS.port_name(r.port), "good": GS.good_name(r.good), "q": r.q, "pl": sign + str(abs(r.profit))}), _sz(17), GOLD_INK if r.profit >= 0 else RED_INK))
	var total := GS.total_profit()
	if not rows.is_empty():
		right.add_child(_line(L.t("LEDGER_TOTAL", {"pl": ("+" if total >= 0 else "-") + str(abs(total))}), _sz(21), GOLD_INK if total >= 0 else RED_INK, false, L.title_font))
	# 도감(바다에서 본 것) — 최근 3개
	var seen: Array = GS.discovered.keys()
	right.add_child(_line(L.t("LEDGER_CODEX", {"n": seen.size(), "all": Explore.total()}), _sz(20), INK, false, L.title_font))
	var tap_ratio := UISkin.menu_touch_ratio() if UISkin.small() else 1.0
	var cb := UISkin.button(L.t("CX_OPEN"), "gold", Vector2(0, 46 * tap_ratio))
	cb.icon = UISkin.icon("book")
	UISkin.menu_button_skin(cb, "ink", 8, 4)
	cb.pressed.connect(_open_codex)
	right.add_child(cb)
	for id in seen.slice(maxi(0, seen.size() - 3)):
		var c: Dictionary = GS.card_def(id)
		right.add_child(_line("· %s [%s]" % [GS.card_name(id), GS.rarity_name(str(c.get("rarity", "")))], _sz(17), INK))
	# The existing scrollable right page keeps all tutorial/ledger rows intact.
	if _session_active and is_instance_valid(wardrobe_router) and wardrobe_router.available("cabin", "", false, true):
		var wardrobe_btn := UISkin.button(wardrobe_router.label("cabin", L.lang), "paper", Vector2(0, 44 * tap_ratio))
		wardrobe_btn.name = "CaptainWardrobe"
		UISkin.menu_button_skin(wardrobe_btn, "paper", 8, 4)
		wardrobe_btn.pressed.connect(func():
			if _session_active and open:
				wardrobe_router.open_location("cabin", L.lang, wardrobe_router.active_portrait_or(load("res://scripts/faces.gd").hero()), "", false, true))
		right.add_child(wardrobe_btn)
	if _session_active:   # 선장 꾸미기: 겉모습만 바뀐다
		var look_btn := UISkin.button(L.t("HR_TITLE"), "paper", Vector2(0, 44 * tap_ratio))
		look_btn.name = "CaptainLook"
		UISkin.menu_button_skin(look_btn, "paper", 8, 4)
		look_btn.pressed.connect(func(): captain_look.emit())
		right.add_child(look_btn)
	if _session_active and not shown_first_profit and GS.first_profit > 0:
		shown_first_profit = true
		_flash("+%d %s" % [GS.first_profit, L.t("DUCATS")])

func _open_codex() -> void:
	if is_instance_valid(career_overview) and is_instance_valid(career_codex): return
	var c = load("res://scripts/codex_ui.gd").new()
	if is_instance_valid(career_overview):
		career_codex = c
		c.closed.connect(func(): career_codex = null)
	add_child(c)
	c.open()

func _open_career_overview() -> void:
	if not open or is_instance_valid(career_overview): return
	career_overview = CareerOverview.new()
	career_overview.closed.connect(func():
		career_overview.queue_free()
		career_overview = null)
	career_overview.codex_requested.connect(_open_codex)
	career_overview.marine_can_open = _marine_can_open
	career_overview.marine_open = _marine_open
	add_child(career_overview)

func _marine_market() -> Control:
	var scene := get_tree().current_scene
	if not is_instance_valid(scene) or scene.get("docked") != true: return null
	var market: Variant = scene.get("market")
	return market if is_instance_valid(market) and market is Control and market.has_method("open_marine_specialty") else null

func _marine_can_open(action: String) -> bool:
	var market := _marine_market()
	return is_instance_valid(market) and market.can_open_marine_specialty(action)

func _marine_open(action: String) -> bool:
	var market := _marine_market()
	if not is_instance_valid(market) or not market.open_marine_specialty(action): return false
	set_open(false)
	return true

func _flash(text: String) -> void:
	flash.text = text
	flash.visible = true
	flash.scale = Vector2(0.6, 0.6)
	flash.pivot_offset = flash.size * 0.5
	_flash_tween = create_tween()
	var tw := _flash_tween
	tw.tween_property(flash, "scale", Vector2(1.15, 1.15), 0.25).set_trans(Tween.TRANS_BACK)
	tw.tween_property(flash, "scale", Vector2.ONE, 0.15)
	tw.tween_interval(1.6)
	tw.tween_property(flash, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func(): flash.visible = false; flash.modulate.a = 1.0)
