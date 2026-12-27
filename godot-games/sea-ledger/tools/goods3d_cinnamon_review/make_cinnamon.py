import bpy, math, random, json, hashlib, pathlib, sys
import numpy as np
from PIL import Image
from mathutils import Vector
p=pathlib.Path(__file__).resolve().parent
random.seed(3841)
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
# Actual project icon palette, actual approved CC0 wood texture; interpreted as dried bark, not a photo of spice.
art=np.asarray(Image.open(p/'cinnamon.png').convert('RGBA'))
colors=[]
for x,y in [(240,180),(275,250),(290,338),(220,175),(260,255),(300,326)]:
    colors.append(art[y,x,:3].astype(float))
palette=np.median(colors,axis=0)
# Only clear longitudinal grain patches from actual approved wood map; exclude board joins and nail heads.
# Grayscale variation is an artistic bark proxy; not a cinnamon photograph.
patches=[(110,15,255,33),(90,70,200,87),(175,98,295,116),(110,316,220,335)]
def patch_atlas(src, size, is_normal=False):
    stripes=[]
    for box in patches:
        crop=src.crop(box).resize((size[0],size[1]//8),Image.Resampling.LANCZOS)
        a=np.asarray(crop).astype(float)
        if not is_normal:
            a=a.mean(2)
            a=(a-a.mean())/(a.std()+1e-6)
            a=np.clip(a,-1.7,1.7)
        stripes.extend([a,a[::-1].copy()])
    atlas=np.concatenate(stripes,axis=0)
    # feather adjacent strip borders to avoid artificial horizontal seams
    for y in range(size[1]//8,size[1],size[1]//8):
        a=atlas[y-1].copy();b=atlas[y].copy()
        for d in range(-3,3):
            t=(d+3)/5;atlas[y+d]=a*(1-t)+b*t
    return atlas
grain=patch_atlas(Image.open(p/'one_wood.webp').convert('RGB'),(512,384))
base=np.clip(palette[None,None,:]*(1+grain[:,:,None]*.075),0,255).astype('uint8')
Image.fromarray(base).save(p/'bark_albedo.jpg',quality=91,subsampling=0)
normal=patch_atlas(Image.open(p/'one_wood_n.webp').convert('RGB'),(256,256),True)
# Preserve directional grain with conservative neutralized normal components.
normal=128+(normal-128)*np.array([.44,.44,1.0])
Image.fromarray(np.clip(normal,0,255).astype('uint8')).save(p/'wood_normal.png')
def image_material(name,color,rough,tex=None,normal=None):
    m=bpy.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True;m.use_backface_culling=True
    n=m.node_tree.nodes;l=m.node_tree.links;bs=n.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*color,1);bs.inputs['Roughness'].default_value=rough
    if tex:
        t=n.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(p/tex),check_existing=True);l.new(t.outputs['Color'],bs.inputs['Base Color'])
    if normal:
        t=n.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(p/normal),check_existing=True);t.image.colorspace_settings.name='Non-Color'
        nm=n.new('ShaderNodeNormalMap');nm.inputs['Strength'].default_value=.7;l.new(t.outputs['Color'],nm.inputs['Color']);l.new(nm.outputs['Normal'],bs.inputs['Normal'])
    return m
bark=image_material('Dried rolled bark from source palette',(.42,.20,.075),.89,'bark_albedo.jpg','wood_normal.png')
end=image_material('Exposed bark sheet edges',(.205,.085,.029),.92)
rope=image_material('Fiber tie',(.57,.405,.183),.94)
def mesh_obj(name,v,f,uv,materials,mi):
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(v,[],f);mesh.update()
    ob=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(ob)
    for m in materials:mesh.materials.append(m)
    layer=mesh.uv_layers.new(name='UVMap')
    for poly,coords,midx in zip(mesh.polygons,uv,mi):
        poly.material_index=midx;poly.use_smooth=True
        for l,q in zip(poly.loop_indices,coords):layer.data[l].uv=q
    return ob
# Blender coordinate x,z plane -> after glTF Z up conversion, map desired Godot XYZ=(x,z,-y).
def to_bl(x,y,z):return (x,-z,y)
# Three real solid spiral cross sections, sealed only along the actual bark thickness, never fill hollow centers.
for k,(cy,slope,span) in enumerate([(-.132,-.018,.98),(.069,.001,1.05),(.270,.018,1.00)]):
    N=12;M=48;turn=2.0*math.pi*2.06;rr=.105;pitch=.036
    v=[];uvv=[]
    for side in (1,-1):
        for j in range(N+1):
            u=j/N
            z=(u-.5)*span
            for i in range(M+1):
                t=i/M;a=turn*t+(.18,-.55,.65)[k]+.03*math.sin(math.pi*u)
                # irregular actual bark profile; prevent adjacent turns crossing.
                r=rr-pitch*(a-(.18,-.55,.65)[k])/(2*math.pi)+.0014*math.sin(6*a+2*u)+.0009*math.cos(11*a+4*u)+side*.0048
                e=(.0020*math.sin(4*a+k)+.0012*math.sin(8*a+1.5*k))*(1-abs(2*u-1))**0 if j in (0,N) else 0
                x=.177+r*math.cos(a)+.004*math.sin(3*u+k)
                y=cy+slope*z+r*math.sin(a)
                v.append(to_bl(x,y,z+e));uvv.append((u*1.0,t*1.4))
    layer=(N+1)*(M+1)
    def idx(s,j,i):return s*layer+j*(M+1)+i
    f=[];uv=[];mi=[]
    def quad(ix,m=0,rev=False):
        if rev:ix=ix[::-1]
        f.append(ix);uv.append([uvv[i] for i in ix]);mi.append(m)
    for s in range(2):
        for j in range(N):
            for i in range(M):
                quad([idx(s,j,i),idx(s,j+1,i),idx(s,j+1,i+1),idx(s,j,i+1)],0,s==1)
    # edge strips get noncollapsed UVs in edge-specific coordinates.
    for j in (0,N):
        for i in range(M):
            q=[idx(0,j,i),idx(0,j,i+1),idx(1,j,i+1),idx(1,j,i)]
            if j==N:q=q[::-1]
            f.append(q);uv.append([(i/M,0),((i+1)/M,0),((i+1)/M,.015),(i/M,.015)]);mi.append(1)
    for i in (0,M):
        for j in range(N):
            q=[idx(0,j,i),idx(1,j,i),idx(1,j+1,i),idx(0,j+1,i)]
            if i==M:q=q[::-1]
            f.append(q);uv.append([(j/N,0),(j/N,.015),((j+1)/N,.015),((j+1)/N,0)]);mi.append(1)
    ob=mesh_obj('Quill_%d_solidsheet'%k,v,f,uv,[bark,end],mi)
    # recalc outward consistent, no surface filling
    bpy.context.view_layer.objects.active=ob;ob.select_set(True);bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT');ob.select_set(False)
# Fiber tie around the bundle, capsule rather than ellipse clipping middle quill.
# Each strand follows circular ends with straight sides; 2 twisted strands.
def capsule(t):
    # equal material-length approximation, parametrization continuous
    if t<.25:
        a=math.pi*t/.25;x=.177+.111*math.cos(a);y=.270+.111*math.sin(a)
    elif t<.5:
        x=.066;y=.270-(t-.25)/.25*(.270+.132)
    elif t<.75:
        a=math.pi+math.pi*(t-.5)/.25;x=.177+.111*math.cos(a);y=-.132+.111*math.sin(a)
    else:
        x=.288;y=-.132+(t-.75)/.25*(.270+.132)
    return np.array([x,y,.16+.008*math.sin(2*math.pi*t)])
# One closed twisted-lobe fiber cross section (no overlapping independent strand solids).
n=96;q=10;v=[];vv=[]
for i in range(n):
    t=i/n;C=capsule(t);D=capsule((t+.0001)%1)-capsule((t-.0001)%1);D=D/(np.linalg.norm(D)+1e-9)
    B=np.array([0.,0.,1.]);A=np.cross(D,B);A=A/(np.linalg.norm(A)+1e-9)
    for j in range(q):
        aj=2*math.pi*j/q;rr=.0075+.0010*math.cos(3*aj+2*math.pi*16*t)
        pt=C+rr*(math.cos(aj)*A+math.sin(aj)*B)
        v.append(to_bl(*pt));vv.append((t,j/q))
f=[];uv=[]
for i in range(n):
    for j in range(q):
        ix=[i*q+j,((i+1)%n)*q+j,((i+1)%n)*q+(j+1)%q,i*q+(j+1)%q]
        f.append(ix);uv.append([(i/n,j/q),((i+1)/n,j/q),((i+1)/n,(j+1)/q),(i/n,(j+1)/q)])
ob=mesh_obj('Twisted_fiber_tie_solid',v,f,uv,[rope],[0]*len(f))
# Reduce triangles gracefully with source-safe geometry resolution rather than arbitrary decimation.
# export true meshes and textures only (no environment, cameras, catalog changes).
# Join by material family to reduce drawcalls while preserving disconnected solid quills and fiber strands.
for prefix in ('Quill_','Twisted_fiber'):
    bpy.ops.object.select_all(action='DESELECT')
    objs=[o for o in bpy.context.scene.objects if o.name.startswith(prefix)]
    for ob in objs: ob.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
    bpy.ops.object.join()
    ob=bpy.context.object
    ob.name='Cinnamon_quills' if prefix=='Quill_' else 'Twisted_fiber_tie'
    bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT');bpy.ops.mesh.normals_make_consistent(inside=False);bpy.ops.object.mode_set(mode='OBJECT')
for ob in bpy.context.scene.objects:ob.select_set(True)
bpy.ops.wm.save_as_mainfile(filepath=str(p/'cinnamon_candidate_v4.blend'))
bpy.ops.export_scene.gltf(filepath=str(p/'cinnamon_candidate_v4.glb'),export_format='GLB',export_yup=True,export_tangents=True)
print('CINNAMON_CANDIDATE',palette, sum(len(o.data.polygons)*2 for o in bpy.context.scene.objects if o.type=='MESH'))
