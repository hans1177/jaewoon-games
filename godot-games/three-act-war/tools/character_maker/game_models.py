# 승인된 GLB → 게임에 넣는 GLB: 동작 이름을 게임 규칙(idle walk attack hit death)에 맞추고, 없는 동작은 같은 뼈대의 다른 승인 모델에서 옮겨 온다
# 쓰는 법: python3 game_models.py 원본.glb 나갈파일.glb [--from 동작원본.glb --take hit,death] [--rename fire=attack]
import sys,json,struct,hashlib,numpy as np
def read(p):
    b=open(p,'rb').read();assert b[:4]==b'glTF';n=struct.unpack('<I',b[12:16])[0];return json.loads(b[20:20+n]),bytearray(b[28+n:])
def acc(J,B,i):
    a=J['accessors'][i];assert a['componentType']==5126;k=dict(SCALAR=1,VEC3=3,VEC4=4)[a['type']];v=J['bufferViews'][a['bufferView']];assert not v.get('byteStride') or v['byteStride']==4*k
    o=v.get('byteOffset',0)+a.get('byteOffset',0);return np.frombuffer(bytes(B[o:o+a['count']*k*4]),np.float32).reshape(-1,k).copy()
def put(J,B,x,ty):
    while len(B)%4: B.append(0)
    J['bufferViews'].append(dict(buffer=0,byteOffset=len(B),byteLength=x.nbytes));B.extend(x.astype(np.float32).tobytes());a=dict(bufferView=len(J['bufferViews'])-1,componentType=5126,count=len(x),type=ty)
    if ty=='SCALAR': a['min'],a['max']=[float(x.min())],[float(x.max())]
    J['accessors'].append(a);return len(J['accessors'])-1
def main(a):
    J,B=read(a[0]);out=a[1];op=lambda k:a[a.index(k)+1] if k in a else None
    for r in (op('--rename') or '').split(','):
        if r:
            x,y=r.split('=');[an.update(name=y) for an in J['animations'] if an['name']==x]
    if op('--from'):
        S,SB=read(op('--from'));dst={n.get('name'):i for i,n in enumerate(J['nodes'])};rest=lambda Q,n:np.array(next(x for x in Q['nodes'] if x.get('name')==n).get('translation',[0,0,0]),float);h0,h1=rest(S,'pelvis'),rest(J,'pelvis');sc=h1[1]/h0[1]
        for nm in op('--take').split(','):
            an=next(x for x in S['animations'] if x['name']==nm);N=dict(name=nm,channels=[],samplers=[]);times={}
            for c in an['channels']:
                node=S['nodes'][c['target']['node']]['name'];pa=c['target']['path'];s=an['samplers'][c['sampler']]
                if node not in dst or pa=='scale' or (pa=='translation' and node!='pelvis') or s.get('interpolation','LINEAR')=='CUBICSPLINE': continue
                v=acc(S,SB,s['output'])
                if pa=='translation': v=(v-h0)*sc+h1
                if s['input'] not in times: times[s['input']]=put(J,B,acc(S,SB,s['input']),'SCALAR')
                N['samplers'].append(dict(input=times[s['input']],output=put(J,B,v,'VEC4' if pa=='rotation' else 'VEC3'),interpolation=s.get('interpolation','LINEAR')));N['channels'].append(dict(sampler=len(N['samplers'])-1,target=dict(node=dst[node],path=pa)))
            J['animations']=[x for x in J['animations'] if x['name']!=nm]   # 같은 이름은 새것으로 바꾼다(겹쳐 쌓이지 않게)
            J['animations'].append(N);print('동작 옮김',nm,len(N['channels']),'가닥')
    J['buffers'][0]['byteLength']=len(B)
    while len(B)%4: B.append(0)
    j=json.dumps(J,ensure_ascii=False,separators=(',',':')).encode();j+=b' '*(-len(j)%4);d=b'glTF'+struct.pack('<II',2,28+len(j)+len(B))+struct.pack('<I',len(j))+b'JSON'+j+struct.pack('<I',len(B))+b'BIN\0'+bytes(B);open(out,'wb').write(d)
    need={'idle','walk','attack','hit','death'}-{x['name'] for x in J['animations']};print(out.split('/')[-1],'%.1fMB'%(len(d)/1e6),'빠진 동작:',sorted(need) or '없음',hashlib.sha256(d).hexdigest()[:16])
main(sys.argv[1:])
