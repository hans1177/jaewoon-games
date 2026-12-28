"""Shared deterministic glTF 2 binary exporter for original fish geometry/rig/motion."""
import json,struct,os
import numpy as np
class GLB:
 def __init__(self,generator):
  self.raw=bytearray();self.j={"asset":{"version":"2.0","generator":generator},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[],"meshes":[],"materials":[],"skins":[],"animations":[],"accessors":[],"bufferViews":[],"buffers":[{}],"images":[],"textures":[],"samplers":[{"wrapS":33071,"wrapT":33071,"magFilter":9729,"minFilter":9987}]}
 def view(self,b,t=None):
  while len(self.raw)%4:self.raw.append(0)
  o=len(self.raw);self.raw.extend(b);v={"buffer":0,"byteOffset":o,"byteLength":len(b)}
  if t:v["target"]=t
  self.j["bufferViews"].append(v);return len(self.j["bufferViews"])-1
 def acc(self,a,ty,ct,t=None,mm=False):
  a=np.ascontiguousarray(a);v=self.view(a.tobytes(),t);d={"bufferView":v,"componentType":ct,"count":len(a),"type":ty}
  if mm:d.update(min=np.atleast_1d(a.min(0)).tolist(),max=np.atleast_1d(a.max(0)).tolist())
  self.j["accessors"].append(d);return len(self.j["accessors"])-1
 def tx(self,p,mt):
  v=self.view(open(p,"rb").read());self.j["images"].append({"bufferView":v,"mimeType":mt,"name":os.path.basename(p)});self.j["textures"].append({"source":len(self.j["images"])-1,"sampler":0});return len(self.j["textures"])-1
 def save(self,p):
  while len(self.raw)%4:self.raw.append(0)
  self.j["buffers"][0]["byteLength"]=len(self.raw);b=json.dumps(self.j,separators=(",",":")).encode();b+=b" "*(-len(b)%4)
  open(p,"wb").write(struct.pack("<4sII",b"glTF",2,12+8+len(b)+8+len(self.raw))+struct.pack("<I4s",len(b),b"JSON")+b+struct.pack("<I4s",len(self.raw),b"BIN\0")+self.raw)
