"""Reusable source-profile transverse curved double-layer armor plates.
Each calibrated section is a curve across armor depth, independently closed
with explicit thickness. No voxel hull, primitive fallback or body generation.
"""
import numpy as np
from PIL import Image,ImageDraw
from helmet_assembly import interp,unit,orient_and_normals

def plate(section,thickness,rows,cols):
    a=np.asarray(section,float)
    if a.ndim!=2 or a.shape[1]!=7 or len(a)<4 or np.any(np.diff(a[:,0])<=0):
        raise ValueError('plate requires measured lateral section anchors')
    x=np.linspace(a[0,0],a[-1,0],rows);q=interp(a[:,0],a[:,1:],x)
    angle=np.linspace(0,np.pi,cols);c=np.cos(angle)
    top,front,rear,center,rf,rr=q.T
    # parabolic arch across the depth, with measured different front/rear rim
    # heights and radii. Closed sheet, not solid ellipsoid/procedural armor proxy.
    d=center[:,None]+np.where(c[None,:]<0,rf[:,None],rr[:,None])*c
    edge=np.where(c[None,:]<0,front[:,None],rear[:,None])
    yrow=top[:,None]+(edge-top[:,None])*np.abs(c[None,:])**1.7
    outer=np.stack([np.broadcast_to(x[:,None],d.shape),d,-yrow],axis=-1)
    n=unit(np.cross(np.gradient(outer,axis=0),np.gradient(outer,axis=1)))
    if n[:,:,2].mean()<0:n=-n
    inner=outer-n*thickness;v=np.concatenate([outer.reshape(-1,3),inner.reshape(-1,3)])
    normal=np.concatenate([n.reshape(-1,3),-n.reshape(-1,3)])
    f=[];count=rows*cols
    for i in range(rows-1):
        for j in range(cols-1):
            a=i*cols+j;b=a+1;c=b+cols;d=a+cols
            # define outward winding from measured surface normal
            face=[(a,b,c),(a,c,d)]
            if np.dot(np.cross(v[b]-v[a],v[c]-v[a]),normal[a])<0:face=[(a,c,b),(a,d,c)]
            f.extend(face)
            f.extend([(q[0]+count,q[2]+count,q[1]+count) for q in face])
    # Build edge walls with boundary orientation from actual surface triangles
    directed={}
    for tri in f[::4]+f[1::4]:
        for a,b in zip(tri,tri[1:]+tri[:1]):
            k=tuple(sorted((a,b)));directed[k]=directed.get(k,[])+[(a,b)]
    for dirs in directed.values():
        if len(dirs)==1:
            a,b=dirs[0];f.extend([(b,a,a+count),(b,a+count,b+count)])
    f=np.asarray(f,np.uint32)
    return v,f,normal,(f>=count).all(axis=1).astype(np.uint32)

def rebuild(p,size,rings,sides):
    parts=[];V=[];F=[];N=[];M=[];off=0
    for profile in p['plates']:
        v,f,n,role=plate(profile['sections'],profile['thickness_px'],max(8,rings//2),max(12,sides//2))
        v[:,2]+=p['floor_px'];v/=p['pixels_per_m']
        f,n,metrics=orient_and_normals(v,f,n)
        if any(metrics.values()):raise ValueError('invalid closed layered armor '+profile['name']+': '+str(metrics))
        V.append(v);F.append(f+off);N.append(n);M.append(role);off+=len(v)
        parts.append({'name':profile['name'],'vertices':len(v),'triangles':len(f),**metrics})
    v=np.concatenate(V);f=np.concatenate(F);n=np.concatenate(N);material=np.concatenate(M)
    iou={}
    for i,name in enumerate(('front','side','rear')):
        im=Image.new('1',size);d=ImageDraw.Draw(im);c=p['view_centers_px'];s=p['pixels_per_m'];py=p['floor_px']-v[:,2]*s
        px=c[0]+v[:,0]*s if i==0 else c[1]-v[:,1]*s if i==1 else c[2]-v[:,0]*s
        for t in f:d.polygon([(float(px[j]),float(py[j])) for j in t],fill=1)
        target=Image.new('1',size);ImageDraw.Draw(target).polygon([tuple(q) for q in p['masks'][name]],fill=1)
        A=np.asarray(im);B=np.asarray(target);iou[name]=float((A&B).sum()/max(1,(A|B).sum()))
    return {'vertices':v.tolist(),'triangles':f.tolist(),'normals':n.tolist(),'face_material':material.tolist(),'parts':parts,
        'projection_iou':iou,'observed_region_iou':iou,
        'adapter':'layered_armor_profile','scope':'visible one-shoulder upper/lower closed lame; depth/occluded underside estimated; requires visual review'}
