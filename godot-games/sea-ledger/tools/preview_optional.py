#!/usr/bin/env python3
"""Keep optional post-release work from delaying a verified successor publisher.
Read-only public GitHub state, no workflow cancellation, no new release writes.
Unknown successor state does not claim supersession. Unknown release ownership
does stop optional work/writes; the required published APK is unaffected.
"""
import argparse
import json
import os
import re
import signal
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

ACTIVE = {'queued','pending','in_progress','waiting','requested'}
STAMP = 'preview-optional-state.json'
POLL_SECONDS = 90

def get(path):
    repo=os.environ['GITHUB_REPOSITORY']
    url=f'https://api.github.com/repos/{repo}/{path}'
    token=os.environ.get('GH_TOKEN')
    for key in ([token,None] if token else [None]):
        headers={'Accept':'application/vnd.github+json','User-Agent':'sea-ledger-preview-optional'}
        if key: headers['Authorization']='Bearer '+key
        try:
            with urllib.request.urlopen(urllib.request.Request(url,headers=headers),timeout=6) as f:
                return json.load(f)
        except (OSError,ValueError):
            pass
    return None

def owns_release(getter,sha,number):
    release=getter('releases/tags/sea-ledger-latest')
    body=release.get('body','') if isinstance(release,dict) else ''
    return (re.findall(r'^바다의 장부\(Godot 4\) 자동 미리보기 빌드 · 소스 ([0-9a-f]{12})$',body,re.M)==[sha[:12]]
            and re.findall(r'^빌드 번호: ([0-9]+)$',body,re.M)==[str(number)])

def owns_exact_release(getter,sha,number):
    if not owns_release(getter,sha,number): return False
    commit=getter('commits/sea-ledger-latest')
    return isinstance(commit,dict) and commit.get('sha')==sha

def successor(getter,run_id,number,sha):
    runs=getter('actions/workflows/sea-ledger-build.yml/runs?branch=main&per_page=12')
    if not isinstance(runs,dict) or not isinstance(runs.get('workflow_runs'),list):
        return None
    for row in runs['workflow_runs']:
        rid=row.get('id')
        if (not isinstance(rid,int) or rid==run_id or row.get('status') not in ACTIVE or row.get('head_branch')!='main'
                or not isinstance(row.get('run_number'),int) or row['run_number']<=number):
            continue
        head=row.get('head_sha','')
        if not re.fullmatch(r'[0-9a-f]{40}',head): continue
        jobs=getter(f'actions/runs/{rid}/jobs?per_page=30')
        if not isinstance(jobs,dict) or not any(j.get('name')=='build' and j.get('status') in ACTIVE for j in jobs.get('jobs',[])):
            continue
        if head!=sha:
            comparison=getter(f'compare/{sha}...{head}')
            if not isinstance(comparison,dict) or comparison.get('status')!='ahead': continue
        return rid
    return False

def check(force=False):
    sha=os.environ['GITHUB_SHA']; run_id=int(os.environ['GITHUB_RUN_ID']); number=int(os.environ['GITHUB_RUN_NUMBER'])
    path=Path(os.environ['RUNNER_TEMP'])/STAMP
    try: cache=json.loads(path.read_text())
    except (OSError,ValueError): cache={}
    if cache.get('run_id')!=run_id: cache={}
    if cache.get('stop'): return False
    if not force and time.time()-cache.get('checked',0)<POLL_SECONDS: return True
    if not owns_release(get,sha,number):
        print('PREVIEW_OPTIONAL_RELEASE_IDENTITY_UNKNOWN_OR_CHANGED',flush=True)
        return False
    newer=successor(get,run_id,number,sha)
    stop=bool(newer)
    path.write_text(json.dumps({'run_id':run_id,'checked':time.time(),'stop':stop,'successor':newer}))
    if stop: print(f'PREVIEW_OPTIONAL_SUPERSEDED_BY_{newer}',flush=True)
    elif newer is None: print('PREVIEW_OPTIONAL_SUCCESSOR_LOOKUP_UNKNOWN',flush=True)
    return not stop

def run_command(command):
    if not check(): return 75
    # Stop only the optional subprocess and descendants if a later publisher
    # becomes verifiably pending. Never cancel the Actions run itself.
    p=subprocess.Popen(command,start_new_session=True)
    try:
        while True:
            try: return p.wait(timeout=POLL_SECONDS)
            except subprocess.TimeoutExpired:
                if check(force=True): continue
                os.killpg(p.pid,signal.SIGTERM)
                try:p.wait(timeout=8)
                except subprocess.TimeoutExpired:
                    os.killpg(p.pid,signal.SIGKILL);p.wait()
                return 75
    finally:
        if p.poll() is None:
            os.killpg(p.pid,signal.SIGTERM)
            try:p.wait(timeout=8)
            except subprocess.TimeoutExpired:
                os.killpg(p.pid,signal.SIGKILL);p.wait()

def main():
    p=argparse.ArgumentParser(description=__doc__)
    mode=p.add_mutually_exclusive_group()
    mode.add_argument('--write',action='store_true',help='force immediate own-release and successor recheck')
    mode.add_argument('--release-identity',action='store_true',help='only verify the published release belongs to this run (bounded first-missing-house capture)')
    p.add_argument('command',nargs=argparse.REMAINDER)
    a=p.parse_args()
    try:
        if a.release_identity:
            if a.command: p.error('--release-identity cannot run a command')
            if not owns_exact_release(get,os.environ['GITHUB_SHA'],int(os.environ['GITHUB_RUN_NUMBER'])):
                print('PREVIEW_OPTIONAL_RELEASE_IDENTITY_UNKNOWN_OR_CHANGED',flush=True)
                return 75
            return 0
        if a.command:
            return run_command(a.command[1:] if a.command[0]=='--' else a.command)
        return 0 if check(force=a.write) else 75
    except (OSError,ValueError,KeyError,TypeError) as e:
        print('PREVIEW_OPTIONAL_LOOKUP_UNAVAILABLE',type(e).__name__,flush=True)
        return 75

if __name__=='__main__': sys.exit(main())
