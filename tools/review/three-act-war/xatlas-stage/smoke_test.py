"""Optional standalone wrapper format smoke test; does not gate game release."""
import argparse,struct,subprocess,tempfile
from pathlib import Path
import numpy as np
a=argparse.ArgumentParser();a.add_argument('--tool',required=True);args=a.parse_args()
tool=Path(args.tool).resolve()
with tempfile.TemporaryDirectory() as t:
 p=Path(t);P=np.array([[0,0,0],[1,0,0],[1,1,0],[0,1,0]],'<f4');N=np.repeat(np.array([[0,0,1]],'<f4'),4,0);I=np.array([[0,1,2],[0,2,3]],'<u4');M=np.zeros(2,'<u4')
 f=p/'plane.uvat';f.write_bytes(struct.pack('<4sII',b'UVAT',4,2)+P.tobytes()+N.tobytes()+I.tobytes()+M.tobytes())
 subprocess.run([str(tool),str(f),str(p/'plane.xat')],check=True)
 b=(p/'plane.xat').read_bytes();magic,w,h,ch,nv,ni,ac,util=struct.unpack_from('<4s6If',b)
 assert magic==b'XAT1' and w>0 and h>0 and ch>0 and ni==6 and ac==1
 v=np.frombuffer(b,dtype=[('xref','<u4'),('atlas','<i4'),('chart','<i4'),('uv','<f4',(2,))],count=nv,offset=32);idx=np.frombuffer(b,dtype='<u4',count=ni,offset=32+20*nv).reshape(-1,3)
 assert np.array_equal(v['xref'][idx],I) and np.all(v['atlas']==0) and np.isfinite(v['uv']).all()
 assert np.all(v['uv']>=0) and np.all(v['uv']<=1)
 assert len(b)==32+20*nv+ni*4+w*h*4
 (p/'bad.uvat').write_bytes(b'UVAT')
 bad=subprocess.run([str(tool),str(p/'bad.uvat'),str(p/'bad.xat')],capture_output=True)
 assert bad.returncode!=0 and not (p/'bad.xat').exists()
 print('SMOKE_PASS exact index remap, valid UV, truncated-input rejection')
