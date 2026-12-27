extends SceneTree
## Optional source-axis review, based on existing glb_thumbs.gd lighting/camera.
## Godot 4.3 --path <isolated project> --script res://goods3d_multiview_review.gd -- <absolute list.txt> <empty output directory> [512]
## Does NOT grade unseen surfaces, change catalog, or approve/reject adoption.
var vp:SubViewport
var cam:Camera3D
var holder:Node3D
var out_dir:String
var px:=512
var rows:Array=[]
const VIEW_DIRS={"front":Vector3(1.2,.3,.35),"rear":Vector3(-1.2,.3,-.35),"left":Vector3(.25,.3,1.2),"right":Vector3(.25,.3,-1.2)}
func _initialize():call_deferred("run")
func run():
	var args=OS.get_cmdline_user_args()
	if args.size()<2:push_error("Usage list.txt output_dir [px]");quit(2);return
	var paths=FileAccess.get_file_as_string(args[0]).split("\n",false)
	out_dir=args[1]
	if args.size()>2:px=clampi(int(args[2]),128,1024)
	if paths.is_empty():push_error("Empty list");quit(2);return
	if FileAccess.file_exists(out_dir.path_join("review.json")):push_error("Existing output; choose a new directory");quit(2);return
	DirAccess.make_dir_recursive_absolute(out_dir)
	vp=SubViewport.new()
	vp.size=Vector2i(px,px)
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	vp.own_world_3d=true
	vp.transparent_bg=true
	root.add_child(vp)
	var env=WorldEnvironment.new();var e=Environment.new()
	e.background_mode=Environment.BG_CLEAR_COLOR
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color(.75,.75,.8)
	e.ambient_light_energy=.6
	env.environment=e;vp.add_child(env)
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-50,-35,0);sun.light_energy=1.2;vp.add_child(sun)
	cam=Camera3D.new();vp.add_child(cam);cam.current=true
	holder=Node3D.new();vp.add_child(holder)
	var failure_count=0
	for i in paths.size():
		var path=paths[i].strip_edges()
		var row={"index":i,"source_name":path.get_file(),"source_sha256":FileAccess.get_sha256(path),"review_state":"NEEDS_VISUAL_REVIEW","views":{}}
		var doc=GLTFDocument.new();var st=GLTFState.new()
		if doc.append_from_file(path,st)!=OK:
			row["error"]="gltf load failed";failure_count+=1;rows.append(row);continue
		var node=doc.generate_scene(st)
		if node==null:
			row["error"]="scene generation failed";failure_count+=1;rows.append(row);continue
		holder.add_child(node)
		var box=AABB();var first=true;var triangles=0
		var mesh_nodes=node.find_children("*","MeshInstance3D",true,false)
		for inst in mesh_nodes:
			var m:MeshInstance3D=inst
			if not m.mesh:continue
			var bb=m.global_transform*m.get_aabb();box=bb if first else box.merge(bb);first=false
			for s in m.mesh.get_surface_count():
				var a=m.mesh.surface_get_arrays(s)
				var idx=a[Mesh.ARRAY_INDEX]
				triangles+=(idx.size() if idx!=null and idx.size()>0 else a[Mesh.ARRAY_VERTEX].size())/3
		if first:
			row["error"]="no mesh";failure_count+=1;node.free();rows.append(row);continue
		row["triangles"]=triangles
		row["bbox_size"]=[box.size.x,box.size.y,box.size.z]
		var c=box.get_center();var r=maxf(box.size.length()*.5,.01)
		cam.fov=40;cam.near=r*.01;cam.far=r*20
		for v in VIEW_DIRS:
			var dir:Vector3=VIEW_DIRS[v]
			cam.look_at_from_position(c+dir.normalized()*r*2.9,c)
			for k in range(4):
				await process_frame
				await RenderingServer.frame_post_draw
			var im=vp.get_texture().get_image()
			var name="%04d_%s.png"%[i,v]
			var dest=out_dir.path_join(name)
			if FileAccess.file_exists(dest):
				row["error"]="view output collision";failure_count+=1;break
			var ab=im.get_used_rect()
			if ab.size.x==0 or ab.size.y==0 or im.save_png(dest)!=OK:
				row["error"]="empty or failed view "+v;failure_count+=1;break
			row["views"][v]={"file":name,"size":[im.get_width(),im.get_height()],"alpha_bounds":[ab.position.x,ab.position.y,ab.size.x,ab.size.y]}
		node.free();rows.append(row)
	var out=FileAccess.open(out_dir.path_join("review.json"),FileAccess.WRITE)
	if not out:push_error("manifest write failed");quit(3);return
	out.store_string(JSON.stringify({"review_state":"NEEDS_VISUAL_REVIEW","source_axes_note":"Front is +X for existing TripoSR goods; side/rear directions are source-relative, not verified artwork views.","auto_score":false,"requested":paths.size(),"failure_count":failure_count,"rows":rows},"\t"))
	out.close()
	print("MULTIVIEW_CAPTURE ",rows.size()," failures=",failure_count," review=NEEDS_VISUAL_REVIEW")
	quit(0 if failure_count==0 else 1)
