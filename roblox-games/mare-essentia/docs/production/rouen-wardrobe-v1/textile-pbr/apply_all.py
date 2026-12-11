import bpy, math
from pathlib import Path
D=Path(__file__).resolve().parent
src=D.parent/'mare-captain-fit'/'east-six'
if not src.is_dir(): src=D.parent/'east-six'
root=src.parent
out=D/'fitted-all';out.mkdir(exist_ok=True)
coats=dict.fromkeys(('england','france','portugal'),'naval-wool')
coats.update(dict.fromkeys(('netherlands','spain','new_spain','swahili','malabar'),'linen-doublet'))
coats.update(dict.fromkeys(('denmark','sweden'),'winter-felt'))
coats.update(dict.fromkeys(('venice','ottoman'),'venetian-brocade'))
sources=[(g, f) for g,d in [('east-six',src),('garments',root/'national-v2'/'garments'),('extras',root/'national-v2'/'extras')] for f in sorted(d.glob('*.glb'))]
assert len(sources)==78
for group,f in sources:
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 bpy.ops.import_scene.gltf(filepath=str(f))
 if group=='east-six': fabric={'joseon':'joseon-hemp','edo':'edo-indigo','ming':'ming-silk'}[f.stem.split('-')[0]]
 elif group=='garments': fabric=coats[f.stem]
 elif '_shoe_' in f.stem: fabric='deck-leather'
 elif f.stem.endswith('_hat'): fabric='hat-felt'
 else: fabric='deck-leather'
 n=bpy.data.images.load(str(D/fabric/'normal_gl.png'),check_existing=True); n.colorspace_settings.name='Non-Color'
 orm=bpy.data.images.load(str(D/fabric/'gltf_orm.png'),check_existing=True);orm.colorspace_settings.name='Non-Color'
 for obj in bpy.context.scene.objects:
  if obj.type!='MESH' or any(token in obj.name.lower() for token in ('collar','ribbon','knot','collar','seam','tie','edge','icosphere')): continue
  if not obj.data.uv_layers:
   uv=obj.data.uv_layers.new(name='UVMap')
   pts=[obj.matrix_world @ v.co for v in obj.data.vertices]
   xlo=min(v.x for v in pts);xhi=max(v.x for v in pts); mid=(xlo+xhi)/2
   for poly in obj.data.polygons:
    pairs=[(l,pts[obj.data.loops[l].vertex_index]) for l in poly.loop_indices]
    us=[.5+math.atan2(v.y,v.x-mid)/math.tau for l,v in pairs]; seam=max(us)-min(us)>.5
    for (l,v),u in zip(pairs,us):
     uv.data[l].uv=((u+1 if seam and u<.5 else u)/2,v.z/1.05)
  for i,source in enumerate(list(obj.data.materials)):
   if not source:continue
   m=source.copy();obj.data.materials[i]=m;m.use_nodes=True
   nd=m.node_tree.nodes;ln=m.node_tree.links;b=next(j for j in nd if j.type=='BSDF_PRINCIPLED')
   # Preserve source dye. Metal adjusts only on separately named charm insets.
   sourceN,sourceORM=n,orm
   if group=='extras' and 'charm inset' in obj.name.lower():
    sourceN=bpy.data.images.load(str(D/'soft-brass'/'normal_gl.png'),check_existing=True);sourceN.colorspace_settings.name='Non-Color'
    sourceORM=bpy.data.images.load(str(D/'soft-brass'/'gltf_orm.png'),check_existing=True);sourceORM.colorspace_settings.name='Non-Color'
   tx=nd.new('ShaderNodeTexImage');tx.image=sourceN
   nm=nd.new('ShaderNodeNormalMap');nm.inputs['Strength'].default_value=.31
   ln.new(tx.outputs['Color'],nm.inputs['Color']);ln.new(nm.outputs['Normal'],b.inputs['Normal'])
   t=nd.new('ShaderNodeTexImage');t.image=sourceORM;t.label='glTF packed cloth roughness/metalness'
   sep=nd.new('ShaderNodeSeparateColor');ln.new(t.outputs['Color'],sep.inputs['Color'])
   ln.new(sep.outputs['Green'],b.inputs['Roughness']);ln.new(sep.outputs['Blue'],b.inputs['Metallic'])
 (out/group).mkdir(exist_ok=True)
 bpy.ops.export_scene.gltf(filepath=str(out/group/f.name),export_format='GLB',export_yup=True)
