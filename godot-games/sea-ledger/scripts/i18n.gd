extends Node
## 언어(자동 로드 싱글턴 L). 한국어·영어·일본어·중국어 간체. 설정에서 바꾸고 user://settings.json 에 저장.
## 처음 켤 때는 기기(나중에 스팀) 언어를 보고 고른다. 번역표: i18n/ui.csv
signal changed
const LANGS := ["ko", "en", "ja", "zh_CN"]
const LANG_NAMES := {"ko": "한국어", "en": "English", "ja": "日本語", "zh_CN": "简体中文"}
var lang := "ko"
var table := {}   # key → {lang: text}

func _ready() -> void:
	get_tree().node_added.connect(_wrap)
	changed.connect(func():
		for t in ["Label", "Button", "RichTextLabel"]:
			for n in get_tree().root.find_children("*", t, true, false): _wrap(n))
	_load_csv("res://i18n/ui.csv")
	_load_glossary("res://store/glossary.csv")
	var saved := _load_settings()
	if saved.has("lang") and LANGS.has(saved.lang):
		lang = saved.lang
	else:
		var sys := OS.get_locale()
		lang = "ko" if sys.begins_with("ko") else ("ja" if sys.begins_with("ja") else ("zh_CN" if sys.begins_with("zh") else "en"))
	_apply_fonts()

## 한국어는 낱말 중간에서 줄을 바꾸지 않는다("필/요한" 방지). 글자 언어에 구절 단위 줄바꿈을 붙인다.
func _wrap(n: Node) -> void:
	if n is Label or n is Button or n is RichTextLabel:
		n.language = "ko@lw=phrase" if lang == "ko" else ""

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
	return josa(s) if lang == "ko" else s

## 「시난과(와)」 → 「시난과」: 앞 글자의 받침을 보고 알맞은 토씨 하나만 남긴다
const JOSA := [["을(를)", "을", "를"], ["를(을)", "을", "를"], ["이(가)", "이", "가"], ["가(이)", "이", "가"], ["은(는)", "은", "는"], ["는(은)", "은", "는"], ["과(와)", "과", "와"], ["와(과)", "과", "와"], ["(으)로", "으로", "로"], ["으로(로)", "으로", "로"], ["로(으로)", "으로", "로"]]
static func josa(s: String) -> String:
	if not s.contains("("): return s
	for j in JOSA:
		var at := s.find(j[0])
		while at > 0:
			var i := at - 1
			while i > 0 and s[i] in ["」", "』", "\"", "'", ")", " ", "”", "’"]: i -= 1
			var c := s.unicode_at(i)
			var tail := (c - 0xAC00) % 28 if c >= 0xAC00 and c <= 0xD7A3 else (1 if s[i] in ["0", "1", "3", "6", "7", "8"] else 0)
			var closed: bool = tail > 0 and not (j[1] == "으로" and (tail == 8 or s[i] in ["1", "7", "8"]))   # ㄹ 받침은 「로」
			s = s.substr(0, at) + (j[1] if closed else j[2]) + s.substr(at + (j[0] as String).length())
			at = s.find(j[0], at)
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
func _font(name: String) -> FontFile:
	return load("res://assets/fonts/%s" % name) as FontFile

func _apply_fonts() -> void:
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
	var th := Theme.new()
	th.default_font = body_font
	th.default_font_size = 18
	get_tree().root.theme = th
	# CanvasLayer 아래 UI 는 루트 창 테마를 못 물려받는다(고도 4.3). 테마가 없는 모든 UI 의 기본 글꼴도 같은 글꼴로.
	# 그동안 내 PC 는 시스템 한글 글꼴로 대신 그려져 문제가 안 보였고, 빌드 서버·사용자 PC 에선 네모(□)로 나왔다.
	ThemeDB.fallback_font = body_font
	ThemeDB.fallback_font_size = 18
	var dt := ThemeDB.get_default_theme()
	if dt:
		dt.default_font = body_font
		dt.default_font_size = 18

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
