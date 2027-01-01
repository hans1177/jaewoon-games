"""Motion-only transfer of the exact cumulative Mare review library onto V5 or compatible integrated review.
No new finger tracks or geometry modifications. Explicit SHA-pinned format and target.
"""
import hashlib,json,sys,copy
from pathlib import Path
import numpy as np
from retarget_walk import sha,load
from batch_mare_library import read_clip,append_clip,put_glb,SOURCE_SHA
LIB_SHA="c159e93d351738fc617f745f5469398925328aa97acf5aca47bfb8240bdb35a0"
V5_SHA="98db27b6c8fc1f815a4435f2b1f0618a990b4c79fab4a61482fa4eaa53b419b2"
PACKET_SHA="0b4af03be1b1421c80704a5fac3e3b7628c92ebe18229f02a9e5b3b01565777b"
ORIGINAL=["idle","walk","attack","hit","death","finger_curl_review","finger_index_left_review"]
def hexsha(x):return hashlib.sha256(x).hexdigest()
def body_signature(j,b,s):
    joints=s["joints"][:17];assert len(joints)==17
    p={c:i for i,n in enumerate(j["nodes"]) for c in n.get("children",[])}
    rest=[]
    for i in joints:
        n=j["nodes"][i]
        assert "matrix" not in n
        parent=p.get(i)
        rest.append({"index":i,"name":n["name"],"parent_index":parent,"parent_name":j["nodes"][parent]["name"] if parent is not None else None,"translation":n.get("translation",[0,0,0]),"rotation":n.get("rotation",[0,0,0,1]),"scale":n.get("scale",[1,1,1])})
    a=j["accessors"][s["inverseBindMatrices"]];v=j["bufferViews"][a["bufferView"]]
    assert a["componentType"]==5126 and a["type"]=="MAT4" and a["count"]==len(s["joints"]) and v.get("byteStride",64)==64
    start=v.get("byteOffset",0)+a.get("byteOffset",0)
    return {"joint_indices":joints,"rests":rest,"first17_bind_sha256":hexsha(b[start:start+17*64])}
def digest(a):return hexsha(np.ascontiguousarray(a,dtype="<f4").tobytes())
def make_packet(lib,packet):
    assert sha(lib)==LIB_SHA
    j,b=load(lib)
    assert len(j["skins"])==1 and len(j["skins"][0]["joints"])==17 and len(j["animations"])==137
    signature=body_signature(j,b,j["skins"][0])
    body=set(signature["joint_indices"]);data={};clips=[]
    for a in j["animations"]:
        if not a["name"].startswith("mare_"):continue
        number=len(clips);times,channels=read_clip(j,b,a);tk="t_"+str(number);data[tk]=times
        tracks=[]
        for k,((node,path),values) in enumerate(channels.items()):
            assert node in body and path in ("rotation","translation")
            key=f"a_{number}_{k}";data[key]=values
            tracks.append({"node":node,"name":j["nodes"][node]["name"],"path":path,"array":key,"sha256":digest(values)})
        clips.append({"name":a["name"],"time_array":tk,"time_sha256":digest(times),"frames":len(times),"duration":float(times[-1,0]),"tracks":tracks})
    assert len(clips)==132 and len({a["name"] for a in clips})==132 and sum(a["frames"] for a in clips)==13826
    meta={"status":"MOTION_ONLY_REVIEW_PACKET_NO_ACTIVATION","source_library_sha256":LIB_SHA,"mare_source_sha256":SOURCE_SHA,"body_signature":signature,"clips":clips,"activation":False}
    data["metadata_utf8"]=np.frombuffer(json.dumps(meta,separators=(",",":")).encode(),dtype=np.uint8)
    np.savez_compressed(packet,**data);assert sha(packet)==PACKET_SHA
    print("PACKET",sha(packet),len(clips))
def append(packet,packet_sha,target,target_sha,out,receipt):
    assert packet_sha==PACKET_SHA and sha(packet)==packet_sha and sha(target)==target_sha
    with np.load(packet,allow_pickle=False) as npz:
        meta=json.loads(npz["metadata_utf8"].tobytes())
        assert meta["source_library_sha256"]==LIB_SHA and meta["mare_source_sha256"]==SOURCE_SHA and meta["activation"] is False
        tj,tb=load(target);j=copy.deepcopy(tj);buf=bytearray(tb)
        assert [len(s["joints"]) for s in tj["skins"]]==[17,49]
        for s in tj["skins"]:assert body_signature(tj,tb,s)==meta["body_signature"]
        assert [a["name"] for a in tj["animations"]]==ORIGINAL
        old_nodes=copy.deepcopy(tj["nodes"])
        old_anim=copy.deepcopy(tj["animations"])
        for a in meta["clips"]:
            times=npz[a["time_array"]]
            assert digest(times)==a["time_sha256"] and len(times)==a["frames"] and float(times[-1,0])==a["duration"]
            channels=[]
            for t in a["tracks"]:
                v=npz[t["array"]]
                assert digest(v)==t["sha256"] and len(v)==len(times) and np.isfinite(v).all()
                assert t["node"] in meta["body_signature"]["joint_indices"] and tj["nodes"][t["node"]]["name"]==t["name"]
                channels.append((t["node"],t["path"],v))
            append_clip(j,buf,a["name"],times,channels)
        assert len(j["animations"])==139 and len({a["name"] for a in j["animations"]})==139
        assert j["nodes"]==old_nodes and j["skins"]==tj["skins"] and j["meshes"]==tj["meshes"] and j["materials"]==tj["materials"] and j["animations"][:7]==old_anim
        assert bytes(buf[:len(tb)])==tb
        put_glb(j,buf,out)
        oj,ob=load(out);look={a["name"]:a for a in oj["animations"]}
        for a in meta["clips"]:
            times,tracks=read_clip(oj,ob,look[a["name"]]);assert digest(times)==a["time_sha256"] and len(tracks)==len(a["tracks"])
            for t in a["tracks"]:assert digest(tracks[(t["node"],t["path"])])==t["sha256"]
        info={"status":"V5_MARE_132_MOTION_APPEND_REVIEW_ONLY","source_library_sha256":LIB_SHA,"source_mare_sha256":SOURCE_SHA,"motion_packet_sha256":packet_sha,"target_sha256":target_sha,"result_sha256":sha(out),"old_clips_preserved":7,"added_mare_clips":132,"total_clips":139,"source_timekeys":13826,"target_skin_joint_counts":[17,49],"shared_17_body_rest_bind_indices_exact":True,"all_new_motion_track_bytes_verified":True,"source_hand_digit_tracks":0,"new_digit_tracks_synthesized":0,"target_original_nodes_skins_meshes_materials_bin_prefix_exact":True,"activation":False,"hold":"Visual/gear/foot/individual motion review; added source motion does not animate digit joints. Prior finger-curl/index review clips unchanged."}
        Path(receipt).write_text(json.dumps(info,indent=2)+"\n");print(json.dumps(info,indent=2))
if __name__=="__main__":
    if sys.argv[1]=="packet":make_packet(*sys.argv[2:])
    elif sys.argv[1]=="append":append(*sys.argv[2:])
    else:raise SystemExit("packet or append required")
