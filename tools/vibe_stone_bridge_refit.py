"""Source-specific Vibe stone bridge enhancement for Blender 4.3 authoring.

This is the validated CC0 bridge-stone.glb recipe, not a generic stone refitter.
It creates a new local candidate directory and never changes, registers or
publishes the input or any game asset. Candidate evidence is not game approval.

Usage:
  blender -b --factory-startup --python-exit-code 1 --python \
      tools/vibe_stone_bridge_refit.py -- --source path/to/bridge-stone.glb \
      --source-sha256 b8b311f525ad616fcdebb6463db8b0c7710af58eb45308b54c08bcb290a2315e \
      --profile near-pc --private-output /new/private/dir

Use --profile near-mobile for authored, one-segment chamfer geometry and
256px maps. No decimation, auto-registration or mandatory CI changes.
"""
import argparse
import hashlib
import json
import random
import sys
from pathlib import Path

import bpy
import numpy as np
from PIL import Image

EXPECTED_SHA256="b8b311f525ad616fcdebb6463db8b0c7710af58eb45308b54c08bcb290a2315e"
EXPECTED_GIT_BLOB_SHA1="e8a7bf1aeb5af605421920e2b7ae42ef1412b12a"


def sha256(path):
 return hashlib.sha256(path.read_bytes()).hexdigest()


def geometry_identity(obj):
 """Fingerprint original mesh geometry/topology, normals and all UV layers."""
 data=obj.data
 payload={
  "positions":[tuple(obj.matrix_world@v.co) for v in data.vertices],
  "faces":[(tuple(p.vertices),p.material_index) for p in data.polygons],
  "normals":[tuple(v.normal) for v in data.vertices],
  "uv_layers":[(layer.name,[tuple(item.uv) for item in layer.data]) for layer in data.uv_layers]
 }
 return {"sha256":hashlib.sha256(json.dumps(payload,separators=(",",":")).encode()).hexdigest(),
         "triangles":sum(len(p.vertices)-2 for p in data.polygons)}


def make_stone_textures(D):
 N=512; rng=np.random.default_rng(6072)
 def tile_noise(freq):
  a=rng.normal(size=(freq,freq))
  # periodic grid, bilinear interpolation with smoothstep using modular indexing
  y,x=np.mgrid[0:N,0:N];x=x*freq/N;y=y*freq/N
  xi=np.floor(x).astype(int);yi=np.floor(y).astype(int);fx=x-xi;fy=y-yi
  fx=fx*fx*(3-2*fx);fy=fy*fy*(3-2*fy)
  return (a[yi,xi]*(1-fx)+a[yi,(xi+1)%freq]*fx)*(1-fy)+(a[(yi+1)%freq,xi]*(1-fx)+a[(yi+1)%freq,(xi+1)%freq]*fx)*fy
 for i in range(4):
  coarse=tile_noise(7); mid=tile_noise(28); finer=tile_noise(112); grain=tile_noise(256)
  # Pits and varied sedimentary stone speckle, independent geometric height.
  h=.41*coarse+.28*mid+.16*finer+.07*grain
  pits=np.clip(-finer-1.35,0,2)*.13
  h-=pits
  color=np.array([(112,108,95),(124,118,104),(100,101,91),(128,123,111)][i],dtype=float)
  factor=1+.115*coarse+.055*mid+.025*grain
  rgb=np.uint8(np.clip(color[None,None,:]*factor[...,None]-pits[...,None]*46,0,255))
  rough=np.uint8(np.clip(.84+.06*mid+.035*finer,.62,.96)*255)
  gx=(np.roll(h,-1,axis=1)-np.roll(h,1,axis=1))*2.8;gy=(np.roll(h,-1,axis=0)-np.roll(h,1,axis=0))*2.8
  normal=np.stack([-gx,gy,np.ones_like(gx)],axis=-1);normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
  Image.fromarray(rgb).save(D/f'stone_{i}_base.png')
  Image.fromarray(np.uint8(np.clip((normal*.5+.5)*255,0,255))).save(D/f'stone_{i}_normal.png')
  Image.fromarray(np.repeat(rough[...,None],3,axis=-1)).save(D/f'stone_{i}_rough.png')

def main():
 parser=argparse.ArgumentParser(description=__doc__)
 parser.add_argument("--source",type=Path,required=True)
 parser.add_argument("--source-sha256",required=True)
 parser.add_argument("--profile",choices=("near-pc","near-mobile"),required=True)
 parser.add_argument("--private-output",type=Path,required=True)
 args=parser.parse_args(sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else [])
 SRC=args.source.resolve()
 if not SRC.is_file() or args.source_sha256.lower()!=EXPECTED_SHA256 or sha256(SRC)!=EXPECTED_SHA256:
  raise SystemExit("UNSUPPORTED_OR_INCORRECT_SOURCE_HASH")
 if args.private_output.exists() or args.private_output.is_symlink():
  raise SystemExit("PRIVATE_OUTPUT_MUST_BE_NEW")
 D=args.private_output.resolve()
 D.mkdir(parents=True,exist_ok=False)
 profile=args.profile
 make_stone_textures(D)
 r=random.Random(2175)
 bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(SRC))
 core=next(o for o in bpy.context.scene.objects if o.type=='MESH')
 source_vertices=[tuple(core.matrix_world@v.co) for v in core.data.vertices]
 source_geometry=geometry_identity(core)
 if source_geometry["triangles"]!=252 or len(core.data.materials)!=2:
  raise SystemExit("UNEXPECTED_SOURCE_STRUCTURE")
 source_tris=sum(len(p.vertices)-2 for p in core.data.polygons)
 def constmat(name,col,rough=.86):
  m=bpy.data.materials.new(name);m.use_nodes=True;bs=m.node_tree.nodes.get('Principled BSDF');bs.inputs['Base Color'].default_value=(*col,1);bs.inputs['Roughness'].default_value=rough;bs.inputs['Metallic'].default_value=0
  return m
 mortar=constmat('Weathered mortar joints',(.105,.096,.078)); dark_mortar=constmat('Damp recessed foundation',(.068,.071,.058))
 for i in range(len(core.data.materials)):
  core.data.materials[i]=mortar if i==0 else dark_mortar
 mats=[]
 for i in range(4):
  m=bpy.data.materials.new(f'Weathered limestone {i}');m.use_nodes=True;n=m.node_tree.nodes;links=m.node_tree.links;bs=n.get('Principled BSDF');bs.inputs['Metallic'].default_value=0
  for k,socket in [('base','Base Color'),('normal','Normal'),('rough','Roughness')]:
   t=n.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(D/f'stone_{i}_{k}.png'));t.image.pack()
   if k!='base':t.image.colorspace_settings.name='Non-Color'
   if k=='normal':
    nm=n.new('ShaderNodeNormalMap');nm.inputs['Strength'].default_value=.40;links.new(t.outputs['Color'],nm.inputs['Color']);links.new(nm.outputs['Normal'],bs.inputs['Normal'])
   else:links.new(t.outputs['Color'],bs.inputs[socket])
  mats.append(m)
 # Preserve original mesh and its authored UV, but give exposed caps/risers actual stone maps.
 # The cladding joints retain physical recessed shadow rather than an untextured black strip.
 core.data.materials[0]=mats[0]
 core.data.materials[1]=mats[2]
 parts=[]
 def block(name,x,y,z,dx,dy,dz,bevel=.002):
  if min(dx,dy,dz)<.0005:return
  bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,z));o=bpy.context.object;o.name=name
  o.scale=(dx,dy,dz);bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
  # subtle, bounded bevel irregularities through per-block bevel width, retained whole cuboid.
  mod=o.modifiers.new('Hand-tooled edge','BEVEL');mod.width=min(bevel*(.75+r.random()*.5),min(dx,dy,dz)*.28);mod.segments=2 if profile=="near-pc" else 1
  mod.affect='EDGES';bpy.ops.object.modifier_apply(modifier=mod.name)
  # Flat large planes with weighted normals; UV cube mapping from authored world-scale dimensions.
  uv=o.data.uv_layers.active.data; shiftx=r.random();shifty=r.random()
  for p in o.data.polygons:
   axis=max(range(3),key=lambda k:abs(p.normal[k]));uvaxes=[k for k in range(3) if k!=axis]
   for li in p.loop_indices:
    pos=o.data.vertices[o.data.loops[li].vertex_index].co
    uv[li].uv=(pos[uvaxes[0]]*13+shiftx,pos[uvaxes[1]]*13+shifty)
  o.data.materials.append(mats[r.choices(range(4),[5,3,2,2])[0]])
  for p in o.data.polygons:p.use_smooth=True
  normal=o.modifiers.new('Weighted normals','WEIGHTED_NORMAL');normal.keep_sharp=True;bpy.ops.object.modifier_apply(modifier=normal.name)
  parts.append(o)
 def intervals(lo,hi,step,gap=.003,stagger=False):
  pts=[lo];a=lo+(step*.5 if stagger else step)
  while a<hi-.025:pts.append(a);a+=step*(.88+.24*r.random())
  pts.append(hi)
  return [(a+gap/2,b-gap/2) for a,b in zip(pts,pts[1:])]
 # Deck: fitted limestone flagstones preserving existing footprint and bridge path.
 for j,(yl,yh) in enumerate(intervals(-.4,.4,.123,gap=.0035)):
  for xl,xh in intervals(-.42,.42,.15,gap=.0035,stagger=bool(j%2)):
   block('Deck flagstone',(xl+xh)/2,(yl+yh)/2,.1545+(r.random()-.5)*.0012,xh-xl,yh-yl,.009,bevel=.002)
 # Approaches: existing lower step strips.
 for sign in (-1,1):
  for yl,yh in intervals(-.4,.4,.17,gap=.004):
   block('Approach step',sign*.471,(yl+yh)/2,.054,.096,yh-yl,.008,.0019)
 # Outer and inner parapet coursing and flat coping, exact rail location.
 for sign in (-1,1):
  for i,(zl,zh) in enumerate([(.10,.15),(.15,.20),(.20,.25)]):
   for xl,xh in intervals(-.4,.4,.135,gap=.003,stagger=bool(i%2)):
    block('Parapet exterior',(xl+xh)/2,sign*.5035,(zl+zh)/2,xh-xl,.009,zh-zl-.003,.0018)
    if zl>=.15:
     block('Parapet inner',(xl+xh)/2,sign*.397,(zl+zh)/2,xh-xl,.008,zh-zl-.003,.0017)
  for xl,xh in intervals(-.4,.4,.16,gap=.003):
   block('Parapet coping',(xl+xh)/2,sign*.45,.2535,xh-xl,.104,.008,.0017)
  # exposed lower side foundation masonry
  for i,(zl,zh) in enumerate([(-.05,.0),(.0,.05),(.05,.1)]):
   for xl,xh in intervals(-.4,.4,.16,gap=.003,stagger=bool(i%2)):
    block('Foundation ashlar',(xl+xh)/2,sign*.4535,(zl+zh)/2,xh-xl,.009,zh-zl-.003,.0016)
 # Each four corner pillars: narrow cladding on all exposed faces with capstone weathered layer.
 for sx in (-1,1):
  for sy in (-1,1):
   for i,(zl,zh) in enumerate([(-.05,.015),(.015,.08),(.08,.145),(.145,.21),(.21,.27),(.27,.3)]):
    z=(zl+zh)/2
    block('Quoin outer X',sx*.503,sy*.45,z,.008,.094,zh-zl-.0028,.0014)
    block('Quoin outer Y',sx*.45,sy*.503,z,.094,.008,zh-zl-.0028,.0014)
    if zl>=.15:
     block('Quoin inner X',sx*.397,sy*.45,z,.008,.094,zh-zl-.0028,.0014)
     block('Quoin inner Y',sx*.45,sy*.397,z,.094,.008,zh-zl-.0028,.0014)
   block('Quoin cap',sx*.45,sy*.45,.3535,.106,.106,.008,.0019)
 # Join by material, preserving original core as independent mesh.
 groups=[[o for o in parts if o.data.materials[0]==mat] for mat in mats]
 for i,obs in enumerate(groups):
  if not obs:continue
  bpy.ops.object.select_all(action='DESELECT')
  for o in obs:o.select_set(True)
  bpy.context.view_layer.objects.active=obs[0];bpy.ops.object.join();bpy.context.object.name=f'Stone_cladding_{i}'
 meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
 verts=[o.matrix_world@v.co for o in meshes for v in o.data.vertices];bounds=[[min(q[i] for q in verts),max(q[i] for q in verts)] for i in range(3)]
 assert [tuple(core.matrix_world@v.co) for v in core.data.vertices]==source_vertices
 tris=sum(sum(len(p.vertices)-2 for p in o.data.polygons) for o in meshes)
 if geometry_identity(core)!=source_geometry:
  raise SystemExit("SOURCE_CORE_GEOMETRY_CHANGED")
 if core.data.uv_layers.active is None:
  raise SystemExit("SOURCE_UV_MISSING")
 if profile=="near-mobile":
  for im in bpy.data.images:
   if im.name.startswith("stone_") and im.size[0]==512:
    im.scale(256,256);im.pack()
 expected_triangles=24660 if profile=="near-pc" else 10196
 if tris!=expected_triangles or len(meshes)!=5:
  raise SystemExit("UNEXPECTED_PROFILE_STRUCTURE")
 if any(abs(bounds[i][j]-expected)>1e-5 for i,pair in enumerate(((-.52,.52),(-.52,.52),(-.05,.3575))) for j,expected in enumerate(pair)):
  raise SystemExit("UNEXPECTED_PROFILE_ENVELOPE")
 bpy.ops.wm.save_as_mainfile(filepath=str(D/"candidate.blend"))
 bpy.ops.export_scene.gltf(filepath=str(D/"candidate.glb"),export_format="GLB",export_materials="EXPORT",export_animations=False)
 if sha256(SRC)!=EXPECTED_SHA256:
  raise SystemExit("SOURCE_CHANGED_DURING_REFIT")
 report={
  "stage":"PRIVATE_SOURCE_STONE_BRIDGE_REFIT",
  "recipe":"stone-bridge-source-specific-near-v1",
  "recipeSha256":sha256(Path(__file__).resolve()),
  "sourceSha256":sha256(SRC),
  "sourceGitBlobSha1":EXPECTED_GIT_BLOB_SHA1,
  "sourceLicense":"CC0-1.0",
  "sourceLicenseEvidence":"Mare Essentia source manifest (exact bridge-stone GLB)",
  "sourceFile":SRC.name,
  "sourceTriangles":source_tris,
  "sourceGeometrySha256":source_geometry["sha256"],
  "sourceCoreGeometryAndUvPreserved":True,
  "profile":profile,
  "blenderVersion":bpy.app.version_string,
  "bevelSegments":2 if profile=="near-pc" else 1,
  "textureResolution":512 if profile=="near-pc" else 256,
  "candidateTriangles":tris,
  "meshCount":len(meshes),
  "bounds":bounds,
  "materialRecipe":"4x limestone base-color, tangent-space normal and roughness; metallic=0",
  "candidateGlbSha256":sha256(D/"candidate.glb"),
  "candidateGlbBytes":(D/"candidate.glb").stat().st_size,
  "candidateBlendSha256":sha256(D/"candidate.blend"),
  "sourceBytesPreserved":True,
  "previewVerified":False,
  "actualGamePlacementVerified":False,
  "nativeRuntimeVerified":False,
  "registrationApproved":False,
  "productionApproved":False,
  "status":"HOLD_PRIVATE_CANDIDATE_RUNTIME_AND_VISUAL_REVIEW_REQUIRED"
 }
 (D/"evidence.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
 print("STONE_REFIT",json.dumps(report,separators=(",",":")))

if __name__=="__main__":
 main()
