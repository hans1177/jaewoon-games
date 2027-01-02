"""Exact Mortia V2 atlas-only material patch; no geometry, UV or motion edits."""
from pathlib import Path
import sys,json,io,hashlib,struct,copy
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import binary_dilation
R=Path(__file__).resolve().parent;P=R.parent;sys.path.insert(0,str(P/'references'));sys.path.insert(0,str(P))
from undead_maker import read_glb,access,Writer,sha_git
raw=(P/'output/mortia.glb').read_bytes();assert sha_git(raw)=='6a9d4600338c177d108dc93af7a2355fb565cffc'
j,b=read_glb(raw);a=j['meshes'][0]['primitives'][0]['attributes'];uv=access(j,b,a['TEXCOORD_0']);normal=access(j,b,a['NORMAL']);A=np.load(P/'output/mortia_regions.npz');f=A['f'];tag=A['tags'];assert np.array_equal(f,access(j,b,j['meshes'][0]['primitives'][0]['indices']).reshape(-1,3))
s=np.isin(tag,['shoulders','shoulder_edge']);r=s&(normal[f].mean(1)[:,2]<-.15);boot=np.isin(tag,['boots','boot_sole','greaves','greave_edge'])
def mask(q):
 m=Image.new('1',(2048,2048));d=ImageDraw.Draw(m)
 for t in uv[f[q]]:d.polygon([tuple(x)for x in np.rint(t*2047).astype(int)],fill=1)
 return binary_dilation(np.array(m),iterations=2)
sm=mask(s);rm=mask(r);bm=mask(boot);non=mask(~(s|boot));other_s=mask(~s);other_b=mask(~boot)
# Protect unrelated faces, including two-pixel padding footprint; do not alter shared non-target pixels.
sm2=sm&~binary_dilation(other_s,iterations=1);bm2=bm&~binary_dilation(other_b,iterations=1)
assert not (sm2&other_s).any() and not (bm2&other_b).any() and not (sm2&bm2).any()
iv=j['images'][0]['bufferView'];v=j['bufferViews'][iv];start=v['byteOffset'];end=start+v['byteLength'];oldimg=np.array(Image.open(io.BytesIO(b[start:end])).convert('RGB'));new=oldimg.copy()
art=np.array(Image.open(P/'input/body.png').convert('RGB'));source={}
for name,(x0,y0,x1,y1) in {'shoulder_front':(195,182,231,216),'shoulder_side':(727,180,763,221),'shoulder_rear':(1133,180,1180,221),'shoulder_rear_dark':(1147,202,1165,238),'boots_rear':(1144,820,1180,878),'boots_front':(201,827,242,884)}.items():
 q=art[y0:y1,x0:x1].reshape(-1,3);source[name]={'median_rgb':np.median(q,axis=0).tolist(),'luma_p10_p50_p90':np.percentile(q.mean(1),[10,50,90]).tolist()}
def rgb(x):return {'median':np.median(x,axis=0).tolist(),'luma_p10_p50_p90':np.percentile(x.mean(1),[10,50,90]).tolist()}
# Source front/side/rear same dark steel. Multiply only material occupancy, preserving engraving.
for m,factor in [(sm2,.73),(bm2,.76)]:
 new[m]=np.clip(np.rint(oldimg[m].astype(float)*np.array([factor*.985,factor,factor*1.025])),0,255).astype(np.uint8)
change=np.any(new!=oldimg,axis=2);assert not(change&non).any();assert not (change&~(sm2|bm2)).any()
mem=io.BytesIO();Image.fromarray(new).save(mem,format='PNG',optimize=True);png=mem.getvalue()
# Replace only texture bytes, adjust following bufferView offsets and image length, preserve all non-image view contents.
nextoff=min(x.get('byteOffset',0)for i,x in enumerate(j['bufferViews']) if i!=iv and x.get('byteOffset',0)>=end)
oldpad=nextoff-end;newpad=(-len(png))%4;delta=len(png)+newpad-(nextoff-start)
newbin=b[:start]+png+b'\0'*newpad+b[nextoff:j['buffers'][0]['byteLength']]
k=copy.deepcopy(j);k['bufferViews'][iv]['byteLength']=len(png)
for i,x in enumerate(k['bufferViews']):
 if i!=iv and x.get('byteOffset',0)>=nextoff:x['byteOffset']=x.get('byteOffset',0)+delta
k['buffers'][0]['byteLength']=len(newbin)
out=R/'output';out.mkdir(exist_ok=True);Writer(k,newbin).save(out/'mortia.glb');jj,bb=read_glb((out/'mortia.glb').read_bytes())
def viewdata(j,b,i):
 v=j['bufferViews'][i];q=v.get('byteOffset',0);return b[q:q+v['byteLength']]
assert all(viewdata(j,b,i)==viewdata(jj,bb,i) for i in range(len(j['bufferViews']))if i!=iv)
assert all(j[x]==jj[x] for x in j if x not in ('bufferViews','buffers'))
assert all(np.array_equal(access(j,b,i),access(jj,bb,i))for i in range(len(j['accessors'])))
Image.fromarray(new).save(out/'mortia_atlas_dark.png')
receipt={'baseline_git':sha_git(raw),'candidate_git':sha_git((out/'mortia.glb').read_bytes()),'candidate_sha256':hashlib.sha256((out/'mortia.glb').read_bytes()).hexdigest(),'material_only':True,'all_nonimage_bufferviews_exact':len(j['bufferViews'])-1,'all_accessors_exact':len(j['accessors']),'all_other_json_exact':True,'source_body_git':sha_git((P/'input/body.png').read_bytes()),'source_rgb':source,'rear_target_mask_pixels':int(rm.sum()),'rear_shared_pixels':int((rm&mask(~r)).sum()),'shoulder_mask':int(sm.sum()),'shoulder_changed_eligible':int(sm2.sum()),'shoulder_outside_overlap_protected':int((sm&other_s).sum()),'boots_mask':int(bm.sum()),'boots_changed_eligible':int(bm2.sum()),'boots_outside_overlap_protected':int((bm&other_b).sum()),'changed_pixels':int(change.sum()),'unrelated_changed_pixels':int((change&non).sum()),'shoulders':{'before':rgb(oldimg[sm]),'after':rgb(new[sm])},'rear_shoulders':{'before':rgb(oldimg[rm]),'after':rgb(new[rm])},'boots':{'before':rgb(oldimg[bm]),'after':rgb(new[bm])},'limitations':'Shared rear/front/side shoulder UV; same steel region intentionally changed, unrelated protected. Material-only, not geometry/UV or motion correction. Mipmap/filter edge appearance not separately asserted.'}
(out/'mortia_dark_receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps(receipt,indent=2))
