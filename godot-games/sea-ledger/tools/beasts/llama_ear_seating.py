#!/usr/bin/env python3
"""Exact retained llama ear root seating and actual mesh/skin attachment proof.
No generation, no broad topology waiver, no runtime placement."""
import hashlib,json,struct
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial.transform import Rotation

BASE="ad93bb279efabb421a259961ca6b337cd59e6821bbb5bee0ee01ebc6934fa9f9"
SOURCE="60a9f151148d2dc8786c1861ca683740b0346087203f3e988b947f1f9805a5ab"
ROOT_STEP_M=.036
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def load(p):
    raw=Path(p).read_bytes()
    if struct.unpack_from('<4sII',raw)!=(b'glTF',2,len(raw)):raise ValueError('not exact GLB')
    n,typ=struct.unpack_from('<I4s',raw,12)
    if typ!=b'JSON':raise ValueError('bad GLB json')
    d=json.loads(raw[20:20+n]);m,bt=struct.unpack_from('<I4s',raw,20+n)
    if bt!=b'BIN\x00' or 28+n+m!=len(raw):raise ValueError('bad GLB binary')
    return d,bytearray(raw[28+n:])
def acc(d,b,i):
    a=d['accessors'][i];v=d['bufferViews'][a['bufferView']]
    typ={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']]
    width={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
    dt=np.dtype(typ);stride=width*dt.itemsize
    if a.get('sparse') or v.get('buffer',0)!=0 or v.get('byteStride',stride)!=stride:raise ValueError('unexpected accessor layout')
    at=v.get('byteOffset',0)+a.get('byteOffset',0)
    if at<0 or at+a['count']*stride>len(b):raise ValueError('accessor bounds')
    return np.frombuffer(b,dtype=dt,count=a['count']*width,offset=at).reshape(a['count'],width)
def winding(F,q):
    a,c,e=(F-q).transpose(1,0,2);la,lc,le=[np.linalg.norm(z,axis=1) for z in (a,c,e)]
    num=np.einsum('ij,ij->i',a,np.cross(c,e));den=la*lc*le+np.einsum('ij,ij->i',a,c)*le+np.einsum('ij,ij->i',c,e)*la+np.einsum('ij,ij->i',e,a)*lc
    return float(abs(np.sum(2*np.arctan2(num,den))/(4*np.pi)))
def meshes(d,b):
    M={m['name']:m['primitives'][0] for m in d['meshes']}
    if set(M)!=set(('body','eyes','ears','mouth')):raise ValueError('exact source primitive identity')
    return M
def read_part(d,b,m):
    a=m['attributes'];return {k:acc(d,b,i) for k,i in a.items()},acc(d,b,m['indices']).reshape(-1,3)
def source_mask(im):
    a=np.asarray(im,float);bg=np.median(np.concatenate([a[:4].reshape(-1,3),a[:,:4].reshape(-1,3),a[:,-4:].reshape(-1,3)]),0)
    f=np.max(abs(a-bg),axis=2)>18;labels,_=nd.label(nd.binary_closing(f,iterations=2));c=np.bincount(labels.ravel());c[0]=0
    return labels==np.argmax(c)
def source_support(source,metadata,Q):
    if sha(source)!=SOURCE:raise ValueError('source sha changed')
    im=Image.open(source);im.load()
    if im.size!=(1536,1024) or im.mode!='RGB':raise ValueError('source layout')
    side=source_mask(im.crop((0,0,1100,1024)));front=source_mask(im.crop((1105,0,1536,455)))
    sm=nd.distance_transform_edt(side);fm=nd.distance_transform_edt(front)
    m=1.1/(984-350);fs=m*972/434
    uv=metadata['uv'];sx=(1000*(uv[0]-Q[:,2]*uv[1])-247)*1100/506;sy=(500*(uv[2]-Q[:,1]*uv[3])-14)*1024/471
    fx=163.5+Q[:,0]/fs;fy=445-Q[:,1]/fs
    side_val=nd.map_coordinates(sm,[sy,sx],order=1,mode='constant',cval=0);front_val=nd.map_coordinates(fm,[fy,fx],order=1,mode='constant',cval=0)
    if min(side_val)<1 or min(front_val)<1:raise ValueError('seated ear source foreground not supported')
    if min(sy)<95 or max(sy)>115:raise ValueError('ear root outside measured skull-join band')
    return {'side_source_foreground_min_px':float(min(side_val)),'front_source_foreground_min_px':float(min(front_val)),'side_source_y_range_px':[float(min(sy)),float(max(sy))]}
def animation_attachment(d,b,B,T,E,roots,tips):
    skin=d['skins'][0];ids=skin['joints'];names=[d['nodes'][i]['name'] for i in ids]
    parents={}
    for i,n in enumerate(d['nodes']):
        for c in n.get('children',[]):parents[c]=i
    rest={i:np.array(d['nodes'][i].get('translation',[0,0,0]),float) for i in ids}
    inv=acc(d,b,skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float)
    def deform(A,G):
        p=np.c_[A['POSITION'].astype(float),np.ones(len(A['POSITION']))];j=A['JOINTS_0'];w=A['WEIGHTS_0']
        return np.sum(np.einsum('nvij,nj->nvi',G[j],p)*w[:,:,None],axis=1)[:,:3]
    rows=[]
    for a in d['animations']:
        channels={}
        for c in a['channels']:
            t=c['target'];node=t['node'];s=a['samplers'][c['sampler']]
            if node not in ids or t['path'] not in ('rotation','translation') or s.get('interpolation','LINEAR')!='LINEAR':raise ValueError('unexpected exact animation channel')
            times=acc(d,b,s['input']).ravel();v=acc(d,b,s['output'])
            channels[(node,t['path'])]=(times,v)
        frame_counts={len(t) for t,v in channels.values()}
        if len(frame_counts)!=1:raise ValueError('unaligned source frames')
        count=next(iter(frame_counts));sample=np.unique(np.round(np.linspace(0,count-1,5)).astype(int));min_root=1.;max_tip=0.
        for fr in sample:
            global_= {}
            for node in ids:
                l=np.eye(4);l[:3,3]=channels[(node,'translation')][1][fr] if (node,'translation') in channels else rest[node]
                if (node,'rotation') in channels:l[:3,:3]=Rotation.from_quat(channels[(node,'rotation')][1][fr]).as_matrix()
                pa=parents.get(node);global_[node]=global_[pa]@l if pa in global_ else l
            G=np.stack([global_[i] for i in ids])@inv
            F=deform(B,G)[T];ep=deform(E,G)
            vals=[winding(F,ep[i]) for i in roots];outs=[winding(F,ep[i]) for i in tips]
            min_root=min(min_root,min(vals));max_tip=max(max_tip,max(outs))
        rows.append({'clip':a['name'],'sampled_authored_frames':len(sample),'root_winding_min':min_root,'tip_winding_max':max_tip,'pass':min_root>.95 and max_tip<.05})
    return rows
def repair(baseline,source,metadata_path,out):
    if sha(baseline)!=BASE:raise ValueError('exact observed llama baseline required')
    d,b=load(baseline);M=meshes(d,b);B,T=read_part(d,b,M['body']);E,V=read_part(d,b,M['ears'])
    if len(E['POSITION'])!=220 or len(V)!=432 or len(T)!=10000:raise ValueError('exact observed ear/body topology')
    F=B['POSITION'][T].astype(float)
    ids=d['skins'][0]['joints'];names=[d['nodes'][i]['name'] for i in ids];head=names.index('head')
    roots=np.array([*range(96,108),109,*range(206,218),219]);tips=[108,218]
    if not np.all(E['WEIGHTS_0'][roots]==[1,0,0,0]):raise ValueError('exact ear root weights')
    for start,name in [(0,'ear_l'),(110,'ear_r')]:
        r=np.array([*range(start+96,start+108),start+109])
        if not np.all(E['JOINTS_0'][r,0]==names.index(name)):raise ValueError('exact root joint identity')
    before=[winding(F,E['POSITION'][i]) for i in roots]
    if max(before)>.05:raise ValueError('exact detached ear condition changed')
    Q=E['POSITION'][roots].astype(float);Q[:,1]-=ROOT_STEP_M
    support=source_support(source,json.loads(Path(metadata_path).read_text())['llama'],Q)
    if min(winding(F,q) for q in Q)<.95:raise ValueError('actual source-supported root seating insufficient')
    E['POSITION'][roots]=Q.astype('<f4');E['JOINTS_0'][roots,0]=head
    # Vertex colors/UV/normals/weights, all non-root positions, indices, body, rig and animations remain byte-identical.
    a=d['accessors'][M['ears']['attributes']['POSITION']];a['min']=E['POSITION'].min(0).tolist();a['max']=E['POSITION'].max(0).tolist()
    rows=animation_attachment(d,b,B,T,E,roots,tips)
    if len(rows)!=6 or not all(r['pass'] for r in rows):raise ValueError('actual sampled deforming ear root separation remains')
    j=json.dumps(d,separators=(',',':')).encode();j+=b' '*(-len(j)%4)
    out.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(j)+len(b))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(b),b'BIN\x00')+b)
    od,ob=load(baseline);ndoc,nb=load(out);a0=od['accessors'][M['ears']['attributes']['POSITION']];a1=ndoc['accessors'][M['ears']['attributes']['POSITION']];a1.update(min=a0['min'],max=a0['max'])
    if od!=ndoc:raise ValueError('unrelated GLB JSON changed')
    allowed=set()
    for name,component in [('POSITION',1),('JOINTS_0',0)]:
        ai=M['ears']['attributes'][name];a=od['accessors'][ai];v=od['bufferViews'][a['bufferView']];dt=np.dtype('<f4' if name=='POSITION' else 'u1');cols=3 if name=='POSITION' else 4
        base=v.get('byteOffset',0)+a.get('byteOffset',0)
        for i in roots:allowed.update(range(base+(int(i)*cols+component)*dt.itemsize,base+(int(i)*cols+component+1)*dt.itemsize))
    change={int(i) for i in np.flatnonzero(np.frombuffer(ob,dtype='u1')!=np.frombuffer(nb,dtype='u1'))}
    if not change or not change<=allowed:raise ValueError('unrelated binary changed')
    proof={'schema':'sea-ledger-llama-ear-root-seating-v1','baseline_sha256':BASE,'candidate_sha256':sha(out),'source_sha256':SOURCE,'root_vertices_changed':len(roots),'root_position_delta_m':ROOT_STEP_M,'root_joint_rebound':'head','all_other_attributes_and_payload_unchanged':True,'ear_indices_unchanged':True,'body_unchanged':True,'rest_root_winding_before_max':max(before),'rest_root_winding_after_min':min(winding(F,q) for q in Q),'source_support':support,'authored_frame_attachment':rows,'visual_approval':False,'native_render_verified':False,'production_activation':False}
    return proof

if __name__=='__main__':
    import argparse
    p=argparse.ArgumentParser();p.add_argument('--baseline',type=Path,required=True);p.add_argument('--source',type=Path,required=True);p.add_argument('--metadata',type=Path,required=True);p.add_argument('--output',type=Path,required=True);p.add_argument('--proof',type=Path,required=True);a=p.parse_args()
    a.proof.write_text(json.dumps(repair(a.baseline,a.source,a.metadata,a.output),indent=2)+'\n')
    print(a.proof.read_text())
