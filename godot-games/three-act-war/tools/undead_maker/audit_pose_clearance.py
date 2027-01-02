"""Sampled geometry distances, not a triangle intersection or approval gate."""
from undead_maker import *
from scipy.spatial import cKDTree
root=ROOT;out=root/'output';j,b=read_glb((out/'bones.glb').read_bytes());joints=j['skins'][0]['joints'];p0=j['meshes'][0]['primitives'][0];at=p0['attributes'];p=access(j,b,at['POSITION']);J=access(j,b,at['JOINTS_0']);W=access(j,b,at['WEIGHTS_0']);f=access(j,b,p0['indices']).reshape(-1,3)
head=np.unique(f[:2688]);helmet=np.flatnonzero((p[:,1]>1.70)&(J[:,0]==next(i for i,k in enumerate(joints) if j['nodes'][k]['name']=='head')))
head=np.unique(np.concatenate([head,helmet]));prop=np.unique(f[-150:]);nodes=j['nodes'];parents={kid:i for i,n in enumerate(nodes) for kid in n.get('children',[])}
bind=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);ids=np.concatenate([head,prop]);v=np.column_stack([p[ids],np.ones(len(ids))]);result={}
for a in j['animations']:
 ts=[];tracks={}
 for c in a['channels']:
  s=a['samplers'][c['sampler']];t=access(j,b,s['input']).ravel();x=access(j,b,s['output']);ts.extend(t)
  tracks[c['target']['node'],c['target']['path']]=(t,x)
 tt=np.linspace(0,max(ts),101);ip={}
 for k,(t,x) in tracks.items():
  ip[k]=Slerp(t,Rotation.from_quat(x))(np.clip(tt,t[0],t[-1])).as_matrix() if k[1]=='rotation' else np.column_stack([np.interp(tt,t,x[:,q]) for q in range(3)])
 mins=[]
 for i in range(len(tt)):
  glob={}
  for k,n in enumerate(nodes[:70]):
   m=np.eye(4);m[:3,:3]=ip[k,'rotation'][i] if (k,'rotation') in ip else np.eye(3);m[:3,3]=ip[k,'translation'][i] if (k,'translation') in ip else n.get('translation',[0,0,0]);glob[k]=(glob[parents[k]]@m if k in parents else m)
  M=np.stack([glob[k]@bind[q] for q,k in enumerate(joints)]);skin=(np.einsum('vjik,vk->vji',M[J[ids]],v)*W[ids,:,None]).sum(1)[:,:3];d=cKDTree(skin[:len(head)]).query(skin[len(head):])[0];mins.append(float(d.min()))
 result[a['name']]={'frames_sampled':len(tt),'min_vertex_distance_m':min(mins),'t_at_min_s':float(tt[np.argmin(mins)]),'samples_below_15mm':sum(q<.015 for q in mins),'note':'Nearest vertex only; overlapping triangles can be missed.'}
(out/'bones_pose_clearance.json').write_text(json.dumps(result,indent=2));print(result)
