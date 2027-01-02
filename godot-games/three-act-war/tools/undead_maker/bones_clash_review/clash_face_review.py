"""Animation-only replacement of #23709 clash; geometry and all other clips exact."""
from pathlib import Path
# Load source retarget helpers without executing the former build.
R=Path(__file__).resolve().parent
exec(compile((R/'bones_actions.py').read_text().split('# Actual source clips')[0],str(R/'bones_actions.py'),'exec'))
BASE=R/'bones_actions_candidate.glb'
assert hashlib.sha256(BASE.read_bytes()).hexdigest()=='243719fd77787d156ed7603ce52698bab93df0f4da8c7876c89c287b7b8a9a96'
J,BIN0=read(BASE);J0=copy.deepcopy(J);BIN=bytearray(BIN0)
tr,d=tracks('slash1');T=np.linspace(0,1,31);qn=sorted([n for n in names if(n,'rotation')in tr],key=lambda n:B[n]);seq={n:[]for n in qn};ps=[]
for t in T:
 phase=.225+.002*np.sin(2*np.pi*t);q,p=source_pose(tr,phase)
 # Fixed mirrored-actor origin spacing 1.5m. Small existing pelvis lean shift;
 # source frame changes create weight press, no new arm articulation.
 p=p+[.020-.0066*np.sin(2*np.pi*t),0,.060+.002*(1-np.cos(2*np.pi*t))]
 for n in qn:seq[n].append(q[n])
 ps.append(p)
for n in qn:seq[n]=np.asarray(seq[n],np.float32);seq[n][-1]=seq[n][0]
ps=np.asarray(ps);ps[-1]=ps[0]
def delta(a,b):return float((Rotation.from_quat(a).inv()*Rotation.from_quat(b)).magnitude()*180/np.pi)
angles={n:max(delta(a,b)for a,b in zip(seq[n][:-1],seq[n][1:]))for n in qn}
assert max(angles.values())<=30
interp={n:Slerp(T,Rotation.from_quat(seq[n]))for n in qn}
T2=np.linspace(0,1,61);pp=[]
for t in T2:
 q={n:interp[n]([t]).as_quat()[0]for n in qn};p=np.array([np.interp(t,T,ps[:,k])for k in range(3)])
 P=deform(fk(q,p));p[1]+=.004-P[:,1].min();pp.append(p)
pp=np.asarray(pp,np.float32);pp[-1]=pp[0]
def arr(x,typ):
 x=np.ascontiguousarray(x,np.float32);BIN.extend(bytes(-len(BIN)%4));ofs=len(BIN);BIN.extend(x.tobytes());vi=len(J['bufferViews']);J['bufferViews'].append({'buffer':0,'byteOffset':ofs,'byteLength':x.nbytes});i=len(J['accessors']);a={'bufferView':vi,'componentType':5126,'count':len(x),'type':typ}
 if typ=='SCALAR':a.update(min=[float(x.min())],max=[float(x.max())])
 J['accessors'].append(a);return i
A={'name':'clash','channels':[],'samplers':[]};it=arr(T,'SCALAR')
for n in qn:
 A['channels'].append({'sampler':len(A['samplers']),'target':{'node':B[n],'path':'rotation'}});A['samplers'].append({'input':it,'output':arr(seq[n],'VEC4'),'interpolation':'LINEAR'})
A['channels'].append({'sampler':len(A['samplers']),'target':{'node':B['pelvis'],'path':'translation'}});A['samplers'].append({'input':arr(T2,'SCALAR'),'output':arr(pp,'VEC3'),'interpolation':'LINEAR'})
idx=next(i for i,a in enumerate(J['animations'])if a['name']=='clash');J['animations'][idx]=A;J['buffers'][0]['byteLength']=len(BIN)
js=json.dumps(J,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*(-len(js)%4);BIN.extend(bytes(-len(BIN)%4));raw=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(BIN))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(BIN),b'BIN\0')+BIN
out=R/'bones_clash_face_candidate.glb';out.write_bytes(raw)
jj,bb=read(out);assert bb[:len(BIN0)]==BIN0
assert all(jj[k]==J0[k]for k in ['nodes','meshes','skins','materials','images','textures','samplers'])
assert all(x==y for i,(x,y)in enumerate(zip(jj['animations'],J0['animations']))if i!=idx)
rows=[]
for t in np.linspace(0,1,121):
 q={n:interp[n]([t]).as_quat()[0]for n in qn};p=np.array([np.interp(t,T2,pp[:,k])for k in range(3)]);G=fk(q,p);P=deform(G);hand=G[hand_i,:3,3];tip=((G@ib)[hand_i]@np.r_[v[tip_id],1.])[:3];head=G[names.index('head'),:3,3];axis=tip-hand
 pts=hand+np.linspace(.12,1,101)[:,None]*axis;other=pts*np.array([-1,1,-1])+[0,0,1.5];dist=np.linalg.norm(pts[:,None,:]-other[None,:,:],axis=2);i,k=np.unravel_index(dist.argmin(),dist.shape);contact=(pts[i]+other[k])/2
 rows.append({'t':float(t),'mesh_y_mm':float(P[:,1].min()*1000),'foot_y_mm':float(P[foot_ids,1].min()*1000),'sword_axis_deg_above_horizontal':float(np.degrees(np.arcsin(axis[1]/np.linalg.norm(axis)))),'proxy_centerline_gap_mm':float(dist[i,k]*1000),'proxy_contact_minus_head_mm':float((contact[1]-head[1])*1000),'hand_minus_head_mm':float((hand[1]-head[1])*1000)})
rec={'baseline_git':'9fde5d6e792e8658ece00918bcebce1974a4216a','source_clip':'slash1','source_time_range_s':[.223,.227],'actor_origins_distance_m':1.5,'source_motion_git':'8c4c5315a13498b591b8ce2ca5f348bae2566304','candidate_sha256':hashlib.sha256(raw).hexdigest(),'candidate_git':hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest(),'original_BIN_exact':True,'other_10_animations_exact':True,'geometry_rig_material_exact':True,'loop_exact':bool(all(np.array_equal(seq[n][0],seq[n][-1]) for n in qn) and np.array_equal(pp[0],pp[-1])),'joint_step_max_deg':max(angles.values()),'proxy_note':'Mirrored rigid blade centerline sampled at fixed actor origins 1.5m; not actual collider/duel, not physical contact proof. The pelvis leans 60–64mm forward relative source, x 13.4–26.6mm; original actor nodes unchanged.','ranges':{k:[min(r[k]for r in rows),max(r[k]for r in rows)] for k in rows[0] if k!='t'},'samples':rows}
(R/'clash_face_receipt.json').write_text(json.dumps(rec,indent=2));print({k:v for k,v in rec.items()if k!='samples'})
