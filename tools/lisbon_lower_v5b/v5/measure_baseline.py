import json,pathlib,numpy as np,os
from mathutils import Vector
from mathutils.bvhtree import BVHTree
D=pathlib.Path(os.environ['LISBON_RESUME']); f=D/'v4c/actual_movement.ndjson'; meta=None; allgap=[]; hitcounts=[]; hem=[]; prev=None; frame_delta=[]; state=[];segments={k:[] for k in ("front","back","side")};early=[]
for line in f.open():
 row=json.loads(line)
 if meta is None:meta=[(p['faces'],p['waist']) for p in row['meshes']]
 mesh=[]
 for p,(faces,waist) in zip(row['meshes'],meta):
  v=[Vector(x) for x in p['verts']];b=BVHTree.FromPolygons(v,faces,all_triangles=True);mesh.append((p['source'],b,v,waist))
 g=[x for x in mesh if x[0].startswith('v4b/')];body=[x for x in mesh if x[0].startswith('source/')]
 counts={k:sum(len(b.overlap(c)) for _,c,_,_ in g) for k,b,_,_ in body}
 torso=body[0][1]
 gaps=[torso.find_nearest(v[i])[3]*1000 for _,_,v,waist in g for i in waist]
 allgap.extend(gaps);hitcounts.append(counts)
 for _,_,v,waist in g:
  for i in waist:
   q=v[i];k=("front" if q.y<0 else "back") if abs(q.y)>abs(q.x)*.85 else "side"
   segments[k].append(torso.find_nearest(q)[3]*1000)
 if prev is None: hemids=[[i for i,v in enumerate(p['verts']) if v[2]<.25] for p in row['meshes'] if p['source'].startswith('v4b/')]
 h=np.concatenate([np.asarray(p['verts'])[ids] for p,ids in zip([p for p in row['meshes'] if p['source'].startswith('v4b/')],hemids)])
 hem.append(float(h[:,2].min()));state.append(row['cloth'])
 if prev is not None:frame_delta.append(float(np.linalg.norm(h-prev,axis=1).max()*1000))
 prev=h
 print(row['frame'],counts,'median',round(float(np.median(gaps)),2),'p95',round(float(np.percentile(gaps,95)),2))
r={'frames':len(hitcounts),'body_module_samples':len(hitcounts)*len(hitcounts[0]),'frames_with_contacts':sum(any(x.values()) for x in hitcounts),'contacts':{k:sum(x[k] for x in hitcounts) for k in hitcounts[0]},'max_contacts_per_frame':{k:max(x[k] for x in hitcounts) for k in hitcounts[0]},'waist_samples':len(allgap),'waist_median_mm':float(np.median(allgap)),'waist_p95_mm':float(np.percentile(allgap,95)),'waist_min_mm':min(allgap),'waist_max_mm':max(allgap),'waist_2_to_15mm':float(np.mean((np.asarray(allgap)>=2)&(np.asarray(allgap)<=15))),'hem_min_ground_height_m':min(hem),'hem_max_frame_delta_mm':max(frame_delta),'hem_p95_frame_delta_mm':float(np.percentile(frame_delta,95)), 'final_cloth_coefficients':state[-1],'waist_segments':{k:{'min_mm':min(x),'median_mm':float(np.median(x)),'max_mm':max(x),'samples':len(x)} for k,x in segments.items()},'first205_max_frame_delta_mm':max(frame_delta[:204]),'status':'HOLD_VISUAL_AND_RUNTIME'}
(D/'v5/v4c_segment_baseline.json').write_text(json.dumps(r,indent=2));print('RECEIPT',r)
