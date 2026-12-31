"""Measure localized garment clearance on an existing native Godot rig.
Experimental source-only offline candidate; no automatic production activation.
"""
from pathlib import Path
import numpy as np, json,struct,hashlib
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
import argparse
def parse_args():
 ap=argparse.ArgumentParser();ap.add_argument('--people',type=Path,required=True);ap.add_argument('--poses',type=Path,required=True);ap.add_argument('--output',type=Path,required=True);ap.add_argument('--outer',default='caftan');ap.add_argument('--trim',default='caftan_trim');ap.add_argument('--under',default='doublet');ap.add_argument('--component-center-m',type=float,default=.10,help='minimum absolute lateral center of intended welded seam loop');ap.add_argument('--clearance-mm',type=float,default=2);ap.add_argument('--cap-mm',type=float,default=25);arg=ap.parse_args()
 if not (0<arg.clearance_mm<=5 and 0<arg.cap_mm<=35 and arg.component_center_m>=0):raise SystemExit('bounded local fitting only')
 arg.output.mkdir(parents=True,exist_ok=True)
 return arg

def read_model(path):
 b=path.read_bytes();n=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+n]);b=b[n+28:]
 def rd(i):
  a=j['accessors'][i];d={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']];w={'VEC3':3,'VEC2':2,'VEC4':4,'SCALAR':1,'MAT4':16}[a['type']]
  out=np.zeros((a['count'],w),dtype=d)
  if 'bufferView' in a:
   v=j['bufferViews'][a['bufferView']];
   if v.get('byteStride',w*np.dtype(d).itemsize)!=w*np.dtype(d).itemsize:raise ValueError('Interleaved accessor must be decoded before fitting')
   out=np.frombuffer(b,d,a['count']*w,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,w).copy()
  if 'sparse' in a:
   sp=a['sparse'];si=sp['indices'];sv=sp['values'];iv=j['bufferViews'][si['bufferView']];vv=j['bufferViews'][sv['bufferView']];dt={5121:'u1',5123:'<u2',5125:'<u4'}[si['componentType']];ii=np.frombuffer(b,dt,sp['count'],iv.get('byteOffset',0)+si.get('byteOffset',0));out[ii]=np.frombuffer(b,d,sp['count']*w,vv.get('byteOffset',0)+sv.get('byteOffset',0)).reshape(-1,w)
  if a.get('normalized',False) and np.issubdtype(out.dtype,np.integer):out=out.astype(np.float32)/np.iinfo(out.dtype).max
  return out
 def mesh(name):
  node=next(q for q in j['nodes'] if q.get('name')==name);m=j['meshes'][node['mesh']];p=m['primitives'][0];attrs=p['attributes'];v=rd(attrs['POSITION']);return dict(name=name,v=v,n=rd(attrs['NORMAL']),f=rd(p['indices']).reshape(-1,3),joints=rd(attrs['JOINTS_0']),weights=rd(attrs['WEIGHTS_0']),targets={k:rd(t['POSITION']) for k,t in zip(m.get('extras',{}).get('targetNames',[]),p.get('targets',[]))})
 return mesh
def skin(m,pose):
 w=pose['morph'][m['name']];v=m['v'].copy()
 for k,d in m['targets'].items():v+=d*w.get(k,0)
 mats=np.array(pose['matrices']);b=mats[:,:3,:].transpose(0,2,1);o=mats[:,3,:];J=np.einsum('vi,vijk->vjk',m['weights'],b[m['joints']]);t=np.einsum('vi,vij->vj',m['weights'],o[m['joints']]);return np.einsum('vij,vj->vi',J,v)+t,J
def comp(m):
 u,inv=np.unique(np.round(m['v'],5),axis=0,return_inverse=True);f=inv[m['f']];a=f.ravel();b=f[:,[1,2,0]].ravel();g=coo_matrix((np.ones(len(a)),(a,b)),shape=(len(u),len(u)));n,l=connected_components(g,directed=False);return u,inv,l
def closest(points,tri,normals):
 center=tri.mean(1);i=cKDTree(center).query(points,k=24)[1];T=tri[i];P=points[:,None,:];A,B,C=T[:,:,0],T[:,:,1],T[:,:,2];AB=B-A;AC=C-A;AP=P-A;aa=np.sum(AB*AB,axis=-1);bb=np.sum(AB*AC,axis=-1);cc=np.sum(AC*AC,axis=-1);da=np.sum(AP*AB,axis=-1);db=np.sum(AP*AC,axis=-1);div=np.maximum(aa*cc-bb*bb,1e-16);u=(da*cc-db*bb)/div;v=(db*aa-da*bb)/div;Q=A+u[:,:,None]*AB+v[:,:,None]*AC;d2=np.sum((P-Q)**2,axis=-1);d2[(u<0)|(v<0)|(u+v>1)]=np.inf
 for S,E in [(A,B),(B,C),(C,A)]:
  D=E-S;t=np.clip(np.sum((P-S)*D,axis=-1)/np.maximum(np.sum(D*D,axis=-1),1e-14),0,1);q=S+t[:,:,None]*D;d=np.sum((P-q)**2,axis=-1);win=d<d2;d2=np.where(win,d,d2);Q=np.where(win[:,:,None],q,Q)
 k=np.argmin(d2,axis=1);row=np.arange(len(points));near=Q[row,k];normal=normals[i[row,k]];signed=np.sum((points-near)*normal,axis=-1);return signed,normal
def posed_surface(m,pose):
 p,B=skin(m,pose);tri=p[m['f']];N=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);N/=np.maximum(np.linalg.norm(N,axis=-1,keepdims=True),1e-10);nv=np.einsum('vij,vj->vi',B,m['n'])[m['f']].mean(1);N*=np.sign(np.sum(N*nv,axis=-1,keepdims=True));return tri,N
def solve(sx,arg,poses):
 model=arg.people/f'human_{sx}.glb';get=read_model(model);trim=get(arg.trim);outer=get(arg.outer);under=get(arg.under);u,inv,l=comp(trim);arm_labels=[q for q in np.unique(l) if abs(u[l==q,0].mean())>arg.component_center_m];sel=np.isin(l[inv],arm_labels);ids=np.where(sel)[0];pp=[p for p in poses if p['sex']==sx];rows=[]
 if not len(ids) or not pp:raise ValueError('No matching native pose/seam samples; review selection before fitting')
 for pose in pp:
  p,J=skin(trim,pose);tri,N=posed_surface(under,pose);d,n=closest(p[ids],tri,N);g=np.einsum('vij,vi->vj',J[ids],n);rows.append((d,g,p[ids],J[ids],tri,N))
 D=np.stack([r[0] for r in rows]);G=np.stack([r[1] for r in rows]);print(sx,'base lower-than -2mm',int((D<-.002).sum()),'of',D.size,'worst',D.min(), 'mean',D.mean(), 'pose min',[(pp[i]['kind'],pp[i]['clip'],round(float(D[i].min()),4)) for i in np.argsort(D.min(1))[:5]])
 delta=np.zeros((len(ids),3));neigh=cKDTree(trim['v'][ids]).query(trim['v'][ids],k=12)[1]
 for it in range(28):
  residual=arg.clearance_mm/1000-(D+np.einsum('pvi,vi->pv',G,delta));idx=np.argmax(residual,axis=0);r=np.max(residual,axis=0);grad=G[idx,np.arange(len(ids))];delta+=np.maximum(0,r)[:,None]*grad/np.maximum(np.sum(grad*grad,axis=1,keepdims=True),.2)*.65
  delta=.72*delta+.28*delta[neigh].mean(1);mag=np.linalg.norm(delta,axis=1,keepdims=True);delta*=np.minimum(1,arg.cap_mm/1000/np.maximum(mag,1e-9))
 for a in np.unique(inv[ids]):
  z=inv[ids]==a;delta[z]=delta[z].mean(0)
 after=[]
 for d,g,p,J,tri,N in rows:after.append(closest(p+np.einsum('vij,vj->vi',J,delta),tri,N)[0])
 A=np.stack(after);print(sx,'after < -2mm',int((A<-.002).sum()),'worst',A.min(),'max offset',np.linalg.norm(delta,axis=1).max())
 dist,near=cKDTree(trim['v'][ids]).query(outer['v'],k=6);w=np.maximum(0,.055-dist)**2;out=np.sum(delta[near]*w[:,:,None],axis=1)/np.maximum(w.sum(1,keepdims=True),1e-9);atten=np.clip((.055-dist[:,0])/.04,0,1);out*=atten[:,None]
 _,ii,_=comp(outer)
 for a in np.unique(ii):
  z=ii==a;out[z]=out[z].mean(0)
 result={'status':'HOLD_REVIEW_ONLY','source_glb_sha256':hashlib.sha256(model.read_bytes()).hexdigest(),'pose_source_sha256':hashlib.sha256(arg.poses.read_bytes()).hexdigest(),'method':'nearest signed triangle-surface sample, not exact triangle collision or proof of no exposed geometry','outer':arg.outer,'trim':arg.trim,'under':arg.under,'clearance_mm':arg.clearance_mm,'cap_mm':arg.cap_mm,'sex':sx,'pose_count':len(pp),'trim_vertices':len(ids),'baseline_negative_count':int((D<-.002).sum()),'after_negative_count':int((A<-.002).sum()),'samples':D.size,'baseline_min':float(D.min()),'after_min':float(A.min()),'max_offset':float(np.linalg.norm(delta,axis=1).max()),'parts':{}}
 for m,d in [(trim,np.zeros_like(trim['v'])),(outer,out)]:
  if m is trim:d[ids]=delta
  use=np.linalg.norm(d,axis=1)>1e-6;result['parts'][m['name']]=[list(map(float,(*v,*o))) for v,o in zip(m['v'][use],d[use])];print('offsets',m['name'],int(use.sum()))
 (arg.output/f'{arg.outer}_{sx}_fit.json').write_text(json.dumps(result,indent=1)+'\n')
if __name__ == '__main__':
 arg=parse_args(); poses=json.loads(arg.poses.read_text())
 for sx in 'mf':solve(sx,arg,poses)
