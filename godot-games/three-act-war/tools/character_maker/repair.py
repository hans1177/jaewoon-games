# 자동 수리: 검사관이 찾은 문제 → 그 문제에 맞는 값만 바꿔 다시 만들기 → 마감이 좋아지고 원화 닮음이 안 떨어지면 남기고, 아니면 되돌린다
# 쓰는 법: python3 repair.py <이름>      (make.py 다음에. 횟수는 TRY=8)
import json,subprocess,sys,os
k=sys.argv[1];H=os.path.dirname(os.path.abspath(__file__));rec=H+'/recipes/%s.json'%k;N=int(os.environ.get('TRY','8'));PASS=float(os.environ.get('FINISH','70'))
DEF={'armpit':.034,'pauldron_rim':.80,'pauldron_band':.95,'pauldron_bow':.019,'graze':.22,'side':.8,'neck_r':.215,'collar_wide':1.,'collar_slope':.9,'edge':2.5,'soft':1.,'snap':.045,'reach':1.}
# (부위, 문제 앞글자) → 바꿔 볼 값과 배율
FIX=[('어깨','구멍',[('armpit',1.5),('reach',1.3)]),('어깨','원화보다 넓',[('pauldron_rim',.85),('snap',1.3)]),('어깨','원화보다 좁',[('pauldron_rim',1.15),('snap',1.3)]),('어깨','튀는',[('graze',.7),('graze',1.4)]),('어깨','거친',[('soft',1.4)]),
('머리','원화보다 넓',[('collar_wide',.94)]),('머리','원화보다 좁',[('collar_wide',1.06)]),('머리','튀는',[('neck_r',.92),('neck_r',1.08)]),('머리','거친',[('collar_slope',.85)]),
('허리','튀는',[('graze',1.4),('side',.7)]),('허리','거친',[('soft',1.4)]),('허리','원화보다',[('snap',1.3),('reach',1.3)]),('허리','구멍',[('reach',1.3)]),('무릎','거친',[('soft',1.4),('snap',.75)]),('무릎','원화보다',[('snap',1.3)]),('무릎','튀는',[('side',.7)])]
def run(c,again):
    e={**os.environ,'CASTTRY':json.dumps(c),'REPOSE':'0' if again else '1'};q=subprocess.run([sys.executable,H+'/cast.py',rec],env=e,capture_output=True,text=True)
    if q.returncode: print(q.stderr[-500:]);return None
    q=subprocess.run([sys.executable,H+'/inspector.py',k],capture_output=True,text=True)
    if q.returncode: print(q.stderr[-500:]);return None
    d=json.load(open('sl/taw/%s/defects.json'%k));return dict(마감=d['흠집점수'],합=sum(min(x['크기'],3000) for x in d['문제']),닮음=json.load(open(rec))['score']['닮음']['전체'],문제=d['문제'])
cur=dict(json.load(open(rec)).get('cast',{}));best=run(cur,False)
if not best: sys.exit('만들기 실패')
print('처음 마감 %.0f 닮음 %.1f'%(best['마감'],best['닮음']),flush=True);done=set();log=[];n=0
while n<N and best['마감']<PASS:
    tot={}   # 부위·문제별로 모아 큰 것부터
    for x in best['문제']: tot[(x['부위'],x['문제'])]=tot.get((x['부위'],x['문제']),0)+min(x['크기'],3000)
    cand=next(((a,b,f) for (a,b),_ in sorted(tot.items(),key=lambda q:(-q[1],q[0])) for A,Bb,L in FIX if a.startswith(A) and b.startswith(Bb) for f in L if f not in done),None)
    if not cand: break
    a,b,f=cand;key,m=f;done.add(f);t={**cur,key:round(cur.get(key,DEF[key])*m,4)};r=run(t,True);n+=1;ok=bool(r and r['합']<best['합']-150 and r['닮음']>best['닮음']-.3)
    print('%s %s → %s=%s: %s %s'%(a,b,key,t[key],r and '마감 %.1f(%+d) 닮음 %.1f'%(r['마감'],r['합']-best['합'],r['닮음']),'채택' if ok else '되돌림'),flush=True);log.append(dict(문제=a+' '+b,값={key:t[key]},마감=r and r['마감'],닮음=r and r['닮음'],채택=ok))
    if ok: cur,best=t,r;done.discard(f)
c=json.load(open(rec));c['cast']=cur;json.dump(c,open(rec,'w'),ensure_ascii=False,indent=1);best=run(cur,True);c=json.load(open(rec));c['cast']=cur;left={}
for x in best['문제']: left[x['부위']+' '+x['문제']]=left.get(x['부위']+' '+x['문제'],0)+1
c['finish']=dict(점수=best['마감'],판정='합격' if best['마감']>=PASS else '불합격',남은문제=dict(sorted(left.items(),key=lambda q:-q[1])));json.dump(c,open(rec,'w'),ensure_ascii=False,indent=1);json.dump(log,open('sl/taw/%s/repair_log.json'%k,'w'),ensure_ascii=False,indent=1);print('끝 마감 %.0f %s'%(best['마감'],c['finish']['판정']),c['finish']['남은문제'])
