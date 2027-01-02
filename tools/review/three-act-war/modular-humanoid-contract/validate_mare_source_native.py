#!/usr/bin/env python3
"""Review exact authorized Sea Ledger native body + separate decorative equipment. Never activates."""
import argparse,hashlib,json,math,struct,sys,tarfile,zipfile
from pathlib import Path

def require(ok,msg):
    if not ok:raise ValueError(msg)
def sha(p):
    with p.open("rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
def exact(p,digest,what):
    require(p.is_file() and not p.is_symlink() and sha(p)==digest,what+" missing/hash mismatch")
    return p
def glb(p):
    b=p.read_bytes();require(len(b)>=20 and struct.unpack_from("<4sII",b)==(b"glTF",2,len(b)),"GLB header")
    n,k=struct.unpack_from("<I4s",b,12);require(k==b"JSON","GLB JSON");d=json.loads(b[20:20+n]);o=20+n
    s,k=struct.unpack_from("<I4s",b,o);require(k==b"BIN\0" and o+8+s==len(b),"GLB BIN")
    return d,b[o+8:]
def members(path,expected,tar=False):
    out={}
    with (tarfile.open(path,"r:gz") if tar else zipfile.ZipFile(path)) as z:
        names=z.getnames() if tar else z.namelist()
        require(sorted(names)==sorted(expected),"archive member list mismatch")
        for n,h in expected.items():
            if tar:
                m=z.getmember(n);require(m.isfile(),"unsafe tar member");b=z.extractfile(m).read()
            else:b=z.read(n)
            require(hashlib.sha256(b).hexdigest()==h,"archive member mismatch: "+n);out[n]=b
    return out
def review(p,body,shield,mace,folder):
    require(p["schema"]==1,"schema mismatch")
    body=exact(body,p["sources"]["body"]["sha256"],"Mare original body")
    shield=exact(shield,p["sources"]["shield"]["sha256"],"Mare original shield")
    mace=exact(mace,p["sources"]["mace"]["sha256"],"Mare original mace")
    paths={k:exact(folder/e["filename"],e["sha256"],k) for k,e in p["evidence"].items()}
    d,_=glb(body);nodes=d["nodes"];joints=d["skins"][0]["joints"];jn=[nodes[i]["name"] for i in joints]
    clips=[a["name"] for a in d["animations"]]
    require(len(nodes)==222 and len(d["meshes"])==152 and len(d["skins"])==1 and len(jn)==len(set(jn))==69 and len(clips)==len(set(clips))==132,"source structure mismatch")
    require(all(n in clips for n in p["required_clips"]),"source motion missing")
    pn={nodes[c]["name"]:n["name"] for n in nodes for c in n.get("children",[])}
    require(all(pn.get(k)==v for k,v in p["joint_parents"].items()),"original joint parent mismatch")
    modules={n["name"]:n for n in nodes if "mesh" in n}
    require(len(modules)==152 and all(name in modules and modules[name]["skin"]==0 for name in p["visible_modules"]),"source module mapping mismatch")
    # Original body and equipment Git blobs are independently checked, not derived from a new bake.
    for name,path in (("body",body),("shield",shield),("mace",mace)):
        b=path.read_bytes();require(hashlib.sha1(("blob "+str(len(b))+"\0").encode()+b).hexdigest()==p["sources"][name]["git_blob"],"source Git blob mismatch: "+name)
    a,ab=glb(shield);c,cb=glb(paths["cosmetic_model"])
    require(a["nodes"]==c["nodes"] and cb.startswith(ab) and a["accessors"]==c["accessors"][:len(a["accessors"])] and a["bufferViews"]==c["bufferViews"][:len(a["bufferViews"])],"decorative shield altered source geometry")
    for am,cm in zip(a["meshes"],c["meshes"]):
        require(am["name"]==cm["name"] and len(am["primitives"])==len(cm["primitives"]),"shield primitive mismatch")
        for x,y in zip(am["primitives"],cm["primitives"]):
            require(x["indices"]==y["indices"] and all(x["attributes"][k]==y["attributes"][k] for k in ("POSITION","NORMAL")) and x["attributes"]["TEXCOORD_0"]==y["attributes"]["TEXCOORD_1"] and y["attributes"]["TEXCOORD_0"]>=len(a["accessors"]),"shield native UV route mismatch")
    require(len(a["meshes"])==len(c["meshes"])==2,"shield module count mismatch")
    triangles=sum(a["accessors"][q["indices"]]["count"]//3 for m in a["meshes"] for q in m["primitives"])
    require(triangles==1968,"shield triangle count")
    native=members(paths["native_archive"],p["archive_members"]["native"])
    wardrobe=members(paths["wardrobe_archive"],p["archive_members"]["wardrobe"],True)
    prop=members(paths["shield_archive"],p["archive_members"]["shield"])
    r=json.loads(native["mare_native_receipt.json"]);pose=json.loads(native["mare_native_pose_capture.json"])
    require(r["source_model_sha256"]==pose["source_model_sha256"]==p["sources"]["body"]["sha256"] and r["rig_bones"]==pose["rig_bones"]==69 and r["source_clips"]==pose["source_clips"]==132 and set(pose["names"])==set(jn),"native capture body mismatch")
    require(r["body_layer_sha256"]==pose["body_layer_sha256"]==hashlib.sha256(native["body_layer.gd"]).hexdigest(),"BodyLayer source mismatch")
    g=native["gait.json"];require(hashlib.sha1(("blob "+str(len(g))+"\0").encode()+g).hexdigest()==pose["gait_git_blob"]==p["gait_git_blob"],"gait exact source mismatch")
    counts=[]
    require(len(r["clips"])==len(pose["clips"])==4,"native clip count")
    for cl,frames in zip(r["clips"],pose["clips"]):
        require(cl==frames["summary"] and cl["clip"] in clips and cl["failures"]==0 and len(frames["frames"])==cl["sample_count"] and all(len(fr["pose"])==69 for fr in frames["frames"]),"native clip frame mismatch")
        counts.append([cl["clip"],cl["sample_count"]])
    require(counts==p["native_samples_by_clip"],"native sample totals mismatch")
    w=json.loads(wardrobe["equipped/wardrobe_review.json"]);wn=json.loads(wardrobe["equipped/native_wardrobe.json"]);wp=json.loads(wardrobe["equipped/native_pose.json"])
    wr=json.loads(wardrobe["equipped/wardrobe_render_receipt.json"])
    sc=json.loads(prop["shield-cosmetic-final-receipt.json"]);sn=json.loads(prop["native-shield-compatible.json"]);sp=json.loads(prop["native-cosmetic-pose.json"]);sr=json.loads(prop["native-runtime-material-override.json"]);br=json.loads(prop["cosmetic_wardrobe_render_receipt.json"])
    require(w["model_source_sha256"]==p["sources"]["body"]["sha256"] and w["native_joints"]==wn["joints"]==69 and w["native_clips"]==wn["clips"]==132 and not w["source_model_geometry_skin_and_animations_modified"],"wardrobe source mismatch")
    require(w["selected_visible_modules"]==wn["visible_modules"]==wr["visible_meshes"]==br["visible_meshes"]==p["visible_modules"] and wn["native_material_override_bound"]==5 and wn["source_shader_not_used"],"wardrobe module/tint mismatch")
    require(wp==sp and wp["source_pose"]=="shield_guard" and wp["source_pose_attachment_function"] and wp["source_native_fingers_function"],"native prop pose mismatch")
    require(wp["props"]["shield"]["bone"]=="lowerarm_l" and wp["props"]["mace"]["bone"]=="hand_r" and wn["props"]==wp["props"],"source attachment mismatch")
    require(sc["source_sha256"]==p["sources"]["shield"]["sha256"] and sc["compatible_candidate_sha256"]==br["shield_cosmetic_sha256"]==p["evidence"]["cosmetic_model"]["sha256"] and sc["native_original_69_joint_pose_exact"] and sc["native_original_shield_lowerarm_l_and_mace_hand_r_world_local_mount_exact"] and sc["native_geometry_position_normal_index_exact"],"cosmetic receipt mismatch")
    require(len(sn)==2 and all(x["source_uv_retained_as_uv2"] and x["albedo_tex_size"]==[1024,1024] for x in sn),"native texture binding mismatch")
    require(sr["source69"] and sr["source132"] and sr["mount_exact"] and sr["wrong_hash_rejected"] and all(all(x[k] is True for k in ("decorative_albedo_restored","mesh_identity_exact","source_worn_override_reproduced","transform_exact")) for x in sr["decorative_material_override"]),"runtime material override evidence mismatch")
    require(not sr["native_raster"] and not sc["native_raster"] and not w["native_source_material_shader_raster_proof"] and not sr["game_activation"] and not sc["game_activation"] and not w["game_activation"],"unexpected activation/raster claim")
    return {"status":"REVIEW_ONLY_HOLD","direction":p["owner_direction"],"sources":p["sources"],"original_body_structure":{"nodes":222,"mesh_records":152,"joints":69,"clips":132,"visible_wardrobe_modules":p["visible_modules"]},
      "native_body_layer":{"source_sha256":r["body_layer_sha256"],"gait_git_blob":pose["gait_git_blob"],"sample_count":sum(n for _,n in counts),"samples_by_clip":counts,"clips":r["clips"],"dummy_mesh_cleanup_error":b'Parameter "m" is null' in native["capture.log"]},
      "wardrobe":{"module_set":w["module_set"],"tints":w["variant_tints_linear_review"],"native_material_override_bound":5,"source_pose_and_props_equal":True,"mounts":{"shield":"lowerarm_l","mace":"hand_r"},"source_shader_raster_proven":False},
      "decorative_shield":{"triangles":triangles,"original_nodes_accessors_buffer_views_bin_prefix_exact":True,"original_position_normal_indices_exact":True,"source_uv0_retained_uv1":True,"native_material_override":sr,"existing_skirt_intersection":sc["known_wardrobe_skirt_intersection"]},
      "retained_video_sha256":p["evidence"]["source_video"]["sha256"],"unresolved":p["unresolved"],"visual_approval":False,"game_registration":False,"production_activation":False,"next_character_ready":False,"universal_maker_verified":False}
def main():
    a=argparse.ArgumentParser(description=__doc__)
    for n in ("profile","body","shield","mace","evidence"):a.add_argument("--"+n,type=Path,required=True)
    x=a.parse_args()
    try:r=review(json.loads(x.profile.read_text()),x.body,x.shield,x.mace,x.evidence)
    except (ValueError,OSError,KeyError,IndexError,TypeError,struct.error,tarfile.TarError,zipfile.BadZipFile) as e:
        print(json.dumps({"status":"REJECT_MISSING_OR_MISMATCHED_EVIDENCE","reason":str(e),"visual_approval":False}));return 2
    print(json.dumps(r,indent=2,sort_keys=True));return 0
if __name__=="__main__":raise SystemExit(main())
