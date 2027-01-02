# SPDX-License-Identifier: GPL-2.0-or-later
"""Offline exact fictional shield clip contact assessment. No attack mechanics or production edits."""
import bpy, numpy as np, json, struct,sys,hashlib,pathlib,math
from mathutils import Matrix,Vector,Quaternion
from mathutils.bvhtree import BVHTree
inp,batch,out=map(pathlib.Path,sys.argv[sys.argv.index('--')+1:]);sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest();assert sha(inp)=='8b4b96a3e5ac685c8698703fd6e80a4933ea2f03886256aaf19eb89548a0ae5b' and sha(batch)=='570452f2a1099937cf997e3473fe459adfdbb4c3524fbbf84484f06e7d49be89'
def glb(p):
 r=p.read_bytes();l=struct.unpack_from('<I',r,12)[0];return json.loads(r[20:20+l]),r[28+l:]
def acc(j,b,k):
 a=j['accessors'][k];v=j['bufferViews'][a['bufferView']];c={'VEC4':4,'VEC3':3,'SCALAR':1,'MAT4':16}[a['type']];dt={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']];assert 'byteStride' not in v;return np.frombuffer(b,dt,count=a['count']*c,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
j,b=glb(inp);J,B=glb(batch);s=j['skins'][0];names={j['nodes'][i]['name']:i for i in s['joints']};parents={c:i for i,n in enumerate(j['nodes']) for c in n.get('children',[])}
def track(doc,bin,name):
 a=next(a for a in doc['animations'] if a['name']=='mare_shield_1_review');c=next(c for c in a['channels'] if doc['nodes'][c['target']['node']]['name']==name and c['target']['path']=='rotation');v=a['samplers'][c['sampler']];return acc(doc,bin,v['input']).ravel(),acc(doc,bin,v['output'])
times,L=track(j,b,'hand.L');T,R=track(j,b,'hand.R');assert len(times)==79 and np.array_equal(T,times)
for name,x in [('hand.L',L),('hand.R',R)]:
 t,q=track(J,B,name);assert np.array_equal(t,times) and np.array_equal(q,x)
q4=lambda x:Quaternion((float(x[3]),float(x[0]),float(x[1]),float(x[2])))
def local(i,q=None):
 n=j['nodes'][i];assert 'matrix' not in n and np.max(np.abs(np.array(n.get('scale',[1,1,1]))-1))<1e-6;return Matrix.Translation(Vector(n.get('translation',[0,0,0])))@(q if q is not None else q4(n.get('rotation',[0,0,0,1]))).to_matrix().to_4x4()
def world(i):return world(parents[i])@local(i) if i in parents else local(i)
ib=acc(j,b,s['inverseBindMatrices']);ib=[Matrix(a.reshape(4,4).T.tolist()) for a in ib]
def geometry(mi,expected):
 p=j['meshes'][mi]['primitives'][0];a=p['attributes'];v=acc(j,b,a['POSITION']);f=acc(j,b,p['indices']).reshape(-1,3);w=acc(j,b,a['WEIGHTS_0']);k=acc(j,b,a['JOINTS_0']);idx=s['joints'].index(names[expected]);assert np.all(w.max(1)==1) and np.unique(k[w>0]).tolist()==[idx];return v,f,idx
hL,fL,hi=geometry(4,'hand.L');gL,gfL,gi=geometry(20,'forearm.L');hR,fR,hri=geometry(5,'hand.R');gR,gfR,gri=geometry(21,'hand.R');assert hri==gri and hi!=gi
# Forearm bind frame fixes forearm and shield; left hand articulated only at wrist. Rigid transforms preserve distances across body animations.
def vertices(v,M):return [tuple(M@Vector(x)) for x in v]
def metrics(v,f,g,gf):
 h=BVHTree.FromPolygons(v,f,all_triangles=True);a=BVHTree.FromPolygons(g,gf,all_triangles=True);pairs=h.overlap(a);ds=np.array([a.find_nearest(x)[3] for x in v]);return {'pairs':len(pairs),'hand_faces':len(set(x for x,y in pairs)),'near2mm':int((ds<=.002).sum()),'near5mm':int((ds<=.005).sum()),'mean_nearest_mm':float(ds.mean()*1000),'min_nearest_mm':float(ds.min()*1000)}
pg=world(names['forearm.L']);pgR=world(names['forearm.R']);g=vertices(gL,world(names['forearm.L'])@ib[gi]);rest=q4(j['nodes'][names['hand.L']]['rotation']);
def measure(q):return metrics(vertices(hL,pg@local(names['hand.L'],q)@ib[hi]),fL,g,gfL)
base=measure(rest);data=[]
for t,x in zip(times,L):
 q=q4(x);a=q.rotation_difference(rest).angle;a=min(a,2*math.pi-a);corr=min(1,math.radians(10)/max(a,1e-8));c=q.slerp(rest,corr);data.append({'t':float(t),'left_rest_delta_deg':math.degrees(a),'before':measure(q),'trial_max10deg_toward_exact_rest_not_exported':measure(c)})
# Right hand and grip same exact skin joint: same rigid delta, no relative seating change under wrist movement.
rrest=q4(j['nodes'][names['hand.R']]['rotation']);right_rest=world(names['hand.R'])@ib[hri];rr=metrics(vertices(hR,right_rest),fR,vertices(gR,right_rest),gfR);right=[]
for i in range(len(times)):
 m=pgR@local(names['hand.R'],q4(R[i]))@ib[hri];right.append(metrics(vertices(hR,m),fR,vertices(gR,m),gfR))
summary={}
for mode in ['before','trial_max10deg_toward_exact_rest_not_exported']:
 vals=[x[mode] for x in data];summary[mode]={'frames':len(vals),'no_near2mm':sum(r['near2mm']==0 for r in vals),'no_near5mm':sum(r['near5mm']==0 for r in vals),'near2mm_min_median_max':[int(min(r['near2mm'] for r in vals)),float(np.median([r['near2mm'] for r in vals])),int(max(r['near2mm'] for r in vals))],'collision_frames':sum(r['pairs']>0 for r in vals),'max_pairs':max(r['pairs'] for r in vals),'nearest_mm_min_median_max':[min(r['min_nearest_mm'] for r in vals),float(np.median([r['min_nearest_mm'] for r in vals])),max(r['min_nearest_mm'] for r in vals)]}
report={'status':'HOLD_UNAPPROVED_HAND_CONTACT','source_clip':'shield_1','exact_clip_sha':sha(inp),'batch_sha':sha(batch),'batch_wrist_tracks_exact':True,'left_hand_joint':7,'left_shield_grip_joint':6,'right_hand_and_grip_joint':10,'rest_left':base,'rest_right':rr,'left_frames':data,'left_summary':summary,'right_frames':right,'right_pairs_range':[min(x['pairs'] for x in right),max(x['pairs'] for x in right)],'right_near2mm_range':[min(x['near2mm'] for x in right),max(x['near2mm'] for x in right)],'candidate_exported':False,'native_pending':True,'body_clip_or_source_changed':False,'game_registration':False,'blender_version':bpy.app.version_string};out.write_text(json.dumps(report,indent=2));print(json.dumps({k:v for k,v in report.items() if k not in ['left_frames','right_frames']},indent=2))
