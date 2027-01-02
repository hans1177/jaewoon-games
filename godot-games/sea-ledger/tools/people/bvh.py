import numpy as np
def rx(a,ax):
    c,s=np.cos(a),np.sin(a);z=np.zeros_like(a);o=np.ones_like(a)
    m={'X':[[o,z,z],[z,c,-s],[z,s,c]],'Y':[[c,z,s],[z,o,z],[-s,z,c]],'Z':[[c,-s,z],[s,c,z],[z,z,o]]}[ax]
    return np.moveaxis(np.array([[np.broadcast_to(x,a.shape) for x in r] for r in m]),-1,0)
class Bvh:
    def __init__(s,p):
        L=open(p).read().split('\n'); s.n=[];s.par=[];s.off=[];s.ch=[];st=[];i=0;end=False
        while 'MOTION' not in L[i]:
            q=L[i].split()
            if q:
                if q[0] in('ROOT','JOINT'): s.n.append(q[1]);s.par.append(st[-1] if st else -1);s.ch.append([]);s.off.append([0,0,0]);cur=len(s.n)-1
                elif q[0]=='End': cur=-9
                elif q[0]=='{': st.append(cur)
                elif q[0]=='}': st.pop()
                elif q[0]=='OFFSET' and st[-1]>=0: s.off[st[-1]]=[float(x) for x in q[1:4]]
                elif q[0]=='OFFSET': s.end=getattr(s,'end',{}); s.end[st[-2]]=[float(x) for x in q[1:4]]
                elif q[0]=='CHANNELS': s.ch[st[-1]]=q[2:]
            i+=1
        s.dt=float(L[i+2].split()[-1]); s.m=np.array([[float(x) for x in l.split()] for l in L[i+3:] if l.strip()][1:])   # 첫 장은 T자세라 뺀다
        s.off=np.array(s.off); N=len(s.m); k=0; s.R=np.zeros((N,len(s.n),3,3)); s.P=np.zeros((N,len(s.n),3))
        for j in range(len(s.n)):
            r=np.broadcast_to(np.eye(3),(N,3,3)); t=np.broadcast_to(s.off[j],(N,3)).copy()
            for c in s.ch[j]:
                if c[1:]=='position': t[:,'XYZ'.index(c[0])]=s.m[:,k]
                else: r=r@rx(np.radians(s.m[:,k]),c[0])
                k+=1
            if s.par[j]<0: s.R[:,j]=r; s.P[:,j]=t
            else: q=s.par[j]; s.R[:,j]=s.R[:,q]@r; s.P[:,j]=s.P[:,q]+np.einsum('nij,nj->ni',s.R[:,q],t)
        s.i={n:j for j,n in enumerate(s.n)}
