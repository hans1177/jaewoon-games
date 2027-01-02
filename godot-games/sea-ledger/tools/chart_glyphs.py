#!/usr/bin/env python3
"""해도에 찍는 산·숲·모래 언덕 그림(잉크 손그림풍). 화면에서 늘 같은 크기로 그려 확대해도 또렷하다. 사용: python3 chart_glyphs.py <프로젝트 폴더>"""
import sys,numpy as np
from PIL import Image,ImageDraw,ImageFilter
G=sys.argv[1]; C=128; K=6; A=Image.new('RGBA',(C*4,C*3)); INK=(74,48,26); PAPER=(240,216,168); SH=(196,158,104)
def cell(kind,v):
    r=np.random.default_rng(100*kind+v); im=Image.new('RGBA',(C*K,C*K)); d=ImageDraw.Draw(im); s=K
    ln=lambda P,w,c=INK,a=255:d.line([(x*s,y*s) for x,y in P],fill=(*c,a),width=max(1,int(w*s)),joint='curve')
    def wob(a,b,n,am): t=np.linspace(0,1,n)[:,None]; P=np.array(a)*(1-t)+np.array(b)*t; P[1:-1]+=r.normal(0,am,(n-2,2)); return [tuple(p) for p in P]
    if kind==0:
        base=112
        for (px,ph,wl,wr) in ([(38,46,30,26),(88,58,26,30),(62,16,44,46)] if v%2 else [(92,50,26,26),(56,14,46,50)]):
            pk=(px+r.uniform(-3,3),ph+r.uniform(-4,4)); L=wob(pk,(px-wl,base),9,1.7); R=wob(pk,(px+wr,base),9,1.7); d.polygon([(x*s,y*s) for x,y in L[::-1]+R],fill=(*PAPER,255)); ridge=wob(pk,(px+r.uniform(-6,5),base-8),8,2.4); d.polygon([(x*s,y*s) for x,y in ridge+R[::-1]],fill=(*SH,150))
            for i in range(17):   # 오른쪽 비탈 빗금
                t=(i+1.2)/18; k=t*7; a=np.array(ridge[int(k)])*(1-k%1)+np.array(ridge[min(7,int(k)+1)])*(k%1); k=t*8; b=np.array(R[int(k)])*(1-k%1)+np.array(R[min(8,int(k)+1)])*(k%1); e=a+(b-a)*r.uniform(.55,.95); ln([tuple(a),tuple((a+e)/2+[r.uniform(-1,1),2.5]),tuple(e+[0,5.5])],.75,a=205)
            for i in range(5): t=r.uniform(.25,.85); k=t*8; a=np.array(L[int(k)]); ln([tuple(a+[3,1]),tuple(a+[9+6*t,9])],.6,a=130)
            ln(ridge,1.0,a=215); ln(L,1.7); ln(R,1.7)
    elif kind==1:
        for (x,y,h) in sorted([(30,104,46),(62,112,62),(94,106,50)] if v%2 else [(44,110,60),(82,106,50)],key=lambda q:q[1]):
            if v<2:   # 침엽수
                ln([(x,y),(x,y-h*.3)],2.2)
                for i in range(5): t=i/5; w=h*.30*(1-t*.78); yy=y-h*.18-h*.80*t*.82; T=[(x-w,yy+r.uniform(-1,1)),(x-w*.4,yy-h*.10),(x,yy-h*.25),(x+w*.4,yy-h*.10),(x+w,yy+r.uniform(-1,1)),(x+w*.3,yy+2.4),(x-w*.3,yy+2.4)]; d.polygon([(a*s,b*s) for a,b in T],fill=(142,146,92,255)); d.polygon([(a*s,b*s) for a,b in T[2:6]+[(x,yy+2)]],fill=(104,112,66,255)); ln(T+[T[0]],.8)
            else:   # 활엽수
                ln([(x,y),(x+r.uniform(-1,1),y-h*.42)],2.4)
                for i in range(9): a=r.uniform(0,6.28); q=(x+np.cos(a)*h*.17,y-h*.62+np.sin(a)*h*.13); rr=h*.17; d.ellipse([(q[0]-rr)*s,(q[1]-rr)*s,(q[0]+rr)*s,(q[1]+rr)*s],fill=(150,152,92,255),outline=(*INK,200),width=int(.8*s))
                d.ellipse([(x-h*.2)*s,(y-h*.80)*s,(x+h*.2)*s,(y-h*.44)*s],fill=(150,152,92,255))
                for i in range(12): a=r.uniform(-.6,1.9); q=(x+np.cos(a)*h*r.uniform(.05,.24),y-h*.60+np.sin(a)*h*.15); ln([q,(q[0]+3,q[1]+2)],.8,(96,102,58))
    else:
        for i in range(3+v%2): x0=r.uniform(6,48); y=84+i*11; w=r.uniform(42,70); t=np.linspace(0,1,14); P=[(x0+w*u,y-np.sin(u**.75*np.pi)*r.uniform(8,10)) for u in t]; ln(P,1.0,(150,112,66),210); [ln([P[k],(P[k][0]+4,P[k][1]+5)],.6,(168,130,80),150) for k in range(7,13)]
    return im.resize((C,C),Image.LANCZOS)
for k in range(3):
    for v in range(4): A.alpha_composite(cell(k,v),(v*C,k*C))
A.save(G+'/assets/ui/chart/chart_glyphs.png',optimize=True)
