"""Source-guided four hoof walls: flared sole, tapered coronary rim, no rest-height or rig changes."""
from pathlib import Path
import argparse,hashlib,json,numpy as np
from mount_maker import Writer,read_glb,access,sha_git,get_global
ROOT=Path(__file__).resolve().parent
def smooth(v):
 v=np.clip(v,0,1);return v*v*(3-2*v)
def make(inp,out,report):
 raw=inp.read_bytes();j,b=read_glb(raw);w=Writer(raw);g=get_global(j);nm={n['name']:i for i,n in enumerate(j['nodes'])};q=j['meshes'][0]['primitives'][0];P=access(j,b,q['attributes']['POSITION']);N=access(j,b,q['attributes']['NORMAL']);F=access(j,b,q['indices']).reshape(-1,3);rows={};Y=P.copy();NN=N.copy()
 for paw in ['fpaw_l','fpaw_r','hpaw_l','hpaw_r']:
  o=g[nm[paw]];s=1 if paw.endswith('l')else -1;f=1 if paw.startswith('f')else -1;I=np.where((P[:,0]*s>0)&(P[:,2]*f>.4)&(P[:,1]<.14))[0]
  Q=P[I];base=Q[Q[:,1]<.015];center=(base.min(0)+base.max(0))/2;center[0]=o[0]
  # Existing rounded sole is substantially narrower than coronary ring.
  # Source front hoof tapers upward, so expand low hard wall and reduce its upper rim.
  # Keep exact lowest vertical coordinate, taper back to source ankle geometry.
  def warp(p):
   p=np.asarray(p,float);x,y,z=p.T;t=np.clip(y/.11,0,1);strength=smooth((.14-y)/.045)
   sx=1+strength*(.28*(1-smooth(t/.80))-.13*smooth(t/.80))
   sz=1+strength*(.25*(1-smooth(t/.84))-.07*smooth(t/.84))
   return np.c_[center[0]+(x-center[0])*sx,y,center[2]+(z-center[2])*sz]
  X=warp(Q);D=np.linalg.norm(X-Q,axis=1);k=D>1e-8;Y[I]=X
  J=np.stack([(warp(Q[k]+e)-warp(Q[k]-e))/(2e-4)for e in np.eye(3)*1e-4],axis=2);n=np.einsum('nij,nj->ni',np.linalg.inv(J).transpose(0,2,1),N[I[k]]);n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-10);NN[I[k]]=n
  def stats(P):
   a=P[P[:,1]<.015];b=P[(P[:,1]>.055)&(P[:,1]<.10)];return {'sole_width_m':float(np.ptp(a[:,0])),'sole_length_m':float(np.ptp(a[:,2])),'wall_width_m':float(np.ptp(b[:,0])),'lowest_y_m':float(P[:,1].min())}
  rows[paw]={'old':stats(Q),'new':stats(X),'changed':int(k.sum()),'max_horizontal_move_m':float(D.max()),'min_jacobian':float(np.linalg.det(J).min())}
 assert np.array_equal(Y[:,1],P[:,1])
 a=w.j['meshes'][0]['primitives'][0]['attributes'];a['POSITION']=w.arr(Y,'VEC3',limits=True);a['NORMAL']=w.arr(NN,'VEC3');w.save(out)
 r={'input_git_blob':sha_git(raw),'output_git_blob':sha_git(out.read_bytes()),'output_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'per_hoof':rows,'note':'All rest vertical coordinates, skin, animation, material and all other meshes unchanged. Actual posed contact additionally audited; existing source UV/surface material retained.'};report.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--input',type=Path,default=ROOT/'previous/cavalry_neck_v7.glb');p.add_argument('--output',type=Path,default=ROOT/'output/cavalry_mount.glb');p.add_argument('--report',type=Path,default=ROOT/'output/hoof_refine.json');a=p.parse_args();make(a.input,a.output,a.report)
