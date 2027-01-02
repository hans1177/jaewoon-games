"""Actual source-projected openings, true ring/bail apertures and connection distances."""
import json,sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from jewelry_relief_profile import geometry,source_masks,FRAME
from feather_depth_check import intervals
def check(path,source,old,proof,res=240):
 raw=Path(path).read_bytes();P,T,j=geometry(raw);P0,_,_=geometry(Path(old).read_bytes());s=proof["scale_m_per_source_pixel"];cx,cy,cz=(P0.min(0)+P0.max(0))*.5;bottom=float(P0[:,1].min())
 parts={};base=0
 for m in j["meshes"]:
  n=sum(j["accessors"][p["attributes"]["POSITION"]]["count"] for p in m["primitives"]);parts[m["name"]]=(P[base:base+n],T[np.all((T>=base)&(T<base+n),1)]-base);base+=n
 if set(parts)!=set(proof["part_names"]):raise ValueError("exact source parts changed")
 a=np.asarray(Image.open(source).convert("RGB"));mask,_,_=source_masks(a);F,Q=parts["pendant_open_filigree"];x,y,X,Y=FRAME;xy=np.c_[700-(F[:,2]-cz)/s-x,765-(F[:,1]-bottom)/s-y]
 im=Image.new("1",(X-x,Y-y));draw=ImageDraw.Draw(im)
 for tri in Q:draw.polygon([tuple(xy[k]) for k in tri],fill=1)
 pred=np.asarray(im);iou=float(np.logical_and(mask,pred).sum()/np.logical_or(mask,pred).sum());holes=nd.binary_fill_holes(mask)&~mask;l,k=nd.label(holes);counts=np.bincount(l.ravel());rows=[]
 for i,n in enumerate(counts):
  if i==0 or n<25:continue
  h=l==i;yy,xx=np.unravel_index(np.argmax(nd.distance_transform_edt(h)),h.shape);rows.append({"source_hole_pixels":int(n),"open_fraction":float(np.logical_and(h,~pred).sum()/n),"center_open":bool(not pred[yy,xx])})
 # Projection ray test of actual full ring and bail on source-appropriate plane.
 def ray_hit(points,tri,point,axis):
  oth=[q for q in range(3) if q!=axis];a=points[tri[:,0]][:,oth];b=points[tri[:,1]][:,oth]-a;c=points[tri[:,2]][:,oth]-a;q=np.asarray(point)[oth]-a;D=b[:,0]*c[:,1]-b[:,1]*c[:,0];v=abs(D)>1e-14;D=np.where(v,D,1);u=(q[:,0]*c[:,1]-q[:,1]*c[:,0])/D;t=(b[:,0]*q[:,1]-b[:,1]*q[:,0])/D
  return bool(np.any(v&(u>=0)&(t>=0)&(u+t<=1)))
 def w(x,y,d=0):return np.array([cx+d*s,bottom+(765-y)*s,cz+(700-x)*s])
 ringparts=[v for k,v in parts.items() if k.startswith("ring_")];ringhits=[]
 for x in np.linspace(817,857,5):
  for y in np.linspace(665,695,5):ringhits.append(any(ray_hit(p,t,w(x,y),0) for p,t in ringparts))
 bailp,bailt=parts["pendant_bail_true_side_aperture"];bailhits=[]
 for d in np.linspace(-12,12,5):
  for y in np.linspace(253,293,5):bailhits.append(ray_hit(bailp,bailt,w(620,y,d),2))
 # Actual nearest authored surface vertices for intended touching/linked
 # ornament groups. This is a conservative proximity bound, not mechanical interlocking.
 links=[("pendant_bail_true_side_aperture","pendant_upper_connector"),("pendant_upper_connector","pendant_open_filigree"),("pendant_blue_setting_rim","pendant_open_filigree"),("pendant_blue_ornamental_stone","pendant_blue_setting_rim"),("ring_band_true_aperture","ring_head_source_relief"),("ring_blue_setting_rim","ring_head_source_relief"),("ring_blue_ornamental_stone","ring_blue_setting_rim")]
 for q in ("left","right","center"):
  links.append(("pendant_"+q+"_link","pendant_open_filigree"))
 for q in ("left","right"):
  links.extend(((q+"_drop_cap","pendant_"+q+"_link"),(q+"_drop",q+"_drop_cap")))
 links.extend((("middle_drop_cap","pendant_center_link"),("middle_drop","middle_drop_cap")))
 for q in ("flower_top","flower_left","flower_right","flower_bottom"):links.append((q,"pendant_open_filigree"))
 for i in range(1,5):links.append(("ring_observed_white_bead_"+str(i),"ring_head_source_relief"))
 gaps=[]
 for A,B in links:
  pa=parts[A][0];pb=parts[B][0];nearest=float(cKDTree(pb).query(pa,k=1)[0].min());gaps.append({"parts":[A,B],"nearest_actual_vertex_gap_m":nearest})
 def joined(names):
  points=[];tri=[];b=0
  for k in names:
   p,t=parts[k];points.append(p);tri.append(t+b);b+=len(p)
  return np.concatenate(points),np.concatenate(tri)
 pa,ta=joined([k for k in parts if not k.startswith("ring_")]);pb,tb=joined([k for k in parts if k.startswith("ring_")]);ext=(P[:,1:].min(0),P[:,1:].max(0));a0,a1=intervals(pa,ta,ext,res);b0,b1=intervals(pb,tb,ext,res);both=np.isfinite(a0)&np.isfinite(b0);d=np.maximum(a0[both]-b1[both],b0[both]-a1[both])
 return {"frame_iou":iou,"source_holes":rows,"source_holes_center_open":sum(q["center_open"] for q in rows),"source_holes_majority_open":sum(q["open_fraction"]>.5 for q in rows),"ring_aperture_open_rays":25-sum(ringhits),"bail_aperture_open_rays":25-sum(bailhits),"connection_nearest_vertex_gaps":gaps,"pendant_ring_broad_overlap_samples":int(both.sum()),"pendant_ring_sampled_overlap_count":int((d<0).sum()),"note":"Actual source frame projection, actual aperture rays and nearest-vertex proximity only. Hidden relief and links are inferred; no physical jewelry fit, continuous collision, or visual approval."}
if __name__=="__main__":
 m=json.load(open(sys.argv[4]));row=next(r for r in m["rows"] if r["lod"]==sys.argv[5]);print(json.dumps(check(sys.argv[1],sys.argv[2],sys.argv[3],row["source_geometry"])))
