# 혼자 다듬기: 몸을 한 번 만든 뒤, 새로 세우기 방식과 흠집 고치기를 스스로 시험해 점수가 오르는 것만 남긴다. 사람이 값을 고르지 않는다
# 쓰는 법: python3 maker/evolve.py <이름> [제한 분]  (FAST=1 이면 이미 찾은 방식은 그대로 두고 남은 흠집만 이어서 다듬는다)  → recipes/<이름>.json 의 cast·touch 에 남기고, 기록은 evolve_<이름>.json
import json,os,subprocess,sys,time
H=os.path.dirname(os.path.abspath(__file__));ID=sys.argv[1];LIM=float(sys.argv[2]) if len(sys.argv)>2 else 12;REC=H+'/recipes/%s.json'%ID;D='sl/taw/%s/'%ID;T0=time.time();R0=json.load(open(REC));OLDT=R0.pop('touch',[]);FAST=bool(os.environ.get('FAST'));C0=dict(R0.get('cast',{}));LOG=[]
TRY=[('hip_side',[.45,.62]),('arm_side',[True]),('shoulder_peak',[False]),('hip_low',[.20,.34,.46]),('head_match',[True]),('leg_loft',[True,False]),('tuck',[False]),('arm_loft',[False]),('hip_loft',[False]),('shoulder_deep',[.65,.95]),('chest_out',[-.018,.012]),('hip_square',[2.0,2.8]),('chest_square',[2.0,2.7]),('shoulder_in',[.045,.11]),('belly',[False])]
# ── 배우기 ── 병사마다 무엇이 얼마나 올랐는지 learned.json 에 쌓고, 차림이 비슷한 병사에서 통한 것부터 시험한다. 여러 번 해로웠던 것은 건너뛴다
MEM=H+'/learned.json'
def memory():
    try: return json.load(open(MEM))
    except Exception: return {}
def traits(R): # 차림의 특징: 부품 이름·성별·갑옷인지
    t=set(R.get('parts',{}))|{'성별 '+R.get('sex','m')}
    if R.get('parts',{}).get('cuirass'): t.add('쇠 흉갑')
    return t
ME=traits(R0);KNOW=[r for r in memory().get('마무리',[]) if r['이름']!=ID]
like=lambda r:len(ME&set(r['특징']))/max(1,len(ME|set(r['특징'])))
def guess(k,v): # 비슷한 병사일수록 크게 치는 평균 이득. 증거가 적으면 0 쪽으로 당긴다
    q=[(like(r),r['이득']) for r in KNOW if r['바꾼것']==k and r['값']==v];w=sum(a for a,_ in q);return sum(a*b for a,b in q)/(w+.5),len(q)
def learned_cast(): # 가장 비슷한 병사들이 끝에 남긴 방식
    D=sorted([(like(r),r) for r in memory().get('끝난 방식',[]) if r['이름']!=ID],key=lambda x:-x[0])[:2];c={}
    for w,r in D[::-1]:
        if w>.3: c.update(r['방식'])
    return c
def remember(cast,score):
    M=memory();old=[r for r in M.get('마무리',[]) if r['이름']!=ID];M['마무리']=old+[dict(이름=ID,특징=sorted(ME),바꾼것=l['바꾼것'],값=l['값'],이득=round(l['이득'],1)) for l in LOG if '바꾼것' in l and l.get('이득') is not None and l['이득']>-500]
    M['끝난 방식']=[r for r in M.get('끝난 방식',[]) if r['이름']!=ID]+[dict(이름=ID,특징=sorted(ME),방식=cast,점수=score)];json.dump(M,open(MEM,'w'),ensure_ascii=False,indent=1)
class Body:
    def __init__(s,c):
        R=dict(R0);R['cast']={**C0,**c};json.dump(R,open(REC,'w'),ensure_ascii=False,indent=1);s.err='/dev/shm/evolve_%s.err'%ID
        s.p=subprocess.Popen(['python3',H+'/cast.py',REC],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=open(s.err,'w'),text=True,env={**os.environ,'TOUCH_SRV':'1'});s.ok=s.wait('READY') is not None
    def wait(s,w):
        while True:
            l=s.p.stdout.readline()
            if not l: return None
            if l.startswith(w): return l.split()
    def run(s,cast,touch):
        if not s.ok: return -999.,[]
        s.p.stdin.write(json.dumps(dict(cast=cast,touch=touch),ensure_ascii=False)+'\n');s.p.stdin.flush();w=s.wait('DONE')
        if w is None or w[1]!='0': LOG.append(dict(실패=cast,까닭=open(s.err).read()[-160:]));return -999.,[]
        if os.path.exists(D+'defects.json'): os.remove(D+'defects.json')
        subprocess.run(['python3',H+'/inspector.py',ID],capture_output=True)
        try: d=json.load(open(D+'defects.json'));return round(d['흠집점수']-d.get('빠짐',0)/800.,1),d['문제']
        except Exception: return -999.,[]
    def end(s):
        try: s.p.stdin.close();s.p.wait(20)
        except Exception: s.p.kill()
say=lambda *a:print(time.strftime('%T'),*a,flush=True);left=lambda:LIM*60-(time.time()-T0)
def better(body,cast,best):   # 값을 하나씩 바꿔 오르는 것만
    O=sorted([(k,v) for k,vs in TRY for v in vs],key=lambda a:-guess(*a)[0]) # 통할 것 같은 순서로
    for k,v in O:
        if k in('chest_out','chest_square') and not cast.get('chest_loft',C0.get('chest_loft')): continue
        g,n_=guess(k,v)
        if n_>=2 and g<-2.5: say('   건너뜀',k,v,'배운 이득 %.1f'%g);continue
        for v in [v]:
            if left()<100: return cast,best
            if {**C0,**cast}.get(k)==v: continue
            s_,d=body.run({**cast,k:v},[]);ok=s_>best[0]+.4;LOG.append({'바꾼것':k,'값':v,'점수':s_,'이득':s_-best[0],'남김':ok});say('  ',k,v,s_,'← 남김' if ok else '')
            if ok: cast={**cast,k:v};best=(s_,d)
    return cast,best
subprocess.run(['python3',H+'/make.py',REC],check=True,capture_output=True);say(ID,'몸 만듦');res=[]
order=(True,False) if C0.get('chest_loft') else (False,True)
if FAST: order=(bool(C0.get('chest_loft')),)
for chest in order:   # 큰 갈래: 가슴을 새로 세울지. 기억공간을 아끼려고 한 번에 하나만 띄운다
    b=Body({'chest_loft':chest});s_,d=b.run({'chest_loft':chest},[]);say('가슴 새로 세우기' if chest else '원래 방식',s_);res.append((s_,d,chest,b))
    if chest==order[0] and len(order)>1: b.end()
res.sort(key=lambda r:-r[0]);s_,d,chest,body=res[0]
if chest==order[0] and len(order)>1: res[1][3].end();body=Body({'chest_loft':chest})
cast={'chest_loft':chest};first=res[0][0]
LC={k:v for k,v in learned_cast().items() if {**C0,**cast}.get(k)!=v and k!='chest_loft'}
if LC and not FAST: # 비슷한 병사에서 배운 방식을 통째로 먼저 입혀 본다
    x,y=body.run({**cast,**LC},[]);say('배운 방식',LC,x,'← 남김' if x>s_+.4 else '')
    if x>s_+.4: cast.update(LC);s_,d=x,y
if not FAST: cast,(s_,d)=better(body,cast,(s_,d))
kind=lambda q:q['문제'].startswith('튀는');touch=[]
if FAST and OLDT:
    x,y=body.run(cast,OLDT);say('지난 흠집 고침 이어받기',x)
    if x>s_: touch,s_,d=OLDT,x,y
for n in range(12 if FAST else 5):   # 남은 흠집은 그 자리만
    if left()<60 or not d: break
    b0=s_;L=[q for q in d if q['부위']!='머리·깃' or kind(q)]
    for nm,S in(('모두',L),('색',[q for q in L if kind(q)]),('가장자리',[q for q in L if not kind(q)])):
        if not S or left()<40: continue
        x,y=body.run(cast,touch+[S]);ok=x>s_+.3;LOG.append({'흠집':nm,'자리':len(S),'점수':x,'남김':ok});say('   흠집',nm,len(S),'곳',x,'← 남김' if ok else '')
        if ok:
            touch=touch+[S];s_,d=x,y
            if nm=='모두': break
    if s_-b0<.5 and FAST:   # 한꺼번에 고쳐서 안 오르면 큰 것부터 네 묶음으로 나눠 통하는 묶음만 남긴다
        Q=sorted(L,key=lambda q:-q['크기']);k4=max(4,len(Q)//5)
        for g in range(0,len(Q),k4):
            if left()<40: break
            S=Q[g:g+k4];x,y=body.run(cast,touch+[S]);ok=x>s_+.2;say('   묶음',g//k4+1,len(S),'곳',x,'← 남김' if ok else '')
            if ok: touch=touch+[S];s_,d=x,y
    if s_-b0<.5: break
body.run(cast,touch);body.end();R=json.load(open(REC));R['cast']={**C0,**cast};R['touch']=touch
if not touch: R.pop('touch')
json.dump(R,open(REC,'w'),ensure_ascii=False,indent=1);top='recipe_%s.json'%ID
if os.path.exists(top): json.dump(R,open(top,'w'),ensure_ascii=False,indent=1)
remember(cast,s_);json.dump(dict(처음=first,끝=s_,방식=cast,기록=LOG),open('evolve_%s.json'%ID,'w'),ensure_ascii=False,indent=1);say(ID,'끝',first,'→',s_,cast)
