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
# Source site 1K density 19px/cm implies ~0.50m scan width. V2 deliberate artistic 1m repeat for fibre readability (about two tiles across 2m).
uv=np.column_stack(((pos[:,1]-1.3)/1.0,(pos[:,0]+1.0)/1.0))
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
# Six overlapping narrow leaf-course relief strips within the verified source roof boundary.
# Source roof grid has 25 length rows and 11 width points, so interpolate its actual top.
# These are shallow decorative visual geometry, not structural/physical attachment revisions.
grid=pos.reshape(25,11,3)
assert np.allclose(grid[:,:,0],np.linspace(-1,1,11)[None,:],atol=1e-6)
def surf(x,jj):
 xs=grid[jj,:,0];k=int(np.clip(np.searchsorted(xs,x)-1,0,9));t=(x-xs[k])/(xs[k+1]-xs[k]);return grid[jj,k]*(1-t)+grid[jj,k+1]*t
lp=[];ln=[];lt=[];lu=[];li=[]
# Three shallow overlapping courses on each slope, irregular leaf edges inward only.
for xc in (-.78,-.52,-.26,.26,.52,.78):
 direction=1 if xc>0 else -1
 start=len(lp)
 for jj in range(1,24):
  # Actual local y sampled from existing mesh; no extended footprint.
  jitter=.008*math.sin(1.61*jj+xc*3)+.004*math.cos(2.3*jj)
  x0=xc+jitter;x1=x0+direction*.048
  A=surf(x0,jj);C=surf(x1,jj)
  # Lower exposed leaf edge rises just 8mm, top already curved by actual source.
  A=A+np.array([0,0,.002]);C=C+np.array([0,0,.008+.0016*math.sin(jj*1.9)])
  lp.extend([A,C,C-np.array([0,0,.007])])
  # Texture mapping matches top and uses slight source-patch offset per course only.
  lu.extend([[(A[1]-1.3),A[0]+1.0],[(C[1]-1.3),C[0]+1.0],[(C[1]-1.3),C[0]+1.0+.014]])
 for jj in range(22):
  i=start+jj*3;k=i+3
  # upper band plus visible drop edge, clockwise orientation matches original where possible.
  li.extend([i,k,i+1,k,k+1,i+1,i+1,k+1,i+2,k+1,k+2,i+2])
lp=np.asarray(lp);lu=np.asarray(lu);lf=np.asarray(li).reshape(-1,3)
LN=np.zeros_like(lp)
for f in lf:
 c=np.cross(lp[f[1]]-lp[f[0]],lp[f[2]]-lp[f[0]])
 for i in f:LN[i]+=c
LN=unit(LN);TT0=np.tile([0.,1.,0.],(len(LN),1));TT0=unit(TT0-LN*np.sum(TT0*LN,axis=1)[:,None]);TT=np.column_stack((TT0,np.ones(len(LN))))
layer={'attributes':{'POSITION':accessor(lp,'VEC3'),'NORMAL':accessor(LN,'VEC3'),'TEXCOORD_0':accessor(lu,'VEC2'),'TANGENT':accessor(TT,'VEC4')},'indices':accessor(np.array(li).reshape(-1),'SCALAR',5123,34963),'mode':4}
# Append exact texture payloads, no modification of existing images/materials.
j.setdefault('samplers',[]).append({'magFilter':9729,'minFilter':9987,'wrapS':10497,'wrapT':10497});sampler=len(j['samplers'])-1
def tex(name,mime):
 v=append_view((p/name).read_bytes());j.setdefault('images',[]).append({'name':name,'mimeType':mime,'bufferView':v})
 j.setdefault('textures',[]).append({'sampler':sampler,'source':len(j['images'])-1});return len(j['textures'])-1
a=tex('canopy_albedo.jpg','image/jpeg');n=tex('canopy_normal_gl.png','image/png');o=tex('canopy_orm.png','image/png')
mat={'name':'Optional aged thatch fibre proxy for makuti canopy','doubleSided':True,'pbrMetallicRoughness':{'baseColorTexture':{'index':a},'baseColorFactor':[1,1,1,1],'metallicFactor':0,'roughnessFactor':1,'metallicRoughnessTexture':{'index':o}},'normalTexture':{'index':n,'scale':.28}}
j['materials'].append(mat);q['material']=len(j['materials'])-1;edge['material']=q['material'];layer['material']=q['material']
j['meshes'][15]['primitives'].append(edge);j['meshes'][15]['primitives'].append(layer)
while len(B)%4:B.append(0)
j['buffers'][0]['byteLength']=len(B);js=json.dumps(j,separators=(',',':')).encode()
while len(js)%4:js+=b' '
final=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(B))+struct.pack('<II',len(js),0x4e4f534a)+js+struct.pack('<II',len(B),0x004e4942)+B
(p/'canopy_candidate_v2.glb').write_bytes(final)
r={'original_sha256':sha,'candidate_sha256':hashlib.sha256(final).hexdigest(),'original_bytes':len(raw),'candidate_bytes':len(final),'original_bin_prefix_exact':bytes(B[:len(original_bin)])==original_bin,'target_mesh':15,'target_node':17,'original_top_vertices':len(pos),'original_top_triangles':len(tris),'append_boundary_edge_triangles':len(ei)//3,'append_overlap_course_triangles':len(li)//3,'course_count':6,'max_course_relief':.0096,'edge_thickness_local_units':th,'all_original_top_positions_indices_exact':True,'source_material_proxy':'reed thatch photo warm source-derived material; not palm species evidence','uv_direction':'U longitudinal local Y, V across curved width X, 1.0m interpreted repeat for visible fibre readability (source 0.5m; not exact scale)','roughness_range':[float(r.min()),float(r.max())],'texture_bytes':{f:(p/f).stat().st_size for f in ['canopy_albedo.jpg','canopy_normal_gl.png','canopy_orm.png']}}
(p/'candidate_receipt.json').write_text(json.dumps(r,indent=2));print(r)
