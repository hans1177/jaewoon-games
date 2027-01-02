"""Parse the actual serialized Godot ArrayMesh LOD index arrays, not inferred LOD levels."""
import argparse,json,re,base64,hashlib
from pathlib import Path
import numpy as np
p=argparse.ArgumentParser();p.add_argument('--mesh',required=True);p.add_argument('--import-config',required=True);p.add_argument('--import-log',required=True);p.add_argument('--glb',required=True);p.add_argument('--output',required=True);a=p.parse_args()
mesh=Path(a.mesh).read_text();cfg=Path(a.import_config).read_text();log=Path(a.import_log).read_text()
vc=int(re.search(r'"vertex_count":\s*(\d+)',mesh).group(1));ic=int(re.search(r'"index_count":\s*(\d+)',mesh).group(1));stride=2 if vc<=65535 else 4;dt='<u2' if stride==2 else '<u4'
start=mesh.index('"lods"');part=mesh[start:];part=part[:part.index('],')];rows=[]
for dist,data in re.findall(r'([\d.eE+-]+), PackedByteArray\("([^"]+)"\)',part):
 b=base64.b64decode(data);indices=np.frombuffer(b,dtype=dt);assert len(indices)%3==0 and indices.max()<vc
 triangles=indices.reshape(-1,3);deg=((triangles[:,0]==triangles[:,1])|(triangles[:,1]==triangles[:,2])|(triangles[:,2]==triangles[:,0])).sum()
 rows.append({'distance_threshold':float(dist),'triangle_count':len(indices)//3,'index_max':int(indices.max()),'index_degenerate_triangles':int(deg)})
assert 'meshes/generate_lods=true' in cfg and rows and all(x['index_degenerate_triangles']==0 for x in rows) and all(x['triangle_count']<ic//3 for x in rows)
result={'glb_sha256':hashlib.sha256(Path(a.glb).read_bytes()).hexdigest(),'native_import_default_generate_lods':True,'non_finite_normal_warning_count':log.lower().count('non-finite normal'),'native_vertex_count':vc,'native_base_triangle_count':ic//3,'lod_count':len(rows),'levels':rows,'serialized_mesh_sha256':hashlib.sha256(Path(a.mesh).read_bytes()).hexdigest(),'note':'Actual Godot serialized ArrayMesh LOD index arrays. No index degeneracy or out-of-range indices; not visual LOD quality approval.'}
Path(a.output).write_text(json.dumps(result,indent=2));print(json.dumps(result,indent=2))
