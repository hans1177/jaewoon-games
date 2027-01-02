"""Measure actual source-animation skin contact and apply only scene-root floor offsets."""
from ghoul_maker import *
from scipy.spatial import cKDTree
P=ROOT/'output';path=P/'ghoul.glb';j,b=read_glb(path.read_bytes());nodes=j['nodes'];sk=j['skins'][0];ib=access(j,b,sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);dom_names=[nodes[i]['name'] for i in sk['joints']];pr=j['meshes'][0]['primitives'][0];att=pr['attributes'];v=access(j,b,att['POSITION']);Q=access(j,b,att['JOINTS_0']).astype(int);W=access(j,b,att['WEIGHTS_0']);V=np.c_[v,np.ones(len(v))]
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
wr=Writer(j,b);root=len(nodes);wr.j['nodes'].append({'name':'ghoul_ground_correction','children':[0]});wr.j['scenes'][0]['nodes']=[root];report={}
for a in wr.j['animations']:
 name=a['name'];tr=tracks(next(t for t in j['animations'] if t['name']==name));duration=max(t[0][-1] for t in tr.values());ts=np.unique(np.r_[np.linspace(0,duration,int(duration*60)+2),*[t[0] for t in tr.values()]]).astype(np.float32);ts=np.unique(ts);rows=[];offset=[]
 for t in ts:
  G=poses(tr,float(t));p=deform(G);minimum=float(p[:,1].min());l=float(p[sole['l'],1].min());r=float(p[sole['r'],1].min());foot_min=min(l,r)
  # Correct floor penetration without changing original local animation data; idle
  # and walk contact phase is grounded, run may legitimately be airborne.
  if name in ['idle','walk']:lift=.004-foot_min if abs(foot_min)<.14 else max(0.,.004-minimum)
  else:lift=max(0.,.004-minimum)
  offset.append([0,lift,0]);tree=cKDTree(p[torso]);rows.append({'t':float(t),'before_body_min_y_mm':minimum*1000,'after_body_min_y_mm':(minimum+lift)*1000,'left_sole_mm':(l+lift)*1000,'right_sole_mm':(r+lift)*1000,'ground_offset_mm':lift*1000,'hand_torso_nearest_vertex_mm':{s:float(tree.query(p[hands[s]],k=1)[0].min()*1000) for s in ['l','r']}})
 i=wr.arr(ts,'SCALAR',limits=True);o=wr.arr(np.asarray(offset,np.float32),'VEC3');a['channels'].append({'sampler':len(a['samplers']),'target':{'node':root,'path':'translation'}});a['samplers'].append({'input':i,'output':o,'interpolation':'LINEAR'})
 report[name]={'sample_count':len(rows),'min_body_before_mm':min(x['before_body_min_y_mm'] for x in rows),'min_body_after_mm':min(x['after_body_min_y_mm'] for x in rows),'max_floor_offset_mm':max(abs(x['ground_offset_mm']) for x in rows),'min_hand_torso_vertex_mm':min(min(x['hand_torso_nearest_vertex_mm'].values()) for x in rows),'samples':rows}
wr.save(path);out=path.read_bytes();p=P/'ghoul_receipt.json';r=json.loads(p.read_text());r['sha256']=hashlib.sha256(out).hexdigest();r['git_blob']=sha_git(out);r['ground_correction']='Added only parent root translations; all Ghoul retargeted local channels per clip untouched. Idle/walk foot grounding; noncontact run retains aerial phases.';p.write_text(json.dumps(r,indent=2));(P/'ghoul_contact.json').write_text(json.dumps(report,indent=2))
for k,z in report.items():print(k,{n:v for n,v in z.items() if n!='samples'})
print('SHA',r['sha256'])
