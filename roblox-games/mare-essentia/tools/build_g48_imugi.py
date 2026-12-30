import bpy,math,sys
from pathlib import Path
from mathutils import Vector
out=Path(sys.argv[-1] if '--' in sys.argv else '/tmp/imugi')
out.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(n,c,r=.7):
 m=bpy.data.materials.new(n);m.diffuse_color=(*c,1);m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=r;return m
mats=[mat('Basalt scales',(.075,.105,.085)),mat('Moss green',(.21,.27,.081)),mat('Amber belly',(.51,.33,.13)),mat('Slate ridge',(.131,.17,.14)),mat('Amber eyes',(.92,.46,.037),.3),mat('Obsidian pupils',(.025,.017,.013))]
def center(t):return Vector((.68*math.sin(7*t),-2.8+6.7*t,.48+1.32*math.exp(-16*t)*math.exp(-((t-.085)/.15)**2)))
def mesh(n,v,f,mi):
 d=bpy.data.meshes.new(n);d.from_pydata(v,[],f);d.update()
 o=bpy.data.objects.new(n,d);bpy.context.collection.objects.link(o)
 for m in mats:d.materials.append(m)
 for p,i in zip(d.polygons,mi):p.material_index=i;p.use_smooth=True
 return o
N=57;S=16;v=[];fs=[];ms=[]
for i in range(N):
 t=i/(N-1);c=center(t);a=(center(t+.005)-center(t-.005)).normalized();u=a.cross(Vector((0,0,1))).normalized();w=u.cross(a)
 r=max(.018,(.36+.075*math.sin(math.pi*t))*(1-t**2.1));r*=1+.035*math.cos(i*math.pi)
 for k in range(S):
  h=math.tau*k/S;v.append(c+r*(math.cos(h)*u+.8*math.sin(h)*w))
for i in range(N-1):
 for k in range(S):
  h=math.tau*(k+.5)/S;x=i*S+k;y=i*S+(k+1)%S;fs.append((x,y,y+S,x+S));ms.append(2 if math.sin(h)<-.53 else (1 if (i+k)%5 in (0,1) else 0))
fs.extend([tuple(reversed(range(S))),tuple(range((N-1)*S,N*S))]);ms.extend([0,0])
body=mesh('Continuous patterned body',v,fs,ms); head=center(0)
parts=[]
def ell(n,d,scale,m):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=16,ring_count=8,location=head+Vector(d));o=bpy.context.object;o.name=n;o.scale=scale;o.data.materials.append(m)
 for p in o.data.polygons:p.use_smooth=True
 parts.append(o)
ell('Heavy angular brow',(0,-.22,.06),(.48,.55,.34),mats[0]);ell('Flattened muzzle',(0,-.57,-.08),(.36,.37,.19),mats[1]);ell('Lower jaw',(0,-.47,-.23),(.33,.44,.096),mats[2])
for x in (-1,1):
 ell('Amber eye',(x*.404,-.29,.15),(.09,.105,.082),mats[4]);ell('Pupil',(x*.463,-.316,.15),(.037,.046,.061),mats[5])
ridge=[];rf=[];rs=[]
for i in range(3,47,2):
 t=i/(N-1);c=center(t)+Vector((0,0,.29*(1-t))); k=len(ridge);r=.14*(1-t)+.035
 ridge+= [c+Vector((-r,0,0)),c+Vector((r,0,0)),c+Vector((0,.17,0)),c+Vector((0,.08,.20*(1-t)+.04))]
 rf +=[(k,k+1,k+3),(k+1,k+2,k+3),(k+2,k,k+3),(k,k+2,k+1)];rs += [3]*4
crest=mesh('Alternating shale dorsal plates',ridge,rf,rs)
bpy.ops.object.select_all(action='DESELECT');bpy.ops.object.armature_add();arm=bpy.context.object;arm.name='G48ImugiRig';bpy.ops.object.mode_set(mode='EDIT')
eb=arm.data.edit_bones;eb.remove(eb[0]);K=14
for i in range(K):
 b=eb.new(f'Serpent{i:02d}');b.head=center(i/K);b.tail=center((i+1)/K)
 if i:b.parent=eb[i-1];b.use_connect=True
bpy.ops.object.mode_set(mode='OBJECT')
for o in [body,crest,*parts]:
 o.parent=arm;m=o.modifiers.new('Skin','ARMATURE');m.object=arm;groups=[o.vertex_groups.new(name=f'Serpent{i:02d}') for i in range(K)]
 for v in o.data.vertices:
  k=max(0,min(K-1,((o.matrix_world@v.co).y+2.8)/6.7*K-.5)) if o in (body,crest) else 0
  i=int(k);f=k-i;groups[i].add([v.index],1-f,'REPLACE')
  if f:groups[i+1].add([v.index],f,'REPLACE')
for p in arm.pose.bones:p.rotation_mode='XYZ'
arm.animation_data_create()
for name,length in [('Idle',48),('Slither',48),('CoilStrike',36),('TailSweep',36),('HitReact',18),('Collapse',42)]:
 a=bpy.data.actions.new(name);arm.animation_data.action=a
 for q in range(0,length+1,3):
  t=q/length; phase=t*math.tau;pulse=math.sin(math.pi*t)**2
  for i,p in enumerate(arm.pose.bones):
   f=i/(K-1);z=x=0
   if name=='Idle':z=.024*(1+f)*math.sin(phase-i*.45)
   if name=='Slither':z=.13*math.sin(phase-i*.57)
   if name=='CoilStrike':x=-.23*math.sin(phase)*pulse*(1-f)**2;z=.19*pulse*math.sin(i*.53)
   if name=='TailSweep':z=.31*math.sin(phase-.38*i)*pulse*f
   if name=='HitReact':x=.17*pulse*(1-f);z=.13*pulse*math.cos(i*.4)
   if name=='Collapse':x=.40*t*(1-f)**2;z=.09*t*math.cos(i*.47)
   p.rotation_euler=(x,0,z);p.keyframe_insert(data_path='rotation_euler',frame=q+1,group=p.name)
 arm.animation_data.action=None;tr=arm.animation_data.nla_tracks.new();tr.name=name;tr.strips.new(name,1,a)
bpy.context.scene.frame_set(1)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=str(out/'boss_g48.glb'),export_format='GLB',export_animations=True,export_animation_mode='NLA_TRACKS')
