"""Draft galleon silhouettes from verified Mare V5 originals, without changing live asset IDs."""
import argparse
import hashlib
import json
import math
import struct
from pathlib import Path

SHIPS = {
    "galleon": ("da8d325f12a68d2f5f7fbb88a63639dda48488e10e00b962bd6b120219b4f1d8", 51, 16.5),
    "manila_galleon": ("62efc81d5394e6b9a2839f9edaf101bf4133fc16695141bad507258f068c8be2", 54, 18),
}

def smooth(t):
    t = min(1.0,max(0.0,t))
    return t*t*(3-2*t)

def form(ship,p,length,beam):
    x,y,z = p
    q=x/(length*.48)
    stern=smooth((-q-.30)/.66)
    bow=smooth((q-.18)/.76)
    crown=smooth((y+beam*.05)/(beam*.45)) * (1-smooth((y-beam*.58)/(beam*.49)))
    rig=smooth((y-beam*.23)/(beam*.8))
    belly=(1-smooth(abs(q+.11)))*(1-rig)
    if ship=="galleon":
        # Atlantic ship: narrow entrance, tall aft galleries, high fore rig.
        return (x, y + beam*(.165*stern+.062*bow)*crown + y*.11*rig,
                z*(1-.20*bow*(1-rig)-.11*stern*(1-rig)-.10*rig))
    # Manila carry ship: rounded full quarters, lower afterworks and wide cargo sail plan.
    return (x, y - beam*.140*stern*crown - beam*.073*belly*(1-smooth((y+beam*.36)/(beam*.4))) - y*.10*rig,
            z*(1+.185*stern*(1-rig)+.12*belly+.11*rig))

def patch(ship, src, out):
    expected,length,beam=SHIPS[ship]
    before=src.read_bytes()
    proof=json.loads(src.with_suffix(".glb.license.json").read_text())
    if hashlib.sha256(before).hexdigest()!=expected or proof["sourceSha256"]!=expected or proof["license"]!="PROJECT_ORIGINAL_ART":
        raise ValueError(f"UNVERIFIED_V5_SOURCE:{ship}")
    magic,version,n,jlen,jtype=struct.unpack_from("<5I",before)
    if (magic,version,n,jtype)!=(0x46546c67,2,len(before),0x4e4f534a):
        raise ValueError(f"GLB_HEADER:{ship}")
    gltf=json.loads(before[20:20+jlen])
    blen,btype=struct.unpack_from("<2I",before,20+jlen)
    body=bytearray(before[28+jlen:])
    if len(body)!=blen or btype!=0x004e4942 or any("uri" in row for row in gltf["buffers"]+gltf.get("images",[])):
        raise ValueError(f"EXTERNAL_OR_INVALID_BUFFER:{ship}")
    by_mesh={node["mesh"]:node["name"] for node in gltf["nodes"] if "mesh" in node}
    ids=set()
    for idx,mesh in enumerate(gltf["meshes"]):
        if idx not in by_mesh:
            raise ValueError("unexpected disconnected mesh")
        for primitive in mesh["primitives"]:
            if primitive.get("mode",4)!=4 or "NORMAL" in primitive["attributes"] or "TANGENT" in primitive["attributes"]:
                raise ValueError("source layout changed; don't distort supplied normals")
            ids.add(primitive["attributes"]["POSITION"])
    bounds=[[],[]]
    for key in ("old","new"):
        bounds[0 if key=="old" else 1][:]=[[math.inf]*3,[-math.inf]*3]
    for i in ids:
        a=gltf["accessors"][i];v=gltf["bufferViews"][a["bufferView"]]
        if a["type"]!="VEC3" or a["componentType"]!=5126 or v["buffer"]!=0 or "sparse" in a:
            raise ValueError("source vertex format changed")
        base=v.get("byteOffset",0)+a.get("byteOffset",0)
        stride=v.get("byteStride",12)
        mins,maxs=[math.inf]*3,[-math.inf]*3
        for k in range(a["count"]):
            o=base+k*stride
            p=struct.unpack_from("<3f",body,o)
            u=form(ship,p,length,beam)
            struct.pack_into("<3f",body,o,*u)
            u=struct.unpack_from("<3f",body,o)
            for j in range(3):
                bounds[0][0][j]=min(bounds[0][0][j],p[j]); bounds[0][1][j]=max(bounds[0][1][j],p[j])
                bounds[1][0][j]=min(bounds[1][0][j],u[j]); bounds[1][1][j]=max(bounds[1][1][j],u[j])
                mins[j]=min(mins[j],u[j]); maxs[j]=max(maxs[j],u[j])
        a["min"],a["max"]=mins,maxs
    # Wood, iron, brass and sailcloth remain distinct; existing textures stay attached.
    colors={
        "galleon":{"hull":[.51,.35,.22],"hull2":[.58,.39,.24],"darkwood":[.27,.17,.11],"bronze":[.64,.45,.23],"sail":[.91,.83,.66],"sailshade":[.67,.56,.39]},
        "manila_galleon":{"red":[.50,.32,.18],"hull2":[.59,.45,.26],"darkwood":[.24,.19,.12],"bronze":[.53,.42,.24],"sail":[.86,.82,.71],"sailshade":[.67,.63,.53]}
    }[ship]
    for mat in gltf["materials"]:
        name=mat["name"];p=mat.get("pbrMetallicRoughness",{})
        if name in colors:p["baseColorFactor"]=[*colors[name],1]
        if name in {"hull","hull2","darkwood","red","wood","deck","decklight","seam"}:p["metallicFactor"],p["roughnessFactor"]=0,.78 if ship=="galleon" else .88
        if name in {"sail","sailshade","sailbright"}:p["metallicFactor"],p["roughnessFactor"]=0,.96
        if name in {"bronze","gold"}:p["metallicFactor"],p["roughnessFactor"]=.62,.42 if ship=="galleon" else .58
    gltf["asset"]["generator"]="Mare Essentia V5 silhouette differentiation"
    j=json.dumps(gltf,separators=(",",":")).encode()
    j+=b" "*(-len(j)%4)
    out.parent.mkdir(parents=True,exist_ok=True)
    out.write_bytes(struct.pack("<5I",magic,version,28+len(j)+len(body),len(j),jtype)+j+struct.pack("<2I",len(body),btype)+body)
    receipt={
        "license":"PROJECT_ORIGINAL_ART","source":"derived from exact owner-approved Mare V5 original",
        "author":"Mare Essentia project","shipBlueprintId":ship,"variant":"full","derived":True,
        "parentAsset":src.name,"approvedReferenceSha256":expected,"sourceSha256":hashlib.sha256(out.read_bytes()).hexdigest(),
        "meshRoles":proof["meshRoles"],"meshCount":len(by_mesh),"sourceBounds":bounds[0],"candidateBounds":bounds[1],
        "assetProductionStatus":"SOURCE_CANDIDATE_NATIVE_QA_PENDING","visualQualityApproved":False,"actualRobloxRuntimeVerified":False
    }
    out.with_suffix(".glb.license.json").write_text(json.dumps(receipt,indent=2)+"\n")
    print(ship,receipt["meshCount"],receipt["sourceSha256"],receipt["sourceBounds"],receipt["candidateBounds"])

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("source",type=Path);p.add_argument("out",type=Path)
    cfg=p.parse_args()
    for n in SHIPS:patch(n,cfg.source/(n+"-v5.glb"),cfg.out/(n+"-silhouette-v1.glb"))
