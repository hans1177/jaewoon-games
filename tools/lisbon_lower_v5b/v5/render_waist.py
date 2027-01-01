import bpy,pathlib,json,os,math
from mathutils import Vector,Matrix
D=pathlib.Path(os.environ['LISBON_RESUME'])
bpy.ops.wm.open_mainfile(filepath=str(D/'v5/candidate/fit_scene.blend'))
srcmats={o.name:o.data.materials[0] for o in bpy.context.scene.objects if o.type=='MESH' and o.name.startswith('Female_Peasant')}
wool=next(m for m in bpy.data.materials if m.name=='Earth wool - muted brown')
hem=next(m for m in bpy.data.materials if m.name=='Turned hem - earth wool')
for o in list(bpy.context.scene.objects):bpy.data.objects.remove(o,do_unlink=True)
def getframes(f,target):
 meta=None
 for l in f.open():
  a=json.loads(l)
  if meta is None:meta=a['meshes']
  if a['frame']==target:return meta,a['meshes']
 raise ValueError(target)
for col,(name,target,ang) in enumerate([('v4c',204,math.pi),('v5',240,math.pi),('v4c',204,math.pi/2),('v5',240,math.pi/2)]):
 meta,parts=getframes(D/name/'actual_movement.ndjson',target);rot=Matrix.Rotation(ang,3,'Z')
 for i,p in enumerate(parts):
  vs=[rot@Vector(v)+Vector(((col-1.5)*.55,0,0)) for v in p['verts']]
  f=meta[i]['faces'];uvs=meta[i]['uv'];m=bpy.data.meshes.new(p['name']);m.from_pydata(vs,[],f);m.update()
  o=bpy.data.objects.new(p['name'],m);bpy.context.collection.objects.link(o)
  m.materials.append(srcmats.get(p['name'],wool if i==4 else hem))
  if meta[i].get('color'):
   cc=m.color_attributes.new(name='Color',type='FLOAT_COLOR',domain='POINT')
   for dst,val in zip(cc.data,meta[i]['color']):dst.color=val
   m.color_attributes.active_color=cc
  uv=m.uv_layers.new(name='UVMap')
  for poly in m.polygons:
   poly.use_smooth=True
   for li in poly.loop_indices:uv.data[li].uv=uvs[m.loops[li].vertex_index]
scene=bpy.context.scene
scene.render.engine='CYCLES';scene.cycles.samples=40;scene.cycles.use_denoising=False
scene.render.resolution_x=1800;scene.render.resolution_y=650;scene.render.resolution_percentage=100
scene.world=bpy.data.worlds.new('Neutral studio');scene.world.color=(.18,.18,.18)
scene.view_settings.view_transform='AgX'
def look_at(o,p):o.rotation_euler=(Vector(p)-o.location).to_track_quat('-Z','Y').to_euler()
def area(n,loc,power,size):
 d=bpy.data.lights.new(n,'AREA');d.energy=power;d.shape='DISK';d.size=size;o=bpy.data.objects.new(n,d);scene.collection.objects.link(o);o.location=loc;look_at(o,(0,0,1.0))
area('Key',(-3,-4,5),730,4);area('Fill',(3,-2,3),460,3);area('Rim',(0,3,3),480,3)
cd=bpy.data.cameras.new('Waist proof');c=bpy.data.objects.new('Waist proof',cd);scene.collection.objects.link(c);scene.camera=c;c.location=(0,-5,1.03);look_at(c,(0,0,1.03));cd.type='ORTHO';cd.ortho_scale=2.40
scene.render.image_settings.file_format='PNG';scene.render.filepath=str(D/'v5/waist_back_side_comparison.png')
bpy.ops.render.render(write_still=True)
