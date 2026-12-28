#!/usr/bin/env python3
"""Own Godot active ship cloth route; append attributes only to explicitly reviewed cloth surfaces."""
import argparse,collections,hashlib,heapq,json,math,struct,time
from pathlib import Path
def digest(b):return hashlib.sha256(b).hexdigest()
def glb_read(b):
    magic,version,total=struct.unpack_from("<III",b);assert magic==0x46546c67 and version==2 and total==len(b)
    n,k=struct.unpack_from("<II",b,12);assert k==0x4e4f534a
    j=json.loads(b[20:20+n]);bn,bk=struct.unpack_from("<II",b,20+n);assert bk==0x004e4942
    raw=b[28+n:28+n+bn];assert len(raw)==j["buffers"][0]["byteLength"]
    return j,raw
def vals(j,raw,i,fmt):
    a=j["accessors"][i];v=j["bufferViews"][a["bufferView"]];stride=struct.calcsize(fmt)
    assert v.get("byteStride",stride)==stride and not a.get("sparse")
    o=v.get("byteOffset",0)+a.get("byteOffset",0)
    return list(struct.iter_unpack(fmt,raw[o:o+a["count"]*stride]))
def cross(u,v):return (u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0])
def dot(u,v):return sum(a*b for a,b in zip(u,v))
def unit(v):
    mag=math.hypot(*v);assert mag>1e-9,"undefined direction"
    return tuple(x/mag for x in v)
def attrib(j,blob,attrs,name,v,typ):
    dims=len(v[0])
    while len(blob)%4:blob.append(0)
    off=len(blob);data=b"".join(struct.pack("<"+"f"*dims,*x) for x in v);blob.extend(data)
    vi=len(j["bufferViews"]);j["bufferViews"].append({"buffer":0,"byteOffset":off,"byteLength":len(data),"target":34962})
    ai=len(j["accessors"]);j["accessors"].append({"bufferView":vi,"componentType":5126,"count":len(v),"type":typ,"min":[min(x[a] for x in v) for a in range(dims)],"max":[max(x[a] for x in v) for a in range(dims)]})
    attrs[name]=ai
def prepare(j,raw,blob,node_name,material):
    hits=[n for n in j["nodes"] if n.get("name")==node_name and "mesh" in n];assert len(hits)==1
    mesh=j["meshes"][hits[0]["mesh"]];assert len(mesh["primitives"])==1
    p=mesh["primitives"][0];assert p.get("mode",4)==4 and j["materials"][p["material"]]["name"]==material
    attrs=p["attributes"];assert not any(x in attrs for x in ["NORMAL","TEXCOORD_0","TEXCOORD_1"])
    pos=vals(j,raw,attrs["POSITION"],"<3f");assert len(pos)==len(set(pos)),"duplicate positions require reviewed weld recipe"
    fmt={5123:"<H",5125:"<I"}[j["accessors"][p["indices"]]["componentType"]]
    idx=[x[0] for x in vals(j,raw,p["indices"],fmt)];assert len(idx)%3==0
    graph=collections.defaultdict(dict);edges=collections.Counter();face=[];norms=[[0.,0.,0.] for _ in pos]
    for k in range(0,len(idx),3):
        tri=idx[k:k+3];assert len(set(tri))==3
        va,vb,vc=[pos[i] for i in tri];u=[vb[i]-va[i] for i in range(3)];v=[vc[i]-va[i] for i in range(3)]
        norm=cross(u,v);assert math.hypot(*norm)>1e-9,"degenerate cloth face"
        face.append((tri[0],norm))
        for i in tri:
            for a in range(3):norms[i][a]+=norm[a]
        for u,v in zip(tri,tri[1:]+tri[:1]):
            w=math.dist(pos[u],pos[v]);assert w>0
            graph[u][v]=w;graph[v][u]=w;edges[tuple(sorted((u,v)))]+=1
    assert max(edges.values())<=2 and len(graph)==len(pos),"nonmanifold/unused vertex"
    pins={i for e,n in edges.items() if n==1 for i in e};remain=set(graph);panels=[]
    while remain:
        q=min(remain);remain.remove(q);stack=[q];g={q}
        while stack:
            for v in graph[stack.pop()]:
                if v in remain:remain.remove(v);g.add(v);stack.append(v)
        panels.append(sorted(g))
    assert 0<len(panels)<=8 and pins
    uv0=[None]*len(pos);uv2=[None]*len(pos);report=[]
    for comp,g in enumerate(panels):
        members=set(g);boundary=sorted(members&pins);assert boundary
        signed=[sum(n[a] for i,n in face if i in members) for a in range(3)]
        axis=unit(signed);assert sum(dot(n,axis) for i,n in face if i in members)>0
        # Project stable up into the actual mean panel plane, not assumed global XY.
        up=unit((0.-axis[0]*axis[1],1.-axis[1]*axis[1],0.-axis[2]*axis[1]))
        side=unit(cross(up,axis));proj={u:(dot(pos[u],side),dot(pos[u],up)) for u in g}
        lo=[min(proj[u][a] for u in g) for a in [0,1]];hi=[max(proj[u][a] for u in g) for a in [0,1]]
        assert min(hi[a]-lo[a] for a in [0,1])>1e-5
        dist={u:0. for u in boundary};heap=[(0.,u) for u in boundary];heapq.heapify(heap)
        while heap:
            d,u=heapq.heappop(heap)
            if d!=dist[u]:continue
            for v,w in graph[u].items():
                nd=d+w
                if nd<dist.get(v,float("inf")):dist[v]=nd;heapq.heappush(heap,(nd,v))
        peak=max(dist.values());assert peak>0
        for u in g:
            uv0[u]=tuple((proj[u][a]-lo[a])/(hi[a]-lo[a]) for a in [0,1])
            w=min(1.,dist[u]/(peak*.86));uv2[u]=(w*w*(3.-2.*w),comp/max(1,len(panels)-1))
        report.append({"panel":comp,"vertices":len(g),"pinned_boundary":len(boundary),"axis":list(axis),"max_geodesic_distance":round(peak,5)})
    assert all(uv2[i][0]==0 for i in pins)
    attrib(j,blob,attrs,"NORMAL",[unit(n) for n in norms],"VEC3")
    attrib(j,blob,attrs,"TEXCOORD_0",uv0,"VEC2");attrib(j,blob,attrs,"TEXCOORD_1",uv2,"VEC2")
    return {"node":node_name,"material":material,"vertices":len(pos),"triangles":len(idx)//3,"pinned":len(pins),"panels":report}
def run(source,output,expected,cloth):
    start=time.perf_counter();b=source.read_bytes();assert digest(b)==expected,"unknown source revision"
    j,raw=glb_read(b);blob=bytearray(raw);rows=[]
    for node,material in cloth:rows.append(prepare(j,raw,blob,node,material))
    assert bytes(blob[:len(raw)])==raw
    j["buffers"][0]["byteLength"]=len(blob);js=json.dumps(j,separators=(",",":")).encode();js+=b" "*(-len(js)%4)
    out=struct.pack("<III",0x46546c67,2,28+len(js)+len(blob))+struct.pack("<II",len(js),0x4e4f534a)+js+struct.pack("<II",len(blob),0x004e4942)+blob
    output.parent.mkdir(parents=True,exist_ok=True);output.write_bytes(out)
    report={"input_sha256":expected,"output_sha256":digest(out),"input_bytes":len(b),"output_bytes":len(out),"original_bin_bytes_preserved":len(raw),"cloth":rows,"processing_seconds":round(time.perf_counter()-start,5)}
    print(json.dumps(report,indent=2))
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("source",type=Path);p.add_argument("output",type=Path);p.add_argument("--sha256",required=True);p.add_argument("--cloth",action="append",nargs=2,metavar=("NODE","MATERIAL"),required=True);a=p.parse_args();run(a.source,a.output,a.sha256,a.cloth)
