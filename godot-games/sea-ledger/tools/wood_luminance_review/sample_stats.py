"""Exact photo sample statistics; robust normalized detail reference, no game changes."""
from PIL import Image
from pathlib import Path
import numpy as np,json,hashlib
root=Path(__file__).resolve().parent;p=root/'fixture'/'wood_Diffuse.jpg';assert hashlib.sha256(p.read_bytes()).hexdigest()=='d758be23e8fe7bfbd73bc4ab257cfd59406e1835f6557c12a67cd4fdb15de0d8';a=np.asarray(Image.open(p).convert('RGB')).astype(float)/255.;w=np.array([.2126,.7152,.0722]);linear=lambda v:np.where(v<=.04045,v/12.92,((v+.055)/1.055)**2.4);q=a[300:930,40:180];lum=q@w;lin=linear(q)@w;target=[.01,.10,.25,.50,.65,.80,.90,.99];samples=[]
for t in target:
 m=np.quantile(lum,t);yy,xx=np.unravel_index(np.argmin(np.abs(lum-m)),lum.shape);x=xx+40;y=yy+300;v=a[y,x];samples.append({'quantile':t,'xy':[int(x),int(y)],'encoded_rgb':v.tolist(),'linear_rgb':linear(v).tolist(),'encoded_luminance':float(v@w),'linear_luminance':float(linear(v)@w)})
r={'photo_sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'dimensions':[1024,1024],'crop_xywh':[40,300,140,630],'luminance_weights':w.tolist(),'encoded_luminance_quantiles':{str(t):float(np.quantile(lum,t)) for t in target},'linear_luminance_quantiles':{str(t):float(np.quantile(lin,t)) for t in target},'samples':samples,'normalization_reference':{'median_linear':float(np.median(lin)),'p10_linear':float(np.quantile(lin,.1)),'p90_linear':float(np.quantile(lin,.9))}}
assert r['normalization_reference']['p90_linear']-r['normalization_reference']['p10_linear']>.005
out=root/'fixture'/'samples.json';out.write_text(json.dumps(r,indent=2)+'\n');print(r['normalization_reference'])
