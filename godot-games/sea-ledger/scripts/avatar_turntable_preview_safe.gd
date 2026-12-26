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

# Receipt describes the actual installed full-camera display, not anatomy QA.
func full_display_receipt(registry:Guarded)->Dictionary:
	if _taking or not has_display_avatar() or not is_visible_in_tree() or not _avatar.is_visible_in_tree():return {}
	if not is_instance_valid(_display) or not _display.is_visible_in_tree() or _display.texture!=_view.get_texture() or _view.render_target_update_mode!=SubViewport.UPDATE_ALWAYS:return {}
	var token:=registry.token()
	if token.is_empty() or token.scope!=Registry.REAL_SCOPE or _identity(token)!=_installed or not registry.current_token_matches(token,true):return {}
	var img:=_view.get_texture().get_image()
	if not frame_has_pixels(img):return {}
	var display_rect:=_display.get_global_rect()
	var ratio:=minf(display_rect.size.x/img.get_width(),display_rect.size.y/img.get_height())
	var drawn_size:=Vector2(img.get_size())*ratio
	var rect:=Rect2(display_rect.position+(display_rect.size-drawn_size)*0.5,drawn_size)
	return {"token":token.duplicate(true),"generation":_generation,"rect":rect,"image":img}
