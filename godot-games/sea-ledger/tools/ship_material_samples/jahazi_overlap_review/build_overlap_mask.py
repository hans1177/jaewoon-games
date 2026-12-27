"""UV-space trim candidate. Keep exact RGB, geometry and all other source maps. Conflicting UV samples are never hidden."""
exec(open(__file__.replace('build_overlap_mask.py','build_overlap_review.py')).read().split('delta=np.abs')[0])
from PIL import Image
import io
u=acc(g['meshes'][0]['primitives'][0]['attributes']['TEXCOORD_0']).astype(float)
v=g['bufferViews'][g['images'][1]['bufferView']];im=Image.open(io.BytesIO(raw[v['byteOffset']:v['byteOffset']+v['byteLength']])).convert('RGB');img=np.array(im);h,w=img.shape[:2];assert (w,h)==(2048,2048)
covered=np.zeros((h,w),np.uint16);mask=np.zeros_like(covered);positive=[];S=[]
# Only pixels with evidence of shell penetration, regardless of color.
for i,idx in enumerate(I):
 uv=u[idx]*[w,h]-.5;lo=np.maximum(np.ceil(uv.min(0)).astype(int),0);hi=np.minimum(np.floor(uv.max(0)).astype(int),[w-1,h-1]);A=np.column_stack((uv[1]-uv[0],uv[2]-uv[0]))
 if (hi<lo).any() or abs(np.linalg.det(A))<1e-8:continue
 yy,xx=np.meshgrid(np.arange(lo[1],hi[1]+1),np.arange(lo[0],hi[0]+1),indexing='ij');pts=np.stack((xx.ravel(),yy.ravel()),1);bc=(pts-uv[0])@np.linalg.inv(A).T;good=(bc.min(1)>=-1e-7)&(bc.sum(1)<=1+1e-7);pts=pts[good];bc=bc[good]
 if not len(pts):continue
 x,y=pts.T;covered[y,x]+=1
 if W[idx,0].max()<2.60 or W[idx,1].min()>.65 or W[idx,1].max()<.23:continue
 xyz=W[idx[0]]+bc@(W[idx[1:]]-W[idx[0]])
 S.append(xyz);positive.append(pts)
allpts=np.concatenate(positive);xyz=np.concatenate(S);d=np.abs(xyz[:,2])-shell(xyz);ok=(d>.001)&(xyz[:,0]>2.60)&(xyz[:,1]<.65)&(xyz[:,1]>.23)
np.add.at(mask,(allpts[ok,1],allpts[ok,0]),1)
eligible=(covered>0)&(mask==covered);conflict=(mask>0)&(~eligible)
rgba=np.dstack((img,np.where(eligible,0,255).astype('uint8')));assert np.array_equal(rgba[:,:,:3],img)
out=root/'fixture'/'overlap_mask_rgba.png';Image.fromarray(rgba).save(out)
idx=np.flatnonzero(eligible.ravel()).astype('<u4');idx.tofile(root/'fixture'/'overlap_mask_indices.bin');assert hashlib.sha256(idx.tobytes()).hexdigest()=='d3d6f913317b29406f66f9064d302f72881f7b4f5034028512435c001fbb1336'
receipt={'source_sha256':hashlib.sha256(b).hexdigest(),'rgb_exact_decoded_source':True,'mask_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'source_uv_texels_covered':int((covered>0).sum()),'selected_positive_samples':int(ok.sum()),'eligible_hidden_texels':int(eligible.sum()),'conflicting_texels_retained':int(conflict.sum()),'all_geometry_unchanged':True,'material_changes':'source basecolor replaced by RGB-identical RGBA with selected alpha scissor; original normal/roughness/metallic maps remain, no global material tint','scope':'Only underlying rowboat fragments sampled >1mm outside exact two-sided outer hull, front region bounded x>2.6, .23<y<.65. Conflicting texture UV overlaps retained.'}
(root/'overlap_mask_receipt.json').write_text(json.dumps(receipt,indent=2)+'\n');print(receipt)
