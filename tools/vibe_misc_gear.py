"""Author six missing non-weapon Mare Gear prop originals; offline Blender only.

blender -b --python tools/vibe_misc_gear.py -- --out /existing/local/review-folder
No input assets, registration, inventory rules, uploads or approval mutations.
"""
import argparse
from datetime import date
import hashlib
import json
import math
import random
import struct
import sys
from pathlib import Path

import bpy
from mathutils import Vector

CATALOG = {
    "ledger": ("ledger", "Leather ledger"),
    "medicine-chest": ("medicine_chest", "Medicine chest"),
    "lucky-charm": ("lucky_charm", "Lucky charm"),
    "sextant": ("sextant", "Sextant"),
    "brass-telescope": ("brass_telescope", "Brass hand-held spyglass"),
    "naval-chart": ("naval_chart", "Navigational chart"),
}


def material(name, rgb, rough, metallic=0, grain="plain"):
    rng = random.Random(name)
    image = bpy.data.images.new(name + " authored color", width=64, height=64)
    image.colorspace_settings.name = "sRGB"
    px = []
    for y in range(64):
        for x in range(64):
            w = 0.98 + rng.uniform(-0.065, 0.065)
            if grain == "wood":
                w += 0.1 * math.sin(y * .45 + .7 * math.sin(x * .16))
            elif grain == "paper":
                w += 0.05 * math.cos(y * 2.1)
            elif grain == "cloth":
                w -= 0.08 * ((x % 4 == 0) or (y % 4 == 0))
            px.extend([min(1, max(0, c*w)) for c in rgb] + [1])
    image.pixels.foreach_set(px)
    image.pack()
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bs = nt.nodes.get("Principled BSDF")
    bs.inputs["Roughness"].default_value = rough
    bs.inputs["Metallic"].default_value = metallic
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = image
    nt.links.new(tex.outputs["Color"], bs.inputs["Base Color"])
    return m


def finish(o, name, m):
    o.name = name
    o.data.materials.append(m)
    return o


def box(name, pos, dims, m, bevel=.02, angle=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=pos)
    o = bpy.context.object
    o.dimensions = dims
    o.rotation_euler.z = angle
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        mod = o.modifiers.new("Crafted edges", "BEVEL")
        mod.width, mod.segments = bevel, 2
        bpy.ops.object.modifier_apply(modifier=mod.name)
    return finish(o, name, m)


def cyl(name, pos, radius, depth, m, segments=16, rotation=(0, 0, 0), scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=segments, radius=radius, depth=depth,
                                       location=pos, rotation=rotation)
    o = bpy.context.object
    o.scale = scale
    return finish(o, name, m)


def line(name, points, radius, m, closed=False):
    c = bpy.data.curves.new(name, "CURVE")
    c.dimensions = "3D"
    c.bevel_resolution = 0
    c.bevel_depth = radius
    c.use_fill_caps = True
    spl = c.splines.new("POLY")
    spl.points.add(len(points)-1)
    for q, p in zip(spl.points, points):
        q.co = (*p, 1)
    spl.use_cyclic_u = closed
    o = bpy.data.objects.new(name, c)
    bpy.context.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project()
    bpy.ops.object.mode_set(mode="OBJECT")
    return finish(o, name, m)


def ring_points(x, y, z, ax, ay, count=16):
    return [(x+ax*math.cos(i*math.tau/count), y+ay*math.sin(i*math.tau/count), z) for i in range(count)]


def ledger():
    binder = material("Oxblood leather", (.34,.095,.071), .69)
    endleaf = material("Warm cut paper", (.78,.62,.38), .9, grain="paper")
    rim = material("Blind-tooled dark leather", (.24,.057,.047), .78)
    brass = material("Old brass", (.61,.37,.13), .36, .66)
    gold = material("Faded tooled stitch", (.55,.28,.094), .63)
    box("Lower leather board", (0,0,.06), (1.06,1.48,.12), binder,.045)
    box("Upper leather board", (0,0,.33), (1.06,1.48,.1), binder,.042)
    box("Book block", (.02,0,.19), (.98,1.39,.2), endleaf,.03)
    box("Rounded spine", (-.5,0,.19), (.19,1.48,.36), rim,.075)
    for y in (-.44,-.21,.21,.44):
        box("Raised sewing band",(-.48,y,.2),(.23,.052,.38),binder,.024)
    for z in (.13,.18,.23,.265):
        line("Paper deckled scoring",[(.482,-.64,z),(.504,-.43,z+.003),(.505,0,z),(.493,.62,z-.002)],.0038,gold)
    line("Inset cover blind-tool border",[(-.39,-.66,.385),(.44,-.66,.385),(.47,-.62,.385),(.47,.62,.385),
                                         (.44,.66,.385),(-.39,.66,.385),(-.43,.62,.385),(-.43,-.62,.385)],.007,rim,True)
    box("Brass fore-edge clasp",(.523,0,.235),(.10,.21,.112),brass,.02)
    box("Unlettered cover label",(.04,.19,.385),(.42,.31,.018),rim,.027)
    for c in (-1,1):
        for d in (-1,1):
            box("Cover corner guard",(c*.45,d*.66,.387),(.102,.103,.026),brass,.016)
    line("Cloth register ribbon",[(.21,-.57,.28),(.25,-.74,.24),(.29,-.87,.18),(.32,-.96,.14)],.015,binder)


def medicine_chest():
    wood = material("Stained chest walnut", (.39,.23,.12), .68, grain="wood")
    lid = material("Warm wooden lid panels", (.47,.31,.17), .64, grain="wood")
    brass = material("Chest brass straps", (.63,.43,.17), .42,.66)
    iron = material("Oxidized latch hardware", (.20,.15,.1), .52,.58)
    felt = material("Folded green flannel", (.26,.36,.22), .93, grain="cloth")
    parchment = material("Blank herbal paper", (.74,.66,.44), .81)
    jar = material("Unglazed apothecary jar", (.63,.56,.37), .78)
    box("Chest body", (0,0,.31), (1.46,.92,.59),wood,.065)
    box("Raised lid slab", (0,0,.65), (1.52,.98,.145),lid,.065)
    box("Lid and body shadow seam",(0,-.455,.572),(1.41,.035,.028),iron,.009)
    for j in (-1,1):
        x=j*.53
        box("Top brass strap",(x,0,.729),(.096,.91,.016),brass,.007)
        box("Front strap",(x,-.469,.40),(.094,.041,.55),brass,.009)
        box("Back strap",(x,.469,.40),(.094,.041,.55),brass,.009)
        for z in (.175,.313,.53):
            cyl("Hand-set brass rivet",(x,-.494,z),.021,.017,iron,12,rotation=(math.pi/2,0,0))
    box("Lock escutcheon",(0,-.485,.495),(.29,.038,.229),brass,.031)
    cyl("Lock shadow",(0,-.512,.515),.028,.01,iron,12,rotation=(math.pi/2,0,0))
    box("Hasp", (0,-.503,.598),(.07,.041,.135),iron,.012)
    for x in (-.36,.36):
        box("Raised handle mount",(x,.03,.756),(.142,.109,.047),brass,.014)
    line("Brass carrying bail",[(-.36,.03,.77),(-.32,.02,.83),(-.2,.02,.93),(0,.02,.964),(.2,.02,.93),(.32,.02,.83),(.36,.03,.77)],.025,iron)
    box("Folded cloth beside case",(.64,-.23,.037),(.39,.32,.074),felt,.026,angle=.13)
    cyl("Earthenware medicine jar",(.89,-.21,.16),.127,.22,jar,18)
    cyl("Jar lip",(.89,-.21,.277),.1,.034,jar)
    cyl("Cork",(.89,-.21,.31),.078,.061,wood)
    line("Tied paper around bottle",ring_points(.89,-.21,.233,.112,.112),.013,parchment,True)


def lucky_charm():
    leather = material("Twisted hemp dyed cord", (.4,.24,.13), .87, grain="cloth")
    metal = material("Hammered old bronze", (.56,.32,.13), .45, .67)
    relief = material("Darker bronze chased border", (.37,.21,.087), .5,.7)
    accent = material("Glazed blue earthenware bead", (.11,.33,.45), .33)
    line("Closed braided cord",[(-.29,-.15,.12),(-.47,.13,.075),(-.47,.54,.045),(-.27,.82,.06),(0,.94,.09),
                               (.28,.80,.045),(.47,.53,.07),(.49,.18,.073),(.31,-.17,.10),(0,-.27,.15)],.028,leather,True)
    for z in (.097,.109,.121):
        line("Knotted twine wrap",[(-.079,-.23,z),(-.054,-.28,z+.022),(0,-.31,z+.018),(.055,-.27,z+.02),(.078,-.22,z)],.015,leather)
    cyl("Blue threaded bead",(0,-.328,.135),.078,.12,accent,16,rotation=(math.pi/2,0,0))
    cyl("Stamped oval bronze pendant",(0,-.67,.085),.31,.112,metal,32,scale=(.94,1.17,1))
    line("Pendant outer chased rim",ring_points(0,-.67,.145,.264,.325,32),.023,relief,True)
    line("Forged eyelet",ring_points(0,-.36,.135,.065,.088),.017,relief,True)
    rays = []
    for i in range(16):
        a=i*math.tau/16
        r=.188 if i%2==0 else .080
        rays.append((r*math.cos(a),-.67+r*math.sin(a),.155))
    line("Hand-cut star rosette",rays,.012,relief,True)
    cyl("Small central enamel boss",(0,-.67,.158),.045,.037,accent,16)
    for i in range(12):
        a = i*math.tau/12
        cyl("Punched lip studs",(.224*math.cos(a),-.67+.277*math.sin(a),.145),.013,.014,metal,8)


def sextant():
    brass = material("Amber brass sextant frame", (.58,.36,.12), .38,.67)
    inlay = material("Dark polished inlay", (.22,.13,.058), .59,.36)
    wood = material("Rosewood hand grip", (.33,.18,.093), .67, grain="wood")
    ivory = material("Pale bone scale inlay", (.76,.69,.48), .68)
    glass = material("Muted blue root mirror", (.27,.43,.46), .28,.12)
    pivot=(0,.49,.17)
    angles=[math.radians(-140+i*100/24) for i in range(25)]
    arc=[(1.11*math.cos(t),.49+1.11*math.sin(t),.17) for t in angles]
    line("Graduated outer brass arc",arc,.046,brass)
    line("Pale inset graduated strip",[(1.11*math.cos(t),.49+1.11*math.sin(t),.211) for t in angles],.023,ivory)
    for i, t in enumerate(angles[::2]):
        length=.066 if i%3==0 else .042
        line("Cut graduation",[(r*math.cos(t),.49+r*math.sin(t),.23) for r in (1.11-length,1.13)],.006,inlay)
    for x,y,z in (arc[0],arc[-1]):
        line("Open triangular brass limb",[pivot,(x*.45,.49+(y-.49)*.45,.17),(x,y,z)],.041,brass)
    line("Pivoted index arm",[(0,.49,.25),(.11,.08,.25),(.31,-.54,.25)],.035,inlay)
    box("Index vernier clamp",(.32,-.56,.239),(.15,.11,.11),brass,.018)
    cyl("Central pivot",pivot,.095,.16,brass)
    box("Back hand grip",(0,.08,.067),(.155,.47,.135),wood,.035)
    box("Fixed horizon mirror",(-.25,.28,.32),(.185,.036,.185),brass,.016)
    box("Horizon mirror inset",(-.25,.307,.327),(.145,.014,.138),glass,.01)
    box("Movable index mirror",(.15,.15,.30),(.165,.045,.155),brass,.014)
    box("Index mirror inset",(.15,.178,.308),(.12,.016,.114),glass,.007)
    cyl("Short observation barrel",(.465,-.009,.214),.059,.36,brass,22,rotation=(0,math.pi/2,0))
    cyl("Observation barrel collar",(.60,-.009,.214),.073,.064,inlay,24,rotation=(0,math.pi/2,0))


def brass_telescope():
    brass = material("Satin travel spyglass brass", (.59,.37,.134), .39,.60)
    edge = material("Dark aged brass edges", (.34,.201,.067), .44,.61)
    leather = material("Deep marine blue leather grip", (.115,.182,.214), .74)
    glass = material("Blue tinted reflecting lens", (.183,.459,.49), .25,.1)
    axis=(0,math.pi/2,0)
    for x,r,length,m in ((.01,.166,.92,leather),(-.57,.153,.31,brass),(-.88,.118,.41,brass),
                         (-1.10,.092,.29,brass),(-1.245,.097,.085,edge),(.57,.179,.34,brass),
                         (.745,.196,.081,edge)):
        cyl("Handheld optical sleeve",(x,0,.21),r,length,m,32,rotation=axis)
    for x,r in ((-.452,.169),(-.715,.148),(-1.025,.115),(.445,.175),(.674,.192)):
        cyl("Turned brass collar",(x,0,.21),r,.047,edge,32,rotation=axis)
    cyl("Front recessed glass",(.792,0,.21),.163,.012,glass,32,rotation=axis)
    cyl("Eye glass",(-1.289,0,.21),.065,.011,glass,24,rotation=axis)
    line("Grip handstitched seam",[(-.39+i*.12,-.113,.334) for i in range(7)],.009,edge)
    for i in range(8):
        x=-.405+i*.111
        line("Individual saddle stitch",[(x,-.122,.328),(x+.018,-.111,.34),(x+.034,-.100,.342)],.0048,brass)
    line("Separate leather wrist loop",[(.355,.12,.31),(.205,.30,.13),(-.15,.34,.074),(-.27,.40,.055),
                                      (-.03,.50,.06),(.34,.39,.095),(.46,.18,.28)],.018,leather)


def naval_chart():
    paper=material("Antique parchment",(.75,.62,.377),.9,grain="paper")
    ink=material("Umber map linework",(.31,.194,.099),.85)
    red=material("Red sailing rhumb ink",(.51,.175,.115),.83)
    blue=material("Faded lapis coastline ink",(.22,.337,.35),.84)
    cord=material("Chart roll twine",(.45,.26,.13),.83,grain="cloth")
    brass=material("Chart weight brass",(.59,.4,.18),.44,.62)
    box("Parchment chart leaf",(0,0,.058),(1.86,1.36,.061),paper,.023)
    cyl("Furled left margin",(-.879,0,.135),.102,1.41,paper,28,rotation=(math.pi/2,0,0))
    cyl("Loose right margin",(.907,0,.115),.064,1.41,paper,24,rotation=(math.pi/2,0,0))
    line("Parchment sheet neatline",[(-.775,-.59,.093),(.79,-.59,.093),(.79,.59,.093),(-.775,.59,.093)],.007,ink,True)
    line("Fictional northwest coastline",[(-.78,.5,.1),(-.62,.48,.1),(-.48,.41,.1),(-.33,.44,.1),
                                         (-.23,.31,.1),(-.25,.21,.1),(-.09,.12,.1),(-.19,.046,.1),(-.33,.04,.1),
                                         (-.48,-.09,.1),(-.63,-.18,.1),(-.76,-.18,.1)],.011,blue)
    line("Fictional broken archipelago",[(-.02,-.17,.1),(.075,-.11,.1),(.162,-.16,.1),(.142,-.28,.1),(.055,-.3,.1)],.009,blue,True)
    line("Fictional offshore island",[(.252,.30,.1),(.32,.40,.1),(.45,.345,.1),(.473,.24,.1),(.373,.245,.1)],.009,blue,True)
    line("Fictional southeastern shoreline",[(.788,-.57,.1),(.66,-.49,.1),(.51,-.48,.1),(.431,-.4,.1),(.30,-.418,.1),
                                             (.23,-.55,.1),(.19,-.59,.1)],.010,blue)
    for j in range(4):
        t=math.tau/8*j
        dx,dy=.44*math.cos(t),.44*math.sin(t)
        line("Hand drawn rhumb line",[(.39-dx,-.13-dy,.1),(.39+dx,-.13+dy,.1)],.0048,red)
    line("Compass rose circle",ring_points(.39,-.13,.105,.123,.123,24),.006,ink,True)
    line("Compass rose primary star",[(.39+.104*math.cos(i*math.tau/8)*(.42 if i%2 else 1),
                                      -.13+.104*math.sin(i*math.tau/8)*(.42 if i%2 else 1),.11) for i in range(8)],.006,red,True)
    cyl("Round travel chart weight",(-.54,-.41,.123),.064,.05,brass)
    line("Loosened chart roll tie",[(-.93,-.26,.23),(-.995,-.23,.217),(-1.014,-.24,.16),
                                  (-.991,-.22,.089),(-.879,-.2,.05),(-.81,-.24,.115),(-.821,-.245,.21)],.014,cord,True)


def preview(dst):
    sc = bpy.context.scene
    meshes = [x for x in sc.objects if x.type=="MESH"]
    points = [o.matrix_world@Vector(c) for o in meshes for c in o.bound_box]
    lo = Vector([min(p[k] for p in points) for k in range(3)])
    hi = Vector([max(p[k] for p in points) for k in range(3)])
    center = (lo+hi)*.5
    span = max(hi-lo)
    bpy.ops.object.camera_add(location=center+Vector((.82,-.94,1.12)).normalized()*span*4)
    cam = bpy.context.object
    cam.rotation_euler = (center-cam.location).to_track_quat("-Z","Y").to_euler()
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = span*1.40
    sc.camera = cam
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 10
    sc.render.resolution_x, sc.render.resolution_y, sc.render.resolution_percentage = 480,400,100
    sc.world = bpy.data.worlds.new("Studio lighting")
    sc.world.use_nodes = True
    sc.world.node_tree.nodes["Background"].inputs[0].default_value = (.45,.49,.55,1)
    bpy.ops.object.light_add(type="SUN",rotation=(.46,-.48,-.72))
    bpy.context.object.data.energy = 3.0
    sc.render.filepath = str(dst)
    bpy.ops.render.render(write_still=True)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out",type=Path,required=True)
    p.add_argument("--preview",action="store_true")
    a = p.parse_args(sys.argv[sys.argv.index("--")+1:])
    a.out.mkdir(parents=True,exist_ok=True)
    for stem, author in zip(CATALOG,(ledger,medicine_chest,lucky_charm,sextant,brass_telescope,naval_chart)):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        author()
        path = a.out/(stem+".glb")
        if path.exists():
            raise FileExistsError(path)
        bpy.ops.export_scene.gltf(filepath=str(path),export_format="GLB",export_animations=False)
        raw=path.read_bytes()
        n=struct.unpack_from("<I",raw,12)[0]
        doc=json.loads(raw[20:20+n])
        triangles=sum(doc["accessors"][p["indices"]]["count"]//3 for m in doc["meshes"] for p in m["primitives"])
        assert 100 <= triangles <= 3500 and len(raw) < 1_000_000
        assert all(p["attributes"].get("TEXCOORD_0") is not None for m in doc["meshes"] for p in m["primitives"])
        assert all("baseColorTexture" in m["pbrMetallicRoughness"] for m in doc["materials"])
        assert all("uri" not in row for key in ("images","buffers") for row in doc[key])
        if a.preview:
            # Render the exported bytes after a clean import, not the authoring scene.
            bpy.ops.wm.read_factory_settings(use_empty=True)
            bpy.ops.import_scene.gltf(filepath=str(path))
            preview(a.out/(stem+".png"))
        sha=hashlib.sha256(raw).hexdigest()
        proof={"targetAssetKey":"Relics/"+stem,"gearId":CATALOG[stem][0],"file":path.name,
               "source":"mare-procedural-gear-original-review", "author":"Mare Essentia / OpenAI Dot-assisted original modeling",
               "license":"PROJECT_ORIGINAL_ART","date":date.today().isoformat(),"projectOriginal":True,"derived":False,"externalInputs":[],
               "tool":"tools/vibe_misc_gear.py (Blender, procedural mesh and color maps)",
               "sourceSha256":sha,"sha256":sha,"sourceGitBlobSha1":hashlib.sha1(f"blob {len(raw)}\0".encode()+raw).hexdigest(),
               "bytes":len(raw),"triangles":triangles,"embeddedTextures":len(doc["images"]),
               "intakeMode":"PRIVATE_ARCHIVE_ONLY","registrationStatus":"HOLD_SOURCE_REVIEW",
               "registrationApproved":False,"visualQualityApproved":False,"nativeRuntimeVerified":False,"archiveApproved":False}
        path.with_suffix(".glb.license.json").write_text(json.dumps(proof,indent=2)+"\n",encoding="utf-8")
        print("MODEL_SOURCE="+json.dumps(proof,separators=(",",":")),flush=True)


if __name__ == "__main__":
    main()
