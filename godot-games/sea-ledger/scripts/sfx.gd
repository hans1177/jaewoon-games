extends Node
## 소리(자동 로드 Sfx): 효과음 + 배경음악 + 자연 소리(오너 2026-12-27 18:17 "Bgm 및 음원 연결도 필요").
## 효과음은 Sfx.play("coin"). 모든 버튼은 누르면 딸깍(자동 연결).
## 음악은 부르지 않는다: 지금 떠 있는 화면을 보고 스스로 고르고, 바뀔 때 부드럽게 섞는다.
## 출처 docs/AUDIO.md · 만드는 법 tools/sfx_gen.py·ambience_gen.py·bgm_adopt.py. --mute 또는 Sfx.muted 로 끔. 크기는 설정(vol_music·vol_sfx).

## 이름이 바뀐 더 좋은 녹음: 예전 이름으로 불러도 새 소리가 난다
## 로블판 효과음으로 바꿔 낸다(오너 2026-12-27 21:47 "로블처럼 효과음도"): 코드가 부르는 이름 → 로블판 소리
const BETTER := {"paper": "page", "coin": "coins", "click": "tap", "deny": "error", "bell": "bell_r", "gull": "gull_r", "splash": "splash_r", "stamp": "contract", "reload": "reload_r", "rope": "rope_r", "win": "fanfare", "reel_hit": "hit", "reel_miss": "armor", "catch": "reward", "ui_ok": "confirm"}
## 화면 스크립트 → [음악, 자연 소리]. "" 는 끄기, "=" 는 아래 화면 것을 그대로
const VIEW := {"title_ui": ["title", ""], "sea_battle_view": ["battle", "amb_sea"], "land_battle": ["battle", ""], "duel": ["battle", ""], "hunt_view": ["wild", "amb_forest"], "herd_view": ["wild", "amb_forest"], "puppy_view": ["home", "amb_port"], "explore_view": ["wild", "amb_forest"],
	"fishing_view": ["sea", "amb_sea"], "work_view": ["work", "work"], "room_view": ["room", "room"], "table_game": ["tavern", "amb_tavern"], "table_duel": ["tavern", "amb_tavern"], "table_pairs": ["tavern", "amb_tavern"], "table_lineup": ["tavern", "amb_tavern"]}
## 나라 → 같이 쓰는 문화권 곡(원판 Sfx.portMusic)
const CULTURE := {"ireland": "scotland", "prussia": "germany", "hansa": "germany", "gujarat": "malabar", "bengal": "malabar", "coromandel": "malabar", "hejaz": "ottoman", "levant": "ottoman", "mesopotamia": "ottoman", "cuba": "new_spain", "new_granada": "new_spain", "peru": "new_spain", "mozambique": "swahili"}
const MARKET := {"germany": "market_germany", "prussia": "market_germany", "hansa": "market_germany"}
const STORY := {"sad": "sad", "grief": "sad", "dread": "sad", "storm": "storm", "tense": "storm", "horror": "sad", "fire": "storm"}
const FADE := 0.9
const CALM := 1.2           # 새 화면이 이만큼 이어져야 음악을 바꾼다(잠깐 스치는 화면마다 끊기던 것)
## 자연 소리는 바탕에만 깔린다(오너 2026-12-27 21:42 "바닷소리 너무 크고"). 파일마다 크기가 달라 여기서 맞춘다(dB)
const LEVEL := {"amb_sea": -17.0, "amb_port": -15.0, "amb_forest": -15.0, "amb_storm": -8.0, "amb_tavern": -9.0, "amb_fire": -2.0, "battle": -1.0}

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
var _hold := 0.0            # 승리·패배 가락이 울리는 동안


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	muted = OS.get_cmdline_user_args().has("--mute") or DisplayServer.get_name() == "headless"
	for f in DirAccess.get_files_at("res://assets/sfx"):
		var n := f.trim_suffix(".import").trim_suffix(".remap")
		if n.get_extension() in ["wav", "ogg"] and not streams.has(n.get_basename()): streams[n.get_basename()] = load("res://assets/sfx/" + n)
	for i in 14:
		var a := AudioStreamPlayer.new()
		add_child(a)
		pool.append(a)
	for i in 2:
		var a := AudioStreamPlayer.new()
		a.volume_db = -80.0
		add_child(a)
		decks.append(a)
	get_tree().node_added.connect(_on_node_added)
	load_volume.call_deferred()


func _exit_tree() -> void:
	# Explicitly release playback handles before the audio autoload is destroyed.
	for player in decks + pool:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	if is_instance_valid(_voice):
		_voice.stop()
		_voice.stream = null
	streams.clear()
	views.clear()
	decks.clear()
	pool.clear()

func load_volume() -> void:
	var s: Dictionary = L._load_settings()
	vol_music = clampf(float(s.get("vol_music", 0.6)), 0.0, 1.0)
	vol_sfx = clampf(float(s.get("vol_sfx", 0.9)), 0.0, 1.0)


func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("sfx_off"):
		(n as BaseButton).pressed.connect(func(): play("click"))
	var s: Script = n.get_script()
	if s and VIEW.has(s.resource_path.get_file().get_basename()) or n.has_meta("bgm"): views.append(n)
	elif s and s.resource_path.get_file() == "story_scene.gd": views.append(n)


var _click := false
var _last := -999
var _at := {}
func play(name: String, db := 0.0, pitch := 1.0) -> void:
	if muted or vol_sfx <= 0.0: return
	if name == "click":
		_click = true
		return
	if name in ["win", "lose"] and db >= 0.0 and views.any(func(v): return is_instance_valid(v) and v.get_script() and v.get_script().resource_path.get_file().contains("battle")):
		sting(name)   # 큰 싸움 끝에는 가락 하나만(효과음과 겹치지 않게)
		return
	_emit(name, db, pitch)


func _emit(name: String, db: float, pitch: float) -> void:
	if streams.has(BETTER.get(name, "")): name = BETTER[name]
	if not streams.has(name): return
	var ms := Time.get_ticks_msec()
	var interval := 280 if name == "stream_water" else 55
	if ms - int(_at.get(name, -999)) < interval: return   # 개울 연속 물소리의 중첩도 제한
	_at[name] = ms
	_last = ms
	var busy := 0
	for a in pool: if a.playing: busy += 1
	for a in pool:
		if not a.playing:
			a.stream = streams[name]
			a.volume_db = db + linear_to_db(vol_sfx) - 2.0 * maxf(0.0, busy - 2)   # 여럿이 울리면 조금씩 낮춘다
			a.pitch_scale = pitch
			a.play()
			break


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


## 음악 하나, 자연 소리 하나. 앞 곡이 다 사라진 뒤에 다음 곡을 튼다: 두 곡이 겹쳐 울리던 것(오너 21:43 "오디오 충돌")
var _new := ["", ""]
var _calm := [0.0, 0.0]
var _candidate := ["", ""]
var _mute_latched := false
func _process(d: float) -> void:
	if muted:
		if not _mute_latched:
			_mute_latched = true
			for player in decks:
				player.volume_db = -80.0
				player.stream_paused = true
			for player in pool:
				if player.playing: player.stop()
			if _voice and _voice.playing: _voice.stop()
			_calm = [0.0, 0.0]
			_hold = 0.0
			_click = false
		return
	if _mute_latched:
		_mute_latched = false
		# A muted loop is paused rather than recreated, avoiding duplicate playback handles.
		var wanted := want()
		_new = [str(wanted[0]), str(wanted[1])]
		_candidate = _new.duplicate()
		for player in decks: player.stream_paused = false
	if _click:   # 단추 소리는 그 틀에 다른 소리가 없을 때만
		_click = false
		if Time.get_ticks_msec() - _last > 40: _emit("click", -8.0, 1.0)
	_hold -= d
	for k in 2:
		var a: AudioStreamPlayer = decks[k]
		var talk: bool = _voice != null and _voice.playing
		var reading := views.any(func(v): return is_instance_valid(v) and v.is_inside_tree() and v.has_method("scene_audio") and v.is_visible_in_tree() and bool(v.get("typing")))
		var full := (vol_music * (0.35 if talk else (0.78 if reading else 1.0)) if k == 0 else vol_sfx * 0.8 * (0.5 if talk else (0.85 if reading else 1.0))) * db_to_linear(float(LEVEL.get(now[k], 0.0)))
		if _new[k] != now[k] or now[k] == "": full = 0.0
		var v := move_toward(db_to_linear(a.volume_db), full, d / FADE)
		a.volume_db = linear_to_db(maxf(v, 0.0001))
		if v <= 0.002 and full == 0.0 and (_new[k] != now[k] or now[k] == ""):
			if a.playing: a.stop()
			if _new[k] != now[k]: _start(k, _new[k], true)
	_t -= d
	if _t > 0.0: return
	_t = 0.2
	var w := want()
	for k in 2:
		if k == 0 and _hold > 0.0: continue
		var wanted := str(w[k])
		if wanted == _new[k]:
			_calm[k] = 0.0
			_candidate[k] = wanted
		else:
			if wanted != _candidate[k]:
				_candidate[k] = wanted
				_calm[k] = 0.0
			_calm[k] += 0.2
			if _calm[k] >= CALM or now[k] == "":
				_new[k] = wanted
				_calm[k] = 0.0


func _start(k: int, id: String, loop: bool) -> void:
	now[k] = id
	_new[k] = id
	var p := "res://assets/audio/%s.ogg" % id
	if id == "" or not ResourceLoader.exists(p):
		return
	var a: AudioStreamPlayer = decks[k]
	var s := load(p) as AudioStreamOggVorbis
	if s == null: return   # 파일이 깨졌으면 조용히
	s.loop = loop
	a.stream = s
	a.volume_db = -60.0 if loop else linear_to_db(maxf(0.001, vol_music))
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
			if v.has_method("scene_audio"): return v.scene_audio(base)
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
		return [port_music(GameState.port_id, m.get("market") and m.market.visible), "amb_port"]
	return ["storm", "amb_storm"] if sea > 1.4 else ["sea", "amb_sea"]


static func _has(id: String) -> bool: return ResourceLoader.exists("res://assets/audio/%s.ogg" % id)

## 항구 음악 고르는 차례(원판 그대로): 교역소는 나라 시장곡 → 나라 → 문화권 → 해역 시장곡 → 해역 → 시장, 부두는 나라 → 문화권 → 해역 → 항구
static func port_music(pid: String, market: bool) -> String:
	var c := str(GameState.port(pid).get("country", ""))
	var k: String = CULTURE.get(c, c)
	var r := str(GameState.data.get("HarborGrow", {}).get("region", {}).get(pid, ""))
	for id in ([MARKET.get(c, ""), "nation_" + c, "nation_" + k, "market_" + r, "region_" + r, "market"] if market else ["nation_" + c, "nation_" + k, "region_" + r, "title"]):
		if id != "" and _has(id): return id
	return "title"
