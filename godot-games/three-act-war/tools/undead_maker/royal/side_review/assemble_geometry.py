from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
from royal_maker import *
def assemble():
 j,b=read_glb(src('sword.glb'));q=j['meshes'][0]['primitives'][0];a=q['attributes'];P=access(j,b,a['POSITION']);N=access(j,b,a['NORMAL']);U0=access(j,b,a['TEXCOORD_0']);J=access(j,b,a['JOINTS_0']);W=access(j,b,a['WEIGHTS_0']);F=access(j,b,q['indices']).reshape(-1,3);B={j['nodes'][i]['name']:k for k,i in enumerate(j['skins'][0]['joints'])};gp=global_pos(j);pos={j['nodes'][i]['name']:gp[i]for i in j['skins'][0]['joints']}
 _,wd=np.unique((P*2e4).round(),axis=0,return_inverse=True);g=wd.ravel()[F];_,l=connected_components(coo_matrix((np.ones(len(g)*2),(np.r_[g[:,0],g[:,1]],np.r_[g[:,1],g[:,2]])),shape=(wd.max()+1,wd.max()+1)),False);lf=l[g[:,0]]
 m=Tagged(Atlas());keep={0,1,2,3,4,5,6,8,9,10,11,12,14,16,18,22,27,30,32,39,41,43,44,45}
 prop=P[np.unique(F[lf==0])];center=prop.mean(0);_,_,vt=np.linalg.svd(prop-center,full_matrices=False);D=vt[0]*np.sign(vt[0,2]);X=vt[1];axis=(prop-center)@D;cross=(prop-center)@X
 # Preserve existing grip/weapon source geometry & weights; map exact original royal sword art along real sword axis and proportion.
 def prop_uv(p):
  t=float((p-center)@D);u=float((p-center)@X);yy=np.interp(t,[-.394,-.338,-.148,-.113,-.027,.065,.43,.615],[24,86,213,242,295,337,810,995]);wx=np.interp(t,[-.394,-.338,-.148,-.113,-.027,.065,.43,.615],[.050,.027,.026,.120,.116,.050,.054,.003]);sx=np.interp(yy,[24,86,213,242,268,295,337,810,995],[2,22,21,129,153,131,39,29,2]);return m.a.pixel('prop',546+np.clip(u/max(.003,wx),-.96,.96)*sx,yy)
 cache={}
 for i,tri in enumerate(F):
  k=int(lf[i])
  if k not in keep:continue
  group='sword' if k==0 else 'hands' if k in (1,45)else 'boots' if k in (3,4,43,44)else 'base_body';m.mark(group);v=bview(N[tri].mean(0));new=[]
  for ii in tri:
   key=(int(ii),k,v)
   if key not in cache:
    p=P[ii];mat='metal2' if k in (1,45) else 'leather' if k in (3,4,43,44) else 'navy';uv=prop_uv(p) if k==0 else m.a.sample('metal2',p) if k in (1,45) else body_uv(m.a,v,p) if k in (6,9) else m.a.uv('base_exact',*U0[ii]);cache[key]=m.vert(p,N[ii],(J[ii],W[ii]),mat,uv)
   new.append(cache[key])
  m.tri(*new)
 helmet(m,B);armor(m,B,pos);p,n,uv,J,W,f,tags=m.final();assert len(f)<=16000;print('TRI',len(f),{x:int((tags==x).sum())for x in sorted(set(tags))},flush=True)

 return p,n,uv,J,W,f,tags
