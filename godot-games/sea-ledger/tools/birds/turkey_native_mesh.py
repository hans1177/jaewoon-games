#!/usr/bin/env python3
"""Source-bound Godot turkey candidate: measured silhouette loft and projected plumage.
Uses exact separate components, independent galliform rig, folded-wing bind pose.
No asset activation, hidden surfaces inferred, source/native visual approval separate.
"""
import argparse, hashlib, io, json, math, struct
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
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
        self.s,self.f,self.d=views;self.mobile=lod=='mobile';self.parts=[];self.native_contact_observation=None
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
        wa=np.abs(np.sin(ang))**4+.08;wb=np.maximum(np.cos(ang),0)**4+.025
        self.atlas=(a*wa[...,None]+b*wb[...,None])/(wa+wb)[...,None]
        self.add('Source silhouette loft, continuous torso neck head',p,t,self.body_weights(p),uv,1)
        self.sections=count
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
    def chain_tube(self,name,ns,radii,rad=10,steps=3):
        # One continuous watertight skin per leg/digit, with smooth weights
        # across bends. No duplicate capped segment edges at the hock.
        pp=[self.rest[n] for n in ns];points=[];rads=[];weights=[];ids=[]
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
            f=i/count;c=a+(b-a)*f+n*profile*np.sin(np.pi*f)
            r=width*np.sin(np.pi*f)**.55
            for j in range(rad):
                q=2*np.pi*j/rad;pt=c+e*np.cos(q)*r+n*np.sin(q)*.0035*np.sin(np.pi*f)
                p.append(pt)
        k0=len(p);p.append(a);k1=len(p);p.append(b)
        for i in range(count-2):
            for j in range(rad):
                a0=i*rad+j;b0=i*rad+(j+1)%rad;c0=a0+rad;d0=b0+rad;t.extend([(a0,b0,c0),(b0,d0,c0)])
        for j in range(rad):t.extend([(k0,(j+1)%rad,j),(k1,(count-2)*rad+j,(count-2)*rad+(j+1)%rad)])
        p=np.array(p);t=np.array(t)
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
                self.chain_tube('continuous digit %d '%k+lab,ns,[.008,.005,.003],rad=8,steps=2)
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
            a=a+np.array([0,.022*np.sin((k+.5)/14*np.pi),0]);b=np.array([x*.075,.342+.043*np.sin((k+.5)/14*np.pi),-.461+.025*abs(x)])
            uv=(wd*(.50+x*.045),hd*.60,wd*(.50+x*.10),hd*.98,7)
            self.vane(n,a,b,.021,n,source='dorsal',profile=.004,uvline=uv)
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
        batches=[]
        for material in sorted(set(x[7] for x in self.parts)):
            group=[x for x in self.parts if x[7]==material];offset=0;indices=[]
            for x in group:indices.append(x[2]+offset);offset+=len(x[1])
            cat=lambda i:np.concatenate([x[i] for x in group],axis=0)
            batches.append(('Turkey_'+str(material),cat(1),np.concatenate(indices),cat(3),cat(4),cat(5),cat(6) if group[0][6] is not None else None,material,cat(8) if group[0][8] is not None else None))
        for name,p,t,n,ids,w,uv,mat,col in batches:
            attr={'POSITION':acc(p.astype('<f4'),5126,'VEC3',34962),'NORMAL':acc(n.astype('<f4'),5126,'VEC3',34962),
                  'JOINTS_0':acc(ids.astype('<u2'),5123,'VEC4',34962),'WEIGHTS_0':acc(w.astype('<f4'),5126,'VEC4',34962)}
            if uv is not None:attr['TEXCOORD_0']=acc(uv.astype('<f4'),5126,'VEC2',34962)
            if col is not None:attr['COLOR_0']=acc(col.astype('<f4'),5126,'VEC4',34962)
            mesh=len(j['meshes']);j['meshes'].append({'name':name,'primitives':[{'attributes':attr,'indices':acc(t.reshape(-1).astype('<u4'),5125,'SCALAR',34963),'material':mat}]})
            i=len(j['nodes']);j['nodes'].append({'name':name,'mesh':mesh,'skin':0});j['nodes'][0]['children'].append(i)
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
            j['animations'].append(anim)
        while len(data)%4:data.append(0)
        j['buffers'][0]['byteLength']=len(data)
        doc=json.dumps(j,separators=(',',':')).encode();doc+=b' '*((-len(doc))%4)
        with path.open('xb') as f:f.write(struct.pack('<III',0x46546C67,2,12+8+len(doc)+8+len(data)));f.write(struct.pack('<I4s',len(doc),b'JSON'));f.write(doc);f.write(struct.pack('<I4s',len(data),b'BIN\x00'));f.write(data)
        return {'file':path.name,'sha256':sha(path),'bytes':path.stat().st_size,'triangles':sum(len(x[2]) for x in self.parts),'joints':len(rig.NAMES),'clips':list(rig.CLIPS),'parts':len(self.parts),'material_batches':len(batches),'loft_sections':self.sections,'motion_recipe_attempts':self.motion_attempts}
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--reference',type=Path,required=True);p.add_argument('--reference-sha256',required=True);p.add_argument('--output',type=Path,required=True)
    a=p.parse_args();views=read_source(a.reference,a.reference_sha256)
    a.output.mkdir(parents=True,exist_ok=False);rows=[]
    for lod in ('pc','mobile'):
        m=Turkey(views,lod);m.body();m.limbs();path=a.output/('turkey.glb' if lod=='pc' else 'turkey_mobile.glb')
        out=m.write(path)
        # Exact prior actual Godot4.3 measurement is tied to the same original
        # AND baseline generated GLB bytes, not just species or an example.
        obs_path=Path(__file__).with_name('turkey_motion_observation.json')
        if obs_path.is_file():
            obs=json.loads(obs_path.read_text())
            base=obs.get('baseline',{}).get(lod,{})
            if (obs.get('source_sha256')==a.reference_sha256 and obs.get('engine')=='4.3.stable.official.77dcf97d8'
                and base.get('sha256')==out['sha256'] and obs.get('sample_hz')==60):
                causes={k:v for k,v in base.get('gait',{}).items() if k in ('Walk','Run') and (v['min_toe_y_m']<-.0005 or v['max_adjacent_stance_slide_m']>.003)}
                if causes:
                    before=a.output/'before_motion_repair';before.mkdir(exist_ok=True)
                    path.rename(before/path.name)
                    m.native_contact_observation=causes
                    out=m.write(path);out['pre_repair_sha256']=base['sha256'];out['native_contact_observation_sha256']=sha(obs_path)
                    out['repair_scope']='MOTION_KEYS_ONLY_NO_GEOMETRY_REBAKE'
                    post=obs.get('post_repair',{}).get(lod,{})
                    if post.get('sha256')==out['sha256']:
                        out['native_4_3_post_repair']=post['gait'];out['native_motion_result']='NATIVE_CONTACT_REMAINS_HOLD';out['observed_visual_hold']='FOLDED_FEATHER_PLATES_DO_NOT_FULLY_DEPLOY_DORSAL_SOURCE_MORPH_REQUIRED'
                    else:out['native_motion_result']='NATIVE_RECHECK_REQUIRED'
        out['lod']=lod;rows.append(out)
    manifest={'schema':'sea-ledger-turkey-source-mesh-v1','status':'REVIEW_HOLD','species':'turkey','source_sha256':sha(a.reference),'source_panels':[{'bbox':v[2],'foreground_pixels':v[3]} for v in views],
              'outputs':rows,'geometry_produced':True,'hidden_surface_status':'SYMMETRICAL_INFERENCE_HOLD','source_semantics_verified':False,'native_render_verified':False,'visual_approval':False,'production_activation':False}
    with (a.output/'manifest.json').open('x') as f:json.dump(manifest,f,indent=2)
    print(json.dumps(manifest,indent=2))
if __name__=='__main__':main()
