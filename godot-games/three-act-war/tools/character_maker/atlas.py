# 가벼운 모델을 그림 한 장, 덩어리 하나로 합친다 → <id>_lite/one.json + atlas.png (병사 1명 = 그리기 1번)
import json,sys,numpy as np
from PIL import Image
ID=sys.argv[1];D='sl/taw/%s_lite/'%ID;info=json.load(open(D+'info.json'));P=info['pal'];import os;CAST=os.path.exists(D+'art.png') and 'cast' in info;N=2048 if CAST else 1024;A=Image.new('RGBA',(N,N),(128,128,128,255));CC=info.get('cast',{})
R={'face':(0,0,640,350),'hair':(640,0,384,230),'cuirass':(0,350,300,364),'sh_front':(300,350,250,369),'sh_back':(550,350,140,207),'strand':(640,230,120,120),'eye':(760,230,76,38),'sword':(0,724,112,298),'brow':(840,230,180,98),'flag':(120,724,200,156),'hand':(330,724,300,176)}
if CAST: R['hair']=(1060,460,960,520);R['face']=(1060,0,640,350);R['hand']=(1710,0,330,194)
CR={'face':(0,0,2660,1648),'brow':(0,0,1330,824)}
for k,(x,y,w,h) in R.items():
    try: im=Image.open(D+k+'.png').convert('RGBA')
    except FileNotFoundError: continue
    if k in CR: im=im.crop(CR[k])
    if k!='hair': im.putalpha(255)
    A.paste(im.resize((w,h),Image.LANCZOS),(x,y))
S={'cloth_':P['cloth'],'under':P['under'],'leather':P['leather'],'leather2':[int(c*.72) for c in P['leather']],'boot':[int(c*1.12) for c in P['leather']],'cape_':P['cape'],'plume':P['plume'],'wood':P['wood'],'slit':[14,14,20],'sole':[int(c*.7) for c in P['leather']],'skin':P['skin'],'grip':[int(c*.85) for c in P['cloth']]}
sw={}
S.update({m+'@':c for m,c in CC.items()})
if CAST: A.paste(Image.open(D+'art.png').convert('RGBA').resize((1536,1024),Image.LANCZOS),(0,1024))
for i,(k,c) in enumerate(S.items()): x=(700+(i%8)*36) if not CAST else 1100+(i%20)*40;y_=(360+(i//8)*24) if not CAST else 364+(i//20)*24;A.paste(tuple(int(v) for v in c),(x,y_,x+34,y_+22));sw[k]=((x+17)/N,(y_+11)/N)
def strip(f,y): # 금속: 위에서 아래 밝기 띠
    m=np.asarray(Image.open(D+f).convert('RGB'))[:,100:156].mean(1);A.paste(Image.fromarray(np.repeat(m[:,None],60,1).astype(np.uint8)).resize((60,256)),(y,410))
strip('m_steel.png',700);strip('m_gold.png',770)
A.save(D+'atlas.png')
MAP={'cape':'cape_','plume':'plume','wood':'wood','slit':'slit','blue':'cloth_','tabard':'cloth_','cloth':'under','leather':'leather','leather2':'leather2','boot':'boot','sole':'sole','skin':'skin','grip':'grip'}
o=dict(v=[],n=[],u=[],c=[],i=[],b=[],w=[]);k=0;rig={}
def put(f,bone=None):
    global k
    for m,q in json.load(open(D+f)).items():
        v=np.array(q['v']).reshape(-1,3);n=np.array(q['n']).reshape(-1,3);u=np.array(q['u']).reshape(-1,2);u2=np.array(q['u2']).reshape(-1,2);c=np.array(q['c']).reshape(-1,3);F=np.array(q['i']).reshape(-1,3);b=np.array(q['b']).reshape(-1,4);w=np.array(q['w']).reshape(-1,4)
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
        o['v']+=v.round(5).ravel().tolist();o['n']+=n.round(4).ravel().tolist();o['u']+=u.round(5).ravel().tolist();o['c']+=np.clip(col,0,1.25).round(3).ravel().tolist();o['i']+=(F+k).ravel().tolist();o['b']+=[bone]*(4*len(v)) if bone else b.ravel().tolist();o['w']+=([1,0,0,0]*len(v)) if bone else w.ravel().tolist();k+=len(v)
put('armor.json')
import os
if os.path.exists(D+'shield.json'): put('shield.json','lowerarm_l')
if os.path.exists(D+'sword.json'): put('sword.json','hand_r')
o['rig']=rig;json.dump(o,open(D+'one.json','w'));print('합친 모델',len(o['i'])//3,'면',k,'점, 그림 1장')
