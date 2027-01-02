extends SceneTree
# 한 모델의 동작을 옆에서 여러 순간 찍는다: GLB=경로 CLIPS=death2,death3
func _initialize()->void:
	var w:=Node3D.new();root.add_child(w)
	var env:=WorldEnvironment.new();env.environment=Environment.new();env.environment.background_mode=Environment.BG_COLOR;env.environment.background_color=Color("#8f8a86");env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.environment.ambient_light_color=Color.WHITE;env.environment.ambient_light_energy=0.7;w.add_child(env)
	var l:=DirectionalLight3D.new();l.rotation_degrees=Vector3(-50,40,0);l.shadow_enabled=true;w.add_child(l)
	var fl:=MeshInstance3D.new();var pm:=PlaneMesh.new();pm.size=Vector2(60,20);fl.mesh=pm;w.add_child(fl);var fm:=StandardMaterial3D.new();fm.albedo_color=Color("#a59a90");pm.material=fm
	var doc:=GLTFDocument.new();var st:=GLTFState.new();doc.append_from_file(OS.get_environment("GLB"),st)
	var clips:=OS.get_environment("CLIPS").split(",");var n:=8
	for c in range(clips.size()):
		for i in range(n):
			var node:=doc.generate_scene(st);w.add_child(node);node.position=Vector3((i-3.5)*2.3,0,-c*4.0);node.rotation.y=PI*0.5 if OS.get_environment("YAW")=="" else float(OS.get_environment("YAW"))
			var ap:AnimationPlayer=node.find_children("*","AnimationPlayer",true,false)[0]
			ap.play(clips[c]);ap.seek(ap.current_animation_length*(i+0.15)/(n-0.85),true);ap.speed_scale=0.0
	var cam:=Camera3D.new();cam.fov=26;w.add_child(cam);cam.look_at_from_position(Vector3(0,7.5,24),Vector3(0,0.9,-clips.size()*1.6+1.0))
	for k in range(4):await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(OS.get_environment("OUT"),0.92);quit()
