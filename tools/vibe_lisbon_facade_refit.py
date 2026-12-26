import bpy,bmesh, math, random, pathlib, json, hashlib, argparse, sys
from mathutils import Vector
parser=argparse.ArgumentParser(description='Private Lisbon 1517 rowhouse derivative; source-specific, no publication')
parser.add_argument('--source',required=True,type=pathlib.Path);parser.add_argument('--expected-sha256',required=True)
parser.add_argument('--textures',required=True,type=pathlib.Path);parser.add_argument('--out',required=True,type=pathlib.Path)
parser.add_argument('--variant',choices=['all','artisan','merchant','townhouse'],default='all')
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
D=args.out.resolve(); source=args.source.resolve(); T=args.textures.resolve()
if not source.is_file() or hashlib.sha256(source.read_bytes()).hexdigest()!=args.expected_sha256 or args.expected_sha256!='c08ff69039dadbab83c2157506fa85f2e8927e39e89fe5c5aa963ae0b4ddaae5':
 raise SystemExit('Exact known source SHA mismatch; no outputs.')
if D.exists(): raise SystemExit('Output directory already exists; refusing to overwrite.')
if D==source.parent or D==T:raise SystemExit('Output directory must be independent.')
D.mkdir(parents=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
S=bpy.context.scene
images={}
def img(path,color):
 key=str(path)
 if key not in images:
  im=bpy.data.images.load(key);im.colorspace_settings.name=color;im.pack();images[key]=im
 return images[key]
def pbr(n,tex):
 m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; shader=nt.nodes.get('Principled BSDF'); shader.inputs['Metallic'].default_value=0
 for k,slot,cs in [('color','Base Color','sRGB'),('rough','Roughness','Non-Color'),('normal','Normal','Non-Color')]:
  t=nt.nodes.new('ShaderNodeTexImage');t.image=img(T/(tex+'_'+k+'.png'),cs);t.extension='REPEAT'
  if k=='normal':
   nn=nt.nodes.new('ShaderNodeNormalMap');nn.inputs['Strength'].default_value=.62;nt.links.new(t.outputs['Color'],nn.inputs['Color']);nt.links.new(nn.outputs['Normal'],shader.inputs[slot])
  else:nt.links.new(t.outputs['Color'],shader.inputs[slot])
 return m
mats={n:pbr(n,n) for n in ['lime_common','lime_merchant','lime_town','stone','wood_dark','wood_warm','wood_olive','clay0','clay1','clay2']}
def flat(name,c,r=.86,metal=0):
 m=bpy.data.materials.new(name);m.use_nodes=True; n=m.node_tree.nodes.get('Principled BSDF');n.inputs['Base Color'].default_value=(*c,1);n.inputs['Roughness'].default_value=r;n.inputs['Metallic'].default_value=metal;return m
mats['iron']=flat('forged_black_iron',(.07,.055,.041),.64,.6); mats['mortar']=flat('aged_mortar',(.24,.225,.18),.98);mats['awning']=flat('canvas_undyed_flax',(.44,.39,.25),.98);mats['threshold']=flat('stone_aged_light',(.35,.33,.28),.9)
# grouped boxes, tapered trims/scribe facets with projected UV
class Parts:
 def __init__(self):self.v=[];self.f=[];self.uv=[];self.mi=[];self.mat=[]
 def box(self,center,dim,mat,rot=0):
  x,y,z=center;dx,dy,dz=[v/2 for v in dim]
  vs=[(-dx,-dy,-dz),(dx,-dy,-dz),(dx,dy,-dz),(-dx,dy,-dz),(-dx,-dy,dz),(dx,-dy,dz),(dx,dy,dz),(-dx,dy,dz)]
  co,si=math.cos(rot),math.sin(rot); pts=[(x+a*co-b*si,y+a*si+b*co,z+c) for a,b,c in vs]
  off=len(self.v);self.v+=pts
  if mat not in self.mat:self.mat.append(mat)
  for face in [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]:
   self.f.append(tuple(off+i for i in face));self.mi.append(self.mat.index(mat))
 def custom(self,vs,faces,mat):
  off=len(self.v);self.v+=vs
  if mat not in self.mat:self.mat.append(mat)
  for face in faces:self.f.append(tuple(off+i for i in face));self.mi.append(self.mat.index(mat))
 def make(self,name):
  mesh=bpy.data.meshes.new(name);mesh.from_pydata(self.v,[],self.f);mesh.update()
  o=bpy.data.objects.new(name,mesh);S.collection.objects.link(o)
  for mat in self.mat:mesh.materials.append(mat)
  uv=mesh.uv_layers.new(name='UVMap')
  for p,idx in zip(mesh.polygons,self.mi):
   p.material_index=idx;n=p.normal;axis=max(range(3),key=lambda k:abs(n[k]))
   for li in p.loop_indices:
    co=mesh.vertices[mesh.loops[li].vertex_index].co
    uv.data[li].uv=((co.x if axis!=0 else co.y)*.2,(co.z if axis!=2 else co.y)*.2)
  return o
def clip_upper(o,z):
 bm=bmesh.new();bm.from_mesh(o.data)
 bmesh.ops.bisect_plane(bm,geom=list(bm.verts)+list(bm.edges)+list(bm.faces),dist=.00005,plane_co=(0,0,z),plane_no=(0,0,1),clear_outer=True,clear_inner=False)
 bm.to_mesh(o.data);bm.free();o.data.update()
def variant(name,w,short,lime,wood,ornate,shop):
 before=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(source));objs=[o for o in bpy.data.objects if o not in before and o.type=='MESH']
 # replace surfaces, source per-face UV untouched except cropped upper-storey topology
 for o in objs:
  orig=o.data.materials[0].name.split('.')[0]
  mat={'lime':lime,'earth':'stone','stone':'stone','stone_light':'stone','wood_dark':'wood_dark','wood':wood,'wood_light':wood,'floor':'wood_warm','tile0':'clay0','tile1':'clay1','tile2':'clay2'}.get(orig)
  if mat:o.data.materials[0]=mats[mat]
  if short:
   if o.name.startswith('roof_') or o.name.startswith('gable_lime'):o.location.z-=2.05
   else:clip_upper(o,4.831)
  # width changes all building components uniformly; individual detail variation follows.
  o.scale.x=w
  o.name=name+'__'+o.name
 # grouped details: interrupted raw-limestone wall base with joints; no blocking openings.
 p=Parts();rng=random.Random(1517+len(name));back=-3.81;ground=.32
 # stone band along exterior plinth, leave door opening x=.96..1.88 and merchant opening (-1.87,.15)
 # pieces careful not overlay stair approach
 segs=[(-2.29,-1.99),(.30,.84),(1.99,2.28)]
 for a,b in segs:
  for iz in range(3 if ornate else 2):
   rowz=.40+iz*.195
   step=.23 if b-a>.39 else b-a
   x=a
   while x<b-.035:
    length=min(step*(.92+rng.random()*.22),b-x)
    p.box(((x+length/2)*w,-3.836,rowz),(max(.045,length*.94*w),.09,.177+rng.random()*.009),mats['stone'])
    x+=length
 # stone lintels / discreet thresholds on actual upper windows as source geometry variation
 # measured upper openings approx centres +/-1.0; source z 3.3 and 5.5. Add horizontal sill below openings, slight drip projection.
 stories=[(3.42,4.58)] if short else [(3.42,4.58),(5.49,6.65)]
 # Author furring on masonry between levels only wealthy; note actual elevations computed from source opening data
 for z0,z1 in stories:
  for cx in (-1.02,1.02):
   # stone sill smaller and spaced at existing opening
   p.box((cx*w,-3.93,z0-.05),(.98*w,.25,.095),mats['stone'])
   if ornate:
    p.box((cx*w,-3.872,z1-.12),(1.05*w,.15,.12),mats['stone'])
    for dx in (-.51,.51):
     p.box(((cx+dx)*w,-3.865,(z0+z1)/2-.06),(.105*w,.11,1.0),mats['stone'])
   # wrought hinges/studs painted dark, narrow tiny strips at shutter outer face where visible (no unverified balconies)
   for dx in (-.48,.48):
    for z in (z0+.16,z0+.78):
     p.box(((cx+dx)*w,-3.95,z),(.11*w,.027,.045),mats['iron'])
 # slight under eave rafter tails at front; source roof overhang retained
 eave=4.72 if short else 6.77
 for j in range(9):
  x=(-2.08+4.16*j/8)*w;p.box((x,-3.98,eave-.06),(.08*w,.46,.095),mats['wood_dark'])
 if ornate:
  # shallow limestone band only over masonry zones, below window sill 
  for z in ([2.59] if short else [2.59,4.83]):
   p.box((0,-3.842,z),(4.06*w,.11,.115),mats['stone'])
 # modest shop façade: timber lintel and service counter under fold-up canvas, no support across door path.
 if shop:
  # narrow overhang over left existing large door, no poles to block the street
  x=-.86*w; y=-4.12
  p.box((x,y,2.54),(2.23*w,.59,.14),mats['wood_dark'])
  p.box((x,-4.08,1.43),(1.78*w,.58,.105),mats['wood_warm'])
  for cx in [-1.6,-.12]:p.box((cx*w,-4.02,1.21),(.13*w,.29,.405),mats['wood_dark'])
  # sloped fabric/board hood from wall to front; brace timber ends.
  x0,x1=-2.02*w,.3*w;y0,y1=-3.86,-4.83;z0,z1=2.85,2.60
  p.custom([(x0,y0,z0),(x1,y0,z0),(x1,y1,z1),(x0,y1,z1),(x0,y0,z0-.03),(x1,y0,z0-.03),(x1,y1,z1-.03),(x0,y1,z1-.03)],[(0,3,2,1),(4,5,6,7),(0,1,5,4),(3,7,6,2),(0,4,7,3),(1,2,6,5)],mats['awning'])
  for cx in [-1.92,.23]:
   p.box((cx*w,-4.83,2.575),(.095*w,.10,.13),mats['wood_dark'])
  p.box((x,-4.83,2.575),(2.31*w,.10,.095),mats['wood_dark'])
 else:
  # stone/iron door fittings at jamb and split wooden beam, visible only as restrained historic details.
  p.box((1.42*w,-3.9,2.39),(1.12*w,.135,.095),mats['stone'])
  p.box((1.80*w,-3.94,1.42),(.08*w,.045,.12),mats['iron'])
 # Build in separate mesh; add UV and distinct name.
 detail=p.make(name+'__architectural_detail');objs.append(detail)
 # parent variant root
 root=bpy.data.objects.new(name,None);S.collection.objects.link(root)
 for o in objs:o.parent=root
 # export selected and root; save true asset at origin 
 bpy.ops.object.select_all(action='DESELECT');root.select_set(True)
 for o in objs:o.select_set(True)
 bpy.context.view_layer.objects.active=root
 path=D/(name+'.glb')
 bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,export_apply=True,export_animations=False,export_extras=True)
 return root,objs,path
specs={
 'artisan':('A_artisan_two_storey',.91,True,'lime_common','wood_dark',False,False),
 'merchant':('B_waterfront_merchant',1.12,False,'lime_merchant','wood_warm',False,True),
 'townhouse':('C_established_townhouse',.96,False,'lime_town','wood_olive',True,False)}
chosen=list(specs) if args.variant=='all' else [args.variant]
result={key:variant(*specs[key]) for key in chosen}
summary={}
for key,(root,objs,path) in result.items():
 summary[key]={'name':root.name,'tris':sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in objs),'meshes':len(objs),'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'bytes':path.stat().st_size}
(D/'receipt.json').write_text(json.dumps({'source_name':source.name,'source_sha256':args.expected_sha256,'source_preserved':hashlib.sha256(source.read_bytes()).hexdigest()==args.expected_sha256,'variants':summary,'material_provenance':'Authored deterministic procedural maps; no external source, texture producer scripts supplied.','scope':'Private authored variants; not approved assets; no actual runtime or collision validation'},indent=2))
bpy.ops.wm.save_as_mainfile(filepath=str(D/'lisbon_variants_private.blend'))
