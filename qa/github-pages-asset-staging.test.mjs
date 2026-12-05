// 기존 GitHub Pages 배포 단계의 캐시 원본/복원 검증 계약을 실제 파일로 검증한다.
// 별도 빌드 파이프라인을 만들지 않고 공식 workflow 내부 스테이징 코드를 실행한다.
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import {spawnSync} from 'node:child_process';

const workflow=fs.readFileSync('.github/workflows/magic-forest-pages.yml','utf8');
const begin=workflow.indexOf('          const selectedAssets=[...refs].sort();');
const end=workflow.indexOf('          // Build only the game-authored HTML.',begin);
assert.ok(begin>0&&end>begin,'canonical Pages staging step must exist');
const source=workflow.slice(begin,end);
const AsyncFunction=Object.getPrototypeOf(async function(){}).constructor;
const stage=new AsyncFunction('fs','path','crypto','cp','assetBlobs','refs','site','Buffer','console',
  source+'\nreturn {selectedAssets,missingAssets,checkedAssets,verifiedBytes};');
const gitHash=bytes=>crypto.createHash('sha1')
  .update(Buffer.from('blob '+bytes.length+'\0')).update(bytes).digest('hex');

async function fixture({originals,cache={},oversized=null,lfs=[]}){
 const directory=fs.mkdtempSync(path.join(os.tmpdir(),'jaewoon-pages-assets-'));
 const base=process.cwd(),calls=[];
 try{
  fs.mkdirSync(path.join(directory,'assets'));
  for(const [name,bytes] of Object.entries(cache))fs.writeFileSync(path.join(directory,'assets',name),bytes);
  if(oversized){
   const file=path.join(directory,'assets',oversized);
   fs.writeFileSync(file,'');fs.truncateSync(file,101*1024*1024);
  }
  const refs=new Set(Object.keys(originals).map(name=>'assets/'+name));
  const blobContents=new Map();
  const blobs=new Map(Object.entries(originals).map(([name,bytes])=>{
   const gitData=lfs.includes(name)
    ?Buffer.from('version https://git-lfs.github.com/spec/v1\noid sha256:'
      +crypto.createHash('sha256').update(bytes).digest('hex')+'\nsize '+bytes.length+'\n')
    :bytes;
   const id=gitHash(gitData);
   blobContents.set(id,gitData);
   return ['assets/'+name,id];
  }));
  const cp={execFileSync(command,args){
   assert.equal(command,'git');
   if(args[0]==='cat-file'){
    const bytes=blobContents.get(args[2]);assert.ok(bytes,'Git pointer blob must exist');
    if(args[1]==='-s')return String(bytes.length)+'\n';
    if(args[1]==='blob')return bytes.toString('utf8');
    throw Error('UNEXPECTED_CAT_FILE:'+args[1]);
   }
   assert.equal(args[0],'restore');
   assert.ok(args.includes('--ignore-skip-worktree-bits'));
   calls.push(args.slice(args.indexOf('--')+1));
   for(const file of calls.at(-1)){
    fs.mkdirSync(path.dirname(file),{recursive:true});
    fs.rmSync(file,{force:true}); // Git checkout replaces untrusted cached file
    fs.writeFileSync(file,originals[file.slice('assets/'.length)]);
   }
  }};
  process.chdir(directory);
  const result=await stage(fs,path,crypto,cp,blobs,refs,'_site',Buffer,{log(){}});
  const published=Object.fromEntries([...refs].map(file=>[file,fs.readFileSync(path.join('_site',file))]));
  const cached=Object.fromEntries([...refs].map(file=>[file,fs.readFileSync(file)]));
  return {result,published,cached,calls};
 }finally{process.chdir(base);fs.rmSync(directory,{recursive:true,force:true})}
}

test('valid cached files are verified and copied without rehydrating from Git',async()=>{
 const b=Buffer.concat([Buffer.from('PNG binary\n'),Buffer.alloc(2*1024*1024,73)]);
 const f=await fixture({originals:{'big-model.glb':b},cache:{'big-model.glb':b}});
 assert.equal(f.result.missingAssets.length,0);
 assert.equal(f.result.verifiedBytes,b.length);
 assert.equal(f.calls.length,0);
 assert.deepEqual(f.published['assets/big-model.glb'],b);
 assert.deepEqual(f.cached['assets/big-model.glb'],b);
});
test('corrupt and missing cached files are rehydrated and verified against exact Git SHA',async()=>{
 const good=Buffer.from('authoritative CC0 asset'),damaged=Buffer.from('corrupted cache content');
 const f=await fixture({originals:{'corrupt.obj':good,'missing.fbx':good},cache:{'corrupt.obj':damaged}});
 assert.deepEqual(f.calls,[['assets/corrupt.obj','assets/missing.fbx']]);
 assert.deepEqual(f.result.missingAssets,['assets/corrupt.obj','assets/missing.fbx']);
 assert.equal(f.result.checkedAssets.size,2);
 assert.deepEqual(f.published['assets/corrupt.obj'],good);
 assert.deepEqual(f.published['assets/missing.fbx'],good);
});
test('real Git LFS binary is verified using pointer SHA-256 and size without needless re-download',async()=>{
 const b=Buffer.concat([Buffer.from('BLENDER original 3D source'),Buffer.alloc(1024*1024,23)]);
 const f=await fixture({originals:{'bee-rigged.blend':b},cache:{'bee-rigged.blend':b},lfs:['bee-rigged.blend']});
 assert.deepEqual(f.result.missingAssets,[]);
 assert.equal(f.calls.length,0);
 assert.deepEqual(f.published['assets/bee-rigged.blend'],b);
});
test('cached Git LFS pointer or corrupted binary gets restored to real bytes before publication',async()=>{
 const real=Buffer.from('downloaded verified actual audio');
 const ptr=Buffer.from('version https://git-lfs.github.com/spec/v1\noid sha256:'
    +crypto.createHash('sha256').update(real).digest('hex')+'\nsize '+real.length+'\n');
 const f=await fixture({originals:{'impact.ogg':real},cache:{'impact.ogg':ptr},lfs:['impact.ogg']});
 assert.deepEqual(f.result.missingAssets,['assets/impact.ogg']);
 assert.deepEqual(f.published['assets/impact.ogg'],real);
});
test('Git LFS pointers and oversized files still fail closed',async()=>{
 const pointer=Buffer.from('version https://git-lfs.github.com/spec/v1\noid sha256:deadbeef\n');
 await assert.rejects(()=>fixture({originals:{'not-real.glb':pointer},cache:{'not-real.glb':pointer}}),
  /GITHUB_PAGES_LFS_POINTER_NOT_PLAYABLE/);
 await assert.rejects(()=>fixture({originals:{'big.fbx':Buffer.from('expected')} ,oversized:'big.fbx'}),
  /GITHUB_PAGES_ASSET_TOO_LARGE/);
});
test('duplicate full-memory reads and duplicate SHA passes cannot return',()=>{
 assert.match(source,/Buffer\.allocUnsafe\(1024\*1024\)/);
 assert.match(source,/await fd\.read\(ioBuffer/);
 assert.match(source,/getLfsEvidence/);
 assert.match(source,/createHash\('sha256'\)/);
 assert.match(source,/GITHUB_PAGES_LFS_POINTER_NOT_PLAYABLE/);
 assert.match(source,/fs\.promises\.copyFile\(asset,target,fs\.constants\.COPYFILE_FICLONE\)/);
 assert.doesNotMatch(source,/fs\.readFileSync\(asset\)/);
 assert.doesNotMatch(source,/fs\.writeFileSync\(target,source\)/);
 assert.match(workflow,/node --test qa\/github-pages-asset-staging\.test\.mjs/);
});

test('queued Pages pruning cancels only superseded same-owner PR runs',()=>{
 const start=workflow.indexOf("          import {execFileSync} from 'node:child_process';");
 const stop=workflow.indexOf('          NODE',start);
 const code=workflow.slice(start,stop).replace(/          /g,'').replace(/import .*?;\n/,'');
 const repo='hans1177/jaewoon-games',old='a'.repeat(40),current='b'.repeat(40);
 const base={event:'pull_request',status:'queued',head_repository:{full_name:repo},actor:{login:'hans1177'},head_branch:'patch',head_sha:old};
 const runs=[{...base,id:1},{...base,id:2,event:'push'},{...base,id:3,status:'in_progress'},
  {...base,id:4,head_repository:{full_name:'other/fork'}},{...base,id:5,head_sha:current},
  {...base,id:6,head_branch:'ambiguous'},{...base,id:7,head_branch:'started'}];
 const cancelled=[];
 const exec=(command,args)=>{
  assert.equal(command,'gh');const method=args[2],route=args[3];
  if(method==='POST'){cancelled.push(route);return '';}
  if(route.includes('/workflows/'))return JSON.stringify({workflow_runs:runs});
  if(route.includes('pulls?'))return JSON.stringify(route.includes('ambiguous')?[]:[{head:{repo:{full_name:repo},ref:route.includes('started')?'started':'patch',sha:current}}]);
  const id=Number(route.split('/').at(-1));return JSON.stringify({...runs.find(x=>x.id===id),...(id===7?{status:'in_progress'}:{})});
 };
 new Function('execFileSync','process','console',code)(exec,{env:{GITHUB_REPOSITORY:repo,GITHUB_RUN_ID:'99'}},{log(){}});
 assert.deepEqual(cancelled,['repos/'+repo+'/actions/runs/1/cancel']);
});

test('repeated main pushes never abort active package, and coalesce only superseded idle jobs',()=>{
 const header=workflow.split('  deploy:')[1].split('    steps:')[0];
 assert.match(header,/cancel-in-progress: \$\{\{ github\.event_name == 'pull_request' \}\}/);
 const start=workflow.indexOf("          import {execFileSync} from 'node:child_process';");
 const end=workflow.indexOf('          NODE',start);
 const code=workflow.slice(start,end).replace(/          /g,'').replace(/import .*?;\n/,'');
 const repo='hans1177/jaewoon-games',old='a'.repeat(40),newest='b'.repeat(40);
 const mk=(id,status,sha=old)=>({id,event:'push',status,head_branch:'main',head_sha:sha,head_repository:{full_name:repo}});
 const runs=[
  mk(101,'in_progress'),  // active build has started staging: must survive.
  mk(102,'queued'),       // superseded idle job: may be discarded.
  mk(103,'pending'),      // completed staging, waiting for release: must survive.
  mk(104,'queued',newest),// latest build never discarded.
  {...mk(105,'queued'),head_repository:{full_name:'foreign/fork'}},
  mk(106,'queued','c'.repeat(40)) // diverged ancestry must not be cancelled.
 ];
 const removed=[];
 const exec=(command,args)=>{
  assert.equal(command,'gh');
  const method=args[2],route=args[3];
  if(method==='POST'){removed.push(route);return '';}
  if(route.endsWith('/commits/main'))return JSON.stringify({sha:newest});
  if(route.includes('event=pull_request'))return JSON.stringify({workflow_runs:[]});
  if(route.includes('event=push'))return JSON.stringify({workflow_runs:runs});
  if(route.includes('/compare/'))return JSON.stringify({status:route.includes('c'.repeat(40))?'diverged':'ahead',total_commits:1});
  if(route.endsWith('/jobs?per_page=100')){
   const id=Number(route.split('/').at(-2));
   return JSON.stringify({jobs:id===101?[{name:'deploy',status:'in_progress'}]:id===103?[{name:'deploy',status:'completed'}]:[]});
  }
  const id=Number(route.split('/').at(-1));
  return JSON.stringify(runs.find(x=>x.id===id));
 };
 // Model a frequent change while a main build and a publish job are active.
 new Function('execFileSync','process','console',code)(
  exec,{env:{GITHUB_REPOSITORY:repo,GITHUB_RUN_ID:'999',GITHUB_SHA:newest}},{log(){}});
 assert.deepEqual(removed,['repos/'+repo+'/actions/runs/102/cancel']);
});

test('publication lock ends after official deploy while existing route and browser QA run afterwards',()=>{
 const publish=workflow.slice(workflow.indexOf('  publish-pages:'),workflow.indexOf('  post-publication-3d-smoke:'));
 const post=workflow.slice(workflow.indexOf('  post-publication-3d-smoke:'));
 assert.match(publish,/uses: actions\/deploy-pages@v4/);
 assert.doesNotMatch(publish,/director_live_qa|xargs|vibe-browser-smoke/);
 assert.match(post,/id: director_live_qa/);assert.match(post,/id: forest_native_3d_live_qa/);
 assert.match(post,/POST_PUBLISH_SMOKE_EXACT_SHA=PASS/);
 assert.match(post,/needs\.publish-pages\.outputs\.page_url/);
});

// 파일 준비를 병렬화하되 게시 원본·최종 게시 잠금은 별도로 보존한다.
test('main builds use exactly two parity lanes and preserve active work',()=>{
 const header=workflow.split('  deploy:')[1].split('    steps:')[0];
 assert.match(header,/pages-main-build-latest-\{0\}/);
 assert.match(header,/github\.run_number/);
 const suffixes=[...header.matchAll(/endsWith\(format\('\{0\}', github\.run_number\), '([0-9])'\)/g)].map(m=>m[1]);
 assert.deepEqual(suffixes,['0','2','4','6','8']);
 const counts={even:0,odd:0};for(let n=1;n<=20;n++)counts[suffixes.includes(String(n).slice(-1))?'even':'odd']++;
 assert.deepEqual(counts,{even:10,odd:10});
 assert.match(workflow,/node --test --test-concurrency=4 qa\/vibe-fighting-engine\.test\.mjs/);
 assert.match(header,/cancel-in-progress: \$\{\{ github\.event_name == 'pull_request' \}\}/);
});
test('asset verification performs overlapping reads with an eight-file safety bound',async()=>{
 const originalOpen=fs.promises.open;let active=0,peak=0;
 fs.promises.open=async(...args)=>{
  const fd=await originalOpen(...args);active++;peak=Math.max(peak,active);
  return {async read(...params){await new Promise(r=>setTimeout(r,3));return fd.read(...params);},async close(){try{await fd.close()}finally{active--;}}};
 };
 try{
  const originals=Object.fromEntries(Array.from({length:11},(_,i)=>['model-'+i+'.glb',Buffer.from('verified model '+i)]));
  const f=await fixture({originals,cache:originals});
  assert(peak>1,'file verification must actually overlap');assert(peak<=8,'bounded file descriptors and memory (8 MiB maximum)');
  assert.equal(active,0);assert.equal(f.result.checkedAssets.size,11);assert.equal(f.calls.length,0);
 }finally{fs.promises.open=originalOpen;}
});
test('parallel builds cannot push an older shared branch over a newer source',()=>{
 const branch=workflow.slice(workflow.indexOf('      - name: Publish gh-pages without force'),workflow.indexOf('      - name: Prepare retained Pages artifact'));
 assert.match(branch,/compare\/\$GITHUB_SHA\.\.\.\$retained_source/);
 assert.match(branch,/ahead\) shared_write_skipped=true/);
 assert.match(branch,/PAGES_OLDER_SHARED_WRITE_SKIPPED/);
 assert.ok(branch.indexOf('if [ "$shared_write_skipped" = true ]')<branch.indexOf('push origin HEAD:gh-pages'));
 assert.match(branch,/merge-base --is-ancestor HEAD FETCH_HEAD/);
 assert.doesNotMatch(branch,/push[^\n]*--force/);
 const publish=workflow.slice(workflow.indexOf('  publish-pages:'),workflow.indexOf('  post-publication-3d-smoke:'));
 assert.match(publish,/group: magic-forest-pages-main-publish/);
 assert.match(publish,/runs-on: ubuntu-latest/);assert.match(publish,/timeout-minutes: 15/);
 const post=workflow.slice(workflow.indexOf('  post-publication-3d-smoke:'));
 assert.match(post,/group: pages-post-publication-qa/);
 assert.match(post,/cancel-in-progress: false/);
 assert.doesNotMatch(publish,/pages-post-publication-qa/);
});

test('shared-branch admission executes ancestry checks and rejects unknown or diverged sources',()=>{
 const from=workflow.indexOf('            retained_source="$(node -p');
 const to=workflow.indexOf('            # Preserve remaining games;',from);
 assert(from>0&&to>from);const decision=workflow.slice(from,to);
 const directory=fs.mkdtempSync(path.join(os.tmpdir(),'pages-parallel-ancestry-'));
 try{
  fs.mkdirSync(path.join(directory,'site/web-games'),{recursive:true});
  const sha='a'.repeat(40),retained='b'.repeat(40);
  const check=(source,status,exit,skip)=>{
   fs.writeFileSync(path.join(directory,'site/web-games/publish-manifest.json'),JSON.stringify({sourceSha:source}));
   const script='gh(){ printf "%s" "$COMPARE_DATA"; }\nsite="$TEST_SITE"\n'+decision+'\nprintf "%s" "$shared_write_skipped"\n';
   const result=spawnSync('bash',['-e'],{input:script,encoding:'utf8',env:{...process.env,GITHUB_SHA:sha,GITHUB_REPOSITORY:'hans1177/jaewoon-games',RUNNER_TEMP:directory,TEST_SITE:path.join(directory,'site'),COMPARE_DATA:JSON.stringify({status})}});
   assert.equal(result.status,exit,result.stderr);if(exit===0)assert.equal(result.stdout,skip);
  };
  check(retained,'ahead',0,'true');check(retained,'behind',0,'false');check(sha,'identical',0,'false');check(retained,'diverged',1);check(retained,'unknown',1);check('invalid','ahead',1);
 }finally{fs.rmSync(directory,{recursive:true,force:true});}
});


test('continuous main commits admit only strictly forward Pages snapshots',()=>{
 const start=workflow.indexOf('      - name: Reject superseded main before any large asset staging');
 const end=workflow.indexOf('      - name: Prune superseded owner PR builds from the existing Pages queue',start);
 assert(start>=0&&end>start);
 const raw=workflow.slice(workflow.indexOf('          set -euo pipefail',start),end);
 const body=raw.split('\n').map(line=>line.startsWith('          ')?line.slice(10):line).join('\n');
 const source='b'.repeat(40),latest='c'.repeat(40),retained='a'.repeat(40);
 const run=(newer,previous,current=latest)=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'pages-source-admission-'));
  try{
   const resultPath=path.join(dir,'result');
   const manifest=Buffer.from(JSON.stringify({sourceSha:retained})).toString('base64');
   const gh=`gh(){
     case "$*" in
       *"/commits/main"*) printf '%s\\n' "$TEST_LATEST" ;;
       *"/contents/web-games/publish-manifest.json?ref=gh-pages"*) printf '%s\\n' "$TEST_MANIFEST" ;;
       *"/compare/$TEST_SOURCE...$TEST_LATEST"*) printf '%s\\n' "$TEST_NEWER" ;;
       *"/compare/$TEST_RETAINED...$TEST_SOURCE"*) printf '%s\\n' "$TEST_PREVIOUS" ;;
       *"/runs?head_sha="*) printf '1\\n' ;;
       *) return 12 ;;
     esac
   }
   `;
   const proc=spawnSync('bash',['-e'],{input:gh+body,encoding:'utf8',env:{
    ...process.env,GITHUB_SHA:source,GITHUB_REPOSITORY:'hans1177/jaewoon-games',GITHUB_OUTPUT:resultPath,
    TEST_LATEST:current,TEST_SOURCE:source,TEST_RETAINED:retained,TEST_MANIFEST:manifest,
    TEST_NEWER:newer,TEST_PREVIOUS:previous
   }});
   assert.equal(proc.status,0,proc.stderr+'\\n'+proc.stdout);
   return fs.readFileSync(resultPath,'utf8');
  }finally{fs.rmSync(dir,{recursive:true,force:true});}
 };
 assert.match(run('ahead','ahead'),/current=true/,'newer intermediate source can build');
 assert.match(run('identical','ahead',source),/current=true/,'latest source can build');
 assert.match(run('ahead','behind'),/current=false/,'never build older than gh-pages source');
 assert.match(run('diverged','ahead'),/current=false/,'diverged source is rejected');
 assert.match(run('ahead','identical'),/current=false/,'already staged candidate is coalesced');
 assert.match(workflow,/PAGES_MONOTONIC_PUBLICATION_ADMITTED=/);
 assert.match(workflow,/group: magic-forest-pages-main-publish/);
 assert.match(workflow,/uses: actions\/deploy-pages@v4/);
});

test('official Pages artifact is exactly the committed gh-pages snapshot with no second 854MB copy',()=>{
 const from=workflow.indexOf('      - name: Prepare retained Pages artifact without Git history');
 const to=workflow.indexOf('  publish-pages:',from);
 const section=workflow.slice(from,to);
 assert.match(section,/PAGES_SINGLE_SNAPSHOT_ZERO_COPY=PASS/);
 assert.match(section,/rm -rf -- "\$artifact\/\.git"/);
 assert.match(section,/WEB_PAGES_EXACT_ARTIFACT_SOURCE_SHA/);
 assert.match(section,/path: \$\{\{ runner\.temp \}\}\/jaewoon-pages-publish/);
 assert.doesNotMatch(section,/cp -a|jaewoon-pages-artifact/);
});
test('final Pages admission publishes completed forward snapshots and rejects public rollback',()=>{
 const from=workflow.indexOf('      - name: Admit latest main or identical publication inputs');
 const to=workflow.indexOf('      - name: Deploy GitHub Pages explicitly',from);
 const section=workflow.slice(from,to);
 const body=section.slice(section.indexOf('          set -euo pipefail')).split('\n')
   .map(line=>line.startsWith('          ')?line.slice(10):line).join('\n');
 const candidate='b'.repeat(40),latest='c'.repeat(40),previous='a'.repeat(40);
 const run=(relation,{publicSha=previous,mainRelation='ahead'}={})=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'pages-live-admission-'));
  try{
   const output=path.join(dir,'result');
   const mocks=`gh(){
     case "$*" in
       *"/commits/main"*) printf '%s' "$TEST_LATEST" ;;
       *"/compare/$GITHUB_SHA...$TEST_LATEST"*) printf '%s' "$TEST_MAIN_RELATION" ;;
       *"/compare/"*) printf '%s' "$TEST_PUBLIC_RELATION" ;;
       *) return 12 ;;
     esac
   }
   curl(){ printf '%s' "$TEST_MANIFEST"; }
   `;
   const result=spawnSync('bash',['-e'],{input:mocks+body,encoding:'utf8',env:{...process.env,
    GITHUB_SHA:candidate,GITHUB_REPOSITORY:'hans1177/jaewoon-games',GITHUB_RUN_ID:'123',
    RUNNER_TEMP:dir,GITHUB_OUTPUT:output,TEST_LATEST:latest,TEST_MAIN_RELATION:mainRelation,
    TEST_PUBLIC_RELATION:relation,TEST_MANIFEST:JSON.stringify({sourceSha:publicSha})}});
   return {...result,output:fs.existsSync(output)?fs.readFileSync(output,'utf8'):''};
  }finally{fs.rmSync(dir,{recursive:true,force:true});}
 };
 const forward=run('ahead');assert.equal(forward.status,0,forward.stderr);assert.match(forward.output,/publish=true/);
 const rollback=run('behind');assert.equal(rollback.status,0,rollback.stderr);assert.match(rollback.output,/publish=false/);
 const same=run('identical',{publicSha:candidate});assert.equal(same.status,0,same.stderr);assert.match(same.output,/publish=false/);
 assert.notEqual(run('diverged').status,0);
 assert.notEqual(run('ahead',{mainRelation:'diverged'}).status,0);
 assert.notEqual(run('ahead',{publicSha:'invalid'}).status,0);
 assert.doesNotMatch(section,/PAGES_SUPERSEDED_ATOMIC_SNAPSHOT_SKIPPED/);
 assert.match(section,/Cache-Control: no-cache/);
 assert.match(section,/publication_check=\$GITHUB_RUN_ID/);
});
test('the complete canonical async staging program builds independent game routes and exact source assets',()=>{
 const start=workflow.indexOf("          node <<'NODE'",workflow.indexOf('      - name: Prepare all registered game routes'));
 const stop=workflow.indexOf('\n          NODE',start);assert(start>0&&stop>start);
 const code=workflow.slice(workflow.indexOf('\n',start)+1,stop);
 const directory=fs.mkdtempSync(path.join(os.tmpdir(),'pages-parallel-staging-'));
 const put=(file,body)=>{const full=path.join(directory,file);fs.mkdirSync(path.dirname(full),{recursive:true});fs.writeFileSync(full,body);};
 const git=(...args)=>{const r=spawnSync('git',args,{cwd:directory,encoding:'utf8'});assert.equal(r.status,0,r.stderr);return r.stdout.trim();};
 try{
  const games=['fantasy-survival','second-game','third-game'];
  for(const id of games)put('web-games/'+id+'/index.html','<html><script src="/assets/scene.mjs"></script>'+id+'</html>');
  put('web-games/fantasy-survival/tier.html','<html>기존 순위</html>');
  put('game-catalog.json',JSON.stringify({games:games.map(id=>({id,webPath:'/web-games/'+id+'/',ownerWebSourceState:'ACTIVE'}))}));
  const statics=/const staticFiles=\[([\s\S]*?)\];/.exec(code)[1];
  for(const match of statics.matchAll(/'([^']+)'/g))if(match[1]!=='game-catalog.json')put(match[1],match[1].endsWith('.json')?'{}':'existing source');
  const runtimes=/for\(const shared of \[([^\]]+)\]/.exec(code)[1];
  for(const match of runtimes.matchAll(/'([^']+)'/g))put('assets/'+match[1],'// canonical shared runtime');
  put('assets/vibe-model-preview.html','<html>source preview</html>');put('assets/scene.mjs','// scene source');put('assets/texture.bin',Buffer.alloc(10000,42));
  put('roblox-games/first/default.project.json',JSON.stringify({tree:{ReplicatedStorage:{Shared:{$path:'shared',VibeScene:{$path:'../../assets/scene.mjs'}}}}}));
  put('roblox-games/second/default.project.json',JSON.stringify({tree:{ReplicatedStorage:{Shared:{$path:'shared'}}}}));
  git('init','--quiet');git('add','--all');git('-c','user.name=QA','-c','user.email=qa@example.invalid','commit','--quiet','-m','fixture');const sha=git('rev-parse','HEAD');
  fs.writeFileSync(path.join(directory,'assets/scene.mjs'),'cache pollution');
  const result=spawnSync(process.execPath,['-'],{cwd:directory,input:code,encoding:'utf8',env:{...process.env,GITHUB_SHA:sha}});
  assert.equal(result.status,0,result.stderr+'\n'+result.stdout);
  const manifest=JSON.parse(fs.readFileSync(path.join(directory,'_site/web-games/publish-manifest.json'),'utf8'));
  assert.equal(manifest.sourceSha,sha);assert.equal(manifest.routes.length,3);
  assert.equal(manifest.robloxBindingIndexVersion,1);
  assert.equal(manifest.robloxBindingIndexIncomplete,false);
  assert.deepEqual(manifest.robloxAssetBindings['assets/scene.mjs'],['first']);
  assert.equal(manifest.robloxAssetBindings['assets/texture.bin'],undefined);
  for(const id of games){assert.match(fs.readFileSync(path.join(directory,'_site/web-games/'+id+'/index.html'),'utf8'),/\/jaewoon-games\/assets\/scene\.mjs/);assert.match(manifest.sourceTreeShas[id],/^[a-f0-9]{40}$/);}
  assert.equal(fs.readFileSync(path.join(directory,'_site/assets/scene.mjs'),'utf8'),'// scene source');
  assert.match(result.stdout,/PAGES_GAME_COPY_PARALLELISM=8/);assert.match(result.stdout,/PAGES_ASSET_IO_PARALLELISM=8/);
 }finally{fs.rmSync(directory,{recursive:true,force:true});}
});

// 늦게 끝난 구형 빌드가 새 게시본 뒤에서 1GB 아티팩트를 업로드하지 않도록 회귀 방지.
test('superseded Pages snapshot never uploads or enters the official publish job',()=>{
 const branch=workflow.slice(workflow.indexOf('      - name: Publish gh-pages without force'),workflow.indexOf('      - name: Prepare retained Pages artifact'));
 const early=branch.indexOf('PAGES_OLDER_SHARED_WRITE_SKIPPED=');
 const retainedCopy=branch.indexOf('rsync -a "$GITHUB_WORKSPACE/_site/"');
 assert.ok(early>0&&retainedCopy>early,'superseded source must exit before full site copy');
 assert.ok(branch.slice(0,retainedCopy).includes('artifact_ready=false'));
 assert.ok(branch.slice(0,retainedCopy).includes('exit 0'));
 assert.ok(branch.includes('artifact_ready=true'));
 assert.ok(branch.includes('id: pages_branch_publish'));
 const header=workflow.split('  deploy:')[1].split('    steps:')[0];
 assert.ok(header.includes('artifact_ready: ${{ steps.pages_branch_publish.outputs.artifact_ready }}'));
 for(const name of ['Prepare retained Pages artifact without Git history','Upload GitHub Pages artifact using official free Action']){
  const from=workflow.indexOf('      - name: '+name);
  assert.ok(from>0,name);
  const guard=workflow.slice(from,from+300);
  assert.ok(guard.includes("steps.pages_branch_publish.outputs.artifact_ready == 'true'"));
 }
 const publish=workflow.slice(workflow.indexOf('  publish-pages:'),workflow.indexOf('  post-publication-3d-smoke:'));
 assert.ok(publish.includes("needs.deploy.outputs.artifact_ready == 'true'"));
 assert.ok(publish.includes('uses: actions/deploy-pages@v4'));
});


test('published Gem Survivor smoke reads live species without a local game checkout',async()=>{
 const smoke=fs.readFileSync('qa/vibe-browser-smoke.mjs','utf8');
 const renderer=fs.readFileSync('web-games/gem-survivor/gem3d.mjs','utf8');
 const literal=renderer.match(/const SPECIES=\[([^\]]+)\]/);
 assert.ok(literal);
 const species=[...literal[1].matchAll(/['"]([^'"]+)['"]/g)].map(row=>row[1]);
 assert.ok(species.length>=14);
 assert.equal(new Set(species).size,species.length);
 assert.match(smoke,/GEM_NATIVE_SPECIES_NOT_FULLY_RENDERED/);
 assert.match(smoke,/species.length/);
 assert.doesNotMatch(smoke,/getAttribute\('data-authored-monster-kinds'\),'14'/);
 assert.doesNotMatch(smoke,/fs\.readFileSync\('web-games\/gem-survivor\/gem3d\.mjs'/);
 const start=smoke.indexOf('   const speciesResponse=');
 const stop=smoke.indexOf('  for(const mobile of [false,true])',start);
 assert.ok(start>0&&stop>start);
 const readSpecies=new AsyncFunction('page','liveBase','assert',smoke.slice(start,stop)+'\nreturn species;');
 const requests=[];
 const page={request:{get:async url=>{requests.push(url);return {ok:()=>true,text:async()=>renderer};}}};
 const live='https://hans1177.github.io/jaewoon-games/';
 assert.deepEqual(await readSpecies(page,live,assert),species);
 assert.deepEqual(requests,[live+'web-games/gem-survivor/gem3d.mjs']);
 await assert.rejects(readSpecies({request:{get:async()=>({ok:()=>false})}},live,assert),/GEM_PUBLIC_RENDERER_HTTP/);
 await assert.rejects(readSpecies({request:{get:async()=>({ok:()=>true,text:async()=>'<html>unavailable</html>'})}},live,assert),/GEM_NATIVE_SPECIES_DECLARATION_MISSING/);
});

// 영구 삭제된 게임은 배포 검사나 공개 카탈로그에 다시 진입하지 않아야 한다.
test('permanently retired Cozy Island stays out of published routes and browser smoke',()=>{
 const catalog=JSON.parse(fs.readFileSync('game-catalog.json','utf8'));
 const smoke=fs.readFileSync('qa/vibe-browser-smoke.mjs','utf8');
 assert.ok(catalog.permanentRemovalPolicy.ids.includes('cozy-island'));
 assert.equal(catalog.permanentRemovalPolicy.reentryAllowed,false);
 assert.ok(!catalog.games.some(game=>game.id==='cozy-island'));
 assert.equal(fs.existsSync('web-games/cozy-island/render-v3.js'),false);
 assert.doesNotMatch(smoke,/IslandRendererV3|signTextures3d|web-games\/cozy-island\//);
});

// 공개판의 입력 검사는 첫 프레임 좌표와 실제 이동을 비교하며 시간 경과만으로 성공하지 않는다.
test('published Gem Survivor movement smoke uses an initialized game frame',()=>{
 const smoke=fs.readFileSync('qa/vibe-browser-smoke.mjs','utf8');
 const start=smoke.indexOf("  for(const mobile of [false,true])");
 const end=smoke.indexOf("  // Post-deploy validation",start);
 assert.ok(start>0&&end>start);
 const block=smoke.slice(start,end);
 assert.match(block,/game\?\.running&&!game\.paused&&x>0/);
 assert.match(block,/Math\.abs\(x-game\.player\.x\)<1/);
 assert.match(block,/Input\.dispatchTouchEvent/);
 assert.match(block,/gem\.keyboard\.down\('d'\)/);
 assert.match(block,/dataset\.playerX\)>x\+25/);
 assert.doesNotMatch(block,/waitForTimeout\(700\)/);
});

// 사후검증 병목: 12분 이상 걸리던 apt 글꼴 설치를 반복하지 않고 게시본 교체를 재확인한다.
test('post-deploy browser checks source again after fast install',()=>{
 const post=workflow.slice(workflow.indexOf('  post-publication-3d-smoke:'));
 assert.match(post,/npx playwright install --only-shell chromium/);
 assert.doesNotMatch(post,/playwright install --with-deps/);
 assert.match(post,/id: browser_revision/);
 assert.match(post,/POST_PUBLISH_BROWSER_SETUP_SUPERSEDED_BY/);
 assert.match(post,/if: steps\.browser_revision\.outputs\.exact == 'true'/);
 assert.match(post,/node qa\/vibe-browser-smoke\.mjs/);
});

