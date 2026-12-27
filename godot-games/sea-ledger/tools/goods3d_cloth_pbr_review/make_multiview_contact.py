#!/usr/bin/env python3
"""Manual producer review contact; never modifies source models or assigns quality score."""
import json,sys
from pathlib import Path
from PIL import Image,ImageDraw
manifest=Path(sys.argv[1]);out=Path(sys.argv[2]);r=json.loads(manifest.read_text())
assert r.get('review_state')=='NEEDS_VISUAL_REVIEW' and not r.get('auto_score')
rows=r['rows'];assert 1<=len(rows)<=12 and r['failure_count']==0
assert not out.exists(), 'Choose a new output filename'
views=('front','left','rear','right');tile=384;step=414
contact=Image.new('RGB',(4*tile,len(rows)*step),(191,174,149));d=ImageDraw.Draw(contact)
for y,row in enumerate(rows):
 for x,view in enumerate(views):
  ent=row['views'][view];name=ent['file'];assert Path(name).name==name
  im=Image.open(manifest.parent/name).convert('RGBA');assert list(im.size)==ent['size']
  assert im.getchannel('A').getbbox()
  q=im.resize((tile,tile),Image.Resampling.LANCZOS);contact.paste(q,(x*tile,y*step),q)
  d.text((x*tile+12,y*step+389),f"{row['index']} {view} / {row['source_name'][:30]}",fill=(41,29,21))
contact.save(out)
