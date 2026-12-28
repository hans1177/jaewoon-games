extends SceneTree
const Human=preload("res://scripts/human.gd")
func _initialize():call_deferred("run")
func settle():
 await process_frame
 await process_frame
 await RenderingServer.frame_post_draw
func count_cached(paths:Array[String])->int:
 var n:=0
 for p in paths:
  if ResourceLoader.has_cached("res://assets/people/tex/"+p):n+=1
 return n
func run():
 var names:Array[String]=[]
 var dir:=DirAccess.open("res://assets/people/tex/")
 for n in dir.get_files():
  if n.begins_with("bake_") and n.ends_with(".jpg"):names.append(n)
 names.sort()
 var live:=Human.tex(names[0])
 var first_id:=live.get_instance_id()
 var peak:=0
 var max_cached:=0
 for n in names.slice(1):
  var t:=Human.tex(n)
  if t==null:print("BAD ",n);quit(2);return
  t=null
  peak=maxi(peak,Human._bake_grace.size())
  max_cached=maxi(max_cached,count_cached(names))
 await settle()
 var bounded:=Human._bake_grace.size()
 var live_reused:bool=Human.tex(names[0]).get_instance_id()==first_id
 var pending_initial:bool=Human._bake_prune_pending
 var live_cached_before:=count_cached(names)
 await create_timer(17.0,true,false,true).timeout
 await settle()
 var idle_retained:=Human._bake_grace.size()
 var idle_live_cached:=count_cached(names)
 var pending_idle:bool=Human._bake_prune_pending
 var live_id_ok:bool=live.get_instance_id()==first_id
 live=null
 await settle()
 var final_cached:=count_cached(names)
 var r={"maps":names.size(),"peak_grace":peak,"max_resource_cached_including_live":max_cached,"grace_after_stress":bounded,"live_texture_id_reused":live_reused,"pending_timer_after_stress":pending_initial,"live_cached_before_idle":live_cached_before,"grace_after_idle":idle_retained,"resource_cached_with_one_live":idle_live_cached,"pending_timer_after_idle":pending_idle,"held_live_texture_same_id_after_idle":live_id_ok,"resource_cached_after_release":final_cached}
 print("CACHE_CAP ",JSON.stringify(r));var f=FileAccess.open("res://cache_cap.json",FileAccess.WRITE);f.store_string(JSON.stringify(r));f.close()
 quit(0 if names.size()>48 and peak<=48 and bounded==48 and live_reused and pending_initial and idle_retained==0 and idle_live_cached==1 and not pending_idle and live_id_ok and final_cached==0 else 1)
