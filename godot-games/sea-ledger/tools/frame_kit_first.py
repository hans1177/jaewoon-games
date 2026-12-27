#!/usr/bin/env python3
"""Original deterministic Sea Ledger frame kit (review only).
Extends the existing project ui_kit.py procedural material approach in a new
namespace. No old files touched. Frame states share identical alpha geometry.
"""
from pathlib import Path
import argparse, math, io
import numpy as np
from PIL import Image
S=2
def grid(w,h):
    yy,xx=np.mgrid[0:h*S,0:w*S].astype(np.float32)
    return (xx+.5)/S-w/2,(yy+.5)/S-h/2
def noise(w,h,seed,scale):
    rng=np.random.default_rng(seed)
    a=rng.random((max(2,int(h/scale)),max(2,int(w/scale))),dtype=np.float32)
    return np.asarray(Image.fromarray(a,mode='F').resize((w*S,h*S),Image.Resampling.BICUBIC))
def shade(height,albedo,metal,rough,tex,xx,yy):
    gy,gx=np.gradient(height,1/S,1/S)
    den=np.sqrt(gx*gx+gy*gy+1)
    nx=-gx/den;ny=-gy/den;nz=1/den
    # Single warm upper-left candle, soft diffuse and broad rough highlight.
    lx,ly,lz=np.array([-.53,-.63,.82])/np.linalg.norm([-.53,-.63,.82])
    diffuse=np.clip(nx*lx+ny*ly+nz*lz,0,1)
    hx,hy,hz=np.array([lx,ly,lz+1])/np.linalg.norm([lx,ly,lz+1])
    spec=np.clip(nx*hx+ny*hy+nz*hz,0,1)**(12+16*(1-rough))
    # Mostly matte field, brighter yet restrained bronze rim; no screen glow.
    falloff=np.clip(.96-0.00018*(xx+yy),.83,1.10)
    v=(.54+.64*diffuse)*falloff*(.95+.10*tex)
    c=albedo*v[...,None]+(spec*metal*(.24+.11*tex))[...,None]*np.array([104,76,32])
    return c
def rgba(c,d,w,h,margin=0):
    alpha=np.clip(d*S+.5,0,1)*255
    a=np.concatenate((np.clip(c,0,255),alpha[...,None]),axis=2).astype(np.uint8)
    im=Image.fromarray(a,'RGBA').resize((w,h),Image.Resampling.LANCZOS)
    # deterministic vector/heightfield support, not generated-image alteration
    if margin:
        a=np.asarray(im).copy();a[:margin,:,:]=0;a[-margin:,:,:]=0;a[:,:margin,:]=0;a[:,-margin:,:]=0
        im=Image.fromarray(a,'RGBA')
    return im
def ring(kind,state):
    w=h=512;x,y=grid(w,h);r=np.hypot(x,y);ang=np.arctan2(y,x)
    if kind=='main': radius=213.5; face=np.array([43,30,22]); rim=np.array([149,91,39]);seed=171
    elif kind=='sub': radius=207.5;face=np.array([29,45,47]);rim=np.array([119,82,45]);seed=172
    else: radius=209.0+1.5*np.sin(ang*7+.6)+.7*np.sin(ang*13);face=np.array([84,23,20]);rim=np.array([139,38,26]);seed=173
    d=radius-r; grain=noise(w,h,seed,2.2);bro=noise(w,h,seed+9,27);fine=noise(w,h,seed+11,7)
    # Physical raised rim: outer shoulder, groove, inner bevel, recessed field.
    # 70% center (radius179.2) remains free of all border ornament.
    rim_depth=np.array([0,2,5,10,14,17,20,24,29,34],np.float32)
    hp=np.array([0,1,4.8,5.9,5.5,4.0,5.1,4.6,2.0,0.3],np.float32)
    if kind=='sub':rim_depth*=.83;hp*=.82
    elif kind=='seal':hp*=.58
    height=np.interp(d,rim_depth,hp).astype(np.float32)
    field=r<179.2
    height[field]+=(.28 if state=='down' else .77)*(1-(r[field]/179.2)**2)
    metal=(~field).astype(float) if kind!='seal' else (~field)*.25
    rough=np.where(field,.88,.65 if kind!='seal' else .88)
    c=np.broadcast_to(face,(h*S,w*S,3)).astype(float).copy()
    # subdued material grain, no centered glyph or embossed decoration
    c+=((bro-.5)*7+(grain-.5)*5)[...,None]
    ring_color=rim*(.85+.27*bro[...,None])+(fine-.5)[...,None]*13+(grain-.5)[...,None]*7
    # center radius blank independent of exact ring edge.
    outer=~field
    c[outer]=ring_color[outer]
    # actual groove and dark outer edge; discrete narrow beads only in border.
    if kind!='seal':
        c*=np.where((d>15.5)&(d<18.0)&outer,.67,1)[...,None]
        c*=np.where((d<2.1)&outer,.62,1)[...,None]
        c*=np.where((d>30)&outer,.66,1)[...,None]
        # Four small corner pinheads in outer band, not in central label field.
        for a in [math.pi/4, 3*math.pi/4, 5*math.pi/4, 7*math.pi/4]:
            rr=196.0 if kind=='main' else 194.0
            bc=np.hypot(x-rr*math.cos(a),y-rr*math.sin(a))
            pin=np.clip((4.0-bc)/2,0,1)
            height+=pin*1.15
            c+=pin[...,None]*np.array([21,13,5])
        # Delicate hand-tooled groove, a few non-uniform brushed dings.
        nk=(np.sin(ang*33+.5*np.sin(ang*7))>.82)&(d>7.0)&(d<9.4)&outer
        c[nk]*=.79
    else:
        # Wax lip impressed line only. No seal icon in center.
        c*=np.where((d>14)&(d<17)&outer,.73,1)[...,None]
        c*=np.where((d>29)&outer,.72,1)[...,None]
        height+=np.where(outer,.16*np.sin(ang*27),0)
    height+=np.where(outer,(grain-.5)*.085,(grain-.5)*.035)
    if state=='down':
        c*=np.where(field,.79,.90)[...,None]
        height*=.73
    if state=='off':
        lum=np.dot(c,[.2126,.7152,.0722]);c=c*.31+lum[...,None]*.69;c*=.67;metal*=.42;height*=.76
    c=shade(height,c,metal,rough,grain,x,y)
    return rgba(c,d,w,h,41)
def bar(kind,state):
    w,h=384,128;x,y=grid(w,h)
    # Exact 48px fixed corner zones. Empty center; no longitudinal embellishments.
    radius=17.0
    qx=np.abs(x)-(w/2-5-radius);qy=np.abs(y)-(h/2-5-radius)
    d=-np.hypot(np.maximum(qx,0),np.maximum(qy,0))-np.minimum(np.maximum(qx,qy),0)+radius
    seed=211 if kind=='gold' else 212
    grain=noise(w,h,seed,2.0);bro=noise(w,h,seed+10,24)
    hp=np.interp(d,[0,1.4,4,7,10,13,16,19],[0,1,4.6,5.0,4.2,2.9,1.0,0.25]).astype(np.float32)
    field=d>=19
    rim=np.array([151,92,41]) if kind=='gold' else np.array([122,85,46])
    center=np.array([123,73,25]) if kind=='gold' else np.array([36,48,58])
    c=np.broadcast_to(center,(h*S,w*S,3)).astype(float).copy()
    c+=((bro-.5)*8+(grain-.5)*5)[...,None]
    c[~field]=(rim*(.89+.20*bro[...,None])+(grain-.5)[...,None]*10)[~field]
    c*=np.where((d>9.5)&(d<12),.70,1)[...,None]
    c*=np.where(d<1.5,.65,1)[...,None]
    # Four engraved pinheads safely inside 48px corners only.
    for xx in [-w/2+28,w/2-28]:
        for yy in [-h/2+25,h/2-25]:
            dist=np.hypot(x-xx,y-yy);pin=np.clip((3.4-dist)/1.5,0,1)
            hp+=pin*1.2;c+=pin[...,None]*np.array([17,11,4])
    hp+=(grain-.5)*.05
    metal=(~field)*.85;rough=np.where(field,.90,.69)
    if state=='down':
        c*=np.where(field,.77,.88)[...,None];hp*=.76
    return rgba(shade(hp,c,metal,rough,grain,x,y),d,w,h)
def save(im,p):
    p.parent.mkdir(parents=True,exist_ok=True)
    b=io.BytesIO();im.save(b,format='PNG',optimize=True)
    if p.exists() and p.read_bytes()!=b.getvalue():
        raise RuntimeError('Refuse overwriting different existing file: '+str(p))
    if not p.exists():p.write_bytes(b.getvalue())
def main():
    a=argparse.ArgumentParser();a.add_argument('--output',type=Path,default=Path(__file__).parent.parent/'assets/ui/frame');args=a.parse_args()
    for k in ('main','sub','seal'):
        for s in ('on','down','off'):save(ring(k,s),args.output/'round'/f'base_{k}_{s}.png')
    for k in ('gold','ink'):
        for s in ('on','down'):save(bar(k,s),args.output/'bar'/f'{k}_{s}.png')
if __name__=='__main__':main()
