from ghoul_maker import *
exec(open(ROOT/'audit_ghoul.py').read().split('# Actual emitted skin sampling')[0])
oldgroups=groups;newgroups=dict(np.load(P/'ghoul_v4_groups.npz'))
def colors(file,gg):
 j,b=read_glb((P/file).read_bytes());pr=j['meshes'][0]['primitives'][0];u=access(j,b,pr['attributes']['TEXCOORD_0']);f=access(j,b,pr['indices']).reshape(-1,3);im=j['images'][0];bv=j['bufferViews'][im['bufferView']];im=np.array(Image.open(io.BytesIO(b[bv.get('byteOffset',0):bv.get('byteOffset',0)+bv['byteLength']])).convert('RGB'));r={}
 for name in ['hair','rag_layers','teal_tabard']:
  ix=gg[name];sel=f[np.isin(f,ix).all(1)];tri=u[sel];pts=np.einsum('jk,fki->fji',np.array([[1/3,1/3,1/3],[.6,.2,.2],[.2,.6,.2],[.2,.2,.6]]),tri).reshape(-1,2);px=np.clip((pts[:,0]*2048).astype(int),0,2047);py=np.clip((pts[:,1]*2048).astype(int),0,2047);c=im[py,px].astype(float);l=c.mean(1);ch=np.ptp(c,1);r[name]={'samples':len(c),'median_luma':float(np.median(l)),'bright_neutral_count':int(((l>118)&(ch<25)).sum()),'warm_skin_like_count':int(((l>110)&(c[:,0]-c[:,1]>7)&(c[:,0]-c[:,2]>5)).sum()),'bright_neutral_percent':float(((l>118)&(ch<25)).mean()*100),'warm_skin_like_percent':float(((l>110)&(c[:,0]-c[:,1]>7)&(c[:,0]-c[:,2]>5)).mean()*100)}
 return r
r={'v3b':colors('ghoul_v3b.glb',oldgroups),'v4_final':colors('ghoul_v4_final.glb',newgroups),'sampling':'actual emitted UV triangle centroid and 3 interior barycentric points, exact embedded atlas nearest texel; hue/luma heuristic not semantic classifier'};(P/'ghoul_v4_texture_audit.json').write_text(json.dumps(r,indent=2));print(r)
