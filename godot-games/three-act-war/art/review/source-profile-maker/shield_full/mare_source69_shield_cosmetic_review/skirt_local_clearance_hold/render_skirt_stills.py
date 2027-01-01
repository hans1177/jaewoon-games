import bpy,pathlib,math,hashlib,json
from mathutils import Vector,Matrix
R=pathlib.Path(__file__).parent;P=R.parent/'mare-full-source-review';O=P/'equipped';src=R/'skirt_morph_stills_review.glb';assert hashlib.sha256(src.read_bytes()).hexdigest()=='2fe4795574052771e02d2f482219a444b8466440d2d2d5a0f0218b8c39ffa4a2'
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(src));s=bpy.context.scene;rig=next(o for o in s.objects if o.type=='ARMATURE')
for o in s.objects:
 if o.animation_data:
  o.animation_data.action=None
  for tr in o.animation_data.nla_tracks:tr.mute=True
 if o.type=='ARMATURE':
  for b in o.pose.bones:b.matrix_basis.identity()
# Existing pinned Human.CLOTH.soldier + native boots_tall default selected. Material is a Blender approximation, NOT runtime shader output.
keep={'body','eyes','lashes','brow','hair_short02','doublet','jerkin','jerkin_skirt','jerkin_trim','buttons','hose','belt','buckle','pouch','boots_tall','boot_strap','boot_buckle'}
pal={'doublet':((.095,.18,.32),'fab_linen_dif.jpg',9,.80),'jerkin':((.10,.155,.235),'fab_leather_dif.jpg',.6,.60),'jerkin_skirt':((.10,.155,.235),'fab_leather_dif.jpg',.6,.60),'jerkin_trim':((.58,.36,.13),'fab_leather_dif.jpg',1,.57),'buttons':((.64,.42,.17),None,1,.39),'hose':((.13,.14,.17),'fab_linen_dif.jpg',9,.82),'belt':((.10,.055,.03),'fab_leather_dif.jpg',1,.7),'pouch':((.14,.075,.04),'fab_leather_dif.jpg',1,.7),'boot_strap':((.085,.045,.025),'fab_leather_dif.jpg',1,.7),'buckle':((.54,.35,.15),None,1,.48),'boot_buckle':((.62,.43,.17),None,1,.36),'boots_tall':((1,1,1),'boot_tall.jpg',1,.62),'body':((.48*1.32,.44*1.32,.40*1.32),'skin_m_light.jpg',1,.68),'eyes':((.80,.86,.90),'eye_brown.jpg',1,.08),'hair_short02':((.105,.062,.038),'hair_short02.png',1,.7),'brow':((.09,.053,.032),'brow_m.png',1,.75),'lashes':((.02,.015,.012),'lash_m.png',1,.75)}
shown=[]
for o in s.objects:
 if o.type!='MESH':continue
 o.hide_render=o.name not in keep
 if o.name not in keep:continue
 shown.append(o.name);col,tex,scale,rough=pal[o.name];m=bpy.data.materials.new('Source presentation approximation: '+o.name);m.use_nodes=True;nd=m.node_tree.nodes;lk=m.node_tree.links;bs=nd.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*col,1);bs.inputs['Roughness'].default_value=rough
 if o.name in ('buckle','boot_buckle','buttons'):bs.inputs['Metallic'].default_value=.55
 if tex is not None:
  t=nd.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(P/'tex'/tex),check_existing=True);t.extension='REPEAT'
  if scale!=1:
   uv=nd.new('ShaderNodeTexCoord');mapping=nd.new('ShaderNodeVectorMath');mapping.operation='SCALE';mapping.inputs[3].default_value=scale;lk.new(uv.outputs['UV'],mapping.inputs[0]);lk.new(mapping.outputs[0],t.inputs['Vector'])
  mix=nd.new('ShaderNodeMixRGB');mix.blend_type='MULTIPLY';mix.inputs[0].default_value=1;mix.inputs[2].default_value=(*col,1);lk.new(t.outputs['Color'],mix.inputs[1]);lk.new(mix.outputs[0],bs.inputs['Base Color'])
  if o.name in ('hair_short02','brow','lashes'):
   # Exact authored alpha, runtime procedural strand/tone shader is not reproduced.
   gt=nd.new('ShaderNodeMath');gt.operation='GREATER_THAN';gt.inputs[1].default_value=.35;lk.new(t.outputs['Alpha'],gt.inputs[0]);lk.new(gt.outputs[0],bs.inputs['Alpha'])
 o.data.materials.clear();o.data.materials.append(m)
assert set(shown)==keep,(shown,keep)
# Exact native original attachments: Godot basis columns and origin -> Blender world.
pose=json.loads((O/'native_pose.json').read_text());prop_roots={}
C=Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)))
for name,pin in [('mace','b455faff8cfe913c1c57c6204a71d92e1bff1a395a832b1a41ca433f11c0c539'),('shield','7be8f3b747f846aeab5bbce6424f6b58a9cc68fe66dfbf9785fc293f06abc2fc')]:
 path=P.parent/'mare-shield-style-review/arm_shield_navy_heraldic_native_uv_review.glb' if name=='shield' else P/f'arm_{name}.glb';assert hashlib.sha256(path.read_bytes()).hexdigest()==pin
 before=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(path));new=set(bpy.data.objects)-before;roots=[o for o in new if o.parent not in new];assert len(roots)==1
 world=pose['props'][name]['expected_world'];T=Matrix(((world[0][0],world[1][0],world[2][0],world[3][0]),(world[0][1],world[1][1],world[2][1],world[3][1]),(world[0][2],world[1][2],world[2][2],world[3][2]),(0,0,0,1)))
 roots[0].matrix_world=C@T@C.inverted();prop_roots[name]=roots[0]
 for ob in new:
  if ob.type!='MESH' or name=='shield':continue
  kind=ob.data.materials[0].name.split('.')[0];style={'iron':((.27,.262,.25),.48,.55),'wood':((.29,.178,.10),.76,0),'grip':((.10,.05,.03),.8,0)};col,r,m=style[kind]
  ma=bpy.data.materials.new(name+' existing '+kind+' presentation');ma.use_nodes=True;bs=ma.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*col,1);bs.inputs['Roughness'].default_value=r;bs.inputs['Metallic'].default_value=m;ob.data.materials.clear();ob.data.materials.append(ma)
def point(o,p):o.rotation_euler=(Vector(p)-o.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add();cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=2.23;s.camera=cam
for loc,pow,size in [((2,-4,4),250,4.0),((-3,-1,2),150,3.0),((1,3,3),180,3.0)]:
 bpy.ops.object.light_add(type='AREA',location=loc);o=bpy.context.object;o.data.energy=pow;o.data.shape='DISK';o.data.size=size;point(o,(0,0,.9))
bpy.ops.mesh.primitive_plane_add(size=30,location=(0,0,-.01087692));floor=bpy.context.object;m=bpy.data.materials.new('Measured source rest sole floor');m.use_nodes=True;m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(.18,.19,.21,1);m.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value=.85;floor.data.materials.append(m)
s.world=bpy.data.worlds.new('review');s.world.use_nodes=True;s.world.node_tree.nodes.get('Background').inputs['Color'].default_value=(.25,.25,.25,1);s.world.node_tree.nodes.get('Background').inputs['Strength'].default_value=.5;s.view_settings.view_transform='AgX';s.render.engine='CYCLES';s.cycles.device='CPU';s.cycles.samples=24;s.cycles.use_denoising=False;s.cycles.seed=3;s.render.threads_mode='FIXED';s.render.threads=3;s.render.resolution_x=680;s.render.resolution_y=820;s.render.resolution_percentage=100
# Review-only ground ticks: stationary markers show actual captured root displacement.
gm=bpy.data.materials.new('Review ground distance markers');gm.use_nodes=True;gm.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value=(.10,.11,.13,1);gm.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value=.9
for i in range(-4,14):
 bpy.ops.mesh.primitive_plane_add(size=1,location=(0,-i*.5,-.01045));ob=bpy.context.object;ob.scale=(1.75,.016,1);ob.data.materials.append(gm)
s.render.resolution_x=540;s.render.resolution_y=640;s.cycles.samples=12;s.render.threads=4;cam.data.ortho_scale=2.5
from mathutils.bvhtree import BVHTree
skirt=bpy.data.objects['jerkin_skirt'];ks=skirt.data.shape_keys.key_blocks;print('SKIRT KEYS',[k.name for k in ks],flush=True)
a=next(a for a in bpy.data.actions if a.name.startswith('source69_guard_overlay_capture_review_only'));rig.animation_data.action=a;rows=json.loads((R.parent/'mare-arm-overlay-review/overlay_motion_frames.json').read_text())['frames'];f0,f1=a.frame_range;assert len(rows)==154
shield_meshes=[o for o in prop_roots['shield'].children_recursive if o.type=='MESH'];assert len(shield_meshes)==2
from mathutils.bvhtree import BVHTree
def tree(o):
 dg=bpy.context.evaluated_depsgraph_get();ob=o.evaluated_get(dg);mesh=ob.to_mesh();verts=[ob.matrix_world@v.co for v in mesh.vertices];faces=[tuple(p.vertices) for p in mesh.polygons];ob.to_mesh_clear();return BVHTree.FromPolygons(verts,faces,all_triangles=False)
results=[]
for k in [81,145,153]:
 row=rows[k];root=C@Vector((*row['root'],1));s.frame_set(int(f0+k),subframe=f0+k-int(f0+k))
 for name,p in row['props_world_matrices'].items():prop_roots[name].matrix_world=C@Matrix(p)@C.inverted()
 offset=Vector(root[:3]);cam.location=offset+Vector((3.6,-5.6,1.25));point(cam,offset+Vector((0,0,.88)))
 for label in ['before','after']:
  for key in ks:
   if key.name.startswith('review_skirt_frame_'):key.value=0.
  if label=='after':ks[f'review_skirt_frame_{k}'].value=1.
  bpy.context.view_layer.update();st=tree(skirt);pairs=sum(len(st.overlap(tree(m))) for m in shield_meshes);results.append({'capture_frame':k,'variant':label,'actual_blender_overlap_pairs':pairs});print(k,label,pairs,flush=True);s.render.filepath=str(R/f'{label}_skirt_{k}.png');bpy.ops.render.render(write_still=True)
(R/'skirt-render-proof.json').write_text(json.dumps({'source_capture_sha':hashlib.sha256(src.read_bytes()).hexdigest(),'actual_same_camera':True,'rows':results},indent=2))
