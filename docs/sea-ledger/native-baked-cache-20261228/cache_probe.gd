extends SceneTree
const Human=preload("res://scripts/human.gd")
var paths:Array[String]=[]
var records=[]
var weak_refs:Array[WeakRef]=[]
func _initialize():call_deferred("run")
func look_for(role:String,sex:String)->Dictionary:
 var nation:String={"pirate":"portugal","soldier":"portugal","dockhand":"england","farmer":"england","kurta":"malabar","wife":"england","fishwife":"portugal","sari":"malabar"}[role]
 var base:Dictionary=Human.DEFAULT.duplicate(true);base.sex=sex
 var l:Dictionary=Human.nation_look(nation,base)
 l.arms="";l.outfit=role;l.dye={};l.acc=[]
 l.hat={"pirate":"bandana","soldier":"knit","dockhand":"knit","farmer":"wide","kurta":"cap","wife":"coif","fishwife":"coif","sari":"veil"}[role]
 l.shoes={"pirate":"sandal","soldier":"boots_tall","dockhand":"shoes_low","farmer":"boots_tall","kurta":"sandal","wife":"shoes_low","fishwife":"bare","sari":"bare"}[role]
 if role in ["pirate","soldier"]:l.dye={"doublet":Color(.46,.36,.18),"hat_bandana":Color(.40,.05,.04),"wide":Color(.17,.15,.13)}
 return l
func settle()->void:
 await process_frame
 await process_frame
 await RenderingServer.frame_post_draw
func snapshot(label:String)->Dictionary:
 var cached:=0
 for p in paths:
  if ResourceLoader.has_cached(p):cached+=1
 var strong:=0
 for k in Human._res:
  if str(k).begins_with("bake_"):strong+=1
 var alive:=0
 for q in weak_refs:
  if q.get_ref()!=null:alive+=1
 return {"label":label,"bake_cached":cached,"bake_static_strong":strong,"weak_refs_alive":alive,"weak_refs_total":weak_refs.size(),"texture_memory_bytes":Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)}
func spawn_role(role:String,sex:String,position_:Vector3=Vector3.ZERO)->Dictionary:
 var h:=Human.new();root.add_child(h);h.position=position_
 var t:=Time.get_ticks_usec();h.build(look_for(role,sex));var us:=Time.get_ticks_usec()-t
 h.set_process(false);h.anim.pause()
 var name:String={"pirate":"pirate_shirt","soldier":"gambeson","dockhand":"jerkin","farmer":"doublet","kurta":"loose_top","wife":"loose_top","fishwife":"loose_top","sari":"loose_top"}[role]
 var mat:ShaderMaterial=h.parts[name].material_override
 var tx:Texture2D=mat.get_shader_parameter("tex")
 if tx==null or not tx.resource_path.contains("bake_"):print("BAD_MATERIAL ",role," ",sex);quit(2)
 weak_refs.append(weakref(tx))
 return {"node":h,"build_us":us,"tex_id":tx.get_instance_id(),"role":role,"sex":sex}
func run()->void:
 var args:=OS.get_cmdline_user_args();var mode:String=args[0]
 var dd:=DirAccess.open("res://assets/people/tex/")
 for f in dd.get_files():
  if f.begins_with("bake_") and f.ends_with(".jpg"): paths.append("res://assets/people/tex/"+f)
 paths.sort()
 var cam:=Camera3D.new();root.add_child(cam);cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=3.5;cam.position=Vector3(0,1.5,5);cam.look_at(Vector3(0,.95,0));cam.current=true
 var key:=DirectionalLight3D.new();key.rotation_degrees=Vector3(-30,-35,0);key.light_energy=1.2;root.add_child(key)
 var roles=[["pirate","m"],["soldier","m"],["dockhand","m"],["farmer","m"],["kurta","m"],["wife","f"],["fishwife","f"],["sari","f"],["pirate","f"],["soldier","f"]]
 await settle()
 records.append(snapshot("initial"))
 for repeat in 2:
  for q in roles:
   var o:=spawn_role(q[0],q[1])
   await settle()
   var before:=snapshot("solo_live")
   before.merge({"role":q[0],"sex":q[1],"repeat":repeat,"build_us":o.build_us});records.append(before)
   var h:Human=o.node;h.queue_free();o.erase("node")
   await settle()
   var after:=snapshot("solo_released");after.merge({"role":q[0],"sex":q[1],"repeat":repeat});records.append(after)
 var group:Array[Node]=[]
 var first_id:=0
 for i in roles.size():
  var q=roles[i];var o:=spawn_role(q[0],q[1],Vector3((i%5-2)*.65,0,float(i/5)*.6))
  group.append(o.node)
  if i==0:first_id=o.tex_id
 var duplicate:=spawn_role("pirate","m",Vector3(1.6,0,0));group.append(duplicate.node)
 await settle()
 var same:=snapshot("group_live");same["live_duplicate_same_texture"]=duplicate.tex_id==first_id;records.append(same)
 for h in group:h.queue_free()
 group.clear();duplicate.erase("node")
 await settle();records.append(snapshot("group_released"))
 var w:=spawn_role("pirate","m");var actor:Human=w.node
 for role in ["soldier","dockhand","farmer","kurta","pirate"]:
  var t:=Time.get_ticks_usec();actor.look=look_for(role,"m");actor.apply();var us:=Time.get_ticks_usec()-t
  await settle();var state:=snapshot("wardrobe_live");state.merge({"role":role,"apply_us":us});records.append(state)
 actor.queue_free();w.erase("node");await settle();records.append(snapshot("wardrobe_released"))
 for cycle in 10:
  var t:=Time.get_ticks_usec()
  var a:=Human.tex("bake_gambeson_m_linen_dif.jpg")
  var b:=Human.tex("bake_gambeson_m_linen_nor.jpg")
  var c:=Human.tex("bake_gambeson_m_linen_rou.jpg")
  var get_us:=Time.get_ticks_usec()-t
  if a==null or b==null or c==null:print("BAD_DIRECT_TEXTURE");quit(3);return
  a=null;b=null;c=null
  await settle()
  var state:=snapshot("direct_3_maps_released")
  state.merge({"cycle":cycle,"get_us":get_us});records.append(state)
 await create_timer(17.0,true,false,true).timeout
 await settle()
 records.append(snapshot("idle_after_17s"))
 print("CACHE_RESULT ",mode," records ",records.size()," files ",paths.size())
 var f:=FileAccess.open("res://cache_"+mode+".json",FileAccess.WRITE);f.store_string(JSON.stringify({"mode":mode,"map_count":paths.size(),"records":records}));f.close()
 quit()
