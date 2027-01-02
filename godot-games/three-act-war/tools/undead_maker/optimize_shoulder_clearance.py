"""Bounded source-aware medial pauldron adjustment. Outer rest silhouette fixed.
Sample original motion exact, count non-coplanar triangle crossings in local armor.
"""
from undead_maker import *
import argparse
from audit_repairs import crossing_pairs,faces_in_atlas
parser=argparse.ArgumentParser();parser.add_argument('--model',required=True);parser.add_argument('--receipt',required=True);parser.add_argument('--output',default=str(ROOT/'output/bones_shoulder_search.json'));args=parser.parse_args();p=Path(args.model);j,b=read_glb(p.read_bytes());r=json.loads(Path(args.receipt).read_text());q=j['meshes'][0]['primitives'][0];at=q['attributes'];P=access(j,b,at['POSITION']);U=access(j,b,at['TEXCOORD_0']);W=access(j,b,at['WEIGHTS_0']);J=access(j,b,at['JOINTS_0']);F=access(j,b,q['indices']).reshape(-1,3);joints=j['skins'][0]['joints'];names=np.array([j['nodes'][i]['name'] for i in joints]);dom=names[J[np.arange(len(J)),W.argmax(1)]];gp=global_pos(j);pos={j['nodes'][i]['name']:gp[i] for i in joints};nodes=j['nodes'];parents={kid:i for i,n in enumerate(nodes) for kid in n.get('children',[])}
bind=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);chest=faces_in_atlas(U,F,'chest')
opts=[0,.025,.045,.065]
part={};variants={}
for side in ['l','r']:
 sign=1 if side=='l' else -1
 x,z=r['repair_regions_face_ranges']['shoulder_'+side];faces=F[x:z];ids=np.unique(faces);xa,za=r['repair_regions_face_ranges']['shoulder_medial_'+side];cap=F[xa:za];foreF=F[(dom[F]==('lowerarm_'+side)).sum(1)>=2]
 d=(P[ids,0]-pos['upperarm_'+side][0])*sign;w=np.clip((.070-d)/.140,0,1)
 # Linear fade, derivative stays positive even max delta .065m. The outer 70mm is byte-exact.
 part[side]=(faces,ids,cap,foreF,w,sign)
 for a in opts:
  q=P.copy();q[ids,0]+=sign*w*a;variants[side,a]=np.column_stack([q,np.ones(len(q))])
scores={s:{str(a):{'cap_chest':0,'shoulder_chest':0,'shoulder_forearm':0,'frames':0} for a in opts} for s in part}
for a in j['animations']:
 tracks={};duration=0
 for c in a['channels']:
  sm=a['samplers'][c['sampler']];t=access(j,b,sm['input']).ravel();x=access(j,b,sm['output']);duration=max(duration,float(t[-1]));tracks[c['target']['node'],c['target']['path']]=(t,x)
 tt=np.linspace(0,duration,5);ip={}
 for key,(t,x) in tracks.items():ip[key]=Slerp(t,Rotation.from_quat(x))(np.clip(tt,t[0],t[-1])).as_matrix() if key[1]=='rotation' else np.column_stack([np.interp(tt,t,x[:,i]) for i in range(3)])
 for i in range(len(tt)):
  glob={}
  for k,n in enumerate(nodes[:70]):
   m=np.eye(4);m[:3,:3]=ip[k,'rotation'][i] if (k,'rotation') in ip else np.eye(3);m[:3,3]=ip[k,'translation'][i] if (k,'translation') in ip else n.get('translation',[0,0,0]);glob[k]=(glob[parents[k]]@m if k in parents else m)
  M=np.stack([glob[k]@bind[q] for q,k in enumerate(joints)]);MM=M[J]
  for side,(f,ids,cap,fore,w,sign) in part.items():
   for delta in opts:
    V=variants[side,delta];S=(np.einsum('vjik,vk->vji',MM,V)*W[:,:,None]).sum(1)[:,:3];z=scores[side][str(delta)];z['cap_chest']+=crossing_pairs(S[cap],S[chest]);z['shoulder_chest']+=crossing_pairs(S[f],S[chest]);z['shoulder_forearm']+=crossing_pairs(S[f],S[fore]);z['frames']+=1
 print(a['name'],scores,flush=True)
result={'input_sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'input_git_blob':sha_git(p.read_bytes()),'candidates_m':opts,'medial_fade':'d in [-.07,+.07], 1→0; outer local rest silhouette beyond +70mm unchanged','scores':scores,'selected':{s:min(sc,key=lambda k:sc[k]['cap_chest']*3+sc[k]['shoulder_chest']+sc[k]['shoulder_forearm']) for s,sc in scores.items()},'note':'5 original motion frames / clip; actual non-coplanar surface triangle crossing pairs. No exhaustive collision guarantee.'}
Path(args.output).write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2))
