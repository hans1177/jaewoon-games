import sys,pathlib,hashlib,struct,json
import numpy as np,trimesh
src=pathlib.Path(sys.argv[1]);assert hashlib.sha256(src.read_bytes()).hexdigest()=='5956e2bdc5abc3ee5e6a1f62b0140bf35501f9715b89e257ed0dd2b8c21a629c'
m=trimesh.load(src,process=False);P=np.asarray(m.vertices,dtype='<f4');F=np.asarray(m.faces,dtype='<u4');N=np.asarray(m.vertex_normals,dtype='<f4');assert len(P)==73655 and len(F)==147298 and m.is_watertight
pathlib.Path('head.uvat').write_bytes(b'UVAT'+struct.pack('<II',len(P),len(F))+(P*100).astype('<f4').tobytes()+N.tobytes()+F.tobytes()+np.zeros(len(F),dtype='<u4').tobytes())
print(P.shape,F.shape)
