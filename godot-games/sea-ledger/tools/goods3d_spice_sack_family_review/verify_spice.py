import pathlib,struct,json,hashlib,numpy as np
p=pathlib.Path(__file__).resolve().parent
res={}
for n in ['old_cloves.glb','cloves_candidate_v4.glb']:
 b=(p/n).read_bytes();l,t=struct.unpack_from('<II',b,12);j=json.loads(b[20:20+l]);B=b[28+l:];tri=uvbad=geobad=0;tangent=True
 for m in j['meshes']:
  for q in m['primitives']:
   def arr(i):
    a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5125:'<u4',5123:'<u2'}[a['componentType']];n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']];return np.frombuffer(B,dtype=dt,count=a['count']*n,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,n)
   ix=arr(q['indices']).reshape(-1,3);pos=arr(q['attributes']['POSITION'])[ix];tri+=len(ix);geobad+=int(sum(np.linalg.norm(np.cross(pos[:,1]-pos[:,0],pos[:,2]-pos[:,0]),axis=1)<1e-9))
   if 'TEXCOORD_0'in q['attributes']:
    uv=arr(q['attributes']['TEXCOORD_0'])[ix];x=uv[:,1]-uv[:,0];y=uv[:,2]-uv[:,0];uvbad+=int(sum(abs(x[:,0]*y[:,1]-x[:,1]*y[:,0])<1e-9))
   tangent=tangent and 'TANGENT'in q['attributes']
 res[n]={'sha256':hashlib.sha256(b).hexdigest(),'bytes':len(b),'triangles':tri,'geometric_degenerates':geobad,'uv_degenerates':uvbad,'all_tangents':tangent,'meshes':len(j['meshes']),'surfaces':sum(len(m['primitives']) for m in j['meshes']),'images':len(j.get('images',[]))}
(p/'geometry_receipt.json').write_text(json.dumps(res,indent=2));print(json.dumps(res,indent=2))
