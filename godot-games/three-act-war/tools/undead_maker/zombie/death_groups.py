from zombie_maker import *
class Tagged(Mesh):
 def __init__(self,a):super().__init__(a);self.tags=[]
 def tri(self,*v):super().tri(*v);self.tags.append(self.category)
base,br=read_glb(source('human_m.glb'));a=ZAtlas();m=Tagged(a);gp=global_pos(base);sk=base['skins'][0];B={base['nodes'][i]['name']:k for k,i in enumerate(sk['joints'])};pos={base['nodes'][i]['name']:gp[i] for i in sk['joints']}
skinbody(m,base,br,a,B,pos);face(m,a,B);clothes(m,a,B,pos);p,n,u,q,wt,f,bad=m.arrays();assert bad==0;assert len(m.tags)==len(f)
tags=np.array(m.tags);out={k:np.unique(f[tags==k].ravel()) for k in set(tags)}
if __name__=='__main__':
 exec(open('audit_zombie_seams.py').read().split('f=access(j,b,pr')[0])
 assert np.array_equal(v,p)
 z=next(x for x in j['animations'] if x['name']=='death');tr=tracks(z);d=max(t[0][-1] for t in tr.values())
 for frac in [.4,.55,.65,.75,.85,1]:
  G=poses(tr,d*frac);P=deform(G)
  print(frac,sorted((k,round(float(P[ix,1].min()*1000),1),round(float(P[ix,1].max()*1000),1)) for k,ix in out.items()))
