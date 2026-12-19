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
base={
'weapon-sword':[(0,1.05),(-.11,.76),(-.12,.0),(.115,0),(.10,.74)],
'weapon-dagger':[(.03,.57),(-.10,.33),(-.11,0),(.09,0),(.12,.32)],
'weapon-spear':[(0,1.4),(-.10,1.08),(-.05,.91),(.06,.91),(.105,1.08)],
'weapon-axe':[(-.29,.84),(-.35,.64),(-.32,.37),(-.16,.42),(.067,.53),(.08,.72)],
'weapon-doubleaxe':[(-.33,.91),(-.4,.74),(-.33,.49),(-.10,.59),(.11,.59),(.34,.49),(.4,.74),(.33,.91),(.10,.82),(-.10,.82)],
'weapon-hammer':[(-.28,.80),(-.30,.56),(.26,.56),(.31,.80),(.22,.90),(-.20,.90)],
'weapon-mace':[(0,.94),(-.18,.84),(-.20,.63),(-.13,.48),(.14,.48),(.20,.63),(.18,.84)],
}
for k,outline in base.items():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 if k in ['weapon-sword','weapon-dagger']:
  shaft(-.025,-.31);piping('distinct brass crosspiece',[(-.17,0,-.015),(0,0,-.036),(.18,0,-.012)],gold,.026)
 else:shaft(.98 if k=='weapon-spear' else .69,-.82 if k=='weapon-spear' else -.61)
 shape=box_mesh('fantasy game prop profile',outline,.048 if k in ['weapon-sword','weapon-dagger','weapon-spear'] else .082,steel)
 export('/tmp/mare-tailor/props/'+k+'-visual-source.glb',list(bpy.context.scene.objects))
for k in ['weapon-bow','weapon-crossbow','weapon-knuckle','weapon-flintlock-musket','weapon-flintlock-pistol','weapon-pirate-pistol','weapon-bomb']:
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 if k=='weapon-bow':
  piping('Fantasy crescent display outline',[(.34*math.cos(i*pi/30),0, .75*(2*i/30-1)) for i in range(31)],gold,.034)
 elif k=='weapon-crossbow':
  box_mesh('Decorative wooden silhouette',[(-.16,-.6),(.10,-.55),(.1,.45),(-.12,.49)],.075,black)
  piping('Fantasy sweeping crest',[(-.62,0,.16),(-.39,0,.37),(0,0,.42),(.39,0,.37),(.62,0,.16)],gold,.042)
 elif k=='weapon-knuckle':
  piping('Fictional hand insignia',[(-.25,0,-.03),(-.2,0,.14),(.19,0,.14),(.25,0,-.03),(-.25,0,-.03)],gold,.042)
 elif k=='weapon-bomb':
  bpy.ops.mesh.primitive_uv_sphere_add(segments=36,ring_count=20,radius=.28);o=bpy.context.object;o.name='Sealed fantasy prop sphere';o.data.materials.append(steel);tube('Heraldic collar',[(.23,0,0,.104,.104),(.32,0,0,.081,.081)],gold,28)
 else:
  length=1.45 if k=='weapon-flintlock-musket' else (.72 if k=='weapon-pirate-pistol' else .85)
  curve=.19 if k=='weapon-pirate-pistol' else .12
  box_mesh('Sealed decorative stock profile',[(-.26,-.34),(-.05,-.39),(.03,-.21),(.07,0),(.06,length*.66),(-.11,length*.64),(-.1,.08),(-.13,-curve)],.083,black)
  box_mesh('Solid nonfunctional display ridge',[(-.065,-.01),(.056,-.01),(.053,length),(-.046,length)],.062,steel)
  piping('Brass side inlay',[(-.15,-.091,-.20),(-.07,-.10,.05),(-.066,-.10,length*.54)],gold,.022)
 export('/tmp/mare-tailor/props/'+k+'-visual-source.glb',list(bpy.context.scene.objects))
