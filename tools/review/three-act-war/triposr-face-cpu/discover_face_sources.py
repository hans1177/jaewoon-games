#!/usr/bin/env python3
"""Exact shield face source discovery. Optional supplements are not auto-approved or routed."""
import hashlib,json,argparse
from pathlib import Path
SPECS={
 'primary':('shield_face_neutral_reference.png','92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd',True),
 'opposite':('shield_face_opposite_profile_reference.png','37d3eff986a6b8f531e7193e6a55f484e0380ddaabc624c809c1e1291c43ea68',True),
 'front_material':('shield_face_front_material_reference.png','9044801aef18f38fbfcb2c577b62f520a3959159b2974102aeb13c007c1d98eb',False),
 'side_material':('shield_face_side_material_reference.png','39f119d1961cde584f9c24c909e821ebe6641d6988c5febbb32029ddaeb12762',False),
}
def sha(p):
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def discover(root):
    root=Path(root).resolve();sources={};required_ok=True;optional=[];hold=[]
    for role,(name,expected,required) in SPECS.items():
        p=root/name
        if not p.is_file():status='MISSING'
        elif sha(p)!=expected:status='HASH_MISMATCH'
        else:status='EXACT_REQUIRED' if required else 'EXACT_SUPPLEMENT_REVIEW_ONLY'
        sources[role]={'name':name,'path':str(p.resolve()),'expected_sha256':expected,'status':status,'required':required}
        if required and status!='EXACT_REQUIRED':required_ok=False;hold.append(role)
        if not required and status=='EXACT_SUPPLEMENT_REVIEW_ONLY':optional.append(role)
    return {'status':'READY_REQUIRED_SOURCES' if required_ok else 'HOLD_REQUIRED_SOURCE','sources':sources,'available_material_supplements':optional,'required_blockers':hold,'material_auto_routed':False,'visual_approval':False,'game_registration':False}
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('source_root',type=Path);a=p.parse_args();r=discover(a.source_root);print(json.dumps(r,indent=2));raise SystemExit(0 if r['status']=='READY_REQUIRED_SOURCES' else 2)
