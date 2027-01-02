extends SceneTree
var failures:Array=[]
func _initialize():
    call_deferred("run")
func run():
    var pack=load("res://output/cavalry.glb")
    if pack==null:
        print("CAVALRY_FAIL import")
        quit(1)
        return
    var model=pack.instantiate()
    root.add_child(model)
    var skels=model.find_children("*","Skeleton3D",true,false)
    var ap:AnimationPlayer
    for x in model.find_children("*","AnimationPlayer",true,false):
        ap=x
    if ap==null:
        failures.append("missing AnimationPlayer")
    var counts=[]
    var names=[]
    for sk in skels:
        counts.append(sk.get_bone_count())
        var nm=[]
        for i in sk.get_bone_count(): nm.append(sk.get_bone_name(i))
        names.append({"node":str(sk.name),"bones":nm})
    counts.sort()
    if counts!=[39,69]: failures.append("expected separate 39+69-bone skin rigs")
    var mesh_count=0
    var tris=0
    var mats={}
    var tex_sizes=[]
    for x in model.find_children("*","MeshInstance3D",true,false):
        mesh_count+=1
        for i in x.mesh.get_surface_count():
            tris+=x.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()/3
            var mat=x.mesh.surface_get_material(i)
            if mat and not mats.has(mat.get_instance_id()):
                mats[mat.get_instance_id()]=true
                if mat.albedo_texture:tex_sizes.append([mat.albedo_texture.get_width(),mat.albedo_texture.get_height()])
    if tris>16000:failures.append("triangle limit")
    if mats.size()>2:failures.append("material count")
    var saddle=model.find_child("saddle",true,false)
    var anchor=model.find_child("rider_anchor",true,false)
    if not saddle or not anchor:failures.append("missing mounted saddle/rider anchor node")
    var stats={}
    if ap:
        for clip in ["idle","walk","run","attack","hit","death"]:
            if not ap.has_animation(clip):
                failures.append("missing clip "+clip)
                continue
            var a=ap.get_animation(clip)
            ap.play(clip)
            var dd=[]
            var poses=[]
            for k in range(13):
                ap.seek(a.length*float(k)/12.0,true)
                for sk in skels:sk.force_update_all_bone_transforms()
                var row=[]
                for sk in skels:
                    for i in sk.get_bone_count():row.append(sk.global_transform*sk.get_bone_global_pose(i).origin)
                poses.append(row)
                if saddle and anchor:dd.append(anchor.global_position.distance_to(saddle.global_position))
            var mx=0.0
            for k in range(1,poses.size()):
                for i in range(poses[k].size()):mx=max(mx,poses[k][i].distance_to(poses[0][i]))
            if mx<0.00001:failures.append("non-moving clip "+clip)
            stats[clip]={"duration":a.length,"tracks":a.get_track_count(),"max_joint_motion_m":mx,"anchor_saddle_distance_min_max_m":[dd.min(),dd.max()] if dd else []}
    var result={"bone_counts":counts,"bone_names":names,"mesh_instances":mesh_count,"triangle_count":tris,"material_count":mats.size(),"texture_sizes":tex_sizes,"saddle_exists":saddle!=null,"rider_anchor_exists":anchor!=null,"animation_names":ap.get_animation_list() if ap else [],"motions":stats,"failures":failures}
    var f=FileAccess.open("res://output/cavalry_native_godot43.json",FileAccess.WRITE)
    f.store_string(JSON.stringify(result,"  "))
    f.close()
    print("CAVALRY_NATIVE ",JSON.stringify(result))
    model.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)
