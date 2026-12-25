import bpy,json,pathlib,math,os
from mathutils import Vector
D=pathlib.Path(os.environ['LISBON_GOWN_OUTPUT']);src=pathlib.Path(os.environ['LISBON_GOWN_SOURCE'])
allgeo={};rest={}
for k in ['body','arms','legs','feet']:
 bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(src/f'female_peasant_{k}.glb'));a=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE');a.data.pose_position='REST';bpy.context.view_layer.update()
 rest[k]={b.name:tuple(tuple(r) for r in b.matrix_local) for b in a.data.bones}
 geo=[];for_module=[]
 for o in bpy.context.scene.objects:
  if o.type!='MESH' or not any(m.type=='ARMATURE' for m in o.modifiers):continue
  ev=o.evaluated_get(bpy.context.evaluated_depsgraph_get());m=ev.to_mesh();m.calc_loop_triangles()
  P=[tuple(ev.matrix_world@v.co) for v in m.vertices];P=[(x,z,-y) for x,y,z in P];F=[tuple(t.vertices) for t in m.loop_triangles]
  G=[[(o.vertex_groups[g.group].name,g.weight) for g in vv.groups] for vv in o.data.vertices]
  if len(G)!=len(P):raise RuntimeError('vertex count mismatch')
  for_module.append({'p':P,'f':F,'g':G})
  ev.to_mesh_clear()
 allgeo[k]=for_module
# true triangle-plane segments not nearest vertex sample; return physical cross-section extents
def sect(parts,axis,v,gate=None):
 points=[]
 for part in parts:
  p=part['p']
  for f in part['f']:
   q=[p[i] for i in f]
   for a,b in zip(q,(q[1],q[2],q[0])):
    a0=a[axis]-v;b0=b[axis]-v
    if a0*b0>0 or abs(a0-b0)<1e-10:continue
    t=a0/(a0-b0);r=tuple(a[i]+t*(b[i]-a[i]) for i in range(3))
    if gate is None or gate(r):points.append(r)
 if not points:return None
 return {'points':len(points),'min':[min(p[i] for p in points) for i in range(3)],'max':[max(p[i] for p in points) for i in range(3)]}
sections={'torso':[],'arm':[],'leg':[]}
for y in [.94,1.,1.05,1.10,1.15,1.20,1.25,1.30,1.35,1.40,1.45,1.50,1.54]:
 x=sect(allgeo['body'],1,y,lambda q:abs(q[0])<.265 if y<1.39 else abs(q[0])<.24);sections['torso'].append({'y':y,'section':x})
for x in [.20,.23,.26,.29,.32,.36,.40,.44,.48,.52,.56,.60,.64,.68,.70]:
 sections['arm'].append({'x':x,'section':sect(allgeo['body']+allgeo['arms'],0,x,lambda q:q[1]>1.30)})
for y in [.42,.50,.60,.70,.80,.90,1.00]:
 sections['leg'].append({'y':y,'section':sect(allgeo['legs']+allgeo['feet'],1,y)})
diff={}
for k in ['arms','legs','feet']:
 diff[k]=max(abs(rest['body'][n][i][m]-rest[k][n][i][m]) for n in rest['body'] for i in range(4) for m in range(4))
(D/'sections.json').write_text(json.dumps({'sections':sections,'bone_rest_matrix_max_abs_difference_vs_torso':diff},indent=2));(D/'donor_geometry.json').write_text(json.dumps(allgeo,separators=(',',':')));print('bone rest differences',diff);print(sections)
