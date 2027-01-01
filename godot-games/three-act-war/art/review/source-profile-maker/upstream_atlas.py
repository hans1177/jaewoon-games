"""Optional pinned MIT xatlas component integration; visible color evidence only."""
import json,pathlib,struct,subprocess,tempfile,hashlib
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt
UPSTREAM='f700c7790aaa030e794b52ba7791a05c085faf0c'
VERIFIED_TOOL_SHA256='d1fdcd4afbad2e462b7733f1571309fde3ba8e7ee67f5c4e54e952b4d6eb6cbf'

def hashfile(p): return hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()

def normals(g):
    if 'normals' in g:return np.asarray(g['normals'],np.float32)
    v=np.asarray(g['vertices'],np.float32);f=np.asarray(g['triangles'],np.uint32)
    a=v[f];n=np.zeros_like(v);nf=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0])
    for k in range(3):np.add.at(n,f[:,k],nf)
    for i in range(g['rings']):
        j=i*(g['sides']+1);k=j+g['sides'];n[j]=n[k]=n[j]+n[k]
    n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-10)
    return n

def tool_identity(tool,source_root=None,receipt=None):
    actual=hashfile(tool)
    if bool(source_root)!=bool(receipt):raise ValueError('xatlas source root and build receipt must be supplied together')
    if receipt is not None:
        import verified_xatlas_build
        proof=verified_xatlas_build.verify(tool,source_root,receipt)
        return {'upstream_commit':UPSTREAM,'license':'MIT','tool_sha256':actual,'verified_local_build':proof}
    if actual!=VERIFIED_TOOL_SHA256:raise ValueError('xatlas executable not the exact independently verified build; use verified_xatlas_build.py')
    return {'upstream_commit':UPSTREAM,'license':'MIT','tool_sha256':actual,'verified_build':'original exact review executable'}

def unwrap(g,tool,work,expected_sha):
    if hashfile(tool)!=expected_sha:raise ValueError('xatlas executable changed after receipt validation')
    v=np.asarray(g['vertices'],dtype='<f4')
    n=np.ascontiguousarray(normals(g),dtype='<f4')
    f=np.asarray(g['triangles'],dtype='<u4')
    material=np.asarray(g.get('face_material',np.zeros(len(f))),dtype='<u4')
    if len(material)!=len(f):raise ValueError('face material labels must match triangles')
    inp=struct.pack('<4sII',b'UVAT',len(v),len(f))+v.tobytes()+n.tobytes()+f.tobytes()+material.tobytes()
    with tempfile.TemporaryDirectory(dir=work) as tmp:
        src=pathlib.Path(tmp)/'input.uvat';dst=pathlib.Path(tmp)/'output.xat';src.write_bytes(inp)
        subprocess.run([str(tool.resolve()),str(src),str(dst)],check=True,timeout=60,capture_output=True)
        b=dst.read_bytes()
    if len(b)<32:raise ValueError('truncated xatlas receipt')
    magic,w,h,ch,nv,ni,ac,util=struct.unpack_from('<4s6If',b)
    if magic!=b'XAT1' or ac!=1 or not (0<w<=4096 and 0<h<=4096) or ni!=f.size or len(b)!=32+20*nv+4*ni+4*w*h:
        raise ValueError('unsupported xatlas output')
    r=np.frombuffer(b,dtype=[('xref','<u4'),('atlas','<i4'),('chart','<i4'),('uv','<f4',(2,))],count=nv,offset=32)
    x=r['xref'];uv=r['uv'];nidx=np.frombuffer(b,dtype='<u4',count=ni,offset=32+20*nv).reshape(-1,3)
    if (x.max()>=len(v) or nidx.max()>=nv or (r['chart']<0).any() or (r['atlas']!=0).any()
        or not np.isfinite(uv).all() or uv.min()<0 or uv.max()>1 or not np.array_equal(x[nidx],f)):
        raise ValueError('xatlas did not preserve exact source geometry')
    packed=np.frombuffer(b,dtype='<u4',count=w*h,offset=32+20*nv+4*ni).reshape(h,w)
    result={**g,'vertices':v[x].tolist(),'normals':n[x].tolist(),'triangles':nidx.tolist(),'uv':uv.tolist(),'chart_id':r['chart'].tolist(),
      'atlas':{'width':w,'height':h,'charts':ch,'utilization':util,'input_vertices':len(v),'output_vertices':len(x),'triangles':len(f),
      'xref_exact':True,'upstream_commit':UPSTREAM,'license':'MIT','tool_sha256':hashfile(tool)}}
    return result,packed

def bake(g,profile,image,packed):
    w,h=g['atlas']['width'],g['atlas']['height'];src=np.asarray(image.convert('RGB'))
    masks=[]
    for v in ('front','side','rear'):
        m=Image.new('1',image.size);d=ImageDraw.Draw(m)
        for poly in profile.get('mask_regions',{}).get(v,[profile['masks'][v]]):d.polygon([tuple(q) for q in poly],fill=1)
        for exclude in profile.get('excluded_masks',{}).get(v,[]):d.polygon([tuple(q) for q in exclude],fill=0)
        masks.append(np.asarray(m))
    pigment_excluded=None
    if 'pigment_filter' in profile:
        filt=profile['pigment_filter'];signed=src.astype(np.int16)
        if set(filt)-{'reject_teal_min_gr','reject_teal_min_br','basis'}:raise ValueError('unsupported pigment filter')
        if not 5<=filt['reject_teal_min_gr']<=60 or not 5<=filt['reject_teal_min_br']<=60:raise ValueError('pigment isolation outside measured review bounds')
        excluded=(signed[:,:,1]-signed[:,:,0]>=filt['reject_teal_min_gr'])&(signed[:,:,2]-signed[:,:,0]>=filt['reject_teal_min_br'])
        pigment_excluded=[int((m&excluded).sum()) for m in masks]
        masks=[m&~excluded for m in masks]
    fallback=np.median(np.concatenate([src[m] for m in masks]),axis=0)
    inner=fallback*.42
    if 'inner_pigment_mask' in profile:
        m=Image.new('1',image.size);ImageDraw.Draw(m).polygon([tuple(q) for q in profile['inner_pigment_mask']['polygon']],fill=1);pix=src[np.asarray(m)]
        if len(pix):inner=np.median(pix,axis=0)
    def color(p,n,role):
        if role==1:return np.broadcast_to(inner,(len(p),3)).copy(),np.zeros(len(p),bool)
        scale=profile['pixels_per_m'];c=profile['view_centers_px']
        cols=[c[0]+scale*p[:,0],c[1]-scale*p[:,1],c[2]-scale*p[:,0]]
        py=np.rint(profile['floor_px']-scale*p[:,2]).astype(int)
        weights=[np.maximum(-n[:,1],0)**4,np.abs(n[:,0])**4,np.maximum(n[:,1],0)**4]
        value=np.zeros((len(p),3));total=np.zeros(len(p))
        for k,px in enumerate(cols):
            ix=np.rint(px).astype(int);iy=np.clip(py,0,src.shape[0]-1);xx=np.clip(ix,0,src.shape[1]-1)
            valid=(ix==xx)&(py==iy)&masks[k][iy,xx]
            ww=valid*weights[k];value+=src[iy,xx]*ww[:,None];total+=ww
        out=np.broadcast_to(fallback,(len(p),3)).copy()
        good=total>1e-6;out[good]=value[good]/total[good,None]
        return out,good
    v=np.asarray(g['vertices']);n=np.asarray(g['normals']);f=np.asarray(g['triangles']);chart=np.asarray(g['chart_id'])
    uv=np.asarray(g['uv'])*np.array([w,h])
    pix=np.zeros((h,w,3),float);owner=np.full((h,w),-1,np.int32);hit=np.zeros((h,w),np.uint16);supported=np.zeros((h,w),bool);conflicts=zero=0
    roles=g.get('face_material',[0]*len(f))
    for fi,face in enumerate(f):
        t=uv[face];lo=np.maximum(0,np.floor(t.min(axis=0)).astype(int));hi=np.minimum([w-1,h-1],np.ceil(t.max(axis=0)).astype(int))
        if np.any(hi<lo):continue
        yy,xx=np.mgrid[lo[1]:hi[1]+1,lo[0]:hi[0]+1];a=t[0];b=t[1]-a;d=t[2]-a;den=b[0]*d[1]-b[1]*d[0]
        if abs(den)<1e-10:zero+=1;continue
        qx=xx+.5-a[0];qy=yy+.5-a[1];u=(qx*d[1]-qy*d[0])/den;z=(b[0]*qy-b[1]*qx)/den;v0=1-u-z;ok=(u>1e-6)&(z>1e-6)&(v0>1e-6)
        if not ok.any():continue
        y=yy[ok];x=xx[ok];weights=np.stack([v0[ok],u[ok],z[ok]],axis=1);cid=int(chart[face[0]])
        if np.any(chart[face]!=cid):raise ValueError('split triangle across charts')
        conflicts+=int(((owner[y,x]>=0)&(owner[y,x]!=cid)).sum());hit[y,x]+=1
        p=weights@v[face];norm=weights@n[face];norm/=np.maximum(np.linalg.norm(norm,axis=1,keepdims=True),1e-9)
        c,s=color(p,norm,int(roles[fi]));pix[y,x]=c;owner[y,x]=cid;supported[y,x]=s
    occ=owner>=0
    if conflicts:raise ValueError('xatlas cross chart raster conflict')
    dist,nearest=distance_transform_edt(~occ,return_indices=True)
    chartid=(packed&0x1fffffff).astype(np.int32);has=(packed&0x80000000)!=0
    fill=(~occ)&has&(dist<=5)&(chartid==owner[tuple(nearest)])
    pix[fill]=pix[tuple(nearest)][fill];pix[(~occ)&(~fill)]=fallback
    info={'source_supported_texels':int(supported.sum()),'occupied_texels':int(occ.sum()),
      'source_support_ratio':float(supported.sum()/max(1,occ.sum())),'cross_chart_conflicts':conflicts,
      'strict_overlap_pixels':int((hit>1).sum()),'degenerate_uv_triangles':zero,'chart_padding_filled':int(fill.sum()),
      'hidden_fallback':'median measured source pigment, not source-supported detail'}
    if pigment_excluded is not None:info['pigment_excluded_source_pixels_front_side_rear']=pigment_excluded
    return Image.fromarray(np.clip(pix,0,255).astype('uint8'),'RGB'),info
