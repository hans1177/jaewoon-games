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
def loft(name,rings,c,foot_side=0,open_top=False,roughness=None,inner_rings=None,closed_crown=False):
 n=32;vs=[];fs=[]
 rings=list(rings)
 outer_count=len(rings)
 if inner_rings is not None:
  # Explicit same-order inner surface: the lower rim stays open for fit.
  rings.extend(inner_rings)
 if open_top:
  # The last outer ankle ring turns into a rim and an inner lining.
  # Close only the inner floor; never cap the actual foot opening.
  z,cx,cy,rx,ry=rings[-1]
  floor_z=rings[0][0]+.008
  rings.extend([(z,cx,cy,rx-.005,ry-.005),
                (floor_z,cx,cy,(rx-.005)*.82,(ry-.005)*.82)])
 for z,cx,cy,rx,ry in rings:
  for i in range(n):
   angle=i*math.tau/n
   along=math.sin(angle);across=math.cos(angle)
   # Toe box follows the medial big-toe side; heel narrows. Fade the
   # asymmetry out as the cross section approaches the ankle.
   strength=max(0.,min(1.,(ry-.075)/.070)) if foot_side else 0.
   taper=1.+strength*(.10*max(0.,-along)-.19*max(0.,along))
   toe_shift=-foot_side*rx*.14*strength*max(0.,-along)
   vs.append((cx+rx*taper*across+toe_shift,cy+ry*along,z))
 if inner_rings is None:
  for j in range(len(rings)-1):
   fs.extend((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for i in range(n))
  fs.extend([tuple(reversed(range(n))),tuple(range(len(vs)-n,len(vs)))])
 else:
  # Build a two-sided shell without a disk across the head opening.
  inner_count=len(inner_rings);offset=outer_count*n
  for j in range(outer_count-1):
   fs.extend((j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i) for i in range(n))
  for j in range(inner_count-1):
   fs.extend((offset+j*n+i,offset+(j+1)*n+i,offset+(j+1)*n+(i+1)%n,offset+j*n+(i+1)%n) for i in range(n))
  fs.extend(((i+1)%n,i,offset+i,offset+(i+1)%n) for i in range(n))
  outer_top=(outer_count-1)*n;inner_top=(len(rings)-1)*n
  if closed_crown:
   fs.extend([tuple(range(outer_top,outer_top+n)),tuple(reversed(range(inner_top,inner_top+n)))])
  else:
   fs.extend((outer_top+i,outer_top+(i+1)%n,inner_top+(i+1)%n,inner_top+i) for i in range(n))
 m=bpy.data.meshes.new(name);m.from_pydata(vs,[],fs);m.update();o=bpy.data.objects.new(name,m);bpy.context.collection.objects.link(o)
 a=bpy.data.materials.new(name);a.diffuse_color=(*c,1)
 if roughness is not None:
  a.use_nodes=True
  bsdf=a.node_tree.nodes.get('Principled BSDF')
  bsdf.inputs['Base Color'].default_value=(*c,1)
  bsdf.inputs['Roughness'].default_value=roughness
  bsdf.inputs['Metallic'].default_value=0.
 m.materials.append(a)
 for f in m.polygons:f.use_smooth=len(f.vertices)==4
 return o
def save(name):
 bpy.ops.export_scene.gltf(filepath=str(D/(name+'.glb')),export_format='GLB',export_yup=True)
for k,(r,h,boot,c,style) in SETS.items():
 dark=tuple(x*.62 for x in c)
 clear()
 if style=='cone':
  # Thin tapered woven shell with a continuous open underside.
  crown=[(0,0,0,r,r*.91),(.024,0,0,r*.97,r*.89),(h,0,0,.053,.055),(h+.01,0,0,.015,.015)]
  lining=[(z-(.006 if i==len(crown)-1 else 0),cx,cy,rx-.005,ry-.005) for i,(z,cx,cy,rx,ry) in enumerate(crown)]
  loft('Tapered straw hat',crown,c,roughness=.78,inner_rings=lining,closed_crown=True)
 else:
  if style in ['brim','cap']:
   # Annular brim, rounded at the edge; the center must not block the head.
   brim=[(.007,0,0,r*.97,r*.86),(.013,0,0,r,r*.88),(.020,0,0,r*.99,r*.87),(.025,0,0,r*.96,r*.86)]
   brim_inner=[(z,0,0,.158,.139) for z,*_ in brim]
   loft('Separate brim',brim,dark,roughness=.62,inner_rings=brim_inner)
  top=.13 if style in ['wrap','winter'] else .158
  crown=[(.019,0,0,.164,.145),(h*.45,0,.01,.173,.15),(h*.86,0,.012,top,.12),(h,0,.013,top*.67,.075)]
  lining=[(z-(.006 if i==len(crown)-1 else 0),cx,cy,rx-.006,ry-.006) for i,(z,cx,cy,rx,ry) in enumerate(crown)]
  loft('Headwear crown',crown,c,roughness=.76,inner_rings=lining,closed_crown=True)
  for i in range(1,5 if style=='wrap' else 3 if style in ['winter','woven'] else 1):
   z=.028+i*h*.12
   band=[]
   # Interpolate the actual crown section to keep the binding attached,
   # rather than stamping a solid oval across the head.
   for height in (z,z+.014):
    for a,b in zip(crown,crown[1:]):
     if a[0]<=height<=b[0]:
      t=(height-a[0])/(b[0]-a[0])
      cx,cy,rx,ry=(a[j]+(b[j]-a[j])*t for j in range(1,5))
      band.append((height,cx,cy,rx+.004,ry+.004))
      break
   if len(band)==2:
    inner=[(height,cx,cy,rx-.006,ry-.006) for height,cx,cy,rx,ry in band]
    loft('Bound headwear band',band,dark,roughness=.79,inner_rings=inner)
 save('captain_'+k+'_hat')
 for hand,side in [('left',1),('right',-1)]:
  clear()
  # Independent left/right geometry with the same sole plane and rounded welt.
  loft('Footwear sole',[(0,side*.009,-.065,.084,.152),(.004,side*.009,-.065,.087,.155),
       (.018,side*.009,-.065,.088,.158),(.022,side*.009,-.065,.085,.154)],
       dark,foot_side=side,roughness=.76)
  if boot<.075:
   # Sandal footbed must stay below the instep. The previous fixed .055/.058
   # sections reversed height for low footwear and could seal the foot.
   loft('Footwear upper',[(.022,side*.009,-.064,.084,.151),
        (.027,side*.009,-.064,.086,.152),(.033,side*.009,-.064,.082,.147)],
        c,foot_side=side,roughness=.83)
   for i in range(2):
    # A genuinely open arch with a closed, thin band cross section.
    # Keep the existing mesh/material names for later binding.
    cy=-.104+i*.081;spread=.079-i*.008;rise=boot-.029
    vs=[];fs=[];steps=12
    for j in range(steps+1):
     t=j/steps;u=2*t-1
     x=side*.006+spread*u
     z=.030+rise*math.sin(math.pi*t)
     half=.018
     vs.extend([(x,cy-half,z-.005),(x,cy+half,z-.005),
                (x,cy+half,z),(x,cy-half,z)])
    for j in range(steps):
     fs.extend((4*j+k,4*j+(k+1)%4,4*(j+1)+(k+1)%4,4*(j+1)+k) for k in range(4))
    fs.extend([tuple(reversed(range(4))),tuple(range(4*steps,4*steps+4))])
    name='Woven instep binding'
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(vs,[],fs);mesh.update()
    obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj)
    mat=bpy.data.materials.new(name);tone=dark if i else tuple(min(.9,x*1.16) for x in c)
    mat.diffuse_color=(*tone,1);mat.use_nodes=True
    bsdf=mat.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value=(*tone,1);bsdf.inputs['Roughness'].default_value=.80
    mesh.materials.append(mat)
  else:
   # Closed shoe/boot: continuous rising upper, a real ankle aperture,
   # and inner lining. Keep the toe and ankle dimensions independent.
   loft('Footwear upper',[(.022,side*.009,-.064,.085,.151),
        (.022+(boot-.022)*.31,side*.003,-.059,.082,.141),
        (.022+(boot-.022)*.65,0,-.018,.070,.095),
        (boot,0,.013,.061,.066)],c,foot_side=side,open_top=True,roughness=.60)
   z=.022+(boot-.022)*.48
   loft('Woven instep binding',[(z,0,-.070,.076,.031),
        (z+.008,0,-.069,.076,.030)],tuple(min(.9,x*1.16) for x in c),roughness=.68)
  save('captain_'+k+'_shoe_'+hand)
 clear()
 if style in ['wrap','woven','cone']:
  loft('Separate trade charm',[(.005,0,0,.035,.012),(.012,0,0,.043,.017),(.055,0,0,.057,.023),
       (.110,0,0,.039,.019),(.117,0,0,.035,.018)],c,roughness=.55)
  loft('Charm inset',[(.044,0,-.022,.021,.003),(.048,0,-.023,.023,.005),
       (.075,0,-.023,.022,.005),(.079,0,-.022,.021,.003)],(.48,.36,.17),roughness=.43)
 else:
  # A pouch with a shaped body and an actual curved flap; preserve names.
  loft('Separate belt pouch',[(-.096,0,0,.052,.022),(-.083,0,0,.071,.036),(-.074,0,0,.083,.043),
       (.025,0,0,.084,.044),(.057,0,.005,.072,.032),(.065,0,.005,.066,.029)],dark,roughness=.60)
  loft('Pouch flap',[(.018,0,-.031,.061,.012),(.026,0,-.033,.071,.015),
       (.049,0,-.028,.073,.018),(.063,0,-.02,.069,.019)],c,roughness=.63)
 save('captain_'+k+'_accessory')
