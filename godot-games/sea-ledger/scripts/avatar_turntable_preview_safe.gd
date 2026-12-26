extends "res://scripts/avatar_turntable_preview.gd"
class_name AvatarTurntablePreviewSafe
## Use the guarded access registry; V2 base remains an opt-in prototype only.
const Guarded=preload("res://scripts/avatar_appearance_registry_access.gd")
func show_selection(registry:Registry,draft:=true)->bool:
	if not registry is Guarded:
		clear_preview()
		return false
	return super.show_selection(registry,draft)

func has_display_avatar()->bool:
	return renderer_available() and is_instance_valid(_avatar) and not _installed.is_empty()
