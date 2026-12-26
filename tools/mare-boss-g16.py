"""Mare G16 / original ash-and-basalt guardian. Build with Blender 4.3+ in background:
blender -b -t 2 -P tools/mare-boss-g16.py -- OUT/boss_g16.glb [preview.png]
No external geometry, images, textures or paid plugins."""
import bpy,math,random,sys
from mathutils import Vector
from pathlib import Path
args=sys.argv[sys.argv.index("--")+1:]
out=Path(args[0]);out.parent.mkdir(parents=True,exist_ok=True)
rng=random.Random(161517)
S=bpy.context.scene
bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete(use_global=False)
S.render.fps=30

def mat(n,c,r,e=0):
 m=bpy.data.materials.new(n);m.diffuse_color=(*c,1);m.use_nodes=True
 p=m.node_tree.nodes.get("Principled BSDF")
 p.inputs["Base Color"].default_value=(*c,1);p.inputs["Roughness"].default_value=r
 if e:
  p.inputs["Emission Color"].default_value=(*c,1);p.inputs["Emission Strength"].default_value=e
 return m
stone=[mat("Basalt obsidian",(.041,.032,.030),.94),mat("Basalt rust",(.115,.076,.055),.97),
       mat("Ash weathered",(.208,.175,.150),.96),mat("Fracture charcoal",(.014,.010,.009),.98)]
coal=mat("Cooled lava red",(.37,.051,.012),.84,.22)
lava=mat("Lava warm seam",(.95,.19,.018),.67,1.9)
eye=mat("Lava core", (1,.48,.03),.47,2.8)
bones={
 "Root":(None,(0,0,0),(0,0,.35)),
 "LowerTorso":("Root",(0,0,1.09),(0,0,1.53)),
 "UpperTorso":("LowerTorso",(0,0,1.53),(0,0,2.21)),
 "Head":("UpperTorso",(0,.04,2.22),(0,.07,2.70)),
 "LeftUpperArm":("UpperTorso",(.71,0,1.98),(1.05,.01,1.57)),
 "LeftLowerArm":("LeftUpperArm",(1.05,.01,1.57),(1.21,.10,1.08)),
 "LeftHand":("LeftLowerArm",(1.21,.10,1.08),(1.26,.16,.83)),
 "RightUpperArm":("UpperTorso",(-.71,0,1.98),(-1.05,.01,1.57)),
 "RightLowerArm":("RightUpperArm",(-1.05,.01,1.57),(-1.21,.10,1.08)),
 "RightHand":("RightLowerArm",(-1.21,.10,1.08),(-1.26,.16,.83)),
}
for side,sign in [("Left",1),("Right",-1)]:
 x=sign*.39
 bones[side+"UpperLeg"]=("LowerTorso",(x,0,1.14),(x*1.13,.02,.70))
 bones[side+"LowerLeg"]=(side+"UpperLeg",(x*1.13,.02,.70),(x*1.16,-.04,.27))
 bones[side+"Foot"]=(side+"LowerLeg",(x*1.16,-.04,.27),(x*1.16,.28,.12))
arm=bpy.data.armatures.new("G16BasaltSkeleton")
rig=bpy.data.objects.new("G16BasaltSkeleton",arm);S.collection.objects.link(rig);bpy.context.view_layer.objects.active=rig;rig.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
for n,(parent,h,t) in bones.items():
 b=arm.edit_bones.new(n);b.head=h;b.tail=t
 if parent:b.parent=arm.edit_bones[parent]
bpy.ops.object.mode_set(mode="OBJECT")
meshes=[]
def attach(o,bone):
 vg=o.vertex_groups.new(name=bone);vg.add(list(range(len(o.data.vertices))),1.0,"REPLACE")
 meshes.append(o)
def rock(name,bone,loc,size,sub=2,rot=(0,0,0),material=None,rough=.13):
 bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub,radius=1,location=loc)
 o=bpy.context.object;o.name=name;o.rotation_euler=rot
 for v in o.data.vertices:
  s=(1+rng.uniform(-rough,rough));v.co=tuple(v.co[i]*size[i]*s for i in range(3))
 if material:o.data.materials.append(material)
 else:
  for x in stone:o.data.materials.append(x)
  for p in o.data.polygons:
   k=rng.random();p.material_index=0 if k<.6 else (1 if k<.86 else (2 if k<.96 else 3))
 attach(o,bone);return o
def seam(name,bone,points,width,material):
 vs=[];faces=[]
 for i,(x,y,z) in enumerate(points):
  w=width*(.55 if i in (0,len(points)-1) else 1)
  vs.extend([(x-w,y,z),(x+w,y,z)])
  if i:faces.extend([(2*i-2,2*i,2*i+1),(2*i-2,2*i+1,2*i-1)])
 data=bpy.data.meshes.new(name);data.from_pydata(vs,[],faces);data.materials.append(material)
 o=bpy.data.objects.new(name,data);S.collection.objects.link(o);attach(o,bone)

rock("Basalt pelvic belt","LowerTorso",(0,0,1.18),(.60,.40,.34))
rock("Jagged chest mass","UpperTorso",(0,-.02,1.84),(.82,.51,.68),3)
rock("Split left cuirass","UpperTorso",(.43,.27,1.90),(.43,.32,.43),2,(.13,.13,-.22))
rock("Split right cuirass","UpperTorso",(-.43,.24,1.81),(.44,.33,.41),2,(-.15,-.11,.17))
rock("Core obsidian socket","UpperTorso",(0,.472,1.83),(.28,.075,.36),2,material=stone[3])
rock("Basalt furnace heart","UpperTorso",(0,.522,1.83),(.135,.063,.23),2,(0,.39,0),coal)
seam("Core fracture","UpperTorso",[(-.05,.595,2.04),(-.09,.591,1.94),(.033,.586,1.86),(-.01,.588,1.80),(.068,.565,1.65)],.015,lava)
seam("Lateral chest fracture","UpperTorso",[(.49,.525,2.15),(.39,.597,2.07),(.414,.602,1.97),(.30,.565,1.87),(.28,.53,1.76)],.011,lava)
for i in range(7):
 a=(i-3)*.128
 rock("Back cinder spine "+str(i),"UpperTorso",(a,-.41,2.29+(.19 if i%2 else .06)),(.123,.155,.34),1,(.26,a*.8,0))
rock("Ash faceted skull","Head",(0,.03,2.54),(.395,.34,.43),2,(0,.09,0))
rock("Split stone jaw","Head",(0,.16,2.38),(.29,.24,.16),2,material=stone[1])
for side,sign in [("Left",1),("Right",-1)]:
 rock("Deep eye hollow "+side,"Head",(sign*.135,.342,2.58),(.129,.057,.073),2,material=stone[3])
 rock("Amber cinder eye "+side,"Head",(sign*.144,.391,2.574),(.073,.032,.024),2,(0,sign*.24,0),eye)
 rock("Obsidian brow "+side,"Head",(sign*.143,.334,2.66),(.167,.087,.085),1,(0,sign*-.43,0),stone[0])
 rock("Jagged shoulder "+side,side+"UpperArm",(sign*.80,-.03,2.0),(.47,.42,.43),2,(0,sign*.30,0))
 rock("Shoulder shale ridge "+side,side+"UpperArm",(sign*.92,-.17,2.26),(.24,.25,.39),1,(.28,sign*.28,0))
 rock("Sculpted upper arm "+side,side+"UpperArm",(sign*.96,.02,1.68),(.31,.29,.43),2,(.13,sign*.39,0))
 rock("Layered forearm "+side,side+"LowerArm",(sign*1.16,.052,1.33),(.38,.34,.43),2,(.16,sign*.12,0))
 rock("Stone fist "+side,side+"Hand",(sign*1.27,.14,1.01),(.41,.39,.34),2,(.12,-sign*.12,0))
 for i in range(3):
  rock("Fist knuckle "+side+str(i),side+"Hand",(sign*(1.05+i*.19),.432,1.03+i*.024),(.13,.14,.16),1,(.15,0,0))
 seam("Fist thermal crack "+side,side+"Hand",[(sign*1.03,.447,1.08),(sign*1.19,.49,.98),(sign*1.29,.52,1.03),(sign*1.45,.43,.89)],.012,lava)
 rock("Slag thigh "+side,side+"UpperLeg",(sign*.40,0,.95),(.36,.36,.35),2,(0,sign*.12,0))
 rock("Broken knee slab "+side,side+"LowerLeg",(sign*.47,.12,.65),(.33,.32,.29),2)
 rock("Planted shale shin "+side,side+"LowerLeg",(sign*.47,-.055,.39),(.29,.30,.33),2)
 rock("Wide split stone foot "+side,side+"Foot",(sign*.47,.16,.18),(.36,.52,.19),2,(.04,0,sign*.07))
 for i in range(3):
  rock("Foot slab "+side+str(i),side+"Foot",(sign*(.24+.18*i),.52,.135),(.14,.25,.13),1)
bpy.ops.object.select_all(action="DESELECT")
for o in meshes:o.select_set(True)
bpy.context.view_layer.objects.active=meshes[0];bpy.ops.object.join()
skin=bpy.context.object;skin.name="G16_AshGuardianSkin"
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
skin.parent=rig;d=skin.modifiers.new("Ash guardian bone weights","ARMATURE");d.object=rig
for pb in rig.pose.bones:pb.rotation_mode="XYZ"

def frame(fr,rot,shift):
 for pb in rig.pose.bones:
  pb.rotation_euler=rot.get(pb.name,(0,0,0));pb.location=shift.get(pb.name,(0,0,0))
  pb.keyframe_insert("rotation_euler",frame=fr,group=pb.name)
  if pb.name in ("UpperTorso","LowerTorso","Root"):pb.keyframe_insert("location",frame=fr,group=pb.name)
def clip(n,frames):
 act=bpy.data.actions.new(n)
 rig.animation_data_create();rig.animation_data.action=act
 for fr,rot,shift in frames:frame(fr,rot,shift)
 rig.animation_data.action=None
 track=rig.animation_data.nla_tracks.new();track.name=n;track.strips.new(n,1,act);track.mute=True
Z={}
clip("Idle",[(1,Z,Z),(18,{"UpperTorso":(.04,0,-.025),"Head":(-.035,0,.018)},Z),(36,Z,Z)])
for n,angle,half in [("Walk",.28,14),("Run",.54,9)]:
 lead={"LeftUpperLeg":(angle,0,0),"RightUpperLeg":(-angle,0,0),"RightUpperArm":(.20,0,0),"LeftUpperArm":(-.20,0,0),"LeftLowerLeg":(-angle*.66,0,0),"UpperTorso":(.06,0,.03)}
 other={k.replace("Left","~").replace("Right","Left").replace("~","Right"):v for k,v in lead.items()}
 clip(n,[(1,lead,Z),(1+half//2,Z,Z),(1+half,other,Z),(1+half+half//2,Z,Z),(1+2*half,lead,Z)])
clip("Attack",[(1,Z,Z),(13,{"UpperTorso":(-.17,0,.13),"RightUpperArm":(-.96,0,.16),"RightLowerArm":(.54,0,0)},Z),(20,{"UpperTorso":(.26,0,-.18),"RightUpperArm":(.92,0,-.28),"RightLowerArm":(-.20,0,0),"Head":(-.20,0,0)},Z),(39,Z,Z)])
clip("Attack_Heavy",[(1,Z,Z),(17,{"LeftUpperArm":(-1.08,0,-.19),"RightUpperArm":(-1.08,0,.19),"UpperTorso":(-.18,0,0)},Z),(26,{"LeftUpperArm":(.64,0,-.33),"RightUpperArm":(.64,0,.33),"UpperTorso":(.37,0,0),"LeftLowerLeg":(-.18,0,0),"RightLowerLeg":(-.18,0,0)},Z),(48,Z,Z)])
clip("Hit",[(1,Z,Z),(7,{"Head":(-.24,0,.15),"UpperTorso":(-.21,0,-.09)},Z),(20,Z,Z)])
clip("Death",[(1,Z,Z),(13,{"UpperTorso":(.29,0,-.12),"LeftLowerLeg":(-.48,0,0)},Z),(40,{"Root":(0,-.72,0),"UpperTorso":(.51,0,-.25),"RightUpperArm":(.77,0,.13)},{"Root":(0,-.46,0)})])
bpy.context.scene.frame_set(1)
for pb in rig.pose.bones:pb.rotation_euler=(0,0,0);pb.location=(0,0,0)
bpy.ops.object.select_all(action="DESELECT");skin.select_set(True);rig.select_set(True)
opts=dict(filepath=str(out),export_format="GLB",use_selection=True,export_animations=True,export_animation_mode="NLA_TRACKS",
 export_force_sampling=True,export_nla_strips=True,export_yup=True)
accepted=set(bpy.ops.export_scene.gltf.get_rna_type().properties.keys())
bpy.ops.export_scene.gltf(**{k:v for k,v in opts.items() if k in accepted})
if len(args)>1:
 bpy.ops.object.camera_add(location=(5.0,7.4,4.5));cam=bpy.context.object
 cam.rotation_euler=(Vector((0,0,1.5))-cam.location).to_track_quat("-Z","Y").to_euler()
 cam.data.type="ORTHO";cam.data.ortho_scale=4.8;S.camera=cam
 S.render.engine="BLENDER_WORKBENCH";S.render.resolution_x=800;S.render.resolution_y=800;S.render.resolution_percentage=100
 S.display.shading.light="STUDIO"; S.display.shading.studio_light="paint.sl";S.display.shading.color_type="MATERIAL"
 S.display.shading.show_cavity=True;S.display.shading.cavity_type="BOTH";S.display.shading.show_shadows=True
 S.display.shading.background_type="WORLD";S.world.color=(.07,.065,.064)
 S.render.filepath=str(Path(args[1]));bpy.ops.render.render(write_still=True)
