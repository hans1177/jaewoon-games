# 스스로 고르기: 같은 원화를 여러 방식으로 만들어 보고, 마감 점수가 오른 방식만 남긴다(사람이 값을 고르지 않는다)
# 쓰는 법: python3 autopick.py <이름> [최대 시도]  → 고른 값은 recipes/<이름>.json 의 cast 에, 시도 기록은 pick_<이름>.json 에
import sys,json,os,shutil,subprocess,time
H=os.path.dirname(os.path.abspath(__file__));ID=sys.argv[1];LIM=int(sys.argv[2]) if len(sys.argv)>2 else 14;REC=H+'/recipes/%s.json'%ID;OUT='sl/taw/%s/'%ID;BASE='/dev/shm/pick_%s/'%ID;LOG='pick_%s.json'%ID
# 해 볼 방식: 이름 → 바꿀 값들
TRY=[('chest_loft',[True]),('shoulder_loft',[False]),('shoulder_deep',[.65,.95]),('shoulder_in',[.045,.11]),('arm_loft',[False]),('hip_loft',[False]),('hip_square',[2.1,2.8]),('leg_loft',[False]),('tuck',[False]),('clean_pauldron',[True]),('trim',[True]),('belly',[False]),('soft',[.7,1.3]),('snap',[.03,.06]),('fill_art',[False]),('collar_wide',[1.08]),('neck_auto',[False])]
def run(c):
    R=json.load(open(REC));R['cast']={**R0.get('cast',{}),**c};tmp=H+'/recipes/%s.json'%ID;json.dump(R,open(tmp,'w'),ensure_ascii=False,indent=1)
    for f in os.listdir(OUT): os.remove(OUT+f)
    for f in os.listdir(BASE): shutil.copy2(BASE+f,OUT+f)
    p=subprocess.run(['python3',H+'/cast.py',REC],capture_output=True,text=True)
    if p.returncode: return 0.,'만들기 실패: '+p.stderr.strip().split('\n')[-1][:120]
    q=subprocess.run(['python3',H+'/inspector.py',ID],capture_output=True,text=True)
    try: return json.load(open(OUT+'defects.json'))['흠집점수'],''
    except Exception as e: return 0.,'점수 못 냄'
R0=json.load(open(REC));subprocess.run(['python3',H+'/make.py',REC],check=True,capture_output=True);shutil.rmtree(BASE,ignore_errors=True);shutil.copytree(OUT,BASE)
best,_=run({});keep={};log=[dict(바꾼것='처음',점수=best)];print(ID,'처음',best,flush=True);n=0
for k,vs in TRY:
    for v in vs:
        if n>=LIM: break
        if R0.get('cast',{}).get(k)==v: continue
        n+=1;s,e=run({**keep,k:v});ok=s>best+.4;log.append(dict(바꾼것={k:v},점수=s,남김=ok,메모=e));print(ID,k,v,s,'← 남김' if ok else e,time.strftime('%H:%M'),flush=True)
        if ok: best=s;keep[k]=v
        json.dump(log,open(LOG,'w'),ensure_ascii=False,indent=1)
fin,_=run(keep);R=json.load(open(REC));R['cast']={**R0.get('cast',{}),**keep}
if not R['cast']: R.pop('cast')
json.dump(R,open(REC,'w'),ensure_ascii=False,indent=1);shutil.copyfile(REC,'recipe_%s.json'%ID) if os.path.exists('recipe_%s.json'%ID) else None;shutil.rmtree(BASE,ignore_errors=True);print(ID,'끝',log[0]['점수'],'→',fin,keep,flush=True)
