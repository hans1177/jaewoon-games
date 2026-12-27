"""Local review only; additive genuine COLOR_0 motion mask on hash-locked Dhow.
Adapted existing #22302 contract; exact point-to-rig-triangle protection.
No original mesh, index, transform, or BIN-prefix bytes changed.
"""
import hashlib, json, struct, sys
from pathlib import Path
import numpy as np
from collections import Counter, defaultdict
SOURCE_SHA256 = "871744c3415f4ce3c9f73bcb399fc190ed1b47823a71c3a35a28d2b7cd72f802"
SOURCE_GIT = "a9793024397c2c83da1dce5915a47131e460b6de"

def triangle_dist(q, tri):
    a,b,c = tri
    ab,ac=b-a,c-a
    n=np.cross(ab,ac); denom=float(n@n)
    def segment(a,b):
        e=b-a; t=np.clip(((q-a)@e)/max(float(e@e),1e-20),0,1)
        return np.linalg.norm(q-a-t[:,None]*e,axis=1)
    out=np.minimum.reduce([segment(a,b),segment(b,c),segment(c,a)])
    if denom<1e-20:return out
    s=((q-a)@n)/denom; proj=q-s[:,None]*n-a
    d00=ab@ab;d01=ab@ac;d11=ac@ac;d20=proj@ab;d21=proj@ac
    u=(d11*d20-d01*d21)/denom;v=(d00*d21-d01*d20)/denom
    inside=(u>=0)&(v>=0)&(u+v<=1)
    out[inside]=abs(s[inside])*np.sqrt(denom)
    return out
def prepare(src_path, out_path):
    source=Path(src_path).read_bytes()
    assert hashlib.sha256(source).hexdigest()==SOURCE_SHA256
    assert hashlib.sha1(b"blob "+str(len(source)).encode()+b"\0"+source).hexdigest()==SOURCE_GIT
    n=struct.unpack_from("<I",source,12)[0];doc=json.loads(source[20:20+n]);raw=bytearray(source[28+n:])
    def arr(i):
        a=doc["accessors"][i];v=doc["bufferViews"][a["bufferView"]]
        return np.frombuffer(bytes(raw),dtype={5126:"<f4",5123:"<u2",5125:"<u4"}[a["componentType"]],count=a["count"]*{"VEC3":3,"SCALAR":1}[a["type"]],offset=v.get("byteOffset",0)+a.get("byteOffset",0))
    node=doc["nodes"][30];assert node=={"name":"dhow_sails_sail","mesh":29}
    p=doc["meshes"][29]["primitives"][0]
    assert doc["materials"][p["material"]]["name"]=="sail" and set(p["attributes"])=={"POSITION"}
    xyz=arr(p["attributes"]["POSITION"]).reshape(-1,3);idx=arr(p["indices"]).reshape(-1,3)
    assert len(xyz)==420 and len(idx)==722
    edges=Counter(tuple(sorted([int(i),int(k)])) for t in idx for i,k in zip(t,np.roll(t,-1)))
    adj=defaultdict(set)
    for i,k in edges: adj[i].add(k);adj[k].add(i)
    components=[];seen=set()
    for i in range(len(xyz)):
        if i in seen:continue
        q=[i];cc=set()
        while q:
            z=q.pop()
            if z in cc:continue
            cc.add(z);q.extend(adj[z]-cc)
        seen|=cc;components.append(np.array(sorted(cc)))
    assert len(components)==2 and all(len(c)==210 for c in components)
    rig=[]
    for i in [28,30,31,32]:  # exact masts, yards, ropes, rigging shade; flag excluded
        m=doc["meshes"][i]
        assert any(s in m["name"] for s in ("_masts_","_rigging_"))
        mp=m["primitives"][0]
        rig.extend(arr(mp["attributes"]["POSITION"]).reshape(-1,3)[arr(mp["indices"]).reshape(-1,3)])
    mask=np.zeros((len(xyz),4),np.float32);report=[]
    for j,c in enumerate(components):
        q=xyz[c].astype(np.float64)
        boundary=np.array(sorted({i for e,count in edges.items() if count==1 and e[0] in set(c) for i in e}))
        assert len(boundary)==57
        # Exact source topology perimeter, nearest true boundary vertex.
        distance=np.linalg.norm(q[:,None,:]-xyz[boundary][None,:,:],axis=2).min(1)
        t=np.clip(distance/(np.ptp(q,axis=0).max()*0.15),0,1);t=t*t*(3-2*t)
        # Protect all source rig triangles, using nearest interior projection/edge.
        rigdist=np.minimum.reduce([triangle_dist(q,tr.astype(float)) for tr in rig])
        r=np.clip((rigdist-.16)/.65,0,1);t*=r*r*(3-2*r)
        t[np.isin(c,boundary)]=0
        _,_,vh=np.linalg.svd(q[:,[0,2]]-q[:,[0,2]].mean(0),full_matrices=False)
        norm=vh[-1];norm*=1 if norm[np.argmax(abs(norm))]>=0 else -1
        mask[c,0]=t;mask[c,1:3]=norm*.5+.5;mask[c,3]=(j*.61803398875)%1
        assert np.max(mask[boundary,0])==0 and np.max(mask[c[rigdist<=.16],0],initial=0)==0
        report.append({"component":j,"vertices":len(c),"boundary":len(boundary),"rig_frozen":int((rigdist<=.16).sum()),"zero_mask":int((t==0).sum()),"movable":int((t>0).sum()),"max_weight":float(t.max()),"motion_normal":norm.tolist()})
    # Add only a COLOR_0 accessor, source BIN bytes remain prefix.
    orig_prefix=bytes(raw)
    while len(raw)%4:raw.append(0)
    raw.extend(mask.astype("<f4").tobytes())
    vi=len(doc["bufferViews"]);doc["bufferViews"].append({"buffer":0,"byteOffset":len(orig_prefix)+(-len(orig_prefix)%4),"byteLength":mask.nbytes,"target":34962})
    ai=len(doc["accessors"]);doc["accessors"].append({"bufferView":vi,"componentType":5126,"count":len(mask),"type":"VEC4","min":mask.min(0).tolist(),"max":mask.max(0).tolist()});p["attributes"]["COLOR_0"]=ai
    doc["buffers"][0]["byteLength"]=len(raw)
    j=json.dumps(doc,separators=(",",":")).encode();j+=b" "*((-len(j))%4);raw+=b"\0"*((-len(raw))%4)
    out=struct.pack("<4sII",b"glTF",2,12+8+len(j)+8+len(raw))+struct.pack("<II",len(j),0x4e4f534a)+j+struct.pack("<II",len(raw),0x004e4942)+raw
    assert bytes(raw[:len(orig_prefix)])==orig_prefix
    assert hashlib.sha256(out).hexdigest()=="5387d75200ef7cb95309aec118ba45a64542647f4698dde231f24f81ae886242", "derived output hash differs: HOLD"
    Path(out_path).write_bytes(out)
    # Same #22302 function, analytic CPU anchor/calm/reduced checks at 49 phases.
    normal=mask[:,1:3]*2-1;normal/=np.linalg.norm(normal,axis=1)[:,None];phase=mask[:,3]*2*np.pi;wind=np.array([.8,.6]);wind/=np.linalg.norm(wind)
    errors=[];max_disp=0.
    for time in np.linspace(0,8,49):
        g=.68+.22*np.sin(time*.87+phase)+.1*np.sin(time*1.63+phase*1.7)
        rip=.72*np.sin(time*2.2+phase+xyz[:,1]*.6)+.28*np.sin(time*3.85+phase+(xyz[:,[0,2]]*normal).sum(1)*.8)
        disp=normal*(mask[:,0]*(normal@wind)*g*(.52+.48*rip)*.92)[:,None]
        assert np.count_nonzero(disp[mask[:,0]==0])==0
        max_disp=max(max_disp,float(np.linalg.norm(disp,axis=1).max()))
        errors.append(float(np.max(np.abs(disp[mask[:,0]==0]))))
    print(json.dumps({"source_sha256":SOURCE_SHA256,"masked_sha256":hashlib.sha256(out).hexdigest(),"source_bin_prefix_exact":True,"components":report,"rig_triangles":len(rig),"phases":49,"anchor_drift_max":max(errors),"max_displacement":max_disp},indent=2))
if __name__=="__main__":
    prepare(sys.argv[1],sys.argv[2])
