#!/usr/bin/env python3
"""Own deterministic grain-only relief bake for reviewed ship wood; uses authorized current wood photo as a fine-grain modulator."""
import argparse,hashlib,json,time
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter,map_coordinates
from PIL import Image
def sha(b):return hashlib.sha256(b).hexdigest()
def norm(a):
    return (a-a.mean())/max(float(a.std()),1e-6)
def bake(source,out,expected):
    start=time.perf_counter();raw=source.read_bytes();assert sha(raw)==expected
    w,h=1024,512; rng=np.random.default_rng(1517)
    y,x=np.mgrid[0:h,0:w].astype(np.float32)
    def field(sy,sx):
        return norm(gaussian_filter(rng.standard_normal((h,w)).astype(np.float32),(sy,sx),mode="wrap"))
    broad=field(14,90);medium=field(2.2,42);fine=field(.65,16)
    warp=field(24,90)*2.8+np.sin(x/w*2*np.pi)*2.6
    knot_ring=np.zeros((h,w),np.float32)
    for cx,cy,rx,ry,strength in [(210,124,110,31,1.0),(778,342,155,42,.82),(500,470,75,20,.54)]:
        dx=(x-cx+w/2)%w-w/2;dy=(y-cy+h/2)%h-h/2
        rr=np.sqrt((dx/rx)**2+(dy/ry)**2)
        influence=np.exp(-rr**2*2.0)
        warp+=dy*influence*.82*strength
        ring=np.cos((rr*10.0+0.23*medium)*2*np.pi)
        knot_ring+=influence*(.21*ring-.24*np.exp(-rr**2*12.0))*strength
    yy=(y+warp)%h
    sample=lambda a:map_coordinates(a,[yy,x],order=1,mode="grid-wrap")
    # Existing photo interior samples (no plank edge/printed nail grid); retain subtle authored variation.
    photo=np.asarray(Image.open(source).convert("L"),np.float32)/255.
    coords_x=(x/w)*photo.shape[1]
    a=map_coordinates(photo,[photo.shape[0]*(.164+.012*np.sin(y/h*2*np.pi)),coords_x],order=1,mode="grid-wrap")
    b=map_coordinates(photo,[photo.shape[0]*(.502+.010*np.sin(y/h*2*np.pi+1.1)),coords_x],order=1,mode="grid-wrap")
    authored=norm(.65*a+.35*b)
    height=.045*sample(broad)+.085*sample(medium)+.09*sample(fine)+ .008*authored+knot_ring*.19
    # Narrow dark latewood fibers and sparse uneven wear; relative layer, not painted brown.
    g=.55+.085*sample(broad)+.11*sample(medium)+.085*sample(fine)+ .012*authored+knot_ring*.25
    fissure=np.maximum(0.,-sample(fine)-1.25)*.032
    g=np.clip(g-fissure,.12,.88)
    rgb=np.repeat(np.uint8(np.round(g*255))[:,:,None],3,axis=2)
    dx=(np.roll(height,-1,axis=1)-np.roll(height,1,axis=1))*1.35
    dy=(np.roll(height,-1,axis=0)-np.roll(height,1,axis=0))*1.35
    nx=-dx;ny=-dy;nz=np.ones_like(nx);mag=np.sqrt(nx*nx+ny*ny+nz*nz)
    normal=np.uint8(np.round((np.stack((nx/mag,ny/mag,nz/mag),2)*.5+.5)*255))
    out.mkdir(parents=True,exist_ok=True)
    albedo=out/"ship_grain.webp";normal_path=out/"ship_grain_n.webp"
    Image.fromarray(rgb,"RGB").save(albedo,lossless=True,method=4)
    Image.fromarray(normal,"RGB").save(normal_path,lossless=True,method=4)
    print(json.dumps({"source_sha256":expected,"seed":1517,"size":[w,h],"map_bytes":{x.name:x.stat().st_size for x in (albedo,normal_path)},"map_sha256":{x.name:sha(x.read_bytes()) for x in (albedo,normal_path)},"seconds":round(time.perf_counter()-start,5),"mean":round(float(g.mean()),5),"std":round(float(g.std()),5)},indent=2))
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("source",type=Path);p.add_argument("output",type=Path);p.add_argument("--sha256",required=True);a=p.parse_args();bake(a.source,a.output,a.sha256)
