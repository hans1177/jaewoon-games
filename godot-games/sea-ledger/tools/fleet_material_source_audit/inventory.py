"""Read private scratch copies of 18 exact source GLBs. No writes to input assets."""
from pathlib import Path
import json,hashlib,struct
summary=json.loads(Path("fleet_summary.json").read_text())
out={}
for n,record in summary["models"].items():
 p=Path("fleet")/(n+".glb");b=p.read_bytes()
 assert hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()==record["git_blob"], n
 size=struct.unpack_from("<I",b,12)[0];d=json.loads(b[20:20+size]);active=set();stack=d["scenes"][d.get("scene",0)]["nodes"][:]
 while stack:
  i=stack.pop()
  if i in active:continue
  active.add(i);stack.extend(d["nodes"][i].get("children",[]))
 prim=[]
 for i in active:
  nd=d["nodes"][i]
  if "mesh" not in nd:continue
  for j,m in enumerate(d["meshes"][nd["mesh"]]["primitives"]):
   material=d["materials"][m["material"]];pbr=material.get("pbrMetallicRoughness",{});attrs=m["attributes"]
   prim.append({"node":nd.get("name"),"primitive":j,"material":material.get("name"),"color":pbr.get("baseColorFactor",[1,1,1,1]),"roughness":pbr.get("roughnessFactor",1),"base_texture":"baseColorTexture" in pbr,"normal_texture":"normalTexture" in material,"mr_texture":"metallicRoughnessTexture" in pbr,"uv":"TEXCOORD_0" in attrs,"normal":"NORMAL" in attrs})
 counts=[len(prim)]+[sum(x[k] for x in prim) for k in summary["counts"][1:]]
 assert counts==record["counts"],(n,counts)
 out[n]={"git_blob":record["git_blob"],"sha256":hashlib.sha256(b).hexdigest(),"counts":counts,"primitives":prim}
Path("fleet_material_audit.json").write_text(json.dumps(out,indent=2)+"\n")
print("EXACT models",len(out),"counts",summary["total"])
