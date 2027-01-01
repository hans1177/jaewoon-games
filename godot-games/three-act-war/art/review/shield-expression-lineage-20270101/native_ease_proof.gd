extends SceneTree
func _initialize():
	call_deferred("run")
func target(x:float):
	var w=[0.0,0.0,0.0,0.0,0.0,0.0]
	for p in [[2,11,[0,1]],[12,22,[2,3]],[23,33,[4]],[34,45,[5]]]:
		if x>=p[0] and x<=p[1]:
			var s=pow(sin(PI*(x-p[0])/(p[1]-p[0])),2)
			for k in p[2]:w[k]=s
	return w
func run():
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	if doc.append_from_file("res://fixture.glb",state)!=OK:
		quit(2)
		return
	var model=doc.generate_scene(state)
	root.add_child(model)
	var head:MeshInstance3D
	for m in model.find_children("*","MeshInstance3D",true,false):
		if m.mesh.get_blend_shape_count()==6:head=m
	var ap:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0]
	var clips={}
	for k in ap.get_animation_list():clips[k]=ap.get_animation(k).get_track_count()
	var ok=head!=null and clips=={"attack":7,"death":6,"hit":6,"idle":6,"walk":8,"face_expression_review":6}
	var an=ap.get_animation("face_expression_review")
	var kcounts=[]
	for k in range(an.get_track_count()):
		ok=ok and an.track_get_type(k)==Animation.TYPE_BLEND_SHAPE
		kcounts.append(an.track_get_key_count(k))
	var longest=0.0
	var samples=0
	ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	ap.play("face_expression_review")
	ap.advance(0)
	for i in range(241):
		ap.seek(float(i)/60.0,true)
		var w=target(float(i)/5.0)
		for k in range(6):
			longest=maxf(longest,absf(head.get_blend_shape_value(k)-w[k]))
			samples+=1
	ok=ok and longest<0.0001 and absf(an.length-4.0)<0.0001
	print("NATIVE_EASE_RESULT "+JSON.stringify({"ok":ok,"original_body_clips":clips,"native_weight_tracks":an.get_track_count(),"track_key_counts":kcounts,"duration_s":an.length,"weight_samples":samples,"max_weight_error":longest,"raster":false}))
	model.queue_free()
	quit(0 if ok else 5)
