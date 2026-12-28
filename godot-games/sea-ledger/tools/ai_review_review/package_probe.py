"""Local mocked package provenance checks; no network, real release, or APK download."""
import copy,json,os,sys,tempfile,unittest
from pathlib import Path
from unittest.mock import patch
BASE=Path(__file__).resolve().parent
sys.path.insert(0,str(BASE.parent))
import ai_review_artifact as a
import preview_build_manifest as p
SOURCE="a"*40
ALIAS="b"*40
class Test(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.root=Path(self.tmp.name);self.dist=self.root/"dist";self.dist.mkdir();self.out=self.root/p.NAME
 def tearDown(self):self.tmp.cleanup()
 def fixture(self,android=True):
  raw={p.WINDOWS:b"exact Windows package","SeaLedger-web.zip":b"exact Web package"}
  if android:raw[p.ANDROID]=b"exact Android package"
  for n,b in raw.items():(self.dist/n).write_bytes(b)
  public=dict(raw)
  if not android:public[p.ANDROID]=b"old retained Android package"
  self.full={"source_prefix":SOURCE[:12],"alias_ref":{"type":"commit","sha":ALIAS},"release_id":77,"assets":{n:{"id":i+200,"sha256":a.sha(b),"bytes":len(b)} for i,(n,b) in enumerate(public.items())}}
  self.raw=raw
 def snapshot(self,wanted=None):
  x=copy.deepcopy(self.full);x["assets"]={n:v for n,v in x["assets"].items() if n in (wanted or set(x["assets"]))};return x
 def prepare(self):
  with patch.object(a,"public_repo"),patch.object(a,"snapshot",side_effect=self.snapshot):return p.prepare(self.dist,self.out,SOURCE,123,1)
 def publish_metadata(self):
  b=self.out.read_bytes();self.full["assets"][p.NAME]={"id":999,"sha256":a.sha(b),"bytes":len(b)}
  return b
 def test_present_exact(self):
  self.fixture();m=self.prepare()
  self.assertTrue(m["android_present"]);self.assertEqual(m["packages"][p.ANDROID]["sha256"],a.sha(self.raw[p.ANDROID]))
  self.assertEqual(set(m["packages"]),p.PACKAGES);self.assertNotEqual(m["alias_ref"]["sha"],m["source_sha"])
 def test_absent_retained_old_not_current(self):
  self.fixture(False);m=self.prepare()
  self.assertFalse(m["android_present"]);self.assertNotIn(p.ANDROID,m["packages"]);self.assertIn(p.ANDROID,self.full["assets"])
 def test_bad_digest_hold(self):
  self.fixture();self.full["assets"][p.ANDROID]["sha256"]="0"*64
  with self.assertRaises(a.Hold):self.prepare()
  self.assertFalse(self.out.exists())
 def test_read_only_no_apk_bytes(self):
  self.fixture();m=self.prepare();b=self.publish_metadata();calls=[]
  def gh(path,raw=False):
   calls.append(path)
   if path.endswith("/releases/assets/999"):return b
   if path.endswith("/actions/runs/123"):return {"head_sha":SOURCE,"head_branch":"main","event":"push","head_repository":{"full_name":a.REPO},"workflow_id":8}
   if path.endswith("/workflows/sea-ledger-build.yml"):return {"id":8}
   if "/jobs?" in path:return {"jobs":[{"name":"build","steps":[{"name":n,"conclusion":"success"} for n in ("Export Windows, Web, Android","Publish preview release","Publish exact preview build manifest")]}]}
   self.fail(path)
  with patch.object(a,"public_repo"),patch.object(a,"snapshot",side_effect=self.snapshot),patch.object(a,"gh",side_effect=gh):self.assertEqual(p.check(),m)
  self.assertEqual([x for x in calls if "/releases/assets/" in x],["repos/"+a.REPO+"/releases/assets/999"])
 def test_package_clobber_hold(self):
  self.fixture();m=self.prepare();self.publish_metadata();self.full["assets"][p.ANDROID]["id"]+=999
  with self.assertRaises(a.Hold):p.matches(self.full,m)
 def test_manifest_only_upload(self):
  self.fixture()
  def upload(argv,**kwargs):
   self.assertEqual(argv,["gh","release","upload",a.TAG,"--repo",a.REPO,"--clobber",str(self.out)])
   self.publish_metadata()
  with patch.object(a,"public_repo"),patch.object(a,"snapshot",side_effect=self.snapshot),patch.object(p.subprocess,"run",side_effect=upload):
   p.publish(self.dist,self.out,SOURCE,123,1)
  self.assertEqual(set(x.name for x in self.dist.iterdir()),p.PACKAGES)
if __name__=="__main__":unittest.main(verbosity=2)
