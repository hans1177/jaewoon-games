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
def export(name,objects):
 bpy.ops.object.select_all(action='DESELECT')
 for o in objects:o.select_set(True)
 bpy.ops.export_scene.gltf(filepath=name,export_format='GLB',use_selection=True,export_yup=True,export_apply=True)

# Virtual stylized assets in arbitrary display units. Not replicas and no functioning assemblies.
def box_mesh(name, outline, thick, material):
 v=[(x,y,z) for y in (-thick,thick) for x,z in outline];n=len(outline)
 f=[tuple(reversed(range(n))),tuple(range(n,2*n))]
 f += [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
 o=mesh(name,v,f,material)
 mod=o.modifiers.new('Soft visual edge','BEVEL');mod.width=.018;mod.segments=2
 return o
def shaft(top=.55,bottom=-.55):
 return tube('visual handle',[(bottom,0,0,.045,.052),(bottom+.12,0,0,.061,.057),(top,0,0,.047,.049)],black,20)
from pathlib import Path
D=Path(__file__).resolve().parent
amber=mat('Hammered amber trim',(.64,.36,.10),.46,.4)
teal=mat('Sea-green enamel',(.016,.25,.25),.22,.29)
iron=mat('Deep painted blue iron',(.038,.118,.18),.52,.4)
wood=mat('Stained warm wood',(.20,.081,.035),0,.7)
ivory=mat('Carved pale grip',(.75,.64,.46),0,.65)
def reset():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def outline(n,pts,depth,m):return box_mesh(n,pts,depth,m)
def band(n,z,rx,ry,m):return tube(n,[(z-.016,0,0,rx,ry),(z+.016,0,0,rx,ry)],m,24)
def badge(n,x,z,y,s,m):
 piping(n,[(x-s,y,z),(x,y,z+s),(x+s,y,z),(x,y,z-s),(x-s,y,z)],m,.010)
def done(k):export(str(D/(k+'-concept.glb')),list(bpy.context.scene.objects))
cuts={
 'cutlass':([(-.21,.92),(-.14,.89),(.02,.75),(.11,.45),(.105,.04),(.016,.025),(.001,.39),(-.058,.625)],.025),
 'sword':([(0,1.16),(-.062,.85),(-.079,.07),(.08,.07),(.064,.85)],.025),
 'dagger':([(.1,.55),(-.033,.50),(-.13,.38),(-.09,.035),(.11,.035),(.18,.31)],.035),
 'spear':([(0,1.57),(-.087,1.33),(-.05,1.15),(.052,1.15),(.098,1.35)],.033),
 'axe':([(-.38,.92),(-.45,.73),(-.422,.52),(-.34,.405),(-.22,.50),(-.03,.58),(.08,.61),(.07,.75),(-.14,.77),(-.29,.76)],.057),
 'doubleaxe':([(-.37,.96),(-.47,.79),(-.44,.60),(-.33,.47),(-.24,.556),(-.07,.63),(.07,.63),(.24,.556),(.33,.47),(.44,.60),(.47,.79),(.37,.96),(.29,.83),(.10,.78),(-.10,.78),(-.29,.83)],.060),
 'hammer':([(-.32,.91),(-.36,.83),(-.36,.50),(-.30,.435),(.30,.435),(.35,.50),(.35,.83),(.30,.91)],.14),
}
for k,(pts,dep) in cuts.items():
 reset()
 if k in ('cutlass','sword','dagger'):
  shaft(.072,-.32)
  for z in (-.28,-.23,-.17,-.115,-.055):band('Grip winding',z,.060,.055,teal if k!='cutlass' else wood)
  piping('Decorative ocean brass guard',[(-.17,0,.085),(-.13,0,-.088),(-.02,0,-.12),(.13,0,.025),(.18,0,.10)],amber,.024)
  if k=='cutlass':piping('Curved basket silhouette',[(.16,0,.07),(.21,0,-.11),(.137,0,-.26),(.022,0,-.31)],amber,.026)
 else:
  shaft(1.26 if k=='spear' else .74,-1.0 if k=='spear' else -.63)
  for z in (-.54,-.48,-.41,-.35):band('Grip binding',z,.052,.058,wood)
 outline('Beveled game silhouette',pts,dep,iron if k=='hammer' else steel)
 if k in ('axe','doubleaxe','hammer'):
  y=-dep-.012
  for x,z,sz in [(0,.69,.045)] if k=='doubleaxe' else [(-.19,.68,.067)] if k=='axe' else [(-.18,.68,.077),(0,.68,.078),(.18,.68,.077)]:
   badge('Enamel emblem',x,z,y,sz,amber)
 elif k in ('sword','dagger','cutlass'):
  piping('Sea-green blade inlay',[(.017,-dep-.007,.16),(.025,-dep-.007,.29),(.02,-dep-.007,.39)],teal,.009)
 else:
  pennant=outline('Loose amber banner',[(-.02,1.15),(-.015,.70),(-.25,.72),(-.31,.82),(-.45,.80),(-.37,.98),(-.26,1.01),(-.13,1.14)],.01,amber)
 done(k)
reset()
shaft(.63,-.61)
tube('Round flanged iron head',[(.49,0,0,.11,.11),(.56,0,0,.23,.20),(.73,0,0,.27,.23),(.90,0,0,.20,.18),(.95,0,0,.09,.08)],iron,32)
for i in range(6):
 a=i*pi/3
 piping('Decorative copper raised rib',[(.13*cos(a),.116*sin(a),.52),(.233*cos(a),.207*sin(a),.60),(.278*cos(a),.244*sin(a),.73),(.20*cos(a),.183*sin(a),.88)],amber,.023)
done('mace')
reset()
piping('Curved amber fantasy bow outline',[(.26*cos(i*pi/36),.13*sin(i*pi/36),.89*(2*i/36-1)) for i in range(37)],wood,.042)
piping('Decorative display filament',[(.26,0,-.88),(0,-.043,.02),(-.26,0,.88)],pale,.009)
for z in (-.18,-.12,-.06,0,.06,.12,.18):
 piping('Indigo wrap',[(.045*cos(i*pi/8),.13+.045*sin(i*pi/8),z) for i in range(17)],iron,.016)
done('bow')
reset()
outline('Sealed carved crossbow prop silhouette',[(-.17,-.64),(.08,-.57),(.10,.42),(-.10,.51)],.071,wood)
piping('Swept ocean wing silhouette',[(-.75,0,.09),(-.50,0,.25),(-.30,.025,.22),(0,0,.39),(.30,.025,.22),(.50,0,.25),(.75,0,.09)],teal,.045)
piping('Fine bronze outline',[(-.72,-.018,.086),(-.5,-.033,.216),(0,-.045,.35),(.5,-.033,.216),(.72,-.018,.086)],amber,.015)
badge('Crossbow ocean insignia',0,.29,-.10,.084,amber)
done('crossbow')
# These are solid, sealed game display shapes only. No working components or mechanisms.
stock={
 'flintlock-pistol':([(-.26,-.39),(-.12,-.44),(.063,-.33),(.11,-.16),(.09,.08),(.055,.33),(-.11,.34),(-.17,.08),(-.19,-.08),(-.28,-.24)],.11,.43,wood),
 'flintlock-musket':([(-.28,-.88),(-.08,-.95),(.016,-.67),(.033,-.32),(.03,.82),(-.035,.91),(-.092,.70),(-.092,-.40),(-.22,-.68)],.062,1.41,iron),
 'pirate-pistol':([(-.33,-.42),(-.16,-.50),(-.03,-.41),(.081,-.20),(.072,.11),(.059,.33),(-.102,.35),(-.135,.107),(-.153,-.077),(-.249,-.22)],.074,.60,ivory),
}
for key,(body,w,top,col) in stock.items():
 reset();outline('Solid designer grip and body silhouette',body,w,col)
 outline('Sealed inlaid upper prop shape',[(-w,-.03),(w,-.03),(w*.66,top),(-w*.66,top)],w*.80,teal if key=='pirate-pistol' else iron)
 for z in ([.02,.21,.38] if key=='flintlock-pistol' else [.12,.56,1.26] if key=='flintlock-musket' else [.06,.45,.55]):
  badge('Decorative brass inlay',0,z,-w,.033,amber)
 done(key)
reset()
outline('Padded deck glove',[(-.24,-.34),(.23,-.34),(.29,-.06),(.26,.23),(.08,.29),(-.22,.27),(-.29,.03)],.10,wood)
for x in [-.19,-.065,.065,.19]:badge('Sea glass knuckle decoration',x,.16,-.115,.051,teal)
done('knuckle')
reset()
bpy.ops.mesh.primitive_uv_sphere_add(segments=36,ring_count=20,radius=.28);o=bpy.context.object;o.name='Sealed ceramic fantasy storm orb';o.data.materials.append(teal)
for y in (-.12,.12):
 piping('Ceramic amber wave',[(.257*cos(i*pi/24),y+.018*sin(i*pi/12),.257*sin(i*pi/24)) for i in range(49)],amber,.014)
band('Decorative ceramic crown',.24,.087,.087,amber)
done('bomb')
