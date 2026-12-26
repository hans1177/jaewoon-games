import numpy as np, gzip, json, os, glob, re
D='m2/src/mpfb/data/'; T=D+'targets/'
def load_obj(p):
    v=[];vt=[];f=[];g='';gr=[]
    for l in open(p,errors='ignore'):
        s=l.split()
        if not s: continue
        if s[0]=='v': v.append([float(x) for x in s[1:4]])
        elif s[0]=='vt': vt.append([float(x) for x in s[1:3]])
        elif s[0]=='g': g=s[1] if len(s)>1 else ''
        elif s[0]=='f':
            q=[(int(x.split('/')[0])-1,int(x.split('/')[1])-1 if '/' in x and x.split('/')[1] else -1) for x in s[1:]]
            f.append(q); gr.append(g)
    return np.array(v),np.array(vt),f,gr
BV,BT,BF,BG=load_obj(D+'3dobjs/base.obj'); NV=len(BV)
_c={}
def target(n):
    if n in _c: return _c[n]
    o=np.zeros((NV,3))
    for l in gzip.open(T+n+'.target.gz','rt'):
        s=l.split()
        if len(s)==4 and s[0].isdigit(): o[int(s[0])]=[float(x) for x in s[1:]]
    _c[n]=o; return o
class Clo:
    def __init__(s,d):
        p=glob.glob(d+'/*.mhclo')[0]; s.dir=d; s.sc={}; b=[];w=[];o=[]; s.dele=set(); on=False;de=False; s.mat=None
        for l in open(p,errors='ignore'):
            q=l.split()
            if not q or q[0][0]=='#': continue
            if q[0] in('x_scale','y_scale','z_scale'): s.sc[q[0][0]]=(int(q[1]),int(q[2]),float(q[3]))
            elif q[0]=='obj_file': s.obj=q[1]
            elif q[0]=='material': s.mat=q[1]
            elif q[0]=='verts': on=True;de=False
            elif q[0]=='delete_verts': de=True;on=False
            elif q[0] in('weights',): on=False
            elif de:
                i=0
                while i<len(q):
                    if i+2<len(q) and q[i+1]=='-': s.dele|=set(range(int(q[i]),int(q[i+2])+1)); i+=3
                    else:
                        if q[i].isdigit(): s.dele.add(int(q[i]))
                        i+=1
            elif on and q[0].isdigit():
                if len(q)==1: b.append([int(q[0])]*3);w.append([1,0,0]);o.append([0,0,0])
                elif len(q)>=9: b.append([int(x) for x in q[:3]]);w.append([float(x) for x in q[3:6]]);o.append([float(x) for x in q[6:9]])
        s.b=np.array(b);s.w=np.array(w);s.o=np.array(o)
        s.v,s.vt,s.f,_=load_obj(d+'/'+s.obj)
    def fit(s,V):
        k=[abs(V[a][i]-V[b][i])/l if l else 1 for i,(a,b,l) in enumerate([s.sc.get(c,(0,0,0)) for c in 'xyz'])]
        return (V[s.b]*s.w[:,:,None]).sum(1)+s.o*np.array(k)
def nrm(v): return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-12)
def tris(F): 
    o=[]
    for q in F:
        for i in range(1,len(q)-1): o.append((q[0],q[i],q[i+1]))
    return o
def vnormals(V,T_):
    n=np.zeros_like(V); t=np.array(T_); c=np.cross(V[t[:,1]]-V[t[:,0]],V[t[:,2]]-V[t[:,0]])
    for i in range(3): np.add.at(n,t[:,i],c)
    return nrm(n)
