# 동작의 한 구간만 잘라 천천히 오가며 반복하는 자세로 만든다: clip_hold.py 모델.glb 나갈.glb 원본동작 새이름 시작비율 끝비율 초
import sys,json,struct,types,os,numpy as np
gm=types.ModuleType('gm');exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'game_models.py')).read().split('\nmain(sys.argv')[0],gm.__dict__)
J,B=gm.read(sys.argv[1]);src,new,a,b,sec=sys.argv[3],sys.argv[4],*map(float,sys.argv[5:8]);A=next(x for x in J['animations'] if x['name']==src);L=max(float(gm.acc(J,B,A['samplers'][c['sampler']]['input'])[-1,0]) for c in A['channels'])
n=int(sec*30)+1;tt=np.linspace(0,sec,n);at=L*(a+(b-a)*(.5-.5*np.cos(2*np.pi*tt/sec)));ti=gm.put(J,B,tt[:,None],'SCALAR');N=dict(name=new,channels=[],samplers=[])
for c in A['channels']:
    s=A['samplers'][c['sampler']];x=gm.acc(J,B,s['input'])[:,0];v=gm.acc(J,B,s['output']).astype(float);p=c['target']['path']
    if p=='weights': continue
    if p=='rotation':
        for f in range(1,len(v)):
            if v[f]@v[f-1]<0:v[f]*=-1
    o=np.stack([np.interp(at,x,v[:,k]) for k in range(v.shape[1])],1) if len(x)>1 else np.repeat(v[:1],n,0)
    if p=='rotation': o/=np.linalg.norm(o,axis=1,keepdims=True)
    N['samplers'].append(dict(input=ti,output=gm.put(J,B,o,'VEC4' if p=='rotation' else 'VEC3'),interpolation='LINEAR'));N['channels'].append(dict(sampler=len(N['samplers'])-1,target=dict(c['target'])))
J['animations']=[x for x in J['animations'] if x['name'] not in(new,src) or x['name']==src!=new and x['name']!=new]+[N]
while len(B)%4:B.append(0)
J['buffers'][0]['byteLength']=len(B);j=json.dumps(J,ensure_ascii=False,separators=(',',':')).encode();j+=b' '*(-len(j)%4);open(sys.argv[2],'wb').write(b'glTF'+struct.pack('<II',2,28+len(j)+len(B))+struct.pack('<I',len(j))+b'JSON'+j+struct.pack('<I',len(B))+b'BIN\0'+bytes(B));print(new,'%.1f초'%sec)
