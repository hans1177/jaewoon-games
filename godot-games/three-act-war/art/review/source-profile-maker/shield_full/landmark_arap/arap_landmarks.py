import hashlib,sys
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
import igl
CORE_SHA="9ea8002055d490a125652091a7391cbe1f22b642798ab1bb966ee4e4f5a73387"
def sha(a):return hashlib.sha256(np.ascontiguousarray(a).tobytes()).hexdigest()
def req(ok,msg):
    if not ok:raise ValueError(msg)
def verify_core():
    from pathlib import Path
    req(hashlib.sha256(Path(igl.pyigl_core.__file__).read_bytes()).hexdigest()==CORE_SHA,"unverified libigl core binary")
    req(not any(m.startswith(("igl.copyleft","igl.triangle","igl.restricted")) for m in sys.modules),"optional copyleft/restricted module imported")
def prepare(V,F,joints,weights):
    req(V.ndim==2 and V.shape[1]==3 and len(V)>2 and np.isfinite(V).all(),"invalid positions")
    req(F.ndim==2 and F.shape[1]==3 and np.issubdtype(F.dtype,np.integer) and len(F)>0 and F.min()>=0 and F.max()<len(V),"invalid triangle indices")
    q,first,inv=np.unique(V,axis=0,return_index=True,return_inverse=True)
    req(np.array_equal(joints,joints[first][inv]) and np.array_equal(weights,weights[first][inv]),"position seam skin binding mismatch")
    f=inv[F];e,c=np.unique(np.sort(np.concatenate((f[:,[0,1]],f[:,[1,2]],f[:,[2,0]])),axis=1),axis=0,return_counts=True)
    req(np.all(c<=2) and np.all(e[:,0]!=e[:,1]),"nonmanifold or degenerate welded edge")
    a=q[f].astype(float);n=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]);req(np.all(np.linalg.norm(n,axis=1)>1e-12),"degenerate input triangle")
    nc,label=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(q),len(q))),directed=False)
    return q.astype(float),first,inv,f,e,c,nc,label,n
def check_faces(U,F,rest_normals,area_min=.2,area_max=5.):
    a=U[F];n=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]);l=np.linalg.norm(n,axis=1);base=np.linalg.norm(rest_normals,axis=1)
    ratio=l/base;cos=(n*rest_normals).sum(1)/np.maximum(l*base,1e-30)
    req(np.isfinite(ratio).all() and np.all(ratio>=area_min) and np.all(ratio<=area_max),"face-area collapse/stretch")
    req(np.all(cos>0),"face inversion or over-90deg normal change")
    return float(ratio.min()),float(ratio.max()),float(cos.min())
def solve(V,F,uv,joints,weights,handles,locked=(),max_iter=35,area_min=.2,area_max=5.):
    verify_core();V,F,uv,joints,weights=map(np.asarray,(V,F,uv,joints,weights))
    req(len(uv)==len(V)==len(joints)==len(weights),"attribute size mismatch")
    req(1<=max_iter<=100 and 0<area_min<=1<=area_max,"invalid budget")
    before={k:sha(v) for k,v in zip(("vertices","faces","uv","joints","weights"),(V,F,uv,joints,weights))}
    q,first,inv,f,e,count,nc,label,rest_n=prepare(V,F,joints,weights)
    boundary=np.unique(e[count==1]);fixed=set(map(int,boundary))
    for i in locked:
        req(isinstance(i,(int,np.integer)) and 0<=i<len(V),"invalid locked index")
        fixed.add(int(inv[i]))
    targets={i:q[i].copy() for i in fixed}
    for i,t in handles.items():
        req(isinstance(i,(int,np.integer)) and 0<=i<len(V),"invalid landmark index")
        a=int(inv[i]);t=np.asarray(t,dtype=float);req(t.shape==(3,) and np.isfinite(t).all(),"invalid target")
        req(a not in targets or np.array_equal(t,targets[a]),"conflicting or boundary-moving landmark")
        targets[a]=t.copy()
    U=q.copy();details=[]
    for c in range(nc):
        ids=np.flatnonzero(label==c);h=np.array(sorted(i for i in targets if label[i]==c),dtype=np.int32)
        req(len(h)>=3,"missing connected-component handles")
        req(np.linalg.matrix_rank(q[h]-q[h].mean(0),tol=1e-10)>=2,"collinear component handles")
        remap=np.full(len(q),-1,dtype=np.int64);remap[ids]=np.arange(len(ids));fc=f[label[f[:,0]]==c];bi=remap[h].astype(np.int32)
        bc=np.array([targets[i] for i in h],dtype=np.float64);v=q[ids].copy()
        if len(h)==len(ids):u=v.copy();u[bi]=bc;mode="all_vertices_constrained"
        else:
            data=igl.ARAPData();data.energy=igl.ARAP_ENERGY_TYPE_SPOKES_AND_RIMS;data.with_dynamics=False;data.max_iter=max_iter
            igl.arap_precomputation(v,remap[fc].astype(np.int64),3,bi,data)
            u=np.asarray(igl.arap_solve(bc,data,v),dtype=np.float64);mode="actual_libigl_arap"
        req(u.shape==v.shape and np.isfinite(u).all(),"nonfinite ARAP solution")
        err=float(np.max(np.abs(u[bi]-bc)));req(err<1e-8,"hard constraint residual")
        u[bi]=bc;U[ids]=u;details.append({"component":c,"vertices":len(ids),"constraint_vertices":len(h),"mode":mode,"constraint_residual":err})
    ar0,ar1,cos=check_faces(U,f,rest_n,area_min,area_max)
    req(np.array_equal(U[list(fixed)],q[list(fixed)]),"locked boundary changed")
    out=U[inv].astype(V.dtype);sel=np.isin(inv,list(fixed))
    req(np.array_equal(out[sel],V[sel]),"boundary cast drift")
    check_faces(out[first].astype(float),f,rest_n,area_min,area_max)
    req(all(sha(v)==before[k] for k,v in zip(("vertices","faces","uv","joints","weights"),(V,F,uv,joints,weights))),"input arrays mutated")
    return out,{"status":"HOLD_TECHNICAL_DEFORMATION","engine":"libigl 2.6.3 core ARAP spokes-and-rims","source_vertices":len(V),"welded_vertices":len(q),"triangles":len(F),"components":details,"boundary_vertices":len(boundary),"locked_vertices":len(fixed),"max_displacement":float(np.linalg.norm(out-V,axis=1).max()),"min_area_ratio":ar0,"max_area_ratio":ar1,"min_rest_normal_cosine":cos,"source_array_sha256":before,"output_position_sha256":sha(out),"locked_positions_exact":True,"uv_joints_weights_indices_exact":True,"visual_approval":False,"game_registration":False,"self_intersection_tested":False}

