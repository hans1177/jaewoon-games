"""Sculpt just the V11 knight seat into a shallow rounded cavalry-derived saddle.
Retain verified seat grid, underside, skin, indices, atlas/UV2, rig and animations.
"""
from pathlib import Path
import argparse,json,hashlib,numpy as np
from mount_maker import Writer,read_glb,access,sha_git,unit
from cavalry_finish import mesh
ROOT=Path(__file__).resolve().parent
def put(w,i,a):
 ac=w.j['accessors'][i];v=w.j['bufferViews'][ac['bufferView']];o=v.get('byteOffset',0)+ac.get('byteOffset',0);dt={5126:'<f4',5125:'<u4',5123:'<u2'}[ac['componentType']];x=np.ascontiguousarray(a,dtype=dt).tobytes();assert len(x)==v['byteLength'];w.buf[o:o+len(x)]=x
 if 'min'in ac:ac['min']=a.min(0).tolist();ac['max']=a.max(0).tolist()
def make(inp,out,report,cavalry):
 raw=inp.read_bytes();assert sha_git(raw)=='d5252f4cb1e3186c1d655c875743c7de1504865c';assert sha_git(cavalry.read_bytes())=='90cba695e488189bb342a8d9aaaf1d7fad91f208'
 j,b=read_glb(raw);w=Writer(raw);C,H=mesh(j,b,'source_tack');P=C['POSITION'];N=C['NORMAL'];F=H[1684:2076];V=np.unique(F);assert len(V)==198 and len(F)==392
 # Actual approval reference cross section: cavalry center y=1.864 and outer y=1.817 (z=.123), not a U-box.
 cj,cb=read_glb(cavalry.read_bytes());A,B=mesh(cj,cb,'source_tack');R=A['POSITION'][np.unique(B[316:524])];R=R[np.isclose(R[:,2],.123,atol=.002)];xref=R[np.abs(R[:,0])<.001,1].max();eref=R[np.abs(R[:,0])>.20,1].max();assert xref>eref
 pv=P.copy();nv=N.copy();rows=[];mids=[];edge_rat=[];topidx=[];botidx=[]
 for z in sorted(np.unique(P[V,2])):
  row=V[np.isclose(P[V,2],z)];xs=sorted(np.unique(P[row,0]));pairs=[]
  for x in xs:
   ids=row[np.isclose(P[row,0],x)];assert len(ids)==2
   low,high=ids[np.argsort(P[ids,1])];pairs.append((low,high));topidx.append(high);botidx.append(low)
  midlow,midtop=pairs[4];end=min(1.,abs(float(z)-.035)/.425);center=float(P[midtop,1])+.022*(1-end**2);mids.append(center)
  edge_y=[];side_report=[]
  for q in (0,8):
   low,high=pairs[q];wall=float(P[high,1]-P[low,1]);height=.43*wall;edge_y.append(float(P[low,1])+height);edge_rat.append(height/wall);side_report.append([wall,height])
  for q,(low,high) in enumerate(pairs):
   u=abs((q-4)/4);edge=edge_y[0 if q<4 else 1]
   # Broad gently convex seating area across the center; curved leather side
   # rolls downward into the preserved cloth-contact underside. Raised ends remain.
   blend=max(0.,(u-.10)/.90)**2.15
   pv[high,1]=max(float(P[low,1])+.022,center*(1-blend)+edge*blend)
  rows.append(dict(z=float(z),old_center=float(P[midtop,1]),new_center=float(pv[midtop,1]),sidewall_m=side_report,new_sides_y=[float(pv[pairs[0][1],1]),float(pv[pairs[-1][1],1])]))
 assert len(topidx)==len(botidx)==99 and np.array_equal(pv[botidx],P[botidx])
 # Recompute area-weighted normals for the closed seat only, using original
 # winding (top/bottom and shared side vertices). No other normals touched.
 # Existing V11 shell has twelve same-direction shared edges, causing
 # dark triangular corners. Orient the seat consistently using full adjacency.
 from collections import defaultdict,deque
 ed=defaultdict(list)
 for fi,f in enumerate(F):
  for a,b in zip(f,np.roll(f,-1)):ed[tuple(sorted([int(a),int(b)]))].append((fi,bool(a<b)))
 adj=defaultdict(list)
 for v in ed.values():
  assert len(v)==2
  (a,sa),(b,sb)=v;adj[a].append((b,sa==sb));adj[b].append((a,sa==sb))
 flip={0:False};queue=deque([0])
 while queue:
  a=queue.popleft()
  for b,same in adj[a]:
   val=flip[a]^same
   if b in flip:assert flip[b]==val
   else:flip[b]=val;queue.append(b)
 assert len(flip)==len(F);F=F.copy();fi=np.array([i for i,v in flip.items()if v],int);F[fi]=F[fi][:,[0,2,1]]
 T=pv[F];vol=float(np.sum(np.einsum('ij,ij->i',T[:,0],np.cross(T[:,1],T[:,2])))/6)
 if vol<0:F=F[:,[0,2,1]]
 H2=H.copy();H2[1684:2076]=F;reoriented=int(np.any(H2!=H,axis=1).sum())
 T=pv[F];n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]);assert np.linalg.norm(n,axis=1).min()>1e-8
 accum=np.zeros_like(pv)
 for k in range(3):np.add.at(accum,F[:,k],n)
 for i in V:nv[i]=unit(accum[i])
 # Seat's existing topology/skin and all other geometry exact.
 q=next(m['primitives'][0]for m in w.j['meshes']if m['name']=='source_tack');put(w,q['attributes']['POSITION'],pv);put(w,q['attributes']['NORMAL'],nv);put(w,q['indices'],H2);w.save(out)
 raw2=out.read_bytes();marker=next(x for x in j['nodes']if x['name']=='saddle');mid=np.interp(marker['translation'][2], [x['z']for x in rows],[x['new_center']for x in rows]);assert .025<marker['translation'][1]-mid<.075
 edge={};
 for f in F:
  for a,b in zip(f,np.roll(f,-1)):e=tuple(sorted([int(a),int(b)]));edge[e]=edge.get(e,0)+1
 assert all(v==2 for v in edge.values())
 O=np.array([s for row in rows for s in row['sidewall_m']]);r=dict(input_git_blob=sha_git(raw),output_git_blob=sha_git(raw2),output_sha256=hashlib.sha256(raw2).hexdigest(),cavalry_approved_git_blob=sha_git(cavalry.read_bytes()),cavalry_reference_cross_center_y_m=float(xref),cavalry_reference_cross_edge_y_m=float(eref),cavalry_reference_z_m=.123,seat_face_range=[1684,2076],seat_faces=392,seat_closed_manifold_edges=len(edge),seat_boundary_edges=0,seat_reoriented_faces=reoriented,seat_oriented_shared_edges=588,all_sidewall_height_ratios_max=max(edge_rat),old_sidewall_height_m_range=[float(O[:,0].min()),float(O[:,0].max())],new_sidewall_height_m_range=[float(O[:,1].min()),float(O[:,1].max())],seat_center_y_m=float(mid),seat_center_raise_m=float(mid-np.interp(.035,[x['z']for x in rows],[x['old_center']for x in rows])),seat_ends_rise_m=[float(rows[0]['new_center']-mid),float(rows[-1]['new_center']-mid)],saddle_marker_unchanged=True,saddle_marker_gap_m=float(marker['translation'][1]-mid),saddle_reference_vertical_shift_m=float(marker['translation'][1]-1.914),rows=rows,top_vertex_ids=[int(i)for i in topidx],underside_vertex_ids=[int(i)for i in botidx],note='Actual rounded top with downward-curved leather sides based on approved cavalry cross-section; unchanged V11 underside and native marker. All other GLB geometry and UV2/atlas, rig, bones, motion preserved.')
 report.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps({k:v for k,v in r.items()if k not in ['rows','top_vertex_ids','underside_vertex_ids']}))
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--input',type=Path,default=ROOT/'previous/knight_v11.glb');p.add_argument('--output',type=Path,default=ROOT/'output/knight_mount.glb');p.add_argument('--report',type=Path,default=ROOT/'output/knight_saddle_v12.json');p.add_argument('--cavalry',type=Path,default=ROOT/'output/cavalry_mount.glb');a=p.parse_args();make(a.input,a.output,a.report,a.cavalry)
