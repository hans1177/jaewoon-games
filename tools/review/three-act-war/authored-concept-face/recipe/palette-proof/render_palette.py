"""Actual Blender render and static review export; no game registration."""
import bpy,sys,math,json,hashlib
from mathutils import Vector
from pathlib import Path
P=Path(__file__).parent;ROOT=P.parent;sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
assert sha(ROOT/'head_m.glb')=='55d1e522a69a2adf04252229f6a285c61c15b38ab323f764f3675fea3c430231'
rec=json.loads((P/'palette_receipt.json').read_text());assert sha(ROOT/'fitted_jaw_only.json')==rec['jaw_geometry_sha256'];assert sha(ROOT/'source_uv.json')==rec['original_uv_sha256'];assert sha(P/'analytic_iris_uv.png')==rec['generated_analytic_texture_sha256']
data=json.loads((ROOT/'fitted_jaw_only.json').read_text());orig=json.loads((ROOT/'mesh_source.json').read_text());uvs=json.loads((ROOT/'source_uv.json').read_text())
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(ROOT/'head_m.glb'))
names=['SuperHero_Male','Eyes','Eyebrows'];obs=[]
def lin(x):
 t=x/255;return t/12.92 if t<=.04045 else ((t+.055)/1.055)**2.4
for o in bpy.context.scene.objects:
 if o.type=='MESH' and o.name not in names:o.hide_render=True
for name in names:
 o=bpy.data.objects[name];m=o.data;m.calc_loop_triangles();assert [list(o.matrix_world@x.co) for x in m.vertices]==orig[name]['vertices'];assert [list(t.vertices) for t in m.loop_triangles]==orig[name]['triangles']
 old_uv=[[[float(x) for x in z.data[i].uv] for i in range(len(m.loops))] for z in m.uv_layers]
 assert [[list(m.uv_layers[0].data[i].uv) for i in t.loops] for t in m.loop_triangles]==uvs[name]['uv']
 world=o.matrix_world.copy();o.parent=None;o.matrix_world=world
 for mod in list(o.modifiers):o.modifiers.remove(mod)
 for v,pt in zip(m.vertices,data[name]['vertices']):v.co=o.matrix_world.inverted()@Vector(pt)
 m.update();m.materials.clear();mat=bpy.data.materials.new({'SuperHero_Male':'Skin_ContinuousSourcePalette','Eyes':'Eyes_AuthoredAnalyticIris','Eyebrows':'Brow_Lash_SourcePalette'}[name]);mat.use_nodes=True;bs=mat.node_tree.nodes.get('Principled BSDF');bs.inputs['Metallic'].default_value=0.;m.materials.append(mat)
 if name=='Eyes':
  tex=mat.node_tree.nodes.new('ShaderNodeTexImage');tex.image=bpy.data.images.load(str(P/'analytic_iris_uv.png'));tex.extension='REPEAT';tex.interpolation='Linear';uvn=mat.node_tree.nodes.new('ShaderNodeUVMap');uvn.uv_map=m.uv_layers[0].name;mat.node_tree.links.new(uvn.outputs['UV'],tex.inputs['Vector']);mat.node_tree.links.new(tex.outputs['Color'],bs.inputs['Base Color']);bs.inputs['Roughness'].default_value=.28;bs.inputs['Specular IOR Level'].default_value=.4
 elif name=='Eyebrows':
  bs.inputs['Base Color'].default_value=tuple(lin(x) for x in rec['brow_srgb'])+(1,);bs.inputs['Roughness'].default_value=.78
 else:
  bs.inputs['Base Color'].default_value=tuple(lin(x) for x in rec['skin_srgb'])+(1,);bs.inputs['Roughness'].default_value=.66
 for f in m.polygons:f.use_smooth=True
 assert old_uv==[[[float(x) for x in z.data[i].uv] for i in range(len(m.loops))] for z in m.uv_layers];obs.append(o)
# Static independent review geometry only, not rig, original/source and hand untouched.
bpy.ops.object.select_all(action='DESELECT')
for o in obs:o.select_set(True)
bpy.context.view_layer.objects.active=obs[0]
bpy.ops.export_scene.gltf(filepath=str(P/'authored_palette_review.glb'),export_format='GLB',use_selection=True,export_animations=False,export_skins=False,export_texcoords=True,export_normals=True)
scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.device='CPU';scene.cycles.samples=48;scene.cycles.use_denoising=False;scene.render.threads_mode='FIXED';scene.render.threads=4
scene.world=bpy.data.worlds.new('World');scene.world.use_nodes=True;bg=scene.world.node_tree.nodes['Background'];bg.inputs['Color'].default_value=(.25,.25,.25,1);bg.inputs['Strength'].default_value=.75;scene.view_settings.view_transform='Standard';scene.render.resolution_x=724;scene.render.resolution_y=724;scene.render.resolution_percentage=100
center=Vector((0,0,1.666));S=133/(2*.0337761);z0=1.69857204
def look(o,t):o.rotation_euler=(t-o.location).to_track_quat('-Z','Y').to_euler()
for vec,pow,size in [((3,-2,3),25,.85),((2,3,1),15,.85),((-3,1,3),20,.85)]:
 bpy.ops.object.light_add(type='AREA',location=center+Vector(vec)*.4);l=bpy.context.object;l.data.energy=pow;l.data.shape='DISK';l.data.size=size;look(l,center)
bpy.ops.object.camera_add();cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=724/S;scene.camera=cam
for name in ['front','threequarter','side']:
 if name=='front':
  t=Vector(((362-381.5)/S,0,z0-(362-289)/S));cam.location=t+Vector((0,-3,0))
 elif name=='side':
  t=Vector((0,-(362-336)/S,z0-(362-280)/S));cam.location=t+Vector((-3,0,0))
 else:
  t=center;cam.location=t+Vector((2,-2,0))
 look(cam,t);scene.render.filepath=str(P/('palette_'+name+'.png'));bpy.ops.render.render(write_still=True)
output={'status':'STATIC_REVIEW_HOLD','glb_sha256':sha(P/'authored_palette_review.glb'),'jaw_geometry_sha256':rec['jaw_geometry_sha256'],'all_original_uv_layers_unchanged_before_export':True,'original_skin_ear_eye_brow_geometry_preserved_relative_to_jaw_candidate':True,'render_engine':'Blender 4.3.2 Cycles CPU 48 samples','render_hashes':{name:sha(P/('palette_'+name+'.png')) for name in ['front','threequarter','side']},'limits':'Static isolated 3 surfaces only; no hair, accepted motion, hand modification, game, device/native4.3 or likeness acceptance.'}
(P/'render_receipt.json').write_text(json.dumps(output,indent=2)+'\n')
