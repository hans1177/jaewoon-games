#!/usr/bin/env python3
"""Create disposable exact source fixture for opt-in UI Theme reuse benchmark.
Does not patch original game, release, save, or production resource paths.
"""
import argparse,hashlib,shutil
from pathlib import Path
EXPECTED={
"scripts/ui_skin.gd":"f9294998e5580fa578459b891247f4355acf4677",
"scripts/market_ui.gd":"1f1003c65fc2bb38efcfacb197bfb643af6abbb9",
"scripts/menu_frame.gd":"c41c760441b2da09138cf444294bb3e16a6e9a0e",
"scripts/life.gd":"48997c59b03ccb19168d868eb2f906f22e4d4296",
"scripts/i18n.gd":"12928455d6ddf377cb93717f368e82b9ab5c38a1",
"i18n/ui.csv":"2cda89817fbd5a3b0c49e38a0dac72ff192405b7",
"project.godot":"3a5dc5d5f306f2ecc6a8cdbb168bbf25d7487897",
}
def blob(p):
 b=p.read_bytes();return hashlib.sha1(f"blob {len(b)}\0".encode()+b).hexdigest()
p=argparse.ArgumentParser();p.add_argument("source_project",type=Path);p.add_argument("new_fixture",type=Path);a=p.parse_args()
src=a.source_project.resolve();dst=a.new_fixture.resolve()
if dst.exists() or src==dst or src in dst.parents:raise SystemExit("Refuse existing or nested fixture path")
for f,h in EXPECTED.items():
 if not (src/f).is_file() or blob(src/f)!=h:raise SystemExit("SOURCE_DRIFT_HOLD "+f)
dst.mkdir()
for d in ["scripts","data","i18n","store","scenes","shaders","assets/ui","assets/fonts","assets/goods","assets/goods3d","assets/env"]:
 if not (src/d).is_dir():raise SystemExit("SOURCE_MISSING "+d)
 shutil.copytree(src/d,dst/d,ignore=shutil.ignore_patterns(".godot","__pycache__"))
for f in ["project.godot","asset_manifest.json","ASSET_SOURCES.md"]:
 shutil.copy2(src/f,dst/f)
(dst/"assets/sfx").mkdir(exist_ok=True)
here=Path(__file__).resolve().parent
for f in ["ui_pool_candidate.gd","ui_pool_bench.gd"]:shutil.copy2(here/f,dst/f)
path=dst/"scripts/market_ui.gd";s=path.read_text()
def exact(old,new):
 global s
 if s.count(old)!=1:raise SystemExit("SOURCE_DRIFT_HOLD exact patch anchor")
 s=s.replace(old,new)
exact('var tab := "goods"','var tab := "goods"\nvar _ui_bench_mode := "base"\nvar _ui_bench_pool = preload("res://ui_pool_candidate.gd").new()')
exact('var b := UISkin.button(text, style if enabled else "paper", Vector2(w, 58))','var b := _ui_bench_pool.market_button(text, style if enabled else "paper", Vector2(w, 58)) if tab == "life" and _ui_bench_mode in ["button","both"] else UISkin.button(text, style if enabled else "paper", Vector2(w, 58))')
exact('b.add_theme_font_size_override("font_size", 16)\n\tb.disabled = not enabled','b.set_meta("vibe_scope","action")\n\tb.add_theme_font_size_override("font_size", 16)\n\tb.disabled = not enabled')
old='\tfor st in ["normal", "hover", "pressed", "focus"]:\n\t\tvar f := StyleBoxFlat.new()\n\t\tf.bg_color = Color(1.0, 0.965, 0.86) if on else (Color(1.0, 0.95, 0.82, 0.9) if st == "hover" else Color(0.985, 0.935, 0.80, 0.75))\n\t\tf.border_color = Color(0.80, 0.52, 0.16) if on else Color(0.74, 0.60, 0.38)\n\t\tf.set_border_width_all(3 if on else 1)\n\t\tf.set_corner_radius_all(8)\n\t\tb.add_theme_stylebox_override(st, f)'
exact(old,'\tif tab == "life" and _ui_bench_mode in ["entry","both"]:\n\t\t_ui_bench_pool.market_entry(b,on)\n\telse:\n'+'\n'.join('\t'+q for q in old.split('\n')))
path.write_text(s)
(dst/"ui_bench_results").mkdir()
print("FIXTURE_READY",dst,"only exact scoped life theme routing patched, audio muted; original untouched")
