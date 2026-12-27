extends Control
## Standalone background-only discovery adapter. Add before the game's card,
## foreground and HUD. Caller owns progression and graphic-quality policy.
## Native Godot 4.3 Ogg Theora; one player, one stream. 960x540 display content
## decodes to 960x544 (Theora macroblock padding). Clip the final four rows.
signal video_state_changed(category: String, active: bool, reason: String)
const IDS := ["relic", "mineral", "zoology", "botany", "site", "geography", "military",
	"astronomy", "navigation", "weather", "myth", "art", "language", "lost",
	"medicine", "mystery", "philosophy", "physics", "chemistry", "shipbuilding", "goods", "architecture"]
const CANVAS := Vector2(1920, 1080)
const CODED_DISPLAY := Vector2(1920, 1088)
const START_TIMEOUT := 2.0
const STALL_TIMEOUT := 2.0
@export_dir var asset_directory := "res://assets/reveal"
@export var low_quality := false

var _category := ""
var _still: TextureRect
var _player: VideoStreamPlayer
var _active := false
var _start_wait := 0.0
var _stall_wait := 0.0
var _last_position := 0.0
var _last_reason := "idle"

func _ready() -> void:
	size = CANVAS
	custom_minimum_size = CANVAS
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_still = TextureRect.new()
	_still.name = "StillFallback"
	_still.size = CANVAS
	_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_still.stretch_mode = TextureRect.STRETCH_SCALE
	_still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_still)
	_player = VideoStreamPlayer.new()
	_player.name = "NativeLoopPlayer"
	_player.expand = true
	_player.size = CODED_DISPLAY
	_player.position = Vector2.ZERO
	_player.loop = true
	_player.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_player.hide()
	add_child(_player)
	set_process(false)
	# Allow callers to select category before adding the adapter to the tree.
	if _category != "":
		_load_selected()

func _exit_tree() -> void:
	_release_video()

func set_category(value: String) -> bool:
	# Reject unknown IDs without interrupting the current valid background.
	if not value in IDS:
		return false
	if value == _category and is_node_ready() and (_active or _player.stream != null or low_quality):
		return _still.texture != null
	_category = value
	if not is_node_ready():
		return true
	return _load_selected()

func set_low_quality(value: bool) -> void:
	if low_quality == value:
		return
	low_quality = value
	if is_node_ready() and _category != "":
		if value:
			_fallback("low_quality")
		else:
			_load_selected()

func stop() -> void:
	if not is_node_ready():
		_category = ""
		return
	_fallback("stopped")

func selected_category() -> String:
	return _category

func is_video_active() -> bool:
	return _active and is_instance_valid(_player) and _player.is_playing()

func video_reason() -> String:
	return _last_reason

func _load_selected() -> bool:
	_release_video()
	_still.show()
	var still_path := asset_directory.path_join("%s_bg.webp" % _category)
	_still.texture = null
	if ResourceLoader.exists(still_path, "Texture2D"):
		_still.texture = ResourceLoader.load(still_path, "Texture2D") as Texture2D
	if low_quality:
		_fallback("low_quality")
		return _still.texture != null

	var video_path := asset_directory.path_join("%s_loop.ogv" % _category)
	if not ResourceLoader.exists(video_path, "VideoStream"):
		_fallback("missing_video")
		return _still.texture != null
	var stream := ResourceLoader.load(video_path, "VideoStream") as VideoStreamTheora
	if stream == null:
		_fallback("invalid_video")
		return _still.texture != null
	_player.stream = stream
	_player.loop = true
	_player.paused = false
	_last_reason = "starting"
	_player.play()
	# Retain still image until a native decoder frame has progressed.
	_start_wait = 0.0
	_stall_wait = 0.0
	_last_position = 0.0
	set_process(true)
	return true

func _release_video() -> void:
	set_process(false)
	_active = false
	_start_wait = 0.0
	_stall_wait = 0.0
	_last_position = 0.0
	if is_instance_valid(_player):
		_player.stop()
		_player.stream = null
		_player.hide()
	if is_instance_valid(_still):
		_still.show()

func _fallback(reason: String) -> void:
	_release_video()
	_last_reason = reason
	video_state_changed.emit(_category, false, reason)

func _process(delta: float) -> void:
	if not is_instance_valid(_player) or _player.stream == null:
		_fallback("decoder_unavailable")
		return
	var pos := _player.stream_position
	# A normal loop resets position toward zero, counted as progress.
	var progressed := absf(pos - _last_position) > .0001
	if progressed:
		_stall_wait = 0.0
	else:
		_stall_wait += delta
	_last_position = pos
	if not _active:
		_start_wait += delta
		var tex := _player.get_video_texture()
		var tex_size := tex.get_size() if tex != null else Vector2.ZERO
		if _player.is_playing() and pos > .04 and tex_size.x == 960.0 and (tex_size.y == 540.0 or tex_size.y == 544.0):
			# Godot 4.3 verified coded 544; also tolerate a backend exposing the 540 display size.
			_player.size = tex_size * 2.0
			_active = true
			_player.show()
			_still.hide()
			_last_reason = "playing"
			video_state_changed.emit(_category, true, _last_reason)
		elif _start_wait >= START_TIMEOUT:
			_fallback("decoder_start_timeout")
		return
	if not _player.is_playing():
		_fallback("decoder_stopped")
	elif _stall_wait >= STALL_TIMEOUT:
		_fallback("decoder_stalled")
