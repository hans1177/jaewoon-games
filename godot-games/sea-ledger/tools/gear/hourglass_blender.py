#!/usr/bin/env python3
"""Build the original maritime sandglass geometry and embedded PBR maps in Blender."""
import bpy, math, sys, json, random
from pathlib import Path
from mathutils import Vector
from math import sin, cos, pi
out=Path(sys.argv[sys.argv.index("--")+1]);N=int(sys.argv[sys.argv.index("--")+2])
assert 16<=N<=48
bpy.ops.object.select_all(action="SELECT");bpy.ops.object.delete(use_global=False)
def material(key, metallic, fallback, rough, textured=True):
    mat=bpy.data.materials.new(key);mat.use_nodes=True;n=mat.node_tree.nodes;p=n.get("Principled BSDF");links=mat.node_tree.links
    p.inputs["Base Color"].default_value=(*fallback,1);p.inputs["Metallic"].default_value=metallic;p.inputs["Roughness"].default_value=rough
    if textured:
        for kind,sock in [("base","Base Color"),("rough","Roughness"),("normal","Normal")]:
            t=n.new("ShaderNodeTexImage");t.image=bpy.data.images.load(str(out/(key+"_"+kind+(".jpg" if kind=="base" else ".png"))),check_existing=True);t.image.pack()
            if kind!="base":t.image.colorspace_settings.name="Non-Color"
            if kind=="normal":
                nm=n.new("ShaderNodeNormalMap");nm.inputs["Strength"].default_value=.28 if key!="sand" else .14
                links.new(t.outputs["Color"],nm.inputs["Color"]);links.new(nm.outputs["Normal"],p.inputs[sock])
            else:links.new(t.outputs["Color"],p.inputs[sock])
    return mat
cap=material("wood_cap",0,(.22,.105,.04),.68)
post=material("wood_post",0,(.22,.105,.04),.66)
brass=material("brass",.55,(.34,.19,.065),.47)
sand=material("sand",0,(.64,.48,.27),.92)
glass=material("glass",0,(.80,.89,.88),.17,False)
gn=glass.node_tree.nodes.get("Principled BSDF");gn.inputs["Alpha"].default_value=.24
gt=glass.node_tree.nodes.new("ShaderNodeTexImage");gt.image=bpy.data.images.load(str(out/"glass_normal.png"));gt.image.pack();gt.image.colorspace_settings.name="Non-Color"
gnm=glass.node_tree.nodes.new("ShaderNodeNormalMap");gnm.inputs["Strength"].default_value=.22;glass.node_tree.links.new(gt.outputs["Color"],gnm.inputs["Color"]);glass.node_tree.links.new(gnm.outputs["Normal"],gn.inputs["Normal"])
glass.surface_render_method="BLENDED";glass.use_backface_culling=False
rim=material("glass_edge",0,(.72,.84,.83),.20,False)
rp=rim.node_tree.nodes.get("Principled BSDF");rp.inputs["Alpha"].default_value=.34
rim.surface_render_method="BLENDED";rim.use_backface_culling=False

def lathe(name,profile,mat,segments=N,loc=(0,0,0),caps=True,wobble=0,uv_scale=1,side_mat=None):
    verts=[];faces=[]
    for j,(z,r) in enumerate(profile):
        t=j/max(1,len(profile)-1)
        for i in range(segments):
            a=2*pi*i/segments
            rr=r+wobble*(sin(5*a+t*5)+.55*cos(9*a-t*8))*(.25+.75*sin(pi*t))
            verts.append((rr*cos(a)+loc[0],rr*sin(a)+loc[1],z+loc[2]))
    for j in range(len(profile)-1):
        for i in range(segments):
            n=(i+1)%segments;faces.append((j*segments+i,j*segments+n,(j+1)*segments+n,(j+1)*segments+i))
    if caps:
        faces.append(tuple(reversed(range(segments))))
        faces.append(tuple((len(profile)-1)*segments+i for i in range(segments)))
    mesh=bpy.data.meshes.new(name);mesh.from_pydata(verts,[],faces);mesh.update()
    o=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(o);o.data.materials.append(mat)
    if side_mat: o.data.materials.append(side_mat)
    uv=mesh.uv_layers.new(name="UVMap");m=len(profile)
    zmin,zmax=profile[0][0],profile[-1][0]
    for f in mesh.polygons:
        f.use_smooth=len(f.vertices)==4
        if side_mat and len(f.vertices)==4: f.material_index=1
        for li in f.loop_indices:
            k=mesh.loops[li].vertex_index
            if len(f.vertices)==4:
                i=k%segments;j=k//segments;u=i/segments
                if i==0 and any(v%segments==segments-1 for v in f.vertices):u=1.0
                vv=(profile[j][0]-zmin)/max(zmax-zmin,1e-5)
                uv.data[li].uv=(vv,u*uv_scale) if side_mat else (u*uv_scale,vv)
            else:
                x,y,_=verts[k];rr=max(r for z,r in profile)
                uv.data[li].uv=(.5+(x-loc[0])/(2*rr),.5+(y-loc[1])/(2*rr))
    return o

# Scale follows the reference proportions, not a claimed historical specimen.
# Solid turned caps, slightly scuffed beveled edges, four posts and brass sleeves.
cap_profile=[(0,.049),(.0015,.0525),(.004,.054),(.011,.054),(.014,.052),(.015,.0495)]
lathe("oak_bottom",cap_profile,cap,wobble=.00070,uv_scale=3,side_mat=post)
lathe("oak_top",[(.205+z,r) for z,r in cap_profile],cap,wobble=.00068,uv_scale=3,side_mat=post)
for i in range(4):
    a=pi*.25+i*pi*.5;x,y=.042*cos(a),.042*sin(a)
    lathe("post_%d"%i,[(.015,.0061),(.020,.0060),(.028,.0055),(.182,.0055),(.199,.0060),(.205,.0061)],post,segments=16,loc=(x,y,0),wobble=.00010)
    for j,z in enumerate((.017,.192)):
        lathe("brass_ferrule_%d_%d"%(i,j),[(z,.0065),(z+.001,.0070),(z+.011,.0070),(z+.012,.0065)],brass,segments=16,loc=(x,y,0))
    # Small real rivets on the caps. No fake printed dots on the texture.
    for j,z in enumerate((.0008,.2195)):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12,ring_count=6,radius=.0035,location=(x,y,z))
        o=bpy.context.object;o.name="cap_rivet_%d_%d"%(i,j);o.scale.z=.43; o.data.materials.append(brass)
        for f in o.data.polygons:f.use_smooth=True
# Handblown hourglass, constant thin glass bubble with smooth narrowed waist.
bulb=[(.0165,.023),(.018,.030),(.025,.035),(.037,.0365),(.050,.0345),(.064,.0295),(.078,.0227),(.092,.0135),(.103,.0050),(.109,.0032),(.111,.0032),(.117,.0050),(.128,.0135),(.142,.0227),(.156,.0295),(.170,.0345),(.183,.0365),(.195,.0345),(.202,.030),(.2035,.023)]
def smooth_profile(p):
    # Monotone local cubic Hermite midpoints prevent hard glass profile corners.
    out_=[]
    for j in range(len(p)-1):
        z0,r0=p[j];z1,r1=p[j+1]
        m0=(r1-p[max(0,j-1)][1])/(z1-p[max(0,j-1)][0])
        m1=(p[min(len(p)-1,j+2)][1]-r0)/(p[min(len(p)-1,j+2)][0]-z0)
        out_.append((z0,r0))
        r=(r0+r1)*.5+(m0-m1)*(z1-z0)*.125
        out_.append(((z0+z1)*.5,min(max(r,min(r0,r1)),max(r0,r1))))
    return out_+[p[-1]]
lathe("blown_glass",smooth_profile(bulb),glass,wobble=.00035,caps=False)
for j,z in enumerate((.018,.201)):
    lathe("glass_lip_%d"%j,[(z-.0007,.027),(z,.031),(z+.001,.030)],rim,caps=False,segments=N)
# Lower accumulated pile and upper remaining sand follow the inside of the bulb.
# Rounded contour and minute irregularity reproduce the actual reference rather than a cone toy.
lathe("sand_lower",[(.019,.022),(.025,.031),(.032,.032),(.042,.025),(.053,.015),(.066,.004),(.068,.0012)],sand,wobble=.00032,segments=N)
lathe("sand_upper",[(.111,.0016),(.115,.0032),(.125,.0100),(.140,.0205),(.153,.0280),(.158,.0302),(.159,.0008)],sand,wobble=.00030,segments=N)
lathe("sand_stream",[(.068,.00065),(.111,.00070)],sand,segments=8,caps=False)
# Export exact original geometry with embedded PBR textures; import-time Godot LOD is unchanged.
triangles=sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in bpy.context.scene.objects if o.type=="MESH")
meshes=sum(o.type=="MESH" for o in bpy.context.scene.objects)
assert triangles<8500
bpy.ops.export_scene.gltf(filepath=str(out/"hourglass.glb"),export_format="GLB",export_texcoords=True,export_normals=True,export_materials="EXPORT",export_yup=True)
(out/"hourglass_mesh.json").write_text(json.dumps({"triangles":triangles,"meshes":meshes,"segments":N,"dimensions_m":[.108,.220,.108],"reference_shape":"four wood posts and brass ferrules, handblown two bulbs, granular sand"}))
