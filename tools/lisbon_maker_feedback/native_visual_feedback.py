"""Optional exact native-raster maker advisory. Never a quality score or approval."""
import argparse, hashlib, json, math, zipfile
from pathlib import Path
from statistics import median
from PIL import Image

STAGE_ACTIONS={
 "BROW_PALETTE_MISMATCH": {"stage":"MATERIAL","action":"Resolve exact eyebrow material and source hair palette; modify only duplicated material binding, not shared skin or eye material.","next_receipt":"source material slot and albedo factor identity; same native camera/pose crops, verify other materials unchanged."},
 "ANGULAR_SKIRT_SILHOUETTE": {"stage":"SILHOUETTE","action":"Refine only existing skirt profile, seam and hem curves; preserve source waistband and movement envelope.","next_receipt":"same-view silhouette width at waist/hip/hem in mm, exact mesh hash, before/after side native raster; rerun sampled contacts."},
 "FANTASY_CUFF_BRACER": {"stage":"FORM","action":"Refine culturally dated textile cuff/bracer silhouette using exact donor geometry; avoid adding generic armor.","next_receipt":"exact source mesh and material mapping; front/side before-after raster; historical source review."},
 "BULKY_CUFF": {"stage":"FORM","action":"Reduce inflated cuff profile while retaining hand clearance; inspect elbow motion.","next_receipt":"cuff silhouette and hand clearance in mm; actual sampled flexion contacts plus same camera comparison."},
 "DARK_NECK_EDGE": {"stage":"DEFORMATION","action":"Refine exact existing neckline seam and inset geometry; retain neck and body skin bindings.","next_receipt":"sampled head/body inner seam and self-contact counts, neck edge clearance; native front/side walking frame evidence."}
}
def sha_bytes(b): return hashlib.sha256(b).hexdigest()
def sha_file(p):
 h=hashlib.sha256()
 with Path(p).open("rb") as f:
  for x in iter(lambda:f.read(1024*1024),b""):h.update(x)
 return h.hexdigest()
def exact_file(p,expected):
 if not Path(p).is_file() or Path(p).is_symlink() or sha_file(p)!=expected:raise ValueError("exact file digest mismatch")
def analyze(record,source_archive,scene_archive,screenshot,override_receipt=None):
 """Verify actual source/scene/raster before applying only matching advisory."""
 if record["authority"]!="PRIVATE_ADVISORY_ONLY" or record["production_approval"] is not False or record["xp"]!=0 or record["visual_verdict"]!="HOLD":raise ValueError("unexpected authority")
 if record["surface"]!="NATIVE_ISOLATED_REVIEW" or record["variant"] not in ("PERSISTED_SOURCE_ORIGINAL","DISPLAY_ONLY_PREVIEW"):raise ValueError("invalid surface")
 if record["variant"]=="DISPLAY_ONLY_PREVIEW":
  if override_receipt is None or not record.get("display_override_evidence_sha256"):raise ValueError("missing exact preview override")
  exact_file(override_receipt,record["display_override_evidence_sha256"])
  if Path(override_receipt).stat().st_size>100000:raise ValueError("oversized override receipt")
  proof=json.loads(Path(override_receipt).read_text())
  if proof.get("scene_sha256")!=record["scene_sha256"] or proof.get("screenshot_sha256")!=record["screenshot_sha256"] or proof.get("persistent_source_mutation") is not False:raise ValueError("override receipt scope mismatch")
 if record["variant"]=="PERSISTED_SOURCE_ORIGINAL" and (record.get("display_override_evidence_sha256") is not None or override_receipt is not None):raise ValueError("source/preview confused")
 exact_file(source_archive,record["source_archive_sha256"])
 exact_file(scene_archive,record["scene_archive_sha256"])
 with zipfile.ZipFile(scene_archive) as z:
  i=z.getinfo(record["scene_member"])
  if i.file_size>16*1024*1024:raise ValueError("scene exceeds bounded size")
  if sha_bytes(z.read(i))!=record["scene_sha256"]:raise ValueError("scene digest mismatch")
 exact_file(screenshot,record["screenshot_sha256"])
 with Image.open(screenshot) as im:
  if im.format!="PNG" or list(im.size)!=record["dimensions"] or im.width*im.height>2_000_000:raise ValueError("raster dimensions differ")
  im=im.convert("RGB")
  medians={}
  for name,box in record["reviewed_roi"].items():
   x,y,X,Y=box
   if not (0<=x<X<=im.width and 0<=y<Y<=im.height and (X-x)*(Y-y)<=10000):raise ValueError("invalid ROI")
   pixels=list(im.crop(box).getdata())
   medians[name]={"median_rgb_8bit":[float(median(p[c] for p in pixels)) for c in range(3)],"pixel_count":len(pixels)}
 # RGB only: lighting, camera and sample choice affect these values.
 # DO NOT use to score style, decide visual PASS, or infer material RGB.
 tasks=[dict(STAGE_ACTIONS[k],observed_issue=k) for k in record["observed_issues"]]
 return {"status":"HOLD_PRIVATE_ADVISORY","scene_sha256":record["scene_sha256"],"screenshot_sha256":record["screenshot_sha256"],"variant":record["variant"],"sampled_rgb_diagnostic":medians,"next_source_work":tasks,"next_native_stage":"Same exact camera/pose/full model and portrait capture on real renderer, independent visual reviewer; no automatic approval.","production_approval":False,"runtime_gameplay_pass":False,"xp":0}
def main():
 p=argparse.ArgumentParser(description=__doc__)
 for n in ("record","record-sha","source-archive","scene-archive","screenshot"):p.add_argument("--"+n,required=True)
 p.add_argument("--override-receipt")
 a=p.parse_args()
 try:
  exact_file(a.record,a.record_sha);record=json.loads(Path(a.record).read_text())
  print(json.dumps(analyze(record,a.source_archive,a.scene_archive,a.screenshot,a.override_receipt),indent=2))
 except (ValueError,KeyError,TypeError,OSError) as e:p.exit(1,str(e)+"\n")
 return 0
if __name__=="__main__":raise SystemExit(main())
