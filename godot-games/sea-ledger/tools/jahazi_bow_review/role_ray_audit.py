"""Read-only source role audit for actual full camera; native world matrix measured."""
import json,struct,numpy as np,pathlib,hashlib
root=pathlib.Path(__file__).resolve().parent;b=(root/'fixture'/'jahazi.glb').read_bytes();assert hashlib.sha256(b).hexdigest()=='174efc63159c113aa1b646f29690dd8d7cc4358666c990c2d88c014c90265934';n=struct.unpack_from('<I',b,12)[0];g=json.loads(b[20:20+n]);raw=b[n+28:]
def acc(i):
 a=g['accessors'][i];v=g['bufferViews'][a['bufferView']];return np.frombuffer(raw,dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],count=a['count']*{'SCALAR':1,'VEC3':3,'VEC2':2}[a['type']],offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
cam=np.array([7,7.5,20]);target=np.array([0,4.6,0]);f=(target-cam)/np.linalg.norm(target-cam);rt=np.cross(f,[0,1,0]);rt/=np.linalg.norm(rt);up=np.cross(rt,f);Q=[];names=[]
for mi,m in enumerate(g['meshes']):
 for p in m['primitives']:
  P=acc(p['attributes']['POSITION']).astype(float);I=acc(p['indices']).reshape(-1,3)
  if mi==0:W=np.stack([-1.78*P[:,2]+.189921,1.18*P[:,1]-.252156,-1.24*P[:,0]],1)
  elif mi in [1,2]:W=P+np.array(g['nodes'][mi]['translation'])
  else:W=np.stack([-P[:,1],P[:,2],-P[:,0]],1)
  Q.append(W[I]);names.extend([mi]*len(I))
Q=np.concatenate(Q);names=np.array(names);a=Q[:,0];u=Q[:,1]-a;v=Q[:,2]-a;h=np.cross(np.broadcast_to(f,u.shape),v);det=np.einsum('ij,ij->i',u,h);valid=np.abs(det)>1e-9;inv=np.zeros_like(det);inv[valid]=1/det[valid];records=[]
for px,py in [(650,454),(580,516),(584,523),(570,513),(280,510),(340,435),(457,481)]:
 O=cam+rt*((px-450)/50)+up*((300-py)/50);s=O-a;B=np.einsum('ij,ij->i',s,h)*inv;q=np.cross(s,u);C=q@f*inv;T=np.einsum('ij,ij->i',v,q)*inv;ok=valid&(B>=0)&(C>=0)&(B+C<=1)&(T>0);inds=np.where(ok)[0];sort=inds[np.argsort(T[inds])][:6];records.append({'pixel':[px,py],'hits':[{'source_mesh_index':int(names[i]),'source_mesh_name':g['meshes'][names[i]]['name'],'distance_m':float(T[i])} for i in sort]})
assert records[0]['hits'][0]['source_mesh_index']==9 and records[1]['hits'][0]['source_mesh_index']==0 and records[1]['hits'][1]['source_mesh_index']==3
r={'source_sha256':hashlib.sha256(b).hexdigest(),'native_camera_position':cam.tolist(),'native_camera_target':target.tolist(),'orthographic_vertical_span':12.,'image_size':[900,600],'native_rowboat_transform_note':'Measured actual native world basis x→−z1.24, y→+y1.18, z→−x1.78; origin(.189921,−.252156,0) rounded 6 decimals.','hits':records,'conclusion':'Right bright protrusion exactly mesh9 high prow carving; teal patch at (580,516) nearest original rowboat body mesh0 at distance20.388m, custom outer plank behind at20.432m (about44mm exposed overlap). Other sampled teal positions same. Source extras explicitly blue boot stripe. Actual visual overlap anomaly not fixed here. Stern steering prop mesh14, palm roof15, cargo boxes10. No structural or historical claim.'};(root/'role_ray_receipt.json').write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
