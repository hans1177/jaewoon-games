import sys,copy,json,hashlib,struct,pathlib,numpy as np
from scipy.spatial.transform import Rotation,Slerp
base,out=map(pathlib.Path,sys.argv[1:3]);sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest();assert sha(base)=='126e69676f3581a1263f8a7aa187518ee1bff7d248ecf9c752ddef5b40477d5c' and not out.exists();b=base.read_bytes();n=struct.unpack_from('<I',b,12)[0];tj=json.loads(b[20:20+n]);tb=b[28+n:];j=copy.deepcopy(tj);buf=bytearray(tb);assert len(tj['animations'])==149;names={n['name']:i for i,n in enumerate(tj['nodes'])};parents={c:i for i,n in enumerate(tj['nodes']) for c in n.get('children',[])};look={a['name']:a for a in tj['animations']}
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
keys=[(names[x],'rotation') for x in ['upper_arm.L','forearm.L','hand.L','ReviewShieldPlateAttach']]+[(names['ReviewShieldPlateAttach'],'translation')];attack=read(look['mare_shield2_clearance_review']);contname='mare_walk_run_shield2_clearance_continuous_review';cont=read(look[contname]);fixed={k:sample(attack,0,k) for k in keys};selection=json.loads(pathlib.Path('transition-phase-retention.json').read_text());assert selection['peak']==0 and selection['samples']==179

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
new_cont='mare_walk_run_shield2_phase_guard_review';T2=2.666662295659382;TA=2.9666622956593818
smooth=lambda u:u*u*u*(u*(6*u-15)+10)
def gen(k,t,old):
 if t>=TA:return fixed[k]
 factor=(.10+.20*(1-smooth(np.clip((t-.85)/.25,0,1))))*(1-smooth(np.clip((t-T2)/(TA-T2),0,1)))
 return blend(fixed[k],old,float(factor),k)
cc=append_from(contname,new_cont,gen);assert j['animations'][:149]==tj['animations'];assert j['nodes']==tj['nodes'] and j['skins']==tj['skins'] and j['meshes']==tj['meshes'] and bytes(buf[:len(tb)])==tb
j['buffers'][0]['byteLength']=len(buf);z=json.dumps(j,separators=(',',':')).encode();z+=b' '*((-len(z))%4);out.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(z)+8+len(buf))+struct.pack('<II',len(z),0x4E4F534A)+z+struct.pack('<II',len(buf),0x004E4942)+buf)
receipt={'status':'HOLD_VIRTUAL_SHIELD_CONTINUOUS_VISUAL_REVIEW','base_sha256':sha(base),'output_sha256':sha(out),'new_continuous':new_cont,'prior149_animation_objects_exact':True,'original_bin_prefix_exact':True,'geometry_skin_nodes_exact':True,'changed_targets_only':[[tj['nodes'][k[0]]['name'],k[1]] for k in keys],'walk_source_retention':.3,'run_source_retention':.1,'fade_walk_to_run':[.85,1.10],'fade_run_to_attack':[T2,TA],'all_right_root_legs_digits_attack_timing_exact':True,'visual_approval':False,'game_registration':False};out.with_suffix('.json').write_text(json.dumps(receipt,indent=2));print(sha(out),flush=True)
