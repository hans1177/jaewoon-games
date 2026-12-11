"""Author textured details for actual ship/building materials, preserving existing mapped surfaces."""
import math, os, sys
from pathlib import Path
import bpy
D=Path(__file__).resolve().parent
W=Path(os.environ.get('MARE_MODEL_WORKSPACE',D.parent.parent))
objs=[('caravel',W/'ship18009-test/out/models/caravel-refit-basic-p0.glb'),('pirogue',W/'ship18009-test/out/models/pirogue-refit-basic-p0.glb'),('ashlar-house',W/'house2-fix/final.glb')]
pal={'sail':((.70,.60,.43),.77,0),'rope':((.37,.26,.14),.88,0),'iron':((.17,.19,.20),.56,.72),'wood':((.32,.17,.08),.68,0),'bronze':((.39,.23,.075),.44,.75),'plaster':((.63,.57,.45),.86,0)}
def maps(key):
 color,rough,metal=pal[key]; n=128;base=[];normal=[];orm=[]
 for y in range(n):
  for x in range(n):
   a=2*math.pi*x/n;b=2*math.pi*y/n
   if key=='sail': h=.015*math.sin(24*a)+.018*math.cos(23*b);dx=.07*math.cos(24*a);dy=-.08*math.sin(23*b)
   elif key=='rope': h=.08*math.sin(12*(a+b));dx=.15*math.cos(12*(a+b));dy=dx
   elif key=='wood': h=.08*math.sin(16*a+1.6*math.sin(b))+.035*math.cos(39*a+b);dx=.1*math.cos(16*a+1.6*math.sin(b));dy=.02*math.cos(b)
   else: h=.04*math.sin(24*a+23*b)*math.sin(13*a-8*b);dx=.055*math.cos(24*a+23*b);dy=.055*math.sin(13*a-8*b)
   base.extend([max(0,min(1,c*(.91+h+.07*math.sin(3*a+2*b)))) for c in color]+[1])
   nlen=math.sqrt(1+dx**2+dy**2)
   normal.extend([.5-dx/(2*nlen),.5-dy/(2*nlen),.5+1/(2*nlen),1])
   orm.extend([1,max(0,min(1,rough+h*.45)),metal,1])
 results=[]
 for suffix,pix in [('color',base),('normal',normal),('orm',orm)]:
  img=bpy.data.images.new(key+'_'+suffix,n,n,alpha=False)
  if suffix!='color':img.colorspace_settings.name='Non-Color'
  img.pixels.foreach_set(pix)
  img.filepath_raw=str(D/(key+'_'+suffix+'.png'));img.file_format='PNG';img.save();img.pack()
  results.append(img)
 return results
for label,file in objs:
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 bpy.ops.import_scene.gltf(filepath=str(file))
 cache={}
 for obs in bpy.context.scene.objects:
  if obs.type!='MESH':continue
  if not obs.data.uv_layers:
   uv=obs.data.uv_layers.new(name='PBR')
   for f in obs.data.polygons:
    ns=list(map(abs,f.normal));ax=max(range(3),key=lambda a:ns[a]);ids=[i for i in range(3) if i!=ax]
    for l in f.loop_indices:
     p=obs.data.vertices[obs.data.loops[l].vertex_index].co
     uv.data[l].uv=(p[ids[0]],p[ids[1]])
  for mat in obs.data.materials:
   if not mat or ("mat",mat.name) in cache:continue
   mat.use_nodes=True;nodes=mat.node_tree.nodes;links=mat.node_tree.links;b=next(j for j in nodes if j.type=='BSDF_PRINCIPLED')
   if b.inputs['Normal'].is_linked:continue
   name=mat.name.lower(); key='sail' if 'sail' in name else 'rope' if ('rope' in name or 'rig' in name) else 'bronze' if ('bronze' in name or 'gold' in name) else 'iron' if ('iron' in name or 'black' in name) else 'wood' if any(k in name for k in ('wood','seam','pale','red')) else 'plaster'
   xx=maps(key) if key not in cache else cache[key]
   cache[key]=xx;cache[("mat",mat.name)]=True
   def node(i):
    t=nodes.new('ShaderNodeTexImage');t.image=xx[i];return t
   if not b.inputs['Base Color'].is_linked:links.new(node(0).outputs['Color'],b.inputs['Base Color'])
   normal=nodes.new('ShaderNodeNormalMap');normal.inputs['Strength'].default_value=.42
   links.new(node(1).outputs['Color'],normal.inputs['Color']);links.new(normal.outputs[0],b.inputs['Normal'])
   sep=nodes.new('ShaderNodeSeparateColor');links.new(node(2).outputs['Color'],sep.inputs[0])
   links.new(sep.outputs['Green'],b.inputs['Roughness']);links.new(sep.outputs['Blue'],b.inputs['Metallic'])
 bpy.ops.export_scene.gltf(filepath=str(D/(label+'.glb')),export_format='GLB')
