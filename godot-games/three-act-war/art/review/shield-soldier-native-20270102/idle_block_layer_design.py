import sys;sys.path.insert(0,'.')
from source69_geometry import *
import source69_geometry as geo
for name in ['boot_strap','boot_buckle']:
 n=nodes[ids[name]];pr=j['meshes'][n['mesh']]['primitives'][0];a=pr['attributes'];V=acc(j,buf,a['POSITION']);G=acc(j,buf,a['JOINTS_0']);W=acc(j,buf,a['WEIGHTS_0']);F=acc(j,buf,pr['indices']).reshape(-1,3);geo.prim.append((name,np.column_stack([V,np.ones(len(V))]),G,W,F))
changed=['spine_01','spine_02','spine_03','clavicle_l','upperarm_l','lowerarm_l','upperarm_tw_l','forearm_tw_l','shoulder_h_l','elbow_h_l','wrist_h_l']
capfile=pathlib.Path('native_idle_block_capture.json');cap=json.loads(capfile.read_text());assert cap['names']==names and cap['source_model_sha256']==sha(raw)
prior=json.loads(pathlib.Path('native_attack_transition.json').read_text())
# Previously verified exact block central pose (frame 25). No shield_guard clip used as source.
ref=pose(next(r for r in prior['frames']if r['phase']=='block' and r['phase_frame']==25));assert sum(measure(ref).values())==0
def qavg(vs):
 A=sum(np.outer(v,v)for v in vs);val,V=np.linalg.eigh(A);x=V[:,-1];x*=1 if x@vs[0]>=0 else -1;return q(x)
def logq(qq):
 ax,ang=qq.to_axis_angle();ang=ang if ang<=math.pi else ang-2*math.pi;return np.array(ax)*ang
def expq(v):
 n=np.linalg.norm(v);return Quaternion(Vector(v/n),float(n)) if n>1e-10 else Quaternion()
def mid(a,b):return {n:[(a[n][0]+b[n][0])*.5,vq(q(a[n][1]).slerp(q(b[n][1]),.5)),(a[n][2]+b[n][2])*.5]for n in names}
def dag(a,b):
 d=q(a).rotation_difference(q(b)).angle;return float(np.degrees(min(d,2*math.pi-d)))
state_output=[];audits=[]
for clip in cap['clips']:
 name=clip['clip'];rows=clip['frames'];poses=[pose(x)for x in rows];N=len(rows);assert name in ['idle_shield','block_shield']
 means={n:qavg([x[n][1]for x in poses])for n in changed};waves={n:np.array([logq(means[n].inverted()@q(x[n][1]))for x in poses])for n in changed}
 def candidate(i,mode,sp,arm):
  p=poses[i];z={n:[v.copy()for v in p[n]]for n in names}
  for n in changed:
   if mode=='raw':continue
   if mode=='blend':z[n][1]=vq(q(ref[n][1]).slerp(q(p[n][1]),sp))
   else:z[n][1]=vq(q(ref[n][1])@expq(waves[n][i]*(sp if n.startswith('spine_') else arm)))
  return z
 raw=[sum(measure(p).values())for p in poses];screen=[];best=None
 configs=[('raw',1.,1.),('blend',.8,.8),('blend',.6,.6),('blend',.4,.4),('blend',.2,.2),('wave',.6,.5),('wave',.4,.3),('wave',.2,.15),('blend',0.,0.)]
 for mode,sp,arm in configs:
  seq=[candidate(i,mode,sp,arm)for i in range(N)]
  samples=list(range(0,N,4))+[N-1]
  c=[sum(measure(seq[i]).values())for i in samples]
  sc={'mode':mode,'sp':sp,'arm':arm,'sample_peak':max(c),'sample_bad':sum(x>0 for x in c)};screen.append(sc);print(name,sc,flush=True)
  if max(c)>0:continue
  counts=[sum(measure(z).values())for z in seq]
  midcounts=[sum(measure(mid(x,y)).values())for x,y in zip(seq,seq[1:])]
  wrap=sum(measure(mid(seq[-1],seq[0])).values()) if name=='idle_shield' else 0
  if max(counts+midcounts+[wrap])==0:best=(mode,sp,arm,seq,counts,midcounts,wrap);break
 if best is None:
  # Exact no-pass outcome, do not falsely label candidate clear.
  mode,sp,arm='blend',0.,0.;seq=[candidate(i,mode,sp,arm)for i in range(N)];counts=[sum(measure(z).values())for z in seq];midcounts=[sum(measure(mid(x,y)).values())for x,y in zip(seq,seq[1:])];wrap=sum(measure(mid(seq[-1],seq[0])).values())if name=='idle_shield'else 0
 else:mode,sp,arm,seq,counts,midcounts,wrap=best
 for p,z in zip(poses,seq):assert all(np.array_equal(p[n][k],z[n][k])for n in names for k in range(3)if n not in changed or k!=1)
 frames=[{'i':i,'time':rows[i]['time'],'rotations':{n:seq[i][n][1].tolist()for n in changed},'shield_world':(world(seq[i])['lowerarm_l']@mount).tolist()}for i in range(N)]
 step=max(dag(x[n][1],y[n][1])for x,y in zip(seq,seq[1:])for n in changed)
 aud={'clip':name,'source_raw_bad_keys':sum(x>0 for x in raw),'source_raw_peak_pairs':max(raw),'keys':N,'midpoints':N-1,'new_bad_keys':sum(x>0 for x in counts),'new_bad_midpoints':sum(x>0 for x in midcounts),'new_peak_pairs':max(counts+midcounts+[wrap]),'wrap_pairs':wrap,'mode':mode,'spine_gain':sp,'arm_gain':arm,'max_step_deg':step,'screen':screen}
 print('RESULT',aud,flush=True);audits.append(aud);state_output.append({'source_clip':name,'duration':clip['duration'],'loop':name=='idle_shield','frames':frames})
out={'source_model_sha256':sha(raw) if isinstance(raw,bytes)else cap['source_model_sha256'],'source_capture_sha':sha(capfile.read_bytes()),'changed':changed,'state_routes':{'idle':'idle_shield','defense':'block_shield'},'states':state_output,'game_activation':False}
pathlib.Path('shield_idle_block_overlay.json').write_text(json.dumps(out,separators=(',',':')))
pathlib.Path('shield_idle_block_receipt.json').write_text(json.dumps({'status':'PASS_REVIEW_ONLY' if all(x['new_peak_pairs']==0 for x in audits)else'HOLD','source_capture_sha':out['source_capture_sha'],'state_routes':out['state_routes'],'source_other_channels_exact':True,'audits':audits,'game_activation':False},indent=2))
