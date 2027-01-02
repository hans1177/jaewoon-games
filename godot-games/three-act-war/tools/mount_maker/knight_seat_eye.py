"""V11: exact final knight mount closed concave seat and recessed aperture eye.
No changes to passed cavalry. One material/atlas; optional actual eye emission
uses UV2 black tile for all non-eye surfaces, same atlas texture index.
"""
from pathlib import Path
import argparse,hashlib,io,json,numpy as np
from PIL import Image
from mount_maker import Writer,read_glb,access,sha_git,Atlas,Geometry,exact,unit
from cavalry_finish import mesh,setmesh,image_bytes,body_x
from knight_finish import semantic
ROOT=Path(__file__).resolve().parent
def surface_y(T,x,z):
 A,B,C=T[:,0],T[:,1],T[:,2];u=B[:,[0,2]]-A[:,[0,2]];v=C[:,[0,2]]-A[:,[0,2]];d=np.array([x,z])-A[:,[0,2]];det=u[:,0]*v[:,1]-u[:,1]*v[:,0];ok=abs(det)>1e-10
 q=np.divide(d[:,0]*v[:,1]-d[:,1]*v[:,0],det,out=np.zeros_like(det),where=ok);r=np.divide(u[:,0]*d[:,1]-u[:,1]*d[:,0],det,out=np.zeros_like(det),where=ok);m=ok&(q>=-1e-5)&(r>=-1e-5)&(q+r<=1.00001)
 if m.any():return float(np.max(A[m,1]+q[m]*(B[m,1]-A[m,1])+r[m]*(C[m,1]-A[m,1])))
 P=T.reshape(-1,3);i=np.argmin(np.linalg.norm(P[:,[0,2]]-[x,z],axis=1));return float(P[i,1])
def append(w,A,F,keep,d):
 q=d.primitive(w);M={k:access(w.j,w.buf,v)for k,v in q['attributes'].items()};MF=access(w.j,w.buf,q['indices']).reshape(-1,3);B={k:np.concatenate([v,M[k]])for k,v in A.items()};FF=np.concatenate([F[keep],MF+len(A['POSITION'])]);I,inv=np.unique(FF.ravel(),return_inverse=True);return {k:v[I]for k,v in B.items()},inv.reshape(-1,3),len(MF)
def cut_poly(poly,p0,p1):
 # convex clip, split into inside/outside polygons in yz; interpolation barycentrics
 E=p1-p0
 def side(v):return E[0]*(v[0]-p0[0])*(-0)+E[0]*(v[1]-p0[1])-E[1]*(v[0]-p0[0])
 inside=[];outside=[]
 for i,v in enumerate(poly):
  w=poly[(i+1)%len(poly)];a,b=side(v[:2]),side(w[:2]);inn=a>=-1e-10;jn=b>=-1e-10
  (inside if inn else outside).append(v)
  if inn!=jn:
   x=v+(w-v)*a/(a-b);inside.append(x);outside.append(x)
 return inside,outside
def make(inp,out,rep,emit=False):
 raw=inp.read_bytes();j,b=read_glb(raw);assert sha_git(raw)=='9179dba9e84f73d2c2b877a400f5b82df7850c9e';w=Writer(raw);src=Image.open(io.BytesIO(exact(ROOT/'input/knight_horse.png')));tack=Image.open(io.BytesIO(exact(ROOT/'input/knight_horse_tack.png')));atlas=Atlas(src,tack,'knight');im=Image.open(io.BytesIO(image_bytes(j,b))).convert('RGB');pix=np.array(im)
 C,H=mesh(j,b,'source_tack');Q=C['POSITION'];cloth=Q[H[:140]];marker=next(n for n in j['nodes']if n['name']=='saddle');my=marker['translation'][1];center_y=my-.050;zc=marker['translation'][2]
 # Complete closed seat surface, sculpted lower center and raised pommel/cantle,
 # actual underside fitted to already verified external blanket. Rings shared
 # across top/bottom/walls to give exact geometric manifold (no open box).
 d=Geometry(atlas);rows=[];bot=[];nz=10;nx=8;coords=[]
 def topy(x,z,u):
  end=np.clip(abs(z-zc)/(.425 if z<zc else .41),0,1)
  rise=(.100 if z<zc else .084)*end**3.1
  return max(surface_y(cloth,x,z)+.040,center_y+rise+.026*u*u)
 for iz,z in enumerate(np.linspace(-.39,.43,nz+1)):
  t=(z-zc)/.425;width=.196+.043*abs(t)**1.5
  row=[];bottom=[]
  for u in np.linspace(-1,1,nx+1):
   x=width*u;y=topy(x,z,u);by=surface_y(cloth,x,z)+.008
   # Center is an actual physical concavity; outer lip continuous, bottom conforming.
   uv=atlas.sw['leather_dark' if abs(u)<.70 else 'leather_high' if abs(u)>.94 else 'leather']
   row.append(d.vert((x,y,z),unit([.18*u,1,.22*t]),uv,(3,0,0,0) if False else 3))
   # blanket follows original bone blend; use nearby original cloth weight at
   # x/z closest, preserving dynamic relationship.
   ids0=np.unique(H[:140]);i=ids0[np.argmin(np.sum((Q[ids0][:,[0,2]]-[x,z])**2,axis=1))]
   bottom.append(d.vert((x,by,z),[0,-1,0],atlas.sw['leather_dark'],(C['JOINTS_0'][i],C['WEIGHTS_0'][i])))
  rows.append(row);bot.append(bottom)
 for k in range(nz):
  for q in range(nx):d.quad(rows[k][q],rows[k+1][q],rows[k+1][q+1],rows[k][q+1]);d.quad(bot[k][q],bot[k][q+1],bot[k+1][q+1],bot[k+1][q])
  for q in [0,nx]:d.quad(rows[k][q],bot[k][q],bot[k+1][q],rows[k+1][q])
 for k in [0,nz]:
  for q in range(nx):d.quad(rows[k][q],rows[k][q+1],bot[k][q+1],bot[k][q])
 edge={}
 for f in d.f:
  for i,k in zip(f,f[1:]+f[:1]):
   e=tuple(sorted([i,k]));edge[e]=edge.get(e,0)+1
 assert all(v==2 for v in edge.values())
 # Smooth normals from actual geometry, orient top/bottom as explicitly authored.
 pts=np.array(d.p);f=np.array(d.f);T=pts[f];N=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]);target=np.array(d.n)[f].mean(1);bad=(N*target).sum(1)<0;f[bad]=f[bad][:,[0,2,1]];N[bad]*=-1;nn=np.zeros_like(pts)
 for ii in range(3):np.add.at(nn,f[:,ii],N)
 d.n=[unit(v)for v in nn];d.f=[tuple(v)for v in f]
 oldseat=np.ones(len(H),bool);oldseat[316:636]=False;C2,H2,nf=append(w,C,H,oldseat,d);setmesh(w,'source_tack',C2,H2)
 # Preserve first 316 blanket/trim faces, remove or replace old seat faces only;
 # new seat at mesh end. Geometry receipt provides semantic face range for audit.
 seat_begin=int(oldseat.sum());seat_end=seat_begin+nf
 # Eye: remove existing dark/teal flat orbital disc and prior partial bone rings.
 A,F=mesh(j,b,'open_ribs_and_bone_limbs');P=A['POSITION'];U=A['TEXCOORD_0'];sk=semantic(U,F,'skull');ST=P[F[sk]];q=U[F].mean(1)*2048;disc=(q[:,0]>1530)&(q[:,0]<1700)&(q[:,1]>1940);keep=~disc;keep[5556:5640]=False;keep[6084:6168]=False
 B={k:list(v)for k,v in A.items()};addf=[];cy,cz=2.3034,1.185;ry,rz=.043,.048;ns=16;angles=np.linspace(0,2*np.pi,ns,endpoint=False);polygon=np.c_[cy+ry*np.cos(angles),cz+rz*np.sin(angles)]
 cut_count=0
 # Clip the actual exterior skull triangles against an elliptical polygon in yz,
 # not just overlay a dark material. The rim meets exact cut boundary at sampled
 # skull surface; all other skull triangles/rig attributes unchanged.
 for i in np.where(sk)[0]:
  tri=F[i];xyz=P[tri];s=1 if xyz[:,0].mean()>0 else -1
  if xyz[:,0].mean()*s<.025:continue
  if xyz[:,1].min()>cy+ry or xyz[:,1].max()<cy-ry or xyz[:,2].min()>cz+rz or xyz[:,2].max()<cz-rz:continue
  poly=[np.r_[xyz[k,1:3],np.eye(3)[k]]for k in range(3)];parts=[]
  for k in range(ns):
   if len(poly)<3:break
   poly,outer=cut_poly(poly,polygon[k],polygon[(k+1)%ns])
   if len(outer)>=3:parts.append(outer)
  if len(poly)<3:continue
  # true nonzero cut aperture only; discard remaining interior
  if abs(np.cross(poly[1][:2]-poly[0][:2],poly[2][:2]-poly[0][:2]))<1e-10:continue
  keep[i]=False;cut_count+=1
  for outer in parts:
   ids=[];verts=[]
   for v in outer:
    bw=v[2:];pos=bw@xyz
    if verts and np.linalg.norm(pos-verts[-1])<1e-8:continue
    if len(verts)>1 and np.linalg.norm(pos-verts[0])<1e-8:continue
    verts.append(pos);ids.append(len(B['POSITION']))
    for key,vals in A.items():
     if key=='JOINTS_0':w0=vals[tri[0]].copy()
     else:w0=bw@vals[tri]
     if key=='NORMAL':w0=unit(w0)
     B[key].append(w0)
   for k in range(1,len(ids)-1):
    p=np.array([B['POSITION'][ids[0]],B['POSITION'][ids[k]],B['POSITION'][ids[k+1]]]);
    if np.linalg.norm(np.cross(p[1]-p[0],p[2]-p[0]))>1e-8:addf.append((ids[0],ids[k],ids[k+1]))
 B={k:np.array(v)for k,v in B.items()};F0=np.concatenate([F[keep],np.asarray(addf,np.uint32)]);d2=Geometry(atlas);eye_rows=[];rim_outer=[];iris_ids=[]
 # Source palette with real emissive UV2 mask tile: all other surfaces sample
 # black tile of same atlas. Actual native material support separately checked.
 pix[1942:2044,1760:1816]=0
 for k in range(102):
  t=k/101;c=np.array([np.interp(t,[0,.36,.68,1],v)for v in [[22,25,5,12],[178,214,74,16],[192,223,88,23]]]);pix[1942+k,1530:1700]=np.clip(c,0,255).astype(np.uint8)
 for s in [-1,1]:
  rings=[];xvals=[]
  # Outer bone rim over cut edge, interior ring descends into skull. Surface X is
  # evaluated per angle, matching sloping cranium instead of planar external disc.
  for fr,dep,color in [(1.24,-.003,'bone_light'),(1.04,-.004,'bone'),(.85,.010,'bone_shadow'),(.70,.019,'dark'),(.58,.020,'eye'),(.26,.022,'eye')]:
   row=[]
   for k,th in enumerate(angles):
    y=cy+ry*fr*np.cos(th);z=cz+rz*fr*np.sin(th);T=ST.copy();T[:,:,0]*=s;x=body_x(T,y,z)
    if x is None:x=body_x(T,cy,cz)
    x=max(.035,float(x)-dep);v=(s*x,y,z);uv=atlas.sw.get(color,atlas.sw['dark'])
    if color=='eye':uv=((1530+80)/2048,(1942+(fr/.58)*38)/2048)
    row.append(d2.vert(v,[s,0,0],uv,7));xvals.append(x)
   rings.append(row)
  for k in range(len(rings)-1):
   for q in range(ns):d2.quad(rings[k][q],rings[k][(q+1)%ns],rings[k+1][(q+1)%ns],rings[k+1][q])
  x=body_x(ST*np.array([s,1,1]),cy,cz)-.022;c=d2.vert((s*x,cy,cz),[s,0,0],((1530+80)/2048,(1942+1)/2048),7)
  for k in range(ns):d2.triangle(c,rings[-1][k],rings[-1][(k+1)%ns])
  eye_rows.append({'side':s,'actual_skull_center_x':float(x+.022),'teal_center_x':float(x),'recess_m':.022,'outer_rim_boundary_x_range':[min(xvals),max(xvals)]})
 # Cut and bowl use same actual source skull color/weights, no bone additions.
 q=d2.primitive(w);M={k:access(w.j,w.buf,v)for k,v in q['attributes'].items()};MF=access(w.j,w.buf,q['indices']).reshape(-1,3);eye_verts=(M['TEXCOORD_0'][:,0]*2048>1530)&(M['TEXCOORD_0'][:,0]*2048<1700)&(M['TEXCOORD_0'][:,1]*2048>=1942)
 B={k:np.concatenate([v,M[k]],axis=0)for k,v in B.items()};FF=np.concatenate([F0,MF+len(B['POSITION'])-len(M['POSITION'])]);I,inv=np.unique(FF.ravel(),return_inverse=True);B={k:v[I]for k,v in B.items()};FF=inv.reshape(-1,3);setmesh(w,'open_ribs_and_bone_limbs',B,FF)
 # Store actual eye-specific second UV channel on all meshes without extra image.
 if True:
  for m in w.j['meshes']:
   q=m['primitives'][0];A0=q['attributes'];uv=access(w.j,w.buf,A0['TEXCOORD_0']);u2=np.tile(np.array([(1785)/2048,(1990)/2048]),(len(uv),1))
   if m['name']=='open_ribs_and_bone_limbs':
    mask=(uv[:,0]*2048>1530)&(uv[:,0]*2048<1700)&(uv[:,1]*2048>=1942)&(uv[:,1]*2048<1982);u2[mask]=uv[mask]
   A0['TEXCOORD_1']=w.arr(u2,'VEC2')
  if emit:w.j['materials'][0]['emissiveTexture']={'index':0,'texCoord':1};w.j['materials'][0]['emissiveFactor']=[.55,.85,.95]
 im=Image.fromarray(pix);o=io.BytesIO();im.save(o,format='PNG',optimize=True);oldview=w.j['bufferViews'][w.j['images'][0]['bufferView']];offset=oldview['byteOffset'];capacity=oldview['byteLength'];payload=o.getvalue();assert len(payload)<=capacity;w.buf[offset:offset+capacity]=payload+bytes(capacity-len(payload));oldview['byteLength']=len(payload);w.save(out);tri=sum(w.j['accessors'][m['primitives'][0]['indices']]['count']//3 for m in w.j['meshes']);assert tri<=12000,tri
 top=np.array(d.p)[np.array(rows)];mid=top[nz//2,nx//2,1];ends=[float(top[0,nx//2,1]),float(top[-1,nx//2,1])];r={'input_git_blob':sha_git(raw),'output_git_blob':sha_git(out.read_bytes()),'output_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'triangles':tri,'saddle_reference_vertical_shift_m':float(marker['translation'][1]-1.914),'saddle_marker_unchanged':True,'seat_closed_manifold_edges':len(edge),'seat_boundary_edges':sum(v!=2 for v in edge.values()),'seat_faces':nf,'seat_face_range':[seat_begin,seat_end],'seat_center_y':float(mid),'seat_ends_y':ends,'seat_concavity_m':[float(v-mid)for v in ends],'seat_marker_height_above_mid_m':float(my-mid),'actual_skull_faces_cut':cut_count,'new_skull_cut_faces':len(addf),'recessed_eye_rows':eye_rows,'same_atlas_emissive_uv2_requested':emit,'eye_only_uv2_mask_embedded':True,'direct_godot_emission_safe':not emit,'note':'Two true carved skull apertures, source-colored bone rims and inset teal bowl. Closed concave seat shell fit to actual external cloth. Source rig/motion unchanged; passed cavalry untouched.'};rep.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--input',type=Path,default=ROOT/'previous/knight_mount.glb');p.add_argument('--output',type=Path,default=ROOT/'output/knight_mount.glb');p.add_argument('--report',type=Path,default=ROOT/'output/knight_seat_eye.json');p.add_argument('--experimental-gltf-emission',action='store_true',help='not compatible with Godot4.3 direct import; review only');a=p.parse_args();make(a.input,a.output,a.report,a.experimental_gltf_emission)
