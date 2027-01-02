"""Shared original fish motion authoring. No imported/external/Roblox clips.

Species supplies the authored timing/amplitude/turn/pitch profile and its own
axial stiffness. This produces animation channels, not scene displacement;
native playback and gameplay movement are verified separately.
"""
import math
import numpy as np
def quat_axis(a,axis):
 v=np.zeros(4);v[axis]=math.sin(a/2);v[3]=math.cos(a/2);return v

def add_swim_clips(g,j,bones,clips,axial_power):
 for name,(dur,cycles,amp,turn,pitch,loop) in clips.items():
  tt=np.linspace(0,dur,int(dur*30)+1,dtype=np.float32);u=tt/dur
  an={"name":name,"samplers":[],"channels":[]};ti=g.acc(tt,"SCALAR",5126,mm=True)
  for bi,bone in enumerate(bones):
   bname=bone[0];arr=[]
   for z in u:
    envelope=1.0
    if name=="Swim_Start":envelope=.12+.88*z
    elif name=="Swim_Stop":envelope=1-.88*z
    elif not loop:envelope=max(0.0,math.sin(math.pi*float(z)))**.65
    wave=2*math.pi*cycles*z
    if 1<=bi<=7:
     ratio=max(0,(bi-1)/6);ang=amp*ratio**axial_power*math.sin(wave-ratio*2.3)*envelope+(turn*ratio*.35*envelope)
     arr.append(quat_axis(ang,1))
    elif bi==0:arr.append(quat_axis(pitch*(math.sin(math.pi*z) if not loop else math.sin(wave)),0))
    else:
     sign=-1 if bname.endswith("_r") else 1;ang=sign*(.045+.09*amp)*math.sin(wave+bi*.45)*envelope
     arr.append(quat_axis(ang,2 if bname.startswith(("pectoral","pelvic")) else 1))
   ai=g.acc(np.array(arr,dtype="<f4"),"VEC4",5126)
   an["samplers"].append({"input":ti,"output":ai,"interpolation":"LINEAR"})
   an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":bi+1,"path":"rotation"}})
  j["animations"].append(an)
