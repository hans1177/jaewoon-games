#!/usr/bin/env python3
"""Sea Ledger original dog neck/chest fit. Keeps all joints, clips, UVs and texture maps.
Applied to the own generated dog GLB, never to external geometry.
"""
import argparse, json, struct
from pathlib import Path
import numpy as np

REV = "throat-skin-v2"
def smooth(a, b, x):
    u = np.clip((x-a)/(b-a), 0., 1.)
    return u*u*(3.-2.*u)

def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-10)

def repair(source, destination):
    source, destination = Path(source), Path(destination)
    data = source.read_bytes()
    magic, version, total = struct.unpack_from("<III", data)
    size, kind = struct.unpack_from("<II", data, 12)
    assert (magic,version,total,kind)==(0x46546c67,2,len(data),0x4e4f534a)
    doc = json.loads(data[20:20+size])
    n, typ = struct.unpack_from("<II", data, 20+size)
    assert typ==0x004e4942
    buf=bytearray(data[28+size:28+size+n])
    assert doc["asset"]["generator"]=="sea-ledger beast.py"
    assert doc["nodes"][0]["name"]=="dog"
    if doc["asset"].get("extras",{}).get("sea_ledger_neck_revision")==REV:
        if source != destination: destination.write_bytes(data)
        return {"already_corrected":True}
    mesh=next(m for m in doc["meshes"] if m["name"]=="body")["primitives"][0]
    dt={5121:"u1",5123:"<u2",5125:"<u4",5126:"<f4"}
    widths={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}
    def array(ix):
        a=doc["accessors"][ix];v=doc["bufferViews"][a["bufferView"]]
        assert not v.get("byteStride") and not a.get("sparse")
        return np.frombuffer(buf,dtype=dt[a["componentType"]],count=a["count"]*widths[a["type"]],offset=v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,widths[a["type"]])
    at=mesh["attributes"]
    p=array(at["POSITION"]);norm=array(at["NORMAL"]);tangent=array(at["TANGENT"]);jo=array(at["JOINTS_0"]);w=array(at["WEIGHTS_0"])
    triangles=array(mesh["indices"]).reshape(-1,3)
    names=[doc["nodes"][i]["name"] for i in doc["skins"][0]["joints"]]
    ids={v:i for i,v in enumerate(names)}
    W=np.zeros((len(p),len(names)),np.float64)
    for i in range(4): W[np.arange(len(p)),jo[:,i]] += w[:,i]
    oldp=p.copy(); oldW=W.copy()
    x,y,z=oldp.T.astype(np.float64)
    # Chest apron wrongly followed the head (0.73–0.95 head weights at y=0.33–0.47).
    # The anatomical head starts around y=.60; transition to the neck naturally by y=.57.
    mask=smooth(.15,.23,z)*(1.-smooth(.40,.44,z))*smooth(.26,.32,y)*(1.-smooth(.52,.60,y))
    head=ids["head"];ch=ids["chest"];neck1=ids["neck1"];neck2=ids["neck2"]
    take=W[:,head]*mask*.98
    W[:,head]-=take
    neck_share=smooth(.40,.52,y)
    upper_share=smooth(.51,.59,y)
    W[:,ch]+=take*(1.-neck_share)
    W[:,neck1]+=take*neck_share*(1.-upper_share)
    W[:,neck2]+=take*neck_share*upper_share
    # Remove the protruding lower central flap, not the shoulder/legs or face.
    # A continuous front throat contour rises into the jaw, without changing bone lengths.
    local=smooth(.30,.34,y)*(1.-smooth(.51,.59,y))*smooth(.25,.32,z)*(1.-smooth(.40,.44,z))*(1.-smooth(.045,.105,np.abs(x)))
    local*=smooth(.15,.65,oldW[:,head])
    cap=.266+.46*(y-.32)
    dz=np.maximum(0,z-cap)*local*.78
    # Shoulder/chest junction has a second front-facing bulge: taper the upper
    # chest side into the throat, without shrinking the lower weight-bearing legs.
    shoulder=smooth(.34,.40,y)*(1.-smooth(.46,.53,y))*smooth(.22,.29,z)*(1.-smooth(.36,.40,z))*smooth(.035,.07,np.abs(x))
    shoulder*=smooth(.08,.35,oldW[:,ch]+oldW[:,head])
    dz+=np.maximum(0,z-(.270+.40*(y-.34)))*shoulder*.58
    p[:,2]=z-dz
    p[:,1]=y+dz*.10
    p[:,0]=x*(1.-.10*shoulder)
    # Compute area-weighted normals where the contour changed and gently blend at boundary.
    # Preserve original normals outside the local edit and preserve original comb-vector tangent.
    changed=np.linalg.norm(p-oldp,axis=1)
    tri=p[triangles]
    fn=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])
    new=np.zeros_like(p,dtype=np.float64)
    for k in range(3): np.add.at(new,triangles[:,k],fn)
    new=unit(new)
    direction=np.sum(new*norm,axis=1)
    new=np.where((direction<0)[:,None],-new,new)
    blend=smooth(.00005,.008,changed)
    norm[:]=unit(norm*(1.-blend[:,None])+new*blend[:,None])
    # Only changed rows: retain untouched vertex weights and their original ordering exactly.
    wr=np.flatnonzero(take>1.e-7)
    top=np.argsort(-W[wr],axis=1,kind="stable")[:,:4]
    weight=np.take_along_axis(W[wr],top,axis=1)
    weight/=weight.sum(axis=1,keepdims=True)
    jo[wr]=np.where(weight>0,top,0).astype(jo.dtype)
    w[wr]=weight.astype(w.dtype)
    doc["accessors"][at["POSITION"]]["min"]=p.min(0).tolist()
    doc["accessors"][at["POSITION"]]["max"]=p.max(0).tolist()
    doc["asset"].setdefault("extras",{})["sea_ledger_neck_revision"]=REV
    blob=json.dumps(doc,separators=(",",":")).encode()
    blob+=b" "*(-len(blob)%4)
    result=struct.pack("<III",magic,version,28+len(blob)+len(buf))+struct.pack("<II",len(blob),kind)+blob+struct.pack("<II",len(buf),typ)+buf
    destination.write_bytes(result)
    wrong=(y<.47)&(oldW[:,head]>.65)&(z>.25)
    after_head=(w*(jo==head)).sum(1)
    return {"vertices":len(p),"weight_vertices":len(wr),"shape_vertices":int((changed>1.e-6).sum()),"max_mm":round(float(changed.max()*1000),2),"bad_head_vertices_before":int(wrong.sum()),"bad_head_vertices_after":int((wrong&(after_head>.65)).sum()),"max_head_before":round(float(oldW[wrong,head].max(initial=0)),4),"max_head_after":round(float(after_head[wrong].max(initial=0)),4),"clips":len(doc["animations"]),"weights_error":float(np.max(abs(w.sum(1)-1)))}

if __name__=="__main__":
    cli=argparse.ArgumentParser()
    cli.add_argument("source")
    cli.add_argument("destination")
    args=cli.parse_args()
    print(json.dumps(repair(args.source,args.destination),indent=2))
