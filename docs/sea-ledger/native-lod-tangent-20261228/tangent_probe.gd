extends SceneTree
func _initialize():call_deferred("run")
func stats(a:Array)->Dictionary:
 var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
 var t:PackedFloat32Array=a[Mesh.ARRAY_TANGENT]
 var bad:=0;var maxdot:=0.0;var mean:=0.0;var lenbad:=0;var zero:=0
 if t.size()!=n.size()*4:return {"n":n.size(),"tangent_count":t.size()/4}
 for i in n.size():
  var v:=Vector3(t[4*i],t[4*i+1],t[4*i+2])
  var d:=absf(n[i].normalized().dot(v.normalized()))
  mean+=d;maxdot=maxf(maxdot,d)
  if d>0.001:bad+=1
  if absf(v.length()-1)>0.001:lenbad+=1
  if v.length()<0.001:zero+=1
 return {"n":n.size(),"bad":bad,"maxdot":maxdot,"mean":mean/maxi(n.size(),1),"lenbad":lenbad,"zero":zero}
func run():
 var p:PackedScene=load("res://assets/people/human_m.glb")
 var h:=p.instantiate();root.add_child(h)
 var results=[]
 for item in h.find_children("*","MeshInstance3D",true,false):
  var k:=str(item.name)
  if k not in ["pirate_shirt","gambeson","doublet","loose_top"]:continue
  var m:ArrayMesh=item.mesh
  var a:=m.surface_get_arrays(0)
  var st:=SurfaceTool.new();st.create_from(m,0);st.generate_tangents();var b:=st.commit_to_arrays()
  var same:Dictionary={}
  for i in a.size():
   if i!=Mesh.ARRAY_TANGENT:same[str(i)]=a[i]==b[i]
  var inds:PackedInt32Array=a[Mesh.ARRAY_INDEX]
  var used:Dictionary={}
  for ix in inds:used[ix]=true
  var zeros_unused:=0;var zero_used:=0;var bad_unused:=0;var bad_used:=0
  var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
  var orig:PackedFloat32Array=a[Mesh.ARRAY_TANGENT];var new:PackedFloat32Array=b[Mesh.ARRAY_TANGENT]
  for i in normals.size():
   var v:=Vector3(new[4*i],new[4*i+1],new[4*i+2]);var o:=Vector3(orig[4*i],orig[4*i+1],orig[4*i+2]);var d:=absf(normals[i].normalized().dot(o.normalized()))
   if v.length()<0.001:
    if used.has(i):zero_used+=1
    else:zeros_unused+=1
   if d>0.001:
    if used.has(i):bad_used+=1
    else:bad_unused+=1
  var native_surfaces:Array=m.call("_get_surfaces")
  var raw_lods:Array=native_surfaces[0].get("lods",[])
  var lods:Dictionary={}
  var width:=2 if a[Mesh.ARRAY_VERTEX].size()<=65536 else 4
  for q in range(0,raw_lods.size(),2):
   var packed:PackedByteArray=raw_lods[q+1]
   var ix:=PackedInt32Array();ix.resize(packed.size()/width)
   for j in ix.size():ix[j]=packed.decode_u16(j*width) if width==2 else packed.decode_u32(j*width)
   lods[raw_lods[q]]=ix
  var lod_info=[]
  var all_used:Dictionary=used.duplicate()
  for dist in lods:
   var li:PackedInt32Array=lods[dist];var lu:Dictionary={}
   for ix in li:lu[ix]=true;all_used[ix]=true
   var bad_lod:=0;var only_lod:=0
   for ix in lu:
    if not used.has(ix):only_lod+=1
    var o:=Vector3(orig[4*ix],orig[4*ix+1],orig[4*ix+2]);var d:=absf(normals[ix].normalized().dot(o.normalized()))
    if d>0.001:bad_lod+=1
   lod_info.append({"distance":dist,"indices":li.size(),"vertices":lu.size(),"lod_only":only_lod,"bad_referenced":bad_lod})
  var never_bad:=0
  for i in normals.size():
   var o:=Vector3(orig[4*i],orig[4*i+1],orig[4*i+2]);var d:=absf(normals[i].normalized().dot(o.normalized()))
   if not all_used.has(i) and d>0.001:never_bad+=1
  var shapes=m.surface_get_blend_shape_arrays(0)
  var sh=[]
  for x in shapes:
   var y=[]
   for q in x:y.append(q.size() if q!=null else -1)
   sh.append(y)
  results.append({"id":k,"base":stats(a),"regen":stats(b),"same":same,"shape_format":sh,"mode":m.blend_shape_mode,"indices":inds.size(),"used_vertices":used.size(),"zeros_unused":zeros_unused,"zero_used":zero_used,"bad_unused":bad_unused,"bad_used":bad_used,"format":m.surface_get_format(0),"lods":lod_info,"all_used":all_used.size(),"never_bad":never_bad})
 print("TANGENT ",JSON.stringify(results))
 var f=FileAccess.open("res://tangent_probe.json",FileAccess.WRITE);f.store_string(JSON.stringify(results));f.close()
 quit()
