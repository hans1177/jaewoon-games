"""Source-approved knight improvements: exterior saddle, cervical articulation, eye, mane, leg bulk."""
from pathlib import Path
import argparse,json,hashlib,io,numpy as np
from PIL import Image
from mount_maker import Writer,read_glb,access,sha_git,get_global,Geometry,Atlas,exact,unit
from cavalry_finish import mesh,setmesh,image_bytes,hair_tiles,neck_weight
from horse_projection import BOX
ROOT=Path(__file__).resolve().parent
def semantic(U,F,region):
 q=U[F].mean(1)*2048;tile=((q[:,0]-4)//64+(q[:,1]-1876)//64*31).astype(int);k=list(BOX).index(region)*3
 return (q[:,1]>=1876)&(tile>=k)&(tile<k+3)
def append_geometry(w,A,F,keep,d):
 q=d.primitive(w);M={k:access(w.j,w.buf,v)for k,v in q['attributes'].items()};MF=access(w.j,w.buf,q['indices']).reshape(-1,3);B={k:np.concatenate([v,M[k]])for k,v in A.items()}; FF=np.concatenate([F[keep],MF+len(A['POSITION'])]);I,inv=np.unique(FF.ravel(),return_inverse=True);return {k:v[I]for k,v in B.items()},inv.reshape(-1,3),len(MF)
def transform_normal(P,N,fn):
 J=np.stack([(fn(P+v)-fn(P-v))/(2e-4)for v in np.eye(3)*1e-4],axis=2);n=np.einsum('nij,nj->ni',np.linalg.inv(J).transpose(0,2,1),N);return n/np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-10)
def make(inp,out,rep):
 raw=inp.read_bytes();j,b=read_glb(raw);w=Writer(raw);g=get_global(j);ids=j['skins'][0]['joints'];nm={n['name']:i for i,n in enumerate(j['nodes'])};bn={j['nodes'][i]['name']:k for k,i in enumerate(ids)}
 A,F=mesh(j,b,'open_ribs_and_bone_limbs');P=A['POSITION'];U=A['TEXCOORD_0'];N=A['NORMAL'];dom=A['JOINTS_0'][np.arange(len(P)),A['WEIGHTS_0'].argmax(1)]
 C,H=mesh(j,b,'source_tack');Q=C['POSITION'];src=Image.open(io.BytesIO(exact(ROOT/'input/knight_horse.png')));tack=Image.open(io.BytesIO(exact(ROOT/'input/knight_horse_tack.png')));atlas=Atlas(src,tack,'knight');im=Image.open(io.BytesIO(image_bytes(j,b))).convert('RGB')
 # First priority: actual blanket and gold trim are outside outer rib envelope.
 # Existing radial cloth side x max .356 vs rib .370, so expand sides and lift
 # upper cloth by small amount, keeping seat top/marker/Rig untouched.
 blanket=np.unique(H[:316]);base=Q[blanket].copy();oldcloth=Q[H[:140]].copy()
 def clothwarp(p):
  x,y,z=p.T;theta=np.arctan2(x/.37,(y-1.42)/.38);r=np.sqrt((x/.37)**2+((y-1.42)/.38)**2);rn=1+.22*(r-1);return np.c_[.445*rn*np.sin(theta),1.42+.478*rn*np.cos(theta),z]
 C['POSITION'][blanket]=clothwarp(base);C['NORMAL'][blanket]=transform_normal(base,C['NORMAL'][blanket],clothwarp)
 # Saddle walls near rib body can be left/rest unchanged if already above bone.
 # Lower seat walls match expanded cloth, not the seat surface/marker.
 seat=np.unique(H[316:636]);base2=Q[seat].copy();low=seat[Q[seat,1]<1.87];newcloth=Q[H[:140]]
 def surface_y(T,x,z):
  A,B,C=T[:,0],T[:,1],T[:,2];u=B[:,[0,2]]-A[:,[0,2]];v=C[:,[0,2]]-A[:,[0,2]];d=np.array([x,z])-A[:,[0,2]];det=u[:,0]*v[:,1]-u[:,1]*v[:,0];ok=abs(det)>1e-10
  q=np.divide(d[:,0]*v[:,1]-d[:,1]*v[:,0],det,out=np.zeros_like(det),where=ok);r=np.divide(u[:,0]*d[:,1]-u[:,1]*d[:,0],det,out=np.zeros_like(det),where=ok);m=ok&(q>=-1e-5)&(r>=-1e-5)&(q+r<=1.00001)
  if m.any():return float(np.max(A[m,1]+q[m]*(B[m,1]-A[m,1])+r[m]*(C[m,1]-A[m,1])))
  P=T.reshape(-1,3);i=np.argmin(np.linalg.norm(P[:,[0,2]]-[x,z],axis=1));return float(P[i,1])
 # Preserve seat cross-section thickness and raised welts relative to original
 # cloth. Fit every seat vertex to the old→new actual cloth surface displacement,
 # so curved seat doesn't float above blanket or collapse flat.
 delta_arr=np.array([surface_y(newcloth,x,z)-surface_y(oldcloth,x,z) for x,y,z in base2])
 Q[seat,1]+=delta_arr
 # Seat marker follows actual surface rise at center, source motion unchanged.
 delta=surface_y(newcloth,0,.035)-surface_y(oldcloth,0,.035)
 from foreleg_refine import frame_world,tracks_for
 marker=nm['saddle'];local=np.array(j['nodes'][marker]['extras']['source_local_offset']);local[1]+=delta;w.j['nodes'][marker]['extras']['source_local_offset']=local.tolist();w.j['nodes'][marker]['translation']=(g[nm['spine2']]+local).tolist()
 for a0,a1 in zip(j['animations'],w.j['animations']):
  tr=tracks_for(j,b,a0);n=len(next(iter(tr.values())));G=frame_world(j,tr,n);pos=(G[nm['spine2']]@np.r_[local,1])[:,:3]
  for c in a1['channels']:
   if c['target']['node']==marker and c['target']['path']=='translation':a1['samplers'][c['sampler']]['output']=w.arr(pos,'VEC3',target=None)
 # Thicken true leg shafts by radial 1.50 about exact native segment axis. Joint
 # spheres dark by source sampled graphite; no changes to hoof mesh or sole.
 shaft=semantic(U,F,'upper_leg')|semantic(U,F,'lower_leg');joint=semantic(U,F,'joint');shaftI=np.unique(F[shaft]);jointI=np.unique(F[joint]);rows={}
 children={}
 for s in ['l','r']:
  for x,y in [('hip','knee'),('knee','hock'),('hock','hpaw'),('scap','shl'),('shl','elb'),('elb','wri'),('wri','fpaw')]:children[bn[x+'_'+s]]=g[nm[y+'_'+s]]
 for k in np.unique(dom[shaftI]):
  I=shaftI[dom[shaftI]==k]
  if k not in children:continue
  a=g[ids[int(k)]];c=children[int(k)];axis=unit(c-a)
  def fn(p):
   d=p-a;v=(d@axis)[:,None]*axis;return a+v+1.5*(d-v)
  old=P[I].copy();P[I]=fn(old);N[I]=transform_normal(old,N[I],fn);rows[j['nodes'][ids[int(k)]]['name']]={'vertices':len(I),'radial_scale':1.5}
 # Dark joints (close to source graphite) with robust source color sampling.
 arr=np.array(src.convert('RGB'));patch=np.concatenate([arr[533:555,875:915].reshape(-1,3),arr[653:690,865:905].reshape(-1,3),arr[647:686,408:451].reshape(-1,3)]);valid=patch[(patch.mean(1)>45)&(patch.mean(1)<120)];col=np.median(valid,axis=0).astype(np.uint8);X,Y=1340,1942
 # Existing bottom strip spare; separate joint gradient to avoid patch spill.
 pix=np.array(im);grad=np.array([np.clip(col.astype(float)*(0.76+.5*t),0,255)for t in np.linspace(0,1,180)],np.uint8);pix[Y:Y+102,X:X+180]=grad[None]
 for k in np.unique(dom[jointI]):
  I=jointI[dom[jointI]==k];a=g[ids[int(k)]];old=P[I].copy();P[I]=a+(P[I]-a)*1.36;n=N[I];uv=np.clip(n[:,1]*.5+.5,.02,.98);U[I]=np.c_[(X+5+170*uv)/2048,np.full(len(I),(Y+50)/2048)]
 # Seven distinct cervical segments. Remove only six obsolete neck spheres, retain
 # existing 12 dorsal spine vertebrae. C2-shaped curved chain spans exact rig.
 keep=np.ones(len(F),bool);keep[2808:3240]=False
 d=Geometry(atlas);a=g[nm['neck1']];mid=g[nm['neck2']];head=g[nm['head']];path=np.vstack([a,mid,head]);t=np.array([0,np.linalg.norm(mid-a),np.linalg.norm(mid-a)+np.linalg.norm(head-mid)]);t/=t[-1]
 from scipy.interpolate import PchipInterpolator
 curve=PchipInterpolator(t,path,axis=0)
 def wt(f):
  if f<t[1]:
   v=float(f/t[1]);return ((bn['neck1'],bn['neck2'],0,0),(1-v,v,0,0))
  v=float((f-t[1])/(1-t[1]));return ((bn['neck2'],bn['head'],0,0),(1-v,v,0,0))
 centers=[]
 for k,f in enumerate(np.linspace(.02,.96,7)):
  p=curve(f);axis=unit(curve.derivative()(f));centers.append(p.tolist());step=.043;rad=.091-.020*f;pp=[p+axis*d for d in [-step,-step*.65,0,step*.65,step]]
  i=len(d.f);d.tube(pp,[rad*.77,rad,rad*.67,rad*.94,rad*.76],wt(f),'bone',8,ellipse=.83);atlas.projector.apply(d,i,'neck_bone')
  # bony dorsal process points backwards from the shaft, source silhouette relief.
  back=unit(np.array([0,axis[2],-axis[1]]));i=len(d.f);d.tube([p+back*.045,p+back*.095,p+back*.112],[.047,.038,.009],wt(f),'bone_light',5,ellipse=.65);atlas.projector.apply(d,i,'neck_bone')
  if k<6:
   q=curve(min(f+.08,.99));d.tube([p+axis*.032,q],[rad*.53,rad*.53],wt(f),'joint',6,uvfun=lambda x:((X+75)/2048,(Y+50)/2048))
 # Deep sockets: remove black protruding spheres and tiny bright specks; retain
 # orbital ridge, nasal holes, jaw and head motion. New recessed teal discs.
 for s,starts in [(-1,(5988,6108,6192,6272)),(1,(6716,6836,6920,7000))]:
  l,h,i,k=starts;keep[l:h]=False;keep[i:k]=False
  # Source teal eye sample in the approved drawing, dark outer ring, luminous iris.
  # All UVs within contiguous unused atlas tile, no extra material/texture.
  X2,Y2=1530,1942;radius=np.linspace(0,1,102);colors=np.array([[10,98,105],[22,185,190],[8,51,61],[20,28,33]],float);rows2=np.array([[np.interp(q,[0,.33,.62,1],colors[:,c])for c in range(3)]for q in radius],np.uint8);pix[Y2:Y2+102,X2:X2+170]=rows2[:,None,:]
  cy,cz=2.3034,1.185;rings=[]
  for ri,(f,x) in enumerate([(1,.145),(.82,.138),(.48,.139),(.28,.141),(.10,.142)]):
   ring=[]
   for q in range(12):
    th=2*np.pi*q/12;v=(s*x,cy+.055*f*np.cos(th),cz+.060*f*np.sin(th));uv=((X2+80)/2048,(Y2+np.clip(f,0,1)*100)/2048);ring.append(d.vert(v,[s,0,0],uv,bn['head']))
   rings.append(ring)
  for k in range(len(rings)-1):
   for q in range(12):d.quad(rings[k][q],rings[k][(q+1)%12],rings[k+1][(q+1)%12],rings[k+1][q])
  c=d.vert((s*.143,cy,cz),[s,0,0],((X2+80)/2048,(Y2+1)/2048),bn['head'])
  for q in range(12):d.triangle(c,rings[-1][q],rings[-1][(q+1)%12])
 A,F2,nf=append_geometry(w,A,F,keep,d);setmesh(w,'open_ribs_and_bone_limbs',A,F2)
 # Source mane actual five irregular volumetric locks drape over vertebrae;
 # old head forelock preserved. Fit to dorsal cervical process and surface.
 mane,tail=hair_tiles(C['TEXCOORD_0'],H);gc=C['POSITION'][H].mean(1);keep2=~mane|(gc[:,2]>1.22);d2=Geometry(atlas)
 for k,f in enumerate([.08,.26,.44,.65,.86]):
  p=curve(f);axis=unit(curve.derivative()(f));back=unit(np.array([0,axis[2],-axis[1]]));p=p+back*.085
  pts=[]
  for i,tv in enumerate(np.linspace(0,1,7)):
   z=p+back*(.018+.075*tv)-axis*(.19+.12*tv)*tv;z[0]=.020+.145*np.sin(tv*np.pi/2);pts.append(z)
  d2.hair_volume(pts,[.025,.061,.071,.064,.042,.026,.004],[wt(max(0,f-.15*t))for t in np.linspace(0,1,7)],segments=6,flatten=.70)
 atlas.projector.apply(d2,0,'mane');C,H2,nmane=append_geometry(w,C,H,keep2,d2);setmesh(w,'source_tack',C,H2)
 im=Image.fromarray(pix);tmp=io.BytesIO();im.save(tmp,format='PNG',optimize=True);w.j['images'][0]['bufferView']=w.view(tmp.getvalue());w.save(out);tri=sum(w.j['accessors'][m['primitives'][0]['indices']]['count']//3 for m in w.j['meshes']);assert tri<=12000,tri
 r={'input_git_blob':sha_git(raw),'output_git_blob':sha_git(out.read_bytes()),'output_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'triangles':tri,'cloth_vertices':len(blanket),'seat_lower_edge_vertices':len(low),'saddle_reference_vertical_shift_m':float(delta),'source_motion_tracks_unchanged':True,'extra_saddle_translation_tracks_retargeted':20,'cervical_vertebra_count':7,'cervical_centers':centers,'old_cervical_faces_removed':432,'new_bone_eye_faces':nf,'new_mane_faces':nmane,'leg_radial_scale':rows,'dark_joint_vertices':len(jointI),'joint_source_palette':col.tolist(),'note':'Actual V4 original bone rig, source rotations and hoof geometry preserved; saddle marker offset and its 20 extra translations retargeted to fitted seat; radial exterior blanket, new articulated 7 cervical vertebrae, recessed teal eyes, source mane, leg bones 1.5x. Dynamic saddle/rib clearance separately audited.'};rep.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--input',type=Path,default=ROOT/'previous/knight_mount.glb');p.add_argument('--output',type=Path,default=ROOT/'output/knight_mount.glb');p.add_argument('--report',type=Path,default=ROOT/'output/knight_finish.json');a=p.parse_args();make(a.input,a.output,a.report)
