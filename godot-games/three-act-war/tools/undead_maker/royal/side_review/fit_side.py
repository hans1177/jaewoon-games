"""Single source-clear side/hip attachment review; exact V3 prior model preserved. No motion changes."""
from pathlib import Path
import sys,json,io,hashlib,numpy as np
from PIL import Image,ImageDraw
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import distance_transform_edt,binary_erosion
from scipy.spatial import cKDTree
R=Path(__file__).resolve().parent;sys.path.insert(0,str(R.parent));sys.path.insert(0,str(R.parent/'references'))
from assemble_geometry import assemble,Atlas,Tagged,blend,unit
from undead_maker import read_glb,access,Writer,sha_git
src=R.parent/'head_size_review/royal_head.glb';raw=src.read_bytes();assert hashlib.sha256(raw).hexdigest()=='2f516031cf18fcc58fe3943633d542425eb7576afdd891edafd7c9254075833a'
artraw=(R/'input/royal_body_side_clear.png').read_bytes();assert sha_git(artraw)=='fa38074aceb34924d8337dc01d3f51c35a6aa209';art=Image.open(io.BytesIO(artraw)).convert('RGB')
j,b=read_glb(raw);q=j['meshes'][0]['primitives'][0];A=q['attributes'];P=access(j,b,A['POSITION']);N=access(j,b,A['NORMAL']);U=access(j,b,A['TEXCOORD_0']);J=access(j,b,A['JOINTS_0']);W=access(j,b,A['WEIGHTS_0']);F=access(j,b,q['indices']).reshape(-1,3);p,n,uv,j0,w0,f,tags=assemble();assert np.array_equal(f,F);head=(J[:,0]==54)&(W[:,0]>.999);assert np.array_equal(p[~head],P[~head]);assert np.array_equal(uv,U) and np.array_equal(j0,J) and np.array_equal(w0,W)
base=np.unique(F[tags=='base_body']);pants=base[(P[base,1]>.70)&(P[base,1]<1.36)];base_tree=cKDTree(P[pants])
position=P.copy();normal=N.copy();joints=J.copy();weights=W.copy();regions={};B={j['nodes'][i]['name']:k for k,i in enumerate(j['skins'][0]['joints'])}
for group,ys,ds in [('tassets',[.90,1.00,1.10,1.20,1.27],[.058,.063,.077,.102,.107]),('tabard_long',[.73,.85,.99,1.12,1.258,1.26],[.025,.042,.057,.095,.107,.107])]:
 ix=np.unique(F[tags==group]);rear=ix[P[ix,2]<0];fun=PchipInterpolator(ys,ds,extrapolate=False);y=np.clip(P[rear,1],ys[0],ys[-1]);d=fun(y);slope=fun.derivative()(y);position[rear,2]+=d
 normal[rear,1]-=normal[rear,2]*slope;normal[rear]/=np.maximum(1e-9,np.linalg.norm(normal[rear],axis=1,keepdims=True))
 if group=='tassets':
  for i in ix:
   k=np.clip((P[i,1]-1.15)/.10,0,1)*.78
   if k<=0:continue
   z={}
   for bone,w in zip(J[i],W[i]):
    if w>0:z[int(bone)]=z.get(int(bone),0)+w*(1-k)
   z[B['pelvis']]=z.get(B['pelvis'],0)+k
   zz=sorted(z.items(),key=lambda x:(-x[1],x[0]))[:4];joints[i]=[x[0]for x in zz]+[0]*(4-len(zz));weights[i]=[x[1]/sum(v for k,v in zz)for x in zz]+[0.]*(4-len(zz))
 rt=rear[P[rear,1]>1.16];old=base_tree.query(P[rt])[0];new=base_tree.query(position[rt])[0];regions[group]={'rear_vertices_moved':len(rear),'max_z_displacement_mm':float(d.max()*1000),'root_rear_vertex_nearest_before_median_mm':float(np.median(old)*1000),'root_rear_vertex_nearest_after_median_mm':float(np.median(new)*1000),'root_rear_max_before_mm':float(old.max()*1000),'root_rear_max_after_mm':float(new.max()*1000)}
atlas=Atlas();chart_bbox,chart_rect=atlas.charts['body_1'];x0,y0,x1,y1=chart_bbox;ax,ay,aw,ah=chart_rect
cy0,cy1=405,533;ay0=round(ay+(cy0-y0)/(y1-y0)*ah);ay1=round(ay+(cy1-y0)/(y1-y0)*ah);rect=(ax,ay0,ax+aw,ay1)
lo=(U[F]*2048).min(1);hi=(U[F]*2048).max(1);xx,yy,xx1,yy1=rect;over=(hi[:,0]>=xx-3)&(lo[:,0]<=xx1+3)&(hi[:,1]>=yy-3)&(lo[:,1]<=yy1+3);assert not over.any()
crop=art.crop((x0,cy0,x1,cy1));mask=Image.new('1',crop.size);ImageDraw.Draw(mask).polygon([(x-x0,y-cy0)for x,y in [(709,405),(831,405),(827,445),(823,479),(824,520),(799,519),(761,501),(731,505),(682,528),(680,516),(691,476),(703,442)]],fill=1)
mask=binary_erosion(np.array(mask),iterations=2);_,ii=distance_transform_edt(~mask,return_indices=True);im=np.array(crop);im=im[ii[0],ii[1]]
iv=j['bufferViews'][j['images'][0]['bufferView']];origimg=Image.open(io.BytesIO(b[iv['byteOffset']:iv['byteOffset']+iv['byteLength']])).convert('RGB');newimg=origimg.copy();newimg.paste(Image.fromarray(im).resize((xx1-xx,yy1-yy),Image.Resampling.BILINEAR),(xx,yy));before=np.array(origimg);after=np.array(newimg);outside=np.ones(before.shape[:2],bool);outside[yy:yy1,xx:xx1]=False;assert np.array_equal(before[outside],after[outside]);imbytes=io.BytesIO();newimg.save(imbytes,format='PNG',optimize=True)
m=Tagged(atlas);m.mark('side_tasset_connectors')
def side_uv(p,layer):
 x=744+380*p[2];y=np.interp(p[1],[.96,1.10,1.24],[525,470,409]);return ((ax+aw*np.clip((x-x0)/(x1-x0),.01,.99))/2048,(ay0+(ay1-ay0)*np.clip((y-cy0)/(cy1-cy0),.018,.982))/2048)
for s in [-1,1]:
 th=B['thigh_l' if s>0 else 'thigh_r'];pel=B['pelvis']
 for layer,rings in enumerate([[(1.236,.165,-.070,.140),(1.17,.207,-.089,.151),(1.098,.226,-.111,.159)],[(1.130,.195,-.093,.145),(1.055,.229,-.112,.155),(.965,.240,-.128,.164)]]):
  rows=[];inner=[]
  for k,(y,x,zr,zf) in enumerate(rings):
   row=[];ins=[];w=blend((pel,.9-.14*k),(th,.1+.14*k))
   for i in range(9):
    t=i/8;z=zr+(zf-zr)*t;pp=np.array([s*(x+.017*np.sin(np.pi*t)),y+.009*np.sin(np.pi*t),z]);nn=unit((s,.10,(t-.5)*.35));uv0=side_uv(pp,layer)
    row.append(m.vert(pp,nn,w,'metal2',uv0));ins.append(m.vert(pp-nn*.009,-nn,w,'metal2',uv0))
   rows.append(row);inner.append(ins)
  for k in range(2):
   for i in range(8):m.quad(rows[k][i],rows[k][i+1],rows[k+1][i+1],rows[k+1][i]);m.quad(inner[k][i+1],inner[k][i],inner[k+1][i],inner[k+1][i+1])
   for i in [0,8]:m.quad(rows[k][i],inner[k][i],inner[k+1][i],rows[k+1][i])
  for k in [0,2]:
   for i in range(8):m.quad(rows[k][i],inner[k][i],inner[k][i+1],rows[k][i+1])
sp,sn,su,sj,sw,sf,st=m.final();assert len(F)+len(sf)<=16000
wr=Writer(j,b);pr=wr.j['meshes'][0]['primitives'][0];pr['attributes']={n:wr.arr(np.concatenate([a,z]),typ,ct,34962,n=='POSITION')for n,a,z,typ,ct in [('POSITION',position,sp,'VEC3',5126),('NORMAL',normal,sn,'VEC3',5126),('TEXCOORD_0',U,su,'VEC2',5126),('JOINTS_0',joints,sj,'VEC4',5123),('WEIGHTS_0',weights,sw,'VEC4',5126)]};pr['indices']=wr.arr(np.r_[F,sf+len(P)].ravel(),'SCALAR',5125,34963);wr.j['images'][0]['bufferView']=wr.view(imbytes.getvalue())
out=R/'royal_side.glb';wr.save(out);new,nb=read_glb(out.read_bytes());assert new['nodes']==j['nodes'] and new['skins']==j['skins'] and new['animations']==j['animations'] and nb[:len(b)]==b
changed=np.flatnonzero(np.any(position!=P,1));normchanged=np.flatnonzero(np.any(normal!=N,1));weightchanged=np.flatnonzero(np.any(weights!=W,1)|np.any(joints!=J,1));allowed=np.unique(F[np.isin(tags,['tassets','tabard_long'])]);assert not np.setdiff1d(np.r_[changed,normchanged,weightchanged],allowed).size
receipt={'source_side_git':sha_git(artraw),'before_sha256':hashlib.sha256(raw).hexdigest(),'after_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'after_git_blob':sha_git(out.read_bytes()),'regions':regions,'changed_old_positions':len(changed),'changed_old_normals':len(normchanged),'changed_old_weights':len(weightchanged),'new_connector_vertices':len(sp),'triangles_before':len(F),'triangles_after':len(F)+len(sf),'new_triangles':len(sf),'head_and_all_unaffected_geometry_exact':True,'all_original_UV_exact':True,'rig_old_motion_and_BIN_prefix_exact':True,'source_isolated_atlas_patch':rect,'outside_atlas_pixel_data_exact':True,'existing_triangle_bbox_overlap_with_patch_3px_margin':int(over.sum()),'scope':'rear tabard/tasset root seam fit and side source-clear hip plate connectors only; no other geometry, no source motion/ground rewrite'}
(R/'royal_side_receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps(receipt,indent=2))
