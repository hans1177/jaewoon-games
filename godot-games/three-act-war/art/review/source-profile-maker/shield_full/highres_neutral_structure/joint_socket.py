import sys,pathlib,json,hashlib
import numpy as np
from arap_landmarks import solve
sha=lambda p:hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
inp,source,out=map(pathlib.Path,sys.argv[1:4])
assert sha(source)=='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd'
assert not out.exists()
D=json.loads(inp.read_text());P=np.array(D['vertices']);F=np.array(D['faces'],dtype=np.int64);lab=np.array(D['component_labels']);S=1831.5;body=D['body_component']
q=np.column_stack([381+P[:,0]*S,11+(610-333*P[:,1]-11)*5.5,1120+P[:,2]*S])
assert len(P)==4562 and len(F)==9056
def smooth(v):t=np.clip(v,0,1);return t*t*(3-2*t)
# Source eye opening x275..350 and x415..490, y274..307. Keep aperture positions in x/y exactly;
# translate anterior surrounding socket skin and exact eyeball together, fade into brow, nose and cheek.
wxy=np.maximum(smooth((75-np.abs(q[:,0]-315))/30),smooth((75-np.abs(q[:,0]-449))/30))*smooth((70-np.abs(q[:,1]-288))/38)
wz=smooth((q[:,2]-1120)/90);w=wxy*wz;w[lab!=body]=0;w[w<1e-5]=0
de=(1231-float(q[lab==D['eye_components'][0],2].max()))/S;assert -.012<de<0
goals={int(i):P[i]+np.array([0,0,de*w[i]]) for i in np.flatnonzero(w)}
for c in D['eye_components']:
 for i in np.flatnonzero(lab==c):goals[int(i)]=P[i]+np.array([0,0,de])
locked=[int(i) for i in range(len(P)) if i not in goals]
uv=np.zeros((len(P),2));jw=np.zeros((len(P),4),np.uint8);weights=np.zeros((len(P),4),np.float32);weights[:,0]=1
U,r=solve(P,F,uv,jw,weights,goals,locked,max_iter=45)
assert np.array_equal(U[:,:2],P[:,:2])
eyes=[]
for c in D['eye_components']:
 ix=lab==c;eyes.append({'source_component':c,'before_anterior_x':float(q[ix,2].max()),'after_anterior_x':float((1120+S*U[ix,2]).max()),'target_x':1231})
receipt={'status':'HOLD_JOINT_SOCKET_VISUAL_REVIEW','source_sha256':sha(source),'input_fit_sha256':sha(inp),'source_aperture_xy_px':[[275,274,350,307],[415,274,490,307]],'aperture_xy_exact':True,'changed_socket_vertices':int(np.sum(w>0)),'full_depth_socket_vertices':int(np.sum(w>.999)),'depth_m':de,'eyes':eyes,'geometry':r,'hair_depth_unresolved':True,'lid_y_alignment_unresolved':True,'visual_approval':False,'game_registration':False}
D['vertices']=U.tolist();D['geometry_receipt']=r;D['joint_socket_receipt']=receipt
out.write_text(json.dumps(D));out.with_name('joint-socket-receipt.json').write_text(json.dumps(receipt,indent=2))
print(json.dumps(receipt,indent=2))

