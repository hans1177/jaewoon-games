#!/usr/bin/env python3
"""Sea Ledger original dog neck/chest fit. Keeps all joints, image projection UV coordinates and texture maps; only fur length channel is adjusted locally.
The optional sniff rebake changes one original clip using its existing Rig.
Applied to the own generated dog GLB, never to external geometry.
"""
import argparse, json, struct
from pathlib import Path
import numpy as np

REV = "throat-skin-v6"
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
    fur=array(at["TEXCOORD_1"])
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
    # The source has two foreleg-weighted lobes projecting from the sternum.
    # Join chest and shoulder anterior surfaces to one continuous contour.
    # Profile landmarks in original dog rig metres; preserve chin/head and feet.
    chest_zone=smooth(.285,.335,y)*(1.-smooth(.53,.60,y))*smooth(.235,.29,z)*(1.-smooth(.41,.46,z))
    # This profile follows the normal foreleg axis at the elbow and leaves the
    # upper humerus covered, then rises into the throat and jaw.
    cap=np.interp(y,[.285,.31,.34,.38,.42,.46,.50,.55,.60],[.258,.278,.300,.326,.340,.353,.371,.393,.421])
    cap-=.008*np.clip(np.abs(x)/.115,0,1)**2
    dz=np.maximum(0,z-cap)*chest_zone*.76
    # Taper excessive lateral shoulder blobs just above the weight-bearing leg.
    side=smooth(.33,.375,y)*(1.-smooth(.45,.54,y))*smooth(.22,.29,z)*(1.-smooth(.38,.44,z))
    width_cap=np.interp(y,[.30,.35,.40,.46,.54],[.108,.100,.095,.091,.083])
    dx=np.maximum(0,np.abs(x)-width_cap)*side*.76
    p[:,2]=z-dz
    p[:,1]=y+dz*.055
    p[:,0]=x-np.sign(x)*dx
    # Inner upper foreleg skin is chest tissue, not a separate shoulder ball.
    # Move only the high anterior skin to chest and scapula; keep lower limbs.
    shift_rows=np.zeros(len(p))
    for suffix in ("l","r"):
        sh=ids["shl_"+suffix]; sc=ids["scap_"+suffix]
        front=smooth(.375,.435,y)*(1.-smooth(.49,.56,y))*smooth(.24,.31,z)*(1.-smooth(.39,.44,z))
        inner=1.-smooth(.065,.115,np.abs(x))
        q=W[:,sh]*front*inner*.85
        W[:,sh]-=q
        W[:,ch]+=q*.68
        W[:,sc]+=q*.32
        shift_rows+=q
    # Same fur/texture identity, but compress the thick shell at the collar and
    # front shoulder so it does not re-create the deformity after sculpting.
    shell=chest_zone*smooth(.25,.31,z)
    target_len=.0075+.0025*smooth(.43,.57,y)
    fur[:,1]=fur[:,1]-(np.maximum(0,fur[:,1]-target_len)*shell*.90)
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
    wr=np.flatnonzero((take+shift_rows)>1.e-7)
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
    return {"vertices":len(p),"weight_vertices":len(wr),"shape_vertices":int((changed>1.e-6).sum()),"max_mm":round(float(changed.max()*1000),2),"bad_head_vertices_before":int(wrong.sum()),"bad_head_vertices_after":int((wrong&(after_head>.65)).sum()),"max_head_before":round(float(oldW[wrong,head].max(initial=0)),4),"max_head_after":round(float(after_head[wrong].max(initial=0)),4),"clips":len(doc["animations"]),"fur_vertices":int((shell>1.e-5).sum()),"weights_error":float(np.max(abs(w.sum(1)-1)))}


def dog_sniff_keys(K0):
    # A standing tracking dog lowers its neck/head, NOT its whole front torso.
    # Existing Rig solves the same four original planted paw targets.
    return [(0,{}),(.30,dict(root=(0,-.010,.003),body=(0.,0,0),neck=(-.45,0),head=(-.15,0,0))),
            (.60,dict(root=(0,-.032,.010),body=(-.012,0,0),neck=(-1.12,0),head=(-.33,0,0))),
            (1.0,dict(neck=(-1.18,.12),head=(-.37,0,0))),
            (1.4,dict(neck=(-1.15,-.12),head=(-.35,0,0))),
            (1.8,dict(neck=(-1.10,.08),head=(-.31,0,0))),
            (2.5,dict(K0))]


def rebake_sniff(source, destination, Rig, keyed, K0):
    """Rebake ONLY the original 2.5-second sniff animation against the exact existing rig."""
    source, destination = Path(source), Path(destination)
    data=source.read_bytes()
    size, kind=struct.unpack_from("<II",data,12)
    doc=json.loads(data[20:20+size])
    n, typ=struct.unpack_from("<II",data,20+size)
    buf=bytearray(data[28+size:28+size+n])
    assert doc["nodes"][0]["name"]=="dog"
    parents={c:i for i,node in enumerate(doc["nodes"]) for c in node.get("children",[])}
    inds=doc["skins"][0]["joints"]
    N=[doc["nodes"][i]["name"] for i in inds]
    J={};P={}
    rest={}
    for i in inds:
        node=doc["nodes"][i];name=node["name"]
        parent=parents.get(i)
        P[name]=doc["nodes"][parent]["name"] if parent in inds else None
        J[name]=np.array(node.get("translation",[0,0,0]),float)+(J[P[name]] if P[name] else 0.)
    R=Rig(J,P,N,.86)
    R.stand=(0.,-.06)
    frames,_=keyed(dog_sniff_keys(K0))
    Q,root=R.bake(frames)
    anim=next(a for a in doc["animations"] if a["name"]=="sniff")
    for ch in anim["channels"]:
        target=ch["target"]
        k=doc["nodes"][target["node"]]["name"]
        i=anim["samplers"][ch["sampler"]]["output"]
        a=doc["accessors"][i];v=doc["bufferViews"][a["bufferView"]]
        arr=Q[k] if target["path"]=="rotation" else root-J["root"]
        assert a["count"]==len(arr) and a["componentType"]==5126 and np.asarray(arr,dtype="<f4").nbytes==v["byteLength"]
        dst=np.frombuffer(buf,dtype="<f4",count=arr.size,offset=v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(arr.shape)
        dst[:]=arr
    doc["asset"].setdefault("extras",{})["sea_ledger_sniff_revision"]="level-torso-v1"
    blob=json.dumps(doc,separators=(",",":")).encode();blob+=b" "*(-len(blob)%4)
    destination.write_bytes(struct.pack("<III",0x46546c67,2,28+len(blob)+len(buf))+struct.pack("<II",len(blob),kind)+blob+struct.pack("<II",len(buf),typ)+buf)
    poses=[R.pose(k)[1] for k in frames]
    pitch=np.array([np.arctan2(q["chest"][1]-q["pelvis"][1],q["chest"][2]-q["pelvis"][2]) for q in poses])
    paw_names=("fpaw_l","fpaw_r","hpaw_l","hpaw_r")
    paws=np.array([[q[k] for k in paw_names] for q in poses])
    print("sniff native-rig bake",len(poses),"frames, torso_pitch_deg_range",(float(np.degrees(pitch.min())),float(np.degrees(pitch.max()))),"paw_y_range_mm",(float(paws[:,:,1].min()*1000),float(paws[:,:,1].max()*1000)))
    return poses

if __name__=="__main__":
    cli=argparse.ArgumentParser()
    cli.add_argument("source")
    cli.add_argument("destination")
    args=cli.parse_args()
    print(json.dumps(repair(args.source,args.destination),indent=2))
