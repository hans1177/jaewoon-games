"""Source-driven selective Ghoul visual revision. Preserve exact V3b rig, motion arrays, atlas."""
from ghoul_maker import *
from scipy.ndimage import distance_transform_edt,binary_erosion
from scipy.spatial import cKDTree
# Recover exact V2 group indices (V3b has same base arrays).
exec(open(ROOT/'audit_ghoul.py').read().split('# Actual emitted skin sampling')[0])
oldj,oldb=read_glb((P/'ghoul_v3b.glb').read_bytes());expected='d04ab4a154d95e33c30d9cb4a4da685cbfcaf78310805ae8c86f1ce765b2b06e';assert hashlib.sha256((P/'ghoul_v3b.glb').read_bytes()).hexdigest()==expected
oldpr=oldj['meshes'][0]['primitives'][0];att=oldpr['attributes'];pv=access(oldj,oldb,att['POSITION']).copy();nn=access(oldj,oldb,att['NORMAL']).copy();uv=access(oldj,oldb,att['TEXCOORD_0']).copy();jj=access(oldj,oldb,att['JOINTS_0']).copy();ww=access(oldj,oldb,att['WEIGHTS_0']).copy();ff=access(oldj,oldb,oldpr['indices']).reshape(-1,3);morph=np.array([access(oldj,oldb,x['POSITION']) for x in oldpr['targets']])
assert pv.tobytes()==v.tobytes()
A=np.asarray(Image.open(io.BytesIO(source('ghoul.png'))).convert('RGB')).astype(float);L=A.mean(2)
hairmask=(L<115)&(A[:,:,0]-A[:,:,2]>-5)&(A[:,:,0]-A[:,:,1]>-6)
# Measured segmentation: source hair is warm-dark vs neutral gray backdrop or cyan cowl.
hair_boxes={'front':(220,15,375,200),'side':(688,15,833,195),'rear':(1164,15,1318,177)}
cloth_boxes={'front':(206,383,410,618),'side':(681,385,821,650),'rear':(1134,382,1330,621)}
class PixelSampler:
 def __init__(self):
  self.cache={};self.counts={};self.shifts={};self.packed={}
  i=oldj['images'][0];bv=oldj['bufferViews'][i['bufferView']];raw=oldb[bv.get('byteOffset',0):bv.get('byteOffset',0)+bv['byteLength']];self.atlas=Image.open(io.BytesIO(raw)).convert('RGB')
  self.slots={('hair','front'):(8,1832),('hair','side'):(201,1832),('hair','rear'):(394,1832),('dark','front'):(587,1832),('dark','side'):(780,1832),('dark','rear'):(973,1832),('teal','front'):(1166,1832),('teal','side'):(1550,1100),('teal','rear'):(1743,1100)}
 def bytes(self):
  out=io.BytesIO();self.atlas.save(out,format='PNG',optimize=True);return out.getvalue()
 def sample(self,kind,view,xy):
  boxes=hair_boxes if kind=='hair' else cloth_boxes
  box=boxes[view];x0,y0,x1,y1=box;key=(kind,view)
  if key not in self.cache:
   im=A[y0:y1,x0:x1];l=im.mean(2)
   if kind=='hair':valid=hairmask[y0:y1,x0:x1] & (l<96)
   elif kind=='teal':valid=(l<125)&(im[:,:,2]-im[:,:,0]>5)&(im[:,:,1]-im[:,:,0]>5)
   else:valid=(l<107)&(np.max(im,2)-np.min(im,2)<28)&(im[:,:,2]-im[:,:,0]<9)
   # Erode 2 pixels inside the region; never interpolate from gray background/skin.
   valid=binary_erosion(valid,iterations=2);assert valid.any(),key
   _,idx=distance_transform_edt(~valid,return_indices=True);self.cache[key]=(valid,idx)
   # Every interpolated texel must be inside the semantic mask, not only sampled
   # vertices. Pack cleaned exact-source region into unused atlas slots.
   filled=np.asarray(im,dtype=np.uint8)[idx[0],idx[1]];X,Y=self.slots[key];self.atlas.paste(Image.fromarray(filled).resize((182,190),Image.Resampling.BILINEAR),(X,Y));self.packed[key]=(X,Y,182,190)
  valid,idx=self.cache[key];xx=int(np.clip(round(xy[0]-x0),0,x1-x0-1));yy=int(np.clip(round(xy[1]-y0),0,y1-y0-1));ny,nx=map(int,idx[:,yy,xx]);self.counts[str(key)]=self.counts.get(str(key),0)+1;self.shifts[str(key)]=self.shifts.get(str(key),0)+int(nx!=xx or ny!=yy)
  X,Y,PW,PH=self.packed[key];return ((X+1+(PW-2)*xx/max(1,x1-x0-1))/2048,(Y+1+(PH-2)*yy/max(1,y1-y0-1))/2048)
pix=PixelSampler()
# Infer back/side profiles from actual approved artwork, thresholded and cropped.
def tip_profile(view):
 x0,y0,x1,y1=hair_boxes[view];out=[]
 for x in np.linspace(x0+5,x1-5,19).astype(int):
  ys=np.where(hairmask[y0:y1,x-2:x+3].sum(1)>1)[0]+y0
  if len(ys):out.append((int(x),int(ys[-1])))
 return out
profiles={k:tip_profile(k) for k in hair_boxes}
# Reconstructed new clump geometry with lens-shaped cross-section and varying swept ends.
new=Tagged(a)
def lock(points,widths,depths,side_hint):
 points=np.array(points);rings=[]
 for i,p0 in enumerate(points):
  direction=unit(points[min(i+1,len(points)-1)]-points[max(i-1,0)]);rad=unit(np.array([p0[0],.04,p0[2]-.017])+np.array(side_hint));across=unit(np.cross(direction,rad));normal=unit(np.cross(across,direction))
  if np.dot(normal,rad)<0:normal=-normal
  row=[]
  for k in range(8):
   q=TAU*k/8;nr=unit(math.cos(q)*across+math.sin(q)*normal);p0v=p0+math.cos(q)*widths[i]*across+math.sin(q)*depths[i]*normal
   row.append(new.vert(p0v,nr,B['head'],'hair'))
  rings.append(row)
 for i in range(len(rings)-1):
  for k in range(8):new.quad(rings[i][k],rings[i][(k+1)%8],rings[i+1][(k+1)%8],rings[i+1][k])
 for i,sign in [(0,-1),(-1,1)]:
  c=new.vert(points[i],unit(points[-1]-points[0])*sign,B['head'],'hair')
  for k in range(8):new.tri(c,rings[i][k],rings[i][(k+1)%8])
def hair():
 new.mark('hair')
 # Rounded, tapered rear scalp volume underneath overlapping curved outer locks.
 rows=[]
 for k in range(8):
  t=k/7;y=2.132-.382*t;rx=np.interp(t,[0,.17,.38,.65,1],[.035,.102,.123,.128,.113]);rz=np.interp(t,[0,.17,.38,.65,1],[.035,.09,.105,.113,.086]);row=[]
  for q in range(21):
   ang=math.pi+math.pi*q/20;x=rx*math.cos(ang);z=.008+rz*math.sin(ang);yy=y+.027*t**4*math.sin(q*2.3)
   row.append(new.vert((x,yy,z),(math.cos(ang),.11,math.sin(ang)),B['head'],'hair'))
  rows.append(row)
 for k in range(7):
  for q in range(20):new.quad(rows[k][q],rows[k][q+1],rows[k+1][q+1],rows[k+1][q])
 # Rounded back scalp, no straight hollow bottom block. Ends stagger with source mask.
 for i in range(15):
  theta=math.pi+(i+.5)*math.pi/15;x=.136*math.cos(theta);z=.009+.13*math.sin(theta)
  ix=int(np.clip(round((x/.136+1)*.5*18),0,18));tip=profiles['rear'][ix][1];end=2.151-(tip-16)*.00275
  swing=.032*math.sin(i*1.67);end+=.022*math.sin(i*2.12)
  lock([(x*.10,2.127,-.008),(x*.58+swing*.28,2.113,z*.46),(x*.89+swing*.62,2.050,z*.87),(x*1.03+swing,1.963,z*1.04),(x*1.05+swing*.5,1.865,z*1.08),(x*1.02+swing*.85,end,z*1.10-.012)],[.012,.031,.035,.031,.022,.003],[.012,.017,.015,.014,.010,.0013],(0,0,-.035))
 # Overlapping shorter swept upper locks break long vertical ridges, source crown tuft.
 for i in range(11):
  theta=math.pi+(i+.5)*math.pi/11;x=.132*math.cos(theta);z=.006+.127*math.sin(theta);swing=.045*math.sin(i*.95+.5)
  lock([(x*.10,2.132,.005),(x*.62+swing*.3,2.125,z*.33),(x*.96+swing*.40,2.067,z*.77),(x*1.06+swing,1.998,z*1.12),(x*1.05+swing*.7,1.875+.045*math.sin(i*1.4),z*1.13-.008)],[.011,.022,.029,.024,.0017],[.010,.014,.014,.011,.0012],(0,0,-.035))
 # Side locks wrap behind pointed ears; long face-framing tips, swept and separated.
 for sgn in [-1,1]:
  for i in range(5):
   x=sgn*(.111+.008*i);z=.104-.038*i;tip=profiles['side'][min(18,max(0,12-i*2))][1];end=2.151-(tip-16)*.0029-.02*(i%2)
   lock([(sgn*.034,2.125,.025),(x*.78,2.096,.035+z*.30),(x*1.09,2.035,z*.83),(x*1.10,1.962,z),(x*1.17,1.859,z*.90-.017),(x*(1.03+.06*math.sin(i*2)),end,z*.80-.024)],[.010,.024,.031,.026,.018,.0025],[.010,.013,.013,.012,.009,.0012],(sgn*.03,0,0))
  lock([(sgn*.014,2.132,-.01),(sgn*.045,2.153,-.026),(sgn*.071,2.163,-.058),(sgn*.119,2.14,-.078)],[.008,.012,.010,.0013],[.008,.009,.006,.001],(0,1,0))
 # Direction-specific exact source hair texture, always clamped into hair pixels.
 for i,p0 in enumerate(new.p):
  x,y,z=p0;n=new.n[i];view='side' if abs(n[0])>abs(n[2])*1.03 else ('front' if n[2]>=0 else 'rear');x0,y0,x1,y1=hair_boxes[view];u=np.clip((z+.15)/.28 if view=='side' else (x+.19)/.38,0,1);u=1-u if view=='rear' else u;vv=np.clip((2.165-y)/.51,0,1);new.uv[i]=pix.sample('hair',view,(x0+(x1-x0-1)*u,y0+(y1-y0-1)*vv))
hair()
new.mark('rag_layers');start=len(new.p);seg=32
# Volumetric connected skirt: continuous 360 degree overlapping scalloped garments,
# both sides thickness with closed top and bottom hems. Upper edge follows raised belt.
def ringbone(theta,t):
 x=math.cos(theta);w=.13+.64*t;left=max(0,x);right=max(0,-x);norm=max(left+right,.0001)
 # A balance of both thighs at central front/rear; pelvis controls broad upper band.
 l=.5+.5*x;r=1-l
 return ([B['pelvis'],B['thigh_l'],B['thigh_r'],0],[1-w,w*l,w*r,0])
def shell(y0,yend,rx0,rx1,rz0,rz1,layer):
 rr=[];ii=[];levels=5
 for k in range(levels):
  t=k/(levels-1);outer=[];inner=[]
  for q in range(seg):
   theta=TAU*q/seg;c=math.cos(theta);sn=math.sin(theta);jag=(.035*math.sin(q*2.41+layer)+.025*math.cos(q*1.74+layer*.8))*t**3
   # Deep alternating cloth folds; waist rounds with the original hips.
   fold=(.008+.009*t)*math.sin(theta*8+layer*.6)
   y=y0+(yend-y0)*t+jag;radx=rx0+(rx1-rx0)*t+fold;radz=rz0+(rz1-rz0)*t+fold
   p0=np.array([radx*c,y,.003+radz*sn]);n0=unit((c,.08,sn));weight=ringbone(theta,t)
   outer.append(new.vert(p0,n0,weight,'dark'));inner.append(new.vert(p0-n0*.013,-n0,weight,'rag'))
  rr.append(outer);ii.append(inner)
 for k in range(levels-1):
  for q in range(seg):
   p=(q+1)%seg;new.quad(rr[k][q],rr[k][p],rr[k+1][p],rr[k+1][q]);new.quad(ii[k][p],ii[k][q],ii[k+1][q],ii[k+1][p])
 for k in [0,-1]:
  for q in range(seg):
   p=(q+1)%seg;new.quad(rr[k][q],ii[k][q],ii[k][p],rr[k][p])
# Continuous close-fitting foundation, overlapping two shorter pointed wrap layers.
shell(1.145,.705,.157,.238,.142,.190,0)
shell(1.142,.815,.166,.240,.146,.192,1)
shell(1.135,.955,.169,.223,.148,.175,2)
for i in range(start,len(new.p)):
 x,y,z=new.p[i];n=new.n[i];view='side' if abs(n[0])>abs(n[2])*1.03 else ('front' if n[2]>=0 else 'rear');x0,y0,x1,y1=cloth_boxes[view];u=np.clip((z+.2)/.4 if view=='side' else (x+.25)/.5,0,1);u=1-u if view=='rear'else u;vv=np.clip((1.15-y)/.45,0,1);new.uv[i]=pix.sample('dark',view,(x0+(x1-x0-1)*u,y0+(y1-y0-1)*vv))
# Adjust only old bare-arm flesh (never source hand/claws). Radial thickness reduction
# is directly bounded by source normalized forearm width. Preserve elbow/wrist center and seam.
for side,sign in [('l',1),('r',-1)]:
 ids=groups['bare_arm_flesh'];ids=ids[pv[ids,0]*sign>0];A0=pos['upperarm_'+side];E=pos['lowerarm_'+side];H=pos['hand_'+side]
 for i in ids:
  p0=pv[i];cand=[]
  for k,(lo,hi) in enumerate([(A0,E),(E,H)]):
   d=hi-lo;t=float(np.clip((p0-lo)@d/(d@d),0,1));center=lo+t*d;cand.append((np.linalg.norm(p0-center),k,t,center,d))
  _,k,t,center,d=min(cand,key=lambda x:x[0]);factor=(1-.12*math.sin(math.pi*t)**2) if k==0 else (1-.22*np.sin(math.pi*np.clip((t-.04)/.94,0,1))**2)
  if k==1 and t>.94: factor=1.
  delta=p0-center;pv[i]=center+delta*factor
# Internal thighs are hidden by the connected skirt. Reduce radial bulk only above
# the visible hem for minimum garment clearance, keeping knee/sole/visible leg exact.
for side,sgn in [('l',1),('r',-1)]:
 ids=groups['bare_legs'];ids=ids[(pv[ids,0]*sgn>0)&(pv[ids,1]>.735)];A0=pos['thigh_'+side];E=pos['calf_'+side];d=E-A0
 for i in ids:
  pp=pv[i];t=np.clip((pp-A0)@d/(d@d),0,1);center=A0+t*d;fade=np.clip((pp[1]-.735)/.17,0,1);pv[i]=center+(pp-center)*(1-.26*fade)
 # Raise belt/waist proportion without changing bone rests. At y below the new band,
# actual wrap/spine remains covered by volumetric skirt, original upper body untouched.
belt=groups['belt'];pv[belt,1]+=.147
# Wider existing waist circumference at raised vertical level; follow original torso.
pv[belt,0]*=1.04;pv[belt,2]*=1.03
# Upper edge of tabard follows raised belt, shorter tips emphasize leg proportion.
ids=groups['teal_tabard'];pv[ids,1]+=.132+.015*np.clip((pv[ids,1]-.4)/.6,0,1)
# Preserve signature teal panels on the OUTSIDE of the connected skirt. At the belt,
# keep original attachment; below it smoothly drape over the 0.192m shell.
fade=np.clip((1.132-pv[ids,1])/.115,0,1);pv[ids,2]+=np.sign(pv[ids,2])*.061*fade
# Actual original teal source mask for the old cloth UV points, not generic new texture.
for i in ids:
 x,y,z=pv[i];ny=nn[i];view='side' if abs(ny[0])>abs(ny[2])*1.03 else ('front' if ny[2]>=0 else 'rear');x0,y0,x1,y1=cloth_boxes[view]
 # Central teal panel uses its source crop, while dark skirt excludes cyan.
 if view=='front':x0,x1=278,353
 elif view=='rear':x0,x1=1190,1289
 u=np.clip((x+.075)/.15,0,1);u=1-u if view=='rear'else u;vv=np.clip((1.14-y)/.61,0,1);uv[i]=pix.sample('teal',view,(x0+(x1-x0-1)*u,y0+(y1-y0-1)*vv))
# Emit exact old unaffected faces and new local mesh. All old affected rag/hair triangles
# are removed; unchanged positions/UV/weights/normal arrays retained by old index mapping.
keep=~np.isin(tags,['hair','rag_layers']);oldf=ff[keep];oldtags=tags[keep];newp,newn,newu,newq,neww,newf,bad=new.arrays();assert bad==0
# Source-assisted real layer morph transfer by same group proximity; no source local
# animation rewrite and original V3b weight targets/keys remain byte-identical.
new_d=np.zeros((len(morph),len(newp),3),np.float32);newtags=np.array(new.tags)
# Preserve the exact previous normalized weld scale, not moving inherited claw tips.
# A 0.083mm crown difference changes the checker weld bin on those near-grid edges.
hix=np.unique(newf[newtags=='hair'].ravel());delta=float(newp[hix,1].max()-v[:,1].max());newp[hix,1]-=delta*np.clip((newp[hix,1]-2.05)/.12,0,1);mx=hix[np.argmax(newp[hix,1])];newp[mx,1]=v[:,1].max()
for cat in ['hair','rag_layers']:
 ix=np.unique(newf[newtags==cat].ravel());prev=groups[cat];distance,nearest=cKDTree(v[prev]).query(newp[ix],k=4);weights=1/np.maximum(distance,.004)**2;weights/=weights.sum(1)[:,None];new_d[:,ix]=np.einsum('nk,mnki->mni',weights,morph[:,prev[nearest]])
pv0=np.r_[pv,newp];nn0=np.r_[nn,newn];uv0=np.r_[uv,newu];jj0=np.r_[jj,newq];ww0=np.r_[ww,neww];fs0=np.r_[oldf,newf+len(pv)];tags0=np.r_[oldtags,newtags];morph0=np.concatenate([morph,new_d],axis=1)
# Remove unused original UV split vertices, preserve source positions and weights.
good=~checker_degenerate_mask(pv0,fs0);assert good[:len(oldf)].all(),{k:int(((~good[:len(oldf)])&(oldtags==k)).sum())for k in set(oldtags)};fs0=fs0[good];tags0=tags0[good];ix=np.unique(fs0.ravel());fs=np.searchsorted(ix,fs0).astype(np.uint32);pv0,nn0,uv0,jj0,ww0,morph0=pv0[ix],nn0[ix],uv0[ix],jj0[ix],ww0[ix],morph0[:,ix]
assert len(fs)<=16000;wr=Writer(oldj,oldb);a3=wr.j['meshes'][0]['primitives'][0]['attributes'];a3.update({'POSITION':wr.arr(pv0,'VEC3',target=34962,limits=True),'NORMAL':wr.arr(nn0,'VEC3',target=34962),'TEXCOORD_0':wr.arr(uv0,'VEC2',target=34962),'JOINTS_0':wr.arr(jj0,'VEC4',5123,34962),'WEIGHTS_0':wr.arr(ww0,'VEC4',target=34962)});pr=wr.j['meshes'][0]['primitives'][0];pr['indices']=wr.arr(fs.ravel(),'SCALAR',5125,34963);pr['targets']=[{'POSITION':wr.arr(d,'VEC3',target=34962,limits=True)}for d in morph0]
wr.j['images'][0]['bufferView']=wr.view(pix.bytes());out=P/'ghoul_v4.glb';wr.save(out);J,BB=read_glb(out.read_bytes());assert J['animations']==oldj['animations'] and J['skins']==oldj['skins'] and J['nodes']==oldj['nodes'];assert BB[:len(oldb)]==oldb
# Measured normalized input/body rest dimensions, source 17..938px high and belt center368.
r={'v3b_sha256':expected,'v4_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'git_blob':sha_git(out.read_bytes()),'triangles':len(fs),'removed_weld_slivers':int((~good).sum()),'exact_old_rig_animations_original_binary_prefix':True,'source_hair_mask_profiles':profiles,'semantic_src_samples':pix.counts,'semantic_inward_resamples':pix.shifts,'forearm_radius_reduction_min_factor':.78,'source_belt_center_height_fraction':(938-368)/(938-17),'old_belt_center_height_fraction':float(v[groups['belt'],1].mean()/np.ptp(v,0)[1]),'new_belt_center_height_fraction':float(pv[groups['belt'],1].mean()/np.ptp(pv0,0)[1]),'old_rag_min_y':float(v[groups['rag_layers'],1].min()),'new_rag_min_y':float(newp[np.unique(newf[newtags=='rag_layers'].ravel()),1].min()),'source_rag_hem_height_fraction':(938-615)/(938-17),'groups':{str(k):int((tags0==k).sum())for k in set(tags0)}}
(P/'ghoul_v4_receipt.json').write_text(json.dumps(r,indent=2));np.savez_compressed(P/'ghoul_v4_groups.npz',**{str(k):np.unique(fs[tags0==k].ravel())for k in set(tags0)});print(r)
