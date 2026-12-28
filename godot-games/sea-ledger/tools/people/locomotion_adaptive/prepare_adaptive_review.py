#!/usr/bin/env python3
"""Replay measured stages on a fresh copy of a compatible prepared locomotion fixture."""
import argparse,hashlib,json,shutil,subprocess,sys
from pathlib import Path
here=Path(__file__).resolve().parent
p=argparse.ArgumentParser(description=__doc__)
p.add_argument("--fixture",type=Path,required=True)
p.add_argument("--out",type=Path,required=True)
p.add_argument("--godot",type=Path,required=True)
a=p.parse_args()
src=a.fixture.resolve();dst=a.out.resolve();g=a.godot.resolve()
if dst.exists() or dst.is_relative_to(src) or src.is_relative_to(dst):
 raise SystemExit("HOLD: new separate output required")
def blob(p):
 d=p.read_bytes();return hashlib.sha1(b"blob "+str(len(d)).encode()+b"\0"+d).hexdigest()
for name,want in {"human_m.glb":"8c4c5315a13498b591b8ce2ca5f348bae2566304","human_f.glb":"2b7e3ff5c5d743969c423d7745b479117c9f2201"}.items():
 if blob(src/"assets/people"/name)!=want:raise SystemExit("HOLD: original rig identity changed")
if not subprocess.check_output([str(g),"--version"],text=True).startswith("4.3"):
 raise SystemExit("HOLD: Godot 4.3 required")
if json.loads((src/"data/human_contact_profile.json").read_text()).get("schema")!="sea-ledger-native-human-contact-profile-v1":
 raise SystemExit("HOLD: prepared V7 profile required")
dst.mkdir(parents=True)
for f in ("assets","data","scripts","shaders"):
 if any(q.is_symlink() for q in (src/f).rglob("*")):raise SystemExit("HOLD: source symlink")
 shutil.copytree(src/f,dst/f)
shutil.copyfile(src/"project.godot",dst/"project.godot")
for name in ("steady_sweep.gd","pelvis_sweep.gd","combined_timing.gd","transition_sweep.gd","transition_guard_sweep.gd","transition_steady_only.gd"):
 shutil.copyfile(here/name,dst/name)
def patch(path,old,new):
 p=dst/path;s=p.read_text()
 if s.count(old)!=1:raise SystemExit("HOLD: incompatible prepared source "+path)
 p.write_text(s.replace(old,new))
def install(name):shutil.copyfile(here/name,dst/"scripts/locomotion_contact.gd")
def run(label,args):
 with (dst/(label+".log")).open("w") as log:
  r=subprocess.run(args,stdout=log,stderr=subprocess.STDOUT,timeout=900)
 if r.returncode or "SCRIPT ERROR" in (dst/(label+".log")).read_text():raise SystemExit("HOLD "+label)
def native(label,script):run(label,[str(g),"--headless","--path",str(dst),"--script",script])
def tool(label,script,args):run(label,[sys.executable,str(here/script),*map(str,args)])
patch("scripts/body_layer.gd","var contact_enabled:=false # isolated review fixture, never auto production","var contact_enabled:=false # isolated review fixture, never auto production\nvar phase_enabled:=false")
patch("scripts/human.gd",'body.get("contact_enabled")==true','body.get("phase_enabled")==true')
install("steady_contact.gd")
run("import",[str(g),"--headless","--editor","--path",str(dst),"--import"])
native("steady","steady_sweep.gd")
install("pelvis_contact.gd")
patch("scripts/body_layer.gd","pp += sway * on","pp += sway * on\n\tif contact_enabled:pp+=contact.support_shift(hold,pb)")
native("pelvis","pelvis_sweep.gd")
for f in ("selected_profile.json","transition_guard.json"):
 if (dst/"data"/f).exists():raise SystemExit("HOLD: unmodified V7 fixture required")
tool("select","select_profile.py",["--steady",dst/"steady_sweep.json","--pelvis",dst/"pelvis_sweep.json","--out",dst/"data/selected_profile.json"])
native("combined_initial","combined_timing.gd")
(dst/"combined_timing.json").rename(dst/"combined_initial.json")
native("transition_initial","transition_sweep.gd")
tool("learn","learn_transition_guard.py",["--actual",dst/"transition_sweep.json","--out",dst/"data/transition_guard.json"])
install("guard_contact.gd")
native("transition_guard","transition_guard_sweep.gd")
install("adaptive_contact.gd")
native("transition_final","transition_steady_only.gd")
native("combined_final","combined_timing.gd")
print("REVIEW ONLY: original phase retained; inspect held-out and visual, never auto-activate")
