extends SceneTree
func _initialize(): call_deferred("run")
func vals(m):
    var r={}
    for i in m.get_blend_shape_count():
        r[str(m.mesh.get_blend_shape_name(i))]=m.get_blend_shape_value(i)
    return r
func run():
    var model=load("res://output/ghoul.glb").instantiate()
    root.add_child(model)
    var m=model.find_children("*","MeshInstance3D",true,false)[0]
    var ap=model.find_children("*","AnimationPlayer",true,false)[0]
    var r={"count":m.get_blend_shape_count()}
    ap.play("attack");ap.seek(0.270833,true);r["attack_mid"]=vals(m)
    ap.play("hit");ap.seek(.15,true);r["interrupt_hit"]=vals(m)
    ap.play("attack");ap.seek(ap.get_animation("attack").length,true);r["attack_end"]=vals(m)
    ap.play("death");ap.seek(ap.get_animation("death").length,true);r["death_end"]=vals(m)
    ap.play("idle");ap.seek(.2,true);r["postdeath_idle"]=vals(m)
    var f=FileAccess.open("res://output/ghoul_native_morph.json",FileAccess.WRITE);f.store_string(JSON.stringify(r,"  "));f.close();print(JSON.stringify(r))
    model.queue_free();await process_frame;quit()
