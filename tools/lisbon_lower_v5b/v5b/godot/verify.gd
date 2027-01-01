extends SceneTree
const Gait=preload("res://gait.gd")
const Sync=preload("res://sync.gd")
func _initialize(): call_deferred("run")
var imported_morph:Array=[]
var imported_names:Array=[]
func model(path:String)->Node:
	var d:=GLTFDocument.new()
	var s:=GLTFState.new()
	if d.append_from_file(path,s)!=OK:return null
	if path.contains("v5/candidate"):
		for gm in s.get_meshes():
			var im:ImporterMesh=gm.mesh
			for j in im.get_blend_shape_count(): imported_names.append(im.get_blend_shape_name(j))
			for j in im.get_surface_count():
				var arr:Array=[]
				for k in im.get_blend_shape_count(): arr.append(im.get_surface_blend_shape_arrays(j,k))
				imported_morph.append(arr)
		print("IMPORTER MORPH ",imported_names," surfaces ",imported_morph.size())
	return d.generate_scene(s)
func run():
	var base:=ProjectSettings.globalize_path("res://../../")
	var sources:=["source/Female_Peasant_Body.gltf","source/Female_Peasant_Arms.gltf","source/Female_Peasant_Legs.gltf","source/Female_Peasant_Feet.gltf","v5/candidate/lisbon_earth_wool_skirt.glb"]
	var mods:Array[Node]=[]
	var sks:Array[Skeleton3D]=[]
	var mdata:Array[Dictionary]=[]
	for source in sources:
		var node:=model(base+source)
		if node==null:quit(1);return
		root.add_child(node)
		mods.append(node)
		var sk:=node.find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
		if not Gait.matches_source_rest(sk):quit(2);return
		sks.append(sk)
		var meshes:=node.find_children("*","MeshInstance3D",true,false)
		for m:MeshInstance3D in meshes:
			for i in m.mesh.get_surface_count():
				var a:=m.mesh.surface_get_arrays(i)
				var verts:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
				var bones:PackedInt32Array=a[Mesh.ARRAY_BONES]
				var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
				var faces:PackedInt32Array=a[Mesh.ARRAY_INDEX]
				if bones.size()!=weights.size() or bones.size()%verts.size()!=0:quit(5);return
				var ff:Array=[]
				for j in range(0,faces.size(),3):ff.append([faces[j],faces[j+1],faces[j+2]])
				mdata.append({"sk":sk,"skin":m.skin,"source":source,"name":m.name,"verts":verts,"bones":bones,"weights":weights,"faces":ff,"uv":a[Mesh.ARRAY_TEX_UV],"color":a[Mesh.ARRAY_COLOR],"stride":bones.size()/verts.size(),"mesh":m,"morph":imported_morph[i] if source.begins_with("v5/") else []})
		for a in node.find_children("*","AnimationPlayer",true,false):a.stop()
	var fs:Array[Skeleton3D]=[]
	for i in range(1,sks.size()): fs.append(sks[i])
	var syn:=Sync.new()
	var compare:=syn.configure(sks[0],fs)
	print("COMPARE ",compare)
	if not compare.ok:quit(3);return
	var gait:=Gait.new()
	if not gait.configure(sks[0]):quit(4);return
	var f:=FileAccess.open(base+"v5b/actual_movement.ndjson",FileAccess.WRITE)
	print("MORPH FIRST ",mdata[4].morph[0][Mesh.ARRAY_VERTEX][0]," orig ",mdata[4].verts[0])
	var cloth:=Vector2.ZERO
	var vel:=Vector2.ZERO
	var prev_gain:=1.0
	var prev_yaw:=0.0
	var drape:=0.0
	for frame in 241:
		var dt:=1.0/60.0
		var t:=float(frame)/60.0
		var gain:=1.0 if frame<=72 else (1.0-smoothstep(72.0,108.0,frame) if frame<=108 else (smoothstep(120.0,142.0,frame)*.40*(1.0-smoothstep(166.0,192.0,frame))))
		var yaw:=smoothstep(126.0,180.0,frame)*PI/3.0
		gait.stride_gain=gain
		gait.turn_angle=.13*sin(TAU*t/1.2)*gain if frame>120 else 0.0
		var target:=Vector2(.42*sin(TAU*t/1.2)*gain+clampf((yaw-prev_yaw)/dt*.30,-.6,.6),-.35*cos(TAU*t/1.2)*gain+clampf((gain-prev_gain)/dt*.30,-.65,.65))
		vel+=(target-cloth)*90.0*dt-vel*13.0*dt
		cloth=(cloth+vel*dt).clamp(Vector2(-1,-1),Vector2(1,1))
		# Near-waist fit remains exact; only lower shape fades.
		# Open early against a conservative safety envelope, settle at
		# maximum 2.2 coefficients/second; never exceed safe bounds.
		var drape_limit:=1.0-smoothstep(.0,.28,gain)
		drape=minf(drape_limit,move_toward(drape,drape_limit,2.2*dt))
		prev_gain=gain
		prev_yaw=yaw
		if not gait.pose(sks[0],float(frame)/72.0) or not syn.sync_pose():print("POSE FAIL ",frame);quit(6);return
		var row:Array=[]
		for m in mdata:
			var poses:Array[Transform3D]=[]
			var sk:Skeleton3D=m.sk
			var skin:Skin=m.skin
			for i in skin.get_bind_count():
				var bi:=skin.get_bind_bone(i)
				if bi<0:bi=sk.find_bone(skin.get_bind_name(i))
				poses.append(sk.get_bone_global_pose(bi)*skin.get_bind_pose(i))
			var ps:Array=[]
			var waist:Array=[]
			for i in m.verts.size():
				var p:Vector3=Vector3.ZERO
				var orig:Vector3=m.verts[i]
				if m.source.begins_with("v5/"):
					for j in m.morph.size():
						var n:String=imported_names[j]
						var w:float=0.0
						match n:
							"HemSidePositive":w=maxf(0.0,cloth.x)
							"HemSideNegative":w=maxf(0.0,-cloth.x)
							"HemForePositive":w=maxf(0.0,-cloth.y)
							"HemForeNegative":w=maxf(0.0,cloth.y)
							"RestDrape":w=drape
						m.mesh.set_blend_shape_value(j,w)
						var bv:PackedVector3Array=m.morph[j][Mesh.ARRAY_VERTEX]
						orig+=(bv[i]-m.verts[i])*w
				for k in int(m.stride):
					var ix:int=i*int(m.stride)+k
					if m.weights[ix]>0.000001:p+=(poses[m.bones[ix]]*orig)*m.weights[ix]
				ps.append([p.x,-p.z,p.y])
				if frame==0 and m.verts[i].y>=1.099:waist.append(i)
			row.append({"source":m.source,"name":m.name,"verts":ps,"faces":m.faces if frame==0 else [],"waist":waist,"uv":Array(m.uv).map(func(v):return [v.x,1-v.y]) if frame==0 else [],"color":Array(m.color).map(func(c):return [c.r,c.g,c.b,c.a]) if frame==0 and m.color!=null else []})
		f.store_line(JSON.stringify({"frame":frame,"gain":gain,"yaw":yaw,"cloth":[cloth.x,cloth.y],"drape":drape,"meshes":row}))
	f.close()
	print("POSE SAMPLES=241 ACTUAL_GODOT4.3_SKIN_BIND_CPU")
	quit(0)
