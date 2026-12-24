"""Mare game scenery: sculpted, independent figurehead mesh parts."""
import argparse
import importlib.util
import json
import hashlib
import math
from pathlib import Path
import numpy as np
import trimesh

MOTIFS={
 'europe':'lion','east_asia':'dragon','new_world':'eagle','middle_east':'crescent',
 'southeast_asia':'hornbill','africa':'wave','lost':'compass'}
OVERRIDE={'geobukseon':'dragon','ironclad_frigate':'crest','paddle_steamer':'crest',
 'nile_papyrus':'lotus','pirogue':'wave','fluyt':'mermaid','east_indiaman':'lion',
 'flying_dutchman':'skull','atlantis_carrier':'trident','astheria_flagship':'compass'}

def sculpt(b, motif):
 B,L=b.B,b.L
 bx, by, _=b.hull_cross(.94,5)
 def pt(x,y,z):
  return [bx+x*B,by+y*B,z*B]
 def orb(x,y,z,dx,dy,dz,mat):
  b.sphere(pt(x,y,z),[B*dx,B*dy,B*dz],mat,1 if b.mobile else 2)
 def line(points,r,mat):
  b.path([pt(*p) for p in points],B*r,mat,6 if b.mobile else 8)
 def fan(a,c,rx,ry,mat,start=0,end=2*math.pi,z=0):
  n=13 if b.mobile else 23
  line([(a+rx*math.cos(start+(end-start)*i/(n-1)), c+ry*math.sin(start+(end-start)*i/(n-1)),z) for i in range(n)],.014,mat)
 mat='wood' if b.form in ('reed','low','outrigger') else 'bronze'
 core='teal' if b.faction=='lost' else 'vermillion' if motif=='dragon' else 'darkwood'
 line([(-.09,-.12,0),(-.035,.075,0),(.10,.16,0)],.045,mat)
 if motif in ('lion','dragon','eagle','hornbill','mermaid','skull'):
  orb(.10,.18,0,.065,.088,.059,core)
  orb(.19,.20,0,.077,.058,.055,mat)
  if motif in ('eagle','hornbill','dragon'):
   orb(.249,.174,0,.056,.025,.029,'gold')
  for sign in (-1,1):
   z=sign*.047
   orb(.210,.217,z,.012,.013,.010,'ivory')
   orb(.215,.217,z+sign*.007,.006,.008,.005,'black')
   if motif in ('lion','dragon','mermaid'):
    line([(.10,.24,z),(.07,.29,z*1.2),(.055,.27,z*1.42)],.015,mat)
    line([(.17,.152,z),(.235,.15,z),(.28,.17,z*.68)],.012,'darkwood')
   if motif in ('eagle','hornbill','mermaid','dragon'):
    for i in range(3 if b.mobile else 5):
     g=i/(2 if b.mobile else 4)
     line([(.11,.18,z),(.045-.05*g,.22+.04*g,z*1.9),(-.11-.10*g,.245+.085*g,z*(2.9-.55*g))],.018-.006*g,mat)
  if motif=='lion':
   for i in range(7 if b.mobile else 11):
    a=i*math.tau/(7 if b.mobile else 11)
    orb(.124,.208+.087*math.sin(a),.076*math.cos(a),.033,.029,.027,mat)
 elif motif in ('compass','crest','wave','lotus','crescent','trident'):
  orb(.075,.145,0,.070,.083,.051,core)
  for side in (-1,1):
   z=side*.053
   if motif=='crescent':
    fan(.09,.17,.080,.102,mat,.26,5.55,z)
    fan(.12,.18,.052,.071,'gold',.40,5.55,z)
   elif motif in ('lotus','wave','trident'):
    for i in range(3):
     k=i-1
     line([(.065,.10,z),(.10+k*.067,.19,z),(.10+k*.082,.26-.022*abs(k),z)],.019,mat)
     orb(.10+k*.082,.26-.022*abs(k),z,.026,.025,.015,'gold' if motif=='trident' else 'pale')
   else:
    fan(.09,.17,.080,.087,mat,z=z)
    line([(.010,.17,z),(.17,.17,z)],.012,'gold')
    line([(.09,.085,z),(.09,.255,z)],.012,'gold')
    orb(.09,.17,z,.028,.032,.013,'turquoise' if motif=='compass' else 'iron')

def main():
 p=argparse.ArgumentParser()
 p.add_argument('--legacy',type=Path,required=True)
 p.add_argument('--engine',type=Path,required=True)
 p.add_argument('--output',type=Path,required=True)
 a=p.parse_args()
 def module(name,path):
  spec=importlib.util.spec_from_file_location(name,path)
  m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m);return m
 eng=module('mare_v5',a.engine);legacy=module('mare_legacy',a.legacy)
 legacy_cls=legacy.make_builder(eng)
 for base in eng.OLD+legacy.PROFILES:
  ship=base['id'] if isinstance(base,dict) else base[0]
  for mobile in (False,True):
   b=eng.Builder(base,('basic',0)) if isinstance(base,dict) else legacy_cls(base,0,'basic')
   b.mobile=mobile;b.role='figurehead';eng.ROOT=a.output/('raw_mobile' if mobile else 'raw')
   motif=OVERRIDE.get(ship,MOTIFS[b.faction])
   sculpt(b,motif);built,info=b.export()
   out=a.output/('models_mobile' if mobile else 'models')/(ship+'-figurehead.glb')
   out.parent.mkdir(parents=True,exist_ok=True);built.replace(out)
   scene=trimesh.load(out,force='scene')
   if not np.isfinite(scene.bounds).all() or len(scene.geometry)<2 or not all(m.is_winding_consistent for m in scene.geometry.values()):
    raise ValueError(str(out))
   out.with_suffix('.glb.license.json').write_text(json.dumps({'shipBlueprintId':ship,'slot':'figurehead','motif':motif,'variant':'mobile' if mobile else 'full','triangles':sum(len(m.faces) for m in scene.geometry.values()),'license':'PROJECT_ORIGINAL_ART','author':'Mare Essentia original game art','source':'mare-figureheads.py','sourceSha256':hashlib.sha256(out.read_bytes()).hexdigest(),'registered':False,'nativeVerified':False},indent=2)+'\n')
   print(out,flush=True)
if __name__=='__main__':
 main()
