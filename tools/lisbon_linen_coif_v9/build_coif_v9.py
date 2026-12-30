import bpy, json, math, hashlib, collections, os
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from pathlib import Path
import numpy as np
D=Path.cwd(); S=D/'source'
EXPECTED={'head_f.glb':'d06a85f877818487ad2a96ea8d4a974d403ccac05210a35ad431d50dbda1b0f9','female_peasant_body.glb':'892ecb4092f55ffa32f14a894ee296be5d2766ecc1947b084a9c1b7dab4ec777','female_peasant_arms.glb':'de7f63503187104d5585588988ee4ff52a740668a5b8f3fc4296912a07a42ae5','shf_color_2k.webp':'1db4c0ba299a7b1a09e21a118282907c59d67dd332bbed7e724dc94a309777ea','shf_normal_2k.webp':'a2f51a4947cc5eb240d6a5a646bdfea7b8cbf8aa3c3e04d245aeb7889585a8ea','shf_rough_2k.webp':'28890403d2127bbc96e5e3ca981b517cf27a43b0509e71274cebfb31624e4687','hair2_color_2k.webp':'5e0f4771fd01f339f7bb0e2dbc6646da48b6422c96290506daa371d82568005d','hair2_normal_2k.webp':'8cc6ada7615e38d324fdd7d4b7b77f32362d20fbbcda36ca0948991116e950d6','eye_color_2k.webp':'8f1e98711be7112e320389729a30d578f33f51bbfb1e786044746105c4a4b65c','eye_normal_2k.webp':'c1815e5a16e1a1b7836556416b98ddc091f9a36b6b3058dd8cdc1e2c47a62508','peasant_color_2k.webp':'52e6cae7bdd796352e54cc75636d04b02d9c64a4c52a72137e2120d502e99eb8','peasant_normal_2k.webp':'10181f51da71dceccac053576f4c88859d4e1e72486493f3f9eee141c3458f65','peasant_orm_2k.webp':'4180ca769818c84b71679c09962cdb6cdc8c5e6d06c84b8dedd5b4f6b6de3801'}
assert bpy.app.version==(4,3,2)
for f,h in EXPECTED.items():
 assert hashlib.sha256((S/f).read_bytes()).hexdigest()==h,f
bpy.ops.wm.read_factory_settings(use_empty=True)
rigs={}; meshes={}
for f in ('head_f.glb','female_peasant_body.glb','female_peasant_arms.glb'):
 before=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(S/f))
 new=set(bpy.data.objects)-before
 rigs[f]=next(o for o in new if o.type=='ARMATURE')
 meshes[f]=[o for o in new if o.type=='MESH' and o.modifiers]
 for o in new:
  if o.type=='MESH' and not o.modifiers: bpy.data.objects.remove(o,do_unlink=True) # importer bone display helper, not skin
rig=rigs['head_f.glb']; pb=rig.pose.bones['Head']
assert len(rig.data.bones)==65
for rr in rigs.values():
 assert set(rr.data.bones.keys())==set(rig.data.bones.keys())
 if rr.animation_data:rr.animation_data_clear()
 for p in rr.pose.bones:p.matrix_basis=Matrix.Identity(4)
bpy.context.view_layer.update()
def meshdata(o):
 dg=bpy.context.evaluated_depsgraph_get();e=o.evaluated_get(dg);m=e.to_mesh();m.calc_loop_triangles()
 v=[e.matrix_world@a.co for a in m.vertices];f=[tuple(t.vertices) for t in m.loop_triangles];e.to_mesh_clear();return v,f
def tree(o):
 v,f=meshdata(o);return BVHTree.FromPolygons(v,f,all_triangles=True),v,f
head=next(o for o in meshes['head_f.glb'] if o.name.startswith('Superhero_Female'))
eye=next(o for o in meshes['head_f.glb'] if o.name.startswith('Eyes'));brow=next(o for o in meshes['head_f.glb'] if o.name.startswith('Eyebrows'))
b,hv,hf=tree(head); c=Vector((0,.012,1.65))
# Original linen texture maps; worn but clean, no lace or modern ornament.
linen=bpy.data.materials.new('Linen warm flax, original woven twill');linen.use_nodes=True
edge=bpy.data.materials.new('Doubled linen seam');edge.use_nodes=True
Ntex=512;Y,X=np.mgrid[0:Ntex,0:Ntex];rng=np.random.default_rng(1517)
micro=.020*np.sin(X*math.pi/2)*np.cos(Y*math.pi/2)+.012*np.sin(Y*math.pi/2)+.007*np.cos(X*math.pi)+.009*rng.normal(size=X.shape)
rear=np.exp(-((X-256)/102)**2);t=Y/511
# Subtle curved fabric creases, radiating toward the rear gather. Geometry remains certified V6.
crease=np.zeros_like(t,dtype=float)
for shift in (-64,-30,4,37,69):
 line=256+shift+(5+shift/20)*np.sin(t*math.pi*1.25)
 crease+=np.exp(-((X-line)/3.8)**2)*rear*t**1.7
height=micro-.11*crease
tone=.016*np.sin(X/19)+.013*np.sin(Y/32)+micro-.045*crease
arr=np.ones((Ntex,Ntex,4),np.float32)
for k,v in enumerate((.69,.61,.47)):arr[:,:,k]=np.clip(v+tone,0,1)
def make_img(name,px,noncolor=False):
 im=bpy.data.images.new(name,width=Ntex,height=Ntex,alpha=False);im.colorspace_settings.name='Non-Color' if noncolor else 'sRGB';im.pixels.foreach_set(px.reshape(-1));im.pack();return im
# Separate turned hem textile texture and visible restrained thread stitches.
edge_arr=arr.copy();edge_arr[:,:,:3]*=.93
mask=(abs(Y-(256+1.5*np.sin(X/32)))<2.5) & ((X%10)<5)
edge_arr[mask,:3]*=.73
edge_col=make_img('Folded linen hem with running stitch original',edge_arr)
# Narrow construction seam at UV join, with paired subtle linen top stitches.
edgex=np.minimum(X,511-X)
arr[edgex<2,:3]*=.92
offset=1.2*np.sin(Y/14)+.7*np.sin(Y/7.3)
mask=(edgex>=3.2+offset)&(edgex<=5.2+offset)&(((Y+1.6*np.sin(Y/13)+2.2*(X>256))%11)<4)
arr[mask,:3]*=.81
col=make_img('Flax original with sewn crown seam',arr)
gx=np.roll(height,-1,1)-np.roll(height,1,1);gy=np.roll(height,-1,0)-np.roll(height,1,0)
nm=np.stack([-gx*2,-gy*2,np.ones_like(gx)],-1);nm/=np.linalg.norm(nm,axis=-1,keepdims=True)
arr[:,:,:3]=nm*.5+.5; normal=make_img('Flax micro normal original',arr,True)
for mat,fac in ((linen,1),(edge,.91)):
 p=mat.node_tree.nodes.get('Principled BSDF');p.inputs['Roughness'].default_value=.88
 t=mat.node_tree.nodes.new('ShaderNodeTexImage');t.image=col if fac==1 else edge_col
 mat.node_tree.links.new(t.outputs['Color'],p.inputs['Base Color'])
 t=mat.node_tree.nodes.new('ShaderNodeTexImage');t.image=normal
 n=mat.node_tree.nodes.new('ShaderNodeNormalMap');n.inputs['Strength'].default_value=.60;mat.node_tree.links.new(t.outputs['Color'],n.inputs['Color']);mat.node_tree.links.new(n.outputs['Normal'],p.inputs['Normal'])
# Fit radial cloth to actual scalp, hem lifted off eyes and lowered modestly toward nape.
N=48;R=16
def raw(a,t):
 f=max(math.cos(a),0);rear=max(-math.cos(a),0);s=abs(math.sin(a))
 end=math.radians(60+24*s*s+60*rear**2)
 theta=.014+(end-.014)*t
 d=Vector((math.sin(theta)*math.sin(a),-math.sin(theta)*math.cos(a),math.cos(theta)))
 hit,n,idx,dist=b.ray_cast(c,d,.4)
 if hit is None: raise RuntimeError('missed scalp '+str((a,t)))
 # Small asymmetric folds, stronger rear gathering, smooth broad linen drape.
 ripple=(.5+.5*math.sin(a*7+1.4*t+.65*math.sin(3*a)))**2
 slack=.0062 + .0046*ripple*t + (.008*rear**2+.0025*s)*t**3 + .0013*math.sin(a*3+.3)*t*t + .0025*math.sin(a*5+3.1*t)**2*math.sin(math.pi*t)**2*(.35+.65*rear)
 return hit+d*slack
def surface(a,t):
 p=raw(a,t);step=math.pi*2/N
 # Soften ear protrusion, preserving front contour.
 if t>.42:
  w=.37*(t-.42)/.58;p=p*(1-w)+(raw(a-step,t)+raw(a+step,t))*(w/2)
 return p
vs=[];uv=[];fs=[];mats=[]
def add(v,u):vs.append(Vector(v));uv.append(u);return len(vs)-1
for j in range(R+1):
 for i in range(N+1):
  a=2*math.pi*i/N; t=j/R; add(surface(a,t),(i/N,t))
for j in range(R):
 for i in range(N):
  q=j*(N+1)+i;fs.append((q,q+N+1,q+N+2,q+1));mats.append(0)
pole=Vector((c.x,c.y,max(vs[k].z for k in range(N+1))+.0001));i0=add(pole,(.5,0))
for i in range(N):fs.append((i0,i,i+1));mats.append(0)
# Turned two-step rolled hem, larger visual cloth edge than rigid helmet rim.
start=len(vs)
for j in range(3):
 for i in range(N+1):
  a=math.tau*i/N;p=surface(a,1-(j/2)*.040); n=(p-c).normalized();p+=n*(.0005+.0014*math.sin(math.pi*j/2));add(p,(i/N,j/2))
for j in range(2):
 for i in range(N):
  q=start+j*(N+1)+i;fs.append((q,q+N+1,q+N+2,q+1));mats.append(1)
# soft nape knot, aligned to real rear-point rather than arbitrary floating coordinates.
rear=surface(math.pi,1);print('rear hem',list(rear));center=rear+Vector((0,.009,-.0008))
# low-profile knot fabric core
K=12;L=7;start=len(vs)
for j in range(L):
 u=j/(L-1);x=center.x+(u-.5)*.037;r=.0055+.005*math.sin(math.pi*u)
 for i in range(K+1):
  a=math.tau*i/K;add((x,center.y+r*math.cos(a),center.z+.7*r*math.sin(a)),(u,i/K))
for j in range(L-1):
 for i in range(K):
  q=start+j*(K+1)+i;fs.append((q,q+1,q+K+2,q+K+1));mats.append(0)
def ribbon(sign):
 start=len(vs);steps=8;cols=5
 for j in range(steps):
  t=j/(steps-1);x=center.x+sign*(.010+.029*t);y=center.y+.006*math.sin(math.pi*t)+.006*t;z=center.z-.018*t
  for i in range(cols):
   u=i/(cols-1);dx=(u-.5)*.022*(1-.4*t);add((x+dx,y+.0027*math.sin(u*math.tau+t),z+.006*sign*(u-.5)),(u,t))
 for j in range(steps-1):
  for i in range(cols-1):
   q=start+j*cols+i;fs.append((q,q+1,q+cols+1,q+cols));mats.append(0)
ribbon(-1);ribbon(1)
mesh=bpy.data.meshes.new('Fitted linen cap V9');mesh.from_pydata(vs,[],fs);mesh.update();o=bpy.data.objects.new('Lisbon fitted linen cap V9 - HOLD',mesh);bpy.context.collection.objects.link(o);o.data.materials.append(linen);o.data.materials.append(edge)
u=mesh.uv_layers.new(name='Original Linen UV')
for p,m in zip(mesh.polygons,mats):
 p.use_smooth=True;p.material_index=m
 for k in p.loop_indices:u.data[k].uv=uv[mesh.loops[k].vertex_index]
bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
mod=o.modifiers.new('Linen fabric thickness','SOLIDIFY');mod.thickness=.00048;mod.offset=0;bpy.ops.object.modifier_apply(modifier=mod.name)
mesh=o.data;mesh.calc_loop_triangles();v=[v.co.copy() for v in mesh.vertices];f=[tuple(t.vertices)for t in mesh.loop_triangles]
def near(p):
 q,n,i,d=b.find_nearest(p);return (p-q).dot(n),n
# Mandatory elimination of rest intersections, bounded offsets only.
for it in range(30):
 for k,p in enumerate(v):
  s,n=near(p)
  if s<.0022:v[k]+=(.0022-s)*n
 h=BVHTree.FromPolygons(v,f,all_triangles=True);pairs=b.overlap(h)
 if not pairs:break
 print('fit solve',it,len(pairs))
 corr=collections.defaultdict(list)
 for idx in sorted(set(y for x,y in pairs)):
  tri=f[idx]
  for ia in range(9):
   for ib in range(9-ia):
    w=(ia/8,ib/8,1-(ia+ib)/8)
    p=sum((v[k]*t for k,t in zip(tri,w)),Vector());s,n=near(p)
    if s<.002:
     for k,t in zip(tri,w):
      if t>0:corr[k].append(n*(.002-s)*t/sum(x*x for x in w))
 for k,ds in corr.items(): v[k]+=max(ds,key=lambda x:x.length)
for k,p in enumerate(v):mesh.vertices[k].co=p
mesh.update()
# rigid Head-bone parenting preserves original rig, no mask/hiding.
bpy.context.view_layer.update();world=o.matrix_world.copy();o.parent=rig;o.parent_type='BONE';o.parent_bone='Head';bpy.context.view_layer.update();o.matrix_world=world
# Source maps: recovered exact upstream texture mix, original assigned geometry retained.
def restore(o,role,tint=None,rough=False,orm=False):
 for mat in o.data.materials:
  mat.use_nodes=True;p=mat.node_tree.nodes.get('Principled BSDF')
  t=mat.node_tree.nodes.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(S/(role+'_color_2k.webp')),check_existing=True)
  if tint:
   mix=mat.node_tree.nodes.new('ShaderNodeMixRGB');mix.blend_type='MULTIPLY';mix.inputs[0].default_value=1;mix.inputs[2].default_value=tint;mat.node_tree.links.new(t.outputs['Color'],mix.inputs[1]);mat.node_tree.links.new(mix.outputs[0],p.inputs['Base Color'])
  else:mat.node_tree.links.new(t.outputs['Color'],p.inputs['Base Color'])
  a=mat.node_tree.nodes.new('ShaderNodeTexImage');a.image=bpy.data.images.load(str(S/(role+'_normal_2k.webp')),check_existing=True);a.image.colorspace_settings.name='Non-Color';n=mat.node_tree.nodes.new('ShaderNodeNormalMap');mat.node_tree.links.new(a.outputs['Color'],n.inputs['Color']);mat.node_tree.links.new(n.outputs[0],p.inputs['Normal'])
  if rough or orm:
   a=mat.node_tree.nodes.new('ShaderNodeTexImage');a.image=bpy.data.images.load(str(S/(role+('_rough' if rough else '_orm')+'_2k.webp')),check_existing=True);a.image.colorspace_settings.name='Non-Color';sep=mat.node_tree.nodes.new('ShaderNodeSeparateColor');mat.node_tree.links.new(a.outputs['Color'],sep.inputs[0]);mat.node_tree.links.new(sep.outputs['Green'],p.inputs['Roughness'])
restore(head,'shf',(.807,.578,.434,1),rough=True);restore(brow,'hair2',(.254,.102,.023,1));restore(eye,'eye')
for ff in ('female_peasant_body.glb','female_peasant_arms.glb'):
 for obj in meshes[ff]:restore(obj,'peasant',orm=True)
# Pose QA via exact source head bone rotations (+/-20 degrees), and body motion on existing clothed source.
def pose(yaw,pitch):
 for rr in rigs.values():
  p=rr.pose.bones['Head'];p.rotation_mode='XYZ';p.rotation_euler=(math.radians(pitch),math.radians(yaw),0)
 bpy.context.view_layer.update()
def inspect(yaw,pitch):
 pose(yaw,pitch);h,cv,cf=tree(o);hh,hv,hf=tree(head);e,ev,ef=tree(eye);bb,bv,bf=tree(brow)
 dist=np.array([hh.find_nearest(p)[3]*1000 for p in cv]);signed=min((p-hh.find_nearest(p)[0]).dot(hh.find_nearest(p)[1])for p in cv)
 # World direction anterior is local -Y; convert Head bone direction via actual pose-space orientation.
 rest=rig.data.bones['Head'].matrix_local;now=rig.pose.bones['Head'].matrix; delta=now@rest.inverted();front=delta.to_3x3()@Vector((0,-1,0))
 rays=sum(h.ray_cast(p,front,.16)[0] is not None for p in ev)
 body={obj.name:len(h.overlap(tree(obj)[0]))for ff in ('female_peasant_body.glb','female_peasant_arms.glb')for obj in meshes[ff]}
 return {'yaw':yaw,'pitch':pitch,'head_overlap':len(h.overlap(hh)),'eyes_overlap':len(h.overlap(e)),'brows_overlap':len(h.overlap(bb)),'eye_rays_blocked':rays,'eye_rays_total':len(ev),'min_signed_mm':round(signed*1000,4),'nearest_mm_quantiles':np.round(np.quantile(dist,[0,.25,.5,.75,.95,1]),3).tolist(),'body_overlap':body}
metrics=[inspect(y,p) for y,p in ((0,0),(-20,0),(20,0),(0,-12),(0,12),(-15,10),(15,-10))]
print('QA',json.dumps(metrics,indent=2));(D/'motion_metrics_v9.json').write_text(json.dumps({'scope':'Actual source Blender4.3.2 rig controlled head poses; NOT game gait/production','source_sha256':EXPECTED,'triangles':len(f),'vertices':len(v),'metrics':metrics},indent=2))
pose(0,0)
# private accessory GLB export in exact Bone world rest relative, source meshes untouched.
for obj in bpy.context.selected_objects:obj.select_set(False)
copy=o.copy();copy.data=o.data.copy();bpy.context.collection.objects.link(copy);actual=o.matrix_world.copy();copy.parent=None;copy.matrix_world=(rig.matrix_world@rig.data.bones['Head'].matrix_local).inverted()@actual
copy.select_set(True);bpy.context.view_layer.objects.active=copy
bpy.ops.export_scene.gltf(filepath=str(D/'lisbon_coif_v9_HOLD.glb'),use_selection=True,export_format='GLB',export_animations=False)
bpy.data.objects.remove(copy,do_unlink=True)
# render source PC close portrait, no nudity, no altered source geometry, no game claim.
scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.samples=32;scene.cycles.use_denoising=False;scene.render.resolution_x=720;scene.render.resolution_y=900;scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new('Studio');scene.world.use_nodes=True;scene.world.node_tree.nodes.get('Background').inputs[0].default_value=(.10,.13,.16,1);scene.world.node_tree.nodes.get('Background').inputs[1].default_value=.55
def point_at(obj,target):obj.rotation_euler=(Vector(target)-obj.location).to_track_quat('-Z','Y').to_euler()
def lamp(loc,energy,size,color):
 d=bpy.data.lights.new('softbox','AREA');d.energy=energy;d.shape='DISK';d.size=size;d.color=color;o=bpy.data.objects.new('softbox',d);scene.collection.objects.link(o);o.location=loc;point_at(o,(0,0,1.56))
lamp((-.9,-1.2,2.1),120,.95,(1,.86,.70));lamp((.8,-.4,1.75),50,.85,(.79,.89,1));lamp((.2,.9,2.1),100,.65,(1,.88,.73))
cam_data=bpy.data.cameras.new('Closeup');cam=bpy.data.objects.new('Closeup',cam_data);scene.collection.objects.link(cam);scene.camera=cam;cam_data.type='ORTHO';cam_data.ortho_scale=.53
scene.view_settings.view_transform='AgX'
for label,loc in [('front',(0,-1.5,1.60)),('three_quarter',(.85,-1.35,1.62)),('back',(.15,1.5,1.62))]:
 cam.location=loc;point_at(cam,(0,0,1.55));scene.render.filepath=str(D/('coif_v9_'+label+'.png'));bpy.ops.render.render(write_still=True)
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(D/'lisbon_coif_v9_HOLD.blend'))
