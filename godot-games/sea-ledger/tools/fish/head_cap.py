"""Reference-landmark closed 3D fish head dome, mouth relief and front/side seam bake."""
import math
import numpy as np
from PIL import Image

def front_coords(x,y,landmarks):
    return landmarks["cx"]+x*1200*landmarks["sx"],landmarks["eye_fy"]+(y-landmarks["eye_sy"])*landmarks["sy"]
def front_uv(x,y,landmarks):
    fx,fy=front_coords(x,y,landmarks)
    l,t,r,b=landmarks["crop"]
    return ((772+np.clip((fx-l)/(r-l),0,1)*247)/1023,(56+np.clip((fy-t)/(b-t),0,1)*399)/511)
def cap_position(r,a,base_x,center,rh,rw,landmarks):
    xx=rw*r*math.sin(a);yy=center-rh*1200*r*math.cos(a)
    front_depth=(base_x-landmarks["nose_x"])/1200
    z=(627-base_x)/1200+front_depth*math.sqrt(max(0.,1-r*r))
    fx,fy=front_coords(xx,yy,landmarks)
    oral_r=math.sqrt(((fx-landmarks["mouth_x"])/landmarks["mouth_w"])**2+((fy-landmarks["mouth_y"])/landmarks["mouth_h"])**2)
    q=float(np.clip((1.03-oral_r)/.39,0,1));q=q*q*(3-2*q)
    # Broad recessed oral floor, rounded lip ring, attenuation at the joined edge.
    fade=math.sqrt(max(0.,1-r*r))
    z-=landmarks["mouth_depth"]*q*fade
    z+=.005*math.exp(-((oral_r-1)/.20)**2)*fade
    return np.array([xx,(310-yy)/1200,z],float)
def blend_front_patch(source,wrap,base_x,xlo,xhi,center,rh,rw,landmarks):
    l,t,r,b=landmarks["crop"]
    yy,xx=np.mgrid[t:b,l:r].astype(float)
    wx=(xx-landmarks["cx"])/(1200*landmarks["sx"])
    sy=landmarks["eye_sy"]+(yy-landmarks["eye_fy"])/landmarks["sy"]
    c=(center-sy)/(rh*1200)
    s=wx/rw
    radial=np.sqrt(c*c+s*s)
    angle=np.mod(np.arctan2(s,c),math.tau)
    ringx=int(np.clip((base_x-xlo)/(xhi-xlo)*(wrap.shape[1]-1),0,wrap.shape[1]-1))
    ringy=np.rint(angle/math.tau*(wrap.shape[0]-1)).astype(int)
    rim=wrap[ringy,ringx]
    mix=np.clip((radial-.76)/.24,0,1);mix=mix*mix*(3-2*mix)
    patch=source[t:b,l:r]*(1-mix[...,None])+rim*mix[...,None]
    return Image.fromarray(np.uint8(np.clip(patch,0,1)*255+.5),"RGB").resize((248,400),Image.Resampling.LANCZOS)
