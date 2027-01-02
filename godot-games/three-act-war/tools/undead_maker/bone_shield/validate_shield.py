"""Independent exact GLB role motion and moving equipment clearance/contact screen."""
from pathlib import Path
import sys,json,hashlib,numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
from undead_maker import *
from scipy.spatial import cKDTree
from glbcheck import trs
R=Path(__file__).resolve().parent
J,b=read_glb((R/'output/bone_shield.glb').read_bytes());base,bb=read_glb((R/'input/skeleton_pirate.glb').read_bytes());src,sb=read_glb((R/'input/human_m.glb').read_bytes());rec=json.loads((R/'output/bone_shield_receipt.json').read_text())
assert J['skins']==base['skins'];assert np.array_equal(access(J,b,J['skins'][0]['inverseBindMatrices']),access(base,bb,base['skins'][0]['inverseBindMatrices']))
assert all({k:v for k,v in n.items() if k!='children'}=={k:v for k,v in o.items() if k!='children'} for n,o in zip(J['nodes'][:70],base['nodes'][:70]))
pr=J['meshes'][0]['primitives'][0];attrs=pr['attributes'];P=access(J,b,attrs['POSITION']);N=access(J,b,attrs['NORMAL']);U=access(J,b,attrs['TEXCOORD_0']);W=access(J,b,attrs['WEIGHTS_0']);j=access(J,b,attrs['JOINTS_0']);F=access(J,b,pr['indices']).reshape(-1,3)
assert np.isfinite(P).all() and np.isfinite(N).all() and np.isfinite(U).all() and np.max(abs(W.sum(1)-1))<1e-5
B=J['skins'][0]['joints'];names={J['nodes'][k]['name']:i for i,k in enumerate(B)};ns={n['name']:i for i,n in enumerate(J['nodes'])};par={k:i for i,n in enumerate(J['nodes']) for k in n.get('children',[])};ib=access(J,b,J['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
dom=j[np.arange(len(j)),W.argmax(1)];sword=np.unique(F[-190:-40]);grip=np.unique(F[-40:]);frame=rec['shield_frame_m'];C,X,Y,Z=map(np.asarray,[frame['center'],frame['x'],frame['y'],frame['outward']]);rad=frame['radius'];G=np.array(rec['grip_center_rest_m'])
report={}
for ani in J['animations']:
 name=ani['name'];source=next(a for a in src['animations'] if a['name']==rec['motion'][name]['source_clip']);sm={(src['nodes'][c['target']['node']]['name'],c['target']['path']):source['samplers'][c['sampler']] for c in source['channels']};tracks={};keys=0
 for c in ani['channels']:
  n=J['nodes'][c['target']['node']]['name'];path=c['target']['path'];s=ani['samplers'][c['sampler']];t=access(J,b,s['input']).ravel();v=access(J,b,s['output']);tracks[n,path]=(t,v)
  if (n,path) in sm:
   old=sm[n,path];assert np.array_equal(t,access(src,sb,old['input']).ravel())
   if path=='rotation':assert np.array_equal(v,access(src,sb,old['output']));keys+=len(t)
 def interp(k,t,default):
  if k not in tracks:return np.asarray(default,float)
  ts,v=tracks[k];t=np.clip(t,ts[0],ts[-1])
  return Slerp(ts,Rotation.from_quat(v))([t]).as_quat()[0] if k[1]=='rotation' else np.array([np.interp(t,ts,v[:,q]) for q in range(v.shape[1])])
 def node_matrix(n,t):
  nd=J['nodes'][ns[n]];return trs(nd,interp((n,'translation'),t,nd.get('translation',[0,0,0])),interp((n,'rotation'),t,nd.get('rotation',[0,0,0,1])),interp((n,'scale'),t,nd.get('scale',[1,1,1])))
 dur=max(t[-1] for t,v in tracks.values());rows=[];byjoint={};sword_hits=0;contact=[]
 for t in np.linspace(0,dur,81):
  glob={}
  for i,n in enumerate(J['nodes'][:70]):
   q=node_matrix(n['name'],t);glob[i]=glob[par[i]]@q if i in par else q
  M=np.stack([glob[k] for k in B])@ib;v=(np.einsum('vjik,vk->vji',M[j],np.c_[P,np.ones(len(P))])*W[:,:,None]).sum(1)[:,:3]
  S=node_matrix('shield_plate',t);q=(np.c_[v,np.ones(len(v))]@np.linalg.inv(S).T)[:,:3]-C;rr=np.sqrt((q@X)**2+(q@Y)**2);zz=q@Z;rear=np.where(rr<rad*.28,.026,.009);front=np.where(rr<rad*.28,.067,.030);mask=(rr<rad)&(zz>=-rear)&(zz<=front);ids=np.flatnonzero(mask);rows.append(len(ids));sword_hits+=int(np.intersect1d(ids,sword).size)
  for k,count in zip(*np.unique(dom[ids],return_counts=True)):byjoint[B[k]]=byjoint.get(B[k],0)+int(count)
  # Grip strap endpoints physically meet their actual held grip and rear plane, sampled.
  vals=[]
  for k in ['shield_grip_strap_a','shield_grip_strap_b']:
   T=node_matrix(k,t);st=T[:3,3];en=(T@np.array([0,1,0,1]))[:3];grip_dist=float(cKDTree(v[grip]).query(st)[0]*1000);end_local=(np.linalg.inv(S)@np.r_[en,1])[:3]-C;rear_dev=abs(float(end_local@Z)+.009)*1000;vals.append([grip_dist,rear_dev])
  contact.append(vals)
 a=np.array(contact)
 report[name]={'exact_rotation_keys':keys,'samples':len(rows),'plate_volume_hit_frames':int(np.sum(np.asarray(rows)>0)),'peak_plate_vertex_hits':max(rows),'sword_hit_vertex_samples':sword_hits,'hit_joints':{J['nodes'][k]['name']:v for k,v in sorted(byjoint.items(),key=lambda kv:-kv[1])},'grip_start_nearest_handle_max_mm':float(a[:,:,0].max()),'strap_end_rear_plane_deviation_max_mm':float(a[:,:,1].max())}
res={'role':'bone_shield','glb_sha256':hashlib.sha256((R/'output/bone_shield.glb').read_bytes()).hexdigest(),'exact_source_rig_rest_inverse_bind':True,'one_atlas_material':len(J['images'])==len(J['materials'])==1,'triangle_count':rec['triangle_count'],'motion':report,'limitation':'Dense vertex volume screen / strap endpoints, not exact triangle collision certification.'}
(R/'output/bone_shield_exact_qa.json').write_text(json.dumps(res,indent=2));print(json.dumps(res,indent=2))
