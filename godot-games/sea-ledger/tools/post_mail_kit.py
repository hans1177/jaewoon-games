#!/usr/bin/env python3
"""Sea Ledger mailbox graphic kit (original procedural UI sprites, no external art).
Render exact dimensions; the transparent output edge is part of the asset contract."""
from pathlib import Path
import math,random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
OUT=Path(__file__).resolve().parent/"out"/"assets/post"; OUT.mkdir(parents=True,exist_ok=True)
rng=np.random.default_rng(1517)
r=random.Random(1517)
W,H=900,600
def tex(size,c,noise=8,edge=0,vertical=0):
    w,h=size
    yy,xx=np.mgrid[0:h,0:w]; a=np.zeros((h,w,3),np.float32)+np.array(c,dtype=np.float32)
    coarse=np.asarray(Image.fromarray(rng.integers(0,255,(max(2,h//47),max(2,w//47)),dtype=np.uint8)).resize(size,Image.Resampling.BICUBIC),dtype=np.float32)/255-.5
    med=np.asarray(Image.fromarray(rng.integers(0,255,(max(2,h//6),max(2,w//6)),dtype=np.uint8)).resize(size,Image.Resampling.BICUBIC),dtype=np.float32)/255-.5
    fine=rng.normal(0,0.7,(h,w))
    ed=np.minimum.reduce([xx,w-1-xx,yy,h-1-yy])
    v=coarse*noise+med*noise*.30+fine*noise*.10 + vertical*(.5-yy/max(1,h-1)) - edge*np.exp(-ed/45)
    a+=v[...,None]
    return Image.fromarray(np.uint8(np.clip(a,0,255))).convert("RGBA")
def maskshape(size,pts):
    m=Image.new("L",size); ImageDraw.Draw(m).polygon(pts,fill=255); return m
def layer(im,pts,c,noise=8,vertical=0):
    m=maskshape(im.size,pts); t=tex(im.size,c,noise,vertical=vertical); im.paste(t,(0,0),m)
def roughrect(x0,y0,x1,y1,d=3):
    pts=[]
    for x in range(x0,x1,14): pts.append((x,y0+r.randint(-d,d)))
    for y in range(y0,y1,14): pts.append((x1+r.randint(-d,d),y))
    for x in range(x1,x0,-14): pts.append((x,y1+r.randint(-d,d)))
    for y in range(y1,y0,-14): pts.append((x0+r.randint(-d,d),y))
    return pts
def line(im,p,col,w=2):
    ImageDraw.Draw(im).line(p,fill=col,width=w,joint="curve")
def seal(im,cx,cy,rad,col,mark):
    d=ImageDraw.Draw(im)
    pts=[(cx+(rad*(1+.045*math.sin(a*9)+.026*math.cos(a*14)))*math.cos(a),cy+(rad*(1+.045*math.sin(a*9)+.026*math.cos(a*14)))*math.sin(a)) for a in np.linspace(0,2*math.pi,130,endpoint=False)]
    layer(im,pts,tuple(max(0,int(v*.75)) for v in col),5)
    d=ImageDraw.Draw(im)
    for i in range(rad-1,0,-1):
        q=i/rad; light=1.02+.12*math.sin(q*math.pi)
        d.ellipse((cx-i,cy-i-1,cx+i,cy+i-1),fill=tuple(min(255,int(v*light)) for v in col)+(255,))
    # emboss, not a letter or country-specific crest
    d.ellipse((cx-rad*.77,cy-rad*.77,cx+rad*.77,cy+rad*.77),outline=tuple(min(255,int(v*1.36)) for v in col),width=3)
    d.ellipse((cx-rad*.68,cy-rad*.68,cx+rad*.68,cy+rad*.68),outline=tuple(int(v*.66) for v in col),width=2)
    ink=tuple(int(v*.60) for v in col)
    hi=tuple(min(255,int(v*1.45)) for v in col)
    if mark=="scale":
        d.line((cx,cy-rad*.38,cx,cy+rad*.29),fill=ink,width=5); d.line((cx-rad*.44,cy-rad*.22,cx+rad*.44,cy-rad*.22),fill=ink,width=5)
        for s in [-1,1]:
            x=cx+s*rad*.36
            d.line([(x,cy-rad*.20),(x-rad*.17,cy+rad*.12),(x+rad*.17,cy+rad*.12),(x,cy-rad*.20)],fill=ink,width=3);d.arc((x-rad*.19,cy+rad*.01,x+rad*.19,cy+rad*.25),0,180,fill=hi,width=3)
        d.line((cx-rad*.23,cy+rad*.32,cx+rad*.23,cy+rad*.32),fill=hi,width=3)
    elif mark=="crown":
        p=[(cx-rad*.36,cy+rad*.14),(cx-rad*.44,cy-rad*.28),(cx-rad*.16,cy-rad*.05),(cx,cy-rad*.36),(cx+rad*.16,cy-rad*.05),(cx+rad*.44,cy-rad*.28),(cx+rad*.36,cy+rad*.14)]
        d.polygon(p,fill=ink);d.line((cx-rad*.33,cy+rad*.22,cx+rad*.33,cy+rad*.22),fill=hi,width=4)
    elif mark=="star":
        p=[]
        for i in range(8):
            a=i*math.pi/4-math.pi/2;rr=rad*(.43 if i%2==0 else .14);p.append((cx+rr*math.cos(a),cy+rr*math.sin(a)))
        d.polygon(p,fill=ink);d.ellipse((cx-3,cy-3,cx+3,cy+3),fill=hi)
    else:
        d.line((cx-rad*.25,cy,cx+rad*.25,cy),fill=ink,width=4);d.line((cx,cy-rad*.25,cx,cy+rad*.25),fill=hi,width=3)
def cord(im,pts,w=8,base=(101,71,39),top=(191,153,93)):
    line(im,pts,tuple(int(v*.65) for v in base),w+4);line(im,pts,base,w);line(im,[(x-1,y-1) for x,y in pts],top,max(2,w//3))
def foldline(im,p,col=(130,95,60),w=3):
    line(im,[(x+1,y+2) for x,y in p],(242,221,178,160),w);line(im,p,col,w)
def panel(im,p,c,edge=(132,95,56),noise=16):
    layer(im,p,c,noise,vertical=13);line(im,p+[p[0]],edge,3)
def render_env(t):
    im=Image.new("RGBA",(W,H))
    if t==1:
        # Old half-folded note, distinct compact silhouette and natural paper edges.
        p=roughrect(122,141,776,458,5);panel(im,p,(208,180,134),noise=19)
        panel(im,[(129,149),(770,147),(748,310),(149,317)],(228,207,166),noise=20)
        foldline(im,[(146,313),(751,306)],(146,110,69),4)
        cord(im,[(448,146),(447,221),(453,313),(450,456)],7)
        cord(im,[(446,303),(421,281),(407,291),(435,312),(451,302),(473,282),(485,291),(468,313),(450,302),(432,339)],7)
    elif t in (2,3,4):
        x0,y0,x1,y1=(86,100,813,502) if t==2 else (69,83,830,517) if t==3 else (57,72,842,526)
        midx,midy=(x0+x1)//2,291
        color={2:(224,202,158),3:(207,169,107),4:(241,219,166)}[t]
        edge={2:(146,111,74),3:(126,78,34),4:(156,117,53)}[t]
        p=roughrect(x0,y0,x1,y1,2 if t==2 else 1); panel(im,p,tuple(v-18 for v in color),edge,noise=17)
        # Thick glued overlaps/readable front fold
        panel(im,[(x0+4,y1-4),(x0+4,y0+13),(midx,midy),(x1-4,y0+13),(x1-4,y1-4)],color,edge,noise=19)
        panel(im,[(x0+4,y1-5),(midx,midy-8),(x1-4,y1-5)],tuple(min(255,v+6) for v in color),edge,noise=17)
        panel(im,[(x0+5,y0+4),(x1-5,y0+4),(x1-17,y0+20),(midx,midy+43),(x0+17,y0+20)],tuple(min(255,v+14) for v in color),edge,noise=17)
        if t==2: seal(im,midx,midy+39,44,(130,49,34),"cross")
        if t==3:
            for dx in [-15,15]: cord(im,[(midx+dx,y0+5),(midx+dx+3,midy),(midx+dx-4,y1-5)],7)
            seal(im,midx,midy+33,67,(151,28,29),"scale")
        if t==4:
            # Gold border behind ribbon; generic ornament, no flags or script.
            d=ImageDraw.Draw(im)
            for i in [12,17,26]:d.rounded_rectangle((x0+i,y0+i,x1-i,y1-i),radius=4,outline=(172,120,45) if i!=17 else (255,225,148),width=3)
            for sx in [-1,1]:
                ribbon=[(midx,midy+20),(midx+sx*38,midy+30),(midx+sx*94,y1-12),(midx+sx*63,y1-35),(midx+sx*43,y1-3)]
                panel(im,ribbon,(143,48,33),(102,35,23),noise=7)
            seal(im,midx,midy+29,78,(161,93,27),"crown")
    else:
        # Diplomatic scroll, broad central scroll body, twin seals in contrast.
        x0,y0,x1,y1=73,133,825,461
        panel(im,[(96,142),(812,142),(831,164),(831,444),(811,462),(96,462),(73,442),(73,163)],(221,194,143),(140,92,47),noise=19)
        d=ImageDraw.Draw(im)
        for x in [94,808]:
            d.rounded_rectangle((x-34,111,x+34,481),radius=33,fill=(137,92,48),outline=(91,57,31),width=3)
            d.rounded_rectangle((x-28,114,x+24,476),radius=25,fill=(211,179,128),outline=(154,112,68),width=4)
            d.line((x-18,139,x-18,453),fill=(243,218,174),width=9);d.arc((x-23,113,x+23,159),0,180,fill=(248,225,178),width=4)
            d.arc((x-23,437,x+23,479),180,360,fill=(148,100,58),width=4)
        for x in [370,529]: cord(im,[(x,145),(x+3,225),(x,299),(x-2,457)],12)
        seal(im,370,318,65,(145,31,31),"star");seal(im,529,318,65,(44,67,112),"star")
    im.save(OUT/f"env_{t}.png",optimize=True)
def paper(t):
    size=(1200,1500); w,h=size
    palettes=[(229,211,173),(241,226,191),(233,211,164),(248,232,193),(237,220,180)]
    im=tex(size,palettes[t-1],noise=5,edge=25,vertical=2)
    d=ImageDraw.Draw(im)
    col=(149,99,45) if t>=3 else (169,129,77)
    # Outer decoration within 70px margins, central 86% in both dimensions.
    if t>=2:
        d.rectangle((22,22,w-23,h-23),outline=col,width=2)
    if t>=3:
        d.rectangle((34,34,w-35,h-35),outline=(190,145,75),width=2)
        for sx in [1,-1]:
            for sy in [1,-1]:
                x=40 if sx==1 else w-41;y=38 if sy==1 else h-39
                pts=[(x,y+sy*35),(x,y),(x+sx*35,y),(x+sx*29,y+sy*7),(x+sx*7,y+sy*7),(x+sx*7,y+sy*29)]
                d.line(pts,fill=col,width=3)
    if t==4:
        d.rectangle((46,46,w-47,h-47),outline=(204,150,59),width=3)
        for x,y in [(52,52),(w-52,52),(52,h-52),(w-52,h-52)]:
            d.polygon([(x-8,y),(x,y-8),(x+8,y),(x,y+8)],fill=(183,126,38))
    if t==5:
        d.rectangle((44,44,w-45,h-45),outline=(89,100,119),width=3)
        d.line((7,7,7,h-7),fill=(196,156,91),width=2);d.line((w-7,7,w-7,h-7),fill=(196,156,91),width=2)
    im.convert("RGB").save(OUT/f"paper_{t}.webp",quality=92,method=6)
if __name__=="__main__":
    for i in range(1,6):render_env(i);paper(i)
    print("mail art",[(p.name,p.stat().st_size) for p in sorted(OUT.glob("*"))])
