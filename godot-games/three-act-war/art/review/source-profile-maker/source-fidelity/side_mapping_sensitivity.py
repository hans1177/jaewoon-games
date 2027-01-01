"""Review-only fixed recipe projection sensitivity and front occlusion; no geometry changes."""
import argparse,json
from pathlib import Path
import numpy as np
from PIL import Image
from source_fidelity import load_glb,projected_mask,project,metrics,polygon,sha

MAPPINGS={
 'body_lower_armor':(750,333),
 'v10_head_uv':(756,1.18*333),
 'neutral_head_uv':(768,333),
}
def ray_depth(mesh,view,x,y):
 # For a given projected pixel center, intersect actual indexed triangles.
 best=-np.inf
 for v,t in mesh:
  a=project(v,view)[t];z=v[t,2];p=np.array([x+.5,y+.5]);m0=a[:,1]-a[:,0];m1=a[:,2]-a[:,0];d=m0[:,0]*m1[:,1]-m0[:,1]*m1[:,0];ok=abs(d)>1e-10
  a,z,m0,m1,d=a[ok],z[ok],m0[ok],m1[ok],d[ok]
  u=p-a[:,0];w0=(u[:,0]*m1[:,1]-u[:,1]*m1[:,0])/d;w1=(m0[:,0]*u[:,1]-m0[:,1]*u[:,0])/d;w=np.column_stack([1-w0-w1,w0,w1]);mask=np.all(w>=-1e-9,axis=1)
  if mask.any():best=max(best,float(np.max(np.sum(w[mask]*z[mask],axis=1))))
 return None if not np.isfinite(best) else best*333

def main():
 a=argparse.ArgumentParser();a.add_argument('--source',type=Path,required=True);a.add_argument('--profile',type=Path,required=True);a.add_argument('--v10',type=Path,required=True);a.add_argument('--neutral',type=Path,required=True);a.add_argument('--receipt',type=Path,required=True);arg=a.parse_args()
 p=json.loads(arg.profile.read_text());size=Image.open(arg.source).size
 if sha(arg.source)!=p['source_sha256'] or list(size)!=p['source_size']:raise ValueError('source mismatch')
 source_head=polygon(size,p['views']['side']['head_polygon']);head=p['head_mesh_name'];data={}
 for role,file in [('v10',arg.v10),('neutral',arg.neutral)]:
  pin=sha(file)
  if pin not in p['candidate_sha256'] or not p['candidate_sha256'][pin].lower().startswith(role):raise ValueError('candidate mismatch')
  meshes=load_glb(file);rec={'sha256':pin,'side_views':{}}
  for k,(offset,scale) in MAPPINGS.items():
   view={'matrix':[[0,0,scale],[0,-333,0]],'offset':[offset,610]};raw=projected_mask(meshes,[head],size,view);rows={}
   for y in range(85,109):
    src=np.flatnonzero(source_head[y]);pr=np.flatnonzero(raw[y]);rows[str(y)]={'source_traced_boundary_x':int(src.max()),'projected_head_boundary_x':int(pr.max()),'delta_px':int(pr.max()-src.max())}
   landmark={}
   for name,(x,y) in p['views']['side']['face_profile_landmarks'].items():
    xs=np.flatnonzero(raw[y]);landmark[name]={'source_xy':[x,y],'projected_right_boundary_x':int(xs.max()),'delta_px':int(xs.max())-x}
   rec['side_views'][k]={'fixed_mapping':{'offset':offset,'scale':scale},'head_raw_trace':metrics(source_head,raw),'landmark_rows':landmark,'jaw_profile_rows':rows}
  rec['front_center_ray_x325']={}
  for y in range(96,111):
   hits=[(name,ray_depth(meshes[name],p['views']['front'],325,y)) for name in p['body_mesh_names']]
   hits=sorted([q for q in hits if q[1]!=None],key=lambda q:-q[1])
   rec['front_center_ray_x325'][str(y)]=[{'mesh':n,'depth_in_source_recipe_px':z} for n,z in hits]
  data[role]=rec
 out={'status':'DIAGNOSTIC_HOLD_NO_GEOMETRY_EDIT','source_sha256':sha(arg.source),'profile_sha256':sha(arg.profile),'tool_sha256':sha(Path(__file__)),'shared_projection_tool_sha256':sha(Path(__file__).with_name('source_fidelity.py')),'candidates':data,'limits':['The three fixed maps are source UV recipe mappings, not calibrated physical cameras. Head-specific maps intentionally separate, not combined geometry-camera claims.','Projected head row is maximum horizontal silhouette boundary, not semantic feature recognition.','Front ray intersects raw rest geometry at pixel center, no lighting or full model raster.','The chin-depth deficit is dominated by lower jaw termination into neck at row103 and chest occlusion from row101; no source-supported simple depth correction.','No new artwork/model edit/approval.']}
 with arg.receipt.open('x') as f:json.dump(out,f,indent=2);f.write('\n')
if __name__=='__main__':main()
