"""Build explicit regional surface maps on existing GLBs, preserving original geometry and colors.
Usage: python upgrade.py input-directory output-directory
Requires numpy and Pillow. Does not upload or register anything.
"""
import hashlib, io, json, re, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

def chunk(b, i):
    length, kind = struct.unpack_from('<II', b, i)
    return b[i+8:i+8+length], kind
def pack(b, k):
    b += (b' ' if k == 0x4e4f534a else b'\0') * (-len(b)%4)
    return struct.pack('<II',len(b),k)+b
def sat(a): return np.clip(a,0,1)
def sha(b): return hashlib.sha256(b).hexdigest()

def maps(key, n, source=None):
    t=np.arange(n)*2*np.pi/n
    x,y=np.meshgrid(t,t)
    sx,sy=x/(2*np.pi),y/(2*np.pi)
    noise=(np.sin(19*x+13*y)+.53*np.cos(31*x-17*y)+.37*np.sin(51*x+37*y))*.32
    if key.startswith('fiber'):
        freq, bend, rough = {'fiber-coil':(58,2.1,.62),'fiber-braid':(53,1.15,.54),'fiber-straight':(64,.43,.49),'fiber-wave':(59,1.55,.55)}[key]
        phase=freq*x+bend*np.sin(4*y+2*x)+.45*np.sin(9*y+x)
        h=(np.sin(phase)+.23*np.cos(2*phase+y)+.15*noise)*.16
        m=0
    elif key=='wood':
        h=(np.sin(28*x+1.4*np.sin(y)+.8*np.sin(2*y+x))+.3*np.sin(53*x+2*y))*.21+.18*noise; rough=.72; m=0
    elif key=='mortar':
        bands=np.floor(sy*11)
        grout=np.minimum(np.abs((sy*11+.5)%1-.5),np.abs((sx*7+bands*.49+.5)%1-.5))
        h=.43*np.minimum(grout/.09,1)+.20*noise; rough=.87; m=0
    elif key=='ceramic':
        h=.24*np.sin(10*x)+.10*np.cos(14*y)+.16*noise; rough=.52; m=0
    elif key=='brass':
        h=.16*np.sin(9*x-3*y)+.10*noise; rough=.46; m=.72
    elif key=='copper':
        h=.25*np.sin(7*x)+.18*noise; rough=.56; m=.66
    elif key=='fabric':
        h=.12*(np.sin(67*x)+np.cos(66*y))+.09*noise; rough=.69; m=0
    else:
        h=.25*noise+.15*np.sin(5*x+4*y)*np.cos(4*x-5*y); rough=.85; m=0
    if source is not None:
        lum=source.convert('L').resize((n,n),Image.Resampling.LANCZOS)
        fine=(np.asarray(lum,dtype=float)-np.asarray(lum.filter(ImageFilter.GaussianBlur(2)),dtype=float))/255
        h+=fine*.28
    return h,noise,rough,m

def style(file, material):
    label=material.lower()
    if file.startswith('hair_'):
        if re.search(r'trim|pin|metal|jewel|band|skin|scalp',label) : return None
        if re.search(r'coil|curly|wafrica|swahili',file): return 'fiber-coil'
        if re.search(r'braid|bun|korea',file): return 'fiber-braid'
        if re.search(r'japan|china|simple|buzz',file): return 'fiber-straight'
        return 'fiber-wave'
    if file.startswith('outfit_'):
        if re.search(r'leather|skin|gold|metal|brass|fastening|boot|buckle|hands|face',label): return None
        if re.search(r'fabric|cloth|cotton|silk|linen|wool|brocade|lace|binding|collar|hem|sash|dongjeong|facing|robe|[’\x27]?vest|tunic|trim|skirt|shirt|jeogori|chima|coat|trouser|sleeve',label):return 'fabric'
        return None
    if label=='colormap' and 'veracruz' in file:return 'stone'
    if re.search(r'colormap|shadow|window interior',label):return None
    if re.search(r'brass|gild',label):return 'brass'
    if re.search(r'copper|lead|bell patina',label):return 'copper'
    if re.search(r'ceramic|tile|clinker|roof',label):return 'ceramic'
    if re.search(r'wood|planks|barrel|oak|pine|timber|cypress|shutter|lacquer|chestnut',label):return 'wood'
    if re.search(r'bricks?|masonry|flagstone|rubble',label):return 'mortar'
    if re.search(r'clay|stone|rock|plaster|chalk|limewash|shell|granite|slate',label):return 'stone'
    if 'silk' in label:return 'fabric'
    if 'veracruz' in file and (label=='colormap' or label=='lightrock'):return 'stone'
    return None

def upgrade(f, out):
    raw=f.read_bytes()
    if raw[:4]!=b'glTF': raise ValueError(f'Not GLB: {f}')
    doc,_=chunk(raw,12); binary,typ=chunk(raw,20+len(doc)); d=json.loads(doc)
    if typ!=0x004e4942 or len(d['buffers'])!=1: raise ValueError(f'Unsupported GLB: {f}')
    views=d['bufferViews']; images=d.setdefault('images',[]); textures=d.setdefault('textures',[])
    outbin=bytearray(binary); records=[]
    def load(info):
        if not info: return None
        rec=images[textures[info['index']]['source']]
        if 'bufferView' not in rec: return None
        v=views[rec['bufferView']]; start=v.get('byteOffset',0)
        return Image.open(io.BytesIO(outbin[start:start+v['byteLength']])).copy()
    def add(arr, name, ref):
        p=io.BytesIO(); Image.fromarray(np.uint8(np.round(sat(arr)*255)),'RGB').save(p,'PNG',compress_level=5)
        enc=p.getvalue();outbin.extend(b'\0'*(-len(outbin)%4)); start=len(outbin);outbin.extend(enc)
        views.append({'buffer':0,'byteOffset':start,'byteLength':len(enc)})
        images.append({'name':name,'mimeType':'image/png','bufferView':len(views)-1})
        tex={'name':name,'source':len(images)-1}
        if ref and 'sampler' in textures[ref['index']]:tex['sampler']=textures[ref['index']]['sampler']
        textures.append(tex)
        result={k:v for k,v in (ref or {}).items() if k in ('texCoord','extensions')}
        result['index']=len(textures)-1
        return result
    def ensure_world_uv(primitive, coord):
        label='TEXCOORD_'+str(coord)
        attr=primitive['attributes']
        if label in attr: return
        ai=d['accessors'][attr['POSITION']]
        view=views[ai['bufferView']]
        if ai.get('sparse') or ai['componentType']!=5126: return
        pos=np.ndarray((ai['count'],3),'<f4',outbin,view.get('byteOffset',0)+ai.get('byteOffset',0),strides=(view.get('byteStride',12),4)).copy()
        axes=sorted(np.argsort(np.ptp(pos,axis=0))[-2:])
        uv=np.ascontiguousarray(pos[:,axes]*.55,dtype='<f4')
        outbin.extend(b'\0'*(-len(outbin)%4)); offset=len(outbin);outbin.extend(uv.tobytes())
        views.append({'buffer':0,'byteOffset':offset,'byteLength':uv.nbytes,'target':34962})
        d['accessors'].append({'bufferView':len(views)-1,'type':'VEC2','componentType':5126,'count':len(uv)})
        attr[label]=len(d['accessors'])-1

    for i,mat in enumerate(d.get('materials',[])):
        name=mat.get('name',''); key=style(f.name,name)
        primitives=[p for m in d['meshes'] for p in m['primitives'] if p.get('material')==i]
        if not key or not primitives: continue
        pbr=mat.setdefault('pbrMetallicRoughness',{})
        bc=pbr.get('baseColorTexture'); nn=mat.get('normalTexture'); rr=pbr.get('metallicRoughnessTexture')
        if not f.name.startswith(('hair_','outfit_')):
            for primitive in primitives:
                for ref in (bc,nn,rr):
                    ensure_world_uv(primitive,(ref or {}).get('texCoord',0))
        if any('TEXCOORD_'+str((ref or {}).get('texCoord',0)) not in p['attributes'] for p in primitives for ref in (bc,nn,rr)):continue
        c=load(bc); norm=load(nn); orm=load(rr)
        n=min(512,max(256, max(max(im.size) for im in (norm,orm,c) if im is not None))) if any(im is not None for im in (norm,orm,c)) else 256
        h,no,rough,metal=maps(key,n,c)
        dx=(np.roll(h,-1,axis=1)-np.roll(h,1,axis=1))*.18
        dy=(np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*.18
        if norm is not None:
            v=np.asarray(norm.convert('RGB').resize((n,n),Image.Resampling.LANCZOS),dtype=float)/127.5-1
            v[:,:,0]-=dx;v[:,:,1]+=dy
        else:
            v=np.stack([-dx,dy,np.ones_like(dx)],axis=2)
        v/=np.maximum(np.linalg.norm(v,axis=2,keepdims=True),.0001)
        mat['normalTexture']={**add(v*.5+.5,key+' normal',nn or bc),'scale':(nn or {}).get('scale',1)}
        if orm is not None:
            a=np.asarray(orm.convert('RGB').resize((n,n),Image.Resampling.LANCZOS),dtype=float).copy()/255
            a[:,:,1]=sat(a[:,:,1]+.09*no+.05*h)
        else:
            a=np.stack([np.ones_like(h),sat(rough+.14*no-.06*h),np.full_like(h,metal)],axis=2)
            pbr['roughnessFactor']=1
            pbr['metallicFactor']=1 if metal else 0
        pbr['metallicRoughnessTexture']=add(a,key+' roughness-metallic',rr or bc)
        if c is None and mat.get('alphaMode','OPAQUE')=='OPAQUE':
            rgb=sat(1+(.12*h+.14*no-.075))[:,:,None]*np.ones((1,1,3))
            pbr['baseColorTexture']=add(rgb,key+' color',None)
        records.append({'slot':i,'material':name,'surface':key})
    if not records:return None
    d['buffers'][0]['byteLength']=len(outbin)
    payload=pack(json.dumps(d,separators=(',',':')).encode(),0x4e4f534a)+pack(bytes(outbin),0x004e4942)
    result=struct.pack('<4sII',b'glTF',2,len(payload)+12)+payload
    (out/f.name).write_bytes(result)
    return {'file':f.name,'source_sha256':sha(raw),'output_sha256':sha(result),'materials':records}

if __name__=='__main__':
    source,out=map(Path,sys.argv[1:3]); out.mkdir(parents=True,exist_ok=True)
    report=[r for f in sorted(source.glob('*.glb')) if (r:=upgrade(f,out))]
    (out/'manifest.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
    print(len(report),'models',sum(len(r['materials']) for r in report),'material slots')
