import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import {createHash} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import os from 'node:os';
import path from 'node:path';
import {runInNewContext} from 'node:vm';
import {
  csrfFetch,
  createRobloxDedicatedExperience,
  configureRobloxExperience,
  introspectRobloxApiKey,
  ensureRobloxExperiencePrivate,
  publishRobloxDedicatedPlace,
} from '../tools/company-roblox-dedicated-experience.mjs';

// [검사 종료 진단] 시험 프로세스 강제 종료 시 마지막 시작 시험을 확인한다.
test.beforeEach(({name})=>{fs.writeSync(2,'ROBLOX_CONTRACT_TEST_START='+name+'\n');});
test.afterEach(({name})=>{fs.writeSync(2,'ROBLOX_CONTRACT_TEST_END='+name+'\n');});

// [교역품 3D] 기존 생성기를 실행해 8종의 서로 다른 메시와 모바일 삼각면 예산을 검증한다.
test('Mare trade cargo eight distinct 3D model silhouettes stay within mobile budget',()=>{
  const output=execFileSync(process.execPath,['roblox-games/mare-essentia/tools/make_cargo.mjs','--check'],{
    cwd:process.cwd(),encoding:'utf8',timeout:20000,
  });
  for(const id of ['amber','ambergris','camphor','coal','guano','gum_arabic','jade','nitrate'])
    assert.match(output,new RegExp('CARGO_3D_QUALITY_CHECK='+id+' TRIANGLES=\\d+'));
  assert.match(output,/CARGO_3D_UNIQUE_SHAPES=8 PASS/);
});

test('forest model registration fails closed when cached creator does not match the API key owner',()=>{
  const uploader=fs.readFileSync(new URL('../tools/baeksu-war-upload-meshes.mjs',import.meta.url),'utf8');
  const workflow=fs.readFileSync(new URL('../.github/workflows/owner-roblox-dedicated-private-experiences.yml',import.meta.url),'utf8');
  assert.match(uploader,/const scope=await introspectRobloxApiKey\(\{apiKey:key\}\)/);
  assert.match(uploader,/MODEL_CREATOR_API_KEY_OWNER_MISMATCH/);
  assert.match(uploader,/MODEL_CREATOR_ASSET_WRITE_SCOPE_REQUIRED/);
  assert.doesNotMatch(uploader,/const cookie=/);
  // 실제 모델 등록 책임은 uploader에 있다. 게시 workflow는 같은 Open Cloud 키로
  // 원본 Universe Use 권한을 확인하며 다른 계정으로 전환하지 않는다.
  assert.match(workflow,/const apiKey=String\(process\.env\.ROBLOX_OPEN_CLOUD_API_KEY\|\|''\)\.trim\(\)/);
  assert.match(workflow,/ROBLOX_CC0_GRANT_RIGHTS_REQUIRED=ASSET_PERMISSIONS_WRITE_AND_ASSET_SUBJECT_ACCESS/);
});

test('Forest dedicated publishing and CC0 registration never reuse a different account cookie',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/owner-roblox-dedicated-private-experiences.yml',import.meta.url),'utf8');
  const uploader=fs.readFileSync(new URL('../tools/baeksu-war-upload-meshes.mjs',import.meta.url),'utf8');
  for(const text of [workflow,uploader]){
    assert.doesNotMatch(text,/ROBLOX_ROBLOSECURITY|ROBLOX_SECURITY_COOKIE|OWNER_COOKIE_CSRF/);
  }
  assert.doesNotMatch(workflow,/Register 12 original prologue scenes|FOREST_INTRO_AUTH_ROUTE/);
  assert.match(workflow,/ROBLOX_CC0_GRANT_OPEN_CLOUD_API_KEY_REQUIRED/);
  assert.match(uploader,/headers:\{\.\.\.\(opts\.headers\|\|\{\}\),'x-api-key':key\}/);
});


test('csrfFetch retries once with x-csrf-token', async()=>{
  const calls=[];
  const fetchImpl=async(url,init)=>{
    calls.push({url,init});
    if(calls.length===1)return new Response('{}',{status:403,headers:{'x-csrf-token':'token-1'}});
    return new Response('{}',{status:200});
  };
  const response=await csrfFetch({url:'https://example.test',cookie:'secret',fetchImpl});
  assert.equal(response.status,200);
  assert.equal(calls.length,2);
  assert.equal(calls[1].init.headers['x-csrf-token'],'token-1');
  assert.match(calls[1].init.headers.cookie,/\.ROBLOSECURITY=secret;/);
});

test('createRobloxDedicatedExperience parses dedicated universe and root place ids', async()=>{
  const calls=[];
  const fetchImpl=async(url,init={})=>{
    calls.push({url,init});
    if(calls.length===1)return new Response('{}',{status:403,headers:{'x-csrf-token':'csrf'}});
    return new Response(JSON.stringify({universeId:12345,rootPlaceId:67890}),{status:200,headers:{'content-type':'application/json'}});
  };
  const result=await createRobloxDedicatedExperience({cookie:'secret',fetchImpl});
  assert.deepEqual(result,{universeId:'12345',placeId:'67890',created:true});
  assert.equal(calls[1].url,'https://apis.roblox.com/universes/v1/universes/create');
  assert.match(String(calls[1].init.body),/templatePlaceId/);
});

test('createRobloxDedicatedExperience tries existing Open Cloud key when cookie is absent', async()=>{
  const calls=[];
  const fetchImpl=async(url,init={})=>{
    calls.push({url,init});
    return new Response(JSON.stringify({universeId:12345,rootPlaceId:67890}),{status:200,headers:{'content-type':'application/json'}});
  };
  const result=await createRobloxDedicatedExperience({cookie:'',apiKey:'key',fetchImpl});
  assert.equal(result.universeId,'12345');
  assert.equal(result.placeId,'67890');
  assert.equal(calls.length,1);
  assert.equal(calls[0].init.headers['x-api-key'],'key');
  assert.equal(calls[0].init.headers.cookie,undefined);
});

test('configureRobloxExperience uses Cloud v2 with API key and keeps target private when cookie is absent', async()=>{
  let seen=null;
  const fetchImpl=async(url,init={})=>{
    seen={url,init};
    return new Response(JSON.stringify({path:'universes/12345',displayName:'Whatever RPG',visibility:'PRIVATE'}),{status:200});
  };
  const result=await configureRobloxExperience({
    universeId:'12345',name:'Whatever RPG',description:'private',cookie:'',apiKey:'key',fetchImpl,
  });
  assert.equal(result.configured,true);
  assert.match(seen.url,/cloud\/v2\/universes\/12345\?updateMask=displayName,description,visibility$/);
  assert.equal(seen.init.headers['x-api-key'],'key');
  assert.deepEqual(JSON.parse(seen.init.body),{displayName:'Whatever RPG',description:'private',visibility:'PRIVATE'});
});

test('introspectRobloxApiKey exposes only safe scope metadata', async()=>{
  const fetchImpl=async(url,init={})=>{
    assert.equal(url,'https://apis.roblox.com/api-keys/v1/introspect');
    assert.deepEqual(JSON.parse(init.body),{apiKey:'key'});
    return new Response(JSON.stringify({
      enabled:true,
      expired:false,
      authorizedUserId:234,
      scopes:[{name:'universe-places',operations:['write'],universeIds:['*']}],
    }),{status:200});
  };
  const result=await introspectRobloxApiKey({apiKey:'key',fetchImpl});
  assert.equal(result.enabled,true);
  assert.equal(result.expired,false);
  assert.equal(result.authorizedUserId,'234');
  assert.deepEqual(result.scopes,[{
    name:'universe-places',
    operations:['write'],
    universeIds:['*'],
    userIds:[],
    groupIds:[],
  }]);
});

test('ensureRobloxExperiencePrivate falls back from Open Cloud to cookie and verifies inactive', async()=>{
  const calls=[];
  const fetchImpl=async(url,init={})=>{
    calls.push({url,init});
    if(url.includes('/legacy-develop/'))return new Response('{}',{status:403});
    if(url.endsWith('/deactivate')&&!init.headers?.['x-csrf-token'])return new Response('{}',{status:403,headers:{'x-csrf-token':'csrf2'}});
    if(url.endsWith('/deactivate'))return new Response('{}',{status:200});
    if(url.endsWith('/v1/universes/12345'))return new Response(JSON.stringify({isActive:false}),{status:200});
    throw new Error('unexpected '+url);
  };
  const result=await ensureRobloxExperiencePrivate({universeId:'12345',apiKey:'key',cookie:'secret',fetchImpl});
  assert.equal(result.private,true);
  assert.ok(calls.some(x=>x.url.includes('/legacy-develop/')));
  assert.ok(calls.some(x=>x.init.headers?.['x-csrf-token']==='csrf2'));
});

test('publishRobloxDedicatedPlace sends built place to exact dedicated target', async()=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'roblox-dedicated-'));
  const place=path.join(dir,'place.rbxlx');
  fs.writeFileSync(place,'<roblox></roblox>');
  let seen=null;
  const fetchImpl=async(url,init)=>{
    seen={url,init};
    return new Response(JSON.stringify({versionNumber:3}),{status:200,headers:{'content-type':'application/json'}});
  };
  const result=await publishRobloxDedicatedPlace({
    universeId:'12345',placeId:'67890',placeFile:place,apiKey:'key',fetchImpl,retryDelaysMs:[],
  });
  assert.equal(result.published,true);
  assert.equal(result.versionNumber,3);
  assert.equal(seen.url,'https://apis.roblox.com/universes/v1/12345/places/67890/versions?versionType=Published');
  assert.equal(seen.init.headers['x-api-key'],'key');
});


test('dedicated publishing retries observed HTTP 400 and existing HTTP 409 server-busy responses only', async()=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'roblox-publish-busy-'));
  try{
    const place=path.join(dir,'place.rbxlx');
    fs.writeFileSync(place,'<roblox></roblox>');
    const message='Save failed. Server is busy and unable to process your upload request. Please try again in a couple minutes.';
    const busy={code:'InvalidRequest',message};
    for(const status of [400,409]){
      const calls=[];
      const result=await publishRobloxDedicatedPlace({
        universeId:'12345',placeId:'67890',placeFile:place,apiKey:'key',retryDelaysMs:[0],
        fetchImpl:async(url,init)=>{
          calls.push({url,body:Buffer.from(init.body)});
          return calls.length===1?new Response(JSON.stringify(busy),{status}):new Response(JSON.stringify({versionNumber:4}),{status:200});
        },
      });
      assert.equal(result.versionNumber,4);
      assert.equal(calls.length,2);
      assert.equal(calls[0].url,calls[1].url);
      assert.deepEqual(calls[0].body,calls[1].body);
    }
    let calls=0;
    await assert.rejects(publishRobloxDedicatedPlace({
      universeId:'12345',placeId:'67890',placeFile:place,apiKey:'key',retryDelaysMs:[0],
      fetchImpl:async()=>{calls++;return new Response(JSON.stringify({code:'InvalidRequest',message:'Invalid place content'}),{status:400});},
    }),/HTTP 400/);
    assert.equal(calls,1);
    calls=0;
    await assert.rejects(publishRobloxDedicatedPlace({
      universeId:'12345',placeId:'67890',placeFile:place,apiKey:'key',retryDelaysMs:[0],
      fetchImpl:async()=>{calls++;return new Response(JSON.stringify(busy),{status:400});},
    }),/HTTP 400/);
    assert.equal(calls,2);
  }finally{fs.rmSync(dir,{recursive:true,force:true});}
});

test('dedicated Roblox titles are preserved without requiring retired game projects',()=>{
  const expected={
    'cozy-island':'포근섬: 작은 왕국 키우기',
    'daechung-rpg':'포탈 알피지',
    'fantasy-survival':'마력숲 생존기',
  };
  const workflow=fs.readFileSync(new URL('../.github/workflows/owner-roblox-dedicated-private-experiences.yml',import.meta.url),'utf8');
  for(const [gameId,title] of Object.entries(expected)){
    // 등록 대상의 공식 표시 이름은 보존한다. 삭제된 다른 게임의 원본을 부활시키지 않는다.
    assert.ok(workflow.includes("gameId:'"+gameId+"',gameName: '"+title+"'"));
    const projectFile=new URL(`../roblox-games/${gameId}/default.project.json`,import.meta.url);
    if(fs.existsSync(projectFile)&&gameId!=='fantasy-survival'){
      const project=JSON.parse(fs.readFileSync(projectFile,'utf8'));
      assert.equal(project.name,title);
    }
  }
  const active=JSON.parse(fs.readFileSync(new URL('../roblox-games/fantasy-survival/default.project.json',import.meta.url),'utf8'));
  const config=fs.readFileSync(new URL('../roblox-games/fantasy-survival/shared/GameConfig.luau',import.meta.url),'utf8');
  assert.equal(active.name,'fantasy-survival');
  assert.match(config,/GameName\s*=\s*"마력숲 생존기"/);
});

test('dedicated Roblox workflow recovers and persists the durable target registry',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/owner-roblox-dedicated-private-experiences.yml',import.meta.url),'utf8');
  assert.match(workflow,/roblox-dedicated-targets\.json/);
  assert.match(workflow,/ROBLOX_DEDICATED_TARGET_RECOVERED_FROM_REGISTRY=YES/);
  assert.match(workflow,/registry\.targets\.findIndex/);
  assert.match(workflow,/git add development-queue\.json roblox-dedicated-targets\.json/);
  assert.match(workflow,/for i in 1 2 3 4 5 6 7 8 9 10; do[\s\S]*?git reset --hard "origin\/\$COMPANY_RUNTIME_BRANCH"[\s\S]*?node <<'NODE'/);
  assert.match(workflow,/ROBLOX_DEDICATED_PERSIST_SUCCESS_ATTEMPT/);
  assert.match(workflow,/ROBLOX_DEDICATED_PERSIST_CONCURRENT_WRITE_RETRY_EXHAUSTED/);
  assert.doesNotMatch(workflow,/git rebase "origin\/\$COMPANY_RUNTIME_BRANCH"/);
  assert.match(workflow,/gameName: '포근섬: 작은 왕국 키우기'/);
  assert.match(workflow,/gameName: '포탈 알피지'/);
  assert.doesNotMatch(workflow,/gameId:'horror-escape-room'/);
  assert.match(workflow,/const canonicalSourceRevision=String\(item\.robloxSourceCommit\|\|''\)\.trim\(\)/);
  assert.match(workflow,/const canonicalArtifactIdentity=String\(item\.robloxBuildArtifactIdentity\|\|''\)\.trim\(\)/);
  assert.match(workflow,/DEDICATED_PUBLISH_ARTIFACT_NOT_BOUND_TO_CANONICAL_GAME_SOURCE/);
  assert.match(workflow,/item\.robloxRuntimeCandidateEvidence=\{/);
  assert.match(workflow,/authority:'roblox-open-cloud-dedicated-private-runtime-candidate'/);
  assert.match(workflow,/sourceRevision:canonicalSourceRevision/);
  assert.match(workflow,/artifactIdentity:canonicalArtifactIdentity/);
  assert.match(workflow,/item\.robloxInternalReleasePublished=true/);
  assert.match(workflow,/item\.currentStep='INTERNAL_PLATFORM_PLAYTEST_AND_DEBUG'/);
  assert.match(workflow,/item\.robloxFailureStage='VIBE_INTERNAL_PLAY'/);
  assert.match(workflow,/item\.robloxFailureSignature='ROBLOX_INTERNAL_VIBE_PLAY_PENDING'/);
  assert.match(workflow,/item\.routingBlockers=\['roblox-internal-vibe-play-pending'\]/);
  assert.doesNotMatch(workflow,/robloxInternalReleaseEvidence=\{[\s\S]{0,400}sourceRevision:r\.sourceRevision/);
});


test('Forest original village models register before private publishing without inventing IDs',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/owner-roblox-dedicated-private-experiences.yml',import.meta.url),'utf8');
  const registry=JSON.parse(fs.readFileSync(new URL('../roblox-games/fantasy-survival/CC0-ASSET-REGISTRY.json',import.meta.url),'utf8'));
  const source=fs.readFileSync(new URL('../tools/baeksu-war-upload-meshes.mjs',import.meta.url),'utf8');
  assert.equal(registry.villagePrefabs.sourceVerified,true);
  assert.equal(Object.keys(registry.villagePrefabs.models).length,24);
  assert.match(workflow,/Register approved Forest village originals through the existing asset pipeline/);
  assert.match(workflow,/python3 tools\/baeksu-war-author-meshes\.py -- \/tmp\/forest-village-assets --game-id=fantasy-survival/);
  assert.match(workflow,/node tools\/baeksu-war-upload-meshes\.mjs \/tmp\/forest-village-assets \/tmp\/forest-village-receipt\.json --game-id=fantasy-survival/);
  assert.match(workflow,/gh pr create --base main --head asset\/fantasy-worn-cape-rigged/);
  assert.match(workflow,/FOREST_VILLAGE_REGISTRATION_AWAIT_MAIN_MERGE/);
  assert.doesNotMatch(workflow,/Register 12 original prologue scenes|FOREST_INTRO_UNIVERSE_GRANT/);
  assert.match(workflow,/assets\/shared\/party\/village-well\.glb/);
  assert.match(workflow,/const wellEvidence='https:/);
  assert.match(workflow,/FOREST_VILLAGE_REGISTRATION_AWAIT_MAIN_MERGE[\s\S]*?exit 1/);
  assert.match(source,/FANTASY_NATIVE_MODEL_REUSED/);
  assert.match(source,/registrationVerified:Object\.keys\(village\)\.length===Object\.keys\(villageRows\)\.length/);
  assert.match(workflow,/OWNER_FOREST_VILLAGE_MODEL_REGISTRATION_REQUIRED/);
  assert.doesNotMatch(workflow,/new RegExp\('\\\\\\\\b'\+role/);
});


test('owner-direct push selects Forest when the dedicated workflow changes',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/owner-roblox-dedicated-private-experiences.yml',import.meta.url),'utf8');
  assert.match(workflow,/git diff --name-only "\$BEFORE_SHA" HEAD -- roblox-games\/ \.github\/workflows\/owner-roblox-dedicated-private-experiences\.yml/);
  assert.match(workflow,/row\.gameId==='fantasy-survival'&&changed\.includes\('\.github\/workflows\/owner-roblox-dedicated-private-experiences\.yml'\)/);
  assert.match(workflow,/needs\.contract\.outputs\.count != '0'/);
  assert.match(workflow,/OWNER_DIRECT_SELECTED_GAMES=/);
});

test('unrelated web commits do not starve the canonical Roblox owner publisher',()=>{
  const workflow=fs.readFileSync(new URL('../.github/workflows/owner-roblox-dedicated-private-experiences.yml',import.meta.url),'utf8');
  assert.match(workflow,/git diff --quiet HEAD FETCH_HEAD -- roblox-games\/ assets\/roblox\/ assets\/shared\/ assets\/external\//);
  assert.match(workflow,/OWNER_STALE_MAIN_REVISION=UNCHANGED_ROBLOX_SOURCE/);
  assert.match(workflow,/OWNER_STALE_MAIN_REVISION=SKIP_SUPERSEDED_SOURCE/);
  assert.match(workflow,/git diff --name-only "\$BEFORE_SHA" HEAD -- roblox-games\//);
  assert.match(workflow,/group: owner-roblox-dedicated-private-experiences-\$\{\{ github\.event_name == 'pull_request' && format\('qa-pr-\{0\}', github\.event\.pull_request\.number\) \|\| inputs\.game_id \|\| 'main' \}\}/);
  assert.match(workflow,/cancel-in-progress: \$\{\{ github\.event_name == 'pull_request' \}\}/);
  assert.match(workflow,/publish:\s*\n[\s\S]*?if: github\.event_name != 'pull_request'/);
  assert.match(workflow,/persist:\s*\n[\s\S]*?if: always\(\) && github\.event_name != 'pull_request'/);
  assert.equal((workflow.match(/cancel-in-progress: false/g)||[]).length,2);
  assert.doesNotMatch(workflow,/git push --force/);
});

// 제재 자산은 이름·연결 형식이 달라도 게시 요청 전에 차단한다.
test('publish rejects sanctioned image IDs before network access', async()=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'roblox-sanctioned-'));
  const place=path.join(dir,'place.rbxlx');
  let requests=0;
  const policy=JSON.parse(fs.readFileSync(new URL('../company-learning/platform-release-roadmap.json',import.meta.url),'utf8'));
  const ids=policy.livingMotionVisualQualityContract.assetAdaptation.contentSafety.blockedAssets.flatMap(row=>row.assetIds);
  try {
    for(const id of ids){
      fs.writeFileSync(place,'<roblox><string name="Source">local image = "rbxassetid://'+id+'"</string></roblox>');
      await assert.rejects(publishRobloxDedicatedPlace({
        universeId:'12345',placeId:'67890',placeFile:place,apiKey:'key',
        fetchImpl:async()=>{requests++;throw new Error('must not upload');},
      }),/REMOVED_IMAGE_ID_IN_PUBLISH_ARTIFACT/);
    }
    assert.equal(requests,0);
  } finally {fs.rmSync(dir,{recursive:true,force:true});}
});

// [실사용 권한] 모델 등록표만 통과해서는 게시할 수 없으며, 기존 공개키로 정확한
// 원본 모델 ID마다 해당 Universe 권한을 받은 뒤에만 비공개 플레이를 게시한다.
test('Forest private publisher verifies CC0 gear, item and shields with batched Universe grants',()=>{
  const source=fs.readFileSync('.github/workflows/owner-roblox-dedicated-private-experiences.yml','utf8');
  const start=source.indexOf('- name: Grant original Forest models to the existing private Universe');
  const end=source.indexOf('\n      - name: Build exact current main Roblox place',start);
  assert.ok(start>=0&&end>start);
  const block=source.slice(start,end);
  assert.match(block,/OWNER_FOREST_GEAR_SOURCE_PROVENANCE_REQUIRED/);
  assert.match(block,/OWNER_FOREST_GEAR_MODEL_BINDING_INVALID/);
  assert.match(block,/OWNER_FOREST_ITEM_PACK_SOURCE_REQUIRED/);
  assert.match(block,/OWNER_FOREST_ITEM_MODEL_BINDING_INVALID/);
  assert.match(block,/OWNER_FOREST_VILLAGE_GEAR_SOURCE_REQUIRED/);
  assert.match(block,/OWNER_FOREST_VILLAGE_GEAR_MODEL_INVALID/);
  assert.match(block,/assetIds\.slice\(offset,offset\+20\)/);
  assert.match(block,/batch\.every\(assetId=>granted\.has\(String\(assetId\)\)\)/);
  assert.match(block,/successAssetIds/);
  assert.match(block,/ROBLOX_CC0_UNIVERSE_GRANT_INCOMPLETE_HTTP_/);
  assert.match(block,/ROBLOX_CC0_UNIVERSE_GRANT_BATCH_ACCEPTED=/);
  assert.doesNotMatch(block,/ROBLOX_SECURITY_COOKIE|continue-on-error:\s*true/);
});


// [권한 거부 실증] Studio 경고를 유발한 CannotManageSubject가 발생해도
// 기존 게시 증거를 남기고 company-runtime에 실패로 보낸다. PASS를 합성하지 않는다.
test('Forest failed Universe grant records exact denied status without a false publication pass',()=>{
  const source=fs.readFileSync('.github/workflows/owner-roblox-dedicated-private-experiences.yml','utf8');
  const begin=source.indexOf('- name: Record failed Forest Universe grant in canonical publication evidence');
  const end=source.indexOf('\n      - name: Build exact current main Roblox place',begin);
  assert.ok(begin>=0&&end>begin);
  const body=source.slice(begin,end);
  assert.match(body,/failure\(\) && matrix\.gameId == 'fantasy-survival' && steps\.forest_grant\.outcome == 'failure'/);
  assert.match(source,/id: forest_grant/);
  assert.match(source,/fs\.appendFileSync\(process\.env\.GITHUB_OUTPUT/);
  assert.match(source,/if-no-files-found: error/);
  const startScript=body.indexOf("node <<'NODE'\n");
  const endScript=body.indexOf('\n          NODE',startScript);
  assert.ok(startScript>=0&&endScript>startScript);
  const script=body.slice(startScript+"node <<'NODE'\n".length,endScript);
  const writes=[];
  const originalEnv={
    GAME_ID:'fantasy-survival',GAME_NAME:'마력숲 생존기',
    OWNER_UNIVERSE_ID:'10773436325',OWNER_PLACE_ID:'108565970231899',
    GRANT_DENIAL_CODE:'CannotManageSubject',GRANT_HTTP_STATUS:'403',
    GITHUB_SHA:'a'.repeat(40),
  };
  const run=env=>runInNewContext(script,{
    process:{env},console:{log(){}},Date,
    require:name=>{
      assert.equal(name,'node:fs');
      return {
        mkdirSync(dir,options){assert.equal(dir,'/tmp/roblox-dedicated');assert.equal(options.recursive,true);},
        existsSync:()=>false,
        writeFileSync:(path,text)=>writes.push({path,data:JSON.parse(text)}),
      };
    },
  });
  run(originalEnv);
  assert.equal(writes.length,1);
  assert.equal(writes[0].path,'/tmp/roblox-dedicated/fantasy-survival.result.json');
  assert.equal(writes[0].data.sourceRevision,originalEnv.GITHUB_SHA);
  assert.equal(writes[0].data.stage,'ASSET_UNIVERSE_GRANT');
  assert.equal(writes[0].data.error,'ROBLOX_CC0_UNIVERSE_GRANT_DENIED_CannotManageSubject');
  assert.equal(writes[0].data.failureSignature,'ROBLOX_CC0_UNIVERSE_GRANT_HTTP_403');
  for(const key of ['pass','published','private'])assert.equal(writes[0].data[key],false);
  assert.throws(()=>run({...originalEnv,OWNER_UNIVERSE_ID:'123'}),/FOREST_GRANT_FAILURE_TARGET_UNVERIFIED/);
  assert.equal(writes.length,1);
});


// [마력숲 배포 인증] 사용할 수 없는 기존 키를 우회 재사용하지 않는다.
// 별도 배포키가 없거나 로블록스에서 관리 권한이 거부되면 기존 실패 보호가 작동해야 한다.
test('Forest private publish and original asset workflows require the dedicated Roblox deploy key',()=>{
  const owner=fs.readFileSync('.github/workflows/owner-roblox-dedicated-private-experiences.yml','utf8');
  const assets=fs.readFileSync('.github/workflows/horror-combat-assets.yml','utf8');
  const runtime=fs.readFileSync('.github/workflows/company-development-roblox-runtime.yml','utf8');
  assert.equal((owner.match(/ROBLOX_OPEN_CLOUD_API_KEY: \$\{\{ secrets\.ROBLOX_DEPLOY_API_KEY \}\}/g)||[]).length,4);
  assert.doesNotMatch(owner,/secrets\.ROBLOX_OPEN_CLOUD_API_KEY/);
  assert.match(assets,/ROBLOX_OPEN_CLOUD_API_KEY: \$\{\{ secrets\.ROBLOX_DEPLOY_API_KEY \}\}/);
  assert.doesNotMatch(assets,/secrets\.ROBLOX_OPEN_CLOUD_API_KEY/);
  assert.match(runtime,/matrix\.gameId == 'fantasy-survival' && secrets\.ROBLOX_DEPLOY_API_KEY/);
  assert.match(runtime,/matrix\.gameId != 'fantasy-survival' && secrets\.ROBLOX_OPEN_CLOUD_API_KEY/);
  assert.doesNotMatch(runtime,/matrix\.gameId == 'fantasy-survival' && secrets\.ROBLOX_DEPLOY_API_KEY \|\| secrets\.ROBLOX_OPEN_CLOUD_API_KEY/);
  assert.match(owner,/ROBLOX_CC0_UNIVERSE_GRANT_INCOMPLETE_HTTP_/);
  assert.match(owner,/ROBLOX_CC0_UNIVERSE_GRANT_DENIED_/);
});


// [대항해시대 Studio 자동 실행] 기존 오너 게시 워크플로의 고정 경로를 확인하고 마력숲 Studio 실행을 막는다.
test('Studio Auto QA routes Mare publisher by workflow path without launching Forest Studio',()=>{
  const qa=fs.readFileSync('.github/workflows/studio-autoqa.yml','utf8');
  const mare=fs.readFileSync('.github/workflows/owner-mare-essentia-direct-publish.yml','utf8');
  assert.ok(mare.includes('run-name: Owner Mare Essentia publish ·'));
  assert.ok(qa.includes("github.event.workflow_run.path == '.github/workflows/owner-mare-essentia-direct-publish.yml'"));
  assert.ok(qa.includes("github.event.workflow_run.conclusion == 'success'"));
  assert.ok(qa.includes("github.event.workflow_run.head_branch == 'main'"));
  assert.ok(qa.includes('workflows: ["Owner Mare Essentia Direct Publish"]'));
  assert.ok(qa.includes('if [ "$game" != mare-essentia ]; then exit 0; fi'));
  assert.ok(qa.includes('studio already queued/running for $game on $head, skip duplicate'));
  assert.ok(qa.includes('script=roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-qa-click.json'));
  assert.ok(qa.includes('contains(" · fantasy-survival ·")')); // 기존 대기 마력숲 Studio는 취소만 한다.
  assert.doesNotMatch(qa,/gh workflow run devloop-studio\.yml[^\n]*fantasy-survival/);
  assert.equal(qa.split('gh workflow run devloop-studio.yml').length-1,1);
  assert.ok(qa.includes("    - cron: '*/10 * * * *'")); // Studio 상태 확인 10분 간격
  assert.match(qa,/if \[ "\$busy" -ge 1 \]; then\s+echo "STUDIO_WATCHDOG_SKIP=RUNNER_BUSY:\$busy"\s+exit 0/);
  assert.ok(qa.includes('group: studio-autoqa-dispatch-mare-essentia'));
  // 상태별 전체 페이지에서 오래된 대기를 찾아 일반 main 검사만 10분 후 취소한다.
  assert.match(qa,/for state in queued pending requested waiting in_progress; do/);
  assert.ok(qa.includes('runs?status=$state&per_page=100'));
  assert.match(qa,/jq -s '\{workflow_runs: unique_by\(\.id\)\}'/);
  assert.ok(qa.includes('select(.head_branch == "main" and .head_sha != $head and .event == "workflow_dispatch")'));
  assert.ok(qa.includes('select((now - (.created_at | fromdateiso8601)) >= 600)'));
  assert.ok(qa.includes('select(.head_sha == $head or .status != "in_progress")'));
  assert.ok(qa.includes('STUDIO_STALE_QUEUED_CANCEL_FAILED=$id'));
  assert.ok(qa.includes('state=$(gh api "repos/$GITHUB_REPOSITORY/actions/runs/$id" --jq \'.status\')'));

  assert.match(qa,/assets\/naval\/\*\|[^\n]+mare-ships\.json\)\s+candidate=SHIPS ;;/);
  assert.ok(qa.includes('SHIPS) script=roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-ships.json ;;'));
  assert.ok(qa.includes('STUDIO_PUSH_DEVELOPMENT_SCOPE=$scope'));
  assert.doesNotMatch(qa,/scripts\+=\(|for script in/);
  assert.ok(qa.includes('github.event.repository.private == false'));
});

// [배포키 일원화] 차단된 기존 API 키를 마력숲 에셋 자동 복구에서 재사용하지 않는다.
// 자동 복구는 원본 모델을 다시 업로드하지 않고 기존 등록 ID 권한만 확인한다.
test('Forest asset recovery uses only dedicated deploy key and existing grant-only mode',()=>{
  const workflow=fs.readFileSync('.github/workflows/owner-fantasy-assets.yml','utf8');
  const keyName='$'+'{{ secrets.ROBLOX_DEPLOY_API_KEY }}';
  assert.ok(workflow.includes('ROBLOX_OPEN_CLOUD_API_KEY: '+keyName));
  assert.ok(!workflow.includes('secrets.ROBLOX_OPEN_CLOUD_API_KEY'));
  assert.ok(workflow.includes('node tools/fantasy-survival-reupload.mjs --regrant-only'));
  assert.ok(!workflow.includes('--regrant-only --camp-only'));
  const script=fs.readFileSync('tools/fantasy-survival-reupload.mjs','utf8');
  assert.ok(script.includes("const restoreOnly = process.argv.includes('--regrant-only')"));
  assert.ok(script.includes('for (const job of (restoreOnly ? campJobs : jobs))'));
});

// [불필요한 재업로드 방지] 현 main 등록 증거가 완비된 경우에만 Blender 단계를 생략한다.
// 출처·ID가 하나라도 깨지면 기존 실물 등록 경로로 되돌아가야 한다.
// 실제 외부 Universe 승인은 별도 forest_grant 단계가 계속 검사한다.
test('Forest registered gear reuse rejects missing or changed source binding and keeps live grant check',()=>{
  const workflow=fs.readFileSync('.github/workflows/owner-roblox-dedicated-private-experiences.yml','utf8');
  const begin=workflow.indexOf("if node --input-type=module <<'NODE'",workflow.indexOf('- name: Register source-verified Forest weapons and armor'));
  const end=workflow.indexOf('\n          NODE\n          then',begin);
  assert.ok(begin>=0&&end>begin);
  assert.ok(workflow.includes('FOREST_DEPLOY_API_KEY_MISSING'));
  assert.ok(workflow.includes('FOREST_GEAR_REGISTERED_IDS_REUSED_PENDING_LIVE_UNIVERSE_GRANT'));
  assert.ok(workflow.includes('node tools/baeksu-war-upload-meshes.mjs --register-forest-gear'));
  assert.ok(workflow.includes('id: forest_grant'));
  assert.ok(workflow.includes('ROBLOX_CC0_UNIVERSE_GRANT_BATCH_ACCEPTED'));
  const script=workflow.slice(begin+"if node --input-type=module <<'NODE'".length,end)
    .replace("import fs from 'node:fs';","const fs=require('node:fs');");
  const registry=JSON.parse(fs.readFileSync('roblox-games/fantasy-survival/CC0-ASSET-REGISTRY.json','utf8'));
  const ids=fs.readFileSync('roblox-games/fantasy-survival/shared/VisualAssetIds.luau','utf8');
  const run=(source,luau)=>{
    let code=null;
    runInNewContext(script,{
      require:name=>{
        assert.equal(name,'node:fs');
        return{readFileSync:file=>file.endsWith('CC0-ASSET-REGISTRY.json')?JSON.stringify(source):luau};
      },
      process:{exit:value=>{code=value;}},
    });
    return code;
  };
  assert.equal(run(registry,ids),0,'existing 20 verified registrations should skip costly re-upload');
  const id=registry.gearExpansionV1.models.gear_sword_01.assetId;
  assert.equal(run(registry,ids.replace('gear_sword_01='+id,'gear_sword_01=0')),1,
    'invalid source-to-ID mapping requires original registration');
  const tampered=structuredClone(registry);
  tampered.gearExpansionV1.models.gear_sword_01.sourceVerified=false;
  assert.equal(run(tampered,ids),1,'unverified provenance may not reuse registered assets');
});

// [대항해시대 1980 배포키] 기존 게임 게시/에셋 등록은 같은 소유 계정 키만 사용한다.
// 오디오 업로드의 기존 main 직접쓰기 경로는 이 배포키 변경에서 수정하지 않는다.
// 키 값은 저장하지 않고 GitHub Secret 이름과 기존 체험 ID의 결합만 검사한다.
test('Mare Essentia 1980 publish and asset workflows use only the dedicated deploy secret',()=>{
  const files=[
    '.github/workflows/owner-mare-essentia-direct-publish.yml',
    '.github/workflows/owner-mare-essentia-assets.yml',
  ];
  const keyName='$'+'{{ secrets.ROBLOX_DEPLOY_API_KEY }}';
  for(const file of files){
    const workflow=fs.readFileSync(file,'utf8');
    assert.ok(workflow.includes('ROBLOX_OPEN_CLOUD_API_KEY: '+keyName),file);
    assert.ok(!workflow.includes('secrets.ROBLOX_OPEN_CLOUD_API_KEY'),file);
    assert.ok(workflow.includes("ROBLOX_CREATOR_USER_ID: '11664914771'"),file);
  }
  const publish=fs.readFileSync(files[0],'utf8');
  assert.ok(publish.includes('MARE_1980_DEPLOY_API_KEY_MISSING'));
  assert.ok(publish.includes('MARE_CANONICAL_TARGET_MISMATCH'));
  assert.doesNotMatch(publish,/ROBLOX_ROBLOSECURITY:|ROBLOX_SECURITY_COOKIE:/);
  const registry=JSON.parse(fs.readFileSync('roblox-games/mare-essentia/experience-target.json','utf8'));
  assert.equal(registry.gameId,'mare-essentia');
  assert.equal(registry.universeId,'10775310508');
  assert.equal(registry.placeId,'73607605986189');
});

// [1980 전용 체험] 신규 경험 재사용에서 gameId가 다른 Place로 넘어가지 않도록 기존 인계를 검증한다.
test('1980 new experience publisher checks exact existing owner game target',()=>{
  const workflow=fs.readFileSync('.github/workflows/owner-new-experience.yml','utf8');
  assert.ok(workflow.includes('ROBLOX_OPEN_CLOUD_API_KEY: ' + '$' + '{{ secrets.ROBLOX_DEPLOY_API_KEY }}'));
  assert.ok(!workflow.includes('secrets.ROBLOX_DEPLOY_API_KEY || secrets.ROBLOX_OPEN_CLOUD_API_KEY'));
  assert.ok(workflow.includes('ROBLOX_1980_PUBLISH_API_KEY_MISSING'));
  assert.ok(workflow.includes('OWNER_EXPERIENCE_GAME_TARGET_MISMATCH'));
  assert.ok(workflow.includes('target.gameId!==game'));
  assert.ok(workflow.includes('target.universeId'));
  assert.ok(workflow.includes('target.placeId'));
  const forest=JSON.parse(fs.readFileSync('roblox-games/fantasy-survival/experience-target.json','utf8'));
  const mare=JSON.parse(fs.readFileSync('roblox-games/mare-essentia/experience-target.json','utf8'));
  assert.deepEqual([forest.gameId,forest.universeId,forest.placeId],['fantasy-survival','10775310122','70742682772890']);
  assert.deepEqual([mare.gameId,mare.universeId,mare.placeId],['mare-essentia','10775310508','73607605986189']);
});


// [새 Image 45개 공식 등록 후 게시] Actions 내부 등록 커밋으로 자동 배포가 발화하지 않은 경우도
// 기존 배포 워크플로 업데이트로 게시 가능하며, 미승인 Decal ID를 다시 게시하지 않는다.
test('Mare publisher rejects stale GUI Decal and ungranted registry assets before Rojo publishing',()=>{
  const publisher=fs.readFileSync('.github/workflows/owner-mare-essentia-direct-publish.yml','utf8');
  assert.match(publisher,/MARE_ASSET_UNIVERSE_MISMATCH/);
  assert.match(publisher,/MARE_ASSET_REGISTRY_LUAU_KEYS_MISMATCH/);
  assert.match(publisher,/MARE_ASSET_ID_OR_UNIVERSE_GRANT_UNVERIFIED/);
  assert.match(publisher,/MARE_GUI_ASSET_NOT_IMAGE/);
  assert.match(publisher,/MARE_PUBLISH_VERIFIED_REGISTERED_ASSETS=/);
  assert.ok(publisher.indexOf('MARE_GUI_ASSET_NOT_IMAGE') < publisher.indexOf('- name: Build Mare Essentia place with pinned Rojo'));
  assert.match(publisher,/'usePermissionGranted'|"usePermissionGranted"/);
  // 실제 원장 상태는 원본 수집 PR이 아니라 기존 게시기의 실데이터 게이트에서 검증한다.
  // 여기서는 동일 게시기 Python 본문을 격리된 원장으로 실행해 권한/ID/Decal 거부가 유지되는지 확인한다.
  const gate=publisher.match(/python3 - <<'PY'\n([\s\S]*?)\n          PY\n\n      - name: Setup Node/);
  assert.ok(gate,'actual pre-publish registry gate exists');
  const script=gate[1].split('\n').map(line=>line.replace(/^ {10}/,'')).join('\n');
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'mare-publish-registry-contract-'));
  try{
    const root=path.join(dir,'roblox-games/mare-essentia');
    fs.mkdirSync(path.join(root,'src/ReplicatedStorage/Shared'),{recursive:true});
    const assets=Object.fromEntries(Array.from({length:65},(_,i)=>['Goods/test_'+i,{assetId:String(i+1),assetType:'Image',usePermissionGranted:true}]));
    const ids=Object.entries(assets).map(([key,row])=>'["'+key+'"] = '+row.assetId).join('\n');
    const write=(rows,active=ids,universeId='10775310508')=>{
      fs.writeFileSync(path.join(root,'assets-registered.json'),JSON.stringify({universeId,assets:rows}));
      fs.writeFileSync(path.join(root,'src/ReplicatedStorage/Shared/AssetIds.luau'),active);
    };
    const run=()=>execFileSync('python3',['-c',script],{cwd:dir,encoding:'utf8',stdio:'pipe'});
    const reject=(marker)=>assert.throws(run,error=>String(error.stderr).includes(marker));
    write(assets);
    assert.match(run(),/MARE_PUBLISH_VERIFIED_REGISTERED_ASSETS=65/);
    const key='Goods/test_0';
    write({...assets,[key]:{...assets[key],usePermissionGranted:false}});
    reject('MARE_ASSET_ID_OR_UNIVERSE_GRANT_UNVERIFIED');
    write({...assets,[key]:{...assets[key],assetType:'Decal'}});
    reject('MARE_GUI_ASSET_NOT_IMAGE');
    write({...assets,[key]:{...assets[key],assetId:'999'}});
    reject('MARE_ASSET_ID_OR_UNIVERSE_GRANT_UNVERIFIED');
    write(assets,ids.split('\n').slice(1).join('\n'));
    reject('MARE_ASSET_REGISTRY_LUAU_KEYS_MISMATCH');
    write(assets,ids,'1');
    reject('MARE_ASSET_UNIVERSE_MISMATCH');
  }finally{fs.rmSync(dir,{recursive:true,force:true});}
});


// [대항해시대 시작 화면] 시설 탭마다 유일한 표시 이름이 있어야 Roblox Text에 nil이 전달되지 않는다.
test('Mare facility tabs provide unique nonempty labels for every rendered group',()=>{
  const client=fs.readFileSync('roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau','utf8');
  const tabsSection=client.match(/local TABS = \{([\s\S]*?)\n\}/);
  const groupsSection=client.match(/local GROUPS = \{([\s\S]*?)\n\}/);
  assert.ok(tabsSection&&groupsSection,'facility tab definitions exist');
  const names=new Map();
  for(const m of tabsSection[1].matchAll(/\{\s*id\s*=\s*"([a-z_]+)",\s*name\s*=\s*"([^"]+)"\s*\}/g)){
    assert.equal(names.has(m[1]),false,'duplicate tab label: '+m[1]);
    names.set(m[1],m[2]);
  }
  const used=[...groupsSection[1].matchAll(/tabs\s*=\s*\{([^}]+)\}/g)]
    .flatMap(m=>[...m[1].matchAll(/"([a-z_]+)"/g)].map(v=>v[1]));
  assert.ok(used.length>0,'facility tabs exist');
  for(const id of used)assert.ok(names.get(id),'facility tab has no Text label: '+id);
  assert.equal(names.get('quest'),'의뢰 일지');
  assert.equal(names.get('map'),'지도');
  assert.equal(names.get('explore'),'지상 탐험');
});

// [비주얼] 교역품은 78/60px 목록과 상세 모두 실제 Cargo 메시로 표시한다. 일반 메뉴/그림만 2D로 유지한다.
test('Mare trade cards prefer approved original art and retain registered Cargo viewports at compact mobile sizes',()=>{
  const client=fs.readFileSync('roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau','utf8');
  const assets=JSON.parse(fs.readFileSync('roblox-games/mare-essentia/assets-registered.json','utf8')).assets;
  const approved=JSON.parse(fs.readFileSync('roblox-games/mare-essentia/assets/APPROVED_IMAGES.json','utf8')).approved;
  const ids=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/AssetIds.luau','utf8');
  const specs={
    cheese:'cheese', cloth:'textiles-a', coffee:'cup-coffee', fish:'fish',
    glass:'glass', iron:'iron-bars', olive_oil:'bottle-oil', pepper:'pepper-mill',
    salt:'shaker-salt', tea:'cup-tea', timber:'wood-log-stack'
  };
  for(const [good,model] of Object.entries(specs)){
    assert.equal(assets['Goods/'+good]?.assetType,'Image',good);
    assert.equal(assets['Cargo/'+model]?.assetType,'Model',model);
    assert.equal(assets['Cargo/'+model]?.usePermissionGranted,true,model);
    assert.ok(approved['Goods/'+good],good+' approved original');
    assert.ok(ids.includes('["Goods/'+good+'"] = '+assets['Goods/'+good].assetId),good+' active original ID');
    assert.ok(ids.includes('["Cargo/'+model+'"] = '+assets['Cargo/'+model].assetId),model+' active model ID');
  }
  assert.equal(assets['Cargo/glass-wine']?.assetType,'Model');
  const visual=client.split('function H.tradeGoodVisual(id)')[1].split('\nend')[0];
  assert.match(visual,/local neutral = RESTRICTED_CARGO_ICON\[id\][\s\S]*if neutral then[\s\S]*return if AssetIds\[neutral\[1\] \.\. "\/" \.\. neutral\[2\]\] then neutral else \{ "Menu", "trade" \}[\s\S]*if AssetIds\["Goods\/" \.\. id\] then return \{ "Goods", id \} end[\s\S]*local cargo = GOOD_ICON\[id\][\s\S]*if cargo and AssetIds\[cargo\[1\] \.\. "\/" \.\. cargo\[2\]\] then return cargo end/);
  assert.match(client,/gold = \{ "Cargo", "gold-bar" \}/);
  assert.match(client,/GOOD_ICON\[id\] = spec/);
  assert.match(client,/local RESTRICTED_CARGO_ICON = \{/);
  const neutralCargo=client.split('local RESTRICTED_CARGO_ICON = {')[1].split('\n}')[0];
  for(const good of ['beer','sake','wine','rum']){
    assert.ok(neutralCargo.includes(good+' = { "Cargo", "barrel", Color3.fromRGB('),
      good+' remains the neutral registered barrel');
  }
  assert.match(client,/if kind == "Goods" or kind == "Menu" then/);
  assert.doesNotMatch(client,/kind == "Cargo" and px < 64/);
  assert.match(client,/local assetId = AssetIds\[kind \.\. "\/" \.\. asset\]/);
  assert.match(client,/local vf = Instance\.new\("ViewportFrame"\)/);
  assert.match(client,/local specimenPx = if compactTrade then 44 elseif shortScreen then 56 else 96/);
  assert.match(client,/modelIcon\(right, gi\[1\], gi\[2\], gi\[3\], specimenPx, sel\.name\)/);
  // [현행 교역 UI] 44px 목록 아이콘과 상세 표본을 분리하며 원화가 없으면 기존 Cargo 3D를 사용한다.
  assert.match(client,/local listPx = 44/);
  assert.match(client,/icon\.Size = UDim2\.fromOffset\(listPx, listPx\)/);
  assert.match(client,/icon\.Name = "TradeIndexArt"/);
  assert.match(client,/modelIcon\(row, gi\[1\], gi\[2\], gi\[3\], listPx, g\.name, nil, nil, nil, true\)/);
  // 목록의 지연 생성은 실제 등록 Cargo 모델 사용을 대체하지 않는다.
  assert.match(client,/local lazy = deferPreview and px < 144 and not shipRefit and \(kind == "Cargo" or kind == "Naval"\)/);
  // [현행 탭 교역] 제거된 별도 cardF 화면 대신 목록의 실제 상품 ID와 원화 바인딩을 확인한다.
  assert.match(client,/local gi = H\.tradeGoodVisual\(g\.id\)\s*local listArtId = H\.tradeGoodArtId\(g\.id\)/);
  assert.match(client,/function H\.tradeGoodArtId\(id\)\s*if not RESTRICTED_CARGO_ICON\[id\] then\s*return AssetIds\["Goods\/" \.\. id\]\s*end\s*return nil/);
  // 현행 디자인은 별도 음영 이미지 대신 종이 프레임 안에 승인 원화를 직접 표시한다.
  assert.match(client,/art\.Name = "OriginalArt"/);
  assert.match(client,/art\.Image = "rbxassetid:\/\/" \.\. tostring\(assetId\)/);
  assert.match(client,/art\.ScaleType = Enum\.ScaleType\.Fit/);
  // [아이콘 가독성] 28px 이하 메뉴는 잉크빛, 큰 아이콘은 밝은 황동색을 써 명암을 유지한다.
  assert.match(client,/art\.ImageColor3 = if px <= 28 then Color3\.fromRGB\(139, 113, 102\) else Color3\.fromRGB\(255, 240, 204\)/);
  assert.match(client,/card\.BackgroundTransparency = 1/);
  // 모델 로딩 전에는 같은 교역품 원화, 원화가 없으면 해당 모델의 Roblox 섬네일만 쓴다.
  assert.match(client,/image\.Name = if originalId then "ApprovedGoodsArt" else "RegisteredModelThumbnail"/);
  assert.match(client,/image\.Image = if originalId then "rbxassetid:\/\/" \.\. tostring\(originalId\)/);
  assert.match(client,/else "rbxthumb:\/\/type=Asset&id=" \.\. tostring\(knownId\) \.\. "&w=150&h=150"/);
  assert.match(client,/local m = tpl:Clone\(\)/);
  assert.match(client,/local world = Instance\.new\("WorldModel"\)/);
  assert.match(client,/if #itemMotion >= 10 then return end/);
  // 실제 Cargo 표본은 작은 화면에서 모서리 투영에 맞춰 확대하며 리스트 회전을 제한한다.
  assert.match(client,/if kind == "Cargo" and px < 90 then/);
  assert.match(client,/cf:VectorToWorldSpace\(Vector3\.new\(half\.X \* x, half\.Y \* y, half\.Z \* z\)\)/);
  assert.match(client,/reach = fitted \* 1\.06/);
  assert.match(client,/if px >= 144 then\s+addItemMotion/,'realtime spin only on enlarged 3D showcase');
  assert.doesNotMatch(client.slice(client.indexOf('local function modelIcon('),client.indexOf('-- 줄(row) 왼쪽에 아이콘')),/Instance\.new\("Part"\)|Instance\.new\("MeshPart"\)/);
});


test('Mare trade goods practice validates existing originals, rights and blocked goods before autonomous registration',()=>{
  const root='roblox-games/mare-essentia';
  const wanted=JSON.parse(fs.readFileSync(root+'/assets-wanted.seed.json','utf8'))
    .find(x=>x.id==='trade-goods-icons-missing');
  const registry=JSON.parse(fs.readFileSync(root+'/assets-registered.json','utf8')).assets;
  const approved=JSON.parse(fs.readFileSync(root+'/assets/APPROVED_IMAGES.json','utf8')).approved;
  const script=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  assert.equal(wanted.goods.length,16);
  assert.equal(new Set(wanted.goods).size,16);
  assert.deepEqual(wanted.blockedGoods,['beer','sake']);
  for(const name of wanted.goods){
    const row=registry['Goods/'+name];
    assert.ok(row?.assetId,'missing registered '+name);
    assert.equal(row.usePermissionGranted,true,'permission '+name);
    assert.ok(approved['Goods/'+name],'missing approved SHA '+name);
    assert.equal(row.source,root+'/assets/goods/'+name+'.png');
  }
  for(const name of wanted.blockedGoods)assert.equal(registry['Goods/'+name],undefined);
  assert.match(script,/def trade_goods_practice\(\):/);
  assert.match(script,/sourceFingerprintRecorded/);
  assert.match(script,/nativeStudioDisplayVerified": False/);
  assert.match(script,/TRADE_GOODS_PRACTICE_REJECTED/);
  assert.match(workflow,/Practice and verify approved trade goods using existing asset ledger/);
  assert.match(workflow,/python3 tools\/devloop\/assets_wanted\.py roblox-games\/mare-essentia --verify-goods/);
  assert.match(workflow,/Refresh asset practice ledger after Roblox registration/);
  assert.match(workflow,/roblox-games\/mare-essentia\/assets-wanted\.json.*roblox-games\/mare-essentia\/assets\/cardart\/\*\.png[^;\n]*; do/);
  assert.match(workflow,/roblox-games\/mare-essentia\/assets\/relics\/weapon-(?:mace|crossbow)\.glb/);
  assert.match(workflow,/SKIP_UNVERIFIED_WEAPON_MODEL/);
  assert.match(uploader,/MARE_CC0_ORIGINAL_EVIDENCE_MISMATCH/);
  assert.match(uploader,/MARE_CC0_WRONG_MODEL_GEOMETRY/);
  assert.match(uploader,/GOODS_APPROVED_SOURCE_CHANGED_REUPLOAD/);
  assert.match(uploader,/GOODS_IMAGE_CHANGE_NOT_APPROVED/);
  assert.match(uploader,/sourceSha256/);
  assert.doesNotMatch(workflow,/publish_after_register: \s*true/);
});


// [정기 자산 등록 → 기존 게시] 원본 장부 갱신만으로 게시하거나 실제 배치 통과를 기록하지 않는다.
test('Mare scheduled verified asset registration dispatches existing publisher only on committed registry change',()=>{
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  const publisher=fs.readFileSync('.github/workflows/owner-mare-essentia-direct-publish.yml','utf8');
  const studio=fs.readFileSync('.github/workflows/studio-autoqa.yml','utf8');
  assert.ok(workflow.includes("id: registered_commit\n        if: ${{ always() && (inputs.studio_reregister != true || steps.asset_registration.outcome == 'success') }}"));
  assert.ok(workflow.includes('[[ "$MARE_ASSET_OUTCOME" == "success" ]] && ! git diff --quiet HEAD -- "$registry" "$ids"'));
  assert.ok(workflow.includes('for f in "$registry" "$ids"; do'));
  assert.ok(workflow.includes('MARE_ASSET_PUBLISH_HANDOFF_NOT_VERIFIED:$f'));
  assert.ok(workflow.includes('echo "registered_change=$changed" >> "$GITHUB_OUTPUT"'));
  assert.ok(workflow.includes("success() && ((inputs.studio_regrant != true && inputs.publish_after_register == true) || ((inputs.studio_regrant != true || inputs.studio_reregister == true) && steps.asset_registration.outcome == 'success' && steps.registered_commit.outputs.registered_change == 'true'))"));
  assert.ok(workflow.includes('gh workflow run owner-mare-essentia-direct-publish.yml --ref main -f universe_id="$MARE_PUBLISH_UNIVERSE"'));
  assert.ok(workflow.includes('MARE_ASSET_PUBLISH_REQUESTED=YES'));
  assert.ok(publisher.includes('MARE_ASSET_ID_OR_UNIVERSE_GRANT_UNVERIFIED:'));
  assert.ok(publisher.includes('MARE_CANONICAL_TARGET_MISMATCH'));
  assert.ok(studio.includes('workflows: ["Owner Mare Essentia Direct Publish"]'));
  assert.doesNotMatch(publisher,/^  workflow_run:/m); // 등록 후 중복 게시 트리거 금지
  assert.match(publisher,/^  workflow_dispatch:/m);
  assert.match(publisher,/^  push:/m);
  // 공용 게시기 변경도 최신 main의 기존 마레 게시 경로를 실행해야 한다.
  const pushPaths=publisher.split(/^  push:/m)[1].split(/^  workflow_dispatch:/m)[0];
  assert.match(pushPaths,/^      - 'tools\/company-roblox-dedicated-experience\.mjs'$/m);
  assert.equal(workflow.split('gh workflow run owner-mare-essentia-direct-publish.yml').length - 1, 1);
  assert.match(publisher,/cancel-in-progress: false/);
  assert.ok(workflow.includes("MARE_MODELS_ONLY: ${{ github.event_name == 'schedule' || inputs.scheduled_recovery == true }}"));
  assert.ok(workflow.includes("inputs.scheduled_recovery == true || github.event_name == 'repository_dispatch' || github.event_name == 'workflow_run'"));
  assert.ok(workflow.includes("inputs.scheduled_recovery != true || (inputs.studio_regrant != true"));
  assert.ok(workflow.includes('if [[ "$MARE_MODELS_ONLY" != "true" ]]; then'));
});

// [교역품 3D] 남은 69종의 실물·권한·자동개선 관문을 검증한다.
test('Mare trade 69-item 3D practice stays source-bound and feeds existing Vibe asset lane',()=>{
  const root='roblox-games/mare-essentia';
  const ports=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/Ports.luau','utf8');
  const section=ports.split('local Goods:')[1]?.split('\nlocal Ports:')[0];
  assert.ok(section,'Mare goods section exists');
  const ids=[...section.matchAll(/^\s*([a-z][a-z0-9_]*)\s*=\s*\{\s*id\s*=\s*"\1"/gm)].map(m=>m[1]);
  assert.equal(ids.length,69);
  const client=fs.readFileSync(root+'/src/StarterPlayer/Game.client.luau','utf8');
  const seed=JSON.parse(fs.readFileSync(root+'/assets-wanted.seed.json','utf8'));
  assert.ok(seed.some(x=>x.id==='trade-goods-3d-models'));
  const scene=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/PortScene.luau','utf8');
  const assetIds=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/AssetIds.luau','utf8');
  assert.match(client,/local RESTRICTED_CARGO_ICON = \{/);
  assert.match(client,/function H\.tradeGoodVisual\(id\)/);
  assert.match(client,/if not RESTRICTED_CARGO_ICON\[id\]/);
  assert.match(scene,/setmetatable\(GOOD_MESH, \{ __index = function\(_, good\)/);
  assert.match(scene,/AssetIds\["Cargo\/" \.\. good\]/);
  assert.match(scene,/local mesh = GOOD_MESH\[good\]/);
  assert.match(scene,/importedModel\(siteParent, mesh\[1\], mesh\[2\]/);
  const registered=JSON.parse(fs.readFileSync(root+'/assets-registered.json','utf8')).assets;
  const approved=JSON.parse(fs.readFileSync(root+'/assets/APPROVED_IMAGES.json','utf8')).approved;
  const match=scene.match(/local GOOD_MESH = \{([\s\S]*?)\n\}/);
  assert.ok(match);
  const pairs=[...match[1].matchAll(/\b([a-z][a-z0-9_]*)\s*=\s*\{\s*"Cargo",\s*"([a-z][a-z0-9_-]*)"/g)];
  const mapping=new Map(pairs.map(([,good,cargo])=>[good,cargo]));
  assert.equal(mapping.size,pairs.length);
  assert.equal(mapping.get('maize'),'corn');
  assert.equal(mapping.get('copper'),'copper-bar');
  assert.equal(mapping.get('silver'),'silver-bar');
  assert.equal(mapping.get('gems'),'gems-sack');
  const bound=new Map([...assetIds.matchAll(/\["Cargo\/([a-z][a-z0-9_-]*)"\]\s*=\s*([1-9][0-9]*)/g)].map(([,name,id])=>[name,id]));
  for(const good of ids.filter(id=>!['beer','sake','wine','rum','tobacco','opium'].includes(id))){
    const cargo=mapping.get(good)??(bound.has(good)?good:null);
    assert.ok(cargo,good);
    const model=registered['Cargo/'+cargo];
    assert.equal(model?.assetType,'Model',cargo);
    assert.ok(['CC0-1.0','PROJECT_ORIGINAL_ART'].includes(model?.license),cargo);
    assert.equal(model?.usePermissionGranted,true,cargo);
    assert.equal(bound.get(cargo),String(model.assetId),cargo);
    assert.ok(approved['Goods/'+good],good);
  }
  const script=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  assert.match(script,/TRADE_GOODS_SOURCE_SECTION_UNVERIFIED/);
  assert.match(script,/EXACT_GOOD_ROLE_REGISTERED_CC0_OR_PROJECT_ORIGINAL_GLB_SOURCE_HASH_UNIVERSE_RIGHTS/);
  assert.match(script,/asset\.get\("license"\) in \("CC0-1\.0", "PROJECT_ORIGINAL_ART"\)/);
  assert.match(script,/asset\.get\("sourceSha256"\) == source_hash/);
  assert.match(script,/nativeRuntimeVerified": False, "visualQualityPass": False/);
  assert.match(script,/"tradeGoods3DPractice"/);
  assert.match(script,/BRIEF_BUILDING_ROLE_CANDIDATE_ONLY/);
  assert.match(script,/BRIEF_SCENE_COMPONENT_CANDIDATE_ONLY/);
  assert.match(script,/component_targets\[role\]\.append\(asset\)/);
  assert.match(script,/if asset in scene_catalog:/);
  assert.match(script,/if entry\.get\("regionalAdaptationRequired"\) is True:/);
  assert.match(script,/regionalAdaptationRequired/);
  assert.match(script,/report\["lastPreviewRun"\] = last/);
  assert.match(script,/animal_audit\["lastPreviewRun"\] = \{/);
  assert.match(fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8'),/lastPreviewRun\.visualObservationCount=observed/);
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  assert.match(workflow,/schedule:\s*\n\s*- cron: '2,7,12,17,22,27,32,37,42,47,52,57 \* \* \* \*'/);
  const animalPractice=script.split('def animal_source_practice():')[1].split('\ndef ')[0];
  const animalPreview=script.split('def render_animal_review_candidates(')[1].split('\ndef ')[0];
  assert.match(animalPractice,/time\.time\(\) \/\/ 300/);
  assert.match(animalPreview,/time\.time\(\) \/\/ 300/);
  assert.match(workflow,/id: animal_practice\s*\n\s*if: \$\{\{ env\.MARE_MODELS_ONLY == 'true' \}\}/);
  assert.match(workflow,/run: node tools\/mare-essentia-upload-assets\.mjs --animal-source-preflight/);
  const sourceSearch=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8').split("if (process.argv.includes('--animal-source-preflight'))")[1].split('const key = process.env.ROBLOX_OPEN_CLOUD_API_KEY')[0];
  assert.match(sourceSearch,/RATE_LIMIT/);
  assert.match(sourceSearch,/AUTH_OR_PERMISSION/);
  assert.match(sourceSearch,/MARE_ANIMAL_SOURCE_SEARCH_BATCH_DEFERRED/);
  assert.match(sourceSearch,/if \(limited \|\| denied\) \{[\s\S]*?break;/);
  assert.doesNotMatch(sourceSearch,/console\.log\([^\n]*diagnostic/);
  assert.match(sourceSearch,/pending\.length\|\|reviewedSceneModels\.length\|\|sceneIntakePending\.size/);
  assert.match(sourceSearch,/entry\.status !== 'accepted'/);
  assert.match(sourceSearch,/row\.sourceSha256 !== digest[\s\S]*?row\.usePermissionGranted === true/);
  assert.match(sourceSearch,/proof\.reviewedSha256 !== digest[\s\S]*?proof\.historicalFitVerified !== true/);
  assert.match(sourceSearch,/crypto\.createHash\('sha256'\)\.update\(bytes\)\.digest\('hex'\) !== digest/);
  assert.match(sourceSearch,/sceneIntakePending\.add\(id\)/);
  assert.ok(workflow.indexOf('id: animal_practice') < workflow.indexOf('id: card_recovery'),'scheduled animal preflight precedes card recovery mode selection');
  assert.match(workflow,/old\.get\('sourceSha256'\)!=review\.get\('replacesSha256'\)/);
  assert.match(workflow,/hashlib\.sha256\(raw\)\.hexdigest\(\)!=digest/);
  assert.match(workflow,/out\.write\('MARE_MODELS_ONLY=false\\n'\)/);
  assert.match(workflow,/env\.MARE_MODELS_ONLY != 'true' \|\| steps\.animal_practice\.outputs\.pending == 'true'/);
  assert.match(workflow,/TRADE_GOODS_3D_SOURCE_PROVENANCE_MISSING/);
  assert.match(workflow,/j=report\['tradeGoodsPractice'\]/);
  assert.match(workflow,/three=report\['tradeGoods3DPractice'\]/);
  assert.doesNotMatch(workflow,/three=j\['tradeGoods3DPractice'\]/);
  const planner=fs.readFileSync('tools/vibe2-asset-production-plan.mjs','utf8');
  assert.match(planner,/gameId==='mare-essentia'/);
  assert.match(planner,/tradeGoodsSourceRequirements\.filter/);
  assert.match(planner,/assetProductionLane:'ASSET_DEVELOPMENT'/);
  assert.match(planner,/autoReplaceWithoutRuntimeReview:false/);
});

test('Mare trade keeps four tinted barrels and removes retired goods',()=>{
  const root='roblox-games/mare-essentia';
  const client=fs.readFileSync(root+'/src/StarterPlayer/Game.client.luau','utf8');
  const assets=JSON.parse(fs.readFileSync(root+'/assets-registered.json','utf8')).assets;
  const match=client.match(/local RESTRICTED_CARGO_ICON = \{([\s\S]*?)\n\}/);
  assert.ok(match,'restricted cargo map must be in existing GOOD_ICON flow');
  const entries=[...match[1].matchAll(/\b(beer|sake|wine|rum) = \{ "Cargo", "barrel", Color3\.fromRGB\((\d+), (\d+), (\d+)\) \}/g)];
  assert.deepEqual(entries.map(e=>e[1]).sort(),['beer','rum','sake','wine']);
  const colors=entries.map(e=>e.slice(2).join(','));
  assert.equal(new Set(colors).size,4,'one barrel mesh must have four distinct color tints');
  for(const name of ['barrel']){
    const asset=assets['Cargo/'+name];
    assert.equal(asset?.assetType,'Model',name);
    assert.equal(asset?.license,'CC0-1.0',name);
    assert.equal(asset?.usePermissionGranted,true,name);
    assert.ok(asset.assetId,name);
  }
  assert.match(client,/return if AssetIds\[neutral\[1\] \.\. "\/" \.\. neutral\[2\]\] then neutral else \{ "Menu", "trade" \}/);
  assert.match(client,/function H\.tradeGoodArtId\(id\)\s*if not RESTRICTED_CARGO_ICON\[id\] then\s*return AssetIds\["Goods\/" \.\. id\]\s*end\s*return nil/);
  assert.match(client,/RESTRICTED_CARGO_ICON\[id\] = RESTRICTED_CARGO_ICON\[base\]/);
  assert.match(client,/if neutral then RESTRICTED_CARGO_ICON\[id\] = neutral end/);
  assert.doesNotMatch(client,/SAFE_INGREDIENT_ICON/);
  assert.doesNotMatch(client,/\btobacco\b/);
  for(const file of ['Ports','Quests','KnowledgeCards','Sites','WorldEvents','HistoryEvents','People','PeopleTalk','Fields']){
    const src=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/'+file+'.luau','utf8');
    assert.doesNotMatch(src,/tobacco|담배|담뱃/i,file);
  }
  const state=fs.readFileSync(root+'/src/ServerScriptService/Services/State.luau','utf8');
  assert.match(state,/goodId == "tobacco"/);
  const sites=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/Sites.luau','utf8');
  assert.doesNotMatch(sites,/am_peace_pipe/);
  assert.match(state,/s\.coins = math\.min\(1e9, s\.coins \+/);
  assert.match(state,/q_tobacco_amsterdam = "q_logwood_amsterdam"/);
  assert.match(state,/q_tobacco_oslo = "q_logwood_oslo"/);
  assert.match(state,/q_tobacco_amsterdam2 = "q_logwood_amsterdam2"/);
  const quests=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/Quests.luau','utf8');
  for(const id of ['q_logwood_amsterdam','q_logwood_oslo','q_logwood_amsterdam2'])
    assert.match(quests,new RegExp('id = "'+id+'".*goodId = "logwood"'));
  assert.doesNotMatch(quests,/goodId = "tobacco"/);
  // 제한 품목의 차단된 전용 이미지·새 모델을 재등록하지 않는다.
  for(const id of ['beer','sake','rum','wine']){
    assert.equal(assets['Goods/'+id],undefined);
    assert.equal(assets['Cargo/'+id],undefined);
  }
});

// [공식 Studio 회귀] 양·닭 수입 FBX는 허용 자산을 유지한 채 원본 배율·실제 3D 크기를 검증한다.
// [문화권별 3D 주택 검증] 라이선스·체험 권한·입면·재질을 기존 마을 빌더와 함께 확인한다.
test('Mare cultural house facades use approved CC0 doors and preserve glass and metal',()=>{
  const root='roblox-games/mare-essentia';
  const culture=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/PortCultures.luau','utf8');
  const scene=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/PortScene.luau','utf8');
  const ids=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/AssetIds.luau','utf8');
  const registry=JSON.parse(fs.readFileSync(root+'/assets-registered.json','utf8')).assets;
  const arch=culture.split('local HOUSE_ARCH = {')[1]?.split('\n}\nfor culture, architecture in HOUSE_ARCH')[0];
  assert.ok(arch,'regional house architecture table must exist');
  const doors=[...arch.matchAll(/\bentry = "([^"]+)"/g)].map(x=>x[1]);
  assert.equal(doors.length,20,'all non-East Asian regional houses need authentic doorway variants');
  for(const asset of new Set([...doors,...[...arch.matchAll(/\b(?:roof|trim) = "([^"]+)"/g)].map(x=>x[1])])){
    const key='Town/'+asset;
    assert.equal(registry[key]?.license,'CC0-1.0',key);
    assert.equal(registry[key]?.usePermissionGranted,true,key);
    assert.ok(ids.includes('["'+key+'"]'),key+' registered');
  }
  for(const name of ['north','nordic','hanse','iberia','italy','france','britain','ottoman','swahili','malabar','seasia','wafrica']){
    const row=arch.split('\n').find(line=>line.trimStart().startsWith(name+' = {'));
    assert.ok(row?.includes('entry = "'),name+' must use a region-appropriate door');
  }
  assert.match(arch,/japan = \{[^\n]*eastAsiaEntry = true/);
  assert.match(arch,/china = \{[^\n]*eastAsiaEntry = true/);
  assert.match(scene,/architecture\.entry and not vacant and seed % 3 == 1/);
  assert.match(scene,/HarborDoorDetail/);
  assert.match(scene,/p\.Material ~= Enum\.Material\.Glass/);
  assert.match(scene,/p\.Material ~= Enum\.Material\.Metal/);
  assert.match(scene,/p\.Material ~= Enum\.Material\.Neon/);
});

test('Mare harbor animals preserve imported mesh scale and verify final bounds',()=>{
  const scene=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortScene.luau','utf8');
  assert.match(scene,/local isAnimal = kind == "Animals"/);
  assert.match(scene,/elseif isAnimal then math\.max\(ext\.X, ext\.Y, ext\.Z\)/);
  // 원경 예외는 비충돌 Terrain/Castle에 한정하며 일반 모델의 배율 제한을 보존한다.
  assert.match(scene,/local distantBackdrop = not solid and desiredSize >= 80 and \(kind == "Terrain" or kind == "Castle"\)/);
  assert.match(scene,/if not isAnimal and not distantBackdrop and \(ratio < 0\.01 or ratio > 100\) then\s*error\(/);
  assert.match(scene,/local scale = if isAnimal or distantBackdrop then m:GetScale\(\) \* ratio else ratio/);
  assert.match(scene,/if scale ~= scale or scale <= 0 or scale == math\.huge then error\(/);
  assert.match(scene,/if isAnimal or distantBackdrop then\s*local _, actualSize = m:GetBoundingBox\(\)\s*local actualAxis = if isAnimal then math\.max\(actualSize\.X, actualSize\.Y, actualSize\.Z\)/);
  assert.match(scene,/math\.abs\(actualAxis - desiredSize\) > desiredSize \* 0\.2/);
  assert.match(scene,/local asset = if species == "dog" then "dog-pug" else species/);
  // 최신 가축 원본 교체와 개체별 크기 차이를 유지하되 미등록 원본은 표시하지 않는다.
  assert.match(scene,/if species == "donkey" and AssetIds\["Animals\/donkey-rig"\] then asset = "donkey-rig" end/);
  assert.match(scene,/if AssetIds\["Animals\/" \.\. species \.\. "_v2"\] then asset = species \.\. "_v2" end/);
  assert.match(scene,/local bodyScale = if young then 0\.72 \+ hashA \* 0\.1 else 0\.92 \+ hashA \* 0\.2/);
  assert.match(scene,/local m = if k and AssetIds\["Animals\/" \.\. asset\]\s*then importedModel\(folder, "Animals", asset, pos, k\[1\] \* bodyScale, false, coat\) else nil\s*if not m then return end/);
});

test('Mare animals and harbor life models retain exact CC0 source hashes without a fake native quality pass',()=>{
  const root='roblox-games/mare-essentia';
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  assert.ok(uploader.includes("['animals', 'Animals']"));
  const wanted=JSON.parse(fs.readFileSync(root+'/assets-wanted.seed.json','utf8'));
  const animals=wanted.find(row=>row.id==='mare-farm-animals');
  const props=wanted.find(row=>row.id==='mare-harbor-life-props');
  assert.equal(animals?.autoBindWithoutRuntimeProof,false);
  assert.equal(props?.autoBindWithoutRuntimeProof,false);
  assert.equal(animals?.sourceReady.length,10);
  assert.equal(animals?.missing.length,4);
  assert.ok(props.missing.includes('fishing-net'));
  assert.ok(!props.missing.includes('anchor'));
  assert.ok(animals.missing.includes('camel'));
  assert.ok(animals.regionalUseGuidance.elephant.some(x=>x.includes('말라바르')));
  assert.equal(animals.visualQualityStatus,'SOURCE_ONLY_HOLD_UNTIL_NATIVE_GAMEPLAY_VISUAL_QA');
  const ledger=fs.readFileSync(root+'/assets/SOURCES.md','utf8');
  const expected={"animals/cow.fbx":"0202789cad8c1debb8ae5b4a47d1a5d2e5f93a0875878bc0b05a80e42ae37e8d","animals/horse.fbx":"6db270ddc7591e9a013f96eab445031381fa6d5d68d2feba567f964e0fe68d90","animals/sheep.fbx":"4a3fc559cc9f37e3e3f216af1dab30cb411ec9b268eb98676f1d5c18a430d33e","animals/pig.fbx":"bdf5e149a974ffc2431546f30ea568d7c41f916d7bd87187f1532c45778a9a23","animals/llama.fbx":"3ff44fd03d5793701b228cf88f00e776f89afefdb3de0b226fee807908ae79c9","animals/dog-pug.fbx":"c05e127a5b10edd059478113f542f691717635b47d7a57317d07e7310a764ff0","animals/chicken.fbx":"e5d51fa328f466fc74290c3fa51d769c9b254d771a4b066dd7947bae899a7794","town/watermill.glb":"38dac94afcf84ea072603f558d96a843d45eea2f64321ad8f31c6a5cbff1b498","town/wheel.glb":"9dcffeb5b591f949b8488775592c224a8ba7988d94b0ba205fe5486730c28b30","town/workbench-anvil.glb":"b92fb534e0f6db92565529a8cc15753fb0ddbf35c3f5bcc718aaabb7d31e4a07","town/cart-high.glb":"c9d656399c42e6fb47f406ae31eb637ad0c1bfea45300209f4e2f2c405e94eb6","town/workbench-grind.glb":"6da609c418bba7ee8f8402d8f6783fa1d45c3c6391202c31cd4d25a710d37a20","animals/cat.glb":"1e73aaf7d497dd7d2946badf92d189d2333f163e66dced91feb446bc9bdee850","animals/elephant.glb":"0831346fb8ddb8e99e42e3f92fb48858551049dc7ea49e641d90fdfc65e057be","naval/anchor.glb":"f629c05a217c380daf5b04d00e21ac398829eb746f908db4ecefd760c3892dc7"};
  for(const [relative,sha] of Object.entries(expected)){
    const bytes=fs.readFileSync(root+'/assets/'+relative);
    assert.equal(createHash('sha256').update(bytes).digest('hex'),sha,relative);
    assert.ok(ledger.includes(sha),relative+' provenance');
    if(relative.endsWith('.fbx'))assert.equal(bytes.subarray(0,18).toString(),'Kaydara FBX Binary',relative);
    else assert.equal(bytes.subarray(0,4).toString(),'glTF',relative);
  }
});



// [동물 원본 자동 충원] 기존 Python 함수 자체를 실행한다. 게임·등록번호·시각 PASS는 부여하지 않는다.
test('Mare animal archive candidates verify bounded original bytes without automatic visual approval',()=>{
  const script=String.raw`
import ast,io,os,re,struct,hashlib,json,zipfile,tarfile
from pathlib import Path
source=Path('tools/devloop/assets_wanted.py').read_text(encoding='utf-8')
tree=ast.parse(source)
fn=next(node for node in tree.body if isinstance(node,ast.FunctionDef) and node.name=='inspect_animal_archive')
exec(compile(ast.Module(body=[fn],type_ignores=[]),'assets_wanted.py','exec'))
def zip_data(entries):
    stream=io.BytesIO()
    with zipfile.ZipFile(stream,'w',compression=zipfile.ZIP_DEFLATED) as archive:
        for name,body in entries:
            archive.writestr(name,body)
    return stream.getvalue()
def tar_data(entries):
    stream=io.BytesIO()
    with tarfile.open(fileobj=stream,mode='w:gz') as archive:
        for name,body in entries:
            item=tarfile.TarInfo(name)
            item.size=len(body)
            archive.addfile(item,io.BytesIO(body))
    return stream.getvalue()
def rejected(fn):
    try:
        fn()
    except ValueError:
        return
    raise AssertionError('expected rejection')
body=b'{"asset":{"version":"2.0"}} '
glb=b'glTF'+struct.pack('<III',2,20+len(body),len(body))+b'JSON'+body
assert inspect_animal_archive(zip_data([('models/Goat.glb',glb),('cow.glb',glb)]),'goat.zip','goat')==[{'member':'models/Goat.glb','format':'GLB','bytes':len(glb),'sha256':hashlib.sha256(glb).hexdigest()}]
assert inspect_animal_archive(zip_data([('cow.glb',glb)]),'goat.zip','goat')==[]
rejected(lambda:inspect_animal_archive(zip_data([('../goat.glb',glb)]),'goat.zip','goat'))
rejected(lambda:inspect_animal_archive(zip_data([('goat.glb',b'bad')]),'goat.zip','goat'))
rejected(lambda:inspect_animal_archive(zip_data([('goat.glb',b'0'*5000001)]),'goat.zip','goat'))
assert len(inspect_animal_archive(tar_data([('goat.glb',glb),('cow.glb',glb)]),'goat.tar.gz','goat'))==1
rejected(lambda:inspect_animal_archive(tar_data([('../goat.glb',glb)]),'goat.tar.gz','goat'))
print('MARE_ANIMAL_ARCHIVE_FIXTURES=7')
`;
  const output=execFileSync('python3',['-c',script],{encoding:'utf8',timeout:15000});
  assert.match(output,/MARE_ANIMAL_ARCHIVE_FIXTURES=7/);
  const source=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  assert.match(source,/"registrationApproved": False/);
  assert.match(source,/"visualQualityApproved": False/);
  assert.match(source,/"actualRobloxRuntimeVerified": False/);
});


test('Mare source preview uses bounded exact original member and never grants approval',()=>{
  const script=String.raw`
import ast,io,os,re,struct,hashlib,json,zipfile,tarfile,tempfile
from pathlib import Path
source=Path('tools/devloop/assets_wanted.py').read_text(encoding='utf8')
tree=ast.parse(source)
names={'inspect_animal_archive','materialize_animal_review_member'}
exec(compile(ast.Module(body=[x for x in tree.body if isinstance(x,ast.FunctionDef) and x.name in names],type_ignores=[]),'assets_wanted.py','exec'))
body=b'BLENDER-v404'+b'original'
png=b'\x89PNG\r\n\x1a\n'+b'texture'
stream=io.BytesIO()
with zipfile.ZipFile(stream,'w') as z:
    z.writestr('models/goat.blend',body)
    z.writestr('models/goat.png',png)
    z.writestr('models/alternate.png',png)
    z.writestr('other/ignored.png',png)
    z.writestr('models/texture.jpg',b'\xff\xd8\xff'+b'jpeg'+b'\xff\xd9')
data=stream.getvalue()
member=inspect_animal_archive(data,'goat.zip','goat')[0]
with tempfile.TemporaryDirectory() as dest:
    path=materialize_animal_review_member(data,'goat.zip','goat',member,dest)
    assert Path(path).read_bytes()==body
    assert Path(dest,'goat.png').read_bytes()==png
    assert Path(dest,'alternate.png').read_bytes()==png
    assert Path(dest,'texture.jpg').read_bytes().startswith(b'\xff\xd8\xff')
    assert not Path(dest,'ignored.png').exists()
    try:
        materialize_animal_review_member(data,'goat.zip','goat',{**member,'sha256':'0'*64},dest)
    except ValueError:
        pass
    else:
        raise AssertionError('wrong member digest accepted')
print('MARE_SOURCE_PREVIEW_FIXTURES=3')
`;
  assert.match(execFileSync('python3',['-c',script],{encoding:'utf8',timeout:15000}),/MARE_SOURCE_PREVIEW_FIXTURES=3/);
  const source=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  const mesh=fs.readFileSync('tools/vibe_mesh_audit.py','utf8');
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  assert.match(source,/--disable-autoexec/);
  assert.match(source,/timeout=min\(600, max\(1, int\(render_deadline - time\.monotonic\(\)\)\)\),\s+check=False, stdout=diagnostic, stderr=subprocess\.STDOUT\)/);
  assert.match(source,/RENDERED_AWAITING_VISUAL_REVIEW/);
  assert.match(mesh,/use_scripts=False/);
  const textureGuardFixture=String.raw`
from pathlib import Path
from types import SimpleNamespace
import tempfile, textwrap, re
mesh=Path('tools/vibe_mesh_audit.py').read_text(encoding='utf8')
guard=textwrap.dedent(mesh.split('    ignored_reference_images = 0\n',1)[1].split('    scene = bpy.data.scenes.new(',1)[0])
guard='ignored_reference_images = 0\n'+guard
class Screen: pass
class Object:
    def __init__(self, kind, data): self.type,self.data=kind,data
class Material: pass
class Image:
    def __init__(self, path, packed=False):
        self.source,self.packed_file,self.filepath='FILE',packed,str(path)
        self.has_data=False
        self.size=(0,0)
    def reload(self):
        self.has_data=Path(self.filepath).is_file()
        self.size=(4,4) if self.has_data else (0,0)
class Images(list):
    def remove(self, image, do_unlink=False):
        assert do_unlink
        super().remove(image)
with tempfile.TemporaryDirectory() as folder:
    source=Path(folder)/'animal.blend'
    local=Path(folder)/'valid.png'
    local.write_bytes(b'\x89PNG\r\n\x1a\n'+b'texture')
    (Path(folder)/'bad.png').write_bytes(b'invalid')
    for owner_kind, allowed in [('none',True),('screen',True),('empty',True),('material',False),('mesh',False),('mixed',False),('local',True),('packed',True),('legacy',True),('invalid',False)]:
        original=local if owner_kind=='local' else r'C:\old\valid.png' if owner_kind=='legacy' else r'C:\old\bad.png' if owner_kind=='invalid' else Path(folder)/'missing.png'
        im=Image(original,owner_kind=='packed')
        owners={'none':set(),'screen':{Screen()},'empty':{Object('EMPTY',im)},'material':{Material()},'mesh':{Object('MESH',im)},'mixed':{Screen(),Material()},'local':{Material()},'packed':{Material()},'legacy':{Material()},'invalid':{Material()}}[owner_kind]
        images=Images([im])
        bpy=SimpleNamespace(data=SimpleNamespace(images=images,user_map=lambda:{im:owners}),path=SimpleNamespace(abspath=lambda p:p),types=SimpleNamespace(Screen=Screen,Object=Object))
        scope=dict(Path=Path,source=source,bpy=bpy,re=re)
        try:
            exec(guard,scope)
        except ValueError as error:
            assert not allowed and str(error)=='SOURCE_PREVIEW_EXTERNAL_OR_MISSING_TEXTURE',owner_kind
            assert images==[im]
        else:
            assert allowed,owner_kind
            preserved=owner_kind in ('local','packed','legacy')
            assert (images==[im])==preserved,owner_kind
            assert scope['ignored_reference_images']==(0 if preserved else 1),owner_kind
            assert scope['restored_texture_references']==(1 if owner_kind=='legacy' else 0),owner_kind
            if owner_kind=='legacy': assert im.filepath==str(local)
print('MARE_REFERENCE_TEXTURE_FIXTURES=10')
`;
  assert.match(execFileSync('python3',['-c',textureGuardFixture],{encoding:'utf8',timeout:15000}),/MARE_REFERENCE_TEXTURE_FIXTURES=10/);

  assert.match(mesh,/'visualQualityApproved': False, 'registrationApproved': False/);
  assert.match(workflow,/--animal-preview-dir=/);
  assert.match(workflow,/retention-days: 3/);
  assert.match(workflow,/--animal-source-visual-review=/);
  assert.match(source,/failureReason/);
  assert.match(source,/MARE_ANIMAL_RENDER_DIAGNOSTIC/);
  assert.match(source,/failureDiagnostic/);
  assert.match(source,/SOURCE_PREVIEW_GPU_CONTEXT/);
  assert.match(source,/SOURCE_PREVIEW_PYTHON_EXCEPTION/);
  assert.match(mesh,/MARE_SOURCE_PREVIEW_STAGE IMPORT/);
  assert.match(mesh,/MARE_SOURCE_PREVIEW_STAGE SCENE/);
  assert.match(mesh,/MARE_SOURCE_PREVIEW_STAGE RENDER_/);
  assert.ok(workflow.includes("blender --version"));
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  assert.match(uploader,/SOURCE_VISUAL_FRAME_HASH/);
  assert.match(uploader,/VIBE2_GEMINI_FREE_TIER_VERIFIED==='YES'/);
  assert.match(uploader,/buildProviders\(/);
  assert.match(uploader,/askChain\(/);
  assert.match(uploader,/FREE_VISION_BILLING_BLOCKED/);
  assert.match(source,/SOURCE_PREVIEW_EXTERNAL_OR_MISSING_TEXTURE/);
  assert.match(source,/VERIFIED_GLB_PRIORITY_ORIGINAL_TEXTURE_UNRESOLVED/);
  assert.match(source,/MARE_ANIMAL_TEXTURE_ALTERNATE_PRIORITY/);
  assert.match(source,/"deferredTextureOriginals":/);
  assert.match(source,/MARE_ANIMAL_TEXTURE_ORIGINAL_DEFERRED/);
  const alternateRetryFixture=String.raw`
from pathlib import Path
import textwrap
source=Path('tools/devloop/assets_wanted.py').read_text(encoding='utf8')
block=textwrap.dedent(source.split('    deferred = []\n',1)[1].split('    fresh = ',1)[0])
def check(observation, expected_first, alternatives=True):
    old={'name':'hippo','targets':['zoo_hippo'],'priorRenderRetry':True,'priorRenderFailureReason':'SOURCE_PREVIEW_EXTERNAL_OR_MISSING_TEXTURE'}
    other={'name':'goat','priorRenderRetry':True}
    alt={'name':'hippo','targets':['zoo_hippo'],'directModel':True,'license':'CC0-1.0','geometry':{'triangles':382},'modelMembers':[{'sha256':'exact'}],'sourceVisualObservation':observation}
    retry=[other,old]
    scope={'ordered':[other,old,alt] if alternatives else [other,old],'retry':retry,'deferred':[]}
    exec(block,scope)
    assert retry[0]['name']==expected_first
    if alternatives:
        assert old in scope['deferred'] and old not in retry
        assert old['sourcePreview']['state']=='DEFERRED_TEXTURE_ALTERNATE'
        assert old['priorRenderRetry'] is True
        assert old['sourcePreview']['failureReason']=='SOURCE_PREVIEW_EXTERNAL_OR_MISSING_TEXTURE'
        assert old['sourcePreview']['registrationApproved'] is False
        assert old['sourcePreview']['visualQualityApproved'] is False
    else:
        assert old in retry and not scope['deferred']
check({},'hippo')
valid={'state':'SOURCE_VISUAL_OBSERVED_ONLY','sourceMemberSha256':'exact','contentSafe':True,'speciesMatch':True,'uncertain':False}
check(valid,'goat')
check(dict(valid,sourceMemberSha256='stale'),'hippo')
check({},'goat',False)
print('MARE_ALTERNATE_RETRY_FIXTURES=4')
`;
  assert.match(execFileSync('python3',['-c',alternateRetryFixture],{encoding:'utf8',timeout:15000}),/MARE_ALTERNATE_RETRY_FIXTURES=4/);
  assert.match(source,/"directModel": True/);
  assert.match(source,/SOURCE_PREVIEW_DIRECT_EVIDENCE/);
  assert.match(source,/restore_pinned_animal_glb\(proof, source\)/);
  assert.match(source,/HELD_SOURCE_RESTORE_HASH/);
  assert.match(workflow,/MARE_ANIMAL_RESTORED_PROOF_INVALID/);
  assert.match(workflow,/MARE_ANIMAL_PUBLISHER_PROOF_INVALID/);
  assert.ok(source.includes('report["downloadAttempts"] = restore_attempts'));
  assert.ok(source.includes('if report["downloadAttempts"] >= 3:'));
  assert.ok(source.includes('report["downloadAttempts"] += 1'));
  assert.ok(workflow.includes('len(restored)+len(acquired)<=attempts<=3'));
  assert.match(source,/PUBLISHER_FREE_CATALOG_HELD_ONLY/);
  assert.match(workflow,/inbox-hold\/Animals/);
  assert.match(workflow,/GEMINI_API_KEY:.*VIBE2_GEMINI_FREE_TIER_VERIFIED == 'YES'/);
  assert.match(uploader,/LOCAL_VISION_NOT_CONFIGURED/);
  assert.match(uploader,/SOURCE_VISUAL_OBSERVED_ONLY/);
  assert.match(uploader,/PARTIAL_SOURCE_OBSERVATION_RETRY_REQUIRED/);
  assert.match(uploader,/FREE_QUOTA_LIMIT/);
  assert.match(source,/SOURCE_GEOMETRY_REPAIR_REQUIRED/);
  assert.match(source,/\(quality, 1\), \(retry, 1\), \(preferred, 1\), \(fresh, 3\)/);
  assert.match(uploader,/FREE_VISION_QUOTA_RETRY_REQUIRED/);
  assert.match(uploader,/if\(!useLocal\)quotaBlocked=statuses\.includes\(429\)/);
  const priorityFixture=String.raw`
import pathlib
from textwrap import dedent
s=pathlib.Path('tools/devloop/assets_wanted.py').read_text(encoding='utf8')
start=s.index('    quality.sort(key=lambda row:')
end=s.index('    selected = []',start)
code=compile(dedent(s[start:end]),'quality-priority','exec')
base={'name':'unfinished','modelMembers':[{'sha256':'same'}]}
ready={'name':'ready','modelMembers':[{'sha256':'same'}],
       'lastQualityCandidate':{'state':'QUALITY_CANDIDATE_RENDERED_AWAITING_COMPARISON','sourceMemberSha256':'same','sha256':'derived'},
       'lastQualityComparison':{'state':'QUALITY_COMPARISON_RETRY_REQUIRED','sourceMemberSha256':'same','candidateSha256':'derived'}}
stale=dict(ready,name='stale',lastQualityComparison=dict(ready['lastQualityComparison'],candidateSha256='other'))
quality=[base,stale,ready]
exec(code,{'quality':quality})
assert [row['name'] for row in quality]==['ready','unfinished','stale']
print('MARE_QUALITY_RETRY_PRIORITY=PASS')
`;
  assert.match(execFileSync('python3',['-c',priorityFixture],{encoding:'utf8',timeout:15000}),/MARE_QUALITY_RETRY_PRIORITY=PASS/);
  const portQuotaRecoveryFixture=String.raw`
import os, pathlib
from textwrap import dedent
s=pathlib.Path('tools/devloop/assets_wanted.py').read_text(encoding='utf8')
start=s.index('    selected = []',s.index('    quality.sort(key=lambda row:'))
end=s.index('    quality_selected =',start)
code=compile(dedent(s[start:end]),'local-port-quota-recovery','exec')
def port(name,**kw):
    return dict(name=name,sceneKind='Town',derivedPortModel=True,
                sourceProvenanceVerified=True,regionalAdaptationRequired=False,**kw)
first=port('first')
old=port('old',lastSourcePreview={'runId':'12'})
fresh_port=port('fresh')
blocked=port('blocked',sourceVisualObservation={'state':'VISUAL_CONTENT_BLOCKED'})
approved=port('approved',sourceVisualContentReview={'registrationApproved':True})
animal={'name':'animal'}
other={'name':'other-animal'}
def select(quota,model,items=None):
    if items is None: items=[first,old,fresh_port,blocked,approved,animal,other]
    env={'MARE_DERIVED_PORT_VISION_MODEL':model}
    scope=dict(ordered=items,quality=[animal] if animal in items else [],
        retry=[old] if old in items else [],preferred=[other] if other in items else [],
        fresh=items,deferred=[],last={'sourceVisualObservationState':quota},
        os=type('Env',(),{'environ':env})())
    exec(code,scope)
    return [row['name'] for row in scope['selected']]
quota='FREE_VISION_QUOTA_RETRY_REQUIRED'
ready='qwen3-vl:2b-instruct'
assert select(quota,ready)==['first','fresh','animal']
assert select(quota,'')==['first','animal','old']
assert select('SOURCE_OBSERVATION_RECORDED',ready)==['first','animal','old']
assert select(quota,ready,[first,old,blocked,approved,animal])==['first','old','animal']
assert select(quota,ready,[first,blocked,approved,animal])==['first','animal']
assert select(quota,ready,[first,old,fresh_port,blocked,approved])==['first','fresh','old']
print('MARE_LOCAL_PORT_QUOTA_RECOVERY_FIXTURES=6')
`;
  assert.match(execFileSync('python3',['-c',portQuotaRecoveryFixture],{encoding:'utf8',timeout:15000}),/MARE_LOCAL_PORT_QUOTA_RECOVERY_FIXTURES=6/);

  assert.match(mesh,/CATMULL_CLARK_BUDGETED_ONE_LEVEL/);
  assert.match(mesh,/CATMULL_CLARK_BUDGETED_TWO_LEVELS/);
  const surfaceBudgetFixture=String.raw`
import pathlib
from types import SimpleNamespace as N
s=pathlib.Path('tools/vibe_mesh_audit.py').read_text(encoding='utf8')
start=s.index("        predicted = result['triangles']")
end=s.index("        for obj, level, _ in selected:",start)
from textwrap import dedent
code=compile(dedent(s[start:end]),'surface-budget','exec')
def mesh(name,faces):
    return N(name=name,data=N(polygons=[N(vertices=(0,1,2)) for _ in range(faces)]))
for faces,expected in [(60,1440),(200,1200),(400,2400)]:
    ns={'result':{'triangles':faces},'meshes':[mesh('original',faces)]}
    exec(code,ns)
    assert ns['predicted']==expected
    assert ns['selected'][0][1]==(2 if faces==60 else 1)
try:
    exec(code,{'result':{'triangles':10},'meshes':[mesh('tiny',10)]})
    raise AssertionError('unreachable source accepted')
except ValueError as exc:
    assert str(exc)=='ANIMAL_QUALITY_BUDGET_UNREACHABLE'
print('MARE_ANIMAL_SURFACE_BUDGET_FIXTURES=4')
`;
  assert.match(execFileSync('python3',['-c',surfaceBudgetFixture],{encoding:'utf8',timeout:15000}),/MARE_ANIMAL_SURFACE_BUDGET_FIXTURES=4/);
  assert.match(mesh,/ANIMAL_QUALITY_WEIGHT_INVALID/);
  assert.match(mesh,/bpy\.data\.scenes\.remove\(scene\)/);
  assert.match(mesh,/use_selection=True, use_active_scene=True/);
  assert.match(mesh,/len\(exported_doc\.get\('scenes', \[\]\)\) != 1 or exported_doc\.get\('cameras'\)/);
  assert.ok(mesh.indexOf('bpy.data.scenes.remove(scene)') < mesh.indexOf('bpy.ops.export_scene.gltf(filepath=str(candidate)'));
  assert.match(source,/ANIMAL_QUALITY_CANDIDATE_REGRESSION/);
  assert.match(source,/MARE_ANIMAL_QUALITY_STRUCTURE_FAILURE/);
  const structureFixture=String.raw`
import pathlib,json
from textwrap import dedent
s=pathlib.Path('tools/devloop/assets_wanted.py').read_text(encoding='utf8')
start=s.index('                        structure_findings = []')
end=s.index('                        before_doc =',start)
code=compile(dedent(s[start:end]),'quality-structure','exec')
before={'triangles':300,'jointCount':20,'animationCount':3}
after={'triangles':1200,'jointCount':20,'animationCount':3,'mobileGeometryWithinBudget':True}
for key,value,expected in [('triangles',1201,'EXPORTED_TRIANGLES'),('jointCount',21,'JOINT_COUNT'),('animationCount',2,'ANIMATION_COUNT'),('mobileGeometryWithinBudget',False,'MOBILE_BUDGET')]:
    evidence={}
    ns={'before_geometry':before,'after_geometry':dict(after,**{key:value}),'repair':{'trianglesAfter':1200},'quality_evidence':evidence,'row':{'name':'fixture'},'json':json}
    try:
        exec(code,ns)
        raise AssertionError('invalid structure accepted')
    except ValueError as exc:
        assert str(exc)=='ANIMAL_QUALITY_CANDIDATE_STRUCTURE'
    assert evidence['structureFindings']==[expected]
    assert evidence['structureMeasurement']['animationsBefore']==3
ns={'before_geometry':before,'after_geometry':after,'repair':{'trianglesAfter':1200},'quality_evidence':{},'row':{'name':'fixture'},'json':json}
exec(code,ns)
assert not ns['quality_evidence']
print('MARE_ANIMAL_STRUCTURE_FIXTURES=5')
`;
  assert.match(execFileSync('python3',['-c',structureFixture],{encoding:'utf8',timeout:15000}),/MARE_ANIMAL_STRUCTURE_FIXTURES=5/);
  assert.match(source,/QUALITY_CANDIDATE_RENDERED_AWAITING_COMPARISON/);
  assert.match(source,/ANIMAL_QUALITY_CANDIDATE_FRAME_HASH/);
  assert.match(uploader,/SOURCE_QUALITY_MODEL_HASH/);
  assert.match(uploader,/sets\.push\(\{directory:key\+'\/quality',frames:quality\.frames\}\)/);
  assert.match(uploader,/QUALITY_COMPARISON_OBSERVED_ONLY/);
  assert.match(uploader,/QUALITY_COMPARISON_CONTENT_BLOCKED/);
  assert.match(uploader,/candidateFrameSha256:quality\.frames\.map/);
  assert.match(uploader,/row\.sourceVisualLastAttempt=review/);
  assert.match(source,/row\["lastQualityComparison"\] = comparison/);
  assert.match(source,/"QUALITY_COMPARISON_OBSERVED_ONLY", "QUALITY_COMPARISON_CONTENT_BLOCKED"/);
  assert.match(workflow,/mare-animal-source-preview\/\*\*\/quality\.glb/);
  execFileSync('python3',['-c',"import ast,pathlib; [ast.parse(pathlib.Path(p).read_text(encoding='utf-8')) for p in ('tools/vibe_mesh_audit.py','tools/devloop/assets_wanted.py')]"],{timeout:15000});
  assert.match(source,/HEAD:.*assets-wanted\.json/);
  assert.match(uploader,/registrationApproved:false,visualQualityApproved:false/);
  assert.match(workflow,/MARE_ANIMAL_PREVIEW:.*github\.event_name == 'schedule'.*\[mare-animal-preview\].*inputs\.animal_preview == true.*inputs\.studio_regrant != true/);
  // 일반 main 등록 재호출은 남은 원본을 수집하고 특수 등록 요청은 기존 범위를 유지한다.
  assert.ok(workflow.split('\n').find(line=>line.trimStart().startsWith('MARE_ANIMAL_PREVIEW:')).includes("(github.event_name == 'workflow_dispatch' && github.ref == 'refs/heads/main' && inputs.studio_regrant != true && inputs.studio_reregister != true && inputs.register_v5 != true && inputs.upgrade_cargo_quality != true && inputs.publish_after_register != true)"));
  // 여러 커밋 push 및 최신 main 체크아웃과 무관하게 실제 이벤트 전후 트리를 비교한다.
  assert.ok(workflow.includes("github.event_name == 'push' && env.MARE_ANIMAL_PREVIEW != 'true'"));
  assert.ok(workflow.includes('PUSH_BEFORE: $'+'{{ github.event.before }}'));
  assert.ok(workflow.includes('PUSH_AFTER: $'+'{{ github.sha }}'));
  assert.ok(workflow.includes('git diff --no-renames --name-only "$PUSH_BEFORE" "$PUSH_AFTER" -- tools/devloop/assets_wanted.py .github/workflows/owner-mare-essentia-assets.yml'));
  assert.ok(workflow.includes("echo 'MARE_ANIMAL_PREVIEW=true' >> \"$GITHUB_ENV\""));
  assert.ok(workflow.includes('MARE_SOURCE_PREVIEW_RANGE_UNAVAILABLE'));
  assert.ok(!workflow.includes('github.event.head_commit.modified'));
  assert.equal((workflow.match(/always\(\) && env\.MARE_ANIMAL_PREVIEW == 'true'/g)||[]).length,2);
  assert.match(workflow,/if \[\[ "\$MARE_ANIMAL_PREVIEW" == "true" \]\]; then/);
});

// [검수 이력] 비렌더 장부 갱신에서 동일 원본 이력만 보존하고 현재 승인·프레임으로 재사용하지 않는다.
test('Mare animal ledger preserves bounded historical render evidence without treating it as current',()=>{
  const fixture=String.raw`
import ast,json,os,re,subprocess
from pathlib import Path
from unittest.mock import patch
source=Path('tools/devloop/assets_wanted.py').read_text(encoding='utf8')
tree=ast.parse(source)
fn=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=='render_animal_review_candidates')
root='fixture/mare-history'  # 이력 단독 검증: 실제 항구 원본 검색과 분리
exec(compile(ast.Module(body=[fn],type_ignores=[]),'assets_wanted.py','exec'))
member='a'*64
def row():
    return {'name':'goat','sourceSha256':'b'*64,'modelMembers':[{'sha256':member}], 'geometry':{}}
def run(old):
    report={'candidates':[row()]}
    history={'runId':'123','studioSourcePriority':{'missingAssetKeys':['Town/istanbul_landmark_base']},'sceneDatasetSources':{'istanbul_landmark_base':'NO_CC0_DATASET_MATCH'}}
    prior={'animalSourcePractice':{'candidates':[old],'lastPreviewRun':history}}
    with patch.object(subprocess,'check_output',return_value=json.dumps(prior).encode()):
        render_animal_review_candidates(report,'')
    assert report['lastPreviewRun']==history
    assert 'studioSourcePriority' not in report and 'sceneDatasetSources' not in report
    return report['candidates'][0]
old=row()
old['sourcePreview']={'state':'RENDERED_AWAITING_VISUAL_REVIEW','sourceMemberSha256':member,'registrationApproved':False,'visualQualityApproved':False,'artifactDirectory':'old','frames':[{'name':'front.png','sha256':'c'*64}]}
old['qualityCandidate']={'state':'QUALITY_CANDIDATE_RETRY_REQUIRED','sourceMemberSha256':member,'registrationApproved':False,'visualQualityApproved':False,'nativeRuntimeVerified':False,'failureReason':'ANIMAL_QUALITY_CANDIDATE_STRUCTURE'}
first=run(old)
assert 'sourcePreview' not in first and 'qualityCandidate' not in first
assert first['lastSourcePreview']['historicalOnly'] is True
assert first['lastSourcePreview']['runId']=='123'
assert 'artifactDirectory' not in first['lastSourcePreview']
assert first['lastQualityCandidate']['failureReason']=='ANIMAL_QUALITY_CANDIDATE_STRUCTURE'
assert run(first)==first
bad=row()
bad['sourcePreview']=dict(old['sourcePreview'],sourceMemberSha256='d'*64)
assert 'lastSourcePreview' not in run(bad)
bad['sourcePreview']=dict(old['sourcePreview'],registrationApproved=True)
assert 'lastSourcePreview' not in run(bad)
report={'candidates':[row()]}
with patch.object(subprocess,'check_output',side_effect=OSError('no prior ledger')):
    render_animal_review_candidates(report,'')
assert 'lastSourcePreview' not in report['candidates'][0]
print('MARE_HISTORICAL_RENDER_FIXTURES=PASS')
`;
  assert.match(execFileSync('python3',['-c',fixture],{encoding:'utf8',timeout:15000}),/MARE_HISTORICAL_RENDER_FIXTURES=PASS/);
});

test('Mare source preview reads current blocked hashes in its own scope and fails closed',()=>{
  const fixture=String.raw`
import ast,pathlib,textwrap
source=pathlib.Path('tools/devloop/assets_wanted.py').read_text(encoding='utf8')
fn=next(n for n in ast.parse(source).body if isinstance(n,ast.FunctionDef) and n.name=='render_animal_review_candidates')
assert 'blocked_hashes' in {n.id for n in ast.walk(fn) if isinstance(n,ast.Name) and isinstance(n.ctx,ast.Store)}
start=source.index('    # 현재 렌더 함수에서도 기존 중앙 차단 해시를 직접 읽는다.')
end=source.index('    import shutil',start)
code=compile('def load(report,read_json):\n'+source[start:end]+'    return blocked_hashes\n','preview-policy','exec')
ns={}
exec(code,ns)
def policy(enabled=True):
    return {'livingMotionVisualQualityContract':{'assetAdaptation':{'contentSafety':{'enabled':enabled,'blockedAssets':[{'sha256':['a'*64]}]}}}}
assert ns['load']({},lambda path:policy())=={'a'*64}
for bad in ({},policy(False)):
    report={}
    assert ns['load'](report,lambda path:bad) is None
    assert report['sourcePreviewState']=='SOURCE_SAFETY_POLICY_UNVERIFIED'
print('MARE_PREVIEW_BLOCKED_HASH_SCOPE=PASS')
`;
  assert.match(execFileSync('python3',['-c',fixture],{encoding:'utf8',timeout:15000}),/MARE_PREVIEW_BLOCKED_HASH_SCOPE=PASS/);
});


// [배경 원본] 기존 세 자리 렌더와 실제 원본 해시 검수 연결을 검증한다.
test('Mare held scene models enter existing bounded preview without animal or registration promotion',()=>{
  const source=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const fixture=String.raw`
import ast,os,pathlib,textwrap
s=pathlib.Path('tools/devloop/assets_wanted.py').read_text(encoding='utf8')
ast.parse(s)
start=s.index('    selected = []',s.index('def render_animal_review_candidates('))
end=s.index('    quality_selected = ',start)
code=compile(textwrap.dedent(s[start:end]),'scene-preview-selection','exec')
animals=[{'name':n} for n in ('goat','cow','horse')]
scene={'name':'sea_coast','sceneKind':'Naval'}
def check(scene,expected):
    ordered=animals+[scene]
    scope={'ordered':ordered,'quality':animals[:1],'retry':[],'preferred':animals,'fresh':ordered,'deferred':[],'last':{},'os':os}
    exec(code,scope)
    selected=scope['selected']
    assert len(selected)==3 and len([row for row in selected if not row.get('sceneKind')])>=2
    assert (selected[0] is scene)==expected
check(scene,True)
check(dict(scene,sourceVisualObservation={'state':'SOURCE_VISUAL_OBSERVED_ONLY'}),False)
check(dict(scene,sourceProvenanceVerified=True,sourceVisualObservation={'state':'SOURCE_VISUAL_OBSERVED_ONLY'}),True)
check(dict(scene,sourceVisualContentReview={'registrationApproved':True}),False)
check(dict(scene,sourceVisualObservation={'state':'VISUAL_CONTENT_BLOCKED'}),False)
blocked=dict(scene,name='incomplete_port',sceneKind='Town',derivedPortModel=True,sourceProvenanceVerified=True,requiredSubjectDetailsMissing=True)
check(blocked,False)
check(dict(blocked,requiredSubjectDetailsMissing=False),True)
check(dict(blocked,derivedPortModel=False),True)
ready=dict(blocked,name='ready_port',requiredSubjectDetailsMissing=False)
ordered=[blocked]+animals+[ready]
scope={'ordered':ordered,'quality':animals[:1],'retry':[blocked],'preferred':animals,'fresh':ordered,'deferred':[],'last':{},'os':os}
exec(code,scope)
assert scope['selected'][0] is ready and blocked not in scope['selected']
part=dict(scene,name='regional_part',regionalAdaptationRequired=True)
exact=dict(scene,name='exact',sourceProvenanceVerified=True)
ordered=[part]+animals+[exact]
scope={'ordered':ordered,'quality':animals[:1],'retry':[],'preferred':animals,'fresh':ordered,'deferred':[],'last':{},'os':os}
exec(code,scope)
assert scope['selected'][0] is exact
print('MARE_SCENE_PREVIEW_SELECTION=PASS')
`;
  assert.match(execFileSync('python3',['-c',fixture],{encoding:'utf8',timeout:15000}),/MARE_SCENE_PREVIEW_SELECTION=PASS/);
  assert.match(source,/scene_targets\.get\(match\[1\]\) != kind/);
  assert.match(source,/SCENE_SOURCE_HASH/);
  assert.match(source,/report\["sceneCandidates" if scene else "candidates"\]\.append/);
  assert.match(source,/SCENE_GEOMETRY_MEASURED/);
  assert.match(uploader,/audit\?\.sceneCandidates/);
  assert.match(uploader,/row\.sourceSha256!==preview\.sourceMemberSha256/);
  assert.match(uploader,/subjectMatch:value\.subjectMatch/);
  assert.match(uploader,/reviewScope:'SOURCE_OBSERVATION_ONLY'/);
  assert.ok(source.includes('from studio_report import health, signature, scene_visual_similarity'));
  assert.ok(source.includes('SOURCE_PREVIEW_NATIVE_IMAGE_DEPENDENCY'));
  assert.ok(source.includes('PIXEL_REFERENCE_ONLY'));
  assert.ok(source.includes('"requiredSubjectDetailsMissing": proof.get("requiredSubjectDetailsMissing") is True'));
  assert.ok(source.includes('"referenceComparison"'));
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  assert.match(workflow,/from PIL import Image, ImageStat/);
  const portSelector=workflow.split("- name: Select pending derived port visual review")[1].split("- name: Prepare existing free local port vision model")[0];
  assert.match(portSelector,/if proof\.get\("requiredSubjectDetailsMissing"\) is True:\s+continue\s+if approved\.get/);
  const compareFixture=String.raw`
import ast,re
from pathlib import Path
tree=ast.parse(Path('tools/devloop/studio_report.py').read_text())
nodes=[n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name in ('similarity','scene_visual_similarity')]
exec(compile(ast.Module(body=nodes,type_ignores=[]),'scene-visual-reference','exec'))
def frame(name,layout='00ff'*288):
    return dict(name=name,sha256='a'*64,contrast=10,colorSignature=('ff'+'00'*31)*3,layoutSignature=layout)
frames=[frame(name) for name in ('front.png','rear.png','side.png')]
assert scene_visual_similarity(frames,frames)==1
opposite=[frame(f['name'],'ff00'*288) for f in frames]
assert scene_visual_similarity(frames,opposite)==0.4
assert scene_visual_similarity(frames,frames[:2]) is None
assert scene_visual_similarity(frames,[dict(f,contrast=0) for f in frames]) is None
assert scene_visual_similarity(frames,[dict(f,colorSignature='00') for f in frames]) is None
`;
  execFileSync('python3',['-c',compareFixture],{timeout:15000});
  assert.ok(source.includes('"semanticVerified": False'));
  assert.ok(source.includes('SOURCE_PREVIEW_EMPTY_PIXELS'));
  assert.ok(uploader.includes('SOURCE_NATIVE_IMAGE_EVIDENCE_INVALID'));
  assert.ok(uploader.includes('LOCAL_SERVICE_UNREACHABLE'));
  assert.ok(uploader.includes('LOCAL_MODEL_NOT_AVAILABLE'));
  assert.ok(uploader.includes('MARE_LOCAL_VISION_STATE='));
  assert.ok(uploader.includes('reviewEnabled && !localConfigured && freeKey'));
  assert.match(uploader,/review\?\.reviewScope!=='SOURCE_REGISTRATION_ONLY'/);
  execFileSync('node',['--check','tools/mare-essentia-upload-assets.mjs'],{timeout:15000});
});

// [배경 자동승인] 동일한 원작과 3방향 검수 증거만 기존 등록기에 인계한다.
test('Mare scene auto approval preserves provenance and rejects incomplete evidence',()=>{
  const source=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const start=source.indexOf('if(scene){\n        // [자동 승인]');
  const end=source.indexOf('      if(quality){\n        const compared=value.comparison;',start);
  assert.ok(start>=0&&end>start);
  const issue=new Function('scene','row','review','sceneProof','sourceRevision',source.slice(start,end));
  const digest='a'.repeat(64), revision='b'.repeat(40), id='Naval/ship', file='roblox-games/mare-essentia/assets/inbox-hold/Naval/gobkit-free-ship.glb';
  const frames=['c','d','e'].map(c=>c.repeat(64));
  const proof={originalModelHandcrafted:true,originalModelHandcraftedVerified:true,sourceModelingMethod:'verified mesh provenance',
    license:'CC0-1.0',commercialUseAllowed:true,sourceSha256:digest,originalSha256:digest,candidateTargetIds:[id],
    publisherEntry:{name:'ship',url:'https://gobkit.com/freebies/ships/ship.glb'},source:'https://gobkit.com/freebies/ships/ship.glb'};
  const review={state:'SOURCE_VISUAL_OBSERVED_ONLY',targetAssetKey:id,sourceMemberSha256:digest,sourceRevision:revision,
    frameSha256:frames,responseSha256:'f'.repeat(64),subjectMatch:true,contentSafe:true,silhouetteClear:true,uncertain:false};
  const make=()=>({sceneKind:'Naval',name:'ship',source:file,sourceSha256:digest,sourceUrl:proof.source,targets:[id],sourceVisualObservation:review});
  const row=make();issue(true,row,review,proof,revision);
  assert.equal(row.sourceVisualContentReview?.registrationApproved,true);
  for(const changed of [{originalModelHandcraftedVerified:false},{regionalAdaptationRequired:true},{sourceSha256:'0'.repeat(64)},{candidateTargetIds:['Town/ship']}]) {
    const other=make();issue(true,other,review,{...proof,...changed},revision);
    assert.equal(other.sourceVisualContentReview,undefined);
  }
  const rejected=make();issue(true,rejected,{...review,state:'VISUAL_OBSERVATION_UNCERTAIN'},proof,revision);
  assert.equal(rejected.sourceVisualContentReview,undefined);
  const gateStart=source.indexOf('      const autoApproved=contentSafety.autonomousVibeReview');
  const gateEnd=source.indexOf('      const review = wonder?',gateStart);
  assert.ok(gateStart>=0&&gateEnd>gateStart);
  const gate=new Function('contentSafety','proof','auto','observation','entry','id','name','wonder','kind','generatedWonderSourceMatches',source.slice(gateStart,gateEnd)+'return autoApproved;');
  const policy={autonomousVibeReview:{enabled:true}};
  const check=(candidate=row,observation=review,original=proof,approval=row.sourceVisualContentReview)=>gate(policy,original,approval,observation,candidate,id,'ship',false,'Naval',()=>false);
  assert.equal(check(),true);
  assert.equal(check({...row,regionalAdaptationRequired:true}),false);
  assert.equal(check(row,{...review,contentSafe:false}),false);
  assert.equal(check(row,{...review,responseSha256:'0'.repeat(64)}),false);
  assert.equal(check(row,review,{...proof,originalModelHandcraftedVerified:false}),false);
  assert.equal(check(row,review,proof,{...row.sourceVisualContentReview,nativeRuntimeVerified:true}),false);
  assert.match(source,/proof\.sourceVisualContentReview \|\| \(autoApproved\?auto:null\)/);
  assert.match(source,/reviewedSceneModels\.push\(\{kind,name,file/);
});

// [정적 배치 진단] 기존 주점 prop과 항구 stack 호출만 정확히 추적한다.
test('Mare reference audit recognizes existing scene placement without claiming native placement',()=>{
  const fixture=String.raw`
import tempfile,json,subprocess,sys
from pathlib import Path
scanner=Path('roblox-games/mare-essentia/tools/devloop/asset_check.py').resolve()
with tempfile.TemporaryDirectory() as temp:
    root=Path(temp)
    src=root/'src'
    src.mkdir()
    keys=['Interior/lampwall','Interior/unused','Castle/tower-hexagon-mid','Castle/tower-hexagon-roof','Castle/unused']
    (root/'assets-registered.json').write_text(json.dumps({'assets':{k:{'assetType':'Model'} for k in keys}}))
    (root/'default.project.json').write_text(json.dumps({'tree':{'ReplicatedStorage':{'MareAssets':{'Interior':{},'Castle':{}}}}}))
    (src/'NavalBattle.luau').write_text('prop("Interior", "lampwall", at, 7, 0)\n-- prop("Interior", "unused", at, 7, 0)\n')
    (src/'PortScene.luau').write_text('stack("Castle", { "tower-hexagon-mid", "tower-hexagon-roof" }, 7, 0, 0)\n')
    out=subprocess.check_output([sys.executable,str(scanner),str(root)],text=True)
    result=json.loads(next(x.split('=',1)[1] for x in out.splitlines() if x.startswith('MARE_ASSET_REFERENCE_EVIDENCE=')))
    assert result['literalOrPlacementReferenceCount']==3
    assert result['unresolvedReferenceKeys']==['Castle/unused','Interior/unused']
    assert result['scope']=='STATIC_REFERENCE_CANDIDATES_NOT_RUNTIME_PLACEMENT'
print('MARE_SCENE_REFERENCE_FIXTURE=PASS')
`;
  assert.match(execFileSync('python3',['-c',fixture],{encoding:'utf8',timeout:15000}),/MARE_SCENE_REFERENCE_FIXTURE=PASS/);
});


test('Mare existing accessory audit counts active mesh instances without granting resident fit approval',()=>{
  const fixture=String.raw`
import tempfile,json,subprocess,sys,hashlib,struct
from pathlib import Path
scanner=Path('roblox-games/mare-essentia/tools/devloop/asset_check.py').resolve()
with tempfile.TemporaryDirectory() as temp:
    root=Path(temp); (root/'src').mkdir()
    people=root/'assets/people'; people.mkdir(parents=True)
    records={}
    for name, count, repeat, claimed, corrupt in [('acc_hat',12000,2,8000,False),('cc0_ring',300,1,100,False),('acc_bad',300,1,101,False),('acc_broken',300,1,100,True)]:
        doc={'asset':{'version':'2.0'},'scenes':[{'nodes':list(range(repeat))}],'nodes':[{'mesh':0} for _ in range(repeat)],'meshes':[{'primitives':[{'attributes':{'POSITION':0},'indices':1}]}],'accessors':[{'count':3},{'count':count}]}
        chunk=json.dumps(doc).encode(); chunk+=b' '*((-len(chunk))%4)
        raw=struct.pack('<4sIIII',b'glTF',2,20+len(chunk),len(chunk),0x4e4f534a)+chunk
        if corrupt: raw=b'bad'
        digest=hashlib.sha256(raw).hexdigest()
        (people/(name+'.glb')).write_bytes(raw)
        (people/(name+'.glb.license.json')).write_text(json.dumps({'triangles':claimed,'sourceSha256':digest}))
        records['People/'+name]={'assetType':'Model','sourceSha256':digest,'usePermissionGranted':True}
    (root/'assets-registered.json').write_text(json.dumps({'assets':records}))
    (root/'default.project.json').write_text(json.dumps({'tree':{'ReplicatedStorage':{'MareAssets':{'People':{}}}}}))
    out=subprocess.check_output([sys.executable,str(scanner),str(root)],text=True)
    report=json.loads(next(x.split('=',1)[1] for x in out.splitlines() if x.startswith('MARE_EXISTING_ACCESSORY_BUDGET=')))
    rows={r['key']:r for r in report['assets']}
    assert rows['People/acc_hat']['triangles']==8000 and rows['People/acc_hat']['state']=='SINGLE_ASSET_OVER_RESIDENT_BUDGET'
    assert rows['People/cc0_ring']['state']=='STATIC_COUNT_VERIFIED'
    assert rows['People/acc_bad']['state']=='EVIDENCE_MISMATCH'
    assert rows['People/acc_broken']['state']=='UNVERIFIED'
    assert report['residentTotalVerified'] is False and report['nativeFitVerified'] is False
print('MARE_EXISTING_ACCESSORY_BUDGET_FIXTURE=PASS')
`;
  assert.match(execFileSync('python3',['-c',fixture],{encoding:'utf8',timeout:15000}),/MARE_EXISTING_ACCESSORY_BUDGET_FIXTURE=PASS/);
});

// [동물 원본 기하 QA] 실제 바이너리 접근 범위·인덱스·모바일 예산을 확인한다.
test('ambientCG recovery only accepts the pinned original archive and map hashes',()=>{
  const script=String.raw`
import ast, hashlib, io, json, re, zipfile
from pathlib import Path
tree=ast.parse(Path('tools/devloop/assets_wanted.py').read_text(encoding='utf-8'))
fn=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=='verify_ambientcg_source_pack')
exec(compile(ast.Module(body=[fn],type_ignores=[]),'material-pack','exec'))
maps={};out=io.BytesIO()
with zipfile.ZipFile(out,'w') as z:
    for channel, suffix in [('color','Color'),('normal','NormalGL'),('roughness','Roughness')]:
        name='Wood062_1K-PNG_'+suffix+'.png'
        body=b'\x89PNG\r\n\x1a\n'+channel.encode()
        maps[channel]={'sourceArchiveEntry':name,'bytes':len(body),'sha256':hashlib.sha256(body).hexdigest()}
        z.writestr(name,body)
data=out.getvalue();digest=hashlib.sha256(data).hexdigest()
material={'id':'Wood062','license':'CC0-1.0','sourceUrl':'https://ambientcg.com/a/Wood062','licenseEvidenceUrl':'https://docs.ambientcg.com/license/','sourceArchiveBytes':len(data),'sourceArchiveSha256':digest,'maps':maps}
proof={'sourceAcquisition':'AMBIENTCG_PINNED_MATERIAL_HELD_ONLY','source':'https://ambientcg.com/get?file=Wood062_1K-PNG.zip','sourcePage':material['sourceUrl'],'licenseEvidenceUrl':material['licenseEvidenceUrl'],'license':'CC0-1.0','bytes':len(data),'sourceSha256':digest,'registrationApproved':False,'visualQualityApproved':False,'actualRobloxRuntimeVerified':False}
assert verify_ambientcg_source_pack(data,proof,material)
for bad in ({**proof,'registrationApproved':True},{**proof,'sourceSha256':'0'*64}):
    try: verify_ambientcg_source_pack(data,bad,material)
    except ValueError: continue
    raise AssertionError('invalid material pack accepted')
`;
  execFileSync('python3',['-c',script],{stdio:'pipe'});
});

test('Poly Haven official original pack preserves all glTF dependencies and rejects altered bytes',()=>{
  const script=String.raw`
import ast, hashlib, io, json, re, zipfile
from pathlib import Path
tree=ast.parse(Path('tools/devloop/assets_wanted.py').read_text(encoding='utf-8'))
fn=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=='verify_polyhaven_source_pack')
exec(compile(ast.Module(body=[fn],type_ignores=[]),'source-pack','exec'))
files={'crate.gltf':json.dumps({'asset':{'version':'2.0'},'meshes':[{}],'buffers':[{'uri':'crate.bin'}]}).encode(),'crate.bin':b'original'}
out=io.BytesIO()
with zipfile.ZipFile(out,'w') as z:
    for name,body in files.items(): z.writestr(name,body)
data=out.getvalue()
proof={'publisherAssetId':'wooden_crate_01','sourceAcquisition':'POLYHAVEN_SOURCE_PACK_HELD_ONLY','sourcePage':'https://polyhaven.com/a/wooden_crate_01','licenseEvidenceUrl':'https://polyhaven.com/license','license':'CC0-1.0','commercialUseAllowed':True,'registration':'PENDING_SOURCE_CONVERSION_AND_VISUAL_REVIEW','registrationApproved':False,'visualQualityApproved':False,'actualRobloxRuntimeVerified':False,'bytes':len(data),'sourceSha256':hashlib.sha256(data).hexdigest(),'modelMember':'crate.gltf','members':{n:{'url':'https://dl.polyhaven.org/file/ph-assets/Models/'+n,'bytes':len(b),'sha256':hashlib.sha256(b).hexdigest(),'md5':hashlib.md5(b).hexdigest()} for n,b in files.items()}}
assert verify_polyhaven_source_pack(data,proof)
for asset in ('chinese_stool','chinese_cabinet','chinese_console_table','chinese_armchair','chinese_screen_panels','chinese_tea_table','chinese_commode','chinese_sofa','chinese_chandelier','wooden_lantern_01'):
    assert verify_polyhaven_source_pack(data,{**proof,'publisherAssetId':asset,'sourcePage':'https://polyhaven.com/a/'+asset})
for bad in ({**proof,'registrationApproved':True},{**proof,'sourceSha256':'0'*64},{**proof,'members':{**proof['members'],'crate.bin':{**proof['members']['crate.bin'],'sha256':'0'*64}}}):
    try: verify_polyhaven_source_pack(data,bad)
    except ValueError: continue
    raise AssertionError('invalid pack accepted')
`;
  execFileSync('python3',['-c',script],{stdio:'pipe'});
  const code=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  assert.ok(code.includes('collect_official_scene_sources(report, scene_targets, blocked_paths, blocked_hashes, registry, seen)'));
  assert.ok(workflow.includes('MARE_POLYHAVEN_PACK_INVALID'));
});

test('Mare official generated props preserve publisher metadata and held source bytes only',()=>{
  const script=String.raw`
import ast, hashlib, json, struct
from pathlib import Path
tree=ast.parse(Path('tools/devloop/assets_wanted.py').read_text(encoding='utf-8'))
fn=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=='verify_3dassets_source')
exec(compile(ast.Module(body=[fn],type_ignores=[]),'props','exec'))
catalog=json.loads(Path('company-asset-library.json').read_text())['externalSources']
for source_id, asset_id, slug, size, triangles, targets in (
    ('3dassets-balance-scale','20814','trading-post-and-barter-market-balance-scale-d04e210b',67508,1372,['Town/veracruz_trade_1','Town/veracruz_workshop_silver']),
    ('3dassets-prickly-pear','37097','greek-island-village-and-harbour-prickly-pear-20255a64',122584,1200,['Town/veracruz_workshop_cochineal']),
    ('3dassets-sugar-cone','21770','survival-food-and-preservation-sugar-cone-ad4d829a',10000,172,['Town/havana_stall_sugar'])):
    row=next(x for x in catalog if x['id']==source_id)
    page='https://3dassets.dev/assets/'+slug
    url='https://cdn.3dassets.dev/assets/'+asset_id+'/v1/model.glb'
    metadata={'data':{'id':asset_id,'slug':slug,'status':'published','url':page,'cdnUrl':url,'aiGenerated':True,'aiModel':'fixture','contributor':{'username':'3dassets','name':'3D Assets'},'license':{'slug':'cc0-1.0','url':'https://creativecommons.org/publicdomain/zero/1.0/'},'stats':{'fileSize':size,'triangles':triangles,'animations':[]}}}
    snapshot=json.dumps(metadata)
    model={'asset':{'version':'2.0'},'buffers':[{'byteLength':triangles*18}],'bufferViews':[{'buffer':0,'byteLength':triangles*18}],'accessors':[{'bufferView':0,'count':triangles*3,'type':'VEC3','componentType':5122}],'meshes':[{'primitives':[{'attributes':{'POSITION':0}}]}],'extensionsRequired':['KHR_mesh_quantization']}
    # Fixed JSON chunk size makes the two exact-length source-only fixtures deterministic.
    model['buffers'][0]['byteLength']=size-28-1024
    raw=json.dumps(model).encode().ljust(1024,b' ')
    body=b'\x00'*model['buffers'][0]['byteLength']
    data=struct.pack('<4sII',b'glTF',2,size)+struct.pack('<I4s',len(raw),b'JSON')+raw+struct.pack('<I4s',len(body),b'BIN\x00')+body
    # Geometry and rendering remain deliberately unapproved.
    proof={'sourceId':source_id,'publisherAssetId':asset_id,'sourceAcquisition':'3DASSETS_GENERATED_PROP_HELD_ONLY','source':url,'sourcePage':page,'licenseEvidenceUrl':page,'metadataSource':'https://3dassets.dev/api/v1/assets/'+slug,'author':'3D Assets','license':'CC0-1.0','publisherMetadata':snapshot,'publisherMetadataSha256':hashlib.sha256(snapshot.encode()).hexdigest(),'aiGenerated':True,'aiModel':'fixture','commercialUseAllowed':True,'redistributionAllowed':True,'regionalAdaptationRequired':True,'bytes':size,'triangles':triangles,'sourceSha256':hashlib.sha256(data).hexdigest(),'candidateTargetIds':targets,'registrationApproved':False,'historicalFitVerified':False,'visualQualityApproved':False,'actualRobloxRuntimeVerified':False}
    assert verify_3dassets_source(data,proof,row)
    for key,value in [('registrationApproved',True),('visualQualityApproved',True),('aiGenerated',False),('sourceSha256','0'*64),('publisherMetadataSha256','0'*64),('candidateTargetIds',['Town/unrelated']),('source','https://example.com/model.glb')]:
        try: verify_3dassets_source(data,{**proof,key:value},row)
        except ValueError: continue
        raise AssertionError('invalid prop proof accepted: '+key)
    for key,value in [('paidResourceRequired',True),('prefetchAllowed',True),('license','CC-BY')]:
        try: verify_3dassets_source(data,proof,{**row,key:value})
        except ValueError: continue
        raise AssertionError('invalid catalog policy accepted: '+key)
`;
  execFileSync('python3',['-c',script],{stdio:'pipe'});
  const code=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  assert.ok(code.includes('MARE_3DASSETS_ORIGINAL_HELD'));
  assert.ok(workflow.includes('MARE_3DASSETS_INVALID'));
});

test('Mare sugar cone acquisition requires a matching held stall and declared missing detail',()=>{
  const script=String.raw`
import ast, hashlib, json, os, sys, tempfile
from pathlib import Path
tree=ast.parse(Path('tools/devloop/assets_wanted.py').read_text(encoding='utf-8'))
fn=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=='collect_official_scene_sources')
start=next(i for i,n in enumerate(fn.body) if isinstance(n,ast.Assign) and isinstance(n.targets[0],ast.Name) and n.targets[0].id=='detail_targets')
block=compile(ast.Module(body=fn.body[start:start+2],type_ignores=[]),'sugar-demand','exec')
with tempfile.TemporaryDirectory() as root:
    target='havana_stall_sugar'
    model=Path(root,'assets','inbox-hold','Town',target+'.glb')
    model.parent.mkdir(parents=True)
    data=b'fixture held model'
    model.write_bytes(data)
    digest=hashlib.sha256(data).hexdigest()
    proof={'derived':True,'license':'CC0-1.0','requiredSubjectDetailsMissing':True,'portId':'havana','modelRole':'stall_sugar','bytes':len(data),'sourceSha256':digest,'missingRequiredDetails':['Verified sugar loaves in period paper cones'],'externalSourceCandidate':{'sourcePage':'https://3dassets.dev/assets/survival-food-and-preservation-sugar-cone-ad4d829a','source':'https://cdn.3dassets.dev/assets/21770/v1/model.glb','license':'CC0-1.0','sourceDownloaded':False}}
    proof_path=Path(str(model)+'.license.json')
    sys.argv=['assets_wanted.py','--source-only-report=fixture']
    def pick(value, targets=None, blocked=None):
        proof_path.write_text(json.dumps(value),encoding='utf-8')
        ns={'os':os,'sys':sys,'hashlib':hashlib,'root':root,'registry':{},'scene_targets':{target:'Town'} if targets is None else targets,'blocked_paths':set(),'blocked_hashes':set() if blocked is None else blocked,'read_json':lambda p:json.loads(Path(p).read_text(encoding='utf-8'))}
        exec(block,ns)
        return ns['detail_targets']
    assert pick(proof)=={'3dassets-sugar-cone':['Town/'+target]}
    assert pick({**proof,'requiredSubjectDetailsMissing':False})=={}
    assert pick({**proof,'sourceSha256':'0'*64})=={}
    assert pick({**proof,'externalSourceCandidate':{**proof['externalSourceCandidate'],'source':'https://example.test/model.glb'}})=={}
    assert pick(proof,targets={})=={}
    assert pick(proof,blocked={digest})=={}
    model.unlink()
    assert pick(proof)=={}
`;
  execFileSync('python3',['-c',script],{stdio:'pipe'});
});

test('Mare generated wonders are held-only with pinned source evidence',()=>{
  const code=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  assert.ok(code.includes('MINT_GENERATED_WONDER_HELD_ONLY'));
  assert.ok(code.includes('verify_generated_wonder_source(data, proof)'));
  assert.ok(workflow.includes('MARE_GENERATED_WONDER_INVALID'));
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  assert.ok(code.includes('"aiGenerated":True,"publisherAssetId":slug,"regionalAdaptationRequired":False'));
  assert.ok(uploader.includes('generatedWonderSourceMatches(sceneProof,row.sceneKind,row.name,row.sourceSha256)'));
  assert.ok(uploader.includes('const review = wonder?(autoApproved?auto:null)'));
  const script=String.raw`
import ast, hashlib, re
from pathlib import Path
tree=ast.parse(Path('tools/devloop/assets_wanted.py').read_text())
fn=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=='verify_generated_wonder_source')
exec(compile(ast.Module(body=[fn],type_ignores=[]),'wonder','exec'))
data=b'x'*3938264
page='https://mint.gg/free-3d-models/angkor-wat-temple'
proof={'publisherAssetId':'angkor-wat-temple','sourceAcquisition':'MINT_GENERATED_WONDER_HELD_ONLY','author':'Mint','license':'CC0-1.0','source':'https://cdn.mint.gg/owned-artifacts/c730d5abe5bb008f05b0de5136a33b2f5d85b3975de0afde77980bce8538691f','sourcePage':page,'licenseEvidenceUrl':page,'candidateTargetIds':['Terrain/field_angkor_jungle'],'aiGenerated':True,'commercialUseAllowed':True,'redistributionAllowed':True,'bytes':len(data),'sourceSha256':hashlib.sha256(data).hexdigest(),'publisherPageSha256':'1'*64,'registrationApproved':False,'historicalFitVerified':False,'visualQualityApproved':False,'actualRobloxRuntimeVerified':False}
# geometry inspector is tested separately; isolate source metadata gate here.
inspect_held_animal_glb=lambda b: {'triangles':18792,'jointCount':0,'animationCount':0}
assert verify_generated_wonder_source(data,proof)
for key,value in [('registrationApproved',True),('aiGenerated',False),('historicalFitVerified',True),('sourceSha256','0'*64),('candidateTargetIds',['Terrain/other']),('redistributionAllowed',False)]:
    try: verify_generated_wonder_source(data,{**proof,key:value})
    except ValueError: continue
    raise AssertionError('invalid wonder proof accepted: '+key)
`;
  execFileSync('python3',['-c',script],{stdio:'pipe'});
});

test('Mare Mali original pack preserves bytes and rejects unsafe archive paths and approvals',()=>{
  const script=String.raw`
import ast, hashlib, io, re, zipfile
from pathlib import Path
tree=ast.parse(Path('tools/devloop/assets_wanted.py').read_text(encoding='utf-8'))
fn=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=='verify_mali_building_source_pack')
exec(compile(ast.Module(body=[fn],type_ignores=[]),'source-pack','exec'))
def fixture(name):
    out=io.BytesIO()
    body=b'test-only Blender archive member'
    with zipfile.ZipFile(out,'w') as z: z.writestr(name,body)
    data=out.getvalue()
    proof={'publisherAssetId':'mali_buildings','sourceAcquisition':'OPENGAMEART_BUILDING_PACK_HELD_ONLY','source':'https://opengameart.org/sites/default/files/mali_buildings.zip','sourcePage':'https://opengameart.org/content/mali-buildings','licenseEvidenceUrl':'https://opengameart.org/content/mali-buildings','author':'m7600','license':'CC0-1.0','commercialUseAllowed':True,'regionalAdaptationRequired':True,'registrationApproved':False,'visualQualityApproved':False,'actualRobloxRuntimeVerified':False,'bytes':len(data),'sourceSha256':hashlib.sha256(data).hexdigest(),'publisherPageSha256':'1'*64,'memberSha256':{name:hashlib.sha256(body).hexdigest()},'modelMembers':[name]}
    return data,proof
data,proof=fixture('houses/model.blend')
assert verify_mali_building_source_pack(data,proof)
for pack,filename,page,author,name in (
    ('desert_castle','fbx-file-01.zip','/node/193892','unForastero','castle.fbx'),
    ('lowpoly_desert_props','lowpoly_desert_props.zip','/content/lowpoly-desert-props','iPoly3D','house.fbx'),
    ('medieval_village_pack','medieval_village_pack_-_dec_2020.zip','/content/lowpoly-medieval-village-pack','quaternius','house.fbx'),
    ('viking_home','VikingHomeLvl1.zip','/content/viking-village-town-center-level-1','City Building Game Art','home.blend'),
    ('modular_temple','modular_temple_collection.zip','/content/modular-temple-3d-models','Keith at Fertile Soil Productions','temple.obj'),
    ('harbour_pack','3td_Harbor%20Pack.zip','/content/3td-harbour-pack','Ron Kapaun','dock.dae')):
    blob,record=fixture(name)
    record.update(publisherAssetId=pack,source='https://opengameart.org/sites/default/files/'+filename,sourcePage='https://opengameart.org'+page,licenseEvidenceUrl='https://opengameart.org'+page,author=author)
    assert verify_mali_building_source_pack(blob,record)
    try: verify_mali_building_source_pack(blob,{**record,'author':'unknown'})
    except ValueError: pass
    else: raise AssertionError('unexpected author accepted')
blob,record=fixture('sprite.png')
record.update(publisherAssetId='viking_home',source='https://opengameart.org/sites/default/files/VikingHomeLvl1.zip',sourcePage='https://opengameart.org/content/viking-village-town-center-level-1',licenseEvidenceUrl='https://opengameart.org/content/viking-village-town-center-level-1',author='City Building Game Art')
try: verify_mali_building_source_pack(blob,record)
except ValueError: pass
else: raise AssertionError('2D-only Nordic archive accepted')
blob,record=fixture('rock.fbx')
record.update(publisherAssetId='lowpoly_desert_props',source='https://opengameart.org/sites/default/files/lowpoly_desert_props.zip',sourcePage='https://opengameart.org/content/lowpoly-desert-props',licenseEvidenceUrl='https://opengameart.org/content/lowpoly-desert-props',author='iPoly3D')
try: verify_mali_building_source_pack(blob,record)
except ValueError: pass
else: raise AssertionError('props-only pack accepted')
bad_data,bad_proof=fixture('../model.blend')
for blob,record in ((bad_data,bad_proof),(data,{**proof,'registrationApproved':True}),(data,{**proof,'sourceSha256':'0'*64}),(data,{**proof,'memberSha256':{}})):
    try: verify_mali_building_source_pack(blob,record)
    except ValueError: continue
    raise AssertionError('invalid building pack accepted')
`;
  execFileSync('python3',['-c',script],{stdio:'pipe'});
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  assert.ok(workflow.includes('MARE_OPENGAMEART_BUILDING_PACK_INVALID'));
  assert.ok(workflow.includes('inbox-hold/Interior/polyhaven-free-'));
});

test('Mare regional house candidate filters cover 22 cultures and reject generic houses',()=>{
  const script=String.raw`
import ast, re
from pathlib import Path
tree=ast.parse(Path('tools/devloop/assets_wanted.py').read_text(encoding='utf-8'))
fn=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=='animal_source_practice')
row=next(n for n in ast.walk(fn) if isinstance(n,ast.Assign) and any(isinstance(t,ast.Name) and t.id=='culture_house_patterns' for t in n.targets))
patterns=ast.literal_eval(row.value)
assert len(patterns)==22
for title,expected in [('Korean Hanok','korea'),('Traditional Japanese House','japan'),('Thai Stilt House','seasia'),('Ottoman House','ottoman'),('Swahili House','swahili'),('Dutch Canal House','brick'),('Samoan Fale','pacific')]:
    assert [key for key,value in patterns.items() if re.search(value,title,re.I)]==[expected]
assert not any(re.search(value,'Generic House',re.I) for value in patterns.values())
`;
  execFileSync('python3',['-c',script],{stdio:'pipe'});
  const code=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  assert.ok(code.includes('MARE_OFFICIAL_SOURCE_DUPLICATE_SKIP'));
  assert.ok(code.includes('url in selected_urls or os.path.lexists(candidate)'));
});

test('Mare held animal mesh geometry rejects malformed bytes and cannot grant visual approval',()=>{
  const script=String.raw`
import ast, csv, json, struct, math, hashlib, os, re, tempfile, http.client, sys
sys.path.insert(0, os.path.abspath('tools/devloop'))
from unittest.mock import patch
from pathlib import Path
tree=ast.parse(Path('tools/devloop/assets_wanted.py').read_text(encoding='utf-8'))
names={'read_json','inspect_held_animal_glb','restore_pinned_animal_glb','gobkit_animal_sources','read_gobkit_free','scene_source_targets'}
exec(compile(ast.Module(body=[node for node in tree.body if isinstance(node,ast.FunctionDef) and node.name in names],type_ignores=[]),'assets_wanted.py','exec'))
def glb(triangles=1000, bad_index=False, nan=False, negative_accessor=False, external=False, invalid_joint=False):
    pos=struct.pack('<9f',0,0,0,1,0,0,0,1,float('nan') if nan else 0)
    idx=struct.pack('<'+'H'*(3*triangles),*([0,1,3 if bad_index else 2]*triangles))
    binary=pos+idx
    model={'asset':{'version':'2.0'},'buffers':[{'byteLength':len(binary)}], 'bufferViews':[{'buffer':0,'byteLength':len(pos)},{'buffer':0,'byteOffset':len(pos),'byteLength':len(idx)}], 'accessors':[{'bufferView':0,'componentType':5126,'count':3,'type':'VEC3'},{'bufferView':1,'componentType':5123,'count':3*triangles,'type':'SCALAR'}], 'meshes':[{'primitives':[{'attributes':{'POSITION':-1 if negative_accessor else 0},'indices':1}]}]}
    if external: model['buffers'][0]['uri']='file.bin'
    if invalid_joint: model['skins']=[{'joints':[9]}]
    meta=json.dumps(model).encode();meta+=b' '*((-len(meta))%4); binary+=b'\x00'*((-len(binary))%4)
    return b'glTF'+struct.pack('<III',2,28+len(meta)+len(binary),len(meta))+b'JSON'+meta+struct.pack('<I',len(binary))+b'BIN\x00'+binary
assert inspect_held_animal_glb(glb())=={'triangles':1000,'jointCount':0,'animationCount':0,'mobileGeometryWithinBudget':True,'speciesVerified':False,'visualQualityApproved':False}
assert inspect_held_animal_glb(glb(999))['mobileGeometryWithinBudget'] is False
assert inspect_held_animal_glb(glb(3001))['mobileGeometryWithinBudget'] is False
for option,reason in [('bad_index','GLB_INDEX_RANGE'),('nan','GLB_NONFINITE_POSITION'),('negative_accessor','GLB_ACCESSOR_INDEX'),('external','GLB_EXTERNAL_OR_INVALID_BUFFER'),('invalid_joint','GLB_INVALID_JOINT')]:
    try: inspect_held_animal_glb(glb(**{option:True}))
    except ValueError as e: assert str(e)==reason,(option,e)
    else: raise AssertionError(option)
# 동일 검사 함수로 실제 스킨 버퍼를 검증한다.
def skinned_glb(case='valid'):
    pos=struct.pack('<9f',0,0,0,1,0,0,0,1,0)
    idx=struct.pack('<3000H',*([0,1,2]*1000))
    ji=bytes([2 if case=='joint_index' else 1,0,0,0]*3)
    integer=case in ('normalized','unnormalized')
    we=bytes([128,127,0,0]*3) if integer else struct.pack('<12f',*([float('nan') if case=='nan_weight' else -0.1 if case=='negative_weight' else 0.2 if case=='weight_sum' else 0.5,0.5,0,0]*3))
    chunks=[pos,idx,ji,we]
    views=[];binary=b''
    for chunk in chunks:
        views.append({'buffer':0,'byteOffset':len(binary),'byteLength':len(chunk)})
        binary+=chunk
    attrs={'POSITION':0,'JOINTS_0':2,'WEIGHTS_0':3}
    if case=='missing_weights': del attrs['WEIGHTS_0']
    model={'asset':{'version':'2.0'},'buffers':[{'byteLength':len(binary)}],
      'bufferViews':views,'accessors':[
        {'bufferView':0,'componentType':5126,'count':3,'type':'VEC3'},
        {'bufferView':1,'componentType':5123,'count':3000,'type':'SCALAR'},
        {'bufferView':2,'componentType':5121,'count':3,'type':'VEC4'},
        {'bufferView':3,'componentType':5121 if integer else 5126,'count':2 if case=='count' else 3,'type':'VEC4','normalized':case=='normalized'}],
      'meshes':[{'primitives':[{'attributes':attrs,'indices':1}]}],
      'nodes':[{'name':'Root','children':[1]},{'name':'Body'},{'mesh':0,'skin':0}],
      'skins':[{'joints':[0,1]}]}
    meta=json.dumps(model).encode();meta+=b' '*((-len(meta))%4);binary+=b'\x00'*((-len(binary))%4)
    return b'glTF'+struct.pack('<III',2,28+len(meta)+len(binary),len(meta))+b'JSON'+meta+struct.pack('<I',len(binary))+b'BIN\x00'+binary
for case in ('valid','normalized'):
    result=inspect_held_animal_glb(skinned_glb(case))
    assert result['jointCount']==2 and result['visualQualityApproved'] is False
for case,reason in [('joint_index','GLB_SKIN_JOINT_INDEX'),('nan_weight','GLB_SKIN_WEIGHT_VALUE'),('negative_weight','GLB_SKIN_WEIGHT_VALUE'),('weight_sum','GLB_SKIN_WEIGHT_SUM'),('missing_weights','GLB_SKIN_ATTRIBUTES'),('count','GLB_SKIN_ACCESSOR_LAYOUT'),('unnormalized','GLB_SKIN_ACCESSOR_LAYOUT')]:
    try: inspect_held_animal_glb(skinned_glb(case))
    except ValueError as e: assert str(e)==reason,(case,e)
    else: raise AssertionError(case)
print('MARE_HELD_ANIMAL_GEOMETRY_FIXTURES=8')
print('MARE_HELD_ANIMAL_SKIN_FIXTURES=9')
data=glb()
digest=hashlib.sha256(data).hexdigest()
proof={'source':'https://github.com/owner/repo/blob/'+'a'*40+'/animal/Goat.glb',
       'license':'CC0-1.0','commercialUseAllowed':True,'bytes':len(data),'triangles':1000,
       'sourceSha256':digest,'originalSha256':digest,
       'pinnedBlobSha':hashlib.sha1(('blob %d\0'%len(data)).encode()+data).hexdigest()}
with tempfile.TemporaryDirectory() as dest:
    target=str(Path(dest)/'goat.glb')
    with patch.object(http.client,'HTTPSConnection') as connection:
        response=connection.return_value.getresponse.return_value
        response.status=200
        response.read.return_value=data
        assert restore_pinned_animal_glb(proof,target)==data
        assert Path(target).read_bytes()==data
        connection.assert_called_once_with('raw.githubusercontent.com',timeout=25)
        assert connection.return_value.request.call_args.args==('GET','/owner/repo/'+'a'*40+'/animal/Goat.glb')
        response.read.assert_called_once_with(len(data)+1)
        for case, expected in [(proof,'HELD_SOURCE_RESTORE_NOT_PINNED_OR_EXISTS')]:
            try: restore_pinned_animal_glb(case,target)
            except ValueError as e: assert str(e)==expected
            else: raise AssertionError('overwrite allowed')
        Path(target).unlink()
        for case,status,body,expected in [
            ({**proof,'source':'https://example.com/Goat.glb'},200,data,'HELD_SOURCE_RESTORE_NOT_PINNED_OR_EXISTS'),
            ({**proof,'license':'CC-BY-4.0'},200,data,'HELD_SOURCE_RESTORE_PROVENANCE'),
            (proof,302,data,'HELD_SOURCE_RESTORE_HTTP'),
            (proof,200,data+b'x','HELD_SOURCE_RESTORE_HASH'),
            (proof,200,b'x'+data[1:],'HELD_SOURCE_RESTORE_HASH'),
            ({**proof,'triangles':999},200,data,'HELD_SOURCE_RESTORE_GEOMETRY')]:
            response.status=status
            response.read.return_value=body
            try: restore_pinned_animal_glb(case,target)
            except ValueError as e: assert str(e)==expected,(expected,e)
            else: raise AssertionError(expected)
            assert not Path(target).exists()
print('MARE_HELD_ANIMAL_RESTORE_FIXTURES=8')
license_text='CC0 1.0 (public domain) — free for any use, commercial or personal, no attribution required.'
url='https://gobkit.com/freebies/animal013/Pigeon.glb'
entry={'name':'Pigeon','format':'glb','url':url,'license':license_text}
def catalog(model, listed=True):
    return {'schemaVersion':2,'glbs':[url] if listed else [],'packs':[{'models':[model]}]}
assert gobkit_animal_sources(catalog(entry),['pigeon','penguin'])=={'pigeon':{'name':'Pigeon','url':url,'license':license_text}}
assert gobkit_animal_sources(catalog(entry,False),['pigeon'])=={}
assert gobkit_animal_sources(catalog(entry),['pigeon'],excluded_urls={url})=={}
alternative='https://gobkit.com/freebies/animal014/Pigeon.glb'
assert gobkit_animal_sources({'schemaVersion':2,'glbs':[url,alternative],'packs':[{'models':[entry,{**entry,'url':alternative}]}]},['pigeon'],excluded_urls={url})['pigeon']['url']==alternative
# 실제 기존 수급 함수의 선택 구간으로 중복 URL 뒤의 다음 후보가 한도를 채우는지 검증한다.
block=next(node for node in ast.walk(tree) if isinstance(node,ast.For) and isinstance(node.iter,ast.BinOp) and ast.unparse(node.iter)=='primary + extra')
with tempfile.TemporaryDirectory() as hold_root:
    hold=str(Path(hold_root)/'Animals')
    ns={'os':os,'hold':hold,'scene_targets':{'same':'Town','next':'Town','third':'Town'},'blocked_paths':set(),'primary':[(False,'pigeon'),(True,'same'),(True,'next')],'extra':[(True,'third')],'catalog':{'pigeon':{'url':url}},'scene_catalog':{'same':{'url':url},'next':{'url':alternative},'third':{'url':'third-url'}},'picks':[],'selected_urls':set(),'remaining':3}
    exec(compile(ast.Module(body=[block],type_ignores=[]),'source-selection','exec'),ns)
    assert ns['picks']==[(False,'pigeon'),(True,'next'),(True,'third')]
    existing=Path(hold_root)/'Town'/'gobkit-free-next.glb'
    existing.parent.mkdir()
    existing.write_bytes(b'existing')
    ns.update(picks=[],selected_urls=set())
    exec(compile(ast.Module(body=[block],type_ignores=[]),'source-selection','exec'),ns)
    assert ns['picks']==[(False,'pigeon'),(True,'third')]
assert gobkit_animal_sources(catalog({**entry,'license':'CC BY'}),['pigeon'])=={}
assert gobkit_animal_sources(catalog({**entry,'name':'Rockhopper Penguin'}),['penguin'])=={}
assert gobkit_animal_sources(catalog({**entry,'url':'https://example.com/Pigeon.glb'}),['pigeon'])=={}
assert gobkit_animal_sources(catalog({**entry,'name':'Sea Otter'}),['sea_otter'])['sea_otter']['url']==url
with patch.object(http.client,'HTTPSConnection') as connection:
    response=connection.return_value.getresponse.return_value
    response.status=200
    response.read.return_value=b'123'
    assert read_gobkit_free('/api/free',3)==b'123'
    response.read.assert_called_once_with(4)
    for path,status,body in [('/api/free',302,b'123'),('/api/free',200,b'1234'),('/redirect',200,b'123')]:
        response.status=status
        response.read.return_value=body
        try: read_gobkit_free(path,3)
        except ValueError: pass
        else: raise AssertionError('unsafe publisher download')
print('MARE_ANIMAL_PUBLISHER_FIXTURES=10')
with tempfile.TemporaryDirectory() as root:
    docs=Path(root)/'docs'
    ports=docs/'ports'
    ports.mkdir(parents=True)
    tick=chr(96)
    (ports/'README.md').write_text('| [A](a.md) | x |\n| [B](b.md) | x |\n',encoding='utf-8')
    (ports/'a.md').write_text('#### '+tick+'a_house_1'+tick+' — house\n- building · 1단계 · size\n#### '+tick+'a_lamp'+tick+' — lamp\n- lamp · 3단계 · size\n',encoding='utf-8')
    (ports/'b.md').write_text('#### '+tick+'b_house_1'+tick+' — house\n- building · 1단계 · size\n',encoding='utf-8')
    (docs/'port_asset_prompts.csv').write_text('port_id,asset_id,tier\na,a_house_1,1\nb,b_plaza,2\nb,a_unrelated,2\n',encoding='utf-8')
    (docs/'battle_backdrops').mkdir()
    (docs/'battle_backdrops'/'backdrop_prompts.csv').write_text('category,asset_id\nfield,field_one\nnaval-near,sea_test_near\nnaval-far,sea_test_far\nnaval-mid,sea_test_mid\n',encoding='utf-8')
    (docs/'battle_backdrops'/'quests.md').write_text('| Test ('+tick+'q_test'+tick+') | field | current site |\n| Sea ('+tick+'q_sea'+tick+') | war_clear | naval/test.md |\n',encoding='utf-8')
    shared=Path(root)/'src'/'ReplicatedStorage'/'Shared'
    shared.mkdir(parents=True)
    (shared/'Pose.luau').write_text('"hair_test"',encoding='utf-8')
    (shared/'NavalBattle.luau').write_text('if opts.isBoss and (id == "kraken" or id == "sea_serpent" or id == "siren") and AssetIds["Monsters/" .. id] then\nelseif opts.bossId == "ghost_ship" then newShip("ship-ghost"',encoding='utf-8')
    (docs/'BOSS_BRIEF.md').write_text('### 8-3. 대상\n| G13 | 돌거인 | 거상 | Monsters/boss_g13.glb | 암벽 |\n| H01 | 크라켄 | 촉수 | Monsters/kraken.glb | 촉수 |\n| H02 | 바다뱀 | 긴 몸 | Monsters/sea_serpent.glb | 비늘 |\n| H03 | 세이렌 | 수생 | Monsters/siren.glb | 꼬리 |\n| H04 | 유령선 | 선박 | Naval/ghost_ship-v5.glb | 돛 |\n| G01 | 거인 | 인간형 | 기존 People 조합 | 체형 |\n### 8-4. 인계\n',encoding='utf-8')
    (docs/'residents').mkdir()
    (docs/'residents'/'jobs.md').write_text('| Sailor ('+tick+'sailor'+tick+') | x |',encoding='utf-8')
    (docs/'residents'/'OUTFIT_SPEC.md').write_text('| korea | x |\n| desert(북아프리카) | x |\n',encoding='utf-8')
    (ports/'CULTURE_SET.md').write_text(''.join('| '+tick+name+tick+' | x |'+chr(10) for name in ('house_1','house_2','house_3','bld_market_stalls','plaza_center','street_lamp','bld_well','bld_mill')),encoding='utf-8')
    (docs/'discoveries').mkdir()
    (docs/'discoveries'/'MISSING.md').write_text('- zoo_otter test',encoding='utf-8')
    seed=[]
    missing=[('example.luau','Monsters/example')]
    hold=Path(root)/'assets'/'inbox-hold'/'Town'
    hold.mkdir(parents=True)
    (hold/'gobkit-free-a_lamp.glb').touch()
    (hold/'gobkit-free-a_lamp.glb.license.json').touch()
    held_people=Path(root)/'assets'/'inbox-hold'/'People'
    held_people.mkdir(parents=True)
    (held_people/'gobkit-free-hair_korea_male.glb').touch()
    status={}
    battle_status={}
    outstanding=scene_source_targets({'Town/a_house_1':{'assetId':'10','assetType':'Model','usePermissionGranted':True},
                                      'Town/b_house_1':{'assetId':'11','assetType':'Image','usePermissionGranted':True},
                                      'Town/korea_house_1':{'assetId':'13','assetType':'Model','usePermissionGranted':True},
                                      'Town/desert_house_1':{'assetId':'14','assetType':'Model','usePermissionGranted':False},
                                      'People/outfit_korea_coat':{'assetId':'17','assetType':'Model','usePermissionGranted':True},
                                      'People/outfit_korea_boot':{'assetId':'18','assetType':'Model','usePermissionGranted':False},
                                      'Naval/ship-ghost':{'assetId':'15','assetType':'Model','usePermissionGranted':True},
                                      'Monsters/siren':{'assetId':'16','assetType':'Model','usePermissionGranted':True},
                                      'Naval/sea_test_far':{'assetId':'12','assetType':'Model','usePermissionGranted':True}},status,battle_status)
    assert status['portCount']==2 and status['planned']==4 and status['registeredModelRights']==1
    assert status['heldUnverified']==1 and status['missingOriginal']==2
    assert status['nativeRuntimeVerified'] is False and status['visualQualityApproved'] is False
    assert status['ports'][0]['stages']['3']=={'planned':1,'registeredModelRights':0}
    assert status['ports'][1]['nextMissing']==[{'assetKey':'Town/b_house_1','tier':1},{'assetKey':'Town/b_plaza','tier':2}]
    assert outstanding['hair_test']=='People' and outstanding['example']=='Monsters'
    assert outstanding['outfit_korea_vest']=='People' and outstanding['outfit_desert_stole']=='People'
    assert outstanding['hair_korea_female_old']=='People' and outstanding['hair_desert_male_child']=='People'
    resident=status['residentAppearance']
    assert resident['refinementCandidateCount']==0
    assert resident['cultureCount']==2 and resident['planned']==38
    assert all(outstanding['outfit_'+culture+'_'+slot+'_'+gender]=='People'
               for culture in ('korea','desert') for slot in ('vest','coat') for gender in ('male','female'))
    assert resident['registeredModelRights']==1 and resident['registrationOrRightsRepair']==1
    assert resident['sourcePresentReviewRequired']==1 and resident['missingOriginal']==35
    assert resident['nativeRuntimeVerified'] is False and resident['visualQualityApproved'] is False
    assert not {'outfit_korea_coat','outfit_korea_boot','hair_korea_male'} & outstanding.keys()
    # 해시가 맞는 기존 머리만 가공 후보로 보고, 완성 원본으로 계산하지 않는다.
    import hashlib, struct
    people=Path(root)/'assets'/'people'
    people.mkdir(parents=True,exist_ok=True)
    source=glb()
    digest=hashlib.sha256(source).hexdigest()
    (people/'hair_low_bun.glb').write_bytes(source)
    (people/'hair_low_bun.glb.license.json').write_text(json.dumps({'license':'CC0-1.0','author':'fixture','source':'fixture','sourceSha256':digest}),encoding='utf-8')
    entry={'assetId':'19','assetType':'Model','usePermissionGranted':True,'license':'CC0-1.0','sourceSha256':digest}
    reuse_status={}
    reuse=scene_source_targets({'People/hair_low_bun':entry},reuse_status,{})
    korea=next(row for row in reuse_status['residentAppearance']['cultures'] if row['culture']=='korea')
    candidate=next(item for item in korea['assets'] if item['assetKey']=='People/hair_korea_female')
    assert candidate['state']=='MISSING_ORIGINAL' and candidate['refinementCandidate']['sourceSha256']==digest
    assert candidate['refinementCandidate']['automaticBindingAllowed'] is False and reuse['hair_korea_female']=='People'
    (people/'hair_low_bun.glb').write_bytes(source+b'x')
    bad={}
    scene_source_targets({'People/hair_low_bun':entry},bad,{})
    assert bad['residentAppearance']['refinementCandidateCount']==0
    # 인입 원본은 논리 착용 슬롯 수와 분리하며 수염·장신구를 포함한다.
    names=['acc_korea_gat','hair_beard_long','outfit_korea_vest_male','acc_missing','acc_wrong_ref']
    for name in names:
        if name != 'acc_missing':
            (people/(name+'.glb')).write_bytes(source)
    (shared/'Pose.luau').write_text('"hair_test" "hair_beard_long" "acc_korea_gat" "acc_missing"',encoding='utf-8')
    (shared/'AssetIds.luau').write_text('["People/acc_korea_gat"] = 22,\n["People/acc_wrong_ref"] = 24,',encoding='utf-8')
    imported={'/Vibe2Transfer/inbox/People/'+name+'.glb':{'kind':'People','file':name+'.glb',
              'status':'pending_model_proof','sha256':digest} for name in names}
    (Path(root)/'assets'/'dropbox-imported.json').write_text(json.dumps({'files':imported}),encoding='utf-8')
    (Path(root)/'assets-refined-pending.json').write_text(json.dumps({'assets':{'People/hair_beard_long':{
        'registrationStatus':'REGISTERED_PRIVATE_RUNTIME_QA_PENDING','assetType':'Model',
        'parentSha256':digest,'activeBinding':False,'usePermissionGranted':True,'assetId':'21'}}}),encoding='utf-8')
    binding_status={}
    remaining=scene_source_targets({
        'People/acc_korea_gat':{'assetId':'22','assetType':'Model','usePermissionGranted':True},
        'People/acc_wrong_ref':{'assetId':'23','assetType':'Model','usePermissionGranted':True}},binding_status,{})
    binding=binding_status['residentAppearance']['importedOriginalBinding']
    assert binding['scanState']=='STATIC_LEDGER_SCAN' and binding['sourceCount']==5
    assert binding['withoutVerifiedStaticBinding']==4
    by_key={row['assetKey']:row['state'] for row in binding['assets']}
    assert by_key=={'People/acc_korea_gat':'STATIC_ID_LINKED_RUNTIME_PENDING',
                    'People/hair_beard_long':'PRIVATE_REGISTERED_UNBOUND',
                    'People/outfit_korea_vest_male':'SOURCE_PRESENT_REVIEW_REQUIRED',
                    'People/acc_missing':'SOURCE_MISSING_OR_MOVED',
                    'People/acc_wrong_ref':'REGISTRATION_OR_BINDING_REPAIR'}
    assert binding['sourceBytesVerified'] is False and binding['nativeRuntimeVerified'] is False
    assert binding['nextActions']['PRIVATE_RUNTIME_AND_MOBILE_QA']==1
    # 제작 증빙은 원본과 동일한 해시일 때만 재사용한다. 실착용 상태는 승격하지 않는다.
    resident_file=people/'outfit_korea_vest_male.glb'
    local_proof={'license':'PROJECT_ORIGINAL_ART','source':'owner-directed-original-resident-appearance',
        'ownerDirective':'2026-11-30','projectOriginal':True,'bytes':len(source),'sourceSha256':digest,
        'sourceGitBlobSha1':hashlib.sha1(('blob %d\0'%len(source)).encode()+source).hexdigest(),
        'localChecks':{'glbRoundTrip':'PASS','finiteVertices':'PASS','actualStudioR15Fit':'UNVERIFIED'}}
    resident_proof=people/'outfit_korea_vest_male.glb.license.json'
    resident_proof.write_text(json.dumps({'sha256':digest,'dropboxOriginalProof':local_proof}),encoding='utf-8')
    synced={}
    scene_source_targets({},synced,{})
    row=next(x for x in synced['residentAppearance']['importedOriginalBinding']['assets'] if x['assetKey']=='People/outfit_korea_vest_male')
    assert row['sourceBytesVerified'] and row['productionChecksPassed']==['finiteVertices','glbRoundTrip']
    assert row['recordedPendingChecks']==['actualStudioR15Fit']
    assert row['nextAction']=='REUSE_PRODUCTION_CHECKS_REVIEW_REMAINING_ONLY'
    assert row['state']=='SOURCE_PRESENT_REVIEW_REQUIRED'
    resident_file.write_bytes(source+b'x')
    stale={}
    scene_source_targets({},stale,{})
    row=next(x for x in stale['residentAppearance']['importedOriginalBinding']['assets'] if x['assetKey']=='People/outfit_korea_vest_male')
    assert not row['sourceBytesVerified'] and not row['productionChecksPassed']
    assert row['nextAction']=='RECONCILE_SOURCE_EVIDENCE'
    resident_file.write_bytes(source)
    assert 'hair_beard_long' not in remaining and 'acc_missing' in remaining
    assert binding_status['residentAppearance']['planned']==38
    assert outstanding['sailor_work']=='Motion' and outstanding['otter_rig']=='Rig'
    motion=status['motionImplementation']
    assert motion['nativeRuntimeVerified'] is False
    assert motion['residentWorkTargets']==['Motion/sailor_work']
    assert next(row for row in motion['animals'] if row['species']=='otter')['assets'][0]['state']=='MISSING_ORIGINAL'
    assert next(row for row in motion['animals'] if row['species']=='siren')['assets'][0]['state']=='SOURCE_INSPECTION_PENDING'
    assert 'siren_rig' not in outstanding
    common=status['cultureCommon']
    assert common['cultureCount']==2 and common['planned']==16 and common['registeredModelRights']==1
    assert common['missingOriginal']==15 and common['heldUnverified']==0
    assert 'korea_house_1' not in outstanding and outstanding['desert_house_1']=='Town'
    assert outstanding['korea_bld_mill']=='Town' and outstanding['desert_plaza_center']=='Town'
    assert common['nativeRuntimeVerified'] is False and common['visualQualityApproved'] is False
    assert {k:v for k,v in outstanding.items() if v in ('Town','Naval','Terrain') and not k.startswith(('korea_','desert_'))}=={'a_lamp':'Town','b_house_1':'Town','b_plaza':'Town','field_one':'Terrain','sea_test_near':'Naval','sea_test_mid':'Naval'}
    boss=battle_status['bossImplementation']
    assert boss['plannedBosses']==6 and len(boss['runtimeModelReferences'])==4
    assert boss['candidateKeysUnconfirmed']==1 and boss['combinationReviewRequired']==1
    assert outstanding['kraken']=='Monsters' and outstanding['sea_serpent']=='Monsters'
    assert 'siren' not in outstanding and 'ship-ghost' not in outstanding and 'boss_g13' not in outstanding
    assert boss['bosses'][4]['assetKey']=='Naval/ship-ghost'
    assert boss['nativeRuntimeVerified'] is False and boss['visualQualityApproved'] is False
    assert battle_status['seaCount']==1 and battle_status['siteCount']==1 and battle_status['questBriefCount']==2
    assert battle_status['planned']==4 and battle_status['registeredModelRights']==1 and battle_status['missingOriginal']==3
    assert battle_status['seas'][0]['layers']['far']['state']=='REGISTERED_MODEL_RIGHTS'
    assert battle_status['sites'][0]['siteId']=='one'
    assert battle_status['quests'][0]['route']=='CURRENT_EXPLORATION_SITE'
    assert battle_status['quests'][1]['explicitSeaCandidates']==['test']
    assert battle_status['nativeRuntimeVerified'] is False and battle_status['quests'][1]['runtimeRouteVerified'] is False
    # 문화권 공용 자산은 정확한 등록 원본을 가공 후보로만 사용한다.
    (docs/'residents'/'OUTFIT_SPEC.md').write_text('| britain | x |'+chr(10)+'| creole | x |'+chr(10),encoding='utf-8')
    town=Path(root)/'assets'/'town'
    town.mkdir(parents=True,exist_ok=True)
    (town/'london_house_1.glb').write_bytes(source)
    (town/'london_house_1.glb.license.json').write_text(json.dumps({'license':'CC0-1.0','author':'fixture','source':'fixture','sourceSha256':digest}),encoding='utf-8')
    common_reuse_status={}
    common_outstanding=scene_source_targets({'Town/london_house_1':entry},common_reuse_status,{})
    common_report=common_reuse_status['cultureCommon']
    candidate=next(item for row in common_report['cultures'] for item in row['assets'] if item['assetKey']=='Town/britain_house_1')
    assert common_report['refinementCandidateCount']==1 and common_report['registeredModelRights']==0
    assert candidate['state']=='MISSING_ORIGINAL' and candidate['refinementCandidate']['sourceAssetKey']=='Town/london_house_1'
    assert candidate['refinementCandidate']['sourceSha256']==digest and candidate['refinementCandidate']['automaticBindingAllowed'] is False
    assert common_outstanding['britain_house_1']=='Town' and 'creole_house_1' in common_outstanding
    (town/'london_house_1.glb').write_bytes(source+b'x')
    bad_common={}
    scene_source_targets({'Town/london_house_1':entry},bad_common,{})
    assert bad_common['cultureCommon']['refinementCandidateCount']==0
print('MARE_PORT_BRIEF_COVERAGE_FIXTURES=7')
print('MARE_BATTLE_BRIEF_COVERAGE_FIXTURES=7')
`;
  const output=execFileSync('python3',['-c',script],{encoding:'utf8',timeout:15000});
  assert.match(output,/MARE_HELD_ANIMAL_GEOMETRY_FIXTURES=8/);
  assert.match(output,/MARE_HELD_ANIMAL_RESTORE_FIXTURES=8/);
  assert.match(output,/MARE_ANIMAL_PUBLISHER_FIXTURES=10/);
  assert.match(output,/MARE_PORT_BRIEF_COVERAGE_FIXTURES=7/);
  assert.match(output,/MARE_BATTLE_BRIEF_COVERAGE_FIXTURES=7/);
});

test('Mare Quaternius donkey is an immutable CC0 source-derived static model, not fake rig motion',()=>{
  const root='roblox-games/mare-essentia/assets/animals/';
  const obj=fs.readFileSync(root+'donkey-source.obj');
  const mtl=fs.readFileSync(root+'donkey-source.mtl');
  const glb=fs.readFileSync(root+'donkey.glb');
  const gitSha=bytes=>createHash('sha1').update('blob '+bytes.length+'\0').update(bytes).digest('hex');
  assert.equal(gitSha(obj),'31869de9664710b0b035b4441cab17cacf6e3925');
  assert.equal(gitSha(mtl),'8637f52251852454564167b8e71839108fa1b5b7');
  assert.equal(gitSha(glb),'408de349a14a3d270441fc61033f09646cdca866');
  assert.equal([...obj.toString('utf8').matchAll(/^v /gm)].length,1002);
  assert.equal([...obj.toString('utf8').matchAll(/^f /gm)].length,1022);
  assert.equal([...mtl.toString('utf8').matchAll(/^newmtl /gm)].length,8);
  assert.equal(glb.readUInt32LE(0),0x46546c67);
  assert.equal(glb.readUInt32LE(4),2);
  assert.equal(glb.readUInt32LE(8),glb.length);
  assert.equal(glb.readUInt32LE(16),0x4e4f534a);
  const gltf=JSON.parse(glb.subarray(20,20+glb.readUInt32LE(12)).toString('utf8'));
  assert.equal(gltf.asset.version,'2.0');
  assert.equal(gltf.meshes.length,1);
  assert.equal(gltf.meshes[0].primitives.length,8);
  assert.equal(gltf.materials.length,8);
  assert.equal(gltf.meshes[0].primitives.reduce((sum,p)=>sum+gltf.accessors[p.attributes.POSITION].count,0),6000);
  assert.equal(gltf.animations?.length||0,0);
  const seed=JSON.parse(fs.readFileSync('roblox-games/mare-essentia/assets-wanted.seed.json','utf8'));
  const animals=seed.find(x=>x.id==='mare-farm-animals');
  assert.ok(animals.sourceReady.includes('donkey'));
  assert.ok(animals.animationPending.includes('donkey'));
  assert.equal(animals.actualStudioAnimationVerified,false);
  assert.equal(animals.autoBindWithoutRuntimeProof,false);
});

// [실제 가축 골격 QA] 정적 Quaternius 원본은 보존하고 스킨 가중치와 전신 관절 클립을 검증한다.
test('Mare donkey rig candidate keeps original geometry and has real skinned joint animations',()=>{
  const root='roblox-games/mare-essentia/assets/animals/';
  const original=fs.readFileSync(root+'donkey.glb');
  const rig=fs.readFileSync(root+'donkey-rig.glb');
  const read=bytes=>JSON.parse(bytes.subarray(20,20+bytes.readUInt32LE(12)).toString('utf8'));
  const src=read(original),doc=read(rig);
  assert.equal(rig.subarray(0,4).toString('ascii'),'glTF');
  assert.equal(rig.readUInt32LE(8),rig.length);
  assert.equal(doc.meshes.length,src.meshes.length);
  assert.deepEqual(doc.materials,src.materials,'original eight Quaternius materials preserved');
  assert.deepEqual(doc.meshes[0].primitives.map(p=>p.material),src.meshes[0].primitives.map(p=>p.material));
  assert.equal(doc.skins.length,1);
  assert.equal(doc.skins[0].joints.length,12);
  assert.ok(doc.nodes.some(n=>n.name==='front_left_knee'));
  assert.ok(doc.nodes.some(n=>n.name==='rear_right_knee'));
  assert.ok(doc.nodes.some(n=>n.name==='donkey_neck'));
  assert.ok(doc.nodes.some(n=>n.name==='donkey_tail'));
  for(const prim of doc.meshes[0].primitives){
    assert.ok(Number.isInteger(prim.attributes.JOINTS_0));
    assert.ok(Number.isInteger(prim.attributes.WEIGHTS_0));
    const pos=doc.accessors[prim.attributes.POSITION];
    assert.equal(doc.accessors[prim.attributes.JOINTS_0].count,pos.count);
    assert.equal(doc.accessors[prim.attributes.WEIGHTS_0].count,pos.count);
  }
  // GLB BIN 청크 헤더는 JSON 끝에 위치한다. 길이/타입 8바이트 뒤부터 실제 메시 데이터다.
  const staticBin=20+original.readUInt32LE(12);
  const rigBin=20+rig.readUInt32LE(12);
  assert.equal(original.readUInt32LE(staticBin+4),0x004e4942);
  assert.equal(rig.readUInt32LE(rigBin+4),0x004e4942);
  const originalLen=original.readUInt32LE(staticBin);
  const rigLen=rig.readUInt32LE(rigBin);
  assert.ok(originalLen>0&&rigLen>=originalLen);
  assert.equal(staticBin+8+originalLen,original.length);
  assert.equal(rigBin+8+rigLen,rig.length);
  // 전체 바이너리를 바이트 단위 비교하되 실패 시 거대한 배열 차이를 생성하지 않는다.
  assert.ok(rig.subarray(rigBin+8,rigBin+8+originalLen).equals(original.subarray(staticBin+8,staticBin+8+originalLen)),'original mesh BIN must be bit-identical');
  assert.deepEqual(doc.animations.map(a=>a.name),['idle','walk','trot','graze','drink','shake']);
  assert.ok(doc.animations.every(a=>a.channels.length>=11));
  assert.match(fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8'),/await prepareDonkeyRig\(\)/);
  const license=JSON.parse(fs.readFileSync(root+'donkey-rig.glb.license.json','utf8'));
  assert.equal(license.license,'CC0-1.0');
  assert.equal(license.sourceGitBlobSha1,'408de349a14a3d270441fc61033f09646cdca866');
  assert.equal(license.runtimeVerified,false,'new asset cannot auto-replace existing donkey without Roblox visual QA');
});

test('Mare resident gender garment variants require registered loaded models and preserve common assets',()=>{
  const pose=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Pose.luau','utf8');
  assert.ok(pose.includes('local variant = alt .. "_" .. gender'));
  assert.ok(pose.includes('if AssetIds["People/" .. variant] and residentWearableReady(loaded) then alt = variant end'));
  const wearable=pose.split('local function residentWearableReady(candidate)')[1].split('\nend')[0];
  assert.match(wearable,/if not candidate or not candidate:IsA\("Model"\) then return false end/);
  assert.match(wearable,/if count > 12 then return false end/);
  assert.match(wearable,/part\.Transparency < 0\.95 and part\.LocalTransparencyModifier < 0\.95 then visible = true/);
  // [주민 착용] 기존 가시성 조건과 신규 경계·배율 조건을 모두 유지한다.
  assert.match(wearable,/if not visible then return false end/);
  assert.match(wearable,/local _, ext = candidate:GetBoundingBox\(\)\s*local scale = candidate:GetScale\(\)/);
  assert.match(wearable,/return ext\.X >= 0\.01 and ext\.Y >= 0\.01 and ext\.Z >= 0\.01\s*and ext\.X < math\.huge and ext\.Y < math\.huge and ext\.Z < math\.huge\s*and scale > 0 and scale < math\.huge/);
  assert.ok(pose.includes('local common = string.gsub(assetName, "_female$", "")'));
  for(const slot of ['belt','cuff','boot'])assert.ok(pose.includes('local '+slot+' = npcOutfit and baseSlot == "outfit_'+slot+'"'));
  assert.ok(pose.includes('if AssetIds["People/" .. selected[1]] and residentWearableReady(loaded) then'));
});

// [주민 정면] 얼굴 표면은 머리의 원본 데칼 면을 따라야 한다. 몸통 축으로 반대쪽에 덧그리지 않는다.
test('Mare R15 faces use their native head front and stationary villagers greet nearby players',()=>{
  const pose=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Pose.luau','utf8');
  const port=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortScene.luau','utf8');
  assert.match(pose,/for _, child in head:GetChildren\(\) do\s*if child:IsA\("Decal"\) and child.Face == Enum.NormalId.Front then/);
  assert.match(pose,/if child ~= decal and child:IsA\("Decal"\) and child.Face == Enum.NormalId.Front then\s*child.Transparency = 1/);
  assert.match(pose,/decal\.Face = Enum\.NormalId\.Front/);
  assert.doesNotMatch(pose,/head\.CFrame:VectorToObjectSpace\(root\.CFrame\.LookVector\)/);
  // [입체 얼굴] 주민의 FaceControls가 있는 경우 원본 메시를 보존하고 평면 데칼을 추가하지 않는다.
  assert.match(pose,/pcall\(drawFace, headPart, citizenCloth and headPart:FindFirstChildWhichIsA\("FaceControls", true\) ~= nil\)/);
  const face = pose.split('local function drawFace(head, nativeFace)')[1];
  assert.ok(face,'native and classic face selection required');
  assert.match(face,/if nativeFace then\s*for _, child in head:GetChildren\(\) do\s*if child:IsA\("Decal"\) and child\.Face == Enum\.NormalId\.Front then\s*child\.Transparency = 1\s*end\s*end\s*head:SetAttribute\("NpcFaceMode", "native_dynamic"\)\s*return\s*end/);
  assert.match(face,/decal\.Texture = "rbxasset:\/\/textures\/face\.png"[\s\S]*?head:SetAttribute\("NpcFaceMode", "classic_decal"\)/);
  assert.match(port,/local guestRoot = character and character:FindFirstChild\("HumanoidRootPart"\)/);
  assert.match(port,/elseif guestRoot then guestRoot\.Position elseif cam then cam\.CFrame\.Position else nil/);
  assert.match(port,/local nearGuest = flat\.Magnitude > 1 and flat\.Magnitude < 26/);
  assert.match(port,/local canFaceGuest = w\.kind == "talk" or w\.kind == "stall" or w\.kind == "look" or w\.kind == nil/);
  assert.match(port,/if nearGuest and canFaceGuest and \(not partner or flat\.Magnitude < 12\) then/);
  assert.match(port,/target, direction = 1, flat/);
  assert.match(port,/w\.model:PivotTo\(CFrame\.new\(pos \+ Vector3\.new\(0, bob, 0\)\) \* CFrame\.Angles\(0, yaw, 0\) \* rot\)/);
});

// [탐험 전투] 기존 판정·무기 목록은 보존하고, 화면 이동·두 무기·이미지 가독성을 검증한다.
test('Mare field charge, noncombat party, two-weapon quick swap and approved skill art stay coherent',()=>{
  const field=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/FieldScene.luau','utf8');
  const weapons=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Weapons.luau','utf8');
  const assets=JSON.parse(fs.readFileSync('roblox-games/mare-essentia/assets-registered.json','utf8')).assets;
  assert.ok(field.includes('e.chargeTarget = e.model:GetPivot().Position + to.Unit * reach'));
  assert.ok(field.includes('desired = remaining.Unit * math.min(48, remaining.Magnitude / math.max(dtc, 0.016))'));
  assert.ok(!field.includes('e.model:PivotTo(e.model:GetPivot() + to.Unit * step)'),'no one-frame enemy charge teleport');
  assert.ok(field.includes('math.min(e.ac.def.speed * 0.8, flat.Magnitude / math.max(dtc, 0.016))'),'enemy speed respects frame lag');
  assert.doesNotMatch(field,/pcall\(Pose\.createR15, folder, pos0|a\.focus = tgt|root0\.CFrame \* CFrame\.new\(if a\.slot/,'solo combat must not spawn or command companion combat actors');
  assert.match(field,/local party = if type\(opts\.allies\) == "table" then opts\.allies else \{\}/);
  assert.match(field,/for _, member in party do\s*if count >= 2 then break end/);
  assert.match(field,/status:SetAttribute\("CompanionId", member\.id\)\s*status:SetAttribute\("CombatEnabled", false\)/);
  assert.ok(field.includes('wbtn:SetAttribute("WeaponChoiceCount", 2)'));
  assert.ok(field.includes('wpn, reserveWeapon = reserveWeapon, wpn'));
  assert.ok(weapons.includes('function Weapons.cycle('),'all historical weapon definitions remain available');
  for(const key of ['Menu/cc0_glove','Menu/cc0_shield2','Menu/cc0_axe','Menu/cc0_sword']){
    assert.equal(assets[key]?.assetType,'Image',key);
    assert.equal(assets[key]?.usePermissionGranted,true,key);
  }
  assert.ok(field.includes('local dodgeIcon = if AssetIds["Menu/field_dodge"] then addIcon(b, "Menu/field_dodge")'));
  assert.ok(field.includes('else addIcon(b, "Menu/chart_compass")'),'registered dodge art has safe compass fallback');
  assert.ok(field.includes('img.ScaleType = Enum.ScaleType.Fit'));
  // 아이콘 전용 버튼은 원화의 중앙 배치·잘림 방지를 위해 별도 크기를 사용한다.
  assert.ok(field.includes('img.Position = UDim2.fromScale(0.5, if iconOnly then 0.5 else 0.385)'));
  assert.ok(field.includes('img.Size = UDim2.fromScale(if iconOnly then 0.88 else (if painted then 0.83 else 0.79),'));
});

// [탐험 안정성] 지역별 무리/지역 실물 배경, 검증된 무기, 동료 접지, 철수 중단을 기존 경로에서 검증한다.
test('Mare exploration preserves combat rules while preserving noncombat party and containing cancelled scene builds',()=>{
  const field=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/FieldScene.luau','utf8');
  const client=fs.readFileSync('roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau','utf8');
  const pose=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Pose.luau','utf8');
  const reg=field.match(/local REGION_ENCOUNTERS = \{([\s\S]*?)\n\}/);
  assert.ok(reg,'existing 21 cultures have encounter placements');
  for(const region of ['iberia','italy','france','britain','hanse','nordic','brick','stone','med','ottoman','desert','swahili','malabar','japan','china','seasia','tropic','colonial','creole','pacific','wafrica']){
    assert.match(reg[1],new RegExp('\\b'+region+'\\s*='),region+' region');
  }
  assert.match(field,/FieldEncounterPattern/);
  for(const habitat of ['coast','forest','ruins','highland','desert','plains','mine']){
    assert.match(field,new RegExp('\\b'+habitat+'\\s*=\\s*\\{ Vector2\\.new'),habitat+' enemy habitat');
  }
  assert.match(field,/local enemyCount, bossCount = AC\.fieldEnemyCounts\(danger0\)/);
  const actionCombat=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/ActionCombat.luau','utf8');
  assert.match(actionCombat,/return math\.clamp\(20 \+ \(danger - 1\) \* 6, 20, 100 - bossCount\), bossCount/);
  assert.doesNotMatch(field,/local pos0 = Vector3\.new\(footX|pcall\(Pose\.createR15, folder, pos0/,'no combat companion spawn in solo field');
  assert.match(field,/local companionRows: \{ any \} = \{\}/);
  assert.match(pose,/function Pose\.createR15\(parent, bottomPosition,/);
  assert.match(field,/status:SetAttribute\("CombatEnabled", false\)/);
  assert.match(field,/ui\.portrait = opts\.allyPortraits and opts\.allyPortraits\[member\.id\]/);
  assert.match(field,/local visualTreeCount = treeCount/);
  assert.match(field,/local visualRockCount = rockCount/);
  assert.match(field,/local hillCount = if Pose\.visualTier\(\) <= 2 then 16 else 28/);
  assert.match(pose,/local visualTier = if UserInputService\.TouchEnabled then 2 else 3/,'mobile starts at the reduced measured-quality tier');
  assert.match(pose,/function Pose\.visualTier\(\)\s+return visualTier\s+end/,'scene reads the shared quality tier');
  assert.match(pose,/if fpsTime >= 2 then[\s\S]*?visualTier, stableSamples = Pose\.nextVisualTier\(visualTier, mobileDetailFps, stableSamples\)/,'real frame sampling drives shared quality');
  // [집안별 무기] 임의 전체 순환이 아닌 최초 선택 무기 두 개만 실제 교체한다.
  assert.match(field,/wbtn:SetAttribute\("WeaponChoiceCount", 2\)/);
  assert.match(field,/wbtn:SetAttribute\("WeaponPrimaryId", wpn\.id\)/);
  assert.match(field,/wbtn:SetAttribute\("WeaponSecondaryId", reserveWeapon\.id\)/);
  assert.match(field,/wpn, reserveWeapon = reserveWeapon, wpn/);
  assert.doesNotMatch(field,/chooseBtn\.Name = "FieldWeaponSelect"/);
  assert.match(field,/FieldScene\.equipFieldWeapon\(player\.Character, wpn, nil, nil, rank\)/);
  assert.match(field,/wpn, reserveWeapon = reserveWeapon, wpn[\s\S]*?local rank = practice and practice\.rank or 1[\s\S]*?FieldScene\.equipFieldWeapon\(player\.Character, wpn, nil, nil, rank\)/);
  assert.match(field,/if finished or not folder\.Parent then return \{ finish = finish, cancelled = true \} end/);
  assert.match(field,/local created, model = pcall\(Pose\.createR15, folder, pos,/);
  assert.match(client,/startOk and type\(startResult\) == "table" and startResult\.cancelled == true/);
  assert.match(client,/workspace:SetAttribute\("FieldEntryStage", "CANCELLED"\)/);
});

// [탐험 재진입] 스킬 E/조사 T, 명시적 귀환, 반원형 모바일 UI, 희귀 단서·보상 보안 회귀.
test('Mare field skill cannot accidentally complete exploration and region cards use canonical discovery',()=>{
  const field=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/FieldScene.luau','utf8');
  const game=fs.readFileSync('roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau','utf8');
  const view=fs.readFileSync('roblox-games/mare-essentia/src/ServerScriptService/Services/View.luau','utf8');
  const discovery=fs.readFileSync('roblox-games/mare-essentia/src/ServerScriptService/Services/Discovery.luau','utf8');
  const assets=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/AssetIds.luau','utf8');
  assert.match(field,/pp\.KeyboardKeyCode = Enum\.KeyCode\.T/);
  assert.match(field,/cluePrompt\.KeyboardKeyCode = Enum\.KeyCode\.T/);
  assert.doesNotMatch(field,/input\.KeyCode == Enum\.KeyCode\.E then/);
  assert.match(field,/input\.KeyCode == Enum\.KeyCode\.F then/);
  assert.match(field,/input\.KeyCode == Enum\.KeyCode\.R then/);
  assert.match(field,/input\.KeyCode == Enum\.KeyCode\.G then/);
  assert.doesNotMatch(field,/task\.delay\(0\.8,\s*function\(\)\s*finish\("clear"\)/);
  assert.match(field,/completeBtn\.Name = "FieldComplete"/);
  assert.match(field,/if not finished and found >= nodeCount then finish\("clear"\) end/);
  // 조사 전에는 귀환 버튼을 숨기고, 완료 팝업이 뜰 때만 활성화한다.
  assert.match(field,/completeBtn\.Visible = false/);
  assert.match(field,/completeBtn\.Visible, completeReopen\.Visible = true, true/);
  assert.match(field,/if not finished and found >= nodeCount then completePopup\.Visible = true end/);
  assert.match(field,/completeBtn\.Activated:Connect\(function\(\)\s*if not finished and found >= nodeCount then finish\("clear"\) end/);
  assert.match(field,/FieldExitReason/);
  assert.match(field,/local function castEffect\(sk, name, ch, hp0, supportRole\)\s*-- .*?\n\s*local now = os\.clock\(\)/);
  assert.match(field,/castEffect\(sk, card\.name, ch, hp0\)/);
  assert.match(field,/castEffect\(id, member\.name, ctx\.ch, ctx\.root, member\.role\)/);
  assert.match(field,/pl\.buffUntil = now \+ 8/);
  // [자동 5타 강타] 수동 스킬 버튼이 아닌 기본 공격·회피 전용 입력과 자동 강타 경로를 검사한다.
  assert.match(field,/pl\.autoHeavyFire == pl\.autoNormalHits/);
  assert.match(field,/ch:GetAttribute\("FieldAutoSkillPending"\)/);
  assert.match(field,/mark == pl\.autoNormalHits/);
  assert.match(field,/equipped\.heavy, equipped\.sweep = true, false/);
  assert.match(field,/if useMove\("heavy"\) then/);
  assert.match(field,/bindPress\(attackBtn, useAttack\)/);
  assert.match(field,/hit\.Size = attackBtn\.Size \+ UDim2\.fromOffset\(20, 20\)/);
  assert.match(field,/b\.Name = "FieldDodge"/);
  assert.match(field,/bindPress\(b, function\(\) useMove\("dodge"\) end\)/);
  assert.match(field,/attackBtn\.Position\.X\.Offset - 146/);
  assert.match(field,/local dodgeIcon = if AssetIds\["Menu\/field_dodge"\] then addIcon\(b, "Menu\/field_dodge"\)/);
  assert.doesNotMatch(field,/slotPos\("heavy"\), skillSize/);
  assert.match(field,/local observedCardId = if found > 0 then opts\.fieldCheckpoint\.cardId else nil/);
  const observedAt=field.indexOf('local observedCardId = if found > 0');
  const finishAt=field.indexOf('local function finish(result, linkedSiteId)');
  assert.ok(observedAt>=0 && finishAt>observedAt, 'restore observed card before defining linked-map completion');
  assert.match(field,/local recorded = not opts\.onCheckpoint or opts\.onCheckpoint\(i, recordCard\)/);
  assert.match(field,/pcall\(opts\.onFinish, result, observedCardId, earnedPractice, fieldStreakResult, linkedSiteId\)/);
  // 연결맵 인수를 추가해도 숙련·연타·발견 보상은 기존 서버 정산을 거친다.
  assert.match(game,/onFinish = function\(result, observedCardId, gainedPractice, streakRecord, linkedSiteId\)/);
  assert.match(game,/committed = call\("FieldPracticeCommit", \{ siteId = s\.id, runId = fieldRunId, hits = gainedPractice or \{\}/);
  assert.match(game,/local settled = call\("Explore", \{ siteId = s\.id, observedCardId = observedCardId, fieldCheckpoint = true, runId = fieldRunId \}\)/);
  assert.match(game,/if allowed and committed and committed\.ok and settled and settled\.ok and view and view\.player and view\.player\.portId == s\.portId then/);
  assert.match(game,/if site\.id == linkedSiteId and site\.portId == s\.portId and site\.unlocked and site\.left > 0 then destination = site; break end/);
  assert.match(game,/H\.startField\(destination\)/);
  assert.match(field,/for _, id in \(opts\.observableCards or \{\}\) do/);
  assert.match(field,/local targetCard = if #availableCards > 0 then KnowledgeCards\.ById/);
  assert.match(field,/if special and rareTrace then/);
  assert.match(field,/for clueIndex = 1, 2 do/);
  assert.match(field,/FieldRareTraceFound/);
  assert.match(field,/FieldEvidence/);
  assert.match(field,/local template = animalShelf:FindFirstChild\(species\)\s*if AssetIds\["Animals\/" \.\. species\] and template and template:IsA\("Model"\) then\s*table.insert\(available, species\)/);
  assert.match(field,/if #available == 0 then return end/);
  assert.match(field,/local species = available\[wildlifeRng:NextInteger\(1, #available\)\]/);
  assert.match(field,/local model = placeModel\(folder, "Animals", species, pos, visual.size, false, Color3.fromRGB\(table.unpack\(visual.coats\[coatIndex\]\)\)\)/);
  assert.match(field,/AssetIds\["CardArt\/" \.\. targetCard\.id\]/);
  assert.match(assets,/Animals\/elephant/);
  assert.match(assets,/Animals\/llama/);
  assert.match(view,/observableCards = observableCards/);
  assert.match(view,/not S\.Discovery\.cardBlockReason\(state, D\.Cards\.ById\[cardId\]\)/);
  assert.match(game,/observableCards = s\.observableCards/);
  assert.match(game,/observedCardId = observedCardId/);
  assert.match(discovery,/table\.find\(remaining, observedId\)/);
  assert.match(discovery,/baseCard\.field == observedCard\.field and baseCard\.rarity == observedCard\.rarity/);
  assert.match(discovery,/local chance = math\.min\(0\.95, 0\.55 \+ D\.Careers\.discoverBonus\(lv\) \+ S\.Perk\.discoverBonus\(state, field\)\)/);
});

// [집안·첫 화면] 기존 State.origin을 직접 연결하고, 시작 메뉴는 큰 글씨/큰 터치 영역을 유지한다.
test('Mare selected family shows and equips its original historical weapon with readable title actions',()=>{
  const weapons=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Weapons.luau','utf8');
  const ui=fs.readFileSync('roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau','utf8');
  const field=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/FieldScene.luau','utf8');
  const state=fs.readFileSync('roblox-games/mare-essentia/src/ServerScriptService/Services/State.luau','utf8');
  const view=fs.readFileSync('roblox-games/mare-essentia/src/ServerScriptService/Services/View.luau','utf8');
  assert.match(weapons,/function Weapons\.originWeapon\(originId: string\?, year: number\?\): Weapon/);
  for(const origin of ['farmer','noble','merchant','sailor','soldier','scholar','cook','doctor','craftsman','clergy'])
    assert.match(weapons,new RegExp('\\b'+origin+'\\s*=\\s*"'),origin);
  assert.match(weapons,/originId == "soldier" and \(year or 1517\) >= 1680/);
  assert.match(state,/origin = if originId and D\.Specialties\.OriginById\[originId\] then originId else nil/);
  assert.match(view,/view\.captain\.origin = og and \{ id = og\.id/);
  assert.match(ui,/weapon = Weapons\.originWeapon\(view and view\.captain and view\.captain\.origin and view\.captain\.origin\.id,/);
  assert.match(field,/local wpn = Weapons\.get\(opts\.weapon or workspace:GetAttribute\("DevWeapon"\) or "sword"\)/);
  assert.match(ui,/n3\.Name = "OriginStartingWeapon"/);
  assert.match(ui,/local originWeapon = Weapons\.originWeapon\(o\.id, chosenYear\)/);
  assert.match(ui,/ogl\.CellSize = UDim2\.new\(0\.5, -4, 0, 120\)/);
  assert.match(ui,/first|intro|menu/i);
  assert.match(ui,/titlePanel\.Size = UDim2\.new\(0\.58, 0, 1, -28\)/,'single-start-screen title selection stays within viewport');
  assert.match(ui,/lim\.MaxSize = Vector2\.new\(720, 9999\)/);
  const primary=ui.split('local go = mkButton(footer,\n\t\tif not H.titleOriginReady')[1].split('-- 선택 항목을 바꿔')[0];
  assert.match(primary,/UDim2\.new\(1, -16, 0, 48\)/,'main start button retains a 48px touch height');
  assert.match(primary,/go\.TextSize = (?:2[0-9]|[3-9][0-9])/,'main start button stays legible');
  assert.match(primary,/go\.Name = "TitlePrimaryAction"\s*go\.Position = UDim2\.fromOffset\(8, 29\)/);
  assert.match(primary,/H\.titleConfirmRestart = true[\s\S]*H\.startNewGame\(\)/);
  assert.match(ui,/H\.titleSetupOpen = false -- 이어하기와 새 항해 준비를 같은 화면에서 펼친다/);
  assert.match(ui,/elseif view then "⚓ 새 항해 출항" else "⚓ 출항하기"/);
  assert.match(ui,/footer\.Parent = titlePanel[\s\S]*titleScroll\.Size = UDim2\.new\(1, -8, 1, -100\)/);
});

test('Mare existing Quaternius outfit originals remain source-verifiable without claiming native animation QA',()=> {
  const root='roblox-games/mare-essentia/';
  // [원본] inbox 대기 후보가 아니라 기존 등록 폴더 assets/people의 실제 GLB 30종이 정본이다.
  const base=root+'assets/people/';
  const names=['male_peasant_body','male_peasant_legs','female_peasant_body','female_peasant_legs',
    'male_ranger_body','male_ranger_legs','female_ranger_body','female_ranger_legs',
    'male_peasant_arms','male_peasant_feet','female_peasant_arms','female_peasant_feet',
    'male_ranger_arms','male_ranger_feet_boots','female_ranger_arms','female_ranger_feet',
    'male_ranger_acc_pauldron','female_ranger_acc_pauldrons',
    'male_ranger_head_hood','female_ranger_head_hood','hair_buns','hair_buzzed','hair_buzzedfemale','hair_long','hair_simpleparted','hair_beard',
    'head_f','head_m','rig_f','rig_m'];
  assert.equal(names.length,30);
  const ui=fs.readFileSync(root+'src/StarterPlayer/Game.client.luau','utf8');
  const server=fs.readFileSync(root+'src/ServerScriptService/Core.server.luau','utf8');
  const state=fs.readFileSync(root+'src/ServerScriptService/Services/State.luau','utf8');
  const sources=fs.readFileSync(root+'assets/SOURCES.md','utf8');
  const registry=JSON.parse(fs.readFileSync(root+'assets-registered.json','utf8')).assets;
  assert.match(ui,/local chosenYear = 1517/);
  assert.doesNotMatch(ui,/1492년 ★추천/);
  assert.match(server,/local START_YEARS = \{ \[1517\] = true/);
  assert.doesNotMatch(server,/\[1492\] = true/);
  assert.match(state,/num\(saved.startYear, 1700, 1500, 1800\)/);
  const knownGitOriginals={
    male_peasant_body:'a016a5c5299a72a40d8158020af3de2e3a64b756',
    female_peasant_body:'664e12d423af7ed48fd9f13c8ddd7692ee4e7fc0',
    male_ranger_body:'ba6b58700f7884ff51ddf440e1ac88e6cb482399',
    rig_f:'76b719a25720db940354aa8bd6ac934bd05a6f63',
    rig_m:'5fee12260a48d30532c26e01183fc5411cf83ae2',
  };
  for(const name of names){
    const glb=fs.readFileSync(base+name+'.glb');
    assert.equal(glb.readUInt32LE(0),0x46546c67,name+' GLB magic');
    assert.equal(glb.readUInt32LE(4),2,name+' glTF version');
    assert.equal(glb.readUInt32LE(8),glb.length,name+' glTF length');
    assert.ok(sources.includes('| \x60people/\x60 | '+name+'.glb | Quaternius · CC0-1.0 | https://quaternius.com/packs/'),name+' original provenance');
    const expected=knownGitOriginals[name];
    if(expected){
      const sha=createHash('sha1').update('blob '+glb.length).update(Buffer.from([0])).update(glb).digest('hex');
      assert.equal(sha,expected,name+' original Git SHA');
    }
    const row=registry['People/'+name];
    if(name.startsWith('rig_')){
      assert.equal(row,undefined,name+' unverified base rig must not be registered');
    }else{
      assert.equal(row?.source,base+name+'.glb');
      assert.equal(row?.license,'CC0-1.0');
      assert.equal(row?.assetType,'Model');
      assert.equal(row?.usePermissionGranted,true);
    }
  }
  // [별도 평가] 실물 파일·라이선스·등록 사실은 실제 R15 애니메이션 검증과 다른 증거다.
  assert.doesNotMatch(sources,/NATIVE_R15_ANIMATION_QA_VERIFIED=PASS/);
});

test('Mare naval encounter keeps card duel exclusive to the dedicated tavern flow', () => {
  const client=fs.readFileSync('roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau','utf8');
  const naval=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/NavalBattle.luau','utf8');
  const server=fs.readFileSync('roblox-games/mare-essentia/src/ServerScriptService/Services/Battle.luau','utf8');
  const seaMarker=client.indexOf('-- 해전을 했다면 전투 기록을 3D 장면으로 보여 준다');
  const seaStart=client.indexOf('NavalBattle.play({',seaMarker);
  const seaEnd=client.indexOf('\n\t\t\tonDone = function(',seaStart);
  assert.ok(seaMarker>=0 && seaStart>seaMarker && seaEnd>seaStart,'sea battle call is present');
  const seaOptions=client.slice(seaStart,seaEnd);
  assert.doesNotMatch(seaOptions,/\bcard\s*=|onCards\s*=|cardEffects\s*=|\bdeck\s*=/,'no duel UI or card chips in real naval battle');
  assert.match(seaOptions,/sim = if lb\.pending then lb\.sim else nil/,'real-time naval simulation remains');
  assert.match(seaOptions,/onResult = function/,'server naval result validation remains');
  assert.match(naval,/if not opts\.cardOnly then opts\.card = nil end/,'naval scene rejects legacy duel metadata');
  const tavernStart=client.indexOf('local function playCardOnly(');
  const tavernEnd=client.indexOf('local function startPractice()',tavernStart);
  assert.ok(tavernStart>=0 && tavernEnd>tavernStart,'separate card duel entry is present');
  const tavern=client.slice(tavernStart,tavernEnd);
  assert.match(tavern,/cardOnly = true/);
  assert.match(tavern,/card = cardCfg or/);
  assert.match(tavern,/onCards = function/);
  assert.match(server,/-- 해상전은 카드 대결 없이 원래 전투 판정을 따른다/);
  // [잘못된 안내 회귀] 도감이 해전 승패를 카드 대결로 설명하지 않는다.
  assert.match(client,/주점 카드 대결 도감/);
  assert.match(client,/해적과의 해전 승패는 함선 조종·포격·접현 전투로 결정돼요/);
  assert.doesNotMatch(client,/해적과 싸우면 카드 대결로 승패가 갈려요|카드에서 이기면 전체 승리예요/);
});

// [해전 시각 품질 회귀] 기존 포격·접현 판정은 그대로 두고 장면 연출만 정교하게 바꾼다.
test('Mare naval cinematic VFX keeps server outcome and mobile emission budgets', () => {
  const battle=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/NavalBattle.luau','utf8');
  assert.match(battle,/local MOBILE_VFX = game:GetService\("UserInputService"\)\.TouchEnabled/);
  assert.match(battle,/local rangeRing = \{ segments = \{\}, radials = \{\}, angles = \{\}, volleyUntil = 0, impactUntil = 0, hitUntil = 0, fade = 1 \}/,'range remains a segmented outline with newer impact radar states, not a solid sea disk');
  assert.match(battle,/local segmentLength = 2 \* math\.pi \* cannon\.range \/ count/,'radius must reuse existing gun range');
  assert.doesNotMatch(battle,/rangeRing\.(?:Transparency|CFrame|Color|Size)\s*=/,'obsolete solid cylinder range must stay removed');
  assert.match(battle,/FX\.projectile\(ball, nc, style\)/,'the existing cannon routine gets culture-stage trails');
  assert.doesNotMatch(battle,/local boom = part\(folder|local flash = part\(folder/,'cartoon light balls must not mask cannon bursts');
  assert.match(battle,/function FX\.flame\(pos, scale, profile\)[\s\S]*?FX\.burst\(/,'sinking flames use profile-based particles');

  assert.match(battle,/trail\.Attachment0, trail\.Attachment1 = a0, a1/,'trajectory has a continuous trail');
  assert.match(battle,/local angle = u \* math\.pi\s+local bpos = from:Lerp\(to, u\) \+ Vector3\.new\(0, math\.sin\(angle\) \* nc\.arc, 0\)/,'actual ballistic arc remains consistent');
  assert.match(battle,/local velocity = flightDelta \+ Vector3\.new\(0, math\.cos\(angle\) \* nc\.arc \* math\.pi, 0\)/,'projectile orientation follows the same arc');
  assert.doesNotMatch(battle,/shadow\.CFrame/,'removed fake water shadow does not obstruct projectile');
  assert.match(battle,/function FX\.shipFire\(sh, key, hp, now\)/,'ship damage keeps attached flames/smoke');
  const shipFire=battle.slice(battle.indexOf('function FX.shipFire('),battle.indexOf('function FX.boarding()'));
  assert.match(shipFire,/local root = sh\.model\.PrimaryPart or sh\.model:FindFirstChildWhichIsA\("BasePart", true\)/);
  assert.match(shipFire,/local rootFrame = root\.CFrame/);
  assert.match(shipFire,/vent\.Position = rootFrame:PointToObjectSpace\(origin\)\s+vent\.Parent = root/,'damage fire follows actual moving ships');
  assert.match(shipFire,/local fire = emitterOn\(vent,/);
  assert.match(shipFire,/local soot = emitterOn\(vent,/);
  assert.match(shipFire,/local severity = math\.clamp\(\(0\.62 - hp\) \/ 0\.62, 0, 1\)/);
  assert.match(shipFire,/local sootRate = math\.floor\(severity \* \(if \(Pose\.visualTier\(\) <= 2\) then 10 else \(7 \+ stage \* 3\)\)\)/);
  assert.match(shipFire,/local fireRate = if hp < 0\.42 then math\.floor\(\(0\.42 - hp\) \* \(if \(Pose\.visualTier\(\) <= 2\) then 46 else \(38 \+ stage \* 9\)\)\) else 0/,'unchanged hull fraction and emission budget');
  assert.match(shipFire,/local sootEnabled, fireEnabled = sootRate > 0, fireRate > 0/);
  assert.match(shipFire,/if vent\.fire\.Rate ~= fireRate then vent\.fire\.Rate = fireRate end/);
  assert.match(shipFire,/if vent\.soot\.Rate ~= sootRate then vent\.soot\.Rate = sootRate end/);
  assert.match(shipFire,/if vent\.fire\.Enabled ~= fireEnabled then vent\.fire\.Enabled = fireEnabled end/,'damage-driven fire emitter must actually ignite');
  assert.match(shipFire,/if vent\.soot\.Enabled ~= sootEnabled then vent\.soot\.Enabled = sootEnabled end/,'damage smoke must actually turn on');
  assert.doesNotMatch(battle,/FX\.boardingCrewSpawned = true/,'real boarding must not spawn floating R15 character puppets');
  assert.match(battle,/if opts\.card then\s+task\.spawn\(function\(\)/,'card-only battle keeps its original crew actors');
  assert.match(battle,/for i = 1, \(if MOBILE_VFX then 2 else 4\) do/,'card-only mobile crew remains bounded');
  assert.match(battle,/function FX\.boarding\(\)/);
  assert.match(battle,/FX\.boardZoom \+=/,'boarding cinematic transitions smoothly');
  assert.match(battle,/local cameraFov = \(if opts\.cardOnly then \(if MOBILE_VFX then 73 else 75\) else \(if MOBILE_VFX then 69 else 71\)\) - kick \* 0\.6 \+ math\.min\(shake, 2\.5\) \* 2 \+ \(me\.speed \/ myTop\) \* 5 \+ killZoom - FX\.boardZoom \* \(17 \+ math\.clamp\(me\.fx\.stage or 2, 1, 6\) \* 0\.6\)/,'boarding zoom stays tier-scaled while mobile and desktop preserve independent camera limits');
  assert.match(battle,/if cam\.FieldOfView ~= cameraFov then cam\.FieldOfView = cameraFov end/);
  assert.match(battle,/for i = 1, \(if \(Pose\.visualTier\(\) <= 2\) then 1 elseif stage <= 2 then 1 elseif stage <= 4 then 2 else 3\) do/,'mobile deck fires stay capped and desktop ship tiers scale');
  assert.match(battle,/if MOBILE_VFX then 28 else 40/,'mobile range outline has bounded parts');
  assert.match(battle,/local inRange = d < cannon\.range/,'live gun-fire range is unchanged');
  assert.match(battle,/rtDamage\(false, base \* acc\)/,'existing damage authority is unchanged');
  assert.match(battle,/local r2 = Combat\.board\(fa, fb, seed\)/,'boarding resolution is unchanged');
});

// [해상전투 8가지 수정] 조향·상단폰트·실제 포각·레이더·해안·백병전·선저·대형 이펙트를 보존한다.
test('Mare naval steering, smooth hulls, aiming and battle presentation stay consistent', () => {
  const base='roblox-games/mare-essentia/';
  const battle=fs.readFileSync(base+'src/ReplicatedStorage/Shared/NavalBattle.luau','utf8');
  const hull=fs.readFileSync('tools/mare-essentia-ship-v5.py','utf8');
  const assetIds=fs.readFileSync(base+'src/ReplicatedStorage/Shared/AssetIds.luau','utf8');
  // 스틱 +X, 키보드 D는 우현. 좌측 -X, A는 좌현. 중앙 데드존은 그대로.
  assert.ok(battle.includes('steerDir = if math.abs(nx) < 0.12 then 0 else nx'));
  assert.ok(battle.includes('steerDir = -1 -- [좌현 조향]'));
  assert.ok(battle.includes('elseif i.KeyCode == Enum.KeyCode.D or i.KeyCode == Enum.KeyCode.Right then\n\t\t\tsteerDir = 1'));
  assert.ok(battle.includes('me.theta += steerDir * turnSign * (if now < skillUntil.evade then 2.6 else 1.5) * dt'));
  assert.ok(battle.includes('local turnSign = if rightTurn:Dot(cam.CFrame.RightVector) < -0.05 then -1 else 1'));
  assert.match(battle,/l\.TextStrokeTransparency = 1 -- \[해전 글씨\]/,'main text is clean; tiny contextual combat badges can retain contrast outlines');
  assert.ok(battle.includes('f.Visible = star or battleViewport.X >= 720'));
  assert.ok(battle.includes('skip = mkBtn("건너뛰기", UDim2.new(0, 12, 0, if battleViewport.X < MobileUI.CompanionNarrowWidth then MobileUI.CompanionNarrowTop - 46 else MobileUI.CompanionTop - 48)'));
  assert.ok(battle.includes('local coasts = {'));
  for(const id of ['cliff-rock','tropical-palm-tall','ruins-pillar-decorated','north-pine-fall','egypt-obelisk']){
    assert.ok(assetIds.includes('"Terrain/'+id+'"'),'battle coast must use a registered mesh: '+id);
  }
  assert.ok(battle.includes('AssetIds["Terrain/" .. spec[1]]'));
  assert.ok(battle.includes('node.CanCollide, node.CanTouch, node.CanQuery = false, false, false'));
  assert.match(battle,/local broadside = if dd > 0\.1 then math\.abs\(heading:Cross\(direction\.Unit\)\.Y\) else 0/);
  assert.match(battle,/local enemyBearing = if dd > 0\.1 then math\.atan2\(direction\.Z, direction\.X\) else me\.theta\s*local turnLeft = \(enemyBearing \+ math\.pi \/ 2 - me\.theta \+ math\.pi\) % \(math\.pi \* 2\) - math\.pi\s*local turnRight = \(enemyBearing - math\.pi \/ 2 - me\.theta \+ math\.pi\) % \(math\.pi \* 2\) - math\.pi\s*local turnNeeded = if math\.abs\(turnRight\) < math\.abs\(turnLeft\) then turnRight else turnLeft/);
  assert.ok(battle.includes('local aligned = broadside > 0.5'),'gun-angle display cannot redefine existing fire rule');
  assert.ok(battle.includes('local scanAngle = (now * 2.45) % tau'));
  assert.ok(battle.includes('sweep.Width0, sweep.Width1 = 0.035'));
  assert.ok(battle.includes('if trailAngle < 1.45'));
  assert.ok(battle.includes('nextSmoke = now + 0.18'));
  assert.ok(battle.includes('n = if MOBILE_VFX then 5 else 11'));
  assert.ok(battle.includes('s0 = 3.8 + k * 2, s1 = 11 + k * 9'),'sinking smoke scales with progress but avoids obscuring the hull');
  assert.ok(battle.includes('FX.flame(ORIGIN + sunk.pos + Vector3.new(0, 6 - k * 8, 0), 4.8, sunk.fx)'));
  assert.ok(battle.includes('Sfx.play("sfx_naval_splash"'));
  assert.ok(battle.includes('Sfx.play("sfx_naval_wood"'));
  assert.ok(battle.includes('local realHulls = if string.find(asset'));
  assert.ok(hull.includes('def hull_cross(self,q,level):'));
  assert.ok(hull.includes("if self.form in ('flat','turtle','war')"));
  assert.ok(hull.includes("elif self.form in ('deep','tall','battleship')"));
  assert.ok(hull.includes("elif self.form in ('slim','low','outrigger')"));
  assert.ok(hull.includes('N=36 if self.mobile else 56'),'mobile ships keep actual curved longitudinal hull sections');
  // 선측 기준 60° 이내, 사거리 1배 유지. 실제 피해량은 원래 서버 계산 담당.
  const aligned=(heading,target)=>Math.abs(Math.sin(target-heading))>0.5;
  assert.equal(aligned(0,Math.PI/2),true);
  assert.equal(aligned(0,Math.PI/2+0.7),true);
  assert.equal(aligned(0,0),false);
  assert.equal(aligned(0,Math.PI),false);
});

// [해전 화면 검증] 기존 해전 코드의 화면 방향 조향·8개 해역·폰 UI·포각·탐지광·침몰 효과와 규칙 불변을 검증한다.
test('Mare naval steering, sixteen regional coasts, dynamic weather, mobile HUD, aiming and radar share one battle flow', () => {
  const src=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/NavalBattle.luau','utf8');
  assert.match(src,/steerDir = if math\.abs\(nx\) < 0\.12 then 0 else nx/);
  assert.match(src,/local turnSign = if rightTurn:Dot\(cam\.CFrame\.RightVector\) < -0\.05 then -1 else 1/);
  assert.match(src,/me\.theta \+= steerDir \* turnSign \*/);
  assert.match(src,/adviceLine\.Visible = true/);
  assert.match(src,/adviceLine\.AnchorPoint = Vector2\.new\(0\.5, 0\)/);
  assert.match(src,/adviceLine\.Position = UDim2\.fromScale\(0\.5, 0\.62\)/);
  assert.match(src,/adviceLine\.Size = UDim2\.fromOffset\(math\.min\(304, math\.floor\(width \* 0\.47\)\), MobileUI\.CompanionPortraitHeight\)/);
  assert.match(src,/gui:GetPropertyChangedSignal\("AbsoluteSize"\):Connect\(layoutAdvice\)/);
  assert.match(src,/local top = if width < MobileUI\.CompanionNarrowWidth then MobileUI\.CompanionNarrowTop else MobileUI\.CompanionTop/);
  assert.match(src,/gui:GetPropertyChangedSignal\("AbsoluteSize"\):Connect\(layoutAdvice\)/);
  assert.match(src,/adviceLine\.TextSize = if battleViewport\.X < 480 then 12 else 13/);
  assert.match(src,/if battleViewport\.X < 720 then 173 else 122/);
  assert.match(src,/tactic\.AnchorPoint = Vector2\.new\(0\.5, 0\)/);
  assert.match(src,/tactic\.Position = UDim2\.new\(0\.5, 0, 0, 4\)/);
  assert.match(src,/tactic\.Size = UDim2\.fromOffset\(math\.min\(320, math\.floor\(battleViewport\.X \* \(if battleViewport\.X < 480 then 0\.54 elseif battleViewport\.X < 720 then 0\.46 else 0\.34\)\) - 36\), 30\)/);
  assert.match(src,/tactic\.TextSize = if battleViewport\.X < 480 then 18 else 22/);
  assert.match(src,/tactic\.TextScaled = false/,'mobile HUD must retain readable fixed-size type');
  assert.match(src,/l\.TextStrokeTransparency = 1/);
  for(const key of ['east-bamboo-grove','greek-ruins-a','haunted-pine-crooked','cliff-waterfall-rock']){
    assert.ok(src.includes('"'+key+'",'),key+' has a registered-region background binding');
  }
  // [16해역 회귀] 지역 풀을 유지하고 시간·날씨·모바일 예산은 전투 판정과 분리한다.
  const sceneIds=[...src.matchAll(/\{ id="([a-z_]+)", name="[^"]+", water=Color3\.fromRGB/g)].map(m=>m[1]);
  assert.deepEqual(sceneIds,[
    'caribbean','atlantic_storm','mediterranean','japan','china','indian_monsoon','north_sea','arctic',
    'cape','volcanic','tropical','ghost','harbor','strait','gold_coast','moonlight'
  ]);
  assert.match(src,/local coastIndex = regions\[sceneSeed % #regions \+ 1\]/);
  assert.match(src,/folder:SetAttribute\("NavalEnvironmentCount", #coasts\)/);
  assert.match(src,/folder:SetAttribute\("NavalTimePhase", phase\)/);
  // 실제 야간 촬영에서 선체가 거의 검게 보인 회귀: 최초 진입과 시간 갱신 모두 같은 야간 광량.
  for (const value of ['Color3.fromRGB(205, 216, 232)','Color3.fromRGB(185, 199, 218)','math.max(savedLighting.exposure, 1.55)']) {
    assert.equal(src.split(value).length-1,2,'night entry and time cycle share light floor');
  }
  assert.ok(src.includes('colorGrade.Brightness = 0.20 - 0.175 * daylight'));
  assert.ok(src.includes('lighting.Ambient, lighting.ExposureCompensation = savedLighting.indoorAmbient, savedLighting.exposure'));
  const mobileSteps=JSON.parse(fs.readFileSync('roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-qa-click.json','utf8'));
  assert.ok(mobileSteps.some(x=>x.code?.includes('UI_MOBILE_PORTRAIT_FIT_SIMULATED')&&x.code.includes('math.floor(safe.Y)-16')));
  assert.ok(mobileSteps.some(x=>x.code?.includes('MOBILE_SIMULATION_PANEL_CLIPPED')&&x.code.includes('main.AbsolutePosition-gui.AbsolutePosition')));
  const mobileSetup=mobileSteps.find(x=>x.code?.includes('UI_MOBILE_PORTRAIT_FIT_SIMULATED')).code;
  const fitExpression=mobileSetup.match(/local h=([^;]+?) local w=([^;]+?) assert\(w>=280 and h>w/);
  assert.ok(fitExpression,'actual portrait size formula');
  const fit=new Function('safe','const math=Math; const h='+fitExpression[1].replaceAll('math.','Math.')+'; const w='+fitExpression[2].replaceAll('math.','Math.')+'; return {w,h};');
  for(const [X,Y] of [[1048.80005,322],[832,384],[320,402],[420,475],[800,580],[800,740]]){
    const {w,h}=fit({X,Y});
    assert.ok(w>=280&&w<h&&w+16<=X&&h+16<=Y,`${X}x${Y}: ${w}x${h}`);
  }
  assert.deepEqual(fit({X:1048.80005,Y:322}),{w:280,h:306});
  for(const safe of [{X:290,Y:580},{X:1048,Y:296}]){
    const {w,h}=fit(safe);
    assert.ok(w<280||h<=w,'unusable view remains rejected');
  }
  assert.match(src,/folder:SetAttribute\("NavalWeatherMode", mode\)/);
  assert.match(src,/local portLat, portLon = tonumber\(opts\.portLat\), tonumber\(opts\.portLon\)/);
  assert.match(src,/for i = 1, \(if MOBILE_VFX then 12 else 20\) do/,'foam attachments remain bounded on mobile and desktop');
  assert.match(src,/for index, spec in coast\.props do\s*if not MOBILE_VFX or index <= 3 then table\.insert\(shoreModels, spec\) end/,'mobile mid-shore cap remains three');
  assert.match(src,/for index, spec in depthCoast do\s*if \(not MOBILE_VFX or index <= 1\) and AssetIds\["Terrain\/" \.\. spec\[1\]\] then\s*table\.insert\(shoreModels, spec\)/,'mobile far-shore cap is one registered model');
  assert.match(src,/folder\.Destroying:Connect\(function\(\)[\s\S]*?colorGrade:Destroy\(\)/);
  const client=fs.readFileSync('roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau','utf8');
  assert.match(client,/portLat = view\.player and PortData\.Ports\[view\.player\.portId\]/);
  assert.match(client,/portLon = view\.player and PortData\.Ports\[view\.player\.portId\]/);
  assert.match(src,/local steerCue = if turnNeeded >= 0 then "우현으로 조타" else "좌현으로 조타"/);
  assert.match(src,/if not inRange then "적선에 접근" elseif not aligned then steerCue else ""/);
  assert.match(src,/local scanAngle = \(now \* 2\.45\) % tau/);
  assert.match(src,/if trailAngle < 1\.45/);
  assert.match(src,/s0 = scale \* 1\.95/);
  assert.match(src,/s1 = 10\.0 \+ stage \* 1\.15/);
  assert.match(src,/if inRange and side > 0\.5 and now >= nextMeFire then/);
  assert.match(src,/local r2 = Combat\.board\(fa, fb, seed\)/);
  assert.doesNotMatch(src,/FX\.boardingCrewSpawned = true/);
});

// [모바일 해전 안전 영역·카드 습득] 스튜디오 실제 화면 검사의 별도 전제조건을 정적 좌표·코드로 검증한다.
test('Mare naval touch controls avoid HUD overlap and card acquisition never forces a modal reveal',()=>{
  const root='roblox-games/mare-essentia/src/';
  const battle=fs.readFileSync(root+'ReplicatedStorage/Shared/NavalBattle.luau','utf8');
  const game=fs.readFileSync(root+'StarterPlayer/Game.client.luau','utf8');
  for(const token of [
    'local skip = mkBtn("건너뛰기", UDim2.new(0, 12, 0, if battleViewport.X < MobileUI.CompanionNarrowWidth then MobileUI.CompanionNarrowTop - 46 else MobileUI.CompanionTop - 48)',
    'UDim2.fromOffset(if battleViewport.X < 480 then 56 else 76, 44)',
    'sailLabel.Position = UDim2.new(0.5, 0, 0, 63)',
    'wind.Position = UDim2.new(0.5, 0, 0, 38)',
    'f.Visible = star or battleViewport.X >= 720',
    'navalHitCue.Visible = false',
    'navalHitCue.Name = "NavalHitStreak"',
    'navalHitCue.AnchorPoint = Vector2.new(0.5, 0.5)',
    'navalHitCue.Position = UDim2.fromScale(0.5, 0.27)',
    'navalHitCue.Size = UDim2.new(0.82, 0, 0, math.min(112, math.floor(battleViewport.Y * 0.18)))',
    'navalHitCue.Font = Enum.Font.Bangers',
    'navalHitCue.BackgroundTransparency = 1',
    'navalHitCue.Active = false',
    'navalHitCueScale.Scale = if milestone then 1.20 else 1.13',
    'local centerY = if battleViewport.Y < 480 then 0.43 else (if milestone then 0.245 else 0.27)',
    'popText(string.format("포격 %d연타!", navalHitStreak), accent, navalHitStreak % 5 == 0, true)',
    'skillPop = popText',
    'navalHitStreak = if nowHit - navalHitAt <= 3.2 then navalHitStreak + 1 else 1',
    'navalCue.fade:Play()',
    'subtitle.Visible = opts.cardOnly or battleViewport.X >= 1000',
    'tactic.Position = UDim2.new(0.5, 0, 0, 4)',
    'tactic.TextSize = if battleViewport.X < 480 then 18 else 22',
    'tactic.Active = false',
    'math.min(320, math.floor(battleViewport.X * (if battleViewport.X < 480 then 0.54 elseif battleViewport.X < 720 then 0.46 else 0.34)) - 36)',
    'panel.Position = UDim2.new(1, -16, 0, if battleViewport.X < 480 then 120 elseif battleViewport.X < 720 then 173 else 122)',
    'local availableHeight = if battleViewport.X < 480 then math.max(34, battleViewport.Y - 482)',
    'sk.x = -72',
    'sk.y = if i == 1 then -218 else -140',
    'if compact then MobileUI.AttackCompact elseif MOBILE_VFX then MobileUI.AttackNormal',
    'if compact then MobileUI.DodgeCompact elseif MOBILE_VFX then MobileUI.DodgeNormal',
    'local size = if compact then MobileUI.AuxCompact elseif MOBILE_VFX then MobileUI.AuxNormal',
    'stickBase.Position = UDim2.new(0, if width > height and width >= MobileUI.CompanionNarrowWidth and height - 18 - stickBase.Size.Y.Offset < top + MobileUI.CompanionPortraitHeight then 220 else 18, 1, -18)',
    'stickBase.Size = UDim2.fromOffset(if MOBILE_VFX then (if battleViewport.Y < MobileUI.ShortHeight then MobileUI.MapSmall else MobileUI.MapNormal) else 122',
    'distLabel.Visible = not opts.cardOnly and battleViewport.X >= 720',
    'skip.Size = if compactCards then UDim2.fromOffset(96, 40) else UDim2.fromOffset(112, 44)',
    'local panel = Instance.new("ScrollingFrame")',
    'panel.CanvasSize = UDim2.fromOffset(0, entriesHeight)',
    'panel.Visible = battleViewport.Y >= 380 and (battleViewport.X >= 720 or battleViewport.Y >= 520)',
    'math.min(entriesHeight, availableHeight)',
    'reloadBack.Visible = not opts.cardOnly',
    'local compactReload = battleViewport.X < 720 or battleViewport.Y < 420',
    'reloadBack.Parent = if compactReload then skillBtn.fire else gui',
    'reloadBack.Position = if compactReload then UDim2.new(0.5, 0, 0, 2)',
    'reloadBack.Size = if compactReload then UDim2.new(1, -12, 0, 15)',
    'local reloadCaption = if not inRange then "사거리 밖"',
    'if reloadText.Text ~= reloadCaption then reloadText.Text = reloadCaption end',
  ]) assert.ok(battle.includes(token),'missing mobile-safe naval HUD binding: '+token);
  const intersects=(a,b)=>a.x<b.x+b.w && b.x<a.x+a.w && a.y<b.y+b.h && b.y<a.y+a.h;
  assert.doesNotMatch(battle,/navalHitCue\.Position = UDim2\.fromOffset|navalHitCueStroke|NavalBattleAnnouncement/,'left announcement panels must not return');
  // [휴대전화 세로] 이미 병합된 공통 규격을 읽어 독립적인 터치 크기와 겹침을 검사한다.
  const spec=fs.readFileSync(root+'ReplicatedStorage/Shared/MobileUI.luau','utf8');
  const metric=key=>{const match=spec.match(new RegExp('\\b'+key+'\\s*=\\s*(\\d+)')); assert.ok(match,key); return Number(match[1]);};
  for(const key of ['MapSmall','MapNormal','AuxCompact','AttackCompact','DodgeCompact']) assert.ok(metric(key)>=44,key);
  assert.ok(metric('AuxCompact')<=metric('DodgeCompact') && metric('DodgeCompact')<=metric('AttackCompact'));
  // 기존 24개 가로 화면: 오른쪽 포격 중심의 삼각형과 왼손 조타를 검사한다.
  assert.ok(battle.includes('MOBILE_VFX and battleViewport.X >= 520 and battleViewport.X > battleViewport.Y'));
  assert.ok(battle.includes('sk.x = if i == 1 then -24 - attack / 2 else -24 - attack - gap - special / 2'));
  assert.ok(battle.includes('sk.y = if i == 1 then -24 - attack / 2 else -24 - aux - gap - special / 2'));
  assert.ok(battle.includes('local right = if thumbLandscape then -24 - MobileUI.AttackNormal - MobileUI.Gap * 2 else -24'));
  assert.ok(battle.includes('stickBase.Position = UDim2.new(0, 18, 1, -18)'));
  assert.ok(battle.includes('portrait.Position = if lowLandscape then UDim2.fromOffset(if index == 1 then 16 else 48 + (index - 2) * 48, 92)'));
  assert.ok(battle.includes('skip.Position = UDim2.fromOffset(if lowLandscape then 148 else 94, 92)'));
  assert.ok(battle.includes('distLabel.Position = UDim2.new(0.5, 0, 1, if thumbLandscape then -28 else -36)'));
  for(const w of [520,560,640,720,832,1024]) for(const h of [240,320,384,420]){
    const attack=metric('AttackNormal'), special=metric('DodgeNormal'), aux=metric('AuxNormal'), gap=metric('Gap')*2;
    const low=h<metric('ShortHeight'), st=metric(low?'MapSmall':'MapNormal');
    const fire={x:w-24-attack,y:h-24-attack,w:attack,h:attack};
    const skill={x:fire.x-gap-special,y:h-24-aux-gap-special,w:special,h:special};
    const speed={x:fire.x-gap-aux,y:h-24-aux,w:aux,h:aux};
    const stick={x:18,y:h-18-st,w:st,h:st};
    const aw=Math.min(304,Math.max(120,w-368)), ay=h-(h<420?100:136);
    const advice={x:(w-aw)/2-38,y:ay,w:aw+38,h:metric('CompanionPortraitHeight')};
    const boxes=[fire,skill,speed,stick,advice];
    if(low) boxes.push({x:16,y:92,w:28,h:34},{x:48,y:92,w:44,h:44},{x:96,y:92,w:44,h:44},{x:148,y:92,w:76,h:44});
    if(w>=720){
      const dw=Math.min(340,Math.max(180,w-(low?480:440)));
      boxes.push({x:(w-dw)/2,y:h-50,w:dw,h:22});
    }
    if(h>=380&&w>=720) boxes.push({x:w-206,y:122,w:190,h:Math.max(54,h-330)});
    for(const box of boxes) assert.ok(box.x>=0&&box.y>=0&&box.x+box.w<=w&&box.y+box.h<=h,'landscape bounds '+w+'x'+h);
    for(let i=0;i<boxes.length;i++) for(let j=i+1;j<boxes.length;j++) assert.ok(!intersects(boxes[i],boxes[j]),'landscape overlap '+w+'x'+h+' '+JSON.stringify([boxes[i],boxes[j]]));
    assert.ok(fire.x-(skill.x+skill.w)>=gap && fire.x-(speed.x+speed.w)>=gap && speed.y-(skill.y+skill.h)>=gap);
    const centerDistance=(a,b)=>Math.hypot(a.x+a.w/2-b.x-b.w/2,a.y+a.h/2-b.y-b.h/2);
    assert.ok(centerDistance(fire,skill)<=100 && centerDistance(fire,speed)<=100,'thumb travel');
  }

  for(const w of [320,360,390,430]) for(const h of [520,560,640,844,932]) for(const entries of [1,4,12]){
    const st=metric(h<metric('ShortHeight')?'MapSmall':'MapNormal'), aux=metric('AuxCompact'), atk=metric('AttackCompact'), dodge=metric('DodgeCompact');
    const stick={x:18,y:h-18-st,w:st,h:st};
    const speed={x:w-24-aux,y:h-24-aux,w:aux,h:aux};
    const fire={x:w-72-atk/2,y:h-218-atk/2,w:atk,h:atk};
    const special={x:w-72-dodge/2,y:h-140-dodge/2,w:dodge,h:dodge};
    const skip={x:12,y:metric('CompanionNarrowTop')-46,w:56,h:44};
    const guideWidth=Math.min(320,Math.floor(w*0.54)-36);
    const tactic={x:(w-guideWidth)/2,y:4,w:guideWidth,h:30};
    const hullLeft={x:16,y:12,w:w*0.23,h:44},hullRight={x:w-16-w*0.23,y:12,w:w*0.23,h:44};
    const weather={x:(w-120)/2,y:38,w:120,h:28};
    const fleetLeft={x:16,y:66,w:96,h:46},fleetRight={x:w-112,y:66,w:96,h:46};
    const wind={x:(w-Math.max(80,w-240))/2,y:63,w:Math.max(80,w-240),h:20};
    const reload={x:fire.x+6,y:fire.y+2,w:fire.w-12,h:15};
    const panel={x:w-182,y:120,w:166,h:Math.min(24+entries*30,Math.max(34,h-482))};
    const cueWidth=w*0.82*1.20, cueHeight=Math.min(112,Math.floor(h*0.18))*1.20;
    for(const y of [0.20,0.245,0.27]){
      const cue={x:(w-cueWidth)/2,y:h*y-cueHeight/2,w:cueWidth,h:cueHeight};
      assert.ok(cue.x>=0&&cue.y>=0&&cue.x+cue.w<=w&&cue.y+cue.h<=h,'central transient cue stays inside screen');
    }
    for(const box of [stick,speed,fire,special,skip,panel,tactic,reload]) assert.ok(box.x>=0&&box.y>=0&&box.x+box.w<=w&&box.y+box.h<=h,'control bounds '+w+'x'+h);
    assert.ok(reload.x>=fire.x&&reload.x+reload.w<=fire.x+fire.w&&reload.y>=fire.y&&reload.y+reload.h<=fire.y+fire.h,'reload gauge must stay inside fire button');
    assert.ok(fire.y-(panel.y+panel.h)>=10,'scrolling panel must leave at least 10px before fire button');
    for(const [left,right] of [[stick,speed],[stick,fire],[stick,special],[speed,fire],[speed,special],[fire,special],[skip,tactic],[wind,fleetLeft],[wind,fleetRight],[reload,stick],[reload,special],[reload,panel],[panel,fire],[panel,special],[panel,speed],[panel,stick],[panel,tactic],[panel,skip],[tactic,hullLeft],[tactic,hullRight],[tactic,weather],[weather,hullLeft],[weather,hullRight]]){
      assert.equal(intersects(left,right),false,'phone HUD overlap at '+w+'x'+h+': '+JSON.stringify([left,right]));
    }
  }
  const seenStart=game.indexOf('function H.checkNewCards()');
  const seenEnd=game.indexOf('\nlocal function tierRows(',seenStart);
  const discovered=game.slice(seenStart,seenEnd);
  assert.ok(seenStart>0 && seenEnd>seenStart);
  assert.match(discovered,/H\.seenCards\[c\.id\] = true/,'real codex discovery bookkeeping remains');
  assert.match(discovered,/local firstKnowledgeSnapshot = H\.seenCards == nil/);
  assert.match(discovered,/local firstCombatSnapshot = H\.seenCombatCards == nil/);
  assert.match(discovered,/if not firstKnowledgeSnapshot then\s*table\.insert\(acquired, \{ card = c, extra = 0 \}\)/);
  assert.match(discovered,/if not firstCombatSnapshot then[\s\S]*?amount > \(oldOwned\[id\] or 0\)\s*and not gainedIds\[id\]/);
  assert.match(discovered,/H\.seenCombatCards = table\.clone\(owned\)/);
  assert.match(discovered,/H\.showCardGain\(found\.card, found\.extra\)/,'only genuine new discovery starts UI reveal');
  assert.match(discovered,/H\.cardGainQueue = H\.cardGainQueue or \{\}/,'multiple simultaneous gains are queued without modal scenes');
  assert.match(discovered,/rarity = if def\.hero then "Legendary" else "Common"/);
  assert.match(discovered,/extra = math\.max\(0, amount - oldCount - 1\)/);
  assert.match(discovered,/for _, entry in acquired do\s*table\.insert\(H\.cardGainQueue, entry\)/);
  assert.match(discovered,/if H\.cardGainPlaying then return end/);
  assert.match(discovered,/while player\.Parent and \(newGameMode or sceneHold or H\.sceneBusy/,'field discoveries reveal immediately (2026-11-28 owner)');
  assert.match(discovered,/local found = table\.remove\(H\.cardGainQueue, 1\)/);
  assert.match(game,/g:SetAttribute\("NonBlockingCardNotice", true\)/,'card reveal is cosmetic and nonblocking');
  assert.match(game,/H\.dockButtons and \(H\.dockButtons\.scholar or H\.dockButtons\.codex\)/,'card shrinks to real library dock icon');
  assert.match(game,/icon:IsDescendantOf\(dock\)/,'mobile card reveal follows the actual dock');
  assert.match(game,/Name = "CardSparkle"/,'rarity-colored sparkles');
  assert.match(game,/Name = "DiscoveryHalo"/,'card acquisition light rings');
  assert.match(game,/local previous = pg:FindFirstChild\("CardGain"\)/,'Studio card preview remains opt-in');
  assert.doesNotMatch(game,/새 지식 카드 발견!|TweenInfo\.new\(20, Enum\.EasingStyle\.Sine\)/,'dated reveal and 14%-zoomed blurry illustration removed');
  assert.match(game,/local portraitWidth = math\.min\(256,/,'low-res portrait atlas must not be upscaled to 330px');
  const story=game.slice(game.indexOf('function playStory(ev)'),game.indexOf('\n-- 탭 화면',game.indexOf('function playStory(ev)')));
  assert.match(story,/box.Name = "StoryDialoguePanel"/);
  assert.match(story,/portraitSlot.Name = "StorySpeakerFrame"/);
  assert.match(story,/face.Parent = portraitSlot/);
  assert.ok(story.includes('AssetIds["CardArt/ui_frame_card_detail"]'),'registered transparent brass art is used for the speaker frame');
  assert.match(story,/art.Name = "StoryPortraitBrassArt"/);
  assert.match(story,/art.ZIndex = 65/);
  assert.match(story,/art.Active = false/);
  assert.match(story,/art.Parent = portraitSlot/);
  assert.match(story,/face.ZIndex = 64/);
  assert.match(game,/function H\.storyPresentationProfile\(ev\)/,'existing event presentation owner classifies reusable story profiles');
  const presentation=game.slice(game.indexOf('function H.storyPresentationProfile(ev)'),game.indexOf('-- [역사 시네마틱',game.indexOf('function H.storyPresentationProfile(ev)')));
  for(const type of ['naval','diplomacy','trade','exploration','companion','history','disaster','treasure','blackmarket','voyage']){
    assert.ok(presentation.includes(type+' = {'), 'event presentation profile '+type);
  }
  assert.match(game,/local selection = if profile\.kind == "naval" or profile\.kind == "disaster"/,'naval and disaster use the registered naval stage assets');
  assert.match(game,/profile\.panelTop, profile\.panelBottom/,'dialogue frame material is selected per event profile');
  assert.match(game,/local compact = storyViewport\.Y < 460 or storyViewport\.X < 520/,'portrait and narrow mobile layouts use compact dialogue rules');
  assert.match(game,/local confirmWidth = math\.clamp\(math\.floor\(vp\.X \* 0\.38\), 112, 144\)/,'world event action button scales on narrow screens');
  assert.match(story,/nameTag\.Text = if narration then profile\.resultTitle else npcName/);
  assert.match(story,/nameTag\.Text = profile\.resultTitle/);
  assert.match(presentation,/voyage = \{[\s\S]*?resultTitle = "항해 기록"/);
  assert.match(presentation,/naval = \{[\s\S]*?resultTitle = "전투 보고"/);
  assert.match(story,/local recordHistory = if liveScene then H.questCinematic\(picture, ev, overlay\) else H.historyCinematic\(picture, ev\)/);
  assert.match(story,/ev.submit\(ch.index\) else call\("PlayStory", \{ eventId = ev.id, choice = ch.index \}\)/);
  for(const [w,h] of [[568,320],[640,360],[832,384],[915,412],[390,844],[1280,720]]){
    const pw=Math.min(256,Math.max(64,Math.floor(Math.min(w*0.19,h*0.27))));
    const ph=Math.min(Math.floor(h*0.58),Math.max(154,Math.floor(h*0.39)));
    const left=pw+18, right=(w<520?82:112)+22;
    assert.ok(w-20-left-right>=100,'story dialogue readable '+w+'x'+h);
    assert.ok(ph-8-52>=60,'story text height');
    assert.ok(Math.min(ph-24,Math.floor(pw*336/256))+8<=ph-8,'portrait bounds');
    const choices=h*0.60-8;
    assert.ok(choices*0.72-66>=46,'choice scroll has room for a touch target');
  }
  assert.match(game,/bg\.Size = UDim2\.fromScale\(1, 1\)/,'event art must not be magnified beyond display area');
});

// [7대륙 36척] 실물 자산·단계별 효과·구매/서버 판정 보호 회귀 검사.
test('Mare registered 36 ship models have seven regional battle signatures and six visual tiers', () => {
  const root='roblox-games/mare-essentia';
  const shipFile=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/Ships.luau','utf8');
  const battle=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/NavalBattle.luau','utf8');
  const client=fs.readFileSync(root+'/src/StarterPlayer/Game.client.luau','utf8');
  const ids=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/AssetIds.luau','utf8');
  const ledger=JSON.parse(fs.readFileSync(root+'/assets-registered.json','utf8'));
  const plans=[...shipFile.matchAll(/\{ id="([a-z_]+)", name="[^"]+", faction="([a-z_]+)", stage=(\d+)/g)]
    .map(m=>({id:m[1],faction:m[2],stage:Number(m[3])}));
  assert.equal(plans.length,36,'36 independent blueprint entries');
  const groups={};
  for(const plan of plans){
    groups[plan.faction]=(groups[plan.faction]||0)+1;
    assert.ok(plan.stage>=1&&plan.stage<=6,plan.id+' visual stage must be within 1-6');
    for(const suffix of ['-v5','-v5-mobile']){
      const key='Naval/'+plan.id+suffix;
      assert.ok(ledger.assets[key]?.assetId,key+' must have a real registered asset ID');
      assert.equal(ledger.assets[key]?.usePermissionGranted,true,key+' must have universe use permission');
      assert.ok(ids.includes('["'+key+'"] = '+ledger.assets[key].assetId),key+' must bind to active AssetIds');
    }
  }
  assert.deepEqual(groups,{europe:5,east_asia:5,new_world:5,middle_east:5,southeast_asia:5,africa:5,lost:6});
  for(const faction of Object.keys(groups)){
    assert.ok(battle.includes(faction+' = { flash = Color3.fromRGB'),'distinct VFX theme required for '+faction);
  }
  assert.match(battle,/FX_PROFILES\[blueprint\.id\] = style/,'blueprint id drives visual profile');
  assert.match(battle,/blueprint\.existingId and not FX_PROFILES\[blueprint\.existingId\]/,'legacy save id is preserved');
  assert.match(battle,/AssetIds\["Naval\/" \.\. shipId \.\. "-v5"\]/,'only registered V5 IDs can select combat models');
  assert.match(battle,/if Pose\.visualTier\(\) <= 2 and AssetIds\["Naval\/" \.\. light\] then light else shipId \.\. "-v5"/,'low measured quality prefers registered light model; full model fallback retained');
  assert.match(battle,/local flightDelta = to - from\s*FX\.muzzle\(from, flightDelta\.Unit, style, nc\)/,'existing cannon profile is passed to visual effect');
  assert.match(battle,/FX\.impact\(to, nc\.ball, style, nc\)/,'impact uses current weapon profile');
  assert.match(battle,/local power = nc\.ball \* \(splashScale or 1\)\s*if MOBILE_VFX and splashScale and splashScale < 0\.8 then\s*FX\.waterColumn\(Vector3\.new\(to\.X, ORIGIN\.Y \+ 0\.35, to\.Z\), style, power\)\s*else\s*local flight = Vector3\.new\(velocity\.X, 0, velocity\.Z\)\s*FX\.splash\(to, style, power, if flight\.Magnitude > 0 then flight\.Unit else nil\)/);
  assert.match(battle,/FX\.flame\(ORIGIN \+ sunk\.pos \+ Vector3\.new\(0, 6 - k \* 8, 0\), 4\.8, sunk\.fx\)/);
  assert.match(battle,/function FX\.waterColumn\(pos, profile, power\)/);
  assert.match(battle,/function FX\.shipFire\(sh, key, hp, now\)/);
  assert.match(battle,/for i = 1, \(if \(Pose\.visualTier\(\) <= 2\) then 1 elseif stage <= 2 then 1 elseif stage <= 4 then 2 else 3\) do/);
  assert.match(battle,/local density = if \(Pose\.visualTier\(\) <= 2\) then 0\.56 else 1/,'mobile cannon particle budget stays below desktop');
  assert.match(battle,/local density = if \(Pose\.visualTier\(\) <= 2\) then 0\.5 else 1/,'secondary mobile particle budget remains at half desktop');
  assert.match(battle,/local waveBoost = if wakeMood == "storm" then 1\.45 elseif wakeMood == "rain" then 1\.18 else 1/,'wake strength follows weather');
  assert.match(battle,/FX\.wake\(me, "me", now, waveBoost\)/,'existing wake loop remains in place');
  assert.match(battle,/FX\.wake\(foe, "foe", now, waveBoost\)/,'enemy wake uses the same weather');
  assert.match(battle,/local inRange = d < cannon\.range/,'live gun range remains untouched');
  assert.match(battle,/rtDamage\(false, base \* acc\)/,'actual damage computation remains untouched');
  assert.match(battle,/local r2 = Combat\.board\(fa, fb, seed\)/,'boarding resolution remains unchanged');
  assert.match(client,/string\.format\("7대륙 선박 %d종 · 3D 원본 설계", #ShipsData\.Blueprints\)/);
  assert.doesNotMatch(client,/선박 35종|미지의 땅 2~6단계/);
  assert.match(client,/if shop then \(if shop.owned then "현재 기함" elseif shop.locked then shop.locked else "이 조선소에서 구매 가능"\)/,'regional shop preserves owned and locked states');
  assert.match(client,/if hasFull and hasMobile then "원본·모바일 경량판 등록"/);
});

// [7대륙 36척 운용 검증] 기존 구매·저장·서버 계산 경로에만 특성을 적용한다.
test('Mare all 36 designed ships have 23 new region-locked purchases and server-owned specialties', () => {
  const root='roblox-games/mare-essentia/src';
  const read=(path)=>fs.readFileSync(root+'/'+path,'utf8');
  const ships=read('ReplicatedStorage/Shared/Ships.luau');
  const portData=read('ReplicatedStorage/Shared/Ports.luau');
  const voyage=read('ReplicatedStorage/Shared/Voyage.luau');
  const state=read('ServerScriptService/Services/State.luau');
  const sail=read('ServerScriptService/Services/Sailing.luau');
  const yard=read('ServerScriptService/Services/Shipyard.luau');
  const view=read('ServerScriptService/Services/View.luau');
  const trade=read('ServerScriptService/Services/Trade.luau');
  const battle=read('ServerScriptService/Services/Battle.luau');
  const ui=read('StarterPlayer/Game.client.luau');
  const blueprints=[...ships.matchAll(/\{ id="([a-z_]+)", name="[^"]+", faction="([a-z_]+)", stage=(\d+)/g)]
    .map(m=>({id:m[1],faction:m[2],stage:Number(m[3])}));
  assert.equal(blueprints.length,36,'6 historical regions of five + fantasy region of six');
  const performance=ships.split('local ShipPerformance = {')[1]?.split('\n}\n-- [신규 23척')[0];
  const statRows=ships.split('local NewShipStats = {')[1]?.split('\n}\nlocal BlueprintSaleRegions')[0];
  assert.ok(performance && statRows,'ship stats and traits must be in the canonical Ships module');
  const traits=[...performance.matchAll(/^\s*([a-z_]+) = \{ role = "([^"]+)", weak = "([^"]+)", ([^\n]+) \},\s*$/gm)];
  const newer=[...statRows.matchAll(/^\s*([a-z_]+) = \{ class = (\d+), price = (\d+), cargo = (\d+), speed = (\d+), hull = (\d+), cannons = (\d+), crew = (\d+)(?:, rowed = true)? \},\s*$/gm)];
  assert.equal(traits.length,36,'every licensed blueprint has one independently authored role');
  assert.equal(newer.length,23,'only the previously unavailable 23 ships are newly purchasable');
  assert.equal(new Set(traits.map(x=>x[1])).size,36,'do not duplicate trait keys');
  assert.equal(new Set(newer.map(x=>x[1])).size,23,'do not duplicate ship IDs');
  for(const p of blueprints){
    const trait=traits.find(x=>x[1]===p.id);
    assert.ok(trait,p.id+' must have a distinct role');
    for(const m of trait[4].matchAll(/([a-z]+) = (-?[\d.]+)/g)){
      assert.ok(Math.abs(Number(m[2]))<=0.16,p.id+' '+m[1]+' effect must be balance-capped');
    }
    assert.ok(p.stage>=1&&p.stage<=6,p.id+' legal design stage');
  }
  for(const row of newer){
    assert.ok(blueprints.some(x=>x.id===row[1]),row[1]+' has registered blueprint');
    assert.ok(Number(row[2])>=1 && Number(row[2])<=4,'existing license stage bound');
    for(const i of [3,4,5,6,7,8]) assert.ok(Number(row[i])>0,row[1]+' requires positive ship stats');
  }
  assert.match(ships,/for _, blueprint in Blueprints do[\s\S]*?if not Ships\[blueprint\.id\] then/,'existing ship stats remain authoritative');
  assert.match(ships,/newRegional = true/,'new models can be filtered to their home region');
  assert.match(ships,/minAdventure = if blueprint\.faction == "lost" then 6 \+ blueprint\.stage \* 4 else nil/,'lost ships require established adventure progression');
  assert.match(ships,/specialPort = if blueprint\.faction == "lost" then "honolulu" else nil/);
  assert.match(portData,/honolulu = \{[\s\S]*?shipyard = true/,'the rare ship dealer must be reachable');
  assert.match(ships,/if def\.specialPort and def\.specialPort ~= portId then/,'special location check is server-owned');
  assert.match(ships,/if def\.minAdventure and \(adventureLevel or 0\) < def\.minAdventure then/,'progression check is server-owned');
  assert.match(yard,/local block = D\.Ships\.saleBlock\(def,[\s\S]*?state\.portId, state\.careers\.adventure\.level\)/,'flagship purchase validates the region server side');
  assert.match(yard,/local fblock = D\.Ships\.saleBlock\(def,[\s\S]*?state\.portId, state\.careers\.adventure\.level\)/,'fleet purchase validates the region server side');
  assert.match(view,/local culture = D\.CultureRegions\.ofPort/);
  assert.match(view,/if localShip then/,'worldwide catalog must not overwhelm mobile');
  assert.match(view,/trait = s\.trait, newRegional = s\.newRegional/);
  assert.match(state,/local roleCargo = def\.cargo \* \(1 \+ \(if def\.trait then def\.trait\.cargo or 0 else 0\)\)/,'cargo capacity uses existing fleet and tech stack');
  assert.match(voyage,/supplyFactor: number\?/);
  assert.match(sail,/local speedBonus = \(trait\.sail or 0\) \+ \(if dist >= 2000 then trait\.long or 0 else 0\)/);
  assert.match(sail,/local need = math\.max\(1, math\.ceil\(D\.Voyage\.suppliesPerDay/,'supply costs use original days and crew');
  assert.match(sail,/trait\.storm or 0/,'storm damage receives weather specialization');
  assert.match(sail,/trait\.shallow or 0/,'shallow hulls reduce reef injury only');
  assert.match(sail,/trait\.cargoGuard or 0/,'sealed cargo holds reduce rat spoilage');
  assert.match(sail,/trait\.evade or 0/,'pirate evasion stays inside existing server voyage');
  assert.match(sail,/shipTrait\.explore or 0/,'exploration career retains original XP rules');
  assert.match(trade,/base \* \(1 - \(trait\.tariff or 0\)\)/,'sale percentage is unchanged; only foreign tariffs are reduced');
  assert.match(read('ReplicatedStorage/Shared/TradeMath.luau'),/MAX_SELL_RATE = 0\.95/,'same-port buy-sell abuse stays blocked');
  assert.match(battle,/sup\.cannonMult \+ \(trait\.cannon or 0\)/);
  assert.match(battle,/sup\.meleeMult \+ \(trait\.melee or 0\)/);
  assert.match(battle,/local trait = def\.trait or \{\}/,'server fighter is authoritative');
  assert.match(yard,/local repairMult = 1 \+ \(if def\.trait then def\.trait\.repair or 0 else 0\)/);
  assert.match(view,/view\.shipyard\.repairTotal = math\.floor/,'repair preview and server share the same cost multiplier');
  assert.match(ui,/36척 모두 3D 원본·개별 항해·교역·전투 성능 적용/);
  assert.match(ui,/주특화: %s\\n약점: %s/,'ship roles and weaknesses remain visible on separate mobile-readable lines');

  assert.match(ui,/onClick = function\(\) call\("BuyShip", \{ shipId = shop\.id \}\) end/,'blueprint cards must call the existing server purchase route');
  assert.match(ui,/not shop\.owned and not shop\.locked and shop\.canCarry and shop\.netCost <= view\.player\.coins/,'mobile direct purchase keeps funds, cargo and unlock gates');
  assert.match(ui,/if not shop\.canCarry then info \.\.= "\\n화물을 먼저 내려야 구매 가능"/,'cargo overflow warning stays visible');

  assert.match(state,/ship = state\.ship,/,'existing persistence keeps the same ship keys');
  assert.match(ships,/caravel = \{[\s\S]*?cargo = 20, speed = 7, hull = 100, cannons = 4, crew = 20/,'starter caravel values unchanged');
});

test('Mare standalone card duel board respects four rendered rows, zoom and approved image gating', () => {
  const source=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/NavalBattle.luau','utf8');
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const readme=fs.readFileSync('roblox-games/mare-essentia/assets/cardart/src/README.md','utf8');
  assert.match(source,/AssetIds\["CardArt\/battle_board"\] then "CardArt\/battle_board" else "CardArt\/event_chart_world"/);
  assert.match(source,/local showDawn = opts\.cardOnly and AssetIds\[dawnBoardKey\] ~= nil/);
  assert.match(source,/boardArt.Name = "NavalCardBattleBoard"/);
  assert.match(source,/local showDeckBoard = opts\.cardOnly and AssetIds\["CardArt\/ui_battle_decks"\] ~= nil/);
  assert.match(source,/boardArt.ScaleType = if showDeckBoard then Enum.ScaleType.Stretch else Enum.ScaleType.Crop/);
  assert.match(source,/boardArt.ImageTransparency = if showDeckBoard or showDawn then 0 elseif opts\.cardOnly then \(if regionArtKey and AssetIds\[regionArtKey\] then 0\.25 else 0\.9\)/);
  assert.match(source,/elseif boardArtKey == "CardArt\/battle_board" then 0\.07 else 0\.58/);
  assert.match(source,/boardWash.Name = "BattleBoardContrast"/);
  assert.match(source,/boardShade.Parent = boardWash/);
  assert.match(source,/handTray.Name = "NavalCardHandTray"/);
    // 카드 전용 화면·일반 해전의 좌표를 둘 다 유지하는지 검사한다.
  assert.match(source,/handFrame.Position = if compactCards then UDim2.fromScale\(0\.018, 0\.709\) else UDim2.fromScale\(if opts\.cardOnly then 0\.025 else 0\.02, if opts\.cardOnly then 0\.769 else 0\.72\)/);
  assert.match(source,/boardFrame.Position = if opts\.cardOnly then UDim2.fromScale\(0\.14, 0\.085\) else UDim2.fromScale\(0\.2, 0\.14\)/);
  assert.match(source,/boardFrame.Size = if opts\.cardOnly then UDim2.fromScale\(0\.64, if compactCards then 0\.605 else 0\.665\) else UDim2.fromScale\(0\.78, 0\.56\)/);
  assert.ok(0.085 + 0.665 < 0.769 && 0.14 + 0.64 <= 1,'approved board leaves the hand area separate');
  assert.match(source,/handFrame.Size = if compactCards then UDim2.fromScale\(0\.764, 0\.279\)/);
  assert.match(source,/b.Position = UDim2.new\(0\.8, 0, 0\.99, -\(if lower then touchHeight else 2 \* touchHeight \+ 4\)\)/);
  assert.ok(0.085 + 0.605 < 0.709 && 0.709 + 0.279 <= 1 && 0.018 + 0.764 < 0.8,'compact hand, board and action rail remain separated');
  for (const h of [320,360,402,475]) {
    const touchHeight=Math.max(44,Math.floor(h*0.128));
    const handHeight=h*0.279-10;
    assert.ok(handHeight*0.7>=44 && touchHeight>=44,'compact card and action touch targets remain usable');
    assert.ok(h*0.99-2*touchHeight-4>=0 && h*0.99<=h,'action buttons remain inside safe screen');
  }
  assert.match(source,/local order = \{ \{ "foe", "ranged" \}, \{ "foe", "melee" \}, \{ "me", "melee" \}, \{ "me", "ranged" \} \}/);
  assert.match(source,/laneAccent.Name = "SideLaneAccent"/);
  assert.match(source,/laneStroke.Thickness = 1/);
  assert.match(source,/BC.rowMatchup\(m, side, row\)/);
  assert.match(source,/BC.play\(m, "me", i\)/);
  assert.match(source,/focusFrame.Size = UDim2.fromScale\(0\.9, 0\.82\)/);
  assert.match(source,/focusRatio.AspectRatio = if opts\.cardOnly then 1\.52 else 0\.69/);
  assert.match(source,/focusBounds.MaxSize = Vector2.new\(if opts\.cardOnly then 870 else 430, 620\)/);
  assert.equal(source.split('RunService.RenderStepped:Connect(').length-1,1,'reuse existing render loop');
  // 검증 등록된 개별 카드만 우선, 미등록 카드는 승인된 기존 그림을 유지한다.
  assert.match(source,/local individualArt = "CardArt\/" \.\. card\.id/);
  assert.match(source,/if AssetIds\[individualArt\] then return individualArt end/);
  assert.match(source,/if spec\.newArt and AssetIds\[spec\.newArt\] then return spec\.newArt end/);
  // [카드 식별 회귀] 손패뿐 아니라 확대·전투판에서도 지역/분류를 유지한다.
  assert.ok(source.includes('focusEdge.Color = if regionDeck then regionDeck.color else brass'));
  assert.ok(source.includes('focusRule.Text = category .. row .. strength'));
  assert.ok(source.includes('frameEdge(f, if c.hero then Color3.fromRGB(246, 209, 120) elseif regionDeck then regionDeck.color else brass, 4)'));
  assert.match(source,/origin\.Name = "CardDeckOrigin"/);
  assert.match(source,/CARD_DECK\[regionId\]/);
  assert.match(source,/frameEdge\(art, if c\.hero then .* elseif regionDeck then regionDeck\.color/);
  // [이미 낸 카드 확대] 터치로 지역·분류·원화를 읽되 전투 카드 재사용은 막는다.
  assert.ok(source.includes('local power = BC.cardPower(m, side, row, idx)'));
  assert.ok(source.includes('local playedCard = chip(cards, c, 62, power, c == lastPlayed.me or c == lastPlayed.foe)'));
  assert.ok(source.includes('playedCard.Activated:Connect(function()'));
  assert.ok(source.includes('showCardCodex(c, true)'),'played card must open read-only zoom');
  assert.ok(source.includes('focusUse.Visible = if leaderProfile then (leaderPreviewId ~= nil and m.turn == "me" and not m.over and not m.leaderUsed.me and not playing and not auto)'));
  assert.ok(source.includes('else not readOnly'),'deployed card remains read-only; leader ability only on valid turn');
  assert.ok(source.includes('if selectedPlay then selectedPlay() else closeCardCodex() end'),'read-only art tap must close');
  assert.ok(source.includes('local f = Instance.new("TextButton")'),'deployed card supports touch activation');
  const playedStart=source.indexOf('playedCard.Activated:Connect(function()');
  const playedEnd=source.indexOf('\n\t\t\t\t\tend)',playedStart);
  assert.ok(playedEnd>playedStart && playedEnd-playedStart<500);
  assert.doesNotMatch(source.slice(playedStart,playedEnd),/BC\.play\(|afterAction\(|playChosenCard/);
  for(const region of ['eu','ea','me','nw','af'])assert.ok(source.includes(`\t${region} = { ko = `),region+' region origin');
  assert.match(uploader,/event_\[a-z_\]\+\|battle_board\)\\\.jpg/);
  assert.match(uploader,/if \(approvedImages\[id\] !== hash\)/,'image SHA gate remains required');
  assert.match(readme,/GitHub에 실제 JPG 바이너리 미업로드/);
  assert.match(readme,/1536×864/);
});

// [카드 원화 무절단] 그림 비율이 달라도 손패·전투판·확대·도감에서 잘라내지 않는다.
test('Mare card art retains full source frame during battle animation and codex rendering', () => {
  const root = 'roblox-games/mare-essentia/src/';
  const battle = fs.readFileSync(root+'ReplicatedStorage/Shared/NavalBattle.luau','utf8');
  const deck = fs.readFileSync(root+'ReplicatedStorage/Shared/DeckBuilder.luau','utf8');
  const gallery = fs.readFileSync(root+'ReplicatedStorage/Shared/CardGallery.luau','utf8');
  const game = fs.readFileSync(root+'StarterPlayer/Game.client.luau','utf8');
  for (const token of ['painting.ScaleType = Enum.ScaleType.Fit',
    'focusImage.ScaleType = Enum.ScaleType.Fit',
    'image.ScaleType = Enum.ScaleType.Fit',
    'painting.Size = UDim2.fromScale(0.92, 0.92)',
    'local artZoom = 0.91 + (if focused then 0.005 else 0) + 0.01 * impact',
    'math.clamp(0.5 + (if opts.cardOnly then 0.012 * wind else pan - 0.045 * lunge + 0.02 * recoil), 0.486, 0.514)',
  ]) assert.ok(battle.includes(token), 'card image cropping regression: '+token);
  assert.doesNotMatch(battle, /(?:painting|focusImage|image)\.ScaleType = if opts\.cardOnly.*Enum\.ScaleType\.Crop/);
  assert.match(battle,/boardArt.ScaleType = if showDeckBoard then Enum.ScaleType.Stretch else Enum.ScaleType.Crop/,'approved deck background can stretch; individual card art retains Fit');
  assert.match(deck,/art.ScaleType = Enum.ScaleType.Fit\n\s*local asset = ctx.AssetIds\["CardArt\/" \.. option\[3\]\]/);
  assert.match(gallery,/art.ScaleType = Enum.ScaleType.Fit/);
  assert.match(game,/local function paintCardArt\(parent, card, fieldDef\)/);
  assert.match(game,/img.ScaleType = Enum.ScaleType.Fit/);
  assert.doesNotMatch(game,/if fitImage then Enum\.ScaleType\.Fit else Enum\.ScaleType\.Crop/);
});

// [유럽 원화 품질 회귀] 등록 자산 45장은 보존하고 검수된 세로 7:10 그림만 게임에 노출한다.
test('Mare European card art hides unverified ratios and styles without deleting any registered assets', () => {
  const root = 'roblox-games/mare-essentia/';
  const art = fs.readFileSync(root+'src/ReplicatedStorage/Shared/CardArt.luau','utf8');
  const battle = fs.readFileSync(root+'src/ReplicatedStorage/Shared/NavalBattle.luau','utf8');
  const client = fs.readFileSync(root+'src/StarterPlayer/Game.client.luau','utf8');
  const ids = fs.readFileSync(root+'src/ReplicatedStorage/Shared/AssetIds.luau','utf8');
  const approved = JSON.parse(fs.readFileSync(root+'assets/APPROVED_IMAGES.json','utf8'));
  const registered = JSON.parse(fs.readFileSync(root+'assets-registered.json','utf8'));
  const permitted = ['eu_01','eu_04','eu_05','eu_06','eu_07','eu_08','eu_09','eu_10','eu_11','eu_12','eu_13','eu_14','eu_15','eu_16','eu_17','eu_18','eu_19','eu_20','eu_21','eu_22','eu_23','eu_28','eu_29','eu_30','eu_31','eu_32','eu_33','eu_43'];
  const allowedBlock = art.match(/local ApprovedEuropeanArt: \{ \[string\]: boolean \} = \{([\s\S]*?)\n\}/);
  assert.ok(allowedBlock,'explicit European review gate required');
  const exposed = [...allowedBlock[1].matchAll(/^[ \t]*(eu_\d\d)[ \t]*=[ \t]*true,?[ \t]*(?:--[^\r\n]*)?$/gm)].map(m=>m[1]).sort();
  assert.deepEqual(exposed,permitted,'only portrait-verified European art may render');
  assert.match(art,/not string\.match\(cardId, "\^eu_%d%d\$"\) or ApprovedEuropeanArt\[cardId\]/);
  assert.match(battle,/string\.match\(card\.id, "\^eu_%d%d\$"\) and not CardArt\[card\.id\]/);
  assert.match(battle,/if string\.match\(card\.id, "\^eu_%d%d\$"\) and not CardArt\[card\.id\] then\s*return nil/);
  const reward = client.match(/function H\.rewardCardImage\(card\)([\s\S]*?)\nend/);
  assert.ok(reward, 'shared reward image resolver required');
  assert.match(reward[1], /local approved = require\(Shared:WaitForChild\("CardArt"\)\)\.Art\[cardId\][\s\S]*?if approved then return approved\.image end\s*(?:--[^\r\n]*\s*)?if string\.match\(cardId, "\^eu_%d%d\$"\) then return "" end[\s\S]*?if type\(card\.image\) == "string"/);
  assert.doesNotMatch(reward[1], /AssetIds\["CardArt\//);
  assert.match(client, /local artImage = H\.rewardCardImage\(card\)/);
  for (let n=1;n<=45;n++){
    const id='eu_'+String(n).padStart(2,'0');
    const key='CardArt/'+id;
    assert.ok(approved.approved[key],key+' approved source preserved');
    assert.ok(registered.assets[key]?.assetId,key+' Roblox asset preserved');
    const previous=registered.assets[key];
    assert.ok(ids.includes('["'+key+'"] = '+previous.assetId),key+' Luau ID unchanged');
    if (previous.sourceSha256!==approved.approved[key]) {
      // [원화 교체 대기] 기존 등록 이미지와 신규 검수 원본 양쪽의 실제 해시·권한을 검증한다.
      // 등록 완료 전 신규 원화가 게임에 노출되는 것은 허용하지 않는다.
      const review=approved.modelOriginals?.[key];
      assert.ok(!permitted.includes(id),key+' pending replacement must remain hidden');
      assert.equal(review?.replacesSha256,previous.sourceSha256,key+' previous source identity');
      assert.equal(String(review?.replacesAssetId),String(previous.assetId),key+' previous asset identity');
      assert.equal(previous.assetType,'Image');
      assert.equal(previous.usePermissionGranted,true);
      assert.match(String(previous.assetId),/^[1-9][0-9]*$/);
      assert.equal(review.sourceType,'IMAGE_GENERATION_MODEL');
      assert.equal(review.reviewer,'VIBE_AGENT_VISUAL_REVIEW');
      assert.equal(review.license,'PROJECT_ORIGINAL_ART');
      assert.match(review.reviewedAt,/^\d{4}-\d{2}-\d{2}$/);
      for(const field of ['subjectMatch','historicalContext','houseStyle','singleFinishedScene','noPartsOrSprites','robloxSafety','commercialRights'])
        assert.equal(review[field],true,key+' '+field);
      const oldPath='assets/cardart/'+id+'.png';
      const original='assets/cardart/src/'+id+'-original.png';
      const portrait='assets/cardart/src/'+id+'-1400x2000.png';
      assert.ok([original,portrait].includes(review.sourceFile),key+' replacement source path');
      const old=fs.readFileSync(root+oldPath);
      const next=fs.readFileSync(root+review.sourceFile);
      assert.equal(createHash('sha256').update(old).digest('hex'),previous.sourceSha256,key+' existing bytes preserved');
      assert.equal(createHash('sha256').update(next).digest('hex'),review.sourceSha256,key+' replacement bytes');
      assert.equal(review.sourceSha256,approved.approved[key],key+' replacement approved hash');
      assert.ok(next.length>=50000 && next.length<=20*1024*1024);
      assert.ok(next.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10])));
      assert.equal(next.toString('ascii',12,16),'IHDR');
      const w=next.readUInt32BE(16),h=next.readUInt32BE(20);
      assert.ok(w>=768 && h>=768 && w<=4096 && h<=4096);
      assert.ok(Math.abs(w*10-h*7)<=h*0.05);
      if(review.sourceFile===portrait){assert.equal(w,1400);assert.equal(h,2000);}
      assert.equal(next[24],8);
      assert.ok([2,6].includes(next[25]),key+' true-color replacement required');
      const safety=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8'))
        .livingMotionVisualQualityContract.assetAdaptation.contentSafety;
      assert.equal(safety.enabled,true);
      for(const blocked of safety.blockedAssets){
        assert.ok(!(blocked.sha256||[]).some(hash=>[previous.sourceSha256,review.sourceSha256].includes(hash)));
        assert.ok(!(blocked.assetIds||[]).map(String).includes(String(previous.assetId)));
        assert.ok(!(blocked.sourcePaths||[]).some(file=>[oldPath,review.sourceFile,root+oldPath,root+review.sourceFile].includes(file)));
      }
      console.log('MARE_CARD_REPLACEMENT_PENDING_REGISTRATION',key);
      continue;
    }
    assert.equal(previous.sourceSha256,approved.approved[key],key+' approved and registered SHA unchanged');
    if (!permitted.includes(id))continue;
    const review=approved.modelOriginals[key];
    assert.equal(review?.sourceSha256,approved.approved[key],key+' model original reviewed');
    assert.equal(previous.assetType,'Image',key+' registered image');
    assert.equal(previous.usePermissionGranted,true,key+' registered use permission');
    assert.equal(review.reviewer,'VIBE_AGENT_VISUAL_REVIEW',key+' recorded visual reviewer');
    assert.equal(review.license,'PROJECT_ORIGINAL_ART',key+' original artwork license');
    for(const field of ['subjectMatch','historicalContext','houseStyle','singleFinishedScene','noPartsOrSprites','robloxSafety','commercialRights'])
      assert.equal(review[field],true,key+' '+field);
    const safety=JSON.parse(fs.readFileSync('company-learning/platform-release-roadmap.json','utf8')).livingMotionVisualQualityContract.assetAdaptation.contentSafety;
    assert.equal(safety.enabled,true);
    for(const blocked of safety.blockedAssets){
      assert.ok(!(blocked.sha256||[]).includes(previous.sourceSha256),key+' blocked hash');
      assert.ok(!(blocked.assetIds||[]).map(String).includes(String(previous.assetId)),key+' blocked asset ID');
      assert.ok(!(blocked.sourcePaths||[]).some(file=>[previous.source,review.sourceFile,root+review.sourceFile].includes(file)),key+' blocked path');
    }
    assert.equal(review?.subjectMatch,true);
    assert.equal(review?.houseStyle,true);
    assert.equal(review?.robloxSafety,true);
    const png=fs.readFileSync(root+review.sourceFile);
    assert.equal(png.toString('ascii',1,4),'PNG',key+' actual PNG');
    assert.equal(png[24],8,key+' 8-bit channel depth');
    assert.ok([2,6].includes(png[25]),key+' true-color original required');
    // 원본 직접 등록 규격: 실제 7:10 원본을 임의 확대하지 않는다.
    const w=png.readUInt32BE(16), h=png.readUInt32BE(20);
    assert.ok(w>=768 && h>=768 && w<=4096 && h<=4096,key+' original dimensions');
    assert.ok(Math.abs(w*10-h*7)<=h*0.05,key+' original portrait ratio');
    if(review.sourceFile.endsWith('-1400x2000.png')){
      assert.equal(w,1400,key+' named portrait width');
      assert.equal(h,2000,key+' named portrait height');
    }
    assert.equal(createHash('sha256').update(png).digest('hex'),review.sourceSha256,key+' actual approved source bytes');
  }
});

test('Mare 150 regional card illustrations remain source complete and SHA-approved before Roblox registration', () => {
  const root='roblox-games/mare-essentia/';
  const manifest=JSON.parse(fs.readFileSync(root+'assets/cardart/region-art.json','utf8'));
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  assert.equal(manifest.count,150);
  assert.equal(manifest.cards.length,150);
  assert.equal(new Set(manifest.cards.map(c=>c.id)).size,150);
  assert.equal(manifest.license,'PROJECT_ORIGINAL_ART');
  for(const prefix of ['eu','ea','me','nw','af']){
    const names=manifest.cards.filter(c=>c.id.startsWith(prefix+'_')).map(c=>c.id);
    assert.deepEqual(names,Array.from({length:30},(_,i)=>prefix+'_'+String(i+1).padStart(2,'0')));
    for(const name of names){
      const art=fs.readFileSync(root+'assets/cardart/src/'+name+'.svg','utf8');
      assert.match(art,/<svg\b/,'missing SVG '+name);
      assert.match(art,/<title>/,'missing art subject '+name);
    }
  }
  // [기존 정식 등록기] 5개 덱의 원본 PNG만 받고 미승인 해시·차단 이미지·권한 미확인은 거절한다.
  assert.ok(uploader.includes("['event_title_ship.png', 'event_title_parchment.png']"));
  // 기존 150종 원본 목록은 유지하고 확장된 등록기 ID 범위도 실제 승인 경로와 일치시킨다.
  assert.ok(uploader.includes('(?:eu|ea|me|nw|af|sa)_(?:0[1-9]|[1-4][0-9])\\.png'));
  assert.ok(uploader.includes("const regionalCardArt = item.kind === 'CardArt' && /^(?:eu|ea|me|nw|af|sa)_(?:0[1-9]|[1-4][0-9])$/.test(item.name)"));
  assert.match(uploader,/if \(\(!previous\?\.assetId \|\| !previous\.sourceSha256 \|\| previous\.sourceSha256 !== sourceSha256\)\s*&& modelOriginals\[id\]\?\.sourceSha256 !== sourceSha256\) \{[\s\S]*?MODEL_ORIGINAL_REVIEW_REQUIRED[\s\S]*?continue;/);
  assert.match(uploader,/review\.sourceSha256 !== hash \|\| cardApprovalDocument\.approved\?\.\[id\] !== hash\s*\|\| blockedHashes\.has\(hash\)/);
  assert.match(uploader,/!reviewChecks\.every\(key => review\[key\] === true\)/);
  assert.ok(uploader.includes("const regionalCardArt = item.kind === 'CardArt'"));
  assert.ok(uploader.includes("approvedImages[id] !== sourceSha256"));
  assert.ok(uploader.includes("REGIONAL_CARD_ART_NOT_APPROVED"));
  assert.ok(uploader.includes("REGIONAL_CARD_ART_APPROVED_SOURCE_CHANGED_REUPLOAD"));
  assert.ok(uploader.includes("blockedHashes.has(sourceSha256)"));
  assert.ok(uploader.includes("previousTypeAssets.set(id, {...old})"));
  assert.ok(uploader.includes("registry.assets[id].sourceSha256 = sourceSha256"));
  assert.ok(uploader.includes("usePermissionGranted !== true"));
  const cardArt=fs.readFileSync(root+'src/ReplicatedStorage/Shared/CardArt.luau','utf8');
  assert.ok(cardArt.includes('local originalRegional = (region == "eu"'));
  assert.ok(cardArt.includes('Mare Essentia 자체 제작 5대륙 카드 원화'));
  assert.ok(cardArt.includes('elseif originalRegional then "PROJECT_ORIGINAL_ART"'));
  assert.ok(cardArt.includes('if c then c.license'),'existing external credit must take priority');
});


test('Mare generated original art is promoted only after model-source visual QA and exact SHA approval', async () => {
  const uploader = fs.readFileSync('tools/mare-essentia-upload-assets.mjs', 'utf8');
  const workflow = fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml', 'utf8');
  const approved = JSON.parse(fs.readFileSync('roblox-games/mare-essentia/assets/APPROVED_IMAGES.json', 'utf8'));
  assert.ok(approved.modelOriginals && !Array.isArray(approved.modelOriginals));
  assert.match(uploader, /MODEL_ORIGINAL_REVIEW_REQUIRED/);
  assert.match(uploader, /MODEL_ORIGINAL_EXISTING_CARD_PRESERVED/);
  assert.match(uploader, /MODEL_ORIGINAL_RGB_RGBA_REQUIRED/);
  assert.match(uploader, /MODEL_ORIGINAL_LEGACY_PALETTE_REPLACEMENT_REQUIRED/);
  assert.match(uploader, /const replacingOriginal = review\?\.sourceFile === originalSource/);
  assert.match(workflow, /SKIP_UNVERIFIED_MODEL_ORIGINAL/);
  assert.match(workflow, /assets\/cardart\/\*\.png/);
  const marker = '// [모델 원화 제작 분리·자동 인입]';
  const start = uploader.indexOf(marker), end = uploader.indexOf('// 2026-11-11', start);
  assert.ok(start > 0 && end > start);
  const intake = uploader.slice(start, end);
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'mare-model-original-'));
  try {
    const id = 'CardArt/nw_03';
    const source = path.join(root, 'assets/cardart/src/nw_03-original.png');
    const dest = path.join(root, 'assets/cardart/nw_03.png');
    fs.mkdirSync(path.dirname(source), {recursive:true});
    fs.copyFileSync('roblox-games/mare-essentia/assets/cardart/nw_03.png', source);
    const hash = createHash('sha256').update(fs.readFileSync(source)).digest('hex');
    const review = {sourceType:'IMAGE_GENERATION_MODEL', sourceFile:'assets/cardart/src/nw_03-original.png',
      sourceSha256:hash, reviewer:'VIBE_AGENT_VISUAL_REVIEW', reviewedAt:'2026-11-16',
      license:'PROJECT_ORIGINAL_ART', subjectMatch:true, historicalContext:true,
      houseStyle:true, singleFinishedScene:true, noPartsOrSprites:true,
      robloxSafety:true, commercialRights:true};
    const record = {approved:{[id]:hash},modelOriginals:{[id]:review}};
    const save = () => fs.writeFileSync(path.join(root,'assets/APPROVED_IMAGES.json'),JSON.stringify(record));
    const execute = (modelsOnly = false) => runInNewContext('(async()=>{' + intake + '\n})()', {
      ROOT:root,JSON_OUT:path.join(root,'assets-registered.json'),fs:fs.promises,path,crypto:{createHash},Buffer,
      modelsOnly,studioRegrantPath:'',blockedHashes:new Set(),blockedPaths:new Set(),console:{log:()=>{}}
    });
    await execute(true);
    assert.equal(fs.existsSync(dest),false);
    review.subjectMatch=false;
    save();
    await assert.rejects(execute(), /MODEL_ORIGINAL_QA_REQUIRED/);
    assert.equal(fs.existsSync(dest),false);
    review.subjectMatch=true;
    record.approved[id]='0'.repeat(64);
    save();
    await assert.rejects(execute(), /MODEL_ORIGINAL_APPROVAL_OR_SAFETY_MISMATCH/);
    assert.equal(fs.existsSync(dest),false);
    // [원화 무손실 재등록] 실제 256색(P 모드) PNG는 승인 해시가 있어도 신규 승격할 수 없다.
    const pngChunk=(type,payload)=>{
      const body=Buffer.concat([Buffer.from(type),payload]);
      let crc=0xffffffff;
      for(const byte of body){
        crc^=byte;
        for(let bit=0;bit<8;bit++)crc=(crc>>>1)^(0xedb88320&-(crc&1));
      }
      const header=Buffer.alloc(4),tail=Buffer.alloc(4);
      header.writeUInt32BE(payload.length);
      tail.writeUInt32BE((crc^0xffffffff)>>>0);
      return Buffer.concat([header,body,tail]);
    };
    const {deflateSync}=await import('node:zlib');
    // 실제 게임 자산이 풀컬러로 교체되어도 256색 거부 검사가 유지되도록 독립 PNG를 생성한다.
    const paletteWidth=768,paletteHeight=768,paletteStride=paletteWidth+1;
    const paletteHeader=Buffer.alloc(13);
    paletteHeader.writeUInt32BE(paletteWidth,0);
    paletteHeader.writeUInt32BE(paletteHeight,4);
    paletteHeader[8]=8;
    paletteHeader[9]=3;
    const palette=Buffer.alloc(256*3);
    for(let i=0;i<256;i++){palette[i*3]=i;palette[i*3+1]=(i*17)&255;palette[i*3+2]=(i*53)&255;}
    const paletteScan=Buffer.alloc(paletteStride*paletteHeight);
    let noise=0x12345678;
    for(let y=0;y<paletteHeight;y++) for(let x=1;x<paletteStride;x++){
      noise^=noise<<13; noise^=noise>>>17; noise^=noise<<5;
      paletteScan[y*paletteStride+x]=noise&255;
    }
    const indexed=Buffer.concat([
      Buffer.from([137,80,78,71,13,10,26,10]),
      pngChunk('IHDR',paletteHeader),
      pngChunk('PLTE',palette),
      pngChunk('IDAT',deflateSync(paletteScan,{level:6})),
      pngChunk('IEND',Buffer.alloc(0)),
    ]);
    assert.ok(indexed.length>=50000,'palette fixture meets real source size gate');
    assert.equal(indexed[25],3,'indexed fixture must really be a palette PNG');
    fs.writeFileSync(source,indexed);
    const indexedHash=createHash('sha256').update(indexed).digest('hex');
    review.sourceSha256=indexedHash;
    record.approved[id]=indexedHash;
    save();
    await assert.rejects(execute(), /MODEL_ORIGINAL_RGB_RGBA_REQUIRED/);
    assert.equal(fs.existsSync(dest),false);
    fs.copyFileSync('roblox-games/mare-essentia/assets/cardart/nw_03.png',source);
    review.sourceSha256=hash;
    record.approved[id]=hash;
    save();
    await execute();
    assert.equal(createHash('sha256').update(fs.readFileSync(dest)).digest('hex'),hash);
    await execute(); // 반복 실행은 기존 파일과 ID를 그대로 보존한다.
    fs.writeFileSync(dest,'unexpected overwrite attempt');
    await assert.rejects(execute(), /MODEL_ORIGINAL_EXISTING_CARD_PRESERVED/);

    // [검수된 세로 교체] 기존 원화·등록 ID·권한과 정확히 맞을 때만 승격한다.
    fs.copyFileSync(source,dest);
    const upgradeId='CardArt/eu_18';
    const reviewUpgrade={...review,sourceFile:'assets/cardart/src/eu_18-1400x2000.png',replacesAssetId:'2'};
    const original='roblox-games/mare-essentia/assets/cardart/eu_18.png';
    const upgradeSource=path.join(root,'assets/cardart/src/eu_18-1400x2000.png');
    const upgradeDest=path.join(root,'assets/cardart/eu_18.png');
    // [독립 QA 원본] 기존 eu_18 교체 시안은 256색이므로 승인 테스트에 재사용하지 않는다.
    // 게임 원화가 아닌 테스트 전용 1400×2000 RGB PNG를 표준 청크·CRC로 생성한다.
    const width=1400,height=2000,stride=width*3+1;
    const scanlines=Buffer.alloc(stride*height);
    for(let y=0;y<height;y++) for(let x=0;x<width;x++){
      const offset=y*stride+1+x*3;
      scanlines[offset]=(x*17+y*31)&255;
      scanlines[offset+1]=(x*13+y*47)&255;
      scanlines[offset+2]=(x*53+y*7)&255;
    }
    const ihdr=Buffer.alloc(13);
    ihdr.writeUInt32BE(width,0);
    ihdr.writeUInt32BE(height,4);
    ihdr[8]=8;
    ihdr[9]=2;
    fs.writeFileSync(upgradeSource,Buffer.concat([
      Buffer.from([137,80,78,71,13,10,26,10]),
      pngChunk('IHDR',ihdr),
      pngChunk('IDAT',deflateSync(scanlines,{level:6})),
      pngChunk('IEND',Buffer.alloc(0)),
    ]));
    fs.copyFileSync(original,upgradeDest);
    const digest=file=>createHash('sha256').update(fs.readFileSync(file)).digest('hex');
    reviewUpgrade.replacesSha256=digest(original);
    reviewUpgrade.sourceSha256=digest(upgradeSource);
    assert.equal(digest(upgradeDest),reviewUpgrade.replacesSha256);
    assert.equal(digest(upgradeSource),reviewUpgrade.sourceSha256);
    record.modelOriginals[upgradeId]=reviewUpgrade;
    record.approved[upgradeId]=reviewUpgrade.sourceSha256;
    fs.writeFileSync(path.join(root,'assets-registered.json'),JSON.stringify({assets:{
      [upgradeId]:{assetId:reviewUpgrade.replacesAssetId,sourceSha256:reviewUpgrade.replacesSha256,
        assetType:'Image',usePermissionGranted:true}
    }}));
    const registeredId=reviewUpgrade.replacesAssetId;
    reviewUpgrade.replacesAssetId='1';
    save();
    await assert.rejects(execute(), /MODEL_ORIGINAL_EXISTING_CARD_PRESERVED/);
    assert.equal(digest(upgradeDest),reviewUpgrade.replacesSha256);
    reviewUpgrade.replacesAssetId=registeredId;
    save();
    await execute();
    assert.equal(digest(upgradeDest),reviewUpgrade.sourceSha256);
    assert.equal(digest(original),reviewUpgrade.replacesSha256,'registered fixture must remain intact');
    await execute();
    assert.equal(digest(upgradeDest),reviewUpgrade.sourceSha256,'repeat must not replace approved art');
  } finally {fs.rmSync(root,{recursive:true,force:true});}
});

test('Mare licensed galleon is registered for its universe and is not assigned to other historical ship classes',()=>{
  const root='roblox-games/mare-essentia';
  const registry=JSON.parse(fs.readFileSync(root+'/assets-registered.json','utf8'));
  const row=registry.assets['Naval/galleon-heritage'];
  const meta=JSON.parse(fs.readFileSync(root+'/assets/naval/galleon-heritage.glb.license.json','utf8'));
  const bindings=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/AssetIds.luau','utf8');
  const port=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/PortScene.luau','utf8');
  const battle=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/NavalBattle.luau','utf8');
  const yard=fs.readFileSync(root+'/src/StarterPlayer/Game.client.luau','utf8');
  assert.equal(registry.universeId,'10775310508');
  assert.equal(row?.assetType,'Model');
  assert.equal(row?.usePermissionGranted,true);
  assert.equal(row?.license,'CC-BY-4.0');
  assert.equal(meta.license,'CC-BY-4.0');
  assert.equal(meta.sourceSha256,row.sourceSha256);
  assert.match(meta.sourcePage,/sketchfab\.com\/3d-models\/nautical-galleon-/);
  assert.equal(meta.actualRobloxRuntimeVerified,false);
  assert.equal(meta.visualQualityApproved,false);
  assert.ok(bindings.includes('["Naval/galleon-heritage"] = '+row.assetId));
  assert.match(port,/SHIP_MESH\.galleon = "galleon-heritage"/);
  assert.match(port,/SHIP_MESH\[id\] = SHIP_MESH\[def\.visual\]/);
  assert.ok(port.indexOf('SHIP_MESH.galleon = "galleon-heritage"')>port.indexOf('SHIP_MESH[id] = SHIP_MESH[def.visual]'));
  assert.match(battle,/galleon = if AssetIds\["Naval\/galleon-heritage"\]/);
  assert.match(yard,/Nautical Galleon · R-LAB \(rakshaan\), CC BY 4\.0/);
});

// [원본 자산 검증] CC0 원본을 선다운한 뒤 함종별 개조한 바이너리만 기존 등록기로 보낸다.
test('Mare ship original source hash and dedicated ship class boundaries',()=>{
  const root='roblox-games/mare-essentia';
  const source=root+'/assets/naval/ship-small.glb';
  const original=fs.readFileSync(source);
  const originalSha=createHash('sha256').update(original).digest('hex');
  for(const ship of ['caravel','cog']){
    const file=root+'/assets/naval/'+ship+'-custom.glb';
    const data=fs.readFileSync(file);
    const meta=JSON.parse(fs.readFileSync(file+'.license.json','utf8'));
    assert.equal(data.subarray(0,4).toString(),'glTF','invalid GLB header: '+ship);
    assert.equal(data.readUInt32LE(4),2,'unsupported GLB version: '+ship);
    assert.equal(data.readUInt32LE(8),data.length,'GLB length mismatch: '+ship);
    const jsonLength=data.readUInt32LE(12);
    const gltf=JSON.parse(data.subarray(20,20+jsonLength).toString('utf8'));
    assert.ok(gltf.meshes.length>=8,'model did not acquire distinct rebuilt geometry: '+ship);
    assert.ok(gltf.meshes.some(m=>m.name===ship+' cloth'),'no rebuilt sails: '+ship);
    assert.equal(meta.license,'CC0-1.0');
    assert.equal(meta.author,'Kenney');
    assert.equal(meta.source,'https://kenney.nl/assets/pirate-kit');
    assert.equal(meta.sourceGitBlobSha,'1c12546ebf5ec2741aa9e9f44cb0f7ee1c36b44e');
    assert.equal(meta.originalSha256,originalSha,'source changed without verification: '+ship);
    assert.equal(meta.sourceSha256,createHash('sha256').update(data).digest('hex'),'derived file changed without verification: '+ship);
    assert.equal(meta.actualRobloxRuntimeVerified,false);
    assert.equal(meta.visualQualityApproved,false);
  }
  const port=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/PortScene.luau','utf8');
  const battle=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/NavalBattle.luau','utf8');
  assert.ok(port.indexOf('SHIP_MESH[id] = SHIP_MESH[def.visual]')<port.indexOf('SHIP_MESH.galleon = "galleon-heritage"'));
  assert.ok(port.indexOf('SHIP_MESH[id] = SHIP_MESH[def.visual]')<port.indexOf('SHIP_MESH.frigate = "frigate"'));
  assert.ok(port.includes('and meshAsset ~= "frigate" and meshAsset ~= "galleon-heritage"'));
  assert.ok(battle.includes('PLAYER_SHIP[id] = "ship-large"'));
  assert.ok(battle.includes('PLAYER_SHIP[id] = "ship-pirate-medium"'));
  assert.ok(battle.includes('elseif asset == "frigate"'));
  assert.ok(port.includes('elseif not shipMesh and shipId == "frigate"'));
  assert.ok(!battle.includes('caravel-custom') && !battle.includes('cog-custom'), 'unverified originals may not enter battle');
  assert.ok(!port.includes('caravel-custom') && !port.includes('cog-custom'), 'unverified originals may not enter harbor');
});


// [함종 원본 검증] 각 함종에 맞는 CC0 원본 바이너리 선확보·개조·출처를 기존 검사에 포함한다.
test('Mare ship original derived fleet provenance and geometry boundaries',()=>{
  const root='roblox-games/mare-essentia';
  const cases=[
    ['xebec','naval/ship-pirate-medium.glb','pirate-kit',6,true],
    ['brigantine','naval/ship-medium.glb','pirate-kit',6,true],
    ['fluyt','naval/ship-large.glb','pirate-kit',6,true],
    ['pirogue','terrain/canoe.glb','nature-kit',1,false],
    ['galley','naval/ship-pirate-small.glb','pirate-kit',4,true],
    ['dhow','naval/boat-sail-a.glb','pirate-kit',2,true],
    ['prau','naval/boat-sail-b.glb','pirate-kit',2,true],
    ['junk','naval/ship-pirate-large.glb','pirate-kit',6,true],
    ['carrack','naval/ship-large.glb','pirate-kit',6,true],
    ['baghlah','naval/boat-sail-b.glb','pirate-kit',2,true],
    ['sekibune','naval/boat-row-small.glb','pirate-kit',2,true],
    ['geobukseon','naval/boat-row-large.glb','pirate-kit',2,false],
    ['pattamar','naval/boat-sail-a.glb','pirate-kit',2,true],
    ['kadirga','naval/boat-row-large.glb','pirate-kit',2,true],
    ['corvette','naval/ship-pirate-small.glb','pirate-kit',4,true],
    ['east_indiaman','naval/ship-pirate-large.glb','pirate-kit',6,true],
  ];
  const importer=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  assert.match(importer,/ORIGINAL_MODEL_SOURCE_CHANGED_REUPLOAD/,'modified GLB must be registered as new Roblox asset');
  assert.match(importer,/if \(item\.assetType === 'Model' && item\.sourceLicense\)/,'model reimport requires source evidence');
  assert.match(importer,/old\.sourceSha256 !== sourceSha256/,'source-evidence changes must force reimport');
  assert.match(importer,/MARE_ASSET_REPLACEMENT_ROLLBACK=OLD_IDS_PRESERVED/,'failed model reimport must restore old ID');
  assert.match(importer,/current\?\.usePermissionGranted !== true/,'new model cannot pass without Universe permission');
  const port=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/PortScene.luau','utf8');
  const battle=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/NavalBattle.luau','utf8');
  const parseGlb=(data,label)=>{
    assert.equal(data.subarray(0,4).toString('utf8'),'glTF',label+' header');
    assert.equal(data.readUInt32LE(4),2,label+' format');
    assert.equal(data.readUInt32LE(8),data.length,label+' byte length');
    const jsonLength=data.readUInt32LE(12);
    assert.equal(data.readUInt32LE(16),0x4e4f534a,label+' JSON chunk');
    const gltf=JSON.parse(data.subarray(20,20+jsonLength).toString('utf8'));
    const binOffset=28+jsonLength;
    assert.equal(data.readUInt32LE(24+jsonLength),0x004e4942,label+' BIN chunk');
    const binLength=data.readUInt32LE(20+jsonLength);
    assert.equal(binOffset+binLength,data.length,label+' BIN length');
    assert.ok(gltf.buffers[0].byteLength<=binLength,label+' glTF buffer bounds');
    for(const view of gltf.bufferViews){
      assert.ok((view.byteOffset||0)+view.byteLength<=gltf.buffers[0].byteLength,label+' view outside buffer');
    }
    return {gltf,bin:data.subarray(binOffset,binOffset+binLength)};
  };
  for(const [ship,source,pack,originalMeshCount,hasSail] of cases){
    const original=fs.readFileSync(root+'/assets/'+source);
    const file=root+'/assets/naval/'+ship+'-custom.glb';
    const data=fs.readFileSync(file);
    const meta=JSON.parse(fs.readFileSync(file+'.license.json','utf8'));
    const before=parseGlb(original,ship+' source');
    const after=parseGlb(data,ship+' custom');
    const originalBlob=createHash('sha1').update('blob '+original.length+String.fromCharCode(0)).update(original).digest('hex');
    assert.equal(meta.license,'CC0-1.0',ship+' license');
    assert.equal(meta.author,'Kenney',ship+' author');
    assert.equal(meta.source,'https://kenney.nl/assets/'+pack,ship+' pack');
    assert.equal(meta.sourceAsset,root+'/assets/'+source,ship+' original path');
    assert.equal(meta.sourceGitBlobSha,originalBlob,ship+' original Git blob');
    assert.equal(meta.originalSha256,createHash('sha256').update(original).digest('hex'),ship+' source SHA256');
    assert.equal(meta.sourceSha256,createHash('sha256').update(data).digest('hex'),ship+' derived SHA256');
    assert.equal(after.gltf.meshes.length>originalMeshCount,true,ship+' rebuilt geometry');
    assert.equal(before.gltf.meshes.length,originalMeshCount,ship+' original mesh baseline');
    assert.deepEqual(after.gltf.meshes.slice(0,originalMeshCount),before.gltf.meshes,ship+' source mesh must survive');
    assert.ok(after.bin.subarray(0,before.bin.length).equals(before.bin),ship+' original binary must survive');
    const extra=after.gltf.meshes.slice(originalMeshCount);
    const addedTriangles=extra.reduce((n,m)=>n+m.primitives.reduce((s,p)=>s+after.gltf.accessors[p.indices].count/3,0),0);
    assert.equal(meta.derivedTriangleCount,addedTriangles,ship+' added triangle provenance');
    if(['pattamar','kadirga','corvette','east_indiaman'].includes(ship)){
      assert.equal(meta.originalMeshCount,originalMeshCount,ship+' source hull baseline');
      assert.ok(addedTriangles>=700,ship+' dedicated vessel reconstruction too simple');
      const expectedGroups={
        pattamar:['wood','linen','red','rope'],
        kadirga:['wood','red','linen','dark'],
        corvette:['wood','metal','dark','linen'],
        east_indiaman:['wood','gold','dark','linen'],
      };
      for(const name of expectedGroups[ship]){
        assert.ok(meta.modelGeometryGroups.includes(name),ship+' missing rebuilt '+name+' geometry');
      }
    }
    if(['carrack','baghlah','sekibune','geobukseon'].includes(ship)){
      assert.equal(meta.originalMeshCount,originalMeshCount,ship+' original mesh baseline');
      assert.ok(meta.derivedTriangleCount>=650,ship+' rebuilt ship visual geometry too small');
      const expectedGroups={
        carrack:['wood','light','red','rope'],
        baghlah:['wood','light','red','rope'],
        sekibune:['wood','light','dark','rope'],
        geobukseon:['wood','metal','green','dark'],
      };
      for(const group of expectedGroups[ship]){
        assert.ok(meta.modelGeometryGroups.includes(group),ship+' missing class-specific geometry: '+group);
      }
      if(ship==='geobukseon'){
        assert.ok(!extra.some(m=>/ custom light$/.test(m.name)),ship+' turtle ship must not inherit a European sail');
      }
    }
    assert.ok(addedTriangles>=(ship==='dhow'?250:300),ship+' geometry changes too small');
    // [함종별 돛] 이전 모델의 'cloth'와 신규 재구성 모델의 실제 천 소재 그룹을 검증한다.
    const newSailClasses=new Set(['carrack','baghlah','sekibune']);
    const hasAddedSails=extra.some(m=>m.name.includes(' cloth') ||
      (newSailClasses.has(ship) && / custom (?:light|red)$/.test(m.name)));
    assert.equal(hasAddedSails,hasSail,ship+' historically correct sail boundaries');
    if(ship==='pirogue'){
      const scene=after.gltf.scenes[after.gltf.scene??0];
      const activeOriginal=scene.nodes.map(i=>after.gltf.nodes[i]).find(n=>n.name==='canoe');
      assert.ok(activeOriginal,'dugout source mesh must appear in the active glTF scene');
      assert.deepEqual(activeOriginal.scale,[2.15,1.54,4.45],'dugout source hull must align with new oars');
      assert.equal(meta.activeSceneOriginalMeshScaleVerified,true);
    }
    assert.equal(meta.authenticOriginalBinaryVerified,true);
    assert.equal(meta.originalMeshesPreserved,true);
    assert.equal(meta.structuralGlbVerified,true);
    assert.equal(meta.actualRobloxRuntimeVerified,false);
    assert.equal(meta.visualQualityApproved,false);
    assert.equal(meta.robloxPublishedVerified,false);
    // [등록 자산 연결] 실제 등록표의 동일 원본 SHA·Model 형식·Universe 권한이 모두 확인된 함종만
    // 기존 AssetIds 동적 경로로 진입한다. 미등록 외형은 새 고유 모델로 위장해 연결할 수 없다.
    const registered=JSON.parse(fs.readFileSync(root+'/assets-registered.json','utf8')).assets['Naval/'+ship+'-custom'];
    const verified=registered?.assetType==='Model' && registered?.usePermissionGranted===true
      && registered?.sourceSha256===meta.sourceSha256
      && /^[1-9][0-9]*$/.test(String(registered?.assetId||''));
    if(verified){
      assert.match(port,/if AssetIds\["Naval\/" \.\. meshName\] then[\s\S]*SHIP_MESH\[shipId\] = meshName/,
        ship+' must use original harbor mesh through registered AssetIds');
      assert.match(battle,/if AssetIds\["Naval\/" \.\. meshName\] then[\s\S]*PLAYER_SHIP\[shipId\] = meshName/,
        ship+' must use original naval mesh through registered AssetIds');
    }else{
      assert.ok(!port.includes('SHIP_MESH.'+ship+' = "'+ship+'-custom"'),ship+' unverified harbor art must not activate');
      assert.ok(!battle.includes('PLAYER_SHIP.'+ship+' = "'+ship+'-custom"'),ship+' unverified battle art must not activate');
    }
  }
});

// [외부 CC0 실물 선체] 포르투갈 나우는 다운로드된 원본 갈레온의 메시/바이너리를 보존한 개조본만 등록한다.
test('Mare external CC0 nau original hull and Roblox registration integrity',()=>{
  const root='roblox-games/mare-essentia';
  const src=root+'/assets/naval/nau-source.glb';
  const file=root+'/assets/naval/nau-custom.glb';
  const proof=file+'.license.json';
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  assert.ok(uploader.includes('https://grab3d.com/dl/galleon/galleon-light.glb'));
  assert.ok(uploader.includes('MARE_NAU_EXTERNAL_CC0_HULL_DERIVED'));
  assert.ok(uploader.includes("if (kind === 'Naval' && f === 'nau-source.glb') continue;"));
  assert.ok(workflow.includes('assets/naval/nau-source.glb'));
  assert.ok(workflow.includes('assets/naval/nau-custom.glb'));
  if(!fs.existsSync(src)){
    assert.equal(fs.existsSync(file),false,'derived model without saved external original');
    assert.equal(fs.existsSync(proof),false,'derived evidence without saved external original');
    return; // GitHub PR 단계에서는 다운로드하지 않는다. 등록 직후 같은 검사를 다시 실행한다.
  }
  const original=fs.readFileSync(src),custom=fs.readFileSync(file);
  const meta=JSON.parse(fs.readFileSync(proof,'utf8'));
  const parse=(b)=>{
    assert.equal(b.toString('ascii',0,4),'glTF');
    assert.equal(b.readUInt32LE(4),2);
    assert.equal(b.readUInt32LE(8),b.length);
    const len=b.readUInt32LE(12),at=20+len;
    assert.equal(b.readUInt32LE(16),0x4e4f534a);
    assert.equal(b.readUInt32LE(at+4),0x004e4942);
    assert.equal(at+8+b.readUInt32LE(at),b.length);
    return {gltf:JSON.parse(b.subarray(20,at).toString('utf8')),bin:b.subarray(at+8)};
  };
  const source=parse(original),derived=parse(custom);
  const sha=b=>createHash('sha256').update(b).digest('hex');
  assert.equal(original.length,1196260,'external original must match official light model size');
  assert.equal(meta.license,'CC0-1.0');
  assert.equal(meta.author,'Grab3D');
  assert.equal(meta.source,'https://grab3d.com/dl/galleon/galleon-light.glb');
  assert.equal(meta.sourcePage,'https://grab3d.com/models/vehicles/galleon/');
  assert.equal(meta.sourceAsset,src);
  assert.equal(meta.originalSha256,sha(original));
  assert.equal(meta.sourceSha256,sha(custom));
  assert.equal(meta.originalMeshCount,source.gltf.meshes.length);
  assert.equal(meta.authenticOriginalBinaryVerified,true);
  assert.equal(meta.originalMeshesPreserved,true);
  assert.equal(meta.structuralGlbVerified,true);
  assert.equal(meta.actualRobloxRuntimeVerified,false);
  assert.equal(meta.visualQualityApproved,false);
  assert.ok(meta.derivedTriangleCount>=550);
  assert.deepEqual(meta.modelGeometryGroups,['wood','linen','rope']);
  assert.deepEqual(derived.gltf.meshes.slice(0,source.gltf.meshes.length),source.gltf.meshes,
    'external source hull must remain unchanged');
  assert.ok(derived.bin.subarray(0,source.bin.length).equals(source.bin),
    'external source geometry bytes must remain unchanged');
  assert.equal(derived.gltf.meshes.length,source.gltf.meshes.length+3);
  assert.ok(derived.gltf.meshes.some(m=>m.name==='nau mizzen lateen cloth'));
  assert.ok(derived.gltf.meshes.some(m=>m.name==='nau mizzen oak mast and lateen yard'));
  assert.ok(derived.gltf.meshes.some(m=>m.name==='nau mizzen ropes and rigging'));
  const ledger=JSON.parse(fs.readFileSync(root+'/assets-registered.json','utf8'));
  const reg=ledger.assets['Naval/nau-custom'];
  assert.ok(reg?.assetId,'nau Roblox ID must be issued by the actual existing uploader');
  assert.equal(reg.assetType,'Model');
  assert.equal(reg.usePermissionGranted,true,'universe use permission must be confirmed');
  assert.equal(reg.sourceSha256,sha(custom));
  const lua=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/AssetIds.luau','utf8');
  assert.ok(lua.includes('["Naval/nau-custom"] = '+reg.assetId));
  const port=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/PortScene.luau','utf8');
  const battle=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/NavalBattle.luau','utf8');
  assert.ok(!port.includes('nau-custom')&&!battle.includes('nau-custom'),
    'runtime-unverified ship art must not activate in player gameplay');
});


// [인도양 실물 선체] 실제 공개 CC0 나무배 바이너리를 보존하고 3개 서로 다른 상선형으로 제작한 뒤 등록한다.
test('Mare external CC0 coastal original hull and Roblox registration integrity',()=>{
  const root='roblox-games/mare-essentia';
  const src=root+'/assets/naval/rowboat-source.glb';
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  assert.ok(uploader.includes('https://grab3d.com/dl/rowboat/rowboat.glb'));
  assert.ok(uploader.includes('MARE_COASTAL_EXTERNAL_CC0_HULL_DERIVED'));
  assert.ok(uploader.includes('sourceBytes.length!==1160296'), 'published CC0 source size pin is mandatory');
  assert.ok(uploader.includes('original.length!==1160296'), 'cached CC0 source size pin is mandatory');
  assert.ok(uploader.includes("if (kind === 'Naval' && f === 'rowboat-source.glb') continue;"));
  assert.ok(workflow.includes('assets/naval/rowboat-source.glb'));
  for(const ship of ['jahazi','kotia','mtepe']){
    assert.ok(workflow.includes('assets/naval/'+ship+'-custom.glb'));
    assert.ok(workflow.includes('assets/naval/'+ship+'-custom.glb.license.json'));
  }
  if(!fs.existsSync(src)){
    for(const ship of ['jahazi','kotia','mtepe']){
      assert.equal(fs.existsSync(root+'/assets/naval/'+ship+'-custom.glb'),false);
      assert.equal(fs.existsSync(root+'/assets/naval/'+ship+'-custom.glb.license.json'),false);
    }
    return; // PR 단계에서 무허가 다운로드 없이 코드 검증; 본 작업은 기존 Open Cloud 등록 단계.
  }
  const sha=b=>createHash('sha256').update(b).digest('hex');
  const parse=b=>{
    assert.equal(b.toString('ascii',0,4),'glTF');
    assert.equal(b.readUInt32LE(4),2);
    assert.equal(b.readUInt32LE(8),b.length);
    assert.equal(b.readUInt32LE(16),0x4e4f534a);
    const size=b.readUInt32LE(12),at=20+size;
    assert.equal(b.readUInt32LE(at+4),0x004e4942);
    assert.equal(b.readUInt32LE(at)+at+8,b.length);
    const model=JSON.parse(b.subarray(20,at).toString('utf8'));
    const bin=b.subarray(at+8);
    assert.ok(model.meshes?.length>=2);
    for(const view of model.bufferViews)
      assert.ok((view.byteOffset||0)+view.byteLength<=model.buffers[0].byteLength);
    return {model,bin};
  };
  const original=fs.readFileSync(src),before=parse(original);
  assert.equal(original.length,1160296,'real external CC0 GLB must match Grab3D public manifest');
  const ledger=JSON.parse(fs.readFileSync(root+'/assets-registered.json','utf8'));
  const lua=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/AssetIds.luau','utf8');
  const hashes=new Set();
  for(const ship of ['jahazi','kotia','mtepe']){
    const file=root+'/assets/naval/'+ship+'-custom.glb';
    const custom=fs.readFileSync(file),meta=JSON.parse(fs.readFileSync(file+'.license.json','utf8'));
    const after=parse(custom);
    assert.equal(meta.license,'CC0-1.0');
    assert.equal(meta.author,'Grab3D');
    assert.equal(meta.source,'https://grab3d.com/dl/rowboat/rowboat.glb');
    assert.equal(meta.sourcePage,'https://grab3d.com/models/vehicles/rowboat/');
    assert.equal(meta.sourceAsset,src);
    assert.equal(meta.originalSha256,sha(original));
    assert.equal(meta.sourceSha256,sha(custom));
    assert.equal(meta.originalMeshCount,before.model.meshes.length);
    assert.equal(meta.authenticOriginalBinaryVerified,true);
    assert.equal(meta.originalMeshesPreserved,true);
    assert.equal(meta.structuralGlbVerified,true);
    assert.equal(meta.actualRobloxRuntimeVerified,false);
    assert.equal(meta.visualQualityApproved,false);
    assert.equal(meta.robloxPublishedVerified,false);
    assert.ok(meta.derivedTriangleCount>=1400,ship+' must have substantial reconstructed geometry');
    for(const group of ['wood','edge','linen','rope','carved'])
      assert.ok(meta.modelGeometryGroups.includes(group),ship+' missing material group '+group);
    assert.deepEqual(after.model.meshes.slice(0,before.model.meshes.length),before.model.meshes);
    assert.ok(after.bin.subarray(0,before.bin.length).equals(before.bin),ship+' original binary must survive');
    assert.ok(after.model.meshes.some(m=>m.name===ship+' joined curved outer hull planks'));
    assert.ok(after.model.meshes.some(m=>m.name===ship+' timber gunwale and ribs'));
    assert.ok(after.model.meshes.some(m=>m.name===ship+' handworked open cargo deck and timber boxes'));
    assert.ok(after.model.meshes.some(m=>m.name===ship+' individual teak strakes and outer wooden wales'));
    assert.ok(after.model.meshes.some(m=>m.name===ship+' coir cargo lashings and gunwale knots'));
    assert.ok(after.model.meshes.some(m=>m.name===ship+' aft steer oar and horizontal tiller'));
    assert.ok(after.model.nodes.some(n=>n.name===ship+' original CC0 clinker hull enlarged'
      && Array.isArray(n.matrix) && n.matrix.length===16),
      ship+' original GLB Y-up coordinates not normalized');
    assert.ok(after.model.nodes.some(n=>n.name===ship+' oriented +X bow +Y up'));
    if(ship==='jahazi'){
      assert.ok(after.model.meshes.some(m=>m.name==='jahazi Swahili jahazi makuti palm leaf roof'));
      assert.ok(after.model.meshes.some(m=>m.name==='jahazi jahazi woven cargo curtain ties'));
      assert.ok(after.model.meshes.some(m=>m.name==='jahazi large Swahili jahazi billowed lateen sail cloth'));
      assert.ok(!after.model.meshes.some(m=>/jahazi mizzen trade sail/.test(m.name)),
        'jahazi cargo dhow must have historically appropriate single main sail');
    }else if(ship==='kotia'){
      assert.ok(after.model.meshes.some(m=>m.name==='kotia Malabar kotia high main lateen cloth'));
      assert.ok(after.model.meshes.some(m=>m.name==='kotia kotia arched stern and carved parrot head stem'));
      assert.ok(after.model.meshes.some(m=>m.name==='kotia Malabar kotia aft trade lateen cloth'));
      assert.equal(after.model.meshes.filter(m=>/kotia rectangular pepper hold hatch/.test(m.name)).length,2);
    }else{
      assert.ok(after.model.meshes.some(m=>m.name==='mtepe stitched Swahili sewn plank seams'));
      assert.ok(after.model.meshes.some(m=>m.name==='mtepe woven rectangular Swahili mtepe mat sail'));
      assert.ok(after.model.meshes.some(m=>m.name==='mtepe mtepe flat broad square wooden stern transom'));
      assert.ok(after.model.meshes.some(m=>m.name==='mtepe mtepe carved paired prow eyes'));
      assert.ok(after.model.meshes.some(m=>m.name==='mtepe mtepe three handwoven red pennants'));
    }
    const added=after.model.meshes.slice(before.model.meshes.length)
      .flatMap(m=>m.primitives).reduce((sum,p)=>sum+after.model.accessors[p.indices].count/3,0);
    assert.equal(meta.derivedTriangleCount,added);
    hashes.add(sha(custom));
    const reg=ledger.assets['Naval/'+ship+'-custom'];
    assert.ok(reg?.assetId,ship+' missing real Roblox Open Cloud asset ID');
    assert.equal(reg.assetType,'Model');
    assert.equal(reg.usePermissionGranted,true);
    assert.equal(reg.sourceSha256,sha(custom));
    assert.ok(lua.includes('["Naval/'+ship+'-custom"] = '+reg.assetId));
  }
  assert.equal(hashes.size,3,'3 ships must not share identical derivative model');
  const port=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/PortScene.luau','utf8');
  const battle=fs.readFileSync(root+'/src/ReplicatedStorage/Shared/NavalBattle.luau','utf8');
  for(const ship of ['jahazi','kotia','mtepe'])
    assert.ok(!port.includes(ship+'-custom')&&!battle.includes(ship+'-custom'),
      'unverified mobile model may not be activated in gameplay: '+ship);
});

// [36척 V5 선박 재질·배색 회귀] 원본 GLB 팔레트와 실제 로더·모바일 미리보기가 일치해야 한다.
test('Mare V5 original 38 material colors and wood cloth metal visuals survive Roblox import', () => {
  const root='roblox-games/mare-essentia';
  const generator=fs.readFileSync('tools/mare-essentia-ship-v5.py','utf8');
  const loader=fs.readFileSync(root+'/src/ServerScriptService/AssetLoader.server.luau','utf8');
  const ui=fs.readFileSync(root+'/src/StarterPlayer/Game.client.luau','utf8');
  const idRows=[...generator.matchAll(/'(\w+)':\[(\d+),(\d+),(\d+),255\]/g)];
  const paletteBlock=generator.split('PALETTE={')[1].split('\n}')[0];
  const colors=[...paletteBlock.matchAll(/'(\w+)':\[(\d+),(\d+),(\d+),255\]/g)];
  assert.equal(colors.length,38,'original 38-color design palette cannot be lost');
  assert.ok(idRows.length>=38,'original hull/sail palette remains in the producer');
  for(const [,key,r,g,b] of colors){
    assert.ok(loader.includes(key+' = Color3.fromRGB('+r+', '+g+', '+b+')'),key+' original GLB tone must be restored');
  }
  assert.match(generator,/node_name=self\.id\+'_'\+role\+'_'\+mat/,'GLB imports have traceable per-part material names');
  assert.match(loader,/local function restoreShipV5Materials\(model, assetName\)/);
  assert.match(loader,/assetName:match\("%-v5\$"\) or assetName:match\("%-v5%-mobile\$"\)/,'only own V5 models should be repainted');
  assert.match(loader,/piece\.Name:lower\(\):match\("_\(\[%w\]\+\)\$"\)/,'original material suffix must be recovered');
  for(const material of ['WoodPlanks','Fabric','Metal','Glass'])
    assert.ok(loader.includes('Enum.Material.'+material),'distinct physical surface finish '+material);
  assert.match(loader,/piece\.Color = color/);
  assert.match(loader,/if not textured then[\s\S]*?piece\.Material = finish/,'preserve uploaded PBR color maps');
  assert.match(loader,/if surface then surface\.Color = color end/,'restore original PBR tint when maps are missing');
  assert.doesNotMatch(loader,/piece\.TextureID\s*=\s*""/,'do not destroy real ship textures');
  assert.match(loader,/shipColorModels \+= 1/,'track whether registered models are actually colored');
  assert.match(loader,/MareShipV5ColorAudit/,'Studio can inspect remaining uncolored parts');
  assert.match(ui,/SHIP_ICON\[blueprint\.id\] = \{ "Naval", if touch and AssetIds\["Naval\/" \.\. light\] then light else model \}/);
  assert.match(ui,/if \(kind == "Cargo" or kind == "Naval"\) and group and asset and knownId then/,'delayed ship models appear in preview');
  assert.match(ui,/local regionMaterials = \{/);
  assert.match(ui,/local regionPaint = \{/);
  assert.match(ui,/if icon then withIcon\(row, icon\[1\], icon\[2\], icon\[3\], 76\) end/,'all 36 cards show small distinct models');
  assert.match(ui,/local contentHeight = layout\.AbsoluteContentSize\.Y/,'measure current description content');
  assert.match(ui,/local textHeight = math\.max\(contentHeight \+ 12, iconHeight\)/,'descriptions and icons grow with content to avoid mobile clipping');
  assert.match(ui,/if stackIcon then textHeight = iconHeight \+ contentHeight \+ 12 end/,'narrow rows reserve vertical space for both icon and description');
  assert.match(ui,/local footerHeight = row:GetAttribute\("FooterHeight"\) or 0/,'measure current footer');
  assert.match(ui,/local targetHeight = math\.max\(minH, textHeight \+ footerHeight \+ \(if narrow then buttonRows \* 60 \+ 6 else 0\)\)/,'row height preserves content, footer and narrow action buttons');
  assert.match(ui,/if row\.Size\.Y\.Offset ~= targetHeight then row\.Size = UDim2\.new\(1, -6, 0, targetHeight\) end/,'actual row resizes to measured content');
  assert.match(ui,/if kind == "Naval" then Color3\.fromRGB\(135, 140, 145\)/,'neutral ship lighting reveals materials');
});

// [개조 실물] 활성 장부의 정확한 조합만 선택하며 기존 미장착/원본 모델을 보호한다.
test('Mare registered refit exact combination shared by shipyard, harbor, voyage and battle',()=>{
  const root='roblox-games/mare-essentia/src/';
  const ships=fs.readFileSync(root+'ReplicatedStorage/Shared/Ships.luau','utf8');
  const port=fs.readFileSync(root+'ReplicatedStorage/Shared/PortScene.luau','utf8');
  const battle=fs.readFileSync(root+'ReplicatedStorage/Shared/NavalBattle.luau','utf8');
  const ui=fs.readFileSync(root+'StarterPlayer/Game.client.luau','utf8');
  const select=ships.split('local function refitModelName(')[1].split('\nend')[0];
  assert.ok(select.includes('CannonById[cannonId or "basic"]'));
  assert.ok(select.includes('not Plating[level]'));
  assert.ok(select.includes('shipId .. "-refit-" .. cannon.id .. "-p" .. tostring(level)'));
  assert.ok(select.includes('if assetIds["Naval/" .. name] then name else nil'));
  assert.ok(ships.includes('if model:GetAttribute("MareShipRefitModel") then return 0 end'));
  assert.ok(port.includes('ShipDefs.refitModelName(shipId, refit.cannonId, refit.plating, AssetIds)'));
  assert.ok(port.includes('if not upgraded and refitName and not exactVariant then'));
  assert.ok(port.includes('latestName == refitName and pcall'));
  assert.ok(port.includes('replacement:GetAttribute("MareShipV5Model") == target'));
  assert.ok(port.includes('if camera and (AssetIds["Naval/" .. full] or AssetIds["Naval/" .. light] or refitName)'));
  assert.ok(port.includes('if not source and not current then'),'late exact V5 replaces initial old ship');
  assert.ok(port.includes('if target == refitName then refit else nil'),'available base model can recover before exact refit arrives');
  assert.ok(port.includes('not settled and ready and (specAsset[2] ~= "barrel"'),'harbor cargo recovers when exact template arrives');
  assert.ok(port.includes('not settled and ready and (spec[1] ~= "Cargo"'),'quay cargo recovers before global settle');
  const loader=fs.readFileSync(root+'ServerScriptService/AssetLoader.server.luau','utf8');
  assert.ok(loader.includes('["Naval/caravel-v5"] = true, ["Naval/caravel-v5-mobile"] = true'));
  assert.ok(loader.includes('MareLondonSourceColorsRestored') && loader.includes('MareLondonSourceColorsUnresolved'));
  assert.ok(loader.includes('local entry = slots[name] and palette[name]'));
  assert.ok(loader.includes('if entry and not mapped then'),'unknown parts and existing maps remain protected');
  assert.ok(battle.includes('ShipDefs.refitModelName(shipId, refit.cannonId, refit.plating, AssetIds)'));
  assert.ok(battle.includes('opts.shipId, nil, opts.shipRefit)'));
  assert.ok(battle.includes('^([%w_]+)%-refit%-[%w_]+%-p[0-3]
  assert.ok(battle.includes('if not selectedRefit and not textured and d.Transparency < 0.95'), 'registered refit keeps original untextured materials as well as PBR maps');
  assert.ok(battle.includes('local first, second = if preferMobile then mobileName else fullName, if preferMobile then fullName else mobileName'));
  assert.ok(battle.includes('tpl = group and AssetIds["Naval/" .. first] and group:FindFirstChild(first)'));
  assert.ok(battle.includes('tpl = group and AssetIds["Naval/" .. second] and group:FindFirstChild(second)'));
  assert.ok(ui.includes('ShipsData.refitModelName(shipRefit.id, shipRefit.cannonId, shipRefit.plating, AssetIds)'));
  for(const code of [ships,port,battle,ui]) assert.ok(!code.includes('assets-refined-pending.json'),'unbound registration must never supply gameplay');
});

// [해상전투 버튼 원화] 승인된 투명 단독 PNG만 기존 Q/E/가속 조작에 연결한다.
test('Mare naval battle uses approved HUD images by skill and no colored ship outlines without changing controls',()=>{
  const pathBase='roblox-games/mare-essentia/';
  const naval=fs.readFileSync(pathBase+'src/ReplicatedStorage/Shared/NavalBattle.luau','utf8');
  const approved=JSON.parse(fs.readFileSync(pathBase+'assets/APPROVED_IMAGES.json','utf8')).approved;
  const upload=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const originals=['naval_skill','naval_fire','naval_speed'];
  for(const name of originals){
    const png=fs.readFileSync(pathBase+'assets/icons/'+name+'.png');
    assert.equal(png.subarray(0,8).toString('hex'),'89504e470d0a1a0a',name+':PNG');
    assert.equal(png.readUInt32BE(16),512,name+':width');
    assert.equal(png.readUInt32BE(20),512,name+':height');
    assert.ok(png[25]===6 || png[25]===3 && png.includes(Buffer.from('tRNS')),name+':alpha');
    assert.equal(createHash('sha256').update(png).digest('hex'),approved['Menu/'+name],name+':approval');
    assert.ok(upload.includes("'"+name+".png'"),name+':original-license');
    assert.ok(naval.includes('Menu/'+name),name+':image-binding');
  }
  assert.match(naval,/local speedBtn\s+do\s+local compact = MOBILE_VFX and \(battleViewport\.X < 520 or battleViewport\.X <= battleViewport\.Y\)\s+local size = if compact then MobileUI\.AuxCompact elseif MOBILE_VFX then MobileUI\.AuxNormal else 60\s+local right = if thumbLandscape then -24 - MobileUI\.AttackNormal - MobileUI\.Gap \* 2 else -24\s+speedBtn = mkBtn\("가속", UDim2\.new\(1, right, 1, -24\),\s*UDim2\.fromOffset\(size, size\), Vector2\.new\(1, 1\), "Menu\/naval_speed"\)\s+end/);
  const mobileSpec=fs.readFileSync(pathBase+'src/ReplicatedStorage/Shared/MobileUI.luau','utf8');
  for(const key of ['AuxCompact','AuxNormal']) {
    const size=Number(mobileSpec.match(new RegExp('\\b'+key+'\\s*=\\s*(\\d+)'))?.[1]);
    assert.ok(size>=44 && size<=60,key+': touch target remains bounded');
  }
  assert.match(naval,/local iconKey = if sk\.id == "fire" then "Menu\/naval_fire"\s+elseif sk\.id == "dash" then "Menu\/chart_anchor"\s+elseif sk\.id == "guard" then "Menu\/cc0_shield"\s+elseif sk\.id == "evade" then "Menu\/chart_compass"\s+else "Menu\/naval_skill"/);
  const registered=JSON.parse(fs.readFileSync(pathBase+'assets-registered.json','utf8')).assets;
  for(const key of ['Menu/chart_anchor','Menu/cc0_shield','Menu/chart_compass']){
    assert.match(approved[key],/^[a-f0-9]{64}$/);
    assert.match(String(registered[key].assetId),/^\d+$/);
  }
  assert.doesNotMatch(naval,/NavalNightIdentification|nightOutline/);
  assert.match(naval,/sh\.model:SetAttribute\("NavalShipRole", if enemy then "enemy" elseif sh == me then "flagship" else "ally"\)/);
  assert.match(naval,/lamp\.Enabled = folder:GetAttribute\("NavalTimePhase"\) == "night"/);
  assert.match(naval,/sh\.nightLamp\.Enabled = folder:GetAttribute\("NavalTimePhase"\) == "night" and not sink/);
  assert.match(naval,/speedBtn\.Activated:Connect\(function\(\)/);
  assert.match(naval,/throttle = if throttle >= 1 then 0\.45 elseif throttle > 0\.4 then 0 else 1/);
  assert.match(naval,/local interactable = ready and phase == "duel" and not opts\.cardOnly and not opts\.card/);
  assert.match(naval,/if b\.Interactable ~= interactable then b\.Interactable = interactable end/);
  assert.match(naval,/if now < skillReady\[sk\.id\] or opts\.cardOnly/);
  assert.match(naval,/local art = b:FindFirstChild\("NavalButtonArtwork"\)/);
  const skill=naval.slice(naval.indexOf('function FX.skill('),naval.indexOf('function FX.shipFire('));
  assert.match(skill,/if id ~= "dash" and id ~= "evade" then return end/);
  assert.doesNotMatch(skill,/FX\.shockRing|PointLight|tex = "fire"/);
  assert.match(skill,/sh\.skillWakeUntil = os\.clock\(\) \+ dur/);
  assert.match(skill,/sh\.skillWakeBoost = if id == "dash" then 1\.35 else 1\.2/);
  assert.match(naval,/if now < \(sh\.skillWakeUntil or 0\) then\s+waveBoost = math\.min\(1\.8, waveBoost \* \(sh\.skillWakeBoost or 1\)\)/);
  assert.match(naval,/FX\.burst\(from \+ dir \* 0\.8, dir,/);
  assert.match(naval,/FX\.muzzle\(from, flightDelta\.Unit, style, nc\)/);
  const guard=naval.slice(naval.indexOf('if toPlayer and os.clock() < skillUntil.guard then'),naval.indexOf('if toPlayer then\n\t\t\tnavalSay("duty_pump"'));
  assert.match(guard,/me\.nextGuardCue = os\.clock\(\) \+ 0\.65/);
  assert.match(guard,/FX\.shockRing\(impact, Color3\.fromRGB\(230, 239, 240\), 7, 0\.28\)/);
  assert.match(guard,/end\s+return\s+end/);
});


// [도시 자동 사건·카드 원더 차단] 수동으로 듣는 이야기는 유지하고 같은 방문의 자동 씬만 절제한다.
test('Mare first card has no forced wonder and spontaneous port events are limited to one',()=>{
  const root='roblox-games/mare-essentia/src/ServerScriptService/Services/';
  const discovery=fs.readFileSync(root+'Discovery.luau','utf8');
  const cardGrant=discovery.slice(discovery.indexOf('local function grantCard('),discovery.indexOf('-- [발견] 항구 도착만으로'));
  assert.ok(cardGrant.includes('state.discovered[cardId] = true'),'card rewards still update canonical discovery');
  assert.ok(cardGrant.includes('S.Cardbook.reward(state, "discover"'),'card-drop probability unchanged');
  assert.doesNotMatch(cardGrant,/state\.pendingScene\s*=\s*cardId/,'first and later cards do not summon a blocking wonder movie');
  const quest=fs.readFileSync(root+'Quest.luau','utf8');
  const arrive=quest.slice(quest.indexOf('local function arrivalHooks('),quest.indexOf('-- 항구에 도착하면 받아 둔'));
  for(const token of ['S.History.tick(state)','local offered = offer(state, msgs, "주점에서 소문을 들었다")',
    'S.Chronicle.arrive(state, msgs)','S.Story.autoTrigger(state, msgs)','state._autoEventPort = state.portId'])
    assert.ok(arrive.includes(token),'arrival keeps existing responsibility: '+token);
  assert.ok(arrive.indexOf('S.History.tick(state)')<arrive.indexOf('local offered = offer('));
  assert.ok(arrive.indexOf('local offered = offer(')<arrive.indexOf('S.Chronicle.arrive(state, msgs)'));
  assert.ok(arrive.indexOf('S.Chronicle.arrive(state, msgs)')<arrive.indexOf('S.Story.autoTrigger(state, msgs)'));
  assert.match(arrive,/if offered then[\s\S]*?state\._autoEventPort = state\.portId[\s\S]*?return/);
  assert.match(arrive,/if S\.Chronicle and S\.Chronicle\.arrive\(state, msgs\) then[\s\S]*?return/);
  const history=fs.readFileSync(root+'History.luau','utf8');
  assert.match(history,/if state\._autoEventPort == state\.portId then return nil end/);
  assert.match(history,/h\.seen\[ev\.id\] = math\.floor\(idx\)[\s\S]*?state\._autoEventPort = state\.portId/);
  assert.match(history,/h\.pending = best\.id/,'unseen history is deferred, not marked as seen');
  const payout=quest.slice(quest.indexOf('local function payout('),quest.indexOf('function handlers.Claim('));
  assert.match(payout,/quest\.id ~= "q_first_discovery"/,'first discovered card pays rewards without the passive First Discovery quest movie');
  assert.match(payout,/state\.quests\.done\[quest\.id\] = true/,'auto quest still completes');
  assert.match(payout,/state\.coins \+= quest\.rewardCoins/,'coins are still granted');
  assert.match(payout,/state\.fame \+= quest\.rewardFame/,'fame is still granted');
  assert.match(payout,/not AUTO_KINDS\[quest\.kind\]/,'manual quest completion cutscenes remain unchanged');
  assert.match(payout,/state\._autoEventPort ~= state\.portId and not \(state\.history and state\.history\.pending\)/,'spontaneous end scenes yield to queued history and obey one per visit');
  assert.match(arrive,/state\._autoEventPort = nil/,'leaving then reentering a port resets only the transient one-visit throttle');
  const story=fs.readFileSync(root+'Story.luau','utf8');
  assert.match(story,/function handlers\.PlayStory\(state, p\)/,'player-initiated story stays intact');
  assert.match(quest,/local function offer\(state, msgs, how, personId\)/,'player initiated quests preserved');
});

// Dropbox 후보의 수동 QA도 실제 동일 SHA의 GitHub Actions 검사로 검증한다.
test('Mare Dropbox candidate recognizes exact successful check runs without weakening native merge protection',()=>{
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  const block=workflow.slice(workflow.indexOf('      - name: Open reviewed Dropbox candidate PR'),workflow.indexOf('      - name: Check reviewed animal originals'));
  assert.ok(block.includes("'/commits/'+head+'/check-runs?filter=latest&per_page=100'"));
  assert.ok(block.includes("row.get('head_sha')==head"));
  assert.ok(block.includes("row.get('app',{}).get('slug')=='github-actions'"));
  assert.ok(block.includes("str(row.get('details_url','')).startswith(prefix)"));
  assert.ok(block.includes('CARD_DROPBOX_REQUIRED_CHECK_RUN_NOT_VERIFIED:'));
  assert.ok(block.includes('CARD_DROPBOX_CHECK_RUN_PENDING_OR_FAILED'));
  assert.ok(block.includes('gh pr checks "$pr" --repo "$GITHUB_REPOSITORY" --required'));
  assert.ok(block.includes("no checks reported on the '$CARD_BRANCH' branch"));
  assert.ok(block.includes("no required checks reported on the '$CARD_BRANCH' branch"));
  const guard=block.split('\n').find(line=>line.includes('if [[ "$required_checks" !='));
  assert.ok(guard);
  const script='CARD_BRANCH=exact-candidate\nrequired_checks="$1"\n'+guard+'\nexit 1\nfi\nexit 0\n';
  for(const prefix of ['no checks reported','no required checks reported'])
    assert.doesNotThrow(()=>execFileSync('bash',['-c',script,'--',prefix+" on the 'exact-candidate' branch"]));
  for(const message of ["no required checks reported on the 'other' branch","required check failed","HTTP 403"])
    assert.throws(()=>execFileSync('bash',['-c',script,'--',message]));
  assert.ok(block.includes('gh pr merge "$pr" --repo "$GITHUB_REPOSITORY" --squash --match-head-commit "$head"'));
  assert.ok(!block.includes('--admin'));
  assert.ok(block.indexOf('CARD_DROPBOX_PR_CHECKS_VERIFIED')<block.indexOf('gh pr merge'));
});

test('Mare Dropbox candidate allows only exact post-merge skipped workflows while required checks stay fail closed',()=>{
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  const start=workflow.indexOf('          post_merge_only=');
  const end=workflow.indexOf('          # 수동 실행 검사도',start);
  assert.ok(start>=0&&end>start);
  const gate=workflow.slice(start,end).split('\n').map(line=>line.slice(10)).join('\n');
  const success={status:'completed',conclusion:'success',event:'pull_request'};
  const sync='Roblox Changed Source Runtime Sync', provenance='Vibe2 Merged PR Provenance';
  const skipped={status:'completed',conclusion:'skipped',event:'pull_request'};
  const good={...skipped,path:'.github/workflows/company-roblox-source-drift-sync.yml'};
  const prov={...skipped,path:'.github/workflows/vibe2-merged-pr-provenance.yml'};
  const required={'All Games Development Sync':success,'Vibe QA':success,'Devloop Gates (Mare Essentia)':success};
  const cases=[
    [{...required,[sync]:good,[provenance]:prov},true],
    [{...required,'Vibe QA':skipped},false],
    [{...required,[sync]:{...good,conclusion:'failure'}},false],
    [{...required,[sync]:{...good,status:'in_progress'}},false],
    [{...required,[sync]:{...good,path:'.github/workflows/other.yml'}},false],
    [{...required,[sync]:{...good,event:'workflow_dispatch'}},false],
    [{...required,'unknown skipped check':skipped},false],
  ];
  const program='import json,sys\ncases=json.loads(sys.argv[1])\nfor latest,expected in cases:\n    try:\n'+gate.split('\n').filter(Boolean).map(line=>'        '+line).join('\n')+'\n    except SystemExit:\n        assert not expected\n    else:\n        assert expected\n';
  execFileSync('python3',['-c',program,JSON.stringify(cases)],{encoding:'utf8',timeout:10000});
});

test('Mare Dropbox UI replacement preserves existing verified registration and exact candidate checks',()=>{
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  const stage=workflow.slice(workflow.indexOf('      - name: Stage reviewed Dropbox original'),workflow.indexOf('      - name: Open reviewed Dropbox candidate PR'));
  const pr=workflow.slice(workflow.indexOf('      - name: Open reviewed Dropbox candidate PR'),workflow.indexOf('      - name: Check reviewed animal originals'));
  const recovery=workflow.slice(workflow.indexOf('      - name: Select existing full registration'),workflow.indexOf('      - name: Restore full-color originals'));
  assert.ok(stage.includes("ui = name.startswith('ui_')"));
  assert.ok(stage.includes("relative = 'assets/cardart/'+name+'.png' if ui else"));
  assert.ok(stage.includes("old_raw[25]!=3"));
  assert.ok(stage.includes("previous.get('source')!=str(target)"));
  assert.ok(stage.includes("hashlib.sha256(raw).hexdigest()!=digest"));
  assert.ok(stage.includes("if not ui:"));
  assert.ok(pr.includes("original=root+'cardart/'+name+'.png' if ui else"));
  assert.ok(pr.includes("CARD_DROPBOX_UI_REGISTERED_INDEXED_REQUIRED:"));
  assert.ok(pr.includes("CARD_DROPBOX_UI_PR_PNG_INVALID:"));
  assert.ok(pr.includes("pr['changed_files']!=2"));
  assert.ok(pr.includes("if not ui:"));
  assert.ok(recovery.includes("CARD_UI_APPROVED_REGISTRATION_RECOVERY"));
  assert.ok(recovery.includes("old.get('sourceSha256')==digest"));
  assert.ok(recovery.includes("hashlib.sha256(raw).hexdigest()!=digest"));
  assert.ok(recovery.includes("MARE_MODELS_ONLY=false"));
});

test('Mare indexed PNG audit separates exact registered SHA from archived and pending originals',()=>{
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  const block=workflow.slice(workflow.indexOf('      - name: Audit 256-color indexed'),workflow.indexOf('      - name: Practice and verify approved trade goods'));
  assert.ok(block.includes("hashlib.file_digest(f, 'sha256').hexdigest()"));
  assert.ok(block.includes("row.get('sourceSha256')"));
  assert.ok(block.includes("row.get('assetType') == 'Image'"));
  assert.ok(block.includes("'icons', 'materials', 'menu', 'goods'"));
  assert.ok(block.includes('ART_PALETTE256_REGISTERED_SHA_MATCH'));
  assert.ok(block.includes('ART_PALETTE256_OTHER_SOURCE'));
  assert.ok(block.includes('ART_PALETTE256_REGISTERED_KEYS='));
  assert.ok(block.includes('PNG_INDEXED_HEADER_ONLY_NOT_FULL_COLOR_OR_RUNTIME_AUDIT'));
});


test('강화 자산 미연결 등록 대상은 동일 게임 본편 또는 최신 전용 비공개 검증 장소만 허용',()=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'mare-private-target-'));
  try{
    const source=fs.readFileSync('tools/devloop/register_asset.py','utf8');
    const script=String.raw`import sys,tempfile,pathlib,subprocess,json,shutil,os
root=pathlib.Path(sys.argv[1]); fixture=pathlib.Path(sys.argv[2]); game=fixture/'roblox-games/mare-essentia'; hold=game/'assets/inbox-hold'; hold.mkdir(parents=True); model=hold/'test.glb'; model.write_bytes(b'fixture')
tools=fixture/'tools/devloop'; tools.mkdir(parents=True)
for name in ('register_asset.py','glb_tool.py','glb_preview.py','review_answer.py'):
    shutil.copy2(root/'tools/devloop'/name,tools/name)
policy=fixture/'company-learning'; policy.mkdir(); shutil.copy2(root/'company-learning/platform-release-roadmap.json',policy/'platform-release-roadmap.json')
(game/'experience-target.json').write_text(json.dumps({'gameId':'mare-essentia','universeId':'100','placeId':'200'}))
def git(*args):
    return subprocess.check_output(['git',*args],cwd=fixture,text=True,stderr=subprocess.DEVNULL).strip()
git('init','-b','company-runtime'); git('config','user.name','fixture'); git('config','user.email','fixture@example.invalid'); git('remote','add','origin',str(fixture))
target={'gameId':'mare-essentia','universeId':'101','placeId':'201','verified':True,'dedicated':True,'shared':False,'internalOnly':True,'publicDiscoveryAllowed':False,'visibilityIntent':'PRIVATE_OR_RESTRICTED_TEST_EXPERIENCE','bootstrapState':'PUBLISHED_PRIVATE'}
runtime={'published':True,'validationOnly':True,'releaseClaim':False,'canonicalGameTarget':False,'universeId':'101','placeId':'201','versionNumber':'1','sourceRevision':'a'*40,'artifactIdentity':'sha256:'+'b'*64}
item={'gameId':'mare-essentia','robloxValidationTarget':target,'robloxRuntimeCandidateEvidence':runtime,'robloxSourceCommit':runtime['sourceRevision'],'robloxBuildArtifactIdentity':runtime['artifactIdentity']}
def record(items,refresh=True):
    (fixture/'development-queue.json').write_text(json.dumps({'items':items}))
    git('add','development-queue.json'); git('commit','--allow-empty','-m','fixture'); 
    if refresh: git('update-ref','refs/remotes/origin/company-runtime',git('rev-parse','HEAD'))
def run(u='101',p='201',resume=False):
    r=subprocess.run([sys.executable,str(tools/'register_asset.py'),str(game),'--refined-private-check',str(model),'--target',u,p]+(['--resume'] if resume else []),cwd=fixture,text=True,capture_output=True)
    assert r.returncode!=0
    return r.stdout+r.stderr
record([item])
assert 'TARGET_LEDGER_VERIFIED=101:201:' in run()
assert 'CANONICAL_UNBOUND_TARGET_VERIFIED=100:200:' in run('100','200')
assert 'PREFLIGHT=REJECTED' in run('100','200')  # 대상 승인만으로 후보 등록 승인 아님
record([{**item,'robloxPublicationTarget':{'gameId':'mare-essentia','universeId':'100','placeId':'200'}}]); assert 'CANONICAL_UNBOUND_TARGET_VERIFIED=100:200:' in run('100','200')
record([{**item,'robloxPublicationTarget':{'gameId':'other','universeId':'100','placeId':'200'}}]); assert 'CANONICAL_PUBLICATION_TARGET_MISMATCH' in run('100','200')
record([{**item,'robloxValidationTarget':{**target,'universeId':'100'}}]); assert 'CANONICAL_VALIDATION_TARGET_COLLISION' in run('100','200')
record([item,{'gameId':'other','robloxPublicationTarget':{'placeId':'200'}}]); assert 'OTHER_GAME_TARGET_FORBIDDEN' in run('100','200')
record([item]); record([item],False); assert 'RUNTIME_LEDGER_STALE' in run('100','200')
record([item]); assert 'CANONICAL_TARGET_FORBIDDEN' in run('100','201')
assert 'CANONICAL_TARGET_FORBIDDEN' in run('101','200')
record([{'gameId':'mare-essentia'}]); assert 'VERIFIED_VALIDATION_TARGET_REQUIRED' in run()
record([item,{'gameId':'other','robloxValidationTarget':{'universeId':'101'}}]); assert 'OTHER_GAME_TARGET_FORBIDDEN' in run()
record([item]); record([item],False); assert 'RUNTIME_LEDGER_STALE' in run()
record([item])
import hashlib
digest=hashlib.sha256(b'fixture').hexdigest()
(game/'assets-registered.json').write_text(json.dumps({'assets':{}}))
model=hold/'ship-refit-basic-p0-full.glb'; model.write_bytes(b'fixture')
proof={'derived':True,'sourceSha256':digest,'shipBlueprintId':'ship','cannon':'basic','plating':0,'variant':'full','originalFiles':[{'assetKey':'Naval/ship-v5','repositoryPath':'missing'}]}
def evidence():
    pathlib.Path(str(model)+'.license.json').write_text(json.dumps(proof))
    pathlib.Path(str(model)+'.quality.json').write_text(json.dumps({'selected':digest}))
evidence()
assert 'UNIFIED_MOBILE_CANDIDATE_REQUIRED' in run('100','200')
model=hold/'ship-refit-basic-p0-mobile.glb'; model.write_bytes(b'fixture')
proof['variant']='mobile'; proof['originalFiles'][0]['assetKey']='Naval/ship-v5-mobile'; evidence()
pending=game/'assets-refined-pending.json'
pending.write_text(json.dumps({'gameId':'mare-essentia','universeId':'100','assets':{'Naval/ship-refit-basic-p0':{'sourceSha256':digest}}}))
assert 'UNIFIED_ALREADY_RECORDED' in run('100','200')
pending.write_text(json.dumps({'gameId':'other','universeId':'100','assets':{}}))
assert 'UNIFIED_PENDING_LEDGER_INVALID' in run('100','200')
quality=pathlib.Path(str(model)+'.quality.json'); quality.write_text(json.dumps({'selected':digest,'sourceSha256':'a'*64,'reviewEvidence':{'sheetSha256':'b'*64}}))
review=pathlib.Path(str(model)+'.review'); review.mkdir(); (review/'REVIEW.md').write_text('fixture')
entry={'sourceSha256':digest,'source':str(model.relative_to(fixture)),'parentSha256':'a'*64,'sheetSha256':'b'*64,'qualityReportSha256':hashlib.sha256(quality.read_bytes()).hexdigest(),'reviewSha256':hashlib.sha256((review/'REVIEW.md').read_bytes()).hexdigest(),'assetType':'Model','license':proof.get('license'),'activeBinding':False,'nativeRuntimeVerified':False,'usePermissionGranted':False,'registrationStatus':'UPLOAD_OPERATION_PENDING','operationPath':'operations/known'}
def save_entry():
    pending.write_text(json.dumps({'gameId':'mare-essentia','universeId':'100','assets':{'Naval/ship-refit-basic-p0':entry}}))
save_entry()
assert 'UNIFIED_ALREADY_RECORDED' in run('100','200')
assert 'PREFLIGHT=REJECTED: REFINED_PRIVATE_PARENT_NOT_APPROVED' in run('100','200',True)
entry['registrationStatus']='UPLOAD_REQUEST_RESERVED'; save_entry()
assert 'UNIFIED_RESUME_EVIDENCE_INVALID' in run('100','200',True)
entry['registrationStatus']='ASSET_ID_ISSUED_PERMISSION_PENDING'; entry['assetId']='300'; save_entry()
assert 'PREFLIGHT=REJECTED: REFINED_PRIVATE_PARENT_NOT_APPROVED' in run('100','200',True)
entry['reviewSha256']='c'*64; save_entry()
assert 'UNIFIED_RESUME_EVIDENCE_INVALID' in run('100','200',True)
pending.unlink()
assert 'UNIFIED_RESUME_RECORD_REQUIRED' in run('100','200',True)
(game/'assets-registered.json').write_text(json.dumps({'assets':{'Naval/ship-refit-basic-p0':{}}}))
assert 'UNIFIED_ACTIVE_KEY_ALREADY_EXISTS' in run('100','200')
assert model.read_bytes()==b'fixture'
`;
    assert.match(source,/REFINED_PRIVATE_CANONICAL_TARGET_FORBIDDEN/);
    assert.match(source,/registrationLedgerMustRemainSeparateFromActiveBindings/);
    assert.match(source,/canonicalRegistrationDoesNotAuthorizePublicationOrRuntimeUse/);
    execFileSync('python3',['-c',script,process.cwd(),dir],{encoding:'utf8',timeout:30000});
  }finally{fs.rmSync(dir,{recursive:true,force:true});}
});

test('강화 통합형 업로드는 기존 등록 루프와 원격 미장착 장부만 사용하고 활성 게시를 변경하지 않는다',()=>{
  const file='tools/mare-essentia-upload-assets.mjs';
  const source=fs.readFileSync(file,'utf8');
  execFileSync(process.execPath,['--check',file],{encoding:'utf8'});
  const gate=source.slice(source.indexOf('if (refinedRegisterArg) {'),source.indexOf('async function persistRefinedLedger()'));
  assert.ok(gate.includes("GITHUB_WORKFLOW!=='Owner Mare Essentia Register Assets'"));
  assert.ok(gate.includes("tools/company-shared-context.mjs"));
  assert.ok(gate.includes("MODEL_REFINEMENT_UNIFIED_PREFLIGHT="));
  assert.ok(gate.includes("MODEL_REFINEMENT_PRIVATE_PREFLIGHT=PASS"));
  assert.ok(gate.includes("report.selected!==digest"));
  const save=source.slice(source.indexOf('async function persistRefinedLedger()'),source.indexOf('async function prepareLicensedOriginals()'));
  assert.ok(save.includes("current!==refinedLedgerSha"));
  assert.ok(save.includes("readRemote()!==expected"));
  const upload=source.slice(source.indexOf("registrationStatus:'UPLOAD_REQUEST_RESERVED'"));
  assert.ok(upload.indexOf('await persistRefinedLedger()')<upload.indexOf("method: 'POST'"));
  assert.ok(upload.indexOf('UPLOAD_OPERATION_PENDING')>=0 && upload.indexOf('let assetId =')>upload.indexOf('UPLOAD_OPERATION_PENDING'));
  assert.ok(upload.indexOf('ASSET_ID_ISSUED_PERMISSION_PENDING')<upload.indexOf('pendingPermissions.push({id, assetId})'));
  assert.ok(upload.includes('REFINED_REGISTER_ASSET_ID_CONFLICT'));
  assert.ok(upload.includes("registrationStatus='REGISTERED_PRIVATE_RUNTIME_QA_PENDING'"));
  assert.ok(source.includes("refinedPlan ? refinedLedgerPath : JSON_OUT"));
  const finishStart=source.indexOf("const row=registry.assets[refinedPlan.kind+'/'+refinedPlan.name]");
  assert.ok(finishStart>=0,'refined registration completion must exist');
  const finish=source.slice(finishStart);
  const exit=finish.indexOf('process.exit(confirmed?0:1)');
  const activeRegistryWrite=finish.indexOf('await fs.writeFile(JSON_OUT');
  const activeLuauWrite=finish.indexOf('await fs.writeFile(LUAU_OUT');
  assert.ok(exit>=0 && activeRegistryWrite>exit);
  assert.ok(exit>=0 && activeLuauWrite>exit);
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  assert.ok(workflow.includes('gh workflow run owner-mare-essentia-direct-publish.yml --ref main'));
});

// [Mare 카드 목록] 다음 페이지는 기존 타일을 재생성하지 않는다.
test('Mare card gallery appends only new page tiles and resets on filter change', () => {
  const gallery = fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/CardGallery.luau','utf8');
  const build = gallery.split('function Gallery.build(')[1];
  for (const token of ['local renderedCount = 0','local function rebuild(append)','not append or renderedFilter ~= state.filter','n > renderedCount and n <= state.page * PAGE','renderedCount = shown','moreButton:Destroy()','state.page += 1 rebuild(true)','state.filter, state.page = f.id, 1']) assert.ok(build.includes(token),token);
  for (const total of [0,1,47,48,49,96,97,144,150,288,1000]) {
    let rendered = 0, created = 0;
    for (let page=1; page<=Math.max(1,Math.ceil(total/48)); page++) {
      const next = Math.min(total,page*48);
      created += next-rendered;
      assert.ok(next-rendered<=48);
      rendered=next;
    }
    assert.equal(created,total);
  }
});

test('강화 등록 중단 복구는 기존 작업 번호나 발급 ID만 사용한다',()=>{
  const source=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const flow=source.slice(source.indexOf("registrationStatus:'UPLOAD_REQUEST_RESERVED'"),source.indexOf('// 사용 권한: 공식 BatchGrantPermissionsRequest'));
  assert.ok(flow.includes('if (item.refined && item.resume)'));
  assert.ok(flow.includes('initial={path:row.operationPath}'));
  assert.ok(flow.includes("} else {\n      initial = await request"));
  assert.ok(flow.includes("item.resume && registry.assets[id].registrationStatus==='ASSET_ID_ISSUED_PERMISSION_PENDING'"));
  assert.ok(source.includes('remoteSha!==refinedLedgerSha'));
  assert.ok(source.includes("MODEL_REFINEMENT_UNIFIED_RESUME="));
});

// 기존 정기 등록 경로에서 미장착 승인 후보만 발급하고 재개한다.
test('refined automatic registration uses the existing scheduled owner route only',()=>{
  const w=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  const start=w.indexOf('      - name: Register one reviewed refined model through existing owner route');
  const end=w.indexOf('      - name: Upload licensed models and menu icons to Roblox and write AssetIds',start);
  assert.ok(start>=0&&end>start);
  const s=w.slice(start,end);
  for(const required of ['github.event_name == \'schedule\'','tools/company-shared-context.mjs','refs/remotes/origin/company-runtime','UPLOAD_OPERATION_PENDING','ASSET_ID_ISSUED_PERMISSION_PENDING','git\',\'ls-files\',\'--error-unmatch','MODEL_REFINEMENT_PRIVATE_PREFLIGHT=PASS','tools/devloop/register_asset.py','tools/mare-essentia-upload-assets.mjs','--refined-register=','--refined-resume','REFINED_AUTO_REGISTERED_RUNTIME_QA_PENDING'])assert.ok(s.includes(required),required);
  assert.ok(s.indexOf('MODEL_REFINEMENT_PRIVATE_PREFLIGHT=PASS')<s.indexOf('--refined-register='));
  assert.doesNotMatch(s,/--all-yes|publishRobloxPlace|activateUniverse|AssetIds\.luau/);
  const py=s.split("python3 - <<'PY'\n")[1].split('\n          PY')[0].replace(/^          /gm,'');
  execFileSync('python3',['-c','import ast,sys; ast.parse(sys.stdin.read())'],{input:py,encoding:'utf8'});
});

// 모든 승인 원화 종류는 기존 정기 등록 경로에서만 발급한다.
test('approved art recovery covers all existing image directories and preserves original IDs',()=>{
 const w=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
 const s=w.slice(w.indexOf('      - name: Select existing full registration'),w.indexOf('      - name: Restore full-color originals'));
 for(const kind of ['CardArt','Goods','Menu','Portraits','Materials'])assert.ok(s.includes(kind));
 assert.ok(s.includes('name in sealed'));
 assert.ok(s.includes("old.get('sourceSha256')==digest and old.get('usePermissionGranted') is True"));
 assert.ok(s.includes('hashlib.sha256(raw).hexdigest()!=digest'));
 assert.ok(s.includes('raw[25] in (2,6)'));
 const py=s.split("python3 - <<'PYRECOVERY'\n")[1].split('\n          PYRECOVERY')[0].replace(/^          /gm,'');
 execFileSync('python3',['-c','import ast,sys; ast.parse(sys.stdin.read())'],{input:py,encoding:'utf8'});
 const u=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
 assert.ok(u.includes("['Menu','Portraits','Materials'].includes(item.kind)"));
 assert.ok(u.includes('APPROVED_IMAGE_SOURCE_CHANGED_REUPLOAD'));
 assert.ok(u.includes("(item.assetType === 'Image' && approvedImages[id] === sourceSha256)"));
 assert.ok(u.includes('MARE_ASSET_REPLACEMENT_ROLLBACK=OLD_IDS_PRESERVED'));
 execFileSync(process.execPath,['--check','tools/mare-essentia-upload-assets.mjs'],{encoding:'utf8'});
});

test('문화권 데이터셋 수급은 기존 보관 경로에서 CC0와 동일 원본 식별자를 검사한다', () => {
  const code=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  for(const name of ["malabar","britain","wafrica","colonial","china","france","swahili","pacific","korea","iberia","desert","creole","seasia","italy","tropic","ottoman","brick","hanse","nordic","stone","med"]) for(const gender of ['male','female']) assert.ok(code.includes('outfit_'+name+'_coat_'+gender));
  assert.ok(code.includes('uid in held_uids'));
  assert.ok(code.includes('digest in held_hashes'));
  const residentCollector=code.split('def collect_resident_objaverse(')[1].split('\ndef ')[0];
  assert.match(residentCollector,/time\.time\(\) \/\/ 300/);
  assert.ok(residentCollector.includes('(targets + targets)[start:start+3]'));
  assert.ok(residentCollector.includes('if report["downloadAttempts"] >= 3:'));
  assert.ok(code.includes('entry.get("license") != "cc0"'));
  assert.ok(code.includes('collect_resident_objaverse(report, scene_targets, blocked_paths, blocked_hashes, registry, seen)'));
  assert.ok(workflow.includes('MARE_RESIDENT_DATASET_PROOF_INVALID'));
  // 기존 수급 대상은 튜플이므로 랜드마크 한 건과 주민 두 건을 같은 자료형으로 결합한다.
  assert.ok(residentCollector.includes('targets = (landmark,) + targets[:2]'));
  assert.ok(residentCollector.includes('MARE_BUILDING_DATASET_PRIORITY'));
  assert.ok(residentCollector.includes('OBJAVERSE_BUILDING_HELD_ONLY'));
  assert.ok(workflow.includes('HISTORICAL_BUILDING_REFERENCE_ONLY'));
  assert.ok(code.includes('MARE_BUILDING_PRIORITY_PROP_DOWNLOAD_DEFERRED'));
  // 기존 수집 경로에서 건축 수요가 실제로 있을 때만 모션 예약을 제외한다.
  execFileSync('python3',['-c', [
    'import ast,re,types',
    'tree=ast.parse(open("tools/devloop/assets_wanted.py",encoding="utf-8").read())',
    'fn=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=="animal_source_practice")',
    'focus=next(n for n in fn.body if isinstance(n,ast.Assign) and any(isinstance(t,ast.Name) and t.id=="building_focus" for t in n.targets))',
    'guard=next(n.test for n in fn.body if isinstance(n,ast.If) and "not building_focus" in ast.unparse(n.test))',
    'for source_only,targets,expected in [(True,{"korea_house_1":"Town"},True),(True,{"london_bld_dock":"Town"},True),(True,{"human_walk":"Motion"},False),(False,{"korea_house_1":"Town"},False)]:',
    ' ns=dict(re=re,source_only=source_only,scene_targets=targets,report={"downloadAttempts":0})',
    ' exec(compile(ast.Module(body=[focus],type_ignores=[]),"<focus>","exec"),ns)',
    ' assert ns["building_focus"]==expected',
    ' assert eval(compile(ast.Expression(guard),"<guard>","eval"),ns)==(source_only and not expected)',
    'collector=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=="collect_resident_objaverse")',
    'restriction=next(n for n in collector.body if isinstance(n,ast.If) and isinstance(n.test,ast.Call) and isinstance(n.test.func,ast.Attribute) and n.test.func.attr=="get" and n.test.args and isinstance(n.test.args[0],ast.Constant) and n.test.args[0].value=="buildingSourceFocus")',
    'filter_assignment=restriction.body[0]',
    'for focus_on in (True,False):',
    ' ns=dict(report={"buildingSourceFocus":focus_on},scene_targets={"korea_house_1":"Town","outfit_korea_coat_male":"People"},targets=(("korea_house_1","house","x"),("outfit_korea_coat_male","coat","x")))',
    ' node=ast.If(test=restriction.test,body=[filter_assignment],orelse=[])',
    ' exec(compile(ast.fix_missing_locations(ast.Module(body=[node],type_ignores=[])),"<filter>","exec"),ns)',
    ' assert len(ns["targets"])==(1 if focus_on else 2)',
  ].join('\n')],{stdio:'pipe'});
  assert.ok(code.includes('if building_picks or building_focus:'));

  // 공용 시설은 항구 수만큼 원본을 재수집하지 않는다. 고유 경관 및 공방은 유지한다.
  execFileSync('python3',['-c', [
    'import ast',
    'tree=ast.parse(open("tools/devloop/assets_wanted.py",encoding="utf-8").read())',
    'fn=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=="scene_source_targets")',
    'start=next(i for i,n in enumerate(fn.body) if isinstance(n,ast.Assign) and any(isinstance(t,ast.Name) and t.id=="shared_facility_slots" for t in n.targets))',
    'block=ast.Module(body=fn.body[start:start+4],type_ignores=[])',
    'for culture in ({}, {"britain":["britain_bld_well","britain_bld_market_stalls","britain_bld_mill"]}):',
    ' targets={"london_bld_well":"Town","london_bld_mill":"Town","london_bld_market_stalls":"Town","london_landmark_full":"Town","london_workshop_coal":"Town","britain_bld_well":"Town"}',
    ' targets["dover_bld_market_stalls"]="Town"',
    ' ns=dict(MAJOR_PORTS={"london"},culture_assets=culture,port_assets={"london":{k:1 for k in targets if k.startswith("london_")},"dover":{"dover_bld_market_stalls":1}},outstanding=targets.copy(),progress={})',
    ' exec(compile(block,"<shared-facilities>","exec"),ns)',
    ' assert ns["progress"]["sharedFacilityPortSlotsDeferred"]==(3 if culture else 0)',
    ' assert ("london_bld_well" in ns["outstanding"])== (not culture)',
    ' assert ("dover_bld_market_stalls" in ns["outstanding"])== (not culture)',
    ' assert all(k in ns["outstanding"] for k in ("britain_bld_well","london_bld_market_stalls","london_landmark_full","london_workshop_coal"))',
  ].join('\n')],{stdio:'pipe'});

  execFileSync('python3',['-c', [
    'import ast,re',
    'tree=ast.parse(open("tools/devloop/assets_wanted.py",encoding="utf-8").read())',
    'collector=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=="collect_resident_objaverse")',
    'rows=ast.literal_eval(next(n.value for n in collector.body if isinstance(n,ast.Assign) and isinstance(n.targets[0],ast.Name) and n.targets[0].id=="building_queries"))',
    'assert len(rows)==22 and len({r[0] for r in rows})==22',
    'patterns={culture:terms for culture,query,terms in rows}',
    'for culture,query,terms in rows: re.compile(terms,re.I)',
    'assert re.search(patterns["korea"],"traditional Korean hanok",re.I)',
    'assert re.search(patterns["japan"],"Edo machiya",re.I)',
    'assert re.search(patterns["ottoman"],"Ottoman timber house",re.I)',
    'assert not re.search(patterns["seasia"],"generic European house",re.I)',
    'assert not re.search(patterns["china"],"Chinese sofa",re.I)',
  ].join('\n')],{stdio:'pipe'});
  assert.ok(residentCollector.includes('for query in ordered_queries[:2]:'));
  assert.ok(residentCollector.includes('MARE_DATASET_SOURCE_FAILURE'));
  assert.ok(residentCollector.includes('MARE_DATASET_SEARCH_FILTER_RETRY'));
  assert.ok(residentCollector.includes('if error.code != 400 or not search_filters:'));
  assert.ok(residentCollector.includes('if http_status == 400:'));
  assert.ok(residentCollector.includes('detail.get("isDownloadable") is not True'));
  assert.ok(residentCollector.includes('(detail.get("license") or {}).get("slug") != "cc0"'));
  execFileSync('python3',['-c', [
    'import ast,json,urllib.parse,urllib.error',
    'tree=ast.parse(open("tools/devloop/assets_wanted.py",encoding="utf-8").read())',
    'collector=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=="collect_resident_objaverse")',
    'loop=next(n for n in ast.walk(collector) if isinstance(n,ast.For) and ast.unparse(n.iter)=="ordered_queries[:2]")',
    'compiled=compile(ast.Module(body=[loop],type_ignores=[]),"<search-recovery>","exec")',
    'for status in (400,429,503):',
    ' calls=[]',
    ' def read(url,limit):',
    '  calls.append(urllib.parse.parse_qs(urllib.parse.urlsplit(url).query))',
    '  if len(calls)==1: raise urllib.error.HTTPError(url,status,"test",{},None)',
    '  return json.dumps({"results":[{"uid":"test"}]})',
    ' ns=dict(urllib=urllib,json=json,read_public=read,api="https://example.org/",license_uid="test",search_filters=True,ordered_queries=["test"])',
    ' try: exec(compiled,ns)',
    ' except urllib.error.HTTPError as e: assert status!=400 and e.code==status',
    ' else: assert status==400 and ns["search_filters"] is False',
    ' assert len(calls)==(2 if status==400 else 1)',
    ' if status==400: assert set(calls[1])=={"type","q"}',
  ].join('\n')],{stdio:'pipe'});
  assert.ok(residentCollector.includes('if http_status in (429, 503):'));
  assert.ok(code.includes('MARE_SOURCE_ARCHIVE_INVENTORY_UNAVAILABLE'));
  assert.ok(code.includes('for row in report["candidates"] if row.get("modelMembers")'));
  execFileSync('python3',['-c','targets=(("a",),("b",),("c",)); landmark=("town",); selected=(landmark,)+targets[:2]; assert selected==(landmark,targets[0],targets[1])'],{encoding:'utf8'});
  assert.ok(residentCollector.includes('"Town/" + name in observed'));
  assert.ok(residentCollector.includes('proof["regionalAdaptationRequired"] = True'));
  assert.ok(workflow.includes('HISTORICAL_LANDMARK_REFERENCE_ONLY'));
  assert.ok(workflow.includes("[dataset_kind+'/'+name]"));
  execFileSync('python3',['-c', [
    'import ast,re',
    'tree=ast.parse(open("tools/devloop/assets_wanted.py", encoding="utf-8").read())',
    'fn=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=="resident_dataset_identity")',
    'ns={"re":re}; exec(compile(ast.Module(body=[fn],type_ignores=[]),"<identity>","exec"),ns)',
    'check=ns["resident_dataset_identity"]; uid="a"*32',
    'row={"uid":uid,"name":"Traditional Hanfu","user":{"username":"artist"},"isAgeRestricted":False}',
    'assert check(row,uid,"artist","hanfu")',
    'assert not check(row,"b"*32,"artist","hanfu")',
    'assert not check(row,uid,"other","hanfu")',
    'assert not check(row,uid,"artist","hanbok")',
    'assert not check({**row,"isAgeRestricted":True},uid,"artist","hanfu")',
    'collector=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=="collect_resident_objaverse")',
    'targets=dict((name,(query,terms)) for name,query,terms in ast.literal_eval(next(n.value for n in collector.body if isinstance(n,ast.Assign) and isinstance(n.targets[0],ast.Name) and n.targets[0].id=="targets")))',
    'aliases=ast.literal_eval(next(n.value for n in collector.body if isinstance(n,ast.Assign) and isinstance(n.targets[0],ast.Name) and n.targets[0].id=="query_aliases"))',
    'assert len(targets)==42 and set(aliases)<=set(targets)',
    'terms=ast.literal_eval(next(n.value for n in collector.body if isinstance(n,ast.Assign) and isinstance(n.targets[0],ast.Name) and n.targets[0].id=="landmark_terms"))',
    'assert re.search(terms,"Istanbul Sultan Ahmed Mosque",re.I)',
    'assert re.search(terms,"Ottoman camii",re.I)',
    'assert not re.search(terms,"Generic mosque",re.I)',
    'assert not re.search(terms,"Istanbul modern apartment",re.I)',
    'assert "한복 치마" in aliases["outfit_korea_coat_female"]',
    'assert "Kerala mundu" in aliases["outfit_malabar_coat_male"]',
    'assert re.search(targets["outfit_china_coat_female"][1],"传统襦裙")',
    'assert not re.search(targets["outfit_wafrica_coat_female"][1],"Gele headwear",re.I)',
    'assert not re.search(targets["outfit_iberia_coat_female"][1],"Mantilla veil",re.I)',
    'assert not re.search(targets["outfit_creole_coat_female"][1],"Tignon headwrap",re.I)',
  ].join('\n')],{stdio:'pipe'});
});

test('오너 자체 주민 외형 예외는 복장 헤어 착용 장신구에만 적용되고 원본 검수는 유지된다', () => {
  const rules=fs.readFileSync('roblox-games/mare-essentia/docs/RULES.md','utf8');
  const spec=fs.readFileSync('roblox-games/mare-essentia/docs/residents/OUTFIT_SPEC.md','utf8');
  const agent=fs.readFileSync('AGENTS.md','utf8');
  for(const doc of [rules,spec,agent]) for(const prefix of ['outfit_','hair_','acc_']) assert.ok(doc.includes(prefix));
  const code=fs.readFileSync('tools/devloop/register_asset.py','utf8');
  const upload=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  assert.ok(code.includes('or kind != "People"'));
  assert.ok(code.includes('m.get("reviewedSha256") != h'));
  assert.ok(code.includes('m.get("r15FitQa") != "PASS"'));
  assert.ok(upload.includes("const projectResidentAppearance = characterFinish && sourceLicense?.license === 'PROJECT_ORIGINAL_ART'"));
  assert.ok(upload.includes("sourceLicense.source === 'owner-directed-original-resident-appearance'"));
  assert.ok(upload.includes("sourceLicense.license !== 'CC0-1.0' && !projectResidentAppearance"));
  assert.ok(upload.includes('sourceLicense.reviewedSha256 !== digest'));
  assert.ok(upload.includes('R15_PROJECT_APPEARANCE_GEOMETRY_PBR_INVALID'));
  assert.ok(upload.includes('const beardLimit = ') && upload.includes(' ? 6000 : 10000;'));
  assert.ok(upload.includes('triangles <= 0 || triangles > beardLimit || triangles !== sourceLicense.triangles'));
  const wanted=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  assert.ok(wanted.includes('0 < geometry["triangles"] <= 10000'));
  assert.ok(upload.includes('sourceLicense.visualQualityApproved !== true'));
  assert.ok(upload.includes("sourceLicense.r15FitQa !== 'PASS'"));
  assert.ok(upload.includes('sourceLicense.historicalFitVerified !== true'));
  assert.ok(upload.includes('R15_EXTERNAL_CC0_PROOF_REQUIRED'));
  execFileSync('python3',['-c','import ast,sys; ast.parse(sys.stdin.read())'],{input:code,encoding:'utf8'});
  execFileSync(process.execPath,['--check','tools/mare-essentia-upload-assets.mjs'],{encoding:'utf8'});
});

test('Mare unapproved resident repair holds do not block unrelated valid registration',()=>{
  const source=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const start=source.indexOf('let residentRepairHoldCount = 0;');
  const end=source.indexOf('for (const [name, row] of Object.entries(refinedPlan ? {} : registry.assets))',start);
  assert.ok(start>=0&&end>start);
  const held=new Map([
    ['People/hair_korea_female','hair missing maps'],
    ['People/outfit_italy_vest_male','outfit over budget'],
    ['People/hair_existing','registered model fault'],
    ['People/hair_planned','planned model fault'],
  ]);
  const planFailures=['actual unrelated failure'];
  const result=runInNewContext(source.slice(start,end)+'\nresidentRepairHoldCount', {
    residentRepairHolds:held,registry:{assets:{'People/hair_existing':{assetId:'123'}}},
    plan:[{kind:'People',name:'hair_planned'},{kind:'Town',name:'valid'}],
    planFailures,console:{log(){},error(){}}
  });
  assert.equal(result,2);
  assert.deepEqual(planFailures,['actual unrelated failure','registered model fault','planned model fault']);
  for(const marker of ['MARE_RESIDENT_GEOMETRY_REPAIR_REQUIRED','MARE_RESIDENT_ACTUAL_MATERIAL_REPAIR_REQUIRED']){
    const pos=source.indexOf(marker);
    assert.ok(pos>0);
    const block=source.slice(pos-300,pos+160);
    assert.ok(block.includes("residentRepairHolds.set(kind + '/' + name, failure)"));
    assert.ok(block.includes('continue;'));
    assert.ok(!block.includes('planFailures.push(failure)'));
  }
  assert.ok(source.includes("throw new Error('R15_PROJECT_APPEARANCE_SOURCE_HASH_INVALID:' + f)"));
  assert.ok(source.includes('const failures = [...planFailures]'));
  assert.ok(source.includes('RESIDENT_REPAIR_HOLD_COUNT='));
  assert.ok(source.includes('REGISTRATION_APPROVED=false; NATIVE_QA=UNVERIFIED'));
  assert.ok(source.includes('process.exitCode = 1;'));
  execFileSync(process.execPath,['--check','tools/mare-essentia-upload-assets.mjs'],{encoding:'utf8'});
});

test('Mare Dropbox model proof keeps verified CC0 derivation and rejects missing or mismatched evidence',()=>{
  const code=fs.readFileSync('tools/devloop/dropbox_inbox.py','utf8');
  const script=[
    'import ast,hashlib,json,os,re,struct,subprocess,tempfile',
    'from pathlib import Path',
    'tree=ast.parse(open("tools/devloop/dropbox_inbox.py",encoding="utf-8").read())',
    'fns=[n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name in ("blob_sha","check_model_proof")]',
    'ns={"hashlib":hashlib,"json":json,"os":os,"re":re,"struct":struct,"subprocess":subprocess,"MAX_PROOF":262144,"MAX_MODEL":20971520}',
    'exec(compile(ast.Module(body=fns,type_ignores=[]),"proof","exec"),ns)',
    'check=ns["check_model_proof"]; blob=ns["blob_sha"]',
    'with tempfile.TemporaryDirectory() as temp:',
    '    root=Path(temp); game=root/"roblox-games"/"mare-essentia"; ns.update(REPO=str(root),GAME=str(game))',
    '    (root/"company-learning").mkdir(); (root/"company-learning"/"platform-release-roadmap.json").write_text(json.dumps({"livingMotionVisualQualityContract":{"assetAdaptation":{"contentSafety":{"blockedAssets":[]}}}}))',
    '    parent=game/"assets"/"town"/"parent.glb"; parent.parent.mkdir(parents=True); parent.write_bytes(b"approved original")',
    '    parent_hash=hashlib.sha256(parent.read_bytes()).hexdigest(); parent_rel=str(parent.relative_to(root))',
    '    (game/"assets-registered.json").write_text(json.dumps({"assets":{"Town/parent":{"source":parent_rel,"license":"CC0-1.0","assetType":"Model","assetId":"123","usePermissionGranted":True,"sourceSha256":parent_hash}}}))',
    '    data=struct.pack("<4sII",b"glTF",2,20)+b"00000000"; digest=hashlib.sha256(data).hexdigest()',
    '    proof={"author":"artist","source":"https://example.org/original","license":"CC0-1.0","derived":True,"modification":"adapted","sourceSha256":digest,"bytes":len(data),"reviewedSha256":digest,"visualQualityApproved":True,"historicalFitVerified":True,"originalFiles":[{"repositoryPath":parent_rel,"originalUrl":"https://example.org/original","sha256":parent_hash,"gitBlobSha1":blob(parent.read_bytes())}]}',
    '    raw=json.dumps(proof).encode(); name="wafrica_bld_market_stalls.glb"',
    '    trusted=game/"assets"/"inbox-hold"/"Town"/(name+".license.json"); trusted.parent.mkdir(parents=True)',
    '    assert check("Town",name,data,None)[1]=="MODEL_PROOF_REQUIRED"',
    '    assert check("Town",name,data,raw)[1]=="MODEL_TRUSTED_REVIEW_REQUIRED"',
    '    trusted.write_bytes(raw); assert check("Town",name,data,raw)==(proof,None)',
    '    assert check("Town",name,data+b"x",raw)[1]=="MODEL_PROOF_HASH_OR_SIZE"',
    '    stale={**proof,"visualQualityApproved":False}',
    '    assert check("Town",name,data,json.dumps(stale).encode())==(proof,None)',
    '    trusted.write_bytes(json.dumps(stale).encode()); assert check("Town",name,data,raw)[1]=="MODEL_TRUSTED_REVIEW_REQUIRED"',
    '    trusted.write_bytes(raw); assert check("Town",name,data,json.dumps({**proof,"modification":"different"}).encode())[1]=="MODEL_TRUSTED_REVIEW_REQUIRED"',
    '    parent.write_bytes(b"changed"); assert check("Town",name,data,raw)[1]=="MODEL_PARENT_HASH"',
    '    owner={**proof,"license":"PROJECT_ORIGINAL_ART","source":"owner-directed-original-resident-appearance","ownerDirective":"2026-11-30","projectOriginal":True,"r15FitQa":"PASS","registrationStatus":"APPROVED_SOURCE_VISUAL_FIT"}',
    '    assert check("Town",name,data,json.dumps(owner).encode())[1]=="MODEL_ORIGINAL_EXCEPTION_REQUIRED"',
    '    assert check("People","outfit_japan_vest_male.glb",data,json.dumps(owner).encode())[1] is None',
    '    assert check("People","outfit_japan_vest_male.glb",data,json.dumps({**owner,"r15FitQa":"FAIL"}).encode())[1]=="MODEL_RESIDENT_REVIEW_REQUIRED"',
    'print("MARE_DROPBOX_MODEL_PROOF_FIXTURES=9")',
  ].join('\n');
  assert.match(execFileSync('python3',['-c',script],{encoding:'utf8',timeout:10000}),/MARE_DROPBOX_MODEL_PROOF_FIXTURES=9/);
  assert.ok(code.includes('handle.write(raw_proof)'));
  assert.ok(code.includes('fn[:-4] + ".license.json"'));
  assert.ok(code.includes('pending_model_proof'));
});

test('Mare Dropbox dry-run holds duplicate bytes and normalized destination conflicts before registration',()=>{
  const script=[
    'import ast,datetime,hashlib,json,os,re,sys,tempfile',
    'from pathlib import Path',
    'tree=ast.parse(open("tools/devloop/dropbox_inbox.py",encoding="utf-8").read())',
    'names=("main","blob_sha")',
    'ns={"datetime":datetime,"hashlib":hashlib,"json":json,"os":os,"re":re,"sys":sys}',
    'exec(compile(ast.Module(body=[n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name in names],type_ignores=[]),"inbox","exec"),ns)',
    'with tempfile.TemporaryDirectory() as temp:',
    '    root=Path(temp); prefix="/Vibe2Transfer/inbox"; approved=root/"approved.json"; approved.write_text("{}"); state=root/"state.json"',
    '    data={"aa.png":b"duplicate","bb.png":b"duplicate","cc.png":b"first","cc.jpg":b"second","dd.png":b"unique"}',
    '    state.write_text(json.dumps({"files":{prefix+"/Goods/aa.png":{"content_hash":"aa.png","status":"pending_batch_conflict"}}}))',
    '    original=state.read_bytes(); logs=[]',
    '    class Input:',
    '        def __init__(self,folder): pass',
    '        def list(self): return [{"path_display":prefix+"/Goods/"+name,"content_hash":name} for name in data]',
    '        def download(self,path,limit): return data[path.split("/")[-1]]',
    '        def move(self,*args): raise AssertionError("dry-run must not move")',
    '    ns.update(Local=Input,STATE=str(state),APPROVED=str(approved),ROOT_FOLDER=prefix,IMAGE_KINDS={"Goods"},MODEL_KINDS=set(),NAME=re.compile(r"^[a-z0-9]+\\.(png|jpg)$"),MAX_IMAGE=1024,repo_hashes=lambda:{},check_image=lambda kind,fn,raw,tmp:((fn.split(".")[0]+".jpg",raw),None),MODEL_NOTES={},log=lambda *args:logs.append(" ".join(map(str,args))))',
    '    sys.argv=["dropbox_inbox.py","--dry-run","--local",temp]; ns["main"]()',
    '    assert state.read_bytes()==original and approved.read_text()=="{}"',
    '    assert sum("BATCH_DUPLICATE_CONTENT" in line for line in logs)==2,logs',
    '    assert sum("BATCH_DESTINATION_CONFLICT" in line for line in logs)==2,logs',
    '    assert "DROPBOX_INBOX accepted=1 rejected=0 pending_batch_conflict=4" in logs,logs',
    'print("MARE_DROPBOX_BATCH_PREFLIGHT_PASS")'
  ].join('\n');
  assert.match(execFileSync('python3',['-c',script],{encoding:'utf8',timeout:10000}),/MARE_DROPBOX_BATCH_PREFLIGHT_PASS/);
});

test('Mare GLB preflight rejects malformed containers even without optional mesh inspector',()=>{
 const script=[
  'import ast,json,struct,sys,types',
  'tree=ast.parse(open("tools/devloop/dropbox_inbox.py",encoding="utf-8").read())',
  'ns={"json":json,"MAX_MODEL":20*1024*1024,"MODEL_NOTES":{}}',
  'exec(compile(ast.Module(body=[n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=="check_model"],type_ignores=[]),"model","exec"),ns)',
  'sys.modules["glb_tool"]=types.SimpleNamespace(np=None)',
  'check=ns["check_model"]',
  'def chunk(kind,data): return struct.pack("<I4s",len(data),kind)+data',
  'def glb(body,version=2,size=None): return struct.pack("<4sII",b"glTF",version,12+len(body) if size is None else size)+body',
  'data=b\'{"asset":{"version":"2.0"}}\'; data+=b" "*((-len(data))%4)',
  'body=chunk(b"JSON",data); good=glb(body)',
  'assert check("asset.glb",good)[0]==("asset.glb",good)',
  'assert check("asset.glb",glb(body,version=1))[1]=="GLB_HEADER_LENGTH_OR_VERSION_INVALID"',
  'assert check("asset.glb",glb(body,size=1))[1]=="GLB_HEADER_LENGTH_OR_VERSION_INVALID"',
  'assert check("asset.glb",glb(body[:-1]))[1]=="GLB_CHUNK_LENGTH_INVALID"',
  'assert check("asset.glb",glb(chunk(b"JSON",b"xxxx")))[1]=="GLB_JSON_INVALID"',
  'assert check("asset.glb",glb(chunk(b"JSON",b"{}  ")))[1]=="GLB_ASSET_VERSION_INVALID"',
  'assert check("asset.glb",glb(body+body))[1]=="GLB_DUPLICATE_CORE_CHUNK"',
  'assert check("asset.glb",glb(chunk(b"BIN\\x00",b"1234")))[1]=="GLB_JSON_CHUNK_REQUIRED"',
  'binary=chunk(b"BIN\\x00",b"1234")',
  'with_bin=glb(body+binary); assert check("asset.glb",with_bin)[0]==("asset.glb",with_bin)',
  'assert check("asset.glb",glb(body+binary+binary))[1]=="GLB_DUPLICATE_CORE_CHUNK"',
  'print("MARE_GLB_CONTAINER_FIXTURES=10")'
 ].join('\n');
 assert.match(execFileSync('python3',['-c',script],{encoding:'utf8',timeout:10000}),/MARE_GLB_CONTAINER_FIXTURES=10/);
});


test('Mare pending Dropbox source audit preserves bytes and never grants approval',()=>{
  const fixture=String.raw`
import tempfile,json,subprocess,sys,hashlib,struct
from pathlib import Path
scanner=Path('roblox-games/mare-essentia/tools/devloop/asset_check.py').resolve()
with tempfile.TemporaryDirectory() as temp:
    root=Path(temp); (root/'src').mkdir()
    people=root/'assets/people'; people.mkdir(parents=True)
    (root/'assets-registered.json').write_text(json.dumps({'assets':{'People/existing':{'assetType':'Model'}}}))
    (root/'default.project.json').write_text(json.dumps({'tree':{'ReplicatedStorage':{'MareAssets':{'People':{}}}}}))
    for name, pbr, mismatch, broken in [('acc_ready',True,False,False),('hair_missing',False,False,False),('outfit_hash',True,True,False),('acc_broken',True,False,True)]:
        material={'pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicRoughnessTexture':{'index':0}},'normalTexture':{'index':0}} if pbr else {}
        material['name']='hair_trim_fixture' if not pbr else 'ready_fiber'
        doc={'meshes':[{'name':'fixture_mesh','primitives':[{'material':0,'attributes':{'TEXCOORD_0':0}}]}],'materials':[material],'textures':[{}]}
        chunk=json.dumps(doc).encode(); chunk+=b' '*((-len(chunk))%4)
        raw=struct.pack('<4sIIII',b'glTF',2,32+len(chunk),len(chunk),0x4e4f534a)+chunk+struct.pack('<II',4,0x004e4942)+b'abcd'
        if broken: raw=b'bad'
        (people/(name+'.glb')).write_bytes(raw)
        digest=hashlib.sha256(raw).hexdigest()
        (people/(name+'.glb.license.json')).write_text(json.dumps({'license':'PROJECT_ORIGINAL_ART','author':'hans1177 (owner)','source':'dropbox:/Vibe2Transfer/inbox/People/'+name+'.glb','sha256':'a'*64 if mismatch else digest}))
    for name, valid in [('acc_ready', True), ('hair_missing', False)]:
        model=people/(name+'.glb'); raw=model.read_bytes(); meta=people/(name+'.glb.license.json')
        proof=json.loads(meta.read_text()); proof['dropboxOriginalProof']={'license':'PROJECT_ORIGINAL_ART','source':'owner-directed-original-resident-appearance','projectOriginal':True,'sourceSha256':hashlib.sha256(raw).hexdigest() if valid else 'b'*64,'sourceGitBlobSha1':hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest(),'bytes':len(raw)}
        meta.write_text(json.dumps(proof))
    for name, valid in [('acc_direct_valid',True),('acc_direct_wrong_blob',False),('hair_direct_wrong_hash',False)]:
        raw=(people/'acc_ready.glb').read_bytes(); digest=hashlib.sha256(raw).hexdigest()
        (people/(name+'.glb')).write_bytes(raw)
        original={'license':'PROJECT_ORIGINAL_ART','source':'owner-directed-original-resident-appearance','projectOriginal':True,'sourceSha256':digest if name!='hair_direct_wrong_hash' else 'a'*64,'sourceGitBlobSha1':hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest() if valid else 'b'*40,'bytes':len(raw)}
        (people/(name+'.glb.license.json')).write_text(json.dumps(original))
    town=root/'assets/town'; town.mkdir()
    project_file=root/'default.project.json'; project=json.loads(project_file.read_text())
    project['tree']['ReplicatedStorage']['MareAssets']['Town']={}
    project_file.write_text(json.dumps(project))
    parent=town/'parent.glb'; parent.write_bytes(b'parent source fixture')
    regfile=root/'assets-registered.json'; registry=json.loads(regfile.read_text())
    registry['assets']['Town/parent']={'assetType':'Model','assetId':'123','license':'CC0-1.0','usePermissionGranted':True}
    regfile.write_text(json.dumps(registry))
    for name, valid in [('house_valid',True),('house_wrong_parent',False)]:
        raw=(people/'acc_ready.glb').read_bytes(); digest=hashlib.sha256(raw).hexdigest()
        (town/(name+'.glb')).write_bytes(raw)
        parent_bytes=parent.read_bytes()
        original={'license':'CC0-1.0','derived':True,'commercialUseAllowed':True,'sha256':digest,'sourceSha256':digest,'sourceGitBlobSha1':hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest(),'bytes':len(raw),'originalFiles':[{'repositoryPath':'roblox-games/mare-essentia/assets/town/parent.glb','license':'CC0-1.0','registeredAssetId':'123','sha256':hashlib.sha256(parent_bytes).hexdigest() if valid else 'a'*64,'gitBlobSha1':hashlib.sha1(b'blob '+str(len(parent_bytes)).encode()+b'\0'+parent_bytes).hexdigest()}]}
        (town/(name+'.glb.license.json')).write_text(json.dumps({'license':'PROJECT_ORIGINAL_ART','author':'hans1177 (owner)','source':'dropbox:/Vibe2Transfer/inbox/Town/'+name+'.glb','sha256':digest,'dropboxOriginalProof':original}))
    for old, name in [('house_valid','restored_valid'),('house_wrong_parent','restored_wrong_parent')]:
        raw=(town/(old+'.glb')).read_bytes()
        (town/(name+'.glb')).write_bytes(raw)
        proof=json.loads((town/(old+'.glb.license.json')).read_text())['dropboxOriginalProof']
        proof.update(productionVerified=False,registration='PENDING_VISUAL_REVIEW_AND_EXISTING_REGISTRATION',dropboxIntakeSource='dropbox:/Vibe2Transfer/inbox/Town/'+name+'.glb')
        (town/(name+'.glb.license.json')).write_text(json.dumps(proof))
    town_before={p.name:p.read_bytes() for p in town.iterdir()}
    before={p.name:p.read_bytes() for p in people.iterdir()}
    out=subprocess.check_output([sys.executable,str(scanner),str(root)],text=True)
    result=json.loads(next(x.split('=',1)[1] for x in out.splitlines() if x.startswith('MARE_PENDING_DROPBOX_SOURCE_EVIDENCE=')))
    rows={r['key']:r for r in result['assets']}
    assert rows['People/acc_ready']['state']=='SOURCE_REVIEW_REQUIRED'
    assert rows['People/hair_missing']['state']=='PBR_DECLARATIONS_MISSING'
    assert rows['People/acc_ready']['pbrMissingPrimitives']==[]
    assert rows['People/hair_missing']['pbrMissingPrimitives']==[{'meshIndex':0,'primitiveIndex':0,'meshName':'fixture_mesh','materialIndex':0,'materialName':'hair_trim_fixture','missingChannels':['baseColorTexture','normalTexture','metallicRoughnessTexture']}]
    assert rows['People/outfit_hash']['state']=='SOURCE_HASH_MISMATCH'
    assert rows['People/acc_broken']['state']=='UNVERIFIED'
    assert rows['People/acc_ready']['originalProofState']=='HASH_VERIFIED'
    assert rows['People/hair_missing']['originalProofState']=='MISMATCH'
    assert rows['People/outfit_hash']['originalProofState']=='MISSING'
    assert rows['People/acc_direct_valid']['originalProofState']=='HASH_VERIFIED'
    assert rows['People/acc_direct_valid']['state']=='SOURCE_REVIEW_REQUIRED'
    assert rows['People/acc_direct_wrong_blob']['originalProofState']=='MISMATCH'
    assert rows['People/hair_direct_wrong_hash']['state']=='SOURCE_HASH_MISMATCH'
    assert rows['People/hair_direct_wrong_hash']['originalProofState']=='MISMATCH'
    assert rows['Town/house_valid']['originalProofState']=='HASH_VERIFIED'
    assert rows['Town/house_wrong_parent']['originalProofState']=='MISMATCH'
    assert rows['Town/restored_valid']['originalProofState']=='HASH_VERIFIED'
    assert rows['Town/restored_valid']['state']=='SOURCE_REVIEW_REQUIRED'
    assert rows['Town/restored_wrong_parent']['originalProofState']=='MISMATCH'
    assert town_before=={p.name:p.read_bytes() for p in town.iterdir()}
    assert all(not r['registrationApproved'] and not r['visualQualityApproved'] and not r['nativeFitVerified'] for r in rows.values())
    assert before=={p.name:p.read_bytes() for p in people.iterdir()}
print('MARE_PENDING_DROPBOX_FIXTURES=11')
`;
  assert.match(execFileSync('python3',['-c',fixture],{encoding:'utf8',timeout:15000}),/MARE_PENDING_DROPBOX_FIXTURES=11/);
});

test('Mare Dropbox retains resident proof after registrar refusal and retries the exact pair',()=>{
 const script=[
  'import ast,datetime,hashlib,json,os,re,sys,tempfile,types',
  'from pathlib import Path',
  'tree=ast.parse(open("tools/devloop/dropbox_inbox.py",encoding="utf-8").read())',
  'ns={"datetime":datetime,"hashlib":hashlib,"json":json,"os":os,"re":re,"sys":sys}',
  'exec(compile(ast.Module(body=[n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name in ("main","blob_sha")],type_ignores=[]),"inbox","exec"),ns)',
  'with tempfile.TemporaryDirectory() as temp:',
  '    root=Path(temp); prefix="/Vibe2Transfer/inbox"; game=root/"game"; (game/"docs/assets").mkdir(parents=True)',
  '    approved=root/"approved.json"; approved.write_text("{}"); state=root/"state.json"',
  '    name="acc_test_hat.glb"; model=prefix+"/People/"+name; side=prefix+"/People/acc_test_hat.license.json"; data={model:b"model",side:b"{}"}; calls=[]; moves=[]',
  '    class Input:',
  '        def __init__(self,folder): pass',
  '        def list(self): return [{"path_display":p,"content_hash":hashlib.sha256(v).hexdigest()} for p,v in data.items()]',
  '        def download(self,path,limit): return data[path]',
  '        def move(self,src,dst): moves.append((src,dst)); return True',
  '    def register(args,**kwargs):',
  '        target=game/"assets/inbox/People"/name; meta=Path(str(target)+".license.json")',
  '        assert target.read_bytes()==data[model] and meta.read_bytes()==data[side]',
  '        calls.append(meta.read_bytes())',
  '        if len(calls)==1: return types.SimpleNamespace(returncode=1,stdout="",stderr="test refusal")',
  '        target.unlink(); meta.unlink(); return types.SimpleNamespace(returncode=0,stdout="",stderr="")',
  '    ns.update(Local=Input,STATE=str(state),APPROVED=str(approved),ROOT_FOLDER=prefix,GAME=str(game),REPO=str(root),IMAGE_KINDS=set(),MODEL_KINDS={"People"},NAME=re.compile(r"^[a-z0-9_]+[.]glb$"),MAX_MODEL=1024,MAX_PROOF=1024,repo_hashes=lambda:{},check_model=lambda fn,raw,kind:((fn,raw),None),check_model_proof=lambda *args:({},None),MODEL_NOTES={},log=lambda *args:None,subprocess=types.SimpleNamespace(run=register))',
  '    sys.argv=["dropbox_inbox.py","--local",temp]; ns["main"]()',
  '    assert json.loads(state.read_text())["files"][model]["status"]=="pending_model_proof" and calls==[b"{}"] and not moves',
  '    assert not (game/"assets/inbox/People"/name).exists()',
  '    ns["main"](); assert json.loads(state.read_text())["files"][model]["status"]=="accepted" and calls==[b"{}",b"{}"]',
  '    assert [p for p,_ in moves]==[model,side]',
  '    ns["main"](); assert len(calls)==2',
  'print("MARE_DROPBOX_REGISTRAR_RETRY_PASS")'
 ].join('\n');
 assert.match(execFileSync('python3',['-c',script],{encoding:'utf8',timeout:10000}),/MARE_DROPBOX_REGISTRAR_RETRY_PASS/);
});


test('Mare Dropbox image review uses exact local pixels and existing approval ledger',async()=>{
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  const start=uploader.indexOf("if (process.argv.includes('--dropbox-image-visual-review'))");
  const end=uploader.indexOf('// [강화 모델]',start);
  assert.ok(start>=0&&end>start);
  const AsyncFunction=Object.getPrototypeOf(async function(){}).constructor;
  const review=new AsyncFunction('process','contentSafety','ROOT','JSON_OUT','fs','path','crypto','Buffer',
    'execFileSync','requestVibe4LoopbackModel','blockedHashes','blockedPaths','console',uploader.slice(start,end));
  const ROOT='roblox-games/mare-essentia',assetRoot=ROOT+'/assets/';
  const manifest=assetRoot+'APPROVED_IMAGES.json',registryPath=ROOT+'/assets-registered.json';
  const digest=bytes=>createHash('sha256').update(bytes).digest('hex');
  const files=new Map(),ledger={},registry={};
  const add=(name,byte,kind='Portraits')=>{
    const key=(kind==='Icons'?'Menu':'Portraits')+'/'+name;
    const source=assetRoot+(kind==='Icons'?'icons':'portraits')+'/'+name+'.png';
    const remote='/Vibe2Transfer/inbox/'+kind+'/'+name+'.png';
    const bytes=Buffer.alloc(128,byte);
    Buffer.from([137,80,78,71,13,10,26,10]).copy(bytes);
    bytes.write('IHDR',12);bytes.writeUInt32BE(512,16);bytes.writeUInt32BE(672,20);bytes[24]=8;bytes[25]=6;
    const hash=digest(bytes);
    ledger[remote]={status:'accepted',kind,file:name+'.png',sha256:hash};
    files.set(source,bytes);
    files.set(source+'.license.json',JSON.stringify({license:'PROJECT_ORIGINAL_ART',author:'hans1177 (owner)',source:'dropbox:'+remote,sha256:hash}));
    return {key,source,bytes,hash};
  };
  const good=add('hero_good',1),held=add('hero_held',2),already=add('hero_registered',3);
  const blocked=add('hero_blocked',4),dupe=add('hero_duplicate',5);
  add('hero_duplicate_other',5);
  const altered=add('hero_wrong_proof',6);
  files.set(altered.source+'.license.json','{}');
  registry[already.key]={assetId:'1'};
  files.set(manifest,JSON.stringify({approved:{'Menu/existing':'a'.repeat(64)}}));
  files.set(assetRoot+'dropbox-imported.json',JSON.stringify({files:ledger}));
  files.set(registryPath,JSON.stringify({assets:registry}));
  files.set(ROOT+'/docs/VISUAL_REMAKE_BRIEF.md','');
  const writes=[],calls=[];
  const memoryFs={
    readFile:async(p)=>{if(!files.has(p))throw Error('missing');return files.get(p);},
    realpath:async(p)=>{if(!files.has(p))throw Error('missing');return path.resolve(p);},
    stat:async(p)=>({isFile:()=>Buffer.isBuffer(files.get(p)),size:files.get(p).length}),
    writeFile:async(p,v)=>{writes.push(p);files.set(p,v);}
  };
  const exit=Symbol('exit');
  const run=async(enabled=true,fail=false)=>assert.rejects(
    review({argv:['--dropbox-image-visual-review'],env:{VIBE2_LOCAL_AI_OWNER_APPROVED:enabled?'true':'false',VIBE2_VISION_MODEL:'vision-local'},exit:n=>{assert.equal(n,0);throw exit;}},
      {autonomousVibeReview:{enabled:true,blockCategories:['unsafe']}},ROOT,registryPath,memoryFs,path,{createHash},Buffer,
      ()=>'1'.repeat(40),async args=>{
        const key=args.prompt.includes(good.key)?good.key:held.key;
        calls.push(key);assert.equal(args.images[0],(key===good.key?good:held).bytes.toString('base64'));
        if(fail)throw Error('local unavailable');
        return JSON.stringify({key,subjectMatch:true,contentSafe:true,visualQuality:true,formatFit:true,uncertain:key===held.key});
      },new Set([blocked.hash]),new Set(),{log:()=>{}}),e=>e===exit);
  await run(false);assert.equal(calls.length,0);assert.equal(writes.length,0);
  await run(true,true);assert.equal(writes.length,0);
  calls.length=0;
  await run();
  assert.deepEqual(calls,[good.key,held.key]);
  assert.deepEqual(writes,[manifest]);
  const out=JSON.parse(files.get(manifest));
  assert.equal(out.approved[good.key],good.hash);
  assert.equal(out.approved['Menu/existing'],'a'.repeat(64));
  assert.equal(out.dropboxVisualReviews[good.key].registrationApproved,true);
  assert.equal(out.dropboxVisualReviews[good.key].nativeRuntimeVerified,false);
  assert.equal(out.dropboxVisualReviews[held.key].registrationApproved,false);
  for(const row of [held,already,blocked,dupe,altered])assert.equal(out.approved[row.key],undefined);
  calls.length=0;await run();assert.equal(calls.length,0);assert.equal(writes.length,1);
  assert.ok(workflow.includes('node tools/company-shared-context.mjs\n          node tools/mare-essentia-upload-assets.mjs --dropbox-image-visual-review'));
  assert.ok(workflow.includes('"$asset_root"/APPROVED_IMAGES.json roblox-games/mare-essentia/assets-registered.json'));
  assert.ok(uploader.includes('MARE_DROPBOX_IMAGE_APPROVAL_REVALIDATION_REQUIRED'));
  for(const reason of ['POLICY_DISABLED','LOCAL_RUNTIME_NOT_AUTHORIZED','VISION_MODEL_NOT_CONFIGURED','ECONNREFUSED','VISUAL_RESPONSE_INVALID','LOCAL_INFERENCE_FAILED']) assert.ok(uploader.slice(start,end).includes(reason),reason);
});


test('Mare Blender preparation and preview are bounded without blocking image approval',()=>{
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  const script=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  const images=workflow.indexOf('- name: Review Dropbox images before Blender');
  const blender=workflow.indexOf('- name: Prepare free Blender source preview');
  const ledger=workflow.indexOf('- name: Refresh asset practice ledger after Roblox registration');
  const recovery=workflow.indexOf('id: card_recovery');
  const registration=workflow.indexOf('id: asset_registration');
  assert.ok(images>=0&&images<recovery&&recovery<registration&&registration<blender&&blender<ledger);
  const acquire=workflow.indexOf('- name: Acquire original CC0 sources before registration');
  const persist=workflow.indexOf('- name: Persist verified held originals independently of registration');
  assert.ok(acquire>=0&&acquire<persist&&persist<images);
  const acquisition=workflow.slice(acquire,persist);
  assert.ok(acquisition.includes('node tools/company-shared-context.mjs'));
  assert.ok(acquisition.includes('--source-only-report='));
  assert.ok(!acquisition.includes('--verify-goods'));
  const persistence=workflow.slice(persist,images);
  assert.ok(persistence.includes('steps.source_acquisition.outcome'));
  assert.ok(persistence.includes('MARE_HELD_ORIGINALS_PERSISTED_COUNT='));
  assert.ok(!persistence.includes('MARE_ASSET_LEDGER_OUTCOME'));
  assert.ok(!persistence.includes('MARE_ASSET_OUTCOME'));
  assert.ok(workflow.includes('--source-report=$RUNNER_TEMP/mare-source-acquisition.json'));
  assert.ok(script.indexOf('if source_only_report:')<script.indexOf('audit, failures, audit_3d = trade_goods_practice()'));
  assert.ok(script.includes('animal_audit = read_json(source_report) if source_report else animal_source_practice()'));
  const setup=workflow.slice(blender,ledger);
  assert.match(setup,/timeout-minutes: 10/);
  assert.ok(setup.includes('sudo timeout --kill-after=5s 45s apt-get'));
  assert.ok(setup.includes('sudo timeout --kill-after=10s 420s apt-get'));
  assert.ok(setup.includes('timeout --kill-after=5s 30s env -i'));
  assert.ok(setup.includes('MARE_BLENDER_GLTF_PREFLIGHT=PASS'));
  assert.ok(workflow.includes("MARE_BLENDER_PREFLIGHT_OK: ${{ steps.blender_preview.outcome == 'success' }}"));
  assert.ok(workflow.includes('MARE_IMAGE_REVIEW_OUTCOME: ${{ steps.dropbox_image_review.outcome }}'));
  assert.ok(workflow.includes('"$asset_root"/APPROVED_IMAGES.json && "$MARE_IMAGE_REVIEW_OUTCOME" != "success"'));
  assert.ok(script.includes('report["sourcePreviewState"] = "BLENDER_PREFLIGHT_RETRY_REQUIRED"'));
  assert.ok(script.includes('render_deadline = time.monotonic() + 720'));
  assert.equal(script.split('timeout=min(600, max(1, int(render_deadline - time.monotonic())))').length-1,2);
  assert.ok(script.includes('MARE_ANIMAL_PREVIEW_BUDGET_DEFERRED'));
  assert.ok(script.includes('SOURCE_PREVIEW_TIMEOUT'));
});
), 'steam_gun and underscore ship IDs preserve exact refit identity');
  assert.ok(battle.includes('if not selectedRefit and not textured and d.Transparency < 0.95'), 'registered refit keeps original untextured materials as well as PBR maps');
  assert.ok(battle.includes('local first, second = if preferMobile then mobileName else fullName, if preferMobile then fullName else mobileName'));
  assert.ok(battle.includes('tpl = group and AssetIds["Naval/" .. first] and group:FindFirstChild(first)'));
  assert.ok(battle.includes('tpl = group and AssetIds["Naval/" .. second] and group:FindFirstChild(second)'));
  assert.ok(ui.includes('ShipsData.refitModelName(shipRefit.id, shipRefit.cannonId, shipRefit.plating, AssetIds)'));
  for(const code of [ships,port,battle,ui]) assert.ok(!code.includes('assets-refined-pending.json'),'unbound registration must never supply gameplay');
});

// [해상전투 버튼 원화] 승인된 투명 단독 PNG만 기존 Q/E/가속 조작에 연결한다.
test('Mare naval battle uses approved HUD images by skill and no colored ship outlines without changing controls',()=>{
  const pathBase='roblox-games/mare-essentia/';
  const naval=fs.readFileSync(pathBase+'src/ReplicatedStorage/Shared/NavalBattle.luau','utf8');
  const approved=JSON.parse(fs.readFileSync(pathBase+'assets/APPROVED_IMAGES.json','utf8')).approved;
  const upload=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const originals=['naval_skill','naval_fire','naval_speed'];
  for(const name of originals){
    const png=fs.readFileSync(pathBase+'assets/icons/'+name+'.png');
    assert.equal(png.subarray(0,8).toString('hex'),'89504e470d0a1a0a',name+':PNG');
    assert.equal(png.readUInt32BE(16),512,name+':width');
    assert.equal(png.readUInt32BE(20),512,name+':height');
    assert.ok(png[25]===6 || png[25]===3 && png.includes(Buffer.from('tRNS')),name+':alpha');
    assert.equal(createHash('sha256').update(png).digest('hex'),approved['Menu/'+name],name+':approval');
    assert.ok(upload.includes("'"+name+".png'"),name+':original-license');
    assert.ok(naval.includes('Menu/'+name),name+':image-binding');
  }
  assert.match(naval,/local speedBtn\s+do\s+local compact = MOBILE_VFX and \(battleViewport\.X < 520 or battleViewport\.X <= battleViewport\.Y\)\s+local size = if compact then MobileUI\.AuxCompact elseif MOBILE_VFX then MobileUI\.AuxNormal else 60\s+local right = if thumbLandscape then -24 - MobileUI\.AttackNormal - MobileUI\.Gap \* 2 else -24\s+speedBtn = mkBtn\("가속", UDim2\.new\(1, right, 1, -24\),\s*UDim2\.fromOffset\(size, size\), Vector2\.new\(1, 1\), "Menu\/naval_speed"\)\s+end/);
  const mobileSpec=fs.readFileSync(pathBase+'src/ReplicatedStorage/Shared/MobileUI.luau','utf8');
  for(const key of ['AuxCompact','AuxNormal']) {
    const size=Number(mobileSpec.match(new RegExp('\\b'+key+'\\s*=\\s*(\\d+)'))?.[1]);
    assert.ok(size>=44 && size<=60,key+': touch target remains bounded');
  }
  assert.match(naval,/local iconKey = if sk\.id == "fire" then "Menu\/naval_fire"\s+elseif sk\.id == "dash" then "Menu\/chart_anchor"\s+elseif sk\.id == "guard" then "Menu\/cc0_shield"\s+elseif sk\.id == "evade" then "Menu\/chart_compass"\s+else "Menu\/naval_skill"/);
  const registered=JSON.parse(fs.readFileSync(pathBase+'assets-registered.json','utf8')).assets;
  for(const key of ['Menu/chart_anchor','Menu/cc0_shield','Menu/chart_compass']){
    assert.match(approved[key],/^[a-f0-9]{64}$/);
    assert.match(String(registered[key].assetId),/^\d+$/);
  }
  assert.doesNotMatch(naval,/NavalNightIdentification|nightOutline/);
  assert.match(naval,/sh\.model:SetAttribute\("NavalShipRole", if enemy then "enemy" elseif sh == me then "flagship" else "ally"\)/);
  assert.match(naval,/lamp\.Enabled = folder:GetAttribute\("NavalTimePhase"\) == "night"/);
  assert.match(naval,/sh\.nightLamp\.Enabled = folder:GetAttribute\("NavalTimePhase"\) == "night" and not sink/);
  assert.match(naval,/speedBtn\.Activated:Connect\(function\(\)/);
  assert.match(naval,/throttle = if throttle >= 1 then 0\.45 elseif throttle > 0\.4 then 0 else 1/);
  assert.match(naval,/local interactable = ready and phase == "duel" and not opts\.cardOnly and not opts\.card/);
  assert.match(naval,/if b\.Interactable ~= interactable then b\.Interactable = interactable end/);
  assert.match(naval,/if now < skillReady\[sk\.id\] or opts\.cardOnly/);
  assert.match(naval,/local art = b:FindFirstChild\("NavalButtonArtwork"\)/);
  const skill=naval.slice(naval.indexOf('function FX.skill('),naval.indexOf('function FX.shipFire('));
  assert.match(skill,/if id ~= "dash" and id ~= "evade" then return end/);
  assert.doesNotMatch(skill,/FX\.shockRing|PointLight|tex = "fire"/);
  assert.match(skill,/sh\.skillWakeUntil = os\.clock\(\) \+ dur/);
  assert.match(skill,/sh\.skillWakeBoost = if id == "dash" then 1\.35 else 1\.2/);
  assert.match(naval,/if now < \(sh\.skillWakeUntil or 0\) then\s+waveBoost = math\.min\(1\.8, waveBoost \* \(sh\.skillWakeBoost or 1\)\)/);
  assert.match(naval,/FX\.burst\(from \+ dir \* 0\.8, dir,/);
  assert.match(naval,/FX\.muzzle\(from, flightDelta\.Unit, style, nc\)/);
  const guard=naval.slice(naval.indexOf('if toPlayer and os.clock() < skillUntil.guard then'),naval.indexOf('if toPlayer then\n\t\t\tnavalSay("duty_pump"'));
  assert.match(guard,/me\.nextGuardCue = os\.clock\(\) \+ 0\.65/);
  assert.match(guard,/FX\.shockRing\(impact, Color3\.fromRGB\(230, 239, 240\), 7, 0\.28\)/);
  assert.match(guard,/end\s+return\s+end/);
});


// [도시 자동 사건·카드 원더 차단] 수동으로 듣는 이야기는 유지하고 같은 방문의 자동 씬만 절제한다.
test('Mare first card has no forced wonder and spontaneous port events are limited to one',()=>{
  const root='roblox-games/mare-essentia/src/ServerScriptService/Services/';
  const discovery=fs.readFileSync(root+'Discovery.luau','utf8');
  const cardGrant=discovery.slice(discovery.indexOf('local function grantCard('),discovery.indexOf('-- [발견] 항구 도착만으로'));
  assert.ok(cardGrant.includes('state.discovered[cardId] = true'),'card rewards still update canonical discovery');
  assert.ok(cardGrant.includes('S.Cardbook.reward(state, "discover"'),'card-drop probability unchanged');
  assert.doesNotMatch(cardGrant,/state\.pendingScene\s*=\s*cardId/,'first and later cards do not summon a blocking wonder movie');
  const quest=fs.readFileSync(root+'Quest.luau','utf8');
  const arrive=quest.slice(quest.indexOf('local function arrivalHooks('),quest.indexOf('-- 항구에 도착하면 받아 둔'));
  for(const token of ['S.History.tick(state)','local offered = offer(state, msgs, "주점에서 소문을 들었다")',
    'S.Chronicle.arrive(state, msgs)','S.Story.autoTrigger(state, msgs)','state._autoEventPort = state.portId'])
    assert.ok(arrive.includes(token),'arrival keeps existing responsibility: '+token);
  assert.ok(arrive.indexOf('S.History.tick(state)')<arrive.indexOf('local offered = offer('));
  assert.ok(arrive.indexOf('local offered = offer(')<arrive.indexOf('S.Chronicle.arrive(state, msgs)'));
  assert.ok(arrive.indexOf('S.Chronicle.arrive(state, msgs)')<arrive.indexOf('S.Story.autoTrigger(state, msgs)'));
  assert.match(arrive,/if offered then[\s\S]*?state\._autoEventPort = state\.portId[\s\S]*?return/);
  assert.match(arrive,/if S\.Chronicle and S\.Chronicle\.arrive\(state, msgs\) then[\s\S]*?return/);
  const history=fs.readFileSync(root+'History.luau','utf8');
  assert.match(history,/if state\._autoEventPort == state\.portId then return nil end/);
  assert.match(history,/h\.seen\[ev\.id\] = math\.floor\(idx\)[\s\S]*?state\._autoEventPort = state\.portId/);
  assert.match(history,/h\.pending = best\.id/,'unseen history is deferred, not marked as seen');
  const payout=quest.slice(quest.indexOf('local function payout('),quest.indexOf('function handlers.Claim('));
  assert.match(payout,/quest\.id ~= "q_first_discovery"/,'first discovered card pays rewards without the passive First Discovery quest movie');
  assert.match(payout,/state\.quests\.done\[quest\.id\] = true/,'auto quest still completes');
  assert.match(payout,/state\.coins \+= quest\.rewardCoins/,'coins are still granted');
  assert.match(payout,/state\.fame \+= quest\.rewardFame/,'fame is still granted');
  assert.match(payout,/not AUTO_KINDS\[quest\.kind\]/,'manual quest completion cutscenes remain unchanged');
  assert.match(payout,/state\._autoEventPort ~= state\.portId and not \(state\.history and state\.history\.pending\)/,'spontaneous end scenes yield to queued history and obey one per visit');
  assert.match(arrive,/state\._autoEventPort = nil/,'leaving then reentering a port resets only the transient one-visit throttle');
  const story=fs.readFileSync(root+'Story.luau','utf8');
  assert.match(story,/function handlers\.PlayStory\(state, p\)/,'player-initiated story stays intact');
  assert.match(quest,/local function offer\(state, msgs, how, personId\)/,'player initiated quests preserved');
});

// Dropbox 후보의 수동 QA도 실제 동일 SHA의 GitHub Actions 검사로 검증한다.
test('Mare Dropbox candidate recognizes exact successful check runs without weakening native merge protection',()=>{
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  const block=workflow.slice(workflow.indexOf('      - name: Open reviewed Dropbox candidate PR'),workflow.indexOf('      - name: Check reviewed animal originals'));
  assert.ok(block.includes("'/commits/'+head+'/check-runs?filter=latest&per_page=100'"));
  assert.ok(block.includes("row.get('head_sha')==head"));
  assert.ok(block.includes("row.get('app',{}).get('slug')=='github-actions'"));
  assert.ok(block.includes("str(row.get('details_url','')).startswith(prefix)"));
  assert.ok(block.includes('CARD_DROPBOX_REQUIRED_CHECK_RUN_NOT_VERIFIED:'));
  assert.ok(block.includes('CARD_DROPBOX_CHECK_RUN_PENDING_OR_FAILED'));
  assert.ok(block.includes('gh pr checks "$pr" --repo "$GITHUB_REPOSITORY" --required'));
  assert.ok(block.includes("no checks reported on the '$CARD_BRANCH' branch"));
  assert.ok(block.includes("no required checks reported on the '$CARD_BRANCH' branch"));
  const guard=block.split('\n').find(line=>line.includes('if [[ "$required_checks" !='));
  assert.ok(guard);
  const script='CARD_BRANCH=exact-candidate\nrequired_checks="$1"\n'+guard+'\nexit 1\nfi\nexit 0\n';
  for(const prefix of ['no checks reported','no required checks reported'])
    assert.doesNotThrow(()=>execFileSync('bash',['-c',script,'--',prefix+" on the 'exact-candidate' branch"]));
  for(const message of ["no required checks reported on the 'other' branch","required check failed","HTTP 403"])
    assert.throws(()=>execFileSync('bash',['-c',script,'--',message]));
  assert.ok(block.includes('gh pr merge "$pr" --repo "$GITHUB_REPOSITORY" --squash --match-head-commit "$head"'));
  assert.ok(!block.includes('--admin'));
  assert.ok(block.indexOf('CARD_DROPBOX_PR_CHECKS_VERIFIED')<block.indexOf('gh pr merge'));
});

test('Mare Dropbox candidate allows only exact post-merge skipped workflows while required checks stay fail closed',()=>{
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  const start=workflow.indexOf('          post_merge_only=');
  const end=workflow.indexOf('          # 수동 실행 검사도',start);
  assert.ok(start>=0&&end>start);
  const gate=workflow.slice(start,end).split('\n').map(line=>line.slice(10)).join('\n');
  const success={status:'completed',conclusion:'success',event:'pull_request'};
  const sync='Roblox Changed Source Runtime Sync', provenance='Vibe2 Merged PR Provenance';
  const skipped={status:'completed',conclusion:'skipped',event:'pull_request'};
  const good={...skipped,path:'.github/workflows/company-roblox-source-drift-sync.yml'};
  const prov={...skipped,path:'.github/workflows/vibe2-merged-pr-provenance.yml'};
  const required={'All Games Development Sync':success,'Vibe QA':success,'Devloop Gates (Mare Essentia)':success};
  const cases=[
    [{...required,[sync]:good,[provenance]:prov},true],
    [{...required,'Vibe QA':skipped},false],
    [{...required,[sync]:{...good,conclusion:'failure'}},false],
    [{...required,[sync]:{...good,status:'in_progress'}},false],
    [{...required,[sync]:{...good,path:'.github/workflows/other.yml'}},false],
    [{...required,[sync]:{...good,event:'workflow_dispatch'}},false],
    [{...required,'unknown skipped check':skipped},false],
  ];
  const program='import json,sys\ncases=json.loads(sys.argv[1])\nfor latest,expected in cases:\n    try:\n'+gate.split('\n').filter(Boolean).map(line=>'        '+line).join('\n')+'\n    except SystemExit:\n        assert not expected\n    else:\n        assert expected\n';
  execFileSync('python3',['-c',program,JSON.stringify(cases)],{encoding:'utf8',timeout:10000});
});

test('Mare Dropbox UI replacement preserves existing verified registration and exact candidate checks',()=>{
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  const stage=workflow.slice(workflow.indexOf('      - name: Stage reviewed Dropbox original'),workflow.indexOf('      - name: Open reviewed Dropbox candidate PR'));
  const pr=workflow.slice(workflow.indexOf('      - name: Open reviewed Dropbox candidate PR'),workflow.indexOf('      - name: Check reviewed animal originals'));
  const recovery=workflow.slice(workflow.indexOf('      - name: Select existing full registration'),workflow.indexOf('      - name: Restore full-color originals'));
  assert.ok(stage.includes("ui = name.startswith('ui_')"));
  assert.ok(stage.includes("relative = 'assets/cardart/'+name+'.png' if ui else"));
  assert.ok(stage.includes("old_raw[25]!=3"));
  assert.ok(stage.includes("previous.get('source')!=str(target)"));
  assert.ok(stage.includes("hashlib.sha256(raw).hexdigest()!=digest"));
  assert.ok(stage.includes("if not ui:"));
  assert.ok(pr.includes("original=root+'cardart/'+name+'.png' if ui else"));
  assert.ok(pr.includes("CARD_DROPBOX_UI_REGISTERED_INDEXED_REQUIRED:"));
  assert.ok(pr.includes("CARD_DROPBOX_UI_PR_PNG_INVALID:"));
  assert.ok(pr.includes("pr['changed_files']!=2"));
  assert.ok(pr.includes("if not ui:"));
  assert.ok(recovery.includes("CARD_UI_APPROVED_REGISTRATION_RECOVERY"));
  assert.ok(recovery.includes("old.get('sourceSha256')==digest"));
  assert.ok(recovery.includes("hashlib.sha256(raw).hexdigest()!=digest"));
  assert.ok(recovery.includes("MARE_MODELS_ONLY=false"));
});

test('Mare indexed PNG audit separates exact registered SHA from archived and pending originals',()=>{
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  const block=workflow.slice(workflow.indexOf('      - name: Audit 256-color indexed'),workflow.indexOf('      - name: Practice and verify approved trade goods'));
  assert.ok(block.includes("hashlib.file_digest(f, 'sha256').hexdigest()"));
  assert.ok(block.includes("row.get('sourceSha256')"));
  assert.ok(block.includes("row.get('assetType') == 'Image'"));
  assert.ok(block.includes("'icons', 'materials', 'menu', 'goods'"));
  assert.ok(block.includes('ART_PALETTE256_REGISTERED_SHA_MATCH'));
  assert.ok(block.includes('ART_PALETTE256_OTHER_SOURCE'));
  assert.ok(block.includes('ART_PALETTE256_REGISTERED_KEYS='));
  assert.ok(block.includes('PNG_INDEXED_HEADER_ONLY_NOT_FULL_COLOR_OR_RUNTIME_AUDIT'));
});


test('강화 자산 미연결 등록 대상은 동일 게임 본편 또는 최신 전용 비공개 검증 장소만 허용',()=>{
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'mare-private-target-'));
  try{
    const source=fs.readFileSync('tools/devloop/register_asset.py','utf8');
    const script=String.raw`import sys,tempfile,pathlib,subprocess,json,shutil,os
root=pathlib.Path(sys.argv[1]); fixture=pathlib.Path(sys.argv[2]); game=fixture/'roblox-games/mare-essentia'; hold=game/'assets/inbox-hold'; hold.mkdir(parents=True); model=hold/'test.glb'; model.write_bytes(b'fixture')
tools=fixture/'tools/devloop'; tools.mkdir(parents=True)
for name in ('register_asset.py','glb_tool.py','glb_preview.py','review_answer.py'):
    shutil.copy2(root/'tools/devloop'/name,tools/name)
policy=fixture/'company-learning'; policy.mkdir(); shutil.copy2(root/'company-learning/platform-release-roadmap.json',policy/'platform-release-roadmap.json')
(game/'experience-target.json').write_text(json.dumps({'gameId':'mare-essentia','universeId':'100','placeId':'200'}))
def git(*args):
    return subprocess.check_output(['git',*args],cwd=fixture,text=True,stderr=subprocess.DEVNULL).strip()
git('init','-b','company-runtime'); git('config','user.name','fixture'); git('config','user.email','fixture@example.invalid'); git('remote','add','origin',str(fixture))
target={'gameId':'mare-essentia','universeId':'101','placeId':'201','verified':True,'dedicated':True,'shared':False,'internalOnly':True,'publicDiscoveryAllowed':False,'visibilityIntent':'PRIVATE_OR_RESTRICTED_TEST_EXPERIENCE','bootstrapState':'PUBLISHED_PRIVATE'}
runtime={'published':True,'validationOnly':True,'releaseClaim':False,'canonicalGameTarget':False,'universeId':'101','placeId':'201','versionNumber':'1','sourceRevision':'a'*40,'artifactIdentity':'sha256:'+'b'*64}
item={'gameId':'mare-essentia','robloxValidationTarget':target,'robloxRuntimeCandidateEvidence':runtime,'robloxSourceCommit':runtime['sourceRevision'],'robloxBuildArtifactIdentity':runtime['artifactIdentity']}
def record(items,refresh=True):
    (fixture/'development-queue.json').write_text(json.dumps({'items':items}))
    git('add','development-queue.json'); git('commit','--allow-empty','-m','fixture'); 
    if refresh: git('update-ref','refs/remotes/origin/company-runtime',git('rev-parse','HEAD'))
def run(u='101',p='201',resume=False):
    r=subprocess.run([sys.executable,str(tools/'register_asset.py'),str(game),'--refined-private-check',str(model),'--target',u,p]+(['--resume'] if resume else []),cwd=fixture,text=True,capture_output=True)
    assert r.returncode!=0
    return r.stdout+r.stderr
record([item])
assert 'TARGET_LEDGER_VERIFIED=101:201:' in run()
assert 'CANONICAL_UNBOUND_TARGET_VERIFIED=100:200:' in run('100','200')
assert 'PREFLIGHT=REJECTED' in run('100','200')  # 대상 승인만으로 후보 등록 승인 아님
record([{**item,'robloxPublicationTarget':{'gameId':'mare-essentia','universeId':'100','placeId':'200'}}]); assert 'CANONICAL_UNBOUND_TARGET_VERIFIED=100:200:' in run('100','200')
record([{**item,'robloxPublicationTarget':{'gameId':'other','universeId':'100','placeId':'200'}}]); assert 'CANONICAL_PUBLICATION_TARGET_MISMATCH' in run('100','200')
record([{**item,'robloxValidationTarget':{**target,'universeId':'100'}}]); assert 'CANONICAL_VALIDATION_TARGET_COLLISION' in run('100','200')
record([item,{'gameId':'other','robloxPublicationTarget':{'placeId':'200'}}]); assert 'OTHER_GAME_TARGET_FORBIDDEN' in run('100','200')
record([item]); record([item],False); assert 'RUNTIME_LEDGER_STALE' in run('100','200')
record([item]); assert 'CANONICAL_TARGET_FORBIDDEN' in run('100','201')
assert 'CANONICAL_TARGET_FORBIDDEN' in run('101','200')
record([{'gameId':'mare-essentia'}]); assert 'VERIFIED_VALIDATION_TARGET_REQUIRED' in run()
record([item,{'gameId':'other','robloxValidationTarget':{'universeId':'101'}}]); assert 'OTHER_GAME_TARGET_FORBIDDEN' in run()
record([item]); record([item],False); assert 'RUNTIME_LEDGER_STALE' in run()
record([item])
import hashlib
digest=hashlib.sha256(b'fixture').hexdigest()
(game/'assets-registered.json').write_text(json.dumps({'assets':{}}))
model=hold/'ship-refit-basic-p0-full.glb'; model.write_bytes(b'fixture')
proof={'derived':True,'sourceSha256':digest,'shipBlueprintId':'ship','cannon':'basic','plating':0,'variant':'full','originalFiles':[{'assetKey':'Naval/ship-v5','repositoryPath':'missing'}]}
def evidence():
    pathlib.Path(str(model)+'.license.json').write_text(json.dumps(proof))
    pathlib.Path(str(model)+'.quality.json').write_text(json.dumps({'selected':digest}))
evidence()
assert 'UNIFIED_MOBILE_CANDIDATE_REQUIRED' in run('100','200')
model=hold/'ship-refit-basic-p0-mobile.glb'; model.write_bytes(b'fixture')
proof['variant']='mobile'; proof['originalFiles'][0]['assetKey']='Naval/ship-v5-mobile'; evidence()
pending=game/'assets-refined-pending.json'
pending.write_text(json.dumps({'gameId':'mare-essentia','universeId':'100','assets':{'Naval/ship-refit-basic-p0':{'sourceSha256':digest}}}))
assert 'UNIFIED_ALREADY_RECORDED' in run('100','200')
pending.write_text(json.dumps({'gameId':'other','universeId':'100','assets':{}}))
assert 'UNIFIED_PENDING_LEDGER_INVALID' in run('100','200')
quality=pathlib.Path(str(model)+'.quality.json'); quality.write_text(json.dumps({'selected':digest,'sourceSha256':'a'*64,'reviewEvidence':{'sheetSha256':'b'*64}}))
review=pathlib.Path(str(model)+'.review'); review.mkdir(); (review/'REVIEW.md').write_text('fixture')
entry={'sourceSha256':digest,'source':str(model.relative_to(fixture)),'parentSha256':'a'*64,'sheetSha256':'b'*64,'qualityReportSha256':hashlib.sha256(quality.read_bytes()).hexdigest(),'reviewSha256':hashlib.sha256((review/'REVIEW.md').read_bytes()).hexdigest(),'assetType':'Model','license':proof.get('license'),'activeBinding':False,'nativeRuntimeVerified':False,'usePermissionGranted':False,'registrationStatus':'UPLOAD_OPERATION_PENDING','operationPath':'operations/known'}
def save_entry():
    pending.write_text(json.dumps({'gameId':'mare-essentia','universeId':'100','assets':{'Naval/ship-refit-basic-p0':entry}}))
save_entry()
assert 'UNIFIED_ALREADY_RECORDED' in run('100','200')
assert 'PREFLIGHT=REJECTED: REFINED_PRIVATE_PARENT_NOT_APPROVED' in run('100','200',True)
entry['registrationStatus']='UPLOAD_REQUEST_RESERVED'; save_entry()
assert 'UNIFIED_RESUME_EVIDENCE_INVALID' in run('100','200',True)
entry['registrationStatus']='ASSET_ID_ISSUED_PERMISSION_PENDING'; entry['assetId']='300'; save_entry()
assert 'PREFLIGHT=REJECTED: REFINED_PRIVATE_PARENT_NOT_APPROVED' in run('100','200',True)
entry['reviewSha256']='c'*64; save_entry()
assert 'UNIFIED_RESUME_EVIDENCE_INVALID' in run('100','200',True)
pending.unlink()
assert 'UNIFIED_RESUME_RECORD_REQUIRED' in run('100','200',True)
(game/'assets-registered.json').write_text(json.dumps({'assets':{'Naval/ship-refit-basic-p0':{}}}))
assert 'UNIFIED_ACTIVE_KEY_ALREADY_EXISTS' in run('100','200')
assert model.read_bytes()==b'fixture'
`;
    assert.match(source,/REFINED_PRIVATE_CANONICAL_TARGET_FORBIDDEN/);
    assert.match(source,/registrationLedgerMustRemainSeparateFromActiveBindings/);
    assert.match(source,/canonicalRegistrationDoesNotAuthorizePublicationOrRuntimeUse/);
    execFileSync('python3',['-c',script,process.cwd(),dir],{encoding:'utf8',timeout:30000});
  }finally{fs.rmSync(dir,{recursive:true,force:true});}
});

test('강화 통합형 업로드는 기존 등록 루프와 원격 미장착 장부만 사용하고 활성 게시를 변경하지 않는다',()=>{
  const file='tools/mare-essentia-upload-assets.mjs';
  const source=fs.readFileSync(file,'utf8');
  execFileSync(process.execPath,['--check',file],{encoding:'utf8'});
  const gate=source.slice(source.indexOf('if (refinedRegisterArg) {'),source.indexOf('async function persistRefinedLedger()'));
  assert.ok(gate.includes("GITHUB_WORKFLOW!=='Owner Mare Essentia Register Assets'"));
  assert.ok(gate.includes("tools/company-shared-context.mjs"));
  assert.ok(gate.includes("MODEL_REFINEMENT_UNIFIED_PREFLIGHT="));
  assert.ok(gate.includes("MODEL_REFINEMENT_PRIVATE_PREFLIGHT=PASS"));
  assert.ok(gate.includes("report.selected!==digest"));
  const save=source.slice(source.indexOf('async function persistRefinedLedger()'),source.indexOf('async function prepareLicensedOriginals()'));
  assert.ok(save.includes("current!==refinedLedgerSha"));
  assert.ok(save.includes("readRemote()!==expected"));
  const upload=source.slice(source.indexOf("registrationStatus:'UPLOAD_REQUEST_RESERVED'"));
  assert.ok(upload.indexOf('await persistRefinedLedger()')<upload.indexOf("method: 'POST'"));
  assert.ok(upload.indexOf('UPLOAD_OPERATION_PENDING')>=0 && upload.indexOf('let assetId =')>upload.indexOf('UPLOAD_OPERATION_PENDING'));
  assert.ok(upload.indexOf('ASSET_ID_ISSUED_PERMISSION_PENDING')<upload.indexOf('pendingPermissions.push({id, assetId})'));
  assert.ok(upload.includes('REFINED_REGISTER_ASSET_ID_CONFLICT'));
  assert.ok(upload.includes("registrationStatus='REGISTERED_PRIVATE_RUNTIME_QA_PENDING'"));
  assert.ok(source.includes("refinedPlan ? refinedLedgerPath : JSON_OUT"));
  const finishStart=source.indexOf("const row=registry.assets[refinedPlan.kind+'/'+refinedPlan.name]");
  assert.ok(finishStart>=0,'refined registration completion must exist');
  const finish=source.slice(finishStart);
  const exit=finish.indexOf('process.exit(confirmed?0:1)');
  const activeRegistryWrite=finish.indexOf('await fs.writeFile(JSON_OUT');
  const activeLuauWrite=finish.indexOf('await fs.writeFile(LUAU_OUT');
  assert.ok(exit>=0 && activeRegistryWrite>exit);
  assert.ok(exit>=0 && activeLuauWrite>exit);
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  assert.ok(workflow.includes('gh workflow run owner-mare-essentia-direct-publish.yml --ref main'));
});

// [Mare 카드 목록] 다음 페이지는 기존 타일을 재생성하지 않는다.
test('Mare card gallery appends only new page tiles and resets on filter change', () => {
  const gallery = fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/CardGallery.luau','utf8');
  const build = gallery.split('function Gallery.build(')[1];
  for (const token of ['local renderedCount = 0','local function rebuild(append)','not append or renderedFilter ~= state.filter','n > renderedCount and n <= state.page * PAGE','renderedCount = shown','moreButton:Destroy()','state.page += 1 rebuild(true)','state.filter, state.page = f.id, 1']) assert.ok(build.includes(token),token);
  for (const total of [0,1,47,48,49,96,97,144,150,288,1000]) {
    let rendered = 0, created = 0;
    for (let page=1; page<=Math.max(1,Math.ceil(total/48)); page++) {
      const next = Math.min(total,page*48);
      created += next-rendered;
      assert.ok(next-rendered<=48);
      rendered=next;
    }
    assert.equal(created,total);
  }
});

test('강화 등록 중단 복구는 기존 작업 번호나 발급 ID만 사용한다',()=>{
  const source=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const flow=source.slice(source.indexOf("registrationStatus:'UPLOAD_REQUEST_RESERVED'"),source.indexOf('// 사용 권한: 공식 BatchGrantPermissionsRequest'));
  assert.ok(flow.includes('if (item.refined && item.resume)'));
  assert.ok(flow.includes('initial={path:row.operationPath}'));
  assert.ok(flow.includes("} else {\n      initial = await request"));
  assert.ok(flow.includes("item.resume && registry.assets[id].registrationStatus==='ASSET_ID_ISSUED_PERMISSION_PENDING'"));
  assert.ok(source.includes('remoteSha!==refinedLedgerSha'));
  assert.ok(source.includes("MODEL_REFINEMENT_UNIFIED_RESUME="));
});

// 기존 정기 등록 경로에서 미장착 승인 후보만 발급하고 재개한다.
test('refined automatic registration uses the existing scheduled owner route only',()=>{
  const w=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  const start=w.indexOf('      - name: Register one reviewed refined model through existing owner route');
  const end=w.indexOf('      - name: Upload licensed models and menu icons to Roblox and write AssetIds',start);
  assert.ok(start>=0&&end>start);
  const s=w.slice(start,end);
  for(const required of ['github.event_name == \'schedule\'','tools/company-shared-context.mjs','refs/remotes/origin/company-runtime','UPLOAD_OPERATION_PENDING','ASSET_ID_ISSUED_PERMISSION_PENDING','git\',\'ls-files\',\'--error-unmatch','MODEL_REFINEMENT_PRIVATE_PREFLIGHT=PASS','tools/devloop/register_asset.py','tools/mare-essentia-upload-assets.mjs','--refined-register=','--refined-resume','REFINED_AUTO_REGISTERED_RUNTIME_QA_PENDING'])assert.ok(s.includes(required),required);
  assert.ok(s.indexOf('MODEL_REFINEMENT_PRIVATE_PREFLIGHT=PASS')<s.indexOf('--refined-register='));
  assert.doesNotMatch(s,/--all-yes|publishRobloxPlace|activateUniverse|AssetIds\.luau/);
  const py=s.split("python3 - <<'PY'\n")[1].split('\n          PY')[0].replace(/^          /gm,'');
  execFileSync('python3',['-c','import ast,sys; ast.parse(sys.stdin.read())'],{input:py,encoding:'utf8'});
});

// 모든 승인 원화 종류는 기존 정기 등록 경로에서만 발급한다.
test('approved art recovery covers all existing image directories and preserves original IDs',()=>{
 const w=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
 const s=w.slice(w.indexOf('      - name: Select existing full registration'),w.indexOf('      - name: Restore full-color originals'));
 for(const kind of ['CardArt','Goods','Menu','Portraits','Materials'])assert.ok(s.includes(kind));
 assert.ok(s.includes('name in sealed'));
 assert.ok(s.includes("old.get('sourceSha256')==digest and old.get('usePermissionGranted') is True"));
 assert.ok(s.includes('hashlib.sha256(raw).hexdigest()!=digest'));
 assert.ok(s.includes('raw[25] in (2,6)'));
 const py=s.split("python3 - <<'PYRECOVERY'\n")[1].split('\n          PYRECOVERY')[0].replace(/^          /gm,'');
 execFileSync('python3',['-c','import ast,sys; ast.parse(sys.stdin.read())'],{input:py,encoding:'utf8'});
 const u=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
 assert.ok(u.includes("['Menu','Portraits','Materials'].includes(item.kind)"));
 assert.ok(u.includes('APPROVED_IMAGE_SOURCE_CHANGED_REUPLOAD'));
 assert.ok(u.includes("(item.assetType === 'Image' && approvedImages[id] === sourceSha256)"));
 assert.ok(u.includes('MARE_ASSET_REPLACEMENT_ROLLBACK=OLD_IDS_PRESERVED'));
 execFileSync(process.execPath,['--check','tools/mare-essentia-upload-assets.mjs'],{encoding:'utf8'});
});

test('문화권 데이터셋 수급은 기존 보관 경로에서 CC0와 동일 원본 식별자를 검사한다', () => {
  const code=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  for(const name of ["malabar","britain","wafrica","colonial","china","france","swahili","pacific","korea","iberia","desert","creole","seasia","italy","tropic","ottoman","brick","hanse","nordic","stone","med"]) for(const gender of ['male','female']) assert.ok(code.includes('outfit_'+name+'_coat_'+gender));
  assert.ok(code.includes('uid in held_uids'));
  assert.ok(code.includes('digest in held_hashes'));
  const residentCollector=code.split('def collect_resident_objaverse(')[1].split('\ndef ')[0];
  assert.match(residentCollector,/time\.time\(\) \/\/ 300/);
  assert.ok(residentCollector.includes('(targets + targets)[start:start+3]'));
  assert.ok(residentCollector.includes('if report["downloadAttempts"] >= 3:'));
  assert.ok(code.includes('entry.get("license") != "cc0"'));
  assert.ok(code.includes('collect_resident_objaverse(report, scene_targets, blocked_paths, blocked_hashes, registry, seen)'));
  assert.ok(workflow.includes('MARE_RESIDENT_DATASET_PROOF_INVALID'));
  // 기존 수급 대상은 튜플이므로 랜드마크 한 건과 주민 두 건을 같은 자료형으로 결합한다.
  assert.ok(residentCollector.includes('targets = (landmark,) + targets[:2]'));
  assert.ok(residentCollector.includes('MARE_BUILDING_DATASET_PRIORITY'));
  assert.ok(residentCollector.includes('OBJAVERSE_BUILDING_HELD_ONLY'));
  assert.ok(workflow.includes('HISTORICAL_BUILDING_REFERENCE_ONLY'));
  assert.ok(code.includes('MARE_BUILDING_PRIORITY_PROP_DOWNLOAD_DEFERRED'));
  // 기존 수집 경로에서 건축 수요가 실제로 있을 때만 모션 예약을 제외한다.
  execFileSync('python3',['-c', [
    'import ast,re,types',
    'tree=ast.parse(open("tools/devloop/assets_wanted.py",encoding="utf-8").read())',
    'fn=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=="animal_source_practice")',
    'focus=next(n for n in fn.body if isinstance(n,ast.Assign) and any(isinstance(t,ast.Name) and t.id=="building_focus" for t in n.targets))',
    'guard=next(n.test for n in fn.body if isinstance(n,ast.If) and "not building_focus" in ast.unparse(n.test))',
    'for source_only,targets,expected in [(True,{"korea_house_1":"Town"},True),(True,{"london_bld_dock":"Town"},True),(True,{"human_walk":"Motion"},False),(False,{"korea_house_1":"Town"},False)]:',
    ' ns=dict(re=re,source_only=source_only,scene_targets=targets,report={"downloadAttempts":0})',
    ' exec(compile(ast.Module(body=[focus],type_ignores=[]),"<focus>","exec"),ns)',
    ' assert ns["building_focus"]==expected',
    ' assert eval(compile(ast.Expression(guard),"<guard>","eval"),ns)==(source_only and not expected)',
    'collector=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=="collect_resident_objaverse")',
    'restriction=next(n for n in collector.body if isinstance(n,ast.If) and isinstance(n.test,ast.Call) and isinstance(n.test.func,ast.Attribute) and n.test.func.attr=="get" and n.test.args and isinstance(n.test.args[0],ast.Constant) and n.test.args[0].value=="buildingSourceFocus")',
    'filter_assignment=restriction.body[0]',
    'for focus_on in (True,False):',
    ' ns=dict(report={"buildingSourceFocus":focus_on},scene_targets={"korea_house_1":"Town","outfit_korea_coat_male":"People"},targets=(("korea_house_1","house","x"),("outfit_korea_coat_male","coat","x")))',
    ' node=ast.If(test=restriction.test,body=[filter_assignment],orelse=[])',
    ' exec(compile(ast.fix_missing_locations(ast.Module(body=[node],type_ignores=[])),"<filter>","exec"),ns)',
    ' assert len(ns["targets"])==(1 if focus_on else 2)',
  ].join('\n')],{stdio:'pipe'});
  assert.ok(code.includes('if building_picks or building_focus:'));

  // 공용 시설은 항구 수만큼 원본을 재수집하지 않는다. 고유 경관 및 공방은 유지한다.
  execFileSync('python3',['-c', [
    'import ast',
    'tree=ast.parse(open("tools/devloop/assets_wanted.py",encoding="utf-8").read())',
    'fn=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=="scene_source_targets")',
    'start=next(i for i,n in enumerate(fn.body) if isinstance(n,ast.Assign) and any(isinstance(t,ast.Name) and t.id=="shared_facility_slots" for t in n.targets))',
    'block=ast.Module(body=fn.body[start:start+4],type_ignores=[])',
    'for culture in ({}, {"britain":["britain_bld_well","britain_bld_market_stalls","britain_bld_mill"]}):',
    ' targets={"london_bld_well":"Town","london_bld_mill":"Town","london_bld_market_stalls":"Town","london_landmark_full":"Town","london_workshop_coal":"Town","britain_bld_well":"Town"}',
    ' targets["dover_bld_market_stalls"]="Town"',
    ' ns=dict(MAJOR_PORTS={"london"},culture_assets=culture,port_assets={"london":{k:1 for k in targets if k.startswith("london_")},"dover":{"dover_bld_market_stalls":1}},outstanding=targets.copy(),progress={})',
    ' exec(compile(block,"<shared-facilities>","exec"),ns)',
    ' assert ns["progress"]["sharedFacilityPortSlotsDeferred"]==(3 if culture else 0)',
    ' assert ("london_bld_well" in ns["outstanding"])== (not culture)',
    ' assert ("dover_bld_market_stalls" in ns["outstanding"])== (not culture)',
    ' assert all(k in ns["outstanding"] for k in ("britain_bld_well","london_bld_market_stalls","london_landmark_full","london_workshop_coal"))',
  ].join('\n')],{stdio:'pipe'});

  execFileSync('python3',['-c', [
    'import ast,re',
    'tree=ast.parse(open("tools/devloop/assets_wanted.py",encoding="utf-8").read())',
    'collector=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=="collect_resident_objaverse")',
    'rows=ast.literal_eval(next(n.value for n in collector.body if isinstance(n,ast.Assign) and isinstance(n.targets[0],ast.Name) and n.targets[0].id=="building_queries"))',
    'assert len(rows)==22 and len({r[0] for r in rows})==22',
    'patterns={culture:terms for culture,query,terms in rows}',
    'for culture,query,terms in rows: re.compile(terms,re.I)',
    'assert re.search(patterns["korea"],"traditional Korean hanok",re.I)',
    'assert re.search(patterns["japan"],"Edo machiya",re.I)',
    'assert re.search(patterns["ottoman"],"Ottoman timber house",re.I)',
    'assert not re.search(patterns["seasia"],"generic European house",re.I)',
    'assert not re.search(patterns["china"],"Chinese sofa",re.I)',
  ].join('\n')],{stdio:'pipe'});
  assert.ok(residentCollector.includes('for query in ordered_queries[:2]:'));
  assert.ok(residentCollector.includes('MARE_DATASET_SOURCE_FAILURE'));
  assert.ok(residentCollector.includes('MARE_DATASET_SEARCH_FILTER_RETRY'));
  assert.ok(residentCollector.includes('if error.code != 400 or not search_filters:'));
  assert.ok(residentCollector.includes('if http_status == 400:'));
  assert.ok(residentCollector.includes('detail.get("isDownloadable") is not True'));
  assert.ok(residentCollector.includes('(detail.get("license") or {}).get("slug") != "cc0"'));
  execFileSync('python3',['-c', [
    'import ast,json,urllib.parse,urllib.error',
    'tree=ast.parse(open("tools/devloop/assets_wanted.py",encoding="utf-8").read())',
    'collector=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=="collect_resident_objaverse")',
    'loop=next(n for n in ast.walk(collector) if isinstance(n,ast.For) and ast.unparse(n.iter)=="ordered_queries[:2]")',
    'compiled=compile(ast.Module(body=[loop],type_ignores=[]),"<search-recovery>","exec")',
    'for status in (400,429,503):',
    ' calls=[]',
    ' def read(url,limit):',
    '  calls.append(urllib.parse.parse_qs(urllib.parse.urlsplit(url).query))',
    '  if len(calls)==1: raise urllib.error.HTTPError(url,status,"test",{},None)',
    '  return json.dumps({"results":[{"uid":"test"}]})',
    ' ns=dict(urllib=urllib,json=json,read_public=read,api="https://example.org/",license_uid="test",search_filters=True,ordered_queries=["test"])',
    ' try: exec(compiled,ns)',
    ' except urllib.error.HTTPError as e: assert status!=400 and e.code==status',
    ' else: assert status==400 and ns["search_filters"] is False',
    ' assert len(calls)==(2 if status==400 else 1)',
    ' if status==400: assert set(calls[1])=={"type","q"}',
  ].join('\n')],{stdio:'pipe'});
  assert.ok(residentCollector.includes('if http_status in (429, 503):'));
  assert.ok(code.includes('MARE_SOURCE_ARCHIVE_INVENTORY_UNAVAILABLE'));
  assert.ok(code.includes('for row in report["candidates"] if row.get("modelMembers")'));
  execFileSync('python3',['-c','targets=(("a",),("b",),("c",)); landmark=("town",); selected=(landmark,)+targets[:2]; assert selected==(landmark,targets[0],targets[1])'],{encoding:'utf8'});
  assert.ok(residentCollector.includes('"Town/" + name in observed'));
  assert.ok(residentCollector.includes('proof["regionalAdaptationRequired"] = True'));
  assert.ok(workflow.includes('HISTORICAL_LANDMARK_REFERENCE_ONLY'));
  assert.ok(workflow.includes("[dataset_kind+'/'+name]"));
  execFileSync('python3',['-c', [
    'import ast,re',
    'tree=ast.parse(open("tools/devloop/assets_wanted.py", encoding="utf-8").read())',
    'fn=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=="resident_dataset_identity")',
    'ns={"re":re}; exec(compile(ast.Module(body=[fn],type_ignores=[]),"<identity>","exec"),ns)',
    'check=ns["resident_dataset_identity"]; uid="a"*32',
    'row={"uid":uid,"name":"Traditional Hanfu","user":{"username":"artist"},"isAgeRestricted":False}',
    'assert check(row,uid,"artist","hanfu")',
    'assert not check(row,"b"*32,"artist","hanfu")',
    'assert not check(row,uid,"other","hanfu")',
    'assert not check(row,uid,"artist","hanbok")',
    'assert not check({**row,"isAgeRestricted":True},uid,"artist","hanfu")',
    'collector=next(n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=="collect_resident_objaverse")',
    'targets=dict((name,(query,terms)) for name,query,terms in ast.literal_eval(next(n.value for n in collector.body if isinstance(n,ast.Assign) and isinstance(n.targets[0],ast.Name) and n.targets[0].id=="targets")))',
    'aliases=ast.literal_eval(next(n.value for n in collector.body if isinstance(n,ast.Assign) and isinstance(n.targets[0],ast.Name) and n.targets[0].id=="query_aliases"))',
    'assert len(targets)==42 and set(aliases)<=set(targets)',
    'terms=ast.literal_eval(next(n.value for n in collector.body if isinstance(n,ast.Assign) and isinstance(n.targets[0],ast.Name) and n.targets[0].id=="landmark_terms"))',
    'assert re.search(terms,"Istanbul Sultan Ahmed Mosque",re.I)',
    'assert re.search(terms,"Ottoman camii",re.I)',
    'assert not re.search(terms,"Generic mosque",re.I)',
    'assert not re.search(terms,"Istanbul modern apartment",re.I)',
    'assert "한복 치마" in aliases["outfit_korea_coat_female"]',
    'assert "Kerala mundu" in aliases["outfit_malabar_coat_male"]',
    'assert re.search(targets["outfit_china_coat_female"][1],"传统襦裙")',
    'assert not re.search(targets["outfit_wafrica_coat_female"][1],"Gele headwear",re.I)',
    'assert not re.search(targets["outfit_iberia_coat_female"][1],"Mantilla veil",re.I)',
    'assert not re.search(targets["outfit_creole_coat_female"][1],"Tignon headwrap",re.I)',
  ].join('\n')],{stdio:'pipe'});
});

test('오너 자체 주민 외형 예외는 복장 헤어 착용 장신구에만 적용되고 원본 검수는 유지된다', () => {
  const rules=fs.readFileSync('roblox-games/mare-essentia/docs/RULES.md','utf8');
  const spec=fs.readFileSync('roblox-games/mare-essentia/docs/residents/OUTFIT_SPEC.md','utf8');
  const agent=fs.readFileSync('AGENTS.md','utf8');
  for(const doc of [rules,spec,agent]) for(const prefix of ['outfit_','hair_','acc_']) assert.ok(doc.includes(prefix));
  const code=fs.readFileSync('tools/devloop/register_asset.py','utf8');
  const upload=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  assert.ok(code.includes('or kind != "People"'));
  assert.ok(code.includes('m.get("reviewedSha256") != h'));
  assert.ok(code.includes('m.get("r15FitQa") != "PASS"'));
  assert.ok(upload.includes("const projectResidentAppearance = characterFinish && sourceLicense?.license === 'PROJECT_ORIGINAL_ART'"));
  assert.ok(upload.includes("sourceLicense.source === 'owner-directed-original-resident-appearance'"));
  assert.ok(upload.includes("sourceLicense.license !== 'CC0-1.0' && !projectResidentAppearance"));
  assert.ok(upload.includes('sourceLicense.reviewedSha256 !== digest'));
  assert.ok(upload.includes('R15_PROJECT_APPEARANCE_GEOMETRY_PBR_INVALID'));
  assert.ok(upload.includes('const beardLimit = ') && upload.includes(' ? 6000 : 10000;'));
  assert.ok(upload.includes('triangles <= 0 || triangles > beardLimit || triangles !== sourceLicense.triangles'));
  const wanted=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  assert.ok(wanted.includes('0 < geometry["triangles"] <= 10000'));
  assert.ok(upload.includes('sourceLicense.visualQualityApproved !== true'));
  assert.ok(upload.includes("sourceLicense.r15FitQa !== 'PASS'"));
  assert.ok(upload.includes('sourceLicense.historicalFitVerified !== true'));
  assert.ok(upload.includes('R15_EXTERNAL_CC0_PROOF_REQUIRED'));
  execFileSync('python3',['-c','import ast,sys; ast.parse(sys.stdin.read())'],{input:code,encoding:'utf8'});
  execFileSync(process.execPath,['--check','tools/mare-essentia-upload-assets.mjs'],{encoding:'utf8'});
});

test('Mare unapproved resident repair holds do not block unrelated valid registration',()=>{
  const source=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const start=source.indexOf('let residentRepairHoldCount = 0;');
  const end=source.indexOf('for (const [name, row] of Object.entries(refinedPlan ? {} : registry.assets))',start);
  assert.ok(start>=0&&end>start);
  const held=new Map([
    ['People/hair_korea_female','hair missing maps'],
    ['People/outfit_italy_vest_male','outfit over budget'],
    ['People/hair_existing','registered model fault'],
    ['People/hair_planned','planned model fault'],
  ]);
  const planFailures=['actual unrelated failure'];
  const result=runInNewContext(source.slice(start,end)+'\nresidentRepairHoldCount', {
    residentRepairHolds:held,registry:{assets:{'People/hair_existing':{assetId:'123'}}},
    plan:[{kind:'People',name:'hair_planned'},{kind:'Town',name:'valid'}],
    planFailures,console:{log(){},error(){}}
  });
  assert.equal(result,2);
  assert.deepEqual(planFailures,['actual unrelated failure','registered model fault','planned model fault']);
  for(const marker of ['MARE_RESIDENT_GEOMETRY_REPAIR_REQUIRED','MARE_RESIDENT_ACTUAL_MATERIAL_REPAIR_REQUIRED']){
    const pos=source.indexOf(marker);
    assert.ok(pos>0);
    const block=source.slice(pos-300,pos+160);
    assert.ok(block.includes("residentRepairHolds.set(kind + '/' + name, failure)"));
    assert.ok(block.includes('continue;'));
    assert.ok(!block.includes('planFailures.push(failure)'));
  }
  assert.ok(source.includes("throw new Error('R15_PROJECT_APPEARANCE_SOURCE_HASH_INVALID:' + f)"));
  assert.ok(source.includes('const failures = [...planFailures]'));
  assert.ok(source.includes('RESIDENT_REPAIR_HOLD_COUNT='));
  assert.ok(source.includes('REGISTRATION_APPROVED=false; NATIVE_QA=UNVERIFIED'));
  assert.ok(source.includes('process.exitCode = 1;'));
  execFileSync(process.execPath,['--check','tools/mare-essentia-upload-assets.mjs'],{encoding:'utf8'});
});

test('Mare Dropbox model proof keeps verified CC0 derivation and rejects missing or mismatched evidence',()=>{
  const code=fs.readFileSync('tools/devloop/dropbox_inbox.py','utf8');
  const script=[
    'import ast,hashlib,json,os,re,struct,subprocess,tempfile',
    'from pathlib import Path',
    'tree=ast.parse(open("tools/devloop/dropbox_inbox.py",encoding="utf-8").read())',
    'fns=[n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name in ("blob_sha","check_model_proof")]',
    'ns={"hashlib":hashlib,"json":json,"os":os,"re":re,"struct":struct,"subprocess":subprocess,"MAX_PROOF":262144,"MAX_MODEL":20971520}',
    'exec(compile(ast.Module(body=fns,type_ignores=[]),"proof","exec"),ns)',
    'check=ns["check_model_proof"]; blob=ns["blob_sha"]',
    'with tempfile.TemporaryDirectory() as temp:',
    '    root=Path(temp); game=root/"roblox-games"/"mare-essentia"; ns.update(REPO=str(root),GAME=str(game))',
    '    (root/"company-learning").mkdir(); (root/"company-learning"/"platform-release-roadmap.json").write_text(json.dumps({"livingMotionVisualQualityContract":{"assetAdaptation":{"contentSafety":{"blockedAssets":[]}}}}))',
    '    parent=game/"assets"/"town"/"parent.glb"; parent.parent.mkdir(parents=True); parent.write_bytes(b"approved original")',
    '    parent_hash=hashlib.sha256(parent.read_bytes()).hexdigest(); parent_rel=str(parent.relative_to(root))',
    '    (game/"assets-registered.json").write_text(json.dumps({"assets":{"Town/parent":{"source":parent_rel,"license":"CC0-1.0","assetType":"Model","assetId":"123","usePermissionGranted":True,"sourceSha256":parent_hash}}}))',
    '    data=struct.pack("<4sII",b"glTF",2,20)+b"00000000"; digest=hashlib.sha256(data).hexdigest()',
    '    proof={"author":"artist","source":"https://example.org/original","license":"CC0-1.0","derived":True,"modification":"adapted","sourceSha256":digest,"bytes":len(data),"reviewedSha256":digest,"visualQualityApproved":True,"historicalFitVerified":True,"originalFiles":[{"repositoryPath":parent_rel,"originalUrl":"https://example.org/original","sha256":parent_hash,"gitBlobSha1":blob(parent.read_bytes())}]}',
    '    raw=json.dumps(proof).encode(); name="wafrica_bld_market_stalls.glb"',
    '    trusted=game/"assets"/"inbox-hold"/"Town"/(name+".license.json"); trusted.parent.mkdir(parents=True)',
    '    assert check("Town",name,data,None)[1]=="MODEL_PROOF_REQUIRED"',
    '    assert check("Town",name,data,raw)[1]=="MODEL_TRUSTED_REVIEW_REQUIRED"',
    '    trusted.write_bytes(raw); assert check("Town",name,data,raw)==(proof,None)',
    '    assert check("Town",name,data+b"x",raw)[1]=="MODEL_PROOF_HASH_OR_SIZE"',
    '    stale={**proof,"visualQualityApproved":False}',
    '    assert check("Town",name,data,json.dumps(stale).encode())==(proof,None)',
    '    trusted.write_bytes(json.dumps(stale).encode()); assert check("Town",name,data,raw)[1]=="MODEL_TRUSTED_REVIEW_REQUIRED"',
    '    trusted.write_bytes(raw); assert check("Town",name,data,json.dumps({**proof,"modification":"different"}).encode())[1]=="MODEL_TRUSTED_REVIEW_REQUIRED"',
    '    parent.write_bytes(b"changed"); assert check("Town",name,data,raw)[1]=="MODEL_PARENT_HASH"',
    '    owner={**proof,"license":"PROJECT_ORIGINAL_ART","source":"owner-directed-original-resident-appearance","ownerDirective":"2026-11-30","projectOriginal":True,"r15FitQa":"PASS","registrationStatus":"APPROVED_SOURCE_VISUAL_FIT"}',
    '    assert check("Town",name,data,json.dumps(owner).encode())[1]=="MODEL_ORIGINAL_EXCEPTION_REQUIRED"',
    '    assert check("People","outfit_japan_vest_male.glb",data,json.dumps(owner).encode())[1] is None',
    '    assert check("People","outfit_japan_vest_male.glb",data,json.dumps({**owner,"r15FitQa":"FAIL"}).encode())[1]=="MODEL_RESIDENT_REVIEW_REQUIRED"',
    'print("MARE_DROPBOX_MODEL_PROOF_FIXTURES=9")',
  ].join('\n');
  assert.match(execFileSync('python3',['-c',script],{encoding:'utf8',timeout:10000}),/MARE_DROPBOX_MODEL_PROOF_FIXTURES=9/);
  assert.ok(code.includes('handle.write(raw_proof)'));
  assert.ok(code.includes('fn[:-4] + ".license.json"'));
  assert.ok(code.includes('pending_model_proof'));
});

test('Mare Dropbox dry-run holds duplicate bytes and normalized destination conflicts before registration',()=>{
  const script=[
    'import ast,datetime,hashlib,json,os,re,sys,tempfile',
    'from pathlib import Path',
    'tree=ast.parse(open("tools/devloop/dropbox_inbox.py",encoding="utf-8").read())',
    'names=("main","blob_sha")',
    'ns={"datetime":datetime,"hashlib":hashlib,"json":json,"os":os,"re":re,"sys":sys}',
    'exec(compile(ast.Module(body=[n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name in names],type_ignores=[]),"inbox","exec"),ns)',
    'with tempfile.TemporaryDirectory() as temp:',
    '    root=Path(temp); prefix="/Vibe2Transfer/inbox"; approved=root/"approved.json"; approved.write_text("{}"); state=root/"state.json"',
    '    data={"aa.png":b"duplicate","bb.png":b"duplicate","cc.png":b"first","cc.jpg":b"second","dd.png":b"unique"}',
    '    state.write_text(json.dumps({"files":{prefix+"/Goods/aa.png":{"content_hash":"aa.png","status":"pending_batch_conflict"}}}))',
    '    original=state.read_bytes(); logs=[]',
    '    class Input:',
    '        def __init__(self,folder): pass',
    '        def list(self): return [{"path_display":prefix+"/Goods/"+name,"content_hash":name} for name in data]',
    '        def download(self,path,limit): return data[path.split("/")[-1]]',
    '        def move(self,*args): raise AssertionError("dry-run must not move")',
    '    ns.update(Local=Input,STATE=str(state),APPROVED=str(approved),ROOT_FOLDER=prefix,IMAGE_KINDS={"Goods"},MODEL_KINDS=set(),NAME=re.compile(r"^[a-z0-9]+\\.(png|jpg)$"),MAX_IMAGE=1024,repo_hashes=lambda:{},check_image=lambda kind,fn,raw,tmp:((fn.split(".")[0]+".jpg",raw),None),MODEL_NOTES={},log=lambda *args:logs.append(" ".join(map(str,args))))',
    '    sys.argv=["dropbox_inbox.py","--dry-run","--local",temp]; ns["main"]()',
    '    assert state.read_bytes()==original and approved.read_text()=="{}"',
    '    assert sum("BATCH_DUPLICATE_CONTENT" in line for line in logs)==2,logs',
    '    assert sum("BATCH_DESTINATION_CONFLICT" in line for line in logs)==2,logs',
    '    assert "DROPBOX_INBOX accepted=1 rejected=0 pending_batch_conflict=4" in logs,logs',
    'print("MARE_DROPBOX_BATCH_PREFLIGHT_PASS")'
  ].join('\n');
  assert.match(execFileSync('python3',['-c',script],{encoding:'utf8',timeout:10000}),/MARE_DROPBOX_BATCH_PREFLIGHT_PASS/);
});

test('Mare GLB preflight rejects malformed containers even without optional mesh inspector',()=>{
 const script=[
  'import ast,json,struct,sys,types',
  'tree=ast.parse(open("tools/devloop/dropbox_inbox.py",encoding="utf-8").read())',
  'ns={"json":json,"MAX_MODEL":20*1024*1024,"MODEL_NOTES":{}}',
  'exec(compile(ast.Module(body=[n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name=="check_model"],type_ignores=[]),"model","exec"),ns)',
  'sys.modules["glb_tool"]=types.SimpleNamespace(np=None)',
  'check=ns["check_model"]',
  'def chunk(kind,data): return struct.pack("<I4s",len(data),kind)+data',
  'def glb(body,version=2,size=None): return struct.pack("<4sII",b"glTF",version,12+len(body) if size is None else size)+body',
  'data=b\'{"asset":{"version":"2.0"}}\'; data+=b" "*((-len(data))%4)',
  'body=chunk(b"JSON",data); good=glb(body)',
  'assert check("asset.glb",good)[0]==("asset.glb",good)',
  'assert check("asset.glb",glb(body,version=1))[1]=="GLB_HEADER_LENGTH_OR_VERSION_INVALID"',
  'assert check("asset.glb",glb(body,size=1))[1]=="GLB_HEADER_LENGTH_OR_VERSION_INVALID"',
  'assert check("asset.glb",glb(body[:-1]))[1]=="GLB_CHUNK_LENGTH_INVALID"',
  'assert check("asset.glb",glb(chunk(b"JSON",b"xxxx")))[1]=="GLB_JSON_INVALID"',
  'assert check("asset.glb",glb(chunk(b"JSON",b"{}  ")))[1]=="GLB_ASSET_VERSION_INVALID"',
  'assert check("asset.glb",glb(body+body))[1]=="GLB_DUPLICATE_CORE_CHUNK"',
  'assert check("asset.glb",glb(chunk(b"BIN\\x00",b"1234")))[1]=="GLB_JSON_CHUNK_REQUIRED"',
  'binary=chunk(b"BIN\\x00",b"1234")',
  'with_bin=glb(body+binary); assert check("asset.glb",with_bin)[0]==("asset.glb",with_bin)',
  'assert check("asset.glb",glb(body+binary+binary))[1]=="GLB_DUPLICATE_CORE_CHUNK"',
  'print("MARE_GLB_CONTAINER_FIXTURES=10")'
 ].join('\n');
 assert.match(execFileSync('python3',['-c',script],{encoding:'utf8',timeout:10000}),/MARE_GLB_CONTAINER_FIXTURES=10/);
});


test('Mare pending Dropbox source audit preserves bytes and never grants approval',()=>{
  const fixture=String.raw`
import tempfile,json,subprocess,sys,hashlib,struct
from pathlib import Path
scanner=Path('roblox-games/mare-essentia/tools/devloop/asset_check.py').resolve()
with tempfile.TemporaryDirectory() as temp:
    root=Path(temp); (root/'src').mkdir()
    people=root/'assets/people'; people.mkdir(parents=True)
    (root/'assets-registered.json').write_text(json.dumps({'assets':{'People/existing':{'assetType':'Model'}}}))
    (root/'default.project.json').write_text(json.dumps({'tree':{'ReplicatedStorage':{'MareAssets':{'People':{}}}}}))
    for name, pbr, mismatch, broken in [('acc_ready',True,False,False),('hair_missing',False,False,False),('outfit_hash',True,True,False),('acc_broken',True,False,True)]:
        material={'pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicRoughnessTexture':{'index':0}},'normalTexture':{'index':0}} if pbr else {}
        material['name']='hair_trim_fixture' if not pbr else 'ready_fiber'
        doc={'meshes':[{'name':'fixture_mesh','primitives':[{'material':0,'attributes':{'TEXCOORD_0':0}}]}],'materials':[material],'textures':[{}]}
        chunk=json.dumps(doc).encode(); chunk+=b' '*((-len(chunk))%4)
        raw=struct.pack('<4sIIII',b'glTF',2,32+len(chunk),len(chunk),0x4e4f534a)+chunk+struct.pack('<II',4,0x004e4942)+b'abcd'
        if broken: raw=b'bad'
        (people/(name+'.glb')).write_bytes(raw)
        digest=hashlib.sha256(raw).hexdigest()
        (people/(name+'.glb.license.json')).write_text(json.dumps({'license':'PROJECT_ORIGINAL_ART','author':'hans1177 (owner)','source':'dropbox:/Vibe2Transfer/inbox/People/'+name+'.glb','sha256':'a'*64 if mismatch else digest}))
    for name, valid in [('acc_ready', True), ('hair_missing', False)]:
        model=people/(name+'.glb'); raw=model.read_bytes(); meta=people/(name+'.glb.license.json')
        proof=json.loads(meta.read_text()); proof['dropboxOriginalProof']={'license':'PROJECT_ORIGINAL_ART','source':'owner-directed-original-resident-appearance','projectOriginal':True,'sourceSha256':hashlib.sha256(raw).hexdigest() if valid else 'b'*64,'sourceGitBlobSha1':hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest(),'bytes':len(raw)}
        meta.write_text(json.dumps(proof))
    for name, valid in [('acc_direct_valid',True),('acc_direct_wrong_blob',False),('hair_direct_wrong_hash',False)]:
        raw=(people/'acc_ready.glb').read_bytes(); digest=hashlib.sha256(raw).hexdigest()
        (people/(name+'.glb')).write_bytes(raw)
        original={'license':'PROJECT_ORIGINAL_ART','source':'owner-directed-original-resident-appearance','projectOriginal':True,'sourceSha256':digest if name!='hair_direct_wrong_hash' else 'a'*64,'sourceGitBlobSha1':hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest() if valid else 'b'*40,'bytes':len(raw)}
        (people/(name+'.glb.license.json')).write_text(json.dumps(original))
    town=root/'assets/town'; town.mkdir()
    project_file=root/'default.project.json'; project=json.loads(project_file.read_text())
    project['tree']['ReplicatedStorage']['MareAssets']['Town']={}
    project_file.write_text(json.dumps(project))
    parent=town/'parent.glb'; parent.write_bytes(b'parent source fixture')
    regfile=root/'assets-registered.json'; registry=json.loads(regfile.read_text())
    registry['assets']['Town/parent']={'assetType':'Model','assetId':'123','license':'CC0-1.0','usePermissionGranted':True}
    regfile.write_text(json.dumps(registry))
    for name, valid in [('house_valid',True),('house_wrong_parent',False)]:
        raw=(people/'acc_ready.glb').read_bytes(); digest=hashlib.sha256(raw).hexdigest()
        (town/(name+'.glb')).write_bytes(raw)
        parent_bytes=parent.read_bytes()
        original={'license':'CC0-1.0','derived':True,'commercialUseAllowed':True,'sha256':digest,'sourceSha256':digest,'sourceGitBlobSha1':hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest(),'bytes':len(raw),'originalFiles':[{'repositoryPath':'roblox-games/mare-essentia/assets/town/parent.glb','license':'CC0-1.0','registeredAssetId':'123','sha256':hashlib.sha256(parent_bytes).hexdigest() if valid else 'a'*64,'gitBlobSha1':hashlib.sha1(b'blob '+str(len(parent_bytes)).encode()+b'\0'+parent_bytes).hexdigest()}]}
        (town/(name+'.glb.license.json')).write_text(json.dumps({'license':'PROJECT_ORIGINAL_ART','author':'hans1177 (owner)','source':'dropbox:/Vibe2Transfer/inbox/Town/'+name+'.glb','sha256':digest,'dropboxOriginalProof':original}))
    for old, name in [('house_valid','restored_valid'),('house_wrong_parent','restored_wrong_parent')]:
        raw=(town/(old+'.glb')).read_bytes()
        (town/(name+'.glb')).write_bytes(raw)
        proof=json.loads((town/(old+'.glb.license.json')).read_text())['dropboxOriginalProof']
        proof.update(productionVerified=False,registration='PENDING_VISUAL_REVIEW_AND_EXISTING_REGISTRATION',dropboxIntakeSource='dropbox:/Vibe2Transfer/inbox/Town/'+name+'.glb')
        (town/(name+'.glb.license.json')).write_text(json.dumps(proof))
    town_before={p.name:p.read_bytes() for p in town.iterdir()}
    before={p.name:p.read_bytes() for p in people.iterdir()}
    out=subprocess.check_output([sys.executable,str(scanner),str(root)],text=True)
    result=json.loads(next(x.split('=',1)[1] for x in out.splitlines() if x.startswith('MARE_PENDING_DROPBOX_SOURCE_EVIDENCE=')))
    rows={r['key']:r for r in result['assets']}
    assert rows['People/acc_ready']['state']=='SOURCE_REVIEW_REQUIRED'
    assert rows['People/hair_missing']['state']=='PBR_DECLARATIONS_MISSING'
    assert rows['People/acc_ready']['pbrMissingPrimitives']==[]
    assert rows['People/hair_missing']['pbrMissingPrimitives']==[{'meshIndex':0,'primitiveIndex':0,'meshName':'fixture_mesh','materialIndex':0,'materialName':'hair_trim_fixture','missingChannels':['baseColorTexture','normalTexture','metallicRoughnessTexture']}]
    assert rows['People/outfit_hash']['state']=='SOURCE_HASH_MISMATCH'
    assert rows['People/acc_broken']['state']=='UNVERIFIED'
    assert rows['People/acc_ready']['originalProofState']=='HASH_VERIFIED'
    assert rows['People/hair_missing']['originalProofState']=='MISMATCH'
    assert rows['People/outfit_hash']['originalProofState']=='MISSING'
    assert rows['People/acc_direct_valid']['originalProofState']=='HASH_VERIFIED'
    assert rows['People/acc_direct_valid']['state']=='SOURCE_REVIEW_REQUIRED'
    assert rows['People/acc_direct_wrong_blob']['originalProofState']=='MISMATCH'
    assert rows['People/hair_direct_wrong_hash']['state']=='SOURCE_HASH_MISMATCH'
    assert rows['People/hair_direct_wrong_hash']['originalProofState']=='MISMATCH'
    assert rows['Town/house_valid']['originalProofState']=='HASH_VERIFIED'
    assert rows['Town/house_wrong_parent']['originalProofState']=='MISMATCH'
    assert rows['Town/restored_valid']['originalProofState']=='HASH_VERIFIED'
    assert rows['Town/restored_valid']['state']=='SOURCE_REVIEW_REQUIRED'
    assert rows['Town/restored_wrong_parent']['originalProofState']=='MISMATCH'
    assert town_before=={p.name:p.read_bytes() for p in town.iterdir()}
    assert all(not r['registrationApproved'] and not r['visualQualityApproved'] and not r['nativeFitVerified'] for r in rows.values())
    assert before=={p.name:p.read_bytes() for p in people.iterdir()}
print('MARE_PENDING_DROPBOX_FIXTURES=11')
`;
  assert.match(execFileSync('python3',['-c',fixture],{encoding:'utf8',timeout:15000}),/MARE_PENDING_DROPBOX_FIXTURES=11/);
});

test('Mare Dropbox retains resident proof after registrar refusal and retries the exact pair',()=>{
 const script=[
  'import ast,datetime,hashlib,json,os,re,sys,tempfile,types',
  'from pathlib import Path',
  'tree=ast.parse(open("tools/devloop/dropbox_inbox.py",encoding="utf-8").read())',
  'ns={"datetime":datetime,"hashlib":hashlib,"json":json,"os":os,"re":re,"sys":sys}',
  'exec(compile(ast.Module(body=[n for n in tree.body if isinstance(n,ast.FunctionDef) and n.name in ("main","blob_sha")],type_ignores=[]),"inbox","exec"),ns)',
  'with tempfile.TemporaryDirectory() as temp:',
  '    root=Path(temp); prefix="/Vibe2Transfer/inbox"; game=root/"game"; (game/"docs/assets").mkdir(parents=True)',
  '    approved=root/"approved.json"; approved.write_text("{}"); state=root/"state.json"',
  '    name="acc_test_hat.glb"; model=prefix+"/People/"+name; side=prefix+"/People/acc_test_hat.license.json"; data={model:b"model",side:b"{}"}; calls=[]; moves=[]',
  '    class Input:',
  '        def __init__(self,folder): pass',
  '        def list(self): return [{"path_display":p,"content_hash":hashlib.sha256(v).hexdigest()} for p,v in data.items()]',
  '        def download(self,path,limit): return data[path]',
  '        def move(self,src,dst): moves.append((src,dst)); return True',
  '    def register(args,**kwargs):',
  '        target=game/"assets/inbox/People"/name; meta=Path(str(target)+".license.json")',
  '        assert target.read_bytes()==data[model] and meta.read_bytes()==data[side]',
  '        calls.append(meta.read_bytes())',
  '        if len(calls)==1: return types.SimpleNamespace(returncode=1,stdout="",stderr="test refusal")',
  '        target.unlink(); meta.unlink(); return types.SimpleNamespace(returncode=0,stdout="",stderr="")',
  '    ns.update(Local=Input,STATE=str(state),APPROVED=str(approved),ROOT_FOLDER=prefix,GAME=str(game),REPO=str(root),IMAGE_KINDS=set(),MODEL_KINDS={"People"},NAME=re.compile(r"^[a-z0-9_]+[.]glb$"),MAX_MODEL=1024,MAX_PROOF=1024,repo_hashes=lambda:{},check_model=lambda fn,raw,kind:((fn,raw),None),check_model_proof=lambda *args:({},None),MODEL_NOTES={},log=lambda *args:None,subprocess=types.SimpleNamespace(run=register))',
  '    sys.argv=["dropbox_inbox.py","--local",temp]; ns["main"]()',
  '    assert json.loads(state.read_text())["files"][model]["status"]=="pending_model_proof" and calls==[b"{}"] and not moves',
  '    assert not (game/"assets/inbox/People"/name).exists()',
  '    ns["main"](); assert json.loads(state.read_text())["files"][model]["status"]=="accepted" and calls==[b"{}",b"{}"]',
  '    assert [p for p,_ in moves]==[model,side]',
  '    ns["main"](); assert len(calls)==2',
  'print("MARE_DROPBOX_REGISTRAR_RETRY_PASS")'
 ].join('\n');
 assert.match(execFileSync('python3',['-c',script],{encoding:'utf8',timeout:10000}),/MARE_DROPBOX_REGISTRAR_RETRY_PASS/);
});


test('Mare Dropbox image review uses exact local pixels and existing approval ledger',async()=>{
  const uploader=fs.readFileSync('tools/mare-essentia-upload-assets.mjs','utf8');
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  const start=uploader.indexOf("if (process.argv.includes('--dropbox-image-visual-review'))");
  const end=uploader.indexOf('// [강화 모델]',start);
  assert.ok(start>=0&&end>start);
  const AsyncFunction=Object.getPrototypeOf(async function(){}).constructor;
  const review=new AsyncFunction('process','contentSafety','ROOT','JSON_OUT','fs','path','crypto','Buffer',
    'execFileSync','requestVibe4LoopbackModel','blockedHashes','blockedPaths','console',uploader.slice(start,end));
  const ROOT='roblox-games/mare-essentia',assetRoot=ROOT+'/assets/';
  const manifest=assetRoot+'APPROVED_IMAGES.json',registryPath=ROOT+'/assets-registered.json';
  const digest=bytes=>createHash('sha256').update(bytes).digest('hex');
  const files=new Map(),ledger={},registry={};
  const add=(name,byte,kind='Portraits')=>{
    const key=(kind==='Icons'?'Menu':'Portraits')+'/'+name;
    const source=assetRoot+(kind==='Icons'?'icons':'portraits')+'/'+name+'.png';
    const remote='/Vibe2Transfer/inbox/'+kind+'/'+name+'.png';
    const bytes=Buffer.alloc(128,byte);
    Buffer.from([137,80,78,71,13,10,26,10]).copy(bytes);
    bytes.write('IHDR',12);bytes.writeUInt32BE(512,16);bytes.writeUInt32BE(672,20);bytes[24]=8;bytes[25]=6;
    const hash=digest(bytes);
    ledger[remote]={status:'accepted',kind,file:name+'.png',sha256:hash};
    files.set(source,bytes);
    files.set(source+'.license.json',JSON.stringify({license:'PROJECT_ORIGINAL_ART',author:'hans1177 (owner)',source:'dropbox:'+remote,sha256:hash}));
    return {key,source,bytes,hash};
  };
  const good=add('hero_good',1),held=add('hero_held',2),already=add('hero_registered',3);
  const blocked=add('hero_blocked',4),dupe=add('hero_duplicate',5);
  add('hero_duplicate_other',5);
  const altered=add('hero_wrong_proof',6);
  files.set(altered.source+'.license.json','{}');
  registry[already.key]={assetId:'1'};
  files.set(manifest,JSON.stringify({approved:{'Menu/existing':'a'.repeat(64)}}));
  files.set(assetRoot+'dropbox-imported.json',JSON.stringify({files:ledger}));
  files.set(registryPath,JSON.stringify({assets:registry}));
  files.set(ROOT+'/docs/VISUAL_REMAKE_BRIEF.md','');
  const writes=[],calls=[];
  const memoryFs={
    readFile:async(p)=>{if(!files.has(p))throw Error('missing');return files.get(p);},
    realpath:async(p)=>{if(!files.has(p))throw Error('missing');return path.resolve(p);},
    stat:async(p)=>({isFile:()=>Buffer.isBuffer(files.get(p)),size:files.get(p).length}),
    writeFile:async(p,v)=>{writes.push(p);files.set(p,v);}
  };
  const exit=Symbol('exit');
  const run=async(enabled=true,fail=false)=>assert.rejects(
    review({argv:['--dropbox-image-visual-review'],env:{VIBE2_LOCAL_AI_OWNER_APPROVED:enabled?'true':'false',VIBE2_VISION_MODEL:'vision-local'},exit:n=>{assert.equal(n,0);throw exit;}},
      {autonomousVibeReview:{enabled:true,blockCategories:['unsafe']}},ROOT,registryPath,memoryFs,path,{createHash},Buffer,
      ()=>'1'.repeat(40),async args=>{
        const key=args.prompt.includes(good.key)?good.key:held.key;
        calls.push(key);assert.equal(args.images[0],(key===good.key?good:held).bytes.toString('base64'));
        if(fail)throw Error('local unavailable');
        return JSON.stringify({key,subjectMatch:true,contentSafe:true,visualQuality:true,formatFit:true,uncertain:key===held.key});
      },new Set([blocked.hash]),new Set(),{log:()=>{}}),e=>e===exit);
  await run(false);assert.equal(calls.length,0);assert.equal(writes.length,0);
  await run(true,true);assert.equal(writes.length,0);
  calls.length=0;
  await run();
  assert.deepEqual(calls,[good.key,held.key]);
  assert.deepEqual(writes,[manifest]);
  const out=JSON.parse(files.get(manifest));
  assert.equal(out.approved[good.key],good.hash);
  assert.equal(out.approved['Menu/existing'],'a'.repeat(64));
  assert.equal(out.dropboxVisualReviews[good.key].registrationApproved,true);
  assert.equal(out.dropboxVisualReviews[good.key].nativeRuntimeVerified,false);
  assert.equal(out.dropboxVisualReviews[held.key].registrationApproved,false);
  for(const row of [held,already,blocked,dupe,altered])assert.equal(out.approved[row.key],undefined);
  calls.length=0;await run();assert.equal(calls.length,0);assert.equal(writes.length,1);
  assert.ok(workflow.includes('node tools/company-shared-context.mjs\n          node tools/mare-essentia-upload-assets.mjs --dropbox-image-visual-review'));
  assert.ok(workflow.includes('"$asset_root"/APPROVED_IMAGES.json roblox-games/mare-essentia/assets-registered.json'));
  assert.ok(uploader.includes('MARE_DROPBOX_IMAGE_APPROVAL_REVALIDATION_REQUIRED'));
  for(const reason of ['POLICY_DISABLED','LOCAL_RUNTIME_NOT_AUTHORIZED','VISION_MODEL_NOT_CONFIGURED','ECONNREFUSED','VISUAL_RESPONSE_INVALID','LOCAL_INFERENCE_FAILED']) assert.ok(uploader.slice(start,end).includes(reason),reason);
});


test('Mare Blender preparation and preview are bounded without blocking image approval',()=>{
  const workflow=fs.readFileSync('.github/workflows/owner-mare-essentia-assets.yml','utf8');
  const script=fs.readFileSync('tools/devloop/assets_wanted.py','utf8');
  const images=workflow.indexOf('- name: Review Dropbox images before Blender');
  const blender=workflow.indexOf('- name: Prepare free Blender source preview');
  const ledger=workflow.indexOf('- name: Refresh asset practice ledger after Roblox registration');
  const recovery=workflow.indexOf('id: card_recovery');
  const registration=workflow.indexOf('id: asset_registration');
  assert.ok(images>=0&&images<recovery&&recovery<registration&&registration<blender&&blender<ledger);
  const acquire=workflow.indexOf('- name: Acquire original CC0 sources before registration');
  const persist=workflow.indexOf('- name: Persist verified held originals independently of registration');
  assert.ok(acquire>=0&&acquire<persist&&persist<images);
  const acquisition=workflow.slice(acquire,persist);
  assert.ok(acquisition.includes('node tools/company-shared-context.mjs'));
  assert.ok(acquisition.includes('--source-only-report='));
  assert.ok(!acquisition.includes('--verify-goods'));
  const persistence=workflow.slice(persist,images);
  assert.ok(persistence.includes('steps.source_acquisition.outcome'));
  assert.ok(persistence.includes('MARE_HELD_ORIGINALS_PERSISTED_COUNT='));
  assert.ok(!persistence.includes('MARE_ASSET_LEDGER_OUTCOME'));
  assert.ok(!persistence.includes('MARE_ASSET_OUTCOME'));
  assert.ok(workflow.includes('--source-report=$RUNNER_TEMP/mare-source-acquisition.json'));
  assert.ok(script.indexOf('if source_only_report:')<script.indexOf('audit, failures, audit_3d = trade_goods_practice()'));
  assert.ok(script.includes('animal_audit = read_json(source_report) if source_report else animal_source_practice()'));
  const setup=workflow.slice(blender,ledger);
  assert.match(setup,/timeout-minutes: 10/);
  assert.ok(setup.includes('sudo timeout --kill-after=5s 45s apt-get'));
  assert.ok(setup.includes('sudo timeout --kill-after=10s 420s apt-get'));
  assert.ok(setup.includes('timeout --kill-after=5s 30s env -i'));
  assert.ok(setup.includes('MARE_BLENDER_GLTF_PREFLIGHT=PASS'));
  assert.ok(workflow.includes("MARE_BLENDER_PREFLIGHT_OK: ${{ steps.blender_preview.outcome == 'success' }}"));
  assert.ok(workflow.includes('MARE_IMAGE_REVIEW_OUTCOME: ${{ steps.dropbox_image_review.outcome }}'));
  assert.ok(workflow.includes('"$asset_root"/APPROVED_IMAGES.json && "$MARE_IMAGE_REVIEW_OUTCOME" != "success"'));
  assert.ok(script.includes('report["sourcePreviewState"] = "BLENDER_PREFLIGHT_RETRY_REQUIRED"'));
  assert.ok(script.includes('render_deadline = time.monotonic() + 720'));
  assert.equal(script.split('timeout=min(600, max(1, int(render_deadline - time.monotonic())))').length-1,2);
  assert.ok(script.includes('MARE_ANIMAL_PREVIEW_BUDGET_DEFERRED'));
  assert.ok(script.includes('SOURCE_PREVIEW_TIMEOUT'));
});
