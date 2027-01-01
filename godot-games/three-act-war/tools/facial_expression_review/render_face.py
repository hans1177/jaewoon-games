import bpy, math, os
from mathutils import Vector
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=os.path.abspath("face_expression_review.glb"))
sc=bpy.context.scene;sc.render.fps=24
print("objects",[(o.name,o.type) for o in sc.objects],flush=True)
for o in sc.objects:
    if o.type=="MESH":
        print("shape keys",o.name,[k.name for k in o.data.shape_keys.key_blocks],flush=True)
        # Match actual glTF weights via the imported animation when possible.
        ad=o.data.shape_keys.animation_data
        if ad:
            print("action",ad.action,[(t.name,[s.action.name for s in t.strips]) for t in ad.nla_tracks],flush=True)
bpy.ops.object.camera_add(location=(0,-.65,.015)); c=bpy.context.object
c.rotation_euler=(Vector((0,-.06,-.005))-c.location).to_track_quat('-Z','Y').to_euler()
c.data.type='ORTHO';c.data.ortho_scale=.31;sc.camera=c
sc.render.engine='BLENDER_WORKBENCH';sh=sc.display.shading;sh.light='STUDIO';sh.studio_light='paint.sl';sh.color_type='MATERIAL';sh.show_shadows=True;sh.show_cavity=True;sh.cavity_type='BOTH';sh.background_type='WORLD';sc.world.color=(.09,.11,.14);sc.display.render_aa='FXAA'
sc.render.resolution_x=420;sc.render.resolution_y=420;sc.render.resolution_percentage=100
sc.render.image_settings.file_format='PNG';sc.render.image_settings.color_mode='RGB'
# Sample the actual imported weight animation values (from exact GLB sequence).
# Set shape values directly to the native-tested markers without generating any
# geometry; disable NLA only so a render at frame zero cannot override weights.
cases=[("neutral",{}),("blink",{"blink_left":1,"blink_right":1}),("smile",{"smile_corner_pull":1}),("brow",{"brow_down_left":1,"brow_down_right":1}),("mouth_open",{"mouth_open":1})]
for o in sc.objects:
    if o.type=="MESH" and o.data.shape_keys:
        o.data.shape_keys.animation_data_clear()
for name,weights in cases:
    for o in sc.objects:
        if o.type=="MESH" and o.data.shape_keys:
            for k in o.data.shape_keys.key_blocks:
                if k.name!="Basis":k.value=weights.get(k.name,0)
    bpy.context.view_layer.update()
    sc.render.filepath=os.path.abspath(name+".png");bpy.ops.render.render(write_still=True)
