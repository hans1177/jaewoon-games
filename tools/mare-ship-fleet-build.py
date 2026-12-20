#!/usr/bin/env python3
"""Rebuild the component donors and all 36 × 5 × 4 × 2 assembled V5 GLBs."""
from argparse import ArgumentParser
from concurrent.futures import ThreadPoolExecutor
import os
from pathlib import Path
import subprocess
import sys

HERE = Path(__file__).resolve().parent
CANNONS = ('basic', 'culverin', 'demi', 'carronade', 'steam_gun')
DONORS = [('basic', p) for p in range(4)] + [(c, 0) for c in CANNONS[1:]]
ASSEMBLIES = [(c, p) for c in CANNONS for p in range(4)]


def main():
    p = ArgumentParser(description=__doc__)
    p.add_argument('--output', type=Path, required=True)
    p.add_argument('--jobs', type=int, default=4)
    p.add_argument('--ship', action='append', default=[])
    args = p.parse_args()
    if not 1 <= args.jobs <= 8:
        p.error('choose 1–8 workers')
    ships = args.ship or ['all']
    root = args.output.resolve()
    if root.exists() and any(root.iterdir()):
        p.error('use a new output directory')
    root.mkdir(parents=True, exist_ok=True)
    (root / 'assembled').mkdir()
    (root / 'parts').mkdir()
    env = dict(os.environ, OPENBLAS_NUM_THREADS='1')
    env.pop('MARE_REFIT_MATERIAL_CANDIDATES', None)

    def make_donor(spec):
        cannon, level = spec
        target = root / 'donors' / f'{cannon}-p{level}'
        with (root / f'donor-{cannon}-p{level}.log').open('w', encoding='utf-8') as log:
            subprocess.run([sys.executable, HERE / 'mare-essentia-ship-v5.py',
                            '--refit-preview', '--cannon', cannon, '--plating', str(level), *ships],
                           env=dict(env, MARE_V5_BUILD_DIR=str(target)), stdout=log,
                           stderr=subprocess.STDOUT, check=True)
        subprocess.run([sys.executable, HERE / 'mare-ship-refit-parts.py', '--source', target,
                        '--output', root / 'parts'], env=env, check=True)

    def make_assembly(spec):
        cannon, level = spec
        target = root / 'assembled' / f'{cannon}-p{level}'
        target.mkdir()
        with (root / f'assembly-{cannon}-p{level}.log').open('w', encoding='utf-8') as log:
            subprocess.run([sys.executable, HERE / 'mare-ship-refit-compose.py', '--donors',
                            root / 'donors', '--output', target, '--cannon', cannon,
                            '--plating', str(level), *ships], env=env, stdout=log,
                           stderr=subprocess.STDOUT, check=True)

    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        list(pool.map(make_donor, DONORS))
        list(pool.map(make_assembly, ASSEMBLIES))

    num_ships = 36 if ships == ['all'] else len(ships)
    delivered = sum(1 for _ in (root / 'assembled').glob('*/*/*.glb.license.json'))
    if delivered != num_ships * len(ASSEMBLIES) * 2:
        raise RuntimeError(f'Incomplete output: {delivered} assembled files')
    print(f'{delivered} assembled GLBs plus the original-scale parts')


if __name__ == '__main__':
    main()
