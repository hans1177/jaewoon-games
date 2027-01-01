#!/usr/bin/env python3
"""Review-only source-profile component producer. No game registration or approval.

Ported from the measured three-view crown approach; no procedural substitute
for unsupported body/armor geometry. Output is a source-derived component,
not a complete character or a production-ready rig.
"""
import argparse, hashlib, io, json, math, pathlib, struct
import numpy as np
from PIL import Image, ImageDraw
from scipy.interpolate import PchipInterpolator

def sha(p):
    return hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()

def key(obj):
    return hashlib.sha256(json.dumps(obj,sort_keys=True,separators=(',',':')).encode()).hexdigest()

def dump(p,obj):
    p.write_text(json.dumps(obj,sort_keys=True,separators=(',',':'))+'\n',encoding='utf-8')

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
    for i in range(geo['rings']):
        j=i*(geo['sides']+1);k=j+geo['sides'];n[j]=n[k]=n[j]+n[k]
    n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-10)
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

def execute(source,profile_path,out):
    p=json.loads(profile_path.read_text());source_sha=sha(source)
    if source_sha!=p['source_sha256']: raise ValueError('source hash differs from traced profile; new profile required')
    if p['adapter']!='three_view_profile_closed_shell':raise ValueError('unsupported component adapter; no fallback')
    im=Image.open(source)
    if list(im.size)!=p['source_size_px']:raise ValueError('source dimensions changed')
    # No source model approval; no automatically inferred full character.
    out.mkdir(parents=True,exist_ok=True)
    manifest_path=out/'manifest.json'
    prior=json.loads(manifest_path.read_text()) if manifest_path.exists() else {}
    if prior and prior.get('source_sha256')!=source_sha:raise ValueError('output directory belongs to different original')
    result={'schema':1,'source_sha256':source_sha,'profile_sha256':sha(profile_path),'adapter_sha256':sha(__file__),
       'asset_id':p['asset_id'],'component':p['component'],'stages':{},'visual_approval':False,'game_registration':False,
       'hold_reasons':['component only; complete character/animation not produced','opposite/hidden surfaces not measured',
        'material roughness/metalness authored estimates, no measured normal/PBR maps','native visual/device evidence not produced by maker']}
    notices=[]
    def stage(name,func,inputs,paths):
        identifier=key({'adapter':result['adapter_sha256'],'profile':result['profile_sha256'],'inputs':inputs,'name':name})
        old=prior.get('stages',{}).get(name,{})
        files=[out/a for a in paths]
        if old.get('cache_key')==identifier and all(f.is_file() and sha(f)==old.get('files',{}).get(f.name) for f in files):
            result['stages'][name]=old;notices.append(name+': CACHE_HIT');return
        func()
        result['stages'][name]={'cache_key':identifier,'files':{f.name:sha(f) for f in files},'state':'COMPONENT_EVIDENCE_ONLY'}
        notices.append(name+': BUILT')
    for lod,spec in p['lod'].items():
        g=out/(lod+'.geometry.json');tex=out/(lod+'.basecolor.png');model=out/(lod+'.glb')
        stage(lod+'/geometry',lambda:dump(g,reconstruct(p,im.size,spec['rings'],spec['sides'])),source_sha,[g.name])
        geo=json.loads(g.read_text())
        stage(lod+'/material',lambda:bake_material(geo,p,im,spec['texture_px']).save(tex),sha(g),[tex.name])
        stage(lod+'/rig_export',lambda:model.write_bytes(glb(geo,tex,p)),[sha(g),sha(tex)],[model.name])
        result['stages'][lod+'/geometry']['source_fit_iou']=geo['projection_iou']
        result['stages'][lod+'/geometry']['triangles']=len(geo['triangles'])
        result['stages'][lod+'/rig_export']['joints']=1
        result['stages'][lod+'/rig_export']['motion_clips']=0
    dump(manifest_path,result)
    print('\n'.join(notices));print('VISUAL_HOLD; no registry/game writes')
    return result

if __name__=='__main__':
    a=argparse.ArgumentParser();a.add_argument('--source',type=pathlib.Path,required=True);a.add_argument('--profile',type=pathlib.Path,required=True);a.add_argument('--out',type=pathlib.Path,required=True)
    args=a.parse_args();execute(args.source,args.profile,args.out)
