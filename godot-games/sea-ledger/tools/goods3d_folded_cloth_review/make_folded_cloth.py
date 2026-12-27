"""Blender4.3 source-authored continuous folded textile, project-original motif tile.
Run blender -b -t 2 -P make_folded_cloth.py from this asset directory.
"""
import bpy,bmesh,math,os,json,hashlib,struct
import numpy as np
from mathutils import Vector
from pathlib import Path
root=Path.cwd()
src=root/'original.glb';raw=src.read_bytes();assert hashlib.sha256(raw).hexdigest()=="5940a04ab1f2bf9c447ca905b9d3f0be9ecc8e1a31acd4ab970c338304a6725e"
assert hashlib.sha256((root/'original_art.png').read_bytes()).hexdigest()=="ea9ee94411127db9d4a9dfde2d9759dbab17162e331abc55898bac16c3365b27"
jl=struct.unpack_from('<I',raw,12)[0];g=json.loads(raw[20:20+jl]);d=raw[28+jl:];a=g['accessors'][1];v=g['bufferViews'][a['bufferView']]
sourceV=np.frombuffer(d,'<f4',count=a['count']*3,offset=v['byteOffset']+a.get('byteOffset',0)).reshape(-1,3)
center=sourceV.mean(0);values,axes=np.linalg.eigh(np.cov(sourceV.T))
# Explicit orientation of existing +X front preview: thickness towards source camera,
# longitudinal axis follows source fold direction, stripe spans width.
normal=axes[:,0];lengthaxis=axes[:,1];widthaxis=-axes[:,2]
if normal[0]<0:normal=-normal
if lengthaxis[1]<0:lengthaxis=-lengthaxis
if np.dot(np.cross(widthaxis,lengthaxis),normal)<0:widthaxis=-widthaxis
theta=math.radians(24.) # source artwork stripe direction vs same native V1 camera
widthaxis,lengthaxis=math.cos(theta)*widthaxis-math.sin(theta)*lengthaxis,math.sin(theta)*widthaxis+math.cos(theta)*lengthaxis
tilt=math.radians(13.) # physical fold depth is visible from original native front camera
lengthaxis,normal=math.cos(tilt)*lengthaxis-math.sin(tilt)*normal,math.sin(tilt)*lengthaxis+math.cos(tilt)*normal
basis=np.column_stack((widthaxis,lengthaxis,normal));assert np.linalg.det(basis)>.999
# Source PCA extents: width~.810, length~.755, thickness~.325.
W=.805;L=.755;r=.043;t=.056
# A single continuous 4-layer accordion fold; not four independent rectangular blocks.
# Path starts loose on top-back, traverses top, folds front/back/front, ends loose bottom-back.
path=[];svals=[]
def append(x,y,dx,dy):
 if path:
  px,py,_,_=path[-1];dd=math.hypot(x-px,y-py)
  if dd<1e-8:return
  svals.append(svals[-1]+dd)
 else:svals.append(0.)
 path.append((x,y,dx,dy))
def line(x0,x1,y,segments):
 dx=1 if x1>x0 else -1
 for i in range(segments+1):
  a=i/segments;append((1-a)*x0+a*x1,y,dx,0.)
def bend(cx,cy,front,segments):
 for i in range(segments+1):
  a=i/segments;ang=(math.pi/2+math.pi*a) if front else (math.pi/2-math.pi*a)
  x=cx+r*math.cos(ang);y=cy+r*math.sin(ang)
  dx=-math.sin(ang)*(1 if front else -1);dy=math.cos(ang)*(1 if front else -1)
  append(x,y,dx,dy)
front=-L/2+r;back=L/2-r
line(L/2-.018,front,3*r,20)
bend(front,2*r,True,14)
line(front,back,r,18)
bend(back,0.,False,14)
line(back,front,-r,18)
bend(front,-2*r,True,14)
line(front,L/2-.023,-3*r,20)
# Compress central layers while leaving the actual three bend radii relaxed.
# Shared x/u drape below keeps the packed layers from passing through each other.
compressed=[]
for x,y,dx,dy in path:
 z=x/(L*.5);factor=1.-.27*(1-z*z)**2
 derivative=.27*4*z*(1-z*z)/(L*.5)
 dx2=dx;dy2=dy*factor+y*derivative*dx
 mag=math.hypot(dx2,dy2)
 compressed.append((x,y*factor,dx2/mag,dy2/mag))
path=compressed
svals=[0.]
for i in range(1,len(path)):
 svals.append(svals[-1]+math.hypot(path[i][0]-path[i-1][0],path[i][1]-path[i-1][1]))
S=len(path);total=svals[-1]
# Fine edge spacing allows softly raised selvages without extraneous decorative geometry.
us=[0.,.009,.024,.051,.09,.145,.21,.28,.36,.44,.50,.56,.64,.72,.79,.855,.91,.949,.976,.991,1.]
U=len(us);verts=[];uvs=[]
PATTERN_PERIOD=(L-.09)/3.55
def local_to_blender(w,l,n):
 q=center+basis@np.array([w,l,n]);return (float(q[0]),-float(q[2]),float(q[1]))
for layer in (0,1):
 for i,(x,y,dx,dy) in enumerate(path):
  q=svals[i]/total;perp=np.array([dy,-dx]);sgn=1 if layer==0 else -1
  for u in us:
   # Mild nonperiodic hand-folded edge waves and drape, with stable continuous topology.
   z=(u-.5)*W*(1.+.012*math.sin(q*16.0+.3)+.009*math.sin(q*31+1.7))
   z+=.0045*math.sin(q*18.4+.6)+.003*math.sin(q*8.0)
   shape=.0011*math.sin(u*14.3+q*11.4)
   shared_drape=.0044*math.sin(u*8.5+x*7.3)+.0028*math.sin(u*19.6-x*5.1)
   # End curl confined to loose sheet edges, not complete slabs.
   curl=(.014*math.exp(-q/.020)+.009*math.exp(-(1-q)/.020))*math.sin(math.pi*u)**2
   shape+=curl
   # Actual rolled selvage profile: thicker near side edge, thinner at the extreme edge.
   edge=min(u,1-u);hem=math.exp(-((edge-.018)/.012)**2)
   taper=.91+.09*(1-math.exp(-edge/.015))
   th=t*taper*(1+.075*hem+.025*math.sin(math.pi*u)**2)
   corner=math.exp(-min(u,1-u)/.09)
   xx=x+float(perp[0])*(shape+sgn*th/2)-math.copysign(.030,x)*corner*(abs(x)/(L*.5))**3
   yy=y+shared_drape+float(perp[1])*(shape+sgn*th/2)
   verts.append(local_to_blender(z,xx,yy))
   # Blender v bottom-origin; glTF exporter flips v. Actual visible original source motif repeats along fabric.
   uvs.append((u,1.-svals[i]/PATTERN_PERIOD))
def idx(layer,i,j):return layer*S*U+i*U+j
faces=[]
for i in range(S-1):
 for j in range(U-1):
  faces.append((idx(0,i,j),idx(0,i+1,j),idx(0,i+1,j+1),idx(0,i,j+1)))
  faces.append((idx(1,i,j+1),idx(1,i+1,j+1),idx(1,i+1,j),idx(1,i,j)))
for i in range(S-1):
 for j in (0,U-1):
  faces.append((idx(0,i,j),idx(1,i,j),idx(1,i+1,j),idx(0,i+1,j)))
for i in (0,S-1):
 for j in range(U-1):
  faces.append((idx(0,i,j),idx(0,i,j+1),idx(1,i,j+1),idx(1,i,j)))
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
mesh=bpy.data.meshes.new('cloth_continuous_sheet');mesh.from_pydata(verts,[],faces);mesh.update()
obj=bpy.data.objects.new('cloth_folded_continuous',mesh);bpy.context.collection.objects.link(obj);bpy.context.view_layer.objects.active=obj;obj.select_set(True)
# Fix winding as a closed oriented manifold; no remesh/decimation.
bm=bmesh.new();bm.from_mesh(mesh);bmesh.ops.recalc_face_normals(bm,faces=bm.faces);bm.to_mesh(mesh);bm.free();mesh.update()
uv=mesh.uv_layers.new(name='FabricUV')
for poly in mesh.polygons:
 poly.use_smooth=True
 vids=list(poly.vertices);layers={i//(S*U) for i in vids};ij=[((i%(S*U))//U,i%U) for i in vids]
 side=len(layers)==2 and len({j for _,j in ij})==1
 end=len(layers)==2 and len({i for i,_ in ij})==1
 for li in poly.loop_indices:
  vi=mesh.loops[li].vertex_index;layer=vi//(S*U);i=(vi%(S*U))//U;j=vi%U
  uu,vv=uvs[vi]
  if side:
   # Real blue source strip away from baked bright edge; independent UV width for hem.
   uu=(.145 if j==0 else .875)+layer*.035
  elif end:
   # Exposed loose cut edge follows the source pattern but has actual thickness UV.
   vv+=layer*t/PATTERN_PERIOD
  uv.data[li].uv=(uu,vv)
# Source-derived color, actual existing CC0 weave normal map. No invented motif or photoreal claim.
mat=bpy.data.materials.new('project_cloth_woven');mat.use_nodes=True;mat.use_backface_culling=True
nodes=mat.node_tree.nodes;links=mat.node_tree.links
bs=nodes.get('Principled BSDF');bs.inputs['Roughness'].default_value=.91;bs.inputs['Metallic'].default_value=0.0
im=bpy.data.images.load(str(root/'motif_tile.png'),check_existing=False);im.pack()
tex=nodes.new('ShaderNodeTexImage');tex.image=im;tex.extension='REPEAT';links.new(tex.outputs['Color'],bs.inputs['Base Color'])
nm=bpy.data.images.load(str(root/'weave_normal.png'),check_existing=False);nm.colorspace_settings.name='Non-Color';nm.pack()
nt=nodes.new('ShaderNodeTexImage');nt.image=nm;nt.extension='REPEAT';normalnode=nodes.new('ShaderNodeNormalMap');normalnode.inputs['Strength'].default_value=.7
links.new(nt.outputs['Color'],normalnode.inputs['Color']);links.new(normalnode.outputs['Normal'],bs.inputs['Normal'])
obj.data.materials.append(mat)
# Actual manifold and triangle counts from Blender data.
bm=bmesh.new();bm.from_mesh(mesh);manifold=all(e.is_manifold for e in bm.edges);deg=sum(f.calc_area()<1e-10 for f in bm.faces);bm.free()
mesh.calc_loop_triangles();triangles=len(mesh.loop_triangles);assert manifold and deg==0 and triangles<=10000
bpy.ops.wm.save_as_mainfile(filepath=str(root/'cloth_folded_candidate_v3.blend'))
bpy.ops.export_scene.gltf(filepath=str(root/'cloth_folded_candidate_v3.glb'),export_format='GLB',use_selection=True,export_yup=True,export_normals=True,export_tangents=True,export_materials='EXPORT',export_texcoords=True,export_apply=False)
out=root/'cloth_folded_candidate_v3.glb';data=out.read_bytes();jl2=struct.unpack_from('<I',data,12)[0];gg=json.loads(data[20:20+jl2])
actual_tris=sum(gg['accessors'][p['indices']]['count']//3 for m in gg['meshes'] for p in m['primitives'])
report={'source_sha256':hashlib.sha256(raw).hexdigest(),'source_art_sha256':hashlib.sha256((root/'original_art.png').read_bytes()).hexdigest(),'candidate_sha256':hashlib.sha256(data).hexdigest(),'candidate_bytes':len(data),'blender_triangles':triangles,'gltf_triangles':actual_tris,'blender_vertices':len(mesh.vertices),'glb_vertices':sum(gg['accessors'][p['attributes']['POSITION']]['count'] for m in gg['meshes'] for p in m['primitives']),'path_samples':S,'width_samples':U,'closed_manifold':manifold,'degenerate_faces':deg,'layers':4,'continuous_fold_bends':3,'center_compression':.27,'inplane_source_orientation_deg':24,'source_preview_tilt_deg':13,'side_and_end_uv_nondegenerate_intended':True,'source_pca_extents':np.ptp((sourceV-center)@basis,axis=0).tolist(),'authored_width_length_thickness':[W,L,6*r+t],'motif_period':PATTERN_PERIOD,'glb_material_count':len(gg['materials']),'glb_images':len(gg['images']),'basis':basis.tolist(),'position_center':center.tolist(),'note':'New authored physical folded textile geometry using exact source motif, inferred reverse/side repetition; not same geometry or reconstructed unseen art; no active replacement.'}
(root/'mesh_receipt.json').write_text(json.dumps(report,indent=2));print('FOLDED_CLOTH_RESULT',json.dumps(report))
