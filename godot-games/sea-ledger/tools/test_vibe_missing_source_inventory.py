import hashlib, json, tempfile, unittest
from pathlib import Path
from vibe_missing_source_inventory import build
class Inventory(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory(); self.root=Path(self.temp.name)
        (self.root/'data').mkdir();(self.root/'scripts').mkdir()
        self.cards={key:{'field':'Zoology'} for key in ['zoo_cod','am_cod_grand','zoo_manta','zoo_whale','zoo_lagoon_birds','zoo_eider','zoo_new_unknown']}
        for n in ('life','explore','sea_cards','story'):
            self.put('data/'+n+'.json',{'cards':self.cards if n=='life' else {},
                    'ports':{'london':{'kinds':['cod'],'common':['turkey'],'rare':[]}}} if n=='life' else {'cards':{}})
        self.put('data/knowledge.json',{'nodes':[]})
        self.put('data/animal_ready.json',[])
        (self.root/'scripts/fishing_view.gd').write_text('const MODEL := {"cod": "zoo_cod_original"}')
    def tearDown(self): self.temp.cleanup()
    def put(self,path,value):
        p=self.root/path;p.parent.mkdir(parents=True,exist_ok=True)
        p.write_bytes(json.dumps(value).encode() if not isinstance(value,bytes) else value)
    def scan(self):return build(self.root)
    def test_no_duplicate_fish_and_alias(self):
        self.put('tools/fish/references/cod_reference.png',b'original')
        self.put('assets/animals/zoo_cod_original.glb',b'GLB')
        r=self.scan()
        c=[x for x in r['inventory'] if x.get('species')=='cod']
        self.assertEqual(len(c),1);self.assertEqual(c[0]['card_ids'],['am_cod_grand','zoo_cod'])
        self.assertEqual(c[0]['activation'],'RUNTIME_LINKED_IN_SOURCE_SNAPSHOT')
        self.assertFalse(any(x['kind'].startswith('production') and x['species']=='cod' for x in r['requests']))
    def test_card_art_separate(self):
        self.put('assets/cards/zoo_cod.webp',b'card')
        r=self.scan();self.assertFalse(any(x['kind']=='card_art' and x['species']=='zoo_cod' for x in r['requests']))
        self.assertTrue(any(x['kind']=='production_reference' and x['species']=='cod' for x in r['requests']))
    def test_unknown_groups_hold(self):
        r=self.scan();self.assertTrue(any(x.get('state')=='HOLD_UNKNOWN_TAXON' for x in r['inventory']))
        self.assertFalse(any(x.get('species') in ('whale','lagoon_birds','new_unknown') and x['kind'].startswith('production') for x in r['requests']))
    def test_pending_exact_side_only(self):
        self.cards['zoo_flying_fish']={'field':'Zoology'}
        self.put('data/story.json',{'cards':self.cards})
        r=self.scan(); x=[x for x in r['requests'] if x['species']=='flying_fish' and x['kind'].startswith('production')]
        self.assertEqual(len(x),1);self.assertEqual(x[0]['kind'],'production_reference_supplement')
        self.assertEqual(x[0]['missing_views'],['front','dorsal'])
    def test_receipt_integrity_and_hold(self):
        raw=b'raw'
        self.put('tools/birds/references/turkey_reference.png',raw)
        p='tools/birds/references/turkey_reference.receipt.json'
        self.put(p,{'platform':'godot','species':'turkey','reference_sha256':hashlib.sha256(raw).hexdigest()})
        x=next(x for x in self.scan()['inventory'] if x.get('species')=='turkey')
        self.assertEqual(x['source_state'],'SOURCE_RECEIPT_VERIFIED_HOLD')
        self.put(p,{'platform':'godot','species':'WRONG','reference_sha256':hashlib.sha256(raw).hexdigest()})
        r=self.scan();x=next(x for x in r['inventory'] if x.get('species')=='turkey')
        self.assertEqual(x['source_state'],'HOLD_RECEIPT_MISMATCH')
        self.assertFalse(any(x['species']=='turkey' and x['kind'].startswith('production') for x in r['requests']))
    def test_old_source_recovery(self):
        self.put('data/life.json',{'cards':{},'ports':{'london':{'kinds':['cod'],'common':['wildduck'],'rare':[]}}})
        self.put('tools/birds/evidence/mallard_master_multiview_receipt.json',{'species':'wildduck','approved':False})
        r=self.scan();x=next(x for x in r['inventory'] if x.get('species')=='wildduck')
        self.assertEqual(x['source_state'],'HOLD_RECOVER_EXISTING_REFERENCE')
        self.assertFalse(any(x['species']=='wildduck' for x in r['requests']))
    def test_reject_wrong_pending(self):
        with self.assertRaises(ValueError):
            build(self.root,{'entries':[{'species':'turkey','path':'roblox/foo.png','git_blob':'a'*40,'views':['side']}]})
if __name__=='__main__':unittest.main()
