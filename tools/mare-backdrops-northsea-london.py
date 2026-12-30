"""Rebuild two original Mare scene assets in Blender: --background --python this.py -- OUTPUT_DIR."""
import bpy
from math import sin, cos, exp, tau
from mathutils import Vector
from pathlib import Path
import random
import sys

OUT = Path(sys.argv[sys.argv.index("--")+1]); OUT.mkdir(parents=True, exist_ok=True)

def mat(name, rgb, rough=.92):
    m=bpy.data.materials.new(name); m.diffuse_color=(*rgb,1); m.use_nodes=True
    p=m.node_tree.nodes.get("Principled BSDF"); p.inputs["Base Color"].default_value=(*rgb,1)
    p.inputs["Roughness"].default_value=rough
    return m

def mesh(name, vs, fs, materials, indices=None):
    data=bpy.data.meshes.new(name); data.from_pydata(vs,[],fs); data.update()
    ob=bpy.data.objects.new(name,data); bpy.context.collection.objects.link(ob)
    for m in materials: data.materials.append(m)
    if indices:
        for poly, i in zip(data.polygons, indices): poly.material_index=i
    return ob

def box(name, loc, dims, material):
    x,y,z=loc; a,b,c=(u/2 for u in dims)
    return mesh(name,[(x+u*a,y+v*b,z+w*c) for w in (-1,1) for v in (-1,1) for u in (-1,1)],
                [(0,2,3,1),(4,5,7,6),(0,1,5,4),(1,3,7,5),(3,2,6,7),(2,0,4,6)],[material])

def gable(name,x,y,z,w,d,h,m,rotation=0):
    vs=[]
    for a,b,c in [(-w/2,-d/2,0),(w/2,-d/2,0),(0,-d/2,h),(-w/2,d/2,0),(w/2,d/2,0),(0,d/2,h)]:
        vs.append((x+a*cos(rotation)-b*sin(rotation),y+a*sin(rotation)+b*cos(rotation),z+c))
    return mesh(name,vs,[(0,1,2),(3,5,4),(0,2,5,3),(2,1,4,5),(0,3,4,1)],[m])

def cone(name, loc, r1,r2,depth,m,n=7):
    x,y,z=loc; vs=[(x+r*cos(tau*i/n),y+r*sin(tau*i/n),z+d) for r,d in [(r1,0),(r2,depth)] for i in range(n)]
    fs=[tuple(reversed(range(n))),tuple(range(n,2*n))]
    fs.extend((i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n))
    return mesh(name,vs,fs,[m])

def crown(name, pts, m):
    # Irregular low-poly canopy with an offset top and bottom around a lobed equator.
    x,y,z,r,h,phase=pts
    vs=[(x+.22*r,y-.13*r,z+h),(x-.12*r,y+.18*r,z-.36*h)]
    for j in range(7):
        a=tau*j/7+phase; k=1+.22*sin(3*a+phase)
        vs.append((x+k*r*cos(a),y+k*r*sin(a),z+.16*h*sin(2*a)))
    fs=[(0,2+i,2+(i+1)%7) for i in range(7)]+[(1,2+(i+1)%7,2+i) for i in range(7)]
    return mesh(name,vs,fs,[m])

def export(key):
    # Keep named components: existing game material restoration relies on part names.
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=str(OUT/(key+".glb")),export_format="GLB",
       use_selection=True,export_cameras=False,export_lights=False,export_animations=False)

def london():
    rng=random.Random(230717)
    silt=mat("Chalk field flint",(.32,.29,.19)); path=mat("Worn chalk footpath",(.55,.51,.36))
    chalk=[mat("Broken chalk "+str(i),v) for i,v in enumerate([(.70,.66,.53),(.58,.53,.41),(.77,.72,.59)])]
    turf=[mat("Chalk meadow "+str(i),v) for i,v in enumerate([(.25,.32,.115),(.32,.38,.115),(.36,.40,.16),(.19,.27,.095),(.29,.35,.12)])]
    leaf=[mat("Oak leaf "+str(i),v) for i,v in enumerate([(.10,.20,.055),(.15,.27,.067),(.21,.30,.07)])]
    bark=mat("Rough oak bark",(.16,.10,.058)); brick=mat("Weathered local brick",(.34,.18,.10))
    clay=mat("Irregular dark roof tiles",(.18,.105,.066)); tim=mat("Stone-trimmed shed",(.41,.35,.22))
    def z(x,y):
        return .18+1.30*exp(-((x+8)/3.6)**2-((y-3)/2.75)**2)+.77*exp(-((x-7.3)/4.2)**2-((y-4)/2.7)**2)+.21*sin(x*.69+y*.30)*sin(y*.7)+.11*cos(x*1.62+y*.91)
    nx,ny=28,12; vs=[]
    for row in range(ny+1):
        for col in range(nx+1):
            a=col/nx; b=row/ny; x=(a-.5)*28*(.96+.04*sin(b*6))
            y=-4+b*12+.29*sin(x*.65)+.13*cos(x*1.32)
            vs.append((x,y,z(x,y)))
    fs=[]; mi=[]
    for row in range(ny):
        for col in range(nx):
            q=row*(nx+1)+col; fs.extend([(q,q+1,q+nx+2),(q,q+nx+2,q+nx+1)])
            x,y,_=vs[q]; a=abs(x-2.5*sin(y*.43))
            ix=5 if a<.7 else (6 if x<-6.5 and x>-9.5 and y<-.6 and row<4 else rng.randrange(5))
            mi.extend([ix,ix if ix>=5 else rng.choice([ix,ix,rng.randrange(5)])])
    mesh("London chalk meadow relief",vs,fs,[*turf,path,silt],mi)
    for j in range(17):
        x=-11.6+j*.41; y=-2.8+.20*sin(j*.65); h=.17+rng.random()*.32
        cone("Layered chalk flint bank",(x,y,z(x,y)-.08),.22+rng.random()*.16,.10,h,chalk[j%3],5)
    for i,(x,y) in enumerate([(-11,3),(-8.7,4.6),(-6.3,3.1),(5.1,4.8),(7.5,5.2),(9.2,2.9),(11.3,4.2)]):
        h=.58+rng.random()*.83; base=z(x,y)
        cone("Oak bark trunk",(x,y,base-.08),.13,.062,h,bark,5)
        for off in [(-.42,0),(.44,.21),(0,-.31)]:
            crown("Irregular broad oak crown",(x+off[0],y+off[1],base+h,.52+rng.random()*.35,.62,rng.random()),leaf[rng.randrange(3)])
    for i in range(19):
        x=-12.2+1.25*i; y=1.9+.22*x+.33*sin(i*.8)
        if abs(x-2.5*sin(y*.43))<1.12: continue
        crown("Broken hawthorn hedge",(x,y,z(x,y)+.22,.44+rng.random()*.22,.38,rng.random()),leaf[i%3])
    for i,(x,y) in enumerate([(4.0,6),(6.2,6.5),(8.0,6.3)]):
        d=1.22 if i==0 else .93; w=1.78 if i==0 else 1.32; zz=z(x,y); hh=.77 if i==0 else .62
        box("Low chalk-country farm building",(x,y,zz+hh*.43),(w,d,hh),brick if i==0 else tim)
        gable("Old farm roof",x,y,zz+hh*.93,w*1.08,d*1.11,.57 if i==0 else .37,clay)
        if i==0: box("Brick farm chimney",(x+.49,y+.26,zz+hh+ .44),(.15,.15,.62),brick)
    export("field_london_fields")

def northsea():
    rng=random.Random(240901)
    chalk=[mat("North Sea chalk stratum "+str(i),v) for i,v in enumerate([(.49,.50,.43),(.73,.73,.60),(.62,.66,.59),(.79,.77,.65),(.64,.63,.53)])]
    beach=[mat("Foreshore shingle "+str(i),v) for i,v in enumerate([(.37,.40,.36),(.46,.45,.36),(.53,.51,.39)])]
    turf=[mat("Coastal marram "+str(i),v) for i,v in enumerate([(.25,.31,.18),(.35,.38,.21),(.30,.34,.18),(.20,.28,.15)])]
    stone=mat("Coast watchtower masonry",(.44,.42,.34)); slate=mat("Dark coastal roof",(.22,.23,.21))
    wood=mat("Windmill weathered wood",(.25,.17,.107)); sail=mat("Salt faded windmill sails",(.45,.42,.33))
    def line(x): return -1.8+.73*sin(x*.36)+.46*sin(x*.76)+.63*exp(-((x-4)/3)**2)
    def cliff(x): return .90+3.9*exp(-((x+8)/7)**2)+1.06*exp(-((x-9)/5)**2)+.36*sin(x*.68)+.20*cos(x*2.57)
    def land(x,t): return cliff(x)*(1-.39*t)+.46*sin(x*.40+t*3)+.43*t
    n=38; xs=[-21+42*i/n for i in range(n+1)]
    vs=[]; fs=[]; ids=[]
    for row,(advance,frac) in enumerate([(-.92,.015),(-.48,.10),(-.10,.22),(.12,.49),(.15,.75),(.05,1.0)]):
        for i,x in enumerate(xs):
            y=line(x)+advance+(0 if row==5 else .12*sin(i*1.81+row*.85))
            z=land(x,0) if row==5 else (cliff(x)+.46*sin(x*.4))*frac+.08*cos(x*.9+row)*frac
            vs.append((x,y,z))
    for row in range(5):
        for c in range(n):
            q=row*(n+1)+c; fs.extend([(q,q+1,q+n+2),(q,q+n+2,q+n+1)])
            pick=(row+1)%5; ids.extend([pick,pick if rng.random()<.72 else (pick+1)%5])
    mesh("Chalk coastal escarpment layered front",vs,fs,chalk,ids)
    vs=[]; fs=[]; ids=[]
    for row in range(7):
        t=row/6
        for x in xs:
            vs.append((x,line(x)+.05+t*(5.4+.55*sin(x*.29)),land(x,t)))
    for row in range(6):
        for c in range(n):
            q=row*(n+1)+c; fs.extend([(q,q+1,q+n+2),(q,q+n+2,q+n+1)]); k=rng.randrange(4); ids.extend([k,k])
    mesh("Coastal dunes with marram",vs,fs,turf,ids)
    vs=[]; fs=[]; ids=[]
    for row in range(3):
        for x in xs:
            v=row*.5
            vs.append((x,line(x)-1.1-(1-v)*(2+sin(x*.42)),.015+v*.09+.07*abs(sin(x*.72))))
    for row in range(2):
        for c in range(n):
            q=row*(n+1)+c; fs.extend([(q,q+1,q+n+2),(q,q+n+2,q+n+1)]); k=rng.randrange(3); ids.extend([k,k])
    mesh("Subtidal grey shingle shelf",vs,fs,beach,ids)
    for i in range(12):
        x=-19+i*1.72; y=line(x)-.76-rng.random()*.87
        cone("Wave worn detached chalk rock",(x,y,.04),.26+rng.random()*.37,.13,.18+rng.random()*.28,chalk[i%5],6)
    for x in [7.8,14.0]:
        y=line(x)+2.25; zz=land(x,.44)-.16
        cone("Tapered windmill tower",(x,y,zz),.44,.34,1.65,stone,7)
        cone("Windmill hood",(x,y,zz+1.60),.40,.08,.42,slate,7)
        for j in range(4):
            a=tau*j/4+.43+(x*.018)
            co,si=cos(a),sin(a)
            coords=[(x+co*k-si*w,y-.45,zz+1.54+si*k+co*w) for k,w in [(.10,-.05),(1.33,-.065),(1.23,.19),(.46,.13)]]
            mesh("Windmill latticed sail silhouette",coords,[(0,1,2,3),(3,2,1,0)],[sail])
        box("Dark mill entry",(x,y-.405,zz+.29),(.20,.08,.49),wood)
    x=18.0; y=line(x)+3.25; zz=land(x,.6)-.09
    box("Distant brick steeple",(x,y,zz+.60),(.52,.52,1.28),stone)
    cone("Steeple pointed slate roof",(x,y,zz+1.17),.39,.015,1.09,slate,4)
    for i in range(4):
        xx=16.45+i*.91; yy=line(xx)+3.55; z=land(xx,.65)
        box("Dune settlement cottages",(xx,yy,z+.28),(.7,.58,.65),stone)
        gable("Distant cottage roof",xx,yy,z+.61,.76,.66,.38,slate)
    export("sea_north_sea_far")

for create in (london,northsea):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    create()
