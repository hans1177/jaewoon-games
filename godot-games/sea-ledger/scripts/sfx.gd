extends Node
## 소리(자동 로드 Sfx): 효과음 + 배경음악 + 자연 소리(오너 2026-12-27 18:17 "Bgm 및 음원 연결도 필요").
## 효과음은 Sfx.play("coin"). 모든 버튼은 누르면 딸깍(자동 연결).
## 음악은 부르지 않는다: 지금 떠 있는 화면을 보고 스스로 고르고, 바뀔 때 부드럽게 섞는다.
## 출처 docs/AUDIO.md · 만드는 법 tools/sfx_gen.py·ambience_gen.py·bgm_adopt.py. --mute 또는 Sfx.muted 로 끔. 크기는 설정(vol_music·vol_sfx).

## 이름이 바뀐 더 좋은 녹음: 예전 이름으로 불러도 새 소리가 난다
const BETTER := {"paper": "page", "coin": "coins"}
## 화면 스크립트 → [음악, 자연 소리]. "" 는 끄기, "=" 는 아래 화면 것을 그대로
const VIEW := {"title_ui": ["title", ""], "sea_battle_view": ["battle", "amb_sea"], "land_battle": ["battle", ""], "duel": ["battle", ""], "hunt_view": ["wild", "amb_forest"], "herd_view": ["wild", "amb_forest"], "puppy_view": ["home", "amb_port"], "explore_view": ["wild", "amb_forest"],
	"fishing_view": ["sea", "amb_sea"], "work_view": ["work", "work"], "room_view": ["room", "room"], "table_game": ["tavern", "amb_tavern"], "table_duel": ["tavern", "amb_tavern"], "table_pairs": ["tavern", "amb_tavern"], "table_lineup": ["tavern", "amb_tavern"]}
const LAND := {"atlantic_europe": "europe", "mediterranean": "europe", "north_sea": "north", "red_sea": "middle_east", "west_africa": "middle_east", "east_africa": "middle_east", "south_asia": "india", "east_asia": "east_asia", "southeast_asia": "southeast_asia", "americas": "americas"}   # 아프리카 음악은 아직 없어 가까운 고장 것을 쓴다
const IBERIA := ["portugal", "spain", "castile"]
const NORTH := ["england", "scotland", "netherlands", "denmark", "sweden", "norway", "hansa", "germany"]
const STORY := {"sad": "sad", "grief": "sad", "dread": "sad", "storm": "storm", "tense": "storm"}
const FADE := 1.6

var streams := {}
var pool: Array[AudioStreamPlayer] = []
var muted := false
var vol_music := 0.6
var vol_sfx := 0.9
var decks: Array = []       # 음악 둘, 자연 소리 둘(서로 섞는다)
var now := ["", ""]
var on := [0, 0]
var views: Array = []
var _t := 0.0
var _reg := {}
var _hold := 0.0            # 승리·패배 가락이 울리는 동안


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	muted = OS.get_cmdline_user_args().has("--mute") or DisplayServer.get_name() == "headless"
	for f in DirAccess.get_files_at("res://assets/sfx"):
		var n := f.trim_suffix(".import").trim_suffix(".remap")
		if n.get_extension() in ["wav", "ogg"] and not streams.has(n.get_basename()): streams[n.get_basename()] = load("res://assets/sfx/" + n)
	for i in 8:
		var a := AudioStreamPlayer.new()
		add_child(a)
		pool.append(a)
	for i in 4:
		var a := AudioStreamPlayer.new()
		a.volume_db = -80.0
		add_child(a)
		decks.append(a)
	get_tree().node_added.connect(_on_node_added)
	load_volume.call_deferred()


func load_volume() -> void:
	var s: Dictionary = L._load_settings()
	vol_music = clampf(float(s.get("vol_music", 0.6)), 0.0, 1.0)
	vol_sfx = clampf(float(s.get("vol_sfx", 0.9)), 0.0, 1.0)


func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("sfx_off"):
		(n as BaseButton).pressed.connect(func(): play("click", -6.0))
	var s: Script = n.get_script()
	if s and VIEW.has(s.resource_path.get_file().get_basename()) or n.has_meta("bgm"): views.append(n)
	elif s and s.resource_path.get_file() == "story_scene.gd": views.append(n)


func play(name: String, db := 0.0, pitch := 1.0) -> void:
	if muted or vol_sfx <= 0.0: return
	if streams.has(BETTER.get(name, "")): name = BETTER[name]
	if not streams.has(name): return
	for a in pool:
		if not a.playing:
			a.stream = streams[name]
			a.volume_db = db + linear_to_db(vol_sfx)
			a.pitch_scale = pitch
			a.play()
			break
	if name in ["win", "lose"] and db >= 0.0 and views.any(func(v): return is_instance_valid(v) and v.get_script() and v.get_script().resource_path.get_file().contains("battle")): sting(name)


## 사람 목소리 한마디: 음악을 잠깐 낮춘다
var _voice: AudioStreamPlayer
func speak(s: AudioStream) -> void:
	if muted or s == null: return
	if _voice == null:
		_voice = AudioStreamPlayer.new()
		add_child(_voice)
	_voice.stream = s
	_voice.volume_db = linear_to_db(maxf(0.001, vol_sfx)) + 1.0
	_voice.play()


## 크게 이기고 졌을 때 잠깐 울리는 가락
func sting(id: String) -> void:
	_start(0, id, false)
	_hold = 14.0


func _process(d: float) -> void:
	if muted: return
	_hold -= d
	for i in 4:   # 서서히 섞기
		var a: AudioStreamPlayer = decks[i]
		var k := i / 2
		var full := (vol_music * (0.45 if _voice and _voice.playing else 1.0) if k == 0 else vol_sfx * 0.55) if i % 2 == on[k] and now[k] != "" else 0.0
		var v := move_toward(db_to_linear(a.volume_db), full, d / FADE)
		a.volume_db = linear_to_db(maxf(v, 0.0001))
		if v <= 0.001 and a.playing and full == 0.0: a.stop()
	_t -= d
	if _t > 0.0: return
	_t = 0.4
	var w := want()
	if _hold <= 0.0 and w[0] != now[0]: _start(0, w[0], true)
	if w[1] != now[1]: _start(1, w[1], true)


func _start(k: int, id: String, loop: bool) -> void:
	now[k] = id
	on[k] = 1 - on[k]
	var p := "res://assets/audio/%s.ogg" % id
	if id == "" or not ResourceLoader.exists(p):
		return
	var a: AudioStreamPlayer = decks[k * 2 + on[k]]
	var s := load(p) as AudioStreamOggVorbis
	if s == null: return   # 파일이 깨졌으면 조용히
	s.loop = loop
	a.stream = s
	a.volume_db = -60.0
	a.play()


## 지금 화면에 맞는 [음악, 자연 소리]
func want() -> Array:
	var base := _place()
	views = views.filter(func(v): return is_instance_valid(v) and v.is_inside_tree())
	for i in range(views.size() - 1, -1, -1):
		var v: Node = views[i]
		if v is CanvasItem and not (v as CanvasItem).is_visible_in_tree(): continue
		if v.has_meta("bgm"): return [str(v.get_meta("bgm")), base[1]]
		var k: String = v.get_script().resource_path.get_file().get_basename()
		if k == "story_scene":
			var s: String = STORY.get(str(v.get("mood")), "")
			if s != "": return [s, base[1]]
			continue
		var r: Array = VIEW[k]
		if r[0] == "work":
			var j: String = str(v.job.get("kind", "")) if v.get("job") else ""
			return ["home", "amb_fire"] if j in ["craft", "cook"] else ["wild", "amb_forest"]
		if r[0] == "room": return ["home", "amb_fire"] if str(v.get("kind")) == "home" else ["tavern", "amb_tavern"]
		return r
	return base


func _place() -> Array:   # 항구·바다
	var m := get_tree().current_scene
	if m == null or m.get("docked") == null: return [now[0], now[1]]
	var sea: float = m.sea_state
	if m.docked or (m.get("market") and m.market.visible):
		if _reg.is_empty(): _reg = JSON.parse_string(FileAccess.get_file_as_string("res://data/port_regions.json"))
		var land: String = LAND.get(str(_reg.get(GameState.port_id, "")), "europe")
		var c := str(GameState.port(GameState.port_id).get("country", ""))
		if land == "europe": land = "iberia" if c in IBERIA else ("north" if c in NORTH else "europe")
		return ["port_" + land, "amb_port"]
	return ["storm", "amb_storm"] if sea > 1.4 else ["sea", "amb_sea"]
