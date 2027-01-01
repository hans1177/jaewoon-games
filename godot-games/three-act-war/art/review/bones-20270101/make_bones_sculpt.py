import bpy, math, os, bmesh, json
from mathutils import Vector, Quaternion
from math import sin,cos,pi,sqrt
# Original 3-act-war bones concept (front 0..604; side 620..930; back 965..1510).
# 0.003 normalized meters/pixel. Source geometry manually traced from three views.
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
for m in bpy.data.materials: bpy.data.materials.remove(m)
parts=[]
def mat(name,color,rough=.65,metal=0,tex=None,emission=0):
    m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
    bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*color,1);bs.inputs['Roughness'].default_value=rough;bs.inputs['Metallic'].default_value=metal
    if tex:
        node=m.node_tree.nodes.new('ShaderNodeTexImage');node.image=bpy.data.images.load(os.path.abspath(tex));node.extension='REPEAT';m.node_tree.links.new(node.outputs['Color'],bs.inputs['Base Color'])
    if emission:
        bs.inputs['Emission Color'].default_value=(*color,1);bs.inputs['Emission Strength'].default_value=emission
    return m
palette=json.load(open('sculpt/materials.json'))
def c(n):return tuple(palette[n]['linear'])
iron=mat('Source charcoal forged steel',c('iron'),.69,.27,'sculpt/iron_detail.png')
rim=mat('Thin warm worn steel edge',c('rim'),.53,.45)
dark=mat('Recessed dark leather steel',(.025,.020,.017),.82,.1)
bone=mat('Source smooth aged ochre bone',c('bone'),.68,0)
bone_l=mat('Source worn ivory teeth',(.60,.45,.29),.64,0)
cavity=mat('Deep actual orbital and mouth cavity',(.012,.010,.008),.92,0)
teal=mat('Source weathered dark teal cloth',c('teal'),.9,0,'sculpt/teal_detail.png')
leather=mat('Source dark saddle leather',c('leather'),.88,0,'sculpt/leather_detail.png')
glow=mat('Cyan spectral light inside skull orbit',(.002,.36,.40),.3,0,emission=1.35)
swordmat=mat('Source weathered blade steel',c('blade'),.48,.72,'sculpt/blade_detail.png')
B={}
def reg(name,head,tail,parent=None): B[name]=(head,tail,parent)
reg('root',(0,0,0),(0,0,.2))
reg('pelvis',(0,0,1.23),(0,0,1.42),'root')
reg('spine',(0,0,1.42),(0,0,1.72),'pelvis')
reg('chest',(0,0,1.72),(0,0,1.91),'spine')
reg('neck',(0,0,1.91),(0,0,2.02),'chest')
reg('head',(0,0,2.02),(0,0,2.35),'neck')
for s,k in [(-1,'L'),(1,'R')]:
    sh=(s*.34,0,1.8);el=(s*.49,0,1.39);wr=(s*.68,-.025,1.04);hand=(s*.73,-.045,.92)
    reg('upper_'+k,sh,el,'chest');reg('fore_'+k,el,wr,'upper_'+k);reg('hand_'+k,wr,hand,'fore_'+k)
    hip=(s*.19,0,1.18);kn=(s*.28,-.004,.67);ank=(s*.32,.015,.18);toe=(s*.32,-.22,.09)
    reg('thigh_'+k,hip,kn,'pelvis');reg('shin_'+k,kn,ank,'thigh_'+k);reg('foot_'+k,ank,toe,'shin_'+k)
reg('tabard',(0,-.18,1.18),(0,-.20,.54),'pelvis')
def uv(obj):
    me=obj.data
    if not me.uv_layers: me.uv_layers.new(name='SourceUV')
    layer=me.uv_layers.active.data
    # Dominant normal local projection, repeats source crops at a consistent scale.
    me.update()
    for p in me.polygons:
        axis=max(range(3),key=lambda j:abs(p.normal[j]))
        axes=[j for j in range(3) if j!=axis]
        for li in p.loop_indices:
            co=me.vertices[me.loops[li].vertex_index].co
            layer[li].uv=(co[axes[0]]*3.5,co[axes[1]]*3.5)

def addmesh(name,vs,fs,mt,bn,bev=0,edge=None,smooth=False):
    me=bpy.data.meshes.new(name);me.from_pydata(vs,[],fs);me.update()
    bm=bmesh.new();bm.from_mesh(me);bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.00001);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(me);bm.free();me.update()
    o=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(o)
    me.materials.append(mt)
    if edge: me.materials.append(edge)
    for p in me.polygons:p.use_smooth=smooth
    if bev>0:
        bpy.context.view_layer.objects.active=o;o.select_set(True)
        m=o.modifiers.new('Rounded forged corners','BEVEL');m.width=bev;m.segments=2;m.limit_method='ANGLE';m.angle_limit=.55
        if edge:m.material=1
        bpy.ops.object.modifier_apply(modifier=m.name)
        o.select_set(False)
    uv(o);vg=o.vertex_groups.new(name=bn);vg.add(list(range(len(o.data.vertices))),1,'REPLACE');parts.append(o)
    return o
def loft(name,centers,radii,mt,bn,n=14,smooth=True,bev=0):
    vs=[];fs=[]
    for i,(c,r) in enumerate(zip(centers,radii)):
        c=Vector(c)
        t=(Vector(centers[min(i+1,len(centers)-1)])-Vector(centers[max(i-1,0)])).normalized()
        e=Vector((0,1,0)).cross(t).normalized();f=t.cross(e).normalized()
        if e.length<.5:e=Vector((1,0,0));f=t.cross(e).normalized()
        for j in range(n):
            a=2*pi*j/n
            vs.append(tuple(c+e*(r[0]*cos(a))+f*(r[1]*sin(a))))
    for i in range(len(centers)-1):
        for j in range(n): fs.append((i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j))
    fs.append(tuple(reversed(range(n))));fs.append(tuple((len(centers)-1)*n+j for j in range(n)))
    return addmesh(name,vs,fs,mt,bn,bev,None,smooth)
def tube(name,points,rr,mt,bn,n=10):
    return loft(name,points,[(r,r) if isinstance(r,(float,int)) else r for r in rr],mt,bn,n,True)
def linkbone(name,a,b,r,mt,bn):
    a,b=Vector(a),Vector(b)
    t=[0,.09,.19,.42,.64,.83,.94,1];rads=[.50,1.2,1.15,.72,.69,1.13,1.2,.55]
    return loft(name,[a.lerp(b,t0) for t0 in t],[(r*r0,r*r0*.82) for r0 in rads],mt,bn,14,True)
def ball(name,c,scale,mt,bn,n=16,rings=9):
    vs=[];fs=[]
    for i in range(rings+1):
        ph=pi*i/rings
        for j in range(n):
            a=2*pi*j/n
            vs.append((c[0]+scale[0]*sin(ph)*cos(a),c[1]+scale[1]*sin(ph)*sin(a),c[2]+scale[2]*cos(ph)))
    for i in range(rings):
        for j in range(n): fs.append((i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j))
    return addmesh(name,vs,fs,mt,bn,smooth=True)
def plate(name,outline,y,thick,mt,bn,bevel=.012,ridge=0):
    # closed concave-outline-compatible extrusion, projecting front/back
    vs=[(x,y,z) for x,z in outline]+[(x,y+thick,z) for x,z in outline]
    n=len(outline);fs=[tuple(reversed(range(n))),tuple(n+i for i in range(n))]
    for j in range(n):fs.append((j,(j+1)%n,(j+1)%n+n,j+n))
    return addmesh(name,vs,fs,mt,bn,bevel,rim if mt in (iron,swordmat) else None)
def ridgeplate(name,out,y,depth,mt,bn,bevel=.012,center=None):
    n=len(out);cx=sum(x for x,z in out)/n;cz=sum(z for x,z in out)/n
    if center:cx,cz=center
    vs=[(x,y,z) for x,z in out]+[(cx,y-depth,cz)]+[(x,y+.04,z) for x,z in out]
    fs=[]
    for j in range(n): fs +=[(j,(j+1)%n,n),(j,n+1+j,n+1+(j+1)%n,(j+1)%n)]
    fs +=[tuple(n+1+j for j in range(n))]
    o=addmesh(name,vs,fs,mt,bn,bevel,None,True)
    # Intentional outer plate trim only, the radial face ridge remains dark steel.
    if mt in (iron,swordmat):
        trimpoints=[(x,y-.003,z) for x,z in out]
        trimpoints.append(trimpoints[0])
        tube(name+' edge trim',trimpoints,[min(.005,bevel*.43)]*len(trimpoints),rim,bn,6)
    return o
# Front source-contour shell reconstructed with independently observed side view thickness.
# Two concentric curved front/back surfaces, closed around perimeter: broad overlapping
# armor plates instead of flat hexagonal stand-ins.
def shoulder_shell(name,source_outline,sign,layer,bn):
    out=[(sign*abs((px-302)/317),(817-py)/317) for px,py in source_outline]
    cx=sum(x for x,z in out)/len(out);cz=sum(z for x,z in out)/len(out)
    n=len(out);vs=[];fs=[]
    # Source side pauldron visible width ~150px; outer surface is curved from shoulder
    # crown to folded rim, rather than an arbitrary planar extrusion.
    rings=[.20,.46,.73,1.0];front=-.226 if layer==0 else -.177;rear=.218 if layer==0 else .16
    edgefront=-.102 if layer==0 else -.078;edgerear=.100 if layer==0 else .065
    for f,d,e in [(-1,front,edgefront),(1,rear,edgerear)]:
        for r in rings:
            yy=d+(e-d)*(r*r)
            for x,z in out:vs.append((cx+(x-cx)*r,yy,cz+(z-cz)*r))
        vs.append((cx,d,cz))
    N=len(rings)*n+1
    for h in [0,N]:
        for j in range(n):fs.append((h+len(rings)*n,h+j,h+(j+1)%n))
        for i in range(len(rings)-1):
            for j in range(n):fs.append((h+i*n+j,h+i*n+(j+1)%n,h+(i+1)*n+(j+1)%n,h+(i+1)*n+j))
    k=(len(rings)-1)*n
    for j in range(n):fs.append((k+j,k+(j+1)%n,N+k+(j+1)%n,N+k+j))
    o=addmesh(name,vs,fs,iron,bn,.004,None,True)
    # Thin source-worn steel border only, no tubes across faces.
    p=[(x,edgefront-.003,z) for x,z in out];p.append(p[0]);tube(name+' thin forged rim',p,[.005]*len(p),rim,bn,7)
    for x,z in [out[4],out[len(out)//2]]:
        ball(name+' rivet',(x*.75+cx*.25,front+.024,z*.75+cz*.25),(.016,.010,.016),rim,bn,10,6)
    return o
def chest_vplate(name,srcpts,bn,depth=.09):
    out=[((x-302)/317,(817-y)/317) for x,y in srcpts]
    coords=[(x,-.112,z) for x,z in out]
    coords[1]=(coords[1][0],-.112-depth,coords[1][2]);coords[4]=(coords[4][0],-.112-depth,coords[4][2])
    n=len(coords);vs=coords+[(x,-.062,z) for x,y,z in coords]
    fs=[(0,1,4,5),(1,2,3,4),tuple(reversed(range(n,2*n)))]
    fs.extend([(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)])
    o=addmesh(name,vs,fs,iron,bn,.005,None,False)
    p=coords+[coords[0]];tube(name+' fine edge wear',p,[.005]*len(p),rim,bn,8)
    return o
def source_diamond_buckle():
    center=1.245;outer=[(0,center+.105),(.105,center),(0,center-.105),(-.105,center)]
    inner=[(x*.64,center+(z-center)*.64) for x,z in outer]
    vs=[(x,y,z) for y in [-.205,-.172] for ring in [outer,inner] for x,z in ring]
    fs=[]
    for i in range(4):
     k=(i+1)%4
     fs.extend([(i,k,4+k,4+i),(8+i,12+i,12+k,8+k),(i,8+i,8+k,k),(4+i,4+k,12+k,12+i)])
    addmesh('Source open diamond metal belt buckle',vs,fs,rim,'pelvis',.004,None,False)
    plate('Buckle inset dark leather',inner,-.181,.010,leather,'pelvis',.003)
# pelvis and vertebrae
loft('Pelvis structure',[(0,0,1.14),(0,0,1.21),(0,0,1.30)],[(.15,.11),(.22,.13),(.16,.1)],bone,'pelvis')
for z in [1.33,1.40,1.47,1.54,1.61,1.68,1.75]:
    ball('Individual spine vertebra', (0,.045,z),(.075,.067,.043),bone,'spine' if z<1.71 else 'chest',14,7)
# exposed ribs beneath cuirass: paired crescent shapes
for s in [-1,1]:
    for z,w in [(1.40,.14),(1.48,.18),(1.56,.20),(1.64,.22)]:
        tube('Curved rib',[(s*.03,.09,z+.025),(s*w*.65,.072,z-.035),(s*w,-.020,z-.045),(s*w*.92,-.10,z-.015),(s*w*.56,-.142,z+.035)], [.033,.034,.033,.03,.021],bone,'spine' if z<1.67 else 'chest')
    # clavicle
    tube('Clavicle',[(s*.04,-.04,1.85),(s*.17,-.005,1.86),(s*.29,.015,1.79)],[.037,.045,.028],bone,'chest')
# breastplate tapered and faceted
chest_vplate('Source broad folded V chest cuirass',[(232,236),(310,265),(389,236),(385,304),(310,340),(225,307)],'chest',.11)
chest_vplate('Source layered lower V cuirass',[(268,332),(310,348),(350,332),(344,375),(310,391),(277,376)],'spine',.06)
for x in [-.18,.18]:
 ball('Cuirass actual steel rivet',(x,-.15,1.65),(.018,.014,.019),rim,'chest',12,8)
ridgeplate('Back plate',[(-.25,1.77),(0,1.87),(.25,1.77),(.20,1.53),(0,1.43),(-.20,1.53)],.14,-.045,iron,'chest',.014)
# neck vertebrae and folded scarf
for z in [1.91,1.97,2.025]:ball('Neck vertebra',(0,0,z),(.09,.084,.055),bone,'neck')
loft('Folded frayed scarf',[(0,0,1.80),(0,0,1.84),(0,.005,1.89),(0,.01,1.94)],[(.22,.16),(.24,.155),(.23,.16),(.17,.13)],teal,'chest',18)
plate('Teal scarf hanging point',[(-.24,1.86),(-.15,1.80),(-.08,1.70),(-.04,1.76),(.04,1.72),(.19,1.81),(.25,1.88)],-.195,.018,teal,'chest',.005)
# skull sculpted orbital and jaw anatomy
loft('Skull cranial volume',[(0,.018,2.025),(0,.018,2.07),(0,.025,2.16),(0,.03,2.25),(0,.04,2.34),(0,.04,2.39)],[(.107,.098),(.14,.116),(.183,.143),(.184,.14),(.15,.125),(.043,.05)],bone,'head',24)
loft('Skeletal lower mandible',[(0,-.045,1.995),(0,-.065,2.02),(0,-.066,2.075),(0,-.05,2.095)],[(.065,.055),(.113,.082),(.139,.092),(.115,.088)],bone,'head',18)
# recessed mouth, teeth forms and nasal cavity
plate('Mouth recess',[(-.12,2.05),(-.11,2.103),(.11,2.103),(.12,2.05)],-.163,.018,cavity,'head',.003)
for i in range(8):
    x=(i-3.5)*.028; y=-.177+abs(x)*.12
    ball('Upper tooth',(x,y,2.085),(.014,.019,.027),bone_l,'head',10,6)
    ball('Lower tooth',(x,y+.005,2.042),(.012,.017,.021),bone_l,'head',10,6)
for s in [-1,1]:
    # dark orbital cavities wrapped by bony brows and cheek rims
    ball('Dark orbital cavity',(s*.087,-.132,2.203),(.080,.028,.056),cavity,'head',18,9)
    plate('Cyan angular recessed lens',[(s*.052,2.205),(s*.129,2.240),(s*.135,2.198),(s*.104,2.176),(s*.070,2.181)],-.131,.014,glow,'head',.003)
    tube('Raised sculpted stern brow',[(s*.014,-.15,2.249),(s*.069,-.169,2.232),(s*.129,-.149,2.258),(s*.17,-.1,2.275)],[.016,.027,.028,.021],bone,'head',12)
    tube('Cheekbone zygoma',[(s*.15,-.088,2.20),(s*.134,-.145,2.159),(s*.096,-.162,2.144),(s*.067,-.143,2.144)],[.031,.029,.027,.018],bone,'head')
plate('Nasal cavity',[(-.023,2.16),(0,2.197),(.03,2.157),(.01,2.145),(-.003,2.154),(-.02,2.145)],-.163,.01,cavity,'head',.002)
# helmet crown dome with strong lower brim and raised center crest
loft('Faceted helmet dome',[(0,.035,2.27),(0,.035,2.30),(0,.035,2.35),(0,.035,2.43),(0,.035,2.50),(0,.035,2.53)],[(.237,.175),(.237,.178),(.223,.174),(.182,.151),(.105,.095),(.015,.025)],iron,'head',28,True,.003)
# front curved helmet brow ridge
tube('Forged helmet brow trim',[(-.229,-.095,2.292),(-.177,-.155,2.337),(-.080,-.164,2.353),(0,-.195,2.301),(.080,-.164,2.353),(.177,-.155,2.337),(.229,-.095,2.292)],[.016,.021,.018,.025,.018,.021,.016],rim,'head',10)
ridgeplate('Tall helmet crest',[(-.032,2.328),(0,2.30),(.032,2.328),(.022,2.49),(0,2.545),(-.022,2.49)],-.155,.035,iron,'head',.006)
for s in [-1,1]:
    ridgeplate('Side helmet cheek guard',[(s*.18,2.31),(s*.225,2.275),(s*.242,2.145),(s*.276,2.058),(s*.244,2.017),(s*.174,2.048),(s*.151,2.145)],-.06,.055,iron,'head',.013)
# arm, pauldrons, armor cuffs and fingers
for s,k in [(-1,'L'),(1,'R')]:
    a=Vector(B['upper_'+k][0]);b=Vector(B['upper_'+k][1]);c=Vector(B['fore_'+k][1]);
    linkbone('Exposed sculpted humerus '+k,a,b,.065,bone,'upper_'+k);ball('Elbow joint',b,(.074,.061,.071),bone,'upper_'+k)
    # Measured source front contour for upper and lower shoulder lames; side view supplies depth.
    upper=[(194,178),(205,184),(218,204),(230,223),(247,240),(236,250),(223,279),(205,273),(191,267),(174,273),(161,269),(160,258),(145,261),(129,253),(148,233),(173,210),(188,198)]
    lower=[(162,250),(190,252),(219,270),(207,292),(190,301),(126,303),(138,282),(145,268)]
    for i,out in [(1,lower),(0,upper)]:shoulder_shell('Source curved overlapping pauldron '+str(i)+' '+k,out,s,i,'upper_'+k)
    # two radius ulna shafts visible under shell
    for xo in [-.033,.033]:linkbone('Forearm shaft '+k,b+Vector((xo,0,0)),c+Vector((xo,0,0)),.038,bone,'fore_'+k)
    t=(c-b).normalized();p0=b+t*.07;p1=b+t*.13;p2=c-t*.04
    loft('Tapered forearm vambrace '+k,[p0,p1,p2,c],[(.112,.089),(.119,.092),(.085,.078),(.081,.064)],iron,'fore_'+k,10,False,.008)
    for tt in [.10,(c-b).length-.045]:
        pc=b+t*tt
        loft('Forged cuff edge '+k,[pc-t*.025,pc+t*.018],[(.124 if tt<.2 else .097,.098 if tt<.2 else .083)]*2,rim,'fore_'+k,10,False,.004)
    # hand metacarpals and individual fingers curled slightly
    hand=c+Vector((s*.041,-.018,-.07))
    ball('Palm bones '+k,hand,(.074,.047,.087),bone,'hand_'+k)
    for i in range(4):
        px=hand.x+s*(-.045+i*.032);z=hand.z-.052;fy=hand.y-.025
        points=[(px,fy,z),(px+s*.014,fy-.018,z-.066),(px+s*.012,fy-.038,z-.102),(px-s*.006,fy-.05,z-.113)]
        for j in range(3):linkbone('Finger phalanx '+k,points[j],points[j+1],.017 if j==0 else .014,bone,'hand_'+k)
    tube('Thumb bones '+k, [tuple(hand+Vector((-s*.052,-.015,0))),tuple(hand+Vector((-s*.095,-.035,-.04))),tuple(hand+Vector((-s*.074,-.048,-.088)))],[.025,.03,.018],bone,'hand_'+k)
# belt and tassets
loft('Leather belt',[(0,0,1.17),(0,0,1.28)],[(.207,.14),(.207,.14)],leather,'pelvis',16,False,.008)
source_diamond_buckle()
for s,k in [(-1,'L'),(1,'R')]:
    for i in range(2):
        z=1.22-i*.17;xs=.15+i*.024
        ridgeplate('Layered thigh tasset '+k,[(s*(xs-.07),z),(s*(xs+.09),z+.02),(s*(xs+.16),z-.165),(s*(xs+.115),z-.22),(s*(xs-.07),z-.17)],-.145+i*.018,.045,iron,'thigh_'+k,.010)
# tapered teal fabric strip, volume follows folds, triangular torn silhouette
for yy in [-.192,.164]:
    out=[(-.115,1.20),(.115,1.20),(.124,.93),(.095,.76),(.071,.80),(.044,.57),(.016,.63),(-.021,.505),(-.046,.72),(-.087,.65),(-.11,.88)]
    plate('Torn teal waist cloth',out,yy,.015,teal,'tabard',.005)
# legs, actual bone femurs, angular knee plates and wrap greaves/boot
for s,k in [(-1,'L'),(1,'R')]:
    a=Vector(B['thigh_'+k][0]);b=Vector(B['thigh_'+k][1]);c=Vector(B['shin_'+k][1])
    linkbone('Femur '+k,a,b,.08,bone,'thigh_'+k);ball('Knee joint '+k,b,(.087,.070,.077),bone,'thigh_'+k)
    linkbone('Tibia '+k,b,c,.068,bone,'shin_'+k)
    x=b.x;z=b.z
    ridgeplate('Faceted pointed knee guard '+k,[(x-.13,z-.015),(x-.085,z+.095),(x+.04,z+.12),(x+.135,z+.02),(x+.094,z-.089),(x,z-.15),(x-.10,z-.08)],-.105,.060,iron,'shin_'+k,.013)
    loft('Shaped leg greave '+k,[(x,0,.27),(x,0,.36),(x,0,.47),(x,0,.57)],[(.103,.10),(.095,.09),(.092,.088),(.119,.11)],iron,'shin_'+k,10,False,.010)
    ridgeplate('Lower greave flared top '+k,[(x-.14,.26),(x-.11,.38),(x+.10,.38),(x+.14,.26),(x,.21)],-.11,.04,iron,'shin_'+k,.012)
    # Front source boot width ~100px; side width heel-to-toe~170px. The sole is flat
    # and visible toe plate has a faceted seam rather than bulky tubular rings.
    x=c.x
    loft('Source shape sabaton broad angular toe '+k,[(x,-.023,.060),(x,-.023,.080),(x,-.028,.12),(x,-.036,.165),(x,-.024,.215)],[(.161,.243),(.161,.24),(.153,.229),(.131,.185),(.105,.119)],iron,'foot_'+k,16,True,.004)
    loft('Source flat wide boot sole '+k,[(x,-.025,.025),(x,-.025,.062)],[(.165,.247),(.165,.247)],dark,'foot_'+k,16,False,.004)
    ridgeplate('Source worn angular toe cap '+k,[(x-.145,.08),(x-.115,.15),(x-.055,.189),(x+.055,.189),(x+.115,.15),(x+.145,.08)],-.223,.035,iron,'foot_'+k,.006)
    tube('Source thin toe armor seam '+k,[(x-.14,-.200,.09),(x-.10,-.235,.149),(x,-.254,.192),(x+.10,-.235,.149),(x+.14,-.200,.09)],[.005]*5,rim,'foot_'+k,8)

# source sword silhouette, as a fictional rigid-held game prop. The right hand holds it down by default.
hx=.73;hy=-.06;hz=.94
tube('Sword leather grip',[(hx,hy,hz+.11),(hx,hy,hz-.14)],[.048,.046],leather,'hand_R',12)
ball('Sword pommel',(hx,hy,hz+.15),(.07,.045,.065),iron,'hand_R',10,6)
plate('Sword ornate crossguard',[(hx-.13,hz-.12),(hx-.15,hz-.20),(hx-.033,hz-.175),(hx,hz-.20),(hx+.033,hz-.175),(hx+.15,hz-.20),(hx+.13,hz-.12)],hy-.035,.07,iron,'hand_R',.010)
ridgeplate('Broad chipped fantasy sword blade',[(hx-.105,hz-.18),(hx-.102,hz-.41),(hx-.085,hz-.43),(hx-.103,hz-.47),(hx-.097,hz-.69),(hx,hz-.86),(hx+.098,hz-.69),(hx+.098,hz-.49),(hx+.084,hz-.46),(hx+.101,hz-.41),(hx+.105,hz-.18)],hy-.028,.039,swordmat,'hand_R',.006)
exec(compile(open('sculpt/anatomy_fit_sculpt.py').read(),'sculpt/anatomy_fit_sculpt.py','exec'))
# create actual armature skeleton / skinned mesh
ad=bpy.data.armatures.new('BonesRig');rig=bpy.data.objects.new('BonesRig',ad);bpy.context.collection.objects.link(rig);bpy.context.view_layer.objects.active=rig;rig.select_set(True);bpy.ops.object.mode_set(mode='EDIT')
for name,(head,tail,parent) in B.items():
    b=ad.edit_bones.new(name);b.head=head;b.tail=tail
    if parent:b.parent=ad.edit_bones[parent]
bpy.ops.object.mode_set(mode='OBJECT');rig.select_set(False)
# one skin (multiple materials retained), every vertex assigned to its originating articulated bone.
bpy.ops.object.select_all(action='DESELECT')
for o in parts:o.select_set(True)
bpy.context.view_layer.objects.active=parts[0];bpy.ops.object.join()
skin=bpy.context.object;skin.name='Bones_Skinned_original_mesh'
skin.parent=rig
mod=skin.modifiers.new('Articulated skeleton','ARMATURE');mod.object=rig;mod.use_vertex_groups=True
skin.select_set(False)
for p in rig.pose.bones:p.rotation_mode='XYZ'
rig.animation_data_create()
def action(name,length,keys):
    ac=bpy.data.actions.new(name);rig.animation_data.action=ac
    for frame,poses in keys:
        for bone in rig.pose.bones:
            bone.rotation_euler=(0,0,0);bone.location=(0,0,0)
        for bn,rot in poses.items():
            if bn=='root_loc':rig.pose.bones['root'].location=rot
            else:rig.pose.bones[bn].rotation_euler=tuple(math.radians(v) for v in rot)
        for b in rig.pose.bones:
            b.keyframe_insert('rotation_euler',frame=frame,group=b.name)
            b.keyframe_insert('location',frame=frame,group=b.name)
    rig.animation_data.action=None
    track=rig.animation_data.nla_tracks.new();track.name=name
    track.strips.new(name,0,ac)
    return ac
idle=action('Idle',48,[(0,{}),(12,{'chest':(1.8,0,1),'head':(-1,2,-1),'tabard':(5,0,1)}),(24,{'chest':(-1.5,0,-1),'head':(1,-2,1),'tabard':(-5,0,-1)}),(36,{'chest':(1.1,0,.8)}),(48,{})])
def walkpose(a):
    return {'thigh_L':(26*sin(a),0,0),'thigh_R':(-26*sin(a),0,0),'shin_L':(32*max(0,-sin(a)),0,0),'shin_R':(32*max(0,sin(a)),0,0),'foot_L':(9*sin(a),0,0),'foot_R':(-9*sin(a),0,0),'upper_L':(-17*sin(a),0,0),'upper_R':(17*sin(a),0,0),'pelvis':(0,2*sin(a),0),'chest':(2,0,-2*sin(a)),'tabard':(8*sin(a),0,0)}
walk=action('Walk',32,[(f,walkpose(2*pi*f/32)) for f in range(0,33,4)])
attack=action('Attack',26,[(0,{}),(7,{'upper_R':(-42,-20,-25),'fore_R':(-55,0,8),'chest':(0,10,9),'head':(1,-2,0)}),(12,{'upper_R':(42,25,26),'fore_R':(-16,0,5),'chest':(4,-17,-9),'pelvis':(1,8,0),'tabard':(-10,0,0)}),(18,{'upper_R':(14,4,5),'fore_R':(-10,0,0)}),(26,{})])
hit=action('Hit',20,[(0,{}),(4,{'chest':(-14,0,8),'head':(-10,0,5),'upper_L':(-18,0,-8),'upper_R':(-12,0,7)}),(12,{'chest':(4,0,-3)}),(20,{})])
death=action('Death',40,[(0,{}),(12,{'chest':(-20,0,-10),'thigh_L':(18,0,0),'thigh_R':(12,0,0),'shin_L':(35,0,0),'shin_R':(35,0,0)}),(25,{'root':(-60,0,0),'root_loc':(0,0,-.20),'chest':(12,0,0),'upper_L':(-15,0,-12),'upper_R':(-15,0,15)}),(40,{'root':(-90,0,0),'root_loc':(0,0,-.05)})])
# Rest pose and only rig+skin export.
for tr in rig.animation_data.nla_tracks:tr.mute=True
for p in rig.pose.bones:p.rotation_euler=(0,0,0);p.location=(0,0,0)
bpy.context.scene.frame_set(0);bpy.context.scene.render.fps=24
for tr in rig.animation_data.nla_tracks:tr.mute=False
bpy.ops.object.select_all(action='DESELECT');rig.select_set(True);skin.select_set(True);bpy.context.view_layer.objects.active=rig
bpy.ops.export_scene.gltf(filepath=os.path.abspath('bones_sculpt.glb'),export_format='GLB',use_selection=True,export_animations=True,export_animation_mode='NLA_TRACKS',export_frame_range=False)
# render only actual imported GLB separately later; this authoring preview uses rest pose.
for tr in rig.animation_data.nla_tracks:tr.mute=True
for p in rig.pose.bones:p.rotation_euler=(0,0,0);p.location=(0,0,0)
bpy.context.scene.frame_set(0)
# Render genuine model without any reference compositing.
world=bpy.context.scene.world;world.use_nodes=True;world.node_tree.nodes['Background'].inputs[0].default_value=(.23,.20,.18,1);world.node_tree.nodes['Background'].inputs[1].default_value=.38
bpy.ops.object.camera_add(location=(3.7,-7.8,3.1));cam=bpy.context.object;cam.rotation_euler=(Vector((0,0,1.29))-cam.location).to_track_quat('-Z','Y').to_euler();cam.data.type='ORTHO';cam.data.ortho_scale=3.17;bpy.context.scene.camera=cam
for loc,power,col,sz in [((3,-4,5),500,(1,.94,.85),4),((-3,-2,3),240,(.78,.84,1),4),((0,3,4),600,(.76,.84,1),3)]:
    bpy.ops.object.light_add(type='AREA',location=loc);l=bpy.context.object;l.data.energy=power;l.data.color=col;l.data.shape='DISK';l.data.size=sz;l.rotation_euler=(Vector((0,0,1.3))-l.location).to_track_quat('-Z','Y').to_euler()
bpy.context.scene.render.engine='CYCLES';bpy.context.scene.cycles.use_denoising=False;bpy.context.scene.cycles.samples=96;bpy.context.scene.render.resolution_x=768;bpy.context.scene.render.resolution_y=768;bpy.context.scene.render.resolution_percentage=100
bpy.context.scene.view_settings.view_transform='AgX';bpy.context.scene.render.filepath=os.path.abspath('bones_sculpt_preview.png')
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath('bones_sculpt.blend'))
bpy.ops.render.render(write_still=True)
