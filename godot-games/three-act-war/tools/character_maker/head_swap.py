# 머리 바꿔 붙이기: 다른 곳에서 만든 몸(GLB)에 우리 제작기가 만든 머리(얼굴·머리카락·눈·눈썹·목)를 붙인다. 뼈 이름이 같아야 한다
# 쓰는 법: python3 maker/head_swap.py <머리 GLB> <몸 GLB> <나올 GLB> [--flag 각도]   (--flag: 깃발 천이 옆에서도 보이게 깃대 둘레로 돌린다)
import sys,os,json,struct,io
import numpy as np
from PIL import Image
T={5121:np.uint8,5123:np.uint16,5125:np.uint32,5126:np.float32};C={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def load(n):
    b=open(n,'rb').read();l=struct.unpack('<I',b[12:16])[0];return json.loads(b[20:20+l]),bytearray(b[28+l:])
def acc(J,B,i):
    a=J['accessors'][i];v=J['bufferViews'][a['bufferView']];t=np.dtype(T[a['componentType']]);c=C[a['type']];o=v.get('byteOffset',0)+a.get('byteOffset',0);st=v.get('byteStride',0) or t.itemsize*c
    r=np.lib.stride_tricks.as_strided(np.frombuffer(bytes(B[o:o+st*(a['count']-1)+t.itemsize*c]),np.uint8),(a['count'],t.itemsize*c),(st,1)) if a['count'] else np.zeros((0,t.itemsize*c),np.uint8)
    r=np.frombuffer(np.ascontiguousarray(r).tobytes(),t).reshape(-1,c);return r/np.iinfo(t).max if a.get('normalized') else r
def put(J,B,arr,typ,ct,target=None,mm=False):
    while len(B)%4: B.append(0)
    o=len(B);d=np.ascontiguousarray(arr).tobytes();B.extend(d);J['bufferViews'].append({'buffer':0,'byteOffset':o,'byteLength':len(d),**({'target':target} if target else {})})
    a={'bufferView':len(J['bufferViews'])-1,'componentType':ct,'count':len(arr),'type':typ}
    if mm: a['min']=arr.min(0).astype(float).tolist();a['max']=arr.max(0).astype(float).tolist()
    J['accessors'].append(a);return len(J['accessors'])-1
def who(J):   # 사람 몸이 든 그림체와 뼈대를 찾는다. 말 탄 병사는 기수 뼈 이름 앞에 rider_ 가 붙는다
    for x in J['nodes']:
        if 'mesh' in x and 'skin' in x:
            n=[J['nodes'][i].get('name') for i in J['skins'][x['skin']]['joints']]
            if 'rider_head' in n: return x['mesh'],x['skin'],'rider_'
    x=next(x for x in J['nodes'] if 'mesh' in x and 'skin' in x);return x['mesh'],x['skin'],''
def prim(J,B):
    me,si,pre=who(J);p=J['meshes'][me]['primitives'][0];A=p['attributes'];sk=J['skins'][si];names=[(J['nodes'][i].get('name') or '')[len(pre):] for i in sk['joints']]
    return p,{k:acc(J,B,v) for k,v in A.items()},acc(J,B,p['indices']).ravel().astype(np.int64),names,acc(J,B,sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float)
def dominant(a,names): return np.array(names)[a['JOINTS_0'].astype(int)[np.arange(len(a['JOINTS_0'])),a['WEIGHTS_0'].argmax(1)]]
NECK=float(os.environ.get('NECK','.10'))
NECKR=float(os.environ.get('NECKR','.066'))
def swap(hf,bf,out,flag=0.):
    os.environ.setdefault('CAST','1');HJ,HB=load(hf);BJ,BB=load(bf);_,ha,hi,hn,hib=prim(HJ,HB);bp,ba,bi,bn,bib=prim(BJ,BB)
    im=HJ['images'][HJ['textures'][HJ['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']]['source']];v=HJ['bufferViews'][im['bufferView']];tex=Image.open(io.BytesIO(bytes(HB[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']]))).convert('RGBA')
    k9=float(os.environ.get('HAIRLIGHT','0'))
    if k9:   # 밝은 머리는 어둡게 칠해 만들었다(bright_hair.py). 머리카락 색만 같은 배율로 되돌린다
        q=np.asarray(tex).astype(float);h9=np.asarray(tex.convert('RGB').convert('HSV')).astype(float)*[360/255,1/255,1/255];m9=np.clip((h9[...,0]-20)/5,0,1)*np.clip((62-h9[...,0])/6,0,1)*np.clip((h9[...,1]-.18)/.1,0,1)*np.clip((.56-h9[...,2])/.08,0,1);m9[:260,:520]=0
        q[...,:3]=np.clip(q[...,:3]*(1+(1/k9-1)*m9[...,None]),0,255);tex=Image.fromarray(q.astype(np.uint8),'RGBA')
    N=2048.;R={'face':(1030,4,1014,1014),'hair1':(1538,1026,508,508),'hair2':(1538,1536,508,508),'eye':(4,4,508,254)};uv=ha['TEXCOORD_0']*N;own=np.full(len(uv),'',object)
    for k,(x,y,w,h) in R.items(): own[(uv[:,0]>=x-1)&(uv[:,0]<=x+w+1)&(uv[:,1]>=y-1)&(uv[:,1]<=y+h+1)]=k
    hd=dominant(ha,hn);t=hi.reshape(-1,3);yh=np.linalg.inv(hib[hn.index('head')])[1,3];hp=ha['POSITION']=ha['POSITION'].copy();zc=float(np.median(hp[hd=='neck_01'][:,2])) if (hd=='neck_01').any() else 0.;r9=np.hypot(hp[:,0],hp[:,2]-zc);nk=np.isin(hd,('neck_01','neck_02','spine_03'))&(own!='')&(hp[:,1]<yh-NECK);lim=np.interp(hp[:,1],[yh-NECK-.05,yh-NECK],[NECKR,.2]);f9=np.where(nk&(r9>lim),lim/np.maximum(r9,1e-6),1.);hp[:,0]*=f9;hp[:,2]=zc+(hp[:,2]-zc)*f9   # 깃 속으로 들어가는 목 아래쪽을 오므린다
    keep=(own[t]!='').all(1)&np.isin(hd[t],('head','neck_01','neck_02','spine_03')).all(1)
    t=t[keep]
    # 몸에서 원래 머리를 뗀다(목은 깃 속에 남아도 새 목이 덮는다)
    bd=dominant(ba,bn);bt=bi.reshape(-1,3);gone=(bd[bt]=='head').sum(1)>=2
    hb=bn.index('head');P0=ba['POSITION'];cut=P0[bd=='head'][:,1].min() if (bd=='head').any() else 9;nk=np.isin(bd,('neck_01','neck_02'))
    hy=np.linalg.inv(bib[hb])[1,3];up=(P0[:,1]>hy+.005)&~np.array([n.startswith(('hand','lowerarm','upperarm','thumb','index','middle','ring','pinky')) for n in bd]);gone|=up[bt].any(1)   # 머리뼈 위로 남은 머리카락 조각
    bt=bt[~gone];print('머리 면 %d 붙임, 몸에서 %d 면 뗌'%(len(t),gone.sum()))
    M=np.linalg.inv(bib[hb])@hib[hn.index('head')];u,idx=np.unique(t,return_inverse=True);P=(np.c_[ha['POSITION'][u],np.ones(len(u))]@M.T)[:,:3];Nn=ha['NORMAL'][u]@np.linalg.inv(M[:3,:3]);Nn/=np.linalg.norm(Nn,axis=1)[:,None]+1e-9
    mp=np.array([bn.index(n) if n in bn else bn.index('head') for n in hn]);jj=mp[ha['JOINTS_0'][u].astype(int)];ww=ha['WEIGHTS_0'][u].astype(np.float32);ww/=ww.sum(1,keepdims=True)
    if flag:   # 깃대: 손에 붙은 점들의 가장 긴 방향이 축이다. 위쪽 천만 돌린다
        s=np.where(bd=='hand_r')[0];q=P0[s].astype(float);c0=q.mean(0);ax=np.linalg.svd(q-c0,full_matrices=False)[2][0];h=(q-c0)@ax
        rad=np.linalg.norm(q-c0-h[:,None]*ax,axis=1);top=1 if rad[h>np.percentile(h,80)].max()>rad[h<np.percentile(h,20)].max() else -1;h=h*top;ax=ax*top
        pole=rad<np.percentile(rad,30)+.02;lo=(h<np.percentile(h,35));c1=q[lo].mean(0) if lo.any() else c0;g=h>h.min()+.52*np.ptp(h);a=np.radians(flag);K=np.array([[0,-ax[2],ax[1]],[ax[2],0,-ax[0]],[-ax[1],ax[0],0]]);Rm=np.eye(3)+np.sin(a)*K+(1-np.cos(a))*K@K
        b0=c1+((q-c1)@ax)[:,None]*ax;ba['POSITION']=P0.copy();ba['POSITION'][s[g]]=((q-b0)@Rm.T+b0)[g];ba['NORMAL']=ba['NORMAL'].copy();ba['NORMAL'][s[g]]=(ba['NORMAL'][s]@Rm.T)[g];print('깃발 천 %d점 %d도 돌림'%(g.sum(),flag))
        A=bp['attributes'];A['POSITION']=put(BJ,BB,ba['POSITION'].astype(np.float32),'VEC3',5126,34962,True);A['NORMAL']=put(BJ,BB,ba['NORMAL'].astype(np.float32),'VEC3',5126,34962)
    bp['indices']=put(BJ,BB,bt.ravel().astype(np.uint32).reshape(-1,1),'SCALAR',5125,34963)
    # 머리 그림만 잘라 담는다
    W=Image.new('RGBA',(1536,1280));box={'face':(0,0,1014,1014),'hair1':(1016,0,508,508),'hair2':(1016,510,508,508),'eye':(0,1016,508,254)};U=np.zeros((len(u),2))
    for k,(x,y,w,h) in R.items():
        X,Y,w2,h2=box[k];W.paste(tex.crop((x,y,x+w,y+h)).resize((w2,h2),Image.LANCZOS),(X,Y));m=own[u]==k;U[m]=(uv[u][m]-[x,y])/[w,h]*[w2,h2]+[X,Y]
    f=io.BytesIO();W.save(f,'PNG',optimize=True);d=f.getvalue()
    while len(BB)%4: BB.append(0)
    BJ['bufferViews'].append({'buffer':0,'byteOffset':len(BB),'byteLength':len(d)});BB.extend(d);BJ['images'].append({'bufferView':len(BJ['bufferViews'])-1,'mimeType':'image/png','name':'head'});BJ['textures'].append({**BJ['textures'][0],'source':len(BJ['images'])-1})
    m=json.loads(json.dumps(BJ['materials'][bp.get('material',0)]));m['name']='head';m.pop('normalTexture',None);m.update(alphaMode='MASK',alphaCutoff=.5,doubleSided=True);m['pbrMetallicRoughness'].update(baseColorTexture={'index':len(BJ['textures'])-1},metallicFactor=0.,roughnessFactor=.85);m['pbrMetallicRoughness'].pop('metallicRoughnessTexture',None);BJ['materials'].append(m)
    at={'POSITION':put(BJ,BB,P.astype(np.float32),'VEC3',5126,34962,True),'NORMAL':put(BJ,BB,Nn.astype(np.float32),'VEC3',5126,34962),'TEXCOORD_0':put(BJ,BB,(U/[1536,1280]).astype(np.float32),'VEC2',5126,34962),**({'COLOR_0':put(BJ,BB,ha['COLOR_0'][u].astype(np.float32),{3:'VEC3',4:'VEC4'}[ha['COLOR_0'].shape[1]],5126,34962)} if 'COLOR_0' in ha else {}),'JOINTS_0':put(BJ,BB,jj.astype(np.uint16),'VEC4',5123,34962),'WEIGHTS_0':put(BJ,BB,ww,'VEC4',5126,34962)}
    BJ['meshes'][who(BJ)[0]]['primitives'].append({'attributes':at,'indices':put(BJ,BB,idx.ravel().astype(np.uint32).reshape(-1,1),'SCALAR',5125,34963),'material':len(BJ['materials'])-1})
    while len(BB)%4: BB.append(0)
    BJ['buffers'][0]['byteLength']=len(BB);j=json.dumps(BJ,ensure_ascii=False,separators=(',',':')).encode();j+=b' '*(-len(j)%4)
    open(out,'wb').write(struct.pack('<III',0x46546C67,2,28+len(j)+len(BB))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(BB),0x004E4942)+bytes(BB));print(out,'%.1fMB'%(os.path.getsize(out)/1e6))
if __name__=='__main__':
    fl=float(sys.argv[sys.argv.index('--flag')+1]) if '--flag' in sys.argv else 0.;swap(*sys.argv[1:4],fl)
