extends SceneTree
func _initialize():
    call_deferred("run")
func run():
    var failures=[]
    var pack=load("res://output/elysia.glb")
    if pack==null:
        print("ELYSIA_FAIL")
        quit(1)
        return
    var model=pack.instantiate()
    root.add_child(model)
    var skels=model.find_children("*","Skeleton3D",true,false)
    var ap:AnimationPlayer
    var mesh:MeshInstance3D
    for x in model.find_children("*","AnimationPlayer",true,false):ap=x
    for x in model.find_children("*","MeshInstance3D",true,false):mesh=x
    if skels.size()!=1 or ap==null or mesh==null:
        print("ELYSIA_FAIL missing rig/animation/mesh")
        quit(1)
        return
    var sk=skels[0]
    var names=[]
    for i in sk.get_bone_count():names.append(sk.get_bone_name(i))
    var tris=0
    for i in mesh.mesh.get_surface_count():tris+=mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()/3
    var mat=mesh.mesh.surface_get_material(0)
    var tex=mat.albedo_texture
    if sk.get_bone_count()!=69:failures.append("bone count")
    if mesh.mesh.get_surface_count()!=1:failures.append("surface count")
    if tris>16000:failures.append("triangle budget")
    if tex==null or tex.get_width()!=2048 or tex.get_height()!=2048:failures.append("atlas")
    var stats={}
    for clip in ["idle","walk","run","attack","hit","death","block"]:
        if not ap.has_animation(clip):
            failures.append("missing "+clip)
            continue
        var a=ap.get_animation(clip)
        ap.play(clip)
        var first=[]
        var mx=0.0
        for t in range(13):
            ap.seek(a.length*float(t)/12.0,true)
            sk.force_update_all_bone_transforms()
            var poses=[]
            for i in sk.get_bone_count():
                var p=sk.get_bone_global_pose(i).origin
                if not p.is_finite():failures.append("nonfinite "+clip)
                poses.append(p)
            if t==0:first=poses
            else:
                for i in poses.size():mx=max(mx,poses[i].distance_to(first[i]))
        if mx<.0001:failures.append("nonmoving "+clip)
        stats[clip]={"duration":a.length,"tracks":a.get_track_count(),"max_joint_motion_m":mx}
    var report={"bones":names,"bone_count":sk.get_bone_count(),"triangle_count":tris,"materials":mesh.mesh.get_surface_count(),"texture":[tex.get_width(),tex.get_height()] if tex else [],"animations":ap.get_animation_list(),"motions":stats,"failures":failures}
    var f=FileAccess.open("res://output/elysia_native_godot43.json",FileAccess.WRITE)
    f.store_string(JSON.stringify(report,"  "))
    f.close()
    print("ELYSIA_NATIVE ",JSON.stringify(report))
    model.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)
