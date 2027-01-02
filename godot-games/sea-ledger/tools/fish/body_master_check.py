#!/usr/bin/env python3
"""Optional body-master topology report for our independently lofted fish GLBs.

The first material surface is the closed body. This report does not assess
printability of the full skinned fish: separate thin fins/eyes may intersect,
and their thickness/material/scale are not manufacturing-ready.
"""
import argparse, json, struct
from collections import Counter, defaultdict
from pathlib import Path
import numpy as np

def inspect(path):
    b=Path(path).read_bytes()
    magic,version,total=struct.unpack_from("<4sII",b)
    if magic!=b"glTF" or version!=2 or total!=len(b):raise ValueError("not a complete GLB 2")
    size,typ=struct.unpack_from("<I4s",b,12)
    if typ!=b"JSON":raise ValueError("missing JSON")
    doc=json.loads(b[20:20+size]);data=b[28+size:]
    def read(i):
        a=doc["accessors"][i];v=doc["bufferViews"][a["bufferView"]]
        dt={5126:"<f4",5123:"<u2",5125:"<u4"}[a["componentType"]]
        n={"SCALAR":1,"VEC3":3}[a["type"]]
        if v.get("byteStride",n*np.dtype(dt).itemsize)!=n*np.dtype(dt).itemsize:raise ValueError("interleaved source not supported")
        return np.frombuffer(data,dtype=dt,count=a["count"]*n,offset=v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,n)
    body=doc["meshes"][0]["primitives"][0]
    p=read(body["attributes"]["POSITION"]);t=read(body["indices"]).reshape(-1,3)
    # Exact GLTF UV seams duplicate a position; weld at submicrometre model tolerance.
    vertices,inv=np.unique(np.round(p,7),axis=0,return_inverse=True)
    t=inv[t]
    edge=Counter(tuple(sorted((int(a),int(b)))) for tri in t for a,b in zip(tri,np.roll(tri,-1)))
    directed=Counter((int(a),int(b)) for tri in t for a,b in zip(tri,np.roll(tri,-1)))
    adjacency=defaultdict(set)
    for a,b in edge:
        adjacency[a].add(b);adjacency[b].add(a)
    left=set(range(len(vertices)));components=0
    while left:
        components+=1
        stack=[left.pop()]
        while stack:
            for other in adjacency[stack.pop()]:
                if other in left:left.remove(other);stack.append(other)
    bad_edge=sum(count!=2 for count in edge.values())
    winding=sum(directed[(a,b)]!=directed[(b,a)] for a,b in edge)
    degenerate=int(sum(len(set(tri))<3 for tri in t))
    volume=float(np.sum(np.einsum("ij,ij->i",vertices[t[:,0]],np.cross(vertices[t[:,1]],vertices[t[:,2]])))/6)
    return {"file":str(path),"bodyWeldedVertices":len(vertices),"bodyTriangles":len(t),"bodyEdgeIncidenceFaults":bad_edge,"bodyWindingFaults":winding,"bodyWeldedDegenerateFaces":degenerate,"bodyConnectedComponents":components,"bodySignedVolume":volume,"closedOrientedBody":bad_edge==winding==degenerate==0 and components==1 and volume>0,"fullModelPrintability":"NOT_CHECKED_SEPARATE_THIN_SKINNED_FINS"}
if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("models",nargs="+",type=Path)
    a=p.parse_args()
    print(json.dumps([inspect(f) for f in a.models],indent=2))
