extends Node3D
## Optional source-only Lisbon promenade controller. No active production offer
## unless main's fixed native wear review gate and genuine router are satisfied.
const Clearance=preload("res://scripts/lisbon_quay_clearance.gd")
const Visual=preload("res://scripts/captain_avatar_visual.gd")
const ROUTER_PATH:="res://scripts/wardrobe_access_router.gd"
var active:=false
var _port:Node3D
var _router:Control
var _prior_camera:Camera3D
var _prior_visible:Dictionary={}
var _actor:Node3D
var _visual:Node3D
var _camera:Camera3D
var _layer:CanvasLayer
var _receipt:Dictionary={}
var _clip:=""
var _fingerprint:=""
var _held:Dictionary={}
var _moving:=false
var _elapsed:=0.0
var _context:Callable
var _return_market:Callable

static func trusted_bundle(router:Control)->Dictionary:
	if not is_instance_valid(router) or router.get_script()!=load(ROUTER_PATH):return {}
	return router.active_avatar_visual_bundle()

func can_offer(reviewed:bool,port:Node3D,router:Control,context:Callable)->bool:
	if not reviewed or active or not context.is_valid() or not bool(context.call()):return false
	var b:=trusted_bundle(router)
	if b.is_empty() or not b.get("walk_clips") is Dictionary or b.walk_clips.is_empty():return false
	var r:=Clearance.certify(port)
	# An empty synthetic quay cannot become a production harbor.
	return not r.is_empty() and r.meshes>=900 and r.triangles>=4736

static func label(key:String,lang:String)->String:
	var labels:Dictionary={
		"ko":{"title":"리스본 부두 산책","back":"교역소로 돌아가기","visit":"산책하기","description":"안전 구간의 짧은 부두 산책"},
		"en":{"title":"Lisbon quay promenade","back":"Return to port","visit":"Walk quay","description":"A short walk along the bounded quay"},
		"ja":{"title":"リスボン埠頭の散策","back":"港へ戻る","visit":"散策する","description":"安全な範囲で短い埠頭散策"},
		"zh_CN":{"title":"里斯本码头漫步","back":"返回港口","visit":"开始漫步","description":"在限定安全区域短途漫步"}}
	return str(labels.get(lang,labels.en).get(key,labels.en.get(key,"")))

func enter(reviewed:bool,port:Node3D,router:Control,camera:Camera3D,market_panel:Control,controls:Array,context:Callable,return_market:Callable,lang:String)->bool:
	if not can_offer(reviewed,port,router,context) or not is_instance_valid(camera) or not camera.current or not is_instance_valid(market_panel) or not market_panel.visible:return false
	var b:=trusted_bundle(router)
	var receipt:=Clearance.certify(port)
	if b.is_empty() or receipt.is_empty():return false
	var actor:=Node3D.new()
	var visual:Node3D=Visual.new()
	actor.add_child(visual)
	add_child(actor)
	actor.visible=false
	actor.global_position=Vector3(receipt.usable_bounds.get_center().x,receipt.floor,receipt.usable_bounds.get_center().y)
	if not visual.install_from_router(router) or not visual.reset_pose_from_router(router):
		actor.queue_free()
		return false
	# Fit, forward axis, animated envelope and foot contact MUST be genuinely
	# reviewed before reviewed can be true in main; no rescale or body hiding.
	_port=port
	_router=router
	_prior_camera=camera
	_actor=actor
	_visual=visual
	_receipt=receipt
	_fingerprint=visual.installed_fingerprint()
	_clip=str(b.walk_clips.keys()[0])
	_context=context
	_return_market=return_market
	_camera=Camera3D.new()
	_camera.fov=52.0
	_actor.add_child(_camera)
	_camera.position=Vector3(0.0,3.0,5.8)
	_camera.look_at(_actor.global_position+Vector3(0,1.3,0),Vector3.UP)
	_camera.make_current()
	for c:Variant in controls:
		if is_instance_valid(c) and c is CanvasItem:
			_prior_visible[c]=c.visible
			c.visible=false
	market_panel.visible=false
	_actor.visible=true
	active=true
	_build_controls(lang)
	return true

func _button(text_value:String)->Button:
	var button:=Button.new()
	button.text=text_value
	button.custom_minimum_size=Vector2(72,60)
	return button

func _build_controls(lang:String)->void:
	_layer=CanvasLayer.new()
	_layer.layer=60
	add_child(_layer)
	var root:=Control.new()
	_layer.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var title:=Label.new()
	title.text=label("title",lang)
	title.position=Vector2(18,18)
	root.add_child(title)
	var back:=_button(label("back",lang))
	root.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	back.offset_left=-220.0
	back.offset_right=-16.0
	back.offset_top=16.0
	back.offset_bottom=76.0
	back.pressed.connect(func():leave(true))
	var pad:=GridContainer.new()
	pad.columns=3
	root.add_child(pad)
	pad.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	pad.offset_left=16.0
	pad.offset_right=244.0
	pad.offset_top=-196.0
	pad.offset_bottom=-8.0
	for i:int in 9:
		var direction:Vector2={1:Vector2.UP,3:Vector2.LEFT,5:Vector2.RIGHT,7:Vector2.DOWN}.get(i,Vector2.ZERO)
		if direction==Vector2.ZERO:
			var blank:=Control.new()
			blank.custom_minimum_size=Vector2(72,60)
			pad.add_child(blank)
			continue
		var btn:=_button({1:"↑",3:"←",5:"→",7:"↓"}[i])
		pad.add_child(btn)
		btn.button_down.connect(func():_held[direction]=true)
		btn.button_up.connect(func():_held.erase(direction))
		btn.mouse_exited.connect(func():_held.erase(direction))

func tick(dt:float)->void:
	if not active:return
	if not _context.is_valid() or not bool(_context.call()) or not is_instance_valid(_port) or not is_instance_valid(_router) or not is_instance_valid(_actor):
		leave(true)
		return
	_elapsed+=dt
	if _elapsed>=0.25:
		_elapsed=0.0
		var b:=trusted_bundle(_router)
		if b.is_empty() or b.get("fingerprint")!=_fingerprint or Clearance.certify(_port).is_empty():
			leave(true)
			return
	var d:=Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	for k:Vector2 in _held:
		d+=k
	var at:=Clearance.bounded_step(_actor.global_position,d,dt,_receipt.usable_bounds)
	var moved:=at-_actor.global_position
	if moved.length()>0.0001:
		_actor.global_position=at
		_visual.rotation.y=atan2(moved.x,moved.z)
		if not _moving and not _visual.play_walk_from_router(_router,_clip):
			leave(true)
			return
		_moving=true
	elif _moving:
		_moving=false
		if not _visual.reset_pose_from_router(_router):
			leave(true)

func _notification(what:int)->void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:_held.clear()

func leave(return_to_market:bool)->void:
	if not active:return
	active=false
	_moving=false
	_elapsed=0.0
	_held.clear()
	if is_instance_valid(_prior_camera):_prior_camera.make_current()
	if is_instance_valid(_actor):
		_actor.visible=false
		_actor.queue_free()
	if is_instance_valid(_layer):
		_layer.visible=false
		_layer.queue_free()
	for c:Variant in _prior_visible:
		if is_instance_valid(c):c.visible=_prior_visible[c]
	_prior_visible.clear()
	if return_to_market and _return_market.is_valid():_return_market.call()
	_port=null
	_router=null
	_actor=null
	_visual=null
	_layer=null
	_receipt={}
	_fingerprint=""
