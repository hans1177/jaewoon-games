"""Original Mare G42. Blender 4.3+:
blender -b -t 2 -P tools/mare-boss-g42.py -- OUT/boss_g42.glb [preview.png]
Hand-authored meshes, palettes, skeleton and actions. No imported materials or models.
The long axis is +Y in Blender, -Z in the exported game asset.
"""
import bpy, math, sys
from mathutils import Vector
from pathlib import Path
args=sys.argv[sys.argv.index("--")+1:]; dst=Path(args[0]); dst.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.object.select_all(action="SELECT");bpy.ops.object.delete(use_global=False)
S=bpy.context.scene;S.render.fps=30
def material(name,col,rough):
 m=bpy.data.materials.new(name);m.use_nodes=True;m.diffuse_color=(*col,1)
 p=m.node_tree.nodes.get("Principled BSDF");p.inputs["Base Color"].default_value=(*col,1);p.inputs["Roughness"].default_value=rough
 return m
hide=material("Tidal olive scales",(.095,.145,.081),.81)
dark=material("Wet dorsal keel",(.025,.048,.037),.73)
flank=material("Mud stained green",(.156,.16,.083),.84)
belly=material("Reed pale underside",(.36,.295,.17),.89)
teeth=material("Weathered ivory",(.72,.65,.45),.72)
mouth=material("Mouth interior",(.08,.034,.039),.85)
gold=material("Amber iris",(.83,.42,.062),.43)
black=material("Eye slit",(.012,.010,.008),.35)
bones={
 "Root":(None,(0,0,.45),(0,.3,.45)),"Hips":("Root",(0,-.54,.57),(0,-.25,.57)),
 "Spine1":("Hips",(0,-.32,.57),(0,.03,.60)),"Spine2":("Spine1",(0,.03,.60),(0,.37,.62)),
 "Spine3":("Spine2",(0,.37,.62),(0,.69,.60)),"Neck1":("Spine3",(0,.64,.61),(0,.89,.63)),
 "Head":("Neck1",(0,.86,.63),(0,1.60,.61)),"Jaw":("Head",(0,.91,.52),(0,1.57,.46)),
 "Tail1":("Hips",(0,-.73,.54),(0,-1.18,.49)),
 "Tail2":("Tail1",(0,-1.18,.49),(0,-1.64,.43)),
 "Tail3":("Tail2",(0,-1.64,.43),(0,-2.10,.35)),
 "Tail4":("Tail3",(0,-2.10,.35),(.14,-2.64,.26)),
}
for region,y,sign_y,parent in [("Front",.51,1,"Spine3"),("Back",-.61,-1,"Hips")]:
 for side,sgn in [("L",1),("R",-1)]:
  k=region+"Leg_"+side+"_"
  bones[k+"Upper"]=(parent,(sgn*.34,y,.49),(sgn*.63,y-.17*sign_y,.30))
  bones[k+"Lower"]=(k+"Upper",(sgn*.63,y-.17*sign_y,.30),(sgn*.70,y+.021,.12))
  bones[k+"Foot"]=(k+"Lower",(sgn*.70,y+.021,.12),(sgn*.78,y+.24,.071))
arm=bpy.data.armatures.new("G42MangroveSkeleton");rig=bpy.data.objects.new("G42MangroveSkeleton",arm);S.collection.objects.link(rig)
bpy.context.view_layer.objects.active=rig;rig.select_set(True);bpy.ops.object.mode_set(mode="EDIT")
for name,(parent,a,b) in bones.items():
 p=arm.edit_bones.new(name);p.head=a;p.tail=b
 if parent:p.parent=arm.edit_bones[parent]
bpy.ops.object.mode_set(mode="OBJECT")
objects=[]
def skin(o,k):
 g=o.vertex_groups.new(name=k);g.add(list(range(len(o.data.vertices))),1,"REPLACE");objects.append(o)
def bulb(name,k,loc,scale,m,sub=2):
 bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub,radius=1,location=loc);o=bpy.context.object;o.name=name
 for v in o.data.vertices:v.co=tuple(v.co[i]*scale[i] for i in range(3))
 o.data.materials.append(m);skin(o,k);return o
def limb(name,k,a,b,r1,r2,m,n=10):
 a,b=Vector(a),Vector(b)
 bpy.ops.mesh.primitive_cone_add(vertices=n,radius1=r1,radius2=r2,depth=(b-a).length,location=(a+b)*.5)
 o=bpy.context.object;o.name=name;o.rotation_euler=(b-a).to_track_quat("Z","Y").to_euler();o.data.materials.append(m)
 if n>=10:
  for p in o.data.polygons:p.use_smooth=len(p.vertices)==4
 skin(o,k)
def body(name,slices,front=hide):
 # Per-ring skin weights preserve a continuous mesh through the spine and tail joints.
 n=12;verts=[];polys=[];materials=[]
 for x,y,z,rx,rz,k in slices:
  for i in range(n):
   a=2*math.pi*i/n;verts.append((x+rx*math.cos(a),y,z+rz*math.sin(a)))
 for j in range(len(slices)-1):
  for i in range(n):
   p=j*n+i;q=j*n+(i+1)%n;polys.append((p,q,q+n,p+n))
   materials.append(2 if 2*n//3<i<11 else 1 if i in (2,3) else 0)
 polys.extend([tuple(reversed(tuple(range(n)))),tuple(range((len(slices)-1)*n,len(slices)*n))]);materials.extend([0,0])
 data=bpy.data.meshes.new(name);data.from_pydata(verts,[],polys);data.update()
 for m in (front,dark,belly):data.materials.append(m)
 o=bpy.data.objects.new(name,data);S.collection.objects.link(o)
 for p,m in zip(data.polygons,materials):p.material_index=m;p.use_smooth=len(p.vertices)==4
 vgs={k:o.vertex_groups.new(name=k) for k in dict.fromkeys(r[5] for r in slices)}
 for j,r in enumerate(slices):vgs[r[5]].add(list(range(j*n,(j+1)*n)),1,"REPLACE")
 objects.append(o)
body("Armored tidal body and uninterrupted tail",[(.17,-2.65,.25,.026,.023,"Tail4"),
 (.06,-2.36,.30,.10,.065,"Tail4"),(0,-2.05,.37,.175,.124,"Tail3"),(0,-1.63,.43,.245,.15,"Tail2"),
 (0,-1.23,.47,.30,.185,"Tail1"),(0,-.83,.52,.42,.228,"Hips"),(0,-.55,.58,.52,.29,"Hips"),
 (0,-.18,.61,.55,.32,"Spine1"),(0,.21,.62,.51,.33,"Spine2"),(0,.49,.60,.42,.28,"Spine3"),
 (0,.73,.60,.32,.21,"Neck1"),(0,.97,.62,.25,.175,"Neck1")])
body("Broad tapered upper snout",[(0,.86,.675,.31,.198,"Head"),(0,1.06,.68,.33,.182,"Head"),(0,1.26,.655,.29,.133,"Head"),(0,1.55,.633,.248,.085,"Head"),(0,1.75,.649,.215,.079,"Head"),(0,1.83,.655,.145,.056,"Head")])
body("Hinged lower mandible",[(0,.92,.49,.27,.055,"Jaw"),(0,1.14,.489,.30,.073,"Jaw"),(0,1.41,.481,.247,.053,"Jaw"),(0,1.72,.512,.195,.045,"Jaw"),(0,1.81,.523,.12,.036,"Jaw")],mouth)
for s in (-1,1):
 bulb("Amber eye", "Head",(s*.259,1.010,.808),(.059,.067,.048),gold,2)
 bulb("Slit pupil", "Head",(s*.307,1.023,.817),(.014,.013,.034),black,1)
 bulb("Raised eye ridge","Head",(s*.227,.973,.864),(.121,.118,.058),dark,1)
 bulb("Nostril","Head",(s*.114,1.72,.719),(.043,.051,.020),black,1)
 for i in range(9):
  y=1.065+i*.080;x=s*(.276-(y-1.065)*.127)
  z=.59-(y-1.08)*.064
  limb("Upper conical tooth","Head",(x,y,z),(x*.965,y+.024,z-(.075 if i in (1,4) else .050)),.020 if i in (1,4) else .015,.002,teeth,5)
  if i%2==0:limb("Visible lower fang","Jaw",(x*.96,y+.026,.525),(x*.93,y+.046,.58),.016,.001,teeth,5)
for j,(y,w,z,k) in enumerate([(.53,.385,.83,"Spine3"),(.31,.45,.88,"Spine3"),(.08,.47,.919,"Spine2"),(-.15,.47,.909,"Spine1"),(-.38,.44,.88,"Spine1"),(-.61,.40,.82,"Hips"),(-.83,.34,.735,"Hips"),(-1.08,.25,.671,"Tail1"),(-1.38,.212,.605,"Tail2"),(-1.68,.16,.558,"Tail3"),(-1.97,.12,.501,"Tail3"),(-2.24,.067,.417,"Tail4")]):
 for side in (-1,1):
  bulb("Raised bony ridge",k,(side*w*.42,y,z),(.115 if j<7 else .069,.18 if j<7 else .12,.096 if j<7 else .14),dark,1)
  if j<7:bulb("Flank scale plate",k,(side*w*.83,y-.04,z-.13),(.115,.115,.057),flank,1)
for region in ("Front","Back"):
 for side in ("L","R"):
  k=region+"Leg_"+side+"_";a,b=bones[k+"Upper"][1:];c=bones[k+"Lower"][2];d=bones[k+"Foot"][2]
  limb("Sprawling upper limb",k+"Upper",a,b,.143,.115,hide)
  limb("Elbow to ankle",k+"Lower",b,c,.109,.072,hide)
  bulb("Overlapping elbow scales",k+"Lower",b,(.126,.125,.107),hide,1)
  bulb("Webbed paw",k+"Foot",(.48*c[0]+.52*d[0],.44*c[1]+.56*d[1],.086),(.133,.185,.059),hide)
  for i in range(4):
   x=d[0]-.10+i*.058;limb("Short river claw",k+"Foot",(x,d[1]-.018,.07),(x+(i-1.5)*.016,d[1]+.10,.035),.022,.002,teeth,5)
bpy.ops.object.select_all(action="DESELECT")
for o in objects:o.select_set(True)
bpy.context.view_layer.objects.active=objects[0];bpy.ops.object.join()
m=bpy.context.object;m.name="G42MangroveCrocodileSkin"
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
m.parent=rig;deform=m.modifiers.new("G42 skin","ARMATURE");deform.object=rig
for p in rig.pose.bones:p.rotation_mode="XYZ"
Z={}
def clip(name,keys):
 act=bpy.data.actions.new(name);rig.animation_data_create();rig.animation_data.action=act
 for f,d in keys:
  for p in rig.pose.bones:
   p.rotation_euler=d.get(p.name,(0,0,0));p.keyframe_insert("rotation_euler",frame=f,group=p.name)
 rig.animation_data.action=None
 t=rig.animation_data.nla_tracks.new();t.name=name;t.strips.new(name,1,act);t.mute=True
clip("Idle",[(1,Z),(24,{"Head":(.04,0,.04),"Jaw":(-.035,0,0),"Tail2":(0,0,.13),"Tail3":(0,0,.11)}),(48,Z)])
for n,a,h in [("Walk",.22,14),("Run",.36,8)]:
 lead={"Tail1":(0,0,.14),"Tail2":(0,0,.17),"Spine2":(0,0,-.10)}
 for r,s,sgn in [("Front","L",1),("Front","R",-1),("Back","L",-1),("Back","R",1)]:
  k=r+"Leg_"+s+"_";lead[k+"Upper"]=(0,0,a*sgn);lead[k+"Lower"]=(a*.65*max(0,sgn),0,0)
 other={k.replace("_L_","_X_").replace("_R_","_L_").replace("_X_","_R_"):tuple(-x if k.startswith(("Tail","Spine")) else x for x in val) for k,val in lead.items()}
 clip(n,[(1,lead),(h//2+1,Z),(h+1,other),(h+h//2+1,Z),(2*h+1,lead)])
clip("Attack",[(1,Z),(11,{"Neck1":(-.19,0,-.18),"Head":(-.15,0,0),"Jaw":(-.57,0,0),"Tail1":(0,0,.22)}),(19,{"Head":(.14,0,.15),"Jaw":(-.025,0,0),"Tail2":(0,0,-.16)}),(36,Z)])
clip("Attack_Heavy",[(1,Z),(12,{"Tail1":(0,0,-.52),"Tail2":(0,0,-.61),"Spine2":(0,0,-.20),"Jaw":(-.22,0,0)}),(22,{"Tail1":(0,0,.64),"Tail2":(0,0,.43),"Spine2":(0,0,.27)}),(40,Z)])
clip("Ambush",[(1,{"Head":(.20,0,0),"Spine3":(.14,0,0),"Tail2":(0,0,.2)}),(16,{"Neck1":(-.31,0,0),"Jaw":(-.60,0,0)}),(24,{"Head":(.25,0,0)}),(42,Z)])
clip("Hit",[(1,Z),(8,{"Head":(-.18,0,.21),"Tail1":(0,0,-.22),"Tail2":(0,0,.26)}),(23,Z)])
clip("Death",[(1,Z),(16,{"Hips":(0,.31,-.17),"Spine3":(.12,.32,0)}),(42,{"Root":(0,.33,0),"Neck1":(.20,0,-.27),"Jaw":(-.11,0,0),"Tail2":(0,0,-.36)})])
S.frame_set(1)
for p in rig.pose.bones:p.rotation_euler=(0,0,0)
bpy.ops.object.select_all(action="DESELECT");rig.select_set(True);m.select_set(True)
opts=dict(filepath=str(dst),export_format="GLB",use_selection=True,export_animations=True,export_animation_mode="NLA_TRACKS",export_force_sampling=True,export_yup=True)
props=set(bpy.ops.export_scene.gltf.get_rna_type().properties.keys());bpy.ops.export_scene.gltf(**{k:v for k,v in opts.items() if k in props})
if len(args)>1:
 bpy.ops.object.camera_add(location=(6.2,4.7,3.25));c=bpy.context.object;c.rotation_euler=(Vector((0,-.35,.48))-c.location).to_track_quat("-Z","Y").to_euler();c.data.type="ORTHO";c.data.ortho_scale=5.1;S.camera=c
 S.render.engine="BLENDER_WORKBENCH";S.render.resolution_x=850;S.render.resolution_y=620;S.render.resolution_percentage=100
 S.display.shading.light="STUDIO";S.display.shading.studio_light="paint.sl";S.display.shading.color_type="MATERIAL";S.display.shading.show_cavity=True;S.display.shading.cavity_type="BOTH";S.display.shading.background_type="WORLD";S.world.color=(.07,.082,.074)
 S.render.filepath=str(Path(args[1]));bpy.ops.render.render(write_still=True)
