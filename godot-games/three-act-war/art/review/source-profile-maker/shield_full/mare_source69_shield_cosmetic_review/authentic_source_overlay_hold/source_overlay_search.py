# Reconstructed exact selected reference trajectory from the previously observed search output.
import sys;sys.path.insert(0,'.')
from source69_geometry import *
keys=['clavicle_l','upperarm_l','lowerarm_l','hand_l','upperarm_tw_l','forearm_tw_l','shoulder_h_l','elbow_h_l','wrist_h_l']
def ref_at(ref,phase):
 clip,offset=ref;f=clips[clip];x=((offset+phase*.8)%1.)*(len(f)-1);i=min(len(f)-2,int(x));u=x-i;p=pose(f[i]);b=pose(f[i+1]);return {k:vq(q(p[k][1]).slerp(q(b[k][1]),float(u)).normalized()) for k in keys}
def overlay(p,ref,phase,w):
 if w<=1e-8:return p
 target=ref_at(ref,phase);o={n:list(v) for n,v in p.items()}
 for k in keys:o[k][1]=vq(q(p[k][1]).slerp(q(target[k]),float(w)).normalized())
 return o
