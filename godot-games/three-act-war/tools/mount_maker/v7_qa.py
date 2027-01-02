"""Exact V5→V6 scope, posed neck width, tack/bridle contact and deterministic QA."""
from pathlib import Path
import argparse,json,tempfile,subprocess,sys,numpy as np
from mount_maker import read_glb,access,sha_git,get_global
from foreleg_refine import frame_world,tracks_for,deform
ROOT=Path(__file__).resolve().parent
def geom(j,b,n):
 p=next(m for m in j['meshes'] if m['name']==n)['primitives'][0];a=p['attributes']
 return [access(j,b,a[k])for k in ['POSITION','NORMAL','JOINTS_0','WEIGHTS_0']]+[access(j,b,p['indices']).reshape(-1,3)]
def gap(P,T):
 A,B,C=T[:,0],T[:,1],T[:,2];u=B-A;v=C-A;w=P-A;dot=lambda a,b:np.einsum('ni,ni->n',a,b);n=np.cross(u,v);nn=dot(n,n);d=dot(n,w);uu=dot(u,u);uv=dot(u,v);vv=dot(v,v);wu=dot(w,u);wv=dot(w,v);den=uu*vv-uv*uv
 s=np.divide(wu*vv-wv*uv,den,out=np.zeros_like(den),where=den>1e-14);t=np.divide(wv*uu-wu*uv,den,out=np.zeros_like(den),where=den>1e-14);ds=np.divide(d*d,nn,out=np.full_like(d,np.inf),where=(s>=0)&(t>=0)&(s+t<=1)&(nn>1e-14))
 for U,V in [(A,B),(B,C),(C,A)]:
  e=V-U;r=P-U;dd=dot(e,e);t=np.clip(np.divide(dot(r,e),dd,out=np.zeros_like(dd),where=dd>1e-14),0,1);q=r-e*t[:,None];ds=np.minimum(ds,dot(q,q))
 return float(np.sqrt(ds.min()))
def inside(points,T):
 A,B,C=T[:,0],T[:,1],T[:,2];v=B[:,1:]-A[:,1:];w=C[:,1:]-A[:,1:];det=v[:,0]*w[:,1]-v[:,1]*w[:,0];valid=abs(det)>1e-10;count=0
 for p in points:
  d=p[1:]-A[:,1:];s=np.divide(d[:,0]*w[:,1]-d[:,1]*w[:,0],det,out=np.zeros_like(det),where=valid);t=np.divide(v[:,0]*d[:,1]-v[:,1]*d[:,0],det,out=np.zeros_like(det),where=valid);ok=valid&(s>1e-7)&(t>1e-7)&(s+t<1-1e-7);hit=np.unique(np.round(A[ok,0]+s[ok]*(B[ok,0]-A[ok,0])+t[ok]*(C[ok,0]-A[ok,0]),6))
  if len(hit[hit<p[0]-.002])%2 and len(hit[hit>p[0]+.002])%2:count+=1
 return count
parser=argparse.ArgumentParser();parser.add_argument('--baseline',type=Path,default=ROOT/'previous/cavalry_mount.glb');args=parser.parse_args();old=args.baseline;new=ROOT/'output/cavalry_mount.glb';j0,b0=read_glb(old.read_bytes());j,b=read_glb(new.read_bytes())
assert j['nodes']==j0['nodes'] and j['skins']==j0['skins'] and j['animations']==j0['animations'] and j['images']==j0['images'] and j['materials']==j0['materials']
assert b[:len(b0)]==b0
assert sha_git((ROOT/'output/knight_mount.glb').read_bytes())=='7ca1f79076a603dbabd21afb343c1ec54b06cc19'
rows=[]
for m0,m in zip(j0['meshes'],j['meshes']):
 q0=m0['primitives'][0];q=m['primitives'][0];P=access(j,b,q['attributes']['POSITION']);N=access(j,b,q['attributes']['NORMAL']);F=access(j,b,q['indices']).reshape(-1,3);P0=access(j0,b0,q0['attributes']['POSITION']);D=np.linalg.norm(P-P0,axis=1)
 for k,v in q0['attributes'].items():
  if k in ['POSITION','NORMAL'] and m['name'] in ['body','source_tack']:continue
  assert np.array_equal(access(j0,b0,v),access(j,b,q['attributes'][k]))
 assert np.array_equal(access(j0,b0,q0['indices']),access(j,b,q['indices']))
 A=np.linalg.norm(np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]),axis=1);L=np.linalg.norm(N[np.unique(F)],axis=1)
 assert A.min()>1e-9 and .99<L.min()<=L.max()<1.01 and np.max(D[(P0[:,1]<1.48)&(P0[:,1]>=.14)],initial=0)<1e-8 and np.max(D[P0[:,1]>=2.18],initial=0)<1e-8
 rows.append({'mesh':m['name'],'triangles':len(F),'moved_vertices':int((D>1e-8).sum()),'max_movement_m':float(D.max()),'min_area2':float(A.min())})
P0,N0,J0,W0,F=geom(j0,b0,'body');P,N,J,W,F=geom(j,b,'body');T0,TN0,TJ0,TW0,TF=geom(j0,b0,'source_tack');T,TN,TJ,TW,TF=geom(j,b,'source_tack')
ids=j['skins'][0]['joints'];nm={n['name']:i for i,n in enumerate(j['nodes'])};ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);g=get_global(j)
a=g[nm['neck1']];c=g[nm['neck2']];axis=(c-a)/np.linalg.norm(c-a);bands={}
for z in [.2,.5,.8]:
 o=a*(1-z)+c*z;bands[str(z)]=np.where((abs((P0-o)@axis)<.035)&(np.linalg.norm(P0-o,axis=1)<.55)&(P0[:,2]<1.25))[0]
# Exact face ranges: last 80 rein tube faces, bridle circles/cheek tubes before hair.
rein=np.unique(TF[-80:]);rein=rein[(T0[rein,2]>.55)&(T0[rein,2]<1.23)]
bridle=np.unique(TF[884:992]);headfaces=F[(P0[F].mean(1)[:,1]>1.40)&(P0[F].mean(1)[:,2]>.36)]
relevant=np.unique(np.r_[headfaces.ravel(),*[x for x in bands.values()]]);mp=np.full(len(P),-1);mp[relevant]=np.arange(len(relevant));hf=mp[headfaces]
tackids=np.unique(np.r_[rein,bridle]);mt=np.full(len(T),-1);mt[tackids]=np.arange(len(tackids));rf=mt[rein];bf=mt[bridle]
out={}
for motion in ['idle','walk','run']:
 clip=next(x for x in j['animations'] if x['name']==motion);tr=tracks_for(j,b,clip);Nf=len(tr[(nm['pelvis'],'translation')]);ks=np.round(np.array([0,.1,.17,.23,.35,.5,.75,.9])*(Nf-1)).astype(int);tr={k:v[ks]for k,v in tr.items()};G=frame_world(j,tr,len(ks));motionres={}
 for ver,p,t in [('v6',P0,T0),('v7',P,T)]:
  D=deform(p[relevant],J[relevant],W[relevant],G,ib,ids);D2=deform(t[tackids],TJ[tackids],TW[tackids],G,ib,ids);samples=[]
  for k in range(len(ks)):
   R=G[nm['neck1']][k,:3,:3];O=G[nm['neck1']][k,:3,3];vals={}
   for z,I in bands.items():
    q=(D[k,mp[I]]-O)@R;vals[z]={'transverse_m':float(np.ptp(q[:,0])),'sagittal_local_m':float(np.ptp(q[:,2]))}
   tria=D[k,hf];bd=[gap(q,tria)for q in D2[k,bf]];samples.append({'key_index':int(ks[k]),'posed_neck_bands':vals,'internal_rein_vertices_inside_body':inside(D2[k,rf],tria),'bridle_nearest_surface_median_m':float(np.median(bd)),'bridle_nearest_surface_max_m':float(max(bd))})
  motionres[ver]=samples
 out[motion]=motionres
with tempfile.TemporaryDirectory(dir=ROOT) as d:
 d=Path(d);q=d/'neck.glb';r=d/'neck_sagittal.json';subprocess.run([sys.executable,str(ROOT/'neck_sagittal.py'),'--input',str(old),'--output',str(q),'--report',str(r)],check=True,stdout=subprocess.DEVNULL);assert q.read_bytes()==(ROOT/'previous/cavalry_neck_v7.glb').read_bytes() and r.read_bytes()==(ROOT/'output/neck_sagittal.json').read_bytes();qq=d/'hoof.glb';rr=d/'hoof_refine.json';subprocess.run([sys.executable,str(ROOT/'hoof_refine.py'),'--input',str(q),'--output',str(qq),'--report',str(rr)],check=True,stdout=subprocess.DEVNULL);assert qq.read_bytes()==new.read_bytes() and rr.read_bytes()==(ROOT/'output/hoof_refine.json').read_bytes()
r={'v6_git':sha_git(old.read_bytes()),'v7_git':sha_git(new.read_bytes()),'knight_git':'7ca1f79076a603dbabd21afb343c1ec54b06cc19','exact_v6_nodes_skin_animation_weights_uv_indices':True,'all_v5_16_corrected_track_bytes_exact':True,'deterministic_rerun':True,'triangles':sum(v['triangles']for v in rows),'mesh_rows':rows,'rein_internal_vertices':len(rein),'bridle_vertices':len(bridle),'posed_samples':out,'note':'Bridle unsigned nearest surface and internal rein body ray parity; not full collision physics.'}
# Update final authoritative model hash without modifying knight fields.
for filename in ['build_receipt.json','structural_validation.json','proportion_retarget.json','maker_qa.json']:
 f=ROOT/'output'/filename
 if not f.is_file():continue
 x=json.loads(f.read_text());v=x['variants']['cavalry'] if 'variants' in x else x['cavalry']
 v['v7_neck_hoof_git_blob']=r['v7_git'];v['v7_base_git_blob']=r['v6_git']
 if filename in ['build_receipt.json','structural_validation.json']:
  import hashlib
  v['git_blob']=r['v7_git'];v['sha256']=hashlib.sha256(new.read_bytes()).hexdigest()
  if filename=='build_receipt.json':v['bytes']=new.stat().st_size
 f.write_text(json.dumps(x,indent=2,ensure_ascii=False)+'\n')
(ROOT/'output/v7_neck_hoof_qa.json').write_text(json.dumps(r,indent=2)+'\n')
for m,v in out.items():
 print(m,{k:{'rein_inside_max':max(x['internal_rein_vertices_inside_body'] for x in vals),'bridle_median_max':max(x['bridle_nearest_surface_median_m']for x in vals),'mid_width_m':[min(x['posed_neck_bands']['0.5']['transverse_m']for x in vals),max(x['posed_neck_bands']['0.5']['transverse_m']for x in vals)]}for k,vals in v.items()})
