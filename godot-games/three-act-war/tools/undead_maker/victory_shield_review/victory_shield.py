"""Independent role-compatible shield victory; shield arm/props kept exact base pose."""
from pathlib import Path
import sys
R=Path(__file__).resolve().parent
sys.path.insert(0,str(R.parent/'ready-bones-work'))
from ready_maker import *
R=Path(__file__).resolve().parent
m=Model('bone_shield');j,b=m.j,m.b
SOURCE=R.parent/'soul-work/input/human_m.glb';assert git(SOURCE)=='8c4c5315a13498b591b8ce2ca5f348bae2566304';h,hb=read(SOURCE);H={n['name']:i for i,n in enumerate(h['nodes'])};A=next(a for a in h['animations']if a['name']=='victory');source={}
for c in A['channels']:
 s=A['samplers'][c['sampler']];n=h['nodes'][c['target']['node']]['name'];p=c['target']['path'];x=ac(h,hb,s['input']).ravel();y=ac(h,hb,s['output']);source[n,p]=(x,y,Slerp(x,Rotation.from_quat(y))if p=='rotation' and len(x)>1 else None)
# Existing same-role shield block baseline, exact equipment side.
tr,du=m.tracks('block');base=m.base(tr,0.46);P0,G0=m.skin(base);dy=.004-P0[m.used,1].min();base['pelvis','translation']+=np.array([0,dy,0]);P0,G0=m.skin(base)
# Keep left arm, chest and pelvis unchanged, including exact shield relative transforms.
# Raise sword arm only from actual source victory held point 1.2s; head can make a small
# celebratory turn if it stays visually clear. Avoid copying generic dual-arm action into shield.
upper=[k for k in tr if k in source and k[1]=='rotation' and (k[0] in ['neck_01','head'] or (k[0].endswith('_r')and any(s in k[0]for s in ['clavicle','upperarm','lowerarm','hand','shoulder','elbow','forearm','wrist'])))]
def source_rotation(k,t):
 n,p=k;x,y,s=source[k];src=s([float(np.clip(t,x[0],x[-1]))]).as_quat()[0]if s else y[0];r0=Rotation.from_quat(h['nodes'][H[n]].get('rotation',[0,0,0,1]));rr=Rotation.from_quat(m.nd[m.B[n]].get('rotation',[0,0,0,1]));return (rr*r0.inv()*Rotation.from_quat(src)).as_quat()
D=2.4;T=np.linspace(0,D,73)
def alpha(t):
 u=np.clip(t/1.05 if t<1.05 else (D-t)/1.05 if t>1.35 else 1,0,1);return u*u*(3-2*u)
target={k:source_rotation(k,1.2)for k in upper};seq={}
for k in tr:
 if k in upper:seq[k]=Slerp([0,1],Rotation.from_quat([base[k],target[k]]))([alpha(t)*(.35 if k[0]in ['head','neck_01']else 1)for t in T]).as_quat()
 else:seq[k]=np.repeat(base[k][None,:],len(T),axis=0)
 # Shield is static with actual unchanged left-hand chain except constant base floor correction.
 if k[0]in m.props and k[1]=='translation':seq[k]+=np.array([0,dy,0])
 seq[k][-1]=seq[k][0]
# Exact source main binary prefix and all existing objects/animations retained.
J=copy.deepcopy(j);BIN=bytearray(b)
def arr(x,typ):
 x=np.ascontiguousarray(x,np.float32);BIN.extend(bytes(-len(BIN)%4));ofs=len(BIN);BIN.extend(x.tobytes());vi=len(J['bufferViews']);J['bufferViews'].append({'buffer':0,'byteOffset':ofs,'byteLength':x.nbytes});i=len(J['accessors']);d={'bufferView':vi,'componentType':5126,'count':len(x),'type':typ}
 if typ=='SCALAR':d.update(min=[float(x.min())],max=[float(x.max())])
 J['accessors'].append(d);return i
assert not any(a['name']=='victory'for a in J['animations']);A2={'name':'victory','channels':[],'samplers':[]};it=arr(T,'SCALAR')
for (n,p),x in seq.items():
 A2['channels'].append({'sampler':len(A2['samplers']),'target':{'node':m.B[n],'path':p}});A2['samplers'].append({'input':it,'output':arr(x,'VEC4'if p=='rotation'else 'VEC3'),'interpolation':'LINEAR'})
J['animations'].append(A2);J['buffers'][0]['byteLength']=len(BIN);js=json.dumps(J,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*(-len(js)%4);BIN.extend(bytes(-len(BIN)%4));raw=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(BIN))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(BIN),b'BIN\0')+BIN;out=R/'bone_shield_victory.glb';out.write_bytes(raw);J2,BB=read(out);assert BB[:len(b)]==b and J2['animations'][:-1]==j['animations'];assert all(J2[k]==j[k]for k in ['nodes','meshes','skins','materials','images','textures','samplers']);assert J2['accessors'][:len(j['accessors'])]==j['accessors'] and J2['bufferViews'][:len(j['bufferViews'])]==j['bufferViews']
# Serialized audit including exact base fixed pose and source shield registration.
trs={};rates={}
for c in J2['animations'][-1]['channels']:
 s=J2['animations'][-1]['samplers'][c['sampler']];k=(J2['nodes'][c['target']['node']]['name'],c['target']['path']);t=ac(J2,BB,s['input']).ravel();x=ac(J2,BB,s['output']);assert x[0].tobytes()==x[-1].tobytes();trs[k]=(t,x,Slerp(t,Rotation.from_quat(x))if k[1]=='rotation'else None)
 if k[1]=='rotation':rates[str(k)]=float(np.max((Rotation.from_quat(x[:-1]).inv()*Rotation.from_quat(x[1:])).magnitude()*180/np.pi/np.diff(t)))
assert max(rates.values())<=200.,max(rates.values())
handi=m.jidx['hand_r'];li=m.jidx['hand_l'];headi=m.jidx['head'];bind=np.linalg.inv(m.ib);handrest=bind[handi,:3,3];weapon=m.used[(m.dom[m.used]==handi)&(np.linalg.norm(m.v[m.used]-handrest,axis=1)>.25)];headids=m.used[np.isin(m.dnames[m.used],['head','neck_01'])];assert len(weapon)>=8
rows=[];ref=None;refG=None;refprop=None
for t in np.linspace(0,D,289):
 q=m.base(trs,t);P,G=m.skin(q);plate=m.prop(q,'shield_plate');hand=G[handi,:3,3];head=G[headi,:3,3]
 if ref is None:ref=P.copy();refG=G.copy();refprop=plate.copy()
 row={'t':float(t),'floor_mm':float(P[m.used,1].min()*1000),'sole_drift_mm':float(np.max(np.linalg.norm(P[m.soles]-ref[m.soles],axis=1))*1000),'sword_to_head_vertex_mm':float(cKDTree(P[headids]).query(P[weapon])[0].min()*1000),'sword_to_shield_vertex_mm':float(cKDTree(plate).query(P[weapon])[0].min()*1000),'shield_to_head_vertex_mm':float(cKDTree(P[headids]).query(plate)[0].min()*1000),'shield_center_drift_mm':float(np.max(np.linalg.norm(plate-refprop,axis=1))*1000),'left_hand_drift_mm':float(np.linalg.norm(G[li,:3,3]-refG[li,:3,3])*1000),'sword_hand_above_head_mm':float((hand[1]-head[1])*1000),'plate_floor_mm':float(plate[:,1].min()*1000)}
 rows.append(row)
rec={'source_main_git':git(m.path),'source_motion_git':git(SOURCE),'source_victory_pose_s':1.2,'candidate_git':git(out),'candidate_sha256':hashlib.sha256(raw).hexdigest(),'original_objects_binary_prefix_exact':True,'original_clip_count':len(j['animations']),'duration_s':D,'new_tracks':len(A2['channels']),'max_serialized_deg_s':max(rates.values()),'seamless_endpoints_exact':True,'source_method':'Source victory 1.2s right arm only, head/neck at .35 blend; left shield arm/chest/lowerbody and exact raised source block .46s shield+strap pose preserved throughout. Mild constant ground offset applied to both body and props. 1.05s rise/.30hold/1.05s return. No generic dual-arm transfer.','ranges':{k:[min(r[k]for r in rows),max(r[k]for r in rows)]for k in rows[0]if k!='t'},'rows_120hz':rows}
(R/'shield_victory_receipt.json').write_text(json.dumps(rec,indent=2));print({k:v for k,v in rec.items()if k!='rows_120hz'},flush=True)
