import bpy,bmesh,sys,math,json,pathlib,hashlib
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from collections import Counter
P=[];F=[]
for l in open('head_retopo.obj'):
 if l.startswith('v '):P.append(Vector(tuple(map(float,l.split()[1:4]))))
 elif l.startswith('f '):F.append(tuple(int(x.split('/')[0])-1 for x in l.split()[1:]))
patch=json.load(open('eye-aperture-patches.json'));src=json.load(open('cc0-eye-components.json'));assert src['source_blob']=='d26635e9326e3cca30778fd7b9c00062b03cce09'
centers=[(.2583197355270386,-.07847058773040771,.09894120693206787),(.25539636611938477,.11941182613372803,.09894120693206787)];names=['helper-r-eye','helper-l-eye'];allremove=set(x for z in patch for x in z['selected_faces']);bodyf=[f for i,f in enumerate(F) if i not in allremove];bodytree=BVHTree.FromPolygons(P,bodyf);fits=[]
for i,(s,n) in enumerate(zip(patch,names)):
 comp=src['components'][n];q=[Vector(x) for x in comp['positions']];mn=Vector([min(x[k] for x in q) for k in range(3)]);mx=Vector([max(x[k] for x in q) for k in range(3)]);m=(mn+mx)*.5;cf=comp['faces'];c=Vector(centers[i]);bd=[P[x] for x in s['boundary_vertices']];r=max(math.hypot(x.y-c.y,x.z-c.z) for x in bd)*1.08;scale=r/((mx.x-mn.x)*.5);depth=(mx.z-mn.z)*scale*.5;mapped=[Vector((c.x-depth+(q0.z-m.z)*scale,c.y+(q0.x-m.x)*scale,c.z+(q0.y-m.y)*scale)) for q0 in q];tree=BVHTree.FromPolygons(mapped,cf);pairs=bodytree.overlap(tree)
 # Source aperture boundary corners must be backed by actual eyeball. Compare front depth with skin boundary from source.
 misses=0;over=0;gap=[]
 for x in bd:
  origin=Vector((1.,x.y,x.z));hit,normal,face,d=tree.ray_cast(origin,Vector((-1,0,0)),2.)
  if hit is None:misses+=1;continue
  diff=hit.x-x.x;gap.append(diff);over+=diff>.003
 # Visible globe protrusion outside actual source aperture? compare actual nearest ray depths across nearby source visible body.
 rec={'eye':i,'component':n,'source_vertices':len(q),'source_faces':len(cf),'uniform_scale':scale,'source_radius':r,'target_front_iris_x':c.x,'body_globe_intersection_pairs':len(pairs),'aperture_boundary_missed_rays':misses,'aperture_boundary_front_penetration_gt_3mm':over,'boundary_depth_diff_minmax':[min(gap),max(gap)],'source_aperture_boundary_vertices':len(bd),'note':'No destructive output. Overlaps and shallow clearance mean no safely seated eyeball without a source-constrained lid/socket wall.'};fits.append(rec);print(rec,flush=True)
pathlib.Path('eye-fit-diagnosis.json').write_text(json.dumps({'status':'HOLD_EYE_APERTURE_GLOBE_FIT_DIAGNOSIS','fits':fits,'visual_approval':False,'game_registration':False},indent=2))
