import sys;sys.path.insert(0,'.')
from source69_geometry import *
# One bounded source-pose search: arm target in model coordinates and source elbow-plane twist.
options=[(0.,0.,0.,0.)]
for x,y,z in [(.045,0,0),(.09,0,0),(0,.045,0),(0,.09,0),(0,0,.045),(0,0,-.045),(.06,.06,0),(.06,0,.06),(.06,0,-.06),(0,.06,.06),(0,.06,-.06),(.08,.04,.04),(.08,.04,-.04)]:
 for pole in [-20,0,20]:options.append((x,y,z,pole))
result={}
for clip in ['shield_guard','shield_2']:
 f=clips[clip];samples=np.linspace(0,len(f)-1,13,dtype=int);rows=[]
 for i in samples:
  src=pose(f[i]);choices=[]
  for k,(x,y,z,pole) in enumerate(options):
   p=src if k==0 else solve(src,np.array([x,y,z]),pole)
   if p is None:choices.append(None);continue
   pairs=measure(p);body=pairs['body'];total=sum(pairs.values());cost=total+body*20+np.linalg.norm([x,y,z])*65+abs(pole)*.2;choices.append({'key':k,'pairs':pairs,'total':total,'cost':float(cost)})
  best=min((v for v in choices if v),key=lambda r:r['cost']);rows.append({'frame':int(i),'choices':choices});print(clip,i,'best',options[best['key']],best['total'],best['pairs'],flush=True)
 # Smooth phase-specific path, penalize jumps in target and elbow plane; no source motion replaced.
 prev={k:(c['cost'],[k]) for k,c in enumerate(rows[0]['choices']) if c}
 for row in rows[1:]:
  new={}
  for k,c in enumerate(row['choices']):
   if not c:continue
   def tr(i):
    a=np.array(options[i]);b=np.array(options[k]);return np.linalg.norm(a[:3]-b[:3])**2*18000+((a[3]-b[3])/20.)**2*12
   i=min(prev,key=lambda i:prev[i][0]+tr(i));new[k]=(prev[i][0]+tr(i)+c['cost'],prev[i][1]+[k])
  prev=new
 path=min(prev.values(),key=lambda x:x[0])[1];selected=[options[k] for k in path];print('SELECTED',clip,selected,flush=True);result[clip]={'samples':samples.tolist(),'selected':selected,'choices':rows}
pathlib.Path('source69-arm-search.json').write_text(json.dumps({'options':options,'clips':result},indent=2))
