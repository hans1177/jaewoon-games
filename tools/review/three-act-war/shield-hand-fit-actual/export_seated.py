import bpy,json,ast
from pathlib import Path
P=Path(__file__).parent
D=json.load(open(P/'fitted_hand_v11_seated.json'));N=json.load(open(P/'fitted_anatomy_v4.json'))
tree=ast.parse((P.parent/'shield-pbr-actual/wrapped_material_v10.py').read_text());hands=None
for x in tree.body:
 if isinstance(x,ast.Assign) and len(x.targets)==1 and isinstance(x.targets[0],ast.Name) and x.targets[0].id=='hands':hands=ast.literal_eval(x.value)
assert hands
tiles={}
for i,(key,poly) in enumerate(hands.items()):
 tiles[key]={'rect':[min(p[0] for p in poly)-10,299,max(p[0] for p in poly)+11,397],'offset':[1120+i*98,1024]}
def handuv(key,u,v):
 t=tiles[key];x0,y0,x1,y1=t['rect'];ox,oy=t['offset'];return ox+max(2,min(x1-x0-3,u-x0)),oy+max(2,min(y1-y0-3,v-y0))
for s in 'LR':
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 n='hand.'+s;part=D['parts'][n];neutral=N['parts'][n]['vertices'];m=bpy.data.meshes.new(n);m.from_pydata(part['vertices'],[],part['faces']);m.update()
 o=bpy.data.objects.new(n,m);bpy.context.collection.objects.link(o);layer=m.uv_layers.new(name='SourceUV')
 for p in m.polygons:
  p.use_smooth=True
  for j,li in enumerate(p.loop_indices):
   a=neutral[p.vertices[j]];xp=a[0]*333+325;zp=610-a[2]*333;key='hand'+('F' if p.normal.y<=0 else 'B')+s
   u,v=handuv(key,xp if p.normal.y<=0 else 1218-(xp-325),zp);layer.data[li].uv=(u/1536,1-v/1792)
 o.select_set(True);bpy.context.view_layer.objects.active=o
 # Full exact CC0 source hand topology for detail inspection. No reduction or
 # subdivision, no synthetic anatomy. Original projected albedo remains.
 bpy.ops.export_scene.gltf(filepath=str(P/(n+'.seated.glb')),export_format='GLB',use_selection=True,export_yup=True,export_texcoords=True,export_normals=True)
