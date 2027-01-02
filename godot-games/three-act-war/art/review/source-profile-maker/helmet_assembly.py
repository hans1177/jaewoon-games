"""Source-calibrated smooth modular helmet lofts (review only).

Use measured section/rim/edge coordinates. Closed curved plates are generated
as separate pieces, never a visual hull voxel mesh. Concealed inner geometry
is an explicit source-calibrated thickness/depth estimate, not observed.
"""
import math
import numpy as np
from PIL import Image,ImageDraw
from scipy.interpolate import PchipInterpolator

def interp(x,y,q):return PchipInterpolator(x,y,axis=0)(q)
def unit(v):return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-12)

def periodic(keys,q):
    a=np.asarray(keys,float);t=np.mod(q,360)
    return interp(a[:,0],a[:,1],t)

def normals_patch(P, radial=True):
    n=unit(np.cross(np.gradient(P,axis=1),np.gradient(P,axis=0)))
    if radial:
        target=P.copy();target[:,:,2]=0
    else:target=np.zeros_like(P);target[:,:,2]=1
    if np.sum(n*target)<0:n=-n
    return n

def solid_patch(outer,thickness):
    """Closed, curved plate with consistently outward-facing front/inner/rim."""
    nr,nc=outer.shape[:2];n=normals_patch(outer)
    inner=outer-n*thickness
    pos=np.concatenate([outer.reshape(-1,3),inner.reshape(-1,3)])
    normal=np.concatenate([n.reshape(-1,3),-n.reshape(-1,3)])
    f=[];count=nr*nc
    # choose triangle orientation from actual surface normal
    a,b,c=outer[0,0],outer[0,1],outer[1,1]
    flip=np.dot(np.cross(b-a,c-a),n[0,0])<0
    def surface_quad(a,b,c,d,back=False):
        t=[(a,b,c),(a,c,d)]
        if flip!=back:t=[(a,c,b) for a,b,c in t]
        f.extend(t)
    for i in range(nr-1):
        for j in range(nc-1):
            a=i*nc+j;b=a+1;c=b+nc;d=a+nc
            surface_quad(a,b,c,d);surface_quad(a+count,b+count,c+count,d+count,True)
    boundary=list(range(nc))+[i*nc+nc-1 for i in range(1,nr)]+[(nr-1)*nc+j for j in range(nc-2,-1,-1)]+[i*nc for i in range(nr-2,0,-1)]
    if flip:boundary=boundary[::-1]
    for a,b in zip(boundary,boundary[1:]+boundary[:1]):
        # Rim shares physical perimeter edges with outer and inner layers.
        f.extend([(b,a,a+count),(b,a+count,b+count)])
    return pos,np.asarray(f,np.uint32),normal

def dome(p,nr,nc):
    """Smooth ring sections. Rim height varies by angle; crown is rounded,
    separate thin inner shell closes at the rim, no voxel grid or flat lid."""
    t=np.linspace(.04,1,nr);angles=np.arange(nc)*2*np.pi/nc;deg=angles*180/np.pi
    controls=np.asarray(p['dome_sections'],float)
    row=interp(controls[:,0],controls[:,1:],t)
    rim=periodic(p['dome_rim_px'],deg)
    P=np.empty((nr,nc,3),float)
    P[:,:,0]=row[:,0,None]*np.cos(angles)
    dy=np.where(np.sin(angles)>=0,row[:,2,None],row[:,1,None])
    P[:,:,1]=dy*np.sin(angles)
    P[:,:,2]=p['floor_px']-p['top_row_px']-(rim-p['top_row_px'])*t[:,None]
    # Top apex from measured source center. Duplicate-free periodic ring normals.
    dpdt=np.gradient(P,axis=0);dpda=np.roll(P,-1,axis=1)-np.roll(P,1,axis=1)
    n=unit(np.cross(dpda,dpdt));rad=np.stack([P[:,:,0],P[:,:,1],P[:,:,2]-(p['floor_px']-100)],axis=-1)
    if (n*rad).sum()<0:n=-n
    thickness=p['shell_thickness_px'];inner=P-n*thickness
    v=np.concatenate([P.reshape(-1,3),inner.reshape(-1,3)]);N=np.concatenate([n.reshape(-1,3),-n.reshape(-1,3)])
    count=nr*nc;top=len(v);v=np.vstack([v,[0,0,p['floor_px']-p['top_row_px']],[0,0,p['floor_px']-p['top_row_px']-thickness]])
    N=np.vstack([N,[0,0,1],[0,0,-1]])
    f=[]
    for i in range(nr-1):
        for j in range(nc):
            k=(j+1)%nc;a=i*nc+j;b=i*nc+k;c=(i+1)*nc+k;d=(i+1)*nc+j
            f.extend([(a,c,b),(a,d,c),(a+count,b+count,c+count),(a+count,c+count,d+count)])
    for j in range(nc):
        k=(j+1)%nc;a=(nr-1)*nc+j;b=(nr-1)*nc+k
        f.extend([(top,j,k),(top+1,k+count,j+count),(a,b,b+count),(a,b+count,a+count)])
    return v,np.asarray(f,np.uint32),N

def skirt(p,nr,nc):
    # Rear-facing arch: lower row shape measured from rear source plus profile.
    theta=np.linspace(-5,185,nc)*np.pi/180;deg=theta*180/np.pi
    t=np.linspace(0,1,nr);rim=periodic(p['dome_rim_px'],deg)
    low=np.asarray(p['skirt_lower_px'],float)
    lower=interp(low[:,0],low[:,1],np.clip(deg,low[0,0],low[-1,0]))
    # Escaped neck guard flares smoothly outward, measured width/depth edges.
    smooth=t*t*(3-2*t)
    radx=p['dome_sections'][-1][1]+2+(p['skirt_flare_x_px']-2)*smooth
    rady=p['dome_sections'][-1][3]+1+(p['skirt_flare_rear_px']-1)*smooth
    P=np.stack([radx[:,None]*np.cos(theta),rady[:,None]*np.sin(theta),
                p['floor_px']-(rim[None,:]+(lower-rim)[None,:]*t[:,None])],axis=-1)
    return solid_patch(P,p['shell_thickness_px'])

def cheek(p,nr,nc,sign):
    # Each row contains the observed front edge, curved outer plate, rear edge
    # in calibrated relative front/side pixels; hidden rear edge is documented.
    rows=np.asarray(p['cheek_rows'],float);y=np.linspace(rows[0,0],rows[-1,0],nr)
    q=interp(rows[:,0],rows[:,1:],y).reshape(nr,3,2)
    u=np.linspace(0,1,nc);xy=np.stack([interp([0,.5,1],r,u) for r in q])
    P=np.stack([xy[:,:,0]*sign,xy[:,:,1],np.broadcast_to((p['floor_px']-y)[:,None],(nr,nc))],axis=-1)
    return solid_patch(P,p['cheek_thickness_px'])

def visor(p,nr,nc):
    theta=np.linspace(178,362,nc)*np.pi/180;deg=theta*180/np.pi
    rim=periodic(p['dome_rim_px'],deg)
    t=np.linspace(0,1,nr);width=p['visor_width_px']
    # Thin separate band follows front rim; raised profile keeps curved metal.
    offset=(1.2+1.5*np.sin(np.pi*t))[:,None]
    radx=p['dome_sections'][-1][1]+offset
    rady=np.where(np.sin(theta)>=0,p['dome_sections'][-1][3],p['dome_sections'][-1][2])+offset
    P=np.stack([radx*np.cos(theta),rady*np.sin(theta),
                p['floor_px']-(rim[None,:]-width+width*t[:,None])],axis=-1)
    return solid_patch(P,p['visor_thickness_px'])

def crest(p,nr,nc):
    # Sagittal ridge directly measured from side-view arc, width from front
    # central raised strip. Diamond-ring cross-section smoothed along path.
    q=np.asarray(p['crest_path'],float);t=np.linspace(q[0,0],q[-1,0],nr)
    line=interp(q[:,0],q[:,1:],t)
    side_depth=p['view_centers_px'][1]-t
    rows=[]
    for i in range(nr):
        y,w,_=line[i];z=p['floor_px']-y
        # z surface rises a narrow central ridge; below side arc is hidden.
        d=side_depth[i];controls=np.asarray(p['dome_sections'],float)
        radii=controls[:,3 if d>=0 else 2]
        supported_d=np.clip(d,-controls[-1,2]+1,controls[-1,3]-1)
        tt=float(interp(radii,controls[:,0],abs(supported_d)))
        rim=periodic(p['dome_rim_px'],np.asarray(90 if d>=0 else 270))
        shell_z=p['floor_px']-p['top_row_px']-(rim-p['top_row_px'])*tt
        # Preserve exterior measured ridge, seat concealed lower section.
        bottom=min(z-p['crest_depth_px'],shell_z-1.8)
        rows.append([[-w,d,z-3],[0,d,z+1],[w,d,z-3],[0,supported_d,bottom]])
    v=np.asarray(rows).reshape(-1,3);f=[]
    for i in range(nr-1):
        for j in range(4):
            a=i*4+j;b=i*4+(j+1)%4;c=b+4;d=a+4;f.extend([(a,b,c),(a,c,d)])
    f.extend([(0,2,1),(0,3,2),((nr-1)*4,(nr-1)*4+1,(nr-1)*4+2),((nr-1)*4,(nr-1)*4+2,(nr-1)*4+3)])
    return v,np.asarray(f,np.uint32),None

def orient_and_normals(v,f,n):
    # Correct winding by signed volume for each independently closed part.
    a=v[f];volume=float(np.einsum('ij,ij->i',a[:,0],np.cross(a[:,1],a[:,2])).sum()/6)
    if volume<0:f=f[:,[0,2,1]]
    # Area-weighted normals, except continuous patch authored normals retained.
    if n is None:
        a=v[f];face=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]);n=np.zeros_like(v)
        for k in range(3):np.add.at(n,f[:,k],face)
        n=unit(n)
    a=v[f];fn=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0])
    if (fn*n[f[:,0]]).sum()<0:n=-n
    n=unit(n)
    edges=np.sort(np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]),axis=1)
    _,counts=np.unique(edges,axis=0,return_counts=True)
    return f,n,{'boundary_edges':int((counts==1).sum()),'nonmanifold_edges':int((counts>2).sum()),'degenerate_triangles':int((np.linalg.norm(fn,axis=1)<1e-8).sum())}

def rebuild(p,size,rings,sides):
    parts=[('dome',dome(p,rings,sides)),('rear_neck_skirt',skirt(p,max(8,rings//2),max(12,sides//2))),('cheek_left',cheek(p,max(10,rings//2),10,-1)),('cheek_right',cheek(p,max(10,rings//2),10,1)),('front_visor',visor(p,5,sides)),('sagittal_crest',crest(p,max(12,rings),4))]
    V=[];F=[];N=[];roles=[];details=[];off=0
    for name,(v,f,n) in parts:
        # profile coordinates use image-relative pixels. Normalize before native export.
        v=v/p['pixels_per_m']
        f,n,metrics=orient_and_normals(v,f,n)
        if any(metrics.values()):raise ValueError('invalid closed profile part '+name+': '+str(metrics))
        role=np.zeros(len(f),np.uint32)
        if name=='dome':
            count=(len(v)-2)//2;inside=((f>=count)&(f<2*count))|(f==2*count+1);role[inside.all(axis=1)]=1
        elif name!='sagittal_crest':
            role[(f>=len(v)//2).all(axis=1)]=1
        V.append(v);F.append(f+off);N.append(n);roles.append(role);off+=len(v)
        details.append({'name':name,'vertices':len(v),'triangles':len(f),**metrics})
    v=np.concatenate(V);f=np.concatenate(F);n=np.concatenate(N);face_material=np.concatenate(roles)
    masks={}
    for name,poly in p['masks'].items():
        im=Image.new('1',size);d=ImageDraw.Draw(im);d.polygon([tuple(q) for q in poly],fill=1)
        for excluded in p.get('excluded_masks',{}).get(name,[]):d.polygon([tuple(q) for q in excluded],fill=0)
        masks[name]=np.asarray(im)
    iou={};observed={}
    for i,name in enumerate(('front','side','rear')):
        im=Image.new('1',size);d=ImageDraw.Draw(im);c=p['view_centers_px'];s=p['pixels_per_m'];py=p['floor_px']-v[:,2]*s
        px=c[0]+v[:,0]*s if i==0 else c[1]-v[:,1]*s if i==1 else c[2]-v[:,0]*s
        for tri in f:d.polygon([(float(px[j]),float(py[j])) for j in tri],fill=1)
        target=masks[name];pred=np.asarray(im);iou[name]=float((pred&target).sum()/max(1,(pred|target).sum()))
        valid=Image.new('1',size,1);dv=ImageDraw.Draw(valid)
        for exc in p.get('excluded_masks',{}).get(name,[]):dv.polygon([tuple(q) for q in exc],fill=0)
        obs=np.asarray(valid);observed[name]=float((pred&target&obs).sum()/max(1,((pred|target)&obs).sum()))
    return {'vertices':v.tolist(),'triangles':f.tolist(),'normals':n.tolist(),'parts':details,'projection_iou':iou,'observed_region_iou':observed,'face_material':face_material.tolist(),
            'adapter':'helmet_profile_assembly','scope':'visible modular helmet; inner thickness/occluded geometry estimated; visual HOLD'}
