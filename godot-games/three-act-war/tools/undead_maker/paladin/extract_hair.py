from pathlib import Path
import sys,numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
sys.path.insert(0,str(Path(__file__).resolve().parent/'references'));sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
from undead_maker import read_glb,access,sha_git
b=Path('input/sword.glb').read_bytes();assert sha_git(b)=='22fe89b4076d48dcc45f714741d22c5c2921fbf4';j,b=read_glb(b);q=j['meshes'][0]['primitives'][0];P=access(j,b,q['attributes']['POSITION']);F=access(j,b,q['indices']).reshape(-1,3);_,wd=np.unique((P*2e4).round(),axis=0,return_inverse=True);g=wd.ravel()[F];_,l=connected_components(coo_matrix((np.ones(len(g)*2),(np.r_[g[:,0],g[:,1]],np.r_[g[:,1],g[:,2]])),shape=(wd.max()+1,wd.max()+1)),False);lf=l[g[:,0]]
F=F[lf==13];I=np.unique(F.ravel());p=P[I];rem=np.zeros(len(P),int);rem[I]=np.arange(len(I));np.savez('hair_source.npz',p=p,f=rem[F]);print(len(F),len(p))
