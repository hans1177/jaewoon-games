#!/usr/bin/env python3
"""Review-only source-profile component producer. No game registration or approval.

Ported from the measured three-view crown approach; no procedural substitute
for unsupported body/armor geometry. Output is a source-derived component,
not a complete character or a production-ready rig.
"""
import argparse, hashlib, io, json, math, pathlib, struct
import subprocess, sys, tempfile, os, fcntl
from contextlib import contextmanager
import numpy as np
from PIL import Image, ImageDraw
from scipy.interpolate import PchipInterpolator

def sha(p):
    return hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()

def key(obj):
    return hashlib.sha256(json.dumps(obj,sort_keys=True,separators=(',',':')).encode()).hexdigest()

def dump(p,obj):
    # Atomic same-filesystem publication. Previous manifest survives an
    # interrupted write; incomplete stage files cannot match its hashes.
    fd,tmp=tempfile.mkstemp(prefix='.maker-tmp-',dir=p.parent)
    try:
        with os.fdopen(fd,'w',encoding='utf-8') as f:
            f.write(json.dumps(obj,sort_keys=True,separators=(',',':'))+'\n')
            f.flush();os.fsync(f.fileno())
        os.replace(tmp,p)
    finally:
        if os.path.exists(tmp):os.unlink(tmp)

class BusyOutput(RuntimeError):pass

@contextmanager
def exclusive_output(out):
    out.mkdir(parents=True,exist_ok=True)
    # Persistent inode; never unlink while another worker may hold it.
    fd=os.open(out/'.maker.lock',os.O_RDWR|os.O_CREAT|os.O_NOFOLLOW,0o600)
    try:
        try:fcntl.flock(fd,fcntl.LOCK_EX|fcntl.LOCK_NB)
        except BlockingIOError:raise BusyOutput('BUSY_OUTPUT: another maker owns this output directory')
        yield
    finally:
        os.close(fd)

def bind_output(out,identity,prior):
    binding=out/'binding.json'
    if binding.is_symlink() or (out/'manifest.json').is_symlink():raise ValueError('symlink identity files not supported')
    if binding.exists():
        if json.loads(binding.read_text())!=identity:raise ValueError('OUTPUT_IDENTITY_CONFLICT: choose separate asset/component/source output')
    else:
        if prior:
            # Backward-compatible migration of exact prior manifests only.
            if any(prior.get(k)!=identity[k] for k in ('asset_id','component','source_sha256')):
                raise ValueError('OUTPUT_IDENTITY_CONFLICT: previous manifest belongs to another component/source')
        elif any(p.name!='.maker.lock' for p in out.iterdir()):
            raise ValueError('OUTPUT_IDENTITY_MISSING: unowned nonempty directory; choose clean output')
        dump(binding,identity)
    if prior and any(prior.get(k)!=identity[k] for k in ('asset_id','component','source_sha256')):
        raise ValueError('OUTPUT_MANIFEST_CONFLICT: identity does not match manifest')

def mask(size, poly):
    im=Image.new('1',size); ImageDraw.Draw(im).polygon([tuple(p) for p in poly],fill=1)
    return np.asarray(im)

def reconstruct(profile, size, rings, sides):
    # Extract aligned section widths from front and rear and depth from side.
    # Preserve only shared unoccluded slice bounds; no guessed silhouette fill.
    points=profile['masks']; centers=profile['view_centers_px']; scale=profile['pixels_per_m']
    masks=[mask(size,points[v]) for v in ('front','side','rear')]
    rec=[]
    for py in range(*profile['sample_rows']):
        f,s,r=(np.flatnonzero(m[py]) for m in masks)
        if min(len(f),len(s),len(r))<3: continue
        fl,fr=(f[0]-centers[0])/scale,(f[-1]-centers[0])/scale
        rl,rr=(centers[2]-r[-1])/scale,(centers[2]-r[0])/scale
        dl,dr=(centers[1]-s[-1])/scale,(centers[1]-s[0])/scale
        lo,hi=max(fl,rl),min(fr,rr)
        if lo>=hi: continue
        rec.append([py,lo,hi,dl,dr])
    a=np.array(rec)
    if len(a)<3 or np.any(np.diff(a[:,0])<=0): raise ValueError('insufficient source-visible profiles')
    rows=np.linspace(a[0,0],a[-1,0],rings)
    ps=np.array([PchipInterpolator(a[:,0],a[:,i])(rows) for i in range(1,5)]).T
    # Elliptical section regularization is explicit, not a claim about hidden shapes.
    ang=np.linspace(0,2*np.pi,sides+1)
    xs=(ps[:,0]+ps[:,1])[:,None]/2+(ps[:,1]-ps[:,0])[:,None]/2*np.cos(ang)
    ys=(ps[:,2]+ps[:,3])[:,None]/2+(ps[:,3]-ps[:,2])[:,None]/2*np.sin(ang)
    zs=np.broadcast_to(((profile['floor_px']-rows)/scale)[:,None],xs.shape)
    v=np.stack([xs,ys,zs],axis=-1).reshape(-1,3)
    # Z-up source geometry, closed upper/lower joining planes.
    quads=[]; f=[]; stride=sides+1
    for i in range(rings-1):
        for j in range(sides):
            a0=i*stride+j;b=a0+1;c=b+stride;d=a0+stride
            quads.append((a0,b,c,d));f.extend([(a0,c,b),(a0,d,c)])
    # Cap center points are separately marked hidden source geometry.
    for i in (0,rings-1):
        center=len(v);v=np.vstack((v,v[i*stride:i*stride+sides].mean(axis=0)))
        for j in range(sides):
            a0=i*stride+j;b=a0+1
            f.append((center,a0,b) if i==0 else (center,b,a0))
    u=np.tile(np.linspace(0,1,sides+1),rings)
    w=np.repeat(np.linspace(0,1,rings),sides+1)
    uv=np.column_stack([np.r_[u,.5,.5],np.r_[w,0.,1.]])
    # Source projection evidence from the actual triangle mesh, cropped to observed rows.
    ious={}
    for i,name in enumerate(('front','side','rear')):
        im=Image.new('1',size);d=ImageDraw.Draw(im)
        px=(centers[0]+v[:,0]*scale if i==0 else centers[1]-v[:,1]*scale if i==1 else centers[2]-v[:,0]*scale)
        py=profile['floor_px']-v[:,2]*scale
        for q in f: d.polygon([(float(px[j]),float(py[j])) for j in q],fill=1)
        lo=math.ceil(rows[0]);hi=math.floor(rows[-1])+1
        p=np.asarray(im)[lo:hi];t=masks[i][lo:hi]
        ious[name]=float((p&t).sum()/max(1,(p|t).sum()))
    return {'vertices':v.tolist(),'triangles':f,'uv':uv.tolist(),'rows':rows.tolist(),'section_bounds':ps.tolist(),
            'rings':rings,'sides':sides,'projection_iou':ious,'scope':'visible_component_only'}

def bake_material(geometry, profile, image, resolution):
    """Actual source color projection. Front/rear/one visible side are blended
    by angular surface normals; opposite side is symmetric hypothesis, HOLD."""
    src=np.asarray(image.convert('RGB')); z=np.linspace(0,1,resolution)
    t=np.linspace(0,2*np.pi,resolution)
    ps=np.asarray(geometry['section_bounds']);rows=np.asarray(geometry['rows'])
    vv=np.linspace(rows[0],rows[-1],resolution)
    q=np.column_stack([np.interp(vv,rows,ps[:,k]) for k in range(4)])
    x=(q[:,0]+q[:,1])[:,None]/2+(q[:,1]-q[:,0])[:,None]/2*np.cos(t)
    y=(q[:,2]+q[:,3])[:,None]/2+(q[:,3]-q[:,2])[:,None]/2*np.sin(t)
    # nearest visible mask pixel per view avoids background contamination.
    from scipy.ndimage import distance_transform_edt
    scale=profile['pixels_per_m'];centers=profile['view_centers_px']
    cols=[centers[0]+x*scale,centers[1]-y*scale,centers[2]-x*scale]
    wa=np.stack([np.maximum(-np.sin(t),0),np.abs(np.cos(t)),np.maximum(np.sin(t),0)])
    wa=wa/np.maximum(wa.sum(0),1e-8)
    result=np.zeros((resolution,resolution,3),float)
    for k,name in enumerate(('front','side','rear')):
        m=mask(image.size,profile['masks'][name]); nearest=distance_transform_edt(~m,return_distances=False,return_indices=True)
        px=np.clip(np.rint(cols[k]).astype(int),0,src.shape[1]-1)
        py=np.broadcast_to(np.rint(vv).astype(int)[:,None],px.shape)
        c=src[nearest[0,py,px],nearest[1,py,px]]
        result+=c*wa[k,None,:,None]
    return Image.fromarray(np.clip(result,0,255).astype('uint8'),'RGB')

def glb(geo, texture, profile):
    """A native glTF triangle mesh + real UV/baseColor PNG, rigidly skinned
    to the profile's named component joint. This is NOT full character rigging."""
    raw=np.asarray(geo['vertices'],np.float32)
    v=raw[:,[0,2,1]]*np.array([1,1,-1],np.float32) # proper Z-up to Y-up
    f=np.asarray(geo['triangles'],np.uint32)
    # Compute area-weighted normals, weld the duplicate UV seam for shading only.
    a=v[f]; nface=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]); n=np.zeros_like(v)
    for k in range(3):np.add.at(n,f[:,k],nface)
    if 'normals' not in geo:
        for i in range(geo['rings']):
            j=i*(geo['sides']+1);k=j+geo['sides'];n[j]=n[k]=n[j]+n[k]
    n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-10)
    if 'normals' in geo:
        # exact xatlas xref remapped original normals, then same coordinate conversion
        n=np.asarray(geo['normals'],np.float32)[:,[0,2,1]]*np.array([1,1,-1],np.float32)
    uv=np.asarray(geo['uv'],np.float32)
    joints=np.zeros((len(v),4),np.uint16)
    weights=np.zeros((len(v),4),np.float32);weights[:,0]=1.
    b=bytearray(); views=[]; acc=[]
    def view(data,target=None):
        while len(b)%4:b.append(0)
        start=len(b);b.extend(data);d={'buffer':0,'byteOffset':start,'byteLength':len(data)}
        if target:d['target']=target
        views.append(d);return len(views)-1
    def accessor(arr,ty,ct,target=None,limits=False):
        q=np.ascontiguousarray(arr);d={'bufferView':view(q.tobytes(),target),'componentType':ct,'count':len(q),'type':ty}
        if limits:
            d.update(min=q.min(axis=0).tolist(),max=q.max(axis=0).tolist())
        acc.append(d);return len(acc)-1
    attrs={'POSITION':accessor(v,'VEC3',5126,34962,True),'NORMAL':accessor(n,'VEC3',5126,34962),
           'TEXCOORD_0':accessor(uv,'VEC2',5126,34962),'JOINTS_0':accessor(joints,'VEC4',5123,34962),
           'WEIGHTS_0':accessor(weights,'VEC4',5126,34962)}
    indices=accessor(f.reshape(-1),'SCALAR',5125,34963)
    ib=accessor(np.eye(4,dtype=np.float32).reshape(1,16),'MAT4',5126)
    png=view(texture.read_bytes())
    j={'asset':{'version':'2.0','generator':'Three Act War source-profile component review maker'},
       'scene':0,'scenes':[{'nodes':[0]}],
       'nodes':[{'name':'ComponentReview','children':[1,2]},{'name':profile['rigid_joint']},{'name':profile['component'],'mesh':0,'skin':0}],
       'skins':[{'joints':[1],'skeleton':1,'inverseBindMatrices':ib}],
       'meshes':[{'primitives':[{'attributes':attrs,'indices':indices,'material':0}]}],
       'materials':[{'name':'Source color, authored material estimates','pbrMetallicRoughness':{
         'baseColorTexture':{'index':0},'metallicFactor':profile['material']['metallic_factor'],
         'roughnessFactor':profile['material']['roughness_factor']}}],
       'textures':[{'source':0}],'images':[{'mimeType':'image/png','bufferView':png}],
       'buffers':[{'byteLength':len(b)}],'bufferViews':views,'accessors':acc}
    js=json.dumps(j,separators=(',',':')).encode()
    js+=b' '*((-len(js))%4);b.extend(b'\0'*((-len(b))%4))
    return struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(b))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(b),b'BIN\0')+b

def execute(source,profile_path,out,meshopt=None,xatlas=None,blender=None,godot=None,pbr_classes=None,pbr_mobile_half=False):
    with exclusive_output(out):
        return execute_locked(source,profile_path,out,meshopt,xatlas,blender,godot,pbr_classes,pbr_mobile_half)

def execute_locked(source,profile_path,out,meshopt=None,xatlas=None,blender=None,godot=None,pbr_classes=None,pbr_mobile_half=False):
    p=json.loads(profile_path.read_text());source_sha=sha(source)
    if pbr_mobile_half and pbr_classes is None:raise ValueError('mobile half-map policy requires explicit PBR classes')
    if pbr_classes is not None and xatlas is None:raise ValueError('source-mask PBR requires verified xatlas; ring UV or exact full-humanoid UV replacement unsupported')
    if pbr_classes is not None and p['adapter']=='full_humanoid_shield_v10':raise ValueError('source-mask PBR does not replace existing authored full-humanoid materials')
    if source_sha!=p['source_sha256']: raise ValueError('source hash differs from traced profile; new profile required')
    if p['adapter']=='full_humanoid_shield_v10':
        if xatlas is not None:raise ValueError('exact source-bound humanoid UV layout; generic xatlas replacement unsupported')
        from shield_full_adapter import execute_full
        return execute_full(source,profile_path,out,p,meshopt,blender,godot,(bind_output,dump))
    assembly=p['adapter'] in ('helmet_profile_assembly','layered_armor_profile')
    if p['adapter'] not in ('three_view_profile_closed_shell','helmet_profile_assembly','layered_armor_profile'):raise ValueError('unsupported component adapter; no fallback')
    if assembly and xatlas is None:raise ValueError('curved armor assembly requires explicit verified xatlas for source atlas; no substitute')
    if assembly:
        if p['adapter']=='helmet_profile_assembly':
            import helmet_assembly as armor_adapter
            geometry_adapter_sha=sha(armor_adapter.__file__)
        else:
            import layered_armor as armor_adapter
            import helmet_assembly
            geometry_adapter_sha=key([sha(armor_adapter.__file__),sha(helmet_assembly.__file__)])
    else:geometry_adapter_sha=sha(__file__)
    if set(p['masks'])!={'front','side','rear'} or not (0<p['pixels_per_m']<=10000):raise ValueError('invalid three-view calibration')
    if len(p['view_centers_px'])!=3 or not 0<=p['sample_rows'][0]<p['sample_rows'][1]<=p['source_size_px'][1] or p['sample_rows'][2]<=0:raise ValueError('invalid visible slice bounds')
    if not p['lod'] or not set(p['lod'])<={'pc','mobile'}:raise ValueError('supported review LODs are pc/mobile')
    for spec in p['lod'].values():
        if not (3<=spec['rings']<=128 and 8<=spec['sides']<=128 and 64<=spec['texture_px']<=2048):raise ValueError('component review LOD exceeds bounded profile')
    im=Image.open(source)
    if list(im.size)!=p['source_size_px']:raise ValueError('source dimensions changed')
    # No source model approval; no automatically inferred full character.
    out.mkdir(parents=True,exist_ok=True)
    manifest_path=out/'manifest.json'
    prior=json.loads(manifest_path.read_text()) if manifest_path.exists() else {}
    bind_output(out,{'schema':1,'asset_id':p['asset_id'],'component':p['component'],'source_sha256':source_sha},prior)
    result={'schema':1,'source_sha256':source_sha,'profile_sha256':sha(profile_path),'adapter_sha256':sha(__file__),
       'asset_id':p['asset_id'],'component':p['component'],'stages':{},'visual_approval':False,'game_registration':False,
       'hold_reasons':['component only; complete character/animation not produced','opposite/hidden surfaces not measured',
        'material roughness/metalness authored estimates, no measured normal/PBR maps','native visual/device evidence not produced by maker']}
    notices=[]
    def stage(name,func,inputs,paths):
        identifier=key({'adapter':result['adapter_sha256'],'profile':result['profile_sha256'],'inputs':inputs,'name':name})
        old=prior.get('stages',{}).get(name,{})
        files=[out/a for a in paths]
        if any(f.is_symlink() for f in files):raise ValueError('symlink stage outputs not supported')
        if old.get('cache_key')==identifier and all(f.is_file() and sha(f)==old.get('files',{}).get(f.name) for f in files):
            result['stages'][name]=old;notices.append(name+': CACHE_HIT');return
        func()
        result['stages'][name]={'cache_key':identifier,'files':{f.name:sha(f) for f in files},'state':'COMPONENT_EVIDENCE_ONLY'}
        notices.append(name+': BUILT')
    for lod,spec in p['lod'].items():
        g=out/(lod+'.geometry.json');tex=out/(lod+'.basecolor.png');model=out/(lod+'.glb')
        stage(lod+'/geometry',lambda:dump(g,armor_adapter.rebuild(p,im.size,spec['rings'],spec['sides']) if assembly else reconstruct(p,im.size,spec['rings'],spec['sides'])),[source_sha,geometry_adapter_sha],[g.name])
        geo=json.loads(g.read_text())
        result['stages'][lod+'/geometry']['source_fit_iou']=geo['projection_iou']
        result['stages'][lod+'/geometry']['triangles']=len(geo['triangles'])
        if assembly:
            result['stages'][lod+'/geometry']['parts']=geo['parts']
            result['stages'][lod+'/geometry']['observed_region_iou']=geo['observed_region_iou']
            result['stages'][lod+'/geometry']['geometry_adapter_sha256']=geometry_adapter_sha
            continue
        stage(lod+'/material',lambda:bake_material(geo,p,im,spec['texture_px']).save(tex),sha(g),[tex.name])
        stage(lod+'/rig_export',lambda:model.write_bytes(glb(geo,tex,p)),[sha(g),sha(tex)],[model.name])
        result['stages'][lod+'/geometry']['source_fit_iou']=geo['projection_iou']
        result['stages'][lod+'/geometry']['triangles']=len(geo['triangles'])
        result['stages'][lod+'/rig_export']['joints']=1
        result['stages'][lod+'/rig_export']['motion_clips']=0
    if xatlas is not None:
        import upstream_atlas
        xatlas_bin,xatlas_root,xatlas_receipt=xatlas
        tool_id={**upstream_atlas.tool_identity(xatlas_bin,xatlas_root,xatlas_receipt),'adapter_sha256':sha(upstream_atlas.__file__)}
        for lod in p['lod']:
            g=out/(lod+'.geometry.json')
            xg=out/(lod+'.xatlas.geometry.json');packed=out/(lod+'.xatlas.packed.bin')
            tex=out/(lod+'.xatlas.basecolor.png');receipt=out/(lod+'.xatlas.material.json')
            model=out/(lod+'.xatlas.glb')
            def unwrap():
                result_geometry,chart_image=upstream_atlas.unwrap(json.loads(g.read_text()),xatlas_bin,out,tool_id['tool_sha256'])
                dump(xg,result_geometry);packed.write_bytes(chart_image.astype('<u4').tobytes())
            def bake():
                result_geometry=json.loads(xg.read_text());a=result_geometry['atlas']
                atlas_image=np.frombuffer(packed.read_bytes(),dtype='<u4').reshape(a['height'],a['width'])
                image,evidence=upstream_atlas.bake(result_geometry,p,im,atlas_image)
                image.save(tex);dump(receipt,evidence)
            try:
                stage(lod+'/xatlas_unwrap',unwrap,[sha(g),tool_id],[xg.name,packed.name])
                stage(lod+'/xatlas_material',bake,[sha(xg),sha(packed),tool_id],[tex.name,receipt.name])
                stage(lod+'/xatlas_rig_export',lambda:model.write_bytes(glb(json.loads(xg.read_text()),tex,p)),[sha(xg),sha(tex),tool_id],[model.name])
                result['stages'][lod+'/xatlas_unwrap']['upstream']=tool_id
                result['stages'][lod+'/xatlas_unwrap']['atlas']=json.loads(xg.read_text())['atlas']
                result['stages'][lod+'/xatlas_material']['material_evidence']=json.loads(receipt.read_text())
            except (ValueError,subprocess.TimeoutExpired,subprocess.CalledProcessError,OSError) as exc:
                result['stages'][lod+'/xatlas_hold']={'state':'HOLD_UNSUPPORTED_OR_FAILED','upstream':tool_id,'reason':str(exc)[-1500:]}
                notices.append(lod+'/xatlas: HOLD')
    if pbr_classes is not None:
        # Explicit, optional source-mask stage: no production registration, no
        # substitute if a requested upstream atlas is missing or failed.
        import importlib.util
        module_path=pathlib.Path(__file__).resolve().parents[5]/'tools/review/three-act-war/pbr-stage/material_atlas.py'
        if not module_path.is_file():raise ValueError('existing source-mask PBR tool unavailable')
        spec=importlib.util.spec_from_file_location('source_mask_pbr',module_path)
        pbr=importlib.util.module_from_spec(spec);spec.loader.exec_module(pbr)
        classes=json.loads(pbr_classes.read_text())
        if not isinstance(classes,dict) or not classes or any(not str(k).isdigit() or v not in pbr.CLASSES for k,v in classes.items()):
            raise ValueError('expected explicit material role ID to supported material class mapping')
        pbr_identity={'material_adapter_sha256':sha(module_path),'classes_sha256':sha(pbr_classes),'normal_claim':'estimated_not_measured'}
        for lod in p['lod']:
            if lod+'/xatlas_rig_export' not in result['stages']:
                result['stages'][lod+'/source_mask_pbr']={'state':'HOLD_XATLAS_UPSTREAM'}
                notices.append(lod+'/source_mask_pbr: HOLD')
                continue
            xg=out/(lod+'.xatlas.geometry.json');packed=out/(lod+'.xatlas.packed.bin');tex=out/(lod+'.xatlas.basecolor.png')
            src_model=out/(lod+'.xatlas.glb');layout=out/(lod+'.pbr.layout.npz')
            normal=out/(lod+'.pbr.normal.png');mr=out/(lod+'.pbr.metallic_roughness.png')
            dest_model=out/(lod+'.pbr.glb');proof=out/(lod+'.pbr.receipt.json')
            def bake_layout():
                geo=json.loads(xg.read_text());a=geo['atlas'];atlas=np.frombuffer(packed.read_bytes(),dtype='<u4').reshape(a['height'],a['width'])
                image,evidence,masks=upstream_atlas.bake(geo,p,im,atlas,return_layout=True)
                # Refuse if mask material re-projection cannot reproduce the original atlas bytes.
                encoded=io.BytesIO();image.save(encoded,format='PNG')
                if encoded.getvalue()!=tex.read_bytes():raise ValueError('PBR layout would change source baseColor')
                if evidence['strict_overlap_pixels'] or evidence['cross_chart_conflicts'] or evidence['degenerate_uv_triangles']:
                    raise ValueError('source atlas ambiguity prevents material mask generation')
                np.savez_compressed(layout,**masks)
            def bake_pbr():
                with tempfile.TemporaryDirectory(dir=out) as tmp:
                    tmp=pathlib.Path(tmp)
                    r=pbr.generate(tex,layout,classes,tmp)
                    r.update(pbr.append_pbr(src_model,tmp/dest_model.name,tmp/'normal_estimated.png',tmp/'metallic_roughness_estimated.png'))
                    r.update({'status':'COMPONENT_EVIDENCE_ONLY','visual_approval':False,'game_registration':False,**pbr_identity,'layout_sha256':sha(layout)})
                    if r['baseColor_unchanged_sha256']!=sha(tex) or r['input_glb_sha256']!=sha(src_model) or not r['original_binary_prefix_byte_identical']:
                        raise ValueError('PBR source byte identity failed')
                    (tmp/'normal_estimated.png').replace(normal);(tmp/'metallic_roughness_estimated.png').replace(mr)
                    (tmp/dest_model.name).replace(dest_model);dump(proof,r)
            try:
                stage(lod+'/source_mask_layout',bake_layout,[sha(xg),sha(packed),sha(tex),tool_id],[layout.name])
                stage(lod+'/source_mask_pbr',bake_pbr,[sha(layout),sha(tex),sha(src_model),pbr_identity],[normal.name,mr.name,dest_model.name,proof.name])
                result['stages'][lod+'/source_mask_pbr']['material_evidence']=json.loads(proof.read_text())
            except (ValueError,OSError) as exc:
                result['stages'][lod+'/source_mask_pbr']={'state':'HOLD_UNSUPPORTED_OR_FAILED','reason':str(exc)[-1500:]}
                notices.append(lod+'/source_mask_pbr: HOLD')
        if pbr_mobile_half and 'mobile' in p['lod']:
            lod='mobile';full=out/(lod+'.pbr.glb');base=out/(lod+'.xatlas.glb');layout=out/(lod+'.pbr.layout.npz')
            normal=out/(lod+'.pbr.normal.png');mr=out/(lod+'.pbr.metallic_roughness.png')
            halfnormal=out/(lod+'.pbr.half.normal.png');halfmr=out/(lod+'.pbr.half.metallic_roughness.png')
            halfmodel=out/(lod+'.pbr.half.glb');halfreceipt=out/(lod+'.pbr.half.receipt.json')
            if result['stages'].get(lod+'/source_mask_pbr',{}).get('state')!='COMPONENT_EVIDENCE_ONLY':
                result['stages'][lod+'/pbr_mobile_half']={'state':'HOLD_PBR_UPSTREAM'}
                notices.append(lod+'/pbr_mobile_half: HOLD')
            else:
                def bake_half():
                    with tempfile.TemporaryDirectory(dir=out) as tmp:
                        tmp=pathlib.Path(tmp);r=pbr.mobile_half_maps(normal,mr,layout,tmp)
                        # Append to exact original atlas GLB, not full PBR GLB; keep PC/full maps intact.
                        r.update(pbr.append_pbr(base,tmp/halfmodel.name,tmp/'normal_estimated.png',tmp/'metallic_roughness_estimated.png'))
                        r.update({'full_pbr_glb_sha256':sha(full),'full_pbr_glb_bytes':full.stat().st_size,'half_pbr_glb_bytes':(tmp/halfmodel.name).stat().st_size,
                          'status':'COMPONENT_EVIDENCE_ONLY','visual_approval':False,'game_registration':False})
                        (tmp/'normal_estimated.png').replace(halfnormal);(tmp/'metallic_roughness_estimated.png').replace(halfmr)
                        (tmp/halfmodel.name).replace(halfmodel);dump(halfreceipt,r)
                try:
                    stage(lod+'/pbr_mobile_half',bake_half,[sha(full),sha(normal),sha(mr),sha(layout),sha(base),pbr_identity],[halfnormal.name,halfmr.name,halfmodel.name,halfreceipt.name])
                    result['stages'][lod+'/pbr_mobile_half']['material_evidence']=json.loads(halfreceipt.read_text())
                except (ValueError,OSError) as exc:
                    result['stages'][lod+'/pbr_mobile_half']={'state':'HOLD_UNSUPPORTED_OR_FAILED','reason':str(exc)[-1500:]}
                    notices.append(lod+'/pbr_mobile_half: HOLD')
    if meshopt is not None:
        script, library=meshopt
        pin='9e1f07b159d3cb777f1c67ed31fc11fd117986f4'
        tool_id={'upstream_commit':pin,'license':'MIT','adapter_sha256':sha(script),'library_sha256':sha(library),'pin_manifest_sha256':sha(script.with_name('upstream_pin.json')),'build_receipt_sha256':sha(library.with_name(library.name+'.build.json'))}
        for lod in p['lod']:
            if xatlas is not None and lod+'/xatlas_rig_export' not in result['stages']:
                result['stages'][lod+'/meshopt']={'state':'HOLD_XATLAS_UPSTREAM','upstream':tool_id}
                notices.append(lod+'/meshopt: HOLD')
                continue
            if pbr_classes is not None and result['stages'].get(lod+'/source_mask_pbr',{}).get('state')!='COMPONENT_EVIDENCE_ONLY':
                result['stages'][lod+'/pbr_meshopt']={'state':'HOLD_PBR_UPSTREAM','upstream':tool_id}
                notices.append(lod+'/pbr_meshopt: HOLD');continue
            use_half=pbr_mobile_half and lod=='mobile'
            if use_half and result['stages'].get(lod+'/pbr_mobile_half',{}).get('state')!='COMPONENT_EVIDENCE_ONLY':
                result['stages'][lod+'/pbr_half_meshopt']={'state':'HOLD_PBR_HALF_UPSTREAM','upstream':tool_id}
                notices.append(lod+'/pbr_half_meshopt: HOLD');continue
            src_glb=out/(lod+'.pbr.half.glb') if use_half else out/(lod+'.pbr.glb') if pbr_classes is not None else (out/(lod+'.xatlas.glb') if xatlas is not None else out/(lod+'.glb'))
            suffix='.pbr.half.meshopt' if use_half else '.pbr.meshopt' if pbr_classes is not None else '.meshopt'
            dest=out/(lod+suffix+'.glb')
            report=out/(lod+suffix+'.receipt.json')
            def optimize():
                # Existing independently implemented producer. All original bytes
                # preserved; tool requires new filenames. Replace only own
                # review artifact after exact receipt verification.
                with tempfile.TemporaryDirectory(dir=out) as tmp:
                    output=pathlib.Path(tmp)/dest.name
                    evidence=pathlib.Path(tmp)/report.name
                    proc=subprocess.run([sys.executable,str(script),str(src_glb),str(output),'--library',str(library),'--report',str(evidence)],capture_output=True,text=True,timeout=60)
                    if proc.returncode: raise ValueError('meshoptimizer rejected incompatible input or verified build; exit='+str(proc.returncode))
                    r=json.loads(evidence.read_text())
                    if (r.get('upstream_commit')!=pin or r.get('license')!='MIT' or r.get('status')!='REVIEW_ONLY_NO_REGISTRATION'
                        or r.get('input_sha256')!=sha(src_glb) or r.get('output_sha256')!=sha(output)
                        or r.get('adapter_sha256')!=tool_id['adapter_sha256'] or r.get('library_sha256')!=tool_id['library_sha256']
                        or r.get('source_pin_manifest_sha256')!=tool_id['pin_manifest_sha256']
                        or not r.get('equivalence') or set(r['equivalence'].values())!={'EXACT'}):
                        raise ValueError('exact upstream evidence mismatch')
                    output.replace(dest);evidence.replace(report)
            name=lod+('/pbr_half_meshopt' if use_half else '/pbr_meshopt' if pbr_classes is not None else '/meshopt')
            try:
                stage(name,optimize,[sha(src_glb),tool_id],[dest.name,report.name])
                result['stages'][name]['upstream']=tool_id
            except (ValueError,subprocess.TimeoutExpired,OSError) as exc:
                result['stages'][name]={'state':'HOLD_UNSUPPORTED_OR_FAILED','upstream':tool_id,'reason':str(exc)[-1500:]}
                notices.append(name+': HOLD')
    dump(manifest_path,result)
    print('\n'.join(notices));print('VISUAL_HOLD; no registry/game writes')
    return result

if __name__=='__main__':
    a=argparse.ArgumentParser();a.add_argument('--source',type=pathlib.Path,required=True);a.add_argument('--profile',type=pathlib.Path,required=True);a.add_argument('--out',type=pathlib.Path,required=True)
    a.add_argument('--xatlas-bin',type=pathlib.Path)
    a.add_argument('--xatlas-source-root',type=pathlib.Path)
    a.add_argument('--xatlas-build-receipt',type=pathlib.Path)
    a.add_argument('--pbr-mobile-half',action='store_true',help='optional conservative half-resolution mobile normal/MR maps, not albedo')
    a.add_argument('--pbr-classes',type=pathlib.Path,help='optional explicit source-atlas face-role material classes; authored PBR estimates only')
    a.add_argument('--meshopt-script',type=pathlib.Path)
    a.add_argument('--meshopt-library',type=pathlib.Path)
    a.add_argument('--blender',type=pathlib.Path,help='actual Blender 4.3.2 for explicit full-humanoid recipe')
    a.add_argument('--godot',type=pathlib.Path,help='optional native Godot4.3 full-humanoid evidence')
    args=a.parse_args()
    if bool(args.meshopt_script)!=bool(args.meshopt_library):a.error('supply both meshopt script and library')
    tool=(args.meshopt_script.resolve(),args.meshopt_library.resolve()) if args.meshopt_script else None
    if bool(args.xatlas_source_root)!=bool(args.xatlas_build_receipt) or (args.xatlas_source_root and not args.xatlas_bin):
        a.error('xatlas source root and receipt require explicit xatlas executable')
    xa=(args.xatlas_bin.resolve(),args.xatlas_source_root.resolve() if args.xatlas_source_root else None,
        args.xatlas_build_receipt.resolve() if args.xatlas_build_receipt else None) if args.xatlas_bin else None
    try:execute(args.source,args.profile,args.out,tool,xa,args.blender,args.godot,args.pbr_classes,args.pbr_mobile_half)
    except BusyOutput as exc:print(str(exc),file=sys.stderr);sys.exit(75)
    except ValueError as exc:print(str(exc),file=sys.stderr);sys.exit(2)


