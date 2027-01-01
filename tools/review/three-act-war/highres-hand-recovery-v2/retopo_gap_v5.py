# SPDX-License-Identifier: GPL-2.0-or-later
"""Exact Boolean local retopology from paired source negative-space silhouette. Provisional inferred sidewall only; no new anatomy claim."""
import bpy,bmesh,json,pathlib,collections,copy,math,hashlib
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform
P=pathlib.Path(__file__).parent;D=json.loads((P/'fit_v4.json').read_text());G=json.loads((P/'gap_v5.json').read_text());O=copy.deepcopy(D);R={}
mat=[]
for n in ['original_skin','negative_space_sidewall','temporary_wrist_cap']:
 m=bpy.data.materials.new(n);mat.append(m)
def construct(name,V,F):
 me=bpy.data.meshes.new(name);me.from_pydata(V,[],F);me.update();ob=bpy.data.objects.new(name,me);bpy.context.collection.objects.link(ob)
 for m in mat:me.materials.append(m)
 return ob
for s,d in D.items():
 V=np.array(d['local_vertices']);F=d['faces'];tri=[(f[0],f[k],f[k+1]) for f in F for k in range(1,len(f)-1)];tree=BVHTree.FromPolygons(V.tolist(),tri,all_triangles=True)
 ob=construct('original_'+s,V.tolist(),F);bm=bmesh.new();bm.from_mesh(ob.data);boundary=[e for e in bm.edges if e.is_boundary];assert len(boundary)==22
 cap=bmesh.ops.holes_fill(bm,edges=boundary,sides=0)['faces'];assert cap
 for f in cap:f.material_index=2
 bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));assert all(e.is_manifold for e in bm.edges);bm.to_mesh(ob.data);bm.free()
 poly=np.array(G[s]['polygon_local_xy']);n=len(poly);zlo=V[:,2].min()-.02;zhi=V[:,2].max()+.02;C=np.vstack([np.c_[poly,np.full(n,zlo)],np.c_[poly,np.full(n,zhi)]]);cf=[list(range(n-1,-1,-1)),list(range(n,2*n))]+[[i,(i+1)%n,(i+1)%n+n,i+n] for i in range(n)]
 cutter=construct('source_gap_'+s,C.tolist(),cf);bm=bmesh.new();bm.from_mesh(cutter.data)
 for f in bm.faces:f.material_index=1
 bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));assert all(e.is_manifold for e in bm.edges);bm.to_mesh(cutter.data);bm.free()
 bpy.context.view_layer.objects.active=ob;ob.select_set(True);mod=ob.modifiers.new('Paired source negative-space', 'BOOLEAN');mod.object=cutter;mod.operation='DIFFERENCE';mod.solver='EXACT';
 if hasattr(mod,'material_mode'):mod.material_mode='TRANSFER'
 bpy.ops.object.modifier_apply(modifier=mod.name);bpy.data.objects.remove(cutter,do_unlink=True);bm=bmesh.new();bm.from_mesh(ob.data);bm.faces.ensure_lookup_table();counts=collections.Counter(f.material_index for f in bm.faces);print(s,'boolean material faces',counts,'manifold',sum(not e.is_manifold for e in bm.edges));assert counts[1]>0 and counts[2]>0 and all(e.is_manifold for e in bm.edges)
 # Sidewall newly inferred from negative-space prism. Small bevel on boundary edges only, no displacement to other areas. 0.30mm < source inset.
 seam=[e for e in bm.edges if e.is_manifold and {f.material_index for f in e.link_faces}=={0,1}];print('bevel edges',len(seam));assert seam
 # Keep the source-safe exact cut; bevel on source boundary may shrink gap. Offset only 0.25mm, 2 segments; limit overlap. Any failed topology leaves HOLD.
 # L exact initial bevel passed. R .25mm overlap and un-beveled triangulation failed; narrower .10mm edge rounding is bounded by source inset.
 offset=.00025 if s=='L' else .00010;bevel=bmesh.ops.bevel(bm,geom=seam,offset=offset,segments=2,affect='EDGES',clamp_overlap=True);print('bevel faces',len(bevel.get('faces',[])))
 # Remove only temporary computational wrist cap. Original visible open wrist remains; no hidden cap retained.
 caps=[f for f in bm.faces if f.material_index==2];assert caps;bmesh.ops.delete(bm,geom=caps,context='FACES_ONLY');bm.edges.ensure_lookup_table();loose=[e for e in bm.edges if not e.link_faces];
 if loose:bmesh.ops.delete(bm,geom=loose,context='EDGES')
 isolated=[v for v in bm.verts if not v.link_edges];
 if isolated:bmesh.ops.delete(bm,geom=isolated,context='VERTS')
 bmesh.ops.triangulate(bm,faces=list(bm.faces),quad_method='BEAUTY',ngon_method='BEAUTY');
 # Actual four right-hand BVH pairs share numerically duplicated cut vertices within 2nm. Weld only the observed 50um neighborhood, threshold .1um.
 if s=='R':
  center=Vector((.05500964,.02633978,.002148015));suspects=[v for v in bm.verts if (v.co-center).length<.00005];before_count=len(bm.verts);bmesh.ops.remove_doubles(bm,verts=suspects,dist=.0000001);print('right targeted numeric weld',before_count-len(bm.verts),flush=True)
 
 # Remove exact zero-area cut microfacets only: weld coincident computed vertices in local cut ROI and dissolve degenerate edges.
 candidate=[v for v in bm.verts if .043<v.co.x<.087 and v.co.y>.018];bmesh.ops.remove_doubles(bm,verts=candidate,dist=1e-7);tiny=[e for e in bm.edges if all(.043<v.co.x<.087 and v.co.y>.018 for v in e.verts) and e.calc_length()<1e-7];
 if tiny:bmesh.ops.dissolve_degenerate(bm,edges=tiny,dist=1e-7)
 bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>3],quad_method='BEAUTY',ngon_method='BEAUTY');bm.verts.ensure_lookup_table();bm.verts.index_update();bm.faces.ensure_lookup_table();bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));
 VV=np.array([tuple(v.co) for v in bm.verts]);FF=[list(v.index for v in f.verts) for f in bm.faces];cutfaces=[i for i,f in enumerate(bm.faces) if f.material_index==1];bd=[e for e in bm.edges if e.is_boundary];nonman=[e for e in bm.edges if not(e.is_boundary or e.is_manifold)];assert len(bd)==22 and not nonman,(s,len(bd),len(nonman));bm.free()
 # Original outer surface vertex correspondence, exact source skin weights wherever original vertex retained. New cut edge weights use nearest actual pre-cut triangle barycentric transfer, at most 4 influences.
 weights=[];exact=0;new_dist=[];orig_idx=[]
 for v in VV:
  dist=np.linalg.norm(V-v,axis=1);i=int(dist.argmin())
  if dist[i]<1e-7:weights.append(d['weights'][i]);exact+=1;orig_idx.append(i);continue
  p,norm,t,dd=tree.find_nearest(Vector(v));assert p is not None;ids=tri[t];a,b,c=[V[i] for i in ids];matx=np.stack([b-a,c-a],axis=1);uv=np.linalg.lstsq(matx,np.array(p)-a,rcond=None)[0];w=np.maximum([1-uv.sum(),uv[0],uv[1]],0);w/=w.sum();acc=collections.defaultdict(float)
  for idx,amt in zip(ids,w):
   for key,val in d['weights'][idx].items():acc[key]+=val*amt
  nw=dict(sorted(acc.items(),key=lambda x:-x[1])[:4]);total=sum(nw.values());assert total>0;weights.append({k:float(v/total) for k,v in nw.items()});new_dist.append(float(dd));orig_idx.append(-1)
 # All vertices outside source modification must be preserved; far hand regions not involved in cut exactly.
 far=np.flatnonzero((V[:,0]<.042)|(V[:,0]>.086)|(V[:,1]<.018));old_preserved=set(orig_idx);missing_far=[int(i) for i in far if i not in old_preserved];assert not missing_far,(s,len(missing_far))
 # Mesh intersections in actual geometry (exclude adjacent shared original edges). Winding local outward; restore world orientation under mirrored source basis.
 T=BVHTree.FromPolygons(VV.tolist(),FF,all_triangles=True);over=[(a,b) for a,b in T.overlap(T) if a<b and not(set(FF[a])&set(FF[b]))];
 if over:
  print('INTERSECTION_DETAIL',s,[{'pair':q,'triangles':[VV[FF[i]].tolist() for i in q]} for q in over],flush=True);raise RuntimeError('HOLD right exact cut overlap')
 A=np.array(d['basis']);org=np.array(d['origin']);FF_world=[list(reversed(f)) if np.linalg.det(A)<0 else f for f in FF];
 d['local_vertices']=VV.tolist();d['vertices']=(org+VV@A.T).tolist();d['faces']=FF_world;d['weights']=weights;assert d['bones']==O[s]['bones'];R[s]={'original_vertices':len(V),'new_vertices':len(VV),'original_triangles':len(tri),'new_triangles':len(FF),'retained_exact_original_vertices':exact,'new_cut_or_bevel_vertices':len(VV)-exact,'cut_surface_triangle_count':len(cutfaces),'max_new_vertex_distance_from_prior_surface_mm':max(new_dist,default=0)*1000,'new_vertex_nearest_surface_weight_transfer':True,'outside_roi_vertices_all_exact':True,'original_open_wrist_boundary_edges':22,'cut_result_open_wrist_boundary_edges':len(bd),'nonadjacent_triangle_intersections':len(over),'bevel_edges':len(seam),'bevel_offset_mm':offset*1000,'right_numeric_weld':'observed cut duplicate ~2nm, local 50um neighborhood weld .1um','bevel_trial_rejected':'0.25mm trial introduced four right-hand nonadjacent intersections; narrower edge rounding','sidewall_depth_inferred_from_prior_surface':True,'runtime_approved':False}
 print(s,R[s],flush=True)
(P/'fit_v5.json').write_text(json.dumps(D));(P/'retopo_gap_receipt_v5.json').write_text(json.dumps(R,indent=2));print('RETOPO_GAP_READY',flush=True)
