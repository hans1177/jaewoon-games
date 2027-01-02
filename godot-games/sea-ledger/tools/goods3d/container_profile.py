#!/usr/bin/env python3
"""Source-backed closed-container profile of the existing Godot goods baker.
Only exact whale_oil original and measured source receipt; no new placement,
recipe for contents, activation, or generic inferred source approval.
"""
import argparse, hashlib, io, json, math, struct
from pathlib import Path
from collections import Counter
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import median_filter

SOURCE_SHA='48cf93ee3ac91e9f54da67ab097f805ce99fe88c31b5a15e7a86344fbabb330f'
RUNTIME_SHA='02e9bb479436b7c72919590e77ad38cbf8f96044b9fdafb3de02f63735f09c6f'
RECEIPT_SHA='422b48204e749328019736c30d7bc327f61957f78f314ee79173cea4c9ac002b'

def sha(raw): return hashlib.sha256(raw).hexdigest()
def blob(raw): return hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest()
def glb(raw):
    magic,version,sz=struct.unpack_from('<4sII',raw)
    if (magic,version,sz)!=(b'glTF',2,len(raw)): raise ValueError('invalid GLB')
    n,typ=struct.unpack_from('<I4s',raw,12)
    if typ!=b'JSON':raise ValueError('invalid GLB JSON')
    doc=json.loads(raw[20:20+n])
    bsz,btyp=struct.unpack_from('<I4s',raw,20+n)
    if btyp!=b'BIN\0' or bsz!=len(raw)-28-n:raise ValueError('invalid GLB BIN')
    return doc,raw[28+n:]
def read_geometry(raw):
    j,b=glb(raw)
    if len(j['meshes'])!=1 or len(j['meshes'][0]['primitives'])!=1:raise ValueError('unknown existing goods geometry')
    p=j['meshes'][0]['primitives'][0]
    def read(i,dtype,dims):
        a=j['accessors'][i];v=j['bufferViews'][a['bufferView']]
        if v.get('byteStride') or v.get('buffer',0)!=0:raise ValueError('unknown buffer layout')
        off=v.get('byteOffset',0)+a.get('byteOffset',0)
        return np.frombuffer(b,dtype=dtype,count=a['count']*dims,offset=off).reshape(-1,dims)
    return read(p['attributes']['POSITION'],'<f4',3),read(p['indices'],'<u4',1).reshape(-1,3)
def evidence(raw,source,receipt):
    if (receipt.get('schema')!='sea-ledger-original-source-art-v1' or receipt.get('platform')!='godot'
        or receipt.get('target_asset_key')!='whale_oil' or receipt.get('source_origin')!='generated_original'
        or receipt.get('source_kind')!='supplemental_side_rear_top_trade_good_reference'
        or receipt.get('project_original') is not True or receipt.get('production_activation') is not False
        or receipt.get('source_semantics_verified') is not False
        or receipt.get('source_sha256')!=sha(source) or receipt.get('source_git_blob')!=blob(source)
        or receipt.get('source_bytes')!=len(source) or receipt.get('source_path')!='tools/goods3d/references/whale_oil_side_rear_top_reference.png'
        or receipt.get('existing_runtime',{}).get('model_git_blob')!=blob(raw)
        or receipt.get('existing_runtime',{}).get('model_bytes')!=len(raw)
        or receipt.get('existing_runtime',{}).get('model_path')!='assets/goods3d_glb/whale_oil.glb'):
        raise ValueError('exact current original and source receipt required')
def panels(source):
    im=np.array(Image.open(io.BytesIO(source)).convert('RGB'))
    if im.shape!=(1024,1536,3):raise ValueError('unrecognized 3-view layout')
    bg=np.median(im[:40].reshape(-1,3),axis=0)
    obs=[]
    for off in (0,512,1024):
        rgb=im[:,off:off+512]
        mask=np.linalg.norm(rgb.astype(float)-bg,axis=2)>28.
        ys,xs=np.where(mask)
        if not len(xs) or len(xs)<.15*mask.size:raise ValueError('foreground missing')
        a,z=int(ys.min()),int(ys.max())+1
        if z-a<400 or a<40 or z>1000:raise ValueError('panel bounds uncertain')
        l=[];r=[]
        for y in range(a,z):
            q=np.flatnonzero(mask[y])
            if not len(q):raise ValueError('disconnected vertical profile')
            l.append(q[0]);r.append(q[-1])
        obs.append({'rgb':rgb,'mask':mask,'y0':a,'y1':z,'left':np.array(l),'right':np.array(r),'bbox':[int(xs.min()+off),a,int(xs.max()+off+1),z]})
    return obs
def shape(side):
    width=side['right']-side['left']+1
    med=float(np.median(width[len(width)//4:3*len(width)//4]))
    selected=np.flatnonzero(width>=.97*med)
    start,end=int(selected[0]),int(selected[-1])
    # Reject partly visible/split/non-cylindrical geometry instead of inventing.
    if end-start<.82*len(width) or med/(end-start)<.55 or med/(end-start)>.9:
        raise ValueError('closed near-axisymmetric side profile not supported')
    radius=median_filter(width.astype(float)*.5,size=5)[start:end+1]
    elevation=math.atan2(((start)+(len(width)-1-end))*.5,med*.5)
    if elevation<.01 or elevation>.25:raise ValueError('side projection elevation uncertain')
    return radius,start,end,elevation
def jpeg(rgb):
    out=io.BytesIO();Image.fromarray(np.clip(rgb,0,255).astype(np.uint8),'RGB').save(out,'JPEG',quality=92,subsampling=0)
    return out.getvalue()
def bake(obs,side_px,cap_px):
    # Directional source sampling. Two real opposing side views provide the
    # circumferential wood color; seam blends nearby evidence, not background.
    h,w=side_px//2,side_px
    phi=(np.arange(w)+.5)*2*math.pi/w
    ss=np.sin(phi)*.94
    colors=[]
    for p in obs[:2]:
        _,a,b,_=shape(p)
        row=np.rint(np.linspace(a,b,h)).astype(int)
        mid=(p['left'][row]+p['right'][row])*.5
        half=(p['right'][row]-p['left'][row])*.5
        x=np.rint(mid[:,None]+half[:,None]*ss).astype(int)
        colors.append(p['rgb'][p['y0']+row[:,None],x].astype(float))
    mix=np.clip((np.cos(phi)+.2)/.4,0,1)[None,:,None]
    wall=colors[0]*mix+colors[1]*(1-mix)
    # Exact observed oblique lid panel (conservative inner ellipse avoids
    # silhouette/background/chamfer). Hidden underside repeats wood only,
    # explicitly inferred; no content or invisible mechanism is modeled.
    p=obs[2]
    x0,y0,x1,y1=p['bbox'];x0-=1024;x1-=1024
    cx=(x0+x1-1)*.5;rx=(x1-x0)*.44
    cy=y0+(y1-y0)*.238;ry=(y1-y0)*.205
    q=(np.arange(cap_px)+.5)*2/cap_px-1
    xx,yy=np.meshgrid(q,q)
    length=np.maximum(1,np.sqrt(xx*xx+yy*yy))
    xf=np.rint(cx+rx*xx/length).astype(int);yf=np.rint(cy+ry*yy/length).astype(int)
    if not p['mask'][yf,xf].all():raise ValueError('lid texture panel includes background')
    cap=p['rgb'][yf,xf]
    return jpeg(wall),jpeg(cap)
def geometry(radius,old,segments,levels):
    # Reuse existing cargo lathe geometry convention: y up, radial x/z
    # rings, triangle strip, closed caps. Radius is measured from source,
    # not a hand-placed set of primitive cylinders or decorative objects.
    lo=old.min(0);hi=old.max(0);center=(lo+hi)*.5;height=float(hi[1]-lo[1])
    t=np.linspace(0,1,levels)
    rr=np.interp(1-t,np.linspace(0,1,len(radius)),radius)*height/(len(radius)-1)
    slope=np.gradient(rr,t*height)
    positions=[];normals=[];uv=[];faces=[]
    for k in range(levels):
        for i in range(segments+1):
            a=2*math.pi*i/segments; c,s=math.cos(a),math.sin(a)
            positions.append([center[0]+rr[k]*c,lo[1]+height*t[k],center[2]+rr[k]*s])
            v=np.array([c,-slope[k],s]);normals.append(v/np.linalg.norm(v));uv.append([i/segments,1-t[k]])
    for k in range(levels-1):
        for i in range(segments):
            a=k*(segments+1)+i;b=a+segments+1
            faces.extend([(a,b,b+1),(a,b+1,a+1)])
    wall=(np.array(positions),np.array(normals),np.array(uv),np.array(faces))
    pp=[];nn=[];uu=[];ff=[]
    for top in (False,True):
        start=len(pp);k=levels-1 if top else 0;n=[0,1 if top else -1,0]
        pp.append([center[0],lo[1]+height*t[k],center[2]]);nn.append(n);uu.append([.5,.5])
        for i in range(segments):
            ang=2*math.pi*i/segments;c,s=math.cos(ang),math.sin(ang)
            pp.append([center[0]+rr[k]*c,lo[1]+height*t[k],center[2]+rr[k]*s]);nn.append(n);uu.append([.5+.5*c,.5+.5*s])
        for i in range(segments):
            a=start+1+i;b=start+1+(i+1)%segments
            ff.append((start,b,a) if top else (start,a,b))
    cap=(np.array(pp),np.array(nn),np.array(uu),np.array(ff))
    return wall,cap
def merge(meshes):
    v=np.concatenate([m[0] for m in meshes])
    f=[];offset=0
    for m in meshes:
        f.extend(m[3]+offset);offset+=len(m[0])
    return v,np.array(f)
def audit(v,f):
    _,inv=np.unique(np.round(v,6),axis=0,return_inverse=True)
    tri=inv[f];edges=Counter(tuple(sorted((int(row[i]),int(row[(i+1)%3])))) for row in tri for i in range(3))
    area=np.linalg.norm(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]),axis=1)
    return {'triangles':len(f),'vertices':len(v),'welded_boundary_edges':sum(n==1 for n in edges.values()),'welded_nonmanifold_edges':sum(n>2 for n in edges.values()),'degenerate_faces':int((area<1e-10).sum())}
def normalized_mask(mask,n=256):
    y,x=np.where(mask)
    crop=Image.fromarray(np.uint8(mask[y.min():y.max()+1,x.min():x.max()+1])*255)
    scale=(n-12)/max(crop.size);size=tuple(max(1,round(a*scale)) for a in crop.size)
    bg=Image.new('L',(n,n));bg.paste(crop.resize(size,Image.Resampling.NEAREST),((n-size[0])//2,(n-size[1])//2))
    return np.array(bg)>127
def silhouette(v,f,elev,n=256):
    xy=np.stack([v[:,2],-v[:,1]*math.cos(elev)+v[:,0]*math.sin(elev)],axis=1)
    lo=xy.min(0);hi=xy.max(0);size=hi-lo
    p=(xy-(lo+hi)*.5)*(n-12)/max(size)+n/2
    im=Image.new('L',(n,n));d=ImageDraw.Draw(im)
    for row in p[f]:d.polygon([tuple(x) for x in row],fill=255)
    return np.array(im)>127
def score(a,b): return float((a&b).sum()/max(1,(a|b).sum()))
def encode_mesh(meshes,images):
    # Existing goods baker GLB container / PBR fields. No renderer-dependent
    # proprietary data. Explicit UV, positions, normals and JPEG source bake.
    data=bytearray();views=[];acc=[];prims=[]
    def append(raw,target=None):
        data.extend(b'\0'*(-len(data)%4));off=len(data);data.extend(raw)
        v={'buffer':0,'byteOffset':off,'byteLength':len(raw)}
        if target:v['target']=target
        views.append(v);return len(views)-1
    def accessor(array,kind,component,target,bounds=False):
        dtype='<f4' if component==5126 else '<u4'
        a=np.asarray(array,dtype=dtype)
        n={'VEC3':3,'VEC2':2,'SCALAR':1}[kind];a=a.reshape(-1,n)
        row={'bufferView':append(a.tobytes(),target),'componentType':component,'count':len(a),'type':kind}
        if bounds:row.update(min=a.min(0).astype(float).tolist(),max=a.max(0).astype(float).tolist())
        acc.append(row);return len(acc)-1
    for i,(p,n,u,f) in enumerate(meshes):
        prims.append({'attributes':{'POSITION':accessor(p,'VEC3',5126,34962,True),
                    'NORMAL':accessor(n,'VEC3',5126,34962),'TEXCOORD_0':accessor(u,'VEC2',5126,34962)},
                    'indices':accessor(f,'SCALAR',5125,34963),'material':i,'mode':4})
    img=[{'bufferView':append(b),'mimeType':'image/jpeg'} for b in images]
    data.extend(b'\0'*(-len(data)%4))
    doc={'asset':{'version':'2.0','generator':'Sea Ledger existing goods closed-container profile'},'scene':0,'scenes':[{'nodes':[0]}],
         'nodes':[{'mesh':0,'name':'Closed trade container'}],'meshes':[{'primitives':prims}],
         'materials':[{'name':name,'pbrMetallicRoughness':{'baseColorTexture':{'index':i},'roughnessFactor':.8,'metallicFactor':0.0}} for i,name in enumerate(('Source wood side','Source wood lid / inferred underside'))],
         'images':img,'textures':[{'source':i,'sampler':0} for i in range(2)],'samplers':[{'magFilter':9729,'minFilter':9987,'wrapS':10497,'wrapT':33071}],
         'accessors':acc,'bufferViews':views,'buffers':[{'byteLength':len(data)}]}
    js=json.dumps(doc,separators=(',',':')).encode();js+=b' '*(-len(js)%4)
    return struct.pack('<4sII',b'glTF',2,28+len(js)+len(data))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(data),b'BIN\0')+bytes(data)
def run(old_path,source_path,receipt_path,out):
    oldraw=old_path.read_bytes();source=source_path.read_bytes();receipt_raw=receipt_path.read_bytes()
    if (sha(oldraw),sha(source),sha(receipt_raw))!=(RUNTIME_SHA,SOURCE_SHA,RECEIPT_SHA):
        raise ValueError('unreviewed source revision; exact current profile only')
    rec=json.loads(receipt_raw)
    evidence(oldraw,source,rec)
    old,faces=read_geometry(oldraw);obs=panels(source);radius,a,b,e=shape(obs[0])
    # Rear silhouette is held out from geometry fit. Both use same orthographic
    # projected normalization for existing and candidate, not archived IoU.
    target=normalized_mask(obs[1]['mask']);before=score(silhouette(old,faces,e),target)
    report={'source_sha256':sha(source),'source_receipt_sha256':sha(receipt_path.read_bytes()),
            'runtime_sha256':sha(oldraw),'profile':'source_axisymmetric_closed_container_v1',
            'source_bounds':[p['bbox'] for p in obs],'profile_rows':[a,b],
            'elevation_radians':e,'legacy_rear_iou_same_metric':before,'legacy_geometry':audit(old,faces),
            'production_activation':False,'visual_approval':False,'native_render_verified':False,
            'hidden_surface_note':'Underside wood texture inferred from lid; contents and unseen inner geometry not modeled.',
            'candidate_status':'REVIEW_HOLD','outputs':[]}
    # Material bake uses original exact source only; no arbitrary recolor.
    out.mkdir(parents=True,exist_ok=False)
    for name,seg,lev,px,cp in [('pc',48,80,512,256),('mobile',32,48,256,128)]:
        mesh=geometry(radius,old,seg,lev);v,f=merge(mesh);stats=audit(v,f)
        after=score(silhouette(v,f,e),target)
        if after<=before+.02 or any(stats[k] for k in ('welded_boundary_edges','welded_nonmanifold_edges','degenerate_faces')):
            raise ValueError('no measured closed-mesh benefit; keep original')
        raw=encode_mesh(mesh,bake(obs,px,cp))
        dest=out/(name+'.glb');dest.write_bytes(raw)
        report['outputs'].append({'variant':name,'file':dest.name,'sha256':sha(raw),'bytes':len(raw),'rear_iou_same_metric':after,**stats})
        Image.fromarray(np.uint8(silhouette(v,f,e))*255).save(out/(name+'_rear_mask.png'))
    Image.fromarray(np.uint8(target)*255).save(out/'source_rear_mask.png')
    Image.fromarray(np.uint8(silhouette(old,faces,e))*255).save(out/'legacy_rear_mask.png')
    (out/'container_receipt.json').write_text(json.dumps(report,indent=2)+'\n')
    return report
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--source',type=Path,required=True);p.add_argument('--reference',type=Path,required=True)
    p.add_argument('--receipt',type=Path,required=True);p.add_argument('--out',type=Path,required=True)
    a=p.parse_args()
    if 'godot-games' in Path(__file__).resolve().parts and a.out.resolve().is_relative_to(Path(__file__).resolve().parents[4]):
        raise SystemExit('external review directory required')
    print(json.dumps(run(a.source,a.reference,a.receipt,a.out),indent=2))
if __name__=='__main__':main()
