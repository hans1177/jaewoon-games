// [바이브 엔진 v9] 실제로 돌아가는 엔진 — 이번 판에서 막혔던 곳을 고침 (2026-11-29 오너: "게속 업데이트 너 아이디어 적용")
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import { execFileSync } from 'node:child_process';
const rd = (p) => fs.readFileSync(p, 'utf8');

test('새 qa 실패는 본판에서도 실패하는지 바로 가른다', () => {
  const s = rd('tools/devloop/qa_new_failures.py');
  assert.match(s, /def fails_on_main\(globs, names\)/);
  assert.match(s, /본판에서도 실패\(내 탓 아님\)/);
  assert.match(s, /"--no-main"/);
});

test('본판 실패 대조는 검사 파일을 한 번만 읽고 동일한 후보를 실행한다', () => {
  execFileSync('python3', ['-c', String.raw`
import sys, tempfile, subprocess, builtins
from pathlib import Path
from unittest.mock import patch
sys.path.insert(0,'tools/devloop')
import qa_new_failures as q
with tempfile.TemporaryDirectory() as root:
    q.ROOT=root
    folder=Path(root,'qa'); folder.mkdir()
    (folder/'a.test.mjs').write_text('test("third failure")')
    (folder/'b.test.mjs').write_text('test("unrelated")')
    (folder/'new.test.mjs').write_text('test("first failure")')
    names=['first failure','second failure','third failure']
    reads=[]; calls=[]
    def counted(file,*args,**kwargs):
        reads.append(str(file))
        return builtins.open(file,*args,**kwargs)
    def run(cmd,**kwargs):
        calls.append(cmd)
        if cmd[:3]==['git','worktree','add']:
            dest=Path(cmd[-2],'qa'); dest.mkdir(parents=True)
            for name in ['a.test.mjs','b.test.mjs']:
                (dest/name).touch()
        if cmd[0]=='node':
            assert cmd==['node','--test','qa/a.test.mjs'],cmd
            return subprocess.CompletedProcess(cmd,1,'not ok 1 - third failure\n','')
        return subprocess.CompletedProcess(cmd,0,'','')
    with patch.object(q,'open',counted,create=True),patch.object(q.subprocess,'run',run):
        assert q.fails_on_main(['qa/*.test.mjs'],names)=={'third failure'}
    assert reads==[str(folder/'a.test.mjs'),str(folder/'b.test.mjs')],reads
    assert sum(cmd[0]=='node' for cmd in calls)==1
`], {stdio:'pipe'});
});

test('합치기: 옛 충돌 상태 다시 확인 · 실패 이유 바로 보기', () => {
  const s = rd('tools/devloop/merge_train.py');
  assert.match(s, /dirty_seen\.get\(n, 0\) < 2/);
  assert.match(s, /def failure_reason\(repo, sha, names\)/);
  assert.match(s, /36;1m/); // 스크립트 본문 줄은 오류로 세지 않음
  assert.match(s, /해당 없음으로 보고 진행/); // 경로 조건으로 안 도는 검사를 영원히 기다리지 않음
});

test('자동병합 정기 탐색은 오래된 후보도 순환 확인하며 이벤트와 기존 권한 검사는 유지한다', () => {
  execFileSync('python3', ['-c', String.raw`
import sys, os
from urllib.parse import urlsplit, parse_qs
from unittest.mock import patch
sys.path.insert(0,'tools/devloop')
import merge_train as m
repo='hans1177/jaewoon-games'
head='a'*40;base='b'*40
def simulate(mode, slot, expected_page):
    seen=[]; searches=[]; writes=[]
    def gh(path,method='GET',fields=None,*,token=None):
        if path.startswith('search/issues?'):
            q=parse_qs(urlsplit(path).query)
            assert q['q']==[f'repo:{repo} is:pr is:open base:main draft:false author:hans1177']
            page=int(q.get('page',['1'])[0]);searches.append(page)
            if page==1:
                return 0,{'total_count':350,'items':[{'number':n} for n in range(1,101)]}
            if mode=='unverified':return 0,{'incomplete_results':True,'items':[{'number':999}]}
            return 0,{'items':[{'number':200+page},{'number':1},{'number':200+page}]}
        if path.endswith('/git/ref/heads/main'):
            return 0,{'object':{'sha':base}}
        if '/pulls/' in path and method=='GET' and not path.endswith('/files?per_page=100'):
            n=int(path.split('/')[-1]);seen.append(n)
            return 0,{'state':'open','draft':False,'mergeable_state':'clean','user':{'login':'other'},'head':{'sha':head,'repo':{'full_name':repo}},'base':{'sha':base,'ref':'main','repo':{'full_name':repo}}}
        writes.append((path,method))
        raise AssertionError(path)
    env={'MAINTENANCE_EVENT_HEAD':head if mode=='event' else '', 'MAINTENANCE_EVENT_PRS':'[555]', 'MAINTENANCE_VALIDATED_MAIN':base}
    with patch.dict(os.environ,env),patch.object(m,'gh',gh),patch.object(m.time,'time',lambda:slot*600):
        assert m.maintenance_ready(repo)==0
    assert writes==[]
    if mode=='event':
        assert searches==[] and seen==[555],(searches,seen)
    else:
        assert searches==[1,expected_page],searches
        assert seen== (list(range(1,101)) if mode=='unverified' else [200+expected_page]+list(range(1,101))),seen
for slot,page in [(0,2),(1,3),(2,4),(3,2)]:simulate('ok',slot,page)
simulate('unverified',0,2)
simulate('event',0,0)
`], {stdio:'pipe'});
});

test('Studio 우편함: 처리 하나만 · 새로 들어온 것 이어서 · 배·몹·모델 표 자동', () => {
  const s = rd('tools/devloop/studio_queue.py');
  assert.match(s, /fcntl\.flock\(lock, fcntl\.LOCK_EX \| fcntl\.LOCK_NB\)/);
  assert.match(s, /while rounds < 5:/);
  assert.match(s, /def auto_tables\(md, out\)/);
  assert.match(s, /ship_mob_table\.py/);
  assert.match(s, /model_table\.py/);
});

test('Studio 400자 자름 피하기: 나눔 장 보내기·잇기 · 모델 크기 튐', () => {
  const dc = rd('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/DevChecks.luau');
  assert.match(dc, /function C\.page\(key: string, page: number, fnName: string\?, \.\.\.\)/);
  assert.match(dc, /utf8\.offset\(text, 0, i\)/); // 한글 안 깨지게 글자 경계
  assert.match(rd('tools/devloop/studio_pages.py'), /def join\(text: str\)/);
  for (const f of ['model_table.py', 'ship_mob_table.py']) assert.match(rd(`tools/devloop/${f}`), /studio_pages\.join/);
  const audit = rd('roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-model-audit.json');
  assert.match(audit, /page\('models_naval',1,'models'/);
  assert.match(rd('roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-ship-gallery-1.json'), /page\('ships',1,'ships'/);
  assert.match(rd('tools/devloop/model_table.py'), /크기튐/);
});

test('Studio 스크립트: 한글을 바이트로 자르지 않는다(글자 경계 __cut)', () => {
  const t = rd('tools/devloop/studio_utf8_cut.py');
  assert.match(t, /utf8\.offset\(s,0,n\+1\)/);
  assert.match(rd('tools/devloop/vibe_check.py'), /studio_utf8_cut\.py"\), "--check"/);
  const life = rd('roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-resident-life.json');
  assert.doesNotMatch(life, /string\.sub\(tostring\(m:GetAttribute\('ResidentAgenda'\)\),1,600\)/);
  assert.match(life, /__cut\(/);
});

test('자동 선택: 바뀐 Studio 스크립트 먼저 · DevChecks 바뀌면 배·몹·모델 검사', () => {
  assert.match(rd('tools/devloop/studio_pick.py'), /Studio 스크립트 파일 자체가 바뀌면 그 스크립트를 먼저/);
  const map = JSON.parse(rd('roblox-games/mare-essentia/tools/devloop/studio-scripts/_map.json'));
  assert.ok(map.rules.some((r) => r.match.includes('**/DevChecks.luau') && r.scripts.includes('mare-mob-check.json')));
  assert.match(rd('tools/devloop/studio_utf8_cut.py'), /원래 모양/);
});

test('게임 변경과 검증 동기화: 정확한 커밋, 실제 클릭 대상만 수정, 검사 조건 보존', () => {
  execFileSync('python3', ['-c', String.raw`
import sys, tempfile, subprocess, json
from pathlib import Path
sys.path.insert(0, 'tools/devloop')
import studio_pick as p
import studio_queue as q
with tempfile.TemporaryDirectory() as root:
    p.ROOT = q.ROOT = root
    def git(*args):
        return subprocess.check_output(['git', *args], cwd=root, text=True).strip()
    git('init', '-q')
    git('config', 'user.email', 'qa@example.invalid')
    git('config', 'user.name', 'qa')
    src = Path(root, 'roblox-games/mare-essentia/src/Ui.luau')
    src.parent.mkdir(parents=True)
    folder = Path(root, 'roblox-games/mare-essentia/tools/devloop/studio-scripts')
    folder.mkdir(parents=True)
    rel = 'roblox-games/mare-essentia/tools/devloop/studio-scripts/check.json'
    steps = [{'type':'click_from_luau','code':"return point(awaitButton('OldRoot','OldLabel'),'tag')",'timeoutMs':123,'optional':False},
             {'type':'luau','code':"assert(state == 'old')"},
             {'type':'click_text','text':'OldLabel'}]
    (folder/'check.json').write_text(json.dumps(steps))
    (folder/'mapped.json').write_text(json.dumps([{'type':'luau','code':'assert(true)'}]))
    (folder/'_map.json').write_text(json.dumps({'max':1,'rules':[{'match':['**/Ui.luau'],'scripts':['mapped.json']}]}))
    src.write_text('local root = overlayGui("OldRoot", 1)\nlocal value = 1\nlocal dlg = { button = "OldLabel" }\n')
    git('add','.')
    git('commit','-qm','before')
    before = git('rev-parse','HEAD')
    src.write_text('local root = overlayGui("NewRoot", 1)\nlocal value = 1\nlocal dlg = { button = "NewLabel" }\n')
    git('add','.')
    git('commit','-qm','after')
    head = git('rev-parse','HEAD')
    (folder/'check.json').write_text('[]')
    changes = p.selector_changes(before,head,'mare-essentia')
    assert len(changes) == 2, changes
    assert p.pick(before,head,'mare-essentia') == ['roblox-games/mare-essentia/tools/devloop/studio-scripts/mapped.json',rel]
    assert p.read_revision_json(head,rel) == steps
    result, evidence = p.sync_steps(steps,changes)
    assert len(evidence) == 3, evidence
    assert result[0]['code'] == "return point(awaitButton('NewRoot','NewLabel'),'tag')"
    assert result[0]['timeoutMs'] == 123 and result[0]['optional'] is False
    assert result[1] == steps[1]
    assert result[2]['text'] == 'NewLabel'
    assert steps[2]['text'] == 'OldLabel'
    merged = q.merge_scripts([rel],read=lambda _: result)
    h = q.batch_hash({'steps':merged,'scripts':{rel:result}})
    candidate, batch = q.batch_commit(head,'mare-essentia',merged,h,{rel:result})
    assert json.loads(git('show',candidate+':'+rel)) == result
    assert json.loads(git('show',candidate+':'+batch)) == merged
    assert git('show',candidate+':roblox-games/mare-essentia/src/Ui.luau') == git('show',head+':roblox-games/mare-essentia/src/Ui.luau')
    assert (folder/'check.json').read_text() == '[]'
    permanent, batch_path = q.batch_commit(head,'mare-essentia',None,h,{rel:result})
    assert batch_path is None
    assert git('diff','--name-only',head,permanent) == rel
    assert json.loads(git('show',permanent+':'+rel)) == result
    assert git('show',permanent+':roblox-games/mare-essentia/src/Ui.luau') == git('show',head+':roblox-games/mare-essentia/src/Ui.luau')
    # 실제 Git 후보를 원본 전후 소스에서 다시 계산한다. 완료 후보 파일은 실행하지 않는다.
    args = {'ref':head,'base':before,'game':'mare-essentia','auto':True,'dispatch_only':True,
            'script':p.pick(before,head,'mare-essentia')}
    source, origin, batch_steps, updates, key = q.prepare_batch(args)
    assert source == head and origin == before and updates == {rel:result}
    automatic, batch_rel = q.batch_commit(head,'mare-essentia',batch_steps,key,updates,sync_base=before)
    assert git('show','-s','--format=%B',automatic).endswith('STUDIO_QA_SYNC_BASE='+before)
    original_sh, original_report, original_persist = q.sh, q.report, q.persist_sync
    calls = []
    def local_sh(cmd, **kwargs):
        if cmd[:2] == ['git','fetch']: return ''
        return original_sh(cmd,**kwargs)
    q.sh = local_sh
    q.report = lambda rid,out,pr,steps,tag: 0 if steps == batch_steps else 1
    def persist(base,game,steps,synced,h,tag,rel_path,rid):
        calls.append((base,game,steps,synced,h,tag,rel_path,rid))
        return 0
    q.persist_sync = persist
    try:
        assert q.finalize_sync(automatic,'12345') == 0
        assert calls == [(head,'mare-essentia',batch_steps,updates,key,q.tag_name(head,key),batch_rel,'12345')]
        assert q.finalize_sync(candidate,'12345') == 0 and len(calls) == 1
        q.report = lambda *args: 1
        assert q.finalize_sync(automatic,'12345') == 1 and len(calls) == 1
    finally:
        q.sh, q.report, q.persist_sync = original_sh, original_report, original_persist
    src.write_text('local root = overlayGui("NewRoot", 1)\nlocal value = 1\nlocal dlg = { button = "OtherLabel", callback = broken }\n')
    git('add',str(src))
    git('commit','-qm','behavior changed')
    assert not p.selector_changes(head,git('rev-parse','HEAD'),'mare-essentia')
`], {stdio:'pipe'});
});

test('검증 코드 원본 반영: 실제 실행 근거, 모든 클릭, 단계, 캡처, 콘솔 확인 필수', () => {
  execFileSync('python3', ['-c', String.raw`
import sys, copy
sys.path.insert(0, 'tools/devloop')
import studio_queue as q
head='a'*40
tag='studio-run/test'
rel='roblox-games/mare-essentia/tools/devloop/studio-scripts/_batch/example.json'
merged=[{'type':'click_text','text':'새 버튼'}, {'type':'luau','code':'assert(state.ok)'}, {'type':'capture','name':'after'}]
summary={'plannedSteps':3,'completedSteps':3,'plannedClicks':1,'successfulClicks':1,'plannedFrames':1,'capturedFrames':1,'skippedOptionalClicks':0,'abortedEarly':False}
run={'headSha':head,'headBranch':tag,'conclusion':'success','workflowName':'Devloop Studio Capture'}
checks={'runId':12345,'sourceRevision':head,'scriptIdentity':rel,'result':'PASS','errors':[],'portBatch':None,'summary':summary.copy(),
        'steps':[{'step':i,'type':step['type'],'status':'PASS'} for i,step in enumerate(merged)]}
raw={'sourceRevision':head,'errors':[],'summary':summary.copy(),'consoleCapture':{'captured':True,'errors':[]}}
def valid(r=run,c=checks,w=raw):
    return q.verified_sync_evidence(r,c,w,12345,tag,rel,merged)
assert valid()
for field,value in [('conclusion','failure'),('headSha','b'*40),('headBranch','main'),('workflowName','Other')]:
    r=copy.deepcopy(run);r[field]=value
    assert not valid(r=r), field
for field,value in [('result','FAIL'),('sourceRevision','b'*40),('scriptIdentity','different.json'),('runId',12346),('errors',['error']),('portBatch',2)]:
    c=copy.deepcopy(checks);c[field]=value
    assert not valid(c=c), field
for status in ['SKIPPED','NOT_RUN','FAIL']:
    c=copy.deepcopy(checks);c['steps'][0]['status']=status
    assert not valid(c=c), status
for field,value in [('successfulClicks',0),('capturedFrames',0),('completedSteps',2),('skippedOptionalClicks',1),('abortedEarly',True)]:
    c,w=copy.deepcopy(checks),copy.deepcopy(raw)
    c['summary'][field]=w['summary'][field]=value
    assert not valid(c=c,w=w), field
w=copy.deepcopy(raw);w['consoleCapture']['errors']=['runtime error']
assert not valid(w=w)
w=copy.deepcopy(raw);w['consoleCapture']['captured']=False
assert not valid(w=w)
`], {stdio:'pipe'});
});

test('기존 자동 판단기와 공식 Studio 완료 경로를 사용하며 격리 후보는 취소하지 않는다', () => {
  const auto = rd('.github/workflows/vibe-autopilot.yml');
  const brain = rd('.github/workflows/vibe-brain.yml');
  const studio = rd('.github/workflows/studio-autoqa.yml');
  const queue = rd('tools/devloop/studio_queue.py');
  assert.ok(auto.includes('roblox-games/mare-essentia/src/**'));
  assert.ok(auto.includes('github.event.before'));
  assert.ok(auto.includes('--auto --dispatch-only'));
  assert.ok(brain.includes("github.event.workflow_run.path == '.github/workflows/devloop-studio.yml'"));
  assert.ok(brain.includes('github.event.workflow_run.head_repository.full_name == github.repository'));
  assert.ok(brain.includes('--finalize-run "$SYNC_RUN"'));
  assert.ok(studio.includes('.head_branch == "main" and .head_sha != $head'));
  assert.ok(queue.includes('STUDIO_QA_SYNC_PLAN_MISMATCH'));
  assert.ok(queue.includes('STUDIO_QA_FULL_AUDIT_REQUIRED'));
});


test('격리 묶음 실패는 원본 검사 위치를 대조하고 환경 오류만 한 번 재시도한다',()=>{
  execFileSync('python3',['-c',String.raw`
import sys, copy
sys.path.insert(0,'tools/devloop')
import studio_queue as q
repo=q.REPO
head='a'*40
tag='studio-run/test'
rel='roblox-games/mare-essentia/tools/devloop/studio-scripts/_batch/x.json'
one='roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-one.json'
two='roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-two.json'
originals={one:[{'type':'click_text','text':'old'}],two:[{'type':'luau','code':"assert(ok,'QA_NAV_FAILED')"}]}
synced={one:[{'type':'click_text','text':'new'}]}
steps=q.merge_scripts([one,two],read=lambda p:synced.get(p,originals[p]))
index=len(steps)-1
run={'id':12345,'head_sha':head,'head_branch':tag,'head_repository':{'full_name':repo},
     'path':'.github/workflows/devloop-studio.yml','event':'workflow_dispatch','status':'completed',
     'conclusion':'failure','run_attempt':1}
error=f'step{index}:E:AssistantCommand:2: QA_NAV_FAILED'
raw={'sourceRevision':head,'errors':[error]}
checks={'runId':12345,'sourceRevision':head,'scriptIdentity':rel,'result':'FAIL','errors':[error],
        'steps':[{'step':i,'type':step['type'],'status':'FAIL' if i==index else 'PASS'} for i,step in enumerate(steps)]}
def classify(r=run,c=checks,w=raw,s=synced):
    return q.classify_sync_failure(r,c,w,head,'12345',tag,rel,steps,[one,two],originals,s)
decision=classify()
assert decision['action']=='REPLAY_CANONICAL' and decision['script']==two
assert decision['failures'][0]['step']==0
# 복합 오류 중 하나라도 원본 단계에 대응하지 않으면 독립 재현 요청을 차단한다.
for extra in ['MCP timeout: tools/call','unclassified runtime failure','step9999:E:AssistantCommand:2: QA_NAV_FAILED']:
    mixed=dict(checks,errors=[error,extra]); mixed_raw=dict(raw,errors=mixed['errors'])
    assert classify(c=mixed,w=mixed_raw)['action']=='CAUSE_UNVERIFIED'
c=copy.deepcopy(checks);c['steps'][index]['status']='NOT_RUN'
assert classify(c=c)['action']=='CAUSE_UNVERIFIED'
c=copy.deepcopy(checks);c['failureSignature']='STUDIO_MCP_TOOL_TIMEOUT'
assert classify(c=c)['action']=='REPLAY_CANONICAL'
c['errors']=['MCP timeout: tools/call'];w={'sourceRevision':head,'errors':c['errors']}
assert classify(c=c,w=w)['action']=='RETRY_INFRA'
r=dict(run,run_attempt=2)
assert classify(r=r,c=c,w=w)['action']=='INFRA_UNRESOLVED'
r=dict(run,head_sha='b'*40)
try: classify(r=r)
except RuntimeError: pass
else: raise AssertionError('wrong run accepted')
`],{stdio:'pipe'});
});
