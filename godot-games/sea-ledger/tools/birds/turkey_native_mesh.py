#!/usr/bin/env python3
"""Source-bound Godot turkey candidate: measured silhouette loft and projected plumage.
Uses exact separate components, independent galliform rig, folded-wing bind pose.
No asset activation, hidden surfaces inferred, source/native visual approval separate.
"""
import argparse, hashlib, io, json, math, struct
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
try:
    from . import galliform_turkey as rig
except ImportError:
    import galliform_turkey as rig

def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def unit(v): return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-12)
def norm(v,t):
    n=np.zeros_like(v); c=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])
    for k in range(3): np.add.at(n,t[:,k],c)
    return unit(n)
def qblend(a,b,t):
    a=np.asarray(a);b=np.asarray(b)
    if np.dot(a,b)<0:b=-b
    return tuple(unit(a*(1-t)+b*t))
def imagebytes(im):
    f=io.BytesIO();Image.fromarray(np.uint8(np.clip(im,0,255)),'RGB').save(f,format='JPEG',quality=93,subsampling=0,optimize=True);return f.getvalue()
def read_source(path,digest):
    if sha(path)!=digest:raise ValueError('reference digest mismatch')
    with Image.open(path) as p:
        if p.format!='PNG' or p.mode!='RGB':raise ValueError('opaque original PNG required')
        a=np.asarray(p,dtype=np.float32)
    h,w=a.shape[:2]
    if not 768<=w<=4096 or not 512<=h<=4096:raise ValueError('unsupported source dimensions')
    bg=np.median(np.concatenate((a[:8].reshape(-1,3),a[:,:8].reshape(-1,3),a[:,-8:].reshape(-1,3))),axis=0)
    if bg.min()<175:raise ValueError('light neutral background required')
    mask=np.max(np.abs(a-bg),axis=2)>35
    mask=nd.binary_closing(mask,iterations=3);lab,k=nd.label(mask);counts=np.bincount(lab.ravel());comps=[]
    for i,bb in enumerate(nd.find_objects(lab),1):
        if bb and counts[i]>w*h*.015:
            y,x=bb;comps.append((i,(x.start,y.start,x.stop,y.stop),int(counts[i])))
    if len(comps)!=3:raise ValueError('exactly three separate source components required')
    comps.sort(key=lambda c:c[1][0]);s,others=comps[0],sorted(comps[1:],key=lambda c:c[1][1]);f,d=others
    if not(s[1][0]<w*.2 and f[1][0]>w*.5 and f[1][1]<h*.2 and d[1][1]>h*.35):
        raise ValueError('source view order unresolved')
    views=[]
    for i,b,n in (s,f,d):
        x0,y0,x1,y1=b;raw=a[y0:y1,x0:x1].copy()
        m=nd.binary_fill_holes(lab[y0:y1,x0:x1]==i)
        inner=nd.binary_erosion(m,iterations=2)
        nn=nd.distance_transform_edt(~inner,return_distances=False,return_indices=True)
        views.append((raw[nn[0],nn[1]],m,b,n))
    return views
def sample(im,x,y):
    x,y=np.broadcast_arrays(np.clip(x,0,im.shape[1]-1),np.clip(y,0,im.shape[0]-1))
    return np.stack([nd.map_coordinates(im[:,:,i],[y.ravel(),x.ravel()],order=1).reshape(x.shape) for i in range(3)],axis=-1)

class Turkey:
    def __init__(self,views,lod):
        self.s,self.f,self.d=views;self.mobile=lod=='mobile';self.parts=[];self.native_contact_observation=None;self.morph_targets={}
        self.height=.78
        self.ss=self.height/(self.s[1].shape[0]-1)
        self.fs=self.height/(self.f[1].shape[0]-1)
        self.origin=self.s[1].shape[1]*.405
        self.rest={k:np.array(v,dtype=float) for k,v in rig.REST.items()}
        self.fold_wings()
    def fold_wings(self):
        self.wing_children={}
        for lab,sgn in [('L',1),('R',-1)]:
            chain=['wing_'+n+'_'+lab for n in ('shoulder','elbow','wrist','tip')]
            self.rest[chain[0]]=np.array([sgn*.139,.49,.12])
            # preserve each original segment length while folding backward/down.
            dirs=[(sgn*.30,-.37,-.86),(-sgn*.15,-.15,-.98),(-sgn*.18,-.12,-.975)]
            for p,n,d in zip(chain,chain[1:],dirs):
                self.rest[n]=self.rest[p]+unit(np.array(d))*np.linalg.norm(rig.OFFSETS[n])
                self.wing_children[p]=n
            for k in range(8):
                n='wing_feather_%02d_'%k+lab
                # spread controls remain separate, transformed to folded bind
                d=np.array([sgn*.07,-.28,-.96]);self.rest[n]=self.rest[chain[2]]+unit(d)*np.linalg.norm(rig.OFFSETS[n])
    def side_z(self,x): return (self.origin-x)*self.ss+.035
    def side_x(self,z): return self.origin-(z-.035)/self.ss
    def side_y(self,y): return self.s[1].shape[0]-1-y/self.ss
    def front_xy(self,p):
        return self.f[1].shape[1]/2+p[:,0]/self.fs,self.f[1].shape[0]-1-p[:,1]/self.fs
    def projected(self,p,n,category='body'):
        sx=self.side_x(p[:,2]);sy=self.side_y(p[:,1]);fx,fy=self.front_xy(p)
        a=sample(self.s[0],sx,sy);b=sample(self.f[0],fx,fy)
        w=np.abs(n[:,0])**4+.03;v=np.maximum(n[:,2],0)**4+.015
        return (a*w[:,None]+b*v[:,None])/(w+v)[:,None]
    def add(self,name,p,t,weights,uv=None,material=0):
        p=np.asarray(p,float);t=np.asarray(t,np.int32)
        keep=np.linalg.norm(np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]]),axis=1)>1e-10
        t=t[keep];n=norm(p,t)
        if material==1:
            # Average duplicated UV-seam normals while preserving source UVs.
            _,inv=np.unique(np.round(p*1e6).astype(np.int64),axis=0,return_inverse=True);avg=np.zeros((int(inv.max())+1,3));np.add.at(avg,inv,n);n=unit(avg[inv])
        if isinstance(weights,str):
            ids=np.zeros((len(p),4),np.uint16);ids[:,0]=rig.NAMES.index(weights)
            w=np.zeros((len(p),4));w[:,0]=1
        else: ids,w=weights
        if np.any(np.linalg.norm(n,axis=1)<.1):raise ValueError('invalid vertex normal '+name)
        if uv is None:
            rgb=self.projected(p,n);s=np.clip(rgb/255,0,1);linear=np.where(s<=.04045,s/12.92,((s+.055)/1.055)**2.4);colors=np.c_[linear,np.ones(len(p))]
        else: colors=None
        self.parts.append((name,p,t,n,ids,w,uv,material,colors))
    def body_weights(self,p):
        y,z=p[:,1],p[:,2]
        scores=np.zeros((len(p),len(rig.NAMES)))
        # Smooth source-height and longitudinal transitions, keep pelvis/chest blended.
        neck=np.clip((y-.56)/.11,0,1);head=np.clip((y-.69)/.075,0,1)
        chest=np.clip((z+.12)/.26,0,1)
        for n,w in [('pelvis',(1-neck)*(1-chest)),('chest',(1-neck)*chest),
                    ('neck_base',neck*(1-head)*(1-np.clip((y-.61)/.10,0,1))),
                    ('neck_mid',neck*(1-head)*np.clip((y-.61)/.10,0,1)),('head',neck*head)]:
            scores[:,rig.NAMES.index(n)]=w
        ids=np.argsort(scores,axis=1)[:,-4:][:,::-1];w=np.take_along_axis(scores,ids,axis=1)
        return ids.astype(np.uint16),w/np.maximum(w.sum(1,keepdims=True),1e-9)
    def body(self):
        sm=self.s[1];fm=self.f[1];hs,ws=sm.shape;hf,wf=fm.shape
        # Core body silhouette from separated side component; trim independently
        # articulated tail beyond rear plumage, feet below body and bill tip.
        row_top=0;row_bottom=int(.675*hs)
        rows=np.arange(row_top,row_bottom+1)
        zlo=[];zhi=[];xrad=[]
        for row in rows:
            xs=np.flatnonzero(sm[row])
            xs=xs[(xs>=int(ws*(.075 if row<.15*hs else .025)))&(xs<=int(ws*.785))]
            if not len(xs):
                zlo.append(np.nan);zhi.append(np.nan)
            else:zlo.append(self.side_z(xs[-1]));zhi.append(self.side_z(xs[0]))
            yy=int(round(row*hf/hs));fx=np.flatnonzero(fm[min(hf-1,yy)])
            xrad.append(max(.004,(fx[-1]-fx[0])*self.fs/2) if len(fx)>2 else np.nan)
        def fill(v):
            a=np.array(v);ix=np.flatnonzero(np.isfinite(a))
            if len(ix)<len(rows)*.8:raise ValueError('insufficient measured core sections')
            return nd.gaussian_filter1d(np.interp(rows,ix,a[ix]),2)
        zlo,zhi,xrad=map(fill,(zlo,zhi,xrad))
        # Source only measured front width; core envelope elliptical cross-sections.
        # Hidden rear/underside remain explicitly inferred.
        count=76 if not self.mobile else 38;seg=60 if not self.mobile else 28
        rr=np.linspace(rows[0],rows[-1],count)
        lo=np.interp(rr,rows,zlo);hi=np.interp(rr,rows,zhi);xr=np.interp(rr,rows,xrad)
        # Close upper/bottom caps using tapered final measured profile (not disconnected blobs).
        taper=np.minimum(1,np.minimum((np.arange(count)+1)/3,(count-np.arange(count))/4))
        zr=np.maximum(.003,(hi-lo)/2)*taper;xc=xr*taper;zc=(hi+lo)/2
        yy=(hs-1-rr)*self.ss
        theta=np.linspace(0,2*np.pi,seg,endpoint=False)
        p=np.stack(np.broadcast_arrays(xc[:,None]*np.sin(theta),yy[:,None],zc[:,None]+zr[:,None]*np.cos(theta)),axis=-1).reshape(-1,3)
        # Reuse welded seam position, duplicate only UV seam.
        p=p.reshape(count,seg,3);p=np.concatenate((p,p[:,:1]),axis=1).reshape(-1,3)
        uv=np.stack(np.meshgrid(np.linspace(0,1,seg+1),np.linspace(0,1,count)),axis=-1).reshape(-1,2)
        t=[];stride=seg+1
        for i in range(count-1):
            for k in range(seg):
                a=i*stride+k;b=a+1;c=a+stride;d=c+1;t.extend([(a,c,b),(b,c,d)])
        for i in (0,count-1):
            center=p[i*stride:i*stride+seg].mean(axis=0);idx=len(p);p=np.vstack((p,center));uv=np.vstack((uv,[.5,i/(count-1)]))
            for k in range(seg):
                a=i*stride+k;b=a+1;t.append((idx,b,a) if i==0 else (idx,a,b))
        t=np.asarray(t)
        nn=norm(p,t)
        radial=p.copy();radial[:,1]=0;radial[:,2]-=np.interp(p[:,1],yy[::-1],zc[::-1])
        if (nn*radial).sum()<0:t=t[:,::-1]
        # Bake high-resolution continuous source texture across loft UV.
        size=1024 if not self.mobile else 512;u,v=np.meshgrid(np.linspace(0,1,size),np.linspace(0,1,size))
        r=np.interp(v, np.linspace(0,1,count),rr);zmid=np.interp(v,np.linspace(0,1,count),zc)
        wx=np.interp(v,np.linspace(0,1,count),xc);wz=np.interp(v,np.linspace(0,1,count),zr)
        ang=u*2*np.pi;zz=zmid+wz*np.cos(ang);xx=wx*np.sin(ang)
        sy=r;sx=self.side_x(zz);fy=r*hf/hs;fx=wf/2+xx/self.fs
        a=sample(self.s[0],sx,sy);b=sample(self.f[0],fx,fy)
        # Source-native dorsal material: evaluate true loft surface normals,
        # not body-row/side stripes. Upper-facing surfaces project directly
        # into the observed dorsal panel with its anatomical grain direction.
        Y=(hs-1-r)*self.ss;P=np.stack((xx,Y,zz),axis=-1)
        dv=np.gradient(P,axis=0);du=np.gradient(P,axis=1);nn=unit(np.cross(dv,du))
        # At theta=0 the outward front normal is positive Z.
        if np.nanmean(nn[:,0,2])<0:nn=-nn
        hd,wd=self.d[1].shape
        dx=wd*.5+xx/(1.218/(wd-1));dy=.32*hd-(zz-.12)/(.80/(hd-1))
        dorsal=sample(self.d[0],dx,dy)
        wa=np.abs(nn[:,:,0])**4+.035;wb=np.maximum(nn[:,:,2],0)**4+.022
        wc=np.maximum(nn[:,:,1],0)**2*3.2
        # The dorsal panel is a spread flight photograph; do not stretch
        # its forehead/neck boundaries into the upright folded neck.
        wc*=np.clip((.61-Y)/.10,0,1)**2
        self.atlas=(a*wa[...,None]+b*wb[...,None]+dorsal*wc[...,None])/(wa+wb+wc)[...,None]
        self.dorsal_weighted_atlas_fraction=float(np.mean(wc>wa+wb))
        self.add('Source silhouette loft, continuous torso neck head',p,t,self.body_weights(p),uv,1)
        self.sections=count
        self.body_envelope=(yy[::-1],zc[::-1],zr[::-1],xc[::-1])
    def body_surface_x(self,points):
        yy,zc,zr,xc=self.body_envelope
        y=points[:,1];z=points[:,2]
        c=np.interp(y,yy,zc);r=np.interp(y,yy,zr);width=np.interp(y,yy,xc)
        return width*np.sqrt(np.maximum(0,1-((z-c)/np.maximum(r,.001))**2))
    def tube(self,name,a,b,ra,rb,bone,steps=4,rad=10,src='front'):
        a,b=np.asarray(a),np.asarray(b);d=unit(b-a)
        u=unit(np.cross(d,np.array([0,0,1]) if abs(d[2])<.9 else np.array([0,1,0])));v=np.cross(d,u)
        p=[];t=[]
        for k in range(steps+1):
            f=k/steps;r=ra*(1-f)+rb*f;c=a+(b-a)*f
            for j in range(rad):p.append(c+r*(u*np.cos(j*2*np.pi/rad)+v*np.sin(j*2*np.pi/rad)))
        for k in range(steps):
            for j in range(rad):
                a0=k*rad+j;b0=k*rad+(j+1)%rad;c0=a0+rad;d0=b0+rad;t.extend([(a0,b0,c0),(b0,d0,c0)])
        i=len(p);p.append(a);j=len(p);p.append(b)
        for k in range(rad):t.extend([(i,(k+1)%rad,k),(j,steps*rad+k,steps*rad+(k+1)%rad)])
        p=np.array(p);t=np.array(t)
        n=norm(p,t);r=p-a;along=(r@d)[:,None]*d
        if np.sum(n*(r-along))<0:t=t[:,::-1]
        if src=='front':
            fx,fy=self.front_xy(p);uv=np.c_[fx/(self.f[0].shape[1]-1),fy/(self.f[0].shape[0]-1)]
            self.add(name,p,t,bone,np.clip(uv,0,1),3)
        else:
            uv=np.c_[self.side_x(p[:,2])/(self.s[0].shape[1]-1),self.side_y(p[:,1])/(self.s[0].shape[0]-1)]
            self.add(name,p,t,bone,np.clip(uv,0,1),2)
    def chain_tube(self,name,ns,radii,rad=10,steps=3,root_pos=None):
        # One continuous watertight skin per leg/digit, with smooth weights
        # across bends. No duplicate capped segment edges at the hock.
        pp=[self.rest[n].copy() for n in ns]
        if root_pos is not None:pp[0]=np.asarray(root_pos,dtype=float)
        points=[];rads=[];weights=[];ids=[]
        for k in range(len(pp)-1):
            for i in range(steps):
                f=i/steps;points.append(pp[k]*(1-f)+pp[k+1]*f);rads.append(radii[k]*(1-f)+radii[k+1]*f)
                s=rig.smooth(f);ids.append([rig.NAMES.index(ns[k]),rig.NAMES.index(ns[k+1]),0,0]);weights.append([1-s,s,0,0])
        points.append(pp[-1]);rads.append(radii[-1]);ids.append([rig.NAMES.index(ns[-1]),0,0,0]);weights.append([1,0,0,0])
        p=[];tt=[]
        for k,c in enumerate(points):
            d=unit(points[min(k+1,len(points)-1)]-points[max(0,k-1)])
            u=unit(np.cross(d,np.array([1.,0,0])));v=np.cross(d,u)
            for j in range(rad):
                ang=2*np.pi*j/rad;p.append(c+rads[k]*(u*np.cos(ang)+v*np.sin(ang)))
        for k in range(len(points)-1):
            for j in range(rad):
                a=k*rad+j;b=k*rad+(j+1)%rad;c=a+rad;d=b+rad;tt.extend([(a,b,c),(b,d,c)])
        a=len(p);p.append(points[0]);b=len(p);p.append(points[-1])
        for j in range(rad):tt.extend([(a,(j+1)%rad,j),(b,(len(points)-1)*rad+j,(len(points)-1)*rad+(j+1)%rad)])
        p=np.array(p);tt=np.array(tt);center=np.repeat(np.array(points),rad,axis=0)
        if np.sum(norm(p,tt)[:-2]*(p[:-2]-center))<0:tt=tt[:,::-1]
        jj=np.vstack((np.repeat(np.array(ids,np.uint16),rad,axis=0),ids[0],ids[-1]))
        ww=np.vstack((np.repeat(np.array(weights),rad,axis=0),weights[0],weights[-1]))
        fx,fy=self.front_xy(p);uv=np.c_[fx/(self.f[0].shape[1]-1),fy/(self.f[0].shape[0]-1)]
        self.add(name,p,tt,(jj,ww),np.clip(uv,0,1),3)
    def vane(self,name,a,b,width,bone,material=0,source='side',profile=.006,uvline=None):
        a,b=np.array(a),np.array(b);d=unit(b-a)
        e=unit(np.cross(d,np.array([1,0,0]) if source=='side' else np.array([0,1,0])))
        n=unit(np.cross(d,e));count=5 if self.mobile else 8;rad=6
        p=[];t=[];uv=[]
        for i in range(1,count):
            f=i/count
            if name.startswith("tail_fan_") and i==count-1:f=.965
            c=a+(b-a)*f+n*profile*np.sin(np.pi*f)
            r=width*np.sin(np.pi*f)**(.24 if name.startswith("tail_fan_") else .55)
            for j in range(rad):
                q=2*np.pi*j/rad;pt=c+e*np.cos(q)*r+n*np.sin(q)*.0035*np.sin(np.pi*f)
                p.append(pt)
        k0=len(p);p.append(a);k1=len(p);p.append(b)
        for i in range(count-2):
            for j in range(rad):
                a0=i*rad+j;b0=i*rad+(j+1)%rad;c0=a0+rad;d0=b0+rad;t.extend([(a0,b0,c0),(b0,d0,c0)])
        for j in range(rad):t.extend([(k0,(j+1)%rad,j),(k1,(count-2)*rad+j,(count-2)*rad+(j+1)%rad)])
        p=np.array(p);t=np.array(t)
        if name.startswith("tail_fan_"):
            # Folded tail curvature follows exact side mask rows from the
            # photographed rear third. Preserve small true thickness and
            # independent feather controls for later spread morph.
            xpix=self.side_x(p[:,2]);hs,ws=self.s[1].shape
            for i,x in enumerate(xpix):
                if x<.76*ws:continue
                yy=np.flatnonzero(self.s[1][:,int(np.clip(round(x),0,ws-1))])
                if len(yy)<5:continue
                k=int(name.rsplit("_",1)[1])
                layer=.10+.80*np.sin(np.pi*(k+.5)/14)
                target_y=(hs-1-(yy[-1]-(yy[-1]-yy[0])*layer))*self.ss
                along=np.clip(((p[i]-a)@d)/np.linalg.norm(b-a),0,1)
                original_center=(a+(b-a)*along)[1]
                f=np.clip((x-.76*ws)/(.18*ws),0,1)
                p[i,1]+=f*(target_y-original_center)
        normals=norm(p,t);center=a+np.clip(((p-a)@d)/np.linalg.norm(b-a),0,1)[:,None]*(b-a)
        if np.sum(normals*(p-center))<0:t=t[:,::-1]
        if uvline is not None:
            ax,ay,bx,by,ow=uvline;src=self.d if source=='dorsal' else self.s
            v2=np.array([bx-ax,by-ay]);vv=unit(np.array([-v2[1],v2[0]]))
            ff=np.clip(((p-a)@d)/np.linalg.norm(b-a),0,1);lat=np.clip(((p-a)@e)/width,-1,1)
            pix=np.c_[ax+(bx-ax)*ff,ay+(by-ay)*ff]+lat[:,None]*ow*vv
            uv=pix/np.array([src[0].shape[1]-1,src[0].shape[0]-1])
            self.add(name,p,t,bone,np.clip(uv,0,1),4 if source=='dorsal' else 2)
        else:
            self.add(name,p,t,bone)
    def limbs(self):
        for lab,sgn in [('L',1),('R',-1)]:
            # Bent long galliform legs with separated toes; no duck webbing.
            self.chain_tube('continuous leg '+lab,[n+'_'+lab for n in ('hip','knee','hock','foot')],[.040,.022,.012,.014],rad=10,steps=3)
            for k in range(1,5):
                ns=['toe%d_a_'%k+lab,'toe%d_b_'%k+lab,'toe%d_tip_'%k+lab]
                foot=self.rest['foot_'+lab];toe_root=foot+.42*(self.rest[ns[0]]-foot)
                self.chain_tube('continuous digit %d '%k+lab,ns,[.008,.005,.003],rad=8,steps=2,root_pos=toe_root)
            # Exact side panel coordinates are normalized by measured bounds.
            # Feather vanes follow the visible folded feather band, not rounded
            # generic volumes; texture UVs come from the same pixel locations.
            hs,ws=self.s[1].shape
            def point(sx,sy,wx):
                return np.array([sgn*wx,(hs-1-sy)*self.ss,self.side_z(sx)])
            for k in range(8):
                f=k/7;ax=ws*(.32+.16*f);ay=hs*(.32+.055*f);bx=ws*(.63+.09*f);by=hs*(.51+.040*f)
                aa=point(ax,ay,.147+.020*np.sin(f*np.pi));bb=point(bx,by,.09+.035*np.sin(f*np.pi))
                self.vane('folded primary %02d '%k+lab,aa,bb,.024-.007*f,'wing_feather_%02d_'%k+lab,
                          uvline=(ax,ay,bx,by,13),profile=.0025)
            for k in range(5):
                f=k/4;ax=ws*(.20+.11*f);ay=hs*(.24+.055*f);bx=ws*(.42+.10*f);by=hs*(.42+.07*f)
                aa=point(ax,ay,.135+.021*np.sin(f*np.pi));bb=point(bx,by,.15+.025*np.sin(f*np.pi))
                self.vane('folded covert %02d '%k+lab,aa,bb,.027,'wing_elbow_'+lab,
                          uvline=(ax,ay,bx,by,15),profile=.003)
        # Long curved taper derived from visible bill silhouette, distinct
        # from the cranial loft; exact projection preserves horn coloration.
        hs,ws=self.s[1].shape
        p0=np.array([0,(hs-1-hs*.073)*self.ss,self.side_z(ws*.092)])
        p1=np.array([0,(hs-1-hs*.095)*self.ss,self.side_z(ws*.010)])
        self.tube('source tapered beak',p0,p1,.019,.003,'beak',4,12,src='side')
        hd,wd=self.d[1].shape
        for k in range(14):
            n='tail_fan_%02d'%k;a=self.rest[n];x=(k-6.5)/6.5
            a=a+np.array([0,.022*np.sin((k+.5)/14*np.pi),.078]);b=np.array([x*.075,.342+.043*np.sin((k+.5)/14*np.pi),-.461+.025*abs(x)])
            uv=(wd*(.50+x*.045),hd*.60,wd*(.50+x*.10),hd*.98,7)
            # Overlap adjacent folded vanes to retain a layered tail,
            # rather than a row of isolated narrow sticks.
            self.vane(n,a,b,.029,n,source='dorsal',profile=.002,uvline=uv)
    def corrective_dorsal_morph(self):
        """Build actual deployed feather target from the measured dorsal mask.
        Retain photographed folded rest surface. Inverse-skin target into bind
        space, so a single continuous weight drives fold/deployment without
        changing the original skeleton or employing duck geometry.
        """
        raw,mask,_,_=self.d;h,w=mask.shape;c=w*.5
        sx=1.218/(w-1);sz=.80/(h-1)
        # Exact source row silhouette edges; symmetric inference only where
        # the photographed wing roots overlap torso.
        def edge(lab,y):
            edges=[]
            for yy in range(max(0,int(round(y))-4),min(h,int(round(y))+5)):
                row=np.flatnonzero(mask[yy]);row=row[row>=c] if lab=="L" else row[row<c]
                if len(row)>=8:edges.append(row[-1] if lab=="L" else row[0])
            if not edges:raise ValueError("dorsal wing silhouette unresolved")
            return float(np.median(edges))
        def world(x,y,height):return np.array([(x-c)*sx,height,.12+(.32*h-y)*sz])
        # The existing rig's actual deployed global bone transforms.
        glide=next(keys for name,keys in self.clips() if name=="Fly_Glide")[0]
        _,tr,q=glide;gp={};gq={}
        for n in rig.NAMES:
            parent=rig.PARENT[n];off=self.rest[n]-(self.rest[parent] if parent else np.zeros(3))
            if parent:
                gp[n]=gp[parent]+rig.qrot(gq[parent],tuple(off));gq[n]=rig.qmul(gq[parent],q[n])
            else:gp[n]=np.array(tr)+off;gq[n]=q[n]
        new=[]
        for part in self.parts:
            name,p,t,n,ids,weights,uv,mat,colors=part
            tail=name.startswith("tail_fan_")
            if not tail and not name.startswith(("folded primary ","folded covert ")):
                new.append(part);continue
            if not tail:
                # Use the already source-fitted torso as the folded wing
                # envelope. Feather roots are embedded; only distal contour
                # is exposed above the continuous side-derived feather atlas.
                lab=name.split()[-1];sgn=1 if lab=="L" else -1
                surface=self.body_surface_x(p)
                z=p[:,2];fraction=np.clip((z.max()-z)/max(z.max()-z.min(),.001),0,1)
                delta=-.015+.011*fraction**2
                # Keep original vane thickness; never collapse the tube
                # to a projected skin sheet.
                old_x=np.abs(p[:,0]);center=old_x[-2]*(1-fraction)+old_x[-1]*fraction
                p=p.copy();p[:,0]=sgn*np.maximum(.004,surface+delta+.65*(old_x-center))
                n=norm(p,t)
            if tail:
                k=int(name.rsplit("_",1)[1]);f=k/13
                row=np.flatnonzero(mask[int(h*.90)])
                if len(row)<20:raise ValueError("dorsal tail span unresolved")
                left,right=float(row[0]),float(row[-1]);tip=left+3+(right-left-6)*f
                col=np.flatnonzero(mask[:,int(round(tip))]);col=col[col>h*.70]
                if len(col)<5:raise ValueError("dorsal tail feather tip unresolved")
                y=float(col[-1])-3
                rootx=c+(f-.5)*w*.09;rooty=h*.70
                a=world(rootx,rooty,.399);b=world(tip,y,.361-.006*abs(f-.5))
                width=max(.012,min(.024,.53*(right-left)*sx/13))
            else:
                words=name.split();lab=words[-1];sgn=1 if lab=="L" else -1;k=int(words[-2]);primary=words[1]=="primary"
            if not tail and primary:
                f=k/7;y=h*(.29+.29*f);tip=edge(lab,y)-sgn*4
                rootx=c+sgn*w*(.18+.035*(1-f));rooty=h*(.30+.09*f)
                a=world(rootx,rooty,.488);b=world(tip,y,.455-.018*f)
                near_y=h*(.29+.29*min(1,(k+1)/7)) if k<7 else h*(.29+.29*(k-1)/7)
                near_x=edge(lab,near_y)-sgn*4
                width=min(.040,max(.014,.49*np.linalg.norm(world(near_x,near_y,b[1])-b)))
            elif not tail:
                f=k/4;rootx=c+sgn*w*(.08+.085*f);rooty=h*(.29+.07*f)
                tip=c+sgn*w*(.23+.055*f);y=h*(.39+.10*f)
                a=world(rootx,rooty,.507);b=world(tip,y,.492);width=.029
            direction=unit(b-a);cross_axis=unit(np.cross(direction,np.array([0.,1.,0.])))
            up=unit(np.cross(direction,cross_axis));count=(len(p)-2)//6+1
            target=[]
            for ii in range(1,count):
                f=.965 if ii==count-1 else ii/count
                center=a+(b-a)*f+np.array([0,.004*np.sin(np.pi*f),0]);rad=width*np.sin(np.pi*f)**.35
                for jj in range(6):
                    ang=2*np.pi*jj/6;target.append(center+cross_axis*rad*np.cos(ang)+up*.003*np.sin(ang)*np.sin(np.pi*f))
            target+= [a,b];target=np.array(target)
            # Correct the target primitive orientation from the original bind
            # topology. The source coordinates, not a flat billboard, define
            # the reconstructed three-dimensional spread vane.
            tn=norm(target,t);center=a+np.clip(((target-a)@direction)/np.linalg.norm(b-a),0,1)[:,None]*(b-a)
            if np.sum(tn*(target-center))<0:tn=-tn
            bone=rig.NAMES[int(ids[0,0])]
            if np.any(ids[:,0]!=ids[0,0]) or np.any(np.abs(weights[:,0]-1)>1e-6):
                raise ValueError("corrective feather must have exact rigid control")
            qi=rig.qinv(gq[bone]);inv=np.array([self.rest[bone]+rig.qrot(qi,tuple(v-gp[bone])) for v in target])
            invn=np.array([rig.qrot(qi,tuple(v)) for v in tn])
            self.morph_targets[name]=(inv-p,invn-n)
            # Dorsal pattern is the actual source for the feather in both
            # states, and corresponds to the same deployed UV locations.
            px=c+target[:,0]/sx;py=.32*h-(target[:,2]-.12)/sz
            uv=np.clip(np.c_[px/(w-1),py/(h-1)],0,1)
            new.append((name,p,t,n,ids,weights,uv,4,None))
        self.parts=new
        # Broad continuous source-derived wing root. The photographed dorsal
        # primary vanes attach across a root/chord envelope, not a narrow stalk.
        hs,ws=self.s[1].shape
        for lab,sgn in (("L",1),("R",-1)):
            span,chord=(5,4) if self.mobile else (8,6)
            fold=[];deployed=[];uv=[];tt=[]
            for layer in (0,1):
                thick=1 if layer==0 else -1
                for i in range(span+1):
                    f=i/span;px=c+sgn*w*(.07+.27*f)
                    col=np.flatnonzero(mask[:,int(np.clip(round(px),0,w-1))])
                    col=col[(col>h*.24)&(col<h*.65)]
                    if len(col)<12:raise ValueError("measured dorsal wing root chord unresolved")
                    y0=float(col[0]);y1=float(col[-1])
                    for k in range(chord+1):
                        v=k/chord;py=y0+(y1-y0)*v
                        dep=world(px,py,.487-.018*f-.0025*thick)
                        deployed.append(dep);uv.append([px/(w-1),py/(h-1)])
                        side_px=ws*(.22+.34*f);side_py=hs*(.26+.22*v+.055*f)
                        pt=np.array([[0.,(hs-1-side_py)*self.ss,self.side_z(side_px)]])
                        xx=sgn*max(.005,self.body_surface_x(pt)[0]-.013+.002*thick)
                        fold.append([xx,pt[0,1],pt[0,2]])
            stride=chord+1;layer_n=(span+1)*stride
            for layer in (0,1):
                for i in range(span):
                    for k in range(chord):
                        a=layer*layer_n+i*stride+k;b=a+1;d=a+stride;c0=d+1
                        faces=[(a,b,d),(b,c0,d)]
                        tt.extend(faces if layer==0 else [x[::-1] for x in faces])
            boundary=[i*stride for i in range(span+1)]+[span*stride+k for k in range(1,stride)]+[i*stride+chord for i in range(span-1,-1,-1)]+[k for k in range(chord-1,0,-1)]
            for a,b in zip(boundary,boundary[1:]+boundary[:1]):
                tt.extend([(a,a+layer_n,b),(b,a+layer_n,b+layer_n)])
            p=np.array(fold);target=np.array(deployed);tt=np.array(tt);uv=np.array(uv)
            if norm(p,tt)[:layer_n,0].mean()*sgn<0:tt=tt[:,::-1]
            name="dorsal_continuous_root_"+lab;bone="wing_shoulder_"+lab
            self.add(name,p,tt,bone,uv,4)
            n=self.parts[-1][3];tn=norm(target,tt)
            # Layer zero maps to the ventral side in the dorsal target, so winding is preserved.
            if tn[:layer_n,1].mean()>0:raise ValueError("deployed wing root winding mismatch")
            qi=rig.qinv(gq[bone])
            inv=np.array([self.rest[bone]+rig.qrot(qi,tuple(v-gp[bone])) for v in target])
            invn=np.array([rig.qrot(qi,tuple(v)) for v in tn])
            self.morph_targets[name]=(inv-p,invn-n)
        if len(self.morph_targets)!=42:raise ValueError("expected 26 wing feathers, 14 tail feathers, 2 contiguous roots")
    @staticmethod
    def gait_measure(clip,count):
        duration=rig.CLIPS[clip][0];stance,stride,*_=rig.GAIT[clip]
        keys=[rig.pose(clip,i/(count-1)) for i in range(count)]
        def slerp(a,b,t):
            a=np.array(a);b=np.array(b);d=float(a@b)
            if d<0:b=-b;d=-d
            if d>.9995:return tuple(unit(a*(1-t)+b*t))
            th=math.acos(np.clip(d,-1,1))
            return tuple((a*math.sin((1-t)*th)+b*math.sin(t*th))/math.sin(th))
        prev={};slide=0.;toe=1.
        for i in range(1,math.ceil(duration*60)+1):
            tm=min(duration,i/60);t=tm/duration;u=t*(count-1)
            k=min(count-2,int(u));f=u-k
            a,b=keys[k],keys[k+1];tr=tuple(np.array(a[0])*(1-f)+np.array(b[0])*f)
            qs={n:slerp(a[1][n],b[1][n],f) for n in rig.NAMES}
            pos,_=rig.fk(tr,qs)
            for lab,offset in [('L',0.),('R',.5)]:
                if (t+offset)%1<stance and tm<duration-.0001:
                    foot=np.array(pos['foot_'+lab])+np.array([0,0,stride*t/stance])
                    if lab in prev:slide=max(slide,float(np.linalg.norm(foot-prev[lab])))
                    prev[lab]=foot
                    toe=min(toe,min(pos['toe%d_tip_'%j+lab][1] for j in range(1,5)))
                else:prev.pop(lab,None)
        return {'key_count':count,'simulated_hz':60,'max_adjacent_stance_slide_m':slide,'min_toe_y_m':toe,
                'reason':'INTERPOLATED_FOOT_CONTACT' if toe<-.0005 or slide>.003 else 'SIMULATED_CLEAR_NATIVE_REQUIRED'}
    def select_motion(self):
        self.motion_attempts={}
        for clip in ('Walk','Run'):
            first=self.gait_measure(clip,33);rows=[first]
            obs=(self.native_contact_observation or {}).get(clip)
            if obs is not None:
                first['native_4_3_observed']=obs;first['reason']='NATIVE_FOOT_CONTACT'
            if first['reason']!='SIMULATED_CLEAR_NATIVE_REQUIRED':
                rows.append(self.gait_measure(clip,97))
            self.motion_attempts[clip]=rows
        return {clip:rows[-1]['key_count'] for clip,rows in self.motion_attempts.items()}
    def clips(self):
        out=[];counts=self.select_motion()
        for name,(duration,loop) in rig.CLIPS.items():
            keys=[];count=counts.get(name,33)
            for i in range(count):
                t=i/(count-1);tr,q,_=rig.pose(name,t)
                deploy=0.
                if name in ('Fly_Flap','Fly_Glide'):deploy=1.
                elif name in ('Fly_Takeoff','Flee_Start'):deploy=rig.smooth(t)
                elif name=='Fly_Land':deploy=1-rig.smooth(t)
                if deploy>0:
                    _,origworld=rig.fk(tr,q)
                    desired={}
                    for lab in ('L','R'):
                        for n in ['wing_'+k+'_'+lab for k in ('shoulder','elbow','wrist','tip')]:
                            child=self.wing_children.get(n);parent=rig.PARENT[n]
                            if child:
                                des=rig.qmul(origworld[n],rig.align(tuple(self.rest[child]-self.rest[n]),rig.OFFSETS[child]))
                            else:des=origworld[n]
                            desired[n]=des
                            parentq=desired.get(parent,origworld[parent]);local=rig.qmul(rig.qinv(parentq),des)
                            q[n]=qblend(rig.ID,local,deploy)
                    # Forewing controls are folded at rest; apply their original flap.
                    for n in rig.NAMES:
                        if n.startswith('wing_feather_'):q[n]=qblend(rig.ID,q[n],deploy)
                else:
                    for n in rig.NAMES:
                        if n.startswith('wing_'):q[n]=rig.ID
                keys.append((duration*t,tr,q))
            out.append((name,keys))
        return out
    def projection_metrics(self):
        """Three actual source-mask projections of generated geometry.
        This is geometric comparison, not semantic/photometric/visual proof.
        """
        def raster(panels,src):
            mask=src[1];h,w=mask.shape
            canvas=Image.new("1",(w,h));draw=ImageDraw.Draw(canvas)
            for p,t in panels:
                for f in t:draw.polygon([tuple(v) for v in p[f]],fill=1)
            candidate=np.asarray(canvas,dtype=bool)
            inter=int(np.count_nonzero(candidate&mask));union=int(np.count_nonzero(candidate|mask))
            lab,count=nd.label(candidate);counts=np.bincount(lab.ravel());area=int(candidate.sum())
            major=sum(int(x)>max(10,area//200) for x in counts[1:])
            return {"iou":inter/max(1,union),"precision":inter/max(1,area),"recall":inter/max(1,int(mask.sum())),
                    "major_candidate_components":major,"candidate_pixels":area,"source_pixels":int(mask.sum())}
        side=[];front=[];dorsal=[]
        glide=next(keys for name,keys in self.clips() if name=="Fly_Glide")[0]
        _,tr,q=glide;gp={};gq={}
        for name in rig.NAMES:
            parent=rig.PARENT[name];off=self.rest[name]-(self.rest[parent] if parent else np.zeros(3))
            if parent:
                gp[name]=gp[parent]+rig.qrot(gq[parent],tuple(off));gq[name]=rig.qmul(gq[parent],q[name])
            else:gp[name]=np.array(tr)+off;gq[name]=q[name]
        h,w=self.d[1].shape;sx=1.218/(w-1);sz=.80/(h-1)
        for name,p,t,n,ids,ww,uv,mat,col in self.parts:
            side.append((np.c_[self.side_x(p[:,2]),self.side_y(p[:,1])],t))
            fx,fy=self.front_xy(p);front.append((np.c_[fx,fy],t))
            local=p+self.morph_targets.get(name,(np.zeros_like(p),None))[0]
            world=np.zeros_like(local)
            for bone_i in np.unique(ids):
                bone=rig.NAMES[int(bone_i)];wgt=np.sum(ww*(ids==bone_i),axis=1);ii=np.flatnonzero(wgt>0)
                if len(ii):
                    a=local[ii]-self.rest[bone]
                    # rigid world rotation applied to all nonzero weights
                    rot=np.stack([rig.qrot(gq[bone],v) for v in np.eye(3)],axis=1)
                    world[ii]+=(a@rot.T+gp[bone])*wgt[ii,None]
            dorsal.append((np.c_[w*.5+world[:,0]/sx,.32*h-(world[:,2]-.12)/sz],t))
        return {"side_folded":raster(side,self.s),"front_folded":raster(front,self.f),"dorsal_deployed":raster(dorsal,self.d),
                "source_mask_geometry_only":True,"hidden_surface_verified":False}

    def write(self,path):
        j={'asset':{'version':'2.0','generator':'Sea Ledger source-bound galliform silhouette loft'},'scene':0,'scenes':[{'nodes':[0]}],
           'nodes':[{'name':'Turkey','children':[1]}],'meshes':[],'materials':[],'skins':[],'animations':[],'accessors':[],'bufferViews':[],'buffers':[{}],'images':[],'textures':[],'samplers':[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}]}
        data=bytearray()
        def view(buf,target=None):
            while len(data)%4:data.append(0)
            i=len(j['bufferViews']);rec={'buffer':0,'byteOffset':len(data),'byteLength':len(buf)}
            if target:rec['target']=target
            j['bufferViews'].append(rec);data.extend(buf);return i
        def acc(a,ctype,typ,target=None):
            a=np.ascontiguousarray(a);i=len(j['accessors']);d={'bufferView':view(a.tobytes(),target),'componentType':ctype,'count':len(a),'type':typ}
            if typ=='VEC3' or (typ=='SCALAR' and ctype==5126):d.update(min=np.atleast_1d(a.min(0)).tolist(),max=np.atleast_1d(a.max(0)).tolist())
            j['accessors'].append(d);return i
        def img(a):
            i=len(j['images']);j['images'].append({'bufferView':view(imagebytes(a)),'mimeType':'image/jpeg'});j['textures'].append({'source':i,'sampler':0});return i
        j['materials']=[{'name':'source projected plumage and skin','pbrMetallicRoughness':{'metallicFactor':0,'roughnessFactor':.78}}]
        for name,tex in [('source baked continuous loft texture',self.atlas),('source folded side',self.s[0]),('source front anatomy',self.f[0]),('source dorsal tail',self.d[0])]:
            j['materials'].append({'name':name,'pbrMetallicRoughness':{'baseColorTexture':{'index':img(tex)},'metallicFactor':0,'roughnessFactor':.78}})
        for n in rig.NAMES:
            p=rig.PARENT[n];off=self.rest[n]-(self.rest[p] if p else np.zeros(3))
            k=len(j['nodes']);j['nodes'].append({'name':n,'translation':off.tolist()})
            if p:j['nodes'][1+rig.NAMES.index(p)].setdefault('children',[]).append(k)
        ib=[]
        for n in rig.NAMES:
            a=np.eye(4,dtype=np.float32);a[:3,3]=-self.rest[n];ib.append(a.T)
        j['skins']=[{'joints':list(range(1,len(rig.NAMES)+1)),'skeleton':1,'inverseBindMatrices':acc(np.array(ib,np.float32).reshape(-1,16),5126,'MAT4')}]
        # Combine identical material/skin primitives: four material draws,
        # keep separate joint weights and no arbitrary disconnected runtime nodes.
        batches=[];morph_batches={}
        for material in sorted(set(x[7] for x in self.parts)):
            group=[x for x in self.parts if x[7]==material];offset=0;indices=[]
            for x in group:indices.append(x[2]+offset);offset+=len(x[1])
            cat=lambda i:np.concatenate([x[i] for x in group],axis=0)
            batch_name='Turkey_'+str(material)
            batches.append((batch_name,cat(1),np.concatenate(indices),cat(3),cat(4),cat(5),cat(6) if group[0][6] is not None else None,material,cat(8) if group[0][8] is not None else None))
            if any(x[0] in self.morph_targets for x in group):
                a,b=[],[]
                for x in group:
                    dp,dn=self.morph_targets.get(x[0],(np.zeros_like(x[1]),np.zeros_like(x[3])))
                    a.append(dp);b.append(dn)
                morph_batches[batch_name]=(np.concatenate(a),np.concatenate(b))
        morph_nodes=[]
        for name,p,t,n,ids,w,uv,mat,col in batches:
            attr={'POSITION':acc(p.astype('<f4'),5126,'VEC3',34962),'NORMAL':acc(n.astype('<f4'),5126,'VEC3',34962),
                  'JOINTS_0':acc(ids.astype('<u2'),5123,'VEC4',34962),'WEIGHTS_0':acc(w.astype('<f4'),5126,'VEC4',34962)}
            if uv is not None:attr['TEXCOORD_0']=acc(uv.astype('<f4'),5126,'VEC2',34962)
            if col is not None:attr['COLOR_0']=acc(col.astype('<f4'),5126,'VEC4',34962)
            mesh=len(j['meshes']);primitive={'attributes':attr,'indices':acc(t.reshape(-1).astype('<u4'),5125,'SCALAR',34963),'material':mat};rec={'name':name,'primitives':[primitive]}
            if name in morph_batches:
                dp,dn=morph_batches[name];primitive['targets']=[{'POSITION':acc(dp.astype('<f4'),5126,'VEC3',34962),'NORMAL':acc(dn.astype('<f4'),5126,'VEC3',34962)}]
                rec.update(weights=[0.],extras={'targetNames':['Deployed_Wing_Source']})
            j['meshes'].append(rec)
            i=len(j['nodes']);j['nodes'].append({'name':name,'mesh':mesh,'skin':0});j['nodes'][0]['children'].append(i)
            if name in morph_batches:morph_nodes.append(i)
        clips=self.clips()
        dynamic={n for _,keys in clips for k in keys for n in rig.NAMES if np.linalg.norm(np.asarray(k[2][n])-np.asarray(rig.ID))>1e-7}
        for name,keys in clips:
            anim={'name':name,'samplers':[],'channels':[]};times=acc(np.array([k[0] for k in keys],'<f4'),5126,'SCALAR')
            def channel(values,node,path,typ):
                idx=len(anim['samplers']);anim['samplers'].append({'input':times,'output':acc(np.array(values,'<f4'),5126,typ),'interpolation':'LINEAR'})
                anim['channels'].append({'sampler':idx,'target':{'node':node,'path':path}})
            channel([np.array(k[1])+self.rest['root'] for k in keys],1,'translation','VEC3')
            for i,n in enumerate(rig.NAMES):
                vals=[k[2][n] for k in keys]
                if n in dynamic:channel(vals,i+1,'rotation','VEC4')
            if morph_nodes:
                duration=keys[-1][0]
                def weight(t):
                    if name in ('Fly_Flap','Fly_Glide'):return 1.
                    if name in ('Fly_Takeoff','Flee_Start'):return rig.smooth(t/duration)
                    if name=='Fly_Land':return 1-rig.smooth(t/duration)
                    return 0.
                for node in morph_nodes:channel([weight(k[0]) for k in keys],node,'weights','SCALAR')
            j['animations'].append(anim)
        while len(data)%4:data.append(0)
        j['buffers'][0]['byteLength']=len(data)
        doc=json.dumps(j,separators=(',',':')).encode();doc+=b' '*((-len(doc))%4)
        with path.open('xb') as f:f.write(struct.pack('<III',0x46546C67,2,12+8+len(doc)+8+len(data)));f.write(struct.pack('<I4s',len(doc),b'JSON'));f.write(doc);f.write(struct.pack('<I4s',len(data),b'BIN\x00'));f.write(data)
        return {'file':path.name,'sha256':sha(path),'bytes':path.stat().st_size,'triangles':sum(len(x[2]) for x in self.parts),'joints':len(rig.NAMES),'clips':list(rig.CLIPS),'parts':len(self.parts),'material_batches':len(batches),'dorsal_corrective_feathers':26,'dorsal_corrective_tail_feathers':14,'dorsal_continuous_roots':2,'dorsal_weighted_atlas_fraction':self.dorsal_weighted_atlas_fraction,'dorsal_morph_count':len(morph_nodes),'loft_sections':self.sections,'motion_recipe_attempts':self.motion_attempts}
def gait_identity(path):
    """Hash exact rest rig, leg primitive, and Walk/Run bone track bytes.
    A dorsal-only changed recipe can reuse prior native *contact* evidence
    only when those actual binary inputs and the original source match.
    """
    raw=path.read_bytes();size=struct.unpack_from("<I",raw,12)[0];doc=json.loads(raw[20:20+size]);base=20+size+8
    def rec(i):
        a=doc["accessors"][i];v=doc["bufferViews"][a["bufferView"]]
        if v.get("byteStride") or a.get("byteOffset",0):raise ValueError("gait identity requires tightly packed exact accessors")
        off=base+v.get("byteOffset",0);b=raw[off:off+v["byteLength"]]
        return {"type":a["type"],"count":a["count"],"component":a["componentType"],"sha256":hashlib.sha256(b).hexdigest()}
    skin=doc["skins"][0];nodes=doc["nodes"];joints=skin["joints"]
    skeleton=[{"name":nodes[k]["name"],"translation":nodes[k].get("translation"),"children":[nodes[x]["name"] for x in nodes[k].get("children",[]) if x in joints]} for k in joints]
    legs=next(m for m in doc["meshes"] if m["name"]=="Turkey_3")["primitives"][0]
    leg_records={k:rec(legs["attributes"][k]) for k in ("POSITION","NORMAL","JOINTS_0","WEIGHTS_0")};leg_records["indices"]=rec(legs["indices"])
    clips={}
    for anim in doc["animations"]:
        if anim["name"] not in ("Walk","Run"):continue
        rows={}
        for ch in anim["channels"]:
            target=ch["target"]
            if target["path"] not in ("translation","rotation"):continue
            s=anim["samplers"][ch["sampler"]]
            rows[nodes[target["node"]]["name"]+":"+target["path"]]={"input":rec(s["input"]),"output":rec(s["output"]),"mode":s["interpolation"]}
        clips[anim["name"]]=rows
    key={"rig":skeleton,"bind":rec(skin["inverseBindMatrices"]),"leg":leg_records,"clips":clips}
    return hashlib.sha256(json.dumps(key,sort_keys=True,separators=(",",":")).encode()).hexdigest()

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--reference',type=Path,required=True);p.add_argument('--reference-sha256',required=True);p.add_argument('--output',type=Path,required=True)
    a=p.parse_args();views=read_source(a.reference,a.reference_sha256)
    a.output.mkdir(parents=True,exist_ok=False);rows=[]
    for lod in ('pc','mobile'):
        m=Turkey(views,lod);m.body();m.limbs();m.corrective_dorsal_morph();path=a.output/('turkey.glb' if lod=='pc' else 'turkey_mobile.glb')
        out=m.write(path);out['gait_identity']=gait_identity(path)
        # Exact prior actual Godot4.3 measurement is tied to the same original
        # AND baseline generated GLB bytes, not just species or an example.
        obs_path=Path(__file__).with_name('turkey_motion_observation.json')
        if obs_path.is_file():
            obs=json.loads(obs_path.read_text())
            base=obs.get('baseline',{}).get(lod,{})
            if (obs.get('source_sha256')==a.reference_sha256 and obs.get('engine')=='4.3.stable.official.77dcf97d8'
                and (base.get('sha256')==out['sha256'] or base.get('gait_identity')==out['gait_identity']) and obs.get('sample_hz')==60):
                causes={k:v for k,v in base.get('gait',{}).items() if k in ('Walk','Run') and (v['min_toe_y_m']<-.0005 or v['max_adjacent_stance_slide_m']>.003)}
                if causes:
                    before=a.output/'before_motion_repair';before.mkdir(exist_ok=True)
                    pre_sha=out['sha256'];pre_gait=out['gait_identity'];path.rename(before/path.name)
                    m.native_contact_observation=causes
                    out=m.write(path);out['gait_identity']=gait_identity(path);out['pre_repair_sha256']=pre_sha;out['pre_repair_gait_identity']=pre_gait;out['native_contact_observation_sha256']=sha(obs_path)
                    out['repair_scope']='MOTION_KEYS_ONLY_NO_GEOMETRY_REBAKE'
                    out['repair_scope']='MOTION_KEYS_ONLY_NO_GEOMETRY_REBAKE'
                    post=obs.get('post_repair',{}).get(lod,{})
                    if post.get('sha256')==out['sha256'] or post.get('gait_identity')==out['gait_identity']:
                        out['native_4_3_post_repair']=post['gait'];out['native_motion_result']='NATIVE_CONTACT_REMAINS_HOLD'
                        out['native_motion_evidence_scope']='EXACT_RIG_LEG_GEOMETRY_AND_GAIT_TRACKS_ONLY'
                    else:out['native_motion_result']='NATIVE_RECHECK_REQUIRED'
        out['source_projection_metrics']=m.projection_metrics();out['lod']=lod;rows.append(out)
    manifest={'schema':'sea-ledger-turkey-source-mesh-v1','status':'REVIEW_HOLD','species':'turkey','source_sha256':sha(a.reference),'source_panels':[{'bbox':v[2],'foreground_pixels':v[3]} for v in views],
              'outputs':rows,'geometry_produced':True,'hidden_surface_status':'SYMMETRICAL_INFERENCE_HOLD','source_semantics_verified':False,'native_render_verified':False,'visual_approval':False,'production_activation':False}
    with (a.output/'manifest.json').open('x') as f:json.dump(manifest,f,indent=2)
    print(json.dumps(manifest,indent=2))
if __name__=='__main__':main()

