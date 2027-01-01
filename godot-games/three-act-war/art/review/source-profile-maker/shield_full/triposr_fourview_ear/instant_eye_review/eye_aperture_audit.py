import numpy as np,pathlib,json,struct,subprocess
from PIL import Image,ImageDraw
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
def load(p):
 v=[];f=[]
 for l in pathlib.Path(p).open():
  if l.startswith('v '):v.append([float(a) for a in l.split()[1:4]])
  elif l.startswith('f '):f.append([int(a.split('/')[0])-1 for a in l.split()[1:]])
 return np.array(v),np.array(f)
P,F=load('raw_head.obj');Q,G=load('head_retopo.obj');mn=P.min(0);mx=P.max(0);ge=np.array([[.2583197355270386,-.07847058773040771,.09894120693206787],[.25539636611938477,.11941182613372803,.09894120693206787]])
def project(p):return np.column_stack([np.interp(p[:,1],[mn[1],ge[0,1],ge[1,1],mx[1]],[148,313,450,586]),np.interp(p[:,2],[mn[2],ge[:,2].mean(),mx[2]],[712,292.25,11])])
def poly(pts):
 im=Image.new('1',(724,724));ImageDraw.Draw(im).polygon(pts,fill=1);return np.array(im,dtype=bool)
left=poly([(276,290),(286,281),(305,276),(322,277),(339,284),(347,293),(337,301),(316,306),(296,303),(282,299)])
right=poly([(416,290),(427,280),(448,276),(469,278),(483,286),(488,294),(477,303),(460,306),(439,303),(423,299)])
def raster(p,f,name):
 if f.shape[1]==4:tri=np.vstack([f[:,[0,1,2]],f[:,[0,2,3]]]);owner=np.tile(np.arange(len(f)),2)
 else:tri=f;owner=np.arange(len(f))
 xy=project(p);x=pathlib.Path(name+'.ras');o=x.with_suffix('.out');x.write_bytes(b'RAS1'+struct.pack('<4I',724,724,len(p),len(tri))+xy.astype('<f4').tobytes()+p[:,0].astype('<f4').tobytes()+tri.astype('<u4').tobytes());print(subprocess.check_output(['../raster',str(x),str(o)],text=True));n=724**2;b=o.read_bytes();ids=np.frombuffer(b,'<i4',count=n).reshape(724,724);d=np.frombuffer(b,'<f4',count=n,offset=n*12).reshape(724,724);own=np.full_like(ids,-1);hit=ids>=0;own[hit]=owner[ids[hit]];return own,d
out={}
patch_faces=[]
for name,p,f in [('raw',P,F),('quad',Q,G)]:
 ids,depth=raster(p,f,name+'-eye');xy=project(p);cent=xy[f].mean(1);cx=np.clip(np.floor(cent[:,0]).astype(int),0,723);cy=np.clip(np.floor(cent[:,1]).astype(int),0,723);cd=p[f,0].mean(1);visible=(ids[cy,cx]>=0)&(np.abs(depth[cy,cx]-cd)<.008);rows=[]
 for k,m in enumerate([left,right]):
  selected=np.flatnonzero(m[cy,cx]&visible);ff=f[selected];ee=np.sort(np.concatenate([ff[:,[i,(i+1)%ff.shape[1]]] for i in range(ff.shape[1])]),axis=1);e,c=np.unique(ee,axis=0,return_counts=True);bd=e[c==1];vv,vc=np.unique(bd,return_counts=True);vg=coo_matrix((np.ones(len(bd)*2),(np.r_[bd[:,0],bd[:,1]],np.r_[bd[:,1],bd[:,0]])),shape=(len(p),len(p))).tocsr()[vv][:,vv];ncomp,_=connected_components(vg,directed=False);vi=np.unique(ff);frontmask=np.isin(ids,selected);iou=(frontmask&m).sum()/max(1,(frontmask|m).sum());row={'selected_faces':len(ff),'boundary_edges':len(bd),'boundary_components':ncomp,'noncycle_boundary_vertices':int((vc!=2).sum()),'Euler':int(len(vi)-len(e)+len(ff)),'actual_projected_aperture_iou':float(iou),'source_pixel_coverage':float((frontmask&m).sum()/m.sum()),'depth_range':[float(p[vi,0].min()),float(p[vi,0].max())],'boundary_depth_range':[float(p[vv,0].min()),float(p[vv,0].max())]};rows.append(row);print(name,k,row);
  if name=='quad':patch_faces.append({'eye':k,'selected_faces':selected.tolist(),'boundary_edges':bd.tolist(),'boundary_vertices':vv.tolist()})
 out[name]=rows
pathlib.Path('eye-aperture-audit.json').write_text(json.dumps(out,indent=2))

pathlib.Path("eye-aperture-patches.json").write_text(json.dumps(patch_faces,indent=2))
