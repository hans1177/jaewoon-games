# 가벼운 모델을 그림 한 장, 덩어리 하나로 합친다 → <id>_lite/one.json + atlas.png (병사 1명 = 그리기 1번)
import json,os,sys,numpy as np
from PIL import Image
ID=sys.argv[1];D='sl/taw/%s_lite/'%ID;info=json.load(open(D+'info.json'));P=info['pal'];import os;CAST=os.path.exists(D+'art.png') and 'cast' in info;N=2048 if CAST else 1024;A=Image.new('RGBA',(N,N),(128,128,128,255));CC=info.get('cast',{})
R={'face':(0,0,640,350),'hair':(640,0,384,230),'cuirass':(0,350,300,364),'sh_front':(300,350,250,369),'sh_back':(550,350,140,207),'strand':(640,230,120,120),'eye':(760,230,76,38),'sword':(0,724,112,298),'brow':(840,230,180,98),'flag':(120,724,200,156),'bow':(400,724,150,298),'arrow':(560,724,50,298),'hand':(330,724,300,176)}
if CAST: R['hair']=(1060,460,960,520);R['face']=(1060,0,640,350);R['hand']=(1710,0,330,194);R['eye']=(4,4,508,254);R['brow']=(524,4,350,217)   # 얼굴에서 눈이 제일 먼저 보인다: 비어 있는 왼쪽 위를 크게 쓴다
BK=None
if CAST and CC.get('bake_head',True)!=False and os.path.exists('sl/taw/%s/armor.json'%ID):   # 완성된 확대용 머리를 줄여서 쓴다
    sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)));import bake;BK=bake.head(ID);BC_=[(1030,4,1014),(1538,1026,508),(1538,1536,508)];R['hand']=(520,4,330,194)
    for q in('hair','face','brow'): R.pop(q)
CR={'face':(0,0,2660,1648),'brow':(0,0,1330,824)}
for k,(x,y,w,h) in R.items():
    try: im=Image.open(D+k+'.png').convert('RGBA')
    except FileNotFoundError: continue
    if k in CR: im=im.crop(CR[k])
    if k!='hair': im.putalpha(255)
    A.paste(im.resize((w,h),Image.LANCZOS),(x,y))
S={'trim':P.get('trim',[214,198,172]),'cloth_':P['cloth'],'under':P['under'],'leather':P['leather'],'leather2':[int(c*.72) for c in P['leather']],'boot':[int(c*1.12) for c in P['leather']],'cape_':P['cape'],'plume':P['plume'],'wood':P['wood'],'slit':[14,14,20],'sole':[int(c*.7) for c in P['leather']],'skin':P['skin'],'grip':[int(c*.85) for c in P['cloth']]}
sw={}
S.update({m+'@':c for m,c in CC.items()})
if CAST: A.paste(Image.open(D+'art.png').convert('RGBA').resize((1536,1024),Image.LANCZOS),(0,1024))
for i,(k,c) in enumerate(S.items()):
    x=(700+(i%8)*36) if not CAST else (6 if BK else 1100)+(i%20)*40;y_=(360+(i//8)*24) if not CAST else (268 if BK else 364)+(i//20)*24
    A.paste(tuple(int(v) for v in c),(x,y_,x+34,y_+22));sw[k]=((x+17)/N,(y_+11)/N)
def strip(f,y): # 금속: 위에서 아래 밝기 띠
    m=np.asarray(Image.open(D+f).convert('RGB'))[:,100:156].mean(1);A.paste(Image.fromarray(np.repeat(m[:,None],60,1).astype(np.uint8)).resize((60,256)),(y,410))
strip('m_steel.png',700);strip('m_gold.png',770)
if BK:
    ar_=np.asarray(Image.open('sl/taw/%s/art.png'%ID).convert('RGB')).astype(np.float32);ST={f:np.asarray(Image.open(D+f).convert('RGB')).astype(np.float32)[:,100:156].mean(1) for f in('m_steel.png','m_gold.png')};ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
    MP={'trim':'trim','cape':'cape_','plume':'plume','wood':'wood','slit':'slit','blue':'cloth_','tabard':'cloth_','cloth':'under','leather':'leather','leather2':'leather2','boot':'boot','sole':'sole','skin':'skin','grip':'grip'}
    def color(m,u,u2,c,n):   # 확대용 셰이더와 같은 계산
        b=m.rstrip('@#');g=c[:,1:2]
        if b=='hand': return bake.tex(np.asarray(Image.open('sl/taw/%s/hand.png'%ID).convert('RGB')).astype(np.float32),u)*np.clip(c[:,1:2],0,1.1)
        if b in('quiver','arrow','bow','braid'): return bake.tex(np.asarray(Image.open('sl/taw/%s/%s.png'%(ID,b)).convert('RGB')).astype(np.float32),u)*g
        if b in('steel','blade','gold') and not m.endswith('@'): q=ST['m_gold.png' if b=='gold' else 'm_steel.png'];base=q[((len(q)-1)*np.clip(.5-.47*(n[:,1]*.8+n[:,2]*.35),.02,.98)).astype(int)]*g
        else: base=np.array(S.get(m) or S.get(MP.get(b,'under')),np.float32)[None]*g
        if m.endswith('@'): t=ss(.4,.6,c[:,:1]);a=bake.tex(ar_,u2)*(1-t)+bake.tex(ar_,u)*t;k_=ss(.25,.75,c[:,2:3]);base=base*(1-k_)+a*k_
        return base
    BD=bake.body(ID,CC.get('body_faces',6900),1530,1020,color);A.paste(Image.fromarray(BD[6]),(3,1026))
    for (x,y,z),im in zip(BC_,BK[1]): A.paste(Image.fromarray(im),(x,y))
A.save(D+'atlas.png')
MAP={'trim':'trim','cape':'cape_','plume':'plume','wood':'wood','slit':'slit','blue':'cloth_','tabard':'cloth_','cloth':'under','leather':'leather','leather2':'leather2','boot':'boot','sole':'sole','skin':'skin','grip':'grip'}
o=dict(v=[],n=[],u=[],c=[],i=[],b=[],w=[]);k=0;rig={}
def put(f,bone=None,own=False):   # own: 좌표는 그 뼈의 무기 자리 기준이지만 뼈 무게는 파일에 적힌 대로
    global k
    for m,q in json.load(open(D+f)).items():
        v=np.array(q['v']).reshape(-1,3);n=np.array(q['n']).reshape(-1,3);u=np.array(q['u']).reshape(-1,2);u2=np.array(q['u2']).reshape(-1,2);c=np.array(q['c']).reshape(-1,3);F=np.array(q['i'],int).reshape(-1,3);b=np.array(q['b']).reshape(-1,4);w=np.array(q['w']).reshape(-1,4)
        if BK and f=='armor.json': continue
        if not len(F): continue   # 빈 조각은 건너뛴다
        L=np.clip(.80+.22*n[:,1:2],.5,1.05);col=np.repeat(c[:,1:2],3,1)*L
        if m=='face':   # 면마다 정면 그림이나 옆 그림 하나만
            fr=c[F,0].mean(1)>.5;idx=F.ravel();un=np.repeat(fr,3);u=np.where(un[:,None],u[idx],u2[idx]);v,n,b,w=v[idx],n[idx],b[idx],w[idx];col=np.ones((len(idx),3))*np.clip(.86+.16*n[:,1:2],.6,1);F=np.arange(len(idx)).reshape(-1,3);u=u*[2172/1330,1]
        if m[:6]=='cloth#': m='cloth'
        if m.endswith('@'):   # 원화를 입힌 조각: 면마다 앞뒤 그림·옆 그림·대표색 가운데 하나
            idx=F.ravel();tt=c[F,0].mean(1);tv=c[F,2].mean(1);fo=(u[F].min((1,2))>=0);so=(u2[F].min((1,2))>=0);un=np.repeat(((tt>.5)&fo)|~so,3);ut=np.repeat(fo|so,3);a_=np.where(un[:,None],u[idx],u2[idx])*[1536/N,1024/N]+[0,1024/N];u=np.where(ut[:,None],a_,np.array(sw.get(m,sw['under'])));v,n,b,w=v[idx],n[idx],b[idx],w[idx];col=np.where(ut[:,None],np.clip(.90+.10*n[:,1:2],.7,1),np.repeat(c[idx,1:2],3,1)[:,:1]*.9)*np.ones((1,3));F=np.arange(len(idx)).reshape(-1,3)
        if m=='brow': u=u*[2172/1330,1]
        if m=='lock': u=np.clip(u,0,1);m='strand'
        if m in R: x,y,W,H=R[m];u=np.clip(u,.004,.996)*[W/N,H/N]+[x/N,y/N]
        elif m in('steel','blade','gold'): u=np.stack([np.full(len(n),(730 if m!='gold' else 800)/N),(410+256*np.clip(.5-.47*(n[:,1]*.8+n[:,2]*.35),.02,.98))/N],1);col=np.repeat(c[:,1:2],3,1)
        elif m.endswith('@'): pass
        else: u=np.tile(sw[MAP[m]],(len(v),1))
        if bone: rig.setdefault(bone,[]).append([k,k+len(v)])
        o['v']+=v.round(5).ravel().tolist();o['n']+=n.round(4).ravel().tolist();o['u']+=u.round(5).ravel().tolist();o['c']+=np.clip(col,0,1.25).round(3).ravel().tolist();o['i']+=(F+k).ravel().tolist();o['b']+=[bone]*(4*len(v)) if bone and not own else b.ravel().tolist();o['w']+=([1,0,0,0]*len(v)) if bone and not own else w.ravel().tolist();k+=len(v)
put('armor.json')
if BK:
    def add_(v,n,u,col,b,w,F,fix=True):
        global k
        d_=(np.cross(v[F[:,1]]-v[F[:,0]],v[F[:,2]]-v[F[:,0]])*n[F].sum(1)).sum(1);bad=(d_>0)&fix;F=np.where(bad[:,None],F[:,::-1],F);bad.any() and print('  뒤집힌 면 세움 %d'%bad.sum())   # 게임 기준 겉면 방향과 점 방향이 어긋난 면은 빛을 못 받아 회색이 된다
        o['v']+=v.round(5).ravel().tolist();o['n']+=n.round(4).ravel().tolist();o['u']+=u.round(5).ravel().tolist();o['c']+=np.clip(col,0,1.25).round(3).ravel().tolist();o['i']+=(F+k).ravel().tolist();o['b']+=b.ravel().tolist();o['w']+=w.ravel().tolist();k+=len(v)
    for kind,v,n,u,b,w,F,ci in BK[0]:
        x,y,z=BC_[ci];L=np.clip(.86+.16*n[:,1:2],.6,1) if kind=='face' else np.clip(.80+.22*n[:,1:2],.5,1.05);add_(v,n,(u*z+[x,y])/N,np.repeat(L,3,1),b,w,F,kind!='face')
    v,n,u,b,w,F,_=BD;add_(v,n,(u*[1530,1020]+[3,1026])/N,np.repeat(np.clip(.90+.12*n[:,1:2],.68,1),3,1),b,w,F)
    v,n,u,b,w,F,ec=BK[2];x,y,W,H=R['eye'];add_(v,n,np.clip(u,.004,.996)*[W/N,H/N]+[x/N,y/N],np.repeat(np.clip(ec[:,1:2],0,1)*.9,3,1),b,w,F)
import os
if os.path.exists(D+'shield.json'): put('shield.json','lowerarm_l')
if os.path.exists(D+'bow.json'): put('bow.json','hand_l',True)
if os.path.exists(D+'sword.json'): put('sword.json','hand_r')
vq=np.array(o['v']).reshape(-1,3);fq=np.array(o['i']).reshape(-1,3);gd=np.ones(len(fq),bool)
for sh in (0,.5,.25,.75):
    wq=np.unique(np.floor(vq/1.6e-4+sh),axis=0,return_inverse=True)[1].ravel()[fq];gd&=(wq[:,0]!=wq[:,1])&(wq[:,1]!=wq[:,2])&(wq[:,0]!=wq[:,2])
o['i']=fq[gd].ravel().tolist()   # 넓이 없는 면은 뺀다
o['rig']=rig;json.dump(o,open(D+'one.json','w'));print('합친 모델',len(o['i'])//3,'면',k,'점, 그림 1장')
