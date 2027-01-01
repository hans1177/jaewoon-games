"""Reusable calibrated crescent/V chest plate lofts, review only.

Front/rear plate, parent-following independent edge bands, and visible lower/
collar pieces are closed curved sheets. All stations retain explicit original
screen coordinates and measured side-depth constraints. Not full body armor,
not a voxel hull; obscured penetration/attachment remains a separate HOLD.
"""
import numpy as np
from PIL import Image,ImageDraw
from helmet_assembly import interp,solid_patch,orient_and_normals,normals_patch

def transverse_surface(part,rows,cols):
    # x source-relative px, upper/lower source row, depth at t=0/.5/1.
    q=np.asarray(part['stations'],float)
    if q.ndim!=2 or q.shape[1]!=6 or len(q)<4 or np.any(np.diff(q[:,0])<=0) or np.any(q[:,2]<=q[:,1]):
        raise ValueError('panel needs calibrated increasing source stations')
    x=np.linspace(q[0,0],q[-1,0],cols)
    a=interp(q[:,0],q[:,1:],x)
    t=np.linspace(*part.get('span',[0,1]),rows)
    zy=a[:,0][None,:]+(a[:,1]-a[:,0])[None,:]*t[:,None]
    # Depth control points taken from visible profile, curvature
    # between them is a regularized approximation, not hidden detail.
    depth=np.column_stack([interp([0,.5,1],r[2:],t) for r in a])
    xx=np.broadcast_to(x[None,:],depth.shape)
    return np.stack([xx,depth,-zy],axis=-1)

def component(part,p,rings,sides):
    rows=max(5,rings//2);cols=max(12,sides//2)
    if 'parent' in part:
        parent=next(q for q in p['plates'] if q['name']==part['parent'])
        source={**parent,'span':part['span']}
        P=transverse_surface(source,max(3,rings//6),cols)
        # Visible independent worn metal trim follows measured plate exactly.
        n=normals_patch(P);P=P+n*part['raise_px']
    else:P=transverse_surface(part,rows,cols)
    v,f,n=solid_patch(P,part['thickness_px'])
    # paired solid inner shell, source pigment fallback assigned separately
    role=(f>=len(v)//2).all(axis=1).astype(np.uint32)
    v[:,2]+=p['floor_px'];v/=p['pixels_per_m']
    f,n,metrics=orient_and_normals(v,f,n)
    if any(metrics.values()):raise ValueError('invalid closed chest profile '+part['name']+': '+str(metrics))
    return v,f,n,role,metrics

def view_mask(p,size,name):
    im=Image.new('1',size);d=ImageDraw.Draw(im)
    for poly in p.get('mask_regions',{}).get(name,[p['masks'][name]]):d.polygon([tuple(q) for q in poly],fill=1)
    for poly in p.get('excluded_masks',{}).get(name,[]):d.polygon([tuple(q) for q in poly],fill=0)
    return np.asarray(im)

def rebuild(p,size,rings,sides):
    V=[];F=[];N=[];M=[];off=0;parts=[]
    if len(p['plates'])>12:raise ValueError('bounded chest review assembly')
    for part in p['plates']:
        v,f,n,role,metrics=component(part,p,rings,sides)
        V.append(v);F.append(f+off);N.append(n);M.append(role);off+=len(v)
        parts.append({'name':part['name'],'vertices':len(v),'triangles':len(f),**metrics})
    v=np.concatenate(V);f=np.concatenate(F);n=np.concatenate(N);role=np.concatenate(M)
    raw={};observed={}
    for i,name in enumerate(('front','side','rear')):
        im=Image.new('1',size);d=ImageDraw.Draw(im);c=p['view_centers_px'];s=p['pixels_per_m'];py=p['floor_px']-v[:,2]*s
        px=c[0]+v[:,0]*s if i==0 else c[1]-v[:,1]*s if i==1 else c[2]-v[:,0]*s
        for t in f:d.polygon([(float(px[j]),float(py[j])) for j in t],fill=1)
        target=view_mask(p,size,name);pred=np.asarray(im)
        raw[name]=float((pred&target).sum()/max(1,(pred|target).sum()))
        valid=Image.new('1',size,1);dv=ImageDraw.Draw(valid)
        for poly in p.get('occluded_regions',{}).get(name,[]):dv.polygon([tuple(q) for q in poly],fill=0)
        obs=np.asarray(valid)
        observed[name]=float((pred&target&obs).sum()/max(1,((pred|target)&obs).sum()))
    return {'vertices':v.tolist(),'triangles':f.tolist(),'normals':n.tolist(),'face_material':role.tolist(),'parts':parts,
        'projection_iou':raw,'observed_region_iou':observed,'adapter':'chest_plate_assembly',
        'scope':'independent chest shell pieces and trims; hidden contact/side depth regularized; visual HOLD'}
