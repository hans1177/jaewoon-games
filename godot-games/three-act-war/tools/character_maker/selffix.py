# 스스로 고치기: 얼굴·몸을 검사 → 걸린 항목에 맞는 값을 바꿔 다시 만들기 → 나아지면 남기고 아니면 되돌리기.
# 통한 값은 learned.json 에 쌓고, 다음 캐릭터는 그 값으로 시작하며 성공이 많았던 방법부터 써 본다.
# 쓰는 법: python3 selffix.py <이름>   (TRY=6 번까지)
import json,os,statistics,subprocess,sys
k=sys.argv[1];H=os.path.dirname(os.path.abspath(__file__));REC=H+'/recipes/%s.json'%k;MEM=H+'/learned.json';N=int(os.environ.get('TRY','6'))
DEF={'hair.tip_len':9.,'hair.tip_thick':13.,'hair.ear_cut':.004,'hair.hole':.004,'face_shape.eye_rim':.976,'face_shape.chin_in':1.10,'face_shape.ear_max':1.45,'cast.wrist':1.26,'cast.wrist_ratio':.80,'cast.elbow_width':.040,'cast.elbow_bone':1.}
LIM={'hair.tip_len':(5.,40.),'hair.tip_thick':(6.,26.),'hair.ear_cut':(.002,.014),'hair.hole':(.002,.02),'face_shape.eye_rim':(.9,1.),'face_shape.chin_in':(.8,1.8),'face_shape.ear_max':(1.,1.6),'cast.wrist':(1.,1.5),'cast.wrist_ratio':(.6,1.),'cast.elbow_width':(.030,.10),'cast.elbow_bone':(.8,1.4)}
# 걸린 항목 앞글자 → 바꿔 볼 값과 배율
FIX={'머리 가시':[('hair.tip_len',1.6),('hair.tip_len',2.6)],'머리카락 속 살':[('hair.hole',2.),('hair.ear_cut',.75),('hair.hole',4.)],'떠 있는 조각':[('hair.tip_len',1.6),('hair.hole',2.)],'눈 둘레 흰':[('face_shape.eye_rim',.98),('face_shape.eye_rim',.96)],
'턱 밑':[('face_shape.chin_in',1.2),('face_shape.chin_in',1.45)],'귀 접힘':[('face_shape.ear_max',.92)],'손목':[('cast.wrist',1.08),('cast.wrist_ratio',1.1),('cast.wrist',.93)],'굽힌 팔꿈치':[('cast.elbow_width',1.15),('cast.elbow_bone',1.12)]}
def slot(c,key,make=False):
    a,b=key.split('.');d=c
    for q in {'hair':['parts','hair'],'face_shape':['face_shape'],'cast':['cast']}[a]: d=d.setdefault(q,{}) if make or q in d else {}
    return d,b
def get(c,key): d,b=slot(c,key);return d.get(b,DEF[key])
def put(c,key,v): d,b=slot(c,key,True);d[b]=v;return c
def load(p,z): return json.load(open(p)) if os.path.exists(p) else z
def sh(f,*a): return subprocess.run([sys.executable,H+'/'+f,*a],capture_output=True,text=True)
def build(c,head):
    json.dump(c,open(REC,'w'),ensure_ascii=False,indent=1)
    for f in (['make.py'] if head else [])+['cast.py']:
        q=sh(f,REC)
        if q.returncode: print(f,q.stderr[-400:]);return None
    return look()
def look():
    R=[]
    for f,j in (('facecheck.py','face.json'),('bodycheck.py','body.json')):
        p='sl/taw/%s/%s'%(k,j)
        if os.path.exists(p): os.remove(p)
        sh(f,k)
        if not os.path.exists(p): print(f,'검사 실패');return None
        R+=json.load(open(p))['검사']
    bad={}
    for r in R:
        if not r['합격']:
            g=r.get('넘침')
            if g is None: n=[float(x) for x in ''.join(c if c.isdigit() or c=='.' else ' ' for c in r['기준']).split()];g=min(abs(r['값']-x) for x in n)/max(max(n),1) if n else 1
            bad[r['항목']]=max(float(g),.01)
    return bad
mem=load(MEM,{'값':{},'방법':{}});c=json.load(open(REC));old=[]
for key,h in mem['값'].items():   # 앞선 캐릭터들에서 통한 값의 가운데로 시작(직접 정해 둔 값은 안 건드린다)
    v=[x for n,x in h.items() if n!=k];d,b=slot(c,key)
    if v and b not in d: put(c,key,round(statistics.median(v),4));old.append(key)
if old: print('배운 값으로 시작:',old)
best=build(c,True) if old or '--build' in sys.argv else look()
if best is None: sys.exit('검사를 못 함')
first=dict(best);print('처음 걸린 것:',{a:round(b,2) for a,b in best.items()} or '없음',flush=True);done=set();n=0;fail={};cost=lambda b:sum(.5+min(v,3) for v in b.values())
while best and n<N:
    cand=[]
    for it,g in sorted(best.items(),key=lambda q:(fail.get(q[0],0),-q[1])):   # 실패한 흠은 뒤로 미루고 다음 흠부터
        for a,L in FIX.items():
            if it.startswith(a): cand+=[(it,a,key,m) for key,m in sorted(L,key=lambda q:-(lambda z:(z[0]+1)/(z[0]+z[1]+2))(mem['방법'].get('%s|%s|%s'%(a,*q),[0,0]))) if (key,m,get(c,key)) not in done]
    if not cand: break
    it,a,key,m=cand[0];v0=get(c,key);done.add((key,m,v0));lo,hi=LIM[key];v=round(min(max(v0*m,lo),hi),4)
    if v==v0: continue
    t=put(json.loads(json.dumps(c)),key,v);r=build(t,True);n+=1;ok=r is not None and cost(r)<cost(best)-.05 and not any(x not in best for x in r);w=mem['방법'].setdefault('%s|%s|%s'%(a,key,m),[0,0]);w[0 if ok else 1]+=1
    print('%s → %s %s→%s: %s'%(it,key,v0,v,'좋아짐, 채택' if ok else '효과 없음, 되돌림'),{x:round(y,2) for x,y in (r or {}).items()},flush=True)
    fail[it]=fail.get(it,0)+(0 if ok else 1)
    if ok: c,best=t,r;mem['값'].setdefault(key,{})[k]=v
    json.dump(mem,open(MEM,'w'),ensure_ascii=False,indent=1)
c['self_check']=dict(판정='합격' if not best else '불합격',처음=sorted(first),남음=sorted(best),시도=n);build(c,True);json.dump(c,open(REC,'w'),ensure_ascii=False,indent=1);json.dump(mem,open(MEM,'w'),ensure_ascii=False,indent=1)
print('스스로 고치기 끝:',c['self_check'],'\n사람(AI)이 봐야 하는 것:',[x for x in best if not any(x.startswith(a) for a in FIX)] or '없음');print('SELFDONE')
