import numpy as np,trimesh
from PIL import Image
from scipy.ndimage import label,binary_fill_holes,binary_erosion,map_coordinates,maximum_filter
import json,hashlib,argparse
from pathlib import Path
p=argparse.ArgumentParser();p.add_argument('--mesh-ply',type=Path,required=True);p.add_argument('--source',type=Path,required=True);p.add_argument('--output-dir',type=Path,required=True);aargs=p.parse_args();aargs.output_dir.mkdir(parents=True,exist_ok=True)
m=trimesh.load(aargs.mesh_ply,process=False); v=np.asarray(m.vertices); n=np.asarray(m.vertex_normals); old=m.visual.vertex_colors.copy(); c=old[:,:3].astype(float)
a=np.array(Image.open(aargs.source).convert('RGB').crop((0,0,724,724))).astype(float)
yy,xx=np.indices(a.shape[:2]); blue=(yy>240)&(yy<320)&(a[:,:,2]>a[:,:,0]+10)&(a[:,:,2]>a[:,:,1]+5)
src=[];dst=[]
for side in [-1,1]:
 p=blue&((xx-362)*side>0); src.append([np.median(xx[p]),np.median(yy[p])]);
 k=(v[:,0]>0)&(v[:,2]>.0)&(v[:,2]<.25)&(v[:,1]*side>0)&(c[:,2]>c[:,0]+3)&(c[:,2]>c[:,1]+1)&(n[:,0]>.2)
 assert p.sum()>50 and k.sum()>10; dst.append(np.median(v[k],axis=0))
src=np.array(src);dst=np.array(dst); zeye=dst[:,2].mean(); yeye=src[:,1].mean()
sel=(a.max(2)-a.min(2)<18)&(a.mean(2)>100)&(a.mean(2)<200); lab,num=label(sel); edge=set(np.r_[lab[0],lab[-1],lab[:,0],lab[:,-1]])-{0}; mask=binary_fill_holes(~np.isin(lab,list(edge)));lab,num=label(mask); counts=np.bincount(lab.ravel());counts[0]=0;mask=lab==counts.argmax(); y,x=np.where(mask)
# Map visible eye centers and full reference extents monotonically, not a mesh warp.
u=np.interp(v[:,1],[v[:,1].min(),dst[0,1],dst[1,1],v[:,1].max()],[x.min(),src[0,0],src[1,0],x.max()]); w=np.interp(v[:,2],[v[:,2].min(),zeye,v[:,2].max()],[y.max(),yeye,y.min()])
ui=np.rint(u).astype(int); wi=np.rint(w).astype(int)
depth=np.full((724,724),-1e5,dtype=np.float32); np.maximum.at(depth,(wi,ui),v[:,0]);depth=maximum_filter(depth, size=7);vis=(depth[wi,ui]-v[:,0]<.018)
# Keep original neural-derived side/back where evidence does not exist; feather geometric edges.
valid=binary_erosion(mask,iterations=2)[wi,ui]; aweight=np.clip((n[:,0]-.08)/.60,0,1)*vis*valid; aweight=aweight*aweight*(3-2*aweight)
sampled=np.stack([map_coordinates(a[:,:,k],(w,u),order=1,mode='nearest') for k in range(3)],axis=1)/255.
linear=np.where(sampled<=.04045,sampled/12.92,((sampled+.055)/1.055)**2.4)
# glTF COLOR_0 vertex colors are linear.
new=np.round(np.clip(c/255*(1-aweight[:,None])+linear*aweight[:,None],0,1)*255).astype(np.uint8)
m.visual.vertex_colors=np.column_stack([new,old[:,3]])
trimesh.util.allclose=lambda a,b,atol=1e-8:float(np.ptp(a-b))<atol
m.export(aargs.output_dir/'front_preview.glb')
receipt={'mesh_original_sha256':hashlib.sha256(aargs.mesh_ply.read_bytes()).hexdigest(),'vertices':len(v),'triangles':len(m.faces),'source_eye_px':src.tolist(),'generated_eye_xyz':dst.tolist(),'front_supported_vertices':int((aweight>0).sum()),'source_dominant_vertices':int((aweight>.9).sum()),'review_only':True,'method':'source front projection, semantic iris landmarks, depth visibility and feather; side/back neural color kept'}
(aargs.output_dir/'receipt.json').write_text(json.dumps(receipt,indent=2)); print(receipt)
