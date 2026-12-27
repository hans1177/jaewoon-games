extends SceneTree
# Isolated material swatches only, no ship/game geometry or deployment.
var vp:SubViewport
var mesh_node:MeshInstance3D
var shader:Shader
var out_dir:String
var rows:Array=[]
func _initialize(): call_deferred("run")
func tx(path:String)->Texture2D:
 var im=Image.load_from_file(path)
 if im==null or im.is_empty():push_error("Image missing "+path);return null
 im.generate_mipmaps()
 return ImageTexture.create_from_image(im)
func make_panel()->ArrayMesh:
 var uv=PackedVector2Array([Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)])
 var v=PackedVector3Array([Vector3(-0.86,-0.48,0),Vector3(0.86,-0.48,0),Vector3(0.86,0.48,0),Vector3(-0.86,0.48,0)])
 var norms=PackedVector3Array([Vector3.BACK,Vector3.BACK,Vector3.BACK,Vector3.BACK])
 var tang=PackedFloat32Array([1,0,0,1,1,0,0,1,1,0,0,1,1,0,0,1])
 var a=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=v;a[Mesh.ARRAY_NORMAL]=norms;a[Mesh.ARRAY_TANGENT]=tang;a[Mesh.ARRAY_TEX_UV]=uv
 # Godot clockwise winding seen from +Z.
 a[Mesh.ARRAY_INDEX]=PackedInt32Array([0,2,1,0,3,2])
 var m=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a);return m
func material_for(asset:String,wet:bool,rotate:bool,baseline:bool)->ShaderMaterial:
 var m=ShaderMaterial.new();m.shader=shader
 if baseline:
  m.set_shader_parameter("albedo_tex",tx("res://existing_wood.webp"))
  m.set_shader_parameter("normal_gl_tex",tx("res://existing_wood_normal.webp"))
  var i=Image.create(4,4,false,Image.FORMAT_RGB8);i.fill(Color(.85,.85,.85));m.set_shader_parameter("roughness_tex",ImageTexture.create_from_image(i))
 else:
  m.set_shader_parameter("albedo_tex",tx("res://pack/"+asset+"_near_albedo.webp"))
  m.set_shader_parameter("normal_gl_tex",tx("res://pack/"+asset+"_near_normal_gl.png"))
  m.set_shader_parameter("roughness_tex",tx("res://pack/"+asset+"_near_roughness.png"))
 m.set_shader_parameter("normal_strength",0.65)
 m.set_shader_parameter("continuous_tile",asset!="rough_wood")
 m.set_shader_parameter("local_waterline_enabled",wet)
 m.set_shader_parameter("quarter_turn",rotate)
 return m
func run():
 var args=OS.get_cmdline_user_args()
 if args.size()!=1:push_error("Need output path");quit(2);return
 out_dir=args[0]
 if FileAccess.file_exists(out_dir.path_join("review.json")):push_error("Output exists");quit(2);return
 DirAccess.make_dir_recursive_absolute(out_dir)
 shader=load("res://wood_finish_review.gdshader")
 if shader==null:push_error("Shader not loaded");quit(2);return
 vp=SubViewport.new();vp.size=Vector2i(640,480);vp.own_world_3d=true;vp.transparent_bg=true;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(vp)
 var env=WorldEnvironment.new();var e=Environment.new();e.background_mode=Environment.BG_CLEAR_COLOR;e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color(.87,.90,.96);e.ambient_light_energy=.45;env.environment=e;vp.add_child(env)
 var key=DirectionalLight3D.new();key.rotation_degrees=Vector3(-35,-25,0);key.light_energy=.88;vp.add_child(key)
 var fill=DirectionalLight3D.new();fill.rotation_degrees=Vector3(15,45,0);fill.light_energy=.20;vp.add_child(fill)
 var cam=Camera3D.new();cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=1.25;cam.position=Vector3(0,0,4);vp.add_child(cam);cam.current=true
 mesh_node=MeshInstance3D.new();mesh_node.mesh=make_panel();vp.add_child(mesh_node)
 var list=[["legacy_plank_wall","",false,false,true],["fine_dry","fine_grained_wood",false,false,false],["fine_wet_lower","fine_grained_wood",true,false,false],["rough_dry","rough_wood",false,false,false],["rough_wet_lower","rough_wood",true,false,false],["fine_vertical","fine_grained_wood",false,true,false]]
 for row in list:
  mesh_node.material_override=material_for(row[1],row[2],row[3],row[4])
  for f in range(5):await process_frame
  await RenderingServer.frame_post_draw
  var im=vp.get_texture().get_image();var ab=im.get_used_rect()
  if ab.size.x<=0 or ab.size.y<=0 or im.save_png(out_dir.path_join(row[0]+".png"))!=OK:
   push_error("capture failed "+row[0]);quit(3);return
  rows.append({"id":row[0],"size":[im.get_width(),im.get_height()],"alpha_bounds":[ab.position.x,ab.position.y,ab.size.x,ab.size.y]})
 var f=FileAccess.open(out_dir.path_join("review.json"),FileAccess.WRITE);f.store_string(JSON.stringify({"renderer":"Godot 4.3 compatibility native material swatch only","rows":rows,"actual_ship":false,"same_geometry_camera_lighting":true,"wet_local_y_only":true},"\t"));f.close()
 print("SWATCHES ",rows.size()," failures=0");quit(0)
