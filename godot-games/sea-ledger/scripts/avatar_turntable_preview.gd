extends Control
class_name AvatarTurntablePreview
## Opt-in single-SubViewport full-body turntable and face crop capture.
## Use an approved dressed complete assembly with verified explicit presentation
## markers. No standalone body/face mesh assembly or synthetic preview data.
## Popup/UI owner supplies the previous existing portrait as a fallback.
signal generated_portrait_ready(texture: Texture2D)
const Registry=preload("res://scripts/avatar_appearance_registry.gd")
const REQUIRED := ["FullLookAt","FullCamera","PortraitLookAt","PortraitCamera"]
const PORTRAIT_SIZE := Vector2i(256,256)
const MAX_CAPTURE_WAIT_MS := 2000

var fallback:Texture2D
var _view:SubViewport
var _display:TextureRect
var _world:Node3D
var _camera:Camera3D
var _avatar:Node3D
var _markers:Dictionary={}
var _installed:Dictionary={}
var _generation:=0
var _angle:=0.0
var _taking:=false
var _mobile:=false
var _preview_clips:Dictionary={}
var _playing:AnimationPlayer

func _ready() -> void:
	mouse_filter=Control.MOUSE_FILTER_STOP
	_view=SubViewport.new()
	_view.name="SinglePreview"
	_view.own_world_3d=true
	_view.transparent_bg=false
	_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	_view.size=Vector2i(512,512)
	add_child(_view)
	_world=Node3D.new()
	_view.add_child(_world)
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color(0.095,0.075,0.055)
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color(0.9,0.85,0.78)
	env.environment.ambient_light_energy=0.45
	_world.add_child(env)
	var key:=DirectionalLight3D.new()
	key.rotation_degrees=Vector3(-45,-35,0)
	key.light_color=Color(1.0,0.92,0.82)
	key.light_energy=1.15
	key.shadow_enabled=true
	_world.add_child(key)
	_camera=Camera3D.new()
	_camera.fov=38.0
	_camera.near=.05
	_camera.far=50.0
	_world.add_child(_camera)
	_camera.current=true
	_display=TextureRect.new()
	_display.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_display.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_display.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_display.texture=fallback
	add_child(_display)

func set_mobile_mode(enabled:bool) -> bool:
	if not is_instance_valid(_view) or _taking:
		return false
	_mobile=enabled
	# Render one bounded preview, not full native resolution and not a second
	# permanent portrait viewport. Portrait reuses the same viewport.
	_view.size=Vector2i(384,384) if enabled else Vector2i(512,512)
	return true

func renderer_available() -> bool:
	return DisplayServer.get_name()!="headless"

func _drop_avatar() -> void:
	_generation+=1
	_installed={}
	_markers={}
	_preview_clips={}
	_playing=null
	if is_instance_valid(_avatar):
		_world.remove_child(_avatar)
		_avatar.queue_free()
	_avatar=null
	if is_instance_valid(_view):
		_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
	if is_instance_valid(_display):
		_display.texture=fallback

func clear_preview() -> void:
	if not _taking:
		_drop_avatar()

func _camera_pair_ok(a:Vector3,b:Vector3) -> bool:
	if not a.is_finite() or not b.is_finite():
		return false
	var delta:=a-b
	return delta.length()>.12 and delta.length()<30.0 and absf(delta.normalized().dot(Vector3.UP))<.95

func _identity(t:Dictionary) -> Dictionary:
	if t.is_empty():
		return {}
	return {"id":t.id,"selection":t.selection.duplicate(true),"catalog_sha256":t.catalog_sha256,"scope":t.scope}

## Invalid selected source or bad presentation marker => existing fallback.
## No renderer in CI/headless => do not instantiate or claim a generated frame.
func show_selection(registry:Registry, draft:=true) -> bool:
	if _taking or not is_instance_valid(_view):
		return false
	var t:=registry.token(draft)
	if not renderer_available() or t.is_empty() or t.scope!=Registry.REAL_SCOPE:
		_drop_avatar()
		return false
	var scene:=registry.load_preview_scene(t,draft)
	if scene==null:
		_drop_avatar()
		return false
	var instantiated:=scene.instantiate()
	if not instantiated is Node3D:
		if instantiated!=null:instantiated.free()
		_drop_avatar()
		return false
	var next:=instantiated as Node3D
	# Require all markers before making it visible. No bounds guessing or
	# fallback rendering of an incomplete source body.
	var marker_nodes:Dictionary={}
	for name:String in REQUIRED:
		var found:=next.get_node_or_null("Presentation/"+name)
		if not found is Marker3D:
			next.free()
			_drop_avatar()
			return false
		marker_nodes[name]=found
	next.visible=false
	_world.add_child(next)
	var marker_pos:Dictionary={}
	for name:String in REQUIRED:
		marker_pos[name]=marker_nodes[name].global_position
	if not _camera_pair_ok(marker_pos.FullCamera,marker_pos.FullLookAt) or not _camera_pair_ok(marker_pos.PortraitCamera,marker_pos.PortraitLookAt) or not registry.current_token_matches(t,draft):
		_world.remove_child(next)
		next.queue_free()
		_drop_avatar()
		return false
	_drop_avatar()
	_avatar=next
	_markers=marker_pos
	_installed=_identity(t)
	_preview_clips=registry.preview_clips(t,draft)
	_angle=0.0
	_avatar.visible=true
	_view.size=Vector2i(384,384) if _mobile else Vector2i(512,512)
	_display.texture=_view.get_texture()
	_full_camera()
	_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	return true

func _full_camera() -> void:
	if _markers.is_empty():
		return
	var look:Vector3=_markers.FullLookAt
	var base:Vector3=_markers.FullCamera
	_camera.position=look+(base-look).rotated(Vector3.UP,_angle)
	_camera.fov=38.0
	_camera.look_at(look,Vector3.UP)

func view_direction(direction:String)->bool:
	if _taking or _markers.is_empty():return false
	match direction:
		"front":_angle=0.0
		"side":_angle=PI*.5
		"back":_angle=PI
		"other_side":_angle=PI*1.5
		_:return false
	_full_camera()
	return true

## Verified authored clips only, never arbitrary animation name or movement.
## Existing assembly review must certify in-place scene animation and garment fit.
func play_verified_clip(registry:Registry,id:String,draft:=true)->bool:
	if _taking or not is_instance_valid(_avatar) or not _preview_clips.has(id):return false
	var t:=registry.token(draft)
	if _identity(t)!=_installed or not registry.preview_clips(t,draft).has(id):return false
	var c:Dictionary=_preview_clips[id]
	var player:=_avatar.get_node_or_null(c.player_path) as AnimationPlayer
	if player==null or not _avatar.is_ancestor_of(player) or not player.has_animation(c.animation):return false
	if is_instance_valid(_playing):_playing.stop()
	_playing=player
	player.play(c.animation)
	return true

func orbit_by(horizontal_pixels:float) -> bool:
	if _taking or _markers.is_empty() or not is_finite(horizontal_pixels):
		return false
	_angle=fposmod(_angle-horizontal_pixels*.012,TAU)
	_full_camera()
	return true

func _gui_input(event:InputEvent) -> void:
	if event is InputEventScreenDrag:
		if orbit_by(event.relative.x):accept_event()
	elif event is InputEventMouseMotion and (event.button_mask&MOUSE_BUTTON_MASK_LEFT)!=0:
		if orbit_by(event.relative.x):accept_event()

## A nonuniform fully initialized image is required, not merely a Texture2D
## handle returned by a dummy renderer. This is not anatomical/image QA.
static func transparent_portrait_has_content(img:Image) -> bool:
	if not frame_has_pixels(img):
		return false
	var transparent:=0
	var opaque:=0
	for y in range(0,img.get_height(),maxi(1,img.get_height()/32)):
		for x in range(0,img.get_width(),maxi(1,img.get_width()/32)):
			var alpha:=img.get_pixel(x,y).a
			if alpha<.05:transparent+=1
			elif alpha>.8:opaque+=1
	return transparent>=12 and opaque>=12

static func frame_has_pixels(img:Image) -> bool:
	if img==null or img.is_empty() or img.get_width()<32 or img.get_height()<32:
		return false
	var first:=img.get_pixel(0,0)
	var distinct:=0
	for y in range(0,img.get_height(),maxi(1,img.get_height()/32)):
		for x in range(0,img.get_width(),maxi(1,img.get_width()/32)):
			var p:=img.get_pixel(x,y)
			if p.a>.9 and maxf(absf(p.r-first.r),maxf(absf(p.g-first.g),absf(p.b-first.b)))>.025:
				distinct+=1
	return distinct>=12

func _fallback(why:String) -> Dictionary:
	return {"ok":false,"generated":false,"texture":fallback,"reason":why}

## Capture only the currently committed approved selection. Await new actual
## render, revalidate token/dependencies and selection revision; return existing
## portrait instead if the frame is stale, invalid, blank or unavailable.
func capture_committed_portrait(registry:Registry) -> Dictionary:
	if not renderer_available():
		return _fallback("no_renderer")
	if _taking or not is_instance_valid(_avatar):
		return _fallback("no_current_avatar")
	var t:=registry.token(false)
	if t.is_empty() or _identity(t)!=_installed or t.scope!=Registry.REAL_SCOPE:
		return _fallback("uncommitted_or_stale")
	# Avoid capturing a moving walk frame: only accept an assembly with an
	# authored RESET pose if an optional clip was playing.
	if is_instance_valid(_playing):
		if not _playing.has_animation("RESET"):return _fallback("no_verified_reset_pose")
		_playing.stop()
		_playing.play("RESET")
		_playing.seek(0.0,true)
		_playing.advance(0.0)
		_playing=null
	_taking=true
	var stamp:=_generation
	var old_size:=_view.size
	var old_transparency:=_view.transparent_bg
	# Preview texture is hidden while using its single viewport for the crop.
	_display.texture=fallback
	_view.size=PORTRAIT_SIZE
	_view.transparent_bg=true
	_camera.position=_markers.PortraitCamera
	_camera.fov=33.0
	_camera.look_at(_markers.PortraitLookAt,Vector3.UP)
	_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	# Frame budget is bounded: wait for real post-draw signals, but avoid
	# indefinitely awaiting rendering if the window is minimized/suspended.
	var frames: Array[int]=[0]
	var callback:=func():frames[0]+=1
	RenderingServer.frame_post_draw.connect(callback)
	var deadline:=Time.get_ticks_msec()+MAX_CAPTURE_WAIT_MS
	while frames[0]<2 and Time.get_ticks_msec()<deadline and stamp==_generation:
		await get_tree().process_frame
	RenderingServer.frame_post_draw.disconnect(callback)
	var image:Image=null
	if frames[0]>=2 and stamp==_generation and is_instance_valid(_avatar) and registry.current_token_matches(t,false):
		image=_view.get_texture().get_image()
	_view.size=old_size
	_view.transparent_bg=old_transparency
	_full_camera()
	_display.texture=_view.get_texture() if is_instance_valid(_avatar) else fallback
	_taking=false
	if not registry.current_token_matches(t,false) or stamp!=_generation:
		return _fallback("stale_capture")
	if frames[0]<2:return _fallback("render_timeout")
	if not transparent_portrait_has_content(image):
		return _fallback("blank_or_unrendered")
	var tex:=ImageTexture.create_from_image(image)
	if tex==null:
		return _fallback("texture_unavailable")
	generated_portrait_ready.emit(tex)
	return {"ok":true,"generated":true,"texture":tex,"appearance":registry.export_for_game(),"token":t.duplicate(true)}
