# 파일명: make_palettes.py — 스킨 의상·장신구 v2 glb 의 재질 색을 Roblox 가져오기 후 원색 복원용 표로 만든다.
import json,struct,sys,glob,os
from pathlib import Path
def load(p):
  b=open(p,'rb').read();l=struct.unpack('<I',b[12:16])[0];return json.loads(b[20:20+l])
def srgb(c): return round(255*((1.055*c**(1/2.4)-0.055) if c>0.0031308 else 12.92*c))
# Registered west palettes are pinned by exact id & source hash; never alias
# a new/unknown ID to the previous generation's colors.
snapshot=json.loads(Path(__file__).with_name('registered-west-palettes.json').read_text(encoding='utf-8'))
out={key:entry['colors'] for key,entry in snapshot['entries'].items()}
for path,key in [(a,b) for a,b in (x.split('=',1) for x in sys.argv[1:])]:
  j=load(path); cols={}
  for n in j['nodes']:
    if 'mesh' not in n: continue
    m=j['meshes'][n['mesh']]; p=m['primitives'][0]
    if 'material' not in p: continue
    f=j['materials'][p['material']].get('pbrMetallicRoughness',{}).get('baseColorFactor',[1,1,1,1])
    rgb=[srgb(x) for x in f[:3]]
    for nm in {n.get('name',''),m.get('name','')}:
      if nm: cols[nm.lower()]=rgb
  if key in snapshot['entries']: raise ValueError(f'Registered palette is pinned: {key}')
  out[key]=cols
lines=['--!strict','-- 자동 생성(make_palettes.py): 12국 스킨 의상·장신구 v2 원색. 가져오기에서 회색/흰색으로 빠진 조각만 되돌린다.','local P: { [string]: { [string]: { number } } } = {']
for k in sorted(out):
  lines.append(f'\t{k} = {{')
  for nm in sorted(out[k]):
    r,g,b=out[k][nm]; lines.append(f'\t\t[{json.dumps(nm,ensure_ascii=False)}] = {{ {r}, {g}, {b} }},')
  lines.append('\t},')
lines+=['}','return P','']
sys.stdout.write('\n'.join(lines))
