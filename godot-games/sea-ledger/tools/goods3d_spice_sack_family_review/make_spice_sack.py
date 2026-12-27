"""Standalone source-pinned loose spice sack with individual clove geometry.
No game catalog, prices, physics or runtime adoption. Source approved art reconstruction inference.
"""
import bpy, math, random, pathlib, hashlib, numpy as np
from PIL import Image
from mathutils import Vector
p=pathlib.Path(__file__).resolve().parent
assert hashlib.sha256((p/'source_cloves.png').read_bytes()).hexdigest()=='f741ef573dffd77d16919a3912975bdd9f91f15513eb33df0af0e5b1eda89a70'
rng=random.Random(1517)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
art=Image.open(p/'source_cloves.png').convert('RGB')
# Real approved source artwork patches as localized material, not a flat fake 3D image.
def crop(name,box,size):
 im=art.crop(box).resize(size,Image.Resampling.LANCZOS);im.save(p/(name+'.jpg'),quality=92,subsampling=0);return name+'.jpg'
cloth=crop('hemp_source',(478,555,582,633),(256,256))
wood=crop('scoop_source',(818,563,845,591),(256,256))
im=Image.open(p/wood).convert('RGB');Image.fromarray(np.clip(np.asarray(im).astype(float)*.84,0,255).astype('uint8')).save(p/wood,quality=92,subsampling=0)
stem=crop('clove_stem_source',(371,318,393,345),(128,128))
bud=crop('clove_bud_source',(469,390,482,405),(128,128))
bulk=crop('clove_bulk_source',(349,285,516,367),(384,192))
Image.open(p/'one_cloth_n.webp').convert('RGB').resize((256,256),Image.Resampling.LANCZOS).save(p/'hemp_normal.png')
Image.open(p/'one_wood_n.webp').convert('RGB').crop((110,15,255,33)).resize((256,128),Image.Resampling.LANCZOS).save(p/'scoop_normal.png')
def mat(n,c,r,tex=None,norm=None,strength=.5):
 m=bpy.data.materials.new(n);m.use_nodes=True;m.use_backface_culling=True;m.diffuse_color=(*c,1)
 ns=m.node_tree.nodes;ls=m.node_tree.links;b=ns.get('Principled BSDF');b.inputs['Base Color'].default_value=(*c,1);b.inputs['Roughness'].default_value=r
 if tex:
  t=ns.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(p/tex),check_existing=True);ls.new(t.outputs['Color'],b.inputs['Base Color'])
 if norm:
  t=ns.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(p/norm),check_existing=True);t.image.colorspace_settings.name='Non-Color';nn=ns.new('ShaderNodeNormalMap');nn.inputs['Strength'].default_value=strength;ls.new(t.outputs['Color'],nn.inputs['Color']);ls.new(nn.outputs['Normal'],b.inputs['Normal'])
 return m
M=[mat('Coarse jute sack source weave',(.42,.29,.13),.93,cloth,'hemp_normal.png',.40),mat('Hemp binding',(.44,.30,.13),.96,cloth,'hemp_normal.png',.45),mat('Worn wooden scoop',(.29,.14,.045),.88,wood,'scoop_normal.png',.42),mat('Dry clove stems',(.15,.055,.019),.94,stem),mat('Clove buds and calyx',(.25,.09,.025),.91,bud),mat('Bulk cloves recessed bed',(.13,.048,.018),.94,bulk)]
V=[];F=[];UV=[];MI=[]
def face(ix,q,m):F.append(ix);UV.append(q);MI.append(m)
def make_mesh(name):
 me=bpy.data.meshes.new(name);me.from_pydata(V,[],F);me.update();ob=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(ob)
 for m in M:me.materials.append(m)
 lay=me.uv_layers.new(name='UVMap')
 for poly,coords,m in zip(me.polygons,UV,MI):
  poly.material_index=m;poly.use_smooth=True
  for i,q in zip(poly.loop_indices,coords):lay.data[i].uv=q
 return ob
# A physical closed thick-walled sack with irregular folded opening and slumped bottom.
# Profile includes inside lining, the thick rolled edge, and outer folded sides.
seg=48
profile=[(.012,-.315),(.19,-.322),(.265,-.305),(.293,-.22),(.31,-.095),(.298,.045),(.274,.125),(.295,.19),(.315,.245),(.31,.285),(.284,.297),(.255,.27),(.249,.216),(.251,.175),(.267,.10),(.277,-.07),(.241,-.235),(.012,-.285)]
off=len(V)
for j,(r,z) in enumerate(profile):
 for k in range(seg):
  a=k*2*math.pi/seg
  # A few gravity folds and softened square-ish lower footprint.
  low=(1-max(0,min(1,(z+.30)/.55)))
  sq=(abs(math.cos(a))**4+abs(math.sin(a))**4)**(-.25)
  amp=.012*(.4+math.sin(math.pi*(z+.32)/.64)**2)
  w=r*(1+.07*low*(sq-1))+amp*math.sin(7*a+3*z)+.005*math.sin(11*a-2.5*z)
  rim=max(0,(z-.17)/.13)
  zz=z+rim*(.019*math.sin(3*a+.3)+.010*math.cos(5*a+1))
  V.append((w*math.cos(a),w*math.sin(a)*.91,zz))
for j in range(len(profile)):
 jj=(j+1)%len(profile)
 for k in range(seg):
  kk=(k+1)%seg;face([off+j*seg+k,off+j*seg+kk,off+jj*seg+kk,off+jj*seg+k],[(k/seg*8,(profile[j][1]+.32)*9),((k+1)/seg*8,(profile[j][1]+.32)*9),((k+1)/seg*8,(profile[jj][1]+.32)*9),(k/seg*8,(profile[jj][1]+.32)*9)],0)
# Swept closed cords with fiber lobes, clipped bend at gravity fold instead of perfect machine ring.
def tube(points,rr,m,sides=7,closed=False,twist=0):
 off=len(V);n=len(points)
 for i,C in enumerate(points):
  C=Vector(C);D=(Vector(points[(i+1)%n] if closed else points[min(i+1,n-1)])-Vector(points[(i-1)%n] if closed else points[max(i-1,0)])).normalized()
  ref=Vector((0,0,1)) if abs(D.z)<.91 else Vector((0,1,0));U=D.cross(ref).normalized();W=D.cross(U).normalized()
  for k in range(sides):
   a=2*math.pi*k/sides;r=rr*(1+.12*math.cos(3*a+twist*i/n*2*math.pi));V.append(tuple(C+r*(math.cos(a)*U+math.sin(a)*W)))
 for i in range(n if closed else n-1):
  ii=(i+1)%n
  for k in range(sides):
   kk=(k+1)%sides;face([off+i*sides+k,off+i*sides+kk,off+ii*sides+kk,off+ii*sides+k],[(k/sides,i/n),((k+1)/sides,i/n),((k+1)/sides,(i+1)/n),(k/sides,(i+1)/n)],m)
 if not closed:
  for i in (0,n-1):face([off+i*sides+k for k in range(sides)],[(.5+.5*math.cos(2*math.pi*k/sides),.5+.5*math.sin(2*math.pi*k/sides)) for k in range(sides)],m)
pts=[]
for i in range(48):
 a=2*math.pi*i/48;r=.282+.009*math.sin(7*a);z=.112-.009*math.cos(a);pts.append((r*math.cos(a),.91*r*math.sin(a),z))
tube(pts,.009,1,7,True,10)
for d in (0,1):
 pts=[]
 for i in range(14):
  t=i/13;a=.35+.08*d+.05*math.sin(t*math.pi);r=.303+.008*t;pts.append((r*math.cos(a),r*math.sin(a)*.91,.115-.27*t))
 tube(pts,.0075,1,7,False,4)
# Folded knot across actual tie position.
pts=[(.282+.016*math.sin(i*2*math.pi/16),.117+.012*math.cos(i*2*math.pi/16),.111+.009*math.sin(i*2*math.pi/16)) for i in range(16)]
tube(pts,.008,1,7,True,4)
# Irregular recessed bulk volume: coarse actual clove source patch only visible in interstices.
def bed(cx,cy,rx,ry,z,depth,m):
 N=24;off=len(V);rings=[(.008,-depth),(.82,-depth),(1,-.004),(.82,.004),(.45,.017),(.008,.02)]
 for j,(f,d) in enumerate(rings):
  for i in range(N):
   a=i*2*math.pi/N;V.append((cx+rx*f*math.cos(a),cy+ry*f*math.sin(a),z+d+.003*math.sin(9*a+j)))
 for j in range(len(rings)):
  jj=(j+1)%len(rings)
  for i in range(N):
   ii=(i+1)%N;face([off+j*N+i,off+j*N+ii,off+jj*N+ii,off+jj*N+i],[(i/N,j/len(rings)),((i+1)/N,j/len(rings)),((i+1)/N,(j+1)/len(rings)),(i/N,(j+1)/len(rings))],m)
bed(0,0,.243,.221,.235,.025,5)
# Solid wooden scoop with elliptical bowl and turned handle, shallow physical interior.
cx,cy=.375,.285;rx,ry=.103,.16;n=32;off=len(V)
scoop_profile=[(.015,-.310),(.65,-.310),(.92,-.273),(1,-.218),(.96,-.21),(.84,-.233),(.62,-.272),(.015,-.285)]
for j,(f,z) in enumerate(scoop_profile):
 for k in range(n):
  a=2*math.pi*k/n;V.append((cx+rx*f*math.cos(a),cy+ry*f*math.sin(a),z+.012*f*math.sin(a)))
for j in range(len(scoop_profile)):
 jj=(j+1)%len(scoop_profile)
 for k in range(n):
  kk=(k+1)%n;face([off+j*n+k,off+j*n+kk,off+jj*n+kk,off+jj*n+k],[(k/n,j/len(scoop_profile)),((k+1)/n,j/len(scoop_profile)),((k+1)/n,(j+1)/len(scoop_profile)),(k/n,(j+1)/len(scoop_profile))],2)
tube([(cx,cy+.13,-.24),(cx,cy+.19,-.236),(cx+.012,cy+.26,-.23),(cx+.022,cy+.28,-.229)],.024,2,12,False)
bed(cx,cy,.080,.126,-.242,.013,5)
# Whole clove: curved tapered woody stem, explicit four-point calyx, rounded 4-lobed flower bud.
# 6 cross-section sides × 5 stem rings, four petal lobes built into calyx ring, 5 bud rings.
def clove(center,L,angle,tilt):
 C=Vector(center);D=Vector((math.cos(angle),math.sin(angle),tilt)).normalized();U=D.cross(Vector((0,0,1))).normalized();W=D.cross(U).normalized()
 # stem/root and bud connected by one closed 8-sided mesh, asymmetric organic profile.
 N=8;off=len(V);phase=rng.random()*2*math.pi
 # r values relative total length; smaller stem, broad terminal calyx and bud.
 profile=[(-.50,.022),(-.46,.047),(-.18,.052),(.12,.071),(.21,.085),(.255,.124),(.275,.091),(.36,.115),(.49,.082),(.545,.017)]
 for j,(z,r) in enumerate(profile):
  for k in range(N):
   a=2*math.pi*k/N
   lob=.0
   if j==5:lob=(.058 if k%2==0 else -.018)
   if j in (7,8):lob=.010*math.cos(4*a)
   rr=L*(r+lob)*(.95+.07*math.sin(3*a+phase+j))
   bend=L*.025*math.sin(math.pi*(z+.5))
   V.append(tuple(C+L*z*D+(rr*math.cos(a)+bend)*U+rr*math.sin(a)*W))
 for j in range(len(profile)):
  jj=(j+1)%len(profile)
  # seal narrow endpoints with end-to-end internal strip not visible.
  for k in range(N):
   kk=(k+1)%N;face([off+j*N+k,off+j*N+kk,off+jj*N+kk,off+jj*N+k],[(k/N,j/len(profile)),((k+1)/N,j/len(profile)),((k+1)/N,(j+1)/len(profile)),(k/N,(j+1)/len(profile))],3 if j<4 or j==len(profile)-1 else 4)
# Distributed top cloves with nonuniform directions and actual contained positions.
# Use 24 top pieces on approximate staggered grid, with plausible partial contact in bulk.
for iy in range(5):
 for ix in range(5):
  x=(ix-2)*.083+rng.uniform(-.018,.018);y=(iy-2)*.075+rng.uniform(-.015,.015)
  if (x/.219)**2+(y/.198)**2>1:continue
  L=rng.uniform(.073,.105)
  clove((x,y,.260+rng.uniform(-.006,.026)),L,rng.uniform(0,6.283),rng.uniform(-.25,.25))
# a second upper cluster, limited coverage to avoid uniform grid.
for i in range(4):
 a=rng.uniform(0,6.28);r=rng.uniform(.015,.10)
 clove((r*math.cos(a),r*math.sin(a),.303+rng.uniform(-.006,.010)),rng.uniform(.075,.100),rng.uniform(0,6.28),rng.uniform(-.20,.23))
for i in range(5):
 y=cy+(i-2)*.044;x=cx+rng.uniform(-.026,.026)
 clove((x,y,-.219+rng.uniform(-.005,.01)),rng.uniform(.067,.087),rng.uniform(.5,2.7),rng.uniform(-.15,.15))
for x,y,a in [(.34,-.21,.4),(.40,-.13,1.8),(.49,-.22,2.6),(.44,-.05,.7),(.56,-.07,-.5),(.44,.04,1.2)]:
 clove((x,y,-.303),rng.uniform(.072,.090),a,rng.uniform(-.06,.06))
ob=make_mesh('Clove sack scoop and whole spice packaging')
bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);bpy.context.view_layer.objects.active=ob
bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.mesh.quads_convert_to_tris(quad_method='BEAUTY',ngon_method='BEAUTY');bpy.ops.object.mode_set(mode='OBJECT')
ob.data.calc_loop_triangles();print('SPICE_SACK_TRIANGLES',len(ob.data.loop_triangles),len(ob.data.vertices))
bpy.ops.file.pack_all()
bpy.ops.wm.save_as_mainfile(filepath=str(p/'cloves_candidate_v4.blend'))
bpy.ops.export_scene.gltf(filepath=str(p/'cloves_candidate_v4.glb'),export_format='GLB',export_yup=True,export_tangents=True)
