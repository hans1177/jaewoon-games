#!/usr/bin/env node
// 파일명: tools/vibe-cc0-fetch.mjs
// 자산 부족 시 CC0 자동 확보. 오너 규칙(레지스트리 externalSources의 prefetchAllowed:false / speculativeDownloadAllowed:false /
// automaticAcquisitionWhenSelected:true)을 따른다: 미리 쌓지 않고, '부족한 분야'가 선택됐을 때만, 레지스트리에 CC0로 검증된 출처에서만 받는다.
// 검증된 다운로드는 기존 연습용 원본 승인 장부에 자동 기록한다. 실제 게임 등록·시각·런타임 승격은 별도.
// 사용: node tools/vibe-cc0-fetch.mjs --dir <라이브러리> [--family PROP] [--max 2] [--execute]
//   --source <등록 출처 ID>: 명시적으로 선택한 부족 원본만 확보한다. --execute 없으면 계획만 출력한다.
// 받는 방법: GitHub 저장소 → git clone --depth 1 / downloadUrl(https) → zip / 그 외(itch.io·kenney.nl 등 링크 불안정) → MANUAL: zip을 _inbox 에 넣고 ingest
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import https from 'node:https';
import dns from 'node:dns';
import {BlockList,isIP} from 'node:net';
import {Readable} from 'node:stream';
import {spawnSync} from 'node:child_process';
import {pathToFileURL,fileURLToPath} from 'node:url';
import {libraryDir,scanLibrary,checkLicense,ownedSourceIds,approvedLibraryParents,extractZipSafe,hasOtherTerms,approvePack} from './vibe-cc0-library.mjs';

const here=path.dirname(fileURLToPath(import.meta.url));
const isCc0=l=>/^CC0(?:-1\.0)?$/i.test(String(l||''));
const acquisitionFamilies=new Set(['CHARACTER','CREATURE','PROP','BUILDING','ENVIRONMENT','UI','MATERIAL','MOTION','AUDIO','VFX','WEAPON','SKILL','RIG','ANIMATION']);
const artworkCategory=/^(?:ART|ARTWORK|ORIGINAL_ART|CONCEPT_ART|CARD_ART|CARD_ARTWORK|ILLUSTRATION|PORTRAIT|KEY_ART|SPLASH_ART)$/i;
const artworkId=/(?:^|[-_ ])(?:card[-_ ]?art(?:work)?|concept[-_ ]?art|original[-_ ]?art|illustration|portrait|key[-_ ]?art|splash[-_ ]?art)(?:$|[-_ ])/i;

// 분야별 현재 보유 수: 레지스트리의 CC0 에셋(실제 소스 파일 있는 것) + 오너가 승인한 라이브러리 모델
export function countByFamily(registry,repoRoot,libDir){
  const n={};
  for(const a of registry.assets||[]){
    if(!isCc0(a.license)||a.securityBlocked||a.quarantined||a.gameUseForbidden)continue;
    const has=(a.sourceFiles||[]).some(f=>fs.existsSync(path.join(repoRoot,f)));
    if(!has)continue;
    const k=String(a.family||a.category||'?').toUpperCase();n[k]=(n[k]||0)+1;
  }
  for(const p of approvedLibraryParents(libDir||'',{includeSupportingAssets:true})){const k=String(p.family).toUpperCase();n[k]=(n[k]||0)+1}
  return n;
}
export function shortages(counts,minPerFamily){
  return Object.entries(minPerFamily).map(([family,min])=>({family,min,have:counts[family]||0,missing:Math.max(0,min-(counts[family]||0))})).filter(x=>x.missing>0).sort((a,b)=>b.missing-a.missing);
}

// 후보 출처: CC0 검증됨 + 자동 확보 허용 + 미리받기 금지 규칙 준수 + 해당 분야 + 아직 라이브러리에 없음
export function candidateSources(registry,family,have=new Set()){
  return (registry.externalSources||[]).filter(s=>
    acquisitionFamilies.has(String(s.category||'').toUpperCase())&&!artworkId.test(String(s.id||''))&&![s.category,...(Array.isArray(s.categories)?s.categories:[])].some(c=>artworkCategory.test(String(c||'')))
    &&isCc0(s.license)&&s.automaticAcquisitionWhenSelected===true&&s.prefetchAllowed===false&&s.speculativeDownloadAllowed===false
    &&String(s.category||'').toUpperCase()===family.toUpperCase()&&/^https:\/\//.test(s.licenseEvidenceUrl||'')&&!have.has(s.id)&&!String(s.id).startsWith('acquired-'));
}
export function methodFor(src,{allowLocal=false}={}){
  const u=String(src.sourceUrl||'');
  if(src.mareGitPack||/^https:\/\/github\.com\/[^/]+\/[^/]+\/?$/.test(u)||(allowLocal&&src.localGitPath))return 'git';
  if(/^https:\/\/.+\.zip(\?.*)?$/i.test(String(src.downloadUrl||''))||(allowLocal&&/^http:\/\/127\.0\.0\.1:\d+\/.+\.zip$/.test(String(src.downloadUrl||''))))return 'zip';
  if(/^https:\/\/[^?#]+\.glb(?:\?[^#]*)?$/i.test(String(src.downloadUrl||''))||(allowLocal&&/^http:\/\/127\.0\.0\.1:\d+\/[^?#]+\.glb$/.test(String(src.downloadUrl||''))))return 'glb';
  return 'manual';
}

export async function acquire(src,libDir,{allowLocal=false,maxBytes=500*1024*1024}={}){
  if(!/^[a-z0-9][a-z0-9_-]*$/i.test(String(src.id||''))||!candidateSources({externalSources:[src]},String(src.category||'')).length)return {id:src.id,status:'SOURCE_POLICY_REJECTED'};
  const method=methodFor(src,{allowLocal}),dest=path.join(libDir,src.id);
  let sourceFileEvidence={},attempts=0,downloadFinalHost=null,downloadRedirectCount=0,activeDownloadUrl=src.downloadUrl,usingMirror=false;
  // 보류 GLB는 중앙에 실제 원본 해시가 고정된 뒤 동일 파일을 재검증한다. 다시 내려받거나 기존 파일을 덮지 않는다.
  let retained=null;
  if(fs.existsSync(dest)){
    if(method!=='glb'||!/^[a-f0-9]{64}$/i.test(src.downloadSha256||''))return {id:src.id,status:'SKIPPED_EXISTS'};
    try{
      const file=path.join(dest,'original.glb'),proofPath=path.join(dest,'provenance.json');
      const root=fs.realpathSync(libDir);
      if(!fs.lstatSync(dest).isDirectory()||!fs.realpathSync(dest).startsWith(root+path.sep)||!fs.lstatSync(file).isFile()||!fs.lstatSync(proofPath).isFile()||
        fs.readdirSync(dest).some(n=>!['original.glb','provenance.json'].includes(n)))return {id:src.id,status:'SKIPPED_EXISTS'};
      const proof=JSON.parse(fs.readFileSync(proofPath,'utf8'));
      if(proof.approved!==false||proof.acquiredBy!=='vibe-cc0-fetch'||proof.sourceId!==src.id||proof.sourceUrl!==src.sourceUrl||
        proof.licenseEvidenceUrl!==src.licenseEvidenceUrl||proof.downloadUrl!==src.downloadUrl||!isCc0(proof.license)||proof.sourceFile!=='original.glb')
        return {id:src.id,status:'SKIPPED_EXISTS'};
      const bytes=fs.statSync(file).size;
      if(bytes>Math.min(maxBytes,20*1024*1024))return {id:src.id,status:'DOWNLOAD_TOO_LARGE'};
      const buf=fs.readFileSync(file),digest=crypto.createHash('sha256').update(buf).digest('hex');
      if(digest!==src.downloadSha256.toLowerCase()||digest!==proof.sourceSha256||buf.length!==proof.sourceBytes)
        return {id:src.id,status:'HASH_MISMATCH'};
      retained={buf,proof};
    }catch{return {id:src.id,status:'RETAINED_SOURCE_EVIDENCE_INVALID'};}
  }
  if(method==='manual')return {id:src.id,status:'MANUAL_DOWNLOAD_REQUIRED',hint:`${src.sourceUrl} 에서 zip을 받아 ${path.join(libDir,'_inbox')} 에 넣고: node tools/vibe-cc0-library.mjs ingest --source ${src.id}`};
  fs.mkdirSync(libDir,{recursive:true});
  if(method==='git'){
    const scoped=src.mareGitPack;
    if(scoped&&(src.id!=='kenney-impact-sounds'||src.category!=='AUDIO'||src.sourceUrl!=='https://kenney.nl/assets/impact-sounds'||
      !/^https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/.test(scoped.url||'')||!/^[a-f0-9]{40}$/.test(scoped.commit||'')||
      scoped.prefix!=='assets/kenney/impact-sounds/Audio/'||scoped.licensePath!=='LICENSES/kenney-impact-sounds-license.txt'||
      !Number.isSafeInteger(scoped.count)||scoped.count<1||scoped.count>130||!Number.isSafeInteger(scoped.bytes)||scoped.bytes<1||scoped.bytes>Math.min(maxBytes,20*1024*1024)))
      return {id:src.id,status:'SOURCE_POLICY_REJECTED'};
    const url=allowLocal&&src.localGitPath?src.localGitPath:(scoped?scoped.url:src.sourceUrl);
    let r;
    for(attempts=1;attempts<=3;attempts++){
      const gitOptions={encoding:'utf8',timeout:180000,env:{...process.env,GIT_TERMINAL_PROMPT:'0'}};
      if(scoped){
        // 고정 커밋만 가져오며 외부 파일 또는 실행 코드는 체크아웃하지 않는다.
        r=spawnSync('git',['init','-q',dest],gitOptions);
        if(r.status===0)r=spawnSync('git',['-C',dest,'-c','fetch.fsckObjects=true','fetch','--depth=1','--no-tags',url,scoped.commit],gitOptions);
      }else r=spawnSync('git',['clone','--depth','1',url,dest],gitOptions);
      if(r.status===0)break;
      fs.rmSync(dest,{recursive:true,force:true});
      const detail=String(r.error?.code||'')+' '+String(r.stderr||'');
      const transient=/ETIMEDOUT|timed out|could not resolve host|failed to connect|connection (?:reset|closed)|early EOF|HTTP (?:429|5\d\d)|RPC failed/i.test(detail)&&!/certificate|SSL certificate|authentication|permission denied/i.test(detail);
      if(!transient||attempts===3)return {id:src.id,status:'DOWNLOAD_FAILED',attempts,error:detail.slice(0,200)};
      await new Promise(resolve=>setTimeout(resolve,500*2**(attempts-1)));
    }
    const rev=spawnSync('git',['-C',dest,'rev-parse',scoped?'FETCH_HEAD':'HEAD'],{encoding:'utf8',timeout:15000});
    const commit=String(rev.stdout||'').trim();
    if(rev.status!==0||!/^([a-f0-9]{40}|[a-f0-9]{64})$/.test(commit)){
      fs.rmSync(dest,{recursive:true,force:true});return {id:src.id,status:'SOURCE_REVISION_UNVERIFIED'};
    }
    sourceFileEvidence={sourceGitCommit:commit,visualQualityApproved:false,runtimeVerified:false};
    if(scoped){
      try{
        if(commit!==scoped.commit)throw new Error('PINNED_SOURCE_REVISION_MISMATCH');
        const tree=spawnSync('git',['-C',dest,'ls-tree','-r','-l','-z',commit,'--',scoped.prefix,scoped.licensePath],{encoding:'utf8',timeout:15000,maxBuffer:1024*1024});
        if(tree.status!==0)throw new Error('SOURCE_TREE_UNVERIFIED');
        const rows=tree.stdout.split('\0').filter(Boolean).map(line=>/^100644 blob ([a-f0-9]{40}) +([0-9]+)\t([^\r\n]+)$/.exec(line));
        if(rows.some(row=>!row))throw new Error('UNSAFE_SOURCE_TREE');
        const license=rows.filter(row=>row[3]===scoped.licensePath),audio=rows.filter(row=>row[3].startsWith(scoped.prefix));
        const names=audio.map(row=>row[3].slice(scoped.prefix.length));
        if(license.length!==1||+license[0][2]<1||+license[0][2]>20000||audio.length!==scoped.count||rows.length!==audio.length+1||
          audio.reduce((n,row)=>n+Number(row[2]),0)!==scoped.bytes||names.some(n=>!/^[-A-Za-z0-9_]+\.ogg$/.test(n))||new Set(names.map(n=>n.toLowerCase())).size!==names.length)
          throw new Error('SOURCE_TREE_EVIDENCE_MISMATCH');
        fs.mkdirSync(path.join(dest,'Audio'));
        for(const row of [...license,...audio]){
          const size=Number(row[2]),isLicense=row===license[0];
          if(!Number.isSafeInteger(size)||size<1||size>maxBytes)throw new Error('SOURCE_BLOB_SIZE_REJECTED');
          const blob=spawnSync('git',['-C',dest,'cat-file','blob',row[1]],{timeout:15000,maxBuffer:size+1024});
          const data=blob.stdout;
          if(blob.status!==0||data.length!==size||crypto.createHash('sha1').update('blob '+size+'\0').update(data).digest('hex')!==row[1]||(!isLicense&&data.toString('ascii',0,4)!=='OggS'))
            throw new Error('SOURCE_BLOB_EVIDENCE_MISMATCH');
          if(isLicense&&(!/CC0|Creative Commons Zero/i.test(data.toString('utf8'))||hasOtherTerms(data.toString('utf8'))))throw new Error('SOURCE_LICENSE_MISMATCH');
          fs.writeFileSync(isLicense?path.join(dest,'LICENSE.txt'):path.join(dest,'Audio',row[3].slice(scoped.prefix.length)),data,{flag:'wx'});
        }
        sourceFileEvidence={...sourceFileEvidence,sourceGitUrl:scoped.url,sourceGitSubtree:scoped.prefix,sourceLicensePath:scoped.licensePath,sourceBytes:scoped.bytes,sourceFileCount:scoped.count};
      }catch(e){fs.rmSync(dest,{recursive:true,force:true});return {id:src.id,status:'SOURCE_GIT_PACK_REJECTED',error:String(e.message).slice(0,160)}}
    }
    fs.rmSync(path.join(dest,'.git'),{recursive:true,force:true});
  }else{
    // ZIP과 GLB의 실제 바이트 확보는 같은 제한·실패 판정으로 처리한다.
    // 승인된 보관 원본이 있으면 우선 재사용하며, 손상된 원본은 다른 다운로드로 우회하지 않는다.
    const limit=method==='glb'?Math.min(maxBytes,20*1024*1024):maxBytes;
    const tmpZip=path.join(libDir,`.dl-${src.id}.zip`);
    try{
      let buf,size;
      if(retained){buf=retained.buf;size=buf.length;}
      else if(method==='zip'&&src.mareSharedArchive){
        if(!fs.existsSync(src.mareSharedArchive.path))return {id:src.id,status:'ARCHIVE_EVIDENCE_MISMATCH'};
        const archive=src.mareSharedArchive,stat=fs.lstatSync(archive.path);
        if(!stat.isFile()||stat.isSymbolicLink()||stat.size!==archive.bytes)return {id:src.id,status:'ARCHIVE_EVIDENCE_MISMATCH'};
        if(stat.size>limit)return {id:src.id,status:'DOWNLOAD_TOO_LARGE'};
        buf=fs.readFileSync(archive.path);size=buf.length;
      }else{
        for(attempts=1;attempts<=3;attempts++){
          let error,transient=false;
          try{
            const signal=AbortSignal.timeout(method==='glb'?60000:120000);
            let res;
            if(method==='zip'&&src.mareOfficialPack){
              // 공식 원본 주소에서 위임한 공개 HTTPS 다운로드 이동을 최대 10회 허용.
              // 매 연결의 실제 DNS 응답을 검증하고 그 IP에 연결한다. TLS 인증서 검증은 기본값 유지.
              const origin=new URL(activeDownloadUrl);
              const packPath=/^\/media\/pages\/assets\/([a-z0-9-]+)\/[a-f0-9]+-[0-9]+\/(kenney_[a-z0-9_.-]+\.zip)$/;
              const localTest=allowLocal&&origin.protocol==='http:'&&origin.hostname==='127.0.0.1';
              const mirrorAllowed=usingMirror&&/^[a-f0-9]{64}$/.test(src.downloadSha256||'')&&(localTest?new URL(src.downloadUrl).origin===origin.origin:origin.protocol==='https:'&&origin.host==='github.com'&&/^\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+\/releases\/download\/[A-Za-z0-9_.-]+\/kenney_[a-z0-9_.-]+\.zip$/.test(origin.pathname));
              if((!mirrorAllowed&&(!packPath.test(origin.pathname)||(!localTest&&(origin.protocol!=='https:'||origin.host!=='kenney.nl'))))||origin.username||origin.password||origin.search||origin.hash)
                return {id:src.id,status:'DOWNLOAD_FAILED',attempts,error:'OFFICIAL_PACK_URL_REJECTED'};
              const blocked=new BlockList();
              for(const [ip,bits] of [['0.0.0.0',8],['10.0.0.0',8],['100.64.0.0',10],['127.0.0.0',8],['169.254.0.0',16],['172.16.0.0',12],['192.0.0.0',24],['192.0.2.0',24],['192.88.99.0',24],['192.168.0.0',16],['198.18.0.0',15],['198.51.100.0',24],['203.0.113.0',24],['224.0.0.0',4],['240.0.0.0',4],['168.63.129.16',32]])blocked.addSubnet(ip,bits,'ipv4');
              let current=origin;
              for(let hops=0;;hops++){
                if(localTest){
                  res=await fetch(current,{redirect:'manual',signal});
                }else{
                  // 전용 프록시/쿠키/인증 헤더 없이 검증한 IPv4로만 직접 연결한다.
                  const incoming=await new Promise((resolve,reject)=>{
                    const request=https.get(current,{signal,agent:false,family:4,autoSelectFamily:false,
                      lookup(host,options,callback){
                        dns.lookup(host,{family:4,all:true},(err,addresses)=>{
                          if(err)return callback(err);
                          if(!addresses.length||addresses.some(x=>blocked.check(x.address,'ipv4')))
                            return callback(Object.assign(new Error('non-public network destination'),{code:'REDIRECT_NETWORK_REJECTED'}));
                          if(options.all)return callback(null,addresses);
                          callback(null,addresses[0].address,4);
                        });
                      }
                    },resolve);
                    request.on('error',reject);
                  });
                  const status=incoming.statusCode;
                  const headers=new Headers();
                  for(let i=0;i<incoming.rawHeaders.length;i+=2)headers.append(incoming.rawHeaders[i],incoming.rawHeaders[i+1]);
                  const noBody=[204,205,304].includes(status);
                  if(noBody)incoming.resume();
                  res=new Response(noBody?null:Readable.toWeb(incoming),{status,headers});
                }
                if(![301,302,303,307,308].includes(res.status)){downloadFinalHost=current.host;downloadRedirectCount=hops;break}
                const status=res.status,location=res.headers.get('location');
                await res.body?.cancel();
                if(hops>=10)return {id:src.id,status:'DOWNLOAD_FAILED',attempts,error:'REDIRECT_LIMIT HTTP '+status};
                let next;
                try{if(location)next=new URL(location,current)}catch{}
                const host=next?.hostname||'';
                const reason=!next?'INVALID_LOCATION':next.username||next.password?'CREDENTIALS':localTest?(next.origin!==origin.origin?'ORIGIN':null):
                  next.protocol!=='https:'||next.port?'PROTOCOL_OR_PORT':isIP(host.replace(/^\[|\]$/g,''))||!host.includes('.')||/(?:^|\.)(?:localhost|local|internal|home|lan|onion|invalid|test)(?:\.|$)/i.test(host)?'NON_PUBLIC_HOST':null;
                if(reason){
                  console.log('VIBE_CC0_REDIRECT_REJECTED '+JSON.stringify({id:src.id,status,hop:hops+1,host,reason}));
                  return {id:src.id,status:'DOWNLOAD_FAILED',attempts,error:'REDIRECT_TARGET_REJECTED HTTP '+status+' '+reason};
                }
                console.log('VIBE_CC0_OFFICIAL_REDIRECT '+JSON.stringify({id:src.id,status,hop:hops+1,host}));
                next.hash='';
                current=next;
              }
            }else{
              res=await fetch(src.downloadUrl,{redirect:method==='glb'?'error':'follow',signal});
            }
            if(!res.ok){
              await res.body?.cancel();
              error='HTTP '+res.status;
              transient=[408,425,429,500,502,503,504].includes(res.status);
            }else{
              if(Number(res.headers.get('content-length'))>limit){await res.body?.cancel();return {id:src.id,status:'DOWNLOAD_TOO_LARGE',attempts}}
              const chunks=[];size=0;
              for await(const chunk of res.body){size+=chunk.length;if(size>limit)return {id:src.id,status:'DOWNLOAD_TOO_LARGE',attempts};chunks.push(Buffer.from(chunk))}
              buf=Buffer.concat(chunks,size);
              if(size>0){
                if(method==='zip'&&src.mareOfficialPack&&(size<4||buf.readUInt32LE(0)!==0x04034b50)){
                  // 등록된 동일 원본의 해시 고정 미러만 사용. 오류 HTML을 자산으로 인정하지 않는다.
                  if(!usingMirror&&attempts<3&&src.mareMirrorZip&&/^[a-f0-9]{64}$/.test(src.downloadSha256||'')){
                    activeDownloadUrl=src.mareMirrorZip;usingMirror=true;buf=null;size=0;
                    console.log('VIBE_CC0_VERIFIED_MIRROR '+JSON.stringify({id:src.id,reason:'OFFICIAL_ZIP_RESPONSE_INVALID'}));
                    continue;
                  }
                  return {id:src.id,status:'DOWNLOAD_FAILED',attempts,error:'OFFICIAL_ZIP_RESPONSE_INVALID HTTP '+res.status};
                }
                break;
              }
              error='EMPTY_RESPONSE';transient=true;
            }
          }catch(e){
            const cause=e.cause?.code||e.code||e.name||'UNKNOWN';
            const detail=String(e.cause?.message||'');
            const kind=/redirect/i.test(detail)?'REDIRECT':/certificate|TLS|SSL/i.test(detail)?'TLS':/getaddrinfo|ENOTFOUND|EAI_AGAIN/i.test(detail)?'DNS':/connect|socket/i.test(detail)?'CONNECTION':null;
            error=(String(cause)+(kind?' ['+kind+']':'')+': '+String(e.message)).slice(0,200);
            transient=!/CERT|TLS|SSL|REDIRECT/i.test(String(cause)+' '+String(e.cause?.message||''))&&
              (e instanceof TypeError||e.name==='TimeoutError'||e.name==='AbortError');
          }
          if(!transient||attempts===3)return {id:src.id,status:'DOWNLOAD_FAILED',attempts,error};
          await new Promise(resolve=>setTimeout(resolve,500*2**(attempts-1)));
        }
      }
      const digest=crypto.createHash('sha256').update(buf).digest('hex');
      if(src.downloadSha256&&digest!==String(src.downloadSha256).toLowerCase())return {id:src.id,status:'HASH_MISMATCH'};
      sourceFileEvidence={downloadUrl:activeDownloadUrl,...(usingMirror?{officialDownloadUrl:src.downloadUrl,mirrorUsed:true}:{}),sourceSha256:digest,sourceBytes:size,visualQualityApproved:false,runtimeVerified:false,...(downloadFinalHost?{downloadFinalHost,downloadRedirectCount}:{}),...(src.mareSharedArchive?{sharedArchive:src.mareSharedArchive.sourcePath}:{})};
      if(method==='glb'){
        if(size<20||buf.toString('ascii',0,4)!=='glTF'||buf.readUInt32LE(4)!==2||buf.readUInt32LE(8)!==size)return {id:src.id,status:'INVALID_GLB'};
        let offset=12,doc=null,binLength=0,binSeen=false;
        while(offset<size){
          if(offset+8>size)return {id:src.id,status:'INVALID_GLB'};
          const length=buf.readUInt32LE(offset),type=buf.readUInt32LE(offset+4);
          const start=offset+8;
          if(length%4||start+length>size)return {id:src.id,status:'INVALID_GLB'};
          if(offset===12&&type===0x4e4f534a)doc=JSON.parse(buf.toString('utf8',start,start+length));
          else if(type===0x004e4942&&!binSeen){binLength=length;binSeen=true}
          else return {id:src.id,status:'INVALID_GLB'};
          offset=start+length;
        }
        if(!doc||doc.asset?.version!=='2.0'||!Array.isArray(doc.meshes)||!doc.meshes.length||
            !Array.isArray(doc.buffers)||doc.buffers.length!==1||doc.buffers[0].uri!==undefined||
            !Number.isSafeInteger(doc.buffers[0].byteLength)||doc.buffers[0].byteLength<=0||
            doc.buffers[0].byteLength>binLength||binLength-doc.buffers[0].byteLength>3||
            (doc.images||[]).some(x=>x.uri!==undefined||!Number.isSafeInteger(x.bufferView)))
          return {id:src.id,status:'INVALID_OR_EXTERNAL_GLB'};
        if(!retained){fs.mkdirSync(dest);fs.writeFileSync(path.join(dest,'original.glb'),buf,{flag:'wx'});}
        sourceFileEvidence.sourceFile='original.glb';
      }else{
        fs.writeFileSync(tmpZip,buf,{flag:'wx'});
        fs.mkdirSync(dest,{recursive:true});
        const r=extractZipSafe(tmpZip,dest);
        if(r.status!==0){fs.rmSync(dest,{recursive:true,force:true});return {id:src.id,status:'EXTRACT_FAILED',error:String(r.stderr).slice(0,160)}}
      }
    }catch(e){if(!retained)fs.rmSync(dest,{recursive:true,force:true});return {id:src.id,status:'DOWNLOAD_FAILED',attempts,error:String(e.message).slice(0,160)}}
    finally{if(method==='zip')fs.rmSync(tmpZip,{force:true})}
  }
  // 원본 파일의 실제 조건을 검증한다. 등록된 공급처 표기만으로 다른 권리나 로컬 변조를 덮지 않는다.
  const licenseTexts=[],pending=[dest];
  while(pending.length){
    const parent=pending.pop();
    for(const entry of fs.readdirSync(parent,{withFileTypes:true})){
      // 다운로드한 팩의 경로 밖을 읽거나 승인하지 않는다.
      const file=path.join(parent,entry.name);
      if(entry.isSymbolicLink()){
        fs.rmSync(dest,{recursive:true,force:true});return {id:src.id,status:'REJECTED_UNSAFE_PACK'};
      }
      if(entry.isDirectory()){pending.push(file);continue;}
      if(entry.isFile()&&/^(licen[sc]e|copying)(?:[._-]|$)/i.test(entry.name))
        licenseTexts.push(fs.readFileSync(file,'utf8').slice(0,20000));
    }
  }
  if(licenseTexts.some(hasOtherTerms)){
    fs.rmSync(dest,{recursive:true,force:true});return {id:src.id,status:'REJECTED_LICENSE_MISMATCH'};
  }
  const pinned=typeof src.downloadSha256==='string'&&/^[a-f0-9]{64}$/i.test(src.downloadSha256)&&
    sourceFileEvidence.sourceSha256===src.downloadSha256.toLowerCase();
  const actualCc0=licenseTexts.some(t=>/CC0|Creative Commons Zero|public domain dedication/i.test(t));
  const sourceVerified=pinned||(actualCc0&&(Boolean(sourceFileEvidence.sourceGitCommit)||Boolean(sourceFileEvidence.sourceSha256)));
  const proof={license:'CC0',sourceId:src.id,sourceUrl:src.sourceUrl,licenseEvidenceUrl:src.licenseEvidenceUrl,family:String(src.category||'PROP').toUpperCase(),acquiredAt:retained?.proof.acquiredAt||new Date().toISOString(),acquiredBy:'vibe-cc0-fetch',approved:false,...sourceFileEvidence,...(src.aiGenerated===true?{aiGenerated:true,author:src.creator,commercialUseAllowed:src.commercialUseAllowed===true,redistributionAllowed:src.rawRedistributionAllowed===true}:{}),visualQualityApproved:false,runtimeVerified:false};
  const proofPath=path.join(dest,'provenance.json');
  fs.writeFileSync(proofPath,JSON.stringify(proof,null,1));
  if(!sourceVerified)return {id:src.id,status:'ACQUIRED_SOURCE_EVIDENCE_REQUIRED',pack:src.id,...sourceFileEvidence};
  const pack=scanLibrary(libDir).packs.find(p=>p.name===src.id);
  if(!pack?.licenseOk||!pack.files.length||pack.files.some(x=>x.bytes<=0))
    return {id:src.id,status:'ACQUIRED_SOURCE_EVIDENCE_REQUIRED',pack:src.id};
  // 기존 승인 장부에 파일별 해시를 고정한다. 이는 원본 재료 사용 승인만이며 게임 등록 승인이 아니다.
  approvePack(libDir,src.id,'VIBE_VERIFIED_CC0_SOURCE');
  fs.writeFileSync(proofPath,JSON.stringify({...proof,approved:true,approvalScope:'SOURCE_MATERIAL_ONLY'},null,1));
  return {id:src.id,status:'ACQUIRED_AUTO_APPROVED_SOURCE_ONLY',pack:src.id,attempts};
}

export function plan({registry,repoRoot,libDir,family=null,sourceId=null,max=2,design=null,wanted=null,minPerFamily=JSON.parse(fs.readFileSync(path.join(here,'vibe-cc0-shortage.json'),'utf8')).minPerFamily,allowLocal=false}){
  // 공용 원본 압축파일도 기존 다운로드기에서 그대로 풀어 사용한다.
  // 동일한 SHA-256 또는 정확한 원본 URL의 중앙 해시로 연결하며 파일명만 같은 팩은 재사용하지 않는다.
  let archives=[];
  try{archives=JSON.parse(fs.readFileSync(path.join(repoRoot,'assets/asset-manifest.json'),'utf8')).sharedOriginalArchives?.packs||[]}catch{}
  registry={...registry,externalSources:(registry.externalSources||[]).map(src=>{
    if(methodFor(src,{allowLocal})!=='zip'||!isCc0(src.license))return src;
    const pin=src.downloadSha256;
    if(pin&&!/^[a-f0-9]{64}$/i.test(pin))return src;
    // 해시가 없는 출처는 중앙 보관 원장의 정확한 다운로드 URL과 유일한 해시가 일치할 때만 연결한다.
    const matches=archives.filter(a=>a.sourceOnly===true&&isCc0(a.licenseDeclared)&&/^[a-f0-9]{64}$/.test(a.sha256||'')&&
      (pin?a.sha256===pin.toLowerCase():/^https:\/\//.test(src.downloadUrl||'')&&a.sourceUrl===src.downloadUrl&&/^https:\/\//.test(a.licenseEvidenceUrl||''))&&
      Number.isSafeInteger(a.bytes)&&a.bytes>0&&/^assets\/external\/[a-zA-Z0-9_./-]+\.zip$/.test(a.sourcePath||'')&&
      !a.sourcePath.split('/').some(p=>['.','..',''].includes(p)));
    if(matches.length!==1)return src;
    const archive=matches[0],file=path.resolve(repoRoot,archive.sourcePath);
    try{if(!fs.realpathSync(file).startsWith(fs.realpathSync(repoRoot)+path.sep)||!fs.lstatSync(file).isFile())return src}catch{return src}
    return {...src,downloadSha256:archive.sha256,mareSharedArchive:{path:file,sourcePath:archive.sourcePath,bytes:archive.bytes}};
  })};
  const have=ownedSourceIds(registry,repoRoot,libDir);
  for(const name of fs.existsSync(libDir)?fs.readdirSync(libDir):[])have.add(name);
  const rechecks=new Set();
  for(const src of registry.externalSources||[]){
    if(methodFor(src,{allowLocal})!=='glb'||!/^[a-f0-9]{64}$/i.test(src.downloadSha256||'')||!/^[a-z0-9][a-z0-9_-]*$/i.test(String(src.id||'')))continue;
    try{
      const dest=path.join(libDir,src.id),p=path.join(dest,'provenance.json');
      if(!fs.lstatSync(dest).isDirectory()||!fs.lstatSync(p).isFile())continue;
      const proof=JSON.parse(fs.readFileSync(p,'utf8'));
      if(proof.approved===false&&proof.acquiredBy==='vibe-cc0-fetch'&&proof.sourceId===src.id&&proof.sourceUrl===src.sourceUrl&&proof.sourceFile==='original.glb'){
        have.delete(src.id);rechecks.add(src.id);
      }
    }catch{}
  }
  const counts=countByFamily(registry,repoRoot,libDir);
  const short=shortages(counts,minPerFamily).filter(s=>!family||s.family===family.toUpperCase());
  const picks=[];
  // 명시 재시도도 기존 게임 부족 지시서의 검증 주소와 보관 증빙을 우선 사용한다.
  const selectedDemand=sourceId&&Array.isArray(design)&&design.some(row=>(row.localAcquisition||[]).some(req=>req.sourceId===sourceId));
  if(sourceId){
    const selected=(registry.externalSources||[]).find(x=>x.id===sourceId);
    if(!selected)throw new Error('SOURCE_NOT_REGISTERED:'+sourceId);
    if(family&&String(selected.category).toUpperCase()!==family.toUpperCase())throw new Error('SOURCE_FAMILY_MISMATCH');
    if(!have.has(sourceId)&&!candidateSources(registry,String(selected.category),have).some(x=>x.id===sourceId))throw new Error('SOURCE_POLICY_REJECTED:'+sourceId);
    if(!selectedDemand){
      if(!have.has(sourceId))picks.push({family:selected.category,missing:null,src:selected,method:methodFor(selected,{allowLocal}),recheck:rechecks.has(sourceId)});
      // 지시서와 무관한 기존 명시 출처는 등록 원장 기준을 보존한다.
      return {counts,short:[],picks};
    }
  }
  // 자동 실행: 실제 지시서의 명시 출처와 최신 부족 장부가 일치할 때만 확보한다.
  if(design!==null||wanted!==null){
    if(!Array.isArray(design)||!Array.isArray(wanted?.wanted)||typeof wanted.game!=='string')throw new Error('DESIGN_DEMAND_UNVERIFIED');
    const demand=[];const seen=new Set();const perFamily={};
    for(const row of design){
      const live=wanted.wanted.find(x=>x.id===row.id&&x.kind===row.kind);
      if(!live||/portrait|card.?art|illustration|artwork/i.test(String(row.kind)+' '+String(row.id)))continue;
      for(const req of row.localAcquisition||[]){
        if(sourceId&&req.sourceId!==sourceId)continue;
        const animal=typeof req.animal==='string'?req.animal:null;
        const unresolved=animal?(wanted.animalSourcePractice?.candidates||[]).some(x=>x.name===animal&&x.registrationApproved===false&&(x.sourcePreview?.failureReason||x.geometryQualityState==='SOURCE_GEOMETRY_REPAIR_REQUIRED'||x.state==='HELD_GLB_GEOMETRY_OUTSIDE_MOBILE_BUDGET'))&&!((wanted.animalSourcePractice?.candidates||[]).some(x=>x.name===animal&&x.registrationApproved===true)) : ['missing','using-stand-ins','missing-models-auto-practice'].includes(live.status);
        if(!unresolved||seen.has(req.sourceId)||have.has(req.sourceId))continue;
        let src=(registry.externalSources||[]).find(x=>x.id===req.sourceId);
        if(!src||!candidateSources(registry,String(src.category),have).some(x=>x.id===src.id))continue;
        // 로블록스 마레의 명시적 부족 수요에 한해 공식 Kenney ZIP을 기존 확보기에 연결.
        // 회사 원장의 CC0/자동확보 조건과 공급처 페이지 슬러그를 먼저 대조한다.
        if(wanted.game==='mare-essentia'&&req.officialZip){
          const slug=/^https:\/\/kenney\.nl\/assets\/([a-z0-9-]+)$/.exec(String(src.sourceUrl||''))?.[1];
          const url=/^https:\/\/kenney\.nl\/media\/pages\/assets\/([a-z0-9-]+)\/[a-f0-9]+-[0-9]+\/(kenney_[a-z0-9_.-]+\.zip)$/.exec(String(req.officialZip));
          if(!slug||!url||url[1]!==slug||!Array.isArray(src.platformTargets)||!src.platformTargets.includes('ROBLOX')||src.gameUseForbidden===true){
            demand.push({demandId:row.id,sourceId:src.id,state:'OFFICIAL_PACK_POLICY_REJECTED'});continue;
          }
          src={...src,downloadUrl:req.officialZip,mareOfficialPack:true};
          if(req.gitPack){
            const p=req.gitPack;
            if(src.id!=='kenney-impact-sounds'||src.category!=='AUDIO'||req.mirrorZip||req.sharedArchive||
              !/^https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/.test(p.url||'')||!/^[a-f0-9]{40}$/.test(p.commit||'')||
              p.prefix!=='assets/kenney/impact-sounds/Audio/'||p.licensePath!=='LICENSES/kenney-impact-sounds-license.txt'||p.count!==130||!Number.isSafeInteger(p.bytes)||p.bytes<1||p.bytes>20*1024*1024){
              demand.push({demandId:row.id,sourceId:src.id,state:'GIT_PACK_EVIDENCE_REJECTED'});continue;
            }
            src={...src,mareGitPack:p};
          }
          if(req.mirrorZip){
            const mirror=req.mirrorZip;
            const match=/^https:\/\/github\.com\/[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+\/releases\/download\/[A-Za-z0-9_.-]+\/(kenney_[a-z0-9_.-]+\.zip)$/.exec(String(mirror.url||''));
            if(!match||match[1]!==url[2]||!/^[a-f0-9]{64}$/.test(mirror.sha256||'')){
              demand.push({demandId:row.id,sourceId:src.id,state:'MIRROR_EVIDENCE_REJECTED'});continue;
            }
            src={...src,mareMirrorZip:mirror.url,downloadSha256:mirror.sha256};
          }
          if(req.sharedArchive){
            let archive;
            try{
              const manifest=JSON.parse(fs.readFileSync(path.join(repoRoot,'assets/asset-manifest.json'),'utf8'));
              archive=manifest.sharedOriginalArchives.packs.find(x=>x.sourcePath===req.sharedArchive&&x.file===url[2]);
            }catch{}
            if(!archive||archive.sourceOnly!==true||!isCc0(archive.licenseDeclared)||!/^[a-f0-9]{64}$/.test(archive.sha256||'')||!Number.isSafeInteger(archive.bytes)||archive.bytes<=0||!/^assets\/external\/[a-zA-Z0-9_./-]+\.zip$/.test(archive.sourcePath)||archive.sourcePath.split('/').some(p=>['.','..',''].includes(p))){
              demand.push({demandId:row.id,sourceId:src.id,state:'SHARED_ARCHIVE_EVIDENCE_MISSING'});continue;
            }
            src={...src,downloadSha256:archive.sha256,mareSharedArchive:{path:path.resolve(repoRoot,archive.sourcePath),sourcePath:archive.sourcePath,bytes:archive.bytes}};
          }
        }
        const method=methodFor(src,{allowLocal});
        if(method==='manual'){demand.push({demandId:row.id,sourceId:src.id,family:src.category,state:'NO_AUTOMATIC_SOURCE'});continue;}
        if((perFamily[src.category]||0)>=max)continue;
        seen.add(src.id);perFamily[src.category]=(perFamily[src.category]||0)+1;
        picks.push({family:src.category,missing:null,src,method,demandId:row.id,game:wanted.game,recheck:rechecks.has(src.id)});
      }
    }
    return {counts,short:[],picks,demand};
  }
  for(const s of short){
    const candidates=candidateSources(registry,s.family,have).map(src=>({family:s.family,missing:s.missing,src,method:methodFor(src,{allowLocal}),recheck:rechecks.has(src.id)}));
    const automatic=candidates.filter(p=>p.method!=='manual');
    // 수동 후보가 첫 자리를 차지해 실제 자동 원본을 막지 않게 한다.
    picks.push(...(automatic.length?automatic:candidates).slice(0,max));
  }
  return {counts,short,picks};
}

if(import.meta.url===pathToFileURL(process.argv[1]||'').href){
  await (async()=>{
  const a=process.argv.slice(2),opt=n=>{const i=a.indexOf('--'+n);return i>=0?a[i+1]:null};
  try{
    const libDir=libraryDir(opt('dir')),repoRoot=process.cwd();
    const registry=JSON.parse(fs.readFileSync('company-asset-library.json','utf8'));
    const designFile=opt('design'),wantedFile=opt('wanted');
    if(a.includes('--execute')&&!opt('source')&&(!designFile||!wantedFile))throw new Error('DESIGN_DEMAND_REQUIRED_FOR_AUTOMATIC_ACQUISITION');
    const design=designFile?JSON.parse(fs.readFileSync(designFile,'utf8')):null;
    const wanted=wantedFile?JSON.parse(fs.readFileSync(wantedFile,'utf8')):null;
    const {short,picks,demand=[]}=plan({registry,repoRoot,libDir,family:opt('family'),sourceId:opt('source'),design,wanted,max:+(opt('max')||2)});
    for(const item of demand)console.log('VIBE_CC0_DESIGN_SOURCE_GAP '+JSON.stringify(item));
    console.log('부족한 분야:',short.length?short.map(s=>`${s.family} ${s.have}/${s.min}`).join(', '):'없음');
    for(const p of picks)console.log(`  후보 ${p.family}: ${p.src.id} (${p.method}) ${p.src.sourceUrl}${p.demandId?' demand='+p.demandId:''}`);
    for(const s of short)if(!picks.some(p=>p.family===s.family&&p.method!=='manual'))console.log(`VIBE_CC0_SOURCE_GAP family=${s.family} missing=${s.missing} automaticSource=NONE`);
    if(!a.includes('--execute')){console.log('VIBE_CC0_FETCH_PLAN_ONLY (--execute 를 주면 받는다)');process.exit(0)}
    const results=[];
    for(const p of picks){
      const currentRegistry=JSON.parse(fs.readFileSync('company-asset-library.json','utf8'));
      const owned=ownedSourceIds(currentRegistry,repoRoot,libDir);
      if(owned.has(p.src.id)&&!p.recheck){console.log(JSON.stringify({id:p.src.id,status:'SKIPPED_SHARED_SOURCE'}));continue;}
      const result=await acquire(p.src,libDir);
      results.push(result);
      console.log(JSON.stringify(result));
    }
    fs.mkdirSync(libDir,{recursive:true});
    scanLibrary(libDir);
    const acquired=results.filter(r=>r.status==='ACQUIRED_AUTO_APPROVED_SOURCE_ONLY').length;
    const failed=results.length-acquired;
    const gaps=demand.length+short.filter(row=>!picks.some(p=>p.family===row.family&&p.method!=='manual')).length;
    console.log('VIBE_CC0_FETCH_SUMMARY '+JSON.stringify({selected:picks.length,acquired,failed,gaps,results:results.map(({id,status,attempts})=>({id,status,attempts}))}));
    if(failed||gaps){
      console.error('VIBE_CC0_FETCH_BLOCKED 원본 확보 실패 또는 부족 출처 남음 — 기존 원본 보존, 다음 정기 회차에서 재검사');
      process.exitCode=1;
    }else if(!results.length){
      console.log('VIBE_CC0_FETCH_NO_WORK (새 다운로드 대상 없음)');
    }else{
      console.log('VIBE_CC0_FETCH_DONE (검증 원본 자동 승인, 게임 승격 별도)');
    }
  }catch(e){console.error(String(e.message||e));process.exit(1)}
  })();
}
