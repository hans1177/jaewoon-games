#!/usr/bin/env python3
"""Source-specific closed mallard revision using the existing compact/Eider maker.
Original folded side/front and spread dorsal are exact. No old mesh rebake,
no active model overwrite, no visual or gameplay approval."""
import argparse,json
from pathlib import Path
from birds import compact_galliform_source as core
from birds import raptor_family_source as common
from birds.eider_family_source import Eider
sha=common.sha
class Mallard(Eider):
 def body(self,out):
  # This exact source already has folded wings in both standing panels;
  # unlike eider's open side/front no inferred wing silhouette clipping.
  core.Bird.body(self,out)
 def pose(self,clip,t):
  tr,qs=super().pose(clip,t)
  # Exact spread dorsal source shows the extended mallard neck ahead of
  # the torso, unlike the upright standing side/front. Keep the observed
  # standing rig and use a bounded in-flight articulation, never a stretch.
  if clip in ("Fly_Flap","Fly_Glide","Fly_Takeoff","Flee_Start","Fly_Land"):
   deploy=1.0 if clip in ("Fly_Flap","Fly_Glide") else (core.mathrig.smooth(t) if clip in ("Fly_Takeoff","Flee_Start") else 1.0-core.mathrig.smooth(t))
   qs["neck"]=core.q((1,0,0),62.0*deploy)
   qs["head"]=core.q((1,0,0),-62.0*deploy)
  return tr,qs
 def limbs(self):
  super().limbs()
  self.parts=[("observed broad tapered mallard bill",*p[1:]) if p[0]=="observed broad tapered eider bill" else p for p in self.parts]

def produce(ref,profile,out,lod):
 d=json.loads(Path(profile).read_text());p=d["profiles"]["wildduck"]
 if d["schema"]!="sea-ledger-wildduck-closed-revision-profile-v1" or p["runtime_species"]!="wildduck" or p["visual_approval"] is not False or p["production_activation"] is not False:raise ValueError("exact mallard revision profile required")
 v=common.views(ref,p);out.mkdir(parents=True,exist_ok=False);b=Mallard(v,p,lod);b.body(out);b.limbs();b.wings(out)
 old=core.CLIPS;core.CLIPS={**old,"Idle":(2.4,True),"Walk":(1.2,True),"Run":(.84,True),"Peck":(1.,False),"Fly_Takeoff":(1.1,False),"Fly_Flap":(p["flight_flap_seconds"],True),"Fly_Glide":(2.4,True),"Fly_Land":(1.15,False),"Flee_Start":(1.05,False)}
 try:r=b.write(out,lod)
 finally:core.CLIPS=old
 receipt={"schema":"sea-ledger-wildduck-closed-revision-candidate-v1","species":"wildduck","source_sha256":sha(ref),"profile_sha256":sha(profile),"source_panels":p["component_bounds"],"prior_candidate_sha256":p["prior_candidate_sha256"],"prior_registration_proof_sha256":p["prior_registration_proof_sha256"],"prior_visual_receipt_sha256":p["prior_visual_receipt_sha256"],"lod":lod,**r,"webbed_digits":3,"source_limit":p["source_limit"],"visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"REVIEW_HOLD"}
 (out/"receipt.json").write_text(json.dumps(receipt,indent=2)+"\n");return receipt
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--profile",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);x=a.parse_args();print(json.dumps(produce(x.reference,x.profile,x.output,x.lod)))
