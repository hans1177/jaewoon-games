#!/usr/bin/env python3
"""Exact shield V10 selective component atlas. Review-only; source alignment HOLD."""
import argparse,copy,hashlib,io,json,math,pathlib,struct,sys
import numpy as np
from PIL import Image,ImageDraw,ImageFilter
PIN="cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8"
# Inclusive pixel coverage is padded on all sides. Front head includes two known
# outlying original UVs (x~587,598), retained in fixture, not silently corrected.
CHARTS={"face_front":(240,0,602,128),"head_back":(1170,0,1266,128),
        "hand_right_front":(1120,1024,1187,1122),"hand_left_front":(1218,1024,1286,1122),
        "hand_left_back":(1316,1024,1382,1122),"hand_right_back":(1414,1024,1482,1122)}
TARGETS={4:("CC0 fitted hand.L",("hand_left_front","hand_left_back")),
         5:("CC0 fitted hand.R",("hand_right_front","hand_right_back")),
         6:("CC0 fitted head",("face_front","head_back"))}
MAPPINGS={"face_front":"face_front","hand_left":"hand_left_front","hand_right":"hand_right_front"}
def sha(data):return hashlib.sha256(data).hexdigest()
def require(ok,msg):
    if not ok:raise ValueError(msg)
def load(p):
    d=p.read_bytes();require(sha(d)==PIN,"exact V10 GLB required")
    magic,ver,size=struct.unpack_from("<4sII",d);require((magic,ver,size)==(b"glTF",2,len(d)),"GLB format")
    n,k=struct.unpack_from("<I4s",d,12);require(k==b"JSON","JSON chunk")
    j=json.loads(d[20:20+n]);s,k=struct.unpack_from("<I4s",d,20+n);require(k==b"BIN\x00" and s==len(d)-28-n,"BIN chunk")
    return j,d[28+n:]
def acc(j,b,i):
    a=j["accessors"][i];v=j["bufferViews"][a["bufferView"]]
    dt={5126:"<f4",5123:"<u2",5125:"<u4"}[a["componentType"]];cols={"VEC2":2,"SCALAR":1}[a["type"]]
    require("sparse" not in a and v.get("byteStride",np.dtype(dt).itemsize*cols)==np.dtype(dt).itemsize*cols,"accessor not contiguous")
    return np.frombuffer(b,dtype=dt,count=a["count"]*cols,offset=v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,cols)
def pack_image(data):buf=io.BytesIO();data.save(buf,format="PNG");return buf.getvalue()
def power2(n):return 1<<(n-1).bit_length()
def analyze(j,b):
    image=j["images"][0];v=j["bufferViews"][image["bufferView"]];orig=Image.open(io.BytesIO(b[v["byteOffset"]:v["byteOffset"]+v["byteLength"]])).convert("RGB")
    require(orig.size==(1536,1792),"source atlas dimensions changed")
    samples={};plan={};masks={}
    for meshid,(name,charts) in TARGETS.items():
        m=j["meshes"][meshid];require(m["name"]==name and len(m["primitives"])==1,"mesh id mismatch")
        p=m["primitives"][0];require(p["material"]==0 and p.get("mode",4)==4,"material/triangle mismatch")
        uv=acc(j,b,p["attributes"]["TEXCOORD_0"]).astype(np.float64)*np.array(orig.size);idx=acc(j,b,p["indices"]).reshape(-1,3)
        labs=np.full(len(uv),-1,dtype=int)
        for k,c in enumerate(charts):
            x0,y0,x1,y1=CHARTS[c];sel=(uv[:,0]>=x0)&(uv[:,0]<x1)&(uv[:,1]>=y0)&(uv[:,1]<y1)
            require(not np.any(labs[sel]>=0),"overlapping chart")
            labs[sel]=k
        require(np.all(labs>=0) and np.all(labs[idx]==labs[idx][:,:1]),"cross-chart triangle or unmapped UV")
        samples[meshid]=(uv,idx,labs,charts)
        for k,c in enumerate(charts):
            x0,y0,x1,y1=CHARTS[c];m=Image.new("L",(x1-x0,y1-y0));dr=ImageDraw.Draw(m)
            tris=idx[labs[idx[:,0]]==k]
            for tri in tris:dr.polygon([tuple(x) for x in (uv[tri]-[x0,y0])],fill=255)
            masks[c]=m.filter(ImageFilter.MaxFilter(3));plan[c]={"reference_rect":[x0,y0,x1,y1],"mesh_id":meshid,"vertices":int(sum(labs==k)),"triangles":len(tris),"uv_mask_pixels":int(np.count_nonzero(np.array(m)))}
    return orig,samples,plan,masks
def direct_supplement(original,manifest,registration,charts,masks,scale):
    # Use already merged intake helper; technical pass is not visual approval.
    import shield_detail_intake as gate
    result=gate.evaluate(original,manifest)
    require(result["status"]=="HOLD_SOURCE_ALIGNMENT_REVIEW","supplement intake: "+str(result.get("reason")))
    data=json.loads(manifest.read_text());reg=json.loads(registration.read_text());root=registration.parent.resolve()
    require(reg.get("alignment_status")=="SOURCE_ALIGNMENT_REVIEW_ONLY","explicit aligned review registration required")
    require(set(reg["maps"])==set(MAPPINGS),"exact three supported visible maps required")
    receipt={}
    for region,chart in MAPPINGS.items():
        r=reg["maps"][region];e=data["regions"][region];require(r["supplement_sha256"]==e["sha256"],"supplement binding")
        sp=(manifest.parent/e["file"]).resolve();im=Image.open(sp).convert("RGB").crop(tuple(e["rect"]))
        maskp=(root/r["mask_file"]).resolve();require(root in maskp.parents and maskp.is_file(),"mask path")
        require(sha(maskp.read_bytes())==r["mask_sha256"],"mask SHA")
        mask=Image.open(maskp).convert("L");require(mask.size==im.size and mask.getbbox(),"mask shape/coverage")
        rect=r["target_rect"];require(len(rect)==4 and all(type(x)==int for x in rect),"invalid target coordinates")
        x0,y0,x1,y1=rect; a,b,c,d=CHARTS[chart]
        # Source crop must be registered to exact original chart region; no side chart invented.
        require(a<=x0<x1<=c and b<=y0<y1<=d,"target outside component")
        w,h=(x1-x0)*scale,(y1-y0)*scale
        require(im.width>=w and im.height>=h,"insufficient native source samples; no upscaling")
        xy=((x0-a)*scale,(y0-b)*scale)
        im=im.resize((w,h),Image.Resampling.LANCZOS);mask=mask.resize((w,h),Image.Resampling.LANCZOS)
        component=masks[chart].resize(charts[chart].size,Image.Resampling.NEAREST).crop((xy[0],xy[1],xy[0]+w,xy[1]+h))
        mask=Image.fromarray(np.minimum(np.asarray(mask),np.asarray(component)))
        require(mask.getbbox(),"source mask does not cover target geometry")
        charts[chart].paste(im,xy,mask)
        receipt[region]={"target_rect":rect,"source_sha256":e["sha256"],"mask_sha256":r["mask_sha256"],"native_crop":result["regions"][region]["crop_size"],"written_mask_pixels":int(np.count_nonzero(np.asarray(mask)))}
    return receipt
def process(inp,out,original=None,manifest=None,registration=None):
    j,b=load(inp);orig,samples,plan,masks=analyze(j,b);origj=copy.deepcopy(j);buf=bytearray(b)
    require((manifest is None)==(registration is None),"both supplement manifest and registration must be provided")
    scale=2 if manifest else 1
    charts={k:orig.crop(v).resize(((v[2]-v[0])*scale,(v[3]-v[1])*scale),Image.Resampling.BILINEAR) for k,v in CHARTS.items()}
    supplement=direct_supplement(original,manifest,registration,charts,masks,scale) if manifest else {}
    # Deterministic horizontal shelves; 4px guard duplicated on each edge.
    pad=4;limit=2048;x=0;y=0;row=0;placement={}
    for k,im in charts.items():
        w,h=im.width+2*pad,im.height+2*pad
        if x+w>limit:y+=row;x=0;row=0
        placement[k]=(x+pad,y+pad);x+=w;row=max(row,h)
    W=power2(max(placement[k][0]+im.width+pad for k,im in charts.items()))
    H=power2(y+row);require(W<=2048 and H<=1024,"detail atlas budget")
    atlas=Image.new("RGB",(W,H));equiv=True
    for k,im in charts.items():
        px,py=placement[k];padded=Image.fromarray(np.pad(np.asarray(im),((pad,pad),(pad,pad),(0,0)),mode="edge"));atlas.paste(padded,(px-pad,py-pad))
        if not manifest:equiv=equiv and np.array_equal(np.asarray(orig.crop(CHARTS[k])),np.asarray(atlas.crop((px,py,px+im.width,py+im.height))))
        plan[k]["placement"]=[px,py];plan[k]["allocated_pixels"]=im.width*im.height
    require(manifest or equiv,"fixture pixel roundtrip failed")
    def append(data,target=None):
        while len(buf)%4:buf.append(0)
        v={"buffer":0,"byteOffset":len(buf),"byteLength":len(data)}
        if target:v["target"]=target
        j["bufferViews"].append(v);buf.extend(data);return len(j["bufferViews"])-1
    raw=pack_image(atlas);iv=append(raw);j["images"].append({"bufferView":iv,"mimeType":"image/png","name":"shield_detail_review"})
    t=copy.deepcopy(j["textures"][0]);t["source"]=len(j["images"])-1;j["textures"].append(t)
    material=copy.deepcopy(j["materials"][0]);material["name"]="Shield head hands independent atlas REVIEW";material["pbrMetallicRoughness"]["baseColorTexture"]["index"]=len(j["textures"])-1;j["materials"].append(material)
    max_uv_error=0
    for mid,(uv,idx,labs,keys) in samples.items():
        newuv=np.zeros_like(uv)
        for k,key in enumerate(keys):
            sel=labs==k;x0,y0,_,_=CHARTS[key];px,py=placement[key];newuv[sel]=((uv[sel]-[x0,y0])*scale+[px,py])/[W,H]
        f=newuv.astype("<f4")
        for k,key in enumerate(keys):
            sel=labs==k;x0,y0,_,_=CHARTS[key];px,py=placement[key]
            back=(f[sel].astype(np.float64)*[W,H]-[px,py])/scale+[x0,y0]
            max_uv_error=max(max_uv_error,float(np.abs(back-uv[sel]).max()))
        p=j["meshes"][mid]["primitives"][0];old=p["attributes"]["TEXCOORD_0"];a=copy.deepcopy(j["accessors"][old]);a["bufferView"]=append(f.tobytes(),34962);a.pop("byteOffset",None);a["min"]=f.min(0).tolist();a["max"]=f.max(0).tolist()
        j["accessors"].append(a);p["attributes"]["TEXCOORD_0"]=len(j["accessors"])-1;p["material"]=len(j["materials"])-1
    require(max_uv_error<.001,"UV roundtrip drift")
    # All preexisting binary bytes and existing JSON entries retained; only 3 primitive pointers differ.
    require(bytes(buf[:len(b)])==b,"original binary mutated")
    for key in ("nodes","skins","animations","scenes","scene","samplers"):
        require(j.get(key)==origj.get(key),"original rig/scene mutated: "+key)
    for key in ("accessors","bufferViews","images","textures","materials"):
        require(j[key][:len(origj[key])]==origj[key],"existing entries mutated: "+key)
    check=copy.deepcopy(j["meshes"])
    for mid in TARGETS:
        p=check[mid]["primitives"][0];old=origj["meshes"][mid]["primitives"][0];p["material"]=old["material"];p["attributes"]["TEXCOORD_0"]=old["attributes"]["TEXCOORD_0"]
    require(check==origj["meshes"],"unrelated mesh mutation")
    while len(buf)%4:buf.append(0)
    j["buffers"][0]["byteLength"]=len(buf);js=json.dumps(j,separators=(",",":"),ensure_ascii=False).encode()
    js+=b" "*((-len(js))%4);output=struct.pack("<4sII",b"glTF",2,28+len(js)+len(buf))+struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(buf),b"BIN\x00")+buf
    require(not out.exists(),"refuse overwrite")
    out.write_bytes(output)
    return {"status":"HOLD_DETAIL_RENDER_REVIEW" if manifest else "HOLD_FIXTURE_NO_NEW_DETAIL","input_sha256":PIN,"output_sha256":sha(output),"original_binary_prefix_sha256":sha(b),"original_binary_prefix_bytes":len(b),"original_binary_prefix_exact":True,"body_meshes_unchanged":len(j["meshes"])-len(TARGETS),"targets":[TARGETS[i][0] for i in TARGETS],"atlas_size":[W,H],"atlas_png_sha256":sha(raw),"atlas_png_bytes":len(raw),"uv_roundtrip_max_px":max_uv_error,"fixture_crop_pixels_exact":equiv if not manifest else None,"chart_plan":plan,"supplement":supplement,"visual_approval":False,"game_registration":False,"production_activation":False}
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--input",type=pathlib.Path,required=True);p.add_argument("--out",type=pathlib.Path,required=True);p.add_argument("--original",type=pathlib.Path);p.add_argument("--manifest",type=pathlib.Path);p.add_argument("--registration",type=pathlib.Path)
    a=p.parse_args()
    try:print(json.dumps(process(a.input,a.out,a.original,a.manifest,a.registration),indent=2))
    except (ValueError,OSError,KeyError,TypeError,AttributeError,ImportError) as e:print(json.dumps({"status":"HOLD_SELECTIVE_DETAIL","reason":str(e),"visual_approval":False,"game_registration":False}));return 2
    return 0
if __name__=="__main__":raise SystemExit(main())
