"""Continuous source-palette material; no photo projection or image patching."""
from pathlib import Path
import hashlib,json
import numpy as np
from PIL import Image
P=Path(__file__).parent;ROOT=P.parent;sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
src=ROOT.parent/'side-material-source'/'방패병_중립얼굴_고해상도원화.png'
assert sha(src)=='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd'
assert sha(ROOT/'fitted_jaw_only.json')=='fd9b69ae008839d9be447a1fbf7873cc8b9db0185680950fcc277436ff11ddd8'
im=np.asarray(Image.open(src).convert('RGB'),dtype=float)
boxes={'skin_left_cheek':[248,321,281,354],'skin_right_cheek':[480,321,510,354],'skin_forehead':[338,189,369,218],'brow':[280,240,320,258],'iris':[299,277,331,303],'pupil':[309,283,319,295],'sclera':[282,282,296,297]}
def sample(name):
 x0,y0,x1,y1=boxes[name];return im[y0:y1,x0:x1].reshape(-1,3)
skin=np.median(np.concatenate([sample(k) for k in ['skin_left_cheek','skin_right_cheek','skin_forehead']]),axis=0)
brow=np.median(sample('brow'),axis=0);pupil=np.median(sample('pupil'),axis=0)
iris=sample('iris');blue=iris[(iris[:,2]>iris[:,0]+25)&(iris[:,2]>iris[:,1]+12)]
assert len(blue)>20
dark_blue=np.percentile(blue,20,axis=0);blue_mid=np.median(blue,axis=0);blue_light=np.percentile(blue,85,axis=0)
scl=sample('sclera');sclera=np.percentile(scl,85,axis=0)
data=json.loads((ROOT/'fitted_jaw_only.json').read_text());uvs=json.loads((ROOT/'source_uv.json').read_text());f=np.array(uvs['Eyes']['triangles']);v=np.array(data['Eyes']['vertices']);q=np.array(uvs['Eyes']['uv']).reshape(-1,2);w=v[f].reshape(-1,3)
centers=[]
for sign in [-1,1]:
 ids=np.flatnonzero(np.sign(w[:,0])==sign);front=w[ids,1].min();pole=q[ids[np.isclose(w[ids,1],front,atol=1e-9)]]
 assert np.max(np.linalg.norm(pole-pole[0],axis=1))<1e-6
 centers.append(pole[0])
assert np.linalg.norm(centers[0]-centers[1])<1e-6
c=centers[0];radius=np.hypot(q[:,0]%1-c[0],q[:,1]%1-c[1]);rear=radius[w[:,1]>-.069]
assert rear.min()>.20
# Exact authored front pole center. Existing UV rings at physical radii .006..008m -> ~.089,
# .008..010m -> ~.135. Source visible colored iris radius ~16 px; pupil ~8px;
# iris/pupil radii 0.119/0.057 UV (artist eye topology + source proportions).
N=512;Y,X=np.mgrid[:N,:N];u=(X+.5)/N;vv=1-(Y+.5)/N;dx=u-c[0];dy=vv-c[1];r=np.hypot(dx,dy);angle=np.arctan2(dy,dx)
# Piecewise smooth radial pigment colors; subtle deterministic radial fibers, not copied pixels.
stops=np.array([0,.051,.058,.069,.084,.102,.109,.119,.126,1.5]);colors=np.array([pupil,pupil,dark_blue,blue_mid,blue_light,blue_mid,dark_blue,dark_blue*.58,sclera,sclera])
out=np.zeros((N,N,3),float)
for i in range(len(stops)-1):
 m=(r>=stops[i])&(r<stops[i+1]);t=(r[m]-stops[i])/(stops[i+1]-stops[i]);t=t*t*(3-2*t);out[m]=colors[i]*(1-t[:,None])+colors[i+1]*t[:,None]
fib=(.5*np.sin(37*angle+.35*np.sin(9*angle))+.5*np.sin(71*angle+7*r));fiber_mask=np.clip((r-.060)/.012,0,1)*np.clip((.108-r)/.012,0,1)
out+=fib[:,:,None]*fiber_mask[:,:,None]*np.array([2,4,5])
Image.fromarray(np.uint8(np.clip(out,0,255))).save(P/'analytic_iris_uv.png')
receipt={'status':'AUTHORED_PALETTE_REVIEW_HOLD','original_source_sha256':sha(src),'jaw_geometry_sha256':sha(ROOT/'fitted_jaw_only.json'),'original_uv_sha256':sha(ROOT/'source_uv.json'),'source_sample_boxes':boxes,'skin_srgb':skin.tolist(),'brow_srgb':brow.tolist(),'sclera_srgb':sclera.tolist(),'pupil_srgb':pupil.tolist(),'iris_dark_srgb':dark_blue.tolist(),'iris_mid_srgb':blue_mid.tolist(),'iris_light_srgb':blue_light.tolist(),'eye_pole_uv_both':np.array(centers).tolist(),'posterior_min_wrapped_uv_radius':float(rear.min()),'pupil_radius_uv':.057,'iris_radius_uv':.119,'generated_analytic_texture_sha256':sha(P/'analytic_iris_uv.png'),'limits':'Source swatch colors only, no source image projected. Original UV data unchanged; skin and brow continuous constant albedo, iris radial authored map at exact shared front pole. No hair or mouth material reconstruction, no likeness/game approval.'}
(P/'palette_receipt.json').write_text(json.dumps(receipt,indent=2)+'\n');print(receipt)
