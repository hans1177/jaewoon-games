"""Verify the material upgrade retained all preexisting geometry, images and animation bytes."""
import json, sys
from pathlib import Path
from upgrade import chunk, sha

source, target=map(Path,sys.argv[1:3])
rows=json.loads((target/'manifest.json').read_text())
for row in rows:
    orig=(source/row['file']).read_bytes(); new=(target/row['file']).read_bytes()
    oj,_=chunk(orig,12); nj,_=chunk(new,12)
    old_data,_=chunk(orig,20+len(oj)); new_data,_=chunk(new,20+len(nj))
    assert new_data.startswith(old_data)
    a,b=map(json.loads,(oj,nj))
    assert sha(orig)==row['source_sha256'] and sha(new)==row['output_sha256']
    for key in ('nodes','skins','animations','scenes'):
        assert a.get(key)==b.get(key), (row['file'],key)
    assert len(a['meshes'])==len(b['meshes'])
    for from_mesh,to_mesh in zip(a['meshes'],b['meshes']):
        assert len(from_mesh['primitives'])==len(to_mesh['primitives'])
        for p,q in zip(from_mesh['primitives'],to_mesh['primitives']):
            assert {k:v for k,v in p.items() if k!='attributes'}=={k:v for k,v in q.items() if k!='attributes'}
            assert all(q['attributes'].get(k)==v for k,v in p['attributes'].items())
    for v,w in zip(a.get('materials',[]),b.get('materials',[])):
        assert v.get('alphaMode')==w.get('alphaMode')
        av=v.get('pbrMetallicRoughness',{}); bv=w.get('pbrMetallicRoughness',{})
        assert av.get('baseColorFactor')==bv.get('baseColorFactor')
        if 'baseColorTexture' in av:
            assert av['baseColorTexture']==bv['baseColorTexture']
    for item in row['materials']:
        m=b['materials'][item['slot']]
        assert 'normalTexture' in m and 'metallicRoughnessTexture' in m['pbrMetallicRoughness']
print('Verified',len(rows),'GLBs and',sum(len(r['materials']) for r in rows),'upgraded slots')
