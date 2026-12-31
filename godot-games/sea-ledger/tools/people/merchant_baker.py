#!/usr/bin/env python3
"""Vibe concept-backed garment Baker: exact male merchant or female voyager.
Reuse original rig, UVs and authored weights; emit only scoped replacement
pieces. Original body GLB is never overwritten."""
import argparse,copy,hashlib,json,struct
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt,gaussian_filter
BASE_SHA='072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661'
REFERENCE_SHA='c04a7476c781c1ed770a23cf41950e9d767f85d37aa154d0ed0a0be23a8c20db'
DIFFUSE_SHA={'doublet':'93fa65cd8231f2b9298f84eaa9c3110fc35075f4a59932b250974b159dadbc80','coat_skirt':'24c4b98b3960a07bff6e2413f6cc86c6242d45766cfae94b34b845dc8d22fc2a'}
FEMALE_SHA='ed31c3eed56d67137a81ccaf33b565daf9f7e933cb2cf0dffbe1e35cdccabcc3'
FEMALE_DIFFUSE_SHA={'doublet_f_linen':'08858b6035b87df4e5dd083963f9790969bbd48c8207bbaf4715cecd51cb1462','jerkin_f':'f3e9065cc4fb60607f218a42d7f7db543c31ae8ea1190c1a628ca1a0a31ae0fe','jerkin_skirt_f':'6bc759dfd309a988213bd47d92f9d6c40646a0ff0b227bdfc08e659726d9a47a'}
MALE_PARTS=[('doublet','merchant_jacket'),('coat_skirt','merchant_peplum_skirt'),('buttons','merchant_buttons'),('belt','merchant_belt'),('buckle','merchant_buckle'),('pouch','merchant_pouch')]
FEMALE_PARTS=[('doublet','voyager_blouse'),('jerkin','voyager_jacket'),('jerkin_skirt','voyager_panel_skirt'),('buttons','voyager_buttons'),('belt','voyager_belt'),('buckle','voyager_buckle'),('pouch','voyager_pouch')]
FEMALE_TEX={'doublet':'doublet_f_linen','jerkin':'jerkin_f','jerkin_skirt':'jerkin_skirt_f'}
DETAIL=False
PREVIOUS_RECEIPTS={'male_merchant':'cf9d695718a1801926462c0f0bd19756ef4ba3138833bbfd63558855a3d36374','female_voyager':'3998da95279fde0a8c10da33c3c1cc8f74bcd718a4cd0c3539fd15adf5d9c0e7'}
NORMAL_SHA={'doublet':'a0e60a81d68c3f2027fae215b7091e7db77bdba261573780818e52980e5a1a08','coat_skirt':'e88ce2a7e8c26bc93df275eb031ba29087e41714db24f57573e5591c532abcf8','doublet_f_linen':'1233c25d9d5d4bfed4ce90cf468c34806cdf691249c558a5124517a2d4bb1071','jerkin_f':'e41b2652d2fb744dc627dd40506e86835838143bf40ce49f5906657e30ef2b7f','jerkin_skirt_f':'60818b5765fd3e131871b607fba66410a9094d9781a7990da3872d150db19f43'}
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
def atlas(name,pos,uv,tri,base,out):
    origin,inv=({'merchant_jacket':((-0.0202600006,-0.0172349997),(.9734066129,.9664917588)),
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
def main():
    ap=argparse.ArgumentParser();ap.add_argument('source',type=Path);ap.add_argument('tex',type=Path);ap.add_argument('reference',type=Path);ap.add_argument('out',type=Path);ap.add_argument('--profile',choices=['male_merchant','female_voyager'],default='male_merchant');ap.add_argument('--detail',action='store_true');ap.add_argument('--previous-candidate',type=Path);a=ap.parse_args()
    global DETAIL
    DETAIL=a.detail
    female=a.profile=='female_voyager';parts=FEMALE_PARTS if female else MALE_PARTS;diffuse_sha=FEMALE_DIFFUSE_SHA if female else DIFFUSE_SHA;tex_names=FEMALE_TEX if female else {'doublet':'doublet','coat_skirt':'coat_skirt'}
    if sha(a.source)!=(FEMALE_SHA if female else BASE_SHA):raise ValueError('exact body source mismatch')
    if DETAIL:
        if a.previous_candidate is None or sha(a.reference)!=PREVIOUS_RECEIPTS[a.profile]:raise ValueError('exact previous receipt required')
        previous=json.loads(a.reference.read_text())
        if previous.get('reference_sha256')!=REFERENCE_SHA or previous.get('source_sha256')!=sha(a.source) or previous.get('candidate_sha256')!=sha(a.previous_candidate):raise ValueError('previous candidate provenance mismatch')
        parts=parts+[('collar','voyager_collar' if female else 'merchant_collar')]
        if any(sha(a.tex/(name+'_nor.jpg'))!=NORMAL_SHA[name] for name in diffuse_sha):raise ValueError('exact previous normal source mismatch')
    elif sha(a.reference)!=REFERENCE_SHA:raise ValueError('approved concept source mismatch')
    if any(sha(a.tex/(name+'_dif.jpg'))!=value for name,value in diffuse_sha.items()):raise ValueError('exact baked fabric source mismatch')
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
    for oldname,name in parts:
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
        if oldname in tex_names:
            row.update(atlas(name,new,read(attrs0['TEXCOORD_0']),read(old['meshes'][node['mesh']]['primitives'][0]['indices']).reshape(-1,3),a.tex/(tex_names[oldname]+'_dif.jpg'),a.out/('bake_'+name+('_f_dif.jpg' if female else '_m_dif.jpg'))))
        rows.append(row)
    j['nodes'][0]['children']=[1]+mapped;j['buffers'][0]['byteLength']=len(out)
    enc=json.dumps(j,separators=(',',':')).encode();enc+=b' '*((-len(enc))%4)
    out+=b'\0'*((-len(out))%4);dest=a.out/('voyager_concept_f.glb' if female else 'merchant_concept_m.glb')
    dest.write_bytes(struct.pack('<III',0x46546c67,2,12+8+len(enc)+8+len(out))+struct.pack('<II',len(enc),0x4e4f534a)+enc+struct.pack('<II',len(out),0x004e4942)+out)
    report={'source_sha256':sha(a.source),'reference_sha256':REFERENCE_SHA if DETAIL else sha(a.reference),'candidate_sha256':sha(dest),'joints':69,'pieces':rows,'diffuse_source_sha256':diffuse_sha,'diffuse_output_sha256':{p.name:sha(p) for p in sorted(a.out.glob('bake_voyager_*_f_dif.jpg' if female else 'bake_merchant_*_m_dif.jpg'))},'notes':'reference front observed; rear neutral; original mesh and all runtime assets preserved; review only'}
    if DETAIL:
        report.update(revision='natural_tailoring_v2',previous_receipt_sha256=sha(a.reference),previous_candidate_sha256=sha(a.previous_candidate),reference_observation='Prior exact approved reference and source receipt preserved; raw concept image not re-opened in this revision.',normal_source_sha256={n:NORMAL_SHA[n] for n in diffuse_sha},normal_output_sha256={p.name:sha(p) for p in sorted(a.out.glob('bake_*_nor.jpg'))})
    (a.out/('voyager_bake_receipt.json' if female else 'merchant_bake_receipt.json')).write_text(json.dumps(report,indent=2)+'\n');print(json.dumps(report))
if __name__=='__main__':main()
