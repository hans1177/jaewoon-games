import bpy,bmesh,math,sys,json,hashlib,pathlib
from mathutils import Vector
from mathutils.bvhtree import BVHTree
args=sys.argv[sys.argv.index('--')+1:];raw,ret=map(pathlib.Path,args[:2]);assert hashlib.sha256(raw.read_bytes()).hexdigest()=='2447fd8ed5efb9ae163d079269353828c60e9e4dd3e858617444c48e28d15fd1'
def read_obj(p):
 v=[];f=[]
 for line in p.open():
  if line.startswith('v '):v.append(tuple(map(float,line.split()[1:4])))
  elif line.startswith('f '):f.append(tuple(int(x.split('/')[0])-1 for x in line.split()[1:]))
 return v,f
V,F=read_obj(raw);Q,G=read_obj(ret);assert len(V)==73655 and len(F)==147298
bpy.ops.wm.read_factory_settings(use_empty=True)
def mesh(name,v,f):
 m=bpy.data.meshes.new(name);m.from_pydata(v,[],f);m.update();o=bpy.data.objects.new(name,m);bpy.context.scene.collection.objects.link(o);return o
old=mesh('Original exact neural head',V,F);new=mesh('Instant Meshes candidate',Q,G)
def stats(o):
 bm=bmesh.new();bm.from_mesh(o.data);d={'vertices':len(bm.verts),'faces':len(bm.faces),'quads':sum(len(f.verts)==4 for f in bm.faces),'nonmanifold_edges':sum(not e.is_manifold for e in bm.edges),'boundary_edges':sum(e.is_boundary for e in bm.edges),'nonmanifold_vertices':sum(not v.is_manifold for v in bm.verts),'noncontiguous_edges':sum(not e.is_contiguous for e in bm.edges),'zero_area_faces':sum(f.calc_area()<1e-14 for f in bm.faces)};bm.free();return d
v=[Vector(x) for x in V];q=[Vector(x) for x in Q];a=BVHTree.FromPolygons(v,F,all_triangles=True);b=BVHTree.FromPolygons(q,G,all_triangles=False)
def dist(tree,vs):
 d=sorted(tree.find_nearest(x)[3] for x in vs);return {'p50':d[len(d)//2],'p95':d[int(len(d)*.95)],'p99':d[int(len(d)*.99)],'max':d[-1]}
lo=Vector([min(p[i] for p in v) for i in range(3)]);hi=Vector([max(p[i] for p in v) for i in range(3)]);center=(lo+hi)*.5;dim=max(hi-lo)
# Inspect published output topology without claiming facial geometry improvement.
r={'status':'HOLD_INSTANT_MESHES_RETOPOLOGY_REVIEW','raw_obj_sha256':hashlib.sha256(raw.read_bytes()).hexdigest(),'output_obj_sha256':hashlib.sha256(ret.read_bytes()).hexdigest(),'source':stats(old),'candidate':stats(new),'source_extent':dim,'candidate_to_raw_distance':dist(a,q),'raw_to_candidate_distance':dist(b,v),'visual_approval':False,'game_registration':False};print('RETOPO',r,flush=True);pathlib.Path('instant-geometry-receipt.json').write_text(json.dumps(r,indent=2));
mat=bpy.data.materials.new('Neutral head geometry review only');mat.use_nodes=True;bs=mat.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(.46,.46,.46,1);bs.inputs['Roughness'].default_value=.85
for o in (old,new):
 o.data.materials.append(mat)
 for f in o.data.polygons:f.use_smooth=True
scene=bpy.context.scene;scene.render.engine='CYCLES';scene.cycles.device='CPU';scene.cycles.samples=24;scene.cycles.use_denoising=False;scene.world=bpy.data.worlds.new('ReviewWorld');scene.world.use_nodes=True;bg=scene.world.node_tree.nodes['Background'];bg.inputs['Color'].default_value=(.25,.25,.25,1);bg.inputs['Strength'].default_value=.75;scene.view_settings.view_transform='Standard';scene.render.resolution_x=960;scene.render.resolution_y=960;scene.render.resolution_percentage=100;scene.render.image_settings.file_format='PNG';scene.render.film_transparent=False
def look(o):o.rotation_euler=(center-o.location).to_track_quat('-Z','Y').to_euler()
for vec,pow,size in [((3,-2,3),240,3.5),((2,3,1),160,3),((-3,1,3),180,3.5)]:
 bpy.ops.object.light_add(type='AREA',location=center+Vector(vec)*dim);l=bpy.context.object;l.data.energy=pow*dim*dim;l.data.shape='DISK';l.data.size=size*dim;look(l)
bpy.ops.object.camera_add();cam=bpy.context.object;cam.data.type='ORTHO';cam.data.ortho_scale=dim*.68;scene.camera=cam;center=center+Vector((0,0,.10))*dim
for name,ob,other in [('raw',old,new),('retopo',new,old)]:
 other.hide_render=True;ob.hide_render=False
 for i,deg in enumerate([0,45,-45]):
  c=math.radians(deg);cam.location=center+Vector((math.cos(c),math.sin(c),.025))*dim*3;look(cam);scene.render.filepath=str(pathlib.Path(f'{name}_gray_{i:02d}.png').resolve());bpy.ops.render.render(write_still=True)
