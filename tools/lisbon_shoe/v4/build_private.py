import bpy,bmesh,math,json,pathlib,hashlib,os
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
SRC=pathlib.Path(os.environ["LISBON_SHOE_SOURCE"]).resolve(strict=True)
OUT=pathlib.Path(os.environ["LISBON_SHOE_OUTPUT"]).absolute()
PINS={'Female_Peasant_Arms.bin': 'b79abe12089d1894fa5349fbc29d2864f8c1e6f976665eb74edb328204872565', 'Female_Peasant_Arms.gltf': '7f2446a7bab93b882e4095a9583219de3f381962551e8a7d451c287d74a8987e', 'Female_Peasant_Body.bin': 'f1346372e81f9e906709b3adb84320c8f86f520efcbfa0292323fabecd2f4f22', 'Female_Peasant_Body.gltf': '9c4edd8d18a028ee721fbaa5431a42e6ae1b579ac3bd756604bf888b387d4529', 'Female_Peasant_Feet.bin': '0e1f7ac2f5a349dbeb3560c820f9b8588ab5c205fc2b0b70f852c153a19c6262', 'Female_Peasant_Feet.gltf': '1c8cfde62c44e578d10194f769a568dd40a7f0523d0d286661660141704715de', 'Female_Peasant_Legs.bin': '4a86e2896a6efec9c72828b0fd9a0c8d483495061c45ef1f3e434a6951823abb', 'Female_Peasant_Legs.gltf': '1369d75a8197e9e9fdbaf9491b276e7a31c08944377145ff5e497a7c1ac81ea3', 'T_Peasant_BaseColor.png': 'a43635628d95571cd62fd4db0cc3a6ea32778b2bc02f242dda224c89d07f1ade', 'T_Peasant_Normal.png': '7598fa7b63e46fd4dac29708bf5a81e05eb9a67280f7b13c61e28a9110eeb679', 'T_Peasant_ORM.png': 'e1932f5f91104afca89c501416a5fec09069b8552734237fc09045fabc4ca9b4'}
assert not OUT.exists() and not OUT.is_symlink(), "fresh output required"
assert not OUT.is_relative_to(SRC) and OUT.parent.resolve(strict=True)==OUT.parent, "output must be separate canonical existing parent"
for name,expected in PINS.items():
 p=SRC/name; assert p.is_file() and not p.is_symlink() and hashlib.sha256(p.read_bytes()).hexdigest()==expected, name
OUT.mkdir()
bpy.ops.wm.read_factory_settings(use_empty=True)
ref={}; rig={}
for role in ['Feet','Legs','Body','Arms']:
 before=set(bpy.context.scene.objects);bpy.ops.import_scene.gltf(filepath=str(SRC/f'Female_Peasant_{role}.gltf'))
 new=set(bpy.context.scene.objects)-before
 ref[role]=next(o for o in new if o.type=='MESH' and o.name.startswith('Female_Peasant_'+role));rig[role]=next(o for o in new if o.type=='ARMATURE')
 rig[role].animation_data_clear();rig[role].data.pose_position='REST'
bpy.context.view_layer.update()
feet=ref['Feet']; ar=rig['Feet'];assert len(ar.data.bones)==65
# Weld only virtual adjacency, original source stays untouched.
pos=[feet.matrix_world@v.co for v in feet.data.vertices]; key=lambda p:tuple(round(x,5) for x in p)
clusters={}
for i,p in enumerate(pos):clusters.setdefault(key(p),[]).append(i)
adj=[set() for p in pos]
for ids in clusters.values():
 for i in ids:adj[i].update(ids)
for e in feet.data.edges:
 a,b=e.vertices;adj[a].add(b);adj[b].add(a)
seen=set();comps=[]
for i in range(len(pos)):
 if i in seen:continue
 st=[i];seen.add(i);c=[]
 while st:
  a=st.pop();c.append(a)
  for b in adj[a]:
   if b not in seen:seen.add(b);st.append(b)
 comps.append(c)
print('COMPONENTS',[(len(c),max(pos[i].z for i in c)) for c in comps])
lo=set(i for c in comps if max(pos[i].z for i in c)<.2 for i in c);assert len(lo)>100
def wg(o,i):return {o.vertex_groups[g.group].name:g.weight for g in o.data.vertices[i].groups}
def interp(o):
 pp=[o.matrix_world@v.co for v in o.data.vertices];o.data.calc_loop_triangles();ff=[tuple(t.vertices) for t in o.data.loop_triangles];bv=BVHTree.FromPolygons(pp,ff,all_triangles=True)
 def calc(p):
  q,n,i,_=bv.find_nearest(p); ids=ff[i]; a,b,c=[pp[k] for k in ids];u=b-a;v=c-a;r=q-a;den=u.dot(u)*v.dot(v)-u.dot(v)**2
  if abs(den)<1e-14:w=[1,0,0]
  else:
   x=(v.dot(v)*r.dot(u)-u.dot(v)*r.dot(v))/den;y=(u.dot(u)*r.dot(v)-u.dot(v)*r.dot(u))/den; w=np.maximum(0,[1-x-y,x,y]);w=w/sum(w)
  ww={}
  for k,f in zip(ids,w):
   for n,t in wg(o,k).items():ww[n]=ww.get(n,0)+float(f*t)
  return ww
 return calc,bv
fw,fb=interp(feet);lw,lb=interp(ref['Legs'])
def ankle_weight(p):
 side='l' if p.x>0 else 'r'
 # shared smooth collar-to-stocking weight profile; same original source joint names.
 f=max(0,min(1,(p.z-.055)/.105))
 return {'foot_'+side:1-f,'calf_'+side:f}
def blendw(a,b,t):
 return {k:(1-t)*a.get(k,0)+t*b.get(k,0) for k in set(a)|set(b)}
verts=[]; faces=[]; weights=[]; mids=[]; uvs=[]
# Rebuilt low-shoe shell: direct source-foot measured envelope and original nearest
# barycentric bone weights. Continuous outsole, leather turn seam, rounded broad toe.
Nshoe=64
for sign in [1,-1]:
 start=len(verts); cc=sign*.127
 rowsS=[(0.00,.0,-.003),(0.00,.0,.009),(.0,0,.014),(.003,.018,.018),(.006,.055,.026),(.025,.19,.054),(.055,.39,.074),(.082,.69,.098),(.11,1,.125),(.113,1,.131),(.115,1,.133)]
 for j,(unused,t,z) in enumerate(rowsS):
  for k in range(Nshoe):
   a=2*math.pi*k/Nshoe;c=math.cos(a);sn=math.sin(a)
   rx=.055+.005*max(0,-c)-.007*max(0,c)
   # source bounds c toe -.1675, heel +.1349, x ±.0579
   y0=-.016+.150*c; x0=cc+rx*sn
   x1=sign*.125+.052*sn;y1=.070+.052*c
   if j==0:x0=cc+(x0-cc)*.96;y0=-.016+(y0+.016)*.96
   if j==1 or j==2:x0=cc+(x0-cc)*1.025;y0=-.016+(y0+.016)*1.01
   p=Vector(((1-t)*x0+t*x1,(1-t)*y0+t*y1,z+max(0,c)*(.008 if j>=4 else .001)-max(0,-c)*(.012 if j>=5 else 0)))
   if j==10:p.x=sign*.125+(p.x-sign*.125)*.79;p.y=.070+(p.y-.070)*.79;p.z-=.004
   verts.append(p);weights.append(blendw(fw(p), ankle_weight(p), max(0,min(1,(j-5)/3))))
 for j in range(len(rowsS)-1):
  for k in range(Nshoe):
   f=[start+j*Nshoe+k,start+(j+1)*Nshoe+k,start+(j+1)*Nshoe+(k+1)%Nshoe,start+j*Nshoe+(k+1)%Nshoe];faces.extend([(f[0],f[1],f[2]),(f[0],f[2],f[3])]);mids.extend([1 if j<=2 else 0]*2)
   a=k/Nshoe;b=(k+1)/Nshoe;z=j/(len(rowsS)-1);y=(j+1)/(len(rowsS)-1);uvs.extend([[(a,z),(a,y),(b,y)],[(a,z),(b,y),(b,z)]])
 # Sole closes to center; no missing toe underside.
 ci=len(verts);p=Vector((cc,-.016,-.004));verts.append(p);weights.append(fw(p))
 for k in range(Nshoe):
  faces.append((ci,start+k,start+(k+1)%Nshoe));mids.append(1);uvs.append([(0.5,.5),(.5+.48*math.sin(2*math.pi*k/Nshoe),.5+.48*math.cos(2*math.pi*k/Nshoe)),(.5+.48*math.sin(2*math.pi*(k+1)/Nshoe),.5+.48*math.cos(2*math.pi*(k+1)/Nshoe))])
# Separate stocking covers the previous knee boot shaft, from wrapped ankle to enclosed knee join.
# Upper overlap intentionally under original trousers (not a visibility mask).
rows=[(.065,.024,.027,.077),(.085,.029,.031,.075),(.11,.038,.039,.070),(.13,.040,.041,.070),(.145,.043,.044,.069),(.19,.046,.051,.064),(.23,.048,.052,.065),(.27,.051,.052,.067),(.31,.054,.055,.069),(.35,.056,.059,.071),(.385,.055,.058,.072),(.415,.053,.055,.072),(.443,.051,.049,.072),(.463,.049,.046,.069),(.478,.048,.045,.066)]
N=32;stock_ranges=[]
for sign in [1,-1]:
 start=len(verts)
 for j,(z,rx,ry,cy) in enumerate(rows):
  for k in range(N):
   a=2*math.pi*k/N;center=.125 if z<=.145 else .125+.002*(z/.478);n=.0013*math.sin(5*a+13*z)+.0012*math.cos(7*a-22*z);p=Vector((sign*center+(rx+n)*math.sin(a),cy+(ry+n)*math.cos(a),z));verts.append(p)
   w=blendw(ankle_weight(p),fw(p),max(0,min(1,(z-.145)/.09)));blend=max(0,min(1,(z-.390)/.053))
   if blend:
    h=lw(p);w={i:(1-blend)*w.get(i,0)+blend*h.get(i,0) for i in set(w)|set(h)}
   weights.append(w)
 for j in range(len(rows)-1):
  for k in range(N):
   f=[start+j*N+k,start+(j+1)*N+k,start+(j+1)*N+(k+1)%N,start+j*N+(k+1)%N]
   faces.extend([(f[0],f[1],f[2]),(f[0],f[2],f[3])]);mids.extend([2,2]);a=k/N;b=(k+1)/N;z=j/(len(rows)-1);y=(j+1)/(len(rows)-1);uvs.extend([[(a,z),(a,y),(b,y)],[(a,z),(b,y),(b,z)]])
 stock_ranges.append((start,len(verts)))
# Material distinct leather/sole/wool. Original procedural maps, no external texture copies.
def mat(name,rgb,rough,kind):
 m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*rgb,1)
 ns=m.node_tree.nodes;ls=m.node_tree.links;bs=ns['Principled BSDF'];bs.inputs['Roughness'].default_value=rough
 N=768;Y,X=np.mgrid[0:N,0:N];U=X/N;V=Y/N;rng=np.random.default_rng(1517+kind);noise=rng.normal(0,1,(N,N))
 if kind==2:
  h=.006*np.sin(X*1.8)+.009*np.sin(Y*2.1)+.002*noise;seam=np.exp(-((U-.5)/.0025)**2);seam+=np.exp(-((U-.51)/.0014)**2)*(Y%10<4)*.5;wear=.04*np.sin(X/45+Y/160);f=1+wear+3*h-.14*seam
 else:
  h=.009*np.sin(X/1.8+np.sin(Y/6))+.005*np.cos(Y/2.3)+.002*noise;wear=.08*np.sin(X/50+Y/110)+.04*np.cos(Y/38+X/78);f=1+wear+2*h
  if kind==0:
   # Fine wet-worn leather colour and crease along the flex line, baked.
   crease=np.exp(-((V-.49+.045*np.cos(8*U))/.012)**2)
   h-=.008*crease;f-=.13*crease
   # Turnsole seam and collar seam follow actual closed perimeter UV.
   for line in (.315,.805):
    q=V-line-.002*np.sin(X/23)
    seam=np.exp(-(q/.0043)**2)
    stitch=np.exp(-((q-.007)/.0020)**2)*((X%16)>5)*((X%16)<12)
    h-=.010*seam;h+=.009*stitch;f-=.26*seam;f+=.22*stitch
   # Back seam (heel), visible fine leather join with narrow thread dashes.
   q=np.minimum(U,1-U);seam=np.exp(-(q/.0037)**2)
   stitch=np.exp(-((q-.007)/.0022)**2)*(Y%15<6)
   h-=.010*seam;h+=.010*stitch;f-=.22*seam;f+=.18*stitch
 arr=np.clip(f[:,:,None]*np.array(rgb)[None,None,:],0,1);dx=np.roll(h,-1,1)-np.roll(h,1,1);dy=np.roll(h,-1,0)-np.roll(h,1,0)
 normal=np.stack([-dx*4,-dy*4,np.ones_like(dx)],axis=-1);normal=normal/np.linalg.norm(normal,axis=-1,keepdims=True)*.5+.5
 def tx(n,a,srgb):
  im=bpy.data.images.new(n,width=N,height=N,alpha=True);im.colorspace_settings.name='sRGB' if srgb else 'Non-Color';pixels=np.ones((N,N,4),dtype=np.float32);pixels[:,:,:3]=a;im.pixels.foreach_set(pixels.ravel());im.pack();node=ns.new('ShaderNodeTexImage');node.image=im;return node
 ls.new(tx(name+' colour',arr,True).outputs['Color'],bs.inputs['Base Color'])
 nn=ns.new('ShaderNodeNormalMap');nn.inputs['Strength'].default_value=.55;ls.new(tx(name+' normal',normal,False).outputs['Color'],nn.inputs['Color']);ls.new(nn.outputs['Normal'],bs.inputs['Normal'])
 return m
mesh=bpy.data.meshes.new('CC0 derivative low shoe and full stocking');mesh.from_pydata(verts,[],faces);mesh.update();o=bpy.data.objects.new('Lisbon1517_closed_leather_pair_and_stockings',mesh);bpy.context.collection.objects.link(o)
for m in [mat('Soft vegetable-tanned brown leather',(.125,.066,.035),.79,0),mat('Hard dark outsole',(.10,.070,.045),.90,1),mat('Wool hose, natural warm grey',(.29,.255,.19),.95,2)]:mesh.materials.append(m)
uv=mesh.uv_layers.new(name='UVMap')
for p,mi,uvv in zip(mesh.polygons,mids,uvs):
 p.material_index=mi;p.use_smooth=True
 for i,u in zip(p.loop_indices,uvv):uv.data[i].uv=u
for b in ar.data.bones:o.vertex_groups.new(name=b.name)
for i,w in enumerate(weights):
 a=sorted([(v,k) for k,v in w.items() if v>1e-7],reverse=True)[:4];total=sum(v for v,k in a)
 for v,k in a:o.vertex_groups[k].add([i],v/total,'REPLACE')
mod=o.modifiers.new('Exact original foot module rig','ARMATURE');mod.object=ar;o.parent=ar
bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
# Original foot module not selected in preview, replacement functional slot, not skin masking.
feet.hide_render=True
# export candidate only; source reference scenes remain private.
bpy.ops.object.select_all(action='DESELECT');o.select_set(True);ar.select_set(True);bpy.context.view_layer.objects.active=ar
bpy.ops.export_scene.gltf(filepath=str(OUT/'lisbon_lowshoe_hose_HOLD.glb'),use_selection=True,export_format='GLB',export_animations=False)
bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'fit.blend'))
print('DONE',len(faces),len(verts),stock_ranges)
