import bpy,json,os,pathlib
from mathutils import Vector,Matrix
P=pathlib.Path(__file__).parent;D=json.loads((P/'fit.json').read_text());src=os.environ['INPUT_GLB'];lab=os.environ['LABEL'];side=os.environ.get('SIDE','L');d=D[side];A=Matrix(d['basis']);origin=Vector(d['origin']);up=A.col[0].normalized();normal=A.col[2].normalized()*d['palm_facing_sign'];center=origin+up*.046
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False);bpy.ops.import_scene.gltf(filepath=str(pathlib.Path(src).resolve()));s=bpy.context.scene
for o in s.objects:
 if o.animation_data:
  o.animation_data.action=None
  for t in o.animation_data.nla_tracks:t.mute=True
 if o.type=='ARMATURE':
  for b in o.pose.bones:b.matrix_basis.identity()
 if o.type=='MESH':o.hide_render=not(o.name.startswith('CC0 neutral finger review') and o.name.endswith(side))
s.frame_set(1);bpy.context.view_layer.update();bpy.ops.object.camera_add();cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=.156;s.camera=cam
lights=[]
for pow,size in [(1.05,.25),(.55,.22),(.35,.20)]:
 bpy.ops.object.light_add(type='AREA');o=bpy.context.object;o.data.energy=pow;o.data.shape='DISK';o.data.size=size;lights.append(o)
s.render.engine='CYCLES';s.cycles.device='CPU';s.cycles.samples=48;s.cycles.use_denoising=False;s.render.threads_mode='FIXED';s.render.threads=4;s.world.use_nodes=True;s.world.node_tree.nodes['Background'].inputs[0].default_value=(.32,.32,.32,1);s.world.node_tree.nodes['Background'].inputs[1].default_value=.43;s.view_settings.view_transform='AgX';s.view_settings.exposure=0;s.render.resolution_x=500;s.render.resolution_y=590;s.render.resolution_percentage=100
for title,n in [('palm',normal),('dorsal',-normal),('threequarter',(-normal+A.col[1]*.65).normalized())]:
 if lab=='old' and title=='threequarter':continue
 right=up.cross(n).normalized();cam.location=center+n*.5;cam.rotation_euler=Matrix((right,up,n)).transposed().to_euler()
 for o,v in zip(lights,[n*.30-right*.2+up*.20,n*.23+right*.25,-n*.15+up*.23]):o.location=center+v;o.rotation_euler=(center-o.location).to_track_quat('-Z','Y').to_euler()
 s.render.filepath=str(P/f'{lab}_{side}_{title}_v2.png');bpy.ops.render.render(write_still=True)
