"""Audit actual imported Godot ArrayMesh LOD arrays and native warnings."""
from pathlib import Path
import argparse,re,json,base64,hashlib,subprocess,shutil
import numpy as np
ROOT=Path(__file__).resolve().parent
def main():
 p=argparse.ArgumentParser();p.add_argument('--godot',required=True,type=Path);p.add_argument('--output',type=Path,default=ROOT/'output');a=p.parse_args();native=ROOT/'lod-native';(native/'assets').mkdir(parents=True,exist_ok=True);(native/'probe').mkdir(exist_ok=True)
 for role in ['cavalry','knight']:shutil.copy2(a.output/(role+'_mount.glb'),native/'assets')
 shutil.copy2(ROOT/'project.godot',native);shutil.copy2(ROOT/'lod_probe.gd',native)
 exe=str(a.godot.resolve())
 log=native/'import.log'
 with log.open('w') as f:subprocess.run([exe,'--headless','--editor','--import','--path',str(native)],check=True,stdout=f,stderr=subprocess.STDOUT,timeout=180)
 with (native/'probe.log').open('w') as f:subprocess.run([exe,'--headless','--path',str(native),'--script','lod_probe.gd'],check=True,stdout=f,stderr=subprocess.STDOUT,timeout=120)
 text=log.read_text();result={'native_version':'Godot 4.3','non_finite_normal_warning_count':text.lower().count('non-finite normal'),'roles':{}}
 for role in ['cavalry','knight']:
  cfg=(native/'assets'/(role+'_mount.glb.import')).read_text();rows=[]
  for mesh in sorted((native/'probe').glob(role+'_*.tres')):
   d=mesh.read_text();vc=int(re.search(r'"vertex_count":\s*(\d+)',d).group(1));ic=int(re.search(r'"index_count":\s*(\d+)',d).group(1));stride=2 if vc<=65535 else 4;dt='<u2' if stride==2 else '<u4';levels=[]
   if '"lods"' in d:
    part=d[d.index('"lods"'):];part=part[:part.index('],')]
    for dist,data in re.findall(r'([\d.eE+-]+), PackedByteArray\("([^"]+)"\)',part):
     arr=np.frombuffer(base64.b64decode(data),dtype=dt);assert len(arr)%3==0 and arr.max()<vc
     tri=arr.reshape(-1,3);deg=int(((tri[:,0]==tri[:,1])|(tri[:,1]==tri[:,2])|(tri[:,2]==tri[:,0])).sum())
     levels.append({'distance_threshold':float(dist),'triangle_count':len(tri),'index_max':int(arr.max()),'index_degenerate_triangles':deg})
   rows.append({'mesh':mesh.name,'base_triangles':ic//3,'vertices':vc,'lod_levels':levels,'lod_count':len(levels)})
  result['roles'][role]={'glb_sha256':hashlib.sha256((a.output/(role+'_mount.glb')).read_bytes()).hexdigest(),'native_generate_lods':('meshes/generate_lods=true' in cfg),'mesh_rows':rows,'total_lod_levels':sum(x['lod_count'] for x in rows),'bad_lod_index_degeneracy':sum(l['index_degenerate_triangles'] for x in rows for l in x['lod_levels'])}
 (a.output/'native_lod_audit.json').write_text(json.dumps(result,indent=2)+'\n')
 print(json.dumps({k:{'lod':v['total_lod_levels'],'deg':v['bad_lod_index_degeneracy']} for k,v in result['roles'].items()}),result['non_finite_normal_warning_count'])
if __name__=='__main__':main()
