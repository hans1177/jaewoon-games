#!/usr/bin/env python3
"""Own Sea Ledger hourglass producer: approved image -> material swatches -> native 3D mesh.
Run: python3 make_hourglass.py REFERENCE.png OUTPUT_DIR [--blender blender]
It creates only the known canonical personal gear hourglass. No external asset downloads.
"""
import argparse, hashlib, json, subprocess
from pathlib import Path
import numpy as np
from PIL import Image, ImageOps
from scipy.ndimage import gaussian_filter

SOURCE_SHA="53d2aa4fc1570bcf2a4e087f1a199151add836e482082a40d98b70b61e48ba8e"

def sha(p): return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def pair(im, box, size):
    # Crop coordinates are normalized to the exact approved 1536x1024 turntable.
    w,h=im.size; x0,y0,x1,y1=box
    crop=im.crop((round(x0*w/1536),round(y0*h/1024),round(x1*w/1536),round(y1*h/1024))).resize((size[0]//2,size[1]//2),Image.Resampling.LANCZOS)
    t=Image.new("RGB",size)
    t.paste(crop,(0,0));t.paste(ImageOps.mirror(crop),(size[0]//2,0))
    t.paste(ImageOps.flip(crop),(0,size[1]//2));t.paste(ImageOps.flip(ImageOps.mirror(crop)),(size[0]//2,size[1]//2))
    return np.asarray(t).astype(np.float32)/255
def maps(out, key, src, rough, normal_strength, rng):
    lum=src@np.array([.299,.587,.114],np.float32)
    # Reduce large baked lighting, retaining original grain, patina and small marks.
    low=gaussian_filter(lum,12)
    level=np.median(low)
    src=np.clip(src*(level/np.maximum(low,.055))[:,:,None],0,1)
    hi=gaussian_filter(lum,0.65)-gaussian_filter(lum,4.0)
    g_y,g_x=np.gradient(hi)
    n=np.stack([-g_x*normal_strength,g_y*normal_strength,np.ones_like(hi)],-1)
    n/=np.linalg.norm(n,axis=-1,keepdims=True)
    rr=np.clip(rough-hi*.30+rng.normal(0,.015,hi.shape),.05,.98)
    Image.fromarray(np.uint8(np.clip(src,0,1)*255),"RGB").save(out/(key+"_base.jpg"),quality=92,subsampling=0)
    Image.fromarray(np.uint8(rr*255),"L").resize((max(64,rr.shape[1]//4),max(64,rr.shape[0]//4)),Image.Resampling.LANCZOS).convert("RGB").save(out/(key+"_rough.png"))
    Image.fromarray(np.uint8((n*.5+.5)*255),"RGB").resize((max(64,n.shape[1]//2),max(64,n.shape[0]//2)),Image.Resampling.LANCZOS).save(out/(key+"_normal.png"))
def main():
    a=argparse.ArgumentParser();a.add_argument("reference");a.add_argument("output");a.add_argument("--blender",default="blender");a.add_argument("--segments",type=int,default=32)
    q=a.parse_args(); ref=Path(q.reference);out=Path(q.output);out.mkdir(parents=True,exist_ok=True)
    assert sha(ref)==SOURCE_SHA,"Use the approved exact reference, not an arbitrary material image"
    im=Image.open(ref).convert("RGB"); rng=np.random.default_rng(117)
    # Distinct source crops: top plank, straight post, unmarked brass, fine sand.
    samples={"wood_cap":((1170,443,1370,606),(512,512),.69,4.0),
             "wood_post":((103,230,144,760),(256,1024),.66,4.0),
             "brass":((101,127,119,154),(256,256),.47,2.5),
             "sand":((219,326,308,388),(256,256),.92,2.0),
             "glass":((206,153,342,268),(256,256),.20,2.5)}
    for k,(box,size,r,n) in samples.items(): maps(out,k,pair(im,box,size),r,n,rng)
    runner=Path(__file__).with_name("hourglass_blender.py")
    subprocess.run([q.blender,"-b","--python",str(runner),"--",str(out),str(q.segments)],check=True)
    model=out/"hourglass.glb";receipt=json.loads((out/"hourglass_mesh.json").read_text())
    receipt.update({"canonical_id":"hourglass","source_reference_sha256":SOURCE_SHA,"asset_sha256":sha(model),"asset_bytes":model.stat().st_size,"provenance":"original generated geometry + material crops from approved own image","model_scope":"display only; no item stats or timer mechanic"})
    (out/"hourglass_receipt.json").write_text(json.dumps(receipt,indent=2))
    print(json.dumps(receipt,indent=2))
if __name__=="__main__":main()
