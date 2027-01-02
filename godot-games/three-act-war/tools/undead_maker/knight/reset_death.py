"""Add explicit root/anchor resets so clip changes cannot inherit death ground offset."""
from knight_maker import *
p=ROOT/'output/knight.glb';j,b=read_glb(p.read_bytes());w=Writer(j,b);wr=next(i for i,n in enumerate(j['nodes']) if n['name']=='composite_death_ground_correction');an=next(i for i,n in enumerate(j['nodes']) if n['name']=='rider_anchor')
for a in w.j['animations']:
 if a['name']=='death':continue
 end=max(access(j,b,s['input']).max() for s in a['samplers']);t=w.arr(np.array([0,end],np.float32),'SCALAR',limits=True)
 for k,v in [(wr,[0,0,0]),(an,j['nodes'][an]['translation'])]:
  o=w.arr(np.array([v,v],np.float32),'VEC3');a['samplers'].append({'input':t,'output':o,'interpolation':'LINEAR'});a['channels'].append({'sampler':len(a['samplers'])-1,'target':{'node':k,'path':'translation'}})
w.save(p);d=p.read_bytes();q=ROOT/'output/knight_receipt.json';r=json.loads(q.read_text());r['sha256']=hashlib.sha256(d).hexdigest();r['git_blob']=sha_git(d);r['death_composite_ground_offset']['other_clips_reset_anchor_and_root']=True;q.write_text(json.dumps(r,indent=2));print(r['sha256'])
