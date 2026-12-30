#!/usr/bin/env python3
"""Original game-only meshes for the remaining 15 playable Mare hulls."""
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path

import numpy as np
import trimesh

# id, faction, form, rig, mast count, length, beam, height, deck identity
PROFILES = [
    ('fluyt','europe','cargo','square',3,40,13,30,'cargo'),
    ('frigate','europe','tall','square',3,48,13,36,'open'),
    ('galley','europe','low','lateen',2,43,8,20,'row'),
    ('xebec','middle_east','slim','lateen',3,42,10,30,'open'),
    ('brigantine','new_world','slim','mixed',2,39,10,31,'open'),
    ('junk','east_asia','cargo','junk',3,42,14,32,'bulkhead'),
    ('privateer','europe','slim','gaff',2,37,10,28,'open'),
    ('east_indiaman','europe','deep','square',3,49,16,37,'cargo'),
    ('corvette','europe','slim','square',3,39,10,31,'open'),
    ('nau','europe','tall','mixed',3,47,15,36,'cargo'),
    ('kadirga','middle_east','low','lateen',2,45,9,24,'row'),
    ('jahazi','africa','deep','lateen',2,44,13,35,'cargo'),
    ('kotia','southeast_asia','cargo','lateen',2,42,13,30,'bulkhead'),
    ('paddle_steamer','europe','cargo','steam',0,49,14,21,'paddle'),
    ('ironclad_frigate','europe','deep','steam',0,55,16,24,'iron'),
]
PALETTES = {
    'fluyt': ('pine','wood','darkwood'), 'frigate': ('black','wood','pale'),
    'galley': ('hull','red','ivory'), 'xebec': ('blue','pine','ivory'),
    'brigantine': ('hull','olive','cream'), 'junk': ('vermillion','hull','ivory'),
    'privateer': ('black','blue','sailshade'), 'east_indiaman': ('darkwood','red','pale'),
    'corvette': ('blue','white','pale'), 'nau': ('hull','vermillion','cream'),
    'kadirga': ('red','pine','gold'), 'jahazi': ('pine','cream','teal'),
    'kotia': ('wood','olive','pale'), 'paddle_steamer': ('darkwood','white','cream'),
    'ironclad_frigate': ('iron','black','bronze'),
}


def engine(path):
    spec = importlib.util.spec_from_file_location('mare_v5', path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def make_builder(mod):
    class LegacyBuilder(mod.Builder):
        def __init__(self, profile, plating, cannon):
            ship, faction, form, rig, masts, length, beam, height, deck = profile
            mod.STYLES[ship] = (form, rig, masts)
            super().__init__({'id': ship, 'faction': faction, 'stage': 4 if rig == 'steam' else 3,
                              'targetStuds': {'length': length, 'beam': beam, 'height': height}},
                             (cannon, plating))
            self.profile_deck = deck
            body, stripe, trim = PALETTES[ship]
            self.mat_override.update({'hull': body, 'hull2': stripe, 'pale': trim})

        def oars(self):
            if self.profile_deck != 'row':
                super().oars()
                return
            rig = self.rigtype
            self.rigtype = 'oar'
            super().oars()
            self.rigtype = rig

        def sails(self):
            if self.rigtype != 'steam':
                if self.id == 'brigantine':
                    self.role = 'masts'
                    x = self.L * .19
                    self.mast(x, self.H * .91)
                    self.role = 'rigging'
                    self.square_sail(x,self.H*.69,self.H*.40,self.B*1.10)
                    self.square_sail(x,self.H*.86,self.H*.72,self.B*.82)
                    x = -self.L * .22
                    self.role = 'masts'
                    self.mast(x,self.H*.83)
                    self.role = 'rigging'
                    self.gaff_sail(x,self.H*.84,self.L*.34)
                else:
                    super().sails()
                return
            self.role = 'rigging'
            length, b, deck = self.L, self.B, self.deck_y
            for x in ([-length*.12, length*.03] if self.profile_deck == 'iron' else [length*.04]):
                self.beam([x,deck+b*.16,0],[x,deck+b*.79,0],b*.08,'iron',10)
                self.beam([x,deck+b*.74,0],[x,deck+b*.81,0],b*.093,'black',10)
                self.beam([x,deck+b*.55,0],[x,deck+b*.58,0],b*.095,'bronze',10)

        def flags(self):
            if self.rigtype != 'steam':
                super().flags()
                return
            old_h = self.H
            self.H *= .50
            super().flags()
            self.H = old_h

        def fittings(self):
            super().fittings()
            length, b, deck = self.L, self.B, self.deck_y
            if self.profile_deck in ('cargo','bulkhead'):
                for q in ((-.23, .09) if self.profile_deck == 'cargo' else (-.31, -.1, .18)):
                    x=q*length
                    self.box(x,deck+b*.07,0,length*.10,b*.09,b*.38,'darkwood')
                    for k in range(5 if self.mobile else 9):
                        x2=x+length*.082*(k/(4 if self.mobile else 8)-.5)
                        self.box(x2,deck+b*.122,0,length*.006,b*.014,b*.35,'wood')
            if self.profile_deck == 'row':
                for q in np.linspace(-.54,.50,8):
                    x=q*length*.6
                    self.beam([x,deck+b*.055,-b*.35],[x,deck+b*.055,b*.35],b*.017,'darkwood',6)
            if self.profile_deck == 'paddle':
                self.role = 'oars'
                for side in (-1,1):
                    z=side*b*.53; x=-length*.065; y=deck+b*.035
                    self.beam([x,y,z-b*.13],[x,y,z+b*.13],b*.061,'iron',8)
                    rim=[]
                    for i in range(25):
                        a=2*np.pi*i/24
                        rim.append([x+b*.29*np.cos(a),y+b*.29*np.sin(a),z])
                    self.path(rim,b*.023,'bronze',6)
                    for i in range(8 if self.mobile else 12):
                        a=2*np.pi*i/(8 if self.mobile else 12)
                        e=[x+b*.29*np.cos(a),y+b*.29*np.sin(a),z]
                        self.beam([x,y,z],e,b*.022,'wood',6)
                        self.box(*e,b*.063,b*.045,b*.21,'darkwood')
                    self.arch(x,y,z,b*.70,b*.35,b*.23,'cream',segments=10)
            elif self.profile_deck == 'iron':
                self.role = 'deck'
                self.box(-length*.16,deck+b*.19,0,length*.16,b*.24,b*.5,'iron')
                for side in (-1,1):
                    self.path([[length*q,deck+b*.12,b*.44*side] for q in (-.31,-.12,.11,.33)],b*.014,'bronze',6)
                self.beam([-length*.44,deck,0],[-length*.44,deck+b*.81,0],b*.022,'iron',8)
    return LegacyBuilder


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--output',type=Path,required=True)
    ap.add_argument('--engine', type=Path, default=Path(__file__).with_name('mare-essentia-ship-v5.py'))
    ap.add_argument('--cannon', choices=('basic','culverin','demi','carronade','steam_gun'), default='basic')
    args=ap.parse_args()
    mod=engine(args.engine.resolve())
    mod.ROOT=args.output.resolve()
    builder=make_builder(mod)
    for profile in PROFILES:
        for stage in range(4):
            pair=[]
            for mobile in (False,True):
                obj=builder(profile,stage,args.cannon)
                obj.mobile=mobile
                path,info=obj.build()
                scene=trimesh.load(path,force='scene')
                if not np.isfinite(scene.bounds).all() or not all(m.is_winding_consistent for m in scene.geometry.values()):
                    raise ValueError(f'Invalid model {path}')
                roles=sorted({r['role'] for r in info})
                count=sum(len(m.faces) for m in scene.geometry.values())
                if 'hull' not in roles or ('armor' in roles)!=(stage>0):
                    raise ValueError(f'Missing hull or refit role: {path}')
                pair.append((scene.extents,count,roles))
                proof={'shipBlueprintId': profile[0], 'variant': 'mobile' if mobile else 'full', 'cannon':args.cannon,
                       'cannonGeometryApplied':args.cannon!='basic' and 'cannons' in roles,
                       'plating':stage, 'newOriginalModel': True, 'derived':False,
                       'license':'PROJECT_ORIGINAL_ART','author':'Original art for Mare Essentia',
                       'source':'Mare legacy fleet original visual modeling code',
                       'sourceSha256':hashlib.sha256(path.read_bytes()).hexdigest(),'triangles':count,'meshRoles':roles,
                       'materialSources':{k:v for r in info for k,v in r.get('textureSources',{}).items()},
                       'visualQualityApproved':False,'actualRobloxRuntimeVerified':False,'robloxPublishedVerified':False}
                path.with_suffix('.glb.license.json').write_text(json.dumps(proof,ensure_ascii=False,indent=2)+'\n')
            full,mobile=pair
            if (full[2]!=mobile[2] or mobile[1]>=full[1]*.83
                    or np.max(np.abs(full[0]-mobile[0])/np.maximum(1,full[0]))>.025):
                raise ValueError(f'PC/mobile mismatch: {profile[0]}/p{stage}')
            print(profile[0],stage,full[1],mobile[1],flush=True)


if __name__ == '__main__':
    main()
