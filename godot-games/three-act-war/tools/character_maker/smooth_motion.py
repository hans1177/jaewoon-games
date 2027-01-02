# 동작 매끈하게: 완성 GLB 안의 동작에서 뼈가 한 순간에 튀는 곳(관절 뒤집힘)을 찾아 곡선으로 다시 잇고, 전체를 고르게 다듬는다
# 쓰는 법: python3 smooth_motion.py 원본.glb 나갈파일.glb   (겉모양·뼈대·동작 길이는 그대로, 동작 자료만 초당 60칸으로 다시 쓴다)
import sys,json,struct,numpy as np
from scipy.ndimage import gaussian_filter1d
FPS=60;LOOP=('idle','walk','run')
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32};NC=dict(SCALAR=1,VEC2=2,VEC3=3,VEC4=4,MAT4=16)
def read(p): b=open(p,'rb').read();n=struct.unpack('<I',b[12:16])[0];return json.loads(b[20:20+n]),b[28+n:]
def acc(J,B,i):
    a=J['accessors'][i];bv=J['bufferViews'][a['bufferView']];t=np.dtype(CT[a['componentType']]);k=NC[a['type']];o=bv.get('byteOffset',0)+a.get('byteOffset',0);st=bv.get('byteStride') or t.itemsize*k
    return np.frombuffer(B,np.uint8,st*(a['count']-1)+t.itemsize*k,o) if 0 else np.lib.stride_tricks.as_strided(np.frombuffer(B,t,-1 if 0 else ((len(B)-o)//t.itemsize),o),(a['count'],k),(st,t.itemsize)).copy()
def slerp(a,b,t):
    d=np.clip((a*b).sum(-1,keepdims=True),-1,1);b=np.where(d<0,-b,b);d=np.abs(d);th=np.arccos(np.clip(d,0,1));s=np.sin(th);t=np.asarray(t).reshape(-1,1);w0=np.where(s<1e-5,1-t,np.sin((1-t)*th)/np.maximum(s,1e-9));w1=np.where(s<1e-5,t,np.sin(t*th)/np.maximum(s,1e-9));q=a*w0+b*w1;return q/np.linalg.norm(q,axis=-1,keepdims=True)
def step(q): return np.degrees(2*np.arccos(np.clip(np.abs((q[1:]*q[:-1]).sum(1)),0,1)))
def unroll(q):
    q=q.copy()
    for i in range(1,len(q)):
        if q[i]@q[i-1]<0: q[i]=-q[i]
    return q
def resample(t,v,T,rot):
    t,i=np.unique(t,return_index=True);v=v[i];n=max(int(round(T*FPS)),2)+1;x=np.linspace(0,T,n)
    if len(t)<2: return x,np.repeat(v[:1],n,0)
    k=np.clip(np.searchsorted(t,x,side='right')-1,0,len(t)-2);f=np.clip((x-t[k])/(t[k+1]-t[k]),0,1);return x,(slerp(v[k],v[k+1],f) if rot else v[k]*(1-f[:,None])+v[k+1]*f[:,None])
def filt(v,s,loop):
    if loop: m=len(v)-1;w=gaussian_filter1d(np.tile(v[:m],(3,1)),s,axis=0)[m:2*m];return np.concatenate([w,w[:1]])
    w=gaussian_filter1d(v,s,axis=0,mode='nearest');n=len(v);e=np.clip(np.minimum(np.arange(n),n-1-np.arange(n))/6.,0,1)[:,None];return v*(1-e)+w*e   # 처음과 끝 자세는 그대로
def mend(q,loop,lim):   # 튀는 칸 둘레를 비우고 앞뒤 자세를 부드럽게 잇는다
    n=len(q);fixed=0
    for _ in range(6):
        d=step(q);med=np.array([np.median(d[max(i-8,0):i+9]) for i in range(len(d))]);bad=np.where((d>lim)&(d>med*3.0))[0]
        if not len(bad): break
        g=np.split(bad,np.where(np.diff(bad)>6)[0]+1)
        for c in g:
            big=d[c].max();h=int(np.clip(4+big/16,5,13));a,b=max(c[0]-h,0),min(c[-1]+1+h,n-1);u=np.linspace(0,1,b-a+1);q[a:b+1]=slerp(np.repeat(q[a:a+1],b-a+1,0),np.repeat(q[b:b+1],b-a+1,0),u*u*u*(u*(u*6-15)+10));fixed+=1
        q=unroll(q)
    return q,fixed
def main(src,dst,lim=20.):
    J,B=read(src);B=bytes(B);out=bytearray();AC=[];BV=[];keep={};views={}
    def put(x,ty,ct=5126,mm=False):
        while len(out)%4: out.append(0)
        x=np.ascontiguousarray(x);BV.append(dict(buffer=0,byteOffset=len(out),byteLength=x.nbytes));out.extend(x.tobytes());a=dict(bufferView=len(BV)-1,componentType=ct,count=len(x),type=ty)
        if mm: a['min'],a['max']=[float(z) for z in np.atleast_1d(x.min(0))],[float(z) for z in np.atleast_1d(x.max(0))]
        AC.append(a);return len(AC)-1
    def copyv(i):
        if i not in views:
            while len(out)%4: out.append(0)
            b=dict(J['bufferViews'][i]);o=b.get('byteOffset',0);d=B[o:o+b['byteLength']];b['byteOffset']=len(out);out.extend(d);BV.append(b);views[i]=len(BV)-1
        return views[i]
    def copya(i):
        if i not in keep:
            a=dict(J['accessors'][i]);a['bufferView']=copyv(a['bufferView']);AC.append(a);keep[i]=len(AC)-1
        return keep[i]
    for m in J['meshes']:
        for p in m['primitives']:
            p['attributes']={k:copya(v) for k,v in p['attributes'].items()}
            if 'indices' in p: p['indices']=copya(p['indices'])
    for s in J.get('skins',[]):
        if 'inverseBindMatrices' in s: s['inverseBindMatrices']=copya(s['inverseBindMatrices'])
    for im in J.get('images',[]):
        if 'bufferView' in im: im['bufferView']=copyv(im['bufferView'])
    rep=[]
    for a in J['animations']:
        loop=a['name'] in LOOP;T=max(float(acc(J,B,s['input']).max()) for s in a['samplers']);new=[];tid=None;n0=w0=w1=0
        for ch in a['channels']:
            s=a['samplers'][ch['sampler']];t=acc(J,B,s['input']).ravel().astype(float);v=acc(J,B,s['output']).astype(float);pa=ch['target']['path'];rot=pa=='rotation'
            if s.get('interpolation')=='CUBICSPLINE': v=v.reshape(len(t),3,-1)[:,1]
            if pa=='weights': raise SystemExit('모양 변형 동작은 다루지 않는다')
            if rot: v=v/np.linalg.norm(v,axis=1,keepdims=True);v=unroll(v)
            x,v=resample(t,v,T,rot)
            if rot:
                w0=max(w0,step(v).max());v,f=mend(unroll(v),loop,lim);n0+=f;v=unroll(v)
                if loop and v[0]@v[-1]<0: pass
                v=filt(v,2.2 if not loop else 1.8,loop and v[0]@v[-1]>.999);v/=np.linalg.norm(v,axis=1,keepdims=True);w1=max(w1,step(v).max())
            elif pa=='translation': v=filt(v,2.0,loop and np.abs(v[0]-v[-1]).max()<1e-3)
            if tid is None: tid=put(x.astype(np.float32),'SCALAR',mm=True)
            new.append(dict(input=tid,output=put(v.astype(np.float32),'VEC4' if rot else 'VEC3'),interpolation='LINEAR'));ch['sampler']=len(new)-1
        a['samplers']=new;rep.append('%s: 튄 곳 %d, 한 칸 최대 %.0f→%.0f도'%(a['name'],n0,w0,w1))
    J['accessors'],J['bufferViews']=AC,BV
    while len(out)%4: out.append(0)
    J['buffers']=[dict(byteLength=len(out))];js=json.dumps(J,ensure_ascii=False,separators=(',',':')).encode();js+=b' '*(-len(js)%4);open(dst,'wb').write(struct.pack('<4sII',b'glTF',2,28+len(js)+len(out))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(out),b'BIN\0')+bytes(out));print(dst.split('/')[-1],'%.1fMB'%((28+len(js)+len(out))/1e6));[print('  ',r) for r in rep]
if __name__=='__main__': main(*sys.argv[1:3])
