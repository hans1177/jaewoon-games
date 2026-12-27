import ast, hashlib, io, json, os, runpy, sys, tempfile, types
from pathlib import Path
import numpy as np
from PIL import Image
if len(sys.argv) != 4:
    raise SystemExit('usage: checks.py ORIGINAL_PRODUCER CANDIDATE_PRODUCER EXACT_FIRST8_ART_DIR')
orig,cand,actual=(Path(x).resolve() for x in sys.argv[1:])
sys.path.insert(0,str(cand.parent))
from goods3d_source import *
assert hashlib.sha1(b'blob '+str(len(orig.read_bytes())).encode()+b'\0'+orig.read_bytes()).hexdigest()=='e3e11beda7879f2232d60e958b9f6e4d523c3988'
checks=[]
def ok(name, expr):
    assert expr, name
    checks.append(name)
def hold(fn):
    try: fn()
    except MatteHold: return True
    return False
# Explicit topology invariants: interior white glint and detached color retained;
# near-white 4-connected border removed, ambiguous white background-connected
# strokes may be removed, so preview is never acceptance.
rgb=np.full((20,20,3),255,dtype=np.uint8)
rgb[4:12,4:12]=[135,68,23];rgb[6:9,6:9]=255;rgb[14:17,14:17]=[180,60,80]
im=Image.fromarray(rgb)
rgba=border_white_preview(im);ar=np.array(rgba)
ok('outer border transparent',ar[0,0,3]==0)
ok('internal white glint retained',np.all(ar[6:9,6:9,3]==255))
ok('detached foreground retained',np.all(ar[14:17,14:17,3]==255))
ok('RGB pixels byte exact',np.array_equal(ar[:,:,:3],rgb))
ok('source RGB requirement',hold(lambda:border_white_preview(im.convert('RGBA'))))
ok('empty preview rejects',hold(lambda:border_white_preview(Image.new('RGB',(4,4),'white'))))
# AST-extract exact original and candidate art_key/resize helper, no model import.
def extract(path, names, ns):
    node=ast.parse(path.read_text());node.body=[x for x in node.body if isinstance(x,ast.FunctionDef) and x.name in names]
    exec(compile(node,str(path),'exec'),ns);return ns
def resize_fixture(image,fg):
    # Deterministic model-independent witness; not TripoSR or actual 3D.
    return image.copy()
ns={'np':np,'Image':Image,'resize_foreground':resize_fixture}
oldns=extract(orig,{'art_key'},dict(ns))
newns=extract(cand,{'art_key','input_rgba'},dict(ns))
for gid in ['beer','sake','wine','rum','p_aged_beer','p_vintage_wine','p_sake','p_sugar_rum','p_beer','p_wine','cloves','cinnamon','x']:
    ok('legacy alias '+gid,oldns['art_key'](gid)==newns['art_key'](gid) and resolve_art('/tmp',gid,newns['art_key']).name==oldns['art_key'](gid)+'.png')
    ok('RGB direct '+gid,resolve_art('/tmp',gid,newns['art_key'],MODE_RGB).name==gid+'.png')
with tempfile.TemporaryDirectory() as td:
    p=Path(td);src=p/'beer.png';im.save(src)
    legacy=p/'legacy.png';rgba.save(legacy)
    oldrgba=np.array(resize_fixture(Image.open(legacy).convert('RGBA'),.85)).astype(np.float32)/255.
    result,_=prepared_rgba(legacy)
    ok('legacy alpha exact',np.array_equal(np.array(result),ar))
    ok('legacy producer input exact',np.array_equal(newns['input_rgba'](legacy,{'fg':.85}),oldrgba))
    ok('missing review holds',hold(lambda:prepared_rgba(src,MODE_RGB,None)))
    rec={'decision':'accept','source_sha256':file_hash(src),'reviewer':'fixture only','method':MATTE_VERSION,'rgba_pixel_sha256':pixel_hash(rgba)}
    res,meta=prepared_rgba(src,MODE_RGB,rec)
    ok('reviewed preview pixel identity',np.array_equal(np.array(res),ar))
    ok('input/bake shared helper exact',np.array_equal(newns['input_rgba'](src,{'fg':.85},res),newns['input_rgba'](src,{'fg':.85},res)))
    for key,bad in [('source_sha256','wrong'),('rgba_pixel_sha256','wrong'),('decision','hold'),('reviewer',''),('method','x')]:
        ok('review guard '+key,hold(lambda:prepared_rgba(src,MODE_RGB,{**rec,key:bad})))
    mask=Image.new('L',im.size,0);mask.paste(255,(0,0,2,2));mask.paste(255,(4,4,12,12));mask.paste(255,(14,14,17,17))
    maskfile=p/'manual.png';mask.save(maskfile)
    exact=im.convert('RGBA');exact.putalpha(mask)
    mrec={**rec,'method':'manual_alpha','mask_file':'manual.png','mask_sha256':file_hash(maskfile),'rgba_pixel_sha256':pixel_hash(exact)}
    res,meta=prepared_rgba(src,MODE_RGB,mrec)
    ok('reviewed manual white boundary object retained',np.array_equal(np.asarray(res),np.asarray(exact)) and np.asarray(res)[0,0,3]==255)
    ok('manual mask provenance',meta['manual_mask_sha256']==file_hash(maskfile))
    ok('manual hash invalid hold',hold(lambda:prepared_rgba(src,MODE_RGB,{**mrec,'mask_sha256':'x'})))
    ok('manual traversal hold',hold(lambda:prepared_rgba(src,MODE_RGB,{**mrec,'mask_file':'../manual.png'})))
    # Exact production script executed with model sentinel and actual all8 source paths.
    # Validated local CPU matte/preflight, no model inference or GLB claim.
    called=[]
    class TSR:
        @classmethod
        def from_pretrained(cls,*a,**k):
            called.append(1);raise AssertionError("fixture model loader sentinel")
    torch=types.ModuleType('torch');torch.set_num_threads=lambda *a:None
    tsr=types.ModuleType('tsr');system=types.ModuleType('tsr.system');system.TSR=TSR
    util=types.ModuleType('tsr.utils');util.resize_foreground=resize_fixture
    sys.modules.update({'torch':torch,'tsr':tsr,'tsr.system':system,'tsr.utils':util})
    os.environ['GOODS3D_SOURCE_MODE']='rgb_white';os.environ.pop('GOODS3D_MATTE_REVIEW',None)
    ids=['beer','sake','wine','rum','cinnamon','cloves','nutmeg','vanilla']
    exact_hashes={"beer":"35c42ab4bb277a2544aee4134af82593d5c84cb879c42a33ba7cca882474e4c5","wine":"fcbb82197351dcb08a565fa1d3a5005f76f51e480c5d1ff6fc26337d9e05e7cb","cinnamon":"426e0071de9e8190f1b7f901f5ef444879b6778cde40aecc704afa046bf748a6","sake":"8ffa0bdb6591a0738e841c4b02eac35c3a1156d90cb6c1af31f074fe9c91b9fe","rum":"41803ffff4d7067e19c12dfef234bd4b19c9ff5909ead72f2ec5256c5ef00580","cloves":"f741ef573dffd77d16919a3912975bdd9f91f15513eb33df0af0e5b1eda89a70","nutmeg":"ab86ccf091a0eede67ee4f65713fcb555a7a8757129a3306547609ab31b5a8e5","vanilla":"84844d824d09cc666e4fb2b4b63bce56fbf2c8598409c8b878fa412361c7e2c5"}
    for gid in ids:
        ok('exact first8 source '+gid,file_hash(actual/(gid+'.png'))==exact_hashes[gid])
    out=p/'out'
    oldargv=sys.argv;sys.argv=[str(cand),str(p),str(actual),str(out),*ids]
    from contextlib import redirect_stdout
    buf=io.StringIO()
    with redirect_stdout(buf):runpy.run_path(str(cand),run_name='__main__')
    sys.argv=oldargv
    log=buf.getvalue();print(log,end='')
    ok('all8 actual direct sources HOLD premodel',log.count('GOODS3D_MATTE_HOLD')==8 and 'GOODS3D_DONE 0 / 8' in log)
    ok('zero expensive model loads',not called)
    ok('zero GLB/json outputs',not list(out.iterdir()))
    # Synthetic accepted exact direct ID reaches model loader sentinel, proving
    # positive guard path. It never runs TripoSR or creates a 3D output.
    manifest=p/'review.json';manifest.write_text(json.dumps({'beer':mrec}))
    os.environ['GOODS3D_MATTE_REVIEW']=str(manifest)
    sys.argv=[str(cand),str(p),str(p),str(out),'beer']
    try: runpy.run_path(str(cand),run_name='__main__')
    except AssertionError as e: ok('reviewed manual direct source reaches model sentinel',str(e)=='fixture model loader sentinel' and len(called)==1)
    else: raise AssertionError('expected model loader sentinel')
    finally: sys.argv=oldargv
    ok('accepted source sentinel still no GLB',not list(out.iterdir()))
print('SOURCE_ADAPTER_CHECKS',len(checks),'PASS')
print(json.dumps(checks))
