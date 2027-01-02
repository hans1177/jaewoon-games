from pathlib import Path
import sys,numpy as np
R=Path(__file__).resolve().parent;sys.path.insert(0,str(R/'references'))
from undead_maker import read_glb,access,sha_git
raw=(R/'input/human_m.glb').read_bytes();assert sha_git(raw)=='8c4c5315a13498b591b8ce2ca5f348bae2566304'
j,b=read_glb(raw);q=j['meshes'][5]['primitives'][0];a=q['attributes'];P=access(j,b,a['POSITION']);F=access(j,b,q['indices']).reshape(-1,3);B={j['nodes'][i]['name']:k for k,i in enumerate(j['skins'][0]['joints'])};J=access(j,b,a['JOINTS_0']);W=access(j,b,a['WEIGHTS_0']);dom=J[np.arange(len(J)),W.argmax(1)];sel=F[(P[F][:,:,1].min(1)>1.46)&((dom[F]==B['head']).sum(1)>=1)];used=np.unique(sel);rem=np.zeros(len(P),int);rem[used]=np.arange(len(used));np.savez(R/'input/head_native_mesh.npz',P=P[used],F=rem[sel]);print(len(sel))
