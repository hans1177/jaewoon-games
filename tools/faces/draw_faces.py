from PIL import Image, ImageDraw
import sys,os
OUT=sys.argv[1]
S=1024
# region: eye shape (h ratio, tilt), brow thickness, nose, lip
R={
 'eastasia': dict(eh=0.42,tilt=0.06,brow=10,bcol=(30,24,22),iris=(40,30,26),nose=0.55,lip=(150,80,70)),
 'europe':   dict(eh=0.62,tilt=0.0, brow=12,bcol=(70,48,34),iris=(70,90,110),nose=0.75,lip=(160,80,72)),
 'mideast':  dict(eh=0.60,tilt=0.02,brow=16,bcol=(28,22,20),iris=(50,36,28),nose=0.85,lip=(130,70,62)),
 'southafrica':dict(eh=0.62,tilt=0.0,brow=14,bcol=(24,20,18),iris=(40,28,22),nose=0.8,lip=(110,58,52)),
}
def face(region,sex,expr):
    p=R[region]
    im=Image.new('RGBA',(S,S),(0,0,0,0)); d=ImageDraw.Draw(im)
    cy=int(S*0.47); ex=int(S*0.19); ew=int(S*0.13); eh=int(ew*p['eh'])
    for sgn in (-1,1):
        cx=S//2+sgn*ex
        t=int(p['tilt']*S)*sgn*-1 if False else 0
        # eye white
        d.ellipse([cx-ew//2,cy-eh//2,cx+ew//2,cy+eh//2],fill=(246,240,232,255),outline=(40,30,26,255),width=8)
        # iris
        ir=int(eh*0.48)
        d.ellipse([cx-ir,cy-ir+2,cx+ir,cy+ir+2],fill=p['iris']+(255,))
        d.ellipse([cx-ir//2,cy-ir//2+2,cx+ir//2,cy+ir//2+2],fill=(16,12,10,255))
        d.ellipse([cx+ir//4,cy-ir//2,cx+ir//4+ir//3,cy-ir//2+ir//3],fill=(255,255,255,230))
        # upper lid line (east asia: slight epicanthic)
        d.arc([cx-ew//2,cy-eh//2-4,cx+ew//2,cy+eh//2+4],200,340,fill=(30,22,20,255),width=12)
        # lashes for female
        if sex=='f':
            d.line([cx+sgn*ew//2,cy-eh//4,cx+sgn*(ew//2+22),cy-eh//2-10],fill=(30,22,20,255),width=8)
        # brow
        by=cy-eh//2-int(S*0.07)
        bw=p['brow']+(0 if sex=='m' else -4)
        x0,x1=cx-ew//2-10,cx+ew//2+10
        if sgn<0: pts=[(x0,by+14),(x1,by-6)]
        else: pts=[(x0,by-6),(x1,by+14)]
        if expr=='smile': pts=[(a,b-6) for a,b in pts]
        d.line(pts,fill=p['bcol']+(255,),width=int(bw*2.2))
    # nose hint
    ny=int(S*0.60); nw=int(S*0.035*p['nose'])
    d.arc([S//2-nw-18,ny-20,S//2+nw+18,ny+24],20,160,fill=(150,100,80,200),width=8)
    # mouth
    my=int(S*0.70); mw=int(S*(0.10 if sex=='m' else 0.085))
    if expr=='smile':
        d.arc([S//2-mw,my-40,S//2+mw,my+30],20,160,fill=p['lip']+(255,),width=14)
    else:
        d.line([S//2-mw*0.8,my,S//2+mw*0.8,my],fill=p['lip']+(255,),width=12)
    if sex=='f':
        d.ellipse([S//2-mw*0.45,my+4,S//2+mw*0.45,my+22],fill=p['lip']+(200,))
    return im.resize((256,256),Image.LANCZOS)
os.makedirs(OUT,exist_ok=True)
for region in R:
    for sex in 'mf':
        for expr in ('idle','smile'):
            face(region,sex,expr).save(f'{OUT}/face_{region}_{sex}_{expr}.png')
