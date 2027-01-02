"""One bounded source-support-boundary correction; no new source or geometry."""
import numpy as np,json,struct,hashlib,copy,sys
from pathlib import Path
from PIL import Image
from scipy.ndimage import distance_transform_edt
P=Path(__file__).parent;BASE=P.parent/'triwar-retarget-review/shield.glb';out=P/'feathered';out.mkdir(exist_ok=True)
sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
assert sha(BASE)=='cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8'
l=np.load(P/'layout.npz');role=l['material_id'];chart=l['chart_id'];support=l['source_supported'];normal=np.asarray(Image.open(P/'maps/normal_estimated.png')).astype(np.float32);mr=np.asarray(Image.open(P/'maps/metallic_roughness_estimated.png')).astype(np.float32)
# Inward taper in each contiguous chart+declared material role, never invent
# detail on unsupported source or spread metal into neighbor material.
fade=np.zeros(support.shape,np.float32)
for c in np.unique(chart[support]):
 for r in np.unique(role[(chart==c)&support]):
  m=(chart==c)&(role==r)&support;yy,xx=np.nonzero(m)
  lo=(max(0,yy.min()-8),max(0,xx.min()-8));hi=(min(m.shape[0],yy.max()+9),min(m.shape[1],xx.max()+9));sl=np.s_[lo[0]:hi[0],lo[1]:hi[1]]
  dist=distance_transform_edt(m[sl]);t=np.clip((dist-1)/5,0,1);fade[sl]=np.maximum(fade[sl],(t*t*(3-2*t)).astype(np.float32))
# Restrained metal response and normal variation, 65% of original class response,
# blended to existing material0 roughness .72, metallic 0 at every unknown boundary.
weight=fade*.65
vec=normal/255*2-1;vec[:,:,:2]*=weight[:,:,None];vec[:,:,2]=1+(vec[:,:,2]-1)*weight;vec/=np.maximum(np.linalg.norm(vec,axis=2,keepdims=True),1e-8)
n=np.rint((vec*.5+.5)*255).astype(np.uint8);n[~support]=[128,128,255]
m=np.array([255,184,0],np.float32)[None,None,:]+(mr-np.array([255,184,0],np.float32)[None,None,:])*weight[:,:,None];m=np.rint(m).astype(np.uint8);m[~support]=[255,184,0]
Image.fromarray(n).save(out/'normal_estimated.png');Image.fromarray(m).save(out/'metallic_roughness_estimated.png')
sys.path.insert(0,str(P.parent/'pbr-integrated-review/tools/review/three-act-war/pbr-stage'));import material_atlas as pbr
def load(p):
 b=p.read_bytes();n=struct.unpack_from('<I',b,12)[0];return json.loads(b[20:20+n]),b[28+n:]
j,b=load(BASE);temp=out/'stage.glb';pbr.append_pbr(BASE,temp,out/'normal_estimated.png',out/'metallic_roughness_estimated.png');q,Q=load(temp)
newmat=copy.deepcopy(q['materials'][0]);newmat['name']='Scoped source-supported shield armor cloth PBR estimate tapered';q['materials'][0]=j['materials'][0];q['materials'].append(newmat)
r=json.loads((P/'receipt.json').read_text())
for i in r['target_mesh_ids']:
 for p in q['meshes'][i]['primitives']:p['material']=1
assert q['nodes']==j['nodes'] and q['skins']==j['skins'] and q['animations']==j['animations'] and q['accessors']==j['accessors'] and Q[:len(b)]==b
assert q['images'][0]==j['images'][0] and q['textures'][0]==j['textures'][0]
for i in range(len(j['meshes'])):
 mm=copy.deepcopy(q['meshes'][i])
 if i in r['target_mesh_ids']:
  for p in mm['primitives']:p['material']=0
 assert mm==j['meshes'][i]
js=json.dumps(q,separators=(',',':')).encode();js+=b' '*(-len(js)%4);dest=out/'shield_scope_pbr_feathered.glb';dest.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(Q))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(Q),b'BIN\0')+Q)
r.update({'previous_hard_boundary_glb_sha256':r['output_glb_sha256'],'output_glb_sha256':sha(dest),'output_glb_bytes':dest.stat().st_size,'normal_sha256':sha(out/'normal_estimated.png'),'metallic_roughness_sha256':sha(out/'metallic_roughness_estimated.png'),'taper_support':'inward 1–6 pixel smoothstep within same chart and role, never crosses unknown','strength_fraction':.65,'relief_after_taper_nonflat_texels':int(np.any(n[:,:,:2]!=128,axis=2).sum()),'normal_outside_support_flat':bool(np.all(n[~support]==[128,128,255]))})
(out/'receipt.json').write_text(json.dumps(r,indent=2));print(json.dumps(r,indent=2))
