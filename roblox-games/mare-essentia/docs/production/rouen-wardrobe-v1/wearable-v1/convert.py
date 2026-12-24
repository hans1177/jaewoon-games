"""Blender FBX preparation from official Roblox cage topology. Studio fitting still required."""
import bpy, math, json, os, sys
from mathutils import Vector
from pathlib import Path
out=Path(__file__).resolve().parent
fit=out.parent
template=Path(os.environ['MARE_ROBLOX_CAGE_FBX'])
exec((fit/'fit.py').read_text().split('for src in sorted')[0].replace('D=Path(__file__).resolve().parent','D=fit'))
def reset():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def ramp(t,a,b):
 return max(0,min(1,(t-a)/(b-a)))
keys={'joseon-m':'korea_m','joseon-f':'korea_f','edo-m':'japan_m','edo-f':'japan_f','ming-m':'china_m','ming-f':'china_f'}
inputs=[(keys[p.stem],p) for p in (fit/'east-six').glob('*.glb')] + [(p.stem,p) for p in (fit/'national-v2'/'garments').glob('*.glb')]
reports=[]
for key,src in sorted(inputs):
 reset()
 bpy.ops.import_scene.gltf(filepath=str(src))
 meshes=[o for o in bpy.context.scene.objects if o.type=='MESH' and not o.name.startswith('Icosphere')]
 rigs=[o for o in bpy.context.scene.objects if o.type=='ARMATURE']
 for rig in rigs:bpy.data.objects.remove(rig,do_unlink=True)
 rig=skeleton()
 for o in meshes:
  for m in list(o.modifiers):
   if m.type=='ARMATURE':o.modifiers.remove(m)
  o.vertex_groups.clear()
  # Project missing UVs cylindrically per render section. Imported cuffs/details keep authored UVs.
  if not o.data.uv_layers:
   uv=o.data.uv_layers.new(name='UVMap')
   coords=[o.matrix_world @ v.co for v in o.data.vertices]
   lo,hi=min(v.z for v in coords), max(v.z for v in coords)
   mid=(min(v.x for v in coords)+max(v.x for v in coords))/2
   for poly in o.data.polygons:
    entries=[(l,coords[o.data.loops[l].vertex_index]) for l in poly.loop_indices]
    us=[.5+math.atan2(v.y,v.x-mid)/math.tau for l,v in entries]
    wrap=max(us)-min(us)>.5
    for (l,v),u in zip(entries,us):
     uv.data[l].uv=(u+1 if wrap and u<.5 else u,(v.z-lo)/max(.00001,hi-lo))
  attach(o,rig)
 bpy.ops.object.select_all(action='DESELECT')
 for o in meshes:o.select_set(True)
 bpy.context.view_layer.objects.active=meshes[0]
 bpy.ops.object.join()
 render=bpy.context.object
 base='outfit_captain_'+key
 render.name=base;render.data.name=base
 old=set(bpy.context.scene.objects)
 bpy.ops.import_scene.fbx(filepath=str(template))
 cages=[o for o in bpy.context.scene.objects if o not in old and o.type=='MESH' and 'Cage' in o.name]
 assert len(cages)==2
 positions=[render.matrix_world@v.co for v in render.data.vertices]
 skirt=key in ('korea_f','china_f','japan_f','venice','ottoman','malabar','china_m')
 measure=[]
 for o in cages:
  is_outer='OuterCage' in o.name
  M=o.matrix_world.copy()
  o.parent=None
  from mathutils import Matrix
  o.matrix_world=Matrix.Identity(4)
  o.name=base+('_OuterCage' if is_outer else '_InnerCage');o.data.name=o.name
  assert len(o.data.vertices)==1358 and len(o.data.uv_layers)==1
  for v in o.data.vertices:
   x,y,z=M@v.co
   # Official template in +Y back coordinates and mostly A-pose. Conform both cages to this game's narrower source pose.
   arm=ramp(abs(x),.48,.94)*ramp(z,-.75,-.37)
   z=(z+2.98)*.39-.33
   x0=x*.40
   if arm>.001:
    x0=x0*(1-.33*arm)
    z+=.23*arm
   y=(y+.085)*.54
   if is_outer:
    expand=1.19
    # Leave room for the skirt volume while retaining matching template indices and UVs.
    if skirt and z<.89:expand+=.45*(1-ramp(z,.16,.91))
    x0*=expand
    y*=1.22
    z=.79+(z-.79)*1.040
   v.co=(x0,y,z)
  measure.append([o.name,len(o.data.vertices),len(o.data.uv_layers)])
 bpy.ops.object.select_all(action='DESELECT')
 for o in [render,rig,*cages]:o.select_set(True)
 dest=out/(base+'.fbx')
 bpy.ops.export_scene.fbx(filepath=str(dest),use_selection=True,object_types={'MESH','ARMATURE'},
   axis_forward='-Z',axis_up='Y',add_leaf_bones=False,bake_anim=False,apply_unit_scale=True)
 reports.append({'source':src.name,'file':dest.name,'renderVertices':len(render.data.vertices),'cages':measure,'studio':'not_imported'})
(out/'conversion-report.json').write_text(json.dumps(reports,indent=2))

