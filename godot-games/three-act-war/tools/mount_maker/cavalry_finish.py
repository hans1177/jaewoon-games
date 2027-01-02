"""Final cavalry surface corrections on exact V9: hair geometry, source leg atlas only."""
from pathlib import Path
import argparse,hashlib,json,io,numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt,gaussian_filter1d
from mount_maker import Writer,read_glb,access,sha_git,Geometry,Atlas,exact,unit
ROOT=Path(__file__).resolve().parent
def mesh(j,b,name):
 q=next(x for x in j['meshes']if x['name']==name)['primitives'][0];return {k:access(j,b,v)for k,v in q['attributes'].items()},access(j,b,q['indices']).reshape(-1,3)
def setmesh(w,name,A,F):
 q=next(x for x in w.j['meshes']if x['name']==name)['primitives'][0];q['attributes']={k:w.arr(v,'VEC2' if k=='TEXCOORD_0' else 'VEC4' if k.startswith(('JOINTS','WEIGHTS')) else 'VEC3',5123 if k=='JOINTS_0' else 5126,limits=k=='POSITION')for k,v in A.items()};q['indices']=w.arr(F.astype(np.uint32).ravel(),'SCALAR',5125)
def image_bytes(j,b):
 v=j['bufferViews'][j['images'][0]['bufferView']];return b[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]
def cross_z(P,F,z):
 T=P[F];Q=[]
 for k in range(3):
  A,B=T[:,k],T[:,(k+1)%3];u,v=A[:,2]-z,B[:,2]-z;m=(u*v<=0)&(abs(u-v)>1e-8);Q.extend(A[m]+(B[m]-A[m])*(u[m]/(u[m]-v[m]))[:,None])
 return np.array(Q)
def body_x(T,y,z):
 A,B,C=T[:,0],T[:,1],T[:,2];u=B[:,1:]-A[:,1:];v=C[:,1:]-A[:,1:];d=np.array([y,z])-A[:,1:];det=u[:,0]*v[:,1]-u[:,1]*v[:,0];ok=abs(det)>1e-10
 s=np.divide(d[:,0]*v[:,1]-d[:,1]*v[:,0],det,out=np.zeros_like(det),where=ok);t=np.divide(u[:,0]*d[:,1]-u[:,1]*d[:,0],det,out=np.zeros_like(det),where=ok);m=ok&(s>=-1e-5)&(t>=-1e-5)&(s+t<=1.00001)
 if m.any():return float(np.max(A[m,0]+s[m]*(B[m,0]-A[m,0])+t[m]*(C[m,0]-A[m,0])))
 return None
def neck_weight(z):
 if z<.65:
  v=float(np.clip((.65-z)/.30,0,1));return ((4,5,0,0),(v,1-v,0,0))
 if z<.94:
  v=(.94-z)/.29;return ((5,6,0,0),(v,1-v,0,0))
 if z<1.19:
  v=(1.19-z)/.25;return ((6,7,0,0),(v,1-v,0,0))
 return 7
def hair_tiles(U,F):
 q=U[F].mean(1)*2048;tile=((q[:,0]-4)//64+(q[:,1]-1876)//64*31).astype(int);mask=q[:,1]>=1876;return mask&(tile<3)&(tile>=0),mask&(tile>=3)&(tile<6)
def tail_warp(P):
 x,y,z=P.T;t=np.clip((1.69-y)/1.17,0,1);s=t*t*(3-2*t);u=np.clip(t/.43,0,1);u=u*u*(3-2*u);return np.c_[x*(1+.30*s),y-.19*s,z-.23*u*(1-.44*t)]
def atlas_legs(img,src):
 # Dedicated four seamless material strips in unused atlas row. Each samples
 # actual hair/fur along anatomical front/rear leg; exclude background and hoof.
 # Horizontal local source pixels, row-wise body silhouette; edge reflected.
 im=np.array(img);A=np.array(src.convert('RGB')).astype(float);tiles={}
 for k,(name,cx0,cx1) in enumerate([('front_l',845,943),('front_r',845,943),('hind_l',385,543),('hind_r',385,543)]):
  Y0,Y1=480,846;strip=A[Y0:Y1,cx0:cx1];bg=np.median(A[Y0:Y1,25:38],axis=1);mask=np.linalg.norm(strip-bg[:,None,:],axis=2)>17;pix=strip.copy()
  # Use nearest visible fur in each row; preserve source knee tonal gradient.
  if not mask.any():raise ValueError('empty leg source')
  inds=distance_transform_edt(~mask,return_indices=True,return_distances=False);pix=pix[inds[0],inds[1]]
  rows=[]
  for y,row in enumerate(pix):
   idx=np.where(mask[y])[0]
   if len(idx)<2:idx=np.arange(len(row))
   lo,hi=np.percentile(idx,[15,85]);xx=np.linspace(lo,hi,112);xx=np.round(xx).astype(int);rows.append(row[xx])
  val=np.array(rows);# mild longitudinal pigment blend, retaining texture
  low=gaussian_filter1d(val,8,axis=0);val=.72*val+.28*low
  X=400+k*190;Y=1942;W,H=184,102;patch=Image.fromarray(np.clip(val,0,255).astype('uint8')).resize((W,H),Image.Resampling.LANCZOS);im[Y:Y+H,X:X+W]=np.asarray(patch);tiles[name]=(X,Y,W,H)
 return Image.fromarray(im),tiles
def make(inp,out,rep):
 raw=inp.read_bytes();j,b=read_glb(raw);w=Writer(raw);A,F=mesh(j,b,'body');P=A['POSITION'];T=P[F];oldUV=A['TEXCOORD_0'];im=Image.open(io.BytesIO(image_bytes(j,b))).convert('RGB');src=Image.open(io.BytesIO(exact(ROOT/'input/cavalry_horse.png')));tack=Image.open(io.BytesIO(exact(ROOT/'input/cavalry_horse_tack.png')));atlas=Atlas(src,tack,'cavalry')
 im,tiles=atlas_legs(im,src);cent=T.mean(1);leg=(cent[:,1]>.155)&(cent[:,1]<1.16)&(abs(cent[:,2])>.42)&(abs(cent[:,0])>.06)
 # Keep existing exact hoof UV polygons. Split only UV seams to avoid interpolating
 # between new tile and original atlas; render geometry and weights facewise exact.
 B={k:list(v)for k,v in A.items()};FF=F.copy();cache={}
 for fi in np.where(leg)[0]:
  sign='l' if cent[fi,0]>0 else 'r';limb='front' if cent[fi,2]>0 else 'hind';name=limb+'_'+sign;X,Y,W,H=tiles[name];cx=(.19 if limb=='front' else .21)*(1 if sign=='l' else -1)
  for k,i in enumerate(F[fi]):
   key=(int(i),name)
   if key not in cache:
    cache[key]=len(B['POSITION'])
    for attr in B:B[attr].append(A[attr][i].copy())
    p=P[i];u=np.clip((p[0]-cx)/.30+.5,.025,.975);v=np.clip((1.16-p[1])/(1.16-.155),.02,.98);B['TEXCOORD_0'][-1]=[(X+3+(W-6)*u)/2048,(Y+3+(H-6)*v)/2048]
   FF[fi,k]=cache[key]
 B={k:np.array(v)for k,v in B.items()};used,inv=np.unique(FF.ravel(),return_inverse=True);B={k:v[used]for k,v in B.items()};FF=inv.reshape(-1,3);setmesh(w,'body',B,FF)
 # Remove flat mane curtain and replace with 5 closed sculpted locks attached
 # to actual V9 dorsal/side surfaces; keep existing forelock around poll.
 C,G=mesh(j,b,'source_tack');Q=C['POSITION'];mane,tail=hair_tiles(C['TEXCOORD_0'],G);gcent=Q[G].mean(1);keep=~mane | (gcent[:,2]>1.22)
 # Enlarge and lengthen existing coherent tail locks without rig edits.
 tailI=np.unique(G[tail]);X=Q[tailI];Y=tail_warp(X);C['POSITION'][tailI]=Y
 N=C['NORMAL'][tailI];J=np.stack([(tail_warp(X+v)-tail_warp(X-v))/(2e-4) for v in np.eye(3)*1e-4],axis=2);NN=np.einsum('nij,nj->ni',np.linalg.inv(J).transpose(0,2,1),N);NN/=np.linalg.norm(NN,axis=1)[:,None];C['NORMAL'][tailI]=NN
 d=Geometry(atlas);roots=[];allcent=[]
 for k,z0 in enumerate([.52,.675,.83,.985,1.14]):
  q=cross_z(P,F,z0);crest=float(q[q[:,1]>1.45,1].max());t=np.linspace(0,1,7);pts=[];widths=[]
  L=[.29,.32,.35,.32,.30][k]
  for i,f in enumerate(t):
   z=z0-.115*f+.014*np.sin(f*np.pi)*(1 if k%2 else -1);y=crest-.012-L*f**1.04
   if i==0:x=.018;y=crest+.007
   else:
    xx=body_x(T,y,z);x=(xx if xx is not None else .10)+.008
   r=[.027,.055,.064,.060,.043,.026,.004][i];pts.append((x,y,z));widths.append(r)
  wi=[neck_weight(p[2])for p in pts];d.hair_volume(pts,widths,wi,segments=6,flatten=.75);roots.append({'z':z0,'dorsal_y':crest,'root':pts[0],'tip':pts[-1]});allcent.extend(pts)
 atlas.projector.apply(d,0,'mane')
 q=d.primitive(w); # extract generated geometry using temporary writer arrays
 from mount_maker import access as ac
 J0=w.j;M={k:ac(J0,w.buf,v)for k,v in q['attributes'].items()};MF=ac(J0,w.buf,q['indices']).reshape(-1,3)
 E={k:np.concatenate([C[k],M[k]],axis=0)for k in C};GF=np.concatenate([G[keep],MF+len(Q)],axis=0)
 # Compact unused legacy curtain vertices. Facewise nonhair tack geometry exact.
 used,inv=np.unique(GF.ravel(),return_inverse=True);E={k:v[used]for k,v in E.items()};GF=inv.reshape(-1,3);setmesh(w,'source_tack',E,GF)
 buf=io.BytesIO();im.save(buf,format='PNG',optimize=True);w.j['images'][0]['bufferView']=w.view(buf.getvalue());w.save(out)
 tri=sum(w.j['accessors'][m['primitives'][0]['indices']]['count']//3 for m in w.j['meshes']);assert tri<=12000,tri
 r={'input_git_blob':sha_git(raw),'output_git_blob':sha_git(out.read_bytes()),'output_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'triangles':tri,'leg_faces_remapped':int(leg.sum()),'leg_uv_split_vertices':len(cache),'leg_atlas_tiles':tiles,'old_flat_mane_faces_removed':int((~keep).sum()),'new_closed_mane_faces':len(MF),'mane5_root_and_tip':roots,'tail_vertices_modified':len(tailI),'tail_old_bounds':[X.min(0).tolist(),X.max(0).tolist()],'tail_new_bounds':[Y.min(0).tolist(),Y.max(0).tolist()],'note':'V9 body face geometry/skin exact; only UV seams split for source leg texture. Existing hoof UV and nonhair tack unchanged. Five actual volumetric source-colored mane clumps. Tail root anchored, distal hair enlarged/lengthened; same source rig/motion.'};rep.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--input',type=Path,default=ROOT/'previous/cavalry_mount.glb');p.add_argument('--output',type=Path,default=ROOT/'output/cavalry_mount.glb');p.add_argument('--report',type=Path,default=ROOT/'output/cavalry_finish.json');a=p.parse_args();make(a.input,a.output,a.report)
