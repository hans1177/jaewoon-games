#!/usr/bin/env python3
"""New review-only exact surface revision of the existing concept outfit Baker.

The historical merchant_baker.py is deliberately untouched: the exact-output
restore queue pins it by digest and must continue to reproduce its historical
receipts. This entry point reuses that producer for an explicitly new candidate,
with the nearest-surface fitter as its only geometry algorithm change. No new
assets are activated, no historical restore identity is altered.
"""
import argparse
import hashlib
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
import merchant_baker as baker

LEGACY_RECIPE_SHA256="270a55da0177697b961dbcf362557108e788cea95ddb598adbe38e5f6d0695d3"

def _closest_triangle_candidates(points,tri,idx):
    """Closest point on the candidate triangles (interior or three edges)."""
    T=tri[idx];P=points[:,None,:];A,B,C=T[:,:,0],T[:,:,1],T[:,:,2];AB=B-A;AC=C-A;AP=P-A
    aa=np.sum(AB*AB,axis=-1);bb=np.sum(AB*AC,axis=-1);cc=np.sum(AC*AC,axis=-1);da=np.sum(AP*AB,axis=-1);db=np.sum(AP*AC,axis=-1);div=np.sum(np.cross(AB,AC)**2,axis=-1)
    u=(da*cc-db*bb)/div;v=(db*aa-da*bb)/div;Q=A+u[:,:,None]*AB+v[:,:,None]*AC
    d2=np.sum((P-Q)**2,axis=-1);d2[(u<0)|(v<0)|(u+v>1)]=np.inf
    for S,E in ((A,B),(B,C),(C,A)):
        D=E-S;t=np.clip(np.sum((P-S)*D,axis=-1)/np.sum(D*D,axis=-1),0,1);q=S+t[:,:,None]*D
        d=np.sum((P-q)**2,axis=-1);win=d<d2;d2=np.where(win,d,d2);Q=np.where(win[:,:,None],q,Q)
    return d2,Q

def closest_surface(points,vertices,faces,normals):
    """Bounded exact nearest triangle projection for source-backed fitting.

    Like Blender Shrinkwrap's nearest surface point (see
    https://docs.blender.org/manual/en/5.0/modeling/modifiers/deform/shrinkwrap.html), use the nearest point on
    the mesh (not simply its nearest centroid). A triangle's centroid sphere
    contains all three vertices and thus the entire triangle; distance to
    that sphere is a lower bound on distance to its surface. The original
    24-centroid pass supplies an upper bound, then only triangles that could
    improve it are visited. Equal distances use original face index.
    Signed distance retains the original local face-normal convention; this
    does not claim closed-solid collision or approval of any new candidate.
    """
    points=np.asarray(points,dtype=np.float64);vertices=np.asarray(vertices,dtype=np.float64)
    normals=np.asarray(normals,dtype=np.float64);faces=np.asarray(faces)
    if (points.ndim!=2 or points.shape[1]!=3 or vertices.ndim!=2 or vertices.shape[1]!=3
        or normals.shape!=vertices.shape or faces.ndim!=2 or faces.shape[1]!=3 or not len(faces)
        or not np.issubdtype(faces.dtype,np.integer) or faces.min()<0 or faces.max()>=len(vertices)
        or not all(np.isfinite(a).all() for a in (points,vertices,normals))):
        raise ValueError('unsupported garment fit surface: finite indexed triangles required')
    tri=vertices[faces]
    N=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])
    area2=np.linalg.norm(N,axis=-1,keepdims=True)
    if np.any(area2<=1e-12):
        raise ValueError('unsupported garment fit surface: degenerate target triangle; keep original')
    N/=area2
    nv=normals[faces].mean(1)
    if np.any(np.linalg.norm(nv,axis=-1)<=1e-12):
        raise ValueError('unsupported garment fit surface: missing target normal; keep original')
    N*=np.where(np.sum(N*nv,axis=-1,keepdims=True)<0,-1,1)
    if not len(points):return np.empty(0),np.empty((0,3)),np.empty(0)
    center=tri.mean(1);radius=np.linalg.norm(tri-center[:,None,:],axis=-1).max(1)
    tree=cKDTree(center);seed_count=min(24,len(tri))
    idx=tree.query(points,k=seed_count)[1].reshape(len(points),seed_count)
    d2,Q=_closest_triangle_candidates(points,tri,idx)
    # Squared distance tie tolerance (1e-7 m at zero); original index is
    # deterministic across KD-tree orderings, including identical triangles.
    eps=1e-14
    min2=d2.min(1)
    seed_id=np.where(d2<=min2[:,None]+eps,idx,len(tri)).min(1)
    seed_col=np.argmax(idx==seed_id[:,None],axis=1)
    row=np.arange(len(points));best_id=seed_id.copy();best_d2=d2[row,seed_col].copy();near=Q[row,seed_col].copy()
    search_r=np.nextafter(np.sqrt(min2+eps)+radius.max(),np.inf)
    candidates=tree.query_ball_point(points,search_r,return_sorted=True)
    for i,ids in enumerate(candidates):
        ids=np.asarray(ids,dtype=np.intp)
        if not len(ids):continue
        # Each triangle has its own tighter sphere; no fixed candidate cap.
        lower=np.maximum(0.0,np.linalg.norm(center[ids]-points[i],axis=1)-radius[ids])
        extra=ids[(lower*lower<=min2[i]+eps)&~np.isin(ids,idx[i])]
        if not len(extra):continue
        extra_d,extra_q=_closest_triangle_candidates(points[i:i+1],tri,extra[None,:])
        all_ids=np.concatenate((idx[i],extra))
        all_d=np.concatenate((d2[i],extra_d[0]))
        all_q=np.concatenate((Q[i],extra_q[0]),axis=0)
        m=all_d.min();ties=np.flatnonzero(all_d<=m+eps)
        k=ties[np.argmin(all_ids[ties])]
        best_id[i]=all_ids[k];best_d2[i]=all_d[k];near[i]=all_q[k]
    normal=N[best_id]
    return np.sum((points-near)*normal,axis=-1),normal,np.sqrt(best_d2)

def _exact_fit_wrapper(original_fit):
    preflight=False
    def fit(name,v,new,under_mesh,doc,fitted,waist_state):
        nonlocal preflight
        if not preflight:
            # Existing main checks source, previous receipt, rig and textile
            # identity before invoking fit. Validate targets before its first
            # atlas write so unsupported geometry does not leave a partial bake.
            if not baker.FIT or not name.startswith(('merchant_','voyager_')):
                raise ValueError('exact surface review requires a supported fitted merchant/voyager profile')
            for target in (('hose','doublet_in') if name.startswith('voyager_') else ('hose',)):
                closest_surface(np.empty((0,3)),*under_mesh(target))
            preflight=True
        result,note=original_fit(name,v,new,under_mesh,doc,fitted,waist_state)
        if note.get('reference') in ('hose','doublet_in'):
            note=dict(note,nearest_surface_search='exact_centroid_sphere_bound_v1',
                      signed_distance='local_oriented_face_normal')
        return result,note
    return fit

def main():
    # Keep the old exact-output recovery route intact. New candidate outputs
    # are external and empty, and cannot replace existing game assets/receipts.
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('source',type=Path);p.add_argument('tex',type=Path)
    p.add_argument('reference',type=Path);p.add_argument('out',type=Path)
    p.add_argument('--profile',choices=('male_merchant','female_voyager'),default='male_merchant')
    p.add_argument('--detail',action='store_true',required=True)
    p.add_argument('--fit',action='store_true',required=True)
    p.add_argument('--previous-candidate',type=Path,required=True)
    args=p.parse_args()
    legacy=Path(baker.__file__).resolve();game=legacy.parents[2];out=args.out.resolve()
    if hashlib.sha256(legacy.read_bytes()).hexdigest()!=LEGACY_RECIPE_SHA256:
        raise ValueError('exact historical concept Baker required')
    if out==game or game in out.parents or (out.exists() and (not out.is_dir() or any(out.iterdir()))):
        raise ValueError('new exact-surface candidate requires a fresh external output folder')
    old_surface,old_fit=baker.closest_surface,baker.fit_concept
    try:
        baker.closest_surface=closest_surface
        baker.fit_concept=_exact_fit_wrapper(old_fit)
        # The original main still enforces exact source/receipt/texture pins,
        # uses its unchanged rig/UV/skin/fold limits and emits review-only output.
        baker.main()
    finally:
        baker.closest_surface,baker.fit_concept=old_surface,old_fit

if __name__=='__main__':main()
