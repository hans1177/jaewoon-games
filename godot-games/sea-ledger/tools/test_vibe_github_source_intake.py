"""Synthetic GitHub transport fixture only; actual raw+sidecar bytes as regression."""
import json,os,unittest,subprocess,tempfile
from pathlib import Path
from test_vibe_image_ingress import TestIngress as Base
from vibe_github_source_intake import *
class IntakeTests(unittest.TestCase):
    def setUp(self):
        self.base=Base();self.base.setUp();self.g=self.base;self.repo=self.g.repo;self.game=self.g.game;self.out=self.g.out
        life=json.loads((self.game/'data/life.json').read_bytes());life['ports']['london']['common']+=['duck','wildduck'];life['species'].update(duck={},wildduck={});self.g.write('data/life.json',life);self.g.commit()
        self.before=self.head();self.actor={'id':OWNER_ID,'login':OWNER,'type':'User'};self.repository={'id':REPO_ID,'full_name':REPO,'owner':self.actor}
    def tearDown(self):self.base.tearDown()
    def head(self):return subprocess.check_output(['git','-C',str(self.repo),'rev-parse','HEAD'],text=True).strip()
    def setup_event(self):
        after=self.head();self.event={'ref':REF,'before':self.before,'after':after,'created':False,'deleted':False,'forced':False,'sender':self.actor,'repository':self.repository}
        self.env={'GITHUB_ACTIONS':'true','GITHUB_EVENT_NAME':'push','GITHUB_JOB':'native_source','GITHUB_REPOSITORY':REPO,'GITHUB_REPOSITORY_ID':str(REPO_ID),'GITHUB_REPOSITORY_OWNER_ID':str(OWNER_ID),'GITHUB_ACTOR_ID':str(OWNER_ID),'GITHUB_ACTOR':OWNER,'GITHUB_REF':REF,'GITHUB_WORKFLOW_REF':REPO+'/'+WORKFLOW+'@'+REF,'GITHUB_SHA':after,'GITHUB_RUN_ID':'12345','GITHUB_RUN_ATTEMPT':'1'}
        self.remote_run={'id':12345,'event':'push','head_branch':'main','head_sha':after,'repository':self.repository,'head_repository':self.repository,'actor':self.actor,'triggering_actor':self.actor,'path':WORKFLOW,'status':'completed','run_attempt':1}
        self.remote_commit={'sha':after,'author':self.actor,'committer':self.actor,'commit':{'message':'fixture','verification':{'verified':False}},'files':[]}
    def run(self,*args,**kwargs):return super().run(*args,**kwargs)
    def capture_result(self,prior=None):return capture(self.game,self.out,self.event,self.env,lambda _:self.remote_run,lambda _:self.remote_commit,prior)
    def raw(self,sp='duck'):
        p=self.g.write('tools/birds/references/'+sp+'_reference.png',self.g.png());self.g.commit();self.setup_event();return p
    def signed(self,p,verified=True,sha=None):
        path=p.relative_to(self.repo).as_posix();self.remote_commit['commit']={'message':'Vibe-Original-Source: '+path+' sha256='+(sha or hash256(p.read_bytes())),'verification':{'verified':verified,'reason':'valid','signature':'synthetic signature','payload':'synthetic payload'}};self.remote_commit['files']=[{'filename':path,'status':'added','sha':gitblob(p.read_bytes())}]
    def test_owner_raw_no_origin(self):
        self.raw();a=self.capture_result();self.assertFalse(a['external_jobs']);r=a['rows'][0];self.assertEqual(r['reason'],'HOLD_ORIGIN_ATTESTATION_REQUIRED');self.assertIsNone(r['source_origin']);self.assertTrue(r['attempt_authorized'])
        doc=json.loads((self.out/r['record']).read_bytes());self.assertTrue(doc['push']['attempt_authorized']);self.assertFalse(doc['production_activation']);self.assertEqual(self.capture_result(),a)
    def test_signed_owner_generic_job_and_recovery(self):
        p=self.raw();self.signed(p);a=self.capture_result();r=a['rows'][0];self.assertEqual(r['queue_mode'],'EXTERNAL_CANDIDATE_JOB');self.assertEqual(len(a['external_jobs']),1);self.assertFalse(r['visual_approval'])
        j=json.loads(Path(a['external_jobs'][0]['job']).read_bytes());self.assertEqual(j['reference_origin'],'user_original');self.assertTrue(j['candidate_only'])
        n=r['record'];doc=json.loads((self.out/n).read_bytes());q=restored_record(self.game,self.out,doc,n,lambda _:self.remote_run,lambda _:self.remote_commit)
        self.assertEqual(q['job_sha256'],r['job_sha256'])
        again=self.capture_result(lambda _: [(n,doc)]);self.assertEqual(again['external_jobs'],a['external_jobs']);self.assertEqual(again['rows'][0]['record_reused'],n)
        # Wrong signed hash or lost verification never recovered.
        self.remote_commit['commit']['verification']['verified']=False
        with self.assertRaises(ValueError):restored_record(self.game,self.out,doc,n,lambda _:self.remote_run,lambda _:self.remote_commit)
    def test_unsigned_spoofed_commit_declaration(self):
        p=self.raw();self.signed(p,verified=False);r=self.capture_result()['rows'][0];self.assertEqual(r['reason'],'HOLD_ORIGIN_ATTESTATION_REQUIRED')
        self.signed(p,sha='0'*64);r=self.capture_result()['rows'][0];self.assertEqual(r['reason'],'HOLD_ORIGIN_ATTESTATION_REQUIRED')
        self.signed(p);self.remote_commit['files'][0]['sha']='0'*40;r=self.capture_result()['rows'][0];self.assertEqual(r['reason'],'HOLD_ORIGIN_ATTESTATION_REQUIRED')
    def test_wrong_owner_and_run(self):
        self.raw();self.event['sender']={'id':1,'login':OWNER,'type':'User'}
        with self.assertRaises(ValueError):self.capture_result()
        self.setup_event();self.remote_run['actor']={'id':1,'login':OWNER}
        with self.assertRaises(ValueError):self.capture_result()
    def test_uncommitted_raw_mismatch(self):
        p=self.raw();p.write_bytes(self.g.png()+b'changed');r=self.capture_result()['rows'][0];self.assertEqual(r['reason'],'SOURCE_NOT_EXACT_COMMITTED_BYTES')
    def test_duplicate_raw(self):
        raw=self.g.png();p=self.g.write('tools/birds/references/duck_reference.png',raw);self.g.write('tools/birds/references/wildduck_reference.png',raw);self.g.commit();self.setup_event();self.signed(p)
        r=self.capture_result();self.assertFalse(r['external_jobs']);self.assertTrue(all(x['reason']=='IDENTICAL_RAW_AT_OTHER_SOURCE_PATH' for x in r['rows']))
    def test_actual_existing_dolphin_handoff(self):
        p=Path('/tmp/vibe-image-ingress/actual/dolphin_reference.png');q=p.with_name('dolphin_reference_receipt.json')
        if not p.is_file() or not q.is_file():self.skipTest('actual source not available')
        self.assertEqual(hash256(p.read_bytes()),'2f79c866fd89e07583a57d1e1514125ea7fcb82cecad48473663a0c76e262bf6');self.assertEqual(gitblob(q.read_bytes()),'5e3178cc421e25a6360f370f46a685be42102a97')
        self.g.write('tools/fish/references/dolphin_reference.png',p.read_bytes());self.g.write('tools/fish/references/dolphin_reference_receipt.json',q.read_bytes());self.g.commit();self.setup_event();a=self.capture_result();self.assertEqual(a['rows'][0]['queue_mode'],'EXISTING_CANONICAL_DISCOVERY');self.assertFalse(a['external_jobs'])
    def test_unsupported_specialist_not_generic(self):
        p=self.g.write('tools/fish/references/dolphin_reference.png',self.g.png());self.g.commit();self.setup_event();self.signed(p);a=self.capture_result();self.assertEqual(a['rows'][0]['queue_mode'],'SPECIALIST_CALIBRATION_REQUIRED');self.assertFalse(a['external_jobs'])
    def test_current_digest_mismatch_or_tampered_record(self):
        p=self.raw();self.signed(p);r=self.capture_result()['rows'][0];n=r['record'];doc=json.loads((self.out/n).read_bytes());doc['source']['source_sha256']='0'*64
        with self.assertRaises(ValueError):restored_record(self.game,self.out,doc,n,lambda _:self.remote_run,lambda _:self.remote_commit)
        doc=json.loads((self.out/n).read_bytes());p.write_bytes(self.g.png()+b'changed');self.g.commit()
        with self.assertRaises(ValueError):restored_record(self.game,self.out,doc,n,lambda _:self.remote_run,lambda _:self.remote_commit)
if __name__=='__main__':unittest.main()
