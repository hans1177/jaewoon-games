import sys,pathlib,hashlib,struct,io,json,copy
import numpy as np
from PIL import Image,ImageDraw
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
sha=lambda b:hashlib.sha256(b).hexdigest()
PIN="82a8bd7690c333e51b23b324f1c15eb2ea39bc244468b0a9b3fa199bcd5ecd2d"
SOURCE="8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c"
LINEAGE="dfa93afd06993549d6cf5f74497bcb480045d8d79dc6a6c66ac0012d7649ce63"
inp,lineage,source,out=map(pathlib.Path,sys.argv[1:5]);raw=inp.read_bytes();assert sha(raw)==PIN and sha(lineage.read_bytes())==LINEAGE and sha(source.read_bytes())==SOURCE and not out.exists()
D=json.loads(lineage.read_text());assert D['neutral_review_glb_sha256']==PIN
n,_=struct.unpack_from('<II',raw,12);j=json.loads(raw[20:20+n]);b=raw[28+n:];orig=copy.deepcopy(j);B=bytearray(b);mesh=j['meshes'][6];p=mesh['primitives'][0];assert mesh['name']=='CC0 fitted head' and len(mesh['primitives'])==1 and p['material']==0
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']];c={'VEC3':3,'SCALAR':1,'VEC4':4,'VEC2':2}[a['type']]
 return np.frombuffer(b,dt,count=a['count']*c,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
A={k:acc(i) for k,i in p['attributes'].items()};V=A['POSITION'];F=acc(p['indices']).reshape(-1,3);uv=A['TEXCOORD_0']*np.array([1536,1792]);q,iv=np.unique(V,axis=0,return_inverse=True);f=iv[F];edges=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]);nc,lab=connected_components(coo_matrix((np.ones(len(edges)),(edges[:,0],edges[:,1])),shape=(len(q),len(q))),directed=False);lab=lab[iv];assert nc==3 and np.all(lab[F]==lab[F][:,:1])
source_groups={};group=None
for l in source.read_text().splitlines():
 t=l.split()
 if not t:continue
 if t[0]=='g':group=t[1]
 if t[0]=='f' and group in ('helper-l-eye','helper-r-eye'):source_groups.setdefault(group,set()).update(int(x.split('/')[0])-1 for x in t[1:])
assert len(D['exported_uv_vertex_to_decimated_vertex'])==len(V);roles={}
for c in range(nc):
 ids=np.flatnonzero(lab==c);w=[D['decimated_vertex_source_weights'][D['exported_uv_vertex_to_decimated_vertex'][i]] for i in ids];src=set(s for a in w for s,k in a)
 if any(src==v for v in source_groups.values()):
  name=next(k for k,v in source_groups.items() if src==v);assert all(len(a)==1 and a[0][1]==1 for a in w) and len(src)==72;roles[name]=c
 else:
  assert all(not src&v for v in source_groups.values());roles['skin']=c
assert set(roles)=={'skin','helper-l-eye','helper-r-eye'}
# Original albedo iris color heuristic and triangle UV footprint; overlap is not a visibility test.
iview=j['bufferViews'][j['images'][0]['bufferView']];atlas=np.asarray(Image.open(io.BytesIO(b[iview['byteOffset']:iview['byteOffset']+iview['byteLength']])).convert('RGB')).astype(int)
overlap={}
for role,x in [('helper-r-eye',311),('helper-l-eye',339)]:
 roi=(x-7,52,x+8,67);masks={}
 for rr in ['skin',role]:
  m=Image.new('1',(15,15));dr=ImageDraw.Draw(m)
  for t in F[lab[F[:,0]]==roles[rr]]:
   if uv[t,0].max()<roi[0] or uv[t,0].min()>roi[2] or uv[t,1].max()<roi[1] or uv[t,1].min()>roi[3]:continue
   dr.polygon([tuple(v) for v in uv[t]-[roi[0],roi[1]]],fill=1)
  masks[rr]=np.asarray(m).astype(bool)
 pix=atlas[roi[1]:roi[3],roi[0]:roi[2]];blue=(pix[:,:,2]>pix[:,:,0]+8)&(pix[:,:,2]>pix[:,:,1]+4)
 overlap[role]={'roi':roi,'blue_heuristic_pixels':int(blue.sum()),'globe_blue_pixels':int((blue&masks[role]).sum()),'skin_blue_pixels':int((blue&masks['skin']).sum()),'shared_blue_pixels':int((blue&masks[role]&masks['skin']).sum()),'shared_uv_footprint_pixels':int((masks[role]&masks['skin']).sum())}
def append(a,target):
 while len(B)%4:B.append(0)
 j['bufferViews'].append({'buffer':0,'byteOffset':len(B),'byteLength':a.nbytes,'target':target});B.extend(a.tobytes());return len(j['bufferViews'])-1
def replace(old,a,target):
 x=copy.deepcopy(j['accessors'][old]);x['bufferView']=append(a,target);x.pop('byteOffset',None);x['count']=len(a)
 if 'min' in x:x['min']=a.min(0).tolist()
 if 'max' in x:x['max']=a.max(0).tolist()
 j['accessors'].append(x);return len(j['accessors'])-1
parts=[];stats={};used=[];triorder=[]
for role in ['skin','helper-r-eye','helper-l-eye']:
 c=roles[role];tidx=np.flatnonzero(lab[F[:,0]]==c);tris=F[tidx];ids=np.unique(tris);remap=np.full(len(V),-1,dtype=int);remap[ids]=np.arange(len(ids));newidx=remap[tris].astype('<u2');assert np.array_equal(ids[newidx],tris)
 material=0
 if role!='skin':
  mat=copy.deepcopy(j['materials'][0]);mat['name']='Source eye globe '+role+' REVIEW';mat['pbrMetallicRoughness']['roughnessFactor']=.28;mat['pbrMetallicRoughness']['metallicFactor']=0
  j['materials'].append(mat);material=len(j['materials'])-1
 attrs={k:replace(p['attributes'][k],np.ascontiguousarray(a[ids]),34962) for k,a in A.items()}
 parts.append({'attributes':attrs,'indices':replace(p['indices'],newidx.reshape(-1,1),34963),'material':material,'mode':4})
 used.extend(ids.tolist());triorder.extend(tidx.tolist());stats[role]={'vertices':len(ids),'unique_positions':len(np.unique(V[ids],axis=0)),'triangles':len(tris),'roughness':.72 if role=='skin' else .28,'material_index':material}
assert sorted(used)==list(range(len(V))) and sorted(triorder)==list(range(len(F)))
mesh['primitives']=parts
assert bytes(B[:len(b)])==b and j['nodes']==orig['nodes'] and j['skins']==orig['skins'] and j['animations']==orig['animations'] and j['images']==orig['images'] and j['textures']==orig['textures'] and j['materials'][0]==orig['materials'][0] and all(a==c for i,(a,c) in enumerate(zip(j['meshes'],orig['meshes'])) if i!=6)
while len(B)%4:B.append(0)
j['buffers'][0]['byteLength']=len(B);js=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*((-len(js))%4)
out.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(js)+len(B))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(B),b'BIN\x00')+B)
r={'status':'HOLD_SOURCE_EYE_MATERIAL_TECHNICAL_ONLY','input_sha256':PIN,'output_sha256':sha(out.read_bytes()),'source_lineage_sha256':LINEAGE,'source_base_sha256':SOURCE,'head_primitives_before':1,'head_primitives_after':3,'head_total_vertices_exact':len(V),'head_triangles_exact':len(F),'source_vertex_attribute_bytes_preserved_by_subset':True,'oriented_triangles_exact':True,'base_binary_prefix_exact':True,'original_skin_nodes_animations_exact':True,'original_images_textures_exact':True,'nonhead_meshes_exact':30,'parts':stats,'source_iris_uv_overlap':overlap,'measure_note':'UV triangle raster footprint and blue-color heuristic are not visibility/iris segmentation proof. No iris/gaze painting or generated detail. Standard dielectric PBR roughness only.','visual_approval':False,'game_registration':False}
pathlib.Path('eye-material-receipt.json').write_text(json.dumps(r,indent=2));print(json.dumps(r,indent=2))

