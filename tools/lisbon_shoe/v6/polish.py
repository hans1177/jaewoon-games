#!/usr/bin/env python3
"""Offline texture-only derivative of exact Lisbon V4 proof.
NO external source, no repo or source modification. All non-image views byte-identical."""
import pathlib,sys,argparse,hashlib,json,struct,io,math
import numpy as np
from PIL import Image, ImageFilter
P='ca1023ca98a52638478214dbb4b2af34edd032b1be7286f657001948050af1d1'
def read(p):
 b=p.read_bytes();assert b[:4]==b'glTF' and struct.unpack_from('<I',b,4)[0]==2
 jn,jt=struct.unpack_from('<II',b,12);assert jt==0x4e4f534a
 j=json.loads(b[20:20+jn]);bn,bt=struct.unpack_from('<II',b,20+jn);assert bt==0x004e4942 and 28+jn+bn==len(b)
 return j,b[28+jn:]
def view(j,b,i):
 v=j['bufferViews'][i];a=v.get('byteOffset',0);return b[a:a+v['byteLength']]
def png(a):
 x=io.BytesIO();Image.fromarray(np.uint8(np.clip(a,0,255))).save(x,format='PNG',compress_level=6);return x.getvalue()
def textures():
 # UV image coordinates: U=0/1 heel back, U=.5 toe front; V=0 top collar, V=.7 welt.
 N=1024;rng=np.random.default_rng(1517);Y,X=np.mgrid[0:N,0:N];U=X/N;V=Y/N
 # periodic lateral variation avoids a false UV seam at heel.
 grain=rng.normal(0,1,(N,N));fine=np.asarray(Image.fromarray(np.uint8(np.clip(127+grain*45,0,255))).filter(ImageFilter.GaussianBlur(.75)),float)/127-1
 wear=.035*np.sin(2*np.pi*(3*U+1.7*V))+.022*np.cos(2*np.pi*(8*U-1.4*V))+.015*np.cos(2*np.pi*(U*19+V*8))
 leather=1+.19*fine+wear
 # Toe burnish and heel wear; no painted highlights, these are material variation.
 toe=np.exp(-((U-.5)/.19)**2)*np.exp(-((V-.56)/.20)**2)
 heel=np.exp(-(np.minimum(U,1-U)/.15)**2)*np.exp(-((V-.5)/.20)**2)
 # Darker sewn heel-counter panel, not a replacement geometry or raised trim.
 edge=.21+.038*np.cos(2*np.pi*(V+.1))+.035*V
 dist=np.minimum(U,1-U)-edge
 region=.5-.5*np.tanh(dist/.006)
 shade=leather*(1+.12*toe-.20*heel-.14*region)
 rgb=np.array([55.,31.,17.])[None,None,:]*shade[:,:,None]
 h=.009*fine+.0015*np.sin(2*np.pi*(X/13+Y/17))
 # Welt seam, turned collar, and heel counter distinguish actual construction.
 # Stitches alternate spacing and direction, hand-sewn, low contrast.
 def add(q,phase,mask,width=.005,offset=.010,strength=.7):
  nonlocal rgb,h
  line=np.exp(-(q/width)**2)*mask
  stitch=np.exp(-((q-offset)/.0029)**2)*(.10+.90*np.exp(-((np.mod(phase,1)-.5)/.24)**4))*mask
  # subtle dark holes next to waxed flax thread, no gold trim.
  hole=np.exp(-((q-offset)/.0042)**2)*np.exp(-((np.mod(phase,1)-.11)/.13)**2)*mask
  rgb=rgb*(1-.34*strength*line[:,:,None]-.23*hole[:,:,None])+np.array([24,17,10])[None,None,:]*stitch[:,:,None]*strength
  h-=.018*strength*line;h+=.011*strength*stitch;h-=.009*hole
 add(V-(.675+.0025*np.sin(2*np.pi*U*13)),U*47,np.ones_like(U),.0055,.009,.95)
 add(V-(.11+.002*np.sin(2*np.pi*U*11)),U*41,np.ones_like(U),.0055,.010,.85)
 # Cut side seam between vamp and the quarter / heel counter.
 add(dist+.0018*np.sin(V*52),V*44,np.exp(-((V-.42)/.31)**8),.005,.009,.9)
 # Back joining seam in heel counter, not a modern closure.
 add(np.minimum(U,1-U),V*37,np.exp(-((V-.4)/.31)**8),.0045,.008,.8)
 # Flex creases across vamp only; asymmetric and taper away toward the side.
 for k,v0 in enumerate([.38,.43,.475]):
  q=V-(v0+.019*np.cos((U-.5)*math.pi*4)+.006*np.sin(U*32+k))
  f=np.exp(-((U-.5)/(.145-k*.02))**6)*np.exp(-(q/(.004+k*.001))**2)
  rgb*=1-.09*f[:,:,None];h-=.009*f
 # Burnished edge slight hue and fine fibres.
 rgb=np.clip(rgb,0,255)
 # Tangent normal encoded correctly for GLTF +Y; normal source image rows top-to-bottom.
 dx=(np.roll(h,-1,1)-np.roll(h,1,1))*1.8;dy=(np.roll(h,-1,0)-np.roll(h,1,0))*1.8
 normal=np.stack([-dx,dy,np.ones_like(dx)],axis=-1);normal=normal/np.linalg.norm(normal,axis=-1,keepdims=True)
 return png((normal*.5+.5)*255),png(rgb)
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--source',required=True);ap.add_argument('--output',required=True);a=ap.parse_args()
 src=pathlib.Path(a.source);out=pathlib.Path(a.output)
 assert src.is_file() and not src.is_symlink() and hashlib.sha256(src.read_bytes()).hexdigest()==P,'wrong V4 source'
 assert not out.exists() and not out.is_symlink() and out.parent.is_dir(),'fresh absent output required'
 j,b=read(src); jold=json.loads(json.dumps(j));image_ids={i['bufferView'] for i in j['images']}
 assert j['images'][0]['name']=='Soft vegetable-tanned brown leather normal' and j['images'][1]['name']=='Soft vegetable-tanned brown leather colour'
 newtex=textures();maps={j['images'][i]['bufferView']:v for i,v in enumerate(newtex)}
 buf=bytearray()
 for i,v in enumerate(j['bufferViews']):
  while len(buf)%4:buf.append(0)
  dat=maps.get(i,view(jold,b,i));v['byteOffset']=len(buf);v['byteLength']=len(dat);buf.extend(dat)
 while len(buf)%4:buf.append(0)
 j['buffers'][0]['byteLength']=len(buf)
 jt=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();jt+=b' '*((-len(jt))%4)
 blob=struct.pack('<4sII',b'glTF',2,12+8+len(jt)+8+len(buf))+struct.pack('<II',len(jt),0x4e4f534a)+jt+struct.pack('<II',len(buf),0x004e4942)+buf
 # All semantic structures except offsets and buffer bytes unchanged, all non-image views exact.
 for key in jold:
  if key not in ('bufferViews','buffers'):assert jold[key]==j[key],key
 for i,v in enumerate(jold['bufferViews']):
  if i not in image_ids or i not in maps:assert view(jold,b,i)==view(j,buf,i),i
 out.write_bytes(blob)
 print(json.dumps({'base_sha':P,'out_sha':hashlib.sha256(blob).hexdigest(),'non_image_views':len(jold['bufferViews'])-len(image_ids),'changed_images':[0,1],'unchanged_other_images':4,'triangles':4480,'state':'private HOLD texture-only'}))
if __name__=='__main__':main()
