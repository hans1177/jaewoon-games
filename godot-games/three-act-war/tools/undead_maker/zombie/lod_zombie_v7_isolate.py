"""Read-only geometry diagnostic. Create transient test GLBs, not review files."""
from zombie_maker import *
# Deterministically reconstruct exact group membership of finalized V7 and verify indices.
exec(open(Path(__file__).resolve().parent/'zombie_visual_v7.py').read().split('# Morph target transfer')[0])
path=P/'zombie_v7.glb';jj,bb=read_glb(path.read_bytes());pr=jj['meshes'][0]['primitives'][0];fi=access(jj,bb,pr['indices']).reshape(-1,3)
assert np.array_equal(fi,Fnew)
out=R/'lod_diag'
for name,sel in [('without_hair',alltags!='hair'),('without_rags',alltags!='rag_layers'),('without_tabard',alltags!='teal_tabard'),('without_straps',alltags!='straps'),('without_sleeves',alltags!='sleeves'),('only_new_hair',alltags=='hair'),('only_new_rags',alltags=='rag_layers'),('only_straps',alltags=='straps'),('only_sleeves',alltags=='sleeves'),('only_tabard',alltags=='teal_tabard')]:
 w=Writer(jj,bb);w.j['meshes'][0]['primitives'][0]['indices']=w.arr(fi[sel].ravel(),'SCALAR',5125,34963);w.save(out/(name+'.glb'))
 print(name,int(sel.sum()))
