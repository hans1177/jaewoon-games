"""UV-space texture bake for original active Sea Ledger male jerkin/coat only.
Uses existing Godot incl. palette-independent texture sources, existing UV/mesh data;
does not alter body/geometry/rig/skin weights/texture coordinates. No Roblox.
"""
from pathlib import Path
import numpy as np,struct,json,hashlib,sys
from scipy import ndimage as nd
from PIL import Image,ImageDraw
import argparse
H=Path(__file__).resolve().parent
ap=argparse.ArgumentParser(description=__doc__)
ap.add_argument('--people',type=Path,default=H.parent.parent/'assets/people',help='existing pure Godot people folder')
ap.add_argument('--refs',type=Path,default=H/'ref/active_garment_bake')
ap.add_argument('--output',type=Path,required=True,help='isolated output folder (never modifies original model)')
args=ap.parse_args()
T=args.people/'tex';O=args.output;O.mkdir(parents=True,exist_ok=True)
src=args.people/'human_m.glb'
# These UV transforms are tied to the exact existing Godot model. A changed model
# requires fresh fitting and visual review; do not blindly reuse old charts.
if hashlib.sha256(src.read_bytes()).hexdigest()!='072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661':raise SystemExit('Original Godot human_m.glb changed; remeasure UV and review.')
raw=src.read_bytes();n=struct.unpack_from('<I',raw,12)[0];j=json.loads(raw[20:20+n]);b=raw[n+28:]
def rd(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];d={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']];w={'VEC3':3,'VEC2':2,'VEC4':4,'SCALAR':1}[a['type']]
 return np.frombuffer(b,d,a['count']*w,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,w).copy()
def get(name):
 node=next(n for n in j['nodes'] if n.get('name')==name);p=j['meshes'][node['mesh']]['primitives'][0];return rd(p['attributes']['POSITION']),rd(p['attributes']['NORMAL']),rd(p['attributes']['TEXCOORD_0']),rd(p['indices']).reshape(-1,3)
def tex(kind,s):
 return np.array(Image.open(T/f'fab_{kind}_{s}.jpg').convert('RGB'),dtype='f4')/255
def sample(im,uv):
 h,w=im.shape[:2];x=(uv[:,0]%1)*(w-1);y=(uv[:,1]%1)*(h-1)
 return np.column_stack([nd.map_coordinates(im[:,:,i],[y,x],order=1,mode='wrap') for i in range(3)])
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def bake(name,kind,scale=.6):
 p,no,uv,tr=get(name);n=512
 lo=uv.min(0);hi=uv.max(0);range_=hi-lo;start=lo-range_*.025;span=range_*1.05;u=(uv-start)/span
 pos=np.zeros((n,n,3),np.float32);norm=np.zeros_like(pos);valid=np.zeros((n,n),bool);bad=np.zeros((n,n),bool);hits=np.zeros((n,n),np.int16)
 for face in tr:
  a=u[face]*n;b0=a[0];v0=a[1]-b0;v1=a[2]-b0;den=v0[0]*v1[1]-v0[1]*v1[0]
  if abs(den)<1e-10:continue
  ll=np.maximum(0,np.floor(a.min(0)).astype(int));hh=np.minimum(n-1,np.ceil(a.max(0)).astype(int))
  if np.any(hh<ll):continue
  yy,xx=np.mgrid[ll[1]:hh[1]+1,ll[0]:hh[0]+1];q=np.column_stack((xx.ravel()+.5,yy.ravel()+.5));du=((q[:,0]-b0[0])*v1[1]-(q[:,1]-b0[1])*v1[0])/den;dv=(v0[0]*(q[:,1]-b0[1])-v0[1]*(q[:,0]-b0[0]))/den;ok=(du>=-1e-5)&(dv>=-1e-5)&(du+dv<=1.00001)
  if not ok.any():continue
  ww=np.c_[1-du[ok]-dv[ok],du[ok],dv[ok]];x=xx.ravel()[ok];y=yy.ravel()[ok];qpos=ww@p[face];qno=ww@no[face]
  old=valid[y,x];bad[y,x] |= old & (np.linalg.norm(pos[y,x]-qpos,axis=1)>.003)
  pos[y,x]=qpos;norm[y,x]=qno;valid[y,x]=True;hits[y,x]+=1
 # Actual 3D boundary edges: ignore duplicated UV seams by welding positions at 0.01mm.
 _,weld=np.unique(np.rint(p*1e5).astype(int),axis=0,return_inverse=True)
 edge={}
 for a in tr:
  for i in range(3):
   va,vb=int(a[i]),int(a[(i+1)%3]);key=tuple(sorted((int(weld[va]),int(weld[vb]))))
   edge.setdefault(key,[]).append((va,vb))
 seam=Image.new('L',(n,n));draw=ImageDraw.Draw(seam);count=0
 for e,items in edge.items():
  if len(items)!=1 or e[0]==e[1]:continue
  a,c=items[0];draw.line([tuple((u[a]*n).tolist()),tuple((u[c]*n).tolist())],fill=255,width=1);count+=1
 seam=np.array(seam)>0
 dist=nd.distance_transform_edt(~seam);edge_wear=np.exp(-(dist/4.1)**2);edge_indent=np.exp(-((dist-3.5)/1.9)**2)
 near=nd.distance_transform_edt(~valid,return_distances=False,return_indices=True);pos=pos[near[0],near[1]];norm=norm[near[0],near[1]];norm/=np.maximum(np.linalg.norm(norm,axis=2,keepdims=True),1e-7)
 # UV-space baked fabric microtexture exactly from supervisor's existing Godot textures.
 y,x=np.mgrid[0:n,0:n];coords=np.c_[(x.ravel()+.5)/n,(y.ravel()+.5)/n]*span+start
 al=sample(tex(kind,'dif'),coords*scale).reshape(n,n,3);normal=sample(tex(kind,'nor'),coords*scale).reshape(n,n,3);rough=sample(tex(kind,'rou'),coords*scale)[:,0].reshape(n,n)
 # Original generated fabric reference: keep runtime palette/tint authoritative.
 # Neutralize source hue to luminance, retain weave with a single non-tiled atlas
 # rather than repeatedly minifying 6 tiles into 512 pixels. This does not alter UV.
 ref=args.refs/f'{kind}_original_ref.jpg'
 if kind in ('satin','leather'):
  if not ref.is_file():raise SystemExit('Missing original reference: '+str(ref))
  im=np.array(Image.open(ref).convert('RGB'),dtype='f4')/255;lum=im@[.2126,.7152,.0722]
  lum=np.clip(lum/np.mean(lum)*.66,.28,.98)
  # Keep source weave millimeter scale on actual raw metric UVs rather than stretching to skirt aspect.
  rawcoords=coords*.18 if kind=='leather' else np.c_[(x.ravel()+.5)/n,(y.ravel()+.5)/n]*1.35
  mirror=1-np.abs((rawcoords%2)-1)
  ref_lum=nd.map_coordinates(lum,[mirror[:,1]*(len(lum)-1),mirror[:,0]*(lum.shape[1]-1)],order=1).reshape(n,n)
  ref_lum=.66+(ref_lum-.66)*(.73 if kind=='satin' else .88)
  al=np.repeat(ref_lum[:,:,None],3,axis=2)
  # Real reference weave relief, no imaginary seams or hard repeated tiles.
  ht=(ref_lum-nd.gaussian_filter(ref_lum,1.8))*.55
  gY,gX=np.gradient(nd.gaussian_filter(ht,.35));relief=3.0 if kind=='satin' else 3.6;N=np.stack([-gX*relief,gY*relief,np.ones_like(gX)],2);N/=np.linalg.norm(N,axis=2,keepdims=True);normal=N*.5+.5
  rough=np.clip((.70 if kind=='satin' else .78)+(ref_lum-.66)*.18,.63,.91)
 # Macro wear tied to actual 3D position and edge mask (not a repeating texture).
 q=pos;low=np.clip((p[:,1].max()-q[:,:,1])/max(.001,np.ptp(p[:,1])),0,1)
 # Broad coherent mottling: subtle garment-position-driven values. Keep original color tint untouched.
 wave=.5*np.sin(q[:,:,0]*41+q[:,:,1]*25+q[:,:,2]*17)+.3*np.sin(q[:,:,2]*68-q[:,:,1]*37)+.2*np.sin(q[:,:,1]*93+q[:,:,0]*29)
 hem=np.exp(-((low-.94)/.13)**2)
 # Geometry-specific curved seam support; actual boundary not invented stitch line.
 grad=0
 for i in range(3):grad+=nd.gaussian_gradient_magnitude(norm[:,:,i],1.5)**2
 curvature=np.clip(np.sqrt(grad)*5.5,0,1)
 # Fold pigments are keyed to actual shoulder, elbow and hip coordinates of
 # the original existing model. No pose-dependent geometry or body changes.
 sx=np.abs(q[:,:,0]);sy=q[:,:,1];sz=q[:,:,2]
 armcoord=(sx-.35528625)*.64-(sy-1.20819875)*.74+(.01922625-sz)*.06
 elbow=np.exp(-((sx-.35528625)/.108)**2-((sy-1.20819875)/.142)**2)
 shoulder=np.exp(-((sx-.188175)/.095)**2-((sy-1.39981)/.098)**2)
 waist=np.exp(-((sy-1.015)/.093)**2)*np.exp(-(sx/.205)**4)
 wrink=np.sin(armcoord*215+np.sin(sz*49+sy*23)*.8)*elbow + .45*np.sin((sx*.84+sy*.53)*165+np.sin(sz*23))*shoulder + .38*np.sin(sy*176+sx*30+np.sin(sx*51))*waist
 # Moderately emphasize physical linework and wear for actual satin fabric.
 strength=.095 if kind=='satin' else .075 if kind=='leather' else .045
 amount=.085 if kind=='leather' else .078 if kind=='satin' else .068
 modulation=1+amount*wave-.065*curvature+.045*edge_wear-.055*edge_indent+.025*hem+strength*wrink
 al=np.clip(al*modulation[:,:,None],0,1)
 rou=np.clip(rough+.10*edge_wear+.035*hem-.035*wave + (.07 if kind=='satin' else 0.0),0,1)
 height=.085*edge_wear-.045*edge_indent+.027*wave + (.13 if kind=='satin' else .075)*wrink
 gy,gx=np.gradient(nd.gaussian_filter(height,.6));N=normal*2-1;N[:,:,0]+=(-gx*(3.7 if kind=="satin" else 3.5));N[:,:,1]+=(gy*(3.7 if kind=="satin" else 3.5));N/=np.maximum(np.linalg.norm(N,axis=2,keepdims=True),1e-8);N=np.clip(N*.5+.5,0,1)
 # Chart padding extends exact values from occupied pixels, avoids interpolation through outside.
 def out(a,s):
  a=np.asarray(a);a=a[near[0],near[1]];dest=O/f'bake_{name}_m_{s}.jpg';Image.fromarray(np.clip(a*255,0,255).astype('u1')).save(dest,quality=94,subsampling=0);return {'file':dest.name,'bytes':dest.stat().st_size,'sha256':sha(dest)}
 files=[out(al,'dif'),out(N,'nor'),out(rou,'rou')]
 report={'piece':name,'material':kind,'triangles':int(len(tr)),'vertices':int(len(p)),'uv_min':lo.tolist(),'uv_max':hi.tolist(),'shader_transform':start.tolist()+(1/span).tolist(),'occupancy':float(valid.mean()),'overlap_conflict_pixels':int(bad.sum()),'occupied_pixels':int(valid.sum()),'physical_boundary_edges':count,'files':files}
 print(json.dumps(report));return report
rows=[bake(n,k) for n,k in [('jerkin','leather'),('jerkin_skirt','leather'),('coat','velvet'),('coat_skirt','velvet')]]
rows += [bake('doublet','satin',6.0),bake('doublet_in','satin',6.0)]
(O/'receipt.json').write_text(json.dumps({'source':str(src.name),'source_sha256':sha(src),'reference_source':'Exact current Godot fabric PBR base tiles, original human UV geometry (no Roblox)','pieces':rows},indent=2))
