#!/usr/bin/env python3
"""Create disposable trade combination fixture from exact verified life-runtime source.
No original project, asset, runtime, save or release mutation.
"""
import argparse,hashlib,shutil,subprocess
from pathlib import Path
EXPECTED={"scripts/market_ui.gd":"77f9002fae6c4beaafb5d7a302181a967dbe7dea","scripts/life_ui_theme.gd":"44783e6ef4833b0e01d2118cf7680dedb9b282f6","scripts/ui_skin.gd":"f9294998e5580fa578459b891247f4355acf4677","assets/goods3d_glb/salt.glb":"2520d87513838647389616df655d78277ad0b9da","assets/goods3d_glb/sugar.glb":"ff66de14bbdaad845e98cbaec90eedb5b98ad9de"}
def blob(p):
 b=p.read_bytes();return hashlib.sha1(f"blob {len(b)}\0".encode()+b).hexdigest()
p=argparse.ArgumentParser();p.add_argument("source_project",type=Path);p.add_argument("new_fixture",type=Path);a=p.parse_args();src=a.source_project.resolve();dst=a.new_fixture.resolve()
if dst.exists() or src==dst or src in dst.parents:raise SystemExit("Refuse existing or nested output")
for f,h in EXPECTED.items():
 if not (src/f).is_file() or blob(src/f)!=h:raise SystemExit("SOURCE_DRIFT_HOLD "+f)
dst.mkdir()
for d in ["scripts","data","i18n","store","scenes","shaders","assets/ui","assets/fonts","assets/goods","assets/goods3d","assets/goods3d_ai","assets/goods3d_glb","assets/env"]:
 shutil.copytree(src/d,dst/d,ignore=shutil.ignore_patterns(".godot","__pycache__"))
for f in ["project.godot","asset_manifest.json","ASSET_SOURCES.md"]:shutil.copy2(src/f,dst/f)
(dst/"assets/sfx").mkdir(exist_ok=True);(dst/"ui_bench_results").mkdir()
here=Path(__file__).resolve().parent
shutil.copy2(here/"trade_ui_theme.gd",dst/"scripts/trade_ui_theme.gd")
shutil.copy2(here/"combination_probe.gd",dst/"trade_ui_bench.gd")
subprocess.run(["patch","--batch","--forward",str(dst/"scripts/market_ui.gd")],input=(here/"fixture_market.patch").read_bytes(),check=True)
print("FIXTURE_READY",dst,"fixture-only prototype flags, original game unchanged")
