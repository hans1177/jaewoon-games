#!/usr/bin/env python3
"""Exact dolphin V4 texture-only specialist repair using linked ventral art.

No mesh/rig/animation or material property modification, no active placement.
Two fixed smooth projection transitions are measured and one is selected by
source color/collar defect and unchanged dorsal/side/seam criteria. Underlying
body width near pectoral/tail occlusion is bounded interpolation, not a scan.
"""
import argparse,copy,hashlib,io,json,struct,subprocess
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import map_coordinates

BASE={'pc':'7bcd3117f6a10fb2e4157c7b483ec2b82885625284228b0f01cf5557767f28fb','mobile':'aab4b1233ee51c7d086fe415e55643b879594daec5469725f8933e8cab716ef0'}
PARENT='2f79c866fd89e07583a57d1e1514125ea7fcb82cecad48473663a0c76e262bf6'
VENTRAL='85cfce8225a5dba080968a866544264431b3f929bcfd9954b2bb1e8d4d347d5e'
SEMANTIC='70cfa88868730fe1c64ec3401d6f2880034d03f0b935d22b114f5ab38a038c4f'
OLD_TEXTURE='98a49a08284c27ecebc4f976c049a81cb55d5235539667c5dfbcb64574e394eb'
OLD_RENDER='6a9397f1dbcdb546758e301e905663d9a8c889fe14694d29ec7f800892353227'
UMAX=(1150-18)/1216
X0=43.;L=1697.;CY=427.
# Exact source-visible body bounds where unoccluded; .22–.40 and tail
# u>.84 use explicitly interpolated body widths beneath adjacent fins.
U=np.array([0,.003,.01,.02,.04,.06,.08,.10,.12,.14,.16,.18,.20,.22,.30,.36,.40,.42,.45,.50,.55,.60,.65,.70,.75,.80,.84,.88,.90,.93])
LO=np.array([425,415,407,401,394,386,370,350,334,323,314,307,301,295,279,273,274,277,284,299,317,336,353,370,384,395,401,409,414,420])
HI=np.array([430,442,450,455,462,471,486,506,522,533,542,549,555,560,574,581,579,576,569,554,536,517,501,485,471,460,455,445,440,434])
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def digest(a):return hashlib.sha256(a).hexdigest()
def glb_load(path):
 b=path.read_bytes()
 if len(b)<28 or struct.unpack_from('<4sII',b)!=(b'glTF',2,len(b)):raise ValueError('invalid GLB')
 n,k=struct.unpack_from('<I4s',b,12)
 if k!=b'JSON' or n>len(b)-28:raise ValueError('invalid JSON chunk')
 j=json.loads(b[20:20+n]);z,k=struct.unpack_from('<I4s',b,20+n);raw=b[28+n:]
 if k!=b'BIN\0' or z!=len(raw) or len(j['buffers'])!=1 or j['buffers'][0]['byteLength']!=len(raw):raise ValueError('invalid single BIN chunk')
 return j,raw
def view_bytes(j,r,idx):
 v=j['bufferViews'][idx];off=v.get('byteOffset',0);n=v['byteLength']
 if v.get('buffer')!=0 or off<0 or off+n>len(r):raise ValueError('bad bufferView')
 return r[off:off+n]
def canonical_doc(j):
 z=copy.deepcopy(j)
 z['buffers'][0]['byteLength']=0
 for v in z['bufferViews']:v['byteOffset']=0
 z['bufferViews'][0]['byteLength']=0
 return z
def image(j,r):
 if (j['images'][0].get('bufferView')!=0 or j['images'][0].get('mimeType')!='image/png'
     or j['materials'][0]['pbrMetallicRoughness']['baseColorTexture']['index']!=0):raise ValueError('unexpected original texture route')
 b=view_bytes(j,r,0)
 if digest(b)!=OLD_TEXTURE:raise ValueError('exact original body texture mismatch')
 im=Image.open(io.BytesIO(b))
 if im.mode!='RGB' or im.size!=(1024,512):raise ValueError('unexpected body atlas size')
 return np.asarray(im)
def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
def luminance(a):return a@np.array([.2126,.7152,.0722])
def metrics(a,old,target):
 h,w=a.shape[:2];v=np.arange(h)/(h-1);u=np.arange(w)/(w-1)*UMAX
 l=luminance(a);t=luminance(target)
 mid=(u>=.42)&(u<=.60);collar=(u>=.27)&(u<=.33)
 belly=(v>=.66)&(v<=.84);side_band=(v<=.035)|((v>=.465)&(v<=.535))|(v>=.965)
 # Median luminance from actual linked image projective target. Lower error
 # improves source correspondence; not a rendered lighting guarantee.
 def med(x,ys,xs):return float(np.median(x[np.ix_(ys,xs)]))
 collar_error=abs(med(l,belly,collar)-med(t,belly,collar));mid_error=abs(med(l,belly,mid)-med(t,belly,mid))
 blend_band=(v>=.50)&(v<=.66)|(v>=.84)&(v<=.98);du=np.mean(np.abs(np.diff(a.astype(float),axis=0))[:,:,],axis=(1,2));band_steps=du[blend_band[1:]]
 return {'belly_mid_median_luma':med(l,belly,mid),'belly_mid_target_luma':med(t,belly,mid),'belly_mid_error':mid_error,
         'collar_median_luma':med(l,belly,collar),'collar_target_luma':med(t,belly,collar),'collar_error':collar_error,
         'collar_dark_deficit_to_mid':med(l,belly,mid)-med(l,belly,collar),
         'dorsal_half_byte_equal':bool(np.array_equal(a[:h//2],old[:h//2])),
         'equator_band_mean_abs_rgb_delta':float(np.mean(np.abs(a[side_band].astype(float)-old[side_band].astype(float)))),
         'atlas_wrap_rows_byte_equal':bool(np.array_equal(a[[0,-1]],old[[0,-1]])),
         'blend_band_p95_adjacent_row_mean_rgb_change':float(np.percentile(band_steps,95))}
def select(old,ventral):
 h,w=old.shape[:2];yy,xx=np.mgrid[:h,:w];u=xx/(w-1)*UMAX;ang=yy/(h-1)*2*np.pi
 sx=X0+u*L;lo=PchipInterpolator(U,LO)(u);hi=PchipInterpolator(U,HI)(u);sy=(lo+hi)/2+(hi-lo)/2*np.cos(ang)*.94
 # Bilinear projection into interior body outline; no background padding or
 # artificial repaint. No inference of concealed parts beyond bounded width.
 target=np.stack([map_coordinates(ventral[:,:,i].astype(float),[sy,sx],order=1,mode='nearest') for i in range(3)],2)
 prior=metrics(old,old,target);trials=[];best=None
 for name,lohi in [('gentle_belly_transition',(.20,.78)),('wide_belly_transition',(.12,.65))]:
  lower=np.maximum(0.,-np.sin(ang));a=smooth((lower-lohi[0])/(lohi[1]-lohi[0]))
  out=np.rint(old*(1-a[:,:,None])+target*a[:,:,None]).clip(0,255).astype(np.uint8)
  m=metrics(out,old,target)
  checks={'source_belly_color_error_reduced':m['belly_mid_error']<=prior['belly_mid_error']*.35,
          'source_collar_error_reduced':m['collar_error']<=prior['collar_error']*.35,
          'collar_dark_deficit_reduced':abs(m['collar_dark_deficit_to_mid'])<=abs(prior['collar_dark_deficit_to_mid'])*.6,
          'unchanged_dorsal':m['dorsal_half_byte_equal'],'unchanged_wrap':m['atlas_wrap_rows_byte_equal'],
          'equator_change_bounded':m['equator_band_mean_abs_rgb_delta']<2.,
          'no_large_new_row_step':m['blend_band_p95_adjacent_row_mean_rgb_change']<=prior['blend_band_p95_adjacent_row_mean_rgb_change']+1.5}
  score=m['belly_mid_error']+m['collar_error']+.25*m['equator_band_mean_abs_rgb_delta']+.5*m['blend_band_p95_adjacent_row_mean_rgb_change']
  trials.append({'recipe':name,'transition':list(lohi),'metrics':m,'checks':checks,'score':score})
  if all(checks.values()) and (best is None or score<best[0]):best=(score,name,out,m)
 if best is None:raise ValueError('no bounded source-driven texture repair passed; retain exact V4 candidate')
 return best[2],{'before':prior,'trials':trials,'selected_recipe':best[1],'selected_metrics':best[3]}
def pack_texture(j,r,png):
 v=j['bufferViews'][0]
 if v.get('byteOffset',0)!=0:raise ValueError('unexpected texture buffer start')
 # Existing packed next-view offset, no interleaved data allowed across
 # old image region. Replace only image bytes and 4byte alignment padding.
 oldn=v['byteLength'];oldend=(oldn+3)//4*4;newend=(len(png)+3)//4*4;delta=newend-oldend
 if any(z.get('byteOffset',0)<oldend for z in j['bufferViews'][1:]):raise ValueError('overlapping texture buffer view')
 out=copy.deepcopy(j);out['bufferViews'][0]['byteLength']=len(png)
 for z in out['bufferViews'][1:]:z['byteOffset']=z.get('byteOffset',0)+delta
 raw=png+b'\0'*(newend-len(png))+r[oldend:];out['buffers'][0]['byteLength']=len(raw)
 if canonical_doc(out)!=canonical_doc(j):raise ValueError('nontexture document changed')
 if any(view_bytes(j,r,i)!=view_bytes(out,raw,i) for i in range(1,len(j['bufferViews']))):raise ValueError('geometry/animation/other texture bytes changed')
 doc=json.dumps(out,separators=(',',':'),ensure_ascii=False).encode();doc+=b' '*((-len(doc))%4)
 data=struct.pack('<4sII',b'glTF',2,12+8+len(doc)+8+len(raw))+struct.pack('<I4s',len(doc),b'JSON')+doc+struct.pack('<I4s',len(raw),b'BIN\0')+raw
 return data,out,raw
def repair(parent,ventral,semantic,pc,mobile,render,out):
 for p,h in [(parent,PARENT),(ventral,VENTRAL),(semantic,SEMANTIC),(pc,BASE['pc']),(mobile,BASE['mobile']),(render,OLD_RENDER)]:
  if p.is_symlink() or not p.is_file() or sha(p)!=h:raise ValueError('exact source/candidate/render identity mismatch: '+p.name)
 s=json.loads(semantic.read_bytes())
 if s.get('source_semantics_verified') is not True or s.get('parent_source_sha256')!=PARENT or s.get('ventral_source_sha256')!=VENTRAL or s.get('production_activation') is not False or s.get('visual_approval') is not False:raise ValueError('exact creative source scope invalid')
 a=Image.open(ventral)
 if a.mode!='RGB' or a.size!=(1774,887):raise ValueError('invalid supplement')
 j,r=glb_load(pc);old=image(j,r);jm,rm=glb_load(mobile)
 if not np.array_equal(old,image(jm,rm)):raise ValueError('PC/mobile original material mismatch')
 tex,measurement=select(old,np.asarray(a))
 f=io.BytesIO();Image.fromarray(tex,'RGB').save(f,format='PNG',optimize=True);png=f.getvalue()
 out.mkdir(parents=True,exist_ok=False);(out/'dolphin_ventral_body.png').write_bytes(png)
 rows={}
 for lod,path,doc,raw in [('pc',pc,j,r),('mobile',mobile,jm,rm)]:
  b,newdoc,newraw=pack_texture(doc,raw,png);folder=out/lod;folder.mkdir();p=folder/'zoo_dolphin_original.glb';p.write_bytes(b)
  checkdoc,checkraw=glb_load(p)
  if canonical_doc(checkdoc)!=canonical_doc(doc) or any(view_bytes(doc,raw,i)!=view_bytes(checkdoc,checkraw,i) for i in range(1,len(doc['bufferViews']))):raise ValueError('nontexture byte identity after serialization failed')
  rows[lod]={'prior_glb_sha256':sha(path),'glb_sha256':sha(p),'glb_bytes':p.stat().st_size,'all_nonbody_buffer_views_byte_identical':True,'all_nontexture_doc_fields_identical_except_offsets_and_buffer_lengths':True,'identical_nonbody_buffer_view_count':len(doc['bufferViews'])-1}
 rec={'schema':'sea-ledger-dolphin-ventral-texture-repair-v1','source_parent_sha256':PARENT,'ventral_source_sha256':VENTRAL,'semantic_evidence_sha256':SEMANTIC,'actual_prior_native_ventral_color_sha256':OLD_RENDER,'prior_texture_sha256':OLD_TEXTURE,'new_texture_sha256':digest(png),'measured_defect':'actual V4 native ventral image dark belly/collar band/oval strip artifacts; original lower atlas sampled side silhouette rather than linked pale ventral source','selection':measurement,'outputs':rows,'source_hidden_limits':'source width behind pectoral/tail interpolation; not a physical scan or concealed anatomy proof','status':'TEXTURE_REPAIR_CANDIDATE_HOLD','native_engine_rerun':False,'native_render_verified':False,'visual_approval':False,'production_activation':False}
 (out/'receipt.json').write_text(json.dumps(rec,indent=2)+'\n');return rec
def stage_identity(game,source_commit,pc,mobile,prior_render):
    """Existing native source lane hook (no token/network and no re-bake).
    Caller must restore verified prior V4 candidate and native visual assets
    from existing durable receipts; exact pinned bytes rechecked here.
    """
    game=Path(game).resolve();root=game.parents[1]
    if game!=root/'godot-games/sea-ledger':raise ValueError('Godot-only source scope')
    def git(*a):return subprocess.check_output(['git','-C',str(root),*a],text=True,timeout=15).strip()
    if git('rev-parse','HEAD')!=source_commit:raise ValueError('exact source checkout changed')
    files={'parent':'tools/fish/references/dolphin_reference.png','ventral':'tools/fish/references/dolphin_ventral_reference.png',
           'semantic':'tools/fish/evidence/dolphin_source_semantic_receipt.json','recipe':'tools/fish/dolphin_ventral_texture_repair.py'}
    ids={}
    for k,r in files.items():
        q=game/r
        if q.is_symlink() or not q.is_file():raise ValueError('missing exact committed repair input '+r)
        blob=git('hash-object','--no-filters',str(q))
        if blob!=git('rev-parse',source_commit+':'+q.relative_to(root).as_posix()):raise ValueError('uncommitted repair input '+r)
        ids[k]={'sha256':sha(q),'git_blob':blob,'path':r}
    if any(x.is_symlink() or not x.is_file() for x in (pc,mobile,prior_render)):raise ValueError('unsafe persisted candidate input')
    if (ids['parent']['sha256']!=PARENT or ids['ventral']['sha256']!=VENTRAL or ids['semantic']['sha256']!=SEMANTIC
        or ids['recipe']['sha256']!=sha(Path(__file__).resolve()) or sha(pc)!=BASE['pc'] or sha(mobile)!=BASE['mobile'] or sha(prior_render)!=OLD_RENDER):
        raise ValueError('exact persisted repair identity mismatch')
    identity={'schema':'sea-ledger-dolphin-ventral-texture-stage-v1','species':'dolphin','candidate_only':True,'recipe_sources':ids,
              'baseline_glb_sha256':BASE,'prior_native_ventral_color_sha256':OLD_RENDER}
    # Content identity independent of unrelated main drift.
    return digest(json.dumps(identity,sort_keys=True,separators=(',',':')).encode()),identity

def stage_existing(game,source_commit,pc,mobile,prior_render,out):
    """Content-addressed one-time repair of existing exact V4 pair.
    Returns candidate paths and explicit motion-transfer-pending fields for
    the existing native source/visual/registration pipeline. No generation
    of the old geometry and no repeat motion probe.
    """
    game=Path(game).resolve();root=game.parents[1];out=Path(out).resolve()
    if out.is_relative_to(root):raise ValueError('external candidate staging required')
    key,identity=stage_identity(game,source_commit,pc,mobile,prior_render);folder=out/key
    parent=game/identity['recipe_sources']['parent']['path'];ventral=game/identity['recipe_sources']['ventral']['path'];semantic=game/identity['recipe_sources']['semantic']['path']
    marker=folder/'stage_receipt.json'
    if folder.exists():
        if folder.is_symlink() or not marker.is_file() or marker.is_symlink():raise ValueError('interrupted repair stage HOLD; do not repeat')
        result=json.loads(marker.read_bytes())
        if (result.get('repair_key')!=key or result.get('identity')!=identity or result.get('visual_approval') is not False
            or result.get('production_activation') is not False or result.get('technical_motion_verified') is not False
            or result.get('native_43_motion_proof',{}).get('status')!='NATIVE43_TEXTURE_ONLY_TRANSFER_PENDING'):
            raise ValueError('changed repair stage receipt')
        expected={'pc/zoo_dolphin_original.glb','mobile/zoo_dolphin_original.glb','receipt.json','dolphin_ventral_body.png'}
        if len(result['outputs'])!=4 or {r['candidate'] for r in result['outputs']}!=expected:raise ValueError('cached repair output list changed')
        rec=json.loads((folder/'receipt.json').read_bytes())
        if (result.get('stage_manifest_sha256')!=sha(folder/'receipt.json') or rec.get('new_texture_sha256')!=sha(folder/'dolphin_ventral_body.png')
            or rec.get('source_parent_sha256')!=PARENT or rec.get('ventral_source_sha256')!=VENTRAL or rec.get('semantic_evidence_sha256')!=SEMANTIC
            or rec.get('visual_approval') is not False or rec.get('production_activation') is not False):
            raise ValueError('cached repair receipt identity changed')
        for row in result['outputs']:
            p=folder/row['candidate']
            if p.is_symlink() or not p.resolve().is_relative_to(folder) or sha(p)!=row['sha256']:raise ValueError('changed staged candidate/proof')
        # On reuse re-prove actual nontexture identity without rebake.
        for lod,old in [('pc',pc),('mobile',mobile)]:
            model=folder/lod/'zoo_dolphin_original.glb';j,r=glb_load(old);k,s=glb_load(model)
            if (canonical_doc(j)!=canonical_doc(k) or any(view_bytes(j,r,i)!=view_bytes(k,s,i) for i in range(1,len(j['bufferViews'])))
                or digest(view_bytes(k,s,0))!=rec['new_texture_sha256'] or rec['outputs'][lod]['glb_sha256']!=sha(model)):
                raise ValueError('cached nonimage or repaired texture bytes changed')
        return {**result,'reuse_verified':True}
    rec=repair(parent,ventral,semantic,pc,mobile,prior_render,folder)
    outputs=[]
    for lod in ('pc','mobile'):
        row=rec['outputs'][lod];outputs.append({'candidate':lod+'/zoo_dolphin_original.glb','lod':lod,'sha256':row['glb_sha256']})
    outputs.extend({'candidate':p,'sha256':sha(folder/p),'artifact_kind':'proof'} for p in ('receipt.json','dolphin_ventral_body.png'))
    result={'schema':identity['schema'],'repair_key':key,'identity':identity,'source_commit':source_commit,'source_sha256':PARENT,
            'ventral_source_sha256':VENTRAL,'semantic_evidence_sha256':SEMANTIC,'status':'REVIEW_HOLD','outputs':outputs,
            'stage_manifest':'receipt.json','stage_manifest_sha256':sha(folder/'receipt.json'),
            'texture_only_motion_transfer_candidate':True,'technical_motion_verified':False,
            'native_43_motion_proof':{'status':'NATIVE43_TEXTURE_ONLY_TRANSFER_PENDING','engine_sha256':'6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd'},
            'visual_approval':False,'native_render_verified':False,'production_activation':False,
            'reason':'source-bound existing V4 texture-only repair; clean V4 actual motion transfer and new native color review required'}
    with marker.open('x') as f:json.dump(result,f,indent=2)
    return {**result,'reuse_verified':False}
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__)
 for arg in ('parent','ventral','semantic','pc','mobile','prior-render','out'):p.add_argument('--'+arg,type=Path,required=True)
 a=p.parse_args();print(json.dumps(repair(a.parent,a.ventral,a.semantic,a.pc,a.mobile,a.prior_render,a.out),indent=2))
