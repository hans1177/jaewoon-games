"""Automatic per-model geometry, atlas/projection and deterministic maker rerun check.
The CLI is general; region landmarks in art_projection.py and anatomy in undead_maker.py
are skeleton-soldier-specific. It does not create or activate other undead characters.
"""
import argparse, subprocess,sys,hashlib,json,tempfile
from pathlib import Path
import numpy as np
from undead_maker import ROOT,read_glb,access,sha_git
def geometry(path):
 j,b=read_glb(path.read_bytes());q=j['meshes'][0]['primitives'][0];a=q['attributes'];P=access(j,b,a['POSITION']);F=access(j,b,q['indices']).reshape(-1,3);N=access(j,b,a['NORMAL'])
 A=np.linalg.norm(np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]),axis=1);L=np.linalg.norm(N,axis=1)
 assert np.isfinite(P).all() and np.isfinite(N).all() and L.min()>.99 and L.max()<1.01 and A.min()>1e-10 and len(F)<=15000
 counts={}
 for tol in [.00001,.00005,.0001,.0002,.0005,.001]:
  _,inv=np.unique(np.round(P/tol).astype(int),axis=0,return_inverse=True);k=inv[F];counts[str(tol)]=int(((k[:,0]==k[:,1])|(k[:,1]==k[:,2])|(k[:,2]==k[:,0])).sum())
 return {'triangle_count':len(F),'vertices':len(P),'tiny_double_area_counts':{str(t):int((A<t).sum()) for t in [1e-6,5e-6,1e-5,2e-5]},'min_double_area':float(A.min()),'normal_range':[float(L.min()),float(L.max())],'hypothetical_positional_quantization_collapses':counts,'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'git_blob':sha_git(path.read_bytes())}
def main():
 p=argparse.ArgumentParser();p.add_argument('--output',default=str(ROOT/'output'));p.add_argument('--input',default=str(ROOT/'input'));p.add_argument('--baseline',default=str(ROOT/'baseline/bones.glb'));p.add_argument('--rerun',action='store_true');a=p.parse_args();o=Path(a.output);glb=o/'bones.glb';base=Path(a.baseline);result={'output':geometry(glb)}
 if base.is_file():result['baseline']=geometry(base)
 r=json.loads((o/'bones_receipt.json').read_text());counts=r['projection_faces'];result['projected_triangles']=sum(sum(v.values()) for v in counts.values());result['projected_regions']=len(counts);result['projection_view_counts']={k:sum(v[k] for v in counts.values()) for k in ['front','side','rear']};result['semantic_patches']=len(r['projection_crop_stats'])
 assert all(result['projection_view_counts'].values()) and result['semantic_patches']==80
 if a.rerun:
  with tempfile.TemporaryDirectory() as d:
   subprocess.run([sys.executable,str(ROOT/'undead_maker.py'),'--input',a.input,'--output',d],check=True,stdout=subprocess.DEVNULL)
   q=Path(d)/'bones.glb';result['deterministic_rerun']={'identical_glb_bytes':q.read_bytes()==glb.read_bytes(),'sha256':hashlib.sha256(q.read_bytes()).hexdigest(),'identical_receipt_bytes':(Path(d)/'bones_receipt.json').read_bytes()==(o/'bones_receipt.json').read_bytes()}
   assert result['deterministic_rerun']['identical_glb_bytes'] and result['deterministic_rerun']['identical_receipt_bytes']
 (o/'bones_maker_qa.json').write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2))
if __name__=='__main__':main()
