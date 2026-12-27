import sys; sys.argv=['x','m']; sys.path.insert(0,'.')
from build import *; import action
V,M=person('m'); r=rig_of(V); gy=V[list(JV['joint-ground'])].mean(0)[1]*S
H={n:r['head'][n]-np.array([0,gy,0]) for n in NAMES}; H['Root']=np.zeros(3); r2={'names':NAMES,'parent':r['parent'],'head':H}
def ang(q): return np.degrees(2*np.arccos(np.clip(np.abs((q[1:]*q[:-1]).sum(-1)),0,1)))
for k,(b,ks,w) in action.A.items():
    Q,root,_,L,_=action.play(r2,[(a,dict(c)) for a,c in ks],b); t=sorted([(round(ang(q).max()),n,int(ang(q).argmax())) for n,q in Q.items() if n in MAP],reverse=True)[:3]
    wr=max(np.degrees(np.arccos(np.clip(Rq(Q['hand_'+d]).trace(axis1=1,axis2=2)/2-.5,-1,1))).max() for d in 'lr'); print(k,len(root),t,'손목',round(wr))
