"""Localized existing-art Vermos crow helmet revision; no body, rig or animation changes."""
from pathlib import Path
import sys,io,math,json,hashlib,struct
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt,binary_erosion
ROOT=Path(__file__).resolve().parents[1];sys.path.insert(0,str(ROOT/'references'))
from undead_maker import read_glb,access,sha_git,CT
def unit(v):
 v=np.asarray(v,dtype=float);return v/max(np.linalg.norm(v),1e-12)
base=(ROOT/'output/vermos.glb').read_bytes();src=(ROOT/'input/vermos_face.png').read_bytes()
assert sha_git(base)=='ad2eaaf2e660ce9ca5c8acb5d85c7d6985bb0b78'
assert sha_git(src)=='c538ae17de05345d8dbe85ea494bb05039c956b0'
j,b=read_glb(base);q=j['meshes'][0]['primitives'][0];attrs=q['attributes'];P,N,U,J,W=[access(j,b,attrs[k]) for k in ['POSITION','NORMAL','TEXCOORD_0','JOINTS_0','WEIGHTS_0']];F=access(j,b,q['indices']).reshape(-1,3)
headchart=(U[:,0]*2048>=1275)&(U[:,0]*2048<1523)&(U[:,1]*2048>=1731)&(U[:,1]*2048<2029)
rm=headchart[F].all(1);assert rm.sum()==224 and not (headchart[F].any(1)&~rm).any();keep=np.unique(F[~rm]);m=np.full(len(P),-1,int);m[keep]=np.arange(len(keep));f=m[F[~rm]]
v=j['bufferViews'][j['images'][0]['bufferView']];atlas=Image.open(io.BytesIO(b[v['byteOffset']:v['byteOffset']+v['byteLength']])).convert('RGB');atlas0=np.array(atlas);art=Image.open(io.BytesIO(src)).convert('RGB')
# Three head views are packed into previously unused atlas band. Background is removed
# using the source gray boundary only; actual green lenses, metal, worn bronze and
# ventilation detail remain direct source. No new drawn details.
boxes=[(59,207,440,777),(495,211,1088,777),(1106,207,1492,755)]
rects=[(0,1037,510,374),(516,1037,510,374),(1032,1037,510,374)]
masks=[]
for box,rect in zip(boxes,rects):
 a=np.array(art.crop(box));f0=a.astype(float);valid=(f0.mean(2)<149)|(np.ptp(f0,axis=2)>13);inside=binary_erosion(valid,iterations=1);_,idx=distance_transform_edt(~inside,return_indices=True);a=a[idx[0],idx[1]]
 atlas.paste(Image.fromarray(a).resize(rect[2:],Image.Resampling.LANCZOS),rect[:2]);masks.append(int(inside.sum()))
# Isolated original right-lens central crop (outer surfaces projected from source)
lensrect=(1548,1037,122,122)
# Rest shell: source's low helmet & beak have a 3D curved silhouette, not a flat plane.
# y, x radius, z rear, z front, center-front taper. Positive Z points front.
rings=[(1.773,.022,-.004,.061,0),(1.758,.055,-.030,.090,0),(1.725,.083,-.054,.111,0),
 (1.690,.092,-.055,.129,.002),(1.657,.089,-.057,.177,.034),(1.623,.081,-.051,.223,.068),
 (1.584,.061,-.041,.251,.103),(1.548,.049,-.022,.250,.120)]
p=[];tris=[]
for y,xr,zmin,zmax,taper in rings:
 for k in range(16):
  a=2*math.pi*k/16;c=math.cos(a);s=math.sin(a);zc=.5*(zmin+zmax-taper)
  z=zc+(zmax-taper-zc)*c+(taper*max(c,0)**8)
  # Narrow lower anterior beak while rear retains the skull depth.
  x=xr*s*(1-.46*max(c,0)*(taper/.12))
  
  if y==rings[-1][0]:
   y1=y+.026*max(-c,0)+.040*max(c,0)*(1-max(c,0)**10)-.012*max(c,0)**12
   z-=.025*max(c,0)*(1-max(c,0)**8)
  else:y1=y
  p.append([x,y1,z])
for k in range(len(rings)-1):
 for t in range(16):
  g=k*16+t;h=k*16+(t+1)%16;tris.extend([(g,h,h+16),(g,h+16,g+16)])
for k,up in [(0,True),(len(rings)-1,False)]:
 yy,xr,zmin,zmax,taper=rings[k];c=len(p);p.append([0,yy if up else yy+.012,.5*(zmin+zmax-taper) if up else .039])
 for t in range(16):
  a=k*16+t;d=k*16+(t+1)%16;tris.append((c,d,a) if up else (c,a,d))
p=np.asarray(p,float);tris=np.asarray(tris,int)
# Ensure winding and averaged smooth normals. The generated surface is closed.
center=np.array([0,1.66,.052]);tt=p[tris];fn=np.cross(tt[:,1]-tt[:,0],tt[:,2]-tt[:,0])
if np.sum(np.einsum('ij,ij->i',fn,tt.mean(1)-center))<0:tris=tris[:,[0,2,1]]
tt=p[tris];fn=np.cross(tt[:,1]-tt[:,0],tt[:,2]-tt[:,0]);ns=np.zeros_like(p)
for k in range(3):np.add.at(ns,tris[:,k],fn)
ns=np.array([unit(x) for x in ns])
np0=len(p);pp=[];nn=[];uu=[];newf=[];cache={}
def uvrect(rect,xy):
 x,y,w,h=rect;u,v=np.clip(xy,.008,.992);return [(x+u*w)/2048,(y+v*h)/2048]
def projected(x,view):
 # Shared y mapping aligns front-side lens height to actual source.
 u=(x[0]+.093)/.186 if view==0 else (x[2]+.057)/.31 if view==1 else (.093-x[0])/.186
 v=(1.773-x[1])/.240;return uvrect(rects[view],(u,v))
for tri,n in zip(tris,fn):
 center=p[tri].mean(0)
 # Keep the full eye region in one front chart; steep beak side normals alone
 # were selecting the side chart inside the projected eye, creating green tears.
 if center[2]>.080 and abs(center[0])<.080:v=0
 elif center[2]<.002 and abs(center[0])<.078:v=2
 else:v=1 if abs(n[0])>abs(n[2])*1.3 else (0 if n[2]>=0 else 2)
 ids=[]
 for i in tri:
  key=(i,v)
  if key not in cache:cache[key]=len(pp);pp.append(p[i]);nn.append(ns[i]);uu.append(projected(p[i],v))
  ids.append(cache[key])
 newf.append(ids)
# Physical domes for lenses, mounted on the source-projected rims.
# Keep only one material. The original green lens pigment is used for the dome.
for s in []: # Reject detached-looking physical caps; preserve source-projected round lenses.
 normal=unit((s*.30,.03,1));axis=unit((1,0,-s*.30));vert=unit(np.cross(normal,axis));c=np.array([s*.040,1.674,.111]);st=len(pp)
 # a closed low-poly cap with two rings + tip and buried base
 for depth,radius in [(-.006,.019),(.005,.020),(.012,.014)]:
  for k in range(8):
   th=2*math.pi*k/8;rd=math.cos(th)*axis+math.sin(th)*vert
   pp.append(c+depth*normal+radius*rd);nn.append(unit(normal*.7+rd*.5));uu.append(uvrect(lensrect,(.5+.45*math.cos(th)*radius/.020,.5-.45*math.sin(th)*radius/.020)))
 for a in range(2):
  for k in range(8):
   x=st+a*8+k;y=st+a*8+(k+1)%8;newf.extend([(x,y,y+8),(x,y+8,x+8)])
 for a,depth in [(0,-.006),(2,.016)]:
  ix=len(pp);pp.append(c+depth*normal);nn.append(-normal if a==0 else normal);uu.append(uvrect(lensrect,(.5,.5)))
  for k in range(8):
   x=st+a*8+k;y=st+a*8+(k+1)%8;newf.append((ix,y,x)if a==0 else(ix,x,y))
# 192 shell + 96 domes; fix triangle orientation per supplied shading normal.
pp=np.asarray(pp,np.float32);nn=np.asarray(nn,np.float32);uu=np.asarray(uu,np.float32);newf=np.asarray(newf,np.uint32);g=pp[newf];gn=np.cross(g[:,1]-g[:,0],g[:,2]-g[:,0]);flip=(gn*nn[newf].mean(1)).sum(1)<0;newf[flip]=newf[flip][:,[0,2,1]]
assert np.linalg.norm(gn,axis=1).min()>1e-10
jj=np.zeros((len(pp),4),np.uint16);jj[:,0]=44;ww=np.zeros((len(pp),4),np.float32);ww[:,0]=1
arrays=[np.concatenate([x[keep],y])for x,y in zip([P,N,U,J,W],[pp,nn,uu,jj,ww])]
ff=np.concatenate([f,newf+len(keep)]).astype(np.uint32);assert len(ff)<=16000
replace={}
for k,a in zip(['POSITION','NORMAL','TEXCOORD_0','JOINTS_0','WEIGHTS_0'],arrays):
 ac=j['accessors'][attrs[k]];ac['count']=len(a);replace[ac['bufferView']]=a.astype(CT[ac['componentType']]).tobytes()
 if k=='POSITION':ac['min']=a.min(0).tolist();ac['max']=a.max(0).tolist()
ac=j['accessors'][q['indices']];ac['count']=ff.size;replace[ac['bufferView']]=ff.astype(CT[ac['componentType']]).tobytes()
z=io.BytesIO();atlas.save(z,format='PNG',optimize=True);replace[j['images'][0]['bufferView']]=z.getvalue()
# All other buffer views are preserved byte-for-byte, no shifts in logical indices.
out=bytearray();exact=0
for i,v in enumerate(j['bufferViews']):
 old=b[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']];d=replace.get(i,old);exact+=int(i not in replace and old==d);out.extend(b'\0'*((-len(out))%4));v['byteOffset']=len(out);v['byteLength']=len(d);out.extend(d)
j['buffers'][0]['byteLength']=len(out);js=json.dumps(j,separators=(',',':')).encode();js+=b' '*((-len(js))%4);out+=b'\0'*((-len(out))%4);raw=struct.pack('<4sII',b'glTF',2,28+len(js)+len(out))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(out),b'BIN\0')+out
# Verify non-head vertex data and all triangles unchanged after compact mapping.
assert all(np.array_equal(x[keep],a[:len(keep)]) for x,a in zip([P,N,U,J,W],arrays))
assert np.array_equal(keep[ff[:len(f)]],F[~rm])
changed=np.any(np.array(atlas)!=atlas0,axis=2);allowed=np.zeros(changed.shape,bool)
for x,y,w,h in rects:allowed[y:y+h,x:x+w]=True
assert not (changed&~allowed).any()
target=Path(__file__).parent/'vermos.glb';target.write_bytes(raw)
receipt={'baseline_git':sha_git(base),'source_head_git':sha_git(src),'candidate_git':sha_git(raw),'candidate_sha256':hashlib.sha256(raw).hexdigest(),'triangles_before':len(F),'triangles_after':len(ff),'head_triangles_removed':int(rm.sum()),'head_triangles_added':len(newf),'nonhead_triangles_exact':len(f),'nonhead_vertices_exact':len(keep),'other_buffer_views_exact':exact,'mask_source_foreground_pixels':masks,'atlas_changed_pixels':int(changed.sum()),'atlas_unrelated_changed_pixels':0,'head_bounds':[pp.min(0).tolist(),pp.max(0).tolist()],'head_joint':44,'note':'Source front/side/rear projected and geometry based on closed crow-mask profile, source-projected green lenses (first dome variant visibly clipped and was rejected); vent holes painted not perforated. No body geometry or animations changed.'}
(Path(__file__).parent/'mask_receipt.json').write_text(json.dumps(receipt,indent=2));print(receipt)
