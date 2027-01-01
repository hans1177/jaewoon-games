# 소품 제작기의 알맹이: 정면·옆·뒤가 나란한 원화 한 장 → (점, 면, 그림 좌표, 그림)
import numpy as np,cv2
from scipy.ndimage import distance_transform_edt as edt,gaussian_filter,gaussian_filter1d
from skimage.measure import marching_cubes
import fast_simplification as fs, sheets
def fig(im,F,B):
    x0,y0,x1,y1,m=F;p=3;x0,y0,x1,y1=max(x0-p,0),max(y0-p,0),x1+p,y1+p;m=m[y0:y1,x0:x1];a=im[y0:y1,x0:x1];i=edt(~(cv2.erode(m.astype(np.uint8),np.ones((3,3)))>0),return_distances=False,return_indices=True);return a[i[0],i[1]],m
def up(t,k=3):
    u=cv2.resize(t,None,fx=k,fy=k,interpolation=cv2.INTER_CUBIC);return np.clip(u.astype(float)*1.5-cv2.GaussianBlur(u,(0,0),2.5)*.5,0,255).astype(np.uint8)
def sheet(path,length,faces,c={}):
    im=cv2.cvtColor(cv2.imread(path),cv2.COLOR_BGR2RGB);F,B=sheets.split(im,3,c.get('cut',26),True);f,m=fig(im,F[0],B);s,sm=fig(im,F[1],B);H,W=m.shape;sc=length/H;st=max(1,H/c.get('res',420));h2,w2=int(H/st),max(8,int(W/st))
    mf=cv2.GaussianBlur(m.astype(np.float32),(0,0),c.get('smooth',2.2));M=cv2.resize(mf,(w2,h2),interpolation=cv2.INTER_AREA)>.5;pad=3;M=np.pad(M,pad);di=edt(M);do=edt(~M);SD=gaussian_filter(di-do,c.get('edge',2.0));M=SD>0;di=np.maximum(SD,0)+0.;rows=np.linspace(0,sm.shape[0]-1,h2).round().astype(int);t=np.array([sm[r].sum() for r in rows],float)/2/st*c.get('thick',1.);t=np.pad(np.maximum(gaussian_filter1d(t,.8),.7),pad,mode='edge')
    row=gaussian_filter1d(np.array([max(di[max(0,i-1):i+2].max(),1.) for i in range(M.shape[0])]),1.2);u=np.clip(di/(row[:,None]*c.get('bevel',.7)),0,1);rd=np.linspace(0,1,M.shape[0])[:,None]>c.get('round_from',.62);h=t[:,None]*np.where(rd,np.sqrt(1-(1-u)**2),u**.85);h=np.where(M,np.maximum(gaussian_filter(h,.5)*np.clip(SD/1.5,0,1),np.minimum(SD,.6)),SD);D=int(np.ceil(t.max()))+3;z=np.arange(-D,D+1)
    V,T,_,_=marching_cubes(h[:,:,None]-np.abs(z)[None,None],0.);V[:,2]-=D;V[:,:2]-=pad;V*=st
    if len(T)>faces: V,T=fs.simplify(V.astype(np.float32),T.astype(np.int32),target_count=faces)
    uv=np.stack([(V[:,1]+.5)/W,1-(V[:,0]+.5)/H],1);return np.stack([(V[:,1]-W/2)*sc,(H/2-V[:,0])*sc,V[:,2]*sc],1),np.asarray(T)[:,::-1],uv,up(np.ascontiguousarray(f))
