"""Exact approved main Zombie: lower rear torso/strap skin weights only."""
import json,struct,hashlib,sys
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation,Slerp
from scipy.spatial import cKDTree
R=Path(__file__).resolve().parent;src=R/'zombie_main.glb';old=src.read_bytes();expected='6817c82c094bf29bc66e61bb2329470fde9158994db07837d09b045fe4195731';assert hashlib.sha256(old).hexdigest()==expected
def read(raw):
 n=struct.unpack_from('<I',raw,12)[0];j=json.loads(raw[20:20+n]);return j,raw[28+n:],28+n
j,b,offset=read(old);pr=j['meshes'][0]['primitives'][0];att=pr['attributes']
def acc(i,buf=b):
 a=j['accessors'][i];bv=j['bufferViews'][a['bufferView']];return np.frombuffer(buf,dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],count=a['count']*{'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']],offset=bv.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
def off(i):
 a=j['accessors'][i];return offset+j['bufferViews'][a['bufferView']].get('byteOffset',0)+a.get('byteOffset',0)
v=acc(att['POSITION']);Q=acc(att['JOINTS_0']);W=acc(att['WEIGHTS_0']);J=Q.copy();w=W.copy();sk=j['skins'][0];nodes=j['nodes'];names=[nodes[i]['name']for i in sk['joints']];idn={n:names.index(n)for n in ['pelvis','spine_01','spine_02','spine_03']};dom=Q[np.arange(len(Q)),W.argmax(1)]
# Gray rear torso shell is rigidly spine_03 weighted in previous main. The low rim at
# y=.955 belongs visually at pelvis belt. Select only exact rigid spine_03 rear/side
# garment vertices below upper spine breakpoint, excluding shoulder, head, forearm,
# face, front lapels, skirt, belt, foot, and original hand mesh.
ids=np.flatnonzero((dom==idn['spine_03'])&(W[:,0]>.99999)&(v[:,1]>=.94)&(v[:,1]<1.18)&(np.abs(v[:,0])<.22)&(v[:,2]<.035))
ib=acc(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);bind=np.linalg.inv(ib)
ys=[float(bind[idn[n],1,3])for n in ['pelvis','spine_01','spine_02','spine_03']];yj=np.array(ys)
for i in ids:
 y,z=float(v[i,1]),float(v[i,2]);k=int(np.clip(np.searchsorted(yj,y)-1,0,2));t=np.clip((y-yj[k])/(yj[k+1]-yj[k]),0,1);sp=np.zeros(4);sp[k]=1-t;sp[k+1]=t
 # Preserve torso front totally; smooth crosswise transition at sides. Full blend
 # on rear shell (z<=-.035). At upper spine same old spine_03 is exact.
 fade=np.clip((.035-z)/.070,0,1);fade=fade*fade*(3-2*fade);sp=sp*fade;sp[3]+=1-fade;sp=sp.astype(np.float32);sp/=sp.sum()
 J[i]=[idn['pelvis'],idn['spine_01'],idn['spine_02'],idn['spine_03']];w[i]=sp
# Rows with effectively original pure spine_03 stay byte-exact.
same=(w[:,3]>.999999)&np.isin(np.arange(len(v)),ids);J[same]=Q[same];w[same]=W[same]
changed=np.flatnonzero((J!=Q).any(1)|(w!=W).any(1));assert len(changed)>0;assert set(changed)<=set(ids);assert np.max(np.abs(w.sum(1)-W.sum(1)))<1e-6
# Update only existing two fixed accessor payloads, no JSON, index, position, morph,
# atlas, any source animation curve, rig, material, geometry or runtime modification.
raw=bytearray(old);forbid=[]
for key,array in [('JOINTS_0',J),('WEIGHTS_0',w)]:
 i=att[key];p=off(i);raw[p:p+array.nbytes]=array.tobytes();forbid.append((p,p+array.nbytes))
out=R/'zombie_back_weights.glb';out.write_bytes(raw);diff=np.flatnonzero(np.frombuffer(old,np.uint8)!=np.frombuffer(raw,np.uint8));assert all(any(a<=x<b for a,b in forbid)for x in diff)
# Actual skin pose evaluator: source local quaternions exact, parent translation,
# V6 morph targets and exact shape animation weights included.
parents={c:i for i,n in enumerate(nodes)for c in n.get('children',[])};V=np.c_[v,np.ones(len(v))];morph=np.array([acc(t['POSITION'])for t in pr.get('targets',[])])
def tracks(a):
 d={}
 for c in a['channels']:
  sm=a['samplers'][c['sampler']];x=acc(sm['input']).ravel();y=acc(sm['output']);k=(c['target']['node'],c['target']['path']);d[k]=(x,y,Slerp(x,Rotation.from_quat(y))if k[1]=='rotation'and len(x)>1 else None)
 return d
def value(tr,i,k,t,default):
 if (i,k)not in tr:return np.array(default)
 x,y,s=tr[i,k];t=np.clip(t,x[0],x[-1]);return s([t]).as_quat()[0]if s else np.array([np.interp(t,x,y[:,q])for q in range(y.shape[1])])
def poses(tr,t):
 G={}
 def g(i):
  if i not in G:
   n=nodes[i];m=np.eye(4);m[:3,:3]=Rotation.from_quat(value(tr,i,'rotation',t,n.get('rotation',[0,0,0,1]))).as_matrix()*value(tr,i,'scale',t,n.get('scale',[1,1,1]));m[:3,3]=value(tr,i,'translation',t,n.get('translation',[0,0,0]));G[i]=(g(parents[i])if i in parents else np.eye(4))@m
  return G[i]
 return np.stack([g(i)for i in sk['joints']])
meshnode=next(i for i,n in enumerate(nodes)if n.get('mesh')==0)
def model(G,tr,t,qs,ws):
 pos=v.copy().astype(float)
 if (meshnode,'weights')in tr:
  xx,yy,_=tr[(meshnode,'weights')];yy=yy.reshape(len(xx),len(morph));mu=np.array([np.interp(t,xx,yy[:,k])for k in range(len(morph))]);pos+=np.einsum('i,ijk->jk',mu,morph)
 return np.einsum('nv,nvi->ni',ws,np.einsum('nvij,nj->nvi',(G@ib)[qs],np.c_[pos,np.ones(len(pos))]))[:,:3]
lower=changed[(v[changed,1]<1.065)&(v[changed,2]<-.035)]
belt=np.flatnonzero((dom==idn['pelvis'])&(W[:,0]>.99999)&(v[:,1]>.924)&(v[:,1]<1.065)&(v[:,2]<-.04)&(np.abs(v[:,0])<.20))
assert len(lower)>4 and len(belt)>4
def gap(p):
 return cKDTree(p[belt]).query(p[lower],k=1)[0]*1000
# Same exact rest nearest-vertex distances; moving gap metric is nearest-vertex,
# not signed intersection proof. Track minimum and max gap on all actual clips.
G0=poses({},0.);p0=model(G0,{},0.,Q,W);p1=model(G0,{},0.,J,w)
restgap=gap(p0);rest_delta=float(np.linalg.norm(p1-p0,axis=1).max()*1000)
report={}
for a in j['animations']:
 tr=tracks(a);d=max(x[0][-1]for x in tr.values());rows=[]
 for t in np.linspace(0,d,61):
  G=poses(tr,float(t));p0=model(G,tr,t,Q,W);p1=model(G,tr,t,J,w);g0=gap(p0);g1=gap(p1)
  rows.append({'t':float(t),'old_min_y_mm':float(p0[:,1].min()*1000),'new_min_y_mm':float(p1[:,1].min()*1000),'old_gap_max_mm':float(g0.max()),'new_gap_max_mm':float(g1.max()),'old_gap_median_mm':float(np.median(g0)),'new_gap_median_mm':float(np.median(g1)),'affected_vertex_max_motion_delta_mm':float(np.linalg.norm(p1[changed]-p0[changed],axis=1).max()*1000)})
 report[a['name']]={'samples':len(rows),'old_min_y_mm':min(x['old_min_y_mm']for x in rows),'new_min_y_mm':min(x['new_min_y_mm']for x in rows),'old_worst_gap_mm':max(x['old_gap_max_mm']for x in rows),'new_worst_gap_mm':max(x['new_gap_max_mm']for x in rows),'old_median_gap_mm':float(np.median([x['old_gap_median_mm']for x in rows])),'new_median_gap_mm':float(np.median([x['new_gap_median_mm']for x in rows])),'rows':rows}
r={'main_git':'a750ae225ba1961db98214f8480238286098c573','main_sha256':expected,'candidate_sha256':hashlib.sha256(raw).hexdigest(),'candidate_git':hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest(),'geometry_json_exact':read(raw)[0]==j,'changed_vertex_count':len(changed),'changed_binary_bytes':len(diff),'only_joint_weight_payloads_changed':True,'changed_vertex_indices':changed.tolist(),'lower_back_vertices':len(lower),'belt_reference_vertices':len(belt),'rest_max_surface_delta_mm':rest_delta,'rest_gap_max_mm':float(restgap.max()),'gap_metric':'actual nearest vertex of rigid rear belt to low rear torso, not signed clearance','clips':report}
(R/'weight_receipt.json').write_text(json.dumps(r,indent=2));print({k:v for k,v in r.items()if k not in ['clips','changed_vertex_indices']});print({k:{x:y for x,y in z.items()if x!='rows'}for k,z in report.items()})
