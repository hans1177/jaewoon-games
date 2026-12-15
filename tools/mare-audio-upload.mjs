// 파일명: tools/mare-audio-upload.mjs
// 마리 에센시아의 검증된 CC0 파생 음악·효과음(roblox-games/mare-essentia/audio)을 로블록스 Audio 자산으로 등록하고
// Universe 사용 권한을 승인한 뒤 Shared/AudioIds.luau 에 실제 ID만 기록한다. 같은 해시는 다시 올리지 않는다.
import fs from 'node:fs';
import crypto from 'node:crypto';
import {execFileSync} from 'node:child_process';
import os from 'node:os';
import path from 'node:path';
import {readRecoveredMareAudio} from './mare-audio-recovery-evidence.mjs';
import {introspectRobloxApiKey} from './company-roblox-dedicated-experience.mjs';

const dir='roblox-games/mare-essentia/audio';
const meta=JSON.parse(fs.readFileSync(dir+'/manifest.json','utf8'));
const receiptPath=dir+'/uploaded.json';
const preservedReceipts=fs.existsSync(receiptPath)?JSON.parse(fs.readFileSync(receiptPath,'utf8')):{};
const idsPath='roblox-games/mare-essentia/src/ReplicatedStorage/Shared/AudioIds.luau';
// [실제 게시 게임 고정] 이전 초기 테스트 Universe가 아니라 기존 canonical 게시 Universe에만 오디오 사용 권한을 준다.
const universeId=process.env.MARE_UNIVERSE_ID||'10775310508';
if(universeId!=='10775310508')throw Error('AUDIO_UNIVERSE_MUST_MATCH_MARE_LIVE');
const recovered=readRecoveredMareAudio(dir,meta.tracks,preservedReceipts,universeId);
if(meta.source!=='OWNER_REQUESTED_ORIGINAL_SYNTH_SCORE'||meta.license!=='OWNER_CREATED_AUDIO')throw Error('AUDIO_PROVENANCE_INVALID');
// [제재 음원] 삭제된 자산은 기존 등록 작업으로 복구하거나 재등록하지 않는다.
if(meta.tracks.some(t=>t.name==='music_region_w_africa'||t.file==='out/music_region_w_africa.ogg')
  ||Object.values(preservedReceipts).some(row=>String(row?.assetId)==='76106524394354'))
  throw Error('AUDIO_RETIRED_ASSET_PRESENT');

// 신규 자산은 기존 저장소에 보관된 CC0 원본의 해시·허락·다운로드 출처를 검증한 뒤
// 이 게임 전용 변형 OGG를 만든다. 기존 자체 합성 음원은 등록 기록만 보존한다.
const cc0Base='web-games/ocean-voyage/assets/cc0/';
const cc0Manifest=JSON.parse(fs.readFileSync(cc0Base+'manifest.json','utf8'));
const cc0PackDir='assets/external/simple-rpg/priority-v1/';
const cc0PackManifest=JSON.parse(fs.readFileSync(cc0PackDir+'manifest.json','utf8'));

// 승인된 CC0 효과음 묶음(원본 ZIP 해시 장부가 있는 것만)과 허용하는 ZIP 엔트리 형태
const SFX_ARCHIVES={
  'kenney-rpg-sfx-50.zip':/^OGG\/[A-Za-z0-9_]+\.ogg$/,
  'rpg-sfx-95.zip':/^RPG Sound Pack\/[a-z]+\/[A-Za-z0-9_-]+\.wav$/,
  'rpg-sfx-80.zip':/^[a-z0-9_]+\.ogg$/,
};
const archiveName=t=>String(t.sourceFile||'').startsWith(cc0PackDir)?String(t.sourceFile).slice(cc0PackDir.length):'';

function prepareVerifiedCC0(track){
  if(track.license!=='CC0-1.0'||track.source!=='VERIFIED_CC0_ORIGINAL_DERIVATIVE'
    ||!/^out\/[a-z0-9_]+\.ogg$/.test(track.file)
    ||!/^[a-z0-9=,._-]+$/.test(String(track.editFilter||'')))throw Error('CC0_AUDIO_METADATA_INVALID');

  // 기존 승인된 오디오는 재인코딩/재등록하지 않는다. 원본 해시 장부와 자산 바이트가 맞아야 재사용한다.
  // 예전 PR에서 12개가 Git LFS 포인터로 저장됐다면 실제 LFS OGG를 복원해 일반 Git 바이너리로 승격한다.
  // 신규 가축 원본은 확인한 정확한 저자·CC0 페이지·파일만 허용한다.
  const farmSourceApproved=track.sourceLicenseCheckedOn==='2026-12-15' && (
    (track.name==='sfx_animal_dog' && track.creator==='Brandon Morris'
      && track.sourceUrl==='https://opengameart.org/content/dog-barking-mono'
      && track.sourceDownloadUrl==='https://opengameart.org/sites/default/files/dog_barking_mono.wav')
    ||(track.name==='sfx_animal_sheep' && track.creator==='Eviatar Bach'
      && track.sourceUrl==='https://commons.wikimedia.org/wiki/File:Sheep_bleat.ogg'
      && track.sourceDownloadUrl==='https://upload.wikimedia.org/wikipedia/commons/2/28/Sheep_bleat.ogg'
      && track.sourcePublishedSha1==='5432bbb6d9ca4a11cd72f3648686e444cdf13340')
  );
  const externalSourceAllowed=(
    /^https:\/\/opengameart\.org\/content\/[a-z0-9-]+$/.test(String(track.sourceUrl||''))
    && /^https:\/\/opengameart\.org\/sites\/default\/files\/[A-Za-z0-9%_.()+-]+$/.test(String(track.sourceDownloadUrl||''))
  )||(
    /^https:\/\/commons\.wikimedia\.org\/wiki\/File:[A-Za-z0-9%_.,()+-]+$/.test(String(track.sourceUrl||''))
    && /^https:\/\/upload\.wikimedia\.org\/wikipedia\/commons\/[a-f0-9]\/[a-f0-9]{2}\/[A-Za-z0-9%_.,()+-]+$/.test(String(track.sourceDownloadUrl||''))
    && ((track.sourceLicenseCheckedOn==='2026-12-12'
      && /^[a-f0-9]{64}$/.test(String(track.sourceSha256||''))) || farmSourceApproved)
  );
  const locked=preservedReceipts[track.name];
  if(locked?.granted){
    const validId=/^[1-9]\d*$/.test(String(locked.assetId||''));
    const validHash=/^[a-f0-9]{64}$/.test(String(locked.sha256||''));
    let validOrigin=false;
    if(track.sourceArchiveSha256){
      const pack=cc0PackManifest.packs?.find(p=>p.file===archiveName(track));
      validOrigin=!!SFX_ARCHIVES[archiveName(track)]
        && pack?.licenseDeclared==='CC0-1.0'
        && pack?.sha256===track.sourceArchiveSha256
        && pack?.sourceUrl===track.sourceDownloadUrl
        && pack?.licenseSourceUrl===track.sourceUrl
        && locked.sourceArchiveSha256===track.sourceArchiveSha256
        && locked.sourceEntry===track.sourceEntry
        && /^[a-f0-9]{64}$/.test(String(locked.sourceSha256||''));
    }else if(track.sourceDownloadUrl&&!track.sourceFile){
      validOrigin=externalSourceAllowed
        && (['2026-11-12','2026-12-12'].includes(track.sourceLicenseCheckedOn)||farmSourceApproved)
        && locked.sourceSha256===track.sourceSha256
        && locked.sourceDownloadUrl===track.sourceDownloadUrl
        && /^[a-f0-9]{64}$/.test(String(track.sourceSha256||''));
    }else{
      const approved=cc0Manifest.assets?.find(x=>x.path===String(track.sourceFile||'').slice(cc0Base.length));
      validOrigin=track.sourceFile?.startsWith(cc0Base)
        && approved?.license==='CC0-1.0'
        && approved?.sourceUrl===track.sourceUrl
        && approved?.gitBlobSha1===track.sourceGitBlobSha1
        && locked.sourceGitBlobSha1===track.sourceGitBlobSha1;
    }
    if(!validId||!validHash||locked.license!=='CC0-1.0'
      ||locked.sourceUrl!==track.sourceUrl||!validOrigin)
      throw Error('AUDIO_PRESERVED_PROVENANCE_INVALID:'+track.name);
    const output=dir+'/'+track.file;
    if(!fs.existsSync(output))throw Error('AUDIO_PRESERVED_BINARY_MISSING:'+track.name);
    let bytes=fs.readFileSync(output);
    if(bytes.toString('utf8',0,48).startsWith('version https://git-lfs.github.com/spec/v1')){
      bytes=execFileSync('git',['lfs','smudge'],{input:bytes,maxBuffer:24*1024*1024,timeout:120000});
      fs.writeFileSync(output,bytes);
      console.log('AUDIO_LFS_BINARY_RESTORED '+track.name);
    }
    if(bytes.length<1500||bytes.subarray(0,4).toString()!=='OggS'
      ||crypto.createHash('sha256').update(bytes).digest('hex')!==locked.sha256)
      throw Error('AUDIO_PRESERVED_BINARY_HASH_MISMATCH:'+track.name);
    console.log('AUDIO_CC0_PRESERVED '+track.name+' asset='+locked.assetId);
    return {sourceSha256:locked.sourceSha256,
      ...(locked.sourceArchiveSha256?{sourceArchiveSha256:locked.sourceArchiveSha256,sourceEntry:locked.sourceEntry}:{}),
      ...(locked.sourceDownloadUrl?{sourceDownloadUrl:locked.sourceDownloadUrl,
        sourceLicenseCheckedOn:track.sourceLicenseCheckedOn}:{}),
      ...(locked.sourceGitBlobSha1?{sourceGitBlobSha1:locked.sourceGitBlobSha1}:{}),
      license:'CC0-1.0',sourceUrl:track.sourceUrl};
  }

  let original,sourceEvidence;
  if(track.sourceArchiveSha256){
    // CC0 Kenney RPG 음원 묶음은 이미 저장소에 다운로드 원본/원본 SHA-256 장부가 있다.
    if(!SFX_ARCHIVES[archiveName(track)]
      ||!/^[a-f0-9]{64}$/.test(track.sourceArchiveSha256)
      ||!SFX_ARCHIVES[archiveName(track)].test(track.sourceEntry||''))throw Error('CC0_AUDIO_ARCHIVE_METADATA_INVALID');
    const source=cc0PackManifest.packs?.find(x=>x.file===archiveName(track));
    if(!source||source.licenseDeclared!=='CC0-1.0'
      ||source.licenseSourceUrl!==track.sourceUrl||source.sourceUrl!==track.sourceDownloadUrl
      ||source.sha256!==track.sourceArchiveSha256)throw Error('CC0_AUDIO_ARCHIVE_RIGHTS_INVALID');
    const bytes=fs.readFileSync(track.sourceFile);
    if(bytes.length!==source.bytes
      ||crypto.createHash('sha256').update(bytes).digest('hex')!==source.sha256)
      throw Error('CC0_AUDIO_ARCHIVE_HASH_MISMATCH');
    const list=execFileSync('unzip',['-Z','-1',track.sourceFile],{encoding:'utf8',maxBuffer:1024*1024}).split(/\r?\n/);
    const matches=list.filter(x=>x===track.sourceEntry||x.endsWith('/'+track.sourceEntry));
    if(matches.length!==1)throw Error('CC0_AUDIO_ARCHIVE_ENTRY_MISSING_OR_AMBIGUOUS');
    original=execFileSync('unzip',['-p',track.sourceFile,matches[0]],{maxBuffer:16*1024*1024,timeout:30000});
    if(original.length<512||original.length>12*1024*1024)
      throw Error('CC0_AUDIO_ARCHIVE_ENTRY_SIZE_INVALID');
    sourceEvidence={sourceArchiveSha256:source.sha256,sourceEntry:matches[0]};
  }else if(track.sourceDownloadUrl && !track.sourceFile){
    // 외부 CC0 원본을 실제 내려받아 원본 SHA-256을 고정하고 게임 전용 OGG로 변환한다.
    // 원본은 OpenGameArt 개별 곡 페이지의 CC0 확인 후 등록한 URL만 허용한다.
    if(!externalSourceAllowed
      ||!track.creator||(!['2026-11-12','2026-12-12'].includes(track.sourceLicenseCheckedOn)&&!farmSourceApproved)
      || (track.sourceLicenseCheckedOn==='2026-12-12'&&!/^[a-f0-9]{64}$/.test(String(track.sourceSha256||''))))
      throw Error('CC0_AUDIO_EXTERNAL_SOURCE_NOT_APPROVED');
    original=execFileSync('curl',['--fail','--location','--silent','--show-error',
      '--retry','3','--connect-timeout','15','--max-time','120',
      '--max-filesize','36000000','--',track.sourceDownloadUrl],
      {timeout:140000,maxBuffer:40*1024*1024});
    if(original.length<1500||original.length>36000000)
      throw Error('CC0_AUDIO_EXTERNAL_SOURCE_SIZE_INVALID');
    // Wikimedia 원본에 공개된 SHA-1도 비교하고 기존 SHA-256 고정 절차를 그대로 사용한다.
    if(track.sourcePublishedSha1 && crypto.createHash('sha1').update(original).digest('hex')!==track.sourcePublishedSha1)
      throw Error('CC0_AUDIO_PUBLISHED_SOURCE_HASH_MISMATCH');
    const originalHash=crypto.createHash('sha256').update(original).digest('hex');
    if(track.sourceSha256&&track.sourceSha256!==originalHash)
      throw Error('CC0_AUDIO_EXTERNAL_SOURCE_HASH_MISMATCH');
    if(!track.sourceSha256){
      if(process.env.AUDIO_CC0_PREFLIGHT!=='1')
        throw Error('CC0_AUDIO_EXTERNAL_SOURCE_HASH_NOT_LOCKED');
      track.sourceSha256=originalHash;
    }
    sourceEvidence={sourceDownloadUrl:track.sourceDownloadUrl,sourceSha256:originalHash,
      sourceLicenseCheckedOn:track.sourceLicenseCheckedOn};
  }else{
    if(!track.sourceFile?.startsWith(cc0Base)||!/^[a-f0-9]{40}$/.test(String(track.sourceGitBlobSha1||'')))
      throw Error('CC0_AUDIO_ORIGINAL_METADATA_INVALID');
    const relative=track.sourceFile.slice(cc0Base.length);
    const approved=cc0Manifest.assets.find(x=>x.path===relative);
    if(!approved||approved.license!=='CC0-1.0'||approved.sourceUrl!==track.sourceUrl
      ||approved.gitBlobSha1!==track.sourceGitBlobSha1)throw Error('CC0_AUDIO_LICENSE_EVIDENCE_INVALID');
    original=fs.readFileSync(track.sourceFile);
    const gitBlob=crypto.createHash('sha1').update(Buffer.from('blob '+original.length+'\0')).update(original).digest('hex');
    if(gitBlob!==track.sourceGitBlobSha1)throw Error('CC0_AUDIO_SOURCE_HASH_MISMATCH');
    sourceEvidence={sourceGitBlobSha1:gitBlob};
  }

  const originalSha256=crypto.createHash('sha256').update(original).digest('hex');
  const output=dir+'/'+track.file;
  fs.mkdirSync(dir+'/out',{recursive:true});
  // 길이가 긴 MP3/WAV 원본을 pipe:0으로 잘라 읽으면 ffmpeg 조기 종료 시 EPIPE가 난다.
  // 단일 책임 함수에서 임시 원본 파일 입력으로 변환한 다음 즉시 정리한다.
  if(track.legacyConversion===true && !track.maxSeconds){
    // 이미 운영 중인 21개 CC0 원본은 기존 인코딩을 유지해 ID와 바이너리를 바꾸지 않는다.
    execFileSync('ffmpeg',['-nostdin','-y','-loglevel','error','-i','pipe:0',
      '-vn','-ac','1','-ar','32000','-af',track.editFilter,'-c:a','libvorbis','-q:a','3',output],
      {input:original,timeout:120000,maxBuffer:8*1024*1024});
  }else{
    // 신규 긴 음악만 임시 파일로 읽어 -t 범위 내 변환하며 원본은 작업 직후 삭제한다.
    const tmpDir=fs.mkdtempSync(path.join(os.tmpdir(),'mare-audio-'));
    const tmpSource=path.join(tmpDir,'original.audio');
    try{
      fs.writeFileSync(tmpSource,original);
      execFileSync('ffmpeg',['-nostdin','-y','-loglevel','error','-i',tmpSource,
        '-vn','-t',String(track.maxSeconds||180),'-ac','1','-ar','32000','-af',track.editFilter,
        '-c:a','libvorbis','-q:a','3',output],
        {timeout:120000,maxBuffer:8*1024*1024});
    }finally{
      fs.rmSync(tmpDir,{recursive:true,force:true});
    }
  }
  if(!fs.existsSync(output)||fs.statSync(output).size<1500)
    throw Error('CC0_AUDIO_DERIVATIVE_TOO_SMALL');
  // 파생물과 부모 원본을 업로드 영수증에 함께 기록한다.
  console.log('AUDIO_CC0_SOURCE_VERIFIED '+track.name+' source_sha256='+originalSha256);
  return {sourceSha256:originalSha256,...sourceEvidence,license:'CC0-1.0',sourceUrl:track.sourceUrl};
}

// API 키 없이 원본 권리/해시/파생 음원의 디코더까지 검사하는 수동 검증 모드.
if(process.env.AUDIO_CC0_PREFLIGHT==='1'){
  const tracks=meta.tracks.filter(t=>t.license==='CC0-1.0'&&!recovered.has(t.name));
  let passed=0,unavailable=0;
  for(const t of tracks){
    try{
      const evidence=prepareVerifiedCC0(t);
      const file=dir+'/'+t.file;
      const info=JSON.parse(execFileSync('ffprobe',['-v','error','-show_entries',
        'format=duration,size','-of','json',file],{encoding:'utf8',timeout:15000}));
      const duration=Number(info.format?.duration);
      if(!Number.isFinite(duration)||duration<0.05||duration>180)
        throw Error('CC0_AUDIO_INVALID_DURATION:'+t.name);
      console.log('AUDIO_CC0_PREFLIGHT_PASS '+t.name+' duration='+duration.toFixed(2)
        +' original='+evidence.sourceSha256+' derived='
        +crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex'));
      passed++;
    }catch(e){
      // 신규 외부 다운로드 실패는 그 곡만 격리한다. 기존 검증곡/고정 해시 불일치는 즉시 중단.
      if(t.sourceDownloadUrl&&!t.sourceFile&&!t.sourceSha256){
        unavailable++;
        console.log('AUDIO_CC0_PREFLIGHT_UNAVAILABLE '+t.name+' '+String(e.message||e).slice(0,140));
        continue;
      }
      throw e;
    }
  }
  if(!passed)throw Error('AUDIO_CC0_PREFLIGHT_NO_VERIFIED_TRACKS');
  // 새 다운로드 원본 해시를 동일 manifest에 고정해 PR에 같이 보관한다.
  if(meta.tracks.some(t=>(t.sourceDownloadUrl&&!t.sourceFile&&t.sourceSha256)||t.source==='OWNER_ORIGINAL_COMPOSITION')){
    fs.writeFileSync(dir+'/manifest.json',JSON.stringify(meta,null,1)+'\n');
  }
  if(unavailable)console.log('AUDIO_CC0_PREFLIGHT_PARTIAL verified='+passed+' unavailable='+unavailable);
  else console.log('AUDIO_CC0_PREFLIGHT_OK '+passed);
  process.exit(0);
}
const key=String(process.env.ROBLOX_OPEN_CLOUD_API_KEY||'').trim();
const rawCookie=String(process.env.ROBLOX_ROBLOSECURITY||process.env.ROBLOX_SECURITY_COOKIE||'').trim();
if(!key)throw Error('ROBLOX_OPEN_CLOUD_API_KEY_MISSING');
const cookie=rawCookie.includes('.ROBLOSECURITY=')?rawCookie:(rawCookie?'.ROBLOSECURITY='+rawCookie+';':'');
let csrf='';
async function request(url,options={}){
  const authenticated=!!cookie&&url.startsWith('https://apis.roblox.com/');
  if(authenticated&&url.startsWith('https://apis.roblox.com/assets/v1/'))url=url.replace('/assets/v1/','/assets/user-auth/v1/');
  const headers={...(options.headers||{})};
  if(authenticated){delete headers['x-api-key'];headers.cookie=cookie;if(csrf)headers['x-csrf-token']=csrf;}
  let r=await fetch(url,{...options,headers,signal:AbortSignal.timeout(90000)});
  if(authenticated&&r.status===403&&r.headers.get('x-csrf-token')){
    csrf=r.headers.get('x-csrf-token');
    r=await fetch(url,{...options,headers:{...headers,'x-csrf-token':csrf},signal:AbortSignal.timeout(90000)});
  }
  const d=await r.json().catch(()=>({}));
  if(!r.ok)throw Error('ROBLOX_HTTP_'+r.status+':'+new URL(url).pathname+':'+String(d.code||d.message||'').slice(0,120));
  return d;
}

let creator=process.env.ROBLOX_CREATOR_USER_ID&&/^[1-9]\d*$/.test(process.env.ROBLOX_CREATOR_USER_ID)?{userId:process.env.ROBLOX_CREATOR_USER_ID}:null;
if(!creator&&cookie){
  const r=await fetch('https://develop.roblox.com/v1/universes/'+universeId,{headers:{cookie},signal:AbortSignal.timeout(30000)});
  const d=await r.json().catch(()=>({}));
  if(r.ok&&String(d.id)===universeId&&Number(d.creatorTargetId)>0&&['User','Group'].includes(d.creatorType))
    creator={[d.creatorType==='Group'?'groupId':'userId']:String(d.creatorTargetId)};
  console.log('AUDIO_OWNER_LOOKUP='+r.status+':'+(creator?'RESOLVED':'UNRESOLVED'));
}
if(!creator){
  const scope=await introspectRobloxApiKey({apiKey:key});
  const candidates=[];
  for(const row of scope.scopes){
    if(!/asset/i.test(row.name)||!(/write|create/i.test(row.name)||row.operations.some(x=>/write|create/i.test(x))))continue;
    for(const id of row.userIds)if(/^[1-9]\d*$/.test(id))candidates.push({userId:id});
    for(const id of row.groupIds)if(/^[1-9]\d*$/.test(id))candidates.push({groupId:id});
  }
  const unique=[...new Map(candidates.map(x=>[JSON.stringify(x),x])).values()];
  if(unique.length!==1)throw Error('AUDIO_CREATOR_NOT_RESOLVED');
  creator=unique[0];
}

let receipts={...preservedReceipts};
// 전체 재업로드는 아직 CC0로 교체되지 않은 기존 합성 음원까지 재생성하므로 차단한다.
if(process.env.AUDIO_FRESH==='1')console.log('AUDIO_FRESH_IGNORED_CC0_MIGRATION_SAFE_MODE');
const save=()=>fs.writeFileSync(receiptPath,JSON.stringify(receipts,null,1)+'\n');
const sleep=ms=>new Promise(r=>setTimeout(r,ms));
let failures=0;

for(const t of meta.tracks){
  // These IDs were already registered and granted; never create a duplicate for archival recovery.
  if(recovered.has(t.name)){
    console.log('AUDIO_REGISTERED_ARCHIVE_PENDING '+t.name+'='+recovered.get(t.name));
    continue;
  }
  try{
    const provenance=t.license==='CC0-1.0'?prepareVerifiedCC0(t):null;
    let bytes=fs.readFileSync(dir+'/'+t.file);
    let sha=crypto.createHash('sha256').update(bytes).digest('hex');
    let rec=receipts[t.name]||{};
    // 등록 성공 후 저장 실패한 실행의 기존 ID를 복구한다. 재발급하지 않는다.
    if(t.registeredAssetRecovery&&!rec.assetId){
      const recovery=t.registeredAssetRecovery;
      if(recovery.runId!==48922977536||!provenance||!/^[1-9][0-9]*$/.test(String(recovery.assetId)))
        throw Error('AUDIO_EXISTING_REGISTRATION_RECOVERY_INVALID:'+t.name);
      const assetId=String(recovery.assetId);
      const asset=await request('https://apis.roblox.com/assets/v1/assets/'+assetId+'?readMask=description%2CdisplayName',{headers:{'x-api-key':key}});
      const expectedPrefix='CC0 original derivative for Mare Essentia. '+t.sourceUrl+' sha256 ';
      const description=String(asset.description||'');
      const expected=description.startsWith(expectedPrefix)?description.slice(expectedPrefix.length):'';
      if(String(asset.assetId||assetId)!==assetId||!/^[a-f0-9]{64}$/.test(expected))
        throw Error('AUDIO_EXISTING_REGISTRATION_METADATA_MISMATCH:'+t.name);
      if(sha!==expected){
        const delivery=await request('https://apis.roblox.com/asset-delivery-api/v1/assetId/'+assetId,{headers:{'x-api-key':key}});
        const url=new URL(String(delivery.location||''));
        if(url.protocol!=='https:'||!/(^|\.)rbxcdn\.com$/.test(url.hostname))
          throw Error('AUDIO_EXISTING_REGISTRATION_DELIVERY_INVALID:'+t.name);
        const response=await fetch(url,{redirect:'error',signal:AbortSignal.timeout(90000)});
        if(!response.ok)throw Error('AUDIO_EXISTING_REGISTRATION_DOWNLOAD_FAILED:'+t.name);
        const restored=Buffer.from(await response.arrayBuffer());
        if(restored.length<1500||restored.length>12*1024*1024||restored.subarray(0,4).toString()!=='OggS'
          ||crypto.createHash('sha256').update(restored).digest('hex')!==expected)
          throw Error('AUDIO_EXISTING_REGISTRATION_BINARY_MISMATCH:'+t.name);
        bytes=restored;sha=expected;fs.writeFileSync(dir+'/'+t.file,bytes);
      }
      rec={sha256:sha,assetId,granted:false,...provenance};
      receipts[t.name]=rec;save();
      console.log('AUDIO_EXISTING_REGISTRATION_RECOVERED '+t.name+'='+assetId);
    }
    // 자체 합성 원본은 중앙 CC0 정책상 새로운 업로드 금지. 기존 유효한 연결은 보존.
    if(!provenance){
      if(rec.sha256!==sha||!rec.granted||!/^[1-9]\d*$/.test(String(rec.assetId)))
        throw Error('AUDIO_LEGACY_CC0_REPLACEMENT_REQUIRED');
      // [권한 재확인] 예전 영수증의 granted=true는 대상 Universe가 기록되지 않았다.
      // 자체 합성 원본은 재등록하지 않고 기존 ID에 현재 게임의 사용 권한만 다시 부여한다.
      console.log('AUDIO_LEGACY_PRESERVED '+t.name);
    }
    if(provenance&&!(rec.sha256===sha&&/^[1-9]\d*$/.test(String(rec.assetId)))){
      const form=new FormData();
      form.append('request',JSON.stringify({
        assetType:'Audio',displayName:('Mare '+t.label).slice(0,50),
        description:(t.source==='OWNER_ORIGINAL_COMPOSITION'
          ?'Original game owner composition; no third-party samples; sha256 '+sha
          :'CC0 original derivative for Mare Essentia. '+t.sourceUrl+' sha256 '+sha).slice(0,950),
        creationContext:{creator},
      }));
      form.append('fileContent',new Blob([bytes],{type:'audio/ogg'}),t.name+'.ogg');
      let op=await request('https://apis.roblox.com/assets/v1/assets',{method:'POST',headers:{'x-api-key':key},body:form});
      if(!/^operations\/[a-zA-Z0-9-]+$/.test(String(op.path||'')))throw Error('AUDIO_OPERATION_INVALID');
      const operationPath=op.path,deadline=Date.now()+300000;
      while(!op.done&&Date.now()<deadline){
        await sleep(3000);
        op=await request('https://apis.roblox.com/assets/v1/'+operationPath,{headers:{'x-api-key':key}});
      }
      const assetId=String(op.response?.assetId||'');
      if(!op.done||op.error||!/^[1-9]\d*$/.test(assetId))throw Error('AUDIO_UPLOAD_FAILED:'+String(op.error?.message||'').slice(0,120));
      rec={sha256:sha,assetId,granted:false,...provenance};
      receipts[t.name]=rec;save();
      console.log('AUDIO_UPLOADED '+t.name+'='+assetId);
      await sleep(2500);
    }
    // [실제 게임 사용 권한] 무조건 granted=true였던 과거 영수증은 어느 Universe였는지 알 수 없다.
    // 현재 대상이 명시된 영수증만 신뢰한다. 이미 권한이 있으면 Roblox의 AlreadyHasAccess도 성공으로 확인한다.
    if(rec.granted!==true||rec.grantedUniverseId!==universeId){
      const grant=await request('https://apis.roblox.com/asset-permissions-api/v1/assets/permissions',{
        method:'PATCH',headers:{'x-api-key':key,'content-type':'application/json'},
        body:JSON.stringify({subjectType:'Universe',subjectId:universeId,action:'Use',
          requests:[{assetId:Number(rec.assetId),grantToDependencies:true}]}),
      });
      const ok=Array.isArray(grant.successAssetIds)&&grant.successAssetIds.some(id=>String(id)===String(rec.assetId))
        &&(!Array.isArray(grant.errors)||grant.errors.length===0);
      const already=Array.isArray(grant.errors)&&grant.errors.length===1
        &&String(grant.errors[0].assetId)===String(rec.assetId)&&grant.errors[0].code==='AlreadyHasAccess';
      if(!ok&&!already)throw Error('AUDIO_LIVE_UNIVERSE_GRANT_UNVERIFIED:'+t.name+':'+JSON.stringify(grant.errors||[]).slice(0,160));
      rec.granted=true;rec.grantedUniverseId=universeId;receipts[t.name]=rec;save();
      console.log('AUDIO_GRANTED_LIVE '+t.name+' universe='+universeId+(already?' already':''));
      // 등록 권한 API는 분당 제한이 있으므로 모바일 게임의 새 사운드 업로드와 충돌하지 않는다.
      await sleep(800);
    }
    if(provenance)Object.assign(rec,provenance);
    receipts[t.name]=rec;save();
  }catch(e){
    failures++;
    const reason=String(e.message||e);
    console.log('AUDIO_FAILED '+t.name+' '+reason.slice(0,200));
    // 이미 발급된 음원이 복구되지 않으면 후속 등록도 중지하여 장부 누락과 중복 발급을 방지한다.
    if(t.registeredAssetRecovery&&!receipts[t.name]?.granted)break;
    // 무료 한도/계정 제한이면 다음 곡의 신규 발급도 중지한다. 유료 결제나 다른 계정으로 우회하지 않는다.
    if(/ROBLOX_HTTP_(?:429|402|403):|quota|upload limit|payment required|moderated/i.test(reason)){
      console.log('AUDIO_REGISTRATION_DEFERRED_FREE_LIMIT_OR_PERMISSION');
      break;
    }
  }
}
const lines=meta.tracks.filter(t=>(receipts[t.name]?.granted===true&&receipts[t.name]?.grantedUniverseId===universeId
  &&/^[1-9]\d*$/.test(String(receipts[t.name]?.assetId||'')))||recovered.has(t.name))
  .map(t=>' '+t.name+'="rbxassetid://'+(receipts[t.name]?.assetId||recovered.get(t.name))+'",');
fs.writeFileSync(idsPath,
  '-- 업로드 워크플로(mare-audio-upload)가 기록한 음악·효과음 ID. 등록과 권한 승인이 끝난 것만 들어간다. 없으면 소리 없이 지나간다.\nreturn {\n'+lines.join('\n')+'\n}\n');
console.log('AUDIO_IDS_WRITTEN count='+lines.length+' live_universe='+universeId+' failures='+failures);
if(lines.length!==meta.tracks.length)throw Error('AUDIO_LIVE_UNIVERSE_GRANTS_INCOMPLETE:'+lines.length+'/'+meta.tracks.length);
// 일부 음원/권한 실패를 성공으로 숨기지 않는다. 이미 승인된 ID와 영수증은 복구용으로 보존.
if(failures>0)process.exitCode=1;
