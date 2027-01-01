"""Bounded closed-cap V-neck trial; diagnostics only, no exported or registered model."""
import argparse,json
from pathlib import Path
import numpy as np
from PIL import Image
from source_fidelity import load_glb,sha
from side_mapping_sensitivity import ray_depth
def main():
 a=argparse.ArgumentParser();a.add_argument('--source',type=Path,required=True);a.add_argument('--profile',type=Path,required=True);a.add_argument('--neutral',type=Path,required=True);a.add_argument('--receipt',type=Path,required=True);arg=a.parse_args()
 p=json.loads(arg.profile.read_text())
 if sha(arg.source)!=p['source_sha256'] or list(Image.open(arg.source).size)!=p['source_size']:raise ValueError('source mismatch')
 if not p['candidate_sha256'].get(sha(arg.neutral),'').startswith('neutral'):raise ValueError('neutral candidate mismatch')
 m=load_glb(arg.neutral);name='Chest armored tunic outer breastplate';base,f=m[name][0];v=base.copy()
 x=333*v[:,0];y=610-333*v[:,1];z=333*v[:,2]
 radii=np.interp(y,[101,119,138,175],[35,67,84,76]);facing=(z>0)&(y<175);equiv=35*abs(x)/radii
 # Source front gold lip at center~134, x±7~122, ±14~116, ±20~113, ±25~111, ±30~107, ±35~101.
 # Fixed original station radii; back/seating and all geometry below row175 unchanged.
 trace_x=[0,7,14,20,25,30,35];trace_y=[134,122,116,113,111,107,101]
 target=np.interp(equiv,trace_x,trace_y);shift=np.where(facing,(target-101)*np.maximum(0,(175-y)/74),0)
 v[:,1]-=shift/333
 old=base[f];new=v[f];n0=np.cross(old[:,1]-old[:,0],old[:,2]-old[:,0]);n1=np.cross(new[:,1]-new[:,0],new[:,2]-new[:,0]);ar=np.linalg.norm(n1,axis=1)/np.linalg.norm(n0,axis=1);cos=np.sum(n0*n1,axis=1)/(np.linalg.norm(n0,axis=1)*np.linalg.norm(n1,axis=1))
 m[name]=[(v,f)];view=p['views']['front'];rays={}
 for y0 in range(96,137):
  hits=[(n,ray_depth(m[n],view,325,y0)) for n in p['body_mesh_names']];hits=sorted([q for q in hits if q[1]!=None],key=lambda q:-q[1]);rays[str(y0)]=[{'mesh':n,'depth_source_recipe_px':z} for n,z in hits]
 out={'status':'HOLD_EXISTING_SOLID_CAP_OCCLUDES_NECK','source_sha256':sha(arg.source),'neutral_input_sha256':sha(arg.neutral),'profile_sha256':sha(arg.profile),'tool_sha256':sha(Path(__file__)),'scope':'in-memory only, one fixed front V trace using existing ring station radius and preserving rear/other mesh arrays. No GLB output, material or rig changes, no screenshot.','front_gold_lip_trace_offset_x':trace_x,'front_gold_lip_trace_y':trace_y,'moved_existing_vertices':int(np.count_nonzero(shift>.001)),'max_displacement_m':float(shift.max()/333),'area_ratio_min':float(ar.min()),'area_ratio_max':float(ar.max()),'rest_normal_cos_min':float(cos.min()),'trial_front_center_rays':rays,'finding':'Moving the existing solid top cap exposes head center through row104, but cap spans to rear and starts blocking neck from105; source head trace through108 and neck visible below. Full solution requires hollow collar/neck-seat topology and source-supported side coverage/hidden thickness; no automatic candidate accepted.'}
 with arg.receipt.open('x') as f:json.dump(out,f,indent=2);f.write('\n')
if __name__=='__main__':main()
