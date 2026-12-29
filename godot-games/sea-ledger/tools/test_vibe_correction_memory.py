import json,os,tempfile,unittest
from pathlib import Path
from vibe_correction_memory import normalized,learn,select_and_claim
FIX=Path(os.getenv("VIBE_CORRECTION_FIXTURE_ROOT","/workspace/scratch/dbeb5ea28591"))
OBS=Path(os.getenv("VIBE_CORRECTION_OBSERVATIONS",str(Path(__file__).parent)))
def bundle(kind):
    if kind=="lobster":
        root=FIX/"lobster-auto-loop"
        return {"observation":OBS/"lobster_observation.json","source":root/"lobster_reference.png","controller":root/"crustacean_auto_repair.py","recipe":root/"crustacean_generator.py",
         "lods":{lod:{"before":root/("final_"+lod)/"baseline/zoo_lobster_original.glb","after":root/("final_"+lod)/"candidate/zoo_lobster_original.glb","receipt":root/("final_"+lod)/"auto_repair_receipt.json"} for lod in ("pc","mobile")}}
    r=FIX/"manta-candidate";s=FIX/"specialist-repair"
    return {"observation":s/"specialist_repair_fixture_receipt.json","source":r/"manta_reference_gpt.png","controller":s/"vibe_specialist_repair.py","recipe":r/"manta_profile.py","native_evidence":r/"manta_native_receipt.json",
            "lods":{lod:{"before":r/lod/"zoo_manta_original.glb","after":s/("actual-"+lod)/"candidate/zoo_manta_original.glb","receipt":s/("actual-"+lod)/"repair_receipt.json"} for lod in ("pc","mobile")}}
class CorrectionMemory(unittest.TestCase):
    def setUp(self):
        self.tmp=tempfile.TemporaryDirectory();self.d=Path(self.tmp.name)
    def tearDown(self):self.tmp.cleanup()
    def require(self,kind):
        b=bundle(kind)
        paths=[v for k,v in b.items() if k!="lods"]+[v for p in b["lods"].values() for v in p.values()]
        if not all(p.is_file() for p in paths):self.skipTest("actual external proof bundle unavailable")
        return b
    def test_lobster_exact_artifacts_and_duplicate(self):
        b=self.require("lobster");a=learn("lobster",b,self.d);self.assertEqual(a["lods"]["pc"]["before"]["neutral_bright"],1784)
        self.assertEqual(a["lods"]["pc"]["after"]["neutral_bright"],0);self.assertEqual(a["lods"]["mobile"]["before"]["neutral_bright"],720)
        self.assertFalse(a["game_accepted"]);self.assertTrue(a["new"]);self.assertFalse(learn("lobster",b,self.d)["new"])
    def test_actual_manta(self):
        b=self.require("manta");r=learn("manta",b,self.d)
        for lod in ("pc","mobile"):
            self.assertEqual(r["lods"][lod]["before"]["gap_filled_pixels"],29525);self.assertEqual(r["lods"][lod]["after"]["gap_filled_pixels"],2438)
        self.assertFalse(r["native_render_verified"]);self.assertFalse(r["visual_approval"])
    def test_forged_missing_tamper(self):
        b=self.require("lobster");p=self.d/"fake.json";d=json.loads(b["observation"].read_bytes());d["actual_runs"]["pc"]["candidate"]["measurement"]["neutral_bright_after"]=1;p.write_text(json.dumps(d))
        for bad in ({**b,"observation":p},{**b,"source":p},{**b,"recipe":p},{**b,"lods":{}},{**b,"lods":{**b["lods"],"pc":{**b["lods"]["pc"],"after":p}}}):
            with self.assertRaises(ValueError):learn("lobster",bad,self.d)
    def test_turkey_boundary(self):
        p=OBS/"turkey_observation.json"
        if not p.is_file():self.skipTest("frozen turkey observation unavailable")
        with self.assertRaisesRegex(ValueError,"HOLD_TURKEY"):normalized("turkey",{"observation":p})
    def test_fresh_detector_and_single_attempt(self):
        b=self.require("lobster");learn("lobster",b,self.d)
        # New source and current detector are explicitly synthetic for selector
        # mechanics. Teacher proof/real source/model artifacts are actual.
        src=self.d/"synthetic-new-source";src.write_bytes(b"synthetic-new-source")
        baseline=b["lods"]["pc"]["before"]
        def run(family="clawed_crustacean",species="lobster",cb=None,source=src):
            return select_and_claim("lobster",b,self.d,source=source,baseline_glb=baseline,family=family,species=species,lod="pc",measure_current=cb)
        def detector(req):return {**req,"real_measurement":True,"reason":"DETECTED_NEUTRAL_BRIGHT_PROJECTION_CONTAMINATION","neutral_bright_after":42,"source_detected_neutral_bright_pixels":55}
        self.assertEqual(run(species="shrimp",cb=detector)["reason"],"CROSS_SPECIES_OR_FAMILY_NOT_ALLOWED")
        self.assertEqual(run(cb=detector,source=b["source"])["reason"],"KNOWN_SOURCE_REPAIR_ALREADY_ATTEMPTED")
        self.assertEqual(run()["reason"],"FRESH_TRUSTED_DETECTOR_REQUIRED")
        self.assertEqual(run(cb=lambda r:{"real_measurement":True})["reason"],"FRESH_DEFECT_OR_EXACT_IDENTITY_NOT_PROVEN")
        self.assertEqual(run(cb=lambda r:{**detector(r),"neutral_bright_after":0})["reason"],"MEASURED_TARGET_DEFECT_NOT_PRESENT")
        good=run(cb=detector);self.assertEqual(good["status"],"RESERVED_ONE_MEASURED_HYPOTHESIS_ONLY");self.assertTrue(good["must_remeasure_candidate"])
        self.assertEqual(run(cb=detector)["reason"],"REPAIR_ALREADY_RESERVED_OR_ATTEMPTED_NO_RETRY")
if __name__=="__main__":unittest.main()
