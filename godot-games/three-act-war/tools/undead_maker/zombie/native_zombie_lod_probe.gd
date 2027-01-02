extends SceneTree
func _initialize(): call_deferred("run")
func run():
    var model=load("res://output/zombie.glb").instantiate()
    root.add_child(model)
    var out=[]
    for mi in model.find_children("*","MeshInstance3D",true,false):
        var mesh=mi.mesh
        for k in mesh.get_surface_count():
            var arrays=mesh.surface_get_arrays(k)
            var p=arrays[Mesh.ARRAY_VERTEX]
            var n=arrays[Mesh.ARRAY_NORMAL]
            var ids=arrays[Mesh.ARRAY_INDEX]
            var bad_pos=0
            var bad_n=0
            for x in p:
                if not x.is_finite():bad_pos+=1
            for x in n:
                if not x.is_finite() or x.length_squared()<0.000001:bad_n+=1
            var small=0
            var nonfinite=0
            var min_area=INF
            for i in range(0,ids.size(),3):
                var nn=(p[ids[i+1]]-p[ids[i]]).cross(p[ids[i+2]]-p[ids[i]])
                if not nn.is_finite():nonfinite+=1
                var ar=nn.length()
                if ar<0.0000000001:small+=1
                min_area=minf(min_area,ar)
            out.append({"vertices":p.size(),"nonfinite_position":bad_pos,"bad_normal":bad_n,"triangles":ids.size()/3,"nonfinite_face_normal":nonfinite,"near_zero_area_face":small,"min_double_area":min_area,"scope":"native imported BASE mesh; headless generated LOD index buffers not reliably accessible"})
    print("LOD_BASE_PROBE ",JSON.stringify(out))
    model.queue_free()
    await process_frame
    quit(0)
