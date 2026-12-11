from pathlib import Path
import bpy, math
D=Path(__file__).resolve().parent/'extras'
D.mkdir(exist_ok=True)
# Brim radius, crown height, shoe height, trim, headwear cut; style direction only.
SETS={
'england':(.24,.19,.11,(.32,.20,.12),'cap'),'netherlands':(.28,.13,.12,(.17,.14,.10),'brim'),
'france':(.26,.12,.09,(.34,.19,.11),'cap'),'denmark':(.19,.27,.23,(.26,.18,.11),'winter'),
'sweden':(.18,.24,.22,(.25,.21,.16),'winter'),'venice':(.23,.21,.10,(.39,.20,.10),'cap'),
'spain':(.25,.16,.12,(.42,.22,.11),'brim'),'portugal':(.28,.14,.10,(.30,.23,.12),'brim'),
'ottoman':(.26,.26,.10,(.70,.60,.40),'wrap'),'swahili':(.19,.19,.065,(.32,.24,.18),'woven'),
'malabar':(.22,.17,.055,(.60,.45,.24),'wrap'),'japan':(.34,.14,.065,(.44,.31,.15),'cone'),
'china':(.23,.16,.105,(.34,.22,.14),'woven'),'korea':(.27,.15,.064,(.39,.27,.13),'brim'),
'new_spain':(.30,.13,.12,(.37,.22,.16),'brim')}
def clear():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def loft(name,rings,c):
 n=32;vs=[];fs=[]
 for z,cx,cy,rx,ry in rings:
  vs.extend((cx+rx*math.cos(i*math.tau/n),cy+ry*math.sin(i*math.tau/n),z) for i in range(n))
 for j in range(len(rings)-1):
  fs.extend((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for i in range(n))
 fs.extend([tuple(reversed(range(n))),tuple(range(len(vs)-n,len(vs)))])
 m=bpy.data.meshes.new(name);m.from_pydata(vs,[],fs);m.update();o=bpy.data.objects.new(name,m);bpy.context.collection.objects.link(o)
 a=bpy.data.materials.new(name);a.diffuse_color=(*c,1);m.materials.append(a)
 for f in m.polygons:f.use_smooth=len(f.vertices)==4
 return o
def save(name):
 bpy.ops.export_scene.gltf(filepath=str(D/(name+'.glb')),export_format='GLB',export_yup=True)
for k,(r,h,boot,c,style) in SETS.items():
 dark=tuple(x*.62 for x in c)
 clear()
 if style=='cone':
  loft('Tapered straw hat',[(0,0,0,r,r*.91),(.024,0,0,r*.97,r*.89),(h,0,0,.053,.055),(h+.01,0,0,.015,.015)],c)
 else:
  if style in ['brim','cap']:
   loft('Separate brim',[(.007,0,0,r,r*.88),(.025,0,0,r*.96,r*.86)],dark)
  top=.13 if style in ['wrap','winter'] else .158
  loft('Headwear crown',[(.019,0,0,.164,.145),(h*.45,0,.01,.173,.15),(h*.86,0,.012,top,.12),(h,0,.013,top*.67,.075)],c)
  for i in range(1,5 if style=='wrap' else 3 if style in ['winter','woven'] else 1):
   z=.028+i*h*.12
   loft('Bound headwear band',[(z,0,.008,.175-i*.002,.152),(z+.014,0,.008,.175-i*.002,.152)],dark)
 save('captain_'+k+'_hat')
 for hand,side in [('left',1),('right',-1)]:
  clear()
  loft('Footwear sole',[(0,side*.009,-.065,.087,.155),(.022,side*.009,-.065,.088,.158)],dark)
  loft('Footwear upper',[(.022,side*.009,-.064,.085,.151),(.055,side*.003,-.059,.082,.141),(max(.058,boot*.43),0,-.018,.070,.095),(boot,0,.013,.061,.066)],c)
  for i in range(2 if boot<.075 else 1):
   z=.052+.009*i
   loft('Woven instep binding',[(z,0,-.070+i*.035,.076,.031),(z+.012,0,-.069+i*.035,.076,.030)],dark if i else tuple(min(.9,x*1.16) for x in c))
  save('captain_'+k+'_shoe_'+hand)
 clear()
 if style in ['wrap','woven','cone']:
  loft('Separate trade charm',[(.005,0,0,.039,.015),(.055,0,0,.057,.023),(.117,0,0,.035,.018)],c)
  loft('Charm inset',[(.044,0,-.022,.023,.004),(.079,0,-.022,.021,.004)],(.48,.36,.17))
 else:
  loft('Separate belt pouch',[(-.096,0,0,.057,.025),(-.074,0,0,.083,.043),(.025,0,0,.084,.044),(.065,0,.005,.066,.029)],dark)
  loft('Pouch flap',[(.018,0,-.031,.065,.017),(.063,0,-.02,.069,.021)],c)
 save('captain_'+k+'_accessory')
