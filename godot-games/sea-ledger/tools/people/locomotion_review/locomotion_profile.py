#!/usr/bin/env python3
"""Calibrate contact phase ranges from actual native humanoid joint samples."""
import argparse,hashlib,json,math
from pathlib import Path

def clip_weights(rows,side,duration,speed):
    n=len(rows)-1
    if n!=120 or duration<=0 or speed<=0:raise ValueError("expected native 120-step locomotion samples")
    f=[r["foot_"+side] for r in rows[:-1]];b=[r["ball_"+side] for r in rows[:-1]]
    if not all(math.isfinite(float(x)) for q in f+b for x in q):raise ValueError("nonfinite native pose")
    lo=min(q[1] for q in f);hi=max(q[1] for q in f)
    dt=duration/n;contact=[]
    for i in range(n):
        vz=(f[(i+1)%n][2]-f[(i-1)%n][2])/(2*dt)
        contact.append(abs(vz+speed)<max(.20,.25*speed) and f[i][1]<lo+.40*(hi-lo))
    weight=[sum(contact[(i+j)%n] for j in range(-2,3))/5 for i in range(n)]
    return {"weight":weight,"contact_fraction":sum(contact)/n,"ankle_y_range":[lo,hi],
            "ball_y_range":[min(q[1] for q in b),max(q[1] for q in b)]}
def transfer(source,target,src_weights,dst_weights):
    n=120;a=source["rows"][:-1];b=target["rows"][:-1]
    points={"foot_l":1.0,"foot_r":1.0,"ball_l":.45,"ball_r":.45,"calf_l":.25,"calf_r":.25,"pelvis":.20}
    table=[]
    for i in range(n):
        def cost(k):
            distance=sum(w*sum((a[i][name][d]-b[k][name][d])**2 for d in range(3)) for name,w in points.items())
            support=sum((src_weights[side]["weight"][i]-dst_weights[side]["weight"][k])**2 for side in ("left","right"))
            phase_dist=min(abs(i-k),n-abs(i-k))/n
            return distance+.12*support+.008*phase_dist*phase_dist
        k=min(range(n),key=cost);table.append(k/n)
    return table
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--native-samples",type=Path,required=True);p.add_argument("--out",type=Path,required=True)
    a=p.parse_args();raw=a.native_samples.read_bytes();j=json.loads(raw)
    out={"schema":"sea-ledger-native-human-contact-profile-v1","source_sha256":hashlib.sha256(raw).hexdigest(),
         "source_scope":"actual native joint samples, ankle/ball contact proxies not shoe sole force",
         "native_source_metadata":j.get("_meta",{}),"sexes":{}}
    for sex in ("m","f"):
        data={}
        for clip in ("walk","run"):
            q=j[sex+"_"+clip];rows=q["rows"]
            data[clip]={"dur":q["dur"],"speed":q["speed"],"left":clip_weights(rows,"l",q["dur"],q["speed"]),"right":clip_weights(rows,"r",q["dur"],q["speed"])}
        for old,new in (("walk","run"),("run","walk")):
            data[old+"_to_"+new]=transfer(j[sex+"_"+old],j[sex+"_"+new],data[old],data[new])
        out["sexes"][sex]=data
    if a.out.exists():raise SystemExit("new review profile output required")
    a.out.write_text(json.dumps(out,separators=(",",":"))+"\n")
if __name__=="__main__":main()
