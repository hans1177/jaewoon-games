"""Exact existing Jahazi canopy only optional visual replacement.
Original binary prefix and all unrelated JSON roles untouched. Reed photo proxy, not exact palm artifact.
"""
import pathlib,json,struct,hashlib,collections,math,numpy as np
from PIL import Image
p=pathlib.Path(__file__).resolve().parent
src=p/'original.glb';raw=src.read_bytes();sha=hashlib.sha256(raw).hexdigest()
assert sha=='174efc63159c113aa1b646f29690dd8d7cc4358666c990c2d88c014c90265934'
meta=json.loads((p/'source_receipt.json').read_text())
for row in meta['files']:
 b=(p/row['file']).read_bytes();assert hashlib.md5(b).hexdigest()==row['official_md5'] and hashlib.sha256(b).hexdigest()==row['sha256']
# Photo-derived subtle warm, used thatch; never claim genuine palm scan.
def lin(x):return np.where(x<=.04045,x/12.92,((x+.055)/1.055)**2.4)
def srgb(x):return np.where(x<=.0031308,x*12.92,1.055*np.power(np.clip(x,0,1),1/2.4)-.055)
def resize(x):
 return np.asarray(Image.fromarray(x.astype('float32'),mode='F').resize((256,256),Image.Resampling.LANCZOS)).copy()
def rs(x):return np.stack([resize(x[:,:,i]) for i in range(x.shape[2])],2)
def unit(x):return x/np.maximum(np.linalg.norm(x,axis=-1,keepdims=True),1e-8)
d=np.asarray(Image.open(p/'diffuse.jpg').convert('RGB')).astype(float)/255
d=srgb(np.clip(rs(lin(d))*np.array([1.50,1.22,.92])[None,None,:],0,1));Image.fromarray(np.round(d*255).astype('uint8')).save(p/'canopy_albedo.jpg',quality=92,subsampling=0)
n=np.asarray(Image.open(p/'nor_gl.png').convert('RGB')).astype(float)/127.5-1;n=unit(rs(n))
Image.fromarray(np.round((n*.5+.5)*255).astype('uint8')).save(p/'canopy_normal_gl.png',optimize=True)
r=np.asarray(Image.open(p/'rough.png')).astype(float)/65535;r=np.clip(resize(r),0,1)
orm=np.stack([np.ones_like(r),r,np.zeros_like(r)],2)
Image.fromarray(np.round(orm*255).astype('uint8')).save(p/'canopy_orm.png',optimize=True)
# parse original GLB
ln,t=struct.unpack_from('<II',raw,12);assert t==0x4e4f534a
j=json.loads(raw[20:20+ln]);bl,bt=struct.unpack_from('<II',raw,20+ln);assert bt==0x004e4942
original_bin=raw[28+ln:28+ln+bl];B=bytearray(original_bin)
assert j['nodes'][17]['mesh']==15 and j['nodes'][17]['name']=='jahazi Swahili jahazi makuti palm leaf roof'
q=j['meshes'][15]['primitives'][0];assert q['attributes']=={'POSITION':48} and q['indices']==49 and q['material']==12
def arr(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5125:'<u4',5123:'<u2'}[a['componentType']];n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
 return np.frombuffer(original_bin,dtype=dt,count=a['count']*n,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,n)
pos=arr(48).astype(float);tris=arr(49).reshape(-1,3).astype(int);assert pos.shape==(275,3) and len(tris)==480
def append_view(data,target=None):
 while len(B)%4:B.append(0)
 v={'buffer':0,'byteOffset':len(B),'byteLength':len(data)}
 if target:v['target']=target
 j.setdefault('bufferViews',[]).append(v);B.extend(data);return len(j['bufferViews'])-1
def accessor(data,typ,comp=5126,target=34962):
 a=np.asarray(data,dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[comp]);v=append_view(a.tobytes(),target)
 x={'bufferView':v,'componentType':comp,'count':len(a),'type':typ}
 if typ=='VEC3':x['min']=a.min(axis=0).tolist();x['max']=a.max(axis=0).tolist()
 j['accessors'].append(x);return len(j['accessors'])-1
# U across longitudinal y, V follows roof slope x; source vertical reeds run across canopy width.
# Source site 1K density 19px/cm implies ~0.50m scan width. Repeat four tiles across 2m.
uv=np.column_stack(((pos[:,1]-1.3)/.50,(pos[:,0]+1.0)/.50))
N=np.zeros_like(pos)
for f in tris:
 c=np.cross(pos[f[1]]-pos[f[0]],pos[f[2]]-pos[f[0]])
 for i in f:N[i]+=c
N=unit(N)
# Preserve original backward-facing winding (-Z); double-sided material flips on top visible face.
T0=np.tile([0.,1.,0.],(len(N),1));T0=unit(T0-N*np.sum(T0*N,axis=1)[:,None])
T=np.column_stack((T0,np.ones(len(N))))
q['attributes']['NORMAL']=accessor(N,'VEC3');q['attributes']['TEXCOORD_0']=accessor(uv,'VEC2');q['attributes']['TANGENT']=accessor(T,'VEC4')
# 68 exact directed boundary edges, add an inward/downward shallow visual border, not new roof silhouette.
# Original top and all positions/indices remain byte-exact. Thin edge only, no structural physics.
edge_count=collections.Counter(tuple(sorted((int(a),int(b)))) for f in tris for a,b in zip(f,np.roll(f,-1)))
directed=[(int(a),int(b)) for f in tris for a,b in zip(f,np.roll(f,-1)) if edge_count[tuple(sorted((int(a),int(b))))]==1]
assert len(directed)==68
ep=[];en=[];et=[];eu=[];ei=[];th=.014
for a,b in directed:
 A=pos[a];C=pos[b];down=np.array([0.,0.,-th]);t=unit((C-A)[None,:])[0];nor=unit(np.cross(C-A,down)[None,:])[0]
 offset=len(ep);ep.extend([A,C,C+down,A+down]);en.extend([nor]*4);et.extend([[*t,1.]]*4)
 # local small edge strip, directional photo fiber detail; avoid degenerate UV.
 span=float(np.linalg.norm(C-A))/.50;eu.extend([[0,0],[span,0],[span,th/.50],[0,th/.50]])
 ei.extend([offset,offset+1,offset+2,offset,offset+2,offset+3])
edge={'attributes':{'POSITION':accessor(ep,'VEC3'),'NORMAL':accessor(en,'VEC3'),'TEXCOORD_0':accessor(eu,'VEC2'),'TANGENT':accessor(et,'VEC4')},'indices':accessor(np.array(ei).reshape(-1),'SCALAR',5123,34963),'mode':4}
# Append exact texture payloads, no modification of existing images/materials.
j.setdefault('samplers',[]).append({'magFilter':9729,'minFilter':9987,'wrapS':10497,'wrapT':10497});sampler=len(j['samplers'])-1
def tex(name,mime):
 v=append_view((p/name).read_bytes());j.setdefault('images',[]).append({'name':name,'mimeType':mime,'bufferView':v})
 j.setdefault('textures',[]).append({'sampler':sampler,'source':len(j['images'])-1});return len(j['textures'])-1
a=tex('canopy_albedo.jpg','image/jpeg');n=tex('canopy_normal_gl.png','image/png');o=tex('canopy_orm.png','image/png')
mat={'name':'Optional aged thatch fibre proxy for makuti canopy','doubleSided':True,'pbrMetallicRoughness':{'baseColorTexture':{'index':a},'baseColorFactor':[1,1,1,1],'metallicFactor':0,'roughnessFactor':1,'metallicRoughnessTexture':{'index':o}},'normalTexture':{'index':n,'scale':.60}}
j['materials'].append(mat);q['material']=len(j['materials'])-1;edge['material']=q['material']
j['meshes'][15]['primitives'].append(edge)
while len(B)%4:B.append(0)
j['buffers'][0]['byteLength']=len(B);js=json.dumps(j,separators=(',',':')).encode()
while len(js)%4:js+=b' '
final=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(B))+struct.pack('<II',len(js),0x4e4f534a)+js+struct.pack('<II',len(B),0x004e4942)+B
(p/'canopy_candidate.glb').write_bytes(final)
r={'original_sha256':sha,'candidate_sha256':hashlib.sha256(final).hexdigest(),'original_bytes':len(raw),'candidate_bytes':len(final),'original_bin_prefix_exact':bytes(B[:len(original_bin)])==original_bin,'target_mesh':15,'target_node':17,'original_top_vertices':len(pos),'original_top_triangles':len(tris),'append_boundary_edge_triangles':len(ei)//3,'edge_thickness_local_units':th,'all_original_top_positions_indices_exact':True,'source_material_proxy':'reed thatch photo warm source-derived material; not palm species evidence','uv_direction':'U longitudinal local Y, V across curved width X, 0.50m/source repeat approximate','roughness_range':[float(r.min()),float(r.max())],'texture_bytes':{f:(p/f).stat().st_size for f in ['canopy_albedo.jpg','canopy_normal_gl.png','canopy_orm.png']}}
(p/'candidate_receipt.json').write_text(json.dumps(r,indent=2));print(r)
