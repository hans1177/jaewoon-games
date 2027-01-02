#!/usr/bin/env python3
"""Vibe concept-backed garment Baker: exact male merchant or female voyager.
Reuse original rig, UVs and authored weights; emit only scoped replacement
pieces. Original body GLB is never overwritten."""
import argparse,copy,hashlib,json,struct
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt,gaussian_filter
from scipy.spatial import cKDTree
BASE_SHA='072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661'
REFERENCE_SHA='c04a7476c781c1ed770a23cf41950e9d767f85d37aa154d0ed0a0be23a8c20db'
DIFFUSE_SHA={'doublet':'93fa65cd8231f2b9298f84eaa9c3110fc35075f4a59932b250974b159dadbc80','coat_skirt':'24c4b98b3960a07bff6e2413f6cc86c6242d45766cfae94b34b845dc8d22fc2a'}
FEMALE_SHA='ed31c3eed56d67137a81ccaf33b565daf9f7e933cb2cf0dffbe1e35cdccabcc3'
FEMALE_DIFFUSE_SHA={'doublet_f_linen':'08858b6035b87df4e5dd083963f9790969bbd48c8207bbaf4715cecd51cb1462','jerkin_f':'f3e9065cc4fb60607f218a42d7f7db543c31ae8ea1190c1a628ca1a0a31ae0fe','jerkin_skirt_f':'6bc759dfd309a988213bd47d92f9d6c40646a0ff0b227bdfc08e659726d9a47a'}
MALE_PARTS=[('doublet','merchant_jacket'),('coat_skirt','merchant_peplum_skirt'),('buttons','merchant_buttons'),('belt','merchant_belt'),('buckle','merchant_buckle'),('pouch','merchant_pouch')]
FEMALE_PARTS=[('doublet','voyager_blouse'),('jerkin','voyager_jacket'),('jerkin_skirt','voyager_panel_skirt'),('buttons','voyager_buttons'),('belt','voyager_belt'),('buckle','voyager_buckle'),('pouch','voyager_pouch')]
FEMALE_TEX={'doublet':'doublet_f_linen','jerkin':'jerkin_f','jerkin_skirt':'jerkin_skirt_f'}
DETAIL=False
FIT=False
PREVIOUS_RECEIPTS={'male_merchant':'cf9d695718a1801926462c0f0bd19756ef4ba3138833bbfd63558855a3d36374','female_voyager':'3998da95279fde0a8c10da33c3c1cc8f74bcd718a4cd0c3539fd15adf5d9c0e7'}
NORMAL_SHA={'doublet':'a0e60a81d68c3f2027fae215b7091e7db77bdba261573780818e52980e5a1a08','coat_skirt':'e88ce2a7e8c26bc93df275eb031ba29087e41714db24f57573e5591c532abcf8','doublet_f_linen':'1233c25d9d5d4bfed4ce90cf468c34806cdf691249c558a5124517a2d4bb1071','jerkin_f':'e41b2652d2fb744dc627dd40506e86835838143bf40ce49f5906657e30ef2b7f','jerkin_skirt_f':'60818b5765fd3e131871b607fba66410a9094d9781a7990da3872d150db19f43'}
DOCK_PARTS=[('shirt','dockhand_shirt'),('jerkin','dockhand_vest'),('jerkin_skirt','dockhand_hem_skirt'),('wide','dockhand_trousers'),('sash','dockhand_sash'),('buttons','dockhand_toggles'),('pouch','dockhand_pouch')]
DOCK_TEX={'shirt':'shirt_m_linen','jerkin':'jerkin_m','jerkin_skirt':'jerkin_skirt_m','wide':'wide_m_linen'}
DOCK_UV={'dockhand_shirt':((-.0202600006,-.0172350202),(.9734066129,.9664917588)),
 'dockhand_vest':((-.0579400063,-7.0774002075),(.1232759953,.1241372600)),
 'dockhand_hem_skirt':((-.1659180820,-.8535983562),(.1435016990,.5266461968)),
 'dockhand_trousers':((-.0247900020,.3482075036),(.9527620673,1.4981611967))}
DOCK_DIFFUSE_SHA={'jerkin_m':'eb41931ca34219bb6780d72fd31904b03088fc6810d76b382b8ea9a56eac8ceb','jerkin_skirt_m':'3f7bbb362f137ddd4aa6224758dd6cc10e85bb94228a3bce4e888fe5b901a3dc','shirt_m_linen':'5574fa99d9e2775754df7ef369d71f49b0faa379765037f384696d8928109a4a','wide_m_linen':'339ab261a5cdcf5c94300f60caa22e5a11cdb0b68eadfeb0244e13b2f0bfebf6'}
DOCK_NORMAL_ROUGH_SHA={'jerkin_m_nor.jpg':'49a62dfab0c0038dfd3ff5aebfed117e06c2c675a2440556aff954f1adbe10c8','jerkin_m_rou.jpg':'42dff90798a230bf2a8d13d0662d7cc386171c58f26fec6e37309a16efa501d1','jerkin_skirt_m_nor.jpg':'5892d2ae783c9c38892dc27900bac92df10605a78b2b898f038a42c2ddf46c43','jerkin_skirt_m_rou.jpg':'387361781377e25fef3d5014a67a41d1119fc3017bb58e47fc41ed300fdab951','shirt_m_linen_nor.jpg':'3b67769258038dd4aaf5237e26d039a9a519d5ea87bc8a9cf96832497b1c643c','shirt_m_linen_rou.jpg':'d81246d8063baf7efa80814995000945b77f2bb4048039cf038af00819ae34f5','wide_m_linen_nor.jpg':'a340e96dd8833d0754a78d1626982a1a3e117d170fe7e0819fa5b4a74b18d60e','wide_m_linen_rou.jpg':'088365407621a4513e1135c3b48cec201c436e3d91b6f6172ba6ee578a71ca0e'}
# Measured median RGB on approved rightmost character, exclusive xyxy crops.
DOCK_PALETTE={'vest':([1312,185,1342,218],[168,101,46]),'vest_lower':([1350,351,1370,377],[166,96,40]),'linen_shadow':([1163,218,1193,263],[152,127,114]),'linen_lit':([1390,260,1407,287],[208,163,123]),'trousers':([1166,635,1200,671],[73,56,48]),'patch':([1192,538,1221,572],[127,89,65]),'cord':([1327,391,1342,431],[112,79,51])}
TYPES={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}
WIDTH={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
def shape(name,v):
    q=v.copy();x,y,z=v.T
    if name=='merchant_jacket':
        # More defined upper sleeve volume, no change to forearm or wrist.
        k=smooth((abs(x)-.155)/.075)*(1-smooth((abs(x)-.32)/.12))*smooth((y-1.19)/.14)
        q[:,0]+=np.sign(x)*.013*k
        q[:,2]=.055+(z-.055)*(1+.24*k)
    elif name=='merchant_peplum_skirt':
        k=np.clip((1.0608203-y)/(1.0608203-.47742915),0,1)
        q[:,1]=1.0608203-(1.0608203-y)*.47
        q[:,0]=x*(.89-.08*k);q[:,2]=.025+(z-.025)*(.90-.04*k)
    elif name=='merchant_buttons':
        q[:,2]+=.017
    elif name in ('merchant_belt','merchant_buckle','merchant_pouch'):
        q[:,0]=x*.91;q[:,2]=.025+(z-.025)*.91
    elif name=='voyager_blouse':
        k=smooth((abs(x)-.145)/.055)*(1-smooth((abs(x)-.34)/.085))*smooth((y-.91)/.19)
        q[:,0]+=np.sign(x)*.006*k;q[:,2]=.045+(z-.045)*(1+.40*k)
        q[:,1]+=np.clip(y-1.12,-.10,.12)*.21*k
    elif name=='voyager_jacket':
        k=smooth((y-1.23)/.10);q[:,0]=x*(1+.035*k)
    elif name=='voyager_panel_skirt':
        k=np.clip((.9553124-y)/(.9553124-.6260389),0,1);q[:,1]=.9553124-(.9553124-y)*1.18
        q[:,0]=x*(1+.04*k);q[:,2]=.025+(z-.025)*(1+.025*k)
    elif name=='voyager_buttons':q[:,2]+=.012
    elif name in ('voyager_belt','voyager_buckle','voyager_pouch'):
        q[:,0]=x*.95;q[:,2]=.025+(z-.025)*.95
    elif name=='dockhand_shirt':
        # Actual male rig arm centerline and original fitted doublet radial
        # 90th-percentile envelope. Only sleeve excess above a 2mm cloth
        # allowance is fitted; the original wrist cover and torso remain.
        ax=abs(x);v0=v.copy();v0[:,0]=ax
        arm=np.array([[.188175,1.39981,.0214175],[.35528625,1.20819875,.01922625],[.4882475,1.08174875,.20683]])
        points=[];times=[];radii=[]
        for ii in (0,1):
            a,b=arm[ii:ii+2];d=b-a;t=np.clip((v0-a)@d/(d@d),0,1)
            c=a+t[:,None]*d;points.append(c);times.append(t+ii);radii.append(np.linalg.norm(v0-c,axis=1))
        which=np.argmin(np.stack(radii),axis=0);idx=np.arange(len(v));c=np.stack(points)[which,idx];t=np.stack(times)[which,idx];rad=np.stack(radii)[which,idx]
        limit=np.interp(t,[.125,.375,.625,.875,1.125,1.375,1.625,1.875],[.089,.0847,.0747,.0648,.0576,.0497,.042,.0369])+.002
        fit=np.minimum(np.maximum(rad-limit,0)*.70,.012)*smooth((ax-.18)/.055)
        q0=v0-(v0-c)*np.divide(fit,np.maximum(rad,1e-8))[:,None];q0[:,0]*=np.sign(x);q=q0
        # Turn-back cuff and compression folds only over the actual sleeve.
        d=.008*smooth((ax-.39)/.12);q[:,0]-=np.sign(x)*d;q[:,1]+=.82*d;q[:,2]-=.90*d
        roll=smooth((ax-.433)/.032)*(1-smooth((ax-.495)/.02))
        cy=1.1+.82*d;cz=.178-.90*d
        q[:,1]=cy+(q[:,1]-cy)*(1+.075*roll)
        q[:,2]=cz+(q[:,2]-cz)*(1+.075*roll)
        elbow=smooth((ax-.27)/.065)*(1-smooth((ax-.43)/.045))
        wrinkle=.018*np.sin(ax*103+(y-1.20)*12)*elbow
        q[:,2]=cz+(q[:,2]-cz)*(1+wrinkle)
        q[:,1]=cy+(q[:,1]-cy)*(1+.55*wrinkle)
        # Exact source torso has no naked skin below y=1.44; seat the cream
        # shirt beneath the sleeveless vest instead of compressing the outer.
        torso=(1-smooth((ax-.142)/.065))*smooth((y-.96)/.09)*(1-smooth((y-1.40)/.048))
        q[:,0]*=(1-.035*torso);q[:,2]=.025+(q[:,2]-.025)*(1-.07*torso)
    elif name=='dockhand_vest':
        # Exact original sleeveless vest already fits the torso. Keep the
        # shoulder/chest dimensions and remove only lower excess.
        low=1-smooth((y-1.015)/.31)
        q[:,0]=x;q[:,2]=z
        q[:,1]+=.003*np.sin(x*70)*(1-smooth((y-1.0)/.045))
    elif name=='dockhand_hem_skirt':
        k=np.clip((1.0608203-y)/(1.0608203-.7071027),0,1)
        q[:,1]=1.0608203-(1.0608203-y)*.86+.003*np.sin(x*73)*k*k
        q[:,0]=x*(.995-.12*k);q[:,2]=.025+(z-.025)*(.995-.10*k)
    elif name=='dockhand_trousers':
        # Exact rig hip/knee/ankle centers, with original hose vs wide
        # lower-leg extents as the fit envelope. Keep the thigh rise.
        cx=np.interp(y,[.07253,.50742,.93352],[.19636,.15253,.10977])*np.sign(x)*smooth(abs(x)/.055)
        cz=np.interp(y,[.07253,.50742,.93352],[.01892,.03075,-.00383])
        calf=1-smooth((y-.34)/.31);cuff=1-smooth((y-.16)/.16)
        q[:,0]=cx+(x-cx)*(1-.16*calf-.035*cuff)
        q[:,2]=cz+(z-cz)*(1-.15*calf-.03*cuff)
        q[:,1]+=.038*cuff
        pleat=smooth((y-.24)/.12)*(1-smooth((y-.55)/.13))
        wav=.012*np.cos(y*65+x*21)*pleat
        q[:,0]=cx+(q[:,0]-cx)*(1+wav);q[:,2]=cz+(q[:,2]-cz)*(1+wav)
    elif name=='dockhand_sash':
        # Actual waist extents source: underlying vest/hem x +/- .172,
        # z -.112.. .167; original sash x +/- .198, z -.133.. .203.
        # Reduce only the band to approximately 8-14mm clearance.
        band=smooth((y-.975)/.045)
        q[:,1]=y+(1.06-y)*.73*band
        tail=1-smooth((y-.94)/.045)
        q[:,0]=x*(1-.085*band)+(0.113-x)*.58*tail
        factor=np.where(z<.025,.925,.875)
        q[:,2]=.025+(z-.025)*(1+(factor-1)*band)
    elif name=='dockhand_toggles':
        q[:,0]=x*1.65;q[:,2]+=.012
    elif name=='dockhand_pouch':
        q[:,0]=x*1.06;q[:,2]+=.009
    if DETAIL:
        if name in ('merchant_collar','voyager_collar'):
            base=1.4531051 if name=='merchant_collar' else 1.3198133
            k=np.clip((y-base)/.0815,0,1)
            # Reduce the excessive standing ruff without moving the sewn base.
            q[:,1]=base+(y-base)*.68
            q[:,0]=x*(1-.11*k)
            q[:,2]=z-np.maximum(z-.105,0)*(.14+.16*k)
        elif name in ('merchant_jacket','voyager_blouse'):
            # Ease the upper sleeve inflation into the unmodified elbow/cuff.
            k=smooth((abs(x)-.15)/.08)*(1-smooth((abs(x)-.30)/.11))
            q[:,2]=z+(q[:,2]-z)*(.88+.12*k)
            q[:,0]=x+(q[:,0]-x)*.90
        elif name in ('merchant_peplum_skirt','voyager_panel_skirt'):
            # Smooth the panel fall; retain shape at the belt and split edge.
            top=1.0608203 if name=='merchant_peplum_skirt' else .9553124
            k=np.clip((top-y)/(.5834 if name=='merchant_peplum_skirt' else .3293),0,1)
            q[:,0]*=1-.025*smooth(k)
            q[:,2]=.025+(q[:,2]-.025)*(1-.02*smooth(k))
    return q
def norm_xform(name,v,n):
    # Local inverse-transpose of the geometry warp, retain authored smooth normals.
    e=1e-4;J=np.stack([(shape(name,v+np.eye(3)[i]*e)-shape(name,v-np.eye(3)[i]*e))/(2*e) for i in range(3)],axis=-1)
    out=np.einsum('nij,nj->ni',np.linalg.inv(J).transpose(0,2,1),n)
    return out/np.maximum(np.linalg.norm(out,axis=1,keepdims=True),1e-9)
def closest_surface(points,vertices,faces,normals):
    """Signed nearest sampled triangle surface, after existing garment_fit method.
    This is a fitting reference, not an exhaustive collision claim."""
    tri=vertices[faces]
    N=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])
    N/=np.maximum(np.linalg.norm(N,axis=-1,keepdims=True),1e-10)
    nv=normals[faces].mean(1);N*=np.where(np.sum(N*nv,axis=-1,keepdims=True)<0,-1,1)
    idx=cKDTree(tri.mean(1)).query(points,k=min(24,len(tri)))[1]
    T=tri[idx];P=points[:,None,:];A,B,C=T[:,:,0],T[:,:,1],T[:,:,2];AB=B-A;AC=C-A;AP=P-A
    aa=np.sum(AB*AB,axis=-1);bb=np.sum(AB*AC,axis=-1);cc=np.sum(AC*AC,axis=-1);da=np.sum(AP*AB,axis=-1);db=np.sum(AP*AC,axis=-1);div=np.maximum(aa*cc-bb*bb,1e-16)
    u=(da*cc-db*bb)/div;v=(db*aa-da*bb)/div;Q=A+u[:,:,None]*AB+v[:,:,None]*AC
    d2=np.sum((P-Q)**2,axis=-1);d2[(u<0)|(v<0)|(u+v>1)]=np.inf
    for S,E in ((A,B),(B,C),(C,A)):
        D=E-S;t=np.clip(np.sum((P-S)*D,axis=-1)/np.maximum(np.sum(D*D,axis=-1),1e-14),0,1);q=S+t[:,:,None]*D
        d=np.sum((P-q)**2,axis=-1);win=d<d2;d2=np.where(win,d,d2);Q=np.where(win[:,:,None],q,Q)
    k=np.argmin(d2,axis=1);row=np.arange(len(points));near=Q[row,k];normal=N[idx[row,k]]
    return np.sum((points-near)*normal,axis=-1),normal,np.sqrt(d2[row,k])
def rig_centerline(doc,leg=False):
    par={c:i for i,x in enumerate(doc['nodes']) for c in x.get('children',[])}
    def world(i):
        x=doc['nodes'][i]
        if x.get('rotation',[0,0,0,1])!=[0,0,0,1] or x.get('scale',[1,1,1])!=[1,1,1]:
            raise ValueError('exact translate-only garment rig required')
        return np.asarray(x.get('translation',[0,0,0]))+(world(par[i]) if i in par else 0)
    ids={x['name']:i for i,x in enumerate(doc['nodes'][:70]) if 'name' in x}
    return np.stack([world(ids[k]) for k in (('thigh_l','calf_l','foot_l') if leg else ('upperarm_l','lowerarm_l','hand_l'))])
def project_arm(p,centerline):
    q=p.copy();q[:,0]=abs(q[:,0]);best=np.full(len(p),np.inf);cent=np.zeros_like(q);along=np.zeros(len(p))
    for i in range(2):
        a,b=centerline[i:i+2];d=b-a;t=np.clip((q-a)@d/(d@d),0,1);c=a+t[:,None]*d
        dist=np.linalg.norm(q-c,axis=1);use=dist<best
        best=np.where(use,dist,best);cent[use]=c[use];along[use]=i+t[use]
    return q,cent,along,best
def fit_concept(name,v,new,under_mesh,doc,fitted,waist_state):
    # Body-aware reference to the exact existing fitted undergarment and
    # skeleton: do not invent skin geometry hidden under the original clothes.
    if not FIT or (name.startswith('dockhand_') and name!='dockhand_trousers'):return new,{}
    q=new.copy();note={}
    if name in ('merchant_jacket','voyager_blouse'):
        axis=rig_centerline(doc)
        _,_,t0,r0=project_arm(v,axis)
        p,c,t,r=project_arm(q,axis);mask=(abs(v[:,0])>axis[0,0]*.80)&(t0>=0)
        # Owner requests a fitted, not ballooned silhouette. Return almost all
        # added sleeve volume to the actual approved fitted source envelope.
        q[mask]=v[mask]+(q[mask]-v[mask])*.10
        p,c,t,r_fit=project_arm(q,axis)
        # Original fitted doublet is the conservative lower envelope. Remove
        # new excessive puff volume but never cross the exact source surface.
        cap=r0+.003
        excess=np.clip(r_fit-cap,0,.045)
        excess*=mask
        p-=((p-c)*np.divide(excess,np.maximum(r_fit,1e-9))[:,None])
        p[:,0]*=np.sign(q[:,0]);q[mask]=p[mask]
        _,_,_,r1=project_arm(q,axis)
        note.update(reference='exact original fitted doublet and rig arm axes',sleeve_max_added_radius_before_mm=float(np.max(np.maximum(0,r[mask]-r0[mask]))*1000),sleeve_max_added_radius_after_mm=float(np.max(np.maximum(0,r1[mask]-r0[mask]))*1000),sleeve_vertices=int(mask.sum()))
    elif name.endswith(('_hose','_hose_low','_trousers')):
        axis=rig_centerline(doc,leg=True)
        p,c,t,r=project_arm(q,axis)
        _,_,t0,r0=project_arm(v,axis)
        # Follow actual thigh/knee/calf axes. Do not globally scale the body
        # or alter the pelvis join, boot/ankle coverage or original joint data.
        mask=(abs(v[:,0])>.045)&(t>.07)
        ease=smooth((t-.07)/.25)*(1-smooth((t-1.78)/.22))
        if name=='dockhand_trousers':
            # Work trousers need a little more ease than fitted hose, but
            # remove only excess radius above the exact original hose profile.
            under1=under_mesh('hose')[0];under2=under_mesh('hose_low')[0]
            _,_,tr,rr=project_arm(np.concatenate([under1,under2]),axis)
            spans=np.linspace(.125,1.875,8);limits=[]
            for k in spans:
                near=abs(tr-k)<.17
                limits.append(float(np.percentile(rr[near],92)) if near.any() else float(np.percentile(rr,90)))
            cap=np.interp(t,spans,limits)+.009
            delta=np.minimum(np.maximum(r-cap,0)*.85,.024)*ease
        else:
            # Locally tailored hose: preserve waist and ankle, narrower thigh
            # and calf with conservative motion room around the knee.
            factor=.145*ease*(.82+.18*np.cos((t-.95)*1.9))
            delta=np.minimum(r*factor,.020)
        delta*=mask
        p-=(p-c)*np.divide(delta,np.maximum(r,1e-9))[:,None];p[:,0]*=np.sign(q[:,0])
        q[mask]=p[mask]
        _,_,_,ra=project_arm(q,axis)
        note.update(reference='exact thigh knee ankle rig axes and authored hose coverage',vertices=int(mask.sum()),mean_radial_reduction_mm=float((r-ra)[mask].mean()*1000),max_radial_reduction_mm=float((r-ra)[mask].max()*1000),hip_ankle_preserved=True)
    elif name=='voyager_jacket' or name.endswith('_skirt'):
        hem=name.endswith('_skirt')
        inner='hose' if hem else 'doublet_in'
        u,f,n=under_mesh(inner)
        d,N,dist=closest_surface(q,u,f,n)
        target=.017 if hem else .008
        sel=(d>target)&(dist<.11)&(q[:,1]>u[:,1].min()+.01)&(q[:,1]<u[:,1].max()-.008)
        if hem:sel&=(abs(q[:,0])>.06)
        else:sel&=(abs(q[:,0])<.175)
        delta=-N*np.minimum(np.maximum(d-target,0),.028 if hem else .022)[:,None]*sel[:,None]
        if hem:
            # A tailored hem keeps its authored vertical contour. Only draw
            # the panels inward horizontally, not towards knee-height samples.
            delta[:,1]=0
        # Smooth and weld only the bounded local offset, preserving source topology.
        _,inv=np.unique(np.round(v,5),axis=0,return_inverse=True)
        near=cKDTree(v).query(v,k=min(8,len(v)))[1]
        for _ in range(4):delta=(.58*delta+.42*delta[near].mean(1))*sel[:,None]
        if hem:delta[:,1]=0
        for i in np.unique(inv):
            mask=inv==i;delta[mask]=delta[mask].mean(0)
        aft,_,_=closest_surface(q+delta,u,f,n)
        # Never newly intrude more than two mm into the reference surface.
        bad=(aft<.002)&(aft<d-.001)
        delta[bad]=0
        q+=delta
        final,_,_=closest_surface(q,u,f,n)
        note.update(reference=inner,selected_vertices=int(sel.sum()),mean_gap_before_mm=float(d[sel].mean()*1000) if sel.any() else 0,mean_gap_after_mm=float(final[sel].mean()*1000) if sel.any() else 0,retreated_vertices=int(bad.sum()),new_negative_samples=int(((final<-.002)&(d>=-.002)).sum()),bounded_offset_mm=float(np.linalg.norm(delta,axis=1).max()*1000))
    elif name.endswith('_belt'):
        # Fit belt as a band, retaining thickness, with the actual waist cross
        # section of the newly fitted jacket and hem; connected accessories
        # receive the same radial shift.
        lower,upper=q[:,1].min()-.015,q[:,1].max()+.015
        nearby=[a[(a[:,1]>=lower)&(a[:,1]<=upper)] for n,a in fitted.items() if n.endswith(('jacket','blouse','skirt'))]
        inner=np.concatenate(nearby) if nearby else np.zeros((0,3))
        if len(inner)>20:
            def radial(a):
                z=a[:,2]-.025
                return np.arctan2(a[:,0],z),np.hypot(a[:,0],z)
            angle,r=radial(q);ia,ir=radial(inner);gaps=[]
            for ang in np.linspace(-np.pi,np.pi,24,endpoint=False):
                dm=lambda x:abs(np.arctan2(np.sin(x-ang),np.cos(x-ang)))<.26
                ii,bb=dm(ia),dm(angle)
                if ii.sum()>1 and bb.sum()>1:gaps.append(np.percentile(r[bb],75)-np.percentile(ir[ii],90))
            if len(gaps)>=12:
                shift=float(np.clip(np.median(gaps)-.007,0,.015));waist_state['shift']=shift
                radial_vec=q[:,[0,2]]-np.array([0,.025])
                q[:,[0,2]]-=radial_vec*(shift/np.maximum(r,1e-9))[:,None]
                note.update(reference='actual fitted jacket/hem waist cross section',bins=len(gaps),median_gap_before_mm=float(np.median(gaps)*1000),radial_shift_mm=shift*1000)
    elif name.endswith(('_buckle','_pouch')) and waist_state.get('shift',0)>0:
        rv=q[:,[0,2]]-np.array([0,.025]);r=np.linalg.norm(rv,axis=1)
        q[:,[0,2]]-=rv*(waist_state['shift']/np.maximum(r,1e-9))[:,None]
        note.update(reference='same waist band shift',radial_shift_mm=waist_state['shift']*1000)
    return q,note
def fit_normals(base,new,faces,normals):
    # Preserve authored smoothing and UV seam orientation; add the measured
    # geometric normal difference only where the fitted surface changed.
    def average(v):
        tri=v[faces];f=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])
        f*=np.where(np.sum(f*normals[faces].mean(1),axis=1,keepdims=True)<0,-1,1)
        acc=np.zeros_like(v)
        for k in range(3):np.add.at(acc,faces[:,k],f)
        return acc/np.maximum(np.linalg.norm(acc,axis=1,keepdims=True),1e-9)
    change=average(new)-average(base)
    _,inv=np.unique(np.round(np.concatenate([base,normals],axis=1),5),axis=0,return_inverse=True)
    for i in np.unique(inv):
        sel=inv==i;change[sel]=change[sel].mean(0)
    out=normals+change*.8
    return out/np.maximum(np.linalg.norm(out,axis=1,keepdims=True),1e-9)
def atlas(name,pos,uv,tri,base,out):
    origin,inv=(DOCK_UV if name in DOCK_UV else {'merchant_jacket':((-0.0202600006,-0.0172349997),(.9734066129,.9664917588)),
      'merchant_peplum_skirt':((-0.1893840879,-2.0553846359),(.1257208288,.3194983900)),
      'voyager_blouse':((-.0202600006,-.0172349997),(.9734066129,.9664917588)),
      'voyager_jacket':((-.0579400063,-7.0372200012),(.1232759953,.1247747913)),
      'voyager_panel_skirt':((-.1623675525,-.7354998589),(.1466396749,.5624837875))})[name]
    N=512;xy=(uv-np.array(origin))*np.array(inv)*(N-1)
    xyz=np.zeros((N,N,3),np.float32);mask=np.zeros((N,N),bool)
    for ids in tri:
        t=xy[ids];p=pos[ids]
        lo=np.maximum(np.floor(t.min(0)).astype(int),0);hi=np.minimum(np.ceil(t.max(0)).astype(int),N-1)
        if np.any(hi<lo):continue
        X,Y=np.meshgrid(np.arange(lo[0],hi[0]+1),np.arange(lo[1],hi[1]+1));a,b,c=t;v0=b-a;v1=c-a
        den=v0[0]*v1[1]-v0[1]*v1[0]
        if abs(den)<1e-9:continue
        w1=((X-a[0])*v1[1]-(Y-a[1])*v1[0])/den;w2=(v0[0]*(Y-a[1])-v0[1]*(X-a[0]))/den;w0=1-w1-w2
        ok=(w0>=-0.002)&(w1>=-0.002)&(w2>=-0.002)
        xx=X[ok];yy=Y[ok];xyz[yy,xx]=w0[ok,None]*p[0]+w1[ok,None]*p[1]+w2[ok,None]*p[2];mask[yy,xx]=True
    if not mask.any():raise ValueError('empty garment atlas')
    near=distance_transform_edt(~mask,return_distances=False,return_indices=True)
    xyz=xyz[near[0],near[1]]
    x,y,z=xyz.transpose(2,0,1)
    if name in DOCK_UV:return dockhand_texture(name,x,y,z,pos,mask,base,out)
    # Source concept sample palette: dark indigo woven wool, antique gold edging,
    # bone-white slashed upper-sleeve inserts. Front-only details stay front.
    front=z>.075
    if name=='merchant_jacket':
        seam=front*((abs(x)<.0035)|(abs(abs(x)-.075)<.0025))*(y>1.05)*(y<1.45)
        cuff=(abs(x)>.442)&(abs(x)<.449)
        slit=(abs(x)>.18)&(abs(x)<.32)&(y>1.28)&(z>.10)&(np.cos((abs(x)-.18)*107)>0.62)
        gold=seam.astype(float)+cuff.astype(float)
        cream=slit.astype(float)*(1-np.clip(gold,0,1))
    elif name=='merchant_peplum_skirt':
        hem=(y<pos[:,1].min()+.009)
        panel=front&((abs(x)<.005)|(abs(abs(x)-.085)<.0035)|(abs(abs(x)-.15)<.0035))
        gold=(hem|panel).astype(float);cream=np.zeros_like(gold)
    elif name=='voyager_blouse':
        gold=np.zeros_like(x);cream=np.ones_like(x)
    elif name=='voyager_jacket':
        edge=front&((abs(x)<.004)|(abs(abs(x)-.082)<.003))&(y>.98)&(y<1.32)
        gold=edge.astype(float);cream=np.zeros_like(gold)
    else:
        hem=y<pos[:,1].min()+.009
        panel=front&((abs(x)<.006)|(abs(abs(x)-.11)<.003))
        # Small source-inspired leaf embroidery along the front lower hem.
        wave=front&(y<pos[:,1].min()+.065)&(abs(y-(pos[:,1].min()+.035+.012*np.sin(x*90)))<.0027)
        gold=(hem|panel|wave).astype(float);cream=np.zeros_like(gold)
    if DETAIL:
        # Fine two-line tailoring and intermittent thread stitches in true
        # surface coordinates, not arbitrary screen-space painted stripes.
        stitch=(np.mod(y,.009)<.0045).astype(float)
        if name=='merchant_jacket':
            gold=np.maximum((front&(abs(x)<.0023)&(y>1.05)&(y<1.45)).astype(float),
                            (front&(abs(abs(x)-.075)<.0016)&(y>1.06)&(y<1.42)).astype(float)*stitch)
            gold=np.maximum(gold,((abs(x)>.443)&(abs(x)<.447)).astype(float))
        elif name=='voyager_jacket':
            gold=np.maximum((front&(abs(x)<.0024)&(y>.98)&(y<1.32)).astype(float),
                            (front&(abs(abs(x)-.082)<.0017)&(y>.98)&(y<1.30)).astype(float)*stitch)
        elif name.endswith('_skirt'):
            ymin=pos[:,1].min()
            gold=(y<ymin+.005).astype(float)
            gold=np.maximum(gold,(front&(abs(abs(x)-(.085 if name.startswith('merchant') else .11))<.002)).astype(float))
            gold=np.maximum(gold,(front&(abs(x)<.003)).astype(float))
            if name.startswith('voyager'):
                wave=front&(y<ymin+.055)&(abs(y-(ymin+.028+.007*np.sin(x*96)))<.0015)
                gold=np.maximum(gold,wave.astype(float)*.85)
        cream=cream*(1-np.clip(gold,0,1))
    gold=np.clip(gold,0,1)
    grain=np.asarray(Image.open(base).convert('L').resize((N,N)),np.float32)/255
    # Retain broad grain from exact former UV bake, avoid bright red satin.
    navy=np.array([48,52,69],np.float32)[None,None,:]*(.70+.55*grain[:,:,None])
    if name.startswith('voyager_'):navy=np.array([48,66,46],np.float32)[None,None,:]*(.78+.48*grain[:,:,None])
    trim=np.array([175,132,67],np.float32)[None,None,:]*(.80+.32*grain[:,:,None])
    ivory=np.array([182,172,143],np.float32)[None,None,:]*(.75+.42*grain[:,:,None])
    rgb=navy*(1-gold[:,:,None]) + trim*gold[:,:,None]
    rgb=rgb*(1-cream[:,:,None])+ivory*cream[:,:,None]
    if DETAIL:
        # Bake modest, localized fold ridges over the verified prior atlas.
        # Broad shoulder/waist compression and panel drape, no per-frame CPU.
        if name.endswith('_skirt'):
            envelope=smooth((pos[:,1].max()-y)/max(.05,np.ptp(pos[:,1])))
            fold=.026*np.sin(x*48+z*21)*envelope
        else:
            pivot=1.22 if name.startswith('merchant') else 1.12
            elbow=np.exp(-((abs(x)-.31)/.09)**2-((y-pivot)/.18)**2)
            waist=np.exp(-((y-(1.07 if name.startswith('merchant') else .95))/.055)**2)*(abs(x)<.18)
            fold=.019*np.cos(x*70+y*43)*elbow+.014*np.sin(y*110+x*32)*waist
        relief=gaussian_filter(.055*gold+fold,.8)
        rgb=rgb*np.clip(1+fold[:,:,None]*1.6,.94,1.06)
        normal_path=base.with_name(base.name.replace('_dif.jpg','_nor.jpg'))
        normal=np.asarray(Image.open(normal_path).convert('RGB').resize((N,N)),np.float32)/127.5-1
        gy,gx=np.gradient(relief)
        normal[:,:,0]-=np.clip(gx*3,-.12,.12)
        normal[:,:,1]+=np.clip(gy*3,-.12,.12)
        normal/=np.maximum(np.linalg.norm(normal,axis=2,keepdims=True),1e-8)
        Image.fromarray(np.uint8(np.clip((normal+1)*127.5,0,255))).save(out.with_name(out.name.replace('_dif.jpg','_nor.jpg')),quality=94,subsampling=0)
    Image.fromarray(np.uint8(np.clip(rgb,0,255))).save(out,quality=94,subsampling=0)
    return dict(occupied=int(mask.sum()),gold_pixels=int(np.count_nonzero(gold)),cream_pixels=int(np.count_nonzero(cream)))
def dockhand_texture(name,x,y,z,pos,mask,base,out):
    # Approved concept front-only workwear details, preserved source atlas grain.
    # The backside stays neutral fabric, never an invented rear design.
    N=512;grain=np.asarray(Image.open(base).convert('L').resize((N,N)),np.float32)/255
    front=z>.055
    seam=np.zeros_like(mask);stitch=np.zeros_like(mask);patch=np.zeros_like(mask);roll=np.zeros_like(mask)
    palette={'dockhand_shirt':[180,148,119],'dockhand_vest':[167,99,43],
             'dockhand_hem_skirt':[156,92,42],'dockhand_trousers':[76,55,44]}
    if name=='dockhand_shirt':
        roll=(abs(x)>.438)&(y<1.18)
        seam=roll&(np.cos((abs(x)-.438)*190)>.83)
    elif name=='dockhand_vest':
        side=(abs(abs(x)-.151)<.004)&(y>1.00)&(y<1.44)
        edge=front&(abs(x)<.012)&(y>1.02)&(y<1.43)
        hem=(y<pos[:,1].min()+.011)
        seam=side|edge|hem
        stitch=seam&((np.cos(y*770)>0.20)|(hem&(np.cos(x*780)>.2)))
    elif name=='dockhand_hem_skirt':
        hem=y<pos[:,1].min()+.012
        center=front&(abs(x)<.018)
        seam=hem|center
        stitch=seam&((np.cos(x*700)>.2)&hem | (np.cos(y*650)>.15)&center)
    else:
        # Two deliberately unequal rough-sewn panels as in the observed reference.
        # Coordinates use the actual front leg surface and avoid back mirroring.
        a=abs(x+.172+.19*(y-.70));b=abs(y-.72)
        c=abs(x-.17-.12*(y-.43));d=abs(y-.44)
        pa=front&(x<0)&(a<.061)&(b<.069)
        pb=front&(x>0)&(c<.045)&(d<.051)
        patch=pa|pb
        aedge=front&(x<0)&(a<.065)&(b<.073)&((a>.057)|(b>.065))
        bedge=front&(x>0)&(c<.049)&(d<.055)&((c>.041)|(d>.047))
        seam=aedge|bedge
        stitch=seam&((np.cos(y*720)>.35)|(np.cos(x*760)>.45))
        roll=y<pos[:,1].min()+.025
    f=.78+.44*grain[:,:,None]
    rgb=np.array(palette[name],np.float32)[None,None,:]*f
    patch_rgb=np.array([127,89,65],np.float32)[None,None,:]*f
    rgb=np.where(patch[:,:,None],patch_rgb,rgb)
    rgb=np.where(roll[:,:,None],rgb*.88,rgb)
    rgb=np.where(seam[:,:,None],rgb*.74,rgb)
    thread=np.array([174,133,88],np.float32)[None,None,:]*f
    rgb=np.where(stitch[:,:,None],thread,rgb)
    Image.fromarray(np.uint8(np.clip(rgb,0,255))).save(out,quality=94,subsampling=0)
    # Retain exact baked tangent normals and add subtle raised thread/turned-cuff
    # relief from the same physical-UV masks. No geometry or normal reroll.
    normal_path=base.with_name(base.name.replace('_dif.jpg','_nor.jpg'))
    normal=np.asarray(Image.open(normal_path).convert('RGB').resize((N,N)),np.float32)/127.5-1
    h=gaussian_filter(.24*patch.astype(float)+.55*stitch.astype(float)+.15*seam.astype(float)+.2*roll.astype(float),.8)
    gy,gx=np.gradient(h);normal[:,:,0]-=np.clip(gx*.65,-.095,.095);normal[:,:,1]+=np.clip(gy*.65,-.095,.095)
    normal/=np.maximum(np.linalg.norm(normal,axis=2,keepdims=True),1e-8)
    Image.fromarray(np.uint8(np.clip((normal+1)*127.5,0,255))).save(out.with_name(out.name.replace('_dif.jpg','_nor.jpg')),quality=94,subsampling=0)
    return dict(occupied=int(mask.sum()),patch_pixels=int(np.count_nonzero(patch&mask)),stitch_pixels=int(np.count_nonzero(stitch&mask)),cuff_detail_pixels=int(np.count_nonzero(roll&mask)))
def main():
    ap=argparse.ArgumentParser();ap.add_argument('source',type=Path);ap.add_argument('tex',type=Path);ap.add_argument('reference',type=Path);ap.add_argument('out',type=Path);ap.add_argument('--profile',choices=['male_merchant','female_voyager','male_dockhand'],default='male_merchant');ap.add_argument('--detail',action='store_true');ap.add_argument('--fit',action='store_true');ap.add_argument('--previous-candidate',type=Path);ap.add_argument('--recorded-dockhand-palette',action='store_true');a=ap.parse_args()
    global DETAIL,FIT
    DETAIL=a.detail;FIT=a.fit
    if FIT and not DETAIL and a.profile!='male_dockhand':raise ValueError('fit refinement requires exact detail provenance')
    female=a.profile=='female_voyager';dock=a.profile=='male_dockhand';parts=FEMALE_PARTS if female else (DOCK_PARTS if dock else MALE_PARTS);diffuse_sha=FEMALE_DIFFUSE_SHA if female else (DOCK_DIFFUSE_SHA if dock else DIFFUSE_SHA);tex_names=FEMALE_TEX if female else (DOCK_TEX if dock else {'doublet':'doublet','coat_skirt':'coat_skirt'})
    if dock and DETAIL:raise ValueError('dockhand recorded palette route does not use earlier detail receipt')
    if a.recorded_dockhand_palette and not dock:raise ValueError('prior palette is dockhand-specific')
    raw_verified=not a.recorded_dockhand_palette
    if sha(a.source)!=(FEMALE_SHA if female else BASE_SHA):raise ValueError('exact body source mismatch')
    if DETAIL:
        if a.previous_candidate is None or sha(a.reference)!=PREVIOUS_RECEIPTS[a.profile]:raise ValueError('exact previous receipt required')
        previous=json.loads(a.reference.read_text())
        if previous.get('reference_sha256')!=REFERENCE_SHA or previous.get('source_sha256')!=sha(a.source) or previous.get('candidate_sha256')!=sha(a.previous_candidate):raise ValueError('previous candidate provenance mismatch')
        parts=parts+[('collar','voyager_collar' if female else 'merchant_collar')]
        if FIT:parts=parts+[('hose','voyager_hose' if female else 'merchant_hose'),('hose_low','voyager_hose_low' if female else 'merchant_hose_low')]
        if any(sha(a.tex/(name+'_nor.jpg'))!=NORMAL_SHA[name] for name in diffuse_sha):raise ValueError('exact previous normal source mismatch')
    elif a.recorded_dockhand_palette:
        expected={'schema':'sea-ledger-dockhand-prior-palette-observation-v1','reference_sha256_prior':REFERENCE_SHA,'reference_raw_reverified':False,'source_palette':json.loads(json.dumps(DOCK_PALETTE)),'source_notes':'Original approved rightmost character observed and crop medians measured before cloud scratch reset; raw original unavailable during this execution.'}
        if json.loads(a.reference.read_text())!=expected:raise ValueError('exact retained dockhand palette observation required')
    elif sha(a.reference)!=REFERENCE_SHA:raise ValueError('approved concept source mismatch')
    if any(sha(a.tex/(name+'_dif.jpg'))!=value for name,value in diffuse_sha.items()):raise ValueError('exact baked fabric source mismatch')
    if dock and any(sha(a.tex/name)!=value for name,value in DOCK_NORMAL_ROUGH_SHA.items()):raise ValueError('exact dockhand normal or roughness source mismatch')
    raw=a.source.read_bytes();n=struct.unpack_from('<I',raw,12)[0];old=json.loads(raw[20:20+n]);blob=raw[n+28:]
    if len(old['skins'])!=1 or len(old['skins'][0]['joints'])!=69:raise ValueError('skin mismatch')
    a.out.mkdir(parents=True,exist_ok=True)
    j={'asset':{'version':'2.0','generator':'Vibe source-backed merchant Baker'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':copy.deepcopy(old['nodes'][:70]),'meshes':[],'materials':[],'skins':copy.deepcopy(old['skins']),'bufferViews':[],'accessors':[],'buffers':[{}]}
    out=bytearray();cache={}
    def read(idx):
        acc=old['accessors'][idx];w=WIDTH[acc['type']];dtype=TYPES[acc['componentType']]
        if 'bufferView' in acc:
            view=old['bufferViews'][acc['bufferView']]
            if 'byteStride' in view:raise ValueError('unsupported source layout')
            result=np.frombuffer(blob,dtype,acc['count']*w,view.get('byteOffset',0)+acc.get('byteOffset',0)).reshape(-1,w).copy()
        else:result=np.zeros((acc['count'],w),dtype=dtype)
        if 'sparse' in acc:
            sparse=acc['sparse'];num=sparse['count'];ix=sparse['indices'];val=sparse['values']
            iv=old['bufferViews'][ix['bufferView']];vv=old['bufferViews'][val['bufferView']]
            ids=np.frombuffer(blob,TYPES[ix['componentType']],num,iv.get('byteOffset',0)+ix.get('byteOffset',0))
            result[ids]=np.frombuffer(blob,dtype,num*w,vv.get('byteOffset',0)+val.get('byteOffset',0)).reshape(-1,w)
        return result
    def put(idx,arr=None):
        if arr is None and idx in cache:return cache[idx]
        a0=copy.deepcopy(old['accessors'][idx]);v0=old['bufferViews'][a0['bufferView']] if 'bufferView' in a0 else {}
        a0.pop('sparse',None)
        data=read(idx) if arr is None else np.asarray(arr,dtype=TYPES[a0['componentType']])
        while len(out)%4:out.append(0)
        v={'buffer':0,'byteOffset':len(out),'byteLength':data.nbytes}
        if 'target' in v0:v['target']=v0['target']
        out.extend(data.tobytes());j['bufferViews'].append(v)
        a0['bufferView']=len(j['bufferViews'])-1;a0['byteOffset']=0
        if 'min' in a0:a0['min']=data.min(0).tolist()
        if 'max' in a0:a0['max']=data.max(0).tolist()
        j['accessors'].append(a0);i=len(j['accessors'])-1
        if arr is None:cache[idx]=i
        return i
    j['skins'][0]['inverseBindMatrices']=put(old['skins'][0]['inverseBindMatrices'])
    rows=[];mapped=[];fitted={};waist_state={}
    def under_mesh(name):
        node=next(x for x in old['nodes'] if x.get('name')==name);p=old['meshes'][node['mesh']]['primitives'][0]
        return read(p['attributes']['POSITION']),read(p['indices']).reshape(-1,3),read(p['attributes']['NORMAL'])
    for oldname,name in parts:
        node=next(x for x in old['nodes'] if x.get('name')==oldname);mesh=copy.deepcopy(old['meshes'][node['mesh']]);p=mesh['primitives'][0];attrs=p['attributes'];v=read(attrs['POSITION']);n=read(attrs['NORMAL']);base_shape=shape(name,v);new,fit_note=fit_concept(name,v,base_shape,under_mesh,old,fitted,waist_state);fitted[name]=new;nn=norm_xform(name,v,n)
        if FIT and fit_note:nn=fit_normals(base_shape,new,read(p['indices']).reshape(-1,3),nn)
        attrs0=dict(attrs);attrs={k:put(i,new if k=='POSITION' else nn if k=='NORMAL' else None) for k,i in attrs.items()};p['attributes']=attrs;p['indices']=put(p['indices'])
        targets=[]
        for t in p.get('targets',[]):
            if set(t)!={'POSITION'}:raise ValueError('unsupported morph')
            delta=read(t['POSITION']);targets.append({'POSITION':put(t['POSITION'],shape(name,v+delta)-base_shape)})
        p['targets']=targets;p['material']=len(j['materials']);j['materials'].append({'name':name,'doubleSided':True})
        mesh['name']=name;j['meshes'].append(mesh);NN=copy.deepcopy(node);NN['name']=name;NN['mesh']=len(j['meshes'])-1
        j['nodes'].append(NN);mapped.append(len(j['nodes'])-1)
        row={'piece':name,'vertices':len(v),'triangles':len(read(old['meshes'][node['mesh']]['primitives'][0]['indices']))//3,'original_y_range':[float(v[:,1].min()),float(v[:,1].max())],'new_y_range':[float(new[:,1].min()),float(new[:,1].max())],'morphs':len(targets),'max_delta':float(np.linalg.norm(new-v,axis=1).max()),'weights_unchanged':True}
        if FIT and fit_note:row['fit']=fit_note
        if oldname in tex_names:
            row.update(atlas(name,new,read(attrs0['TEXCOORD_0']),read(old['meshes'][node['mesh']]['primitives'][0]['indices']).reshape(-1,3),a.tex/(tex_names[oldname]+'_dif.jpg'),a.out/('bake_'+name+('_f_dif.jpg' if female else '_m_dif.jpg'))))
        rows.append(row)
    j['nodes'][0]['children']=[1]+mapped;j['buffers'][0]['byteLength']=len(out)
    enc=json.dumps(j,separators=(',',':')).encode();enc+=b' '*((-len(enc))%4)
    out+=b'\0'*((-len(out))%4);dest=a.out/('voyager_concept_f.glb' if female else ('dockhand_concept_m.glb' if dock else 'merchant_concept_m.glb'))
    dest.write_bytes(struct.pack('<III',0x46546c67,2,12+8+len(enc)+8+len(out))+struct.pack('<II',len(enc),0x4e4f534a)+enc+struct.pack('<II',len(out),0x004e4942)+out)
    report={'source_sha256':sha(a.source),'reference_sha256':REFERENCE_SHA if DETAIL or not raw_verified else sha(a.reference),'candidate_sha256':sha(dest),'joints':69,'pieces':rows,'diffuse_source_sha256':diffuse_sha,'diffuse_output_sha256':{p.name:sha(p) for p in sorted(a.out.glob('bake_voyager_*_f_dif.jpg' if female else ('bake_dockhand_*_m_dif.jpg' if dock else 'bake_merchant_*_m_dif.jpg')))},'notes':'reference front observed; rear neutral; original mesh and all runtime assets preserved; review only'}
    if DETAIL:
        report.update(revision='clean_fitted_tailoring_v4' if FIT else 'natural_tailoring_v2',previous_receipt_sha256=sha(a.reference),previous_candidate_sha256=sha(a.previous_candidate),reference_observation='Prior exact approved reference and source receipt preserved; raw concept image not re-opened in this revision.',normal_source_sha256={n:NORMAL_SHA[n] for n in diffuse_sha},normal_output_sha256={p.name:sha(p) for p in sorted(a.out.glob('bake_*_nor.jpg'))})
    if dock:report.update(fit_reference={'arm_centerline_m':[[.188175,1.39981,.0214175],[.35528625,1.20819875,.01922625],[.4882475,1.08174875,.20683]],'inner_doublet_radial_p90_m':[.089,.0847,.0747,.0648,.0576,.0497,.042,.0369],'sash_old_waist_extents_m':[-.198,.198,-.133,.203],'underlying_vest_hem_waist_extents_m':[-.172,.172,-.112,.167],'lower_leg_reference':'original hose vs wide around actual hip/knee/ankle rest centers; calf-only taper, no global sizing','inner_torso_reference':'original sleeveless jerkin and source shirt; tuck only covered torso below original exposed skin y=1.44, leave outer vest chest/shoulders intact'},normal_output_sha256={p.name:sha(p) for p in sorted(a.out.glob('bake_dockhand_*_m_nor.jpg'))},reference_raw_reverified=raw_verified,derived_palette_receipt_sha256=None if raw_verified else sha(a.reference),source_palette=DOCK_PALETTE,normal_rough_source_sha256=DOCK_NORMAL_ROUGH_SHA,notes='approved rightmost front observed; original rig, UVs and all old outfits preserved; short folded cuff preserves original wrist skin coverage; neutral rear; existing neckline preserved after visual review to avoid overlap hole; review only')
    (a.out/('voyager_bake_receipt.json' if female else ('dockhand_bake_receipt.json' if dock else 'merchant_bake_receipt.json'))).write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
if __name__=='__main__':main()

