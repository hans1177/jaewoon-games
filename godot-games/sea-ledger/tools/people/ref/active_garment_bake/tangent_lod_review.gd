extends SceneTree
# Optional native 4.3 review only. Never modifies game GLB, runtime, or import settings.
const SOURCE := "res://assets/people/human_m.glb"
const SOURCE_SHA256 := "072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661"
const REVIEW_PARTS := ["pirate_shirt", "gambeson", "doublet", "loose_top"]
func _initialize():call_deferred("run")
func bad(n:Vector3,t:PackedFloat32Array,i:int)->bool:
 var v:=Vector3(t[4*i],t[4*i+1],t[4*i+2])
 return v.length()<0.99 or absf(n.normalized().dot(v.normalized()))>0.001
func lods(mesh:ArrayMesh,surf:int,a:Array)->Dictionary:
 var raw:Array=mesh.call("_get_surfaces")
 var packed:Array=raw[surf].get("lods",[])
 var result:Dictionary={}
 var width:=2 if a[Mesh.ARRAY_VERTEX].size()<=65536 else 4
 for q in range(0,packed.size(),2):
  var p:PackedByteArray=packed[q+1]
  var ix:=PackedInt32Array();ix.resize(p.size()/width)
  for j in ix.size():ix[j]=p.decode_u16(j*width) if width==2 else p.decode_u32(j*width)
  result[packed[q]]=ix
 return result
func mikk(a:Array,ix:PackedInt32Array)->PackedFloat32Array:
 var sub:Array=[];sub.resize(Mesh.ARRAY_MAX)
 for i in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV]:sub[i]=a[i]
 sub[Mesh.ARRAY_INDEX]=ix
 var t:=ArrayMesh.new();t.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,sub)
 var st:=SurfaceTool.new();st.create_from(t,0);st.generate_tangents()
 return st.commit_to_arrays()[Mesh.ARRAY_TANGENT]
func run():
 var args:=OS.get_cmdline_user_args()
 var chosen:String=args[0] if not args.is_empty() else "pirate_shirt"
 if chosen not in REVIEW_PARTS or FileAccess.get_sha256(SOURCE)!=SOURCE_SHA256 or Engine.get_version_info().major!=4 or Engine.get_version_info().minor!=3 or not str(Engine.get_version_info().hash).begins_with("77dcf97d8") or DisplayServer.get_name()=="headless":
  push_error("Review requires exact original male source, supported part, and graphical Godot 4.3.");quit(2);return
 var p:PackedScene=load(SOURCE)
 var h:=p.instantiate();root.add_child(h)
 var ss:Array=h.find_children("*","Skeleton3D",true,false)
 var aa:Array=h.find_children("*","AnimationPlayer",true,false)
 var r=[]
 for item in h.find_children("*","MeshInstance3D",true,false):
  if str(item.name)!=chosen:continue
  var m:ArrayMesh=item.mesh
  if m.get_surface_count()!=1 or m.surface_get_primitive_type(0)!=Mesh.PRIMITIVE_TRIANGLES or m.blend_shape_mode!=Mesh.BLEND_SHAPE_MODE_NORMALIZED:
   push_error("Unsupported surface or shape format; preserve original.");quit(2);return
  var a:=m.surface_get_arrays(0)
  var shape_raw:=m.surface_get_blend_shape_arrays(0)
  var shapes:Array[Array]=[]
  for x in shape_raw:shapes.append(x)
  var src_shapes:=shapes.duplicate(true)
  var orig:Array=a.duplicate(true)
  var ns:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
  var tang:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
  var base_used:Dictionary={}
  for i in a[Mesh.ARRAY_INDEX]:base_used[i]=true
  var ll:=lods(m,0,a)
  var all_bad:Dictionary={};var assigned:Dictionary={};var invalid:=0;var conflicts:=0
  for d in ll:
   var ix:PackedInt32Array=ll[d]
   var new:=mikk(a,ix)
   for i in ix:
    if base_used.has(i) or not bad(ns[i],orig[Mesh.ARRAY_TANGENT],i):continue
    all_bad[i]=true
    if assigned.has(i) and assigned[i]!=d:conflicts+=1;continue
    if bad(ns[i],new,i):invalid+=1;continue
    assigned[i]=d
    for c in 4:tang[i*4+c]=new[i*4+c]
  a[Mesh.ARRAY_TANGENT]=tang
  var valid_all:=assigned.duplicate()
  var shape_bad:=0;var shape_fix:=0;var shape_zero_normal:=0
  for si in shapes.size():
   var x:=shapes[si]
   var arr:Array=a.duplicate();arr[Mesh.ARRAY_VERTEX]=x[Mesh.ARRAY_VERTEX];arr[Mesh.ARRAY_NORMAL]=x[Mesh.ARRAY_NORMAL]
   var xn:PackedVector3Array=x[Mesh.ARRAY_NORMAL];var xt:PackedFloat32Array=x[Mesh.ARRAY_TANGENT]
   for d in ll:
    var new:=mikk(arr,ll[d])
    for i in assigned:
     if assigned[i]!=d:continue
     if xn[i].length()<0.99:shape_zero_normal+=1;valid_all.erase(i);continue
     if bad(xn[i],xt,i):shape_bad+=1
     if not bad(xn[i],new,i):
      for c in 4:xt[i*4+c]=new[i*4+c]
      shape_fix+=1
     else:valid_all.erase(i)
   x[Mesh.ARRAY_TANGENT]=xt
  var candidate:=ArrayMesh.new()
  candidate.blend_shape_mode=m.blend_shape_mode
  for i in m.get_blend_shape_count():candidate.add_blend_shape(m.get_blend_shape_name(i))
  candidate.add_surface_from_arrays(m.surface_get_primitive_type(0),a,shapes,ll,m.surface_get_format(0))
  candidate.surface_set_material(0,m.surface_get_material(0));candidate.surface_set_name(0,m.surface_get_name(0))
  var os:Array=m.call("_get_surfaces")
  var cs:Array=candidate.call("_get_surfaces")
  var original_raw:Dictionary=os[0]
  var generated_raw:Dictionary=cs[0]
  var format:int=original_raw["format"]
  var nverts:int=original_raw["vertex_count"]
  var offset:=RenderingServer.mesh_surface_get_format_offset(format,nverts,Mesh.ARRAY_TANGENT)
  var stride:=RenderingServer.mesh_surface_get_format_normal_tangent_stride(format,nverts)
  var raw_vertex:PackedByteArray=original_raw["vertex_data"]
  var raw_shape:PackedByteArray=original_raw["blend_shapes"]
  var gen_vertex:PackedByteArray=generated_raw["vertex_data"]
  var gen_shape:PackedByteArray=generated_raw["blend_shapes"]
  var block_len:=raw_vertex.size()
  var changed_bytes:=0
  if int(original_raw["format"]) & Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES or stride!=8 or offset<=0 or raw_vertex.size()!=gen_vertex.size() or raw_shape.size()!=gen_shape.size() or raw_shape.size()!=block_len*shapes.size() or original_raw["format"]!=generated_raw["format"]:
   print("BAD packed layout ",stride," ",offset," ",raw_shape.size()," ",block_len);quit(2);return
  for i in valid_all:
   var pos:int=offset+int(i)*stride
   for c in 4:
    if raw_vertex[pos+c]!=gen_vertex[pos+c]:changed_bytes+=1
    raw_vertex[pos+c]=gen_vertex[pos+c]
   for si in shapes.size():
    for c in 4:raw_shape[si*block_len+pos+c]=gen_shape[si*block_len+pos+c]
  var rsurf:Dictionary=original_raw.duplicate(true);rsurf["vertex_data"]=raw_vertex;rsurf["blend_shapes"]=raw_shape
  var exact:=ArrayMesh.new();exact.blend_shape_mode=m.blend_shape_mode
  for i in m.get_blend_shape_count():exact.add_blend_shape(m.get_blend_shape_name(i))
  exact.call("_set_surfaces",[rsurf]);exact.shadow_mesh=m.shadow_mesh
  candidate=exact
  var out:=candidate.surface_get_arrays(0)
  var out_shapes:=candidate.surface_get_blend_shape_arrays(0)
  var out_lods:=lods(candidate,0,out);var inv=[];var changed_shape_untouched:=0
  for slot in orig.size():
   if slot!=Mesh.ARRAY_TANGENT:inv.append([slot,orig[slot]==out[slot]])
  for i in src_shapes.size():
   for slot in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL]:
    if src_shapes[i][slot]!=out_shapes[i][slot]:changed_shape_untouched+=1
  var remain:=0;var changed_base:=0
  var nt:PackedFloat32Array=out[Mesh.ARRAY_TANGENT]
  var nn:PackedVector3Array=out[Mesh.ARRAY_NORMAL]
  for i in valid_all:
   if bad(nn[i],nt,i):remain+=1
  for i in base_used:
   for c in 4:
    if absf(nt[i*4+c]-orig[Mesh.ARRAY_TANGENT][i*4+c])>0.00001:changed_base+=1;break
  var shape_post_bad:=0
  for si in out_shapes.size():
   var sn:PackedVector3Array=out_shapes[si][Mesh.ARRAY_NORMAL];var st:PackedFloat32Array=out_shapes[si][Mesh.ARRAY_TANGENT]
   for id in valid_all:
    if bad(sn[id],st,id):shape_post_bad+=1
  var all_arrays_equal:=true
  for x in inv:all_arrays_equal=all_arrays_equal and x[1]
  var approved_review:=all_arrays_equal and changed_base==0 and changed_shape_untouched==0 and remain==0 and shape_post_bad==0 and out_lods==ll and conflicts==0 and valid_all.size()>0
  var ret={"part":chosen,"status":"HOLD_RUNTIME_REVIEW_ONLY","review_invariants_passed":approved_review,"postpack_shape_bad":shape_post_bad,"bad_lod_unique":all_bad.size(),"assigned":assigned.size(),"valid_all_shapes":valid_all.size(),"changed_tangent_bytes":changed_bytes,"invalid":invalid,"cross_lod_conflicts":conflicts,"postpack_bad":remain,"changed_base_tangent":changed_base,"other_array_equal":inv,"shape_count":shapes.size(),"shape_bad":shape_bad,"shape_fixed":shape_fix,"shape_zero_normal":shape_zero_normal,"changed_shape_position_or_normal":changed_shape_untouched,"lods_equal":ll==out_lods,"bones":ss[0].get_bone_count(),"clips":aa[0].get_animation_list().size(),"candidate_bytes":candidate.call("_get_surfaces")[0]["vertex_data"].size(),"original_bytes":m.call("_get_surfaces")[0]["vertex_data"].size()}
  r.append(ret)
  # Optional output outside game source (user://); remains a review artifact only.
  if args.has("--emit-review-resource") and approved_review:
   var err:=ResourceSaver.save(candidate,"user://tangent_lod_review_"+chosen+".res")
   if err!=OK:push_error("Review export failed");quit(2);return
 print("REPAIR ",JSON.stringify(r))
 var f=FileAccess.open("user://tangent_lod_review_"+chosen+".json",FileAccess.WRITE);f.store_string(JSON.stringify(r));f.close()
 quit(0 if not r.is_empty() and r[0]["review_invariants_passed"] else 2)
