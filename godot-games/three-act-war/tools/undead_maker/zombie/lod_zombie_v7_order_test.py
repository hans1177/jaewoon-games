from zombie_maker import *
exec((Path(__file__).resolve().parent/'zombie_visual_v7.py').read_text().split('# Morph target transfer')[0])
jj,bb=read_glb((P/'zombie_v7.glb').read_bytes());pr=jj['meshes'][0]['primitives'][0];pos=access(jj,bb,pr['attributes']['POSITION']);fn=access(jj,bb,pr['indices']).reshape(-1,3);assert np.array_equal(fn,Fnew)
# Preserve oriented triangles exactly; only triangle traversal ordering changes.
for name,group,axis in [('order_tabard_y','teal_tabard',1),('order_hair_y','hair',1),('order_tabard_z','teal_tabard',2)]:
 ids=np.flatnonzero(alltags==group);p=pos[fn[ids]].mean(1);rank=np.argsort(p[:,axis],kind='stable');ff=fn.copy();ff[ids]=ff[ids[rank]]
 assert np.array_equal(np.sort(np.ravel(fn)),np.sort(np.ravel(ff)))
 w=Writer(jj,bb);w.j['meshes'][0]['primitives'][0]['indices']=w.arr(ff.ravel(),'SCALAR',5125,34963);w.save(R/'lod_diag'/(name+'.glb'));print(name,len(ids))
