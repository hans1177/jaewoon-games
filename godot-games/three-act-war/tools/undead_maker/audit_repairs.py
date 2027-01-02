"""Reproducible local repair QA: true GLB geometry and source motion pose sampling.
Nearest surface samples and ray parity are diagnostics, not exhaustive collision proof.
"""
from undead_maker import *
from repair_config import SOURCE_HEIGHT_PX,SOURCE_DIAMETER_PX,LIMB_PROFILE,LEGACY_PROFILE,CERVICAL_RADII,CERVICAL_LEGACY
from art_projection import REGION_BOX
from scipy.spatial import cKDTree
from collections import Counter

def faces_in_atlas(U,F,region):
 n=list(REGION_BOX).index(region)*5
 hits=np.zeros(len(F),bool)
 for k in range(5):
  i=n+k;X=1040+(i%11)*90;Y=1320+(i//11)*90
  ok=(U[:,0]>=X/2048)&(U[:,0]<=(X+84)/2048)&(U[:,1]>=Y/2048)&(U[:,1]<=(Y+84)/2048)
  hits|=ok[F].all(1)
 return F[hits]
def uv_vertices(U,X,Y,W,H):
 return (U[:,0]>=X/2048)&(U[:,0]<=(X+W)/2048)&(U[:,1]>=Y/2048)&(U[:,1]<=(Y+H)/2048)
def closest(A,B):
 if len(A)==0 or len(B)==0:return None
 return float(cKDTree(B).query(A)[0].min())
def closed_check(P,F):
 # weld exact spatial seam duplicates for topological check; UV/normal seam data untouched.
 _,inv=np.unique(np.rint(P/1e-6).astype(np.int64),axis=0,return_inverse=True)
 f=inv[F];edges=Counter(tuple(sorted(x)) for t in f for x in [(int(t[0]),int(t[1])),(int(t[1]),int(t[2])),(int(t[2]),int(t[0]))])
 return {'triangles':len(F),'boundary_edges':sum(v==1 for v in edges.values()),'nonmanifold_edges':sum(v>2 for v in edges.values()),'duplicate_triangles':len(f)-len(np.unique(np.sort(f,axis=1),axis=0))}
def ray_inside(points,tri):
 # Ray parity only for closed skull shell. Offset direction not aligned with geometry.
 d=unit((.371,.257,.893));a,b,c=tri[:,0],tri[:,1],tri[:,2];e1=b-a;e2=c-a
 h=np.cross(d,e2);det=np.einsum('ij,ij->i',e1,h);valid=abs(det)>1e-10;inv=np.zeros_like(det);inv[valid]=1/det[valid]
 lo=tri.min((0,1));hi=tri.max((0,1));inside=0
 for p in points:
  if (p<lo).any() or (p>hi).any():continue
  q=p-a;u=np.einsum('ij,ij->i',q,h)*inv;v=np.einsum('j,ij->i',d,np.cross(q,e1))*inv;t=np.einsum('ij,ij->i',e2,np.cross(q,e1))*inv
  hit=t[valid&(u>=0)&(v>=0)&(u+v<=1)&(t>1e-7)]
  if len(np.unique(np.round(hit,6)))%2:inside+=1
 return inside
def crossing_pairs(A,B):
 # Exact segment-triangle crossings at sampled poses (including both directions).
 # Coplanar/coincident triangles are deliberately not adjudicated as penetration.
 amin=A.min(1);amax=A.max(1);bmin=B.min(1);bmax=B.max(1);pairs=0
 def hits(seg0,seg1,tri):
  d=seg1-seg0;a=tri[:,0];e1=tri[:,1]-a;e2=tri[:,2]-a
  h=np.cross(d,e2);det=np.einsum('ij,ij->i',e1,h);ok=np.abs(det)>1e-10
  inv=np.zeros_like(det);inv[ok]=1/det[ok];s=seg0-a;u=inv*np.einsum('ij,ij->i',s,h);q=np.cross(s,e1);v=inv*np.einsum('ij,ij->i',d,q);t=inv*np.einsum('ij,ij->i',e2,q)
  return ok&(u>1e-6)&(v>1e-6)&(u+v<1-1e-6)&(t>1e-6)&(t<1-1e-6)
 for k,a in enumerate(A):
  ids=np.flatnonzero((bmax>=amin[k]-1e-7).all(1)&(bmin<=amax[k]+1e-7).all(1))
  if not len(ids):continue
  b=B[ids];over=np.zeros(len(ids),bool);aa=np.repeat(a[None,:,:],len(ids),axis=0)
  for v in range(3):
   w=(v+1)%3;over|=hits(np.repeat(a[v,None,:],len(ids),axis=0),np.repeat(a[w,None,:],len(ids),axis=0),b);over|=hits(b[:,v],b[:,w],aa)
  pairs+=int(over.sum())
 return pairs
def inspect(path,new,receipt):
 j,b=read_glb(path.read_bytes());q=j['meshes'][0]['primitives'][0];at=q['attributes'];P=access(j,b,at['POSITION']);U=access(j,b,at['TEXCOORD_0']);W=access(j,b,at['WEIGHTS_0']);J=access(j,b,at['JOINTS_0']);F=access(j,b,q['indices']).reshape(-1,3);joints=j['skins'][0]['joints'];names=np.array([j['nodes'][i]['name'] for i in joints]);dom=names[J[np.arange(len(J)),W.argmax(1)]];gp=global_pos(j);pos={j['nodes'][i]['name']:gp[i] for i in joints}
 region=receipt.get('repair_regions_face_ranges',{}) if new else {}
 def ranged(n):
  a,z=region[n];return F[a:z]
 headF=F[:2688];head_ids=np.unique(headF);skull_low=head_ids[(P[head_ids,1]<1.674)&(np.abs(P[head_ids,0])<.123)&(P[head_ids,2]<.165)]
 head_other=head_ids
 if new:neck=np.unique(ranged('cervical_bone'));collar=np.unique(ranged('scarf_collar'))
 else:
  mask=uv_vertices(U,788,844,148,148)|uv_vertices(U,944,844,148,148)
  mask[head_ids]=False
  neck=np.flatnonzero(mask&(np.abs(P[:,0])<.08)&(P[:,1]>1.472)&(P[:,1]<1.73)&np.isin(dom,['spine_03','neck_01','head']))
  collar=np.unique(faces_in_atlas(U,F,'scarf'));collar=collar[P[collar,1]>1.48]
 collar_hi=collar[P[collar,1]>1.53]
 neck_hi=neck[P[neck,1]>1.60];neck_lo=neck[P[neck,1]<1.60]
 chestF=faces_in_atlas(U,F,'chest');chest=np.unique(chestF);shoulderF=faces_in_atlas(U,F,'shoulder');shoulder=np.unique(shoulderF)
 armsets={};topology={}
 for side in ['l','r']:
  sign=1 if side=='l' else -1;A=pos['upperarm_'+side]
  if new:
   capF=ranged('shoulder_medial_'+side);cap=np.unique(capF);topology[side]=closed_check(P,capF)
  else:
   cap=shoulder[(dom[shoulder]=='upperarm_'+side)&((P[shoulder,0]-A[0])*sign<.03)]
  fore=np.flatnonzero(dom=='lowerarm_'+side)
  shoulder_sideF=shoulderF[(dom[shoulderF]==('upperarm_'+side)).sum(1)>=2];foreF=F[(dom[F]==('lowerarm_'+side)).sum(1)>=2]
  armsets[side]=(cap,fore,shoulder_sideF,foreF,capF if new else shoulder_sideF[(np.isin(shoulder_sideF,cap)).sum(1)>=2])
 diameters={}
 h=float(P[:,1].max()-P[:,1].min())
 for name,end in [('upperarm','lowerarm'),('lowerarm','hand'),('thigh','calf')]:
  for side in ['l','r']:
   a=pos[name+'_'+side];e=pos[end+'_'+side];axis=e-a;t=(P-a)@axis/(axis@axis)
   if new:ids=np.unique(ranged('shaft_'+name+'_'+side))
   else:
    ids=np.flatnonzero((dom==name+'_'+side)&uv_vertices(U,788,844,148,148))
   ids=ids[np.abs(t[ids]-.5)<.015];r=np.linalg.norm(P[ids]-(a+t[ids,None]*axis),axis=1);assert len(r)>3
   target=SOURCE_DIAMETER_PX[name]/SOURCE_HEIGHT_PX*h
   diameters[name+'_'+side]={'median_midshaft_diameter_m':float(2*np.median(r)),'target_art_estimate_m':target,'error_m':float(abs(2*np.median(r)-target)),'samples':len(ids)}
 # Cervical profile midpoint width; compare actual mesh, not configured radii alone.
 k=neck[(P[neck,1]>1.566)&(P[neck,1]<1.63)];diameters['neck_width_m']=float(np.ptp(P[k,0]))
 # Actual original GLB atlas patch median in each model.
 imv=j['bufferViews'][j['images'][0]['bufferView']];im=np.asarray(Image.open(io.BytesIO(b[imv['byteOffset']:imv['byteOffset']+imv['byteLength']])).convert('RGB'))
 X=1568 if new else 788;patch=im[844:992,X:X+148];median=patch.reshape(-1,3).mean(0)
 nodes=j['nodes'];parents={kid:i for i,n in enumerate(nodes) for kid in n.get('children',[])}
 bind=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);V=np.column_stack([P,np.ones(len(P))]);reports={}
 for a in j['animations']:
  tracks={};duration=0
  for c in a['channels']:
   s=a['samplers'][c['sampler']];t=access(j,b,s['input']).ravel();x=access(j,b,s['output']);duration=max(duration,float(t[-1]));tracks[c['target']['node'],c['target']['path']]=(t,x)
  tt=np.linspace(0,duration,31);ip={}
  for key,(t,x) in tracks.items():
   ip[key]=Slerp(t,Rotation.from_quat(x))(np.clip(tt,t[0],t[-1])).as_matrix() if key[1]=='rotation' else np.column_stack([np.interp(tt,t,x[:,i]) for i in range(3)])
  metrics={k:[] for k in ['neck_to_skull_mm','collar_to_neck_mm','collar_to_skull_mm','collar_skull_inside','shoulder_to_chest_l_mm','shoulder_to_chest_r_mm','shoulder_to_forearm_l_mm','shoulder_to_forearm_r_mm','shoulder_chest_cross_l','shoulder_chest_cross_r','shoulder_forearm_cross_l','shoulder_forearm_cross_r','medial_chest_cross_l','medial_chest_cross_r','medial_forearm_cross_l','medial_forearm_cross_r']}
  for i in range(len(tt)):
   glob={}
   for k,n in enumerate(nodes[:70]):
    m=np.eye(4);m[:3,:3]=ip[k,'rotation'][i] if (k,'rotation') in ip else np.eye(3);m[:3,3]=ip[k,'translation'][i] if (k,'translation') in ip else n.get('translation',[0,0,0]);glob[k]=(glob[parents[k]]@m if k in parents else m)
   M=np.stack([glob[k]@bind[q] for q,k in enumerate(joints)]);S=(np.einsum('vjik,vk->vji',M[J],V)*W[:,:,None]).sum(1)[:,:3]
   metrics['neck_to_skull_mm'].append(closest(S[neck_hi],S[skull_low])*1000)
   metrics['collar_to_neck_mm'].append(closest(S[collar_hi],S[neck_lo])*1000)
   metrics['collar_to_skull_mm'].append(closest(S[collar_hi],S[head_other])*1000)
   metrics['collar_skull_inside'].append(ray_inside(S[collar_hi],S[headF]))
   for side,(cap,fore,shoulder_sideF,foreF,medialF) in armsets.items():
    metrics['shoulder_to_chest_'+side+'_mm'].append(closest(S[cap],S[chest])*1000)
    metrics['shoulder_to_forearm_'+side+'_mm'].append(closest(S[cap],S[fore])*1000)
    if i%3==0:
     metrics['shoulder_chest_cross_'+side].append(crossing_pairs(S[shoulder_sideF],S[chestF]));metrics['shoulder_forearm_cross_'+side].append(crossing_pairs(S[shoulder_sideF],S[foreF]));metrics['medial_chest_cross_'+side].append(crossing_pairs(S[medialF],S[chestF]));metrics['medial_forearm_cross_'+side].append(crossing_pairs(S[medialF],S[foreF]))
  reports[a['name']]={k:{'min':float(min(v)),'max':float(max(v)),'median':float(np.median(v)),'frames':len(v),'samples_under_2mm':int(sum(x<2 for x in v))} if not k.endswith('inside') and '_cross_' not in k else {'max_count':int(max(v)),'frames_with_any':int(sum(x>0 for x in v)),'frames':len(v),'sum_count':int(sum(v))} for k,v in metrics.items()}
 return {'diameters':diameters,'bone_atlas_rgb_mean':median.tolist(),'cap_topology':topology,'mesh_topology':closed_check(P,F),'pose_diagnostics':reports,'samples_per_clip':31,'note':'Nearest vertex and ray parity of closed head shell, plus actual non-coplanar segment/triangle crossings on sampled shoulder/chest/forearm meshes. Coplanar or fully contained intersections may evade crossing count. No exhaustive continuous collision guarantee.'}
if __name__=='__main__':
 out=ROOT/'output';receipt=json.loads((out/'bones_receipt.json').read_text());result={'baseline_v6':inspect(ROOT/'baseline/bones.glb',False,{}),'repair_v7':inspect(out/'bones.glb',True,receipt)}
 (out/'bones_repair_audit.json').write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2))
