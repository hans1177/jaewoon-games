import bpy,bmesh,sys,math,json,pathlib,hashlib
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from collections import defaultdict
P=[];F=[]
for l in open('head_retopo.obj'):
 if l.startswith('v '):P.append(Vector(tuple(map(float,l.split()[1:4]))))
 elif l.startswith('f '):F.append(tuple(int(x.split('/')[0])-1 for x in l.split()[1:]))
assert hashlib.sha256(pathlib.Path('head_retopo.obj').read_bytes()).hexdigest()=='160bf9109bef7ce24e9add80f952160b73acaae2ba68850a1ec9618a9d2283bf'
patch=json.load(open('eye-aperture-patches.json'));src=json.load(open('cc0-eye-components.json'));assert src['source_blob']=='d26635e9326e3cca30778fd7b9c00062b03cce09'
centers=[(.2583197355270386,-.07847058773040771,.09894120693206787),(.25539636611938477,.11941182613372803,.09894120693206787)];names=['helper-r-eye','helper-l-eye'];allremove=set(x for z in patch for x in z['selected_faces']);bodyf=[f for i,f in enumerate(F) if i not in allremove];bodytree=BVHTree.FromPolygons(P,bodyf);fits=[];eye_parts=[];bodyP=list(P);bodyF=list(bodyf);newfaces=[]
# Exact cyclic source aperture boundary. Orient collar opposite the retained head's shared edges.
def ordered_boundary(s):
 edges={tuple(sorted(x)) for x in s['boundary_edges']};links={}
 for f in bodyf:
  for a,b in zip(f,f[1:]+f[:1]):
   if tuple(sorted((a,b))) in edges:links[b]=a
 assert len(links)==len(edges);start=min(links);ring=[start];x=links[start]
 while x!=start:ring.append(x);x=links[x];assert len(ring)<=len(edges)
 assert len(ring)==len(edges);return ring
for i,(s,n) in enumerate(zip(patch,names)):
 comp=src['components'][n];q=[Vector(x) for x in comp['positions']];mn=Vector([min(x[k] for x in q) for k in range(3)]);mx=Vector([max(x[k] for x in q) for k in range(3)]);m=(mn+mx)*.5;cf=[tuple(f) for f in comp['faces']];c=Vector(centers[i]);ring=ordered_boundary(s);bd=[P[x] for x in ring];r=max(math.hypot(x.y-c.y,x.z-c.z) for x in bd)*1.08;scale=r/((mx.x-mn.x)*.5);depth=(mx.z-mn.z)*scale*.5
 # Find a bounded recess which avoids actual retained head surface contact, keeping iris near source depth.
 found=None
 for recess in [0,.001,.002,.003,.004,.005,.006,.007,.008,.010]:
  ec=Vector((c.x-depth-recess,c.y,c.z));mapped=[Vector((ec.x+(q0.z-m.z)*scale,ec.y+(q0.x-m.x)*scale,ec.z+(q0.y-m.y)*scale)) for q0 in q];tree=BVHTree.FromPolygons(mapped,cf);pairs=bodytree.overlap(tree)
  if not pairs:found=(recess,ec,mapped,tree);break
 assert found is not None,'no source-bounded recession removes actual globe/head intersection'
 recess,ec,mapped,tree=found;print('EYE_RECESS',i,recess,'all globe/head intersections zero',flush=True);eye_parts.append((mapped,cf))
 # Build an anatomically motivated concealed socket shell by following the actual CC0 globe
 # surface with measured clearance. The visible source aperture edge stays exact; hidden support
 # is explicitly modeled, not inferred from source artwork. The collar joins boundary to front globe
 # surface radial angle, then wraps around it externally to posterior pole.
 # Each boundary point ray crosses actual globe front at same source Y/Z; slightly shrink only
 # internal rim in Y/Z so the visible support never extends beyond source opening.
 # Stable eye socket parameterization: source aperture boundary ordered by cumulative 2D arc length.
 # Do NOT reuse potentially folded radial azimuths. Fit a conservative smooth ellipse to the
 # measured visible opening, then map each ordered boundary sample by arc-length to ellipse.
 # This is the internally modeled lid strip, not claiming a hidden source anatomy.
 from math import hypot,atan2,cos,sin,pi
 steps=[hypot(bd[(k+1)%len(bd)].y-bd[k].y,bd[(k+1)%len(bd)].z-bd[k].z) for k in range(len(bd))];assert min(steps)>1e-8
 perimeter=sum(steps);arc=[0.]
 for st in steps[:-1]:arc.append(arc[-1]+st)
 ry=max(abs(v.y-ec.y) for v in bd)*.94;rz=max(abs(v.z-ec.z) for v in bd)*.94
 start=atan2((bd[0].z-ec.z)/rz,(bd[0].y-ec.y)/ry);
 # Arc-length reparameterization of the ellipse itself avoids uneven angular sampling.
 M=2048;angles=[start+2*pi*k/M for k in range(M+1)];ep=[Vector((0,ry*cos(t),rz*sin(t))) for t in angles];ea=[0.]
 for k in range(M):ea.append(ea[-1]+(ep[k+1]-ep[k]).length)
 import bisect
 polar=[];az=[];inner=[];clearance_radius=max((v-ec).length for v in mapped)+.004
 for a0 in arc:
  target=ea[-1]*a0/perimeter;j=bisect.bisect_left(ea,target);j=max(1,min(j,M));t=angles[j-1]+(angles[j]-angles[j-1])*(target-ea[j-1])/max(1e-9,ea[j]-ea[j-1]);yy=ec.y+ry*cos(t);zz=ec.z+rz*sin(t)
  hit,normal,face,d=tree.ray_cast(Vector((1.,yy,zz)),Vector((-1,0,0)),2.);assert hit is not None
  direction=(hit-ec).normalized();theta=math.acos(max(-1.,min(1.,direction.x)));phi=atan2(direction.z,direction.y);polar.append(theta);az.append(phi);inner.append(ec+direction*clearance_radius)
 newrings=[];prev=ring;N=len(ring)
 # Source outer ring to exact globe-following rim. This is the only visible added material.
 # Internal rings continue from rim to the rear pole; each point lies outside actual globe.
 for stage in range(17):
  cur=[]
  for k in range(N):
   if stage==0:p=inner[k]
   else:
    theta=polar[k]+(math.pi-.12-polar[k])*stage/16.;phi=az[k];d=Vector((math.cos(theta),math.sin(theta)*math.cos(phi),math.sin(theta)*math.sin(phi)));p=ec+d*clearance_radius
   cur.append(len(bodyP));bodyP.append(p)
  for k in range(N):
   l=(k+1)%N;face=(prev[k],prev[l],cur[l],cur[k]);bodyF.append(face);newfaces.append(face)
  newrings.append(cur);prev=cur
 d=Vector((-1,0,0));pole=len(bodyP);bodyP.append(ec+d*clearance_radius)
 for k in range(N):
  l=(k+1)%N;face=(prev[k],prev[l],pole);bodyF.append(face);newfaces.append(face)
 fits.append({'eye':i,'component':n,'recess':recess,'scale':scale,'visible_boundary_vertices':N,'collar_rings':17,'ordered_arc_length_parameterization':True,'conservative_globe_clearance_radius':clearance_radius,'actual_globe_source_component_vertices':len(mapped),'actual_globe_source_component_faces':len(cf)})
 print('socket shell built',i,len(bodyP),len(bodyF),flush=True)
# Test actual intersections between each closed globe and complete head shell.
fulltree=BVHTree.FromPolygons(bodyP,bodyF);newtree=BVHTree.FromPolygons(bodyP,newfaces);intersections=[]
for i,(v,f) in enumerate(eye_parts):
 t=BVHTree.FromPolygons(v,f);intersections.append(len(fulltree.overlap(t)))
# Test new socket surface against retained head outside shared canonical boundary.
collar_pairs=[]
for a,b in bodytree.overlap(newtree):
 if not set(bodyf[a]).intersection(newfaces[b]):collar_pairs.append((a,b))
self_pairs=[]
for a,b in newtree.overlap(newtree):
 if a<b and not set(newfaces[a]).intersection(newfaces[b]):self_pairs.append((a,b))
report={'status':'HOLD_EYE_SOCKET_GEOMETRY_REVIEW','fits':fits,'globe_complete_head_intersections':intersections,'collar_vs_retained_head_nonadjacent_pairs':len(collar_pairs),'collar_self_nonadjacent_pairs':len(self_pairs),'source_boundary_vertices_exact':True,'hidden_socket_support_authored_not_source_observed':True,'visual_approval':False,'game_registration':False};print('SOCKET_GATES',report,flush=True);pathlib.Path('eye-ordered-socket-receipt.json').write_text(json.dumps(report,indent=2));assert max(intersections)==0 and len(collar_pairs)==0 and len(self_pairs)==0,'socket shell collision gate failed'
# Genuine closed head surface; no fake eyeball overlay. Validate edge topology; unrelated original
# single bowtie vertex remains review-only until separate repair, not changed by this scoped pass.
bpy.ops.wm.read_factory_settings(use_empty=True)
def add(name,v,f):
 m=bpy.data.meshes.new(name);m.from_pydata(v,[],f);m.update();o=bpy.data.objects.new(name,m);bpy.context.scene.collection.objects.link(o);bm=bmesh.new();bm.from_mesh(m);d={'vertices':len(bm.verts),'faces':len(bm.faces),'boundary_edges':sum(e.is_boundary for e in bm.edges),'nonmanifold_edges':sum(not e.is_manifold for e in bm.edges),'nonmanifold_vertices':sum(not v.is_manifold for v in bm.verts),'zero_faces':sum(f.calc_area()<1e-14 for f in bm.faces)};bm.free();print(name,d,flush=True);assert d['boundary_edges']==0 and d['nonmanifold_edges']==0 and d['zero_faces']==0;return o,d
head,hs=add('Source head with closed modeled eye sockets',bodyP,bodyF);report['head_topology']=hs;eyes=[]
for i,(v,f) in enumerate(eye_parts):o,d=add('CC0 source eye '+str(i),v,f);assert d['nonmanifold_vertices']==0;eyes.append(o)
pathlib.Path('eye-ordered-socket-receipt.json').write_text(json.dumps(report,indent=2));bpy.ops.wm.save_as_mainfile(filepath=str(pathlib.Path('eye_ordered_socket_candidate.blend').resolve()))
