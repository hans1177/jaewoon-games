# 원화에서 재질별 색을 스스로 뽑는다(강철·금·천·살·가죽)
import numpy as np,cv2
def run(RC,OUT):
    im=cv2.cvtColor(cv2.imread(RC['art']['body']),cv2.COLOR_BGR2RGB);x0,y0,x1,y1=RC['art'].get('front_box',[110,10,560,640]);a=im[y0:y1,x0:x1].astype(float)
    bg=np.median(a[:,:6].reshape(-1,3),0);fg=np.abs(a-bg).sum(2)>60;fg=cv2.erode(fg.astype(np.uint8),np.ones((3,3)))>0
    hsv=cv2.cvtColor(a.astype(np.uint8),cv2.COLOR_RGB2HSV).astype(float);H,S,V=hsv[...,0]*2,hsv[...,1]/255,hsv[...,2]/255
    M={'gold':(H>28)&(H<52)&(S>.55)&(V>.25),'steel':(S<.24)&(V>.20)&((H>245)|(S<.09)),'cloth':(H>215)&(H<252)&(S>.48)&(V>.28),'under':(H>225)&(H<290)&(S>.22)&(S<.45)&(V<.36)&(V>.12),'skin':(H>12)&(H<30)&(S>.38)&(S<.68)&(V>.70),'leather':(H<26)&(S>.30)&(V>.15)&(V<.52)}
    P={};lum=a@[.3,.59,.11]
    for k,m in M.items():
        m=m&fg;n=int(m.sum());D={'gold':(198,134,46),'steel':(128,118,132),'cloth':(56,64,136),'under':(66,58,84),'skin':(222,146,104),'leather':(104,66,52)}[k]
        px=a[m] if n>150 else np.tile(np.array(D,float),(200,1))*np.linspace(.5,1.4,200)[:,None];o=px[np.argsort(px@[.3,.59,.11])];c=lambda q:np.clip(o[int(len(o)*max(q-.04,0)):max(int(len(o)*min(q+.04,1)),int(len(o)*max(q-.04,0))+1)].mean(0),0,255).round().astype(int).tolist()
        P[k]=c(.55);P[k+'_n']=n
        if k in('gold','steel'): P[k+'_ramp']=[c(q) for q in (.06,.26,.55,.80,.95)];P[k+'_hi']=np.clip(np.array(c(.99))*1.08+8,0,255).astype(int).tolist()
    P.update({'cape':P['cloth'],'plume':P['cloth'],'wood':[96,66,46],'hair':[255,255,255]});P.update(RC.get('palette') or {})
    return P
