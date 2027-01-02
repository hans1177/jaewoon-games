"""Select an exact existing equipment-specific motion for review, never activate."""
import hashlib, json, struct, sys
from pathlib import Path
PROFILE=Path(__file__).with_name("motion_source_profile.json")

def select(source,equipment,role):
    profile=json.loads(PROFILE.read_text())
    hold=lambda why: {"status":"HOLD","reason":why,"activation":False}
    source=Path(source)
    if not source.is_file():return hold("MISSING_SOURCE")
    if hashlib.sha256(source.read_bytes()).hexdigest()!=profile["source"]["sha256"]:return hold("SOURCE_HASH_MISMATCH")
    route=profile["equipment_routes"].get(equipment,{}).get(role)
    if route is None:return hold("UNMAPPED_EQUIPMENT_OR_ROLE")
    with source.open("rb") as f:
        hdr=f.read(20)
        if hdr[:4]!=b"glTF":return hold("INVALID_GLB")
        gltf=json.loads(f.read(struct.unpack_from("<I",hdr,12)[0]))
    target=[a for a in gltf["animations"] if a["name"]==route["source_clip"]]
    if len(target)!=1:return hold("SOURCE_CLIP_MISSING_OR_DUPLICATE")
    time={s["input"] for s in target[0]["samplers"]}
    if len(time)!=1:return hold("SOURCE_TIME_ACCESSOR_MISMATCH")
    accessor=gltf["accessors"][next(iter(time))]
    if accessor["count"]!=route["frames"] or abs(accessor["max"][0]-route["duration"])>1e-7:
        return hold("SOURCE_TIMING_MISMATCH")
    return {"status":route["status"],"source_clip":route["source_clip"],"source":profile["source"],"route":route,"activation":False}

if __name__=="__main__":
    print(json.dumps(select(*sys.argv[1:]),ensure_ascii=False,indent=2))
