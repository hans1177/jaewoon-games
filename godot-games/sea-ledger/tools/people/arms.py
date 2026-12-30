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
# ---- 지역별 칼 (id 는 원본 Weapons.luau 그대로)
A['rapier']=A.pop('sword')
def sabre(L,w,cv,grip,guard,pom,tipw=.7,gl=.15,th=.0040):
    return {'steel':flat(blade(L,w,w*tipw,th,cv,y0=.075,single=True,fuller=False,tip=.14)),'brass':join(guard,pom),'grip':wrap(-gl/2-.01,.068,grip,int(gl*70))}
disc=lambda r,y,h=.006:lath([(y-h,.012),(y-h,r),(y+h,r),(y+h,.012)],26,1,.88)
A['katana']=sabre(.70,.0150,-.11,.0135,disc(.038,.072),lath([(-.165,.002),(-.163,.014),(-.150,.0145)],14),.8,.26)
A['hwando']=sabre(.66,.0155,-.13,.0135,disc(.031,.072),lath([(-.115,.002),(-.112,.016),(-.095,.0155)],14),.75,.17)
A['dao']=sabre(.64,.0165,-.09,.0135,disc(.040,.072,.004),lath([(-.115,.002),(-.112,.019),(-.095,.018)],12),1.35,.17)
cross=lambda w,d:join(curve(lambda t:(t*w,.070-d*t*t,0),-1,1,13,.0065),ell(np.array([w,.070-d,0]),np.array([.009]*3)),ell(np.array([-w,.070-d,0]),np.array([.009]*3)))
A['shamshir']=sabre(.76,.0140,-.30,.0130,cross(.070,-.004),curve(lambda t:(-.045*t*t,-.075-.035*t,0),0,1,9,.012),.55,.15)
A['talwar']=sabre(.72,.0165,-.24,.0125,cross(.055,.0),join(disc(.032,-.082,.004),ell(np.array([0,-.098,0]),np.array([.008,.014,.008]))),.7,.14)
A['longsword']={k:v for k,v in A['rapier'].items()}
del A['longsword']
fl=[flat(rbox(np.array([np.sin(a)*.034,.50,np.cos(a)*.034]),np.array([.020 if abs(np.sin(a))>.5 else .006,.052,.020 if abs(np.cos(a))>.5 else .006]),8,8,6)) for a in np.linspace(0,2*np.pi,8,endpoint=False)]
def fin(a):
    pts=[(.012,.44),(.046,.475),(.052,.51),(.040,.55),(.012,.575)]; R=[[np.array([np.sin(a)*r+np.cos(a)*e,y,np.cos(a)*r-np.sin(a)*e]) for e in(-.004,.004)]+[np.array([np.sin(a)*.006,y,np.cos(a)*.006])] for r,y in pts]; return flat(tube(R))
A['mace']={'iron':join(*[fin(a) for a in np.linspace(0,2*np.pi,7,endpoint=False)],lath([(.42,.013),(.60,.013),(.62,.006),(.635,.001)],14),lath([(-.17,.002),(-.16,.017),(-.14,.012)],12)),'wood':lath([(-.14,.0125),(.43,.0125)],14),'grip':wrap(-.12,.08,.0155,10)}
A['warhammer']={'steel':join(rbox(np.array([-.045,.53,0]),np.array([.042,.024,.024]),7,12,8),curve(lambda t:(.015+.12*t,.535-.05*t*t,0),0,1,10,.014,tp=1-.92*np.linspace(0,1,10)),curve(lambda t:(0,.55+.09*t,0),0,1,6,.010,tp=1-.9*np.linspace(0,1,6))),'iron':lath([(.36,.0155),(.56,.0165)],14,1,.85),'wood':lath([(-.17,.012),(.40,.0135)],14,1,.8),'grip':wrap(-.12,.08,.0165,10)}
m_=axh(); mm=(m_[0]*np.array([-1,1,1]),m_[1],m_[2]); A['doubleaxe']={k:v for k,v in A['axe'].items()}; A['doubleaxe']['steel']=join(m_,mm)
# ---- 활: 왼손에 세워 든다. 원점 = 줌통, 시위는 +X 쪽
def bw(L,bend,rec=.0,up=.5,r=.012,sib=.0):
    g=[];tips=[]
    for sg,ln in((1,L*up),(-1,L*(1-up))):
        f=lambda t:(-(0.012)+bend*t**1.7-rec*max(0,t-.68)**1.5*3.2-sib*np.sin(np.pi*min(1,t*1.5))*.5,sg*ln*(t-.10*rec*max(0,t-.7)*6*.2),0); g.append(curve(f,0,1,24,r,r*.72,1-.62*np.linspace(0,1,24))); tips.append(np.array(f(.97)))
    return join(*g),sweep([tips[0]*(1-t)+tips[1]*t for t in np.linspace(0,1,3)],.0014,n=5)
for n,q in {'english_longbow':(1.75,.20,0,.5,.0145),'japanese_yumi':(2.05,.24,.10,.64,.0125),'korean_gakgung':(1.12,.21,.62,.5,.0125),'chinese_recurve':(1.30,.23,.50,.5,.0135),'ottoman_composite':(1.10,.22,.70,.5,.0125)}.items():
    w_,st=bw(*q); A[n]={('wood' if 'long' in n or 'yumi' in n else 'horn'):w_,'rope':st,'grip':wrap(-.055,.055,.0155,8)}
# ---- 총: 총열 = +Y, 방아쇠 손이 원점. 개머리판은 뒤(-Y)로 처진다(-X 가 아래)
def barrel(y0,L,r,n=16,oct_=False): return lath([(y0,r*1.25),(y0+.05,r*1.25),(y0+.06,r*1.12),(y0+L*.5,r),(y0+L-.02,r*.92),(y0+L-.018,r*1.12),(y0+L,r*1.12),(y0+L,r*.55),(y0+L-.05,r*.5)],8 if oct_ else n)
def shift(g,d): return (g[0]+np.array(d),g[1],g[2])
def stock(kind,y1):
    if kind=='butt':  pr=[(-.38,-.075,.060,.021),(-.36,-.074,.062,.023),(-.20,-.052,.042,.021),(-.08,-.030,.026,.019),(.0,-.018,.021,.018),(.12,-.006,.021,.018),(.30,-.002,.018,.016),(y1,.0,.013,.012)]
    elif kind=='cheek': pr=[(-.19,-.085,.034,.019),(-.17,-.082,.040,.021),(-.09,-.050,.030,.019),(.0,-.018,.021,.017),(.14,-.004,.020,.017),(.32,-.002,.017,.015),(y1,.0,.013,.012)]   # 볼에 대는 짧은 개머리(다네가시마)
    else: pr=[(-.125,-.100,.020,.020),(-.115,-.094,.024,.023),(-.095,-.078,.019,.017),(-.040,-.036,.017,.014),(.0,-.010,.019,.015),(.07,.0,.017,.015),(y1,.002,.012,.012)]
    return tube([[np.array([x+np.sin(a)*rx,y,np.cos(a)*rz]) for a in np.linspace(0,2*np.pi,14,endpoint=False)] for y,x,rx,rz in pr])
def lock(kind,z=.020):
    pl=rbox(np.array([.008,.055,z]),np.array([.015,.070,.004]),5,14,6); tg=join(curve(lambda t:(-.030-.022*np.sin(np.pi*t),-.015+.075*t,0),0,1,10,.003),curve(lambda t:(-.022-.020*t,.018-.008*t*t,0),0,1,6,.0028))
    if kind=='match': x=[curve(lambda t:(.012+.045*np.sin(2.4*t),.030+.060*t*t,z+.006),0,1,12,.004),rbox(np.array([.026,.100,z]),np.array([.006,.014,.010]),5,10,6)]
    elif kind=='wheel': x=[shift(ell(np.zeros(3),np.array([.021,.021,.007]),16,8),(.006,.088,z+.004)),curve(lambda t:(.010+.045*np.sin(2.2*t),.150-.052*t,z+.008),0,1,12,.0045),ell(np.array([.046,.100,z+.008]),np.array([.009,.011,.006]))]
    else: x=[curve(lambda t:(.010+.050*np.sin(1.7*t),.045+.030*t,z+.007),0,1,12,.005),rbox(np.array([.052,.075,z+.007]),np.array([.008,.012,.006]),5,10,6),rbox(np.array([.034,.105,z+.004]),np.array([.018,.004,.009]),5,10,6)]
    return join(pl,tg,*x)
bands=lambda ys,r:join(*[lath([(y-.008,r),(y+.008,r)],16) for y in ys])
def gun(kind,lk,L,r,orn=None,oct_=False):
    d={'iron':join(shift(barrel(.075,L,r,oct_=oct_),(.012,0,0)),lock(lk)),'wood':stock(kind,L*(.86 if kind!='grip' else .62)+.05)}
    if orn: d['brass']=orn
    return d
rod=lambda L:shift(lath([(.12,.0032),(L*.95,.0032)],8),(-.014,0,0))
A['matchlock_musket']=gun('butt','match',1.02,.0135,shift(bands((.42,.80),.0195),(.006,0,0)),True); A['matchlock_musket']['rope']=curve(lambda t:(-.02-.10*np.sin(np.pi*t),.06+.10*t,.03+.01*np.sin(6*t)),0,1,20,.0032)
A['tanegashima']=gun('cheek','match',.98,.0125,shift(bands((.30,.52,.74),.0185),(.006,0,0)),True)
A['flintlock_musket']=gun('butt','flint',1.08,.0120,shift(bands((.40,.68,.96),.0180),(.006,0,0)))
A['wheellock_pistol']=gun('grip','wheel',.40,.0105,join(ell(np.array([-.106,-.128,0]),np.array([.025,.025,.025]),16,10),shift(bands((.26,),.0175),(.006,0,0))),True)
A['flintlock_pistol']=gun('grip','flint',.27,.0105,join(ell(np.array([-.102,-.122,0]),np.array([.024,.014,.021]),14,8),shift(bands((.20,),.0170),(.006,0,0))))
A['ottoman_kubur']=gun('grip','flint',.32,.0115,join(ell(np.array([-.106,-.126,0]),np.array([.019,.026,.019]),14,8),shift(bands((.13,.17,.21,.25,.29),.0182),(.006,0,0))))
# ---- 생활 도구: 원점 = 쥐는 곳, 일하는 끝 = +Y
def bristle():   # 싸리비: 가는 가지 다발이 끝으로 퍼진다
    rg=np.random.default_rng(3); g=[lath([(.78,.018),(.84,.034),(.92,.040),(1.00,.046),(1.05,.040)],16)]
    for i in range(46):
        a=rg.uniform(0,2*np.pi); q=rg.uniform(.2,1)**.5; L=rg.uniform(.24,.34)
        g.append(curve(lambda t:(np.sin(a)*q*(.030+.050*t*t),.92+L*t,np.cos(a)*q*(.030+.050*t*t)),0,1,4,.0036,tp=1-.6*np.linspace(0,1,4)))
    return join(*g)
A['broom']={'wood':lath([(-.42,.010),(-.41,.0135),(0,.0145),(.80,.0135),(.90,.010)],12),'straw':bristle(),'rope':join(*[lath([(y-.007,.040),(y,.045),(y+.007,.040)],16) for y in (.86,.90,.94)])}
A['mallet']={'wood':lath([(-.11,.012),(-.10,.0155),(0,.0145),(.21,.0135)],12,1,.8),'iron':join(rbox(np.array([0,.225,0]),np.array([.055,.020,.020]),8,14,10),lath([(.196,.016),(.254,.016)],10))}
A['handsaw']={'steel':flat(blade(.52,.050,.022,.0016,y0=.06,fuller=False,tip=.04)),'wood':join(curve(lambda t:(.030*np.sin(np.pi*t),-.075+.15*t,0),0,1,12,.015,.012),curve(lambda t:(-.045-.018*np.sin(np.pi*t),-.075+.15*t,0),0,1,12,.013,.011),curve(lambda t:(.0-.045*t,-.075,0),0,1,5,.013),curve(lambda t:(.0-.045*t,.075,0),0,1,5,.013))}
A['spade']={'wood':join(lath([(-.46,.010),(-.45,.0145),(0,.0150),(.62,.0150),(.70,.012)],12),curve(lambda t:(t*.055,-.46,0),-1,1,5,.013)),'iron':flat(blade(.30,.085,.070,.006,y0=.60,fuller=False,tip=.30))}
A['rod']={'wood':lath([(-.30,.008),(-.29,.0135),(.10,.0130),(1.2,.0085),(2.45,.0028)],8),'rope':join(*[lath([(y-.012,.013),(y,.0155),(y+.012,.013)],10) for y in (.14,.17,.20)])}
for n,ms in A.items():
    g=Glb(); J=g.j; J['nodes'].append({'name':n,'children':[]})
    for k,(P,u,F) in ms.items():
        nv=vnormals(P,tris([[a for a,_ in q] for q in F])); o,t=split(F,u); p=P[o[:,0]]; J['materials'].append({'name':k,'doubleSided':True})
        J['meshes'].append({'name':k,'primitives':[{'attributes':{'POSITION':g.acc(p.astype('<f4'),'VEC3',5126,True,34962),'NORMAL':g.acc(nv[o[:,0]].astype('<f4'),'VEC3',5126,tgt=34962),'TEXCOORD_0':g.acc((u[o[:,1]]*10).astype('<f4'),'VEC2',5126,tgt=34962)},'indices':g.acc(np.array(t).reshape(-1).astype('<u4'),'SCALAR',5125,tgt=34963),'material':len(J['materials'])-1}]})
        J['nodes'].append({'name':k,'mesh':len(J['meshes'])-1}); J['nodes'][0]['children'].append(len(J['nodes'])-1)
    g.save(f'{sys.argv[1]}/arm_{n}.glb')
print(list(A))
