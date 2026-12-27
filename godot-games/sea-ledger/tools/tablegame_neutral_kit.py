#!/usr/bin/env python3
"""Sea Ledger neutral tabletop UI kit. Procedural graphic drawing; source photo
materials are the project's existing CC0 one_wood/one_cloth textures.
Usage: python table_art.py --materials <folder holding original webp pair> --out <output folder>."""
import argparse, math, random
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
p=argparse.ArgumentParser();p.add_argument("--materials",type=Path,default=Path(__file__).resolve().parent);p.add_argument("--out",type=Path,default=Path(__file__).resolve().parent/"out/assets/tablegame");a=p.parse_args(); O=a.out; O.mkdir(parents=True,exist_ok=True)
rng=np.random.default_rng(20742)
def grad(size,top,bot,noise=0):
    w,h=size; y=np.linspace(0,1,h)[:,None,None]
    a=(np.array(top)*(1-y)+np.array(bot)*y).repeat(w,axis=1).astype(np.float32)
    if noise:
        n=np.asarray(Image.fromarray(rng.integers(0,256,(max(2,h//8),max(2,w//8)),dtype=np.uint8)).resize(size,Image.Resampling.BICUBIC),np.float32)/255-.5
        a+=n[...,None]*noise
    return Image.fromarray(np.uint8(np.clip(a,0,255))).convert("RGBA")
def photo_luma(name):
    i=Image.open(a.materials/name).convert("L")
    return np.asarray(i,dtype=np.float32)/255
def tiles(luma,w,h,scale=1):
    if scale!=1:
        z=Image.fromarray(np.uint8(luma*255)).resize((round(luma.shape[1]*scale),round(luma.shape[0]*scale)),Image.Resampling.BICUBIC)
        luma=np.asarray(z,dtype=np.float32)/255
    h0,w0=luma.shape; return np.tile(luma,(math.ceil(h/h0),math.ceil(w/w0)))[:h,:w]
def compass(d,cx,cy,r,line,fill,weak=None,w=2):
    for q in [.70,.91,1.03]: d.ellipse((cx-r*q,cy-r*q,cx+r*q,cy+r*q),outline=line,width=w)
    for i in range(8):
        a=i*math.pi/4;dx,dy=math.cos(a),math.sin(a);nx,ny=-dy,dx;L=r*(1.19 if i%2==0 else .78)
        q=(cx+dx*L,cy+dy*L)
        half=r*(.14 if i%2==0 else .09)
        for sig,m in [(-1,fill),(1,weak or fill)]:
            d.polygon([(cx,cy),q,(cx+dx*r*.17+nx*half*sig,cy+dy*r*.17+ny*half*sig)],fill=m)
    d.ellipse((cx-r*.11,cy-r*.11,cx+r*.11,cy+r*.11),outline=line,width=max(1,w))
def table():
    w,h=2560,1440
    wood=photo_luma("one_wood.webp"); cloth=photo_luma("one_cloth.webp")
    # A single narrow board grain rather than putting grey multi-board planks on tabletop rails.
    strip=wood[13:48,:]; z=Image.fromarray(np.uint8(strip*255)).resize((1536,106),Image.Resampling.BICUBIC); st=np.asarray(z,np.float32)/255
    x=tiles(st,w,h); side=tiles(st.T,w,h)
    yy,xx=np.mgrid[0:h,0:w]; dside=np.minimum(xx,w-1-xx); dh=np.minimum(yy,h-1-yy)
    grain=np.where(dside<dh,side,x)
    gl=(grain-.65)*45
    woodcol=np.array([71,42,25],np.float32)+gl[...,None]
    felt=tiles(cloth,w,h,1.0)
    fcol=np.array([25,65,65],np.float32)+(felt-felt.mean())[...,None]*46
    rim=68; edge=np.minimum(dside,dh)
    mask=edge>=rim
    arr=np.where(mask[...,None],fcol,woodcol)
    # Physically legible bevels; light is broad warm falloff, no object/flame drawn.
    bevel=np.where(edge<rim,4*np.exp(-abs(edge-8)/5)+8*np.exp(-abs(edge-42)/6)-15*np.exp(-abs(edge-61)/5),-7*np.exp(-abs(edge-rim)/15))
    light=17*np.exp(-(((xx-w*.5)/(w*.42))**2 + ((yy-h*.09)/(h*.54))**2))
    vignette=-9*((xx-w*.5)**2/(w*.72)**2+(yy-h*.5)**2/(h*.8)**2)
    arr+=bevel[...,None]+vignette[...,None]+light[...,None]*np.array([1,.68,.38])
    im=Image.fromarray(np.uint8(np.clip(arr,0,255))).convert("RGB")
    # Low-contrast compass printed into cloth; approximately 2.5% opacity.
    overlay=Image.new("RGBA",(w,h));d=ImageDraw.Draw(overlay)
    compass(d,w//2,h//2,int(h*.30),(190,158,105,20),(173,143,98,16),(120,114,86,10),3)
    im=Image.alpha_composite(im.convert("RGBA"),overlay)
    d=ImageDraw.Draw(im)
    for m,col,width in [(19,(103,64,36,255),2),(26,(53,28,15,255),2),(55,(128,80,41,255),3),(62,(46,27,15,255),3),(68,(18,29,27,255),2)]:
        d.rectangle((m,m,w-1-m,h-1-m),outline=col,width=width)
    im.convert("RGB").save(O/"table.webp",quality=92,method=6)
def card_frame(gold=False):
    w,h=512,712
    # Exactly 498*633=315234 pixels (86.47%) transparent clear art window.
    im=Image.new("RGBA",(w,h)); d=ImageDraw.Draw(im)
    edge=(161,112,40) if gold else (92,73,46)
    # Solid structural rim, no texture in aperture.
    d.rounded_rectangle((0,0,w-1,h-1),radius=7,fill=edge)
    d.rounded_rectangle((2,2,w-3,h-3),radius=6,fill=(237,195,104) if gold else (203,171,113))
    d.rounded_rectangle((4,4,w-5,h-5),radius=5,fill=(147,95,27) if gold else (120,91,53))
    # 72px actual name band, no inscription.
    band=grad((w-8,70),(249,233,192) if gold else (241,228,199),(213,183,117) if gold else (220,202,169),7)
    im.paste(band,(4,640))
    d=ImageDraw.Draw(im)
    d.line((4,640,w-5,640),fill=(250,217,142) if gold else (148,118,72),width=2)
    d.line((5,644,w-6,644),fill=(174,113,33) if gold else (200,166,108),width=1)
    d.line((9,705,w-10,705),fill=(150,106,45) if gold else (159,130,82),width=2)
    # Small ornament restricted to name plate side; preserve long-text space.
    for x in [15,w-16]:
        d.polygon([(x,666),(x+5,673),(x,680),(x-5,673)],fill=edge)
    im.paste((0,0,0,0),(7,7,505,640))
    im.save(O/("card_frame_gold.png" if gold else "card_frame.png"),optimize=True)
def card_back():
    w,h=512,712;im=Image.new("RGBA",(w,h));d=ImageDraw.Draw(im)
    d.rounded_rectangle((0,0,w-1,h-1),radius=22,fill=(76,52,27))
    d.rounded_rectangle((5,5,w-6,h-6),radius=17,fill=(181,135,59))
    d.rounded_rectangle((9,9,w-10,h-10),radius=15,fill=(26,42,62))
    d.rounded_rectangle((17,17,w-18,h-18),radius=12,outline=(221,180,93),width=2)
    # Pattern is precisely reflected in both axes.
    cx=(w-1)/2;cy=(h-1)/2
    pat=Image.new("RGBA",(w,h));q=ImageDraw.Draw(pat)
    compass(q,cx,cy,137,(207,165,81,255),(224,184,96,255),(154,108,48,255),3)
    for s in [-1,1]:
        for j in range(3):
            pts=[]
            for x in range(78,435):
                y=cy+s*(222+j*11+4*math.cos((x-cx)*math.pi/46));pts.append((x,y))
            q.line(pts,fill=(146,108,52,255),width=2)
    for sx in [-1,1]:
        for sy in [-1,1]:
            x=cx+sx*194;y=cy+sy*289
            q.polygon([(x,y-13),(x+9,y),(x,y+13),(x-9,y)],outline=(213,162,75,255),width=2)
            q.ellipse((x-2,y-2,x+2,y+2),fill=(226,189,112,255))
    im.alpha_composite(pat)
    # Mirror whole art for exact 180 and H/V symmetry while retaining thin ornaments.
    z=np.asarray(im).copy().astype(np.uint16)
    z=(z+z[:,::-1]+z[::-1,:]+z[::-1,::-1]+2)//4
    Image.fromarray(z.astype(np.uint8)).save(O/"card_back.png",optimize=True)
def candle():
    w,h=360,480; im=Image.new("RGBA",(w,h))
    d=ImageDraw.Draw(im)
    # The bottom-placed candle reserves upper transparent area for engine flame.
    # Brass plinth profile: oval foot, turned stem, saucer.
    for box,color in [((61,445,299,477),(77,49,18)),((64,438,296,472),(123,81,31)),((68,438,292,462),(185,130,50)),((90,441,270,458),(236,190,95)),((141,415,219,452),(108,66,25)),((145,410,215,446),(155,103,37)),((123,399,237,422),(113,72,24)),((126,397,234,415),(213,155,66)),((102,390,258,414),(93,55,17)),((107,388,253,405),(190,130,50))]:
        d.ellipse(box,fill=color)
    # Stem with unlit, gently melted ivory candle.
    d.rounded_rectangle((138,309,222,396),radius=7,fill=(181,160,118))
    d.rectangle((142,317,219,391),fill=(230,213,167));d.rectangle((147,319,158,390),fill=(249,239,199))
    d.ellipse((138,301,222,323),fill=(235,219,172),outline=(171,148,104),width=2)
    d.ellipse((147,306,213,320),fill=(222,203,152))
    d.polygon([(147,315),(157,315),(157,342),(151,354),(147,337)],fill=(247,233,192))
    d.polygon([(220,318),(210,318),(208,340),(214,345),(220,337)],fill=(198,175,129))
    d.line((180,319,180,298),fill=(57,44,28),width=5);d.point((180,298),fill=(45,36,25))
    # Surface lighting stays inside exact authored sprite silhouette.
    z=np.array(im).astype(np.float32); yy,xx=np.mgrid[0:h,0:w]
    brass=(yy>=388)&(z[:,:,0]>0)&(z[:,:,0]-z[:,:,2]>32)
    pol=11*np.sin(xx/22)+17*np.exp(-((xx-130)/20)**2)-10*np.exp(-((xx-218)/16)**2)
    wax=(yy>=301)&(yy<393)&(z[:,:,0]>158)
    shade=16*np.exp(-((xx-156)/14)**2)-18*np.exp(-((xx-213)/15)**2)
    z[:,:,:3]+=brass[...,None]*pol[...,None]+wax[...,None]*shade[...,None]
    Image.fromarray(np.uint8(np.clip(z,0,255))).save(O/"candle.png",optimize=True)
def chip(index):
    n=256;im=Image.new("RGBA",(n,n));cx=cy=(n-1)/2
    pal=[((94,65,27),(196,146,62),(235,204,124),(112,75,31)),((66,20,23),(134,36,44),(183,68,65),(72,28,24))][index-1]
    d=ImageDraw.Draw(im)
    if index==1:
        pts=[(cx+(108+3*math.cos(i*math.pi/10))*math.cos(i*math.pi/40),cy+(108+3*math.cos(i*math.pi/10))*math.sin(i*math.pi/40)) for i in range(80)]
        d.polygon(pts,fill=pal[0])
    else: d.ellipse((18,18,237,237),fill=pal[0])
    d.ellipse((23,23,232,232),fill=pal[1])
    d.ellipse((30,30,225,225),fill=pal[2])
    d.ellipse((42,42,213,213),fill=pal[1],outline=pal[3],width=3)
    if index==1:
        for j in range(22):
            aa=math.tau*j/22; d.line([(cx+math.cos(aa)*84,cy+math.sin(aa)*84),(cx+math.cos(aa)*95,cy+math.sin(aa)*95)],fill=pal[2],width=3)
    d.ellipse((84,84,172,172),outline=pal[3],width=3)
    # Two actual sewing holes mark these as buttons rather than currency.
    for x in (108,148):
        d.ellipse((x-10,cy-10,x+10,cy+10),fill=pal[3]);d.ellipse((x-6,cy-6,x+6,cy+6),fill=(27,22,17))
    # Low-contrast nacre / hand-finished material highlights and hairline wear.
    yy,xx=np.mgrid[0:n,0:n]; rr=np.sqrt((xx-cx)**2+(yy-cy)**2)
    z=np.array(im).astype(np.float32); ons=(z[:,:,3]>0)&((z[:,:,0]+z[:,:,1])>100)
    nse=np.asarray(Image.fromarray(rng.integers(0,255,(18,18),dtype=np.uint8)).resize((n,n),Image.Resampling.BICUBIC),np.float32)/255-.5
    light=12*np.exp(-(((xx-74)/65)**2+((yy-66)/47)**2))-9*np.exp(-(((xx-185)/70)**2+((yy-187)/75)**2))
    grain=5*nse+(2.2*np.sin(xx/14+np.sin(yy/12)) if index==1 else 1.8*np.sin(xx/4+np.sin(yy/29)))
    z[:,:,:3]+=(light+grain)[...,None]*ons[...,None]
    Image.fromarray(np.uint8(np.clip(z,0,255))).save(O/f"chip_{index}.png",optimize=True)
def album():
    w,h=720,1000
    im=Image.new("RGBA",(w,h));d=ImageDraw.Draw(im)
    d.rounded_rectangle((9,9,w-10,h-10),radius=20,fill=(93,57,30))
    d.rounded_rectangle((14,14,w-15,h-15),radius=17,fill=(173,121,58))
    d.rounded_rectangle((25,25,w-26,h-26),radius=15,fill=(209,175,111))
    pg=grad((w-65,h-65),(241,222,176),(225,202,151),8);im.paste(pg,(32,32))
    d=ImageDraw.Draw(im)
    for k in [43,49]: d.rounded_rectangle((k,k,w-k-1,h-k-1),radius=8,outline=(175,126,59),width=2)
    for sx in [-1,1]:
        for sy in [-1,1]:
            x=56 if sx==1 else w-56;y=56 if sy==1 else h-56
            d.line([(x,y+sy*32),(x,y),(x+sx*32,y)],fill=(128,82,38),width=3)
            d.polygon([(x+sx*8,y+sy*8),(x+sx*19,y+sy*8),(x+sx*8,y+sy*19)],fill=(177,135,63))
    im.save(O/"album.png",optimize=True)
def line_icon(theme):
    w,h=2400,160; im=Image.new("RGBA",(w,h)); d=ImageDraw.Draw(im)
    if theme=="year":
        # A thin, restrained flowing time-river, warm parchment/gold edge.
        pts=[(x,80+10*math.sin(x/150)+4*math.sin(x/54)) for x in range(80,w-80,5)]
        d.line(pts,fill=(90,59,33),width=42); d.line(pts,fill=(124,147,141),width=32);d.line(pts,fill=(181,195,177),width=4)
        for i in range(1,11): x=80+(w-160)*i/11;y=80+10*math.sin(x/150)+4*math.sin(x/54);d.ellipse((x-6,y-6,x+6,y+6),fill=(229,197,119))
    elif theme=="size":
        d.line((90,80,w-90,80),fill=(108,98,64),width=5)
        for i in range(11):
            x=100+(w-200)*i/10;y=80;k=11+3.8*i
            d.ellipse((x-k*.48,y-k*.55,x+k*.48,y+k*.7),fill=(194,169,108),outline=(101,79,42),width=2)
            for j in range(4):
                a=(j-1.5)*k*.38;cx=x+a;cy=y-k*.7-abs(j-1.5)*1.5;r=k*.16
                d.ellipse((cx-r,cy-r,cx+r,cy+r),fill=(199,177,119),outline=(118,91,52),width=1)
    else:
        d.line((80,80,w-80,80),fill=(106,153,151),width=9)
        for i in range(0,13):
            x=80+(w-160)*i/12
            d.line((x,64 if i%3 else 49,x,96 if i%3 else 111),fill=(207,174,105),width=4)
        for x in [100,w-100]:
            compass(d,x,80,40,(202,175,111),(198,173,107),(127,119,74),2)
    im.save(O/f"line_{theme}.png",optimize=True)
if __name__=="__main__":
    table();card_frame();card_frame(True);card_back();candle();chip(1);chip(2);album()
    for t in ("year","size","lat"):line_icon(t)
    print([(f.name,f.stat().st_size) for f in sorted(O.glob("*"))])
