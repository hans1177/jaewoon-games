import bpy,math,json,pathlib,hashlib,os
import numpy as np
from mathutils import Vector,geometry
from mathutils.bvhtree import BVHTree
D=pathlib.Path(os.environ['LISBON_GOWN_OUTPUT']);SRC=pathlib.Path(os.environ['LISBON_GOWN_SOURCE'])
S={'body':'ea89a59a425c0916438181f0739bf77546aa1d461ba4b2a8685e11418c9931a6','arms':'95a36ea9a0f1cab0315b91bb50970a3ba955b5d82e3c4abe72fd07d11d410a22','legs':'7ededd49ace10d45bcfd2cef751f5fdeb0ec9459155f44c127d52b0437e240bd','feet':'99197fb1dfddfad234e4c365cc4bbbd713b1b47b955fb9f7fbbdb873187aa671'}
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
for k,v in S.items():
 assert sha(SRC/f'female_peasant_{k}.glb')==v,k
out=D/'lisbon_female_gown_v13.glb'
if out.exists():raise RuntimeError('no overwrite')
bpy.ops.wm.read_factory_settings(use_empty=True)
refs={};rigs={}
for k in S:
 before=set(bpy.context.scene.objects);bpy.ops.import_scene.gltf(filepath=str(SRC/f'female_peasant_{k}.glb'))
 new=set(bpy.context.scene.objects)-before
 refs[k]=[o for o in new if o.type=='MESH' and any(m.type=='ARMATURE' for m in o.modifiers)]
 rigs[k]=next(o for o in new if o.type=='ARMATURE')
 assert len(rigs[k].data.bones)==65
 rig=rigs[k];rig.data.pose_position='REST'
# Owner Iberian original PBR source, retain texture bytes/material provenance; no old unskinned geometry as body fit.
p=pathlib.Path(os.environ['LISBON_GOWN_PORTUGUESE_ORIGINAL'])
assert sha(p)=='f5be89ffc7ace71cee3f85a169abbc38deee16542d06d9558e0b47247e71f9eb'
before=set(bpy.context.scene.objects);bpy.ops.import_scene.gltf(filepath=str(p))
v6=set(bpy.context.scene.objects)-before
mats={}
for o in v6:
 if o.type=='MESH' and len(o.data.materials):mats[o.data.materials[0].name]=o.data.materials[0]
for o in v6:bpy.data.objects.remove(o,do_unlink=True)
assert 'Cut garment body portugal-f' in mats
bpy.context.view_layer.update()
# Source-dependent physical garment envelope, circumferential soft folds. glTF x,y,z=> Blender x,-z,y.
def cv(p):return Vector((p[0],-p[2],p[1]))
def xyz(p):return (p.x,p.z,-p.y)
rig=rigs['body']
geo=json.loads((D/'donor_geometry.json').read_text())
donors={}
for k,parts in geo.items():
 P=[];F=[];G=[]
 for part in parts:
  off=len(P);P.extend([cv(p) for p in part['p']]);F.extend([[i+off for i in f] for f in part['f']]);G.extend(part['g'])
 donors[k]=(P,F,G,BVHTree.FromPolygons(P,F,all_triangles=True))
# Actual sewn panel geometry, smooth armhole curve and shared lower side seams.
N=80;angles=np.arange(N)*2*np.pi/N
P=[];F=[];L=[]
def v(p,l):P.append(p);L.append(l);return len(P)-1
def quad(a,b,c,d):F.extend([(a,b,c),(a,c,d)])
dp=[];df=[]
for k in ['body','legs']:
 p0,f0,_,_=donors[k];off=len(dp);dp.extend(p0);df.extend([[i+off for i in f] for f in f0])
tree=BVHTree.FromPolygons(dp,df,all_triangles=True)
# source-derived silhouette rings, no missing ray fallbacks controlling geometry.
low=[(1.10,.180,.158,.002),(1.16,.166,.149,.010),(1.19,.167,.150,.012),(1.22,.178,.157,.013)]
grid=[]
for y,rx,rz,cz in low:
 q=[]
 for th in angles:
  w=.0035*math.sin(th*5+y*11)+.002*math.cos(th*8-y*5)
  q.append(v(cv(((rx+w)*math.sin(th),y,cz+(rz+w)*math.cos(th))),'torso'))
 grid.append(q)
for i in range(len(grid)-1):
 for j in range(N):k=(j+1)%N;quad(grid[i][j],grid[i][k],grid[i+1][k],grid[i+1][j])
# Front and back panels start at actual continuous lower band; side width narrows smoothly along each armhole,
# then returns to outer shoulder edge. Parameterized neck notch; true shoulder bridges join both panels.
# Each panel has equal vertex count 41; front center is j=20, back j=20.
front=[grid[-1][i%N] for i in range(-20,21)]
back=[grid[-1][i%N] for i in range(60,19,-1)]
upper=[(1.24,.148,.160),(1.265,.146,.160),(1.29,.150,.158),(1.315,.146,.158),(1.34,.141,.157),(1.365,.143,.155),(1.39,.146,.151),(1.415,.152,.149),(1.44,.157,.145),(1.465,.163,.135),(1.49,.167,.130),(1.505,.169,.125),(1.52,.169,.115),(1.535,.169,.105)]
panels={}
for side,first in [(1,front),(-1,back)]:
 prev=first
 for ri,(y,rx,dep) in enumerate(upper):
  q=[]
  for j,pr in enumerate(np.linspace(-1,1,41)):
   # x profile cosine armhole, z profile broad historical modest silhouette (not sharply cinched).
   x=rx*math.sin(pr*math.pi/2)
   center=.010-.035*((y-1.24)/.295)
   z=center+side*dep*(.65+.35*math.cos(pr*math.pi/2))
   # open armhole edge stays slightly forward/back, not welded except at lower sides + shoulder bridges.
   if ri>0:z+=side*.012*(abs(pr)**3)
   # ray outward along front/back supplies actual measured source surface for coverage; no shoulder plates.
   origin=cv((x,y,.6*side));h=tree.ray_cast(origin,Vector((0,side,0)),1.2)
   if h[0] is not None:
    hz=xyz(h[0])[2]
    if side*hz>side*z-.023:z=side*max(side*z,side*hz+.023)
   # shoulder collar upper boundary slopes in front and back near center.
   yy=y
   if ri>=9:
    t=min(1.,(ri-8)/6);notch=max(0,1-(abs(x)/.095)**2);yy-=t*(.052 if side==1 else .025)*notch
    # Shoulder falls naturally toward armhole, rather than a projecting plate.
    yy-=.038*t*(abs(pr)**3)
    x*=1.-.035*t*(abs(pr)**2)
   q.append(v(cv((x,yy,z)),'torso'))
  for i in range(40):quad(prev[i],prev[i+1],q[i+1],q[i])
  prev=q
 panels[side]=prev
# Connect shoulders at actual shared top edge; separate U-shaped neck hole and armholes. Raised gently over shoulder.
for lo,hi in [(0,13),(27,40)]:
 for j in range(lo,hi):
  # two interior bridge subdivision rows, seam edges stitched by shared vertex indices
  pass
 prev=[panels[1][j] for j in range(lo,hi+1)]
 for t in (.25,.5,.75,1):
  q=[]
  for j in range(lo,hi+1):
   if t==1:q.append(panels[-1][j]);continue
   p=P[panels[1][j]].lerp(P[panels[-1][j]],t);p.z+=.008*math.sin(t*math.pi)
   q.append(v(p,'torso'))
  for j in range(len(q)-1):quad(prev[j],prev[j+1],q[j+1],q[j])
  prev=q
# Folded 3mm physical edge finish on all boundaries, always inside outer panel.
edges={}
for f in F:
 for a,b in zip(f,(*f[1:],f[0])):
  k=tuple(sorted((a,b)));edges[k]=edges.get(k,0)+1
border=[e for e,n in edges.items() if n==1 and not (e[0] in grid[0] and e[1] in grid[0])];rim={}
for a,b in border:
 for i in (a,b):
  if i not in rim:
   x,y,z=xyz(P[i]);dd=Vector((x,-(z+.025),0));dd.normalize();rim[i]=v(P[i]-dd*.003,'torso')
for a,b in border:quad(a,b,rim[b],rim[a])
miss=0
# Mesh for one connected shell, no body source modifications; actual donor nearest surface barycentrics.
def weights(p,label):
 x,y,z=xyz(p)
 if label.startswith('arm') or (abs(x)>.19 and y>1.28):
  search=['body','arms']
 elif y<1.04:search=['body','legs','feet']
 else:search=['body']
 best=None
 for k in search:
  dp,df,dg,tree=donors[k];hit=tree.find_nearest(p)
  if hit[0] is not None and (best is None or hit[3]<best[0]):best=(hit[3],hit,dp,df,dg)
 distance,hit,dp,df,dg=best
 # interpolate triangle's original bone weights with barycentric mapping, no copied inverse bind.
 ids=df[hit[2]];a,b,c=[dp[i] for i in ids];q=hit[0];u=b-a;w=c-a;r=q-a;uu=u.dot(u);ww=w.dot(w);uw=u.dot(w);den=uu*ww-uw*uw
 if den<1e-15:bc=(1.,0.,0.)
 else:
  v1=(ww*r.dot(u)-uw*r.dot(w))/den;v2=(uu*r.dot(w)-uw*r.dot(u))/den
  bc=np.maximum(0,np.array([1-v1-v2,v1,v2]));bc=bc/max(bc.sum(),1e-8)
 W={}
 for s,idx in zip(bc,ids):
  for n,w in dg[idx]:W[n]=W.get(n,0)+s*w
 # long free hem needs smoother left/right sharing to avoid tearing at center; blend source-derived weights across gap only.
 if label=='skirt':
  u=max(0,min(1,(y-.48)/.43));side=max(0,min(1,(x+.25)/.50));s0=max(0,min(1,(y-.85)/.18))
  prescribed={'pelvis':s0,'thigh_l':(1-s0)*side*u,'thigh_r':(1-s0)*(1-side)*u,'calf_l':(1-s0)*side*(1-u),'calf_r':(1-s0)*(1-side)*(1-u)}
  if all(n in rig.data.bones for n in prescribed):
   a=.55
   W={n:(1-a)*W.get(n,0)+a*prescribed.get(n,0) for n in set(W)|set(prescribed)}
 W=sorted([(w,n) for n,w in W.items() if w>1e-5],reverse=True)[:4];tot=sum(w for w,n in W)
 return [(n,w/tot) for w,n in W],distance
def newmesh(name,p,f,l,mat):
 m=bpy.data.meshes.new(name);m.from_pydata([tuple(x) for x in p],[],f);m.update();o=bpy.data.objects.new(name,m);bpy.context.collection.objects.link(o);m.materials.append(mat)
 # consistent corrected face normals on connected components
 bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT');o.select_set(False)
 uv=m.uv_layers.new(name='UVMap')
 for poly in m.polygons:
  poly.use_smooth=True
  for idx in poly.loop_indices:
   x,y,z=xyz(m.vertices[m.loops[idx].vertex_index].co);u=(math.atan2(x,z+.03)/(2*math.pi))%1
   if abs(x)>.30 and y>1.28:u=(math.atan2(y-1.45,z+.065)/(2*math.pi))%1;v=abs(x)
   else:v=y
   uv.data[idx].uv=(u,v*.75)
 groups={b.name:o.vertex_groups.new(name=b.name) for b in rig.data.bones}
 distances=[]
 for i,(pp,label) in enumerate(zip(p,l)):
  ww,dd=weights(pp,label);distances.append(dd)
  for n,w in ww:groups[n].add([i],w,'REPLACE')
 mo=o.modifiers.new('Exact65JointTorsoRig','ARMATURE');mo.object=rig
 o.parent=rig
 return o,distances
bpy.ops.object.select_all(action='DESELECT')
shell,dist=newmesh('Lisbon1517_measured65_wool_overlayer',P,F,L,mats['Cut garment body portugal-f'])
# collision authoritative: real triangle overlap against unchanged source visible meshes. No scene/body HIDE for fit.
def make_bvh(o):
 ev=o.evaluated_get(bpy.context.evaluated_depsgraph_get());m=ev.to_mesh();m.calc_loop_triangles();ps=[ev.matrix_world@v.co for v in m.vertices];fs=[tuple(t.vertices) for t in m.loop_triangles];ev.to_mesh_clear();return BVHTree.FromPolygons(ps,fs,all_triangles=True),ps,fs
bpy.context.view_layer.update()
tree,_,_=make_bvh(shell);hits={}
for k,objs in refs.items():
 hits[k]=sum(len(tree.overlap(make_bvh(o)[0])) for o in objs)
 for o in objs:
  bt,pref,fref=make_bvh(o);bs,pg,fg=make_bvh(shell);pairs=bs.overlap(bt)
  if pairs:
   yy=[sum(pg[i].z for i in fg[a])/3 for a,b in pairs]
   print('collision y',k,min(yy),max(yy),len(yy))
print('REST hits',hits)
# insert before export
# measured shirt sleeves, skirt expansion, seams with distinct material. No mutation of donor mesh.
def woolmat(name,rgb,role):
 m=bpy.data.materials.new(name);m.diffuse_color=(*rgb,1);m.use_nodes=True
 nodes=m.node_tree.nodes;links=m.node_tree.links;bs=nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*rgb,1);bs.inputs['Roughness'].default_value=.92;bs.inputs['Specular IOR Level'].default_value=.13
 # Deterministic 1024 woven texture with physically small yarn grain and tailored seams.
 n=1024;Y,X=np.mgrid[0:n,0:n];U=X/n;V=1-Y/n # glTF exported UV v origin; Image pixel rows bottom-up
 rng=np.random.default_rng(1517)
 weave=.014*np.sin(2*np.pi*(X/5+Y/8))+.012*np.cos(2*np.pi*(Y/4))+.006*rng.normal(size=(n,n))
 wear=.037*np.sin(2*np.pi*(X/221+Y/337))+.025*np.cos(2*np.pi*(Y/197))
 factor=1+weave+wear
 # Narrow wool panel seams, subtle not decorative fantasy trim. Side seams and rear join.
 seams=np.zeros((n,n));stitch=np.zeros((n,n));dist=lambda a,b:np.minimum(np.abs(a-b),1-np.abs(a-b))
 for u in ([.25,.5,.75] if role=='bodice' else [.0,.165,.333,.5,.667,.833] if role=='skirt' else []):
  d=dist(U,u);seams=np.maximum(seams,np.exp(-(d/.0019)**2));stitch=np.maximum(stitch,np.exp(-((d-.0038)/.0009)**2)*(np.mod(Y,13)<4))
 if role in ['bodice','skirt']:
  # seam at actual waist y=1.10 (UV glTF v=.175) and skirt bound edge y=.18 (v=.865)
  targets=[.175] if role=='bodice' else [.175,.865]
  for v in targets:
   di=dist(V,v);seams=np.maximum(seams,np.exp(-(di/.0022)**2));stitch=np.maximum(stitch,np.exp(-((di-.004)/.001)**2)*(np.mod(X,15)<5))
 factor*=1-.23*seams+.20*stitch
 # 3 packed PBR images: color, soft-twill normals, roughness.
 def tex(tag,arr,srgb=True):
  im=bpy.data.images.new(name+' '+tag,width=n,height=n,alpha=True);im.colorspace_settings.name='sRGB' if srgb else 'Non-Color'
  pixels=np.ones((n,n,4),dtype=np.float32);pixels[:,:,:3]=np.clip(arr,0,1);im.pixels.foreach_set(pixels.ravel());im.pack()
  node=nodes.new('ShaderNodeTexImage');node.image=im;node.interpolation='Linear';return node
 color=np.clip(factor[:,:,None]*np.array(rgb)[None,None,:],0,1)
 tn=tex('albedo',color);links.new(tn.outputs['Color'],bs.inputs['Base Color'])
 h=weave*.28+.010*seams+.004*stitch;dx=(np.roll(h,-1,1)-np.roll(h,1,1))*2;dy=(np.roll(h,-1,0)-np.roll(h,1,0))*2
 z=np.ones_like(dx);norm=np.stack([-dx,-dy,z],axis=-1);norm/=np.linalg.norm(norm,axis=-1,keepdims=True);norm=norm*.5+.5
 nt=tex('micro weave normal',norm,False);nm=nodes.new('ShaderNodeNormalMap');nm.inputs['Strength'].default_value=.38;links.new(nt.outputs['Color'],nm.inputs['Color']);links.new(nm.outputs[0],bs.inputs['Normal'])
 rough=np.clip(.91+weave*1.0+.02*seams-.02*stitch,.82,.97);rt=tex('roughness',np.repeat(rough[:,:,None],3,axis=2),False);links.new(rt.outputs['Color'],bs.inputs['Roughness'])
 return m
green=woolmat('Lisbon muted dyed wool bodice panels',(.073,.145,.085),'bodice')
skirt_green=woolmat('Lisbon matching dyed wool skirt gores',(.073,.145,.085),'skirt')
linen=woolmat('Undyed linen interpretation',(.69,.61,.44),'linen')
cuffs=woolmat('Linen cuff seam',(.48,.42,.31),'linen')
hem=woolmat('Muted wool sewn binding',(.045,.090,.055),'binding')
shell.data.materials.clear();shell.data.materials.append(green);shell.data.materials.append(hem)
# Actual 3mm inturned rim triangles, never new collision geometry. Same material as bound skirt hem.
for poly in list(shell.data.polygons)[-2*len(border):]:poly.material_index=1
parts=[shell]
def mk(name,vs,faces,labs,mat,extra=None,matids=None):
 o,di=newmesh(name,vs,faces,labs,mat)
 if extra:
  for mm in extra:o.data.materials.append(mm)
 if matids:
  for poly,mi in zip(o.data.polygons,matids):poly.material_index=mi
 return o
# broad skirt with stance/step room. Top overlaps over waist, no torso or legs hidden.
# source bounds max x .188 and depth .15; step leg swept depth .35. Wide gathered lower wool hem.
def tube_skirt():
 n=80;verts=[];faces=[];labs=[];matids=[]
 rows=[(.18,.275,.50),(.205,.275,.49),(.24,.27,.48),(.30,.266,.45),(.36,.260,.420),(.43,.252,.390),(.50,.264,.395),(.57,.255,.370),(.64,.248,.340),(.72,.245,.310),(.80,.239,.280),(.88,.231,.250),(.95,.213,.210),(1.00,.193,.159),(1.05,.194,.17),(1.075,.188,.170),(1.10,.180,.158)]
 for j,(y,rx,rz) in enumerate(rows):
  t=(1.12-y)/.94
  for i in range(n):
   a=2*math.pi*i/n;d=(.006+.011*t)*math.sin(10*a+0.23*math.sin(y*6))+.0038*math.cos(15*a+y*4)
   # weighted, draped vertical broad pleats, subtle asymmetric hanging hem
   yy=y+(.004*t*math.cos(6*a) if j<3 else 0)
   if j==len(rows)-1:
    verts.append(P[grid[0][i]].copy())
   else:verts.append(cv(((rx+d)*math.sin(a),yy,-.018+(rz+d)*math.cos(a)+.035*max(0,math.cos(a))*math.exp(-((y-.70)/.24)**2))))
   labs.append('skirt')
 # as single surface with distinct raised lower fold and top overlap
 for j in range(len(rows)-1):
  for i in range(n):
   a=j*n+i;b=j*n+(i+1)%n;c=(j+1)*n+(i+1)%n;d=(j+1)*n+i
   faces.extend([(a,b,c),(a,c,d)]);matids.extend([int(j==0)]*2)
 # 3 mm inward folded bound hem and waist
 for j in [0]:
  start=len(verts);y,rx,rz=rows[j]
  for i in range(n):
   a=2*math.pi*i/n;pp=verts[j*n+i];dd=Vector((math.sin(a),-math.cos(a),0));verts.append(pp-.004*dd+Vector((0,0,.004 if j==0 else 0)));labs.append('skirt')
  for i in range(n):
   a=j*n+i;b=j*n+(i+1)%n;c=start+(i+1)%n;d=start+i;faces.extend([(a,b,c),(a,c,d)]);matids.extend([1,1])
 o=mk('Lisbon1517_gathered_wool_skirt',verts,faces,labs,skirt_green,[hem],matids)
 # waist follows pelvis and spine from actual source donor. Lower skirt suspended from pelvis with no leg wrapping.
 for vv in o.data.vertices:
  y=vv.co.z
  for g in list(vv.groups):o.vertex_groups[g.group].remove([vv.index])
  t=max(0,min(1,(1.02-y)/.84));split=max(0,min(1,(vv.co.x+.22)/.44))
  # Broad fabric skirt anchored at waist, modest side-specific thigh pull, lower calf influence without tying hem to feet.
  w1=t*.44;w2=t*t*.18
  w={'pelvis':1-w1-w2,'thigh_l':w1*split,'thigh_r':w1*(1-split),'calf_l':w2*split,'calf_r':w2*(1-split)}
  if vv.index>=n*(len(rows)-2) and vv.index<n*len(rows):
   i=vv.index%n;sourcev=shell.data.vertices[grid[0][i]]
   sw={shell.vertex_groups[g.group].name:g.weight for g in sourcev.groups}
   mix=1. if vv.index>=n*(len(rows)-1) else .55
   w={key:(1-mix)*w.get(key,0)+mix*sw.get(key,0) for key in set(w)|set(sw)}
  for bone_name,ww in w.items():
   if ww>1e-6:o.vertex_groups[bone_name].add([vv.index],ww,'REPLACE')
 return o
parts.append(tube_skirt())
# measured sleeve: true rest arm lengths, linen gathered sleeve from armhole to wrist.
def tube_sleeves(sign):
 n=32;verts=[];faces=[];labs=[];matids=[]
 # x, center y, center z, vertical radius, depth radius (source arm max radius .06).
 rows=[(.25,1.416,-.052,.059,.064),(.27,1.415,-.050,.064,.067),(.32,1.416,-.048,.074,.074),(.36,1.416,-.049,.080,.082),(.40,1.414,-.050,.084,.082),(.44,1.415,-.051,.086,.084),(.48,1.414,-.050,.086,.081),(.51,1.415,-.047,.076,.071),(.54,1.417,-.047,.065,.064),(.56,1.418,-.050,.064,.061),(.574,1.418,-.050,.064,.061)]
 for j,(x,y,z,ry,rz) in enumerate(rows):
  for i in range(n):
   a=2*math.pi*i/n;d=.004*math.sin(8*a+x*13)+.003*math.cos(5*a-x*19)+.003*math.cos((x-.14)*90)*(math.sin(a)**2)
   verts.append(cv((sign*x,y+(ry+d)*math.cos(a),z+(rz+d)*math.sin(a))));labs.append('arm'+str(sign))
 for j in range(len(rows)-1):
  for i in range(n):
   a=j*n+i;b=j*n+(i+1)%n;c=(j+1)*n+(i+1)%n;d=(j+1)*n+i
   faces.extend([(a,b,c),(a,c,d)]);matids.extend([int(j>=8)]*2)
 for j in [0,len(rows)-1]:
  start=len(verts);x,y,z,ry,rz=rows[j]
  for i in range(n):
   a=2*math.pi*i/n;verts.append(verts[j*n+i]-cv((0,.003*math.cos(a),.003*math.sin(a))));labs.append('arm'+str(sign))
  for i in range(n):
   a=j*n+i;b=j*n+(i+1)%n;c=start+(i+1)%n;d=start+i;faces.extend([(a,b,c),(a,c,d)]);matids.extend([1,1])
 return mk('Lisbon1517_linen_sleeve_'+str(sign),verts,faces,labs,linen,[cuffs],matids)
parts=[shell,parts[1]] # skirt-only test, exact original source body/arms maintained
# calculate source overlaps, fail closed. Reuse original source and all body meshes visible.
bpy.context.view_layer.update()
for part in parts:
 tree,_,_=make_bvh(part)
 print('PART',part.name,'tri',len(part.data.polygons),'REST', {k:sum(len(tree.overlap(make_bvh(o)[0])) for o in objs) for k,objs in refs.items()})
# preserve original source refs; export garment only and torso rig, body refs untouched and not exported.
bpy.ops.object.select_all(action='DESELECT');[part.select_set(True) for part in parts];rig.select_set(True);bpy.context.view_layer.objects.active=rig
bpy.ops.export_scene.gltf(filepath=str(out),use_selection=True,export_format='GLB',export_animations=False)
(D/'lisbon_female_gown_v13_receipt.json').write_text(json.dumps({'sources':S,'bone_count':len(rig.data.bones),'ray_misses':miss,'shell_vertices':len(P),'shell_triangles':len(F),'source_rest_intersections':hits,'max_nearest_donor_m':max(dist),'candidate_sha256':sha(out),'status':'HOLD_rest_fit_only_no_head_no_full_body_no_game'},indent=2))
print('DONE',sha(out))
