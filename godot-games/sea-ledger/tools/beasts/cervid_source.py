"""Detached two-projection antler visual hull, from committed source panels.
No old model geometry or antler shape: depth between silhouettes is inferred.
"""
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
from skimage.measure import marching_cubes
import fast_simplification as fs

def hull(reference,profile,rest):
    im=np.asarray(Image.open(reference).convert('RGB'),float)
    h,w=im.shape[:2]
    if h!=w or h%2:raise ValueError("exact square source required")
    side=im[:h//2]; front=im[h//2:,:w//2]
    def mask(panel,poly,exclusions=()):
        ph,pw=panel.shape[:2]
        img=Image.new('1',(pw,ph)); draw=ImageDraw.Draw(img)
        draw.polygon([(float(x)*pw,float(y)*ph) for x,y in poly],fill=1)
        for p in exclusions:draw.polygon([(float(x)*pw,float(y)*ph) for x,y in p],fill=0)
        bg=np.median(np.concatenate([panel[:14].reshape(-1,3),panel[:,:12].reshape(-1,3),panel[:,-12:].reshape(-1,3)]),0)
        fg=(np.max(np.abs(panel-bg),axis=2)>30)|(np.ptp(panel,axis=2)>28)
        return fg&np.asarray(img).astype(bool)
    sm=mask(side,profile['side_polygon'],profile.get('side_exclusions',[]))
    sy,sx=np.where(sm)
    if len(sx)<500:raise ValueError("antler side shape unavailable")
    step=profile.get('voxel_px',5)*w/2048
    front_floor=profile['front_floor']*front.shape[0];front_crown=profile['front_crown']*front.shape[0]
    side_floor=profile['side_floor']*side.shape[0];side_crown=profile['side_crown']*side.shape[0]
    ratio=(side_floor-side_crown)/(front_floor-front_crown)
    center=profile['front_center']*front.shape[1]
    if not .65<ratio<1.5:raise ValueError("source projection scale mismatch")
    bounds=np.arange(sy.min()-2*step,sy.max()+3*step,step)
    forward=np.arange(sx.min()-2*step,sx.max()+3*step,step)
    out=[]
    for polygon in profile['front_polygons']:
        fm=mask(front,polygon);fy,fx=np.where(fm)
        if len(fx)<500:raise ValueError("antler front shape missing")
        across=np.arange((fx.min()-center)*ratio-2*step,(fx.max()-center)*ratio+3*step,step)
        xx,yy,zz=np.meshgrid(across,bounds,forward,indexing='ij')
        fyy=(yy-side_crown)/ratio+front_crown;fxx=xx/ratio+center
        sv=nd.map_coordinates(sm.astype(float),[yy,zz],order=1,mode='constant')>.45
        fv=nd.map_coordinates(fm.astype(float),[fyy,fxx],order=1,mode='constant')>.45
        volume=sv&fv
        labels,count=nd.label(volume);size=nd.sum(volume,labels,np.arange(1,count+1))
        if not count or max(size)<.88*max(1,volume.sum()):raise ValueError("disconnected observed antler hull")
        volume=labels==1+np.argmax(size)
        field=nd.gaussian_filter(volume.astype(float),.55)
        v,t,_,_=marching_cubes(field,.42,allow_degenerate=False)
        v[:,0]=across[0]+v[:,0]*step;v[:,1]=bounds[0]+v[:,1]*step;v[:,2]=forward[0]+v[:,2]*step
        # Source-aligned coordinates in existing beast rest frame; inferred depth only.
        unit=rest['m']*1000/w;x0=(rest['chest'][0]+rest['pelvis'][0])/2* w/1000;g=rest['g']*side.shape[0]/500
        pos=np.stack([v[:,0]*unit,(g-v[:,1])*unit,(x0-v[:,2])*unit],1)
        if len(t)>profile['triangle_budget_per_antler']:
            pos,t=fs.simplify(pos.astype('f4'),t.astype('u4'),target_count=profile['triangle_budget_per_antler'])
        pos=pos.astype(float);t=t.astype(int)
        # Inferred mesh must itself be closed, no generic topology waiver.
        edges=np.sort(np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]),axis=1)
        _,cnt=np.unique(edges,axis=0,return_counts=True)
        if np.any(cnt!=2):raise ValueError("source antler hull not closed")
        v0,v1,v2=pos[t].transpose(1,0,2)
        if np.sum(np.einsum('ij,ij->i',v0,np.cross(v1,v2)))<0:t=t[:,::-1]
        a,b,c=pos[t].transpose(1,0,2);face=np.cross(b-a,c-a);normals=np.zeros_like(pos)
        for i in range(3):np.add.at(normals,t[:,i],face)
        ln=np.linalg.norm(normals,axis=1,keepdims=True)
        if np.any(ln<1e-12):raise ValueError("invalid antler normals")
        normals/=ln
        # Vertex tint comes from exact front source, not old asset or invented pattern.
        u=np.clip(pos[:,0]/unit/ratio+center,0,front.shape[1]-1)
        y=np.clip((g-pos[:,1]/unit-side_crown)/ratio+front_crown,0,front.shape[0]-1)
        rgb=np.stack([nd.map_coordinates(front[:,:,i]/255,[y,u],order=1) for i in range(3)],1)
        rgb=np.where(rgb<=.04045,rgb/12.92,((rgb+.055)/1.055)**2.4)
        out.append((pos,t,normals,rgb))
    return out

def seat_root(pos,tri,normals,sdf,max_adjust=.05,blend_radius=.15):
    """Only hidden base seating inferred. Source palm/tine vertices untouched.
    Closed mesh connectivity unchanged; move nearest base surface toward skull.
    """
    before=np.asarray(sdf(pos),float)
    candidate=np.where(pos[:,1]<=np.min(pos[:,1])+.10)[0]
    if not len(candidate):raise ValueError("antler root band missing")
    i=candidate[np.argmin(before[candidate])]; gap=float(before[i])
    if gap<=-.004:return pos,normals,{"before_m":gap,"after_m":gap,"max_adjust_m":0.0}
    if gap+.006>max_adjust:raise ValueError("source antler root gap exceeds bound")
    p=pos[i]; eps=.001
    grad=np.array([float(sdf((p+d*eps)[None])[0]-sdf((p-d*eps)[None])[0]) for d in np.eye(3)])
    mag=np.linalg.norm(grad)
    if not np.isfinite(mag) or mag<1e-9:raise ValueError("invalid antler root contact gradient")
    delta=-(gap+.006)*grad/mag
    w=np.clip(1-np.linalg.norm(pos-p,axis=1)/blend_radius,0,1)
    w=w*w*(3-2*w)
    new=pos+w[:,None]*delta
    final=float(np.min(sdf(new[candidate])))
    if final>=0 or not np.isfinite(final):raise ValueError("source antler root did not contact body")
    a,b,c=new[tri].transpose(1,0,2);face=np.cross(b-a,c-a)
    if np.any(np.linalg.norm(face,axis=1)<1e-10):raise ValueError("antler seating creates degenerate face")
    norms=np.zeros_like(new)
    for k in range(3):np.add.at(norms,tri[:,k],face)
    ln=np.linalg.norm(norms,axis=1,keepdims=True)
    if np.any(ln<1e-12):raise ValueError("invalid seated antler normals")
    return new,norms/ln,{"before_m":gap,"after_m":final,"max_adjust_m":float(np.linalg.norm(delta)),"moved_vertices":int(np.sum(w>0)),"total_vertices":len(pos)}
