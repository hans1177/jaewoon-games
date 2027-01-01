#!/usr/bin/env python3
"""Optional Linux CPU crowd review runner: one fresh Godot child, no render claims."""
import argparse, hashlib, json, pathlib, resource, subprocess, time

ENGINE_SHA256="6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd"
def digest(path):
    with open(path,"rb") as f:
        return hashlib.file_digest(f,"sha256").hexdigest()

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--godot",type=pathlib.Path,required=True)
    ap.add_argument("--bones",type=pathlib.Path,required=True)
    ap.add_argument("--shield",type=pathlib.Path,required=True)
    ap.add_argument("--units",type=int,choices=[60,80],required=True)
    ap.add_argument("--out",type=pathlib.Path,help="optional new JSON receipt outside source tree; never overwrites")
    a=ap.parse_args()
    if digest(a.godot)!=ENGINE_SHA256:
        ap.error("use the exact observed official Linux Godot 4.3 binary")
    root=pathlib.Path(__file__).resolve().parent
    cmd=[str(a.godot.resolve()),"--headless","--path",str(root),"-s","crowd_review.gd","--",str(a.bones.resolve()),str(a.shield.resolve()),str(a.units)]
    start=time.perf_counter()
    p=subprocess.run(cmd,capture_output=True,text=True,timeout=45)
    elapsed=time.perf_counter()-start
    ru=resource.getrusage(resource.RUSAGE_CHILDREN)
    if p.returncode:
        raise SystemExit(f"native HOLD exit={p.returncode}: {p.stdout[-2000:]} {p.stderr[-2000:]}")
    rows=[line.removeprefix("CROWD_REVIEW_JSON ") for line in p.stdout.splitlines() if line.startswith("CROWD_REVIEW_JSON ")]
    if len(rows)!=1:
        raise SystemExit("native HOLD: expected one exact scene-tree receipt")
    result=json.loads(rows[0])
    if result["status"]!="REVIEW_CPU_SCENE_TREE_ONLY" or result["units"]!=a.units:
        raise SystemExit("native HOLD: receipt mismatch")
    result["runner"]={"wall_seconds":elapsed,"cpu_user_seconds":ru.ru_utime,"cpu_system_seconds":ru.ru_stime,
                      "peak_child_rss_kib_linux":ru.ru_maxrss,"godot_binary_sha256":ENGINE_SHA256,
                      "stderr":p.stderr,"measurement_scope":"one subprocess, includes import and cleanup; no raster or real GPU/mobile FPS"}
    result["script_sha256"]=digest(root/"crowd_review.gd")
    result["project_sha256"]=digest(root/"project.godot")
    output=json.dumps(result,indent=2,sort_keys=True)+"\n"
    if a.out:
        with a.out.open("x") as f:
            f.write(output)
    print(output,end="")
if __name__=="__main__":
    main()
