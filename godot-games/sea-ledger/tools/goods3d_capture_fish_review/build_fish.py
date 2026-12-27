"""Original physical trade-fish mesh. Blender source art derived texture; exact bilateral geometry."""
import bpy,math,json,pathlib,numpy as np,bmesh
from mathutils import Vector
from mathutils.geometry import tessellate_polygon
P=pathlib.Path(__file__).resolve().parent;spec=json.loads((P/'fish_profiles.json').read_text())
def mat(name,col=(.5,.5,.5,1),rough=.42,tex=None,metal=0):
 m=bpy.data.materials.new(name);m.use_nodes=True;bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=col;bs.inputs['Roughness'].default_value=rough;bs.inputs['Metallic'].default_value=metal
 if tex:
  t=m.node_tree.nodes.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(P/tex),check_existing=True);t.image.pack();m.node_tree.links.new(t.outputs['Color'],bs.inputs['Base Color']);t.extension='EXTEND'
 return m
def make_mesh(name,vs,faces,material,uvs=None,faceuvs=None,smooth=True):
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(vs,[],faces);mesh.update();obj=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(obj);mesh.materials.append(material)
 if uvs is not None or faceuvs is not None:
  uv=mesh.uv_layers.new(name='UVMap')
  for i,poly in enumerate(mesh.polygons):
   for j,li in enumerate(poly.loop_indices):uv.data[li].uv=faceuvs[i][j] if faceuvs else uvs[mesh.loops[li].vertex_index]
 # consistent outward normals; body closed, individual fins closed, overlap at roots intentional
 bm=bmesh.new();bm.from_mesh(mesh);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(mesh);bm.free()
 for poly in mesh.polygons:poly.use_smooth=smooth
 return obj
def body_at(px,py):
 top=np.interp(px,pr[:,0],pr[:,1]);bot=np.interp(px,pr[:,0],pr[:,2]);rd=np.interp(px,pr[:,0],pr[:,3]);m=(top+bot)*.5
 q=np.clip((m-py)/max((bot-top)*.5,1e-5),-.99,.99);return float(rd*np.sqrt(max(.0,1-q*q)))
def pos(px,py,d=0):return (float(d),(float(px)-origin)*scale,(center-float(py))*scale)
def ellipse(name,location,scale_xyz,mt):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=22,ring_count=12,radius=1,location=location);o=bpy.context.object;o.name=name;o.scale=scale_xyz;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.data.materials.append(mt)
 for f in o.data.polygons:f.use_smooth=True
 return o
def curve_tube(name,pts,rad,mt):
 # make explicit tube (closed caps) rather than render-only curve
 V=[];F=[];n=8
 for j,p in enumerate(pts):
  p=np.asarray(p);a=np.asarray(pts[min(len(pts)-1,j+1)])-np.asarray(pts[max(0,j-1)]);a=a/max(np.linalg.norm(a),1e-8);u=np.cross(a,np.array([1.,0,0]));u=u/max(np.linalg.norm(u),1e-8);v=np.cross(a,u)
  for k in range(n):
   t=k*2*math.pi/n;V.append(p+rad*(math.cos(t)*u+math.sin(t)*v))
 for j in range(len(pts)-1):
  for k in range(n):
   a=j*n+k;b=j*n+(k+1)%n;F.append([a,b,b+n,a+n])
 F.append(list(range(n-1,-1,-1)));F.append(list(range((len(pts)-1)*n,len(pts)*n)))
 make_mesh(name,V,F,mt,smooth=True)
for id,s in spec.items():
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 for m in list(bpy.data.materials):
  if m.users==0:bpy.data.materials.remove(m)
 pr=np.array(s['profile_dense']);scale=s['length_scale'];origin=(s['crop'][0]+s['crop'][2])/2;center=700 if id=='capture_mahi' else 740
 bodymat=mat('Natural skin from original artwork',rough=.43,tex=id+'_body.png')
 finmat=mat('Opaque membrane and real fin rays from source artwork',rough=.53,tex=id+'_fins.png')
 iris=mat('Natural iris',(.23,.13,.025,1) if id=='capture_mahi' else (.075,.056,.032,1),.31)
 pupil=mat('Eye lens',(.006,.009,.010,1),.19)
 mouth=mat('Subtle closed mouth crease',(.055,.033,.020,1),.65)
 socket=mat('Eye surrounding dark skin',(.10,.075,.018,1) if id=='capture_mahi' else (.06,.075,.084,1),.46)
 rings=40;vs=[];faces=[];faceuv=[];xmin,xmax=pr[0,0],pr[-1,0]
 for j,(px,top,bot,rd) in enumerate(pr):
  mid=(top+bot)*.5;rh=(bot-top)*.5
  for k in range(rings):
   th=2*math.pi*k/rings;vs.append(pos(px,mid-rh*math.sin(th),rd*math.cos(th)))
 for j in range(len(pr)-1):
  u0=(pr[j,0]-xmin)/(xmax-xmin);u1=(pr[j+1,0]-xmin)/(xmax-xmin)
  for k in range(rings):
   a=j*rings+k;b=j*rings+(k+1)%rings
   faces.append([a,b,b+rings,a+rings]);faceuv.append([(u0,k/rings),(u0,(k+1)/rings),(u1,(k+1)/rings),(u1,k/rings)])
 for j,rev in [(0,True),(len(pr)-1,False)]:
  px,top,bot,rd=pr[j];q=len(vs);vs.append(pos(px,(top+bot)*.5));u=0 if rev else 1
  for k in range(rings):
   a=j*rings+k;b=j*rings+(k+1)%rings;faces.append([q,b,a] if rev else [q,a,b])
   uc=.006 if rev else .994
   def uv_cap(t):return (uc+.004*math.cos(2*math.pi*t/rings),.5+.004*math.sin(2*math.pi*t/rings))
   faceuv.append([(uc,.5),uv_cap(k+1),uv_cap(k)] if rev else [(uc,.5),uv_cap(k),uv_cap(k+1)])
 make_mesh('closed tapered anatomical body',vs,faces,bodymat,faceuvs=faceuv)
 # Actual source-traced solid fins, two-sided membrane volume with lateral paired fin roots.
 crop=s['crop']
 for f in s['fins']:
  pts=np.asarray(f['points'],float)
  # closed polygon in side-profile coordinates, concave tail is preserved by ear tessellation.
  n=len(pts);points=[Vector((float(x),float(y),0.)) for x,y in pts]
  tri=tessellate_polygon([points]);idx={tuple(v):i for i,v in enumerate(points)}
  tris=[[int(a) if isinstance(a,int) else idx[tuple(a)] for a in q] for q in tri]
  assert len(tris)>=n-3
  for side in ([1,-1] if f['kind']=='pair' else [0]):
   verts=[];uv=[];root=f.get('root')
   for layer in [-1,1]:
    for x,y in pts:
     if side:
      rx,ry=root;dist=math.hypot(x-rx,y-ry);maxdist=max(math.hypot(a-rx,b-ry) for a,b in pts)
      t=min(1.,dist/maxdist);d=side*(body_at(rx,ry)-.003 + (0.10 if id=='capture_mahi' else .16)*t**.8);thick=.0025+.006*(1-t)
     else:
      # Back/anal and tail are thin but not paper: central slight camber, root thickness taper.
      ht=min(abs(y-np.interp(x,pr[:,0],pr[:,1])),abs(y-np.interp(x,pr[:,0],pr[:,2])))
      t=min(1.,ht/120.);d=.005*math.sin((x-crop[0])*.025)*t;thick=.0025+.009*(1-t)
     verts.append(pos(x,y,d+layer*thick))
     # Sample exact source art in traced fin region. Art-inferred reverse side.
     uv.append(((x-crop[0])/(crop[2]-crop[0]),1-(y-crop[1])/(crop[3]-crop[1])))
   fs=[list(reversed(t)) for t in tris]+[[x+n for x in t] for t in tris]
   fuv=[[uv[x] for x in q] for q in fs]
   for k in range(n):
    a=k;b=(k+1)%n;fs.append([a,b,b+n,a+n])
    A=np.asarray(uv[a]);B=np.asarray(uv[b]);d=B-A;perp=np.array([-d[1],d[0]])/max(np.linalg.norm(d),1e-10)*.0014
    fuv.append([tuple(A),tuple(B),tuple(B+perp),tuple(A+perp)])
   make_mesh(f['name']+(' port/starboard '+str(side) if side else ''),verts,fs,finmat,faceuvs=fuv,smooth=True)
 ex,ey,er=s['eye'];dx=body_at(ex,ey)
 for side in [-1,1]:
  ellipse('eye recessed surrounding tissue',pos(ex,ey,side*(dx-.008)),(.016,er*1.14,er*1.10),socket)
  ellipse('round iris',pos(ex,ey,side*(dx+.003)),(.016,er,er*.97),iris)
  ellipse('convex dark pupil',pos(ex,ey,side*(dx+.015)),(.012,er*.69,er*.69),pupil)
  # Restrained mouth crease follows real source side profile; no exposed interior or gore.
  if id=='capture_mahi':path=[(230,715),(248,714),(266,716),(287,721),(304,731)]
  else:path=[(480,740),(505,741),(530,745),(555,750),(575,752)]
  ps=[pos(x,y,side*(body_at(x,y)+.002)) for x,y in path]
  curve_tube('closed mouth crease',ps,.0028 if id=='capture_mahi' else .0023,mouth)
 objs=[o for o in bpy.context.scene.objects if o.type=='MESH']
 tris=0
 for o in objs:
  o.data.calc_loop_triangles();tris+=len(o.data.loop_triangles)
 assert tris<=12000
 bpy.ops.object.select_all(action='DESELECT')
 for o in objs:o.select_set(True)
 bpy.context.view_layer.objects.active=objs[0]
 # source file is packed, final game-ready GLB includes actual UVs and smooth normal arrays.
 bpy.ops.wm.save_as_mainfile(filepath=str(P/(id+'_candidate.blend')))
 bpy.ops.export_scene.gltf(filepath=str(P/(id+'_candidate.glb')),export_format='GLB',use_selection=True,export_normals=True,export_tangents=True,export_texcoords=True,export_materials='EXPORT',export_image_format='AUTO')
 print('EXPORTED',id,'triangles',tris,'mesh objects',len(objs))
