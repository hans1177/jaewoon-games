import json, unittest
from pathlib import Path
from test_vibe_image_ingress import TestIngress as Base
from vibe_authenticated_upload import prepare,validate_handoff
class AuthenticatedUpload(unittest.TestCase):
    # Compose the same isolated real Git/catalog fixture, no game writes.
    def setUp(self):
        self.base=Base();self.base.setUp();self.game=self.base.game;self.out=self.base.out
        self.g=self.base
        life=json.loads((self.game/"data/life.json").read_bytes())
        life["ports"]["london"]["common"].extend(["duck","wildduck"])
        life["species"].update(duck={},wildduck={})
        self.g.write("data/life.json",life);self.g.commit()
    def tearDown(self):self.base.tearDown()
    def callback(self,origin="owner_attested_original",authenticated=True):
        def lookup(req):
            return {**req,"event_schema":"sea-ledger-verified-owner-upload-v1","authenticated_owner":authenticated,
                    "event_id":"fixture-verified-upload","source_record_id":"fixture-source-record",
                    "scope":"isolated_candidate_construction_only","origin_attestation":origin}
        return lookup
    def test_real_exact_dolphin_owner_claim_and_existing_receipt(self):
        p=Path("/tmp/vibe-image-ingress/actual/dolphin_reference.png");q=p.with_name("dolphin_reference_receipt.json")
        if not p.is_file() or not q.is_file():self.skipTest("real source absent")
        # Actual source bytes, simulated authenticated upload event (not a live transport).
        src=self.g.write("tools/fish/references/dolphin_reference.png",p.read_bytes())
        a=prepare(self.game,src,self.out,verify_upload=self.callback())
        self.assertEqual(a["status"],"PROVISIONAL_ATTEMPT_INTAKE")
        self.assertEqual(a["source_origin"],"user_original")
        self.assertEqual(a["recipe_route"],"SPECIALIST_EXACT_PROFILE_REQUIRED")
        self.assertFalse(a["rights_independently_verified"]);self.assertFalse(a["source_semantics_verified"])
        self.assertFalse(a["production_activation"])
        self.assertEqual(a,prepare(self.game,src,self.out,verify_upload=self.callback()))
        with self.assertRaises(ValueError):validate_handoff(self.out/a["workspace"]/a["attempt_job"],self.callback())
        self.g.write("tools/fish/references/dolphin_reference_receipt.json",q.read_bytes());self.g.commit()
        self.assertEqual(prepare(self.game,src,self.out)["status"],"EXISTING_AUTHORITATIVE_RECEIPT_HANDOFF")
    def test_generic_bird_handoff_and_reverify(self):
        p=self.g.write("tools/birds/references/duck_reference.png",self.g.png())
        a=prepare(self.game,p,self.out,verify_upload=self.callback("observed_first_party_generation"))
        self.assertEqual(a["recipe_route"],"GENERIC_EXTERNAL_BIRD");self.assertEqual(a["attempt_job"],"candidate_job.json")
        j=self.out/a["workspace"]/a["attempt_job"]
        job=validate_handoff(j,self.callback("observed_first_party_generation"))
        self.assertEqual(job["reference_review"],"approved_for_attempt")
        self.assertEqual(job["reference_origin"],"generated_original")
        self.assertFalse(job["visual_approval"])
        with self.assertRaises(ValueError):validate_handoff(j,self.callback(authenticated=False))
    def test_unknown_origin_auth_and_hash(self):
        p=self.g.write("tools/birds/references/duck_reference.png",self.g.png())
        for cb in (None,self.callback("unknown"),self.callback(authenticated=False),lambda req:{**self.callback()(req),"source_sha256":"0"*64}):
            a=prepare(self.game,p,self.out,verify_upload=cb)
            self.assertEqual(a["status"],"HOLD");self.assertEqual(a["reason"],"AUTHENTICATED_ORIGINAL_UPLOAD_ATTESTATION_REQUIRED")
    def test_invalid_structure(self):
        from PIL import Image
        import io
        b=io.BytesIO();Image.new("RGB",(640,480),"white").save(b,format="PNG")
        p=self.g.write("tools/birds/references/duck_reference.png",b.getvalue())
        a=prepare(self.game,p,self.out,verify_upload=self.callback())
        self.assertEqual(a["reason"],"STRUCTURAL_MULTIVIEW_LAYOUT_UNRESOLVED")
    def test_duplicate_raw(self):
        raw=self.g.png();p=self.g.write("tools/birds/references/duck_reference.png",raw)
        self.g.write("tools/birds/references/wildduck_reference.png",raw)
        self.assertEqual(prepare(self.game,p,self.out,verify_upload=self.callback())["reason"],"IDENTICAL_RAW_AT_OTHER_SOURCE_PATH")
    def test_tampered_handoff(self):
        p=self.g.write("tools/birds/references/duck_reference.png",self.g.png())
        a=prepare(self.game,p,self.out,verify_upload=self.callback());d=self.out/a["workspace"]
        (d/"source.png").write_bytes(b"tampered")
        with self.assertRaises(ValueError):validate_handoff(d/a["attempt_job"],self.callback())
if __name__=="__main__":unittest.main()
