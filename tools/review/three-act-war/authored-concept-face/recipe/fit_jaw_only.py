"""Bounded jaw-only fit, preserving the authored ears, eyes, brows and neck attachment."""
import hashlib,json
from pathlib import Path
import numpy as np
P=Path(__file__).parent;sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
assert sha(P/'head_m.glb')=='55d1e522a69a2adf04252229f6a285c61c15b38ab323f764f3675fea3c430231'
src=P.parent/'side-material-source'/'방패병_중립얼굴_고해상도원화.png';assert sha(src)=='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd'
d=json.loads((P/'mesh_source.json').read_text());names=['SuperHero_Male','Eyes','Eyebrows'];out={name:d[name] for name in names};m=d['SuperHero_Male'];v=np.array(m['vertices']);f=np.array(m['triangles']);x,y,z=v.T;S=133/(2*.0337761);row=289-S*(z-1.69857204)
def s(t):t=np.clip(t,0,1);return t*t*(3-2*t)
# Source jaw tip y540 vs base518, source profile chin noticeably more forward;
# modest partial 18px down, ~35px forward, 14% transverse only where lower facial skin exists.
# Source ear y288..419, mouth at419; no displacement upstream of y445 or below y600.
w=s((row-445)/70)*s((600-row)/80)*s((-y-.015)/.055)
u=v.copy();u[:,0]+=x*.14*w;u[:,1]-=.018*w;u[:,2]-=18/S*w
t=v[f];a=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]);t=u[f];b=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]);ra=np.linalg.norm(a,axis=1);rb=np.linalg.norm(b,axis=1);ratio=rb/ra;cos=np.sum(a*b,axis=1)/(ra*rb)
assert np.isfinite(ratio).all() and ratio.min()>.2 and ratio.max()<5 and cos.min()>0
assert np.array_equal(u[w==0],v[w==0]);out['SuperHero_Male']={**m,'vertices':u.tolist()}
(P/'fitted_jaw_only.json').write_text(json.dumps(out,separators=(',',':'))+'\n')
rec={'status':'HOLD_JAW_ONLY_GEOMETRY_REVIEW','source_sha256':sha(src),'cc0_head_sha256':sha(P/'head_m.glb'),'base_geometry_sha256':sha(P/'mesh_source.json'),'output_geometry_sha256':sha(P/'fitted_jaw_only.json'),'tool_sha256':sha(Path(__file__)),'changed_vertices':int(np.count_nonzero(w)),'total_skin_vertices':len(v),'max_displacement_m':float(np.linalg.norm(u-v,axis=1).max()),'skin_triangle_count':len(f),'min_area_ratio':float(ratio.min()),'max_area_ratio':float(ratio.max()),'min_rest_normal_cosine':float(cos.min()),'ears_eyes_brows_neck_attachment_exact':True,'all_triangle_indices_exact':True,'limits':'Approximate partial landmark morph, no hair/material/UV/rig/export/game, geometry and actual render only.'}
(P/'jaw_only_receipt.json').write_text(json.dumps(rec,indent=2)+'\n');print(rec)
