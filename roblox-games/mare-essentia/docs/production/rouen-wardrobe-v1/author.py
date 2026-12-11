import bpy, math
from mathutils import Vector
from math import sin,cos,pi
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
def mat(name,c,metal=0,rough=.72):
 m=bpy.data.materials.new(name); m.diffuse_color=(*c,1); m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Metallic'].default_value=metal;p.inputs['Roughness'].default_value=rough
 return m
navy=mat('Dense ink-blue wool',(.035,.08,.16)); lap=mat('Blue serge facing',(.045,.11,.21)); gold=mat('Oxidized woven brass braid',(.55,.31,.075),.45,.46); pale=mat('Unbleached linen',(.74,.63,.45)); black=mat('Dark leather',(.04,.026,.022)); steel=mat('Brushed silver game blade',(.37,.47,.59),.76,.26); edge=mat('Glancing steel',(.69,.75,.79),.73,.21)
def mesh(name,v,f,m):
 me=bpy.data.meshes.new(name);me.from_pydata(v,[],f);me.update();o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o);me.materials.append(m);return o
def tube(name,rings,m,n=40,lo=0,hi=2*pi,cap=True):
 v=[];f=[]
 full=hi-lo>=6.28
 for j,(z,cx,cy,rx,ry) in enumerate(rings):
  for k in range(n):
   a=lo+(hi-lo)*k/(n if full else n-1); wr=1+(.012*cos(7*a+j*.47)+.009*sin(13*a-j*.59))
   v.append((cx+rx*cos(a)*wr,cy+ry*sin(a)*wr,z))
 for j in range(len(rings)-1):
  for k in range(n if full else n-1):
   u=(k+1)%n;f.append((j*n+k,j*n+u,(j+1)*n+u,(j+1)*n+k))
 if cap and full:
  f.extend([tuple(reversed(range(n))),tuple((len(rings)-1)*n+k for k in range(n))])
 o=mesh(name,v,f,m)
 for p in o.data.polygons:p.use_smooth=len(p.vertices)==4
 return o
def piping(name,coords,m,r=.009):
 cu=bpy.data.curves.new(name,'CURVE');cu.dimensions='3D';cu.bevel_depth=r;cu.bevel_resolution=2
 sp=cu.splines.new('POLY');sp.points.add(len(coords)-1)
 for p,c in zip(sp.points,coords):p.co=(*c,1)
 o=bpy.data.objects.new(name,cu);bpy.context.collection.objects.link(o);cu.materials.append(m);bpy.context.view_layer.objects.active=o;o.select_set(True);bpy.ops.object.convert(target='MESH');o.select_set(False);return o
# Continuous tailored shell, collar and split skirt; every surface authored here.
coat=tube('Captain coat | tailored open front',[(.57,0,0,.36,.229),(.72,0,0,.345,.222),(.89,0,0,.306,.197),(1.02,0,0,.30,.197),(1.18,0,0,.337,.208),(1.38,0,0,.39,.214),(1.49,0,0,.348,.190),(1.55,0,0,.213,.149)],navy,52,-pi/2+.22,3*pi/2-.22,False)
coat.modifiers.new('Folded woven fabric edge','SOLIDIFY').thickness=.017
vest=tube('Linen waistcoat',[(.67,0,.008,.305,.192),(1.0,0,.007,.293,.19),(1.33,0,.012,.322,.194),(1.50,0,.023,.231,.154)],pale,48)
for side in [-1,1]:
 skirt=tube('Split frock skirt '+str(side),[(.18,0,.009,.46,.267),(.31,0,.005,.433,.255),(.47,0,0,.40,.243),(.63,0,0,.36,.229)],navy,30,*((-.98,1.48) if side>0 else (1.66,4.12)),False)
 skirt.modifiers.new('Finished hem','SOLIDIFY').thickness=.015
 sleeve=tube('Tailored sleeve '+str(side),[(.66,side*.501,.001,.088,.102),(.76,side*.493,0,.098,.11),(.93,side*.469,.005,.107,.114),(1.15,side*.433,.006,.126,.124),(1.34,side*.383,.009,.147,.145),(1.48,side*.332,.014,.124,.129)],navy,36)
 tube('Turnback cuff '+str(side),[(.665,side*.5,0,.098,.113),(.714,side*.497,0,.103,.119),(.762,side*.49,0,.107,.118)],lap,36)
 for z,rx in [(.69,.106),(.741,.107)]:
  xx=side*(.5-(z-.665)*.11);piping('Cuff braid',[(xx+rx*cos(k*pi/18),.119*sin(k*pi/18),z) for k in range(37)],gold,.006)
 piping('Front lapel braid',[(side*x,y,z) for x,y,z in [( .078,-.228,.59),(.070,-.223,.76),(.067,-.197,1.03),(.077,-.214,1.20),(.117,-.206,1.40),(.148,-.144,1.54)]],gold,.008)
 v=[(side*x,y,z) for x,y,z in [(.07,-.235,.64),(.12,-.234,.64),(.22,-.194,1.36),(.15,-.155,1.55),(.078,-.219,1.37)]]
 m=mesh('Folded facing',v,[(0,1,2,3,4)],lap);m.modifiers.new('Facing depth','SOLIDIFY').thickness=.018
 for i in range(5):
  z=.77+i*.108; y=-.205-(.021 if i<2 else .017);bpy.ops.mesh.primitive_uv_sphere_add(segments=14,ring_count=8,radius=.021,location=(side*.105,y,z));o=bpy.context.object;o.name='Dull brass button';o.scale=(1,.38,1);o.data.materials.append(gold)
tube('Leather waist sash',[(.676,0,0,.356,.229),(.753,0,0,.349,.223)],black,44)
garments=list(bpy.context.scene.objects)
def export(name,objects):
 bpy.ops.object.select_all(action='DESELECT')
 for o in objects:o.select_set(True)
 bpy.ops.export_scene.gltf(filepath=name,export_format='GLB',use_selection=True,export_yup=True,export_apply=True)
export('rouen-captain-coat-source.glb',garments)
# Fictional stylized Roblox prop. No engineering dimensions or physical function.
def swordsurf():
 v=[];f=[]
 for z,x,w,t in [(.0,0,.105,.07),(.16,.0,.116,.074),(.48,.016,.110,.062),(.79,.067,.088,.053),(1.06,.14,.062,.035),(1.23,.246,.031,.021),(1.31,.331,.003,.006)]:
  for X,Y in [(-w,0),(-.64*w,-t*.35),(0,-t),(.72*w,-t*.29),(w,0),(.72*w,t*.29),(0,t),(-.64*w,t*.35)]:
   v.append((x+X,Y,z))
 for j in range(6):
  for i in range(8):k=(i+1)%8;f.append((j*8+i,j*8+k,(j+1)*8+k,(j+1)*8+i))
 f += [tuple(reversed(range(8))),tuple(range(48,56))]
 o=mesh('Fictional sea blade — tapered bevel',v,f,steel);o.data.materials.append(edge)
 for p in o.data.polygons:
  if p.index<48 and p.index%8 in [0,3,4,7]: p.material_index=1
 return o
blade=swordsurf()
tube('Oval textured leather grip',[(-.39,0,0,.063,.05),(-.36,0,0,.068,.053),(-.20,0,0,.062,.050),(-.056,0,0,.070,.058)],black,30)
tube('Pommel',[( -.453,0,0,.036,.03),(-.438,0,0,.074,.05),(-.399,0,0,.077,.055),(-.372,0,0,.061,.052)],gold,28)
piping('Rounded knuckle bow',[(x,0,z) for x,z in [(0,-.419),(.09,-.405),(.193,-.32),(.232,-.23),(.225,-.136),(.168,-.061),(.08,-.041)]],gold,.024)
piping('Swept guard',[(x,0,z) for x,z in [(-.163,-.04),(-.093,-.028),(0,-.032),(.11,-.017),(.176,.015)]],gold,.029)
for i in range(7):
 z=-.361+i*.044;piping('Grip seam',[(.066*cos(k*pi/15),.054*sin(k*pi/15),z+.023*k/30) for k in range(31)],black,.008)
weapons=[o for o in bpy.context.scene.objects if o not in garments];export('mare-rouen-sea-blade-prop.glb',weapons)
for o in weapons:o.location.x+=1.23;o.location.z+=.53
# Neutral studio preview of source silhouettes, never presented as a Roblox runtime capture.
sc=bpy.context.scene;sc.render.engine='BLENDER_WORKBENCH';sc.display.shading.light='STUDIO';sc.display.shading.color_type='MATERIAL';sc.display.shading.show_shadows=True;sc.display.shading.show_cavity=True;sc.display.shading.cavity_type='BOTH';sc.display.shading.background_type='WORLD';sc.world.color=(.055,.065,.075)
bpy.ops.object.camera_add(location=(2.85,-6,2.18));cam=bpy.context.object;cam.rotation_euler=(Vector((.46,0,.92))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=2.58;sc.camera=cam
sc.render.resolution_x=1200;sc.render.resolution_y=900;sc.render.resolution_percentage=100;sc.render.filepath='/tmp/mare-tailor/source-preview.png';bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath='/tmp/mare-tailor/mare-wardrobe-and-prop-source.blend')
