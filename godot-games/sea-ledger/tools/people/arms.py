"""직업별 무기·도구를 코드로 만든다. 단위 m, 손잡이 쥐는 곳이 원점, 날은 +Y, 날 넓은 면은 X. 조각 이름 = 재질"""
from wear import *
def lath(prof,n=16,sx=1,sz=1,c=(0,0)):
    return tube([[np.array([c[0]+np.sin(a)*r*sx,y,c[1]+np.cos(a)*r*sz]) for a in np.linspace(0,2*np.pi,n,endpoint=False)] for y,r in prof])
def blade(L,w0,w1,th,curve=0.0,y0=0.09,fuller=True,tip=.10,single=False):
    R=[]
    for t in np.linspace(0,1,34):
        y=y0+L*t; w=(w0+(w1-w0)*t)*(1 if t<1-tip else max(.02,((1-t)/tip)**.55)); x=curve*t*t*L; h=th*(1-.45*t); f=.45 if fuller and t<.62 else 1.0
        if single: s=[(-w,0),(-w*.82,h*.5),(w*.2,h),(w,h*.85),(w,-h*.85),(w*.2,-h),(-w*.82,-h*.5)]
        else: s=[(-w,0),(-w*.55,h*.72),(-w*.22,h*.95),(0,h*f),(w*.22,h*.95),(w*.55,h*.72),(w,0),(w*.55,-h*.72),(w*.22,-h*.95),(0,-h*f),(-w*.22,-h*.95),(-w*.55,-h*.72)]
        R.append([np.array([x+a,y,b]) for a,b in s])
    return tube(R)
def flat(P):  # 각진 날: 면마다 정점을 따로
    p,u,f=P; q=np.array([p[a] for k in f for a,_ in k]); v=np.array([u[b] for k in f for _,b in k]); g=[];i=0
    for k in f: g.append([(i+j,i+j) for j in range(len(k))]); i+=len(k)
    return q,v,g
def wrap(y0,y1,r,k=9): return lath([(y,r*(1+.10*abs(np.sin(np.pi*k*(y-y0)/(y1-y0))))) for y in np.linspace(y0,y1,k*6)],14,1,.78)
def curve(f,a,b,n,r,rz=None,tp=None): return sweep([np.array(f(t)) for t in np.linspace(a,b,n)],r,rz,8,taper=tp)
A={}
A['sword']={'steel':flat(blade(.80,.021,.013,.0042)),'iron':join(curve(lambda t:(t*.115,.075+.018*t*t,0),-1,1,15,.0075),ell(np.array([.115,.093,0]),np.array([.011]*3)),ell(np.array([-.115,.093,0]),np.array([.011]*3)),curve(lambda t:(.045*np.sin(t),.080,.040*np.cos(t)),0,2*np.pi,24,.005),lath([(-.105,.002),(-.100,.018),(-.085,.023),(-.070,.018),(-.064,.008)],16)),'grip':wrap(-.065,.070,.0125)}
A['cutlass']={'steel':flat(blade(.62,.022,.030,.0045,-.20,single=True,fuller=False,tip=.16)),'iron':join(curve(lambda t:(t*.060,.075,0),-1,1,9,.008),curve(lambda t:(-.060+.0*t-.012*np.sin(np.pi*t),.075-.165*t,0),0,1,14,.0055),curve(lambda t:(-.060*(1-t),-.090-.004*np.sin(t*3),0),0,1,6,.0055),lath([(-.100,.003),(-.094,.016),(-.075,.017),(-.066,.009)],14)),'grip':wrap(-.066,.070,.0135)}
A['dagger']={'steel':flat(blade(.23,.014,.009,.0036,y0=.065,fuller=False,tip=.35)),'iron':join(curve(lambda t:(t*.045,.055+.006*t*t,0),-1,1,9,.0055),lath([(-.072,.002),(-.066,.014),(-.055,.015),(-.048,.007)],12)),'grip':wrap(-.050,.052,.0105,7)}
def axh():
    R=[]
    for t in np.linspace(0,1,14):   # 도끼날: 자루 쪽에서 날 쪽으로
        x=-.012-.125*t; hi=.030+.060*t**1.8; lo=.030+.110*t**1.6; th=.016*(1-t)**.8+.0012; R.append([np.array([x,.50+a,b]) for a,b in ((hi,0),(hi*.6,th),(-lo*.4,th),(-lo,0),(-lo*.4,-th),(hi*.6,-th))])
    return flat(tube(R))
A['axe']={'steel':join(axh(),flat(curve(lambda t:(.012+.075*t,.505+.010*t,0),0,1,6,.013,tp=1-.85*np.linspace(0,1,6)))),'iron':lath([(.462,.018),(.466,.021),(.540,.021),(.544,.017)],14,1,.9),'wood':lath([(-.16,.012),(-.15,.016),(-.05,.0145),(.30,.0135),(.555,.0135),(.560,.002)],14,1,.78),'grip':wrap(-.10,.08,.0165,10)}
A['spear']={'steel':flat(blade(.26,.026,.018,.006,y0=1.12,fuller=False,tip=.45)),'iron':join(lath([(1.02,.014),(1.03,.017),(1.10,.016),(1.14,.009)],14),lath([(-.86,.002),(-.80,.013),(-.72,.014)],12)),'wood':lath([(-.80,.0130),(0,.0145),(1.08,.0125)],14)}
def shd():
    r=np.array([0.001,.05,.10,.16,.22,.28,.30]); return tube([[np.array([np.sin(a)*q,np.cos(a)*q,.045*(1-(q/.3)**2)]) for a in np.linspace(0,2*np.pi,40,endpoint=False)] for q in r])
riv=[ell(np.array([np.sin(a)*.275,np.cos(a)*.275,.014]),np.array([.008,.008,.006]),8,5) for a in np.linspace(0,2*np.pi,16,endpoint=False)]
A['shield']={'wood':shd(),'iron':join(tube([[np.array([np.sin(a)*q,np.cos(a)*q,z]) for a in np.linspace(0,2*np.pi,40,endpoint=False)] for q,z in ((.283,.016),(.306,.010),(.306,-.006),(.283,-.004))]),tube([[np.array([np.sin(a)*q,np.cos(a)*q,z]) for a in np.linspace(0,2*np.pi,28,endpoint=False)] for q,z in ((.085,.044),(.078,.056),(.060,.080),(.030,.096),(.001,.100))]),*riv)}
A['staff']={'wood':lath([(-.80,.010),(-.78,.0135),(0,.0145),(.52,.0135),(.60,.013)],14),'brass':join(ell(np.array([0,.630,0]),np.array([.026,.032,.026]),16,10),lath([(.56,.015),(.565,.018),(.60,.018),(.605,.014)],14),lath([(-.82,.002),(-.81,.014),(-.76,.0145)],12))}
def ringy(R,r,z=0,n=36): return sweep([np.array([np.sin(a)*R,np.cos(a)*R,z]) for a in np.linspace(0,2*np.pi,n,endpoint=False)],r,r*1.4,8,True)
sh=lambda g,d:(g[0]+np.array(d),g[1],g[2])
A['astrolabe']={'brass':sh(join(ringy(.085,.006),ringy(.052,.0035),curve(lambda t:(t*.085,0,0),-1,1,3,.0045,.003),curve(lambda t:(0,t*.085,0),-1,1,3,.0045,.003),curve(lambda t:(t*.080*.7,t*.080*.7,.008),-1,1,3,.006,.002),ell(np.zeros(3),np.array([.010,.010,.012])),ringy(.014,.003)),(0,-.135,0)),'iron':sh(ringy(.016,.003),(0,-.022,0))}
def bow():
    pr=[]; 
    for s in(-1,1): pr.append(curve(lambda t:(s*(.015+.30*t),.375-.10*t**1.7,0),0,1,14,.013,.009,1-.5*np.linspace(0,1,14)))
    return join(*pr)
A['crossbow']={'wood':join(rbox(np.array([0,.09,0]),np.array([.020,.30,.024]),6,16,14),rbox(np.array([0,-.24,-.012]),np.array([.017,.11,.032]),4,14,8)),'steel':bow(),'iron':join(curve(lambda t:(.0,.10-.0*t-.13*t,-.030-.026*np.sin(np.pi*t)),0,1,10,.0045),ell(np.array([0,.10,.026]),np.array([.013,.016,.010])),curve(lambda t:(.045*np.sin(t),.43+.045*np.cos(t),0),-2.6,2.6,14,.005)),'rope':join(curve(lambda t:(.31*t,.275-.17*(1-abs(t)),.012*(1-abs(t))),-1,1,9,.0024))}
def quiver(): return {}
for n,ms in A.items():
    g=Glb(); J=g.j; J['nodes'].append({'name':n,'children':[]})
    for k,(P,u,F) in ms.items():
        nv=vnormals(P,tris([[a for a,_ in q] for q in F])); o,t=split(F,u); p=P[o[:,0]]; J['materials'].append({'name':k,'doubleSided':True})
        J['meshes'].append({'name':k,'primitives':[{'attributes':{'POSITION':g.acc(p.astype('<f4'),'VEC3',5126,True,34962),'NORMAL':g.acc(nv[o[:,0]].astype('<f4'),'VEC3',5126,tgt=34962),'TEXCOORD_0':g.acc((u[o[:,1]]*10).astype('<f4'),'VEC2',5126,tgt=34962)},'indices':g.acc(np.array(t).reshape(-1).astype('<u4'),'SCALAR',5125,tgt=34963),'material':len(J['materials'])-1}]})
        J['nodes'].append({'name':k,'mesh':len(J['meshes'])-1}); J['nodes'][0]['children'].append(len(J['nodes'])-1)
    g.save(f'{sys.argv[1]}/arm_{n}.glb')
print(list(A))
