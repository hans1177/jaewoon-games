exec(open('bones_actions.py').read().split('clash_candidates=[]')[0])
# Read-only bounded late pose search. Seek closer torso/pelvis/head contact without changing root or source geometry.
tr,d=tracks('die_front');q,p=source_pose(tr,d)
def rotate(q,n,axis,deg):
 G=fk(q,p);ni=names.index(n);parent=parents[B[n]];pi=sk['joints'].index(parent);M=G[pi,:3,:3];rot=Rotation.from_quat(q[n]).as_matrix();dq=Rotation.from_euler(axis,deg,degrees=True).as_matrix();z=dict(q);z[n]=Rotation.from_matrix(M.T@dq@M@rot).as_quat();return z
groups={n:np.flatnonzero(dom==names.index(n)) for n in ['head','spine_03','pelvis','foot_l','foot_r']}
def score(q):
 P=deform(fk(q,p));base=P[:,1].min();g={n:float((P[ids,1].min()-base)*1000+4)for n,ids in groups.items()};return g, .9*g['head']+1.4*g['spine_03']+1.4*g['pelvis']+.35*(g['foot_l']+g['foot_r'])
before=score(q);edits=[];orig=dict(q)
for name in ['lowerarm_r','calf_r','upperarm_r','calf_l','thigh_l','thigh_r','neck_01','spine_02']:
 base=score(q)[1];best=(base,0,'x',q)
 for ax in ['x','z']:
  for angle in [-15,-10,-5,5,10,15]:
   cc=rotate(q,name,ax,angle);g,s=score(cc);s+=abs(angle)*1.2
   if s<best[0]:best=(s,angle,ax,cc)
 if best[1]:
  q=best[3];edits.append({'joint':name,'axis':best[2],'degrees':best[1]})
after=score(q);r={'before':before,'after':after,'edits':edits};(R/'death2_settle_probe.json').write_text(json.dumps(r,indent=2));print(r)
