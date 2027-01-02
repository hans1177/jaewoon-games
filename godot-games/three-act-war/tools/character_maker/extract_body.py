import bpy,sys,numpy as np,pickle
SEX=sys.argv[-1] if sys.argv[-1] in ('m','f') else 'm';SRC='sl/assets/people/human_%s.glb'%SEX
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=''+SRC+'')
KEY={'strong':1.0,'heavy':0.35,'thin':0}
out={}
arm=[o for o in bpy.data.objects if o.type=='ARMATURE'][0]
out['J']={b.name:np.array(b.head_local) for b in arm.data.bones}
for n in ['body','jerkin','gambeson','hose','boots_tall','brow','eyes','hair_short02']:
    o=bpy.data.objects[n]; m=o.data; N=len(m.vertices)
    co=np.zeros(N*3); m.vertices.foreach_get('co',co); co=co.reshape(-1,3); b=co.copy();DK={}
    if m.shape_keys:
        for k in m.shape_keys.key_blocks:
            if k.name in KEY:
                q=np.zeros(N*3); k.data.foreach_get('co',q); DK[k.name]=q.reshape(-1,3)-b
    m.calc_loop_triangles(); F=np.array([t.vertices[:] for t in m.loop_triangles])
    gn=[g.name for g in o.vertex_groups]
    W=[{gn[g.group]:g.weight for g in v.groups if g.weight>1e-4} for v in m.vertices]
    M=np.array(o.matrix_world); co=co@M[:3,:3].T+M[:3,3]
    R_=M[:3,:3].T;out[n]=(co,F,W);out.setdefault('D',{})[n]={k:(d@R_).astype(np.float32) for k,d in DK.items()}
pickle.dump(out,open('body.pkl' if SEX=='m' else 'body_f.pkl','wb')); print('ok')
