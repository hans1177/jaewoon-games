"""Bake original active female wardrobe and male/female sailor cloth atlases. No geometry changes.
Uses existing Godot incl. palette-independent texture sources, existing UV/mesh data;
does not alter body/geometry/rig/skin weights/texture coordinates. No Roblox.

Optional outfit specialist: --sex f --outfit cooper --output /outside/game/stage
reads current Human.CLOTH and existing part routing, skips declared bake routes,
and stages only eligible missing textile atlas triplets with a per-part receipt.
HOLD keeps the original. READY_NATIVE_REVIEW is a candidate, not runtime approval.
Omit --outfit for the existing exact female/sailor recipe and output format.
"""
from pathlib import Path
import numpy as np,struct,json,hashlib,sys,re,math,os,tempfile
from scipy import ndimage as nd
from PIL import Image,ImageDraw
import argparse
H=Path(__file__).resolve().parent
ap=argparse.ArgumentParser(description=__doc__)
ap.add_argument('--people',type=Path,default=H.parent.parent/'assets/people',help='existing pure Godot people folder')
ap.add_argument('--refs',type=Path,default=H/'ref/active_garment_bake')
ap.add_argument('--sex',choices=('m','f'),required=True)
ap.add_argument('--output',type=Path,required=True,help='isolated output folder (never modifies original model)')
ap.add_argument('--outfit',help='optional exact existing Human.CLOTH outfit; only missing textile routes are staged')
ap.add_argument('--human-script',type=Path,default=H.parent.parent/'scripts/human.gd',help='existing Godot Human material/part routing')
args=ap.parse_args()
T=args.people/'tex';O=args.output
if args.outfit:
 # Never write an optional recipe into live assets, overwrite prior receipts or
 # replace already-used original files. Each run has its own isolated directory.
 project=H.parent.parent.resolve()
 if O.resolve().is_relative_to(project) or O.resolve().is_relative_to(args.people.resolve()):
  raise SystemExit('Outfit staging output must be outside game/project assets')
 if O.exists() and (not O.is_dir() or any(O.iterdir())):
  raise SystemExit('Outfit staging output must be empty; keep prior receipts')
O.mkdir(parents=True,exist_ok=True)
sex=args.sex
src=args.people/f'human_{sex}.glb'
# These UV transforms are tied to the exact existing Godot model. A changed model
# requires fresh fitting and visual review; do not blindly reuse old charts.
expected={'m':'072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661','f':'ed31c3eed56d67137a81ccaf33b565daf9f7e933cb2cf0dffbe1e35cdccabcc3'}[sex]
if hashlib.sha256(src.read_bytes()).hexdigest()!=expected:raise SystemExit('Original Godot human model changed; remeasure UV and review.')
raw=src.read_bytes();n=struct.unpack_from('<I',raw,12)[0];j=json.loads(raw[20:20+n]);b=raw[n+28:]
nodes=j['nodes'];parents={c:i for i,x in enumerate(nodes) for c in x.get('children',[])}
def joint(i):
 return np.array(nodes[i].get('translation',[0,0,0]))+(joint(parents[i]) if i in parents else np.zeros(3))
J={x['name']:joint(i) for i,x in enumerate(nodes) if i in j['skins'][0]['joints']}
SCALE=J['pelvis'][1]/.93899
def rd(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];d={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']];w={'VEC3':3,'VEC2':2,'VEC4':4,'SCALAR':1}[a['type']]
 return np.frombuffer(b,d,a['count']*w,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,w).copy()
def get(name):
 node=next(n for n in j['nodes'] if n.get('name')==name);p=j['meshes'][node['mesh']]['primitives'][0];return rd(p['attributes']['POSITION']),rd(p['attributes']['NORMAL']),rd(p['attributes']['TEXCOORD_0']),rd(p['indices']).reshape(-1,3)
def tex(kind,s):
 return np.array(Image.open(T/f'fab_{kind}_{s}.jpg').convert('RGB'),dtype='f4')/255
def sample(im,uv):
 h,w=im.shape[:2];x=(uv[:,0]%1)*(w-1);y=(uv[:,1]%1)*(h-1)
 return np.column_stack([nd.map_coordinates(im[:,:,i],[y,x],order=1,mode='wrap') for i in range(3)])
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def bake(name,kind,scale=.6,variant=''):
 p,no,uv,tr=get(name);n=512
 lo=uv.min(0);hi=uv.max(0);range_=hi-lo
 if args.outfit and (not all(np.isfinite(a).all() for a in (p,no,uv)) or np.any(range_<=1e-9) or not len(tr)):
  return {'sex':sex,'piece':name,'material':kind,'variant':variant,'status':'HOLD_INVALID_UV_KEEP_ORIGINAL','files':[]}
 start=lo-range_*.025;span=range_*1.05;u=(uv-start)/span
 pos=np.zeros((n,n,3),np.float32);norm=np.zeros_like(pos);valid=np.zeros((n,n),bool);bad=np.zeros((n,n),bool);hits=np.zeros((n,n),np.int16)
 for face in tr:
  a=u[face]*n;b0=a[0];v0=a[1]-b0;v1=a[2]-b0;den=v0[0]*v1[1]-v0[1]*v1[0]
  if abs(den)<1e-10:continue
  ll=np.maximum(0,np.floor(a.min(0)).astype(int));hh=np.minimum(n-1,np.ceil(a.max(0)).astype(int))
  if np.any(hh<ll):continue
  yy,xx=np.mgrid[ll[1]:hh[1]+1,ll[0]:hh[0]+1];q=np.column_stack((xx.ravel()+.5,yy.ravel()+.5));du=((q[:,0]-b0[0])*v1[1]-(q[:,1]-b0[1])*v1[0])/den;dv=(v0[0]*(q[:,1]-b0[1])-v0[1]*(q[:,0]-b0[0]))/den;ok=(du>=-1e-5)&(dv>=-1e-5)&(du+dv<=1.00001)
  if not ok.any():continue
  ww=np.c_[1-du[ok]-dv[ok],du[ok],dv[ok]];x=xx.ravel()[ok];y=yy.ravel()[ok];qpos=ww@p[face];qno=ww@no[face]
  old=valid[y,x];bad[y,x] |= old & (np.linalg.norm(pos[y,x]-qpos,axis=1)>.003)
  pos[y,x]=qpos;norm[y,x]=qno;valid[y,x]=True;hits[y,x]+=1
 # Actual 3D boundary edges: ignore duplicated UV seams by welding positions at 0.01mm.
 _,weld=np.unique(np.rint(p*1e5).astype(int),axis=0,return_inverse=True)
 edge={}
 for a in tr:
  for i in range(3):
   va,vb=int(a[i]),int(a[(i+1)%3]);key=tuple(sorted((int(weld[va]),int(weld[vb]))))
   edge.setdefault(key,[]).append((va,vb))
 seam=Image.new('L',(n,n));draw=ImageDraw.Draw(seam);count=0
 for e,items in edge.items():
  if len(items)!=1 or e[0]==e[1]:continue
  a,c=items[0];draw.line([tuple((u[a]*n).tolist()),tuple((u[c]*n).tolist())],fill=255,width=1);count+=1
 if args.outfit and not valid.any():
  return {'sex':sex,'piece':name,'material':kind,'variant':variant,'status':'HOLD_EMPTY_UV_KEEP_ORIGINAL','files':[]}
 if bad.any():
  report={'sex':sex,'piece':name,'material':kind,'variant':variant,'triangles':int(len(tr)),'vertices':int(len(p)),'uv_min':lo.tolist(),'uv_max':hi.tolist(),'shader_transform':start.tolist()+(1/span).tolist(),'occupancy':float(valid.mean()),'overlap_conflict_pixels':int(bad.sum()),'occupied_pixels':int(valid.sum()),'physical_boundary_edges':count,'status':'HOLD_OVERLAPPING_UV_KEEP_ORIGINAL','files':[]}
  print(json.dumps(report));return report
 seam=np.array(seam)>0
 dist=nd.distance_transform_edt(~seam);edge_wear=np.exp(-(dist/4.1)**2);edge_indent=np.exp(-((dist-3.5)/1.9)**2)
 near=nd.distance_transform_edt(~valid,return_distances=False,return_indices=True);pos=pos[near[0],near[1]];norm=norm[near[0],near[1]];norm/=np.maximum(np.linalg.norm(norm,axis=2,keepdims=True),1e-7)
 # UV-space baked fabric microtexture exactly from supervisor's existing Godot textures.
 y,x=np.mgrid[0:n,0:n];coords=np.c_[(x.ravel()+.5)/n,(y.ravel()+.5)/n]*span+start
 al=sample(tex(kind,'dif'),coords*scale).reshape(n,n,3);normal=sample(tex(kind,'nor'),coords*scale).reshape(n,n,3);rough=sample(tex(kind,'rou'),coords*scale)[:,0].reshape(n,n)
 # Original generated fabric reference: keep runtime palette/tint authoritative.
 # Neutralize source hue to luminance, retain weave with a single non-tiled atlas
 # rather than repeatedly minifying 6 tiles into 512 pixels. This does not alter UV.
 thread_mask=None
 ref=args.refs/f'{kind}_original_ref.jpg'
 if variant=='plain':ref=None
 if kind in ('satin','leather','brocade','linen') and ref is not None:
  if not ref.is_file():raise SystemExit('Missing original reference: '+str(ref))
 if ref is not None and kind in ('satin','leather','brocade','linen') and ref.is_file():
  im=np.array(Image.open(ref).convert('RGB'),dtype='f4')/255;lum=im@[.2126,.7152,.0722]
  lum=np.clip(lum/np.mean(lum)*.66,.28,.98)
  # Keep source weave millimeter scale on actual raw metric UVs rather than stretching to skirt aspect.
  rawcoords=coords*.18 if kind=='leather' else coords*.27 if kind=='brocade' else np.c_[(x.ravel()+.5)/n,(y.ravel()+.5)/n]*(1.90 if kind=='linen' else 1.35)
  mirror=1-np.abs((rawcoords%2)-1)
  ref_lum=nd.map_coordinates(lum,[mirror[:,1]*(len(lum)-1),mirror[:,0]*(lum.shape[1]-1)],order=1).reshape(n,n)
  ref_lum=.66+(ref_lum-.66)*(.60 if kind=='linen' else .73 if kind=='satin' else .70 if kind=='brocade' else .88)
  if kind=='brocade' and variant!='plain':
   # Gold thread separation comes from the actual supplied source hue, not a
   # recolor of the entire garment. Existing nation/owner dye still colors the ground.
   src_rgb=np.column_stack([nd.map_coordinates(im[:,:,i],[mirror[:,1]*(len(lum)-1),mirror[:,0]*(lum.shape[1]-1)],order=1) for i in range(3)]).reshape(n,n,3)
   thread_mask=np.clip((src_rgb[:,:,0]-src_rgb[:,:,2]-.025)/.20,0,1)*np.clip((src_rgb[:,:,0]-src_rgb[:,:,1]+.015)/.11,0,1)
   thread_mask=nd.gaussian_filter(thread_mask,.38)
  al=np.repeat(ref_lum[:,:,None],3,axis=2)
  # Real reference weave relief, no imaginary seams or hard repeated tiles.
  ht=(ref_lum-nd.gaussian_filter(ref_lum,1.8))*.55
  gY,gX=np.gradient(nd.gaussian_filter(ht,.35));relief=3.0 if kind=='satin' else 1.8 if kind=='linen' else 2.2 if kind=='brocade' else 3.6;N=np.stack([-gX*relief,gY*relief,np.ones_like(gX)],2);N/=np.linalg.norm(N,axis=2,keepdims=True);normal=N*.5+.5
  rough=np.clip((.70 if kind=='satin' else .86 if kind=='linen' else .74 if kind=='brocade' else .78)+(ref_lum-.66)*.18,.63,.91)
 # Macro wear tied to actual 3D position and edge mask (not a repeating texture).
 q=pos;low=np.clip((p[:,1].max()-q[:,:,1])/max(.001,np.ptp(p[:,1])),0,1)
 # Broad coherent mottling: subtle garment-position-driven values. Keep original color tint untouched.
 wave=.5*np.sin(q[:,:,0]*41+q[:,:,1]*25+q[:,:,2]*17)+.3*np.sin(q[:,:,2]*68-q[:,:,1]*37)+.2*np.sin(q[:,:,1]*93+q[:,:,0]*29)
 hem=np.exp(-((low-.94)/.13)**2)
 # Geometry-specific curved seam support; actual boundary not invented stitch line.
 grad=0
 for i in range(3):grad+=nd.gaussian_gradient_magnitude(norm[:,:,i],1.5)**2
 curvature=np.clip(np.sqrt(grad)*5.5,0,1)
 # Anatomical source-coordinate fields, tied to exact existing skeleton rest
 # positions measured from the unchanged human_m.glb, never a repeated wrinkle stamp.
 sx=np.abs(q[:,:,0]);sy=q[:,:,1];sz=q[:,:,2]
 shoulder_xyz=J['upperarm_l'];elbow_xyz=J['lowerarm_l'];hand_xyz=J['hand_l']
 axis=elbow_xyz-shoulder_xyz;axis/=np.linalg.norm(axis)
 radial=np.stack([sx-elbow_xyz[0],sy-elbow_xyz[1],sz-elbow_xyz[2]],-1)
 along=(radial*axis).sum(2);radial-=along[:,:,None]*axis
 # The sleeve creases are short curved compression folds near the actual elbow.
 # Smooth paired raised ridge and shallow recessed valley, nonuniform spacing.
 phi=np.arctan2(radial[:,:,2],radial[:,:,0]*.55+radial[:,:,1]*.45)
 envelope=np.exp(-(along/.090)**4)*np.clip((sx-.235*SCALE)/(.07*SCALE),0,1)
 elbow_shape=np.zeros_like(sx)
 for center,amp,width in [(-.030,.67,.008),(-.007,1.,.009),(.021,.54,.010)]:
  shift=.006*np.sin(phi+center*22)+.004*np.sin(phi*2+center*40)
  u=along-center-shift
  elbow_shape+=amp*(np.exp(-(u/width)**2)-.58*np.exp(-((u-.010)/(width*1.2))**2))
 elbow_shape*=envelope*(.78+.22*np.cos(phi))
 shoulder_rad=np.hypot(sx-shoulder_xyz[0],sy-shoulder_xyz[1])
 shoulder_env=np.exp(-(shoulder_rad/.108)**4)
 shoulder_phase=(sx-shoulder_xyz[0])*.80+(sy-shoulder_xyz[1])*.64
 gathers=shoulder_env*(np.exp(-((shoulder_phase+.020+.006*np.sin(sz*31))/.011)**2)-.55*np.exp(-((shoulder_phase+.005)/.013)**2))
 waist=np.exp(-((sy-(J['pelvis'][1]+.076*SCALE))/.083)**2)*np.exp(-(sx/.21)**4)
 theta=np.arctan2(q[:,:,0],q[:,:,2]-.024)
 waist_shape=waist*(.6*np.sin(theta*6+sy*17)+.24*np.sin(theta*11+1.3))
 wrink=.80*elbow_shape+.43*gathers+.29*waist_shape
 if name=='wide':
  # Actual knee and ankle positions derive from this sex's unchanged rig.
  knee=J['calf_l'];ankle=J['foot_l'];knee_zone=np.exp(-((sy-knee[1])/(.11*SCALE))**4)*np.exp(-((sx-abs(knee[0]))/(.14*SCALE))**2);cuff_zone=np.exp(-((sy-(ankle[1]+.085*SCALE))/(.09*SCALE))**2)
  wrink=.47*knee_zone*(np.sin((sy-knee[1])*132+np.sin(sz*36)*.6)+.2*np.sin((sx-abs(knee[0]))*80))+.22*cuff_zone*np.sin(sy*150+sz*23)+.29*waist_shape
 # Existing geometric pleats receive local recess shadows and hem wear, not added geometry.
 pleat=0.
 if name.endswith('_skirt'):
  radial2=np.stack([q[:,:,0],np.zeros_like(sx),q[:,:,2]-.02],2);radial2/=np.maximum(np.linalg.norm(radial2,axis=2,keepdims=True),1e-6)
  pleat=np.clip((1.-np.abs(np.sum(radial2*norm,axis=2)))*1.3,0,1)
  wrink=.25*waist_shape-.24*pleat
 strength=.17 if kind in ('satin','linen') else .095 if kind=='leather' else .075
 amount=.085 if kind=='leather' else .075 if kind=='satin' else .068
 modulation=1+amount*wave-.055*curvature+.065*edge_wear-.045*edge_indent+.035*hem+strength*wrink-.045*pleat
 al=np.clip(al*modulation[:,:,None],0,1)
 rou=np.clip(rough+.09*edge_wear+.045*hem-.025*wave + (.06 if kind=='satin' else 0.0)-.020*wrink,0,1)
 height=.070*edge_wear-.040*edge_indent+.022*wave + (.18 if kind in ('satin','linen') else .080)*wrink
 # Dynamic mask uses existing roughness RGB channels, no extra sampler:
 # R = physical roughness, G/B = left/right sleeve-specific actual elbow region.
 # Only satin upper surfaces use dynamic masks; all other textures remain grayscale.
 bend_mask=np.clip(envelope*(.63+.37*np.abs(elbow_shape)),0,1)
 if kind in ('satin','linen') and name in ('doublet','doublet_in','shirt'):
  rou=np.stack([rou,bend_mask*(q[:,:,0]>0),bend_mask*(q[:,:,0]<0)],2)
 elif thread_mask is not None:rou=np.stack([rou,thread_mask,np.zeros_like(rou)],2)
 gy,gx=np.gradient(nd.gaussian_filter(height,.6));N=normal*2-1;N[:,:,0]+=(-gx*(3.7 if kind=="satin" else 3.5));N[:,:,1]+=(gy*(3.7 if kind=="satin" else 3.5));N/=np.maximum(np.linalg.norm(N,axis=2,keepdims=True),1e-8);N=np.clip(N*.5+.5,0,1)
 # Chart padding extends exact values from occupied pixels, avoids interpolation through outside.
 def out(a,s):
  a=np.asarray(a);a=a[near[0],near[1]];dest=O/f'bake_{name}_{sex}_{"linen_" if kind=="linen" else "plain_" if variant=="plain" else ""}{s}.jpg';Image.fromarray(np.clip(a*255,0,255).astype('u1')).save(dest,quality=94,subsampling=0);return {'file':dest.name,'bytes':dest.stat().st_size,'sha256':sha(dest)}
 files=[out(al,'dif'),out(N,'nor'),out(rou,'rou')]
 report={'sex':sex,'piece':name,'material':kind,'variant':variant,'triangles':int(len(tr)),'vertices':int(len(p)),'uv_min':lo.tolist(),'uv_max':hi.tolist(),'shader_transform':start.tolist()+(1/span).tolist(),'occupancy':float(valid.mean()),'overlap_conflict_pixels':int(bad.sum()),'occupied_pixels':int(valid.sum()),'physical_boundary_edges':count,'status':'READY_NATIVE_REVIEW','files':files}
 print(json.dumps(report));return report
spec=[]
if sex=='f':
 spec=[('jerkin','leather',.6,''),('jerkin_skirt','leather',.6,''),('coat','velvet',.6,''),('coat_skirt','velvet',.6,''),('doublet','satin',6.,''),('doublet_in','satin',6.,''),('caftan','brocade',.45,''),('caftan_skirt','brocade',.45,''),('doublet','linen',9.,''),('doublet_in','linen',9.,''),('caftan','brocade',.45,'plain'),('caftan_skirt','brocade',.45,'plain')]
# Actual sailor defaults in Malabar/NewSpain: Human.apply substitutes shirt for doublet.
spec += [('shirt','linen',9.,''),('wide','linen',9.,''),('sash','linen',1.,'')]
def outfit_plan():
 # Current Human.apply selects real parts; fail closed if these exact routing
 # anchors are altered, rather than guessing a different runtime wardrobe.
 gd=args.human_script.read_text(encoding='utf-8')
 anchors=[
  'for q in ["pirate_shirt", "gambeson"]:',
  'if look.outfit in ["sailor", "lungi", "kurta", "cooper"] and parts.has("shirt"):',
  'if look.outfit in LOOSE and parts.has("loose_top"):',
  'if on.has("doublet") and not on.has("jerkin"): on["doublet_in"] = on["doublet"]',
  'if on.has("hose") and not booted: on["hose_low"] = on["hose"]',
  'var key := "%s:%s" % [n, kind]',
  'if kind == "brocade" and n in ["caftan", "caftan_skirt"] and str(look.get("nation", "")) != "ottoman": key += ":plain"',
 ]
 if any(a not in gd for a in anchors):raise SystemExit('Human routing changed; remeasure exact outfit recipe')
 cloth=gd.split('const CLOTH := {',1)[1].split('const HATS :=',1)[0]
 entry=re.search(r'^\s*"'+re.escape(args.outfit)+r'": \{([^{}]*)\}',cloth,re.M)
 if not entry:raise SystemExit('Unknown or unrecognized exact Human.CLOTH outfit')
 # Parse the entire current one-line dictionary. Metal is not textile; any
 # unfamiliar expression fails closed. Colors remain authoritative in Godot.
 item=re.compile(r'\s*"([a-z0-9_]+)"\s*:\s*(?:\["([a-z0-9_:]+)",\s*Color\([^()]+\),\s*([0-9.]+)\]|"([a-z]+)")\s*(?:,|$)')
 pos=0;parts={};skipped=[]
 while pos<len(entry[1]):
  m=item.match(entry[1],pos)
  if not m:raise SystemExit('Unrecognized garment material declaration')
  pos=m.end();name,kind,scale,metal=m.groups()
  if name in parts:raise SystemExit('Duplicate garment piece')
  if metal:skipped.append({'sex':sex,'piece':name,'material':metal,'status':'KEEP_NON_TEXTILE','files':[]});continue
  scale=float(scale)
  if not math.isfinite(scale) or not 0<scale<=20:raise SystemExit('Unsafe unknown textile scale')
  parts[name]=(kind,scale)
 mesh_names={n.get('name') for n in nodes if 'mesh' in n}
 def replace(a,b):
  if a in parts and b in mesh_names:parts[b]=parts.pop(a)
 for q in ('pirate_shirt','gambeson'):
  if q in parts and q not in mesh_names and 'doublet' in mesh_names:replace(q,'doublet')
 if args.outfit in ('sailor','lungi','kurta','cooper'):replace('doublet','shirt')
 loose=re.search(r'^const LOOSE := \[([^\]]+)\]',gd,re.M)
 if not loose:raise SystemExit('Unknown loose garment routing')
 if args.outfit in re.findall(r'"([a-z_]+)"',loose[1]) and 'loose_top' in mesh_names:
  if 'shirt' in parts:replace('shirt','loose_top')
  else:replace('doublet','loose_top')
  for q in ('git','goreum'):replace(q,q+'_l')
 if 'doublet' in parts and 'jerkin' not in parts and 'doublet_in' in mesh_names:parts['doublet_in']=parts['doublet']
 # Both shoe-dependent hose slots may be used by the same outfit. No actual
 # shoe selection or runtime placement is changed.
 if 'hose' in parts and 'hose_low' in mesh_names:parts['hose_low']=parts['hose']
 marker='const ACTIVE_GARMENT_BAKES_F := {' if sex=='f' else 'const ACTIVE_GARMENT_BAKES := {'
 routes=gd.split(marker,1)[1].split('}',1)[0]
 existing=dict(re.findall(r'"([a-z0-9_:]+)"\s*:\s*\["([a-z0-9_]+)"',routes))
 requests=[]
 for name,(kind,scale) in sorted(parts.items()):
  variants=('', 'plain') if kind=='brocade' and name in ('caftan','caftan_skirt') else ('',)
  for variant in variants:
   row={'sex':sex,'piece':name,'material':kind,'variant':variant,'files':[]}
   key=name+':'+kind+(':'+variant if variant else '')
   if name not in mesh_names:
    row['status']='HOLD_NO_EXISTING_MESH_KEEP_ORIGINAL';skipped.append(row);continue
   if key in existing:
    row['status']='KEEP_EXISTING_DECLARED_ROUTE' if all((T/(existing[key]+q+'.jpg')).is_file() for q in ('dif','nor','rou')) else 'HOLD_DECLARED_ROUTE_FILES_UNAVAILABLE'
    skipped.append(row);continue
   if kind not in ('linen','leather','satin','wool','velvet','brocade') or not all((T/f'fab_{kind}_{q}.jpg').is_file() for q in ('dif','nor','rou')):
    row['status']='HOLD_UNSUPPORTED_OR_MISSING_MATERIAL_KEEP_ORIGINAL';skipped.append(row);continue
   requests.append((name,kind,scale,variant))
 # Current stage filenames omit non-linen material type; never overwrite a
 # previous job or produce conflicting names even if future outfit logic changes.
 keys=[(n,'linen' if k=='linen' else 'plain' if v=='plain' else '') for n,k,_,v in requests]
 if len(keys)!=len(set(keys)):raise SystemExit('Conflicting staged atlas names')
 return requests,skipped,sha(args.human_script)

if args.outfit:
 spec,rows,route_hash=outfit_plan()
 target=O
 for n,k,scale,v in spec:
  # Keep each atlas triplet transactional. A failure does not block the other
  # garment parts or leave a partially usable atlas in the stage manifest.
  try:
   with tempfile.TemporaryDirectory(prefix='.piece-',dir=target) as tmp:
    O=Path(tmp)
    try:
     row=bake(n,k,scale,v)
     row['material_source_sha256']={q:sha(T/f'fab_{k}_{q}.jpg') for q in ('dif','nor','rou')}
     ref=args.refs/f'{k}_original_ref.jpg'
     if v!='plain' and ref.is_file():row['original_reference_sha256']=sha(ref)
     if row['status']=='READY_NATIVE_REVIEW':
      if len(row['files'])!=3:raise ValueError('incomplete atlas triplet')
      for file in row['files']:
       path=O/file['file']
       if not path.is_file() or sha(path)!=file['sha256']:raise ValueError('invalid atlas digest')
       with Image.open(path) as im:
        if im.size!=(512,512):raise ValueError('invalid atlas dimensions')
        im.verify()
      dest=target/'pieces'/f'{n}__{k}__{v or "default"}'
      dest.parent.mkdir(exist_ok=True)
      if dest.exists():raise ValueError('staged part already exists')
      os.replace(O,dest)
      row['stage_path']=dest.relative_to(target).as_posix()
    finally:
     O=target
  except (OSError,ValueError,KeyError,IndexError,RuntimeError,FloatingPointError,StopIteration,struct.error) as e:
   row={'sex':sex,'piece':n,'material':k,'variant':v,'status':'HOLD_RECIPE_FAILURE_KEEP_ORIGINAL','reason':type(e).__name__,'files':[]}
  rows.append(row)
 receipt={'source':str(src.name),'source_sha256':sha(src),'route_source_sha256':route_hash,
          'outfit':args.outfit,'requested_sex':sex,'stage_only':True,'automatic_game_activation':False,
          'pieces':rows}
 (O/'receipt.json').write_text(json.dumps(receipt,indent=2))
else:
 rows=[bake(n,k,scale,v) for n,k,scale,v in spec]
 (O/'receipt.json').write_text(json.dumps({'source':str(src.name),'source_sha256':sha(src),'rig_positions':{k:J[k].tolist() for k in ['pelvis','upperarm_l','lowerarm_l','hand_l','calf_l','foot_l']},'reference_source':'Original project Godot fabric PBR and original generated reference; female/actual sailor UVs independently measured','pieces':rows},indent=2))
