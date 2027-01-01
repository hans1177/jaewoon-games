extends SceneTree
const Adapter=preload("res://shield_cosmetic_override_review.gd")
const PIN=Adapter.PIN
func _initialize():call_deferred("run")
func tf(t:Transform3D):return [t.basis.x,t.basis.y,t.basis.z,t.origin]
func load_model(path:String,pin:String):
 assert(FileAccess.get_sha256(path)==pin)
 var d=GLTFDocument.new();var st=GLTFState.new();assert(d.append_from_file(path,st)==OK)
 return d.generate_scene(st,30.)
# Exact source Human.worn() non-soot arm branch (d9af4546), using source-identical shader + texture bytes.
func source_worn(kind:String)->ShaderMaterial:
 var m=ShaderMaterial.new();m.shader=load("res://shaders/arm_worn.gdshader")
 var tex=ImageTexture.create_from_image(Image.load_from_file("res://assets/env/one_wood.webp"))
 m.set_shader_parameter("wood",tex);m.set_shader_parameter("kind",{"steel":1,"iron":2,"brass":3}.get(kind,0));m.set_shader_parameter("base",{"steel":Color(.50,.505,.51),"iron":Color(.27,.262,.25),"brass":Color(.44,.315,.15)}.get(kind,Color(.29,.178,.10)))
 return m
func run():
 var model=load_model("../mare-full-source-review/human_m.glb","072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661");root.add_child(model)
 var sk=model.find_children("*","Skeleton3D",true,false)[0];var ap=model.find_children("*","AnimationPlayer",true,false)[0];assert(sk.get_bone_count()==69 and ap.get_animation_list().size()==132)
 ap.play("shield_guard");ap.seek(0.,true);sk.force_update_all_bone_transforms()
 var a=BoneAttachment3D.new();sk.add_child(a);a.bone_name="lowerarm_l"
 var prop=load_model("arm_shield_navy_heraldic_native_uv_review.glb",PIN);a.add_child(prop)
 # Exact prior source mount from verified native original equipment pose; unchanged.
 var capture=JSON.parse_string(FileAccess.get_file_as_string("native-cosmetic-pose.json"));var l=capture.props.shield.original_local
 prop.transform=Transform3D(Basis(Vector3(l[0][0],l[0][1],l[0][2]),Vector3(l[1][0],l[1][1],l[1][2]),Vector3(l[2][0],l[2][1],l[2][2])),Vector3(l[3][0],l[3][1],l[3][2]))
 var before=prop.transform;var original=[];var meshes=prop.find_children("*","MeshInstance3D",true,false)
 for m in meshes:
  m.material_override=source_worn(str(m.name));assert(m.material_override is ShaderMaterial)
  original.append([m,m.material_override,m.mesh,m.transform]);assert(m.material_override.shader!=null and m.material_override.get_shader_parameter("wood")!=null)
 # Source runtime-equivalent override has no decorative parameter. Reject wrong hash before mutation.
 assert(not Adapter.apply(prop,"wrong-source"));for row in original:assert(row[0].material_override==row[1])
 assert(Adapter.apply(prop,FileAccess.get_sha256("arm_shield_navy_heraldic_native_uv_review.glb")))
 var rows=[]
 for row in original:
  var m=row[0];assert(m.material_override is StandardMaterial3D and m.material_override.albedo_texture!=null);assert(m.mesh==row[2] and m.transform==row[3]);rows.append({"mesh":str(m.name),"source_worn_override_reproduced":true,"decorative_albedo_restored":true,"size":[m.material_override.albedo_texture.get_width(),m.material_override.albedo_texture.get_height()],"mesh_identity_exact":true,"transform_exact":true})
 assert(prop.transform==before and a.bone_name=="lowerarm_l")
 var result={"status":"HOLD_REVIEW_MATERIAL_OVERRIDE_NATIVE_PASS","source_worn_shader_blob":"c407cddfc35524058676c014c97c206e0ad5d908","source_wood_blob":"fcc2f9a854fc6a697a7a4b1d4a2b2c8936c0c184","source69":true,"source132":true,"wrong_hash_rejected":true,"mount_exact":true,"decorative_material_override":rows,"native_raster":false,"game_activation":false}
 var f=FileAccess.open("native-runtime-material-override.json",FileAccess.WRITE);f.store_string(JSON.stringify(result,"  "));print(result);quit()
