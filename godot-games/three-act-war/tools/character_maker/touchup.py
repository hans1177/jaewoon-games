# 콕 집어 고치기: 검사관이 찍은 흠집 자리만 고쳐 보고 점수가 오르면 남긴다. 나빠지면 흠집을 종류별로 나눠 통하는 것만 남긴다
# 쓰는 법: python3 touchup.py <이름> [차례 수]   → 남긴 자리는 recipes/<이름>.json 의 touch 에, 기록은 touch_<이름>.json 에
import json,os,subprocess,sys,time
H=os.path.dirname(os.path.abspath(__file__));ID=sys.argv[1];N=int(sys.argv[2]) if len(sys.argv)>2 else 3;REC=H+'/recipes/%s.json'%ID;D='sl/taw/%s/'%ID
SV=subprocess.Popen(['python3',H+'/cast.py',REC],stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=open('/dev/shm/touch_%s.err'%ID,'w'),text=True,env={**os.environ,'TOUCH_SRV':'1'})
def wait(w):
    while True:
        l=SV.stdout.readline()
        if not l: sys.exit('만들기가 멈춤: '+open('/dev/shm/touch_%s.err'%ID).read()[-300:])
        if l.startswith('콕'): print('   ',l.strip(),flush=True)
        if l.startswith(w): return l.split()
wait('READY')
def run(t,build=True):
    SV.stdin.write(json.dumps(dict(touch=t),ensure_ascii=False)+'\n');SV.stdin.flush()
    if wait('DONE')[1]!='0': print('고치기 실패:',open('/dev/shm/touch_%s.err'%ID).read()[-200:],flush=True);return 0.,[]
    if os.path.exists(D+'defects.json'): os.remove(D+'defects.json')
    subprocess.run(['python3',H+'/inspector.py',ID],capture_output=True)
    try: d=json.load(open(D+'defects.json'));return max(d['흠집점수']-max(d.get('빠짐',0)-600,0)/400.,0.),d['문제']
    except Exception: return 0.,[]
def kind(q): return '색' if q['문제'].startswith('튀는') else '가장자리'
keep=json.load(open(REC)).get('touch') or [];best,df=run(keep);log=[dict(차례=0,점수=best,문제=len(df))];print(ID,'처음',best,len(df),'곳',time.strftime('%T'),flush=True)
for n in range(1,N+1):
    if not df: break
    b0=best;L=[q for q in df if q['부위']!='머리·깃' or kind(q)=='색' and q['자리'][1]>0]
    for nm,S in (('모두',L),('색',[q for q in L if kind(q)=='색']),('앞뒤 가장자리',[q for q in L if kind(q)!='색' and q['방향']!='옆']),('옆 가장자리',[q for q in L if kind(q)!='색' and q['방향']=='옆'])):
        if not S: continue
        s,d=run(keep+[S]);ok=s>best+.3;log.append(dict(차례=n,고친_것=nm,자리=len(S),점수=s,남김=ok));print(' ',n,nm,len(S),'곳',best,'→',s,'← 남김' if ok else '',time.strftime('%T'),flush=True)
        if ok: keep=keep+[S];best=s;df=d
        if ok and nm=='모두': break
    json.dump(log,open('touch_%s.json'%ID,'w'),ensure_ascii=False,indent=1)
    if best-b0<.5: break
run(keep);SV.stdin.close();SV.wait();R=json.load(open(REC));R['touch']=keep
if not keep: R.pop('touch')
json.dump(R,open(REC,'w'),ensure_ascii=False,indent=1);top='recipe_%s.json'%ID
if os.path.exists(top): json.dump(R,open(top,'w'),ensure_ascii=False,indent=1)
print(ID,'끝',log[0]['점수'],'→',best,flush=True)
