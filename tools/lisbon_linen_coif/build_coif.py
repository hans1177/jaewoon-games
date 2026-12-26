import bpy,json,math,sys,argparse,hashlib
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
from pathlib import Path
# Exact-source Lisbon candidate, HOLD. Only launcher-staged hash-pinned inputs.
parser=argparse.ArgumentParser()
parser.add_argument('--geometry',type=Path,required=True)
parser.add_argument('--attachment',type=Path,required=True)
parser.add_argument('--output',type=Path,required=True)
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:])
D=args.output
if bpy.app.version != (4,3,2):
 raise RuntimeError('Exact tested Blender 4.3.2 required')
if not D.is_dir() or list(D.iterdir()):
 raise RuntimeError('Output must be an existing EMPTY isolated staging directory')
def pinned(path,expected):
 if not path.is_file() or path.is_symlink():
  raise RuntimeError('Expected regular staged input')
 raw=path.read_bytes()
 if hashlib.sha256(raw).hexdigest()!=expected:
  raise RuntimeError('Exact reference SHA mismatch; HOLD')
 return json.loads(raw)
data=pinned(args.geometry,'cf714a6da1d90593fb319b26064d4b4a3ee8cb74030460cab1f229481a6140b5')['geometry']
attach=pinned(args.attachment,'a0350b78a944ca39b985e725950d88ee63a7c7e298b52e0d5410ac15a1ded64c')
head=next(r for r in data if r['material']=='MI_Superhero_Female')
hv=[Vector(v) for v in head['verts']];hf=[tuple(reversed(t))for t in head['faces']]
b=BVHTree.FromPolygons(hv,hf,all_triangles=True)
c=Vector((.02594,.010,1.595))
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
N=44;R=15
def material(name,base):
 m=bpy.data.materials.new(name);m.diffuse_color=(*base,1);m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*base,1);p.inputs['Roughness'].default_value=.85
 return m
fabric=material('Undyed linen, woven plain',(.62,.54,.40));edge=material('Turned seam linen',(.55,.48,.36))
# Actual baked deterministic micro weave, no borrowed texture.
img=bpy.data.images.new('Linen diffuse original',width=512,height=512,alpha=False)
import numpy as np
x,y=np.meshgrid(np.arange(512),np.arange(512));rng=np.random.default_rng(1517)
weave=.027*np.sin(x*math.pi/2)*np.cos(y*math.pi/2)+.015*np.cos(x*math.pi)+.018*np.sin(y*math.pi/2)+rng.normal(0,.009,(512,512))
px=np.ones((512,512,4),dtype=np.float32)
for k,base in enumerate([.80,.75,.65]):px[:,:,k]=np.clip(base+weave,0,1)
img.pixels.foreach_set(px.reshape(-1));img.pack()
tex=fabric.node_tree.nodes.new('ShaderNodeTexImage');tex.image=img;fabric.node_tree.links.new(tex.outputs['Color'],fabric.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
normalimg=bpy.data.images.new('Original linen micro weave normal',width=512,height=512,alpha=False)
normalimg.colorspace_settings.name='Non-Color'
gx=np.roll(weave,-1,axis=1)-np.roll(weave,1,axis=1);gy=np.roll(weave,-1,axis=0)-np.roll(weave,1,axis=0)
n=np.stack([-gx*1.5,-gy*1.5,np.ones_like(gx)],axis=-1);n/=np.linalg.norm(n,axis=-1,keepdims=True)
px[:,:,:3]=n*.5+.5;normalimg.pixels.foreach_set(px.reshape(-1));normalimg.pack()
node=fabric.node_tree.nodes.new('ShaderNodeTexImage');node.image=normalimg
nm=fabric.node_tree.nodes.new('ShaderNodeNormalMap');nm.inputs['Strength'].default_value=.6
fabric.node_tree.links.new(node.outputs['Color'],nm.inputs['Color']);fabric.node_tree.links.new(nm.outputs['Normal'],fabric.node_tree.nodes.get('Principled BSDF').inputs['Normal'])

# Radius from actual head to authored fabric folded surface. Variable hem, nape drape.
def raw_point(a,t):
 front=max(0,math.cos(a));rear=max(0,-math.cos(a));side=abs(math.sin(a))
 end=math.radians(67+35*side**2+64*rear**2)
 theta=.015+(end-.015)*t
 d=Vector((math.sin(theta)*math.sin(a),-math.sin(theta)*math.cos(a),math.cos(theta)))
 hit,n,idx,dist=b.ray_cast(c,d,.25)
 if hit is None:raise ValueError((a,t,d))
 # lower rear cloth falls free over head, not vacuum-fitted. Fold varies around
 # circumference and intensifies toward hem; keep clearance always positive.
 fold=(.5+.5*math.sin(a*7+1.5*t+.65*math.sin(a*3)))**2
 wrinkle=(.5+.5*math.sin(a*18+4*t))*.0012
 slack=.009+.011*fold*t**1.25+wrinkle*t+.018*rear**2*t**4+.008*side*t**3
 return hit+d*slack
def point(a,t):
 step=2*math.pi/N
 q=raw_point(a,t)
 # Soften the angular ear-driven spikes by a local circular average, preserving fold rhythm.
 if t>.5:
  w=(t-.5)*.5
  q=q*(1-w)+(raw_point(a-step,t)+raw_point(a+step,t))*(w*.5)
 return q
vs=[];uv=[];fs=[];mats=[]
# pole with seam continuity using periodic rings
for j in range(R+1):
 for i in range(N+1):
  a=2*math.pi*i/N;t=j/R
  vs.append(point(a,t));uv.append((i/N,t))
for j in range(R):
 for i in range(N):
  q=j*(N+1)+i;fs.append((q,q+N+1,q+N+2,q+1));mats.append(0)
# small circular cap top closure as triangle fan
pole=max(vs[:N+1], key=lambda p:p.z).copy();pole.x=c.x;pole.y=c.y
ind=len(vs);vs.append(pole);uv.append((.5,0))
for i in range(N):fs.append((ind,i,i+1));mats.append(0)
# Double-turn edge hem; outer side band follows the authored drape itself, no head mask.
for j in range(2):
 for i in range(N+1):
  a=2*math.pi*i/N;t=1-.028*j;p=point(a,t)
  n=(p-c).normalized();p+=n*(.0022 if j==0 else .0032)
  vs.append(p);uv.append((i/N,j))
start=ind+1
for i in range(N):
 fs.append((start+i,start+N+1+i,start+N+2+i,start+i+1));mats.append(1)
# Add subtle folded nape sash tie from spun linen, short asymmetric tails, tucked.
# Paths are separate cloth ribbons with rounded cross folds, not rigid knots.
def ribbon(path,width,wiggle,mat):
 off=len(vs);steps=len(path);cols=7
 for i,p in enumerate(path):
  tangent=(path[min(i+1,steps-1)]-path[max(i-1,0)]).normalized()
  across=Vector((1,0,0));normal=tangent.cross(across).normalized()
  for j in range(cols):
   u=j/(cols-1);s=(u-.5)*width*(1-.35*i/(steps-1));v=p+across*s+normal*(wiggle*math.sin(u*math.pi*2+.35*i))
   vs.append(v);uv.append((u,i/(steps-1)))
 for i in range(steps-1):
  for j in range(cols-1):
   q=off+i*cols+j;fs.append((q,q+1,q+cols+1,q+cols));mats.append(mat)
# Rear centre underside tuck short tail; actual clearance verified later.

# Crossed woven nape tie: a soft gathered knot, with two tails leading out.
# Tails overlap physically at knot and taper to sewn ends.
ribbon([Vector((c.x+.019,.102,1.522)),Vector((c.x+.008,.112,1.516)),Vector((c.x-.020,.115,1.500)),Vector((c.x-.041,.108,1.490)),Vector((c.x-.052,.102,1.480))],.036,.003,0)
ribbon([Vector((c.x-.021,.102,1.522)),Vector((c.x-.009,.113,1.516)),Vector((c.x+.017,.115,1.507)),Vector((c.x+.041,.108,1.498)),Vector((c.x+.052,.103,1.490))],.032,.003,0)
# soft folded knot core with flattened ellipse, authored gather crease
K=12; L=7; startk=len(vs)
for i in range(L):
 u=i/(L-1);x=c.x+(u-.5)*.043
 r=(.008+.005*math.sin(u*math.pi))*(1+.16*math.sin(u*3*math.pi))
 for j in range(K+1):
  a=j*math.pi*2/K
  vs.append(Vector((x,.106+r*math.cos(a),1.516+.8*r*math.sin(a))));uv.append((u,j/K))
for i in range(L-1):
 for j in range(K):
  q=startk+i*(K+1)+j;fs.append((q,q+1,q+K+2,q+K+1));mats.append(0)
mesh=bpy.data.meshes.new('Lisbon linen scarf mesh');mesh.from_pydata(vs,[],fs);mesh.update()
o=bpy.data.objects.new('Lisbon linen scarf HOLD',mesh);bpy.context.collection.objects.link(o);o.data.materials.append(fabric);o.data.materials.append(edge)
u=mesh.uv_layers.new(name='Linen weave UV')
for p,m in zip(mesh.polygons,mats):
 p.use_smooth=True;p.material_index=m
 for k in p.loop_indices:u.data[k].uv=uv[mesh.loops[k].vertex_index]
# Recalculate outward orientation. Cloth two-sided material suitable thin linen.
bpy.context.view_layer.objects.active=o;o.select_set(True)
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
# Add actual slight thickness via solidify; no double-sided z-fighting at hem.
mod=o.modifiers.new('Cloth thickness 0.45mm','SOLIDIFY');mod.thickness=.00045;mod.offset=0
bpy.ops.object.modifier_apply(modifier=mod.name)
mesh.calc_loop_triangles();v=[v.co.copy() for v in mesh.vertices];f=[tuple(t.vertices)for t in mesh.loop_triangles]
import collections
# Solve exact source collision on vertex/triangle samples; preserve drape via bounded push.
def nearest(p):
 l,n,i,d=b.find_nearest(p);return (p-l).dot(n),n
for it in range(20):
 for i,p in enumerate(v):
  s,n=nearest(p)
  if s<.003:v[i]+=(.003-s)*n
 h=BVHTree.FromPolygons(v,f,all_triangles=True);pairs=b.overlap(h)
 if not pairs:break
 print('ITER',it,len(pairs))
 corr=collections.defaultdict(list)
 for k in sorted(set(j for _,j in pairs)):
  tri=f[k]
  for ia in range(7):
   for ib in range(7-ia):
    w=(ia/6,ib/6,1-(ia+ib)/6)
    p=sum((v[j]*t for j,t in zip(tri,w)),Vector());s,n=nearest(p)
    if s<.002:
     for j,t in zip(tri,w):
      if t>0:corr[j].append(n*(.002-s)*t/sum(x*x for x in w))
 for j,ds in corr.items():v[j]+=max(ds,key=lambda x:x.length)
for i,p in enumerate(v):mesh.vertices[i].co=p
mesh.update();h=BVHTree.FromPolygons(v,f,all_triangles=True)

clearance=min((p-b.find_nearest(p)[0]).dot(b.find_nearest(p)[1])for p in v)
pairs=len(b.overlap(h))
metrics={'vertices':len(v),'triangles':len(f),'head_intersection_pairs':pairs,'min_vertex_signed_clearance_m':clearance,'scope':'reference pose only; private HOLD'}
print('RESULT',json.dumps(metrics,sort_keys=True))
if len(v)!=1944 or len(f)!=3868 or pairs!=0 or not math.isfinite(clearance) or clearance<.0029:
 raise RuntimeError('Reference-pose geometry changed or intersected; HOLD')
(D/'reference_metrics.json').write_text(json.dumps(metrics,indent=2,sort_keys=True)+'\n')

bpy.ops.wm.save_as_mainfile(filepath=str(D/'coif_HOLD.blend'))
# Export in local exact Head attachment space, like prior hair test.
Rmat=Matrix(attach['head_reference_blender_transform'])
o.matrix_world=Rmat.inverted()
status=bpy.ops.export_scene.gltf(filepath=str(D/'lisbon_linen_coif_HOLD.glb'),export_format='GLB',use_selection=True,export_animations=False,export_draco_mesh_compression_enable=False)
if 'FINISHED' not in status:
 raise RuntimeError('GLB export failed; HOLD')
