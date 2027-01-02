"""Compare actual emitted GLB to exact source sword baseline, independent source/rig/motion audit."""
from pathlib import Path
import sys,json,hashlib,numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from PIL import Image
import io
R=Path(__file__).resolve().parent;sys.path.insert(0,str(R/'references'))
from undead_maker import read_glb,access,sha_git
from royal_maker import SRC,Atlas
a,ab=read_glb((R/'input/sword.glb').read_bytes());b,bb=read_glb((R/'output/royal.glb').read_bytes())
assert sha_git((R/'input/sword.glb').read_bytes())==SRC['sword.glb'];assert a['nodes']==b['nodes']
assert a['skins'][0]['joints']==b['skins'][0]['joints'];assert np.array_equal(access(a,ab,a['skins'][0]['inverseBindMatrices']),access(b,bb,b['skins'][0]['inverseBindMatrices']))
am={x['name']:x for x in a['animations']};motions={}
for x in b['animations']:
 y=am[x['name']];assert x['channels']==y['channels'];assert len(x['samplers'])==len(y['samplers'])
 for s,t in zip(x['samplers'],y['samplers']):
  for k in ['input','output']:assert np.array_equal(access(b,bb,s[k]),access(a,ab,t[k])),(x['name'],k)
 motions[x['name']]={'channels_exact':len(x['channels']),'all_keys_and_times_exact':True}
qa=a['meshes'][0]['primitives'][0];qb=b['meshes'][0]['primitives'][0];P=access(a,ab,qa['attributes']['POSITION']);F=access(a,ab,qa['indices']).reshape(-1,3);J=access(a,ab,qa['attributes']['JOINTS_0']);W=access(a,ab,qa['attributes']['WEIGHTS_0']);p=access(b,bb,qb['attributes']['POSITION']);f=access(b,bb,qb['indices']).reshape(-1,3);j=access(b,bb,qb['attributes']['JOINTS_0']);w=access(b,bb,qb['attributes']['WEIGHTS_0'])
_,wd=np.unique((P*2e4).round(),axis=0,return_inverse=True);g=wd.ravel()[F];_,l=connected_components(coo_matrix((np.ones(len(g)*2),(np.r_[g[:,0],g[:,1]],np.r_[g[:,1],g[:,2]])),shape=(wd.max()+1,wd.max()+1)),False);lf=l[g[:,0]]
source_array=np.c_[P,J,W];target_array=np.c_[p,j,w];tset={tuple(x)for x in target_array};pres={}
for name,ids in [('sword',[0]),('left_hand',[45]),('right_hand',[1]),('boots',[3,4,43,44])]:
 ix=np.unique(F[np.isin(lf,ids)]);unique=np.unique(source_array[ix],axis=0);present=sum(tuple(x)in tset for x in unique);pres[name]={'source_unique_vertices':len(unique),'actual_exact_position_joints_weights_retained':present,'ratio':present/len(unique)}
# Actual one texture, chart assignment all triangle UVs local.
u=access(b,bb,qb['attributes']['TEXCOORD_0']);atlas=Atlas();labels=np.full(len(u),-1)
for i0,(k,(_, (x,y,ww,hh))) in enumerate(atlas.charts.items()):
 U=u*2048;labels[(U[:,0]>=x)&(U[:,0]<x+ww)&(U[:,1]>=y)&(U[:,1]<y+hh)]=i0
assert (labels>=0).all();mixed=int((labels[f].min(1)!=labels[f].max(1)).sum());assert mixed==0
z=b['bufferViews'][b['images'][0]['bufferView']];im=Image.open(io.BytesIO(bb[z['byteOffset']:z['byteOffset']+z['byteLength']]))
r={'candidate_sha256':hashlib.sha256((R/'output/royal.glb').read_bytes()).hexdigest(),'actual_rig_nodes_inverse_binds_exact':True,'joints':len(b['skins'][0]['joints']),'source_motion_exact':motions,'base_retained_components':pres,'texture_size':im.size,'triangles':len(f),'mixed_atlas_triangles':mixed}
(R/'output/royal_source_audit.json').write_text(json.dumps(r,indent=2));print(json.dumps(r,indent=2))
