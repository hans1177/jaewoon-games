#!/usr/bin/env python3
"""GitHub native source-inbox transport, existing Vibe queue handoff only.

GitHub owner push proves attempt permission/source byte identity, NOT original
art rights. Existing exact source receipt stays authoritative. An explicit
cryptographically verified owner-signed commit declaration can provide the
owner-original claim without a second receipt. Anonymous/unattested raw is
persistently HOLD with actionable missing fields. Scheduled recovery rechecks
the same immutable receipt against the GitHub Actions API and current source.
No live asset writes, paid API or creation/scheduling of new workflows.
"""
import argparse,json,os,re,subprocess
from pathlib import Path
from vibe_image_ingress import catalog,committed,git,gitblob,hash256,encode,MAX_RAW
from vibe_authenticated_upload import context,prepare,validate_handoff,immutable_write

REPO='hans1177/jaewoon-games'
REPO_ID=1354643037
OWNER='hans1177'
OWNER_ID=229349415
WORKFLOW='.github/workflows/sea-ledger-build.yml'
REF='refs/heads/main'
PFX='godot-games/sea-ledger/'
TAG='sea-ledger-concepts'
SCHEMA='sea-ledger-vibe-github-intake-v1'
QUEUE='sea-ledger-godot-vibe-queue-v1'
HEX=re.compile(r'[0-9a-f]{64}')
SHA=re.compile(r'[0-9a-f]{40}')
NUM=re.compile(r'[1-9][0-9]{0,17}')
CANON=re.compile(r'godot-games/sea-ledger/tools/(birds|fish)/references/([a-z][a-z0-9_]{0,79})_reference\.png')
NAME=re.compile(r'vibe-native-inbox-([0-9a-f]{64})-([0-9a-f]{64})\.json')
DECL=re.compile(r'Vibe-Original-Source: ('+CANON.pattern+r') sha256=([0-9a-f]{64})')
LIMIT=64*1024
MAX_PUSH=64

def owner(d):
    return isinstance(d,dict) and d.get('id')==OWNER_ID and str(d.get('login','')).lower()==OWNER
def repo_identity(d):
    return isinstance(d,dict) and d.get('id')==REPO_ID and str(d.get('full_name','')).lower()==REPO
def workflow_path(s):return str(s).split('@',1)[0]
def exact_run(run,run_id,after,attempt=None):
    if (str(run.get('id'))!=str(run_id) or run.get('event')!='push' or run.get('head_branch')!='main'
        or run.get('head_sha')!=after or not repo_identity(run.get('repository'))
        or not repo_identity(run.get('head_repository')) or not owner(run.get('actor'))
        or not owner(run.get('triggering_actor')) or workflow_path(run.get('path'))!=WORKFLOW
        or run.get('status') not in ('queued','in_progress','completed')):
        raise ValueError('GITHUB_OWNER_PUSH_RUN_AUTHORITY_MISMATCH')
    if attempt is not None and str(run.get('run_attempt'))!=str(attempt):raise ValueError('GITHUB_RUN_ATTEMPT_MISMATCH')
    return {'run_id':str(run_id),'run_attempt':int(run['run_attempt']),'owner_id':OWNER_ID,'repo_id':REPO_ID,'head_sha':after,'workflow':WORKFLOW,'event':'push'}

def event_context(event,env,get_run,head):
    if (env.get('GITHUB_ACTIONS')!='true' or env.get('GITHUB_EVENT_NAME')!='push' or env.get('GITHUB_JOB')!='native_source'
        or env.get('GITHUB_REPOSITORY','').lower()!=REPO or env.get('GITHUB_REPOSITORY_ID')!=str(REPO_ID)
        or env.get('GITHUB_REPOSITORY_OWNER_ID')!=str(OWNER_ID) or env.get('GITHUB_ACTOR_ID')!=str(OWNER_ID)
        or env.get('GITHUB_ACTOR','').lower()!=OWNER or env.get('GITHUB_REF')!=REF
        or env.get('GITHUB_WORKFLOW_REF')!=REPO+'/'+WORKFLOW+'@'+REF):
        raise ValueError('NOT_AUTHENTICATED_NATIVE_OWNER_PUSH_CONTEXT')
    if (event.get('ref')!=REF or not repo_identity(event.get('repository')) or not owner(event['repository'].get('owner'))
        or not owner(event.get('sender')) or event.get('sender',{}).get('type')!='User'
        or any(event.get(k) is not False for k in ('created','deleted','forced'))):
        raise ValueError('NOT_AUTHENTICATED_OWNER_MAIN_PUSH_EVENT')
    before,after=event.get('before',''),event.get('after','')
    if (not SHA.fullmatch(before) or before=='0'*40 or not SHA.fullmatch(after) or before==after
        or after!=head or after!=env.get('GITHUB_SHA')):
        raise ValueError('EXACT_PUSH_HEAD_OR_RANGE_MISMATCH')
    run_id=env.get('GITHUB_RUN_ID','');attempt=env.get('GITHUB_RUN_ATTEMPT','')
    if not NUM.fullmatch(run_id) or not NUM.fullmatch(attempt):raise ValueError('INVALID_GITHUB_RUN_IDENTITY')
    proof=exact_run(get_run(run_id),run_id,after,attempt)
    # No commit author/pusher string is used as an account/authentication signal.
    return {**proof,'before':before,'after':after,'attempt_authorized':True}

def changed_sources(repo,before,after):
    r=git(repo,'diff','--name-status','--no-renames','-z','--diff-filter=AM',before,after,'--',PFX+'tools/birds/references',PFX+'tools/fish/references')
    if r.returncode:raise ValueError('EXACT_GIT_PUSH_DIFF_UNAVAILABLE')
    parts=r.stdout.split('\0');parts=parts[:-1] if parts and not parts[-1] else parts
    if len(parts)%2:raise ValueError('INVALID_GIT_DIFF')
    out=[]
    for status,path in zip(parts[::2],parts[1::2]):
        if status in ('A','M') and CANON.fullmatch(path):out.append(path)
    if len(out)>MAX_PUSH:raise ValueError('PUSH_SOURCE_BATCH_BOUND_EXCEEDED')
    if len(set(out))!=len(out):raise ValueError('DUPLICATE_PUSH_PATH')
    return out

def exact_current(repo,game,commit,path):
    m=CANON.fullmatch(path)
    if not m:raise ValueError('NOT_CANONICAL_SOURCE_PATH')
    family,sp=m.groups();p=repo/path
    if (p.is_symlink() or not p.is_file() or p.resolve()!=p or not 0<p.stat().st_size<=MAX_RAW
        or sp not in catalog(game)[family]):raise ValueError('UNKNOWN_UNSAFE_OR_WRONG_FAMILY_SOURCE')
    raw=p.read_bytes();blob=gitblob(raw)
    if committed(repo,commit,path)!=blob:raise ValueError('SOURCE_NOT_EXACT_COMMITTED_BYTES')
    return p,{'source_sha256':hash256(raw),'source_git_blob':blob,'source_bytes':len(raw),'species':sp,'family':family,'canonical_path':path.removeprefix(PFX)}

def signed_claim(commit,after,path,sha,blob):
    # The owner push authorizes construction, not origin. Only an explicit
    # owner-signed declaration bound to this exact changed raw may supply the
    # claim. GitHub server verification and owner account association required;
    # an unsigned commit message, spoofed author or filename never suffices.
    if commit.get('sha')!=after or not owner(commit.get('author')) or not owner(commit.get('committer')):return None
    c=commit.get('commit',{});v=c.get('verification',{})
    if v.get('verified') is not True or v.get('reason')!='valid' or not v.get('signature') or not v.get('payload'):return None
    rows=[]
    for line in str(c.get('message','')).splitlines():
        m=DECL.fullmatch(line)
        if m and m.group(1)==path:rows.append(m.group(4))
    if rows!=[sha]:return None
    files=commit.get('files',[])
    if not any(f.get('filename')==path and f.get('status') in ('added','modified') and f.get('sha')==blob for f in files):return None
    return {'kind':'owner_signed_exact_original_declaration','commit':after,'signature_sha256':hash256(str(v['signature']).encode()),'signed_payload_sha256':hash256(str(v['payload']).encode()),'message_sha256':hash256(str(c['message']).encode())}

def callback(source,proof,claim):
    if not claim:return None
    req={k:source[k] for k in ('source_sha256','species','family','canonical_path')}
    record_id=hash256(encode({'source':req,'claim':claim,'commit':proof['after']}))
    def lookup(request):
        if request!=req:return None
        return {**req,'event_schema':'sea-ledger-verified-owner-upload-v1','authenticated_owner':True,
                'scope':'isolated_candidate_construction_only','origin_attestation':'owner_attested_original',
                'event_id':'github-push-'+proof['run_id'],'source_record_id':record_id}
    return lookup

def source_key(source):
    return hash256(encode({k:source[k] for k in ('canonical_path','source_sha256')}))
def record_name(doc):return 'vibe-native-inbox-'+source_key(doc['source'])+'-'+hash256(encode(doc))+'.json'
def classify(game,p,out,source,proof,claim):
    cb=callback(source,proof,claim);r=prepare(game,p,out,verify_upload=cb)
    result={'status':r['status'],'reason':r.get('reason'),'queue_mode':'HOLD',
            'source_origin':r.get('source_origin'),'rights_independently_verified':False,
            'source_semantics_verified':False,'native_approved':False,'visual_approval':False,'production_activation':False}
    if r['status']=='HOLD' and r.get('reason')=='AUTHENTICATED_ORIGINAL_UPLOAD_ATTESTATION_REQUIRED':
        result.update(reason='HOLD_ORIGIN_ATTESTATION_REQUIRED',attempt_authorized=True,
                      missing=['exact committed first-party source receipt or verified owner-original declaration','source view/anatomy semantics'])
    elif r['status']=='EXISTING_AUTHORITATIVE_RECEIPT_HANDOFF':
        result.update(queue_mode='EXISTING_CANONICAL_DISCOVERY',existing_receipt=r['existing_receipt'],existing_receipt_sha256=r['existing_receipt_sha256'])
    elif r['status']=='PROVISIONAL_ATTEMPT_INTAKE':
        result.update(queue_mode='SPECIALIST_CALIBRATION_REQUIRED',attempt_authorized=True)
        if r['recipe_route']=='GENERIC_EXTERNAL_BIRD':
            jp=out/r['workspace']/r['attempt_job'];job=validate_handoff(jp,cb)
            result.update(queue_mode='EXTERNAL_CANDIDATE_JOB',job=str(jp.relative_to(out)),job_sha256=hash256(jp.read_bytes()))
    return result

def make_record(source,proof,claim,result):
    # Job path is reproducible from the provisional source hash, not a local
    # absolute path. No arbitrary transport data or token persisted.
    return {'schema':SCHEMA,'source':source,'push':proof,'origin_claim':claim,'result':result,'visual_approval':False,'production_activation':False}
def capture(game,out,event,env,get_run,get_commit,prior_records=None):
    repo,game,head,out=context(game,out);proof=event_context(event,env,get_run,head)
    paths=changed_sources(repo,proof['before'],proof['after']);rows=[];jobs=[];seen=set()
    commit=get_commit(proof['after']) if paths else {}
    for path in paths:
        try:
            p,s=exact_current(repo,game,head,path);claim=signed_claim(commit,head,path,s['source_sha256'],s['source_git_blob'])
            # Preserve an earlier exact origin-backed job identity instead of
            # charging a re-upload of the same bytes as a new bake. An old
            # origin-HOLD may advance only if a new genuine origin claim or
            # current canonical receipt is now available.
            reused=False
            if prior_records is not None:
                for oldname,olddoc in prior_records(source_key(s)):
                    oldresult=restored_record(game,out,olddoc,oldname,get_run,get_commit)
                    if oldresult['queue_mode'] in ('EXTERNAL_CANDIDATE_JOB','EXISTING_CANONICAL_DISCOVERY') or (claim is None and olddoc.get('origin_claim') is None):
                        rows.append({'record_reused':oldname,**oldresult})
                        if oldresult['queue_mode']=='EXTERNAL_CANDIDATE_JOB' and s['source_sha256'] not in seen:
                            seen.add(s['source_sha256']);jobs.append({'job':str((out/oldresult['job']).resolve())})
                        reused=True;break
            if reused:continue
            result=classify(game,p,out,s,proof,claim);doc=make_record(s,proof,claim,result);name=record_name(doc)
            immutable_write(out/name,encode(doc));rows.append({'record':name,**result})
            if result['queue_mode']=='EXTERNAL_CANDIDATE_JOB' and s['source_sha256'] not in seen:
                seen.add(s['source_sha256']);jobs.append({'job':str((out/result['job']).resolve())})
        except (ValueError,TypeError,KeyError,OSError) as e:rows.append({'canonical_path':path,'status':'HOLD','reason':str(e)[:160]})
    return {'rows':rows,'external_jobs':jobs,'production_activation':False}

def restored_record(game,out,doc,name,get_run,get_commit):
    repo,game,head,out=context(game,out)
    if (doc.get('schema')!=SCHEMA or doc.get('visual_approval') is not False or doc.get('production_activation') is not False
        or name!=record_name(doc)):raise ValueError('IMMUTABLE_INTAKE_RECORD_IDENTITY_MISMATCH')
    s=doc['source'];proof=doc['push'];p,actual=exact_current(repo,game,head,PFX+s['canonical_path'])
    if s!=actual:raise ValueError('CURRENT_SOURCE_BYTES_CHANGED')
    if proof.get('attempt_authorized') is not True or not SHA.fullmatch(proof.get('after','')) or proof.get('after')!=proof.get('head_sha'):raise ValueError('INVALID_ARCHIVED_PUSH_PROOF')
    verified=exact_run(get_run(proof['run_id']),proof['run_id'],proof['after'])
    # Re-runs can increase run_attempt; the immutable original is still valid
    # only if exact original run head/actor/workflow and recorded attempt exist.
    if (verified['run_attempt']<proof['run_attempt'] or any(verified[k]!=proof[k] for k in ('run_id','owner_id','repo_id','head_sha','workflow','event'))):raise ValueError('ARCHIVED_PUSH_RUN_AUTHORITY_CHANGED')
    claim=signed_claim(get_commit(proof['after']),proof['after'],PFX+s['canonical_path'],s['source_sha256'],s['source_git_blob'])
    if claim!=doc.get('origin_claim'):raise ValueError('ARCHIVED_ORIGIN_AUTHORITY_CHANGED')
    # Reclassify against current tree including new sidecar, duplicate/runtime
    # or schema changes. The old result is not a perpetual approval token.
    r=classify(game,p,out,s,proof,claim)
    if r['queue_mode']=='EXTERNAL_CANDIDATE_JOB' and (doc['result'].get('queue_mode')!='EXTERNAL_CANDIDATE_JOB' or doc['result'].get('job_sha256')!=r.get('job_sha256')):
        raise ValueError('ARCHIVED_EXTERNAL_JOB_IDENTITY_CHANGED')
    return r

def gh(*args):
    # Existing workflow token only for transport API; never serialized.
    return subprocess.check_output(['gh',*args],timeout=45)
def api(path):return json.loads(gh('api',path))
def run_api(run_id):
    if not NUM.fullmatch(str(run_id)):raise ValueError('INVALID_RUN_ID')
    return api('repos/'+REPO+'/actions/runs/'+str(run_id))
def commit_api(commit):
    if not SHA.fullmatch(commit):raise ValueError('INVALID_COMMIT_ID')
    return api('repos/'+REPO+'/commits/'+commit)
def inventory():
    release=api('repos/'+REPO+'/releases/tags/'+TAG);out={}
    raw=gh('api','--paginate','repos/'+REPO+'/releases/'+str(release['id'])+'/assets?per_page=100','--jq','.[] | {name,id,size,digest,state,uploader}').decode()
    for line in raw.splitlines():
        a=json.loads(line);n=a.get('name','')
        if not NAME.fullmatch(n):continue
        if n in out:raise ValueError('DUPLICATE_REMOTE_INTAKE_ASSET')
        out[n]=a
    return out
def bot_asset(a):
    u=a.get('uploader') or {}
    return u.get('type')=='Bot' and u.get('login')=='github-actions[bot]' and u.get('id')==41898282
def fetch_record(a,name):
    if not bot_asset(a) or a.get('state')!='uploaded' or not 0<a.get('size',0)<=LIMIT:raise ValueError('REMOTE_INTAKE_NOT_TRUSTED_WORKFLOW_ASSET')
    raw=gh('api','--header','Accept: application/octet-stream','repos/'+REPO+'/releases/assets/'+str(a['id']))
    if len(raw)!=a['size'] or a.get('digest')!='sha256:'+hash256(raw) or not name.endswith('-'+hash256(raw)+'.json'):raise ValueError('REMOTE_INTAKE_DIGEST_MISMATCH')
    return json.loads(raw)
def publish_current(out,rows):
    assets=inventory()
    for row in rows:
        n=row.get('record')
        if not n:continue
        p=out/n;raw=p.read_bytes();doc=json.loads(raw)
        if len(raw)>LIMIT or n!=record_name(doc):raise ValueError('LOCAL_INTAKE_IDENTITY_MISMATCH')
        if n in assets:
            if fetch_record(assets[n],n)!=doc:raise ValueError('REMOTE_INTAKE_IMMUTABLE_CONFLICT')
            continue
        gh('release','upload',TAG,str(p),'--repo',REPO)
        a=inventory().get(n,{})
        if fetch_record(a,n)!=doc:raise ValueError('INTAKE_UPLOAD_NOT_VERIFIED')
def recover(game,out):
    repo,game,head,out=context(game,out);assets=inventory();rows=[];jobs=[];seen=set()
    # Current source keys only; no historical or deleted source resurrected.
    for family in ('birds','fish'):
        folder=game/'tools'/family/'references'
        if not folder.is_dir() or folder.is_symlink():continue
        for p in sorted(folder.glob('*_reference.png'))[:256]:
            try:
                _,s=exact_current(repo,game,head,p.relative_to(repo).as_posix());k=source_key(s)
                names=sorted(n for n in assets if n.startswith('vibe-native-inbox-'+k+'-'))
                if not names:
                    # Existing canonical receipt discovery is independent; only
                    # anonymous image-only inputs need an actionable HOLD.
                    r=prepare(game,p,out)
                    if r['status']=='EXISTING_AUTHORITATIVE_RECEIPT_HANDOFF':rows.append({'canonical_path':s['canonical_path'],'status':r['status'],'queue_mode':'EXISTING_CANONICAL_DISCOVERY'})
                    elif r.get('reason')=='AUTHENTICATED_ORIGINAL_UPLOAD_ATTESTATION_REQUIRED':rows.append({'canonical_path':s['canonical_path'],'status':'HOLD','reason':'NO_VERIFIED_ARCHIVED_INTAKE_EVENT'})
                    continue
                if len(names)>8:raise ValueError('ARCHIVED_INTAKE_RECORD_BOUND_EXCEEDED')
                for n in names:
                    doc=fetch_record(assets[n],n);r=restored_record(game,out,doc,n,run_api,commit_api);rows.append({'record':n,**r})
                    if r['queue_mode']=='EXTERNAL_CANDIDATE_JOB' and s['source_sha256'] not in seen:
                        seen.add(s['source_sha256']);jobs.append({'job':str((out/r['job']).resolve())})
            except (ValueError,OSError,TypeError,KeyError,subprocess.SubprocessError) as e:rows.append({'canonical_path':str(p.relative_to(game)),'status':'HOLD','reason':str(e)[:160]})
    return {'rows':rows,'external_jobs':jobs,'production_activation':False}
def load_event(env):
    p=Path(env['GITHUB_EVENT_PATH']);temp=Path(env['RUNNER_TEMP']).resolve()
    if p.is_symlink() or not p.resolve().is_relative_to(temp) or not 0<p.stat().st_size<=4*1024*1024:raise ValueError('UNSAFE_GITHUB_EVENT_FILE')
    return json.loads(p.read_bytes())
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('mode',choices=['capture','recover']);p.add_argument('--root',type=Path,required=True);p.add_argument('--out',type=Path,required=True);a=p.parse_args()
    env=os.environ
    if (env.get('GITHUB_ACTIONS')!='true' or env.get('GITHUB_JOB')!='native_source' or env.get('GITHUB_REPOSITORY','').lower()!=REPO or env.get('GITHUB_REF')!=REF or env.get('GITHUB_REPOSITORY_ID')!=str(REPO_ID)):
        raise SystemExit('trusted native source workflow required')
    try:
        if a.mode=='capture':
            assets=inventory()
            def prior_records(key):
                names=sorted(n for n in assets if n.startswith('vibe-native-inbox-'+key+'-'))
                if len(names)>8:raise ValueError('ARCHIVED_INTAKE_RECORD_BOUND_EXCEEDED')
                return [(n,fetch_record(assets[n],n)) for n in names]
            d=capture(a.root,a.out,load_event(env),env,run_api,commit_api,prior_records);publish_current(a.out.resolve(),d['rows'])
        else:
            if env.get('GITHUB_EVENT_NAME')!='schedule':raise ValueError('scheduled recovery only')
            d=recover(a.root,a.out)
        # Existing common plan can append ONLY these revalidated candidate jobs
        # and bind their job/source/recipe keys to its own history.
        immutable_write(a.out.resolve()/'external_queue.json',encode({'schema':QUEUE,'jobs':d['external_jobs']}))
        print(json.dumps(d,ensure_ascii=False,sort_keys=True))
    except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError) as e:
        print(json.dumps({'status':'HOLD','reason':str(e)[:300],'external_jobs':[],'production_activation':False}))
        raise SystemExit(2)
if __name__=='__main__':main()
