import json,struct,numpy as np,pathlib,hashlib,sys
p=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2]);assert hashlib.sha256(p.read_bytes()).hexdigest()=='43860d098fc5b9215eeae39b7c2b6149f269e1ede89023a4fa52efd04fed8f38';b=p.read_bytes();l,_=struct.unpack_from('<II',b,12);j=json.loads(b[20:20+l]);buf=b[28+l:]
def a(k,d,n):
 A=j['accessors'][k];v=j['bufferViews'][A['bufferView']];return np.frombuffer(buf,d,count=A['count']*n,offset=v.get('byteOffset',0)+A.get('byteOffset',0)).reshape(-1,n)
P=a(1,'<f4',3);F=a(0,'<u4',1).reshape(-1,3);assert len(P)==73655 and len(F)==147298
with out.open('w') as o:
 for v in P:o.write('v %.9g %.9g %.9g\n'%tuple(v))
 for f in F+1:o.write('f %d %d %d\n'%tuple(f))
assert hashlib.sha256(out.read_bytes()).hexdigest()=='2447fd8ed5efb9ae163d079269353828c60e9e4dd3e858617444c48e28d15fd1'
