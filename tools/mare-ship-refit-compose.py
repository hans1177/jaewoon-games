#!/usr/bin/env python3
"""Assemble exact Mare V5 refits from the refined hull and separate donors.

Run the existing V5 --refit-preview for basic p0, each basic plating level
and each cannon at p0, placing them into dirs named basic-p0, etc.
No upload is attempted. Select this output only after normal registration.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re

import numpy as np
import trimesh

CANNONS = ('basic', 'culverin', 'demi', 'carronade', 'steam_gun')
VARIANTS = {'full': 'models', 'mobile': 'models_mobile'}


def source(root, ship, cannon, plating, lod):
    spec = f'{cannon}-p{plating}'
    path = root / spec / VARIANTS[lod] / f'{ship}-refit-{spec}.glb'
    data = path.read_bytes()
    proof = json.loads(path.with_suffix('.glb.license.json').read_text(encoding='utf-8'))
    digest = hashlib.sha256(data).hexdigest()
    if ((proof['shipBlueprintId'], proof['cannon'], proof['plating'], proof['variant'])
            != (ship, cannon, plating, lod)
            or proof['sourceSha256'] != digest
            or proof['license'] != 'PROJECT_ORIGINAL_ART'
            or proof['referenceComparisonVerified'] is not True):
        raise ValueError(f'Invalid donor: {path}')
    scene = trimesh.load(path, force='scene', process=False)
    nodes = {}
    for node in sorted(scene.graph.nodes_geometry):
        matrix, name = scene.graph[node]
        prefix = ship + '_'
        if not name.startswith(prefix):
            raise ValueError(f'Unexpected geometry namespace: {name}')
        role, sep, _ = name[len(prefix):].partition('_')
        if not sep or role not in proof['meshRoles']:
            raise ValueError(f'Unexpected geometry role: {name}')
        nodes[node] = (name, role, matrix, scene.geometry[name])
    if {item[1] for item in nodes.values()} != set(proof['meshRoles']):
        raise ValueError(f'Missing geometry roles: {path}')
    return proof, nodes


def compose(root, output, ship, cannon, plating, lod):
    base, base_nodes = source(root, ship, 'basic', 0, lod)
    armor, armor_nodes = (source(root, ship, 'basic', plating, lod)
                          if plating else (base, base_nodes))
    armament, armament_nodes = (source(root, ship, cannon, 0, lod)
                               if cannon != 'basic' else (base, base_nodes))
    donors = (base, armor, armament)
    if len({item['parentSha256'] for item in donors}) != 1:
        raise ValueError(f'Incompatible donors: {ship}/{lod}')
    if plating and not any(row[1] == 'armor' for row in armor_nodes.values()):
        raise ValueError(f'Missing swappable armor: {ship}/{lod}/p{plating}')
    if any(row[1] == 'cannons' for row in base_nodes.values()) != any(
            row[1] == 'cannons' for row in armament_nodes.values()):
        raise ValueError(f'Unexpected armament added or removed: {ship}/{lod}')

    scene = trimesh.Scene()
    parts = [(node, row) for node, row in base_nodes.items() if row[1] not in ('armor', 'cannons')]
    parts += [(node, row) for node, row in armor_nodes.items() if row[1] == 'armor']
    parts += [(node, row) for node, row in armament_nodes.items() if row[1] == 'cannons']
    if len({row[0] for row in parts}) != len(parts):
        raise ValueError(f'Duplicate assembled nodes: {ship}/{lod}')
    for node, (name, _, transform, mesh) in parts:
        scene.add_geometry(mesh, node_name=node, geom_name=name, transform=transform)
    out = output / VARIANTS[lod] / f'{ship}-refit-{cannon}-p{plating}.glb'
    out.parent.mkdir(exist_ok=True, parents=True)
    data = scene.export(file_type='glb', include_normals=True)
    import io
    reopened = trimesh.load(io.BytesIO(data), file_type='glb', force='scene', process=False)
    triangles = sum(len(row[1][3].faces) for row in parts)
    if (not np.isfinite(reopened.bounds).all() or not np.allclose(scene.bounds, reopened.bounds, rtol=0, atol=1e-4)
            or set(reopened.graph.nodes_geometry) != set(scene.graph.nodes_geometry)
            or sum(len(reopened.geometry[reopened.graph[node][1]].faces)
                   for node in reopened.graph.nodes_geometry) != triangles):
        raise ValueError(f'Round-trip geometry changed: {out}')
    digest = hashlib.sha256(data).hexdigest()
    proof = dict(base, cannon=cannon, plating=plating, sourceSha256=digest, triangles=triangles,
                 cannonGeometryApplied=cannon != 'basic' and any(row[1][1] == 'cannons' for row in parts),
                 meshRoles=sorted({row[1][1] for row in parts}),
                 materialSources={key: value for donor in donors for key, value in donor.get('materialSources', {}).items()},
                 donorSha256={'base': base['sourceSha256'], 'armor': armor['sourceSha256'],
                              'cannonVisual': armament['sourceSha256']},
                 transform='original detailed V5 appearance assembled with exact armor and cosmetic cannon GLB geometry, retaining source origin',
                 source='derived from hash-verified original Mare V5 visual modules',
                 actualRobloxRuntimeVerified=False, visualQualityApproved=False, robloxPublishedVerified=False)
    out.write_bytes(data)
    out.with_suffix('.glb.license.json').write_text(json.dumps(proof, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    return reopened.extents, triangles, proof['meshRoles']


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--donors', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--cannon', choices=CANNONS, required=True)
    parser.add_argument('--plating', type=int, choices=range(4), required=True)
    parser.add_argument('ships', nargs='+')
    args = parser.parse_args()
    if args.donors.resolve() == args.output.resolve():
        parser.error('output and donors must differ')
    ships = args.ships
    if ships == ['all']:
        ships = sorted(p.name.removesuffix('-refit-basic-p0.glb') for p in
                       (args.donors / 'basic-p0' / 'models').glob('*-refit-basic-p0.glb'))
        if len(ships) != 36:
            parser.error('all requires the 36 base V5 hulls')
    if any(not re.fullmatch(r'[a-z0-9_]+', ship) for ship in ships):
        parser.error('invalid ship ID')
    for ship in ships:
        full, mobile = [compose(args.donors, args.output, ship, args.cannon, args.plating, lod)
                        for lod in VARIANTS]
        if (full[2] != mobile[2] or mobile[1] >= full[1] * .83
                or np.max(np.abs(full[0] - mobile[0]) / np.maximum(1, full[0])) > .025):
            raise ValueError(f'Mobile format does not match the full assembly: {ship}')
        print(ship, full[1], mobile[1], flush=True)


if __name__ == '__main__':
    main()
