import bpy, math
from pathlib import Path
from mathutils import Vector
from collections import Counter
D=Path(__file__).resolve().parent
# Reference armature in source coordinates, named for R15 motion transfer.
# Roblox layered clothing cages and native motor binding are not baked by this step.
def skeleton():
 a=bpy.data.armatures.new('Mare fitting rig'); o=bpy.data.objects.new('Mare fitting rig',a);bpy.context.collection.objects.link(o)
 bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
 def add(n,h,t,p=None):
  b=a.edit_bones.new(n);b.head=h;b.tail=t
  if p:b.parent=a.edit_bones[p]
 add('Root',(0,0,.16),(0,0,.35));add('LowerTorso',(0,0,.53),(0,0,.86),'Root');add('UpperTorso',(0,0,.86),(0,0,1.49),'LowerTorso');add('Head',(0,0,1.50),(0,0,1.8),'UpperTorso')
 for sign,side in [(-1,'Right'),(1,'Left')]:
  add(side+'UpperArm',(sign*.34,0,1.43),(sign*.46,0,1.02),'UpperTorso')
  add(side+'LowerArm',(sign*.46,0,1.02),(sign*.50,0,.68),side+'UpperArm')
  add(side+'UpperLeg',(sign*.15,0,.61),(sign*.17,0,.15),'LowerTorso')
  add(side+'LowerLeg',(sign*.17,0,.15),(sign*.17,0,-.30),side+'UpperLeg')
 bpy.ops.object.mode_set(mode='OBJECT');return o
def blend(y,lo,hi):
 t=max(0,min(1,(y-lo)/(hi-lo)));return t*t*(3-2*t)
def attach(o,rig):
 # Work in world/body coordinates so buttons and belt follow the same anatomical points as cloth.
 name=o.name.lower();world=o.matrix_world.copy()
 isarm=('sleeve' in name or 'cuff' in name)
 istrous=('trouser' in name or 'breeches' in name)
 for v in o.data.vertices:
  pos=world@v.co;x,y,z=pos; side='Left' if x>=0 else 'Right'
  if isarm:
   a=blend(z,.92,1.13); weights={side+'UpperArm':a,side+'LowerArm':1-a}
   # Blend shoulder seam into the torso rather than hinging the full garment on a single joint.
   shoulder=blend(z,1.28,1.48)*.53
   weights={k:w*(1-shoulder) for k,w in weights.items()};weights['UpperTorso']=shoulder
  elif istrous:
   up=blend(z,.035,.265);hip=blend(z,.48,.66)*.40
   weights={side+'UpperLeg':up*(1-hip),side+'LowerLeg':(1-up)*(1-hip),'LowerTorso':hip}
  else:
   upper=blend(z,.69,.98)
   # The skirt/split hem follows both thighs softly, with pelvis remaining dominant.
   tails=(1-blend(z,.39,.68))*.63
   right=1-blend(x,-.24,.24)
   weights={'UpperTorso':upper*(1-tails),'LowerTorso':(1-upper)*(1-tails),
            'RightUpperLeg':tails*right,'LeftUpperLeg':tails*(1-right)}
  keep={k:w for k,w in weights.items() if w>.00001};total=sum(keep.values())
  for k,w in keep.items():
   vg=o.vertex_groups.get(k) or o.vertex_groups.new(name=k);vg.add([v.index],w/total,'REPLACE')
 m=o.modifiers.new('Mare continuous cloth deformation','ARMATURE');m.object=rig;m.use_deform_preserve_volume=True
 o.parent=rig;o.matrix_world=world
def run(src):
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 bpy.ops.import_scene.gltf(filepath=str(src));objects=[o for o in bpy.context.scene.objects if o.type=='MESH']
 rig=skeleton()
 for o in objects:attach(o,rig)
 dest=D/'skinned'/src.name.replace('-source.glb','-fit-v1.glb')
 bpy.ops.export_scene.gltf(filepath=str(dest), export_format='GLB',export_yup=True,export_apply=False)
 if src.name.startswith('france-'):
  bpy.ops.wm.save_as_mainfile(filepath=str(D/'france-garment-fit-v1.blend'))
for src in sorted((D/'national').glob('*.glb')):run(src)
