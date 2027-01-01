import bpy,sys,pathlib,numpy as np,json
from mathutils.bvhtree import BVHTree
from mathutils import Vector
src,tag=sys.argv[sys.argv.index('--')+1:];bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(pathlib.Path(src).resolve()));s=bpy.context.scene;rig=next(o for o in s.objects if o.type=='ARMATURE');print('MESH_NAMES',[o.name for o in s.objects if o.type=='MESH'],flush=True)
for o in s.objects:
 if o.animation_data:
  o.animation_data.action=None
  for t in o.animation_data.nla_tracks:t.mute=True
 if o.type=='ARMATURE':
  for b in o.pose.bones:b.matrix_basis.identity()
plate=next(o for o in s.objects if o.type=='MESH' and o.name.startswith('Convex heraldic shield'));grip=next(o for o in s.objects if o.type=='MESH' and o.name.startswith('Real rear leather shield grip'));hand=next(o for o in s.objects if o.type=='MESH' and ('neutral finger review.L' in o.name or 'Mare original hand L' in o.name));body=[o for o in s.objects if o.type=='MESH' and o!=plate and o!=grip and o!=hand and any(x in o.name for x in ['Chest armored','CC0 fitted spine','Sleeved upper arm','Bracer L','Layered shoulder','Waist and tabard'])];print('OBJECTS',plate.name,grip.name,hand.name,[o.name for o in body],flush=True)
def evaluated(o,dg):
 ob=o.evaluated_get(dg);m=ob.to_mesh();m.calc_loop_triangles();v=[ob.matrix_world@x.co for x in m.vertices];f=[tuple(x.vertices) for x in m.loop_triangles];t=BVHTree.FromPolygons(v,f,all_triangles=True);ob.to_mesh_clear();return t,v
res=[]
for clip in ['mare_shield_2_both_grip_grounded_review']:
 act=next(a for a in bpy.data.actions if a.name==clip or a.name.startswith(clip+'_'));rig.animation_data.action=act;f0,f1=act.frame_range
 for phase in [i/16 for i in range(17)]:
  frame=f0+(f1-f0)*phase;s.frame_set(int(frame),subframe=frame-int(frame));bpy.context.view_layer.update();dg=bpy.context.evaluated_depsgraph_get();p,pv=evaluated(plate,dg);g,gv=evaluated(grip,dg);h,hv=evaluated(hand,dg);d=np.array([h.find_nearest(x)[3] for x in gv]);bd={}
  for o in body:
   t,v=evaluated(o,dg);pairs=p.overlap(t);bd[o.name]=len(pairs)
  row={'clip':clip,'phase':phase,'plate_body_triangle_overlap_pairs':bd,'plate_body_pairs_total':sum(bd.values()),'plate_hand_pairs':len(p.overlap(h)),'grip_hand_overlap_pairs':len(g.overlap(h)),'grip_hand_min_mm':float(d.min()*1000),'grip_hand_median_mm':float(np.median(d)*1000),'grip_vertices_within_2mm':int((d<=.002).sum())};res.append(row);print(row,flush=True)
pathlib.Path(tag+'-contact.json').write_text(json.dumps(res,indent=2))
