import json,struct,hashlib,pathlib,collections,numpy as np
p=pathlib.Path(__file__).resolve().parent
def glb(name):
 b=(p/name).read_bytes();l,t=struct.unpack_from('<II',b,12);return json.loads(b[20:20+l]),b[28+l:],b
def view(j,b,i):
 v=j['bufferViews'][i];o=v.get('byteOffset',0);return b[o:o+v['byteLength']]
def array(j,b,i):
 a=j['accessors'][i];v=view(j,b,a['bufferView']);dt={5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']];n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
 return np.frombuffer(v,dtype=dt,count=a['count']*n,offset=a.get('byteOffset',0)).reshape(-1,n)
j0,b0,raw0=glb('beer_candidate_final.glb');j1,b1,raw1=glb('beer_param.glb')
assert j0==j1
diff=[]
for i in range(len(j0['bufferViews'])):
 if view(j0,b0,i)==view(j1,b1,i):continue
 a=[k for k,v in enumerate(j0['accessors']) if v['bufferView']==i]
 assert len(a)==1 and any(q['indices']==a[0] for m in j0['meshes'] for q in m['primitives'])
 x=array(j0,b0,a[0]).reshape(-1,3);y=array(j1,b1,a[0]).reshape(-1,3)
 assert collections.Counter(map(tuple,x))==collections.Counter(map(tuple,y))
 diff.append({'bufferView':i,'indices_accessor':a[0],'oriented_triangle_multiset_equal':True,'triangles':len(x)})
receipt={'beer_default':{'reference_sha256':hashlib.sha256(raw0).hexdigest(),'parameterized_sha256':hashlib.sha256(raw1).hexdigest(),'json_identical':True,'same_bytes_except_index_order':True,'differing_index_views':diff,'all_other_buffer_views_exact':len(j0['bufferViews'])-len(diff),'buffer_views_total':len(j0['bufferViews'])}}
for n in ['beer_param.glb','wine_sample_param.glb','old_wine.glb']:
 j,b,raw=glb(n);tri=uvbad=geobad=0;tangents=True
 for m in j['meshes']:
  for q in m['primitives']:
   ix=array(j,b,q['indices']).reshape(-1,3);tri+=len(ix)
   pos=array(j,b,q['attributes']['POSITION'])[ix];geobad+=int(sum(np.linalg.norm(np.cross(pos[:,1]-pos[:,0],pos[:,2]-pos[:,0]),axis=1)<1e-9))
   if 'TEXCOORD_0' in q['attributes']:
    uv=array(j,b,q['attributes']['TEXCOORD_0'])[ix];x=uv[:,1]-uv[:,0];y=uv[:,2]-uv[:,0];uvbad+=int(sum(abs(x[:,0]*y[:,1]-x[:,1]*y[:,0])<1e-9))
   tangents=tangents and 'TANGENT' in q['attributes']
 receipt[n]={'sha256':hashlib.sha256(raw).hexdigest(),'bytes':len(raw),'triangles':tri,'degenerate_uv':uvbad,'degenerate_geometry':geobad,'all_tangents':tangents,'surfaces':sum(len(m['primitives']) for m in j['meshes']),'images':len(j.get('images',[])),'glass':[m for m in j.get('materials',[]) if 'glass' in m.get('name','').lower()]}
assert receipt['wine_sample_param.glb']['triangles']<=10000
(p/'family_receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps(receipt,indent=2))
