"""Audit exact animation channels, never import mesh, texture or fabricate missing motion."""
import hashlib,json,pathlib,struct,sys,math
import numpy as np
PINS=['072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661','2fe26ab324f2b39f9033ae5241b48d2b5d5e15d4072ab9b4982c6a18e01a2753']
def read(path,pin):
 r=pathlib.Path(path).read_bytes();assert hashlib.sha256(r).hexdigest()==pin and r[:4]==b'glTF';l=struct.unpack_from('<I',r,12)[0];j=json.loads(r[20:20+l]);return j,r[28+l:]
def read_accessor(j,b,i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];assert a['componentType']==5126 and 'sparse' not in a
 c={'SCALAR':1,'VEC3':3,'VEC4':4}[a['type']];o=v.get('byteOffset',0)+a.get('byteOffset',0);return np.ndarray((a['count'],c),'<f4',b,o,(v.get('byteStride',4*c),4)).copy()
def angular_span(q):
 q=q.astype(float);q/=np.linalg.norm(q,axis=1)[:,None];d=np.clip(np.abs(q@q[0]),0,1);return float(np.degrees(2*np.arccos(d)).max())
S,B=read(sys.argv[1],PINS[0]);T,_=read(sys.argv[2],PINS[1]);J=S['skins'][0]['joints'];src={S['nodes'][i]['name']:i for i in J};H=T['skins'][1]['joints'];target={T['nodes'][i]['name']:i for i in H};assert len(src)==69 and len(target)==49 and len(S['animations'])==132
parent={c:i for i,n in enumerate(S['nodes']) for c in n.get('children',[])};tparent={c:i for i,n in enumerate(T['nodes']) for c in n.get('children',[])}
map_={f'{digit}_{k:02}_{side}':f'{"little" if digit=="pinky" else digit}.{k:02}.{side.upper()}' for side in ['l','r'] for digit in ['thumb','index','middle','ring','pinky'] for k in range(1,4)}
assert all(a in src and b in target for a,b in map_.items());ids=set(src[a] for a in map_)
links=[]
for a,b in map_.items():
 sp=S['nodes'][parent[src[a]]]['name'];tp=T['nodes'][tparent[target[b]]]['name'];links.append({'source':a,'target_correspondence_only':b,'source_parent':sp,'target_parent':tp,'rest_local':{k:S['nodes'][src[a]][k] for k in ['translation','rotation','scale'] if k in S['nodes'][src[a]]}})
 # First digit root has direct source wrist parent, target separate palm. Other phalanges correspond by hierarchy; no actual source motion means no rest transform assumption.
 assert (sp==f'hand_{a[-1]}' and tp==f'finger_palm.{a[-1].upper()}') if '_01_' in a else map_[sp]==tp
wrist=['hand_l','hand_r','wrist_h_l','wrist_h_r'];rows=[];all_paths={};finger_channels=0;total=0
for a in S['animations']:
 spans={};fingers=[]
 for ch in a['channels']:
  t=ch['target'];node=t['node'];path=t['path'];name=S['nodes'][node]['name'];all_paths[name+':'+path]=all_paths.get(name+':'+path,0)+1;total+=1
  if node in ids:fingers.append([name,path]);finger_channels+=1
  if name in wrist and path=='rotation':
   sampler=a['samplers'][ch['sampler']];values=read_accessor(S,B,sampler['output']);times=read_accessor(S,B,sampler['input']);assert sampler.get('interpolation','LINEAR') in ['LINEAR','STEP'] and len(values)==len(times)
   spans[name]={'max_excursion_from_first_deg':angular_span(values),'keys':len(times)}
 assert set(spans)==set(wrist)
 rows.append({'clip':a['name'],'digit_channel_count':len(fingers),'digit_channels':fingers,'wrist_rotation':spans})
assert finger_channels==0 and len(set(z['clip'] for z in rows))==132
report={'status':'HOLD_NO_AUTHORED_DIGIT_CHANNELS','source_sha256':PINS[0],'reference_rig_sha256':PINS[1],'source_joint_count':len(src),'target_joint_count':len(target),'source_animation_count':len(rows),'source_total_channels':total,'source_digit_joint_count':len(ids),'source_clips_with_digit_channels':sum(z['digit_channel_count']>0 for z in rows),'source_digit_channels':finger_channels,'source_palm_joints':[n for n in src if 'palm' in n.lower()],'anatomical_name_candidates_only':links,'wrist_nonconstant_clip_count_at_0_01_deg':{n:sum(z['wrist_rotation'][n]['max_excursion_from_first_deg']>.01 for z in rows) for n in wrist},'wrist_max_excursion_deg':{n:max(z['wrist_rotation'][n]['max_excursion_from_first_deg'] for z in rows) for n in wrist},'channel_inventory':all_paths,'clips':rows,'motion_transfer_attempted':False,'source_geometry_or_textures_reused':False,'game_registration':False,'body_curves_changed':False,'reason':'No authored per-digit or palm channel in any source clip. Wrist rotations are body lane only. Direct first-phalanx parent differs (source wrist vs target palm), so no rest-basis equivalence inferred. Missing motion must not be invented.'}
pathlib.Path(sys.argv[3]).write_text(json.dumps(report,indent=2)+'\n');print(json.dumps({k:v for k,v in report.items() if k not in ['clips','anatomical_name_candidates_only','channel_inventory']},indent=2))
