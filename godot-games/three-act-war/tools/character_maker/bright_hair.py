# 밝은 머리(금발·은발)를 제작기가 알아보게 얼굴 원화의 머리카락만 어둡게 칠한다. python3 bright_hair.py 원화.png 나갈.png [배율=.42]
# 다 만든 뒤 HAIRLIGHT=<같은 배율> 로 head_swap.py 를 부르면 원래 색으로 돌아온다
import sys,cv2,numpy as np
def run(a,b,k=.42):
    im=cv2.imread(a);h=cv2.cvtColor(im,cv2.COLOR_BGR2HSV).astype(float);bg=np.median(im[:60,:60].reshape(-1,3),0);fg=np.abs(im.astype(float)-bg).sum(2)>40
    c=cv2.GaussianBlur(im,(0,0),2.);hb=cv2.cvtColor(c,cv2.COLOR_BGR2HSV).astype(float);m=fg&(hb[...,0]>=13.2)&(hb[...,0]<32)&(hb[...,1]>55)
    m=cv2.morphologyEx(m.astype(np.uint8),cv2.MORPH_OPEN,np.ones((3,3)));n,l,st,_=cv2.connectedComponentsWithStats(m);m=np.isin(l,[i for i in range(1,n) if st[i,4]>900]).astype(np.uint8);m=cv2.morphologyEx(m,cv2.MORPH_CLOSE,np.ones((7,7)))&fg.astype(np.uint8)
    w=cv2.GaussianBlur(m.astype(np.float32),(0,0),1.)[...,None];cv2.imwrite(b,np.clip(im*(1-w*(1-k)),0,255).astype(np.uint8));print('머리카락 %.0f%%'%(100*m.sum()/fg.sum()))
if __name__=='__main__': run(sys.argv[1],sys.argv[2],float(sys.argv[3]) if len(sys.argv)>3 else .42)
