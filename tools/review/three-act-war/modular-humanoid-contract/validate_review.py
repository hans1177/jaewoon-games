#!/usr/bin/env python3
"""Optional modular character structure/evidence reviewer. Never approves or alters assets."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import struct
import sys

def require(ok, message):
    if not ok:
        raise ValueError(message)

def sha(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()

def load_glb(path):
    b = path.read_bytes()
    require(len(b) >= 20 and struct.unpack_from("<4sII", b) == (b"glTF", 2, len(b)), "invalid GLB")
    size, kind = struct.unpack_from("<I4s", b, 12)
    require(kind == b"JSON" and size <= len(b)-20, "invalid GLB JSON")
    return json.loads(b[20:20+size])

def check_structure(doc, profile):
    n = doc["nodes"]; parent = {}
    for i, node in enumerate(n):
        for c in node.get("children", []):
            require(isinstance(c, int) and 0 <= c < len(n) and c not in parent, "invalid/multiple node parent")
            parent[c] = i
    active = set(); visiting = set()
    def visit(i):
        require(isinstance(i, int) and 0 <= i < len(n) and i not in visiting, "invalid scene cycle")
        if i in active: return
        visiting.add(i)
        for c in n[i].get("children", []): visit(c)
        visiting.remove(i); active.add(i)
    for i in doc["scenes"][doc.get("scene", 0)]["nodes"]: visit(i)
    names = {n[i].get("name"): i for i in active}
    require(all(n[i].get("name") for i in active) and len(names) == len(active), "active names not unique")
    mesh_nodes = {n[i]["name"]: i for i in active if "mesh" in n[i]}
    joints = {i for skin in doc["skins"] for i in skin["joints"]}
    require(joints <= active, "skin references inactive joints")
    roles = profile["joint_roles"]
    require(len(set(roles.values())) == len(roles), "duplicate joint roles")
    for role, name in roles.items():
        require(names.get(name) in joints, "missing joint role: " + role)
    for child, ancestor in profile["joint_parent_roles"].items():
        require(parent.get(names[roles[child]]) == names[roles[ancestor]], "unexpected parent: " + child)
    for role, names_for_role in profile["mesh_roles"].items():
        require(names_for_role and all(name in mesh_nodes for name in names_for_role), "missing mesh role: " + role)
        for name in names_for_role:
            node = n[mesh_nodes[name]]
            require("skin" in node and node["skin"] < len(doc["skins"]), "unskinned module: " + name)
            require(all(i in doc["skins"][node["skin"]]["joints"] for i in
                [names[roles[role_name]] for role_name in profile["mesh_attachment_roles"][role]]),
                "module skin lacks attachment role: " + name)
    require(not set(profile["retired_mesh_node_names"]) & set(mesh_nodes), "retired mesh still active")
    active_meshes = [n[i]["mesh"] for i in mesh_nodes.values()]
    require(all(0 <= i < len(doc["meshes"]) for i in active_meshes), "invalid mesh reference")
    inactive = [m.get("name") for i,m in enumerate(doc["meshes"]) if i not in set(active_meshes)]
    clips = [a["name"] for a in doc["animations"]]
    require(len(clips) == len(set(clips)), "duplicate clip names")
    require(set(profile["required_review_clips"]) <= set(clips), "missing reviewed motion")
    def length(role):
        t=n[names[roles[role]]].get("translation", [0,0,0])
        require(len(t)==3 and all(math.isfinite(x) for x in t), "invalid translation: "+role)
        return math.sqrt(sum(x*x for x in t))
    scale=length("hips")
    require(scale > 0, "zero normalization anchor")
    ratios={role:length(role)/scale for role in ("neck","head","wrist_l","wrist_r","foot_l","foot_r")}
    require(all(v>0 for v in ratios.values()), "zero module attachment segment")
    observed={"nodes":len(n),"scene_nodes":len(active),"active_mesh_nodes":len(mesh_nodes),
        "mesh_records":len(doc["meshes"]),"unreferenced_mesh_records":inactive,
        "unique_skin_joints":len(joints),"skins":len(doc["skins"]),"clips":len(clips),
        "local_segment_ratio_to_hips_translation":ratios}
    # Exact observed reference checks are character-specific, not target proportions for future heads.
    for k,v in profile["expected_structure"].items(): require(observed[k]==v,"structure mismatch: "+k)
    return observed

def inspect(profile, model, evidence, sources):
    require(profile["schema"] == 1, "unsupported profile")
    digest=sha(model);require(digest==profile["candidate_sha256"],"candidate SHA mismatch")
    observed=check_structure(load_glb(model),profile)
    verified_sources={}
    for name, entry in profile["source_references"].items():
        p=sources/entry["file"];require(p.is_file() and not p.is_symlink() and sha(p)==entry["sha256"],"source missing/mismatch: "+name)
        verified_sources[name]={"sha256":entry["sha256"],"purpose":entry["purpose"]}
    proof={}
    for kind, entry in profile["retained_receipts"].items():
        p=evidence/entry["file"];require(p.is_file() and not p.is_symlink() and sha(p)==entry["sha256"],"receipt missing/mismatch: "+kind)
        proof[kind]=json.loads(p.read_text())
    # Current shield adapter: explicit evidence lineage. No claim that earlier model proofs cover final raster.
    a, n, v, h, s, t=(proof[k] for k in ("assembly","native","video","hand_shoes","shoulder","transition"))
    require(a["output_sha256"]==digest==v["source_sha256"],"assembly/video candidate mismatch")
    require(a["input_hand_shoes_sha"]==h["output_sha256"] and a["shoulder_sha"]==s["candidate_sha256"] and a["continuous_sha"]==t["output_sha256"],"assembly predecessor mismatch")
    require(a["all_146_prior_clips_exact"] and a["hand_size_shoes_unchanged"] and h["all_geometry_skin_and_motion_exact"] and s["all_146_motion_curves_exact"] and t["source146_animations_exact"],"prior preservation missing")
    require(n["ok"] and n["clips"]==observed["clips"] and n["joints"]==observed["unique_skin_joints"] and n["prior_clips_exact"]==146 and n["native_pose_delta"]==0 and n["native_rest_delta"]==0 and n["all_skin_bind_arrays_exact"],"native receipt disagrees")
    require(v["clips"][0]["clip"]==a["new_clip"]==t["output_clip"] and n["continuous_tracks"]==a["new_clip_channels"],"continuous motion mismatch")
    require(a["grip_hold"] and a["armored_shoulder_overlap_hold"] and t["shield2_previous_grip_hold_preserved"],"existing HOLD lost")
    return {"status":"REVIEW_ONLY_HOLD","candidate_sha256":digest,"structure":observed,
            "source_references":verified_sources,"retained_receipts":profile["retained_receipts"],
            "evidence":{"native_pose_samples":n["native_146_pose_samples"],"native_pose_delta":n["native_pose_delta"],
              "native_raster":n["raster"],"continuous_seconds":n["continuous_length"],"continuous_channels":n["continuous_tracks"],
              "ancestor_transition_comparison":t["transitions"],"ancestor_boot_floor_min_m":t["actual_boot_floor_after_min"],
              "candidate_raster_scope":"retained Blender review video, not Godot device proof",
              "native_receipt_binding":"exact retained receipt SHA and reported counts; native receipt itself has no candidate SHA"},
            "unresolved":profile["unresolved"],"owner_direction":profile["owner_direction"],
            "next_character_ready":False,"universal_maker_verified":False,
            "visual_approval":False,"game_registration":False,"production_activation":False}

def main():
    a=argparse.ArgumentParser(description=__doc__)
    a.add_argument("--profile",type=Path,required=True);a.add_argument("--glb",type=Path,required=True)
    a.add_argument("--evidence",type=Path,required=True);a.add_argument("--sources",type=Path,required=True)
    x=a.parse_args()
    try:
        result=inspect(json.loads(x.profile.read_text()),x.glb,x.evidence,x.sources)
    except (ValueError,OSError,KeyError,TypeError,IndexError,struct.error) as e:
        print(json.dumps({"status":"REJECT_MISSING_OR_MISMATCHED_EVIDENCE","reason":str(e),"visual_approval":False}))
        return 2
    print(json.dumps(result,indent=2,sort_keys=True));return 0
if __name__=="__main__": raise SystemExit(main())
