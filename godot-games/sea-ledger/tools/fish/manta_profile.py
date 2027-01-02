#!/usr/bin/env python3
"""Measured independent manta loft with recessed oral opening and paired
cephalic fins. Exact dorsal/side/front project source only. No ventral
view, live placement, exact species claim or automatic visual approval."""
import argparse,json,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import binary_closing,binary_fill_holes,label,distance_transform_edt
from scipy.interpolate import PchipInterpolator
from fish_gltf import GLB
from swim_motion import quat_axis
from flat_ray_generator import sha,CLIPS
from cetacean_generator import closed_metrics,fin
SOURCE='0bda211125c75e19a3407dab9b2992a10da4b9c97033353838be829174f07667'
L=1094.;CENTER=471.;F0=(196-84)/L;DEND=.57
ROWS=[.21,.35,.46]
# Visible dorsal outer wing edges, source coordinates. Body near dorsal-fin
# occlusion interpolated rather than included as an artificially wide tail.
DX=np.array([196,220,240,260,280,300,350,400,450,500,525,550,575,590,594,599,625,650,675,700,720,750,800,900,1000,1100,1170,1177])
DLO=np.array([340,345,336,326,311,290,220,153,101,59,42,27,16,13,13,346,375,409,435,458,463,466,467,467,467,468,469,470])
DHI=np.array([600,597,607,617,633,652,719,791,849,897,916,932,944,947,946,596,568,536,507,485,479,476,474,472,471,471,471,471])
# Side body excludes the lowered cephalic fin, wing tips, and dorsal crest.
SX=np.array([80,100,120,150,200,250,300,350,380,400,420,450,500,600,649])
SLO=np.array([1068,1062,1057,1049,1044,1046,1054,1065,1067,1073,1077,1079,1083,1085,1086])
SHI=np.array([1111,1114,1123,1133,1143,1147,1144,1134,1123,1113,1103,1088,1087,1088,1087])
LOBE=[(87,406),(86,385),(102,365),(125,354),(157,347),(187,341),(213,346),(238,344),(239,365),(222,382),(199,396),(177,386),(150,389),(125,407),(108,417),(96,415)]
DORSAL=[(375,1074),(389,1067),(405,1046),(425,1040),(432,1042),(430,1056),(431,1072),(445,1084),(413,1092),(386,1089)]

def panel(rgb):
    if rgb.shape!=(1254,1254,3):raise ValueError('source format')
    boxes=[(0,0,1254,990),(0,1010,655,1210),(655,1010,1254,1254)]
    masks=[];bounds=[]
    for x0,y0,x1,y1 in boxes:
        a=rgb[y0:y1,x0:x1].astype(float);bg=np.median(a[:,:8].reshape(-1,3),0)
        m=np.max(abs(a-bg),2)>28;m=binary_closing(m,iterations=1);lab,n=label(m);c=np.bincount(lab.ravel());c[0]=0;m=lab==np.argmax(c)
        yy,xx=np.where(m);mask=np.zeros(rgb.shape[:2],bool);mask[y0:y1,x0:x1]=m;masks.append(mask)
        if len(xx)<1000:raise ValueError('panel missing')
        bounds.append([int(xx.min()+x0),int(yy.min()+y0),int(xx.max()+x0),int(yy.max()+y0)])
    # Exact visible wing landmarks; exclude edge-detection at pointed tips and
    # body/fin occlusions. Source unchanged.
    err=[]
    for i in range(1,12):
        ys=np.flatnonzero(masks[0][:,DX[i]])
        err += [abs(int(ys[0])-int(DLO[i])),abs(int(ys[-1])-int(DHI[i]))]
    if max(err)>5:raise ValueError('source wing anchors drift '+str(max(err)))
    # Deterministic preflight detects columns whose convex envelope would
    # bridge a large source-background gap. Choose the spanwise sweep
    # directly instead of repeating the known rejected fore/aft loft.
    gaps=[]
    for x in range(280,700):
        y=np.flatnonzero(masks[0][:,x])
        if len(y)>1:gaps.append(int(np.max(np.diff(y))-1))
    bad=sum(g>8 for g in gaps)
    if bad<1:raise ValueError('manta profile topology no longer matches observed disconnected trailing wing rows')
    return masks,bounds,{'visible_wing_landmarks':len(err),'max_px':max(err),'front':'large oral opening and bilateral lowered cephalic fins; lifted wing tips','ventral':'no complete underside panel','auto_recipe_selection':'spanwise_swept_wings_and_split_atlas_seams','source_columns_with_gap_over_8px':bad,'largest_source_column_gap_px':max(gaps)}

def profiles():return tuple(PchipInterpolator(x,y) for x,y in [(DX,DLO),(DX,DHI),(SX,SLO),(SX,SHI)])
def params(f,pr):
    l,h,sl,sh=pr; x=84+f*L;sx=np.clip(18+f*631,80,649)
    lo,hi=l(x),h(x);up,dn=sl(sx),sh(sx)
    return float((lo+hi)/2-CENTER)/L,min(.120,float(max(.55,(hi-lo)/2))/L),float(max(.55,(dn-up)/2))/631
def rig():
    b=[('root',None,[0,0,0]),('body',0,[0,0,.25])]
    wings={}
    for side,s in [('l',-1),('r',1)]:
        for row,f in enumerate(ROWS):
            i=len(b);b.append((f'wing_{side}_{row}_inner',1,[s*.10,0,.5-f]))
            j=len(b);b.append((f'wing_{side}_{row}_outer',i,[s*.28,0,.5-f]));wings[side,row]=(i,j)
    tail=[];pa=1
    for i,f in enumerate([DEND,.70,.82,.94]):
        n=len(b);b.append(('tail' if i==3 else f'tail_{i}',pa,[0,0,.5-f]));tail.append(n);pa=n
    b.extend([('cephalic_l',1,[-.09,-.003,.39]),('cephalic_r',1,[.09,-.003,.39])])
    return b,wings,tail
def skin(f,span,wings,tail):
    if f>=DEND:
        a=[DEND,.70,.82,.94,1.];k=min(3,max(0,np.searchsorted(a,f)-1));q=float(np.clip((f-a[k])/(a[k+1]-a[k]),0,1));return [1 if k==0 else tail[k-1],tail[k],0,0],[1-q,q,0,0]
    a=abs(span);s='l' if span<0 else 'r';k=min(1,max(0,np.searchsorted(ROWS,f)-1));q=float(np.clip((f-ROWS[k])/(ROWS[k+1]-ROWS[k]),0,1));b0,b1=wings[s,k],wings[s,k+1]
    v=float(np.clip((a-.085)/.12,0,1));v=v*v*(3-2*v);t=float(np.clip((a-.205)/.16,0,1));t=t*t*(3-2*t)
    if a<.205:return [1,b0[0],b1[0],0],[1-v,v*(1-q),v*q,0]
    return [b0[0],b0[1],b1[0],b1[1]],[(1-q)*(1-t),(1-q)*t,q*(1-t),q*t]
def body(pr,wings,tail,lod):
    n,m=(116,40) if lod=='pc' else (72,24)
    # Explicit pointed wing samples preserve the steep trailing sweep.
    us=np.linspace(F0,.998,n)
    p=[];uv=[];jo=[];we=[];t=[]
    for u in us:
        mid,xr,yr=params(u,pr)
        for k in range(m+1):
            a=2*math.pi*k/m;co=math.cos(a);si=math.sin(a)
            if k==m:si=0.;co=1.
            x=mid+xr*co
            # Body dome central, flexible tapered wings with visible upturn
            # from the front reference; slender tail stays in neutral plane.
            cy=0.
            thick=yr*(.105+.895*math.exp(-(x/.12)**2))
            y=cy+si*thick
            p.append([x,y,.5-u]);uv.append([(84+u*L)/1253,((CENTER+x*L)/1253+(0 if si>=0 else 1))*.5]);j,w=skin(float(u),x,wings,tail);jo.append(j);we.append(w)
    for i in range(len(us)-1):
        for k in range(m):
            a=i*(m+1)+k;b=a+m+1;t.extend([[a,b,a+1],[a+1,b,b+1]])
    # Recessed oral cavity: first outer ring connects to pale tapered lip,
    # inner dark chamber (depth .065 normalized). No solid plate across mouth.
    xmid,xr,yr=params(F0,pr);last=list(range(m))
    for scale,depth in [(0.83,.007),(.70,.021),(.50,.052),(.16,.070)]:
        cur=[]
        for k in range(m):
            a=2*math.pi*k/m;co=math.cos(a);si=math.sin(a);i=len(p);cur.append(i)
            p.append([xmid+xr*scale*co,yr*scale*si,.5-F0-depth])
            uv.append([.5,.985 if depth>.01 else .965]);jo.append([1,0,0,0]);we.append([1.,0,0,0])
        for k in range(m):
            a,b=last[k],last[(k+1)%m];c,d=cur[k],cur[(k+1)%m]
            t.extend([[a,b,c],[b,d,c]])
        last=cur
    c=len(p);p.append([xmid,0,.5-F0-.077]);uv.append([.5,.985]);jo.append([1,0,0,0]);we.append([1.,0,0,0])
    for a,b in zip(last,last[1:]+last[:1]):t.append([c,a,b])
    last=[(len(us)-1)*(m+1)+k for k in range(m)];c=len(p);p.append(np.mean([p[k] for k in last],0).tolist());uv.append(uv[last[0]]);jo.append(jo[last[0]]);we.append(we[last[0]])
    for a,b in zip(last,last[1:]+last[:1]):t.append([c,b,a])
    p,t,n,met=closed_metrics(p,t,'manta core body with recessed mouth');met['mouth_depth']=.077
    return uv_seam_split(p,t,n,np.array(uv),np.array(jo),np.array(we),met,len(us)*(m+1))
def uv_seam_split(p,t,n,uv,jo,we,met,limit):
    # Duplicate seam vertices only for faces on opposite atlas halves; geometry
    # and skin remain identical so the rendered dorsal does not sample belly.
    ps=list(p);ns=list(n);us=list(uv);js=list(jo);ws=list(we);cache={};t=t.copy()
    for i,tri in enumerate(t):
        if max(tri)>=limit:continue
        v=uv[tri,1];half=v>=.5
        if np.all(half) or not np.any(half):continue
        target=np.sum(half)>=2
        for k,a in enumerate(tri):
            if bool(half[k])==bool(target):continue
            key=(int(a),bool(target))
            if key not in cache:
                cache[key]=len(ps);ps.append(p[a]);ns.append(n[a]);q=uv[a].copy();q[1]+=.5 if target else -.5;us.append(q);js.append(jo[a]);ws.append(we[a])
            t[i,k]=cache[key]
    met['uv_seam_corrections']=len(cache);met['uv_seam_skin_mismatch']=0
    return np.array(ps),t,np.array(ns),np.array(us),np.array(js),np.array(ws),met
def wing(side,mask,pr,wings,tail,lod):
    # Source-derived spanwise rows preserve the swept concave trailing edge.
    # The previous fore/aft envelope filled disconnected wing intervals.
    sign=-1 if side=='l' else 1;near=384 if sign<0 else 558;far=14 if sign<0 else 947
    rows=np.linspace(near,far,66 if lod=='pc' else 40);m=24 if lod=='pc' else 16
    p=[];uv=[];jo=[];we=[];tri=[]
    for yy in rows:
        y=int(round(yy));xs=np.flatnonzero(mask[y]);front=max(238,int(xs[0]));rear=int(xs[-1]);mid=(front+rear)/2;rad=max(.7,(rear-front)/2)
        x=(yy-CENTER)/L;s=float(np.clip((abs(x)-.075)/.36,0,1))
        # Measured raised tips, with thinner trailing tip and central body
        # overlap. Wing section camber is inferred, not claimed measured.
        height=.005+.065*s**2.3;thick=.0015+.031*(1-s)**2
        for k in range(m+1):
            a=2*math.pi*k/m;co=math.cos(a);si=math.sin(a)
            if k==m:co=1.;si=0.
            sx=mid+rad*co;u=(sx-84)/L
            p.append([x,height+si*thick,.5-u]);uv.append([sx/1253,(yy/1253+(0 if si>=0 else 1))*.5])
            j,w=skin(float(u),x,wings,tail);jo.append(j);we.append(w)
    for i in range(len(rows)-1):
        for k in range(m):
            a=i*(m+1)+k;b=a+m+1;tri.extend([[a,b,a+1],[a+1,b,b+1]])
    for i in [0,len(rows)-1]:
        ring=[i*(m+1)+k for k in range(m)];c=len(p);q=np.mean(np.array([p[k] for k in ring]),0);p.append(q.tolist());uv.append(uv[ring[0]]);j,w=skin(float(.5-q[2]),float(q[0]),wings,tail);jo.append(j);we.append(w)
        for a,b in zip(ring,ring[1:]+ring[:1]):tri.append([c,a,b] if i==0 else [c,b,a])
    p,t,n,met=closed_metrics(p,tri,'spanwise swept wing '+side)
    root=0
    for q in p:
        u=.5-q[2]
        if F0<=u<=.998:
            mid,xr,yr=params(u,pr)
            if ((q[0]-mid)/xr)**2+(q[1]/yr)**2<1:root+=1
    if root<3:raise ValueError('wing floating root '+side)
    met['root_intersection_vertices']=root
    return uv_seam_split(p,t,n,np.array(uv),np.array(jo),np.array(we),met,len(rows)*(m+1))
def bake(rgb,mask,out):
    nearest=distance_transform_edt(~mask,return_distances=False,return_indices=True);upper=rgb[nearest[0],nearest[1]]
    # Side/front actual light underside color, not invented observed ventral
    # pattern. Distinct darker edge and source-colored anterior oral lip.
    yy,xx=np.mgrid[:1254,:1254];span=abs(yy-CENTER)/470
    light=np.array([181,178,169]);edge=np.array([100,100,97]);q=np.clip((span-.63)/.33,0,1)**2
    lower=np.uint8(light*(1-q[:,:,None])+edge*q[:,:,None]);lower[1150:1200]=[164,160,153];lower[1200:]=[39,38,37]
    a=out/'manta_skin.png';Image.fromarray(np.concatenate([upper,lower],0)).resize((1024,2048),Image.Resampling.LANCZOS).save(a)
    # Source dorsal lobe and side dorsal fin contain exact silhouettes.
    f=out/'manta_fins.png';Image.fromarray(rgb).resize((1024,1024),Image.Resampling.LANCZOS).save(f)
    return a,f
def motion(g,b):
    for name,(dur,cycles,amp,turn,pitch,loop) in CLIPS.items():
        dur*=1.17;amp*=.95
        tt=np.linspace(0,dur,int(dur*30)+1,dtype=np.float32);an={'name':name,'channels':[],'samplers':[]};ti=g.acc(tt,'SCALAR',5126,mm=True)
        for bi,(bone,pa,orig) in enumerate(b):
            arr=[]
            for z0 in tt/dur:
                z=float(z0);w=2*math.pi*cycles*z;s=z*z*(3-2*z);e=s if name=='Swim_Start' else 1-s if name=='Swim_Stop' else 1 if loop else math.sin(math.pi*z)**2
                if bone.startswith('wing_'):
                    _,side,row,depth=bone.split('_');sign=-1 if side=='l' else 1
                    angle=sign*amp*(.78 if depth=='inner' else 1.05)*math.sin(w-int(row)*.21-(0 if depth=='inner' else .40))*e
                    arr.append(quat_axis(angle+turn*sign*.07*e,2))
                elif bone.startswith('tail'):
                    i=3 if bone=='tail' else int(bone.split('_')[1]);arr.append(quat_axis(.06*math.sin(w-i*.45)*e+turn*.12*e,1))
                elif bone.startswith('cephalic'):
                    sign=-1 if bone.endswith('l') else 1;arr.append(quat_axis(sign*(.055 if name!='Feed' else .20)*math.sin(w-.4)*e,2))
                else:arr.append(quat_axis(pitch*math.sin(w)*e,0))
            ai=g.acc(np.array(arr,dtype='<f4'),'VEC4',5126);an['samplers'].append({'input':ti,'output':ai,'interpolation':'LINEAR'});an['channels'].append({'sampler':len(an['samplers'])-1,'target':{'node':bi+1,'path':'rotation'}})
        g.j['animations'].append(an)
def produce(reference,out,lod):
    if sha(reference)!=SOURCE:raise ValueError('exact original mismatch')
    rgb=np.asarray(Image.open(reference));masks,bounds,anchors=panel(rgb);pr=profiles();b,w,t=rig();bm=body(pr,w,t,lod);ws=[('wing_l',wing('l',masks[0],pr,w,t,lod)),('wing_r',wing('r',masks[0],pr,w,t,lod))]
    def contains(q,pr):
        u=.5-q[2]
        if not F0<=u<=.998:return False
        mid,xr,yr=params(u,pr);x=q[0]-mid
        return (x/xr)**2+(q[1]/yr)**2<.96
    def root(_):return [1,0,0,0],[1.,0,0,0]
    def lobe(q,sign):
        x,s=q;u=(x-84)/L;span=abs(s-CENTER)/L
        # Front and side show distinct downward curled cephalic lobes, not
        # flat detached triangles. Keep observed dorsal outer projection.
        f=float(np.clip((204-x)/120,0,1));y=.004-.047*f+.012*((s-383)/38)**2
        return np.array([sign*span,y,.5-u])
    def dors(q):
        sx,sy=q;return np.array([0.,(1087-sy)/631,.5-(sx-18)/631])
    fs=[('cephalic_l',fin('cephalic_l',LOBE,lambda q:lobe(q,-1),(0,1,0),.008,18,pr,lod,contains,root)),('cephalic_r',fin('cephalic_r',LOBE,lambda q:lobe(q,1),(0,1,0),.008,19,pr,lod,contains,root)),('dorsal',fin('dorsal',DORSAL,dors,(1,0,0),.005,1,pr,lod,contains,root))]
    out.mkdir(parents=True,exist_ok=False);tex,ft=bake(rgb,masks[0],out)
    g=GLB('Sea Ledger independent manta source loft');j=g.j
    j['materials']=[{'name':'Observed dorsal, inferred light ventral and dark recessed mouth','pbrMetallicRoughness':{'baseColorTexture':{'index':g.tx(tex,'image/png')},'metallicFactor':0,'roughnessFactor':.48}},{'name':'Observed cephalic and dorsal fins','pbrMetallicRoughness':{'baseColorTexture':{'index':g.tx(ft,'image/png')},'metallicFactor':0,'roughnessFactor':.49}}]
    j['nodes'].append({'name':'zoo_manta','children':[1]})
    for name,pa,o in b:j['nodes'].append({'name':name,'translation':(np.array(o)-(np.array(b[pa][2]) if pa is not None else 0)).tolist()})
    for i,(_,pa,_) in enumerate(b):
        if pa is not None:j['nodes'][pa+1].setdefault('children',[]).append(i+1)
    ib=np.tile(np.eye(4),(len(b),1,1));ib[:,3,:3]=-np.array([x[2] for x in b]);j['skins'].append({'joints':list(range(1,len(b)+1)),'skeleton':1,'inverseBindMatrices':g.acc(ib.reshape(-1,16).astype('<f4'),'MAT4',5126)})
    prim=[]
    for mat,group in enumerate([[bm]+[v for _,v in ws],[v for _,v in fs]]):
        offsets=np.cumsum([0]+[len(x[0]) for x in group[:-1]]);p=np.concatenate([x[0] for x in group]);tri=np.concatenate([x[1]+i for x,i in zip(group,offsets)]);n=np.concatenate([x[2] for x in group]);uv=np.concatenate([x[3] for x in group]);jo=np.concatenate([x[4] for x in group]);we=np.concatenate([x[5] for x in group])
        if not np.isfinite(p).all() or np.max(abs(we.sum(1)-1))>1e-6:raise ValueError('invalid weighted geometry')
        att={'POSITION':g.acc(p.astype('<f4'),'VEC3',5126,34962,True),'NORMAL':g.acc(n.astype('<f4'),'VEC3',5126,34962),'TEXCOORD_0':g.acc(uv.astype('<f4'),'VEC2',5126,34962),'JOINTS_0':g.acc(jo.astype('u1'),'VEC4',5121,34962),'WEIGHTS_0':g.acc(we.astype('<f4'),'VEC4',5126,34962)}
        prim.append({'attributes':att,'indices':g.acc(tri.reshape(-1).astype('<u2'),'SCALAR',5123,34963),'material':mat})
    j['meshes'].append({'name':'recessed-mouth core and swept wing sections with three separate root-overlapped fins','primitives':prim});j['nodes'].append({'name':'manta mesh','mesh':0,'skin':0});j['nodes'][0]['children'].append(len(j['nodes'])-1)
    motion(g,b);glb=out/'zoo_manta_original.glb';g.save(glb)
    met={'body':bm[-1],**{n:v[-1] for n,v in ws},**{n:v[-1] for n,v in fs}}
    rec={'schema':'sea-ledger-manta-producer-v1','source_sha256':sha(reference),'species':'manta','asset_key':'zoo_manta','lod':lod,'panel_bounds':bounds,'measured_anchors':anchors,'geometry':met,'triangles':sum(v['triangles'] for v in met.values()),'bone_count':len(b),'clips':list(CLIPS),'glb_sha256':sha(glb),'glb':glb.name,'textures':{'body':sha(tex),'fins':sha(ft)},'anatomical_limit':'Ventral underside unseen; oral cavity shape and cephalic scoop interpreted from three views without internal gill anatomy. Five separate closed fins overlap roots; not single-solid print.','measured_repair':'V1 native motion passed but actual dorsal render exposed straight trailing wing edges from disconnected longitudinal rows, and atlas-half stripes. V2 used measured lateral rows for swept concave wing plan with separate root-overlapped wings, and duplicated atlas seam UV vertices without changing position or skin.','status':'REVIEW_HOLD','visual_approval':False,'native_render_verified':False,'production_activation':False}
    (out/'receipt.json').write_text(json.dumps(rec,indent=2)+'\n');return rec
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('--reference',type=Path,required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--lod',choices=('pc','mobile'),required=True);a=p.parse_args();print(json.dumps(produce(a.reference,a.output,a.lod)))
