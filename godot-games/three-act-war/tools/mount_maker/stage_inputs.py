"""Copy exact approved source assets from the repository into a scratch intake."""
import argparse, shutil
from pathlib import Path
from mount_maker import SOURCE_GIT, exact
SOURCES={
 'horse.glb':'godot-games/sea-ledger/assets/beasts/horse.glb',
 'cavalry_horse.png':'godot-games/three-act-war/art/characters/maker-input/cavalry-v1/cavalry_horse.png',
 'knight_horse.png':'godot-games/three-act-war/art/characters/maker-input/knight-v1/knight_horse.png',
 'cavalry_horse_tack.png':'godot-games/three-act-war/art/characters/maker-input/accessories-v1/cavalry_horse_tack.png',
 'knight_horse_tack.png':'godot-games/three-act-war/art/characters/maker-input/accessories-v1/knight_horse_tack.png'}
def main():
 p=argparse.ArgumentParser();p.add_argument('repo',type=Path);p.add_argument('--output',type=Path,default=Path(__file__).resolve().parent/'input');a=p.parse_args()
 a.output.mkdir(parents=True,exist_ok=True)
 for n,src in SOURCES.items():
  b=exact(a.repo/src);target=a.output/n
  if target.exists():
   if target.read_bytes()!=b:raise ValueError('refusing to overwrite input: '+str(target))
   continue
  target.write_bytes(b);print(n,SOURCE_GIT[n])
if __name__=='__main__':main()
