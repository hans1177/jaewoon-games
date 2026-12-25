extends Control
## 교역소 창(S2 디자인판). 로블록스판 UI 원화를 그대로 쓴다: 장정 테두리(ui_frame_book), 교역 배너(ui_strip_trade),
## 양피지 줄, 금박(사기)·남색(팔기)·종이(닫기) 버튼, 상품 아이콘. 4개 언어(L.t).
## 터치 우선: 줄 높이 72px, 버튼 최소 58px. 닫기는 오른쪽 위(하단 고정 버튼 없음).

signal closed

var port_id := ""
var list: VBoxContainer
var scroll: ScrollContainer
var header: Label
var msg: Label
var ship_line: Label
var svc_btns: Array = []
var svc_inline: HBoxContainer
var svc_compact: VBoxContainer
var svc_actions: HFlowContainer  # 버튼이 늘어 넘치면 다음 줄로(정비·조선소·투자·면허·알현)
var yard_btn: Button
var lic_btn: Button
var aud_btn: Button
var yard_mode := false
var inv_mode := false
var pq_mode := false
var pq_btn: Button
var order_btn: Button
var inv_btn: Button
var title: Label
var banner: TextureRect
var close_btn: Button

const INK := Color(0.20, 0.12, 0.05)
const INK_SOFT := Color(0.38, 0.27, 0.15)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.06, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.1
	panel.anchor_right = 0.9
	panel.anchor_top = 0.05
	panel.anchor_bottom = 0.95
	panel.add_theme_stylebox_override("panel", UISkin.box("ui_frame_book.png", 90, 34))
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	var head := Control.new()
	head.custom_minimum_size = Vector2(0, 92)
	head.clip_contents = true
	col.add_child(head)
	banner = TextureRect.new()
	banner.texture = UISkin.tex("strip_trade.jpg")
	banner.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	banner.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	banner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	head.add_child(banner)
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.05, 0.02, 0.38)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	head.add_child(shade)
	title = Label.new()
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title.offset_left = 18
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color(1.0, 0.94, 0.80))
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.06, 0.02))
	title.add_theme_constant_override("outline_size", 8)
	head.add_child(title)
	close_btn = UISkin.button("", "paper", Vector2(120, 64))
	close_btn.anchor_left = 1.0
	close_btn.anchor_right = 1.0
	close_btn.anchor_top = 0.5
	close_btn.anchor_bottom = 0.5
	close_btn.offset_left = -136
	close_btn.offset_right = -14
	close_btn.offset_top = -32
	close_btn.offset_bottom = 32
	close_btn.pressed.connect(func(): closed.emit())
	head.add_child(close_btn)
	header = _label("", 19, INK)
	col.add_child(header)
	# 항구 정비(원판 조선소 수리·선원 충원·보급): 상태 한 줄 + 버튼 3개
	svc_inline = HBoxContainer.new()
	svc_inline.add_theme_constant_override("separation", 8)
	col.add_child(svc_inline)
	ship_line = _label("", 17, INK)
	ship_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ship_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	svc_inline.add_child(ship_line)
	svc_actions = HFlowContainer.new()
	svc_actions.add_theme_constant_override("h_separation", 8)
	svc_actions.add_theme_constant_override("v_separation", 6)
	svc_inline.add_child(svc_actions)
	for spec in [["repair", "SVC_BTN_REPAIR"], ["crew", "SVC_BTN_CREW"], ["supplies", "SVC_BTN_SUP"]]:
		var b := UISkin.button("", "paper", Vector2(118, 64))
		b.add_theme_font_size_override("font_size", 16)
		b.set_meta("key", spec[1])
		b.pressed.connect(_service.bind(spec[0]))
		svc_actions.add_child(b)
		svc_btns.append(b)
	# 조선소(원판 BuyShip): 조선소 있는 항구에서만 보인다. 누르면 목록이 배 목록으로 바뀐다.
	yard_btn = UISkin.button("", "ink", Vector2(118, 64))
	yard_btn.add_theme_font_size_override("font_size", 16)
	yard_btn.pressed.connect(func():
		yard_mode = not yard_mode
		inv_mode = false
		pq_mode = false
		msg.text = L.t("SHIPYARD_NOTE") if yard_mode else ""
		refresh())
	svc_actions.add_child(yard_btn)
	# 항구 투자(원판 Harbor.Invest): 모든 항구, 누르면 목록이 투자 화면으로
	inv_btn = UISkin.button("", "paper", Vector2(118, 64))
	inv_btn.add_theme_font_size_override("font_size", 16)
	inv_btn.pressed.connect(func():
		inv_mode = not inv_mode
		yard_mode = false
		pq_mode = false
		msg.text = ""
		refresh())
	svc_actions.add_child(inv_btn)
	# 길드 허가증 의뢰(원판 permit_ 의뢰): 의뢰가 있는 항구에서만
	pq_btn = UISkin.button("", "paper", Vector2(118, 64))
	pq_btn.add_theme_font_size_override("font_size", 16)
	pq_btn.pressed.connect(func():
		pq_mode = not pq_mode
		yard_mode = false
		inv_mode = false
		msg.text = ""
		refresh())
	svc_actions.add_child(pq_btn)
	# 항구 치안 순찰(원판 OrderPatrol): 모든 항구, 버튼에 지금 치안
	order_btn = UISkin.button("", "paper", Vector2(118, 64))
	order_btn.add_theme_font_size_override("font_size", 15)
	order_btn.pressed.connect(func():
		var r: Array = GameState.order_patrol()
		refresh()
		msg.text = L.t(r[0], r[1]))
	svc_actions.add_child(order_btn)
	# 항만청 면허(원판 BuyLicense): 항만청 있는 항구에서만, 다음 면허 수수료를 버튼에
	lic_btn = UISkin.button("", "paper", Vector2(118, 64))
	lic_btn.add_theme_font_size_override("font_size", 16)
	lic_btn.pressed.connect(func():
		var r: Array = GameState.buy_license()
		refresh()
		msg.text = L.t(r[0], r[1]))
	svc_actions.add_child(lic_btn)
	# 왕궁 알현(원판 Audience): 왕궁 항구에서만, 다음 작위 이름을 버튼에
	aud_btn = UISkin.button("", "paper", Vector2(118, 64))
	aud_btn.add_theme_font_size_override("font_size", 16)
	aud_btn.pressed.connect(func():
		var r: Array = GameState.audience()
		refresh()
		msg.text = L.t(r[0], r[1]))
	svc_actions.add_child(aud_btn)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	# On a narrow screen the maintenance section scrolls with goods; it never
	# reserves a second fixed toolbar that obscures the exchange list.
	var scroll_items := VBoxContainer.new()
	scroll_items.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll_items.add_theme_constant_override("separation", 8)
	scroll.add_child(scroll_items)
	svc_compact = VBoxContainer.new()
	svc_compact.add_theme_constant_override("separation", 4)
	svc_compact.hide()
	scroll_items.add_child(svc_compact)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll_items.add_child(list)
	msg = _label("", 18, Color(0.58, 0.12, 0.06))
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(msg)
	L.changed.connect(refresh)

func open(pid: String) -> void:
	var changed_port := port_id != pid
	port_id = pid
	msg.text = ""
	refresh()
	# A new exchange starts at its first goods; same-port refresh/reopen keeps reading position.
	if changed_port:
		scroll.scroll_vertical = 0

func _label(t: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _goods_for_port() -> Array:
	var GS = GameState
	var port: Dictionary = GS.data.get("Ports", {}).get(port_id, {})
	var out: Array = []
	var seen := {}
	for tag in [["produces", "TAG_PRODUCE"], ["demands", "TAG_DEMAND"]]:
		for gid in port.get(tag[0], []):
			if GS.data.get("Goods", {}).has(gid) and not seen.has(gid):
				seen[gid] = true
				out.append([gid, tag[1]])
	for gid in GS.cargo.keys():
		if not seen.has(gid):
			seen[gid] = true
			out.append([gid, "TAG_HELD"])
	return out

func _icon(gid: String) -> Texture2D:
	var p := "res://assets/goods/%s.png" % gid
	return load(p) as Texture2D if ResourceLoader.exists(p) else null

func _service(kind: String) -> void:
	var out: Array = []
	if kind == "repair":
		out = [GameState.repair()]
	else:
		out = GameState.resupply(kind)
	var lines: Array = []
	for m in out:
		lines.append(L.t(m[0], m[1]))
	refresh()
	msg.text = "\n".join(lines)

# 조선소 목록: 1등급(면허 없이 살 수 있는 배)을 값 순으로, 못 사는 배는 이유를 버튼에
func _ship_rows() -> void:
	var GS = GameState
	var ships: Dictionary = GS.data.get("Ships", {})
	var ids: Array = ships.keys().filter(func(k): return int(ships[k].get("class", 1)) <= GS.license + 2)
	ids.sort_custom(func(a, b): return int(ships[a].price) < int(ships[b].price))
	for sid in ids:
		var d: Dictionary = ships[sid]
		var blk: Array = GS.ship_block(sid)
		if not blk.is_empty() and blk[0] in ["SHIP_REGION", "SHIP_NATION", "SHIP_SPECIAL"]:
			continue  # 다른 지역·나라·특수 조선소 전용 배는 목록에서 뺀다(여기서는 절대 못 사니까)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm := _label(L.name_of("ship", sid, str(d.get("name", sid))) + ("  ■" if sid == GS.ship_id else ""), 20, INK)
		info.add_child(nm)
		info.add_child(_label(L.t("SHIPYARD_ROW", {"cargo": d.cargo, "speed": d.speed, "hull": d.hull, "crew": d.crew, "cannons": d.cannons}), 15, Color(0.35, 0.25, 0.15)))
		info.add_child(_label(L.t("SHIPYARD_PRICE", {"n": _commas(GS.ship_net_price(sid))}), 15, Color(0.45, 0.30, 0.10)))
		var b := UISkin.button(L.t("SHIPYARD_BUY") if blk.is_empty() else L.t(blk[0], blk[1]), "gold" if blk.is_empty() else "paper", Vector2(200, 56))
		b.add_theme_font_size_override("font_size", 15)
		b.disabled = not blk.is_empty()
		b.pressed.connect(func():
			var r: Array = GS.buy_ship(sid)
			refresh()
			msg.text = L.t(r[0], r[1]))
		# A ship's stats and long availability reason must fit the compact panel.
		# Keep the original horizontal row whenever they do; otherwise stack.
		var narrow := OS.has_feature("mobile") or DisplayServer.window_get_size().x < 1000
		var stack := narrow and info.get_combined_minimum_size().x + b.get_combined_minimum_size().x + 10 > _compact_content_width()
		var row: BoxContainer = VBoxContainer.new() if stack else HBoxContainer.new()
		row.custom_minimum_size = Vector2(0, 64)
		row.add_theme_constant_override("separation", 10)
		if stack:
			for label in info.get_children():
				(label as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size.y = 64
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		row.add_child(b)
		list.add_child(row)


func _compact_content_width() -> float:
	# Original panel spans 80% of the logical viewport, with 34px padding
	# on both sides and room for the existing scroll bar.
	return maxf(1.0, size.x * 0.8 - 68.0 - 8.0)


func _layout_services(nar: bool) -> void:
	var target: Control = svc_compact if nar else svc_inline
	if ship_line.get_parent() != target:
		ship_line.reparent(target, false)
		svc_actions.reparent(target, false)
	svc_inline.visible = not nar
	svc_compact.visible = nar
	svc_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# PC: 상태 글자는 왼쪽 고정 폭, 버튼은 오른쪽에서 줄바꿈
	ship_line.size_flags_horizontal = Control.SIZE_FILL if not nar else Control.SIZE_EXPAND_FILL
	ship_line.custom_minimum_size = Vector2(0 if nar else 250, 0)
	svc_actions.alignment = FlowContainer.ALIGNMENT_BEGIN if nar else FlowContainer.ALIGNMENT_END
	for b in svc_actions.get_children():
		(b as Button).size_flags_horizontal = Control.SIZE_FILL
		(b as Button).custom_minimum_size = Vector2(118, 64) if nar else Vector2(116, 64)


# 투자 화면: 현재 단계·효과 한 줄 + 원판 투자 금액 버튼(300/1000/3000)
func _permit_rows() -> void:
	var GS = GameState
	var q: Dictionary = GS.permit_quest(port_id)
	if GS.permits.get(port_id, false) == true:
		list.add_child(_label(L.t("PQ_HAS"), 18, INK))
		return
	var st := _label(L.t("PQ_STORY", {"port": GS.port_name(port_id), "good": GS.good_name(str(q.goodId))}), 17, INK)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(st)
	list.add_child(_label(L.t("PQ_GOAL", {"good": GS.good_name(str(q.goodId)), "have": int(GS.permit_q.get(port_id, 0)), "need": int(q.amount), "coins": int(q.rewardCoins), "fame": int(q.rewardFame)}), 17, Color(0.45, 0.30, 0.10)))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var ready: bool = int(GS.permit_q.get(port_id, 0)) >= int(q.amount)
	var bd := UISkin.button(L.t("PQ_DELIVER"), "gold" if int(GS.cargo.get(str(q.goodId), 0)) > 0 and not ready else "paper", Vector2(180, 64))
	bd.disabled = ready or int(GS.cargo.get(str(q.goodId), 0)) <= 0
	bd.pressed.connect(func():
		var r: Array = GS.permit_turn_in()
		refresh()
		msg.text = L.t(r[0], r[1]))
	row.add_child(bd)
	var bc := UISkin.button(L.t("PQ_CLAIM"), "gold" if ready else "paper", Vector2(180, 64))
	bc.disabled = not ready
	bc.pressed.connect(func():
		var r: Array = GS.permit_claim()
		refresh()
		msg.text = L.t(r[0], r[1]))
	row.add_child(bc)
	list.add_child(row)

func _invest_rows() -> void:
	var GS = GameState
	var lv: int = GS.harbor_level(port_id)
	var hi: Dictionary = GS.data.get("HarborInvest", {})
	var nx: int = GS.harbor_next_at(port_id)
	var st := _label(L.t("INV_STATUS", {"name": L.t("HARBOR_LV_%d" % lv), "inv": _commas(int(GS.harbor.get(port_id, 0))), "next": L.t("INV_MAXED") if nx < 0 else _commas(nx), "sell": "%.0f" % (float(hi.SELL_BONUS[lv - 1]) * 100.0), "disc": "%.0f" % (float(hi.COST_DISCOUNT[lv - 1]) * 100.0)}), 17, INK)
	st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	list.add_child(st)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 12)
	row.add_theme_constant_override("v_separation", 6)
	for amt in hi.get("OPTIONS", []):
		var b := UISkin.button(L.t("INV_BTN", {"n": _commas(int(amt))}), "gold" if GS.coins >= int(amt) else "paper", Vector2(180, 64))
		b.add_theme_font_size_override("font_size", 17)
		b.disabled = GS.coins < int(amt)
		b.pressed.connect(func():
			var r: Array = GS.invest(int(amt))
			refresh()
			msg.text = "\n".join(r.map(func(x): return L.t(x[0], x[1]))))
		row.add_child(b)
	list.add_child(row)

func refresh() -> void:
	if port_id == "":
		return
	var GS = GameState
	if L.title_font:
		title.add_theme_font_override("font", L.title_font)
	title.text = L.t("MARKET_TITLE", {"port": GS.port_name(port_id)})
	close_btn.text = L.t("CLOSE")
	header.text = L.t("FUNDS", {"coins": _commas(GS.coins), "used": GS.cargo_used(), "cap": GS.cargo_cap(), "day": GS.day + 1})
	var sd: Dictionary = GS.ship_def()
	# Mobile: full-width status and 64px actions scroll with the goods.
	var nar := OS.has_feature("mobile") or DisplayServer.window_get_size().x < 1000
	header.visible = not nar
	_layout_services(nar)
	ship_line.add_theme_font_size_override("font_size", 16 if nar else 17)
	ship_line.text = (L.t("SVC_STATUS_SHORT", {"coins": _commas(GS.coins), "used": GS.cargo_used(), "cap": GS.cargo_cap(), "hull": GS.hull, "maxh": int(sd.get("hull", 100)), "crew": GS.crew, "sup": GS.supplies}) if nar else L.t("SVC_STATUS", {"hull": GS.hull, "maxh": int(sd.get("hull", 100)), "crew": GS.crew, "maxc": int(sd.get("crew", 20)), "sup": GS.supplies, "maxs": GS.MAX_SUPPLIES, "morale": GS.morale}))
	# Keep each translated status field together at the desktop width.
	if not nar:
		var fields := ship_line.text.split(" · ")
		if fields.size() == 4:
			ship_line.text = fields[0] + " · " + fields[1] + "\n" + fields[2] + " · " + fields[3]
	for b in svc_btns:
		(b as Button).text = L.t(str((b as Button).get_meta("key")))
	var has_yard := bool(GS.port(port_id).get("shipyard", false))
	yard_btn.visible = has_yard
	if not has_yard:
		yard_mode = false
	yard_btn.text = L.t("MARKET_TITLE", {"port": ""}).strip_edges() if yard_mode else L.t("SHIPYARD_BTN")
	lic_btn.visible = GS.has_harbormaster(port_id)
	var nl: Dictionary = GS.next_license()
	lic_btn.text = L.t("LIC_BTN_MAX") if nl.is_empty() else L.t("LIC_BTN", {"fee": _commas(int(nl.fee))})
	lic_btn.disabled = nl.is_empty()
	aud_btn.visible = GS.has_palace(port_id)
	var nt: Dictionary = GS.next_title()
	aud_btn.text = L.t("AUD_BTN_MAX") if nt.is_empty() else L.t("AUD_BTN", {"name": GS.title_name(GS.title)})
	aud_btn.disabled = nt.is_empty()
	for c in list.get_children():
		c.queue_free()
	inv_btn.text = L.t("MARKET_TITLE", {"port": ""}).strip_edges() if inv_mode else L.t("INV_OPEN")
	var ov: float = GS.order_current(port_id)
	order_btn.text = L.t("ORDER_BTN", {"v": int(floor(ov + 0.5)), "name": GS.order_label(ov)})
	pq_btn.visible = not GS.permit_quest(port_id).is_empty()
	pq_btn.text = L.t("MARKET_TITLE", {"port": ""}).strip_edges() if pq_mode else L.t("PQ_BTN")
	if pq_mode:
		title.text = L.t("PQ_TITLE", {"port": GS.port_name(port_id)})
		_permit_rows()
		return
	if inv_mode:
		title.text = L.t("INV_TITLE", {"port": GS.port_name(port_id)})
		_invest_rows()
		return
	if yard_mode:
		title.text = L.t("SHIPYARD_TITLE", {"port": GS.port_name(port_id)})
		_ship_rows()
		return
	var narrow := OS.has_feature("mobile") or DisplayServer.window_get_size().x < 1000
	var odd := false
	for row in _goods_for_port():
		var gid: String = row[0]
		odd = not odd
		var bg := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.55, 0.40, 0.22, 0.10 if odd else 0.0)
		sb.border_color = Color(0.55, 0.40, 0.22, 0.35)
		sb.border_width_bottom = 1
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		bg.add_theme_stylebox_override("panel", sb)
		var line := HBoxContainer.new()
		line.custom_minimum_size = Vector2(0, 72)
		line.add_theme_constant_override("separation", 10)
		bg.add_child(line)
		var icon := TextureRect.new()
		icon.texture = _icon(gid)
		icon.custom_minimum_size = Vector2(56, 56)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(icon)
		var have := int(GS.cargo.get(gid, 0))
		var basis := float(GS.basis.get(gid, 0.0))
		var sp: int = GS.sell_price(port_id, gid)
		var profit := ""
		if have > 0 and basis > 0.0:
			var d := sp - int(floor(sp * GS.tariff_rate(port_id))) - int(round(basis))
			profit = ("▲%d" % d) if d >= 0 else ("▼%d" % -d)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_child(info)
		var name_row := HBoxContainer.new()
		info.add_child(name_row)
		var name := _label(GS.good_name(gid), 21, INK)
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if L.title_font:
			name.add_theme_font_override("font", L.title_font)
		name_row.add_child(name)
		var tag_color := Color(0.62, 0.38, 0.10) if row[1] == "TAG_PRODUCE" else (Color(0.16, 0.34, 0.52) if row[1] == "TAG_DEMAND" else INK_SOFT)
		name_row.add_child(_label("  " + L.t(row[1]), 15, tag_color))
		info.add_child(_label(L.t("PRICE_LINE", {"buy": GS.buy_price(port_id, gid), "sell": sp}) + "   " + L.t("HAVE", {"n": have}), 16, INK_SOFT))
		if profit != "":
			var pr := _label(profit, 16, Color(0.18, 0.45, 0.18) if profit.begins_with("▲") else Color(0.62, 0.15, 0.08))
			pr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(pr)
		var lock: Array = GS.buy_lock(port_id, gid)
		if not lock.is_empty():
			var lk := _label(L.t(lock[0], lock[1]), 14, Color(0.55, 0.20, 0.10))
			lk.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			info.add_child(lk)
		var b1 := UISkin.button(L.t("BUY"), "gold" if lock.is_empty() else "paper", Vector2(116, 64))
		b1.disabled = not lock.is_empty()
		b1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b1.pressed.connect(func(): _act(GS.buy(port_id, gid, 1)))
		line.add_child(b1)
		if not narrow:
			var b5 := UISkin.button("×5", "gold", Vector2(96, 64))
			b5.disabled = not lock.is_empty()
			b5.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			b5.pressed.connect(func(): _act(GS.buy(port_id, gid, 5)))
			line.add_child(b5)
		var s1 := UISkin.button(L.t("SELL"), "ink", Vector2(116, 64))
		s1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		s1.disabled = have <= 0
		s1.pressed.connect(func(): _act(GS.sell(port_id, gid, 1)))
		line.add_child(s1)
		if not narrow:
			var sa := UISkin.button(L.t("SELL_ALL"), "ink", Vector2(104, 64))
			sa.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			sa.disabled = have <= 0
			sa.pressed.connect(func(): _act(GS.sell(port_id, gid, int(GS.cargo.get(gid, 0)))))
			line.add_child(sa)
		list.add_child(bg)

func _act(err: String) -> void:
	var map := {"돈이 모자라요": "ERR_COINS", "화물칸이 가득 찼어요": "ERR_CARGO", "팔 물건이 없어요": "ERR_NONE"}
	msg.text = L.t(map[err]) if map.has(err) else err
	if err == "" and GameState.last_tariff > 0:
		msg.text = L.t("TARIFF_PAID", {"n": GameState.last_tariff})
	if err == "" and GameState.last_rep_up:
		msg.text += ("\n" if msg.text != "" else "") + L.t("REP_UP")
	for lu in GameState.last_level_up:
		msg.text += ("\n" if msg.text != "" else "") + L.t("CAREER_UP", {"name": L.t("CAREER_" + str(lu[0])), "lv": int(lu[1])})
	if err != "" and GameState.last_done > 0:
		msg.text += "  " + L.t("PARTIAL", {"n": GameState.last_done})
	refresh()

func _commas(n: int) -> String:
	var s := str(abs(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
