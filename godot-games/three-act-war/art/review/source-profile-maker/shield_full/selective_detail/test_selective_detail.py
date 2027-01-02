import pathlib,tempfile,json,unittest
import numpy as np
from PIL import Image
from unittest.mock import patch
import selective_detail as s
class TestExactFixture(unittest.TestCase):
    def test_exact_existing_source_roundtrip_and_fail_closed(self):
        import os
        inp=pathlib.Path(os.environ["SHIELD_V10"])
        with tempfile.TemporaryDirectory() as t:
            root=pathlib.Path(t);out=root/"fixture.glb"
            r=s.process(inp,out);self.assertEqual(r["status"],"HOLD_FIXTURE_NO_NEW_DETAIL")
            self.assertEqual(r["body_meshes_unchanged"],28);self.assertTrue(r["fixture_crop_pixels_exact"])
            self.assertTrue(r["original_binary_prefix_exact"]);self.assertLess(r["uv_roundtrip_max_px"],.001)
            self.assertFalse(r["visual_approval"])
            with self.assertRaisesRegex(ValueError,"refuse overwrite"):s.process(inp,out)
            bad=root/"tamper.glb";bad.write_bytes(inp.read_bytes()+b"\0")
            with self.assertRaisesRegex(ValueError,"exact V10"):s.process(bad,root/"bad.glb")
            with self.assertRaisesRegex(ValueError,"both supplement"):s.process(inp,root/"bad.glb",manifest=root/"missing.json")
    def test_existing_source_crop_exercises_masked_overlay_only(self):
        # Deliberately mocked intake receipt for technical test ONLY. Uses existing
        # original atlas pixels; not new high-resolution source or alignment proof.
        import os
        inp=pathlib.Path(os.environ["SHIELD_V10"]);j,b=s.load(inp);orig,_,_,masks=s.analyze(j,b)
        with tempfile.TemporaryDirectory() as t:
            root=pathlib.Path(t);manifest=root/"detail.json";registration=root/"registration.json"
            charts={k:orig.crop(v).resize(((v[2]-v[0])*2,(v[3]-v[1])*2),Image.Resampling.BILINEAR) for k,v in s.CHARTS.items()}
            before={k:np.array(im).copy() for k,im in charts.items()}
            rs={};maps={};sizes={}
            for region,chart in s.MAPPINGS.items():
                box=masks[chart].getbbox()
                # Exact existing pixels from this chart; technical projection is
                # a smaller aligned-mask fixture, not semantic supplement.
                a,b,c,d=s.CHARTS[chart];x0=max(a+box[0],a+1);y0=max(b+box[1],b+1)
                x1=min(x0+20,c);y1=min(y0+20,d)
                # Choose a mask-supported region centered over the occupied mask.
                ys,xs=np.where(np.asarray(masks[chart])>0)
                x0=max(a,min(a+int(np.median(xs))-10,c-20));y0=max(b,min(b+int(np.median(ys))-10,d-20));x1=x0+20;y1=y0+20
                crop=orig.crop((x0,y0,x0+40,y0+40));f=root/(region+".png");crop.save(f)
                mask=Image.new("L",crop.size,255);mf=root/(region+"-mask.png");mask.save(mf)
                digest=s.sha(f.read_bytes());rs[region]={"file":f.name,"sha256":digest,"rect":[0,0,40,40]}
                maps[region]={"supplement_sha256":digest,"mask_file":mf.name,"mask_sha256":s.sha(mf.read_bytes()),"target_rect":[x0,y0,x1,y1]}
                sizes[region]={"crop_size":[40,40]}
            manifest.write_text(json.dumps({"regions":rs}));registration.write_text(json.dumps({"alignment_status":"SOURCE_ALIGNMENT_REVIEW_ONLY","maps":maps}))
            with patch("shield_detail_intake.evaluate",return_value={"status":"HOLD_SOURCE_ALIGNMENT_REVIEW","regions":sizes}):
                r=s.direct_supplement(inp,manifest,registration,charts,masks,2)
                self.assertEqual(set(r),set(s.MAPPINGS))
                for region,chart in s.MAPPINGS.items():
                    changed=np.any(np.array(charts[chart])!=before[chart],axis=2)
                    a,b,c,d=s.CHARTS[chart];x0,y0,x1,y1=maps[region]["target_rect"];allowed=np.zeros(changed.shape,bool)
                    allowed[(y0-b)*2:(y1-b)*2,(x0-a)*2:(x1-a)*2]=True
                    self.assertFalse(np.any(changed & ~allowed));self.assertFalse(np.any(changed & ~(np.asarray(masks[chart].resize(charts[chart].size,Image.Resampling.NEAREST))>0)))
                    self.assertGreater(r[region]["written_mask_pixels"],0)
                self.assertTrue(np.array_equal(np.array(charts["head_back"]),before["head_back"]))
                maps["face_front"]["mask_sha256"]="0"*64;registration.write_text(json.dumps({"alignment_status":"SOURCE_ALIGNMENT_REVIEW_ONLY","maps":maps}))
                with self.assertRaisesRegex(ValueError,"mask SHA"):s.direct_supplement(inp,manifest,registration,charts,masks,2)
if __name__=="__main__":unittest.main()
