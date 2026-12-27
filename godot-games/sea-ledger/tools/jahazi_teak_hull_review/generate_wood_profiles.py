"""Generate private vertex-ID grain coordinates for two exact wood-only surfaces; original GLB bytes untouched."""
import pathlib,hashlib,json,struct,numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
root=pathlib.Path(__file__).resolve().parent; p=root/'fixture'; raw=(p/'jahazi.glb').read_bytes();assert hashlib.sha256(raw).hexdigest()=='174efc63159c113aa1b646f29690dd8d7cc4358666c990c2d88c014c90265934';n=struct.unpack_from('<I',raw,12)[0];g=json.loads(raw[20:20+n]);b=raw[n+28:]
def acc(i):
 a=g['accessors'][i];v=g['bufferViews'][a['bufferView']];return np.frombuffer(b,dtype={5126:'<f4',5123:'<u2'}[a['componentType']],count=a['count']*{'SCALAR':1,'VEC3':3}[a['type']],offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
records=[]
for mi in [4,11]:
 m=g['meshes'][mi];pr=m['primitives'][0];assert pr['material']==8 and set(pr['attributes'])=={'POSITION'};P=acc(pr['attributes']['POSITION']);I=acc(pr['indices']).reshape(-1,3);U,iv=np.unique(np.round(P,5),axis=0,return_inverse=True);J=iv[I];ii,jj=J[:,[0,1,2]].ravel(),J[:,[1,2,0]].ravel();_,labels=connected_components(coo_matrix((np.ones(len(ii)),(ii,jj)),shape=(len(U),len(U))).tocsr(),directed=False);L=labels[J[:,0]];D=np.zeros((int(np.ceil(len(P)/1024))*1024,4),dtype='<f4'); used=set();elong=[];vert=0;long=0
 for cid in np.unique(L):
  idx=np.unique(I[L==cid]);assert not used.intersection(idx.tolist());used.update(idx.tolist());Q=np.unique(P[idx],axis=0).astype(np.float64);c=Q.mean(0);_,sv,vt=np.linalg.svd(Q-c,full_matrices=False);d=vt[0];ratio=sv[0]/sv[1];assert ratio>2;elong.append(ratio)
  # Positive dominant axis gives stable per-component directional fibre, mirrored port/starboard.
  dom=np.argmax(np.abs(d));d*=np.sign(d[dom]);vert+=abs(d[2])>.8;long+=abs(d[1])>.8
  e=np.cross(d,[1.,0.,0.]);e/=np.linalg.norm(e);q=P[idx].astype(np.float64)-c;ac=q@e;lo,hi=ac.min(),ac.max();cross=(ac-lo)/max(hi-lo,1e-8)
  along=(P[idx].astype(np.float64)@d);phase=(int(cid)%5)*.031
  # Continuous grain along the measured long axis, mirrored tile avoiding the photo nail row.
  vfrac=(along/1.8+phase)%1;fold=1-np.abs(2*vfrac-1);board=(int(cid)+mi)%5
  D[idx,0]=(board+.10+.80*cross)/5;D[idx,1]=along/1.8+phase;D[idx,2]=P[idx,2];D[idx,3]=1 if abs(d[2])>.8 else 0
 assert len(used)==len(P)
 file=p/f'wood_profile_{mi}.bin';file.write_bytes(D.tobytes()); records.append({'mesh_index':mi,'node':m['name'],'material_exact':g['materials'][8]['name'],'positions':len(P),'triangles':len(I),'components':len(elong),'min_elongation':float(min(elong)),'near_vertical':int(vert),'near_longitudinal':int(long),'position_sha256':hashlib.sha256(P.tobytes()).hexdigest(),'native_index_sha256':hashlib.sha256(I[:,[0,2,1]].astype('<i4').tobytes()).hexdigest(),'lookup_sha256':hashlib.sha256(D.tobytes()).hexdigest(),'texture_dimensions':[1024,len(D)//1024],'geometry_changed':False})
(root/'wood_profiles_receipt.json').write_text(json.dumps({'records':records,'shared_material_not_globally_changed':True,'excluded_other_material8_meshes':[7,16],'excluded_joints_mesh5':True,'lookup_only_no_uv_or_source_attribute_changes':True},indent=2)+'\n');print(json.dumps(records,indent=2))
