extends Node
## Optional battle-only left-hand visuals. The original Human/BoneAttachment
## path stays intact for old saves and for weapons with authored two-hand poses.
const Human = preload("res://scripts/human.gd")
var man: Node3D
var _at: BoneAttachment3D
var _active := ""
var _item := "legacy"
var _enabled := false
var _state := ""
var _clip := ""
var _position := -1.0

func sync(actor: Node3D, active: String, item: String, eligible: bool) -> void:
	man = actor
	process_priority = 21 # Human's own animation and grip are applied at priority 20.
	if not eligible or item == "legacy":
		set_process(false)
		_clear_own()
		_active = active
		_item = "legacy"
		_enabled = false
		return
	if active == _active and item == _item and _enabled and (item == "" or (is_instance_valid(_at) and _at.get_parent() == man.skel)):
		return
	# Resolve the genuine registered scene before touching any current model.
	var g: Node3D
	if item != "":
		var path := Human.DIR + "arm_%s.glb" % item
		if not ResourceLoader.exists(path):
			return
		var packed := load(path) as PackedScene
		if packed == null: return
		g = packed.instantiate() as Node3D
		if g == null: return
	_clear_own()
	_active = active
	_item = item
	_enabled = true
	# Only the exact built-in left prop is replaced. A bow's primary left
	# attachment and arbitrary accessory nodes are never deleted by this path.
	var original := str(Human.ARMS[active][1])
	if original != "":
		var expected := Human.DIR + "arm_%s.glb" % original
		var bone := "lowerarm_l" if original == "shield" else "hand_l"
		for child in man.skel.get_children():
			if child is BoneAttachment3D and child.bone_name == bone and child.get_child_count() == 1 and child.get_child(0).scene_file_path == expected:
				man.skel.remove_child(child)
				child.queue_free()
	if g:
		_at = BoneAttachment3D.new()
		man.skel.add_child(_at)
		_at.bone_name = "lowerarm_l" if item == "shield" else "hand_l"
		_at.add_child(g)
		for m in g.find_children("*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).material_override = man._arm_mat(str(m.name), item)
		man._pose(g, item, 1)
	_state = ""
	_clip = ""
	_position = -1.0
	_update_grip()
	set_process(true)

func _clear_own() -> void:
	if is_instance_valid(_at):
		if _at.get_parent(): _at.get_parent().remove_child(_at)
		if not _at.is_queued_for_deletion(): _at.queue_free()
	_at = null

func _process(_d: float) -> void:
	if not _enabled or not is_instance_valid(man) or not is_instance_valid(man.skel) or not man.anim:
		return
	if _item != "" and (not is_instance_valid(_at) or _at.get_parent() != man.skel):
		set_process(false)
		return
	# Existing shield guard is an authored loop; do not change the actual
	# attack/reaction clips or their movement/event timelines.
	if _item == "shield" and man._state.ends_with("_guard") and man._state != "shield_guard" and man.anim.has_animation("shield_guard"):
		man.play("shield_guard", 0.25)
	var clip := str(man.anim.current_animation)
	var p: float = man.anim.current_animation_position if clip != "" else -1.0
	if _state != man._state or clip != _clip or p + 0.0001 < _position:
		_update_grip()
	_state = man._state
	_clip = clip
	_position = p

func _update_grip() -> void:
	# The imported clips do not animate finger bones. Human.grip refreshes
	# them on a state change; this mirrors that same visual operation on left.
	var fist: bool = _item == "" and man._state in ["run", "sprint"]
	var radius: float = Human.GRIP_R.get(_item, 0.0155 if _item != "" else (0.007 if fist else 0.015))
	man._fingers("l", false, _item != "" or fist, radius, false, false)
