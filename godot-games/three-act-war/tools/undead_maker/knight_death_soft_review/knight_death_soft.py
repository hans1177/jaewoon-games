"""Two-rig synchronized death softening, append-only exact current knight model."""
import json,struct,hashlib,copy
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation,Slerp
from scipy.ndimage import gaussian_filter1d as gf
from scipy.spatial import cKDTree
R=Path(__file__).resolve().parent;MAIN=R/'knight_main.glb'
def git(p): b=p.read_bytes();return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
def read(p):
 raw=p.read_bytes();l=struct.unpack_from('<I',raw,12)[0];return json.loads(raw[20:20+l]),raw[28+l:]
def ac(j,b,i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']];n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];return np.ndarray((a['count'],n),dtype=dt,buffer=b,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',n*np.dtype(dt).itemsize),np.dtype(dt).itemsize))
assert git(MAIN)=='15a260e92a2520c70f9662a18ecac2477bc99570';j,b=read(MAIN);nd=j['nodes'];par={c:i for i,n in enumerate(nd)for c in n.get('children',[])};B={n['name']:i for i,n in enumerate(nd)};assert [len(s['joints'])for s in j['skins']]==[39,69]
a=next(a for a in j['animations']if a['name']=='death');tr={}
for c in a['channels']:
 s=a['samplers'][c['sampler']];key=c['target']['node'],c['target']['path'];x=ac(j,b,s['input']).ravel();y=ac(j,b,s['output']);tr[key]=(x,y,Slerp(x,Rotation.from_quat(y))if key[1]=='rotation' and len(x)>1 else None)
L=max(float(t[-1])for t,q,sp in tr.values());T=np.linspace(0,L,int(round(L*120))+1)
def sample(tr,t):
 out={}
 for k,(x,v,s)in tr.items():
  tt=float(np.clip(t,x[0],x[-1]));out[k]=s([tt]).as_quat()[0]if s else np.array([np.interp(tt,x,v[:,i])for i in range(v.shape[1])])
 return out
def globals_(p):
 cache={}
 def g(i):
  if i not in cache:
   n=nd[i];M=np.eye(4);M[:3,:3]=Rotation.from_quat(p.get((i,'rotation'),n.get('rotation',[0,0,0,1]))).as_matrix()*p.get((i,'scale'),n.get('scale',[1,1,1]));M[:3,3]=p.get((i,'translation'),n.get('translation',[0,0,0]));cache[i]=(g(par[i]) if i in par else np.eye(4))@M
  return cache[i]
 return np.array([g(i)for i in range(len(nd))])
parts=[];skinIB=[ac(j,b,s['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)for s in j['skins']];skinJ=[s['joints']for s in j['skins']]
for i,n in enumerate(nd):
 if 'mesh' not in n:continue
 for p in j['meshes'][n['mesh']]['primitives']:
  at=p['attributes'];v=ac(j,b,at['POSITION']);ix=np.unique(ac(j,b,p['indices']).ravel());V=np.c_[v[ix],np.ones(len(ix))]
  if 'skin' in n:
   Q=ac(j,b,at['JOINTS_0'])[ix].astype(int);W=ac(j,b,at['WEIGHTS_0'])[ix];parts.append((i,n['skin'],V,Q,W))
  else:parts.append((i,None,V,None,None))
def geometry(p):
 G=globals_(p);groups={'horse':[],'rider':[],'reins':[]};Matrices=[G[jj]@ib for jj,ib in zip(skinJ,skinIB)]
 for i,sk,V,Q,W in parts:
  if sk is not None:P=np.einsum('nv,nvi->ni',W,np.einsum('nvij,nj->nvi',Matrices[sk][Q],V))[:,:3];group='horse' if sk==0 else 'rider'
  else:P=(V@G[i].T)[:,:3];group='reins'
  groups[group].append(P)
 return {k:np.concatenate(v)for k,v in groups.items()},G
def metrics(geo,G):
 h,r,e=geo['horse'],geo['rider'],geo['reins'];dd=cKDTree(h[::2]).query(r[::2])[0]
 return {'horse_floor_mm':float(h[:,1].min()*1000),'rider_floor_mm':float(r[:,1].min()*1000),'rein_floor_mm':float(e[:,1].min()*1000),'composite_floor_mm':float(min(h[:,1].min(),r[:,1].min(),e[:,1].min())*1000),'rider_horse_nn_min_mm':float(dd.min()*1000),'rider_near_horse_lt_20mm_fraction':float(np.mean(dd<.020)),'rider_center_x_mm':float(r[:,0].mean()*1000),'horse_center_x_mm':float(h[:,0].mean()*1000),'rider_horse_center_xz_mm':float(np.linalg.norm(r[:,[0,2]].mean(0)-h[:,[0,2]].mean(0))*1000),'rider_anchor_y_mm':float(G[B['rider_anchor'],1,3]*1000)}
if __name__=='__main__':
 seq={};worig=[];wsoft=[]
 for k,(x,v,s) in tr.items():
  q=s(np.clip(T,x[0],x[-1])).as_quat()if s else np.stack([np.interp(T,x,v[:,i])for i in range(v.shape[1])],1)
  if k[1]=='rotation':
   for f in range(1,len(q)):
    if q[f]@q[f-1]<0:q[f]*=-1
   worig.append((Rotation.from_quat(q[:-1]).inv()*Rotation.from_quat(q[1:])).magnitude()*180/np.pi/np.diff(T))
  edge=np.clip(np.minimum(T,L-T)/.10,0,1)[:,None];z=gf(q,.035*120 if k[1]=='rotation' else .028*120,axis=0,mode='nearest');z=q*(1-edge)+z*edge
  if k[1]=='rotation':
   z/=np.linalg.norm(z,axis=1,keepdims=True);wsoft.append((Rotation.from_quat(z[:-1]).inv()*Rotation.from_quat(z[1:])).magnitude()*180/np.pi/np.diff(T))
  seq[k]=z
 w=np.max(wsoft,axis=0);slow0=np.maximum(1,w/375.);slow=np.maximum(slow0,gf(slow0,.03*120,mode='nearest'));duration=np.r_[0,np.cumsum(slow*np.diff(T))];active=float(duration[-1]);D=2.4
 assert active<=D-.15+.005,(active,D)
 duration*=2.25/active;TT=np.linspace(0,D,73);st=np.interp(TT,duration,T);outseq={}
 for k,v in seq.items():
  q=Slerp(T,Rotation.from_quat(v))(st).as_quat()if k[1]=='rotation'else np.stack([np.interp(st,T,v[:,i])for i in range(v.shape[1])],1)
  if k[1]=='rotation':
   for f in range(1,len(q)):
    if q[f]@q[f-1]<0:q[f]*=-1
  outseq[k]=q
 ip={k:Slerp(TT,Rotation.from_quat(v))if k[1]=='rotation'else None for k,v in outseq.items()}
 def q_at(t):return {k:ip[k]([t]).as_quat()[0]if ip[k]else np.array([np.interp(t,TT,v[:,i])for i in range(v.shape[1])])for k,v in outseq.items()}
 TS=np.linspace(0,D,289);rootkey=(B['composite_death_ground_correction'],'translation');revised_root=[];revised_anchor=[];initial=[];rows=[];anchorkey=(B['rider_anchor'],'translation')
 for ti,t in enumerate(TS):
  u=float(np.interp(t,duration,T));p=q_at(t);P,G=geometry(p);srcp=sample(tr,u);S,SG=geometry(srcp);before=metrics(P,G);ss=metrics(S,SG);dy=(max(.003,ss['composite_floor_mm']*.001)-before['composite_floor_mm']*.001)
  p[rootkey]=p[rootkey]+np.array([0,dy,0]);revised_root.append(p[rootkey])
  # Dismount-only bounded rider contact adjustment; guard source-relative proximity.
  gate=float(np.clip((ss['rider_horse_center_xz_mm']-850)/400,0,1));gate=gate*gate*(3-2*gate)
  low=float(np.clip((120-ss['rider_floor_mm'])/80,0,1));low=low*low*(3-2*low);gate*=low
  target=max(.004,ss['rider_floor_mm']*.001);current=before['rider_floor_mm']*.001+dy;desired=min(0.,target-current)*gate
  after_geo={k:v+np.array([0,dy,0])for k,v in P.items()};after_G=G.copy();after_G[:,1,3]+=dy
  applied=0.
  if desired<-.0005:
   tree=cKDTree(after_geo['horse'][::2]);maxf=max(ss['rider_near_horse_lt_20mm_fraction'],before['rider_near_horse_lt_20mm_fraction'])+.001
   for fac in [1.,.75,.5,.25,0.]:
    val=desired*fac;r2=after_geo['rider']+np.array([0,val,0]);d=tree.query(r2[::2])[0]
    if float(np.mean(d<.020))<=maxf and r2[:,1].min()>=.003:
     applied=val;after_geo['rider']=r2;break
  pm=after_G[par[B['rider_anchor']],:3,:3];p[anchorkey]=p[anchorkey]+np.linalg.solve(pm,np.array([0,applied,0]));revised_anchor.append(p[anchorkey]);after_G[B['rider_anchor'],1,3]+=applied
  row={'t':float(t),'source_t':u,'root_adjust_mm':float(dy*1000),'dismount_anchor_vertical_mm':float(applied*1000),'source':ss,'before':before,'after':metrics(after_geo,after_G)};rows.append(row)
 J=copy.deepcopy(j);BIN=bytearray(b)
 def arr(x,typ):
  x=np.ascontiguousarray(x,np.float32);BIN.extend(bytes(-len(BIN)%4));ofs=len(BIN);BIN.extend(x.tobytes());vi=len(J['bufferViews']);J['bufferViews'].append({'buffer':0,'byteOffset':ofs,'byteLength':x.nbytes});i=len(J['accessors']);d={'bufferView':vi,'componentType':5126,'count':len(x),'type':typ}
  if typ=='SCALAR':d.update(min=[float(x.min())],max=[float(x.max())])
  J['accessors'].append(d);return i
 assert not any(a['name']=='death_soft_review'for a in J['animations']);A={'name':'death_soft_review','channels':[],'samplers':[]};it=arr(TT,'SCALAR')
 for (n,p),v in outseq.items():
  rt=arr(TS,'SCALAR')if (n,p) in [rootkey,anchorkey] else it;v=revised_root if (n,p)==rootkey else revised_anchor if (n,p)==anchorkey else v
  A['channels'].append({'sampler':len(A['samplers']),'target':{'node':n,'path':p}});A['samplers'].append({'input':rt,'output':arr(v,'VEC4'if p=='rotation'else 'VEC3'),'interpolation':'LINEAR'})
 J['animations'].append(A);J['buffers'][0]['byteLength']=len(BIN);js=json.dumps(J,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*(-len(js)%4);BIN.extend(bytes(-len(BIN)%4));raw=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(BIN))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(BIN),b'BIN\0')+BIN;out=R/'knight_death_soft_review.glb';out.write_bytes(raw);J2,BB=read(out);assert BB[:len(b)]==b;assert all(J2[k]==j[k]for k in ['nodes','meshes','skins','materials','images','textures','samplers']);assert J2['animations'][:-1]==j['animations'] and J2['accessors'][:len(j['accessors'])]==j['accessors'] and J2['bufferViews'][:len(j['bufferViews'])]==j['bufferViews']
 rates={};last=[]
 for c in J2['animations'][-1]['channels']:
  if c['target']['path']!='rotation':continue
  s=J2['animations'][-1]['samplers'][c['sampler']];t=ac(J2,BB,s['input']).ravel();v=ac(J2,BB,s['output']);deg=(Rotation.from_quat(v[:-1]).inv()*Rotation.from_quat(v[1:])).magnitude()*180/np.pi/np.diff(t);rates[nd[c['target']['node']]['name']]=float(max(deg));last.extend(deg[t[1:]>=D-.15].tolist())
 assert max(rates.values())<=400.,max(rates.values())
 rec={'source_git':git(MAIN),'source_sha256':hashlib.sha256(MAIN.read_bytes()).hexdigest(),'candidate_git':git(out),'candidate_sha256':hashlib.sha256(raw).hexdigest(),'reference_soften_git':'4ed0f23483f672451308b907eb16c5e01be381a7','original_objects_binary_prefix_and_anim_exact':True,'source_duration_s':L,'duration_s':D,'source_max_deg_s':float(np.max(worig)),'smoothed_unretimed_max_deg_s':float(np.max(wsoft)),'serialized_max_deg_s':max(rates.values()),'serialized_last_015_max_deg_s':max(last),'source_track_count':len(tr),'new_track_count':len(A['channels']),'shared_phase_s':st.tolist(),'skin_counts':[len(s['joints'])for s in j['skins']],'root_vertical_adjust_range_mm':[min(r['root_adjust_mm']for r in rows),max(r['root_adjust_mm']for r in rows)],'dismount_anchor_adjust_range_mm':[min(r['dismount_anchor_vertical_mm']for r in rows),max(r['dismount_anchor_vertical_mm']for r in rows)],'source_final':rows[-1]['source'],'candidate_final':rows[-1]['after'],'ranges':{k:[min(r['after'][k]for r in rows),max(r['after'][k]for r in rows)]for k in rows[0]['after']},'rows_120hz':rows,'angular_rates':rates,'overlap_limit':'nearest horse-vertex sample distance and fraction <20mm, not volumetric penetration or rein tautness proof'}
 (R/'knight_soft_receipt.json').write_text(json.dumps(rec,indent=2));print({k:v for k,v in rec.items()if k not in ['rows_120hz','angular_rates','shared_phase_s']},flush=True)
