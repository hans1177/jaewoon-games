import json,hashlib,pathlib
sha=lambda p:hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
L=json.load(open('lod-lineage.json'));N=json.load(open('near-uv-export-lineage.json'));F=json.load(open('far-uv-export-lineage.json'))
side={'source_head_sha256':sha('source-head.json'),'near':{'glb_sha256':N['glb_sha256'],'source_ids':L['near_source_ids_exact'],'uv_export_to_geometry_vertex':N['export_vertex_to_geometry_vertex']},'far':{'glb_sha256':F['glb_sha256'],'geometry_vertex_source_weights':L['source_weights'],'uv_export_to_geometry_vertex':F['export_vertex_to_geometry_vertex']}}
pathlib.Path('source-lod-compact-lineage.json').write_text(json.dumps(side,separators=(',',':')))
