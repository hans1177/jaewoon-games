extends Node
class_name BuildingInteriorTransition
## Opt-in interior coordinator. The existing player controller owns input, movement,
## camera motion and collision safety. Supply an independent cell host outside the
## exterior hierarchy and a verified return Marker3D at a safe exterior location.

signal phase_changed(phase: int)
signal transition_failed(reason: StringName)

enum Phase { EXTERIOR, ENTERING, INTERIOR, EXITING }

var phase: Phase = Phase.EXTERIOR
var active_building_id: String = ""
var active_port_id: String = ""
var fade_seconds: float = 0.24
var load_timeout_seconds: float = 12.0

var _interior: Node3D
var _exterior: Node3D
var _actor: Node3D
var _return_anchor: Marker3D
var _return_transform: Transform3D
var _previous_camera: Camera3D
var _exterior_visible: bool
var _exterior_process_mode: Node.ProcessMode
var _get_control: Callable
var _set_control: Callable
var _validate_spawn: Callable
var _fade: ColorRect

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0.0
	layer.add_child(_fade)
	_fade.visible = false

func _phase(next: Phase) -> void:
	phase = next
	phase_changed.emit(phase)

func _fail(reason: StringName) -> bool:
	transition_failed.emit(reason)
	return false

func _live(node: Variant) -> bool:
	return is_instance_valid(node) and node is Node and node.is_inside_tree() and not node.is_queued_for_deletion()

func _safe_transform(t: Transform3D) -> bool:
	return t.is_finite() and absf(t.basis.determinant()) > 0.00001

func _spawn_ok(actor: Node3D, target: Transform3D, active_scene: Node3D) -> bool:
	if not _validate_spawn.is_valid() or not _safe_transform(target):
		return false
	var allowed: Variant = _validate_spawn.call(actor, target, active_scene)
	return typeof(allowed) == TYPE_BOOL and allowed

func _control_ok() -> bool:
	return _get_control.is_valid() and _set_control.is_valid() and typeof(_get_control.call()) == TYPE_BOOL

func _fade_to(alpha: float) -> void:
	if not is_instance_valid(_fade):
		return
	_fade.visible = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	if fade_seconds <= 0.0:
		_fade.modulate.a = alpha
	else:
		var tween := create_tween()
		tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_property(_fade, "modulate:a", alpha, fade_seconds)
		await tween.finished
	if alpha <= 0.0:
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade.visible = false

func _packed_scene(source: Variant) -> PackedScene:
	if source is PackedScene:
		return source
	if typeof(source) != TYPE_STRING or not String(source).begins_with("res://"):
		return null
	var path := String(source)
	if not ResourceLoader.exists(path, "PackedScene"):
		return null
	var request := ResourceLoader.load_threaded_request(path, "PackedScene")
	if request != OK and request != ERR_BUSY:
		return null
	var deadline := Time.get_ticks_msec() + int(maxf(load_timeout_seconds, 0.1) * 1000.0)
	while Time.get_ticks_msec() < deadline:
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			return ResourceLoader.load_threaded_get(path) as PackedScene
		if status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return null
		await get_tree().process_frame
	return null

## access(port_id, building_id) -> bool. Must be caller-supplied and fail closed.
## get_control() -> bool, set_control(bool) restore externally-owned control state.
## validate_spawn(actor, target, scene) -> bool. Required: the caller must
## certify actual body clearance/terrain/nav safety, not just marker existence.
## entry_path and optional camera_path are relative to the loaded Node3D.
## Empty camera_path is only for an independently controlled actor-follow camera.
## host must be an independently isolated cell (not a child of exterior or actor).
func enter(port_id: String, building_id: String, source: Variant, exterior: Node3D,
		actor: Node3D, host: Node3D, return_anchor: Marker3D, entry_path: NodePath,
		access: Callable, get_control: Callable, set_control: Callable,
		camera_path: NodePath = NodePath(""), validate_spawn: Callable = Callable()) -> bool:
	if phase != Phase.EXTERIOR:
		return _fail(&"busy_or_already_inside")
	if port_id.is_empty() or building_id.is_empty() or not access.is_valid():
		return _fail(&"access_unavailable")
	var allowed: Variant = access.call(port_id, building_id)
	if typeof(allowed) != TYPE_BOOL or not allowed:
		return _fail(&"access_denied")
	if not _live(exterior) or not _live(actor) or not _live(host) or not _live(return_anchor):
		return _fail(&"invalid_exterior")
	if (actor == exterior or actor == host or exterior == host
			or exterior.is_ancestor_of(actor) or exterior.is_ancestor_of(host)
			or host.is_ancestor_of(exterior) or actor.is_ancestor_of(host)
			or host.is_ancestor_of(actor) or actor.is_ancestor_of(exterior)
			or not exterior.is_ancestor_of(return_anchor)):
		return _fail(&"invalid_cell_hierarchy")
	if exterior.get_viewport() != actor.get_viewport() or host.get_viewport() != actor.get_viewport():
		return _fail(&"invalid_cell_viewport")
	if not _live(actor.get_viewport().get_camera_3d()):
		return _fail(&"exterior_camera_missing")
	_validate_spawn = validate_spawn
	if entry_path.is_empty() or not _spawn_ok(actor, return_anchor.global_transform, exterior):
		return _fail(&"invalid_return_anchor")
	_get_control = get_control
	_set_control = set_control
	if not _control_ok():
		return _fail(&"invalid_control_callbacks")
	var control_before: bool = _get_control.call()
	_phase(Phase.ENTERING)
	_set_control.call(false)
	await _fade_to(1.0)
	var packed: PackedScene = await _packed_scene(source)
	if packed == null or not _live(exterior) or not _live(actor) or not _live(host) or not _live(return_anchor):
		return await _abort_enter(&"interior_load_failed", control_before)
	if not _spawn_ok(actor, return_anchor.global_transform, exterior):
		return await _abort_enter(&"invalid_return_anchor", control_before)
	var raw := packed.instantiate()
	if not raw is Node3D:
		if is_instance_valid(raw):
			raw.free()
		return await _abort_enter(&"invalid_interior_root", control_before)
	var cell := raw as Node3D
	# Validate the authored entry and camera before giving the scene a ready callback.
	var entry := cell.get_node_or_null(entry_path) as Marker3D
	var room_camera: Camera3D = null
	if not camera_path.is_empty():
		room_camera = cell.get_node_or_null(camera_path) as Camera3D
	if (not is_instance_valid(entry) or not cell.is_ancestor_of(entry)
			or (not camera_path.is_empty() and (not is_instance_valid(room_camera)
			or not cell.is_ancestor_of(room_camera)))):
		cell.free()
		return await _abort_enter(&"invalid_interior_anchor", control_before)
	_previous_camera = actor.get_viewport().get_camera_3d()
	host.add_child(cell)
	# Wait for at least one completed physics step before the caller tests the
	# new room's collision shapes. Movement remains locked and the fade opaque.
	await get_tree().physics_frame
	await get_tree().physics_frame
	if (not _live(cell) or not _live(entry) or not _live(actor) or not _live(exterior)
			or not _live(return_anchor) or not _live(_previous_camera)
			or not _spawn_ok(actor, entry.global_transform, cell)
			or not _spawn_ok(actor, return_anchor.global_transform, exterior)
			or (not camera_path.is_empty() and not _live(room_camera))):
		if is_instance_valid(cell):
			cell.queue_free()
		if _live(_previous_camera):
			_previous_camera.make_current()
		return await _abort_enter(&"invalid_interior_transform", control_before)
	_exterior = exterior
	_actor = actor
	_interior = cell
	_return_anchor = return_anchor
	_return_transform = return_anchor.global_transform
	_exterior_visible = exterior.visible
	_exterior_process_mode = exterior.process_mode
	exterior.visible = false
	exterior.process_mode = Node.PROCESS_MODE_DISABLED
	actor.global_transform = entry.global_transform
	if _live(room_camera):
		room_camera.make_current()
	active_port_id = port_id
	active_building_id = building_id
	await _fade_to(0.0)
	if _set_control.is_valid():
		_set_control.call(control_before)
	_phase(Phase.INTERIOR)
	return true

func _abort_enter(reason: StringName, control_before: bool) -> bool:
	await _fade_to(0.0)
	if _set_control.is_valid():
		_set_control.call(control_before)
	_phase(Phase.EXTERIOR)
	return _fail(reason)

func _return_abort(reason: StringName, control_before: bool) -> bool:
	# The exterior may have been temporarily reactivated to synchronize its
	# collisions. Keep it suspended until a safe return actually succeeds.
	if _live(_exterior):
		_exterior.process_mode = Node.PROCESS_MODE_DISABLED
	await _fade_to(0.0)
	if _set_control.is_valid():
		_set_control.call(control_before)
	_phase(Phase.INTERIOR)
	return _fail(reason)

func _return_available() -> bool:
	return (_live(_actor) and _live(_exterior) and _live(_interior)
		and _live(_previous_camera) and _control_ok())

func exit() -> bool:
	if phase != Phase.INTERIOR:
		return _fail(&"not_inside_or_busy")
	if not _return_available():
		return _fail(&"return_unavailable")
	if not _safe_transform(_return_transform):
		return _fail(&"invalid_return_transform")
	var control_before: bool = _get_control.call()
	_phase(Phase.EXITING)
	_set_control.call(false)
	await _fade_to(1.0)
	if not _return_available():
		return await _return_abort(&"return_unavailable", control_before)
	# Godot CollisionObject3D's default DISABLE_MODE_REMOVE removes physics
	# bodies while their ancestor's process mode is disabled. Reactivate the
	# exterior while the screen remains opaque, and let one physics step
	# complete BEFORE a return-placement query. The controller must gate
	# simulation by phase if its own scripts have gameplay side effects.
	_exterior.process_mode = _exterior_process_mode
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not _return_available():
		return await _return_abort(&"return_unavailable", control_before)
	var target := _return_transform
	# A valid still-present marker can move with its exterior; otherwise use the
	# validated snapshot from entering, never the interior spawn or origin.
	if (_live(_return_anchor) and _exterior.is_ancestor_of(_return_anchor)
			and _safe_transform(_return_anchor.global_transform)):
		target = _return_anchor.global_transform
	if not _spawn_ok(_actor, target, _exterior):
		return await _return_abort(&"return_spawn_rejected", control_before)
	_exterior.visible = _exterior_visible
	_actor.global_transform = target
	_previous_camera.make_current()
	_interior.queue_free()
	_interior = null
	_return_anchor = null
	_previous_camera = null
	_exterior = null
	_actor = null
	active_building_id = ""
	active_port_id = ""
	await _fade_to(0.0)
	if _set_control.is_valid():
		_set_control.call(control_before)
	_phase(Phase.EXTERIOR)
	return true
