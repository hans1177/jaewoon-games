"""Check actual final geometric medial deformation and invariant outer contour."""
from undead_maker import *
from repair_config import SHOULDER_MEDIAL_SHIFT,SHOULDER_MEDIAL_FADE
p=argparse.ArgumentParser();p.add_argument('--unshifted',required=True);p.add_argument('--final',default=str(ROOT/'output/bones.glb'));p.add_argument('--receipt',default=str(ROOT/'output/bones_receipt.json'));p.add_argument('--output',default=str(ROOT/'output/bones_medial_invariance.json'));a=p.parse_args()
def geom(path):
 j,b=read_glb(Path(path).read_bytes());m=j['meshes'][0]['primitives'][0];P=access(j,b,m['attributes']['POSITION']);F=access(j,b,m['indices']).reshape(-1,3);return P[F].astype(float),j
A,j=geom(a.unshifted);B,_=geom(a.final);assert A.shape==B.shape
r=json.loads(Path(a.receipt).read_text())['repair_regions_face_ranges'];expected=A.copy();gp=global_pos(j);pos={j['nodes'][i]['name']:gp[i] for i in j['skins'][0]['joints']}
outer_total=0;inner=0;excluded=np.ones(len(A),bool)
for side in ['l','r']:
 i,k=r['shoulder_'+side];excluded[i:k]=False;s=1 if side=='l' else -1;x=pos['upperarm_'+side][0];d=(A[i:k,:,0]-x)*s
 w=np.clip((SHOULDER_MEDIAL_FADE-d)/(2*SHOULDER_MEDIAL_FADE),0,1);expected[i:k,:,0]+=s*w*SHOULDER_MEDIAL_SHIFT[side]
 outer_total+=int((w==0).sum());inner+=int((w>0).sum())
err=np.linalg.norm(expected[:,:,None,:]-B[:,None,:,:],axis=-1).min(-1);raw=np.linalg.norm(A[:,:,None,:]-B[:,None,:,:],axis=-1).min(-1)
max_error=float(err.max());assert max_error<1e-6 and float(raw[excluded].max())<1e-8
d={'unshifted_git_blob':sha_git(Path(a.unshifted).read_bytes()),'final_git_blob':sha_git(Path(a.final).read_bytes()),'same_face_count':len(A),'non_shoulder_face_count':int(excluded.sum()),'non_shoulder_position_max_delta_m':float(raw[excluded].max()),'invariant_outer_face_vertex_occurrences':outer_total,'medial_deformed_face_vertex_occurrences':inner,'max_error_vs_selected_analytic_transform_m':max_error,'selected_shift_m':SHOULDER_MEDIAL_SHIFT}
Path(a.output).write_text(json.dumps(d,indent=2));print(json.dumps(d,indent=2))
