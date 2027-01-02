# 스스로 고치기: 채점 → 값 바꿔 다시 만들기 → 점수가 오르면 남기고, 내려가면 되돌린다
# 쓰는 법: python3 maker/tune.py <이름>     (make.py 다음에. 결과 설정은 recipe 의 cast 에 저장된다)
import json,subprocess,sys,os
id_=sys.argv[1];H=os.path.dirname(os.path.abspath(__file__));rec=H+'/recipes/%s.json'%id_;PASS=float(os.environ.get('PASS','85'))
def run(c,again=True):
    e={**os.environ,'CASTTRY':json.dumps(c),'REPOSE':'0' if again else '1'};q=subprocess.run([sys.executable,H+'/cast.py',rec],env=e,capture_output=True,text=True)
    if q.returncode: print(q.stderr[-600:]);return None
    return json.load(open(rec))['score']['닮음']
cur=dict(json.load(open(rec)).get('cast',{}));best=run(cur,False);print('처음',best);log=[dict(값=dict(cur),점수=best)]
STEP={'edge':(2.5,1.6),'soft':(1.,1.5),'reach':(1.,1.5),'snap':(.045,1.4),'side':(.8,1.5)}
for k,(d,m) in STEP.items():
    for s in (m,1/m):
        while True:
            t={**cur,k:round(cur.get(k,d)*s,3)}
            if not d/3.5<t[k]<d*3.5: break
            r=run(t);ok=r and r['전체']>best['전체']+.1;log.append(dict(값=t,점수=r,채택=bool(ok)));print(k,t[k],r and r['전체'],'채택' if ok else '되돌림',flush=True)
            if not ok: break
            cur,best=t,r
c=json.load(open(rec));c['cast']=cur;json.dump(c,open(rec,'w'),ensure_ascii=False,indent=1);best=run(cur);c=json.load(open(rec));bad=[n for n,v in best.items() if v<PASS];c['cast']=cur;c['score']['판정']='합격' if not bad else '불합격: '+', '.join('%s %.0f점'%(n,best[n]) for n in bad);json.dump(c,open(rec,'w'),ensure_ascii=False,indent=1);json.dump(log,open('sl/taw/%s/tune_log.json'%id_,'w'),ensure_ascii=False,indent=1);print('끝',best,c['score']['판정'])
