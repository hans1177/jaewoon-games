"""Modest source-characteristic jaw/alar morph in isolated head; exact other payloads."""
import hashlib,json,struct
from pathlib import Path
import numpy as np
P=Path(__file__).parent;src=P.parent/'hair_refined_exact_face_review.glb';raw=src.read_bytes();sha=lambda x:hashlib.sha256(x).hexdigest()
assert sha(raw)=='e16182efcd4540bea994887e4ba42b8b0a9605d827802c801f44075f7391928c'
art=P.parents[3]/'side-material-source'/'방패병_중립얼굴_고해상도원화.png'
assert sha(art.read_bytes())=='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd'
n=struct.unpack_from('<I',raw,12)[0];j=json.loads(raw[20:20+n]);off=28+n;out=bytearray(raw)
def acc(i,b):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];d=np.dtype({5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']]);cols={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
 start=off+v.get('byteOffset',0)+a.get('byteOffset',0);stride=v.get('byteStride',cols*d.itemsize)
 return np.ndarray((a['count'],cols),dtype=d,buffer=b,offset=start,strides=(stride,d.itemsize)),start,stride,cols*d.itemsize
node=next(x for x in j['nodes'] if x['name']=='SuperHero_Male');p=j['meshes'][node['mesh']]['primitives'][0]
v,*_=acc(p['attributes']['POSITION'],raw);normal,*_=acc(p['attributes']['NORMAL'],raw);f,*_=acc(p['indices'],raw);f=f.reshape(-1,3);v=v.astype(float);normal=normal.astype(float)
S=133/(2*.0337761);row=289-S*(v[:,1]-1.69857204);x=v[:,0];z=v[:,2]
def s(a):a=np.clip(a,0,1);return a*a*(3-2*a)
# Source front jaw trace cue interior: x~246/515 at y483 and x275/486 at y516.
# User wants characteristic strong square lower jaw, not exact source geometry. Move only
# lower lateral facial region from rows440–570, front half-depth, no ear or neck base.
jaw=s((row-440)/34)*s((570-row)/45)*s((z+.003)/.045)*s((abs(x)-.012)/.027)
dx=np.sign(x)*.009*jaw
# Modestly broader alar/lower nose, no bridge/eye/lash or mouth displacement.
nose=s((row-342)/11)*s((397-row)/15)*s((z-.067)/.023)*s((.034-abs(x))/.014)
dx+=x*.14*nose
u=v.copy();u[:,0]+=dx;u[:,1]-=.0015*jaw
# Keep all facial vertices outside local support exactly; cast to original float32.
u=u.astype('<f4');old=v.astype('<f4')
assert np.array_equal(u[(jaw==0)&(nose==0)],old[(jaw==0)&(nose==0)])
assert np.max(np.linalg.norm(u-old,axis=1))<.01
a=v[f];b=u[f].astype(float);n0=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]);n1=np.cross(b[:,1]-b[:,0],b[:,2]-b[:,0]);r0=np.linalg.norm(n0,axis=1);r1=np.linalg.norm(n1,axis=1);ratio=r1/r0;cos=np.sum(n0*n1,axis=1)/(r0*r1)
assert ratio.min()>.5 and ratio.max()<2 and cos.min()>.7
# Rotate each existing artist normal by the actual welded geometry normal delta,
# retaining authored shading detail and exact normals wherever the geometry normal did not change.
_,first,inv=np.unique(np.round(v,7),axis=0,return_index=True,return_inverse=True)
g0=np.zeros((len(first),3));g1=np.zeros_like(g0)
for c in range(3):np.add.at(g0,inv[f[:,c]],n0);np.add.at(g1,inv[f[:,c]],n1)
g0/=np.maximum(np.linalg.norm(g0,axis=1)[:,None],1e-15);g1/=np.maximum(np.linalg.norm(g1,axis=1)[:,None],1e-15)
a0=g0[inv];a1=g1[inv];cross=np.cross(a0,a1);dot=np.sum(a0*a1,axis=1);changed=np.linalg.norm(cross,axis=1)>1e-9
assert np.min(dot)>.85
N=normal.copy();k=cross[changed];p0=normal[changed];N[changed]=p0+np.cross(k,p0)+np.cross(k,np.cross(k,p0))/(1+dot[changed,None]);N[changed]/=np.linalg.norm(N[changed],axis=1)[:,None];N=N.astype('<f4')
allowed=set()
for semantic,values in [('POSITION',u),('NORMAL',N)]:
 y,start,stride,width=acc(p['attributes'][semantic],out)
 for i in range(len(y)):allowed.update(range(start+i*stride,start+i*stride+width))
 y[:]=values
# Head extents still the original ears/skull/neck extrema; do not rewrite GLB JSON.
A=j['accessors'][p['attributes']['POSITION']];assert np.max(np.abs(u.min(0)-A['min']))<1e-7 and np.max(np.abs(u.max(0)-A['max']))<1e-7
changed_bytes={i for i,(a,b) in enumerate(zip(raw,out)) if a!=b};assert changed_bytes and changed_bytes<=allowed
# Continuous geometric cue measurement across triangle intersections at image rows.
# Restrict frontal depth to >.028m, excludes rear neck and internal head surfaces.
def width_on_row(V,y):
 q=V[f];Y=1.69857204-(y-289)/S;xs=[]
 for t in q:
  for i,k in [(0,1),(1,2),(2,0)]:
   aa,bb=t[i],t[k]
   if (aa[1]-Y)*(bb[1]-Y)<=0 and abs(bb[1]-aa[1])>1e-10:
    pt=aa+(bb-aa)*(Y-aa[1])/(bb[1]-aa[1])
    if pt[2]>.028:xs.append(pt[0]*S+381.5)
 return None if not xs else [float(min(xs)),float(max(xs))]
cue={str(y):{'source_drawn_jaw_cue_x':xv,'baseline_front_depth_slice_x':width_on_row(v,y),'variant_front_depth_slice_x':width_on_row(u.astype(float),y)} for y,xv in [(460,[237,525]),(483,[246,515]),(500,[260,504]),(516,[275,486]),(533,[310,454])]}
dest=P/'identity_cues_review.glb';dest.write_bytes(out)
rec={'status':'IDENTITY_CUES_VISUAL_REVIEW_HOLD','source_art_sha256':sha(art.read_bytes()),'clean_input_glb_sha256':sha(raw),'output_glb_sha256':sha(out),'changed_head_position_vertices':int(np.sum(np.linalg.norm(u-old,axis=1)>0)),'changed_local_normal_vertices':int(changed.sum()),'max_displacement_m':float(np.linalg.norm(u-old,axis=1).max()),'area_ratio_min':float(ratio.min()),'area_ratio_max':float(ratio.max()),'min_rest_face_normal_cosine':float(cos.min()),'jaw_depth_slice_cues':cue,'all_other_mesh_texture_material_uv_indices_bytes_exact':True,'only_head_position_normal_buffers_changed':True,'nose_width_factor_peak':.14,'limits':'Source drawn jaw cue is approximate interior contour, depth-slice geometry comparison is not calibrated photograph or exact jaw silhouette. Eye/lash/brow/hair locked, no game, full rig or commercial approval.'}
(P/'identity_receipt.json').write_text(json.dumps(rec,indent=2)+'\n');print(rec)
