#!/usr/bin/env python3
"""Read-only Godot Sea Ledger source requests (no generation, queue mutation or game activation).
Run from the game directory: python3 tools/vibe_missing_source_inventory.py --root .
Use --pending pending.json for a trusted, exact open-source-intake snapshot (schema below).
"""
import argparse
import hashlib
import json
import re
from datetime import datetime, timezone
from collections import defaultdict
from pathlib import Path

# Exact canonical card IDs, not name/prefix guesses. Regional cards may share a native
# model; ambiguous groups/fossils retain card art without inventing a singular species.
MARINE = {
 'fish': 'am_cod_grand zoo_barracuda zoo_cod zoo_flying_fish zoo_herring zoo_mackerel zoo_mahi zoo_manta zoo_salmon zoo_seahorse zoo_skate zoo_stingray zoo_swordfish zoo_tuna zoo_whale_shark pac_great_barrier_fish',
 'marine_mammal': 'pac_humpback pac_sea_otter am_manatee_carib zoo_blue_whale zoo_dolphin zoo_dugong zoo_manatee zoo_narwhal zoo_orca zoo_sea_lion zoo_seal zoo_sperm_whale zoo_walrus zoo_whale',
 'marine_reptile': 'am_turtle_green pac_marine_iguana zoo_sea_snake zoo_sea_turtle',
 'mollusk': 'zoo_cuttlefish zoo_giant_clam zoo_nautilus zoo_octopus zoo_oyster zoo_pearl_oyster zoo_squid_giant',
 'crustacean': 'am_lobster_spiny zoo_crab_hermit zoo_lobster zoo_lobster_blue',
 'cnidarian': 'am_manowar_jelly',
 'echinoderm': 'zoo_sea_cucumber',
 'freshwater_fish': 'am_piranha zoo_koi',
 'bird': 'am_bald_eagle am_condor am_flamingo_carib am_hummingbird am_macaw am_toucan pac_emu pac_kiwi pac_moa_bones zoo_albatross zoo_bird_paradise zoo_cormorant zoo_crane zoo_eider zoo_flamingo zoo_flamingo_lake zoo_frigatebird zoo_gannet zoo_gull zoo_lagoon_birds zoo_ostrich zoo_parrot zoo_peacock zoo_pelican zoo_penguin zoo_puffin zoo_sea_eagle zoo_stork zoo_tern',
}
# Existing Godot land knowledge IDs. Experiments/catalog/groups remain card art
# only; no invented singular species or legacy Roblox native adoption.
LAND = {
 'land_mammal': 'am_beaver am_bison am_jaguar am_llama am_moose am_sloth pac_kangaroo pac_koala pac_platypus pac_tasmanian_devil zoo_arctic_fox zoo_barbary_ape zoo_beaver zoo_bengal_tiger zoo_elephant zoo_elk zoo_giant_panda zoo_hippo zoo_indian_elephant zoo_macaque zoo_orangutan zoo_oryx zoo_polar_bear zoo_reindeer',
 'land_domestic': 'zoo_camel',
 'land_reptile': 'am_anaconda am_iguana pac_giant_tortoise zoo_chameleon zoo_komodo',
 'insect': 'pac_birdwing zoo_redi_experiment zoo_surinam_insects',
}
TAXON = {i: g for g, ids in {**MARINE,**LAND}.items() for i in ids.split()}
LAND_CATEGORIES=set(LAND)
HUNT_LAND=set('bear bison boar buffalo cheetah deer fox hyena jaguar leopard lion moose reindeer tiger wolf'.split())
# The ten existing Godot beast models are exact canonical inventory targets,
# not all literally domestic: rabbit/zebra are existing non-hunt animals.
DOMESTIC_EXISTING=set('cow sheep goat horse pig ox dog cat rabbit zebra'.split())
DOMESTIC_TRAFFIC={'camel','mule'}
# Distinct authored card IDs, but possible overlapping taxon with no proven
# shared model binding. Preserve targets and suppress duplicate source orders.
LAND_ALIAS_UNCONFIRMED={}
DOMESTIC_ROLES={**{s:'livestock' for s in ('cow','sheep','goat','horse','pig','ox')},'dog':'companion','cat':'companion','rabbit':'existing_nonhunt','zebra':'existing_nonhunt','camel':'traffic','mule':'traffic'}
# Regional card aliases are explicit, not inferred from generic card labels.
ALIASES = {'am_cod_grand':'cod', 'am_manatee_carib':'manatee', 'am_turtle_green':'green_turtle',
 'am_lobster_spiny':'lobster_spiny', 'am_manowar_jelly':'manowar_jelly', 'am_piranha':'piranha',
 'am_bald_eagle':'bald_eagle','am_condor':'condor','am_flamingo_carib':'cflamingo',
 'am_hummingbird':'hummingbird','am_macaw':'macaw','am_toucan':'toucan','pac_humpback':'humpback',
 'pac_sea_otter':'sea_otter','pac_marine_iguana':'marine_iguana','pac_emu':'emu','pac_kiwi':'kiwi',
 'zoo_peacock':'peafowl','zoo_sea_eagle':'seaeagle','zoo_flamingo_lake':'flamingo','zoo_lobster_blue':'lobster',
 # Explicit existing Godot Life keys. Reviewed elk/moose shared source;
 # Gothenburg Eurasian beaver stays distinct from North American am_beaver.
 'am_bison':'bison','am_jaguar':'jaguar','am_llama':'llama','am_moose':'moose','zoo_elk':'moose',
 'zoo_bengal_tiger':'tiger','zoo_reindeer':'reindeer','zoo_camel':'camel'}
GROUP = {'pac_great_barrier_fish','zoo_whale','zoo_lagoon_birds','pac_moa_bones','zoo_sea_turtle','zoo_redi_experiment','zoo_surinam_insects'}
BIRDS = set('turkey duck wildduck pheasant pigeon guineafowl goose quail peafowl macaw toucan ostrich seaeagle flamingo pelican cflamingo'.split())
OUTSIDE = set()
VIEWS = ['side','front','dorsal']
# Existing fusiform_stage.paths() consumes a preserved side plus corrected
# dorsal/front source, never a newly drawn generic three-view sheet.
FUSIFORM_DUAL_SOURCE={'barracuda','flying_fish','swordfish'}
LAND_VIEWS=['side','front','rear']
ID = re.compile(r'^[a-z0-9_]+$')
SHA = re.compile(r'^[0-9a-f]{40}$')

def load(path):
    return json.loads(path.read_text(encoding='utf-8'))

def land_review_key(root, species):
    # Existing explicit maker profiles are the authority for their distinct
    # canonical review resource (e.g. traffic mule and independent tiger).
    # Never infer a registry key from an unverified raw image filename.
    found=[]
    for rel in ('tools/beasts/quadruped_family_profiles.json','tools/beasts/equid_family_profiles.json','tools/beasts/camelid_family_profiles.json'):
        p=Path(root)/rel
        if not p.is_file() or p.is_symlink():continue
        try:
            row=load(p).get(species,{})
            key=row.get('asset_id')
            if not row.get('source_hold') and isinstance(key,str) and re.fullmatch(r'[a-z][a-z0-9_]{1,100}',key):
                found.append(key)
        except (ValueError,OSError,TypeError,AttributeError):continue
    if len(found)==1:return found[0]
    if species=='llama' and (Path(root)/'tools/beasts/llama_camelid_stage.py').is_file():return 'am_llama'
    return species if species.startswith(('am_','pac_','zoo_')) else 'zoo_'+species

def bird_review_key(root, species):
    # Only explicit installed known-family profile catalogs, not raw receipts.
    found=[]
    for rel,schema in (('tools/birds/raptor_family_profiles.json','sea-ledger-raptor-family-profile-v1'),
                       ('tools/birds/ratite_family_profiles.json','sea-ledger-ratite-family-profile-v1'),
                       ('tools/birds/hummingbird_family_profiles.json','sea-ledger-hummingbird-family-profile-v1'),
                       ('tools/birds/peafowl_family_profiles.json','sea-ledger-peafowl-closed-train-profile-v1')):
        p=Path(root)/rel
        if p.is_file() and not p.is_symlink():
            try:
                d=load(p);row=d.get('profiles',{}).get(species,{})
                k=row.get('card')
                if d.get('schema')==schema and row.get('runtime_species')==species and isinstance(k,str) and re.fullmatch(r'[a-z][a-z0-9_]{1,100}',k):found.append(k)
            except (ValueError,OSError,TypeError,AttributeError):pass
    if len(found)==1:return found[0]
    if species=='peafowl' and (Path(root)/'tools/birds/peafowl_family_stage.py').is_file():return 'zoo_peacock'
    return 'zoo_'+species

def corrected_bird_reference(root,species,card_ids,*,listed_paths=None):
    """Mirror only the dispatcher's existing named corrected source selectors.
    A missing archived correction requests recovery, never a generic redraw.
    """
    listed=set(listed_paths or ())
    for maker,profile,schema,suffix in (
        ('crane_wading_stage','crane_wading_profile.json','sea-ledger-wading-family-profiles-v1','_pose_corrected_reference.png'),
        ('tern_seabird_stage','tern_seabird_profiles.json','sea-ledger-tern-seabird-profile-v1','_complete_views_reference.png')):
        directory='tools/birds/'
        stage=directory+maker+'.py';p=Path(root)/(directory+profile)
        if not ((Path(root)/stage).is_file() or stage in listed) or not p.is_file() or p.is_symlink():continue
        try:
            d=load(p);row=d.get('profiles',{}).get(species,{})
            if d.get('schema')!=schema or row.get('card') not in card_ids or row.get('runtime_species',species)!=species:continue
            if not isinstance(row.get('source_sha256'),str) or not re.fullmatch(r'[0-9a-f]{64}',row['source_sha256']):continue
            if not all(isinstance(row.get(k),str) and SHA.fullmatch(row[k]) for k in ('source_git_blob','receipt_git_blob')):continue
            return directory+'references/'+species+suffix
        except (ValueError,OSError,TypeError,AttributeError):continue
    return None

def registered_bird_binding(root, species, card_ids, models, *, listed_paths=None):
    """Existing canonical registration is stronger than a guessed review key.
    Read-only inventory classification; never authorize a producer or spawn.
    Require an exact existing model path and a unique compatible bird slot.
    """
    if not isinstance(models,dict):return None
    listed=set(listed_paths or ())
    matches=[]
    for key,row in models.items():
        if (not isinstance(key,str) or not re.fullmatch(r'[a-z][a-z0-9_]{1,100}',key) or not isinstance(row,dict)
            or any(not isinstance(row.get(k),str) or not re.fullmatch(r'[0-9a-f]{64}',row[k])
                   for k in ('candidate_sha256','source_sha256','registration_proof_sha256'))):continue
        slot=row.get('canonical_bird_slot')
        if not isinstance(slot,dict):continue
        card=slot.get('card_id');life=slot.get('life_species')
        if (card is None and life is None or card is not None and card not in card_ids
            or life is not None and life!=species):continue
        held=row.get('route')=='asset_only'
        asset=key+('_review' if held else '_original')
        if row.get('asset')!=asset:continue
        if held:
            if row.get('status')!='ASSET_REGISTERED_REVIEW_HOLD' or row.get('production_activation') is not False or row.get('visual_approval') is not False:continue
        elif row.get('route')!='knowledge_only' or row.get('status')!='REGISTERED_EXACT':continue
        path=('assets/vibe_review/' if held else 'assets/animals/')+asset+'.glb'
        p=Path(root)/path
        if p.is_symlink():continue
        # A declared but missing or locally corrupt GLB is not registration.
        if p.is_file():
            try:
                if hashlib.sha256(p.read_bytes()).hexdigest()!=row['candidate_sha256']:continue
            except OSError:continue
        elif path not in listed:continue
        matches.append((key,path))
    return matches[0] if len(matches)==1 else None

def marine_review_key(root,species):
    if species=="sea_otter":
        p=Path(root)/"tools/fish/sea_otter_family_profile.json"
        if p.is_file() and not p.is_symlink():
            try:
                d=load(p);row=d.get("profile",{})
                if d.get("schema")=="sea-ledger-sea-otter-source-profile-v1" and row.get("key")=="pac_sea_otter" and row.get("source_asset_key")=="zoo_sea_otter":return "pac_sea_otter"
            except (ValueError,OSError,TypeError,AttributeError):pass
    if species=="marine_iguana":
        p=Path(root)/"tools/fish/marine_iguana_profile.json"
        if p.is_file() and not p.is_symlink():
            try:
                d=load(p);row=d.get("profile",{})
                if d.get("schema")=="sea-ledger-marine-iguana-profile-v1" and row.get("key")=="pac_marine_iguana" and row.get("source_asset_key")=="zoo_marine_iguana":return "pac_marine_iguana"
            except (ValueError,OSError,TypeError,AttributeError):pass
    if species=="manowar_jelly":
        p=Path(root)/"tools/fish/float_tentacle_profile.json"
        if p.is_file() and not p.is_symlink():
            try:
                d=load(p);row=d.get("profiles",{}).get(species,{})
                if d.get("schema")=="sea-ledger-float-tentacle-profile-v1" and row.get("key")=="am_manowar_jelly" and row.get("source_asset_key")=="zoo_manowar_jelly":return "am_manowar_jelly"
            except (ValueError,OSError,TypeError,AttributeError):pass
    return "zoo_"+species

def summarize(root, inventory, *, listed_paths=None):
    """One count per existing species target; exact proof lower bounds only.
    Remote transient candidates are not in this checkout, so total-made is
    explicitly unknown. Tree membership and locally hashed files differ.
    """
    root=Path(root);listed=set(listed_paths or ())
    def exists(p):return (root/p).is_file() or p in listed
    def doc(p):
        try:
            v=load(root/p) if (root/p).is_file() else {}
            return v if isinstance(v,dict) else {}
        except (ValueError,OSError,TypeError):return {}
    def validsha(v):return isinstance(v,str) and re.fullmatch(r'[0-9a-f]{64}',v) is not None
    def local_hash_matches(p,want):
        try:return (root/p).is_file() and validsha(want) and hashlib.sha256((root/p).read_bytes()).hexdigest()==want
        except OSError:return False
    registry=doc('data/native_knowledge_models.json')
    models=registry.get('models',{}) if registry.get('schema')=='sea-ledger-native-knowledge-model-registry-v1' else {}
    prior=doc('data/native_asset_review_proof.json')
    reviewed=prior.get('reviewed_active_fish',{}) if prior.get('schema')=='sea-ledger-native-asset-review-proof-v1' else {}
    counts={}
    # UI classification only: exact existing card/species identities. Unknown
    # or conflicting aliases remain uncategorized rather than guessed.
    catalog_categories=dict(TAXON);ambiguous=set()
    def catalog_group(key,cat):
        if not isinstance(key,str) or not re.fullmatch(r"[a-z][a-z0-9_:]{0,100}",key) or key in ambiguous:return
        if key in catalog_categories and catalog_categories[key]!=cat:
            catalog_categories.pop(key,None);ambiguous.add(key)
        else:catalog_categories[key]=cat
    for r in inventory:
        if 'species' not in r:continue
        sp=r['species'];cat=r['category']
        bird_binding=registered_bird_binding(root,sp,r.get('card_ids',[]),models,listed_paths=listed) if cat=='bird' else None
        key=land_review_key(root,sp) if cat in LAND_CATEGORIES else ((bird_binding[0] if bird_binding else bird_review_key(root,sp)) if cat=='bird' else marine_review_key(root,sp))
        for catalog_id in [key,"hunt:"+sp]+list(r.get("card_ids",[])):
            catalog_group(catalog_id,cat)
        c=counts.setdefault(cat,{'target_total':0,'source_present':0,'source_verified':0,'source_missing':0,'source_partial_or_recovery':0,'source_alias_unconfirmed':0,
            'registered_catalog':0,'registered_hash_verified':0,'review_hold_registered':0,'knowledge_registered':0,
            'prior_baked_hash_verified':0,'legacy_model_present':0,'model_missing':0,'candidate_verified_minimum':0,'candidate_total':None})
        c['target_total']+=1
        source=r['source_path'];state=r['source_state']
        has_source=exists(source)
        c['source_present']+=int(has_source)
        c['source_missing']+=int(not has_source)
        c['source_partial_or_recovery']+=int(not has_source and state in ('PARTIAL_SOURCE','PENDING_COMPLETE_SOURCE_HOLD','HOLD_RECOVER_EXISTING_REFERENCE'))
        c['source_alias_unconfirmed']+=int(state=='HOLD_ALIAS_UNCONFIRMED')
        prior_row=reviewed.get(key,{}) if isinstance(reviewed,dict) else {}
        prior_source=(isinstance(prior_row,dict) and prior_row.get('proof')=='EXACT_REVIEWED_RECIPE_COMMITTED_IDENTITY' and prior_row.get('source_path')==source and local_hash_matches(source,prior_row.get('source_sha256')))
        c['source_verified']+=int(state=='SOURCE_RECEIPT_VERIFIED_HOLD' or prior_source)
        row=models.get(key,{}) if isinstance(models,dict) else {}
        registered=False;verified=False;held=False
        if isinstance(row,dict) and all(validsha(row.get(k)) for k in ('candidate_sha256','source_sha256','registration_proof_sha256')):
            held=row.get('route')=='asset_only'
            asset=key+('_review' if held else '_original')
            ok=(row.get('asset')==asset and ((held and row.get('status')=='ASSET_REGISTERED_REVIEW_HOLD' and row.get('production_activation') is False and row.get('visual_approval') is False) or (not held and row.get('route')=='knowledge_only' and row.get('status')=='REGISTERED_EXACT')))
            model=('assets/vibe_review/' if held else 'assets/animals/')+asset+'.glb'
            if ok and exists(model):
                verified=local_hash_matches(model,row['candidate_sha256'])
                registered=verified or not (root/model).is_file()
        prior_model=(isinstance(prior_row,dict) and prior_row.get('proof')=='EXACT_REVIEWED_RECIPE_COMMITTED_IDENTITY' and prior_row.get('runtime_path')==r['model_path'] and local_hash_matches(r['model_path'],prior_row.get('candidate_sha256')))
        native_paths={r['model_path'],'assets/animals/'+key+'_original.glb','assets/vibe_review/'+key+'_review.glb'}
        if cat=='bird':native_paths.update(('assets/animals/'+sp+'.glb','assets/beasts/'+sp+'.glb','assets/birds/'+sp+'.glb'))
        if cat in LAND_CATEGORIES:native_paths.update(('assets/animals/'+sp+'.glb','assets/beasts/'+sp+'.glb'))
        legacy=any(exists(path) for path in native_paths)
        if registered:
            c['registered_catalog']+=1;c['registered_hash_verified']+=int(verified)
            c['review_hold_registered']+=int(held);c['knowledge_registered']+=int(not held)
        elif prior_model and prior_source:c['prior_baked_hash_verified']+=1
        elif legacy:c['legacy_model_present']+=1
        else:c['model_missing']+=1
        c['candidate_verified_minimum']+=int(verified or (prior_model and prior_source))
    total={k:(None if k=='candidate_total' else sum(v[k] for v in counts.values())) for k in next(iter(counts.values()),{})}
    return {'schema':'sea-ledger-vibe-asset-counts-v1','scope':'source-checkout-with-tree-snapshot' if listed else 'source-checkout','unit':'unique canonical species/model target; card aliases merged, groups and fossils excluded',
            'category_counts':dict(sorted(counts.items())),'catalog_categories':dict(sorted(catalog_categories.items())),'total':total,'route_counts':route_counts(root,listed_paths=listed),'candidate_total_note':'Unknown: transient remote candidate receipts are not in this checkout; verified minimum counts only exact local registered or prior model/source proofs.',
            'catalog_note':'Registered catalog may include exact registry+tree path without local GLB bytes; registered_hash_verified requires local hash match. Source_present includes unverified/mismatched source bytes and tree paths; source_verified requires local hash proof. Legacy means current model path without exact current proof, not permission to delete.',
            'not_cataloged':['goods_source_inventory','unmapped_land_species'],'route_count_note':'Non-species route totals separate. Clothing shares body GLBs and material bindings are not full-outfit bake proof. Ships use current ShipFeel routing. Buildings count distinct native landmark/lighthouse paths only. Unknown source, exact bake proof and candidate totals are null.','game_activated':False}


def route_counts(root, *, listed_paths=None):
    """Non-species route units, separate from wildlife source counts."""
    root=Path(root); listed=set(listed_paths or ())
    def exists(p): return (root/p).is_file() or p in listed
    def read(p): return (root/p).read_text(encoding='utf-8')
    def count(paths, *, standins=0):
        present=[p for p in paths if p and exists(p)]
        return {'target_total':len(paths),'route_present':len(present),
                'unique_assets':len(set(present)),'stand_in':standins,
                'model_missing':len(paths)-len(present),'source_total':None,
                'bake_proof_verified':None,'candidate_total':None}
    result={}
    try:
        ships=load(root/'data/ports.json')['Ships']
        text=read('scripts/ship_feel.gd')
        match=re.search(r'const STAND_IN := (\{[\s\S]*?\})',text)
        if not match or 'STAND_IN.get(id, id)' not in text: raise ValueError('ship route changed')
        aliases=json.loads(match[1]); paths=[]; standins=0
        for sid in ships:
            if not ID.fullmatch(sid): raise ValueError('unknown ship id')
            a=aliases.get(sid,sid)
            if not ID.fullmatch(a): raise ValueError('unknown ship model')
            p='assets/ships/'+a+'.glb'
            if not exists(p):
                p='assets/ships/carrack-v5.glb'
                a='carrack-v5'
            paths.append(p)
            standins+=int(a!=sid and exists(p))
        result['ships']=count(paths,standins=standins)
    except (OSError,ValueError,KeyError,TypeError): pass
    try:
        # Reuse exact existing wardrobe route discovery, not a new roster.
        from people.active_outfit_discovery import extract_roles, block
        roles=extract_roles(read('scripts/port_folk.gd'))
        human=read('scripts/human.gd')
        if 'human_%s.glb" % look.sex' not in human: raise ValueError('body route changed')
        row=count(['assets/people/human_'+sex+'.glb' for sex,_ in roles])
        bindings=0; prefixes=set()
        for marker in ('const ACTIVE_GARMENT_BAKES := {','const ACTIVE_GARMENT_BAKES_F := {'):
            entries=re.findall(r'"([a-z0-9_:]+)"\s*:\s*\["([a-z0-9_]+)"',block(human,marker))
            if not entries: raise ValueError('unknown material declaration')
            for key,prefix in entries:
                if all(exists('assets/people/tex/'+prefix+s+'.jpg') for s in ('dif','nor','rou')):
                    bindings+=1; prefixes.add(prefix)
        row['material_bindings_present']=bindings
        row['unique_texture_sets']=len(prefixes)
        result['clothing']=row
    except (ImportError,OSError,ValueError,KeyError,TypeError): pass
    try:
        kits=load(root/'data/port_kits.json')['kits']
        ports=load(root/'data/ports.json')['Ports']
        main=read('scripts/main.gd')
        if '_place(T % kit.landmark' not in main or '_place(T % "london_bld_lighthouse"' not in main or 'landmark.visible = false' in main:
            raise ValueError('landmark route changed')
        names={kits.get(pid,kits.get('lisbon',{})).get('landmark') or 'london_bld_lighthouse' for pid in ports}
        if not all(re.fullmatch(r'[a-z0-9_]+',n) for n in names):
            raise ValueError('unknown landmark')
        paths=['assets/shared/town/'+n+'.glb' for n in sorted(names)]
        row=count(paths)
        # Shared assets materialize in existing build sync, not Git tree.
        if listed:
            row.update(route_present=None,unique_assets=None,model_missing=None)
        row['scope']='distinct current landmark/lighthouse routes only; procedural city, hidden plaza, terrain, sea and sky excluded'
        result['buildings']=row
    except (OSError,ValueError,KeyError,TypeError): pass
    return result

def build(root, pending=None, *, listed_paths=None):
    """listed_paths is an optional Git-tree snapshot for inventory audits only.
    Receipt bytes are always verified if physically present; a tree-only audit
    cannot claim receipt verification. Production scans omit listed_paths.
    """
    root = Path(root)
    listed = set(listed_paths or ())
    def exists(p): return (root / p).is_file() or p in listed
    cards, origins = {}, defaultdict(list)
    for name in ('life','explore','story','sea_cards'):
        source=load(root/'data'/f'{name}.json')
        for key, card in source['cards'].items():
            origins[key].append(name)
            cards[key]=card
    knowledge=load(root/'data/knowledge.json')
    life=load(root/'data/life.json')
    ready=set(load(root/'data/animal_ready.json'))
    fishing_text=(root/'scripts/fishing_view.gd').read_text(encoding='utf-8')
    match=re.search(r'const MODEL := \{([^\n]+)\}',fishing_text)
    if not match:
        raise ValueError('Fishing runtime schema changed; stop, do not issue a stale request')
    fishmap=dict(re.findall(r'"([^"]+)": "zoo_([a-z0-9_]+)_original"',match.group(1)))
    if not fishmap or set(k for p in life['ports'].values() for k in p.get('kinds',[]))-fishmap.keys():
        raise ValueError('Fishing runtime mapping incomplete; stop, do not issue duplicate requests')
    hunts=defaultdict(set)
    for port,p in life['ports'].items():
        for s in p.get('common',[])+p.get('rare',[]):
            if s in BIRDS or s in HUNT_LAND: hunts[s].add(port)
    # Input is evidence gathered from existing source intake/PRs, not approval.
    pend={}
    baseline=Path(__file__).with_name('vibe_pending_source_evidence.json')
    pending_entries=(load(baseline).get('entries',[]) if baseline.is_file() else []) + (pending or {}).get('entries',[])
    for e in pending_entries:
        species=e['species']; path=e['path']; sha=e['git_blob']; views=e['views']
        if not ID.fullmatch(species) or not SHA.fullmatch(sha) or not isinstance(views,list) or not views or set(views)-set(VIEWS+LAND_VIEWS):
            raise ValueError('Invalid pending exact source evidence')
        if path not in (f'tools/fish/ref/{species}.png',f'tools/birds/ref/{species}.png',
                        f'tools/fish/references/{species}_reference.png',f'tools/birds/references/{species}_reference.png',f'tools/beasts/ref/{species}_side.png',
                        f'tools/beasts/ref/{species}.png',f'tools/beasts/references/{species}_reference.png'):
            raise ValueError('Non-Godot / wrong species pending path')
        # Multiple pending entries may complement one another, never erase a supplied view.
        d=pend.setdefault(species,{'views':set(),'evidence':[]})
        d['views'].update(views)
        d['evidence'].append({'path':path,'git_blob':sha})
    inv,req=[],[]
    # Registry may be absent during a reduced checkout. Do not infer a model
    # from filename or use an unauthenticated receipt as a binding.
    registry_path=root/'data/native_knowledge_models.json'
    registry=load(registry_path) if registry_path.is_file() and not registry_path.is_symlink() else {}
    models=registry.get('models',{}) if registry.get('schema')=='sea-ledger-native-knowledge-model-registry-v1' else {}
    if not isinstance(models,dict):models={}
    def add(kind,species,category,card_ids,path,missing_views=None):
        req.append({'request_key':f'{kind}:{species}', 'kind':kind,'species':species,
                   'category':category,'card_ids':sorted(card_ids),'expected_path':path,
                   'missing_views':missing_views or [],'activation':False,'intent':'card_display' if kind=='card_art' else 'native_reference_intake'})
    species_rows={}
    for key,card in sorted(cards.items()):
        if key not in TAXON:
            if card.get('field')=='Zoology' and key not in OUTSIDE:
                inv.append({'card_id':key,'category':'unknown','state':'HOLD_UNKNOWN_TAXON'})
            continue
        category=TAXON[key]
        cp=f'assets/cards/{key}.webp'
        art=exists(cp)
        inv.append({'card_id':key,'category':category,'card_sources':origins[key],
                    'card_art':'PRESENT' if art else 'MISSING','card_path':cp,
                    'native_taxon':'GROUP_OR_RECORD_ONLY' if key in GROUP else 'SPECIES_OR_DEFINED_TAXON'})
        if not art: add('card_art',key,category,[key],cp)
        if key in GROUP: continue
        sp=ALIASES.get(key,key if category in LAND_CATEGORIES else key.removeprefix('zoo_'))
        row=species_rows.setdefault(sp,{'category':category,'card_ids':[]})
        if row['category']!=category: raise ValueError(f'Taxon conflict {sp}')
        row['card_ids'].append(key)
    for sp in fishmap.values():
        species_rows.setdefault(sp,{'category':'fish','card_ids':[]})
    # Life defines canonical hunt targets even when a port has not yet
    # selected that species (fox/reindeer today). No spawn is implied.
    for sp in sorted((set(life['species']) & (BIRDS|HUNT_LAND))):
        species_rows.setdefault(sp,{'category':'bird' if sp in BIRDS else 'land_mammal','card_ids':[]})
    for sp in sorted(DOMESTIC_EXISTING|DOMESTIC_TRAFFIC):
        species_rows.setdefault(sp,{'category':'land_domestic','card_ids':[]})
    for sp,row in sorted(species_rows.items()):
        cat=row['category']; ids=row['card_ids']; bird=cat=='bird';land=cat in LAND_CATEGORIES
        folder='beasts' if land else ('birds' if bird else 'fish')
        expected_views=LAND_VIEWS if cat in ('land_mammal','land_domestic') else VIEWS
        path=f'tools/{folder}/references/{sp}_reference.png'
        corrected=corrected_bird_reference(root,sp,ids,listed_paths=listed) if bird else None
        if corrected:path=corrected
        dual=cat=='fish' and sp in FUSIFORM_DUAL_SOURCE
        if dual:path=f'tools/fish/references/{sp}_dorsal_front_corrected_v1.png'
        legacy_sheet=f'tools/beasts/ref/{sp}.png' if land else ''
        side=f'tools/{folder}/ref/{sp}_side.png' if land else f'tools/{folder}/ref/{sp}.png'
        canonical_path=path
        supplements=[]
        # Earlier beast sheets use the animal name, with the exact card ID
        # recorded in their receipt. Keep the canonical file first.
        short=sp.partition('_')[2]
        named=f'tools/beasts/references/{short}_reference.png'
        if (land and ids==[sp] and sp.startswith(('am_','pac_','zoo_'))
                and re.fullmatch('[a-z0-9_]+',short) and not exists(path) and exists(named)):
            proof=root/named.replace('.png','.receipt.json')
            if proof.is_file():
                try: meta=load(proof)
                except (ValueError,OSError): meta=None
                if (isinstance(meta,dict) and meta.get('canonical_knowledge_card')==sp
                        and meta.get('species')==short and meta.get('reference')==Path(named).name
                        and meta.get('schema')=='sea-ledger-beast-reference-intake-v1'):
                    path=named
        actual_source=path
        receipts=[path.replace('.png','.receipt.json'), path.replace('.png','_receipt.json')]
        if land: receipts.append(path+'.receipt.json')
        receipt=next((p for p in receipts if exists(p)),receipts[0])
        recovery={'goose':'tools/birds/evidence/goose_v23_master_first_receipt.json',
                  'wildduck':'tools/birds/evidence/mallard_master_multiview_receipt.json',
                  'duck':'tools/birds/evidence/muscovy_v23_master_first_receipt.json'}
        old_receipt=recovery.get(sp,'')
        old_source=bool(old_receipt and exists(old_receipt))
        if bird:
            glb=f'assets/beasts/{sp}.glb'
            bird_glb=f'assets/birds/{sp}.glb'
            if exists(bird_glb): glb=bird_glb
        elif land:
            glb=f'assets/beasts/{sp}.glb'
            if not exists(glb) and exists(f'assets/animals/{sp}.glb'):glb=f'assets/animals/{sp}.glb'
            registry_key=land_review_key(root,sp)
            registered_path=f'assets/animals/{registry_key}_original.glb'
            if not exists(glb) and exists(registered_path):glb=registered_path
        else: glb=f'assets/animals/zoo_{sp}_original.glb'
        model=exists(glb)
        bird_binding=registered_bird_binding(root,sp,ids,models,listed_paths=listed) if bird else None
        if dual:
            # The adapter pins all three exact blobs (side, correction and
            # correction receipt). Presence is not semantic or source proof.
            # If any component is absent recover the retained source; never
            # order an incompatible generic replacement or duplicate draw.
            expected_receipt=path.replace('.png','_receipt.json')
            if exists(path) and exists(side) and exists(expected_receipt):
                state='DUAL_SOURCE_PAIR_PRESENT_HOLD'
            else:
                state='HOLD_RECOVER_EXISTING_REFERENCE'
        elif exists(path):
            state='SOURCE_PRESENT_HOLD'
            if exists(receipt):
                state='SOURCE_RECEIPT_PRESENT_UNVERIFIED'
                if (root/path).is_file() and (root/receipt).is_file():
                    try:
                        r=load(root/receipt)
                        raw=(root/path).read_bytes()
                        exact_id=r.get('species')==sp or r.get('runtime_species')==sp or r.get('target_asset_key') in ids or r.get('target_asset_key')==f'zoo_{sp}' or r.get('target_asset_key')==sp
                        if path!=canonical_path:
                            exact_id=r.get('canonical_knowledge_card')==sp and r.get('species')==short
                        exact_hash=r.get('reference_sha256',r.get('source_sha256'))
                        source_valid=r.get('platform')=='godot' and exact_id and hashlib.sha256(raw).hexdigest()==exact_hash
                        if land:
                            blob=hashlib.sha1(b'blob '+str(len(raw)).encode('ascii')+bytes([0])+raw).hexdigest()
                            beast_schema=r.get('schema')=='sea-ledger-beast-reference-intake-v1' and r.get('reference')==Path(path).name and r.get('reference_git_blob')==blob and r.get('bytes')==len(raw) and r.get('reference_origin') in ('generated_original','generated_original_composite','user_original','CC0')
                            art_schema=r.get('schema')=='sea-ledger-original-source-art-v1' and r.get('source_path')==path and r.get('source_git_blob')==blob and r.get('source_bytes')==len(raw) and r.get('project_original') is True and r.get('source_origin') in ('generated_original','generated_original_composite','user_original','CC0')
                            source_valid=source_valid and (beast_schema or art_schema) and sum(exists(p) for p in receipts)==1
                        state='SOURCE_RECEIPT_VERIFIED_HOLD' if source_valid else 'HOLD_RECEIPT_MISMATCH'
                    except (ValueError,OSError,TypeError): state='HOLD_RECEIPT_MISMATCH'
        elif land and exists(legacy_sheet):
            # The Godot beast producer uses these existing original reference
            # sheets. Exact bytes may be present but old receipts do not prove
            # new source/geometry quality. Recover/reuse, never redraw solely
            # because the newer canonical intake filename is absent.
            state='LEGACY_GODOT_SOURCE_PRESENT_HOLD';actual_source=legacy_sheet
        elif bird_binding or corrected:
            # A registered exact bird can use a corrected/archived source
            # instead of the older guessed sheet path. Recover those bytes;
            # do not request a replacement or mark the review asset active.
            state='HOLD_RECOVER_EXISTING_REFERENCE'
        elif old_source:
            # Committed producer receipt proves a source was already used, but the
            # reference bytes might be outside this checkout. Recover exact source
            # rather than ordering a duplicate; never claim old model approval.
            state='HOLD_RECOVER_EXISTING_REFERENCE'
        elif exists(side) or sp in pend:
            views=set(['side'] if exists(side) else []) | pend.get(sp,{}).get('views',set())
            missing=[v for v in expected_views if v not in views]
            state='PARTIAL_SOURCE' if missing else 'PENDING_COMPLETE_SOURCE_HOLD'
            if missing: add('production_reference_supplement',sp,cat,ids,path,missing)
        elif model or (land and exists(f'assets/vibe_review/{registry_key}_review.glb')):
            state='MODEL_PRESENT_SOURCE_UNKNOWN_HOLD'
        elif sp in LAND_ALIAS_UNCONFIRMED:
            state='HOLD_ALIAS_UNCONFIRMED'
        else:
            state='MISSING'
            add('production_reference',sp,cat,ids,path,expected_views)
        if path!=canonical_path and state=='SOURCE_RECEIPT_VERIFIED_HOLD':
            # Supplement only the missing angles. Presence never approves a bake.
            try: views={panel['view'] for panel in r['layout']['panels']}
            except (KeyError,TypeError):
                state='HOLD_RECEIPT_MISMATCH'
                views=set()
            missing=[]
            for view in expected_views:
                if view in views:continue
                extra=path.replace('_reference.png',f'_{view}_reference.png')
                proof=extra.replace('.png','.receipt.json')
                if not exists(extra):
                    missing.append(view)
                    continue
                if not (root/extra).is_file() or not (root/proof).is_file():
                    state='SOURCE_RECEIPT_PRESENT_UNVERIFIED'
                    continue
                try:
                    doc=load(root/proof)
                    raw=(root/extra).read_bytes()
                    blob=hashlib.sha1(b'blob '+str(len(raw)).encode('ascii')+bytes([0])+raw).hexdigest()
                    if (doc['schema']!=r['schema'] or doc['platform']!='godot'
                            or doc['reference_origin']!='generated_original'
                            or doc['canonical_knowledge_card']!=sp or doc['species']!=short
                            or doc['provenance']['conditioned_on_sha256']!=exact_hash
                            or doc['reference']!=Path(extra).name or doc['bytes']!=len(raw)
                            or doc['reference_git_blob']!=blob or doc['reference_sha256']!=hashlib.sha256(raw).hexdigest()
                            or doc['layout']['panels']!=[{'view':view,'region':'full'}]):
                        raise ValueError('supplement mismatch')
                    supplements.append(extra)
                except (KeyError,ValueError,OSError,TypeError):
                    state='HOLD_RECEIPT_MISMATCH'
            if missing and state=='SOURCE_RECEIPT_VERIFIED_HOLD':
                state='PARTIAL_SOURCE'
                target=path.replace('_reference.png',f'_{missing[0]}_reference.png') if len(missing)==1 else canonical_path
                add('production_reference_supplement',sp,cat,ids,target,missing)
        active=sp in fishmap.values() and model or sp in hunts and sp in ready and model
        inv.append({'species':sp,'category':cat,'card_ids':sorted(ids),'source_state':state,
                    'source_path':actual_source,'canonical_source_path':canonical_path,**({'supplement_paths':supplements} if supplements else {}),'side_path':side,'pending':pend.get(sp,{}).get('evidence',[]),'prior_source_receipt':old_receipt if old_source else None,
                    'model_path':glb,'native_model_present':model,
                    'registered_bird_model_path':bird_binding[1] if bird_binding else None,
                    'activation':'RUNTIME_LINKED_IN_SOURCE_SNAPSHOT' if active else 'NOT_VERIFIED_ACTIVE',
                    'hunt_ports':sorted(hunts.get(sp,set())),'hunt_defined':sp in life['species'],'domestic_role':DOMESTIC_ROLES.get(sp),'possible_shared_taxon_hold':LAND_ALIAS_UNCONFIRMED.get(sp),'fishing_runtime':sp in fishmap.values()})
    if len({r['request_key'] for r in req})!=len(req): raise ValueError('Duplicate request')
    return {'schema':'sea-ledger-vibe-missing-source-inventory-v1','scope':'godot-only-read-only',
            'canonical_card_count':len(cards),'knowledge_nodes':len(knowledge['nodes']),
            'requests':sorted(req,key=lambda r:r['request_key']),'inventory':inv,
            'counts':summarize(root,inv,listed_paths=listed),'generation_dispatched':False,'game_activated':False}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--root',type=Path,default=Path(__file__).resolve().parents[1])
    p.add_argument('--pending',type=Path,help='Exact pending intake manifest with entries containing species, path, git_blob, views')
    p.add_argument('--output',type=Path,help='Optional scratch output; stdout otherwise')
    p.add_argument('--audit-tree',type=Path,help='Git tree paths for audit only; no file receipt verification inferred')
    p.add_argument('--summary-only',action='store_true',help='Emit compact read-only source/model count snapshot without request rows')
    p.add_argument('--snapshot-commit',default='',help='Optional build source revision label, not proof')
    a=p.parse_args()
    result=build(a.root,load(a.pending) if a.pending else None,listed_paths=a.audit_tree.read_text().splitlines() if a.audit_tree else None)
    if a.snapshot_commit and not SHA.fullmatch(a.snapshot_commit):raise ValueError('Invalid build revision label')
    if a.summary_only:
        result['counts']['snapshot_utc']=datetime.now(timezone.utc).replace(microsecond=0).isoformat()
        result['counts']['snapshot_commit']=a.snapshot_commit or None
    data=json.dumps(result['counts'] if a.summary_only else result,ensure_ascii=False,indent=2)+'\n'
    if a.output:a.output.write_text(data,encoding='utf-8')
    else:print(data,end='')
if __name__=='__main__': main()
