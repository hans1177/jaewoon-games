import bpy,json,math
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
P=Path(__file__).parent
def point(o,p):o.rotation_euler=(Vector(p)-o.location).to_track_quat('-Z','Y').to_euler()
def find(prefix):
 return next(o for o in bpy.context.scene.objects if o.type=='MESH' and o.name.startswith(prefix))
def mesh(o):
 dg=bpy.context.evaluated_depsgraph_get();ev=o.evaluated_get(dg);me=ev.to_mesh();me.calc_loop_triangles()
 v=[tuple(ev.matrix_world@i.co) for i in me.vertices];f=[tuple(t.vertices) for t in me.loop_triangles];ev.to_mesh_clear();return v,f
def tree(v,f):return BVHTree.FromPolygons(v,f,all_triangles=True)
result={}
for lab,path in [('old',P.parent/'triwar-retarget-review/shield.glb'),('new',P/'shield_hands_v11_assessment.glb')]:
 bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
 for x in list(bpy.data.actions):bpy.data.actions.remove(x)
 bpy.ops.import_scene.gltf(filepath=str(path))
 scene=bpy.context.scene;rig=next(o for o in scene.objects if o.type=='ARMATURE')
 ad=rig.animation_data
 for t in ad.nla_tracks:t.mute=True
 hands={s:find('CC0 fitted hand.'+s) for s in 'LR'};grips={'L':find('Real rear leather shield grip'),'R':find('Real wrapped sword grip')}
 data={}
 for name,phase in [('idle',0),('walk',.25),('attack',.35),('attack',.60),('hit',.25)]:
  action=next(x for x in bpy.data.actions if x.name.lower().startswith(name));ad.action=action;fr=action.frame_range[0]+(action.frame_range[1]-action.frame_range[0])*phase;scene.frame_set(int(fr),subframe=fr-int(fr));bpy.context.view_layer.update()
  info={}
  for s in 'LR':
   hv,hf=mesh(hands[s]);gv,gf=mesh(grips[s]);h=tree(hv,hf);g=tree(gv,gf);pairs=h.overlap(g)
   ds=[g.find_nearest(v)[3] for v in hv]
   # self intersection proxy exclude identical/shared source vertex; UV-seam
   # duplicates may remain, distinguish conservative pairs.
   selfpairs=[(i,j) for i,j in h.overlap(h) if i<j and not(set(hf[i])&set(hf[j]))]
   info[s]={'grip_surface_pairs':len(pairs),'hand_faces_in_contact':len(set(x for x,y in pairs)),'vertex_near_handle_2mm':sum(d<=.002 for d in ds),'vertex_near_handle_5mm':sum(d<=.005 for d in ds),'self_disjoint_pairs_proxy':len(selfpairs)}
  data[name+str(phase)]=info
  print(lab,name,phase,info,flush=True)
 result[lab]=data
 ad.action=next(x for x in bpy.data.actions if x.name.lower().startswith('idle'));scene.frame_set(0);bpy.context.view_layer.update()
 bpy.ops.object.camera_add(location=(2.3,-5.7,2.2));cam=bpy.context.object;point(cam,(0,0,.88));cam.data.type='ORTHO';cam.data.ortho_scale=2.30;scene.camera=cam
 for loc,pow,size in [((2,-4,4),240,4),((-3,-1,2),180,3),((1,3,3),250,3)]:
  bpy.ops.object.light_add(type='AREA',location=loc);obj=bpy.context.object;obj.data.energy=pow;obj.data.shape='DISK';obj.data.size=size;point(obj,(0,0,.9))
 scene.world.use_nodes=True;scene.world.node_tree.nodes['Background'].inputs[0].default_value=(.28,.28,.28,1);scene.world.node_tree.nodes['Background'].inputs[1].default_value=.6;scene.view_settings.view_transform='Standard'
 scene.render.engine='CYCLES';scene.cycles.device='CPU';scene.cycles.samples=32;scene.cycles.use_denoising=False;scene.render.resolution_percentage=100
 scene.render.resolution_x=720;scene.render.resolution_y=860;scene.render.filepath=str(P/(lab+'_full.png'));bpy.ops.render.render(write_still=True)
 # actual hand + existing attached grip, no hidden prop deletion. Shield rear angle
 # reveals hand without destroying shield placement.
 scene.render.resolution_x=600;scene.render.resolution_y=600
 for s,loc,tgt in [('R',(-1.95,-4.5,1.55),(-.60,-.02,.855)),('L',(2.0,3.8,1.25),(.60,-.02,.855))]:
  cam.location=loc;point(cam,tgt);cam.data.ortho_scale=.31;scene.render.filepath=str(P/(lab+'_hand_'+s+'.png'));bpy.ops.render.render(write_still=True)
(P/'contact_receipt.json').write_text(json.dumps(result,indent=2));print('HAND_VISUAL_PROOF_COMPLETE',flush=True)
