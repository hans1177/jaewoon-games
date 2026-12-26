extends Node
## 효과음(자동 로드 Sfx). 소리는 tools/sfx_gen.py 로 수식 합성한 assets/sfx/*.wav(외부 자산·AI 없음).
## 모든 버튼은 누르면 딸깍(자동 연결). 나머지는 Sfx.play("coin") 처럼 부른다. --mute 또는 Sfx.muted 로 끔.

const NAMES := ["click", "paper", "coin", "lever", "reel_hit", "reel_miss", "win", "lose", "bell", "deny", "shot", "reload", "whoosh", "splash", "rope", "flop", "stamp"]
var streams := {}
var pool: Array[AudioStreamPlayer] = []
var muted := false


func _ready() -> void:
	muted = OS.get_cmdline_user_args().has("--mute") or DisplayServer.get_name() == "headless"
	for n in NAMES:
		var p := "res://assets/sfx/%s.wav" % n
		if ResourceLoader.exists(p):
			streams[n] = load(p)
	for i in 8:
		var a := AudioStreamPlayer.new()
		add_child(a)
		pool.append(a)
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(n: Node) -> void:
	if n is BaseButton and not n.has_meta("sfx_off"):
		(n as BaseButton).pressed.connect(func(): play("click", -6.0))


func play(name: String, db := 0.0, pitch := 1.0) -> void:
	if muted or not streams.has(name):
		return
	for a in pool:
		if not a.playing:
			a.stream = streams[name]
			a.volume_db = db
			a.pitch_scale = pitch
			a.play()
			return
