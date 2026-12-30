import tempfile, subprocess, unittest, json, io, os
from pathlib import Path
from PIL import Image, ImageDraw
from vibe_image_ingress import scan,hash256,gitblob,inspect_png
class TestIngress(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();base=Path(self.tmp.name)
        self.repo=base/"repo";self.game=self.repo/"godot-games/sea-ledger";self.out=base/"queue"
        self.game.mkdir(parents=True)
        subprocess.run(["git","init","-q",str(self.repo)],check=True)
        self.cards={"zoo_dolphin":{"field":"Zoology"},"zoo_orca":{"field":"Zoology"},"zoo_manta":{"field":"Zoology"},"zoo_whale":{"field":"Zoology"}}
        for n in ("life","explore","story","sea_cards"):
            self.write("data/"+n+".json",{"cards":self.cards,"ports":{"london":{"kinds":["cod"],"common":["turkey"],"rare":[]}},"species":{"turkey":{}}} if n=="life" else {"cards":{}})
        self.write("scripts/fishing_view.gd",b'const MODEL := {"cod": "zoo_cod_original"}')
        self.commit()
    def tearDown(self):self.tmp.cleanup()
    def write(self,p,v):
        p=self.game/p;p.parent.mkdir(parents=True,exist_ok=True);p.write_bytes(v if isinstance(v,bytes) else json.dumps(v).encode());return p
    def commit(self):
        subprocess.run(["git","-C",str(self.repo),"add","."],check=True)
        subprocess.run(["git","-C",str(self.repo),"-c","user.name=Fixture","-c","user.email=test@example.invalid","commit","-qm","fixture"],check=True)
    @staticmethod
    def png():
        im=Image.new("RGB",(640,480),(235,235,235));d=ImageDraw.Draw(im)
        d.ellipse((25,90,255,390),fill=(20,60,100));d.ellipse((355,25,580,195),fill=(20,60,100));d.ellipse((340,275,590,445),fill=(20,60,100));b=io.BytesIO();im.save(b,format="PNG");return b.getvalue()
    def result(self):return scan(self.game,self.out)
    def test_named_image_only_metadata_and_dedup(self):
        self.write("tools/fish/references/dolphin_reference.png",self.png())
        a=self.result();x=a["rows"][0];self.assertEqual(x["status"],"HOLD_METADATA_REQUEST")
        self.assertEqual(x["image"]["layout_diagnostic"],"THREE_COMPONENT_CANDIDATE")
        self.assertFalse(x["semantic_layout_verified"]);self.assertFalse(x["production_activation"])
        self.assertEqual(a["records"],self.result()["records"]);self.assertEqual(len(list(self.out.iterdir())),1)
    def test_invalid_id(self):
        self.write("tools/fish/references/whale_reference.png",self.png())
        self.assertEqual(self.result()["rows"][0]["reason"],"UNKNOWN_OR_WRONG_FAMILY_CANONICAL_SPECIES")
    def test_wrong_filename_and_family(self):
        self.write("tools/fish/references/dolphin.png",self.png());self.write("tools/birds/references/dolphin_reference.png",self.png()+b"x")
        self.assertEqual({r["reason"] for r in self.result()["rows"]},{"UNSUPPORTED_CANONICAL_FILENAME","UNKNOWN_OR_WRONG_FAMILY_CANONICAL_SPECIES"})
    def test_duplicate_across_ids(self):
        raw=self.png()
        self.write("tools/fish/references/dolphin_reference.png",raw);self.write("tools/fish/references/orca_reference.png",raw)
        self.assertEqual({r["status"] for r in self.result()["rows"]},{"HOLD_DUPLICATE_RAW"})
    def test_invalid_image_and_symlink(self):
        p=self.write("tools/fish/references/dolphin_reference.png",b"invalid")
        os.symlink(p,p.parent/"orca_reference.png")
        rows={x["source"].split("/")[-1]:x for x in self.result()["rows"]}
        self.assertEqual(rows["orca_reference.png"]["reason"],"UNSAFE_OR_OVERSIZE_SOURCE")
        self.assertEqual(rows["dolphin_reference.png"]["status"],"HOLD")
    def test_receipt_requires_exact_commit(self):
        raw=self.png();self.write("tools/fish/references/dolphin_reference.png",raw)
        r={"schema":"sea-ledger-original-source-art-v1","target_asset_key":"zoo_dolphin","platform":"godot",
           "source_sha256":hash256(raw),"source_git_blob":gitblob(raw),"source_bytes":len(raw),"source_origin":"user_original",
           "visual_approval":False,"production_activation":False}
        self.write("tools/fish/references/dolphin_reference_receipt.json",r)
        self.assertEqual(self.result()["rows"][0]["reason"],"EXACT_EXISTING_RECEIPT_IDENTITY_OR_SCOPE_MISMATCH")
        self.commit();self.assertEqual(self.result()["rows"][0]["status"],"EXISTING_RECEIPT_HANDOFF")
        # Existing discovery still validates semantic/layout/specialist proof; no bake here.
        self.assertFalse(self.result()["rows"][0]["native_bake_dispatched"])
        self.write("tools/fish/references/dolphin_reference.png",raw+b"x")
        self.assertEqual(self.result()["rows"][0]["reason"],"EXACT_EXISTING_RECEIPT_IDENTITY_OR_SCOPE_MISMATCH")
    def test_existing_runtime_no_duplicate(self):
        self.write("tools/fish/references/cod_reference.png",self.png());self.write("assets/animals/zoo_cod_original.glb",b"fixture")
        self.assertEqual(self.result()["rows"][0]["status"],"SKIP_EXISTING_RUNTIME")
    def test_external_only(self):
        with self.assertRaises(ValueError):scan(self.game,self.game/"external")
    def test_real_source_if_available(self):
        p=Path("/tmp/vibe-image-ingress/actual/dolphin_reference.png")
        q=p.with_name("dolphin_reference_receipt.json")
        if not p.is_file() or not q.is_file():self.skipTest("actual source download unavailable")
        raw=p.read_bytes();d=json.loads(q.read_bytes());self.assertEqual(hash256(raw),d["source_sha256"])
        self.write("tools/fish/references/dolphin_reference.png",raw)
        self.assertEqual(self.result()["rows"][0]["status"],"HOLD_METADATA_REQUEST")
        self.write("tools/fish/references/dolphin_reference_receipt.json",q.read_bytes());self.commit()
        self.assertEqual(self.result()["rows"][0]["status"],"EXISTING_RECEIPT_HANDOFF")
        # A checkout-only missing sidecar may recover exact current Git metadata
        # externally. No fabricated authority and no canonical file overwrite.
        (self.game/"tools/fish/references/dolphin_reference_receipt.json").unlink()
        row=self.result()["rows"][0]
        self.assertEqual(row["status"],"EXISTING_COMMITTED_RECEIPT_RECOVERY")
        self.assertEqual((self.out/row["recovered_receipt"]).read_bytes(),q.read_bytes())
        self.assertFalse((self.game/"tools/fish/references/dolphin_reference_receipt.json").exists())
if __name__=="__main__":unittest.main()
