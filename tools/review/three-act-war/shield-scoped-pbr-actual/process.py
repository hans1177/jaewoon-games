"""Exact V10 scoped material detail proof. No new mesh or source texture."""
import ast,copy,hashlib,io,json,struct,sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import binary_erosion,distance_transform_edt,map_coordinates
P=Path(__file__).parent;BASE=P.parent/'triwar-retarget-review/shield.glb'
sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
assert sha(BASE)=='cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8'
assert sha(P/'source.zip')=='1e8b5c3efbfeeba087b8f329fa7215c40e9f57127ed6d8dcaaa03e07362f0b55'
assert sha(P/'shield.png')=='a664ea43d382de96130c06fcef975fcd5dd842d87d8a211c19726c1d486f45f6'
def load(p):
 b=p.read_bytes();n=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+n]);return j,b[28+n:]
j,b=load(BASE)
def view(j,b,i):
 x=j['bufferViews'][i];return b[x.get('byteOffset',0):x.get('byteOffset',0)+x['byteLength']]
atlasbytes=view(j,b,j['images'][0]['bufferView']);(P/'basecolor_exact.png').write_bytes(atlasbytes)
atlas=np.array(Image.open(io.BytesIO(atlasbytes)).convert('RGB'));source=np.array(Image.open(P/'shield.png').convert('RGB'))
H,W=atlas.shape[:2];assert (W,H)==(1536,1792)
DT={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'};K={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def a(i):
 ac=j['accessors'][i];v=j['bufferViews'][ac['bufferView']];n=K[ac['type']];dt=np.dtype(DT[ac['componentType']]);assert v.get('byteStride',n*dt.itemsize)==n*dt.itemsize
 return np.frombuffer(b,dtype=dt,count=ac['count']*n,offset=v.get('byteOffset',0)+ac.get('byteOffset',0)).reshape(-1,n)
# Scope only armor and cloth; keep all hands/head and all weapons and leather grips untouched.
target_ids=[i for i,m in enumerate(j['meshes']) if m['name'].startswith(('Chest armored','Layered shoulder','Bracer','Sleeved upper arm','Front fitted hip plate','Rear fitted hip plate','Knee and layered greave','Trousers','Waist and tabard'))]
# Actual occupied atlas pixels in scoped UV triangles. Reused source projections are allowed;
# no claims of UV non-overlap. Original UV bytes remain exact.
occ=np.zeros((H,W),bool);mesh_coverage={}
for i in target_ids:
 mask=Image.new('1',(W,H));d=ImageDraw.Draw(mask)
 for p in j['meshes'][i]['primitives']:
  uv=a(p['attributes']['TEXCOORD_0'])*[W,H];tri=a(p['indices']).reshape(-1,3)
  for f in tri:d.polygon([tuple(uv[k]) for k in f],fill=1)
 m=np.asarray(mask);occ|=m;mesh_coverage[j['meshes'][i]['name']]=int(m.sum())
def poly(p,erosion=2):
 m=Image.new('1',(1536,1024));ImageDraw.Draw(m).polygon(p,fill=1);return binary_erosion(np.asarray(m),iterations=erosion)
# Hand-traced regions on the visible source only. Color discrimination is a stated
# pigment/material hypothesis constrained to these source armor/sleeve regions.
regions=[
 ('chest_f',[(252,106),(400,106),(396,184),(380,239),(376,257),(269,257),(262,228),(252,195)]),
 ('chest_b',[(1145,107),(1286,107),(1286,187),(1268,249),(1165,249),(1147,203)]),
 ('shoulder_front_L',[(189,149),(244,111),(263,100),(291,158),(260,199),(185,202),(174,190)]),
 ('shoulder_front_R',[(365,151),(390,101),(416,112),(455,146),(473,191),(443,204),(386,198)]),
 ('shoulder_rear_L',[(1083,150),(1140,111),(1153,100),(1181,160),(1140,198),(1075,202)]),
 ('shoulder_rear_R',[(1272,158),(1294,100),(1320,112),(1367,145),(1388,198),(1328,204)]),
 ('bracer_front_L',[(145,231),(174,218),(202,247),(213,276),(159,315),(123,308),(121,292)]),
 ('bracer_front_R',[(446,239),(475,218),(499,232),(523,296),(514,311),(482,314),(436,273)]),
 ('bracer_rear_L',[(1037,227),(1060,220),(1092,250),(1098,273),(1057,313),(1018,310),(1012,300)]),
 ('bracer_rear_R',[(1338,244),(1370,219),(1392,231),(1424,299),(1415,312),(1383,313),(1334,273)]),
 ('hip_L',[(259,290),(290,295),(298,357),(278,374),(231,375),(233,350)]),
 ('hip_R',[(351,292),(387,289),(415,350),(417,376),(377,373),(356,353)]),
 ('rear_hip_L',[(1143,293),(1176,288),(1190,352),(1168,373),(1123,377),(1127,350)]),
 ('rear_hip_R',[(1247,291),(1284,289),(1318,350),(1315,378),(1272,372),(1253,355)]),
 ('sleeve_front_L',[(181,201),(231,184),(254,201),(239,233),(209,263),(178,239)]),
 ('sleeve_front_R',[(392,197),(444,187),(475,207),(466,240),(437,262),(405,235)]),
 ('sleeve_rear_L',[(1074,200),(1130,187),(1157,205),(1139,243),(1101,262),(1066,238)]),
 ('sleeve_rear_R',[(1276,198),(1324,185),(1370,209),(1363,242),(1327,262),(1294,235)]),
 ('tabard_f',[(294,302),(354,302),(365,394),(350,424),(326,443),(292,419),(286,394)]),
 ('tabard_b',[(1190,290),(1264,290),(1270,405),(1249,435),(1221,449),(1187,426),(1180,402)]),
]
union=np.zeros(source.shape[:2],bool);charts=np.full(source.shape[:2],-1,np.int32)
for k,(name,ps) in enumerate(regions):
 m=poly(ps,3);union|=m;charts[m]=k
# Explicit restricted pigment classes: silver neutral (not background, since
# source mask and UV occupancy both required), warm gold, dark navy cloth.
r,g,bl=source.astype(float).transpose(2,0,1)
roles=np.full(union.shape,-1,np.int32)
roles[union&(bl>r+4)&(bl>g+3)&(r<120)]=1
roles[union&(r>g+10)&(g>bl+14)&(r>103)]=2
roles[union&(np.maximum.reduce([r,g,bl])-np.minimum.reduce([r,g,bl])<35)&(r>65)&(bl>r-6)&(bl<240)]=0
# Top sheet is source projection with padded pixels. Only accept exact same RGB at same coordinate.
source_equal=np.all(atlas[:1024]==source,axis=2)
chart=np.full((H,W),-1,np.int32);role=np.full((H,W),-1,np.int32);support=np.zeros((H,W),bool)
support[:1024]=source_equal&(roles>=0)&occ[:1024]
chart[:1024][support[:1024]]=charts[support[:1024]]
role[:1024][support[:1024]]=roles[support[:1024]]
# Reconstruct existing measured chest tile offsets from pinned archive, not guessed atlas regions.
tilecalls=[x for x in ast.walk(ast.parse((P/'material_atlas_v6.py').read_text())) if isinstance(x,ast.Call) and isinstance(x.func,ast.Name) and x.func.id=='tile']
for call in tilecalls:
 try:name,rect,ps,offset=[ast.literal_eval(x) for x in call.args]
 except (ValueError,TypeError):continue
 if name not in ('chest_f','chest_b'):continue
 x0,y0,x1,y1=rect;ox,oy=offset;sl=np.s_[oy:oy+y1-y0,ox:ox+x1-x0];sr=np.s_[y0:y1,x0:x1]
 valid=poly(ps,2)[sr]&np.all(atlas[sl]==source[sr],axis=2)&(roles[sr]>=0)&occ[sl]
 support[sl]=valid;chart[sl][valid]=100+(0 if name=='chest_f' else 1);role[sl][valid]=roles[sr][valid]
# Actual wrapped trousers recipe reconstructed exactly; count only pixels where all
# weighted source-view bilinear samples are inside their traced navy polygons.
tree=ast.parse((P/'wrapped_material_v10.py').read_text())
assign={}
for s in tree.body:
 if isinstance(s,ast.Assign) and len(s.targets)==1 and isinstance(s.targets[0],ast.Name):
  try:assign[s.targets[0].id]=ast.literal_eval(s.value)
  except (ValueError,TypeError):pass
O=source.astype(float)
def navy_mask(ps):
 return poly(ps,2)&(O[:,:,2]>O[:,:,0]+3)&(O[:,:,2]>O[:,:,1]+2)&(O[:,:,0]<125)
def padded(m):
 _,ix=distance_transform_edt(~m,return_indices=True);return O[ix[0],ix[1]]
def sample(data,u,v):
 return np.stack([map_coordinates(data[:,:,k],[v.flatten(),u.flatten()],order=1,mode='nearest').reshape(u.shape) for k in range(3)],axis=-1)
wrap_diff={}
for si,s in enumerate(['L','R']):
 sign=1 if s=='L' else -1
 xf=lambda d:325+sign*d
 rings=[(xf(56),300,23,33,0),(xf(61),337,34,39,0),(xf(62),373,36,40,0),(xf(63),405,34,37,0),(xf(60),432,33,32,0),(xf(62),452,25,28,0)]
 mf=navy_mask(assign['frontpants'+s]);mb=navy_mask(assign['backpants'+s]);pf=padded(mf);pb=padded(mb)
 theta=np.linspace(0,np.pi*2,256)[None,:];q=np.linspace(0,len(rings)-1,256);rr=np.array(rings);ix=np.arange(len(rings));xx,zz,ww,dd,dc=[np.interp(q,ix,rr[:,k])[:,None] for k in range(5)]
 rs=[]
 for k in range(len(rings)):
  p0=rings[max(0,k-1)];p1=rings[min(len(rings)-1,k+1)];dx=p1[0]-p0[0];dz=p1[1]-p0[1];mag=np.hypot(dx,dz);rs.append((dz/mag,-dx/mag))
 rx=np.interp(q,ix,[r[0] for r in rs])[:,None];rz=np.interp(q,ix,[r[1] for r in rs])[:,None]
 u=xx+rx*ww*np.cos(theta);v=zz+rz*ww*np.cos(theta);ur=1218-(u-325)
 wf=(1-np.sin(theta))/2;wb=1-wf
 cf=sample(pf,u,v);cb=sample(pb,ur,v);col=np.uint8(np.clip(cf*wf[:,:,None]+cb*wb[:,:,None],0,255))
 sf=map_coordinates(mf.astype(float),[v.flatten(),u.flatten()],order=1,mode='constant',cval=0).reshape(u.shape)
 sb=map_coordinates(mb.astype(float),[v.flatten(),ur.flatten()],order=1,mode='constant',cval=0).reshape(u.shape)
 # actual source atlas exact matches before any PBR use, no changing the base color
 ox=si*3*256;sl=np.s_[1280:1536,ox:ox+256];eq=np.all(atlas[sl]==col,axis=2)
 wrap_diff[s]={'matching_texels':int(eq.sum()),'total_texels':int(eq.size)}
 valid=eq&occ[sl]&((wf<1e-6)|(sf>1-1e-6))&((wb<1e-6)|(sb>1-1e-6))
 support[sl]=valid;chart[sl][valid]=110+si;role[sl][valid]=1
# Every unknown texel baseline .72 roughness / 0 metallic, flat normal.
layout=P/'layout.npz';np.savez_compressed(layout,chart_id=chart,material_id=role,source_supported=support,occupied=occ,valid=occ)
sys.path.insert(0,str(P.parent/'pbr-integrated-review/tools/review/three-act-war/pbr-stage'))
import material_atlas as pbr
pbr.CLASSES['gilded_metal']=(.42,.85,.12)
classes={'0':'steel','1':'cloth','2':'gilded_metal'}
r=pbr.generate(P/'basecolor_exact.png',layout,classes,P/'maps')
# Existing single atlas PBR stage appends maps. Then clone that material for only
# named armor/cloth meshes: source material0 and all other mesh material bindings preserved.
tmp=P/'maps/stage.glb';stage=pbr.append_pbr(BASE,tmp,P/'maps/normal_estimated.png',P/'maps/metallic_roughness_estimated.png')
pj,pb=load(tmp);newmat=copy.deepcopy(pj['materials'][0]);newmat['name']='Scoped source-supported shield armor/cloth PBR estimate';pj['materials'][0]=j['materials'][0];pj['materials'].append(newmat)
for i in target_ids:
 for p in pj['meshes'][i]['primitives']:p['material']=1
assert pj['nodes']==j['nodes'] and pj['skins']==j['skins'] and pj['animations']==j['animations'] and pj['accessors']==j['accessors'] and pb[:len(b)]==b
for i in range(len(j['meshes'])):
 a0=copy.deepcopy(pj['meshes'][i])
 if i in target_ids:
  for p in a0['primitives']:p['material']=0
 assert a0==j['meshes'][i]
assert pj['images'][0]==j['images'][0] and pj['textures'][0]==j['textures'][0] and pj['materials'][0]==j['materials'][0]
js=json.dumps(pj,separators=(',',':')).encode();js+=b' '*(-len(js)%4)
out=P/'shield_scope_pbr.glb';out.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(pb))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(pb),b'BIN\0')+pb)
normal=np.array(Image.open(P/'maps/normal_estimated.png'))
assert np.all(normal[~support]==[128,128,255])
r.update({'scope':'actual V10 armor/cloth only; material estimates class-labelled from traced visible source pixel pigment; no fake microdetail or approval','source_sha256':sha(P/'shield.png'),'source_bundle_sha256':sha(P/'source.zip'),'base_glb_sha256':sha(BASE),'output_glb_sha256':sha(out),'base_glb_bytes':BASE.stat().st_size,'output_glb_bytes':out.stat().st_size,'original_bin_prefix_exact':True,'exact_all_mesh_geometry_uv_skin_animation_accessors':True,'original_albedo_bytes_exact':True,'non_target_material_binding_exact':True,'target_mesh_ids':target_ids,'target_mesh_names':[j['meshes'][i]['name'] for i in target_ids],'actual_uv_coverage_texels':int(occ.sum()),'source_supported_texels':int(support.sum()),'unknown_all_flat_normal':True,'wrap_matching_source_projection':wrap_diff,'texture_map_dimensions':[W,H],'scope_material_role_counts':{k:int((role==int(k)).sum()) for k in classes},'game_registration':False,'visual_approval':False})
(P/'receipt.json').write_text(json.dumps(r,indent=2));print(json.dumps(r,indent=2))
