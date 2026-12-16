import bpy, math, sys
from mathutils import Vector
from pathlib import Path
out=Path(sys.argv[-1] if '--' in sys.argv else '/tmp/umibozu');out.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(n,c,rough=.67,emit=0):
 m=bpy.data.materials.new(n);m.diffuse_color=(*c,1);m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=rough;p.inputs['Emission Color'].default_value=(*c,1);p.inputs['Emission Strength'].default_value=emit;return m
dark=mat('Wet ocean shadow',(.026,.047,.063),.38); blue=mat('Petrol undertow',(.055,.13,.17));fog=mat('Pale sea mist ribbon',(.37,.52,.54));eyes=mat('Distant low amber glow',(.76,.49,.18),.28,.25)
bpy.ops.object.armature_add();arm=bpy.context.object;arm.name='H45 apparition';bpy.ops.object.mode_set(mode='EDIT')
eb=arm.data.edit_bones;eb.remove(eb[0])
def bone(n,h,t,p=None):
 b=eb.new(n);b.head=h;b.tail=t
 if p:b.parent=eb[p]
bone('Root',(0,0,0),(0,0,1));bone('Torso',(0,0,1),(0,0,3),'Root');bone('Head',(0,0,3),(0,0,5),'Torso')
for side,q in [('L',-1),('R',1)]:
 bone(side+'Shoulder',(q*.85,0,2.85),(q*1.9,0,2.35),'Torso')
 bone(side+'Wave',(q*1.9,0,2.35),(q*3.3,-.38,.7),side+'Shoulder')
for k in range(4):
 a=k*math.pi/2
 bone(f'Mist{k}',(0,0,.35),(math.cos(a)*2,math.sin(a)*2,.35),'Root')
bpy.ops.object.mode_set(mode='OBJECT')
def skin(o,b):
 o.parent=arm;mod=o.modifiers.new('Skin','ARMATURE');mod.object=arm
 vg=o.vertex_groups.new(name=b);vg.add(list(range(len(o.data.vertices))),1,'REPLACE')
def ell(n,p,scale,m,b):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=20,ring_count=12,location=p)
 o=bpy.context.object;o.name=n;o.scale=scale;o.data.materials.append(m)
 for a in o.data.polygons:a.use_smooth=True
 skin(o,b);return o
ell('Rounded silhouette, no mouth',(0,0,4.18),(1.32,1.07,1.39),dark,'Head')
ell('Watery shoulders',(0,.15,2.63),(1.43,.78,1.57),dark,'Torso')
ell('Fading core',(0,.04,1.25),(.98,.68,1.25),blue,'Torso')
for q,side in [(1,'R'),(-1,'L')]:
 ell('Small distant eye',(q*.38,-.989,4.16),(.081,.054,.099),eyes,'Head')
 o=ell('Upper water arm',(q*1.43,0,2.6),(.53,.52,1),blue,side+'Shoulder');o.rotation_euler[1]=q*.90
 o=ell('Falling wave arm',(q*2.53,-.17,1.60),(.42,.40,1.12),dark,side+'Wave');o.rotation_euler[1]=q*2.39
# Geometry-only stylized mist bands; actual particles/sea foam integration stays separate.
for k in range(4):
 v=[];f=[];a=k*math.pi/2
 for j in range(23):
  t=j/22;h=a+1.67*t;rad=.93+2.65*t
  for w in range(5):
   g=(w-2)/2;v.append((rad*math.cos(h),rad*math.sin(h),.19+.35*math.sin(math.pi*t)+.12*g*math.sin(math.pi*t)+.095*math.sin(t*9+k)))
 for j in range(22):
  for w in range(4):
   i=j*5+w;f.append((i,i+1,i+6,i+5))
 d=bpy.data.meshes.new('Mist');d.from_pydata(v,[],f);d.update();o=bpy.data.objects.new(f'Streaming mist {k}',d);bpy.context.collection.objects.link(o);d.materials.append(fog);skin(o,f'Mist{k}')
for p in arm.pose.bones:p.rotation_mode='XYZ'
arm.animation_data_create()
for name,length in [('Idle',48),('SurfaceRise',48),('TwinWave',48),('FogPulse',54),('GreatSwell',66),('Dissolve',42)]:
 ac=bpy.data.actions.new(name);arm.animation_data.action=ac
 for i in range(0,length+1,3):
  t=i/length;h=math.tau*t;power=math.sin(math.pi*t)**2
  for p in arm.pose.bones:
   n=p.name;rx=ry=rz=0.;p.location=(0,0,0);p.scale=(1,1,1)
   if n=='Root':
    p.location=(0,.09*math.sin(h),0)
    if name=='SurfaceRise':p.location=(0,-4.5*(1-min(1,(t/.65)**1.8)),0)
    if name=='Dissolve':p.location=(0,-4.6*t*t,0)
    if name=='GreatSwell':p.location=(0,.62*power,0)
   if n=='Torso':
    rx=.04*math.sin(h)
    if name=='GreatSwell':rx=-.31*math.sin(h)*power
   if n=='Head':rz=.085*math.sin(h) if name=='Idle' else .12*power*math.sin(h)
   if n.endswith(('Shoulder','Wave')):
    side=-1 if n.startswith('L') else 1
    if name=='TwinWave':ry=side*.54*math.sin(h)*power;rx=.33*power
    if name=='GreatSwell':ry=side*.62*power;rx=-.42*math.sin(h)*power
   if n.startswith('Mist'):
    j=int(n[-1]);rz=.11*math.sin(h+j)
    if name in ('FogPulse','GreatSwell'):p.scale=(1+.58*power,1+.43*power,1+.24*power)
    if name=='Dissolve':p.scale=(max(.08,1-t),)*3
   p.rotation_euler=(rx,ry,rz)
   for field in ('rotation_euler','location','scale'):p.keyframe_insert(data_path=field,frame=i+1,group=n)
 arm.animation_data.action=None;tr=arm.animation_data.nla_tracks.new();tr.name=name;tr.strips.new(name,1,ac)
bpy.context.scene.frame_set(1)
bpy.ops.export_scene.gltf(filepath=str(out/'umibozu_apparition.glb'),export_format='GLB',export_animations=True,export_animation_mode='NLA_TRACKS')
