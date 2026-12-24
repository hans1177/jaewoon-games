#!/usr/bin/env python3
"""리그 있는 동물 glb의 애니메이션을 Luau 데이터로 뽑는다(뼈 회전만, 쉼 자세 대비 Transform).
사용: extract_clips.py <out_dir> <glb>...  (종마다 <out_dir>/<종>.luau, 필요할 때만 require)   런타임: ReplicatedStorage/Shared/AnimalAnimator.luau"""
import json, struct, sys, os, math
import numpy as np
WANT = {"Fly_Flap":"fly","Fly":"fly","Waddle":"walk","Peck":"eat","Swim":"swim","Swim_Slow":"swim","Idle":"idle","Walk":"walk","Trot":"trot","Gallop":"run","Run":"run","Graze":"eat","Feed":"eat","Sniff":"eat",
        "Alert":"alert","Death":"death","Attack":"attack","Hit":"hit","Flee_Start":"flee"}
# Imported source clips may use lowercase names (e.g. the registered donkey-rig GLB).
WANT_CASEFOLD = {name.casefold(): key for name,key in WANT.items()}
WANT_CASEFOLD.update({"drink":"drink","shake":"shake"})
CT = {5126:('<f4',4),5122:('<i2',2),5123:('<u2',2),5121:('B',1),5120:('b',1)}
NC = {'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def load(path):
    b=open(path,'rb').read(); l=struct.unpack_from('<I',b,12)[0]; j=json.loads(b[20:20+l])
    off=20+l; bl=struct.unpack_from('<I',b,off)[0]; binb=b[off+8:off+8+bl]
    def acc(i):
        a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; dt,sz=CT[a['componentType']]; n=NC[a['type']]
        st=v.get('byteStride',sz*n); o=v.get('byteOffset',0)+a.get('byteOffset',0)
        arr=np.ndarray((a['count'],n),dtype=np.dtype(dt),buffer=binb,offset=o,strides=(st,sz)).astype(np.float64)
        if a.get('normalized'):
            arr/= {5122:32767,5123:65535,5121:255,5120:127}[a['componentType']]
        return arr
    return j,acc
def qmul(a,b):
    x1,y1,z1,w1=a; x2,y2,z2,w2=b
    return np.array([w1*x2+x1*w2+y1*z2-z1*y2, w1*y2-x1*z2+y1*w2+z1*x2, w1*z2+x1*y2-y1*x2+z1*w2, w1*w2-x1*x2-y1*y2-z1*z2])
def qinv(q): return np.array([-q[0],-q[1],-q[2],q[3]])/np.dot(q,q)
def slerp(a,b,t):
    d=np.dot(a,b)
    if d<0: b=-b; d=-d
    if d>0.9995: r=a+(b-a)*t; return r/np.linalg.norm(r)
    th=math.acos(d); s=math.sin(th); return (math.sin((1-t)*th)*a+math.sin(t*th)*b)/s
def sample(times,vals,t):
    if t<=times[0]: return vals[0]
    if t>=times[-1]: return vals[-1]
    k=np.searchsorted(times,t)-1; u=(t-times[k])/(times[k+1]-times[k]); return slerp(vals[k],vals[k+1],u)
FPS=15
def main():
    outdir=sys.argv[1]; os.makedirs(outdir,exist_ok=True); made=[]
    for path in sys.argv[2:]:
        name=os.path.splitext(os.path.basename(path))[0]
        j,acc=load(path)
        if not j.get('skins') or not j.get('animations'): continue
        joints=j['skins'][0]['joints']
        rest={i:np.array(j['nodes'][i].get('rotation',[0,0,0,1]),float) for i in joints}
        clips={}
        for a in j['animations']:
            key=WANT_CASEFOLD.get(str(a.get('name') or '').casefold())
            if not key or key in clips: continue
            chans={}
            for c in a['channels']:
                if c['target']['path']!='rotation' or c['target'].get('node') not in rest: continue
                s_=a['samplers'][c['sampler']]; chans[c['target']['node']]=(acc(s_['input'])[:,0],acc(s_['output']))
            if not chans: continue
            dur=max(float(t[-1]) for t,_ in chans.values())
            n=max(2,int(round(dur*FPS))+1)
            moving=[i for i,(t,v) in chans.items() if np.max(np.abs(v-v[0]))>1e-3 or np.max(np.abs(v[0]-rest[i]))>1e-3]
            frames=[]
            for f in range(n):
                tt=min(dur,f/FPS); row=[]
                for i in moving:
                    t,v=chans[i]; q=sample(t,v,tt); d=qmul(qinv(rest[i]),q); d/=np.linalg.norm(d)
                    if d[3]<0: d=-d
                    row+=[round(float(x),3) for x in d]
                frames.append(row)
            clips[key]=(dur,[j['nodes'][i].get('name') for i in moving],frames)
        if not clips: continue
        L=["--!strict","-- 자동 생성: tools/animals/extract_clips.py ("+name+".glb 원본 애니 → 뼈 회전 Transform). 손으로 고치지 말 것.","return {"]
        for k,(dur,bones,frames) in clips.items():
            fr=",".join("{"+",".join(("%g"%x) for x in r)+"}" for r in frames)
            L.append(f'\t{k} = {{ dur = {dur:.3f}, fps = {FPS}, bones = {{'+",".join(f'"{b}"' for b in bones)+'}, frames = {'+fr+'} },')
        L.append("}")
        open(os.path.join(outdir,name.replace('-','_')+".luau"),'w').write("\n".join(L)+"\n"); made.append(name)
    print(len(made),"종:", " ".join(made))
main()
