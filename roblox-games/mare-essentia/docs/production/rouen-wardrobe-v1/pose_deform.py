"""Private source-stage garment weight refinement; run via Blender --background.
No registration, publishing, body hiding, native wear claim or mandatory CI.
A numerical diagnostic is not a substitute for a complete clothed target and walk test.
"""
import argparse
import hashlib
import json
import math
import sys
from pathlib import Path

import bpy

BONES = ("LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg")
ANGLE_DEG = (10, 20, 30, -10, -20, -30)
RECIPE = "continuous-hip-knee-side-v1"

def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def smooth(lo, hi, value):
    t = max(0.0, min(1.0, (value - lo) / (hi - lo)))
    return t * t * (3.0 - 2.0 * t)

def reset(arm):
    for bone in arm.pose.bones:
        bone.rotation_mode = "XYZ"
        bone.rotation_euler = (0, 0, 0)
    bpy.context.view_layer.update()

def evaluated_vertices(obj):
    bpy.context.view_layer.update()
    evaluated = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
    mesh = evaluated.to_mesh()
    try:
        return [evaluated.matrix_world @ vertex.co for vertex in mesh.vertices]
    finally:
        evaluated.to_mesh_clear()

def measure(arm, mesh):
    reset(arm)
    rest = evaluated_vertices(mesh)
    edges = [tuple(e.vertices) for e in mesh.data.edges]
    result = []
    for angle in ANGLE_DEG:
        reset(arm)
        for name, value in zip(BONES[1:], (angle, -angle, -.6 * angle, .6 * angle)):
            arm.pose.bones[name].rotation_euler[0] = math.radians(value)
        pose = evaluated_vertices(mesh)
        stretch = sorted((pose[i]-pose[j]).length/(rest[i]-rest[j]).length
                         for i,j in edges if (rest[i]-rest[j]).length > 1e-6)
        if any(not math.isfinite(r) for r in stretch):
            raise RuntimeError("non-finite evaluated edge")
        distortion = sorted(max(r, 1.0/max(r,1e-8)) for r in stretch)
        mesh.data.calc_loop_triangles()
        collapsed = 0
        for tri in mesh.data.loop_triangles:
            i,j,k=tri.vertices
            rest_area=(rest[j]-rest[i]).cross(rest[k]-rest[i]).length
            pose_area=(pose[j]-pose[i]).cross(pose[k]-pose[i]).length
            if rest_area>1e-10 and pose_area/rest_area<.05:
                collapsed+=1
        displacements = [(a-b).length for a,b in zip(rest,pose)]
        result.append({"angle_deg":angle, "max_edge_ratio":max(stretch),
                       "p95_edge_ratio":stretch[int(.95*(len(stretch)-1))],
                       "min_edge_ratio":min(stretch),
                       "max_symmetric_distortion":max(distortion),
                       "p95_symmetric_distortion":distortion[int(.95*(len(distortion)-1))],
                       "collapsed_triangles":collapsed,
                       "over_1_5":sum(r>1.5 for r in stretch),
                       "moved_vertices":sum(d>1e-4 for d in displacements),
                       "mean_displacement":sum(displacements)/len(displacements)})
    reset(arm)
    return result

def apply_weights(obj, width):
    # Smooth transitions in source world coordinates; this recipe specifically uses
    # the existing East-six 12-joint garment rig and meters. Nothing else is edited.
    for group in list(obj.vertex_groups):
        obj.vertex_groups.remove(group)
    groups = {name:obj.vertex_groups.new(name=name) for name in BONES}
    for v in obj.data.vertices:
        x, _, z = obj.matrix_world @ v.co
        left = smooth(-width, width, x)
        hip = smooth(.35,.80,z)
        knee = smooth(0,.42,z)
        w = {BONES[0]:hip, BONES[1]:(1-hip)*left*knee,
             BONES[2]:(1-hip)*(1-left)*knee,
             BONES[3]:(1-hip)*left*(1-knee),
             BONES[4]:(1-hip)*(1-left)*(1-knee)}
        # GLB standard 4-influence skin export. Deterministic tie order.
        keep = sorted(w.items(), key=lambda v:(-v[1],v[0]))[:4]
        keep = [(k,v) for k,v in keep if v>1e-8]
        total = sum(v for _,v in keep)
        for name, value in keep:
            groups[name].add([v.index], value/total, "REPLACE")
    for v in obj.data.vertices:
        weights = [g.weight for g in v.groups]
        if not weights or len(weights)>4 or abs(sum(weights)-1)>1e-5:
            raise RuntimeError("invalid normalized weight")

def mesh_signature(obj):
    return (tuple(tuple(round(v,7) for v in vert.co) for vert in obj.data.vertices),
            tuple(tuple(poly.vertices) for poly in obj.data.polygons),
            tuple(m.name for m in obj.data.materials))

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--source",type=Path,required=True)
    p.add_argument("--source-sha256",required=True)
    p.add_argument("--mesh-prefix",required=True)
    p.add_argument("--private-output",type=Path,required=True)
    args=p.parse_args(sys.argv[sys.argv.index("--")+1:])
    source=args.source.resolve()
    out=args.private_output.resolve()
    if source.suffix.lower()!=".glb" or sha(source)!=args.source_sha256:
        raise SystemExit("SOURCE_HASH_MISMATCH")
    if out.exists():
        raise SystemExit("PRIVATE_OUTPUT_MUST_BE_NEW")
    bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete(use_global=False)
    bpy.ops.import_scene.gltf(filepath=str(source))
    arms=[o for o in bpy.context.scene.objects if o.type=="ARMATURE"]
    targets=[o for o in bpy.context.scene.objects if o.type=="MESH" and o.name.startswith(args.mesh_prefix)]
    if len(arms)!=1 or len(targets)!=1:
        raise SystemExit("UNSUPPORTED_SOURCE_RIG_OR_TARGET")
    arm,obj=arms[0],targets[0]
    if len(arm.data.bones)!=12 or any(arm.pose.bones.get(n) is None for n in BONES):
        raise SystemExit("UNSUPPORTED_EAST_SIX_RIG")
    if not any(m.type=="ARMATURE" and m.object==arm for m in obj.modifiers):
        raise SystemExit("TARGET_NOT_SKINNED")
    sig={o.name:mesh_signature(o) for o in bpy.context.scene.objects if o.type=="MESH"}
    bone_sig=[(b.name,b.parent.name if b.parent else None,tuple(tuple(row) for row in b.matrix_local)) for b in arm.data.bones]
    bone_recipe_hash=hashlib.sha256(json.dumps(bone_sig,sort_keys=True).encode()).hexdigest()
    baseline=measure(arm,obj)
    candidates=[]
    for width in (.20,.30,.40):
        apply_weights(obj,width)
        result=measure(arm,obj)
        # Avoid selecting a nearly frozen garment merely because strain is low.
        movement=min(a["mean_displacement"]/max(b["mean_displacement"],1e-8) for a,b in zip(result,baseline))
        candidates.append({"width_m":width,"metrics":result,"min_movement_ratio":movement,
                           "max_edge_ratio":max(r["max_edge_ratio"] for r in result),
                           "max_symmetric_distortion":max(r["max_symmetric_distortion"] for r in result)})
    valid=[c for c in candidates if c["min_movement_ratio"]>=.50
           and all(a["collapsed_triangles"]<=b["collapsed_triangles"] for a,b in zip(c["metrics"],baseline))
           and all(a["max_symmetric_distortion"]<=b["max_symmetric_distortion"] for a,b in zip(c["metrics"],baseline))]
    if not valid:
        raise SystemExit("NO_MOVING_CANDIDATE")
    selected=min(valid,key=lambda c:(c["max_symmetric_distortion"],sum(r["over_1_5"] for r in c["metrics"])))
    apply_weights(obj,selected["width_m"])
    repeat=measure(arm,obj)
    if repeat!=selected["metrics"] or {o.name:mesh_signature(o) for o in bpy.context.scene.objects if o.type=="MESH"}!=sig:
        raise SystemExit("NONDETERMINISTIC_OR_GEOMETRY_CHANGED")
    out.mkdir(parents=True)
    candidate=out/"candidate.glb"
    bpy.ops.export_scene.gltf(filepath=str(candidate),export_format="GLB",export_yup=True,export_animations=False)
    receipt={"stage":"PRIVATE_SOURCE_POSE_DEFORMATION", "recipe":RECIPE,
             "source_sha256":args.source_sha256,"candidate_sha256":sha(candidate),
             "recipe_script_sha256":sha(Path(__file__)), "source_skeleton_sha256":bone_recipe_hash,
             "pose_angles_degrees":ANGLE_DEG,
             "target_mesh":obj.name,"mesh_geometry_topology_material_names_preserved":True,
             "rig_bones":len(arm.data.bones),"baseline":baseline,"candidates":candidates,"chosen":selected,
             "source_pose_measured":True,"complete_body_intersection_measured":False,
             "actual_walk_verified":False,"native_runtime_verified":False,
             "registration_approved":False,"production_approved":False,
             "verified_company_reusable":False,
             "status":"HOLD_PENDING_COMPLETE_BODY_FIT_AND_WALK"}
    (out/"evidence.json").write_text(json.dumps(receipt,indent=2)+"\n")
    print("PRIVATE_GARMENT_MEASURED",json.dumps({"source":source.name,
          "before":max(x["max_edge_ratio"] for x in baseline),"after":selected["max_edge_ratio"],
          "max_symmetric_distortion":selected["max_symmetric_distortion"],"width":selected["width_m"],"movement_ratio":selected["min_movement_ratio"],
          "status":receipt["status"]}))

if __name__=="__main__":
    main()
