extends Control
## 생활 탭의 요리 개발 편집기. 재료·조리법 판정과 완료 정산은 기존 Life/WorkView만 담당한다.
signal closed
signal start(recipe: Dictionary, what: String)
signal tavern
signal trade(gid: String)
const Life = preload("res://scripts/life.gd")
var initial := {}
var pid := ""
var bases: Array = []
var base: Dictionary = {}
var op := "add"
var slot := 0
var what := ""
var recipes: OptionButton
var ops: OptionButton
var choices: OptionButton
var details: Label
var go: Button
var find: Button
var lesson: Label
var nar := false

func _ready() -> void:
	nar = UISkin.small()
	pid = GameState.port_id
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.06, 0.045, 0.025, 0.97)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 14 if nar else 70
	panel.offset_right = -panel.offset_left
	panel.offset_top = 10 if nar else 30
	panel.offset_bottom = -panel.offset_top
	panel.add_theme_stylebox_override("panel", UISkin.page())
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6 if nar else 12)
	panel.add_child(col)
	var top := HBoxContainer.new()
	col.add_child(top)
	var title := _text(L.t("LF_COOK") + " · " + L.t("CK_BOOK", {"n": GameState.saga.recipes.size()}), 22 if nar else 30, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var x := UISkin.button(L.t("CLOSE"), "paper", Vector2(110, 52))
	x.pressed.connect(func(): closed.emit())
	top.add_child(x)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	var body := HBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12 if nar else 24)
	sc.add_child(body)
	var editor := VBoxContainer.new()
	editor.custom_minimum_size.x = 300 if nar else 410
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor.add_theme_constant_override("separation", 6 if nar else 10)
	body.add_child(editor)
	editor.add_child(_text(L.t("CKX_BASE"), 16 if nar else 20, true))
	recipes = _option(editor)
	editor.add_child(_text(L.t("CKX_CHANGE"), 16 if nar else 20, true))
	ops = _option(editor)
	choices = _option(editor)
	var receipt := PanelContainer.new()
	receipt.custom_minimum_size.x = 300 if nar else 410
	receipt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	receipt.add_theme_stylebox_override("panel", UISkin.card(nar))
	body.add_child(receipt)
	var notes := VBoxContainer.new()
	notes.add_theme_constant_override("separation", 6 if nar else 10)
	receipt.add_child(notes)
	lesson = _text("", 15 if nar else 18)
	notes.add_child(lesson)
	notes.add_child(HSeparator.new())
	details = _text("", 15 if nar else 18)
	notes.add_child(details)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	var tb := UISkin.button(L.t("CKX_TAVERN"), "paper", Vector2(0, 52))
	tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb.pressed.connect(func(): tavern.emit())
	row.add_child(tb)
	find = UISkin.button(L.t("CKX_TRADE"), "ink", Vector2(0, 52))
	find.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	find.pressed.connect(func():
		if _local_trade(what): trade.emit(what))
	row.add_child(find)
	go = UISkin.button(L.t("CKX_START"), "gold", Vector2(0, 52))
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.pressed.connect(_begin)
	row.add_child(go)
	for b in row.get_children():
		b.add_theme_font_size_override("font_size", 15 if nar else 18)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	recipes.item_selected.connect(func(_i): _choose_base())
	ops.item_selected.connect(func(_i): _choose_op())
	choices.item_selected.connect(func(_i): _choose_what())
	bases = Life.bases()
	for b in bases:
		recipes.add_item(_recipe_name(b))
		recipes.set_item_metadata(recipes.item_count - 1, b)
	var at := 0
	var wanted := str(initial.get("base", ""))
	if wanted == "": wanted = "base:" + pid
	for i in bases.size():
		if str(bases[i].key) == wanted: at = i
	if not bases.is_empty(): recipes.select(at)
	_choose_base()
	var q: Dictionary = GameState.Quests.by_id("q_tavern_%s_recipe" % pid)
	if GameState.discovered.has("recipe_tavern_" + pid):
		lesson.text = L.t("CKX_LOCAL_LEARNED", {"port": GameState.port_name(pid)})
	elif not q.is_empty() and str(q.get("portId", "")) == pid and GameState.quest_visible(q) == "":
		lesson.text = L.t("CKX_LOCAL_LESSON", {"port": GameState.port_name(pid)})
	else:
		lesson.text = L.t("RM_RECIPE_UNAVAILABLE") if q.is_empty() else L.t("CKX_LOCAL_LOCKED", {"port": GameState.port_name(pid)})

func _text(s: String, px: int, head := false) -> Label:
	var l := Label.new()
	l.text = s
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
	if head and L.title_font: l.add_theme_font_override("font", L.title_font)
	return l

func _option(parent: Control) -> OptionButton:
	var b := OptionButton.new()
	b.custom_minimum_size.y = 52 if nar else 54
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 16 if nar else 19)
	if L.title_font: b.add_theme_font_override("font", L.title_font)
	UISkin.flat_skin(b, "ink")
	parent.add_child(b)
	var p := b.get_popup()
	p.add_theme_font_size_override("font_size", 16 if nar else 19)
	p.add_theme_stylebox_override("panel", UISkin.page())
	p.add_theme_stylebox_override("hover", UISkin.flat(Color(0.78, 0.60, 0.30), Color(0.44, 0.28, 0.10)))
	p.add_theme_color_override("font_color", Color(0.24, 0.14, 0.06))
	p.add_theme_color_override("font_hover_color", Color(0.16, 0.09, 0.03))
	p.add_theme_constant_override("v_separation", 18 if nar else 12)
	return b

func _recipe_name(b: Dictionary) -> String:
	if L.lang == "ko": return str(b.name)
	var p := str(b.key).trim_prefix("base:") if str(b.key).begins_with("base:") else ""
	return (GameState.port_name(p) + " · " if p != "" else "") + " + ".join((b.ings as Array).map(func(i): return _ing_name(str(i)))) + " · " + _method_name(str(b.method))

func _method_name(id: String) -> String:
	return L.t("CKX_M_" + id.to_upper())

func _ing_name(id: String) -> String:
	if not id.begins_with("game:"): return GameState.good_name(id)
	var species := id.substr(5)
	var name := str(Life.data().species.get(species, {}).get("name", species))
	return L.t("CKX_GAME_MEAT", {"name": L.name_of("species", species, name)})

func _choose_base() -> void:
	base = {} if recipes.selected < 0 else recipes.get_item_metadata(recipes.selected)
	ops.clear()
	if base.is_empty():
		choices.clear()
		_update()
		return
	ops.add_item(L.t("CK_ADD"))
	ops.set_item_metadata(0, ["add", 0])
	ops.add_item(L.t("CK_METHOD"))
	ops.set_item_metadata(1, ["method", 0])
	for i in (base.ings as Array).size():
		ops.add_item(L.t("CK_SWAP", {"what": _ing_name(str(base.ings[i]))}))
		ops.set_item_metadata(ops.item_count - 1, ["swap", i])
	ops.select(0)
	_choose_op()

func _choose_op() -> void:
	what = ""
	choices.clear()
	if ops.selected < 0:
		_update()
		return
	var selected: Array = ops.get_item_metadata(ops.selected)
	op = str(selected[0])
	slot = int(selected[1])
	if op == "method":
		for m in Life.data().methods:
			if str(m.id) == str(base.method): continue
			choices.add_item(_method_name(str(m.id)) + (" · " + L.t("CKX_KITCHEN_SHORT") if int(m.kitchen) > 0 else ""))
			choices.set_item_metadata(choices.item_count - 1, str(m.id))
	else:
		var all: Array = Life.data().tags.keys() + Life.data().meats.keys()
		all = all.filter(func(id): return not (base.ings as Array).has(id))
		all.sort_custom(func(a, b):
			var ar := 0 if Life.has_ing(str(a)) else (1 if _local_trade(str(a)) else 2)
			var br := 0 if Life.has_ing(str(b)) else (1 if _local_trade(str(b)) else 2)
			return ar < br if ar != br else _ing_name(str(a)) < _ing_name(str(b)))
		for id in all:
			choices.add_item(_ing_name(str(id)) + " · " + L.t("CKX_READY" if Life.has_ing(str(id)) else "CKX_MISSING"))
			choices.set_item_metadata(choices.item_count - 1, str(id))
	if choices.item_count > 0: choices.select(0)
	_choose_what()

func _choose_what() -> void:
	what = "" if choices.selected < 0 else str(choices.get_item_metadata(choices.selected))
	_update()

func _local_trade(id: String) -> bool:
	if id == "" or id.begins_with("game:") or not GameState.data.get("Goods", {}).has(id): return false
	var p: Dictionary = GameState.port(pid)
	return (p.get("produces", []) as Array).has(id) or (p.get("demands", []) as Array).has(id)

func _sources(id: String) -> String:
	if id == "" or Life.has_ing(id): return ""
	if id.begins_with("game:"):
		var h: Dictionary = Life.here()
		if (h.get("common", []) as Array).has(id.substr(5)) or (h.get("rare", []) as Array).has(id.substr(5)):
			return L.t("CKX_HUNT_HERE")
		return L.t("CKX_HUNT_AWAY")
	if _local_trade(id):
		var lock: Array = GameState.buy_lock(pid, id)
		return L.t("CKX_MARKET_HERE") + (" · " + L.t(lock[0], lock[1]) if not lock.is_empty() else "")
	var ports := PackedStringArray()
	for p in GameState.data.get("Ports", {}):
		if p == pid or GameState.knowledge(str(p)) not in ["known", "visited"] or not GameState.Saga.is_open(str(p), GameState.year()): continue
		var d: Dictionary = GameState.port(str(p))
		if (d.get("produces", []) as Array).has(id) or (d.get("demands", []) as Array).has(id):
			ports.append(GameState.port_name(str(p)))
			if ports.size() >= 4: break
	return L.t("CKX_MARKET_AWAY", {"ports": " · ".join(ports)}) if not ports.is_empty() else L.t("CKX_MARKET_UNKNOWN")

func _owned(id: String) -> String:
	if id.begins_with("game:"):
		return L.t("CKX_HUNT_OWN", {"n": int(GameState.saga.hunted.get(id.substr(5), 0))})
	var n := int(GameState.cargo.get(id, 0))
	return L.t("CKX_CARGO", {"n": n}) + (" · " + L.t("CKX_RECORDED") if n == 0 and Life.has_ing(id) else "")

# Only the existing acquire/structural rules are previewed. Flavor experiments may still fail in Life.develop.
func _block() -> String:
	if base.is_empty() or what == "": return "CK_BASE"
	var ings: Array = (base.ings as Array).duplicate()
	var method := str(base.method)
	if op == "add":
		if ings.has(what): return "CK_SAME"
		ings.append(what)
	elif op == "swap":
		if slot < 0 or slot >= ings.size() or ings.has(what): return "CK_SAME"
		ings[slot] = what
	else:
		if Life.method_def(what).is_empty() or what == method: return "CK_SAME"
		method = what
	if ings.size() > 4 or GameState.saga.recipes.size() >= 300: return "CK_MAX"
	if int(Life.method_def(method).get("kitchen", 1)) > 0: return "CK_KITCHEN"
	if op != "method" and not Life.has_ing(what): return "CK_HAVE"
	var key := Life.recipe_key(ings, method)
	if (GameState.saga.recipes as Array).any(func(r): return str(r.key) == key): return "CK_KNOWN"
	return ""

func _update() -> void:
	var lines := PackedStringArray()
	lines.append(L.t("CKX_RULE"))
	if not base.is_empty():
		for id in base.ings:
			lines.append("%s · %s" % [_ing_name(str(id)), _owned(str(id))])
		if what != "":
			lines.append("")
			if op == "method": lines.append(L.t("CKX_NEW_METHOD", {"name": _method_name(what)}))
			else:
				lines.append(L.t("CKX_NEW_ING", {"name": _ing_name(what), "have": _owned(what), "status": L.t("CKX_READY" if Life.has_ing(what) else "CKX_MISSING")}))
				var src := _sources(what)
				if src != "": lines.append(src)
	var why := _block()
	if why != "": lines.append(L.t(why))
	details.text = "\n".join(lines)
	go.disabled = why != ""
	find.disabled = op == "method" or not _local_trade(what)

func _begin() -> void:
	if GameState.port_id != pid: return
	# Re-read the actual learned recipe before moving to the existing WorkView.
	var key := str(base.get("key", ""))
	base = {}
	for b in Life.bases():
		if str(b.key) == key: base = b
	_update()
	if _block() == "": start.emit({"base": key, "op": op, "slot": slot}, what)

func go_back() -> void:
	closed.emit()
