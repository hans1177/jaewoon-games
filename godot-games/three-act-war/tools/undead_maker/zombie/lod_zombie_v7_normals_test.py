from zombie_maker import *
exec((Path(__file__).resolve().parent/'zombie_visual_v7.py').read_text().split('# Morph target transfer')[0])
jj,bb=read_glb((P/'zombie_v7.glb').read_bytes());pr=jj['meshes'][0]['primitives'][0];pos=access(jj,bb,pr['attributes']['POSITION']);fn=access(jj,bb,pr['indices']).reshape(-1,3);norm=access(jj,bb,pr['attributes']['NORMAL']);assert np.array_equal(fn,Fnew)
def recalc(ids,faces):
 n=norm.copy();acc=np.zeros_like(n)
 faces=fn[faces];pp=pos[faces];gg=np.cross(pp[:,1]-pp[:,0],pp[:,2]-pp[:,0])
 for i in range(3):np.add.at(acc,faces[:,i],gg)
 vv=acc[ids];lv=np.linalg.norm(vv,axis=1);ok=lv>1e-9;ii=ids[ok];vv=vv[ok]/lv[ok,None];vv*=np.where(np.sum(vv*n[ii],axis=1)<0,-1,1)[:,None];n[ii]=vv;return n
for name,ids,faces in [('recalc_tabard',np.unique(fn[alltags=='teal_tabard']),alltags=='teal_tabard'),('recalc_tabard_top',mapping[tabtop],alltags=='teal_tabard'),('recalc_hair',np.unique(fn[alltags=='hair']),alltags=='hair')]:
 dn=recalc(ids,faces);w=Writer(jj,bb);w.j['meshes'][0]['primitives'][0]['attributes']['NORMAL']=w.arr(dn,'VEC3',5126,34962);w.save(R/'lod_diag'/(name+'.glb'));print(name,'changed',int(np.count_nonzero(np.linalg.norm(norm-dn,axis=1)>1e-7)))
