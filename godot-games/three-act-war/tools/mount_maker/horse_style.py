"""Reusable geometry primitives for source-profile-driven horse makers.
The approved source horse family supplies dorsal, limb and hair landmarks.
"""
import numpy as np, math
from horse_projection import source_profile
TAU=2*math.pi
def unit(v):
 v=np.array(v,float);return v/max(np.linalg.norm(v),1e-10)
def mane_tail(d,a,neck_weight,role):
 # Anatomical dorsal coordinates matching approved source contour. One
 # continuous sided mass, with a raised spine crest and layered curl tips.
 zvals=np.linspace(.44,1.27,11)
 if role=='cavalry':dorsal=np.interp(zvals,[.4,.55,.7,.85,1.,1.15,1.27],[1.68,1.74,1.82,1.91,2.,2.04,2.015])
 else:dorsal=np.interp(zvals,[.44,.64,.85,1.07,1.27],[1.53,1.58,1.645,1.85,1.96])
 start=len(d.f);R=[]
 # The hair's other face is closed as a thinner under-surface; no separated
 # hanging flat planes. Source rear mane visibly trails on one side.
 sign=1
 for k,(z,y) in enumerate(zip(zvals,dorsal)):
  t0=k/(len(zvals)-1);drop=.255+.070*math.sin(math.pi*t0);qvals=[0,.20,.45,.72,1]
  row=[]
  for q in qvals:
   x=sign*(.014+.205*math.sin(q*math.pi*.5));p=(x,y+.025-.045*q-drop*q*q,z-.14*q)
   row.append(d.vert(p,unit([sign*.75,.7-.35*q,0]),a.sw['hair'],neck_weight(z)))
  for q in reversed(qvals[1:-1]):
   x=sign*(.014+.205*math.sin(q*math.pi*.5)-.024*math.sin(math.pi*q));p=(x,y+.007-.045*q-drop*q*q,z-.14*q)
   row.append(d.vert(p,unit([-sign*.75,-.5,0]),a.sw['hair_shadow'],neck_weight(z)))
  R.append(row)
 for k in range(len(R)-1):
  for q in range(len(R[k])):d.quad(R[k][q],R[k][(q+1)%len(R[k])],R[k+1][(q+1)%len(R[k])],R[k+1][q])
 for k,end in [(0,-1),(-1,1)]:
  p=np.mean([d.p[i] for i in R[k]],axis=0);c=d.vert(p,[0,0,end],a.sw['hair'],neck_weight(zvals[k]))
  for q in range(len(R[k])):d.triangle(c,R[k][q],R[k][(q+1)%len(R[k])])
 # Layered sweep along the right face, overlapping the cohesive curtain.
 for k in [1,2,4,5,7,8,10]:
  z,y=zvals[k],dorsal[k];w=neck_weight(z);L=.27+.040*math.sin(k*1.2)
  d.hair_volume([(sign*.047,y+.033,z+.028),(sign*.122,y-.038,z-.05),(sign*.207,y-L*.68,z-.13),(sign*.204,y-L-.03,z-.19)],
   [.026,.044,.036,.004],[w]*4,segments=5,flatten=.51)
 # Forelock draped across poll.
 for s in [-1,1]:
  for k in range(3):
   x=s*(.025+.023*k)
   d.clump([(x,2.028,1.225),(x*1.25,2.028,1.30),(x*1.42,1.974,1.39),(x*1.25,1.933-.013*k,1.39)],
    [.019,.028,.026,.0035],7,['hair_shadow','hair_high'],[s*.6,.5,.6])
 a.projector.apply(d,start,'mane')
 start=len(d.f)
 # Primary voluminous central hair tail, layered outward locks spaced in depth.
 # Source profile rear tail width is much larger than previous seven thin rods.
 def tail_lock(L,phase,width,segments):
  P=[];W=[];r=[]
  for t in np.linspace(0,1,7):
   x=phase*(.036+.085*t)+.018*math.sin(math.pi*t)*phase
   y=1.51-L*(.91*t+.035*t*t)
   z=-.775-.19*t-.19*t*t+.095*phase*t
   P.append((x,y,z));r.append(.006 if t>.99 else width*(.64+.43*math.sin(math.pi*t))*(1-.42*t))
   pelvis=min(.77,.18+.59*t);tail2=.10*t;tail1=1-pelvis-tail2
   W.append(((1,10,11,0),(pelvis,tail1,tail2,0)))
  d.hair_volume(P,r,W,segments=segments,flatten=.80)
 tail_lock(1.14,0,.128,9)
 for k,(L,phase) in enumerate([(1.09,-.8),(1.13,-.4),(1.06,.42),(1.12,.8),(1.01,.98)]):tail_lock(L,phase,.040,5)
 a.projector.apply(d,start,'tail')
def bone_shaft(out,p,q,r,jj,region,sign=1,bow=.02):
 # Curved shaft with true expanded epiphyses and narrow diaphysis.
 # Endpoints overlap the cartilage joint instead of separated rods.
 p=np.array(p);q=np.array(q);v=q-p
 center=[]
 for t in np.linspace(0,1,7):
  bend=np.array([sign*.006,bow*.25,bow])*math.sin(math.pi*t)
  center.append(p+v*t+bend)
 start=len(out.f);out.tube(center,[r*1.17,r*1.21,r*.83,r*.67,r*.82,r*1.25,r*1.15],jj,'bone',7,ellipse=.82)
 out.a.projector.apply(out,start,region)
def bone_plate(out,contour,x,depth,joint,region,sign):
 # Rounded side plate: closed slab with bevel and central outward ridge.
 start=len(out.f);center=np.mean(np.asarray(contour),axis=0);rows=[]
 for offset,fac in [(0,.86),(depth*.52,1),(depth,.85)]:
  ring=[]
  for y,z in contour:
   q=center+(np.array([y,z])-center)*fac
   ring.append(out.vert((sign*(x+offset),q[0],q[1]),unit([sign,0,0]),out.a.sw['bone'],joint))
  rows.append(ring)
 for k in range(2):
  for i in range(len(contour)):out.quad(rows[k][i],rows[k][(i+1)%len(contour)],rows[k+1][(i+1)%len(contour)],rows[k+1][i])
 for k,off,norm in [(0,0,-sign),(2,depth+.013,sign)]:
  c=out.vert((sign*(x+off),center[0],center[1]),[norm,0,0],out.a.sw['bone'],joint)
  for i in range(len(contour)):out.triangle(c,rows[k][i],rows[k][(i+1)%len(contour)])
 out.a.projector.apply(out,start,region)
def pelvis_ring(out,s,start):
 # Original hip has a large source-visible oval opening, represented with
 # actual hollow ring rather than pale solid sphere.
 pts=[(s*.145,1.45,-.69),(s*.181,1.50,-.54),(s*.185,1.46,-.40),(s*.203,1.36,-.42),(s*.204,1.25,-.53),(s*.181,1.26,-.68),(s*.15,1.34,-.78),(s*.145,1.45,-.69)]
 k=len(out.f);out.tube(pts,[.046,.055,.043,.043,.068,.052,.045,.046],start,'bone',8,ellipse=.8);out.a.projector.apply(out,k,'pelvis')
