import json,struct,numpy as np,hashlib
for f in ['bones_stocky','bones_stocky_mobile']:
 b=open(f+'.glb','rb').read();n=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+n]);raw=bytearray(b[20+n+8:]);removed=[]
 def acc(k):
  a=j['accessors'][k];v=j['bufferViews'][a['bufferView']];o=v.get('byteOffset',0)+a.get('byteOffset',0);typ={5120:'i1',5121:'u1',5122:'<i2',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']];dim={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];ct=np.dtype(typ).itemsize;sz=ct*dim;stride=v.get('byteStride',sz);return np.ndarray((a['count'],dim),dtype=typ,buffer=raw,offset=o,strides=(stride,ct)).copy(),o,sz,stride
 for mesh in j['meshes']:
  for p in mesh['primitives']:
   pos=acc(p['attributes']['POSITION'])[0];idx,offset,sz,stride=acc(p['indices']);tri=idx.reshape(-1,3)
   ar=np.linalg.norm(np.cross(pos[tri[:,1]]-pos[tri[:,0]],pos[tri[:,2]]-pos[tri[:,0]]),axis=1);bad=ar<1e-12
   if bad.any():
    assert stride==sz and int(bad.sum())==1 and j['materials'][p['material']]['name']=='Source weathered blade'
    new=tri[~bad].reshape(-1);r=new.tobytes();raw[offset:offset+idx.nbytes]=r+b'\0'*(idx.nbytes-len(r))
    a=j['accessors'][p['indices']];a['count']=len(new)
    if 'min' in a:a['min']=[int(new.min())]
    if 'max' in a:a['max']=[int(new.max())]
    removed.append({'material':j['materials'][p['material']]['name'],'triangles':int(bad.sum()),'twice_area':float(ar[bad][0])})
 assert len(removed)==1
 jb=json.dumps(j,separators=(',',':')).encode();jb+=b' ' *((-len(jb))%4)
 out=struct.pack('<4sII',b'glTF',2,12+8+len(jb)+8+len(raw))+struct.pack('<I4s',len(jb),b'JSON')+jb+struct.pack('<I4s',len(raw),b'BIN\x00')+raw
 open(f+'_validated.glb','wb').write(out)
 print(f,removed,'bytes',len(out),'sha256',hashlib.sha256(out).hexdigest())
