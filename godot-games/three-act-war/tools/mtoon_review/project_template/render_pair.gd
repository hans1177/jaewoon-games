extends SceneTree
## Optional actual GPU capture; explicitly aborts before writing images on headless/dummy renderer.
const ADAPTER=preload("res://mtoon_review_adapter.gd")
var vp:SubViewport
var scene_root:Node3D
var camera:Camera3D
func _initialize():
 call_deferred("_run")
func _wait_frame():
 await process_frame
 await RenderingServer.frame_post_draw
 await process_frame
 await RenderingServer.frame_post_draw
func _fit_camera(model:Node3D):
 var found=false
 var lo=Vector3.ZERO
 var hi=Vector3.ZERO
 for m in model.find_children("*","MeshInstance3D",true,false):
  var b=m.get_aabb()
  for x in [0,1]:
   for y in [0,1]:
    for z in [0,1]:
     var local=b.position+b.size*Vector3(x,y,z)
     var p=m.global_transform*local
     if not found:lo=p;hi=p;found=true
     else:lo=lo.min(p);hi=hi.max(p)
 if not found:return false
 var center=(lo+hi)*0.5
 var size=hi-lo
 var span=max(size.y,size.x*900.0/768.0,size.z)
 camera.size=span*1.24
 camera.position=center+span*Vector3(1.1,0.55,3.0)
 camera.look_at(center,Vector3.UP)
 return true
func _capture(path:String)->bool:
 await _wait_frame()
 var im=vp.get_texture().get_image()
 if im==null or im.is_empty():return false
 # Do not accept a dummy, constant, empty or all-background image as evidence.
 var a=im.get_pixel(0,0)
 var differences=0
 for y in range(0,im.get_height(),24):
  for x in range(0,im.get_width(),24):
   if im.get_pixel(x,y)!=a:differences+=1
 if differences<20:return false
 return im.save_png(path)==OK
func _run():
 var display=DisplayServer.get_name()
 var adapter=RenderingServer.get_video_adapter_name()
 if display=="headless" or adapter.is_empty():
  print("MTOON_RENDER_HOLD: actual graphics display/adapter unavailable; no images written.")
  quit(2);return
 print("ACTUAL_GRAPHICS display=",display," adapter=",adapter)
 var output="user://mtoon_review_evidence"
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
 vp=SubViewport.new()
 vp.size=Vector2i(768,900)
 vp.own_world_3d=true
 vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 root.add_child(vp)
 scene_root=Node3D.new()
 vp.add_child(scene_root)
 var env=WorldEnvironment.new()
 env.environment=Environment.new()
 env.environment.background_mode=Environment.BG_COLOR
 env.environment.background_color=Color(0.16,0.18,0.22)
 env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.environment.ambient_light_color=Color(0.76,0.79,0.86)
 env.environment.ambient_light_energy=0.48
 scene_root.add_child(env)
 var light=DirectionalLight3D.new()
 light.rotation_degrees=Vector3(-42,-35,0)
 light.light_color=Color(1.0,0.95,0.90)
 light.light_energy=1.30
 light.shadow_enabled=true
 scene_root.add_child(light)
 camera=Camera3D.new()
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 camera.current=true
 scene_root.add_child(camera)
 var ok=true
 for kind in ["shield","bones"]:
  var packed=load("res://models/"+kind+"_review.glb")
  if packed==null:ok=false;continue
  var instance=packed.instantiate()
  scene_root.add_child(instance)
  var players=instance.find_children("*","AnimationPlayer",true,false)
  if players.size()==1:
   var player=players[0]
   for clip in player.get_animation_list():
    if str(clip).to_lower()=="idle":
     player.play(clip);player.seek(0.0,true);player.pause()
  if not _fit_camera(instance):ok=false;continue
  var baseline_ok=await _capture(output+"/"+kind+"_baseline.png")
  var result=ADAPTER.apply_to_review_instance(instance,kind,false)
  if not result.get("ok",false):ok=false;instance.queue_free();await process_frame;continue
  var toon_ok=await _capture(output+"/"+kind+"_toon.png")
  ADAPTER.restore_review_instance(result)
  var outline_result=ADAPTER.apply_to_review_instance(instance,kind,true)
  var outline_ok=false
  if outline_result.get("ok",false):
   outline_ok=await _capture(output+"/"+kind+"_toon_outline.png")
   ADAPTER.restore_review_instance(outline_result)
  print("ACTUAL_RENDER_PAIR kind=",kind," baseline=",baseline_ok," toon=",toon_ok," outline_optional=",outline_ok," same scene/model/camera/pose/light")
  ok=ok and baseline_ok and toon_ok
  instance.queue_free()
  await process_frame
 print("MTOON_RENDER_RESULT actual_graphics=",display," adapter=",adapter," ok=",ok," output=",ProjectSettings.globalize_path(output))
 quit(0 if ok else 3)
