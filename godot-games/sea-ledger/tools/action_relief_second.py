#!/usr/bin/env python3
"""Original decorative fictional UI glyphs, not functional models or weapon diagrams.
Code-native 2D silhouette/height relief, deterministic weathered brass.
Reference palette measured from existing exact #22400 icons only; no source pixels copied.
"""
from pathlib import Path
import io, math, subprocess, tempfile, hashlib, json, argparse
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter
S=2;N=384
M='fill="#d6d6d6"';D='fill="#888888"';L='fill="#f0f0f0"'
def path(d,fill='#d6d6d6',stroke=None,sw=0,rule='nonzero'):
 return f'<path d="{d}" fill="{fill}" fill-rule="{rule}"'+(f' stroke="{stroke}" stroke-width="{sw}" stroke-linecap="round" stroke-linejoin="round"' if stroke else '')+'/>'
def line(d,sw=12,color='#d6d6d6'):return path(d,'none',color,sw)
def circ(x,y,r,fill='#d6d6d6'):return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}"/>'
def ell(x,y,rx,ry,fill='#d6d6d6'):return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{fill}"/>'
def rect(x,y,w,h,r=6,fill='#d6d6d6'):return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{fill}"/>'
def group(body,transform):return f'<g transform="{transform}">{body}</g>'
def arrowhead(x,y,angle=0):return group(path('M -22 -13 L 21 0 L -22 13 Z'),'translate(%s %s) rotate(%s)'%(x,y,angle))
def sword():
 return path('M 176 240 L 176 116 Q 179 89 192 66 Q 205 89 208 116 L 208 240 Z')+path('M 192 79 L 197 120 L 197 230 L 192 240 L 187 230 L 187 120 Z','#f0f0f0')+rect(143,230,98,19,7)+rect(182,246,20,49,5)+circ(192,298,16)+line('M 186 258 L 198 271 M 186 273 L 198 286',4,'#888888')
def curved_blade():
 return path('M 184 233 Q 132 168 167 109 Q 192 67 242 57 Q 213 80 199 109 Q 175 157 209 218 Z')+line('M 191 221 Q 158 170 180 119 Q 200 82 224 69',5,'#eeeeee')+path('M 158 228 Q 192 209 222 234 L 217 251 Q 187 241 165 251 Z')+rect(182,243,20,51,6)+circ(192,298,14)
def gun_glyph():
 # Deliberately abstract silhouette, no functional mechanisms or details.
 return path('M 93 151 Q 89 142 101 136 L 250 136 Q 264 138 264 152 L 260 172 L 186 175 L 179 222 Q 174 237 159 232 L 142 216 L 151 175 L 101 174 Q 93 171 93 151 Z')+line('M 108 147 L 248 147',6,'#eeeeee')
def ball(x,y,r,dark=False):
 return circ(x,y,r,'#9b9b9b' if dark else '#d6d6d6')+ell(x-r*.15,y-r*.2,r*.58,r*.61,'#c6c6c6' if dark else '#e9e9e9')
def star(x,y,r):
 return path(f'M {x} {y-r} L {x+r*.23} {y-r*.23} L {x+r} {y} L {x+r*.23} {y+r*.23} L {x} {y+r} L {x-r*.23} {y+r*.23} L {x-r} {y} L {x-r*.23} {y-r*.23} Z')
# Shapes intentionally read as decorative action symbols at 62px. No external artwork.
GLYPHS={}
GLYPHS['dodge']=(
 line('M 79 202 Q 65 118 138 77 Q 194 50 249 83',15)+arrowhead(254,86,27)+
 line('M 308 186 Q 325 264 257 307 Q 198 337 140 305',15)+arrowhead(135,302,205)+
 circ(229,132,29)+
 path('M 201 147 Q 183 146 169 162 L 131 210 Q 117 234 139 252 Q 162 268 185 242 L 220 197 Q 239 169 219 155 Z')+
 line('M 149 235 Q 193 261 232 229 L 255 203',29)+
 line('M 252 207 Q 266 233 240 257',24)+
 line('M 202 171 Q 216 191 247 205',20)+
 line('M 187 184 Q 203 217 230 224',18)+
 line('M 168 172 L 140 215',6,'#eeeeee'))
GLYPHS['guard']=(path('M 192 48 Q 232 69 291 83 L 287 183 Q 281 260 192 325 Q 103 260 97 183 L 93 83 Q 152 69 192 48 Z')+
 path('M 192 74 Q 227 92 265 101 L 261 181 Q 255 247 192 291 Q 129 247 123 181 L 119 101 Q 157 92 192 74 Z','#a0a0a0')+
 line('M 192 84 L 192 283',8,'#eeeeee')+line('M 132 167 Q 192 143 252 167',7,'#eeeeee')+
 circ(192,174,31,'#d6d6d6')+circ(192,174,15,'#f0f0f0'))
GLYPHS['ult']=group(sword(),'rotate(38 192 192)')+star(99,101,24)+star(278,91,20)+star(287,254,19)+star(91,269,15)
GLYPHS['swap']=(group(sword(),'translate(-60 0) scale(.77) translate(60 60) rotate(-25 192 192)')+
 group(line('M 225 107 Q 305 151 251 270',18)+line('M 225 107 L 251 270',7)+line('M 229 176 L 268 176',10),'translate(-3 -1)')+
 line('M 89 81 Q 150 49 214 75',13)+arrowhead(219,77,12)+line('M 296 305 Q 236 335 173 315',13)+arrowhead(168,313,192))
GLYPHS['evade']=(path('M 139 77 L 172 73 L 197 208 L 241 267 Q 218 290 184 289 L 151 220 Z')+
 line('M 157 90 L 177 202',7,'#eeeeee')+line('M 119 242 Q 70 202 87 141 Q 105 86 165 65',17)+arrowhead(169,63,-26)+
 line('M 250 86 Q 319 104 326 167 Q 329 222 286 251',17)+arrowhead(280,255,145))
GLYPHS['board']=(
 line('M 154 88 Q 104 51 76 101 Q 52 147 104 156 Q 151 162 167 124',17)+
 group(circ(192,102,25)+circ(192,102,11,'#888888')+rect(181,123,22,99,8)+
 path('M 192 213 Q 158 259 111 233 Q 97 223 95 191 Q 69 210 85 244 Q 109 289 164 265 L 192 243 Q 230 285 270 254 Q 297 234 290 196 Q 274 225 252 228 Q 218 229 192 213 Z')+
 path('M 192 218 Q 198 183 223 167 L 226 188 Q 212 210 201 236 Z')+
 line('M 186 136 L 186 206',6,'#eeeeee'),'rotate(24 192 192)'))
GLYPHS['broadside']=(path('M 59 150 Q 192 126 325 150 L 307 238 Q 192 281 77 238 Z')+
 line('M 78 162 Q 192 140 306 162',8,'#eeeeee')+line('M 82 232 Q 192 266 302 232',7,'#888888')+
 ''.join(circ(x,197,34,'#777777')+circ(x,197,25,'#999999')+circ(x,197,16,'#565656')+line(f'M {x-13} 183 Q {x} 172 {x+13} 183',5,'#eeeeee') for x in [112,192,272]))
GLYPHS['grapeshot']=(''.join(ball(x,y,r,True) for x,y,r in [(118,182,31),(182,126,32),(185,220,29),(256,163,30),(267,250,27),(112,273,25)])+
 line('M 66 126 L 44 108 M 291 99 L 314 77 M 305 291 L 326 309',11,'#bcbcbc'))
GLYPHS['chain_shot']=(ball(103,145,52,True)+ball(283,239,52,True)+group(path('M 130 169 Q 130 142 155 141 L 213 141 Q 240 141 240 169 Q 240 197 213 197 L 155 197 Q 130 197 130 169 Z M 149 169 Q 149 180 160 180 L 209 180 Q 221 180 221 169 Q 221 158 209 158 L 160 158 Q 149 158 149 169 Z','#d6d6d6',rule='evenodd'),'rotate(30 192 192)')+
group(path('M 161 215 Q 161 187 188 187 L 236 187 Q 263 187 263 215 Q 263 243 236 243 L 188 243 Q 161 243 161 215 Z M 181 215 Q 181 225 192 225 L 232 225 Q 243 225 243 215 Q 243 205 232 205 L 192 205 Q 181 205 181 215 Z','#d6d6d6',rule='evenodd'),'rotate(30 192 192)'))
GLYPHS['ram']=(
 path('M 58 168 Q 98 178 146 177 L 204 175 Q 250 165 274 119 L 291 72 Q 316 96 313 132 Q 309 177 340 192 L 313 217 Q 264 275 171 278 L 101 264 Q 80 250 68 216 Z')+
 path('M 79 192 Q 153 204 225 186 Q 272 176 291 137 Q 281 201 313 211 Q 256 251 167 255 Q 105 254 79 230 Z','#aaaaaa')+
 line('M 86 190 Q 174 207 252 177',7,'#eeeeee')+
 line('M 104 270 Q 156 286 213 272',6,'#777777')+
 line('M 81 303 Q 124 285 167 303 Q 210 321 253 303 Q 293 285 330 303',13,'#bcbcbc'))
GLYPHS['repair']=(group(rect(154,78,76,241,12,'#a0a0a0')+line('M 177 91 L 177 300 M 205 95 L 205 298',6,'#eeeeee'),'rotate(-34 192 192)')+
 group(rect(179,137,27,173,9)+path('M 125 83 L 236 83 L 259 107 L 247 145 L 125 145 Q 109 145 109 129 L 109 99 Q 109 83 125 83 Z')+line('M 125 94 L 234 94',6,'#eeeeee'),'rotate(39 192 192)'))
GLYPHS['cutlass_flurry']=group(curved_blade(),'translate(-30 17) rotate(-37 192 192) scale(.78) translate(50 50)')+group(curved_blade(),'translate(34 14) rotate(33 192 192) scale(.78) translate(50 50)')+group(curved_blade(),'rotate(0 192 192)')
GLYPHS['pistol_volley']=group(gun_glyph(),'rotate(-37 192 192) translate(-13 -19)')+group(gun_glyph(),'rotate(39 192 192) translate(14 23)')
GLYPHS['rally']=(path('M 72 198 Q 115 150 154 111 L 174 128 Q 156 168 182 220 Q 202 250 233 255 L 220 287 Q 168 280 136 244 Q 110 216 95 231 Z')+
 ell(85,214,21,31,'#a0a0a0')+line('M 111 205 Q 143 174 162 146',8,'#eeeeee')+
 rect(244,67,18,234,6)+path('M 259 80 Q 286 87 320 68 L 316 147 Q 291 160 259 144 Z')+line('M 264 88 Q 287 98 310 84',6,'#eeeeee')+
 line('M 119 261 Q 137 291 171 308',12,'#bcbcbc'))
GLYPHS['surgeon']=(
 path('M 99 132 Q 101 105 129 102 L 157 102 L 157 77 Q 157 54 181 54 L 203 54 Q 227 54 227 77 L 227 102 L 255 102 Q 283 105 285 132 L 302 282 Q 300 310 273 316 L 111 316 Q 84 310 82 282 Z')+
 path('M 174 102 L 174 81 Q 174 71 184 71 L 200 71 Q 210 71 210 81 L 210 102 Z','#777777')+
 path('M 105 143 Q 192 177 279 143 L 275 213 Q 192 234 109 213 Z','#a0a0a0')+
 rect(178,169,28,62,6,'#eeeeee')+rect(174,192,36,27,6,'#777777')+rect(183,198,18,15,3,'#eeeeee')+
 # Tiny simple apothecary vial stamp on satchel front, no cross/sign of protected service.
 path('M 153 239 L 161 239 L 161 248 L 169 259 L 169 278 Q 169 286 161 286 L 153 286 Q 145 286 145 278 L 145 259 L 153 248 Z','#8a8a8a')+
 rect(149,237,16,7,2,'#eeeeee')+
 line('M 202 262 Q 220 250 237 243 M 212 255 Q 223 267 237 269 M 220 250 Q 212 240 209 235',5,'#888888'))
def noise(seed,scale,n):
 rng=np.random.default_rng(seed);g=rng.random((max(2,round(n/scale)),max(2,round(n/scale))),dtype=np.float32)
 return np.asarray(Image.fromarray(g,mode='F').resize((n,n),Image.Resampling.BICUBIC))
def make(name,svg,idx):
 svg=f'<svg xmlns="http://www.w3.org/2000/svg" width="{N}" height="{N}" viewBox="0 0 {N} {N}">{svg}</svg>'
 with tempfile.TemporaryDirectory() as t:
  p=Path(t)/'shape.svg';q=Path(t)/'shape.png';p.write_text(svg)
  subprocess.run(['inkscape',str(p),'--export-type=png',f'--export-filename={q}',f'--export-width={N*S}',f'--export-height={N*S}'],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
  a=np.array(Image.open(q).convert('RGBA'))
 al=a[:,:,3].astype(np.float32)/255;mask=al>.5;gray=a[:,:,0].astype(np.float32)/255
 n=N*S;dist=distance_transform_edt(mask)/S
 fine=noise(1041+idx,1.5,n);med=noise(1253+idx,5,n);broad=noise(1277+idx,28,n)
 # Raised metal relief based on silhouette distance and separately authored grayscale tooling.
 # Broad faces and curved bevels, slight irregular hammered patina.
 z=np.sin(np.clip(dist/6.5,0,1)*np.pi/2)*4.2 + np.minimum(dist,34)*.115
 detail=gaussian_filter((gray-.60)*mask,1.3*S)*4.1
 z+=detail+gaussian_filter((fine-.5)*mask,.7*S)*.11
 z*=mask
 gy,gx=np.gradient(z,1/S,1/S);den=np.sqrt(gx*gx+gy*gy+1)
 nx=-gx/den;ny=-gy/den;nz=1/den
 light=np.array([-.59,-.68,.70]);light/=np.linalg.norm(light);half=light+np.array([0,0,1]);half/=np.linalg.norm(half)
 diff=np.clip(nx*light[0]+ny*light[1]+nz*light[2],0,1)
 spec=np.clip(nx*half[0]+ny*half[1]+nz*half[2],0,1)**10
 # Measured approved attack family is amber-gold, dark bronze grooves, bright warm peaks.
 metal=np.array([151,100,39],np.float32)
 patina=(broad-.5)*.30+(med-.5)*.21+(fine-.5)*.18
 base=metal[None,None,:]*(.83+.34*gray[...,None]+patina[...,None])
 shade=.28+.71*diff
 rgb=base*shade[...,None]+spec[...,None]*np.array([142,106,45])
 # Fine hammered face texture and aged streaks break uniform flat gold.
 rgb*=np.clip(.92+.21*med+.13*(fine-.5),.75,1.18)[...,None]
 # dark outline, bright bevel, not plastic glow. No color outside visible alpha.
 rgb*=np.where(dist<1.7,.48+.26*dist/1.7,1)[...,None]
 rgb*=np.where(gray<.45,.74,1)[...,None]
 rgb=np.clip(rgb,0,255)
 rgba=np.dstack([rgb,np.clip(al*255,0,255)]).astype('uint8');im=Image.fromarray(rgba,'RGBA')
 # Normalize all glyphs to same radial support within transparent 384px icon canvas.
 ys,xs=np.where(al>.03);cx=(xs.min()+xs.max())/2;cy=(ys.min()+ys.max())/2
 radius=np.hypot(xs-cx,ys-cy).max();scale=171/radius
 box=(max(0,xs.min()-8),max(0,ys.min()-8),min(n,xs.max()+9),min(n,ys.max()+9))
 cut=im.crop(box);wh=(round(cut.width*scale),round(cut.height*scale));im=cut.resize(wh,Image.Resampling.LANCZOS)
 out=Image.new('RGBA',(384,384));out.alpha_composite(im,((384-wh[0])//2,(384-wh[1])//2));return out
def main():
 a=argparse.ArgumentParser();a.add_argument('--out',type=Path,default=Path('assets/ui/frame/icon'));args=a.parse_args();args.out.mkdir(parents=True,exist_ok=True);receipt={}
 for idx,(name,shape) in enumerate(GLYPHS.items()):
  im=make(name,shape,idx);dest=args.out/(name+'.png');buf=io.BytesIO();im.save(buf,format='PNG',optimize=True);raw=buf.getvalue()
  if dest.exists() and dest.read_bytes()!=raw:raise RuntimeError('Refuse overwriting different asset '+str(dest))
  if not dest.exists():dest.write_bytes(raw)
  a=np.array(im);ys,xs=np.where(a[:,:,3]>8);r=np.hypot(xs-191.5,ys-191.5).max();assert r<175 and im.size==(384,384)
  opaque=a[a[:,:,3]>192,:3];receipt[name]={'sha256':hashlib.sha256(raw).hexdigest(),'git_blob':hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest(),'size':[384,384],'alpha_outside_min8px_zero':not bool(a[:8,:,3].any() or a[-8:,:,3].any() or a[:,:8,3].any() or a[:,-8:,3].any()),'visible_radius':float(r),'median_RGB':np.median(opaque,0).tolist(),'source':'Original decorative SVG silhouette/heightfield relief, deterministic; no source art pixel copy'}
 print(json.dumps(receipt,indent=2))
if __name__=='__main__':main()
