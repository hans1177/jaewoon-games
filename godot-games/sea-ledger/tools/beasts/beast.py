#!/usr/bin/env python3
"""네발 짐승 제작기(뼈대 Q). 종마다 숫자만 바꿔 몸·털·뼈대·동작을 한 번에 만든다. 외부 모델·유료 자료 없음(전부 이 코드가 만든 모양).
몸 = 근육 덩이(둥근 원뿔·타원체)를 매끄럽게 붙인 거리장 → 표면 추출 → 줄이기. 뼈 무게 = 각 덩이까지의 거리. 털 = 셸 셰이더(beast_fur.gdshader)가 자리·길이·결 방향을 읽는다.
사용: python3 beast.py <종> <출력 폴더>"""
import json,struct,sys,os
import numpy as np
from skimage.measure import marching_cubes
import fast_simplification as fs
from scipy.interpolate import Akima1DInterpolator,PchipInterpolator
V=lambda *a:np.array(a,float)
nrm=lambda v:v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-9)
def rx(a): c,s=np.cos(a),np.sin(a); return np.array([[1,0,0],[0,c,-s],[0,s,c]])
def ry(a): c,s=np.cos(a),np.sin(a); return np.array([[c,0,s],[0,1,0],[-s,0,c]])
def rz(a): c,s=np.cos(a),np.sin(a); return np.array([[c,-s,0],[s,c,0],[0,0,1]])
def align(a,b):
    a,b=nrm(a),nrm(b); v=np.cross(a,b); c=a@b
    if c<-.9999: return rx(np.pi)
    K=np.array([[0,-v[2],v[1]],[v[2],0,-v[0]],[-v[1],v[0],0]]); return np.eye(3)+K+K@K/(1+c)
def quat(m):
    t=np.trace(m)
    if t>0: s=np.sqrt(t+1)*2; q=[(m[2,1]-m[1,2])/s,(m[0,2]-m[2,0])/s,(m[1,0]-m[0,1])/s,.25*s]
    else:
        i=int(np.argmax(np.diag(m))); j,k=(i+1)%3,(i+2)%3; s=np.sqrt(max(1e-12,1+m[i,i]-m[j,j]-m[k,k]))*2; q=[0]*4; q[i]=.25*s; q[j]=(m[j,i]+m[i,j])/s; q[k]=(m[k,i]+m[i,k])/s; q[3]=(m[k,j]-m[j,k])/s
    return np.array(q)
def noise(p,f,seed=0):   # 값 잡음(3차원)
    q=p*f+seed*17.3; i=np.floor(q).astype(int); u=q-i; u=u*u*(3-2*u); h=lambda a,b,c:np.modf(np.abs(np.sin(a*12.9898+b*78.233+c*37.719)*43758.5453))[0]; o=0
    for dx in(0,1):
        for dy in(0,1):
            for dz in(0,1): o=o+h(i[:,0]+dx,i[:,1]+dy,i[:,2]+dz)*np.where(dx,u[:,0],1-u[:,0])*np.where(dy,u[:,1],1-u[:,1])*np.where(dz,u[:,2],1-u[:,2])
    return o
sm=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))

# ---------- 종별 숫자(미터) ----------
WOLF=dict(name='wolf',scale=1.,leg=1.,thick=1.,neck=.70,head=1.16,muzzle=.95,ear=.80,tail=1.,belly=1.,fur=1.12,mane=1.25,tris=9000,flop=0.,claw=1.,mw=1.,round=0.,tailfur=1.,tusk=0.,hump=0.,chest=1.,hp=0.,coat='wolf',speed=(1.0,3.0,8.6))
SPEC={'wolf':dict(WOLF,ref='wolf',scale=1.,thick=1.10,head=1.10,ear=.92,mane=1.7,tailfur=1.5),'dog':dict(WOLF,name='dog',scale=.86,muzzle=.90,ear=.85,tail=.9,fur=.60,mane=.5,flop=1.,coat='dog'),
 'fox':dict(WOLF,name='fox',ref='fox',scale=.47,thick=1.0,head=1.18,mw=.80,ear=1.30,tailfur=2.3,fur=1.1,mane=1.2,coat='fox'),
 'bear':dict(WOLF,name='bear',ref='bear',scale=1.22,thick=1.62,head=1.42,mw=1.22,ear=.66,round=1.,tailfur=.7,belly=1.15,fur=1.25,mane=.8,hump=1.,claw=1.7,coat='bear'),
 'tiger':dict(WOLF,name='tiger',ref='tiger',scale=1.16,thick=1.34,head=1.30,mw=1.30,ear=.62,round=1.,tailfur=.40,fur=.42,mane=.9,coat='tiger'),
 'lion':dict(WOLF,name='lion',ref='lion',scale=1.20,thick=1.36,head=1.36,mw=1.30,ear=.52,round=1.,tailfur=.34,fur=.40,mane=6.5,coat='lion'),
 'jaguar':dict(WOLF,name='jaguar',ref='jaguar',scale=.86,thick=1.34,head=1.28,mw=1.34,ear=.56,round=1.,tailfur=.42,fur=.36,mane=.7,coat='leopard'),
 'boar':dict(WOLF,name='boar',ref='boar',scale=.95,thick=1.44,head=1.55,mw=1.10,ear=.80,tailfur=.35,fur=1.0,mane=1.5,hump=1.,tusk=1.,claw=.0,coat='boar')}

HOOF=dict(hoof=1,claw=0.,tailr=.55,earside=1.,fur=.30,mane=.6,tailfur=.5,round=0.,coat='hoof')
SPEC.update({
 'cat':dict(WOLF,name='cat',ref='cat',scale=.43,thick=1.22,head=.98,mw=1.05,ear=.92,fur=.62,mane=.8,tailfur=.55,tailr=.95,reach=1.5,coat='cat',stand=(-.055,-.030)),
 'dog':dict(WOLF,name='dog',ref='dog',scale=.86,thick=.98,head=1.02,mw=1.02,ear=.95,flop=1.,fur=.42,mane=.6,tailfur=1.1,tailr=.8,reach=1.45,coat='dog',stand=(0,-.06)),
 'cow':dict(WOLF,**dict(HOOF,name='cow',ref='cow',scale=1.90,thick=1.04,head=.92,mw=1.30,ear=1.05,horn='cow',udder=1.,tailr=.30,tailfur=1.0,reach=1.85)),
 'goat':dict(WOLF,**dict(HOOF,name='goat',ref='goat',scale=1.06,thick=.92,head=.98,mw=1.02,ear=1.0,horn='goat',udder=.55,beard=1.,reach=1.65,fur=.72,mane=.9,tailfur=.9,stand=(-.09,-.05))),
 'sheep':dict(WOLF,**dict(HOOF,name='sheep',ref='sheep',scale=1.10,thick=.92,head=1.02,mw=1.02,ear=.95,fur=1.35,mane=1.0,tailfur=1.1,tailr=1.0,wool=1.,reach=1.70,stand=(-.11,-.06)))})

# --- 자동 치수(auto.py)로 만드는 종: 머리·꼬리만 손으로 찍고 몸통·다리·굵기는 그림에서 잰다. front = 가까운 앞다리가 몇 번째인가
W_=lambda name,**k:dict(WOLF,name=name,ref=name,auto=1,**k)
SPEC.update({
 'pig':W_('pig',**dict(HOOF,fur=.16,mane=.3,tailfur=.2,tailr=.42,earside=0,flop=1.,ear=1.25,mw=1.35)),
 'horse':W_('horse',**dict(HOOF,earside=0,ear=.72,fur=.16,mane=3.0,tailfur=3.2,tailr=.42,mw=1.05,reach=1.45)),
 'ox':W_('ox',**dict(HOOF,ear=1.0,fur=.26,tailr=.28,mw=1.30,reach=1.85,horn=dict(p=[(236,86),(222,70),(208,48),(204,22)],r=.030,out=.17))),
 'deer':W_('deer',**dict(HOOF,ear=1.15,fur=.34,mane=1.8,tailfur=.6,tailr=.6,reach=1.6,horn=dict(p=[(368,142),(392,122),(420,108),(450,92),(480,74),(506,62)],r=.017,out=.36,tine=[[(362,140),(335,122),(310,92)],[(374,136),(362,112),(355,75)],[(404,116),(394,88),(390,50)],[(434,101),(434,68),(436,32)],[(462,85),(462,58),(462,32)],[(482,73),(486,50),(486,26)],[(496,66),(508,52),(510,40)]]))),
 'moose':W_('moose',**dict(HOOF,ear=1.05,fur=.42,mane=1.4,tailfur=.6,tailr=.6,mw=1.45,reach=1.75,dewlap=1.,horn=dict(p=[(352,112),(372,98),(394,78),(416,62)],r=.022,out=.50,palm=1,tine=[[(380,92),(376,66),(378,36)],[(392,80),(396,52),(400,26)],[(402,72),(412,48),(420,28)],[(410,66),(428,48),(438,32)],[(416,62),(438,52),(455,40)],[(356,110),(318,106),(290,84)],[(330,108),(312,98),(300,72)]]))),
 'bison':W_('bison',**dict(HOOF,ear=.7,fur=.95,mane=3.0,hump=1.,tailr=.26,tailfur=1.0,mw=1.5,reach=1.3,beard=1.,horn=dict(p=[(236,150),(242,128),(234,102),(222,82)],r=.034,out=.16))),
 'buffalo':W_('buffalo',**dict(HOOF,ear=1.25,fur=.12,mane=.4,tailr=.26,tailfur=.9,mw=1.35,reach=1.5,horn=dict(p=[(262,66),(300,82),(348,90),(392,72),(414,40),(414,20)],r=.040,out=.42))),
 'reindeer':W_('reindeer',**dict(HOOF,ear=.95,fur=.60,mane=2.2,tailfur=.6,tailr=.6,reach=1.5,horn=dict(p=[(346,144),(368,124),(392,106),(400,82),(388,50),(374,24)],r=.014,out=.30,tine=[[(350,142),(320,128),(290,126),(258,108)],[(300,127),(286,116),(284,98)],[(396,98),(414,82),(432,72)],[(398,72),(408,58),(408,42)],[(340,140),(334,104),(336,68)]]))),
 'zebra':W_('zebra',**dict(HOOF,earside=0,ear=.85,fur=.14,mane=2.4,tailfur=1.2,tailr=.30,reach=1.45)),
 'hyena':W_('hyena',front=1,ear=.95,round=1.,fur=.62,mane=1.9,tailfur=1.6,tailr=.8,coat='cat',mw=1.25),
 'cheetah':W_('cheetah',front=0,ear=.55,round=1.,fur=.26,mane=.8,tailfur=.55,tailr=1.0,coat='leopard',mw=1.15),
 'rabbit':W_('rabbit',front=0,ear=2.7,fur=.95,mane=.6,tailfur=1.4,tailr=1.5,coat='cat',mw=1.2)})


def rig(s):
    if s.get('auto'): autoset(s)
    L=s['leg']; J={}; P={}
    def j(n,p,v): J[n]=np.array(v,float); P[n]=p
    y=lambda h:h*L if h<.62 else h+.62*(L-1)
    j('root',None,(0,0,0)); j('pelvis','root',(0,y(.735),-.40)); j('spine1','pelvis',(0,y(.745),-.20)); j('spine2','spine1',(0,y(.750),.00)); j('chest','spine2',(0,y(.735),.19))
    n=s['neck']; c=J['chest']; j('neck1','chest',c+V(0,.055,.175)); j('neck2','neck1',J['neck1']+V(0,.085*n,.125*n)); j('head','neck2',J['neck2']+V(0,.085*n,.10*n)); m=s['muzzle']; h=J['head']
    k=s['head']; j('jaw','head',h+V(0,-.045,.045)*k); j('nose','head',h+V(0,-.052*m,.262*m)*k)
    t=J['pelvis']+V(0,.005,-.125); j('tail1','pelvis',t)
    for i in range(4): j('tail%d'%(i+2),'tail%d'%(i+1),t+(V(0,-.062,-.055)*(i+1)+V(0,-.004,.006)*(i+1)**2)*s['tail'])
    for sd,x in(('l',1),('r',-1)):
        j('ear_'+sd,'head',h+V(.042*x,.050,-.005)*s['head'])
        j('hip_'+sd,'pelvis',(.072*x,y(.690),-.405)); j('knee_'+sd,'hip_'+sd,(.095*x,y(.455),-.290)); j('hock_'+sd,'knee_'+sd,(.088*x,y(.235),-.500)); j('hpaw_'+sd,'hock_'+sd,(.088*x,y(.052),-.455)); j('htoe_'+sd,'hpaw_'+sd,(.088*x,y(.022),-.372))
        j('scap_'+sd,'chest',(.055*x,y(.770),.205)); j('shl_'+sd,'scap_'+sd,(.088*x,y(.590),.330)); j('elb_'+sd,'shl_'+sd,(.092*x,y(.430),.205)); j('wri_'+sd,'elb_'+sd,(.080*x,y(.150),.245)); j('fpaw_'+sd,'wri_'+sd,(.080*x,y(.048),.262)); j('ftoe_'+sd,'fpaw_'+sd,(.080*x,y(.022),.345))
    J={k:v*s['scale'] for k,v in J.items()}
    r=REF.get(s.get('ref'))
    if r:   # 시트의 옆모습에 관절을 맞춘다(좌우 폭은 그대로)
        x0=(r['chest'][0]+r['pelvis'][0])/2; at=lambda k:((r['g']-r[k][1])*r['m'],(x0-r[k][0])*r['m'])
        def put(n,k): J[n][1:]=at(k)
        for n in('pelvis','spine1','spine2','chest','neck1','neck2','head','nose','tail1','tail5'): put(n,n)
        for sd in 'lr':
            for a,b in(('ear','ear'),('hip','hip'),('knee','knee'),('hock','hock'),('hpaw','hpaw'),('htoe','htoe'),('scap','scap'),('shl','shl'),('elb','elb'),('wri','wri'),('fpaw','fpaw'),('ftoe','ftoe')): put(a+'_'+sd,b)
        for i in(2,3,4):
          if 'tail%d'%i in r: put('tail%d'%i,'tail%d'%i)
          else: k=(i-1)/4; J['tail%d'%i]=J['tail1']*(1-k)+J['tail5']*k-V(0,4*k*(1-k)*.10*np.linalg.norm(J['tail5']-J['tail1']),0)
        S=s['scale']; d=J['nose']-J['head']; s['muzzle']=np.linalg.norm(d)/(S*s['head']*.267); s['hp']=np.arctan2(-d[1],d[2])-np.arctan2(.052,.262); J['jaw']=J['head']+rx(s['hp'])@(V(0,-.045,.045)*S*s['head'])
        for q in('nose','pelvis','spine1','spine2','chest','neck1','neck2','head','tail1','tail2','tail3','tail4','tail5','jaw'): J[q][0]=0
        s['uv']=[x0/1000,1/(1000*r['m']),r['g']/500,1/(500*r['m'])]
    return J,P,list(J)

REF={
 'wolf':dict(m=.00200,g=503,nose=(85,178),eye=(163,122),ear=(212,92),head=(205,128),neck2=(268,150),neck1=(332,172),chest=(415,178),spine2=(515,180),spine1=(615,178),pelvis=(712,180),tail1=(778,170),tail5=(845,385),scap=(402,165),shl=(345,275),elb=(425,308),wri=(392,432),fpaw=(388,484),ftoe=(348,499),hip=(712,205),knee=(690,322),hock=(800,408),hpaw=(792,484),htoe=(752,499)),
 'bear':dict(m=.00240,g=500,tz=(530,632),nose=(100,222),eye=(173,172),ear=(258,112),head=(245,158),neck2=(295,172),neck1=(340,188),chest=(415,185),spine2=(525,195),spine1=(640,195),pelvis=(732,200),tail1=(825,195),tail5=(852,235),scap=(410,130),shl=(395,265),elb=(455,335),wri=(452,440),fpaw=(455,478),ftoe=(415,495),hip=(748,225),knee=(735,350),hock=(842,418),hpaw=(838,472),htoe=(782,494)),
 'tiger':dict(m=.00244,g=500,nose=(100,190),eye=(150,122),ear=(212,92),head=(212,132),neck2=(262,145),neck1=(315,165),chest=(400,190),spine2=(510,195),spine1=(620,192),pelvis=(710,205),tail1=(775,190),tail5=(940,430),scap=(380,168),shl=(322,290),elb=(385,338),wri=(345,440),fpaw=(335,478),ftoe=(290,495),hip=(722,230),knee=(655,340),hock=(805,405),hpaw=(792,478),htoe=(752,495)),
 'lion':dict(m=.00290,g=482,nose=(118,165),eye=(168,120),ear=(232,92),head=(215,135),neck2=(272,155),neck1=(330,172),chest=(420,190),spine2=(520,195),spine1=(630,192),pelvis=(712,195),tail1=(775,182),tail5=(920,395),scap=(400,168),shl=(330,280),elb=(402,335),wri=(355,425),fpaw=(352,460),ftoe=(308,476),hip=(730,215),knee=(690,325),hock=(818,398),hpaw=(815,456),htoe=(772,474)),
 'fox':dict(m=.00109,g=476,nose=(118,235),eye=(188,183),ear=(215,145),head=(250,175),neck2=(312,185),neck1=(368,192),chest=(462,185),spine2=(549,185),spine1=(627,182),pelvis=(688,180),tail1=(737,155),tail5=(925,408),scap=(448,155),shl=(372,262),elb=(431,295),wri=(385,392),fpaw=(372,455),ftoe=(332,470),hip=(692,195),knee=(640,262),hock=(779,337),hpaw=(776,447),htoe=(745,462)),
 'boar':dict(m=.00195,g=475,nose=(141,306),eye=(251,180),ear=(315,125),head=(305,190),neck2=(350,190),neck1=(400,190),chest=(480,180),spine2=(570,185),spine1=(667,192),pelvis=(745,205),tail1=(812,130),tail5=(855,369),scap=(470,145),shl=(431,245),elb=(470,312),wri=(463,408),fpaw=(450,455),ftoe=(423,468),hip=(757,215),knee=(715,290),hock=(823,361),hpaw=(820,447),htoe=(800,461)),
 'jaguar':dict(m=.00180,g=480,nose=(58,154),eye=(113,118),ear=(190,75),head=(172,110),neck2=(227,128),neck1=(290,152),chest=(376,168),spine2=(502,178),spine1=(612,175),pelvis=(700,185),tail1=(761,162),tail5=(949,384),scap=(369,140),shl=(314,248),elb=(384,298),wri=(345,408),fpaw=(337,456),ftoe=(298,472),hip=(716,200),knee=(662,306),hock=(800,369),hpaw=(792,456),htoe=(753,474)),
 'cat':dict(m=.00098,g=480,tz=(440,640),nose=(243,233),eye=(263,212),ear=(292,165),head=(287,207),neck2=(318,222),neck1=(355,240),chest=(405,258),spine2=(485,264),spine1=(570,260),pelvis=(655,248),tail1=(706,212),tail2=(735,165),tail3=(743,112),tail4=(728,62),tail5=(668,42),scap=(398,225),shl=(360,300),elb=(400,350),wri=(322,428),fpaw=(302,460),ftoe=(280,474),hip=(668,265),knee=(652,345),hock=(748,402),hpaw=(744,455),htoe=(722,474)),
 'dog':dict(m=.00167,g=480,tz=(400,560),nose=(174,108),eye=(236,72),ear=(284,46),head=(262,82),neck2=(290,115),neck1=(322,150),chest=(372,192),spine2=(450,196),spine1=(530,192),pelvis=(602,188),tail1=(645,172),tail5=(828,254),scap=(365,165),shl=(305,250),elb=(362,295),wri=(358,398),fpaw=(350,450),ftoe=(328,470),hip=(612,205),knee=(596,300),hock=(694,376),hpaw=(692,445),htoe=(668,468)),
 'cow':dict(m=.00333,g=480,tz=(455,650),nose=(162,158),eye=(228,102),ear=(272,78),head=(255,108),neck2=(298,132),neck1=(345,158),chest=(430,185),spine2=(530,188),spine1=(630,182),pelvis=(715,168),tail1=(782,118),tail2=(796,190),tail3=(808,250),tail4=(824,310),tail5=(840,360),scap=(405,130),shl=(372,245),elb=(436,290),wri=(416,375),fpaw=(416,442),ftoe=(396,466),hip=(725,195),knee=(735,290),hock=(790,375),hpaw=(802,442),htoe=(784,468)),
 'sheep':dict(m=.00187,g=480,tz=(440,680),nose=(186,118),eye=(256,66),ear=(292,55),head=(268,82),neck2=(305,115),neck1=(345,150),chest=(420,192),spine2=(520,202),spine1=(620,198),pelvis=(705,185),tail1=(765,158),tail5=(812,222),scap=(410,140),shl=(365,245),elb=(415,305),wri=(344,385),fpaw=(322,448),ftoe=(300,470),hip=(715,205),knee=(705,300),hock=(784,375),hpaw=(804,445),htoe=(786,470)),
 'goat':dict(m=.00203,g=480,tz=(440,620),nose=(216,140),eye=(272,92),ear=(303,72),head=(290,106),neck2=(325,132),neck1=(362,168),chest=(428,205),spine2=(512,218),spine1=(610,214),pelvis=(690,192),tail1=(735,158),tail5=(757,98),scap=(415,165),shl=(380,250),elb=(426,300),wri=(362,385),fpaw=(342,448),ftoe=(320,470),hip=(705,208),knee=(696,290),hock=(766,365),hpaw=(782,440),htoe=(760,470))}
HAND={
 'pig':dict(m=.00172,nose=(74,205),eye=(175,140),ear=(228,78),head=(215,132),neck2=(270,140),neck1=(325,150),tail1=(880,112),tail2=(902,100),tail3=(912,78),tail4=(894,54),tail5=(868,64)),
 'horse':dict(m=.00477,nose=(196,165),eye=(243,92),ear=(260,48),head=(268,96),neck2=(312,118),neck1=(358,162),tail1=(692,166),tail2=(722,205),tail3=(748,255),tail4=(775,305),tail5=(798,345)),
 'ox':dict(m=.00374,nose=(141,190),eye=(200,128),ear=(250,118),head=(232,130),neck2=(285,148),neck1=(340,172),tail1=(782,132),tail2=(815,215),tail3=(832,300),tail4=(845,360),tail5=(850,415)),
 'deer':dict(m=.00455,nose=(284,190),eye=(337,165),ear=(384,150),head=(358,166),neck2=(380,198),neck1=(408,228),tail1=(690,245),tail5=(700,278)),
 'moose':dict(m=.0054,nose=(248,192),eye=(310,140),ear=(346,96),head=(332,142),neck2=(370,162),neck1=(405,188),tail1=(716,208),tail5=(738,250)),
 'bison':dict(m=.0039,nose=(142,240),eye=(192,175),ear=(262,142),head=(225,168),neck2=(270,175),neck1=(320,180),tail1=(808,142),tail2=(835,178),tail3=(848,230),tail4=(855,280),tail5=(860,330)),
 'buffalo':dict(m=.00333,nose=(120,142),eye=(217,92),ear=(285,118),head=(245,108),neck2=(300,125),neck1=(355,145),tail1=(828,98),tail2=(858,170),tail3=(865,240),tail4=(872,300),tail5=(878,355)),
 'reindeer':dict(m=.00344,nose=(242,208),eye=(306,172),ear=(350,152),head=(328,172),neck2=(362,190),neck1=(398,208),tail1=(736,206),tail5=(752,248)),
 'zebra':dict(m=.00397,nose=(219,176),eye=(278,105),ear=(303,52),head=(298,106),neck2=(337,128),neck1=(378,168),tail1=(748,190),tail2=(765,240),tail3=(772,290),tail4=(776,335),tail5=(780,380)),
 'hyena':dict(m=.00202,nose=(184,138),eye=(235,106),ear=(288,62),head=(262,106),neck2=(305,122),neck1=(355,148),tail1=(752,215),tail5=(810,330)),
 'cheetah':dict(m=.0022,nose=(112,100),eye=(148,68),ear=(212,45),head=(185,82),neck2=(217,112),neck1=(256,142),tail1=(697,146),tail2=(728,240),tail3=(765,320),tail4=(820,375),tail5=(888,407)),
 'rabbit':dict(m=.00068,nose=(214,205),eye=(277,165),ear=(345,132),head=(305,172),neck2=(337,202),neck1=(362,232),tail1=(765,308),tail5=(785,320))}
CUT={'reindeer':[[(228,8),(450,8),(450,125),(374,130),(372,172),(352,152),(332,137),(290,141),(236,122)]],'rabbit':[[(296,8),(402,8),(402,105),(372,168),(338,146),(306,134),(296,80)]],'deer':[[(280,8),(530,8),(530,100),(408,168),(388,158),(368,146),(345,136),(322,139),(296,120)]],'moose':[[(225,8),(475,8),(475,60),(388,110),(366,118),(340,122),(312,122),(280,122),(225,95)]]}   # 귀가 길어 몸 모양을 해치는 종
CUTX={'bison':[[(204,60),(264,60),(264,166),(214,166)]],'buffalo':[[(270,12),(430,12),(430,45),(388,80),(300,90),(262,70)]]}
MARK={'bison':dict(g=478,scap=(462,109),shl=(440,254),elb=(487,322),wri=(487,391),fpaw=(494,442),ftoe=(477,465),hip=(775,182),knee=(769,282),hock=(834,354),hpaw=(844,427),htoe=(831,465),pelvis=(750,136),chest=(487,170),spine2=(575,170),spine1=(662,158),tz=(545,700),_leg=.052)}   # 털에 가려 자동으로 못 재는 종은 손으로
def autoset(s):   # 그림에서 잰 값을 종 숫자로
    import auto
    n=s['name']
    
    if n not in REF:
        try: REF[n]=auto.marks(outline(n)[1],dict(HAND[n]),s.get('front'),hoof=s.get('hoof',False))
        except BaseException:
            if n not in MARK: raise
            REF[n]=dict(HAND[n],_neck=[.2,.2],_cneck1=1.,_cneck2=1.)
        REF[n].update(MARK.get(n,{}))
    r=REF[n]; wh=(r['g']-r['scap'][1])*r['m']; s['scale']=S=wh/.67; s['thick']=float(np.clip(r['_leg']/(.0255*S),.62,1.55)); d=np.hypot(r['nose'][0]-r['head'][0],r['nose'][1]-r['head'][1])*r['m']; s['head']=float(np.clip(d/(S*.255),.5,1.9)); s['nr']=r['_neck']; s['nc']=(r['_cneck1'],r['_cneck2']); s['auto']=0; s['slice']=1; print(n,'어깨 높이 %.2f 다리 %.3f 머리 %.2f 굵기 %.2f'%(wh,r['_leg'],s['head'],s['thick'])); return s
# ---------- 거리장 ----------
def cone(p,a,b,ra,rb):   # 굵기가 변하는 둥근 막대
    d=b-a; t=np.clip((p-a)@d/(d@d),0,1); t=t if ra==rb else np.clip(t+0*(ra-rb),0,1); return np.linalg.norm(p-a-t[:,None]*d,axis=1)-(ra+(rb-ra)*(t*t*(3-2*t)))
def egg(p,c,r,R=None):   # 타원체
    q=p-c; q=q@R if R is not None else q; r=np.array(r,float); k0=np.linalg.norm(q/r,axis=1); k1=np.linalg.norm(q/(r*r),axis=1); return k0*(k0-1)/np.maximum(k1,1e-9)
def smax(a,b,k): return -smin(-a,-b,k)
def smin(a,b,k): h=np.clip(.5+.5*(b-a)/k,0,1); return b+(a-b)*h-k*h*(1-h)

SHEETS={}
def outline(name):   # 시트에서 몸만 오려 낸 가림막(1000×500 눈금)
    from PIL import Image
    from scipy import ndimage as nd
    im=np.array(Image.open(SHEETS.get(name,os.path.join(os.path.dirname(os.path.abspath(__file__)),'ref',name+'.png'))).convert('RGB')).astype(float); im=im[:im.shape[0]//2]
    bg=np.median(np.concatenate([im[:18].reshape(-1,3),im[:, :14].reshape(-1,3),im[:,-14:].reshape(-1,3)]),0); d=np.abs(im-bg).max(2); sat=im.max(2)-im.min(2)
    # 밝은 회색 배경에서는 옅은 털도 배경 편차로 분리한다.
    if im.shape[1]<=512 and 180<bg.mean()<235 and np.ptp(bg)<10:
        fg=nd.binary_closing(np.pad(d>18,4),iterations=4)[4:-4,4:-4]
    else:
        fg=nd.binary_opening((d>34)|(sat>30),iterations=1)
    fg=nd.binary_closing(np.pad(fg,20),iterations=9)[20:-20,20:-20] if name in('zebra','reindeer','sheep') else fg; fg=nd.binary_fill_holes(fg) if name in('reindeer','sheep') else fg; lb,n=nd.label(fg)
    if not n: raise SystemExit(f'{name}: 동물 윤곽이 없습니다')
    big=1+np.argmax(nd.sum(fg,lb,range(1,n+1))); fg=lb==big; ho=nd.binary_fill_holes(fg)&~fg; hl,hn=nd.label(ho); sz=nd.sum(ho,hl,range(1,hn+1)) if hn else []; fg=fg|np.isin(hl,[i+1 for i,a_ in enumerate(sz) if a_<fg.size*.0025]); return im,fg   # 다리 사이 빈 곳은 채우지 않는다
def polymask(n,shape,horn=False):   # 그림에서 뺄 자리: 귀(몸 모양에서), 뿔(무늬에서)
    from PIL import Image,ImageDraw
    h,w=shape; im=Image.new('1',(w,h)); d=ImageDraw.Draw(im); f=lambda P:[(x*w/1000,y*h/500) for x,y in P]
    for P in CUT.get(n,[]): d.polygon(f(P),fill=1)
    if horn:
        for P in CUTX.get(n,[]): d.polygon(f(P),fill=1)
        hn=SPEC[n].get('horn') if n in SPEC else None
        if isinstance(hn,dict):
            for P in [hn['p']]+hn.get('tine',[]): d.line(f(P),fill=1,width=int(w*(.034 if hn.get('palm') else .020)),joint='curve')
    return np.array(im)
def silhouette(n):   # 옆모습 안팎 거리(눈금 단위, 밖이 +)
    from scipy import ndimage as nd
    if n in _SIL: return _SIL[n]
    _,fg=outline(n); fg=fg&~polymask(n,fg.shape); g=nd.zoom(fg.astype(float),(500/fg.shape[0],1000/fg.shape[1]),order=1)>.5; g=nd.binary_opening(g,iterations=2); 
    r=REF.get(n)
    if r and ('_leg' in r or n in SLICED):   # 반대쪽 다리는 지운다: 배선 아래는 가까운 다리 둘레만 남긴다
        yy,xx=np.mgrid[0:500,0:1000]; a,b_=r.get('tz',(r['elb'][0]+38,r['knee'][0]-22)); xs=np.linspace(a+.12*(b_-a),b_-.12*(b_-a),15); ys=[]
        for x in xs: c=np.where(g[:,int(x)])[0]; q=np.split(c,np.where(np.diff(c)>2)[0]+1)[0] if len(c) else [r['elb'][1]]; ys.append(q[-1])
        ys=np.array(ys,float); ok=ys<=np.median(ys[4:11])+9; ok[6:9]=True; bl=np.interp(xx,xs[ok],np.minimum(ys[ok],np.median(ys[4:11])+9)); L=max(6.,r['_leg']/r['m']) if '_leg' in r else 13.; near=np.zeros(g.shape,bool); P2=np.stack([xx,yy],-1).astype(float)
        for ch in(('shl','elb','wri','fpaw','ftoe'),('hip','knee','hock','hpaw','htoe')):
            for i in range(4): p,q=np.array(r[ch[i]],float),np.array(r[ch[i+1]],float); d_=q-p; t=np.clip(((P2-p)@d_)/(d_@d_),0,1); ra,rb=[(3.2,2.3),(2.3,1.9),(1.9,2.2),(2.4,2.6)][i]; near|=np.hypot(xx-p[0]-t*d_[0],yy-p[1]-t*d_[1])<L*(ra+(rb-ra)*t)
        g=g&((yy<bl+3)|near|(xx>r['tail1'][0]))
    d=nd.gaussian_filter(nd.distance_transform_edt(~g)-nd.distance_transform_edt(g),1.6); _SIL[n]=(g,d); return g,d
_SIL={}
def torso(s,J):
    r=REF[s['ref']]; _,fg=outline(s['ref']); h,w=fg.shape; out=[]; x0=(r['chest'][0]+r['pelvis'][0])/2; a,b=r.get('tz',(r['elb'][0]+38,r['knee'][0]-22))
    for x in np.linspace(a,b,7 if not s.get('hoof') else 11):
        c=np.where(fg[:,int(x/1000*w)])[0]
        if len(c)<4: continue
        run=np.split(c,np.where(np.diff(c)>(60 if s.get('wool') else 2))[0]+1)[0]; top,bot=run[0]/h*500,run[-1]/h*500; out.append(((x0-x)*r['m'],(r['g']-top)*r['m'],(r['g']-bot)*r['m']))
    if s.get('hoof'):
        o_=np.array(out); q=np.polyfit(np.linspace(-1,1,len(o_)),o_[:,1:],3); X_=np.linspace(-1,1,len(o_)); f_=np.stack([np.polyval(q[:,i],X_) for i in(0,1)],1); out=[(z,float(t),float(b_)) for z,(t,b_) in zip(o_[:,0],f_)]
    md=np.median([o[1]-o[2] for o in out]); out=[(z,t,max(b_,t-md*1.18)) for z,t,b_ in out]; return out
WID={'pig':(.78,.62,.80),'horse':(.62,.50,.74),'ox':(.86,.60,.80),'cow':(.84,.60,.80),'deer':(.66,.56,.66),'moose':(.80,.55,.68),'bison':(.80,.60,.66),'buffalo':(.84,.60,.80),'reindeer':(.72,.56,.70),'zebra':(.64,.50,.76),'hyena':(.86,.60,.66),'cheetah':(1.0,.62,.70),'rabbit':(.84,.66,.82),'sheep':(.68,.62,.84),'goat':(.66,.56,.74),'cat':(1.05,.66,.74),'dog':(.84,.60,.70)}   # 폭 비율(주둥이, 목, 몸통) = 폭/높이. 정면 원화가 오면 그 값으로 바꾼다
def slices(s,J,N=46):
    import heads as HD
    """코끝 → 머리 → 목 → 등줄기를 따라 자른 단면: [(가운데(y,z), 축 방향, 반높이, 반폭, 뼈)]"""
    from scipy import ndimage as nd
    n=s['ref']; r=REF[n]; g,_=silhouette(n); lw=max(5,int(r['_leg']/r['m']*1.15)) if '_leg' in r else 14
    yy,xx=np.mgrid[-lw:lw+1,-lw:lw+1]; core=nd.binary_opening(g,xx*xx+yy*yy<=lw*lw); yy,xx=np.mgrid[-6:7,-6:7]; thin=nd.binary_opening(g,xx*xx+yy*yy<=36)
    no,he=np.array(r['nose'],float),np.array(r['head'],float); rump=np.array([r['tail1'][0]-4,r['pelvis'][1]+.10*(r['g']-r['pelvis'][1])],float); ax=[no+nrm(he-no)*2,he]+[np.array(r[k],float) for k in('neck2','neck1','chest','spine2','spine1','pelvis')]+[rump]; ax=np.array(ax); L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(ax,axis=0),axis=1))]; hd=L[1]; u=np.r_[np.linspace(0,hd,18),np.linspace(hd,L[-1],N-17)[1:]]; C=np.stack([PchipInterpolator(L,ax[:,i])(u) for i in(0,1)],1); T=nrm(np.gradient(C,u,axis=0)); T[:18]=nrm(T[:18]*.35+nrm(he-no)*.65); nn=np.stack([-T[:,1],T[:,0]],1); nn=np.where(nn[:,1:]>0,-nn,nn)   # 위쪽
    tz=r.get('tz',(r['elb'][0]+38,r['knee'][0]-22)); out=[]
    def ray(M,p,d,mx):
        k=0
        while k<mx:
            q=p+d*(k+1); x,y=int(round(q[0])),int(round(q[1]))
            if not(0<=x<1000 and 0<=y<500) or not M[y,x]: break
            k+=1
        return k
    up=[];dn=[]
    for i,(c,d) in enumerate(zip(C,nn)): M=thin if i<14 else core; mx=290; up.append(ray(M,c,d,mx)); dn.append(ray(M,c,-d,mx))
    up,dn=np.array(up,float),np.array(dn,float); X=C[:,0]
    a=(X>tz[0])&(X<tz[1]); xs=X[a]; bot=C[a,1]+dn[a]
    if len(xs)>=2:   # 다리 자리에서는 배선을 이어 붙인다
        for i in np.where((~a)&(np.arange(len(X))>=26))[0]: e=bot[0] if X[i]<tz[0] else bot[-1]; dn[i]=min(dn[i],max(8,e-C[i,1]+(4 if X[i]<tz[0] else -4)))
    er=np.array(r['ear'],float); near=np.abs((C-er)@nrm(he-no))<26   # 귀·뿔 자리에서는 앞뒤 단면으로 윗선을 잇는다
    k_=np.where(near&(np.arange(len(X))<28))[0]
    if len(k_): i0,i1=max(1,k_[0]-1),min(len(X)-2,k_[-1]+1); lim=np.interp(np.arange(len(X)),[i0,i1],[up[i0],up[i1]]); up[k_]=np.minimum(up[k_],lim[k_])
    f=lambda v:nd.gaussian_filter1d(nd.median_filter(v,3,mode='nearest'),1.0,mode='nearest'); up[1:],dn[1:]=f(up)[1:],f(dn)[1:]; x0=(r['chest'][0]+r['pelvis'][0])/2; m=r['m']; wm,wn,wt=WID.get(n,(.75,.58,.74)); fu=.020*s['fur']*s['scale']
    sheet=s.get('_head_sheet',False)
    if sheet: hk,hR,hT=HD.fit(n,r); fw=HD.widths(n); hh_=HD.H_[n]; ye=hh_[1][1]; fmax=np.interp(ye,np.arange(len(fw)),fw); fmax=min(fmax,hh_[2]*{'lion':1.55,'sheep':1.45,'bear':2.0,'bison':1.4}.get(n,1.9))
    if sheet:   # 눈이 정면 그림과 옆 그림에서 같은 자리에 오도록 눈 언저리 폭을 맞춘다
        ey_=np.array(r['eye'],float); eq=float(np.clip(((ey_-no)@nrm(he-no))/np.linalg.norm(he-no),.30,.95)); ie=int(np.argmin(np.abs(u/hd-eq))); ce=C[ie]+nn[ie]*(up[ie]-dn[ie])/2; tt=float(np.clip(((ey_-ce)@nn[ie])/((up[ie]+dn[ie])/2),-.86,.86)); We=min(hh_[2]/np.sqrt(1-tt*tt),fmax*1.12)
    for i in range(len(X)):
        c=C[i]+nn[i]*(up[i]-dn[i])/2; H=(up[i]+dn[i])/2*m; q=u[i]/hd; wr=np.interp(q,[0,.12,.45,.80,1.0,1.25],[wm*.92,wm,wm*.92,.80,.78,wn]) if q<1.25 else np.interp((u[i]-hd)/(L[-1]-hd),[.0,.14,.34,.5,.9,1],[wn,wn,wt*.92,wt,wt*.96,wt*.90]); cp_={'dog':(.40,.46),'cat':(.62,.56),'cheetah':(.56,.62),'hyena':(.46,.60)}.get(n); wr=wr if cp_ is None or q>2.6 else min(wr,(cp_[0] if q<1.1 else cp_[0]+(cp_[1]-cp_[0])*min(1,(q-1.1)/.6)+max(0,q-1.7)*.5)*hd*m/max(H,1e-6)); H2=max(.004,H-fu*(0.25 if q<.7 else 1.)); zi,yi=(x0-c[0])*m,(r['g']-c[1])*m; bone='head' if q<1.02 else ('neck2' if X[i]<(r['neck2'][0]+r['neck1'][0])/2 else 'neck1' if X[i]<r['neck1'][0]*.55+r['chest'][0]*.45 else 'chest' if X[i]<r['chest'][0]*.6+r['spine2'][0]*.4 else 'spine2' if X[i]<(r['spine2'][0]+r['spine1'][0])/2 else 'spine1' if X[i]<(r['spine1'][0]+r['pelvis'][0])/2 else 'pelvis'); st=(np.linalg.norm(C[min(i+1,len(X)-1)]-C[max(i-1,0)])/2)*m
        if sheet and q<1.25:   # 폭은 정면 원화에서: 코끝 주둥이 폭 → 눈 언저리에서 얼굴 폭
            ys=float(np.clip(hT(c)[1],0,len(fw)-1)); row=float(np.interp(ys,np.arange(len(fw)),fw)); full=max(min(row,fmax),We*.92); mz=hh_[3]; w_=float(PchipInterpolator([0,.06,max(.12,eq*.45),eq,max(eq+.12,1.0),1.6],[mz*.80,mz,mz*1.04,We,full,full])(q)); w_=max(w_,hh_[3]*.8)/hk*m; W_h=max(.004,w_-fu*(.25 if q<.7 else .7)); wr=W_h/H2 if q<.95 else wr+(W_h/H2-wr)*float(np.clip((1.25-q)/.30,0,1))
        out.append((np.array([0,yi,zi]),np.array([0,-T[i,1],-T[i,0]]),H2,H2*wr,bone,st,q))
    return out
SLICED=('cow','goat','sheep','cat','dog','jaguar')   # 손으로 잰 종도 머리·몸은 단면으로
def flesh(s,J):   # (함수, 뼈, 붙는 부드러움). 해부 순서: 몸통 → 목 → 머리 → 다리 → 꼬리
    S=s['scale']; T=s['thick']; B=s['belly']; out=[]; A=lambda f,bone,k=.05:out.append((f,bone,k*S)); v=lambda x,y,z:V(x,y,z)*S; j=lambda n:J[n]
    def C(a,b,ra,rb,bone,k=.05): a=j(a) if isinstance(a,str) else a; b=j(b) if isinstance(b,str) else b; A(lambda p:cone(p,a,b,ra*S*T,rb*S*T),bone,k)
    def E(c,r,bone,k=.05,rot=None): c=j(c) if isinstance(c,str) else c; A(lambda p:egg(p,c,np.array(r)*S*T,rot),bone,k)
    if s.get('slice'):
        Z=slices(s,J); s['_sl']=Z
        for i,(c_,d_,H_,W2,bn,st,q) in enumerate(Z):
            ln=max(st*1.9,H_*(.55 if q>.15 else .50)) if i else max(st*1.2,H_*.55); c2=c_-d_*0+(d_*ln*.80 if i==0 else 0); A((lambda c_,r_,R_:lambda p:egg(p,c_,r_,R_))(c2,np.array([W2,H_,ln]),align(V(0,0,1.),-d_)),bn,(.010 if q<1.0 else .030))
    elif s.get('ref'):   # 윤곽에 맞춘 몸통: 등선과 배선 사이를 타원 덩이로 채운다
        f_=(.030*s['fur'] if not s.get('wool') else .012)*S; tz=torso(s,J); E(j('pelvis')+v(0,-.050,.0),(.088,.095,.135),'pelvis')
        for z,tp,bt in tz:
            hh=(tp-bt)/2-f_*.8; cy=(tp+bt)/2+f_*.15; bn='spine1' if z<J['spine1'][2]*.5+J['spine2'][2]*.5 else ('spine2' if z<J['spine2'][2]*.45+J['chest'][2]*.55 else 'chest'); A((lambda c_,r_:lambda p:egg(p,c_,r_))(np.array([0,cy,z]),np.array([hh*.74,hh,.135*S*T**.5])),bn,.07)
        z,tp,bt=tz[0]; hh=(tp-bt)/2-f_; E(np.array([0,(tp+bt)/2,J['chest'][2]-.02*S]),(hh*.76/S/T,hh*1.02/S/T,.17/T**.5),'chest',.08); E(j('chest')+v(0,-.105*T,.10),(.092,.115,.10),'chest',.07)
    else:
        E(j('pelvis')+v(0,-.035,.00),(.092,.098,.150),'pelvis'); C(j('pelvis')+v(0,-.02,.05),j('spine1')+v(0,-.03,0),.090,.090,'spine1',.08); C(j('spine1')+v(0,-.055*B,0),j('spine2')+v(0,-.075*B,0),.092,.112,'spine2',.09)
        E(j('chest')+v(0,-.105,-.085),(.118,.158,.215),'chest',.09,rx(.10)); E(j('chest')+v(0,-.115,.085),(.090,.125,.115),'chest',.07); C(j('chest')+v(0,.015,-.08),j('spine1')+v(0,.018,0),.050,.050,'spine2',.07)
    if s['hump'] and not s.get('slice'): E(j('chest')+v(0,.02,-.02),(.070,.085,.150),'chest',.08)
    if not s.get('slice'):
     C(j('chest')+v(0,-.045,.10),'neck1',.112,.102,'neck1',.08); C('neck1','neck2',.102,.088,'neck1',.06); C('neck2',j('head')+v(0,-.012,-.010),.088,.076,'neck2',.05); C(j('neck1')+v(0,-.07,.03),j('head')+v(0,-.045,-.01),.066,.045,'neck2',.06)
    if 'nr' in s and not s.get('slice'):   # 옆모습에서 잰 목: 위아래로 납작한 타원 기둥
        a_,b_=s['nr']; ca,cb=s['nc']; f_=.022*s['fur']*S; p1=j('neck1').copy(); p2=j('neck2').copy(); p1[1]=ca; p2[1]=cb
        for k in np.linspace(0,1,5): c_=p1*(1-k)+p2*k; r_=max(.02*S,(a_*(1-k)+b_*k)*.94-f_); A((lambda c_,r_:lambda p:egg(p,c_,np.array([r_*.52,r_,r_*.62])))(c_,r_),'neck1' if k<.55 else 'neck2',.05)
    if s['mane']>3.2 and not s.get('slice'): E(j('neck2')+v(0,-.035,-.01),(.150,.175,.135),'neck2',.06); E(j('neck1')+v(0,-.05,.02),(.150,.185,.13),'neck1',.07)
    HS=S*s['head']; HR=rx(s['hp']); hv=lambda x,y,z:HR@V(x,y,z)*HS; EH=lambda c,r,bone,k=.05,rot=None:A(lambda p:egg(p,c,np.array(r)*HS,HR),bone,k); CH=lambda a,b,ra,rb,bone,k=.05:A(lambda p:cone(p,a,b,ra*HS,rb*HS),bone,k)
    h=j('head'); m=s['muzzle']
    if not s.get('slice'):
     EH(h+hv(0,.010,.025),(.062,.056,.082),'head',.03); EH(h+hv(0,.028,.062),(.040,.030,.050),'head',.03)
    for x in((1,-1) if not s.get('slice') else ()): EH(h+hv(.040*x,-.014,.040),(.036,.044,.056),'head',.030); EH(h+hv(.030*x,.026,.080),(.017,.012,.022),'head',.014)
    if not s.get('slice'):
     CH(h+hv(0,-.004,.095),h+hv(0,-.030*m,.225*m),.041*s['mw'],.0275*s['mw'],'head',.028); EH(h+hv(0,-.022*m,.238*m),(.0245*s['mw'],.0205*s['mw']**.5,.025),'head',.012); CH(h+hv(0,-.028,.10),h+hv(0,-.044*m,.215*m),.030*s['mw'],.019*s['mw'],'head',.02)
    for sd,x in(('l',1),('r',-1)):
        a,b,c,d,e=[j(q+sd) for q in('hip_','knee_','hock_','hpaw_','htoe_')]
        E((a*.62+b*.38)+v(.004*x,.0,-.022),(.052,.140,.098),'hip_'+sd,.05,align(V(0,1,0),a-b)); C(a+v(0,.02,.01),b,.072,.047,'hip_'+sd,.05); C(b+v(0,-.005,.004),b*.5+c*.5+v(0,.006,-.006),.052,.036,'knee_'+sd,.03); C(b*.45+c*.55,c,.031,.0215,'knee_'+sd,.025); C(c+v(0,.012,-.014),c,.0145,.019,'hock_'+sd,.015); C(c,d,.0230,.0225,'hock_'+sd,.02); C(d,e+v(0,.004,-.012),.029,.024,'hpaw_'+sd,.018)
        a,g,b,c,d,e=[j(q+sd) for q in('scap_','shl_','elb_','wri_','fpaw_','ftoe_')]
        E(a*.52+g*.48+v(.004*x,0,-.01),(.036,.120,.070),'scap_'+sd,.05,align(V(0,1,0),a-g)); C(g+v(-.004*x,.0,-.004),b,.054,.040,'shl_'+sd,.045); C(b+v(0,.018,-.018),b,.024,.032,'elb_'+sd,.02); C(b,b*.45+c*.55,.040,.0275,'elb_'+sd,.03); C(b*.45+c*.55,c,.0275,.0245,'elb_'+sd,.02); C(c,d,.0245,.0240,'wri_'+sd,.018); C(d,e+v(0,.004,-.012),.031,.026,'fpaw_'+sd,.018)
        for q,bn in((('hpaw_','hpaw_'),('fpaw_','fpaw_')) if not s.get('hoof') else ()):   # 발가락 넷(발굽 짐승은 없다)
            p0=j(q+sd)
            for k,(dx,dz) in enumerate(((-.021,.052),(-.0085,.072),(.0085,.072),(.021,.052))): C(p0+v(dx*.7,-.006,.012),p0+v(dx,-.026+.004*(k in(0,3)),dz),.0125,.0115,bn+sd,.007)
    tr=s.get('tailr',1.)
    for i in range(1,5): C('tail%d'%i,'tail%d'%(i+1),(.026-.002*i)*tr,(.024-.002*i)*tr,'tail%d'%i,.03)
    e=j('tail5'); C('tail5',e+(e-j('tail4'))*(.8 if tr==1 else .35),.014*max(tr,.6),.006,'tail5',.02)
    if s.get('udder'): u=s['udder']; c_=(j('knee_l')+j('hip_l'))/2; c_=np.array([0,j('elb_l')[1]*1.0,c_[2]+.10*S]); E(c_,(.075*u,.070*u,.095*u),'pelvis',.05)
    return out

def build(s):
    import heads as HD
    # 머리 표식만 있고 별도 그림이 없으면 기존 전신 원화 기반 단면과 귀를 사용한다.
    ref=s.get('ref')
    s['_head_sheet']=not s.get('fresh_source',False) and ref in HD.H_ and os.path.isfile(os.path.join(os.path.dirname(os.path.abspath(__file__)),'ref',ref+'_head.png'))
    if ref in HD.H_ and not s['_head_sheet']: print(ref,'머리 전용 원화 없음: 전신 원화 사용')
    J,P,N=rig(s); S=s['scale']; fl=flesh(s,J); clip=lambda p,F:F
    if s.get('slice'):   # 원화 윤곽 밖으로 나간 살은 깎는다(꼬리는 그대로)
        from scipy import ndimage as nd
        r=REF[s['ref']]; _,sd_=silhouette(s['ref']); x0_=(r['chest'][0]+r['pelvis'][0])/2; tx=r['tail1'][0]; fur_=.012*s['fur']*S
        def clip(p,F):
            X=x0_-p[:,2]/r['m']; Y=r['g']-p[:,1]/r['m']; d=nd.map_coordinates(sd_,[Y,X],order=1,mode='nearest')*r['m']; low=np.clip((Y-r['elb'][1]-10)/20,0,1); return smax(F,d+fur_*(1-low)*.6-.010*S*low-9.*sm(tx-2,tx+8,X),.012*S)
    A_=np.array(list(J.values())); lo=np.array([-.30*S,-.01,A_[:,2].min()-.14*S]); hi=np.array([.30*S,A_[:,1].max()+.22*S,A_[:,2].max()+.12*S]); 
    if s.get('_sl'): Q_=np.array([[z[0][1]+z[2],z[0][2],z[3]] for z in s['_sl']]); hi[1]=max(hi[1],Q_[:,0].max()+.05*S); hi[2]=max(hi[2],Q_[:,1].max()+.12*S); lo[2]=min(lo[2],Q_[:,1].min()-.12*S); mx_=max(.30*S,Q_[:,2].max()*1.15); lo[0]=-mx_; hi[0]=mx_
    st=.0072*S; dim=np.ceil((hi-lo)/st).astype(int); g=np.stack(np.meshgrid(*[lo[i]+np.arange(dim[i])*st for i in range(3)],indexing='ij'),-1).reshape(-1,3)
    half=g[:,0]>=-st*1.01; q=g[half]; F=None   # 좌우 대칭이라 반만 계산
    for f,b,k in fl: d=f(q); F=d if F is None else smin(F,d,k)
    F=clip(q,F)
    full=np.full(len(g),9.); full[half]=F; vol=full.reshape(dim); c=int(round(-lo[0]/st)); 
    for i in range(c): vol[c-1-i]=vol[min(dim[0]-1,c+1+i)] if c+1+i<dim[0] else 9.
    v,t,_,_=marching_cubes(vol,0.); v=v*st+lo; v,t=fs.simplify(v.astype('f4'),t.astype('u4'),target_count=s['tris']); v=v.astype(float); t=t[:,[0,2,1]] if False else t
    dist=lambda p:clip(p,__import__('functools').reduce(lambda a,x:x[0](p) if a is None else smin(a,x[0](p),x[2]),fl,None)); e=1e-3*S
    n=nrm(np.stack([dist(v+d)-dist(v-d) for d in np.eye(3)*e],1)); a=v[t]; fc=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]); 
    if (fc*n[t[:,0]]).sum()<0: t=t[:,::-1]
    B={x:i for i,x in enumerate(N)}; W=np.zeros((len(v),len(N))); 
    for f,b,k in fl: W[:,B[b]]=np.maximum(W[:,B[b]],np.exp(-np.maximum(f(v)+.012*S,0)/(.020*S)))
    # 반대쪽 다리가 끌려오지 않게
    for x in N:
        if x.endswith('_l'): W[:,B[x]]*=sm(-.02*S,.02*S,v[:,0])
        if x.endswith('_r'): W[:,B[x]]*=sm(-.02*S,.02*S,-v[:,0])
    W=W**1.5; W/=W.sum(1,keepdims=True); t=t.astype(int)
    if s.get('slice'):
        Z=[z for z in s['_sl'] if z[6]<.60]; C_=np.array([z[0] for z in Z]); U_=np.array([z[1] for z in Z]); H_=np.array([z[2] for z in Z]); q_=np.array([z[6] for z in Z]); fc=v[t].mean(1); i=np.argmin(((fc[:,None]-C_[None])**2).sum(2),1); up_=np.cross(U_,V(1,0,0)); up_=np.where(up_[:,1:2]<0,-up_,up_); hh=((fc-C_[i])*up_[i]).sum(1)/H_[i]; ahead=(fc-C_[-1])@(-U_[-1]); low=(hh<-.30)&(ahead>0)&(np.linalg.norm(fc-C_[i],axis=1)<H_[i]*1.8)
        iv=np.argmin(((v[:,None]-C_[None])**2).sum(2),1); hv_=((v-C_[iv])*up_[iv]).sum(1)/H_[iv]; ah=np.clip((v-C_[-1])@(-U_[-1])/(.45*np.linalg.norm(C_[0]-C_[-1])),0,1)*sm(-.12,-.55,hv_)*(np.linalg.norm(v-C_[iv],axis=1)<H_[iv]*2.); W=W*(1-ah[:,None]); W[:,B['jaw']]+=ah   # 턱은 갈라내지 않고 부드럽게 따라 움직인다(이음새가 보이지 않는다)
    return J,P,N,v,t,n,W,dist

# ---------- 털: 길이·결·색 ----------
def coat(s,J,p,n,dist):
    S=s['scale']; q=p/S; j={k:v/S for k,v in J.items()}; h=j['head']; y=q[:,1]; z=q[:,2]; top=n[:,1]; L=s['leg']
    dl=lambda a,b:np.clip(cone(q,j[a],j[b],0,0),0,9)
    tail=np.minimum.reduce([dl('tail%d'%i,'tail%d'%(i+1)) for i in range(1,5)]+[cone(q,j['tail5'],j['tail5']*1.8-j['tail4']*.8,0,0)]); legs=1-sm(.40*L,.58*L,y); face=sm(-.03,.05,(q-h)@nrm(V(0,-.12,1.))) *(np.abs(y-h[1])<.16); muz=sm(.08,.15,(q-h)@nrm(V(0,-.18,1.)))*(face>0)
    neck=np.exp(-((np.minimum(dl('neck1','neck2'),dl('neck2','head')))/(.13+.06*(s['mane']>3)))**2)*(1-face); isT=(tail<.075)&(z<j['pelvis'][2]-.10)
    ln=.040+.012*sm(.0,1.,top)+.034*neck*s['mane']; ln=ln*(1-legs)+.017*legs; ln=ln*(1-face)+(.013*(1-muz)+.0045*muz)*face; ln=np.where(isT,.060*s['tailfur']*(.65+.35*sm(j['tail1'][1]+.02,j['tail3'][1],y)),ln); ln=ln*s['fur']; ln=np.maximum(ln,.0035); foot=y<.05*L; ln=np.where(foot,.005,ln)
    ns=noise(q,9)*.6+noise(q,22,3)*.4; fine=noise(q,60,5)
    cr,gy,dk,tn,wh=V(.62,.55,.45),V(.36,.345,.33),V(.085,.080,.078),V(.36,.28,.20),V(.74,.70,.62)
    mix=lambda a,b,k:a*(1-k[:,None])+b*k[:,None]; o=np.ones((len(q),1))
    if s['coat']=='wolf':
        c=mix(o*gy,o*tn,sm(.35,.75,ns)*.55); c=mix(c,o*dk,sm(.25,.95,top+.5*(ns-.5))*.80); c=mix(c,o*cr,sm(.15,-.55,top)*(1-legs)*.85); lg=mix(o*cr,o*tn,sm(.3,.8,ns)*.55); c=mix(c,lg,legs*.88)
        c=mix(c,o*wh,neck*sm(.1,-.5,top)*.7); f=mix(o*tn*.9,o*gy,sm(.2,.8,ns)); f=mix(f,o*wh,np.maximum(muz*sm(.55,-.15,top),sm(.0,-.6,top))*.95); f=mix(f,o*dk,muz*sm(.55,.95,top)*.55); c=mix(c,f,face*1.); c=np.where(isT[:,None],mix(mix(o*gy,o*tn,ns),o*dk,np.maximum(sm(.2,.9,top)*.7,sm(j['tail4'][1]+.02,j['tail5'][1]-.03,y))),c)
    elif s['coat'] in('tiger','lion','leopard'):
        bs={'tiger':V(.47,.225,.075),'lion':V(.42,.285,.15),'leopard':V(.50,.345,.16)}[s['coat']]; ew=V(.80,.74,.62); c=mix(o*bs,o*bs*V(1.15,1.2,1.3),sm(.3,.8,ns)); und=np.maximum(sm(.10,-.55,top)*(1-legs),0); inner=sm(.0,-.6,n[:,0]*np.sign(q[:,0]))*legs*.8; pale=np.maximum(und,inner); fp=face*np.maximum(muz*sm(.35,-.25,top),sm(.0,-.5,top)); ck=face*(1-sm(.018,.045,np.minimum(*[np.linalg.norm((q-h-V(.040*x,.045,.085)*s['head'])*V(1,1,.9),axis=1) for x in(1,-1)]))); pale=np.maximum(pale,np.maximum(fp,ck*.8)*.95); c=mix(c,o*ew,pale)
        bk=V(.022,.018,.016)
        if s['coat']=='tiger':
            u=np.where(legs>.5,y*30,z*24)+noise(q,7,2)*5.2+np.abs(q[:,0])*8; u=np.where(isT,(z*20-y*34),u); u=np.where(face>.4,(q-h)[:,1]*70+np.abs(q[:,0])*46+noise(q,14,6)*3,u); w=np.abs(np.sin(u))-.10*sm(.4,.9,noise(q,5,9)); st=sm(.40,.22,w)*(1-muz*.95)*(.45+.55*sm(-.9,-.1,top)); c=mix(c,o*bk,st*.95)
        if s['coat']=='leopard':
            f=26.; g=np.stack([q[:,0]*1.2,y,z],1)*f; i0=np.floor(g); best=np.full(len(q),9.); 
            for dx in(-1,0,1):
                for dy in(-1,0,1):
                    for dz in(-1,0,1): cc=i0+V(dx,dy,dz); hh=lambda k:np.modf(np.abs(np.sin(cc[:,0]*12.99+cc[:,1]*78.2+cc[:,2]*37.7+k)*43758.5))[0]; best=np.minimum(best,np.linalg.norm(g-cc-np.stack([hh(1),hh(2),hh(3)],1)*.7-.15,axis=1))
            small=np.maximum.reduce([legs,face,sm(.1,-.5,top),isT*1.]); ro=sm(.24,.32,best)*sm(.56,.46,best); ds=sm(.36,.26,best); c=mix(c,c*V(.72,.62,.55),sm(.32,.22,best)*(1-small)*.8); c=mix(c,o*bk,np.where(small>.5,ds,ro)*(1-muz)*.92)
        if s['coat']=='lion':
            mn=neck*(1-sm(.25,.7,face)); c=mix(c,o*V(.105,.050,.024),sm(.15,.55,mn)*(.55+.45*ns)); c=np.where(isT[:,None],mix(o*bs,o*bk,sm(j['tail4'][1],j['tail5'][1],y)),c); ln=np.where(isT&(y<j['tail5'][1]+.02),.055,ln)
        elif s['coat']=='tiger': c=np.where((isT&(y<j['tail5'][1]))[:,None],o*bk,c)
    elif s['coat']=='bear':
        br=V(.155,.092,.052); c=mix(o*br,o*V(.33,.215,.125),sm(.35,.85,ns)*.6+sm(.3,1.,top)*.25*(1-legs)); c=mix(c,o*br*.55,legs*.8); c=mix(c,o*V(.40,.285,.18),face*muz*.9)
    elif s['coat']=='boar':
        br=V(.105,.080,.062); c=mix(o*br,o*V(.27,.215,.16),sm(.35,.8,fine)*.55); c=mix(c,o*br*.45,np.maximum(legs,sm(.5,1.,top))*.8); c=mix(c,o*V(.18,.14,.12),muz*.8); ln=np.where((top>.55)&(face<.3),ln*1.5,ln); ln=np.where(muz>.6,.003,ln)
    elif s['coat']=='arctic_fox':
        # Separate winter-white fox, never reuse red fox pigment.
        c=mix(o*V(.70,.71,.72),o*V(.88,.89,.90),sm(.25,.80,ns))
        c=mix(c,o*V(.94,.94,.92),np.maximum(sm(.10,-.50,top)*(1-legs),face*muz*.65))
    elif s['coat']=='fox':
        rd=V(.40,.175,.065); c=mix(o*rd,o*V(.50,.29,.13),sm(.3,.8,ns)); c=mix(c,o*wh,np.maximum(sm(.05,-.5,top)*(1-legs),face*np.maximum(muz*sm(.45,-.1,top),sm(.0,-.5,top)))); c=mix(c,o*dk*.6,legs*sm(.30*L,.16*L,y)); c=np.where(isT[:,None],mix(o*rd,o*wh,sm(j['tail5'][1]+.02,j['tail5'][1]-.05,y)),c)
    else:   # 갈색 사냥개
        br,lb=V(.175,.118,.075),V(.36,.265,.17); c=mix(o*br,o*lb,sm(.3,.8,ns)*.5); c=mix(c,o*dk,sm(.35,.95,top)*.6); c=mix(c,o*wh,np.maximum(sm(.0,-.7,top)*(1-legs)*.6,sm(.16*L,.06*L,y))*.9); c=mix(c,o*wh,face*muz*.7); c=np.where(isT[:,None],mix(o*br,o*wh,sm(j['tail4'][1],j['tail5'][1]-.04,y)),c)
    c=c*(.80+.40*fine)[:,None]
    ec=[(lambda u,o_,g_:(o_+u*g_[np.argmax(dist(o_+g_[:,None]*u)>0)])/S)(rx(s['hp'])@nrm(V(.62*x,.10,.78)),(h+rx(s['hp'])@V(.022*x,.0165,.070)*s['head'])*S,np.linspace(0,.2*S,200)) for x in(1,-1)]; ey=np.minimum(*[np.linalg.norm((q-k_)*V(1,1.4,1),axis=1) for k_ in ec]) if s.get('eyeyz') is None else np.linalg.norm((q[:,1:]-np.array(s['eyeyz'])/S)*V(1.4,1),axis=1)*s['head']**-1; c=mix(c,o*V(.035,.028,.025),1-sm(.012,.026,ey)); ln=np.where(ey<.022,.0025,ln)
    # 결 방향: 몸은 뒤로, 다리는 아래로, 얼굴은 코에서 뒤로, 꼬리는 끝 쪽으로
    d=np.tile(V(0,-.42,-1.),(len(q),1)); d=mix(d,o*V(0,-1.,-.15),legs); d=mix(d,o*V(0,.12,-1.),face); d=np.where(isT[:,None],nrm(j['tail5']-j['tail1'])[None],d); d=nrm(d-(d*n).sum(1,keepdims=True)*n)
    return ln*S,np.clip(c,0,1),d

# ---------- 딸린 조각: 눈·코·귀·입·이·발톱 ----------
def ball(c,r,R=np.eye(3),nu=10,nv=14):
    u=np.linspace(0,np.pi,nu); w=np.linspace(0,2*np.pi,nv,endpoint=False); n=np.stack([np.outer(np.sin(u),np.cos(w)),np.outer(np.cos(u),np.ones(nv)),np.outer(np.sin(u),np.sin(w))],-1).reshape(-1,3); t=[]
    for i in range(nu-1):
        for k in range(nv): a,b=i*nv+k,i*nv+(k+1)%nv; t+=[[a,b,a+nv],[b,b+nv,a+nv]]
    return (n*np.array(r))@R.T+c,np.array(t),nrm(n/np.array(r))@R.T
def spike(a,b,r,seg=7,bend=V(0,0,0)):
    rows=[]; m=22 if r>.008 else 6
    for i in range(m):
        k=i/(m-1); c=a+(b-a)*k+bend*k*(1-k)*4*.5; ax=nrm(b-a+bend*(1-2*k)*2); u=nrm(np.cross(ax,V(1,.2,0))); w=np.cross(ax,u); rr=r*(1-k)**.7*(1+(.07*np.sin(k*64)*(1-k) if m>6 else 0))+1e-4; rows.append([c+(u*np.cos(q)+w*np.sin(q))*rr for q in np.linspace(0,2*np.pi,seg,endpoint=False)])
    v=np.array(rows).reshape(-1,3); t=[]
    for i in range(m-1):
        for k in range(seg): a_,b_=i*seg+k,i*seg+(k+1)%seg; t+=[[a_,b_,a_+seg],[b_,b_+seg,a_+seg]]
    n=nrm(v-np.repeat(np.array(rows).mean(1),seg,0)); return v,np.array(t),n
def HD_():
    import heads; return heads
def extras(s,J,N,dist):
    S=s['scale']; B={x:i for i,x in enumerate(N)}; m=s['muzzle']; mw=s['mw']; h=J['head']; cv=lambda x,y,z:V(x,y,z)*S; S0=S; S=S*s['head']; HR=rx(s['hp']); v=lambda x,y,z:HR@V(x,y,z)*S; parts={'eyes':[],'horn':[],'ears':[],'mouth':[],'jaw':[],'antlers':[]}
    def add(part,g,col,bone,fur=0.,comb=None):
        p,t,n=g; a=p[t]; col=np.array(col,float); d_h=np.linalg.norm(p-p[:max(4,len(p)//30)].mean(0),axis=1); col=(col if col.ndim==2 else np.tile(col,(len(p),1)))*(1.12-.62*np.clip(d_h/max(d_h.max(),1e-6),0,1)**2+.16*np.sin(d_h/max(d_h.max(),1e-6)*70))[:,None] if part=='horn' and len(p)>100 else col; fc=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]); t=t[:,::-1] if (fc*n[t[:,0]]).sum()<0 else t; W=np.zeros((len(p),len(N))); W[:,B[bone]]=1; col=np.array(col) if np.ndim(col)==2 else np.tile(col,(len(p),1)); cb=np.tile(V(0,.1,-1) if comb is None else comb,(len(p),1)); parts[part].append((p,t,n,W,col,np.full(len(p),fur*S0),nrm(cb-(cb*n).sum(1,keepdims=True)*n)))
    for sd,x in(('l',1),('r',-1)):
        u=HR@nrm(V(.62*x,.10,.78)); o_=h+v(.022*x,.0165,.070); g_=np.linspace(0,.16*S,200); d_=dist(o_+g_[:,None]*u); EY=s.get('eyeyz'); o_,u=(o_,u) if EY is None else (V(0,EY[0],EY[1]),V(x*1.,0,0)); g_=g_ if EY is None else np.linspace(.004*S,.16*S,300); d_=dist(o_+g_[:,None]*u); c=o_+u*(g_[np.argmax(d_>0)]-.0060*S); R_e=.0135*S
        if s.get('slice') and s.get('_head_sheet',False):
            hk,_,_=HD_().fit(s['ref'],REF[s['ref']]); m_=REF[s['ref']]['m']; ex=HD_().H_[s['ref']][2]/hk*m_; R_e=max(.0045,{'rabbit':22,'cat':21,'cow':17,'horse':18,'deer':17,'cheetah':17}.get(s['ref'],14)/hk*m_); u=nrm(V(.75*x,0,.66)) if ex/max(abs(ex),1e-6) and s['coat'] in('cat','tiger','lion','leopard','wolf','fox','dog','bear') else nrm(V(1.*x,0,.30)); o_=V(ex*x*.55,EY[0],EY[1]-.02*S); g_=np.linspace(0,.30*S,400); d_=dist(o_+g_[:,None]*u); c=o_+u*(g_[np.argmax(d_>0)]-R_e*.62)
        g=ball(c,V(1,1,1.)*R_e,nu=14,nv=20); f=nrm(V(.60*x,.02,.80)) if not s.get('slice') else u; k=(g[2]@f); iris={'wolf':V(.62,.40,.10),'tiger':V(.60,.42,.10),'lion':V(.55,.36,.10),'leopard':V(.52,.50,.18),'fox':V(.55,.32,.07),'arctic_fox':V(.46,.34,.19),'cat':V(.42,.45,.12)}.get(s['coat'] if s['name']!='rabbit' else '',V(.16,.08,.035)); col=np.where((k>.93)[:,None],V(.004,.004,.005),np.where((k>.60)[:,None],iris,V(.10,.075,.06))); add('eyes',g,col,'head') if not(s.get('slice') and s.get('_head_sheet',False)) else None
        # 귀: 앞이 움푹한 세모
        e=J['ear_'+sd]; H_=(.098 if not s['round'] else .078)*S*s['ear']; rows=[]; nr=9; ns=9
        for i in range(nr):
            k=i/(nr-1); w=.036*S*s['ear']*((1-k)**.62*(1+.35*k) if not s['round'] else 1.35*np.sqrt(max(0,1-(k*1.0)**2.4))); 
            if s['name']=='rabbit': w=.030*S*s['ear']*np.sqrt(max(0,1-k**6))*(.62+.62*np.sin(np.pi*min(1,k*.85+.05)))
            for q in np.linspace(-1,1,ns): rows.append(e+V(x*(.010*S+H_*k*.95),(-.10-.30*k*k)*H_+q*w*.85,-.016*S*(1-q*q)*(1-k*.5)-.30*H_*k) if s.get('earside') else e+V(x*(.012*S+(.020+.022*s['flop'])*S*k)+q*w,(k*H_*(1.18 if s['name']=='rabbit' else 1)-(.034*S*s['ear'] if s['name']=='rabbit' else 0) if not s['flop'] else H_*(.62*np.sin(min(k*1.35,1.)*1.9)-.78*max(0,k-.36)))-.012*S,(.055*S*s['flop']*k)-.018*S*k-.030*S*(q*q)*(1-.5*k)*0+(-.020*S*(1-q*q)*(1-k*.6))))
        p=np.array(rows); t=[]
        for i in range(nr-1):
            for k in range(ns-1): a=i*ns+k; t+=[[a,a+1,a+ns],[a+1,a+ns+1,a+ns]]
        t=np.array(t); a=p[t]; fn=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]); n=np.zeros_like(p); [np.add.at(n,t[:,i],fn) for i in range(3)]; n=nrm(n); n=n if n[:,2].mean()<0 else -n
        if s.get('slice') and s.get('_head_sheet',False):   # 정면 원화의 귀 윤곽을 그대로 세운다
            HD=HD_(); r=REF[s['ref']]; hk,hR,hT=HD.fit(s['ref'],r); G,Le=HD.ear(s['ref']); m_=r['m']/hk; ro,co=G.shape[:2]; ba=np.array(HD.H_[s['ref']][4],float); p=np.zeros((ro,co,3)); xe=np.array(HD.H_[s['ref']][1],float); fl_=bool(s['flop'])
            y0_=(r['g']-r['eye'][1])*r['m']+(xe[1]-ba[1])*m_; z0_=e[2]
            for i in range(ro):
                k=i/(ro-1); q=np.linspace(-1,1,co); wd=np.linalg.norm(G[i,-1]-G[i,0])*m_; p[i,:,0]=x*(750-G[i,:,0])*m_; p[i,:,1]=y0_-(G[i,:,1]-ba[1])*m_; p[i,:,2]=z0_-wd*.42*(1-q*q)*(1-.55*k)+wd*.10-Le*m_*(.10*k if not fl_ else -.10*k)
            for z_ in range(6):   # 뿌리를 머리 살에 묻는다
                if dist(p[1].mean(0)[None])[0]<.004*S: break
                p[:,:,1]-=.10*Le*m_*(0 if abs(HD.H_[s['ref']][5][1]-ba[1])<40 else .5); p[:,:,0]-=x*.05*Le*m_*(1 if abs(HD.H_[s['ref']][5][1]-ba[1])<60 else .3); p[:,:,2]+=.02*Le*m_
            p=p.reshape(-1,3); t=[]
            for i in range(ro-1):
                for k in range(co-1): a=i*co+k; t+=[[a,a+1,a+co],[a+1,a+co+1,a+co]]
            t=np.array(t); a=p[t]; fn=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]); n=np.zeros_like(p); [np.add.at(n,t[:,i],fn) for i in range(3)]; n=nrm(n); n=n if n[:,2].mean()>0 else -n
            add('ears',(p,t,n),V(.3,.25,.2),'ear_'+sd,.003,V(0,1,0)); add('ears',(p-n*.0025*S,t,-n),V(.3,.25,.2),'ear_'+sd,.006,V(0,1,0)); s['_ear']=1
        gy={'wolf':V(.24,.17,.11),'cat':{'hyena':V(.22,.15,.09),'rabbit':V(.46,.33,.22)}.get(s['name'],V(.17,.12,.08)),'hoof':{'cow':V(.24,.085,.035),'sheep':V(.55,.45,.34),'goat':V(.17,.135,.10),'pig':V(.52,.28,.24),'horse':V(.24,.09,.035),'ox':V(.32,.22,.14),'deer':V(.22,.13,.07),'moose':V(.07,.04,.028),'bison':V(.06,.045,.038),'buffalo':V(.07,.065,.066),'reindeer':V(.17,.13,.10),'zebra':V(.45,.42,.37)}.get(s['name'],V(.2,.15,.1)),'dog':V(.12,.07,.04),'bear':V(.12,.07,.04),'boar':V(.07,.055,.045),'fox':V(.05,.04,.035),'arctic_fox':V(.80,.81,.79),'lion':V(.40,.26,.13)}.get(s['coat'],V(.05,.04,.03)); add('ears',(p,t,n),gy,'ear_'+sd,.010,V(0,1,0)) if not s.get('_ear') else None; None if s.get('_ear') else add('mouth',(p-n*.0035*S,t,-n),V(.30,.19,.15) if s['name'] in('rabbit','pig') else V(.10,.070,.055),'ear_'+sd)
        for q,bn,cnt in((('fpaw_','fpaw_',4),('hpaw_','hpaw_',4)) if not s.get('hoof') else ()):
            p0=J[q+sd]
            for dx,dz in((-.021,.052),(-.0085,.072),(.0085,.072),(.021,.052)): add('horn',spike(p0+cv(dx,-.024,dz+.006),p0+cv(dx*1.05,-.043,dz+.004+.014*s['claw']),(.0046 if s['claw'] else .0125)*S0,bend=cv(0,.004,.002)),V(.05,.042,.036),bn+sd)
        for zz,yy,l,r_ in(() if s.get('hoof') or s.get('slice') else ((.205,-.040,.024,.0045),(.180,-.040,.010,.004),(.160,-.040,.011,.0045),(.138,-.040,.013,.005))): add('horn',spike(h+v(.0165*x*mw+(.004*x if zz<.2 else 0),yy+.004,zz*m),h+v(.0165*x*mw+(.005*x if zz<.2 else 0),yy-l*(.55 if s['flop'] else (1.25 if s['round'] else .85)),zz*m+.003),r_*S),V(.80,.74,.60),'head')
        for zz,l,r_ in(() if s.get('hoof') or s.get('slice') else ((.192,.021,.0042),(.170,.009,.004),(.150,.010,.0045))): add('horn',spike(h+v(.0125*x*mw,-.062,zz*m),h+v(.0135*x*mw,-.062+l,zz*m+.002),r_*S),V(.80,.74,.60),'jaw')
    if s.get('horn')=='cow':
        for x in(1,-1): add('horn',spike(h+v(.040*x,.066,-.004),h+v(.125*x,.190,.040),.0160*S,seg=10,bend=v(.075*x,-.045,-.02)),V(.62,.55,.42),'head')
    if s.get('horn')=='goat':
        for x in(1,-1): add('horn',spike(h+v(.020*x,.060,.020),h+v(.055*x,.115,-.215),.0170*S,seg=10,bend=v(.010*x,.115,-.02)),V(.30,.25,.20),'head')
    if s.get('source_antler_profile'):
        import cervid_source
        for p_,t_,n_,c_ in cervid_source.hull(SHEETS[s['ref']],s['source_antler_profile'],REF[s['ref']]):
            p_,n_,proof=cervid_source.seat_root(p_,t_,n_,dist)
            print('source antler head seating',proof)
            add('antlers',(p_,t_,n_),c_,'head')
    if isinstance(s.get('horn'),dict):
        r=REF[s['ref']]; hn=s['horn']; x0=(r['chest'][0]+r['pelvis'][0])/2; q0=hn['p'][0]; W3=lambda p,k:V(0,(r['g']-p[1])*r['m'],(x0-p[0])*r['m'])
        def ant(path,r0,sd,k0,k1,flat=1.):   # 매끄러운 가지: 뿌리에서 바깥으로 벌어진다
            P_=np.array([W3(p,0) for p in path]); t_=np.linspace(0,1,len(P_)); u=np.linspace(0,1,4*len(P_)); P_=np.stack([PchipInterpolator(t_,P_[:,i])(u) for i in range(3)],1); P_[:,0]=sd*(k0+(k1-k0)*u**.8); m_=10; rows=[]
            for i in range(len(u)): ax_=nrm(P_[min(i+1,len(u)-1)]-P_[max(i-1,0)]); a1=nrm(np.cross(ax_,V(1,.1,0))); a2=np.cross(ax_,a1); rr=r0*(1-u[i]*.86)**.75; rows.append([P_[i]+(a1*np.cos(q)*flat+a2*np.sin(q))*rr*(1+.10*np.sin(q*5+i)) for q in np.linspace(0,2*np.pi,m_,endpoint=False)])
            v_=np.array(rows).reshape(-1,3); t=[]
            for i in range(len(u)-1):
                for q in range(m_): a_,b_=i*m_+q,i*m_+(q+1)%m_; t+=[[a_,b_,a_+m_],[b_,b_+m_,a_+m_]]
            return v_,np.array(t),nrm(v_-np.repeat(np.array(rows).mean(1),m_,0))
        H0=r['m']*1000; base=.045*S; ox=hn['out']*S0*.55; L_=lambda p:np.clip(np.hypot(p[0]-q0[0],p[1]-q0[1])*r['m']/(max(np.hypot(p[0]-q0[0],p[1]-q0[1]) for p in hn['p']+[q for t in hn.get('tine',[]) for q in t])*r['m']),0,1); col=V(.23,.16,.10) if hn.get('tine') else V(.20,.18,.16)
        for sd in(1,-1):
            add('horn',ant(hn['p'],hn['r']*S0,sd,base,base+ox*L_(hn['p'][-1])),col,'head')
            for t in hn.get('tine',[]): add('horn',ant(t,hn['r']*S0*.62*(1.5 if hn.get('palm') else 1),sd,base+ox*L_(t[0]),base+ox*L_(t[-1])*1.08,1.9 if hn.get('palm') else 1.),col*1.15,'head')
    if s.get('beard') or s.get('dewlap'): add('ears',(lambda g:(g[0],g[1],g[2]))(spike(h+v(0,-.070,.120 if s.get('beard') else .03),h+v(0,-.185 if s.get('beard') else -.24,.085 if s.get('beard') else .0),(.016 if s.get('beard') else .034)*S,seg=9)),V(.20,.15,.11),'jaw',.030,V(0,-1,0))
    if s['tusk']:
        for x in(1,-1): add('horn',spike(h+v(.026*x*mw,-.058,.190*m),h+v(.050*x*mw,.012,.200*m),.0080*S,bend=v(.016*x,-.004,.016)),V(.80,.74,.60),'jaw')
    for i in (range(-2,3) if not s.get('slice') else ()): add('horn',spike(h+v(.0045*i,-.040,.236*m-.0012*i*i),h+v(.0045*i,-.051,.239*m-.0012*i*i),.0026*S),V(.80,.74,.60),'head')
    if not (s.get('slice') and (s.get('hoof') or s.get('_head_sheet',False))): add('eyes',ball((lambda g_:V(0,J['nose'][1]+.016*S,g_[np.argmax(dist(np.stack([0*g_,0*g_+J['nose'][1]+.016*S,g_],1))<0)]-.004*S))(np.linspace(h[2]+.5*S,h[2],600)),V(.0165*mw,.0125*mw**.5,.0125)*S*(.66 if s['coat'] in('tiger','lion','leopard') else 1)),V(.20,.085,.075) if s['coat'] in('tiger','lion','leopard') else V(.012,.011,.012),'head')
    if s.get('slice'):
        Z=[z for z in s['_sl'] if .10<z[6]<.52]; c=sum(z[0] for z in Z)/len(Z); u=nrm(Z[0][0]-Z[-1][0]); H=np.mean([z[2] for z in Z]); Wd=np.mean([z[3] for z in Z]); l_=np.linalg.norm(Z[0][0]-Z[-1][0])/2; up=np.cross(u,V(1,0,0)); up=up if up[1]>0 else -up; R_=align(V(0,0,1.),u); add('mouth',ball(c-up*H*.10,V(Wd*.10,H*.05,l_*.3),R_),V(.22,.055,.05),'head')
    else:
        add('mouth',ball(h+v(0,-.046,.140*m),V(.017*mw,.006,.085*m)*S),V(.22,.055,.05),'head'); add('mouth',ball(h+v(0,-.0600,.140*m),V(.013*mw,.0045,.078*m)*S),V(.33,.085,.08),'jaw')
    # 아래턱(따로 움직여 입이 벌어진다)
    v=lambda x,y,z:V(x,y,z)*S
    if s.get('slice'): return {k:tuple(np.concatenate([x[i] for x in L]) if i!=1 else np.concatenate([x[1]+o for x,o in zip(L,np.cumsum([0]+[len(y[0]) for y in L[:-1]]))]) for i in range(7)) for k,L in parts.items() if L}
    f=lambda p:smin(cone(p,h+v(0,-.052,.055),h+v(0,-.0735,.205*m),.026*S*mw,.0135*S*mw),egg(p,h+v(0,-.0720,.208*m),V(.0145*mw,.0105,.016)*S),.012*S); lo=h+v(-.065,-.13,.0); d=np.array([37,30,80]); st=.0036*S; g=np.stack(np.meshgrid(*[lo[i]+np.arange(d[i])*st for i in range(3)],indexing='ij'),-1).reshape(-1,3); F=f(g); F=np.maximum(F,g[:,1]-(h[1]-.0585*S+0*g[:,2])); p,t,_,_=marching_cubes(F.reshape(d),0.); p=p*st+lo; p,t=fs.simplify(p.astype('f4'),t.astype('u4'),target_count=700); p=p.astype(float); e=1e-3; n=nrm(np.stack([f(p+q)-f(p-q) for q in np.eye(3)*e],1)); up=p[:,1]>h[1]-.0605*S; n[up]=V(0,1,0); p=(p-h)@HR.T+h; n=n@HR.T
    wh={'wolf':V(.66,.62,.54),'bear':V(.24,.16,.10),'boar':V(.12,.095,.08)}.get(s['coat'],V(.66,.60,.50)); col=np.where(up[:,None],V(.20,.05,.045),wh); add('jaw',(p,t.astype(int),n),col,'jaw',.007)
    q=parts['jaw'][0]; q[5][up]=0.
    return {k:tuple(np.concatenate([x[i]+(0 if i!=1 else 0) for x in L]) if i!=1 else np.concatenate([x[1]+o for x,o in zip(L,np.cumsum([0]+[len(y[0]) for y in L[:-1]]))]) for i in range(7)) for k,L in parts.items() if L}

# ---------- 동작 ----------
LEGS=('fl','fr','hl','hr')
K0=dict(root=(0,0,0),body=(0,0,0),flex=(0,),bend=(0,),neck=(0,0),head=(0,0,0),jaw=(0,),tail=(0,0,0),ear=(0,),lie=(0,),**{l:(0,0,0,0) for l in LEGS})
class Rig:
    def __init__(s,J,P,N,S): s.J,s.P,s.N,s.S=J,P,N,S; s.stand=(0,0); s.ln={n:np.linalg.norm(J[n]-J[P[n]]) for n in N if P[n]}
    def two(s,a,la,lb,t,pole,foot=None):
        # 보행 중 손목·발목 목표가 도달 범위를 벗어나면 마지막 뼈 길이를 유지하면서 목표를 안쪽으로 돌린다.
        limit=(la+lb)*.9985
        if foot is not None and np.linalg.norm(t-a)>limit:
            axis=a-foot
            span=np.linalg.norm(axis)
            tip=t-foot
            length=np.linalg.norm(tip)
            if span>1e-8 and length>1e-8:
                axis=axis/span
                along=np.clip((span*span+length*length-limit*limit)/(2*span),-length,length)
                side=tip-axis*(tip@axis)
                if np.linalg.norm(side)<1e-8: side=pole-axis*(pole@axis)
                t=foot+axis*along+nrm(side)*np.sqrt(max(0.,length*length-along*along))

        d=t-a; L=np.linalg.norm(d); L2=np.clip(L,abs(la-lb)+1e-4,(la+lb)*.9985); u=d/max(L,1e-9); x=(la*la-lb*lb+L2*L2)/(2*L2); h=np.sqrt(max(0,la*la-x*x)); w=pole-u*(pole@u); w=nrm(w); return a+u*x+w*h,a+u*L2
    def pose(s,k):
        J,S=s.J,s.S; G={}; X={}; g=lambda n:np.array(k[n],float); by=g('body'); Bd=ry(by[1])@rx(-by[0])@rz(by[2]); fx=g('flex')[0]; bn=g('bend')[0]; lie=float(np.clip(g('lie')[0],0,1)); G['root']=np.eye(3); X['root']=np.zeros(3)
        mid=(J['pelvis']+J['chest'])/2; ro=g('root')*S; 
        G['pelvis']=Bd@ry(-bn*.5)@rx(fx*.5); G['spine1']=Bd@ry(-bn*.2)@rx(fx*.2); G['spine2']=Bd@ry(bn*.15)@rx(-fx*.15); G['chest']=Bd@ry(bn*.5)@rx(-fx*.5)
        # 몸통 가운데를 기준으로 놓는다
        rel={'pelvis':np.zeros(3)}
        for a,b in(('pelvis','spine1'),('spine1','spine2'),('spine2','chest')): rel[b]=rel[a]+G[a]@(J[b]-J[a])
        c=(rel['pelvis']+rel['chest'])/2; o=mid+ro-c
        for n in rel: X[n]=o+rel[n]
        nk=g('neck'); hd=g('head'); Nk=lambda f:G['chest']@ry(nk[1]*f)@rx(-nk[0]*f); G['neck1']=Nk(.55); G['neck2']=Nk(1.); base=Bd if lie>.5 else ry(by[1]); G['head']=(G['neck2'] if lie>.5 else ry(by[1])@ry(nk[1])@rx(-nk[0]*.35-by[0]*.4))@ry(hd[1])@rx(-hd[0])@rz(hd[2])
        G['jaw']=G['head']@rx(g('jaw')[0]); G['nose']=G['head']; tl=g('tail'); q=G['pelvis']
        for i in range(1,6): q=q@ry(tl[1]*.30)@rx(tl[0]*(.6 if i==1 else .10)+tl[2]*.22); G['tail%d'%i]=q
        for sd,x in(('l',1),('r',-1)): G['ear_'+sd]=G['head']@rx(-g('ear')[0])@rz(-x*g('ear')[0]*.35)
        for n in('neck1','neck2','head','jaw','nose','ear_l','ear_r','tail1','tail2','tail3','tail4','tail5'): X[n]=X[s.P[n]]+G[s.P[n]]@(J[n]-J[s.P[n]])
        for l in LEGS:
            sd='l' if l[1]=='l' else 'r'; f=g(l); fr=l[0]=='f'; paw=('fpaw_' if fr else 'hpaw_')+sd; T=J[paw]+f[:3]*S+V(0,0,s.stand[0] if fr else s.stand[1]); T=T*(1-lie)+(o+Bd@(T-J['pelvis']))*lie if lie>0 else T; pt=f[3]; pr='chest' if fr else 'pelvis'; Pb=G[pr]; Fy=ry(by[1]); D=Bd if lie>.5 else Fy
            toe=paw.replace('paw','toe')
            foot_rotation=D@rx(max(0,pt)*1.25+min(0,pt))
            # 보행 중 뒤꿈치가 들릴 때 발끝을 축으로 회전한다. 발을 떼면 보정을 부드럽게 해제한다.
            gait=k.get('gait',False)
            if gait and pt>0:
                offset=J[toe]-J[paw]
                weight=1-sm(0.,.06,f[1])
                T+=weight*(D@offset-foot_rotation@offset)
            if not fr:
                # 달리기 이륙 때 발끝을 축으로 이미 회전한 만큼 발목의 추가 굽힘을 줄인다.
                roll=.1+.5*sm(0.,.12,f[1]) if gait=='run' else .6
                hp=X['pelvis']+Pb@(J['hip_'+sd]-J['pelvis']); X['hip_'+sd]=hp; r0=J['hip_'+sd]-J[paw]; now=np.linalg.inv(D)@(hp-T); c0=np.linalg.norm(r0); cm=1-np.linalg.norm(now)/c0; sw=np.arctan2(now[2],now[1])-np.arctan2(r0[2],r0[1]); m0=J['hock_'+sd]-J[paw]; M=D@rx(sw*.55-np.clip(cm,-.12,.6)*1.55-pt*roll)@m0; hk=T+M
                kn,hk2=s.two(hp,s.ln['knee_'+sd],s.ln['hock_'+sd],hk,D@V(0,0,1.),T if gait else None); X['knee_'+sd]=kn; X['hock_'+sd]=hk2; X[paw]=hk2-nrm(hk2-T)*s.ln[paw]; dirs=[('hip_'+sd,'knee_'+sd),('knee_'+sd,'hock_'+sd),('hock_'+sd,paw)]
            else:
                sc=X['chest']+Pb@(J['scap_'+sd]-J['chest']); X['scap_'+sd]=sc; r0=J['scap_'+sd]-J[paw]; now=np.linalg.inv(D)@(sc-T); sw=np.arctan2(now[2],now[1])-np.arctan2(r0[2],r0[1]); cm=1-np.linalg.norm(now)/np.linalg.norm(r0); SB=Pb@rx(sw*.42+np.clip(cm,-.05,.5)*.55); X['shl_'+sd]=sc+SB@(J['shl_'+sd]-J['scap_'+sd]); m0=J['wri_'+sd]-J[paw]; wr=T+D@rx(sw*.35+pt*1.1)@m0
                el,wr2=s.two(X['shl_'+sd],s.ln['elb_'+sd],s.ln['wri_'+sd],wr,D@V(0,.0,-1.),T if gait else None); X['elb_'+sd]=el; X['wri_'+sd]=wr2; X[paw]=wr2-nrm(wr2-T)*s.ln[paw]; G['scap_'+sd]=SB; dirs=[('shl_'+sd,'elb_'+sd),('elb_'+sd,'wri_'+sd),('wri_'+sd,paw)]
            for a,b in dirs: G[a]=align(D@(J[b]-J[a]),X[b]-X[a])@D
            G[paw]=foot_rotation; G[toe]=G[paw]@rx(-max(0,-pt)*.8); X[toe]=X[paw]+G[paw]@(J[toe]-J[paw])
        return G,X
    def bake(s,frames):
        out={n:[] for n in s.N if n!='root'}; R=[]
        for k in frames:
            G,X=s.pose(k); R.append(X['pelvis'])
            for n in out: out[n].append(quat(G[s.P[n]].T@G[n]))
        for n in out:
            q=np.array(out[n])
            for i in range(1,len(q)): q[i]=-q[i] if q[i]@q[i-1]<0 else q[i]
            # 순환 보행에서 급격히 꺾이는 관절만 앞뒤 프레임으로 완화한다.
            joint,_,side=n.partition('_')
            if side and joint in ('shl','elb','wri','fpaw','hip','knee','hock','hpaw') and frames[0].get('gait',False) and abs(q[0]@q[-1])>.99999:
                leg=('f' if joint in ('shl','elb','wri','fpaw') else 'h')+side
                clearance=.32*max(f[leg][1] for f in frames)
                swing=np.array([f[leg][1]>clearance for f in frames[:-1]])
                for _ in range(4):
                    cur=q[:-1]
                    prev=np.roll(cur,1,axis=0); nxt=np.roll(cur,-1,axis=0)
                    dp=(cur*prev).sum(1); dn=(cur*nxt).sum(1)
                    sharp=swing & (np.minimum(abs(dp),abs(dn))<.98)
                    if not sharp.any(): break
                    mid=2*cur+prev*np.sign(dp[:,None])+nxt*np.sign(dn[:,None])
                    cur[sharp]=nrm(mid[sharp])
                    q[-1]=q[0] if q[0]@q[-1]>=0 else -q[0]
            out[n]=q
        return out,np.array(R)
FPS=30
def keyed(keys,base={},loop=False):
    T=[k[0] for k in keys]; cur=dict(K0); cur.update(base); tr={k:[] for k in K0}
    for t,ch in keys:
        cur=dict(cur); cur.update(ch)
        for k in K0: tr[k].append(np.atleast_1d(np.array(cur[k],float)))
    lag=dict(head=.03,tail=.09,jaw=0,neck=.015,ear=.05); f={k:PchipInterpolator(T,np.array(v),axis=0) for k,v in tr.items()}; n=int(round(T[-1]*FPS))+1
    return [{k:f[k](np.clip(i/FPS-lag.get(k,0),0,T[-1])) for k in K0} for i in range(n)],T[-1]
def gait(kind,sp):
    A={'walk':dict(T=1.04,st=.62,du=.64,lift=.075,ph=dict(hl=0,fl=.24,hr=.5,fr=.74),bob=.008,fx=.03,pit=0),'trot':dict(T=.56,st=.74,du=.45,lift=.12,ph=dict(hl=0,fr=.02,hr=.5,fl=.52),bob=.022,fx=.05,pit=.0),'run':dict(T=.44,st=.98,du=.27,lift=.17,ph=dict(hl=0,hr=.11,fl=.46,fr=.58),bob=.05,fx=.42,pit=.10)}[kind]
    # Cervid fast trot: long-legged hoof anatomy, not cat gallop.
    cervid_run=kind=='run' and sp.get('gait_family')=='cervid_fast_trot'
    if cervid_run:
        A=dict(T=.66,st=.86,du=.38,lift=.12,ph=dict(hl=0,fr=.02,hr=.5,fl=.52),bob=.025,fx=.08,pit=.035)
    n=int(round(A['T']*60)); fr=[]
    for i in range(n+1):
        u=i/n; k={a:np.array(b,float) for a,b in K0.items()}; w=2*np.pi*u
        for l in LEGS:
            p=(u-A['ph'][l])%1; d=A['du']; S_=A['st']
            if p<d: q=p/d; z=S_*(.5-q); y=0; pt=.55*sm(.60 if kind=='run' and l[0]=='h' else .72,1.,q)
            else: q=(p-d)/(1-d); e=q*q*(3-2*q); z=S_*(-.5+e); y=A['lift']*np.sin(np.pi*q**.85)*(1. if l[0]=='h' else 1.1); pt=(.55+.75*np.sin(np.pi*q))*(1-sm(.55,.95,q))-.25*sm(.7,.95,q)*(1-sm(.95,1,q))
            z+=.03 if l[0]=='h' else -.02; k[l]=np.array([(-.018 if l[1]=='l' else .018)*(kind!='walk')*1.,y,z,pt])
        if kind=='run' and not cervid_run:
            k['flex'][0]=.10+A['fx']*np.cos(w-.35*2*np.pi*0-2.3); k['body'][0]=-.03+A['pit']*np.sin(w-1.2); k['root']=np.array([0,-.035+A['bob']*np.sin(w*1-2.6),0]); k['neck']=np.array([-.42-.10*np.sin(w-1.2),0]); k['head'][0]=.10*np.sin(w-1.); k['tail']=np.array([.95+.18*np.sin(w),.10*np.sin(w),-.15]); k['ear'][0]=.55; k['jaw'][0]=.22
        else:
            c=2 if kind!='run' else 1; k['root']=np.array([0,-.012+A['bob']*np.cos(c*w+(.6 if kind=='walk' else 2.2)),0]); k['bend'][0]=(.10 if kind=='walk' else .05)*np.sin(w+.4); k['body'][2]=.028*np.sin(w); k['neck']=np.array([-.22+.035*np.cos(2*w),-.03*np.sin(w)]); k['head']=np.array([.03*np.cos(2*w+.5),0,0]); k['tail']=np.array([.12 if kind=='walk' else .45,.16*np.sin(w+.8),0]); k['jaw'][0]=.03 if kind=='walk' else .14
        if cervid_run:
            k['tail']=np.array([-.05,.08*np.sin(w),0.]); k['ear'][0]=.08; k['jaw'][0]=0.
        k['gait']=kind
        fr.append(k)
    return fr,A['T'],A['st']/(A['du']*A['T'])
STALK=dict(root=(0,-.09,-.02),neck=(-.42,0),head=(.10,0,0),tail=(.35,0,0),ear=(.35,),flex=(.06,),jaw=(.10,),fl=(.02,0,.05,0),fr=(-.02,0,-.03,0),hl=(.02,0,-.02,0),hr=(-.02,0,.05,0))
SIDE=dict(lie=(1,),body=(0,0,1.50),root=(.05,-.60,0),neck=(-.30,.15),head=(-.05,.1,0),tail=(-.2,.2,.1),fl=(.0,.05,.12,.4),fr=(.0,.10,.05,.5),hl=(.0,.06,.03,.3),hr=(.0,.11,-.06,.3),flex=(.08,),jaw=(.12,))
def clips(sp):
    C={}; br=lambda t,p:np.sin(2*np.pi*t/p)
    fr=[]; 
    for i in range(6*FPS+1):   # 서 있기: 숨, 고개 돌림, 귀, 꼬리
        t=i/FPS; k={a:np.array(b,float) for a,b in K0.items()}; w=lambda a,b:float(sm(a,a+.35,t)*(1-sm(b,b+.35,t))); k['root'][1]=.004*br(t,3); k['flex'][0]=.012*br(t,3); k['neck']=np.array([-.05+.015*br(t,3),.38*w(1.4,2.7)-.30*w(3.9,5.1)]); k['head']=np.array([.03*br(t,3)-.05*w(1.4,2.7),.25*w(1.5,2.7)-.2*w(4.,5.1),.05*w(1.6,2.4)]); k['tail']=np.array([-.05,.10*br(t,2)+.02*br(t,.75),0]); k['ear'][0]=.25*w(.7,.8)+.2*w(4.4,4.5); k['fl'][2]=.03; k['hr'][2]=-.04; k['jaw'][0]=.03+.03*max(0,br(t,3)); fr.append(k)
    C['idle']=(fr,6.,True,0)
    for g in('walk','trot','run'): f,T,v=gait(g,sp); C[g]=(f,T,True,v)
    K=lambda n,keys,base={},loop=False:C.__setitem__(n,(*keyed(keys,base),loop,0))
    fr=[]
    for i in range(3*FPS+1): t=i/FPS; k={a:np.array(b,float) for a,b in dict(K0,**STALK).items()}; k['root'][1]+=.006*br(t,1.5); k['neck'][1]=.05*br(t,3); k['tail'][1]=.09*br(t,1.5); k['jaw'][0]=.14+.05*br(t,.75); k['head'][0]+=.03*br(t,1.5); fr.append(k)
    C['guard']=(fr,3.,True,0)
    K('bite',[(0,{}),(.26,dict(root=(0,-.15,-.16),flex=(.30,),neck=(-.30,0),head=(.12,0,0),jaw=(.12,),ear=(.7,))),(.40,dict(root=(0,.02,.30),flex=(-.12,),neck=(-.10,0),head=(.10,0,0),jaw=(.82,),fl=(.02,.10,.44,.6),fr=(-.02,.05,.36,.4),hl=(.02,0,.0,.5),hr=(-.02,0,.05,.5),body=(.10,0,0))),(.48,dict(root=(0,-.02,.42),jaw=(.04,),head=(-.10,0,0),fl=(.03,0,.50,0),fr=(-.03,0,.42,0))),(.60,dict(head=(-.12,.35,.15),neck=(-.24,.15),body=(0,0,0))),(.72,dict(head=(-.12,-.35,-.15),neck=(-.24,-.15))),(1.10,dict(STALK,body=(0,0,0)))],STALK)
    K('snap',[(0,{}),(.12,dict(neck=(-.20,0),root=(0,-.10,-.08),jaw=(.3,))),(.22,dict(neck=(-.38,0),root=(0,-.07,.14),jaw=(.78,),head=(.12,0,.2))),(.29,dict(jaw=(.02,),head=(-.04,0,.1))),(.62,dict(STALK))],STALK)
    K('claw',[(0,{}),(.24,dict(root=(-.02,-.02,-.08),body=(.16,0,-.08),neck=(-.22,.15),fr=(-.10,.46,.14,.6),fl=(.05,0,.02,0),flex=(.12,),jaw=(.4,))),(.38,dict(root=(.03,-.06,.16),body=(-.02,.06,.10),fr=(.18,.24,.52,-.3),neck=(-.30,-.12),jaw=(.7,))),(.50,dict(fr=(.16,.0,.34,0),root=(.02,-.09,.14),body=(-.04,0,.02))),(.92,dict(STALK,body=(0,0,0)))],STALK)
    K('pounce',[(0,{}),(.40,dict(root=(0,-.24,-.20),flex=(.42,),neck=(-.36,0),jaw=(.1,),ear=(.8,),tail=(.2,0,0))),(.56,dict(root=(0,.24,.50),body=(.34,0,0),flex=(-.28,),neck=(-.02,0),jaw=(.6,),fl=(.03,.62,.85,.2),fr=(-.03,.56,.78,.3),hl=(.02,.0,.05,.9),hr=(-.02,.0,.02,.9),tail=(1.,0,0))),(.80,dict(root=(0,.34,1.45),body=(.02,0,0),flex=(.0,),fl=(.03,.42,1.90,-.2),fr=(-.03,.38,1.82,-.2),hl=(.02,.32,1.05,.8),hr=(-.02,.30,1.0,.8),jaw=(.85,))),(.98,dict(root=(0,-.06,2.02),body=(-.16,0,0),flex=(.34,),fl=(.04,0,2.22,0),fr=(-.04,0,2.12,0),hl=(.02,.14,1.80,.5),hr=(-.02,.12,1.76,.5),jaw=(.05,),neck=(-.45,0))),(1.12,dict(root=(0,-.14,2.10),body=(0,0,0),hl=(.03,0,1.98,0),hr=(-.03,0,2.10,0))),(1.45,{**STALK,'root':(0,-.09,2.08),'fl':(.02,0,2.15,0),'fr':(-.02,0,2.07,0),'hl':(.02,0,2.08,0),'hr':(-.02,0,2.15,0)})],STALK)
    K('howl',[(0,{}),(.55,dict(root=(0,-.03,-.05),neck=(-.38,0),head=(-.15,0,0))),(1.15,dict(root=(0,.0,-.02),body=(.08,0,0),neck=(.62,0),head=(.85,0,0),jaw=(.42,),ear=(.9,),tail=(-.1,0,0))),(2.5,dict(neck=(.66,.06),head=(.90,0,.05),jaw=(.46,))),(3.1,dict(neck=(-.05,0),head=(0,0,0),jaw=(.05,),ear=(0,),body=(0,0,0),root=(0,0,0)))])
    K('growl',[(0,{}),(.30,dict(root=(0,-.12,-.08),flex=(.16,),neck=(-.45,0),head=(.16,0,0),jaw=(.30,),ear=(1.,))),(.55,dict(head=(.18,.14,.05),jaw=(.42,))),(.80,dict(head=(.18,-.14,-.05),jaw=(.30,))),(1.05,dict(head=(.18,.10,.03),jaw=(.44,))),(1.5,dict(STALK))],STALK)
    K('hit',[(0,{}),(.08,dict(root=(.03,-.06,-.10),bend=(.30,),neck=(-.20,.45),head=(.1,.2,.2),jaw=(.45,),ear=(1.,))),(.20,dict(root=(.02,-.10,-.14),bend=(.15,),fr=(-.03,0,-.12,0))),(.55,dict(STALK,bend=(0,)))],STALK)
    K('stagger',[(0,{}),(.10,dict(root=(.08,-.10,-.16),body=(.05,0,.16),bend=(.32,),neck=(-.15,.5),head=(.2,.2,.2),jaw=(.5,),ear=(1.,),fl=(.12,.05,-.05,.3))),(.32,dict(root=(.12,-.16,-.26),body=(-.06,0,.05),neck=(-.55,-.2),head=(-.1,-.1,0),fl=(.14,0,-.16,0),fr=(.04,.03,-.24,.3),hl=(.12,0,-.20,0))),(.60,dict(root=(.06,-.14,-.20),neck=(-.55,.15),fr=(.02,0,-.20,0),hr=(.03,0,-.16,0))),(.85,dict(STALK,body=(0,0,0),bend=(0,)))],STALK)
    K('knock_down',[(0,{}),(.12,dict(root=(.10,.05,-.12),body=(.10,0,.55),neck=(.1,.3),jaw=(.6,),fl=(.10,.25,.05,.6),fr=(.10,.20,0,.6),hl=(.10,.18,-.02,.6),hr=(.12,.14,-.05,.6),ear=(1.,))),(.34,dict(SIDE,root=(.26,-.56,-.18))),(.46,dict(root=(.28,-.555,-.18),body=(0,0,1.46),neck=(-.10,.25))),(.62,dict(SIDE,root=(.28,-.60,-.18))),(.95,dict(SIDE,root=(.28,-.60,-.18)))],STALK)
    K('get_up',[(0,{}),(.30,dict(neck=(.05,.55),head=(.1,.3,0),body=(0,0,1.15),root=(.24,-.56,-.16),fl=(.02,.16,.14,.4),fr=(.02,.18,.08,.4))),(.60,dict(lie=(0,),body=(.12,0,.12),root=(.18,-.36,-.16),fl=(.20,0,.06,0),fr=(.14,0,-.02,0),hl=(.20,.0,-.06,0),hr=(.12,.0,-.02,0),neck=(-.1,.1),head=(0,0,0),flex=(.25,))),(.88,dict(root=(.08,-.12,-.08),body=(0,0,0),fl=(.12,0,.04,0),fr=(.06,0,-.04,0),hl=(.12,0,-.04,0),hr=(.06,0,0,0))),(1.2,dict(STALK))],dict(STALK,**dict(SIDE,root=(.28,-.60,-.18))))
    K('die',[(0,{}),(.16,dict(root=(.02,-.04,-.05),neck=(.10,.3),jaw=(.5,),ear=(1.,),head=(.3,0,.1))),(.55,dict(root=(.02,-.30,-.02),body=(-.16,0,.10),neck=(-.35,.1),head=(-.2,0,.1),fl=(.06,0,.10,.3),fr=(-.02,0,-.04,.4),flex=(.12,),jaw=(.3,))),(.95,dict(SIDE,root=(.18,-.57,0))),(1.10,dict(root=(.19,-.565,0),neck=(-.18,.2))),(1.35,dict(SIDE,root=(.19,-.60,0))),(1.9,dict(SIDE,root=(.19,-.605,0),jaw=(.16,)))])
    K('sit',[(0,{}),(.7,dict(body=(.62,0,0),root=(0,-.19,-.08),hl=(.045,0,.17,-.0),hr=(-.045,0,.17,-.0),neck=(-.42,0),head=(-.05,0,0),tail=(-.35,.3,-.4),flex=(.22,))),(1.0,dict(neck=(-.38,0)))])
    K('sniff',[(0,{}),(.6,dict(root=(0,-.05,.02),body=(-.10,0,0),neck=(-1.05,.0),head=(-.35,0,0))),(1.0,dict(neck=(-1.10,.18))),(1.4,dict(neck=(-1.05,-.14),head=(-.30,0,0))),(1.8,dict(neck=(-1.08,.08))),(2.5,dict(K0))])
    hf=sp.get('hoof',0); D=-1.0*sp.get('reach',1.)
    fr=[]
    for i in range(8*FPS+1):   # 풀 뜯기: 고개를 숙여 뜯고, 씹고, 반 걸음 옮기고, 가끔 고개를 든다
        t=i/FPS; k={a:np.array(b,float) for a,b in K0.items()}; dn=float(sm(0,.9,t)*(1-sm(5.7,6.5,t))); nib=max(0,br(t,.62)); k['neck']=np.array([-.05+D*dn+.05*dn*br(t,1.24),.20*dn*br(t,4.)]); k['head']=np.array([(.22 if hf else -.20)*dn+.07*dn*br(t,.62),.10*dn*br(t,2.),.05*dn*br(t,1.3)]); k['jaw'][0]=(.07+.10*nib)*(1. if dn>.5 else .8); k['root']=np.array([0,-.030*dn,.03*dn]); k['body'][0]=(-.16 if hf else -.12)*dn; k['fr'][2]=.10*dn; k['fr'][1]=.05*float(np.exp(-((t-.45)/.18)**2)); k['fl'][2]=-.05*dn; k['tail']=np.array([-.05,.34*br(t,1.6)*(.4+.6*max(0,br(t,8.))),.10*br(t,.8)]); k['ear'][0]=.35*float(sm(2.,2.1,t)*(1-sm(2.3,2.4,t)))+.3*float(sm(6.8,6.9,t)*(1-sm(7.1,7.2,t))); fr.append(k)
    C['graze']=(fr,8.,True,0)
    LY=dict(root=(0,-.40 if hf else -.36,0),fl=(.035,.02,.16,-.1),fr=(-.035,.02,.12,-.1),hl=(.06,.02,.22,0),hr=(-.06,.02,.20,0),neck=(.10,0),tail=(-.30,.35,-.1))
    fr=[]
    for i in range(6*FPS+1):   # 엎드려 쉬기: 숨 쉬고 되새김질한다
        t=i/FPS; k={a:np.array(b,float) for a,b in dict(K0,**LY).items()}; k['root'][1]+=.006*br(t,3); k['flex'][0]=.02*br(t,3); k['neck']=np.array([(.08 if hf else -.10)+.03*br(t,3),.30*br(t,6)]); k['head']=np.array([.04*br(t,3),.12*br(t,6.),.0]); k['jaw'][0]=(.05+.09*max(0,br(t,.75))) if hf else .02; k['tail'][1]+=.12*br(t,1.5); k['ear'][0]=.3*float(sm(2.,2.1,t)*(1-sm(2.4,2.5,t))); fr.append(k)
    C['lie']=(fr,6.,True,0)
    if not hf:   # 개·고양이: 앉아서 꼬리 흔들기, 고양이 세수
        SI=dict(body=(.62,0,0),root=(0,-.19,-.08),hl=(.045,0,.17,0),hr=(-.045,0,.17,0),neck=(-.38,0),head=(-.05,0,0),tail=(-.35,.3,-.4),flex=(.22,)); fr=[]; fq=.42 if sp['name']=='dog' else 2.4
        for i in range(int(4.8*FPS)+1): t=i/FPS; k={a:np.array(b,float) for a,b in dict(K0,**SI).items()}; k['tail'][1]=(.55 if sp['name']=='dog' else .30)*br(t,fq/ (1 if sp['name']=='dog' else 1)); k['head'][1]=.22*br(t,4.8); k['head'][2]=.16*float(sm(1.6,1.9,t)*(1-sm(3.,3.4,t))); k['jaw'][0]=.10+.06*br(t,.4) if sp['name']=='dog' else .0; k['ear'][0]=.2*float(sm(3.6,3.7,t)*(1-sm(4.1,4.2,t))); fr.append(k)
        C['sit_loop']=(fr,4.8,True,0); fr=[]
        for i in range(int(3.6*FPS)+1):
            t=i/FPS; q=float(sm(.0,.5,t)*(1-sm(3.1,3.6,t))); k={a:np.array(b,float) for a,b in dict(K0,**SI).items()}; k['fr']=np.array([.0*q-.0,.30*q+.055*q*br(t,.6),.12*q+.03*q*br(t,.6),.9*q]); k['neck']=np.array([-.38-.22*q+.05*q*br(t,.6),-.10*q]); k['head']=np.array([-.05-.25*q+.10*q*br(t,.6),-.12*q,-.10*q]); k['jaw'][0]=.12*q*max(0,br(t,.6)); fr.append(k)
        C['lick']=(fr,3.6,True,0)
    return C

def nd_er(m):
    from scipy import ndimage as nd
    return nd.binary_erosion(m,iterations=5)
def skin(name,out):
    from PIL import Image
    from scipy import ndimage as nd
    im,fg=outline(name); h,w,_=im.shape
    fg=nd.binary_erosion(fg&~polymask(name,fg.shape,True),iterations=3)
    ix=nd.distance_transform_edt(~fg,return_distances=False,return_indices=True); im=im[ix[0],ix[1]]; far=nd.distance_transform_edt(~fg); bl=nd.gaussian_filter(im,(5,5,0)); k_=np.clip(far/26,0,1)[:,:,None]*.0; im=im*(1-k_)+bl*k_; o=Image.fromarray(im.clip(0,255).astype('u1')).resize((1024,512),Image.LANCZOS); o.save(f'{out}/{name}_skin.jpg',quality=88); return im.reshape(-1,3).mean(0)
# ---------- GLB 쓰기 ----------
class Glb:
    def __init__(s): s.b=bytearray(); s.j={'asset':{'version':'2.0','generator':'sea-ledger beast.py'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[],'meshes':[],'materials':[],'skins':[],'animations':[],'accessors':[],'bufferViews':[],'buffers':[{}]}
    def acc(s,a,ty,ct,mm=False,tgt=None,norm=False):
        while len(s.b)%4: s.b.append(0)
        v={'buffer':0,'byteOffset':len(s.b),'byteLength':a.nbytes}; v.update({'target':tgt} if tgt else {}); s.j['bufferViews'].append(v); s.b+=a.tobytes(); d={'bufferView':len(s.j['bufferViews'])-1,'componentType':ct,'count':len(a),'type':ty}
        if norm: d['normalized']=True
        if mm: d['min']=np.atleast_1d(a.min(0)).tolist(); d['max']=np.atleast_1d(a.max(0)).tolist()
        s.j['accessors'].append(d); return len(s.j['accessors'])-1
    def save(s,p):
        while len(s.b)%4: s.b.append(0)
        s.j['buffers'][0]['byteLength']=len(s.b); j=json.dumps(s.j,separators=(',',':')).encode(); j+=b' '*(-len(j)%4); open(p,'wb').write(struct.pack('<III',0x46546C67,2,28+len(j)+len(s.b))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(s.b),0x4E4942)+bytes(s.b))
def write(s,out):
    s=dict(s)
    if s.get('auto'): autoset(s)
    if s['name'] in SLICED: s['slice']=1
    if s.get('ref'): r=REF[s['ref']]; x0=(r['chest'][0]+r['pelvis'][0])/2; s['eyeyz']=((r['g']-r['eye'][1])*r['m'],(x0-r['eye'][0])*r['m'])
    import heads as HD
    J,P,N,v,t,n,W,dist=build(s); S=s['scale']; ln,col,cb=coat(s,J,v,n,dist); print(s['name'],'원화 겹침 전체 %.3f 머리 %.3f'%score(s,v,t)) if s.get('ref') and s['ref'] in REF else None; 
    if s['name'] in SHEETS:
        body,head=score(s,v,t)
        if not (body>=.85 and head>=.75): raise ValueError('측면 몸통 또는 머리 일치도 부족')
    if s['_head_sheet'] and s.get('slice'):
        r_=REF[s['ref']]; no_,he_=np.array(r_['nose'],float),np.array(r_['head'],float); ax_=he_-no_; Pb=np.stack([x0-v[:,2]/r_['m'],r_['g']-v[:,1]/r_['m']],1); qh=((Pb-no_)@ax_)/(ax_@ax_); dn_=np.linalg.norm(Pb-no_,axis=1)/np.linalg.norm(ax_); wob_=noise(v/S,14)*.25; hw=(1-sm(.95,1.55,np.maximum(qh,dn_*.86)+wob_-.12)); hk_,hR_,hT_=HD.fit(s['ref'],r_); fg_=HD.sheet(s['ref'])[1][:,:500]; fu_=fg_[::-1].cumsum(0)[::-1]>0; in_=HD.nd.distance_transform_edt(np.pad(fu_,2,mode='edge'))[2:-2,2:-2]; hp_=hT_(Pb); ins=HD.nd.map_coordinates(in_,[np.clip(hp_[:,1],0,fg_.shape[0]-1),np.clip(hp_[:,0],0,499)],order=1); ins=np.where((hp_[:,1]<0)|(hp_[:,1]>=fg_.shape[0]),0,ins); hw=hw*np.where(qh<.62,1,sm(3,26,ins)); s['_hw']=hw   # 머리 원화가 끝나는 곳(목 잘린 자리)에서는 몸 무늬로 넘어간다
    parts={'body':(v,t,n,W,col,ln,cb)}; parts.update(extras(s,J,N,dist)); g=Glb(); j=g.j; B={x:i for i,x in enumerate(N)}
    j['nodes'].append({'name':s['name'],'children':[1]})
    for x in N: j['nodes'].append({'name':x,'translation':(J[x]-(J[P[x]] if P[x] else 0)).tolist()})
    for x in N:
        c=[B[y]+1 for y in N if P[y]==x]
        if c: j['nodes'][B[x]+1]['children']=c
    ib=np.tile(np.eye(4),(len(N),1,1)); 
    for x in N: ib[B[x],3,:3]=-J[x]
    j['skins'].append({'joints':[i+1 for i in range(len(N))],'skeleton':1,'inverseBindMatrices':g.acc(ib.reshape(-1,16).astype('<f4'),'MAT4',5126)})
    for nm,(p,t_,n_,W_,c_,l_,cb_) in parts.items():
        if s['name'] in SHEETS:
            a,b,c=p[t_].astype('f4').transpose(1,0,2)
            t_=t_[np.linalg.norm(np.cross(b-a,c-a),axis=1)>1e-7]
        top=np.argsort(-W_,1)[:,:4]; w=np.take_along_axis(W_,top,1); w/=w.sum(1,keepdims=True); top=np.where(w>0,top,0); f=lambda a,ty:g.acc(np.ascontiguousarray(a).astype('<f4'),ty,5126,tgt=34962)
        at={'POSITION':g.acc(p.astype('<f4'),'VEC3',5126,True,34962),'NORMAL':f(n_,'VEC3'),'TANGENT':f(np.concatenate([cb_,np.ones((len(p),1))],1),'VEC4'),'TEXCOORD_0':f(p[:,:2],'VEC2'),'TEXCOORD_1':f(np.stack([p[:,2],l_],1),'VEC2'),'COLOR_0':f(np.concatenate([c_,(s['_hw'][:,None] if nm=='body' and '_hw' in s else np.ones((len(p),1)))],1),'VEC4'),'JOINTS_0':g.acc(np.ascontiguousarray(top.astype('u1')),'VEC4',5121,tgt=34962),'WEIGHTS_0':f(w,'VEC4')}
        j['materials'].append({'name':nm,'doubleSided':nm=='ears'}); j['meshes'].append({'name':nm,'primitives':[{'attributes':at,'indices':g.acc(np.ascontiguousarray(t_).reshape(-1).astype('<u4'),'SCALAR',5125,tgt=34963),'material':len(j['materials'])-1}]}); j['nodes'].append({'name':nm,'mesh':len(j['meshes'])-1,'skin':0}); j['nodes'][0]['children'].append(len(j['nodes'])-1)
    R=Rig(J,P,N,S); R.stand=s.get('stand',(0,0)); info={}
    for nm,(fr,L,lp,sp) in clips(s).items():
        Q,ro=R.bake(fr); ti=g.acc(np.linspace(0,L,len(ro)).astype('<f4'),'SCALAR',5126,True); an={'name':'sit_hold' if nm=='sit_loop' else nm,'samplers':[],'channels':[]}
        def ch(x,pt,a,ty): an['samplers'].append({'input':ti,'output':g.acc(a.astype('<f4'),ty,5126),'interpolation':'LINEAR'}); an['channels'].append({'sampler':len(an['samplers'])-1,'target':{'node':B[x]+1,'path':pt}})
        for x in Q: ch(x,'rotation',Q[x],'VEC4')
        ch('pelvis','translation',ro-J['root'],'VEC3'); j['animations'].append(an); info[nm]={'length':round(L,3),'loop':bool(lp),'speed':round(sp*S,3)}
    os.makedirs(out,exist_ok=True); g.save(f"{out}/{s['name']}.glb"); jf=out+'/beasts.json'; d=json.load(open(jf)) if os.path.exists(jf) else {}; mean=skin(s['ref'],out) if s.get('ref') else None; hu=[]
    if '_hw' in s:
        r=REF[s['ref']]; hk,hR,hT=HD.fit(s['ref'],r); o=hT((x0,r['g'])); a=hk*hR@np.array([-1/r['m'],0]); b=hk*hR@np.array([0,-1/r['m']]); hu=[o[0]/1000,a[0]/1000,b[0]/1000,o[1]/667,a[1]/667,b[1]/667,hk/r['m']/1000,HD.H_[s['ref']][1][0]/1000,HD.H_[s['ref']][1][1]/667,HD.H_[s['ref']][2]/1000*(1 if s['ref'] in HD.FRONT_EYE else -1),HD.EYE_R.get(s['ref'],17)/1000]; im_,fg_=outline(s['ref']); H0,W0=fg_.shape; yy,xx=np.mgrid[0:H0,0:W0]; mk=nd_er(fg_)&(xx/W0*1000<r['head'][0])&(yy/H0*500<max(r['nose'][1],r['head'][1])+70)&(yy/H0*500>r['eye'][1]-20); HD.texture(s['ref'],out,im_,mk)
    d[s['name']]={'clips':info,'uv':[round(x,5) for x in s['uv']] if s.get('ref') else [],'head':[round(float(x),6) for x in hu],'size':[round(float(x),3) for x in (v.max(0)-v.min(0))]}; json.dump(d,open(jf,'w'),indent=1)
    print(s['name'],{k:len(x[1]) for k,x in parts.items()},os.path.getsize(f"{out}/{s['name']}.glb")//1024,'KB')
def score(s,v,t):
    """원화 윤곽과 만든 몸 옆그림자의 겹침(1 = 똑같음): 전체, 머리"""
    from PIL import Image,ImageDraw
    r=REF[s['ref']]; g,_=silhouette(s['ref']); g=g&~polymask(s['ref'],g.shape,True); x0=(r['chest'][0]+r['pelvis'][0])/2; X=x0-v[:,2]/r['m']; Y=r['g']-v[:,1]/r['m']; im=Image.new('1',(1000,500)); d=ImageDraw.Draw(im)
    for f in t: d.polygon([(X[i],Y[i]) for i in f],fill=1)
    a=np.array(im); xh=int(r['head'][0]); iou=lambda A,B:(A&B).sum()/max(1,(A|B).sum()); yb=int(r['elb'][1]); xt=int(r['tail1'][0]); return iou(a[:yb,:xt],g[:yb,:xt]),iou(a[:yb,:xh],g[:yb,:xh])
def fresh_quadruped(species,out,reference):
    """Shared measured-sheet path for new, independent mammal art only.
    No legacy REF, HAND, head-sheet image or old asset mesh is read.
    Existing leopard and standard maker command paths remain unchanged.
    """
    import auto
    from pathlib import Path
    from PIL import Image
    profiles=json.loads(Path(__file__).with_name('quadruped_family_profiles.json').read_text())
    p=profiles.get(species,{})
    a=p.get('source_anatomy')
    if p.get('maker_arg')!='source_family' or p.get('source_hold') or not isinstance(a,dict):
        raise ValueError('unconfigured independent source family')
    if any(os.path.exists(os.path.join(out,n)) for n in (species+'.glb',species+'_skin.jpg','beasts.json')):
        raise ValueError('existing output preserved')
    SHEETS[species]=reference
    REF.pop(species,None); _SIL.pop(species,None)
    im,fg=outline(species); h,w=fg.shape; legs=auto.legs(fg)
    if len(legs)!=4 or min(len(q['tr']) for q in legs)<h*.15:
        raise ValueError('four distinct original leg tracks required; correct side source')
    floor=[q['bot'] for q in legs]
    if max(floor)-min(floor)>22:
        raise ValueError('four feet must share neutral floor')
    x0=float(np.where(fg)[1].min())*1000/w
    xf=legs[0]['tr'][-1,1]; xb=legs[-1]['tr'][-1,1]
    if not 70<xf-x0<370 or not 200<xb-xf<625:
        raise ValueError('left-facing quadruped source needed')
    def middle(x):
        top,bottom=auto.column(fg,x)
        if bottom<=top: raise ValueError('disconnected side silhouette')
        return (top+bottom)*.5
    cervid=a.get('family')=='cervid_palmate_hoof'
    if cervid:
        # Horn-bearing silhouette crosses the face columns; actual source landmarks
        # identify head and short tail while common auto measures all four hoof tracks.
        if not a['shape'].get('hoof') or not a.get('source_antler_profile'):
            raise ValueError('cervid hoof and source antler profile required')
        if set(a['hand'])!=set(('nose','eye','ear','head','neck2','neck1','tail1','tail2','tail3','tail4','tail5')):
            raise ValueError('exact measured cervid source landmarks required')
        hand=dict(m=float(a['scale_m_per_unit']),**a['hand'])
        CUT[species]=a['side_cut']; CUTX[species]=[]
    else:
        nose=x0+8; head=x0+.55*(xf-x0); neck=x0+.85*(xf-x0)
        top,low=auto.column(fg,head)
        end=float(np.where(fg)[1].max())*1000/w-6
        if end-xb<65: raise ValueError('tail source indistinct')
        hand=dict(m=a['total_length_m']/(end+6-x0),nose=(nose,middle(nose)),
            eye=(head-.15*(head-x0),top+.42*(low-top)),ear=(head,top),
            head=(head,middle(head)),neck2=(neck,middle(neck)),neck1=(xf,middle(xf)),
            tail1=(xb,auto.column(fg,xb)[0]+35))
        for i,x in enumerate(np.linspace(xb,end,5)[1:],2):hand['tail'+str(i)]=(x,middle(x))
    with Image.open(reference) as sheet:
        lower=np.asarray(sheet.convert('RGB').resize((512,512)),float)[256:]
    widths=[]
    for panel in np.split(lower,2,axis=1):
        mask=np.max(abs(panel-np.median(panel[:5],axis=(0,1))),axis=2)>30
        rows=np.where(mask.any(1))[0]
        if len(rows)<20:raise ValueError('front/rear missing')
        widths.append(np.median(mask[rows[len(rows)//3:2*len(rows)//3]].sum(1))/len(rows))
    if not (.15<min(widths)<=max(widths)<.85 and min(widths)>.65*max(widths)):
        raise ValueError('front/rear widths inconsistent')
    HAND[species]=hand
    spec=W_(species,front=0,fresh_source=True,**a['shape'])
    if cervid:
        spec['source_antler_profile']=a['source_antler_profile']
        spec['gait_family']='cervid_fast_trot'
        SPEC[species]=spec  # avoid old source horn masks in this isolated producer
    autoset(spec)
    if not cervid:
        spec['thick']=float(np.clip(spec['thick']*.7+np.mean(widths)*.9,.78,1.4))
    print('fresh source',species,'leg tracks',len(legs),'front/rear widths',widths)
    write(spec,out)

if __name__=='__main__':
    if sys.argv[1]=='source_family' and len(sys.argv)==5:
        fresh_quadruped(sys.argv[4],sys.argv[2],sys.argv[3])
    elif sys.argv[1]=='leopard' and len(sys.argv)==4:
        # 표범 전용. 전신 측면에서 몸통과 다리를 실측하고 앞뒤 폭으로 두께를 제한한다.
        import auto
        from PIL import Image
        if any(os.path.exists(os.path.join(sys.argv[2],n)) for n in ('leopard.glb','leopard_skin.jpg')):
            raise SystemExit('기존 표범 보존')
        SHEETS['leopard']=sys.argv[3]
        im,fg=outline('leopard')
        h,w=fg.shape
        legs=auto.legs(fg)
        if len(legs)!=4: raise ValueError('표범 네 발이 모두 보이는 원화 필요')
        x0=float(np.where(fg)[1].min())*1000/w
        xf=legs[0]['tr'][-1,1]; xb=legs[-1]['tr'][-1,1]
        if not (70<xf-x0<370 and 200<xb-xf<625): raise ValueError('왼쪽을 향한 측면 필요')
        def middle(x):
            top,bottom=auto.column(fg,x)
            if bottom<=top: raise ValueError('측면 윤곽 단절')
            return (top+bottom)*.5
        nose=x0+8; head=x0+.55*(xf-x0); neck=x0+.85*(xf-x0)
        top,low=auto.column(fg,head)
        tail_end=float(np.where(fg)[1].max())*1000/w-6
        if tail_end-xb<65: raise ValueError('꼬리 분리 불충분')
        hand=dict(m=.002,nose=(nose,middle(nose)),eye=(head-.15*(head-x0),top+.42*(low-top)),
                  ear=(head,top),head=(head,middle(head)),neck2=(neck,middle(neck)),
                  neck1=(xf,middle(xf)),tail1=(xb,auto.column(fg,xb)[0]+35))
        for i,x in enumerate(np.linspace(xb,tail_end,5)[1:],2): hand['tail'+str(i)]=(x,middle(x))
        with Image.open(sys.argv[3]) as sheet:
            lower=np.asarray(sheet.convert('RGB').resize((512,512)),float)[256:]
        widths=[]
        for panel in np.split(lower,2,axis=1):
            mask=np.max(abs(panel-np.median(panel[:5],axis=(0,1))),axis=2)>30
            rows=np.where(mask.any(1))[0]
            widths.append(np.median(mask[rows[len(rows)//3:2*len(rows)//3]].sum(1))/len(rows))
        if not (.15<min(widths)<=max(widths)<.85 and min(widths)>.65*max(widths)): raise ValueError('정면·후면 폭 불일치')
        HAND['leopard']=hand
        spec=W_('leopard',ear=.60,round=1.,front=0,fur=.34,mane=.65,tailfur=.55,tailr=1.,coat='leopard',mw=1.18)
        autoset(spec)
        spec['thick']=float(np.clip(spec['thick']*.7+np.mean(widths)*.9,.78,1.4))
        write(spec,sys.argv[2])
    else:
        for x in (sys.argv[1].split(',') if sys.argv[1]!='all' else SPEC): write(SPEC[x],sys.argv[2])
