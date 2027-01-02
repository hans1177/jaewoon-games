extends SceneTree
func _initialize():
    call_deferred("run")
func run():
    var p=load("res://output/zombie.glb")
    var n=p.instantiate()
    root.add_child(n)
    var ap=n.find_children("*","AnimationPlayer",true,false)[0]
    var m=n.find_children("*","MeshInstance3D",true,false)[0]
    print("MORPH_COUNT ",m.get_blend_shape_count()," clips ",ap.get_animation_list())
    print("FRESH_VALUES ",[m.get_blend_shape_value(0),m.get_blend_shape_value(1),m.get_blend_shape_value(2)])
    ap.play("death")
    ap.seek(ap.get_animation("death").length*.85,true)
    print("DEATH_VALUES ",[m.get_blend_shape_value(0),m.get_blend_shape_value(1),m.get_blend_shape_value(2)])
    ap.play("idle",0)
    ap.seek(.10,true)
    print("IDLE_AFTER_DEATH_VALUES ",[m.get_blend_shape_value(0),m.get_blend_shape_value(1),m.get_blend_shape_value(2)])
    for i in range(m.get_blend_shape_count()): m.set_blend_shape_value(i,0.0)
    ap.play("idle",0)
    ap.seek(.10,true)
    print("EXPLICIT_RESET_VALUES ",[m.get_blend_shape_value(0),m.get_blend_shape_value(1),m.get_blend_shape_value(2)])
    quit()
