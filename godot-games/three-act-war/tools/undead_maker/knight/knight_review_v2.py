"""Supervisor V2: replace erroneous tack pieces and author source-derived dismount placement.
Preserve exact horse local bone animation and all untouched source mesh vertex data.
"""
from knight_maker import *
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
P=ROOT/'output';p=P/'knight.glb';j,b=read_glb(p.read_bytes());w=Writer(j,b);N=j['nodes'];names={n['name']:i for i,n in enumerate(N)}
hs=j['skins'][0];rs=j['skins'][1];hb=access(j,b,hs['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);rb=access(j,b,rs['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
def skinmat(G,sk,ib,node):return G[node]@ib[sk['joints'].index(node)]
def prep(i):
 p=j['meshes'][N[i]['mesh']]['primitives'][0];at=p['attributes'];v=access(j,b,at['POSITION']);q=access(j,b,at['JOINTS_0']).astype(int);wt=access(j,b,at['WEIGHTS_0']);sk=j['skins'][N[i]['skin']];ib=access(j,b,sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);return np.c_[v,np.ones(len(v))],q,wt,sk['joints'],ib
def skin(d,G):
 v,q,wt,k,ib=d;M=np.stack([G[z] for z in k])@ib;return np.einsum('nv,nvi->ni',wt,np.einsum('nvij,nj->nvi',M[q],v))[:,:3]
# Select only the four original tack components that cause the cited errors.
tack=j['meshes'][4]['primitives'][0];attrs=tack['attributes'];v=access(j,b,attrs['POSITION']);f=access(j,b,tack['indices']).reshape(-1,3);u,inv=np.unique(np.round(v,5),axis=0,return_inverse=True);q=inv[f];e=np.concatenate([q[:,[0,1]],q[:,[1,2]],q[:,[2,0]]]);_,z=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(u),len(u))),directed=False);labels=z[q[:,0]]
bad=[3,35,10,31,8];assert [int(np.sum(labels==i)) for i in bad]==[60,60,40,40,48]
old={k:access(j,b,a) for k,a in attrs.items()};uv0=old['TEXCOORD_0'][np.unique(f[labels==3])].mean(0)
class TackUV:
 def sample(self,name,p):return uv0
m=Mesh(TackUV());bi=hs['joints'].index(names['spine2'])
# Correct loop is across the boot's width, not a solid narrow longitudinal cuboid.
# Preserve original hanging straps, anchor and shoe contact plane; no fake floor pieces.
for sg in [-1,1]:
 x=sg*.37;points=[(x,1.201,.110),(x-sg*.105,1.143,.124),(x-sg*.105,1.041,.135),(x+sg*.105,1.041,.135),(x+sg*.105,1.143,.124),(x,1.201,.110)]
 m.tube(points,[.009,.009,.009,.009,.009,.009],bi,'metal',4)
pp,nn,uu,jj,ww,ff,_=m.arrays()
# Component 8 is the actual old belly girth slab seen below the boot. Retain its
# original width, side attachments, weights, UVs and topology; reshape only its
# bottom portion to the source rib underside (~1.036m), removing the protrusion.
gi=np.unique(f[labels==8]);gv=v[gi].copy();gmap=np.zeros(len(v),np.uint32);gmap[gi]=np.arange(len(gi),dtype=np.uint32);gf=gmap[f[labels==8]]
gv[:,1]+=np.clip((1.18-gv[:,1])/.23,0,1)**1.8*.124
loopverts=len(pp);ff=np.concatenate([ff,gf+loopverts]);pp=np.concatenate([pp,gv]);nn=np.concatenate([nn,old['NORMAL'][gi]]);uu=np.concatenate([uu,old['TEXCOORD_0'][gi]]);jj=np.concatenate([jj,old['JOINTS_0'][gi]]);ww=np.concatenate([ww,old['WEIGHTS_0'][gi]])
tf=np.concatenate([f[~np.isin(labels,bad)],ff+len(v)])
for key,addition,typ,ct in [('POSITION',pp,'VEC3',5126),('NORMAL',nn,'VEC3',5126),('TEXCOORD_0',uu,'VEC2',5126),('JOINTS_0',jj,'VEC4',5123),('WEIGHTS_0',ww,'VEC4',5126)]:
 w.j['meshes'][4]['primitives'][0]['attributes'][key]=w.arr(np.concatenate([old[key],addition]),typ,ct,34962,key=='POSITION')
# Original mount also includes UV1; preserve existing rows and append the same UV
# for replacement loops so every active vertex attribute has the identical count.
if 'TEXCOORD_1' in old:
 w.j['meshes'][4]['primitives'][0]['attributes']['TEXCOORD_1']=w.arr(np.concatenate([old['TEXCOORD_1'],uu[:loopverts],old['TEXCOORD_1'][gi]]),'VEC2',5126,34962)
w.j['meshes'][4]['primitives'][0]['indices']=w.arr(tf.ravel(),'SCALAR',5125,34963)
# Existing two tubes are re-used, with a second segment per side to route around neck.
rein_nodes={}
for sg,side in [(-1,'r'),(1,'l')]:
 i=names['rider_rein_extension_'+side];k=len(w.j['nodes']);w.j['nodes'].append({'name':'rider_rein_bit_segment_'+side,'mesh':N[i]['mesh'],'translation':[0,0,0],'rotation':[0,0,0,1],'scale':[.24,1,.24]});w.j['nodes'][0]['children'].append(k);rein_nodes[sg]=(i,k)
# Ground placement wrapper does not modify any horse source local track.
wrap=len(w.j['nodes']);w.j['nodes'].append({'name':'composite_death_ground_correction','children':[0]});w.j['scenes'][0]['nodes']=[wrap]
seat=names['saddle'];anchor=names['rider_anchor'];pelvis=names['rider_pelvis'];hand=names['rider_hand_l'];rider=prep(names['knight_rider_mesh']);horse=[prep(i) for i,n in enumerate(N) if n.get('skin')==0 and 'mesh'in n and n['name']!='source_tack']
# Only currently referenced repaired tack vertices participate in ground collision.
tids=np.unique(tf);tv=np.concatenate([v,pp])[tids];tq=np.concatenate([old['JOINTS_0'],jj])[tids].astype(int);tw=np.concatenate([old['WEIGHTS_0'],ww])[tids]
horse.append((np.c_[tv,np.ones(len(tv))],tq,tw,hs['joints'],hb))
receipt=json.loads((P/'knight_receipt.json').read_text());grip=np.array(receipt['rider_grip_local']['l']);base_anchor=np.array(N[anchor]['translation']);base_pelvis=np.array([0.,.951,0.])
# actual pelvis rest derived rather than assumed
base=read_glb((ROOT/'input/skeleton_pirate.glb').read_bytes())[0];base_pelvis=global_pos(base)[next(i for i,n in enumerate(base['nodes']) if n['name']=='pelvis')]
source_grip=grip
bp=global_pos(base);bn={n['name']:i for i,n in enumerate(base['nodes'])}
lance_up=-unit(bp[bn['pinky_01_r']]-bp[bn['index_01_r']])
right=names['rider_hand_r'];right_parent=next(i for i,n in enumerate(N) if right in n.get('children',[]))

bit={-1:np.array([-.0912,1.985,1.410]),1:np.array([.0912,1.985,1.410])}
def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
def quaternion(m):return Rotation.from_matrix(m).as_quat()
def curve_segment(a,b):
 d=b-a;return (a,qalign(np.array([0.,1,0]),d).as_quat(),np.array([.24,max(np.linalg.norm(d),.001),.24]))
def override(tr,i,path,val):tr[(i,path)]=(np.array([0.,1.]),np.array([val,val]),'LINEAR')
death_rows=[];motion_rows={}
for a in w.j['animations']:
 name=a['name'];tr=raw_tracks(j,b,next(x for x in j['animations'] if x['name']==name));end=float(max(t[-1] for t,_,_ in tr.values()))
 ts=np.linspace(0,end,int(end*60)+2,dtype=np.float32);data={};geo=[]
 def key(i,k,val):data.setdefault((i,k),[]).append(np.asarray(val))
 def add(i,k,vals):
  a['channels']=[c for c in a['channels'] if not(c['target']['node']==i and c['target']['path']==k)]
  t=w.arr(ts,'SCALAR',limits=True);o=w.arr(np.asarray(vals,np.float32),'VEC4' if k=='rotation' else 'VEC3');a['samplers'].append({'input':t,'output':o,'interpolation':'LINEAR'});a['channels'].append({'sampler':len(a['samplers'])-1,'target':{'node':i,'path':k}})
 for t in ts:
  G=global_pose(N,tr,float(t));lift=0.;local=base_anchor;localq=np.array([0.,0.,0.,1.]);rel=0.
  if name=='death':
   frac=float(t/end);rel=smooth((frac-.22)/.45);rel2=smooth((frac-.25)/.40)
   # Ground the exact horse locally, then move rider BESIDE the mount.  The target
   # side is opposite the horse's actual positive-X roll. Supine long axis follows Z.
   ymin=min(skin(d,G)[:,1].min() for d in horse);lift=max(0.,.003-ymin)
   S=G[seat];R0=G[anchor][:3,:3]/SCALE;Rt=Rotation.from_euler('x',-90,degrees=True).as_matrix();Rt=Rotation.from_euler('y',-10,degrees=True).as_matrix()@Rt
   R=Slerp([0,1],Rotation.from_matrix(np.stack([R0,Rt])))([rel])[0].as_matrix()
   pos0=G[pelvis][:3,3];pt=np.array([-1.43,.16-lift,.02]);pos=pos0*(1-rel)+pt*rel
   A=pos-R@(SCALE*base_pelvis);local=(np.linalg.inv(S)@np.r_[A,1])[:3];localq=quaternion(S[:3,:3].T@R)
   temp=dict(tr);override(temp,anchor,'translation',local);override(temp,anchor,'rotation',localq)
   # Straighten legs after release, not the seated walk/run pose.  Use exact existing
   # rider bind orientations as the endpoint and continuous SLERP from source-derived pose.
   for side in ['r','l']:
    for k in ['thigh','calf','foot']:
     i=names['rider_'+k+'_'+side];oldq=eval_track(*tr[i,'rotation'][:2],'rotation',float(t));qq=Slerp([0,1],Rotation.from_quat(np.stack([oldq,[0,0,0,1]])))([rel2]).as_quat()[0];override(temp,i,'rotation',qq);key(i,'rotation',qq)
   G=global_pose(N,temp,float(t))
   # Lay the gripped fantasy prop along the ground instead of leaving it rigidly
   # pointed upright after the rider falls. Grip geometry stays attached to hand.
   hr=G[right][:3,:3]/SCALE;pr=G[right_parent][:3,:3]/SCALE;desired=np.array([-.20,0.,.98]);rr=qalign(hr@lance_up,desired).as_matrix()@hr
   baseq=quaternion(pr.T@hr);targetq=quaternion(pr.T@rr);hq=Slerp([0,1],Rotation.from_quat(np.stack([baseq,targetq])))([rel2]).as_quat()[0];override(temp,right,'rotation',hq);key(right,'rotation',hq)
   G=global_pose(N,temp,float(t));rv=skin(rider,G);need=max(0.,.006-(rv[:,1].min()+lift));# whole rider plane, not bone stretch
   local=local+S[:3,:3].T@np.array([0,need,0]);override(temp,anchor,'translation',local);G=global_pose(N,temp,float(t));rv=skin(rider,G);hv=np.concatenate([skin(d,G) for d in horse]);from scipy.spatial import cKDTree
   closest=cKDTree(hv).query(rv,k=1)[0];death_rows.append({'t':float(t),'rider_min_y_mm':float((rv[:,1].min()+lift)*1000),'horse_min_y_mm':float((hv[:,1].min()+lift)*1000),'rider_horse_nearest_vertex_mm':float(closest.min()*1000),'rider_pelvis':(G[pelvis][:3,3]+[0,lift,0]).tolist(),'release_fraction':float(rel)})
  key(wrap,'translation',[0,lift,0]);key(anchor,'translation',local);key(anchor,'rotation',localq)
  for sg in [-1,1]:
   start=(skinmat(G,hs,hb,names['head'])@np.r_[bit[sg],1])[:3];endp=(skinmat(G,rs,rb,hand)@np.r_[source_grip+np.array([sg*.018,0,0]),1])[:3]
   # Release reins as rider falls; they remain connected to exact mouth bit and drape
   # back onto the horse at the original approved saddle-side rein terminal.
   if name=='death':
    loose=(skinmat(G,hs,hb,names['spine2'])@np.r_[sg*.16,1.86,.40,1])[:3];endp=endp*(1-rel)+loose*rel
   # Lateral neck waypoint follows true source neck2 pose, preventing straight down line.
   mid=(skinmat(G,hs,hb,names['neck2'])@np.r_[sg*.245,1.98,.92,1])[:3]
   # keep both reins on their corresponding side until they meet the closing hand
   for ni,ends in zip(rein_nodes[sg],[(mid,endp),(start,mid)]):
    t0,q0,s0=curve_segment(*ends);key(ni,'translation',t0);key(ni,'rotation',q0);key(ni,'scale',s0)
 for (i,k),vals in data.items():add(i,k,vals)
 motion_rows[name]={'samples':len(ts),'duration':end,'rein_segments_per_side':2}
w.save(p);d=p.read_bytes();receipt['sha256']=hashlib.sha256(d).hexdigest();receipt['git_blob']=sha_git(d);receipt['supervisor_v2']={'removed_tack_components':{str(i):int(np.sum(labels==i)) for i in bad},'added_stirrup_and_reshaped_girth_triangles':len(ff),'girth_bottom_mm_before_after':[float(v[gi,1].min()*1000),float(gv[:,1].min()*1000)],'rein_segments_each_side':2,'mounted_death':'exact horse source die local curves; composite wrapper grounds horse; rider continuously dismounts to side and releases reins','motion_rows':motion_rows,'death_samples':death_rows,'previous_output':'08f9179d61905b352785cde25869cadf0e7959c8'}
# actual triangle count by node instances (two extra rein segment nodes).
c,cb=read_glb(d);count=sum(access(c,cb,y['indices']).size//3 for n in c['nodes'] if 'mesh' in n for y in c['meshes'][n['mesh']]['primitives']);receipt['triangle_count']=count
receipt['horse_exact_geometry_unchanged']=False
receipt['mount_triangles']=10971-sum(int(np.sum(labels==i)) for i in bad)+len(ff)
receipt['rein_triangles']=128
receipt['review_status']='V2_TECHNICAL_VALIDATION_SUPERVISOR_VISUAL_REVIEW_PENDING'
receipt['limitations']=['Approved horse original file untouched; five specific tack components reshaped/replaced only in composite.','No native mounted rider clip in exact source; mounted pose and dismount animation are source-derived.','Death releases reins and changes rider anchor by design.','Commercial and game activation approval belong to supervisor.']
assert count==receipt['mount_triangles']+receipt['rider_triangles']+receipt['rein_triangles'] and count<=16000,count
(P/'knight_receipt.json').write_text(json.dumps(receipt,indent=2));print('V2',count,receipt['sha256'],'death final',death_rows[-1])
