import bpy, math
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
root=Path(__file__).resolve().parent.parent
out=root/'style-v3';out.mkdir(exist_ok=True)
def trim(name,points,radius,color,rig):
    c=bpy.data.curves.new(name,'CURVE');c.dimensions='3D';c.bevel_depth=radius;c.bevel_resolution=2
    q=c.splines.new('POLY');q.points.add(len(points)-1)
    for v,xyz in zip(q.points, points):v.co=(*xyz,1)
    o=bpy.data.objects.new(name,c);bpy.context.collection.objects.link(o)
    m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);c.materials.append(m)
    bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o;bpy.ops.object.convert(target='MESH')
    vg=o.vertex_groups.new(name='UpperTorso');vg.add(list(range(len(o.data.vertices))),1,'REPLACE')
    arm=o.modifiers.new('Cloth anchor','ARMATURE');arm.object=rig
    return o
def ease(x): x=max(0,min(1,x));return x*x*(3-2*x)
profiles={
'korea':(.46,.12,.05,-.10,.46),
'china':(-.16,-.34,-.04,.035,.38),
'japan':(.34,.52,.18,-.025,1.65),
}
for key,(hem,sleeve,body,collar,belt) in profiles.items():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 bpy.ops.import_scene.gltf(filepath=str(root/'skinned'/(key+'-garment-fit-v1.glb')))
 for o in tuple(bpy.context.scene.objects):
  if o.type!='MESH':continue
  a=o.name.lower()
  M=o.matrix_world.copy(); inv=M.inverted()
  for v in o.data.vertices:
   p=M@v.co
   x,y,z=p
   if a.startswith('cut sleeve') or a.startswith('sleeve facing'):
    lower=ease((1.19-z)/.55); shoulder=ease((z-1.20)/.20)
    sign=1 if x>0 else -1
    center=sign*(.44+.043*lower)
    x=center+(x-center)*(1+sleeve*lower)-sign*.045*shoulder
    y=y*(1+sleeve*.7*lower)
    z+=.046*shoulder+(0.045*lower if key=='china' else -0.018*lower if key=='japan' else .018*lower)
   elif a.endswith('silhouette'):
    bottom=ease((.78-z)/.50)
    z+=hem*bottom*.60
    x*=1+body*bottom
   elif a.startswith('crossed cloth'):
    y-=.027
    z+=collar*ease((z-1.02)/.46)
    x*=1.12 if key=='korea' else .62 if key=='china' else 1.30
   elif a.startswith('woven closure'):
    z=.74+(z-.74)*belt+(.045 if key=='japan' else -.028 if key=='china' else .015)
    y*=1.07
   elif 'trouser' in a:
    low=ease((.32-z)/.60); cx=.16 if x>0 else -.16
    x=cx+(x-cx)*(1+(.23 if key=='japan' else .12 if key=='korea' else -.14)*low)
   v.co=inv@Vector((x,y,z))
  o.data.update()
  if key=='korea' and a.startswith('woven closure'):o.hide_render=True;bpy.data.objects.remove(o,do_unlink=True)
 rig=next(o for o in bpy.context.scene.objects if o.type=='ARMATURE')
 if key=='korea':
  trim('Ivory collar edge',[(.155,-.19,1.46),(.06,-.282,1.33),(-.11,-.27,1.18)],.018,(.94,.85,.68),rig)
  trim('Goreum sash left',[(-.10,-.275,1.15),(-.23,-.255,1.19),(-.17,-.29,1.10),(-.10,-.275,1.15),(-.12,-.29,.88)],.022,(.56,.19,.16),rig)
  trim('Goreum sash right',[(-.10,-.278,1.15),(.01,-.277,1.19),(.05,-.258,1.14),(-.10,-.278,1.15),(.01,-.281,.96)],.022,(.56,.19,.16),rig)
 elif key=='china':
  trim('Stand collar',[(-.15,-.11,1.48),(-.10,-.16,1.55),(.10,-.16,1.55),(.15,-.11,1.48)],.025,(.20,.31,.33),rig)
  for z in [1.29,1.16,1.03,.90]:
   trim('Cloth frog',[(.13,-.255,z),(.18,-.265,z+.018),(.23,-.235,z)],.015,(.67,.49,.30),rig)
 else:
  trim('Obi upper edge',[(-.32,-.176,.86),(-.22,-.245,.86),(.22,-.245,.86),(.32,-.176,.86)],.017,(.13,.20,.28),rig)
  trim('Cross collar',[(.15,-.18,1.45),(.07,-.263,1.28),(-.12,-.27,1.08),(-.22,-.25,.89)],.017,(.75,.70,.55),rig)
 # Project details onto the coat surface to follow cloth instead of floating in front.
 coat=next(o for o in bpy.context.scene.objects if o.type=='MESH' and o.name.lower().endswith('silhouette'))
 sash=next((o for o in bpy.context.scene.objects if o.type=='MESH' and o.name.lower().startswith('woven closure')),coat)
 def surface(o):
  return BVHTree.FromPolygons([o.matrix_world @ v.co for v in o.data.vertices],[tuple(p.vertices) for p in o.data.polygons])
 bvh=surface(coat); sash_bvh=surface(sash)
 def stitch(name,xz,col,r=.006):
  points=[]
  for x,z in xz:
   hit,normal,_,_=(sash_bvh if name.startswith('Obi') else bvh).ray_cast(Vector((x,-2,z)),Vector((0,1,0)),4)
   if hit is None:return
   points.append((x,hit.y-r*.90,z))
  trim(name,points,r,col,rig)
 if key=='korea':
  thread=(.68,.49,.35)
  for u in (.00,.025):
   stitch('Double seam following crossed jeogori edge',[(x+u,z) for x,z in [(.13,1.36),(.05,1.28),(-.04,1.21),(-.13,1.14)]],thread)
  stitch('Low folded hem facing',[(-.27,.73),(-.15,.75),(0,.75),(.15,.75),(.27,.73)],(.46,.20,.16),.010)
 elif key=='china':
  stitch('Bound side-opening seam',[(.14,z) for z in [1.35,1.18,1.02,.85,.65,.54]],(.10,.17,.18),.011)
  for x in (.17,.215):
   for z in (.90,1.03,1.16,1.29):
    stitch('Paired closure embroidery',[(x-.012,z),(x,z+.012),(x+.012,z),(x,z-.012),(x-.012,z)],(.78,.58,.32),.006)
 else:
  # A restrained geometric sash motif, not a crest or printed illustration.
  for x in (-.21,-.14,-.07,0,.07,.14,.21):
   stitch('Obi repeat diamond',[(x-.021,.76),(x,.784),(x+.021,.76),(x,.736),(x-.021,.76)],(.69,.54,.32),.006)
  stitch('Outer front folded seam',[(.12,1.39),(.03,1.24),(-.07,1.09),(-.17,.94)],(.37,.32,.23),.008)
 bpy.ops.export_scene.gltf(filepath=str(out/(key+'-garment-fit-v3.glb')),export_format='GLB',export_yup=True)
