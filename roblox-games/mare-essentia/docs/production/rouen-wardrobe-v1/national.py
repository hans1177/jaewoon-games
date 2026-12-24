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

import os
profiles=[
('england',(.045,.10,.22),(.72,.50,.14),'naval',.23,.19),
('netherlands',(.10,.11,.13),(.71,.66,.54),'doublet',.42,.13),
('france',(.045,.12,.22),(.61,.42,.12),'naval',.18,.19),
('denmark',(.07,.145,.11),(.38,.26,.14),'winter',.26,.26),
('sweden',(.11,.16,.22),(.57,.31,.16),'winter',.32,.20),
('venice',(.164,.048,.12),(.72,.40,.23),'longcoat',.17,.20),
('spain',(.20,.046,.065),(.65,.42,.20),'doublet',.38,.17),
('portugal',(.04,.155,.146),(.65,.51,.21),'naval',.24,.22),
('ottoman',(.047,.213,.159),(.61,.32,.13),'kaftan',.10,.32),
('swahili',(.64,.54,.38),(.085,.17,.26),'tunic',.19,.25),
('malabar',(.79,.673,.457),(.64,.39,.16),'wrap',.23,.22),
('japan',(.032,.10,.21),(.36,.29,.19),'wrap',.29,.31),
('china',(.088,.177,.245),(.43,.37,.26),'crossed',.22,.25),
('korea',(.25,.44,.47),(.72,.69,.61),'crossed',.37,.29),
('new_spain',(.33,.164,.097),(.06,.135,.22),'doublet',.44,.19)]
for key,c,e,cut,hem,sleeve_width in profiles:
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 wool=mat(key+' dye, woven fabric',c); binding=mat(key+' period trim',e)
 overlap=cut in ('kaftan','tunic','wrap','crossed')
 fronts= None if overlap else (-pi/2+.24,3*pi/2-.24)
 rings=[(hem,0,0,.44,.245),(.49,0,0,.407,.221),(.68,0,0,.35,.207),(.91,0,0,.304,.188),(1.13,0,0,.335,.215),(1.33,0,0,.376,.202),(1.47,0,0,.322,.185),(1.52,0,0,.217,.147)]
 rings=sorted(rings)
 shell=tube(key+' silhouette',rings,wool,36,*(fronts or (0,2*pi)),False)
 shell.modifiers.new('tailored thickness','SOLIDIFY').thickness=.014
 if not overlap:
  tube('tailored linen front',[(.65,0,0,.315,.187),(1.20,0,0,.312,.186),(1.48,0,0,.225,.143)],pale,30)
  for side in [-1,1]:
   piping('finished facing',[(side*.11,-.224,.67),(side*.079,-.192,.96),(side*.116,-.209,1.24),(side*.152,-.183,1.46)],binding,.012)
 else:
  s0=1 if cut in ('wrap','kaftan') else -1
  piping('crossed cloth opening',[(s0*.155,-.167,1.49),(s0*.06,-.218,1.3),(-s0*.09,-.227,1.12),(-s0*.205,-.198,.88)],binding,.018)
  belt=tube('woven closure',[(.69,0,0,.362,.221),(.745,0,0,.356,.216),(.785,0,0,.344,.207)],binding,34)
 for side in [-1,1]:
  cuff=.076+sleeve_width*.28
  tube('cut sleeve '+str(side),[(.63,side*.49,0,cuff,cuff*.82),(.78,side*.483,0,cuff*.96,cuff*.80),(1.0,side*.444,0,.122,.111),(1.20,side*.411,0,.142,.125),(1.42,side*.335,.012,.142,.139)],wool,26)
  tube('sleeve facing '+str(side),[(.64,side*.49,0,cuff+.008,cuff*.82+.009),(.73,side*.485,0,cuff+.009,cuff*.82+.009)],binding,24)
 if cut in ('winter','naval','longcoat'):
  tube('standing collar',[(1.44,0,0,.244,.163),(1.55,0,0,.225,.155),(1.6,0,0,.211,.148)],binding,30,-pi/2+.42,3*pi/2-.42,False)
 if cut in ('naval','doublet','winter','longcoat','kaftan'):
  for k in range(4 if cut!='doublet' else 3):
   bpy.ops.mesh.primitive_uv_sphere_add(segments=10,ring_count=6,radius=.018,location=(.092,-.225,.80+k*.120));ob=bpy.context.object;ob.scale=(1,.34,1);ob.data.materials.append(binding)
 for side in [-1,1]:
  model= ('wide pleated trouser' if cut in ('wrap','crossed') else 'mariner breeches')
  width=.172 if cut in ('wrap','crossed') else .137
  tube(model+str(side),[(-.28,side*.175,0,width*.68,.101),(-.12,side*.166,0,width,.128),(.13,side*.155,0,width,.143),(.47,side*.151,0,width*.98,.152),(.65,side*.14,0,.143,.153)],pale if cut in ('naval','tunic','wrap','kaftan') else wool,28)
 export('/tmp/mare-tailor/national/'+key+'-garment-source.glb',list(bpy.context.scene.objects))
