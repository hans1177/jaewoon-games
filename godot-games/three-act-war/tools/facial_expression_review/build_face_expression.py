"""Build one isolated neutral MH08 facial-expression technical GLB from exact CC0 targets."""
import hashlib,json,struct,sys
from pathlib import Path
from collections import defaultdict
import numpy as np
BASE_SHA="8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c"
BASE_BLOB="d26635e9326e3cca30778fd7b9c00062b03cce09"
PIN="a8bc2d54ff0ac92e78ff71431b1023eda42bf482"
SPECS=[["eye-left-closure.target","f2024832c3f1ba20dee602aa5c9b6f9837d4969e"],["eye-right-closure.target","ce1995bbca64c354d584a5a78bec31ca9bebabfa"],["eyebrows-left-down.target","f961f523304949b35cd46476ab7561989a9062f4"],["eyebrows-right-down.target","b8ae4adf116118711a10bb3e2ef9b3b582588c42"],["mouth-corner-puller.target","d68d7ad1f2b34d63e160a032704fe511279c7f0c"],["mouth-open.target","b311ca53b5adc1e1494ab95aafb11b8d9ef76ec5"]]
NAMES=["blink_left","blink_right","brow_down_left","brow_down_right","smile_corner_pull","mouth_open"]
GROUP_MATERIAL={
    "body":0,"helper-l-eye":1,"helper-r-eye":1,
    "helper-l-eyelashes-1":2,"helper-l-eyelashes-2":2,"helper-r-eyelashes-1":2,"helper-r-eyelashes-2":2,
    "helper-lower-teeth":3,"helper-upper-teeth":3,"helper-tongue":4}
MATERIALS=[
    {"name":"Neutral clay skin","pbrMetallicRoughness":{"baseColorFactor":[.58,.50,.43,1],"metallicFactor":0,"roughnessFactor":.8}},
    {"name":"Neutral eyeballs","pbrMetallicRoughness":{"baseColorFactor":[.52,.55,.57,1],"metallicFactor":0,"roughnessFactor":.3}},
    {"name":"Lashes","pbrMetallicRoughness":{"baseColorFactor":[.16,.13,.12,1],"metallicFactor":0,"roughnessFactor":.8}},
    {"name":"Teeth","pbrMetallicRoughness":{"baseColorFactor":[.72,.69,.59,1],"metallicFactor":0,"roughnessFactor":.7}},
    {"name":"Tongue","pbrMetallicRoughness":{"baseColorFactor":[.41,.25,.23,1],"metallicFactor":0,"roughnessFactor":.75}}]
def blob(b):return hashlib.sha1(b"blob "+str(len(b)).encode()+b"\0"+b).hexdigest()
def parse_obj(path):
    raw=path.read_bytes();assert hashlib.sha256(raw).hexdigest()==BASE_SHA and blob(raw)==BASE_BLOB
    verts=[];faces=[];group=""
    for l in raw.decode().splitlines():
        q=l.split()
        if not q:continue
        if q[0]=="v":verts.append([float(v) for v in q[1:4]])
        elif q[0]=="g":group=q[1]
        elif q[0]=="f":faces.append((group,[int(i.split("/")[0])-1 for i in q[1:]]))
    return np.array(verts),faces
def normalize(v):
    n=np.linalg.norm(v,axis=1);return v/np.maximum(n[:,None],1e-20)
def normals(p,tri):
    n=np.cross(p[tri[:,1]]-p[tri[:,0]],p[tri[:,2]]-p[tri[:,0]]);out=np.zeros_like(p)
    for i in range(3):np.add.at(out,tri[:,i],n)
    return normalize(out)
def read_target(path,expected,v,groups):
    raw=path.read_bytes();assert blob(raw)==expected and b"CC0" in raw
    out={}
    for l in raw.decode().splitlines():
        l=l.strip()
        if not l or l.startswith("#"):continue
        i,x,y,z=l.split();i=int(i);a=np.array([float(x),float(y),float(z)])
        assert 0<=i<len(v) and i not in out and np.isfinite(a).all() and v[i,1]>6.0
        out[i]=a
    assert all(groups[i] for i in out)
    return out
def main(base,folder,out):
    base=Path(base);folder=Path(folder);out=Path(out)
    v,faces=parse_obj(base);assert len(v)==19158
    groups=defaultdict(set)
    for g,ids in faces:
        for i in ids:groups[i].add(g)
    targets=[read_target(folder/n,h,v,groups) for n,h in SPECS]
    assert [len(d) for d in targets]==[186,186,65,65,781,1344]
    # This proof uses an explicit face/neck extraction from the same exact
    # indexed base, no proximity transfer or remeshing.
    selected=[(GROUP_MATERIAL[g],ids) for g,ids in faces if g in GROUP_MATERIAL and (g!="body" or min(v[i,1] for i in ids)>=5.85)]
    ids=sorted({i for m,ff in selected for i in ff}); ix={i:n for n,i in enumerate(ids)}
    tri=defaultdict(list)
    for mat,f in selected:
        for k in range(1,len(f)-1):tri[mat].append([ix[f[0]],ix[f[k]],ix[f[k+1]]])
    alltri=np.array([t for ts in tri.values() for t in ts],dtype=np.int64)
    # MakeHuman decimetres -> meters; original forward +Z and +Y up retained.
    p=(v[ids]-np.array([0,7.20,0]))*.1;n=normals(p,alltri)
    ds=[];details=[]
    for name,d in zip(NAMES,targets):
        pdelta=np.zeros_like(p);omitted=[]
        for i,delta in d.items():
            if i in ix:pdelta[ix[i]]=delta*.1
            else:
                assert all(g.startswith("joint-") for g in groups[i]),(name,i,groups[i])
                omitted.append(i)
        ds.append((pdelta,normals(p+pdelta,alltri)-n))
        details.append({"name":name,"source_rows":len(d),"exact_rendered_vertices":len(d)-len(omitted),"omitted_joint_markers":len(omitted),"max_displacement_m":float(np.linalg.norm(pdelta,axis=1).max())})
    j={"asset":{"version":"2.0","generator":"MH08 exact CC0 facial technical proof"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"name":"NeutralFaceReview","mesh":0}],"meshes":[{"name":"MH08ReviewHead","weights":[0.0]*len(NAMES),"extras":{"targetNames":NAMES},"primitives":[]}],"materials":MATERIALS,"bufferViews":[],"accessors":[],"buffers":[{}]}
    buf=bytearray()
    def acc(a,typ,component=5126,target=None,bounds=False):
        a=np.ascontiguousarray(a,dtype="<f4" if component==5126 else "<u4")
        while len(buf)%4:buf.append(0)
        vi=len(j["bufferViews"]);v={"buffer":0,"byteOffset":len(buf),"byteLength":a.nbytes}
        if target:v["target"]=target
        j["bufferViews"].append(v);buf.extend(a.tobytes())
        ac={"bufferView":vi,"componentType":component,"count":len(a),"type":typ}
        if bounds:
            z=a.reshape(len(a),-1);ac.update(min=z.min(0).tolist(),max=z.max(0).tolist())
        j["accessors"].append(ac);return len(j["accessors"])-1
    pos=acc(p,"VEC3",target=34962,bounds=True);nor=acc(n,"VEC3",target=34962)
    morph=[{"POSITION":acc(dv,"VEC3",target=34962,bounds=True),"NORMAL":acc(dn,"VEC3",target=34962)} for dv,dn in ds]
    for mat,ts in sorted(tri.items()):
        idx=acc(np.array(ts).reshape(-1),"SCALAR",5125,34963,bounds=True)
        j["meshes"][0]["primitives"].append({"attributes":{"POSITION":pos,"NORMAL":nor},"indices":idx,"material":mat,"targets":morph})
    # Separate actual channels, a technical sequence, not a dialogue viseme system.
    t=np.array([0,.18,.30,.48,.80,1.12,1.40,1.70,2.00,2.30,2.55,2.80],np.float32)
    w=np.zeros((len(t),len(NAMES)),np.float32);w[1,:2]=1;w[4,4]=1;w[6,2:4]=1;w[8,5]=1;w[9,5]=.5;w[10,:2]=.8
    j["animations"]=[{"name":"face_expression_review","samplers":[{"input":acc(t,"SCALAR",bounds=True),"output":acc(w.reshape(-1),"SCALAR"),"interpolation":"LINEAR"}],"channels":[{"sampler":0,"target":{"node":0,"path":"weights"}}]}]
    j["buffers"][0]["byteLength"]=len(buf)
    z=json.dumps(j,separators=(",",":")).encode();z+=b" "*((-len(z))%4)
    result=struct.pack("<4sII",b"glTF",2,12+8+len(z)+8+len(buf))+struct.pack("<II",len(z),0x4E4F534A)+z+struct.pack("<II",len(buf),0x004E4942)+buf
    out.write_bytes(result)
    print(json.dumps({"status":"NEUTRAL_CC0_TECHNICAL_PROOF_ONLY","source_commit":PIN,"base_sha256":BASE_SHA,"base_vertices":len(v),"head_vertices":len(ids),"head_triangles":len(alltri),"targets":details,"result_sha256":hashlib.sha256(result).hexdigest(),"animation_duration_s":float(t[-1]),"visual_acceptance":False},indent=2))
if __name__=="__main__":main(*sys.argv[1:])
