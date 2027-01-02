"""Extract the original, visually inspected grid cells into mobile card-art textures."""
from PIL import Image
from pathlib import Path
import hashlib,json
ROOT=Path(__file__).resolve().parent.parent
sheets={
'human': (5,['shield','spear','archer','sword','priest','standard','cavalry','royal','paladin','leon']),
'undead':(5,['bones','bone_shield','zombie','bone_archer','ghoul','soul','necromancer','knight','lich','morden']),
'spells':(3,['bless','order','fire','cleanse','revive','mist'])}
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
receipt={'source':'Original project card art generated with ChatGPT image generation; exact model/provider receipt unavailable. No existing third-party game asset used.','sheets':{},'cards':{},'visual_status':'2D card-art direction approved by owner; individual art draft and 3D appearance matching remain separate.'}
for name,(cols,ids) in sheets.items():
 p=ROOT/'art/card_art_source'/f'{name}.png';img=Image.open(p).convert('RGB');w,h=img.size;assert len(ids)==cols*2
 receipt['sheets'][name]={'sha256':sha(p),'size':[w,h],'column_count':cols,'row_count':2}
 for i,id in enumerate(ids):
  x=i%cols;y=i//cols
  # trim 2-pixel generated atlas border. No color edits or synthesized pixels.
  box=(round(x*w/cols)+2,round(y*h/2)+2,round((x+1)*w/cols)-2,round((y+1)*h/2)-2)
  tile=img.crop(box)
  # Preserve complete subject cell, use source aspect. CardTile uses KEEP_ASPECT_COVERED.
  # Unit source nearly 2:3, spell source square; max height 480 and width 480.
  tile.thumbnail((480,480),Image.Resampling.LANCZOS)
  out=ROOT/'assets/card_art'/f'{id}.webp';tile.save(out,'WEBP',quality=88,method=6)
  receipt['cards'][id]={'sheet':name,'cell':[x,y],'source_box':list(box),'size':list(tile.size),'sha256':sha(out),'bytes':out.stat().st_size}
assert len(receipt['cards'])==26
(ROOT/'art/card_art_source/manifest.json').write_text(json.dumps(receipt,indent=2,ensure_ascii=False)+'\n')
print('cards',len(receipt['cards']),'bytes',sum(x['bytes']for x in receipt['cards'].values()))
