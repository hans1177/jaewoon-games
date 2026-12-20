import bpy, math
from pathlib import Path
from mathutils import Vector
D=Path(__file__).resolve().parent
P={
 'joseon-m':('korea',.57,-.06,.12,(.53,.40,.29),(.46,.34,.23)),
 'joseon-f':('korea',1.00,.35,-.11,(.37,.14,.085),(.23,.30,.20)),
 'edo-m':('japan',.61,-.05,.18,(.13,.23,.30),(.16,.20,.24)),
 'edo-f':('japan',.77,.45,-.04,(.32,.17,.28),(.32,.17,.28)),
 'ming-m':('china',.23,.10,.30,(.19,.29,.38),(.25,.21,.17)),
 'ming-f':('china',.74,.09,.17,(.48,.24,.16),(.22,.33,.38)),
}
def mat(n,c):
 m=bpy.data.materials.new(n);m.diffuse_color=(*c,1);return m
def mesh(n,vs,fs,m,rig,groups=None):
 d=bpy.data.meshes.new(n);d.from_pydata(vs,[],fs);d.update();o=bpy.data.objects.new(n,d);bpy.context.collection.objects.link(o);d.materials.append(m)
 if rig:
  if groups is None:groups={'LowerTorso':list(range(len(vs)))}
  for g,idx in groups.items():
   if idx:o.vertex_groups.new(name=g).add(idx,1,'REPLACE')
  o.modifiers.new('Skeleton','ARMATURE').object=rig
 return o
def tube(n,rings,c,rig,pleats=0,kind='skirt',offset=0):
 N=96;vs=[];groups={}
 for z,rx,ry in rings:
  for i in range(N):
   a=i*math.tau/N
   f=1+(0.025*math.cos(3*a+.25)+(.054*math.cos(pleats*a) if pleats else 0))
   if kind=='panel' and abs(math.sin(a))>.92:f=1
   x=offset+rx*math.cos(a)*f;y=ry*math.sin(a)*f
   vs.append((x,y,z))
   g='LowerTorso' if z>.69 else ('Left' if x>0 else 'Right')+('UpperLeg' if z>.22 else 'LowerLeg')
   groups.setdefault(g,[]).append(len(vs)-1)
 fs=[(k*N+i,k*N+(i+1)%N,(k+1)*N+(i+1)%N,(k+1)*N+i) for k in range(len(rings)-1) for i in range(N)]
 o=mesh(n,vs,fs,mat(n,c),rig,groups if kind not in ('body','belt') else {('UpperTorso' if kind=='body' else 'LowerTorso'):list(range(len(vs)))})
 for f in o.data.polygons:f.use_smooth=True
 return o
def line(n,pts,r,c,rig,g='UpperTorso'):
 cu=bpy.data.curves.new(n,'CURVE');cu.dimensions='3D';cu.bevel_depth=r;cu.bevel_resolution=2
 s=cu.splines.new('POLY');s.points.add(len(pts)-1)
 for v,p in zip(s.points,pts):v.co=(*p,1)
 ob=bpy.data.objects.new(n,cu);bpy.context.collection.objects.link(ob);cu.materials.append(mat(n,c))
 bpy.ops.object.select_all(action='DESELECT');ob.select_set(True);bpy.context.view_layer.objects.active=ob;bpy.ops.object.convert(target='MESH')
 ob.vertex_groups.new(name=g).add(list(range(len(ob.data.vertices))),1,'REPLACE');ob.modifiers.new('Skeleton','ARMATURE').object=rig
for key,(ref,hem,sleeve,body,upper,lower) in P.items():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 bpy.ops.import_scene.gltf(filepath=str(D.parent/'skinned'/(ref+'-garment-fit-v1.glb')))
 rig=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
 for o in list(bpy.context.scene.objects):
  if o.type!='MESH':continue
  n=o.name.lower()
  if n.endswith('silhouette') or 'trouser' in n or n.startswith(('woven closure','crossed cloth')):
   bpy.data.objects.remove(o,do_unlink=True);continue
  M=o.matrix_world.copy();inv=M.inverted()
  for v in o.data.vertices:
   x,y,z=M@v.co
   if n.endswith('silhouette'):
    t=max(0,min(1,(1.42-z)/.8));z=1.42+(z-1.42)*(1+(0.65-hem)*1.5);x*=1+body*t
   elif n.startswith(('cut sleeve','sleeve facing')):
    f=max(0,min(1,(1.28-z)/.60)); x=(.44 if x>0 else -.44)+(x-(.44 if x>0 else -.44))*(1+sleeve*f); y*=1+sleeve*f;z-=f*max(0,sleeve)*.24
   v.co=inv@Vector((x,y,z))
  for i in range(len(o.data.materials)):o.data.materials[i]=mat(o.name,upper if not n.startswith('sleeve facing') else tuple(c*.7 for c in upper))
 profiles={
 'joseon-m':[(.62,.325,.196),(.71,.31,.193),(.95,.283,.197),(1.19,.30,.188),(1.36,.36,.159),(1.43,.245,.123),(1.45,.103,.084)],
 'joseon-f':[(.94,.298,.188),(1.01,.278,.194),(1.19,.269,.182),(1.36,.337,.153),(1.43,.235,.121),(1.452,.101,.084)],
 'edo-m':[(.71,.284,.161),(.85,.292,.174),(1.19,.291,.181),(1.34,.36,.154),(1.425,.262,.117),(1.454,.103,.086)],
 'edo-f':[(.80,.258,.152),(.92,.257,.167),(1.18,.264,.180),(1.36,.339,.148),(1.425,.24,.111),(1.451,.10,.085)],
 'ming-m':[(.805,.278,.176),(1.09,.267,.173),(1.35,.352,.161),(1.438,.234,.12),(1.458,.104,.087)],
 'ming-f':[(.735,.289,.188),(.85,.281,.184),(1.13,.268,.190),(1.36,.35,.157),(1.438,.218,.116),(1.456,.103,.086)],
 }
 tube('Cut garment body '+key,profiles[key],upper,rig,3,'body')
 cream=(.77,.68,.53);dark=tuple(c*.54 for c in upper)
 if key=='joseon-m':
  for s in (-1,1):
   tube('Roomy baji leg',[(.65,.154,.159),(.49,.195,.174),(.25,.194,.17),(.10,.146,.133),(.045,.116,.103),(-.21,.094,.09)],lower,rig,8,offset=.158*s)
   tube('Daenim ankle tie',[(.10,.151,.138),(.057,.129,.123)],(.65,.52,.35),rig,0,'skirt',.158*s)
 elif key=='joseon-f':
  tube('High gathered chima',[(.97,.265,.178),(.84,.29,.193),(.58,.354,.235),(.28,.407,.257),(-.24,.48,.29)],lower,rig,26)
 elif key=='edo-m':
  for s in(-1,1):
   tube('Hakama divided pleats',[(.738,.152,.156),(.57,.163,.193),(.27,.184,.195),(-.22,.204,.209)],lower,rig,9,offset=.165*s)
  tube('Narrow kosode waist sash',[(.815,.302,.191),(.748,.31,.201)],dark,rig,0,'belt')
 elif key=='edo-f':
  tube('Straight overlapping kosode',[(.90,.259,.168),(.70,.278,.179),(.31,.30,.185),(-.23,.295,.174)],lower,rig)
  tube('Woven obi broad sash',[(.95,.266,.191),(.80,.283,.205),(.75,.285,.204)],(.59,.41,.21),rig,0,'belt')
  line('Obi back knot',[(-.13,.182,.858),(0,.265,.877),(.13,.18,.86)],.055,(.56,.39,.21),rig,'LowerTorso')
  line('Kosode front overlap',[(.15,-.193,.745),(.12,-.193,.26),(.12,-.183,-.21)],.010,dark,rig,'LowerTorso')
 elif key=='ming-m':
  tube('Long robe hem and side flare',[(.86,.285,.183),(.58,.31,.197),(.20,.35,.215),(-.09,.375,.226)],upper,rig,8)
  tube('Narrow woven belt',[(.84,.295,.199),(.812,.298,.201)],dark,rig,0,'belt')
 else:
  tube('Flat-front pleated skirt',[(.77,.264,.183),(.58,.296,.207),(.22,.358,.237),(-.23,.392,.263)],lower,rig,27,'panel')
  for x in [-.126,.126]:line('Skirt flat panel edge',[(x,-.194,.72),(x*1.2,-.232,.25),(x*1.4,-.255,-.21)],.008,cream,rig,'LowerTorso')
 if key.startswith('joseon'):
  line('Jeogori folded collar',[(.14,-.115,1.445),(.065,-.19,1.35),(-.055,-.224,1.24),(-.12,-.229,1.17)],.020,cream,rig)
  line('Goreum ribbon',[(.092,-.239,1.17),(.167,-.245,1.21),(.15,-.253,1.145),(.092,-.239,1.17),(.064,-.239,.94)],.018,dark,rig)
  line('Goreum second tail',[(.097,-.24,1.17),(.037,-.244,1.21),(.020,-.241,1.16),(.097,-.24,1.17),(.12,-.24,1.02)],.018,dark,rig)
 elif key=='ming-m':
  line('Round-collar yuanlingpao',[(-.13,-.120,1.45),(-.084,-.128,1.425),(0,-.143,1.405),(.083,-.128,1.425),(.13,-.120,1.45)],.024,cream,rig)
  line('Discreet wrap seam',[(.13,-.14,1.45),(.22,-.155,1.27),(.21,-.17,1.01)],.009,dark,rig)
 else:
  line('Cloth collar line',[(.145,-.105,1.445),(.073,-.177,1.32),(-.035,-.211,1.18),(-.13,-.225,1.02)],.018 if key.startswith('edo') else .025,cream,rig)
  line('Inner collar',[(-.14,-.115,1.445),(-.055,-.19,1.31),(.023,-.215,1.235)],.016,cream,rig)
 bpy.ops.export_scene.gltf(filepath=str(D/(key+'.glb')),export_format='GLB',export_yup=True)
