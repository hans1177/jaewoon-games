import bpy, math as m
from mathutils import Vector
b=bpy
b.ops.object.select_all(action='SELECT');b.ops.object.delete(use_global=False)
def mat(n,c,metal=.18,r=.48):
 x=b.data.materials.new(n);x.diffuse_color=(*c,1);x.use_nodes=True;p=x.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Metallic'].default_value=metal;p.inputs['Roughness'].default_value=r;return x
jade=mat('Dark sea jade',(.035,.22,.20)); teal=mat('Celadon water scales',(.10,.48,.39)); brass=mat('Weathered bronze carving',(.43,.27,.095),.65); pale=mat('Foam ivory',(.49,.76,.65)); eye=mat('Amber eyes',(.9,.48,.07),.25)
a=b.data.armatures.new('H44_Rig');rig=b.data.objects.new('H44_Rig',a);b.context.collection.objects.link(rig);b.context.view_layer.objects.active=rig;rig.select_set(True);b.ops.object.mode_set(mode='EDIT')
pts=[Vector((.65*m.sin(i*.70),-3.6+i*.69,.55+.70*(1-i/13)+.33*m.sin(i*.9))) for i in range(13)]
names=[]
for i in range(12):
 n='Head' if i==0 else f'Serpent_{i:02d}';bn=a.edit_bones.new(n);bn.head=pts[i];bn.tail=pts[i+1]
 if i:bn.parent=a.edit_bones[names[-1]];bn.use_connect=True
 names.append(n)
b.ops.object.mode_set(mode='OBJECT')
def bind(o,n,material):
 o.data.materials.append(material);g=o.vertex_groups.new(name=n);g.add(list(range(len(o.data.vertices))),1,'REPLACE');mo=o.modifiers.new('H44 skin','ARMATURE');mo.object=rig;o.parent=rig
def ell(name,p,sc,n,material,seg=12,ring=6,rot=None):
 b.ops.mesh.primitive_uv_sphere_add(segments=seg,ring_count=ring,location=p);o=b.context.object;o.name=name;o.scale=sc
 if rot:o.rotation_euler=rot
 b.ops.object.transform_apply(location=False,rotation=True,scale=True);bind(o,n,material);return o
def spike(name,p,q,r,n,material):
 p,q=Vector(p),Vector(q);b.ops.mesh.primitive_cone_add(vertices=7,radius1=r,radius2=.012,depth=(q-p).length,location=(p+q)/2);o=b.context.object;o.name=name;o.rotation_euler=(q-p).to_track_quat('Z','Y').to_euler();b.ops.object.transform_apply(location=False,rotation=True,scale=True);bind(o,n,material)
for i,n in enumerate(names):
 p,q=pts[i:i+2];mid=(p+q)/2;rad=.54*(1-i/13)**.73+.045
 ell('Carved vertebra',mid,(rad,(q-p).length*.86,rad*.85),n,jade,14,7)
 for side in (-1,1):
  for j in range(2):
   k=mid+Vector((side*rad*.72,(j-.5)*.32,rad*.22))
   ell('Overlapping water scale',k,(rad*.30,.25,rad*.30),n,teal if (i+j)%3 else brass,8,4,rot=(0,side*.42,side*.38))
 spike('Crest plate',mid+Vector((0,.15,rad*.6)),mid+Vector((0,.35,rad*1.65)),rad*.29,n,brass)
p=pts[0];n=names[0]
ell('Dragon brow',p+Vector((0,-.19,.14)),(.65,.64,.46),n,teal,16,8)
ell('Long snout',p+Vector((0,-.72,.02)),(.46,.61,.23),n,jade)
ell('Ivory lower jaw',p+Vector((0,-.66,-.19)),(.38,.51,.14),n,pale)
for s in (-1,1):
 ell('Eye socket',p+Vector((s*.44,-.38,.31)),(.19,.22,.16),n,brass)
 ell('Amber eye',p+Vector((s*.54,-.46,.34)),(.105,.13,.09),n,eye,10,6)
 spike('Rear horn',p+Vector((s*.37,.06,.43)),p+Vector((s*.63,.68,1.0)),.14,n,pale)
 spike('Outer whisker',p+Vector((s*.35,-.91,.04)),p+Vector((s*.99,-1.32,.12)),.055,n,brass)
 for j in range(3):
  spike('Short fang',p+Vector((s*.34,-.99+j*.19,-.055)),p+Vector((s*.34,-1+j*.19,-.24)),.044,n,pale)
q=pts[-1]
for s in (-1,1):spike('Wave tail fin',q,q+Vector((s*.58,.54,.30)),.17,names[-1],teal)
rig.animation_data_create();scene=b.context.scene;scene.render.fps=30
clips=[('Idle',60,.10,.05),('HeadSplash',42,.32,.14),('TailWave',48,.37,.52),('WaterPillar',52,.56,.22),('SpiralWave',54,.29,.67),('Submerge',54,.23,.33)]
for k,(name,num,pitch,yaw) in enumerate(clips):
 act=b.data.actions.new(name);rig.animation_data.action=act
 for frame in [1,1+num//4,1+num//2,1+3*num//4,1+num]:
  t=(frame-1)/num; envelope=m.sin(m.pi*t)**2
  for i,n in enumerate(names):
   x=rig.pose.bones[n];x.rotation_mode='XYZ'
   x.rotation_euler=(pitch*(m.sin(t*m.tau-i*.51)*(.27 if k==0 else envelope)),0,yaw*m.sin(t*m.tau-i*.61)*(.28 if k==0 else envelope))
   x.keyframe_insert('rotation_euler',frame=frame,group=n)
   if i==0:
    lift=([.0,.67,.12,1.75,.37,-1.23][k])*envelope
    x.location=(0,0,lift);x.keyframe_insert('location',frame=frame,group=n)
 rig.animation_data.action=None;tr=rig.animation_data.nla_tracks.new();tr.name=name;tr.strips.new(name,1,act)
scene.frame_set(1)
b.ops.wm.save_as_mainfile(filepath='/tmp/mare-h44/boss_h44.blend')
b.ops.export_scene.gltf(filepath='/tmp/mare-h44/boss_h44.glb',export_format='GLB',export_animations=True)
