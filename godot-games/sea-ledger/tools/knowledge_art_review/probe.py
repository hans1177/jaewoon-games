"""Mock source/publication mechanics; no real generation, exposure, network or board action."""
from pathlib import Path
import base64,hashlib,json,os,tempfile,unittest,sys
from unittest.mock import patch
from PIL import Image
BASE=Path(__file__).resolve().parent
sys.path.insert(0,str(BASE.parent))
import knowledge_art_gate as k
import ai_review_artifact as a
SOURCE="a"*40
BLOB="b"*40
CFG=Path(os.environ.get("KNOWLEDGE_CONFIG",str(BASE.parent/"knowledge_art.json")))
class Test(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.root=Path(self.tmp.name);self.work=self.root/"work";self.work.mkdir()
  self.assets=[];self.calls=[]
  self.producer={n:"e"*40 for n in k.RELEVANT};self.producer[k.CONFIG]=k.git_blob(CFG.read_bytes())
  self.env={"GITHUB_REPOSITORY":a.REPO,"GITHUB_SHA":SOURCE,"GITHUB_RUN_ID":"123","GITHUB_RUN_ATTEMPT":"1","GITHUB_RUN_NUMBER":"456","GITHUB_OUTPUT":str(self.root/"output"),"GITHUB_ENV":str(self.root/"env")}
 def tearDown(self):self.tmp.cleanup()
 def put(self,*paths):
  for p in paths:
   p=Path(p);self.assertFalse(any(x["name"]==p.name for x in self.assets));self.calls.append(p.name)
   self.assets.append({"name":p.name,"id":len(self.assets)+1,"state":"uploaded","digest":"sha256:"+a.sha(p.read_bytes()),"size":p.stat().st_size})
 def preflight(self,mode):
  with patch.dict(os.environ,self.env),patch.object(a,"public_repo"),patch.object(k,"main_ref",return_value=SOURCE),patch.object(k,"current_missing",return_value=BLOB),patch.object(k,"source_blobs",return_value=self.producer),patch.object(k,"release_assets",side_effect=lambda:(77,list(self.assets))),patch.object(k,"put",side_effect=self.put):
   k.preflight(CFG,self.work,mode)
 def fixture(self):
  self.preflight("schedule");proof=self.work/"knowledge_missing_proof.json";out=self.root/"concepts";raw=out/"_raw";raw.mkdir(parents=True)
  Image.new("RGB",(512,384),(140,135,120)).save(raw/"min_chalk.png");Image.new("RGB",(512,384),(141,135,120)).save(raw/"min_chalk.webp")
  rr=k.file_receipt(raw/"min_chalk.png");wr=k.file_receipt(raw/"min_chalk.webp")
  row={"id":k.ID,"ok":True,"decision":"HOLD_REVIEW","activation":False,"proof":json.loads(proof.read_text()),"imageSize":[512,384],"rawSha256":rr["sha256"],"candidateWebpSha256":wr["sha256"],"candidateWebpBytes":wr["bytes"],"modelHashes":{"test":"not-a-real-model"},"runtimeSha256":"c"*64,"runtimeCommit":"d"*40}
  (out/"meta.json").write_text(json.dumps([row]))
  return proof,out
 def test_real_canonical_blob_and_404(self):
  raw=json.dumps({"cards":[{"id":"min_chalk","field":"Mineral","rarity":"Common","quests":1}]}).encode()
  blob=hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()
  with patch.object(k,"api",side_effect=[(200,{"encoding":"base64","content":base64.b64encode(raw).decode(),"sha":blob}),(404,None)]):
   self.assertEqual(k.current_missing(SOURCE),blob)
  with patch.object(k,"api",side_effect=[(200,{"encoding":"base64","content":base64.b64encode(raw).decode(),"sha":blob}),(200,{})]):
   with self.assertRaises(a.Hold):k.current_missing(SOURCE)
 def test_disjoint_main_drift_allowed(self):
  live="f"*40
  with patch.object(k,"main_ref",return_value=live),patch.object(k,"current_missing",return_value=BLOB),patch.object(k,"source_blobs",return_value=self.producer):
   self.assertEqual(k.compatible_source(SOURCE),(live,BLOB,self.producer))
 def test_relevant_producer_drift_hold(self):
  modified=dict(self.producer);modified[k.CONFIG]="c"*40
  with patch.object(k,"main_ref",return_value="f"*40),patch.object(k,"current_missing",return_value=BLOB),patch.object(k,"source_blobs",side_effect=[self.producer,modified]):
   with self.assertRaises(a.Hold):k.compatible_source(SOURCE)
 def test_current_canonical_drift_hold(self):
  with patch.object(k,"main_ref",return_value="f"*40),patch.object(k,"current_missing",side_effect=[BLOB,"c"*40]),patch.object(k,"source_blobs",return_value=self.producer):
   with self.assertRaises(a.Hold):k.compatible_source(SOURCE)
 def test_authoritative_preflight_once(self):
  self.preflight("schedule");self.assertEqual(self.calls,[k.MARKER]);self.assertIn("knowledge_selected=true",(self.root/"output").read_text())
  self.preflight("manual");self.assertEqual(self.calls,[k.MARKER]);self.assertTrue((self.root/"output").read_text().endswith("run_creator=false\n"))
 def test_schedule_duplicate_fallback(self):
  self.assets=[{"name":"r2_min_chalk.webp"}];self.preflight("schedule");self.assertEqual(self.calls,[]);self.assertEqual((self.root/"output").read_text(),"run_creator=true\n")
 def test_unknown_lookup_manual_hold(self):
  with patch.dict(os.environ,self.env),patch.object(a,"public_repo"),patch.object(k,"main_ref",return_value=SOURCE),patch.object(k,"current_missing",side_effect=a.Hold("access denied")),patch.object(k,"put") as p:
   k.preflight(CFG,self.work,"manual");p.assert_not_called()
  self.assertEqual((self.root/"output").read_text(),"run_creator=false\n")
 def test_opaque_exact_screen_inputs(self):
  proof,out=self.fixture();k.screen_prepare(out,proof,self.work)
  self.assertTrue((self.work/"webp-screen.png").is_file())
  with Image.open(self.work/"webp-screen.png") as im:self.assertEqual(im.size,(512,384))
 def test_not_screened_no_publish(self):
  proof,out=self.fixture()
  with self.assertRaises(a.Hold):k.publish(out,proof,self.work,"raw-NO")
  self.assertEqual(self.calls,[k.MARKER])
 def test_modified_screen_input_hold(self):
  proof,out=self.fixture();k.screen_prepare(out,proof,self.work);(self.work/"webp-screen.png").write_bytes(b"changed")
  with self.assertRaises(a.Hold):k.publish(out,proof,self.work,"both-NO")
  self.assertEqual(self.calls,[k.MARKER])
 def test_exact_raw_webp_receipt_no_framed_or_artifact(self):
  proof,out=self.fixture();k.screen_prepare(out,proof,self.work)
  with patch.object(k,"main_ref",return_value=SOURCE),patch.object(k,"current_missing",return_value=BLOB),patch.object(k,"source_blobs",return_value=self.producer),patch.object(k,"release_assets",side_effect=lambda:(77,list(self.assets))),patch.object(k,"put",side_effect=self.put),patch.object(k.subprocess,"run") as post:
   k.publish(out,proof,self.work,"both-NO")
  self.assertEqual(self.calls,[k.MARKER,"r456_min_chalk_raw.png","r456_min_chalk.webp","r456_min_chalk_receipt.json"])
  receipt=json.loads((self.work/"r456_min_chalk_receipt.json").read_text());self.assertFalse(receipt["activation"]);self.assertEqual(receipt["decision"],"HOLD_REVIEW")
  self.assertEqual(receipt["exposure"],{"raw":"NO","webp":"NO"});self.assertEqual(receipt["raw"]["assetId"],2);self.assertEqual(receipt["finalWebp"]["assetId"],3)
  self.assertIn("/issues/20742/comments",post.call_args.args[0][2])
 def test_terminal_hold_no_retry(self):
  proof,_=self.fixture()
  with patch.object(k,"put",side_effect=self.put):k.finish(proof,self.work,"failure","skipped")
  d=json.loads((self.work/"r456_min_chalk_hold.json").read_text());self.assertFalse(d["automaticRetry"]);self.assertFalse(d["activation"])
if __name__=="__main__":unittest.main(verbosity=2)
