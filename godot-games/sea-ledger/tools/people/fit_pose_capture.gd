extends SceneTree
const Human=preload("res://scripts/human.gd")
func _initialize():call_deferred("run")
func vv(v:Vector3)->Array:return [v.x,v.y,v.z]
func tt(t:Transform3D)->Array:return [vv(t.basis.x),vv(t.basis.y),vv(t.basis.z),vv(t.origin)]
func run():
 var all:=[]
 var args:=OS.get_cmdline_user_args()
 var nation:String=args[0] if args.size()>0 else "ottoman"
 var part_names:Array=["body","doublet","doublet_in","caftan","caftan_trim"] if args.size()<2 else Array(args[1].split(",",false))
 var result_path:String=args[2] if args.size()>2 else "user://garment_fit_pose_dump.json"
 for sex in ["m","f"]:
  for kind in ["normal","heavy","thin"]:
   var h=Human.new();root.add_child(h)
   var base:Dictionary=Human.DEFAULT.duplicate(true);base.sex=sex
   var l:Dictionary=Human.nation_look(nation,base);l.arms=""
   if kind=="heavy":l.build=.8;l.strong=1.0;l.height=1.08
   if kind=="thin":l.build=-.75;l.height=.94
   h.build(l)
   var skin:Skin=h.parts[part_names[0]].skin
   var morph:Dictionary={}
   for k in part_names:
    var mi:MeshInstance3D=h.parts[k];var w:Dictionary={}
    for i in mi.get_blend_shape_count():w[str(mi.mesh.get_blend_shape_name(i))]=mi.get_blend_shape_value(i)
    morph[k]=w
   for clip in ["idle","walk","run","cook","hammer"]:
    for phase in [.12,.35,.60,.85]:
     h.anim.play(clip);h.anim.seek(h.anim.get_animation(clip).length*phase,true);h.anim.pause();h.skel.force_update_all_bone_transforms()
     var mats:=[]
     for i in skin.get_bind_count():
      var bone:int=h.skel.find_bone(skin.get_bind_name(i));mats.append(tt(h.skel.get_bone_global_pose(bone)*skin.get_bind_pose(i)))
     all.append({"sex":sex,"kind":kind,"clip":clip,"phase":phase,"morph":morph,"matrices":mats})
   h.free()
 var f=FileAccess.open(result_path,FileAccess.WRITE);f.store_string(JSON.stringify(all));f.close();print("FIT_POSES ",all.size());quit()
