import sys,copy,json,hashlib,struct,pathlib,numpy as np
from scipy.spatial.transform import Rotation,Slerp
base,out=map(pathlib.Path,sys.argv[1:3]);sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest();assert sha(base)=='312f3a70da64593e78acb55a65b4c693c11e0a2bc38c16fb53a53ef88de26a95' and not out.exists();b=base.read_bytes();n=struct.unpack_from('<I',b,12)[0];tj=json.loads(b[20:20+n]);tb=b[28+n:];j=copy.deepcopy(tj);buf=bytearray(tb);assert len(tj['animations'])==147;names={n['name']:i for i,n in enumerate(tj['nodes'])};parents={c:i for i,n in enumerate(tj['nodes']) for c in n.get('children',[])};look={a['name']:a for a in tj['animations']}
def acc(i):
 a=tj['accessors'][i];v=tj['bufferViews'][a['bufferView']];dt={5126:'<f4',5121:'u1',5123:'<u2',5125:'<u4'}[a['componentType']];n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];return np.frombuffer(tb,dt,count=a['count']*n,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,n).copy()
def read(a):
 out={}
 for c in a['channels']:
  s=a['samplers'][c['sampler']];k=(c['target']['node'],c['target']['path']);t=acc(s['input']).ravel().astype(float);v=acc(s['output']).astype(float);out[k]=(t,v,Slerp(t,Rotation.from_quat(v)) if k[1]=='rotation' else None)
 return out,max(x[0][-1] for x in out.values())
def sample(a,t,k):
 d,ln=a;ts,v,r=d[k];x=np.clip(t,ts[0],ts[-1]);return r([x]).as_quat()[0] if r is not None else np.array([np.interp(x,ts,v[:,c]) for c in range(v.shape[1])])
def blend(a,b,w,k):
 if k[1]=='rotation':return Slerp([0,1],Rotation.from_quat(np.stack([a,b])))([w]).as_quat()[0]
 return (1-w)*a+w*b
def restrot(i):
 n=tj['nodes'][i];r=Rotation.from_quat(n.get('rotation',[0,0,0,1]));return restrot(parents[i])*r if i in parents else r
keys=[(names[x],'rotation') for x in ['upper_arm.L','forearm.L','hand.L','ReviewShieldPlateAttach']]+[(names['ReviewShieldPlateAttach'],'translation')];upper=names['upper_arm.L'];pn=names['ReviewShieldPlateAttach'];refname='mare_run_shield_both_grip_left_grounded_review';attackname='mare_shield_2_both_grip_grounded_review';contname='mare_walk_run_shield2_continuous_review';ref=read(look[refname]);attack=read(look[attackname]);cont=read(look[contname]);selection=json.loads(pathlib.Path('guard-pose-offset-search.json').read_text());best=selection['best'];assert best['axis']=='X' and best['degrees']==-8 and best['plate_forward_offset_m']==.01 and best['full_counts']==[0]*17
fixed={k:sample(ref,ref[1]*.5,k) for k in keys};spinv=restrot(parents[upper]).inv();delta=Rotation.from_rotvec(spinv.apply([1.,0,0])*np.radians(-8));fixed[(upper,'rotation')]=(delta*Rotation.from_quat(fixed[(upper,'rotation')])).as_quat();fixed[(pn,'translation')]+=np.asarray(selection['plate_offset_local_direction'])*.01

def pack(v,typ):
 v=np.ascontiguousarray(v,dtype='<f4');buf.extend(b'\0'*((-len(buf))%4));vi=len(j['bufferViews']);j['bufferViews'].append({'buffer':0,'byteOffset':len(buf),'byteLength':v.nbytes});buf.extend(v.tobytes());i=len(j['accessors']);j['accessors'].append({'bufferView':vi,'componentType':5126,'count':len(v),'type':typ});return i
def append_from(name,new,gen):
 o=look[name];a=copy.deepcopy(o);a['name']=new;found=[]
 for c in a['channels']:
  k=(c['target']['node'],c['target']['path']);s=a['samplers'][c['sampler']]
  if k not in keys:continue
  oldvalues=acc(s['output']);ts=acc(s['input']).ravel().astype(float);values=np.array([gen(k,float(t),oldvalues[i]) for i,t in enumerate(ts)],np.float32)
  if k[1]=='rotation':
   for i in range(1,len(values)):
    if values[i]@values[i-1]<0:values[i]*=-1
  s['output']=pack(values,'VEC4' if k[1]=='rotation' else 'VEC3');found.append(k)
 assert set(found)==set(keys);assert a['channels']==o['channels'];assert all(a['samplers'][c['sampler']]==o['samplers'][c['sampler']] for c in o['channels'] if (c['target']['node'],c['target']['path']) not in keys);j['animations'].append(a);return a
new_attack='mare_shield2_clearance_review';new_cont='mare_walk_run_shield2_clearance_continuous_review';ac=append_from(attackname,new_attack,lambda k,t,old:fixed[k]);T1=1.1166622956593832;R0=.6833333333333333;T2=2.666662295659382;TA=2.9666622956593818
smooth=lambda u:u*u*u*(u*(6*u-15)+10)
def gen(k,t,old):
 if t<T2:return old
 if t>=TA:return fixed[k]
 u=np.clip((t-T2)/(TA-T2),0,1);r=sample(ref,(R0+t-T1)%ref[1],k);return blend(r,fixed[k],smooth(u),k)
cc=append_from(contname,new_cont,gen);assert j['animations'][:147]==tj['animations'];assert j['nodes']==tj['nodes'] and j['skins']==tj['skins'] and j['meshes']==tj['meshes'] and bytes(buf[:len(tb)])==tb
j['buffers'][0]['byteLength']=len(buf);z=json.dumps(j,separators=(',',':')).encode();z+=b' '*((-len(z))%4);out.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(z)+8+len(buf))+struct.pack('<II',len(z),0x4E4F534A)+z+struct.pack('<II',len(buf),0x004E4942)+buf)
receipt={'status':'HOLD_VIRTUAL_SHIELD2_CLEARANCE_VISUAL_REVIEW','base_sha256':sha(base),'output_sha256':sha(out),'new_action':new_attack,'new_continuous':new_cont,'prior147_animation_objects_exact':True,'original_bin_prefix_exact':True,'geometry_skin_nodes_exact':True,'changed_targets_only':[[tj['nodes'][k[0]]['name'],k[1]] for k in keys],'reference':refname,'reference_phase':.5,'source_parent_shoulder_lift_deg':-8,'plate_forward_offset_m':.01,'initial_actual_mesh_collision_pairs_peak_before':371,'actual_sampled17_action_phase_pairs_after':[0]*17,'all_right_root_legs_digits_attack_timing_exact':True,'continuous_early_sequence_exact_except_quaternion_sign_equivalence':True,'continuous_transition_start':T2,'continuous_action_start':TA,'visual_approval':False,'game_registration':False};out.with_suffix('.json').write_text(json.dumps(receipt,indent=2));print(sha(out),flush=True)
