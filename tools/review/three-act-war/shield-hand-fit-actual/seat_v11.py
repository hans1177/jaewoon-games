import json,struct,numpy as np
from pathlib import Path
P=Path(__file__).parent;D=json.load(open(P/'fitted_hand_v11.json'));base=P.parent/'triwar-retarget-review/shield.glb';raw=base.read_bytes();n=struct.unpack_from('<I',raw,12)[0];j=json.loads(raw[20:20+n]);bin=raw[28+n:]
def xyz(i):
 a=j['accessors'][i];u=j['bufferViews'][a['bufferView']];p=np.frombuffer(bin,'<f4',count=a['count']*3,offset=u.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,3);return p[:,[0,2,1]]*[1,-1,1]
report={}
for s,mid in [('L',20),('R',21)]:
 grip=D['grips'][s];center=np.array(grip['center']);a=np.array(grip['cross']);b=np.array(grip['axis']);c=np.array(grip['front']);frame=np.stack([a,b,c],axis=1)
 handle=xyz(j['meshes'][mid]['primitives'][0]['attributes']['POSITION']);hp=(handle-center)@frame;rx=max(abs(hp[:,0]));ry=max(abs(hp[:,2]))
 # Actual ring tessellation y extent slightly inscribed; use exact known
 # circumscribed measured handle ellipse with conservative 0.8mm offset.
 v=np.array(D['parts']['hand.'+s]['vertices']);q=(v-center)@frame;rad=np.hypot(q[:,0]/rx,q[:,2]/ry);safe=np.maximum(rad,1e-9);bound=q[:,[0,2]]/safe[:,None];dv=q[:,[0,2]]-bound;gap=np.linalg.norm(dv,axis=1)
 active=(q[:,1]>hp[:,1].min()+.003)&(q[:,1]<hp[:,1].max()-.003)&(rad>1)&(gap<.006)
 fade=np.clip((.006-gap)/.003,0,1);fade=fade*fade*(3-2*fade)
 distance=np.minimum(np.maximum(gap-.0008,0),.002)*fade*active
 move=dv/np.maximum(gap[:,None],1e-9)*distance[:,None]
 q[:,0]-=move[:,0];q[:,2]-=move[:,1];vv=center+q@frame.T
 assert np.linalg.norm(vv-v,axis=1).max()<=.002000001
 D['parts']['hand.'+s]['vertices']=vv.tolist();report[s]={'actual_measured_handle_radii_m':[float(rx),float(ry)],'handle_t_bounds':hp[:,1].min().item(),'max_movement_mm':float(np.linalg.norm(vv-v,axis=1).max()*1000),'changed_vertices':int((distance>1e-7).sum()),'median_movement_mm':float(np.median(distance[distance>1e-7])*1000),'geometry_scope':'same V11 seated pad vertices only'}
(P/'fitted_hand_v11_seated.json').write_text(json.dumps(D));(P/'seating_receipt.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
