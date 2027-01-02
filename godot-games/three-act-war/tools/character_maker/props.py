# 소품 제작기: 원화에서 잘라 낸 물건 하나 → 입체 GLB. 무기·방패·장신구·투구·머리 모두
# python3 maker/props.py maker/props/<이름>.json
# kind: "flat"(칼·도끼·장신구처럼 납작한 것: 윤곽을 부풀린다) / "hull"(투구·머리·병처럼 둥근 것: 정면과 옆 윤곽을 함께 깎는다)
import json,sys,os,numpy as np,cv2,trimesh
from scipy.ndimage import distance_transform_edt as edt,gaussian_filter,gaussian_filter1d
from skimage.measure import marching_cubes
import fast_simplification as fs
RC=json.load(open(sys.argv[1]));im=cv2.cvtColor(cv2.imread(RC['art']),cv2.COLOR_BGR2RGB);os.makedirs('props_out',exist_ok=True)
def crop(b):
    x0,y0,x1,y1=b;a=im[y0:y1,x0:x1];c=np.concatenate([a[:3].reshape(-1,3),a[-3:].reshape(-1,3),a[:,:3].reshape(-1,3),a[:,-3:].reshape(-1,3)]);bg=np.median(c,0);d=np.abs(a.astype(float)-bg).sum(2)
    m=(d>RC.get('cut',46)).astype(np.uint8);m=cv2.morphologyEx(m,cv2.MORPH_CLOSE,np.ones((3,3)));n,l,st,_=cv2.connectedComponentsWithStats(m);k=1+np.argmax(st[1:,4]);m=l==k
    if RC.get('fill',True): q=cv2.copyMakeBorder(m.astype(np.uint8),1,1,1,1,cv2.BORDER_CONSTANT);h=q.copy();cv2.floodFill(h,None,(0,0),1);m=m|(h[1:-1,1:-1]==0)
    i=edt(~(cv2.erode(m.astype(np.uint8),np.ones((5,5)))>0),return_distances=False,return_indices=True);return a[i[0],i[1]],m
def up(t,k=4): 
    u=cv2.resize(t,None,fx=k,fy=k,interpolation=cv2.INTER_CUBIC);return np.clip(u.astype(float)*1.6-cv2.GaussianBlur(u,(0,0),3)*.6,0,255).astype(np.uint8)
def save(V,F,UV,tex,name):
    from PIL import Image
    m=trimesh.Trimesh(V,F,process=False,visual=trimesh.visual.TextureVisuals(uv=UV,material=trimesh.visual.material.PBRMaterial(baseColorTexture=Image.fromarray(tex),roughnessFactor=.8,metallicFactor=0.,doubleSided=True)));m.export('props_out/%s.glb'%name);print(name,len(F),'면')
def simp(V,F,n): return (V,F) if len(F)<=n else fs.simplify(V.astype(np.float32),F.astype(np.int32),target_count=n)
f,m=crop(RC['front']);H,W=m.shape;rot=RC.get('rotate',0)   # 90 = 누운 그림을 세운다
if rot: f=np.rot90(f,rot//90);m=np.rot90(m,rot//90);H,W=m.shape
L=RC['length'];sc=L/np.where(m.any(1))[0].ptp() if hasattr(np.ndarray,'ptp') else L/np.ptp(np.where(m.any(1))[0])
side=None
if RC.get('side'):
    s,sm=crop(RC['side'])
    if rot: s=np.rot90(s,rot//90);sm=np.rot90(sm,rot//90)
    ra,rb=np.where(m.any(1))[0][[0,-1]];qa,qb=np.where(sm.any(1))[0][[0,-1]];yy=np.linspace(qa,qb,rb-ra+1)   # 두 그림의 높이를 맞춘다
    side=(s,sm,lambda r:qa+(np.asarray(r)-ra)*(qb-qa)/max(1,rb-ra))
for lod,n in (('',RC.get('faces',2400)),('_lite',RC.get('faces_lite',420))):
    if RC['kind']=='flat':
        st=max(1,int(np.ceil(max(H,W)/300)));pad=4;M=np.pad(m[::st,::st],pad);g=gaussian_filter(M.astype(float),.8);di=edt(M);do=edt(~M);T=np.full(M.shape[0],RC.get('thick',.10)*L/2/sc/st)
        if side is not None:
            w=np.array([side[1][int(np.clip(round(float(side[2](r*st))),0,side[1].shape[0]-1))].sum()/2 for r in range(M.shape[0]-2*pad)]);w=gaussian_filter1d(np.where(w>0,w,np.nan_to_num(w)),1.2);T=np.pad(np.maximum(w/st,1.2),pad,mode='edge')
        row=gaussian_filter1d(np.array([max(di[max(0,i-2):i+3].max(),1.) for i in range(M.shape[0])]),2)
        bev=RC.get('bevel',.55);u=np.clip(di/(row[:,None]*bev+1e-6),0,1);h=T[:,None]*((u if RC.get('edge','sharp')=='sharp' else np.sqrt(1-(1-u)**2))*.999);h=gaussian_filter(h,.7);h=np.where(M,np.maximum(h,.25),-do);D=int(np.ceil(T.max()))+3;z=np.arange(-D,D+1)
        V,F,_,_=marching_cubes(h[:,:,None]-np.abs(z)[None,None,:],0.);V[:,2]-=D;V[:,:2]-=pad;V[:,:2]*=st;V[:,2]*=st;V,F=simp(V,F,n)
        uv=np.stack([(V[:,1]+.5)/W,1-(V[:,0]+.5)/H],1);P=np.stack([(V[:,1]-W/2)*sc,(H/2-V[:,0])*sc,V[:,2]*sc],1);F=np.asarray(F)[:,::-1];save(P,F,uv,up(np.ascontiguousarray(f)),RC['id']+lod)
    else:
        views=[f,side[0]];bm=None
        if RC.get('back'): b,bm=crop(RC['back']);views.append(b)
        hh=max(v.shape[0] for v in views);wd=[v.shape[1] for v in views];tex=np.zeros((hh,sum(wd),3),np.uint8);off=np.cumsum([0]+wd)
        for v,o in zip(views,off): tex[:v.shape[0],o:o+v.shape[1]]=v
        ra,rb=np.where(m.any(1))[0][[0,-1]];nr,na=(56,48) if not lod else (16,16);R=np.linspace(ra+.5,rb-.5,nr);sgn=RC.get('side_faces',1)
        def iv(M,r): x=np.where(M[int(np.clip(round(float(r)),0,M.shape[0]-1))])[0];return (x[0],x[-1]) if len(x) else (M.shape[1]/2,M.shape[1]/2)
        A=np.array([iv(m,r) for r in R],float);Bq=np.array([iv(side[1],side[2](r)) for r in R],float);A=gaussian_filter1d(A,1.0 if not lod else .4,axis=0,mode='nearest');Bq=gaussian_filter1d(Bq,1.0 if not lod else .4,axis=0,mode='nearest')
        cx=(A[:,0]+A[:,1])/2;a=(A[:,1]-A[:,0])/2;cy=(Bq[:,0]+Bq[:,1])/2;b_=(Bq[:,1]-Bq[:,0])/2;mx=np.median(cx);my=np.median(cy);th=np.linspace(0,2*np.pi,na,endpoint=False);e=RC.get('square',.85);c,s_=np.cos(th),np.sin(th);c=np.sign(c)*np.abs(c)**e;s_=np.sign(s_)*np.abs(s_)**e
        X=cx[:,None]+a[:,None]*s_;Y=cy[:,None]+b_[:,None]*c   # Y: 옆 그림 가로 = 앞뒤
        V=np.stack([(X-mx)*sc,np.repeat((H/2-R)[:,None],na,1)*sc,(Y-my)*sc*sgn],-1);tri=[]
        for i in range(nr-1):
            for j in range(na): k=(j+1)%na;tri+=[[(i,j),(i,k),(i+1,k)],[(i,j),(i+1,k),(i+1,j)]]
        tri=np.array(tri);P=V[tri[...,0],tri[...,1]];N=np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]);ce=P.mean(1);bad=(N*(ce*[1,0,1])).sum(1)<0;tri[bad]=tri[bad][:,::-1];P=V[tri[...,0],tri[...,1]];N[bad]*=-1;N/=np.linalg.norm(N,axis=1)[:,None]+1e-9
        x,y,r=X[tri[...,0],tri[...,1]],Y[tri[...,0],tri[...,1]],R[tri[...,0]];k=np.where(np.abs(N[:,0])>.72,1,np.where(N[:,2]>0,0,2 if bm is not None else 1))
        u=np.where(k[:,None]==0,x+off[0],np.where(k[:,None]==1,y+off[1],(W-1-x) + (off[2] if bm is not None else 0)));vv=np.where(k[:,None]==1,side[2](r),r);uv=np.stack([(u+.5)/tex.shape[1],1-(vv+.5)/hh],-1)
        save(P.reshape(-1,3),np.arange(len(P)*3).reshape(-1,3),uv.reshape(-1,2),up(tex,3),RC['id']+lod)
