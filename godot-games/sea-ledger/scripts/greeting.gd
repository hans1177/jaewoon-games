extends RefCounted
## 교역소에 들어서면 상인이 그 고장 말로 한마디(오너 2026-12-27 18:46·18:58 "음성, 로블처럼"): 자막 없이 목소리만.
## 말은 로블판 Shared/Sfx.luau 그대로(data/greeting.json). 녹음(assets/audio/greet/<말>_<때><번호>_<목소리>.ogg, tools/greet_voice.py)이 있으면 그것,
## 없으면 기기에 깔린 그 말의 읽어 주기 목소리, 그것도 없으면 조용히 지나간다. 스무 초 안에 되풀이하지 않는다.
const DIR := "res://assets/audio/greet/"
static var _d := {}
static var _last := -100000


static func data() -> Dictionary:
	if _d.is_empty(): _d = JSON.parse_string(FileAccess.get_file_as_string("res://data/greeting.json"))
	return _d


## [말 갈래, 때(morning·day·evening), 몇 번째]
static func pick(pid: String, hour: int, roll: float) -> Array:
	var lang: String = data().country.get(str(GameState.port(pid).get("country", "")), "en")
	var when := "morning" if hour >= 5 and hour < 11 else ("evening" if hour >= 18 or hour < 5 else "day")
	return [lang, when, int(roll * 97.0) % (data().voice[lang][when] as Array).size()]


static func voice_of(pid: String) -> int:   # 항구마다 늘 같은 상인: 남자 아니면 여자
	var n := 0
	for c in pid.to_utf8_buffer(): n += c
	return n % 2


static func file(p: Array, v: int) -> String:
	for q in [v, 1 - v]:
		var f := DIR + "%s_%s%d_%d.ogg" % [p[0], p[1], p[2], q]
		if ResourceLoader.exists(f): return f
	return ""


static func hail(pid: String) -> void:
	if Sfx.muted or Sfx.vol_sfx <= 0.0 or Time.get_ticks_msec() - _last < 20000: return
	_last = Time.get_ticks_msec()
	var r := randf()
	var p := pick(pid, int(Time.get_time_dict_from_system().hour), r)
	var f := file(p, voice_of(pid))
	if f != "":
		Sfx.speak(load(f))
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH): return
	var voices := DisplayServer.tts_get_voices_for_language(p[0])
	if voices.is_empty(): return
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(str(data().voice[p[0]][p[1]][p[2]]), voices[voice_of(pid) % voices.size()], int(Sfx.vol_sfx * 70.0), 1.0, 0.95)
