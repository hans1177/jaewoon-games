#!/usr/bin/env python3
"""Sea Ledger concept-backed merchant outfit candidate. Reuse exact male rig,
UVs and authored weights; emit only the new fitted jacket, short panel hem and
buttons. Original GLB is never overwritten."""
import argparse,copy,hashlib,json,struct
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
BASE_SHA='072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661'
REFERENCE_SHA='c04a7476c781c1ed770a23cf41950e9d767f85d37aa154d0ed0a0be23a8c20db'
DIFFUSE_SHA={'doublet':'93fa65cd8231f2b9298f84eaa9c3110fc35075f4a59932b250974b159dadbc80','coat_skirt':'24c4b98b3960a07bff6e2413f6cc86c6242d45766cfae94b34b845dc8d22fc2a'}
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
    return q
def norm_xform(name,v,n):
    # Local inverse-transpose of the geometry warp, retain authored smooth normals.
    e=1e-4;J=np.stack([(shape(name,v+np.eye(3)[i]*e)-shape(name,v-np.eye(3)[i]*e))/(2*e) for i in range(3)],axis=-1)
    out=np.einsum('nij,nj->ni',np.linalg.inv(J).transpose(0,2,1),n)
    return out/np.maximum(np.linalg.norm(out,axis=1,keepdims=True),1e-9)
def atlas(name,pos,uv,tri,base,out):
    origin,inv=({'merchant_jacket':((-0.0202600006,-0.0172349997),(.9734066129,.9664917588)),
      'merchant_peplum_skirt':((-0.1893840879,-2.0553846359),(.1257208288,.3194983900))})[name]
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
    # Source concept sample palette: dark indigo woven wool, antique gold edging,
    # bone-white slashed upper-sleeve inserts. Front-only details stay front.
    front=z>.075
    if name=='merchant_jacket':
        seam=front*((abs(x)<.0035)|(abs(abs(x)-.075)<.0025))*(y>1.05)*(y<1.45)
        cuff=(abs(x)>.442)&(abs(x)<.449)
        slit=(abs(x)>.18)&(abs(x)<.32)&(y>1.28)&(z>.10)&(np.cos((abs(x)-.18)*107)>0.62)
        gold=seam.astype(float)+cuff.astype(float)
        cream=slit.astype(float)*(1-np.clip(gold,0,1))
    else:
        hem=(y<pos[:,1].min()+.009)
        panel=front&((abs(x)<.005)|(abs(abs(x)-.085)<.0035)|(abs(abs(x)-.15)<.0035))
        gold=(hem|panel).astype(float);cream=np.zeros_like(gold)
    gold=np.clip(gold,0,1)
    grain=np.asarray(Image.open(base).convert('L').resize((N,N)),np.float32)/255
    # Retain broad grain from exact former UV bake, avoid bright red satin.
    navy=np.array([48,52,69],np.float32)[None,None,:]*(.70+.55*grain[:,:,None])
    trim=np.array([175,132,67],np.float32)[None,None,:]*(.80+.32*grain[:,:,None])
    ivory=np.array([182,172,143],np.float32)[None,None,:]*(.75+.42*grain[:,:,None])
    rgb=navy*(1-gold[:,:,None]) + trim*gold[:,:,None]
    rgb=rgb*(1-cream[:,:,None])+ivory*cream[:,:,None]
    Image.fromarray(np.uint8(np.clip(rgb,0,255))).save(out,quality=94,subsampling=0)
    return dict(occupied=int(mask.sum()),gold_pixels=int(np.count_nonzero(gold)),cream_pixels=int(np.count_nonzero(cream)))
def main():
    ap=argparse.ArgumentParser();ap.add_argument('source',type=Path);ap.add_argument('tex',type=Path);ap.add_argument('reference',type=Path);ap.add_argument('out',type=Path);a=ap.parse_args()
    if sha(a.source)!=BASE_SHA:raise ValueError('exact body source mismatch')
    if sha(a.reference)!=REFERENCE_SHA:raise ValueError('approved concept source mismatch')
    if any(sha(a.tex/(name+'_dif.jpg'))!=value for name,value in DIFFUSE_SHA.items()):raise ValueError('exact baked fabric source mismatch')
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
    rows=[];mapped=[]
    for oldname,name in [('doublet','merchant_jacket'),('coat_skirt','merchant_peplum_skirt'),('buttons','merchant_buttons'),('belt','merchant_belt'),('buckle','merchant_buckle'),('pouch','merchant_pouch')]:
        node=next(x for x in old['nodes'] if x.get('name')==oldname);mesh=copy.deepcopy(old['meshes'][node['mesh']]);p=mesh['primitives'][0];attrs=p['attributes'];v=read(attrs['POSITION']);n=read(attrs['NORMAL']);new=shape(name,v);nn=norm_xform(name,v,n)
        attrs0=dict(attrs);attrs={k:put(i,new if k=='POSITION' else nn if k=='NORMAL' else None) for k,i in attrs.items()};p['attributes']=attrs;p['indices']=put(p['indices'])
        targets=[]
        for t in p.get('targets',[]):
            if set(t)!={'POSITION'}:raise ValueError('unsupported morph')
            delta=read(t['POSITION']);targets.append({'POSITION':put(t['POSITION'],shape(name,v+delta)-new)})
        p['targets']=targets;p['material']=len(j['materials']);j['materials'].append({'name':name,'doubleSided':True})
        mesh['name']=name;j['meshes'].append(mesh);NN=copy.deepcopy(node);NN['name']=name;NN['mesh']=len(j['meshes'])-1
        j['nodes'].append(NN);mapped.append(len(j['nodes'])-1)
        row={'piece':name,'vertices':len(v),'triangles':len(read(old['meshes'][node['mesh']]['primitives'][0]['indices']))//3,'original_y_range':[float(v[:,1].min()),float(v[:,1].max())],'new_y_range':[float(new[:,1].min()),float(new[:,1].max())],'morphs':len(targets),'max_delta':float(np.linalg.norm(new-v,axis=1).max()),'weights_unchanged':True}
        if oldname in ('doublet','coat_skirt'):
            row.update(atlas(name,new,read(attrs0['TEXCOORD_0']),read(old['meshes'][node['mesh']]['primitives'][0]['indices']).reshape(-1,3),a.tex/(oldname+'_dif.jpg'),a.out/('bake_'+name+'_m_dif.jpg')))
        rows.append(row)
    j['nodes'][0]['children']=[1]+mapped;j['buffers'][0]['byteLength']=len(out)
    enc=json.dumps(j,separators=(',',':')).encode();enc+=b' '*((-len(enc))%4)
    out+=b'\0'*((-len(out))%4);dest=a.out/'merchant_concept_m.glb'
    dest.write_bytes(struct.pack('<III',0x46546c67,2,12+8+len(enc)+8+len(out))+struct.pack('<II',len(enc),0x4e4f534a)+enc+struct.pack('<II',len(out),0x004e4942)+out)
    report={'source_sha256':sha(a.source),'reference_sha256':sha(a.reference),'candidate_sha256':sha(dest),'joints':69,'pieces':rows,'diffuse_source_sha256':DIFFUSE_SHA,'diffuse_output_sha256':{p.name:sha(p) for p in sorted(a.out.glob('bake_merchant_*_m_dif.jpg'))},'notes':'reference front observed; rear neutral; original mesh and all runtime assets preserved; review only'}
    (a.out/'merchant_bake_receipt.json').write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
if __name__=='__main__':main()
