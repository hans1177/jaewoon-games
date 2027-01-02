#!/usr/bin/env python3
"""Lossless, opt-in meshoptimizer v1.3 postprocess for compatible review-only skinned GLBs.

No quantization, simplification, resampling, UV/color changes, registration, or publishing.
Only explicitly compatible same-parent, identity-transform, single-skin/material triangle meshes merge.
"""
import argparse, collections, copy, ctypes as C, hashlib, json, math, pathlib, struct

VERSION="1.3"; UPSTREAM_COMMIT="9e1f07b159d3cb777f1c67ed31fc11fd117986f4"
COMP={5120:("b",1),5121:("B",1),5122:("h",2),5123:("H",2),5125:("I",4),5126:("f",4)}
DIMS={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}
def require(ok,msg):
    if not ok: raise ValueError(msg)
def sha(x):return hashlib.sha256(x).hexdigest()
def glb(path):
    data=path.read_bytes(); require(len(data)>=20,"short GLB")
    magic,vers,total=struct.unpack_from("<4sII",data,0)
    require(magic==b"glTF" and vers==2 and total==len(data),"not a canonical GLB v2")
    n,t=struct.unpack_from("<I4s",data,12);require(t==b"JSON","missing JSON")
    doc=json.loads(data[20:20+n]);off=20+n
    ln,t=struct.unpack_from("<I4s",data,off);require(t==b"BIN\0" and off+8+ln==len(data),"not a single BIN GLB")
    raw=data[off+8:];require(len(doc.get("buffers",[]))==1 and "uri" not in doc["buffers"][0],"external/multiple buffers unsupported")
    require(not doc.get("extensionsUsed") and not doc.get("extensionsRequired") and not doc.get("extensions"),"extensions unsupported in lossless lane")
    return doc,raw,data
def accessor_data(doc,raw,i):
    a=doc["accessors"][i];require("sparse" not in a and "bufferView" in a and "extensions" not in a,"sparse/unbacked accessor")
    v=doc["bufferViews"][a["bufferView"]];require(v.get("buffer",0)==0 and "extensions" not in v,"unsupported buffer view")
    fmt,size=COMP[a["componentType"]];n=DIMS[a["type"]];width=size*n
    stride=v.get("byteStride",width);require(stride>=width,"invalid stride")
    off=v.get("byteOffset",0)+a.get("byteOffset",0);count=a["count"]
    end=off+max(0,count-1)*stride+width
    require(count>0 and end<=v.get("byteOffset",0)+v["byteLength"] and end<=len(raw),"accessor outside view")
    if stride==width:return raw[off:off+count*width],width
    return b"".join(raw[off+k*stride:off+k*stride+width] for k in range(count)),width
def metadata(a):return (a["componentType"],a["type"],a.get("normalized",False))
def lib(path):
    so=C.CDLL(str(path.resolve()));U=C.POINTER(C.c_uint);V=C.c_void_p;S=C.c_size_t
    for name,args,ret in [
        ("meshopt_generateVertexRemap",[U,U,S,V,S,S],S),
        ("meshopt_remapVertexBuffer",[V,V,S,S,U],None),
        ("meshopt_remapIndexBuffer",[U,U,S,U],None),
        ("meshopt_optimizeVertexCache",[U,U,S,S],None),
        ("meshopt_optimizeVertexFetchRemap",[U,U,S,S],S),
    ]:
        f=getattr(so,name);f.argtypes=args;f.restype=ret
    return so
def canonical_triangles(records,indices):
    # Exact bytes vertex identity incl skin joint indices/weights and UV. Oriented cyclic rotations only.
    h=[hashlib.sha256(r).digest() for r in records];keys=[]
    for i in range(0,len(indices),3):
        a,b,c=[h[k] for k in indices[i:i+3]]
        keys.append(min((a,b,c),(b,c,a),(c,a,b)))
    return collections.Counter(keys)
def cache_misses(groups,size):
    # Software LRU proxy only (not GPU timing/FPS); reset for each primitive.
    misses=0
    for group in groups:
        c=collections.OrderedDict()
        for i in group:
            if i in c:c.move_to_end(i)
            else:
                misses+=1;c[i]=1
                if len(c)>size:c.popitem(last=False)
    return misses
def verified_library(library,receipt_path):
    pinfile=pathlib.Path(__file__).with_name("upstream_pin.json");pin=json.loads(pinfile.read_text());receipt=json.loads(receipt_path.read_text())
    require(pin["commit"]==UPSTREAM_COMMIT and pin["tag"]=="v"+VERSION,"unexpected upstream pin")
    require(receipt.get("commit")==pin["commit"] and receipt.get("tag")==pin["tag"] and receipt.get("source_git_blobs")==pin["source_git_blobs"],"library build receipt does not match pinned MIT source")
    actual=sha(library.read_bytes());require(receipt.get("library_sha256")==actual,"library binary differs from build receipt")
    return actual,sha(pinfile.read_bytes())
def optimize(inp,out,library,report,build_receipt):
    library_sha,pin_sha=verified_library(library,build_receipt)
    j,bin0,orig=glb(inp);require(inp.resolve()!=out.resolve() and not out.exists(),"choose a new output path")
    require(len(j.get("meshes",[]))>0 and len(j.get("skins",[]))==1,"one skin required")
    nodes=j["nodes"];mids=[i for i,n in enumerate(nodes) if "mesh" in n]
    require(len(mids)==len(j["meshes"]) and sorted(nodes[i]["mesh"] for i in mids)==list(range(len(mids))),"each mesh must be instantiated exactly once")
    require(all(nodes[i].get("skin")==0 and set(nodes[i])<={"name","mesh","skin"} for i in mids),"mesh nodes must have no transforms, children, animation or other properties")
    parents={i:[] for i in mids}
    for k,n in enumerate(nodes):
        for c in n.get("children",[]):
            if c in parents:parents[c].append(k)
    require(all(len(x)==1 for x in parents.values()) and len({x[0] for x in parents.values()})==1,"mesh nodes must share one parent")
    targets={c["target"]["node"] for a in j.get("animations",[]) for c in a["channels"]}
    require(not (targets&set(mids)),"animated mesh node cannot be merged")
    joint_ids=j["skins"][0]["joints"];require(not (set(joint_ids)&set(mids)),"skin joint mesh node cannot merge")
    # Attribute structure and material must be exactly equal across primitives.
    records=[];groups=[];geo_acc=set();spec=None;material=None
    for node in mids:
        mesh=j["meshes"][nodes[node]["mesh"]];require("weights" not in mesh and len(mesh["primitives"])==1,"multiple primitives/morph weights unsupported")
        p=mesh["primitives"][0];require(p.get("mode",4)==4 and "indices" in p and "targets" not in p and "extensions" not in p,"indexed triangles only")
        attrs=p["attributes"];keys=sorted(attrs);require(set(attrs)=={"POSITION","NORMAL","TEXCOORD_0","JOINTS_0","WEIGHTS_0"},"unsupported vertex attribute set")
        temp=[];n=j["accessors"][attrs["POSITION"]]["count"];parts=[]
        for k in keys:
            a=j["accessors"][attrs[k]];data,width=accessor_data(j,bin0,attrs[k])
            require(a["count"]==n,"unequal attribute counts");parts.append((data,width));temp.append((k,metadata(a),width))
            geo_acc.add(attrs[k])
        if spec is None:spec=temp;material=p.get("material")
        require(spec==temp and material==p.get("material"),"incompatible attribute formats/material")
        expected={"POSITION":(5126,"VEC3",False),"NORMAL":(5126,"VEC3",False),"TEXCOORD_0":(5126,"VEC2",False),"WEIGHTS_0":(5126,"VEC4",False)}
        require(all(metadata(j["accessors"][attrs[k]])==v for k,v in expected.items()),"non-float standard attributes unsupported")
        require(metadata(j["accessors"][attrs["JOINTS_0"]]) in [(5121,"VEC4",False),(5123,"VEC4",False)],"unsupported joint index encoding")
        require(material is not None and j["materials"][material].get("alphaMode","OPAQUE")=="OPAQUE","transparent or absent material cannot reorder triangles safely")
        aidx=j["accessors"][p["indices"]];require(aidx["type"]=="SCALAR" and aidx["componentType"] in [5121,5123,5125],"invalid triangle index format")
        idxdata,_=accessor_data(j,bin0,p["indices"]);fmt=COMP[aidx["componentType"]][0];idx=[t[0] for t in struct.iter_unpack("<"+fmt,idxdata)]
        require(len(idx)%3==0 and max(idx)<n and min(idx)>=0,"invalid indices")
        geo_acc.add(p["indices"]);start=len(records);groups.append([k+start for k in idx])
        records.extend(b"".join(data[i*width:(i+1)*width] for data,width in parts) for i in range(n))
    indices=[i for gg in groups for i in gg];stride=sum(s[2] for s in spec);require(0<stride<=256,"meshopt vertex record stride unsupported")
    before=canonical_triangles(records,indices);n0=len(records);ni=len(indices)
    u32=lambda v:(C.c_uint*len(v))(*v)
    so=lib(library);raw=C.create_string_buffer(b"".join(records));oldi=u32(indices)
    remap=(C.c_uint*n0)()
    unique=so.meshopt_generateVertexRemap(remap,oldi,ni,raw,n0,stride)
    require(0<unique<=n0,"meshopt remap count invalid")
    dedup=C.create_string_buffer(unique*stride);dedupidx=(C.c_uint*ni)()
    so.meshopt_remapVertexBuffer(dedup,raw,n0,stride,remap);so.meshopt_remapIndexBuffer(dedupidx,oldi,ni,remap)
    cacheidx=(C.c_uint*ni)();so.meshopt_optimizeVertexCache(cacheidx,dedupidx,ni,unique)
    fetchremap=(C.c_uint*unique)();final_count=so.meshopt_optimizeVertexFetchRemap(fetchremap,cacheidx,ni,unique)
    require(final_count==unique,"unexpected unused vertices after dedup")
    final=C.create_string_buffer(final_count*stride);finidx=(C.c_uint*ni)()
    so.meshopt_remapVertexBuffer(final,dedup,unique,stride,fetchremap);so.meshopt_remapIndexBuffer(finidx,cacheidx,ni,fetchremap)
    rr=final.raw;finalrecords=[rr[k*stride:(k+1)*stride] for k in range(final_count)];ii=list(finidx)
    require(before==canonical_triangles(finalrecords,ii),"oriented triangle attribute bytes changed")
    # Retain animation and skin payloads, embedded source texture, and node IDs exactly.
    nongeo=[i for i in range(len(j["accessors"])) if i not in geo_acc];amap={old:new for new,old in enumerate(nongeo)}
    keepviews={j["accessors"][i]["bufferView"] for i in nongeo}
    for im in j.get("images",[]):
        require("bufferView" in im and "uri" not in im,"external image unsupported");keepviews.add(im["bufferView"])
    # No unclassified accessor consumers, extensions or bufferViews allowed.
    declared={a["bufferView"] for a in j["accessors"]}|{im["bufferView"] for im in j.get("images",[])}
    require(declared==set(range(len(j["bufferViews"]))),"unclassified buffer view")
    B=bytearray();views=[]
    def newview(data,meta=None,target=None):
        while len(B)%4:B.append(0)
        idx=len(views);m=copy.deepcopy(meta or {});m.update({"buffer":0,"byteOffset":len(B),"byteLength":len(data)})
        if target is not None:m["target"]=target
        views.append(m);B.extend(data);return idx
    vmap={}
    for i in sorted(keepviews):
        v=j["bufferViews"][i];o=v.get("byteOffset",0);vmap[i]=newview(bin0[o:o+v["byteLength"]],v)
    newacc=[]
    for i in nongeo:
        a=copy.deepcopy(j["accessors"][i]);a["bufferView"]=vmap[a["bufferView"]];newacc.append(a)
    attrs={};offset=0
    for k,(ctype,kind,normalized),width in spec:
        data=b"".join(r[offset:offset+width] for r in finalrecords);offset+=width
        vi=newview(data,target=34962);a={"bufferView":vi,"componentType":ctype,"count":final_count,"type":kind}
        if normalized:a["normalized"]=True
        if k=="POSITION":
            xyz=list(struct.iter_unpack("<fff",data));require(all(math.isfinite(x) for p in xyz for x in p),"nonfinite position")
            a["min"]=[min(p[i] for p in xyz) for i in range(3)];a["max"]=[max(p[i] for p in xyz) for i in range(3)]
        attrs[k]=len(newacc);newacc.append(a)
    ctype=5123 if final_count<=65535 else 5125;fmt=COMP[ctype][0]
    idata=struct.pack("<"+fmt*ni,*ii);ia=len(newacc);newacc.append({"bufferView":newview(idata,target=34963),"componentType":ctype,"count":ni,"type":"SCALAR"})
    J=copy.deepcopy(j);J["bufferViews"]=views;J["accessors"]=newacc;J["meshes"]=[{"name":"meshoptimizer exact single-skin review batch","primitives":[{"attributes":attrs,"indices":ia,"material":material,"mode":4}]}]
    J["nodes"][mids[0]]["mesh"]=0
    for i in mids[1:]:J["nodes"][i].pop("mesh");J["nodes"][i].pop("skin")
    for a in J.get("animations",[]):
        for samp in a["samplers"]:samp["input"]=amap[samp["input"]];samp["output"]=amap[samp["output"]]
    for skin in J["skins"]:
        if "inverseBindMatrices" in skin:skin["inverseBindMatrices"]=amap[skin["inverseBindMatrices"]]
    for im in J.get("images",[]):im["bufferView"]=vmap[im["bufferView"]]
    J["buffers"][0]["byteLength"]=len(B)
    for i in nongeo:
        require(accessor_data(j,bin0,i)[0]==accessor_data(J,B,amap[i])[0],"non-geometry accessor bytes changed")
    for im0,im1 in zip(j.get("images",[]),J.get("images",[])):
        v0=j["bufferViews"][im0["bufferView"]];v1=J["bufferViews"][im1["bufferView"]]
        require(bin0[v0.get("byteOffset",0):v0.get("byteOffset",0)+v0["byteLength"]]==B[v1["byteOffset"]:v1["byteOffset"]+v1["byteLength"]],"embedded image changed")
    require([n.get("name") for n in J["nodes"]]==[n.get("name") for n in nodes],"node/bone names changed")
    require(J["skins"][0]["joints"]==j["skins"][0]["joints"],"skin joint ordering changed")
    # Canonical GLB output, no new compression extensions, no quantization.
    js=json.dumps(J,separators=(",",":"),ensure_ascii=False).encode();js+=b" "*((-len(js))%4);B+=b"\0"*((-len(B))%4)
    output=struct.pack("<4sII",b"glTF",2,12+8+len(js)+8+len(B))+struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(B),b"BIN\0")+B
    rep={"status":"REVIEW_ONLY_NO_REGISTRATION","library_version":VERSION,"upstream_commit":UPSTREAM_COMMIT,"adapter_sha256":sha(pathlib.Path(__file__).read_bytes()),"library_sha256":library_sha,"source_pin_manifest_sha256":pin_sha,"license":"MIT","input_sha256":sha(orig),"output_sha256":sha(output),"before":{"bytes":len(orig),"mesh_primitives":len(groups),"vertices":n0,"triangles":ni//3,"lru16_misses":cache_misses(groups,16),"lru32_misses":cache_misses(groups,32)},"after":{"bytes":len(output),"mesh_primitives":1,"vertices":final_count,"triangles":ni//3,"lru16_misses":cache_misses([ii],16),"lru32_misses":cache_misses([ii],32)},"equivalence":{"oriented_triangle_full_attribute_bytes":"EXACT","animation_and_skin_accessor_bytes":"EXACT","embedded_images":"EXACT","node_names_and_joint_order":"EXACT"},"note":"Software LRU proxy only; not measured mobile GPU/FPS or visual approval."}
    out.write_bytes(output);report.write_text(json.dumps(rep,indent=2)+"\n");print(json.dumps(rep,indent=2))
if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("input",type=pathlib.Path);p.add_argument("output",type=pathlib.Path);p.add_argument("--library",type=pathlib.Path,required=True);p.add_argument("--report",type=pathlib.Path,required=True);p.add_argument("--build-receipt",type=pathlib.Path)
    a=p.parse_args();require(a.report.resolve()!=a.input.resolve() and a.report.resolve()!=a.output.resolve() and not a.report.exists(),"report must be separate new file")
    optimize(a.input,a.output,a.library,a.report,a.build_receipt or a.library.with_name(a.library.name+".build.json"))
