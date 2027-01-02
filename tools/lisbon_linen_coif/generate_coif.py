#!/usr/bin/env python3
"""Exact-source private Lisbon coif generation; not a registration or production tool."""
import argparse, hashlib, json, os, re, shutil, stat, struct, subprocess, tempfile
from pathlib import Path

PINNED = {
    'geometry': ('cf714a6da1d90593fb319b26064d4b4a3ee8cb74030460cab1f229481a6140b5', 3_000_000),
    'attachment': ('a0350b78a944ca39b985e725950d88ee63a7c7e298b52e0d5410ac15a1ded64c', 4_096),
}
ARTIFACTS = ('coif_HOLD.blend', 'lisbon_linen_coif_HOLD.glb', 'reference_metrics.json')
EXPECTED_GLB_SHA = '137700744dc0c0f8bc2958fb4670b1324d7690ccf8b29e456551d43ac396c1e5'
def digest(data):
    return hashlib.sha256(data).hexdigest()
def read_pinned(path, key):
    expected, limit = PINNED[key]
    # Open read-only and refuse symlink or non-regular input. Read one bounded snapshot.
    flags = os.O_RDONLY | getattr(os, 'O_NOFOLLOW', 0)
    fd = os.open(path, flags)
    try:
        info = os.fstat(fd)
        if not stat.S_ISREG(info.st_mode) or not 0 < info.st_size <= limit:
            raise ValueError(f'{key}: bounded regular input required')
        with os.fdopen(fd, 'rb', closefd=False) as f:
            raw = f.read(limit + 1)
        if len(raw) > limit or digest(raw) != expected:
            raise ValueError(f'{key}: pinned SHA mismatch, HOLD')
        return raw
    finally:
        os.close(fd)

def verify_glb(path):
    raw = path.read_bytes()
    if len(raw) > 2_000_000 or len(raw) < 32 or raw[:4] != b'glTF':
        raise ValueError('Invalid GLB size/signature')
    _, version, size = struct.unpack_from('<4sII', raw)
    jlen, jtype = struct.unpack_from('<I4s', raw, 12)
    if version != 2 or size != len(raw) or jtype != b'JSON' or 20+jlen+8 > len(raw):
        raise ValueError('Invalid GLB framing')
    gltf = json.loads(raw[20:20+jlen])
    blen, btype = struct.unpack_from('<I4s', raw, 20+jlen)
    if btype != b'BIN\0' or 28+jlen+blen != len(raw):
        raise ValueError('Invalid binary chunk')
    if len(gltf.get('buffers',[])) != 1 or any('uri' in b for b in gltf['buffers']):
        raise ValueError('Non-embedded buffer forbidden')
    images = gltf.get('images',[])
    if len(images)!=2 or any('uri' in im or 'bufferView' not in im or im.get('mimeType')!='image/png' for im in images):
        raise ValueError('Expected two embedded original PNG textures')
    if len(gltf.get('meshes',[]))!=1 or len(gltf.get('nodes',[]))!=1 or len(gltf.get('materials',[]))!=2:
        raise ValueError('Expected single accessory mesh/node, two materials')
    if any(gltf.get(k) for k in ('animations','skins','cameras','extensions','extensionsRequired')):
        raise ValueError('Unexpected animation, skin, camera, extension')
    prims = gltf['meshes'][0]['primitives']
    if len(prims)!=2 or any(p.get('mode',4)!=4 or 'indices' not in p or 'targets' in p for p in prims):
        raise ValueError('Unexpected mesh topology')
    acc = gltf['accessors']
    indices = sum(acc[p['indices']]['count'] for p in prims)
    if indices != 3868*3:
        raise ValueError('Triangle count changed')
    actual_sha=digest(raw)
    if actual_sha != EXPECTED_GLB_SHA:
        raise ValueError('Export bytes differ from exact verified V3; HOLD')
    return {'sha256':actual_sha,'bytes':len(raw),'triangles':indices//3,'embedded_pngs':len(images),'materials':2}

def main():
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--geometry',type=Path,required=True)
    ap.add_argument('--attachment',type=Path,required=True)
    ap.add_argument('--output',type=Path,required=True,help='New directory; must not exist')
    ap.add_argument('--blender',type=Path,required=True,help='Trusted installed Blender 4.3.2 executable')
    a=ap.parse_args()
    # Validate before making any outputs. No existing directory overwrite.
    pinned={k:read_pinned(getattr(a,k),k) for k in PINNED}
    out=a.output.absolute()
    parent=out.parent.resolve(strict=True)
    if not parent.is_dir() or out.parent!=parent or out.name in ('','.','..'):
        raise ValueError('Use an absolute, direct existing output parent (no symlink path)')
    blender=a.blender.resolve(strict=True)
    if not blender.is_file() or not os.access(blender, os.X_OK):
        raise ValueError('Trusted Blender executable unavailable')
    builder=Path(__file__).resolve().with_name('build_coif.py')
    # Fresh exclusively-created private output, no writes to supplied sources.
    out.mkdir(mode=0o700,exist_ok=False)
    try:
        with tempfile.TemporaryDirectory(prefix='lisbon-coif-stage-',dir=parent) as tmp:
            stage=Path(tmp); build=stage/'build'; build.mkdir(mode=0o700)
            home=stage/'home'; home.mkdir(mode=0o700)
            scratch=stage/'scratch'; scratch.mkdir(mode=0o700)
            paths={k:stage/(k+'.json') for k in PINNED}
            for k,path in paths.items():
                path.write_bytes(pinned[k]); path.chmod(0o400)
            env={k:v for k,v in os.environ.items() if not k.startswith(('PYTHON','BLENDER','XDG_'))}
            env.update({'HOME':str(home),'XDG_CONFIG_HOME':str(home/'config'),'XDG_DATA_HOME':str(home/'data'),'XDG_CACHE_HOME':str(home/'cache'),'TMPDIR':str(scratch),'LC_ALL':'C','PYTHONHASHSEED':'0'})
            version=subprocess.run([str(blender),'--version'],env=env,cwd=stage,capture_output=True,text=True,timeout=30,check=True).stdout.splitlines()[0]
            if not re.fullmatch(r'Blender 4\.3\.2',version):
                raise ValueError(f'Expected Blender 4.3.2 exactly; got {version!r}')
            cmd=[str(blender),'--background','--factory-startup','--disable-autoexec','--threads','2','--python-exit-code','1','--python',str(builder),'--','--geometry',str(paths['geometry']),'--attachment',str(paths['attachment']),'--output',str(build)]
            r=subprocess.run(cmd,cwd=stage,env=env,capture_output=True,text=True,timeout=180)
            # Avoid exposing private staging path in output logs.
            log=(r.stdout+'\n'+r.stderr).replace(str(stage),'<isolated-stage>').replace(str(builder),'<build_coif.py>')
            (out/'build.log').write_text(log)
            if r.returncode:
                raise RuntimeError(f'Blender exit {r.returncode}; no candidate published')
            if set(x.name for x in build.iterdir())!=set(ARTIFACTS):
                raise ValueError('Unexpected output list; HOLD')
            metrics=json.loads((build/'reference_metrics.json').read_text())
            if metrics['vertices']!=1944 or metrics['triangles']!=3868 or metrics['head_intersection_pairs']!=0 or metrics['min_vertex_signed_clearance_m']<.0029:
                raise ValueError('Reference geometry hold')
            glb=verify_glb(build/'lisbon_linen_coif_HOLD.glb')
            manifest={'status':'PRIVATE_HOLD','blender':version,'source_sha256':{k:v[0] for k,v in PINNED.items()},'builder_sha256':digest(builder.read_bytes()),'reference_metrics':metrics,'glb':glb,'blend_sha256':digest((build/'coif_HOLD.blend').read_bytes()),'note':'This run checks one exact reference pose and embedded GLB structure. It does not authorize historical accuracy, final cloth/hat fit, game registration, or release.'}
            for name in ARTIFACTS:
                shutil.copyfile(build/name,out/name)
            (out/'manifest.json').write_text(json.dumps(manifest,sort_keys=True,indent=2)+'\n')
            print(json.dumps(manifest,sort_keys=True))
    except Exception:
        for name in ARTIFACTS:
            (out/name).unlink(missing_ok=True)
        (out/'FAILED_HOLD').write_text('Generation did not complete; no candidate is approved. Review build.log if present.\n')
        raise
if __name__=='__main__':
    main()
