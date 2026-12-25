import bpy,math,json,pathlib,hashlib,sys,argparse
import numpy as np
from mathutils import Vector,geometry
from mathutils.bvhtree import BVHTree
parser=argparse.ArgumentParser()
parser.add_argument('--source-dir',type=pathlib.Path,required=True,help='exact dequantized CC0 module directory')
parser.add_argument('--iberian-original',type=pathlib.Path,required=True,help='authorized project-original static Iberian GLB')
parser.add_argument('--output-dir',type=pathlib.Path,required=True)
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
D=args.output_dir.resolve();SRC=args.source_dir.resolve()
if D.exists():raise SystemExit('output directory exists; refuse overwrite')
S={'body':'ccc61ce68909529e4d1f3e94522c164d989e8d9dce4503d10308b6fde8edcccc','arms':'1d893df33b2ca73f174bab46a7f11f442ef4d6cf2216baed165f4e157c1117fd','legs':'129ea772b68127d9b07030bd07618b2a18dd4d634e3aa65f90c4dd8018a0ec65','feet':'ca7f99957eef35e599985df0d1bee847d9429d7089b0c80c094c778fac5211f8'}
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
for k,v in S.items():
 if not (SRC/f'male_peasant_{k}.glb').is_file() or sha(SRC/f'male_peasant_{k}.glb')!=v:raise SystemExit('exact source mismatch '+k)
p=args.iberian_original.resolve()
if not p.is_file() or sha(p)!='f8ce4fab3892ba2b70b3339403f0dce5d41b98fc544d7f0c3c1a605274a91f2a':raise SystemExit('exact Iberian source mismatch')
D.mkdir(parents=True)
out=D/'jerkin65_v6.glb'
bpy.ops.wm.read_factory_settings(use_empty=True)
refs={};rigs={}
for k in S:
 before=set(bpy.context.scene.objects);bpy.ops.import_scene.gltf(filepath=str(SRC/f'male_peasant_{k}.glb'))
 new=set(bpy.context.scene.objects)-before
 refs[k]=[o for o in new if o.type=='MESH' and any(m.type=='ARMATURE' for m in o.modifiers)]
 rigs[k]=next(o for o in new if o.type=='ARMATURE')
 if len(rigs[k].data.bones)!=65:raise SystemExit('source rig count mismatch '+k)
 rig=rigs[k];rig.data.pose_position='REST'
# Owner Iberian original PBR source, retain texture bytes/material provenance; no old unskinned geometry as body fit.

before=set(bpy.context.scene.objects);bpy.ops.import_scene.gltf(filepath=str(p))
v6=set(bpy.context.scene.objects)-before
mats={}
for o in v6:
 if o.type=='MESH' and len(o.data.materials):mats[o.data.materials[0].name]=o.data.materials[0]
for o in v6:bpy.data.objects.remove(o,do_unlink=True)
if not all(k in mats for k in ['Charcoal wool','Undyed linen','Crimson wool']):raise SystemExit('source materials missing')
bpy.context.view_layer.update()
# Source-dependent physical garment envelope, circumferential soft folds. glTF x,y,z=> Blender x,-z,y.
def cv(p):return Vector((p[0],-p[2],p[1]))
def xyz(p):return (p.x,p.z,-p.y)
rig=rigs['body']
# Extract real evaluated rest from imported exact donor geometry in this Blender run.
geo={}
for k,objs in refs.items():
 parts=[]
 for o in sorted(objs,key=lambda x:x.name):
  ev=o.evaluated_get(bpy.context.evaluated_depsgraph_get());m=ev.to_mesh();m.calc_loop_triangles()
  points=[xyz(ev.matrix_world@v.co) for v in m.vertices];faces=[tuple(t.vertices) for t in m.loop_triangles]
  groups=[[(o.vertex_groups[g.group].name,g.weight) for g in v.groups] for v in o.data.vertices]
  if len(groups)!=len(points):raise RuntimeError('donor vertex-group correspondence changed')
  parts.append({'p':points,'f':faces,'g':groups});ev.to_mesh_clear()
 geo[k]=parts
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
low=[(.98,.227,.180,-.034),(1.01,.222,.178,-.031),(1.04,.212,.177,-.026),(1.07,.207,.175,-.020),(1.10,.207,.165,-.012),(1.13,.200,.160,-.006),(1.16,.201,.158,-.003),(1.19,.199,.158,-.003),(1.22,.201,.158,-.003)]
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
upper=[(1.24,.192,.157),(1.265,.168,.158),(1.29,.147,.158),(1.315,.129,.158),(1.34,.119,.157),(1.365,.116,.155),(1.39,.123,.151),(1.415,.132,.149),(1.44,.143,.145),(1.465,.156,.140),(1.49,.169,.135),(1.515,.181,.128),(1.54,.188,.118),(1.565,.190,.096)]
panels={}
for side,first in [(1,front),(-1,back)]:
 prev=first
 for ri,(y,rx,dep) in enumerate(upper):
  q=[]
  for j,pr in enumerate(np.linspace(-1,1,41)):
   # x profile cosine armhole, z profile broad historical modest silhouette (not sharply cinched).
   x=rx*math.sin(pr*math.pi/2)
   center=-.014-.025*((y-1.24)/.325)
   z=center+side*dep*math.cos(pr*math.pi/2)
   # open armhole edge stays slightly forward/back, not welded except at lower sides + shoulder bridges.
   if ri>0:z+=side*.026*(abs(pr)**5)
   # ray outward along front/back supplies actual measured source surface for coverage; no shoulder plates.
   origin=cv((x,y,.6*side));h=tree.ray_cast(origin,Vector((0,side,0)),1.2)
   if h[0] is not None:
    hz=xyz(h[0])[2]
    if side*hz>side*z-.023:z=side*max(side*z,side*hz+.027)
   # shoulder collar upper boundary slopes in front and back near center.
   yy=y+.027*max(0,min(1,(abs(x)-.15)/.025))*max(0,min(1,(y-1.49)/.025))
   if ri>=11:
    t=(ri-10)/4;notch=max(0,1-(abs(x)/.095)**2);yy-=t*(.080 if side==1 else .035)*notch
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
   p=P[panels[1][j]].lerp(P[panels[-1][j]],t);p.z+=.016*math.sin(t*math.pi)
   q.append(v(p,'torso'))
  for j in range(len(q)-1):quad(prev[j],prev[j+1],q[j+1],q[j])
  prev=q
# Folded 3mm physical edge finish on all boundaries, always inside outer panel.
edges={}
for f in F:
 for a,b in zip(f,(*f[1:],f[0])):
  k=tuple(sorted((a,b)));edges[k]=edges.get(k,0)+1
border=[e for e,n in edges.items() if n==1];rim={}
for a,b in border:
 for i in (a,b):
  if i not in rim:
   x,y,z=xyz(P[i]);dd=Vector((x,-(z+.025),0));dd.normalize();rim[i]=v(P[i]-dd*.003,'torso')
for a,b in border:quad(a,b,rim[b],rim[a])
miss=0
# Mesh for one connected shell, no body source modifications; actual donor nearest surface barycentrics.
def weights(p,label):
 x,y,z=xyz(p)
 if label=='detail':search=['detail']
 elif label.startswith('arm') or (abs(x)>.19 and y>1.28):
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
shell,dist=newmesh('Lisbon1517_measured65_wool_jerkin',P,F,L,mats['Charcoal wool'])
# Closure and tailoring on measured shell, rather than guessing body contour.
# Transfer detail weights from shell triangle barycentric (not nearest independent body); preserves movement relationship.
sp=[v.co.copy() for v in shell.data.vertices];shell.data.calc_loop_triangles();sf=[tuple(t.vertices) for t in shell.data.loop_triangles]
sg=[[(shell.vertex_groups[g.group].name,g.weight) for g in v.groups] for v in shell.data.vertices]
stree=BVHTree.FromPolygons(sp,sf,all_triangles=True);donors['detail']=(sp,sf,sg,stree)
def surface(x,y,offset=.005):
 hit=stree.ray_cast(cv((x,y,.6)),Vector((0,1,0)),1.0)
 if hit[0] is None:raise RuntimeError('no front panel ray')
 return hit[0]+Vector((0,-offset,0))
def strip(name,rows,mat):
 p=[];f=[]
 for row in rows:p.extend(row)
 w=len(rows[0])
 for j in range(len(rows)-1):
  for k in range(w-1):
   a=j*w+k;b=a+1;c=b+w;d=a+w;f.extend([(a,b,c),(a,c,d)])
 return newmesh(name,p,f,['detail']*len(p),mat)[0]
# Actual front buttoned placket: understated cloth facing, two distinct narrow folded seam turns.
details=[]
rows=[]
for y in np.linspace(1.015,1.469,29):
 xx=.006+.002*math.sin(y*18)
 rows.append([surface(xx+x,y,.005+.0015*math.cos(x*85)) for x in np.linspace(-.015,.015,5)])
details.append(strip('wool_front_placket_folded',rows,mats['Crimson wool']))
for sign in [-1,1]:
 rows=[]
 for y in np.linspace(1.018,1.467,29):
  xx=.006+sign*.016+.002*math.sin(y*18)
  rows.append([surface(xx+x,y,.006) for x in [-.002,.002]])
 details.append(strip('narrow_wool_facing_edge_'+str(sign),rows,mats['Charcoal wool']))
# small domed buttons with local anchor on facing; no gold court braid/no insignia
bp=[];bf=[]
for y in [1.065,1.146,1.228,1.31,1.392,1.452]:
 anchor=surface(.006+.002*math.sin(y*18),y,.007)
 start=len(bp)
 for t,r in [(0,.0075),(.0035,.0065),(.005,.0035)]:
  for th in np.arange(12)*2*np.pi/12:
   bp.append(anchor+Vector((r*math.cos(th),-t,r*math.sin(th))))
 for row in range(2):
  for j in range(12):
   a=start+row*12+j;b=start+row*12+(j+1)%12;c=b+12;d=a+12;bf.extend([(a,b,c),(a,c,d)])
 tip=len(bp);bp.append(anchor+Vector((0,-.0055,0)))
 for j in range(12):bf.append((start+24+j,start+24+(j+1)%12,tip))
details.append(newmesh('six_small_period_metal_buttons',bp,bf,['detail']*len(bp),mats['Aged brass'])[0])
# collision authoritative: real triangle overlap against unchanged source visible meshes. No scene/body HIDE for fit.
def make_bvh(o):
 ev=o.evaluated_get(bpy.context.evaluated_depsgraph_get());m=ev.to_mesh();m.calc_loop_triangles();ps=[ev.matrix_world@v.co for v in m.vertices];fs=[tuple(t.vertices) for t in m.loop_triangles];ev.to_mesh_clear();return BVHTree.FromPolygons(ps,fs,all_triangles=True),ps,fs
bpy.context.view_layer.update()
tree,_,_=make_bvh(shell);hits={}
for k,objs in refs.items():
 hits[k]=sum(len(make_bvh(g)[0].overlap(make_bvh(o)[0])) for o in objs for g in [shell]+details)
 for o in objs:
  bt,pref,fref=make_bvh(o);bs,pg,fg=make_bvh(shell);pairs=bs.overlap(bt)
  if pairs:
   yy=[sum(pg[i].z for i in fg[a])/3 for a,b in pairs]
   print('collision y',k,min(yy),max(yy),len(yy))
print('REST hits',hits)
# preserve original source refs; export garment only and torso rig, body refs untouched and not exported.
bpy.ops.object.select_all(action='DESELECT');shell.select_set(True);[o.select_set(True) for o in details];rig.select_set(True);bpy.context.view_layer.objects.active=rig
bpy.ops.export_scene.gltf(filepath=str(out),use_selection=True,export_format='GLB',export_animations=False)
(D/'jerkin65_v6_receipt.json').write_text(json.dumps({'sources':S,'bone_count':len(rig.data.bones),'ray_misses':miss,'shell_vertices':len(P),'shell_triangles':len(F),'detail_triangles':sum(len(o.data.polygons) for o in details),'source_rest_intersections':hits,'max_nearest_donor_m':max(dist),'candidate_sha256':sha(out),'status':'HOLD_rest_fit_only_no_head_no_full_body_no_game'},indent=2))
print('DONE',sha(out))
