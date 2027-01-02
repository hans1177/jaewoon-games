import json,tempfile,pathlib,unittest
from PIL import Image
import shield_detail_intake as gate
class GateTest(unittest.TestCase):
    def test_fails_closed(self):
        # Synthetic test fixtures only. Not original production source; no art generated.
        with tempfile.TemporaryDirectory() as t:
            root=pathlib.Path(t); original=root/"original.png"
            Image.new("RGB",(1536,1024),"white").save(original)
            old=gate.SOURCE_SHA
            try:
                gate.SOURCE_SHA=gate.sha(original)
                manifest=root/"detail.json"
                self.assertEqual(gate.evaluate(original,manifest)["status"],"HOLD_SOURCE_DETAIL_REQUIRED")
                sheet=root/"sheet.png";Image.new("RGB",(512,512),"gray").save(sheet)
                regs={name:{"file":"sheet.png","sha256":gate.sha(sheet),"rect":list(box),"native_detail_origin":"not_upscaled"}
                      for name,box in zip(gate.REQUIRED,[(0,0,200,220),(210,0,410,220),(0,230,150,440),(160,230,310,440)])}
                data={"asset_id":"shield","canonical_original_sha256":gate.SOURCE_SHA,"provenance":"user_provided","regions":regs}
                def check():
                    manifest.write_text(json.dumps(data));return gate.evaluate(original,manifest)
                r=check();self.assertEqual(r["status"],"HOLD_SOURCE_ALIGNMENT_REVIEW");self.assertFalse(r["visual_approval"])
                regs["hand_right"]["rect"]=[0,230,150,440];self.assertIn("overlapping",check()["reason"])
                regs["hand_right"]["rect"]=[160,230,200,300];self.assertIn("insufficient",check()["reason"])
                regs["hand_right"]["rect"]=[160,230,310,440];regs["hand_right"]["sha256"]="0"*64
                self.assertIn("SHA mismatch",check()["reason"])
                data["canonical_original_sha256"]="0"*64;self.assertIn("not bound",check()["reason"])
            finally: gate.SOURCE_SHA=old
if __name__=="__main__": unittest.main()

