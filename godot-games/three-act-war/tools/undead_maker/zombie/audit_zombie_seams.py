"""Independent seam sampling on final emitted GLB; nearest surface vertices only."""
from zombie_maker import *
from scipy.spatial import cKDTree
P=ROOT/'output';path=P/'zombie.glb';j,b=read_glb(path.read_bytes());nodes=j['nodes'];sk=j['skins'][0];ib=access(j,b,sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);dom_names=[nodes[i]['name'] for i in sk['joints']];pr=j['meshes'][0]['primitives'][0];att=pr['attributes'];v=access(j,b,att['POSITION']);Q=access(j,b,att['JOINTS_0']).astype(int);W=access(j,b,att['WEIGHTS_0']);V=np.c_[v,np.ones(len(v))]
dom=Q[np.arange(len(Q)),W.argmax(1)];sole={side:(np.array([dom_names[x].endswith('_'+side) and any(k in dom_names[x] for k in ['foot','ball']) for x in dom]))&(v[:,1]<.055) for side in ['l','r']}
hands={side:np.array([dom_names[x].endswith('_'+side) and any(k in dom_names[x] for k in ['hand','thumb','index','middle','ring','pinky']) for x in dom])for side in ['l','r']};torso=np.array([dom_names[x] in ['spine_01','spine_02','spine_03','pelvis']for x in dom]);parents={c:i for i,n in enumerate(nodes) for c in n.get('children',[])}
def tracks(a):
 d={}
 for c in a['channels']:
  t=a['samplers'][c['sampler']];key=(c['target']['node'],c['target']['path']);x=access(j,b,t['input']).ravel();y=access(j,b,t['output']);d[key]=(x,y,Slerp(x,Rotation.from_quat(y)) if key[1]=='rotation' and len(x)>1 else None)
 return d
def val(tr,i,k,t,default):
 if (i,k) not in tr:return np.array(default)
 x,y,s=tr[i,k];t=np.clip(t,x[0],x[-1]);return s([t]).as_quat()[0] if s else np.array([np.interp(t,x,y[:,k]) for k in range(y.shape[1])])
def poses(tr,t):
 G={}
 def g(i):
  if i not in G:
   n=nodes[i];m=np.eye(4);m[:3,:3]=Rotation.from_quat(val(tr,i,'rotation',t,n.get('rotation',[0,0,0,1]))).as_matrix()*val(tr,i,'scale',t,n.get('scale',[1,1,1]));m[:3,3]=val(tr,i,'translation',t,n.get('translation',[0,0,0]));G[i]=(g(parents[i]) if i in parents else np.eye(4))@m
  return G[i]
 return np.stack([g(i) for i in sk['joints']])
def deform(G):
 m=G@ib;return np.einsum('nv,nvi->ni',W,np.einsum('nvij,nj->nvi',m[Q],V))[:,:3]

f=access(j,b,pr['indices']).reshape(-1,3);source_ids=np.unique(f[:6332].ravel());bridge_ids=np.unique(f[6332:6332+576].ravel());other_ids=np.unique(f[6332+576:].ravel())
base,sb=read_glb(source('human_m.glb'));g0=global_pos(base);gn={n['name']:i for i,n in enumerate(base['nodes'])};report={}
for side in ['r','l']:
 h=g0[gn['hand_'+side]];e=g0[gn['lowerarm_'+side]];A=g0[gn['upperarm_'+side]]
 wr=bridge_ids[np.linalg.norm(v[bridge_ids]-h,axis=1)<.055];hand=source_ids[np.linalg.norm(v[source_ids]-h,axis=1)<.055]
 el=bridge_ids[np.linalg.norm(v[bridge_ids]-e,axis=1)<.065];sh=bridge_ids[np.linalg.norm(v[bridge_ids]-A,axis=1)<.075];cover=other_ids[np.linalg.norm(v[other_ids]-A,axis=1)<.13]
 assert len(wr) and len(hand) and len(el) and len(sh) and len(cover)
 report[side]={'wrist_bridge_vertex_count':len(wr),'source_wrist_vertex_count':len(hand),'shoulder_bridge_vertex_count':len(sh),'sampled':{}}
 for a in j['animations']:
  tr=tracks(a);d=max(x[0][-1] for x in tr.values());rows=[]
  for t in np.linspace(0,d,25):
   p=deform(poses(tr,t));rows.append({'t':float(t),'wrist_surface_nearest_mm':float(cKDTree(p[hand]).query(p[wr],k=1)[0].min()*1000),'shoulder_cover_nearest_mm':float(cKDTree(p[cover]).query(p[sh],k=1)[0].min()*1000)})
  report[side]['sampled'][a['name']]={'max_wrist_vertex_nearest_mm':max(x['wrist_surface_nearest_mm'] for x in rows),'max_shoulder_cover_vertex_nearest_mm':max(x['shoulder_cover_nearest_mm'] for x in rows),'rows':rows}
result={'glb_sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'note':'Closest evaluated skin-surface vertices, not a volume collision proof. Actual rest and motion views establish appearance. Flesh bridge covers intentionally missing anatomy beneath source human clothing; original source hand positions/weights unchanged.', 'sides':report}
(P/'zombie_seam_audit.json').write_text(json.dumps(result,indent=2))
for side,r in report.items():print(side,{k:[v['max_wrist_vertex_nearest_mm'],v['max_shoulder_cover_vertex_nearest_mm']] for k,v in r['sampled'].items()})
