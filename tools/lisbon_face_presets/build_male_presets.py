import struct,json,numpy as np,hashlib,pathlib,argparse
parser=argparse.ArgumentParser(); parser.add_argument('source',type=pathlib.Path);parser.add_argument('output',type=pathlib.Path);args=parser.parse_args();src=args.source;outfile=args.output
if outfile.exists() or outfile.resolve()==src.resolve():raise SystemExit('Output must be a fresh path')
if hashlib.sha256(src.read_bytes()).hexdigest()!='3efb31d63c4dfaba9f621de9631dff19678ad4b598cc0650e4ea2de3fc3abc0b':raise SystemExit('Exact prepared CC0 source hash required')
b=src.read_bytes(); n=struct.unpack_from('<I',b,12)[0]; j=json.loads(b[20:20+n]); raw=b[28+n:]; raw0=raw
p=j['meshes'][2]['primitives'][0]
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']]; dim={'SCALAR':1,'VEC3':3}[a['type']]; return np.frombuffer(raw,dtype=dt,count=dim*a['count'],offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,dim)
x=acc(p['attributes']['POSITION']).astype(float); normals=acc(p['attributes']['NORMAL']).astype(float); tri=acc(p['indices']).reshape(-1,3)
# Calibrated source-specific transform from actual Blender4.3.2 evaluated geometry.
scale=0.14318227767944336
off=np.array([float.fromhex(s) for s in ('0x1.0000000000000p-24','0x1.0612e132f0000p-8','0x1.aab99a0000000p+0')])
R=np.array([[1,0,0],[0,0,-1],[0,1,0]])
w=x@R.T*scale+off
def smooth(a,b,v):
 t=np.clip((v-a)/(b-a),0,1); return t*t*(3-2*t)
def deform(q,kind):
 # q in Blender world, front -Y. Exact lateral mask keeps mouth and nasal center, ear/neck and brow/eyes unchanged.
 X,Y,Z=q.T; ax=abs(X)
 lateral=smooth(.028,.044,ax)*(1-smooth(.073,.086,ax))
 front=smooth(-.118,-.065,Y)*(1-smooth(-.034,-.009,Y))
 zv=smooth(1.572,1.606,Z)*(1-smooth(1.638,1.675,Z))
 jaw=lateral*front*zv
 cheek=lateral*front*smooth(1.617,1.645,Z)*(1-smooth(1.654,1.680,Z))
 chin=(1-smooth(.016,.028,ax))*smooth(1.574,1.586,Z)*(1-smooth(1.594,1.608,Z))*(1-smooth(-.065,-.040,Y))
 dx=np.sign(X)*(jaw*(.0056 if kind=='broad' else -.0030)+cheek*(.0016 if kind=='broad' else -.0008))
 # cheeks only, minimal forward/rear change; no lip/nose/eye/brow point moves
 dy=cheek*(-.0024 if kind=='broad' else .0011)+chin*(-.0015 if kind=='broad' else .0013)
 # subtle jaw difference left/right; smooth x signed weighting and only lateral, no random noise.
 dx*=1+.035*np.tanh(X/.04)
 return q+np.stack((dx,dy,np.zeros_like(X)),axis=1)
def morph(kind):
 z=deform(w,kind); d=(z-w)@R/scale
 e=1e-5
 J=np.stack([(deform(w+np.eye(3)[k]*e,kind)-deform(w-np.eye(3)[k]*e,kind))/(2*e) for k in range(3)],axis=2)
 assert np.linalg.det(J).min()>.6
 nw=normals@R.T;nwn=np.linalg.solve(J.transpose(0,2,1),nw[:,:,None])[:,:,0];nwn/=np.linalg.norm(nwn,axis=1)[:,None]
 dn=nwn@R-normals/np.linalg.norm(normals,axis=1)[:,None]
 # exact nothing at unmodified region (including normals)
 inactive=(np.linalg.norm(d,axis=1)<1e-12)&(np.max(abs(J-np.eye(3)),axis=(1,2))<1e-6); dn[inactive]=0
 a=np.cross(x[tri[:,1]]-x[tri[:,0]],x[tri[:,2]]-x[tri[:,0]])
 xp=x+d; c=np.cross(xp[tri[:,1]]-xp[tri[:,0]],xp[tri[:,2]]-xp[tri[:,0]])
 an=np.linalg.norm(a,axis=1); cn=np.linalg.norm(c,axis=1); good=an>1e-10
 dots=(a[good]*c[good]).sum(1)/an[good]/cn[good]
 assert cn[good].min()>1e-10 and dots.min()>.85
 # exact protection of all head vertices at/above even lowest eyelid; eye/brow separate meshes unchanged
 assert np.max(abs(d[w[:,2]>=1.680]))==0 and np.max(abs(dn[w[:,2]>=1.680]))==0
 assert np.max(abs(d[w[:,2]<=1.570]))==0
 print(kind,'changed',int((np.linalg.norm(d,axis=1)>1e-8).sum()),'max mm',np.linalg.norm(z-w,axis=1).max()*1000,'triangles',len(tri),'base degenerates',sum(~good),'min cosine',dots.min(),'min area ratio',min(cn[good]/an[good]),'min jacobian',np.linalg.det(J).min())
 return d.astype('<f4'),dn.astype('<f4')
def add(a):
 global raw
 raw+=b'\0'*(-len(raw)%4); k=len(j['bufferViews']);j['bufferViews'].append({'buffer':0,'byteOffset':len(raw),'byteLength':a.nbytes,'target':34962});raw+=a.tobytes()
 q=len(j['accessors']);j['accessors'].append({'bufferView':k,'componentType':5126,'count':len(a),'type':'VEC3','min':a.min(0).tolist(),'max':a.max(0).tolist()});return q
p['targets']=[]
for kind in ['broad','soft']:
 d,dn=morph(kind);p['targets'].append({'POSITION':add(d),'NORMAL':add(dn)})
j['meshes'][2]['weights']=[0,0]; j['meshes'][2].setdefault('extras',{})['targetNames']=['neutral_full_jaw','neutral_tapered_jaw']
j['buffers'][0]['byteLength']=len(raw)
s=json.dumps(j,separators=(',',':')).encode();s+=b' '*(-len(s)%4);raw+=b'\0'*(-len(raw)%4)
out=struct.pack('<4sII',b'glTF',2,12+8+len(s)+8+len(raw))+struct.pack('<I4s',len(s),b'JSON')+s+struct.pack('<I4s',len(raw),b'BIN\0')+raw
assert raw.startswith(raw0)
assert hashlib.sha256(out).hexdigest()=='559d59ed6b7024910cbe40f64c777febe0a537f65b45578ca5a37d054e889bcc', 'Output digest mismatch; no file created'
with outfile.open('xb') as handle:handle.write(out)
print('source',hashlib.sha256(b).hexdigest(),'variant',hashlib.sha256(out).hexdigest(),'source BIN bytes preserved',len(raw0))
