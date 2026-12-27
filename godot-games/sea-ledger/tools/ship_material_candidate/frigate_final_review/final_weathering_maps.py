import json,struct,hashlib,io,copy
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
P=Path(__file__).parent
src=P/'frigate_geometry_v3_private.glb'
raw=src.read_bytes();assert hashlib.sha256(raw).hexdigest()=='899b2b2cdb040b7640e3a86913eb966fa75777ae11342d18fd46271a830f6249'
l=struct.unpack_from('<I',raw,12)[0];orig=json.loads(raw[20:20+l]);body=raw[28+l:];g=copy.deepcopy(orig)
wood={'hull_oak','hull_oak_2','hull_oak_3','stern_oak','deck_worn','deck_worn_2','deck_worn_3','painted_rail','trim_old_gold'}
def noise(rng,n,x,y):return np.asarray(Image.fromarray(np.uint8(rng.uniform(0,255,(y,x)))).resize((n,n),Image.Resampling.BICUBIC),dtype=np.float32)/255-.5
def png(a):
 b=io.BytesIO();Image.fromarray(a).save(b,format='PNG',optimize=True);return b.getvalue()
def stat(a,b):
 aa=a.astype(float);bb=b.astype(float);return {'source_mean_rgb':aa.mean((0,1)).round(3).tolist(),'finish_mean_rgb':bb.mean((0,1)).round(3).tolist(),'mean_abs_rgb_delta':float(np.mean(np.abs(aa-bb))),'changed_pixels':int(np.count_nonzero(np.any(a!=b,axis=2)))}
def imbytes(d):
 v=orig['bufferViews'][d['bufferView']];o=v.get('byteOffset',0);return body[o:o+v['byteLength']]
maps={};stats={}
for idx,im in enumerate(g['images']):
 name=im.get('name','');key=name.removeprefix('real_').removeprefix('rough_');color=name.startswith('real_');rough=name.startswith('rough_')
 if not (color or rough) or not (key in wood or key.startswith('seafaring_')):continue
 a=np.asarray(Image.open(io.BytesIO(imbytes(im))).convert('RGB'));n=a.shape[0];rng=np.random.default_rng(7127+idx*97);b=a.astype(float);canvas=key.startswith('seafaring_')
 if color and not canvas:
  lum=a.mean(2);gr=np.gradient(lum,axis=0);gr=np.clip(gr/3.5,-1.5,1.5)
  field=1.4*gr+noise(rng,n,5,165)*3.4+noise(rng,n,18,61)*2.8+noise(rng,n,9,13)*1.8
  b+=field[:,:,None]
  # A few low-contrast long fiber scuffs, deterministic and not black random blotches.
  im2=Image.fromarray(np.clip(b,0,255).astype('uint8'));d=ImageDraw.Draw(im2)
  for j in range(28):
   x=int(rng.integers(0,n-14));y=int(rng.integers(1,n-1));end=min(n-1,x+int(rng.integers(4,20)));p=b[y,x];c=tuple(int(q)for q in np.clip(p+rng.uniform(-5,7),0,255));d.line((x,y,end,y),fill=c,width=1)
  b=np.asarray(im2).copy()
 elif rough and not canvas:
  b[:,:,1]+=4.5+noise(rng,n,14,83)*4.8+noise(rng,n,35,26)*2.5
  b[:,:,1]=np.clip(b[:,:,1],0,250);b=np.clip(b,0,255).astype('uint8')
 elif color and canvas:
  Y,X=np.mgrid[0:n,0:n];x=X/(n-1);y=Y/(n-1)
  j=int(key[-1]);fade=np.zeros((n,n),float)
  for k in range(4):
   cx=(.17+.19*k+.071*j)%1;cy=.14+.13*((k+j)%3);sx=.13+.025*((k+j)%2);sy=.20+.035*j
   fade+=np.exp(-((x-cx)/sx)**2-((y-cy)/sy)**2)*(3.5+((j+k)%3)*1.7)
  fade*=.65+.4*(noise(rng,n,9,8)+.5)
  edge=np.minimum.reduce([x,1-x,y,1-y]);ef=np.exp(-edge*110)*(noise(rng,n,78,66)*7.5+1.0)
  field=fade+ef+noise(rng,n,65,31)*1.4;b+=field[:,:,None]
  # Optical fray at hem: short irregular fibers from existing UV boundary inward. No alpha/cutouts.
  im2=Image.fromarray(np.clip(b,0,255).astype('uint8'));d=ImageDraw.Draw(im2);count=0
  for side in range(4):
   for k in range(44+j*5):
    p=int(rng.integers(2,n-2));ln=int(rng.integers(2,9));offset=int(rng.integers(0,3))
    x0,y0,x1,y1=(p,offset,p+int(rng.integers(-1,2)),ln) if side==0 else (p,n-1-offset,p+int(rng.integers(-1,2)),n-1-ln) if side==1 else (offset,p,ln,p+int(rng.integers(-1,2))) if side==2 else (n-1-offset,p,n-1-ln,p+int(rng.integers(-1,2)))
    col=b[y0,x0]+rng.choice([-1,1],p=[.36,.64])*rng.uniform(5,14);d.line((x0,y0,x1,y1),fill=tuple(int(q)for q in np.clip(col,0,255)),width=1);count+=1
  b=np.asarray(im2).copy()
 elif rough and canvas:
  b[:,:,1]=np.clip(b[:,:,1]+2.6+noise(rng,n,61,43)*2.8,0,251);b=np.clip(b,0,255).astype('uint8')
 else:continue
 b=np.clip(b,0,255).astype('uint8');data=png(b);maps[im['bufferView']]=data
 (P/f'finish_{name}.png').write_bytes(data)
 if rough:Image.fromarray(b[:,:,1]).save(P/f'finish_blender_{name}.png',optimize=True)
 stats[name]=stat(a,b)
 if color and canvas:stats[name]['optical_hem_fiber_strokes']=count
 if rough:stats[name]['roughness_source_mean']=float(a[:,:,1].mean()/255);stats[name]['roughness_finish_mean']=float(b[:,:,1].mean()/255)
# Source normals unchanged; increase relief only modestly by material normal scale.
scales={}
for m in g['materials']:
 n=m['name'];normal=m.get('normalTexture')
 if not normal:continue
 if n in wood or n.startswith('seafaring_RIG_'):
  old=normal.get('scale',1.);new=round(old+(.035 if n.startswith('seafaring_RIG_') else .045),4);normal['scale']=new;scales[n]=[old,new]
# Rebuild binary in order of source buffer view offsets, preserving every non-image bytes exactly.
out=bytearray()
for i,v in sorted(enumerate(g['bufferViews']),key=lambda z:z[1].get('byteOffset',0)):
 old=orig['bufferViews'][i];off=old.get('byteOffset',0);d=maps.get(i,body[off:off+old['byteLength']])
 while len(out)%4:out.append(0)
 v['byteOffset']=len(out);v['byteLength']=len(d);out.extend(d)
while len(out)%4:out.append(0)
g['buffers'][0]['byteLength']=len(out);j=json.dumps(g,separators=(',',':')).encode();j+=b' '*((-len(j))%4)
result=struct.pack('<4sII',b'glTF',2,12+8+len(j)+8+len(out))+struct.pack('<II',len(j),0x4e4f534a)+j+struct.pack('<II',len(out),0x004e4942)+out
(P/'frigate_final_weathered_private.glb').write_bytes(result)
# Verify geometry accessors, names, image references, node transforms and all original nonimage buffer byte ranges.
for k in ['nodes','meshes','accessors','scenes','images','textures','samplers']:assert orig.get(k)==g.get(k)
exact=0
for i,v in enumerate(orig['bufferViews']):
 a=body[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']];n=g['bufferViews'][i];b=out[n['byteOffset']:n['byteOffset']+n['byteLength']]
 if i not in maps:assert a==b;exact+=1
assert all(set(m.keys())==set(n.keys())for m,n in zip(orig['materials'],g['materials']))
receipt={'status':'PRIVATE FINAL MATERIAL WEATHERING CANDIDATE; no runtime, geometry, weapon, alpha, UV or anchor changes','source_sha256':hashlib.sha256(raw).hexdigest(),'candidate_sha256':hashlib.sha256(result).hexdigest(),'candidate_bytes':len(result),'source_bytes':len(raw),'source_geometry_nodes':len(g['nodes']),'original_nonmodified_buffer_views_exact':exact,'changed_image_views':len(maps),'image_stats':stats,'normal_scale_changes':scales,'source_nodes_meshes_accessors_uv_material_refs_exact':True,'alpha_or_hole_changes':0,'material_only':'rougher timber grains and microscopic scuffs; optical hem fibers and localized UV-safe faded areas without actual cutout geometry'}
(P/'final_weathering_receipt.json').write_text(json.dumps(receipt,indent=2));print({k:receipt[k]for k in ['candidate_sha256','candidate_bytes','source_bytes','source_geometry_nodes','original_nonmodified_buffer_views_exact','changed_image_views']},flush=True)

