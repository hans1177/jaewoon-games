extends Node
## 언어(자동 로드 싱글턴 L). 한국어·영어·일본어·중국어 간체. 설정에서 바꾸고 user://settings.json 에 저장.
## 처음 켤 때는 기기(나중에 스팀) 언어를 보고 고른다. 번역표: i18n/ui.csv
signal changed
const LANGS := ["ko", "en", "ja", "zh_CN"]
const LANG_NAMES := {"ko": "한국어", "en": "English", "ja": "日本語", "zh_CN": "简体中文"}
var lang := "ko"
var table := {}   # key → {lang: text}

func _ready() -> void:
	_load_csv("res://i18n/ui.csv")
	_load_glossary("res://store/glossary.csv")
	var saved := _load_settings()
	if saved.has("lang") and LANGS.has(saved.lang):
		lang = saved.lang
	else:
		var sys := OS.get_locale()
		lang = "ko" if sys.begins_with("ko") else ("ja" if sys.begins_with("ja") else ("zh_CN" if sys.begins_with("zh") else "en"))
	_apply_fonts()
	# Theme inheritance stops at non-Control/Window nodes (e.g. CanvasLayer).
	# Attach the shared UI theme to each unthemed branch, including later UI.
	get_tree().node_added.connect(_attach_ui_theme)
	_attach_existing_ui(get_tree().root)

func _load_csv(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var header := f.get_csv_line()
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() < 2 or row[0] == "":
			continue
		var entry := {}
		for i in range(1, min(row.size(), header.size())):
			entry[header[i]] = row[i]
		table[row[0]] = entry

# 용어집: type,id,ko,en,ja,zh-Hans → names["port:lisbon"] = {ko, en, ja, zh_CN}
var names := {}
func _load_glossary(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var header := f.get_csv_line()
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() < 6 or row[0] == "":
			continue
		names[row[0] + ":" + row[1]] = {"ko": row[2], "en": row[3], "ja": row[4], "zh_CN": row[5]}

## 항구·상품·국가 이름(kind: port/good/nation). 번역이 없으면 원본 한국어 이름.
func name_of(kind: String, id: String, fallback: String) -> String:
	var e: Dictionary = names.get(kind + ":" + id, {})
	var v: String = e.get(lang, "")
	return v if v != "" else fallback

func t(key: String, args := {}) -> String:
	var e: Dictionary = table.get(key, {})
	var s: String = e.get(lang, e.get("ko", key))
	for k in args:
		s = s.replace("{" + str(k) + "}", str(args[k]))
	return s

func set_lang(l: String) -> void:
	if not LANGS.has(l):
		return
	lang = l
	_save_settings({"lang": l})
	_apply_fonts()
	changed.emit()

# 글꼴: 언어마다 첫 글꼴을 바꾸고 나머지는 대체(폴백)로 둔다. 제목은 명조, 본문은 고딕.
var title_font: FontFile
var body_font: FontFile
var _ui_theme := Theme.new()
var _font_pairs := {}
func _font(name: String) -> FontFile:
	return load("res://assets/fonts/%s" % name) as FontFile

func _apply_fonts() -> void:
	# Hold prior locale fonts alive: existing shaped text may still use their RIDs
	# until the shared theme's change notification is processed (Godot 4.3).
	var font_key := "ko" if lang == "en" else lang
	if _font_pairs.has(font_key):
		title_font = _font_pairs[font_key][0]
		body_font = _font_pairs[font_key][1]
	else:
		var order: Array = {"ko": ["KR", "JP", "SC"], "en": ["KR", "JP", "SC"], "ja": ["JP", "KR", "SC"], "zh_CN": ["SC", "JP", "KR"]}[lang]
		# 용량 절약: 명조는 한글만 넣고, 일본어·중국어 제목은 같은 언어의 고딕을 쓴다.
		var sans := []
		for code in order:
			var f := _font("NotoSans%s-Medium-sub.otf" % code)
			if f: sans.append(f)
		if sans.is_empty():
			return
		var latin := load("res://assets/fonts/DejaVuSans-Latin-sub.ttf") as FontFile
		if latin:
			sans.append(latin)  # İ 등 CJK 글꼴에 없는 라틴 확장 글자
		var serif_kr := _font("NotoSerifKR-Bold-sub.otf")
		title_font = (serif_kr if (lang == "ko" or lang == "en") and serif_kr else sans[0] as FontFile).duplicate()
		title_font.fallbacks = sans
		body_font = (sans[0] as FontFile).duplicate()
		body_font.fallbacks = sans.slice(1)
		_font_pairs[font_key] = [title_font, body_font]
	# Keep the same Theme resource so already-open branches update on locale changes.
	_ui_theme.default_font = body_font
	_ui_theme.default_font_size = 18
	get_tree().root.theme = _ui_theme

func _attach_existing_ui(node: Node) -> void:
	_attach_ui_theme(node)
	for child in node.get_children():
		_attach_existing_ui(child)

func _attach_ui_theme(node: Node) -> void:
	if body_font == null:
		return
	var parent := node.get_parent()
	if parent is Control or parent is Window:
		return # inherits through uninterrupted themed parent chain
	if node is Control and node.theme == null:
		node.theme = _ui_theme
	elif node is Window and node.theme == null:
		node.theme = _ui_theme

func _load_settings() -> Dictionary:
	var f := FileAccess.open("user://settings.json", FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()) if f else null
	return d if d is Dictionary else {}

func _save_settings(d: Dictionary) -> void:
	var cur := _load_settings()
	cur.merge(d, true)
	var f := FileAccess.open("user://settings.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(cur))
