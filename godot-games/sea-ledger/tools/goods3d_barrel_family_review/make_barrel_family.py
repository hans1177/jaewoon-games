"""Optional physical beer barrel study; source artwork patches, not recovered unseen surfaces."""
import bpy, math, random, pathlib, json, numpy as np
from PIL import Image
from mathutils import Vector
p=pathlib.Path(__file__).resolve().parent
rng=random.Random(1517)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
art=Image.open(p/'source_beer.png').convert('RGB')
# Source patches from visible continuous staves/hoop/tankard, not new invented images.
# All texture values derive from exact approved art; baked light remains artistic approximation.
def tile_crop(name,box,sz):
 im=art.crop(box).resize(sz,Image.Resampling.LANCZOS);im.save(p/(name+'.jpg'),quality=92,subsampling=0);return name+'.jpg'
atlas=Image.new('RGB',(512,512)); tiles=[]
for i,box in enumerate([(279,520,327,653),(336,520,388,650),(465,517,537,675),(541,516,581,645)]):
 tiles.append(np.asarray(art.crop(box).resize((128,512),Image.Resampling.LANCZOS)).astype(float))
target=np.mean([t.mean((0,1)) for t in tiles],axis=0)
for i,t in enumerate(tiles):
 mu=t.mean((0,1)); balanced=(t-mu)*.78+mu*.22+target*.78
 atlas.paste(Image.fromarray(np.clip(balanced,0,255).astype('uint8')),(128*i,0))
atlas.save(p/'stave_source.jpg',quality=92,subsampling=0)
wood='stave_source.jpg'
metal=tile_crop('hoop_source',(470,477,600,498),(512,128))
clay=tile_crop('clay_source',(629,690,727,766),(256,256))
lid=tile_crop('lid_source',(394,149,489,197),(384,192))
# Existing verified wood normal continuous grain patch, rotated along stave axes.
n=Image.open(p/'one_wood_n.webp').convert('RGB').crop((110,15,255,33)).transpose(Image.Transpose.ROTATE_90).resize((128,512),Image.Resampling.LANCZOS)
na=Image.new('RGB',(512,512))
for i in range(4):na.paste(n,(i*128,0))
na.save(p/'stave_normal.png')
def mat(name,col,r,tex=None,normal=None,metal=0):
 m=bpy.data.materials.new(name);m.diffuse_color=(*col,1);m.use_nodes=True;m.use_backface_culling=True
 nodes=m.node_tree.nodes;links=m.node_tree.links;b=nodes.get('Principled BSDF');b.inputs['Base Color'].default_value=(*col,1);b.inputs['Roughness'].default_value=r;b.inputs['Metallic'].default_value=metal
 if tex:
  t=nodes.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(p/tex),check_existing=True);links.new(t.outputs['Color'],b.inputs['Base Color'])
 if normal:
  t=nodes.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(p/normal),check_existing=True);t.image.colorspace_settings.name='Non-Color';nn=nodes.new('ShaderNodeNormalMap');nn.inputs['Strength'].default_value=.45;links.new(t.outputs['Color'],nn.inputs['Color']);links.new(nn.outputs['Normal'],b.inputs['Normal'])
 return m
M=[mat('Aged oak staves',(.32,.16,.06),.86,wood,'stave_normal.png'),mat('Oxidized iron hoops',(.16,.12,.08),.86,metal,metal=.24),mat('Lid and cork oak',(.34,.19,.08),.87,lid),mat('Hemp cord',(.50,.34,.16),.92),mat('Clay tankard',(.30,.13,.06),.66,clay),mat('Ale liquid',(.25,.07,.01),.29),mat('Foam ivory',(.74,.58,.37),.77),mat('Dark stave seams',(.055,.022,.009),.95)]
def mesh(name,v,f,uv,mi,matids=None):
 me=bpy.data.meshes.new(name);me.from_pydata(v,[],f);me.update()
 ob=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(ob)
 for m in M:me.materials.append(m)
 lay=me.uv_layers.new(name='UVMap')
 for poly,u,i in zip(me.polygons,uv,mi):
  poly.material_index=i;poly.use_smooth=True
  for j,q in zip(poly.loop_indices,u):lay.data[j].uv=q
 return ob
def recalc(ob):
 bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);bpy.context.view_layer.objects.active=ob;bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT');ob.select_set(False)
def r(z):return .335+.075*math.sin(math.pi*(z+.54)/1.08)**.83
# 24 independent curved full-thickness oak staves, tiny physical seam; hidden inner shell via each stave.
v=[];f=[];uv=[];mi=[]
N=8;A=3
def face(ix,coords,m):f.append(ix);uv.append(coords);mi.append(m)
for k in range(24):
 off=len(v);a0=2*math.pi*k/24+.003;a1=2*math.pi*(k+1)/24-.003
 d=rng.uniform(-.003,.003)
 def idx(s,j,h):return off+s*(N+1)*(A+1)+j*(A+1)+h
 for s in range(2):
  for j in range(N+1):
   t=j/N;z=-.54+1.08*t
   for h in range(A+1):
    a=a0+(a1-a0)*h/A;rad=r(z)+d-s*.024
    v.append((rad*math.cos(a),rad*math.sin(a),z))
 for s in range(2):
  for j in range(N):
   for h in range(A):
    ix=[idx(s,j,h),idx(s,j,h+1),idx(s,j+1,h+1),idx(s,j+1,h)]
    lane=k%4;u0=(lane+h/A)*.25;u1=(lane+(h+1)/A)*.25
    coords=[(u0,j/N),(u1,j/N),(u1,(j+1)/N),(u0,(j+1)/N)]
    face(ix,coords,0)
 for j in (0,N):
  for h in range(A):
   face([idx(0,j,h),idx(1,j,h),idx(1,j,h+1),idx(0,j,h+1)],[(0,0),(0,.1),(1,.1),(1,0)],2)
 for h in (0,A):
  for j in range(N):
   face([idx(0,j,h),idx(0,j+1,h),idx(1,j+1,h),idx(1,j,h)],[(0,j/N),(0,(j+1)/N),(.2,(j+1)/N),(.2,j/N)],7)
recalc(mesh('24 closed curved oak staves',v,f,uv,mi))
# Closed lathe profile, ring loops 360deg, actual finite thickness.
def lathe(name,profile,seg,m,center=(0,0,0),close=True):
 v=[];f=[];uv=[];mi=[];n=len(profile)
 for rad,z in profile:
  for k in range(seg):
   a=2*math.pi*k/seg;v.append((center[0]+rad*math.cos(a),center[1]+rad*math.sin(a),center[2]+z))
 for j in range(n if close else n-1):
  for k in range(seg):
   h=(k+1)%seg;l=(j+1)%n
   f.append([j*seg+k,j*seg+h,l*seg+h,l*seg+k]);uv.append([(k/seg,j/n),((k+1)/seg,j/n),((k+1)/seg,(j+1)/n),(k/seg,(j+1)/n)]);mi.append(m)
 ob=mesh(name,v,f,uv,mi);recalc(ob);return ob
# Hoop thickness and edges, seam-free continuous ring construction.
for i,z in enumerate((-.405,-.035,.415)):
 w=(.086,.096,.075)[i];lo=z-w/2;hi=z+w/2
 lathe('Aged hoop %d'%i,[(r(lo)+.006,lo),(r(lo)+.016,lo+.004),(r(hi)+.016,hi-.004),(r(hi)+.006,hi),(r(hi)-.002,hi),(r(lo)-.002,lo)],48,1)
# Closed lid disk, recessed below stave rim; independent cork.
def cylinder(name,radius,depth,center,m,verts=64):
 bpy.ops.mesh.primitive_cylinder_add(vertices=verts,radius=radius,depth=depth,location=center)
 ob=bpy.context.object;ob.name=name;ob.data.materials.append(M[m])
 for poly in ob.data.polygons:poly.use_smooth=len(poly.vertices)==4
 return ob
cylinder('Recessed wood lid',.310,.026,(0,0,.501),2)
cylinder('Wood bunghole cork',.044,.054,(.06,-.13,.545),2,24)
# Dark thin plank joints across recessed lid, physically slight inset seams.
for y in [-.15,-.049,.052,.151]:
 span=math.sqrt(.301**2-y*y)*2
 bpy.ops.mesh.primitive_cube_add(size=1,location=(0,y,.514))
 ob=bpy.context.object;ob.name='Lid fine joint';ob.scale=(span,.0019,.0015);ob.data.materials.append(M[7])
# Rivet heads on hoops, small oxidized hemispheres (low-poly).
for z in (-.405,-.035,.415):
 for a in (0.23,2.2,4.45):
  rad=r(z)+.016
  bpy.ops.mesh.primitive_uv_sphere_add(segments=8,ring_count=4,radius=.012,location=(rad*math.cos(a),rad*math.sin(a),z))
  ob=bpy.context.object;ob.name='Hand-set iron rivet';ob.scale=(1,1,.85);ob.data.materials.append(M[1])
  for q in ob.data.polygons:q.use_smooth=True
# Solid cord via continuous swept radial lobe, loop plus short knotted tails; no physics claim.
def tube(name,points,radius,m,closed=False,sides=8,twist=0):
 vv=[];ff=[];uu=[];mm=[];n=len(points)
 for i,p0 in enumerate(points):
  C=Vector(p0);prev=Vector(points[(i-1)%n] if closed else points[max(0,i-1)]);nxt=Vector(points[(i+1)%n] if closed else points[min(n-1,i+1)]);D=(nxt-prev).normalized()
  ref=Vector((0,0,1)) if abs(D.z)<.9 else Vector((0,1,0));U=D.cross(ref).normalized();V=D.cross(U).normalized()
  for j in range(sides):
   a=j*2*math.pi/sides;rr=radius*(1+.12*math.cos(3*a+twist*i/n*2*math.pi));vv.append(tuple(C+rr*(math.cos(a)*U+math.sin(a)*V)))
 for i in range(n if closed else n-1):
  for j in range(sides):
   ii=(i+1)%n;jj=(j+1)%sides;ff.append([i*sides+j,i*sides+jj,ii*sides+jj,ii*sides+j]);uu.append([(j/sides,i/n),((j+1)/sides,i/n),((j+1)/sides,(i+1)/n),(j/sides,(i+1)/n)]);mm.append(m)
 if not closed:
  for i in (0,n-1):
   ff.append([i*sides+j for j in range(sides)]);uu.append([(math.cos(j*2*math.pi/sides)*.5+.5,math.sin(j*2*math.pi/sides)*.5+.5) for j in range(sides)]);mm.append(m)
 ob=mesh(name,vv,ff,uu,mm);recalc(ob);return ob
# Rope across shoulder; actual source rope at upper third.
pts=[]
for k in range(64):
 a=k*2*math.pi/64;z=.27-.025*math.cos(a);rr=r(z)+.015;pts.append((rr*math.cos(a),rr*math.sin(a),z))
tube('Hemp shoulder binding',pts,.010,3,True,8,18)
# Knot loops and tails are visual separate cords at front-left.
for d in (0,1):
 pts=[]
 for i in range(18):
  t=i/17;a=.40+.06*d+.038*math.sin(math.pi*t);z=.244-.25*t
  rr=r(z)+.016+.008*math.sin(math.pi*t)
  pts.append((rr*math.cos(a),rr*math.sin(a),z))
 tube('Hemp knot tail',pts,.009,3,False,8,9)
# Small loop of hemp arranged across the shoulder cord; visual knot embellishment.
pts=[]
for i in range(18):
 t=i/17;a=.43+.045*math.sin(2*math.pi*t);z=.242+.014*math.cos(2*math.pi*t);rr=r(z)+.020+.006*math.sin(math.pi*t);pts.append((rr*math.cos(a),rr*math.sin(a),z))
tube('Hemp knot loop',pts,.009,3,False,8,4)
# Clay tankard in front-right relative to +X default camera; solid wall with visible open mouth.
C=(.29,.368,-.51)
lathe('Clay tankard solid wall',[(.076,.012),(.101,.025),(.096,.07),(.083,.25),(.078,.313),(.085,.327),(.087,.338),(.073,.345),(.069,.334),(.065,.315),(.062,.265),(.077,.05),(.069,.028)],40,4,C)
# sealed bottom and actual inset beer/foam top; shallow foam rim rather than full flat white disk.
cylinder('Tankard bottom',.075,.015,(C[0],C[1],C[2]+.019),4,48)
cylinder('Amber ale surface',.065,.008,(C[0],C[1],C[2]+.309),5,48)
lathe('Foam rim',[(.054,.31),(.067,.31),(.067,.316),(.054,.316)],48,6,C)
# Clay curved handle from side; source silhouette recognizable.
pts=[]
for i in range(18):
 a=-math.pi/2+math.pi*i/17;pts.append((C[0],C[1]+.072+.063*math.cos(a),C[2]+.185+.105*math.sin(a)))
tube('Tankard handle',pts,.018,4,False,10,0)
# Consolidate meshes by material family to reduce drawcalls; original geometry/collision untouched.
bpy.ops.object.select_all(action='SELECT');bpy.context.view_layer.objects.active=next(o for o in bpy.context.scene.objects if o.type=='MESH');bpy.ops.object.join()
ob=bpy.context.object;ob.name='Beer_cask_family_visual';recalc(ob)
# Capture source-axis orientation: Blender x -> Godot x; Blender y -> Godot -z.
bpy.context.view_layer.objects.active=ob;ob.select_set(True);bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.quads_convert_to_tris(quad_method='BEAUTY',ngon_method='BEAUTY');bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.wm.save_as_mainfile(filepath=str(p/'beer_candidate_final.blend'))
bpy.ops.export_scene.gltf(filepath=str(p/'beer_candidate_final.glb'),export_format='GLB',export_yup=True,export_tangents=True)
ob.data.calc_loop_triangles();print('BARREL_CANDIDATE',len(ob.data.loop_triangles),len(ob.data.vertices))
