"""Independent exact main bones victory from real Sea Ledger victory source extrema."""
from pathlib import Path
R=Path(__file__).resolve().parent
s=(R/'source_helpers.py').read_text().split('# Actual source clips')[0].replace("MAIN=R/'bones_main.glb'","MAIN=R.parent/'ready-bones-work/bones_main.glb'").replace("7438e04ffba6cea9974c312f60722be1543163b39a49776268e1292ae1261ce5","53841744437a8e839140637f4f7e4a2a50c6b8903e0efcd53810fa593fba8edd")
exec(compile(s,str(R/'source_helpers.py'),'exec'))
from scipy.spatial import cKDTree
assert not any(a['name']=='victory'for a in j['animations'])
# Exact current idle frame, role-specific direct upper body gesture from existing victory source.
a=next(a for a in j['animations']if a['name']=='idle');q0={};p0=None
for c in a['channels']:
 n=nodes[c['target']['node']]['name'];sa=a['samplers'][c['sampler']];x=ac(j,b,sa['output'])[0]
 if c['target']['path']=='rotation':q0[n]=x
 elif n=='pelvis' and c['target']['path']=='translation':p0=x
tr,d=tracks('victory');qt,pt=source_pose(tr,1.2)
# Freeze lower-body and pelvis to source idle to keep planted feet. Only upper body
# rotates from source idle to source victory held point (right arm overhead).
upper=[n for n in q0 if n in qt and any(k in n for k in ['spine','clavicle','upperarm','lowerarm','hand','neck','head','shoulder','elbow','forearm','wrist'])]
T=np.linspace(0,2.4,73)
def alpha(t):
 x=np.clip(t/1.05 if t<1.05 else (2.4-t)/1.05 if t>1.35 else 1,0,1);return x*x*(3-2*x)
A=np.array([alpha(t)for t in T]);seq={}
for n in q0:
 seq[n]=(Slerp([0,1],Rotation.from_quat([q0[n],qt[n]]))(A).as_quat() if n in upper else np.repeat(np.array(q0[n])[None,:],len(T),axis=0)).astype(np.float32)
 seq[n][-1]=seq[n][0]
# Constant pelvis, measured idle floor correction only.
P=deform(fk(q0,p0));p=p0.copy();p[1]+=.004-P[:,1].min();pp=np.repeat(p[None,:],len(T),axis=0).astype(np.float32)
J=copy.deepcopy(j);BIN=bytearray(b)
def arr(x,typ):
 x=np.ascontiguousarray(x,np.float32);BIN.extend(bytes(-len(BIN)%4));o=len(BIN);BIN.extend(x.tobytes());vi=len(J['bufferViews']);J['bufferViews'].append({'buffer':0,'byteOffset':o,'byteLength':x.nbytes});i=len(J['accessors']);a={'bufferView':vi,'componentType':5126,'count':len(x),'type':typ}
 if typ=='SCALAR':a.update(min=[float(x.min())],max=[float(x.max())])
 J['accessors'].append(a);return i
clip={'name':'victory','channels':[],'samplers':[]};ti=arr(T,'SCALAR')
for n,x in seq.items():
 clip['channels'].append({'sampler':len(clip['samplers']),'target':{'node':B[n],'path':'rotation'}});clip['samplers'].append({'input':ti,'output':arr(x,'VEC4'),'interpolation':'LINEAR'})
clip['channels'].append({'sampler':len(clip['samplers']),'target':{'node':B['pelvis'],'path':'translation'}});clip['samplers'].append({'input':ti,'output':arr(pp,'VEC3'),'interpolation':'LINEAR'});J['animations'].append(clip);J['buffers'][0]['byteLength']=len(BIN)
js=json.dumps(J,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*(-len(js)%4);BIN.extend(bytes(-len(BIN)%4));raw=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(BIN))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(BIN),b'BIN\0')+BIN
out=R/'bones_victory.glb';out.write_bytes(raw);jj,bb=read(out);assert bb[:len(b)]==b and jj['animations'][:-1]==j['animations'];assert all(jj[k]==j[k]for k in ['nodes','meshes','skins','materials','images','textures','samplers'])
ip={n:Slerp(T,Rotation.from_quat(x))for n,x in seq.items()};times=np.linspace(0,2.4,289);rows=[];prev=None;rate=0.;foot0=None
# Distal sword-only points, avoid near-hilt intentional human hand grip; contact proxy not collision.
D=np.linalg.norm(v[weapon_ids]-hand_rest,axis=1);blade=weapon_ids[D>.27]
for t in times:
 q={n:ip[n]([t]).as_quat()[0]for n in seq};G=fk(q,p);P=deform(G);hand=G[hand_i,:3,3];head=G[names.index('head'),:3,3];tip=((G@ib)[hand_i]@np.r_[v[tip_id],1.])[:3]
 if prev:rate=max(rate,max(np.degrees((Rotation.from_quat(prev[n]).inv()*Rotation.from_quat(q[n])).magnitude())*120 for n in q))
 prev=q
 if foot0 is None:foot0=P[foot_ids].copy()
 rows.append({'t':float(t),'floor_mm':float(P[:,1].min()*1000),'sole_mm':float(P[foot_ids,1].min()*1000),'sole_drift_max_mm':float(np.linalg.norm(P[foot_ids]-foot0,axis=1).max()*1000),'blade_to_head_surface_nn_mm':float(cKDTree(P[head_ids]).query(P[blade])[0].min()*1000),'hand_above_head_mm':float((hand[1]-head[1])*1000),'sword_tip_y_mm':float(tip[1]*1000)})
rec={'source_main_git':'187d83e7d67b6a1a1d0b7cacc1cd496cae10cfbc','source_motion_git':'8c4c5315a13498b591b8ce2ca5f348bae2566304','source_victory_duration':d,'source_victory_hold_frame_sec':1.2,'candidate_git':hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest(),'candidate_sha256':hashlib.sha256(raw).hexdigest(),'original_binary_mesh_skin_other_clips_exact':True,'duration_s':2.4,'max_joint_speed_deg_s':rate,'loop_endpoint_exact':all(np.array_equal(x[0],x[-1])for x in seq.values()),'foot_pose_frozen':True,'source_derived_note':'Actual source victory clip 2.4s contains fast turns; direct source idle→victory held upperbody pose eased 1.05s rise, .30s hold, 1.05s return; source lowerbody preserved from exact main idle. No full raw source clone. Blade nearest vertex is distance proxy only.','ranges':{k:[min(r[k]for r in rows),max(r[k]for r in rows)]for k in rows[0]if k!='t'},'samples':rows}
(R/'victory_receipt.json').write_text(json.dumps(rec,indent=2));print({k:v for k,v in rec.items()if k!='samples'})
