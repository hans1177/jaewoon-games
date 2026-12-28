#!/usr/bin/env python3
"""Godot active ship semantic cloth preparation, exact source guard.
No mesh positions/indices/materials are replaced. A reviewed sail node only gains
NORMAL (area-weighted smooth cloth), TEXCOORD_0 and TEXCOORD_1 (boundary-distance motion weight + panel identity).
"""
import argparse, collections, hashlib, heapq, json, math, struct, time
from pathlib import Path
def sha(p): return hashlib.sha256(p).hexdigest()
def read_glb(b):
    magic,ver,total=struct.unpack_from("<III",b)
    assert magic==0x46546c67 and ver==2 and total==len(b)
    n,kind=struct.unpack_from("<II",b,12);assert kind==0x4e4f534a
    j=json.loads(b[20:20+n]);bn,bk=struct.unpack_from("<II",b,20+n);assert bk==0x004e4942
    raw=b[28+n:28+n+bn];assert j["buffers"][0]["byteLength"]==len(raw)
    return j,raw
def values(j,raw,i,fmt):
    a=j["accessors"][i];v=j["bufferViews"][a["bufferView"]]
    stride=struct.calcsize(fmt);assert v.get("byteStride",stride)==stride
    o=v.get("byteOffset",0)+a.get("byteOffset",0)
    return list(struct.iter_unpack(fmt,raw[o:o+a["count"]*stride]))
def build(source, output, node_name, exact_sha):
    started=time.perf_counter();b=source.read_bytes();assert sha(b)==exact_sha,"unknown input revision"
    j,raw=read_glb(b);blob=bytearray(raw)
    found=[x for x in j["nodes"] if x.get("name")==node_name]
    assert len(found)==1 and "mesh" in found[0]
    mesh=j["meshes"][found[0]["mesh"]];assert len(mesh["primitives"])==1
    p=mesh["primitives"][0];assert p.get("mode",4)==4
    attrs=p["attributes"];assert "TEXCOORD_0" not in attrs and "TEXCOORD_1" not in attrs and "NORMAL" not in attrs
    pos=values(j,raw,attrs["POSITION"],"<3f")
    fmt={5123:"<H",5125:"<I"}[j["accessors"][p["indices"]]["componentType"]]
    idx=[x[0] for x in values(j,raw,p["indices"],fmt)]
    assert len(pos)==len(set(pos)),"seamed/duplicate topology must be reviewed before adoption"
    graph=collections.defaultdict(dict);edges=collections.Counter()
    for k in range(0,len(idx),3):
        tri=idx[k:k+3];assert len(set(tri))==3
        for u,v in zip(tri,tri[1:]+tri[:1]):
            w=math.dist(pos[u],pos[v]);assert w>0
            graph[u][v]=w;graph[v][u]=w;edges[tuple(sorted((u,v)))]+=1
    assert max(edges.values())<=2 and len(graph)==len(pos), "non-manifold/unused vertices"
    bnd={i for e,n in edges.items() if n==1 for i in e}
    remaining=set(graph);groups=[]
    while remaining:
        first=min(remaining);remaining.remove(first);stack=[first];g={first}
        while stack:
            for v in graph[stack.pop()]:
                if v in remaining: remaining.remove(v);g.add(v);stack.append(v)
        groups.append(sorted(g))
    assert len(groups)>0 and bnd
    # Area-weighted smooth normals from original index winding, per connected cloth panel.
    accum=[[0.,0.,0.] for _ in pos]
    for k in range(0,len(idx),3):
        tri=idx[k:k+3];va,vb,vc=[pos[i] for i in tri]
        u=[vb[i]-va[i] for i in range(3)];v=[vc[i]-va[i] for i in range(3)]
        cross=(u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0])
        assert math.hypot(*cross)>1e-9,"degenerate cloth face"
        for i in tri:
            for a in range(3):accum[i][a]+=cross[a]
    norms=[]
    for n in accum:
        mag=math.hypot(*n);assert mag>1e-9,"undefined cloth normal"
        norms.append(tuple(x/mag for x in n))
    uv0=[None]*len(pos);uv2=[None]*len(pos);receipt=[]
    for comp,g in enumerate(groups):
        pins=sorted(set(g)&bnd);assert pins
        dist={u:0. for u in pins};heap=[(0.,u) for u in pins];heapq.heapify(heap)
        while heap:
            d,u=heapq.heappop(heap)
            if d!=dist[u]: continue
            for v,w in graph[u].items():
                nd=d+w
                if nd<dist.get(v,float("inf")):dist[v]=nd;heapq.heappush(heap,(nd,v))
        peak=max(dist.values());assert peak>0
        lo=[min(pos[u][a] for u in g) for a in [0,1]]
        hi=[max(pos[u][a] for u in g) for a in [0,1]]
        assert min(hi[a]-lo[a] for a in [0,1])>1e-5
        for u in g:
            uv0[u]=tuple((pos[u][a]-lo[a])/(hi[a]-lo[a]) for a in [0,1])
            w=min(1.,dist[u]/(peak*.86));w=w*w*(3.-2.*w)
            uv2[u]=(w,comp/max(1,len(groups)-1))
        receipt.append({"panel":comp,"vertices":len(g),"pinned_boundary":len(pins),"max_geodesic_distance":round(peak,5)})
    assert all(uv2[u][0]==0 for u in bnd) and all(0<=u[0]<=1 for u in uv2)
    def attrib(name,v,typ="VEC2"):
        dims=len(v[0])
        while len(blob)%4:blob.append(0)
        off=len(blob);data=b"".join(struct.pack("<"+"f"*dims,*x) for x in v);blob.extend(data)
        vi=len(j["bufferViews"]);j["bufferViews"].append({"buffer":0,"byteOffset":off,"byteLength":len(data),"target":34962})
        ai=len(j["accessors"]);j["accessors"].append({"bufferView":vi,"componentType":5126,"count":len(v),"type":typ,"min":[min(x[a] for x in v) for a in range(dims)],"max":[max(x[a] for x in v) for a in range(dims)]})
        attrs[name]=ai
    attrib("NORMAL",norms,"VEC3");attrib("TEXCOORD_0",uv0);attrib("TEXCOORD_1",uv2)
    assert bytes(blob[:len(raw)])==raw
    j["buffers"][0]["byteLength"]=len(blob);js=json.dumps(j,separators=(",",":")).encode();js+=b" "*(-len(js)%4)
    out=struct.pack("<III",0x46546c67,2,28+len(js)+len(blob))+struct.pack("<II",len(js),0x4e4f534a)+js+struct.pack("<II",len(blob),0x004e4942)+blob
    output.parent.mkdir(parents=True,exist_ok=True);output.write_bytes(out)
    print(json.dumps({"input_sha256":sha(b),"output_sha256":sha(out),"input_bytes":len(b),"output_bytes":len(out),"original_bin_bytes_preserved":len(raw),"target_node":node_name,"sail_triangles":len(idx)//3,"sail_vertices":len(pos),"edge_count":len(edges),"nonmanifold":0,"panels":receipt,"pinned_total":len(bnd),"smooth_normals":len(norms),"processing_seconds":round(time.perf_counter()-started,5)},indent=2))
if __name__=="__main__":
    ap=argparse.ArgumentParser();ap.add_argument("source",type=Path);ap.add_argument("output",type=Path);ap.add_argument("--node",required=True);ap.add_argument("--sha256",required=True);a=ap.parse_args();build(a.source,a.output,a.node,a.sha256)
