#!/usr/bin/env python3
"""Prepare a new isolated Godot review copy; never alter source project or activate live motion."""
import argparse,hashlib,json,shutil,subprocess,sys
from pathlib import Path
HERE=Path(__file__).resolve().parent
def blob(p):
    data=p.read_bytes();return hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()
EXPECTED={
 "assets/people/human_m.glb":"8c4c5315a13498b591b8ce2ca5f348bae2566304",
 "assets/people/human_f.glb":"2b7e3ff5c5d743969c423d7745b479117c9f2201",
 "scripts/body_layer.gd":"aa0fc8925309ded85a84efbae41be133e37bfa73",
 "scripts/human.gd":"598a22203ba62a7398a35046b8e3cb65031cee10"
}
def patch(s,old,new):
    if s.count(old)!=1:raise ValueError("source anchor missing/ambiguous: HOLD")
    return s.replace(old,new)
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--source",type=Path,required=True,help="local native Godot project or isolated compatible fixture")
    p.add_argument("--out",type=Path,required=True,help="new isolated external project directory")
    p.add_argument("--godot",type=Path,required=True,help="installed local Godot4.3 executable")
    a=p.parse_args();src=a.source.resolve();dest=a.out.resolve();g=a.godot.resolve()
    if dest.exists() or dest.is_relative_to(src) or src.is_relative_to(dest):raise SystemExit("HOLD: separate new output directory required")
    if not g.is_file() or not (src/"project.godot").is_file():raise SystemExit("HOLD: source/Godot unavailable")
    for path,want in EXPECTED.items():
        if not (src/path).is_file() or blob(src/path)!=want:raise SystemExit("HOLD: exact reviewed source blob required: "+path)
    version=subprocess.check_output([str(g),"--version"],text=True,timeout=15)
    if not version.startswith("4.3"):raise SystemExit("HOLD: Godot 4.3 required")
    dest.mkdir(parents=True)
    # Read-only source input. Copy, never symlink the actual source files into importer.
    for folder in ("assets","data","scripts","shaders"):
        if (src/folder).exists():
            if any(q.is_symlink() for q in (src/folder).rglob("*")):raise SystemExit("HOLD: source symlinks need independent fixture copy")
            shutil.copytree(src/folder,dest/folder)
    # Minimal isolated project; no real game main/autoload or save writes.
    (dest/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Native contact review only"\n[display]\nwindow/size/viewport_width=900\nwindow/size/viewport_height=720\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    for name in ("gait_probe.gd","contact_probe.gd","visual_probe.gd"):
        shutil.copyfile(HERE/name,dest/name)
    shutil.copyfile(HERE/"locomotion_contact.gd",dest/"scripts/locomotion_contact.gd")
    def run(args,name):
        with (dest/name).open("w",encoding="utf-8") as log:
            r=subprocess.run(args,stdout=log,stderr=subprocess.STDOUT,timeout=900,check=False)
        if r.returncode!=0 or "SCRIPT ERROR" in (dest/name).read_text(errors="replace"):raise SystemExit("HOLD: actual native run failed; inspect "+name)
    run([str(g),"--headless","--editor","--path",str(dest),"--import"],"import.log")
    run([str(g),"--headless","--path",str(dest),"--script","gait_probe.gd"],"gait_raw.log")
    profile=dest/"data/human_contact_profile.json"
    run([sys.executable,str(HERE/"locomotion_profile.py"),"--native-samples",str(dest/"gait_raw.json"),"--out",str(profile)],"profile.log")
    p=dest/"scripts/body_layer.gd";s=p.read_text()
    s=patch(s,"var rest := {}","var rest := {}\nconst Contact=preload(\"res://scripts/locomotion_contact.gd\")\nvar contact: Contact\nvar contact_enabled:=false # isolated review fixture, never auto production")
    s=patch(s,"t = randf() * 10.0","t = randf() * 10.0\n\tcontact=Contact.new(man)")
    s=patch(s,"func _legs(d: float) -> void:\n\tvar pb","func _legs(d: float) -> void:\n\tif contact_enabled:contact.frame(d)\n\tvar pb")
    s=patch(s,"var goal := fo.origin + Vector3(0, lift[i] * on, 0)\n\t\t_leg","var goal := fo.origin + Vector3(0, lift[i] * on, 0)\n\t\tif contact_enabled:goal=contact.correct(i,goal)\n\t\t_leg")
    p.write_text(s)
    p=dest/"scripts/human.gd";s=p.read_text()
    old='\tif _state in ["walk", "run", "sprint"] and _state != s: ph = anim.current_animation_position / maxf(0.01, anim.current_animation_length)\n\tplay(s, 0.3)'
    new='\tif _state in ["walk", "run", "sprint"] and _state != s: ph = anim.current_animation_position / maxf(0.01, anim.current_animation_length)\n\tif ph>=0.0 and body and body.get("contact_enabled")==true and _state in ["walk","run"] and s in ["walk","run"]:\n\t\tph=body.contact.transfer_phase(_state,s,ph)\n\tplay(s, 0.3)'
    p.write_text(patch(s,old,new))
    run([str(g),"--headless","--path",str(dest),"--script","contact_probe.gd"],"contact_probe.log")
    run([sys.executable,str(HERE/"measure_contact.py"),"--poses",str(dest/"contact_probe.json"),"--profile",str(profile),"--out",str(dest/"review_receipt.json")],"measure.log")
    if any(blob(src/path)!=want for path,want in EXPECTED.items()):raise SystemExit("HOLD: original source changed during review")
    print((dest/"review_receipt.json").read_text())
if __name__=="__main__":main()
