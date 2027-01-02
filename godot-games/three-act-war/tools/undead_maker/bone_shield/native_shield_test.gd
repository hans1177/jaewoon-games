extends SceneTree
var failures:Array=[]
func _initialize():
    call_deferred("run")
func run():
    var source = load("res://output/bone_shield.glb")
    if source == null:
        print("SHIELD_FAIL import")
        quit(1)
        return
    var model=source.instantiate()
    root.add_child(model)
    var skeleton:Skeleton3D
    var ap:AnimationPlayer
    var mesh:MeshInstance3D
    for x in model.find_children("*","Skeleton3D",true,false):
        skeleton=x
    for x in model.find_children("*","AnimationPlayer",true,false):
        ap=x
    for x in model.find_children("*","MeshInstance3D",true,false):
        if x.skin!=null:
            mesh=x
    if skeleton==null or ap==null or mesh==null:
        print("SHIELD_FAIL nodes")
        quit(1)
        return
    var names=[]
    for i in skeleton.get_bone_count():
        names.append(skeleton.get_bone_name(i))
    var tris=0
    for node in model.find_children("*","MeshInstance3D",true,false):
        for i in node.mesh.get_surface_count():
            tris+=node.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()/3
    var expected=["idle","walk","run","block","attack"]
    var metrics={}
    for n in expected:
        if not ap.has_animation(n):
            failures.append("missing motion "+n)
            continue
        var a=ap.get_animation(n)
        ap.play(n)
        var poses=[]
        for k in range(12):
            ap.seek(a.length*k/12.0,true)
            skeleton.force_update_all_bone_transforms()
            var row=[]
            for i in skeleton.get_bone_count():
                var t=skeleton.get_bone_global_pose(i)
                row.append(t.origin)
            poses.append(row)
        var mx=0.0
        for k in range(1,poses.size()):
            for i in skeleton.get_bone_count():
                mx=max(mx,poses[k][i].distance_to(poses[0][i]))
        metrics[n]={"duration":a.length,"tracks":a.get_track_count(),"max_joint_motion_m":mx}
        if mx<0.0001:
            failures.append("non-moving "+n)
    if skeleton.get_bone_count()!=69:
        failures.append("bone count")
    if mesh.mesh.get_surface_count()!=1:
        failures.append("surface count")
    if tris>16000:
        failures.append("triangle limit")
    var material=mesh.mesh.surface_get_material(0)
    var tex=material.albedo_texture
    if tex==null or tex.get_width()!=2048 or tex.get_height()!=2048:
        failures.append("texture size")
    # Godot 4.3 does not expose _surface_get_lods through callable GDScript.
    # Serialize the actual imported ArrayMesh; audit_native_lods.py validates its LOD index records.
    var serialized=ResourceSaver.save(mesh.mesh,"res://output/bone_shield_native_probe.tres")
    if serialized!=OK:
        failures.append("native mesh serialization")
    var evidence={"native_mesh_serialized":serialized==OK,"bone_count":skeleton.get_bone_count(),"bone_names":names,"triangle_count":tris,"surfaces":mesh.mesh.get_surface_count(),"texture":[tex.get_width(),tex.get_height()] if tex else [],"animation_names":ap.get_animation_list(),"motions":metrics,"failures":failures}
    var f=FileAccess.open("res://output/bone_shield_native_godot43.json",FileAccess.WRITE)
    f.store_string(JSON.stringify(evidence,"  "))
    f.close()
    print("SHIELD_NATIVE ",JSON.stringify(evidence))
    model.queue_free()
    await process_frame
    quit(0 if failures.is_empty() else 1)
