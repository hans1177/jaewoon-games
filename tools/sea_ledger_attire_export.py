"""Export only the original NationAttire static colors and job-class mapping.
No Roblox assets or headwear mesh keys are transferred; visual-only.
"""
import argparse,hashlib,json,re
from pathlib import Path
p=argparse.ArgumentParser()
p.add_argument('--source',type=Path,required=True)
p.add_argument('--output',type=Path,required=True)
a=p.parse_args()
raw=a.source.read_bytes()
text=raw.decode()
start=text.index('N.Palette = {')
end=text.index('-- 섬 영토는 본국 팔레트를 쓴다.',start)
clip=text[start:end]
colors={}
nation=cls=None
for line in clip.splitlines():
 m=re.fullmatch(r'\t([a-z_]+) = \{',line)
 if m:
  nation=m[1]; colors[nation]={};continue
 m=re.fullmatch(r'\t\t(commoner|merchant|elite) = \{',line)
 if m:
  cls=m[1];colors[nation][cls]={};continue
 m=re.fullmatch(r'\t\t\t([mf]) = \{ outer = \{ (.*?) \}, lower = \{ (.*?) \}, hat = "([^"]+)", hatColors = \{ (.*?) \} \},',line)
 if m:
  sex,outer,lower,hat,hats=m.groups()
  def values(t):
   result=re.findall(r'"(#[0-9A-F]{6})"',t)
   if not result or ', '.join('"'+v+'"' for v in result)!=t:
    raise ValueError('Malformed color row')
   return result
  colors[nation][cls][sex]={'outer':values(outer),'lower':values(lower),'hat':hat,'hatColors':values(hats)}
expected={'england','netherlands','france','portugal','spain','venice','sweden','denmark','ottoman','swahili','malabar','china','korea','japan','new_spain'}
assert set(colors)==expected and all(set(t)=={'commoner','merchant','elite'} and all(set(x)=={'m','f'} for x in t.values()) for t in colors.values()), 'Incomplete palette'
def jobtable(name):
 m=re.search(r'local '+name+r' = \{ ([^\n]+) \}',text)
 if not m:raise ValueError(name)
 return [key for key in re.findall(r'(\w+) = true',m[1])]
def aliastable():
 m=re.search(r'N\.ALIAS = \{ ([^\n]+) \}',text)
 return dict(re.findall(r'(\w+) = "(\w+)"',m[1]))
# The hash formula, substring rules and no-mesh policy are intentionally exact for this source edition.
for fragment in ['string.find(p, "royal", 1, true)','string.find(p, "official", 1, true)','string.find(p, "merchant", 1, true)','(h // 7) % #row.outer','(h // 11) % #row.lower','(h // 17) % #row.hatColors']:
 if fragment not in text:raise ValueError('Source logic has changed; inspect before exporting: '+fragment)
result={'schemaVersion':1,'referenceYear':1517,'sourcePath':'roblox-games/mare-essentia/src/ReplicatedStorage/Shared/NationAttire.luau','sourceSHA256':hashlib.sha256(raw).hexdigest(),'sourceGitBlob':hashlib.sha1(f'blob {len(raw)}\0'.encode()+raw).hexdigest(),'scope':'Original color palette and class mapping only; hat labels are category hints not approved assets. No source meshes, hair/headwear IDs or historical rights. Especially new_spain palette is a visual source, not authority for Havana ethnic/hair identity.','aliases':aliastable(),'eliteJobs':jobtable('ELITE'),'merchantJobs':jobtable('MERCHANT'),'palette':colors}
with a.output.open('x',encoding='utf-8') as f:f.write(json.dumps(result,ensure_ascii=False,indent=2)+'\n')
print('EXPORTED',len(colors),'nations',sum(len(v) for n in colors.values() for v in n.values()),'rows')
