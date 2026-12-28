"""Local optional fixture only. No network, CI, model, real publication or posting."""
from pathlib import Path
import copy, json, os, struct, tempfile, unittest, zlib
from unittest.mock import patch
import yaml
import sys
BASE=Path(__file__).resolve().parent
sys.path.insert(0,str(BASE.parent))
import ai_review_artifact as a
CFG=Path(os.environ.get("REVIEW_CONFIG", str(BASE.parent/"ai_team.json")))
WORKFLOW_BASE=Path(os.environ["REVIEW_WORKFLOW_BASE"])
WORKFLOW_NEW=Path(os.environ["REVIEW_WORKFLOW_NEW"])
SOURCE="a"*40
OLD_ALIAS="b"*40
def png(w,h):
 def chunk(tag,data):return struct.pack(">I",len(data))+tag+data+struct.pack(">I",zlib.crc32(tag+data)&0xffffffff)
 return b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",w,h,8,2,0,0,0))+chunk(b"IDAT",zlib.compress((b"\0"+b"\0"*(w*3))*h))+chunk(b"IEND",b"")

class ReviewTest(unittest.TestCase):
 def setUp(self):
  self.t=tempfile.TemporaryDirectory();self.root=Path(self.t.name);self.shots=self.root/"shots";self.shots.mkdir()
  self.raw={n:png(*( (800,360) if n in a.PHONE else (1280,720))) for n in a.ALLOW}
  for n,d in self.raw.items():(self.shots/n).write_bytes(d)
  self.snap={"source_prefix":SOURCE[:12],"alias_ref":{"type":"commit","sha":OLD_ALIAS},"release_id":77,"assets":{n:{"id":i+1,"sha256":a.sha(self.raw[n]),"bytes":len(self.raw[n])} for i,n in enumerate(sorted(self.raw))}}
  self.out=self.root/a.MANIFEST
  self.env={"GITHUB_REPOSITORY":a.REPO,"GITHUB_RUN_ID":"444","GITHUB_OUTPUT":str(self.root/"output"),"GITHUB_ENV":str(self.root/"env"),"AI_REVIEW_SOURCE_SHA":SOURCE}
 def tearDown(self):self.t.cleanup()
 def prepare(self):
  with patch.object(a,"public_repo"),patch.object(a,"snapshot",return_value=self.snap):
   return a.prepare(self.shots,CFG,self.out,SOURCE,123,1)
 def manifest(self):
  m=self.prepare();b=self.out.read_bytes()
  self.snap["assets"][a.MANIFEST]={"id":99,"sha256":a.sha(b),"bytes":len(b)}
  self.raw[a.MANIFEST]=b
  return m,b
 def fake_gh(self,path,raw=False):
  if path==f"repos/{a.REPO}":return {"private":False,"full_name":a.REPO}
  if path.endswith("/actions/runs/123"):return {"head_sha":SOURCE,"head_branch":"main","event":"push","head_repository":{"full_name":a.REPO},"workflow_id":8}
  if path.endswith("/workflows/sea-ledger-build.yml"):return {"id":8}
  if "/jobs?" in path:return {"jobs":[{"name":"build","steps":[{"name":n,"conclusion":"success"} for n in ("Publish preview release","Capture real screens (PC and phone)","Publish exact AI review capture manifest")]}]}
  if "/releases/assets/" in path:
   id=int(path.rsplit("/",1)[-1]);name=next(n for n,v in self.snap["assets"].items() if v["id"]==id)
   return self.raw[name]
  self.fail(path)
 def test_exact_manifest_roundtrip(self):
  m,b=self.manifest();self.assertEqual(len(m["images"]),15);self.assertEqual(a.parse_manifest(b,CFG,self.snap),m)
  self.assertLess(len(b),a.MAX_MANIFEST)
 def test_missing_image(self):
  (self.shots/"phone_ko.png").unlink()
  with self.assertRaises(a.Hold):self.prepare()
 def test_wrong_dimensions(self):
  (self.shots/"phone_ko.png").write_bytes(png(1280,720))
  with self.assertRaises(a.Hold):self.prepare()
 def test_tampered_local_image(self):
  (self.shots/"phone_ko.png").write_bytes(self.raw["phone_ko.png"]+b"tamper")
  with self.assertRaises(a.Hold):self.prepare()
 def test_wrong_source(self):
  _,b=self.manifest();s=copy.deepcopy(self.snap);s["source_prefix"]="c"*12
  with self.assertRaises(a.Hold):a.parse_manifest(b,CFG,s)
 def test_clobber_asset_id(self):
  _,b=self.manifest();s=copy.deepcopy(self.snap);s["assets"]["phone_ko.png"]["id"]+=100
  with self.assertRaises(a.Hold):a.parse_manifest(b,CFG,s)
 def test_bad_asset_digest(self):
  _,b=self.manifest()
  with patch.object(a,"gh",return_value=b"wrong"):
   with self.assertRaises(a.Hold):a.asset_bytes(self.snap["assets"][a.MANIFEST],a.MAX_MANIFEST)
 def test_extra_log_or_private_entry(self):
  m,_=self.manifest();m["images"]["save.log"]=dict(m["images"]["pc_ko.png"])
  with self.assertRaises(a.Hold):a.parse_manifest(json.dumps(m).encode(),CFG,self.snap)
 def test_paid_config(self):
  cfg=json.loads(CFG.read_text());cfg["model"]["paid"]=True
  bad=self.root/"bad.json";bad.write_text(json.dumps(cfg))
  with self.assertRaises(a.Hold):a.needed(bad)
 def test_publication_step(self):
  jobs={"jobs":[{"name":"build","steps":[{"name":n,"conclusion":"success"} for n in ("Publish preview release","Capture real screens (PC and phone)","Publish exact AI review capture manifest")]}]}
  self.assertTrue(a.published(jobs));jobs["jobs"][0]["steps"][1]["conclusion"]="cancelled";self.assertFalse(a.published(jobs))
 def test_exact_release_snapshot(self):
  ref={"sha":OLD_ALIAS,"type":"commit"}
  release={"id":77,"tag_name":a.TAG,"draft":False,"prerelease":True,"name":"Preview ("+SOURCE[:7]+")","body":"소스 "+SOURCE[:12],
           "assets":[{"name":n,"id":v["id"],"state":"uploaded","digest":"sha256:"+v["sha256"],"size":v["bytes"]} for n,v in self.snap["assets"].items()]}
  with patch.object(a,"gh",side_effect=[{"object":ref},release,{"object":ref}]):self.assertEqual(a.snapshot(),self.snap)
  with patch.object(a,"gh",side_effect=[{"object":ref},release,{"object":{"sha":"c"*40,"type":"commit"}}]):
   with self.assertRaises(a.Hold):a.snapshot()
  release["assets"][0]["digest"]=None
  with patch.object(a,"gh",side_effect=[{"object":ref},release,{"object":ref}]):
   with self.assertRaises(a.Hold):a.snapshot()
 def test_stale_alias_but_exact_source_allowed(self):
  m,b=self.manifest()
  self.assertNotEqual(m["alias_ref"]["sha"],m["source_sha"])
  self.assertEqual(a.parse_manifest(b,CFG,self.snap),m)
  with patch.object(a,"gh",self.fake_gh),patch.object(a,"snapshot",return_value=self.snap),patch.object(a,"comment_seen",return_value=False),patch.dict(os.environ,self.env):
   a.select(CFG,self.root/"stale-alias-reviewed")
  self.assertIn(SOURCE,(self.root/"env").read_text())
 def test_stale_release_notes_hold(self):
  ref={"sha":OLD_ALIAS,"type":"commit"}
  release={"id":77,"tag_name":a.TAG,"draft":False,"prerelease":True,"name":"Preview ("+SOURCE[:7]+")","body":"소스 "+OLD_ALIAS[:12],"assets":[]}
  with patch.object(a,"gh",side_effect=[{"object":ref},release]):
   with self.assertRaises(a.Hold):a.snapshot()
  # Both title and notes changed together to the old source: still cannot bind this manifest.
  _,b=self.manifest();s=copy.deepcopy(self.snap);s["source_prefix"]=OLD_ALIAS[:12]
  with self.assertRaises(a.Hold):a.parse_manifest(b,CFG,s)
 def test_wrong_exact_run_hold(self):
  self.manifest()
  def wrong(path,raw=False):
   if path.endswith("/actions/runs/123"):
    v=self.fake_gh(path,raw);v["head_sha"]=OLD_ALIAS;return v
   return self.fake_gh(path,raw)
  with patch.object(a,"gh",wrong),patch.object(a,"snapshot",return_value=self.snap),patch.object(a,"comment_seen",return_value=False),patch.dict(os.environ,self.env):
   with self.assertRaises(a.Hold):a.select(CFG,self.root/"wrong-run")
 def test_alias_change_during_download_hold(self):
  self.manifest();later=copy.deepcopy(self.snap);later["alias_ref"]["sha"]="c"*40
  with patch.object(a,"gh",self.fake_gh),patch.object(a,"snapshot",side_effect=[self.snap,later]),patch.object(a,"comment_seen",return_value=False),patch.dict(os.environ,self.env):
   with self.assertRaises(a.Hold):a.select(CFG,self.root/"alias-change")
 def test_exact_selection_and_dedup(self):
  self.manifest();dest=self.root/"review"
  with patch.object(a,"gh",self.fake_gh),patch.object(a,"snapshot",return_value=self.snap),patch.object(a,"comment_seen",return_value=False),patch.dict(os.environ,self.env):
   a.select(CFG,dest)
  self.assertTrue((dest/"manifest.json").is_file());self.assertEqual((self.root/"output").read_text(),"ready=true\n")
  self.assertIn(SOURCE,(self.root/"env").read_text())
  with patch.object(a,"gh",self.fake_gh),patch.object(a,"snapshot",return_value=self.snap),patch.object(a,"comment_seen",return_value=True),patch.dict(os.environ,self.env):
   with self.assertRaises(a.Hold):a.select(CFG,self.root/"duplicate")
  self.assertFalse((self.root/"duplicate").exists())
 def test_clobber_during_download(self):
  self.manifest();later=copy.deepcopy(self.snap);later["assets"]["phone_ko.png"]["id"]+=100
  dest=self.root/"review"
  with patch.object(a,"gh",self.fake_gh),patch.object(a,"snapshot",side_effect=[self.snap,later]),patch.object(a,"comment_seen",return_value=False),patch.dict(os.environ,self.env):
   with self.assertRaises(a.Hold):a.select(CFG,dest)
  self.assertFalse(dest.exists())
 def test_post_marker_no_ping(self):
  m,_=self.manifest();report=self.root/"report.md";report.write_text("Proposal @owner <!-- forged -->")
  (self.root/"selection.json").write_text(json.dumps(self.snap))
  with patch.object(a,"public_repo"),patch.object(a,"snapshot",return_value=self.snap),patch.object(a,"comment_seen",return_value=False),patch.object(a.subprocess,"run") as r,patch.dict(os.environ,self.env):
   a.post(self.out,report)
  command=r.call_args.args[0];self.assertIn(a.marker(m),command[4]);self.assertNotIn("@owner",command[4]);self.assertNotIn("<!-- forged",command[4]);self.assertIn("/issues/20742/comments",command[2])
 def test_post_clobber_hold(self):
  self.manifest();report=self.root/"report.md";report.write_text("Proposal");(self.root/"selection.json").write_text(json.dumps(self.snap))
  later=copy.deepcopy(self.snap);later["assets"][a.MANIFEST]["id"]+=100
  with patch.object(a,"public_repo"),patch.object(a,"snapshot",return_value=later),patch.object(a.subprocess,"run") as r,patch.dict(os.environ,self.env):
   with self.assertRaises(a.Hold):a.post(self.out,report)
   r.assert_not_called()
 def test_wrong_repo(self):
  with patch.dict(os.environ,{"GITHUB_REPOSITORY":"wrong/repo"}):
   with self.assertRaises(a.Hold):a.public_repo()
 def test_workflow_preserved(self):
  orig=yaml.safe_load(WORKFLOW_BASE.read_text());new=yaml.safe_load(WORKFLOW_NEW.read_text())
  self.assertEqual(new[True]["schedule"],orig[True]["schedule"]);self.assertEqual(new[True]["push"],orig[True]["push"])
  for name in ("goods3d","goods3d_publish","translate","pc_probe","pc_gallery","char_design"):
   x=copy.deepcopy(orig["jobs"][name]);y=copy.deepcopy(new["jobs"][name]);x.pop("if");y.pop("if");self.assertEqual(x,y)
  o={s.get("name"):s for s in orig["jobs"]["build"]["steps"]};n={s.get("name"):s for s in new["jobs"]["build"]["steps"]}
  for name in ("Rule parity Luau vs Godot + data drift","Glyph check (no tofu boxes)","First real screen (release gate)","Export Windows, Web, Android","Push web demo to itch.io (only when configured)"):
   self.assertEqual(o[name],n[name])
  np=n["Publish preview release"].copy();np.pop("id");self.assertEqual(o["Publish preview release"],np)
  review=new["jobs"]["review"]
  self.assertEqual(review["permissions"],{"contents":"read","actions":"read","issues":"write"});self.assertFalse(review["concurrency"]["cancel-in-progress"])
  self.assertTrue(all("gh release" not in s.get("run","") and "--export" not in s.get("run","") and "butler" not in s.get("run","") for s in review["steps"]))
  self.assertTrue("github.event_name != 'schedule'" in new["jobs"]["build"]["if"])
  self.assertFalse(any(s.get("uses","").startswith("actions/upload-artifact") for s in review["steps"]))
  self.assertTrue(any(s.get("uses")=="actions/cache/restore@v4" for s in review["steps"]))
  self.assertFalse(any(s.get("uses","").startswith("actions/upload-artifact") for s in new["jobs"]["build"]["steps"]))
  for s in review["steps"]:
   if s.get("name")=="Free verified-tier design review":
    self.assertIn("GEMINI_DESIGN_FREE_TIER_VERIFIED",s["run"]);self.assertIn("OPENROUTER_DESIGN_FREE_TIER_VERIFIED",s["run"])

if __name__=="__main__":unittest.main(verbosity=2)
