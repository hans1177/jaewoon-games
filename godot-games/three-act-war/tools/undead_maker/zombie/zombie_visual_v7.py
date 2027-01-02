"""Source-specific V7 visual repair from byte-exact V6 (supervisor #20742).
No source rig, animation, or existing V6 file rewrite. A new GLB only.
"""
from zombie_maker import *
from scipy.ndimage import distance_transform_edt, binary_erosion
from scipy.spatial import cKDTree
R=Path(__file__).resolve().parent; P=R/'output'; oldfile=P/'zombie.glb'; raw=oldfile.read_bytes(); exactsha='123ff1d1f83d1e13820d8f311708bb6a9cb62e2bcf7c8f3e9e769b6a378b3691'
assert hashlib.sha256(raw).hexdigest()==exactsha
j,b=read_glb(raw); pr=j['meshes'][0]['primitives'][0]; att=pr['attributes']
v,n,uv,J,W=[access(j,b,att[x]) for x in ['POSITION','NORMAL','TEXCOORD_0','JOINTS_0','WEIGHTS_0']]; f=access(j,b,pr['indices']).reshape(-1,3)
class Tagged(Mesh):
 def __init__(self,a):super().__init__(a);self.tags=[]
 def tri(self,*v):super().tri(*v);self.tags.append(self.category)
base,bb=read_glb(source('human_m.glb'));a=ZAtlas();m0=Tagged(a);gp=global_pos(base);sk=base['skins'][0];B={base['nodes'][i]['name']:k for k,i in enumerate(sk['joints'])};pos={base['nodes'][i]['name']:gp[i] for i in sk['joints']}
skinbody(m0,base,bb,a,B,pos);face(m0,a,B);clothes(m0,a,B,pos);p0,n0,u0,j0,w0,f0,bad=m0.arrays();assert bad==0 and np.array_equal(f0,f) and np.array_equal(p0,v)
tags=np.array(m0.tags);assert len(tags)==len(f)
# Source semantic crops: use only the approved original local subject pixels,
# exclude neutral backdrop and high-lightness/skin cross-projection, then sample
# 3 source pixels inward from mask boundary. No redrawing or generated texture.
stats={}
patches=[
 ('hair_lock',(1185,34,1272,92),'hair'),
 ('cloth_f',(169,422,436,730),'cloth'),
 ('cloth_s',(690,435,827,726),'cloth'),
 ('cloth_r',(1107,430,1372,728),'cloth'),
 ('torso_r',(1153,191,1321,354),'torso'),
 ('boot_f',(153,783,248,974),'boot'),
 ('boot_s',(699,781,860,973),'boot'),
 ('boot_r',(1089,787,1182,972),'boot'),
 ('strap_real',(1188,233,1212,269),'leather'),
 ('sleeve_real',(395,220,448,335),'cloth'),
 ('rag_edge',(173,593,203,670),'cloth'),
 ('teal_f',(277,415,332,705),'teal'),
 ('teal_s',(682,439,714,695),'teal'),
]
for i,(key,box,kind) in enumerate(patches):
 x0,y0,x1,y1=box;rgb=a.art[y0:y1,x0:x1].copy();pix=rgb.astype(float);rr,gg,bl=pix.transpose(2,0,1);lum=pix.mean(2)
 # Art backdrop measured in the empty gaps for these exact rows.
 bg=np.median(a.art[y0:y1,552:620].astype(float),axis=1)
 d=np.linalg.norm(pix-bg[:,None,:],axis=2)
 if kind=='teal': valid=(d>22)&(gg>rr+3)&(bl>rr)&(lum<130)
 else:
  valid=(d>25)&(lum<125)&~((rr>120)&((rr-gg)>10)&((gg-bl)>6))&~((gg>rr+5)&(bl>rr+5))
  if kind=='torso':valid &=lum<92
  if kind=='hair':valid &=lum<99
 # Keep an actual 3px-eroded mask where possible; narrow source strips 1px fallback.
 inward=binary_erosion(valid,iterations=3,border_value=0);margin=3
 if inward.sum()<max(5,valid.size*.025):inward=binary_erosion(valid,iterations=1,border_value=0);margin=1
 if inward.sum()<5:inward=valid;margin=0
 assert inward.sum()>=5,key
 _,ix=distance_transform_edt(~inward,return_indices=True);rgb[~inward]=rgb[ix[0][~inward],ix[1][~inward]]
 X=i*156;Y=1850;a.img.paste(Image.fromarray(rgb).resize((148,148),Image.Resampling.BILINEAR),(X,Y));a.patches[key]=(X,Y,148,148)
 stats[key]={'source_crop':box,'eligible':int(valid.sum()),'interior_pixels':int(inward.sum()),'margin_px':margin,'excluded_or_edge_pixels':int((~inward).sum())}
# old groups that we replace entirely; old facing rear straps and opposite shoulder
# fabric removed separately by actual triangle coordinates, not arbitrary whole body.
cent=v[f].mean(1);remove=np.isin(tags,['hair','rag_layers'])
remove|=(tags=='straps')&(cent[:,2]<0)
remove|=(tags=='sleeves')&(cent[:,0]>0)
ret=f[~remove];rettags=tags[~remove];used=np.unique(ret)
# Correct existing source-projected regions (all existing geometry and weights stay).
uv2=uv.copy();old_atlas=np.asarray(ZAtlas().img)
new_atlas=np.asarray(a.img)
contam={}
def color_metric(uvs,img):
 px=np.clip((uvs*2048).astype(int),0,2047);c=img[px[:,1],px[:,0]].astype(float);lum=c.mean(1);return {'bright_neutral':int(((lum>119)&(np.ptp(c,axis=1)<18)).sum()),'bright_warm_or_skin':int(((lum>125)&(c[:,0]>c[:,2]+12)).sum()),'max_luma':float(lum.max()),'mean_luma':float(lum.mean())}
def mapgroup(ids,choose):
 if not len(ids):return
 p=v[ids];lo=p.min(0);hi=p.max(0);norm=n[ids]
 for q,i in enumerate(ids):
  view='s' if abs(norm[q,0])>abs(norm[q,2])*1.15 else ('f' if norm[q,2]>=0 else 'r')
  key=choose(view);ax=2 if view=='s' else 0;u=(v[i,ax]-lo[ax])/max(hi[ax]-lo[ax],1e-8);u=1-u if view=='r' else u
  y=(hi[1]-v[i,1])/max(hi[1]-lo[1],1e-8);uv2[i]=a.uv(key,.04+.92*u,.04+.92*y)
for group,fn in [('boots',lambda view:'boot_'+view),('pants',lambda view:'cloth_'+view),('teal_tabard',lambda view:'teal_s' if view=='s' else 'teal_f')]:
 ids=np.unique(ret[rettags==group]);# each side boot separately; keep exact original sole swatch
 ids=ids[uv[ids,0]<.75]
 before=color_metric(uv[ids],old_atlas)
 if group=='teal_tabard':mapgroup(ids,fn)
 else:
  for sg in [-1,1]:mapgroup(ids[v[ids,0]*sg>0],fn)
 contam[group]={'vertices':len(ids),'before':before,'after':color_metric(uv2[ids],new_atlas)}
ids=np.unique(ret[rettags=='torso']);ids=ids[(v[ids,2]<-.02)&(uv[ids,0]<.75)]
before=color_metric(uv[ids],old_atlas);mapgroup(ids,lambda s:'torso_r');contam['rear_torso']={'vertices':len(ids),'before':before,'after':color_metric(uv2[ids],new_atlas)}
# New geometry. Hair is curved tapered swept lenticular locks with different roots,
# zigzag ends and radial curved cap; shape follows existing front/profile/back source.
m=Tagged(a)
def lock(points,widths,depths,mat='hair_lock',segments=6):
 pp=np.asarray(points);rings=[]
 for k,p in enumerate(pp):
  t=unit(pp[min(k+1,len(pp)-1)]-pp[max(0,k-1)])
  rad=unit(np.array([p[0],.025,p[2]+.014]));side=unit(np.cross(t,rad));out=unit(np.cross(side,t))
  if np.dot(out,rad)<0:out=-out
  rr=[]
  ucenter=.20+.60*((pp[-1,0]*8.71+pp[-1,2]*5.13+pp[0,1]*9.17)%1)
  for q in range(segments):
   z=TAU*q/segments;nn=unit(math.cos(z)*side+math.sin(z)*out)
   rr.append(m.vert(p+math.cos(z)*widths[k]*side+math.sin(z)*depths[k]*out,nn,B['head'],uv=a.uv(mat,ucenter+.055*math.cos(z),.10+.80*k/(len(pp)-1))))
  rings.append(rr)
 for k in range(len(rings)-1):
  for q in range(segments):m.quad(rings[k][q],rings[k][(q+1)%segments],rings[k+1][(q+1)%segments],rings[k+1][q])
 for k in (0,-1):
  c=m.vert(pp[k],unit(pp[1]-pp[0])*(-1) if k==0 else unit(pp[-1]-pp[-2]),B['head'],'hair_dark')
  for q in range(segments):m.tri(c,rings[k][q],rings[k][(q+1)%segments])
m.mark('hair')
# compact rounded scalp cap, with scalloped slightly angular bottom hidden by outer locks
N=20;rr=[]
for y,rx,rz in [(1.644,.101,.082),(1.706,.116,.096),(1.77,.111,.103),(1.815,.083,.081),(1.845,.044,.052),(1.858,.008,.008)]:
 ring=[]
 for q in range(N):
  t=TAU*q/N;yy=y+(.011*math.sin(q*1.9) if y<1.66 else 0.)
  ring.append(m.vert((rx*math.cos(t),yy,-.02+rz*math.sin(t)),(math.cos(t),.17,math.sin(t)),B['head'],'hair_dark'))
 rr.append(ring)
for k in range(len(rr)-1):
 for q in range(N):m.quad(rr[k][q],rr[k][(q+1)%N],rr[k+1][(q+1)%N],rr[k+1][q])
for ki in [0,-1]:
 c=m.vert((0,1.644 if ki==0 else 1.858,-.02),(0,-1 if ki==0 else 1,0),B['head'],'hair_dark')
 for q in range(N):m.tri(c,rr[ki][q],rr[ki][(q+1)%N])
# rear locks have displaced endpoints, visibly curved silhouette and different lengths.
for i in range(15):
 t=math.pi+math.pi*i/14;tw=.28*math.sin(i*.9)+.15;end=1.545+.065*abs(math.cos(t))+.034*math.sin(i*2.2)
 p0=(.032+.028*math.cos(t-.5),1.86+.009*math.sin(i),-.018+.029*math.sin(t))
 pts=[p0,(.055+.060*math.cos(t+.10),1.824,-.020+.068*math.sin(t+.10)),(.123*math.cos(t+.12),1.763,-.027+.119*math.sin(t+.12)),(.147*math.cos(t+tw),1.667+.030*math.cos(i*1.2),-.025+.137*math.sin(t+tw)),(.144*math.cos(t+tw+.22),end,-.020+.123*math.sin(t+tw+.22))]
 lock(pts,[.012,.022,.026,.019,.0015],[.008,.014,.016,.013,.0012])
# broad crown swept toward the source left, asymmetrical off-center roots.
for i in range(11):
 t=i/10;x=.112*(2*t-1);shift=.028 if i<7 else -.012
 pts=[(.034+.011*math.sin(i),1.874+.010*math.sin((i+1)*.7),.001),(.030+x*.45,1.883+.014*math.sin(i*.7),.055),(x+shift,1.845-.018*abs(x)/.112+.009*math.sin(i),.096),(x*1.10-.012,1.822-.041*(abs(x)/.112)**1.4+.010*math.sin(i*.8),.124),(x*1.28-.020,1.810-.063*(abs(x)/.112)**1.5+.012*math.cos(i*.8),.123)]
 lock(pts,[.009,.023,.028,.018,.0014],[.006,.012,.015,.011,.001])
# lateral locks frame temples, sweep backward past ear, not straight curtain.
for sg in [-1,1]:
 for i in range(4):
  z=.076-.043*i;yy=1.58+.023*i+.012*math.sin(i*2)
  pts=[(sg*.065,1.838,.022),(sg*(.100+.006*i),1.805,z+.015),(sg*(.137+.005*i),1.740,z),(sg*(.136+.006*i),1.665-.009*i,z-.014),(sg*(.155-.003*i),yy,z-.039)]
  lock(pts,[.012,.024,.026,.018,.0017],[.007,.013,.016,.011,.0012])
# Source layered skirt, continuous closed circular upper edges with thick ragged
# lower edge and variable-length pointed hems. Upper anchor pelvis, lower blend
# per side to original thigh so dress follows exact existing action tracks.
m.mark('rag_layers')
for layer in range(3):
 outer=[];inner=[];N=24
 Y=.991-layer*.143
 for k,(t,rx,rz) in enumerate([(0,.173,.137),(.37,.202,.159),(.72,.234,.182),(1,.263,.202)]):
  oring=[];iring=[]
  for q in range(N):
   ang=TAU*q/N;sn=math.sin(ang);cs=math.cos(ang)
   # angled folds + deterministic alternating torn ends; central front/back hems
   # shortened to let the preserved teal tabard show in front and rear.
   depth=(.23+.035*layer)*t
   jag=(.060+.012*layer)*(.5+.5*math.sin(ang*7+layer*.71)) + (.067 if q%4==2 else -.016 if q%4==0 else 0)
   y=Y-depth+(.110*abs(sn)**8)*t + (jag-.055)*(t**3) + .028*math.sin(ang*2+layer*.7)*t
   rad=(1+.045*math.sin(ang*6+layer*.8)*t);x=rx*cs*rad;z=(rz-.070*abs(sn)**9)*sn*rad
   nn=unit((cs,.19*t,sn));th=.007
   # at waist retain pelvis weight; interpolate side thigh influence towards hem
   lw=t*.85*(.5+.5*cs);rw=t*.85*(.5-.5*cs);bs=(B['pelvis'],B['thigh_l'],B['thigh_r'],0);ws=(1-lw-rw,lw,rw,0)
   view='s' if abs(cs)>abs(sn)*1.15 else ('f' if sn>=0 else 'r');u=(.5+.48*(sn if view=='s' else cs*(-1 if view=='r' else 1)))
   mat='cloth_'+view;tex=a.uv(mat,u,.08+.82*t)
   if k==3:tex=a.uv(mat,u,.82)
   oring.append(m.vert((x,y,z),nn,(bs,ws),uv=tex));iring.append(m.vert((x-nn[0]*th,y-.001,z-nn[2]*th),-nn,(bs,ws),uv=a.uv('cloth_'+view,u,.15+.6*t)))
  outer.append(oring);inner.append(iring)
 for k in range(3):
  for q in range(N):
   z=(q+1)%N;m.quad(outer[k][q],outer[k][z],outer[k+1][z],outer[k+1][q]);m.quad(inner[k][z],inner[k][q],inner[k+1][q],inner[k+1][z])
 for k in [0,3]:
  for q in range(N):
   z=(q+1)%N;m.quad(outer[k][q],inner[k][q],inner[k][z],outer[k][z])
# Back straps follow actual existing torso ring surface (same upper spine weight).
m.mark('straps')
levels=np.array([[.955,.0,.148,.105],[1.055,.002,.151,.106],[1.18,.006,.165,.111],[1.30,.005,.192,.116],[1.40,.005,.211,.109],[1.47,.009,.133,.082]])
def torso_z(x,y):
 zz,rx,rz=[np.interp(y,levels[:,0],levels[:,k])for k in [1,2,3]]
 # interpolate actual 14-edge ellipse polygon, not fictitious smooth outer surface.
 angles=TAU*np.arange(14)/14;xs=rx*np.cos(angles);zs=zz+rz*np.sin(angles);vals=[]
 for i in range(14):
  k=(i+1)%14
  if min(xs[i],xs[k])<=x<=max(xs[i],xs[k]):
   h=(x-xs[i])/max(abs(xs[k]-xs[i]),1e-10)*np.sign(xs[k]-xs[i]);vals.append(zs[i]+h*(zs[k]-zs[i]))
 return min(vals) if vals else zz
gaps=[]
for sg in [-1,1]:
 oo=[];ii=[]
 for k in range(11):
  t=k/10;y=1.067+.385*t;x=sg*(-.123+.252*t);xr=.018;yr=.012*sg
  outer=[];inner=[]
  for d in [-1,1]:
   xx=x+d*xr;yy=y-d*yr;surface=torso_z(xx,yy);z=surface-.004-(.005 if sg==1 and .38<t<.62 else 0)
   gaps.append((surface-z)*1000)
   outer.append(m.vert((xx,yy,z),(0,0,-1),B['spine_03'],uv=a.uv('strap_real',.08+.84*(d+1)/2,.05+.9*t)));inner.append(m.vert((xx,yy,z+.005),(0,0,1),B['spine_03'],uv=a.uv('strap_real',.08+.84*(d+1)/2,.05+.9*t)))
  oo.append(outer);ii.append(inner)
 for k in range(10):
  m.quad(*oo[k],*oo[k+1][::-1]);m.quad(*ii[k][::-1],*ii[k+1])
  for d in range(2):m.quad(oo[k][d],ii[k][d],ii[k+1][d],oo[k+1][d])
 for k in [0,-1]:m.quad(oo[k][0],oo[k][1],ii[k][1],ii[k][0])
# Opposite shoulder only: a close ragged tube sleeve, with no floating extra panel.
m.mark('sleeves');A=pos['upperarm_l'];E=pos['lowerarm_l'];axis=unit(E-A);ref=unit(np.cross(axis,[0,0,1]));ref2=unit(np.cross(axis,ref));N=16
oo=[];ii=[]
for k,(t,radius) in enumerate([(-.021,.065),(.034,.079),(.106,.075),(.161,.061)]):
 out=[];inn=[]
 for q in range(N):
  t0=TAU*q/N;u=math.cos(t0)*ref+math.sin(t0)*ref2;length=t+(.039*math.sin(q*2.4) if k==3 else 0);p=A+axis*length+u*radius;bone=B['upperarm_l']
  tex=a.uv('cloth_f' if k<2 else 'sleeve_real',.05+.9*q/(N-1),.12+.82*k/3)
  out.append(m.vert(p,u,bone,uv=tex));inn.append(m.vert(p-u*.006,-u,bone,uv=tex))
 oo.append(out);ii.append(inn)
for k in range(3):
 for q in range(N):
  z=(q+1)%N;m.quad(oo[k][q],oo[k][z],oo[k+1][z],oo[k+1][q]);m.quad(ii[k][z],ii[k][q],ii[k+1][q],ii[k+1][z])
for k in [0,3]:
 for q in range(N):
  z=(q+1)%N;m.quad(oo[k][q],ii[k][q],ii[k][z],oo[k][z])
pv,nv,uvv,jv,wv,fv,bad=m.arrays();assert bad==0,(bad,m.groups)
# Keep exact old retained geometry/weights, compact only removed-group vertices.
mapping=np.zeros(len(v),np.uint32);mapping[used]=np.arange(len(used),dtype=np.uint32)
Vnew=np.r_[v[used],pv];# Anchor retained tabard top under actual belt. Only top 77mm blends in; lower torn silhouette stays.
tabtop=np.unique(ret[rettags=='teal_tabard']);tabtop=tabtop[v[tabtop,1]>.889];blend=np.clip((v[tabtop,1]-.889)/.077,0,1);Vnew[mapping[tabtop],2]-=np.sign(v[tabtop,2])*.040*blend;Nnew=np.r_[n[used],nv];UVnew=np.r_[uv2[used],uvv];Jnew=np.r_[J[used],jv];Wnew=np.r_[W[used],wv];Fnew=np.r_[mapping[ret],fv+len(used)]
alltags=np.r_[rettags,np.asarray(m.tags)];assert len(Fnew)==len(alltags) and len(Fnew)<=16000,(len(Fnew),m.groups)
# Morph target transfer retains exact V6 deltas on all retained vertices.
# For new skirt use old garment nearest 4 positions weighted by distance, then
# apply only the bounded local adjustment needed to maintain original floor at
# V6 shape anchor samples. This is a shape remap, not motion re-authoring.
exec(open(R/'audit_zombie_seams.py').read().split('f=access(j,b,pr')[0].replace("P=ROOT/'output';path=P/'zombie.glb';","P=ROOT/'output';path=P/'zombie.glb';"))
old_ids=np.unique(f[tags=='rag_layers']);newr=np.unique(Fnew[alltags=='rag_layers']);newr=newr[newr>=len(used)]
dist,nn=cKDTree(v[old_ids]).query(Vnew[newr],k=4);invd=1/np.maximum(dist,.006)**2;coeff=invd/invd.sum(1)[:,None]
death=next(a0 for a0 in j['animations']if a0['name']=='death');tr=tracks(death);dur=max(x[0][-1]for x in tr.values());D0=[access(j,b,t['POSITION'])for t in pr['targets']]
morphs=[]
for frac,dd in zip([.55,.65,.85],D0):
 D=np.zeros_like(Vnew);D[:len(used)]=dd[used];D[newr]=np.einsum('vi,vij->vj',coeff,dd[old_ids[nn]])
 G=poses(tr,dur*frac);M=G@ib;L=np.einsum('nv,nvij->nij',Wnew[newr],M[Jnew[newr],:3,:3]);rest=Vnew[newr]+D[newr]
 PP=np.einsum('nv,nvi->ni',Wnew[newr],np.einsum('nvij,nj->nvi',M[Jnew[newr]],np.c_[rest,np.ones(len(rest))]))[:,:3]
 # local new rag settlement lock: do not move source root or other parts
 dy=np.maximum(0.,.003-PP[:,1]);D[newr]+=np.linalg.solve(L,np.c_[np.zeros(len(dy)),dy,np.zeros(len(dy))][...,None])[...,0]
 morphs.append(D)
# Existing whole V6 binary prefix retained verbatim; new accessors reference revised mesh.
wr=Writer(j,b);newpr=wr.j['meshes'][0]['primitives'][0];newpr['attributes']={k:wr.arr(ar,typ,ct,34962,lim) for k,ar,typ,ct,lim in [('POSITION',Vnew,'VEC3',5126,True),('NORMAL',Nnew,'VEC3',5126,False),('TEXCOORD_0',UVnew,'VEC2',5126,False),('JOINTS_0',Jnew,'VEC4',5123,False),('WEIGHTS_0',Wnew,'VEC4',5126,False)]}
newpr['indices']=wr.arr(Fnew.ravel(),'SCALAR',5125,34963);newpr['targets']=[{'POSITION':wr.arr(dd,'VEC3',5126,34962,True)}for dd in morphs];wr.j['images'][0]['bufferView']=wr.view(a.bytes())
out=P/'zombie_v7.glb';wr.save(out);jr,br=read_glb(out.read_bytes());assert j['animations']==jr['animations'] and j['nodes']==jr['nodes'] and j['skins']==jr['skins'];assert b[:j['buffers'][0]['byteLength']]==br[:j['buffers'][0]['byteLength']]
# Limited real contact regression audit on all clips, at uniform frame samples.
# Compare actual exact V6 and new V7 skin+shape interpolation, no root changes.
pnew=jr['meshes'][0]['primitives'][0];report={}
def evalnew(G,wt):
 D=sum(z*dd for z,dd in zip(wt,morphs));M=G@ib;return np.einsum('nv,nvi->ni',Wnew,np.einsum('nvij,nj->nvi',M[Jnew],np.c_[Vnew+D,np.ones(len(Vnew))]))[:,:3]
meshnode=next(i for i,no in enumerate(j['nodes'])if no.get('mesh')==0)
def weightsat(tr,t):
 if (meshnode,'weights') not in tr:return np.zeros(3)
 xx,yy,_=tr[meshnode,'weights'];yy=yy.reshape(-1,3);return np.array([np.interp(t,xx,yy[:,i]) for i in range(3)])
for clip in j['animations']:
 track=tracks(clip);duration=max(x[0][-1]for x in track.values());rows=[]
 for t in np.linspace(0,duration,61):
  G=poses(track,float(t));wt=weightsat(track,float(t));D=sum(z*dd for z,dd in zip(wt,D0));M=G@ib;old=np.einsum('nv,nvi->ni',W,np.einsum('nvij,nj->nvi',M[J],np.c_[v+D,np.ones(len(v))]))[:,:3];new=evalnew(G,wt)
  rows.append({'t':float(t),'v6_min_mm':float(old[:,1].min()*1000),'v7_min_mm':float(new[:,1].min()*1000)})
 report[clip['name']]={'sample_count':len(rows),'v6_min_mm':min(x['v6_min_mm']for x in rows),'v7_min_mm':min(x['v7_min_mm']for x in rows),'worst_floor_change_mm':min(x['v7_min_mm']-x['v6_min_mm']for x in rows),'rows':rows}
receipt={'previous_sha256':exactsha,'previous_untouched':hashlib.sha256(oldfile.read_bytes()).hexdigest()==exactsha,'sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'git_blob':sha_git(out.read_bytes()),'triangle_count':len(Fnew),'source_face_body_unchanged':SOURCES,'removed_group_faces':{k:int((remove&(tags==k)).sum())for k in sorted(set(tags[remove]))},'new_group_faces':m.groups,'retained_vertex_count':len(used),'all_original_source_arm_positions_weights_exact':bool(np.array_equal(Vnew[:3634],v[:3634]) and np.array_equal(Wnew[:3634],W[:3634])),'rig_and_inverse_binds_exact':True,'all_v6_animation_objects_and_binary_arrays_exact':True,'morph_target_count':len(morphs),'tabard_belt_anchored_vertices':len(tabtop),'tabard_top_max_inward_mm':float(np.max(blend)*40),'back_strap_outer_surface_offset_mm':{'max':max(gaps),'min':min(gaps)},'source_mask_patches':stats,'projected_color_diagnostics':contam,'limited_contact_regression':report,'status':'REVIEW_ONLY_VISUAL_SUPERVISOR_PENDING'}
(P/'zombie_v7_receipt.json').write_text(json.dumps(receipt,indent=2));print({k:v for k,v in receipt.items() if k not in ['limited_contact_regression','source_mask_patches','projected_color_diagnostics']});print('floor', {k:{a:b for a,b in r.items()if a!='rows'}for k,r in report.items()});print('color',contam)
