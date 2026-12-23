import bpy, math
from mathutils import Vector
bpy.ops.wm.open_mainfile(filepath='/tmp/gumiho.blend')
meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
bpy.ops.object.select_all(action='DESELECT');bpy.ops.object.armature_add()
arm=bpy.context.object;arm.name='GumihoRig';bpy.ops.object.mode_set(mode='EDIT')
bones=arm.data.edit_bones;bones.remove(bones[0])
def bone(name,h,t,parent=None):
 b=bones.new(name);b.head=h;b.tail=t
 if parent:b.parent=bones[parent]
bone('Root',(0,0,.04),(0,0,.35));bone('Spine',(0,.35,1.04),(0,-.50,1.17),'Root')
bone('Head',(0,-.65,1.34),(0,-1.22,1.77),'Spine')
for side in (-1,1):
 for front in (True,False):
  label=('L' if side<0 else 'R')+('Front' if front else 'Rear'); y=-.54 if front else .58
  a=(side*.33,y,.99);b=(side*.34,y+(.04 if front else -.13),.60);c=(side*.35,y+(.005 if front else .12),.23)
  bone(label+'Upper',a,b,'Spine');bone(label+'Lower',b,c,label+'Upper');bone(label+'Paw',c,(c[0],c[1]-.12,.13),label+'Lower')
for i in range(9):
 x=(i-4)*.51;z=1.68+(.95 if i%2==0 else .43)-.13*abs(i-4);y=2.54+.24*(i%3)
 pts=[(x*.12,.91,1.15),(x*.62,1.68,1.54+.09*(i%2)),(x*.88,y-.38,z-.20),(x*1.03,y+.19,z+.15)]
 for n in range(3):bone(f'Tail{i+1:02d}_{n}',pts[n],pts[n+1], 'Spine' if n==0 else f'Tail{i+1:02d}_{n-1}')
bpy.ops.object.mode_set(mode='OBJECT')
def bind(o,weights):
 o.parent=arm;m=o.modifiers.new('Gumiho skin','ARMATURE');m.object=arm
 vg={}
 for v,parts in zip(o.data.vertices,weights):
  for name,w in parts:
   if name not in vg:vg[name]=o.vertex_groups.new(name=name)
   vg[name].add([v.index],w,'REPLACE')
for o in meshes:
 if o.name.startswith('Tail '):
  idx=int(o.name.split(' ')[1]); group=[f'Tail{idx:02d}_{j}' for j in range(3)]
  def tail_weight(v):
   y=(o.matrix_world@v.co).y;k=max(0,min(2,(y-1.28)/.58));i=min(1,math.floor(k));f=k-i
   return [(group[i],1-f),(group[i+1],f)]
  bind(o,[tail_weight(v) for v in o.data.vertices]);continue
 if any(o.name.startswith(a) for a in ('Upper leg','Sable lower leg','Paw')):
  x,y,z=o.location;n=('L' if x<0 else 'R')+('Front' if y<0 else 'Rear')
  n+= 'Upper' if o.name.startswith('Upper leg') else 'Lower' if o.name.startswith('Sable') else 'Paw'
 elif any(o.name.startswith(a) for a in ('Fox skull','Tapered','Nose','Tall pointed','Ivory inner','Eye','Pupil')):
  n='Head'
 else:n='Spine'
 bind(o,[[(n,1)] for _ in o.data.vertices])
# Apply source transforms by preserving the parent/world identity; deform from the same bind pose.
scene=bpy.context.scene;scene.render.fps=24
for p in arm.pose.bones:p.rotation_mode='XYZ'
arm.animation_data_create()
for name,duration in [('Idle',48),('Run',24),('Lunge',36),('HitReact',18),('Collapse',42),('TailSweep',48),('MoonLeap',42),('TailFlurry',60)]:
 action=bpy.data.actions.new(name);arm.animation_data.action=action
 for fr in range(1,duration+2,3):
  t=(fr-1)/duration; phase=t*math.tau; pulse=math.sin(math.pi*t)**2
  sweep=(math.sin(math.tau*t-0.74)*.62)*pulse
  hop=max(0,math.sin(math.pi*max(0,min(1,(t-.16)/.64))))
  for p in arm.pose.bones:
   n=p.name;rx=ry=rz=0.;p.location=(0,0,0)
   if n=='Root':p.location=(0,.07*(1-math.cos(phase)) if name=='Run' else .23*pulse if name=='Lunge' else .012*math.sin(phase),0)
   if n=='Root' and name=='HitReact':p.location=(.06*math.sin(phase)*pulse,-.08*pulse,0)
   if n=='Root' and name=='Collapse':
    k=min(1,max(0,(t-.10)/.68)); k=k*k*(3-2*k)
    rx=0;ry=.86*k;rz=.17*k;p.location=(.23*k,-.64*k,.06*k)
   if n=='Root' and name=='TailSweep':p.location=(.08*sweep,-.08*pulse,0);ry=sweep*.34
   if n=='Root' and name=='MoonLeap':p.location=(0,.49*hop,.28*hop);rx=-.15*math.sin(phase)*pulse
   if n=='Root' and name=='TailFlurry':ry=.16*math.sin(phase*3)*pulse
   if n=='Spine' and name=='HitReact':rz=-.24*pulse;rx=.14*pulse
   if n=='Head':rx=.09*math.sin(phase) if name=='Idle' else -.15*pulse if name=='Lunge' else .055*math.sin(phase)
   if n=='Head' and name in ('HitReact','Collapse'):rx=-.31*pulse if name=='HitReact' else -.29*t;rz=.16*t if name=='Collapse' else .11*pulse
   if n.startswith('Tail'):
    i=int(n[4:6]);j=int(n[-1]);rx=(.065+.018*j)*math.sin(phase-.54*j+.31*i);rz=(.045+.012*j)*math.cos(phase-.45*j+.35*i)
    if name=='Lunge':rx-=.19*pulse;rz+=(i-5)*.046*pulse
    if name=='HitReact':rx-=.27*pulse*(1+.1*j)
    if name=='Collapse':rx*=1-t;rz*=1-t;rz+=.25*t*(i-5)/4
    if name=='TailSweep':rx*=.55;rz+=sweep*(1+.25*j)+.08*(i-5)*pulse
    if name=='MoonLeap':rx-=.24*hop;rz+=.08*(i-5)*hop
    if name=='TailFlurry':
     k=max(0,min(1,(t-.06)/.85));wave=max(0,math.sin(math.pi*3*k-.19*i-.48*j))**3
     rx-=.38*wave*pulse;rz+=.36*math.sin(phase*3-.37*i-.37*j)*pulse
   if n.endswith(('Upper','Lower','Paw')):
    side=1 if n.startswith('L') else -1; fore=1 if 'Front' in n else -1
    if name=='Run':rx=side*fore*(.47 if n.endswith('Upper') else -.25 if n.endswith('Lower') else .10)*math.sin(phase)
    if name=='Lunge':rx=fore*(.38 if n.endswith('Upper') else -.33 if n.endswith('Lower') else .16)*pulse
    if name=='MoonLeap':rx=fore*(.43 if n.endswith('Upper') else -.51 if n.endswith('Lower') else .21)*hop
    if name=='TailSweep':rx=.10*fore*pulse
    if name=='Collapse':rx=fore*(.58 if n.endswith('Upper') else -.66 if n.endswith('Lower') else .25)*t
   p.rotation_euler=(rx,ry,rz);p.keyframe_insert('rotation_euler',frame=fr,group=n)
   if n=='Root':p.keyframe_insert('location',frame=fr,group=n)
 arm.animation_data.action=None
 track=arm.animation_data.nla_tracks.new();track.name=name;strip=track.strips.new(name,1,action);strip.name=name
 # Soloing interferes with export of other tracks, so never solo individual strips.
scene.frame_set(1)
bpy.ops.object.select_all(action='SELECT');bpy.context.view_layer.objects.active=arm
bpy.ops.export_scene.gltf(filepath='/tmp/gumiho-animated.glb',export_format='GLB',use_selection=True,export_animations=True,export_animation_mode='NLA_TRACKS')
bpy.ops.wm.save_as_mainfile(filepath='/tmp/gumiho-animated.blend')
