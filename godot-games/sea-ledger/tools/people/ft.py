import pickle,sys,time,numpy as np,fight; from motion import fk
r=pickle.load(open('rig_m.pkl','rb')); t=time.time(); o=fight.all_clips(r)
for n,(Q,R,T,L,i) in o.items():
    F=[fk(r,Q,R,t)[1] for t in range(len(R))]; h=np.array([f['hand_r'] for f in F]); v=np.linalg.norm(np.diff(h,axis=0),axis=1)*60; st=max((np.degrees(2*np.arccos(np.clip(np.abs((q[1:]*q[:-1]).sum(-1)),0,1))).max(),k+'@%d'%np.argmin(np.abs((q[1:]*q[:-1]).sum(-1)))) for k,q in Q.items()); lo=min(min(f['ball_l'][1]-r['head']['ball_l'][1],f['ball_r'][1]-r['head']['ball_r'][1]) for f in F)
    sl=[]
    for sd in 'lr': b=np.array([f['ball_'+sd] for f in F])+T; g=(b[:-1,1]-r['head']['ball_'+sd][1]<.03); sl.append((np.linalg.norm(np.diff(b[:,[0,2]],axis=0),axis=1)*60*g).mean())
    print(int(v.argmax()),'%-14s L%.2f hand %.1f m/s  max step %.0f %s  low %.3f slip %.2f/%.2f go %.2f'%(n,L,v.max(),*st,lo,*sl,T[-1,2]),i.get('beats',i.get('swing','')) if n in('blade_chain','heavy_chain','blade_1','ult_blade') else '')
print(time.time()-t)
