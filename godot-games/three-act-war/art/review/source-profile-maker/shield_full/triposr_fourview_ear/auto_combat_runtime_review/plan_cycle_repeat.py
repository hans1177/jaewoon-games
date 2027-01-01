import sys; sys.path.insert(0,".")
from base_geometry import *
idle=read(look['mare_idle_shield_review']); approach=read(look['mare_walk_run_shield2_phase_guard_review']); action=read(look['mare_shield2_clearance_review']);guard=sample(action,0);first=sample(approach,0);end=sample(action,action[1]);root=(names['hips'],'translation')
smooth=lambda u:u*u*u*(u*(6*u-15)+10)
boot=[x for x in prims if x[0] in ['Boot L','Boot R']];assert len(boot)==2

def feet(p):
 ms=pose_mats(p);return [float(deform(ms[s],V,G,W)[:,1].min()) for name,s,V,G,W,F in boot]
def ready(t):
 p=dict(guard);p.update(sample(idle,t%idle[1]));p.update({k:guard[k] for k in keys});return p

def delta(a,b):
 return sum(q(a[k]).rotation_difference(q(b[k])).angle**2 for k in a if k[1]=='rotation')
# Phase-nearest existing idle pose relative to entry and return, actual source frames.
phases=np.linspace(0,idle[1],61,endpoint=False);phase_in=min(phases,key=lambda t:delta(ready(t),first));phase_out=min(phases,key=lambda t:delta(ready(t),end))
# Ready clip is kept alive; transition from phase-matched sample to source approach start; no speed change in actual action.
def blend(a,b,w):
 return {k:vq(q(a[k]).slerp(q(b[k]),float(w))) if k[1]=='rotation' else a[k]*(1-w)+b[k]*w for k in a}
T0=.5;T1=.85;T2=T1+2.9666622956593818;T3=T2+action[1];T4=T3+.40;T5=T4+.5

def cycle(t,pin):
 if t<T0:return ready(pin-T0+t),'ready'
 if t<T1:return blend(ready(pin),first,smooth((t-T0)/(T1-T0))),'prepare'
 if t<T2:return sample(approach,t-T1),'approach'
 if t<T3:return sample(action,t-T2),'attack'
 if t<T4:return blend(end,ready(phase_out),smooth((t-T3)/(T4-T3))),'recover'
 return ready(phase_out+t-T4),'ready_return'
rows=[];previous=None
for repeat,pin in enumerate([phase_in,(phase_out+1.)%idle[1]]):
 for t in np.linspace(0,T5,round(T5*120)+1):
  p,state=cycle(float(t),pin);f=feet(p);offset=0.
  if state in ['ready','prepare','recover','ready_return']:
   weight=1.
   if state=='prepare':weight=1-smooth(np.clip((t-(T1-.10))/.10,0,1))
   if state=='recover':weight=smooth(np.clip((t-T3)/.10,0,1))
   offset=-min(f)*weight;p[root]=p[root].copy();p[root][1]+=offset
  n,d=measure(p,True);qstep=max((min(q(p[k]).rotation_difference(q(previous[k])).angle,2*math.pi-q(p[k]).rotation_difference(q(previous[k])).angle) for k in p if k[1]=='rotation'),default=0) if previous else 0;rootstep=float(np.linalg.norm(p[root]-previous[root])) if previous else 0;previous=p
  rows.append({'repeat':repeat,'t':float(t),'state':state,'floor_before':f,'offset':offset,'floor_after':feet(p),'plate_pairs':n,'detail':d if n else {},'max_local_rotation_step_deg':float(np.degrees(qstep)),'root_step_m':rootstep})
print('PHASE',phase_in,phase_out,'duration',T5,'worst',max(r['plate_pairs'] for r in rows),'foot',min(min(r['floor_after']) for r in rows),flush=True)
for state in set(r['state'] for r in rows):
 a=[r for r in rows if r['state']==state];print(state,len(a),max(r['plate_pairs'] for r in a),min(min(r['floor_after']) for r in a),max(abs(r['offset']) for r in a),max(r['max_local_rotation_step_deg'] for r in a),max(r['root_step_m'] for r in a),flush=True)
pathlib.Path('cycle-plan-repeat.json').write_text(json.dumps({'status':'HOLD_REVIEW_AUTO_CYCLE','idle_phase_in':float(phase_in),'idle_phase_in_second':float((phase_out+1.)%idle[1]),'idle_phase_out':float(phase_out),'idle_length':idle[1],'timeline':[T0,T1,T2,T3,T4,T5],'rows':rows},indent=2))
