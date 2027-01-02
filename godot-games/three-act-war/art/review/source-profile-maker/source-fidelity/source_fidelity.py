"""Optional source-view geometry diagnostic. No asset generation or approval."""
import argparse, json, hashlib, struct
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import binary_fill_holes,binary_erosion,label,distance_transform_edt
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def load_glb(path):
 raw=path.read_bytes();magic,version,total=struct.unpack_from('<4sII',raw)
 if magic!=b'glTF' or version!=2 or total!=len(raw):raise ValueError('GLB2 required')
 n,typ=struct.unpack_from('<I4s',raw,12);j=json.loads(raw[20:20+n]);m,t=struct.unpack_from('<I4s',raw,20+n);b=raw[28+n:28+n+m]
 if typ!=b'JSON' or t!=b'BIN\0' or len(j['buffers'])!=1 or 'uri' in j['buffers'][0]:raise ValueError('embedded GLB required')
 def acc(i,typ):
  a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt=np.dtype({5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]);cols={'VEC3':3,'SCALAR':1}[typ]
  if a['type']!=typ or a.get('sparse') or v.get('byteStride',cols*dt.itemsize)!=cols*dt.itemsize or v.get('buffer',0)!=0:raise ValueError('noncanonical accessor')
  return np.frombuffer(b,dt,count=a['count']*cols,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,cols)
 result={}
 def visit(k,ident=True):
  node=j['nodes'][k];ident=ident and not any(q in node for q in ['translation','rotation','scale','matrix'])
  if 'mesh' in node:
   if not ident:raise ValueError('nonidentity mesh transform chain; use explicit calibrated geometry exporter')
   name=node['name']
   if name in result:raise ValueError('duplicate mesh node')
   result[name]=[]
   for p in j['meshes'][node['mesh']]['primitives']:
    if p.get('mode',4)!=4 or 'indices' not in p:raise ValueError('indexed triangle required')
    xyz=acc(p['attributes']['POSITION'],'VEC3');tri=acc(p['indices'],'SCALAR').reshape(-1,3)
    if not np.isfinite(xyz).all() or int(tri.max())>=len(xyz):raise ValueError('invalid geometry')
    result[name].append((xyz,tri))
  for c in node.get('children',[]):visit(c,ident)
 for k in j['scenes'][j.get('scene',0)]['nodes']:visit(k)
 return result

def polygon(size,pts):
 m=Image.new('1',size);ImageDraw.Draw(m).polygon(pts,fill=1);return np.asarray(m)
def source_body(rgb,crop,threshold):
 x0,y0,x1,y1=crop;reg=rgb[y0:y1,x0:x1].astype(float);n=12
 # Margin median per row approximates neutral sheet backdrop, not a semantic mask.
 bg=np.median(np.concatenate([reg[:,:n],reg[:,-n:]],axis=1),axis=1)
 raw=np.linalg.norm(reg-bg[:,None],axis=2)>threshold
 labs,k=label(raw);counts=np.bincount(labs.ravel());counts[0]=0
 if not counts.max():raise ValueError('empty source mask')
 mask=binary_fill_holes(labs==counts.argmax())
 out=np.zeros(rgb.shape[:2],bool);out[y0:y1,x0:x1]=mask;return out

def project(xyz,view):
 return xyz@np.array(view['matrix'],dtype=float).T+np.array(view['offset'])
def projected_mask(meshes,names,size,view):
 m=Image.new('1',size);draw=ImageDraw.Draw(m)
 for name in names:
  for xyz,tri in meshes[name]:
   q=project(xyz,view)
   for t in tri:draw.polygon([tuple(x) for x in q[t]],fill=1)
 return np.asarray(m)
def visible_head_mask(meshes,names,head,size,view):
 # Geometry-only orthographic depth buffer: larger dot depth is closer.
 # Pixel centers sampled consistently; no texture, shading or device render.
 depth=np.full((size[1],size[0]),-np.inf,dtype=np.float64);winner=np.zeros_like(depth,dtype=bool)
 direction=np.asarray(view['depth_direction'])
 for name in names:
  for xyz,tri in meshes[name]:
   points=project(xyz,view);z=xyz@direction
   for ids in tri:
    q=points[ids];mn=np.maximum(np.floor(q.min(0)).astype(int),0);mx=np.minimum(np.ceil(q.max(0)).astype(int),[size[0]-1,size[1]-1])
    if np.any(mx<mn):continue
    m=np.column_stack([q[1]-q[0],q[2]-q[0]]);det=np.linalg.det(m)
    if abs(det)<1e-10:continue
    y,x=np.mgrid[mn[1]:mx[1]+1,mn[0]:mx[0]+1];xy=np.column_stack([x.ravel()+.5,y.ravel()+.5]);w12=(xy-q[0])@np.linalg.inv(m).T;w=np.column_stack([1-w12.sum(1),w12]);inside=np.all(w>=-1e-9,axis=1)
    if not inside.any():continue
    yi=y.ravel()[inside];xi=x.ravel()[inside];zz=w[inside]@z[ids];near=zz>depth[yi,xi]+1e-9
    depth[yi[near],xi[near]]=zz[near];winner[yi[near],xi[near]]=name==head
 return winner
def metrics(a,b):
 inter=np.sum(a&b);union=np.sum(a|b)
 ae=a&~binary_erosion(a);be=b&~binary_erosion(b)
 if not ae.any() or not be.any():return {'status':'UNMEASURABLE_EMPTY_MASK'}
 ab=distance_transform_edt(~be)[ae];ba=distance_transform_edt(~ae)[be]
 def box(q):
  y,x=np.where(q);return [int(x.min()),int(y.min()),int(x.max()),int(y.max())]
 return {'source_pixels':int(a.sum()),'projected_pixels':int(b.sum()),'intersection':int(inter),'union':int(union),'iou':float(inter/union),'source_missed_pixels':int(np.sum(a&~b)),'extra_projected_pixels':int(np.sum(b&~a)),'source_bbox':box(a),'projected_bbox':box(b),'source_to_projected_boundary_mean_px':float(ab.mean()),'source_to_projected_boundary_p95_px':float(np.percentile(ab,95)),'projected_to_source_boundary_mean_px':float(ba.mean()),'projected_to_source_boundary_p95_px':float(np.percentile(ba,95))}
def overlay(rgb,a,b,crop,path):
 out=rgb.copy();out[a&~b]=(245,84,44);out[b&~a]=(0,186,242);out[a&b]=np.uint8(.55*rgb[a&b]+.45*np.array([93,209,98]))
 Image.fromarray(out).crop(tuple(crop)).save(path)
def centers(mesh):
 if len(mesh)!=1:raise ValueError('single explicitly named head primitive required')
 v,t=mesh[0];q,inv=np.unique(np.round(v,6),axis=0,return_inverse=True);f=inv[t];e=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]);nc,lab=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(q),len(q))),directed=False)
 counts=np.bincount(lab)
 if nc!=3:raise ValueError('expected explicit head + two disconnected eye globes, cannot infer landmarks')
 eyes=[q[lab==i].mean(axis=0) for i in range(nc) if i!=counts.argmax()]
 return np.array(sorted(eyes,key=lambda e:e[0]))
def run(args):
 profile=json.loads(args.profile.read_text());rgb=np.asarray(Image.open(args.source).convert('RGB'));size=(rgb.shape[1],rgb.shape[0])
 if sha(args.source)!=profile['source_sha256'] or list(size)!=profile['source_size']:raise ValueError('source mismatch')
 model_sha=sha(args.glb)
 if model_sha not in profile['candidate_sha256']:raise ValueError('candidate not pinned in this measured profile')
 meshes=load_glb(args.glb);names=profile['body_mesh_names'];head=profile['head_mesh_name']
 if set(meshes)!=set(names)|set(profile['excluded_gear_names']):raise ValueError('mesh scope mismatch')
 args.out.mkdir(parents=True,exist_ok=False)
 result={'status':'GEOMETRY_PROJECTION_DIAGNOSTIC_ONLY','source_sha256':sha(args.source),'candidate_sha256':model_sha,'profile_sha256':sha(args.profile),'tool_sha256':sha(Path(__file__)),'candidate':profile['candidate_sha256'][model_sha],'scope':'neutral rest raw GLB POSITION; identity mesh transforms; no equipment; union of indexed triangles; no texture/light/occlusion/pose/render inference','views':{}}
 for name,view in profile['views'].items():
  body=projected_mask(meshes,names,size,view);h=projected_mask(meshes,[head],size,view);visible_head=visible_head_mask(meshes,names,head,size,view);source_head=polygon(size,view['head_polygon']);source=source_body(rgb,view['crop'],18)
  # Segmentation sensitivity independent of geometry, on fixed source-view crop.
  rec={'projection_basis':view['basis'],'body_nominal_threshold18':metrics(source,body),'body_threshold_sensitivity':{str(t):metrics(source_body(rgb,view['crop'],t),body) for t in [12,24]},'head_traced_region':metrics(source_head,h),'head_visible_depth_occluded_traced_region':metrics(source_head,visible_head)}
  for roi in view.get('feature_regions',[]):
   box=roi['box'];x0,y0,x1,y1=box;rec.setdefault('feature_regions',{})[roi['name']]=metrics(source[y0:y1,x0:x1],body[y0:y1,x0:x1])
  if name=='front':
   eye=project(centers(meshes[head]),view);target=np.array(view['eye_landmarks'])
   rec['eye_globe_center_vs_painted_eye_px']={'projected':eye.tolist(),'source':target.tolist(),'delta_xy':(eye-target).tolist(),'distance_px':np.linalg.norm(eye-target,axis=1).tolist(),'limits':'eye globe geometric center is not painted pupil or visible gaze'}
  if name=='side':
   rec['profile_rightmost_head_surface_x_by_source_feature_row']={}
   for feature,(x,y) in view['face_profile_landmarks'].items():
    row=np.flatnonzero(h[y]);rec['profile_rightmost_head_surface_x_by_source_feature_row'][feature]={'source_xy':[x,y],'projected_right_boundary_x':int(row.max()) if len(row) else None,'x_delta_px':int(row.max())-x if len(row) else None,'limits':'row silhouette boundary, not semantic nose/lip recognition'}
  overlay(rgb,source,body,view['crop'],args.out/(name+'-body-overlay.png'))
  overlay(rgb,source_head,h,view['head_crop'],args.out/(name+'-head-raw-overlay.png'))
  overlay(rgb,source_head,visible_head,view['head_crop'],args.out/(name+'-head-visible-overlay.png'))
  result['views'][name]=rec
 result['limits']=['Background threshold and margin assumption; feet ground shadow and low contrast armor can alter masks. Threshold range shown; no exact segmentation claim.','Source side projection is local recipe coordinate hypothesis, not known calibrated photograph. Art view is not necessarily orthographic.','Observed 2D only; no hidden surface or commercial appearance score, no live gate.']
 (args.out/'receipt.json').write_text(json.dumps(result,indent=2)+'\n')
 print(json.dumps({k:{'head_visible':v['head_visible_depth_occluded_traced_region'],'body':v['body_nominal_threshold18']} for k,v in result['views'].items()}))
if __name__=='__main__':
 a=argparse.ArgumentParser();a.add_argument('--source',type=Path,required=True);a.add_argument('--glb',type=Path,required=True);a.add_argument('--profile',type=Path,required=True);a.add_argument('--out',type=Path,required=True);run(a.parse_args())
