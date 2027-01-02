# 스킬 제작기: 스킬 장면을 표로 만들고, 같은 무대에서 재 보고, 통과할 때까지 스스로 고치고, 통한 값을 배운다
#   python3 skill_maker.py check [이름 …]                       재기만 한다
#   python3 skill_maker.py tune  [이름 …]                       눈부심·가림·길이를 통과할 때까지 고친다
#   python3 skill_maker.py new 키 --이름 성벽 --느낌 빛 --종류 보호 [--영웅 valen] [--그림 그림이름]   새 스킬 표를 만들고 바로 고친다
# 환경: GODOT=고도 실행 파일, PROJECT=가져오기를 마친 게임 폴더(없으면 이 저장소의 게임 폴더)
import json,os,subprocess,sys,copy,statistics as st
H=os.path.dirname(os.path.abspath(__file__));G=os.environ.get('PROJECT') or os.path.dirname(os.path.dirname(H));HOME=os.path.dirname(os.path.dirname(H));BOOK=HOME+'/assets/skills/skills.json';MEM=H+'/learned_skill.json';GODOT=os.environ.get('GODOT','godot');OUT='/tmp/skill_check.json'
# 지켜야 할 것: 일반 스킬과 영웅 스킬(이름에 + 가 붙음). 눈부심=하얗게 타는 넓이, 가림=화면에서 바뀐 넓이, 길이=초, 개수=한꺼번에 뜬 이펙트(휴대폰 부담)
LIMIT={'일반':dict(눈부심=.030,가림=.20,길이=2.3,개수=60),'영웅':dict(눈부심=.035,가림=.34,길이=2.9,개수=70)}
load=lambda p,d:json.load(open(p)) if os.path.exists(p) else d
def save(p,d): json.dump(d,open(p,'w'),ensure_ascii=False,indent=1)
D=load(BOOK,{'스킬':{}});S=D['스킬'];L=load(MEM,{'배율':{},'기록':[]})
def measure(keys):
    os.makedirs(G+'/assets/skills',exist_ok=True)
    if os.path.abspath(G)!=os.path.abspath(HOME): save(G+'/assets/skills/skills.json',D)
    else: save(BOOK,D)
    if os.path.exists(OUT): os.remove(OUT)
    r=subprocess.run(['xvfb-run','-a','-s','-screen 0 640x360x24',GODOT,'--rendering-driver','opengl3','--audio-driver','Dummy','--resolution','640x360','--path',G,'--script',os.path.relpath(H,HOME)+'/skill_check.gd'],env={**os.environ,'KEYS':','.join(keys),'OUT':OUT},capture_output=True,text=True,timeout=900)
    if not os.path.exists(OUT): sys.exit('재지 못함: '+(r.stdout+r.stderr)[-600:])
    return json.load(open(OUT))
def over(k,m): q=LIMIT['영웅' if '+' in k else '일반'];return {n:m[n]/q[n] for n in q if m[n]>q[n]}
FEEL={'빛':('#ffe69e','sigil_human',0),'불':('#ff9a3c',None,0),'영혼':('#6ff0dc','sigil_undead',1),'역병':('#8fd85a',None,1),'얼음':('#a9dcff',None,0),'번개':('#b9a8ff',None,0),'자연':('#9be08a',None,0)}
def seed(key,name,feel,kind,hero,art):   # 종류별 기본 짜임. 배운 배율이 있으면 처음부터 입힌다
    c=FEEL[feel][0];at='hero' if hero else 'mid';ring=dict(t=0,do='고리',at=at,color=c,size=8.5,life=1.2,alpha=.45)
    P={'치유':[dict(t=0,do='빛기둥',at='own',color=c,size=1.1,life=1.4,alpha=.4),dict(t=.25,do='치유',at='own'),ring],
       '보호':[ring,dict(t=.1,do='그림',art='dome',at='own',up=1.,size=2.5,life=1.7,alpha=.45)],
       '돌진':[dict(t=0,do='고리',at=at,color=c,size=4.,life=.8,alpha=.6),dict(t=.05,do='따라감',art=art or 'slash_human',at='hero',up=1.3,forward=.8,z=.6,size=4.2,life=1.3,alpha=.7)],
       '소환':[dict(t=0,do='문양',at='mid',size=8.,life=2.1,side=FEEL[feel][2]),dict(t=.3,do='안개',at='own',color=c,size=2.2,life=1.8,alpha=.35),dict(t=.3,do='빛기둥',at='own',color=c,size=1.,life=1.2,alpha=.4)],
       '폭격':[dict(t=0,do='고리',at='foes',count=5,color=c,size=2.4,life=.7,alpha=.7),dict(t=.45,do='폭발' if feel=='불' else '불티',at='foes',count=4,color=c,sparks=9),dict(t=.45,do='고리',at='foes',count=4,color=c,size=3.4,life=.6,alpha=.7)],
       '저주':[dict(t=0,do='안개',at='foes',color=c,size=2.8,life=2.2,alpha=.4),dict(t=.1,do='고리',at='foes',color=c,size=1.7,life=1.2,alpha=.55)],
       '강화':[dict(t=0,do='문양',at='mid',size=8.,life=1.8,side=FEEL[feel][2]),dict(t=.1,do='고리',at='own',color=c,size=1.8,life=1.3,alpha=.7)]}[kind]
    if art and kind!='돌진': P.append(dict(t=.1,do='솟음',art=art,at=at,up=1.6,size=3.,life=1.8,alpha=.85))
    for s in P: learned(s)
    return {'이름':name,'느낌':feel,'종류':kind,**({'느림':.6,'흔들림':.6} if hero else {}),'차례':P}
def learned(s):
    for n in('alpha','size','life'):
        f=L['배율'].get(s['do'],{}).get(n)
        if f and n in s: s[n]=round(s[n]*f,3)
def tune(keys):
    first={k:copy.deepcopy(S[k]) for k in keys};todo=list(keys)
    for turn in range(5):
        M=measure(todo);left=[]
        for k in todo:
            o=over(k,M[k]);print(f"  {k} {turn+1}번째: 눈부심 {M[k]['눈부심']*100:.1f}% 가림 {M[k]['가림']*100:.0f}% 길이 {M[k]['길이']:.1f}초 개수 {M[k]['개수']}",'통과' if not o else '→ 고침 '+', '.join(o),flush=True)
            if not o: S[k]['잰 값']=M[k];continue
            left.append(k)
            for s in S[k]['차례']:
                if '눈부심' in o and 'alpha' in s: s['alpha']=round(s['alpha']*max(.6,o['눈부심']**-.7),3)
                if '가림' in o and s.get('size',0)>3: s['size']=round(s['size']*max(.75,o['가림']**-.55),2)
                elif '가림' in o and 'alpha' in s: s['alpha']=round(s['alpha']*.9,3)
                if '길이' in o and s.get('life',0)+s.get('t',0)>1.: s['life']=round(s['life']*max(.7,1/o['길이']),2)
                if '개수' in o and s.get('at') in('own','foes'): s['count']=max(3,int(s.get('count',14)*.8/o['개수']))
        todo=left
        if not todo: break
    for k in keys:   # 배우기: 처음 값에서 얼마나 줄여야 통과했는지 종류별로 모은다
        if k in todo: print('  미달로 남음:',k);continue
        for a,c in zip(first[k]['차례'],S[k]['차례']):
            for n in('alpha','size','life'):
                if n in a and a[n]: L['기록']=[r for r in L['기록'] if not(r[0]==k and r[1]==c['do'] and r[2]==n)]+[[k,c['do'],n,round(c[n]/a[n]*L['배율'].get(c['do'],{}).get(n,1. ) if S[k].get('종류') else c[n]/a[n],3)]]
    for do in {r[1] for r in L['기록']}:
        for n in('alpha','size','life'):
            q=[r[3] for r in L['기록'] if r[1]==do and r[2]==n]
            if q: L['배율'].setdefault(do,{})[n]=round(st.median(q),3)
    save(BOOK,D);save(MEM,L);return not todo
def main(a):
    keys=[x for x in a[1:] if not x.startswith('--')] or list(S)
    if a[0]=='check':
        for k,m in measure(keys).items(): print(' ',k,m,'통과' if not over(k,m) else '미달 '+str(list(over(k,m))))
    elif a[0]=='tune': tune(keys)
    elif a[0]=='new':
        o={a[i][2:]:a[i+1] for i in range(2,len(a)-1) if a[i].startswith('--')};key=a[1]+('+'+o['영웅'] if o.get('영웅') else '');S[key]=seed(key,o.get('이름',a[1]),o.get('느낌','빛'),o.get('종류','강화'),o.get('영웅'),o.get('그림'));tune([key])
if __name__=='__main__': main(sys.argv[1:] or ['check'])
