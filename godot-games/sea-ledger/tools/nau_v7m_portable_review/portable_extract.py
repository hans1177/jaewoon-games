import bpy,os,hashlib,json,struct,collections,math
from mathutils import Vector
from mathutils.kdtree import KDTree
P=os.getcwd(); sha=lambda p:hashlib.sha256(open(p,'rb').read()).hexdigest()
assert sha('nau.glb')=='7c4532ce9c75d25a842f61dcfefac9f0efce72fa309009b9964e81d52e7e4e91'
assert sha('nau_realism_v5_private.blend')=='53e81c0a586a6a70a88bfc8837ec72b93e68081bcd17aab74583871a32eb92cc'
assert sha('nau_realism_v7m_private.blend')=='0e7e235f9fe06151fbc56ab94defa5a729e003cff9ffd7dfd4e30409edcae266'
b=open('nau.glb','rb').read();n=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+n]);bin=b[28+n:]
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];fmt={5126:'f',5125:'I',5123:'H'}[a['componentType']];nc={'VEC3':3,'VEC2':2,'SCALAR':1}[a['type']];base=v.get('byteOffset',0)+a.get('byteOffset',0)
 return list(struct.iter_unpack('<'+fmt*nc,bin[base:base+a['count']*struct.calcsize('<'+fmt*nc)]))
bpy.ops.wm.open_mainfile(filepath=P+'/nau_realism_v5_private.blend')
old=bpy.data.objects['galleon_body'];oldcoords=[old.matrix_world@v.co for v in old.data.vertices]
oldnorm=[Vector(x.vector) for x in old.data.corner_normals];oldloops=[l.vertex_index for l in old.data.loops]
oldpolys=[tuple(x.vertices) for x in old.data.polygons];olduv=[tuple(x.uv) for x in old.data.uv_layers[0].data]
kdt=KDTree(len(oldcoords))
for i,x in enumerate(oldcoords):kdt.insert(x,i)
kdt.balance()
bpy.ops.wm.open_mainfile(filepath=P+'/nau_realism_v7m_private.blend')
new=bpy.data.objects['galleon_body'];newcoords=[new.matrix_world@v.co for v in new.data.vertices]
assert oldpolys==[tuple(x.vertices) for x in new.data.polygons] and oldloops==[l.vertex_index for l in new.data.loops] and olduv==[tuple(x.uv) for x in new.data.uv_layers[0].data]
nd=[(a-Vector(b.vector)).length for a,b in zip(oldnorm,new.data.corner_normals)]
print('actual normal changed corners',sum(d>1e-8 for d in nd),'max',max(nd),flush=True)
positions=acc(50);rec=[];mapped=set();maxorig=0;maxpatched=0
for i,(x,y,z) in enumerate(positions):
 p=Vector((x,-z+2.491110324859619,y));matches=kdt.find_range(p,.00006);assert matches,(i,p)
 chosen=[k for _,k,d in matches];mapped.update(chosen)
 maxorig=max(maxorig,min(d for _,k,d in matches))
 diffs=[newcoords[k]-oldcoords[k] for k in chosen]
 assert max((a-diffs[0]).length for a in diffs)<.000003
 diff=diffs[0]
 if diff.length>1e-7:
  # apply actual source-local geometry delta, preserving zero-delta bytes exactly.
  q=(x+diff.x,y+diff.z,z-diff.y);rec.append((i,q))
  maxpatched=max(maxpatched,diff.length)
assert mapped==set(range(len(oldcoords)))
print('source changed verts',len(rec),'max move',maxpatched,'match orig max',maxorig,flush=True)
# Verify changed source frame triangles match V7M material face groups.
# Exact GLB source triangle position + UV source keys are robust to Blender importer corner ordering.
def fkey(pts):return tuple(sorted(tuple(p) for p in pts))
face_map=collections.defaultdict(list)
for poly in new.data.polygons:
 face_map[fkey([oldcoords[v] for v in poly.vertices])].append(poly.index)
uvs=acc(52);srcnorm=acc(51);ix=acc(53);indices=[x[0] for x in ix];slots=[];miss=0;used=set();target_norms=collections.defaultdict(list);normal_orig_max=0;uv_max=0
for a,b,c in zip(indices[::3],indices[1::3],indices[2::3]):
 vs=[a,b,c];pts=[Vector((positions[v][0],-positions[v][2]+2.491110324859619,positions[v][1])) for v in vs]
 k=fkey(pts);cands=face_map[k];matches=[]
 for pi in cands:
  if pi in used:continue
  poly=new.data.polygons[pi];remaining=list(poly.loop_indices);loops=[];score=0;good=True
  for v,p in zip(vs,pts):
   possible=[li for li in remaining if oldcoords[oldloops[li]]==p]
   if not possible:good=False;break
   norm=Vector((srcnorm[v][0],-srcnorm[v][2],srcnorm[v][1]));uv=(uvs[v][0],1-uvs[v][1])
   li=min(possible,key=lambda q:math.dist(olduv[q],uv)+(oldnorm[q]-norm).length)
   uv_err=math.dist(olduv[li],uv);norm_err=(oldnorm[li]-norm).length
   if uv_err>2e-5 or norm_err>.01:good=False;break
   score+=uv_err+norm_err;loops.append((li,uv_err,norm_err));remaining.remove(li)
  if good:matches.append((score,pi,loops))
 if not matches:miss+=1;slots.append(-1);continue
 score,pi,loops=min(matches,key=lambda x:x[0]);used.add(pi);slots.append(new.data.polygons[pi].material_index)
 for v,(li,ue,ne) in zip(vs,loops):
  actual=new.data.corner_normals[li].vector
  target_norms[v].append((actual.x,actual.z,-actual.y))
  normal_orig_max=max(normal_orig_max,ne);uv_max=max(uv_max,ue)
print('exact face matching misses',miss,'slot counts',dict(collections.Counter(slots)),flush=True)
norm_patch=[];conflicts=[];maxconf=0
for v,values in target_norms.items():
 maxd=max(math.dist(a,values[0]) for a in values);maxconf=max(maxconf,maxd)
 if maxd>1e-4:conflicts.append((v,maxd))
 # only patch actual changed target normals exceeding source quantization tolerance
 if math.dist(srcnorm[v],values[0])>.001:norm_patch.append((v,values[0]))
print('mapped normals',len(target_norms),'conflicts',len(conflicts),'max conflict',maxconf,'orig source-to-blender normal max',normal_orig_max,'uv',uv_max,'norm patch',len(norm_patch),flush=True)
json.dump({'source_vertex_deltas':rec,'source_normal_deltas':norm_patch,'source_normal_conflicts':conflicts,'normal_conflict_max':maxconf,'old_source_position_match_max_m':maxorig,'max_delta_m':maxpatched,'normal_corner_changed':sum(d>1e-8 for d in nd),'normal_corner_max_delta':max(nd),'face_material_slots':slots,'face_match_miss':miss,'source_normal_import_max':normal_orig_max,'source_uv_import_max':uv_max},open(P+'/portable_extract.json','w'),indent=2)
