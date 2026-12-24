// 파일명: qa/vibe2-gemini-free-rotation.test.mjs
import test from 'node:test';
import fs from 'node:fs';
import assert from 'node:assert/strict';
import {GEMINI_FREE_MODELS,VERIFIED_FREE_FALLBACK_MODELS,verifiedFreeGeminiModels,requestGeminiFreePair,retryDelayMs,selectVibe59FreeExperts} from '../tools/vibe2-gemini-free-rotation.mjs';
import {requestLocalModel,generateCandidateWithRecovery,buildPrompt} from '../tools/vibe2-source-worker.mjs';
import os from 'node:os';
import path from 'node:path';
import {requestPracticeModel} from '../tools/vibe2-learning-practice-worker.mjs';

function fixtureResponse(text){return{ok:true,json:async()=>({candidates:[{content:{parts:[{text}]}}]})};}
async function withExternalFixture(fn){
  const keys=['GEMINI_API_KEY','VIBE2_GAME_SOURCE_PROVIDER','VIBE2_GEMINI_MODEL','VIBE2_GEMINI_BACKUP_MODEL','GROQ_API_KEY','OPENROUTER_API_KEY','VIBE2_EXTERNAL_FREE_ROTATION','VIBE2_GROQ_FREE_PLAN_VERIFIED'];
  const original=Object.fromEntries(keys.map(k=>[k,process.env[k]])),priorFetch=globalThis.fetch;
  try{
    process.env.GEMINI_API_KEY='test-key-not-real';
    process.env.VIBE2_GAME_SOURCE_PROVIDER='GEMINI_API';
    process.env.VIBE2_GEMINI_MODEL='gemini-3.8-flash';
    process.env.VIBE2_GEMINI_BACKUP_MODEL='gemini-3.5-flash-lite';
    for(const key of ['GROQ_API_KEY','OPENROUTER_API_KEY','VIBE2_EXTERNAL_FREE_ROTATION','VIBE2_GROQ_FREE_PLAN_VERIFIED'])delete process.env[key];
    await fn();
  }finally{
    globalThis.fetch=priorFetch;
    for(const [key,value] of Object.entries(original)){
      if(value===undefined)delete process.env[key];else process.env[key]=value;
    }
  }
}

test('free AI roles choose Lite for quick triage and Flash for code and review',async()=>{
  await withExternalFixture(async()=>{
    for(const [role,wanted] of [['TRIAGE',GEMINI_FREE_MODELS[1]],['CODE_REPAIR',GEMINI_FREE_MODELS[0]],['VERIFY',GEMINI_FREE_MODELS[0]]]){
      const {requestGeminiFreePair:isolated}=await import('../tools/vibe2-gemini-free-rotation.mjs?role='+role);
      const calls=[];
      const result=await isolated({apiKey:'test-key-not-real',preferredRole:role,
        contents:[{role:'user',parts:[{text:'task'}]}],
        fetchImpl:async url=>{calls.push(String(url));return fixtureResponse('{"ok":true}');}});
      assert.equal(result.model,wanted);
      assert.equal(calls.length,1);
      assert.ok(calls[0].includes(wanted));
    }
    await assert.rejects(requestGeminiFreePair({apiKey:'test-key-not-real',preferredRole:'PAID',contents:[],
      fetchImpl:async()=>{throw Error('unexpected network');}}),/VIBE2_FREE_AI_ROLE_INVALID/);
  });
});

test('free route pins exactly two published Gemini model IDs and rejects unapproved paid routes',async()=>{
  assert.deepEqual([...GEMINI_FREE_MODELS],['gemini-3.8-flash','gemini-3.5-flash-lite']);
  assert.deepEqual(verifiedFreeGeminiModels({}),[...GEMINI_FREE_MODELS]);
  assert.throws(()=>verifiedFreeGeminiModels({VIBE2_GEMINI_MODEL:'gemini-4-argon'}),/GEMINI_FREE_MODEL_PAIR_INVALID/);
});

test('actual Vibe2 game source function invokes only approved external AI and preserves JSON code output',async()=>{
  await withExternalFixture(async()=>{
    const calls=[];
    globalThis.fetch=async(url,options)=>{
      calls.push({url:String(url),options});
      return fixtureResponse('{"edits":[]}');
    };
    const text=await requestLocalModel('SOURCE_FIXTURE_PROMPT',{maxPredict:2048,temperature:.1});
    assert.equal(text,'{"edits":[]}');
    assert.equal(calls.length,1);
    assert.match(calls[0].url,/^https:\/\/generativelanguage\.googleapis\.com\//);
    assert.ok(GEMINI_FREE_MODELS.some(model=>calls[0].url.includes(model)));
    assert.ok(calls[0].url.includes(GEMINI_FREE_MODELS[0]),'game code edits prioritize the verified free Flash slot');
    assert.equal(JSON.parse(calls[0].options.body).contents[0].parts[0].text,'SOURCE_FIXTURE_PROMPT');
    process.env.VIBE2_GAME_SOURCE_PROVIDER='OLLAMA';
    await assert.rejects(requestLocalModel('x'),/LOCAL_AI_PERMANENTLY_FORBIDDEN/);
    assert.equal(calls.length,1);
  });
});

test('missing production API key is infrastructure failure and never makes a remote or local call',async()=>{
  await withExternalFixture(async()=>{
    delete process.env.GEMINI_API_KEY;
    let calls=0;
    globalThis.fetch=async()=>{calls++;throw new Error('unexpected fetch');};
    await assert.rejects(requestLocalModel('code'),error=>{
      assert.equal(error?.vibe2InfrastructureFailure,true);
      assert.match(error.message,/GEMINI_API_KEY_MISSING_NO_LOCAL_FALLBACK/);
      return true;
    });
    assert.equal(calls,0);
  });
});

test('existing learning practice function shares external free pair and requests structured JSON',async()=>{
  await withExternalFixture(async()=>{
    let count=0;
    globalThis.fetch=async(url,options)=>{
      count++;
      assert.ok(GEMINI_FREE_MODELS.some(model=>String(url).includes(model)));
      assert.equal(JSON.parse(options.body).generationConfig.responseMimeType,'application/json');
      return fixtureResponse('{"strategy":"keep the original owner"}');
    };
    assert.match(await requestPracticeModel('PRACTICE_FIXTURE_PROMPT'),/original owner/);
    assert.equal(count,1);
  });
});

test('billing/auth 403 never falls through to another model',async()=>{
  await withExternalFixture(async()=>{
    let count=0;
    const fetchImpl=async()=>{count++;return{ok:false,status:403};};
    await assert.rejects(requestGeminiFreePair({apiKey:'test-key-not-real',contents:[],fetchImpl}),/GEMINI_AUTH_OR_BILLING_BLOCKED_NO_LOCAL_FALLBACK:403/);
    assert.equal(count,1);
  });
});

test('free quota cooldown honors provider retry metadata and stops daily quota retry storms',()=>{
  assert.equal(retryDelayMs({headers:{get:()=> '10'}},429),10000);
  assert.equal(retryDelayMs({},429,{error:{details:[{'@type':'type.googleapis.com/google.rpc.RetryInfo',retryDelay:'75s'}]}}),75000);
  assert.equal(retryDelayMs({},429,{error:{message:'GenerateRequestsPerDayPerProjectPerModel-FreeTier reached'}}),86400000);
});

test('an empty external source response rotates to the other free model',async()=>{
  await withExternalFixture(async()=>{
    // Use an isolated module instance so its 15s cooldown never affects later quota tests.
    const {requestGeminiFreePair:isolatedRequest}=await import('../tools/vibe2-gemini-free-rotation.mjs?test=empty-output-rotation');
    const urls=[];
    const result=await isolatedRequest({apiKey:'test-key-not-real',contents:[],fetchImpl:async url=>{
      urls.push(String(url));
      return fixtureResponse(urls.length===1?'':'{"edits":[]}');
    }});
    assert.equal(result.text,'{"edits":[]}');
    assert.equal(urls.length,2);
    assert.notEqual(urls[0],urls[1]);
  });
});

test('quota 429 rotates to the other model, honors Retry-After, and does not retry a blocked slot',async()=>{
  await withExternalFixture(async()=>{
    const urls=[];
    const fetchImpl=async(url)=>{
      urls.push(String(url));
      if(urls.length===1)return{ok:false,status:429,headers:{get:()=> '10'}};
      return fixtureResponse('{"source":"candidate"}');
    };
    const first=await requestGeminiFreePair({apiKey:'test-key-not-real',contents:[{role:'user',parts:[{text:'source'}]}],fetchImpl});
    assert.equal(first.text,'{"source":"candidate"}');
    assert.equal(first.provider,'GEMINI');
    assert.ok(GEMINI_FREE_MODELS.includes(first.model));
    assert.equal(urls.length,2);
    assert.notEqual(urls[0],urls[1]);
    assert.ok(urls.every(value=>GEMINI_FREE_MODELS.some(model=>value.includes(model))));
    const nextUrls=[];
    const next=await requestGeminiFreePair({apiKey:'test-key-not-real',contents:[],fetchImpl:async url=>{
      nextUrls.push(String(url));return fixtureResponse('{"next":true}');
    }});
    assert.equal(next.text,'{"next":true}');
    assert.equal(nextUrls.length,1,'cooldown skips 429 model rather than repeatedly consuming requests');
    assert.equal(nextUrls[0],urls[1]);
  });
});

test('release paths never install local models and source capacity remains optional',()=>{
  const read=file=>fs.readFileSync(new URL('../'+file,import.meta.url),'utf8');
  const workflowPaths=[
    '.github/workflows/vibe2-candidate-release.yml',
    '.github/workflows/company-development-roblox-runtime.yml',
    '.github/workflows/post-modification-revote.yml'
  ];
  for(const file of workflowPaths){
    const workflow=read(file);
    assert.doesNotMatch(workflow,/uses:\s*\.\/\.github\/actions\/prepare-ollama/,'no active local model action: '+file);
    assert.doesNotMatch(workflow,/ollama pull|ollama serve|ollama\.com\/install\.sh/,'no local model installation: '+file);
  }
  const core=read('.github/workflows/vibe2-continuous-core.yml');
  assert.match(core,/id: worker_ollama\s+if:.*VIBE2_V4_OFFLINE_ONLY != 'true'.*visibility == 'public'\s+continue-on-error: true/);
  const scripts=[
    'tools/vibe2-source-worker.mjs',
    'tools/vibe2-learning-practice-worker.mjs',
    'tools/company-development-roblox-build-preflight.mjs',
    'tools/autonomous-development-worker.mjs',
    'tools/autonomous-department-cycle.mjs',
    'tools/company-post-modification-review.mjs'
  ];
  for(const file of scripts){
    const source=read(file);
    assert.doesNotMatch(source,/127\.0\.0\.1:11434|\/api\/generate|\/api\/chat|callOllama\(/,'no local HTTP calls: '+file);
  }
  assert.match(read('tools/company-development-roblox-build-preflight.mjs'),/requestGeminiFreePair\(/);
  assert.match(read('.github/workflows/company-development-roblox-runtime.yml'),/ROBLOX_PACKAGE_PREFLIGHT_FUSION=ENABLED/);
  assert.match(read('.github/workflows/vibe2-candidate-release.yml'),/company-development-roblox-build-preflight\.mjs/);
  assert.match(read('.github/workflows/vibe2-continuous-core.yml'),/VIBE2_WORKER_PROVIDER=GEMINI_API/);
});

// [외부 무료 공급자] 추가 요금 없이 두 Gemini 슬롯이 제한되면 무료 OpenRouter만 대체한다.
test('Gemini 429 failover reaches only a pinned OpenRouter free model',async()=>{
  await withExternalFixture(async()=>{
    process.env.OPENROUTER_API_KEY='openrouter-test-secret';
    process.env.VIBE2_EXTERNAL_FREE_ROTATION='YES';
    const {requestGeminiFreePair:isolated}=await import('../tools/vibe2-gemini-free-rotation.mjs?test=openrouter-free-'+Date.now());
    const calls=[];
    const response=await isolated({apiKey:'gemini-test-secret',
      contents:[{role:'user',parts:[{text:'JSON source task'}]}],
      fetchImpl:async(url,options)=>{
        calls.push({url:String(url),options});
        if(String(url).includes('googleapis.com'))return{ok:false,status:429,headers:{get:()=> '90'}};
        return{ok:true,json:async()=>({choices:[{message:{content:'{"edits":[]}'}}],usage:{cost:0}})};
      }
    });
    assert.equal(response.text,'{"edits":[]}');
    assert.equal(response.provider,'OPENROUTER');
    assert.equal(response.model,VERIFIED_FREE_FALLBACK_MODELS.OPENROUTER);
    assert.equal(calls.length,3);
    const last=calls.at(-1),body=JSON.parse(last.options.body);
    assert.equal(last.url,'https://openrouter.ai/api/v1/chat/completions');
    assert.equal(body.model,VERIFIED_FREE_FALLBACK_MODELS.OPENROUTER);
    assert.ok(body.model.endsWith(':free'));
    assert.equal(body.model,'google/gemma-4-31b-it:free','pin only a currently published, explicitly free model; never a paid base slug');
    assert.equal(body.messages[0].content,'JSON source task');
    assert.equal(last.options.headers.authorization,'Bearer openrouter-test-secret');
    assert.ok(!last.options.body.includes('gemini-test-secret'));
    assert.ok(!last.options.body.includes('openrouter-test-secret'));
  });
});

test('Groq is never called with only an API key when the free plan is not verified',async()=>{
  await withExternalFixture(async()=>{
    process.env.GROQ_API_KEY='groq-test-secret';
    process.env.VIBE2_EXTERNAL_FREE_ROTATION='YES';
    process.env.VIBE2_GROQ_FREE_PLAN_VERIFIED='NO';
    const {requestGeminiFreePair:isolated}=await import('../tools/vibe2-gemini-free-rotation.mjs?test=groq-unverified-'+Date.now());
    const calls=[];
    await assert.rejects(isolated({apiKey:'test',
      contents:[{role:'user',parts:[{text:'free code task'}]}],
      fetchImpl:async(url,options)=>{
        calls.push({url:String(url),options});
        if(String(url).includes('googleapis.com'))return{ok:false,status:429,headers:{get:()=> '30'}};
        return{ok:true,json:async()=>({choices:[{message:{content:'{"ok":true}'}}]})};
      }
    }));
    assert.ok(!calls.some(c=>c.url.includes('groq.com')),'무료 요금제 미확인 Groq 호출 금지');
  });
});

test('verified Groq free plan uses the pinned free-plan model and on-demand tier only',async()=>{
  await withExternalFixture(async()=>{
    process.env.GROQ_API_KEY='groq-test-secret';
    process.env.VIBE2_EXTERNAL_FREE_ROTATION='YES';
    process.env.VIBE2_GROQ_FREE_PLAN_VERIFIED='YES';
    const {requestGeminiFreePair:isolated}=await import('../tools/vibe2-gemini-free-rotation.mjs?test=groq-verified-'+Date.now());
    const calls=[];
    const result=await isolated({apiKey:'test',contents:[{role:'user',parts:[{text:'code'}]}],
      fetchImpl:async(url,options)=>{
        calls.push({url:String(url),options});
        if(String(url).includes('googleapis.com'))return{ok:false,status:429,headers:{get:()=> '60'}};
        return{ok:true,json:async()=>({choices:[{message:{content:'{"ok":true}'}}]})};
      }
    });
    assert.equal(result.text,'{"ok":true}');
    assert.equal(result.provider,'GROQ');
    assert.equal(result.model,VERIFIED_FREE_FALLBACK_MODELS.GROQ);
    assert.equal(calls.length,3);
    const groq=calls.at(-1);
    assert.equal(groq.url,'https://api.groq.com/openai/v1/chat/completions');
    const body=JSON.parse(groq.options.body);
    assert.equal(body.service_tier,'on_demand');
    assert.equal(body.model,VERIFIED_FREE_FALLBACK_MODELS.GROQ);
    assert.ok(!JSON.stringify(body).includes('groq-test-secret'));
  });
});

test('paid billing rejection fails closed without calling a second provider',async()=>{
  await withExternalFixture(async()=>{
    process.env.GROQ_API_KEY='groq-test-secret';
    process.env.OPENROUTER_API_KEY='openrouter-test-secret';
    process.env.VIBE2_EXTERNAL_FREE_ROTATION='YES';
    process.env.VIBE2_GROQ_FREE_PLAN_VERIFIED='YES';
    const {requestGeminiFreePair:isolated}=await import('../tools/vibe2-gemini-free-rotation.mjs?test=billing-block-'+Date.now());
    const urls=[];
    await assert.rejects(isolated({apiKey:'test',contents:[{role:'user',parts:[{text:'x'}]}],fetchImpl:async url=>{
      urls.push(String(url));
      if(String(url).includes('googleapis.com'))return{ok:false,status:429,headers:{get:()=> '45'}};
      return{ok:false,status:402};
    }}),/GROQ_AUTH_OR_BILLING_BLOCKED_NO_PAID_FALLBACK:402/);
    assert.equal(urls.length,3,'no OpenRouter call after a billing block');
  });
});

test('canonical Web/Roblox steps receive secrets without exposing values or altering the model ownership',()=>{
  const read=p=>fs.readFileSync(new URL('../'+p,import.meta.url),'utf8');
  for(const file of [
    '.github/workflows/vibe2-continuous-core.yml',
    '.github/workflows/company-development-roblox-runtime.yml',
    '.github/workflows/vibe2-candidate-release.yml'
  ]){
    const workflow=read(file);
    assert.ok(workflow.includes('GROQ_API_KEY: ${{ secrets.GROQ_API_KEY }}'),'required key is present only at the model call step');
    assert.ok(workflow.includes('OPENROUTER_API_KEY: ${{ secrets.OPENROUTER_API_KEY }}'),'required key is present only at the model call step');
    assert.ok(workflow.includes("VIBE2_GROQ_FREE_PLAN_VERIFIED: ${{ vars.VIBE2_GROQ_FREE_PLAN_VERIFIED || 'NO' }}"),'free plan must be explicitly confirmed; missing approval defaults to NO');
    assert.ok(!workflow.includes("VIBE2_GROQ_FREE_PLAN_VERIFIED || 'YES'"),'no call path may infer free billing approval');
    assert.match(workflow,/VIBE2_EXTERNAL_FREE_ROTATION: 'YES'/);
  }
  assert.match(read('.github/workflows/vibe2-continuous-core.yml'),/VIBE2_GAME_SOURCE_PROVIDER: GEMINI_API/);
});


// Regression: a provider validation error does not disable an independently verified free route.
test('non-policy Groq request error continues to the pinned free OpenRouter route',async()=>{
  await withExternalFixture(async()=>{
    process.env.GROQ_API_KEY='unit-groq';
    process.env.OPENROUTER_API_KEY='unit-openrouter';
    process.env.VIBE2_EXTERNAL_FREE_ROTATION='YES';
    process.env.VIBE2_GROQ_FREE_PLAN_VERIFIED='YES';
    const {requestGeminiFreePair:request}=await import('../tools/vibe2-gemini-free-rotation.mjs?regression=route-'+Date.now());
    const calls=[];
    const result=await request({
      apiKey:'unit-gemini',
      contents:[{role:'user',parts:[{text:'source repair'}]}],
      fetchImpl:async(url,options)=>{
        const endpoint=String(url);
        calls.push({endpoint,body:JSON.parse(options.body)});
        if(endpoint.includes('googleapis.com'))return {ok:false,status:429,headers:{get:()=> '120'}};
        if(endpoint.includes('api.groq.com'))return {ok:false,status:400,json:async()=>({error:{type:'invalid_request_error',message:'unsupported argument'}})};
        return {ok:true,json:async()=>({choices:[{message:{content:'{"edits":[]}'}}],usage:{cost:0}})};
      }
    });
    assert.equal(result.text,'{"edits":[]}');
    assert.equal(calls.length,4);
    assert.equal(calls[2].body.service_tier,'on_demand');
    assert.equal(calls[2].body.max_completion_tokens,3072);
    assert.equal(Object.hasOwn(calls[2].body,'max_tokens'),false);
    assert.equal(calls[3].body.model,VERIFIED_FREE_FALLBACK_MODELS.OPENROUTER);
  });
});


test('provider policy rejection stops free-provider rotation without bypass',async()=>{
  await withExternalFixture(async()=>{
    process.env.GROQ_API_KEY='unit-groq';
    process.env.OPENROUTER_API_KEY='unit-openrouter';
    process.env.VIBE2_EXTERNAL_FREE_ROTATION='YES';
    process.env.VIBE2_GROQ_FREE_PLAN_VERIFIED='YES';
    const {requestGeminiFreePair:request}=await import('../tools/vibe2-gemini-free-rotation.mjs?regression=policy-'+Date.now());
    const urls=[];
    await assert.rejects(request({
      apiKey:'unit-gemini',
      contents:[{role:'user',parts:[{text:'fixture'}]}],
      fetchImpl:async(url)=>{
        urls.push(String(url));
        if(String(url).includes('googleapis.com'))return {ok:false,status:429,headers:{get:()=> '120'}};
        return {ok:false,status:400,json:async()=>({error:{type:'invalid_request_error',message:'content policy violation'}})};
      }
    }),/GROQ_CONTENT_POLICY_BLOCKED_NO_FALLBACK/);
    assert.equal(urls.length,3);
    assert.ok(urls.every(url=>!url.includes('openrouter.ai')));
  });
});

for(const provider of ['GROQ','OPENROUTER']){
  test(provider+' context overflow does not disable the next independent source request',async()=>{
    await withExternalFixture(async()=>{
      process.env.VIBE2_EXTERNAL_FREE_ROTATION='YES';
      if(provider==='GROQ'){
        process.env.GROQ_API_KEY='fixture-not-real';
        process.env.VIBE2_GROQ_FREE_PLAN_VERIFIED='YES';
      }else process.env.OPENROUTER_API_KEY='fixture-not-real';
      const {requestGeminiFreePair:request}=await import('../tools/vibe2-gemini-free-rotation.mjs?context-'+provider+'-'+Date.now());
      let providerCalls=0;
      const fetchImpl=async(url)=>{
        if(String(url).includes('googleapis.com'))return{ok:false,status:429,headers:{get:()=> '60'}};
        providerCalls++;
        if(providerCalls===1)return{ok:false,status:400,json:async()=>({error:{code:'context_length_exceeded',message:'maximum context length exceeded'}})};
        return{ok:true,json:async()=>({choices:[{message:{content:'{"edits":[]}'}}],usage:{cost:0}})};
      };
      await assert.rejects(request({apiKey:'fixture',contents:[{role:'user',parts:[{text:'oversized source fixture'}]}],fetchImpl}),/GEMINI_FREE_TWO_MODEL_POOL_UNAVAILABLE/);
      const result=await request({apiKey:'fixture',contents:[{role:'user',parts:[{text:'independent bounded source fixture'}]}],fetchImpl});
      assert.equal(providerCalls,2,'one request context error must not impose provider-wide cooldown');
      assert.equal(result.text,'{"edits":[]}');
    });
  });
}

// 초기 압축 뒤 자산 계약을 재첨부해 요청이 다시 수 MB로 커지던 실제 전송 경계 회귀.
test('final model request stays bounded after a megabyte asset reference is reattached',async t=>{
  const root=fs.mkdtempSync(path.join(os.tmpdir(),'vibe-request-boundary-'));
  t.after(()=>fs.rmSync(root,{recursive:true,force:true}));
  fs.writeFileSync(path.join(root,'ui.js'),'const x=1;');
  const source='Engine: web\nAllowed edit paths: ui.js\n=== FILE ui.js [EDITABLE] ===\nconst x=1;\n';
  const contract='[ASSET IMPLEMENTATION CONTRACT BEGIN]\n'+JSON.stringify({
    source:'assets/common/ui.js',catalog:'reference '.repeat(140000),runtimeVerified:false
  })+'\nNever invent assets or runtime evidence.\n[ASSET IMPLEMENTATION CONTRACT END]';
  const optimization={enabled:true,axes:['RIGGING','MATERIALS','PHYSICS','COLLISION'],materialStyle:'BRICK_TOY',preserveExistingImplementation:false};
  const handoff=buildPrompt({target:'roblox',assetProduction:{automaticAssetBindingWork:{nativeOptimization:optimization}}},{files:[]},[]);
  const nativeBlock=handoff.match(/\[ROBLOX BUILD UP OPTIMIZATION BEGIN\][\s\S]*?\[ROBLOX BUILD UP OPTIMIZATION END\]/)?.[0];
  assert.ok(nativeBlock);
  const prompt=source+nativeBlock+'\n'+contract;
  await withExternalFixture(async()=>{
    let sent='';
    globalThis.fetch=async(url,options)=>{
      sent=JSON.parse(options.body).contents[0].parts[0].text;
      return fixtureResponse(JSON.stringify({edits:[{path:'ui.js',find:'const x=1;',replace:'const x=2;'}]}));
    };
    const result=await generateCandidateWithRecovery({prompt,target:'web',sourceRoot:root,
      sourceRootRelative:'web-games/demo',responsibleFiles:['ui.js'],allowFullRewrite:false});
    assert.ok(Buffer.byteLength(sent,'utf8')<128000);
    assert.match(sent,/Allowed edit paths: ui.js/);
    assert.match(sent,/const x=1;/);
    assert.match(sent,/READ_ONLY_REFERENCE_EXCERPT/);
    assert.ok(sent.includes(nativeBlock),'joint native optimization contract survives final request compaction');
    assert.match(sent,/originalSha256=[a-f0-9]{64}/);
    assert.match(sent,/Missing facts remain unresolved/);
    assert.match(sent,/Never invent assets or runtime evidence/);
    assert.equal(result.candidate.edits[0].path,'ui.js');
    assert.ok(prompt.includes(contract),'original work order remains unchanged');
  });
});

// 회귀: Gemini의 제한 시각을 지키면서 기존 무료 대체 제공자는 즉시 실행한다.
test('known Gemini cooldown skips its slots but still runs approved free fallback',async()=>{
  await withExternalFixture(async()=>{
    process.env.OPENROUTER_API_KEY='fixture-secret';
    process.env.VIBE2_EXTERNAL_FREE_ROTATION='YES';
    const {requestGeminiFreePair:isolated}=await import('../tools/vibe2-gemini-free-rotation.mjs?known-cooldown='+Date.now());
    const calls=[];
    const geminiRetryAt=new Date(Date.now()+3600_000).toISOString();
    const result=await isolated({apiKey:'fixture-gemini',geminiRetryAt,
      contents:[{role:'user',parts:[{text:'owner task'}]}],
      fetchImpl:async(url)=>{
        calls.push(String(url));
        assert.equal(String(url),'https://openrouter.ai/api/v1/chat/completions');
        return {ok:true,json:async()=>({choices:[{message:{content:'{}'}}],usage:{cost:0}})};
      }});
    assert.equal(result.text,'{}');
    assert.equal(calls.length,1);
    delete process.env.OPENROUTER_API_KEY;
    await assert.rejects(isolated({apiKey:'fixture-gemini',geminiRetryAt,contents:[],
      fetchImpl:async()=>{throw Error('must not call Gemini before Retry-After');}}),
      err=>err.nextRetryAt===geminiRetryAt);
  });
});


// [그록 실측 회귀] 공식 RPD/TPM 헤더만 신뢰하며 실제 소진 후 재호출을 차단한다.
test('Groq header quota is model-scoped and exhaustion suppresses next free call',async()=>{
  await withExternalFixture(async()=>{
    process.env.GROQ_API_KEY='fixture-groq-secret';
    process.env.VIBE2_GROQ_FREE_PLAN_VERIFIED='YES';
    process.env.VIBE2_EXTERNAL_FREE_ROTATION='YES';
    const {requestGeminiFreePair:request,groqQuotaFromHeaders,latestGroqModelQuota}=
      await import('../tools/vibe2-gemini-free-rotation.mjs?groq-ratelimit='+Date.now());
    const now=Date.parse('2026-11-18T08:00:00Z');
    const headers=new Map([
      ['x-ratelimit-limit-requests','1000'],
      ['x-ratelimit-remaining-requests','0'],
      ['x-ratelimit-limit-tokens','8000'],
      ['x-ratelimit-remaining-tokens','5700'],
      ['x-ratelimit-reset-requests','2m59.56s'],
      ['x-ratelimit-reset-tokens','7.66s']
    ]);
    const quota=groqQuotaFromHeaders({headers},now);
    assert.equal(quota.requestsPerDayLimit,1000);
    assert.equal(quota.requestsPerDayRemaining,0);
    assert.equal(quota.tokensPerMinuteRemaining,5700);
    assert.equal(quota.requestsResetAt,'2026-11-18T08:02:59.560Z');
    assert.equal(quota.tokensResetAt,'2026-11-18T08:00:07.660Z');
    assert.equal(quota.accountWideBalanceVerified,false);
    assert.equal(groqQuotaFromHeaders({headers:new Map([
      ...headers,['x-ratelimit-remaining-requests','1001']
    ])},now),null,'모순된 공급자 잔량은 받아들이지 않는다');
    assert.equal(groqQuotaFromHeaders({},now),null,'헤더가 없으면 사용량을 추정하지 않는다');
    let groqCalls=0,geminiCalls=0;
    const result=await request({apiKey:'fixture-gemini',
      contents:[{role:'user',parts:[{text:'source'}]}],
      fetchImpl:async url=>{
        if(String(url).includes('googleapis.com')){
          geminiCalls++;
          return{ok:false,status:429,headers:{get:()=> '120'}};
        }
        groqCalls++;
        assert.equal(String(url),'https://api.groq.com/openai/v1/chat/completions');
        return{ok:true,headers,json:async()=>({
          choices:[{message:{content:'{"edits":[]}'}}],usage:{cost:0}
        })};
      }});
    assert.equal(groqCalls,1);
    assert.equal(geminiCalls,2);
    assert.equal(result.freeQuota?.requestsPerDayRemaining,0);
    assert.equal(latestGroqModelQuota(VERIFIED_FREE_FALLBACK_MODELS.GROQ)?.requestsPerDayRemaining,0);
    await assert.rejects(request({apiKey:'fixture-gemini',
      contents:[{role:'user',parts:[{text:'next'}]}],
      fetchImpl:async()=>{throw Error('exhausted free model must never be called');}
    }),/GEMINI_FREE_TWO_MODEL_POOL_UNAVAILABLE/);
    assert.equal(groqCalls,1,'잔량 0 응답 뒤에는 추가 그록 요청이 없어야 한다');
  });
});


// [무료 충원 시각 회귀] Gemini만 태평양 자정에 맞추고 타 공급자 쿨다운은 변경하지 않는다.
test('Gemini daily quota auto-refill observes Pacific midnight and daylight saving',async()=>{
  const {geminiPacificDailyRefillDelayMs,retryDelayMs}=await import(
    '../tools/vibe2-gemini-free-rotation.mjs?pacific-reset='+Date.now());
  const winter=Date.parse('2026-11-18T07:59:00Z');
  const summer=Date.parse('2026-07-18T06:59:00Z');
  assert.equal(geminiPacificDailyRefillDelayMs(winter),60000);
  assert.equal(geminiPacificDailyRefillDelayMs(summer),60000);
  assert.equal(geminiPacificDailyRefillDelayMs(Date.parse('2026-11-18T08:01:00Z')),
    (23*60+59)*60000);
  const daily={error:{message:'GenerateRequestsPerDayPerProjectPerModel-FreeTier reached'}};
  const noHeader={headers:{get:()=>null}};
  assert.equal(retryDelayMs(noHeader,429,daily,{provider:'GEMINI',now:winter}),60000);
  assert.equal(retryDelayMs(noHeader,429,daily,{provider:'GEMINI',now:summer}),60000);
  assert.equal(retryDelayMs(noHeader,429,daily,{provider:'GENERIC',now:winter}),86400000,
    '그록/오픈라우터에 제미나이 리셋 시각을 적용하지 않는다');
  assert.equal(retryDelayMs({headers:{get:name=>name==='retry-after'?'75':null}},
    429,daily,{provider:'GEMINI',now:winter}),75000,
  '공식 재시도 시각이 존재하면 그 값을 우선한다');
});


// [Vibe5.9 전문 분야] 기존 무료 모델만 사용하고 원본 작업의 분야에 맞춰 실제 호출 순서를 변경.
test('Vibe59 specialist routing assigns actual free model by domain',async()=>{
  const {selectVibe59FreeExperts,requestGeminiFreePair:route}=await import(
    '../tools/vibe2-gemini-free-rotation.mjs?v59-real-routing='+Date.now());
  const env={GEMINI_API_KEY:'gemini-fixture',GROQ_API_KEY:'groq-fixture',
    VIBE2_GROQ_FREE_PLAN_VERIFIED:'YES',OPENROUTER_API_KEY:'router-fixture',
    VIBE2_EXTERNAL_FREE_ROTATION:'YES'};
  const config={env,includeUnconfigured:false};
  assert.equal(selectVibe59FreeExperts({...config,department:'GRAPHICS',
    taskText:'주민 얼굴 머리 옷',responsibleFiles:['Pose.luau']}).domain,'NPC');
  assert.equal(selectVibe59FreeExperts({...config,department:'GRAPHICS',
    taskText:'주민 얼굴 머리 옷'}).expertCandidates[0].id,'GEMINI_FLASH');
  assert.equal(selectVibe59FreeExperts({...config,department:'GRAPHICS',
    taskText:'모바일 HUD 메뉴'}).expertCandidates[0].id,'OPENROUTER');
  assert.equal(selectVibe59FreeExperts({...config,department:'PLANNING'})
    .expertCandidates[0].id,'GEMINI_LITE');
  assert.equal(selectVibe59FreeExperts({...config,department:'DEVELOPMENT'})
    .expertCandidates[0].id,'GROQ');
  assert.equal(selectVibe59FreeExperts({...config,department:'QA'})
    .expertCandidates[0].id,'GROQ');
  const prior=selectVibe59FreeExperts({...config,department:'DEVELOPMENT'});
  assert.ok(prior.expertCandidates.every(row=>row.evidence==='ROLE_PRIOR_UNVERIFIED'));
  const verifiedOutcomes=Array.from({length:20},(_,index)=>({
    verified:true,independentQa:'PASS',sourceRevision:'revision-'+index,
    provider:'GEMINI',model:GEMINI_FREE_MODELS[1],role:'DEVELOPMENT',outcome:'SUCCESS'
  }));
  const promoted=selectVibe59FreeExperts({...config,department:'DEVELOPMENT',verifiedOutcomes});
  assert.equal(promoted.expertCandidates[0].id,'GEMINI_LITE',
    '독립 QA 통과 기록으로 낮은 초기 순위의 모델도 승격한다');
  assert.equal(promoted.expertCandidates[0].evidence,'INDEPENDENT_QA');
  assert.equal(selectVibe59FreeExperts({...config,department:'QA',verifiedOutcomes})
    .expertCandidates[0].id,'GROQ','개발부의 성적을 품질검사부 실적으로 복제 금지');
  const cooldown=selectVibe59FreeExperts({...config,department:'DEVELOPMENT',
    freeCapacity:{['GROQ:'+VERIFIED_FREE_FALLBACK_MODELS.GROQ]:{
      verified:true,limit:100,remaining:0,observedAt:new Date().toISOString()
    }}});
  assert.ok(!cooldown.expertCandidates.some(row=>row.provider==='GROQ'),
    '검증된 무료 잔량 0 슬롯은 다음 배정에서 제외');
  assert.ok(!selectVibe59FreeExperts({department:'DEVELOPMENT',
    env:{...env,VIBE2_GROQ_FREE_PLAN_VERIFIED:'NO'}}).expertCandidates
    .some(row=>row.provider==='GROQ'),'무료 요금제 미확인 Groq는 배정하지 않는다(오너 결정 2026-11-22)');
  await withExternalFixture(async()=>{
    process.env.GROQ_API_KEY='groq-fixture';
    process.env.VIBE2_GROQ_FREE_PLAN_VERIFIED='YES';
    process.env.VIBE2_EXTERNAL_FREE_ROTATION='YES';
    const urls=[];
    const result=await route({apiKey:'gemini-fixture',
      specialistDepartment:'DEVELOPMENT',specialistTask:'코드 버그 수정',
      contents:[{role:'user',parts:[{text:'{"edits":[]}'}]}],
      fetchImpl:async url=>{
        urls.push(String(url));
        return{ok:true,json:async()=>({choices:[{message:{content:'{"edits":[]}'}}],usage:{cost:0}})};
      }});
    assert.equal(urls.length,1);
    assert.equal(urls[0],'https://api.groq.com/openai/v1/chat/completions');
    assert.equal(result.provider,'GROQ');
    assert.equal(result.text,'{"edits":[]}');
  });
});


test('Vibe59 main plan classifies Roblox visual work without model calling',async()=>{
  const {buildVibe59AutonomyPlan}=await import('../tools/vibe2-v59-autonomy.mjs');
  const plan=buildVibe59AutonomyPlan({target:'roblox',order:{
    gameId:'mare-essentia',goal:'대항해시대 주민 얼굴 머리 의상 디자인 개선',
    source:{responsibleFiles:['roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Pose.luau']}
  }});
  assert.equal(plan.version,'5.9');
  assert.equal(plan.freeAiSpecialists.domain,'NPC');
  assert.equal(plan.freeAiSpecialists.source,'EXISTING_FREE_MODEL_ROTATION');
  assert.equal(plan.freeAiSpecialists.externalModelCalled,false);
  assert.equal(plan.sourceWrite,false);
  assert.equal(plan.runtimeVerified,false);
  assert.ok(plan.freeAiSpecialists.expertCandidates.every(x=>
    GEMINI_FREE_MODELS.includes(x.model)||
    Object.values(VERIFIED_FREE_FALLBACK_MODELS).includes(x.model)));
});


// [실제 소스 작업] 프롬프트 첫머리 대신 게임 목표·책임 파일로 무료 전문가를 배치한다.
test('Vibe59 source worker sends source-based NPC routing to the existing free model',async()=>{
  const {selectVibe59FreeExperts}=await import('../tools/vibe2-gemini-free-rotation.mjs');
  const env={GEMINI_API_KEY:'test-key-not-real',GROQ_API_KEY:'test-groq',
    VIBE2_GROQ_FREE_PLAN_VERIFIED:'YES',VIBE2_EXTERNAL_FREE_ROTATION:'YES'};
  const npc=selectVibe59FreeExperts({department:'AUTO',
    taskText:'대항해시대 주민 머리와 의상 개선',
    responsibleFiles:['ReplicatedStorage/Shared/Pose.luau'],env});
  assert.equal(npc.domain,'NPC');
  assert.equal(npc.expertCandidates[0].id,'GEMINI_FLASH');
  const code=selectVibe59FreeExperts({department:'AUTO',
    taskText:'WebSocket 버그 수정',responsibleFiles:['server/main.js'],env});
  assert.equal(code.domain,'DEVELOPMENT');
  assert.equal(code.expertCandidates[0].provider,'GROQ');
  const building=selectVibe59FreeExperts({department:'AUTO',
    taskText:'건축 배치 로직 오류 수정',
    responsibleFiles:['server/Building.server.luau'],env});
  assert.equal(building.domain,'DEVELOPMENT',
    '영문 Building에 포함된 ui 때문에 게임 규칙 수정을 UI 디자인으로 보내면 안 된다');
  const ui=selectVibe59FreeExperts({department:'AUTO',
    taskText:'모바일 HUD 화면 수정',responsibleFiles:['Game.client.luau'],env});
  assert.equal(ui.domain,'UI');
  await withExternalFixture(async()=>{
    process.env.GROQ_API_KEY='fixture-groq';
    process.env.VIBE2_GROQ_FREE_PLAN_VERIFIED='YES';
    process.env.VIBE2_EXTERNAL_FREE_ROTATION='YES';
    const requests=[];
    globalThis.fetch=async url=>{
      requests.push(String(url));
      return fixtureResponse('{"edits":[]}');
    };
    const text=await requestLocalModel('READ_ONLY_CONTEXT placeholder',{
      maxPredict:2048,specialistDepartment:'AUTO',
      specialistTask:'주민 머리와 옷 디테일 개선',
      specialistFiles:['roblox-games/mare-essentia/src/Shared/Pose.luau']
    });
    assert.equal(text,'{"edits":[]}');
    assert.equal(requests.length,1);
    assert.ok(requests[0].includes(GEMINI_FREE_MODELS[0]),
      'NPC 그래픽 수정은 소스 워커에서 Gemini 시각 전문 우선순위를 사용');
  });
  const source=fs.readFileSync(new URL('../tools/vibe2-source-worker.mjs',import.meta.url),'utf8');
  assert.ok(source.includes('specialistTask,specialistFiles,specialistDepartment,verifiedOutcomes'));
  assert.ok(source.includes("selectVerifiedDepartmentLearning("));
  assert.ok(source.includes("VIBE59_GAME_SOURCE_SPECIALIST="));
});


// [Vibe5.9 무료 자원 지속] Gemini 키가 없어도 승인된 무료 공급자를 기존 호출기에서 재사용한다.
test('Gemini-free verified specialists run actual source and department requests',async()=>{
  await withExternalFixture(async()=>{
    delete process.env.GEMINI_API_KEY;
    process.env.GROQ_API_KEY='test-free-groq-secret';
    process.env.VIBE2_GROQ_FREE_PLAN_VERIFIED='YES';
    process.env.VIBE2_EXTERNAL_FREE_ROTATION='YES';
    const {requestGeminiFreePair:isolated}=await import(
      '../tools/vibe2-gemini-free-rotation.mjs?no-gemini='+Date.now());
    const calls=[];
    const fetchImpl=async(url,options)=>{
      calls.push(String(url));
      assert.equal(String(url),'https://api.groq.com/openai/v1/chat/completions');
      const request=JSON.parse(options.body);
      assert.equal(request.model,VERIFIED_FREE_FALLBACK_MODELS.GROQ);
      return {ok:true,json:async()=>({choices:[{message:{content:
        '{"decision":"PROCEED","summary":"ok","nextAction":"test","checks":[],"risks":[]}'}}],
        usage:{cost:0}})};
    };
    const request={apiKey:'',specialistDepartment:'DEVELOPMENT',
      contents:[{role:'user',parts:[{text:'fix the game source'}]}],
      fetchImpl};
    const result=await isolated(request);
    assert.equal(result.provider,'GROQ');
    assert.equal(calls.length,1);
    globalThis.fetch=fetchImpl;
    const source=await requestLocalModel('game source changes',{
      specialistDepartment:'AUTO',specialistTask:'게임 코드 기능 수정',
      specialistFiles:['src/server/Gameplay.server.luau']});
    assert.match(source,/"decision":"PROCEED"/);
    assert.equal(calls.length,2);
    const {runDepartmentRole}=await import('../tools/autonomous-department-cycle.mjs');
    const review=await runDepartmentRole({
      role:'development',order:{run:true,workLane:'FULL',gameId:'mare-essentia',
        gameName:'대항해시대',sourcePath:'roblox-games/mare-essentia',
        goal:'게임 서버 코드 오류 수정',responsibilityFiles:['server/Gameplay.luau']},
      book:null,vibeCore:{departmentLearning:{byRole:{development:[]}}}
    });
    assert.equal(review.provider,'GROQ');
    assert.equal(review.workState,'DONE');
    assert.equal(review.decision,'PROCEED');
    assert.equal(calls.length,3);
    assert.ok(!calls.some(url=>url.includes('googleapis.com')),
      '제미나이 인증정보가 없을 때 제미나이 API를 호출하지 않는다');
  });
});
test('Gemini-free rotation refuses missing credentials and never opens paid path',async()=>{
  await withExternalFixture(async()=>{
    delete process.env.GEMINI_API_KEY;
    delete process.env.GROQ_API_KEY;
    process.env.VIBE2_EXTERNAL_FREE_ROTATION='YES';
    const {requestGeminiFreePair:isolated}=await import(
      '../tools/vibe2-gemini-free-rotation.mjs?no-paid-bypass='+Date.now());
    let calls=0;
    await assert.rejects(isolated({apiKey:'',specialistDepartment:'DEVELOPMENT',
      contents:[{role:'user',parts:[{text:'repair'}]}],
      fetchImpl:async()=>{calls++;throw Error('missing-key request escaped');}
    }),/GEMINI_API_KEY_MISSING_NO_LOCAL_FALLBACK/);
    assert.equal(calls,0);
    await assert.rejects(requestLocalModel('game source',{specialistDepartment:'AUTO',
      specialistTask:'code patch',specialistFiles:['server/main.js']}),
      /GEMINI_API_KEY_MISSING_NO_LOCAL_FALLBACK/);
    assert.equal(calls,0);
  });
});
test('OpenRouter pinned free model is usable without Gemini or Groq when explicitly enabled',async()=>{
  await withExternalFixture(async()=>{
    delete process.env.GEMINI_API_KEY;
    process.env.OPENROUTER_API_KEY='test-router-secret';
    process.env.VIBE2_EXTERNAL_FREE_ROTATION='YES';
    const {requestGeminiFreePair:isolated}=await import(
      '../tools/vibe2-gemini-free-rotation.mjs?router-only='+Date.now());
    const urls=[];
    const result=await isolated({apiKey:'',specialistDepartment:'GRAPHICS',
      specialistTask:'모바일 화면 UI 개선',
      contents:[{role:'user',parts:[{text:'review ui'}]}],
      fetchImpl:async url=>{
        urls.push(String(url));
        return{ok:true,json:async()=>({choices:[{message:{content:'{"ok":true}'}}],
          usage:{cost:0}})};
      }});
    assert.equal(result.provider,'OPENROUTER');
    assert.equal(result.model,VERIFIED_FREE_FALLBACK_MODELS.OPENROUTER);
    assert.deepEqual(urls,['https://openrouter.ai/api/v1/chat/completions']);
  });
});


// [Vibe5.9 분야 분류 회귀] UI, 모델, NPC 단어가 다른 일반 단어에 포함된 경우 오분류 금지.
test('Vibe59 specialist classification ignores misleading embedded English words',()=>{
  const select=selectVibe59FreeExperts;
  const env={GEMINI_API_KEY:'mock',GROQ_API_KEY:'mock',
    VIBE2_GROQ_FREE_PLAN_VERIFIED:'YES',VIBE2_EXTERNAL_FREE_ROTATION:'YES'};
  const domain=(taskText,responsibleFiles=['server/main.js'])=>select({
    department:'AUTO',taskText,responsibleFiles,env
  }).domain;
  assert.equal(domain('인터페이스 메뉴 디자인','src/ui/Main.client.luau'),'UI');
  assert.equal(domain('Fix the interface menu layout'),'UI');
  assert.equal(domain('Fix HTTP header parsing bug'),'DEVELOPMENT');
  assert.equal(domain('Repair ownership sync bug in server'),'DEVELOPMENT');
  assert.equal(domain('Repair runner state bug'),'DEVELOPMENT');
  assert.equal(domain('NPC pathfinding logic bug',['src/NpcController.server.luau']),'DEVELOPMENT');
  assert.equal(domain('NPC walk animation quality',['src/NpcMotion.server.luau']),'MOTION');
  assert.equal(domain('주민 얼굴 머리와 의상 개선',['src/Shared/Pose.luau']),'NPC');
  assert.equal(domain('항구 조명과 재질 개선',['src/Harbor.server.luau']),'WORLD');
  assert.equal(domain('건물 배치 로직 오류 수정',['src/Building.server.luau']),'DEVELOPMENT');
  assert.equal(domain('게임 규칙 수정',['src/interface.server.luau']),'DEVELOPMENT');
});


// [실호출 복구 회귀] 한 무료 모델의 400/401은 다른 공급자 사용을 막지 않는다.
// 402 결제 요청과 403 권한/안전 차단은 기존 정책처럼 중단한다.
test('Gemini request format 400 rotates to next pinned free model, without retry storm', async () => {
  await withExternalFixture(async () => {
    const {requestGeminiFreePair:isolated} = await import(
      '../tools/vibe2-gemini-free-rotation.mjs?gemini-bad-request='+Date.now());
    const called = [];
    const fetchImpl = async (url) => {
      called.push(String(url));
      if (called.length === 1) return {ok:false,status:400,
        json:async()=>({error:{status:'INVALID_ARGUMENT',message:'unsupported output argument'}})};
      return fixtureResponse('{"edits":[]}');
    };
    const first = await isolated({apiKey:'test',contents:[{role:'user',parts:[{text:'source code'}]}],fetchImpl});
    assert.equal(first.provider, 'GEMINI');
    assert.equal(first.model, GEMINI_FREE_MODELS[1]);
    assert.equal(called.length, 2);
    const second = await isolated({apiKey:'test',contents:[{role:'user',parts:[{text:'next source'}]}],fetchImpl});
    assert.equal(second.provider, 'GEMINI');
    assert.equal(called.length, 3, '400 모델은 쿨다운되어 다시 호출하지 않는다');
  });
});

test('one free provider 401 rotates to independent free provider; 402 and safety 400 never bypass',async()=>{
  await withExternalFixture(async()=>{
    process.env.GROQ_API_KEY='fixture-groq';
    process.env.OPENROUTER_API_KEY='fixture-router';
    process.env.VIBE2_EXTERNAL_FREE_ROTATION='YES';
    process.env.VIBE2_GROQ_FREE_PLAN_VERIFIED='YES';
    const {requestGeminiFreePair:isolated}=await import(
      '../tools/vibe2-gemini-free-rotation.mjs?provider-auth-'+Date.now());
    const called=[];
    const result=await isolated({
      apiKey:'test',specialistDepartment:'DEVELOPMENT',specialistTask:'code review',
      contents:[{role:'user',parts:[{text:'repair only'}]}],
      fetchImpl:async url=>{
        const dest=String(url);called.push(dest);
        if(dest.includes('api.groq.com'))return{ok:false,status:401};
        return{ok:true,json:async()=>({choices:[{message:{content:'{"edits":[]}'}}],
          candidates:[{content:{parts:[{text:'{"edits":[]}'}]}}],
          usage:{cost:0}})};
      }
    });
    assert.notEqual(result.provider,'GROQ');
    assert.equal(called.filter(x=>x.includes('api.groq.com')).length,1);
    const second=await isolated({
      apiKey:'test',specialistDepartment:'DEVELOPMENT',specialistTask:'code review again',
      contents:[{role:'user',parts:[{text:'other change'}]}],
      fetchImpl:async url=>{
        called.push(String(url));
        return{ok:true,json:async()=>({choices:[{message:{content:'{"edits":[]}'}}],
          candidates:[{content:{parts:[{text:'{"edits":[]}'}]}}]})};
      }
    });
    assert.notEqual(second.provider,'GROQ');
    assert.equal(called.filter(x=>x.includes('api.groq.com')).length,1,
      '401 공급자를 다음 호출에 다시 쓰지 않는다');
  });
});

test('free provider HTTP 400 is classified with provider detail instead of a bare rotate',async()=>{
  await withExternalFixture(async()=>{
    process.env.OPENROUTER_API_KEY='openrouter-test-secret';
    process.env.VIBE2_EXTERNAL_FREE_ROTATION='YES';
    const {requestGeminiFreePair:isolated,classifyHttp400}=await import('../tools/vibe2-gemini-free-rotation.mjs?test=http400-'+Date.now());
    const logs=[];const orig=console.log;console.log=(...a)=>{logs.push(a.join(' '));};
    try{
      await assert.rejects(isolated({apiKey:'test',contents:[{role:'user',parts:[{text:'x'}]}],fetchImpl:async url=>{
        if(String(url).includes('googleapis.com'))return{ok:false,status:429,headers:{get:()=> '30'}};
        return{ok:false,status:400,headers:{get:()=>null},json:async()=>({error:{code:400,message:'No endpoints found for google/gemma-4-31b-it:free'}})};
      }}),/OPENROUTER:[^,]*:HTTP_400/);
    }finally{console.log=orig;}
    assert.ok(logs.some(l=>/VIBE2_EXTERNAL_FREE_HTTP400=OPENROUTER:.*:MODEL_UNAVAILABLE:.*No endpoints found/.test(l)));
    assert.equal(classifyHttp400('Unrecognized request argument supplied: service_tier'),'UNSUPPORTED_PARAMETER');
    assert.equal(classifyHttp400(''),'NO_DETAIL');
  });
});

test('free model cooldown is shared across runs through the persisted file and merges by latest time',async()=>{
  const os=await import('node:os');const path=await import('node:path');
  const dir=fs.mkdtempSync(path.join(os.tmpdir(),'vibe2-cooldown-'));
  const file=path.join(dir,'cooldown.json');
  const prev=process.env.VIBE2_FREE_AI_COOLDOWN_FILE;
  process.env.VIBE2_FREE_AI_COOLDOWN_FILE=file;
  try{
    // 실행 1: 두 Gemini 모델 429 → 파일에 복구 시각 기록
    const run1=await import('../tools/vibe2-gemini-free-rotation.mjs?test=share1-'+Date.now());
    await assert.rejects(run1.requestGeminiFreePair({apiKey:'k',contents:[{role:'user',parts:[{text:'x'}]}],
      fetchImpl:async()=>({ok:false,status:429,headers:{get:name=>String(name).toLowerCase()==='retry-after'?'600':null}})}));
    const saved=JSON.parse(fs.readFileSync(file,'utf8')).slots;
    assert.ok(Object.keys(saved).length>=2,'모델별 기록');
    assert.ok(!JSON.stringify(saved).includes('"k"'),'키 미저장');
    // 실행 2(새 프로세스와 같은 새 모듈): 쿨다운 중인 모델은 호출하지 않는다
    const run2=await import('../tools/vibe2-gemini-free-rotation.mjs?test=share2-'+Date.now());
    let calls=0;
    await assert.rejects(run2.requestGeminiFreePair({apiKey:'k',contents:[{role:'user',parts:[{text:'x'}]}],
      fetchImpl:async()=>{calls++;return{ok:true,json:async()=>({candidates:[{content:{parts:[{text:'{}'}]}}]})};}}));
    assert.equal(calls,0,'다음 실행에서 한도 끝난 모델 재호출 금지');
    // 동시 워커가 더 이른 시각을 써도 늦은 시각이 유지된다
    const slot=Object.keys(saved)[0];
    const later=saved[slot].until;
    const stale={version:1,slots:{...saved,[slot]:{...saved[slot],until:Date.now()+1000}}};
    fs.writeFileSync(file,JSON.stringify(stale));
    const run3=await import('../tools/vibe2-gemini-free-rotation.mjs?test=share3-'+Date.now());
    run3.sharedCooldownSnapshot();
    await assert.rejects(run3.requestGeminiFreePair({apiKey:'k',contents:[{role:'user',parts:[{text:'x'}]}],
      geminiRetryAt:new Date(later).toISOString(),fetchImpl:async()=>{throw new Error('should not call');}}));
    assert.ok(JSON.parse(fs.readFileSync(file,'utf8')).slots[slot].until>=later-5,'늦은 시각 보존');
  }finally{
    if(prev===undefined)delete process.env.VIBE2_FREE_AI_COOLDOWN_FILE;else process.env.VIBE2_FREE_AI_COOLDOWN_FILE=prev;
  }
});

test('specialist selection preserves cooldown retry evidence even when no route is eligible',async()=>{
  await withExternalFixture(async()=>{
    delete process.env.GROQ_API_KEY;
    delete process.env.OPENROUTER_API_KEY;
    const previous=process.env.VIBE2_FREE_AI_COOLDOWN_FILE;
    delete process.env.VIBE2_FREE_AI_COOLDOWN_FILE;
    try{
      const {requestGeminiFreePair:isolated}=await import('../tools/vibe2-gemini-free-rotation.mjs?specialist-retry='+Date.now());
      const retryAt=Date.now()+120000;
      let calls=0;
      await assert.rejects(isolated({apiKey:'fixture',specialistDepartment:'DEVELOPMENT',
        contents:[{role:'user',parts:[{text:'source'}]}],
        geminiRetryAt:new Date(retryAt).toISOString(),
        fetchImpl:async()=>{calls++;throw new Error('unexpected provider call');}
      }),error=>{
        assert.equal(error.vibe2GenerationFailureClass,'EXTERNAL_AI_UNAVAILABLE');
        for(const model of GEMINI_FREE_MODELS)assert.ok(error.message.includes(model+':COOLDOWN'));
        assert.equal(Date.parse(error.nextRetryAt),retryAt);
        assert.ok(error.retryAfterMs>0);
        assert.ok(error.message.includes('NEXT_RETRY_AT='));
        return true;
      });
      assert.equal(calls,0);
    }finally{
      if(previous===undefined)delete process.env.VIBE2_FREE_AI_COOLDOWN_FILE;
      else process.env.VIBE2_FREE_AI_COOLDOWN_FILE=previous;
    }
  });
});
