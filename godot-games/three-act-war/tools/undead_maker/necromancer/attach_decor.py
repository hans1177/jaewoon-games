"""Bounded positional attachment of exactly checker-detached chain ornaments/shoulder medallions."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
from undead_maker import *
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
P=Path(__file__).resolve().parent/'output';file=P/'necromancer.glb';raw=file.read_bytes();assert sha_git(raw)=='4d75e12795284dc2096dd8d92821642193d2aa78'
j,b=read_glb(raw);pr=j['meshes'][0]['primitives'][0];at=pr['attributes'];v=access(j,b,at['POSITION']).copy();f=access(j,b,pr['indices']).reshape(-1,3);groups=np.load(P/'geometry_groups.npz');grouplist={k:groups[k]for k in groups.files}
_,wd=np.unique((v/max(np.ptp(v,0).max(),1e-9)*2e4).round(),axis=0,return_inverse=True);wd=wd.ravel();G=wd[f];N=wd.max()+1;_,label=connected_components(coo_matrix((np.ones(len(G)*2),(np.r_[G[:,0],G[:,1]],np.r_[G[:,1],G[:,2]])),shape=(N,N)),False);lf=label[G[:,0]];counts=np.bincount(lf);bc=np.array([[1,0,0],[0,1,0],[0,0,1],[.5,.5,0],[0,.5,.5],[.5,0,.5],[1/3,1/3,1/3],[.66,.17,.17],[.17,.66,.17],[.17,.17,.66]])
pts=np.einsum('bk,nkj->nbj',bc,v[f]).reshape(-1,3);pl=np.repeat(lf,10);mm=np.ptp(v[:,1])/1900;records=[];changed=set()
for i in np.where((counts>0)&(counts<400))[0]:
 ids=np.unique(f[lf==i]);q=pts[pl==i];other=pts[pl!=i];dist=cKDTree(other).query(q)[0].min()/mm
 if dist<=15:continue
 group=next((k for k,ix in grouplist.items()if np.isin(ids,ix).all()),'unknown');assert group in ['robe_trim','shoulder_crown'],(group,dist,q.mean(0))
 target_groups=['robe_lower','robe_overlay','belt']if group=='robe_trim'else ['shoulder','torso']
 tv=np.unique(np.r_[tuple(grouplist[x]for x in target_groups)] if False else np.concatenate([grouplist[x]for x in target_groups]));mask=np.isin(f,tv).all(1)
 surface=np.einsum('bk,nkj->nbj',bc,v[f[mask]]).reshape(-1,3);dd,nearest=cKDTree(surface).query(q);k=int(dd.argmin());delta=surface[nearest[k]]-q[k];length=np.linalg.norm(delta);delta=delta*max(0,1-.001/length)
 v[ids]+=delta.astype(np.float32);changed.update(ids.tolist());records.append({'group':group,'triangles':int(counts[i]),'vertices':len(ids),'checker_before_normalized_mm':float(dist),'translation_mm':(delta*1000).tolist(),'actual_surface_distance_after_mm':float((length-np.linalg.norm(delta))*1000),'original_center_m':q.mean(0).tolist()})
assert len(records)==6,records
# Preserve original mesh topology, UV, all joint/weight arrays, all original animations, and original bytes except position payload.
acc=j['accessors'][at['POSITION']];view=j['bufferViews'][acc['bufferView']];offset=view.get('byteOffset',0)+acc.get('byteOffset',0);assert view.get('byteStride')in (None,12)
bb=bytearray(b);bb[offset:offset+v.nbytes]=v.tobytes();acc['min']=v.min(0).tolist();acc['max']=v.max(0).tolist()
# Writer without additional arrays, same GLB payload, exact existing animation/skin objects.
w=Writer(j,bytes(bb));out=P/'necromancer_attached.glb';w.save(out)
jj,B=read_glb(out.read_bytes());assert jj['animations']==j['animations'] and jj['skins']==j['skins'] and jj['nodes']==j['nodes']
for k,i in at.items():
 if k!='POSITION':assert access(jj,B,i).tobytes()==access(j,b,i).tobytes()
assert access(jj,B,pr['indices']).tobytes()==access(j,b,pr['indices']).tobytes()
rr={'source_candidate_git':sha_git(raw),'attached_candidate_git':sha_git(out.read_bytes()),'sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'records':records,'modified_vertices':len(changed),'unchanged_geometry_attributes_except_positions':True,'all_motion_skin_nodes_identical':True}
(P/'necromancer_attachment.json').write_text(json.dumps(rr,indent=2));print(rr)
