extends SceneTree
var failures:Array=[]
func _initialize():
    call_deferred("run")
func run():
    var source=load("res://output/morden_ready.glb")
    if source==null:
        print("MORDEN_FAIL import")
        quit(1)
        return
    var model=source.instantiate()
    root.add_child(model)
    var skeleton:Skeleton3D
    var ap:AnimationPlayer
    var mesh:MeshInstance3D
    for x in model.find_children("*","Skeleton3D",true,false): skeleton=x
    for x in model.find_children("*","AnimationPlayer",true,false): ap=x
    for x in model.find_children("*","MeshInstance3D",true,false): mesh=x
    if skeleton==null or ap==null or mesh==null:
        print("MORDEN_FAIL nodes")
        quit(1)
        return
    var names=[]
    for i in skeleton.get_bone_count(): names.append(skeleton.get_bone_name(i))
    var tris=0
    for i in mesh.mesh.get_surface_count(): tris+=mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()/3
    var metrics={}
    var expected=["idle","walk","run","attack","hit","death","ready"]
    for n in expected:
        if not ap.has_animation(n):
            failures.append("missing motion "+n)
            continue
        var a=ap.get_animation(n)
        ap.play(n)
        var first=[]
        var maxm=0.0
        for t in range(13):
            ap.seek(a.length*t/12.0,true)
            skeleton.force_update_all_bone_transforms()
            var poses=[]
            for i in skeleton.get_bone_count():
                var p=skeleton.get_bone_global_pose(i).origin
                poses.append(p)
                if not p.is_finite():failures.append("nonfinite "+n)
            if t==0:first=poses
            else:
                for i in poses.size():maxm=max(maxm,poses[i].distance_to(first[i]))
        metrics[n]={"duration":a.length,"tracks":a.get_track_count(),"loop_mode":a.loop_mode,"max_joint_motion_m":maxm}
        if maxm<0.0001:failures.append("nonmoving "+n)
    if skeleton.get_bone_count()!=69:failures.append("bone count")
    if mesh.mesh.get_surface_count()!=1:failures.append("surface count")
    if tris>16000:failures.append("triangles")
    var mat=mesh.mesh.surface_get_material(0)
    var tex=mat.albedo_texture
    if tex==null or tex.get_width()!=2048 or tex.get_height()!=2048:failures.append("atlas")
    var ready=ap.get_animation("ready")
    var original_loop_mode=ready.loop_mode
    # glTF does not declare engine runtime loop; review harness only sets loop mode to verify wrap.
    ready.loop_mode=Animation.LOOP_LINEAR
    ap.play("ready")
    ap.seek(ready.length-0.01,true)
    skeleton.force_update_all_bone_transforms()
    var prior=[]
    for i in skeleton.get_bone_count(): prior.append(skeleton.get_bone_global_pose(i).origin)
    ap.advance(0.02)
    skeleton.force_update_all_bone_transforms()
    var wrap_delta=0.0
    for i in skeleton.get_bone_count(): wrap_delta=max(wrap_delta,prior[i].distance_to(skeleton.get_bone_global_pose(i).origin))
    var wrap_position=ap.current_animation_position
    if wrap_position>0.03 or wrap_delta>0.005:failures.append("ready_wrap")
    ready.loop_mode=original_loop_mode
    var report={"bone_count":skeleton.get_bone_count(),"bone_names":names,"triangle_count":tris,"materials":mesh.mesh.get_surface_count(),"texture":[tex.get_width(),tex.get_height()]if tex else [],"animation_names":ap.get_animation_list(),"motions":metrics,"failures":failures,"ready_import_loop_mode":original_loop_mode,"review_harness_loop_wrap_position_s":wrap_position,"review_harness_wrap_joint_delta_m":wrap_delta}
    var f=FileAccess.open("res://output/morden_ready_native43.json",FileAccess.WRITE)
    f.store_string(JSON.stringify(report,"  "))
    f.close()
    print("MORDEN_NATIVE ",JSON.stringify(report))
    model.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)
