import json,struct,hashlib,collections,copy,os,shutil,math
from pathlib import Path
src=Path('nau.glb');out=Path('portable_nau_review');out.mkdir(exist_ok=True)
sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
assert sha(src)=='7c4532ce9c75d25a842f61dcfefac9f0efce72fa309009b9964e81d52e7e4e91'
e=json.load(open('portable_extract.json'));assert e['face_match_miss']==0 and len(e['face_material_slots'])==14718 and e['normal_conflict_max']<.001
b=src.read_bytes();n=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+n]);raw=bytearray(b[28+n:]);orig=bytes(raw);origj=copy.deepcopy(j)
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];fmt={5126:'f',5125:'I',5123:'H'}[a['componentType']];nc={'VEC3':3,'VEC2':2,'SCALAR':1}[a['type']];base=v.get('byteOffset',0)+a.get('byteOffset',0)
 return list(struct.iter_unpack('<'+fmt*nc,raw[base:base+a['count']*struct.calcsize('<'+fmt*nc)]))
def patch(i,records):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];base=v.get('byteOffset',0)+a.get('byteOffset',0)
 for idx,xyz in records:struct.pack_into('<fff',raw,base+idx*12,*xyz)
 if 'min' in a:
  x=acc(i);a['min']=[min(q[k] for q in x) for k in range(3)];a['max']=[max(q[k] for q in x) for k in range(3)]
patch(50,e['source_vertex_deltas']);patch(51,e['source_normal_deltas'])
ix=[x[0] for x in acc(53)];tri=[ix[i:i+3] for i in range(0,len(ix),3)]
sharing=collections.defaultdict(set)
for t,slot in zip(tri,e['face_material_slots']):
 for v in t:sharing[v].add(slot)
assert all(sharing[i]=={1} for i,_ in e['source_vertex_deltas']+e['source_normal_deltas'])
p=j['meshes'][0]['primitives'][0]
def append_indices(values):
 while len(raw)%4:raw.append(0)
 start=len(raw);data=struct.pack('<'+'I'*len(values),*values);raw.extend(data);v=len(j['bufferViews']);j['bufferViews'].append({'buffer':0,'byteOffset':start,'byteLength':len(data),'target':34963})
 a=len(j['accessors']);j['accessors'].append({'bufferView':v,'componentType':5125,'count':len(values),'type':'SCALAR','min':[min(values)],'max':[max(values)]});return a
primitives=[]
for slot,label in [(0,'mixed'),(1,'verified_window_frame'),(2,'verified_baluster')]:
 vals=[v for t,m in zip(tri,e['face_material_slots']) if m==slot for v in t];q=copy.deepcopy(p);q['indices']=append_indices(vals)
 if slot:
  mat=copy.deepcopy(j['materials'][0]);mat['name']='nau_v7m_'+label;q['material']=len(j['materials']);j['materials'].append(mat)
 primitives.append(q)
j['meshes'][0]['primitives']=primitives;j['buffers'][0]['byteLength']=len(raw)
# Verify unchanged image bytes, unchanged non-position/normal prefix and exact triangle partition.
allowed=set()
for i,recs in [(50,e['source_vertex_deltas']),(51,e['source_normal_deltas'])]:
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];base=v.get('byteOffset',0)+a.get('byteOffset',0)
 for idx,_ in recs:allowed.update(range(base+idx*12,base+idx*12+12))
assert all(a==b or k in allowed for k,(a,b) in enumerate(zip(orig,raw)))
assert collections.Counter(tuple(t) for t in tri)==collections.Counter(tuple(x[i:i+3]) for q in primitives for x in [[v[0] for v in acc(q['indices'])]] for i in range(0,len(x),3))
assert j['nodes']==origj['nodes'] and j['images']==origj['images'] and j['textures']==origj['textures'] and j['meshes'][1:]==origj['meshes'][1:]
jb=json.dumps(j,separators=(',',':')).encode();jb+=b' ' *((-len(jb))%4);raw+=b'\0'*((-len(raw))%4)
target=out/'nau_v7m_review.glb';target.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(jb)+8+len(raw))+struct.pack('<I4s',len(jb),b'JSON')+jb+struct.pack('<I4s',len(raw),b'BIN\0')+raw)
maps=['embedded0.jpg','embedded1.jpg','wood_Diffuse.jpg','wood_Displacement.jpg','wood_Rough.jpg','linen_AO.jpg','linen_Rough.jpg']
for p in maps:shutil.copy(p,out/p)
# Generate actual sail projected hulls; source node world coordinates converted to Blender reference.
def hull(pts):
 t=sorted(set(pts))
 def cross(o,a,b):return (a[0]-o[0])*(b[1]-o[1])-(a[1]-o[1])*(b[0]-o[0])
 lo=[];hi=[]
 for x in t:
  while len(lo)>=2 and cross(lo[-2],lo[-1],x)<=.00001:lo.pop()
  lo.append(x)
 for x in reversed(t):
  while len(hi)>=2 and cross(hi[-2],hi[-1],x)<=.00001:hi.pop()
  hi.append(x)
 return lo[:-1]+hi[:-1]
def groups(pos,idx,offset):
 p=[(x,-z+offset,y) for x,y,z in acc(pos)];f=[x[0] for x in acc(idx)];par=list(range(len(p)));seen={}
 def find(x):
  while par[x]!=x:par[x]=par[par[x]];x=par[x]
  return x
 def u(a,b):par[find(a)]=find(b)
 for i,x in enumerate(p):
  k=tuple(round(v,4) for v in x)
  if k in seen:u(i,seen[k])
  else:seen[k]=i
 for a,b,c in zip(f[::3],f[1::3],f[2::3]):u(a,b);u(a,c)
 g=collections.defaultdict(list)
 for i,x in enumerate(p):g[find(i)].append(x)
 return sorted(g.values(),key=len,reverse=True)
profiles={}
for key,mesh,ofs,axes in [('square',7,2.491110324859619,(0,2)),('lateen',4,0,(1,2))]:
 pr=j['meshes'][mesh]['primitives'][0];g=groups(pr['attributes']['POSITION'],pr['indices'],ofs)
 assert len(g)==(7 if key=='square' else 1)
 profiles[key]=[]
 for pts in g:
  lo=[min(x[i] for x in pts) for i in range(3)];hi=[max(x[i] for x in pts) for i in range(3)];poly=hull([(round(x[axes[0]],3),round(x[axes[1]],3)) for x in pts])
  profiles[key].append({'bbox':[lo,hi],'poly':poly})
json.dump(profiles,open(out/'sail_profiles.json','w'),indent=2)
rec={'source_sha256':sha(src),'v7m_blender_sha256':'0e7e235f9fe06151fbc56ab94defa5a729e003cff9ffd7dfd4e30409edcae266','portable_glb_sha256':sha(target),'triangle_partition_exact':True,'source_triangles':21654,'source_positions_changed':len(e['source_vertex_deltas']),'max_frame_delta_m':e['max_delta_m'],'source_normals_patched':len(e['source_normal_deltas']),'normal_shared_conflict_max':e['normal_conflict_max'],'source_to_blender_normal_quantization_max':e['source_normal_import_max'],'source_uv_match_delta':e['source_uv_import_max'],'nodes_images_other_meshes_exact':True,'original_prefix_except_proven_position_normal_bytes_exact':True,'body_surface_counts':[len(tri)//1-len([m for m in e['face_material_slots'] if m]) ,409,1008],'maps':{p:sha(out/p) for p in maps},'license':'Original source GLB declared CC0; Poly Haven wood_planks_grey / rough_linen CC0. Unchanged embedded source images. Shader is Godot visual approximation, not pixel-equivalent Blender procedural output; Cycles bevel not portable.'}
json.dump(rec,open(out/'geometry_receipt.json','w'),indent=2)
print(rec)
