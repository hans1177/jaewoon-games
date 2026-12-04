// 파일명: tools/vibe2-asset-production-plan.mjs
// 역할: Vibe 게임 구현 작업이 필요한 에셋을 직접 제작/검증 자산 재사용/별도 authoring 요청 중에서 선택할 수 있도록 기계 계획을 만든다.
// 원칙: Vibe2/Vibe3가 게임 구현 주체다. 고정 라이선스/성능/QA 규칙은 학습이나 자동화가 우회하지 못한다.

import fs from 'node:fs';
import {execFileSync} from 'node:child_process';
import path from 'node:path';
import crypto from 'node:crypto';
import { pathToFileURL } from 'node:url';
import { planAssetApplication, planVibeExternalCustomization } from '../assets/asset-selector.js';
import {inspectVibe59ExistingGameAssets} from './vibe59-existing-game-assets.mjs';
import {createCreatureMotionSetProfile,buildAutomaticMotionGapFillPlan,applySemanticGapPreparation,createMotionDirectorPlan,createDuelCombatAuthoringRecipe,createSurvivalPlayerMotionProfile,createSurvivalWildlifeMotionProfile,deriveMotionStyleVariant,auditMotionContinuityTrace,COMMON_GENRE_MOTION_CONTEXTS,resolveCommonMotionGenre,COMMON_CAREER_MOTION_HIERARCHY,COMMON_MONSTER_ACTION_SPECIES,createCommonCareerMotionLoadout,createCommonMonsterActionLoadout} from '../assets/vibe-motion-director.js';
import {createStudioAssetUniversePlan,DEFAULT_COVERAGE_BASELINES,createSurvivalWildlifeAssetProfile,synchronizeAssetCustomization,createAssetDetailReviewPlan,createAssetRuntimeVisualReviewPlan,auditCommonLibrarySystemDepth,createCompanySeedAssetIdeationPlan,buildInternalAssetLibraryAutomationPlan,INTERNAL_ASSET_LIBRARY_AUTOMATION_CONTRACT,INTERNAL_ASSET_REFERENCE_BREADTH_PROFILES,INTERNAL_PROGRESSION_COMPLEXITY_PROFILES,resolveInternalAssetStyleExpressionProfile,INTERNAL_ASSET_STYLE_EXPRESSION_DOMAIN_BINDINGS,STUDIO_3D_ACTOR_ROLE_FAMILIES} from '../assets/vibe-studio-asset-universe.js';
import {createVibeReferenceImageStudyRequest,bindVibeReferenceImageObservation,createVibeMapDetailReconstruction,createVibeProceduralWorldLayout} from '../assets/vibe-environment-director.js';
import {auditVibeRuntimeVisualEvidence,auditVibeRuntimeBeforeAfterComparison} from '../assets/vibe-visual-quality-gate.js';
import {VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT,VIBE_NPC_ROLE_PRODUCTION_CONTRACT,VIBE_NPC_ROLE_MOTION_REQUIREMENTS,createVibeNpcRoleMotionRequirement,createVibeNpcCustomizationPopulation} from '../assets/vibe-character-identity-director.js';
import {buildRobloxStudioAssetBootstrapPlan} from './company-development-roblox-bootstrap.mjs';

// Multiple game decisions within one runner reuse an exact file verification.
// Final hydration independently rehashes bytes before any source can be used.
const SHARED_ARCHIVE_HASH_CACHE=new Map();
function sharedArchiveSha256(full,info){
  const identity=[info.dev,info.ino,info.size,info.mtimeMs,info.ctimeMs].join(':');
  const cached=SHARED_ARCHIVE_HASH_CACHE.get(full);
  if(cached?.identity===identity)return cached.sha256;
  const sha256=crypto.createHash('sha256').update(fs.readFileSync(full)).digest('hex');
  if(SHARED_ARCHIVE_HASH_CACHE.size>=128)SHARED_ARCHIVE_HASH_CACHE.delete(SHARED_ARCHIVE_HASH_CACHE.keys().next().value);
  SHARED_ARCHIVE_HASH_CACHE.set(full,{identity,sha256});
  return sha256;
}
const clean=value=>String(value??'').trim();
const freeze=value=>Object.freeze(value);
const freezeList=value=>freeze([...(value||[])]);
const unique=value=>[...new Set((value||[]).map(clean).filter(Boolean))];
const normalizeActorType=value=>clean(value).toLowerCase().replace(/[\s-]+/g,'_');
const CROSS_PLATFORM_3D_CHARACTER_TYPES=freezeList(unique([
  'character','npc','villager','service_npc','friendly_character','party_member',
  ...(STUDIO_3D_ACTOR_ROLE_FAMILIES.CHARACTER||[]).map(normalizeActorType)
]));
const CROSS_PLATFORM_3D_CREATURE_TYPES=freezeList(unique([
  'monster','mini_boss','raid_boss',
  ...(STUDIO_3D_ACTOR_ROLE_FAMILIES.CREATURE||[]).map(normalizeActorType)
]));
export function crossPlatform3dActorFamilyForType(type=''){
  const key=normalizeActorType(type);
  if(CROSS_PLATFORM_3D_CHARACTER_TYPES.includes(key))return'CHARACTER';
  if(CROSS_PLATFORM_3D_CREATURE_TYPES.includes(key))return'CREATURE';
  return null;
}
export function isCrossPlatform3dActorType(type=''){return Boolean(crossPlatform3dActorFamilyForType(type));}


function robloxCurrentAssetSelectionProfile({repoRoot=process.cwd(),gameId=''}={}){
  const file=path.join(repoRoot,'roblox-games',clean(gameId),'shared','GameConfig.luau');
  let source='';
  try{source=fs.readFileSync(file,'utf8');}catch{return Object.freeze({genre:'',subgenre:''});}
  const readField=name=>clean(source.match(new RegExp('\\b'+name+'\\s*=\\s*["\\\']([^"\\\']*)["\\\']','i'))?.[1]);
  return Object.freeze({genre:readField('Genre'),subgenre:readField('Subgenre')});
}

function runtimeVisualTargetPlatform(target=''){
  const value=clean(target).toUpperCase();
  return value==='ROBLOX'?'ROBLOX':value==='UNITY'?'UNITY':value==='WEB'?'WEB':'';
}
function runtimeVisualManifestFiles(root,max=32){
  const out=[],stack=[root];
  while(stack.length&&out.length<max){
    const current=stack.pop();
    let entries=[];
    try{entries=fs.readdirSync(current,{withFileTypes:true});}catch{continue;}
    for(const entry of entries.sort((a,b)=>a.name.localeCompare(b.name))){
      const full=path.join(current,entry.name);
      if(entry.isDirectory()){
        if(stack.length<128)stack.push(full);
      }else if(entry.isFile()&&entry.name==='asset-runtime-visual-evidence.json')out.push(full);
      if(out.length>=max)break;
    }
  }
  return out;
}
export function discoverRuntimeVisualEvidence({task={},target='',evidenceRoot=process.env.VIBE2_RUNTIME_VISUAL_EVIDENCE_ROOT||''}={}){
  const requestedRoot=clean(evidenceRoot);
  if(!requestedRoot)return null;
  let root;
  try{root=fs.realpathSync(requestedRoot);}catch{return null;}
  if(!fs.statSync(root).isDirectory())return null;
  const gameId=clean(task.gameId),sourceRoot=clean(task.sourceRoot).replaceAll('\\','/').replace(/^\.\//,'');
  const platform=runtimeVisualTargetPlatform(target||task.target);
  const currentSourceRevision=clean(task.sourceRevision||process.env.VIBE2_BASE_MAIN_SHA||process.env.GITHUB_SHA);
  if(!gameId||!platform||!/^[0-9a-f]{40}$/i.test(currentSourceRevision))return null;
  const captures=[],expectedSubjects=[],visualGoals=[],editableTargets=['SCENE'],evidenceProvenance=[];
  const seenCaptureIds=new Set(),seenSubjectIds=new Set();
  for(const file of runtimeVisualManifestFiles(root)){
    let manifest;
    try{manifest=JSON.parse(fs.readFileSync(file,'utf8').replace(/^\uFEFF/,''));}catch{continue;}
    const manifestSourceRoot=clean(manifest.sourceRoot).replaceAll('\\','/').replace(/^\.\//,'');
    if(Number(manifest.version)!==1||clean(manifest.gameId)!==gameId||clean(manifest.platform).toUpperCase()!==platform)continue;
    if(manifest.currentSourceCompatible!==true||clean(manifest.currentSourceRevision)!==currentSourceRevision)continue;
    if(sourceRoot&&manifestSourceRoot!==sourceRoot)continue;
    const manifestDir=path.dirname(file),surface=clean(manifest.surface).toUpperCase(),sceneId=clean(manifest.sceneId)||'runtime';
    if(!surface)continue;
    const producer=manifest.producer&&typeof manifest.producer==='object'?manifest.producer:{};
    let accepted=0;
    for(const [index,row] of (Array.isArray(manifest.captures)?manifest.captures:[]).entries()){
      const ref=clean(row?.imageRef),view=clean(row?.view||'GAME_CAMERA').toUpperCase();
      if(!ref||path.isAbsolute(ref)||ref.split(/[\\/]/).includes('..')||!view)continue;
      let image;
      try{image=fs.realpathSync(path.resolve(manifestDir,ref));}catch{continue;}
      if(image!==root&&!image.startsWith(root+path.sep))continue;
      let stat;try{stat=fs.statSync(image);}catch{continue;}
      if(!stat.isFile()||stat.size<=0||stat.size>20*1024*1024)continue;
      const viewport=row.viewport||{};
      if(!Number.isSafeInteger(viewport.width)||viewport.width<=0||!Number.isSafeInteger(viewport.height)||viewport.height<=0)continue;
      const baseId=clean(row.id)||[surface.toLowerCase(),view.toLowerCase(),index+1].join('-');
      const id=[clean(producer.workflowRunId||producer.runId||path.basename(path.dirname(file))),baseId].filter(Boolean).join(':');
      if(seenCaptureIds.has(id))continue;
      seenCaptureIds.add(id);accepted++;
      captures.push({
        id,platform,surface,view,sceneId:clean(row.sceneId)||sceneId,
        imageRef:path.relative(root,image).replaceAll('\\','/'),
        artifactHash:clean(row.artifactHash||row.sha256),
        sourceRevision:currentSourceRevision,
        captureSourceRevision:clean(manifest.sourceRevision),
        sourceCompatibility:'EXACT_SOURCE_ROOT_NO_DIFF',
        viewport:{width:Number(viewport.width),height:Number(viewport.height)},
        producer:{...producer,manifest:path.relative(root,file).replaceAll('\\','/')}
      });
    }
    if(!accepted)continue;
    for(const subject of Array.isArray(manifest.expectedSubjects)?manifest.expectedSubjects:[]){
      const id=clean(subject?.id||subject?.assetId||subject?.name);
      if(id&&!seenSubjectIds.has(id)){seenSubjectIds.add(id);expectedSubjects.push({...subject,id});}
    }
    visualGoals.push(...(Array.isArray(manifest.visualGoals)?manifest.visualGoals:[]));
    editableTargets.push(...(Array.isArray(manifest.editableTargets)?manifest.editableTargets:[]));
    evidenceProvenance.push({
      platform,surface,sourceRevision:clean(manifest.sourceRevision),currentSourceRevision,
      sourceCompatibility:'EXACT_SOURCE_ROOT_NO_DIFF',producer:{...producer},
      manifest:path.relative(root,file).replaceAll('\\','/')
    });
  }
  if(!captures.length)return null;
  return freeze({
    sourceRevision:currentSourceRevision,
    platforms:freezeList([platform]),
    requiredSurfaces:freezeList(unique(captures.map(row=>row.surface))),
    requiredViews:freezeList(unique(captures.map(row=>row.view))),
    captures:freezeList(captures),
    expectedSubjects:freezeList(expectedSubjects),
    visualGoals:freezeList(unique(visualGoals)),
    editableTargets:freezeList(unique(editableTargets)),
    evidenceRoot:root,
    evidenceProvenance:freezeList(evidenceProvenance),
    automaticallyBoundExistingRuntimeEvidence:true
  });
}

// 정적 OBJ 실물 검사. 이름/카탈로그 경로만 있는 항목은 메시로 간주하지 않는다.
// 네이티브 엔진 렌더링이나 품질 승인 권한은 여기서 생성하지 않는다.
export function inspectVibeSourceObj({repoRoot=process.cwd(),source={}}={}){
  const relative=clean(source?.path).replaceAll('\\','/').replace(/^\/+/,'');
  const invalid=!relative||!relative.toLowerCase().endsWith('.obj')
    ||relative.split('/').some(part=>part==='..'||part==='.')
    ||/^[a-z]+:/i.test(relative);
  if(invalid)return freeze({status:'SOURCE_OBJ_REQUIRED',issues:freezeList(['REPOSITORY_LOCAL_OBJ_PATH_REQUIRED']),runtimeVerified:false});
  const issues=[],warnings=[],vertices=[],materialNames=new Set(),referencedMaterials=new Set(),materialSources=[];
  let faceCount=0,triangleCount=0,nondegenerateTriangleCount=0,invalidFaceCount=0;
  let fileSha256='',fileBytes=0;
  try{
    const root=fs.realpathSync(repoRoot),file=fs.realpathSync(path.resolve(root,relative));
    if(!file.startsWith(root+path.sep))throw new Error('OBJ_SOURCE_OUTSIDE_REPOSITORY');
    const stat=fs.statSync(file);
    if(!stat.isFile()||stat.size<=0||stat.size>16*1024*1024)throw new Error('OBJ_SIZE_INVALID');
    const raw=fs.readFileSync(file);
    fileBytes=raw.length;
    fileSha256=crypto.createHash('sha256').update(raw).digest('hex');
    const expected=clean(source?.objSha256||source?.fileSha256);
    if(expected&&expected.toLowerCase()!==fileSha256)issues.push('OBJ_SOURCE_HASH_MISMATCH');
    const contents=raw.toString('utf8');
    for(const sourceLine of contents.split(/\r?\n/)){
      const line=sourceLine.split('#')[0].trim();
      if(!line)continue;
      const values=line.split(/\s+/),kind=values[0];
      if(kind==='v'){
        const point=values.slice(1,4).map(Number);
        if(point.length!==3||point.some(value=>!Number.isFinite(value)))issues.push('OBJ_VERTEX_INVALID');
        else vertices.push(point);
      }else if(kind==='mtllib'){
        for(const name of values.slice(1))materialSources.push(name);
      }else if(kind==='usemtl'){
        if(values[1])referencedMaterials.add(values[1]);
        else issues.push('OBJ_MATERIAL_REFERENCE_INVALID');
      }else if(kind==='f'){
        faceCount++;
        const face=values.slice(1).map(token=>{
          const rawIndex=token.split('/')[0],index=Number(rawIndex);
          return /^-?\d+$/.test(rawIndex)&&Number.isSafeInteger(index)&&index!==0
            ?index>0?index-1:vertices.length+index:-1;
        });
        if(face.length<3||face.some(index=>!Number.isSafeInteger(index)||index<0||index>=vertices.length)){
          invalidFaceCount++;continue;
        }
        for(let i=1;i<face.length-1;i++){
          triangleCount++;
          const a=vertices[face[0]],b=vertices[face[i]],c=vertices[face[i+1]];
          const ab=a.map((value,k)=>b[k]-value),ac=a.map((value,k)=>c[k]-value);
          const area2=Math.hypot(ab[1]*ac[2]-ab[2]*ac[1],ab[2]*ac[0]-ab[0]*ac[2],ab[0]*ac[1]-ab[1]*ac[0]);
          if(area2>1e-12)nondegenerateTriangleCount++;
        }
      }
    }
    if(vertices.length<3||faceCount<1||nondegenerateTriangleCount<1)issues.push('OBJ_NONDEGENERATE_MESH_REQUIRED');
    if(invalidFaceCount)issues.push('OBJ_FACE_INDEX_OUT_OF_RANGE');
    if(nondegenerateTriangleCount<triangleCount)warnings.push('OBJ_DEGENERATE_TRIANGLES_PRESENT');
    const mtlDirectory=path.dirname(file);
    for(const name of new Set(materialSources)){
      if(name.includes('/')||name.includes('\\')||name==='.'||name==='..') {issues.push('OBJ_MATERIAL_PATH_UNSAFE');continue;}
      let materialFile;
      try{materialFile=fs.realpathSync(path.resolve(mtlDirectory,name));}catch{issues.push('OBJ_MATERIAL_FILE_MISSING');continue;}
      if(path.dirname(materialFile)!==mtlDirectory){issues.push('OBJ_MATERIAL_OUTSIDE_SOURCE_DIRECTORY');continue;}
      for(const row of fs.readFileSync(materialFile,'utf8').split(/\r?\n/)){
        const values=row.split('#')[0].trim().split(/\s+/),kind=values[0];
        if(kind==='newmtl'&&values[1])materialNames.add(values[1]);
        if(['map_Kd','map_Ks','map_Bump','bump','norm','map_d'].includes(kind)){
          const image=values.at(-1);
          if(!image||image==='.'||image==='..'||image.includes('/')||image.includes('\\')){
            issues.push('OBJ_MATERIAL_TEXTURE_PATH_UNSAFE');continue;
          }
          let texturePath;
          try{texturePath=fs.realpathSync(path.resolve(mtlDirectory,image));}catch{issues.push('OBJ_MATERIAL_TEXTURE_MISSING');continue;}
          if(path.dirname(texturePath)!==mtlDirectory||!fs.statSync(texturePath).isFile()||fs.statSync(texturePath).size===0)
            issues.push('OBJ_MATERIAL_TEXTURE_INVALID');
        }
      }
    }
    if(referencedMaterials.size&&!materialSources.length)issues.push('OBJ_MATERIAL_LIBRARY_REQUIRED');
    if([...referencedMaterials].some(name=>!materialNames.has(name)))issues.push('OBJ_MATERIAL_NAME_MISSING');
    const result=freeze({status:issues.length?'OBJ_REPAIR_REQUIRED':'OBJ_STATIC_GEOMETRY_PASS',path:relative,
      fileBytes,fileSha256,vertexCount:vertices.length,faceCount,triangleCount,nondegenerateTriangleCount,
      invalidFaceCount,materialCount:materialNames.size,referencedMaterialCount:referencedMaterials.size,
      issues:freezeList(unique(issues)),warnings:freezeList(unique(warnings)),
      evidenceSource:'EXACT_REPOSITORY_OBJ_FILE_BYTES',actualRuntimeRenderObserved:false,
      nativeTextureDecodeVerified:false,runtimeVerified:false,productionVerified:false});
    return result;
  }catch(error){
    return freeze({status:'SOURCE_OBJ_REQUIRED',path:relative,issues:freezeList([clean(error?.code)==='ENOENT'?'OBJ_SOURCE_FILE_MISSING':clean(error?.message)||'OBJ_INSPECTION_FAILED']),
      actualRuntimeRenderObserved:false,runtimeVerified:false,productionVerified:false});
  }
}

// 사용자 기본 GLB의 실제 JSON 청크를 검사한다. 파일 존재나 이름만으로 커마·리깅 가능을 가정하지 않는다.
// 표면 분포의 정확한 삼각형 적분. 정점 수/분할 밀도를 물리 질량으로 오인하지 않는다.
// 균일한 얇은 껍질 가정이며 실제 밀도·마찰·충돌·열역학을 측정했다는 뜻은 아니다.
export function analyzeVibeSurfaceDistribution(triangles,{origin=[0,0,0]}={}){
  let area=0,triangleCount=0,degenerateCount=0;
  const first=[0,0,0],second=Array(9).fill(0),orientation=Array(3).fill(0);
  for(const triangle of triangles){
    if(!Array.isArray(triangle)||triangle.length!==3||triangle.some(p=>!Array.isArray(p)||p.length!==3||p.some(x=>!Number.isFinite(x))))throw new Error('SURFACE_TRIANGLE_INVALID');
    const p=triangle.map(v=>v.map((x,i)=>x-origin[i])),a=p[1].map((x,i)=>x-p[0][i]),b=p[2].map((x,i)=>x-p[0][i]);
    const cross=[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]],length=Math.hypot(...cross),weight=length/2;
    if(!(weight>0)){degenerateCount++;continue;}
    area+=weight;triangleCount++;
    const sum=[0,1,2].map(i=>p[0][i]+p[1][i]+p[2][i]);
    for(let i=0;i<3;i++){
      first[i]+=weight*sum[i]/3;
      orientation[i]+=weight*(cross[i]/length)**2;
      for(let j=0;j<3;j++)second[i*3+j]+=weight*(sum[i]*sum[j]+p.reduce((n,v)=>n+v[i]*v[j],0))/12;
    }
  }
  if(!(area>0))return {version:1,status:'NO_NONDEGENERATE_SURFACE',triangleCount,degenerateCount};
  const localCentroid=first.map(n=>n/area),centroid=localCentroid.map((n,i)=>n+origin[i]);
  const covariance=second.map((n,i)=>n/area-localCentroid[Math.floor(i/3)]*localCentroid[i%3]);
  const trace=covariance[0]+covariance[4]+covariance[8];
  return {version:1,status:'MEASURED_GEOMETRY',method:'EXACT_TRIANGLE_AREA_MOMENTS',coordinateSystem:'GLTF_RIGHT_HANDED_Y_UP_METERS',
    massModel:'UNIFORM_SURFACE_SHELL_ONLY',surfaceAreaM2:area,centroidMeters:centroid,covarianceM2:covariance,
    inertiaPerUnitMassM2:covariance.map((n,i)=>(Math.floor(i/3)===i%3?trace:0)-n),normalAxisSecondMoment:orientation.map(n=>n/area),
    triangleCount,degenerateCount,physicalDensityKgM3:null,friction:null,restitution:null,dynamicStabilityVerified:false};
}

export function inspectVibeSourceGlb({repoRoot=process.cwd(),source={}}={}){
  const relative=clean(source.path),issues=[];
  if(!relative||path.isAbsolute(relative)||relative.split(/[\\/]/).includes('..')||/^[a-z]+:/i.test(relative))return freeze({status:'SOURCE_GLB_REQUIRED',issues:['REPOSITORY_LOCAL_GLB_PATH_REQUIRED'],sourceMutationPerformed:false});
  let bytes,document,sourceHash,binaryChunk;
  try{
    const root=fs.realpathSync(repoRoot),file=fs.realpathSync(path.resolve(root,relative));
    if(!file.startsWith(root+path.sep))throw new Error('SOURCE_OUTSIDE_REPOSITORY');
    if(!fs.statSync(file).isFile()||fs.statSync(file).size>256*1024*1024)throw new Error('GLB_SIZE_INVALID');
    bytes=fs.readFileSync(file);sourceHash=crypto.createHash('sha256').update(bytes).digest('hex');
    if(bytes.length<20||bytes.readUInt32LE(0)!==0x46546c67||bytes.readUInt32LE(4)!==2||bytes.readUInt32LE(8)!==bytes.length)throw new Error('GLB_HEADER_INVALID');
    let offset=12,jsonCount=0;
    while(offset<bytes.length){
      if(offset+8>bytes.length)throw new Error('GLB_CHUNK_TRUNCATED');
      const length=bytes.readUInt32LE(offset),type=bytes.readUInt32LE(offset+4);offset+=8;
      if(length%4!==0||offset+length>bytes.length)throw new Error('GLB_CHUNK_LENGTH_INVALID');
      if(type===0x4e4f534a){jsonCount++;document=JSON.parse(bytes.subarray(offset,offset+length).toString('utf8'));}
      else if(type===0x004e4942){
        if(!jsonCount)throw new Error('GLB_JSON_MUST_BE_FIRST');
        if(binaryChunk)throw new Error('GLB_MULTIPLE_BIN_CHUNKS');
        binaryChunk=bytes.subarray(offset,offset+length);
      }else if(!jsonCount)throw new Error('GLB_JSON_MUST_BE_FIRST');
      offset+=length;
    }
    if(jsonCount!==1||document?.asset?.version!=='2.0')throw new Error('GLB_JSON_INVALID');
    for(const key of ['meshes','materials','skins','animations','nodes','accessors','bufferViews','buffers','images','textures','scenes','extensionsRequired'])if(document[key]!==undefined&&!Array.isArray(document[key]))throw new Error('GLB_COLLECTION_INVALID:'+key);
    if((document.meshes||[]).some(mesh=>!mesh||!Array.isArray(mesh.primitives)||mesh.primitives.some(primitive=>!primitive||typeof primitive.attributes!=='object'||primitive.attributes===null)))throw new Error('GLB_PRIMITIVE_INVALID');
    for(const key of ['materials','skins','animations','nodes','accessors','bufferViews','buffers','images','textures','scenes'])if((document[key]||[]).some(row=>!row||typeof row!=='object'))throw new Error('GLB_ENTRY_INVALID:'+key);
    if(source.sourceHash&&source.sourceHash!==sourceHash)throw new Error('GLB_SOURCE_HASH_MISMATCH');
  }catch(error){return freeze({status:'SOURCE_GLB_REQUIRED',path:relative,issues:[error.code==='ENOENT'?'GLB_MATERIALIZATION_REQUIRED':error.message],sourceMutationPerformed:false});}
  const materials=document.materials||[];
  const nodes=document.nodes||[];
  const skins=document.skins||[];
  const accessors=document.accessors||[],bufferViews=document.bufferViews||[],buffers=document.buffers||[];
  const componentBytes=Object.freeze({5120:1,5121:1,5122:2,5123:2,5125:4,5126:4});
  const componentCounts=Object.freeze({SCALAR:1,VEC2:2,VEC3:3,VEC4:4,MAT2:4,MAT3:9,MAT4:16});
  const bufferPayload=index=>{
    if(index===0&&binaryChunk)return binaryChunk;
    const uri=clean(buffers[index]?.uri),match=uri.match(/^data:[^,]*;base64,(.+)$/i);
    return match?Buffer.from(match[1],'base64'):null;
  };
  const accessorInfo=index=>{
    if(!Number.isInteger(index)||index<0||index>=accessors.length)return{valid:false,index};
    const accessor=accessors[index]||{},viewIndex=accessor.bufferView,view=bufferViews[viewIndex];
    const componentByteSize=componentBytes[accessor.componentType],componentCount=componentCounts[accessor.type],count=Number(accessor.count||0);
    if(!Number.isInteger(viewIndex)||!view||!componentByteSize||!componentCount||!Number.isInteger(count)||count<=0)return{valid:false,index};
    const bufferIndex=Number(view.buffer),payload=bufferPayload(bufferIndex),elementBytes=componentByteSize*componentCount,stride=Number(view.byteStride||elementBytes);
    const viewByteOffset=Number(view.byteOffset||0),viewByteLength=Number(view.byteLength||0),accessorByteOffset=Number(accessor.byteOffset||0);
    const byteOffset=viewByteOffset+accessorByteOffset,end=byteOffset+(count-1)*stride+elementBytes,viewEnd=viewByteOffset+viewByteLength;
    const bufferViewRangeValid=Number.isSafeInteger(bufferIndex)&&bufferIndex>=0&&Number.isSafeInteger(viewByteLength)&&viewByteLength>0&&Number.isSafeInteger(viewByteOffset)&&viewByteOffset>=0&&Number.isSafeInteger(accessorByteOffset)&&accessorByteOffset>=0&&Number.isSafeInteger(stride)&&stride%componentByteSize===0&&byteOffset%componentByteSize===0&&viewEnd<=Number(payload?.length||0)&&viewEnd<=Number(buffers[bufferIndex]?.byteLength||0)&&end<=viewEnd&&!accessor.sparse;
    return{valid:Boolean(payload)&&stride>=elementBytes&&bufferViewRangeValid,index,count,type:accessor.type,componentType:accessor.componentType,normalized:accessor.normalized===true,componentByteSize,componentCount,elementBytes,stride,byteOffset,end,viewByteOffset,viewByteLength,viewEnd,bufferViewRangeValid,payload};
  };
  const validAccessor=index=>accessorInfo(index).valid;
  const accessorCount=index=>validAccessor(index)?Number(accessors[index].count):0;
  const readAccessorComponent=(info,elementIndex,componentIndex)=>{
    const at=info.byteOffset+elementIndex*info.stride+componentIndex*info.componentByteSize,b=info.payload;
    switch(info.componentType){
      case 5120:return b.readInt8(at);
      case 5121:return b.readUInt8(at);
      case 5122:return b.readInt16LE(at);
      case 5123:return b.readUInt16LE(at);
      case 5125:return b.readUInt32LE(at);
      case 5126:return b.readFloatLE(at);
      default:return NaN;
    }
  };
  const normalizedWeightValue=(info,value)=>{
    if(info.componentType===5126)return value;
    if(info.componentType===5121&&info.normalized)return value/255;
    if(info.componentType===5123&&info.normalized)return value/65535;
    return NaN;
  };
  const accessorStrictlyIncreasing=info=>{
    if(!info?.valid||info.type!=='SCALAR'||info.componentType!==5126||info.count<=0)return false;
    let previous=-Infinity;
    for(let i=0;i<info.count;i++){
      const value=readAccessorComponent(info,i,0);
      if(!Number.isFinite(value)||value<=previous)return false;
      previous=value;
    }
    return true;
  };
  // Inspect the payload, not just the accessor declaration. Bounds drive import scale
  // and contact placement for every mesh family, including a single static rock.
  const finiteVector=(value,length)=>Array.isArray(value)&&value.length===length&&value.every(Number.isFinite);
  const geometryRows=(document.meshes||[]).flatMap((mesh,meshIndex)=>mesh.primitives.map((primitive,primitiveIndex)=>{
    // 명시된 재질은 실제 슬롯이어야 한다. 재질 생략은 glTF 기본 재질을 보존한다.
    if(primitive.material!==undefined&&(!Number.isInteger(primitive.material)||primitive.material<0||primitive.material>=materials.length))issues.push('GLB_MATERIAL_BINDING_INVALID');
    const position=accessorInfo(primitive.attributes.POSITION),normal=accessorInfo(primitive.attributes.NORMAL);
    const bounds={min:[Infinity,Infinity,Infinity],max:[-Infinity,-Infinity,-Infinity]};
    let invalidPositionCount=0,invalidNormalCount=0,invalidUvCount=0,invalidIndexCount=0;
    if(position.valid&&position.type==='VEC3'&&position.componentType===5126){
      for(let v=0;v<position.count;v++)for(let c=0;c<3;c++){
        const n=readAccessorComponent(position,v,c);
        if(!Number.isFinite(n))invalidPositionCount++;else{bounds.min[c]=Math.min(bounds.min[c],n);bounds.max[c]=Math.max(bounds.max[c],n);}
      }
    }else invalidPositionCount++;
    if(normal.valid&&normal.type==='VEC3'&&normal.componentType===5126){
      for(let v=0;v<normal.count;v++){
        const length=Math.hypot(...[0,1,2].map(c=>readAccessorComponent(normal,v,c)));
        if(!Number.isFinite(length)||Math.abs(length-1)>.02)invalidNormalCount++;
      }
    }else invalidNormalCount++;
    for(const [semantic,index] of Object.entries(primitive.attributes))if(/^TEXCOORD_\d+$/.test(semantic)){
      const uv=accessorInfo(index);
      if(!uv.valid||uv.count!==position.count||uv.type!=='VEC2'||!(uv.componentType===5126||[5121,5123].includes(uv.componentType)&&uv.normalized)){invalidUvCount++;continue;}
      for(let v=0;v<uv.count;v++)for(let c=0;c<2;c++)if(!Number.isFinite(readAccessorComponent(uv,v,c)))invalidUvCount++;
    }
    const indices=primitive.indices===undefined?null:accessorInfo(primitive.indices);
    const indexValid=!indices||indices.valid&&indices.type==='SCALAR'&&[5121,5123,5125].includes(indices.componentType)&&!indices.normalized;
    const indexCount=indices?indices.count||0:position.count||0;
    if(!indexValid)invalidIndexCount++;
    else if(indices)for(let i=0;i<indexCount;i++)if(readAccessorComponent(indices,i,0)>=position.count)invalidIndexCount++;
    const mode=primitive.mode??4;
    if(!Number.isInteger(mode)||mode<0||mode>6||(mode===4&&indexCount%3!==0)||(mode===1&&indexCount%2!==0)||indexCount<(mode>=4?3:mode>=1?2:1))invalidIndexCount++;
    const declared=accessors[primitive.attributes.POSITION]||{};
    const boundsMatch=!invalidPositionCount&&finiteVector(declared.min,3)&&finiteVector(declared.max,3)&&[0,1,2].every(c=>Math.abs(declared.min[c]-bounds.min[c])<=1e-5*Math.max(1,Math.abs(bounds.min[c]))&&Math.abs(declared.max[c]-bounds.max[c])<=1e-5*Math.max(1,Math.abs(bounds.max[c])));
    return {meshIndex,primitiveIndex,invalidPositionCount,invalidNormalCount,invalidUvCount,invalidIndexCount,boundsMatch,bounds:invalidPositionCount?null:bounds,triangleCount:mode===4?Math.floor(indexCount/3):mode>=5?Math.max(0,indexCount-2):0};
  }));
  if(geometryRows.some(row=>row.invalidPositionCount))issues.push('GLB_POSITION_DATA_INVALID');
  if(geometryRows.some(row=>row.invalidNormalCount))issues.push('GLB_NORMAL_DATA_INVALID');
  if(geometryRows.some(row=>row.invalidUvCount))issues.push('GLB_UV_DATA_INVALID');
  if(geometryRows.some(row=>row.invalidIndexCount))issues.push('GLB_INDEX_DATA_INVALID');
  if(geometryRows.some(row=>!row.boundsMatch))issues.push('GLB_POSITION_BOUNDS_MISMATCH');
  if(accessors.some(row=>row.sparse))issues.push('GLB_SPARSE_MATERIALIZATION_REQUIRED');
  const jointNodeIndices=new Set(skins.flatMap(skin=>(skin.joints||[]).filter(index=>Number.isInteger(index)&&index>=0&&index<nodes.length)));
  const parents=new Map();
  nodes.forEach((node,parentIndex)=>{
    if(node.children!==undefined&&!Array.isArray(node.children))issues.push('GLB_NODE_HIERARCHY_INVALID');
    for(const child of Array.isArray(node?.children)?node.children:[]){
      if(!Number.isInteger(child)||child<0||child>=nodes.length||parents.has(child)||child===parentIndex)issues.push('GLB_NODE_HIERARCHY_INVALID');
      else parents.set(child,parentIndex);
    }
    if(node.mesh!==undefined&&(!Number.isInteger(node.mesh)||!document.meshes?.[node.mesh]))issues.push('GLB_NODE_MESH_INVALID');
  });
  const nodeAttachedToJoint=nodeIndex=>{
    let current=nodeIndex,guard=0;
    while(Number.isInteger(current)&&guard++<=nodes.length){
      if(jointNodeIndices.has(current))return true;
      current=parents.get(current);
    }
    return false;
  };
  const identity=()=>[1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1];
  const multiply=(a,b)=>Array.from({length:16},(_,i)=>[0,1,2,3].reduce((n,k)=>n+a[(i%4)+k*4]*b[k+Math.floor(i/4)*4],0));
  const localMatrices=nodes.map(node=>{
    if(node.matrix!==undefined){
      if(!finiteVector(node.matrix,16)||['translation','rotation','scale'].some(key=>node[key]!==undefined)||node.matrix[3]!==0||node.matrix[7]!==0||node.matrix[11]!==0||node.matrix[15]!==1){issues.push('GLB_NODE_TRANSFORM_INVALID');return identity();}
      return node.matrix;
    }
    const t=node.translation??[0,0,0],q=node.rotation??[0,0,0,1],sc=node.scale??[1,1,1];
    if(!finiteVector(t,3)||!finiteVector(q,4)||!finiteVector(sc,3)||Math.abs(Math.hypot(...q)-1)>1e-4){issues.push('GLB_NODE_TRANSFORM_INVALID');return identity();}
    const [x,y,z,w]=q,[a,b,c]=sc;
    return [(1-2*(y*y+z*z))*a,2*(x*y+z*w)*a,2*(x*z-y*w)*a,0,2*(x*y-z*w)*b,(1-2*(x*x+z*z))*b,2*(y*z+x*w)*b,0,2*(x*z+y*w)*c,2*(y*z-x*w)*c,(1-2*(x*x+y*y))*c,0,...t,1];
  });
  const worldMatrices=new Map();
  for(let index=0;index<nodes.length;index++){
    const chain=[],seen=new Set();let current=index;
    while(current!==undefined&&!worldMatrices.has(current)&&!seen.has(current)){seen.add(current);chain.push(current);current=parents.get(current);}
    if(current!==undefined&&seen.has(current)){issues.push('GLB_NODE_HIERARCHY_INVALID');continue;}
    let matrix=current===undefined?identity():worldMatrices.get(current);
    for(const child of chain.reverse()){matrix=multiply(matrix,localMatrices[child]);worldMatrices.set(child,matrix);}
  }
  const selectedScene=document.scene??0;
  const roots=document.scenes?.length?document.scenes[selectedScene]?.nodes:nodes.map((_,i)=>i).filter(i=>!parents.has(i));
  const activeNodes=new Set(),pending=Array.isArray(roots)?[...roots]:[];
  if(!Array.isArray(roots))issues.push('GLB_SCENE_INVALID');
  while(pending.length){const index=pending.pop();if(!Number.isInteger(index)||!nodes[index]){issues.push('GLB_SCENE_INVALID');continue;}if(activeNodes.has(index))continue;activeNodes.add(index);pending.push(...(Array.isArray(nodes[index].children)?nodes[index].children:[]));}
  const sceneBounds={min:[Infinity,Infinity,Infinity],max:[-Infinity,-Infinity,-Infinity]};let boundedPrimitiveCount=0,visibleTriangleCount=0;
  // 메인: 보이는 노드 수가 많아도 모든 메시를 반복 스캔하지 않는다.
  const geometryByMesh=new Map();
  for(const row of geometryRows){
    if(!row.bounds||row.invalidIndexCount)continue;
    if(!geometryByMesh.has(row.meshIndex))geometryByMesh.set(row.meshIndex,[]);
    geometryByMesh.get(row.meshIndex).push(row);
  }
  // 메인: 실제 표시 삼각형의 면적 통계. 질량·충돌·게임 물리 권위는 유지한다.
  const surface={area:0,centroidSum:[0,0,0],squareSum:[0,0,0],measuredTriangles:0,nonTrianglePrimitives:0};
  for(const index of activeNodes){
    const matrix=worldMatrices.get(index);if(!matrix)continue;
    for(const row of geometryByMesh.get(nodes[index].mesh)||[]){
      const primitive=document.meshes[row.meshIndex].primitives[row.primitiveIndex];
      const position=accessorInfo(primitive.attributes.POSITION);
      const indices=primitive.indices===undefined?null:accessorInfo(primitive.indices);
      boundedPrimitiveCount++;
      visibleTriangleCount+=row.triangleCount;
      // 회전한 경계 상자 대신 보이는 메시 정점·삼각형으로만 측정한다.
      const mode=primitive.mode??4,window=[];
      if(![4,5,6].includes(mode))surface.nonTrianglePrimitives++;
      for(let vertex=0;vertex<(indices?indices.count:position.count);vertex++){
        const vertexIndex=indices?readAccessorComponent(indices,vertex,0):vertex;
        const p=[0,1,2].map(c=>readAccessorComponent(position,vertexIndex,c));
        const world=[0,1,2].map(c=>matrix[c]*p[0]+matrix[c+4]*p[1]+matrix[c+8]*p[2]+matrix[c+12]);
        for(let c=0;c<3;c++){sceneBounds.min[c]=Math.min(sceneBounds.min[c],world[c]);sceneBounds.max[c]=Math.max(sceneBounds.max[c],world[c]);}
        let triangle=null;
        if(mode===4){window.push(world);if(window.length===3){triangle=window.slice();window.length=0;}}
        else if(mode===5){window.push(world);if(window.length>3)window.shift();if(window.length===3)triangle=window;}
        else if(mode===6){if(window.length<2)window.push(world);else{triangle=[window[0],window[1],world];window[1]=world;}}
        if(!triangle)continue;
        const [a,b,c]=triangle,u=b.map((n,i)=>n-a[i]),v=c.map((n,i)=>n-a[i]);
        const area=Math.hypot(u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0])/2;
        if(!(area>0&&Number.isFinite(area)))continue;
        surface.area+=area;surface.measuredTriangles++;
        for(let axis=0;axis<3;axis++){
          const sum=a[axis]+b[axis]+c[axis];
          surface.centroidSum[axis]+=area*sum/3;
          // 균일 삼각형 표면의 2차 모멘트: (Σvertex² + (Σvertex)²)/12.
          surface.squareSum[axis]+=area*(a[axis]**2+b[axis]**2+c[axis]**2+sum**2)/12;
        }
      }
    }
  }
  if(!boundedPrimitiveCount)issues.push('GLB_VISIBLE_GEOMETRY_REQUIRED');
  // 메인: 면적이 없는 삼각형 또는 연산 오버플로는 유효한 렌더 표면이 아니다.
  // 기존 비삼각형 프리미티브는 검사 기록만 남기고 충돌·질량 권위로 해석하지 않는다.
  if(visibleTriangleCount>0&&surface.measuredTriangles===0)issues.push('GLB_TRIANGLE_SURFACE_DEGENERATE');
  if(!Number.isFinite(surface.area)||surface.centroidSum.some(value=>!Number.isFinite(value))
    ||surface.squareSum.some(value=>!Number.isFinite(value))
    ||sceneBounds.max.some((value,axis)=>!Number.isFinite(value-sceneBounds.min[axis])))issues.push('GLB_SURFACE_STATS_NONFINITE');
  // GLB 노드의 숫자가 유한해도 최종 월드 정점이 GPU float32 범위를 넘을 수 있다.
  if([...sceneBounds.min,...sceneBounds.max].some(value=>!Number.isFinite(value)||Math.abs(value)>3.4028234663852886e38))
    issues.push('GLB_WORLD_TRANSFORM_FLOAT32_OVERFLOW');
  const spatial=boundedPrimitiveCount&&[...sceneBounds.min,...sceneBounds.max].every(Number.isFinite)?{
    coordinateSystem:'GLTF_RIGHT_HANDED_Y_UP_METERS',scope:'STATIC_NODE_TRANSFORM_BOUNDS_NOT_ANIMATION_OR_SKIN_DEFORMATION',
    bounds:sceneBounds,size:sceneBounds.max.map((v,i)=>v-sceneBounds.min[i]),
    groundTranslation:[-(sceneBounds.min[0]+sceneBounds.max[0])/2,-sceneBounds.min[1],-(sceneBounds.min[2]+sceneBounds.max[2])/2],
    triangleCount:visibleTriangleCount,
    geometrySurface:{
      measurement:'VISIBLE_TRIANGLES_AREA_WEIGHTED_GLTF_METERS',
      areaSquareMeters:surface.area,triangleCount:surface.measuredTriangles,
      nonTrianglePrimitives:surface.nonTrianglePrimitives,
      centroidMeters:surface.area>0?surface.centroidSum.map(n=>n/surface.area):null,
      varianceSquareMeters:surface.area>0?surface.squareSum.map((n,axis)=>Math.max(0,n/surface.area-(surface.centroidSum[axis]/surface.area)**2)):null,
      broadphaseAabbVolumeCubicMeters:sceneBounds.max.reduce((product,n,axis)=>product*(n-sceneBounds.min[axis]),1),
      nonAuthoritative:true,collisionAuthority:false,massDensityMeasured:false,skinAnimationPoseMeasured:false,runtimeVerified:false
    }
  }:null;
  if(spatial&&spatial.size.every(v=>v<=1e-9))issues.push('GLB_COLLAPSED_GEOMETRY');
  // 같은 활성 인스턴스·축·피벗으로 적분한다. 전체 삼각형 배열을 복제하지 않는다.
  function* visibleTriangles(){
    for(const index of activeNodes){
      const matrix=worldMatrices.get(index);if(!matrix)continue;
      for(const row of (geometryByMesh.get(nodes[index].mesh)||[]).filter(row=>row.bounds&&!row.invalidIndexCount)){
        const primitive=document.meshes[row.meshIndex].primitives[row.primitiveIndex],mode=primitive.mode??4;
        if(mode<4)continue;
        const position=accessorInfo(primitive.attributes.POSITION),indices=primitive.indices===undefined?null:accessorInfo(primitive.indices),count=indices?indices.count:position.count;
        const point=v=>{const k=indices?readAccessorComponent(indices,v,0):v,p=[0,1,2].map(c=>readAccessorComponent(position,k,c));return[0,1,2].map(c=>matrix[c]*p[0]+matrix[c+4]*p[1]+matrix[c+8]*p[2]+matrix[c+12]);};
        for(let t=0;t<row.triangleCount;t++)yield(mode===4?[t*3,t*3+1,t*3+2]:mode===5?(t%2?[t+1,t,t+2]:[t,t+1,t+2]):[0,t+1,t+2]).map(point);
      }
    }
  }
  const surfaceDistribution=spatial?analyzeVibeSurfaceDistribution(visibleTriangles(),{origin:spatial.bounds.min}):null;
  const visibleGeometryHashes=[];
  for(const index of activeNodes){
    for(const row of (geometryByMesh.get(nodes[index].mesh)||[]).filter(row=>row.bounds&&!row.invalidIndexCount)){
      const primitive=document.meshes[row.meshIndex].primitives[row.primitiveIndex],hash=crypto.createHash('sha256');
      hash.update(JSON.stringify({matrix:worldMatrices.get(index),mode:primitive.mode??4,material:document.materials?.[primitive.material]||null}));
      const material=document.materials?.[primitive.material]||{};
      for(const slot of [material.pbrMetallicRoughness?.baseColorTexture,material.pbrMetallicRoughness?.metallicRoughnessTexture,material.normalTexture,material.occlusionTexture,material.emissiveTexture].filter(Boolean)){
        const texture=document.textures?.[slot.index],image=document.images?.[texture?.source],view=bufferViews[image?.bufferView];
        hash.update(JSON.stringify({slot,sampler:document.samplers?.[texture?.sampler]||null,mimeType:image?.mimeType||null}));
        if(view){const payload=bufferPayload(view.buffer);if(payload)hash.update(payload.subarray(view.byteOffset||0,(view.byteOffset||0)+view.byteLength));}
        else hash.update(clean(image?.uri));
      }
      for(const [semantic,accessor] of [...Object.entries(primitive.attributes),...(primitive.indices===undefined?[]:[['INDICES',primitive.indices]])].sort(([a],[b])=>a.localeCompare(b))){
        const info=accessorInfo(accessor);if(!info.valid)continue;
        hash.update(JSON.stringify([semantic,info.type,info.componentType,info.normalized,info.count]));
        for(let i=0;i<info.count;i++)hash.update(info.payload.subarray(info.byteOffset+i*info.stride,info.byteOffset+i*info.stride+info.elementBytes));
      }
      visibleGeometryHashes.push(hash.digest('hex'));
    }
  }
  const visibleGeometrySha256=crypto.createHash('sha256').update(JSON.stringify(visibleGeometryHashes.sort())).digest('hex');
  const textureSlots=material=>[
    ['baseColor',material.pbrMetallicRoughness?.baseColorTexture,'SRGB','RGBA'],
    ['metallicRoughness',material.pbrMetallicRoughness?.metallicRoughnessTexture,'LINEAR','G_ROUGHNESS_B_METALLIC'],
    ['normal',material.normalTexture,'LINEAR','TANGENT_XYZ'],['occlusion',material.occlusionTexture,'LINEAR','R'],['emissive',material.emissiveTexture,'SRGB','RGB']
  ];
  const materialRows=materials.map((material,index)=>{
    const pbr=material.pbrMetallicRoughness||{},metallic=pbr.metallicFactor??1,roughness=pbr.roughnessFactor??1,baseColor=pbr.baseColorFactor??[1,1,1,1];
    const unit=value=>Number.isFinite(value)&&value>=0&&value<=1;
    if(!unit(metallic)||!unit(roughness)||!finiteVector(baseColor,4)||!baseColor.every(unit)||!['OPAQUE','MASK','BLEND'].includes(material.alphaMode??'OPAQUE'))issues.push('GLB_MATERIAL_FACTOR_INVALID');
    const slots=textureSlots(material).filter(([,info])=>info!==undefined).map(([slot,info,colorSpace,channels])=>{
      const texture=document.textures?.[info?.index],image=document.images?.[texture?.source];
      const view=bufferViews[image?.bufferView],payload=view?bufferPayload(view.buffer):null;
      const embedded=Boolean(image&&(typeof image.uri==='string'&&/^data:image\//.test(image.uri)||Number.isInteger(image.bufferView)&&view&&payload&&Number.isInteger(view.byteOffset??0)&&Number.isInteger(view.byteLength)&&view.byteLength>0&&(view.byteOffset??0)>=0&&(view.byteOffset??0)+view.byteLength<=payload.length));
      const texCoord=info?.extensions?.KHR_texture_transform?.texCoord??info?.texCoord??0;
      const users=(document.meshes||[]).flatMap(mesh=>mesh.primitives).filter(primitive=>primitive.material===index);
      const uvValid=Number.isInteger(texCoord)&&texCoord>=0&&users.every(primitive=>accessorInfo(primitive.attributes['TEXCOORD_'+texCoord]).valid);
      if(!Number.isInteger(info?.index)||!texture||!Number.isInteger(texture.source)||!embedded||!uvValid)issues.push('GLB_MATERIAL_TEXTURE_BINDING_INVALID');
      return {slot,index:info?.index??null,image:texture?.source??null,texCoord,colorSpace,channels,embedded,uvValid};
    });
    return {index,name:material.name||`material-${index}`,hasBaseColorTexture:Boolean(pbr.baseColorTexture),hasNormalTexture:Boolean(material.normalTexture),metallicFactor:metallic,roughnessFactor:roughness,baseColorFactor:baseColor,alphaMode:material.alphaMode??'OPAQUE',alphaCutoff:material.alphaCutoff??.5,doubleSided:material.doubleSided===true,textureSlots:slots};
  });
  const meshNodeBindings=nodes.map((node,nodeIndex)=>({
    nodeIndex,
    meshIndex:Number.isInteger(node?.mesh)&&node.mesh>=0&&node.mesh<(document.meshes||[]).length?node.mesh:null,
    skinIndex:Number.isInteger(node?.skin)&&node.skin>=0&&node.skin<skins.length?node.skin:null,
    rigidJointAttached:nodeAttachedToJoint(nodeIndex)
  })).filter(row=>row.meshIndex!==null);
  const meshSkinBindings=meshNodeBindings.filter(row=>row.skinIndex!==null);
  const skinBoundMeshIndices=new Set(meshSkinBindings.map(row=>row.meshIndex));
  const primitives=(document.meshes||[]).flatMap((mesh,meshIndex)=>(mesh.primitives||[]).map((primitive,primitiveIndex)=>{
    const position=primitive.attributes?.POSITION,normal=primitive.attributes?.NORMAL,uv=primitive.attributes?.TEXCOORD_0,joints=primitive.attributes?.JOINTS_0,weights=primitive.attributes?.WEIGHTS_0;
    const positionInfo=accessorInfo(position),normalInfo=accessorInfo(normal),uvInfo=accessorInfo(uv),jointInfo=accessorInfo(joints),weightInfo=accessorInfo(weights);
    const positionCount=positionInfo.count||0,normalCount=normalInfo.count||0,uvCount=uvInfo.count||0,jointCount=jointInfo.count||0,weightCount=weightInfo.count||0;
    const jointWeightPairPresent=Number.isInteger(joints)&&Number.isInteger(weights);
    const attributeShapesValid=positionInfo.type==='VEC3'&&normalInfo.type==='VEC3'&&uvInfo.type==='VEC2';
    const jointWeightPairValid=jointWeightPairPresent&&jointInfo.valid&&weightInfo.valid&&jointCount===positionCount&&weightCount===positionCount
      &&jointInfo.type==='VEC4'&&weightInfo.type==='VEC4'&&[5121,5123].includes(jointInfo.componentType)
      &&(weightInfo.componentType===5126||([5121,5123].includes(weightInfo.componentType)&&weightInfo.normalized===true));
    const bindings=meshNodeBindings.filter(row=>row.meshIndex===meshIndex),skinBindings=bindings.filter(row=>row.skinIndex!==null);
    const skinBound=skinBoundMeshIndices.has(meshIndex),rigidJointAttached=!skinBound&&bindings.some(row=>row.rigidJointAttached===true);
    let zeroWeightVertexCount=0,weightSumOutOfRangeVertexCount=0,invalidJointValueCount=0,invalidJointBindingCount=0;
    if(jointWeightPairValid&&skinBound){
      for(let vertex=0;vertex<weightInfo.count;vertex++){
        let sum=0;
        for(let component=0;component<4;component++){
          const weight=normalizedWeightValue(weightInfo,readAccessorComponent(weightInfo,vertex,component)),joint=readAccessorComponent(jointInfo,vertex,component);
          if(Number.isFinite(weight))sum+=Math.max(0,weight);
          if(weight>1e-6){
            if(!Number.isInteger(joint)||joint<0)invalidJointValueCount++;
            for(const binding of skinBindings){
              const skinJointCount=(skins[binding.skinIndex]?.joints||[]).length;
              if(!Number.isInteger(joint)||joint<0||joint>=skinJointCount)invalidJointBindingCount++;
            }
          }
        }
        if(!(sum>1e-6))zeroWeightVertexCount++;
        else if(sum<0.98||sum>1.02)weightSumOutOfRangeVertexCount++;
      }
    }
    const jointWeightDataValid=!skinBound||(jointWeightPairValid&&zeroWeightVertexCount===0&&weightSumOutOfRangeVertexCount===0&&invalidJointValueCount===0&&invalidJointBindingCount===0);
    const actorBindingValid=(skinBound&&jointWeightDataValid)||rigidJointAttached;
    return{
      meshIndex,primitiveIndex,name:clean(mesh.name)||`mesh-${meshIndex}`,materialIndex:primitive.material??null,
      hasMaterial:Number.isInteger(primitive.material)&&primitive.material>=0&&primitive.material<materials.length,
      hasPosition:positionInfo.valid,
      hasNormals:normalInfo.valid&&normalCount===positionCount,
      hasUv:uvInfo.valid&&uvCount===positionCount,
      hasJointWeights:jointWeightPairValid,
      skinBound,rigidJointAttached,actorBindingValid,jointWeightDataValid,zeroWeightVertexCount,weightSumOutOfRangeVertexCount,invalidJointValueCount,invalidJointBindingCount,
      attributeAccessorReferencesValid:positionInfo.valid&&normalInfo.valid&&uvInfo.valid&&attributeShapesValid&&(!jointWeightPairPresent||jointWeightPairValid),
      attributeCountsConsistent:positionCount>0&&normalCount===positionCount&&uvCount===positionCount&&(!jointWeightPairPresent||(jointCount===positionCount&&weightCount===positionCount)),
      positionCount,normalCount,uvCount,jointCount,weightCount,
      morphTargetCount:Array.isArray(primitive.targets)?primitive.targets.length:0,
      declaredMorphNames:Array.isArray(mesh.extras?.targetNames)?mesh.extras.targetNames:[]
    };
  }));
  if(!primitives.length)issues.push('MESH_AUTHORING_REQUIRED');
  if(primitives.some(row=>row.hasPosition!==true||row.attributeAccessorReferencesValid!==true||row.attributeCountsConsistent!==true))issues.push('GLB_ACCESSOR_BINDING_INVALID');
  if([...document.buffers||[],...document.images||[]].some(row=>row.uri&&!String(row.uri).startsWith('data:')))issues.push('EXTERNAL_RESOURCE_MATERIALIZATION_REQUIRED');
  const skinRows=skins.map((skin,index)=>{
    const joints=Array.isArray(skin.joints)?skin.joints:[];
    const validJointCount=joints.filter(joint=>Number.isInteger(joint)&&joint>=0&&joint<nodes.length).length;
    const inverseBindMatrices=skin.inverseBindMatrices,ibmInfo=accessorInfo(inverseBindMatrices);
    const inverseBindMatricesValid=inverseBindMatrices===undefined||(ibmInfo.valid&&ibmInfo.type==='MAT4'&&ibmInfo.componentType===5126&&ibmInfo.count===joints.length);
    return {index,name:skin.name||`skin-${index}`,jointCount:joints.length,validJointCount,invalidJointCount:joints.length-validJointCount,inverseBindMatricesValid,inverseBindMatricesType:inverseBindMatrices===undefined?null:ibmInfo.type||null,inverseBindMatricesComponentType:inverseBindMatrices===undefined?null:ibmInfo.componentType||null};
  });
  if(skinRows.some(row=>row.jointCount<=0||row.invalidJointCount>0||row.inverseBindMatricesValid!==true))issues.push('GLB_SKIN_BINDING_INVALID');
  if(skins.length&&!meshSkinBindings.length)issues.push('GLB_MESH_SKIN_NODE_BINDING_REQUIRED');
  if(primitives.some(row=>row.skinBound&&row.jointWeightDataValid!==true))issues.push('GLB_SKIN_WEIGHT_DATA_INVALID');
  if(skins.length&&primitives.some(row=>row.actorBindingValid!==true))issues.push('GLB_ACTOR_MESH_BINDING_INVALID');
  const animations=(document.animations||[]).map((animation,index)=>{
    const channels=Array.isArray(animation.channels)?animation.channels:[];
    const samplers=Array.isArray(animation.samplers)?animation.samplers:[];
    const channelRows=channels.map((channel,channelIndex)=>{
      const samplerIndex=channel?.sampler;
      const sampler=Number.isInteger(samplerIndex)&&samplerIndex>=0&&samplerIndex<samplers.length?samplers[samplerIndex]:null;
      const inputAccessor=sampler?.input;
      const outputAccessor=sampler?.output;
      const inputInfo=accessorInfo(inputAccessor),outputInfo=accessorInfo(outputAccessor);
      const inputCount=accessorCount(inputAccessor);
      const outputCount=accessorCount(outputAccessor);
      const targetNode=channel?.target?.node;
      const targetPath=clean(channel?.target?.path).toLowerCase();
      const transformPath=['rotation','translation','scale'].includes(targetPath);
      const interpolation=clean(sampler?.interpolation||'LINEAR').toUpperCase();
      const outputMultiplier=interpolation==='CUBICSPLINE'?3:1;
      const sampleCountsCompatible=!transformPath||(inputCount>0&&outputCount===inputCount*outputMultiplier);
      const expectedOutputType=targetPath==='rotation'?'VEC4':targetPath==='translation'||targetPath==='scale'?'VEC3':null;
      const timeAccessorValid=Boolean(inputInfo.valid&&inputInfo.type==='SCALAR'&&inputInfo.componentType===5126&&accessorStrictlyIncreasing(inputInfo));
      let samplerValid=Boolean(sampler&&timeAccessorValid&&outputInfo.valid&&sampleCountsCompatible
        &&['LINEAR','STEP','CUBICSPLINE'].includes(interpolation)
        &&(!transformPath||outputInfo.type===expectedOutputType&&outputInfo.componentType===5126));
      const targetValid=Number.isInteger(targetNode)&&targetNode>=0&&targetNode<nodes.length&&['rotation','translation','scale','weights'].includes(targetPath);
      const jointTarget=targetValid&&jointNodeIndices.has(targetNode)&&transformPath;
      // 모션 · 채널 개수가 아니라 바이너리 키의 실제 변화를 측정한다. q/-q는 같은 회전이다.
      let valueChanged=false,finiteSamples=true;
      if(samplerValid&&transformPath){
        const dimensions=targetPath==='rotation'?4:3;
        let first=null;
        for(let frame=0;frame<inputCount;frame++){
          const valueIndex=frame*outputMultiplier+(interpolation==='CUBICSPLINE'?1:0);
          let value=Array.from({length:dimensions},(_,c)=>readAccessorComponent(outputInfo,valueIndex,c));
          if(!value.every(Number.isFinite)){finiteSamples=false;continue;}
          if(targetPath==='rotation'){
            const length=Math.hypot(...value);
            if(Math.abs(length-1)>.02){finiteSamples=false;continue;}
            value=value.map(n=>n/length);
            if(first&&first.reduce((sum,n,c)=>sum+n*value[c],0)<0)value=value.map(n=>-n);
          }
          if(!first)first=value;
          if(value.some((n,c)=>Math.abs(n-first[c])>1e-6))valueChanged=true;
          if(interpolation==='CUBICSPLINE'){
            for(const offset of [0,2])for(let c=0;c<dimensions;c++){
              const tangent=readAccessorComponent(outputInfo,frame*3+offset,c);
              if(!Number.isFinite(tangent))finiteSamples=false;
            }
            if(frame>0)for(const t of [.25,.5,.75]){
              const delta=readAccessorComponent(inputInfo,frame,0)-readAccessorComponent(inputInfo,frame-1,0);
              const t2=t*t,t3=t2*t;
              let sample=Array.from({length:dimensions},(_,c)=>
                (2*t3-3*t2+1)*readAccessorComponent(outputInfo,(frame-1)*3+1,c)
                +(t3-2*t2+t)*delta*readAccessorComponent(outputInfo,(frame-1)*3+2,c)
                +(-2*t3+3*t2)*readAccessorComponent(outputInfo,frame*3+1,c)
                +(t3-t2)*delta*readAccessorComponent(outputInfo,frame*3,c));
              if(!sample.every(Number.isFinite)){finiteSamples=false;continue;}
              if(targetPath==='rotation'){
                const length=Math.hypot(...sample);
                if(length<1e-8){finiteSamples=false;continue;}
                sample=sample.map(n=>n/length);
                if(first.reduce((sum,n,c)=>sum+n*sample[c],0)<0)sample=sample.map(n=>-n);
              }
              if(sample.some((n,c)=>Math.abs(n-first[c])>1e-6))valueChanged=true;
            }
          }
        }
        samplerValid=samplerValid&&finiteSamples;
      }
      let ancestor=parents.get(targetNode),articulatedJoint=false;
      const visited=new Set();
      while(ancestor!==undefined&&!visited.has(ancestor)){
        if(jointNodeIndices.has(ancestor)){articulatedJoint=true;break;}
        visited.add(ancestor);ancestor=parents.get(ancestor);
      }
      const measuredJointMotion=jointTarget&&samplerValid&&valueChanged;
      return {channelIndex,samplerIndex,targetNode,targetPath,inputCount,outputCount,interpolation,timeAccessorValid,samplerValid,targetValid,jointTarget,
        valueChanged,measuredJointMotion,articulatedJointMotion:measuredJointMotion&&articulatedJoint,valid:samplerValid&&targetValid};
    });
    const validChannels=channelRows.filter(row=>row.valid);
    const jointChannels=validChannels.filter(row=>row.jointTarget);
    const animatedJoints=unique(jointChannels.map(row=>String(row.targetNode)));
    return {
      index,name:animation.name||`animation-${index}`,channelCount:channels.length,samplerCount:samplers.length,
      validChannelCount:validChannels.length,invalidChannelCount:channelRows.length-validChannels.length,
      jointChannelCount:jointChannels.length,animatedJointCount:animatedJoints.length,
      movingJointCount:new Set(jointChannels.filter(row=>row.measuredJointMotion).map(row=>row.targetNode)).size,
      articulatedMovingJointCount:new Set(jointChannels.filter(row=>row.articulatedJointMotion).map(row=>row.targetNode)).size,
      jointMotionPaths:unique(jointChannels.map(row=>row.targetPath)),
      valid:channels.length>0&&samplers.length>0&&validChannels.length===channels.length,
      channels:channelRows
    };
  });
  if(animations.some(row=>row.valid!==true))issues.push('GLB_ANIMATION_SAMPLER_BINDING_INVALID');
  if(animations.some(row=>row.channels.some(channel=>channel.timeAccessorValid!==true)))issues.push('GLB_ANIMATION_TIME_ACCESSOR_INVALID');
  const inventory={
    meshCount:(document.meshes||[]).length,nodeCount:nodes.length,jointNodeCount:jointNodeIndices.size,meshNodeBindingCount:meshNodeBindings.length,meshSkinBindingCount:meshSkinBindings.length,rigidJointAttachedMeshNodeCount:meshNodeBindings.filter(row=>row.skinIndex===null&&row.rigidJointAttached===true).length,binaryChunkBytes:Number(binaryChunk?.length||0),primitives,
    nodes:nodes.map((node,index)=>({index,name:clean(node?.name)||`node-${index}`,joint:jointNodeIndices.has(index)})),
    materials:materialRows,geometry:geometryRows,spatial,surfaceDistribution,visibleGeometrySha256,
    resourceMetrics:{deploymentBytes:bytes.length,encodedBufferBytes:buffers.reduce((n,row)=>n+Number(row.byteLength||0),0),
      meshResources:(document.meshes||[]).length,textureResources:(document.images||[]).length,visiblePrimitiveInstances:boundedPrimitiveCount,
      runtimeMemoryBytes:null,loadingTimeMs:null,drawCalls:null,measurementScope:'STATIC_FILE_INVENTORY_RUNTIME_MEASUREMENTS_PENDING'},
    skins:skinRows,
    animations,
    invalidAnimationCount:animations.filter(row=>row.valid!==true).length,
    jointAnimationChannelCount:animations.reduce((sum,row)=>sum+row.jointChannelCount,0),
    animatedJointCount:new Set(animations.flatMap(animation=>animation.channels.filter(channel=>channel.valid&&channel.jointTarget).map(channel=>channel.targetNode))).size,
    articulatedMovingJointCount:new Set(animations.flatMap(animation=>animation.channels.filter(channel=>channel.valid&&channel.articulatedJointMotion).map(channel=>channel.targetNode))).size,
    requiredExtensions:document.extensionsRequired||[]
  };
  const requiredAuthoring=[];
  if(primitives.some(row=>!row.hasUv))requiredAuthoring.push('UV_UNWRAP_AND_TEXTURE_AUTHORING');
  if(primitives.some(row=>!row.hasNormals))requiredAuthoring.push('NORMALS_AND_SMOOTHING_REVIEW');
  if(!primitives.some(row=>row.morphTargetCount))requiredAuthoring.push('AUTHOR_MORPHS_WHEN_SHAPE_CUSTOMIZATION_NEEDED');
  if(!inventory.skins.length)requiredAuthoring.push('RIG_WHEN_ARTICULATION_NEEDED');
  if(!inventory.animations.length||inventory.jointAnimationChannelCount<=0)requiredAuthoring.push('AUTHOR_JOINT_ACTIONS_WHEN_MOTION_NEEDED');
  return freeze({status:issues.length?'AUTHORING_REQUIRED':'INSPECTED_RECONSTRUCTION_INPUT',path:relative,sourceHash,bytes:bytes.length,issues:unique(issues),inventory,requiredAuthoring,
    workflow:['PRESERVE_HASHED_ORIGINAL','INSPECT_SILHOUETTE_TOPOLOGY_AND_MATERIAL_BOUNDARIES','REUSE_BASE_AND_REBUILD_WEAK_FORMS','SCULPT_SECONDARY_ANATOMY_OR_CONSTRUCTION','CONFORM_PARTS_CLOTHING_AND_JOINTS','UV_BAKE_MATERIAL_SEPARATION_AND_CAUSAL_WEAR','RIG_MORPHS_EXPRESSIONS_AND_ACTION_POLISH','LOD_PLATFORM_VARIANTS_AND_REFERENCE_COMPARISON'],
    topologyAndDeformationStillNeedRenderedInspection:true,customizationBindingsMustUseActualNames:true,sourceMutationPerformed:false,generatedAsset:false,runtimeVerified:false});
}

export function evaluateCrossPlatform3dMasterGlb({repoRoot=process.cwd(),source={},family='',role=''}={}){
  const resolvedFamily=clean(family||source?.family||source?.category).toUpperCase();
  const resolvedRole=clean(role||source?.role||source?.subfamily).toUpperCase();
  const required=['CHARACTER','CREATURE'].includes(resolvedFamily)||isCrossPlatform3dActorType(resolvedRole);
  if(!required)return freeze({required:false,pass:true,status:'NOT_REQUIRED',blockers:freezeList([]),inspection:null});
  const masterPath=clean(source?.masterGlb||source?.meshArtifact||source?.path);
  const sourcePath=clean(source?.path);
  const masterHash=clean(source?.masterGlbHash||source?.masterGlbSha256||source?.masterSourceHash||(sourcePath&&sourcePath===masterPath?source?.sourceHash:''));
  const inspection=inspectVibeSourceGlb({repoRoot,source:{path:masterPath,...(masterHash?{sourceHash:masterHash}:{})}});
  const blockers=[];
  const inv=inspection?.inventory||{};
  const primitives=Array.isArray(inv.primitives)?inv.primitives:[];
  const normalizedRole=clean(source?.role||resolvedRole).toUpperCase().replace(/[\\s-]+/g,'_');
  const explicitCharacterRole=resolvedFamily==='CHARACTER'&&normalizedRole&&!['CHARACTER','HUMANOID','ACTOR'].includes(normalizedRole);
  const explicitCreatureRole=resolvedFamily==='CREATURE'&&normalizedRole&&!['CREATURE','MONSTER','ACTOR'].includes(normalizedRole);
  const roleMotionRequirement=explicitCharacterRole?createVibeNpcRoleMotionRequirement({role:normalizedRole}):null;
  const resolvedNpcRole=clean(roleMotionRequirement?.role).toUpperCase();
  const requiredRoleMotionClips=explicitCharacterRole?freezeList(VIBE_NPC_ROLE_MOTION_REQUIREMENTS.roleRequiredClips?.[resolvedNpcRole]||[]):freezeList([]);
  const creatureRoleMotionClips=Object.freeze({
    ENEMY:Object.freeze(['IDLE','LOCOMOTION','ATTACK','HIT_OR_STAGGER','DEATH']),
    ELITE:Object.freeze(['IDLE','LOCOMOTION','ATTACK','SPECIAL_ATTACK','HIT_OR_STAGGER','DEATH']),
    MINI_BOSS:Object.freeze(['IDLE','LOCOMOTION','ATTACK','SPECIAL_ATTACK','THREAT_OR_INTRO','HIT_OR_STAGGER','DEATH']),
    BOSS:Object.freeze(['IDLE','LOCOMOTION','ATTACK','SPECIAL_ATTACK','THREAT_OR_INTRO','HIT_OR_STAGGER','DEATH']),
    RAID_BOSS:Object.freeze(['IDLE','LOCOMOTION','ATTACK','SPECIAL_ATTACK','THREAT_OR_INTRO','HIT_OR_STAGGER','DEATH']),
    PET:Object.freeze(['IDLE','LOCOMOTION','REACT','HIT_OR_STAGGER','DEATH']),
    MOUNT:Object.freeze(['IDLE','LOCOMOTION','REACT','HIT_OR_STAGGER']),
    SUMMON:Object.freeze(['IDLE','ACTION_OR_ATTACK','DEATH'])
  });
  const resolvedCreatureRole=explicitCreatureRole&&creatureRoleMotionClips[normalizedRole]?normalizedRole:null;
  const requiredCreatureMotionClips=resolvedCreatureRole?freezeList(creatureRoleMotionClips[resolvedCreatureRole]):freezeList([]);
  const animationNames=(inv.animations||[]).map(row=>clean(row?.name).toUpperCase().replace(/[^A-Z0-9]+/g,'_')).filter(Boolean);
  const clipAliases=clip=>{
    const key=clean(clip).toUpperCase();
    const map={
      JOG_OR_RUN:['JOG','RUN','MOVE'],LOOK_AROUND:['LOOK','SCAN'],HIT:['HIT','HURT','STAGGER','DAMAGE'],DEATH:['DEATH','DEAD','DIE'],
      DEATH_SEQUENCE:['DEATH','DEAD','DIE'],ATTACK_LIGHT:['ATTACK','LIGHT_ATTACK'],ATTACK_HEAVY:['ATTACK','HEAVY_ATTACK'],ATTACK_ANTICIPATION:['ATTACK'],
      BASIC_ATTACK_SET:['ATTACK','BASIC_ATTACK'],SPECIAL_ATTACK_SET:['SPECIAL','SKILL','CAST','ABILITY'],GUARD_BREAK:['BREAK','STAGGER','GUARD_BREAK'],
      IDLE:['IDLE'],LOCOMOTION:['WALK','RUN','JOG','MOVE','STRAFE','CLIMB','FLY','SWIM','HOP','CRAWL','LOCOMOTION'],
      ATTACK:['ATTACK','BITE','CLAW','SWIPE','STRIKE','PUNCH','SLASH','CHARGE'],
      SPECIAL_ATTACK:['SPECIAL','SKILL','CAST','ABILITY','POUNCE','WEB_CAST','BREATH','SLAM','SPIT'],
      THREAT_OR_INTRO:['THREAT','INTRO','ROAR','ENRAGE','ALERT'],HIT_OR_STAGGER:['HIT','HURT','STAGGER','DAMAGE','FLINCH'],
      REACT:['REACT','LOOK','EMOTE','INTERACT','HAPPY'],ACTION_OR_ATTACK:['ACTION','ATTACK','CAST','ABILITY','BITE','STRIKE'],
      WORK_IDLE:['IDLE','WORK'],WORK_LOOP:['WORK'],FARM_WORK_LOOP:['WORK','FARM'],TRADE_INTERACTION:['TRADE','INTERACT'],PRESENT_ITEM:['PRESENT','INTERACT'],
      REWARD_HANDOFF:['REWARD','INTERACT'],REACT_TO_PLAYER:['REACT','INTERACT'],REVIVE_HELP:['REVIVE','HELP'],COMBAT_READY:['COMBAT','READY','IDLE'],
      FAILED_ATTACK_RECOVERY:['RECOVERY','ATTACK'],RETURN_IDLE:['IDLE'],FACE_PLAYER:['TURN','INTERACT'],HEAD_GAZE:['LOOK','TURN']
    };
    return unique([key,...(map[key]||[])]).map(value=>value.replace(/[^A-Z0-9]+/g,'_'));
  };
  const animationMatchesClip=clip=>clipAliases(clip).some(alias=>animationNames.some((name,index)=>{
    if(name!==alias&&!name.includes(alias))return false;
    // 정지 대기/가드 포즈는 허용하되 공격·이동·스킬은 이름만 있는 클립으로 충족하지 못한다.
    const hold=/^(?:IDLE|WORK_IDLE|COMBAT_READY|BLOCK_HOLD|GUARD_HOLD)$/.test(clean(clip).toUpperCase());
    return hold||Number(inv.animations[index]?.articulatedMovingJointCount||0)>0;
  }));
  const missingRoleMotionClips=requiredRoleMotionClips.filter(clip=>!animationMatchesClip(clip));
  const missingCreatureRoleMotionClips=requiredCreatureMotionClips.filter(clip=>!animationMatchesClip(clip));
  const socketMatchers={
    HAND:[/(?:^|_)(?:RIGHT_)?HAND(?:_|$)/i,/(?:GRIP|WRIST)/i],BACK:[/(?:BACK|SPINE|CHEST)/i],HIP:[/(?:HIP|PELVIS|WAIST)/i],
    SHIELD:[/(?:SHIELD|OFFHAND|LEFT_HAND|HAND_L)/i],TOOL:[/(?:TOOL|WEAPON|GRIP|RIGHT_HAND|HAND_R)/i]
  };
  const nodeNames=(inv.nodes||[]).map(row=>clean(row?.name));
  const attachmentSocketCoverage=Object.fromEntries(Object.entries(socketMatchers).map(([socket,matchers])=>[socket,nodeNames.some(name=>matchers.some(re=>re.test(name)))]));
  const missingAttachmentSocketBasis=explicitCharacterRole?Object.entries(attachmentSocketCoverage).filter(([,present])=>!present).map(([socket])=>socket):[];
  if(!/\.glb$/i.test(clean(inspection?.path)))blockers.push('MASTER_GLB_PATH_REQUIRED');
  if(inspection?.status!=='INSPECTED_RECONSTRUCTION_INPUT')blockers.push(...(inspection?.issues||['MASTER_GLB_INSPECTION_REQUIRED']));
  if(!Number(inv.meshCount||0)||!primitives.length)blockers.push('MASTER_GLB_MESH_REQUIRED');
  if(primitives.some(row=>row.hasNormals!==true))blockers.push('MASTER_GLB_NORMALS_REQUIRED');
  if(primitives.some(row=>row.hasUv!==true))blockers.push('MASTER_GLB_UV0_REQUIRED');
  if(!(inv.materials||[]).length||primitives.some(row=>row.hasMaterial!==true))blockers.push('MASTER_GLB_MATERIAL_REQUIRED');
  if(primitives.length&&!primitives.some(row=>{const m=inv.materials?.[row.materialIndex];return m&&(m.alphaMode==='OPAQUE'||m.baseColorFactor?.[3]>=(m.alphaMode==='MASK'?m.alphaCutoff:.01));}))blockers.push('MASTER_GLB_VISIBLE_MATERIAL_REQUIRED');
  if(primitives.some(row=>row.hasPosition!==true||row.attributeAccessorReferencesValid!==true||row.attributeCountsConsistent!==true))blockers.push('MASTER_GLB_ACCESSOR_BINDING_REQUIRED');
  if(!(inv.skins||[]).length||Number(inv.jointNodeCount||0)<=0||(inv.skins||[]).some(row=>Number(row.jointCount||0)<=0||Number(row.invalidJointCount||0)>0||row.inverseBindMatricesValid!==true))blockers.push('MASTER_GLB_SKIN_SKELETON_REQUIRED');
  if(Number(inv.meshSkinBindingCount||0)<=0||!primitives.some(row=>row.skinBound===true&&row.hasJointWeights===true))blockers.push('MASTER_GLB_SKIN_BINDING_REQUIRED');
  if(primitives.some(row=>row.actorBindingValid!==true))blockers.push('MASTER_GLB_ACTOR_MESH_BINDING_REQUIRED');
  if(primitives.some(row=>row.skinBound===true&&row.jointWeightDataValid!==true))blockers.push('MASTER_GLB_JOINT_WEIGHTS_REQUIRED');
  if(!(inv.animations||[]).length||Number(inv.invalidAnimationCount||0)>0||Number(inv.jointAnimationChannelCount||0)<=0||Number(inv.animatedJointCount||0)<=0)blockers.push('MASTER_GLB_ANIMATION_REQUIRED');
  if((inv.animations||[]).length&&Number(inv.articulatedMovingJointCount||0)<=0)blockers.push('MASTER_GLB_ARTICULATED_JOINT_MOTION_REQUIRED');
  if(explicitCharacterRole&&missingRoleMotionClips.length)blockers.push('MASTER_GLB_ROLE_MOTION_REQUIRED');
  if(explicitCreatureRole&&missingCreatureRoleMotionClips.length)blockers.push('MASTER_GLB_CREATURE_ROLE_MOTION_REQUIRED');
  if(explicitCharacterRole&&missingAttachmentSocketBasis.length)blockers.push('MASTER_GLB_ATTACHMENT_SOCKET_BASIS_REQUIRED');
  const uniqueBlockers=unique(blockers);
  return freeze({
    version:1,required:true,pass:uniqueBlockers.length===0,
    status:uniqueBlockers.length?'MASTER_GLB_REPAIR_REQUIRED':'MASTER_GLB_STATIC_QA_PASS',
    family:resolvedFamily||null,role:resolvedRole||null,path:inspection?.path||null,sourceHash:inspection?.sourceHash||null,
    blockers:freezeList(uniqueBlockers),inspection,
    roleMotionContractRequired:explicitCharacterRole||explicitCreatureRole,roleMotionRole:resolvedNpcRole||resolvedCreatureRole||null,requiredRoleMotionClips,missingRoleMotionClips:freezeList(missingRoleMotionClips),
    creatureRoleMotionRequired:explicitCreatureRole,requiredCreatureMotionClips,missingCreatureRoleMotionClips:freezeList(missingCreatureRoleMotionClips),
    attachmentSocketBasisRequired:explicitCharacterRole,attachmentSocketCoverage:freeze(attachmentSocketCoverage),missingAttachmentSocketBasis:freezeList(missingAttachmentSocketBasis),
    platformNativeBindingStillRequired:true,runtimeVerificationStillRequired:true,
    primitivePartAssemblyPrototypeOnly:true
  });
}

const ROBLOX_EXISTING_ASSET_TYPE_RULES=Object.freeze([
  {types:['audio'],re:/(?:audio|sound|bgm|music|battle|boss|hit|skill|levelup|victory)/i},
  {types:['animation'],re:/(?:animation|anim|motion|idle|walk|run|attack|death)/i},
  {types:['character'],re:/(?:character|player|hero|npc|armor|outfit|avatar)/i},
  {types:['enemy'],re:/(?:enemy|monster|boss|creature|wolf|goblin|beast)/i},
  {types:['effect'],re:/(?:vfx|effect|particle|trail|beam|aura)/i},
  {types:['ui'],re:/(?:ui|hud|icon|button|panel)/i},
  {types:['item'],re:/(?:weapon|sword|spear|axe|hammer|bow|gun|staff|shield|item|tool)/i},
  {types:['prop','background'],re:/(?:nature|city|dungeon|portal|house|building|tree|rock|forest|village|environment|terrain|prop|decor)/i}
]);
function inferRobloxExistingAssetTypes(label=''){
  const value=clean(label);
  for(const rule of ROBLOX_EXISTING_ASSET_TYPE_RULES)if(rule.re.test(value))return rule.types;
  return[];
}
function walkRobloxSourceFiles(root){
  if(!fs.existsSync(root))return[];
  const out=[];
  const visit=dir=>{
    for(const entry of fs.readdirSync(dir,{withFileTypes:true})){
      const full=path.join(dir,entry.name);
      if(entry.isDirectory())visit(full);
      else if(entry.isFile()&&/\.(?:lua|luau|json)$/i.test(entry.name))out.push(full);
    }
  };
  visit(root);
  return out;
}
export function discoverExistingRobloxGameAssets({repoRoot=process.cwd(),gameId=''}={}){
  const id=clean(gameId);
  if(!id)return freezeList([]);
  const root=path.join(repoRoot,'roblox-games',id);
  if(!fs.existsSync(root))return freezeList([]);
  const discovered=new Map();
  const add=(assetId,label,file)=>{
    const numeric=clean(assetId);
    const types=inferRobloxExistingAssetTypes(label);
    if(!/^\d{6,}$/.test(numeric)||!types.length)return;
    const relative=path.relative(repoRoot,file).replaceAll('\\','/');
    const key=`${numeric}|${types.join(',')}`;
    if(discovered.has(key))return;
    discovered.set(key,freeze({
      id:`same-game-roblox-${id}-${clean(label).toLowerCase().replace(/[^a-z0-9]+/g,'-').replace(/^-+|-+$/g,'').slice(0,40)||'asset'}-${numeric}`,
      name:clean(label)||`Roblox asset ${numeric}`,
      path:relative,
      types:freezeList(types),
      tags:freezeList(unique([clean(label),...types,'roblox','same-game-existing'])),
      license:'SAME_GAME_EXISTING_REFERENCE',
      source:relative,
      downloaded:true,
      platforms:freezeList(['roblox']),
      robloxAssetId:numeric,
      sameGameExistingRoblox:true,
      runtimeVerificationState:'SOURCE_BOUND_UNVERIFIED',
      verifiedCompanyReusable:false
    }));
  };
  for(const file of walkRobloxSourceFiles(root)){
    const text=fs.readFileSync(file,'utf8');
    for(const line of text.split(/\r?\n/)){
      for(const match of line.matchAll(/([A-Za-z][A-Za-z0-9_]*)\s*=\s*["']rbxassetid:\/\/(\d{6,})["']/g))add(match[2],match[1],file);
      for(const match of line.matchAll(/([A-Za-z][A-Za-z0-9_]*)\s*=\s*(\d{6,})\b/g))add(match[2],match[1],file);
    }
  }
  return freezeList([...discovered.values()]);
}
const readJson=(file,fallback={})=>fs.existsSync(file)?JSON.parse(fs.readFileSync(file,'utf8')):fallback;

// [연습→실전] 비검증 연습 기록은 기존 그래픽 제작 방법 선택에만 반영한다.
export function summarizeVibeVisualPractice(stats={}){
  const allowed=new Set(['PROP','ITEM','UI','WEAPON','TOOL','MATERIAL','ENVIRONMENT','BUILDING','CHARACTER','CREATURE','MOTION','VFX']);
  const families=[];
  if(!stats||typeof stats!=='object'||Array.isArray(stats))return freeze({ready:false,families:freezeList([]),authority:'PRACTICE_ADVISORY_ONLY',runtimeVerified:false,gameApplied:false,positiveMasteryAllowed:false});
  for(const [family,entries] of Object.entries(stats).slice(0,64)){
    if(!allowed.has(family)||!entries||typeof entries!=='object'||Array.isArray(entries))continue;
    const arms=[];
    for(const [name,s] of Object.entries(entries).slice(0,96)){
      if(!/^[a-z_]{3,32}:(?:soft|strong)$/.test(name)||!s||typeof s!=='object')continue;
      const n=Number(s.n),keep=Number(s.keep),gainSum=Number(s.gainSum);
      if(!Number.isSafeInteger(n)||n<5||n>10000000||!Number.isSafeInteger(keep)||keep<0||keep>n||!Number.isFinite(gainSum)||Math.abs(gainSum)>1e9)continue;
      const arm={name,samples:n,meanGain:+(gainSum/n).toFixed(3),keepRate:+(keep/n).toFixed(3)};
      if(family==='UI'){
        const designSamples=Number(s.designSamples),designSum=Number(s.designScoreSum);
        const issues=[s.fontIssues,s.bindingIssues,s.touchSpacingIssues].map(Number);
        const measured=Number.isSafeInteger(designSamples)&&designSamples>=3&&designSamples<=n&&
          Number.isFinite(designSum)&&designSum>=0&&designSum<=designSamples*100&&
          issues.every(x=>Number.isSafeInteger(x)&&x>=0&&x<=n);
        const meanDesign=measured?+(designSum/designSamples).toFixed(3):null;
        arm.designSamples=measured?designSamples:0;
        arm.meanDesign=meanDesign;
        arm.designMeasured=measured;
        arm.qualitySafe=measured&&meanDesign>=92&&issues.every(x=>x===0);
        arm.designAuthority='SYNTHETIC_ADVISORY_NOT_RUNTIME_PASS';
      }
      arms.push(arm);
    }
    const recommended=arms.filter(a=>a.meanGain>0&&a.keepRate>=0.5&&
      (family!=='UI'||a.qualitySafe)).sort((a,b)=>b.meanGain-a.meanGain||b.keepRate-a.keepRate).slice(0,3);
    const avoid=arms.filter(a=>a.keepRate<0.2||
      (family==='UI'&&a.designMeasured&&!a.qualitySafe)).sort((a,b)=>a.keepRate-b.keepRate||a.meanGain-b.meanGain).slice(0,3);
    if(recommended.length||avoid.length)families.push(freeze({family,recommended:freezeList(recommended.map(a=>freeze(a))),avoid:freezeList(avoid.map(a=>freeze(a)))}));
  }
  return freeze({ready:families.length>0,families:freezeList(families),authority:'PRACTICE_ADVISORY_ONLY',productionCandidate:false,runtimeVerified:false,gameApplied:false,positiveMasteryAllowed:false});
}
function normalizeAssetProductionTarget(value=''){
  const target=clean(value).toLowerCase();
  if(!target)return'';
  if(['roblox','로블록스'].includes(target))return'roblox';
  if(['unity','unity-android','android','유니티','안드로이드','apk'].includes(target))return'unity';
  if(['web','mobile-web','browser','웹','브라우저','unity-web','unity-web-validation'].includes(target))return'web';
  if(['uefn','fortnite','fortnite-uefn','포트나이트'].includes(target))return'fortnite-uefn';
  return target;
}
function resolveAssetProductionTarget({target='',task={},repoRoot=process.cwd()}={}){
  const explicit=normalizeAssetProductionTarget(target||task.target||task.targetPlatform||task.initialTargetPlatform);
  if(explicit)return freeze({target:explicit,source:'TASK_OR_CALLER',explicit:true});
  const roadmap=readJson(path.join(repoRoot,'company-learning','platform-release-roadmap.json'),{});
  const directive=readJson(path.join(repoRoot,'company-directive.json'),{});
  const configured=normalizeAssetProductionTarget(roadmap?.gameSeed?.initialTargetPlatform||directive?.gameSeed?.initialTargetPlatform||'ROBLOX');
  const resolved=['roblox','unity'].includes(configured)?configured:'roblox';
  return freeze({target:resolved,source:'CENTRAL_POLICY_INITIAL_NATIVE_TARGET',explicit:false});
}
const highEndVisualContract=repoRoot=>readJson(path.join(repoRoot,'company-learning','platform-release-roadmap.json'),{})?.assetProductionParallelContract?.highEndVisualProductionContract||{};
const companyGraphicsLibraryContract=repoRoot=>readJson(path.join(repoRoot,'company-learning','platform-release-roadmap.json'),{})?.assetProductionParallelContract?.companyGraphicsLibrary24h||{};

const COMMON_PACK_DOMAIN_BY_ID=freeze({
  'roblox-common-ui-v1':'UI',
  'roblox-common-items-v1':'ITEM',
  'roblox-common-tools-v1':'WEAPON',
  'roblox-common-character-gear-v1':'CHARACTER_GEAR',
  'roblox-common-skill-v1':'SKILL',
  'roblox-common-vfx-v1':'VFX',
  'roblox-common-motion-v1':'MOTION',
  'roblox-common-materials-v1':'MATERIAL',
  'roblox-common-environment-v1':'ENVIRONMENT',
  'roblox-common-building-v1':'BUILDING',
  'roblox-common-world-props-v1':'WORLD_PROP',
  'roblox-common-creature-parts-v1':'CREATURE',
  'roblox-common-foliage-v1':'FOLIAGE',
  'roblox-common-presentation-v1':'PRESENTATION'
});

function commonCatalogFiles(repoRoot){
  const root=path.join(repoRoot,'assets','roblox');
  let dirs=[];
  try{dirs=fs.readdirSync(root,{withFileTypes:true});}catch{return[];}
  return dirs
    .filter(entry=>entry.isDirectory()&&entry.name.startsWith('common-'))
    .map(entry=>path.join(root,entry.name,'catalog.json'))
    .filter(file=>fs.existsSync(file))
    .sort();
}

function companySeedRows(repoRoot){
  const root=path.join(repoRoot,'artbook-submissions');
  let dirs=[];
  try{dirs=fs.readdirSync(root,{withFileTypes:true});}catch{return[];}
  return dirs
    .filter(entry=>entry.isDirectory()&&entry.name.startsWith('seed-'))
    .map(entry=>({name:entry.name,file:path.join(root,entry.name,'current.json')}))
    .filter(row=>fs.existsSync(row.file))
    .sort((a,b)=>a.name.localeCompare(b.name))
    .map(row=>{
      const value=readJson(row.file,{});
      return{
        gameId:value.gameId||row.name,
        gameName:value.gameName||value.designCore?.identity||value.content?.identity,
        identity:value.designCore?.identity||value.content?.identity,
        genre:value.genre||value.designCore?.genre||value.content?.genre,
        coreFun:value.designCore?.coreFun,
        coreLoop:value.designCore?.coreLoop||value.content?.coreLoop||[],
        signatureSystems:value.designCore?.signatureSystems||value.content?.signatureSystems||[],
        progressionDirection:value.designCore?.progressionDirection||value.content?.progressionDirection,
        visualDirection:value.designCore?.visualDirection||value.content?.visualDirection,
        mobileUx:value.designCore?.mobileUx
      };
    });
}

const commonCatalogRows=catalog=>Array.isArray(catalog?.atoms)?{key:'atoms',rows:catalog.atoms}:
  Array.isArray(catalog?.items)?{key:'items',rows:catalog.items}:{key:'',rows:[]};
const catalogIdentity=row=>clean(row?.atomId||row?.assetId);
const catalogSlug=value=>clean(value).toLowerCase().replace(/[^a-z0-9]+/g,'-').replace(/^-+|-+$/g,'');

function inferRegistryIdPrefix(packId,registryRows=[]){
  const counts=new Map();
  for(const row of registryRows){
    const identity=clean(row?.atomId||row?.assetId);
    const slug=catalogSlug(identity);
    if(!slug||!clean(row?.id).endsWith(slug))continue;
    const prefix=clean(row.id).slice(0,-slug.length);
    counts.set(prefix,(counts.get(prefix)||0)+1);
  }
  return [...counts.entries()].sort((a,b)=>b[1]-a[1]||a[0].localeCompare(b[0]))[0]?.[0]||
    clean(packId).replace(/-v\d+$/,'')+'-';
}

function registryRowTags(row={},catalogRow={}){
  return unique([
    ...(Array.isArray(row.tags)?row.tags:[]),
    catalogRow.atomId,catalogRow.assetId,catalogRow.subfamily,catalogRow.role,catalogRow.systemRole,
    catalogRow.itemRole,catalogRow.toolRole,catalogRow.gearRole,catalogRow.creatureRole,
    catalogRow.environmentRole,catalogRow.buildingRole,catalogRow.worldRole,catalogRow.familyRootId,
    ...(Array.isArray(catalogRow.systemRoles)?catalogRow.systemRoles:[]),
    ...(Array.isArray(catalogRow.presentationRoles)?catalogRow.presentationRoles:[])
  ]);
}

function synchronizeCatalogRows({registry,catalog,assetById=null,assetsByPackId=null}){
  const packId=clean(catalog.packId);
  const pack=assetById instanceof Map?assetById.get(packId):registry.assets.find(row=>row.id===packId);
  if(!pack)return{packId,changed:false,count:0,rowIds:[]};
  const packBefore=JSON.stringify(pack);
  let changed=false;
  const {key,rows}=commonCatalogRows(catalog);
  const currentRows=assetsByPackId instanceof Map
    ?(assetsByPackId.get(packId)||[]).filter(row=>row.id!==packId)
    :registry.assets.filter(row=>row.packId===packId&&row.id!==packId);
  const prefix=inferRegistryIdPrefix(packId,currentRows);
  const template=currentRows.find(row=>catalogIdentity(row))||currentRows[0]||pack;
  const activeIds=new Set();
  const rowIds=[];

  for(const catalogRow of rows){
    const identity=catalogIdentity(catalogRow);
    if(!identity)continue;
    const slug=catalogSlug(identity);
    const id=prefix+slug;
    activeIds.add(id);rowIds.push(id);
    let row=assetById instanceof Map?assetById.get(id):registry.assets.find(asset=>asset.id===id);
    const previousPackId=row?.packId;
    const rowBefore=row?JSON.stringify(row):null;
    const verifiedState=row?{
      productionVerified:row.productionVerified===true,
      verifiedCompanyReusable:row.verifiedCompanyReusable===true,
      runtimeVerificationState:row.runtimeVerificationState||'PENDING_STUDIO'
    }:{productionVerified:false,verifiedCompanyReusable:false,runtimeVerificationState:'PENDING_STUDIO'};
    if(!row){
      row=JSON.parse(JSON.stringify(template));
      row.id=id;
      for(const field of ['internalAuditScore','internalAuditGrade','internalAuditEvidence','sourceHash','sourceSha256','runtimeEvidence','verificationEvidence'])delete row[field];
      row.consumerGameIds=[];
      registry.assets.push(row);
      if(assetById instanceof Map&&!assetById.has(id))assetById.set(id,row);
      if(assetsByPackId instanceof Map){
        let packRows=assetsByPackId.get(packId);
        if(!packRows){packRows=[];assetsByPackId.set(packId,packRows);}
        packRows.push(row);
      }
      changed=true;
    }
    row.packId=packId;
    if(rowBefore!==null&&assetsByPackId instanceof Map&&previousPackId!==packId){
      const previousRows=assetsByPackId.get(previousPackId);
      if(previousRows){
        const index=previousRows.indexOf(row);
        if(index>=0)previousRows.splice(index,1);
      }
      let packRows=assetsByPackId.get(packId);
      if(!packRows){packRows=[];assetsByPackId.set(packId,packRows);}
      if(!packRows.includes(row))packRows.push(row);
    }
    row.catalogActive=true;
    row.catalogState='ACTIVE';
    row.catalogVersion=catalog.version;
    row.title=clean(catalogRow.name)||('Roblox 공용 '+identity);
    row.category=row.category||catalog.family;
    row.family=row.family||catalog.family;
    row.platform=row.platform||catalog.platform||'ROBLOX';
    row.productionVerified=row.productionVerified===true;
    row.verifiedCompanyReusable=row.verifiedCompanyReusable===true;
    row.runtimeVerificationState=row.productionVerified===true?row.runtimeVerificationState||'VERIFIED':row.runtimeVerificationState||'PENDING_STUDIO';

    for(const [field,value] of Object.entries(catalogRow)){
      if(field==='source')continue;
      row[field]=Array.isArray(value)?[...value]:value&&typeof value==='object'?JSON.parse(JSON.stringify(value)):value;
    }
    // 카탈로그 등록/복제는 기존 런타임 검증 증거를 만들거나 승격하지 않는다.
    Object.assign(row,verifiedState);
    row.tags=registryRowTags(row,catalogRow);
    const hint={...(row.bindingHint||{})};
    hint.gameScope=hint.gameScope||'ALL_ROBLOX_GAMES';
    hint.family=row.family;
    for(const field of ['atomId','assetId','subfamily','factory','role','systemRole','itemRole','toolRole','gearRole','creatureRole','environmentRole','buildingRole','worldRole','familyRootId']){
      if(row[field]!=null)hint[field]=row[field];
    }
    if(Array.isArray(row.systemRoles))hint.systemRoles=[...row.systemRoles];
    row.bindingHint=hint;
    if(rowBefore!==null&&rowBefore!==JSON.stringify(row))changed=true;
  }

  for(const row of currentRows){
    if(catalogIdentity(row)&&!activeIds.has(row.id)){
      if(row.catalogActive!==false||row.catalogState!=='STALE_CATALOG_ROW_REVIEW'||row.automaticDeletionForbidden!==true)changed=true;
      row.catalogActive=false;
      row.catalogState='STALE_CATALOG_ROW_REVIEW';
      row.automaticDeletionForbidden=true;
    }
  }

  const count=rows.length;
  if(catalog.title)pack.title=catalog.title;
  pack.catalogVersion=catalog.version;
  pack.catalogRowKey=key||null;
  pack.catalogRowCount=count;
  if(key==='items'){
    pack.itemCount=count;
    if('assetCount' in pack)pack.assetCount=count;
  }else if(key==='atoms'){
    if('motionCount' in pack)pack.motionCount=count;
    if('componentCount' in pack)pack.componentCount=count;
    if('assetCount' in pack||!('motionCount' in pack)&&!('componentCount' in pack))pack.assetCount=count;
    if('registryAtomCount' in pack)pack.registryAtomCount=count;
  }
  if(Number.isFinite(Number(catalog.recipeCount)))pack.recipeCount=Number(catalog.recipeCount);
  if(Array.isArray(catalog.terrainCompositions))pack.terrainCompositionCount=catalog.terrainCompositions.length;
  if(Array.isArray(catalog.biomes))pack.biomeCount=catalog.biomes.length;
  if(Array.isArray(catalog.environmentStateContract?.states))pack.environmentStateCount=catalog.environmentStateContract.states.length;
  if(Array.isArray(catalog.backgroundCompositionContract?.layers))pack.backgroundDepthLayerCount=catalog.backgroundCompositionContract.layers.length;
  if(Number.isFinite(Number(catalog.vectorIconCount)))pack.vectorIconCount=Number(catalog.vectorIconCount);
  for(const [field,value] of Object.entries(catalog.deepSystemContract||{})){
    if(field!=='componentCount'&&/ComponentCount$/.test(field)&&Number.isFinite(Number(value)))pack[field]=Number(value);
  }
  if(!key){
    const declared=unique([
      ...(catalog.systemDepthContract?.currentDeclaredComponents||[]),
      ...(catalog.loadingElements||[]),
      ...(catalog.introModes||[])
    ]);
    if(declared.length)pack.presentationComponentCount=declared.length;
  }
  if(packBefore!==JSON.stringify(pack))changed=true;
  return{packId,changed,count,rowIds,key};
}

function catalogFingerprint(catalogs=[]){
  return crypto.createHash('sha256').update(JSON.stringify(catalogs.map(row=>({
    path:row.path,packId:row.catalog.packId,version:row.catalog.version,title:row.catalog.title,
    rows:commonCatalogRows(row.catalog).rows,
    systemDepthContract:row.catalog.systemDepthContract,
    recipeCount:row.catalog.recipeCount,
    terrainCompositions:row.catalog.terrainCompositions,
    environmentStateContract:row.catalog.environmentStateContract
  })))).digest('hex');
}

function collectCommonCatalogAudioRoles(catalogRows=[]){
  const roles=new Set();
  const add=value=>{
    if(Array.isArray(value)){for(const item of value)add(item);return;}
    if(typeof value==='string'&&clean(value))roles.add(clean(value).toUpperCase());
  };
  const walk=value=>{
    if(Array.isArray(value)){for(const item of value)walk(item);return;}
    if(!value||typeof value!=='object')return;
    for(const [key,child] of Object.entries(value)){
      if(/(?:audio|sound).*role|role.*(?:audio|sound)/i.test(key))add(child);
      if(child&&typeof child==='object')walk(child);
    }
  };
  for(const row of catalogRows||[]){
    const catalog=row?.catalog||row||{};
    for(const group of Object.values(catalog?.ambientSoundscapeContract?.sourceGroups||{}))add(group);
    for(const group of Object.values(catalog?.ambientSoundscapeContract?.biomeSoundscapes||{}))add(group);
    walk(catalog);
  }
  return [...roles].sort();
}


const SOURCE_CONSUMER_EXTENSIONS=new Set(['.lua','.luau','.json','.js','.mjs','.cjs','.ts','.tsx','.cs','.html','.css','.xml','.toml','.yaml','.yml']);
const SOURCE_CONSUMER_SKIP_DIRS=new Set(['.git','node_modules','Library','Temp','obj','bin','build','dist','Logs','UserSettings','.cache']);

function sourceConsumerPath(value=''){
  return clean(value).replaceAll('\\','/').replace(/^\/+/,'').replace(/^\.\//,'').replace(/\/+/g,'/');
}
function currentAssetConsumerIds(asset={}){
  return unique([...(asset.consumerGameIds||[]),...(asset.sourceBoundConsumerGameIds||[])]);
}
const ASSET_SUPPLY_DECISIONS=Object.freeze(['USE','ADAPT','IMPROVE','ACQUIRE_ADAPT','AUTHOR','HOLD']);
const ASSET_DOMAIN_TO_FAMILIES=Object.freeze({
  CHARACTER_GEAR:Object.freeze(['CHARACTER']),
  CREATURE:Object.freeze(['CREATURE']),
  BUILDING:Object.freeze(['BUILDING']),
  ENVIRONMENT:Object.freeze(['ENVIRONMENT']),
  WEAPON:Object.freeze(['WEAPON']),
  ITEM:Object.freeze(['PROP','WEAPON']),
  SKILL:Object.freeze(['SKILL']),
  MATERIAL:Object.freeze(['MATERIAL']),
  AUDIO:Object.freeze(['AUDIO']),
  VFX:Object.freeze(['VFX']),
  UI:Object.freeze(['UI']),
  MOTION:Object.freeze(['MOTION']),
  WORLD_PROP:Object.freeze(['PROP']),
  FOLIAGE:Object.freeze(['ENVIRONMENT','PROP']),
  PRESENTATION:Object.freeze(['UI','VFX','AUDIO'])
});
const ASSET_REQUIREMENT_FAMILY_RULES=Object.freeze([
  // 캐릭터·액션·스킬·모션을 기존 게임의 실제 시각 수요로 해석한다. 게임 규칙에는 관여하지 않는다.
  Object.freeze({re:/(?:character|avatar|humanoid|hero|npc|캐릭터|케릭터|플레이어|주인공|동료)/i,families:Object.freeze(['CHARACTER','MOTION'])}),
  Object.freeze({re:/(?:skill|spell|ability|casting|스킬|마법|주문|시전|특수기)/i,families:Object.freeze(['SKILL','MOTION','VFX','AUDIO'])}),
  Object.freeze({re:/(?:action|combo|dodge|dash|parry|액션|콤보|회피|구르기|돌진|패링|막기)/i,families:Object.freeze(['MOTION','VFX'])}),
  Object.freeze({re:/(?:motion|animat|모션|애니메이션|동작|걷기|달리기|점프|피격|사망)/i,families:Object.freeze(['MOTION'])}),
  Object.freeze({re:/(?:monster|enemy|creature|몬스터|적|몹|생물)/i,families:Object.freeze(['CREATURE','MOTION','VFX','AUDIO'])}),
  Object.freeze({re:/(?:boss|보스)/i,families:Object.freeze(['CREATURE','MOTION','SKILL','VFX','AUDIO'])}),
  Object.freeze({re:/(?:combat|attack|hit|battle|전투|공격|타격|피격)/i,families:Object.freeze(['WEAPON','MOTION','VFX','AUDIO'])}),
  Object.freeze({re:/(?:village|town|마을)/i,families:Object.freeze(['BUILDING','ENVIRONMENT','PROP','MATERIAL'])}),
  Object.freeze({re:/(?:housing|house|home|하우징|주택|집짓|건축)/i,families:Object.freeze(['BUILDING','PROP','MATERIAL','UI'])}),
  Object.freeze({re:/(?:explor|adventure|탐험|탐색)/i,families:Object.freeze(['ENVIRONMENT','BUILDING','PROP','VFX','AUDIO'])}),
  Object.freeze({re:/(?:ui|hud|menu|interface|버튼|메뉴|인벤토리|인터페이스)/i,families:Object.freeze(['UI','AUDIO','MOTION'])}),
  Object.freeze({re:/(?:lobby|hub|spawn|waiting.room|로비|대기실|시작 화면|메인 화면)/i,families:Object.freeze(['BUILDING','ENVIRONMENT','PROP','UI','AUDIO','VFX'])}),
  Object.freeze({re:/(?:background|skybox|terrain|landscape|scenery|배경|지형|하늘|풍경|맵 꾸미기)/i,families:Object.freeze(['ENVIRONMENT','MATERIAL','PROP','VFX'])}),
  Object.freeze({re:/(?:bgm|soundtrack|music|theme.song|배경음악|브금|음악)/i,families:Object.freeze(['AUDIO'])}),
  Object.freeze({re:/(?:sfx|sound.effect|foley|ambien(?:t|ce).sound|효과음|환경음|발소리|타격음)/i,families:Object.freeze(['AUDIO'])}),
  Object.freeze({re:/(?:item|loot|chest|pickup|inventory|equipment|아이템|전리품|상자|장비|소지품|수집품)/i,families:Object.freeze(['PROP','WEAPON','MATERIAL','UI'])}),
  Object.freeze({re:/(?:particle|weather|fog|lighting|rain|snow|fire.effect|파티클|날씨|안개|조명|비 효과|눈 효과|환경 효과)/i,families:Object.freeze(['VFX','ENVIRONMENT','MATERIAL'])})
]);
// 역할명이 없는 일반 요청에서도 호환되는 등록 자산을 먼저 재사용한다.
// 요구사항에 구체적 역할이 있으면 이 일반 매칭은 사용하지 않는다.
const ASSET_GENERIC_DEMAND_TERMS=Object.freeze({
  CHARACTER:Object.freeze(['character','avatar','humanoid','캐릭터','케릭터','플레이어','주인공']),
  MOTION:Object.freeze(['motion','animation','action','모션','애니메이션','액션']),
  SKILL:Object.freeze(['skill','spell','ability','스킬','마법','특수기']),
  VFX:Object.freeze(['vfx','effect','이펙트','효과','스킬','액션']),
  AUDIO:Object.freeze(['audio','sound','sfx','bgm','music','효과음','배경음악','브금','사운드']),
  BUILDING:Object.freeze(['building','lobby','structure','건물','로비']),
  ENVIRONMENT:Object.freeze(['environment','background','skybox','배경','환경','지형']),
  PROP:Object.freeze(['prop','item','pickup','loot','소품','아이템','전리품']),
  UI:Object.freeze(['ui','menu','lobby','hud','메뉴','로비','인터페이스']),
  WEAPON:Object.freeze(['weapon','equipment','무기','장비']),
  MATERIAL:Object.freeze(['material','texture','재질','텍스처'])
});
function assetRuntimeConsumerVerified(asset={}){
  const state=clean(asset.runtimeVerificationState).toUpperCase();
  return asset.productionVerified===true
    ||asset.verifiedCompanyReusable===true
    ||asset.nativeStudioVerified===true
    ||asset.robloxStudioVerified===true
    ||asset.unityWebVerified===true
    ||state==='VERIFIED'
    ||state==='VERIFIED_RUNTIME'
    ||state==='RUNTIME_VERIFIED'
    ||/^VERIFIED(?:_|$)/.test(state);
}
function assetConsumerRelationClassification(asset={},gameId='',sourceBound=false){
  const id=clean(gameId);
  const confirmed=(asset.consumerGameIds||[]).map(clean).includes(id);
  if(confirmed&&assetRuntimeConsumerVerified(asset))return'RUNTIME_VERIFIED_CONSUMER';
  if(sourceBound)return'ACTUAL_SOURCE_BOUND';
  if(confirmed)return'CONFIRMED_CONSUMER';
  if((asset.intendedConsumerGameIds||[]).map(clean).includes(id))return'INTENDED_ONLY';
  return'NOT_BOUND';
}
function assetDomainFamilies(domain=''){
  return ASSET_DOMAIN_TO_FAMILIES[clean(domain).toUpperCase()]||Object.freeze([clean(domain).toUpperCase()].filter(Boolean));
}
function requiredAssetFamilies({request='',requirements=[]}={}){
  const families=new Set((requirements||[]).map(row=>clean(row?.family).toUpperCase()).filter(Boolean));
  for(const rule of ASSET_REQUIREMENT_FAMILY_RULES)if(rule.re.test(clean(request)))for(const family of rule.families)families.add(family);
  return [...families].sort();
}
function assetSupplyCandidateAllowed(asset={},target=''){
  // [연습 제작물] 게임 후보·공용 자산 승격에 연습 결과를 사용하지 않는다.
  if(asset?.practiceOnly===true||asset?.practiceArtifact===true||asset?.authority==='PRACTICE_ONLY')return false;
  if(!/^(?:CC0(?:-1\.0)?|CC0 1\.0 Universal)$/i.test(clean(asset?.license)))return false;
  if(asset?.catalogActive===false||asset?.rightsPass===false)return false;
  if(/STALE|QUARANTIN|RETIRED|REJECTED/.test((clean(asset?.catalogState)+' '+clean(asset?.status)).toUpperCase()))return false;
  if(internalAssetHardBlockReason(asset))return false;
  return internalAssetPlatformApplicationMode(asset,target)!=='NOT_SUPPORTED';
}
export function buildAssetSupplyDecisionSummary({gameId='',target='',request='',requirements=[],registry={},executionPlan={},sourceConsumerSummary=null,sharedOriginalArchives=[],actorOriginalSources=[],repoRoot=process.cwd()}={}){
  const id=clean(gameId);
  const assets=Array.isArray(registry?.assets)?registry.assets:[];
  const requiredFamilies=requiredAssetFamilies({request,requirements});
  const requiredFamilySet=new Set(requiredFamilies);
  // 역할 근거를 먼저 비교한다. 내부 점수는 역할이 맞는 후보 사이의 추천 순서만 정한다.
  const roleEvidenceById=new Map(),unresolvedFamilies=new Set();
  const requestedRolesByFamily=new Map(requiredFamilies.map(family=>[family,unique((requirements||[]).filter(row=>clean(row?.family).toUpperCase()===family).flatMap(row=>[row.role,row.assetRole,row.systemRole,...(Array.isArray(row.roles)?row.roles:[])])).map(value=>value.toLowerCase().replace(/[\s-]+/g,'_'))]));
  const requestText=clean(request).toLowerCase();
  const genericFamilyDemand=new Set(Object.entries(ASSET_GENERIC_DEMAND_TERMS)
    .filter(([,terms])=>terms.some(term=>requestText.includes(term))).map(([family])=>family));
  // 기존 원장만 조회한다. 소스 선정은 후보 계획이며 다운/변형/등록은 기존 ASSET_DEVELOPMENT에서 한다.
  const externalSources=Array.isArray(registry?.externalSources)?registry.externalSources:[];
  const platform=clean(target).toUpperCase();
  const spatialFamilies=new Set(['CHARACTER','CREATURE','BUILDING','ENVIRONMENT','WEAPON','PROP','WORLD_OBJECT','TERRAIN']);
  const publicHttps=value=>{
    try{
      const url=new URL(clean(value));
      return url.protocol==='https:'&&!url.username&&!url.password&&Boolean(url.hostname)
        &&!/(^localhost$|\.localhost$|\.local$|\.internal$)/i.test(url.hostname)
        &&!/^(\d{1,3}\.){3}\d{1,3}$/.test(url.hostname)&&!url.hostname.includes(':');
    }catch{return false;}
  };
  const externalSourceCandidatesFor=(family,roles=[])=>{
    const candidates=[];
    // [로블록스 원본 등록] 원본 파일과 Git blob이 정확히 일치하는 Cloud 자산만 재사용한다.
    // 등록된 자산 번호는 다른 Universe의 사용 권한이나 게임 적용 성공을 뜻하지 않는다.
    const registeredRobloxModels=new Map(
      (platform==='ROBLOX'?readJson(path.join(repoRoot,'assets/roblox/common-registered-external-assets-v1.json'),{})?.registeredAssets||[]:[])
        .filter(row=>row.family==='actor'&&clean(row.license)==='CC0-1.0'
          &&clean(row.sourceVerification)==='git-blob-sha'
          &&/^[1-9][0-9]*$/.test(String(row.assetId))
          &&/^[0-9a-f]{40}$/i.test(clean(row.gitBlobSha))
          &&clean(row.originalPath).startsWith('assets/roblox/actors/sources/'))
        .map(row=>[clean(row.originalPath)+'|'+clean(row.gitBlobSha).toLowerCase(),String(row.assetId)])
    );
    // [공용 원본 직접 연결] 게임에서 요구한 모든 에셋 family를 공급한다.
    // 음악·효과음·UI·이미지·VFX도 3D와 동일한 검증 원본 취득 대상이다.
    // ZIP/BLEND 원본 확보는 게임 적용이나 네이티브 QA PASS를 뜻하지 않는다.
    const seenSourceHashes=new Set();
    for(const row of [...(Array.isArray(sharedOriginalArchives)?sharedOriginalArchives:[]),...(Array.isArray(actorOriginalSources)?actorOriginalSources:[])]){
      const relative=clean(row?.sourcePath).replaceAll('\\','/');
      const declaredHash=clean(row?.sha256).toLowerCase();
      const declaredBytes=Number(row?.bytes);
      const license=clean(row?.licenseDeclared).toUpperCase();
      if(row?.sourceOnly!==true||row?.gameApplied!==false||license!=='CC0-1.0')continue;
      const directActor=row?.sourceType==='ROBLOX_ACTOR_3D'
        &&/^assets\/roblox\/actors\/sources\/[a-z0-9-]+\/[a-zA-Z0-9_.\/-]+\.(?:fbx|glb)$/i.test(relative)
        &&/^[a-f0-9]{40}$/i.test(clean(row.repositoryGitBlobSha));
      const archive=/^assets\/external\/simple-rpg\/(?:[a-zA-Z0-9_-]+\/)*[a-zA-Z0-9_.-]+\.(?:zip|blend|7z|tar\.gz|glb|gltf|fbx|obj|mp3|ogg|wav|flac|aac|m4a|png|jpg|jpeg|webp|svg|gif)$/.test(relative);
      if((!directActor&&!archive)||relative.split('/').includes('..'))continue;
      if(!/^[0-9a-f]{64}$/.test(declaredHash)||(archive&&(!Number.isSafeInteger(declaredBytes)||declaredBytes<512))||seenSourceHashes.has(declaredHash))continue;
      if(!publicHttps(row?.sourceUrl)||!publicHttps(row?.licenseEvidenceUrl))continue;
      const localFile=path.resolve(repoRoot,relative);
      const name=clean(row.file).toLowerCase(),role=clean(row.role).toLowerCase();
      const registeredRobloxAssetId=directActor
        ?registeredRobloxModels.get(relative+'|'+clean(row.repositoryGitBlobSha).toLowerCase())||null:null;
      const sourceFamily=clean(row.family).toUpperCase()||(
        /^(?:music|bgm|audio|sound|sfx)$/.test(role)||/^(?:music|bgm|sound|audio)$/.test(role.split('-')[0])||/sfx|sound|audio|music|bgm|soundtrack|ambience|\.(?:mp3|ogg|wav|flac|aac|m4a)$/.test(name)?'AUDIO':
        /^(?:vfx|particle|particles|effect|effects)$/.test(role)||/particle|visual-effect|vfx/.test(name)?'VFX':
        // Explicit library role wins over a generic image extension.
        /^(?:motion|animation|animations)$/.test(role)?'MOTION':
        /^(?:material|materials|texture|textures)$/.test(role)?'MATERIAL':
        /^(?:skill|skills|spell|spells)$/.test(role)?'SKILL':
        /^(?:ui|png|icon|icons|item-icons|special-icons|interface)$/.test(role)||/\bui[-_]|[-_]ui\b|icons?|sprites?|cursor|hud|\.(?:png|jpe?g|webp|svg|gif)$/.test(name)?'UI':
        role==='03-equipment'?(/potion|item|inventory/.test(name)?'PROP':'WEAPON'):
        role==='04-npc-buildings'?(/castle|house|village|hexagon/.test(name)?'BUILDING':'CHARACTER'):
        role==='05-environment-sfx'?(/sfx|sound/.test(name)?'AUDIO':/fox/.test(name)?'CREATURE':'ENVIRONMENT'):
        role==='09-buildings'?'BUILDING':role==='12-dungeon-interiors'?'ENVIRONMENT':
        /^(?:0[1267]-|11-)/.test(role)||['monster','wildlife','aquatic','insect','prehistoric','invertebrate'].includes(role)?'CREATURE':
        /^(?:08-|10-)/.test(role)||role.includes('npc')?'CHARACTER':
        role==='vfx'?'VFX':role==='model'?'PROP':
        role==='png'||role.includes('ui')||role.includes('icon')?'UI':
        role==='audio'||role==='sfx'?'AUDIO':'PROP');
      if(sourceFamily!==family)continue;
      const terms=[clean(row.displayName).replace(/([a-z])([A-Z])/g,'$1 $2'),name.replace(/\.(?:zip|blend|7z|tar\.gz|glb|gltf|fbx|obj|mp3|ogg|wav|flac|aac|m4a|png|jpg|jpeg|webp|svg|gif)$/,''),role,...(Array.isArray(row.roles)?row.roles:[])]
        .join(' ').toLowerCase().replace(/[-_]+/g,' ');
      const matchedRoles=roles.filter(value=>terms.includes(value.replaceAll('_',' ')));
      // When no identical actor is available, a same-family mesh is only a visual
      // proxy candidate: never infer its species, rig, behavior or game binding.
      const visualProxy=directActor&&roles.length>0&&!roles.every(value=>value==='generic')
        &&matchedRoles.length===0&&['CHARACTER','CREATURE'].includes(family);
      // A partially matching compound role (e.g. arctic_wolf -> wolf)
      // outranks unrelated same-family visual proxies.
      const sourceTokens=new Set(terms.split(/\s+/).filter(Boolean));
      const sharedRoleTokens=directActor?new Set(roles.flatMap(value=>value.split('_'))
        .filter(value=>value.length>=3&&sourceTokens.has(value))):new Set();
      if(roles.length&&!roles.every(value=>value==='generic')&&!matchedRoles.length&&!visualProxy)continue;
      // All families can hydrate exact, manifest-pinned CC0 source bytes.
      // Damaged binaries still fail closed; only absent bytes or an exact
      // original LFS pointer may be recovered on demand.
      let localReady=false,needsHydration=false,corrupt=false;
      try{
        const info=fs.statSync(localFile);
        if(!info.isFile()){corrupt=true;}
        else if(directActor?info.size>256:info.size===declaredBytes){
          localReady=sharedArchiveSha256(localFile,info)===declaredHash;
          corrupt=!localReady;
        }else if(info.size<=256){
          // A Git LFS pointer is not corrupt only when oid and size match
          // this canonical manifest exactly. Never repair a different binary.
          const pointer=fs.readFileSync(localFile,'utf8');
          const match=/^version https:\/\/git-lfs\.github\.com\/spec\/v1\r?\noid sha256:([0-9a-f]{64})\r?\nsize ([0-9]+)\r?\n?$/.exec(pointer);
          // An actor index pins SHA256 + Git blob, not its original byte count.
          // An exact LFS pointer is a recoverable source, not an imported model.
          needsHydration=Boolean(match&&match[1]===declaredHash
            &&(directActor
              ?Number(match[2])>256&&Number(match[2])<=104857600
              :Number(match[2])===declaredBytes));
          corrupt=!needsHydration;
        }else{corrupt=true;}
      }catch(error){
        if(error?.code==='ENOENT')needsHydration=true;
        else corrupt=true;
      }
      if(corrupt||(!localReady&&!needsHydration))continue;
      const nameFit=requestText.split(/\s+/).filter(word=>word.length>=4&&terms.includes(word)).length;
      seenSourceHashes.add(declaredHash);
      candidates.push(freeze({
        sourceId:(directActor?'actor-original-':'shared-original-')+declaredHash.slice(0,16),
        sourceName:directActor?clean(row.displayName):clean(row.file),family,
        license,sourceUrl:clean(row.sourceUrl),licenseEvidenceUrl:clean(row.licenseEvidenceUrl),
        licenseSnapshotDate:null,downloadUrl:null,sourcePath:relative,sourceHash:declaredHash,
        archiveBytes:directActor?null:declaredBytes,downloaded:localReady,
        acquisitionState:directActor?(localReady?'NATIVE_IMPORT_AND_STYLE_ADAPT_REQUIRED':'SOURCE_BYTES_REQUIRED')
          :(localReady?'ACQUIRED_ORIGINAL_FILES':'PINNED_ARCHIVE_ON_DEMAND_DOWNLOAD_REQUIRED'),
        sourceType:directActor?'ROBLOX_ACTOR_3D':'SHARED_ORIGINAL_ARCHIVE',
        sourceModelId:directActor?clean(row.sourceModelId):null,
        sourceFormat:directActor?clean(row.sourceFormat):null,
        registeredRobloxAssetId,universeUseGrantRequired:Boolean(registeredRobloxAssetId),
        repositoryGitBlobSha:directActor?clean(row.repositoryGitBlobSha):null,
        matchedRoles:freezeList(matchedRoles),visualProxy,roleCompatibilityRequiresSourceInspection:true,
        categoryMatchVerified:true,runtimeVerified:false,rawRedistributionAllowed:false,
        sourceHashMustBeReverified:true,
        roleScore:visualProxy?(10+sharedRoleTokens.size*25+nameFit):(directActor?200:100)+matchedRoles.length*10+nameFit,
        spatial3dSourceRequired:spatialFamilies.has(family)
      }));
    }
    for(const row of externalSources){
      if(clean(row?.status).toUpperCase()!=='LICENSE_VERIFIED_EXTERNAL_CANDIDATE'||row?.gameUseForbidden===true
        ||row?.securityBlocked===true||row?.quarantined===true||row?.practiceOnly===true)continue;
      if(row?.automaticAcquisitionWhenSelected!==true||row?.commercialUseAllowed===false||row?.derivativesAllowed===false)continue;
      if(!clean(row.id)||!publicHttps(row.sourceUrl)||!publicHttps(row.licenseEvidenceUrl)||!clean(row.verifiedAt))continue;
      const license=clean(row.license).toUpperCase().replaceAll('_','-');
      // 실제 공급 후보: 상업 이용 허가나 public-domain 문구만으로 CC0 원본을 대체하지 않는다.
      if(!/^(?:CC0(?:-1\.0)?|CC0 1\.0 UNIVERSAL)$/.test(license))continue;
      const targets=unique(row.platformTargets||[]).map(value=>value.toUpperCase());
      const categories=unique([row.category,...(row.categories||[])]).map(value=>value.toUpperCase());
      if(!targets.includes(platform)||!categories.includes(family))continue;
      const terms=[row.name,row.id,...(row.capabilities||[]),...(row.tags||[])]
        .map(value=>clean(value).toLowerCase().replace(/[_-]/g,' ')).join(' ');
      const matchedRoles=roles.filter(role=>terms.includes(role.replaceAll('_',' ')));
      const nameFit=requestText.split(/\s+/).filter(word=>word.length>=4&&terms.includes(word)).length;
      const direct=clean(row.downloadUrl||row.assetUrl||row.archiveUrl);
      const hasSafeDirect=publicHttps(direct)&&/\.(?:glb|gltf|fbx|obj|zip)$/i.test(new URL(direct).pathname);
      candidates.push(freeze({
        sourceId:clean(row.id),sourceName:clean(row.name),family,license:clean(row.license),
        sourceUrl:clean(row.sourceUrl),licenseEvidenceUrl:clean(row.licenseEvidenceUrl),
        licenseSnapshotDate:clean(row.verifiedAt),downloadUrl:hasSafeDirect?direct:null,
        acquisitionState:hasSafeDirect?'SELECTED_DIRECT_DOWNLOAD_PENDING':'SOURCE_PAGE_RESOLUTION_REQUIRED',
        matchedRoles:freezeList(matchedRoles),roleCompatibilityRequiresSourceInspection:true,
        categoryMatchVerified:true,sourceHash:null,downloaded:false,runtimeVerified:false,
        rawRedistributionAllowed:row.rawRedistributionAllowed===true,
        roleScore:matchedRoles.length*10+nameFit,spatial3dSourceRequired:spatialFamilies.has(family)
      }));
    }
    return freezeList(candidates.sort((a,b)=>b.roleScore-a.roleScore||a.sourceId.localeCompare(b.sourceId)));
  };
  const roleEvidence=asset=>{
    const family=clean(asset?.family||asset?.category).toUpperCase();
    const roles=unique([asset.role,asset.subfamily,...(Array.isArray(asset.tags)?asset.tags:[])]).map(value=>value.toLowerCase().replace(/[\s-]+/g,'_'));
    // [외부 3D 재사용] 실제 원본이 등록된 캐릭터·몬스터는 이름의 독립된 역할 단어도 비교한다.
    // 단순 부분 문자열은 다른 종족/역할을 잘못 선택할 수 있으므로 허용하지 않는다.
    const namedRoles=unique([asset.title,asset.id]).flatMap(value=>{
      const normalized=value.toLowerCase().replace(/[^a-z0-9가-힣]+/g,'_').replace(/^_+|_+$/g,'');
      return unique([normalized,...normalized.split('_').filter(part=>part.length>=4)]);
    });
    const required=requestedRolesByFamily.get(family)||[];
    const explicit=required.filter(role=>roles.includes(role)||namedRoles.includes(role));
    const inferred=roles.filter(role=>role.length>=3&&role!==family.toLowerCase()&&requestText.includes(role.replaceAll('_',' ')));
    // 메인 · 모든 게임의 F0부터 동일 종 3D 외형 재사용을 허용한다.
    // 몬스터 ID/능력치는 그대로 두고 검증된 종 명칭과 제한된 외형 수식어만 비교한다.
    const speciesModifiers=/^(?:shadow|crystal|polar|fire|frost|ice|snow|forest|dark|wild|ancient|giant|alpha)(?=[a-z]{3,}$)/;
    const speciesBase=value=>clean(value).toLowerCase().replace(/[^a-z]/g,'').replace(speciesModifiers,'');
    const speciesLabels=family==='CREATURE'
      ?unique([asset.creatureFamily,asset.speciesId,asset.species,asset.role,asset.subfamily]).map(speciesBase)
        .filter(value=>value.length>=3&&!['monster','creature','animal','enemy','boss','wildlife'].includes(value))
      :[];
    const sameSpecies=family==='CREATURE'&&speciesLabels.length
      ?required.filter(role=>{
        const wanted=speciesBase(role);
        return wanted.length>=3&&speciesLabels.includes(wanted);
      }):[];
    const matched=required.length?unique([...explicit,...sameSpecies]):inferred;
    const visualSpeciesSubstitute=sameSpecies.some(role=>!explicit.includes(role));
    const bound=currentAssetConsumerIds(asset).includes(id);
    const generalFamilyRequest=required.length===0&&genericFamilyDemand.has(family);
    const evidence={requestedRoles:required,matchedRoles:matched,currentSourceBound:bound,
      genericFamilyRequest:generalFamilyRequest,verifiedRoleMatch:matched.length>0||bound||generalFamilyRequest,
      visualSpeciesSubstitute,visualSpeciesSubstituteRequiresNativeMeshRigAndRuntimeQa:visualSpeciesSubstitute,
      originalMonsterIdentityAndGameplayPreserved:true};
    roleEvidenceById.set(clean(asset.id),evidence);
    return evidence;
  };
  const currentAssets=[],currentAssetIds=new Set(),assetById=new Map(),currentFamilyCounts=new Map(),currentPrimaryByFamily=new Map(),bestReusableByFamily=new Map(),reusableByFamilyRole=new Map(),currentRolesByFamily=new Map(),unclassifiedNativeByFamily=new Map();
  let intendedOnlyCount=0;
  // [다운로드 원본 우선] 역할·권리·플랫폼 필터를 통과한 확보 원본을 우선한다.
  // 출처 URL과 해시 외에 실제 파일이 없는 카탈로그 메타데이터는 우선하지 않는다.
  const originalAvailability=new Map();
  const acquiredOriginal=asset=>{
    const id=clean(asset?.id);
    if(originalAvailability.has(id))return originalAvailability.get(id);
    const originalHash=clean(asset?.originalSourceHash||asset?.originalSha256);
    const sourceUrl=clean(asset?.sourceUrl),relative=clean(asset?.path).replace(/^\/+/, '');
    const safeSource=/^https:\/\//i.test(sourceUrl)&&/^[a-f0-9]{64}$/i.test(originalHash)
      &&/^assets\/[a-zA-Z0-9_.\/-]+\.(?:glb|gltf|fbx|obj|png|jpe?g|webp|svg|mp3|wav|ogg)$/i.test(relative)
      &&!relative.split('/').includes('..')&&asset?.downloaded!==false;
    let available=false;
    if(safeSource){
      try{
        const actual=path.resolve(repoRoot,relative);
        const stat=fs.statSync(actual);
        available=actual.startsWith(path.resolve(repoRoot)+path.sep)&&stat.isFile()&&stat.size>256;
      }catch{}
    }
    originalAvailability.set(id,available);
    return available;
  };
  const measuredSuperior=(internal,original)=>{
    const current=Number(internal?.internalAuditScore??internal?.qualityScore??-1);
    const donor=Number(original?.internalAuditScore??original?.qualityScore??-1);
    return internal?.productionVerified===true&&assetRuntimeConsumerVerified(internal)
      &&internal?.internalAuditEvidenceResolved===true&&Number.isFinite(current)
      &&Number.isFinite(donor)&&current-donor>=150;
  };
  const compareReusable=(a,b)=>{
    const aOriginal=acquiredOriginal(a),bOriginal=acquiredOriginal(b);
    if(aOriginal!==bOriginal){
      const donor=aOriginal?a:b,internal=aOriginal?b:a;
      if(!measuredSuperior(internal,donor))return aOriginal?-1:1;
    }
    return Number(b?.internalAuditScore??b?.qualityScore??-1)-Number(a?.internalAuditScore??a?.qualityScore??-1)
      ||(roleEvidenceById.get(clean(b?.id))?.matchedRoles.length||0)-(roleEvidenceById.get(clean(a?.id))?.matchedRoles.length||0)
      ||clean(a?.id).localeCompare(clean(b?.id));
  };
  const betterReusable=(candidate,current)=>!current||compareReusable(candidate,current)<0;
  for(const asset of assets){
    const assetId=clean(asset?.id);
    if(!assetById.has(assetId))assetById.set(assetId,asset);
    const family=clean(asset?.family||asset?.category).toUpperCase();
    const roleFit=roleEvidence(asset);
    const currentConsumerIds=currentAssetConsumerIds(asset);
    const current=currentConsumerIds.includes(id);
    if(current&&assetSupplyCandidateAllowed(asset,target)){
      currentAssets.push(asset);
      currentAssetIds.add(assetId);
      if(family){
        currentFamilyCounts.set(family,(currentFamilyCounts.get(family)||0)+1);
        const known=currentRolesByFamily.get(family)||new Set();
        for(const role of roleFit.matchedRoles)known.add(role);
        currentRolesByFamily.set(family,known);
        // 기존 실물 3D지만 역할 명칭이 없는 모델은 먼저 내용 검사를 요청한다.
        // 단일 역할을 바로 외부 후보로 대체하지 않으며 적용 PASS도 주장하지 않는다.
        if(spatialFamilies.has(family)&&!roleFit.matchedRoles.length
          &&!clean(asset.role||asset.subfamily||asset.speciesId)
          &&/\.(?:glb|gltf|fbx|obj)$/i.test(clean(asset.masterGlb||asset.path))){
          unclassifiedNativeByFamily.set(family,true);
        }
        const primary=currentPrimaryByFamily.get(family);
        if(!primary||assetId.localeCompare(clean(primary.id))<0)currentPrimaryByFamily.set(family,asset);
      }
      continue;
    }
    // [Rule5] 권리·출처 검사에 실패한 삭제 원본은 예정 소비자 수에도 포함하지 않는다.
    if(assetSupplyCandidateAllowed(asset,target)&&(asset?.intendedConsumerGameIds||[]).map(clean).includes(id))intendedOnlyCount+=1;
    if(family&&requiredFamilySet.has(family)&&assetSupplyCandidateAllowed(asset,target)){
      if(!roleFit.verifiedRoleMatch){if(!roleFit.requestedRoles.length||!clean(asset.role||asset.subfamily))unresolvedFamilies.add(family);continue;}
      // 역할별 후보를 같은 원장 순회에서 색인한다. 기존 점수·출처 검증은 유지한다.
      const roleIndex=reusableByFamilyRole.get(family)||new Map();
      const originalIdentity=acquiredOriginal(asset)?unique([asset.title,asset.name]
        .map(value=>clean(value).toLowerCase().replace(/[^a-z0-9가-힣]+/g,'_').replace(/^_+|_+$/g,''))):[];
      for(const role of unique([asset.role,asset.subfamily,asset.atomId,asset.factory,...originalIdentity,...roleFit.matchedRoles])
        .map(value=>value.toLowerCase().replace(/[\s-]+/g,'_'))){
        const candidates=roleIndex.get(role)||[];
        candidates.push(asset);
        roleIndex.set(role,candidates);
      }
      reusableByFamilyRole.set(family,roleIndex);
      const currentBest=bestReusableByFamily.get(family);
      if(betterReusable(asset,currentBest))bestReusableByFamily.set(family,asset);
    }
  }
  // [Rule5] 관측된 품질 결함이어도 권리 차단 자산을 작업 대상으로 되살리지 않는다.
  const qualityActions=(executionPlan?.nextQualityActions||[]).filter(action=>{
    const asset=assetById.get(clean(action.assetId));
    return asset&&assetSupplyCandidateAllowed(asset,target)
      &&((action.consumerGameIds||[]).map(clean).includes(id)||currentAssetIds.has(clean(action.assetId)));
  });
  const repairsByFamily=new Map();
  for(const action of qualityActions){
    const family=clean(action.family||assetById.get(clean(action.assetId))?.family).toUpperCase();
    const rows=repairsByFamily.get(family)||[];rows.push(action);repairsByFamily.set(family,rows);
  }
  const actions=[],actionKeys=new Set();
  const pushAction=row=>{
    const action=ASSET_SUPPLY_DECISIONS.includes(row.action)?row.action:'HOLD';
    // 역할별 부족분은 같은 family/reason이어도 서로 다른 실제 제작 수요다.
    const key=[action,row.assetId||'',row.family||'',row.reason||'',row.requestedRole||''].join('|');
    if(actionKeys.has(key))return;actionKeys.add(key);
    // [라이브러리 재사용] 기존 선택 자산을 버리지 않고 검증 가능한 원본만 파생 제작 후보로 연결한다.
    // 선택·재질 조정 계획은 실제 파일 제작이나 런타임 승격을 의미하지 않는다.
    let adaptation=null;
    if(action==='ADAPT'&&assetById.has(clean(row.assetId))){
      const base=assetById.get(clean(row.assetId));
      const family=clean(row.family).toUpperCase(),spatial=spatialFamilies.has(family);
      const sourceFiles=unique([
        base?.masterGlb,base?.masterSourcePath,base?.path,
        ...(Array.isArray(base?.sourceFiles)?base.sourceFiles:[]),
        ...(Array.isArray(base?.nativeArtifacts)?base.nativeArtifacts:[])
      ]).map(value=>value.replace(/^\/+/, ''));
      const sourceModel=spatial?sourceFiles.find(value=>
        /^assets\/[a-zA-Z0-9_.\/-]+\.(?:glb|obj|stl)$/i.test(value)&&!value.split('/').includes('..'))||null:null;
      const license=clean(base?.license).toLowerCase();
      const credit=clean(base?.sourceCredit||base?.attribution||base?.credit)||null;
      const rightsValid=['cc0','cc0-1.0','cc0 1.0 universal'].includes(license);
      const modelReady=Boolean(sourceModel&&rightsValid);
      const pbr=spatial||family==='MATERIAL';
      adaptation={
        libraryReuse:freeze({
          sourceAssetId:clean(base?.id),sourceModel,
          sourceLicense:rightsValid?license:null,sourceCredit:credit,
          expectedSourceSha256:clean(base?.masterGlbHash||base?.sourceSha256||base?.sha256||base?.sourceHash)||null,
          sourceFileAndSha256InspectionRequired:true,
          sourceRoleEvidence:row.roleEvidence||null,
          derivativeCandidateReady:modelReady,
          originalImmutable:true,
          catalogSelectionIsNotNativeArtifact:true
        }),
        materialRefinement:freeze({
          mode:pbr?'SUBTLE_CONTEXT_PBR_REAUTHOR':'NATIVE_FAMILY_ADAPT_NO_PBR',
          sourceMaterialModificationPerformed:false,
          allowedAxes:freezeList(pbr?['PBR_BASE_COLOR_TINT','PBR_ROUGHNESS','PBR_METALNESS_WHEN_PHYSICAL','NORMAL_STRENGTH','CONTEXTUAL_LIGHT_WEAR']:[]),
          availableSemanticAtoms:freezeList(pbr?registry?.baseMaterialLibrary?.families?.MATERIAL||[]:[]),
          paletteMustFollowGameStyleLock:true,originalAssetImmutable:true,
          geometryRigAndGameplaySemanticsPreserved:true,mobileTextureMeshBudgetRequired:true
        }),
        assetization:freeze({
          mode:'EXISTING_COMPANY_ASSET_REGISTRY_AND_NATIVE_AUTHORING_ONLY',
          nativeDccScript:modelReady?'assets/native-authoring/build-game-visual.py':null,
          nativeSourceModelField:modelReady?'task.assetAuthoring.sourceModel':null,
          nativeSourceLicenseField:modelReady?'task.assetAuthoring.sourceLicense':null,
          nativeSourceCreditField:modelReady?'task.assetAuthoring.sourceCredit':null,
          sourceInspectionRequired:true,sourceAndDerivativeSha256Required:true,
          originalAndTransformHistoryRequired:true,
          registryWriteOwner:'EXISTING_GRAPHICS_PRODUCTION_SYNC',
          gameSourceWorkerMayEditCentralRegistry:false,
          candidateState:'PREPARED_SOURCE_ONLY',productionVerified:false,runtimeVerified:false,
          nativeRuntimeBindingAndIndependentQaRequiredForPromotion:true,
          newPipelineOrQueueCreated:false
        })
      };
    }
    actions.push(Object.freeze({...row,...(adaptation||{}),action}));
  };
  // [라이브러리 관리] 현재 게임이 실제 사용하는 원본을 우선 정밀 점검한다.
  // 공용 품질 원장에 기록된 가장 약한 축을 먼저 수정하고, 측정 없는 점수는 성능 향상으로 인정하지 않는다.
  const detailAxesForFamily=family=>{
    if(['CHARACTER','CREATURE'].includes(family))return ['MESH_TOPOLOGY','RIG_JOINT_HIERARCHY','SKIN_WEIGHTS','IDLE_WALK_RUN_ATTACK_ACTION_CLIPS','BLENDING_AND_FOOT_CONTACT','MOBILE_LOD'];
    if(['WEAPON','PROP','BUILDING','WORLD_OBJECT','TERRAIN','ENVIRONMENT'].includes(family))return ['SOURCE_MESH_DETAIL','MATERIAL_PBR_UV','ROLE_AND_COLLIDER_FIT','SCENE_LIGHTING','DRAW_CALLS_AND_MOBILE_LOD'];
    if(family==='MOTION')return ['ORIGINAL_RIG_COMPATIBILITY','CLIP_ROLE','TIMING_AND_TRANSITIONS','ROOT_MOTION','ACTION_CONTACT_EVENTS','MOBILE_PLAYBACK'];
    if(family==='VFX')return ['GAME_EVENT_SYNC','PARTICLE_DETAIL','OCCLUSION_AND_READABILITY','MOBILE_BUDGET'];
    if(family==='UI')return ['ICON_SOURCE_QUALITY','READABILITY','TOUCH_TARGETS','RESPONSIVE_LAYOUT','MOBILE_MEMORY'];
    if(family==='AUDIO')return ['EVENT_SYNC','LOOP_SEAM','DYNAMIC_MIX','MOBILE_DECODE'];
    return ['EXISTING_SOURCE_DETAIL','RUNTIME_PRESENTATION','MOBILE_PERFORMANCE'];
  };
  const qualityRepairAssetIds=new Set();
  for(const repair of qualityActions){
    const assetId=clean(repair.assetId),asset=assetById.get(assetId);
    if(!assetId||!asset)continue;
    qualityRepairAssetIds.add(assetId);
    const family=clean(repair.family||asset.family||asset.category).toUpperCase();
    pushAction({
      action:'IMPROVE',assetId,family,
      reason:'CURRENT_CONSUMER_QUALITY_GAP',
      responsibleFiles:Object.freeze([...(repair.sourceFiles||[])]),
      detailRefinement:freeze({
        owner:'EXISTING_GRAPHICS_PRODUCTION',gameId:id,target:platform,
        verifiedSourceAssetId:assetId,sourceHash:clean(repair.sourceHash||asset.sourceHash)||null,
        kind:clean(repair.kind)||'INSPECT_ASSET_QUALITY',
        weakestAxis:clean(repair.weakestAxis)||null,
        detailAxes:freezeList(detailAxesForFamily(family)),
        detailSteps:freezeList(repair.detailSteps||[]),
        preserveAxes:freezeList(repair.preserveAxes||[]),
        measuredAxisScore:Number.isFinite(repair.currentAxisScore)?repair.currentAxisScore:null,
        sameGameSourceAndRigInspectionRequired:true,independentNativeRuntimeQaRequired:true,
        originalAndSaveImmutable:true,verifiedLearningOnly:true,runtimeVerified:false
      })
    });
  }
  // 이미 게임에 적용된 자산도 공용 정밀 검사 목록이 누락되면 다음 회차에서 누락으로 남기지 않는다.
  // 외부 자산 자동 승격, 미측정 품질 PASS, 승인 대기 해제는 절대 수행하지 않는다.
  if(platform==='WEB'||platform==='ROBLOX')for(const asset of currentAssets){
    const assetId=clean(asset.id),family=clean(asset.family||asset.category).toUpperCase();
    if(!assetId||qualityRepairAssetIds.has(assetId))continue;
    const score=Number(asset.internalAuditScore);
    if(asset.internalAuditEvidenceResolved===true&&Number.isFinite(score)&&score>=1000)continue;
    const sourceFiles=unique([asset.masterGlb,asset.masterSourcePath,asset.path,...(Array.isArray(asset.sourceFiles)?asset.sourceFiles:[])])
      .map(value=>clean(value).replace(/^\/+/, '')).filter(value=>value.startsWith('assets/')&&!value.split('/').includes('..'));
    pushAction({
      action:'IMPROVE',assetId,family,reason:'CURRENT_GAME_USED_ASSET_DETAIL_AUDIT_REQUIRED',
      responsibleFiles:freezeList(sourceFiles),
      detailRefinement:freeze({
        owner:'EXISTING_GRAPHICS_PRODUCTION',gameId:id,target:platform,
        verifiedSourceAssetId:assetId,sourceHash:clean(asset.sourceHash||asset.masterGlbHash)||null,
        kind:'INSPECT_ASSET_QUALITY',weakestAxis:null,
        detailAxes:freezeList(detailAxesForFamily(family)),detailSteps:freezeList([
          'INSPECT_EXISTING_GAME_BOUND_SOURCE_AND_RENDERED_ASSET',
          'MEASURE_MESH_RIG_MOTION_ACTION_AND_MOBILE_DETAIL_WHEN_APPLICABLE',
          'REPAIR_WEAKEST_VERIFIED_AXIS_IN_EXISTING_RESPONSIBLE_SOURCE',
          'VERIFY_SAME_GAME_RUNTIME_AND_INDEPENDENT_REGRESSION'
        ]),preserveAxes:freezeList([]),measuredAxisScore:null,
        sameGameSourceAndRigInspectionRequired:true,independentNativeRuntimeQaRequired:true,
        originalAndSaveImmutable:true,verifiedLearningOnly:true,runtimeVerified:false
      })
    });
  }

  // [원본 우선 수급] 원본 확보·원본 해시·라이선스가 확인된 무료 소스를 역할별로 비교한다.
  // 기존 소스 바인딩을 즉시 덮어쓰지 않고, 기존 제작 책임에서 요청형 취득/플랫폼 검증을 수행한다.
  const planOriginalAcquisition=(family,roles,reason='',previousAssetId='')=>{
    if(!id)return false;
    // 같은 family의 다른 몬스터/장비를 정확한 역할의 확보 원본인 것처럼 선택하지 않는다.
    // 가족 단위 최초 수급은 기존 source inspection 정책을 유지한다.
    const missingRole=reason==='CURRENT_GAME_MISSING_ROLE_CC0_SOURCE'?clean(roles[0]):'';
    const candidates=externalSourceCandidatesFor(family,roles);
    const exactCandidates=missingRole?candidates.filter(row=>row.matchedRoles.includes(missingRole)):[];
    // Similar CC0 shape is an automatic source-selection fallback, not a native
    // swap or a verified replacement of game rules/species/animation.
    const externalCandidates=missingRole?(exactCandidates.length?exactCandidates:candidates.filter(row=>row.visualProxy===true)):candidates;
    if(!externalCandidates.length)return false;
    if(previousAssetId&&roles.length&&!externalCandidates[0].matchedRoles.length&&externalCandidates[0].visualProxy!==true)return false;
        const selected=externalCandidates[0];
        const spatial=spatialFamilies.has(family),pbrApplicable=spatial||family==='MATERIAL';
        pushAction({
          action:'ACQUIRE_ADAPT',assetId:null,family,
          requestedRole:missingRole||null,
          reason:reason||'CURRENT_GAME_GAP_LICENSE_VERIFIED_EXTERNAL_SOURCE',
          replacesCandidateAssetId:clean(previousAssetId)||null,
          gameSourceComparisonRequired:true,
          downloadedOriginalPreferred:true,
          automaticReplacementAuthorized:false,
          automaticSourceSelectionAuthorized:true,
          similarCC0VisualProxy:selected.visualProxy===true,
          substituteGameIdentityOrGameplayForbidden:true,
          replacementRequiresMeasuredSourceRoleIdentityQualityAndRuntimePass:true,
          roleEvidence:freeze({requestedRoles:freezeList(roles),matchedRoles:selected.matchedRoles,
            verifiedRoleMatch:false,visualProxy:selected.visualProxy===true,
            requiresActualSourceInspection:true}),
          externalAcquisition:freeze({
            sourceId:selected.sourceId,sourceName:selected.sourceName,sourceUrl:selected.sourceUrl,
            sourceType:selected.sourceType||null,sourceModelId:selected.sourceModelId||null,
            sourceFormat:selected.sourceFormat||null,visualProxy:selected.visualProxy===true,
            repositoryGitBlobSha:selected.repositoryGitBlobSha||null,
            registeredRobloxAssetId:selected.registeredRobloxAssetId||null,
            universeUseGrantRequired:selected.universeUseGrantRequired===true,
            downloadUrl:selected.downloadUrl,localSourcePath:selected.sourcePath||null,
            sourceHash:selected.sourceHash||null,archiveBytes:selected.archiveBytes||null,
            downloaded:selected.downloaded===true,
            license:selected.license,licenseEvidenceUrl:selected.licenseEvidenceUrl,
            licenseSnapshotDate:selected.licenseSnapshotDate,acquisitionState:selected.acquisitionState,
            candidateSources:externalCandidates,onDemandOnly:true,bulkPrefetchForbidden:true,
          directSourceAutoUseAfterNativeQaOnly:true,visualProxyRequiresGameSpecificDerivation:true,
            sourceHashRequired:true,rightsRevalidationRequired:true,downloadFileIntegrityRequired:true,
            archiveScriptExecutionForbidden:true,sourceFileMustBeReal3d:spatialFamilies.has(family),
            staticMeshQaRequired:spatialFamilies.has(family),nativePlatformConversionRequired:true
          }),
          materialRefinement:freeze({
            mode:pbrApplicable?'SUBTLE_CONTEXT_PBR_REAUTHOR':'NATIVE_FAMILY_ADAPT_NO_PBR',
            sourceMaterialModificationPerformed:false,
            allowedAxes:freezeList(pbrApplicable?['PBR_BASE_COLOR_TINT','PBR_ROUGHNESS','PBR_METALNESS_WHEN_PHYSICAL','NORMAL_STRENGTH','CONTEXTUAL_LIGHT_WEAR']:[]),
            availableSemanticAtoms:freezeList(pbrApplicable?(registry?.baseMaterialLibrary?.families?.MATERIAL||[]):[]),
            paletteMustFollowGameStyleLock:true,originalAssetImmutable:true,
            derivedAssetPathRequired:true,derivedParentSourceId:selected.sourceId,
            sourceAndDerivativeSha256Required:true,
            geometryRigAndGameplaySemanticsPreserved:true,mobileTextureMeshBudgetRequired:true,
            modelMetadataIsNotProducedFile:true
          }),
          assetization:freeze({
            mode:'EXISTING_COMPANY_ASSET_REGISTRY_AND_NATIVE_AUTHORING_ONLY',
            registerOnlyAfterActualBinaryAndLicenseAndStaticQa:true,
            requiredFields:freezeList(['id','family','path','license','sourceUrl','sourceHash','parentSourceId','transformHistory','platformVariants']),
            nativeDccScript:spatial?'assets/native-authoring/build-game-visual.py':null,
            nativeSourceModelField:spatial?'task.assetAuthoring.sourceModel':null,
            nativeSourceLicenseField:spatial?'task.assetAuthoring.sourceLicense':null,
            nativeSourceCreditField:spatial?'task.assetAuthoring.sourceCredit':null,
            nativeOutputFiles:freezeList(spatial?['master.glb','asset.glb','application.json','evidence.json','preview.png']:[]),
            nativeModelMustBeDownloadedIntoAssets:spatial,
            generatorEvidenceMustMatchSelectedSourceSha256:true,
            registryWriteOwner:'EXISTING_GRAPHICS_PRODUCTION_SYNC',
            gameSourceWorkerMayEditCentralRegistry:false,
            candidateState:'PREPARED_SOURCE_ONLY',productionVerified:false,runtimeVerified:false,
            nativeRuntimeBindingAndIndependentQaRequiredForPromotion:true,newPipelineOrQueueCreated:false
          })
        });
    return true;
  };
  // [게임별 역할 수급] 같은 자산군이 쓰인다고 다른 적·장비·기능 역할까지 충족됐다고 보지 않는다.
  // 소스 바인딩을 실제 제작 또는 런타임 PASS로 승격하지 않고 부족한 역할만 재사용/수급 대상으로 만든다.
  const roleGaps=[];
  for(const family of requiredFamilies){
    const usedCount=currentFamilyCounts.get(family)||0;
    const requestedRoles=requestedRolesByFamily.get(family)||[];
    const coveredRoles=currentRolesByFamily.get(family)||new Set();
    const missingRoles=requestedRoles.filter(role=>role!=='generic'&&!coveredRoles.has(role));
    const needsNativeRoleInspection=usedCount>0&&requestedRoles.length===1
      &&unclassifiedNativeByFamily.get(family)===true;
    if(missingRoles.length)roleGaps.push(Object.freeze({
      family,requestedRoles:freezeList(requestedRoles),coveredRoles:freezeList([...coveredRoles].sort()),
      missingRoles:freezeList(missingRoles),nativeRoleInspectionPending:needsNativeRoleInspection,
      sourceConnectionIsNotRuntimeProof:true
    }));
    // 최초 충원에서도 여러 필수 역할을 각각 처리한다. 가족 대표 하나가 나머지 역할을 가리지 않는다.
    const firstMultiRoleFill=!usedCount&&missingRoles.length>1;
    if((usedCount||firstMultiRoleFill)&&missingRoles.length&&!needsNativeRoleInspection){
      for(const role of missingRoles){
        // 기존 회사 에셋 중 정확히 일치하는 역할을 먼저 비교하며 타 종족 치환은 금지한다.
        let reusable=null;
        // 기존 원장 단일 순회에서 미리 구축한 family/role 색인만 읽는다.
        for(const asset of reusableByFamilyRole.get(family)?.get(role)||[]){
          if(currentAssetIds.has(clean(asset.id)))continue;
          if(betterReusable(asset,reusable))reusable=asset;
        }
        if(reusable){
          pushAction({
            action:'ADAPT',assetId:clean(reusable.id),family,requestedRole:role,
            reason:'CURRENT_GAME_MISSING_ROLE_REUSE',
            roleEvidence:roleEvidenceById.get(clean(reusable.id)),
            gameSourceComparisonRequired:true,
            currentGameBalanceAndSavePreserved:true,runtimeVerificationGranted:false
          });
        }else if(!planOriginalAcquisition(family,[role],'CURRENT_GAME_MISSING_ROLE_CC0_SOURCE','')){
          pushAction({
            action:'HOLD',assetId:null,family,requestedRole:role,
            reason:'CURRENT_GAME_MISSING_ROLE_UNRESOLVED',
            roleEvidence:freeze({requestedRoles:freezeList([role]),matchedRoles:freezeList([]),verifiedRoleMatch:false}),
            gameSourceComparisonRequired:true,runtimeVerificationGranted:false
          });
        }
      }
    }
    if(firstMultiRoleFill)continue; // 모든 요청 역할을 개별 재사용·원본 확보·미해결로 기록했다.
    if(usedCount){
      // [공용 자산 즉시 업그레이드] 점수가 조금이라도 높고 현재 역할/플랫폼에 맞으면
      // 별도 승인 대기 없이 기존 Vibe 소스 작업자에게 교체를 우선 배정한다.
      // 실제 게임 소스 적용 및 독립 런타임 QA 없이 완료로 승격하지 않는다.
      const currentAsset=currentPrimaryByFamily.get(family);
      const currentIsDownloadedOriginal=acquiredOriginal(currentAsset);
      const sourceRoles=unique([...(requestedRolesByFamily.get(family)||[]),currentAsset?.role,currentAsset?.subfamily])
        .map(value=>value.toLowerCase().replace(/[\s-]+/g,'_')).filter(value=>value&&value!==family.toLowerCase());
      if(!currentIsDownloadedOriginal&&!missingRoles.length){
        planOriginalAcquisition(family,sourceRoles,'CURRENT_GAME_INTERNAL_ASSET_VS_DOWNLOADED_ORIGINAL',currentAsset?.id);
      }
      // [교체 역할 보존] 같은 계열이라는 이유만으로 조명·문서, 패널·인트로를 서로 교체하지 않는다.
      // 일반 요청은 신규 사용 후보를 허용하지만 기존 역할 교체는 등록된 역할 근거가 필요하다.
      const currentRoles=unique([currentAsset?.role,currentAsset?.subfamily,currentAsset?.atomId,currentAsset?.factory])
        .map(value=>value.toLowerCase().replace(/[\s-]+/g,'_')).filter(value=>value!==family.toLowerCase());
      let improved=null;
      const roleIndex=reusableByFamilyRole.get(family);
      for(const role of currentRoles){
        for(const asset of roleIndex?.get(role)||[]){
          if(currentAssetIds.has(clean(asset.id))||roleEvidenceById.get(clean(asset.id))?.verifiedRoleMatch!==true)continue;
          if(betterReusable(asset,improved))improved=asset;
        }
      }
      const currentScore=Number(currentAsset?.internalAuditScore??currentAsset?.qualityScore??-1);
      const improvedScore=Number(improved?.internalAuditScore??improved?.qualityScore??-1);
      const originalUpgrade=Boolean(improved&&acquiredOriginal(improved)&&!currentIsDownloadedOriginal);
      const internalUpgrade=Boolean(improved&&Number.isFinite(improvedScore)&&improvedScore>currentScore
        &&(!currentIsDownloadedOriginal||measuredSuperior(improved,currentAsset)));
      if(improved&&clean(improved.id)!==clean(currentAsset?.id)
        &&(originalUpgrade||internalUpgrade)
        &&roleEvidenceById.get(clean(improved.id))?.verifiedRoleMatch===true){
        pushAction({action:'ADAPT',assetId:clean(improved.id),family,
          reason:originalUpgrade?'DOWNLOADED_ORIGINAL_VISUAL_UPGRADE_CANDIDATE':'NEW_LIBRARY_ASSET_QUALITY_UPGRADE_CANDIDATE',
          replacesCandidateAssetId:clean(currentAsset?.id),
          // Pass only registered model provenance; source existence/hash still
          // require independent inspection before a native source edit.
          registeredSourceModel:clean(improved.masterGlb||improved.masterSourcePath||improved.path)||null,
          registeredSourceLicense:clean(improved.license)||null,
          replacementExecution:'CANONICAL_VIBE_SOURCE_WORKER_IMMEDIATE',
          automaticReplacementAuthorized:!originalUpgrade,independentNativeRuntimeQaRequired:true,
          gameSourceComparisonRequired:true,downloadedOriginalPreferred:originalUpgrade,
          sourceCompatibilityAndRightsRequired:true,
          runtimeVerificationGranted:false,
          roleEvidence:roleEvidenceById.get(clean(improved.id))});
      }
      if(!(repairsByFamily.get(family)||[]).length){
        const asset=currentPrimaryByFamily.get(family),mode=internalAssetPlatformApplicationMode(asset,target);
        const pendingImport=asset?.nativeBindingRequired===true&&!assetRuntimeConsumerVerified(asset);
        pushAction({
          action:mode==='USE_AS_IS'&&!pendingImport?'USE':'ADAPT',
          assetId:clean(asset?.id)||null,
          family,
          reason:pendingImport?'CURRENT_SOURCE_NATIVE_IMPORT_REQUIRED':mode==='USE_AS_IS'?'CURRENT_SOURCE_BOUND_READY':'CURRENT_SOURCE_BOUND_PLATFORM_OR_STYLE_ADAPT',
          applicationMode:mode,roleEvidence:roleEvidenceById.get(clean(asset?.id))
        });
      }
      continue;
    }
    const sourceRoles=requestedRolesByFamily.get(family)||[];
    const asset=bestReusableByFamily.get(family);
    // 포괄적 family 힌트만으로 멀쩡한 공용 소스를 버리거나 무작정 원본을 다운로드하지 않는다.
    // 정확한 역할 수요가 있으면 다운로드 원본을 우선 제작 후보로 배정하되 내부 후보도 남긴다.
    const originalRequested=(!asset||sourceRoles.length>0)&&planOriginalAcquisition(
      family,sourceRoles,asset?'REUSABLE_LIBRARY_VS_DOWNLOADED_ORIGINAL':'ORIGINAL_SOURCE_FIRST_ON_DEMAND',
      asset?.id||''
    );
    if(asset){
      const mode=internalAssetPlatformApplicationMode(asset,target);
      const pendingImport=asset?.nativeBindingRequired===true&&!assetRuntimeConsumerVerified(asset);
      pushAction({
        action:mode==='USE_AS_IS'&&!pendingImport?'USE':'ADAPT',
        assetId:clean(asset.id)||null,
        family,
        reason:pendingImport?'REUSABLE_LIBRARY_NATIVE_IMPORT_REQUIRED':mode==='USE_AS_IS'?'REUSABLE_LIBRARY_MATCH':'REUSABLE_LIBRARY_ADAPTATION',
        applicationMode:mode,roleEvidence:roleEvidenceById.get(clean(asset.id))
      });
    }else if(!originalRequested){
      // [부족 자산] 같은 family가 아예 없는 게임도 역할별 요청을 지우지 않고 기존 수급 목록으로 전달한다.
      const unmetRoles=sourceRoles.filter(role=>role&&role!=='generic');
      if(unmetRoles.length){
        for(const role of unmetRoles)pushAction({
          action:'HOLD',assetId:null,family,requestedRole:role,
          reason:'CURRENT_GAME_MISSING_ROLE_UNRESOLVED',
          roleEvidence:{requestedRoles:[role],matchedRoles:[],verifiedRoleMatch:false},
          gameSourceComparisonRequired:true,runtimeVerificationGranted:false
        });
      }else pushAction({action:'HOLD',assetId:null,family,
        reason:'ROLE_REQUIREMENT_UNRESOLVED',
        roleEvidence:{requestedRoles:sourceRoles,matchedRoles:[],verifiedRoleMatch:false}});
    }
  }
  const heldVolumeActions=(executionPlan?.nextVolumeActions||[]).filter(row=>
    !assetDomainFamilies(row?.domain).some(family=>requiredFamilySet.has(family))
  ).map(row=>Object.freeze({
    action:'HOLD',
    family:assetDomainFamilies(row?.domain)[0]||null,
    domain:clean(row?.domain).toUpperCase()||null,
    assetId:null,
    ideaId:clean(row?.ideaId)||null,
    reason:'REFERENCE_VOLUME_ONLY_NO_CURRENT_GAME_DEMAND'
  }));
  if(!actions.length)pushAction({action:'HOLD',assetId:null,family:null,reason:'NO_CURRENT_GAME_DEMAND_OR_SAFE_INDEPENDENT_WORK'});
  // [원본 수급 요청] 동일 게임/역할에 대해 기존 작업목록 안에서만 수급한다.
  // 등록·검증되지 않은 링크는 요청으로만 남고, 자동 다운로드/게임 교체를 허가하지 않는다.
  const libraryDownloadRequests=freezeList((id?actions:[]).filter(row=>row.action==='ACQUIRE_ADAPT'
    ||row.action==='HOLD'&&clean(row.requestedRole)&&clean(row.reason).includes('MISSING_ROLE'))
    .map(row=>freeze({
      gameId:id,target:platform,family:clean(row.family)||null,requestedRole:clean(row.requestedRole)||null,
      state:row.action==='ACQUIRE_ADAPT'?'SELECTED_CC0_SOURCE_REQUIRES_EXACT_ACQUISITION':'VERIFIED_SOURCE_CATALOG_GAP',
      selectedSourceId:clean(row.externalAcquisition?.sourceId)||null,
      downloadUrl:clean(row.externalAcquisition?.downloadUrl)||null,
      verifiedSha256:clean(row.externalAcquisition?.sourceHash)||null,
      licenseEvidenceUrl:clean(row.externalAcquisition?.licenseEvidenceUrl)||null,
      route:'EXISTING_ASSET_DEVELOPMENT_ON_DEMAND',
      originalSourceShaAndRightsRequired:true,gameBindingRequiresRuntimeQa:true,
      autoSourceFetchAllowed:row.action==='ACQUIRE_ADAPT'
        &&Boolean(row.externalAcquisition?.sourceHash)&&Boolean(row.externalAcquisition?.localSourcePath),
      directGameReplacementAuthorized:false,externalLearningApprovalUnchanged:true
    })));
  const familyKeys=unique([...requiredFamilies,...currentFamilyCounts.keys(),...repairsByFamily.keys()]).sort();
  const families=Object.fromEntries(familyKeys.map(family=>[family,Object.freeze({
    used:currentFamilyCounts.get(family)||0,
    missing:requiredFamilySet.has(family)&&(currentFamilyCounts.get(family)||0)===0?1:0,
    repair:(repairsByFamily.get(family)||[]).length
  })]));
  return Object.freeze({
    version:1,
    gameId:id||null,
    currentConsumers:currentAssets.length,
    intendedOnly:intendedOnlyCount,
    requiredFamilies:Object.freeze(requiredFamilies),
    families:Object.freeze(families),
    roleGaps:Object.freeze(roleGaps),
    missingRoleCount:roleGaps.reduce((sum,row)=>sum+row.missingRoles.length,0),
    existingGameRoleCoverageIndependentByFamily:true,
    missingRolesNeverClaimRuntimeVerified:true,
    nextActions:Object.freeze(actions.slice(0,INTERNAL_ASSET_LIBRARY_AUTOMATION_CONTRACT.supplyDecisionSummaryActionLimit)),
    libraryDownloadRequests,
    usedAssetDetailActionCount:actions.filter(row=>row.action==='IMPROVE'&&row.detailRefinement?.gameId===id).length,
    usedAssetDetailRequiresVerifiedLearning:true,
    heldActions:Object.freeze(heldVolumeActions.slice(0,INTERNAL_ASSET_LIBRARY_AUTOMATION_CONTRACT.supplyDecisionSummaryActionLimit)),
    heldVolumeActionCount:heldVolumeActions.length,
    selectedOnDemandExternalGapCount:actions.filter(row=>row.action==='ACQUIRE_ADAPT').length,
    similarCc0VisualProxyCandidateCount:actions.filter(row=>row.similarCC0VisualProxy===true).length,
    directActorOriginalCandidateCount:actions.filter(row=>row.externalAcquisition?.sourceType==='ROBLOX_ACTOR_3D').length,
    externalSourcesDoNotBecomeRegisteredAssetsBySelection:true,
    decisionVocabulary:ASSET_SUPPLY_DECISIONS,
    currentConsumerFields:Object.freeze(['consumerGameIds','sourceBoundConsumerGameIds']),
    intendedConsumerIsNotCurrentUse:true,
    volumeTargetsAdvisoryOnly:true,
    safeWorkShortageMayLeaveSlotsIdle:true,
    sourceConsumerSummary:sourceConsumerSummary||null,
    productionVerificationGranted:false,
    runtimeVerificationGranted:false
  });
}
function sourceConsumerEligibleGame(game={}){
  const lifecycle=clean(game.lifecycleState||game?.canonical?.lifecycle?.state||'ACTIVE').toUpperCase();
  const production=clean(game.productionClass||game?.canonical?.production?.class||game.homepageCategory).toUpperCase().replaceAll('-','_');
  return lifecycle==='ACTIVE'&&['RELEASE_CONFIRMED','DEVELOPMENT_CONFIRMED'].includes(production);
}
function sourceConsumerRoots({repoRoot,game}={}){
  const id=clean(game?.id||game?.gameId);
  const targets=game?.targetSourcePaths&&typeof game.targetSourcePaths==='object'?Object.values(game.targetSourcePaths):[];
  const candidates=unique([
    game?.targetSourcePath,...targets,game?.robloxProjectPath,game?.unityProjectPath,game?.webPath,game?.projectPath,
    game?.canonical?.sources?.web?.projectPath,
    game?.canonical?.sources?.roblox?.projectPath,game?.canonical?.sources?.unity?.projectPath,
    id?'roblox-games/'+id:'',id?'unity-games/'+id:'',id?'web-games/'+id:''
  ].map(sourceConsumerPath).filter(Boolean));
  const out=[];
  for(const relative of candidates){
    if(!/^(?:roblox-games|unity-games|web-games)\/[A-Za-z0-9._-]+(?:\/.*)?$/.test(relative))continue;
    const absolute=path.resolve(repoRoot,relative);
    const resolved=sourceConsumerPath(path.relative(repoRoot,absolute));
    if(resolved.startsWith('../'))continue;
    try{if(fs.statSync(absolute).isDirectory())out.push({relative:resolved,absolute});}catch{}
  }
  return out.filter((row,index,list)=>list.findIndex(other=>other.relative===row.relative)===index)
    .sort((a,b)=>a.relative.localeCompare(b.relative));
}
function sourceConsumerAssetReference({repoRoot,file,raw}={}){
  const value=clean(raw).replaceAll('\\','/');
  const allowed=/^(?:assets\/|web-games\/[A-Za-z0-9._-]+\/|unity-games\/[A-Za-z0-9._-]+\/Assets\/|roblox-games\/[A-Za-z0-9._-]+\/)/;
  let absolute='';
  if(value.startsWith('/')&&allowed.test(value.slice(1)))absolute=path.resolve(repoRoot,value.slice(1));
  else if(allowed.test(value))absolute=path.resolve(repoRoot,value);
  else if(/^(?:\.\.\/|\.\/)+/.test(value))absolute=path.resolve(path.dirname(file),value);
  if(!absolute)return'';
  const relative=sourceConsumerPath(path.relative(repoRoot,absolute));
  if(relative.startsWith('../')||!allowed.test(relative))return'';
  try{return fs.statSync(absolute).isFile()?relative:'';}catch{return'';}
}
function collectSourceConsumerJsonPaths(value,{repoRoot,file,out}={}){
  if(Array.isArray(value)){for(const child of value)collectSourceConsumerJsonPaths(child,{repoRoot,file,out});return;}
  if(!value||typeof value!=='object')return;
  for(const [key,child] of Object.entries(value)){
    if(key==='$path'&&typeof child==='string'){
      const relative=sourceConsumerAssetReference({repoRoot,file,raw:child});
      if(relative)out.add(relative);
    }
    if(child&&typeof child==='object')collectSourceConsumerJsonPaths(child,{repoRoot,file,out});
  }
}
function sourceConsumerManagedTokens(source=''){
  const byFamily=new Map();
  let cursor=0;
  while(cursor<source.length){
    const start=source.indexOf('StudioAssets',cursor);
    if(start<0)break;
    const endMarker=source.indexOf('-- STUDIO_ASSET_BINDING_END',start);
    const end=endMarker>=0?endMarker:Math.min(source.length,start+60000);
    const block=source.slice(start,end);
    for(const match of block.matchAll(/\b([A-Z][A-Z0-9_]*)\s*=\s*\{([^{}]{0,30000})\}/g)){
      const family=clean(match[1]).toUpperCase();
      if(family==='FAMILIES')continue;
      const set=byFamily.get(family)||new Set();
      for(const tokenMatch of match[2].matchAll(/["']([A-Za-z0-9][A-Za-z0-9_.:-]{1,95})["']/g)){
        set.add(clean(tokenMatch[1]).toLowerCase());
      }
      if(set.size)byFamily.set(family,set);
    }
    cursor=end;
  }
  return byFamily;
}
function sourceConsumerUsageSource(source=''){
  let out=source.replace(/-- STUDIO_ASSET_BINDING_BEGIN[\s\S]*?-- STUDIO_ASSET_BINDING_END/g,' ');
  if(out===source){
    const start=out.indexOf('StudioAssets');
    const end=start>=0?out.indexOf('-- STUDIO_ASSET_BINDING_END',start):-1;
    if(start>=0&&end>start)out=out.slice(0,start)+' '+out.slice(end+'-- STUDIO_ASSET_BINDING_END'.length);
  }
  return out;
}
function sourceConsumerSnapshot({repoRoot=process.cwd(),game={}}={}){
  const gameId=clean(game.id||game.gameId);
  const roots=sourceConsumerRoots({repoRoot,game});
  const assetPaths=new Map(),tokens=new Map(),usageTokens=new Map(),nativeAssetIds=new Map(),managedByFamily=new Map(),managedFiles=new Set(),fingerprintRows=[];
  let scannedFileCount=0,scannedBytes=0;
  const addToken=(target,token,file)=>{
    const normalized=clean(token).toLowerCase();
    if(normalized&&!target.has(normalized))target.set(normalized,file);
  };
  const addAssetPath=(assetPath,file)=>{
    if(assetPath&&!assetPaths.has(assetPath))assetPaths.set(assetPath,file);
  };
  for(const root of roots){
    const stack=[root.absolute];
    while(stack.length&&scannedFileCount<768&&scannedBytes<24*1024*1024){
      const dir=stack.pop();
      let entries=[];try{entries=fs.readdirSync(dir,{withFileTypes:true}).sort((a,b)=>a.name.localeCompare(b.name));}catch{continue;}
      for(let i=entries.length-1;i>=0;i--){
        const entry=entries[i],file=path.join(dir,entry.name);
        if(entry.isDirectory()){
          if(!SOURCE_CONSUMER_SKIP_DIRS.has(entry.name))stack.push(file);
          continue;
        }
        if(!entry.isFile()||!SOURCE_CONSUMER_EXTENSIONS.has(path.extname(entry.name).toLowerCase()))continue;
        let stat;try{stat=fs.statSync(file);}catch{continue;}
        if(stat.size<=0||stat.size>2*1024*1024||scannedBytes+stat.size>24*1024*1024)continue;
        let source='';try{source=fs.readFileSync(file,'utf8');}catch{continue;}
        const usageSource=sourceConsumerUsageSource(source);
        scannedFileCount+=1;scannedBytes+=stat.size;
        const relative=sourceConsumerPath(path.relative(repoRoot,file));
        fingerprintRows.push([relative,crypto.createHash('sha256').update(source).digest('hex')]);
        // [실사용 자산 추적] 등록용 StudioAssets 목록은 소비 근거가 아니다.
        // 현재 게임 코드의 실제 원자 사용 호출만 식별자 바인딩으로 기록한다.
        // Escaped fixture/newline records can contain a literal \\n before a comment;
        // exclude that comment from native ID usage evidence as well.
        const usageBody=usageSource.replace(/\\n(?=\s*(?:--|\/\/))/g,'\n').replace(/^\s*(?:--|\/\/)[^\r\n]*/gm,' ');
        for(const match of usageBody.matchAll(/\bhasStudioAssetAtom\s*\(\s*(?:['"][A-Z][A-Z0-9_]*['"]\s*,\s*)?['"]([A-Za-z][A-Za-z0-9_.:-]{1,95})['"]\s*\)/g)){
          addToken(usageTokens,match[1],relative);
        }
        for(const match of usageBody.matchAll(/\btable\.find\s*\(\s*studioAssetFamily\s*\(\s*['"][A-Z][A-Z0-9_]*['"]\s*\)\s*,\s*['"]([A-Za-z][A-Za-z0-9_.:-]{1,95})['"]\s*\)/g)){
          addToken(usageTokens,match[1],relative);
        }
        // 기존 팩토리의 실제 Create 호출까지 연결된 ID만 소비로 기록한다.
        // 카탈로그 선언만으로는 바인딩 또는 런타임 검증을 부여하지 않는다.
        for(const call of usageBody.matchAll(/\b[A-Za-z_]\w*Factory\s*\.\s*Create\s*\(\s*(?:["']([A-Za-z][A-Za-z0-9_.:-]{1,95})["']|([A-Za-z_]\w*)\b)/g)){
          if(call[1]){addToken(usageTokens,call[1],relative);continue;}
          const variable=call[2];
          const assignment=new RegExp('\\blocal\\s+'+variable+'\\s*=\\s*([A-Za-z_]\\w*)\\s*\\[[^\\]\\r\\n]+\\]','g');
          for(const use of usageBody.matchAll(assignment)){
            const table=new RegExp('\\blocal\\s+'+use[1]+'\\s*=\\s*\\{([^{}]{1,65536})\\}','g');
            for(const declaration of usageBody.matchAll(table)){
              for(const value of declaration[1].matchAll(/=\s*["']([A-Za-z][A-Za-z0-9_.:-]{1,95})["']/g))addToken(usageTokens,value[1],relative);
            }
          }
        }
        // [웹 UI 자산 연결] 실제 렌더/로딩 문맥에 등장한 경로만 회사 자산 소비로 기록한다.
        // 주석/등록부 선언은 증거가 아니며, 정적 소스 연결만으로 런타임 검증을 부여하지 않는다.
        const webConsumer=root.relative.startsWith('web-games/');
        const pathUsageSource=webConsumer
          ?usageBody.replace(/<!--[\s\S]*?-->|\/\*[\s\S]*?\*\//g,' ')
            .replace(/(?:^|[;>\r\n])\s*\/\/[^\r\n]*/g,' ')
          :source;
        for(const match of pathUsageSource.matchAll(/((?:\.\.\/|\.\/)*(?:assets\/|web-games\/[A-Za-z0-9._-]+\/|unity-games\/[A-Za-z0-9._-]+\/Assets\/|roblox-games\/[A-Za-z0-9._-]+\/)[A-Za-z0-9._/-]+)/g)){
          if(webConsumer){
            const before=pathUsageSource.slice(Math.max(0,match.index-120),match.index);
            // 파일 테이블 별칭은 실제 로더 순회가 있어야만 소스 사용으로 인정한다.
            // 목록 선언 하나만으로 미사용 에셋을 게임 연결 완료로 계산하지 않는다.
            const loadedFileTable=/\b(?:const|let)\s+files\s*=\s*\{[^{}]{0,120}$/i.test(before)
              &&/\bObject\.entries\(files\)/.test(pathUsageSource)
              &&/\.loadAsync\s*\(/.test(pathUsageSource);
            if(!loadedFileTable&&!/\b(?:src|href|poster|url|load|loadAsync|fetch|import|texture|textures|tex|sprite|sprites|image|images|img|icon|icons|model|models|frame|frames|asset|assets|glb|surfaceTexture|background|font|audio|sound|effect|vfx)\b/i.test(before))continue;
          }
          addAssetPath(sourceConsumerAssetReference({repoRoot,file,raw:match[1]}),relative);
        }
        // Count native imported IDs only at executable load sites, never mere catalog declarations.
        if(root.relative.startsWith('roblox-games/')){
          for(const match of usageBody.matchAll(/\b(?:LoadAssetAsync|LoadAsset)\s*\(\s*(?:(?:[A-Za-z_]\w*)\s*,\s*)?(\d{6,})\s*\)/g))addToken(nativeAssetIds,match[1],relative);
        }
        // Unity Resources.Load consumes imported assets without their extensions.
        // Resolve only exact existing native files referenced by executable game code.
        // This is source-bound evidence, never proof of an actual rendered frame.
        if(root.relative.startsWith('unity-games/')){
          const resourceRoot=root.relative+'/Assets/Resources/';
          const extensions=['.obj','.fbx','.prefab','.asset','.mat','.png','.jpg','.jpeg','.json','.wav','.ogg','.mp3','.glb','.gltf'];
          const bindResource=resource=>{
            if(!/^[A-Za-z0-9_-]+(?:\/[A-Za-z0-9_-]+)*$/.test(resource))return;
            for(const extension of extensions){
              const assetPath=sourceConsumerAssetReference({repoRoot,file,raw:resourceRoot+resource+extension});
              addAssetPath(assetPath,relative);
            }
          };
          for(const match of usageSource.matchAll(/\bResources\.Load(?:<[^>]+>)?\s*\(\s*["']([A-Za-z0-9_/-]+)["']/g)){
            bindResource(match[1]);
          }
          // Existing Unity-native visual consumer resolves CompanyAssets/<name> in
          // BindCompanyVisual. Bind literal/conditional call sites only when that
          // actual Resources.Load implementation exists in this same source file.
          if(/\bResources\.Load(?:<[^>]+>)?\s*\(\s*["']CompanyAssets\/["']\s*\+\s*/.test(usageSource)){
            for(const match of usageSource.matchAll(/\bBindCompanyVisual\s*\(\s*(?:[A-Za-z_$][\w$]*\s*\?\s*)?["']([A-Za-z0-9_-]+)["'](?:\s*:\s*["']([A-Za-z0-9_-]+)["'])?/g)){
              bindResource('CompanyAssets/'+match[1]);
              if(match[2])bindResource('CompanyAssets/'+match[2]);
            }
          }
        }
        if(path.extname(entry.name).toLowerCase()==='.json'){
          try{
            const found=new Set();
            collectSourceConsumerJsonPaths(JSON.parse(source),{repoRoot,file,out:found});
            for(const assetPath of found)addAssetPath(assetPath,relative);
          }catch{}
        }
        if(/STUDIO_ASSET_BINDING_(?:BEGIN|VERSION)|\bStudioAssets\s*=/.test(source)){
          managedFiles.add(relative);
          for(const [family,set] of sourceConsumerManagedTokens(source)){
            const target=managedByFamily.get(family)||new Map();
            for(const token of set)if(!target.has(token))target.set(token,relative);
            managedByFamily.set(family,target);
          }
        }
        if(scannedFileCount>=768||scannedBytes>=24*1024*1024)break;
      }
    }
  }
  fingerprintRows.sort((a,b)=>a[0].localeCompare(b[0]));
  const snapshot=Object.freeze({
    gameId,roots:Object.freeze(roots.map(row=>row.relative)),assetPaths,tokens,usageTokens,nativeAssetIds,managedByFamily,managedFiles,
    scannedFileCount,scannedBytes,
    sourceFingerprint:crypto.createHash('sha256').update(JSON.stringify(fingerprintRows)).digest('hex')
  });
  return snapshot;
}
function sourceConsumerAssetPaths(asset={}){
  const allowed=/^(?:assets\/|web-games\/[A-Za-z0-9._-]+\/|unity-games\/[A-Za-z0-9._-]+\/Assets\/|roblox-games\/[A-Za-z0-9._-]+\/)/;
  return unique([
    ...(asset.sourceFiles||[]),clean(asset.path).replace(/^\//,''),
    ...(asset.nativeArtifacts||[]),asset.masterGlb,asset.meshArtifact,
    ...(asset.fileRoles?.models||[]),...(asset.fileRoles?.runtimeCode||[]),
    ...(asset.fileRoles?.materials||[]),...(asset.fileRoles?.textures||[])
  ].map(sourceConsumerPath).filter(value=>allowed.test(value)));
}
function sourceConsumerIdentityTokens(asset={}){
  return unique([
    asset.skinId,asset.atomId,asset.assetId,
    asset?.bindingHint?.skinId,asset?.bindingHint?.atomId,asset?.bindingHint?.assetId,
    asset.robloxAssetId,asset?.platformVariants?.ROBLOX?.assetId
  ].map(clean).filter(value=>value.length>=2));
}
export function synchronizeSourceBoundAssetConsumers({repoRoot=process.cwd(),registry={},gameCatalog=null}={}){
  const original=registry&&typeof registry==='object'?registry:{};
  const catalog=gameCatalog||readJson(path.join(repoRoot,'game-catalog.json'),{games:[]});
  const games=(catalog.games||[]).filter(sourceConsumerEligibleGame).sort((a,b)=>clean(a.id||a.gameId).localeCompare(clean(b.id||b.gameId)));
  const next={...original,assets:(Array.isArray(original.assets)?original.assets:[]).map(asset=>({...asset}))};
  const previousDynamicByAsset=new Map((original.assets||[]).map(asset=>[clean(asset.id),unique(asset.sourceBoundConsumerGameIds||[])]));
  // 한 planning cycle에서 asset path/identity를 한 번 계산하고 모든 게임 snapshot 조회가 같은 metadata를 재사용한다.
  const sourceMetaByAsset=new Map(next.assets.map(asset=>{
    const packId=clean(asset.packId),id=clean(asset.id);
    return [asset,Object.freeze({
      packId,isPack:Boolean(packId&&packId===id),
      family:clean(asset.family||asset.category).toUpperCase(),
      paths:Object.freeze(sourceConsumerAssetPaths(asset)),
      identities:Object.freeze(sourceConsumerIdentityTokens(asset))
    })];
  }));
  const packAssets=next.assets.filter(asset=>sourceMetaByAsset.get(asset)?.isPack);
  const snapshots=games.map(game=>({game,snapshot:sourceConsumerSnapshot({repoRoot,game})}));
  const packLinks=new Map();
  for(const {game,snapshot} of snapshots){
    const gameId=clean(game.id||game.gameId),linked=new Map();
    for(const asset of packAssets){
      const meta=sourceMetaByAsset.get(asset);
      const matches=meta.paths.filter(assetPath=>snapshot.assetPaths.has(assetPath));
      if(matches.length)linked.set(clean(asset.id),matches);
    }
    packLinks.set(gameId,linked);
  }
  const bindings=[],relations=[];
  const consumerSummaryByGameId=new Map(snapshots.map(({game})=>[
    clean(game.id||game.gameId),
    {currentConsumers:0,intendedOnly:0,families:new Map()}
  ]));
  let intendedOnlyAssetCount=0;
  for(const asset of next.assets){
    const meta=sourceMetaByAsset.get(asset);
    const assetBindings=[],packId=meta.packId,isPack=meta.isPack,family=meta.family,identities=meta.identities;
    for(const {game,snapshot} of snapshots){
      const gameId=clean(game.id||game.gameId);
      if(!snapshot.roots.length)continue;
      const directPaths=meta.paths.filter(assetPath=>snapshot.assetPaths.has(assetPath));
      const literalIds=identities.filter(value=>snapshot.usageTokens.has(value.toLowerCase()));
      const managed=identities.filter(value=>snapshot.managedByFamily.get(family)?.has(value.toLowerCase())&&snapshot.usageTokens.has(value.toLowerCase()));
      const linkedPack=packId&&!isPack?packLinks.get(gameId)?.get(packId)||[]:[];
      let mode='',evidenceFiles=[],matchedIds=[];
      if((!packId||isPack)&&directPaths.length){
        mode='PROJECT_ASSET_PATH';
        evidenceFiles=directPaths.map(assetPath=>snapshot.assetPaths.get(assetPath));
      }else if(packId&&!isPack&&(linkedPack.length||directPaths.length)&&literalIds.length){
        mode='PACK_PATH_AND_IDENTITY';matchedIds=literalIds;
        evidenceFiles=[
          ...linkedPack.map(assetPath=>snapshot.assetPaths.get(assetPath)),
          ...directPaths.map(assetPath=>snapshot.assetPaths.get(assetPath)),
          ...literalIds.map(value=>snapshot.usageTokens.get(value.toLowerCase()))
        ];
      }else if(meta.family&&clean(asset.robloxAssetId||asset?.platformVariants?.ROBLOX?.assetId)&&snapshot.nativeAssetIds.has(clean(asset.robloxAssetId||asset?.platformVariants?.ROBLOX?.assetId))){
        mode='NATIVE_RUNTIME_LOAD_CALL';matchedIds=[clean(asset.robloxAssetId||asset?.platformVariants?.ROBLOX?.assetId)];
        evidenceFiles=[snapshot.nativeAssetIds.get(matchedIds[0])];
      }else if(managed.length&&(asset.atomId||asset.assetId||asset?.bindingHint?.configCollection)){
        mode='MANAGED_LIBRARY_IDENTITY';matchedIds=managed;
        evidenceFiles=[
          ...managed.map(value=>snapshot.managedByFamily.get(family)?.get(value.toLowerCase())),
          ...managed.map(value=>snapshot.usageTokens.get(value.toLowerCase())),
          ...snapshot.managedFiles
        ];
      }
      if(!mode)continue;
      const classification=assetConsumerRelationClassification(asset,gameId,true);
      const binding=Object.freeze({
        gameId,classification,mode,bindingMode:mode,family,
        identities:Object.freeze(unique(matchedIds)),
        evidenceFiles:Object.freeze(unique(evidenceFiles).sort().slice(0,8)),
        sourceFingerprint:snapshot.sourceFingerprint,
        sourceBound:true,runtimeVerified:classification==='RUNTIME_VERIFIED_CONSUMER',
        productionVerified:false
      });
      assetBindings.push(binding);
      const relation=Object.freeze({assetId:clean(asset.id),...binding});
      bindings.push(relation);relations.push(relation);
    }
    const currentBoundGames=new Set(assetBindings.map(row=>row.gameId));
    if(assetBindings.length){
      asset.sourceBoundConsumerGameIds=unique(assetBindings.map(row=>row.gameId)).sort();
      asset.sourceConsumerBindings=assetBindings.sort((a,b)=>a.gameId.localeCompare(b.gameId)||a.mode.localeCompare(b.mode));
      asset.sourceConsumerState=assetBindings.some(row=>row.classification==='RUNTIME_VERIFIED_CONSUMER')?'RUNTIME_VERIFIED_CONSUMER':'ACTUAL_SOURCE_BOUND';
    }else{
      delete asset.sourceBoundConsumerGameIds;
      delete asset.sourceConsumerBindings;
      delete asset.sourceConsumerState;
    }
    const staticConsumerIds=unique(asset.consumerGameIds||[]);
    const intendedConsumerIds=unique(asset.intendedConsumerGameIds||[]);
    const currentConsumerIds=unique([...staticConsumerIds,...currentBoundGames]);
    const currentConsumerSet=new Set(currentConsumerIds);
    for(const gameId of currentConsumerIds){
      const aggregate=consumerSummaryByGameId.get(gameId);
      if(!aggregate)continue;
      aggregate.currentConsumers+=1;
      const familyKey=family||'UNCLASSIFIED';
      aggregate.families.set(familyKey,(aggregate.families.get(familyKey)||0)+1);
    }
    for(const gameId of intendedConsumerIds){
      if(currentConsumerSet.has(gameId))continue;
      const aggregate=consumerSummaryByGameId.get(gameId);
      if(aggregate)aggregate.intendedOnly+=1;
    }
    if(intendedConsumerIds.length&&currentConsumerIds.length===0)intendedOnlyAssetCount+=1;

    const relationGames=new Set(currentBoundGames);
    for(const gameId of staticConsumerIds){
      if(relationGames.has(gameId))continue;
      relations.push(Object.freeze({
        assetId:clean(asset.id),gameId,family,
        classification:assetConsumerRelationClassification(asset,gameId,false),
        mode:'STATIC_CONSUMER_HISTORY',bindingMode:'STATIC_CONSUMER_HISTORY',
        evidenceFiles:Object.freeze([]),sourceFingerprint:null,sourceBound:false,
        runtimeVerified:assetRuntimeConsumerVerified(asset),productionVerified:asset.productionVerified===true
      }));
      relationGames.add(gameId);
    }
    for(const gameId of intendedConsumerIds){
      if(relationGames.has(gameId))continue;
      relations.push(Object.freeze({
        assetId:clean(asset.id),gameId,family,classification:'INTENDED_ONLY',
        mode:'INTENDED_CONSUMER',bindingMode:'INTENDED_CONSUMER',
        evidenceFiles:Object.freeze([]),sourceFingerprint:null,sourceBound:false,
        runtimeVerified:false,productionVerified:false
      }));
      relationGames.add(gameId);
    }
    for(const gameId of previousDynamicByAsset.get(clean(asset.id))||[]){
      // 이번에 검사하지 않은 게임은 오래된 연결로 판정하거나 삭제하지 않는다.
      if(!consumerSummaryByGameId.has(gameId)||currentBoundGames.has(gameId))continue;
      relations.push(Object.freeze({
        assetId:clean(asset.id),gameId,family,classification:'STALE_SOURCE_BINDING',
        mode:'STALE_SOURCE_BINDING',bindingMode:'STALE_SOURCE_BINDING',
        evidenceFiles:Object.freeze([]),sourceFingerprint:null,sourceBound:false,
        runtimeVerified:false,productionVerified:false
      }));
    }
  }
  const modes={};for(const row of bindings)modes[row.mode]=(modes[row.mode]||0)+1;
  const relationStates={};for(const row of relations)relationStates[row.classification]=(relationStates[row.classification]||0)+1;
  const gameSummaries=snapshots.map(({game,snapshot})=>{
    const gameId=clean(game.id||game.gameId);
    const aggregate=consumerSummaryByGameId.get(gameId)||{currentConsumers:0,intendedOnly:0,families:new Map()};
    const families=Object.fromEntries([...aggregate.families.entries()]
      .sort(([a],[b])=>a.localeCompare(b))
      .map(([name,used])=>[name,Object.freeze({used,missing:0,repair:0})]));
    return Object.freeze({
      gameId,currentConsumers:aggregate.currentConsumers,intendedOnly:aggregate.intendedOnly,
      sourceFingerprint:snapshot.sourceFingerprint,
      scannedFileCount:snapshot.scannedFileCount,
      families:Object.freeze(families),
      nextActions:Object.freeze([])
    });
  });
  const summary=Object.freeze({
    version:2,status:'SOURCE_BOUND_CONSUMER_SYNC',dynamicSourceSearch:true,
    scannedGameCount:snapshots.length,
    scannedFileCount:snapshots.reduce((sum,row)=>sum+row.snapshot.scannedFileCount,0),
    scannedBytes:snapshots.reduce((sum,row)=>sum+row.snapshot.scannedBytes,0),
    boundAssetCount:new Set(bindings.map(row=>row.assetId)).size,
    bindingCount:bindings.length,relationCount:relations.length,
    relationStates:Object.freeze(relationStates),
    staleSourceBindingCount:Number(relationStates.STALE_SOURCE_BINDING||0),
    runtimeVerifiedConsumerCount:Number(relationStates.RUNTIME_VERIFIED_CONSUMER||0),
    actualSourceBoundCount:Number(relationStates.ACTUAL_SOURCE_BOUND||0),
    intendedOnlyRelationCount:Number(relationStates.INTENDED_ONLY||0),
    intendedOnlyAssetCount,
    modes:Object.freeze(modes),
    gameSummaries:Object.freeze(gameSummaries),
    currentConsumerFields:Object.freeze(['consumerGameIds','sourceBoundConsumerGameIds']),
    sourceBoundConsumerIsDerivedView:true,
    unmatchedRelationClassification:'NOT_BOUND',
    sourceOnlyDoesNotGrantRuntimeVerification:true,
    productionVerificationUnchanged:true,
    runtimeVerificationUnchanged:true,
    newWorkflowCreated:false,newQueueCreated:false,newSchedulerCreated:false,newPipelineCreated:false
  });
  return Object.freeze({registry:next,bindings:Object.freeze(bindings),relations:Object.freeze(relations),summary});
}

export function synchronizeCompanyCommonAssetRegistry({repoRoot=process.cwd(),registry=null,persist=true,consumerGameIds=null}={}){
  const registryPath=path.join(repoRoot,'company-asset-library.json');
  // [원자적 읽기] 같은 원장 바이트를 한 번만 읽어 해시 및 파싱에 공유한다.
  const registrySnapshot=persist&&fs.existsSync(registryPath)?fs.readFileSync(registryPath,'utf8'):null;
  const registrySnapshotHash=registrySnapshot===null?null
    :crypto.createHash('sha256').update(registrySnapshot).digest('hex');
  const original=registry||(registrySnapshot===null
    ?readJson(registryPath,{version:0,assets:[],externalSources:[]}):JSON.parse(registrySnapshot));
  // 동기화는 asset top-level 필드만 직접 수정하고 중첩 계약은 교체/읽기만 한다. 3MB registry 전체 JSON deep-copy를 피한다.
  const next={...original,assets:(Array.isArray(original.assets)?original.assets:[]).map(asset=>({...asset}))};
  const gameCatalog=readJson(path.join(repoRoot,'game-catalog.json'),{games:[]});
  const consumerGameScope=Array.isArray(consumerGameIds)
    ?new Set(consumerGameIds.map(clean).filter(Boolean))
    :null;
  const consumerScanCatalog=consumerGameScope
    ?{...gameCatalog,games:(gameCatalog.games||[]).filter(game=>consumerGameScope.has(clean(game.id||game.gameId)))}
    :gameCatalog;
  const catalogs=commonCatalogFiles(repoRoot).map(file=>({path:path.relative(repoRoot,file).replaceAll('\\','/'),catalog:readJson(file,{})})).filter(row=>row.catalog?.packId);
  const fingerprint=catalogFingerprint(catalogs);
  // 한 동기화 사이클에서 registry ID/pack 탐색을 한 번만 색인한다.
  const registryAssetById=new Map();
  const registryAssetsByPackId=new Map();
  for(const asset of next.assets){
    if(asset?.id!==undefined&&asset?.id!==null&&!registryAssetById.has(asset.id))registryAssetById.set(asset.id,asset);
    const packId=asset?.packId;
    if(packId!==undefined&&packId!==null){
      let rows=registryAssetsByPackId.get(packId);
      if(!rows){rows=[];registryAssetsByPackId.set(packId,rows);}
      rows.push(asset);
    }
  }
  const syncRows=catalogs.map(row=>synchronizeCatalogRows({
    registry:next,
    catalog:row.catalog,
    assetById:registryAssetById,
    assetsByPackId:registryAssetsByPackId
  }));

  // [자동 파생 자산화] 기존 GRAPHICS_PRODUCTION 동기화가 실제 DCC 결과만 PREPARED 후보로 등록한다.
  // 원본 모델·게임 코드는 불변이며 native 런타임 QA 없이 productionVerified를 올리지 않는다.
  let organizationAssetsChanged=false;
  const derivedSync={inspected:0,registered:0,duplicates:0,rejected:0,failureCounts:{}};
  const verifiedDerivativeFingerprints=new Map();
  const derivedRoot=path.join(repoRoot,'assets','generated');
  let canonicalAssetRoot='',canonicalDerivedRoot='';
  try{
    canonicalAssetRoot=fs.realpathSync(path.join(repoRoot,'assets'));
    canonicalDerivedRoot=fs.realpathSync(derivedRoot);
  }catch{}
  if(canonicalAssetRoot&&canonicalDerivedRoot.startsWith(canonicalAssetRoot+path.sep)){
    const sourceByPath=new Map(),sourceHashCache=new Map();
    const sourceFileSha256=full=>{
      if(!sourceHashCache.has(full)){
        sourceHashCache.set(full,crypto.createHash('sha256').update(fs.readFileSync(full)).digest('hex'));
      }
      return sourceHashCache.get(full);
    };
    const allowedSource=asset=>{
      const license=clean(asset?.license).toLowerCase();
      // Do not reintroduce old self-authored/CC-BY models into shared
      // derived-asset discovery while retaining existing game consumers.
      return !asset?.parentSourceId&&!asset?.derivedFromAssetId
        &&/^(?:cc0(?:-1\.0)?|cc0 1\.0 universal)$/.test(license)
        &&!internalAssetHardBlockReason(asset);
    };
    for(const asset of next.assets){
      if(!allowedSource(asset))continue;
      for(const raw of unique([asset?.path,asset?.masterGlb,...(asset?.sourceFiles||[])])){
        const relative=clean(raw).replaceAll('\\','/').replace(/^\/+/,'');
        if(/^assets\/[a-zA-Z0-9_.\/-]+\.(?:glb|obj|stl)$/i.test(relative)
          &&!relative.split('/').includes('..')){
          const owners=sourceByPath.get(relative)||[];
          if(!owners.some(row=>row.id===asset.id)){
            owners.push(asset);
            sourceByPath.set(relative,owners);
          }
        }
      }
    }
    const listDirs=directory=>{
      try{return fs.readdirSync(directory,{withFileTypes:true}).filter(row=>row.isDirectory()&&/^[a-z0-9][a-z0-9._-]*$/i.test(row.name));}catch{return[];}
    };
    const actualFile=relative=>{
      if(!/^assets\/[a-zA-Z0-9_.\/-]+$/i.test(relative)||relative.split('/').includes('..'))return null;
      try{
        const full=path.resolve(repoRoot,relative),real=fs.realpathSync(full);
        const stat=fs.lstatSync(full);
        if(!real.startsWith(canonicalAssetRoot+path.sep)||stat.isSymbolicLink()||!stat.isFile()
          ||stat.size<8||stat.size>64*1024*1024)return null;
        return{full:real,size:stat.size};
      }catch{return null;}
    };
    for(const platform of ['roblox','unity','web']){
      const platformRoot=path.join(canonicalDerivedRoot,platform);
      for(const game of listDirs(platformRoot)){
        if(consumerGameScope&&!consumerGameScope.has(game.name))continue;
        for(const type of listDirs(path.join(platformRoot,game.name))){
          const relative='assets/generated/'+platform+'/'+game.name+'/'+type.name;
          const assetPath=relative+'/asset.glb',masterPath=relative+'/master.glb';
          const previewPath=relative+'/preview.png',evidencePath=relative+'/evidence.json';
          const applicationPath=relative+'/application.json';
          const files=[assetPath,masterPath,previewPath,evidencePath,applicationPath].map(actualFile);
          if(!files[3])continue;
          derivedSync.inspected++;
          if(files.some(row=>!row)){
            derivedSync.rejected++;
            derivedSync.failureCounts.DERIVED_ASSET_ARTIFACT_MISSING=(derivedSync.failureCounts.DERIVED_ASSET_ARTIFACT_MISSING||0)+1;
            continue;
          }
          try{
            const evidence=readJson(files[3].full),application=readJson(files[4].full);
            const provenance=evidence?.sourceMesh,sourcePath=clean(provenance?.sourcePath).replaceAll('\\','/');
            const license=clean(provenance?.license).toLowerCase();
            const family=clean(evidence?.family).toUpperCase();
            // 하나의 공용 메시를 환경 팩·개별 건물·소품이 함께 등록할 수 있다.
            // 첫 번째 경로 소유자가 아닌 실제 family/권리/원본 해시에 일치하는 자산을 선택한다.
            const expectedParentId=clean(provenance?.libraryParentAssetId);
            const parent=(sourceByPath.get(sourcePath)||[])
              .filter(row=>(!expectedParentId||clean(row.id)===expectedParentId)
                &&clean(row.family||row.category).toUpperCase()===family
                &&clean(row.license).toLowerCase()===license
                &&(!clean(row.sourceSha256)||clean(row.sourceSha256)===clean(provenance?.sourceSha256)))
              .sort((a,b)=>Number(Boolean(clean(b.role)))-Number(Boolean(clean(a.role)))
                ||(a.sourceFiles||[]).length-(b.sourceFiles||[]).length
                ||clean(a.id).localeCompare(clean(b.id)))[0]||null;
            if(!parent||!['CHARACTER','CREATURE','BUILDING','ENVIRONMENT','WEAPON','PROP'].includes(family)
              ||family!==clean(parent.family||parent.category).toUpperCase()
              ||license!==clean(parent.license).toLowerCase()
              ||(license==='cc-by'&&!clean(provenance.attribution))
              ||provenance?.sourceFileImmutable!==true
              ||!Array.isArray(provenance?.transformHistory)||provenance.transformHistory.length===0
              ||provenance.transformHistory.some(row=>!['PBR_ROUGHNESS_STYLE_REAUTHOR','PBR_BASE_COLOR_STYLE_REAUTHOR','PBR_METALNESS_STYLE_REAUTHOR','PBR_NORMAL_STYLE_REAUTHOR','PBR_WEAR_STYLE_REAUTHOR','VERIFIED_SOURCE_MESH_RECONSTRUCTION'].includes(clean(row?.kind)))
              ||(provenance.transformHistory.some(row=>row?.kind==='VERIFIED_SOURCE_MESH_RECONSTRUCTION')
                &&(evidence?.meshReconstruction?.meshStaticQaPass!==true
                  ||evidence?.meshReconstruction?.sourceGeometryActuallyChanged!==true
                  ||evidence?.meshReconstruction?.sourceFileImmutable!==true
                  ||clean(evidence?.meshReconstruction?.parentId)!==expectedParentId
                  ||clean(evidence?.meshReconstruction?.parentSha256)!==clean(provenance?.sourceSha256)
                  ||evidence?.meshReconstruction?.finalTriangleCount>450000))
              ||evidence?.generator!=='assets/native-authoring/build-game-visual.py'
              ||evidence?.internalAsset?.library!=='VIBE_STUDIO_ASSET_UNIVERSE'
              ||evidence?.internalAsset?.state!=='PREPARED_NATIVE_QA_PENDING'
              ||evidence?.productionVerified!==false||evidence?.companyPromotionEligible!==false
              ||evidence?.runtimeVerificationState!=='STATIC_BLENDER_QA_PASS_NATIVE_RUNTIME_PENDING'
              ||evidence?.pbrMeshQa?.pass!==true
              ||application?.internalAsset?.originalImmutable!==true
              ||application?.sourceMesh?.sourcePath!==sourcePath)throw new Error('DERIVED_ASSET_PROVENANCE_INVALID');
            const originalFile=actualFile(sourcePath);
            if(!originalFile)throw new Error('DERIVED_ASSET_PARENT_MISSING');
            const originalHash=sourceFileSha256(originalFile.full);
            if(!/^[0-9a-f]{64}$/i.test(clean(provenance.sourceSha256))
              ||originalHash!==provenance.sourceSha256
              ||(clean(parent.sourceSha256)&&clean(parent.sourceSha256)!==originalHash))throw new Error('DERIVED_ASSET_PARENT_HASH_MISMATCH');
            const artifactHash=sourceFileSha256(files[0].full);
            const masterHash=sourceFileSha256(files[1].full);
            if(artifactHash===originalHash||masterHash===originalHash)throw new Error('DERIVED_ASSET_UNCHANGED_SOURCE');
            const preview=fs.readFileSync(files[2].full);
            const previewHash=crypto.createHash('sha256').update(preview).digest('hex');
            if(preview.length<45||!preview.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10]))
              ||preview.readUInt32BE(8)!==13||preview.toString('ascii',12,16)!=='IHDR'
              ||preview.readUInt32BE(16)<1||preview.readUInt32BE(16)>4096
              ||preview.readUInt32BE(20)<1||preview.readUInt32BE(20)>4096
              ||preview.readUInt32BE(preview.length-12)!==0||preview.toString('ascii',preview.length-8,preview.length-4)!=='IEND'
              ||evidence?.artifactHash!==artifactHash||evidence?.previewHash!==previewHash
              ||application?.masterSha256!==artifactHash)throw new Error('DERIVED_ASSET_OUTPUT_HASH_MISMATCH');
            const staticQa=inspectVibeSourceGlb({repoRoot,source:{path:assetPath,sourceHash:artifactHash}});
            const masterQa=inspectVibeSourceGlb({repoRoot,source:{path:masterPath,sourceHash:masterHash}});
            if(staticQa.status!=='INSPECTED_RECONSTRUCTION_INPUT'||masterQa.status!=='INSPECTED_RECONSTRUCTION_INPUT')
              throw new Error('DERIVED_ASSET_GLB_STATIC_QA_FAILED');
            // [실제 메시 독립 검증] 제작기 자체의 "변경됨" 플래그와 달리
            // 원본/결과 GLB의 활성 삼각형 지문을 기존 소스 검사기로 직접 비교한다.
            const authoredGeometryHash=clean(staticQa.inventory?.visibleGeometrySha256);
            const masterGeometryHash=clean(masterQa.inventory?.visibleGeometrySha256);
            if(!/^[a-f0-9]{64}$/.test(authoredGeometryHash)
              ||authoredGeometryHash!==masterGeometryHash)
              throw new Error('DERIVED_ASSET_GEOMETRY_OPTIMIZATION_MISMATCH');
            let sourceGeometryHash=null;
            if(evidence?.meshReconstruction){
              const parentQa=inspectVibeSourceGlb({repoRoot,source:{path:sourcePath,sourceHash:originalHash}});
              sourceGeometryHash=clean(parentQa.inventory?.visibleGeometrySha256);
              if(!/^[a-f0-9]{64}$/.test(sourceGeometryHash)
                ||sourceGeometryHash===authoredGeometryHash)
                throw new Error('DERIVED_ASSET_RECONSTRUCTION_GEOMETRY_UNCHANGED');
            }
            // [중복 정리] 동일한 검증 바이트·권리·패밀리의 파생본은 하나의 정본을 가리킨다.
            // 사용 중인 경로와 게임별 레시피는 삭제하거나 임의로 재연결하지 않는다.
            const dedupFingerprint=[platform,family,license,artifactHash].join(':');
            const id='derived-'+platform+'-'+game.name+'-'+type.name,existing=registryAssetById.get(id);
            const duplicateOf=verifiedDerivativeFingerprints.get(dedupFingerprint)||null;
            if(!duplicateOf)verifiedDerivativeFingerprints.set(dedupFingerprint,id);
            else derivedSync.duplicates++;
            if(existing?.productionVerified===true||existing?.verifiedCompanyReusable===true)continue;
            const candidate={
              id,title:clean(parent.title)||id,family,role:clean(parent.role)||null,
              status:'PREPARED_SOURCE_ONLY',platform:'SHARED_MASTER',preparedForPlatforms:[platform.toUpperCase()],
              path:assetPath,masterGlb:masterPath,previewPath,
              sourceFiles:[sourcePath,assetPath,masterPath],nativeArtifacts:[assetPath,masterPath],
              sourceHash:originalHash,sourceSha256:originalHash,artifactHash,masterGlbHash:masterHash,
              sourceGeometryHash,authoredGeometryHash,
              license:parent.license,sourceUrl:clean(parent.sourceUrl)||null,
              licenseEvidenceUrl:clean(parent.licenseEvidenceUrl)||null,
              duplicateOf,sourceDependencyIds:[clean(parent.id)],
              sourceCredit:clean(provenance.attribution)||null,parentSourceId:clean(parent.id),
              transformHistory:[...provenance.transformHistory],generator:evidence.generator,
              evidenceRef:evidencePath,applicationRef:applicationPath,
              intendedConsumerGameIds:[game.name],consumerGameIds:[],
              runtimeVerificationState:'STATIC_BLENDER_QA_PASS_NATIVE_RUNTIME_PENDING',
              productionVerified:false,verifiedCompanyReusable:false,nativeRuntimeVerified:false,
              platformVariants:{},platformNativeImportRequired:true
            };
            if(existing&&JSON.stringify(Object.fromEntries(Object.keys(candidate).map(key=>[key,existing[key]])))===JSON.stringify(candidate))continue;
            if(existing)Object.assign(existing,candidate);
            else{next.assets.push(candidate);registryAssetById.set(id,candidate);}
            derivedSync.registered++;
            organizationAssetsChanged=true;
          }catch(error){
            derivedSync.rejected++;
            const raw=clean(error?.message),signature=/^DERIVED_ASSET_[A-Z_]+$/.test(raw)?raw:'DERIVED_ASSET_VALIDATION_FAILED';
            derivedSync.failureCounts[signature]=(derivedSync.failureCounts[signature]||0)+1;
          }
        }
      }
    }
  }

  for(const asset of next.assets){
    const family=clean(asset.family||asset.category).toUpperCase();
    const files=unique([
      asset.path,...(asset.sourceFiles||[]),...(asset.nativeArtifacts||[]),
      asset.previewPath,asset.internalAuditEvidenceRef,
      asset.masterGlb,asset.meshArtifact,asset.masterSourcePath,
      asset.meshUpgrade?.model,asset.meshUpgrade?.evidence,
      ...(asset.authoringRecipes||[]).flatMap(recipe=>[
        recipe.script,recipe.editableSource,recipe.preview,recipe.evidenceJson,...(recipe.outputs||[])
      ])
    ].map(value=>clean(value).replaceAll('\\','/').replace(/^\/+/,'').split('#')[0]).filter(Boolean)).sort();
    const previews=new Set([asset.previewPath,...(asset.authoringRecipes||[]).map(recipe=>recipe.preview)].map(value=>clean(value).replace(/^\/+/,'')).filter(Boolean));
    const fileRoles={authoring:[],runtimeCode:[],models:[],previews:[],textures:[],references:[],catalogs:[],support:[]};
    for(const file of files){
      const role=previews.has(file)?'previews'
        :/\.(?:blend|py)$/i.test(file)||/(?:^|\/)(?:build|generate)[^/]*\.(?:mjs|js)$/i.test(file)?'authoring'
        :/\.(?:glb|gltf|fbx|obj|rbxm|rbxmx|rbxl|rbxlx)$/i.test(file)?'models'
        :/(?:^|\/)(?:catalog|research)[^/]*\.(?:json|tsv)$/i.test(file)?'catalogs'
        :/\.(?:png|webp|jpe?g|gif|svg)$/i.test(file)?(/REFERENCE/.test(clean(asset.platform))?'references':'textures')
        :/\.(?:lua|luau|js|mjs|cs)$/i.test(file)?'runtimeCode':'support';
      fileRoles[role].push(file);
    }
    const metadata={family,companyCommonBase:true,reuseScope:'COMPANY_COMMON_BASE',gameExclusive:false,fileRoles:Object.fromEntries(Object.entries(fileRoles).filter(([,files])=>files.length))};
    if(Object.entries(metadata).some(([key,value])=>JSON.stringify(asset[key])!==JSON.stringify(value))){
      Object.assign(asset,metadata);
      organizationAssetsChanged=true;
    }
  }
  next.internalAssetStandard={
    ...(next.internalAssetStandard||{}),
    version:2,
    sharedOrganization:{
      version:2,scope:'ALL_REGISTERED_ASSETS',groupBy:'FAMILY',
      familyOrder:['CHARACTER','CREATURE','BUILDING','ENVIRONMENT','WEAPON','SKILL','MATERIAL','AUDIO','VFX','UI','MOTION','PROP'],
      sortKeys:['FAMILY_ORDER','SUBFAMILY','TITLE_KO','ASSET_ID'],
      sortMode:'STABLE_VIEW_AND_SELECTION_NO_SOURCE_REORDER',
      gameExclusivePacks:false,packIdMeaning:'SOURCE_LINEAGE_NOT_GAME_EXCLUSIVITY',
      originalGameNamedPacksAreSourceLineageOnly:true,originalObjectsAndSourcePathsPreserved:true,
      allExistingAndFutureGamesEligible:true,consumerGameIdsCannotRestrictOtherGames:true,
      noAutomaticMonsterSpawnOrGameplayChange:true,
      fileRoles:['authoring','runtimeCode','models','previews','textures','references','catalogs','support'],
      consumerGameIdsMeaning:'ACTUAL_USAGE_HISTORY_NOT_EXCLUSIVE_OWNERSHIP',
      intendedConsumerGameIdsMeaning:'DEMAND_HINT_NOT_USAGE_RESTRICTION',
      platformCompatibilityRequired:true,roleStyleLicenseAndSecurityCompatibilityRequired:true,
      crossPlatformNativeAdaptationRequired:true,sourcePathsPreserved:true,
      qualityDisplay:{field:'internalAuditScore',maxScore:1000},
      fileClassificationIsNotRuntimeVerification:true
    }
  };

  // [전체 제작물 제거] 카탈로그 동기화가 삭제된 자체 제작물·연습물을 다시 등록하지 않는다.
  const beforePracticeRemoval=next.assets.length;
  next.assets=next.assets.filter(asset=>asset?.license!=='project-original'
    &&asset?.practiceOnly!==true&&asset?.practiceArtifact!==true&&asset?.authority!=='PRACTICE_ONLY');
  const consumerSync=synchronizeSourceBoundAssetConsumers({repoRoot,registry:next,gameCatalog:consumerScanCatalog});
  const sourceConsumerSync=Object.freeze({
    ...consumerSync.summary,
    scanScope:consumerGameScope?'REQUESTED_GAME_IDS':'ALL_ELIGIBLE_GAMES',
    requestedGameIds:freezeList(consumerGameScope?[...consumerGameScope].sort():[])
  });
  // [중앙 실제 사용처 자동 갱신] 소스 연결은 실행검증이나 원본/파생본 교체를 뜻하지 않는다.
  // 게임별 한방패치는 해당 게임의 바인딩만 갱신하고 다른 게임의 확인된 연결을 보존한다.
  if(!consumerGameScope)next.assets=consumerSync.registry.assets;
  else{
    const scannedGameIds=new Set(sourceConsumerSync.gameSummaries.map(game=>game.gameId));
    const scopedAssets=new Map(consumerSync.registry.assets.map(asset=>[clean(asset.id),asset]));
    for(const asset of next.assets){
      const oldBindings=(asset.sourceConsumerBindings||[]).filter(binding=>!scannedGameIds.has(binding.gameId));
      const newBindings=(scopedAssets.get(clean(asset.id))?.sourceConsumerBindings||[]);
      const combined=[...oldBindings,...newBindings].sort((a,b)=>
        a.gameId.localeCompare(b.gameId)||a.mode.localeCompare(b.mode));
      if(combined.length){
        asset.sourceConsumerBindings=combined;
        asset.sourceBoundConsumerGameIds=unique(combined.map(row=>row.gameId)).sort();
        asset.sourceConsumerState=combined.some(row=>row.runtimeVerified===true)
          ?'RUNTIME_VERIFIED_CONSUMER':'ACTUAL_SOURCE_BOUND';
      }else if(scannedGameIds.size){
        delete asset.sourceConsumerBindings;
        delete asset.sourceBoundConsumerGameIds;
        delete asset.sourceConsumerState;
      }
    }
  }
  const qualityInputs=new Map();
  const planningAssets=next.assets.map(asset=>{
    const evidenceRef=clean(asset.internalAuditEvidenceRef);
    if(!evidenceRef.startsWith('assets/')||evidenceRef.split('/').includes('..'))return asset;
    if(!qualityInputs.has(evidenceRef)){
      const evidence=readJson(path.join(repoRoot,evidenceRef),{});
      const axes=evidence?.sourceAudit?.axes;
      qualityInputs.set(evidenceRef,axes&&typeof axes==='object'&&!Array.isArray(axes)?axes:null);
    }
    const axes=qualityInputs.get(evidenceRef);
    return axes?{...asset,internalAuditEvidence:{...(asset.internalAuditEvidence||{}),...axes}}:asset;
  });
  const synchronizedCount=(packId,fallback=0)=>{
    const row=syncRows.find(item=>item.packId===packId);
    return row?Number(row.count||0):Number(fallback||0);
  };
  const seeds=companySeedRows(repoRoot);
  const seedPlan=createCompanySeedAssetIdeationPlan({seeds,assets:next.assets});
  const uiCatalog=catalogs.find(row=>row.catalog.packId==='roblox-common-ui-v1')?.catalog||{};
  const audioRoleIds=collectCommonCatalogAudioRoles(catalogs);
  const previousMaintenance=original?.internalAssetLibraryAutomation?.maintenance||null;
  const libraryPlan=buildInternalAssetLibraryAutomationPlan({
    assets:planningAssets,
    seedPlan,
    uiAtomIds:(uiCatalog.atoms||[]).map(row=>row.atomId),
    audioRoleIds,
    externalSources:next.externalSources||[],
    consumerGames:gameCatalog.games||[],
    previousMaintenance
  });
  const dynamicPlanningAssets=consumerSync.registry.assets.map(asset=>{
    const evidenceRef=clean(asset.internalAuditEvidenceRef);
    if(!evidenceRef.startsWith('assets/')||evidenceRef.split('/').includes('..'))return asset;
    const axes=qualityInputs.get(evidenceRef);
    return axes?{...asset,internalAuditEvidence:{...(asset.internalAuditEvidence||{}),...axes}}:asset;
  });
  const executionAutomationPlan=buildInternalAssetLibraryAutomationPlan({
    assets:dynamicPlanningAssets,
    seedPlan,
    uiAtomIds:(uiCatalog.atoms||[]).map(row=>row.atomId),
    audioRoleIds,
    externalSources:next.externalSources||[],
    consumerGames:gameCatalog.games||[],
    previousMaintenance,
    basePlan:libraryPlan
  });
  const transientMaintenanceReasons=new Set(['INVENTORY_CHANGED','TYPE_OR_ROLE_CHANGED','QUALITY_METADATA_CHANGED']);
  const maintenanceChanged=Boolean(previousMaintenance?.inventoryFingerprint)
    &&(
      previousMaintenance.inventoryFingerprint!==libraryPlan.maintenance.inventoryFingerprint
      ||previousMaintenance.typeRoleFingerprint!==libraryPlan.maintenance.typeRoleFingerprint
      ||previousMaintenance.qualityFingerprint!==libraryPlan.maintenance.qualityFingerprint
    );
  const maintenanceBaseline=!previousMaintenance?.inventoryFingerprint;
  const currentTransientReasons=(libraryPlan.maintenance.refreshReasons||[]).filter(reason=>transientMaintenanceReasons.has(reason));
  const currentPersistentReasons=(libraryPlan.maintenance.refreshReasons||[]).filter(reason=>!transientMaintenanceReasons.has(reason)&&reason!=='MAINTENANCE_BASELINE_INITIALIZED');
  const lastChangeReasons=maintenanceChanged
    ?currentTransientReasons
    :(Array.isArray(previousMaintenance?.lastChangeReasons)?previousMaintenance.lastChangeReasons:(maintenanceBaseline?['MAINTENANCE_BASELINE_INITIALIZED']:[]));
  const lastNewTypeRoleTokens=maintenanceChanged
    ?[...(libraryPlan.maintenance.newTypeRoleTokens||[])]
    :[...(previousMaintenance?.lastNewTypeRoleTokens||[])];
  const lastRemovedTypeRoleTokens=maintenanceChanged
    ?[...(libraryPlan.maintenance.removedTypeRoleTokens||[])]
    :[...(previousMaintenance?.lastRemovedTypeRoleTokens||[])];
  const {nextQualityActions,...maintenanceSnapshot}=libraryPlan.maintenance;
  const maintenanceState={
    ...maintenanceSnapshot,
    qualityActionCount:nextQualityActions.length,
    newTypeRoleTokens:[],
    removedTypeRoleTokens:[],
    refreshRequired:currentPersistentReasons.length>0,
    refreshReasons:currentPersistentReasons,
    lastChangeReasons,
    lastNewTypeRoleTokens,
    lastRemovedTypeRoleTokens,
    lastChangeFingerprint:maintenanceChanged||maintenanceBaseline
      ?libraryPlan.maintenance.inventoryFingerprint
      :clean(previousMaintenance?.lastChangeFingerprint)||libraryPlan.maintenance.inventoryFingerprint,
    catalogFingerprint:fingerprint,
    // Last observed catalog drift belongs to the stable maintenance snapshot.
    // Clearing it on the next identical dry run falsely increments the registry version.
    catalogChanged:(Boolean(previousMaintenance?.catalogFingerprint)&&previousMaintenance.catalogFingerprint!==fingerprint)
      ||previousMaintenance?.catalogChanged===true,
    synchronizedRegistryVersion:Number(original?.version||0)
  };
  const depth=libraryPlan.systemDepthAudit||auditCommonLibrarySystemDepth({assets:next.assets});
  const volumeByDomain=new Map(libraryPlan.domains.map(row=>[row.domain,row]));
  const environmentCatalog=catalogs.find(row=>row.catalog.packId==='roblox-common-environment-v1')?.catalog||{};

  if(next.internalAssetCompositionContract){
    const prior=next.internalAssetCompositionContract;
    next.internalAssetCompositionContract={
      ...prior,
      uiComponentCount:synchronizedCount('roblox-common-ui-v1',prior.uiComponentCount),
      uiRegistryAtomCount:synchronizedCount('roblox-common-ui-v1',prior.uiRegistryAtomCount),
      motionAtomCount:synchronizedCount('roblox-common-motion-v1',prior.motionAtomCount),
      worldPropCount:synchronizedCount('roblox-common-world-props-v1',prior.worldPropCount),
      itemCount:synchronizedCount('roblox-common-items-v1',prior.itemCount),
      toolCount:synchronizedCount('roblox-common-tools-v1',prior.toolCount),
      creaturePartCount:synchronizedCount('roblox-common-creature-parts-v1',prior.creaturePartCount),
      vfxAtomCount:synchronizedCount('roblox-common-vfx-v1',prior.vfxAtomCount),
      materialAtomCount:synchronizedCount('roblox-common-materials-v1',prior.materialAtomCount),
      environmentTerrainCompositionCount:Array.isArray(environmentCatalog.terrainCompositions)?environmentCatalog.terrainCompositions.length:Number(prior.environmentTerrainCompositionCount||0),
      environmentBackgroundDepthLayers:Array.isArray(environmentCatalog.backgroundCompositionContract?.layers)?environmentCatalog.backgroundCompositionContract.layers.length:Number(prior.environmentBackgroundDepthLayers||0),
      environmentStateCount:Array.isArray(environmentCatalog.environmentStateContract?.states)?environmentCatalog.environmentStateContract.states.length:Number(prior.environmentStateCount||0)
    };
  }

  next.companyCommonSeedAssetIdeation={
    ...(next.companyCommonSeedAssetIdeation||{}),
    version:Math.max(1,Number(next.companyCommonSeedAssetIdeation?.version)||1),
    status:'ACTIVE_MACHINE_READABLE_INTERNAL_ASSET_IDEATION',
    scope:'ALL_COMPANY_COMMON_SEEDS',
    sourcePattern:'artbook-submissions/seed-*/current.json',
    currentSeedCount:seedPlan.seedCount,
    currentSeedIds:seedPlan.seeds.map(row=>row.gameId),
    planBuilder:'assets/vibe-studio-asset-universe.js#createCompanySeedAssetIdeationPlan'
  };

  const priorRows=new Map((next.commonLibrarySystemDepthAudit?.rows||[]).map(row=>[row.domain,row]));
  next.commonLibrarySystemDepthAudit={
    ...(next.commonLibrarySystemDepthAudit||{}),
    status:'EXPANDED',
    scoreIsUsageGate:false,
    existingAssetsRemainUsable:true,
    rows:depth.rows.map(row=>{
      const prior=priorRows.get(row.domain)||{};
      const volume=volumeByDomain.get(row.domain)||{};
      return{
        ...prior,
        domain:row.domain,
        currentCount:Number(volume.currentCount||row.candidateCount||0),
        requiredComponentCount:row.requiredCount,
        priorityGaps:row.domain==='AUDIO'?[...(volume.missingDepthRoles||[])]:[...row.missing],
        state:(row.domain==='AUDIO'?(volume.missingDepthRoles||[]):row.missing).length?'GAP_FILL_REQUIRED':'BASE_COVERAGE_COMPLETE'
      };
    })
  };

  next.internalAssetLibraryAutomation={
    ...(next.internalAssetLibraryAutomation||{}),
    version:INTERNAL_ASSET_LIBRARY_AUTOMATION_CONTRACT.version,
    contract:'assets/vibe-studio-asset-universe.js#INTERNAL_ASSET_LIBRARY_AUTOMATION_CONTRACT',
    catalogDiscovery:INTERNAL_ASSET_LIBRARY_AUTOMATION_CONTRACT.catalogDiscovery,
    countPolicy:libraryPlan.countPolicy,
    hardMaximum:null,
    overSoftLimitAction:libraryPlan.overSoftLimitAction,
    overSoftLimitBlocksUse:false,
    focusPhase:libraryPlan.focusPhase,
    qualityTarget:libraryPlan.qualityTarget,
    volumeReady:libraryPlan.volumeReady,
    volumeBlockingDomains:libraryPlan.volumeBlockingDomains,
    uiBlockingSubsystems:libraryPlan.uiBlockingSubsystems,
    nextVolumeActions:libraryPlan.nextVolumeActions,
    nextQualityActions:libraryPlan.nextQualityActions,
    persistentWorklistField:libraryPlan.persistentWorklistField,
    volumeActionConsumption:libraryPlan.volumeActionConsumption,
    reuseResolutionOrder:libraryPlan.reuseResolutionOrder,
    freeOriginalVolumePolicy:libraryPlan.freeOriginalVolumePolicy,
    referenceImageIdeaOverlay:INTERNAL_ASSET_LIBRARY_AUTOMATION_CONTRACT.referenceImageIdeaOverlay,
    perDomainIdeaBudgetPerCycle:libraryPlan.perDomainIdeaBudgetPerCycle,
    domainVolumeActionLimitPerDomain:libraryPlan.domainVolumeActionLimitPerDomain,
    uiSubsystemVolumeActionLimitPerSubsystem:libraryPlan.uiSubsystemVolumeActionLimitPerSubsystem,
    maxVolumeWorklistActions:libraryPlan.maxVolumeWorklistActions,
    taskReferenceOverlayWorklistLimit:libraryPlan.taskReferenceOverlayWorklistLimit,
    supplyDecisionSummaryActionLimit:libraryPlan.supplyDecisionSummaryActionLimit,
    maintenanceListLimits:libraryPlan.maintenanceListLimits,
    eligibleFreeSourceCount:libraryPlan.eligibleFreeSourceCount,
    freeSourceCandidatePools:libraryPlan.freeSourceCandidatePools,
    freeSourceCandidateLimitPerAction:libraryPlan.freeSourceCandidateLimitPerAction,
    freeSourceCandidatePreviewLimitPerAction:libraryPlan.freeSourceCandidatePreviewLimitPerAction,
    freeSourceCatalogSufficiencyCount:libraryPlan.freeSourceCatalogSufficiencyCount,
    freeSourceCatalogReady:libraryPlan.freeSourceCatalogReady,
    freeSourceCatalogExpansionMode:libraryPlan.freeSourceCatalogExpansionMode,
    primaryAttention:libraryPlan.primaryAttention,
    styleExpressionRequiredForAllDomains:libraryPlan.styleExpressionRequiredForAllDomains===true,
    styleExpressionContractRef:INTERNAL_ASSET_LIBRARY_AUTOMATION_CONTRACT.styleExpressionContractRef,
    styleExpressionDomainBindingRef:INTERNAL_ASSET_LIBRARY_AUTOMATION_CONTRACT.styleExpressionDomainBindingRef,
    styleExpressionAxes:libraryPlan.styleExpressionAxes,
    styleExpressionDomainBindings:libraryPlan.styleExpressionDomainBindings,
    ideaDeduplication:libraryPlan.ideaDeduplication,
    qualityUpPolicy:libraryPlan.qualityUpPolicy,
    autonomousOperatingContract:libraryPlan.autonomousOperatingContract,
    autonomousMaintenanceContract:libraryPlan.autonomousMaintenanceContract,
    maintenance:maintenanceState,
    studioVariationAxes:libraryPlan.studioVariationAxes,
    autonomousNextAction:libraryPlan.autonomousNextAction,
    autonomousContinuationRequired:true,
    ownerPresenceRequired:false,
    humanPresenceRequired:false,
    chatgptPresenceRequired:false,
    referenceBreadthProfiles:Object.keys(INTERNAL_ASSET_REFERENCE_BREADTH_PROFILES),
    progressionComplexityProfiles:Object.keys(INTERNAL_PROGRESSION_COMPLEXITY_PROFILES),
    audioStudioBreadth:libraryPlan.audioStudioBreadth,
    audioRoleContractCount:libraryPlan.audioRoleContractCount,
    actualVerifiedAudioAssetCount:libraryPlan.actualVerifiedAudioAssetCount,
    audioRoleVolumeSeparateFromVerifiedFileCount:true,
    volumeBeforeQuality:false,
    qualityUpStartsOnlyAfterRecommendedVolume:false,
    productionRuntimeVerificationSeparateFromInternalQuality:true,
    autoRegistrySync:true,
    autoDelete:false,
    productionPromotionAutomatic:false,
    runtimeVerificationRequired:true,
    domainPlan:libraryPlan.domains.map(row=>({
      domain:row.domain,currentCount:row.currentCount,minimum:row.minimum,targetMin:row.targetMin,targetMax:row.targetMax,
      baseTargetMin:row.baseTargetMin,referenceTargetMin:row.referenceTargetMin,referenceProfileIds:row.referenceProfileIds,
      measurement:row.measurement,actualVerifiedAudioAssetCount:row.actualVerifiedAudioAssetCount,roleContractCount:row.roleContractCount,
      softReviewAt:row.softReviewAt,hardMaximum:null,state:row.state,overSoftLimitBlocksUse:false
    })),
    uiSubsystemPlan:libraryPlan.uiSubsystems.map(row=>({
      subsystem:row.subsystem,currentCount:row.currentCount,targetMin:row.targetMin,targetMax:row.targetMax,
      softReviewAt:row.softReviewAt,hardMaximum:null,state:row.state,overSoftLimitBlocksUse:false
    })),
    staleRowsAreReviewOnly:true,
    workflowCreated:false,
    schedulerCreated:false,
    queueCreated:false,
    pipelineCreated:false,
    wrapperCreated:false,
    shadowSystemCreated:false
  };

  next.characterNpcCustomization={
    ...(next.characterNpcCustomization||{}),
    version:VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT.version,
    status:VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT.status,
    contract:'assets/vibe-character-identity-director.js#VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT',
    target:VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT.target,
    referenceUse:VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT.referenceUse,
    protectedExpressionCopyForbidden:true,
    exactThirdPartyFaceHairTattooOutfitUiCopyForbidden:true,
    sharedAssetPoolForPlayerAndNpc:true,
    npcUsesSameMorphPartMaterialAndMotionGrammar:true,
    generatedCombinationSpaceIsNotAuthoredAssetCount:true,
    targetMinimums:{...VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT.targetMinimums},
    bodyAxes:[...VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT.bodyAxes],
    faceAxes:[...VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT.faceAxes],
    surfaceAxes:[...VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT.surfaceAxes],
    eyeHairAxes:[...VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT.eyeHairAxes],
    speciesAxes:[...VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT.speciesAxes],
    outfitAxes:[...VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT.outfitAxes],
    npcContextAxes:[...VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT.npcContextAxes],
    presentationAxes:[...VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT.presentationAxes],
    npcPopulationRules:{...VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT.npcPopulationRules},
    production:{...VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT.production},
    referenceImageIdeaIntegration:{
      enabled:true,
      sourceBoundObservationRequired:true,
      taskLocalWorklistOnly:true,
      persistentRawImageLearningForbidden:true,
      visibleFeaturesMaySeedCustomizationIdeas:true,
      unseenGeometryAndMotionRemainCreativeProposals:true,
      directReferenceCopyForbidden:true
    },
    productionVerified:false,
    runtimeVerificationRequired:true,
    gameplayAuthority:false,
    balanceAuthority:false,
    saveAuthority:false,
    networkAuthority:false
  };

  next.npcRoleProduction={
    ...JSON.parse(JSON.stringify(VIBE_NPC_ROLE_PRODUCTION_CONTRACT)),
    contract:'assets/vibe-character-identity-director.js#VIBE_NPC_ROLE_PRODUCTION_CONTRACT',
    productionVerified:false,
    runtimeVerificationRequired:true
  };


  const mutableSections=[
    'assets',
    'characterNpcCustomization',
    'commonLibrarySystemDepthAudit',
    'companyCommonSeedAssetIdeation',
    'internalAssetCompositionContract',
    'internalAssetLibraryAutomation',
    'internalAssetStandard',
    'npcRoleProduction'
  ];
  const consumerFields=['sourceBoundConsumerGameIds','sourceConsumerBindings','sourceConsumerState'];
  const previousAssets=new Map((original.assets||[]).map(asset=>[clean(asset.id),asset]));
  // [변경 영향] 바인딩·근거가 실제로 달라졌을 때만 assets 버전을 갱신한다.
  // 불변 조회나 선택적 게임 스캔은 파일 쓰기·버전 증가를 일으키지 않는다.
  const consumerBindingsChanged=next.assets.some(asset=>{
    const previous=previousAssets.get(clean(asset.id))||{};
    return consumerFields.some(field=>JSON.stringify(previous[field]??null)!==JSON.stringify(asset[field]??null));
  });
  const catalogAssetsChanged=beforePracticeRemoval!==next.assets.length||organizationAssetsChanged||syncRows.some(row=>row.changed===true)
    ||consumerBindingsChanged;
  const changedSections=mutableSections.filter(key=>
    key==='assets'
      ?catalogAssetsChanged
      :JSON.stringify(original[key])!==JSON.stringify(next[key])
  );
  // 이 함수가 쓰지 않는 대형 top-level은 original과 같은 참조이므로 재직렬화하지 않는다.
  const changed=changedSections.length>0;
  if(changed){
    next.version=Math.max(0,Number(original.version)||0)+1;
    if(next.internalAssetLibraryAutomation){
      next.internalAssetLibraryAutomation.lastCatalogSynchronizedVersion=next.version;
      if(next.internalAssetLibraryAutomation.maintenance){
        next.internalAssetLibraryAutomation.maintenance.synchronizedRegistryVersion=next.version;
      }
    }
  }
  let persisted=false,persistError=null;
  if(persist&&changed){
    const lockPath=registryPath+'.lock';
    let lockFd=null,tempPath=null;
    try{
      // [원자적 발행] 배타 잠금 → 최신 원장 비교 → 같은 디렉터리 임시 파일 → fsync → rename.
      // 생성 파일 및 동기화된 원장 모두 검증되기 전에는 최종 원장을 노출하지 않는다.
      lockFd=fs.openSync(lockPath,'wx',0o600);
      const currentHash=fs.existsSync(registryPath)
        ?crypto.createHash('sha256').update(fs.readFileSync(registryPath)).digest('hex'):null;
      if(currentHash!==registrySnapshotHash)throw new Error('COMPANY_ASSET_LIBRARY_CONCURRENT_UPDATE');
      tempPath=registryPath+'.tmp-'+process.pid+'-'+crypto.randomBytes(8).toString('hex');
      const tempFd=fs.openSync(tempPath,'wx',0o600);
      try{
        fs.writeFileSync(tempFd,JSON.stringify(next,null,2)+'\n','utf8');
        fs.fsyncSync(tempFd);
      }finally{fs.closeSync(tempFd);}
      fs.renameSync(tempPath,registryPath);
      tempPath=null;
      persisted=true;
    }catch(error){
      persistError=clean(error?.message||error);
    }finally{
      if(tempPath){try{fs.rmSync(tempPath,{force:true});}catch{}}
      if(lockFd!==null){
        try{fs.closeSync(lockFd);}finally{fs.rmSync(lockPath,{force:true});}
      }
    }
  }
  return freeze({
    registry:next,
    changed,
    changedSections:freezeList(changedSections),
    persisted,
    persistError,
    catalogFingerprint:fingerprint,
    maintenance:next.internalAssetLibraryAutomation?.maintenance||null,
    discoveredCatalogCount:catalogs.length,
    synchronizedPackIds:freezeList(syncRows.map(row=>row.packId)),
    sourceConsumerSync,
    sourceConsumerBindings:consumerSync.bindings,
    sourceConsumerRelations:consumerSync.relations,
    sourceConsumerRegistry:consumerSync.registry,
    derivedSync:freeze({...derivedSync}),
    seedCount:seedPlan.seedCount,
    automationPlan:libraryPlan,
    executionAutomationPlan
  });
}

const inferUniverseFamily=row=>{
  const explicit=clean(row?.family||row?.category).toUpperCase();
  if(explicit)return explicit;
  const hay=[...(row?.types||[]),...(row?.tags||[]),row?.type,row?.id,row?.path].map(clean).join(' ').toUpperCase();
  if(/CHARACTER|PLAYER|HERO/.test(hay))return'CHARACTER';
  if(/CREATURE|MONSTER|ENEMY|BEAST|INSECT/.test(hay))return'CREATURE';
  if(/BUILDING|HOUSE|TEMPLE|CASTLE|DUNGEON|INTERIOR/.test(hay))return'BUILDING';
  if(/ENVIRONMENT|BACKGROUND|TERRAIN|FOREST|BIOME|TREE|ROCK/.test(hay))return'ENVIRONMENT';
  if(/WEAPON|SWORD|AXE|HAMMER|BOW|GUN|SPEAR/.test(hay))return'WEAPON';
  if(/SKILL|SPELL|ABILITY/.test(hay))return'SKILL';
  if(/MATERIAL|TEXTURE|SURFACE/.test(hay))return'MATERIAL';
  if(/AUDIO|SFX|BGM|SOUND/.test(hay))return'AUDIO';
  if(/VFX|EFFECT|PARTICLE/.test(hay))return'VFX';
  if(/UI|HUD|ICON|BUTTON/.test(hay))return'UI';
  if(/MOTION|ANIMATION/.test(hay))return'MOTION';
  if(/PROP|FURNITURE|CONTAINER|DECOR/.test(hay))return'PROP';
  return'';
};

function inferRequestedConcept(task={},request=''){
  const explicit=Array.isArray(task?.concept?.styles)?task.concept.styles:Array.isArray(task?.conceptStyles)?task.conceptStyles:clean(task.styleFamily||task.style)?[clean(task.styleFamily||task.style)]:[];
  const rows=explicit.map((row,index)=>typeof row==='string'?{family:clean(row),weight:1}:{family:clean(row?.family||row?.styleFamily||row?.id),weight:Number(row?.weight??row?.ratio??1)||1}).filter(row=>row.family);
  if(rows.length)return{
    styles:rows,
    artTone:task?.concept?.artTone||task?.artTone||[],
    worldEra:task?.concept?.worldEra||task?.worldEra||[],
    combatFeel:task?.concept?.combatFeel||task?.combatFeel||[],
    presentation:task?.concept?.presentation||task?.presentationStyle||[],
    customTags:task?.concept?.customTags||[]
  };
  const text=clean(request).toUpperCase(),found=[];
  const rules=[
    ['SEMI_CARTOON',/SEMI.?CARTOON|세미.?카툰/],['CARTOON',/CARTOON|카툰|만화풍?/],['ANIME_OR_CEL_SHADED',/ANIME|CEL.?SHADE|애니풍?|셀.?셰이/],
    ['STYLIZED_REALISM',/STYLIZED.?REAL|스타일라이즈드.?실사|세미.?실사/],['STYLIZED_FANTASY',/STYLIZED.?FANTASY|스타일라이즈드.?판타지/],
    ['DARK_FANTASY',/DARK.?FANTASY|다크.?판타지|\bDARK\b|다크풍?/],['HIGH_FANTASY',/HIGH.?FANTASY|하이.?판타지/],['LOW_FANTASY',/LOW.?FANTASY|로우.?판타지/],
    ['WUXIA',/WUXIA|무협/],['XIANXIA',/XIANXIA|선협/],['EAST_ASIAN_FANTASY',/EAST.?ASIAN.?FANTASY|동양.?판타지|오리엔탈.?판타지/],
    ['MYTHIC_NORDIC',/MYTHIC.?NORDIC|NORDIC|NORSE|노르드|북유럽.?신화/],['MYTHIC',/MYTHIC|신화풍?|신화적/],['FAIRYTALE',/FAIRY.?TALE|동화풍?|동화적/],
    ['DREAMCORE',/DREAMCORE|드림코어/],['DREAMLIKE',/DREAMLIKE|몽환풍?|몽환적/],['GOTHIC',/GOTHIC|고딕/],
    ['COSMIC_HORROR',/COSMIC.?HORROR|코스믹.?호러|우주적.?공포/],['HORROR',/HORROR|공포|호러/],['CUTE_CASUAL',/CUTE|CASUAL|귀여|캐주얼/],['CHIBI',/CHIBI|치비|SD.?캐릭터/],
    ['LOW_POLY',/LOW.?POLY|로우.?폴리/],['REALISTIC',/REALISTIC|실사풍?|리얼리스틱/],['MILITARY_SCI_FI',/MILITARY.?SCI.?FI|밀리터리.?SF|군사.?SF/],['SCI_FI',/SCI.?FI|\bSF\b|공상과학/],
    ['CYBERPUNK',/CYBERPUNK|사이버펑크/],['SOLARPUNK',/SOLARPUNK|솔라펑크/],['BIOPUNK',/BIOPUNK|바이오펑크/],['STEAMPUNK',/STEAMPUNK|스팀펑크/],['DIESELPUNK',/DIESELPUNK|디젤펑크/],
    ['RETRO_FUTURISM',/RETRO.?FUTUR|레트로.?퓨처|복고.?미래/],['POST_APOCALYPSE',/POST.?APOC|아포칼립스|포스트.?아포칼립스|폐허.?세계/],['PRIMITIVE',/PRIMITIVE|원시/],
    ['ANCIENT_CIVILIZATION',/ANCIENT.?CIVIL|고대.?문명/],['HISTORICAL_EAST_ASIAN',/HISTORICAL.?EAST.?ASIAN|동아시아.?역사|동양.?사극|사극/],
    ['MODERN_URBAN',/MODERN.?URBAN|현대.?도시/],['INDUSTRIAL',/INDUSTRIAL|산업풍?|공업풍?/],['OCEANIC',/OCEANIC|OCEAN|해양/],['SKY_WORLD',/SKY.?WORLD|천공.?세계|공중.?도시/],
    ['DESERT_CIVILIZATION',/DESERT.?CIVIL|사막.?문명/],['DESERT_FANTASY',/DESERT.?FANTASY|사막.?판타지/],['SNOW_KINGDOM',/SNOW.?KINGDOM|설원.?왕국/],['JUNGLE_RUINS',/JUNGLE.?RUIN|밀림.?유적/],
    ['UNDERWATER_FANTASY',/UNDERWATER.?FANTASY|수중.?판타지|해저.?판타지/],['UNDERGROUND',/UNDERGROUND|지하.?세계/],['UNDEAD',/UNDEAD|언데드/],['MECHANICAL_CIVILIZATION',/MECHANICAL.?CIVIL|기계.?문명/],
    ['INK_WASH',/INK.?WASH|SUMI|수묵|먹화|먹선/],['WATERCOLOR',/WATERCOLOR|수채화?|수채풍?/],['TOON_NOIR',/TOON.?NOIR|카툰.?누아르/],['NOIR',/NOIR|누아르/],
    ['COZY',/COZY|코지|아늑/],['PAPER_CRAFT',/PAPER.?CRAFT|PAPER.?CUT|페이퍼.?크래프트|종이.?공예|종이.?컷/],['VOXEL',/VOXEL|복셀/],
    ['SPACE_OPERA',/SPACE.?OPERA|스페이스.?오페라/]
  ];
  for(const [family,re] of rules)if(re.test(text)&&!found.some(row=>row.family===family))found.push({family,weight:1});
  if(!found.length)found.push({family:clean(task.styleFamily||task.style)||'STYLIZED_FANTASY',weight:1});
  const artTone=[
    /CUTE|귀여/.test(text)?'CUTE':'',/BRIGHT|밝|경쾌/.test(text)?'BRIGHT':'',/MYSTER|신비/.test(text)?'MYSTERIOUS':'',
    /DARK|다크|음산/.test(text)?'DARK':'',/GRIT|거칠|황량/.test(text)?'GRITTY':'',/ELEGANT|우아/.test(text)?'ELEGANT':'',
    /EPIC|웅장|영웅/.test(text)?'EPIC':'',/SURREAL|몽환|초현실/.test(text)?'SURREAL':'',/HORROR|공포|호러/.test(text)?'HORROR':'',
    /COMED|코믹|유쾌/.test(text)?'COMEDIC':''
  ].filter(Boolean);
  const worldEra=[
    /PRIMITIVE|원시/.test(text)?'PRIMITIVE':'',/ANCIENT|고대/.test(text)?'ANCIENT':'',/MEDIEVAL|중세/.test(text)?'MEDIEVAL':'',
    /WUXIA|무협|선협/.test(text)?'WUXIA':'',/INDUSTRIAL|산업|스팀펑크|디젤펑크/.test(text)?'INDUSTRIAL':'',
    /MODERN|현대/.test(text)?'MODERN':'',/NEAR.?FUTURE|근미래/.test(text)?'NEAR_FUTURE':'',
    /FUTURE|미래|SCI.?FI|\bSF\b|스페이스.?오페라/.test(text)?'FUTURE':'',/POST.?APOC|아포칼립스/.test(text)?'POST_APOCALYPSE':'',
    /FANTASY|판타지|신화|동화/.test(text)?'TIMELESS_FANTASY':''
  ].filter(Boolean);
  const combatFeel=[
    /FAST.?COMBO|연타|콤보/.test(text)?'FAST_COMBO':'',/WEIGHT|묵직/.test(text)?'WEIGHTY':'',/DODGE|회피/.test(text)?'DODGE':'',
    /PARRY|패링/.test(text)?'PARRY':'',/WUXIA|무협|경공|검기/.test(text)?'WUXIA_FLOW':'',/PROJECTILE|원거리|투사체/.test(text)?'PROJECTILE':'',
    /SKILL.?BURST|스킬.?폭발/.test(text)?'SKILL_BURST':'',/SURVIVAL|생존/.test(text)?'SURVIVAL':'',/CROWD.?CONTROL|군중.?제어/.test(text)?'CROWD_CONTROL':'',
    /BOSS.?DUEL|보스.?전|결투/.test(text)?'BOSS_DUEL':''
  ].filter(Boolean);
  const presentation=[
    /MINIMAL|미니멀/.test(text)?'MINIMAL':'',/ARCADE|아케이드|읽기.?쉬/.test(text)?'READABLE_ARCADE':'',
    /CINEMATIC|시네마틱|영화/.test(text)?'CINEMATIC':'',/ATMOSPHERIC|분위기|몰입/.test(text)?'ATMOSPHERIC':'',
    /HAND.?PAINT|수채|수묵|손그림/.test(text)?'HAND_PAINTED':'',/CEL.?SHADE|셀.?셰이|애니풍?/.test(text)?'CEL_SHADED':'',
    /MATERIAL.?RICH|재질.?풍부|고재질/.test(text)?'MATERIAL_RICH':''
  ].filter(Boolean);
  return{styles:found,artTone:[...new Set(artTone)],worldEra:[...new Set(worldEra)],combatFeel:[...new Set(combatFeel)],presentation:[...new Set(presentation)],customTags:[]};
}

const WEB_DIRECT_AUTHORING=freeze([
  'svg-final-art',
  'css-presentation',
  'canvas-art-and-effects',
  'procedural-javascript-visuals',
  'web-audio-sfx',
  'motion-engine-animation'
]);

const BINARY_AUTHORING_KINDS=freeze([
  'raster-image-or-sprite-sheet',
  'audio-file-or-bgm',
  '3d-model-or-rig',
  'engine-native-binary-asset'
]);

const UNITY_DIRECT_AUTHORING=freeze([
  'csharp-procedural-mesh-and-low-poly-model',
  'csharp-runtime-material-and-lighting',
  'csharp-particle-vfx-and-trails',
  'csharp-runtime-animation-and-secondary-motion',
  'ugui-runtime-presentation'
]);

const ROBLOX_DIRECT_AUTHORING=freeze([
  'luau-composed-low-poly-model',
  'luau-material-color-and-lighting',
  'luau-particle-beam-trail-vfx',
  'luau-runtime-animation-and-secondary-motion',
  'luau-ui-presentation'
]);

const NATIVE_DCC_AUTHORING=freeze([
  'blender-python-original-mesh-rig-and-glb',
  'blender-uv-material-texture-and-detail-pass',
  'blender-review-render-and-evidence'
]);

const ASSET_MODEL_ROUTING=freeze({
  version:2,
  baselineModel:'qwen3:1.7b',
  heroModel:'qwen3:4b-instruct',
  route:'LOCAL_OLLAMA_ONLY',
  heroModelUse:'HERO_ASSET_SOURCE_IMPLEMENTATION_ONLY',
  fallbackToBaseline:true,
  maxAttemptsUnchanged:true,
  generationBudgetUnchanged:true,
  paidApiAllowed:false,
  cacheFamily:'vibe2-ollama-v6'
});
const HERO_SIGNAL_RULES=freeze([
  freeze({id:'PLAYER_OR_HERO',re:/(?:\bhero\b|player[ _-]character|primary[ _-]character|주인공|플레이어[ _-]?캐릭터)/i,profiles:freeze(['HERO_CHARACTER'])}),
  freeze({id:'PRIMARY_BOSS_OR_ENEMY',re:/(?:primary[ _-](?:boss|enemy)|main[ _-]boss|\bboss\b|주[요 ]*보스|보스|대표[ _-]?적)/i,profiles:freeze(['HERO_BOSS','FOREGROUND_CREATURE'])}),
  freeze({id:'SIGNATURE_WEAPON_OR_TOOL',re:/(?:signature[ _-](?:weapon|tool)|시그니처[ _-]?(?:무기|도구)|대표[ _-]?무기)/i,profiles:freeze(['INTERACTIVE_EQUIPMENT'])}),
  freeze({id:'KEY_LANDMARK_OR_STARTING_HUB',re:/(?:key[ _-]landmark|starting[ _-](?:hub|region)|핵심[ _-]?랜드마크|시작[ _-]?(?:허브|지역|마을))/i,profiles:freeze(['REGION_WORLD'])})
]);
function buildAssetModelRouting({task={},request='',decisions=[],highEndActive=false}={}){
  const explicitHero=clean(task?.assetModelTier||task?.assetPriority||task?.qualityTier).toUpperCase()==='HERO';
  const matchedRules=HERO_SIGNAL_RULES.filter(rule=>rule.re.test(clean(request))&&decisions.some(row=>rule.profiles.includes(clean(row?.qualityDNA?.profile).toUpperCase())));
  const heroRequested=Boolean(highEndActive&&(explicitHero||matchedRules.length));
  const selectedModel=heroRequested?ASSET_MODEL_ROUTING.heroModel:ASSET_MODEL_ROUTING.baselineModel;
  const cacheKey=clean(selectedModel).toLowerCase().replace(/[^a-z0-9._-]+/g,'-').replace(/^-+|-+$/g,'')||'local-model';
  return freeze({
    ...ASSET_MODEL_ROUTING,
    heroRequested,
    selectedModel,
    cacheKey,
    tier:heroRequested?'HERO_STUDIO':'BASELINE',
    reasons:freezeList(explicitHero?['EXPLICIT_HERO_TIER']:matchedRules.map(row=>row.id)),
    sourceBudgetPolicy:'CENTRAL_BOUNDED_FOCUSED_EXACT_ANCHOR_UNCHANGED'
  });
}
function nativeDccFamilyForTypes(types=[]){
  const actorFamilies=unique((types||[]).map(crossPlatform3dActorFamilyForType).filter(Boolean));
  if(actorFamilies.length===1)return actorFamilies[0];
  const joined=(types||[]).map(value=>clean(value).toLowerCase()).join(' ');
  if(/character|player|npc|companion|ally|civilian|vendor|quest[ _-]?giver|trainer/.test(joined))return'CHARACTER';
  if(/boss|enemy|elite|creature|monster|pet|mount|summon/.test(joined))return'CREATURE';
  if(/background|environment/.test(joined))return'ENVIRONMENT';
  if(/item|weapon|equipment/.test(joined))return'WEAPON';
  if(/animation|motion/.test(joined))return'MOTION';
  if(/effect|vfx|particle/.test(joined))return'VFX';
  if(/ui|hud|icon/.test(joined))return'UI';
  if(/audio|sound|music|bgm|sfx/.test(joined))return'AUDIO';
  if(/prop|furniture/.test(joined))return'PROP';
  return null;
}
// 기존 Blender 제작 책임에서 사용하는 로컬 오픈소스 원본과 제작 범위.
export const VIBE_NATIVE_OPEN_SOURCE_MODULES=freeze({
  'mesh-ai':freeze({source:'https://github.com/microsoft/TRELLIS.2',baselineSource:'https://github.com/VAST-AI-Research/TripoSR',license:'MIT',
    algorithmReferences:freezeList(['https://docs.meshy.ai/en/api/image-to-3d','https://arxiv.org/abs/2512.14692']),
    engine:'PINNED_OFFLINE_TRELLIS2_4B_OR_TRIPOSR_WITH_BLENDER',requiresLocalModel:true,
    // [권리 검증] 모형의 MIT 허가는 Nvidia 렌더링 의존성의 상업 허가를 대신하지 않는다.
    permittedCommercialEngine:'VAST-AI-Research/TripoSR',
    trellis2CommercialRights:'BLOCKED_NVIDIA_NVDIFFRAST_NVDIFFREC',
    trellis2DependencyLicenseSources:freezeList([
      'https://github.com/NVlabs/nvdiffrast/blob/main/LICENSE.txt',
      'https://github.com/NVlabs/nvdiffrec/blob/main/LICENSE.txt'
    ]),
    types:freezeList(['background','environment','item','weapon','prop'])}),
  human:freeze({source:'https://github.com/makehumancommunity/mpfb2',
    license:'GPL-3.0-or-later',outputLicense:'CC0',engine:'MPFB2_HUMAN_RIG_WITH_BLENDER',
    requiresLocalAddon:true,types:freezeList(CROSS_PLATFORM_3D_CHARACTER_TYPES)}),
  clothing:freeze({source:'https://github.com/blender/blender',
    license:'GPL-2.0-or-later',engine:'BLENDER_CLOTHING_GEOMETRY',
    types:freezeList(['item','prop'])}),
  object:freeze({source:'https://github.com/blender/blender',
    license:'GPL-2.0-or-later',engine:'BLENDER_NATIVE_3D_GAME_OBJECT',
    types:freezeList(['background','environment','item','weapon','prop'])}),
  design:freeze({source:'https://github.com/blender/blender',
    compatibleSource:'https://github.com/FreeCAD/FreeCAD',
    license:'GPL-2.0-or-later',engine:'BLENDER_PARAMETRIC_OR_FREECAD_EXPORTED_SURFACE',
    types:freezeList(['background','environment','item','weapon','prop'])}),
  medical:freeze({source:'https://github.com/Slicer/Slicer',
    license:'BSD-style',engine:'SLICER_SANITIZED_SURFACE_IN_BLENDER',
    requiresSanitizedSurface:true,clinicalUse:false,types:freezeList(['item','prop'])}),
  animation:freeze({source:'https://github.com/blender/blender',
    algorithmReferences:freezeList(['https://www.deepmotion.com/animate-3d-api','https://cascadeur.com/help/tools/physics_tools/autophysics']),
    license:'GPL-2.0-or-later',engine:'BLENDER_KEYFRAMES_NLA_AND_GLTF_ANIMATION',
    types:freezeList(['animation','motion','prop','item','weapon','environment','background'])}),
  video:freeze({source:'https://ffmpeg.org',
    license:'LGPL-2.1-or-later-or-GPL-depending-on-build',engine:'BLENDER_FRAME_SEQUENCE_TO_FFMPEG_MP4',
    types:freezeList(['animation','motion','prop','item','weapon','environment','background'])})
});
function normalizeNativeDccAuthoringRecipe(recipe={},asset={},target='',requiredTypes=[]){
  const executor=clean(recipe?.executor||recipe?.engine).toUpperCase();
  const script=clean(recipe?.script||recipe?.recipe||recipe?.path).replaceAll('\\','/').replace(/^\.\//,'');
  const id=clean(recipe?.id)||[clean(asset?.id)||'asset',path.basename(script||'recipe')].join(':');
  const types=unique([...(Array.isArray(recipe?.types)?recipe.types:[]),clean(recipe?.type)].map(value=>clean(value).toLowerCase()).filter(Boolean));
  const targets=unique([...(Array.isArray(recipe?.targetPlatforms)?recipe.targetPlatforms:[]),clean(recipe?.targetPlatform)].map(value=>clean(value).toLowerCase()).filter(Boolean));
  const args=freezeList((Array.isArray(recipe?.args)?recipe.args:[]).map(value=>String(value??'')).filter(value=>value.length<=1000));
  const outputs=freezeList(unique((Array.isArray(recipe?.outputs)?recipe.outputs:[]).map(value=>clean(value).replaceAll('\\','/').replace(/^\.\//,'')).filter(Boolean)));
  const evidenceJson=clean(recipe?.evidenceJson).replaceAll('\\','/').replace(/^\.\//,'')||null;
  const preview=clean(recipe?.preview).replaceAll('\\','/').replace(/^\.\//,'')||null;
  const editableSource=clean(recipe?.editableSource||script).replaceAll('\\','/').replace(/^\.\//,'')||null;
  const module=clean(recipe?.module).toLowerCase()||'auto';
  const cinematicStyle=clean(recipe?.cinematicStyle||'studio').toLowerCase();
  const cinematicQuality=clean(recipe?.cinematicQuality||'preview').toLowerCase();
  const sourceModel=clean(recipe?.sourceModel).replaceAll('\\','/')||null;
  const meshModel=clean(recipe?.meshModel).toLowerCase()||'auto';
  const targetName=clean(target).toLowerCase();
  const typeMatch=!types.length||types.some(type=>requiredTypes.includes(type));
  const targetMatch=!targets.length||targets.includes(targetName)||targets.includes(targetName.toUpperCase().toLowerCase());
  const safePath=value=>Boolean(value&&!path.isAbsolute(value)&&!value.split('/').includes('..'));
  const family=clean(recipe?.family||asset?.family||asset?.category).toUpperCase()||nativeDccFamilyForTypes(types);
  const inferredActorRole=types.find(type=>isCrossPlatform3dActorType(type))||'';
  const role=clean(recipe?.role||asset?.role||asset?.subfamily||inferredActorRole).toUpperCase().replace(/[\s-]+/g,'_')||null;
  const masterGlbRequired=['CHARACTER','CREATURE'].includes(family)||types.some(isCrossPlatform3dActorType);
  const masterGlbOutput=outputs.find(value=>/\.glb$/i.test(value))||null;
  const safe=executor==='BLENDER_PYTHON'&&/\.py$/i.test(script)&&safePath(script)&&outputs.length>0&&outputs.every(safePath)
    &&(!evidenceJson||safePath(evidenceJson))&&(!preview||safePath(preview))&&(!masterGlbRequired||Boolean(masterGlbOutput))
    &&(module==='auto'||Object.hasOwn(VIBE_NATIVE_OPEN_SOURCE_MODULES,module))&&(!sourceModel||safePath(sourceModel))
    &&(!/\.fbx$/i.test(sourceModel||'')||['animation','video'].includes(module))
    &&['auto','triposr','trellis2'].includes(meshModel)
    &&(!['animation','video'].includes(module)
      ||(['studio','dramatic'].includes(cinematicStyle)&&['preview','high'].includes(cinematicQuality)));
  const license=clean(recipe?.license||asset?.license)||null;
  return freeze({
    id,assetId:clean(asset?.id)||clean(recipe?.assetId)||null,family:family||null,role,license,executor,script,
    types:freezeList(types),targetPlatforms:freezeList(targets),args,outputs,evidenceJson,preview,editableSource,
    module,sourceModel,meshModel,
    exportedMotionProvider:clean(recipe?.exportedMotionProvider)||null,externalServiceExecuted:false,
    librarySourceAssetId:clean(recipe?.librarySourceAssetId)||null,
    librarySourceSha256:clean(recipe?.librarySourceSha256)||null,
    automaticLibraryDerivative:recipe?.automaticLibraryDerivative===true,
    meshReconstruction:recipe?.meshReconstruction||null,
    cinematicStyle:['animation','video'].includes(module)?cinematicStyle:null,
    cinematicQuality:['animation','video'].includes(module)?cinematicQuality:null,
    sourceSanitized:recipe?.sourceSanitized===true,
    imageToMesh:recipe?.imageToMesh===true,sourceImage:clean(recipe?.sourceImage)||null,
    sourceLicense:clean(recipe?.sourceLicense)||null,sourceCredit:clean(recipe?.sourceCredit)||null,
    typeMatch,targetMatch,safe,runMode:clean(recipe?.runMode||'VERIFY_ONLY').toUpperCase(),
    masterGlbRequired,masterGlbOutput,masterGlbFormat:masterGlbRequired?'GLB_2_0':null,
    primitivePartAssemblyPrototypeOnly:masterGlbRequired,
    internalAssetLibrary:'VIBE_STUDIO_ASSET_UNIVERSE',internalAssetState:'PREPARED_NATIVE_QA_PENDING',
    materialsMeshesRigAndMotionEnhancementOnly:true,
    runtimeVerificationRequired:true,companyPromotionAllowed:false
  });
}
const GENERIC_NATIVE_DCC_TYPES=freezeList(['background','environment','item','weapon','prop']);
// No-model intent extraction for explicitly requested 3D changes. Never alters
// gameplay or invents unlicensed source parts; no ambiguity means no auto edit.
function inferOfflineMeshReconstruction(task={}){
  const request=clean(task.goal||task.request);
  if(!/(?:원본|기존|3d|3D|메시|모델)/i.test(request)
    ||!/(?:변형|재구성|재가공|재조립|비율|체형|뿔|날개|꼬리|로우폴리|low.?poly|스무딩)/i.test(request))
    return null;
  const morph={},add=[],remove=[];
  for(const [key,token] of [['head','머리'],['torso','몸통'],['arms','팔'],['legs','다리']]){
    const match=request.match(new RegExp(token+'\\s*(\\d+(?:\\.\\d+)?)\\s*배'));
    if(match){
      const number=Number(match[1]);
      if(!Number.isFinite(number)||number<.65||number>1.45)
        throw new Error('RECONSTRUCTION_MORPH_OUT_OF_BOUNDS');
      morph[key]=number;
    }
  }
  if(/근육형|근육질|muscular/i.test(request))morph.muscle=.65;
  if(/괴물형|monster.?form|거대 괴물/i.test(request))morph.monster=.65;
  for(const [kind,terms] of [['HORN','(?:뿔|horn)'],['WING','(?:날개|wing)'],['TAIL','(?:꼬리|tail)']]){
    const addPattern=new RegExp(terms+'.{0,12}(?:추가|붙이|달아|달린|자라|생기|extrud|add)','i');
    const removePattern=new RegExp(terms+'.{0,12}(?:제거|삭제|없애|remove)','i');
    if(addPattern.test(request)&&removePattern.test(request))
      throw new Error('RECONSTRUCTION_PART_INTENT_AMBIGUOUS:'+kind);
    if(removePattern.test(request))remove.push(kind);
    else if(addPattern.test(request))add.push({kind,mode:'EXTRUDE'});
  }
  const detail=/(?:로우폴리|low.?poly)/i.test(request)?'LOW_POLY'
    :/(?:스무딩|표면 매끄럽|smooth)/i.test(request)?'SMOOTH':'KEEP';
  if(!Object.keys(morph).length&&!add.length&&!remove.length&&detail==='KEEP')
    return null;
  return {bodyPlan:'CREATURE',morph,add,remove,detail};
}

function genericNativeDccRecipeForType({target='',task={},type='',librarySource=null,verifiedPartById=new Map()}={}){
  const targetName=clean(target).toLowerCase();
  const typeName=clean(type).toLowerCase();
  if(!['web','roblox','unity'].includes(targetName))return null;
  const taskModule=clean(task.assetAuthoring?.modulesByType?.[typeName]||task.assetAuthoring?.module||task.assetModule).toLowerCase().replaceAll('_','-');
  const aliases={'mesh':'mesh-ai','image-to-3d':'mesh-ai','garment':'clothing','apparel':'clothing',
    'cad':'design','parametric':'design','prop':'object','game-object':'object','slicer':'medical','anatomy':'medical','medical-3d':'medical',
    'body':'human','humanoid':'human','character':'human',
    'animate':'animation','keyframes':'animation','motion-preview':'animation',
    'cascadeur':'animation','deepmotion':'animation','deep-motion':'animation','animate-3d':'animation','saymotion':'animation',
    'render-video':'video','movie':'video','cinematic':'video'};
  const intentText=clean(task.goal||task.request).toLowerCase();
  // [공용 모션 입력] 외부 서비스의 내보내기 파일만 기존 Blender 변환기에 전달한다.
  // 서비스 실행·계정·과금 권한을 생성하지 않으며 원본 리그·클립 검증은 그대로 유지한다.
  const exportedMotionProvider=['cascadeur','deepmotion','deep-motion','animate-3d','saymotion'].includes(taskModule)?taskModule:null;
  if(exportedMotionProvider&&!clean(task.assetAuthoring?.sourceModel||librarySource?.sourceModel))
    throw new Error('EXTERNAL_MOTION_EXPORTED_SOURCE_REQUIRED:'+exportedMotionProvider);
  const selectedExplicit=aliases[taskModule]||taskModule;
  const inferred=!selectedExplicit&&task.assetAuthoring?.automaticModuleSelection!==false
    ?(/영상.?연출|시네마틱|cinematic|video.?render|영상.?렌더/i.test(intentText)?'video'
      :/애니메이션.?제작|모션.?제작|animate.?model/i.test(intentText)?'animation'
      :/의류.?제작|옷.?모델|garment/i.test(intentText)?'clothing'
      :/오브젝트.?제작|3d.?object/i.test(intentText)?'object':null)
    :null;
  const selected=selectedExplicit||inferred||'';
  if(selected&&selected!=='auto'&&!Object.hasOwn(VIBE_NATIVE_OPEN_SOURCE_MODULES,selected))
    throw new Error('VIBE_NATIVE_MODULE_UNKNOWN:'+selected);
  const imageRequested=task.imageToAsset===true||Boolean(clean(task.assetAuthoring?.sourceImage))
    ||clean(task.assetAuthoring?.mode).toUpperCase()==='IMAGE_TO_3D';
  // Image-to-mesh takes precedence over an optional library model fallback.
  // An explicitly supplied model together with an image is still an invalid dual source.
  const explicitSourceModel=clean(task.assetAuthoring?.sourceModel);
  const linkedSourceModel=imageRequested||Boolean(explicitSourceModel)?'':clean(librarySource?.sourceModel);
  const modelRequested=Boolean(explicitSourceModel||linkedSourceModel);
  // 검증된 자동 배우 원본은 정적 오브젝트 모듈 대신 기존 리그 보존 제작 경로를 사용한다.
  const automaticActor=Boolean(linkedSourceModel&&['CHARACTER','CREATURE'].includes(librarySource?.automaticGapFamily));
  const module=automaticActor?'auto':selected&&selected!=='auto'?selected:imageRequested?'mesh-ai'
    :modelRequested?(/\.fbx$/i.test(clean(task.assetAuthoring?.sourceModel))?'animation':'object'):'auto';
  const meshModel=clean(task.assetAuthoring?.meshModel||'auto').toLowerCase();
  const cinematicStyle=clean(task.assetAuthoring?.cinematicStyle||'studio').toLowerCase();
  const cinematicQuality=clean(task.assetAuthoring?.cinematicQuality||'preview').toLowerCase();
  if(!['studio','dramatic'].includes(cinematicStyle))throw new Error('VIBE_CINEMATIC_STYLE_UNSUPPORTED');
  if(!['preview','high'].includes(cinematicQuality))throw new Error('VIBE_CINEMATIC_QUALITY_UNSUPPORTED');
  if(!['auto','triposr','trellis2'].includes(meshModel))throw new Error('IMAGE_TO_MESH_MODEL_UNSUPPORTED:'+meshModel);
  if(meshModel!=='auto'&&!imageRequested)throw new Error('IMAGE_TO_MESH_MODEL_REQUIRES_INPUT_IMAGE');
  // 이 저장소의 제작물은 상업 게임용이다. 권리 미확인 GPU 의존성을 실행 계획에 편입하지 않는다.
  if(imageRequested&&meshModel==='trellis2')
    throw new Error('IMAGE_TO_MESH_TRELLIS2_NVIDIA_COMMERCIAL_RIGHTS_UNVERIFIED');
  if(module==='auto'&&!GENERIC_NATIVE_DCC_TYPES.includes(typeName)&&!automaticActor)return null;
  if(module!=='auto'&&!VIBE_NATIVE_OPEN_SOURCE_MODULES[module].types.includes(typeName))return null;
  if(imageRequested&&module==='human')throw new Error('HUMAN_MPFB_REQUIRES_MODEL_OR_LOCAL_ADDON');
  if(imageRequested&&['animation','video'].includes(module))throw new Error('VIDEO_IMAGE_TO_3D_SEPARATE_AUTHORING_STAGE_REQUIRED');
  if(imageRequested&&module==='medical')throw new Error('MEDICAL_RAW_IMAGE_PROCESSING_FORBIDDEN');
  const gameSlug=(clean(task?.gameId)||'game').toLowerCase().replace(/[^a-z0-9._-]+/g,'-').replace(/^-+|-+$/g,'')||'game';
  const typeBaseSlug=typeName.replace(/[^a-z0-9._-]+/g,'-')||'asset';
  // 선택한 원본과 역할을 기존 출력 경로의 식별자에 묶어 다른 충원 결과를 덮지 않는다.
  const typeSlug=librarySource?.automaticGapRole
    ?typeBaseSlug+(librarySource.automaticGapFamily==='BUILDING'?'-building':'')+'-'+librarySource.automaticGapRole.replace(/_/g,'-')+'-'+librarySource.sourceSha256.slice(0,16)
    :typeBaseSlug;
  const outputRoot=`assets/generated/${targetName}/${gameSlug}/${typeSlug}`;
  const family=librarySource?.automaticGapFamily==='BUILDING'?'BUILDING':nativeDccFamilyForTypes([typeName]);
  const concept=inferRequestedConcept(task,clean(task.goal||task.request));
  const expression=resolveInternalAssetStyleExpressionProfile({
    styleFamily:concept.styles?.[0]?.family,styles:concept.styles,artTone:concept.artTone,
    overrides:task.styleExpressionOverrides||task.styleExpression?.axes||{}
  });
  const imageRow=(Array.isArray(task.referenceImages)?task.referenceImages:[])
    .find(row=>clean(row?.path||row?.imageRef||row?.imagePath));
  const sourceImage=clean(task.assetAuthoring?.sourceImage||task.assetImagePath
    ||imageRow?.path||imageRow?.imageRef||imageRow?.imagePath).replaceAll('\\','/');
  const sourceModel=clean(task.assetAuthoring?.sourceModel||linkedSourceModel).replaceAll('\\','/');
  if(exportedMotionProvider&&!/\.(?:fbx|glb)$/i.test(sourceModel))
    throw new Error('EXTERNAL_MOTION_FBX_OR_GLB_REQUIRED:'+exportedMotionProvider);
  // Image input owns its own rights/attribution. A coincidentally selected library
  // model must never replace the supplied image's license or credit.
  const sourceLicense=clean(task.assetAuthoring?.sourceLicense||(imageRequested
    ?task.assetAuthoring?.imageLicense||imageRow?.license
    :librarySource?.sourceLicense||task.assetAuthoring?.imageLicense||imageRow?.license));
  const sourceCredit=clean(task.assetAuthoring?.sourceCredit||(imageRequested
    ?imageRow?.attribution||imageRow?.credit
    :librarySource?.sourceCredit||imageRow?.attribution||imageRow?.credit));
  const checkSourceLicense=()=>{
    if(!['project-original','cc0','cc0-1.0','cc-by'].includes(sourceLicense.toLowerCase()))
      throw new Error('IMAGE_TO_MESH_LICENSE_REQUIRED');
    if(sourceLicense.toLowerCase()==='cc-by'&&!sourceCredit)
      throw new Error('IMAGE_TO_MESH_ATTRIBUTION_REQUIRED');
  };
  if(imageRequested){
    if(!/^assets\/[a-zA-Z0-9_.\/-]+\.(?:png|jpe?g|webp)$/i.test(sourceImage)
      ||sourceImage.split('/').includes('..'))throw new Error('IMAGE_TO_MESH_LOCAL_REPOSITORY_IMAGE_REQUIRED');
    checkSourceLicense();
  }
  if(modelRequested){
    if(!/^assets\/[a-zA-Z0-9_.\/-]+\.(?:glb|obj|stl|fbx)$/i.test(sourceModel)
      ||sourceModel.split('/').includes('..'))throw new Error('OPEN_SOURCE_LOCAL_SURFACE_REQUIRED');
    if(/\.fbx$/i.test(sourceModel)&&!['animation','video'].includes(module))
      throw new Error('NATIVE_MOCAP_FBX_REQUIRES_ANIMATION_MODULE');
    checkSourceLicense();
  }
  if(imageRequested&&modelRequested)throw new Error('NATIVE_SOURCE_IMAGE_MODEL_MUTUALLY_EXCLUSIVE');
  if(module==='medical'){
    if(!modelRequested||task.assetAuthoring?.sourceSanitized!==true)
      throw new Error('MEDICAL_DEIDENTIFIED_SURFACE_REQUIRED');
  }
  if(module==='human'&&modelRequested&&!/\.glb$/i.test(sourceModel))
    throw new Error('HUMAN_RIGGED_SOURCE_GLB_REQUIRED');
  const requestedSubject=clean(task.assetSubject||task.assetAuthoring?.subject).toLowerCase();
  const subject=['rock','crate'].includes(requestedSubject)?requestedSubject
    :typeName==='prop'&&/\brock\b|\bstone\b|\bboulder\b|바위|돌(?:덩이|멩이|하나|\s)/i.test(clean(task.goal||task.request))?'rock':'generic';
  const objectKinds=['rock','crate','chair','table','door','tree','machine','weapon','lamp'];
  const objectKind=objectKinds.includes(requestedSubject)?requestedSubject
    :objectKinds.find(value=>new RegExp('\\b'+value+'\\b','i').test(clean(task.goal||task.request)))||subject;
  const genre=clean(task.genre||task.genreFamily||task.concept?.genre).slice(0,80);
  const modelModule=module==='human'?'human':module==='medical'?'medical':
    module==='auto'?'auto':module;
  const actualProfile=automaticActor?librarySource.automaticGapFamily.toLowerCase():GENERIC_NATIVE_DCC_TYPES.includes(typeName)?typeName:'prop';
  const resolvedLicense=(imageRequested||modelRequested)?sourceLicense:(module==='human'?'CC0':'project-original');
  // [기존 자산 제작기] 스키마를 제한하고 실제 원본 파일·해시를 검증한 CC0 부위만 결합한다.
  // 외부 모델, 선언만으로 통과, 임의 모델 파일 경로 허용은 전부 금지한다.
  const requestedReconstruction=task.assetAuthoring?.reconstruction??inferOfflineMeshReconstruction(task);
  let meshReconstruction=null;
  if(requestedReconstruction!==undefined&&requestedReconstruction!==null){
    if(!linkedSourceModel||!['cc0','cc0-1.0'].includes(sourceLicense.toLowerCase()))
      throw new Error('RECONSTRUCTION_VERIFIED_CC0_PARENT_REQUIRED');
    if(typeof requestedReconstruction!=='object'||Array.isArray(requestedReconstruction)
      ||Object.keys(requestedReconstruction).some(k=>!['bodyPlan','morph','add','remove','detail'].includes(k)))
      throw new Error('RECONSTRUCTION_SCHEMA_INVALID');
    const bodyPlan=clean(requestedReconstruction.bodyPlan||'HUMANOID').toUpperCase();
    const detail=clean(requestedReconstruction.detail||'KEEP').toUpperCase();
    if(!['HUMANOID','CREATURE'].includes(bodyPlan)||!['KEEP','LOW_POLY','SMOOTH'].includes(detail))
      throw new Error('RECONSTRUCTION_MODE_UNSUPPORTED');
    const morph=requestedReconstruction.morph||{};
    if(!morph||typeof morph!=='object'||Array.isArray(morph)
      ||Object.entries(morph).some(([k,v])=>!['head','torso','arms','legs','muscle','monster'].includes(k)
        ||typeof v!=='number'||!Number.isFinite(v)
        ||(k==='muscle'||k==='monster'?v<0||v>1:v<.65||v>1.45)))
      throw new Error('RECONSTRUCTION_MORPH_INVALID');
    const remove=requestedReconstruction.remove||[];
    const add=requestedReconstruction.add||[];
    const validPart=new Set(['HORN','WING','TAIL','ARMOR','CLAW']);
    if(!Array.isArray(add)||add.length>4||!Array.isArray(remove)||remove.length>4
      ||remove.some(k=>!validPart.has(k)))
      throw new Error('RECONSTRUCTION_PART_SPEC_INVALID');
    const verifiedAdd=add.map(item=>{
      if(!item||typeof item!=='object'||Array.isArray(item)||!validPart.has(item.kind)
        ||!['EXTRUDE','CC0_PART'].includes(item.mode))
        throw new Error('RECONSTRUCTION_PART_SPEC_INVALID');
      if(item.mode==='EXTRUDE'){
        if(Object.keys(item).some(k=>!['kind','mode'].includes(k)))
          throw new Error('RECONSTRUCTION_PART_SPEC_INVALID');
        return {kind:item.kind,mode:'EXTRUDE'};
      }
      if(Object.keys(item).some(k=>!['kind','mode','assetId','attach'].includes(k)))
        throw new Error('RECONSTRUCTION_PART_SPEC_INVALID');
      const part=verifiedPartById.get(clean(item.assetId));
      if(!part||!['cc0','cc0-1.0'].includes(part.sourceLicense)
        ||!/\.glb$/i.test(part.sourceModel)
        ||part.sourceAssetId===clean(librarySource?.sourceAssetId))
        throw new Error('RECONSTRUCTION_CC0_PART_UNVERIFIED:'+clean(item.assetId));
      const attach=clean(item.attach);
      if(attach&&!/^[A-Za-z0-9_.-]{1,80}$/.test(attach))
        throw new Error('RECONSTRUCTION_PART_BONE_NAME_INVALID');
      return {kind:item.kind,mode:'CC0_PART',path:part.sourceModel,
        sha256:part.sourceSha256,assetId:part.sourceAssetId,...(attach?{attach}:{})};
    });
    meshReconstruction={bodyPlan,morph,detail,remove,add:verifiedAdd};
    if(JSON.stringify(meshReconstruction).length>950)
      throw new Error('RECONSTRUCTION_RECIPE_SIZE_LIMIT');
  }
  const renderedViews=module!=='auto'||imageRequested||modelRequested;
  // [모델 없는 그래픽 자산화] CC0·원본 SHA가 검증된 내부 3D 자산에서만 방향별 2D 시트를 제작한다.
  // 3D 원본/리그/게임플레이는 그대로 유지하며 2D UI·아이콘·미리보기 파생물만 추가한다.
  const spriteAtlas=Boolean(linkedSourceModel
    &&['cc0','cc0-1.0'].includes(sourceLicense.toLowerCase())
    &&GENERIC_NATIVE_DCC_TYPES.includes(typeName)
    &&task.assetAuthoring?.spriteAtlas!==false);
  if(task.assetAuthoring?.spriteAtlas===true&&!spriteAtlas)
    throw new Error('SPRITE_ATLAS_VERIFIED_CC0_LIBRARY_MESH_REQUIRED');
  return {
    id:`generated-${gameSlug}-${targetName}-${typeSlug}-blender-v1`,
    assetId:`${gameSlug}-${targetName}-${typeSlug}-generated-v1`,
    family,role:librarySource?.automaticGapRole||undefined,license:resolvedLicense,module:modelModule,
    imageToMesh:imageRequested,meshModel:imageRequested?meshModel:'auto',spriteAtlas,meshReconstruction,
    internalAssetLibrary:'VIBE_STUDIO_ASSET_UNIVERSE',internalAssetState:'PREPARED_NATIVE_QA_PENDING',
    cinematicStyle:['animation','video'].includes(module)?cinematicStyle:null,
    cinematicQuality:['animation','video'].includes(module)?cinematicQuality:null,sourceImage:imageRequested?sourceImage:null,
    exportedMotionProvider,externalServiceExecuted:false,
    sourceModel:modelRequested?sourceModel:null,sourceSanitized:task.assetAuthoring?.sourceSanitized===true,
    librarySourceAssetId:linkedSourceModel?clean(librarySource?.sourceAssetId):null,
    librarySourceSha256:linkedSourceModel?clean(librarySource?.sourceSha256):null,
    automaticLibraryDerivative:Boolean(linkedSourceModel),
    sourceLicense:(imageRequested||modelRequested)?sourceLicense:null,sourceCredit,
    executor:'BLENDER_PYTHON',
    script:'assets/native-authoring/build-game-visual.py',
    editableSource:'assets/native-authoring/build-game-visual.py',
    types:[typeName],targetPlatforms:[targetName],
    args:['--output',outputRoot,'--asset-id',`${gameSlug}-${typeSlug}`,
      '--profile',actualProfile,'--target',targetName,'--subject',subject,
      '--style-json',JSON.stringify(expression),'--genre',genre,
      ...(module!=='auto'?['--module',module]:[]),
      ...(imageRequested?['--source-image',sourceImage,'--mesh-model',meshModel]:[]),
      ...(modelRequested?['--source-model',sourceModel]:[]),
      ...(linkedSourceModel?['--library-parent-id',clean(librarySource.sourceAssetId),
        '--library-source-sha256',clean(librarySource.sourceSha256)]:[]),
      ...(imageRequested||modelRequested?['--source-license',sourceLicense,'--source-credit',sourceCredit]:[]),
      ...(module==='medical'?['--source-sanitized','yes']:[]),
      ...(spriteAtlas?['--sprite-atlas']:[]),
      ...(meshReconstruction?['--reconstruct-json',JSON.stringify(meshReconstruction)]:[]),
      ...(module==='object'?['--object-kind',objectKind]:[]),
      ...(['animation','video'].includes(module)?['--motion-kind',clean(task.assetAuthoring?.motionKind).toLowerCase()||'sway',
        '--cinematic-style',cinematicStyle,'--cinematic-quality',cinematicQuality]:[])],
    outputs:[`${outputRoot}/asset.glb`,`${outputRoot}/master.glb`,
      `${outputRoot}/preview.png`,`${outputRoot}/preview-master.png`,
      // [블렌더 생성물] 실루엣 PNG도 원래 제작기가 항상 출력한다. 검증 복원/Work Lock 범위에 포함한다.
      `${outputRoot}/preview-silhouette.png`,
      `${outputRoot}/application.json`,`${outputRoot}/evidence.json`,
      ...(spriteAtlas?[`${outputRoot}/sprite-atlas.png`]:[]),
      ...(renderedViews?[0,90,180,270].map(angle=>`${outputRoot}/preview-angle-${String(angle).padStart(3,'0')}.png`):[]),
      ...(['animation','video'].includes(module)?[`${outputRoot}/preview-motion.mp4`]:[])],
    evidenceJson:`${outputRoot}/evidence.json`,
    preview:`${outputRoot}/preview.png`,runMode:'VERIFY_ONLY'
  };
}

export function buildNativeAuthoringExecution({target='',task={},decisions=[],manifest={},registry={},assetSupplySummary=null,repoRoot=process.cwd(),explicitRequestedTypes=[]}={}){
  const targetName=clean(target).toLowerCase();
  // [출처 경계] 명시된 미검증 원본을 내부 CC0 라이브러리 원본으로 가장할 수 없다.
  // 게임·자산 종류 추론이 실패하더라도 요청 단계에서 먼저 차단한다.
  if(task.assetAuthoring?.spriteAtlas===true&&(
    clean(task.assetAuthoring?.sourceModel)||clean(task.assetAuthoring?.sourceImage)
    ||task.imageToAsset===true))
    throw new Error('SPRITE_ATLAS_VERIFIED_CC0_LIBRARY_MESH_REQUIRED');
  if(task.assetAuthoring?.reconstruction&&(
    clean(task.assetAuthoring?.sourceModel)||clean(task.assetAuthoring?.sourceImage)
    ||task.imageToAsset===true))
    throw new Error('RECONSTRUCTION_VERIFIED_CC0_PARENT_REQUIRED');
  const internalMotion=task.motionRepairWorkUnit?.scope==='INTERNAL_ASSET_LIBRARY';
  if(internalMotion&&(targetName!=='roblox'||!/^assets\/roblox\/world-ghosts\/motions\/[a-z0-9-]+$/.test(task.sourceRoot)||task.assetAuthoring?.recipes?.length||task.authoringRecipes?.length))throw new Error('INTERNAL_MOTION_AUTHORING_SCOPE_INVALID');
  const engineNativeTarget=['roblox','unity'].includes(targetName);
  const webNativeTarget=targetName==='web';
  const supportedAuthoringTarget=engineNativeTarget||webNativeTarget;
  const explicitSourceAuthoring=task.imageToAsset===true||Boolean(clean(task?.assetAuthoring?.sourceModel)||clean(task?.assetAuthoring?.sourceImage)||clean(task?.assetAuthoring?.module));
  const needsAuthoring=row=>row?.required!==false&&(explicitSourceAuthoring||row?.applyFirst?.enabled!==true);
  const declaredTaskRecipes=Array.isArray(task?.assetAuthoring?.recipes)?task.assetAuthoring.recipes:Array.isArray(task?.authoringRecipes)?task.authoringRecipes:[];
  const requestedCareerId=clean(task?.commonCareerId).toUpperCase();
  const requestedCareerClip=clean(task?.commonMotionClip);
  const registeredCareerAsset=Array.isArray(registry?.assets)
    ?registry.assets.find(asset=>asset?.id==='shared-humanoid-motion-v1'):null;
  const availableCareerRecipes=registeredCareerAsset?.availableCareerMotionRecipes||[];
  // 공용 클립은 원본 1개 + 모션 1개 단위로 승인한다. 14개 후보를 한 작업에 일괄 실행하지 않는다.
  const validCareerPath=requestedCareerId
    ?createCommonCareerMotionLoadout({careerId:requestedCareerId,platform:'SHARED',
      bodyPlan:clean(task?.characterBodyPlan||task?.bodyPlan)||'HUMANOID',
      rigProfile:clean(task?.characterRigProfile||task?.rigProfile)||'HUMANOID'}).careerPath:[];
  const requestedCareerCandidates=!internalMotion&&!declaredTaskRecipes.length&&(requestedCareerId||requestedCareerClip)
    ?availableCareerRecipes.filter(recipe=>
      (!requestedCareerClip||recipe.clipId===requestedCareerClip)
      &&(!requestedCareerId||validCareerPath.includes(clean(recipe.careerId).toUpperCase())))
    :[];
  requestedCareerCandidates.sort((a,b)=>
    validCareerPath.indexOf(clean(b.careerId).toUpperCase())-validCareerPath.indexOf(clean(a.careerId).toUpperCase())
    ||clean(a.id).localeCompare(clean(b.id)));
  if(requestedCareerClip&&!declaredTaskRecipes.length&&(!availableCareerRecipes.some(recipe=>recipe.clipId===requestedCareerClip)
    ||(requestedCareerId&&requestedCareerCandidates.length===0)))
    throw new Error('COMMON_CAREER_MOTION_CLIP_NOT_REGISTERED:'+requestedCareerClip);
  const selectedCareerRecipe=requestedCareerCandidates[0]||null;
  const explicitRecipeRows=selectedCareerRecipe?[selectedCareerRecipe]:declaredTaskRecipes;
  const explicitRecipeTypes=unique(explicitRecipeRows.flatMap(recipe=>[
    ...(Array.isArray(recipe?.types)?recipe.types:[]),
    clean(recipe?.type)
  ]).map(value=>clean(value).toLowerCase()).filter(Boolean));
  const explicitRecipeHasUntyped=explicitRecipeRows.some(recipe=>!(Array.isArray(recipe?.types)&&recipe.types.length)&&!clean(recipe?.type));
  const dccCapableTypes=unique(decisions
    .filter(row=>needsAuthoring(row)&&(row.directAuthoring||[]).some(kind=>NATIVE_DCC_AUTHORING.includes(kind)))
    .map(row=>clean(row.type).toLowerCase()));
  const webRequestedActorDccTypes=webNativeTarget
    ?dccCapableTypes.filter(type=>isCrossPlatform3dActorType(type)&&web3dActorRequested(task,type))
    :[];
  // [자동 재질 파생] 동일 게임 요구와 역할이 일치한 내부 원본만 실제 파일·해시를 검사해 기존 DCC로 연결한다.
  const materialDerivationRequested=Boolean(clean(task.gameId))
    &&clean(task.gameId)===clean(assetSupplySummary?.gameId)
    &&task.imageToAsset!==true&&clean(task.assetAuthoring?.mode).toUpperCase()!=='IMAGE_TO_3D'
    &&!clean(task.assetAuthoring?.sourceModel)&&!clean(task.assetAuthoring?.sourceImage)
    &&task.assetAuthoring?.automaticLibraryDerivation!==false;
  const librarySourceByFamily=new Map(),verifiedPartById=new Map(),ambiguousLibraryFamilies=new Set();
  if(materialDerivationRequested){
    for(const row of assetSupplySummary?.nextActions||[]){
      if(row?.action!=='ADAPT'||row.roleEvidence?.verifiedRoleMatch!==true
        ||row.libraryReuse?.derivativeCandidateReady!==true)continue;
      const sourceModel=clean(row.libraryReuse.sourceModel),license=clean(row.libraryReuse.sourceLicense);
      if(!/^assets\/[a-zA-Z0-9_.\/-]+\.(?:glb|obj|stl)$/i.test(sourceModel)||sourceModel.split('/').includes('..'))continue;
      try{
        const root=fs.realpathSync(repoRoot),real=fs.realpathSync(path.resolve(repoRoot,sourceModel));
        if(!real.startsWith(root+path.sep)||!fs.statSync(real).isFile()
          ||fs.lstatSync(path.resolve(repoRoot,sourceModel)).isSymbolicLink())continue;
        const size=fs.statSync(real).size;
        if(size<1||size>64*1024*1024)continue;
        const sourceSha256=crypto.createHash('sha256').update(fs.readFileSync(real)).digest('hex');
        const expected=clean(row.libraryReuse.expectedSourceSha256).toLowerCase();
        if(expected&&expected!==sourceSha256)continue;
        const sourceAssetId=clean(row.libraryReuse.sourceAssetId);
        if(!/^[a-z0-9][a-z0-9._-]{0,159}$/i.test(sourceAssetId)
          ||sourceAssetId!==clean(row.assetId)
          ||!['project-original','cc0','cc0-1.0','cc-by'].includes(license)
          ||(license==='cc-by'&&!clean(row.libraryReuse.sourceCredit)))continue;
        const family=clean(row.family).toUpperCase();
        if(['cc0','cc0-1.0'].includes(license))
          verifiedPartById.set(sourceAssetId,freeze({
            sourceAssetId,sourceModel,sourceLicense:license,
            sourceCredit:row.libraryReuse.sourceCredit,sourceSha256
          }));
        if(ambiguousLibraryFamilies.has(family))continue;
        const previous=librarySourceByFamily.get(family);
        if(previous&&(previous.sourceAssetId!==sourceAssetId
          ||previous.sourceModel!==sourceModel||previous.sourceSha256!==sourceSha256)){
          // 동일 계열의 서로 다른 역할을 임의의 한 원본으로 합치지 않는다.
          librarySourceByFamily.delete(family);
          ambiguousLibraryFamilies.add(family);
          continue;
        }
        librarySourceByFamily.set(family,freeze({
          sourceAssetId,sourceModel,sourceLicense:license,
          sourceCredit:row.libraryReuse.sourceCredit,sourceSha256
        }));
      }catch{} // 원본·권리·해시 불일치는 자동 제작이 아니라 기존 검수/수리 경로로 돌린다.
    }
  }
  // [자체 엔진 충원] 확보된 원본과 해시·크기가 고정된 요청형 다운로드를 기존 제작 계획에 연결한다.
  // 다운로드 전 출력 경로를 잠그고, 실제 제작 실행기는 원본 실물 SHA256을 다시 검사한다.
  const acquiredGapSources=new Map();
  // 신규 자체 충원 자동화는 로블록스만 실행한다. 기존 타 플랫폼 수동 제작과 내부 자산 재사용은 유지한다.
  if(targetName==='roblox'&&materialDerivationRequested&&!declaredTaskRecipes.length&&!internalMotion
    &&task.assetAuthoring?.reconstruction==null&&!inferOfflineMeshReconstruction(task)){
    for(const row of assetSupplySummary?.nextActions||[]){
      const e=row?.externalAcquisition,role=clean(row?.requestedRole),family=clean(row?.family).toUpperCase();
      const actor=['CHARACTER','CREATURE'].includes(family);
      if(row?.action!=='ACQUIRE_ADAPT'||row.reason!=='CURRENT_GAME_MISSING_ROLE_CC0_SOURCE'
        ||row.automaticSourceSelectionAuthorized!==true||row.similarCC0VisualProxy===true
        ||!e||e.visualProxy===true||(!actor&&e.sourceType!=='SHARED_ORIGINAL_ARCHIVE')
        ||(actor&&e.sourceType!=='ROBLOX_ACTOR_3D')
        ||!['PROP','WEAPON','ENVIRONMENT','BUILDING','CHARACTER','CREATURE'].includes(family)||!role||! /^[a-z0-9_]{1,64}$/.test(role)
        ||!row.roleEvidence?.matchedRoles?.includes(role))continue;
      // 기존 내부 원본이 정확히 선정되어 있으면 우선순위를 바꾸지 않는다.
      if(librarySourceByFamily.has(family)||ambiguousLibraryFamilies.has(family))continue;
      const model=clean(e.localSourcePath),hash=clean(e.sourceHash).toLowerCase(),parent=clean(e.sourceId);
      const sourcePathValid=actor?(/^assets\/roblox\/actors\/sources\/[a-z0-9-]+\/[a-zA-Z0-9_.\/-]+\.glb$/i.test(model)
        &&/^[a-f0-9]{40}$/i.test(clean(e.repositoryGitBlobSha))&&e.downloaded===true)
        :/^assets\/external\/simple-rpg\/(?:[a-zA-Z0-9_.-]+\/)*[a-zA-Z0-9_.-]+\.(?:glb|obj)$/i.test(model);
      if(!sourcePathValid||model.split('/').includes('..')||! /^[a-f0-9]{64}$/.test(hash)||parent!==(actor?'actor-original-':'shared-original-')+hash.slice(0,16)
        ||! /^(?:cc0(?:-1\.0)?|cc0 1\.0 universal)$/i.test(clean(e.license)))continue;
      const validHttps=value=>{try{const u=new URL(clean(value));return u.protocol==='https:'&&!u.username&&!u.password;}catch{return false;}};
      if(!validHttps(e.sourceUrl)||!validHttps(e.licenseEvidenceUrl))continue;
      const bytes=Number(e.archiveBytes);
      const pinnedDownload=e.downloaded===false
        &&e.acquisitionState==='PINNED_ARCHIVE_ON_DEMAND_DOWNLOAD_REQUIRED'
        &&Number.isSafeInteger(bytes)&&bytes>=512&&bytes<=64*1024*1024;
      if(e.downloaded!==true&&!pinnedDownload)continue;
      try{
        const root=fs.realpathSync(repoRoot),full=path.resolve(root,model);
        if(!full.startsWith(root+path.sep))continue;
        let sourceReady=false;
        try{
          const real=fs.realpathSync(full),info=fs.statSync(real);
          if(real!==full||!info.isFile())continue;
          if(info.size>=512&&info.size<=64*1024*1024
            &&(!pinnedDownload||info.size===bytes)
            &&crypto.createHash('sha256').update(fs.readFileSync(real)).digest('hex')===hash)sourceReady=true;
          else if(pinnedDownload&&info.size<=256){
            const pointer=/^version https:\/\/git-lfs\.github\.com\/spec\/v1\r?\noid sha256:([0-9a-f]{64})\r?\nsize ([0-9]+)\r?\n?$/.exec(fs.readFileSync(real,'utf8'));
            sourceReady=Boolean(pointer&&pointer[1]===hash&&Number(pointer[2])===bytes);
          }
        }catch(error){
          if(error?.code!=='ENOENT'||!pinnedDownload)continue;
          // 기존 부모가 심볼릭 링크이면 미확보 원본으로 가장하지 않는다.
          let ancestor=path.dirname(full);
          while(!fs.existsSync(ancestor)&&ancestor!==root)ancestor=path.dirname(ancestor);
          if(fs.realpathSync(ancestor)!==ancestor)continue;
          sourceReady=true;
        }
        if(!sourceReady)continue;
        // 배우는 실제 GLB의 메시·스킨·관절 애니메이션 및 역할 계약을 기존 검사로 확인한다.
        // 원본 클립이 부족한 경우는 새 동작을 지어내지 않고 기존 모션 수리 대상으로 남긴다.
        if(actor&&!evaluateCrossPlatform3dMasterGlb({repoRoot,source:{path:model,sourceHash:hash},family,role}).pass)continue;
        const list=acquiredGapSources.get(family)||[];
        if(!list.some(source=>source.automaticGapRole===role))list.push(freeze({sourceAssetId:parent,sourceModel:model,
          sourceLicense:'cc0-1.0',sourceCredit:clean(e.sourceUrl),sourceSha256:hash,automaticGapRole:role,
          ...(family==='BUILDING'||actor?{automaticGapFamily:family}:{})}));
        acquiredGapSources.set(family,list);
      }catch{} // 기존 취득·검증 경로를 유지하며, 누락을 제작 성공으로 처리하지 않는다.
    }
  }
  // [건물 실물 충원] 정확한 건물 원본은 기존 환경 메시 제작기의 입력으로 사용한다.
  // 환경과 배경이 함께 요청되어도 동일 건물을 한 번만 제작하며 계열·역할은 보존한다.
  const buildingDerivationType=acquiredGapSources.has('BUILDING')
    ?['environment','background'].find(type=>decisions.some(row=>row.required!==false&&clean(row.type).toLowerCase()===type))
    :undefined;
  // 역할이 일치하는 배우 유형 또는 명시된 일반 배우 유형에만 원본을 연결한다.
  const actorTypeBySource=new Map();
  for(const family of ['CHARACTER','CREATURE']){
    const types=decisions.filter(row=>row.required!==false&&crossPlatform3dActorFamilyForType(row.type)===family)
      .map(row=>clean(row.type).toLowerCase())
      // 명시한 제작 모듈이 있으면 자동 배우 충원으로 덮어쓰지 않는다.
      .filter(type=>{
        const module=clean(task.assetAuthoring?.modulesByType?.[type]||task.assetAuthoring?.module||task.assetModule).toLowerCase();
        return !module||module==='auto';
      });
    for(const source of acquiredGapSources.get(family)||[]){
      const type=types.find(value=>normalizeActorType(value)===source.automaticGapRole)
        ||(family==='CHARACTER'?['character']:['creature','monster']).find(value=>types.includes(value));
      if(type)actorTypeBySource.set(source,type);
    }
  }
  const libraryDerivationTypes=decisions.filter(row=>
    ['background','environment','item','weapon','prop'].includes(clean(row.type).toLowerCase())
    &&(librarySourceByFamily.has(nativeDccFamilyForTypes([row.type]))||acquiredGapSources.has(nativeDccFamilyForTypes([row.type]))
      ||buildingDerivationType===clean(row.type).toLowerCase())
  ).map(row=>clean(row.type).toLowerCase());
  libraryDerivationTypes.push(...new Set(actorTypeBySource.values()));
  const requestedDccScope=explicitRecipeHasUntyped
    ?dccCapableTypes
    :unique([...(explicitRequestedTypes||[]),...explicitRecipeTypes,...webRequestedActorDccTypes,...libraryDerivationTypes].map(value=>clean(value).toLowerCase()).filter(Boolean));
  const mandatoryActorGlbTypes=dccCapableTypes.filter(type=>isCrossPlatform3dActorType(type)&&requestedDccScope.includes(type));
  const automaticDccTypes=(engineNativeTarget||webNativeTarget)&&!internalMotion&&!selectedCareerRecipe
    ?unique([...dccCapableTypes.filter(type=>requestedDccScope.includes(type)),...libraryDerivationTypes])
    :[];
  const declaredDccTypes=(engineNativeTarget||webNativeTarget)?explicitRecipeTypes:[];
  const nativeTextKinds=targetName==='roblox'?ROBLOX_DIRECT_AUTHORING:targetName==='unity'?UNITY_DIRECT_AUTHORING:webNativeTarget?WEB_DIRECT_AUTHORING:[];
  const nativeTextTypes=internalMotion?['motion']:decisions.filter(row=>needsAuthoring(row)&&(row.directAuthoring||[]).some(kind=>nativeTextKinds.includes(kind))).map(row=>row.type);
  const uniqueDccTypes=unique([...automaticDccTypes,...declaredDccTypes]);
  const uniqueNativeTextTypes=unique(nativeTextTypes);
  const selectedCandidateIds=new Set(decisions.flatMap(row=>[
    ...(row?.reuseCandidates||[]),
    ...(row?.externalCandidates||[])
  ]).filter(asset=>asset?.adaptationBaseOnly!==true).map(asset=>clean(asset?.id)).filter(Boolean));
  const manifestAssets=Array.isArray(manifest?.assets)?manifest.assets:[];
  const requestText=clean(task?.goal||task?.request||task?.gameId).toLowerCase();
  const genericRecipeTokens=new Set(['asset','model','3d','creature','character','enemy','boss','motion','animation','prop','environment','building','ui','vfx','audio','material']);
  const recipeAssetRelevant=asset=>{
    if(selectedCandidateIds.has(clean(asset?.id)))return true;
    if((Array.isArray(asset?.intendedConsumerGameIds)?asset.intendedConsumerGameIds:[]).map(clean).includes(clean(task?.gameId)))return true;
    const rawTokens=unique([
      clean(asset?.id),clean(asset?.title),clean(asset?.name),clean(asset?.family),clean(asset?.category),clean(asset?.subfamily),
      ...(Array.isArray(asset?.tags)?asset.tags:[])
    ].flatMap(value=>clean(value).toLowerCase().split(/[^a-z0-9가-힣]+/)).filter(value=>value.length>=2&&!genericRecipeTokens.has(value)));
    return rawTokens.some(token=>requestText.includes(token));
  };
  const registryRecipeRows=(internalMotion||selectedCareerRecipe?[]:manifestAssets)
    .filter(asset=>recipeAssetRelevant(asset))
    .flatMap(asset=>(Array.isArray(asset?.authoringRecipes)?asset.authoringRecipes:[]).map(recipe=>({recipe,asset})));
  const normalizedExplicit=explicitRecipeRows.map(recipe=>normalizeNativeDccAuthoringRecipe(recipe,{
    id:clean(recipe?.assetId)||'task-explicit',
    family:clean(recipe?.family)||null,
    license:clean(recipe?.license)||null
  },target,uniqueDccTypes));
  const normalizedRegistry=registryRecipeRows.map(({recipe,asset})=>normalizeNativeDccAuthoringRecipe(recipe,asset,target,uniqueDccTypes));
  const concreteRecipes=[...normalizedExplicit,...normalizedRegistry]
    .filter(row=>row.safe&&row.typeMatch&&row.targetMatch)
    .filter((row,index,rows)=>rows.findIndex(other=>other.id===row.id)===index);
  const concreteCovers=type=>concreteRecipes.some(row=>!row.types.length||row.types.includes(type));
  const normalizedGeneric=uniqueDccTypes
    .filter(type=>!explicitRecipeTypes.includes(type)&&(!concreteCovers(type)||type===buildingDerivationType))
    .flatMap(type=>{
      const family=nativeDccFamilyForTypes([type]);
      const buildingSources=type===buildingDerivationType?acquiredGapSources.get('BUILDING')||[]:[];
      const actorSources=[...actorTypeBySource].filter(([,selectedType])=>selectedType===type).map(([source])=>source);
      const internalSources=librarySourceByFamily.has(family)?[librarySourceByFamily.get(family)]:[];
      // 자동 배우 원본이 없더라도 이전부터 사용하던 검증된 내부 제작 원본을 유지한다.
      const regularSources=['CHARACTER','CREATURE'].includes(family)?(actorSources.length?actorSources:internalSources):
        acquiredGapSources.get(family)||internalSources;
      // 별도 건물 역할이 있으면 관계없는 기본 환경 후보를 임의 생성하지 않는다.
      const sources=concreteCovers(type)?buildingSources
        :[...regularSources,...buildingSources];
      return (sources.length?sources:[null]).map(librarySource=>genericNativeDccRecipeForType({target:targetName,task,type,librarySource,verifiedPartById}));
    })
    .filter(Boolean)
    .map(recipe=>normalizeNativeDccAuthoringRecipe(recipe,{},target,uniqueDccTypes))
    .filter(row=>row.safe&&row.typeMatch&&row.targetMatch);
  if((task.assetAuthoring?.reconstruction||inferOfflineMeshReconstruction(task))&&!normalizedGeneric.some(row=>row.meshReconstruction))
    throw new Error('RECONSTRUCTION_NO_VERIFIED_CC0_SOURCE_RECIPE');
  const executionRecipeRows=[...concreteRecipes,...normalizedGeneric]
    .filter((row,index,rows)=>rows.findIndex(other=>other.id===row.id)===index);
  const executionRecipes=freezeList(executionRecipeRows);
  const recipeCovers=type=>executionRecipeRows.some(row=>!row.types.length||row.types.includes(type));
  const coveredDccTypes=uniqueDccTypes.filter(recipeCovers);
  const uncoveredDccTypes=uniqueDccTypes.filter(type=>!recipeCovers(type));
  const explicitRecipes=freezeList(explicitRecipeRows);
  const availableExistingRecipes=unique(decisions.flatMap(row=>
    [...(row?.reuseCandidates||[]),...(row?.externalCandidates||[])]
      .flatMap(asset=>asset?.sourceFiles||[])
      .filter(file=>/\.py$/i.test(clean(file)))
  ));
  return freeze({
    version:3,
    enabled:supportedAuthoringTarget&&(uniqueDccTypes.length>0||uniqueNativeTextTypes.length>0),
    target:targetName,
    authoringSurface:internalMotion?'INTERNAL_LUAU_MOTION_SOURCE':webNativeTarget&&uniqueDccTypes.some(isCrossPlatform3dActorType)?'WEB_NATIVE_SOURCE_WITH_SHARED_DCC_MASTER':webNativeTarget?'WEB_NATIVE_SOURCE':'ENGINE_NATIVE_SOURCE',
    platformReauthoringRequired:true,
    webAssetDirectReuseIntoRobloxOrUnityForbidden:true,
    stages:freezeList(['INSPECT','REUSE_OR_DERIVE','AUTHOR_EDITABLE_SOURCE','EXPORT_NATIVE_DERIVATIVE','APPLY_TO_EXISTING_RESPONSIBILITY','CAPTURE','VERIFY_NATIVE_RUNTIME','PROMOTE_IF_VERIFIED']),
    dcc:freeze({
      requiredTypes:freezeList(uniqueDccTypes),
      universalAuditTypes:freezeList(dccCapableTypes),
      explicitRequestedTypes:freezeList(unique((explicitRequestedTypes||[]).map(value=>clean(value).toLowerCase()))),
      authoringScopeMode:'EXPLICIT_TASK_REQUEST_PLUS_DECLARED_RECIPES',
      preferredExecutor:'BLENDER_PYTHON',
      executionRequired:uniqueDccTypes.length>0,
      executionStatus:uniqueDccTypes.length===0?'NOT_REQUIRED':uncoveredDccTypes.length===0&&executionRecipes.length>0?'READY_FOR_EXISTING_AUTHORING_EXECUTOR':executionRecipes.length>0?'PARTIAL_AUTHORING_RECIPE_COVERAGE':availableExistingRecipes.length>0?'EXISTING_AUTHORING_RECIPE_AVAILABLE':'AUTHORING_RECIPE_REQUIRED',
      requiredCapabilities:NATIVE_DCC_AUTHORING,
      explicitRecipes,
      executionRecipes,
      sharedCareerSource:freeze({
        selectedClip:selectedCareerRecipe?.clipId||null,
        selectedCareer:selectedCareerRecipe?.careerId||null,
        sourceAssetId:selectedCareerRecipe?.assetId||null,
        sourceFormat:'PLATFORM_NEUTRAL_SKINNED_GLTF',
        selectedFromExistingCompanyRegistry:selectedCareerRecipe!==null,
        oneObjectOneClipWorkUnit:true,unverifiedUntilNativeRuntime:true,
        sharedAssetSourceIsNotEngineSpecific:true,
        externalGameplayAuthority:false
      }),
      coveredTypes:freezeList(coveredDccTypes),
      uncoveredTypes:freezeList(uncoveredDccTypes),
      genericRecipeCount:normalizedGeneric.length,
      genericRecipeTypes:freezeList(normalizedGeneric.flatMap(row=>row.types)),
      genericRecipeScript:'assets/native-authoring/build-game-visual.py',
      availableExistingRecipes:freezeList(availableExistingRecipes),
      executionRequestCount:executionRecipes.length,
      availableExistingRecipeCount:availableExistingRecipes.length,
      executorInstallationRequired:executionRecipes.length>0,
      executionPolicy:'DECLARED_REPOSITORY_RECIPE_ONLY_NO_SHELL_EVAL',
      sourceRecipeRequired:true,
      editableSourceArtifactRequired:true,
      exportedNativeArtifactRequired:true,
      previewRenderRequired:true,
      artifactHashesRequired:true,
      requiredEvidenceFields:freezeList(['recipe','editableSource','nativeArtifact','artifactHash','preview','runtimeVerificationState']),
      crossPlatform3dMasterGlbRequired:uniqueDccTypes.some(isCrossPlatform3dActorType),
      crossPlatform3dMasterGlbRequiredTypes:freezeList(uniqueDccTypes.filter(isCrossPlatform3dActorType)),
      web3dActorMasterAuthoringRequired:webNativeTarget&&uniqueDccTypes.some(isCrossPlatform3dActorType),
      crossPlatform3dMasterGlbFormat:'GLB_2_0',
      crossPlatform3dMasterGlbRequiredContents:freezeList(['MESH','NORMALS','UV0','MATERIALS','SKELETON','SKIN_WEIGHTS','JOINT_WEIGHTS','ANIMATION']),
      primitivePartAssemblyPrototypeOnly:true,
      nativeSourceMayNotMaskDccRequirement:true,
      textWorkerMayClaimDccCompletion:false
    }),
    nativeText:freeze({
      requiredTypes:freezeList(uniqueNativeTextTypes),
      capabilities:freezeList(nativeTextKinds),
      authoringMode:webNativeTarget?'SVG_CSS_CANVAS_JS_WEBAUDIO_NATIVE':'ENGINE_NATIVE_TEXT',
      directResponsibleSourceOnly:true,
      runtimeBindingRequired:true,
      gameplaySemanticsImmutable:true,
      platformNativeReauthoringRequired:true,
      webArtifactCopyIntoRobloxOrUnityForbidden:true
    }),
    completion:freeze({
      authoringRequestIsNotCompletion:true,
      generatedFileExistenceIsNotRuntimePass:true,
      actualArtifactOrNativeSourceDeltaRequired:true,
      nativeBindingRequired:true,
      runtimeCaptureRequired:true,
      mobileQaRequired:true,
      provenanceRequired:true,
      promotionRequiresRuntimeVerifiedConsumer:true
    })
  });
}

const GENERATED_ASSET_OUTPUT_CONTRACT=freeze({
  originalOrLicenseVerifiedDerivativeOnly:true,
  deterministicSourceRecipeRequired:true,
  sourceArtifactRequired:true,
  nativeArtifactRequired:true,
  previewRenderRequired:true,
  evidenceJsonRequired:true,
  companyAssetLibraryRegistrationRequired:true,
  nativeRuntimeVerificationRequiredBeforeVerifiedPromotion:true,
  exactRuntimeConsumerAssetIdentityRequired:true,
  promotionMustBindSourceOrDerivedHash:true,
  generatedArtifactAloneDoesNotProveRuntimePass:true,
  requiredEvidenceFields:freezeList(['sourceHash','generator','artifactHash','preview','license','targetPlatforms','runtimeVerificationState'])
});

const COMPANY_CATEGORY_TYPES=freeze({
  CHARACTER:freeze([...CROSS_PLATFORM_3D_CHARACTER_TYPES]),
  CREATURE:freeze([...CROSS_PLATFORM_3D_CREATURE_TYPES]),
  MOTION:freeze(['animation']),
  ENVIRONMENT:freeze(['background','prop']),
  VFX:freeze(['effect']),
  UI:freeze(['ui']),
  WEAPON:freeze(['item']),
  BUILDING:freeze(['background','prop']),
  PROP:freeze(['prop','item','background']),
  MATERIAL:freeze(['background','effect']),
  SKILL:freeze(['effect','item']),
  AUDIO:freeze(['audio'])
});

function verifiedCompanyManifestAssets(registry={}){
  return (Array.isArray(registry?.assets)?registry.assets:[])
    // 공용 등록 자산 전체를 평가하고 공간 오브젝트는 실제 3D 원본이 있을 때만 배포 후보로 둔다.
    .filter(asset=>!internalAssetHardBlockReason(asset))
    .filter(asset=>clean(asset?.id)&&Boolean(clean(asset?.path)||clean(asset?.masterGlb)||(asset?.nativeArtifacts||[]).length))
    .map(asset=>({
      ...asset,
      id:clean(asset.id),
      path:clean(asset.path).replace(/^\//,''),
      types:Array.isArray(asset.types)&&asset.types.length?asset.types:(COMPANY_CATEGORY_TYPES[clean(asset.category).toUpperCase()]||[]),
      tags:Array.isArray(asset.tags)?asset.tags:[clean(asset.title),clean(asset.category)].filter(Boolean),
      platforms:Array.isArray(asset.platforms)?asset.platforms:(clean(asset.platform)&&!/^SHARED|WEB_/i.test(clean(asset.platform))?[clean(asset.platform).toLowerCase()]:[]),
      downloaded:asset?.downloaded!==false,
      companyVerified:asset?.verifiedCompanyReusable===true||/^VERIFIED_COMPANY_/.test(clean(asset?.status).toUpperCase()),
      crossPlatformMasterSource:asset?.crossPlatformMasterSource===true,
      source:clean(asset.source)||'COMPANY_ASSET_LIBRARY'
    }))
    .filter(asset=>asset.id);
}

function mergeManifestWithCompanyLibrary(manifest={},registry={}){
  // 외부 매니페스트는 연구 및 내부 라이브러리 수급 단계에만 사용한다.
  // 게임 후보는 회사 내부 등록자산에서만 구성한다.
  const byId=new Map();
  for(const asset of verifiedCompanyManifestAssets(registry))byId.set(asset.id,asset);
  return {...manifest,assets:[...byId.values()]};
}

function sourceTierFor(asset={}){
  if(asset?.crossPlatformMasterSource===true)return 'SHARED_GLB_MASTER_SOURCE';
  if(asset?.sameGameExistingRoblox===true)return 'SAME_GAME_EXISTING_ROBLOX_ASSET';
  if(asset?.companyVerified===true)return 'VERIFIED_COMPANY_ASSET';
  const assetPath=clean(asset.path);
  const sourceUrl=clean(asset.sourceUrl);
  if(asset?.downloaded!==false&&!sourceUrl)return 'LICENSE_VERIFIED_EXISTING_REPOSITORY_ASSET';
  if(assetPath&&asset?.downloaded!==false)return 'LICENSE_VERIFIED_EXISTING_REPOSITORY_ASSET';
  return 'LICENSE_VERIFIED_EXTERNAL_ASSET';
}

function assetTargetCompatible(asset={},target=''){
  const resolvedTarget=clean(target).toLowerCase();
  const assetPath=clean(asset.path).replaceAll('\\\\','/');
  const masterGlb=clean(asset?.masterGlb||asset?.meshArtifact||asset?.masterSourcePath).replaceAll('\\\\','/');
  if(asset?.crossPlatformMasterSource===true&&/\.glb$/i.test(masterGlb))return ['roblox','unity','web'].includes(resolvedTarget);
  const spatialFiles=[assetPath,masterGlb,...(asset?.nativeArtifacts||[]),...(asset?.fileRoles?.models||[])];
  // 플랫폼별 네이티브 재제작을 전제로 공용 3D 모델은 게임/장르/원본 플랫폼과 무관하게 후보로 둔다.
  if(asset?.companyCommonBase===true&&spatialFiles.some(file=>/\.(?:glb|gltf|fbx|obj|mesh|prefab)$/i.test(clean(file))))
    return ['roblox','unity','web'].includes(resolvedTarget);
  const platforms=(Array.isArray(asset.platforms)?asset.platforms:[]).map(value=>clean(value).toLowerCase()).filter(Boolean);
  const researchTargets=(Array.isArray(asset.platformResearchTargets)?asset.platformResearchTargets:[]).map(value=>clean(value).toLowerCase()).filter(Boolean);
  if(resolvedTarget==='web'){
    if(assetPath.startsWith('unity-games/')||assetPath.startsWith('roblox-games/'))return false;
    return !platforms.length||platforms.includes('web');
  }
  if(resolvedTarget==='unity'){
    if(assetPath.startsWith('web-games/')||assetPath.startsWith('roblox-games/'))return false;
    if(platforms.length&&platforms.includes('unity'))return true;
    if(!assetPath&&researchTargets.includes('unity'))return true;
    if(platforms.length)return false;
    return !assetPath||assetPath.startsWith('unity-games/');
  }
  if(resolvedTarget==='roblox'){
    if(assetPath.startsWith('web-games/')||assetPath.startsWith('unity-games/'))return false;
    if(platforms.length&&platforms.includes('roblox'))return true;
    if(!assetPath&&researchTargets.includes('roblox'))return true;
    if(platforms.length)return false;
    return !assetPath||assetPath.startsWith('roblox-games/');
  }
  return false;
}

function matchedForType(selector={},type='',manifest={},target='',repoRoot=process.cwd()){
  const assets=Array.isArray(manifest?.assets)?manifest.assets:[];
  const byId=new Map(assets.map(asset=>[clean(asset?.id),asset]));
  const selectedRows=(selector.matched||[]).filter(row=>clean(row.type)===clean(type)&&byId.has(clean(row.id)));
  const selectedIds=new Set(selectedRows.map(row=>clean(row.id)).filter(Boolean));
  const licenseBlocked=asset=>{
    const value=clean(asset?.license||asset?.policy),lower=value.toLowerCase();
    return !value||/(?:^|[^a-z0-9])nc(?:[^a-z0-9]|$)/i.test(value)||lower.includes('unknown')||lower.includes('출처 불명')||lower.includes('재배포 제한');
  };
  const declaredFor=asset=>{
    const explicit=Array.isArray(asset?.types)?asset.types.map(value=>clean(value).toLowerCase()).filter(Boolean):[];
    const categoryTypes=COMPANY_CATEGORY_TYPES[clean(asset?.category||asset?.family).toUpperCase()]||[];
    return unique([...explicit,...categoryTypes.map(value=>clean(value).toLowerCase()),clean(asset?.type).toLowerCase()].filter(Boolean));
  };
  const normalize=(row,adaptationBaseOnly=false)=>{
    const asset=byId.get(clean(row.id))||row;
    const actorFamily=clean(asset?.family||asset?.category).toUpperCase();
    const masterGlbQa=evaluateCrossPlatform3dMasterGlb({repoRoot,source:asset,family:actorFamily,role:asset?.role||asset?.subfamily||type});
    const crossPlatformMasterSource=asset?.crossPlatformMasterSource===true;
    const objPath=clean(row.path||asset.path);
    const sourceObjQa=/\.obj$/i.test(objPath)?inspectVibeSourceObj({repoRoot,source:{path:objPath,
      objSha256:asset.objSha256,fileSha256:asset.fileSha256}}):null;
    const resolvedPath=crossPlatformMasterSource&&masterGlbQa.pass===true?clean(masterGlbQa.path):clean(row.path||asset.path);
    const actorLineageRequired=masterGlbQa.required===true;
    const editableSourceHash=clean(asset.editableSourceHash||asset.sourceHash||asset.sourceSha256||asset.masterGlbSourceHash||(!actorLineageRequired?(asset.contentHash||asset.sha256):''));
    const nativeArtifactHash=clean(asset.nativeArtifactHash||asset.artifactHash||asset.derivedSha256||(!actorLineageRequired?(asset.contentHash||asset.sha256):''));
    return freeze({
      id:clean(row.id||asset.id),
      path:resolvedPath||null,
      license:clean(row.license||asset.license)||null,
      source:clean(row.source||asset.source)||null,
      sourceUrl:clean(asset.sourceUrl)||null,
      downloaded:asset.downloaded!==false,
      acquiredExternal:Boolean(asset.companyVerified!==true&&asset.sameGameExistingRoblox!==true&&clean(asset.sourceUrl||asset.externalSourceUrl||asset.acquiredFrom)),
      acquisitionOrigin:asset.companyVerified===true?'COMPANY_INTERNAL':asset.sameGameExistingRoblox===true?'SAME_GAME':clean(asset.sourceUrl||asset.externalSourceUrl||asset.acquiredFrom)?'EXTERNAL_ACQUIRED':'REPOSITORY_INTERNAL',
      animated:adaptationBaseOnly?false:row.animated===true,
      motionMode:adaptationBaseOnly?null:clean(row.motionMode)||null,
      motionStates:freezeList(unique([...(Array.isArray(asset.states)?asset.states:[]),...(Array.isArray(asset.animations)?asset.animations:[])].filter(value=>typeof value==='string').map(value=>clean(value).toLowerCase()))),
      rigType:clean(asset.rigType)||null,
      sourceTier:sourceTierFor(asset),
      companyVerified:asset.companyVerified===true,
      sameGameExistingRoblox:asset.sameGameExistingRoblox===true,
      robloxAssetId:clean(asset.robloxAssetId)||null,
      sourceHash:editableSourceHash||null,
      editableSourceHash:editableSourceHash||null,
      artifactHash:nativeArtifactHash||null,
      nativeArtifactHash:nativeArtifactHash||null,
      sourceFiles:freezeList(unique(Array.isArray(asset.sourceFiles)?asset.sourceFiles:[])),
      nativeArtifacts:freezeList(unique(Array.isArray(asset.nativeArtifacts)?asset.nativeArtifacts:[])),
      fileRoles:freeze(Object.fromEntries(Object.entries(asset?.fileRoles||{}).map(([role,files])=>[role,freezeList(files)]))),
      tags:freezeList(unique([...(Array.isArray(asset.tags)?asset.tags:[]),clean(asset.family),clean(asset.category),clean(asset.subfamily)].map(clean).filter(Boolean))),
      family:clean(asset.family||asset.category)||null,
      subfamily:clean(asset.subfamily)||null,
      platformVariants:freeze(asset.platformVariants&&typeof asset.platformVariants==='object'?asset.platformVariants:{}),
      productionVerified:asset.productionVerified===true||asset.verifiedCompanyReusable===true,
      retargetable:asset.retargetable===true,
      studioMotionCandidate:asset.studioMotionCandidate===true,
      creatureFamily:clean(asset.creatureFamily)||null,
      compatibleMotionSourceIds:freezeList(asset.compatibleMotionSourceIds||[]),
      masterGlb:clean(asset.masterGlb||asset.meshArtifact||masterGlbQa.path)||null,
      masterGlbHash:clean(asset.masterGlbHash||asset.masterGlbSha256||masterGlbQa.sourceHash)||null,
      masterGlbStaticQaPass:masterGlbQa.required?masterGlbQa.pass:null,
      masterGlbQaAuthority:masterGlbQa.required?'tools/vibe2-asset-production-plan.mjs#evaluateCrossPlatform3dMasterGlb':null,
      masterGlbBlockers:freezeList(masterGlbQa.blockers||[]),
      sourceObjQa:sourceObjQa?freeze({status:sourceObjQa.status,path:sourceObjQa.path,fileSha256:sourceObjQa.fileSha256||null,
        vertexCount:sourceObjQa.vertexCount||0,triangleCount:sourceObjQa.triangleCount||0,
        nondegenerateTriangleCount:sourceObjQa.nondegenerateTriangleCount||0,
        materialCount:sourceObjQa.materialCount||0,issues:freezeList(sourceObjQa.issues||[]),warnings:freezeList(sourceObjQa.warnings||[]),
        runtimeVerified:false}):null,
      crossPlatformMasterSource,
      adaptationBaseOnly,
      finalUseStillRequiresOriginalSelectorContract:adaptationBaseOnly,
      targetCompatible:true
    });
  };

  const selectedMasterBases=selectedRows
    .filter(row=>{
      const asset=byId.get(clean(row.id))||row;
      return asset?.crossPlatformMasterSource===true&&assetTargetCompatible(asset,target);
    })
    .map(row=>normalize(row,true));

  const finalCandidates=selectedRows
    .filter(row=>assetTargetCompatible(byId.get(clean(row.id))||row,target))
    .filter(row=>{
      const asset=byId.get(clean(row.id))||row;
      return asset?.crossPlatformMasterSource!==true&&asset.referenceOnly!==true&&!/_REFERENCE(?:_ONLY)?$/.test(clean(asset.platform).toUpperCase());
    })
    .map(row=>normalize(row,false));

  const authoringBases=assets
    .filter(asset=>!selectedIds.has(clean(asset.id)))
    .filter(asset=>declaredFor(asset).includes(clean(type).toLowerCase()))
    .filter(asset=>!licenseBlocked(asset)&&!internalAssetHardBlockReason(asset))
    .filter(asset=>assetTargetCompatible(asset,target))
    .filter(asset=>asset?.crossPlatformMasterSource===true||(asset.referenceOnly!==true&&!/_REFERENCE(?:_ONLY)?$/.test(clean(asset.platform).toUpperCase())))
    .map(asset=>normalize(asset,true));

  const deduped=new Map();
  for(const row of [...selectedMasterBases,...finalCandidates,...authoringBases])if(row.id&&!deduped.has(row.id))deduped.set(row.id,row);
  return freezeList([...deduped.values()]);
}
const BASE_MATERIAL_FAMILIES_BY_ASSET_TYPE=Object.freeze({
  character:['CHARACTER'],
  enemy:['CREATURE'],
  boss:['CREATURE'],
  background:['ENVIRONMENT','BUILDING'],
  item:['WEAPON','PROP'],
  prop:['PROP','ENVIRONMENT','BUILDING'],
  effect:['VFX','SKILL'],
  ui:['UI'],
  audio:['AUDIO'],
  animation:['MOTION']
});
const UNIVERSAL_ASSET_FAMILIES=Object.freeze([
  'CHARACTER','CREATURE','BUILDING','ENVIRONMENT','WEAPON','SKILL',
  'MATERIAL','AUDIO','VFX','UI','MOTION','PROP'
]);
// Vibe F0/BUILD_UP 자산군 최적화는 기존 선택/실소비자/QA 책임 단계의 작업 계약이다.
// 선언만으로 파일 편집·네이티브 업로드·모바일 FPS 통과로 승격하지 않는다.
const VIBE_ASSET_FAMILY_OPTIMIZATION_AXES=Object.freeze({
  CHARACTER:['EXISTING_RIG_AND_SKINNING','SHARED_MATERIALS','DISTANCE_BASED_ANIMATION_LOD','MOBILE_DRAW_AND_MEMORY'],
  CREATURE:['SPECIES_CORRECT_RIG','MOTION_60_AND_TIER_PATTERN_BIND','NEAR_MID_FAR_LOD','MULTI_ENEMY_FRAME_COST'],
  BUILDING:['REUSE_MODULAR_NATIVE_MESH','SHARED_MATERIAL_BATCHING','STATIC_COLLISION_AND_OCCLUSION','STREAMING_DISTANCE'],
  ENVIRONMENT:['EXISTING_TERRAIN_AND_PROP_REUSE','MESH_AND_TEXTURE_LOD','REGION_STREAMING','MOBILE_FRAME_MEMORY'],
  WEAPON:['APPROVED_MESH_AND_GRIP_SOCKET','SHARED_MATERIALS','CLIP_COMPATIBILITY','VISIBLE_HIT_TIMING'],
  SKILL:['REUSE_EXISTING_SKILL_EFFECTS','BOUNDED_RUNTIME_INSTANCES','MOBILE_VFX_COST','KEEP_GAMEPLAY_CONTACT'],
  MATERIAL:['DEDUP_COMPATIBLE_MATERIALS','PRESERVE_SOURCE_AND_STYLE','TEXTURE_MEMORY_BUDGET','NATIVE_SHADER_VALIDATION'],
  AUDIO:['REUSE_APPROVED_CUES','STREAM_AND_LIFETIME','VOICE_COUNT_BUDGET','AUDIO_TIMING'],
  VFX:['POOL_AND_RELEASE_INSTANCES','DISTANCE_AND_MOBILE_BUDGET','NO_HIT_WITHOUT_CONFIRMED_EVENT','SHADER_AND_PARTICLE_COST'],
  UI:['REUSE_EXISTING_WIDGETS','TEXTURE_ATLAS_WHEN_COMPATIBLE','MOBILE_SAFE_AREA_AND_INPUT','RENDER_AND_LAYOUT_COST'],
  MOTION:['REUSE_APPROVED_NATIVE_CLIPS','RIG_JOINT_CACHE','DISTANCE_BASED_UPDATES','FOOT_AND_CONTACT_CONTINUITY'],
  PROP:['REUSE_APPROVED_MESH_VARIANTS','SHARED_MATERIALS','COLLISION_AND_TOUCH_QUERY_COST','INSTANCE_LOD_AND_STREAMING']
});
export function buildVibeFamilyAssetOptimizationHandoff({
  gameId='',target='',automaticBindingWork={},dynamicLibrary={}
}={}){
  const platform=clean(target).toLowerCase();
  const active=Boolean(clean(gameId))&&['roblox','unity','web'].includes(platform)
    &&automaticBindingWork?.enabled===true;
  const allTargets=Array.isArray(automaticBindingWork?.targets)?automaticBindingWork.targets:[];
  const familyTasks=UNIVERSAL_ASSET_FAMILIES.map(family=>{
    const bound=allTargets.filter(row=>clean(row?.family).toUpperCase()===family);
    const candidates=dynamicLibrary?.familyCandidates?.[family]||[];
    const unavailable=bound.filter(row=>!['NATIVE_SOURCE_BINDING_REQUIRED','SOURCE_BOUND_RUNTIME_QA_REQUIRED'].includes(row.status));
    const ready=bound.filter(row=>['NATIVE_SOURCE_BINDING_REQUIRED','SOURCE_BOUND_RUNTIME_QA_REQUIRED'].includes(row.status));
    const status=!active?'INACTIVE_GAME_OR_TARGET'
      :!bound.length?'NO_DECLARED_GAME_ASSET_REQUIREMENT'
      :unavailable.length?'BLOCKED_SOURCE_LICENSE_OR_RIG_REQUIRES_REPAIR'
      :'QUEUED_EXISTING_GAME_ASSET_WORKER_UNVERIFIED';
    return freeze({
      family,status,requested:bound.length>0,
      selectionCount:bound.length,eligibleForBindingCount:ready.length,
      candidateCount:Array.isArray(candidates)?candidates.length:0,
      selectedAssetIds:freezeList([...new Set(bound.map(row=>clean(row.assetId)).filter(Boolean))]),
      missingSourceOrBinding:freezeList(unavailable.map(row=>freeze({
        requirementId:row.requirementId||null,assetId:row.assetId||null,
        blocker:row.status,repairOwner:row.repairOwner||'EXISTING_ASSET_DEVELOPMENT'
      }))),
      optimizationAxes:VIBE_ASSET_FAMILY_OPTIMIZATION_AXES[family],
      executionOrder:freezeList([
        'RESOLVE_LATEST_COMPATIBLE_VERIFIED_LIBRARY_AND_SOURCE_HASH',
        'REUSE_EXISTING_GAME_BINDING_OR_CREATE_APPROVED_NATIVE_DERIVATIVE',
        'OPTIMIZE_IN_SAME_RESPONSIBLE_GAME_ASSET_MODULE',
        'APPLY_TO_REAL_GAME_CONSUMER_WITHOUT_RULE_OR_SAVE_CHANGE',
        'MEASURE_ACTUAL_SAME_REVISION_MOBILE_FRAME_MEMORY_LOAD_AND_FAMILY_REGRESSION',
        'RESTORE_LAST_VERIFIED_CHECKPOINT_AND_REPAIR_SAME_SOURCE_ON_FAILURE'
      ]),
      evidenceRequired:freezeList([
        'EXACT_GAME_AND_SOURCE_REVISION','LICENSE_SOURCE_HASH_AND_TARGET_PLATFORM_RIGHTS',
        'ACTUAL_NATIVE_ASSET_AND_GAME_CONSUMER_BINDING',
        'BASELINE_AND_AFTER_DEVICE_FRAME_MEMORY_LOADING_MEASUREMENTS',
        'FAMILY_SPECIFIC_VISUAL_INPUT_AND_GAMEPLAY_REGRESSION',
        'INDEPENDENT_EXISTING_F0_F9_RELEASE_GATE'
      ]),
      optimizationPerformed:false,appliedToRuntime:false,runtimeVerified:false,
      gameplayAuthority:false,sourceWritePerformed:false,
      repairOwner:'EXISTING_GAME_SOURCE_WORKER',
      recovery:'EXISTING_F0_F9_CHECKPOINT_RESTORE_AND_RESPONSIBLE_SOURCE_RETRY'
    });
  });
  const pending=familyTasks.filter(row=>row.requested&&row.status!=='QUEUED_EXISTING_GAME_ASSET_WORKER_UNVERIFIED');
  return freeze({
    version:1,gameId:clean(gameId)||null,target:platform,
    enabled:active,trigger:'F0_AND_EVERY_EXISTING_BUILD_UP',
    familyTasks:freezeList(familyTasks),familyCount:12,
    requestedFamilyCount:familyTasks.filter(row=>row.requested).length,
    blockedFamilyCount:pending.length,
    alreadyRuntimeVerifiedCount:0,
    selectionFingerprint:clean(dynamicLibrary?.fingerprint)||null,
    noNewWorkerQueue:true,noShadowPipeline:true,
    onlyCurrentGame:true,unrequestedFamiliesNotInvented:true,
    existingOwnerAuthorizedNativePublicationRequired:true,
    independentPostDeployEvidenceRequired:true,
    runtimeVerified:false,
    sourceOfTruth:'EXISTING_GRAPHICS_PRODUCTION_ASSET_BINDING_AND_F0_F9'
  });
}
// 원본 위치는 변경하지 않고 자산군·세부군·이름·고유 ID 순으로 선택 후보만 정렬한다.
function compareStandardLibraryAssets(left={},right={}){
  const rank=row=>{
    const index=UNIVERSAL_ASSET_FAMILIES.indexOf(clean(row?.family||row?.category).toUpperCase());
    return index<0?UNIVERSAL_ASSET_FAMILIES.length:index;
  };
  return rank(left)-rank(right)
    ||clean(left.subfamily).localeCompare(clean(right.subfamily),'ko')
    ||clean(left.title||left.name).localeCompare(clean(right.title||right.name),'ko')
    ||clean(left.id||left.assetId).localeCompare(clean(right.id||right.assetId),'en');
}
function stableMaterialSeed(value=''){
  let hash=2166136261;
  for(const ch of clean(value)){hash^=ch.charCodeAt(0);hash=Math.imul(hash,16777619);}
  return hash>>>0;
}
function stableMaterialAtoms(values=[],key=''){
  const rows=unique(values);
  if(!rows.length)return freezeList([]);
  const start=stableMaterialSeed(key)%rows.length,out=[];
  for(let i=0;i<rows.length;i++)out.push(rows[(start+i)%rows.length]);
  return freezeList(out);
}
function internalAssetHardBlockReason(asset={}){
  const status=clean(asset?.status).toUpperCase();
  const license=clean(asset?.license).toUpperCase();
  if(asset?.corruptSource===true)return'CORRUPT_SOURCE';
  if(asset?.internalUseAllowed===false)return'EXPLICIT_INTERNAL_USE_FORBIDDEN';
  if(asset?.securityBlocked===true||asset?.quarantined===true)return'SECURITY_BLOCKED';
  if(/SECURITY_BLOCKED|QUARANTINED/.test(status))return'SECURITY_BLOCKED';
  if(/CORRUPT|BROKEN_SOURCE/.test(status))return'CORRUPT_SOURCE';
  if(/EXPLICIT_INTERNAL_USE_FORBIDDEN|USE_FORBIDDEN/.test(status))return'EXPLICIT_INTERNAL_USE_FORBIDDEN';
  if(/NON.?COMMERCIAL|\bNC\b|FORBIDDEN|NO_DERIVATIVES/.test(license))return'LICENSE_FORBIDDEN';
  if(!license||/UNKNOWN|UNVERIFIED|출처 불명/.test(license))return'LICENSE_METADATA_MISSING';
  // Rule 5: selection/retarget/material/source-reuse must never revive authored,
  // permissively licensed or practice-only game content on any platform.
  if(asset?.practiceOnly===true||asset?.practiceArtifact===true||asset?.authority==='PRACTICE_ONLY')return'PRACTICE_ASSET_FORBIDDEN';
  if(!/^(?:CC0(?:-1\.0)?|CC0 1\.0 UNIVERSAL)$/.test(license))return'CC0_ORIGINAL_LICENSE_REQUIRED';
  const family=clean(asset?.family||asset?.category).toUpperCase();
  if(['CHARACTER','CREATURE','BUILDING','ENVIRONMENT','WEAPON','PROP','WORLD_OBJECT','TERRAIN'].includes(family)){
    const models=[asset?.path,asset?.masterGlb,asset?.meshArtifact,asset?.masterSourcePath,
      ...(asset?.nativeArtifacts||[]),...(asset?.sourceFiles||[]),...(asset?.fileRoles?.models||[])];
    if(!models.some(file=>/\.(?:glb|gltf|fbx|obj|mesh|prefab)$/i.test(clean(file))))
      return'SPATIAL_3D_SOURCE_REQUIRED';
  }
  return'';
}
function internalAssetPlatformApplicationMode(asset={},target=''){
  const resolved=clean(target).toUpperCase();
  const platform=clean(asset?.platform).toUpperCase();
  const targets=unique([...(asset?.targetPlatforms||[]),...(asset?.platforms||[])].map(value=>clean(value).toUpperCase()));
  const variants=Object.keys(asset?.platformVariants&&typeof asset.platformVariants==='object'?asset.platformVariants:{}).map(value=>clean(value).toUpperCase());
  if(platform===resolved||targets.includes(resolved)||variants.includes(resolved))return'USE_AS_IS';
  if(/^SHARED_/.test(platform)||platform==='SHARED'||(!platform&&targets.length===0&&variants.length===0))return'STYLE_ADAPT';
  if(['ROBLOX','UNITY','WEB'].includes(resolved))return'NATIVE_REAUTHOR_BASE';
  return'NOT_SUPPORTED';
}
// All 12 existing library families can derive a small, role-matched CC0 variant.
// This is a native asset handoff, NOT proof that a binary was modified or game-linked.
const CC0_LIGHT_ADAPTATION_BY_FAMILY=Object.freeze({
  CHARACTER:['RIG_OR_RETARGET_EXISTING_MOTION','PROPORTION_AND_EQUIPMENT_FIT','MATERIAL_STYLE_MATCH'],
  CREATURE:['SPECIES_SILHOUETTE_AND_SCALE','EXISTING_RIG_MOTION_BIND','MATERIAL_STYLE_MATCH'],
  BUILDING:['SCALE_DOOR_SOCKET_ALIGNMENT','MATERIAL_STYLE_MATCH','COLLISION_AND_NAVMESH_RECHECK'],
  ENVIRONMENT:['SCALE_AND_ORIENTATION','MATERIAL_AND_LIGHTING_STYLE_MATCH','LOD_AND_MOBILE_BUDGET'],
  WEAPON:['GRIP_SOCKET_ALIGNMENT','MATERIAL_STYLE_MATCH','HIT_FEEDBACK_VISUAL_ONLY'],
  SKILL:['EFFECT_TIMING_ALIGNMENT','COLOR_AND_INTENSITY_STYLE_MATCH','MOBILE_EFFECT_BUDGET'],
  MATERIAL:['TILING_AND_UV_ALIGNMENT','PALETTE_AND_ROUGHNESS_MATCH','PLATFORM_SHADER_CONVERSION'],
  AUDIO:['GAIN_AND_TRIM_NONDESTRUCTIVE','LOOP_CROSSFADE_WHEN_APPLICABLE','PLATFORM_ENCODING_AND_LEVEL_CHECK'],
  VFX:['SCALE_AND_TIMING','PALETTE_AND_LAYER_MATCH','MOBILE_PARTICLE_BUDGET'],
  UI:['SIZE_AND_SAFE_AREA','COLOR_AND_TYPOGRAPHY_MATCH','TOUCH_HIT_TARGET_CHECK'],
  MOTION:['RIG_RETARGETING_WHEN_COMPATIBLE','TIMING_AND_FOOT_CONTACT','TRANSITION_CONTINUITY'],
  PROP:['SCALE_AND_SOCKET_ALIGNMENT','MATERIAL_STYLE_MATCH','COLLISION_AND_INTERACTION_VISUAL_CHECK']
});
function cc0LightAdaptationFor(asset={},family='',applicationMode='',target='',sourcePath='',sourceHash=''){
  const sha=/^[a-f0-9]{64}$/i.test(clean(sourceHash));
  const isSource=Boolean(clean(sourcePath));
  const rightsUrl=clean(asset?.licenseEvidenceUrl||asset?.licenseSourceUrl||asset?.licenseEvidence);
  const sourceUrl=clean(asset?.sourceUrl||asset?.originalSourceUrl);
  const sourceState=!isSource?'SOURCE_PATH_MISSING':!sha?'SOURCE_SHA256_REVERIFY_REQUIRED'
    :!rightsUrl||!sourceUrl?'RIGHTS_EVIDENCE_REVERIFY_REQUIRED':'DERIVATIVE_INPUT_CANDIDATE';
  return freeze({
    eligibleCC0Original:true,
    licensedModificationAllowed:true,
    sourceOriginalImmutable:true,
    sourcePath:isSource?clean(sourcePath):null,
    sourceHash:sha?clean(sourceHash):null,
    sourceState,
    transforms:freezeList(CC0_LIGHT_ADAPTATION_BY_FAMILY[family]||[]),
    styleSpecificSelectionRequired:true,
    existingGameSystemCompatibilityRequired:true,
    actualSourceBytesSha256Required:true,
    targetPlatform:clean(target).toUpperCase(),
    nativePlatformReauthoringRequired:applicationMode==='NATIVE_REAUTHOR_BASE',
    gameSourceBindingAndRuntimeQaRequired:true,
    realDerivedFileCreated:false,
    gameBindingVerified:false,
    productionVerified:false,
    gameApplied:false,
    changeMustBeRealNotMetadataOnly:true,
    unverifiedAssetsNeverCountAsFinished:true
  });
}
export function buildAllGameDynamicLibraryBindingPlan({companyRegistry={},target='',gameId='',baseMaterialLoadout={}}={}){
  const resolved=clean(target).toLowerCase();
  const required=['roblox','unity','web'].includes(resolved);
  const assets=Array.isArray(companyRegistry?.assets)?companyRegistry.assets:[];
  const familySet=new Set(UNIVERSAL_ASSET_FAMILIES);
  const familyCandidates=Object.fromEntries(UNIVERSAL_ASSET_FAMILIES.map(family=>[family,[]]));
  const evaluated=[];
  let hardBlockedCount=0,classifiableCount=0,compatibleCandidateCount=0;
  for(const asset of [...assets].sort(compareStandardLibraryAssets)){
    const family=clean(asset?.family||asset?.category).toUpperCase();
    const hardBlockReason=internalAssetHardBlockReason(asset);
    const applicationMode=internalAssetPlatformApplicationMode(asset,resolved);
    const familyClassified=familySet.has(family);
    if(familyClassified)classifiableCount+=1;
    if(hardBlockReason)hardBlockedCount+=1;
    const compatible=familyClassified&&!hardBlockReason&&applicationMode!=='NOT_SUPPORTED';
    if(compatible){
      compatibleCandidateCount+=1;
      // 플랫폼 파생 경로와 원본 해시를 함께 전달한다. 선택표에서 실제 모델 경로를 잃지 않는다.
      const variants=asset?.platformVariants&&typeof asset.platformVariants==='object'?asset.platformVariants:{};
      const nativeVariant=Object.entries(variants).find(([platform])=>clean(platform).toLowerCase()===resolved)?.[1]||{};
      const masterSourcePath=clean(asset?.masterGlb||asset?.meshArtifact||asset?.masterSourcePath);
      const row=freeze({
        assetId:clean(asset?.id),
        family,
        sourcePackId:clean(asset?.packId)||null,
        subfamily:clean(asset?.subfamily)||null,
        role:clean(asset?.role)||null,
        platform:clean(asset?.platform)||null,
        applicationMode,
        status:clean(asset?.status)||null,
        license:clean(asset?.license)||null,
        path:clean(nativeVariant.path||asset?.path||masterSourcePath)||null,
        masterSourcePath:masterSourcePath||null,
        sourceHash:clean(asset?.editableSourceHash||asset?.sourceHash||asset?.sourceSha256||asset?.masterGlbHash||asset?.masterGlbSha256)||null,
        artifactHash:clean(nativeVariant.artifactSha256||asset?.nativeArtifactHash||asset?.artifactHash)||null,
        sourceFiles:freezeList(unique([...(asset?.sourceFiles||[]),masterSourcePath].filter(Boolean))),
        nativeArtifacts:freezeList(unique([...(asset?.nativeArtifacts||[]),clean(nativeVariant.path)].filter(Boolean))),
        platformVariants:freeze(variants),
        fileRoles:freeze(Object.fromEntries(Object.entries(asset?.fileRoles||{}).map(([role,files])=>[role,freezeList(files)]))),
        companyCommonBase:asset?.companyCommonBase===true,
        verifiedCompanyReusable:asset?.verifiedCompanyReusable===true,
        cc0LightAdaptation:cc0LightAdaptationFor(
          asset,family,applicationMode,resolved,
          clean(asset?.masterGlb||asset?.meshArtifact||asset?.masterSourcePath||asset?.path),
          clean(asset?.editableSourceHash||asset?.sourceHash||asset?.sourceSha256||asset?.masterGlbHash||asset?.masterGlbSha256)
        ),
        roleCompatibility:'EVALUATE_AGAINST_EXISTING_GAME_SYSTEM',
        gameplayAuthority:false
      });
      familyCandidates[family].push(row);
    }
    evaluated.push(freeze({
      assetId:clean(asset?.id)||null,
      family:familyClassified?family:null,
      familyClassified,
      hardBlockReason:hardBlockReason||null,
      applicationMode,
      eligibleForRoleEvaluation:compatible
    }));
  }
  const baseMaterialFamilies=Object.fromEntries(UNIVERSAL_ASSET_FAMILIES.map(family=>[
    family,freezeList(baseMaterialLoadout?.families?.[family]||[])
  ]));
  const baseMaterialAtomCount=Object.values(baseMaterialFamilies).reduce((sum,rows)=>sum+rows.length,0);
  const candidateCountsByFamily=Object.fromEntries(UNIVERSAL_ASSET_FAMILIES.map(family=>[family,familyCandidates[family].length]));
  const fingerprint=crypto.createHash('sha256').update(JSON.stringify({
    version:3,gameId:clean(gameId),target:resolved,libraryVersion:Number(companyRegistry?.version||0),
    baseMaterialFamilies:Object.fromEntries(Object.entries(baseMaterialFamilies).map(([family,rows])=>[family,[...rows].sort()])),
    candidates:Object.fromEntries(UNIVERSAL_ASSET_FAMILIES.map(family=>[
      family,familyCandidates[family].map(row=>[row.assetId,row.sourcePackId,row.applicationMode,row.path,[...row.sourceFiles],[...row.nativeArtifacts],row.fileRoles,row.masterSourcePath,row.sourceHash,row.artifactHash,row.platformVariants,row.cc0LightAdaptation]).sort((a,b)=>String(a[0]).localeCompare(String(b[0])))
    ]))
  })).digest('hex');
  return freeze({
    version:3,
    required,
    authority:'company-learning/platform-release-roadmap.json#livingMotionVisualQualityContract.allGameDynamicInternalAssetBindingContract',
    gameId:clean(gameId)||null,
    target:resolved||null,
    libraryOrder:freezeList(UNIVERSAL_ASSET_FAMILIES),
    librarySortKeys:freezeList(['FAMILY_ORDER','SUBFAMILY','TITLE_KO','ASSET_ID']),
    allCompatibleGamesEligible:true,
    sourcePackIdIsLineageOnly:true,
    intendedConsumerIdsDoNotRestrictEligibility:true,
    platformOrder:freezeList(['ROBLOX','UNITY','WEB']),
    libraryVersion:Number(companyRegistry?.version||0),
    registryAssetCount:assets.length,
    evaluatedAssetCount:evaluated.length,
    familyClassifiedAssetCount:classifiableCount,
    unclassifiedAssetCount:Math.max(0,assets.length-classifiableCount),
    hardBlockedAssetCount:hardBlockedCount,
    compatibleCandidateCount,
    candidateCountsByFamily:freeze(candidateCountsByFamily),
    allRegistryAssetsScanned:evaluated.length===assets.length,
    allTwelveFamiliesEvaluated:UNIVERSAL_ASSET_FAMILIES.every(family=>Object.hasOwn(familyCandidates,family)),
    noArtificialAssetCountCap:true,
    noArtificialFamilyCountCap:true,
    internalRegisteredAssetsOnly:true,
    spatialFamiliesRequire3dGeometrySource:true,
    crossGameAndGenreReuseUnrestricted:true,
    crossPlatformReuseRequiresNativeReauthoring:true,
    verifiedCC0OriginalsCanBeNonDestructivelyAdapted:true,
    allLibraryFamiliesLightAdaptationCovered:true,
    cc0LightAdaptationFamilies:freezeList(Object.keys(CC0_LIGHT_ADAPTATION_BY_FAMILY)),
    actualDerivedBytesAndGameRuntimeBindingMandatory:true,
    auditScoreIsUsageGate:false,
    lowScoreCompatibleAssetUseAllowed:true,
    baseMaterialAtomCount,
    baseMaterialFamilies:freeze(baseMaterialFamilies),
    baseMaterialAllCompatibleAtomsSelected:UNIVERSAL_ASSET_FAMILIES.every(family=>
      (baseMaterialFamilies[family]||[]).length===(companyRegistry?.baseMaterialLibrary?.families?.[family]||[]).length
    ),
    familyCandidates:freeze(Object.fromEntries(UNIVERSAL_ASSET_FAMILIES.map(family=>[family,freezeList(familyCandidates[family])]))),
    evaluatedAssets:freezeList(evaluated),
    fingerprint,
    dynamicSynchronization:freeze({
      everyBuildUpReevaluatesCurrentLibrary:true,
      exactLibraryVersionAndSelectionFingerprintRequired:true,
      sourceUsageFingerprintRequired:true,
      detailContextRotationIsNotEligibilityRotation:true,
      allCompatibleCandidatesRemainEligibleInSameBuildUp:true,
      staleBindingInvalidatesCandidate:true
    }),
    application:freeze({
      existingSystemRequiresAppliedBinding:true,
      absentSystemAllowsEvidenceBackedNotApplicable:true,
      markerConfigManifestOnlyCannotPass:true,
      primitivePlainFallbackCannotPass:true,
      directCrossPlatformBinaryReuseForbidden:true,
      platformNativeAdaptationRequired:true,
      cc0OriginalsCanBeLightlyAdaptedAfterRightsAndSourceVerification:true,
      derivativeNeverModifiesOriginal:true,
      adaptationIsNotSuccessfulUntilRealGameSourceAndRuntimeBinding:true,
      reuseAndCompositionBeforeNewAuthoring:true
    })
  });
}

function baseMaterialRecipeForRequest(request='',templates=[]){
  const text=clean(request);
  const id=/BOSS|보스/i.test(text)?'BOSS_VARIANT'
    :/ELITE|정예/i.test(text)?'ELITE_VARIANT'
    :/FACTION|세력/i.test(text)?'FACTION_VARIANT'
    :/REGION|지역|BIOME|바이옴/i.test(text)?'REGION_VARIANT'
    :/DAMAGE|파손|부서|손상/i.test(text)?'DAMAGED_VARIANT'
    :/FIRE|ICE|ELECTRIC|POISON|ELEMENT|화염|불|얼음|번개|독|속성/i.test(text)?'ELEMENTAL_VARIANT'
    :/ANCIENT|고대|유적/i.test(text)?'ANCIENT_VARIANT'
    :'NORMAL_VARIANT';
  return freeze((templates||[]).find(row=>clean(row?.id)===id)||{id,mutationStrength:'LIGHT',minimumDistinctAxes:2});
}
function buildComposableBaseMaterialLoadout({companyRegistry={},studioUniversePlan=null,decisions=[],gameId='',target='',request='',robloxProfile={}}={}){
  const configured=companyRegistry?.baseMaterialLibrary?.families||{};
  const productionActive=studioUniversePlan?.baseMaterialRotation?.productionActive||configured;
  const nativeTarget=['roblox','unity','web'].includes(clean(target).toLowerCase());
  const familySet=new Set(nativeTarget?UNIVERSAL_ASSET_FAMILIES:[]);
  for(const row of decisions||[])for(const family of BASE_MATERIAL_FAMILIES_BY_ASSET_TYPE[clean(row?.type).toLowerCase()]||[])familySet.add(family);
  const families={};
  const resolvedTarget=clean(target).toLowerCase();
  const robloxCanonicalSelection=resolvedTarget==='roblox'
    ?buildRobloxStudioAssetBootstrapPlan({gameId,profile:robloxProfile,assetLibrary:companyRegistry})
    :null;
  for(const family of familySet){
    if(robloxCanonicalSelection){
      families[family]=freezeList(robloxCanonicalSelection.families?.[family]||[]);
      continue;
    }
    const values=Array.isArray(productionActive?.[family])&&productionActive[family].length?productionActive[family]:configured?.[family]||[];
    families[family]=stableMaterialAtoms(values,`${gameId}|${['unity','web'].includes(resolvedTarget)?'UNITY_WEB_SHARED':target}|${family}`);
  }
  const recipe=baseMaterialRecipeForRequest(request,companyRegistry?.variantRecipeTemplates||[]);
  const visualScope=/(?:PRESENTATION_PASS|GRAPHICS_PRODUCTION|ASSET_ADAPTATION|graphics?|visual|presentation|asset|model|environment|background|terrain|material|lighting|animation|motion|vfx|effect|particle|ui|hud|그래픽|비주얼|연출|에셋|모델|환경|배경|지형|재질|조명|애니|모션|이펙트|효과|파티클|외형|실루엣|스타일)/i.test(clean(request));
  const selectedAtomCount=Object.values(families).reduce((n,rows)=>n+rows.length,0);
  const missingFamilies=UNIVERSAL_ASSET_FAMILIES.filter(family=>nativeTarget&&!(families[family]||[]).length);
  const libraryVersion=Number(companyRegistry?.version||0);
  const selectionFingerprint=robloxCanonicalSelection?.selectionFingerprint||crypto.createHash('sha256').update(JSON.stringify({
    gameId,libraryVersion,platform:resolvedTarget==='unity'||resolvedTarget==='web'?'UNITY_WEB_SHARED':resolvedTarget,
    families:Object.fromEntries(Object.entries(families).sort(([a],[b])=>a.localeCompare(b)).map(([family,atoms])=>[family,[...atoms].sort()]))
  })).digest('hex');
  return freeze({
    status:selectedAtomCount&&missingFamilies.length===0?'READY':selectedAtomCount?'PARTIAL_FAMILY_COVERAGE':'NO_COMPATIBLE_ATOMS',
    source:'company-asset-library.json#baseMaterialLibrary',
    atomState:clean(companyRegistry?.baseMaterialLibrary?.status)||null,
    selectedAtomCount,
    libraryVersion,
    selectionFingerprint,
    allActiveCompatibleAtomsEligible:true,
    artificialAtomCountCap:false,
    families:freeze(Object.fromEntries(Object.entries(families).map(([family,rows])=>[family,freezeList(rows)]))),
    universalAssetFirst:freeze({
      required:nativeTarget,
      families:UNIVERSAL_ASSET_FAMILIES,
      evaluatedFamilies:freezeList([...familySet]),
      missingFamilies:freezeList(missingFamilies),
      allFamiliesEvaluated:!nativeTarget||UNIVERSAL_ASSET_FAMILIES.every(family=>familySet.has(family)),
      allFamiliesSelectable:missingFamilies.length===0,
      applicableFamilyActualBindingRequired:nativeTarget,
      familyResultRequired:'APPLIED_OR_EXPLICIT_NOT_APPLICABLE',
      notApplicableRequiresSystemAbsenceEvidence:true,
      primitiveOnlyUpgradeForbidden:true,
      markerOnlyApplicationForbidden:true
    }),
    recipe,
    gameSpecificStableSelection:true,
    colorOnlyVariantForbidden:companyRegistry?.baseMaterialLibrary?.combinationRules?.colorOnlyVariantDoesNotCount===true,
    runtimeVerificationRequired:companyRegistry?.baseMaterialLibrary?.combinationRules?.actualRuntimeQaRequiredBeforeVerifiedPromotion===true,
    selectionAuthority:clean(target).toLowerCase()==='roblox'?'company-development-roblox-bootstrap.mjs#buildRobloxStudioAssetBootstrapPlan':'vibe2-asset-production-plan',
    robloxSelectionFingerprint:robloxCanonicalSelection?.selectionFingerprint||null,
    robloxSelectionLibraryVersion:Number(robloxCanonicalSelection?.libraryVersion||0)||null,
    robloxSelectionExactMatch:clean(target).toLowerCase()!=='roblox'||UNIVERSAL_ASSET_FAMILIES.every(family=>
      JSON.stringify(families[family]||[])===JSON.stringify(robloxCanonicalSelection?.families?.[family]||[])
    ),
    robloxSelectionHandoff:freeze({
      selectionRequired:clean(target).toLowerCase()==='roblox',
      handoffRequired:clean(target).toLowerCase()==='roblox'&&selectedAtomCount>0,
      plannerSourceMutationForbidden:true,
      downstreamApplicationOwner:'VIBE2_VIBE3_GAME_SOURCE_IMPLEMENTATION',
      downstreamApplicationRequired:clean(target).toLowerCase()==='roblox'&&selectedAtomCount>0,
      bindingVersion:2,
      requiredSourceMarker:'STUDIO_ASSET_BINDING_VERSION',
      postApplicationVerificationRequired:true,
      actualNativeBindingRequired:true,
      allTwelveFamiliesEvaluated:true,
      familyResultRequired:'APPLIED_OR_EXPLICIT_NOT_APPLICABLE',
      markerOnlyApplicationForbidden:true,
      preserveGameplayAuthority:true,
      visualScopeDetected:visualScope
    })
  });
}
function web3dActorRequested(task={},type=''){
  if(!isCrossPlatform3dActorType(type)&&!GENERIC_NATIVE_DCC_TYPES.includes(clean(type).toLowerCase()))return false;
  if(task?.masterGlbRequired===true||task?.final3dActor===true||task?.web3dActor===true||task?.assetAuthoring?.masterGlbRequired===true)return true;
  const dimension=clean(
    task?.minimumFinalGameplayDimension
    ||task?.minimumSpatialPresentation?.minimumFinalGameplayDimension
    ||task?.assetDimension
    ||task?.presentationDimension
  ).toUpperCase();
  if(['3D','THREE_D','FULL_3D'].includes(dimension))return true;
  const raw=[
    clean(task?.goal),clean(task?.request),
    ...(Array.isArray(task?.acceptanceCriteria)?task.acceptanceCriteria.map(clean):[])
  ].filter(Boolean).join(' ');
  const actor='(?:character|player|hero|npc|companion|ally|villager|merchant|quest[ _-]?giver|guard|worker|enemy|monster|creature|elite|boss|prop|environment|background|weapon|item|rock|소품|배경|환경|무기|바위|캐릭터|플레이어|주인공|npc|동료|주민|상인|퀘스트|경비|적|몬스터|크리처|엘리트|보스)';
  const threeD='(?:\\b3d\\b|3차원|glb|gltf|skinned|rigged|armature|webgl|three\\.?js)';
  return new RegExp(threeD+'[\\s\\S]{0,120}'+actor+'|'+actor+'[\\s\\S]{0,120}'+threeD,'i').test(raw);
}
function directAuthoringFor(target='',type='',task={}){
  const resolvedTarget=clean(target).toLowerCase();
  const actor=isCrossPlatform3dActorType(type)||/animation/i.test(clean(type));
  const dcc=isCrossPlatform3dActorType(type)||/animation|background|environment|item|weapon|prop/i.test(clean(type));
  const audio=/audio|sound|music|bgm|sfx/i.test(clean(type));
  if(resolvedTarget==='web'){
    if(audio) return freezeList(['web-audio-sfx']);
    if(dcc&&web3dActorRequested(task,type)){
      return freezeList([...NATIVE_DCC_AUTHORING,'procedural-javascript-visuals','motion-engine-animation']);
    }
    if(actor) return freezeList(['svg-final-art','canvas-art-and-effects','motion-engine-animation']);
    return WEB_DIRECT_AUTHORING;
  }
  if(resolvedTarget==='unity'){
    if(audio) return freezeList([]);
    return freezeList([...(dcc?NATIVE_DCC_AUTHORING:[]),...UNITY_DIRECT_AUTHORING]);
  }
  if(resolvedTarget==='roblox'){
    if(audio) return freezeList([]);
    return freezeList([...(dcc?NATIVE_DCC_AUTHORING:[]),...ROBLOX_DIRECT_AUTHORING]);
  }
  return freezeList([]);
}

function qualityDnaForType(type=''){
  const kind=normalizeActorType(type);
  const actorFamily=crossPlatform3dActorFamilyForType(kind);
  const profile=kind==='boss'?'HERO_BOSS'
    :actorFamily==='CHARACTER'?'HERO_CHARACTER'
    :actorFamily==='CREATURE'?'FOREGROUND_CREATURE'
    :/background|environment/.test(kind)?'REGION_WORLD'
    :/item|weapon/.test(kind)?'INTERACTIVE_EQUIPMENT'
    :/prop/.test(kind)?'FUNCTIONAL_PROP'
    :/ui/.test(kind)?'INTERFACE'
    :/animation|motion/.test(kind)?'MOTION'
    :'GENERAL_VISUAL';
  const axes=actorFamily==='CHARACTER'
    ?['SILHOUETTE','PROPORTION','ANATOMY','FACE_HANDS_FEET','CLOTHING_EQUIPMENT_FIT','MATERIAL','RIG','SOCKET','ROLE_READABILITY','MOTION','SECONDARY_MOTION','LOD']
    :actorFamily==='CREATURE'
      ?['SPECIES_SILHOUETTE','BODY_PLAN','HEAD_MOUTH_EYES','LIMB_APPENDAGE_STRUCTURE','SURFACE_MATERIAL','RIG','ROLE_READABILITY','ATTACK_CONTACT','LOCOMOTION','HIT_DEATH_MOTION','LOD']
      :/background|environment/.test(kind)
        ?['MACRO_FORM','LANDMARK','ROUTE_READABILITY','STRUCTURAL_DENSITY','VEGETATION','FUNCTIONAL_PROPS','MATERIAL_HISTORY','AMBIENT_MOTION','STREAMING_LOD']
        :/item|weapon|prop/.test(kind)
          ?['PROFILE','PROPORTION','PART_CONSTRUCTION','GRIP_PIVOT','MATERIAL','FASTENERS','CONTACT','WEAR','LOD']
          :/ui/.test(kind)
            ?['INFORMATION_HIERARCHY','SHAPE_LANGUAGE','ICON_SILHOUETTE','TYPOGRAPHY_SPACING','MATERIAL_DEPTH','STATE_VARIANTS','TOUCH_FEEDBACK','SMALL_SIZE_READABILITY']
            :/animation|motion/.test(kind)
              ?['POSE_IDENTITY','WEIGHT_TRANSFER','CONTACT','ROOT_MOTION','TRANSITION','INTERRUPT','SECONDARY_MOTION','REACTION','LOD']
              :['SILHOUETTE','PROPORTION','STRUCTURE','MATERIAL','CONTACT','PLATFORM_PRESENTATION'];
  const hero=['HERO_CHARACTER','HERO_BOSS','INTERACTIVE_EQUIPMENT','INTERFACE'].includes(profile);
  const floors=Object.freeze(Object.fromEntries(axes.map(axis=>[axis,hero?'HERO_GRADE':'GAMEPLAY_READABLE_GRADE'])));
  return freeze({
    version:1,
    profile,
    axes:freezeList(axes),
    minimumFloors:floors,
    detailLod:Object.freeze({
      GAME_CAMERA:'PRIMARY_IDENTITY_AND_FUNCTION_MUST_READ',
      MID_RANGE:'SECONDARY_STRUCTURE_AND_PART_BREAKDOWN_REQUIRED',
      CLOSEUP:'CONSTRUCTION_MATERIAL_AND_IDENTITY_DETAIL_REQUIRED',
      CONTACT:'FUNCTIONAL_CONTACT_JOINT_GRIP_FASTENER_OR_INTERACTION_DETAIL_REQUIRED'
    }),
    donorPolicy:Object.freeze({
      donorMayReplaceOnlyFailedAxes:true,
      donorMustPreserveStyleIdentity:true,
      donorMustPreserveSourceProvenance:true,
      donorCannotOverrideLockedIdentityAnchors:true,
      mixedDonorAssemblyRequiresCompatibility:true
    }),
    evidence:Object.freeze({
      actualRuntimeCaptureRequiredForVisualClosure:true,
      sourceHashRequiredForDerivedRepair:true,
      verificationStatusIsNotVisualQuality:true,
      polygonTextureCountIsNotQuality:true,
      declarationOnlyPassForbidden:true
    }),
    rescue:Object.freeze({
      preservePassingAxes:true,
      repairFailedAxesOnly:true,
      fullReauthorOnlyAfterTargetedRepairFails:true,
      randomDetailInflationForbidden:true
    })
  });
}

function assetApplyFirstCandidate(asset={},target='',binding={}){
  const platform=clean(target).toLowerCase();
  const variant=asset?.platformVariants?.[platform.toUpperCase()]||asset?.platformVariants?.[platform]||null;
  const sameGame=asset.sameGameExistingRoblox===true&&platform==='roblox';
  const requestedType=normalizeActorType(binding?.type);
  const masterGlbRequired=isCrossPlatform3dActorType(requestedType);
  const masterGlbReady=!masterGlbRequired||asset.masterGlbStaticQaPass===true;
  const sourceObjReady=!asset.sourceObjQa||asset.sourceObjQa.status==='OBJ_STATIC_GEOMETRY_PASS';
  const hasNativeReference=Boolean(sameGame&&(asset.path||asset.robloxAssetId)||variant?.path||asset.path||asset.robloxAssetId);
  const nativeReady=Boolean(masterGlbReady&&asset.crossPlatformMasterSource!==true&&(sameGame||variant?.path||asset.productionVerified===true));
  const adaptable=Boolean(masterGlbReady&&!nativeReady&&hasNativeReference&&(asset.retargetable===true||asset.rigType||asset.sourceHash));
  const lane=nativeReady?(sameGame?'A_SAME_GAME_BOUND':'B_NATIVE_READY'):adaptable?'C_MINIMAL_ADAPT':'D_AUTHORING_REQUIRED';
  const bindingCost=lane==='A_SAME_GAME_BOUND'?0:lane==='B_NATIVE_READY'?1:lane==='C_MINIMAL_ADAPT'?2:3;
  const roleTokens=unique([requestedType,...(binding?.targetStates||[]).map(clean)]).map(value=>value.toLowerCase()).filter(Boolean);
  const tags=(asset.tags||[]).map(value=>clean(value).toLowerCase());
  const roleMatches=roleTokens.filter(token=>tags.some(tag=>tag.includes(token)||token.includes(tag))).length;
  const compatibilityScore=
    (lane==='A_SAME_GAME_BOUND'?50:lane==='B_NATIVE_READY'?40:lane==='C_MINIMAL_ADAPT'?25:0)
    +(asset.productionVerified===true?8:0)
    +(asset.companyVerified===true?4:0)
    +Math.min(20,roleMatches*6)
    +(asset.sourceHash?5:0)
    +(asset.retargetable===true?5:0);
  const qualityDNA=qualityDnaForType(requestedType);
  const qualityAxes=qualityDNA.axes;
  const donorCapabilities=freezeList(unique([
    asset.sourceHash?'GEOMETRY_OR_SOURCE_DONOR':'',
    asset.rigType?'RIG_DONOR':'',
    asset.retargetable===true?'MOTION_RETARGET_DONOR':'',
    Object.keys(asset.platformVariants||{}).length?'NATIVE_VARIANT_DONOR':'',
    /ui/i.test(requestedType)?'ICON_OR_STATE_STYLE_DONOR':'',
    /background|environment|prop/i.test(requestedType)?'MATERIAL_OR_STRUCTURE_DONOR':''
  ]));
  return freeze({
    id:asset.id,
    sourceTier:asset.sourceTier,
    lane,
    mode:lane==='A_SAME_GAME_BOUND'?'PATCH_EXISTING_GAME_BINDING':lane==='B_NATIVE_READY'?'IMPORT_NATIVE_READY_ASSET':lane==='C_MINIMAL_ADAPT'?'ADAPT_THEN_APPLY':'AUTHORING_REQUIRED',
    bindingCost,
    compatibilityScore,
    roleMatches,
    path:asset.path||variant?.path||null,
    robloxAssetId:asset.robloxAssetId||null,
    sourceHash:asset.sourceHash||null,
    editableSourceHash:asset.editableSourceHash||asset.sourceHash||null,
    artifactHash:asset.artifactHash||null,
    nativeArtifactHash:asset.nativeArtifactHash||asset.artifactHash||null,
    acquiredExternal:asset.acquiredExternal===true,
    acquisitionOrigin:asset.acquisitionOrigin||null,
    productionVerified:asset.productionVerified===true,
    ready:Boolean(masterGlbReady&&sourceObjReady&&hasNativeReference&&asset.downloaded!==false&&lane!=='D_AUTHORING_REQUIRED'),
    sourceObjQa:asset.sourceObjQa||null,
    nativeRuntimeStillRequired:true,
    masterGlbRequired,
    masterGlbReady,
    masterGlbStaticQaPass:masterGlbRequired?asset.masterGlbStaticQaPass===true:null,
    masterGlbQaAuthority:masterGlbRequired?clean(asset.masterGlbQaAuthority)||null:null,
    masterGlbBlockers:freezeList(asset.masterGlbBlockers||[]),
    masterGlb:asset.masterGlb||null,
    masterGlbHash:asset.masterGlbHash||null,
    crossPlatformMasterSource:asset.crossPlatformMasterSource===true,
    adaptationAllowed:true,
    adaptationAxes:freezeList(lane==='C_MINIMAL_ADAPT'?['RIG_RETARGET','MATERIAL_REMAP','SOCKET_REBIND','SCALE_AXIS_PIVOT_NORMALIZE','LOD_GENERATION']:[]),
    qualityPassRequiredBeforeKeep:true,
    runtimeCheckRequiredAfterApply:true,
    qualityDNA,
    qualityAxes:freezeList(qualityAxes),
    donorCapabilities,
    detailFloor:Object.freeze({
      GAME_CAMERA:'ROLE_SILHOUETTE_AND_FUNCTION',
      MID_RANGE:'STRUCTURE_PARTS_AND_SECONDARY_FORMS',
      CLOSEUP:'CONSTRUCTION_MATERIAL_AND_IDENTITY',
      CONTACT:'JOINT_GRIP_FASTENER_FOOTING_AND_INTERACTION'
    }),
    rescueLadder:freezeList([
      'KEEP_STRONG_BASE_IDENTITY',
      'FIX_ONLY_FAILED_QUALITY_AXES',
      'RECOMPOSE_COMPATIBLE_PART_DONORS',
      'REAUTHOR_MATERIAL_AND_SURFACE_RESPONSE',
      'REBUILD_RIG_SOCKET_OR_CONTACT_IF_NEEDED',
      'REAUTHOR_MOTION_OR_SECONDARY_MOTION_IF_NEEDED',
      'BUILD_PLATFORM_NATIVE_LOD_AND_PRESENTATION_VARIANT',
      'FULL_REAUTHOR_ONLY_WHEN_CORE_FORM_OR_STRUCTURE_CANNOT_BE_SAVED'
    ]),
    derivedRepairAxes:freezeList(qualityAxes),
    fullReauthorTrigger:'CORE_IDENTITY_OR_STRUCTURAL_QUALITY_STILL_BLOCKED_AFTER_TARGETED_DERIVATION',
    randomDetailInflationForbidden:true,
    sourceAssetMayRemainAsPartialDonorAfterReplacement:true,
    visualQualityNotImpliedByVerification:true,
    detailInvestmentPolicy:Object.freeze({
      prioritySignals:Object.freeze(['SCREEN_SPACE_OCCUPANCY','PLAYER_DWELL_TIME','INTERACTION_FREQUENCY','HERO_BOSS_SIGNATURE_ROLE','CAMERA_PROXIMITY','GAMEPLAY_READABILITY','REPEATED_VISIBILITY']),
      highPriority:Object.freeze(['PLAYER_OR_HERO','PRIMARY_ENEMY_OR_BOSS','SIGNATURE_WEAPON_OR_TOOL','KEY_LANDMARK_OR_HUB','FREQUENT_INTERACTION_UI']),
      lowPriorityMayUseSimplifiedDetail:true,
      distantOrRareAssetMayUseLODAndMaterialSimplification:true,
      importantAssetMayNotBeKeptLowDetailBecauseItIsAlreadyVerified:true,
      polygonOrTextureCountAloneIsNotQuality:true
    })
  });
}


function createConceptFitContract({task={},requestedConcept={},binding={}}={}){
  const weightedStyles=Array.isArray(requestedConcept?.styles)?requestedConcept.styles.map(row=>freeze({
    family:clean(row?.family||row?.styleFamily||row?.id),
    weight:Number(row?.weight??row?.ratio??1)||1
  })).filter(row=>row.family):[];
  const primaryStyle=clean(task.styleFamily||task.style)||weightedStyles.sort((a,b)=>b.weight-a.weight)[0]?.family||null;
  const visualLanguages=task.visualLanguages&&typeof task.visualLanguages==='object'?task.visualLanguages:{};
  const worldDna=task.worldDna&&typeof task.worldDna==='object'?task.worldDna:task.mapDna&&typeof task.mapDna==='object'?task.mapDna:{};
  const role=clean(binding?.type).toUpperCase()||'ASSET';
  return freeze({
    version:1,
    role,
    primaryStyle,
    weightedStyles:freezeList(weightedStyles),
    artTone:freezeList(Array.isArray(requestedConcept?.artTone)?requestedConcept.artTone:[]),
    worldEra:freezeList(Array.isArray(requestedConcept?.worldEra)?requestedConcept.worldEra:[]),
    combatFeel:freezeList(Array.isArray(requestedConcept?.combatFeel)?requestedConcept.combatFeel:[]),
    presentation:freezeList(Array.isArray(requestedConcept?.presentation)?requestedConcept.presentation:[]),
    customTags:freezeList(Array.isArray(requestedConcept?.customTags)?requestedConcept.customTags:[]),
    visualLanguages:freeze({...visualLanguages}),
    worldDna:freeze({...worldDna}),
    requiredChecks:freezeList([
      'STYLE_FAMILY_AND_RENDER_LANGUAGE',
      'WORLD_ERA_AND_TECHNOLOGY_LANGUAGE',
      'SILHOUETTE_VOCABULARY',
      'MATERIAL_LANGUAGE',
      'PALETTE_VALUE_AND_CONTRAST_HIERARCHY',
      'GAMEPLAY_ROLE_READABILITY',
      'NEIGHBOR_ASSET_COHERENCE',
      ...(role==='UI'?['UI_SHAPE_ICON_TYPOGRAPHY_LANGUAGE']:[]),
      ...(role==='ANIMATION'?['MOTION_PERSONALITY_WEIGHT_AND_RHYTHM']:[]),
      ...(['BACKGROUND','PROP','ENVIRONMENT'].includes(role)?['BIOME_ARCHITECTURE_AND_PROP_DENSITY_LANGUAGE']:[])
    ]),
    referenceMode:'ADVISORY_TRANSFORM_TARGET',
    conceptMismatchIsAutomaticReject:false,
    mismatchSignals:freezeList([
      'REALISM_LEVEL_DIFFERS_FROM_GAME_STYLE',
      'ERA_OR_TECHNOLOGY_DIFFERS_FROM_WORLD_LANGUAGE',
      'SILHOUETTE_OR_PROPORTION_DIFFERS_FROM_FACTION_SPECIES_OR_ROLE_LANGUAGE',
      'MATERIAL_OR_PALETTE_DIFFERS_FROM_WORLD_VISUAL_DNA',
      'MOTION_PERSONALITY_DIFFERS_FROM_CHARACTER_WEIGHT_OR_COMBAT_FEEL',
      'UI_GRAMMAR_DIFFERS_FROM_EXISTING_INTERFACE_LANGUAGE'
    ]),
    adaptationClasses:freezeList(['DIRECT_FIT','TRANSFORMABLE_FIT','DONOR_ONLY','REAUTHOR_MORE_EFFICIENT']),
    mismatchHandling:freeze({
      applyInCandidateContextBeforeFinalDecision:true,
      transformableMismatchMayBecomeFinalAsset:true,
      compatiblePartDonorAllowed:true,
      donorAxesUseConceptAsReferenceNotHardGate:true,
      currentGameContextCapturePreferred:true,
      compareBeforeAndAfterTransformation:true,
      stopTransformingWhenNewAuthoringIsLowerCostOrHigherQuality:true
    }),
    transformationLadder:freezeList([
      'PALETTE_VALUE_CONTRAST_GRADE',
      'MATERIAL_SHADER_SURFACE_REMAP',
      'ORNAMENT_DECAL_TRIM_ADD_REMOVE',
      'SILHOUETTE_AND_PROPORTION_STYLIZATION',
      'ERA_TECHNOLOGY_DETAIL_REDESIGN',
      'RIG_SOCKET_CONTACT_ADAPTATION',
      'MOTION_POSE_WEIGHT_RHYTHM_ADAPTATION',
      'UI_SHAPE_ICON_TYPOGRAPHY_ADAPTATION',
      'PLATFORM_NATIVE_LOD_AND_READABILITY'
    ]),
    transformationRules:freeze({
      smallestEffectiveChangeFirst:true,
      preserveUsefulHighQualityStructure:true,
      preserveGameplayFunctionAndHitSemantics:true,
      recolorMayBeEnoughForPaletteOnlyMismatch:true,
      structuralMismatchRequiresStructuralEditNotOnlyRecolor:true,
      eraMismatchMayBeReworkedByRemovingReplacingTechnologySpecificDetails:true,
      silhouetteMismatchMayBeReworkedByProportionPartAndAccessoryChanges:true,
      motionMismatchMayBeReworkedWithoutChangingGameplayTimingAuthority:true,
      uiMismatchMayBeReworkedWithoutChangingGameplayRules:true
    }),
    comparisonContext:freeze({
      sameCameraLightingDistanceAction:true,
      compareNextToExistingNeighborAssets:true,
      gameCameraFirst:true,
      closeupSecondary:true,
      mobileReadabilityRequired:true
    }),
    evidenceRule:'CURRENT_GAME_STYLE_BIBLE_VISUAL_DNA_AND_ACTUAL_RUNTIME_CONTEXT_BEAT_GENERIC_ASSET_QUALITY',
    runtimeVerified:false,
    selectedAssetId:null
  });
}

function createPostDownloadInternalComparison({matched=[],target='',binding={},conceptFit=null}={}){
  const internal=matched.filter(asset=>asset.acquiredExternal!==true&&[
    'VERIFIED_COMPANY_ASSET','SAME_GAME_EXISTING_ROBLOX_ASSET','LICENSE_VERIFIED_EXISTING_REPOSITORY_ASSET'
  ].includes(asset.sourceTier));
  const acquired=matched.filter(asset=>asset.acquiredExternal===true);
  const externalRows=acquired.map(asset=>assetApplyFirstCandidate(asset,target,binding))
    .sort((a,b)=>b.compatibilityScore-a.compatibilityScore||a.bindingCost-b.bindingCost||a.id.localeCompare(b.id));
  const internalRows=internal.map(asset=>assetApplyFirstCandidate(asset,target,binding))
    .sort((a,b)=>b.compatibilityScore-a.compatibilityScore||a.bindingCost-b.bindingCost||a.id.localeCompare(b.id));
  const downloadedAssetIds=new Set(acquired.filter(asset=>asset.downloaded!==false&&Boolean(asset.path||asset.robloxAssetId||Object.keys(asset.platformVariants||{}).length)).map(asset=>asset.id));
  const downloaded=externalRows.filter(row=>downloadedAssetIds.has(row.id));
  const comparisonReady=downloaded.filter(row=>row.ready&&row.sourceHash);
  const pending=externalRows.filter(row=>!downloadedAssetIds.has(row.id));
  const unhashed=downloaded.filter(row=>!row.sourceHash);
  const required=externalRows.length>0&&internalRows.length>0;
  const status=!required?'NOT_REQUIRED'
    :pending.length?'DOWNLOAD_REQUIRED_BEFORE_INTERNAL_COMPARISON'
    :unhashed.length?'DOWNLOADED_EXTERNAL_SOURCE_HASH_REQUIRED'
    :'READY_FOR_SAME_CONDITION_COMPARISON';
  return freeze({
    required,status,
    externalCandidateIds:freezeList(externalRows.map(row=>row.id)),
    downloadedExternalCandidateIds:freezeList(downloaded.map(row=>row.id)),
    comparisonReadyExternalCandidateIds:freezeList(comparisonReady.map(row=>row.id)),
    pendingDownloadCandidateIds:freezeList(pending.map(row=>row.id)),
    unhashedDownloadedCandidateIds:freezeList(unhashed.map(row=>row.id)),
    internalBaselineCandidateIds:freezeList(internalRows.slice(0,6).map(row=>row.id)),
    comparisonViews:freezeList(['GAME_CAMERA','MID_RANGE','CLOSEUP','CONTACT']),
    hardGates:freezeList(['LICENSE_AND_PROVENANCE','SOURCE_HASH','TARGET_PLATFORM_IMPORT','NO_RUNTIME_ERROR','MOBILE_PERFORMANCE_BUDGET']),
    qualityAxes:freezeList(['GAME_STYLE_FIT','CONCEPT_AND_WORLD_COHERENCE','SILHOUETTE_AND_READABILITY','MATERIAL_AND_SURFACE_DETAIL','PROPORTION_AND_SCALE','RIG_CONTACT_OR_INTERACTION','MOTION_AND_SECONDARY_MOTION','DETAIL_BY_DISTANCE']),
    conceptFit,
    conceptFitReferenceOnly:true,
    conceptMismatchBlocksFullReplacement:false,
    conceptTransformationPreferredWhenFeasible:true,
    conceptCompatibleDonorUseAllowed:true,
    testApplyBeforeConceptDecision:true,
    sameConditionsRequired:true,
    sameCameraLightingDistanceActionRequired:true,
    actualRuntimePixelsRequiredForVisualWinner:true,
    noPreDownloadWinner:true,
    externalFullReplacementRule:'AFTER_OPTIONAL_CONCEPT_TRANSFORMATION_MUST_IMPROVE_AT_LEAST_ONE_CORE_QUALITY_AXIS_WITHOUT_REGRESSING_ANY_PROTECTED_CORE_AXIS',
    transformableMismatchRule:'TEST_APPLY_THEN_TRANSFORM_TOWARD_GAME_CONCEPT_AND_RECOMPARE_BEFORE_REJECTING',
    mixedResultRule:'KEEP_BEST_BASE_AND_RECOMPOSE_PROVEN_PART_RIG_MATERIAL_MOTION_OR_DETAIL_DONORS',
    comparableQualityRule:'KEEP_INTERNAL_ASSET',
    bothFailRule:'DERIVE_TARGETED_REPAIR_THEN_NEW_AUTHORING_LAST',
    internalTieBreakWhenQualityComparable:true,
    licenseOrRuntimeFailureDisqualifiesExternal:true,
    sourcePreferenceAppliedOnlyAfterQualityComparison:true,
    selectedAssetId:null,
    runtimeVerified:false,
    gameplayAuthority:false
  });
}

function decisionFor(selector={},target='',binding={},manifest={},conceptContext={}){
  const type=clean(binding.type);
  const qualityDNA=qualityDnaForType(type);
  const matched=matchedForType(selector,type,manifest,target,conceptContext.repoRoot||process.cwd());
  const sameGameCandidates=freezeList(matched.filter(asset=>asset.sourceTier==='SAME_GAME_EXISTING_ROBLOX_ASSET'));
  const companyCandidates=freezeList(matched.filter(asset=>asset.sourceTier==='VERIFIED_COMPANY_ASSET'));
  const repositoryCandidates=freezeList(matched.filter(asset=>asset.sourceTier==='LICENSE_VERIFIED_EXISTING_REPOSITORY_ASSET'));
  const externalCandidates=freezeList(matched.filter(asset=>asset.sourceTier==='LICENSE_VERIFIED_EXTERNAL_ASSET'));
  const reuseCandidates=freezeList([...companyCandidates,...sameGameCandidates,...repositoryCandidates]);
  const directAuthoring=directAuthoringFor(target,type,conceptContext.task||{});
  const candidateRows=freezeList([...reuseCandidates,...externalCandidates].map(asset=>assetApplyFirstCandidate(asset,target,binding)));
  const applyFirstCandidates=freezeList(candidateRows.filter(row=>row.ready).sort((a,b)=>b.compatibilityScore-a.compatibilityScore||a.bindingCost-b.bindingCost||a.id.localeCompare(b.id)));
  const donorCandidates=freezeList(candidateRows.filter(row=>row.sourceHash&&row.donorCapabilities.length).sort((a,b)=>b.compatibilityScore-a.compatibilityScore||a.bindingCost-b.bindingCost||a.id.localeCompare(b.id)));
  const conceptFit=createConceptFitContract({task:conceptContext.task||{},requestedConcept:conceptContext.requestedConcept||{},binding});
  const postDownloadComparison=createPostDownloadInternalComparison({matched,target,binding,conceptFit});
  const preferredCandidateId=postDownloadComparison.required?null:(applyFirstCandidates[0]?.id||null);
  const decisionOrder=unique([
    'COMPARE_TARGET_GAME_QUALITY',
    companyCandidates.length?'REUSE_VERIFIED_COMPANY_ASSET':'',
    sameGameCandidates.length?'REUSE_SAME_GAME_EXISTING_ROBLOX_ASSET':'',
    repositoryCandidates.length?'REUSE_LICENSE_VERIFIED_EXISTING_REPOSITORY_ASSET':'',
    externalCandidates.length?'ACQUIRE_LICENSE_VERIFIED_EXTERNAL_ASSET':'',
    postDownloadComparison.required?'POST_DOWNLOAD_COMPARE_EXTERNAL_TO_INTERNAL':'',
    directAuthoring.length?'VIBE_DIRECT_AUTHOR':'',
    'AUTHORING_GENERATOR_REQUEST'
  ]);
  const motionReusePlan=type==='animation'?freeze({
    studioProduction:['roblox','unity'].includes(target)?createMotionDirectorPlan({platform:target.toUpperCase()}).studioProduction:null,
    // Declared clip coverage is a selection aid, never runtime proof.
    stateBindings:freezeList((binding.targetStates||[]).map(state=>{
      const matches=[...reuseCandidates,...externalCandidates].filter(asset=>asset.motionStates.includes(clean(state).toLowerCase()));
      return freeze({state,candidateIds:freezeList(matches.map(asset=>asset.id)),runtimeVerified:false});
    })),
    unresolvedStates:freezeList((binding.targetStates||[]).filter(state=>![...reuseCandidates,...externalCandidates].some(asset=>asset.motionStates.includes(clean(state).toLowerCase())))),
    coverageUnknownCandidateIds:freezeList([...reuseCandidates,...externalCandidates].filter(asset=>!asset.motionStates.length).map(asset=>asset.id)),
    inspectUnknownCoverageBeforeNewAuthoring:true,
    preserveExistingGameplayTiming:true,
    requiredChecks:freezeList(['TARGET_GAME_ASSET_PERMISSION','RIG_AND_JOINT_COMPATIBILITY','ACTUAL_CLIP_PLAYBACK','TRANSITION_AND_INTERRUPT','MULTIPLAYER_SYNC']),
    runtimeVerified:false
  }):null;
  return freeze({
    type,
    qualityDNA,
    required:binding.required!==false,
    targetStates:freezeList(binding.targetStates||[]),
    sameGameCandidates,
    companyCandidates,
    repositoryCandidates,
    externalCandidates,
    reuseCandidates,
    applyFirst:freeze({
      enabled:applyFirstCandidates.length>0,
      candidates:applyFirstCandidates,
      preferredCandidateId,
      candidateLadder:freezeList(applyFirstCandidates.map((row,index)=>freeze({order:index+1,id:row.id,lane:row.lane,mode:row.mode,compatibilityScore:row.compatibilityScore,productionVerified:row.productionVerified}))),
      donorCandidates:freezeList(donorCandidates.map(row=>freeze({id:row.id,lane:row.lane,sourceTier:row.sourceTier,qualityAxes:row.qualityAxes,donorCapabilities:row.donorCapabilities,sourceHash:row.sourceHash}))),
      lanes:freezeList(['A_SAME_GAME_BOUND','B_NATIVE_READY','C_MINIMAL_ADAPT','D_AUTHORING_REQUIRED']),
      sequence:freezeList([
        'SELECT_LOWEST_COST_HIGH_COMPATIBILITY_READY_ASSET',
        'APPLY_CANDIDATE_TO_EXISTING_GAME_RESPONSIBILITY',
        'INSPECT_QUALITY_BY_AXIS_AND_DETAIL_DISTANCE',
        'KEEP_STRONG_AXES',
        'DERIVE_ONLY_FAILED_AXES',
        'USE_COMPATIBLE_ASSET_AS_PART_RIG_MATERIAL_OR_MOTION_DONOR_WHEN_BETTER',
        'REAPPLY_DERIVED_VARIANT',
        'ADVANCE_READY_CANDIDATE_IF_CORE_QUALITY_STILL_BLOCKED',
        'FULL_NEW_AUTHORING_ONLY_AFTER_RESCUE_AND_READY_CANDIDATES_FAIL'
      ]),
      qualityRescue:Object.freeze({
        axisBased:true,
        donorRecompositionAllowed:true,
        fullAssetReplacementNotDefault:true,
        preserveStrongAxes:true,
        preserveSourceProvenance:true,
        detailFloorRequired:true,
        randomDetailInflationForbidden:true,
        fullReauthorTrigger:'CORE_IDENTITY_OR_STRUCTURAL_QUALITY_STILL_BLOCKED_AFTER_TARGETED_DERIVATION'
      }),
      keepCondition:'TARGET_QUALITY_AND_RUNTIME_BINDING_PASS',
      deriveBeforeReplace:true,
      candidateFailureAdvancesLadder:true,
      failedCandidateCanRemainAsReusablePartDonor:true,
      fullReauthorOnlyAfterReusableCandidatesExhausted:true,
      sameGameBindingCostPreferredWhenQualityComparable:true,
      gameplayAuthority:false
    }),
    directAuthoring,
    decisionOrder:freezeList(decisionOrder),
    qualitySelection:freeze({
      requiredBeforeSourcePreference:true,
      companyOwnershipIsNotQualityEvidence:true,
      compareCandidateIds:freezeList([...reuseCandidates,...externalCandidates].map(asset=>asset.id)),
      requiredChecks:freezeList(type==='animation'
        ?['GAME_STYLE_FIT','RIG_AND_JOINT_COMPATIBILITY','FOOT_SLIDING_AND_CONTACT','TRANSITION_AND_INTERRUPT','ACTUAL_CLIP_PLAYBACK','MULTIPLAYER_SYNC']
        :['GAME_STYLE_FIT','SILHOUETTE_AND_READABILITY','MATERIAL_AND_SCALE_COHERENCE','TARGET_RUNTIME_AND_MOBILE_PERFORMANCE']),
      selectionState:postDownloadComparison.required?postDownloadComparison.status:'TARGET_GAME_REVIEW_REQUIRED',
      selectedAssetId:null,
      sourcePreferenceOnlyAfterQualityPass:true,
      postDownloadInternalComparisonRequired:postDownloadComparison.required,
      conceptFitReferenceOnly:true,
      conceptTransformationAllowed:true
    }),
    conceptFit,
    postDownloadComparison,
    motionReusePlan,
    generatorFallback:freeze({
      route:'AUTHORING_GENERATOR_REQUEST',
      requestedKinds:BINARY_AUTHORING_KINDS,
      onlyWhenCompanyRepositoryExternalAndDirectAuthoringCannotMeetQuality:true,
      directBinaryTextEditForbidden:true,
      paidToolAutoInstallForbidden:true,
      outputContract:GENERATED_ASSET_OUTPUT_CONTRACT
    })
  });
}

function normalizeFlowAssetRequirements(requirements=[]){
  return freezeList((Array.isArray(requirements)?requirements:[]).map(row=>freeze({
    ...(row&&typeof row==='object'?row:{}),
    family:clean(row?.family).toUpperCase(),
    subfamily:clean(row?.subfamily).toUpperCase(),
    required:row?.required!==false,
    resolution:clean(row?.resolution)||'LATEST_COMPATIBLE_INTERNAL_ASSET_AT_EXECUTION_TIME',
    libraryEligibility:'CROSS_GENRE_COMPATIBLE_ASSETS',
    genreRestriction:false,
    crossGenreReuseAllowed:true,
    genreUse:'PREFERENCE_ONLY_NOT_ELIGIBILITY_GATE',
    assetIdPinned:false,
    gameplayAuthority:false,
    balanceAuthority:false,
    progressionAuthority:false,
    saveAuthority:false,
    networkingAuthority:false
  })).filter(row=>row.family));
}


function inferStyleExpressionOverridesFromText(value=''){
  const source=clean(value).toUpperCase();
  const out={};
  if(/ROUGH|GRITTY|WEATHERED|거칠|거친|황량|투박/.test(source))out.SURFACE_FEEL='ROUGH';
  else if(/SOFT|SMOOTH|GENTLE|부드|매끈|말랑/.test(source))out.SURFACE_FEEL='SOFT';
  if(/SHARP|ANGULAR|날카|각진|뾰족/.test(source))out.SHAPE_TEMPER='SHARP';
  else if(/ROUND|ROUNDED|둥글|원만/.test(source))out.SHAPE_TEMPER='ROUND';
  else if(/FLOWING|FLUID|유려|흐르는|곡선/.test(source))out.SHAPE_TEMPER='FLOWING';
  if(/EXTREME|EXAGGERATED|극단|과장/.test(source))out.EXPRESSION_INTENSITY='EXTREME';
  else if(/EXPRESSIVE|DRAMATIC|강렬|표현력.?강|표현이.?강/.test(source))out.EXPRESSION_INTENSITY='EXPRESSIVE';
  else if(/RESTRAINED|SUBTLE|절제|은은/.test(source))out.EXPRESSION_INTENSITY='RESTRAINED';
  if(/GLOSSY|유광|광택/.test(source))out.MATERIAL_FINISH='GLOSSY';
  else if(/MATTE|무광/.test(source))out.MATERIAL_FINISH='MATTE';
  else if(/WEATHERED|WORN|낡|마모|풍화/.test(source))out.MATERIAL_FINISH='WEATHERED';
  else if(/CLEAN|깔끔|깨끗/.test(source))out.MATERIAL_FINISH='CLEAN';
  if(/MUTED|LOW.?SATURATION|저채도|탁한|차분한 색/.test(source))out.COLOR_ENERGY='MUTED';
  else if(/HIGH.?CONTRAST|고대비/.test(source))out.COLOR_ENERGY='HIGH_CONTRAST';
  else if(/VIBRANT|SATURATED|선명|쨍한|화사/.test(source))out.COLOR_ENERGY='VIBRANT';
  if(/SELECTIVE.?DENSE|선택적.?디테일/.test(source))out.DETAIL_DENSITY='SELECTIVE_DENSE';
  else if(/DENSE|HIGH.?DETAIL|디테일.?많|촘촘|복잡/.test(source))out.DETAIL_DENSITY='DENSE';
  else if(/MINIMAL|단순|간결|미니멀/.test(source))out.DETAIL_DENSITY='MINIMAL';
  if(/HEAVY.?WORN|심한.?마모|낡고.?망가/.test(source))out.DAMAGE_WEAR='HEAVY_WORN';
  else if(/CLEAN|새것|깨끗/.test(source))out.DAMAGE_WEAR='CLEAN';
  if(/EXAGGERATED|과장.?모션|과장.?동작/.test(source))out.MOTION_ENERGY='EXAGGERATED';
  else if(/WEIGHTY|HEAVY|묵직/.test(source))out.MOTION_ENERGY='GROUNDED';
  else if(/DYNAMIC|역동|활기/.test(source))out.MOTION_ENERGY='EXPRESSIVE';
  if(/SPECTACULAR|FLASHY|화려|장관/.test(source))out.VFX_ENERGY='SPECTACULAR';
  else if(/PUNCHY|IMPACTFUL|타격감|강한.?피드백/.test(source))out.VFX_ENERGY='PUNCHY';
  if(/ORNATE|장식적|화려한.?UI/.test(source))out.UI_EXPRESSION='ORNATE';
  else if(/MINIMAL|미니멀/.test(source))out.UI_EXPRESSION='MINIMAL';
  else if(/BOLD|굵직|대담/.test(source))out.UI_EXPRESSION='BOLD';
  if(/CINEMATIC|EPIC|웅장|시네마틱/.test(source))out.AUDIO_ENERGY='CINEMATIC';
  else if(/PUNCHY|타격감/.test(source))out.AUDIO_ENERGY='PUNCHY';
  if(/OPPRESSIVE|CLAUSTROPHOBIC|압박|음산|숨막/.test(source))out.ATMOSPHERE_WEIGHT='OPPRESSIVE';
  else if(/AIRY|OPEN|맑고.?가벼|개방적/.test(source))out.ATMOSPHERE_WEIGHT='AIRY';
  return out;
}

function buildReferenceDrivenAssetIdeaWorklist({studies=[],request='',characterCustomizationRequested=false}={}){
  const requestText=clean(request).toUpperCase();
  const normalizeDomain=value=>{
    const token=clean(value).toUpperCase();
    if(['PROP','WORLD_PROP','WORLDPROP'].includes(token))return'WORLD_PROP';
    if(['CHARACTER','CREATURE','BUILDING','ENVIRONMENT','WEAPON','UI','ITEM','MATERIAL','VFX','MOTION','PRESENTATION','CHARACTER_GEAR'].includes(token))return token;
    return'';
  };
  const inferredDomain=characterCustomizationRequested?'CHARACTER'
    :/BUILDING|HOUSE|CASTLE|건물|집|성|하우징/.test(requestText)?'BUILDING'
    :/CREATURE|MONSTER|ANIMAL|몬스터|동물|몹|생물/.test(requestText)?'CREATURE'
    :/WEAPON|SWORD|GUN|무기|검|총|창|활/.test(requestText)?'WEAPON'
    :/\bUI\b|HUD|MENU|인벤토리|메뉴|버튼/.test(requestText)?'UI'
    :/PROP|FURNITURE|소품|가구|상자/.test(requestText)?'WORLD_PROP'
    :'ENVIRONMENT';
  const axisMaps=Object.freeze({
    CHARACTER:Object.freeze({
      SILHOUETTE:Object.freeze(['BODY_ARCHETYPE','HEAD_BASE']),
      PROPORTIONS:Object.freeze(['BODY_PROPORTION','FACE_MORPH']),
      MATERIAL_REGIONS:Object.freeze(['SKIN_TONE','SKIN_DETAIL','CLOTHING']),
      PALETTE:Object.freeze(['SKIN_TONE','EYE_COLOR','HAIR_COLOR']),
      CONSTRUCTION_DETAILS:Object.freeze(['HAIR_STYLE','PIERCING_ACCESSORY','CLOTHING_LAYER']),
      STYLE_LANGUAGE:Object.freeze(['EXPRESSION','GAIT_IDENTITY']),
      IDENTITY_ANCHORS:Object.freeze(['SCAR_TATTOO_MAKEUP','SPECIES_PART'])
    }),
    BUILDING:Object.freeze({
      SILHOUETTE:Object.freeze(['MASSING_FAMILY','ROOF_PROFILE','FACADE_PROFILE']),
      PROPORTIONS:Object.freeze(['FLOOR_HEIGHT_RATIO','BAY_SPACING','ENTRY_SCALE']),
      MATERIAL_REGIONS:Object.freeze(['WALL_ROOF_TRIM_SPLIT','FOUNDATION_MATERIAL_ZONE']),
      PALETTE:Object.freeze(['ARCHITECTURE_PALETTE_VARIANT','ACCENT_CONTRAST']),
      CONSTRUCTION_DETAILS:Object.freeze(['FOUNDATION_WALL_ROOF_JOINERY','WINDOW_DOOR_TRIM','DAMAGE_REPAIR_DETAIL']),
      STYLE_LANGUAGE:Object.freeze(['BUILDING_THEME_GRAMMAR','REGIONAL_ARCHITECTURE_VARIANT']),
      IDENTITY_ANCHORS:Object.freeze(['LANDMARK_ACCENT','SIGNAGE_PROP_SOCKET'])
    }),
    CREATURE:Object.freeze({
      SILHOUETTE:Object.freeze(['BODY_PLAN_VARIANT','HEAD_APPENDAGE_PROFILE','TAIL_WING_HORN_PROFILE']),
      PROPORTIONS:Object.freeze(['TORSO_LIMB_RATIO','HEAD_BODY_RATIO','SIZE_AGE_VARIANT']),
      MATERIAL_REGIONS:Object.freeze(['SKIN_FUR_SCALE_SHELL_ZONES','ARMOR_SOFT_TISSUE_SPLIT']),
      PALETTE:Object.freeze(['BIOME_SURFACE_VARIANT','ELITE_BOSS_PALETTE_ACCENT']),
      CONSTRUCTION_DETAILS:Object.freeze(['JOINT_ARTICULATION','MOUTH_EYE_CLAW_DETAIL','RIG_CONTACT_DETAIL']),
      STYLE_LANGUAGE:Object.freeze(['SPECIES_STYLE_LANGUAGE','LOCOMOTION_WEIGHT_LANGUAGE']),
      IDENTITY_ANCHORS:Object.freeze(['SPECIES_SIGNATURE_PART','ELITE_BOSS_ORNAMENT'])
    }),
    WEAPON:Object.freeze({
      SILHOUETTE:Object.freeze(['WEAPON_PROFILE_FAMILY','BLADE_HEAD_SHAFT_PROFILE']),
      PROPORTIONS:Object.freeze(['GRIP_REACH_RATIO','HEAD_BLADE_WEIGHT_RATIO']),
      MATERIAL_REGIONS:Object.freeze(['GRIP_GUARD_BLADE_MATERIAL_SPLIT','EDGE_CORE_TRIM_SPLIT']),
      PALETTE:Object.freeze(['MATERIAL_TIER_PALETTE','FACTION_ACCENT']),
      CONSTRUCTION_DETAILS:Object.freeze(['FASTENER_JOINERY','GRIP_SOCKET','DAMAGE_WEAR_DETAIL']),
      STYLE_LANGUAGE:Object.freeze(['WEAPON_THEME_LANGUAGE','ERA_TECH_DETAIL']),
      IDENTITY_ANCHORS:Object.freeze(['SIGNATURE_ORNAMENT','IMPACT_TRAIL_SOCKET'])
    }),
    UI:Object.freeze({
      SILHOUETTE:Object.freeze(['PANEL_CARD_SHAPE_LANGUAGE','ICON_SILHOUETTE_FAMILY']),
      PROPORTIONS:Object.freeze(['INFORMATION_HIERARCHY_RATIO','CONTROL_DENSITY_SPACING']),
      MATERIAL_REGIONS:Object.freeze(['SURFACE_DEPTH_LAYER','BORDER_FILL_ICON_REGION']),
      PALETTE:Object.freeze(['VALUE_CONTRAST_SYSTEM','STATE_COLOR_LANGUAGE']),
      CONSTRUCTION_DETAILS:Object.freeze(['PRESSED_SELECTED_DISABLED_STATES','TOUCH_TARGET_FEEDBACK','SMALL_SIZE_DETAIL']),
      STYLE_LANGUAGE:Object.freeze(['UI_GRAMMAR_VARIANT','TYPOGRAPHY_SPACING_LANGUAGE']),
      IDENTITY_ANCHORS:Object.freeze(['SIGNATURE_FRAME_MOTIF','ICON_MOTIF_FAMILY'])
    }),
    ENVIRONMENT:Object.freeze({
      SILHOUETTE:Object.freeze(['HORIZON_PROFILE','LANDMARK_MASSING','FOREGROUND_MIDGROUND_BACKGROUND_DEPTH']),
      PROPORTIONS:Object.freeze(['OPEN_CLOSED_SPACE_RATIO','VERTICALITY_RATIO','LANDMARK_SCALE']),
      MATERIAL_REGIONS:Object.freeze(['GROUND_ROCK_WATER_VEGETATION_ZONES','BUILT_NATURAL_SPLIT']),
      PALETTE:Object.freeze(['ATMOSPHERE_LIGHTING_PALETTE','WEATHER_TIME_VARIANT']),
      CONSTRUCTION_DETAILS:Object.freeze(['TERRAIN_TRANSITION','SET_DRESSING_CLUSTER','SETTLEMENT_EDGE_DETAIL']),
      STYLE_LANGUAGE:Object.freeze(['BIOME_STYLE_LANGUAGE','WORLD_DENSITY_LANGUAGE']),
      IDENTITY_ANCHORS:Object.freeze(['LANDMARK_TYPE_FAMILY','DISCOVERY_ROUTE_CUE'])
    }),
    WORLD_PROP:Object.freeze({
      SILHOUETTE:Object.freeze(['PROP_PROFILE_FAMILY','FUNCTION_READABLE_SHAPE']),
      PROPORTIONS:Object.freeze(['HANDLE_BODY_BASE_RATIO','INTERACTION_SCALE']),
      MATERIAL_REGIONS:Object.freeze(['STRUCTURE_SURFACE_TRIM_SPLIT','CONTACT_WEAR_ZONE']),
      PALETTE:Object.freeze(['PROP_THEME_PALETTE','STATE_ACCENT']),
      CONSTRUCTION_DETAILS:Object.freeze(['HINGE_FASTENER_HANDLE_DETAIL','INTERACTION_STATE_VARIANT','DAMAGE_REPAIR_VARIANT']),
      STYLE_LANGUAGE:Object.freeze(['PROP_THEME_LANGUAGE','SET_DRESSING_VARIANT']),
      IDENTITY_ANCHORS:Object.freeze(['INTERACTION_AFFORDANCE','SIGNATURE_FUNCTION_PART'])
    })
  });
  const fallbackMap=Object.freeze({
    SILHOUETTE:Object.freeze(['PRIMARY_FORM_VARIATION']),
    PROPORTIONS:Object.freeze(['PROPORTION_VARIATION']),
    MATERIAL_REGIONS:Object.freeze(['MATERIAL_REGION_VARIATION']),
    PALETTE:Object.freeze(['PALETTE_VARIATION']),
    CONSTRUCTION_DETAILS:Object.freeze(['CONSTRUCTION_DETAIL_VARIATION']),
    STYLE_LANGUAGE:Object.freeze(['STYLE_LANGUAGE_VARIATION']),
    IDENTITY_ANCHORS:Object.freeze(['IDENTITY_ANCHOR_VARIATION'])
  });
  const rows=[];
  for(const study of studies||[]){
    if(!study?.observation?.valid||!study?.request?.sourceId)continue;
    const explicitDomains=unique([
      study?.domainHint,
      ...(Array.isArray(study?.domainHints)?study.domainHints:[])
    ]).map(normalizeDomain).filter(Boolean);
    const domains=characterCustomizationRequested?['CHARACTER']:(explicitDomains.length?explicitDomains:[inferredDomain]);
    for(const domain of domains){
      const map=axisMaps[domain]||fallbackMap;
      for(const [featureKey,axes] of Object.entries(map)){
        if(!clean(study.observation?.features?.[featureKey]))continue;
        for(const axis of axes){
          const sourceToken=clean(study.request.sourceId).toUpperCase().replace(/[^A-Z0-9]+/g,'_');
          rows.push(freeze({
            kind:'REFERENCE_IMAGE_IDEA',
            domain,
            ideaId:['REFERENCE',sourceToken,domain,axis].join('_'),
            referenceSourceId:clean(study.request.sourceId),
            referenceSourceHash:clean(study.request.sourceHash)||null,
            referenceImageRef:clean(study.request.imageRef)||null,
            referenceFeature:featureKey,
            referenceFeatureSummary:clean(study.observation.features[featureKey]),
            customizationAxis:axis,
            priority:285,
            sourceBound:true,
            verifiedAgainstSource:study.observation.verifiedAgainstSource===true,
            ideaOnly:true,
            directCopyForbidden:true,
            sourceImagePersistentLearningForbidden:true,
            unseenGeometryAndMotionRemainCreativeProposals:true,
            productionVerified:false
          }));
        }
      }
    }
  }
  return freezeList(rows.filter((row,index,list)=>list.findIndex(other=>other.ideaId===row.ideaId)===index)
    .slice(0,INTERNAL_ASSET_LIBRARY_AUTOMATION_CONTRACT.taskReferenceOverlayWorklistLimit));
}

export function buildVibeAssetProductionPlan({
  task={},
  target='',
  repoRoot=process.cwd(),
  manifest=null,
  presetCatalog=null,
  verifiedLearning=null,
  executionLane=''
}={}){
  const targetResolution=resolveAssetProductionTarget({target,task,repoRoot});
  const resolvedTarget=targetResolution.target;
  const request=clean(task.goal||task.request||task.gameId||'game asset production');
  // [기존 F0~F9 자산 선택] 로블록스에서 실제 소비되는 역할이 명시된
  // 원본 소스만 읽는다. 매 빌드업의 일반 요청에도 CC0 원본 수급을 누락하지 않는다.
  // 게임 ID/소스 루트가 맞지 않으면 다른 게임을 추측하거나 수정하지 않는다.
  const sourceActorRequirements=[];
  const gameId=clean(task.gameId);
  const declaredRoot=clean(task.sourceRoot||task.ownerSourceRoot||task.projectPath).replaceAll('\\','/').replace(/^\.\//,'').replace(/\/$/,'');
  // [게임별 최적화] 오너가 명시한 자산 최적화 작업에서만 기존 읽기 전용 실파일 검사를 연결한다.
  // 기존 모델/ID/라이선스·게임 경제·저장 상태는 절대 자동 변경하지 않는다.
  let gameScopedAssetOptimization=null;
  if(task.assetOptimizationRequested===true||
    /(?:자산|에셋|asset|texture|텍스처).{0,24}(?:최적화|경량화|메모리|용량|optimi)/i.test(request)){
    const localTarget=resolvedTarget==='roblox'?'roblox':
      resolvedTarget==='web'||resolvedTarget==='web-validation'?'web':null;
    const expected=localTarget?localTarget+'-games/'+gameId:'';
    if(!localTarget||!/^[a-z0-9][a-z0-9-]{0,79}$/.test(gameId)||
      declaredRoot&&declaredRoot!==expected){
      gameScopedAssetOptimization=freeze({status:'BLOCKED',reason:'GAME_SCOPED_SOURCE_NOT_BOUND',
        sourceWrite:false,runtimeVerified:false});
    }else{
      try{
        const audit=inspectVibe59ExistingGameAssets({order:{selectedTask:{gameId}},
          sourceRoot:path.join(repoRoot,expected),repositoryRoot:repoRoot,target:localTarget});
        gameScopedAssetOptimization=freeze({status:'ANALYZED',...audit.optimization,
          sourceWrite:false});
      }catch(error){
        gameScopedAssetOptimization=freeze({status:'BLOCKED',
          reason:clean(error?.message).slice(0,140)||'GAME_SCOPED_ASSET_AUDIT_UNAVAILABLE',
          sourceWrite:false,runtimeVerified:false});
      }
    }
  }
  if(resolvedTarget==='roblox'&&/^[a-z0-9][a-z0-9-]{1,80}$/.test(gameId)
    &&(!declaredRoot||declaredRoot==='roblox-games/'+gameId)){
    const root=path.join(repoRoot,'roblox-games',gameId);
    const roles=new Set();
    const add=(family,name)=>{
      const role=clean(name).replace(/([a-z])([A-Z])/g,'$1_$2').toLowerCase();
      if(!/^[a-z][a-z0-9_]{1,50}$/.test(role)||['none','generic','default','test'].includes(role))return;
      const identity=family+':'+role;
      if(roles.has(identity)||sourceActorRequirements.filter(row=>row.family===family).length>=4)return;
      roles.add(identity);
      sourceActorRequirements.push({family,role,required:true,
        source:'CURRENT_ROBLOX_VISIBLE_CONSUMER_F0_F9',runtimeVerified:false});
    };
    for(const relative of ['shared/VisualStyle.luau','server/Game.server.luau']){
      const filename=path.join(root,relative);
      let text='';
      try{
        const stat=fs.statSync(filename);
        // [실제 몬스터 에셋 탐색] 대형 서버 소스도 F0의 기존 스폰 테이블에서 읽는다.
        // 공유 스타일 파일은 기존 제한을 유지하고 서버 게임 소스만 최대 2MiB로 제한한다.
        const sourceLimit=relative.startsWith('server/')?2*1024*1024:600000;
        if(!stat.isFile()||stat.size>sourceLimit)continue;
        text=fs.readFileSync(filename,'utf8');
      }catch{continue;}
      if(relative.startsWith('shared/')){
        for(const match of text.matchAll(/\b(?:Shared)?NpcModels\s*=\s*\{([^}]{1,2200})\}/g)){
          for(const entry of match[1].matchAll(/\b([A-Za-z][A-Za-z0-9_]*)\s*=\s*\d{6,}/g))add('CHARACTER',entry[1]);
        }
      }else{
        // Spawn calls in the actual game source are stronger role evidence than
        // dialogue text or design plans. Never infer HP, species or game rules.
        const executable=text.split(/\r?\n/).filter(line=>!/^\s*--/.test(line)).join('\n');
        for(const match of executable.matchAll(/\b(?:spawnMob|spawnEnemy|spawnCreature|Wildlife\.Spawn)\s*\(\s*["']([A-Za-z][A-Za-z0-9_]*)["']/g))add('CREATURE',match[1]);
        // [현재 게임 서식지] 루프의 실제 spawnEnemy 호출에 연결된 테이블만 읽는다.
        // 표/설명/삭제된 종의 id를 수집하지 않고, 자산 원본 요구만 추가한다.
        if(/\blocal\s+function\s+spawnEnemy\s*\(\s*site\s*,/.test(executable)
          &&/\bsite\.id\b/.test(executable)){
          for(const table of executable.matchAll(/\blocal\s+([A-Za-z_]\w*(?:EncounterSites|SpawnSites))\s*=\s*\{([\s\S]*?)\n\s*\}/g)){
            const name=table[1],sites=table[2];
            const loop=new RegExp('\\bfor\\s+([A-Za-z_]\\w*)\\s*,\\s*([A-Za-z_]\\w*)\\s+in\\s+ipairs\\s*\\(\\s*'+name+'\\s*\\)\\s+do','g');
            for(const binding of executable.matchAll(loop)){
              const invoker=new RegExp('\\bpcall\\s*\\(\\s*spawnEnemy\\s*,\\s*'+binding[2]+'\\s*,\\s*'+binding[1]+'\\s*\\)');
              if(!invoker.test(executable.slice(binding.index)))continue;
              for(const row of sites.matchAll(/\{\s*id\s*=\s*["']([A-Za-z][A-Za-z0-9_]*)["']\s*,\s*atom\s*=\s*["'][A-Z0-9_]+["']/g))
                add('CREATURE',row[1]);
              break;
            }
          }
        }
      }
    }
  }
  // [마리 교역품 3D] 기존 자산 장부의 정확한 품목 공백을 Vibe2 기존 제작 요구에 전달한다.
  // 불충분한 자산은 후보일 뿐이다. 런타임 검증 이전에 게임 자산으로 승격하지 않는다.
  const tradeGoodsSourceRequirements=[];
  const mareSceneSourceRequirements=[];
  let tradeGoods3DPractice=null;
  if(resolvedTarget==='roblox'&&gameId==='mare-essentia'
    &&(!declaredRoot||declaredRoot==='roblox-games/mare-essentia')){
    const mareRoot='roblox-games/mare-essentia';
    const mareLedger=readJson(path.join(repoRoot,mareRoot,'assets-wanted.json'),null);
    const practice=mareLedger?.tradeGoods3DPractice;
    // [항구·환경 제작 인계] 기존 부족 장부의 정확한 지역 슬롯만 기존 ASSET_DEVELOPMENT에 전달한다.
    // 미검수 원본은 제작 후보일 뿐이며 등록 번호·게임 배치·품질 승인을 생성하지 않는다.
    const audit=mareLedger?.animalSourcePractice;
    const registered=readJson(path.join(repoRoot,mareRoot,'assets-registered.json'),null);
    const requirements=new Map();
    if(mareLedger?.game==='mare-essentia'&&registered?.universeId==='10775310508'
      &&registered.assets&&typeof registered.assets==='object'&&!Array.isArray(registered.assets)){
      const addScene=(key,kind)=>{
        if(typeof key!=='string'||!new RegExp('^'+kind+'/[a-z][a-z0-9_]{1,79}
    const rows=Array.isArray(practice?.goods)?practice.goods:[];
    const stats=practice?.stats||{};
    const coverage=Number(stats.registeredSourceChecked||0)+Number(stats.missingExactModel||0)
      +Number(stats.unverified||0)+Number(stats.visualRestricted||0);
    if(Number(stats.targetCount)>=70&&rows.length===Number(stats.targetCount)
      &&coverage===rows.length&&practice?.authority==='EXISTING_MARE_ASSET_PIPELINE_PRACTICE_ONLY'){
      const missing=rows.filter(row=>row?.state==='MISSING_EXACT_MODEL'
        &&/^[a-z][a-z0-9_]{1,60}$/.test(clean(row?.id)));
      tradeGoods3DPractice=freeze({gameId,platform:'ROBLOX',targetCount:rows.length,
        sourceChecked:Number(stats.registeredSourceChecked||0),
        missingCount:missing.length,visualRestricted:Number(stats.visualRestricted||0),
        runtimeVerified:false,autoReplaceWithoutRuntimeReview:false,
        nextExistingAssetTasks:freezeList(missing.slice(0,4).map(row=>clean(row.id)))});
      for(const row of missing.slice(0,4))tradeGoodsSourceRequirements.push({
        family:'PROP',role:clean(row.id),assetRole:clean(row.id),
        source:'CURRENT_MARE_TRADE_GOODS_3D_PRACTICE',
        sourcePath:'roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Ports.luau',
        sourceConsumer:'roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau',
        required:true,licenseRequirement:'CC0-1.0',
        preferredAcquisition:'VERIFIED_EXISTING_OR_CC0_BEFORE_AUTHORING',
        matchRule:'EXACT_TRADE_GOOD_ONLY',runtimeVerified:false,
        sourceWrite:false,assetProductionLane:'ASSET_DEVELOPMENT'
      });
    }
  }
  const explicitRequirements=Array.isArray(task.assetRequirements)?task.assetRequirements:[];
  const explicitKeys=new Set(explicitRequirements.map(row=>clean(row?.family).toUpperCase()+':'+clean(row?.role).toLowerCase().replace(/[\s-]+/g,'_')));
  const flowAssetRequirements=normalizeFlowAssetRequirements([
    ...explicitRequirements,
    ...sourceActorRequirements.filter(row=>!explicitKeys.has(row.family+':'+row.role)),
    ...tradeGoodsSourceRequirements.filter(row=>!explicitKeys.has(row.family+':'+row.role)),
    ...mareSceneSourceRequirements.filter(row=>!explicitKeys.has(row.family+':'+row.role))
  ]);
  const currentDemandFamilies=requiredAssetFamilies({request,requirements:flowAssetRequirements});
  const manifestBase=manifest||readJson(path.join(repoRoot,'assets','asset-manifest.json'),{version:0,assets:[]});
  // [공용 에셋 자동 성장] 기존 원본 매니페스트에 새 검증 원본이 추가되면
  // Vibe의 다음 기존 ASSET_DEVELOPMENT 회차에서 자동 발견한다. 별도 큐/새 파이프라인은 만들지 않는다.
  const sharedOriginalArchives=[];
  const scannedSourceHashes=new Set();
  for(const catalogPath of manifestBase?.sharedOriginalArchives?.canonicalArchiveManifests||[]){
    const relativeCatalog=clean(catalogPath).replaceAll('\\','/');
    if(!/^assets\/external\/simple-rpg\/(?:[a-zA-Z0-9_-]+\/)*manifest\.json$/.test(relativeCatalog))continue;
    const sourceCatalog=readJson(path.join(repoRoot,relativeCatalog),null);
    if(!sourceCatalog||!Array.isArray(sourceCatalog.packs)||sourceCatalog.sourceOnly!==true)continue;
    const folder=relativeCatalog.slice(0,relativeCatalog.lastIndexOf('/')+1);
    for(const pack of sourceCatalog.packs){
      const file=clean(pack.file||pack.filename);
      const sha256=clean(pack.sha256).toLowerCase();
      if(!/^[a-zA-Z0-9_.-]+\.(?:zip|blend|7z|tar\.gz|glb|gltf|fbx|obj|mp3|ogg|wav|flac|aac|m4a|png|jpg|jpeg|webp|svg|gif)$/.test(file)||file.includes('..'))continue;
      if(!/^[0-9a-f]{64}$/.test(sha256)||scannedSourceHashes.has(sha256))continue;
      const license=clean(pack.licenseDeclared||pack.license||sourceCatalog.license).toUpperCase();
      if(!['CC0','CC0-1.0'].includes(license)||pack.gameApplied===true)continue;
      const sourceUrl=clean(pack.sourceUrl||pack.originalUrl||pack.sourcePage);
      const licenseEvidenceUrl=clean(pack.licenseSourceUrl||pack.licenseEvidence||pack.sourcePage||pack.sourceUrl);
      if(!sourceUrl||!licenseEvidenceUrl)continue;
      const bytes=Number(pack.bytes||pack.archiveBytes);
      if(!Number.isSafeInteger(bytes)||bytes<512)continue;
      scannedSourceHashes.add(sha256);
      sharedOriginalArchives.push({
        file,sourcePath:folder+file,sha256,bytes,sourceUrl,licenseEvidenceUrl,
        licenseDeclared:'CC0-1.0',sourceOnly:true,gameApplied:false,
        role:clean(pack.priority||pack.category||pack.assetKind)||'general'
      });
    }
  }
  // Auto-discover every registered 3D actor original during the existing F0-F9
  // asset planning pass. Keep source-only candidates separate from runtime assets.
  const actorOriginalSources=[];
  const actorIndex=readJson(path.join(repoRoot,'assets/roblox/actors/manifest.json'),null)?.sourceLibraryIndex;
  for(const row of Array.isArray(actorIndex?.source3dAssets)?actorIndex.source3dAssets:[]){
    const sourcePath=clean(row?.sourcePath).replaceAll('\\','/');
    const sha256=clean(row?.sourceSha256).toLowerCase();
    if(!/^assets\/roblox\/actors\/sources\/[a-z0-9-]+\/[a-zA-Z0-9_.\/-]+\.(?:fbx|glb)$/i.test(sourcePath)
      ||sourcePath.split('/').includes('..')||!/^[0-9a-f]{64}$/.test(sha256)
      ||!/^[0-9a-f]{40}$/i.test(clean(row?.repositoryGitBlobSha)))continue;
    if(!['CHARACTER','CREATURE','PROP'].includes(clean(row?.category).toUpperCase())
      ||clean(row?.license)!=='CC0-1.0'||row?.gameApplied!==false||row?.gameRuntimeVerified!==false
      ||!/^https:\/\//.test(clean(row?.licenseEvidenceUrl)))continue;
    actorOriginalSources.push(freeze({
      file:path.basename(sourcePath),sourcePath,sha256,
      sourceUrl:clean(row.licenseEvidenceUrl),licenseEvidenceUrl:clean(row.licenseEvidenceUrl),
      licenseDeclared:'CC0-1.0',sourceOnly:true,gameApplied:false,
      family:clean(row.category).toUpperCase(),roles:freezeList(row.roles),
      displayName:clean(row.displayName),sourceModelId:clean(row.id),
      sourceFormat:clean(row.sourceFormat),repositoryGitBlobSha:clean(row.repositoryGitBlobSha),
      sourceType:'ROBLOX_ACTOR_3D'
    }));
  }
  const currentGameId=clean(task.gameId);
  const persistedCompanyRegistry=readJson(path.join(repoRoot,'company-asset-library.json'),{version:0,assets:[],externalSources:[]});
  const librarySync=synchronizeCompanyCommonAssetRegistry({
    repoRoot,
    registry:persistedCompanyRegistry,
    persist:!process.env.NODE_TEST_CONTEXT&&process.env.VIBE_ASSET_LIBRARY_NO_PERSIST!=='1',
    consumerGameIds:currentGameId?[currentGameId]:null
  });
  const companyRegistry=librarySync.registry;
  // 선택 identity는 실제 저장된 snapshot만 사용한다. dry-run 동기화 결과가 canonical version/hash를 선행하지 못한다.
  const selectionRegistry=librarySync.changed&&!librarySync.persisted?persistedCompanyRegistry:companyRegistry;
  const libraryAutomation=companyRegistry?.internalAssetLibraryAutomation||{};
  const executionLibraryPlan=librarySync.executionAutomationPlan||librarySync.automationPlan;
  const persistedWorklistFresh=
    Number(libraryAutomation.lastCatalogSynchronizedVersion)===Number(companyRegistry?.version)
    &&Number(libraryAutomation.version)===INTERNAL_ASSET_LIBRARY_AUTOMATION_CONTRACT.version
    &&libraryAutomation.maintenance?.inventoryFingerprint===executionLibraryPlan.maintenance.inventoryFingerprint
    &&libraryAutomation.maintenance?.qualityFingerprint===executionLibraryPlan.maintenance.qualityFingerprint
    &&Array.isArray(libraryAutomation.nextVolumeActions);
  const referenceVolumeActions=persistedWorklistFresh&&libraryAutomation.nextVolumeActions.length
    ?libraryAutomation.nextVolumeActions
    :(executionLibraryPlan.nextVolumeActions||[]);
  const activeNextVolumeActions=referenceVolumeActions.filter(row=>
    assetDomainFamilies(row?.domain).some(family=>currentDemandFamilies.includes(family))
  );
  const activeQualityActions=(executionLibraryPlan.nextQualityActions||[]).filter(row=>
    Number(row?.consumerPriority||0)>0
    &&(!currentGameId||(row?.consumerGameIds||[]).map(clean).includes(currentGameId))
  );
  const currentExecutionPhase=activeQualityActions.length?'QUALITY_UP_1000':activeNextVolumeActions.length?'VOLUME_UP':'HOLD';
  const internalLibraryEvolution=freeze({
    phase:currentExecutionPhase,
    volumeReady:executionLibraryPlan.volumeReady===true,
    qualityTarget:Number(executionLibraryPlan.qualityTarget||libraryAutomation.qualityTarget||1000),
    volumeBlockingDomains:freezeList((executionLibraryPlan.volumeBlockingDomains||[]).map(row=>row?.domain).filter(Boolean)),
    uiBlockingSubsystems:freezeList((executionLibraryPlan.uiBlockingSubsystems||[]).map(row=>row?.subsystem).filter(Boolean)),
    referenceBreadthProfiles:freezeList(Object.keys(INTERNAL_ASSET_REFERENCE_BREADTH_PROFILES)),
    progressionComplexityProfiles:freezeList(Object.keys(INTERNAL_PROGRESSION_COMPLEXITY_PROFILES)),
    nextVolumeActions:freezeList(activeNextVolumeActions),
    activeNextVolumeAction:activeNextVolumeActions[0]||null,
    nextQualityActions:freezeList(activeQualityActions),
    referenceVolumeActionCount:referenceVolumeActions.length,
    heldReferenceVolumeActionCount:Math.max(0,referenceVolumeActions.length-activeNextVolumeActions.length),
    volumeTargetsAdvisoryOnly:true,
    safeWorkShortageMayLeaveSlotsIdle:true,
    decisionVocabulary:ASSET_SUPPLY_DECISIONS,
    worklistSource:persistedWorklistFresh&&libraryAutomation.nextVolumeActions.length?'COMPANY_ASSET_LIBRARY_PERSISTED':'CURRENT_EXECUTION_RECOMPUTED',
    consumePersistedNextVolumeActionsFirst:true,
    persistentWorklistField:clean(executionLibraryPlan.persistentWorklistField||libraryAutomation.persistentWorklistField)||'internalAssetLibraryAutomation.nextVolumeActions',
    reuseResolutionOrder:freezeList(executionLibraryPlan.reuseResolutionOrder||libraryAutomation.reuseResolutionOrder||['REUSE_EXISTING','DERIVE_VARIANT','RECOMBINE_EXISTING','LICENSE_VERIFIED_FREE_SOURCE_ADAPT','NEW_AUTHORING']),
    freeOriginalVolumePolicy:freeze({...libraryAutomation.freeOriginalVolumePolicy,...executionLibraryPlan.freeOriginalVolumePolicy}),
    eligibleFreeSourceCount:Number(executionLibraryPlan.eligibleFreeSourceCount||0),
    freeSourceCandidatePools:freeze({...((executionLibraryPlan.freeSourceCandidatePools||libraryAutomation.freeSourceCandidatePools)||{})}),
    freeSourceCandidateLimitPerAction:Number(executionLibraryPlan.freeSourceCandidateLimitPerAction||libraryAutomation.freeSourceCandidateLimitPerAction||512),
    freeSourceCandidatePreviewLimitPerAction:Number(executionLibraryPlan.freeSourceCandidatePreviewLimitPerAction||libraryAutomation.freeSourceCandidatePreviewLimitPerAction||8),
    freeSourceCatalogSufficiencyCount:Number(executionLibraryPlan.freeSourceCatalogSufficiencyCount||libraryAutomation.freeSourceCatalogSufficiencyCount||12),
    freeSourceCatalogReady:executionLibraryPlan.freeSourceCatalogReady===true,
    freeSourceCatalogExpansionMode:clean(executionLibraryPlan.freeSourceCatalogExpansionMode||libraryAutomation.freeSourceCatalogExpansionMode)||'TARGETED_GAP_ONLY',
    primaryAttention:clean(executionLibraryPlan.primaryAttention||libraryAutomation.primaryAttention)||'TARGETED_SOURCE_GAP_AND_QUALITY',
    qualityUpPolicy:freeze({
      ...(libraryAutomation.qualityUpPolicy||{}),
      ...(executionLibraryPlan.qualityUpPolicy||{}),
      selection:clean(executionLibraryPlan.qualityUpPolicy?.selection||libraryAutomation.qualityUpPolicy?.selection)||'WEAKEST_INTERNAL_AUDIT_AXIS_FIRST',
      workingBandMin:Number(executionLibraryPlan.qualityUpPolicy?.workingBandMin||libraryAutomation.qualityUpPolicy?.workingBandMin||980),
      target:Number(executionLibraryPlan.qualityUpPolicy?.target||libraryAutomation.qualityUpPolicy?.target||1000),
      productionRuntimeVerificationSeparate:true
    }),
    autonomousOperatingContract:freeze({...libraryAutomation.autonomousOperatingContract,...executionLibraryPlan.autonomousOperatingContract}),
    autonomousMaintenanceContract:freeze({...libraryAutomation.autonomousMaintenanceContract,...executionLibraryPlan.autonomousMaintenanceContract}),
    maintenance:freeze({...libraryAutomation.maintenance,...executionLibraryPlan.maintenance}),
    studioVariationAxes:freeze({...libraryAutomation.studioVariationAxes,...executionLibraryPlan.studioVariationAxes}),
    autonomousNextAction:currentExecutionPhase==='QUALITY_UP_1000'
      ?freeze({action:'IMPROVE',phase:'QUALITY_UP_1000',item:activeQualityActions[0]||null})
      :currentExecutionPhase==='VOLUME_UP'
        ?freeze({action:'ADAPT',phase:'VOLUME_UP',item:activeNextVolumeActions[0]||null,existingAssetOnly:true,newAuthoringForbidden:true})
        :freeze({action:'HOLD',phase:'HOLD',reason:'NO_CURRENT_GAME_DEMAND_OR_SAFE_INDEPENDENT_WORK'}),
    autonomousContinuationRequired:true,
    ownerPresenceRequired:false,
    humanPresenceRequired:false,
    chatgptPresenceRequired:false,
    audioStudioBreadth:freeze({...libraryAutomation.audioStudioBreadth,...executionLibraryPlan.audioStudioBreadth}),
    audioRoleContractCount:Number(executionLibraryPlan.audioRoleContractCount||0),
    actualVerifiedAudioAssetCount:Number(executionLibraryPlan.actualVerifiedAudioAssetCount||0),
    audioRoleVolumeSeparateFromVerifiedFileCount:true,
    productionRuntimeVerificationSeparateFromInternalQuality:true,
    existingAssetDevelopmentLaneOnly:true,
    newWorkflow:false,
    newScheduler:false,
    newQueue:false,
    newPipeline:false,
    newWrapper:false,
    newShadowSystem:false
  });
  const currentCustomizationDocument=(selectionRegistry?.baseMaterialLibrary?.customization?.documents||[]).find(row=>row.gameId===clean(task.gameId))||null;
  // 게임별 컨셉: 공용 원형과 표면 변형 수는 스타일 종류 수가 아니다. 검증된 설계가 제작 입력이다.
  const verifiedDesign=task.buildUpDirective?.designContextMode==='APPROVED_OR_MINIMUM_DESIGN'
    ?task.buildUpDirective?.designImplementationContext||null:null;
  // 상세 설계 후보는 현재 원장과 다시 대조하며 자동 적용·QA 통과로 간주하지 않는다.
  const detailedAssetHandoff=verifiedDesign?.detailedAssetLibraryHandoff||null;
  // 연출 설계: 상위 계획의 일부 필드 때문에 상세 스타일·모션 입력을 잃지 않는다.
  const detailedPresentation=verifiedDesign?.detailedDesign?.presentation||{};
  const presentationPlan=verifiedDesign?.presentationPlan||{};
  const authoredPresentation={...detailedPresentation,...presentationPlan,
    styleBible:{...(detailedPresentation.styleBible||{}),...(presentationPlan.styleBible||{})}};
  const approvedStyleBible=authoredPresentation.styleBible||verifiedDesign?.artAudioDirection?.styleBible||{};
  const approvedStyleFamily=clean(approvedStyleBible.profileKey||authoredPresentation.styleFamily||verifiedDesign?.artAudioDirection?.styleFamily);
  const approvedStyleDescription=clean(verifiedDesign?.visualDirection);
  const gameConceptStyle=verifiedDesign?freeze({
    version:1,gameId:currentGameId,source:'LATEST_VERIFIED_GAME_DESIGN',
    designFingerprint:clean(task.buildUpDirective?.designFingerprint)||'sha256:'+crypto.createHash('sha256').update(JSON.stringify(verifiedDesign)).digest('hex'),
    conceptIdentity:clean(task.buildUpDirective?.gameIdentityAndNonNegotiables?.identity),basicGrammar:verifiedDesign.creativeGrammar||{},
    visualDirection:approvedStyleDescription,artAudioDirection:verifiedDesign.artAudioDirection||{},presentation:authoredPresentation,
    styleFamily:approvedStyleFamily||null,styleBible:approvedStyleBible,
    variationAxes:freezeList(['SILHOUETTE','PROPORTION','MATERIAL_RESPONSE','SURFACE_DETAIL','PALETTE','LIGHTING','MOTION_LANGUAGE','UI_LANGUAGE']),
    sourceMasterImmutable:true,gameSpecificNativeDerivativeRequired:true,colorOnlyDoesNotProveStyleFit:true,
    genericPresetMayNotOverrideGameConcept:true,materialVariantCountIsNotStyleCount:true,
    status:approvedStyleFamily?'APPROVED_STYLE_NATIVE_APPLICATION_REQUIRED':approvedStyleDescription?'AUTHORED_STYLE_TRANSLATION_REQUIRED':'STYLE_DETAIL_REQUIRED',
    sameGameSameBuildComparisonRequired:true,runtimeVerified:false
  }):null;
  const requestedSharedDocument=task.assetCustomization?.sharedDocument||(!task.assetCustomization?.recipes?.length?currentCustomizationDocument:null);
  const sharedCustomizationDocument=requestedSharedDocument&&(!currentGameId||requestedSharedDocument.gameId===currentGameId)
    &&(!approvedStyleFamily||requestedSharedDocument.styleBible?.profileKey===approvedStyleFamily)
    &&Object.entries(approvedStyleBible).every(([key,value])=>JSON.stringify(requestedSharedDocument.styleBible?.[key])===JSON.stringify(value))?requestedSharedDocument:null;
  if(sharedCustomizationDocument)task={...task,styleFamily:sharedCustomizationDocument.styleBible?.profileKey,styleBible:sharedCustomizationDocument.styleBible,concept:{...task.concept,styles:[{family:sharedCustomizationDocument.styleBible?.profileKey,weight:1}]},motionStyleModifiers:sharedCustomizationDocument.motionStyle?.modifiers};
  if(verifiedDesign&&(approvedStyleFamily||approvedStyleDescription)){
    const approvedConcept=inferRequestedConcept(approvedStyleFamily?{styleFamily:approvedStyleFamily}: {},approvedStyleDescription);
    task={...task,concept:{...task.concept,...approvedConcept},styleFamily:approvedStyleFamily||approvedConcept.styles?.[0]?.family,
      styleBible:{...approvedStyleBible,profileKey:approvedStyleFamily||approvedConcept.styles?.[0]?.family},gameConceptStyle};
    // 오래된 다른 스타일 공유 문서는 현재 게임의 네이티브 제작 결과를 덮지 못한다.
    if(requestedSharedDocument&&!sharedCustomizationDocument)task={...task,assetCustomization:{...task.assetCustomization,sharedDocument:undefined}};
  }
  const sameGameRobloxAssets=resolvedTarget==='roblox'?discoverExistingRobloxGameAssets({repoRoot,gameId:task.gameId}):[];
  const manifestWithSameGameAssets={...manifestBase,assets:[...(Array.isArray(manifestBase?.assets)?manifestBase.assets:[]),...sameGameRobloxAssets]};
  const manifestInput=mergeManifestWithCompanyLibrary(manifestWithSameGameAssets,selectionRegistry);
  const presetInput=presetCatalog||readJson(path.join(repoRoot,'assets','prototype-asset-presets.json'),{version:0,presets:[]});
  const characterCustomizationRequested=Boolean(task.characterCustomization||task.npcCustomization)||/(?:CHARACTER|NPC|AVATAR|CUSTOMI[ZS]|캐릭터|케릭터|커마|커스터마이징|NPC|주민|시민|동료)/i.test(request);
  const duelCombatRequested=/(?:duel|dueling|결투|대전|격투|맨손|무기.?전투|combat|fight|fighter|카타나|katana|검술|쌍검|대검|창술|boxing|복싱|kickboxing|킥복싱|muay|무에타이|karate|가라테|taekwondo|태권도|mma|레슬링|wrestling|judo|유도|jiu.?jitsu|주짓수)/i.test(request);
  const survivalWildlifeRequested=/(?:gravewood|그레이브우드|생존|survival|야생동물|동물|wildlife|animal|곰|bear|멧돼지|boar|사슴|deer|elk|엘크|moose|무스|bison|들소|wolf|늑대|fox|여우|rabbit|토끼|raccoon|너구리|squirrel|다람쥐|beaver|비버|badger|오소리|goat|염소|turkey|칠면조|crow|까마귀)/i.test(request);
  const requestedWildlifeSpecies=/멧돼지|boar/i.test(request)?'BOAR'
    :/사슴|deer/i.test(request)?'DEER'
    :/엘크|elk/i.test(request)?'ELK'
    :/무스|moose/i.test(request)?'MOOSE'
    :/들소|bison/i.test(request)?'BISON'
    :/늑대|wolf/i.test(request)?'WOLF'
    :/코요테|coyote/i.test(request)?'COYOTE'
    :/여우|fox/i.test(request)?'FOX'
    :/토끼|rabbit/i.test(request)?'RABBIT'
    :/너구리|raccoon/i.test(request)?'RACCOON'
    :/다람쥐|squirrel/i.test(request)?'SQUIRREL'
    :/비버|beaver/i.test(request)?'BEAVER'
    :/오소리|badger/i.test(request)?'BADGER'
    :/산양|mountain.?goat|염소|goat/i.test(request)?'MOUNTAIN_GOAT'
    :/칠면조|turkey/i.test(request)?'TURKEY'
    :/까마귀|crow/i.test(request)?'CROW'
    :/곰|bear/i.test(request)?'BEAR'
    :null;
  const requestedSurvivalTool=/도끼|axe/i.test(request)?'AXE'
    :/곡괭이|pickaxe/i.test(request)?'PICKAXE'
    :/망치|hammer/i.test(request)?'HAMMER'
    :/창|spear/i.test(request)?'SPEAR'
    :'NONE';
  const requestedWeaponFamily=/카타나|katana/i.test(request)?'KATANA'
    :/쌍검|dual.?blade/i.test(request)?'DUAL_BLADE'
    :/대검|great.?sword|two.?hand/i.test(request)?'TWO_HAND_SWORD'
    :/단검|dagger/i.test(request)?'DAGGER'
    :/창|spear/i.test(request)?'SPEAR'
    :/도끼|axe/i.test(request)?'AXE'
    :/망치|hammer/i.test(request)?'HAMMER'
    :/활|bow/i.test(request)?'BOW'
    :/총|firearm|gun/i.test(request)?'FIREARM'
    :/방패|shield/i.test(request)?'SHIELD_SWORD'
    :/지팡이|staff|wand/i.test(request)?'STAFF_OR_WAND'
    :/맨손|격투|boxing|복싱|kickboxing|킥복싱|muay|무에타이|karate|가라테|taekwondo|태권도|mma|레슬링|wrestling|judo|유도|jiu.?jitsu|주짓수/i.test(request)?'UNARMED'
    :/검|sword/i.test(request)?'ONE_HAND_SWORD'
    :null;
  const requestedMartialStyle=/복싱|boxing/i.test(request)?'BOXING'
    :/킥복싱|kickboxing/i.test(request)?'KICKBOXING'
    :/무에타이|muay/i.test(request)?'MUAY_THAI'
    :/가라테|karate/i.test(request)?'KARATE'
    :/태권도|taekwondo/i.test(request)?'TAEKWONDO'
    :/산타|sanda/i.test(request)?'SANDA'
    :/쿵푸|우슈|wushu|kung.?fu/i.test(request)?'WUSHU_KUNG_FU'
    :/레슬링|wrestling/i.test(request)?'WRESTLING'
    :/유도|judo/i.test(request)?'JUDO_THROWING'
    :/주짓수|jiu.?jitsu/i.test(request)?'JIU_JITSU_GRAPPLING'
    :/mma/i.test(request)?'MMA_HYBRID'
    :requestedWeaponFamily==='UNARMED'?'MMA_HYBRID':null;
  const requestedCombatRole=/피니셔|finisher/i.test(request)?'FINISHER'
    :/패링|parry|카운터|counter/i.test(request)?'PARRY_OR_COUNTER'
    :/회피|dodge|구르기|roll/i.test(request)?'DODGE'
    :/공중|aerial|jump.?attack/i.test(request)?'AERIAL_ATTACK'
    :/대시|돌진|gap.?closer|dash.?attack/i.test(request)?'GAP_CLOSER'
    :/강공|heavy.?attack/i.test(request)?'HEAVY_ATTACK'
    :/가드|guard|block/i.test(request)?'GUARD'
    :'LIGHT_COMBO';
  const requestedConcept=inferRequestedConcept(task,request);
  const explicitStyleExpressionOverrides={
    ...inferStyleExpressionOverridesFromText(request),
    ...(task.styleExpressionOverrides||task.styleExpression?.axes||{})
  };
  const assetLearningRequired=clean(executionLane).toLowerCase()==='asset-development'||['roblox','unity','web'].includes(resolvedTarget);
  const verifiedCommercialReuse=freezeList((verifiedLearning?.playbookReuse||[])
    .filter(row=>row?.verified===true&&clean(row?.authority)==='verified-task-playbook'&&clean(row?.id).startsWith('external-black-box-'))
    .map(row=>freeze({
      id:clean(row.id),
      project:clean(row.project)||null,
      sourceRevision:clean(row.sourceRevision)||null,
      score:Number(row.score||0),
      sourcePlaybooks:freezeList(row.sourcePlaybooks||[]),
      distilledApplicationPrinciples:freezeList((row.distilledApplicationPrinciples||[]).map(clean).filter(Boolean)),
      distilledAvoidancePrinciples:freezeList((row.distilledAvoidancePrinciples||[]).map(clean).filter(Boolean)),
      distilledLearningUseAllowed:freezeList((row.distilledLearningUseAllowed||[]).map(clean).filter(Boolean))
    }))
    .filter(row=>row.id));
  const exactKnowledgeIds=freezeList((verifiedLearning?.exactKnowledgeIds||[]).map(clean).filter(Boolean));
  const retrievedVerifiedExternalIds=freezeList([...new Set(exactKnowledgeIds
    .filter(id=>id.startsWith('PLAYBOOK_REUSE:external-black-box-'))
    .map(id=>id.slice('PLAYBOOK_REUSE:'.length))
    .filter(Boolean))]);
  const identityBoundVerifiedExternalIds=freezeList([...new Set(verifiedCommercialReuse.map(row=>row.id).filter(Boolean))]);
  const appliedVerifiedExternalIds=freezeList([...new Set(verifiedCommercialReuse
    .filter(row=>row.distilledApplicationPrinciples.length>0)
    .map(row=>row.id)
    .filter(Boolean))]);
  const matchedVerifiedExternalCount=retrievedVerifiedExternalIds.filter(id=>appliedVerifiedExternalIds.includes(id)).length;
  const fullRetrievedSetBound=!assetLearningRequired||(
    retrievedVerifiedExternalIds.length>0
    &&retrievedVerifiedExternalIds.length===appliedVerifiedExternalIds.length
    &&matchedVerifiedExternalCount===retrievedVerifiedExternalIds.length
  );
  const actualApplicationCoveragePct=!assetLearningRequired
    ?100
    :(retrievedVerifiedExternalIds.length>0?Math.floor((matchedVerifiedExternalCount/retrievedVerifiedExternalIds.length)*100):0);
  const commercialDistillation=freeze({
    required:assetLearningRequired,
    ready:!assetLearningRequired||(verifiedCommercialReuse.length>0&&fullRetrievedSetBound),
    verifiedExternalBlackBoxRequired:assetLearningRequired,
    allRetrievedVerifiedExternalApplied:fullRetrievedSetBound,
    retrievedVerifiedExternalTruncationForbidden:true,
    applicationOrder:'VERIFIED_EXTERNAL_LEARNING_FIRST_THEN_TRANSFORMATIVE_INTERNAL_ASSET_EVOLUTION',
    source:'vibe2-learning-runtime:company-learning/vibe3-task-playbooks.json',
    verifiedReuseCount:verifiedCommercialReuse.length,
    verifiedReuse:verifiedCommercialReuse,
    exactKnowledgeIds,
    retrievedVerifiedExternalIds,
    identityBoundVerifiedExternalIds,
    appliedVerifiedExternalIds,
    retrievedCount:retrievedVerifiedExternalIds.length,
    appliedCount:appliedVerifiedExternalIds.length,
    matchedCount:matchedVerifiedExternalCount,
    exactRetrievedSetBinding:fullRetrievedSetBound,
    applicationCoveragePct:actualApplicationCoveragePct,
    applicationMode:'TRANSFORMATIVE_INTERNAL_ASSET_EVOLUTION',
    mandatoryApplicationCoveragePct:100,
    internalAssetEvolutionRequired:true,
    applyAxes:freezeList([
      'MENU_FLOW_AND_INFORMATION_ARCHITECTURE',
      'UI_UX_LAYOUT_FEEDBACK_AND_TOUCH_READABILITY',
      'GRAPHICS_ART_DIRECTION_MATERIAL_LIGHTING_AND_COMPOSITION',
      'MOTION_ANIMATION_TRANSITIONS_IMPACT_AND_SECONDARY_MOTION',
      'ENVIRONMENT_WORLD_DENSITY_LANDMARK_AND_READABILITY',
      'VFX_CAMERA_AUDIO_VISUAL_FEEDBACK_LANGUAGE',
      'GAMEPLAY_SYSTEM_IMPLEMENTATION_WHEN_CAUSALLY_RELEVANT'
    ]),
    evolutionLoop:freezeList([
      'OBSERVE_VERIFIED_BLACK_BOX_BEHAVIOR',
      'DISTILL_REUSABLE_PRINCIPLES',
      'REAUTHOR_OR_RECOMPOSE_INTERNAL_ASSET',
      'BIND_TO_TARGET_GAME_AND_STYLE_LOCK',
      'RUNTIME_AND_MOBILE_QA',
      'PROMOTE_VERIFIED_COMPANY_REUSE_OR_REPAIR',
      'RETURN_VERIFIED_OUTCOME_TO_LEARNING'
    ]),
    rawCommercialAssetCopyForbidden:true,
    rawCommercialCodeCopyForbidden:true,
    distinctiveMenuSceneOrAnimationCloneForbidden:true,
    platformNativeReauthoringRequired:['roblox','unity'].includes(resolvedTarget),
    authorityExpanded:false
  });
  const referenceImages=Array.isArray(task.referenceImages)?task.referenceImages:Array.isArray(task.references?.images)?task.references.images:[];
  const referenceImageStudies=freezeList(referenceImages.map((row,index)=>{
    const request=createVibeReferenceImageStudyRequest({
      sourceId:row?.sourceId||row?.id||`reference-${index+1}`,
      sourceType:row?.sourceType||((task.imageToAsset||task.mapReconstruction)?'USER_PROVIDED_OR_OWNED_IMAGE':'ABSTRACTED_MULTI_REFERENCE_ANALYSIS'),
      imageRef:row?.imageRef||row?.path||row?.url||'',
      sourceHash:row?.sourceHash||'',
      rights:row?.rights||{},
      purpose:row?.purpose||(task.mapReconstruction?'MAP_RECONSTRUCTION':task.imageToAsset?'ASSET_CREATION':'MAP_STRUCTURE')
    });
    const observation=row?.observation?bindVibeReferenceImageObservation({
      request,observation:row.observation,verifiedAgainstSource:row.verifiedAgainstSource===true
    }):null;
    return freeze({
      request,
      observation,
      domainHint:row?.domain||row?.assetFamily||row?.family||row?.category||null,
      domainHints:freezeList(Array.isArray(row?.domains)?row.domains:Array.isArray(row?.categories)?row.categories:[])
    });
  }));
  const referenceStyleSuggestion=inferStyleExpressionOverridesFromText(
    referenceImageStudies.map(row=>[
      row?.observation?.features?.STYLE_LANGUAGE,
      row?.observation?.features?.MATERIAL_REGIONS,
      row?.observation?.features?.PALETTE,
      row?.observation?.features?.CONSTRUCTION_DETAILS
    ].filter(Boolean).join(' ')).join(' ')
  );
  const taskStyleExpression=resolveInternalAssetStyleExpressionProfile({
    styleFamily:requestedConcept.styles?.[0]?.family||task.styleFamily||task.style||'STYLIZED_FANTASY',
    styles:requestedConcept.styles||[],
    artTone:requestedConcept.artTone||[],
    overrides:{...referenceStyleSuggestion,...explicitStyleExpressionOverrides}
  });
  const referenceDrivenAssetIdeas=buildReferenceDrivenAssetIdeaWorklist({
    studies:referenceImageStudies,
    request,
    characterCustomizationRequested
  });
  const taskLocalReferenceVolumeActions=freezeList(referenceDrivenAssetIdeas.map((idea,index)=>{
    const domain=idea.domain==='PROP'?'WORLD_PROP':idea.domain;
    const poolKey=clean(domain).toUpperCase();
    const pooledCandidates=executionLibraryPlan.freeSourceCandidatePools?.[poolKey]
      ||libraryAutomation.freeSourceCandidatePools?.[poolKey]
      ||unique((executionLibraryPlan.nextVolumeActions||[])
        .filter(row=>clean(row?.domain).toUpperCase()===poolKey)
        .flatMap(row=>row?.freeSourceCandidateIds||[]));
    const freeSourceCandidateIds=unique(pooledCandidates).slice(0,Number(executionLibraryPlan.freeSourceCandidateLimitPerAction||libraryAutomation.freeSourceCandidateLimitPerAction||96));
    return freeze({
      kind:'REFERENCE_IMAGE_VOLUME',
      domain,
      ideaId:idea.ideaId,
      source:'REFERENCE_IMAGE_OBSERVATION',
      role:idea.customizationAxis||idea.referenceFeature||null,
      referenceSourceId:idea.referenceSourceId,
      referenceSourceHash:idea.referenceSourceHash,
      referenceImageRef:idea.referenceImageRef,
      referenceFeature:idea.referenceFeature,
      referenceFeatureSummary:idea.referenceFeatureSummary,
      customizationAxis:idea.customizationAxis,
      priority:Number(idea.priority||285),
      sourceBound:idea.sourceBound===true,
      verifiedAgainstSource:idea.verifiedAgainstSource===true,
      taskLocalOnly:true,
      persistToCentralWorklist:false,
      directCopyForbidden:true,
      sourceImagePersistentLearningForbidden:true,
      unseenGeometryAndMotionRemainCreativeProposals:true,
      productionVerified:false,
      freeSourceCandidateIds:freezeList(freeSourceCandidateIds),
      freeSourceAvailable:freeSourceCandidateIds.length>0,
      resolutionOrder:freezeList(executionLibraryPlan.reuseResolutionOrder||libraryAutomation.reuseResolutionOrder||['REUSE_EXISTING','DERIVE_VARIANT','RECOMBINE_EXISTING','LICENSE_VERIFIED_FREE_SOURCE_ADAPT','NEW_AUTHORING']),
      styleExpressionAdaptationRequired:true,
      styleExpressionAxisIds:freezeList(INTERNAL_ASSET_STYLE_EXPRESSION_DOMAIN_BINDINGS[domain]||[]),
      styleExpression:taskStyleExpression,
      referenceStyleSuggestion:freeze({...referenceStyleSuggestion}),
      conceptStyleLockWins:true,
      referenceWorklistOrder:index+1
    });
  }));
  const effectiveNextVolumeActions=freezeList(
    (activeNextVolumeActions.length>0||taskLocalReferenceVolumeActions.length>0)
      ?[
        ...taskLocalReferenceVolumeActions,
        ...activeNextVolumeActions.filter(row=>!referenceDrivenAssetIdeas.some(idea=>idea.ideaId===row?.ideaId))
      ].slice(0,Number(executionLibraryPlan.taskReferenceOverlayWorklistLimit||libraryAutomation.taskReferenceOverlayWorklistLimit||8192)).map((row,index)=>{
        const domain=clean(row?.domain).toUpperCase();
        return freeze({
          ...row,
          styleExpressionAdaptationRequired:true,
          styleExpressionAxisIds:freezeList(INTERNAL_ASSET_STYLE_EXPRESSION_DOMAIN_BINDINGS[domain]||row?.styleExpressionAxisIds||[]),
          styleExpression:taskStyleExpression,
          conceptStyleLockWins:true,
          worklistOrder:index+1
        });
      })
      :[]
  );
  // [검증·적용 전용] 바이브는 기존 실물 에셋을 재사용한다. 자동 신규 모델 제작을 예약하지 않는다.
  const applicableVolumeActions=effectiveNextVolumeActions.filter(row=>
    Number(row.internalReuseCandidateCount||0)>0||row.freeSourceAvailable===true
  );
  const primaryVolumeAction=applicableVolumeActions[0]||null;
  const primaryVolumeDecision=primaryVolumeAction?'ADAPT':'HOLD';
  // [지속 퀄리티업] 실측된 기존 에셋 개선이 있으면 새 자산 수량·참고 이미지 작업보다 우선한다.
  // 참고 이미지는 작업 오버레이에 보존하고, 별도 큐나 제작 루프는 만들지 않는다.
  const effectiveAutonomousNextAction=internalLibraryEvolution.nextQualityActions.length>0
    ?freeze({
      kind:'ASSET_SUPPLY_DECISION',
      action:'IMPROVE',
      phase:'QUALITY_UP_1000',
      selection:internalLibraryEvolution.qualityUpPolicy.selection,
      workingBandMin:internalLibraryEvolution.qualityUpPolicy.workingBandMin,
      target:internalLibraryEvolution.qualityUpPolicy.target,
      item:internalLibraryEvolution.nextQualityActions[0]||null,
      continueWithoutHuman:true
    })
    :primaryVolumeAction
      ?freeze({
        kind:'ASSET_SUPPLY_DECISION',
        action:primaryVolumeDecision,
        phase:'VOLUME_UP',
        item:primaryVolumeAction,
        continueAfterCompletion:true,
        continueWithoutHuman:true
      })
      :freeze({
        kind:'ASSET_SUPPLY_DECISION',
        action:'HOLD',
        phase:'HOLD',
        reason:'NO_CURRENT_GAME_DEMAND_OR_SAFE_INDEPENDENT_WORK',
        continueWithoutHuman:true
      });
  const effectiveInternalLibraryEvolution=freeze({
    ...internalLibraryEvolution,
    phase:effectiveAutonomousNextAction.phase,
    nextVolumeActions:freezeList(applicableVolumeActions),
    activeNextVolumeAction:primaryVolumeAction,
    activeDetailImprovement:effectiveAutonomousNextAction.phase==='QUALITY_UP_1000'
      ?internalLibraryEvolution.nextQualityActions[0]||null
      :internalLibraryEvolution.nextQualityActions.find(row=>row.assetId===primaryVolumeAction?.detailImprovementAssetId)||null,
    autonomousNextAction:effectiveAutonomousNextAction,
    worklistSource:taskLocalReferenceVolumeActions.length
      ?'TASK_REFERENCE_IMAGE_OVERLAY_ON_'+internalLibraryEvolution.worklistSource
      :internalLibraryEvolution.worklistSource,
    taskLocalReferenceActionCount:taskLocalReferenceVolumeActions.length,
    referenceImageObservationOverlay:taskLocalReferenceVolumeActions.length>0,
    referenceImageIdeasPersisted:false,
    rawReferenceImagePersisted:false,
    styleExpressionRequiredForAllDomains:true,
    styleExpression:taskStyleExpression,
    styleExpressionDomainBindings:freeze(INTERNAL_ASSET_STYLE_EXPRESSION_DOMAIN_BINDINGS),
    photoReferenceMaySuggestButNotOverrideConceptLock:true,
    volumeTargetsAdvisoryOnly:true,
    safeWorkShortageMayLeaveSlotsIdle:true,
    recommendedVolumeBlocksQuality:false,
    decisionVocabulary:ASSET_SUPPLY_DECISIONS
  });
  const npcCustomizationPopulation=characterCustomizationRequested?createVibeNpcCustomizationPopulation({
    count:Number(task.npcCustomization?.previewCount||task.characterCustomization?.npcPreviewCount||48),
    seed:clean(task.gameId||task.characterCustomization?.seed||'npc-population'),
    roles:Array.isArray(task.npcCustomization?.roles)?task.npcCustomization.roles:Array.isArray(task.npcRoles)?task.npcRoles:[],
    regions:Array.isArray(task.npcCustomization?.regions)?task.npcCustomization.regions:Array.isArray(task.regions)?task.regions:[],
    species:Array.isArray(task.npcCustomization?.species)?task.npcCustomization.species:Array.isArray(task.species)?task.species:[]
  }):null;
  const selector=planAssetApplication({
    prompt:request,
    manifest:manifestInput,
    presetCatalog:presetInput,
    rebuild:/FULL_WEB_GAME_REBUILD/i.test(request)
  });
  const decisions=freezeList((selector.binding||[]).map(binding=>decisionFor(selector,resolvedTarget,binding,manifestInput,{task,requestedConcept,repoRoot})));
  const highEnd=highEndVisualContract(repoRoot);
  const highEndActive=highEnd?.status==='ACTIVE_EXECUTABLE_CONTRACT';
  const modelRouting=buildAssetModelRouting({task,request,decisions,highEndActive});
  // 현재 라이브러리와 실제 게임 소비 관계를 한번 결정한 뒤 네이티브 파생 제작에도 동일하게 사용한다.
  const assetSupplySummary=buildAssetSupplyDecisionSummary({
    gameId:task.gameId,
    target:resolvedTarget,
    request,
    requirements:flowAssetRequirements,
    registry:librarySync.sourceConsumerRegistry||companyRegistry,
    sharedOriginalArchives,
    actorOriginalSources,
    repoRoot,
    executionPlan:{...executionLibraryPlan,nextQualityActions:activeQualityActions,nextVolumeActions:referenceVolumeActions},
    sourceConsumerSummary:librarySync.sourceConsumerSync
  });
  const handoffCandidates=detailedAssetHandoff?.platformSelection?.[clean(resolvedTarget).toUpperCase()]?.candidates||[];
  const currentAssetIds=new Set((librarySync.sourceConsumerRegistry?.assets||companyRegistry.assets||[]).map(row=>clean(row?.id)));
  const detailedAssetCandidateReview=freeze({
    source:'DETAILED_DESIGN_REVALIDATION',
    registrySha256:clean(detailedAssetHandoff?.registrySha256)||null,
    candidateCount:handoffCandidates.length,
    candidates:freezeList(handoffCandidates.map(row=>freeze({
      assetId:clean(row?.assetId),family:clean(row?.family),roleEvidence:row?.roleEvidence||null,
      replacesCandidateAssetId:clean(row?.replacesCandidateAssetId)||null,
      stillInCurrentRegistry:currentAssetIds.has(clean(row?.assetId)),
      selectionState:'GRAPHICS_PRODUCTION_REVIEW_REQUIRED',
      automaticReplacementAuthorized:false,
      nativeRuntimeQaRequired:true
    }))),
    sourceBindingVerified:false,runtimeVerified:false
  });
  // 외부 오픈소스 알고리즘과 DCC 도구는 현재 그래픽 제작 단계의 검증 대상 입력이다.
  // 기존 중앙 승인 범위/상세 게임 설계/공용 에셋 원장 기반이며 실행·다운로드·게임 수정은 하지 않는다.
  const currentRoadmap=readJson(path.join(repoRoot,'company-learning','platform-release-roadmap.json'),null);
  const externalCustomization=planVibeExternalCustomization({
    request,gameId:currentGameId,target:resolvedTarget,
    requirements:flowAssetRequirements,
    assets:selectionRegistry?.assets||[],
    styleBible:approvedStyleBible,
    approvedDesign:verifiedDesign,
    approvedDesignFingerprint:verifiedDesign?clean(task.buildUpDirective?.designFingerprint):'',
    ownerScope:currentRoadmap?.ownerActiveDevelopmentScope20261009||null,
    sourceRevision:clean(task.sourceRevision||process.env.VIBE2_BASE_MAIN_SHA||process.env.GITHUB_SHA),
    sourceRoot:clean(task.sourceRoot||task.ownerSourceRoot||task.projectPath),
    executionSurface:clean(task.executionSurface||task.selectedExecutionSurface),
    unityWebDevelopment:task.unityWebDevelopment===true
  });
  const nativeAuthoringExecution=buildNativeAuthoringExecution({
    target:resolvedTarget,
    task,
    decisions,
    manifest:manifestInput,
    registry:selectionRegistry,
    assetSupplySummary,
    repoRoot,
    explicitRequestedTypes:selector.explicitRequestedTypes||[]
  });
  const companyLibrary=companyGraphicsLibraryContract(repoRoot);
  const companyLibraryActive=companyLibrary?.status==='ACTIVE_EXECUTABLE_CONTRACT';
  const directCount=decisions.filter(row=>row.directAuthoring.length>0).length;
  const reuseCount=decisions.filter(row=>row.reuseCandidates.length>0).length;
  const sameGameCount=decisions.filter(row=>row.sameGameCandidates.length>0).length;
  const companyCount=decisions.filter(row=>row.companyCandidates.length>0).length;
  const repositoryCount=decisions.filter(row=>row.repositoryCandidates.length>0).length;
  const externalCount=decisions.filter(row=>row.externalCandidates.length>0).length;
  const bootstrapSets=(selectionRegistry?.motionBootstrap?.sets||[]).map(row=>createCreatureMotionSetProfile({...row,verificationState:selectionRegistry?.motionBootstrap?.productionVerified===true?'VERIFIED_RUNTIME':'PREPARED_SEMANTIC'}));
  const motionAutoGapActive=companyLibrary?.autoMotionCoverageGapFill?.status==='ACTIVE_EXECUTABLE_CONTRACT';
  const requestUpper=request.toUpperCase();
  const universeContract=companyLibrary?.studioAssetUniverse||{};
  const universeActive=universeContract?.status==='ACTIVE_EXECUTABLE_CONTRACT';
  const familyRegex={
    CHARACTER:/CHARACTER|캐릭터|의상|복장|옷|갑옷|ARMOR|CLOTHING|HAIR|머리/i,
    CREATURE:/CREATURE|MONSTER|몬스터|몹|적|BOSS|보스|곤충|늑대|곰|거미|뱀|드래곤/i,
    BUILDING:/BUILDING|건물|집|마을|성|탑|신전|던전|실내|INTERIOR|ROOM/i,
    ENVIRONMENT:/ENVIRONMENT|배경|환경|숲|정글|사막|설원|눈|화산|늪|바이옴|BIOME/i,
    WEAPON:/WEAPON|무기|검|창|도끼|망치|활|총|지팡이/i,
    SKILL:/SKILL|스킬|마법|주문|CAST|PROJECTILE|BEAM|AOE/i,
    MATERIAL:/MATERIAL|재질|표면|금속|나무|돌|천|가죽/i,
    AUDIO:/AUDIO|SOUND|BGM|음악|소리|효과음/i,
    VFX:/VFX|이펙트|파티클|폭발|피격효과/i,
    UI:/UI|HUD|인벤토리|아이콘|버튼|맵/i,
    MOTION:/MOTION|ANIMATION|모션|동작|애니메이션/i,
    PROP:/PROP|소품|가구|상자|배럴|장식|작업대/i
  };
  const activeDemand=Object.fromEntries(Object.entries(DEFAULT_COVERAGE_BASELINES).map(([family,subs])=>[
    family,Object.fromEntries(Object.keys(subs).map(sub=>[sub,familyRegex[family]?.test(request)?1:0]))
  ]));
  const qualityEvidenceAxes=new Map();
  const selectionAssets=(selectionRegistry?.assets||[]).map(asset=>{
    const evidenceRef=clean(asset?.internalAuditEvidenceRef).replace(/^\//,'');
    if(!evidenceRef||!evidenceRef.startsWith('assets/')||evidenceRef.split('/').includes('..')||!evidenceRef.endsWith('.json'))return asset;
    if(!qualityEvidenceAxes.has(evidenceRef)){
      const evidence=readJson(path.join(repoRoot,evidenceRef),{});
      const axes=evidence?.sourceAudit?.axes;
      qualityEvidenceAxes.set(evidenceRef,axes&&typeof axes==='object'&&!Array.isArray(axes)?axes:null);
    }
    const axes=qualityEvidenceAxes.get(evidenceRef);
    return axes?{...asset,internalAuditEvidence:{...(asset?.internalAuditEvidence||{}),...axes},internalAuditEvidenceResolved:true}:asset;
  });
  const universeRepositoryAssets=[
    ...selectionAssets.filter(row=>clean(row.status).toUpperCase()==='REPO_ASSET'),
    ...(manifestBase?.assets||[]).map(row=>({...row,family:inferUniverseFamily(row),subfamily:clean(row.subfamily||row.type||(row.types||[])[0]).toUpperCase(),status:'REPO_ASSET'}))
  ].filter(row=>clean(row.family||row.category));
  const universeSignals={};
  const externalReadyFamilies=new Set();
  for(const row of selectionRegistry?.externalSources||[]){
    if(!/LICENSE_VERIFIED/.test(clean(row?.status).toUpperCase())||row?.gameUseForbidden===true||row?.automaticAcquisitionWhenSelected===false
      ||!/^(?:CC0(?:-1\.0)?|CC0 1\.0 Universal)$/i.test(clean(row?.license)))continue;
    const categories=unique([row?.category,...(Array.isArray(row?.categories)?row.categories:[])]).map(value=>clean(value).toUpperCase());
    for(const category of categories)externalReadyFamilies.add(category);
    if(categories.some(category=>['ENVIRONMENT','PROP'].includes(category)))externalReadyFamilies.add('BUILDING');
    if(categories.some(category=>['VFX','ENVIRONMENT'].includes(category)))externalReadyFamilies.add('MATERIAL');
  }
  const verifiedReuseFamilies=new Set(selectionAssets
    .filter(row=>row.verifiedCompanyReusable===true)
    .map(row=>clean(row.category||row.family).toUpperCase())
    .filter(Boolean));
  for(const [family,subs] of Object.entries(DEFAULT_COVERAGE_BASELINES)){
    for(const subfamily of Object.keys(subs)){
      const key=family+':'+subfamily;
      universeSignals[key]={
        activeGameDemand:activeDemand[family]?.[subfamily]>0,
        gameConsumerCount:activeDemand[family]?.[subfamily]>0?1:0,
        playerVisibleFrequencyHigh:['CHARACTER','CREATURE','BUILDING','ENVIRONMENT','WEAPON','VFX','UI'].includes(family)&&activeDemand[family]?.[subfamily]>0,
        heroBossLandmark:/보스|BOSS|주인공|HERO|랜드마크|LANDMARK/i.test(request)&&['CHARACTER','CREATURE','BUILDING','ENVIRONMENT'].includes(family),
        externalSourceReady:externalReadyFamilies.has(family),
        verifiedReuseAvailable:verifiedReuseFamilies.has(family)
      };
    }
  }
  // 동적 연결: 같은 파일은 한 번만 읽고 현재 바이트 지문을 선택 스냅샷에 함께 묶는다.
  const sourceHashes=new Map();
  let repoRootReal='';
  try{repoRootReal=fs.realpathSync(repoRoot);}catch{}
  const sourceBoundAssets=selectionAssets.map(asset=>{
    const evidenceRef=clean(asset?.internalAuditEvidenceRef).replace(/^\//,'');
    const files=unique([
      ...(asset.sourceFiles?.length?asset.sourceFiles:[asset.path]),
      ...(evidenceRef&&evidenceRef.startsWith('assets/')&&evidenceRef.endsWith('.json')&&!evidenceRef.split('/').includes('..')?[evidenceRef]:[])
    ])
      .map(file=>file.replace(/^\//,''))
      .filter(file=>file.startsWith('assets/')&&!file.split('/').includes('..')).sort();
    for(const file of files){
      if(sourceHashes.has(file))continue;
      let hash=null;
      try{
        const real=fs.realpathSync(path.resolve(repoRoot,file));
        if(repoRootReal&&real.startsWith(repoRootReal+path.sep))hash=crypto.createHash('sha256').update(fs.readFileSync(real)).digest('hex');
      }catch{}
      sourceHashes.set(file,hash);
    }
    return {...asset,
      sourceFiles:freezeList(files),
      sourceContentFingerprint:files.length?crypto.createHash('sha256').update(JSON.stringify(files.map(file=>[file,sourceHashes.get(file)]))).digest('hex'):null,
      sourceFilesPresent:files.length?files.every(file=>sourceHashes.get(file)!==null):null,
      internalAuditEvidenceResolved:asset?.internalAuditEvidenceResolved===true
    };
  });
  const studioUniversePlan=universeActive?createStudioAssetUniversePlan({
    libraryVersion:Number(selectionRegistry?.version)||0,
    librarySnapshotId:'sha256:'+crypto.createHash('sha256').update(JSON.stringify({registry:selectionRegistry,sourceBoundAssets,repositoryAssets:universeRepositoryAssets})).digest('hex'),
    expectedSnapshotId:clean(task.expectedAssetLibrarySnapshotId),
    assets:sourceBoundAssets,
    repositoryAssets:universeRepositoryAssets,
    externalSources:selectionRegistry?.externalSources||[],
    activeDemand,
    signalsByKey:universeSignals,
    platform:resolvedTarget.toUpperCase(),
    styleFamily:clean(task.styleFamily||task.style)||requestedConcept.styles?.[0]?.family||'STYLIZED_FANTASY',
    concept:requestedConcept,
    gameId:clean(task.gameId),
    worldDna:task.worldDna||task.mapDna||{},
    languages:task.visualLanguages||{},
    requirements:flowAssetRequirements,
    usageByAsset:task.assetUsageById||{},
    futureGameDemands:Array.isArray(task.futureGameDemands)?task.futureGameDemands:[],
    usageEvents:Array.isArray(task.assetUsageEvents)?task.assetUsageEvents:[],
    baseMaterialFamilies:selectionRegistry?.baseMaterialLibrary?.families||{},
    baseMaterialUsageByAtom:task.baseMaterialUsageByAtom||{},
    styleBible:task.styleBible||{},
    customizationRecipes:Array.isArray(task.assetCustomization?.recipes)?task.assetCustomization.recipes:[],
    customizationContract:companyLibrary?.composableBaseMaterialLibrary?.customization||null,
    qualityEvidenceByAsset:task.assetQualityEvidenceById||{},
    heroAssetIds:Array.isArray(task.heroAssetIds)?task.heroAssetIds:[],
    familyOutputsByAsset:task.assetFamilyOutputsById||{}
  }):null;
  // [모든 게임 자산 자동 연결] 기존 BUILD_UP 선택/실소비자 증거를 한 작업 단위로 결합한다.
  // 현재 게임에 승인된 자산 요구만 처리하고, 이미 연결된 자산은 중복 제작하지 않는다.
  const actualGameConsumerIds=new Set((librarySync.sourceConsumerBindings||[])
    .filter(row=>row.gameId===currentGameId&&row.sourceBound===true)
    .map(row=>clean(row.assetId)));
  const automaticBindingTargets=(studioUniversePlan?.loadout?.selections||[])
    .filter(row=>row.required!==false)
    .map(row=>{
      const assetId=clean(row.assetId),sourceBound=Boolean(assetId&&actualGameConsumerIds.has(assetId));
      // 이름·장부 등록만으로 연결하지 않는다. 원본 파일 증거와 native 사용 적격성을 함께 검사한다.
      const sourceMaterialized=row.sourceFilesPresent===true&&Boolean((row.sourceFiles||[]).length)
        &&Boolean(clean(row.sourceContentFingerprint));
      const nativeSelectionReady=row.verified===true
        &&(row.directBindingReady===true||row.adaptationReady===true);
      const status=!assetId||row.unresolved===true?'AUTHORING_REQUIRED'
        :!sourceMaterialized?'SOURCE_ASSET_REQUIRED'
        :!nativeSelectionReady?'SOURCE_BINDING_PROVENANCE_REQUIRED'
        :sourceBound?'SOURCE_BOUND_RUNTIME_QA_REQUIRED'
        :'NATIVE_SOURCE_BINDING_REQUIRED';
      return freeze({
        requirementId:clean(row.requirementId)||null,assetId:assetId||null,
        family:clean(row.family),role:clean(row.role)||null,status,
        sourceBound,sourceFiles:freezeList(row.sourceFiles||[]),
        sourceHash:clean(row.sourceHash)||null,libraryVersion:Number(row.libraryVersion||0),
        sourceFilesPresent:row.sourceFilesPresent===true,
        sourceContentFingerprint:clean(row.sourceContentFingerprint)||null,
        verifiedLibraryCandidate:row.verified===true,nativeSelectionReady,
        nativeRuntimeVerified:false,
        repairOwner:status==='AUTHORING_REQUIRED'||status==='SOURCE_ASSET_REQUIRED'
          ?'EXISTING_ASSET_DEVELOPMENT':'EXISTING_GAME_SOURCE_WORKER',
        protectedGameplayAuthority:true
      });
    });
  // 상세 설계 후보는 기존 선택과 중복되지 않을 때만 기존 BUILD_UP 바인딩 대상으로 승격 검토한다.
  // 실소스·권리·플랫폼 QA가 없는 에셋의 자동 적용은 허용하지 않는다.
  const currentLibraryAssets=new Map((librarySync.sourceConsumerRegistry?.assets||companyRegistry.assets||[])
    .filter(row=>clean(row?.id)).map(row=>[clean(row.id),row]));
  // [직접 제작→게임 연결] 유효한 Blender 파생 메시를 기존 BUILD_UP 게임 워커에 전달한다.
  // PREPARED 자산은 회사 검증 원본이 아니므로 실제 네이티브 import/화면/모바일 QA 전에는 적용·승격 금지.
  const preparedNativeImportTargets=freezeList([...currentLibraryAssets.values()]
    .filter(asset=>clean(asset?.parentSourceId)
      &&(asset?.intendedConsumerGameIds||[]).includes(currentGameId)
      &&(asset?.preparedForPlatforms||[]).includes(resolvedTarget.toUpperCase())
      &&asset?.runtimeVerificationState==='STATIC_BLENDER_QA_PASS_NATIVE_RUNTIME_PENDING'
      &&asset?.productionVerified===false&&asset?.nativeRuntimeVerified===false
      &&/^[a-f0-9]{64}$/i.test(clean(asset?.artifactHash))
      &&/^[a-f0-9]{64}$/i.test(clean(asset?.masterGlbHash))
      &&clean(asset?.path).startsWith('assets/generated/'+resolvedTarget+'/'+currentGameId+'/')
      &&clean(asset?.evidenceRef)&&clean(asset?.applicationRef))
    .map(asset=>freeze({
      requirementId:null,assetId:clean(asset.id),family:clean(asset.family),
      role:clean(asset.role)||null,status:'NATIVE_IMPORT_AND_RUNTIME_QA_REQUIRED',
      sourceBound:actualGameConsumerIds.has(clean(asset.id)),
      sourceFiles:freezeList([clean(asset.path),clean(asset.masterGlb)]),
      sourceHash:clean(asset.sourceHash),artifactHash:clean(asset.artifactHash),
      masterGlbHash:clean(asset.masterGlbHash),
      sourceFilesPresent:true,sourceContentFingerprint:clean(asset.artifactHash),
      libraryVersion:Number(companyRegistry.version||0),
      verifiedLibraryCandidate:false,nativeSelectionReady:false,nativeRuntimeVerified:false,
      parentSourceId:clean(asset.parentSourceId),evidenceRef:clean(asset.evidenceRef),
      applicationRef:clean(asset.applicationRef),
      repairOwner:'EXISTING_GAME_SOURCE_WORKER',
      nativeAssetImportRequired:true,independentRuntimeVisualAndMobileQaRequired:true,
      protectedGameplayAuthority:true,automaticReplacementAuthorized:false
    })));
  const existingSelectionKeys=new Set([...automaticBindingTargets,...preparedNativeImportTargets].map(row=>clean(row.assetId)));
  const detailedBindingTargets=freezeList(detailedAssetCandidateReview.candidates
    .filter(row=>row.stillInCurrentRegistry&&row.assetId&&!existingSelectionKeys.has(row.assetId))
    .map(row=>{
      const asset=currentLibraryAssets.get(row.assetId);
      const sourceFiles=(Array.isArray(asset?.sourceFiles)?asset.sourceFiles:[])
        .map(file=>typeof file==='string'?file:file?.path).map(clean).filter(Boolean);
      const sourceBound=actualGameConsumerIds.has(row.assetId);
      const sourceBinding=(librarySync.sourceConsumerBindings||[]).find(binding=>
        binding.gameId===currentGameId&&clean(binding.assetId)===row.assetId&&binding.sourceBound===true);
      const currentMasterGlbHash=clean(asset?.masterGlbHash||asset?.masterGlbSha256||asset?.masterSourceHash)||null;
      const consumerAppliedMasterHash=clean(sourceBinding?.appliedMasterGlbHash)||null;
      const masterUpgradeProvenanceRequired=Boolean(sourceBound&&currentMasterGlbHash&&!consumerAppliedMasterHash);
      const masterUpgradeReviewRequired=Boolean(sourceBound&&currentMasterGlbHash&&consumerAppliedMasterHash
        &&consumerAppliedMasterHash!==currentMasterGlbHash);
      const compatible=assetSupplyCandidateAllowed(asset,resolvedTarget);
      const eligibleForNativeBinding=sourceFiles.length>0&&asset?.productionVerified===true&&asset?.rightsPass===true;
      const status=!compatible?'ASSET_REPAIR_REQUIRED'
        :masterUpgradeProvenanceRequired?'SOURCE_BINDING_PROVENANCE_REQUIRED'
        :masterUpgradeReviewRequired?(eligibleForNativeBinding?'NATIVE_SOURCE_BINDING_REQUIRED':'SOURCE_ASSET_REQUIRED')
        :sourceBound?'SOURCE_BOUND_RUNTIME_QA_REQUIRED'
        :eligibleForNativeBinding?'NATIVE_SOURCE_BINDING_REQUIRED':'SOURCE_ASSET_REQUIRED';
      return freeze({requirementId:null,assetId:row.assetId,family:row.family,
        role:clean(asset?.role||asset?.subfamily)||null,status,sourceBound,
        sourceFiles:freezeList(sourceFiles),sourceHash:clean(asset?.sourceHash)||null,
        libraryVersion:Number(companyRegistry.version||0),nativeRuntimeVerified:false,
        repairOwner:status==='NATIVE_SOURCE_BINDING_REQUIRED'||status==='SOURCE_BINDING_PROVENANCE_REQUIRED'
          ?'EXISTING_GAME_SOURCE_WORKER':'EXISTING_ASSET_DEVELOPMENT',
        protectedGameplayAuthority:true,detailedDesignCandidate:true,
        roleAndPlatformRevalidationRequired:true,automaticReplacementAuthorized:false,
        currentMasterGlbHash,consumerAppliedMasterHash,masterUpgradeReviewRequired,masterUpgradeProvenanceRequired,
        masterUpgradePolicy:'REVALIDATE_AND_REBIND_THROUGH_EXISTING_BUILD_UP_NO_ASSUMED_RUNTIME_PASS',
        replacesCandidateAssetId:row.replacesCandidateAssetId||null
      });
    }));
  // [자산 바인딩] 기존 선별 후보를 동일 BUILD_UP 목록에 먼저 편입하고,
  // 준비된 네이티브 자산은 중복 ID 없이 추가한다. 권리·원본·실게임 QA 권한은 유지.
  automaticBindingTargets.push(...detailedBindingTargets);
  automaticBindingTargets.push(...preparedNativeImportTargets.filter(row=>
    !automaticBindingTargets.some(existing=>existing.assetId===row.assetId)));
  const automaticAssetBindingWork=freeze({
    version:1,enabled:Boolean(currentGameId)&&['roblox','unity','web'].includes(resolvedTarget),
    trigger:'EVERY_EXISTING_BUILD_UP',gameId:currentGameId||null,target:resolvedTarget,
    sourceConsumerScanCompleted:librarySync.sourceConsumerSync?.scannedGameCount>0,
    actualSourceBoundCount:actualGameConsumerIds.size,
    selectedRequirementCount:automaticBindingTargets.length,
    pendingSourceBindingCount:automaticBindingTargets.filter(row=>row.status==='NATIVE_SOURCE_BINDING_REQUIRED').length,
    preparedNativeImportCount:automaticBindingTargets.filter(row=>row.status==='NATIVE_IMPORT_AND_RUNTIME_QA_REQUIRED').length,
    provenanceRequiredCount:automaticBindingTargets.filter(row=>row.status==='SOURCE_BINDING_PROVENANCE_REQUIRED').length,
    authoringRequiredCount:automaticBindingTargets.filter(row=>['AUTHORING_REQUIRED','SOURCE_ASSET_REQUIRED'].includes(row.status)).length,
    runtimeQaRequiredCount:automaticBindingTargets.filter(row=>row.status==='SOURCE_BOUND_RUNTIME_QA_REQUIRED').length,
    glbMasterUpgradeCount:automaticBindingTargets.filter(row=>row.masterUpgradeReviewRequired===true).length,
    glbAppliedVersionProvenanceRequiredCount:automaticBindingTargets.filter(row=>row.masterUpgradeProvenanceRequired===true).length,
    targets:freezeList(automaticBindingTargets),
    selectedRequirementsOnly:true,noParallelPipeline:true,noNewQueue:true,
    existingGraphicsProductionAndBuildUp:true,
    preserveGameRulesSaveAndNetwork:true,sourceOnlyCannotProveRuntime:true,
    verifiedRuntimeEvidenceRequiredBeforePositiveLearning:true
  });
  const robloxAssetSelectionProfile=resolvedTarget==='roblox'
    ?robloxCurrentAssetSelectionProfile({repoRoot,gameId:task.gameId})
    :Object.freeze({genre:'',subgenre:''});
  const baseMaterialLoadout=buildComposableBaseMaterialLoadout({
    companyRegistry:selectionRegistry,studioUniversePlan,decisions,gameId:clean(task.gameId),target:resolvedTarget,request,
    robloxProfile:robloxAssetSelectionProfile
  });
  const allGameDynamicLibraryBinding=buildAllGameDynamicLibraryBindingPlan({
    companyRegistry:selectionRegistry,target:resolvedTarget,gameId:task.gameId,baseMaterialLoadout
  });
  // 원형 교체는 기존 자동 바인딩 작업과 같은 라이브러리 스냅샷을 사용한다.
  // 후보 선택은 역할 적합성 검토용이며 다운로드·게시·실행 완료를 뜻하지 않는다.
  const optimization=task.buildUpDirective?.visualBuildUpDirective?.nativeOptimization;
  const brickRequested=/레고\s*재질|브릭\s*장난감|브릭\s*스타일|lego|brick[\s_-]*(?:toy|style|material)/i.test(request);
  const nativeOptimizationWork=resolvedTarget==='roblox'&&optimization?.enabled===true?freeze({
    ...optimization,
    materialStyle:brickRequested?'BRICK_TOY':'CURRENT_GAME_STYLE',
    brickRequestRecognized:brickRequested,
    materialApplication:brickRequested?'EXISTING_MESH_SURFACE_NO_EXTRA_PARTS':'SHARED_GAME_STYLE_MATERIALS',
    libraryVersion:allGameDynamicLibraryBinding.libraryVersion,
    libraryFingerprint:allGameDynamicLibraryBinding.fingerprint,
    repairOwner:'EXISTING_GAME_SOURCE_WORKER',
    sameBuildMobileMotionPhysicsQaRequired:true,runtimeVerified:false
  }):null;
  const familyAssetOptimization=buildVibeFamilyAssetOptimizationHandoff({
    gameId:currentGameId,target:resolvedTarget,
    automaticBindingWork:automaticAssetBindingWork,dynamicLibrary:allGameDynamicLibraryBinding
  });
  const primitiveReplacement=task.buildUpDirective?.visualBuildUpDirective?.primitiveReplacement;
  const primitiveReplacementWork=resolvedTarget==='roblox'&&primitiveReplacement?.enabled===true?freeze({
    ...primitiveReplacement,
    libraryVersion:allGameDynamicLibraryBinding.libraryVersion,
    libraryFingerprint:allGameDynamicLibraryBinding.fingerprint,
    familyCandidates:freeze(Object.fromEntries(Object.entries(allGameDynamicLibraryBinding.familyCandidates)
      .map(([family,rows])=>[family,freezeList(rows.filter(row=>row.cc0LightAdaptation?.sourceState==='DERIVATIVE_INPUT_CANDIDATE')
        .map(row=>freeze({assetId:row.assetId,path:row.path,sourceHash:row.sourceHash,applicationMode:row.applicationMode,role:row.role})))]))),
    nearestSimilarAssetAllowed:true,exactRoleOrStyleMatchRequired:false,
    rigAndPlatformCompatibilityRequired:true,
    repairOwner:'EXISTING_GAME_SOURCE_WORKER',
    missingAssetOwner:'EXISTING_ASSET_DEVELOPMENT',
    completion:'EXACT_BUILD_RUNTIME_QA_REQUIRED',runtimeVerified:false
  }):null;
  const motionStyle=deriveMotionStyleVariant({
    style:studioUniversePlan?.styleBible?.profileKey||requestedConcept.styles?.[0]?.family||'STYLIZED_FANTASY',
    styles:requestedConcept.styles,modifiers:task.motionStyleModifiers||{}
  });
  // 기존 GRAPHICS_PRODUCTION 플래너가 공용 계열·종족의 동작 원본을 장르별로 요청한다.
  // 게임별 판정/체력/쿨다운과 저장은 건드리지 않는다. 알 수 없는 장르는 자동으로 RPG로 바꾸지 않는다.
  const sharedMotionGenre=resolveCommonMotionGenre(
    task.commonMotionGenre||task.genre||task.gameplayGenre||task.designGenre
    ||task.gameplaySketch?.genre||task.flowArchitecture?.genre||robloxAssetSelectionProfile.genre
  );
  const sharedMotionGenreValid=Boolean(COMMON_GENRE_MOTION_CONTEXTS[sharedMotionGenre]);
  // 설계/역할/에셋 요구에서 실존하는 공용 원형만 선택한다. 미등록 역할을 임의 직업으로 포장하지 않는다.
  const careerInputs=[
    task.commonCareerId,
    ...(Array.isArray(task.commonCareerIds)?task.commonCareerIds:[]),
    ...(Array.isArray(task.characterCareerIds)?task.characterCareerIds:[]),
    ...(Array.isArray(task.playerClasses)?task.playerClasses:[]),
    ...(Array.isArray(task.npcRoles)?task.npcRoles:[]),
    ...flowAssetRequirements.filter(row=>row.family==='CHARACTER')
      .map(row=>row.careerId||row.classId||row.professionId||row.characterCareerId)
  ].filter(Boolean);
  const monsterInputs=[
    task.commonMonsterSpeciesId,
    ...(Array.isArray(task.commonMonsterSpeciesIds)?task.commonMonsterSpeciesIds:[]),
    ...(Array.isArray(task.monsterSpeciesIds)?task.monsterSpeciesIds:[]),
    ...(Array.isArray(task.enemySpecies)?task.enemySpecies:[]),
    ...(Array.isArray(task.monsters)?task.monsters:[]),
    ...(Array.isArray(task.species)?task.species:[]),
    ...flowAssetRequirements.filter(row=>row.family==='CREATURE')
      .map(row=>row.speciesId||row.monsterSpeciesId||row.creatureId)
  ].filter(Boolean);
  const careerIds=unique(careerInputs.map(value=>clean(typeof value==='object'
    ?value.careerId||value.classId||value.professionId||value.id||value.role
    :value).toUpperCase().replace(/[\\s-]+/g,'_')).filter(Boolean));
  const monsterIds=unique(monsterInputs.map(value=>clean(typeof value==='object'
    ?value.speciesId||value.monsterSpeciesId||value.creatureId||value.id||value.species
    :value).toUpperCase().replace(/[\\s-]+/g,'_')).filter(Boolean));
  const sharedMotionUnresolvedCareers=freezeList(careerIds.filter(id=>!COMMON_CAREER_MOTION_HIERARCHY[id]));
  const sharedMotionUnresolvedSpecies=freezeList(monsterIds.filter(id=>!COMMON_MONSTER_ACTION_SPECIES[id]));
  const sharedMotionCareers=freezeList(sharedMotionGenreValid?careerIds
    .filter(id=>COMMON_CAREER_MOTION_HIERARCHY[id])
    .map(id=>{
      const role=careerInputs.find(row=>row&&typeof row==='object'
        &&clean(row.careerId||row.classId||row.professionId||row.id||row.role).toUpperCase().replace(/[\\s-]+/g,'_')===id)||{};
      return createCommonCareerMotionLoadout({
        careerId:id,genre:sharedMotionGenre,platform:resolvedTarget.toUpperCase(),
        bodyPlan:role.bodyPlan||task.characterBodyPlan||task.bodyPlan||'HUMANOID',
        rigProfile:role.rigProfile||task.characterRigProfile||task.rigProfile||'HUMANOID',
        weaponFamily:role.weaponFamily||(careerIds.length===1?task.characterWeaponFamily||'':''),
        styleFamily:role.styleFamily||task.styleFamily||'STYLIZED_FANTASY'
      });
    }):[]);
  const sharedMotionMonsters=freezeList(sharedMotionGenreValid?monsterIds
    .filter(id=>COMMON_MONSTER_ACTION_SPECIES[id])
    .map(id=>{
      const role=monsterInputs.find(row=>row&&typeof row==='object'
        &&clean(row.speciesId||row.monsterSpeciesId||row.creatureId||row.id||row.species).toUpperCase().replace(/[\\s-]+/g,'_')===id)||{};
      return createCommonMonsterActionLoadout({
        speciesId:id,genre:sharedMotionGenre,platform:resolvedTarget.toUpperCase(),
        bodyPlan:role.bodyPlan||(monsterIds.length===1?task.monsterBodyPlan||'':''),
        rigProfile:role.rigProfile||(monsterIds.length===1?task.monsterRigProfile||'':''),
        styleFamily:role.styleFamily||task.styleFamily||'STYLIZED_FANTASY',
        tier:role.tier||role.motionTier||task.commonMonsterMotionTier||'NORMAL'
      });
    }):[]);
  const sharedMotionCareer=sharedMotionCareers[0]||null;
  const sharedMotionMonster=sharedMotionMonsters[0]||null;
  const sharedMotionRequestState=!careerIds.length&&!monsterIds.length?'NOT_REQUESTED'
    :!sharedMotionGenreValid?'GENRE_MAPPING_REQUIRED'
    :sharedMotionUnresolvedCareers.length||sharedMotionUnresolvedSpecies.length
      ?(sharedMotionCareers.length||sharedMotionMonsters.length?'PARTIAL_ARCHETYPE_GAP':'ARCHETYPE_SOURCE_GAP')
      :'PREPARED_SEMANTIC_RUNTIME_UNVERIFIED';

  const assetSynchronization=['unity','web'].includes(resolvedTarget)&&studioUniversePlan?.customization?synchronizeAssetCustomization({
    document:sharedCustomizationDocument,
    currentDocument:currentCustomizationDocument,
    baseRevision:task.assetCustomization?.baseRevision??0,
    gameId:clean(task.gameId),platform:resolvedTarget,
    assets:[...universeRepositoryAssets,...(selectionRegistry?.assets||[])],
    customization:studioUniversePlan.customization,styleBible:studioUniversePlan.styleBible,motionStyle,
    motionBindings:task.assetCustomization?.motionBindings||[]
  }):null;
  const motionAutoFillPlans=motionAutoGapActive?bootstrapSets.map(profile=>{
    const usage={
      activeGameConsumer:Boolean(profile.archetype&&requestUpper.includes(profile.archetype)),
      heroOrBoss:/BOSS/.test(profile.bodyPlan)||requestUpper.includes('BOSS')||requestUpper.includes('보스'),
      gameConsumerCount:Boolean(profile.archetype&&requestUpper.includes(profile.archetype))?1:0,
      playerVisibleFrequencyHigh:Boolean(profile.archetype&&requestUpper.includes(profile.archetype)),
      combatCritical:true,
      externalSourceReady:(selectionRegistry?.externalSources||[]).some(row=>clean(row.category).toUpperCase()==='MOTION'&&/LICENSE_VERIFIED/.test(clean(row.status).toUpperCase())
        &&row.gameUseForbidden!==true&&row.automaticAcquisitionWhenSelected!==false&&/^(?:CC0(?:-1\.0)?|CC0 1\.0 Universal)$/i.test(clean(row.license)))
    };
    const gapPlan=buildAutomaticMotionGapFillPlan({
      profile,
      librarySets:bootstrapSets,
      externalSources:selectionRegistry?.externalSources||[],
      usage,
      requirements:companyLibrary?.autoMotionCoverageGapFill?.baselineMinimums||{},
      platform:resolvedTarget.toUpperCase()
    });
    const prepared=applySemanticGapPreparation({profile,gapPlan});
    return freeze({
      id:profile.id,
      archetype:profile.archetype,
      complete:gapPlan.audit.complete,
      verifiedComplete:gapPlan.audit.verifiedComplete,
      gapCount:gapPlan.audit.gaps.length+gapPlan.audit.requiredRoleGaps.length,
      missingSlots:gapPlan.audit.gaps.reduce((n,row)=>n+row.missing,0)+gapPlan.audit.requiredRoleGaps.length,
      topPriority:gapPlan.actions[0]?.priority||0,
      actionRoutes:freezeList(unique(gapPlan.actions.map(row=>row.route))),
      semanticSeeds:freezeList(gapPlan.actions.flatMap(row=>row.semanticSeeds||[])),
      preparedMotionCount:prepared.profile.motionIds.length,
      productionVerified:prepared.productionVerified===true
    });
  }):[];
  const prioritizedMotionAutoFillPlans=[...motionAutoFillPlans].sort((a,b)=>b.topPriority-a.topPriority||b.missingSlots-a.missingSlots||a.id.localeCompare(b.id));
  const autoRuntimeVisualReview=task.assetRuntimeVisualReview?null:discoverRuntimeVisualEvidence({task,target:resolvedTarget});
  const runtimeVisualReviewInput=task.assetRuntimeVisualReview||autoRuntimeVisualReview;
  const traceAsset=task.motionContinuityTrace?[...universeRepositoryAssets,...(selectionRegistry?.assets||[])].find(asset=>asset.id===task.motionContinuityTrace.assetId):null;
  const motionContinuityAudit=task.motionContinuityTrace?{
    ...auditMotionContinuityTrace({...task.motionContinuityTrace,
      expectedSourceHash:clean(traceAsset?.sourceHash||traceAsset?.contentHash||traceAsset?.sha256),
      requiredDetailChannels:traceAsset?.motionQA?.requiredDetailChannels??task.motionContinuityTrace.requiredDetailChannels,
      limits:{...task.motionContinuityTrace.limits,...traceAsset?.motionQA?.limits}
    }),assetId:clean(task.motionContinuityTrace.assetId)
  }:null;
  const runtimeVisualEvidence=task.runtimeVisualEvidence&&typeof task.runtimeVisualEvidence==='object'?task.runtimeVisualEvidence:null;
  const runtimeVisualAudit=runtimeVisualEvidence?auditVibeRuntimeVisualEvidence(runtimeVisualEvidence):null;
  const runtimeBeforeAfterAudit=runtimeVisualEvidence?.visualRegression?auditVibeRuntimeBeforeAfterComparison(runtimeVisualEvidence.visualRegression):null;
  const runtimeVisualRepair=runtimeVisualAudit&&!runtimeVisualAudit.pass?freeze({
    status:'RUNTIME_VISUAL_REPAIR_REQUIRED',
    sourceRevision:clean(task.sourceRevision||runtimeVisualEvidence?.sourceRevision||runtimeVisualEvidence?.candidateRevision)||null,
    candidateRevision:clean(runtimeVisualEvidence?.candidateRevision)||null,
    defects:freezeList(runtimeVisualAudit.repairTargets||[]),
    reasons:freezeList(runtimeVisualAudit.reasons||[]),
    interfaceMissing:freezeList(runtimeVisualAudit.interfaceCoverage?.missing||[]),
    sceneObjectsMissing:freezeList(runtimeVisualAudit.sceneObjectCoverage?.missing||[]),
    beforeAfter:runtimeBeforeAfterAudit,
    artDirectionReview:runtimeVisualAudit.artDirectionReview||null,
    concreteArtRepairTargets:freezeList((runtimeVisualAudit.repairTargets||[]).filter(row=>row.surface==='ART_DIRECTION'&&row.sourcePath&&row.targetId&&row.property)),
    preserve:freezeList(['GAMEPLAY_VALUES','SAVE_MEANING','MULTIPLAYER_AUTHORITY','HIT_TIMING','QUEST_AND_PROGRESS_RULES','UNRELATED_VISUAL_SYSTEMS']),
    repairMode:'AFFECTED_VISUAL_RESPONSIBILITY_ONLY',
    sameCaptureConditionsRequired:true,
    recaptureAfterMutation:true,
    runtimeReobservationRequiredToClose:true,
    declarationOnlyClosureForbidden:true
  }):null;
  const engineMeasurementCapture=freeze({
    required:Boolean(motionContinuityAudit||runtimeVisualRepair),
    status:task.engineMeasurementCapture&&typeof task.engineMeasurementCapture==='object'?'BOUND':'CAPTURE_REQUIRED_WHEN_RELEVANT',
    evidence:task.engineMeasurementCapture&&typeof task.engineMeasurementCapture==='object'?freeze({...task.engineMeasurementCapture}):null,
    automaticCaptureClaimed:task.engineMeasurementCapture?.automatic===true,
    missingCaptureRemainsUnverified:true,
    sourceAndCaptureHashBindingRequired:true
  });
  const assetCustomization=assetSynchronization?.customization
    ?freeze({...studioUniversePlan.customization,items:assetSynchronization.customization.items,unresolvedCount:assetSynchronization.customization.unresolvedCount})
    :studioUniversePlan?.customization||null;
  const runtimeVisualReview=runtimeVisualReviewInput?createAssetRuntimeVisualReviewPlan({
    ...runtimeVisualReviewInput,
    sourceRevision:runtimeVisualReviewInput.sourceRevision||task.sourceRevision||'',
    platforms:runtimeVisualReviewInput.platforms||[resolvedTarget.toUpperCase()]
  }):null;
  const mapDetailReconstruction=task.mapReconstruction?createVibeMapDetailReconstruction({
    sketch:task.mapReconstruction.sketch||{},assets:[...universeRepositoryAssets,...(selectionRegistry?.assets||[])],
    styleFamily:assetSynchronization?.document?.styleBible?.profileKey||studioUniversePlan?.styleBible?.profileKey,
    seed:task.mapReconstruction.seed||clean(task.gameId),
    gameId:clean(task.gameId),target:resolvedTarget
  }):null;
  // [오토 바이옴 · 모든 게임] 기존 BUILD_UP은 매 회차 바이옴 제작 도구를 실행한다.
  // 검증된 게임 설계에 공간 정보가 없는 경우에도 실행 결과를 누락하지 않고
  // APPROVED_DESIGN_REQUIRED로 유지한다. 도구 사용은 맵 생성 승인이나 게임 상태 변경이 아니다.
  const designSpatial=verifiedDesign?.spatialLayout&&typeof verifiedDesign.spatialLayout==='object'
    &&!Array.isArray(verifiedDesign.spatialLayout)?verifiedDesign.spatialLayout:null;
  const authoredProceduralWorld=designSpatial?.proceduralWorld&&typeof designSpatial.proceduralWorld==='object'&&!Array.isArray(designSpatial.proceduralWorld)?designSpatial.proceduralWorld:null;
  const automaticWorld=designSpatial&&(authoredProceduralWorld||clean(designSpatial.biome||designSpatial.geography))
    ?{
      approvedDesign:true,
      seed:clean(task.gameId)||'world',
      width:Math.max(12,Math.min(48,Math.trunc(Number(designSpatial.width||designSpatial.mapWidth||24))||24)),
      height:Math.max(12,Math.min(48,Math.trunc(Number(designSpatial.height||designSpatial.mapHeight||24))||24)),
      cellSize:Math.max(1,Math.min(12,Number(designSpatial.cellSize)||3)),
      density:.4,
      biome:clean(designSpatial.biome||designSpatial.geography||verifiedDesign.selectedDesignPlan?.biome||task.worldDna?.biome||task.biome)||'TEMPERATE',
      climate:clean(designSpatial.climate||task.worldDna?.climate||task.climate)||'TEMPERATE',
      buildingStyle:clean(designSpatial.architecture||designSpatial.buildingStyle||task.worldDna?.architecture||task.buildingStyle)||'LOCAL',
      era:clean(designSpatial.era||task.worldEra)||'AUTO',
      waterMode:clean(designSpatial.waterMode||task.worldDna?.waterMode)||'AUTO',
      ecologyActors:Array.isArray(designSpatial.ecologyActors)?designSpatial.ecologyActors:[],
      authoredDungeonSites:Array.isArray(designSpatial.authoredDungeonSites)?designSpatial.authoredDungeonSites:[],
      // Preserve the authored biome, climate, dimensions, seed and reserved routes.
      // An explicitly unapproved nested layout may never inherit approval from its parent.
      ...authoredProceduralWorld,
      approvedDesign:authoredProceduralWorld?authoredProceduralWorld.approvedDesign===true:true,
      source:'LATEST_VERIFIED_GAME_SPATIAL_DESIGN'
    }:null;
  const approvedWorld=task.worldDesign?.approvedDesign===true?task.worldDesign:null;
  const existingWorldInput=task.proceduralWorld||task.mapReconstruction?.proceduralWorld||approvedWorld||automaticWorld||null;
  const biomeToolRequired=Boolean(clean(task.gameId))&&['roblox','unity','web'].includes(resolvedTarget);
  const worldInput=existingWorldInput||(biomeToolRequired?{
    approvedDesign:false,seed:clean(task.gameId),source:'EXISTING_GAME_APPROVED_SPATIAL_DESIGN_REQUIRED'
  }:null);
  const proceduralWorldLayout=worldInput&&typeof worldInput==='object'&&!Array.isArray(worldInput)
    ?createVibeProceduralWorldLayout({
      ...worldInput,dimension:'3D',gameId:clean(task.gameId),target:resolvedTarget,
      biome:worldInput.biome||task.worldDna?.biome||task.worldDna?.geography||task.biome||'TEMPERATE',
      climate:worldInput.climate||task.worldDna?.climate||task.climate||'TEMPERATE',
      buildingStyle:worldInput.buildingStyle||task.worldDna?.architecture||task.buildingStyle||'LOCAL',
      era:worldInput.era||task.worldDna?.era||task.worldEra||'AUTO',
      waterMode:worldInput.waterMode||task.worldDna?.waterMode||'AUTO',
      ecologyActors:worldInput.ecologyActors||task.approvedEcologyActors||[],
      authoredDungeonSites:worldInput.authoredDungeonSites||task.approvedDungeonSites||[],
      styleFamily:assetSynchronization?.document?.styleBible?.profileKey||studioUniversePlan?.styleBible?.profileKey||'STYLIZED_FANTASY',
      libraryAssets:selectionRegistry?.assets||[]})
    :null;
  const autoBiomeEvaluation=freeze({
    required:biomeToolRequired,
    tool:'assets/vibe-environment-director.js#createVibeProceduralWorldLayout',
    evaluated:proceduralWorldLayout!==null,
    status:proceduralWorldLayout?.status||'NO_GAME_SCOPE',
    source:worldInput===automaticWorld?'LATEST_VERIFIED_GAME_SPATIAL_DESIGN'
      :worldInput===approvedWorld?'EXPLICIT_APPROVED_GAME_WORLD'
      :worldInput===existingWorldInput?'EXISTING_WORLD_REQUEST'
      :biomeToolRequired?'EXISTING_GAME_APPROVED_SPATIAL_DESIGN_REQUIRED':'NO_GAME_SCOPE',
    approvedWorldRequired:true,
    missingDesignMustRouteToExistingDesignPipeline:true,
    gameSourceMutationPerformed:false,
    nativeAssetBindingPerformed:false,
    runtimeVerified:false,
    noGameplaySaveOrMapAuthorityChange:true
  });
  const qualityDNA=freeze({
    version:1,
    gameId:clean(task.gameId)||null,
    styleProfile:clean(task.styleFamily||task.style)||studioUniversePlan?.styleBible?.profileKey||null,
    contracts:freezeList(decisions.map(row=>freeze({type:row.type,qualityDNA:row.qualityDNA}))),
    commonRules:Object.freeze({
      strongAxesLockedDuringRepair:true,
      failedAxesOnlyEditableByDefault:true,
      donorAssemblyBeforeFullReauthor:true,
      detailLodRequired:true,
      actualRuntimeEvidenceRequired:true,
      verificationStatusIsNotVisualQuality:true,
      qualityScaleMaximum:120,
      qualityScoreIsNotDevelopmentBindingGate:true,
      lowScoreAssetMayBindWhenNoBetterSafeCompatibleAlternative:true,
      lowScoreBindingMustKeepVisualDebtOpen:true,
      productionVerifiedStillRequiresExactRuntimeEvidence:true,
      heroAssetsDefineQualityBaseline:true,
      worstPartFirstEvolution:true,
      verifiedOutcomeOnlyMayTeachPositiveLearning:true
    })
  });
  // 기존 그래픽 루트의 책임을 작업 지시에 연결한다. 변환과 게임 적용은 같은 소스 담당이 맡는다.
  const graphicsOwners=readJson(path.join(repoRoot,'company-learning','platform-release-roadmap.json'),{})?.assetProductionParallelContract?.graphicsProductionUnification?.authorityBoundaries||{};
  // [품질 반복] 중앙의 기존 품질 우선 경로에서만 등급별 누적 제작 예산을 제안한다.
  // 생성기 120초/3회 제한, 큐·파일 잠금·실제 검수 권한은 변경하지 않는다.
  const qualityFirst=currentRoadmap?.assetProductionParallelContract?.parallelism?.qualityFirstDevelopment?.qualityBeforeVolume===true;
  const requiredQualityAssets=(Array.isArray(task.assetRequirements)?task.assetRequirements:[]).filter(row=>row?.required!==false);
  const qualityGrades=[task.assetRarity,task.assetGrade,...requiredQualityAssets.map(row=>row?.rarity||row?.grade)].map(value=>clean(value).toUpperCase());
  const bossAsset=[task.assetRole,...requiredQualityAssets.flatMap(row=>[row?.role,row?.family,row?.subfamily])].some(value=>['BOSS','보스'].includes(clean(value).toUpperCase()));
  const refinementTier=bossAsset||qualityGrades.some(value=>['MYTHIC','MYTHICAL','신화','신화급','BOSS','보스'].includes(value))?'MYTHIC_BOSS'
    :qualityGrades.some(value=>['LEGENDARY','전설','전설급'].includes(value))?'LEGENDARY'
    :qualityGrades.some(value=>['RARE','희귀','희귀급'].includes(value))?'RARE':'NORMAL';
  const measuredWork=(task.evidence||[]).findLast(value=>typeof value==='string'&&/^asset-quality-workload:v1:\d+:\d+:[^:]+$/.test(value));
  const measuredMatch=/^asset-quality-workload:v1:(\d+):(\d+):[^:]+$/.exec(measuredWork||'');
  const measuredMs=Number(measuredMatch?.[1]),measuredCount=Number(measuredMatch?.[2]);
  const precisionProduction=freeze({
    version:1,
    mode:'INSPECT_REPAIR_AUTHOR_APPLY_REINSPECT',
    iterativeQuality:qualityFirst?freeze({
      tier:refinementTier,
      measuredCandidateWork:freeze({
        candidateMs:Number.isSafeInteger(measuredMs)?measuredMs:null,
        reservationCount:Number.isSafeInteger(measuredCount)?measuredCount:null,
        scope:'SAME_TASK_SELECTED_CANDIDATE_ELAPSED_ONLY',
        includesNativeQaOrOtherTasks:false,qualityPassEvidence:false
      }),
      budgets:freeze({
        NORMAL:freeze({recommendedPasses:[2,3],recommendedCumulativeMinutes:10}),
        RARE:freeze({recommendedPasses:[3,5],recommendedCumulativeMinutes:20}),
        LEGENDARY:freeze({recommendedPasses:[5,8],recommendedCumulativeMinutes:40}),
        MYTHIC_BOSS:freeze({recommendedPasses:[8,12],recommendedCumulativeMinutes:60})
      }),
      sequence:freezeList(['FORM_AND_PROPORTION','SILHOUETTE_AND_CURVATURE','MATERIAL_AND_TEXTURE','FUNCTIONAL_DETAILS','MATCHED_NATIVE_BEFORE_AFTER','MOBILE_PERFORMANCE','REPAIR_WEAKEST_OBSERVED_AXIS']),
      budgetMode:'ADVISORY_CUMULATIVE_ACROSS_EXISTING_WORK_UNITS_NOT_SINGLE_RUN_TIMEOUT',
      sameAssetAndExactResponsibleFiles:true,highestImpactVerifiedDefectFirst:true,
      retainKnownGoodBindingUntilVerifiedImprovement:true,
      nativeBeforeAfterAndMobileRegressionRequired:true,
      reuseVerifiedTechniqueViaExistingLearningMotor:true,
      keepUnresolvedVisualDebtForExistingBuildUp:true,
      noBlindRetryOrQuantityQuota:true,freeExistingResourcesOnly:true,
      noNewQueueOrScheduler:true,sourceOnlyCannotPass:true,runtimeVerified:false
    }):null,
    automaticAdvance:true,
    inspectionIsInputNotTerminal:true,
    repairPlanIsInputNotTerminal:true,
    authoringIsRequiredWhenRepairNeedsNewOrRebuiltAsset:true,
    applicationRequiredAfterSuccessfulAuthoring:true,
    applicationReturnsToRuntimeInspection:true,
    sequence:freezeList(['INSPECT_CURRENT_ASSET_AND_RUNTIME','DEFINE_EXACT_REPAIR_SCOPE','AUTHOR_EDITABLE_SOURCE_AND_NATIVE_DERIVATIVE','APPLY_TO_EXISTING_GAME_RESPONSIBILITY','REINSPECT_SAME_RUNTIME_VIEW']),
    assetChain:assetCustomization?.automaticProductionChain||null,
    assetItems:freezeList((assetCustomization?.items||[]).map(row=>freeze({
      id:row.id,family:row.family,status:row.status,sourceHash:row.sourceHash,
      precisionProduction:row.precisionProduction||null,
      productionChain:row.productionChain||null
    }))),
    mapChain:mapDetailReconstruction?.productionChain||null,
    mapRegions:freezeList((mapDetailReconstruction?.regions||[]).map(region=>freeze({
      id:region.id,function:region.function,productionSequence:region.productionSequence,
      detailByDistance:region.detailByDistance,layers:region.layers
    }))),
    detailResolutionLadder:assetCustomization?.detailResolutionLadder||mapDetailReconstruction?.detailByDistance||null,
    causalDetailRules:freezeList(assetCustomization?.causalDetailRules||[]),
    authoringOutputsRequired:freezeList(['EDITABLE_SOURCE','NATIVE_DERIVATIVE','APPLICATION_BINDING','SOURCE_AND_ARTIFACT_HASHES']),
    application:Object.freeze({
      assetSourceOwner:clean(graphicsOwners.assetSourceOwner)||'ASSET_DEVELOPMENT',
      platformConversionOwner:clean(graphicsOwners.platformConversionOwner)||'VIBE2_VIBE3_GAME_SOURCE_IMPLEMENTATION_OWNER',
      gameBindingOwner:clean(graphicsOwners.gameBindingOwner)||'VIBE2_VIBE3_GAME_SOURCE_IMPLEMENTATION_OWNER',
      runtimeVerificationOwner:clean(graphicsOwners.runtimeVerificationOwner)||'EXISTING_TARGET_RUNTIME_QA',
      conversionAndBindingSameOwner:true,
      existingResponsibleFilesOnly:true,
      preparedAssetIsNotAppliedAsset:true,
      newConversionQueueForbidden:true,
      nativeVariantRequirements:freezeList(resolvedTarget==='roblox'
        ?['IMPORTED_OR_EXISTING_AUTHORIZED_NATIVE_ASSET_ID','NATIVE_MATERIAL_RIG_ANIMATION_BINDING','EXISTING_LUAU_SCENE_CONSUMER']
        :resolvedTarget==='unity'
          ?['UNITY_COMPATIBLE_MODEL_MATERIAL_RIG_CLIPS','EXISTING_PREFAB_SCENE_CONSUMER','SAME_UNITY_PROJECT_FOR_WEBGL']
          :['WEB_COMPATIBLE_MODEL_MATERIAL_MOTION','EXISTING_RENDER_SCENE_CONSUMER','MINIMUM_2_5D_GAMEPLAY_WORLD']),
      directExistingResponsibilityBinding:true,
      shadowAssetBindingForbidden:true,
      gameplaySaveBalanceNetworkSemanticsProtected:true,
      platform:resolvedTarget.toUpperCase(),
      nativeRuntimeReinspectionRequired:true
    }),
    continuation:Object.freeze({
      stopAfterInspection:false,
      stopAfterRepairPlan:false,
      stopAfterAuthoring:false,
      continueToApplyWhenArtifactsExist:true,
      failedRegionOrAssetResumesExactStage:true,
      unaffectedScopeMustNotBeRebuilt:true,
      missingAuthoringToolLeavesExactAuthoringStagePending:true
    })
  });
  // 장르별 UI 아이디어를 기존 에셋 제작 입력으로 통합한다. 게임/저장/경제 로직 소유권은 그대로 둔다.
  const menuSeed=createCompanySeedAssetIdeationPlan({seeds:[{
    gameId:clean(task.gameId),gameName:clean(task.gameName),
    genre:clean(task.genre||task.gameplayGenre||task.subgenre),
    coreFun:clean(task.goal||task.request),
    coreLoop:Array.isArray(task.coreLoop)?task.coreLoop:[],
    signatureSystems:Array.isArray(task.signatureSystems)?task.signatureSystems:[]
  }]});
  const menuRolesBySignal=freeze({
    RPG_PROGRESSION:['CHARACTER','INVENTORY','EQUIPMENT','TRADE','QUEST'],
    ACTION_COMBAT:['EQUIPMENT','DEFENSE'],
    SURVIVAL:['SURVIVAL','INVENTORY','CRAFT','MAP'],
    ROGUELITE_RUN:['EQUIPMENT','GROWTH','DEFENSE'],
    PUZZLE:['PUZZLE'],CASUAL_SHORT_RUN:['GROWTH'],
    IDLE_GROWTH:['GROWTH','EQUIPMENT'],
    TYCOON_SIM:['HOUSING','TRADE','GROWTH'],
    SOCIAL_ROLEPLAY:['CHARACTER','DIALOGUE','PARTY'],
    HORROR:['QUEST','CODEX','INTERACTION'],
    DEFENSE:['DEFENSE','EQUIPMENT','GROWTH'],
    NARRATIVE:['DIALOGUE','QUEST','CODEX'],
    EXPLORATION:['MAP','CODEX'],SANDBOX_HOUSING:['HOUSING','INVENTORY'],
    COZY_FARMING:['FARM','INVENTORY','CRAFT'],
    COOP_MULTIPLAYER:['PARTY','MAP']
  });
  const menuRoleFactories=freeze({
    NAV:'CreateMenuSystemSwitcherDrawer',MOBILE_NAV:'CreateOneHandBottomNav',CHARACTER:'CreateCharacterDetailScreen',
    INVENTORY:'CreateInventoryFullScreen',EQUIPMENT:'CreateEquipmentFullScreen',
    TRADE:'CreateBuySellPanel',QUEST:'CreateQuestLog',
    CODEX:'CreateCodexScreen',CRAFT:'CreateCraftingFullScreen',MAP:'CreateMapFullScreen',
    PARTY:'CreatePartyRoleOverview',DIALOGUE:'CreateDialoguePanel',
    HOUSING:'CreateBuildCatalogPanel',FARM:'CreateFarmPlotPanel',
    GROWTH:'CreateProgressBar',DEFENSE:'CreateWaveForecastRibbon',
    PUZZLE:'CreateProgressBar',SURVIVAL:'CreateStatusEffectChip',
    INTERACTION:'CreateNpcInteractionPrompt'
  });
  const menuRoleSourceHints=freeze({
    NAV:/menu|navigation|tab|screen|메뉴|화면/i,
    MOBILE_NAV:/menu|navigation|tab|screen|메뉴|화면/i,
    CHARACTER:/character|player|level|classId|health|캐릭터/i,
    INVENTORY:/inventory|backpack|ownedWeapons|ownedArmors|items|인벤토리|배낭/i,
    EQUIPMENT:/equipment|equip|weapon|armor|gear|장비|무기/i,
    TRADE:/merchant|vendor|trade|shop|buy|sell|gold|price|매매|상점/i,
    QUEST:/quest|objective|mission|퀘스트|의뢰/i,
    CODEX:/codex|collection|discovery|도감|발견/i,
    CRAFT:/craft|recipe|workbench|제작/i,MAP:/map|region|world|minimap|지도|지역/i,
    PARTY:/party|multiplayer|companion|co-?op|파티|멀티/i,
    DIALOGUE:/dialogue|npc|conversation|대화/i,
    HOUSING:/build|place|construction|housing|건축|배치/i,
    FARM:/farm|crop|harvest|농사|농장|작물/i,
    GROWTH:/level|xp|experience|progress|score|성장|레벨/i,
    DEFENSE:/wave|defense|tower|boss|웨이브|디펜스/i,
    PUZZLE:/puzzle|tile|board|grid|퍼즐/i,
    SURVIVAL:/survival|hunger|thirst|temperature|생존/i,
    INTERACTION:/interact|prompt|clue|clickdetector|상호작용|단서/i
  });
  const nativeMenuMethodHints=freeze({
    CHARACTER:['DrawCharacterWindow','Model.character'],
    INVENTORY:['DrawEquipmentInventory','CreateInventoryFullScreen'],
    EQUIPMENT:['DrawEquipmentInventory','Model.equipment'],
    TRADE:['DrawShopWindow','Model.shop'],
    QUEST:['DrawRegionControls','Model.quest'],
    PARTY:['DrawControls','Model.partySummary']
  });
  const safeMenuGameId=/^[a-z0-9][a-z0-9_-]*$/i.test(currentGameId)?currentGameId:'';
  const uiLibrarySourcePath='assets/roblox/common-ui-v1/RobloxCommonUI.luau';
  let uiLibrarySource='';
  try{uiLibrarySource=fs.readFileSync(path.join(repoRoot,uiLibrarySourcePath),'utf8');}catch{}
  const uiLibraryHash=uiLibrarySource?crypto.createHash('sha256').update(uiLibrarySource).digest('hex'):null;
  // 장르별 원본 시스템은 선택된 게임 디렉터리의 네이티브 코드에서만 찾는다.
  // RPG 고정 파일명만 읽으면 생존/디펜스/농장 등 다른 장르의 실제 시스템을 놓친다.
  const nativeMenuRoot=!safeMenuGameId?'':resolvedTarget==='roblox'
    ?'roblox-games/'+safeMenuGameId:'unity-games/'+safeMenuGameId+'/Assets/Scripts';
  const nativeMenuPaths=[];
  if(nativeMenuRoot){
    const queue=resolvedTarget==='roblox'
      ?['/server','/client','/shared'].map(suffix=>({dir:nativeMenuRoot+suffix,depth:0}))
      :[{dir:nativeMenuRoot,depth:0}];
    while(queue.length&&nativeMenuPaths.length<96){
      const current=queue.shift();
      let entries=[];
      try{entries=fs.readdirSync(path.join(repoRoot,current.dir),{withFileTypes:true});}catch{continue;}
      for(const entry of entries.sort((a,b)=>a.name.localeCompare(b.name))){
        if(entry.isSymbolicLink()||entry.name.startsWith('.'))continue;
        const file=current.dir+'/'+entry.name;
        if(entry.isDirectory()&&current.depth<3){
          queue.push({dir:file,depth:current.depth+1});
        }else if(entry.isFile()&&
          (resolvedTarget==='roblox'?/\.luau$|\.lua$/i:/\.cs$/i).test(entry.name)){
          nativeMenuPaths.push(file);
          if(nativeMenuPaths.length>=96)break;
        }
      }
    }
  }
  let nativeMenuSourceBytes=0;
  const nativeMenuSources=nativeMenuPaths.flatMap(file=>{
    try{
      const full=path.join(repoRoot,file),stat=fs.statSync(full);
      if(!stat.isFile()||stat.size>750000||nativeMenuSourceBytes+stat.size>4000000)return[];
      const content=fs.readFileSync(full,'utf8');
      nativeMenuSourceBytes+=stat.size;
      return[freeze({file,content,sha256:crypto.createHash('sha256').update(content).digest('hex')})];
    }catch{return[];}
  });
  // 'player', 'shop', 'world' 같은 일반 단어만으로는 게임 시스템이 존재한다고 판단하지 않는다.
  // 서버/게임 상태 책임 소스의 실제 메서드나 저장 필드가 있어야 바인딩을 허용한다.
  const nativeMenuGameplaySources=nativeMenuSources.filter(row=>resolvedTarget==='roblox'
    ?row.file.includes('/server/')
    :!/\/(?:RuntimeBootstrap|[^/]*(?:View|Menu|Screen|UI))\.cs$/i.test(row.file));
  // 게임별 현재 UI 소비자는 Roblox 클라이언트/공용 메뉴 또는 Unity 실제 GUI 책임 파일이다.
  // 서버 원본에 구매/퀘스트가 존재해도 서버만 선택된 작업에 GUI 구현을 지시하지 않는다.
  const nativeMenuUiConsumers=nativeMenuSources.filter(row=>{
    if(resolvedTarget==='roblox'){
      return (row.file.includes('/client/')||row.file.includes('/shared/'))
        &&/(?:Instance\.new\(["'](?:ScreenGui|TextButton|ScrollingFrame)["']\)|Create(?:Panel|TabButton|Shop|Inventory|Character)|GuiService|\.Activated:Connect\s*\()/.test(row.content);
    }
    return resolvedTarget==='unity'
      &&/(?:\bOnGUI\s*\(|\bGUILayout\.|\bUIDocument\b|\bUnityEngine\.UI\b)/.test(row.content);
  });
  const menuRoleOwnerProof=freeze({
    CHARACTER:/SetAttribute\s*\(\s*["'](?:MaxHP|Level|ClassId)["']|\b(?:class|struct)\s+PlayerState\b|\bGetMaxHp\s*\(/,
    INVENTORY:/SetAttribute\s*\(\s*["'](?:WeaponTier|Inventory|ItemCount)["']|\bownedWeapons\s*=|\bownedArmors\s*=|\b(?:AddItem|RemoveItem|GrantItem)\s*\(/,
    EQUIPMENT:/SetAttribute\s*\(\s*["'](?:WeaponTier|ArmorTier)["']|\bTryEquip(?:Weapon|Armor)\s*\(|\bequippedWeaponId\s*=/,
    TRADE:/\b(?:purchaseMerchantEquipment|TryBuyWeapon|TryBuyArmor|TrySellWeapon|TrySellArmor|PurchaseItem|SellItem)\s*\(/,
    QUEST:/SetAttribute\s*\(\s*["'](?:QuestPortal|QuestKills)["']|\bmainQuestStep\s*[;=]|\b(?:AcceptQuest|CompleteQuest)\s*\(/,
    PARTY:/SetAttribute\s*\(\s*["'](?:PartyCount|PartyHuntActive)["']|\b(?:AddPartyMember|RemovePartyMember|JoinParty)\s*\(/,
    CODEX:/SetAttribute\s*\(\s*["'](?:UnlockedCompanions|CodexEntry)["']|\b(?:UnlockCodex|RecordDiscovery)\s*\(/,
    CRAFT:/\b(?:CraftItem|TryCraft|CompleteCraft|CraftRecipe)\s*\(/,
    MAP:/\b(?:DrawMap|BuildMap|CreateWorldMap|OpenRegionMap|UpdateMinimap)\s*\(/,
    HOUSING:/\b(?:PlaceBuilding|BuildStructure|TryBuild|PlaceFurniture)\s*\(/,
    FARM:/\b(?:PlantCrop|HarvestCrop|WaterCrop|TryHarvest)\s*\(/,
    GROWTH:/SetAttribute\s*\(\s*["'](?:Level|XP)["']|\b(?:grantXP|GainExperience|AddExperience)\s*\(/,
    DEFENSE:/\b(?:SpawnWave|StartWave|AdvanceWave|BuildTower|PlaceTower)\s*\(/,
    PUZZLE:/\b(?:SolvePuzzle|MovePuzzleTile|CheckPuzzle|SubmitPuzzle)\s*\(/,
    SURVIVAL:/SetAttribute\s*\(\s*["'](?:Hunger|Thirst|Temperature)["']|\b(?:ApplyHunger|ConsumeHunger|UpdateSurvival)\s*\(/,
    DIALOGUE:/SetAttribute\s*\(\s*["'](?:NPCSpeech|DialogueId)["']|\b(?:StartDialogue|ShowDialogue)\s*\(/,
    INTERACTION:/SetAttribute\s*\(\s*["'](?:InteractionKind|ObjectInteractionKind)["']|\b(?:HandleInteraction|TriggerInteraction)\s*\(/
  });
  const currentMenuIdeaIds=menuSeed.ideas.filter(idea=>idea.domain==='UI');
  const selectedMenuRoles=new Map([['NAV',new Set(['ALWAYS'])],['MOBILE_NAV',new Set(['ALWAYS'])]]);
  for(const signal of menuSeed.detectedSignals){
    for(const role of menuRolesBySignal[signal]||[]){
      if(!selectedMenuRoles.has(role))selectedMenuRoles.set(role,new Set());
      selectedMenuRoles.get(role).add(signal);
    }
  }
  const menuFeatureSuggestions=freezeList([...selectedMenuRoles].map(([role,signalSet])=>{
    const factory=menuRoleFactories[role],methodHints=nativeMenuMethodHints[role]||[];
    // 메뉴 자체만 발견한 경우 시스템 구현으로 승격하지 않는다.
    const systemProof=menuRoleOwnerProof[role];
    const gameSystemSource=(role==='NAV'||role==='MOBILE_NAV')
      ?nativeMenuSources.filter(row=>menuRoleSourceHints[role].test(row.content))
      :nativeMenuGameplaySources.filter(row=>systemProof&&systemProof.test(row.content)
        &&(role!=='TRADE'||(
          /SetAttribute\s*\(\s*["']Gold["']/.test(row.content)
            &&/Gold[^\n]*-\s*(?:cost|price|amount)|Gold[^\n]*-\s*n\(|\.gold\s*-=/.test(row.content)
          ||/\.gold\s*-=/i.test(row.content)
        )));
    const eligibleNativeUiSource=gameSystemSource.length?nativeMenuUiConsumers:[];
    const existingNativeUiSource=eligibleNativeUiSource.filter(row=>
      methodHints.some(method=>row.content.includes(method)));
    const status=existingNativeUiSource.length?'NATIVE_UI_SOURCE_PRESENT_RUNTIME_QA_REQUIRED'
      :gameSystemSource.length?'EXISTING_SYSTEM_NATIVE_UI_BINDING_REQUIRED':'IDEA_ONLY_GAME_SYSTEM_NOT_CONFIRMED';
    return freeze({
      role,factory:resolvedTarget==='roblox'?factory:null,signalIds:freezeList([...signalSet]),
      sourceIdeaIds:freezeList(currentMenuIdeaIds.filter(row=>
        (role==='NAV'||role==='MOBILE_NAV')&&row.ideaId==='ONE_HAND_CONTEXT_ACTION_LAYOUTS'
        ||row.sourceSignals.some(signal=>signalSet.has(signal))).map(row=>row.ideaId)),
      companyUiSource:resolvedTarget==='roblox'?uiLibrarySourcePath:null,
      companyUiSourceSha256:resolvedTarget==='roblox'?uiLibraryHash:null,
      companyFactoryPresent:resolvedTarget==='roblox'&&uiLibrarySource.includes('function RobloxCommonUI.'+factory+'(options)'),
      platform:resolvedTarget.toUpperCase(),
      gameSystemSourceRefs:freezeList(gameSystemSource.map(row=>freeze({path:row.file,sha256:row.sha256}))),
      existingNativeUiRefs:freezeList(existingNativeUiSource.map(row=>freeze({path:row.file,sha256:row.sha256}))),
      nativeUiConsumerRefs:freezeList(eligibleNativeUiSource.map(row=>freeze({path:row.file,sha256:row.sha256}))),
      status,nextAction:existingNativeUiSource.length?'VERIFY_NATIVE_RUNTIME_MOBILE_UI_AND_STATE_SYNCHRONIZATION'
        :gameSystemSource.length?'BIND_EXISTING_GAME_RESPONSIBLE_SOURCE'
          :'CHECK_GAME_SYSTEM_BEFORE_UI_ADDITION',
      applyVia:'EXISTING_BUILD_UP_GRAPHICS_PRODUCTION_INPUT_ONLY',
      sourceOnlyNotRuntimePass:true,gameplaySaveNetworkEconomyAuthorityRetained:true
    });
  }));
  // 실제 서버 오브젝트·실제 UI 바인딩을 모두 확인한 경우에만 특정 오브젝트 상호작용 추천.
  // 기능의 존재와 UI 소스 바인딩은 다르며, 정적 소스 검사가 native runtime PASS가 아니다.
  const nativeObjectSource=nativeMenuSources.find(row=>/\/server\/Game\.server\.luau$/.test(row.file));
  const nativeObjectClient=nativeMenuSources.find(row=>/\/client\/Game\.client\.luau$/.test(row.file));
  const objectInteractionCatalog=freezeList([
    {kind:'QUEST_NPC',factory:'CreateNpcInteractionPrompt',purpose:'NPC_QUEST_PROGRESS_AND_REAL_SERVER_REQUEST'},
    {kind:'WEAPON_MERCHANT',factory:'CreateNpcInteractionMenu',purpose:'SERVER_OWNED_WEAPON_PRICE_TIER'},
    {kind:'ARMOR_MERCHANT',factory:'CreateNpcInteractionMenu',purpose:'SERVER_OWNED_ARMOR_PRICE_TIER'},
    {kind:'HEALER',factory:'CreateNpcInteractionPrompt',purpose:'LIVE_HUMANOID_HP'},
    {kind:'ADVANCEMENT_NPC',factory:'CreateNpcInteractionMenu',purpose:'SERVER_OWNED_CLASS_TRIAL'},
    {kind:'ENTRY_PORTAL',factory:'CreateWorldPropInteractionPrompt',purpose:'REAL_WORLD_DESTINATION_ZONE'},
    {kind:'RETURN_PORTAL',factory:'CreateWorldPropInteractionPrompt',purpose:'REAL_COMBAT_LOCK_AND_RETURN'},
    {kind:'EVENT_ALTAR',factory:'CreateReadInspectPanel',purpose:'PER_PLAYER_CLAIMED_EVENT_STATE'},
    {kind:'TREASURE_CHEST',factory:'CreateContainerInteractionPrompt',purpose:'PER_PLAYER_OPENED_CHEST_STATE'},
    {kind:'SECRET_RUNE',factory:'CreateReadInspectPanel',purpose:'GLOBAL_REVEALED_SECRET_STATE'},
    {kind:'BOSS_COMPANION',factory:'CreateNpcInteractionPrompt',purpose:'EXISTING_CLICKDETECTOR_PARTY_STATE'}
  ]);
  const objectInteractionRows=freezeList(objectInteractionCatalog.flatMap(row=>{
    if(!nativeObjectSource)return[];
    const source=nativeObjectSource.content;
    const registered=source.split('\n').some(line=>
      (line.includes('prompt(')||line.includes('SetAttribute("ObjectInteractionKind"'))
      &&line.includes('"'+row.kind+'"')
    );
    if(!registered)return[];
    const clientBound=nativeObjectClient&&nativeObjectClient.content.includes('refreshObjectInteraction')
      &&nativeObjectClient.content.includes('BoundInteractionKind')
      &&nativeObjectClient.content.includes('ProximityPromptService.PromptShown')
      &&row.kind!=='BOSS_COMPANION';
    return[freeze({
      kind:row.kind,factory:row.factory,purpose:row.purpose,
      gameSourceRefs:freezeList([{path:nativeObjectSource.file,sha256:nativeObjectSource.sha256}]),
      clientConsumerRefs:freezeList(clientBound?[{path:nativeObjectClient.file,sha256:nativeObjectClient.sha256}]:[]),
      commonUiFactoryAvailable:uiLibrarySource.includes('function RobloxCommonUI.'+row.factory+'(options)'),
      status:clientBound?'SERVER_OBJECT_AND_CLIENT_UI_SOURCE_BOUND_RUNTIME_QA_REQUIRED'
        :'SERVER_OBJECT_SOURCE_PRESENT_UI_BINDING_REQUIRED',
      nativeRuntimeVerified:false,serverGameplayAuthorityRetained:true,
      sourceHashRequiredForUpdate:true,
      existingTriggerAndRewardUnchanged:true
    })];
  }));
  const genreMenuRecommendations=freeze({
    version:1,signals:freezeList(menuSeed.detectedSignals),
    companySeedUiIdeaIds:freezeList(currentMenuIdeaIds.map(row=>row.ideaId)),
    uiFactorySource:resolvedTarget==='roblox'?uiLibrarySourcePath:null,
    uiFactorySha256:resolvedTarget==='roblox'?uiLibraryHash:null,
    nativeGameSourceCount:nativeMenuSources.length,
    candidateFeatures:menuFeatureSuggestions,
    objectInteractions:objectInteractionRows,
    objectKindsDetected:freezeList(objectInteractionRows.map(row=>row.kind)),
    objectSourceBoundCount:objectInteractionRows.filter(row=>row.clientConsumerRefs.length>0).length,
    nativeSourceBoundCandidateCount:menuFeatureSuggestions.filter(row=>row.existingNativeUiRefs.length>0).length,
    nativeUiConsumerCandidateCount:menuFeatureSuggestions.filter(row=>row.nativeUiConsumerRefs.length>0).length,
    runtimeVerifiedCount:0,newQueueCreated:false,shadowUiPipelineCreated:false,
    implementationOwner:'VIBE2_VIBE3_EXISTING_GAME_SOURCE',dataOwner:'GAMEPLAY_AND_SERVER',
    missingGameSystemCannotBeInvented:true,existingGameplayAndSaveMustRemain:true
  });
  return freeze({
    version:1,
    kind:'vibe2-asset-production-plan',
    gameScopedAssetOptimization,
    visualPracticeSkillHints:summarizeVibeVisualPractice(
      process.env.VIBE2_VISUAL_PRACTICE_HINTS_PATH
        &&fs.existsSync(process.env.VIBE2_VISUAL_PRACTICE_HINTS_PATH)
        &&fs.statSync(process.env.VIBE2_VISUAL_PRACTICE_HINTS_PATH).size<=200000
        ?readJson(process.env.VIBE2_VISUAL_PRACTICE_HINTS_PATH,{}):{}),
    gameConceptStyle,
    libraryCc0Replacement:currentRoadmap?.ownerCanonicalRules?.rule5?.enabled===true?freeze({
      enabled:true,requestId:currentRoadmap.ownerCanonicalRules.rule5.authority,
      scope:currentRoadmap.ownerCanonicalRules.rule5.replacementScope,
      platforms:freezeList(['WEB','ROBLOX','UNITY','FORTNITE_UEFN']),
      sourceHashAndModificationLineageRequired:currentRoadmap.ownerCanonicalRules.rule5.sourceHashAndModificationLineageRequired,
      missingCC0Action:currentRoadmap.ownerCanonicalRules.rule5.missingCC0Action,
      existingPipelineOnly:true,sourceMasterImmutable:true,runtimeVerified:false
    }):null,
    webActionMotionReplacement:resolvedTarget==='web'&&clean(task.releaseState).toLowerCase()==='development-confirmed'
      ?currentRoadmap?.assetProductionParallelContract?.assetAcquisitionAndReuse?.webActionMotionReplacement||null:null,
    graphicsProductionRoot:'GRAPHICS_PRODUCTION',
    externalTopLevelGraphicsWorkUnit:false,
    plannerRole:'GRAPHICS_PRODUCTION_INPUT_ONLY',
    gameId:clean(task.gameId)||null,
    target:resolvedTarget,
    targetResolution,
    activeNativeTargets:freezeList(['ROBLOX','UNITY']),
    pausedNativeTargets:freezeList(['FORTNITE_UEFN']),
    implementationOwner:'VIBE2_VIBE3',
    selectorVersion:Number(selector.version||0),
    presetId:clean(selector.prototypePreset?.id)||null,
    productionProfile:selector.production||null,
    commercialDistillation,
    internalLibraryEvolution:effectiveInternalLibraryEvolution,
    sourceActorRequirements:freezeList(sourceActorRequirements.map(row=>freeze({...row}))),
    tradeGoods3DPractice,
    mareSceneSourceRequirements:freezeList(mareSceneSourceRequirements.map(row=>freeze({...row}))),
    flowAssetRequirements,
    assetSupplySummary,
    detailedAssetCandidateReview,
    automaticAssetBindingWork:freeze({...automaticAssetBindingWork,primitiveReplacement:primitiveReplacementWork,nativeOptimization:nativeOptimizationWork}),
    familyAssetOptimization,
    externalCustomization,
    genreMenuRecommendations,
    registrySync:freeze({
      changed:librarySync.changed===true,
      persisted:librarySync.persisted===true,
      persistError:librarySync.persistError||null,
      discoveredCatalogCount:Number(librarySync.discoveredCatalogCount||0),
      seedCount:Number(librarySync.seedCount||0),
      sourceConsumerScanScope:clean(librarySync.sourceConsumerSync?.scanScope)||null,
      sourceConsumerRequestedGameIds:freezeList(librarySync.sourceConsumerSync?.requestedGameIds||[]),
      sourceConsumerScannedGameCount:Number(librarySync.sourceConsumerSync?.scannedGameCount||0),
      sourceConsumerScannedFileCount:Number(librarySync.sourceConsumerSync?.scannedFileCount||0),
      sourceConsumerScannedBytes:Number(librarySync.sourceConsumerSync?.scannedBytes||0)
    }),
    flowAssetLoadout:freeze({
      libraryVersion:studioUniversePlan?.loadout?.libraryVersion||0,
      librarySnapshotId:studioUniversePlan?.loadout?.librarySnapshotId||null,
      snapshotMatches:studioUniversePlan?.loadout?.snapshotMatches===true,
      atomicBindingReady:studioUniversePlan?.loadout?.atomicBindingReady===true,
      bindingBatch:freezeList(studioUniversePlan?.loadout?.bindingBatch||[]),
      bindingAction:studioUniversePlan?.loadout?.bindingAction||'RESOLVE_REQUIRED_ASSETS_BEFORE_BINDING',
      searchStats:freeze(studioUniversePlan?.loadout?.searchStats||{}),
      selectionContractVersion:Number(studioUniversePlan?.loadout?.selectionContractVersion||0),
      complete:studioUniversePlan?.loadout?.complete===true,
      unresolved:freezeList(studioUniversePlan?.loadout?.unresolved||[]),
      selections:freezeList(studioUniversePlan?.loadout?.selections||[]),
      resolutionMode:'LATEST_COMPATIBLE_INTERNAL_ASSET_AT_EXECUTION_TIME',
      genreRestrictionApplied:false,
      crossGenreReuseAllowed:true,
      genreUsedForEligibility:false,
      assetIdPinnedByFlow:false,
      gameplayAuthority:false
    }),
    requestedTypes:freezeList(selector.requestedTypes||[]),
    explicitRequestedTypes:freezeList(selector.explicitRequestedTypes||[]),
    missingTypes:freezeList(selector.missingTypes||[]),
    decisions,
    applyFirstSummary:freeze({
      enabled:decisions.some(row=>row.applyFirst?.enabled),
      candidateCount:decisions.reduce((sum,row)=>sum+(row.applyFirst?.candidates?.length||0),0),
      sequence:freezeList(['APPLY_USABLE_EXISTING_FIRST','OBSERVE_IN_GAME','DERIVE_WEAK_PARTS_ONLY','REAPPLY','NEW_AUTHORING_LAST']),
      existingAssetApplicationBeforeNewAuthoring:true,
      qualityGateStillRequired:true,
      newAuthoringOnlyAfterReusableCandidateFailure:true,
      visualVerificationAndVisualQualitySeparated:true,
      detailInvestmentPriority:freezeList(['SCREEN_SPACE_OCCUPANCY','PLAYER_DWELL_TIME','INTERACTION_FREQUENCY','HERO_BOSS_SIGNATURE_ROLE','CAMERA_PROXIMITY','GAMEPLAY_READABILITY'])
    }),
    contentSafety:freeze(currentRoadmap?.livingMotionVisualQualityContract?.assetAdaptation?.contentSafety||{}),
    generatedAssetOutputContract:GENERATED_ASSET_OUTPUT_CONTRACT,
    modelRouting,
    nativeAuthoringExecution,
    baseMaterialLoadout,
    allGameDynamicLibraryBinding,
    assetCustomization,
    qualityDNA,
    studioQuality120:freeze(studioUniversePlan?.quality120||{}),
    precisionProduction:freeze({...precisionProduction,qualityDNA,studioQuality120:studioUniversePlan?.quality120||null}),
    assetSynchronization,
    detailReview:studioUniversePlan?.customization?createAssetDetailReviewPlan({
      ...task.assetDetailReview,
      customization:assetSynchronization?.customization||studioUniversePlan.customization,
      platforms:task.assetDetailReview?.platforms||(['unity','web'].includes(resolvedTarget)?['UNITY','WEB']:[resolvedTarget.toUpperCase()])
    }):null,
    runtimeVisualReview,
    motionContinuityAudit,
    runtimeVisualAudit,
    runtimeVisualRepair,
    engineMeasurementCapture,
    motionRepairWorkUnit:task.motionRepairWorkUnit?freeze({...task.motionRepairWorkUnit,required:true,estimatedModificationMinutes:60,objectCount:task.motionRepairWorkUnit.objectCount??1,motionCount:task.motionRepairWorkUnit.motionCount??1,runtimeVerified:false}):null,
    sourceGlbReconstruction:freezeList((Array.isArray(task.sourceGlbs)?task.sourceGlbs:[]).map(source=>inspectVibeSourceGlb({repoRoot,source}))),
    mapDetailReconstruction,
    proceduralWorldLayout,
    autoBiomeSource:autoBiomeEvaluation.source,
    autoBiomeEvaluation,
    imageAssetCreation:freeze({
      enabled:referenceImageStudies.some(row=>['ASSET_CREATION','MAP_RECONSTRUCTION'].includes(row.request.purpose)),
      studies:freezeList(referenceImageStudies.filter(row=>['ASSET_CREATION','MAP_RECONSTRUCTION'].includes(row.request.purpose))),
      workflow:freezeList(['READ_ACTUAL_IMAGE_PIXELS','EXTRACT_VISIBLE_FORM_MATERIAL_AND_IDENTITY','DESIGN_UNSEEN_VIEWS_AND_ARTICULATION','SELECT_COMPATIBLE_BASE_OR_AUTHOR','CUSTOMIZE_AND_SCULPT_DETAILS','RIG_RETARGET_AND_ACT','COMPARE_REFERENCE_AND_RENDER','TARGET_NATIVE_VARIANTS_AND_RUNTIME_QA']),
      minimumQuality:studioUniversePlan?.customization?.minimumQuality||null,
      singleImageAccepted:true,missingTextBriefAllowed:true,
      unseenGeometryIsCreativeProposal:true,stillImageDoesNotProveMotion:true,
      pixelObservationRequired:true,
      ideaWorklist:referenceDrivenAssetIdeas,
      volumeWorklistOverlay:taskLocalReferenceVolumeActions,
      volumeWorklistOverlayCount:taskLocalReferenceVolumeActions.length,
      volumeWorklistOverlayConsumesBeforePersistentActions:true,
      ideaWorklistIsTaskLocal:true,
      ideaWorklistPersistenceForbidden:true,
      styleExpression:taskStyleExpression,
      referenceStyleSuggestion:freeze({...referenceStyleSuggestion}),
      conceptStyleLockWins:true,
      generatedAsset:false,runtimeVerified:false
    }),
    styleBible:assetSynchronization?.document?.styleBible||studioUniversePlan?.styleBible||null,
    motionStyle:assetSynchronization?.document?deriveMotionStyleVariant({style:assetSynchronization.document.motionStyle.profileKey,modifiers:assetSynchronization.document.motionStyle.modifiers}):motionStyle,
    qualityProfile:highEndActive?'HIGH_END_COMMERCIAL_NATIVE_PRESENTATION':'STANDARD_PRESENTATION',
    companyGraphicsLibrary:freeze({
      enabled:companyLibraryActive,
      graphicsProductionRoot:clean(companyLibrary?.graphicsProductionRoot)||'GRAPHICS_PRODUCTION',
      scheduler:clean(companyLibrary?.scheduler)||null,
      executionLane:clean(companyLibrary?.executionLane)||null,
      reusableProductionTarget:freeze(companyLibrary?.reusableProductionTarget||companyRegistry?.universalCoverage?.reusableProductionTargets||{}),
      platformProfile:resolvedTarget.toUpperCase(),
      characterNpcCustomization:freeze({
        enabled:true,
        requested:characterCustomizationRequested,
        contract:VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT,
        npcPopulationPreview:npcCustomizationPopulation,
        referenceDrivenIdeaCount:referenceDrivenAssetIdeas.filter(row=>row.domain==='CHARACTER').length,
        playerAndNpcShareAssetPool:true,
        productionVerified:false,
        gameplayAuthority:false
      }),
      baseArchetypes:freezeList(companyLibrary?.characterPreparation?.baseArchetypes||[]),
      modularParts:freezeList(companyLibrary?.characterPreparation?.modularParts||[]),
      weaponPacks:freezeList(unique([...(companyLibrary?.actionMotionLibrary?.weaponPacks||[]),...(companyRegistry?.duelCombatMotion?.weaponFamilies||[])])),
      survivalWildlife:freeze({
        enabled:companyRegistry?.survivalWildlifePack?.status==='PREPARED_SEMANTIC_LIBRARY',
        requested:survivalWildlifeRequested,
        requestedSpecies:requestedWildlifeSpecies,
        species:freezeList(companyRegistry?.survivalWildlifePack?.species||[]),
        playerSkins:freezeList(companyRegistry?.survivalWildlifePack?.playerSkins||[]),
        visualQuality:freeze(companyRegistry?.survivalWildlifePack?.visualQuality||{}),
        motionQuality:freezeList(companyRegistry?.survivalWildlifePack?.motionQuality||[]),
        reference:freeze(companyRegistry?.survivalWildlifePack?.reference||{}),
        playerMotionPreview:survivalWildlifeRequested?freeze(createSurvivalPlayerMotionProfile({
          platform:resolvedTarget==='roblox'?'ROBLOX':'UNITY',
          tool:requestedSurvivalTool
        })):null,
        wildlifeVisualPreview:survivalWildlifeRequested?freeze(createSurvivalWildlifeAssetProfile({
          species:requestedWildlifeSpecies||'BEAR',
          platform:resolvedTarget==='roblox'?'ROBLOX':'UNITY'
        })):null,
        wildlifeMotionPreview:survivalWildlifeRequested?freeze(createSurvivalWildlifeMotionProfile({
          species:requestedWildlifeSpecies||'BEAR',
          platform:resolvedTarget==='roblox'?'ROBLOX':'UNITY'
        })):null,
        runtimeVerificationRequired:companyRegistry?.survivalWildlifePack?.productionVerified!==true
      }),
      duelCombatMotion:freeze({
        enabled:companyRegistry?.duelCombatMotion?.status==='PREPARED_SEMANTIC_LIBRARY',
        requested:duelCombatRequested,
        requestedWeaponFamily,
        requestedMartialStyle,
        requestedCombatRole,
        authoringPreview:duelCombatRequested?freeze(createDuelCombatAuthoringRecipe({
          weaponFamily:requestedWeaponFamily||'UNARMED',
          martialStyle:requestedMartialStyle||'MMA_HYBRID',
          role:requestedCombatRole,
          platform:resolvedTarget==='roblox'?'ROBLOX':'UNITY'
        })):null,
        target:clean(companyRegistry?.duelCombatMotion?.target)||null,
        implementation:clean(companyRegistry?.duelCombatMotion?.implementation)||null,
        productionVerified:companyRegistry?.duelCombatMotion?.productionVerified===true,
        weaponFamilies:freezeList(companyRegistry?.duelCombatMotion?.weaponFamilies||[]),
        unarmedStyles:freezeList(companyRegistry?.duelCombatMotion?.unarmedStyles||[]),
        requiredRoles:freezeList(companyRegistry?.duelCombatMotion?.requiredRoles||[]),
        commonCombatCoverage:freezeList(companyRegistry?.duelCombatMotion?.commonCombatCoverage||[]),
        qualityRequirements:freezeList(companyRegistry?.duelCombatMotion?.qualityRequirements||[]),
        runtimeVerificationRequired:companyRegistry?.duelCombatMotion?.productionVerified!==true,
        exactThirdPartyClipCopyForbidden:companyRegistry?.rules?.referenceGameClipCopyForbidden===true
      }),
      motionMinimums:freeze(companyLibrary?.actionMotionLibrary?.minimumCoverage||{}),
      qualityRequirements:freezeList(companyLibrary?.actionMotionLibrary?.qualityRequirements||[]),
      reusableLibraries:freezeList(companyLibrary?.reusableLibraries||[]),
      preparedArtifactMayNotClaimProductionPass:companyLibrary?.promotionRules?.preparedArtifactMayNotClaimProductionPass===true,
      runtimeVerifiedConsumerRequiredBeforePromotion:companyLibrary?.promotionRules?.runtimeVerifiedConsumerRequiredBeforeCompanyAssetPromotion===true,
      platformSpecificReauthoringRequired:companyLibrary?.promotionRules?.platformSpecificReauthoringRequired===true,
      mandatoryConsumer:companyLibrary?.consumption?.requiredForEveryNativeGameDevelopment===true&&['unity','roblox','web'].includes(resolvedTarget),
      lookupBeforeAssetChoice:companyLibrary?.consumption?.lookupBeforeAssetChoice===true,
      externalGapFillBeforeNewAuthoring:companyLibrary?.gapFill?.enabled===true,
      gapFillOrder:freezeList(companyLibrary?.gapFill?.order||[]),
      studioMotionTarget:clean(companyLibrary?.studioMotionProgram?.target)||null,
      studioMotionPriority:freezeList(companyLibrary?.studioMotionProgram?.priorityBootstrap||[]),
      baseMotionQualityWorkSession:freeze(companyLibrary?.studioMotionProgram?.baseQualityWorkSession||{}),
      humanoidFoundation:freeze(companyLibrary?.studioMotionProgram?.humanoidFoundation||{}),
      creatureFamilies:freezeList(companyLibrary?.studioMotionProgram?.creatureFamilies||[]),
      bipedCreature:freeze({
        enabled:companyLibrary?.bipedCreatureMotionStudio?.status==='ACTIVE_EXECUTABLE_CONTRACT',
        target:clean(companyLibrary?.bipedCreatureMotionStudio?.target)||null,
        taxonomy:freeze(companyLibrary?.bipedCreatureMotionStudio?.taxonomy||{}),
        sharedRigDoesNotImplySharedMotionIdentity:companyLibrary?.bipedCreatureMotionStudio?.sharedRigDoesNotImplySharedMotionIdentity===true,
        speedScaleOnlyVariationForbidden:companyLibrary?.bipedCreatureMotionStudio?.speedScaleOnlyVariationForbidden===true,
        specialBodyPartBindings:freezeList(companyLibrary?.bipedCreatureMotionStudio?.specialBodyPartBindings||[]),
        minotaurProfile:freeze(companyLibrary?.bipedCreatureMotionStudio?.minotaurProfile||{}),
        goblinProfile:freeze(companyLibrary?.bipedCreatureMotionStudio?.goblinProfile||{}),
        runtimeQa:freezeList(companyLibrary?.bipedCreatureMotionStudio?.runtimeQa||[])
      }),
      styleVariants:freeze({
        enabled:companyLibrary?.styleVariantTransformation?.status==='ACTIVE_EXECUTABLE_CONTRACT',
        target:clean(companyLibrary?.styleVariantTransformation?.target)||null,
        supportedStyles:freezeList(companyLibrary?.styleVariantTransformation?.supportedStyleFamilies||[]),
        transformAxes:freezeList(companyLibrary?.styleVariantTransformation?.transformAxes||[]),
        cartoonProfile:freeze(companyLibrary?.styleVariantTransformation?.cartoonProfile||{}),
        interLibraryBindings:freezeList(companyLibrary?.styleVariantTransformation?.interLibraryBindings||[]),
        graphRule:clean(companyLibrary?.styleVariantTransformation?.graphRule)||null,
        styleLockAlwaysWins:companyLibrary?.styleVariantTransformation?.styleLockAlwaysWins===true,
        gameplayAuthorityImmutable:companyLibrary?.styleVariantTransformation?.preservationRules?.gameplayBalanceSaveProgressionEconomyHitCooldownMultiplayerIntentImmutable===true,
        rootMotionEnvelopeRequired:companyLibrary?.styleVariantTransformation?.preservationRules?.rootMotionMustRespectAuthoritativeMovementEnvelope===true,
        contactMarkersSynchronized:companyLibrary?.styleVariantTransformation?.preservationRules?.contactMarkersMustRemainSynchronized===true,
        sameSourceMayHaveMultipleStyleVariants:companyLibrary?.styleVariantTransformation?.preservationRules?.sameSourceCanProduceMultipleStyleVariants===true,
        runtimeVerificationRequired:companyLibrary?.styleVariantTransformation?.preservationRules?.styleVariantPromotionRequiresTargetGameRuntimeVerification===true
      }),
      motionDirector:freeze({
        enabled:companyLibrary?.motionDirectorSystem?.status==='ACTIVE_EXECUTABLE_CONTRACT',
        target:clean(companyLibrary?.motionDirectorSystem?.target)||null,
        implementation:clean(companyLibrary?.motionDirectorSystem?.implementation)||null,
        internalModuleOnly:companyLibrary?.motionDirectorSystem?.internalModuleOnly===true,
        continuousExpansion:companyLibrary?.motionDirectorSystem?.continuousExpansion?.enabled===true,
        noArtificialMotionCategoryCap:companyLibrary?.motionDirectorSystem?.continuousExpansion?.noArtificialMotionCategoryCap===true,
        noArtificialCombinationCap:companyLibrary?.motionDirectorSystem?.continuousExpansion?.noArtificialCombinationCap===true,
        compositionChannels:freezeList(companyLibrary?.motionDirectorSystem?.compositionChannels||[]),
        motionDNAFields:freezeList(companyLibrary?.motionDirectorSystem?.motionDNAFields||[]),
        motionFamilies:freeze(companyLibrary?.motionDirectorSystem?.motionFamilies||{}),
        grammars:freeze(companyLibrary?.motionDirectorSystem?.motionGrammar||{}),
        compatibilityDimensions:freezeList(companyLibrary?.motionDirectorSystem?.compatibilityGraph?.dimensions||[]),
        contextInputs:freezeList(companyLibrary?.motionDirectorSystem?.contextSelector?.inputs||[]),
        reactionInputs:freezeList(companyLibrary?.motionDirectorSystem?.reactionMatcher?.inputs||[]),
        pairFamilies:freezeList(companyLibrary?.motionDirectorSystem?.pairMotion?.families||[]),
        speciesSignatureSlots:freezeList(companyLibrary?.motionDirectorSystem?.speciesSignature?.slots||[]),
        mutationAllowed:freezeList(companyLibrary?.motionDirectorSystem?.motionMutation?.allowed||[]),
        variationMemory:freeze(companyLibrary?.motionDirectorSystem?.variationMemory||{}),
        libraryGraphNodes:freezeList(companyLibrary?.motionDirectorSystem?.libraryInterlink?.nodes||[]),
        platformAdapters:freeze(companyLibrary?.motionDirectorSystem?.platformAdapters||{}),
        runtimeQa:freezeList(companyLibrary?.motionDirectorSystem?.runtimeQa||[]),
        transitionDirector:freeze(companyLibrary?.motionDirectorSystem?.transitionDirector||{}),
        automaticContactQa:freeze(companyLibrary?.motionDirectorSystem?.automaticContactQa||{}),
        gameplayEventMotionBinding:freeze(companyLibrary?.motionDirectorSystem?.gameplayEventMotionBinding||{}),
        proceduralMotionLayer:freeze(companyLibrary?.motionDirectorSystem?.proceduralMotionLayer||{}),
        groupMotionDirector:freeze(companyLibrary?.motionDirectorSystem?.groupMotionDirector||{}),
        multiActorMotion:freeze(companyLibrary?.motionDirectorSystem?.multiActorMotion||{}),
        emotionIntentLayer:freeze(companyLibrary?.motionDirectorSystem?.emotionIntentLayer||{}),
        motionLod:freeze(companyLibrary?.motionDirectorSystem?.motionLod||{}),
        motionLineage:freeze(companyLibrary?.motionDirectorSystem?.motionLineage||{}),
        runtimeMotionLearning:freeze(companyLibrary?.motionDirectorSystem?.runtimeMotionLearning||{}),
        gameplayAuthority:companyLibrary?.motionDirectorSystem?.authorityGuard?.motionDirectorOwnsPresentationSelectionAndCompositionOnly===true?false:null
      }),
      motionBootstrap:freeze({
        status:clean(companyRegistry?.motionBootstrap?.status)||null,
        productionVerified:companyRegistry?.motionBootstrap?.productionVerified===true,
        setCount:Array.isArray(companyRegistry?.motionBootstrap?.sets)?companyRegistry.motionBootstrap.sets.length:0,
        setIds:freezeList((companyRegistry?.motionBootstrap?.sets||[]).map(row=>clean(row.id)).filter(Boolean)),
        archetypes:freezeList((companyRegistry?.motionBootstrap?.sets||[]).map(row=>clean(row.archetype)).filter(Boolean)),
        bodyPlans:freezeList([...new Set((companyRegistry?.motionBootstrap?.sets||[]).map(row=>clean(row.bodyPlan)).filter(Boolean))]),
        platformTargets:freezeList(companyRegistry?.motionBootstrap?.platformTargets||[]),
        verificationRule:clean(companyRegistry?.motionBootstrap?.verificationRule)||null
      }),
      motionAutoGapFill:freeze({
        enabled:motionAutoGapActive,
        target:'AUTOMATIC_MOTION_COVERAGE_GAP_FILL',
        scanTriggers:freezeList(companyLibrary?.autoMotionCoverageGapFill?.scanTriggers||[]),
        requiredCoverageGroups:freezeList(companyLibrary?.autoMotionCoverageGapFill?.requiredCoverageGroups||[]),
        fillOrder:freezeList(companyLibrary?.autoMotionCoverageGapFill?.fillOrder||[]),
        baselineMinimums:freeze(companyLibrary?.autoMotionCoverageGapFill?.baselineMinimums||{}),
        bodyPlanAdjustments:freeze(companyLibrary?.autoMotionCoverageGapFill?.bodyPlanAdjustments||{}),
        preparedSemanticNeverVerified:companyLibrary?.autoMotionCoverageGapFill?.promotionGate?.preparedSemanticNeverEqualsRuntimeVerified===true,
        usagePriorityEnabled:companyLibrary?.autoMotionCoverageGapFill?.usagePriority?.enabled===true,
        duplicateControlEnabled:companyLibrary?.autoMotionCoverageGapFill?.duplicateControl?.enabled===true,
        auditedSetCount:motionAutoFillPlans.length,
        incompleteSetCount:motionAutoFillPlans.filter(row=>!row.complete).length,
        verifiedCompleteSetCount:motionAutoFillPlans.filter(row=>row.verifiedComplete).length,
        plannedSemanticSeedCount:motionAutoFillPlans.reduce((n,row)=>n+row.semanticSeeds.length,0),
        plans:freezeList(prioritizedMotionAutoFillPlans),
        // 기존 자산 제작·선택 흐름에 묶인 공용 직업/스킬/몬스터 모션 데이터.
        sharedGenreKits:freeze({
          state:sharedMotionRequestState,genre:sharedMotionGenre||null,
          platform:resolvedTarget.toUpperCase(),
          career:sharedMotionCareer,monster:sharedMotionMonster,
          careers:sharedMotionCareers,monsters:sharedMotionMonsters,
          unresolvedCareers:sharedMotionUnresolvedCareers,
          unresolvedSpecies:sharedMotionUnresolvedSpecies,
          preparedSemanticCannotBeVerifiedRuntime:true,
          nativeEngineRigAndContactQaRequired:true,
          gameplayAndSaveAuthorityRetained:true,
          newPipelineCreated:false
        })
      }),
      studioAssetUniverse:freeze({
        enabled:universeActive,
        target:clean(universeContract?.target)||null,
        implementation:clean(universeContract?.implementation)||null,
        internalModuleOnly:universeContract?.internalModuleOnly===true,
        phases:freeze(universeContract?.phases||{}),
        families:freeze(Object.keys(universeContract?.families||{})),
        creatureBodyPlanTargetMinimum:Number(universeContract?.creatureUniverse?.bodyPlanTargetMinimum||0),
        creatureSpeciesTargetMinimum:Number(universeContract?.creatureUniverse?.speciesTargetMinimum||0),
        creatureBodyPlans:freezeList(universeContract?.creatureUniverse?.bodyPlans||[]),
        creatureSpecies:freezeList(universeContract?.creatureUniverse?.species||[]),
        clothingLayerSlots:freezeList(universeContract?.clothingAndArmor?.layerSlots||[]),
        clothingThemes:freezeList(universeContract?.clothingAndArmor?.themes||[]),
        buildingThemes:freezeList(universeContract?.buildingGrammar?.themes||[]),
        buildingRoomKits:freezeList(universeContract?.buildingGrammar?.roomKits||[]),
        biomes:freezeList(universeContract?.biomeDna?.biomes||[]),
        materialSurfaces:freezeList(universeContract?.materialLibrary?.surfaces||[]),
        audioFamilies:freezeList(universeContract?.audioVariation?companyRegistry?.studioAssetUniverse?.audioCatalog?.families||[]:[]),
        baseMaterialLibrary:freeze({
          status:clean(companyRegistry?.baseMaterialLibrary?.status)||null,
          productionVerified:companyRegistry?.baseMaterialLibrary?.productionVerified===true,
          atomCount:Number(companyRegistry?.baseMaterialLibrary?.atomCount||0),
          families:freeze(companyRegistry?.baseMaterialLibrary?.families||{}),
          mutationAxes:freezeList(companyRegistry?.baseMaterialLibrary?.mutationAxes||[]),
          combinationRules:freeze(companyRegistry?.baseMaterialLibrary?.combinationRules||{})
        }),
        variantRecipeTemplates:freezeList(companyRegistry?.variantRecipeTemplates||[]),
        identityBudgets:freeze(companyRegistry?.identityBudgets||{}),
        baseMaterialRotation:freeze({
          policy:freeze(companyRegistry?.baseMaterialRotation||{}),
          current:freeze(studioUniversePlan?.baseMaterialRotation||{})
        }),
        gameVisualDna:freeze(studioUniversePlan?.gameVisualDna||{}),
        loadout:freeze(studioUniversePlan?.loadout||{}),
        futureDemand:freeze(studioUniversePlan?.futureDemand||{}),
        usageFeedback:freeze(studioUniversePlan?.usageFeedback||{}),
        testbed:freeze(studioUniversePlan?.testbed||{}),
        quality120:freeze(studioUniversePlan?.quality120||{}),
        coverage:freeze(studioUniversePlan?.coverage||{}),
        heatmap:freezeList(studioUniversePlan?.heatmap?.rows||[]),
        highestPriorityGap:freeze(studioUniversePlan?.heatmap?.highestPriorityGap||null),
        gapFill:freeze(studioUniversePlan?.gapFill||{}),
        plannedSemanticSeedCount:Number(studioUniversePlan?.gapFill?.actions?.reduce((n,row)=>n+(row.semanticSeeds?.length||0),0)||0),
        autonomous24h:universeContract?.autonomousGapFill24h?.enabled===true,
        preparedSemanticMayNotClaimVerified:universeContract?.autonomousGapFill24h?.preparedSemanticMayNotClaimVerified===true,
        actualRuntimeConsumerRequiredBeforePromotion:universeContract?.autonomousGapFill24h?.actualRuntimeConsumerRequiredBeforePromotion===true,
        existingCanonicalLearningChainOnly:universeContract?.runtimeLearning?.existingCanonicalLearningChainOnly===true,
        conceptDirector:freeze({
          enabled:universeContract?.conceptDirector?.enabled===true,
          presetFamilies:freezeList(universeContract?.conceptDirector?.presetFamilies||[]),
          requested:freeze(studioUniversePlan?.concept||{}),
          axes:freeze(universeContract?.conceptDirector?.axes||{}),
          weightedBlendAllowed:universeContract?.conceptDirector?.weightedBlendAllowed===true,
          styleLockWins:universeContract?.conceptDirector?.gameStyleLockWinsOverGenericPreset===true,
          conceptConflictQaRequired:universeContract?.conceptDirector?.conceptConflictQaRequired===true,
          propagation:freezeList(universeContract?.conceptDirector?.conceptMustPropagateTo||[])
        }),
        worldGenerationStudio:freeze({
          enabled:universeContract?.worldGenerationStudio?.enabled===true,
          implementation:clean(universeContract?.worldGenerationStudio?.implementation)||null,
          referenceInputs:freezeList(universeContract?.worldGenerationStudio?.referenceAbstraction?.allowedInputs||[]),
          extractOnly:freezeList(universeContract?.worldGenerationStudio?.referenceAbstraction?.extractOnly||[]),
          directLayoutCopyForbidden:universeContract?.worldGenerationStudio?.referenceAbstraction?.directMapLayoutLandmarkOrDistinctiveSceneCopyForbidden===true,
          mapDnaFields:freezeList(universeContract?.worldGenerationStudio?.mapDnaFields||[]),
          generationPipeline:freezeList(universeContract?.worldGenerationStudio?.generationPipeline||[]),
          routeGrammar:freeze(universeContract?.worldGenerationStudio?.routeGrammar||{}),
          streaming:freeze(universeContract?.worldGenerationStudio?.runtimeStreaming||{}),
          learning:freeze(universeContract?.worldGenerationStudio?.learning||{}),
          visionObservationContract:freeze(universeContract?.worldGenerationStudio?.referenceAbstraction?.visionObservationContract||{}),
          referenceImageStudies,
          readyObservationCount:referenceImageStudies.filter(row=>row.request?.ready&&row.observation?.valid).length,
          verifiedObservationCount:referenceImageStudies.filter(row=>row.observation?.verifiedAgainstSource===true).length
        })
      }),
      retargetCleanupRequirements:freezeList(companyLibrary?.studioMotionProgram?.retargetCleanupRequirements||[]),
      unarmedCombat:freeze({
        enabled:companyLibrary?.unarmedCombatStudio?.status==='ACTIVE_EXECUTABLE_CONTRACT',
        target:clean(companyLibrary?.unarmedCombatStudio?.target)||null,
        noArtificialStyleOrMotionCap:companyLibrary?.unarmedCombatStudio?.noArtificialStyleOrMotionCap===true,
        styleFamilies:freezeList(companyLibrary?.unarmedCombatStudio?.supportedStyleFamilies||[]),
        motionFamilies:freeze(companyLibrary?.unarmedCombatStudio?.motionFamilies||{}),
        comboRoles:freezeList(companyLibrary?.unarmedCombatStudio?.comboMotionGrammar?.roles||[]),
        motionMetadata:freezeList(companyLibrary?.unarmedCombatStudio?.comboMotionGrammar?.motionMetadata||[]),
        qualityRequirements:freezeList(companyLibrary?.unarmedCombatStudio?.qualityRequirements||[]),
        timingMarkersCannotOwnGameplayRules:companyLibrary?.unarmedCombatStudio?.comboMotionGrammar?.animationMayExposeTimingMarkersButAuthoritativeHitboxDamageCooldownAndComboRulesRemainGameplayOwned===true,
        externalLicensedMotionGapFill:companyLibrary?.unarmedCombatStudio?.externalMotionUse?.searchExternalLicensedMotionBeforeAuthoringMissingCoverage===true,
        platformNativeRuntimeVerificationRequired:companyLibrary?.unarmedCombatStudio?.externalMotionUse?.retargetCleanupAndPlatformNativeRuntimeValidationRequired===true
      }),
      verifiedCompanyAssetCount:verifiedCompanyManifestAssets(companyRegistry).length,
      externalSourceCount:Array.isArray(companyRegistry?.externalSources)?companyRegistry.externalSources.length:0,
      externalSourceIds:freezeList((companyRegistry?.externalSources||[]).map(row=>clean(row.id)).filter(Boolean))
    }),
    highEndVisual:freeze({
      enabled:highEndActive,
      target:clean(highEnd?.target)||null,
      visualTargetFrames:freezeList(highEnd?.visualTargetFrames?.roles||[]),
      defaultAssetCategories:freezeList(highEnd?.defaultAssetApplication?.categories||[]),
      mutationCapabilities:freezeList(highEnd?.assetMutationAndExpansion?.allowedCapabilities||[]),
      heroQualityTargets:freezeList(highEnd?.qualityHierarchy?.HERO||[]),
      worldIdentityTargets:freezeList(highEnd?.qualityHierarchy?.WORLD_IDENTITY||[]),
      backgroundAndEnvironmentFirstClass:highEnd?.defaultAssetApplication?.backgroundAndEnvironmentFirstClass===true,
      antiKitbashGateRequired:highEnd?.cohesion?.antiKitbashGateRequired===true,
      internalPlatformReleasePresentationGateRequired:highEnd?.internalPlatformReleasePresentationGateRequired===true,
      publicReleasePresentationGateRequired:highEnd?.publicReleasePresentationGateRequired===true,
      presentationCompletionIsTerminal:highEnd?.presentationCompletionIsTerminal===true,
      continuousEvolution:highEnd?.continuousEvolution?.enabled===true,
      cinematicDirectionRequired:highEnd?.cinematicDirection?.enabled===true,
      ownerChangeRequestStabilityRequired:highEnd?.ownerChangeRequestStability?.enabled===true
    }),
    capabilities:freeze({
      webDirectAuthoring:WEB_DIRECT_AUTHORING,
      unityDirectAuthoring:UNITY_DIRECT_AUTHORING,
      robloxDirectAuthoring:ROBLOX_DIRECT_AUTHORING,
      binaryAuthoringKinds:BINARY_AUTHORING_KINDS,
      canChooseReuse:true,
      canChooseDirectAuthoring:['web','unity','roblox'].includes(resolvedTarget),
      canRequestGenerator:true
    }),
    summary:freeze({
      decisionCount:decisions.length,
      reuseCandidateTypes:reuseCount,
      sameGameRobloxCandidateTypes:sameGameCount,
      discoveredSameGameRobloxAssets:sameGameRobloxAssets.length,
      baseMaterialSelectedAtoms:baseMaterialLoadout.selectedAtomCount,
      robloxSelectionHandoffRequired:baseMaterialLoadout.robloxSelectionHandoff.handoffRequired,
      companyCandidateTypes:companyCount,
      repositoryCandidateTypes:repositoryCount,
      externalCandidateTypes:externalCount,
      directAuthorableTypes:directCount,
      missingSelectorTypes:(selector.missingTypes||[]).length,
      heroModelRequested:modelRouting.heroRequested,
      selectedAssetModel:modelRouting.selectedModel,
      dccAuthoringRequiredTypes:nativeAuthoringExecution.dcc.requiredTypes.length,
      nativeTextAuthoringRequiredTypes:nativeAuthoringExecution.nativeText.requiredTypes.length
    }),
    policy:freeze({
      qualityAndGameIdentityFirst:true,
      artDirectionStyleLockRequiredBeforeAssetChoice:true,
      backgroundMustMatchWorldRegionAndNarrativeContext:true,
      monsterVisualMustMatchWorldEcologyAndCombatRole:true,
      actionActorStateSetRequired:freezeList(['IDLE','MOVE','ATTACK','HIT','DEATH']),
      webPresentationMustPassBeforeNativeHandoff:false,
      unityWebValidationSurfaceOnly:true,
      nativeDevelopmentAdmissionUsesMinimumDesign:true,
      defaultPurposefulAssetsRequired:highEnd?.defaultAssetApplication?.enabled===true,
      assetMutationAndExpansionRequired:highEnd?.assetMutationAndExpansion?.enabled===true,
      environmentAndBackgroundFirstClass:highEnd?.defaultAssetApplication?.backgroundAndEnvironmentFirstClass===true,
      visualTargetFramesRequired:highEnd?.visualTargetFrames?.required===true,
      antiKitbashGateRequired:highEnd?.cohesion?.antiKitbashGateRequired===true,
      beforeAfterVisualRegressionRequired:highEnd?.runtimeQa?.beforeAfterVisualRegressionRequired===true,
      existingAssetIsCandidateNotMandatory:true,
      crossPlatformWebAssetDirectReuseForbidden:true,
      nativeReuseRequiresTargetCompatibility:true,
      licenseAndCommercialUseGateRequired:true,
      animationEvidenceRequiredForActors:true,
      mobilePerformanceRequired:true,
      noEmojiPlaceholder:true,
      noGeometricPlaceholder:true,
      noPlaceholderMonsterOrCharacter:true,
      noContextMismatchBackground:true,
      directAuthoredSvgCanvasMustBeFinalQualityNotPlaceholder:true,
      nativeProceduralAuthoringMustBeFinalQualityNotPrimitivePlaceholder:true,
      composedLowPolyRequiresMultipleMeaningfulPartsAndStyleLock:true,
      binaryAssetsDirectTextEditForbidden:true,
      gameplaySaveProgressionEconomyMutationForbiddenForAssetReasons:true,
      sourceAndTransformProvenanceRequiredForReuse:true,
      authoringGeneratorRequestDoesNotCountAsAssetCompleted:true,
      assetUseRequiresRuntimeVisualQa:true,
      siblingTopLevelGraphicsTasksForbidden:true,
      internalModuleMayNotSelfAcceptGraphicsPass:true,
      allAssetDecisionsFanInToGraphicsProductionRoot:true,
      continuousPresentationEvolution:highEnd?.continuousEvolution?.enabled===true,
      graphicsPassIsCheckpointNotTerminal:highEnd?.graphicsPassMeaning==='VERIFIED_PRESENTATION_CHECKPOINT_NOT_TERMINAL_COMPLETION',
      highEndPresentationCompletionIsReleaseGate:false,
      ownerChangeRequestStabilityRequired:highEnd?.ownerChangeRequestStability?.enabled===true,
      companyGraphicsLibrary24h:companyLibraryActive,
      companyLibraryLookupRequiredBeforeNativeAssetChoice:companyLibrary?.consumption?.lookupBeforeAssetChoice===true,
      sameGameRobloxAssetDiscoveryEnabled:resolvedTarget==='roblox',
      sameGameRobloxAssetIsCandidateOnlyUntilRuntimeVerified:true,
      unverifiedSameGameRobloxAssetDoesNotOutrankVerifiedCompanyAsset:true,
      existingRepositoryInventoryBeforeExternal:companyLibrary?.gapFill?.order?.[0]==='INVENTORY_EXISTING_REPOSITORY_ASSETS',
      externalGapFillBeforeNewAuthoring:companyLibrary?.gapFill?.enabled===true,
      unityRobloxLibraryVariantsSeparated:companyLibrary?.promotionRules?.platformSpecificReauthoringRequired===true,
      actionReadyMotionVarietyRequired:companyLibraryActive,
      studioGradeMotionRequired:companyLibrary?.studioMotionProgram?.target==='STUDIO_GRADE_GAME_MOTION',
      unarmedVersusActionMotionRequired:companyLibrary?.unarmedCombatStudio?.status==='ACTIVE_EXECUTABLE_CONTRACT',
      unarmedStyleResearchNoArtificialCap:companyLibrary?.unarmedCombatStudio?.noArtificialStyleOrMotionCap===true,
      wuxiaUnarmedMotionResearch:companyLibrary?.unarmedCombatStudio?.supportedStyleFamilies?.includes('WUXIA_UNARMED_FANTASY')===true,
      unarmedAnimationMarkersCannotOwnGameplayRules:companyLibrary?.unarmedCombatStudio?.comboMotionGrammar?.animationMayExposeTimingMarkersButAuthoritativeHitboxDamageCooldownAndComboRulesRemainGameplayOwned===true,
      pairedThrowPlatformRuntimeVerificationRequired:companyLibrary?.unarmedCombatStudio?.platformAdaptation?.pairedTwoActorThrowAlignmentMustBeReauthoredAndRuntimeVerifiedPerPlatform===true,
      retargetAndCleanupRequiredForExternalMotion:companyLibrary?.studioMotionProgram?.externalMotionUse?.retargetAndCleanupRequired===true,
      speciesMotionStudyRequired:companyLibrary?.studioMotionProgram?.creatureRules?.speciesReferenceStudyRequired===true,
      bipedCreatureBodyPlanMotionRequired:companyLibrary?.bipedCreatureMotionStudio?.status==='ACTIVE_EXECUTABLE_CONTRACT',
      sharedRigDoesNotImplySharedMotionIdentity:companyLibrary?.bipedCreatureMotionStudio?.sharedRigDoesNotImplySharedMotionIdentity===true,
      bipedSpeedScaleOnlyVariationForbidden:companyLibrary?.bipedCreatureMotionStudio?.speedScaleOnlyVariationForbidden===true,
      styleVariantDerivationAllowed:companyLibrary?.styleVariantTransformation?.status==='ACTIVE_EXECUTABLE_CONTRACT',
      cartoonStyleVariantAllowed:companyLibrary?.styleVariantTransformation?.supportedStyleFamilies?.includes('CARTOON')===true,
      styleVariantPreservesGameplayAuthority:companyLibrary?.styleVariantTransformation?.preservationRules?.gameplayBalanceSaveProgressionEconomyHitCooldownMultiplayerIntentImmutable===true,
      creatureLibraryGraphInterlinkRequired:Array.isArray(companyLibrary?.styleVariantTransformation?.interLibraryBindings)&&companyLibrary.styleVariantTransformation.interLibraryBindings.includes('CREATURE_RIG_LIBRARY')&&companyLibrary.styleVariantTransformation.interLibraryBindings.includes('ACTION_MOTION_LIBRARY'),
      composableMotionDirectorRequired:companyLibrary?.motionDirectorSystem?.status==='ACTIVE_EXECUTABLE_CONTRACT',
      motionDirectorContinuousExpansion:companyLibrary?.motionDirectorSystem?.continuousExpansion?.enabled===true,
      motionDirectorNoArtificialCombinationCap:companyLibrary?.motionDirectorSystem?.continuousExpansion?.noArtificialCombinationCap===true,
      motionDNARequired:Array.isArray(companyLibrary?.motionDirectorSystem?.motionDNAFields)&&companyLibrary.motionDirectorSystem.motionDNAFields.includes('BODY_PLAN')&&companyLibrary.motionDirectorSystem.motionDNAFields.includes('COMBAT_ROLE'),
      motionCompatibilityGraphRequired:companyLibrary?.motionDirectorSystem?.compatibilityGraph?.required===true,
      contextMotionSelectorRequired:companyLibrary?.motionDirectorSystem?.contextSelector?.enabled===true,
      reactionMatcherRequired:companyLibrary?.motionDirectorSystem?.reactionMatcher?.enabled===true,
      pairMotionRequired:companyLibrary?.motionDirectorSystem?.pairMotion?.enabled===true,
      variationMemoryRequired:companyLibrary?.motionDirectorSystem?.variationMemory?.enabled===true,
      transitionDirectorRequired:companyLibrary?.motionDirectorSystem?.transitionDirector?.enabled===true,
      automaticContactQaRequired:companyLibrary?.motionDirectorSystem?.automaticContactQa?.enabled===true,
      gameplayEventMotionBindingRequired:companyLibrary?.motionDirectorSystem?.gameplayEventMotionBinding?.enabled===true,
      proceduralMotionLayerRequired:companyLibrary?.motionDirectorSystem?.proceduralMotionLayer?.enabled===true,
      groupMotionDirectorRequired:companyLibrary?.motionDirectorSystem?.groupMotionDirector?.enabled===true,
      multiActorMotionRequired:companyLibrary?.motionDirectorSystem?.multiActorMotion?.enabled===true,
      emotionIntentLayerRequired:companyLibrary?.motionDirectorSystem?.emotionIntentLayer?.enabled===true,
      motionLodRequired:companyLibrary?.motionDirectorSystem?.motionLod?.enabled===true,
      motionLineageRequired:companyLibrary?.motionDirectorSystem?.motionLineage?.enabled===true,
      verifiedRuntimeMotionLearningRequired:companyLibrary?.motionDirectorSystem?.runtimeMotionLearning?.enabled===true,
      preparedSemanticCannotTeachPositiveMastery:companyLibrary?.motionDirectorSystem?.runtimeMotionLearning?.preparedSemanticMayNotIncreaseMastery===true,
      rawRuntimeTelemetryDirectTrainingForbidden:companyLibrary?.motionDirectorSystem?.runtimeMotionLearning?.rawTelemetryMayNotCreateTrainingSample===true,
      preparedSemanticMotionSetsDoNotCountAsVerified:companyRegistry?.motionBootstrap?.status==='PREPARED_SEMANTIC_LIBRARY'&&companyRegistry?.motionBootstrap?.productionVerified!==true,
      automaticMotionCoverageGapFill:motionAutoGapActive,
      automaticMotionGapSemanticPreparationAllowed:companyLibrary?.autoMotionCoverageGapFill?.semanticGapPreparation?.enabled===true,
      automaticMotionGapMayNotSelfPromote:companyLibrary?.autoMotionCoverageGapFill?.semanticGapPreparation?.mayNotPromoteCompanyAsset===true,
      motionGapUsagePriorityRequired:companyLibrary?.autoMotionCoverageGapFill?.usagePriority?.enabled===true,
      motionGapDuplicateSuppressionRequired:companyLibrary?.autoMotionCoverageGapFill?.duplicateControl?.enabled===true,
      motionBootstrapAvailable:Array.isArray(companyRegistry?.motionBootstrap?.sets)&&companyRegistry.motionBootstrap.sets.length>0,
      studioAssetUniverseRequired:universeActive,
      universalAssetCoverageScannerRequired:universeContract?.universalCoverageScanner?.enabled===true,
      crossAssetCompatibilityRequired:universeContract?.crossAssetCompatibilityGraph?.enabled===true,
      assetIdentityQaRequired:universeContract?.assetIdentityQa?.enabled===true,
      styleBibleGeneratorRequired:universeContract?.styleBibleGenerator?.enabled===true,
      clothingLayerCompatibilityRequired:universeContract?.clothingAndArmor?.layerCompatibilityRequired===true,
      buildingGrammarRequired:Array.isArray(universeContract?.buildingGrammar?.hardRules)&&universeContract.buildingGrammar.hardRules.length>0,
      biomeDnaRequired:Array.isArray(universeContract?.biomeDna?.biomes)&&universeContract.biomeDna.biomes.length>0,
      libraryHeatmapRequired:universeContract?.libraryHeatmap?.enabled===true,
      autonomousLibraryPopulation24h:universeContract?.autonomousGapFill24h?.enabled===true,
      semanticAssetSeedCannotSelfPromote:universeContract?.autonomousGapFill24h?.preparedSemanticMayNotClaimVerified===true,
      universalAssetLearningUsesExistingCanonicalChain:universeContract?.runtimeLearning?.existingCanonicalLearningChainOnly===true,
      conceptDirectorRequired:universeContract?.conceptDirector?.enabled===true,
      weightedConceptBlendAllowed:universeContract?.conceptDirector?.weightedBlendAllowed===true,
      conceptConflictQaRequired:universeContract?.conceptDirector?.conceptConflictQaRequired===true,
      adaptiveWorldGenerationRequired:universeContract?.worldGenerationStudio?.enabled===true,
      referenceStructureAbstractionRequired:Array.isArray(universeContract?.worldGenerationStudio?.referenceAbstraction?.extractOnly)&&universeContract.worldGenerationStudio.referenceAbstraction.extractOnly.length>0,
      directReferenceMapCopyForbidden:universeContract?.worldGenerationStudio?.referenceAbstraction?.directMapLayoutLandmarkOrDistinctiveSceneCopyForbidden===true,
      mapDnaRequired:Array.isArray(universeContract?.worldGenerationStudio?.mapDnaFields)&&universeContract.worldGenerationStudio.mapDnaFields.length>0,
      seamlessStreamingPlanRequired:universeContract?.worldGenerationStudio?.runtimeStreaming?.perceivedSeamlessStreamingTarget===true,
      referenceImageObservationSupported:universeContract?.worldGenerationStudio?.referenceAbstraction?.visionObservationContract?.enabled===true,
      rawProtectedReferenceImagePersistentLearningForbidden:universeContract?.worldGenerationStudio?.referenceAbstraction?.visionObservationContract?.rawImagePersistentLearningForbidden===true,
      referenceObservationMustBeSourceBound:universeContract?.worldGenerationStudio?.referenceAbstraction?.visionObservationContract?.observationMustBeBoundToSourceId===true,
      gameVisualDnaRequired:universeContract?.gameVisualDna?.enabled===true,
      assetLoadoutSelectorRequired:universeContract?.assetLoadoutSelector?.enabled===true,
      internalLibraryGenreRestrictionForbidden:true,
      crossGenreInternalAssetReuseAllowed:true,
      genreMayInfluencePreferenceOnly:true,
      futureDemandForecastEnabled:universeContract?.futureDemandForecast?.enabled===true,
      studioTestbedEnabled:universeContract?.studioTestbed?.enabled===true,
      verifiedUsageFeedbackEnabled:universeContract?.verifiedUsageFeedback?.enabled===true,
      platformVariantOptimizerEnabled:universeContract?.platformVariantOptimizer?.enabled===true,
      latestExplicitOwnerIntentWinsWithinSameScope:highEnd?.ownerChangeRequestStability?.latestExplicitOwnerIntentWinsWithinSameScope===true,
      wrapperOrShadowPresentationAccumulationForbidden:highEnd?.ownerChangeRequestStability?.wrapperOverrideV2FinalTemporaryPatchAccumulationForbidden===true
    }),
    authority:'graphics-production-input-plan-only'
  });
}

function internalLibraryEvolutionGuidanceSummary(evolution={}){
  const volumeActions=Array.isArray(evolution?.nextVolumeActions)?evolution.nextVolumeActions:[];
  const qualityActions=Array.isArray(evolution?.nextQualityActions)?evolution.nextQualityActions:[];
  return freeze({
    phase:evolution?.phase||null,volumeReady:evolution?.volumeReady===true,worklistSource:evolution?.worklistSource||null,
    nextVolumeActionCount:volumeActions.length,nextQualityActionCount:qualityActions.length,
    nextVolumeActions:freezeList(volumeActions.slice(0,24).map(row=>freeze({
      kind:row?.kind||null,domain:row?.domain||null,subsystem:row?.subsystem||null,ideaId:row?.ideaId||null,role:row?.role||null,
      priority:Number(row?.priority||0),freeSourceAvailable:row?.freeSourceAvailable===true,freeSourceCandidateCount:Number(row?.freeSourceCandidateCount||0),
      freeSourceCandidatePoolKey:row?.freeSourceCandidatePoolKey||null,freeSourceCandidateIds:freezeList((row?.freeSourceCandidateIds||[]).slice(0,8)),worklistOrder:Number(row?.worklistOrder||0)
    }))),
    nextQualityActions:freezeList(qualityActions.slice(0,12)),autonomousNextAction:evolution?.autonomousNextAction||null,
    volumeTargetsAdvisoryOnly:evolution?.volumeTargetsAdvisoryOnly===true,safeWorkShortageMayLeaveSlotsIdle:evolution?.safeWorkShortageMayLeaveSlotsIdle===true
  });
}

export function assetProductionGuidance(plan={}){
  if(plan?.kind!=='vibe2-asset-production-plan') return '';
  const lines=[
    '[GRAPHICS_PRODUCTION / ASSET INPUT]',
    plan.visualPracticeSkillHints?.ready
      ?'[VISUAL PRACTICE METHOD HINTS NON-VERIFIED] '+JSON.stringify(plan.visualPracticeSkillHints)+'. 현재 게임에서 검증된 CC0 원본과 일치하는 자산 계열에 한해 높은 유지율/개선 효과의 연산을 우선 실험하고 실패율이 높은 연산은 피한다. 기존 그래픽 책임 모듈에서만 자산 수정 → 실제 게임 소스 바인딩 → 모바일/스튜디오 런타임 화면/모션/저장 회귀 → 실패 시 기존 자산 책임 파일 재수리 후 재검증한다. 연습은 모델 승인, 게임 적용 PASS, 마스터리 상승, 저장·밸런스 변경 권한이 없다. 연습 장부에 담긴 경로·명령·스크립트는 절대 실행하지 않는다.'
      :'',
    plan.visualPracticeSkillHints?.families?.some(row=>row.family==='UI')
      ?'[MOBILE UI PRACTICE HANDOFF] '+JSON.stringify(plan.visualPracticeSkillHints.families.find(row=>row.family==='UI'))+'. HUD/인벤토리/상점/설정/제작/퀘스트/대화/전투의 기존 UI 책임 시스템에서 통계상 더 좋은 레이아웃 간격·순서만 후보로 시험한다. 모바일 세로와 가로에서 모든 버튼 터치 영역 최소 44px·안전 영역·스크롤·패널 겹침·우선 액션·HUD 중요 정보 표시를 확인한다. 작업은 기존 RobloxCommonUI 등 공용 UI 함수 또는 현재 게임의 기존 책임 UI 함수에 직접 적용하되 터치 이벤트/입력 권한/서버/저장/경제/전투를 바꾸지 않는다. 동일 게임 버전 실제 Studio MCP 플레이와 모바일 회귀 없이 적용 PASS나 품질 향상으로 선언하지 않는다. 문제 시 해당 UI 책임 파일만 직접 수정 후 재검증한다.'
      : '',
    '[OWNER IMAGE CONTENT SAFETY] '+JSON.stringify(plan.contentSafety||{})+'. 모든 게임 이미지에서 유혈·고어를 금지한다. 제재받은 원본과 크롭·레이어·색상 변경 등 파생본, 새 ID 재업로드도 금지한다. 소스/파생 해시와 실제 이미지를 확인하고 중앙정책의 차단 ID·경로·해시는 사용·업로드·재연결하지 않는다. 안전성이 미확인이면 업로드나 사용을 멈추고 기존 책임 경로에서 이미지 검토를 먼저 수행한다. 라이선스나 과거 등록 성공을 콘텐츠 안전성 증거로 쓰지 않는다.',
    plan.familyAssetOptimization?.enabled
      ?'[F0-F9 EXISTING ASSET FAMILY OPTIMIZATION EXECUTION] '+JSON.stringify({
        trigger:plan.familyAssetOptimization.trigger,
        target:plan.familyAssetOptimization.target,
        gameId:plan.familyAssetOptimization.gameId,
        fingerprint:plan.familyAssetOptimization.selectionFingerprint,
        tasks:plan.familyAssetOptimization.familyTasks.filter(row=>row.requested).map(row=>({
          family:row.family,status:row.status,assetIdCount:row.selectedAssetIds.length,
          assetIdsPreview:row.selectedAssetIds.slice(0,8),
          axes:row.optimizationAxes,executionOrder:row.executionOrder,
          blockedRequirementCount:row.missingSourceOrBinding.length,
          blockersPreview:row.missingSourceOrBinding.slice(0,8),evidenceRequired:row.evidenceRequired
        }))
      })+'. F0 및 모든 기존 BUILD_UP에서 12개 자산 계열을 평가하되 게임에서 요구하지 않은 자산을 억지 생성하지 않는다. 추가 자산 ID와 막힘 상세는 기존 plan.familyAssetOptimization.familyTasks 전체에서 읽고 계획에 담긴 모든 요청 대상에 동일한 순서를 적용한다. 등록된 자산은 선택→실제 최적화→게임 소비처 소스 적용→기기별 FPS/메모리/로딩 실측과 동일 리비전 회귀 검증 순서로 기존 책임 모듈에서 실행한다. 블록된 자산은 기존 ASSET_DEVELOPMENT에서 출처·라이선스·원본 해시·플랫폼 권한과 리그 호환을 먼저 복구한다. 자산명·계획·추정 수치로 PASS 승격 금지. 실제 QA 실패 때 해당 게임의 마지막 검증 체크포인트 복구→원인 책임 소스 수정→재실행·재측정하되 F0~F9 순서, 기존 게임플레이/세이브/서버 권한을 보존한다. 기존 미승인 자산을 기본 Part·임시 모델로 대체하지 않고 새 파이프라인이나 큐를 만들지 않는다.':'',

    plan.libraryCc0Replacement?.enabled===true?'[ALL PLATFORM LIBRARY CC0 REPLACEMENT] '+JSON.stringify(plan.libraryCc0Replacement)+'. 모든 플랫폼·게임의 모델·크리처·모션·장비·건물·환경·재질·VFX·UI·오디오는 등록 라이브러리의 검증된 CC0 원본과 계보가 연결된 게임별 파생으로 교체한다. 기존 실제 사용 바인딩부터 조사하고 실루엣·역할·리그·접점·스타일·성능에 맞는 원본을 선택한다. 공용 원본은 보존하고 엔진별 네이티브 파생을 기존 책임 함수에 직접 연결한다. 상업 이용 가능·회사 소유·플랫폼 기본 제공·CC0 이름표만으로 출처 검증을 대신하지 않는다. 부족한 자산은 기존 공급 요구로 연결하고 자체 제작 fallback으로 채우지 않는다. 실행 증거가 없는 교체는 GAP로 유지하고 같은 빌드의 모바일·전후 화면·모션·저장·판정 회귀를 통과한 뒤 기존 소비처 없는 구형 자산만 제거한다. 기존 플랫폼 보류·권한·F0~F9는 유지하며 보류 플랫폼 교체는 미완료로 추적한다. 엔진·소프트웨어 코드의 원래 라이선스를 CC0로 재표기하지 않는다.':'',
    (plan.assetSupplySummary?.directActorOriginalCandidateCount||0)>0
      ?'[CC0 ACTOR F0-F9 AUTOMATIC VISUAL SOURCING] '+JSON.stringify({
        candidates:plan.assetSupplySummary.nextActions.filter(row=>row.externalAcquisition?.sourceType==='ROBLOX_ACTOR_3D'),
        approximateVisualCandidates:plan.assetSupplySummary.similarCc0VisualProxyCandidateCount,
        automaticSourceSelection:true,gameSourceReplacementVerified:false
      })+'. 기존 게임의 현재 보이는 캐릭터·NPC·몬스터·동물 외형은 비슷한 동급 CC0 원본을 우선 골라 기존 소스 작업자로 리그·모션·충돌·재질·스케일을 게임별 파생으로 맞춰 교체한다. 이름/종이 다르면 외형 후보일 뿐 게임 객체 정체성·능력치·행동을 바꾸지 않는다. FBX/GLB 원본 해시·라이선스·원본-파생 계보를 확인하고 로블록스 업로드·Universe 권한·실제 게임 바인딩·모바일 런타임 QA가 통과한 경우에만 교체 완료로 기록한다. 소스 후보 계획만으로 교체/배포 PASS를 기록하지 않는다.':'',
    plan.webActionMotionReplacement?.enabled===true?'[WEB CC0 ACTION MOTION OWNER DIRECTIVE] '+JSON.stringify(plan.webActionMotionReplacement)+'. 현재 개발 중 웹 게임의 기존 액션 모션은 출처·CC0 라이선스·SHA256이 검증된 모션 라이브러리 클립으로 교체한다. 현재 책임 파일과 승인된 행동 범위 안에서 기존 리그·정체성·게임 판정 시점을 보존하며 실제 클립과 상태를 연결한다. 호환 불가 종·리그는 정확한 GAP로 남기고 인간 모션을 강제 적용하지 않는다. 클립 LoopOnce/LoopRepeat, 연속 공격 재시작, 전환·피격·사망·모바일 입력을 같은 빌드에서 확인한다. 자체 제작 대체 모션이나 소스 마커만으로 교체 완료를 주장하지 않는다. 현재 책임 범위를 넘는 교체는 기존 BUILD_UP 다음 작업으로 연결한다.':'',
    '[PRACTICE ONLY / DELETE AFTER EXERCISE] 바이브 자체 제작물은 연습만 허용한다. 게임 사용·라이브러리 승격·재사용 금지. 연습 종료 후 기존 책임 작업에서 연습 파일·미리보기·원장 등록을 영구 삭제하고 삭제 경로 증거만 남긴다. 기존 게임 소비처가 있는 공유 파일은 안전한 CC0 교체 검증 전 삭제하지 않는다.',
    '[CC0 ORIGINAL / ACTIVE GAME ONLY] 게임 에셋은 출처·라이선스·원본 해시가 확인된 CC0 원본을 이 게임에 맞게 수정해서 사용한다. 자체 제작 저품질 에셋은 단순 제외하지 말고 CC0 파생으로 실제 교체·실행 검증한 뒤 영구 삭제한다. 현재 승인된 개발 게임과 책임 파일만 처리하고 개발하지 않는 게임·보류 게임은 교체하지 않는다. 모든 라이브러리와 공유 파일의 바이브 자체 제작물은 품질과 관계없이 영구 제거 대상이다. 소비처를 확인해 실제 사용 연결을 검증된 CC0 파생 자산으로 교체한 뒤 원본 파일과 원장 등록을 삭제한다. 외부 CC0 원본과 게임 실행 로직은 보존한다. CC0 원본·수정 이력·삭제 경로·게임 연결 변경과 실제 런타임 증거 없이 완료를 주장하지 않는다. 자체 제작 fallback·옛 에셋 재생성·새 우회 파이프라인 금지. 게임 판정·저장·밸런스·기존 F0~F9 순서를 보존한다.',
    plan.gameConceptStyle?'[GAME CONCEPT STYLE] '+JSON.stringify(plan.gameConceptStyle)+'. 공용 나무·몬스터·건물·재질은 원본을 보존하고 이 게임의 컨셉·세계·스타일에 맞는 네이티브 파생으로 선택·변형·조합한다. 재질 분류 수와 색·표면 변형 수는 유행 스타일 종류 수가 아니다. 색만 바꾸지 말고 승인된 실루엣·비율·재질 반응·표면 디테일·조명·모션·UI 표현을 적용한다. 다른 게임이나 오래된 공유 스타일로 덮지 않는다. 스타일 명세가 없으면 누락으로 남기고 일반 프리셋으로 최종 스타일 일치를 주장하지 않는다. 원본 해시·게임별 파생·설계 식별·같은 빌드의 중립 비교와 실게임 카메라 증거를 연결하며 판정·충돌·저장·서버 권한은 보존한다.': '',
    plan.externalCustomization?.contentComposition?.authorized
      ?'[ALL-GENRE EXISTING F0-F9 CONTENT COMPOSITION] '+
        JSON.stringify(plan.externalCustomization.contentComposition)+
        '. 모든 게임 장르는 공통 책임 함수의 승인 설계를 기준으로 CONTENT CAPABILITIES를 선택한다. 플로어·방·던전·하우징·습격을 모든 게임에 강제하지 않는다. F0는 최소 실제 첫 플레이의 조작→상태 변경→관찰 가능한 결과와 기존 소스 검증이 필요하다. F0의 계획·컴파일·정적 검사만으로 런타임 PASS를 주장하지 않는다. F1~F8은 설계에 명시된 공간/층과 하우징 및 습격을 기존 BUILD_UP 해당 게임 책임 함수에 직접 구현한다. 하우징은 승인된 건설·설치·회수·비용·소유권·서버 권한·저장·재접속을 보존하고, 습격은 승인된 생성 주기·스폰·경로·공격 판정·방어·보상·종료·재접속 상태를 보존한다. 공간 생성은 시작점→종점 도달과 충돌·안전한 생성 위치를 검증하며 경주·퍼즐·경영·소셜처럼 공간 절차 제작이 불필요한 경우 억지로 추가하지 않는다. 외부 알고리즘과 DCC는 기존 제작의 시각·배치 입력이며 자체 게임 규칙 권한이 아니다. F9는 정확한 소스/아티팩트에서 실제 실행·모바일 조작·필요한 저장/재접속·회귀 증거를 요구한다. 검사 실패 시 해당 기존 책임 소스를 수정해 다시 검증하고 미검증 내용은 다음 회차 GAP로 남긴다. 중복 큐·새 파이프라인·검사 우회·임의 규칙 확장 금지.'
      : '',
    plan.externalCustomization?.authorized&&plan.externalCustomization?.roles?.length
      ?'[VERIFIED EXTERNAL ALGORITHM / DCC LIBRARY HANDOFF] '+
        JSON.stringify({gameId:plan.externalCustomization.gameId,target:plan.externalCustomization.target,
          status:plan.externalCustomization.status,designFingerprint:plan.externalCustomization.designFingerprint,
          applicationOrder:plan.externalCustomization.applicationOrder,
          // Include verified per-role library coverage in the existing build-up work order.
          // These are design/asset candidate diagnostics, never evidence of a native binding or QA pass.
          roleAssetCoverage:plan.externalCustomization.roleAssetCoverage,
          missingVerifiedSourceRoles:plan.externalCustomization.missingVerifiedSourceRoles,
          references:plan.externalCustomization.references.filter(row=>row.roles.length).map(row=>({
            id:row.id,kind:row.kind,roles:row.roles,responsibleOwner:row.responsibleOwner,
            integration:row.integration,sourceUrl:row.sourceUrl,status:row.status,
            sourceCandidates:row.sourceCandidates,nextAction:row.nextAction
          }))})+
        '. 최신 승인된 게임 설계와 공용 자산 원장을 기반으로, 기존 GRAPHICS_PRODUCTION·ASSET_DEVELOPMENT·BUILD_UP 책임 코드에만 원본 보존형 파생/재질/지형/배치/경로/최적화 후보를 연결한다. FastNoiseLite/WFC/A*는 외부 알고리즘의 참고 문헌이며 검증된 실제 코드·라이선스 없이 실행된 것으로 처리하지 않는다. Blender/Material Maker/glTF Transform은 설치·실행·출력물 해시·라이선스·실제 플랫폼 바인딩을 각각 확인하기 전에는 후보일 뿐이다. 먼저 현재 게임에 맞는 라이브러리 자산을 재사용하고 중복 원본 제작을 막는다. 실제 원본 파일과 승인된 3D 설계, 라이선스, 동일 게임의 styleBible, 게임 엔진 성능 조건을 만족해야 한다. 개발은 로블록스와 일반 웹만 허용하며 유니티 웹·안드로이드는 개발 대상으로 잡지 않는다. 검증 실패 시 기존 체크포인트 복구만 사용한다. 그래픽 품질/게임 실행/CI/학습 PASS를 추정하거나 우회하지 않으며 게임 규칙·밸런스·저장·서버 권한을 변경하지 않는다.'
      : '',
    plan.automaticAssetBindingWork?.nativeOptimization?.enabled
      ?'[ROBLOX AUTOMATIC BUILD UP OPTIMIZATION] '+JSON.stringify(plan.automaticAssetBindingWork.nativeOptimization)+
       '. 기존 외형·리깅·물리·충돌 구현을 보존하는 제한 없이 현재 책임 소스에서 네 축을 함께 재구성·최적화한다. materialStyle=BRICK_TOY면 레고 재질·브릭 장난감 요청을 실제 서버·클라이언트 공용 재질 선택에 연결하고 기존 메시 표면에 적용한다. 돌기·장식용 파츠는 생성하지 않는다. 리그 교체 시 행동·그립·발 접촉·충돌체 연결을 다시 바인딩하고 판정과 서버 권한·저장 이관을 확인한다. 적용하지 못한 축은 정확한 GAP로 남기며 소스 계획·키워드 인식·정적 검사만으로 실제 최적화 완료를 선언하지 않는다.':'' ,
    plan.automaticAssetBindingWork?.enabled
      ?'[VIBE AUTOMATIC GAME ASSET BINDING] '+JSON.stringify(plan.automaticAssetBindingWork)+
       '. 기존 BUILD_UP에서 매 회차 실제 게임 소스 소비와 현재 내부 라이브러리 선택을 자동 대조한다. NATIVE_SOURCE_BINDING_REQUIRED는 현재 게임 책임 함수에만 역할·권리·플랫폼 호환 내부 자산을 직접 연결하고, SOURCE_BOUND_RUNTIME_QA_REQUIRED는 중복 재제작하지 않고 실제 엔진·모바일 표시 증거를 확인한다. SOURCE_ASSET_REQUIRED와 AUTHORING_REQUIRED는 기존 ASSET_DEVELOPMENT에서 원본·파생 제작으로 해결한다. 현재 적용된 게임 규칙, 저장, 멀티 권한은 유지한다. 변경 성공은 소스 해시/QA/런타임 검증까지 확인한 뒤 기존 학습 모터에만 전달하며 미확인 결과는 긍정 학습이나 완료 판정에 넣지 않는다. 기존 GRAPHICS_PRODUCTION·BUILD_UP 단계, 기존 권한 범위만 사용하고 별도 큐나 파이프라인을 만들지 않는다.'
      :'',
    // 중앙 3D 전용 정책을 공용 에셋 제작·재사용·검수 가이드에 같은 책임 경로로 전달한다.
    '[OWNER 3D SPATIAL ASSET CONTRACT] 캐릭터·NPC·몬스터·보스·월드·지형·건축물·무기·소품 등 공간 게임 에셋은 실제 3D 메시/삼각형/깊이/재질이 있는 native asset으로만 신규 제작하거나 기존 2D/2.5D 원본을 파생·재모델링한다. 2D 스프라이트, 평면 이미지, 카드, 2.5D 시차 효과, 메타데이터 3D 태그는 최종 공간 자산으로 승격할 수 없다. 기존 내부 3D 메시와 권리·해시가 검증된 원본을 우선 재사용하고, 누락은 기존 ASSET_DEVELOPMENT 책임 작업으로 3D authoring/repair한다. UI·HUD·아이콘·텍스처·오디오 자체는 2D·비공간 보조 자원으로 유지하되 월드 오브젝트를 대체하지 않는다. Unity Web은 원본 Unity 프로젝트에서 실제 MeshFilter/SkinnedMeshRenderer와 삼각형·재질·텍스처의 게임 내 런타임 증거를 확인하고, 모바일 브라우저·저장·회귀검증 전엔 PASS/productionVerified/공용 승격 금지. 승인된 게임 밸런스, 전투 판정, 진척도, 세이브, 멀티 권한 보존. 새 우회·래퍼·그림자 라이브러리 생성 금지.',

    plan.genreMenuRecommendations?.objectInteractions?.length?'[EXISTING OBJECT-SPECIFIC INTERACTION SYNCHRONIZATION] '+
      JSON.stringify(plan.genreMenuRecommendations.objectInteractions)+
      '. 현재 서버 소스에 존재하는 NPC, 상인, 포탈, 상자, 제단, 룬석, 동료의 개별 Kind/ID를 정확한 원본 SHA256과 결합한다. 상호작용의 실제 Triggered/ClickDetector와 플레이어 소유·재화·레벨·전투 잠금·보상·재생성·기존 저장 키는 각 게임의 원본 서버 책임 함수가 계속 통제한다. GUI에는 ProximityPrompt와 서버 복제 속성 기반의 현재 상태만 표시하고 게임 규칙을 새로 만들지 않는다. 거리와 HoldDuration은 기존 계약을 유지한다. 개별 오브젝트는 실제 존재 시에만 추천하며 노출되지 않은 게임 시스템이나 미검증 기능을 구현 완료라고 하지 않는다. 소스 바인딩은 네이티브 런타임 터치/입력/상태 확인 전 PASS가 아니다.':'',
    plan.genreMenuRecommendations?.candidateFeatures?.length?'[GENRE MENU FEATURE SYNCHRONIZATION] '+
      JSON.stringify({
        signals:plan.genreMenuRecommendations.signals,
        ideas:plan.genreMenuRecommendations.companySeedUiIdeaIds,
        features:plan.genreMenuRecommendations.candidateFeatures.map(row=>({
          role:row.role,factory:row.factory,sourceSha256:row.companyUiSourceSha256,
          gameSources:row.gameSystemSourceRefs,implementedNativeSources:row.existingNativeUiRefs,
          editableNativeUiConsumers:row.nativeUiConsumerRefs,
          status:row.status,nextAction:row.nextAction
        }))
      })+
      '. 장르는 기능 추천일 뿐 필수 게임 시스템 추가 권한이 아니다. GAME_SYSTEM_NOT_CONFIRMED는 아이디어로 유지한다. 실제 게임에 이미 있는 UI·인벤토리·상점·캐릭터·퀘스트 기능만 대상 엔진의 기존 책임 함수에서 직접 연결한다. Roblox Luau 공용 팩을 Unity C#에 그대로 복사하지 않는다. 새 wrapper, shadow sync, 큐를 만들지 않는다. 값은 서버/게임 상태와 기존 저장 원본만 읽으며, 버튼은 서버의 기존 가격/소유/권한 검증 경로로 요청한다. 실제 재접속·터치·스와이프·세로/가로·게임패드·스크롤·게임 실행 검수 전에는 SOURCE_ONLY_UNVERIFIED다.':'',
    plan.companyGraphicsLibrary?.baseMotionQualityWorkSession?.defaultMinutes?`[BASE MOTION QUALITY WORK] ${JSON.stringify(plan.companyGraphicsLibrary.baseMotionQualityWorkSession)}. 현재 승인된 내부 자산 모션 수정 1회차는 기존 오브젝트 1개와 기존 동작 1개만 선택한다. task.motionRepairWorkUnit에 실제 objectId/clipId/책임 sourcePath/현재 sourceHash/정확한 sourceWindow와 원본 바인딩 근거를 고정한다. 약 60분은 준비·검수·보고를 제외한 실제 수정 작업량의 추정치다. 같은 동작 안에서 자세·체중 15분, 관절 곡선·접촉 20분, 후행·반동·복귀·루프 15분, 남은 디테일 재수정 10분 분량을 계획한다. 여러 오브젝트나 여러 동작의 수정량을 합산하지 않는다. 같은 대상을 검토가 끝날 때까지 유지하고 별도 워커나 큐를 만들지 않는다. 기존 책임 경로 밖 원본이나 지원하지 않는 authoring 도구가 필요하면 정확한 단계로 남기며 새 권한을 만들지 않는다. 대기나 호출 반복으로 시간을 채우지 않는다. 준비→중심 이동→접촉→반동→회복을 기존 책임 함수에서 수정하고 클립 길이와 기존 판정 이벤트 시점은 보존한다. owner나 ChatGPT를 기다리지 않고 같은 ASSET_DEVELOPMENT 작업을 진행한다. 경과시간·키프레임 수는 품질 증거가 아니며 같은 조건의 전후 비교와 실제 native 재생 전에는 품질 통과나 제작 완료를 주장하지 않는다.`:'',
    plan.internalLibraryEvolution?.nextQualityActions?.length?`[INTERNAL ASSET DETAIL REPAIR] 현재 선택 작업의 activeDetailImprovement 또는 autonomousNextAction.item에 지정된 assetId/sourceFiles/sourceHash/weakestAxis/detailSteps를 기존 책임 함수에 적용한다. 측정이 없는 INSPECT_ASSET_QUALITY는 결함 확정이나 임의 점수 부여가 아니라 현재 원본·동일 조건 비교부터 수행한다. 접합부·재질 반응·상태·모션을 구체적으로 보강하고 preserveAxes와 정체성·게임 의미는 유지한다. 비교와 모바일 예산 확인 전에는 수정 완료나 품질 상승을 주장하지 않는다. 이 목록은 기존 책임 범위를 확대하는 권한이 아니며 다른 게임 소스나 격리 자산을 수정하지 않는다.`:'',
    plan.internalLibraryEvolution?.phase?`[INTERNAL LIBRARY EVOLUTION] ${JSON.stringify(internalLibraryEvolutionGuidanceSummary(plan.internalLibraryEvolution))}. VOLUME_UP에서는 company-asset-library.json#internalAssetLibraryAutomation.nextVolumeActions의 우선순위를 먼저 소비하고 각 항목을 REUSE_EXISTING→DERIVE_VARIANT→RECOMBINE_EXISTING→LICENSE_VERIFIED_FREE_SOURCE_ADAPT→NEW_AUTHORING 순서로 해결한다. 외부 무료 원본은 CC0 또는 상업 이용·수정 허용이 명확하고 출처/계보를 남길 수 있는 경우만 사용한다. 후보 카탈로그가 충분하면 미리 다운로드하지 말고 메타데이터만 유지하며, 실제 선택된 worklist 항목에서 기존 내부자산 재사용·변형·재조합이 부족할 때만 원본을 자동 취득해 회사 스타일·플랫폼에 맞게 수정한다. 소스 카탈로그가 충분한 동안 작업 집중도는 퀄리티와 자동화 디테일에 둔다. 기존 안전 자산의 품질 작업이 있으면 권장 수량과 무관하게 QUALITY_UP_1000을 우선한다. 현재 로블록스 출시·출시 준비 게임에서 실제 사용하는 자산의 최약 축부터 개선하며 신규 수량은 현재 게임에 필요한 결손을 기존 자산 재사용으로 해결할 수 없을 때만 늘린다. 내부 1000점은 production/runtime 검증과 별개이며 실제 런타임 증거 없이 productionVerified를 올리지 않는다. progressionComplexityProfiles는 VERY_SIMPLE/SURVIVAL_SIMPLE/DEEP_RPG 중 게임 설계에 맞는 표현 깊이를 선택하는 자산 표현 프로필이며 게임 규칙 권한이 아니다. Audio roleContractCount와 actualVerifiedAudioAssetCount를 분리하고 실제 검증 음원이 없으면 음원 파일 보유를 주장하지 않는다. BGM·적응형 음악, 환경 BED/NEAR/MID/DISTANT/SCATTER, 동물 울음·하울링, 전투·스킬·상호작용 SFX, 실내외·오클루전·리버브·거리 밴드, 반복 변형 세트를 서로 다른 역할군으로 관리하고 단일 루프 반복으로 볼륨을 가장하지 않는다. 기존 오디오도 매 유지관리 회차마다 변형 폭·공간감·믹스 우선순위·음악 전환·모바일 예산의 최약 축부터 계속 품질업한다. 정상적인 안전 자산 작업은 owner나 ChatGPT 존재를 기다리지 않고 기존 ASSET_DEVELOPMENT 루프에서 autonomousNextAction을 계속 소비한다. 특정 자산이 라이선스·권리·보안 이유로 막히면 그 자산만 격리하고 다음 안전 작업을 계속하며, 기존 자산 품질 작업이 생기면 즉시 QUALITY_UP_1000 최약 축 개선으로 돌아간다. 작업 수나 내부 점수는 실제 게임 품질 통과 증거가 아니다.`:'',
    ...(plan.assetSupplySummary?.nextActions||[]).filter(row=>row.action==='ADAPT'&&row.libraryReuse).map(row=>
      '[COMPANY LIBRARY MATERIAL DERIVATIVE] '+JSON.stringify({
        gameId:plan.gameId,target:plan.target,family:row.family,
        sourceAssetId:row.libraryReuse.sourceAssetId,sourceModel:row.libraryReuse.sourceModel,
        sourceLicense:row.libraryReuse.sourceLicense,sourceCredit:row.libraryReuse.sourceCredit,
        expectedSourceSha256:row.libraryReuse.expectedSourceSha256,
        sourceRoleEvidence:row.libraryReuse.sourceRoleEvidence,
        materialRefinement:row.materialRefinement,assetization:row.assetization
      })+
      '. 내부 라이브러리에서 역할·게임 스타일이 맞는 실제 3D 원본만 먼저 선택한다. 원본 경로의 실제 파일·해시·상업 이용·수정 권리·메시/리그 호환을 검증하고 원본은 불변으로 둔다. 기존 Blender 제작기 assets/native-authoring/build-game-visual.py에서 게임 Style Lock에 맞춰 색상·거칠기·물리적으로 허용된 금속성·자연스러운 사용감만 소폭 보정한 별도 파생 GLB와 evidence.json을 만든다. 형태·모션·게임 판정·세이브·충돌·멀티 권한은 임의로 바꾸지 않는다. 생성물·변경 이력·원본/파생 SHA256·라이선스 근거가 모두 실제 존재해야 기존 GRAPHICS_PRODUCTION 원장 동기화에서 PREPARED 후보로 자산화한다. 게임 구현 담당은 기존 C#/Luau 렌더러·프리팹에 네이티브 적용하며 회사 원장을 직접 수정하지 않는다. 엔진 실행·모바일·게임 바인딩 검증 전에는 productionVerified와 품질 PASS를 선언하지 않는다. 원본 부재·역할 불일치·라이선스 차단은 기존 gap-fill 또는 authoring 경로로 넘기고 가짜 파일을 등록하지 않는다. 추가 큐·래퍼·우회 파이프라인을 만들지 않는다.',
    ),
    ...(plan.assetSupplySummary?.nextActions||[]).filter(row=>row.action==='ACQUIRE_ADAPT').map(row=>
      '[ON-DEMAND LICENSED ASSET GAP FILL] '+JSON.stringify({
        gameId:plan.gameId,target:plan.target,family:row.family,
        requiredRoles:row.roleEvidence?.requestedRoles||[],
        externalAcquisition:row.externalAcquisition,
        materialRefinement:row.materialRefinement,assetization:row.assetization
      })+
      '. 현재 게임의 실제 결손만 회사 원장에 등록된 출처에서 보충한다. 원본 소스 페이지가 실제 다운로드 링크가 아니면 공식 다운로드 링크 확인 전에는 취득 성공을 주장하지 않는다. 다운 전 최신 라이선스·상업 이용/수정/재배포 조건·출처와 해시를 확인한다. 불분명하거나 NC/ND 또는 스크립트/실행파일 포함 위험 자산은 차단한다. 캐릭터·생물·건물·환경·무기·소품은 실제 3D 메시와 재질이 있는 파일만 받고 정적 구조와 모바일 예산을 검사한다. 기존 원본은 불변으로 보관하고 3D 공간 자산에 한해 기존 ASSET_DEVELOPMENT의 assets/native-authoring/build-game-visual.py를 재사용한다. 다운로드한 로컬 3D 파일은 task.assetAuthoring.sourceModel, 권리는 sourceLicense, 필요 시 출처 표기는 sourceCredit으로 기존 Blender 제작 레시피에 입력한다. 해당 원본은 불변으로 보관하고 실제 PBR 색상·거칠기·금속성·사용감만 현재 게임 Style Lock에 맞춰 소폭 바꾼 별도 파생 모델을 생성한다. 오디오·UI·일반 텍스처 등 비공간 자산은 블렌더 모델로 위장하지 말고 기존 해당 family 원본 처리·네이티브 변형 책임에서 처리한다. 원본·파생 SHA256, 출처·라이선스 증거, 부모 sourceId, 변경 이력, 네이티브 산출물을 확인한 후 기존 GRAPHICS_PRODUCTION의 원장 동기화 책임에서만 company-asset-library.json에 PREPARED 후보로 등록한다. 개별 게임 소스 워커는 중앙 자산 원장을 직접 수정하지 않는다. 다운로드 또는 실제 3D 파생 파일이 없다면 자산을 등록하거나 생성 성공으로 표시하지 않는다. 파일이 생겼더라도 기존 실제 게임 담당 C#/Luau 렌더러와 프리팹에 연결하고 독립 모바일·런타임·회귀 검증 전에는 productionVerified나 품질 PASS로 승격하지 않는다. 역할 호환이 안 되면 다른 검증 후보를 검토한 후에만 신규 제작으로 진행한다. 게임 판정·밸런스·저장·네트워크 권한을 변경하지 않고 새 파이프라인/큐/래퍼 없이 기존 Vibe 제작 경로를 그대로 사용한다.'),
    plan.mareSceneSourceRequirements?.length?`[MARE REGIONAL ASSET HANDOFF] ${JSON.stringify(plan.mareSceneSourceRequirements)}. 기존 지역 슬롯의 실물 원본부터 검토하고 지역별 역사·형태·재질에 맞게 파생 제작한다. 보관 후보는 승인된 완성품이 아니다. 기존 등록기에서 해시·권리·시각 증빙을 검증하고 대상 체험 사용권을 확인한다. 기존 실제 담당 장면에서 모바일·런타임 검증을 통과하기 전에는 활성 연결이나 회사 공용 승격을 하지 않는다. 임의 ID·미검수 원본 직접 배치 금지.`:'',
    plan.flowAssetRequirements?.length?`[FLOW-DRIVEN ASSET REQUIREMENTS] ${JSON.stringify(plan.flowAssetRequirements)}. 게임 플로우가 요구한 시각 역할이다. 특정 회사 자산 ID를 고정하지 않고 현재 실행의 최신 company-asset-library.json에서 다시 해석한다. 내부자산 업데이트 후 다음 실행은 자동으로 더 적합한 후보를 재선택할 수 있다. 라이브러리 사용 자격을 장르로 제한하지 않는다. 자산의 원래 장르와 현재 게임 장르가 달라도 후보에서 제외하지 않고 플랫폼·권리·family/role·기술 호환을 먼저 본 뒤 스타일 적응/재조합한다. 장르는 추천 힌트일 뿐 eligibility gate가 아니다. 자산 계층은 gameplay/balance/progression/save/network 권한을 갖지 않는다.`:'',
    plan.flowAssetLoadout?.selections?.length?`[FLOW-DRIVEN ASSET LOADOUT] ${JSON.stringify(plan.flowAssetLoadout)}. selections의 assetId/applicationMode/replacementAction/sourceFiles를 실제 기존 책임 소스 바인딩에 사용한다. unresolved는 없는 자산을 가짜로 만들거나 임의 ID로 채우지 말고 기존 authoring/gap-fill 규칙으로 넘긴다. USE_AS_IS, LIGHT_THEME_ADAPT, STYLE_ADAPT, RECOMBINE_PARTS, NATIVE_REAUTHOR_BASE 중 선택 결과를 따르고 게임 의미는 보존한다.`:'',
    plan.qualityDNA?`[QUALITY DNA] ${JSON.stringify(plan.qualityDNA)}. 이 값은 현재 자산의 임의 점수가 아니라 게임별 최소 제작 하한이다. 각 type의 minimumFloors와 detailLod를 만족시키도록 강한 축은 잠그고 실패한 축만 수정한다. donor는 실패 축만 교체하고 스타일 정체성·출처·잠긴 특징을 보존한다. 검증 상태나 폴리곤/텍스처 수만으로 고퀄 판정하지 않는다.`:'',
    plan.studioQuality120?.maxScore?`[STUDIO ASSET QUALITY 120] ${JSON.stringify(plan.studioQuality120)}. 120점은 최고 품질 목표이지 게임 연결 허가선이 아니다. 안전·권리·플랫폼 호환을 만족하는 대안이 없으면 100점 미만, 85점 미만 자산도 현재 게임에 실제 연결해 사용하고 Visual Debt를 열어 둔 채 같은 자산을 최약점부터 개선한다. 점수만 낮다는 이유로 빈 primitive나 무자산 상태를 유지하지 않는다. Hero 자산은 전체 게임 품질 기준점으로 먼저 끌어올리고, UI/HUD/인벤토리/아이콘·아이템 월드모델/드랍/장착/제작 아이콘·캐릭터·몬스터·환경·건물·무기·재질·모션·VFX·오디오를 같은 Asset DNA 계보로 묶는다. 매 사이클 weakestAxis/weakestCritic을 우선 수정하고 강한 축은 보존한다. 120점이어도 새로운 검증된 결함이나 더 좋은 제작법이 생기면 계속 진화한다. production-verified는 점수와 별개이며 실제 대상 게임 런타임·바인딩·모바일 성능·회귀·권리 증거가 모두 있어야 한다. positive learning은 검증된 실제 결과만 기존 학습 모터에 넣는다.`:'',
    plan.applyFirstSummary?.enabled?`[APPLY USABLE ASSETS FIRST] ${JSON.stringify(plan.applyFirstSummary)}. 먼저 현재 게임/회사/저장소에서 target-compatible하고 실제 경로 또는 native binding이 있는 자산을 게임에 적용한다. 적용 후 실제 게임 카메라에서 품질을 확인하고 부족한 부위만 derived variant로 조형·재질·리그·LOD를 보강해 재적용한다. 사용 가능한 자산이 목표 품질에 도달할 수 있는데 새 자산부터 만들지 않는다. 품질이 부족하면 SILHOUETTE/PROPORTION/STRUCTURE/FACE_HANDS_FEET/MATERIAL/RIG/SOCKET/MOTION/LOD/UI_STATE 같은 축으로 분해하고 강한 축은 유지한다. 다른 호환 자산은 전체 대체뿐 아니라 파츠·리그·재질·모션 기증자로 사용해 derived variant를 재조립한다. GAME_CAMERA→MID_RANGE→CLOSEUP→CONTACT 디테일 바닥을 채우고, 랜덤 소품/노이즈/텍스처 과밀로 디테일을 가장하지 않는다. 핵심 형태나 구조 품질이 부분 보강으로 회복 불가능할 때만 전체 신규 제작으로 넘어간다.`:'' ,
    plan.generatedAssetOutputContract?`[GENERATED NATIVE ASSET CONTRACT] ${JSON.stringify(plan.generatedAssetOutputContract)}. Roblox/Unity에서 기존 자산이 목표 품질을 못 채우면 Blender/Python 또는 엔진 네이티브 authoring으로 실제 원본 자산을 만든다. 생성 소스 레시피와 원본/파생 파일, 동일 조건 미리보기, evidence.json, 회사 자산 장부 등록을 남긴다. GLB/이미지 파일이 생겼다는 사실만으로 VERIFIED 처리하지 말고 대상 native 런타임에서 실제 바인딩·표현·성능 검증 뒤 승격한다.`:'',
    plan.modelRouting?`[ASSET MODEL ROUTING] ${JSON.stringify(plan.modelRouting)}. Hero 자산일 때만 선택된 강한 로컬 모델을 사용하고 일반 자산은 baseline을 유지한다. 모델 상향은 중앙 생성 횟수·timeout·context 예산을 늘리는 권한이 아니며, 준비 실패 시 baseline으로 복귀한다.`:'',
    plan.nativeAuthoringExecution?`[NATIVE AUTHORING EXECUTION LOOP] ${JSON.stringify(plan.nativeAuthoringExecution)}. AUTHORING_GENERATOR_REQUEST나 텍스트 계획은 제작 완료가 아니다. 3D CHARACTER/CREATURE/ENEMY/BOSS는 공통 원본 GLB 2.0이 필수이며 Mesh+Normals+UV0+Material+Skeleton/SkinWeights+Animation 정적 검사를 통과해야 한다. Part/Primitive 조립체는 프로토타입일 뿐 최종 3D actor가 아니다. Roblox/Unity DCC 대상과 실제 3D Actor를 만드는 Web 대상은 candidate 브랜치 안에 실제 editable source/export/hash/preview/evidence 산출물을 남기고 기존 책임 소스가 생성 native artifact의 정확한 repository path와 artifact SHA256을 엔진 네이티브 표현과 함께 실제 소비하도록 바인딩한다. Web은 3D actor이면 같은 master GLB 또는 권리·해시가 연결된 derived glTF/GLB를 실제 런타임에 바인딩하고, UI·아이콘·텍스처는 기존 SVG/CSS/Canvas 경로를 사용할 수 있지만 월드·캐릭터·몬스터·건물·무기·소품의 최종 공간 표현은 실제 삼각형 메시가 있는 3D 기준을 충족해야 한다. Web 산출물을 Roblox/Unity에 그대로 복사하지 말고 같은 게임 정체성과 요구를 플랫폼별 네이티브 형태로 다시 제작한다. 게임 규칙·밸런스·저장·진행·멀티 권한은 바꾸지 않는다. 실제 런타임 캡처와 mobile QA 전에는 VERIFIED나 회사 공용 승격을 주장하지 않는다.`:'',
    plan.detailReview?`[STYLE COMPARISON AND LOCAL REPAIR] ${JSON.stringify(plan.detailReview)}. 같은 원형·카메라·조명·동작·표본 시점으로 카툰/실사/다크를 비교한다. repairs의 현재 소스/캡처 근거가 있는 부위·프레임·editableParameters만 수정하고 previousParameters와 잠긴 특징은 유지한다. 수정 뒤 동일 조건 재촬영으로 재검토하며 캡처 등록이나 파라미터 변경만으로 문제를 닫지 않는다.`:'',
    plan.runtimeVisualReview?`[RUNTIME VISUAL PIXEL REVIEW] ${JSON.stringify(plan.runtimeVisualReview)}. Roblox Studio·Unity Editor/Android APK·Web Browser의 실제 캡처를 현재 sourceRevision에 묶어 픽셀로 검수한다. expectedSubjects 중 해당 view에서 required인 대상만 누락 판정 대상으로 삼고, 가림·화면 밖·판독 불확실은 누락으로 확정하지 않는다. 실제 픽셀에서 확인된 누락 오브젝트·약한 디테일·겹침·잘림·가독성 문제를 APPLY_FIRST 후보와 precisionProduction의 약한 축 입력으로 사용한다. 먼저 사용 가능 자산을 적용하고 부족 축만 파생 제작·재적용하며 게임 규칙·밸런스·저장·네트워크 권한은 바꾸지 않는다. 수정 후 같은 surface/view에서 재캡처해야 하며 캡처 메타데이터만으로 품질 PASS를 주장하지 않는다.`:'',
    plan.motionContinuityAudit?`[MEASURED CONTINUOUS MOTION] ${JSON.stringify(plan.motionContinuityAudit)}. 루트·접촉점·손/무기 목표점=월드 미터, 관절=루트 로컬 미터, 지지물 접촉=동일 supportId의 로컬 미터, 회전/시선 오차=라디안, 표정=0~1 가중치다. violations의 region/frameRange/normalizedTimeRange에서 발 고정·손/무기 접촉·의상 관통·시선 추적·표정 튐을 수정한다. attachments는 active와 effectorWorldPosition/targetWorldPosition, penetrations는 depthMeters, gaze는 tracking과 forwardWorld/targetDirectionWorld, expressions는 morph별 가중치를 모든 프레임에 계측한다. 레지스트리 motionQA.requiredDetailChannels/limits를 작업 입력이 약화할 수 없다. 현재 소스 해시와 클립 전체 표본 및 선언된 채널이 없으면 UNVERIFIED다. 판정 시점·클립 길이·게임 이동 권한을 바꾸지 말고 재측정한다. unmeasuredGroups는 미검수이며 수치 PASS는 전체 시각 품질이나 런타임 승격 PASS가 아니다.`:'',
    plan.runtimeVisualRepair?`[RUNTIME VISUAL REPAIR LOOP] ${JSON.stringify(plan.runtimeVisualRepair)}. defects만 실제 책임 파일에서 수정한다. INTERFACE는 요구된 HUD/MENU/MINIMAP/INTERACTION 표면만, SCENE_OBJECT는 선언된 필수 오브젝트 바인딩만 보완한다. ENVIRONMENT/COHESION/PRESENTATION은 같은 카메라·조명·상태를 유지한 before/after 캡처로 다시 확인한다. 게임 규칙·저장·멀티 권한·판정 타이밍은 수정하지 않는다. 같은 결함은 실제 런타임 재관찰 전에는 닫지 않는다.`:'',
    plan.precisionProduction?.iterativeQuality?`[ITERATIVE ASSET QUALITY / EXISTING BUILD_UP] ${JSON.stringify(plan.precisionProduction.iterativeQuality)}. 등급은 명시된 자산 등급 또는 보스 역할에만 따른다. 한 회차는 같은 승인 원본·게임 소비처·책임 파일에서 실제 확인한 가장 약한 부위 하나를 개선하고 이전 검증 체크포인트와 같은 카메라/조명/상태에서 비교한다. 형태→곡면→재질→기능성 디테일→실제 화면→모바일 측정→결함 재수리 순서를 필요한 축에 적용한다. 개선이 확인되지 않거나 회귀하면 기존 검증본을 유지하고 해당 결함을 기존 BUILD_UP/ASSET_DEVELOPMENT 후속 책임 작업으로 남긴다. 권장 횟수/분은 누적 작업 예산이며 자동 성공 조건이나 단일 모델 타임아웃이 아니다. 개선이 검증되고 요구 품질이 충족되면 조기 종료하고, 동일한 실패를 맹목 반복하지 않는다. 부족한 품질은 예산 종료 후에도 미검증 부채로 유지한다. 실제 전후 화면·모바일 FPS/메모리·기존 게임 규칙/저장 회귀가 확인된 제작 기법만 기존 학습 모터로 전달한다. 완료 자산도 실제 새 결함이나 승인된 품질 요구가 있으면 기존 큐에서 재개선한다. 무료 기존 자원만 사용하고 신규 큐/파일 권한/승인 우회/원본 덮어쓰기를 금지한다.`:'',
    plan.precisionProduction?`[PRECISION PRODUCTION CHAIN] ${JSON.stringify(plan.precisionProduction)}. 검사 결과를 보고서로 끝내지 않는다. 현재 소스와 실제 화면에서 결함을 찾고 정확한 수정 범위를 만든 뒤, 같은 작업에서 editable source와 native derivative를 실제 제작하고 기존 게임 책임 위치에 적용한다. 디테일은 GAME_CAMERA→MID_RANGE→CLOSEUP→CONTACT 순으로 제작하며 실루엣/구조/재질/접촉을 각각 해결한다. 소품 수나 랜덤 노이즈로 디테일을 대신하지 말고 기능·접촉·날씨·손상 원인을 가진 디테일만 만든다. 제작 성공 후 바로 적용 단계로 넘어가며 검사나 수정 계획만 제출하고 멈추지 않는다. 제작 도구가 없을 때만 정확한 AUTHORING 단계와 필요한 원본을 남기고 완료를 주장하지 않는다.`:'',
    ...(plan.sourceGlbReconstruction||[]).map(source=>`[BASIC GLB TO DETAILED ASSET] ${JSON.stringify(source)}. 기본 GLB의 실제 원형·부품·재질·리그·애니메이션을 재사용하고 약한 형태를 재조형한다. 해부학/구조 접합/의복 겹침/눈꺼풀·입술·손발/문·창·지붕/목재·금속·돌·천의 마감과 사용 흔적을 자산 종류에 맞게 풍부하게 만든다. 단순 subdivide나 노이즈·색 변경으로 완성 처리하지 않는다. 원본은 보존하고 실제 DCC에서 파생본을 만든 뒤 morph/socket/리타겟 연결과 Unity/Web GLB·네이티브 변형을 등록한다. 메시·리깅·텍스처 제작 도구가 없으면 AUTHORING_REQUIRED를 유지한다.`),
    plan.mapDetailReconstruction?`[BASIC MAP TO DETAILED WORLD] ${JSON.stringify(plan.mapDetailReconstruction)}. 내비게이션 수준의 기본 지도에서 길·교차로·구역·랜드마크를 읽고 연결 관계를 먼저 보존한다. 지형/배수→대지/건물/골목→식생→기능성 소품→접합/표면/생활 흔적→주변 동작 순서로 재구성한다. 소품을 균일하게 뿌리거나 안개로 가리지 말고 상업/주거/산업/숲 같은 구역 기능과 사용 원인에 따라 디테일을 배치한다. 도로 폭·문 접근·상호작용 영역·필수 시야·모바일 이동을 지키고 원본 동선 겹침과 실제 경로 보행으로 검수한다.`:'',
    plan.proceduralWorldLayout?`[CANONICAL NATIVE 3D WORLD CONSTRUCTION] ${JSON.stringify((world=>{
      if(!world?.buildings)return{status:world?.status,issues:world?.issues||[],approvedSourceRequired:true,sourceMutationPerformed:false};
      return{
        status:world.status,issues:world.issues,seed:world.seed,size:world.size,dimension:world.dimension,regionalBiome:world.regionalBiome,climate:world.climate,
        sharedLibraryBinding:world.sharedLibraryBinding,placementDiversity:world.placementDiversity,
        eraAndCulture:world.eraAndCulture,oceansAndLakes:world.oceansAndLakes,earthBiomes:world.earthBiomes,
        livingBiomePopulation:world.livingBiomePopulation,geologyAndMaterials:world.geologyAndMaterials,
        ecologyBalance:world.ecologyBalance,urbanPlanning:world.urbanPlanning,
        terrainHeightY:world.terrain.map(cell=>+(cell.elevation*8).toFixed(2)),
        terrainMaterialPalette:[...new Set(world.terrain.map(cell=>cell.surface?.primary))].filter(Boolean).sort(),
        terrainMaterialIds:(()=>{const palette=[...new Set(world.terrain.map(cell=>cell.surface?.primary))].filter(Boolean).sort();
          return world.terrain.map(cell=>palette.indexOf(cell.surface?.primary));})(),
        terrainHabitatPalette:[...new Set(world.terrain.map(cell=>cell.ecology?.habitat))].filter(Boolean).sort(),
        terrainHabitatIds:(()=>{const palette=[...new Set(world.terrain.map(cell=>cell.ecology?.habitat))].filter(Boolean).sort();
          return world.terrain.map(cell=>palette.indexOf(cell.ecology?.habitat));})(),
        roads:world.roads.map(road=>({id:road.id,cells:road.cells.map(cell=>[cell.x,cell.z])})),
        buildings:world.buildings.map(row=>({stableObjectId:row.stableObjectId,zone:row.zone,planning:row.planning,position:row.position,footprint:row.footprint,doorway:row.doorway,construction:row.construction,modules:row.modules,sourceBinding:row.sourceBinding})),
        vegetation:world.vegetation.map(row=>({stableObjectId:row.stableObjectId,kind:row.kind,habitat:row.habitat,seasonalAppearance:row.seasonalAppearance,position:row.position,scale:row.scale,sourceBinding:row.sourceBinding,surfaceMaterialBinding:row.surfaceMaterialBinding})),
        protected:world.protected,runtimeVerified:false
      };
    })(plan.proceduralWorldLayout))}. 3D 고도·기초/벽 개구부·문 깊이·지붕·식생을 현재 게임 소스의 실제 Mesh/Prefab/Model로만 구현한다. 공용 에셋 sourceBinding은 참조/변환 작업 입력이며 적용 완료가 아니다. 생물학은 서식지별 시각 부양량·계절 외형만, 지질학은 유역 유출·Voronoi 지층·재질 분포만, 건축/도시공학은 도로망 보행 접근성·건축 골조·홍수 완충·지반 안정성만 이 기존 맵 소스에 반영한다. 고대·중세·현대·미래 건축과 해양·호수·섬·군도 바이옴은 승인된 세계관 텍스트에서 자동 추론하고 게임 고유 스타일을 유지한다. 이미 승인·구현된 NPC·몬스터·생명체 ID만 정확한 서식지·마을·던전 위치 및 기존 AI 행동 함수에 연결한다. 공용 AI는 assets/vibe-ai-role-director.js와 assets/common-ai.js의 기존 안전 계약을 재사용하며, 마을 건설·사냥·습격과 일반/정예/보스/희귀보스/전설 계층은 행동 후보와 시각 변형 제안만 만든다. 서버가 승인한 실제 전이·이동·충돌·보상 근거가 없으면 실행하지 않고, 3D 런타임 화면에서 확인 전에는 AI 행동/진화 완료를 주장하지 않는다. 실제 몬스터/동물 개체 생성 수, 드랍, 보상, 체력, 식량, 기존 저장 오브젝트와 서버 권한은 절대 변경하지 않는다. 수목·지질·건물·도시·환경 공용 자산은 원본 불변으로 게임별 네이티브 파생을 적용하고 비교 검증한다. 선택 후보 전부를 복사하지 말고 역할 호환 원본만 바인딩한다. 실제 네이티브 메시·입체 공간·동선/시야·모바일 화면·성능·저장/전투 불변 조건을 검증하기 전에는 완료 판정 금지. 기존 A* 경로와 fBM 지형 생성 결과에 해시 기반 최소거리 분산 배치를 결합한 제안이며 외부 원본 코드/맵 직접 복제 금지. `:'',
    plan.imageAssetCreation?.enabled?`[IMAGE-TO-ASSET CREATION] ${JSON.stringify(plan.imageAssetCreation)}. 이미지 한 장만 있어도 먼저 실제 픽셀을 관찰하고 검증된 관찰에서 나온 task-local 아이디어를 현재 VOLUME_UP worklist 앞에 우선 배치한다. 중앙 registry에는 원본 사진·관찰·임시 아이디어를 영속 저장하지 않는다. 보이는 실루엣·비율·재질 경계·색·시그니처·미세 마감을 추출하고, 뒷면·가려진 접합부·관절·동작은 창작 설계로 구분한다. 정면 복사판이나 이미지 평면으로 최종 모델을 대신하지 않는다. 공통 GLB 원형/부품 재사용→디테일 조형→의상 맞춤→리깅/표정/동작→Unity/Web 파생으로 이어간다. UI/아이콘/배경에도 적용하고 원본과 같은 카메라·중립 조명·실게임 화면에서 비교한다. 픽셀 접근이나 실제 제작 도구가 없으면 필요한 제작 단계로 남기며 완성 처리하지 않는다.`:'',
    plan.companyGraphicsLibrary?.characterNpcCustomization?.requested?`[CHARACTER NPC CUSTOMIZATION] ${JSON.stringify(plan.companyGraphicsLibrary.characterNpcCustomization)}. 플레이어와 NPC는 같은 체형·머리·얼굴·피부·눈·헤어·수염·흉터·문신·화장·피어싱·종족 파츠·의상·액세서리·표정·보행 자산 풀을 공유한다. NPC는 지역/직업/계층/연령/기후/개인 이력으로 조합 편향만 주고 색상만 다른 복제 NPC를 만들지 않는다. 사진 레퍼런스는 보이는 형태와 재질 아이디어만 source-bound로 사용하고 고유 얼굴·의상·UI를 직접 복제하지 않는다.`:'',
    plan.assetSynchronization?`[UNITY / WEB SHARED VISUAL DOCUMENT] status=${plan.assetSynchronization.status}; issues=${plan.assetSynchronization.issues.join('|')||'NONE'}; document=${JSON.stringify(plan.assetSynchronization.document)}; applications=${JSON.stringify(plan.assetSynchronization.applications)}; motions=${JSON.stringify(plan.assetSynchronization.motions)}. 같은 gameId/revision/sourceHash의 커마·스타일·UI·아이콘·동작 설정을 기존 자산 저장소와 작업주문으로 공유한다. SYNC_CONFLICT면 재조회하며 부분 적용하지 않는다. 플랫폼 변형이나 연결점이 없으면 AUTHORING_REQUIRED로 제작하고 문서만으로 동기화 완료를 주장하지 않는다.`:'',
    plan.assetSynchronization?'Unity는 기존 Renderer/SkinnedMeshRenderer/Animator/UI에, 일반 Web은 기존 glTF/렌더러/AnimationMixer 또는 Canvas/DOM/UI 책임 함수에 연결한다. Unity WebGL은 Unity와 같은 C# 프로젝트·프리팹·Animator를 사용한다. 엔진별 morph 축척·재질·리그·LOD는 선언된 platformVariants로 변환한다. 공격 이벤트·클립 길이·저장·권한은 보존하고 같은 정면/측면/후면/동작 프레임·아이콘 크기에서 두 플랫폼을 비교한다.':'',
    plan.assetCustomization?`[CUSTOMIZABLE ASSET AUTHORING] 제작 순서=${plan.assetCustomization.workflow.join('→')}; 초기 조립 ${plan.assetCustomization.effort.quickAssemblyPercent}%, 디테일·모션 마감 ${plan.assetCustomization.effort.detailAndMotionPercent}%, 화면 비교·런타임 검수 ${plan.assetCustomization.effort.comparisonAndRuntimeQaPercent}%. 작업시간은 계획 비율이며 경과시간이나 부품 수만으로 품질을 통과시키지 않는다.`:'',
    plan.assetCustomization?`커마 범위=${Object.entries(plan.assetCustomization.axes).map(([family,axes])=>family+':'+axes.join(',')).join('|')}. 실제 모델의 morph/shape key, 관절, material, socket 이름과 허용 범위를 검사한 뒤 연결한다. 원형·골격·부품을 재사용하고 부족한 부분만 조형한다. 잠긴 얼굴·실루엣·고유 특징은 보존한다.`:'',
    plan.assetCustomization?'외부 GLB는 원본·출처·해시·허용 조건을 보존하고 단위/축/피벗/골격/재질을 정리한 파생본으로 사용한다. 게임 사용·수정 허용과 별도 자산 판매·재배포 허용을 구분한다. Blender로 실제 변형·의상 맞춤·접합부·재질을 제작할 수 없는 worker는 기존 authoring 요청에 필요한 원본과 작업을 남기며 모델을 만들었다고 표시하지 않는다.':'',
    plan.assetCustomization?`최소 품질=${plan.assetCustomization.minimumQuality?.label||'상급 조형 자산'}; 기준=${plan.assetCustomization.minimumQuality?.referencePath||'게임별 승인 기준 화면'}; 세부 마감=${plan.assetCustomization.detailPasses.join('→')}. 도깨비 기준의 얼굴 골격·눈꺼풀·입술·치아·뿔 뿌리·손발·의복 겹침·봉제·재질 분리 수준을 각 자산에 맞게 적용한다. 배경에는 구조 접합부·모서리·누수·마모·생활 흔적을 적용하며 안개나 어두운 색으로 형태 부족을 가리지 않는다.`:'',
    plan.styleBible?`실제 스타일 조형 지침=${JSON.stringify(plan.styleBible)}; 실제 모션 변형 지침=${JSON.stringify(plan.motionStyle)}. 이름만 바꾸지 말고 기존 메시·관절 곡선·재질에 적용한다. 준비→중심 이동→접촉→반동→회복→다음 동작 연결을 다듬고 고정된 판정 시점·클립 길이 안에서 표현만 재배분한다.`:'',
    plan.assetCustomization?'같은 조명·카메라에서 근접/전신 회전/실게임/대표 동작을 비교하고 실패한 부위와 프레임을 지정해 수정한다. 발 미끄러짐·의상 관통·손-무기 접촉·표정·멈춤·회전·중단·사망 전환을 실측한다. 빠진 측정은 UNVERIFIED이며 공통 원형과 모든 파생본에 같은 품질 기준을 적용한다.':'',
    plan.assetCustomization?`UI·아이콘도 같은 품질 기준과 커마 대상이다. 범위=${plan.assetCustomization.uiAndIconReview.scope.join('|')}; 상태=${plan.assetCustomization.uiAndIconReview.states.join('|')}; 아이콘은 ${plan.assetCustomization.uiAndIconReview.iconPreviewPixels.join('/')}px와 실제 표시 크기에서 밝은/어두운 배경을 비교한다. 테두리·모서리·재질·마모·그림자·눌림/선택/비활성 모션을 스타일에 맞추되 클릭 영역·화면 이동·텍스트 가독성·접근성·게임 기능을 보존한다. 이모지나 기본 아이콘의 색만 바꾸는 것은 최종 제작이 아니다.`:'',
    plan.commercialDistillation?.required?('검증된 상업용 블랙박스 증류 적용=필수; retrieved='+plan.commercialDistillation.retrievedCount+'; applied='+plan.commercialDistillation.appliedCount+'; mode='+plan.commercialDistillation.applicationMode+'; coverage='+plan.commercialDistillation.applicationCoveragePct+'%/required '+plan.commercialDistillation.mandatoryApplicationCoveragePct+'%. 메뉴/UI·그래픽·모션·환경·VFX/카메라/피드백 원리를 내부 자산으로 재저작·재구성하고 실제 런타임 검증 결과로 계속 발전시킨다.'): '',
    plan.commercialDistillation?.required?'상업용 원본 에셋·코드·고유 메뉴/장면/애니메이션의 직접 복제는 금지한다. 관찰·증류한 원리를 게임별 Style Lock과 플랫폼 네이티브 규칙에 맞춰 새로운 내부 자산으로 구현한다.':'',
    '이 계획은 독립 그래픽 작업이 아니다. 모든 에셋 결정은 단일 GRAPHICS_PRODUCTION 루트에 입력되고 같은 루트에서 캐릭터·환경·애니메이션·VFX·조명·UI와 함께 fan-in 된다.',
    'Vibe2/Vibe3가 게임 소스 구현 주체이며 현재 게임 정체성과 실제 화면 품질을 기준으로 필요한 에셋 방식을 선택한다.',
    '에셋 선택 전에 승인 설계·최신 아트북에서 게임별 Art Bible, Style Lock, Material/Environment/Animation/VFX/Lighting/UI 언어와 Visual Target Frame을 먼저 확정한다.',
    plan.target==='roblox'?'로블록스는 F0부터 보이는 원형 파츠를 검증된 CC0 파생 자산으로 교체한다. 비슷한 자산이면 우선 적용하며 정확히 같은 외형·종류·스타일을 기다리지 않는다. 크기·색·재질을 조정하고 리그 호환은 확인한다. 원형 외형 보존은 불필요하며 표시·재생성 fallback은 제거한다. 숨은 충돌·판정·리그 루트·스폰·트리거와 게임 기능은 보존한다. 후보가 없으면 기존 공급 GAP로 남기며 원형 유지나 자산 미연결 상태를 완료로 처리하지 않는다.':'기본값은 플레이어·적·NPC·무기·아이템·건축물·지형·배경·식생·소품·UI·VFX·오디오까지 목적 있는 에셋을 적용하는 것이다. primitive/샘플 모형은 prototype fallback만 허용하고 Visual Debt로 남긴다.',
    'Hero 품질 대상(플레이어, 주 보스/적, 시그니처 무기, 핵심 랜드마크/시작지역)은 전체 게임의 스타일 기준점으로 먼저 완성한다.',
    '배경과 환경은 후순위 장식이 아니다. 전경/중경/배경, 지역 랜드마크, set dressing, 환경 스토리텔링, 이동/전투 가독성을 실제 플레이 화면에서 확보한다.',
    '권리가 검증된 기존 에셋은 원본을 덮어쓰지 않고 파츠 재조합·실루엣/비율·재질·지역/정예/보스 파생·LOD 최적화 등 derived 변형으로 게임 고유 에셋화할 수 있다.',
    '서로 다른 에셋 팩을 원형 그대로 섞은 kitbash/sample-project 느낌은 완료가 아니다. Art Bible/재질/실루엣/조명/UI/VFX 언어를 통일한다.',
    '배경은 세계관·지역·서사 맥락에 맞고 몬스터는 생태·전투 역할이 읽히는 실루엣과 표현을 가져야 한다.',
    '액션·전투 캐릭터는 Web부터 IDLE/MOVE/ATTACK/HIT/DEATH 상태를 실제 게임 상태와 연결하고 표현 런타임을 통과한 뒤 native 플랫폼으로 이어간다.',
    plan.companyGraphicsLibrary?.enabled?'바이브 자체 제작물은 연습 전용이다. 품질 점수나 런타임 QA 통과 여부와 관계없이 게임 사용·공용 라이브러리 등록·승격·재사용을 금지한다. 기존 GRAPHICS_PRODUCTION·ASSET_DEVELOPMENT 책임 작업에서 연습 종료 직후 연습 파일·미리보기·원장 등록을 영구 삭제하고 비자산 학습 결과와 삭제 경로 증거만 남긴다. 실제 게임은 검증된 CC0 원본을 수정한 파생 자산만 사용한다. 이미 게임이 사용하는 공유 파일은 소비처 확인과 안전한 교체 전에 삭제하지 않는다.':'',
    plan.companyGraphicsLibrary?.enabled?`캐릭터 플랫폼 프로필=${plan.companyGraphicsLibrary.platformProfile}; Unity/Roblox 바이너리·리그는 직접 공유하지 않고 공통 실루엣/체형/장비 의미만 공유한 뒤 네이티브 재authoring한다.`:'',
    plan.companyGraphicsLibrary?.enabled?`액션 모션 최소 커버리지=${JSON.stringify(plan.companyGraphicsLibrary.motionMinimums)}; weaponPacks=${plan.companyGraphicsLibrary.weaponPacks.join('|')}`:'',
    plan.companyGraphicsLibrary?.survivalWildlife?.enabled?`생존 야생동물 자산팩: species=${plan.companyGraphicsLibrary.survivalWildlife.species.join('|')}; skins=${plan.companyGraphicsLibrary.survivalWildlife.playerSkins.join('|')}; 목표=${plan.companyGraphicsLibrary.survivalWildlife.visualQuality.style||'POLISHED_STYLIZED_LOW_POLY'}`:'',
    plan.companyGraphicsLibrary?.survivalWildlife?.requested?`이번 작업은 생존형 캐릭터/야생동물 그래픽·스킨·모션 자산을 실제 게임에 적용한다. 대상 동물=${plan.companyGraphicsLibrary.survivalWildlife.requestedSpecies||'ALL_FOREST_WILDLIFE'}. 플레이어는 가속/제동/회전/점프착지/도구그립까지 관절 모션을 사용하고, 동물은 종별 보행·달리기·먹이행동·경계·공격·피격·사망을 별도 리그 모션으로 만든다. 최종 동물은 primitive-only 금지, 종 실루엣/해부학/스킨 재질 차이를 확보하고 Roblox에서는 Animator/AnimationController+Motor6D/Bone, 가능하면 IKControl로 발 접촉을 보정한다. 레퍼런스의 품질·가독성은 맞추되 제3자 원본 메시/텍스처/스킨/애니메이션을 추출하거나 복제하지 않는다.`:'',
    plan.companyGraphicsLibrary?.duelCombatMotion?.enabled?`결투형 전투 모션=${plan.companyGraphicsLibrary.duelCombatMotion.target}; 무기=${plan.companyGraphicsLibrary.duelCombatMotion.weaponFamilies.join('|')}; 맨손 격투=${plan.companyGraphicsLibrary.duelCombatMotion.unarmedStyles.join('|')}; 역할=${plan.companyGraphicsLibrary.duelCombatMotion.requiredRoles.join('|')}`:'',
    plan.companyGraphicsLibrary?.duelCombatMotion?.requested?`이번 작업은 결투형 전투 모션을 실제 게임에 적용한다. 우선 무기=${plan.companyGraphicsLibrary.duelCombatMotion.requestedWeaponFamily||'AUTO'}; 맨손 스타일=${plan.companyGraphicsLibrary.duelCombatMotion.requestedMartialStyle||'AUTO'}; 역할=${plan.companyGraphicsLibrary.duelCombatMotion.requestedCombatRole||'LIGHT_COMBO'}. 기존 전투 책임 함수와 리그/Animator를 직접 사용하고, 대기→보법→약공 콤보→강공→대시/공중 공격→가드/패링/카운터→피격/넉다운/기상→피니셔 흐름을 연결한다. authoringPreview의 normalized phases·weaponMechanics·martialMechanics를 실제 관절 키포즈/블렌드/접촉 정렬에 사용한다. 원본 제3자 클립을 추출·재배포하지 말고 동일 역할의 독자 키포즈/타이밍으로 네이티브 구현하며 실제 런타임 검증 전 VERIFIED로 표시하지 않는다.`:'',
    plan.companyGraphicsLibrary?.reusableProductionTarget?.motion?.verifiedReusableClipTarget?`공용 모션 runtime-verified 목표=${plan.companyGraphicsLibrary.reusableProductionTarget.motion.verifiedReusableClipTarget}; base author/acquire=${plan.companyGraphicsLibrary.reusableProductionTarget.motion.baseAuthoringOrAcquisitionTarget}; safe derived=${plan.companyGraphicsLibrary.reusableProductionTarget.motion.safeDerivedVariationTarget}; reuse=${(plan.companyGraphicsLibrary.reusableProductionTarget.motion.crossGenreReuse||[]).join('|')}. PREPARED_SEMANTIC은 목표 달성으로 세지 않는다.`:'',
    plan.companyGraphicsLibrary?.reusableProductionTarget?.fullPresentationFamilies?.length?`공용 자산 전체 범위=${plan.companyGraphicsLibrary.reusableProductionTarget.fullPresentationFamilies.join('|')}; 새 시스템을 만들지 않고 기존 Studio Asset Universe gap-fill/GRAPHICS_PRODUCTION에서 채운다.`:'',

    plan.companyGraphicsLibrary?.enabled?`스튜디오 모션=${plan.companyGraphicsLibrary.studioMotionTarget}; 우선 구축=${plan.companyGraphicsLibrary.studioMotionPriority.join('→')}; 리타겟 클린업=${plan.companyGraphicsLibrary.retargetCleanupRequirements.join('|')}`:'',
    plan.companyGraphicsLibrary?.unarmedCombat?.enabled?`맨손 대전 액션=${plan.companyGraphicsLibrary.unarmedCombat.target}; 스타일=${plan.companyGraphicsLibrary.unarmedCombat.styleFamilies.join('|')}; comboRoles=${plan.companyGraphicsLibrary.unarmedCombat.comboRoles.join('|')}; 모션 메타데이터=${plan.companyGraphicsLibrary.unarmedCombat.motionMetadata.join('|')}`:'',
    plan.companyGraphicsLibrary?.unarmedCombat?.enabled?'맨손 모션은 가드/보법/주먹/팔꿈치/무릎/킥/방어·카운터/잡기·던지기/낙법·기상/무협 판타지/대전 리액션을 계속 확장한다. 애니메이션 타이밍 마커는 표현·동기화 정보이며 데미지·히트박스·쿨다운·콤보 판정 권한을 갖지 않는다.':'',
    plan.companyGraphicsLibrary?.bipedCreature?.enabled?`두발 몬스터=${plan.companyGraphicsLibrary.bipedCreature.target}; 체형=${Object.keys(plan.companyGraphicsLibrary.bipedCreature.taxonomy||{}).join('|')}; 고블린=${plan.companyGraphicsLibrary.bipedCreature.goblinProfile.family||'n/a'}; 미노타우로스=${plan.companyGraphicsLibrary.bipedCreature.minotaurProfile.family||'n/a'}`:'',
    plan.companyGraphicsLibrary?.bipedCreature?.enabled?'두발 몹은 인간형 리그를 재사용할 수 있어도 체형/체중/보폭/회전/공격/피격/사망 모션 정체성을 따로 검증한다. 속도 배율만 바꾼 인간 걷기로 종 차이를 대체하지 않는다.':'',
    plan.companyGraphicsLibrary?.styleVariants?.enabled?`Style Variant=${plan.companyGraphicsLibrary.styleVariants.supportedStyles.join('|')}; cartoon transforms=${(plan.companyGraphicsLibrary.styleVariants.cartoonProfile.allowed||[]).join('|')}; graph=${plan.companyGraphicsLibrary.styleVariants.interLibraryBindings.join('→')}`:'',
    plan.companyGraphicsLibrary?.styleVariants?.enabled?'카툰 등 컨셉 변형은 비율·실루엣·키포즈·anticipation·squash/stretch·반동·표정·재질·VFX를 변형하되 이동속도/히트박스/데미지/쿨다운/authoritative root movement와 contact marker 의미를 보존한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.enabled?`Motion Director=${plan.companyGraphicsLibrary.motionDirector.target}; channels=${plan.companyGraphicsLibrary.motionDirector.compositionChannels.join('|')}; libraries=${plan.companyGraphicsLibrary.motionDirector.libraryGraphNodes.join('→')}`:'',
    plan.companyGraphicsLibrary?.motionDirector?.enabled?'Motion DNA와 호환성 그래프를 기준으로 상체/하체/사지/머리/꼬리/날개/VFX/오디오/카메라를 조합하고, 거리·방향·속도·지형·벽·이전 모션을 Context Selector에 넣어 가장 맞는 표현을 선택한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.enabled?'스킬은 PREPARE→CHARGE/CHANNEL→AIM→RELEASE→IMPACT_RESPONSE→RECOVERY 문법을 사용하고, 피격은 방향/높이/강도/현재자세/벽/공중상태로 Reaction Matcher가 표현을 고른다. Pair Motion은 잡기·던지기·피니셔 등 2인 정렬을 플랫폼별로 검증한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.enabled?'Motion Mutation과 Variation Memory로 Mirror/stance/pose/anticipation/style 파생과 반복 억제를 수행하되 데미지·히트박스·쿨다운·콤보/캔슬·이동 권한은 게임플레이가 유지한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.transitionDirector?.enabled?'Transition Director가 locomotion/combat/skill/reaction/traversal 전환의 pose/root velocity/angular/contact/event sync를 점수화하고 hard pop·접촉 snap·event desync를 FAIL 처리한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.automaticContactQa?.enabled?'Automatic Contact QA가 발 미끄러짐/발고정/손-무기/입·뿔·발톱·꼬리 접촉/2인 정렬/메시 관통/impact event offset을 측정하며 실패 시 검증 승격을 막는다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.gameplayEventMotionBinding?.enabled?'Gameplay event가 추가되면 필요한 motion grammar를 자동 매핑하고 없는 role은 PREPARED_SEMANTIC gap으로 생성하되 실제 판정 권한은 게임플레이가 유지한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.proceduralMotionLayer?.enabled?'Procedural Motion Layer가 foot IK/경사/계단/골반/척추/시선/손그립/꼬리·날개 균형을 플랫폼 예산 안에서 보정한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.groupMotionDirector?.enabled?'Group/Multi-Actor Motion은 pack surround/formation/swarm/보스+소환수/잡기·협동 피니셔 등을 actor spacing·phase offset·contact alignment로 조정하며 AI 의사결정을 침범하지 않는다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.emotionIntentLayer?.enabled?'Emotion/Intent Layer는 calm/alert/aggressive/afraid/confident/enraged/injured/exhausted 등을 자세·호흡·시선·척추·손/발톱 긴장·idle/recovery에 additive 표현한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.motionLod?.enabled?'Motion LOD는 NEAR/MID/FAR에서 layering/IK/시선/secondary/facial/VFX 수준만 줄이고 hit/collision/gameplay 의미는 바꾸지 않는다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.motionLineage?.enabled?'Motion Lineage는 source→cleanup→semantic parent→archetype→style→platform→target-game verification 계보와 hash/provenance를 보존하고 부모 개선 시 파생본을 재검증 대상으로 표시한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.runtimeMotionLearning?.enabled?'Runtime Motion Learning은 실제 검증 PASS/FAIL만 기존 LIVING_MOTION·ANIMATION_FEEL 학습 모터에 공급한다. PREPARED_SEMANTIC과 raw telemetry는 positive mastery/직접 training 근거가 아니다.':'',
    plan.companyGraphicsLibrary?.motionBootstrap?.setCount?`모션 시드 세트=${plan.companyGraphicsLibrary.motionBootstrap.setCount}개; archetypes=${plan.companyGraphicsLibrary.motionBootstrap.archetypes.join('|')}; 상태=${plan.companyGraphicsLibrary.motionBootstrap.status}. PREPARED_SEMANTIC은 실제 네이티브 클립 PASS가 아니며 실게임 런타임 검증 후에만 승격한다.`:'',
    plan.companyGraphicsLibrary?.motionAutoGapFill?.enabled?`자동 모션 Gap Fill: auditSets=${plan.companyGraphicsLibrary.motionAutoGapFill.auditedSetCount}; incomplete=${plan.companyGraphicsLibrary.motionAutoGapFill.incompleteSetCount}; semanticSeeds=${plan.companyGraphicsLibrary.motionAutoGapFill.plannedSemanticSeedCount}; fillOrder=${plan.companyGraphicsLibrary.motionAutoGapFill.fillOrder.join('→')}`:'',
    plan.companyGraphicsLibrary?.motionAutoGapFill?.enabled?'빈칸은 호환 검증 모션 재사용→안전한 파생→저장소/외부 검증 후보→PREPARED_SEMANTIC 시드→네이티브 신규 제작 순으로 자동 계획한다. 의미 시드는 자동 생성해도 VERIFIED로 승격하지 않는다.':'',
    plan.companyGraphicsLibrary?.motionAutoGapFill?.sharedGenreKits?.state==='PREPARED_SEMANTIC_RUNTIME_UNVERIFIED'
      ?`공용 직업/몬스터 모션 선택: 장르=${plan.companyGraphicsLibrary.motionAutoGapFill.sharedGenreKits.genre}; 직업=${plan.companyGraphicsLibrary.motionAutoGapFill.sharedGenreKits.career?.id||'NONE'}; 종족=${plan.companyGraphicsLibrary.motionAutoGapFill.sharedGenreKits.monster?.id||'NONE'}. 캐릭터 역할 상속과 기술 시전/반격/회복/제작 동작, 몬스터 종별 관절·컨택트 곡선은 제작 시드이며 실제 3D 리그 대응·키프레임·장비 접촉·엔진 런타임 검증 후에만 승인한다. 게임별 스타일·장르·기존 밸런스/저장/전투 판정을 유지한다.`
      :'',
    plan.companyGraphicsLibrary?.motionAutoGapFill?.sharedGenreKits?.state==='GENRE_MAPPING_REQUIRED'
      ?'공용 모션이 요청됐지만 지원하는 장르 식별이 빠졌다. 기존 게임 장르를 유지하며 매핑 요청을 남기고 기본 RPG로 덮지 않는다.':'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.enabled?`Studio Asset Universe=${plan.companyGraphicsLibrary.studioAssetUniverse.target}; families=${plan.companyGraphicsLibrary.studioAssetUniverse.families.join('|')}; creatureBodyPlans=${plan.companyGraphicsLibrary.studioAssetUniverse.creatureBodyPlans.length}; species=${plan.companyGraphicsLibrary.studioAssetUniverse.creatureSpecies.length}; biomes=${plan.companyGraphicsLibrary.studioAssetUniverse.biomes.length}`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.baseMaterialLibrary?.atomCount?`Composable Base Materials=${plan.companyGraphicsLibrary.studioAssetUniverse.baseMaterialLibrary.atomCount}; families=${Object.keys(plan.companyGraphicsLibrary.studioAssetUniverse.baseMaterialLibrary.families||{}).join('|')}; mutationAxes=${plan.companyGraphicsLibrary.studioAssetUniverse.baseMaterialLibrary.mutationAxes.join('|')}`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.variantRecipeTemplates?.length?`Variant Recipes=${plan.companyGraphicsLibrary.studioAssetUniverse.variantRecipeTemplates.map(row=>row.id+':'+row.mutationStrength).join('|')}; 일반/지역/세력/정예/보스/히어로 변형은 색상 변경만으로 구분하지 말고 identity budget을 충족한다.`:'',
    plan.baseMaterialLoadout?.selectedAtomCount?`Game Base Material Loadout recipe=${plan.baseMaterialLoadout.recipe?.id||'NORMAL_VARIANT'}; atoms=${Object.entries(plan.baseMaterialLoadout.families||{}).map(([family,atoms])=>family+':'+atoms.join(',')).join('|')}`:'',
    plan.allGameDynamicLibraryBinding?.required?`[ALL GAME DYNAMIC INTERNAL LIBRARY] target=${String(plan.target||'').toUpperCase()}; libraryVersion=${plan.allGameDynamicLibraryBinding.libraryVersion}; registryScanned=${plan.allGameDynamicLibraryBinding.evaluatedAssetCount}/${plan.allGameDynamicLibraryBinding.registryAssetCount}; compatibleCandidates=${plan.allGameDynamicLibraryBinding.compatibleCandidateCount}; baseAtoms=${plan.allGameDynamicLibraryBinding.baseMaterialAtomCount}; fingerprint=${plan.allGameDynamicLibraryBinding.fingerprint}; platformOrder=ROBLOX>UNITY>WEB. 모든 registry asset을 매 BUILD_UP 재평가하고 안전/권리/플랫폼/역할 호환 후보는 점수나 개수 제한으로 제외하지 않는다. 상세 source context rotation은 읽기 최적화일 뿐 현재 BUILD_UP eligibility를 줄이지 않는다.`:'',
    plan.allGameDynamicLibraryBinding?.required?'기존 게임 시스템이 있는 family는 동적 family registry를 실제 책임 소스가 소비해야 한다. 선택표/상수/마커/manifest만 추가한 상태는 적용이 아니다. 시스템이 없을 때만 근거 있는 NOT_APPLICABLE이 가능하다. 플랫폼이 다르면 바이너리를 그대로 복사하지 말고 같은 내부 자산 계보를 플랫폼 네이티브 표현으로 적응한다.':'',
    plan.target==='web'&&plan.allGameDynamicLibraryBinding?.required?'[WEB GAME INTERNAL MODULE BINDING] 웹 빌드업도 공용 자산 12계열(CHARACTER/CREATURE/BUILDING/ENVIRONMENT/WEAPON/SKILL/MATERIAL/AUDIO/VFX/UI/MOTION/PROP)을 매 회차 전부 검토한다. 현재 웹게임 소스에 실제 존재하는 책임 시스템에 한해서 검증된 권리·역할·스타일·웹 런타임 호환 자산을 기존 렌더러, 3D 메시, 애니메이션, WebAudio, DOM/UI 소비 코드에 직접 연결한다. 웹 대상 코드의 각 계열은 실제 APPLIED 소스 증거 또는 해당 게임에 시스템이 없다는 NOT_APPLICABLE 근거를 남긴다. 타 플랫폼 바이너리 복사, 임의 생물·파츠·도형 생성, 메타데이터만 추가하는 적용, 기존 저장·밸런스 변경을 금지한다. 정확한 변경 소스와 웹 브라우저 모바일·렌더·입력·저장 런타임 증거가 없으면 완료가 아니며, 누락/실패는 기존 게임·단계별 자산 복구와 인과 재시도로 환원한다. 별도 제작 파이프라인이나 전역 작업 중단을 만들지 않는다.':'',
    plan.target==='roblox'&&plan.baseMaterialLoadout?.robloxSelectionHandoff?.handoffRequired?'[ROBLOX STUDIO ASSET SELECTION HANDOFF] Roblox 자산 선택 원본은 company-development-roblox-bootstrap.mjs#buildRobloxStudioAssetBootstrapPlan 하나만 사용한다. BUILD_UP baseMaterialLoadout과 shared GameConfig.StudioAssets는 같은 libraryVersion/selectionFingerprint/family atom 목록이어야 한다. 플래너는 소스를 수정하지 않는다. CHARACTER/CREATURE/BUILDING/ENVIRONMENT/WEAPON/SKILL/MATERIAL/AUDIO/VFX/UI/MOTION/PROP 12개 계열을 모두 평가하고 선택 결과를 Vibe2/Vibe3에 전달한다. Vibe2/Vibe3는 현재 게임에 존재하는 각 시스템을 APPLIED 또는 근거가 있는 NOT_APPLICABLE로 판정하고 APPLIED 계열을 기존 책임 소스의 실제 네이티브 표현에 바인딩한다. Roblox 적용 증거는 local STUDIO_ASSET_BINDING_VERSION = 2, local STUDIO_ASSET_SELECTION = {...}, local STUDIO_ASSET_FAMILY_STATUS = { CHARACTER = "APPLIED" 또는 "NOT_APPLICABLE", ... } 형태로 12개 계열을 전부 기록한다. 이 증거 테이블은 실제 Instance/Model/MeshPart/Material/Sound/Particle/Trail/UI/Animator 바인딩을 대신할 수 없다. 배경·지형·마을·집·학교·상점·건물·랜드마크·나무·바위·가구·표지판 등 맵 구성도 ENVIRONMENT/BUILDING/PROP 자산을 실제 사용한다. 마커/선택 목록만 추가하는 no-op, 단순 Part 반복, 색상 변경만으로 업그레이드 완료 처리하는 것은 금지한다. 게임에 없는 시스템은 에셋 조건 때문에 새로 만들지 말고 NOT_APPLICABLE 근거를 기록한다. 게임 규칙·데미지·쿨다운·저장·진행·네트워크 권한은 바꾸지 않는다.':'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.baseMaterialRotation?.policy?.status==='ACTIVE_AUTOMATIC_ROTATION'?`Base Material Rotation=AUTO; retire=${plan.companyGraphicsLibrary.studioAssetUniverse.baseMaterialRotation.current.retireCount||0}; graduate=${plan.companyGraphicsLibrary.studioAssetUniverse.baseMaterialRotation.current.graduateCount||0}; refill=${plan.companyGraphicsLibrary.studioAssetUniverse.baseMaterialRotation.current.refillCount||0}; 중복/검증실패/반복 호환실패/장기 미사용 재료는 제작 활성 풀에서 제외하고, 마스터 재료는 제작 재사용은 유지한 채 학습·확장 풀에서 졸업시켜 기존 24H Gap Fill이 새 다양성 슬롯을 같은 사이클에 채운다.`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.enabled?`Universal Coverage=${plan.companyGraphicsLibrary.studioAssetUniverse.coverage.overallCoveragePercent||0}%; missingSlots=${plan.companyGraphicsLibrary.studioAssetUniverse.coverage.missingSlotCount||0}; preparedSeeds=${plan.companyGraphicsLibrary.studioAssetUniverse.plannedSemanticSeedCount}; highestGap=${plan.companyGraphicsLibrary.studioAssetUniverse.highestPriorityGap?.family||'none'}:${plan.companyGraphicsLibrary.studioAssetUniverse.highestPriorityGap?.subfamily||'none'}`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.conceptDirector?.enabled?`Concept Director=${(plan.companyGraphicsLibrary.studioAssetUniverse.conceptDirector.requested?.weightedStyles||[]).map(x=>x.family+':'+Math.round(x.weight*100)).join('|')||'adaptive'}; 자유 혼합 컨셉은 캐릭터·몬스터·무기·모션·VFX·오디오·건축·바이옴·조명·UI·서사 표현에 함께 전파하고 게임별 Style Lock이 최종 우선한다.`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.gameVisualDna?.fingerprint?`Game Visual DNA=${plan.companyGraphicsLibrary.studioAssetUniverse.gameVisualDna.fingerprint}; 이후 업데이트는 이 게임 고유 스타일/월드 언어를 먼저 읽고 유지한다.`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.loadout?`Asset Loadout unresolved=${plan.companyGraphicsLibrary.studioAssetUniverse.loadout.unresolved?.length||0}; 검증 회사 자산과 호환/사용 이력 우선으로 자동 선택하고 잠금 선택은 보존한다.`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.loadout?`Low-quality fallback=${plan.companyGraphicsLibrary.studioAssetUniverse.loadout.lowQualityFallbackCount||0}; 품질 점수는 바인딩 차단선이 아니다. 더 좋은 안전·호환 대안이 없으면 현재 선택 자산을 실제 연결하고 quality debt를 유지하며 worst-part-first로 개선한다.`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.worldGenerationStudio?.enabled?`World Generation Studio는 허용된 이미지/내부 게임/다중 레퍼런스에서 지형·길·밀도·시야·랜드마크 위계 같은 추상 구조만 학습한다. 특정 보호 작품의 맵/랜드마크/장면을 그대로 복제하지 않는다. Map DNA→macro terrain→route graph→zone→micro props→initial prewarm→chunk/LOD streaming→reachability/mobile QA 순으로 연결한다. referenceImages=${plan.companyGraphicsLibrary.studioAssetUniverse.worldGenerationStudio.referenceImageStudies?.length||0}, verifiedObservations=${plan.companyGraphicsLibrary.studioAssetUniverse.worldGenerationStudio.verifiedObservationCount||0}.`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.enabled?'의복은 layer/clipping/theme grammar, 건물은 modular/interior/navigation grammar, 환경은 Biome DNA/Prop Density, 몬스터는 body-plan/species/mutation/signature identity, 무기-모션과 스킬 표현은 cross-asset compatibility로 자동 검사한다.':'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.enabled?'24H Gap Fill은 검증 회사 자산→저장소→안전 파생→라이선스 검증 외부→PREPARED_SEMANTIC→신규 네이티브 제작 순으로 우선순위를 채운다. Semantic seed는 실제 Unity/Roblox 런타임 PASS 전 VERIFIED가 아니다.':'',
    plan.target==='roblox'&&Number(plan.summary?.discoveredSameGameRobloxAssets||0)>0?`현재 Roblox 게임 소스에서 기존 Asset ID ${plan.summary.discoveredSameGameRobloxAssets}개를 발견했다. REUSE_SAME_GAME_EXISTING_ROBLOX_ASSET는 현재 게임 바인딩을 보존하는 후보지만 SOURCE_BOUND_UNVERIFIED 상태에서는 호환되는 VERIFIED_COMPANY_ASSET보다 우선하지 않고 회사 공용 VERIFIED로도 승격하지 않는다.`:'',
    '선택 순서: company-asset-library.json에 등록되고 권리·보안 검증을 통과한 내부 자산만 게임에 직접 사용한다. 캐릭터·몬스터·지형·건물·무기·소품 등 공간 개체는 실제 3D 모델 원본이 있는 자산만 최종 후보로 선택한다. 2D·2.5D 그림이나 스프라이트를 최종 3D 게임 개체로 인정하지 않는다. RPG·생존·디펜스 등 게임 장르나 이전 소비 게임에 따른 공용 사용 제한을 두지 않는다. 컨셉이 맞으면 다른 플랫폼의 내부 3D 원본도 네이티브 재제작·파츠·재질·비율·실루엣·모션 변형 후 적용한다. 외부 에셋은 기존 내부 라이브러리 수급·검증 단계에서만 참고하고, 미등록 상태로 게임에 직접 연결하지 않는다. 적합한 내부 자산이 없으면 기존 GRAPHICS_PRODUCTION 제작 루프에서 3D 자산을 등록한 뒤 선택한다. 전투·경제·저장·진행도는 바꾸지 않는다.',
    'Web에서 SVG/CSS/Canvas/절차적 JavaScript/WebAudio/Motion Engine으로 최종 품질을 만들 수 있으면 Vibe가 직접 제작한다.',
    '이모지/단순 도형/검증용 임시 그래픽/임시 모형 몹/무맥락 배경을 최종 에셋으로 사용하지 않는다.',
    'PNG/WebP 스프라이트시트, 고품질 음원, 3D 모델처럼 binary authoring이 필요한데 현재 worker가 만들 수 없으면 가짜 파일을 쓰지 말고 authoring generator 요청으로 분리한다.',
    '에셋 이유로 게임 규칙, 세이브 의미, 진행, 경제 수치를 바꾸지 않는다.',
    `preset=${clean(plan.presetId)||'none'}; reuseCandidateTypes=${plan.summary?.reuseCandidateTypes||0}; directAuthorableTypes=${plan.summary?.directAuthorableTypes||0}; missingTypes=${(plan.missingTypes||[]).join(',')||'none'}`
  ];
  for(const item of plan.assetCustomization?.items||[]){
    lines.push(`커마 제작 대상=${item.id}; family=${item.family}; base=${item.baseAssetId||'미선정'}; state=${item.status}; locked=${item.lockedParameters.join(',')||'없음'}; parameters=${JSON.stringify(item.parameters)}; operations=${JSON.stringify(item.operations)}; remaining=${item.issues.join(',')||'실제 적용·런타임 검증'}. 선언된 연결은 실제 제작 완료나 품질 PASS가 아니다.`);
  }
  for(const row of (plan.decisions||[]).slice(0,12)){
    const reuse=(row.reuseCandidates||[]).slice(0,4).map(x=>x.robloxAssetId?`${x.id}@roblox-asset-id:${x.robloxAssetId}`:x.path?`${x.id}@${x.path}`:x.id).join('|')||'none';
    const external=(row.externalCandidates||[]).slice(0,4).map(x=>x.id).join('|')||'none';
    const direct=(row.directAuthoring||[]).join('|')||'none';
    lines.push(`- type=${row.type}; reuse=${reuse}; external=${external}; direct=${direct}; order=${(row.decisionOrder||[]).join('>')}`);
    if(row.postDownloadComparison?.required){
      const cmp=row.postDownloadComparison;
      lines.push(`다운로드 후 내부자산 비교=${cmp.status}; external=${cmp.externalCandidateIds.join('|')||'none'}; internal=${cmp.internalBaselineCandidateIds.join('|')||'none'}. 외부 다운로드본은 sourceHash·라이선스·타깃 플랫폼 import를 통과한 뒤 내부 기준 자산과 같은 카메라·조명·거리·행동으로 A/B 비교한다. 컨셉은 강제 탈락 게이트가 아니라 변형 목표다. 외부 다운로드본이 현재 Style Bible/Game Visual DNA와 달라도 후보 브랜치/테스트 장면에 먼저 적용해 보고, 차이가 변형 가능한지 판단한다. 가능하면 팔레트·명도→재질/셰이더→장식→실루엣/비율→시대·기술 디테일→리그/접촉→모션 성격→UI 문법→LOD 순으로 필요한 축만 수정한 뒤 같은 조건으로 재비교한다. 변형 후 핵심 품질축 하나 이상을 개선하면서 보호 품질축을 후퇴시키지 않으면 전체 자산으로 채택할 수 있다. 전체가 안 맞아도 좋은 파츠/리그/재질/모션/디테일은 도너로 재조합할 수 있다. 동급이면 내부자산을 유지하고, 둘 다 부족하면 부분 파생 수정 후 신규 제작을 마지막에 사용한다.`);
    }
    if(row.type==='animation')lines.push(`모션 품질 비교 필수=${(row.qualitySelection?.requiredChecks||[]).join(',')}; 품질 미달 후보를 적용하지 말고 비교 결과와 선택 이유를 남긴다.`);
    if(row.motionReusePlan){
      const studio=row.motionReusePlan.studioProduction;
      if(studio)lines.push(`스튜디오 제작 단계=${studio.stages.join('>')}. 성격·의도·무게·몸 구조·무기·실루엣 기준을 정하고 주요 자세부터 검수한다. 시선→머리→중심 이동→행동→관성→정착 순서를 몸 구조에 맞게 적용한다. 호흡·귀·꼬리·날개는 존재하는 부위만 연기한다. 10초 대표 장면(관찰→이동→발견→행동→반응→회복)을 같은 게임 카메라·속도로 기준 영상과 비교하고 실패 프레임을 지정해 수정한다. 소스·클립 버전이 일치하는 영상, 모바일 성능, 실제 2인 이상 실행 증거가 없으면 검증 등록 금지. 비전투 캐릭터에 공격을 새로 추가하지 않는다.`);
      lines.push(`동작별 재사용 후보(실행 통과 아님): ${row.motionReusePlan.stateBindings.map(item=>`${item.state}=${item.candidateIds.slice(0,4).join('|')||'unresolved'}`).join('; ')}`);
      lines.push(`동작 확인 필요=${row.motionReusePlan.unresolvedStates.join(',')||'none'}; 동작 목록 미확인 후보=${row.motionReusePlan.coverageUnknownCandidateIds.slice(0,4).join('|')||'none'}. 먼저 기존 클립 목록을 확인하고 부족한 동작만 권한·라이선스·무료 제공 조건이 확인된 외부 자산으로 보충한다. 무료 여부를 라이선스만으로 추정하거나 Asset ID를 지어내지 않는다. 적합한 후보가 없을 때만 새 제작한다.`);
      lines.push(`모션 적용 검수=${row.motionReusePlan.requiredChecks.join(',')}. R6/R15/커스텀 골격과 관절을 확인하고 기존 공격 판정·쿨다운·이동 속도·저장 규칙을 모션 길이에 맞춰 바꾸지 않는다. 중단·사망·재생성 후 전환과 실제 멀티 동기화를 검사하기 전에는 검증 자산으로 승격하지 않는다.`);
    }
  }
  return lines.join('\n');
}

// [CC0 원본 확보·실제 제작] 기존 Blender→공용 원장 동기화 책임의 직접 실행 경로.
// 사용자가 지정한 실제 모델 ID/게임/역할만 가공하며, 검증 없는 자동 승격·게임 코드 교체는 하지 않는다.
export async function produceRegisteredCc0Asset({
  repoRoot=process.cwd(),assetId='',gameId='',target='web',role='',
  blender='blender',fetchImpl=globalThis.fetch,
  reconstruction=null,styleFamily='STYLIZED_FANTASY'
}={}){
  const publicHttps=value=>{
    try{
      const uri=new URL(clean(value));
      return uri.protocol==='https:'&&!uri.username&&!uri.password
        &&!/(^localhost$|\.localhost$|\.local$|\.internal$)/i.test(uri.hostname)
        &&!/^(\d{1,3}\.){3}\d{1,3}$/.test(uri.hostname)
        &&!uri.hostname.includes(':');
    }catch{return false;}
  };
  const type=clean(role).toLowerCase(),platform=clean(target).toLowerCase();
  const game=clean(gameId),id=clean(assetId);
  const style=clean(styleFamily).toUpperCase();
  if(!/^[A-Z][A-Z0-9_]{2,63}$/.test(style))throw new Error('CC0_STYLE_FAMILY_INVALID');
  const recipe=reconstruction===null?null:reconstruction;
  if(recipe!==null&&(!recipe||typeof recipe!=='object'||Array.isArray(recipe)
      ||JSON.stringify(recipe).length>950||!['WORLD','HUMANOID','CREATURE'].includes(recipe.bodyPlan)
      ||(recipe.bodyPlan==='WORLD'&&!['environment','building','prop','weapon'].includes(clean(role).toLowerCase()))))
    throw new Error('CC0_RECONSTRUCTION_RECIPE_INVALID');
  const expectedFamilies={character:'CHARACTER',creature:'CREATURE',building:'BUILDING',
    weapon:'WEAPON',environment:'ENVIRONMENT',prop:'PROP'};
  if(!/^[a-z0-9][a-z0-9._-]{1,63}$/.test(game)
    ||!['web','roblox','unity'].includes(platform)
    ||!Object.hasOwn(expectedFamilies,type)
    ||!/^[a-zA-Z0-9][a-zA-Z0-9._-]{1,159}$/.test(id))
    throw new Error('CC0_PRODUCTION_INPUT_INVALID');
  const registryPath=path.resolve(repoRoot,'company-asset-library.json');
  const registry=readJson(registryPath,{});
  const parent=(registry.assets||[]).find(asset=>clean(asset.id)===id);
  if(!parent || parent.parentSourceId || parent.derivedFromAssetId
    ||clean(parent.family||parent.category).toUpperCase()!==expectedFamilies[type]
    ||parent.securityBlocked===true || parent.quarantined===true
    ||parent.gameUseForbidden===true
    ||!/^CC0(?:-1\.0)?$/i.test(clean(parent.license))
    ||!publicHttps(parent.sourceUrl)||!publicHttps(parent.licenseEvidenceUrl))
    throw new Error('CC0_PRODUCTION_VERIFIED_PARENT_REQUIRED');
  const sourcePath=clean(parent.masterGlb||parent.path).replace(/^\/+/,'');
  const declaredHash=clean(parent.masterGlbHash||parent.sourceHash).toLowerCase();
  if(!/^assets\/[a-z0-9_.\/-]+\.glb$/i.test(sourcePath)
    ||sourcePath.split('/').includes('..')||!/^[a-f0-9]{64}$/.test(declaredHash))
    throw new Error('CC0_PRODUCTION_SOURCE_PIN_REQUIRED');
  const root=fs.realpathSync(repoRoot);
  const assetsRoot=fs.realpathSync(path.join(root,'assets'));
  const full=path.resolve(root,sourcePath);
  if(!full.startsWith(assetsRoot+path.sep))throw new Error('CC0_SOURCE_PATH_INVALID');
  const exactHash=file=>crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');
  const localSource=()=>{
    try{
      const real=fs.realpathSync(full),stat=fs.lstatSync(full);
      return real.startsWith(assetsRoot+path.sep) && stat.isFile()&&!stat.isSymbolicLink()
        &&stat.size>=20&&stat.size<=64*1024*1024&&exactHash(real)===declaredHash;
    }catch{return false;}
  };
  let acquired=false;
  if(!localSource()){
    // [다운로드] 미검증 후보 URL이 아닌, 기존 원장에 해시로 고정된 직접 파일만 가져온다.
    // 원본 파일이 존재하지만 해시가 달라졌다면 다운로드로 덮어쓰지 않는다.
    if(fs.existsSync(full))throw new Error('CC0_ORIGINAL_HASH_MISMATCH_KEEP_SOURCE');
    const originalUrl=clean(parent.downloadUrl||parent.sourceDownloadUrl);
    if(!publicHttps(originalUrl))throw new Error('CC0_PINNED_DOWNLOAD_URL_REQUIRED');
    const url=new URL(originalUrl);
    if(!['opengameart.org','raw.githubusercontent.com','github.com','kenney.nl','quaternius.com'].includes(url.hostname)
      ||!/\.(?:glb)$/i.test(url.pathname))throw new Error('CC0_DOWNLOAD_HOST_OR_FORMAT_BLOCKED');
    if(typeof fetchImpl!=='function')throw new Error('CC0_DOWNLOAD_UNAVAILABLE');
    const response=await fetchImpl(url.href,{signal:AbortSignal.timeout(120000),redirect:'error'});
    if(!response.ok)throw new Error('CC0_DOWNLOAD_HTTP_'+response.status);
    if(Number(response.headers?.get('content-length')||0)>64*1024*1024)throw new Error('CC0_DOWNLOAD_TOO_LARGE');
    const chunks=[];let size=0,hash=crypto.createHash('sha256');
    for await(const part of response.body){
      size+=part.byteLength;
      if(size>64*1024*1024)throw new Error('CC0_DOWNLOAD_TOO_LARGE');
      const bytes=Buffer.from(part);hash.update(bytes);chunks.push(bytes);
    }
    if(size<20||hash.digest('hex')!==declaredHash)throw new Error('CC0_DOWNLOAD_HASH_MISMATCH');
    const bytes=Buffer.concat(chunks);
    if(bytes.toString('ascii',0,4)!=='glTF'||bytes.readUInt32LE(4)!==2
      ||bytes.readUInt32LE(8)!==size)throw new Error('CC0_DOWNLOAD_GLB_INVALID');
    fs.mkdirSync(path.dirname(full),{recursive:true});
    const realParent=fs.realpathSync(path.dirname(full));
    if(!realParent.startsWith(assetsRoot+path.sep))throw new Error('CC0_DOWNLOAD_DIRECTORY_ESCAPE');
    const temp=full+'.cc0-download-'+process.pid;
    try{
      fs.writeFileSync(temp,bytes,{flag:'wx'});
      fs.renameSync(temp,full);acquired=true;
    }finally{try{fs.unlinkSync(temp);}catch{}}
  }
  // [다중 원본·변형 제작] 기존 종류별 단일 슬롯은 서로 다른 건물·지형·소품을 덮어쓸 수 있었다.
  // 원본 ID/스타일/재구성 레시피를 결정론적으로 분리하되, 기존 검증 파생본은 그 경로 그대로 보존한다.
  const recipeIdentity=JSON.stringify({sourceAssetId:id,styleFamily:style,reconstruction:recipe});
  const fingerprint=crypto.createHash('sha256').update(recipeIdentity).digest('hex').slice(0,12);
  const label=id.toLowerCase().slice(0,36);
  const slot=type+'-'+label+'-'+fingerprint;
  const legacyPath='assets/generated/'+platform+'/'+game+'/'+type;
  const legacyEvidence=readJson(path.join(root,legacyPath,'evidence.json'),{});
  const legacyApplication=readJson(path.join(root,legacyPath,'application.json'),{});
  const legacyMatches=fs.existsSync(path.join(root,legacyPath,'asset.glb'))
    &&clean(legacyEvidence?.sourceMesh?.libraryParentAssetId)===id
    &&clean(legacyEvidence?.sourceMesh?.sourceSha256)===declaredHash
    &&clean(legacyApplication?.style?.sourceStyleFamily).toUpperCase()===style
    &&(recipe===null?legacyEvidence?.meshReconstruction==null:
      JSON.stringify({bodyPlan:legacyEvidence?.meshReconstruction?.bodyPlan,
        morph:legacyEvidence?.meshReconstruction?.morph||{},
        detail:legacyEvidence?.meshReconstruction?.detail||'KEEP',
        additions:legacyEvidence?.meshReconstruction?.additions?.map(row=>({
          kind:row.kind,mode:row.mode,sourceAssetId:row.sourceAssetId,sourceSha256:row.sourceSha256,
          attachmentBone:row.attachmentBone
        }))||[],removals:legacyEvidence?.meshReconstruction?.removals||[]})
      ===JSON.stringify({bodyPlan:recipe.bodyPlan,morph:recipe.morph||{},
        detail:recipe.detail||'KEEP',additions:recipe.add||[],removals:recipe.remove||[]}));
  const derivedPath=legacyMatches?legacyPath:'assets/generated/'+platform+'/'+game+'/'+slot;
  const output=path.resolve(root,derivedPath);
  const producedFiles=['asset.glb','master.glb','preview.png','evidence.json','application.json'];
  const registeredId='derived-'+platform+'-'+game+'-'+(legacyMatches?type:slot);
  // [검증 후 반영] 신규 제작은 임시 출력물에서 원본·GLB·미리보기를 확인한 뒤만 승격한다.
  // 이미 있는 파생본도 매번 동일한 검사를 수행하며 변조 시 원본이나 등록부를 건드리지 않는다.
  let authored=false,stagedOutput=null;
  if(!fs.existsSync(output)){
    const staging=output+'.cc0-stage-'+process.pid;
    if(fs.existsSync(staging))throw new Error('CC0_DERIVED_STAGE_BUSY');
    try{
      fs.mkdirSync(path.dirname(output),{recursive:true});
      const args=['-b','--python','assets/native-authoring/build-game-visual.py','--',
        '--output',staging,'--asset-id',game+'-'+slot,'--profile',type,
        '--target',platform,'--source-model',sourcePath,'--module','object',
        '--source-license',parent.license,'--source-credit',clean(parent.sourceUrl),
        '--library-parent-id',id,'--library-source-sha256',declaredHash,
        '--style-json',JSON.stringify({sourceStyleFamily:style}),
        ...(recipe?['--reconstruct-json',JSON.stringify(recipe)]:[])];
      execFileSync(blender,args,{cwd:root,stdio:'pipe',timeout:240000,maxBuffer:4*1024*1024});
      stagedOutput=staging;
    }catch(error){
      if(fs.existsSync(staging))fs.rmSync(staging,{recursive:true,force:true});
      throw error;
    }
  }
  try{
    const candidateOutput=stagedOutput||output;
    const evidence=readJson(path.join(candidateOutput,'evidence.json'),{});
    const application=readJson(path.join(candidateOutput,'application.json'),{});
    const prior=evidence?.meshReconstruction;
    if(clean(application?.style?.sourceStyleFamily).toUpperCase()!==style
      ||Boolean(prior)!==Boolean(recipe)
      ||(recipe&&JSON.stringify({bodyPlan:prior?.bodyPlan,morph:prior?.morph,detail:prior?.detail})
        !==JSON.stringify({bodyPlan:recipe.bodyPlan,morph:recipe.morph||{},detail:recipe.detail||'KEEP'})))
      throw new Error('CC0_DERIVED_OUTPUT_RECIPE_CHANGED_KEEP_FOR_REVIEW');
    if(producedFiles.some(file=>!fs.existsSync(path.join(candidateOutput,file)))
      ||clean(evidence?.sourceMesh?.sourceSha256)!==declaredHash
      ||clean(evidence?.sourceMesh?.libraryParentAssetId)!==id
      ||evidence?.pbrMeshQa?.pass!==true
      ||Boolean(prior)!==Boolean(recipe)
      ||(recipe&&(prior?.meshStaticQaPass!==true||prior?.sourceGeometryActuallyChanged!==true))
      ||clean(evidence?.artifactHash)!==exactHash(path.join(candidateOutput,'asset.glb'))
      ||clean(evidence?.previewHash)!==exactHash(path.join(candidateOutput,'preview.png'))
      ||clean(application?.masterSha256)!==clean(evidence?.artifactHash))
      throw new Error('CC0_DERIVED_OUTPUT_STALE_KEEP_FOR_REVIEW');
    const relativeCandidate=path.relative(root,candidateOutput).replaceAll('\\','/');
    const assetHash=exactHash(path.join(candidateOutput,'asset.glb'));
    const masterHash=exactHash(path.join(candidateOutput,'master.glb'));
    const assetInspection=inspectVibeSourceGlb({repoRoot:root,source:{
      path:relativeCandidate+'/asset.glb',sourceHash:assetHash}});
    const masterInspection=inspectVibeSourceGlb({repoRoot:root,source:{
      path:relativeCandidate+'/master.glb',sourceHash:masterHash}});
    if(assetInspection.status!=='INSPECTED_RECONSTRUCTION_INPUT'
      ||masterInspection.status!=='INSPECTED_RECONSTRUCTION_INPUT'
      ||!/^[a-f0-9]{64}$/.test(clean(assetInspection.inventory?.visibleGeometrySha256))
      ||assetInspection.inventory.visibleGeometrySha256!==masterInspection.inventory?.visibleGeometrySha256)
      throw new Error('CC0_DERIVED_GLB_STATIC_QA_FAILED');
    if(recipe){
      const originalInspection=inspectVibeSourceGlb({repoRoot:root,source:{
        path:sourcePath,sourceHash:declaredHash}});
      if(originalInspection.status!=='INSPECTED_RECONSTRUCTION_INPUT'
        ||originalInspection.inventory?.visibleGeometrySha256===assetInspection.inventory.visibleGeometrySha256)
        throw new Error('CC0_DERIVED_GEOMETRY_RECONSTRUCTION_NOT_OBSERVED');
    }
    if(stagedOutput){
      fs.renameSync(stagedOutput,output);
      stagedOutput=null;
      authored=true;
    }
  }finally{
    if(stagedOutput&&fs.existsSync(stagedOutput))
      fs.rmSync(stagedOutput,{recursive:true,force:true});
  }
  // [원장·실사용 추적] 원본·파생본은 건드리지 않고 기존 동기화 함수만 호출한다.
  const sync=synchronizeCompanyCommonAssetRegistry({repoRoot:root,persist:true,consumerGameIds:[game]});
  const entry=sync.registry.assets.find(asset=>clean(asset.id)===registeredId);
  if(!entry||clean(entry.parentSourceId)!==id
    ||entry.productionVerified===true||entry.verifiedCompanyReusable===true)
    throw new Error('CC0_DERIVATIVE_REGISTRATION_UNVERIFIED');
  // [기존 게임 바인딩 전달] 해시로 고정된 새 GLB만 기존 개발 워커에 전달한다.
  // 제작·원장 등록을 Roblox 네이티브 import, 소스 바인딩 또는 런타임 PASS로 오인하지 않는다.
  const artifactPath=derivedPath+'/asset.glb';
  const artifactSha256=exactHash(path.join(output,'asset.glb'));
  const catalog=readJson(path.join(root,'game-catalog.json'),{games:[]});
  const catalogGame=(catalog.games||[]).find(row=>clean(row.id||row.gameId)===game);
  const nativeGamePath=platform==='roblox'?clean(catalogGame?.robloxProjectPath||catalogGame?.canonical?.sources?.roblox?.projectPath):
    platform==='unity'?clean(catalogGame?.unityProjectPath||catalogGame?.canonical?.sources?.unity?.projectPath):null;
  return Object.freeze({assetId:entry.id,sourcePath,sourceHash:declaredHash,
    output:derivedPath,sourceAssetId:id,variantFingerprint:fingerprint,acquired,authored,registered:true,
    artifactPath,artifactSha256,sourceBoundConsumerGameIds:entry.sourceBoundConsumerGameIds||[],
    nativeApplication:Object.freeze({gameId:game,platform:platform.toUpperCase(),nativeGamePath:nativeGamePath||null,
      masterGlbPath:derivedPath+'/master.glb',assetGlbPath:artifactPath,artifactSha256,
      previewPath:derivedPath+'/preview.png',applicationPath:derivedPath+'/application.json',
      sourceRevision:null,candidateRevision:null,
      stage:'EXISTING_GAME_SOURCE_BINDING_AND_NATIVE_RUNTIME_QA_REQUIRED',
      sourceMutationPerformed:false,nativeImportVerified:false,runtimeVerified:false,
      gameplayAndSaveMutationAllowed:false}),
    runtimeVerified:false,productionVerified:false,gameAutoApplied:false,
    nextAction:'EXISTING_GAME_SOURCE_WORKER_NATIVE_IMPORT_BIND_THEN_RUNTIME_VISUAL_MOBILE_QA'});
}

if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
  const args=Object.fromEntries(process.argv.slice(2).filter(x=>x.startsWith('--')&&x.includes('=')).map(x=>{const [k,...v]=x.slice(2).split('=');return[k,v.join('=')]}));
  const repoRoot=clean(args.root)||process.cwd();
  if(args['produce-cc0']){
    produceRegisteredCc0Asset({repoRoot,assetId:args['produce-cc0'],
      gameId:args.game,target:args.target||'web',role:args.role||'creature',
      blender:clean(args.blender)||'blender',
      styleFamily:clean(args.style)||'STYLIZED_FANTASY',
      reconstruction:args.reconstruct?JSON.parse(args.reconstruct):null}).then(result=>console.log(JSON.stringify(result,null,2)))
      .catch(error=>{console.error('CC0_PRODUCTION_FAILED='+clean(error?.message));process.exitCode=1;});
  }else{
  const task={gameId:clean(args.game),goal:clean(args.goal),target:clean(args.target)||'web'};
  const result=buildVibeAssetProductionPlan({task,target:task.target,repoRoot});
  console.log(JSON.stringify({registrySync:result.registrySync,plan:result},null,2));
  }
}

).test(key)
          ||Object.hasOwn(registered.assets,key)||requirements.has(key))return;
        const role=key.split('/')[1];
        const consumer=mareRoot+'/src/ReplicatedStorage/Shared/'+(kind==='Town'?'PortScene':kind==='Terrain'?'FieldScene':'NavalBattle')+'.luau';
        if(!fs.existsSync(path.join(repoRoot,consumer)))return;
        requirements.set(key,{family:kind==='Town'?'BUILDING':'ENVIRONMENT',role,assetRole:role,
          source:'CURRENT_MARE_SCENE_SOURCE_PRACTICE',sourcePath:consumer,sourceConsumer:consumer,
          targetAssetKey:key,required:true,licenseRequirement:'CC0-1.0',
          preferredAcquisition:'VERIFIED_EXISTING_OR_CC0_BEFORE_AUTHORING',
          matchRule:'EXACT_REGIONAL_ROLE_AND_HISTORICAL_FIT',
          regionalAdaptationRequired:true,sourceWrite:false,assetProductionLane:'ASSET_DEVELOPMENT',
          runtimeVerified:false,registrationApproved:false,autoReplaceWithoutRuntimeReview:false});
      };
      if(audit?.portImplementation?.state==='BRIEF_SOURCE_COVERAGE_ONLY')
        for(const port of audit.portImplementation.ports||[])for(const row of port.nextMissing||[]){
          if(/^[a-z0-9_]+$/.test(port.portId||'')&&String(row.assetKey||'').startsWith('Town/'+port.portId+'_'))
            addScene(row.assetKey,'Town');
        }
      if(audit?.battleImplementation?.state==='BRIEF_SOURCE_COVERAGE_ONLY'){
        for(const sea of audit.battleImplementation.seas||[])for(const row of Object.values(sea.layers||{}))
          if(row?.state==='MISSING_ORIGINAL')addScene(row.assetKey,'Naval');
        for(const row of audit.battleImplementation.sites||[])
          if(row?.state==='MISSING_ORIGINAL')addScene(row.assetKey,'Terrain');
      }
      // 이미 보관된 지역 가공 부품도 정확한 대상 및 실제 원본 해시를 확인한 뒤 제작 우선순위에 포함한다.
      const safety=readJson(path.join(repoRoot,'company-learning/platform-release-roadmap.json'),null)?.livingMotionVisualQualityContract?.assetAdaptation?.contentSafety;
      const blockedHashes=new Set((safety?.blockedAssets||[]).flatMap(row=>row.sha256||[]));
      const blockedPaths=new Set((safety?.blockedAssets||[]).flatMap(row=>row.sourcePaths||[]));
      for(const row of safety?.enabled===true&&Array.isArray(safety.blockedAssets)?audit?.sceneCandidates||[]:[]){
        const kind=row.sceneKind,key=kind+'/'+row.name;
        if(!['Town','Naval','Terrain'].includes(kind)||!/^[a-z0-9_-]+$/.test(row.name||'')
          ||row.regionalAdaptationRequired!==true||row.registrationApproved!==false
          ||row.state!=='HELD_SCENE_SOURCE_VISUAL_REVIEW_PENDING'||row.license!=='CC0-1.0'
          ||JSON.stringify(row.targets)!==JSON.stringify([key])
          ||row.source!==mareRoot+'/assets/inbox-hold/'+kind+'/gobkit-free-'+row.name+'.glb'
          ||!/^[a-f0-9]{64}$/.test(row.sourceSha256||'')||!Number.isSafeInteger(row.bytes)||row.bytes<28||row.bytes>5000000
          ||blockedHashes.has(row.sourceSha256)||blockedPaths.has(row.source)||blockedPaths.has(row.source+'.license.json')
          ||['VISUAL_CONTENT_BLOCKED','VISUAL_IDENTITY_REPAIR_REQUIRED'].includes(row.sourceVisualObservation?.state))continue;
        const full=path.resolve(repoRoot,row.source);
        try{
          const stat=fs.lstatSync(full);
          if(!stat.isFile()||stat.size!==row.bytes||!fs.realpathSync(full).startsWith(fs.realpathSync(repoRoot)+path.sep)
            ||sharedArchiveSha256(full,stat)!==row.sourceSha256)continue;
          // 실제 원본은 정식 등록기와 기존 시각·권리 검수를 다시 거쳐야 한다.
          addScene(key,kind);
          const req=requirements.get(key);
          if(req)req.heldSourceCandidate={path:row.source,sha256:row.sourceSha256,bytes:row.bytes,
            sourceOnly:true,license:'CC0-1.0',registrationApproved:false,runtimeVerified:false};
        }catch{}
      }
      const priority=new Set(audit?.studioSourcePriority?.missingAssetKeys||audit?.lastPreviewRun?.studioSourcePriority?.missingAssetKeys||[]);
      const ranked=[...requirements.values()].sort((a,b)=>Number(priority.has(b.targetAssetKey))-Number(priority.has(a.targetAssetKey))
        ||Number(Boolean(b.heldSourceCandidate))-Number(Boolean(a.heldSourceCandidate)));
      // 세 분야가 한꺼번에 폭증하지 않도록 기존 교역품 인계와 같은 4건 상한을 지킨다.
      const selected=[];
      for(const kind of ['Town','Naval','Terrain']){
        const row=ranked.find(item=>item.targetAssetKey.startsWith(kind+'/'));
        if(row)selected.push(row);
      }
      for(const row of ranked)if(selected.length<4&&!selected.includes(row))selected.push(row);
      mareSceneSourceRequirements.push(...selected);
    }
    const rows=Array.isArray(practice?.goods)?practice.goods:[];
    const stats=practice?.stats||{};
    const coverage=Number(stats.registeredSourceChecked||0)+Number(stats.missingExactModel||0)
      +Number(stats.unverified||0)+Number(stats.visualRestricted||0);
    if(Number(stats.targetCount)>=70&&rows.length===Number(stats.targetCount)
      &&coverage===rows.length&&practice?.authority==='EXISTING_MARE_ASSET_PIPELINE_PRACTICE_ONLY'){
      const missing=rows.filter(row=>row?.state==='MISSING_EXACT_MODEL'
        &&/^[a-z][a-z0-9_]{1,60}$/.test(clean(row?.id)));
      tradeGoods3DPractice=freeze({gameId,platform:'ROBLOX',targetCount:rows.length,
        sourceChecked:Number(stats.registeredSourceChecked||0),
        missingCount:missing.length,visualRestricted:Number(stats.visualRestricted||0),
        runtimeVerified:false,autoReplaceWithoutRuntimeReview:false,
        nextExistingAssetTasks:freezeList(missing.slice(0,4).map(row=>clean(row.id)))});
      for(const row of missing.slice(0,4))tradeGoodsSourceRequirements.push({
        family:'PROP',role:clean(row.id),assetRole:clean(row.id),
        source:'CURRENT_MARE_TRADE_GOODS_3D_PRACTICE',
        sourcePath:'roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Ports.luau',
        sourceConsumer:'roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau',
        required:true,licenseRequirement:'CC0-1.0',
        preferredAcquisition:'VERIFIED_EXISTING_OR_CC0_BEFORE_AUTHORING',
        matchRule:'EXACT_TRADE_GOOD_ONLY',runtimeVerified:false,
        sourceWrite:false,assetProductionLane:'ASSET_DEVELOPMENT'
      });
    }
  }
  const explicitRequirements=Array.isArray(task.assetRequirements)?task.assetRequirements:[];
  const explicitKeys=new Set(explicitRequirements.map(row=>clean(row?.family).toUpperCase()+':'+clean(row?.role).toLowerCase().replace(/[\s-]+/g,'_')));
  const flowAssetRequirements=normalizeFlowAssetRequirements([
    ...explicitRequirements,
    ...sourceActorRequirements.filter(row=>!explicitKeys.has(row.family+':'+row.role)),
    ...tradeGoodsSourceRequirements.filter(row=>!explicitKeys.has(row.family+':'+row.role))
  ]);
  const currentDemandFamilies=requiredAssetFamilies({request,requirements:flowAssetRequirements});
  const manifestBase=manifest||readJson(path.join(repoRoot,'assets','asset-manifest.json'),{version:0,assets:[]});
  // [공용 에셋 자동 성장] 기존 원본 매니페스트에 새 검증 원본이 추가되면
  // Vibe의 다음 기존 ASSET_DEVELOPMENT 회차에서 자동 발견한다. 별도 큐/새 파이프라인은 만들지 않는다.
  const sharedOriginalArchives=[];
  const scannedSourceHashes=new Set();
  for(const catalogPath of manifestBase?.sharedOriginalArchives?.canonicalArchiveManifests||[]){
    const relativeCatalog=clean(catalogPath).replaceAll('\\','/');
    if(!/^assets\/external\/simple-rpg\/(?:[a-zA-Z0-9_-]+\/)*manifest\.json$/.test(relativeCatalog))continue;
    const sourceCatalog=readJson(path.join(repoRoot,relativeCatalog),null);
    if(!sourceCatalog||!Array.isArray(sourceCatalog.packs)||sourceCatalog.sourceOnly!==true)continue;
    const folder=relativeCatalog.slice(0,relativeCatalog.lastIndexOf('/')+1);
    for(const pack of sourceCatalog.packs){
      const file=clean(pack.file||pack.filename);
      const sha256=clean(pack.sha256).toLowerCase();
      if(!/^[a-zA-Z0-9_.-]+\.(?:zip|blend|7z|tar\.gz|glb|gltf|fbx|obj|mp3|ogg|wav|flac|aac|m4a|png|jpg|jpeg|webp|svg|gif)$/.test(file)||file.includes('..'))continue;
      if(!/^[0-9a-f]{64}$/.test(sha256)||scannedSourceHashes.has(sha256))continue;
      const license=clean(pack.licenseDeclared||pack.license||sourceCatalog.license).toUpperCase();
      if(!['CC0','CC0-1.0'].includes(license)||pack.gameApplied===true)continue;
      const sourceUrl=clean(pack.sourceUrl||pack.originalUrl||pack.sourcePage);
      const licenseEvidenceUrl=clean(pack.licenseSourceUrl||pack.licenseEvidence||pack.sourcePage||pack.sourceUrl);
      if(!sourceUrl||!licenseEvidenceUrl)continue;
      const bytes=Number(pack.bytes||pack.archiveBytes);
      if(!Number.isSafeInteger(bytes)||bytes<512)continue;
      scannedSourceHashes.add(sha256);
      sharedOriginalArchives.push({
        file,sourcePath:folder+file,sha256,bytes,sourceUrl,licenseEvidenceUrl,
        licenseDeclared:'CC0-1.0',sourceOnly:true,gameApplied:false,
        role:clean(pack.priority||pack.category||pack.assetKind)||'general'
      });
    }
  }
  // Auto-discover every registered 3D actor original during the existing F0-F9
  // asset planning pass. Keep source-only candidates separate from runtime assets.
  const actorOriginalSources=[];
  const actorIndex=readJson(path.join(repoRoot,'assets/roblox/actors/manifest.json'),null)?.sourceLibraryIndex;
  for(const row of Array.isArray(actorIndex?.source3dAssets)?actorIndex.source3dAssets:[]){
    const sourcePath=clean(row?.sourcePath).replaceAll('\\','/');
    const sha256=clean(row?.sourceSha256).toLowerCase();
    if(!/^assets\/roblox\/actors\/sources\/[a-z0-9-]+\/[a-zA-Z0-9_.\/-]+\.(?:fbx|glb)$/i.test(sourcePath)
      ||sourcePath.split('/').includes('..')||!/^[0-9a-f]{64}$/.test(sha256)
      ||!/^[0-9a-f]{40}$/i.test(clean(row?.repositoryGitBlobSha)))continue;
    if(!['CHARACTER','CREATURE','PROP'].includes(clean(row?.category).toUpperCase())
      ||clean(row?.license)!=='CC0-1.0'||row?.gameApplied!==false||row?.gameRuntimeVerified!==false
      ||!/^https:\/\//.test(clean(row?.licenseEvidenceUrl)))continue;
    actorOriginalSources.push(freeze({
      file:path.basename(sourcePath),sourcePath,sha256,
      sourceUrl:clean(row.licenseEvidenceUrl),licenseEvidenceUrl:clean(row.licenseEvidenceUrl),
      licenseDeclared:'CC0-1.0',sourceOnly:true,gameApplied:false,
      family:clean(row.category).toUpperCase(),roles:freezeList(row.roles),
      displayName:clean(row.displayName),sourceModelId:clean(row.id),
      sourceFormat:clean(row.sourceFormat),repositoryGitBlobSha:clean(row.repositoryGitBlobSha),
      sourceType:'ROBLOX_ACTOR_3D'
    }));
  }
  const currentGameId=clean(task.gameId);
  const persistedCompanyRegistry=readJson(path.join(repoRoot,'company-asset-library.json'),{version:0,assets:[],externalSources:[]});
  const librarySync=synchronizeCompanyCommonAssetRegistry({
    repoRoot,
    registry:persistedCompanyRegistry,
    persist:!process.env.NODE_TEST_CONTEXT&&process.env.VIBE_ASSET_LIBRARY_NO_PERSIST!=='1',
    consumerGameIds:currentGameId?[currentGameId]:null
  });
  const companyRegistry=librarySync.registry;
  // 선택 identity는 실제 저장된 snapshot만 사용한다. dry-run 동기화 결과가 canonical version/hash를 선행하지 못한다.
  const selectionRegistry=librarySync.changed&&!librarySync.persisted?persistedCompanyRegistry:companyRegistry;
  const libraryAutomation=companyRegistry?.internalAssetLibraryAutomation||{};
  const executionLibraryPlan=librarySync.executionAutomationPlan||librarySync.automationPlan;
  const persistedWorklistFresh=
    Number(libraryAutomation.lastCatalogSynchronizedVersion)===Number(companyRegistry?.version)
    &&Number(libraryAutomation.version)===INTERNAL_ASSET_LIBRARY_AUTOMATION_CONTRACT.version
    &&libraryAutomation.maintenance?.inventoryFingerprint===executionLibraryPlan.maintenance.inventoryFingerprint
    &&libraryAutomation.maintenance?.qualityFingerprint===executionLibraryPlan.maintenance.qualityFingerprint
    &&Array.isArray(libraryAutomation.nextVolumeActions);
  const referenceVolumeActions=persistedWorklistFresh&&libraryAutomation.nextVolumeActions.length
    ?libraryAutomation.nextVolumeActions
    :(executionLibraryPlan.nextVolumeActions||[]);
  const activeNextVolumeActions=referenceVolumeActions.filter(row=>
    assetDomainFamilies(row?.domain).some(family=>currentDemandFamilies.includes(family))
  );
  const activeQualityActions=(executionLibraryPlan.nextQualityActions||[]).filter(row=>
    Number(row?.consumerPriority||0)>0
    &&(!currentGameId||(row?.consumerGameIds||[]).map(clean).includes(currentGameId))
  );
  const currentExecutionPhase=activeQualityActions.length?'QUALITY_UP_1000':activeNextVolumeActions.length?'VOLUME_UP':'HOLD';
  const internalLibraryEvolution=freeze({
    phase:currentExecutionPhase,
    volumeReady:executionLibraryPlan.volumeReady===true,
    qualityTarget:Number(executionLibraryPlan.qualityTarget||libraryAutomation.qualityTarget||1000),
    volumeBlockingDomains:freezeList((executionLibraryPlan.volumeBlockingDomains||[]).map(row=>row?.domain).filter(Boolean)),
    uiBlockingSubsystems:freezeList((executionLibraryPlan.uiBlockingSubsystems||[]).map(row=>row?.subsystem).filter(Boolean)),
    referenceBreadthProfiles:freezeList(Object.keys(INTERNAL_ASSET_REFERENCE_BREADTH_PROFILES)),
    progressionComplexityProfiles:freezeList(Object.keys(INTERNAL_PROGRESSION_COMPLEXITY_PROFILES)),
    nextVolumeActions:freezeList(activeNextVolumeActions),
    activeNextVolumeAction:activeNextVolumeActions[0]||null,
    nextQualityActions:freezeList(activeQualityActions),
    referenceVolumeActionCount:referenceVolumeActions.length,
    heldReferenceVolumeActionCount:Math.max(0,referenceVolumeActions.length-activeNextVolumeActions.length),
    volumeTargetsAdvisoryOnly:true,
    safeWorkShortageMayLeaveSlotsIdle:true,
    decisionVocabulary:ASSET_SUPPLY_DECISIONS,
    worklistSource:persistedWorklistFresh&&libraryAutomation.nextVolumeActions.length?'COMPANY_ASSET_LIBRARY_PERSISTED':'CURRENT_EXECUTION_RECOMPUTED',
    consumePersistedNextVolumeActionsFirst:true,
    persistentWorklistField:clean(executionLibraryPlan.persistentWorklistField||libraryAutomation.persistentWorklistField)||'internalAssetLibraryAutomation.nextVolumeActions',
    reuseResolutionOrder:freezeList(executionLibraryPlan.reuseResolutionOrder||libraryAutomation.reuseResolutionOrder||['REUSE_EXISTING','DERIVE_VARIANT','RECOMBINE_EXISTING','LICENSE_VERIFIED_FREE_SOURCE_ADAPT','NEW_AUTHORING']),
    freeOriginalVolumePolicy:freeze({...libraryAutomation.freeOriginalVolumePolicy,...executionLibraryPlan.freeOriginalVolumePolicy}),
    eligibleFreeSourceCount:Number(executionLibraryPlan.eligibleFreeSourceCount||0),
    freeSourceCandidatePools:freeze({...((executionLibraryPlan.freeSourceCandidatePools||libraryAutomation.freeSourceCandidatePools)||{})}),
    freeSourceCandidateLimitPerAction:Number(executionLibraryPlan.freeSourceCandidateLimitPerAction||libraryAutomation.freeSourceCandidateLimitPerAction||512),
    freeSourceCandidatePreviewLimitPerAction:Number(executionLibraryPlan.freeSourceCandidatePreviewLimitPerAction||libraryAutomation.freeSourceCandidatePreviewLimitPerAction||8),
    freeSourceCatalogSufficiencyCount:Number(executionLibraryPlan.freeSourceCatalogSufficiencyCount||libraryAutomation.freeSourceCatalogSufficiencyCount||12),
    freeSourceCatalogReady:executionLibraryPlan.freeSourceCatalogReady===true,
    freeSourceCatalogExpansionMode:clean(executionLibraryPlan.freeSourceCatalogExpansionMode||libraryAutomation.freeSourceCatalogExpansionMode)||'TARGETED_GAP_ONLY',
    primaryAttention:clean(executionLibraryPlan.primaryAttention||libraryAutomation.primaryAttention)||'TARGETED_SOURCE_GAP_AND_QUALITY',
    qualityUpPolicy:freeze({
      ...(libraryAutomation.qualityUpPolicy||{}),
      ...(executionLibraryPlan.qualityUpPolicy||{}),
      selection:clean(executionLibraryPlan.qualityUpPolicy?.selection||libraryAutomation.qualityUpPolicy?.selection)||'WEAKEST_INTERNAL_AUDIT_AXIS_FIRST',
      workingBandMin:Number(executionLibraryPlan.qualityUpPolicy?.workingBandMin||libraryAutomation.qualityUpPolicy?.workingBandMin||980),
      target:Number(executionLibraryPlan.qualityUpPolicy?.target||libraryAutomation.qualityUpPolicy?.target||1000),
      productionRuntimeVerificationSeparate:true
    }),
    autonomousOperatingContract:freeze({...libraryAutomation.autonomousOperatingContract,...executionLibraryPlan.autonomousOperatingContract}),
    autonomousMaintenanceContract:freeze({...libraryAutomation.autonomousMaintenanceContract,...executionLibraryPlan.autonomousMaintenanceContract}),
    maintenance:freeze({...libraryAutomation.maintenance,...executionLibraryPlan.maintenance}),
    studioVariationAxes:freeze({...libraryAutomation.studioVariationAxes,...executionLibraryPlan.studioVariationAxes}),
    autonomousNextAction:currentExecutionPhase==='QUALITY_UP_1000'
      ?freeze({action:'IMPROVE',phase:'QUALITY_UP_1000',item:activeQualityActions[0]||null})
      :currentExecutionPhase==='VOLUME_UP'
        ?freeze({action:'ADAPT',phase:'VOLUME_UP',item:activeNextVolumeActions[0]||null,existingAssetOnly:true,newAuthoringForbidden:true})
        :freeze({action:'HOLD',phase:'HOLD',reason:'NO_CURRENT_GAME_DEMAND_OR_SAFE_INDEPENDENT_WORK'}),
    autonomousContinuationRequired:true,
    ownerPresenceRequired:false,
    humanPresenceRequired:false,
    chatgptPresenceRequired:false,
    audioStudioBreadth:freeze({...libraryAutomation.audioStudioBreadth,...executionLibraryPlan.audioStudioBreadth}),
    audioRoleContractCount:Number(executionLibraryPlan.audioRoleContractCount||0),
    actualVerifiedAudioAssetCount:Number(executionLibraryPlan.actualVerifiedAudioAssetCount||0),
    audioRoleVolumeSeparateFromVerifiedFileCount:true,
    productionRuntimeVerificationSeparateFromInternalQuality:true,
    existingAssetDevelopmentLaneOnly:true,
    newWorkflow:false,
    newScheduler:false,
    newQueue:false,
    newPipeline:false,
    newWrapper:false,
    newShadowSystem:false
  });
  const currentCustomizationDocument=(selectionRegistry?.baseMaterialLibrary?.customization?.documents||[]).find(row=>row.gameId===clean(task.gameId))||null;
  // 게임별 컨셉: 공용 원형과 표면 변형 수는 스타일 종류 수가 아니다. 검증된 설계가 제작 입력이다.
  const verifiedDesign=task.buildUpDirective?.designContextMode==='APPROVED_OR_MINIMUM_DESIGN'
    ?task.buildUpDirective?.designImplementationContext||null:null;
  // 상세 설계 후보는 현재 원장과 다시 대조하며 자동 적용·QA 통과로 간주하지 않는다.
  const detailedAssetHandoff=verifiedDesign?.detailedAssetLibraryHandoff||null;
  // 연출 설계: 상위 계획의 일부 필드 때문에 상세 스타일·모션 입력을 잃지 않는다.
  const detailedPresentation=verifiedDesign?.detailedDesign?.presentation||{};
  const presentationPlan=verifiedDesign?.presentationPlan||{};
  const authoredPresentation={...detailedPresentation,...presentationPlan,
    styleBible:{...(detailedPresentation.styleBible||{}),...(presentationPlan.styleBible||{})}};
  const approvedStyleBible=authoredPresentation.styleBible||verifiedDesign?.artAudioDirection?.styleBible||{};
  const approvedStyleFamily=clean(approvedStyleBible.profileKey||authoredPresentation.styleFamily||verifiedDesign?.artAudioDirection?.styleFamily);
  const approvedStyleDescription=clean(verifiedDesign?.visualDirection);
  const gameConceptStyle=verifiedDesign?freeze({
    version:1,gameId:currentGameId,source:'LATEST_VERIFIED_GAME_DESIGN',
    designFingerprint:clean(task.buildUpDirective?.designFingerprint)||'sha256:'+crypto.createHash('sha256').update(JSON.stringify(verifiedDesign)).digest('hex'),
    conceptIdentity:clean(task.buildUpDirective?.gameIdentityAndNonNegotiables?.identity),basicGrammar:verifiedDesign.creativeGrammar||{},
    visualDirection:approvedStyleDescription,artAudioDirection:verifiedDesign.artAudioDirection||{},presentation:authoredPresentation,
    styleFamily:approvedStyleFamily||null,styleBible:approvedStyleBible,
    variationAxes:freezeList(['SILHOUETTE','PROPORTION','MATERIAL_RESPONSE','SURFACE_DETAIL','PALETTE','LIGHTING','MOTION_LANGUAGE','UI_LANGUAGE']),
    sourceMasterImmutable:true,gameSpecificNativeDerivativeRequired:true,colorOnlyDoesNotProveStyleFit:true,
    genericPresetMayNotOverrideGameConcept:true,materialVariantCountIsNotStyleCount:true,
    status:approvedStyleFamily?'APPROVED_STYLE_NATIVE_APPLICATION_REQUIRED':approvedStyleDescription?'AUTHORED_STYLE_TRANSLATION_REQUIRED':'STYLE_DETAIL_REQUIRED',
    sameGameSameBuildComparisonRequired:true,runtimeVerified:false
  }):null;
  const requestedSharedDocument=task.assetCustomization?.sharedDocument||(!task.assetCustomization?.recipes?.length?currentCustomizationDocument:null);
  const sharedCustomizationDocument=requestedSharedDocument&&(!currentGameId||requestedSharedDocument.gameId===currentGameId)
    &&(!approvedStyleFamily||requestedSharedDocument.styleBible?.profileKey===approvedStyleFamily)
    &&Object.entries(approvedStyleBible).every(([key,value])=>JSON.stringify(requestedSharedDocument.styleBible?.[key])===JSON.stringify(value))?requestedSharedDocument:null;
  if(sharedCustomizationDocument)task={...task,styleFamily:sharedCustomizationDocument.styleBible?.profileKey,styleBible:sharedCustomizationDocument.styleBible,concept:{...task.concept,styles:[{family:sharedCustomizationDocument.styleBible?.profileKey,weight:1}]},motionStyleModifiers:sharedCustomizationDocument.motionStyle?.modifiers};
  if(verifiedDesign&&(approvedStyleFamily||approvedStyleDescription)){
    const approvedConcept=inferRequestedConcept(approvedStyleFamily?{styleFamily:approvedStyleFamily}: {},approvedStyleDescription);
    task={...task,concept:{...task.concept,...approvedConcept},styleFamily:approvedStyleFamily||approvedConcept.styles?.[0]?.family,
      styleBible:{...approvedStyleBible,profileKey:approvedStyleFamily||approvedConcept.styles?.[0]?.family},gameConceptStyle};
    // 오래된 다른 스타일 공유 문서는 현재 게임의 네이티브 제작 결과를 덮지 못한다.
    if(requestedSharedDocument&&!sharedCustomizationDocument)task={...task,assetCustomization:{...task.assetCustomization,sharedDocument:undefined}};
  }
  const sameGameRobloxAssets=resolvedTarget==='roblox'?discoverExistingRobloxGameAssets({repoRoot,gameId:task.gameId}):[];
  const manifestWithSameGameAssets={...manifestBase,assets:[...(Array.isArray(manifestBase?.assets)?manifestBase.assets:[]),...sameGameRobloxAssets]};
  const manifestInput=mergeManifestWithCompanyLibrary(manifestWithSameGameAssets,selectionRegistry);
  const presetInput=presetCatalog||readJson(path.join(repoRoot,'assets','prototype-asset-presets.json'),{version:0,presets:[]});
  const characterCustomizationRequested=Boolean(task.characterCustomization||task.npcCustomization)||/(?:CHARACTER|NPC|AVATAR|CUSTOMI[ZS]|캐릭터|케릭터|커마|커스터마이징|NPC|주민|시민|동료)/i.test(request);
  const duelCombatRequested=/(?:duel|dueling|결투|대전|격투|맨손|무기.?전투|combat|fight|fighter|카타나|katana|검술|쌍검|대검|창술|boxing|복싱|kickboxing|킥복싱|muay|무에타이|karate|가라테|taekwondo|태권도|mma|레슬링|wrestling|judo|유도|jiu.?jitsu|주짓수)/i.test(request);
  const survivalWildlifeRequested=/(?:gravewood|그레이브우드|생존|survival|야생동물|동물|wildlife|animal|곰|bear|멧돼지|boar|사슴|deer|elk|엘크|moose|무스|bison|들소|wolf|늑대|fox|여우|rabbit|토끼|raccoon|너구리|squirrel|다람쥐|beaver|비버|badger|오소리|goat|염소|turkey|칠면조|crow|까마귀)/i.test(request);
  const requestedWildlifeSpecies=/멧돼지|boar/i.test(request)?'BOAR'
    :/사슴|deer/i.test(request)?'DEER'
    :/엘크|elk/i.test(request)?'ELK'
    :/무스|moose/i.test(request)?'MOOSE'
    :/들소|bison/i.test(request)?'BISON'
    :/늑대|wolf/i.test(request)?'WOLF'
    :/코요테|coyote/i.test(request)?'COYOTE'
    :/여우|fox/i.test(request)?'FOX'
    :/토끼|rabbit/i.test(request)?'RABBIT'
    :/너구리|raccoon/i.test(request)?'RACCOON'
    :/다람쥐|squirrel/i.test(request)?'SQUIRREL'
    :/비버|beaver/i.test(request)?'BEAVER'
    :/오소리|badger/i.test(request)?'BADGER'
    :/산양|mountain.?goat|염소|goat/i.test(request)?'MOUNTAIN_GOAT'
    :/칠면조|turkey/i.test(request)?'TURKEY'
    :/까마귀|crow/i.test(request)?'CROW'
    :/곰|bear/i.test(request)?'BEAR'
    :null;
  const requestedSurvivalTool=/도끼|axe/i.test(request)?'AXE'
    :/곡괭이|pickaxe/i.test(request)?'PICKAXE'
    :/망치|hammer/i.test(request)?'HAMMER'
    :/창|spear/i.test(request)?'SPEAR'
    :'NONE';
  const requestedWeaponFamily=/카타나|katana/i.test(request)?'KATANA'
    :/쌍검|dual.?blade/i.test(request)?'DUAL_BLADE'
    :/대검|great.?sword|two.?hand/i.test(request)?'TWO_HAND_SWORD'
    :/단검|dagger/i.test(request)?'DAGGER'
    :/창|spear/i.test(request)?'SPEAR'
    :/도끼|axe/i.test(request)?'AXE'
    :/망치|hammer/i.test(request)?'HAMMER'
    :/활|bow/i.test(request)?'BOW'
    :/총|firearm|gun/i.test(request)?'FIREARM'
    :/방패|shield/i.test(request)?'SHIELD_SWORD'
    :/지팡이|staff|wand/i.test(request)?'STAFF_OR_WAND'
    :/맨손|격투|boxing|복싱|kickboxing|킥복싱|muay|무에타이|karate|가라테|taekwondo|태권도|mma|레슬링|wrestling|judo|유도|jiu.?jitsu|주짓수/i.test(request)?'UNARMED'
    :/검|sword/i.test(request)?'ONE_HAND_SWORD'
    :null;
  const requestedMartialStyle=/복싱|boxing/i.test(request)?'BOXING'
    :/킥복싱|kickboxing/i.test(request)?'KICKBOXING'
    :/무에타이|muay/i.test(request)?'MUAY_THAI'
    :/가라테|karate/i.test(request)?'KARATE'
    :/태권도|taekwondo/i.test(request)?'TAEKWONDO'
    :/산타|sanda/i.test(request)?'SANDA'
    :/쿵푸|우슈|wushu|kung.?fu/i.test(request)?'WUSHU_KUNG_FU'
    :/레슬링|wrestling/i.test(request)?'WRESTLING'
    :/유도|judo/i.test(request)?'JUDO_THROWING'
    :/주짓수|jiu.?jitsu/i.test(request)?'JIU_JITSU_GRAPPLING'
    :/mma/i.test(request)?'MMA_HYBRID'
    :requestedWeaponFamily==='UNARMED'?'MMA_HYBRID':null;
  const requestedCombatRole=/피니셔|finisher/i.test(request)?'FINISHER'
    :/패링|parry|카운터|counter/i.test(request)?'PARRY_OR_COUNTER'
    :/회피|dodge|구르기|roll/i.test(request)?'DODGE'
    :/공중|aerial|jump.?attack/i.test(request)?'AERIAL_ATTACK'
    :/대시|돌진|gap.?closer|dash.?attack/i.test(request)?'GAP_CLOSER'
    :/강공|heavy.?attack/i.test(request)?'HEAVY_ATTACK'
    :/가드|guard|block/i.test(request)?'GUARD'
    :'LIGHT_COMBO';
  const requestedConcept=inferRequestedConcept(task,request);
  const explicitStyleExpressionOverrides={
    ...inferStyleExpressionOverridesFromText(request),
    ...(task.styleExpressionOverrides||task.styleExpression?.axes||{})
  };
  const assetLearningRequired=clean(executionLane).toLowerCase()==='asset-development'||['roblox','unity','web'].includes(resolvedTarget);
  const verifiedCommercialReuse=freezeList((verifiedLearning?.playbookReuse||[])
    .filter(row=>row?.verified===true&&clean(row?.authority)==='verified-task-playbook'&&clean(row?.id).startsWith('external-black-box-'))
    .map(row=>freeze({
      id:clean(row.id),
      project:clean(row.project)||null,
      sourceRevision:clean(row.sourceRevision)||null,
      score:Number(row.score||0),
      sourcePlaybooks:freezeList(row.sourcePlaybooks||[]),
      distilledApplicationPrinciples:freezeList((row.distilledApplicationPrinciples||[]).map(clean).filter(Boolean)),
      distilledAvoidancePrinciples:freezeList((row.distilledAvoidancePrinciples||[]).map(clean).filter(Boolean)),
      distilledLearningUseAllowed:freezeList((row.distilledLearningUseAllowed||[]).map(clean).filter(Boolean))
    }))
    .filter(row=>row.id));
  const exactKnowledgeIds=freezeList((verifiedLearning?.exactKnowledgeIds||[]).map(clean).filter(Boolean));
  const retrievedVerifiedExternalIds=freezeList([...new Set(exactKnowledgeIds
    .filter(id=>id.startsWith('PLAYBOOK_REUSE:external-black-box-'))
    .map(id=>id.slice('PLAYBOOK_REUSE:'.length))
    .filter(Boolean))]);
  const identityBoundVerifiedExternalIds=freezeList([...new Set(verifiedCommercialReuse.map(row=>row.id).filter(Boolean))]);
  const appliedVerifiedExternalIds=freezeList([...new Set(verifiedCommercialReuse
    .filter(row=>row.distilledApplicationPrinciples.length>0)
    .map(row=>row.id)
    .filter(Boolean))]);
  const matchedVerifiedExternalCount=retrievedVerifiedExternalIds.filter(id=>appliedVerifiedExternalIds.includes(id)).length;
  const fullRetrievedSetBound=!assetLearningRequired||(
    retrievedVerifiedExternalIds.length>0
    &&retrievedVerifiedExternalIds.length===appliedVerifiedExternalIds.length
    &&matchedVerifiedExternalCount===retrievedVerifiedExternalIds.length
  );
  const actualApplicationCoveragePct=!assetLearningRequired
    ?100
    :(retrievedVerifiedExternalIds.length>0?Math.floor((matchedVerifiedExternalCount/retrievedVerifiedExternalIds.length)*100):0);
  const commercialDistillation=freeze({
    required:assetLearningRequired,
    ready:!assetLearningRequired||(verifiedCommercialReuse.length>0&&fullRetrievedSetBound),
    verifiedExternalBlackBoxRequired:assetLearningRequired,
    allRetrievedVerifiedExternalApplied:fullRetrievedSetBound,
    retrievedVerifiedExternalTruncationForbidden:true,
    applicationOrder:'VERIFIED_EXTERNAL_LEARNING_FIRST_THEN_TRANSFORMATIVE_INTERNAL_ASSET_EVOLUTION',
    source:'vibe2-learning-runtime:company-learning/vibe3-task-playbooks.json',
    verifiedReuseCount:verifiedCommercialReuse.length,
    verifiedReuse:verifiedCommercialReuse,
    exactKnowledgeIds,
    retrievedVerifiedExternalIds,
    identityBoundVerifiedExternalIds,
    appliedVerifiedExternalIds,
    retrievedCount:retrievedVerifiedExternalIds.length,
    appliedCount:appliedVerifiedExternalIds.length,
    matchedCount:matchedVerifiedExternalCount,
    exactRetrievedSetBinding:fullRetrievedSetBound,
    applicationCoveragePct:actualApplicationCoveragePct,
    applicationMode:'TRANSFORMATIVE_INTERNAL_ASSET_EVOLUTION',
    mandatoryApplicationCoveragePct:100,
    internalAssetEvolutionRequired:true,
    applyAxes:freezeList([
      'MENU_FLOW_AND_INFORMATION_ARCHITECTURE',
      'UI_UX_LAYOUT_FEEDBACK_AND_TOUCH_READABILITY',
      'GRAPHICS_ART_DIRECTION_MATERIAL_LIGHTING_AND_COMPOSITION',
      'MOTION_ANIMATION_TRANSITIONS_IMPACT_AND_SECONDARY_MOTION',
      'ENVIRONMENT_WORLD_DENSITY_LANDMARK_AND_READABILITY',
      'VFX_CAMERA_AUDIO_VISUAL_FEEDBACK_LANGUAGE',
      'GAMEPLAY_SYSTEM_IMPLEMENTATION_WHEN_CAUSALLY_RELEVANT'
    ]),
    evolutionLoop:freezeList([
      'OBSERVE_VERIFIED_BLACK_BOX_BEHAVIOR',
      'DISTILL_REUSABLE_PRINCIPLES',
      'REAUTHOR_OR_RECOMPOSE_INTERNAL_ASSET',
      'BIND_TO_TARGET_GAME_AND_STYLE_LOCK',
      'RUNTIME_AND_MOBILE_QA',
      'PROMOTE_VERIFIED_COMPANY_REUSE_OR_REPAIR',
      'RETURN_VERIFIED_OUTCOME_TO_LEARNING'
    ]),
    rawCommercialAssetCopyForbidden:true,
    rawCommercialCodeCopyForbidden:true,
    distinctiveMenuSceneOrAnimationCloneForbidden:true,
    platformNativeReauthoringRequired:['roblox','unity'].includes(resolvedTarget),
    authorityExpanded:false
  });
  const referenceImages=Array.isArray(task.referenceImages)?task.referenceImages:Array.isArray(task.references?.images)?task.references.images:[];
  const referenceImageStudies=freezeList(referenceImages.map((row,index)=>{
    const request=createVibeReferenceImageStudyRequest({
      sourceId:row?.sourceId||row?.id||`reference-${index+1}`,
      sourceType:row?.sourceType||((task.imageToAsset||task.mapReconstruction)?'USER_PROVIDED_OR_OWNED_IMAGE':'ABSTRACTED_MULTI_REFERENCE_ANALYSIS'),
      imageRef:row?.imageRef||row?.path||row?.url||'',
      sourceHash:row?.sourceHash||'',
      rights:row?.rights||{},
      purpose:row?.purpose||(task.mapReconstruction?'MAP_RECONSTRUCTION':task.imageToAsset?'ASSET_CREATION':'MAP_STRUCTURE')
    });
    const observation=row?.observation?bindVibeReferenceImageObservation({
      request,observation:row.observation,verifiedAgainstSource:row.verifiedAgainstSource===true
    }):null;
    return freeze({
      request,
      observation,
      domainHint:row?.domain||row?.assetFamily||row?.family||row?.category||null,
      domainHints:freezeList(Array.isArray(row?.domains)?row.domains:Array.isArray(row?.categories)?row.categories:[])
    });
  }));
  const referenceStyleSuggestion=inferStyleExpressionOverridesFromText(
    referenceImageStudies.map(row=>[
      row?.observation?.features?.STYLE_LANGUAGE,
      row?.observation?.features?.MATERIAL_REGIONS,
      row?.observation?.features?.PALETTE,
      row?.observation?.features?.CONSTRUCTION_DETAILS
    ].filter(Boolean).join(' ')).join(' ')
  );
  const taskStyleExpression=resolveInternalAssetStyleExpressionProfile({
    styleFamily:requestedConcept.styles?.[0]?.family||task.styleFamily||task.style||'STYLIZED_FANTASY',
    styles:requestedConcept.styles||[],
    artTone:requestedConcept.artTone||[],
    overrides:{...referenceStyleSuggestion,...explicitStyleExpressionOverrides}
  });
  const referenceDrivenAssetIdeas=buildReferenceDrivenAssetIdeaWorklist({
    studies:referenceImageStudies,
    request,
    characterCustomizationRequested
  });
  const taskLocalReferenceVolumeActions=freezeList(referenceDrivenAssetIdeas.map((idea,index)=>{
    const domain=idea.domain==='PROP'?'WORLD_PROP':idea.domain;
    const poolKey=clean(domain).toUpperCase();
    const pooledCandidates=executionLibraryPlan.freeSourceCandidatePools?.[poolKey]
      ||libraryAutomation.freeSourceCandidatePools?.[poolKey]
      ||unique((executionLibraryPlan.nextVolumeActions||[])
        .filter(row=>clean(row?.domain).toUpperCase()===poolKey)
        .flatMap(row=>row?.freeSourceCandidateIds||[]));
    const freeSourceCandidateIds=unique(pooledCandidates).slice(0,Number(executionLibraryPlan.freeSourceCandidateLimitPerAction||libraryAutomation.freeSourceCandidateLimitPerAction||96));
    return freeze({
      kind:'REFERENCE_IMAGE_VOLUME',
      domain,
      ideaId:idea.ideaId,
      source:'REFERENCE_IMAGE_OBSERVATION',
      role:idea.customizationAxis||idea.referenceFeature||null,
      referenceSourceId:idea.referenceSourceId,
      referenceSourceHash:idea.referenceSourceHash,
      referenceImageRef:idea.referenceImageRef,
      referenceFeature:idea.referenceFeature,
      referenceFeatureSummary:idea.referenceFeatureSummary,
      customizationAxis:idea.customizationAxis,
      priority:Number(idea.priority||285),
      sourceBound:idea.sourceBound===true,
      verifiedAgainstSource:idea.verifiedAgainstSource===true,
      taskLocalOnly:true,
      persistToCentralWorklist:false,
      directCopyForbidden:true,
      sourceImagePersistentLearningForbidden:true,
      unseenGeometryAndMotionRemainCreativeProposals:true,
      productionVerified:false,
      freeSourceCandidateIds:freezeList(freeSourceCandidateIds),
      freeSourceAvailable:freeSourceCandidateIds.length>0,
      resolutionOrder:freezeList(executionLibraryPlan.reuseResolutionOrder||libraryAutomation.reuseResolutionOrder||['REUSE_EXISTING','DERIVE_VARIANT','RECOMBINE_EXISTING','LICENSE_VERIFIED_FREE_SOURCE_ADAPT','NEW_AUTHORING']),
      styleExpressionAdaptationRequired:true,
      styleExpressionAxisIds:freezeList(INTERNAL_ASSET_STYLE_EXPRESSION_DOMAIN_BINDINGS[domain]||[]),
      styleExpression:taskStyleExpression,
      referenceStyleSuggestion:freeze({...referenceStyleSuggestion}),
      conceptStyleLockWins:true,
      referenceWorklistOrder:index+1
    });
  }));
  const effectiveNextVolumeActions=freezeList(
    (activeNextVolumeActions.length>0||taskLocalReferenceVolumeActions.length>0)
      ?[
        ...taskLocalReferenceVolumeActions,
        ...activeNextVolumeActions.filter(row=>!referenceDrivenAssetIdeas.some(idea=>idea.ideaId===row?.ideaId))
      ].slice(0,Number(executionLibraryPlan.taskReferenceOverlayWorklistLimit||libraryAutomation.taskReferenceOverlayWorklistLimit||8192)).map((row,index)=>{
        const domain=clean(row?.domain).toUpperCase();
        return freeze({
          ...row,
          styleExpressionAdaptationRequired:true,
          styleExpressionAxisIds:freezeList(INTERNAL_ASSET_STYLE_EXPRESSION_DOMAIN_BINDINGS[domain]||row?.styleExpressionAxisIds||[]),
          styleExpression:taskStyleExpression,
          conceptStyleLockWins:true,
          worklistOrder:index+1
        });
      })
      :[]
  );
  // [검증·적용 전용] 바이브는 기존 실물 에셋을 재사용한다. 자동 신규 모델 제작을 예약하지 않는다.
  const applicableVolumeActions=effectiveNextVolumeActions.filter(row=>
    Number(row.internalReuseCandidateCount||0)>0||row.freeSourceAvailable===true
  );
  const primaryVolumeAction=applicableVolumeActions[0]||null;
  const primaryVolumeDecision=primaryVolumeAction?'ADAPT':'HOLD';
  // [지속 퀄리티업] 실측된 기존 에셋 개선이 있으면 새 자산 수량·참고 이미지 작업보다 우선한다.
  // 참고 이미지는 작업 오버레이에 보존하고, 별도 큐나 제작 루프는 만들지 않는다.
  const effectiveAutonomousNextAction=internalLibraryEvolution.nextQualityActions.length>0
    ?freeze({
      kind:'ASSET_SUPPLY_DECISION',
      action:'IMPROVE',
      phase:'QUALITY_UP_1000',
      selection:internalLibraryEvolution.qualityUpPolicy.selection,
      workingBandMin:internalLibraryEvolution.qualityUpPolicy.workingBandMin,
      target:internalLibraryEvolution.qualityUpPolicy.target,
      item:internalLibraryEvolution.nextQualityActions[0]||null,
      continueWithoutHuman:true
    })
    :primaryVolumeAction
      ?freeze({
        kind:'ASSET_SUPPLY_DECISION',
        action:primaryVolumeDecision,
        phase:'VOLUME_UP',
        item:primaryVolumeAction,
        continueAfterCompletion:true,
        continueWithoutHuman:true
      })
      :freeze({
        kind:'ASSET_SUPPLY_DECISION',
        action:'HOLD',
        phase:'HOLD',
        reason:'NO_CURRENT_GAME_DEMAND_OR_SAFE_INDEPENDENT_WORK',
        continueWithoutHuman:true
      });
  const effectiveInternalLibraryEvolution=freeze({
    ...internalLibraryEvolution,
    phase:effectiveAutonomousNextAction.phase,
    nextVolumeActions:freezeList(applicableVolumeActions),
    activeNextVolumeAction:primaryVolumeAction,
    activeDetailImprovement:effectiveAutonomousNextAction.phase==='QUALITY_UP_1000'
      ?internalLibraryEvolution.nextQualityActions[0]||null
      :internalLibraryEvolution.nextQualityActions.find(row=>row.assetId===primaryVolumeAction?.detailImprovementAssetId)||null,
    autonomousNextAction:effectiveAutonomousNextAction,
    worklistSource:taskLocalReferenceVolumeActions.length
      ?'TASK_REFERENCE_IMAGE_OVERLAY_ON_'+internalLibraryEvolution.worklistSource
      :internalLibraryEvolution.worklistSource,
    taskLocalReferenceActionCount:taskLocalReferenceVolumeActions.length,
    referenceImageObservationOverlay:taskLocalReferenceVolumeActions.length>0,
    referenceImageIdeasPersisted:false,
    rawReferenceImagePersisted:false,
    styleExpressionRequiredForAllDomains:true,
    styleExpression:taskStyleExpression,
    styleExpressionDomainBindings:freeze(INTERNAL_ASSET_STYLE_EXPRESSION_DOMAIN_BINDINGS),
    photoReferenceMaySuggestButNotOverrideConceptLock:true,
    volumeTargetsAdvisoryOnly:true,
    safeWorkShortageMayLeaveSlotsIdle:true,
    recommendedVolumeBlocksQuality:false,
    decisionVocabulary:ASSET_SUPPLY_DECISIONS
  });
  const npcCustomizationPopulation=characterCustomizationRequested?createVibeNpcCustomizationPopulation({
    count:Number(task.npcCustomization?.previewCount||task.characterCustomization?.npcPreviewCount||48),
    seed:clean(task.gameId||task.characterCustomization?.seed||'npc-population'),
    roles:Array.isArray(task.npcCustomization?.roles)?task.npcCustomization.roles:Array.isArray(task.npcRoles)?task.npcRoles:[],
    regions:Array.isArray(task.npcCustomization?.regions)?task.npcCustomization.regions:Array.isArray(task.regions)?task.regions:[],
    species:Array.isArray(task.npcCustomization?.species)?task.npcCustomization.species:Array.isArray(task.species)?task.species:[]
  }):null;
  const selector=planAssetApplication({
    prompt:request,
    manifest:manifestInput,
    presetCatalog:presetInput,
    rebuild:/FULL_WEB_GAME_REBUILD/i.test(request)
  });
  const decisions=freezeList((selector.binding||[]).map(binding=>decisionFor(selector,resolvedTarget,binding,manifestInput,{task,requestedConcept,repoRoot})));
  const highEnd=highEndVisualContract(repoRoot);
  const highEndActive=highEnd?.status==='ACTIVE_EXECUTABLE_CONTRACT';
  const modelRouting=buildAssetModelRouting({task,request,decisions,highEndActive});
  // 현재 라이브러리와 실제 게임 소비 관계를 한번 결정한 뒤 네이티브 파생 제작에도 동일하게 사용한다.
  const assetSupplySummary=buildAssetSupplyDecisionSummary({
    gameId:task.gameId,
    target:resolvedTarget,
    request,
    requirements:flowAssetRequirements,
    registry:librarySync.sourceConsumerRegistry||companyRegistry,
    sharedOriginalArchives,
    actorOriginalSources,
    repoRoot,
    executionPlan:{...executionLibraryPlan,nextQualityActions:activeQualityActions,nextVolumeActions:referenceVolumeActions},
    sourceConsumerSummary:librarySync.sourceConsumerSync
  });
  const handoffCandidates=detailedAssetHandoff?.platformSelection?.[clean(resolvedTarget).toUpperCase()]?.candidates||[];
  const currentAssetIds=new Set((librarySync.sourceConsumerRegistry?.assets||companyRegistry.assets||[]).map(row=>clean(row?.id)));
  const detailedAssetCandidateReview=freeze({
    source:'DETAILED_DESIGN_REVALIDATION',
    registrySha256:clean(detailedAssetHandoff?.registrySha256)||null,
    candidateCount:handoffCandidates.length,
    candidates:freezeList(handoffCandidates.map(row=>freeze({
      assetId:clean(row?.assetId),family:clean(row?.family),roleEvidence:row?.roleEvidence||null,
      replacesCandidateAssetId:clean(row?.replacesCandidateAssetId)||null,
      stillInCurrentRegistry:currentAssetIds.has(clean(row?.assetId)),
      selectionState:'GRAPHICS_PRODUCTION_REVIEW_REQUIRED',
      automaticReplacementAuthorized:false,
      nativeRuntimeQaRequired:true
    }))),
    sourceBindingVerified:false,runtimeVerified:false
  });
  // 외부 오픈소스 알고리즘과 DCC 도구는 현재 그래픽 제작 단계의 검증 대상 입력이다.
  // 기존 중앙 승인 범위/상세 게임 설계/공용 에셋 원장 기반이며 실행·다운로드·게임 수정은 하지 않는다.
  const currentRoadmap=readJson(path.join(repoRoot,'company-learning','platform-release-roadmap.json'),null);
  const externalCustomization=planVibeExternalCustomization({
    request,gameId:currentGameId,target:resolvedTarget,
    requirements:flowAssetRequirements,
    assets:selectionRegistry?.assets||[],
    styleBible:approvedStyleBible,
    approvedDesign:verifiedDesign,
    approvedDesignFingerprint:verifiedDesign?clean(task.buildUpDirective?.designFingerprint):'',
    ownerScope:currentRoadmap?.ownerActiveDevelopmentScope20261009||null,
    sourceRevision:clean(task.sourceRevision||process.env.VIBE2_BASE_MAIN_SHA||process.env.GITHUB_SHA),
    sourceRoot:clean(task.sourceRoot||task.ownerSourceRoot||task.projectPath),
    executionSurface:clean(task.executionSurface||task.selectedExecutionSurface),
    unityWebDevelopment:task.unityWebDevelopment===true
  });
  const nativeAuthoringExecution=buildNativeAuthoringExecution({
    target:resolvedTarget,
    task,
    decisions,
    manifest:manifestInput,
    registry:selectionRegistry,
    assetSupplySummary,
    repoRoot,
    explicitRequestedTypes:selector.explicitRequestedTypes||[]
  });
  const companyLibrary=companyGraphicsLibraryContract(repoRoot);
  const companyLibraryActive=companyLibrary?.status==='ACTIVE_EXECUTABLE_CONTRACT';
  const directCount=decisions.filter(row=>row.directAuthoring.length>0).length;
  const reuseCount=decisions.filter(row=>row.reuseCandidates.length>0).length;
  const sameGameCount=decisions.filter(row=>row.sameGameCandidates.length>0).length;
  const companyCount=decisions.filter(row=>row.companyCandidates.length>0).length;
  const repositoryCount=decisions.filter(row=>row.repositoryCandidates.length>0).length;
  const externalCount=decisions.filter(row=>row.externalCandidates.length>0).length;
  const bootstrapSets=(selectionRegistry?.motionBootstrap?.sets||[]).map(row=>createCreatureMotionSetProfile({...row,verificationState:selectionRegistry?.motionBootstrap?.productionVerified===true?'VERIFIED_RUNTIME':'PREPARED_SEMANTIC'}));
  const motionAutoGapActive=companyLibrary?.autoMotionCoverageGapFill?.status==='ACTIVE_EXECUTABLE_CONTRACT';
  const requestUpper=request.toUpperCase();
  const universeContract=companyLibrary?.studioAssetUniverse||{};
  const universeActive=universeContract?.status==='ACTIVE_EXECUTABLE_CONTRACT';
  const familyRegex={
    CHARACTER:/CHARACTER|캐릭터|의상|복장|옷|갑옷|ARMOR|CLOTHING|HAIR|머리/i,
    CREATURE:/CREATURE|MONSTER|몬스터|몹|적|BOSS|보스|곤충|늑대|곰|거미|뱀|드래곤/i,
    BUILDING:/BUILDING|건물|집|마을|성|탑|신전|던전|실내|INTERIOR|ROOM/i,
    ENVIRONMENT:/ENVIRONMENT|배경|환경|숲|정글|사막|설원|눈|화산|늪|바이옴|BIOME/i,
    WEAPON:/WEAPON|무기|검|창|도끼|망치|활|총|지팡이/i,
    SKILL:/SKILL|스킬|마법|주문|CAST|PROJECTILE|BEAM|AOE/i,
    MATERIAL:/MATERIAL|재질|표면|금속|나무|돌|천|가죽/i,
    AUDIO:/AUDIO|SOUND|BGM|음악|소리|효과음/i,
    VFX:/VFX|이펙트|파티클|폭발|피격효과/i,
    UI:/UI|HUD|인벤토리|아이콘|버튼|맵/i,
    MOTION:/MOTION|ANIMATION|모션|동작|애니메이션/i,
    PROP:/PROP|소품|가구|상자|배럴|장식|작업대/i
  };
  const activeDemand=Object.fromEntries(Object.entries(DEFAULT_COVERAGE_BASELINES).map(([family,subs])=>[
    family,Object.fromEntries(Object.keys(subs).map(sub=>[sub,familyRegex[family]?.test(request)?1:0]))
  ]));
  const qualityEvidenceAxes=new Map();
  const selectionAssets=(selectionRegistry?.assets||[]).map(asset=>{
    const evidenceRef=clean(asset?.internalAuditEvidenceRef).replace(/^\//,'');
    if(!evidenceRef||!evidenceRef.startsWith('assets/')||evidenceRef.split('/').includes('..')||!evidenceRef.endsWith('.json'))return asset;
    if(!qualityEvidenceAxes.has(evidenceRef)){
      const evidence=readJson(path.join(repoRoot,evidenceRef),{});
      const axes=evidence?.sourceAudit?.axes;
      qualityEvidenceAxes.set(evidenceRef,axes&&typeof axes==='object'&&!Array.isArray(axes)?axes:null);
    }
    const axes=qualityEvidenceAxes.get(evidenceRef);
    return axes?{...asset,internalAuditEvidence:{...(asset?.internalAuditEvidence||{}),...axes},internalAuditEvidenceResolved:true}:asset;
  });
  const universeRepositoryAssets=[
    ...selectionAssets.filter(row=>clean(row.status).toUpperCase()==='REPO_ASSET'),
    ...(manifestBase?.assets||[]).map(row=>({...row,family:inferUniverseFamily(row),subfamily:clean(row.subfamily||row.type||(row.types||[])[0]).toUpperCase(),status:'REPO_ASSET'}))
  ].filter(row=>clean(row.family||row.category));
  const universeSignals={};
  const externalReadyFamilies=new Set();
  for(const row of selectionRegistry?.externalSources||[]){
    if(!/LICENSE_VERIFIED/.test(clean(row?.status).toUpperCase())||row?.gameUseForbidden===true||row?.automaticAcquisitionWhenSelected===false
      ||!/^(?:CC0(?:-1\.0)?|CC0 1\.0 Universal)$/i.test(clean(row?.license)))continue;
    const categories=unique([row?.category,...(Array.isArray(row?.categories)?row.categories:[])]).map(value=>clean(value).toUpperCase());
    for(const category of categories)externalReadyFamilies.add(category);
    if(categories.some(category=>['ENVIRONMENT','PROP'].includes(category)))externalReadyFamilies.add('BUILDING');
    if(categories.some(category=>['VFX','ENVIRONMENT'].includes(category)))externalReadyFamilies.add('MATERIAL');
  }
  const verifiedReuseFamilies=new Set(selectionAssets
    .filter(row=>row.verifiedCompanyReusable===true)
    .map(row=>clean(row.category||row.family).toUpperCase())
    .filter(Boolean));
  for(const [family,subs] of Object.entries(DEFAULT_COVERAGE_BASELINES)){
    for(const subfamily of Object.keys(subs)){
      const key=family+':'+subfamily;
      universeSignals[key]={
        activeGameDemand:activeDemand[family]?.[subfamily]>0,
        gameConsumerCount:activeDemand[family]?.[subfamily]>0?1:0,
        playerVisibleFrequencyHigh:['CHARACTER','CREATURE','BUILDING','ENVIRONMENT','WEAPON','VFX','UI'].includes(family)&&activeDemand[family]?.[subfamily]>0,
        heroBossLandmark:/보스|BOSS|주인공|HERO|랜드마크|LANDMARK/i.test(request)&&['CHARACTER','CREATURE','BUILDING','ENVIRONMENT'].includes(family),
        externalSourceReady:externalReadyFamilies.has(family),
        verifiedReuseAvailable:verifiedReuseFamilies.has(family)
      };
    }
  }
  // 동적 연결: 같은 파일은 한 번만 읽고 현재 바이트 지문을 선택 스냅샷에 함께 묶는다.
  const sourceHashes=new Map();
  let repoRootReal='';
  try{repoRootReal=fs.realpathSync(repoRoot);}catch{}
  const sourceBoundAssets=selectionAssets.map(asset=>{
    const evidenceRef=clean(asset?.internalAuditEvidenceRef).replace(/^\//,'');
    const files=unique([
      ...(asset.sourceFiles?.length?asset.sourceFiles:[asset.path]),
      ...(evidenceRef&&evidenceRef.startsWith('assets/')&&evidenceRef.endsWith('.json')&&!evidenceRef.split('/').includes('..')?[evidenceRef]:[])
    ])
      .map(file=>file.replace(/^\//,''))
      .filter(file=>file.startsWith('assets/')&&!file.split('/').includes('..')).sort();
    for(const file of files){
      if(sourceHashes.has(file))continue;
      let hash=null;
      try{
        const real=fs.realpathSync(path.resolve(repoRoot,file));
        if(repoRootReal&&real.startsWith(repoRootReal+path.sep))hash=crypto.createHash('sha256').update(fs.readFileSync(real)).digest('hex');
      }catch{}
      sourceHashes.set(file,hash);
    }
    return {...asset,
      sourceFiles:freezeList(files),
      sourceContentFingerprint:files.length?crypto.createHash('sha256').update(JSON.stringify(files.map(file=>[file,sourceHashes.get(file)]))).digest('hex'):null,
      sourceFilesPresent:files.length?files.every(file=>sourceHashes.get(file)!==null):null,
      internalAuditEvidenceResolved:asset?.internalAuditEvidenceResolved===true
    };
  });
  const studioUniversePlan=universeActive?createStudioAssetUniversePlan({
    libraryVersion:Number(selectionRegistry?.version)||0,
    librarySnapshotId:'sha256:'+crypto.createHash('sha256').update(JSON.stringify({registry:selectionRegistry,sourceBoundAssets,repositoryAssets:universeRepositoryAssets})).digest('hex'),
    expectedSnapshotId:clean(task.expectedAssetLibrarySnapshotId),
    assets:sourceBoundAssets,
    repositoryAssets:universeRepositoryAssets,
    externalSources:selectionRegistry?.externalSources||[],
    activeDemand,
    signalsByKey:universeSignals,
    platform:resolvedTarget.toUpperCase(),
    styleFamily:clean(task.styleFamily||task.style)||requestedConcept.styles?.[0]?.family||'STYLIZED_FANTASY',
    concept:requestedConcept,
    gameId:clean(task.gameId),
    worldDna:task.worldDna||task.mapDna||{},
    languages:task.visualLanguages||{},
    requirements:flowAssetRequirements,
    usageByAsset:task.assetUsageById||{},
    futureGameDemands:Array.isArray(task.futureGameDemands)?task.futureGameDemands:[],
    usageEvents:Array.isArray(task.assetUsageEvents)?task.assetUsageEvents:[],
    baseMaterialFamilies:selectionRegistry?.baseMaterialLibrary?.families||{},
    baseMaterialUsageByAtom:task.baseMaterialUsageByAtom||{},
    styleBible:task.styleBible||{},
    customizationRecipes:Array.isArray(task.assetCustomization?.recipes)?task.assetCustomization.recipes:[],
    customizationContract:companyLibrary?.composableBaseMaterialLibrary?.customization||null,
    qualityEvidenceByAsset:task.assetQualityEvidenceById||{},
    heroAssetIds:Array.isArray(task.heroAssetIds)?task.heroAssetIds:[],
    familyOutputsByAsset:task.assetFamilyOutputsById||{}
  }):null;
  // [모든 게임 자산 자동 연결] 기존 BUILD_UP 선택/실소비자 증거를 한 작업 단위로 결합한다.
  // 현재 게임에 승인된 자산 요구만 처리하고, 이미 연결된 자산은 중복 제작하지 않는다.
  const actualGameConsumerIds=new Set((librarySync.sourceConsumerBindings||[])
    .filter(row=>row.gameId===currentGameId&&row.sourceBound===true)
    .map(row=>clean(row.assetId)));
  const automaticBindingTargets=(studioUniversePlan?.loadout?.selections||[])
    .filter(row=>row.required!==false)
    .map(row=>{
      const assetId=clean(row.assetId),sourceBound=Boolean(assetId&&actualGameConsumerIds.has(assetId));
      // 이름·장부 등록만으로 연결하지 않는다. 원본 파일 증거와 native 사용 적격성을 함께 검사한다.
      const sourceMaterialized=row.sourceFilesPresent===true&&Boolean((row.sourceFiles||[]).length)
        &&Boolean(clean(row.sourceContentFingerprint));
      const nativeSelectionReady=row.verified===true
        &&(row.directBindingReady===true||row.adaptationReady===true);
      const status=!assetId||row.unresolved===true?'AUTHORING_REQUIRED'
        :!sourceMaterialized?'SOURCE_ASSET_REQUIRED'
        :!nativeSelectionReady?'SOURCE_BINDING_PROVENANCE_REQUIRED'
        :sourceBound?'SOURCE_BOUND_RUNTIME_QA_REQUIRED'
        :'NATIVE_SOURCE_BINDING_REQUIRED';
      return freeze({
        requirementId:clean(row.requirementId)||null,assetId:assetId||null,
        family:clean(row.family),role:clean(row.role)||null,status,
        sourceBound,sourceFiles:freezeList(row.sourceFiles||[]),
        sourceHash:clean(row.sourceHash)||null,libraryVersion:Number(row.libraryVersion||0),
        sourceFilesPresent:row.sourceFilesPresent===true,
        sourceContentFingerprint:clean(row.sourceContentFingerprint)||null,
        verifiedLibraryCandidate:row.verified===true,nativeSelectionReady,
        nativeRuntimeVerified:false,
        repairOwner:status==='AUTHORING_REQUIRED'||status==='SOURCE_ASSET_REQUIRED'
          ?'EXISTING_ASSET_DEVELOPMENT':'EXISTING_GAME_SOURCE_WORKER',
        protectedGameplayAuthority:true
      });
    });
  // 상세 설계 후보는 기존 선택과 중복되지 않을 때만 기존 BUILD_UP 바인딩 대상으로 승격 검토한다.
  // 실소스·권리·플랫폼 QA가 없는 에셋의 자동 적용은 허용하지 않는다.
  const currentLibraryAssets=new Map((librarySync.sourceConsumerRegistry?.assets||companyRegistry.assets||[])
    .filter(row=>clean(row?.id)).map(row=>[clean(row.id),row]));
  // [직접 제작→게임 연결] 유효한 Blender 파생 메시를 기존 BUILD_UP 게임 워커에 전달한다.
  // PREPARED 자산은 회사 검증 원본이 아니므로 실제 네이티브 import/화면/모바일 QA 전에는 적용·승격 금지.
  const preparedNativeImportTargets=freezeList([...currentLibraryAssets.values()]
    .filter(asset=>clean(asset?.parentSourceId)
      &&(asset?.intendedConsumerGameIds||[]).includes(currentGameId)
      &&(asset?.preparedForPlatforms||[]).includes(resolvedTarget.toUpperCase())
      &&asset?.runtimeVerificationState==='STATIC_BLENDER_QA_PASS_NATIVE_RUNTIME_PENDING'
      &&asset?.productionVerified===false&&asset?.nativeRuntimeVerified===false
      &&/^[a-f0-9]{64}$/i.test(clean(asset?.artifactHash))
      &&/^[a-f0-9]{64}$/i.test(clean(asset?.masterGlbHash))
      &&clean(asset?.path).startsWith('assets/generated/'+resolvedTarget+'/'+currentGameId+'/')
      &&clean(asset?.evidenceRef)&&clean(asset?.applicationRef))
    .map(asset=>freeze({
      requirementId:null,assetId:clean(asset.id),family:clean(asset.family),
      role:clean(asset.role)||null,status:'NATIVE_IMPORT_AND_RUNTIME_QA_REQUIRED',
      sourceBound:actualGameConsumerIds.has(clean(asset.id)),
      sourceFiles:freezeList([clean(asset.path),clean(asset.masterGlb)]),
      sourceHash:clean(asset.sourceHash),artifactHash:clean(asset.artifactHash),
      masterGlbHash:clean(asset.masterGlbHash),
      sourceFilesPresent:true,sourceContentFingerprint:clean(asset.artifactHash),
      libraryVersion:Number(companyRegistry.version||0),
      verifiedLibraryCandidate:false,nativeSelectionReady:false,nativeRuntimeVerified:false,
      parentSourceId:clean(asset.parentSourceId),evidenceRef:clean(asset.evidenceRef),
      applicationRef:clean(asset.applicationRef),
      repairOwner:'EXISTING_GAME_SOURCE_WORKER',
      nativeAssetImportRequired:true,independentRuntimeVisualAndMobileQaRequired:true,
      protectedGameplayAuthority:true,automaticReplacementAuthorized:false
    })));
  const existingSelectionKeys=new Set([...automaticBindingTargets,...preparedNativeImportTargets].map(row=>clean(row.assetId)));
  const detailedBindingTargets=freezeList(detailedAssetCandidateReview.candidates
    .filter(row=>row.stillInCurrentRegistry&&row.assetId&&!existingSelectionKeys.has(row.assetId))
    .map(row=>{
      const asset=currentLibraryAssets.get(row.assetId);
      const sourceFiles=(Array.isArray(asset?.sourceFiles)?asset.sourceFiles:[])
        .map(file=>typeof file==='string'?file:file?.path).map(clean).filter(Boolean);
      const sourceBound=actualGameConsumerIds.has(row.assetId);
      const sourceBinding=(librarySync.sourceConsumerBindings||[]).find(binding=>
        binding.gameId===currentGameId&&clean(binding.assetId)===row.assetId&&binding.sourceBound===true);
      const currentMasterGlbHash=clean(asset?.masterGlbHash||asset?.masterGlbSha256||asset?.masterSourceHash)||null;
      const consumerAppliedMasterHash=clean(sourceBinding?.appliedMasterGlbHash)||null;
      const masterUpgradeProvenanceRequired=Boolean(sourceBound&&currentMasterGlbHash&&!consumerAppliedMasterHash);
      const masterUpgradeReviewRequired=Boolean(sourceBound&&currentMasterGlbHash&&consumerAppliedMasterHash
        &&consumerAppliedMasterHash!==currentMasterGlbHash);
      const compatible=assetSupplyCandidateAllowed(asset,resolvedTarget);
      const eligibleForNativeBinding=sourceFiles.length>0&&asset?.productionVerified===true&&asset?.rightsPass===true;
      const status=!compatible?'ASSET_REPAIR_REQUIRED'
        :masterUpgradeProvenanceRequired?'SOURCE_BINDING_PROVENANCE_REQUIRED'
        :masterUpgradeReviewRequired?(eligibleForNativeBinding?'NATIVE_SOURCE_BINDING_REQUIRED':'SOURCE_ASSET_REQUIRED')
        :sourceBound?'SOURCE_BOUND_RUNTIME_QA_REQUIRED'
        :eligibleForNativeBinding?'NATIVE_SOURCE_BINDING_REQUIRED':'SOURCE_ASSET_REQUIRED';
      return freeze({requirementId:null,assetId:row.assetId,family:row.family,
        role:clean(asset?.role||asset?.subfamily)||null,status,sourceBound,
        sourceFiles:freezeList(sourceFiles),sourceHash:clean(asset?.sourceHash)||null,
        libraryVersion:Number(companyRegistry.version||0),nativeRuntimeVerified:false,
        repairOwner:status==='NATIVE_SOURCE_BINDING_REQUIRED'||status==='SOURCE_BINDING_PROVENANCE_REQUIRED'
          ?'EXISTING_GAME_SOURCE_WORKER':'EXISTING_ASSET_DEVELOPMENT',
        protectedGameplayAuthority:true,detailedDesignCandidate:true,
        roleAndPlatformRevalidationRequired:true,automaticReplacementAuthorized:false,
        currentMasterGlbHash,consumerAppliedMasterHash,masterUpgradeReviewRequired,masterUpgradeProvenanceRequired,
        masterUpgradePolicy:'REVALIDATE_AND_REBIND_THROUGH_EXISTING_BUILD_UP_NO_ASSUMED_RUNTIME_PASS',
        replacesCandidateAssetId:row.replacesCandidateAssetId||null
      });
    }));
  // [자산 바인딩] 기존 선별 후보를 동일 BUILD_UP 목록에 먼저 편입하고,
  // 준비된 네이티브 자산은 중복 ID 없이 추가한다. 권리·원본·실게임 QA 권한은 유지.
  automaticBindingTargets.push(...detailedBindingTargets);
  automaticBindingTargets.push(...preparedNativeImportTargets.filter(row=>
    !automaticBindingTargets.some(existing=>existing.assetId===row.assetId)));
  const automaticAssetBindingWork=freeze({
    version:1,enabled:Boolean(currentGameId)&&['roblox','unity','web'].includes(resolvedTarget),
    trigger:'EVERY_EXISTING_BUILD_UP',gameId:currentGameId||null,target:resolvedTarget,
    sourceConsumerScanCompleted:librarySync.sourceConsumerSync?.scannedGameCount>0,
    actualSourceBoundCount:actualGameConsumerIds.size,
    selectedRequirementCount:automaticBindingTargets.length,
    pendingSourceBindingCount:automaticBindingTargets.filter(row=>row.status==='NATIVE_SOURCE_BINDING_REQUIRED').length,
    preparedNativeImportCount:automaticBindingTargets.filter(row=>row.status==='NATIVE_IMPORT_AND_RUNTIME_QA_REQUIRED').length,
    provenanceRequiredCount:automaticBindingTargets.filter(row=>row.status==='SOURCE_BINDING_PROVENANCE_REQUIRED').length,
    authoringRequiredCount:automaticBindingTargets.filter(row=>['AUTHORING_REQUIRED','SOURCE_ASSET_REQUIRED'].includes(row.status)).length,
    runtimeQaRequiredCount:automaticBindingTargets.filter(row=>row.status==='SOURCE_BOUND_RUNTIME_QA_REQUIRED').length,
    glbMasterUpgradeCount:automaticBindingTargets.filter(row=>row.masterUpgradeReviewRequired===true).length,
    glbAppliedVersionProvenanceRequiredCount:automaticBindingTargets.filter(row=>row.masterUpgradeProvenanceRequired===true).length,
    targets:freezeList(automaticBindingTargets),
    selectedRequirementsOnly:true,noParallelPipeline:true,noNewQueue:true,
    existingGraphicsProductionAndBuildUp:true,
    preserveGameRulesSaveAndNetwork:true,sourceOnlyCannotProveRuntime:true,
    verifiedRuntimeEvidenceRequiredBeforePositiveLearning:true
  });
  const robloxAssetSelectionProfile=resolvedTarget==='roblox'
    ?robloxCurrentAssetSelectionProfile({repoRoot,gameId:task.gameId})
    :Object.freeze({genre:'',subgenre:''});
  const baseMaterialLoadout=buildComposableBaseMaterialLoadout({
    companyRegistry:selectionRegistry,studioUniversePlan,decisions,gameId:clean(task.gameId),target:resolvedTarget,request,
    robloxProfile:robloxAssetSelectionProfile
  });
  const allGameDynamicLibraryBinding=buildAllGameDynamicLibraryBindingPlan({
    companyRegistry:selectionRegistry,target:resolvedTarget,gameId:task.gameId,baseMaterialLoadout
  });
  // 원형 교체는 기존 자동 바인딩 작업과 같은 라이브러리 스냅샷을 사용한다.
  // 후보 선택은 역할 적합성 검토용이며 다운로드·게시·실행 완료를 뜻하지 않는다.
  const optimization=task.buildUpDirective?.visualBuildUpDirective?.nativeOptimization;
  const brickRequested=/레고\s*재질|브릭\s*장난감|브릭\s*스타일|lego|brick[\s_-]*(?:toy|style|material)/i.test(request);
  const nativeOptimizationWork=resolvedTarget==='roblox'&&optimization?.enabled===true?freeze({
    ...optimization,
    materialStyle:brickRequested?'BRICK_TOY':'CURRENT_GAME_STYLE',
    brickRequestRecognized:brickRequested,
    materialApplication:brickRequested?'EXISTING_MESH_SURFACE_NO_EXTRA_PARTS':'SHARED_GAME_STYLE_MATERIALS',
    libraryVersion:allGameDynamicLibraryBinding.libraryVersion,
    libraryFingerprint:allGameDynamicLibraryBinding.fingerprint,
    repairOwner:'EXISTING_GAME_SOURCE_WORKER',
    sameBuildMobileMotionPhysicsQaRequired:true,runtimeVerified:false
  }):null;
  const familyAssetOptimization=buildVibeFamilyAssetOptimizationHandoff({
    gameId:currentGameId,target:resolvedTarget,
    automaticBindingWork:automaticAssetBindingWork,dynamicLibrary:allGameDynamicLibraryBinding
  });
  const primitiveReplacement=task.buildUpDirective?.visualBuildUpDirective?.primitiveReplacement;
  const primitiveReplacementWork=resolvedTarget==='roblox'&&primitiveReplacement?.enabled===true?freeze({
    ...primitiveReplacement,
    libraryVersion:allGameDynamicLibraryBinding.libraryVersion,
    libraryFingerprint:allGameDynamicLibraryBinding.fingerprint,
    familyCandidates:freeze(Object.fromEntries(Object.entries(allGameDynamicLibraryBinding.familyCandidates)
      .map(([family,rows])=>[family,freezeList(rows.filter(row=>row.cc0LightAdaptation?.sourceState==='DERIVATIVE_INPUT_CANDIDATE')
        .map(row=>freeze({assetId:row.assetId,path:row.path,sourceHash:row.sourceHash,applicationMode:row.applicationMode,role:row.role})))]))),
    nearestSimilarAssetAllowed:true,exactRoleOrStyleMatchRequired:false,
    rigAndPlatformCompatibilityRequired:true,
    repairOwner:'EXISTING_GAME_SOURCE_WORKER',
    missingAssetOwner:'EXISTING_ASSET_DEVELOPMENT',
    completion:'EXACT_BUILD_RUNTIME_QA_REQUIRED',runtimeVerified:false
  }):null;
  const motionStyle=deriveMotionStyleVariant({
    style:studioUniversePlan?.styleBible?.profileKey||requestedConcept.styles?.[0]?.family||'STYLIZED_FANTASY',
    styles:requestedConcept.styles,modifiers:task.motionStyleModifiers||{}
  });
  // 기존 GRAPHICS_PRODUCTION 플래너가 공용 계열·종족의 동작 원본을 장르별로 요청한다.
  // 게임별 판정/체력/쿨다운과 저장은 건드리지 않는다. 알 수 없는 장르는 자동으로 RPG로 바꾸지 않는다.
  const sharedMotionGenre=resolveCommonMotionGenre(
    task.commonMotionGenre||task.genre||task.gameplayGenre||task.designGenre
    ||task.gameplaySketch?.genre||task.flowArchitecture?.genre||robloxAssetSelectionProfile.genre
  );
  const sharedMotionGenreValid=Boolean(COMMON_GENRE_MOTION_CONTEXTS[sharedMotionGenre]);
  // 설계/역할/에셋 요구에서 실존하는 공용 원형만 선택한다. 미등록 역할을 임의 직업으로 포장하지 않는다.
  const careerInputs=[
    task.commonCareerId,
    ...(Array.isArray(task.commonCareerIds)?task.commonCareerIds:[]),
    ...(Array.isArray(task.characterCareerIds)?task.characterCareerIds:[]),
    ...(Array.isArray(task.playerClasses)?task.playerClasses:[]),
    ...(Array.isArray(task.npcRoles)?task.npcRoles:[]),
    ...flowAssetRequirements.filter(row=>row.family==='CHARACTER')
      .map(row=>row.careerId||row.classId||row.professionId||row.characterCareerId)
  ].filter(Boolean);
  const monsterInputs=[
    task.commonMonsterSpeciesId,
    ...(Array.isArray(task.commonMonsterSpeciesIds)?task.commonMonsterSpeciesIds:[]),
    ...(Array.isArray(task.monsterSpeciesIds)?task.monsterSpeciesIds:[]),
    ...(Array.isArray(task.enemySpecies)?task.enemySpecies:[]),
    ...(Array.isArray(task.monsters)?task.monsters:[]),
    ...(Array.isArray(task.species)?task.species:[]),
    ...flowAssetRequirements.filter(row=>row.family==='CREATURE')
      .map(row=>row.speciesId||row.monsterSpeciesId||row.creatureId)
  ].filter(Boolean);
  const careerIds=unique(careerInputs.map(value=>clean(typeof value==='object'
    ?value.careerId||value.classId||value.professionId||value.id||value.role
    :value).toUpperCase().replace(/[\\s-]+/g,'_')).filter(Boolean));
  const monsterIds=unique(monsterInputs.map(value=>clean(typeof value==='object'
    ?value.speciesId||value.monsterSpeciesId||value.creatureId||value.id||value.species
    :value).toUpperCase().replace(/[\\s-]+/g,'_')).filter(Boolean));
  const sharedMotionUnresolvedCareers=freezeList(careerIds.filter(id=>!COMMON_CAREER_MOTION_HIERARCHY[id]));
  const sharedMotionUnresolvedSpecies=freezeList(monsterIds.filter(id=>!COMMON_MONSTER_ACTION_SPECIES[id]));
  const sharedMotionCareers=freezeList(sharedMotionGenreValid?careerIds
    .filter(id=>COMMON_CAREER_MOTION_HIERARCHY[id])
    .map(id=>{
      const role=careerInputs.find(row=>row&&typeof row==='object'
        &&clean(row.careerId||row.classId||row.professionId||row.id||row.role).toUpperCase().replace(/[\\s-]+/g,'_')===id)||{};
      return createCommonCareerMotionLoadout({
        careerId:id,genre:sharedMotionGenre,platform:resolvedTarget.toUpperCase(),
        bodyPlan:role.bodyPlan||task.characterBodyPlan||task.bodyPlan||'HUMANOID',
        rigProfile:role.rigProfile||task.characterRigProfile||task.rigProfile||'HUMANOID',
        weaponFamily:role.weaponFamily||(careerIds.length===1?task.characterWeaponFamily||'':''),
        styleFamily:role.styleFamily||task.styleFamily||'STYLIZED_FANTASY'
      });
    }):[]);
  const sharedMotionMonsters=freezeList(sharedMotionGenreValid?monsterIds
    .filter(id=>COMMON_MONSTER_ACTION_SPECIES[id])
    .map(id=>{
      const role=monsterInputs.find(row=>row&&typeof row==='object'
        &&clean(row.speciesId||row.monsterSpeciesId||row.creatureId||row.id||row.species).toUpperCase().replace(/[\\s-]+/g,'_')===id)||{};
      return createCommonMonsterActionLoadout({
        speciesId:id,genre:sharedMotionGenre,platform:resolvedTarget.toUpperCase(),
        bodyPlan:role.bodyPlan||(monsterIds.length===1?task.monsterBodyPlan||'':''),
        rigProfile:role.rigProfile||(monsterIds.length===1?task.monsterRigProfile||'':''),
        styleFamily:role.styleFamily||task.styleFamily||'STYLIZED_FANTASY',
        tier:role.tier||role.motionTier||task.commonMonsterMotionTier||'NORMAL'
      });
    }):[]);
  const sharedMotionCareer=sharedMotionCareers[0]||null;
  const sharedMotionMonster=sharedMotionMonsters[0]||null;
  const sharedMotionRequestState=!careerIds.length&&!monsterIds.length?'NOT_REQUESTED'
    :!sharedMotionGenreValid?'GENRE_MAPPING_REQUIRED'
    :sharedMotionUnresolvedCareers.length||sharedMotionUnresolvedSpecies.length
      ?(sharedMotionCareers.length||sharedMotionMonsters.length?'PARTIAL_ARCHETYPE_GAP':'ARCHETYPE_SOURCE_GAP')
      :'PREPARED_SEMANTIC_RUNTIME_UNVERIFIED';

  const assetSynchronization=['unity','web'].includes(resolvedTarget)&&studioUniversePlan?.customization?synchronizeAssetCustomization({
    document:sharedCustomizationDocument,
    currentDocument:currentCustomizationDocument,
    baseRevision:task.assetCustomization?.baseRevision??0,
    gameId:clean(task.gameId),platform:resolvedTarget,
    assets:[...universeRepositoryAssets,...(selectionRegistry?.assets||[])],
    customization:studioUniversePlan.customization,styleBible:studioUniversePlan.styleBible,motionStyle,
    motionBindings:task.assetCustomization?.motionBindings||[]
  }):null;
  const motionAutoFillPlans=motionAutoGapActive?bootstrapSets.map(profile=>{
    const usage={
      activeGameConsumer:Boolean(profile.archetype&&requestUpper.includes(profile.archetype)),
      heroOrBoss:/BOSS/.test(profile.bodyPlan)||requestUpper.includes('BOSS')||requestUpper.includes('보스'),
      gameConsumerCount:Boolean(profile.archetype&&requestUpper.includes(profile.archetype))?1:0,
      playerVisibleFrequencyHigh:Boolean(profile.archetype&&requestUpper.includes(profile.archetype)),
      combatCritical:true,
      externalSourceReady:(selectionRegistry?.externalSources||[]).some(row=>clean(row.category).toUpperCase()==='MOTION'&&/LICENSE_VERIFIED/.test(clean(row.status).toUpperCase())
        &&row.gameUseForbidden!==true&&row.automaticAcquisitionWhenSelected!==false&&/^(?:CC0(?:-1\.0)?|CC0 1\.0 Universal)$/i.test(clean(row.license)))
    };
    const gapPlan=buildAutomaticMotionGapFillPlan({
      profile,
      librarySets:bootstrapSets,
      externalSources:selectionRegistry?.externalSources||[],
      usage,
      requirements:companyLibrary?.autoMotionCoverageGapFill?.baselineMinimums||{},
      platform:resolvedTarget.toUpperCase()
    });
    const prepared=applySemanticGapPreparation({profile,gapPlan});
    return freeze({
      id:profile.id,
      archetype:profile.archetype,
      complete:gapPlan.audit.complete,
      verifiedComplete:gapPlan.audit.verifiedComplete,
      gapCount:gapPlan.audit.gaps.length+gapPlan.audit.requiredRoleGaps.length,
      missingSlots:gapPlan.audit.gaps.reduce((n,row)=>n+row.missing,0)+gapPlan.audit.requiredRoleGaps.length,
      topPriority:gapPlan.actions[0]?.priority||0,
      actionRoutes:freezeList(unique(gapPlan.actions.map(row=>row.route))),
      semanticSeeds:freezeList(gapPlan.actions.flatMap(row=>row.semanticSeeds||[])),
      preparedMotionCount:prepared.profile.motionIds.length,
      productionVerified:prepared.productionVerified===true
    });
  }):[];
  const prioritizedMotionAutoFillPlans=[...motionAutoFillPlans].sort((a,b)=>b.topPriority-a.topPriority||b.missingSlots-a.missingSlots||a.id.localeCompare(b.id));
  const autoRuntimeVisualReview=task.assetRuntimeVisualReview?null:discoverRuntimeVisualEvidence({task,target:resolvedTarget});
  const runtimeVisualReviewInput=task.assetRuntimeVisualReview||autoRuntimeVisualReview;
  const traceAsset=task.motionContinuityTrace?[...universeRepositoryAssets,...(selectionRegistry?.assets||[])].find(asset=>asset.id===task.motionContinuityTrace.assetId):null;
  const motionContinuityAudit=task.motionContinuityTrace?{
    ...auditMotionContinuityTrace({...task.motionContinuityTrace,
      expectedSourceHash:clean(traceAsset?.sourceHash||traceAsset?.contentHash||traceAsset?.sha256),
      requiredDetailChannels:traceAsset?.motionQA?.requiredDetailChannels??task.motionContinuityTrace.requiredDetailChannels,
      limits:{...task.motionContinuityTrace.limits,...traceAsset?.motionQA?.limits}
    }),assetId:clean(task.motionContinuityTrace.assetId)
  }:null;
  const runtimeVisualEvidence=task.runtimeVisualEvidence&&typeof task.runtimeVisualEvidence==='object'?task.runtimeVisualEvidence:null;
  const runtimeVisualAudit=runtimeVisualEvidence?auditVibeRuntimeVisualEvidence(runtimeVisualEvidence):null;
  const runtimeBeforeAfterAudit=runtimeVisualEvidence?.visualRegression?auditVibeRuntimeBeforeAfterComparison(runtimeVisualEvidence.visualRegression):null;
  const runtimeVisualRepair=runtimeVisualAudit&&!runtimeVisualAudit.pass?freeze({
    status:'RUNTIME_VISUAL_REPAIR_REQUIRED',
    sourceRevision:clean(task.sourceRevision||runtimeVisualEvidence?.sourceRevision||runtimeVisualEvidence?.candidateRevision)||null,
    candidateRevision:clean(runtimeVisualEvidence?.candidateRevision)||null,
    defects:freezeList(runtimeVisualAudit.repairTargets||[]),
    reasons:freezeList(runtimeVisualAudit.reasons||[]),
    interfaceMissing:freezeList(runtimeVisualAudit.interfaceCoverage?.missing||[]),
    sceneObjectsMissing:freezeList(runtimeVisualAudit.sceneObjectCoverage?.missing||[]),
    beforeAfter:runtimeBeforeAfterAudit,
    artDirectionReview:runtimeVisualAudit.artDirectionReview||null,
    concreteArtRepairTargets:freezeList((runtimeVisualAudit.repairTargets||[]).filter(row=>row.surface==='ART_DIRECTION'&&row.sourcePath&&row.targetId&&row.property)),
    preserve:freezeList(['GAMEPLAY_VALUES','SAVE_MEANING','MULTIPLAYER_AUTHORITY','HIT_TIMING','QUEST_AND_PROGRESS_RULES','UNRELATED_VISUAL_SYSTEMS']),
    repairMode:'AFFECTED_VISUAL_RESPONSIBILITY_ONLY',
    sameCaptureConditionsRequired:true,
    recaptureAfterMutation:true,
    runtimeReobservationRequiredToClose:true,
    declarationOnlyClosureForbidden:true
  }):null;
  const engineMeasurementCapture=freeze({
    required:Boolean(motionContinuityAudit||runtimeVisualRepair),
    status:task.engineMeasurementCapture&&typeof task.engineMeasurementCapture==='object'?'BOUND':'CAPTURE_REQUIRED_WHEN_RELEVANT',
    evidence:task.engineMeasurementCapture&&typeof task.engineMeasurementCapture==='object'?freeze({...task.engineMeasurementCapture}):null,
    automaticCaptureClaimed:task.engineMeasurementCapture?.automatic===true,
    missingCaptureRemainsUnverified:true,
    sourceAndCaptureHashBindingRequired:true
  });
  const assetCustomization=assetSynchronization?.customization
    ?freeze({...studioUniversePlan.customization,items:assetSynchronization.customization.items,unresolvedCount:assetSynchronization.customization.unresolvedCount})
    :studioUniversePlan?.customization||null;
  const runtimeVisualReview=runtimeVisualReviewInput?createAssetRuntimeVisualReviewPlan({
    ...runtimeVisualReviewInput,
    sourceRevision:runtimeVisualReviewInput.sourceRevision||task.sourceRevision||'',
    platforms:runtimeVisualReviewInput.platforms||[resolvedTarget.toUpperCase()]
  }):null;
  const mapDetailReconstruction=task.mapReconstruction?createVibeMapDetailReconstruction({
    sketch:task.mapReconstruction.sketch||{},assets:[...universeRepositoryAssets,...(selectionRegistry?.assets||[])],
    styleFamily:assetSynchronization?.document?.styleBible?.profileKey||studioUniversePlan?.styleBible?.profileKey,
    seed:task.mapReconstruction.seed||clean(task.gameId),
    gameId:clean(task.gameId),target:resolvedTarget
  }):null;
  // [오토 바이옴 · 모든 게임] 기존 BUILD_UP은 매 회차 바이옴 제작 도구를 실행한다.
  // 검증된 게임 설계에 공간 정보가 없는 경우에도 실행 결과를 누락하지 않고
  // APPROVED_DESIGN_REQUIRED로 유지한다. 도구 사용은 맵 생성 승인이나 게임 상태 변경이 아니다.
  const designSpatial=verifiedDesign?.spatialLayout&&typeof verifiedDesign.spatialLayout==='object'
    &&!Array.isArray(verifiedDesign.spatialLayout)?verifiedDesign.spatialLayout:null;
  const authoredProceduralWorld=designSpatial?.proceduralWorld&&typeof designSpatial.proceduralWorld==='object'&&!Array.isArray(designSpatial.proceduralWorld)?designSpatial.proceduralWorld:null;
  const automaticWorld=designSpatial&&(authoredProceduralWorld||clean(designSpatial.biome||designSpatial.geography))
    ?{
      approvedDesign:true,
      seed:clean(task.gameId)||'world',
      width:Math.max(12,Math.min(48,Math.trunc(Number(designSpatial.width||designSpatial.mapWidth||24))||24)),
      height:Math.max(12,Math.min(48,Math.trunc(Number(designSpatial.height||designSpatial.mapHeight||24))||24)),
      cellSize:Math.max(1,Math.min(12,Number(designSpatial.cellSize)||3)),
      density:.4,
      biome:clean(designSpatial.biome||designSpatial.geography||verifiedDesign.selectedDesignPlan?.biome||task.worldDna?.biome||task.biome)||'TEMPERATE',
      climate:clean(designSpatial.climate||task.worldDna?.climate||task.climate)||'TEMPERATE',
      buildingStyle:clean(designSpatial.architecture||designSpatial.buildingStyle||task.worldDna?.architecture||task.buildingStyle)||'LOCAL',
      era:clean(designSpatial.era||task.worldEra)||'AUTO',
      waterMode:clean(designSpatial.waterMode||task.worldDna?.waterMode)||'AUTO',
      ecologyActors:Array.isArray(designSpatial.ecologyActors)?designSpatial.ecologyActors:[],
      authoredDungeonSites:Array.isArray(designSpatial.authoredDungeonSites)?designSpatial.authoredDungeonSites:[],
      // Preserve the authored biome, climate, dimensions, seed and reserved routes.
      // An explicitly unapproved nested layout may never inherit approval from its parent.
      ...authoredProceduralWorld,
      approvedDesign:authoredProceduralWorld?authoredProceduralWorld.approvedDesign===true:true,
      source:'LATEST_VERIFIED_GAME_SPATIAL_DESIGN'
    }:null;
  const approvedWorld=task.worldDesign?.approvedDesign===true?task.worldDesign:null;
  const existingWorldInput=task.proceduralWorld||task.mapReconstruction?.proceduralWorld||approvedWorld||automaticWorld||null;
  const biomeToolRequired=Boolean(clean(task.gameId))&&['roblox','unity','web'].includes(resolvedTarget);
  const worldInput=existingWorldInput||(biomeToolRequired?{
    approvedDesign:false,seed:clean(task.gameId),source:'EXISTING_GAME_APPROVED_SPATIAL_DESIGN_REQUIRED'
  }:null);
  const proceduralWorldLayout=worldInput&&typeof worldInput==='object'&&!Array.isArray(worldInput)
    ?createVibeProceduralWorldLayout({
      ...worldInput,dimension:'3D',gameId:clean(task.gameId),target:resolvedTarget,
      biome:worldInput.biome||task.worldDna?.biome||task.worldDna?.geography||task.biome||'TEMPERATE',
      climate:worldInput.climate||task.worldDna?.climate||task.climate||'TEMPERATE',
      buildingStyle:worldInput.buildingStyle||task.worldDna?.architecture||task.buildingStyle||'LOCAL',
      era:worldInput.era||task.worldDna?.era||task.worldEra||'AUTO',
      waterMode:worldInput.waterMode||task.worldDna?.waterMode||'AUTO',
      ecologyActors:worldInput.ecologyActors||task.approvedEcologyActors||[],
      authoredDungeonSites:worldInput.authoredDungeonSites||task.approvedDungeonSites||[],
      styleFamily:assetSynchronization?.document?.styleBible?.profileKey||studioUniversePlan?.styleBible?.profileKey||'STYLIZED_FANTASY',
      libraryAssets:selectionRegistry?.assets||[]})
    :null;
  const autoBiomeEvaluation=freeze({
    required:biomeToolRequired,
    tool:'assets/vibe-environment-director.js#createVibeProceduralWorldLayout',
    evaluated:proceduralWorldLayout!==null,
    status:proceduralWorldLayout?.status||'NO_GAME_SCOPE',
    source:worldInput===automaticWorld?'LATEST_VERIFIED_GAME_SPATIAL_DESIGN'
      :worldInput===approvedWorld?'EXPLICIT_APPROVED_GAME_WORLD'
      :worldInput===existingWorldInput?'EXISTING_WORLD_REQUEST'
      :biomeToolRequired?'EXISTING_GAME_APPROVED_SPATIAL_DESIGN_REQUIRED':'NO_GAME_SCOPE',
    approvedWorldRequired:true,
    missingDesignMustRouteToExistingDesignPipeline:true,
    gameSourceMutationPerformed:false,
    nativeAssetBindingPerformed:false,
    runtimeVerified:false,
    noGameplaySaveOrMapAuthorityChange:true
  });
  const qualityDNA=freeze({
    version:1,
    gameId:clean(task.gameId)||null,
    styleProfile:clean(task.styleFamily||task.style)||studioUniversePlan?.styleBible?.profileKey||null,
    contracts:freezeList(decisions.map(row=>freeze({type:row.type,qualityDNA:row.qualityDNA}))),
    commonRules:Object.freeze({
      strongAxesLockedDuringRepair:true,
      failedAxesOnlyEditableByDefault:true,
      donorAssemblyBeforeFullReauthor:true,
      detailLodRequired:true,
      actualRuntimeEvidenceRequired:true,
      verificationStatusIsNotVisualQuality:true,
      qualityScaleMaximum:120,
      qualityScoreIsNotDevelopmentBindingGate:true,
      lowScoreAssetMayBindWhenNoBetterSafeCompatibleAlternative:true,
      lowScoreBindingMustKeepVisualDebtOpen:true,
      productionVerifiedStillRequiresExactRuntimeEvidence:true,
      heroAssetsDefineQualityBaseline:true,
      worstPartFirstEvolution:true,
      verifiedOutcomeOnlyMayTeachPositiveLearning:true
    })
  });
  // 기존 그래픽 루트의 책임을 작업 지시에 연결한다. 변환과 게임 적용은 같은 소스 담당이 맡는다.
  const graphicsOwners=readJson(path.join(repoRoot,'company-learning','platform-release-roadmap.json'),{})?.assetProductionParallelContract?.graphicsProductionUnification?.authorityBoundaries||{};
  // [품질 반복] 중앙의 기존 품질 우선 경로에서만 등급별 누적 제작 예산을 제안한다.
  // 생성기 120초/3회 제한, 큐·파일 잠금·실제 검수 권한은 변경하지 않는다.
  const qualityFirst=currentRoadmap?.assetProductionParallelContract?.parallelism?.qualityFirstDevelopment?.qualityBeforeVolume===true;
  const requiredQualityAssets=(Array.isArray(task.assetRequirements)?task.assetRequirements:[]).filter(row=>row?.required!==false);
  const qualityGrades=[task.assetRarity,task.assetGrade,...requiredQualityAssets.map(row=>row?.rarity||row?.grade)].map(value=>clean(value).toUpperCase());
  const bossAsset=[task.assetRole,...requiredQualityAssets.flatMap(row=>[row?.role,row?.family,row?.subfamily])].some(value=>['BOSS','보스'].includes(clean(value).toUpperCase()));
  const refinementTier=bossAsset||qualityGrades.some(value=>['MYTHIC','MYTHICAL','신화','신화급','BOSS','보스'].includes(value))?'MYTHIC_BOSS'
    :qualityGrades.some(value=>['LEGENDARY','전설','전설급'].includes(value))?'LEGENDARY'
    :qualityGrades.some(value=>['RARE','희귀','희귀급'].includes(value))?'RARE':'NORMAL';
  const measuredWork=(task.evidence||[]).findLast(value=>typeof value==='string'&&/^asset-quality-workload:v1:\d+:\d+:[^:]+$/.test(value));
  const measuredMatch=/^asset-quality-workload:v1:(\d+):(\d+):[^:]+$/.exec(measuredWork||'');
  const measuredMs=Number(measuredMatch?.[1]),measuredCount=Number(measuredMatch?.[2]);
  const precisionProduction=freeze({
    version:1,
    mode:'INSPECT_REPAIR_AUTHOR_APPLY_REINSPECT',
    iterativeQuality:qualityFirst?freeze({
      tier:refinementTier,
      measuredCandidateWork:freeze({
        candidateMs:Number.isSafeInteger(measuredMs)?measuredMs:null,
        reservationCount:Number.isSafeInteger(measuredCount)?measuredCount:null,
        scope:'SAME_TASK_SELECTED_CANDIDATE_ELAPSED_ONLY',
        includesNativeQaOrOtherTasks:false,qualityPassEvidence:false
      }),
      budgets:freeze({
        NORMAL:freeze({recommendedPasses:[2,3],recommendedCumulativeMinutes:10}),
        RARE:freeze({recommendedPasses:[3,5],recommendedCumulativeMinutes:20}),
        LEGENDARY:freeze({recommendedPasses:[5,8],recommendedCumulativeMinutes:40}),
        MYTHIC_BOSS:freeze({recommendedPasses:[8,12],recommendedCumulativeMinutes:60})
      }),
      sequence:freezeList(['FORM_AND_PROPORTION','SILHOUETTE_AND_CURVATURE','MATERIAL_AND_TEXTURE','FUNCTIONAL_DETAILS','MATCHED_NATIVE_BEFORE_AFTER','MOBILE_PERFORMANCE','REPAIR_WEAKEST_OBSERVED_AXIS']),
      budgetMode:'ADVISORY_CUMULATIVE_ACROSS_EXISTING_WORK_UNITS_NOT_SINGLE_RUN_TIMEOUT',
      sameAssetAndExactResponsibleFiles:true,highestImpactVerifiedDefectFirst:true,
      retainKnownGoodBindingUntilVerifiedImprovement:true,
      nativeBeforeAfterAndMobileRegressionRequired:true,
      reuseVerifiedTechniqueViaExistingLearningMotor:true,
      keepUnresolvedVisualDebtForExistingBuildUp:true,
      noBlindRetryOrQuantityQuota:true,freeExistingResourcesOnly:true,
      noNewQueueOrScheduler:true,sourceOnlyCannotPass:true,runtimeVerified:false
    }):null,
    automaticAdvance:true,
    inspectionIsInputNotTerminal:true,
    repairPlanIsInputNotTerminal:true,
    authoringIsRequiredWhenRepairNeedsNewOrRebuiltAsset:true,
    applicationRequiredAfterSuccessfulAuthoring:true,
    applicationReturnsToRuntimeInspection:true,
    sequence:freezeList(['INSPECT_CURRENT_ASSET_AND_RUNTIME','DEFINE_EXACT_REPAIR_SCOPE','AUTHOR_EDITABLE_SOURCE_AND_NATIVE_DERIVATIVE','APPLY_TO_EXISTING_GAME_RESPONSIBILITY','REINSPECT_SAME_RUNTIME_VIEW']),
    assetChain:assetCustomization?.automaticProductionChain||null,
    assetItems:freezeList((assetCustomization?.items||[]).map(row=>freeze({
      id:row.id,family:row.family,status:row.status,sourceHash:row.sourceHash,
      precisionProduction:row.precisionProduction||null,
      productionChain:row.productionChain||null
    }))),
    mapChain:mapDetailReconstruction?.productionChain||null,
    mapRegions:freezeList((mapDetailReconstruction?.regions||[]).map(region=>freeze({
      id:region.id,function:region.function,productionSequence:region.productionSequence,
      detailByDistance:region.detailByDistance,layers:region.layers
    }))),
    detailResolutionLadder:assetCustomization?.detailResolutionLadder||mapDetailReconstruction?.detailByDistance||null,
    causalDetailRules:freezeList(assetCustomization?.causalDetailRules||[]),
    authoringOutputsRequired:freezeList(['EDITABLE_SOURCE','NATIVE_DERIVATIVE','APPLICATION_BINDING','SOURCE_AND_ARTIFACT_HASHES']),
    application:Object.freeze({
      assetSourceOwner:clean(graphicsOwners.assetSourceOwner)||'ASSET_DEVELOPMENT',
      platformConversionOwner:clean(graphicsOwners.platformConversionOwner)||'VIBE2_VIBE3_GAME_SOURCE_IMPLEMENTATION_OWNER',
      gameBindingOwner:clean(graphicsOwners.gameBindingOwner)||'VIBE2_VIBE3_GAME_SOURCE_IMPLEMENTATION_OWNER',
      runtimeVerificationOwner:clean(graphicsOwners.runtimeVerificationOwner)||'EXISTING_TARGET_RUNTIME_QA',
      conversionAndBindingSameOwner:true,
      existingResponsibleFilesOnly:true,
      preparedAssetIsNotAppliedAsset:true,
      newConversionQueueForbidden:true,
      nativeVariantRequirements:freezeList(resolvedTarget==='roblox'
        ?['IMPORTED_OR_EXISTING_AUTHORIZED_NATIVE_ASSET_ID','NATIVE_MATERIAL_RIG_ANIMATION_BINDING','EXISTING_LUAU_SCENE_CONSUMER']
        :resolvedTarget==='unity'
          ?['UNITY_COMPATIBLE_MODEL_MATERIAL_RIG_CLIPS','EXISTING_PREFAB_SCENE_CONSUMER','SAME_UNITY_PROJECT_FOR_WEBGL']
          :['WEB_COMPATIBLE_MODEL_MATERIAL_MOTION','EXISTING_RENDER_SCENE_CONSUMER','MINIMUM_2_5D_GAMEPLAY_WORLD']),
      directExistingResponsibilityBinding:true,
      shadowAssetBindingForbidden:true,
      gameplaySaveBalanceNetworkSemanticsProtected:true,
      platform:resolvedTarget.toUpperCase(),
      nativeRuntimeReinspectionRequired:true
    }),
    continuation:Object.freeze({
      stopAfterInspection:false,
      stopAfterRepairPlan:false,
      stopAfterAuthoring:false,
      continueToApplyWhenArtifactsExist:true,
      failedRegionOrAssetResumesExactStage:true,
      unaffectedScopeMustNotBeRebuilt:true,
      missingAuthoringToolLeavesExactAuthoringStagePending:true
    })
  });
  // 장르별 UI 아이디어를 기존 에셋 제작 입력으로 통합한다. 게임/저장/경제 로직 소유권은 그대로 둔다.
  const menuSeed=createCompanySeedAssetIdeationPlan({seeds:[{
    gameId:clean(task.gameId),gameName:clean(task.gameName),
    genre:clean(task.genre||task.gameplayGenre||task.subgenre),
    coreFun:clean(task.goal||task.request),
    coreLoop:Array.isArray(task.coreLoop)?task.coreLoop:[],
    signatureSystems:Array.isArray(task.signatureSystems)?task.signatureSystems:[]
  }]});
  const menuRolesBySignal=freeze({
    RPG_PROGRESSION:['CHARACTER','INVENTORY','EQUIPMENT','TRADE','QUEST'],
    ACTION_COMBAT:['EQUIPMENT','DEFENSE'],
    SURVIVAL:['SURVIVAL','INVENTORY','CRAFT','MAP'],
    ROGUELITE_RUN:['EQUIPMENT','GROWTH','DEFENSE'],
    PUZZLE:['PUZZLE'],CASUAL_SHORT_RUN:['GROWTH'],
    IDLE_GROWTH:['GROWTH','EQUIPMENT'],
    TYCOON_SIM:['HOUSING','TRADE','GROWTH'],
    SOCIAL_ROLEPLAY:['CHARACTER','DIALOGUE','PARTY'],
    HORROR:['QUEST','CODEX','INTERACTION'],
    DEFENSE:['DEFENSE','EQUIPMENT','GROWTH'],
    NARRATIVE:['DIALOGUE','QUEST','CODEX'],
    EXPLORATION:['MAP','CODEX'],SANDBOX_HOUSING:['HOUSING','INVENTORY'],
    COZY_FARMING:['FARM','INVENTORY','CRAFT'],
    COOP_MULTIPLAYER:['PARTY','MAP']
  });
  const menuRoleFactories=freeze({
    NAV:'CreateMenuSystemSwitcherDrawer',MOBILE_NAV:'CreateOneHandBottomNav',CHARACTER:'CreateCharacterDetailScreen',
    INVENTORY:'CreateInventoryFullScreen',EQUIPMENT:'CreateEquipmentFullScreen',
    TRADE:'CreateBuySellPanel',QUEST:'CreateQuestLog',
    CODEX:'CreateCodexScreen',CRAFT:'CreateCraftingFullScreen',MAP:'CreateMapFullScreen',
    PARTY:'CreatePartyRoleOverview',DIALOGUE:'CreateDialoguePanel',
    HOUSING:'CreateBuildCatalogPanel',FARM:'CreateFarmPlotPanel',
    GROWTH:'CreateProgressBar',DEFENSE:'CreateWaveForecastRibbon',
    PUZZLE:'CreateProgressBar',SURVIVAL:'CreateStatusEffectChip',
    INTERACTION:'CreateNpcInteractionPrompt'
  });
  const menuRoleSourceHints=freeze({
    NAV:/menu|navigation|tab|screen|메뉴|화면/i,
    MOBILE_NAV:/menu|navigation|tab|screen|메뉴|화면/i,
    CHARACTER:/character|player|level|classId|health|캐릭터/i,
    INVENTORY:/inventory|backpack|ownedWeapons|ownedArmors|items|인벤토리|배낭/i,
    EQUIPMENT:/equipment|equip|weapon|armor|gear|장비|무기/i,
    TRADE:/merchant|vendor|trade|shop|buy|sell|gold|price|매매|상점/i,
    QUEST:/quest|objective|mission|퀘스트|의뢰/i,
    CODEX:/codex|collection|discovery|도감|발견/i,
    CRAFT:/craft|recipe|workbench|제작/i,MAP:/map|region|world|minimap|지도|지역/i,
    PARTY:/party|multiplayer|companion|co-?op|파티|멀티/i,
    DIALOGUE:/dialogue|npc|conversation|대화/i,
    HOUSING:/build|place|construction|housing|건축|배치/i,
    FARM:/farm|crop|harvest|농사|농장|작물/i,
    GROWTH:/level|xp|experience|progress|score|성장|레벨/i,
    DEFENSE:/wave|defense|tower|boss|웨이브|디펜스/i,
    PUZZLE:/puzzle|tile|board|grid|퍼즐/i,
    SURVIVAL:/survival|hunger|thirst|temperature|생존/i,
    INTERACTION:/interact|prompt|clue|clickdetector|상호작용|단서/i
  });
  const nativeMenuMethodHints=freeze({
    CHARACTER:['DrawCharacterWindow','Model.character'],
    INVENTORY:['DrawEquipmentInventory','CreateInventoryFullScreen'],
    EQUIPMENT:['DrawEquipmentInventory','Model.equipment'],
    TRADE:['DrawShopWindow','Model.shop'],
    QUEST:['DrawRegionControls','Model.quest'],
    PARTY:['DrawControls','Model.partySummary']
  });
  const safeMenuGameId=/^[a-z0-9][a-z0-9_-]*$/i.test(currentGameId)?currentGameId:'';
  const uiLibrarySourcePath='assets/roblox/common-ui-v1/RobloxCommonUI.luau';
  let uiLibrarySource='';
  try{uiLibrarySource=fs.readFileSync(path.join(repoRoot,uiLibrarySourcePath),'utf8');}catch{}
  const uiLibraryHash=uiLibrarySource?crypto.createHash('sha256').update(uiLibrarySource).digest('hex'):null;
  // 장르별 원본 시스템은 선택된 게임 디렉터리의 네이티브 코드에서만 찾는다.
  // RPG 고정 파일명만 읽으면 생존/디펜스/농장 등 다른 장르의 실제 시스템을 놓친다.
  const nativeMenuRoot=!safeMenuGameId?'':resolvedTarget==='roblox'
    ?'roblox-games/'+safeMenuGameId:'unity-games/'+safeMenuGameId+'/Assets/Scripts';
  const nativeMenuPaths=[];
  if(nativeMenuRoot){
    const queue=resolvedTarget==='roblox'
      ?['/server','/client','/shared'].map(suffix=>({dir:nativeMenuRoot+suffix,depth:0}))
      :[{dir:nativeMenuRoot,depth:0}];
    while(queue.length&&nativeMenuPaths.length<96){
      const current=queue.shift();
      let entries=[];
      try{entries=fs.readdirSync(path.join(repoRoot,current.dir),{withFileTypes:true});}catch{continue;}
      for(const entry of entries.sort((a,b)=>a.name.localeCompare(b.name))){
        if(entry.isSymbolicLink()||entry.name.startsWith('.'))continue;
        const file=current.dir+'/'+entry.name;
        if(entry.isDirectory()&&current.depth<3){
          queue.push({dir:file,depth:current.depth+1});
        }else if(entry.isFile()&&
          (resolvedTarget==='roblox'?/\.luau$|\.lua$/i:/\.cs$/i).test(entry.name)){
          nativeMenuPaths.push(file);
          if(nativeMenuPaths.length>=96)break;
        }
      }
    }
  }
  let nativeMenuSourceBytes=0;
  const nativeMenuSources=nativeMenuPaths.flatMap(file=>{
    try{
      const full=path.join(repoRoot,file),stat=fs.statSync(full);
      if(!stat.isFile()||stat.size>750000||nativeMenuSourceBytes+stat.size>4000000)return[];
      const content=fs.readFileSync(full,'utf8');
      nativeMenuSourceBytes+=stat.size;
      return[freeze({file,content,sha256:crypto.createHash('sha256').update(content).digest('hex')})];
    }catch{return[];}
  });
  // 'player', 'shop', 'world' 같은 일반 단어만으로는 게임 시스템이 존재한다고 판단하지 않는다.
  // 서버/게임 상태 책임 소스의 실제 메서드나 저장 필드가 있어야 바인딩을 허용한다.
  const nativeMenuGameplaySources=nativeMenuSources.filter(row=>resolvedTarget==='roblox'
    ?row.file.includes('/server/')
    :!/\/(?:RuntimeBootstrap|[^/]*(?:View|Menu|Screen|UI))\.cs$/i.test(row.file));
  // 게임별 현재 UI 소비자는 Roblox 클라이언트/공용 메뉴 또는 Unity 실제 GUI 책임 파일이다.
  // 서버 원본에 구매/퀘스트가 존재해도 서버만 선택된 작업에 GUI 구현을 지시하지 않는다.
  const nativeMenuUiConsumers=nativeMenuSources.filter(row=>{
    if(resolvedTarget==='roblox'){
      return (row.file.includes('/client/')||row.file.includes('/shared/'))
        &&/(?:Instance\.new\(["'](?:ScreenGui|TextButton|ScrollingFrame)["']\)|Create(?:Panel|TabButton|Shop|Inventory|Character)|GuiService|\.Activated:Connect\s*\()/.test(row.content);
    }
    return resolvedTarget==='unity'
      &&/(?:\bOnGUI\s*\(|\bGUILayout\.|\bUIDocument\b|\bUnityEngine\.UI\b)/.test(row.content);
  });
  const menuRoleOwnerProof=freeze({
    CHARACTER:/SetAttribute\s*\(\s*["'](?:MaxHP|Level|ClassId)["']|\b(?:class|struct)\s+PlayerState\b|\bGetMaxHp\s*\(/,
    INVENTORY:/SetAttribute\s*\(\s*["'](?:WeaponTier|Inventory|ItemCount)["']|\bownedWeapons\s*=|\bownedArmors\s*=|\b(?:AddItem|RemoveItem|GrantItem)\s*\(/,
    EQUIPMENT:/SetAttribute\s*\(\s*["'](?:WeaponTier|ArmorTier)["']|\bTryEquip(?:Weapon|Armor)\s*\(|\bequippedWeaponId\s*=/,
    TRADE:/\b(?:purchaseMerchantEquipment|TryBuyWeapon|TryBuyArmor|TrySellWeapon|TrySellArmor|PurchaseItem|SellItem)\s*\(/,
    QUEST:/SetAttribute\s*\(\s*["'](?:QuestPortal|QuestKills)["']|\bmainQuestStep\s*[;=]|\b(?:AcceptQuest|CompleteQuest)\s*\(/,
    PARTY:/SetAttribute\s*\(\s*["'](?:PartyCount|PartyHuntActive)["']|\b(?:AddPartyMember|RemovePartyMember|JoinParty)\s*\(/,
    CODEX:/SetAttribute\s*\(\s*["'](?:UnlockedCompanions|CodexEntry)["']|\b(?:UnlockCodex|RecordDiscovery)\s*\(/,
    CRAFT:/\b(?:CraftItem|TryCraft|CompleteCraft|CraftRecipe)\s*\(/,
    MAP:/\b(?:DrawMap|BuildMap|CreateWorldMap|OpenRegionMap|UpdateMinimap)\s*\(/,
    HOUSING:/\b(?:PlaceBuilding|BuildStructure|TryBuild|PlaceFurniture)\s*\(/,
    FARM:/\b(?:PlantCrop|HarvestCrop|WaterCrop|TryHarvest)\s*\(/,
    GROWTH:/SetAttribute\s*\(\s*["'](?:Level|XP)["']|\b(?:grantXP|GainExperience|AddExperience)\s*\(/,
    DEFENSE:/\b(?:SpawnWave|StartWave|AdvanceWave|BuildTower|PlaceTower)\s*\(/,
    PUZZLE:/\b(?:SolvePuzzle|MovePuzzleTile|CheckPuzzle|SubmitPuzzle)\s*\(/,
    SURVIVAL:/SetAttribute\s*\(\s*["'](?:Hunger|Thirst|Temperature)["']|\b(?:ApplyHunger|ConsumeHunger|UpdateSurvival)\s*\(/,
    DIALOGUE:/SetAttribute\s*\(\s*["'](?:NPCSpeech|DialogueId)["']|\b(?:StartDialogue|ShowDialogue)\s*\(/,
    INTERACTION:/SetAttribute\s*\(\s*["'](?:InteractionKind|ObjectInteractionKind)["']|\b(?:HandleInteraction|TriggerInteraction)\s*\(/
  });
  const currentMenuIdeaIds=menuSeed.ideas.filter(idea=>idea.domain==='UI');
  const selectedMenuRoles=new Map([['NAV',new Set(['ALWAYS'])],['MOBILE_NAV',new Set(['ALWAYS'])]]);
  for(const signal of menuSeed.detectedSignals){
    for(const role of menuRolesBySignal[signal]||[]){
      if(!selectedMenuRoles.has(role))selectedMenuRoles.set(role,new Set());
      selectedMenuRoles.get(role).add(signal);
    }
  }
  const menuFeatureSuggestions=freezeList([...selectedMenuRoles].map(([role,signalSet])=>{
    const factory=menuRoleFactories[role],methodHints=nativeMenuMethodHints[role]||[];
    // 메뉴 자체만 발견한 경우 시스템 구현으로 승격하지 않는다.
    const systemProof=menuRoleOwnerProof[role];
    const gameSystemSource=(role==='NAV'||role==='MOBILE_NAV')
      ?nativeMenuSources.filter(row=>menuRoleSourceHints[role].test(row.content))
      :nativeMenuGameplaySources.filter(row=>systemProof&&systemProof.test(row.content)
        &&(role!=='TRADE'||(
          /SetAttribute\s*\(\s*["']Gold["']/.test(row.content)
            &&/Gold[^\n]*-\s*(?:cost|price|amount)|Gold[^\n]*-\s*n\(|\.gold\s*-=/.test(row.content)
          ||/\.gold\s*-=/i.test(row.content)
        )));
    const eligibleNativeUiSource=gameSystemSource.length?nativeMenuUiConsumers:[];
    const existingNativeUiSource=eligibleNativeUiSource.filter(row=>
      methodHints.some(method=>row.content.includes(method)));
    const status=existingNativeUiSource.length?'NATIVE_UI_SOURCE_PRESENT_RUNTIME_QA_REQUIRED'
      :gameSystemSource.length?'EXISTING_SYSTEM_NATIVE_UI_BINDING_REQUIRED':'IDEA_ONLY_GAME_SYSTEM_NOT_CONFIRMED';
    return freeze({
      role,factory:resolvedTarget==='roblox'?factory:null,signalIds:freezeList([...signalSet]),
      sourceIdeaIds:freezeList(currentMenuIdeaIds.filter(row=>
        (role==='NAV'||role==='MOBILE_NAV')&&row.ideaId==='ONE_HAND_CONTEXT_ACTION_LAYOUTS'
        ||row.sourceSignals.some(signal=>signalSet.has(signal))).map(row=>row.ideaId)),
      companyUiSource:resolvedTarget==='roblox'?uiLibrarySourcePath:null,
      companyUiSourceSha256:resolvedTarget==='roblox'?uiLibraryHash:null,
      companyFactoryPresent:resolvedTarget==='roblox'&&uiLibrarySource.includes('function RobloxCommonUI.'+factory+'(options)'),
      platform:resolvedTarget.toUpperCase(),
      gameSystemSourceRefs:freezeList(gameSystemSource.map(row=>freeze({path:row.file,sha256:row.sha256}))),
      existingNativeUiRefs:freezeList(existingNativeUiSource.map(row=>freeze({path:row.file,sha256:row.sha256}))),
      nativeUiConsumerRefs:freezeList(eligibleNativeUiSource.map(row=>freeze({path:row.file,sha256:row.sha256}))),
      status,nextAction:existingNativeUiSource.length?'VERIFY_NATIVE_RUNTIME_MOBILE_UI_AND_STATE_SYNCHRONIZATION'
        :gameSystemSource.length?'BIND_EXISTING_GAME_RESPONSIBLE_SOURCE'
          :'CHECK_GAME_SYSTEM_BEFORE_UI_ADDITION',
      applyVia:'EXISTING_BUILD_UP_GRAPHICS_PRODUCTION_INPUT_ONLY',
      sourceOnlyNotRuntimePass:true,gameplaySaveNetworkEconomyAuthorityRetained:true
    });
  }));
  // 실제 서버 오브젝트·실제 UI 바인딩을 모두 확인한 경우에만 특정 오브젝트 상호작용 추천.
  // 기능의 존재와 UI 소스 바인딩은 다르며, 정적 소스 검사가 native runtime PASS가 아니다.
  const nativeObjectSource=nativeMenuSources.find(row=>/\/server\/Game\.server\.luau$/.test(row.file));
  const nativeObjectClient=nativeMenuSources.find(row=>/\/client\/Game\.client\.luau$/.test(row.file));
  const objectInteractionCatalog=freezeList([
    {kind:'QUEST_NPC',factory:'CreateNpcInteractionPrompt',purpose:'NPC_QUEST_PROGRESS_AND_REAL_SERVER_REQUEST'},
    {kind:'WEAPON_MERCHANT',factory:'CreateNpcInteractionMenu',purpose:'SERVER_OWNED_WEAPON_PRICE_TIER'},
    {kind:'ARMOR_MERCHANT',factory:'CreateNpcInteractionMenu',purpose:'SERVER_OWNED_ARMOR_PRICE_TIER'},
    {kind:'HEALER',factory:'CreateNpcInteractionPrompt',purpose:'LIVE_HUMANOID_HP'},
    {kind:'ADVANCEMENT_NPC',factory:'CreateNpcInteractionMenu',purpose:'SERVER_OWNED_CLASS_TRIAL'},
    {kind:'ENTRY_PORTAL',factory:'CreateWorldPropInteractionPrompt',purpose:'REAL_WORLD_DESTINATION_ZONE'},
    {kind:'RETURN_PORTAL',factory:'CreateWorldPropInteractionPrompt',purpose:'REAL_COMBAT_LOCK_AND_RETURN'},
    {kind:'EVENT_ALTAR',factory:'CreateReadInspectPanel',purpose:'PER_PLAYER_CLAIMED_EVENT_STATE'},
    {kind:'TREASURE_CHEST',factory:'CreateContainerInteractionPrompt',purpose:'PER_PLAYER_OPENED_CHEST_STATE'},
    {kind:'SECRET_RUNE',factory:'CreateReadInspectPanel',purpose:'GLOBAL_REVEALED_SECRET_STATE'},
    {kind:'BOSS_COMPANION',factory:'CreateNpcInteractionPrompt',purpose:'EXISTING_CLICKDETECTOR_PARTY_STATE'}
  ]);
  const objectInteractionRows=freezeList(objectInteractionCatalog.flatMap(row=>{
    if(!nativeObjectSource)return[];
    const source=nativeObjectSource.content;
    const registered=source.split('\n').some(line=>
      (line.includes('prompt(')||line.includes('SetAttribute("ObjectInteractionKind"'))
      &&line.includes('"'+row.kind+'"')
    );
    if(!registered)return[];
    const clientBound=nativeObjectClient&&nativeObjectClient.content.includes('refreshObjectInteraction')
      &&nativeObjectClient.content.includes('BoundInteractionKind')
      &&nativeObjectClient.content.includes('ProximityPromptService.PromptShown')
      &&row.kind!=='BOSS_COMPANION';
    return[freeze({
      kind:row.kind,factory:row.factory,purpose:row.purpose,
      gameSourceRefs:freezeList([{path:nativeObjectSource.file,sha256:nativeObjectSource.sha256}]),
      clientConsumerRefs:freezeList(clientBound?[{path:nativeObjectClient.file,sha256:nativeObjectClient.sha256}]:[]),
      commonUiFactoryAvailable:uiLibrarySource.includes('function RobloxCommonUI.'+row.factory+'(options)'),
      status:clientBound?'SERVER_OBJECT_AND_CLIENT_UI_SOURCE_BOUND_RUNTIME_QA_REQUIRED'
        :'SERVER_OBJECT_SOURCE_PRESENT_UI_BINDING_REQUIRED',
      nativeRuntimeVerified:false,serverGameplayAuthorityRetained:true,
      sourceHashRequiredForUpdate:true,
      existingTriggerAndRewardUnchanged:true
    })];
  }));
  const genreMenuRecommendations=freeze({
    version:1,signals:freezeList(menuSeed.detectedSignals),
    companySeedUiIdeaIds:freezeList(currentMenuIdeaIds.map(row=>row.ideaId)),
    uiFactorySource:resolvedTarget==='roblox'?uiLibrarySourcePath:null,
    uiFactorySha256:resolvedTarget==='roblox'?uiLibraryHash:null,
    nativeGameSourceCount:nativeMenuSources.length,
    candidateFeatures:menuFeatureSuggestions,
    objectInteractions:objectInteractionRows,
    objectKindsDetected:freezeList(objectInteractionRows.map(row=>row.kind)),
    objectSourceBoundCount:objectInteractionRows.filter(row=>row.clientConsumerRefs.length>0).length,
    nativeSourceBoundCandidateCount:menuFeatureSuggestions.filter(row=>row.existingNativeUiRefs.length>0).length,
    nativeUiConsumerCandidateCount:menuFeatureSuggestions.filter(row=>row.nativeUiConsumerRefs.length>0).length,
    runtimeVerifiedCount:0,newQueueCreated:false,shadowUiPipelineCreated:false,
    implementationOwner:'VIBE2_VIBE3_EXISTING_GAME_SOURCE',dataOwner:'GAMEPLAY_AND_SERVER',
    missingGameSystemCannotBeInvented:true,existingGameplayAndSaveMustRemain:true
  });
  return freeze({
    version:1,
    kind:'vibe2-asset-production-plan',
    gameScopedAssetOptimization,
    visualPracticeSkillHints:summarizeVibeVisualPractice(
      process.env.VIBE2_VISUAL_PRACTICE_HINTS_PATH
        &&fs.existsSync(process.env.VIBE2_VISUAL_PRACTICE_HINTS_PATH)
        &&fs.statSync(process.env.VIBE2_VISUAL_PRACTICE_HINTS_PATH).size<=200000
        ?readJson(process.env.VIBE2_VISUAL_PRACTICE_HINTS_PATH,{}):{}),
    gameConceptStyle,
    libraryCc0Replacement:currentRoadmap?.ownerCanonicalRules?.rule5?.enabled===true?freeze({
      enabled:true,requestId:currentRoadmap.ownerCanonicalRules.rule5.authority,
      scope:currentRoadmap.ownerCanonicalRules.rule5.replacementScope,
      platforms:freezeList(['WEB','ROBLOX','UNITY','FORTNITE_UEFN']),
      sourceHashAndModificationLineageRequired:currentRoadmap.ownerCanonicalRules.rule5.sourceHashAndModificationLineageRequired,
      missingCC0Action:currentRoadmap.ownerCanonicalRules.rule5.missingCC0Action,
      existingPipelineOnly:true,sourceMasterImmutable:true,runtimeVerified:false
    }):null,
    webActionMotionReplacement:resolvedTarget==='web'&&clean(task.releaseState).toLowerCase()==='development-confirmed'
      ?currentRoadmap?.assetProductionParallelContract?.assetAcquisitionAndReuse?.webActionMotionReplacement||null:null,
    graphicsProductionRoot:'GRAPHICS_PRODUCTION',
    externalTopLevelGraphicsWorkUnit:false,
    plannerRole:'GRAPHICS_PRODUCTION_INPUT_ONLY',
    gameId:clean(task.gameId)||null,
    target:resolvedTarget,
    targetResolution,
    activeNativeTargets:freezeList(['ROBLOX','UNITY']),
    pausedNativeTargets:freezeList(['FORTNITE_UEFN']),
    implementationOwner:'VIBE2_VIBE3',
    selectorVersion:Number(selector.version||0),
    presetId:clean(selector.prototypePreset?.id)||null,
    productionProfile:selector.production||null,
    commercialDistillation,
    internalLibraryEvolution:effectiveInternalLibraryEvolution,
    sourceActorRequirements:freezeList(sourceActorRequirements.map(row=>freeze({...row}))),
    tradeGoods3DPractice,
    flowAssetRequirements,
    assetSupplySummary,
    detailedAssetCandidateReview,
    automaticAssetBindingWork:freeze({...automaticAssetBindingWork,primitiveReplacement:primitiveReplacementWork,nativeOptimization:nativeOptimizationWork}),
    familyAssetOptimization,
    externalCustomization,
    genreMenuRecommendations,
    registrySync:freeze({
      changed:librarySync.changed===true,
      persisted:librarySync.persisted===true,
      persistError:librarySync.persistError||null,
      discoveredCatalogCount:Number(librarySync.discoveredCatalogCount||0),
      seedCount:Number(librarySync.seedCount||0),
      sourceConsumerScanScope:clean(librarySync.sourceConsumerSync?.scanScope)||null,
      sourceConsumerRequestedGameIds:freezeList(librarySync.sourceConsumerSync?.requestedGameIds||[]),
      sourceConsumerScannedGameCount:Number(librarySync.sourceConsumerSync?.scannedGameCount||0),
      sourceConsumerScannedFileCount:Number(librarySync.sourceConsumerSync?.scannedFileCount||0),
      sourceConsumerScannedBytes:Number(librarySync.sourceConsumerSync?.scannedBytes||0)
    }),
    flowAssetLoadout:freeze({
      libraryVersion:studioUniversePlan?.loadout?.libraryVersion||0,
      librarySnapshotId:studioUniversePlan?.loadout?.librarySnapshotId||null,
      snapshotMatches:studioUniversePlan?.loadout?.snapshotMatches===true,
      atomicBindingReady:studioUniversePlan?.loadout?.atomicBindingReady===true,
      bindingBatch:freezeList(studioUniversePlan?.loadout?.bindingBatch||[]),
      bindingAction:studioUniversePlan?.loadout?.bindingAction||'RESOLVE_REQUIRED_ASSETS_BEFORE_BINDING',
      searchStats:freeze(studioUniversePlan?.loadout?.searchStats||{}),
      selectionContractVersion:Number(studioUniversePlan?.loadout?.selectionContractVersion||0),
      complete:studioUniversePlan?.loadout?.complete===true,
      unresolved:freezeList(studioUniversePlan?.loadout?.unresolved||[]),
      selections:freezeList(studioUniversePlan?.loadout?.selections||[]),
      resolutionMode:'LATEST_COMPATIBLE_INTERNAL_ASSET_AT_EXECUTION_TIME',
      genreRestrictionApplied:false,
      crossGenreReuseAllowed:true,
      genreUsedForEligibility:false,
      assetIdPinnedByFlow:false,
      gameplayAuthority:false
    }),
    requestedTypes:freezeList(selector.requestedTypes||[]),
    explicitRequestedTypes:freezeList(selector.explicitRequestedTypes||[]),
    missingTypes:freezeList(selector.missingTypes||[]),
    decisions,
    applyFirstSummary:freeze({
      enabled:decisions.some(row=>row.applyFirst?.enabled),
      candidateCount:decisions.reduce((sum,row)=>sum+(row.applyFirst?.candidates?.length||0),0),
      sequence:freezeList(['APPLY_USABLE_EXISTING_FIRST','OBSERVE_IN_GAME','DERIVE_WEAK_PARTS_ONLY','REAPPLY','NEW_AUTHORING_LAST']),
      existingAssetApplicationBeforeNewAuthoring:true,
      qualityGateStillRequired:true,
      newAuthoringOnlyAfterReusableCandidateFailure:true,
      visualVerificationAndVisualQualitySeparated:true,
      detailInvestmentPriority:freezeList(['SCREEN_SPACE_OCCUPANCY','PLAYER_DWELL_TIME','INTERACTION_FREQUENCY','HERO_BOSS_SIGNATURE_ROLE','CAMERA_PROXIMITY','GAMEPLAY_READABILITY'])
    }),
    contentSafety:freeze(currentRoadmap?.livingMotionVisualQualityContract?.assetAdaptation?.contentSafety||{}),
    generatedAssetOutputContract:GENERATED_ASSET_OUTPUT_CONTRACT,
    modelRouting,
    nativeAuthoringExecution,
    baseMaterialLoadout,
    allGameDynamicLibraryBinding,
    assetCustomization,
    qualityDNA,
    studioQuality120:freeze(studioUniversePlan?.quality120||{}),
    precisionProduction:freeze({...precisionProduction,qualityDNA,studioQuality120:studioUniversePlan?.quality120||null}),
    assetSynchronization,
    detailReview:studioUniversePlan?.customization?createAssetDetailReviewPlan({
      ...task.assetDetailReview,
      customization:assetSynchronization?.customization||studioUniversePlan.customization,
      platforms:task.assetDetailReview?.platforms||(['unity','web'].includes(resolvedTarget)?['UNITY','WEB']:[resolvedTarget.toUpperCase()])
    }):null,
    runtimeVisualReview,
    motionContinuityAudit,
    runtimeVisualAudit,
    runtimeVisualRepair,
    engineMeasurementCapture,
    motionRepairWorkUnit:task.motionRepairWorkUnit?freeze({...task.motionRepairWorkUnit,required:true,estimatedModificationMinutes:60,objectCount:task.motionRepairWorkUnit.objectCount??1,motionCount:task.motionRepairWorkUnit.motionCount??1,runtimeVerified:false}):null,
    sourceGlbReconstruction:freezeList((Array.isArray(task.sourceGlbs)?task.sourceGlbs:[]).map(source=>inspectVibeSourceGlb({repoRoot,source}))),
    mapDetailReconstruction,
    proceduralWorldLayout,
    autoBiomeSource:autoBiomeEvaluation.source,
    autoBiomeEvaluation,
    imageAssetCreation:freeze({
      enabled:referenceImageStudies.some(row=>['ASSET_CREATION','MAP_RECONSTRUCTION'].includes(row.request.purpose)),
      studies:freezeList(referenceImageStudies.filter(row=>['ASSET_CREATION','MAP_RECONSTRUCTION'].includes(row.request.purpose))),
      workflow:freezeList(['READ_ACTUAL_IMAGE_PIXELS','EXTRACT_VISIBLE_FORM_MATERIAL_AND_IDENTITY','DESIGN_UNSEEN_VIEWS_AND_ARTICULATION','SELECT_COMPATIBLE_BASE_OR_AUTHOR','CUSTOMIZE_AND_SCULPT_DETAILS','RIG_RETARGET_AND_ACT','COMPARE_REFERENCE_AND_RENDER','TARGET_NATIVE_VARIANTS_AND_RUNTIME_QA']),
      minimumQuality:studioUniversePlan?.customization?.minimumQuality||null,
      singleImageAccepted:true,missingTextBriefAllowed:true,
      unseenGeometryIsCreativeProposal:true,stillImageDoesNotProveMotion:true,
      pixelObservationRequired:true,
      ideaWorklist:referenceDrivenAssetIdeas,
      volumeWorklistOverlay:taskLocalReferenceVolumeActions,
      volumeWorklistOverlayCount:taskLocalReferenceVolumeActions.length,
      volumeWorklistOverlayConsumesBeforePersistentActions:true,
      ideaWorklistIsTaskLocal:true,
      ideaWorklistPersistenceForbidden:true,
      styleExpression:taskStyleExpression,
      referenceStyleSuggestion:freeze({...referenceStyleSuggestion}),
      conceptStyleLockWins:true,
      generatedAsset:false,runtimeVerified:false
    }),
    styleBible:assetSynchronization?.document?.styleBible||studioUniversePlan?.styleBible||null,
    motionStyle:assetSynchronization?.document?deriveMotionStyleVariant({style:assetSynchronization.document.motionStyle.profileKey,modifiers:assetSynchronization.document.motionStyle.modifiers}):motionStyle,
    qualityProfile:highEndActive?'HIGH_END_COMMERCIAL_NATIVE_PRESENTATION':'STANDARD_PRESENTATION',
    companyGraphicsLibrary:freeze({
      enabled:companyLibraryActive,
      graphicsProductionRoot:clean(companyLibrary?.graphicsProductionRoot)||'GRAPHICS_PRODUCTION',
      scheduler:clean(companyLibrary?.scheduler)||null,
      executionLane:clean(companyLibrary?.executionLane)||null,
      reusableProductionTarget:freeze(companyLibrary?.reusableProductionTarget||companyRegistry?.universalCoverage?.reusableProductionTargets||{}),
      platformProfile:resolvedTarget.toUpperCase(),
      characterNpcCustomization:freeze({
        enabled:true,
        requested:characterCustomizationRequested,
        contract:VIBE_CHARACTER_CUSTOMIZATION_BREADTH_CONTRACT,
        npcPopulationPreview:npcCustomizationPopulation,
        referenceDrivenIdeaCount:referenceDrivenAssetIdeas.filter(row=>row.domain==='CHARACTER').length,
        playerAndNpcShareAssetPool:true,
        productionVerified:false,
        gameplayAuthority:false
      }),
      baseArchetypes:freezeList(companyLibrary?.characterPreparation?.baseArchetypes||[]),
      modularParts:freezeList(companyLibrary?.characterPreparation?.modularParts||[]),
      weaponPacks:freezeList(unique([...(companyLibrary?.actionMotionLibrary?.weaponPacks||[]),...(companyRegistry?.duelCombatMotion?.weaponFamilies||[])])),
      survivalWildlife:freeze({
        enabled:companyRegistry?.survivalWildlifePack?.status==='PREPARED_SEMANTIC_LIBRARY',
        requested:survivalWildlifeRequested,
        requestedSpecies:requestedWildlifeSpecies,
        species:freezeList(companyRegistry?.survivalWildlifePack?.species||[]),
        playerSkins:freezeList(companyRegistry?.survivalWildlifePack?.playerSkins||[]),
        visualQuality:freeze(companyRegistry?.survivalWildlifePack?.visualQuality||{}),
        motionQuality:freezeList(companyRegistry?.survivalWildlifePack?.motionQuality||[]),
        reference:freeze(companyRegistry?.survivalWildlifePack?.reference||{}),
        playerMotionPreview:survivalWildlifeRequested?freeze(createSurvivalPlayerMotionProfile({
          platform:resolvedTarget==='roblox'?'ROBLOX':'UNITY',
          tool:requestedSurvivalTool
        })):null,
        wildlifeVisualPreview:survivalWildlifeRequested?freeze(createSurvivalWildlifeAssetProfile({
          species:requestedWildlifeSpecies||'BEAR',
          platform:resolvedTarget==='roblox'?'ROBLOX':'UNITY'
        })):null,
        wildlifeMotionPreview:survivalWildlifeRequested?freeze(createSurvivalWildlifeMotionProfile({
          species:requestedWildlifeSpecies||'BEAR',
          platform:resolvedTarget==='roblox'?'ROBLOX':'UNITY'
        })):null,
        runtimeVerificationRequired:companyRegistry?.survivalWildlifePack?.productionVerified!==true
      }),
      duelCombatMotion:freeze({
        enabled:companyRegistry?.duelCombatMotion?.status==='PREPARED_SEMANTIC_LIBRARY',
        requested:duelCombatRequested,
        requestedWeaponFamily,
        requestedMartialStyle,
        requestedCombatRole,
        authoringPreview:duelCombatRequested?freeze(createDuelCombatAuthoringRecipe({
          weaponFamily:requestedWeaponFamily||'UNARMED',
          martialStyle:requestedMartialStyle||'MMA_HYBRID',
          role:requestedCombatRole,
          platform:resolvedTarget==='roblox'?'ROBLOX':'UNITY'
        })):null,
        target:clean(companyRegistry?.duelCombatMotion?.target)||null,
        implementation:clean(companyRegistry?.duelCombatMotion?.implementation)||null,
        productionVerified:companyRegistry?.duelCombatMotion?.productionVerified===true,
        weaponFamilies:freezeList(companyRegistry?.duelCombatMotion?.weaponFamilies||[]),
        unarmedStyles:freezeList(companyRegistry?.duelCombatMotion?.unarmedStyles||[]),
        requiredRoles:freezeList(companyRegistry?.duelCombatMotion?.requiredRoles||[]),
        commonCombatCoverage:freezeList(companyRegistry?.duelCombatMotion?.commonCombatCoverage||[]),
        qualityRequirements:freezeList(companyRegistry?.duelCombatMotion?.qualityRequirements||[]),
        runtimeVerificationRequired:companyRegistry?.duelCombatMotion?.productionVerified!==true,
        exactThirdPartyClipCopyForbidden:companyRegistry?.rules?.referenceGameClipCopyForbidden===true
      }),
      motionMinimums:freeze(companyLibrary?.actionMotionLibrary?.minimumCoverage||{}),
      qualityRequirements:freezeList(companyLibrary?.actionMotionLibrary?.qualityRequirements||[]),
      reusableLibraries:freezeList(companyLibrary?.reusableLibraries||[]),
      preparedArtifactMayNotClaimProductionPass:companyLibrary?.promotionRules?.preparedArtifactMayNotClaimProductionPass===true,
      runtimeVerifiedConsumerRequiredBeforePromotion:companyLibrary?.promotionRules?.runtimeVerifiedConsumerRequiredBeforeCompanyAssetPromotion===true,
      platformSpecificReauthoringRequired:companyLibrary?.promotionRules?.platformSpecificReauthoringRequired===true,
      mandatoryConsumer:companyLibrary?.consumption?.requiredForEveryNativeGameDevelopment===true&&['unity','roblox','web'].includes(resolvedTarget),
      lookupBeforeAssetChoice:companyLibrary?.consumption?.lookupBeforeAssetChoice===true,
      externalGapFillBeforeNewAuthoring:companyLibrary?.gapFill?.enabled===true,
      gapFillOrder:freezeList(companyLibrary?.gapFill?.order||[]),
      studioMotionTarget:clean(companyLibrary?.studioMotionProgram?.target)||null,
      studioMotionPriority:freezeList(companyLibrary?.studioMotionProgram?.priorityBootstrap||[]),
      baseMotionQualityWorkSession:freeze(companyLibrary?.studioMotionProgram?.baseQualityWorkSession||{}),
      humanoidFoundation:freeze(companyLibrary?.studioMotionProgram?.humanoidFoundation||{}),
      creatureFamilies:freezeList(companyLibrary?.studioMotionProgram?.creatureFamilies||[]),
      bipedCreature:freeze({
        enabled:companyLibrary?.bipedCreatureMotionStudio?.status==='ACTIVE_EXECUTABLE_CONTRACT',
        target:clean(companyLibrary?.bipedCreatureMotionStudio?.target)||null,
        taxonomy:freeze(companyLibrary?.bipedCreatureMotionStudio?.taxonomy||{}),
        sharedRigDoesNotImplySharedMotionIdentity:companyLibrary?.bipedCreatureMotionStudio?.sharedRigDoesNotImplySharedMotionIdentity===true,
        speedScaleOnlyVariationForbidden:companyLibrary?.bipedCreatureMotionStudio?.speedScaleOnlyVariationForbidden===true,
        specialBodyPartBindings:freezeList(companyLibrary?.bipedCreatureMotionStudio?.specialBodyPartBindings||[]),
        minotaurProfile:freeze(companyLibrary?.bipedCreatureMotionStudio?.minotaurProfile||{}),
        goblinProfile:freeze(companyLibrary?.bipedCreatureMotionStudio?.goblinProfile||{}),
        runtimeQa:freezeList(companyLibrary?.bipedCreatureMotionStudio?.runtimeQa||[])
      }),
      styleVariants:freeze({
        enabled:companyLibrary?.styleVariantTransformation?.status==='ACTIVE_EXECUTABLE_CONTRACT',
        target:clean(companyLibrary?.styleVariantTransformation?.target)||null,
        supportedStyles:freezeList(companyLibrary?.styleVariantTransformation?.supportedStyleFamilies||[]),
        transformAxes:freezeList(companyLibrary?.styleVariantTransformation?.transformAxes||[]),
        cartoonProfile:freeze(companyLibrary?.styleVariantTransformation?.cartoonProfile||{}),
        interLibraryBindings:freezeList(companyLibrary?.styleVariantTransformation?.interLibraryBindings||[]),
        graphRule:clean(companyLibrary?.styleVariantTransformation?.graphRule)||null,
        styleLockAlwaysWins:companyLibrary?.styleVariantTransformation?.styleLockAlwaysWins===true,
        gameplayAuthorityImmutable:companyLibrary?.styleVariantTransformation?.preservationRules?.gameplayBalanceSaveProgressionEconomyHitCooldownMultiplayerIntentImmutable===true,
        rootMotionEnvelopeRequired:companyLibrary?.styleVariantTransformation?.preservationRules?.rootMotionMustRespectAuthoritativeMovementEnvelope===true,
        contactMarkersSynchronized:companyLibrary?.styleVariantTransformation?.preservationRules?.contactMarkersMustRemainSynchronized===true,
        sameSourceMayHaveMultipleStyleVariants:companyLibrary?.styleVariantTransformation?.preservationRules?.sameSourceCanProduceMultipleStyleVariants===true,
        runtimeVerificationRequired:companyLibrary?.styleVariantTransformation?.preservationRules?.styleVariantPromotionRequiresTargetGameRuntimeVerification===true
      }),
      motionDirector:freeze({
        enabled:companyLibrary?.motionDirectorSystem?.status==='ACTIVE_EXECUTABLE_CONTRACT',
        target:clean(companyLibrary?.motionDirectorSystem?.target)||null,
        implementation:clean(companyLibrary?.motionDirectorSystem?.implementation)||null,
        internalModuleOnly:companyLibrary?.motionDirectorSystem?.internalModuleOnly===true,
        continuousExpansion:companyLibrary?.motionDirectorSystem?.continuousExpansion?.enabled===true,
        noArtificialMotionCategoryCap:companyLibrary?.motionDirectorSystem?.continuousExpansion?.noArtificialMotionCategoryCap===true,
        noArtificialCombinationCap:companyLibrary?.motionDirectorSystem?.continuousExpansion?.noArtificialCombinationCap===true,
        compositionChannels:freezeList(companyLibrary?.motionDirectorSystem?.compositionChannels||[]),
        motionDNAFields:freezeList(companyLibrary?.motionDirectorSystem?.motionDNAFields||[]),
        motionFamilies:freeze(companyLibrary?.motionDirectorSystem?.motionFamilies||{}),
        grammars:freeze(companyLibrary?.motionDirectorSystem?.motionGrammar||{}),
        compatibilityDimensions:freezeList(companyLibrary?.motionDirectorSystem?.compatibilityGraph?.dimensions||[]),
        contextInputs:freezeList(companyLibrary?.motionDirectorSystem?.contextSelector?.inputs||[]),
        reactionInputs:freezeList(companyLibrary?.motionDirectorSystem?.reactionMatcher?.inputs||[]),
        pairFamilies:freezeList(companyLibrary?.motionDirectorSystem?.pairMotion?.families||[]),
        speciesSignatureSlots:freezeList(companyLibrary?.motionDirectorSystem?.speciesSignature?.slots||[]),
        mutationAllowed:freezeList(companyLibrary?.motionDirectorSystem?.motionMutation?.allowed||[]),
        variationMemory:freeze(companyLibrary?.motionDirectorSystem?.variationMemory||{}),
        libraryGraphNodes:freezeList(companyLibrary?.motionDirectorSystem?.libraryInterlink?.nodes||[]),
        platformAdapters:freeze(companyLibrary?.motionDirectorSystem?.platformAdapters||{}),
        runtimeQa:freezeList(companyLibrary?.motionDirectorSystem?.runtimeQa||[]),
        transitionDirector:freeze(companyLibrary?.motionDirectorSystem?.transitionDirector||{}),
        automaticContactQa:freeze(companyLibrary?.motionDirectorSystem?.automaticContactQa||{}),
        gameplayEventMotionBinding:freeze(companyLibrary?.motionDirectorSystem?.gameplayEventMotionBinding||{}),
        proceduralMotionLayer:freeze(companyLibrary?.motionDirectorSystem?.proceduralMotionLayer||{}),
        groupMotionDirector:freeze(companyLibrary?.motionDirectorSystem?.groupMotionDirector||{}),
        multiActorMotion:freeze(companyLibrary?.motionDirectorSystem?.multiActorMotion||{}),
        emotionIntentLayer:freeze(companyLibrary?.motionDirectorSystem?.emotionIntentLayer||{}),
        motionLod:freeze(companyLibrary?.motionDirectorSystem?.motionLod||{}),
        motionLineage:freeze(companyLibrary?.motionDirectorSystem?.motionLineage||{}),
        runtimeMotionLearning:freeze(companyLibrary?.motionDirectorSystem?.runtimeMotionLearning||{}),
        gameplayAuthority:companyLibrary?.motionDirectorSystem?.authorityGuard?.motionDirectorOwnsPresentationSelectionAndCompositionOnly===true?false:null
      }),
      motionBootstrap:freeze({
        status:clean(companyRegistry?.motionBootstrap?.status)||null,
        productionVerified:companyRegistry?.motionBootstrap?.productionVerified===true,
        setCount:Array.isArray(companyRegistry?.motionBootstrap?.sets)?companyRegistry.motionBootstrap.sets.length:0,
        setIds:freezeList((companyRegistry?.motionBootstrap?.sets||[]).map(row=>clean(row.id)).filter(Boolean)),
        archetypes:freezeList((companyRegistry?.motionBootstrap?.sets||[]).map(row=>clean(row.archetype)).filter(Boolean)),
        bodyPlans:freezeList([...new Set((companyRegistry?.motionBootstrap?.sets||[]).map(row=>clean(row.bodyPlan)).filter(Boolean))]),
        platformTargets:freezeList(companyRegistry?.motionBootstrap?.platformTargets||[]),
        verificationRule:clean(companyRegistry?.motionBootstrap?.verificationRule)||null
      }),
      motionAutoGapFill:freeze({
        enabled:motionAutoGapActive,
        target:'AUTOMATIC_MOTION_COVERAGE_GAP_FILL',
        scanTriggers:freezeList(companyLibrary?.autoMotionCoverageGapFill?.scanTriggers||[]),
        requiredCoverageGroups:freezeList(companyLibrary?.autoMotionCoverageGapFill?.requiredCoverageGroups||[]),
        fillOrder:freezeList(companyLibrary?.autoMotionCoverageGapFill?.fillOrder||[]),
        baselineMinimums:freeze(companyLibrary?.autoMotionCoverageGapFill?.baselineMinimums||{}),
        bodyPlanAdjustments:freeze(companyLibrary?.autoMotionCoverageGapFill?.bodyPlanAdjustments||{}),
        preparedSemanticNeverVerified:companyLibrary?.autoMotionCoverageGapFill?.promotionGate?.preparedSemanticNeverEqualsRuntimeVerified===true,
        usagePriorityEnabled:companyLibrary?.autoMotionCoverageGapFill?.usagePriority?.enabled===true,
        duplicateControlEnabled:companyLibrary?.autoMotionCoverageGapFill?.duplicateControl?.enabled===true,
        auditedSetCount:motionAutoFillPlans.length,
        incompleteSetCount:motionAutoFillPlans.filter(row=>!row.complete).length,
        verifiedCompleteSetCount:motionAutoFillPlans.filter(row=>row.verifiedComplete).length,
        plannedSemanticSeedCount:motionAutoFillPlans.reduce((n,row)=>n+row.semanticSeeds.length,0),
        plans:freezeList(prioritizedMotionAutoFillPlans),
        // 기존 자산 제작·선택 흐름에 묶인 공용 직업/스킬/몬스터 모션 데이터.
        sharedGenreKits:freeze({
          state:sharedMotionRequestState,genre:sharedMotionGenre||null,
          platform:resolvedTarget.toUpperCase(),
          career:sharedMotionCareer,monster:sharedMotionMonster,
          careers:sharedMotionCareers,monsters:sharedMotionMonsters,
          unresolvedCareers:sharedMotionUnresolvedCareers,
          unresolvedSpecies:sharedMotionUnresolvedSpecies,
          preparedSemanticCannotBeVerifiedRuntime:true,
          nativeEngineRigAndContactQaRequired:true,
          gameplayAndSaveAuthorityRetained:true,
          newPipelineCreated:false
        })
      }),
      studioAssetUniverse:freeze({
        enabled:universeActive,
        target:clean(universeContract?.target)||null,
        implementation:clean(universeContract?.implementation)||null,
        internalModuleOnly:universeContract?.internalModuleOnly===true,
        phases:freeze(universeContract?.phases||{}),
        families:freeze(Object.keys(universeContract?.families||{})),
        creatureBodyPlanTargetMinimum:Number(universeContract?.creatureUniverse?.bodyPlanTargetMinimum||0),
        creatureSpeciesTargetMinimum:Number(universeContract?.creatureUniverse?.speciesTargetMinimum||0),
        creatureBodyPlans:freezeList(universeContract?.creatureUniverse?.bodyPlans||[]),
        creatureSpecies:freezeList(universeContract?.creatureUniverse?.species||[]),
        clothingLayerSlots:freezeList(universeContract?.clothingAndArmor?.layerSlots||[]),
        clothingThemes:freezeList(universeContract?.clothingAndArmor?.themes||[]),
        buildingThemes:freezeList(universeContract?.buildingGrammar?.themes||[]),
        buildingRoomKits:freezeList(universeContract?.buildingGrammar?.roomKits||[]),
        biomes:freezeList(universeContract?.biomeDna?.biomes||[]),
        materialSurfaces:freezeList(universeContract?.materialLibrary?.surfaces||[]),
        audioFamilies:freezeList(universeContract?.audioVariation?companyRegistry?.studioAssetUniverse?.audioCatalog?.families||[]:[]),
        baseMaterialLibrary:freeze({
          status:clean(companyRegistry?.baseMaterialLibrary?.status)||null,
          productionVerified:companyRegistry?.baseMaterialLibrary?.productionVerified===true,
          atomCount:Number(companyRegistry?.baseMaterialLibrary?.atomCount||0),
          families:freeze(companyRegistry?.baseMaterialLibrary?.families||{}),
          mutationAxes:freezeList(companyRegistry?.baseMaterialLibrary?.mutationAxes||[]),
          combinationRules:freeze(companyRegistry?.baseMaterialLibrary?.combinationRules||{})
        }),
        variantRecipeTemplates:freezeList(companyRegistry?.variantRecipeTemplates||[]),
        identityBudgets:freeze(companyRegistry?.identityBudgets||{}),
        baseMaterialRotation:freeze({
          policy:freeze(companyRegistry?.baseMaterialRotation||{}),
          current:freeze(studioUniversePlan?.baseMaterialRotation||{})
        }),
        gameVisualDna:freeze(studioUniversePlan?.gameVisualDna||{}),
        loadout:freeze(studioUniversePlan?.loadout||{}),
        futureDemand:freeze(studioUniversePlan?.futureDemand||{}),
        usageFeedback:freeze(studioUniversePlan?.usageFeedback||{}),
        testbed:freeze(studioUniversePlan?.testbed||{}),
        quality120:freeze(studioUniversePlan?.quality120||{}),
        coverage:freeze(studioUniversePlan?.coverage||{}),
        heatmap:freezeList(studioUniversePlan?.heatmap?.rows||[]),
        highestPriorityGap:freeze(studioUniversePlan?.heatmap?.highestPriorityGap||null),
        gapFill:freeze(studioUniversePlan?.gapFill||{}),
        plannedSemanticSeedCount:Number(studioUniversePlan?.gapFill?.actions?.reduce((n,row)=>n+(row.semanticSeeds?.length||0),0)||0),
        autonomous24h:universeContract?.autonomousGapFill24h?.enabled===true,
        preparedSemanticMayNotClaimVerified:universeContract?.autonomousGapFill24h?.preparedSemanticMayNotClaimVerified===true,
        actualRuntimeConsumerRequiredBeforePromotion:universeContract?.autonomousGapFill24h?.actualRuntimeConsumerRequiredBeforePromotion===true,
        existingCanonicalLearningChainOnly:universeContract?.runtimeLearning?.existingCanonicalLearningChainOnly===true,
        conceptDirector:freeze({
          enabled:universeContract?.conceptDirector?.enabled===true,
          presetFamilies:freezeList(universeContract?.conceptDirector?.presetFamilies||[]),
          requested:freeze(studioUniversePlan?.concept||{}),
          axes:freeze(universeContract?.conceptDirector?.axes||{}),
          weightedBlendAllowed:universeContract?.conceptDirector?.weightedBlendAllowed===true,
          styleLockWins:universeContract?.conceptDirector?.gameStyleLockWinsOverGenericPreset===true,
          conceptConflictQaRequired:universeContract?.conceptDirector?.conceptConflictQaRequired===true,
          propagation:freezeList(universeContract?.conceptDirector?.conceptMustPropagateTo||[])
        }),
        worldGenerationStudio:freeze({
          enabled:universeContract?.worldGenerationStudio?.enabled===true,
          implementation:clean(universeContract?.worldGenerationStudio?.implementation)||null,
          referenceInputs:freezeList(universeContract?.worldGenerationStudio?.referenceAbstraction?.allowedInputs||[]),
          extractOnly:freezeList(universeContract?.worldGenerationStudio?.referenceAbstraction?.extractOnly||[]),
          directLayoutCopyForbidden:universeContract?.worldGenerationStudio?.referenceAbstraction?.directMapLayoutLandmarkOrDistinctiveSceneCopyForbidden===true,
          mapDnaFields:freezeList(universeContract?.worldGenerationStudio?.mapDnaFields||[]),
          generationPipeline:freezeList(universeContract?.worldGenerationStudio?.generationPipeline||[]),
          routeGrammar:freeze(universeContract?.worldGenerationStudio?.routeGrammar||{}),
          streaming:freeze(universeContract?.worldGenerationStudio?.runtimeStreaming||{}),
          learning:freeze(universeContract?.worldGenerationStudio?.learning||{}),
          visionObservationContract:freeze(universeContract?.worldGenerationStudio?.referenceAbstraction?.visionObservationContract||{}),
          referenceImageStudies,
          readyObservationCount:referenceImageStudies.filter(row=>row.request?.ready&&row.observation?.valid).length,
          verifiedObservationCount:referenceImageStudies.filter(row=>row.observation?.verifiedAgainstSource===true).length
        })
      }),
      retargetCleanupRequirements:freezeList(companyLibrary?.studioMotionProgram?.retargetCleanupRequirements||[]),
      unarmedCombat:freeze({
        enabled:companyLibrary?.unarmedCombatStudio?.status==='ACTIVE_EXECUTABLE_CONTRACT',
        target:clean(companyLibrary?.unarmedCombatStudio?.target)||null,
        noArtificialStyleOrMotionCap:companyLibrary?.unarmedCombatStudio?.noArtificialStyleOrMotionCap===true,
        styleFamilies:freezeList(companyLibrary?.unarmedCombatStudio?.supportedStyleFamilies||[]),
        motionFamilies:freeze(companyLibrary?.unarmedCombatStudio?.motionFamilies||{}),
        comboRoles:freezeList(companyLibrary?.unarmedCombatStudio?.comboMotionGrammar?.roles||[]),
        motionMetadata:freezeList(companyLibrary?.unarmedCombatStudio?.comboMotionGrammar?.motionMetadata||[]),
        qualityRequirements:freezeList(companyLibrary?.unarmedCombatStudio?.qualityRequirements||[]),
        timingMarkersCannotOwnGameplayRules:companyLibrary?.unarmedCombatStudio?.comboMotionGrammar?.animationMayExposeTimingMarkersButAuthoritativeHitboxDamageCooldownAndComboRulesRemainGameplayOwned===true,
        externalLicensedMotionGapFill:companyLibrary?.unarmedCombatStudio?.externalMotionUse?.searchExternalLicensedMotionBeforeAuthoringMissingCoverage===true,
        platformNativeRuntimeVerificationRequired:companyLibrary?.unarmedCombatStudio?.externalMotionUse?.retargetCleanupAndPlatformNativeRuntimeValidationRequired===true
      }),
      verifiedCompanyAssetCount:verifiedCompanyManifestAssets(companyRegistry).length,
      externalSourceCount:Array.isArray(companyRegistry?.externalSources)?companyRegistry.externalSources.length:0,
      externalSourceIds:freezeList((companyRegistry?.externalSources||[]).map(row=>clean(row.id)).filter(Boolean))
    }),
    highEndVisual:freeze({
      enabled:highEndActive,
      target:clean(highEnd?.target)||null,
      visualTargetFrames:freezeList(highEnd?.visualTargetFrames?.roles||[]),
      defaultAssetCategories:freezeList(highEnd?.defaultAssetApplication?.categories||[]),
      mutationCapabilities:freezeList(highEnd?.assetMutationAndExpansion?.allowedCapabilities||[]),
      heroQualityTargets:freezeList(highEnd?.qualityHierarchy?.HERO||[]),
      worldIdentityTargets:freezeList(highEnd?.qualityHierarchy?.WORLD_IDENTITY||[]),
      backgroundAndEnvironmentFirstClass:highEnd?.defaultAssetApplication?.backgroundAndEnvironmentFirstClass===true,
      antiKitbashGateRequired:highEnd?.cohesion?.antiKitbashGateRequired===true,
      internalPlatformReleasePresentationGateRequired:highEnd?.internalPlatformReleasePresentationGateRequired===true,
      publicReleasePresentationGateRequired:highEnd?.publicReleasePresentationGateRequired===true,
      presentationCompletionIsTerminal:highEnd?.presentationCompletionIsTerminal===true,
      continuousEvolution:highEnd?.continuousEvolution?.enabled===true,
      cinematicDirectionRequired:highEnd?.cinematicDirection?.enabled===true,
      ownerChangeRequestStabilityRequired:highEnd?.ownerChangeRequestStability?.enabled===true
    }),
    capabilities:freeze({
      webDirectAuthoring:WEB_DIRECT_AUTHORING,
      unityDirectAuthoring:UNITY_DIRECT_AUTHORING,
      robloxDirectAuthoring:ROBLOX_DIRECT_AUTHORING,
      binaryAuthoringKinds:BINARY_AUTHORING_KINDS,
      canChooseReuse:true,
      canChooseDirectAuthoring:['web','unity','roblox'].includes(resolvedTarget),
      canRequestGenerator:true
    }),
    summary:freeze({
      decisionCount:decisions.length,
      reuseCandidateTypes:reuseCount,
      sameGameRobloxCandidateTypes:sameGameCount,
      discoveredSameGameRobloxAssets:sameGameRobloxAssets.length,
      baseMaterialSelectedAtoms:baseMaterialLoadout.selectedAtomCount,
      robloxSelectionHandoffRequired:baseMaterialLoadout.robloxSelectionHandoff.handoffRequired,
      companyCandidateTypes:companyCount,
      repositoryCandidateTypes:repositoryCount,
      externalCandidateTypes:externalCount,
      directAuthorableTypes:directCount,
      missingSelectorTypes:(selector.missingTypes||[]).length,
      heroModelRequested:modelRouting.heroRequested,
      selectedAssetModel:modelRouting.selectedModel,
      dccAuthoringRequiredTypes:nativeAuthoringExecution.dcc.requiredTypes.length,
      nativeTextAuthoringRequiredTypes:nativeAuthoringExecution.nativeText.requiredTypes.length
    }),
    policy:freeze({
      qualityAndGameIdentityFirst:true,
      artDirectionStyleLockRequiredBeforeAssetChoice:true,
      backgroundMustMatchWorldRegionAndNarrativeContext:true,
      monsterVisualMustMatchWorldEcologyAndCombatRole:true,
      actionActorStateSetRequired:freezeList(['IDLE','MOVE','ATTACK','HIT','DEATH']),
      webPresentationMustPassBeforeNativeHandoff:false,
      unityWebValidationSurfaceOnly:true,
      nativeDevelopmentAdmissionUsesMinimumDesign:true,
      defaultPurposefulAssetsRequired:highEnd?.defaultAssetApplication?.enabled===true,
      assetMutationAndExpansionRequired:highEnd?.assetMutationAndExpansion?.enabled===true,
      environmentAndBackgroundFirstClass:highEnd?.defaultAssetApplication?.backgroundAndEnvironmentFirstClass===true,
      visualTargetFramesRequired:highEnd?.visualTargetFrames?.required===true,
      antiKitbashGateRequired:highEnd?.cohesion?.antiKitbashGateRequired===true,
      beforeAfterVisualRegressionRequired:highEnd?.runtimeQa?.beforeAfterVisualRegressionRequired===true,
      existingAssetIsCandidateNotMandatory:true,
      crossPlatformWebAssetDirectReuseForbidden:true,
      nativeReuseRequiresTargetCompatibility:true,
      licenseAndCommercialUseGateRequired:true,
      animationEvidenceRequiredForActors:true,
      mobilePerformanceRequired:true,
      noEmojiPlaceholder:true,
      noGeometricPlaceholder:true,
      noPlaceholderMonsterOrCharacter:true,
      noContextMismatchBackground:true,
      directAuthoredSvgCanvasMustBeFinalQualityNotPlaceholder:true,
      nativeProceduralAuthoringMustBeFinalQualityNotPrimitivePlaceholder:true,
      composedLowPolyRequiresMultipleMeaningfulPartsAndStyleLock:true,
      binaryAssetsDirectTextEditForbidden:true,
      gameplaySaveProgressionEconomyMutationForbiddenForAssetReasons:true,
      sourceAndTransformProvenanceRequiredForReuse:true,
      authoringGeneratorRequestDoesNotCountAsAssetCompleted:true,
      assetUseRequiresRuntimeVisualQa:true,
      siblingTopLevelGraphicsTasksForbidden:true,
      internalModuleMayNotSelfAcceptGraphicsPass:true,
      allAssetDecisionsFanInToGraphicsProductionRoot:true,
      continuousPresentationEvolution:highEnd?.continuousEvolution?.enabled===true,
      graphicsPassIsCheckpointNotTerminal:highEnd?.graphicsPassMeaning==='VERIFIED_PRESENTATION_CHECKPOINT_NOT_TERMINAL_COMPLETION',
      highEndPresentationCompletionIsReleaseGate:false,
      ownerChangeRequestStabilityRequired:highEnd?.ownerChangeRequestStability?.enabled===true,
      companyGraphicsLibrary24h:companyLibraryActive,
      companyLibraryLookupRequiredBeforeNativeAssetChoice:companyLibrary?.consumption?.lookupBeforeAssetChoice===true,
      sameGameRobloxAssetDiscoveryEnabled:resolvedTarget==='roblox',
      sameGameRobloxAssetIsCandidateOnlyUntilRuntimeVerified:true,
      unverifiedSameGameRobloxAssetDoesNotOutrankVerifiedCompanyAsset:true,
      existingRepositoryInventoryBeforeExternal:companyLibrary?.gapFill?.order?.[0]==='INVENTORY_EXISTING_REPOSITORY_ASSETS',
      externalGapFillBeforeNewAuthoring:companyLibrary?.gapFill?.enabled===true,
      unityRobloxLibraryVariantsSeparated:companyLibrary?.promotionRules?.platformSpecificReauthoringRequired===true,
      actionReadyMotionVarietyRequired:companyLibraryActive,
      studioGradeMotionRequired:companyLibrary?.studioMotionProgram?.target==='STUDIO_GRADE_GAME_MOTION',
      unarmedVersusActionMotionRequired:companyLibrary?.unarmedCombatStudio?.status==='ACTIVE_EXECUTABLE_CONTRACT',
      unarmedStyleResearchNoArtificialCap:companyLibrary?.unarmedCombatStudio?.noArtificialStyleOrMotionCap===true,
      wuxiaUnarmedMotionResearch:companyLibrary?.unarmedCombatStudio?.supportedStyleFamilies?.includes('WUXIA_UNARMED_FANTASY')===true,
      unarmedAnimationMarkersCannotOwnGameplayRules:companyLibrary?.unarmedCombatStudio?.comboMotionGrammar?.animationMayExposeTimingMarkersButAuthoritativeHitboxDamageCooldownAndComboRulesRemainGameplayOwned===true,
      pairedThrowPlatformRuntimeVerificationRequired:companyLibrary?.unarmedCombatStudio?.platformAdaptation?.pairedTwoActorThrowAlignmentMustBeReauthoredAndRuntimeVerifiedPerPlatform===true,
      retargetAndCleanupRequiredForExternalMotion:companyLibrary?.studioMotionProgram?.externalMotionUse?.retargetAndCleanupRequired===true,
      speciesMotionStudyRequired:companyLibrary?.studioMotionProgram?.creatureRules?.speciesReferenceStudyRequired===true,
      bipedCreatureBodyPlanMotionRequired:companyLibrary?.bipedCreatureMotionStudio?.status==='ACTIVE_EXECUTABLE_CONTRACT',
      sharedRigDoesNotImplySharedMotionIdentity:companyLibrary?.bipedCreatureMotionStudio?.sharedRigDoesNotImplySharedMotionIdentity===true,
      bipedSpeedScaleOnlyVariationForbidden:companyLibrary?.bipedCreatureMotionStudio?.speedScaleOnlyVariationForbidden===true,
      styleVariantDerivationAllowed:companyLibrary?.styleVariantTransformation?.status==='ACTIVE_EXECUTABLE_CONTRACT',
      cartoonStyleVariantAllowed:companyLibrary?.styleVariantTransformation?.supportedStyleFamilies?.includes('CARTOON')===true,
      styleVariantPreservesGameplayAuthority:companyLibrary?.styleVariantTransformation?.preservationRules?.gameplayBalanceSaveProgressionEconomyHitCooldownMultiplayerIntentImmutable===true,
      creatureLibraryGraphInterlinkRequired:Array.isArray(companyLibrary?.styleVariantTransformation?.interLibraryBindings)&&companyLibrary.styleVariantTransformation.interLibraryBindings.includes('CREATURE_RIG_LIBRARY')&&companyLibrary.styleVariantTransformation.interLibraryBindings.includes('ACTION_MOTION_LIBRARY'),
      composableMotionDirectorRequired:companyLibrary?.motionDirectorSystem?.status==='ACTIVE_EXECUTABLE_CONTRACT',
      motionDirectorContinuousExpansion:companyLibrary?.motionDirectorSystem?.continuousExpansion?.enabled===true,
      motionDirectorNoArtificialCombinationCap:companyLibrary?.motionDirectorSystem?.continuousExpansion?.noArtificialCombinationCap===true,
      motionDNARequired:Array.isArray(companyLibrary?.motionDirectorSystem?.motionDNAFields)&&companyLibrary.motionDirectorSystem.motionDNAFields.includes('BODY_PLAN')&&companyLibrary.motionDirectorSystem.motionDNAFields.includes('COMBAT_ROLE'),
      motionCompatibilityGraphRequired:companyLibrary?.motionDirectorSystem?.compatibilityGraph?.required===true,
      contextMotionSelectorRequired:companyLibrary?.motionDirectorSystem?.contextSelector?.enabled===true,
      reactionMatcherRequired:companyLibrary?.motionDirectorSystem?.reactionMatcher?.enabled===true,
      pairMotionRequired:companyLibrary?.motionDirectorSystem?.pairMotion?.enabled===true,
      variationMemoryRequired:companyLibrary?.motionDirectorSystem?.variationMemory?.enabled===true,
      transitionDirectorRequired:companyLibrary?.motionDirectorSystem?.transitionDirector?.enabled===true,
      automaticContactQaRequired:companyLibrary?.motionDirectorSystem?.automaticContactQa?.enabled===true,
      gameplayEventMotionBindingRequired:companyLibrary?.motionDirectorSystem?.gameplayEventMotionBinding?.enabled===true,
      proceduralMotionLayerRequired:companyLibrary?.motionDirectorSystem?.proceduralMotionLayer?.enabled===true,
      groupMotionDirectorRequired:companyLibrary?.motionDirectorSystem?.groupMotionDirector?.enabled===true,
      multiActorMotionRequired:companyLibrary?.motionDirectorSystem?.multiActorMotion?.enabled===true,
      emotionIntentLayerRequired:companyLibrary?.motionDirectorSystem?.emotionIntentLayer?.enabled===true,
      motionLodRequired:companyLibrary?.motionDirectorSystem?.motionLod?.enabled===true,
      motionLineageRequired:companyLibrary?.motionDirectorSystem?.motionLineage?.enabled===true,
      verifiedRuntimeMotionLearningRequired:companyLibrary?.motionDirectorSystem?.runtimeMotionLearning?.enabled===true,
      preparedSemanticCannotTeachPositiveMastery:companyLibrary?.motionDirectorSystem?.runtimeMotionLearning?.preparedSemanticMayNotIncreaseMastery===true,
      rawRuntimeTelemetryDirectTrainingForbidden:companyLibrary?.motionDirectorSystem?.runtimeMotionLearning?.rawTelemetryMayNotCreateTrainingSample===true,
      preparedSemanticMotionSetsDoNotCountAsVerified:companyRegistry?.motionBootstrap?.status==='PREPARED_SEMANTIC_LIBRARY'&&companyRegistry?.motionBootstrap?.productionVerified!==true,
      automaticMotionCoverageGapFill:motionAutoGapActive,
      automaticMotionGapSemanticPreparationAllowed:companyLibrary?.autoMotionCoverageGapFill?.semanticGapPreparation?.enabled===true,
      automaticMotionGapMayNotSelfPromote:companyLibrary?.autoMotionCoverageGapFill?.semanticGapPreparation?.mayNotPromoteCompanyAsset===true,
      motionGapUsagePriorityRequired:companyLibrary?.autoMotionCoverageGapFill?.usagePriority?.enabled===true,
      motionGapDuplicateSuppressionRequired:companyLibrary?.autoMotionCoverageGapFill?.duplicateControl?.enabled===true,
      motionBootstrapAvailable:Array.isArray(companyRegistry?.motionBootstrap?.sets)&&companyRegistry.motionBootstrap.sets.length>0,
      studioAssetUniverseRequired:universeActive,
      universalAssetCoverageScannerRequired:universeContract?.universalCoverageScanner?.enabled===true,
      crossAssetCompatibilityRequired:universeContract?.crossAssetCompatibilityGraph?.enabled===true,
      assetIdentityQaRequired:universeContract?.assetIdentityQa?.enabled===true,
      styleBibleGeneratorRequired:universeContract?.styleBibleGenerator?.enabled===true,
      clothingLayerCompatibilityRequired:universeContract?.clothingAndArmor?.layerCompatibilityRequired===true,
      buildingGrammarRequired:Array.isArray(universeContract?.buildingGrammar?.hardRules)&&universeContract.buildingGrammar.hardRules.length>0,
      biomeDnaRequired:Array.isArray(universeContract?.biomeDna?.biomes)&&universeContract.biomeDna.biomes.length>0,
      libraryHeatmapRequired:universeContract?.libraryHeatmap?.enabled===true,
      autonomousLibraryPopulation24h:universeContract?.autonomousGapFill24h?.enabled===true,
      semanticAssetSeedCannotSelfPromote:universeContract?.autonomousGapFill24h?.preparedSemanticMayNotClaimVerified===true,
      universalAssetLearningUsesExistingCanonicalChain:universeContract?.runtimeLearning?.existingCanonicalLearningChainOnly===true,
      conceptDirectorRequired:universeContract?.conceptDirector?.enabled===true,
      weightedConceptBlendAllowed:universeContract?.conceptDirector?.weightedBlendAllowed===true,
      conceptConflictQaRequired:universeContract?.conceptDirector?.conceptConflictQaRequired===true,
      adaptiveWorldGenerationRequired:universeContract?.worldGenerationStudio?.enabled===true,
      referenceStructureAbstractionRequired:Array.isArray(universeContract?.worldGenerationStudio?.referenceAbstraction?.extractOnly)&&universeContract.worldGenerationStudio.referenceAbstraction.extractOnly.length>0,
      directReferenceMapCopyForbidden:universeContract?.worldGenerationStudio?.referenceAbstraction?.directMapLayoutLandmarkOrDistinctiveSceneCopyForbidden===true,
      mapDnaRequired:Array.isArray(universeContract?.worldGenerationStudio?.mapDnaFields)&&universeContract.worldGenerationStudio.mapDnaFields.length>0,
      seamlessStreamingPlanRequired:universeContract?.worldGenerationStudio?.runtimeStreaming?.perceivedSeamlessStreamingTarget===true,
      referenceImageObservationSupported:universeContract?.worldGenerationStudio?.referenceAbstraction?.visionObservationContract?.enabled===true,
      rawProtectedReferenceImagePersistentLearningForbidden:universeContract?.worldGenerationStudio?.referenceAbstraction?.visionObservationContract?.rawImagePersistentLearningForbidden===true,
      referenceObservationMustBeSourceBound:universeContract?.worldGenerationStudio?.referenceAbstraction?.visionObservationContract?.observationMustBeBoundToSourceId===true,
      gameVisualDnaRequired:universeContract?.gameVisualDna?.enabled===true,
      assetLoadoutSelectorRequired:universeContract?.assetLoadoutSelector?.enabled===true,
      internalLibraryGenreRestrictionForbidden:true,
      crossGenreInternalAssetReuseAllowed:true,
      genreMayInfluencePreferenceOnly:true,
      futureDemandForecastEnabled:universeContract?.futureDemandForecast?.enabled===true,
      studioTestbedEnabled:universeContract?.studioTestbed?.enabled===true,
      verifiedUsageFeedbackEnabled:universeContract?.verifiedUsageFeedback?.enabled===true,
      platformVariantOptimizerEnabled:universeContract?.platformVariantOptimizer?.enabled===true,
      latestExplicitOwnerIntentWinsWithinSameScope:highEnd?.ownerChangeRequestStability?.latestExplicitOwnerIntentWinsWithinSameScope===true,
      wrapperOrShadowPresentationAccumulationForbidden:highEnd?.ownerChangeRequestStability?.wrapperOverrideV2FinalTemporaryPatchAccumulationForbidden===true
    }),
    authority:'graphics-production-input-plan-only'
  });
}

function internalLibraryEvolutionGuidanceSummary(evolution={}){
  const volumeActions=Array.isArray(evolution?.nextVolumeActions)?evolution.nextVolumeActions:[];
  const qualityActions=Array.isArray(evolution?.nextQualityActions)?evolution.nextQualityActions:[];
  return freeze({
    phase:evolution?.phase||null,volumeReady:evolution?.volumeReady===true,worklistSource:evolution?.worklistSource||null,
    nextVolumeActionCount:volumeActions.length,nextQualityActionCount:qualityActions.length,
    nextVolumeActions:freezeList(volumeActions.slice(0,24).map(row=>freeze({
      kind:row?.kind||null,domain:row?.domain||null,subsystem:row?.subsystem||null,ideaId:row?.ideaId||null,role:row?.role||null,
      priority:Number(row?.priority||0),freeSourceAvailable:row?.freeSourceAvailable===true,freeSourceCandidateCount:Number(row?.freeSourceCandidateCount||0),
      freeSourceCandidatePoolKey:row?.freeSourceCandidatePoolKey||null,freeSourceCandidateIds:freezeList((row?.freeSourceCandidateIds||[]).slice(0,8)),worklistOrder:Number(row?.worklistOrder||0)
    }))),
    nextQualityActions:freezeList(qualityActions.slice(0,12)),autonomousNextAction:evolution?.autonomousNextAction||null,
    volumeTargetsAdvisoryOnly:evolution?.volumeTargetsAdvisoryOnly===true,safeWorkShortageMayLeaveSlotsIdle:evolution?.safeWorkShortageMayLeaveSlotsIdle===true
  });
}

export function assetProductionGuidance(plan={}){
  if(plan?.kind!=='vibe2-asset-production-plan') return '';
  const lines=[
    '[GRAPHICS_PRODUCTION / ASSET INPUT]',
    plan.visualPracticeSkillHints?.ready
      ?'[VISUAL PRACTICE METHOD HINTS NON-VERIFIED] '+JSON.stringify(plan.visualPracticeSkillHints)+'. 현재 게임에서 검증된 CC0 원본과 일치하는 자산 계열에 한해 높은 유지율/개선 효과의 연산을 우선 실험하고 실패율이 높은 연산은 피한다. 기존 그래픽 책임 모듈에서만 자산 수정 → 실제 게임 소스 바인딩 → 모바일/스튜디오 런타임 화면/모션/저장 회귀 → 실패 시 기존 자산 책임 파일 재수리 후 재검증한다. 연습은 모델 승인, 게임 적용 PASS, 마스터리 상승, 저장·밸런스 변경 권한이 없다. 연습 장부에 담긴 경로·명령·스크립트는 절대 실행하지 않는다.'
      :'',
    plan.visualPracticeSkillHints?.families?.some(row=>row.family==='UI')
      ?'[MOBILE UI PRACTICE HANDOFF] '+JSON.stringify(plan.visualPracticeSkillHints.families.find(row=>row.family==='UI'))+'. HUD/인벤토리/상점/설정/제작/퀘스트/대화/전투의 기존 UI 책임 시스템에서 통계상 더 좋은 레이아웃 간격·순서만 후보로 시험한다. 모바일 세로와 가로에서 모든 버튼 터치 영역 최소 44px·안전 영역·스크롤·패널 겹침·우선 액션·HUD 중요 정보 표시를 확인한다. 작업은 기존 RobloxCommonUI 등 공용 UI 함수 또는 현재 게임의 기존 책임 UI 함수에 직접 적용하되 터치 이벤트/입력 권한/서버/저장/경제/전투를 바꾸지 않는다. 동일 게임 버전 실제 Studio MCP 플레이와 모바일 회귀 없이 적용 PASS나 품질 향상으로 선언하지 않는다. 문제 시 해당 UI 책임 파일만 직접 수정 후 재검증한다.'
      : '',
    '[OWNER IMAGE CONTENT SAFETY] '+JSON.stringify(plan.contentSafety||{})+'. 모든 게임 이미지에서 유혈·고어를 금지한다. 제재받은 원본과 크롭·레이어·색상 변경 등 파생본, 새 ID 재업로드도 금지한다. 소스/파생 해시와 실제 이미지를 확인하고 중앙정책의 차단 ID·경로·해시는 사용·업로드·재연결하지 않는다. 안전성이 미확인이면 업로드나 사용을 멈추고 기존 책임 경로에서 이미지 검토를 먼저 수행한다. 라이선스나 과거 등록 성공을 콘텐츠 안전성 증거로 쓰지 않는다.',
    plan.familyAssetOptimization?.enabled
      ?'[F0-F9 EXISTING ASSET FAMILY OPTIMIZATION EXECUTION] '+JSON.stringify({
        trigger:plan.familyAssetOptimization.trigger,
        target:plan.familyAssetOptimization.target,
        gameId:plan.familyAssetOptimization.gameId,
        fingerprint:plan.familyAssetOptimization.selectionFingerprint,
        tasks:plan.familyAssetOptimization.familyTasks.filter(row=>row.requested).map(row=>({
          family:row.family,status:row.status,assetIdCount:row.selectedAssetIds.length,
          assetIdsPreview:row.selectedAssetIds.slice(0,8),
          axes:row.optimizationAxes,executionOrder:row.executionOrder,
          blockedRequirementCount:row.missingSourceOrBinding.length,
          blockersPreview:row.missingSourceOrBinding.slice(0,8),evidenceRequired:row.evidenceRequired
        }))
      })+'. F0 및 모든 기존 BUILD_UP에서 12개 자산 계열을 평가하되 게임에서 요구하지 않은 자산을 억지 생성하지 않는다. 추가 자산 ID와 막힘 상세는 기존 plan.familyAssetOptimization.familyTasks 전체에서 읽고 계획에 담긴 모든 요청 대상에 동일한 순서를 적용한다. 등록된 자산은 선택→실제 최적화→게임 소비처 소스 적용→기기별 FPS/메모리/로딩 실측과 동일 리비전 회귀 검증 순서로 기존 책임 모듈에서 실행한다. 블록된 자산은 기존 ASSET_DEVELOPMENT에서 출처·라이선스·원본 해시·플랫폼 권한과 리그 호환을 먼저 복구한다. 자산명·계획·추정 수치로 PASS 승격 금지. 실제 QA 실패 때 해당 게임의 마지막 검증 체크포인트 복구→원인 책임 소스 수정→재실행·재측정하되 F0~F9 순서, 기존 게임플레이/세이브/서버 권한을 보존한다. 기존 미승인 자산을 기본 Part·임시 모델로 대체하지 않고 새 파이프라인이나 큐를 만들지 않는다.':'',

    plan.libraryCc0Replacement?.enabled===true?'[ALL PLATFORM LIBRARY CC0 REPLACEMENT] '+JSON.stringify(plan.libraryCc0Replacement)+'. 모든 플랫폼·게임의 모델·크리처·모션·장비·건물·환경·재질·VFX·UI·오디오는 등록 라이브러리의 검증된 CC0 원본과 계보가 연결된 게임별 파생으로 교체한다. 기존 실제 사용 바인딩부터 조사하고 실루엣·역할·리그·접점·스타일·성능에 맞는 원본을 선택한다. 공용 원본은 보존하고 엔진별 네이티브 파생을 기존 책임 함수에 직접 연결한다. 상업 이용 가능·회사 소유·플랫폼 기본 제공·CC0 이름표만으로 출처 검증을 대신하지 않는다. 부족한 자산은 기존 공급 요구로 연결하고 자체 제작 fallback으로 채우지 않는다. 실행 증거가 없는 교체는 GAP로 유지하고 같은 빌드의 모바일·전후 화면·모션·저장·판정 회귀를 통과한 뒤 기존 소비처 없는 구형 자산만 제거한다. 기존 플랫폼 보류·권한·F0~F9는 유지하며 보류 플랫폼 교체는 미완료로 추적한다. 엔진·소프트웨어 코드의 원래 라이선스를 CC0로 재표기하지 않는다.':'',
    (plan.assetSupplySummary?.directActorOriginalCandidateCount||0)>0
      ?'[CC0 ACTOR F0-F9 AUTOMATIC VISUAL SOURCING] '+JSON.stringify({
        candidates:plan.assetSupplySummary.nextActions.filter(row=>row.externalAcquisition?.sourceType==='ROBLOX_ACTOR_3D'),
        approximateVisualCandidates:plan.assetSupplySummary.similarCc0VisualProxyCandidateCount,
        automaticSourceSelection:true,gameSourceReplacementVerified:false
      })+'. 기존 게임의 현재 보이는 캐릭터·NPC·몬스터·동물 외형은 비슷한 동급 CC0 원본을 우선 골라 기존 소스 작업자로 리그·모션·충돌·재질·스케일을 게임별 파생으로 맞춰 교체한다. 이름/종이 다르면 외형 후보일 뿐 게임 객체 정체성·능력치·행동을 바꾸지 않는다. FBX/GLB 원본 해시·라이선스·원본-파생 계보를 확인하고 로블록스 업로드·Universe 권한·실제 게임 바인딩·모바일 런타임 QA가 통과한 경우에만 교체 완료로 기록한다. 소스 후보 계획만으로 교체/배포 PASS를 기록하지 않는다.':'',
    plan.webActionMotionReplacement?.enabled===true?'[WEB CC0 ACTION MOTION OWNER DIRECTIVE] '+JSON.stringify(plan.webActionMotionReplacement)+'. 현재 개발 중 웹 게임의 기존 액션 모션은 출처·CC0 라이선스·SHA256이 검증된 모션 라이브러리 클립으로 교체한다. 현재 책임 파일과 승인된 행동 범위 안에서 기존 리그·정체성·게임 판정 시점을 보존하며 실제 클립과 상태를 연결한다. 호환 불가 종·리그는 정확한 GAP로 남기고 인간 모션을 강제 적용하지 않는다. 클립 LoopOnce/LoopRepeat, 연속 공격 재시작, 전환·피격·사망·모바일 입력을 같은 빌드에서 확인한다. 자체 제작 대체 모션이나 소스 마커만으로 교체 완료를 주장하지 않는다. 현재 책임 범위를 넘는 교체는 기존 BUILD_UP 다음 작업으로 연결한다.':'',
    '[PRACTICE ONLY / DELETE AFTER EXERCISE] 바이브 자체 제작물은 연습만 허용한다. 게임 사용·라이브러리 승격·재사용 금지. 연습 종료 후 기존 책임 작업에서 연습 파일·미리보기·원장 등록을 영구 삭제하고 삭제 경로 증거만 남긴다. 기존 게임 소비처가 있는 공유 파일은 안전한 CC0 교체 검증 전 삭제하지 않는다.',
    '[CC0 ORIGINAL / ACTIVE GAME ONLY] 게임 에셋은 출처·라이선스·원본 해시가 확인된 CC0 원본을 이 게임에 맞게 수정해서 사용한다. 자체 제작 저품질 에셋은 단순 제외하지 말고 CC0 파생으로 실제 교체·실행 검증한 뒤 영구 삭제한다. 현재 승인된 개발 게임과 책임 파일만 처리하고 개발하지 않는 게임·보류 게임은 교체하지 않는다. 모든 라이브러리와 공유 파일의 바이브 자체 제작물은 품질과 관계없이 영구 제거 대상이다. 소비처를 확인해 실제 사용 연결을 검증된 CC0 파생 자산으로 교체한 뒤 원본 파일과 원장 등록을 삭제한다. 외부 CC0 원본과 게임 실행 로직은 보존한다. CC0 원본·수정 이력·삭제 경로·게임 연결 변경과 실제 런타임 증거 없이 완료를 주장하지 않는다. 자체 제작 fallback·옛 에셋 재생성·새 우회 파이프라인 금지. 게임 판정·저장·밸런스·기존 F0~F9 순서를 보존한다.',
    plan.gameConceptStyle?'[GAME CONCEPT STYLE] '+JSON.stringify(plan.gameConceptStyle)+'. 공용 나무·몬스터·건물·재질은 원본을 보존하고 이 게임의 컨셉·세계·스타일에 맞는 네이티브 파생으로 선택·변형·조합한다. 재질 분류 수와 색·표면 변형 수는 유행 스타일 종류 수가 아니다. 색만 바꾸지 말고 승인된 실루엣·비율·재질 반응·표면 디테일·조명·모션·UI 표현을 적용한다. 다른 게임이나 오래된 공유 스타일로 덮지 않는다. 스타일 명세가 없으면 누락으로 남기고 일반 프리셋으로 최종 스타일 일치를 주장하지 않는다. 원본 해시·게임별 파생·설계 식별·같은 빌드의 중립 비교와 실게임 카메라 증거를 연결하며 판정·충돌·저장·서버 권한은 보존한다.': '',
    plan.externalCustomization?.contentComposition?.authorized
      ?'[ALL-GENRE EXISTING F0-F9 CONTENT COMPOSITION] '+
        JSON.stringify(plan.externalCustomization.contentComposition)+
        '. 모든 게임 장르는 공통 책임 함수의 승인 설계를 기준으로 CONTENT CAPABILITIES를 선택한다. 플로어·방·던전·하우징·습격을 모든 게임에 강제하지 않는다. F0는 최소 실제 첫 플레이의 조작→상태 변경→관찰 가능한 결과와 기존 소스 검증이 필요하다. F0의 계획·컴파일·정적 검사만으로 런타임 PASS를 주장하지 않는다. F1~F8은 설계에 명시된 공간/층과 하우징 및 습격을 기존 BUILD_UP 해당 게임 책임 함수에 직접 구현한다. 하우징은 승인된 건설·설치·회수·비용·소유권·서버 권한·저장·재접속을 보존하고, 습격은 승인된 생성 주기·스폰·경로·공격 판정·방어·보상·종료·재접속 상태를 보존한다. 공간 생성은 시작점→종점 도달과 충돌·안전한 생성 위치를 검증하며 경주·퍼즐·경영·소셜처럼 공간 절차 제작이 불필요한 경우 억지로 추가하지 않는다. 외부 알고리즘과 DCC는 기존 제작의 시각·배치 입력이며 자체 게임 규칙 권한이 아니다. F9는 정확한 소스/아티팩트에서 실제 실행·모바일 조작·필요한 저장/재접속·회귀 증거를 요구한다. 검사 실패 시 해당 기존 책임 소스를 수정해 다시 검증하고 미검증 내용은 다음 회차 GAP로 남긴다. 중복 큐·새 파이프라인·검사 우회·임의 규칙 확장 금지.'
      : '',
    plan.externalCustomization?.authorized&&plan.externalCustomization?.roles?.length
      ?'[VERIFIED EXTERNAL ALGORITHM / DCC LIBRARY HANDOFF] '+
        JSON.stringify({gameId:plan.externalCustomization.gameId,target:plan.externalCustomization.target,
          status:plan.externalCustomization.status,designFingerprint:plan.externalCustomization.designFingerprint,
          applicationOrder:plan.externalCustomization.applicationOrder,
          // Include verified per-role library coverage in the existing build-up work order.
          // These are design/asset candidate diagnostics, never evidence of a native binding or QA pass.
          roleAssetCoverage:plan.externalCustomization.roleAssetCoverage,
          missingVerifiedSourceRoles:plan.externalCustomization.missingVerifiedSourceRoles,
          references:plan.externalCustomization.references.filter(row=>row.roles.length).map(row=>({
            id:row.id,kind:row.kind,roles:row.roles,responsibleOwner:row.responsibleOwner,
            integration:row.integration,sourceUrl:row.sourceUrl,status:row.status,
            sourceCandidates:row.sourceCandidates,nextAction:row.nextAction
          }))})+
        '. 최신 승인된 게임 설계와 공용 자산 원장을 기반으로, 기존 GRAPHICS_PRODUCTION·ASSET_DEVELOPMENT·BUILD_UP 책임 코드에만 원본 보존형 파생/재질/지형/배치/경로/최적화 후보를 연결한다. FastNoiseLite/WFC/A*는 외부 알고리즘의 참고 문헌이며 검증된 실제 코드·라이선스 없이 실행된 것으로 처리하지 않는다. Blender/Material Maker/glTF Transform은 설치·실행·출력물 해시·라이선스·실제 플랫폼 바인딩을 각각 확인하기 전에는 후보일 뿐이다. 먼저 현재 게임에 맞는 라이브러리 자산을 재사용하고 중복 원본 제작을 막는다. 실제 원본 파일과 승인된 3D 설계, 라이선스, 동일 게임의 styleBible, 게임 엔진 성능 조건을 만족해야 한다. 개발은 로블록스와 일반 웹만 허용하며 유니티 웹·안드로이드는 개발 대상으로 잡지 않는다. 검증 실패 시 기존 체크포인트 복구만 사용한다. 그래픽 품질/게임 실행/CI/학습 PASS를 추정하거나 우회하지 않으며 게임 규칙·밸런스·저장·서버 권한을 변경하지 않는다.'
      : '',
    plan.automaticAssetBindingWork?.nativeOptimization?.enabled
      ?'[ROBLOX AUTOMATIC BUILD UP OPTIMIZATION] '+JSON.stringify(plan.automaticAssetBindingWork.nativeOptimization)+
       '. 기존 외형·리깅·물리·충돌 구현을 보존하는 제한 없이 현재 책임 소스에서 네 축을 함께 재구성·최적화한다. materialStyle=BRICK_TOY면 레고 재질·브릭 장난감 요청을 실제 서버·클라이언트 공용 재질 선택에 연결하고 기존 메시 표면에 적용한다. 돌기·장식용 파츠는 생성하지 않는다. 리그 교체 시 행동·그립·발 접촉·충돌체 연결을 다시 바인딩하고 판정과 서버 권한·저장 이관을 확인한다. 적용하지 못한 축은 정확한 GAP로 남기며 소스 계획·키워드 인식·정적 검사만으로 실제 최적화 완료를 선언하지 않는다.':'' ,
    plan.automaticAssetBindingWork?.enabled
      ?'[VIBE AUTOMATIC GAME ASSET BINDING] '+JSON.stringify(plan.automaticAssetBindingWork)+
       '. 기존 BUILD_UP에서 매 회차 실제 게임 소스 소비와 현재 내부 라이브러리 선택을 자동 대조한다. NATIVE_SOURCE_BINDING_REQUIRED는 현재 게임 책임 함수에만 역할·권리·플랫폼 호환 내부 자산을 직접 연결하고, SOURCE_BOUND_RUNTIME_QA_REQUIRED는 중복 재제작하지 않고 실제 엔진·모바일 표시 증거를 확인한다. SOURCE_ASSET_REQUIRED와 AUTHORING_REQUIRED는 기존 ASSET_DEVELOPMENT에서 원본·파생 제작으로 해결한다. 현재 적용된 게임 규칙, 저장, 멀티 권한은 유지한다. 변경 성공은 소스 해시/QA/런타임 검증까지 확인한 뒤 기존 학습 모터에만 전달하며 미확인 결과는 긍정 학습이나 완료 판정에 넣지 않는다. 기존 GRAPHICS_PRODUCTION·BUILD_UP 단계, 기존 권한 범위만 사용하고 별도 큐나 파이프라인을 만들지 않는다.'
      :'',
    // 중앙 3D 전용 정책을 공용 에셋 제작·재사용·검수 가이드에 같은 책임 경로로 전달한다.
    '[OWNER 3D SPATIAL ASSET CONTRACT] 캐릭터·NPC·몬스터·보스·월드·지형·건축물·무기·소품 등 공간 게임 에셋은 실제 3D 메시/삼각형/깊이/재질이 있는 native asset으로만 신규 제작하거나 기존 2D/2.5D 원본을 파생·재모델링한다. 2D 스프라이트, 평면 이미지, 카드, 2.5D 시차 효과, 메타데이터 3D 태그는 최종 공간 자산으로 승격할 수 없다. 기존 내부 3D 메시와 권리·해시가 검증된 원본을 우선 재사용하고, 누락은 기존 ASSET_DEVELOPMENT 책임 작업으로 3D authoring/repair한다. UI·HUD·아이콘·텍스처·오디오 자체는 2D·비공간 보조 자원으로 유지하되 월드 오브젝트를 대체하지 않는다. Unity Web은 원본 Unity 프로젝트에서 실제 MeshFilter/SkinnedMeshRenderer와 삼각형·재질·텍스처의 게임 내 런타임 증거를 확인하고, 모바일 브라우저·저장·회귀검증 전엔 PASS/productionVerified/공용 승격 금지. 승인된 게임 밸런스, 전투 판정, 진척도, 세이브, 멀티 권한 보존. 새 우회·래퍼·그림자 라이브러리 생성 금지.',

    plan.genreMenuRecommendations?.objectInteractions?.length?'[EXISTING OBJECT-SPECIFIC INTERACTION SYNCHRONIZATION] '+
      JSON.stringify(plan.genreMenuRecommendations.objectInteractions)+
      '. 현재 서버 소스에 존재하는 NPC, 상인, 포탈, 상자, 제단, 룬석, 동료의 개별 Kind/ID를 정확한 원본 SHA256과 결합한다. 상호작용의 실제 Triggered/ClickDetector와 플레이어 소유·재화·레벨·전투 잠금·보상·재생성·기존 저장 키는 각 게임의 원본 서버 책임 함수가 계속 통제한다. GUI에는 ProximityPrompt와 서버 복제 속성 기반의 현재 상태만 표시하고 게임 규칙을 새로 만들지 않는다. 거리와 HoldDuration은 기존 계약을 유지한다. 개별 오브젝트는 실제 존재 시에만 추천하며 노출되지 않은 게임 시스템이나 미검증 기능을 구현 완료라고 하지 않는다. 소스 바인딩은 네이티브 런타임 터치/입력/상태 확인 전 PASS가 아니다.':'',
    plan.genreMenuRecommendations?.candidateFeatures?.length?'[GENRE MENU FEATURE SYNCHRONIZATION] '+
      JSON.stringify({
        signals:plan.genreMenuRecommendations.signals,
        ideas:plan.genreMenuRecommendations.companySeedUiIdeaIds,
        features:plan.genreMenuRecommendations.candidateFeatures.map(row=>({
          role:row.role,factory:row.factory,sourceSha256:row.companyUiSourceSha256,
          gameSources:row.gameSystemSourceRefs,implementedNativeSources:row.existingNativeUiRefs,
          editableNativeUiConsumers:row.nativeUiConsumerRefs,
          status:row.status,nextAction:row.nextAction
        }))
      })+
      '. 장르는 기능 추천일 뿐 필수 게임 시스템 추가 권한이 아니다. GAME_SYSTEM_NOT_CONFIRMED는 아이디어로 유지한다. 실제 게임에 이미 있는 UI·인벤토리·상점·캐릭터·퀘스트 기능만 대상 엔진의 기존 책임 함수에서 직접 연결한다. Roblox Luau 공용 팩을 Unity C#에 그대로 복사하지 않는다. 새 wrapper, shadow sync, 큐를 만들지 않는다. 값은 서버/게임 상태와 기존 저장 원본만 읽으며, 버튼은 서버의 기존 가격/소유/권한 검증 경로로 요청한다. 실제 재접속·터치·스와이프·세로/가로·게임패드·스크롤·게임 실행 검수 전에는 SOURCE_ONLY_UNVERIFIED다.':'',
    plan.companyGraphicsLibrary?.baseMotionQualityWorkSession?.defaultMinutes?`[BASE MOTION QUALITY WORK] ${JSON.stringify(plan.companyGraphicsLibrary.baseMotionQualityWorkSession)}. 현재 승인된 내부 자산 모션 수정 1회차는 기존 오브젝트 1개와 기존 동작 1개만 선택한다. task.motionRepairWorkUnit에 실제 objectId/clipId/책임 sourcePath/현재 sourceHash/정확한 sourceWindow와 원본 바인딩 근거를 고정한다. 약 60분은 준비·검수·보고를 제외한 실제 수정 작업량의 추정치다. 같은 동작 안에서 자세·체중 15분, 관절 곡선·접촉 20분, 후행·반동·복귀·루프 15분, 남은 디테일 재수정 10분 분량을 계획한다. 여러 오브젝트나 여러 동작의 수정량을 합산하지 않는다. 같은 대상을 검토가 끝날 때까지 유지하고 별도 워커나 큐를 만들지 않는다. 기존 책임 경로 밖 원본이나 지원하지 않는 authoring 도구가 필요하면 정확한 단계로 남기며 새 권한을 만들지 않는다. 대기나 호출 반복으로 시간을 채우지 않는다. 준비→중심 이동→접촉→반동→회복을 기존 책임 함수에서 수정하고 클립 길이와 기존 판정 이벤트 시점은 보존한다. owner나 ChatGPT를 기다리지 않고 같은 ASSET_DEVELOPMENT 작업을 진행한다. 경과시간·키프레임 수는 품질 증거가 아니며 같은 조건의 전후 비교와 실제 native 재생 전에는 품질 통과나 제작 완료를 주장하지 않는다.`:'',
    plan.internalLibraryEvolution?.nextQualityActions?.length?`[INTERNAL ASSET DETAIL REPAIR] 현재 선택 작업의 activeDetailImprovement 또는 autonomousNextAction.item에 지정된 assetId/sourceFiles/sourceHash/weakestAxis/detailSteps를 기존 책임 함수에 적용한다. 측정이 없는 INSPECT_ASSET_QUALITY는 결함 확정이나 임의 점수 부여가 아니라 현재 원본·동일 조건 비교부터 수행한다. 접합부·재질 반응·상태·모션을 구체적으로 보강하고 preserveAxes와 정체성·게임 의미는 유지한다. 비교와 모바일 예산 확인 전에는 수정 완료나 품질 상승을 주장하지 않는다. 이 목록은 기존 책임 범위를 확대하는 권한이 아니며 다른 게임 소스나 격리 자산을 수정하지 않는다.`:'',
    plan.internalLibraryEvolution?.phase?`[INTERNAL LIBRARY EVOLUTION] ${JSON.stringify(internalLibraryEvolutionGuidanceSummary(plan.internalLibraryEvolution))}. VOLUME_UP에서는 company-asset-library.json#internalAssetLibraryAutomation.nextVolumeActions의 우선순위를 먼저 소비하고 각 항목을 REUSE_EXISTING→DERIVE_VARIANT→RECOMBINE_EXISTING→LICENSE_VERIFIED_FREE_SOURCE_ADAPT→NEW_AUTHORING 순서로 해결한다. 외부 무료 원본은 CC0 또는 상업 이용·수정 허용이 명확하고 출처/계보를 남길 수 있는 경우만 사용한다. 후보 카탈로그가 충분하면 미리 다운로드하지 말고 메타데이터만 유지하며, 실제 선택된 worklist 항목에서 기존 내부자산 재사용·변형·재조합이 부족할 때만 원본을 자동 취득해 회사 스타일·플랫폼에 맞게 수정한다. 소스 카탈로그가 충분한 동안 작업 집중도는 퀄리티와 자동화 디테일에 둔다. 기존 안전 자산의 품질 작업이 있으면 권장 수량과 무관하게 QUALITY_UP_1000을 우선한다. 현재 로블록스 출시·출시 준비 게임에서 실제 사용하는 자산의 최약 축부터 개선하며 신규 수량은 현재 게임에 필요한 결손을 기존 자산 재사용으로 해결할 수 없을 때만 늘린다. 내부 1000점은 production/runtime 검증과 별개이며 실제 런타임 증거 없이 productionVerified를 올리지 않는다. progressionComplexityProfiles는 VERY_SIMPLE/SURVIVAL_SIMPLE/DEEP_RPG 중 게임 설계에 맞는 표현 깊이를 선택하는 자산 표현 프로필이며 게임 규칙 권한이 아니다. Audio roleContractCount와 actualVerifiedAudioAssetCount를 분리하고 실제 검증 음원이 없으면 음원 파일 보유를 주장하지 않는다. BGM·적응형 음악, 환경 BED/NEAR/MID/DISTANT/SCATTER, 동물 울음·하울링, 전투·스킬·상호작용 SFX, 실내외·오클루전·리버브·거리 밴드, 반복 변형 세트를 서로 다른 역할군으로 관리하고 단일 루프 반복으로 볼륨을 가장하지 않는다. 기존 오디오도 매 유지관리 회차마다 변형 폭·공간감·믹스 우선순위·음악 전환·모바일 예산의 최약 축부터 계속 품질업한다. 정상적인 안전 자산 작업은 owner나 ChatGPT 존재를 기다리지 않고 기존 ASSET_DEVELOPMENT 루프에서 autonomousNextAction을 계속 소비한다. 특정 자산이 라이선스·권리·보안 이유로 막히면 그 자산만 격리하고 다음 안전 작업을 계속하며, 기존 자산 품질 작업이 생기면 즉시 QUALITY_UP_1000 최약 축 개선으로 돌아간다. 작업 수나 내부 점수는 실제 게임 품질 통과 증거가 아니다.`:'',
    ...(plan.assetSupplySummary?.nextActions||[]).filter(row=>row.action==='ADAPT'&&row.libraryReuse).map(row=>
      '[COMPANY LIBRARY MATERIAL DERIVATIVE] '+JSON.stringify({
        gameId:plan.gameId,target:plan.target,family:row.family,
        sourceAssetId:row.libraryReuse.sourceAssetId,sourceModel:row.libraryReuse.sourceModel,
        sourceLicense:row.libraryReuse.sourceLicense,sourceCredit:row.libraryReuse.sourceCredit,
        expectedSourceSha256:row.libraryReuse.expectedSourceSha256,
        sourceRoleEvidence:row.libraryReuse.sourceRoleEvidence,
        materialRefinement:row.materialRefinement,assetization:row.assetization
      })+
      '. 내부 라이브러리에서 역할·게임 스타일이 맞는 실제 3D 원본만 먼저 선택한다. 원본 경로의 실제 파일·해시·상업 이용·수정 권리·메시/리그 호환을 검증하고 원본은 불변으로 둔다. 기존 Blender 제작기 assets/native-authoring/build-game-visual.py에서 게임 Style Lock에 맞춰 색상·거칠기·물리적으로 허용된 금속성·자연스러운 사용감만 소폭 보정한 별도 파생 GLB와 evidence.json을 만든다. 형태·모션·게임 판정·세이브·충돌·멀티 권한은 임의로 바꾸지 않는다. 생성물·변경 이력·원본/파생 SHA256·라이선스 근거가 모두 실제 존재해야 기존 GRAPHICS_PRODUCTION 원장 동기화에서 PREPARED 후보로 자산화한다. 게임 구현 담당은 기존 C#/Luau 렌더러·프리팹에 네이티브 적용하며 회사 원장을 직접 수정하지 않는다. 엔진 실행·모바일·게임 바인딩 검증 전에는 productionVerified와 품질 PASS를 선언하지 않는다. 원본 부재·역할 불일치·라이선스 차단은 기존 gap-fill 또는 authoring 경로로 넘기고 가짜 파일을 등록하지 않는다. 추가 큐·래퍼·우회 파이프라인을 만들지 않는다.',
    ),
    ...(plan.assetSupplySummary?.nextActions||[]).filter(row=>row.action==='ACQUIRE_ADAPT').map(row=>
      '[ON-DEMAND LICENSED ASSET GAP FILL] '+JSON.stringify({
        gameId:plan.gameId,target:plan.target,family:row.family,
        requiredRoles:row.roleEvidence?.requestedRoles||[],
        externalAcquisition:row.externalAcquisition,
        materialRefinement:row.materialRefinement,assetization:row.assetization
      })+
      '. 현재 게임의 실제 결손만 회사 원장에 등록된 출처에서 보충한다. 원본 소스 페이지가 실제 다운로드 링크가 아니면 공식 다운로드 링크 확인 전에는 취득 성공을 주장하지 않는다. 다운 전 최신 라이선스·상업 이용/수정/재배포 조건·출처와 해시를 확인한다. 불분명하거나 NC/ND 또는 스크립트/실행파일 포함 위험 자산은 차단한다. 캐릭터·생물·건물·환경·무기·소품은 실제 3D 메시와 재질이 있는 파일만 받고 정적 구조와 모바일 예산을 검사한다. 기존 원본은 불변으로 보관하고 3D 공간 자산에 한해 기존 ASSET_DEVELOPMENT의 assets/native-authoring/build-game-visual.py를 재사용한다. 다운로드한 로컬 3D 파일은 task.assetAuthoring.sourceModel, 권리는 sourceLicense, 필요 시 출처 표기는 sourceCredit으로 기존 Blender 제작 레시피에 입력한다. 해당 원본은 불변으로 보관하고 실제 PBR 색상·거칠기·금속성·사용감만 현재 게임 Style Lock에 맞춰 소폭 바꾼 별도 파생 모델을 생성한다. 오디오·UI·일반 텍스처 등 비공간 자산은 블렌더 모델로 위장하지 말고 기존 해당 family 원본 처리·네이티브 변형 책임에서 처리한다. 원본·파생 SHA256, 출처·라이선스 증거, 부모 sourceId, 변경 이력, 네이티브 산출물을 확인한 후 기존 GRAPHICS_PRODUCTION의 원장 동기화 책임에서만 company-asset-library.json에 PREPARED 후보로 등록한다. 개별 게임 소스 워커는 중앙 자산 원장을 직접 수정하지 않는다. 다운로드 또는 실제 3D 파생 파일이 없다면 자산을 등록하거나 생성 성공으로 표시하지 않는다. 파일이 생겼더라도 기존 실제 게임 담당 C#/Luau 렌더러와 프리팹에 연결하고 독립 모바일·런타임·회귀 검증 전에는 productionVerified나 품질 PASS로 승격하지 않는다. 역할 호환이 안 되면 다른 검증 후보를 검토한 후에만 신규 제작으로 진행한다. 게임 판정·밸런스·저장·네트워크 권한을 변경하지 않고 새 파이프라인/큐/래퍼 없이 기존 Vibe 제작 경로를 그대로 사용한다.'),
    plan.flowAssetRequirements?.length?`[FLOW-DRIVEN ASSET REQUIREMENTS] ${JSON.stringify(plan.flowAssetRequirements)}. 게임 플로우가 요구한 시각 역할이다. 특정 회사 자산 ID를 고정하지 않고 현재 실행의 최신 company-asset-library.json에서 다시 해석한다. 내부자산 업데이트 후 다음 실행은 자동으로 더 적합한 후보를 재선택할 수 있다. 라이브러리 사용 자격을 장르로 제한하지 않는다. 자산의 원래 장르와 현재 게임 장르가 달라도 후보에서 제외하지 않고 플랫폼·권리·family/role·기술 호환을 먼저 본 뒤 스타일 적응/재조합한다. 장르는 추천 힌트일 뿐 eligibility gate가 아니다. 자산 계층은 gameplay/balance/progression/save/network 권한을 갖지 않는다.`:'',
    plan.flowAssetLoadout?.selections?.length?`[FLOW-DRIVEN ASSET LOADOUT] ${JSON.stringify(plan.flowAssetLoadout)}. selections의 assetId/applicationMode/replacementAction/sourceFiles를 실제 기존 책임 소스 바인딩에 사용한다. unresolved는 없는 자산을 가짜로 만들거나 임의 ID로 채우지 말고 기존 authoring/gap-fill 규칙으로 넘긴다. USE_AS_IS, LIGHT_THEME_ADAPT, STYLE_ADAPT, RECOMBINE_PARTS, NATIVE_REAUTHOR_BASE 중 선택 결과를 따르고 게임 의미는 보존한다.`:'',
    plan.qualityDNA?`[QUALITY DNA] ${JSON.stringify(plan.qualityDNA)}. 이 값은 현재 자산의 임의 점수가 아니라 게임별 최소 제작 하한이다. 각 type의 minimumFloors와 detailLod를 만족시키도록 강한 축은 잠그고 실패한 축만 수정한다. donor는 실패 축만 교체하고 스타일 정체성·출처·잠긴 특징을 보존한다. 검증 상태나 폴리곤/텍스처 수만으로 고퀄 판정하지 않는다.`:'',
    plan.studioQuality120?.maxScore?`[STUDIO ASSET QUALITY 120] ${JSON.stringify(plan.studioQuality120)}. 120점은 최고 품질 목표이지 게임 연결 허가선이 아니다. 안전·권리·플랫폼 호환을 만족하는 대안이 없으면 100점 미만, 85점 미만 자산도 현재 게임에 실제 연결해 사용하고 Visual Debt를 열어 둔 채 같은 자산을 최약점부터 개선한다. 점수만 낮다는 이유로 빈 primitive나 무자산 상태를 유지하지 않는다. Hero 자산은 전체 게임 품질 기준점으로 먼저 끌어올리고, UI/HUD/인벤토리/아이콘·아이템 월드모델/드랍/장착/제작 아이콘·캐릭터·몬스터·환경·건물·무기·재질·모션·VFX·오디오를 같은 Asset DNA 계보로 묶는다. 매 사이클 weakestAxis/weakestCritic을 우선 수정하고 강한 축은 보존한다. 120점이어도 새로운 검증된 결함이나 더 좋은 제작법이 생기면 계속 진화한다. production-verified는 점수와 별개이며 실제 대상 게임 런타임·바인딩·모바일 성능·회귀·권리 증거가 모두 있어야 한다. positive learning은 검증된 실제 결과만 기존 학습 모터에 넣는다.`:'',
    plan.applyFirstSummary?.enabled?`[APPLY USABLE ASSETS FIRST] ${JSON.stringify(plan.applyFirstSummary)}. 먼저 현재 게임/회사/저장소에서 target-compatible하고 실제 경로 또는 native binding이 있는 자산을 게임에 적용한다. 적용 후 실제 게임 카메라에서 품질을 확인하고 부족한 부위만 derived variant로 조형·재질·리그·LOD를 보강해 재적용한다. 사용 가능한 자산이 목표 품질에 도달할 수 있는데 새 자산부터 만들지 않는다. 품질이 부족하면 SILHOUETTE/PROPORTION/STRUCTURE/FACE_HANDS_FEET/MATERIAL/RIG/SOCKET/MOTION/LOD/UI_STATE 같은 축으로 분해하고 강한 축은 유지한다. 다른 호환 자산은 전체 대체뿐 아니라 파츠·리그·재질·모션 기증자로 사용해 derived variant를 재조립한다. GAME_CAMERA→MID_RANGE→CLOSEUP→CONTACT 디테일 바닥을 채우고, 랜덤 소품/노이즈/텍스처 과밀로 디테일을 가장하지 않는다. 핵심 형태나 구조 품질이 부분 보강으로 회복 불가능할 때만 전체 신규 제작으로 넘어간다.`:'' ,
    plan.generatedAssetOutputContract?`[GENERATED NATIVE ASSET CONTRACT] ${JSON.stringify(plan.generatedAssetOutputContract)}. Roblox/Unity에서 기존 자산이 목표 품질을 못 채우면 Blender/Python 또는 엔진 네이티브 authoring으로 실제 원본 자산을 만든다. 생성 소스 레시피와 원본/파생 파일, 동일 조건 미리보기, evidence.json, 회사 자산 장부 등록을 남긴다. GLB/이미지 파일이 생겼다는 사실만으로 VERIFIED 처리하지 말고 대상 native 런타임에서 실제 바인딩·표현·성능 검증 뒤 승격한다.`:'',
    plan.modelRouting?`[ASSET MODEL ROUTING] ${JSON.stringify(plan.modelRouting)}. Hero 자산일 때만 선택된 강한 로컬 모델을 사용하고 일반 자산은 baseline을 유지한다. 모델 상향은 중앙 생성 횟수·timeout·context 예산을 늘리는 권한이 아니며, 준비 실패 시 baseline으로 복귀한다.`:'',
    plan.nativeAuthoringExecution?`[NATIVE AUTHORING EXECUTION LOOP] ${JSON.stringify(plan.nativeAuthoringExecution)}. AUTHORING_GENERATOR_REQUEST나 텍스트 계획은 제작 완료가 아니다. 3D CHARACTER/CREATURE/ENEMY/BOSS는 공통 원본 GLB 2.0이 필수이며 Mesh+Normals+UV0+Material+Skeleton/SkinWeights+Animation 정적 검사를 통과해야 한다. Part/Primitive 조립체는 프로토타입일 뿐 최종 3D actor가 아니다. Roblox/Unity DCC 대상과 실제 3D Actor를 만드는 Web 대상은 candidate 브랜치 안에 실제 editable source/export/hash/preview/evidence 산출물을 남기고 기존 책임 소스가 생성 native artifact의 정확한 repository path와 artifact SHA256을 엔진 네이티브 표현과 함께 실제 소비하도록 바인딩한다. Web은 3D actor이면 같은 master GLB 또는 권리·해시가 연결된 derived glTF/GLB를 실제 런타임에 바인딩하고, UI·아이콘·텍스처는 기존 SVG/CSS/Canvas 경로를 사용할 수 있지만 월드·캐릭터·몬스터·건물·무기·소품의 최종 공간 표현은 실제 삼각형 메시가 있는 3D 기준을 충족해야 한다. Web 산출물을 Roblox/Unity에 그대로 복사하지 말고 같은 게임 정체성과 요구를 플랫폼별 네이티브 형태로 다시 제작한다. 게임 규칙·밸런스·저장·진행·멀티 권한은 바꾸지 않는다. 실제 런타임 캡처와 mobile QA 전에는 VERIFIED나 회사 공용 승격을 주장하지 않는다.`:'',
    plan.detailReview?`[STYLE COMPARISON AND LOCAL REPAIR] ${JSON.stringify(plan.detailReview)}. 같은 원형·카메라·조명·동작·표본 시점으로 카툰/실사/다크를 비교한다. repairs의 현재 소스/캡처 근거가 있는 부위·프레임·editableParameters만 수정하고 previousParameters와 잠긴 특징은 유지한다. 수정 뒤 동일 조건 재촬영으로 재검토하며 캡처 등록이나 파라미터 변경만으로 문제를 닫지 않는다.`:'',
    plan.runtimeVisualReview?`[RUNTIME VISUAL PIXEL REVIEW] ${JSON.stringify(plan.runtimeVisualReview)}. Roblox Studio·Unity Editor/Android APK·Web Browser의 실제 캡처를 현재 sourceRevision에 묶어 픽셀로 검수한다. expectedSubjects 중 해당 view에서 required인 대상만 누락 판정 대상으로 삼고, 가림·화면 밖·판독 불확실은 누락으로 확정하지 않는다. 실제 픽셀에서 확인된 누락 오브젝트·약한 디테일·겹침·잘림·가독성 문제를 APPLY_FIRST 후보와 precisionProduction의 약한 축 입력으로 사용한다. 먼저 사용 가능 자산을 적용하고 부족 축만 파생 제작·재적용하며 게임 규칙·밸런스·저장·네트워크 권한은 바꾸지 않는다. 수정 후 같은 surface/view에서 재캡처해야 하며 캡처 메타데이터만으로 품질 PASS를 주장하지 않는다.`:'',
    plan.motionContinuityAudit?`[MEASURED CONTINUOUS MOTION] ${JSON.stringify(plan.motionContinuityAudit)}. 루트·접촉점·손/무기 목표점=월드 미터, 관절=루트 로컬 미터, 지지물 접촉=동일 supportId의 로컬 미터, 회전/시선 오차=라디안, 표정=0~1 가중치다. violations의 region/frameRange/normalizedTimeRange에서 발 고정·손/무기 접촉·의상 관통·시선 추적·표정 튐을 수정한다. attachments는 active와 effectorWorldPosition/targetWorldPosition, penetrations는 depthMeters, gaze는 tracking과 forwardWorld/targetDirectionWorld, expressions는 morph별 가중치를 모든 프레임에 계측한다. 레지스트리 motionQA.requiredDetailChannels/limits를 작업 입력이 약화할 수 없다. 현재 소스 해시와 클립 전체 표본 및 선언된 채널이 없으면 UNVERIFIED다. 판정 시점·클립 길이·게임 이동 권한을 바꾸지 말고 재측정한다. unmeasuredGroups는 미검수이며 수치 PASS는 전체 시각 품질이나 런타임 승격 PASS가 아니다.`:'',
    plan.runtimeVisualRepair?`[RUNTIME VISUAL REPAIR LOOP] ${JSON.stringify(plan.runtimeVisualRepair)}. defects만 실제 책임 파일에서 수정한다. INTERFACE는 요구된 HUD/MENU/MINIMAP/INTERACTION 표면만, SCENE_OBJECT는 선언된 필수 오브젝트 바인딩만 보완한다. ENVIRONMENT/COHESION/PRESENTATION은 같은 카메라·조명·상태를 유지한 before/after 캡처로 다시 확인한다. 게임 규칙·저장·멀티 권한·판정 타이밍은 수정하지 않는다. 같은 결함은 실제 런타임 재관찰 전에는 닫지 않는다.`:'',
    plan.precisionProduction?.iterativeQuality?`[ITERATIVE ASSET QUALITY / EXISTING BUILD_UP] ${JSON.stringify(plan.precisionProduction.iterativeQuality)}. 등급은 명시된 자산 등급 또는 보스 역할에만 따른다. 한 회차는 같은 승인 원본·게임 소비처·책임 파일에서 실제 확인한 가장 약한 부위 하나를 개선하고 이전 검증 체크포인트와 같은 카메라/조명/상태에서 비교한다. 형태→곡면→재질→기능성 디테일→실제 화면→모바일 측정→결함 재수리 순서를 필요한 축에 적용한다. 개선이 확인되지 않거나 회귀하면 기존 검증본을 유지하고 해당 결함을 기존 BUILD_UP/ASSET_DEVELOPMENT 후속 책임 작업으로 남긴다. 권장 횟수/분은 누적 작업 예산이며 자동 성공 조건이나 단일 모델 타임아웃이 아니다. 개선이 검증되고 요구 품질이 충족되면 조기 종료하고, 동일한 실패를 맹목 반복하지 않는다. 부족한 품질은 예산 종료 후에도 미검증 부채로 유지한다. 실제 전후 화면·모바일 FPS/메모리·기존 게임 규칙/저장 회귀가 확인된 제작 기법만 기존 학습 모터로 전달한다. 완료 자산도 실제 새 결함이나 승인된 품질 요구가 있으면 기존 큐에서 재개선한다. 무료 기존 자원만 사용하고 신규 큐/파일 권한/승인 우회/원본 덮어쓰기를 금지한다.`:'',
    plan.precisionProduction?`[PRECISION PRODUCTION CHAIN] ${JSON.stringify(plan.precisionProduction)}. 검사 결과를 보고서로 끝내지 않는다. 현재 소스와 실제 화면에서 결함을 찾고 정확한 수정 범위를 만든 뒤, 같은 작업에서 editable source와 native derivative를 실제 제작하고 기존 게임 책임 위치에 적용한다. 디테일은 GAME_CAMERA→MID_RANGE→CLOSEUP→CONTACT 순으로 제작하며 실루엣/구조/재질/접촉을 각각 해결한다. 소품 수나 랜덤 노이즈로 디테일을 대신하지 말고 기능·접촉·날씨·손상 원인을 가진 디테일만 만든다. 제작 성공 후 바로 적용 단계로 넘어가며 검사나 수정 계획만 제출하고 멈추지 않는다. 제작 도구가 없을 때만 정확한 AUTHORING 단계와 필요한 원본을 남기고 완료를 주장하지 않는다.`:'',
    ...(plan.sourceGlbReconstruction||[]).map(source=>`[BASIC GLB TO DETAILED ASSET] ${JSON.stringify(source)}. 기본 GLB의 실제 원형·부품·재질·리그·애니메이션을 재사용하고 약한 형태를 재조형한다. 해부학/구조 접합/의복 겹침/눈꺼풀·입술·손발/문·창·지붕/목재·금속·돌·천의 마감과 사용 흔적을 자산 종류에 맞게 풍부하게 만든다. 단순 subdivide나 노이즈·색 변경으로 완성 처리하지 않는다. 원본은 보존하고 실제 DCC에서 파생본을 만든 뒤 morph/socket/리타겟 연결과 Unity/Web GLB·네이티브 변형을 등록한다. 메시·리깅·텍스처 제작 도구가 없으면 AUTHORING_REQUIRED를 유지한다.`),
    plan.mapDetailReconstruction?`[BASIC MAP TO DETAILED WORLD] ${JSON.stringify(plan.mapDetailReconstruction)}. 내비게이션 수준의 기본 지도에서 길·교차로·구역·랜드마크를 읽고 연결 관계를 먼저 보존한다. 지형/배수→대지/건물/골목→식생→기능성 소품→접합/표면/생활 흔적→주변 동작 순서로 재구성한다. 소품을 균일하게 뿌리거나 안개로 가리지 말고 상업/주거/산업/숲 같은 구역 기능과 사용 원인에 따라 디테일을 배치한다. 도로 폭·문 접근·상호작용 영역·필수 시야·모바일 이동을 지키고 원본 동선 겹침과 실제 경로 보행으로 검수한다.`:'',
    plan.proceduralWorldLayout?`[CANONICAL NATIVE 3D WORLD CONSTRUCTION] ${JSON.stringify((world=>{
      if(!world?.buildings)return{status:world?.status,issues:world?.issues||[],approvedSourceRequired:true,sourceMutationPerformed:false};
      return{
        status:world.status,issues:world.issues,seed:world.seed,size:world.size,dimension:world.dimension,regionalBiome:world.regionalBiome,climate:world.climate,
        sharedLibraryBinding:world.sharedLibraryBinding,placementDiversity:world.placementDiversity,
        eraAndCulture:world.eraAndCulture,oceansAndLakes:world.oceansAndLakes,earthBiomes:world.earthBiomes,
        livingBiomePopulation:world.livingBiomePopulation,geologyAndMaterials:world.geologyAndMaterials,
        ecologyBalance:world.ecologyBalance,urbanPlanning:world.urbanPlanning,
        terrainHeightY:world.terrain.map(cell=>+(cell.elevation*8).toFixed(2)),
        terrainMaterialPalette:[...new Set(world.terrain.map(cell=>cell.surface?.primary))].filter(Boolean).sort(),
        terrainMaterialIds:(()=>{const palette=[...new Set(world.terrain.map(cell=>cell.surface?.primary))].filter(Boolean).sort();
          return world.terrain.map(cell=>palette.indexOf(cell.surface?.primary));})(),
        terrainHabitatPalette:[...new Set(world.terrain.map(cell=>cell.ecology?.habitat))].filter(Boolean).sort(),
        terrainHabitatIds:(()=>{const palette=[...new Set(world.terrain.map(cell=>cell.ecology?.habitat))].filter(Boolean).sort();
          return world.terrain.map(cell=>palette.indexOf(cell.ecology?.habitat));})(),
        roads:world.roads.map(road=>({id:road.id,cells:road.cells.map(cell=>[cell.x,cell.z])})),
        buildings:world.buildings.map(row=>({stableObjectId:row.stableObjectId,zone:row.zone,planning:row.planning,position:row.position,footprint:row.footprint,doorway:row.doorway,construction:row.construction,modules:row.modules,sourceBinding:row.sourceBinding})),
        vegetation:world.vegetation.map(row=>({stableObjectId:row.stableObjectId,kind:row.kind,habitat:row.habitat,seasonalAppearance:row.seasonalAppearance,position:row.position,scale:row.scale,sourceBinding:row.sourceBinding,surfaceMaterialBinding:row.surfaceMaterialBinding})),
        protected:world.protected,runtimeVerified:false
      };
    })(plan.proceduralWorldLayout))}. 3D 고도·기초/벽 개구부·문 깊이·지붕·식생을 현재 게임 소스의 실제 Mesh/Prefab/Model로만 구현한다. 공용 에셋 sourceBinding은 참조/변환 작업 입력이며 적용 완료가 아니다. 생물학은 서식지별 시각 부양량·계절 외형만, 지질학은 유역 유출·Voronoi 지층·재질 분포만, 건축/도시공학은 도로망 보행 접근성·건축 골조·홍수 완충·지반 안정성만 이 기존 맵 소스에 반영한다. 고대·중세·현대·미래 건축과 해양·호수·섬·군도 바이옴은 승인된 세계관 텍스트에서 자동 추론하고 게임 고유 스타일을 유지한다. 이미 승인·구현된 NPC·몬스터·생명체 ID만 정확한 서식지·마을·던전 위치 및 기존 AI 행동 함수에 연결한다. 공용 AI는 assets/vibe-ai-role-director.js와 assets/common-ai.js의 기존 안전 계약을 재사용하며, 마을 건설·사냥·습격과 일반/정예/보스/희귀보스/전설 계층은 행동 후보와 시각 변형 제안만 만든다. 서버가 승인한 실제 전이·이동·충돌·보상 근거가 없으면 실행하지 않고, 3D 런타임 화면에서 확인 전에는 AI 행동/진화 완료를 주장하지 않는다. 실제 몬스터/동물 개체 생성 수, 드랍, 보상, 체력, 식량, 기존 저장 오브젝트와 서버 권한은 절대 변경하지 않는다. 수목·지질·건물·도시·환경 공용 자산은 원본 불변으로 게임별 네이티브 파생을 적용하고 비교 검증한다. 선택 후보 전부를 복사하지 말고 역할 호환 원본만 바인딩한다. 실제 네이티브 메시·입체 공간·동선/시야·모바일 화면·성능·저장/전투 불변 조건을 검증하기 전에는 완료 판정 금지. 기존 A* 경로와 fBM 지형 생성 결과에 해시 기반 최소거리 분산 배치를 결합한 제안이며 외부 원본 코드/맵 직접 복제 금지. `:'',
    plan.imageAssetCreation?.enabled?`[IMAGE-TO-ASSET CREATION] ${JSON.stringify(plan.imageAssetCreation)}. 이미지 한 장만 있어도 먼저 실제 픽셀을 관찰하고 검증된 관찰에서 나온 task-local 아이디어를 현재 VOLUME_UP worklist 앞에 우선 배치한다. 중앙 registry에는 원본 사진·관찰·임시 아이디어를 영속 저장하지 않는다. 보이는 실루엣·비율·재질 경계·색·시그니처·미세 마감을 추출하고, 뒷면·가려진 접합부·관절·동작은 창작 설계로 구분한다. 정면 복사판이나 이미지 평면으로 최종 모델을 대신하지 않는다. 공통 GLB 원형/부품 재사용→디테일 조형→의상 맞춤→리깅/표정/동작→Unity/Web 파생으로 이어간다. UI/아이콘/배경에도 적용하고 원본과 같은 카메라·중립 조명·실게임 화면에서 비교한다. 픽셀 접근이나 실제 제작 도구가 없으면 필요한 제작 단계로 남기며 완성 처리하지 않는다.`:'',
    plan.companyGraphicsLibrary?.characterNpcCustomization?.requested?`[CHARACTER NPC CUSTOMIZATION] ${JSON.stringify(plan.companyGraphicsLibrary.characterNpcCustomization)}. 플레이어와 NPC는 같은 체형·머리·얼굴·피부·눈·헤어·수염·흉터·문신·화장·피어싱·종족 파츠·의상·액세서리·표정·보행 자산 풀을 공유한다. NPC는 지역/직업/계층/연령/기후/개인 이력으로 조합 편향만 주고 색상만 다른 복제 NPC를 만들지 않는다. 사진 레퍼런스는 보이는 형태와 재질 아이디어만 source-bound로 사용하고 고유 얼굴·의상·UI를 직접 복제하지 않는다.`:'',
    plan.assetSynchronization?`[UNITY / WEB SHARED VISUAL DOCUMENT] status=${plan.assetSynchronization.status}; issues=${plan.assetSynchronization.issues.join('|')||'NONE'}; document=${JSON.stringify(plan.assetSynchronization.document)}; applications=${JSON.stringify(plan.assetSynchronization.applications)}; motions=${JSON.stringify(plan.assetSynchronization.motions)}. 같은 gameId/revision/sourceHash의 커마·스타일·UI·아이콘·동작 설정을 기존 자산 저장소와 작업주문으로 공유한다. SYNC_CONFLICT면 재조회하며 부분 적용하지 않는다. 플랫폼 변형이나 연결점이 없으면 AUTHORING_REQUIRED로 제작하고 문서만으로 동기화 완료를 주장하지 않는다.`:'',
    plan.assetSynchronization?'Unity는 기존 Renderer/SkinnedMeshRenderer/Animator/UI에, 일반 Web은 기존 glTF/렌더러/AnimationMixer 또는 Canvas/DOM/UI 책임 함수에 연결한다. Unity WebGL은 Unity와 같은 C# 프로젝트·프리팹·Animator를 사용한다. 엔진별 morph 축척·재질·리그·LOD는 선언된 platformVariants로 변환한다. 공격 이벤트·클립 길이·저장·권한은 보존하고 같은 정면/측면/후면/동작 프레임·아이콘 크기에서 두 플랫폼을 비교한다.':'',
    plan.assetCustomization?`[CUSTOMIZABLE ASSET AUTHORING] 제작 순서=${plan.assetCustomization.workflow.join('→')}; 초기 조립 ${plan.assetCustomization.effort.quickAssemblyPercent}%, 디테일·모션 마감 ${plan.assetCustomization.effort.detailAndMotionPercent}%, 화면 비교·런타임 검수 ${plan.assetCustomization.effort.comparisonAndRuntimeQaPercent}%. 작업시간은 계획 비율이며 경과시간이나 부품 수만으로 품질을 통과시키지 않는다.`:'',
    plan.assetCustomization?`커마 범위=${Object.entries(plan.assetCustomization.axes).map(([family,axes])=>family+':'+axes.join(',')).join('|')}. 실제 모델의 morph/shape key, 관절, material, socket 이름과 허용 범위를 검사한 뒤 연결한다. 원형·골격·부품을 재사용하고 부족한 부분만 조형한다. 잠긴 얼굴·실루엣·고유 특징은 보존한다.`:'',
    plan.assetCustomization?'외부 GLB는 원본·출처·해시·허용 조건을 보존하고 단위/축/피벗/골격/재질을 정리한 파생본으로 사용한다. 게임 사용·수정 허용과 별도 자산 판매·재배포 허용을 구분한다. Blender로 실제 변형·의상 맞춤·접합부·재질을 제작할 수 없는 worker는 기존 authoring 요청에 필요한 원본과 작업을 남기며 모델을 만들었다고 표시하지 않는다.':'',
    plan.assetCustomization?`최소 품질=${plan.assetCustomization.minimumQuality?.label||'상급 조형 자산'}; 기준=${plan.assetCustomization.minimumQuality?.referencePath||'게임별 승인 기준 화면'}; 세부 마감=${plan.assetCustomization.detailPasses.join('→')}. 도깨비 기준의 얼굴 골격·눈꺼풀·입술·치아·뿔 뿌리·손발·의복 겹침·봉제·재질 분리 수준을 각 자산에 맞게 적용한다. 배경에는 구조 접합부·모서리·누수·마모·생활 흔적을 적용하며 안개나 어두운 색으로 형태 부족을 가리지 않는다.`:'',
    plan.styleBible?`실제 스타일 조형 지침=${JSON.stringify(plan.styleBible)}; 실제 모션 변형 지침=${JSON.stringify(plan.motionStyle)}. 이름만 바꾸지 말고 기존 메시·관절 곡선·재질에 적용한다. 준비→중심 이동→접촉→반동→회복→다음 동작 연결을 다듬고 고정된 판정 시점·클립 길이 안에서 표현만 재배분한다.`:'',
    plan.assetCustomization?'같은 조명·카메라에서 근접/전신 회전/실게임/대표 동작을 비교하고 실패한 부위와 프레임을 지정해 수정한다. 발 미끄러짐·의상 관통·손-무기 접촉·표정·멈춤·회전·중단·사망 전환을 실측한다. 빠진 측정은 UNVERIFIED이며 공통 원형과 모든 파생본에 같은 품질 기준을 적용한다.':'',
    plan.assetCustomization?`UI·아이콘도 같은 품질 기준과 커마 대상이다. 범위=${plan.assetCustomization.uiAndIconReview.scope.join('|')}; 상태=${plan.assetCustomization.uiAndIconReview.states.join('|')}; 아이콘은 ${plan.assetCustomization.uiAndIconReview.iconPreviewPixels.join('/')}px와 실제 표시 크기에서 밝은/어두운 배경을 비교한다. 테두리·모서리·재질·마모·그림자·눌림/선택/비활성 모션을 스타일에 맞추되 클릭 영역·화면 이동·텍스트 가독성·접근성·게임 기능을 보존한다. 이모지나 기본 아이콘의 색만 바꾸는 것은 최종 제작이 아니다.`:'',
    plan.commercialDistillation?.required?('검증된 상업용 블랙박스 증류 적용=필수; retrieved='+plan.commercialDistillation.retrievedCount+'; applied='+plan.commercialDistillation.appliedCount+'; mode='+plan.commercialDistillation.applicationMode+'; coverage='+plan.commercialDistillation.applicationCoveragePct+'%/required '+plan.commercialDistillation.mandatoryApplicationCoveragePct+'%. 메뉴/UI·그래픽·모션·환경·VFX/카메라/피드백 원리를 내부 자산으로 재저작·재구성하고 실제 런타임 검증 결과로 계속 발전시킨다.'): '',
    plan.commercialDistillation?.required?'상업용 원본 에셋·코드·고유 메뉴/장면/애니메이션의 직접 복제는 금지한다. 관찰·증류한 원리를 게임별 Style Lock과 플랫폼 네이티브 규칙에 맞춰 새로운 내부 자산으로 구현한다.':'',
    '이 계획은 독립 그래픽 작업이 아니다. 모든 에셋 결정은 단일 GRAPHICS_PRODUCTION 루트에 입력되고 같은 루트에서 캐릭터·환경·애니메이션·VFX·조명·UI와 함께 fan-in 된다.',
    'Vibe2/Vibe3가 게임 소스 구현 주체이며 현재 게임 정체성과 실제 화면 품질을 기준으로 필요한 에셋 방식을 선택한다.',
    '에셋 선택 전에 승인 설계·최신 아트북에서 게임별 Art Bible, Style Lock, Material/Environment/Animation/VFX/Lighting/UI 언어와 Visual Target Frame을 먼저 확정한다.',
    plan.target==='roblox'?'로블록스는 F0부터 보이는 원형 파츠를 검증된 CC0 파생 자산으로 교체한다. 비슷한 자산이면 우선 적용하며 정확히 같은 외형·종류·스타일을 기다리지 않는다. 크기·색·재질을 조정하고 리그 호환은 확인한다. 원형 외형 보존은 불필요하며 표시·재생성 fallback은 제거한다. 숨은 충돌·판정·리그 루트·스폰·트리거와 게임 기능은 보존한다. 후보가 없으면 기존 공급 GAP로 남기며 원형 유지나 자산 미연결 상태를 완료로 처리하지 않는다.':'기본값은 플레이어·적·NPC·무기·아이템·건축물·지형·배경·식생·소품·UI·VFX·오디오까지 목적 있는 에셋을 적용하는 것이다. primitive/샘플 모형은 prototype fallback만 허용하고 Visual Debt로 남긴다.',
    'Hero 품질 대상(플레이어, 주 보스/적, 시그니처 무기, 핵심 랜드마크/시작지역)은 전체 게임의 스타일 기준점으로 먼저 완성한다.',
    '배경과 환경은 후순위 장식이 아니다. 전경/중경/배경, 지역 랜드마크, set dressing, 환경 스토리텔링, 이동/전투 가독성을 실제 플레이 화면에서 확보한다.',
    '권리가 검증된 기존 에셋은 원본을 덮어쓰지 않고 파츠 재조합·실루엣/비율·재질·지역/정예/보스 파생·LOD 최적화 등 derived 변형으로 게임 고유 에셋화할 수 있다.',
    '서로 다른 에셋 팩을 원형 그대로 섞은 kitbash/sample-project 느낌은 완료가 아니다. Art Bible/재질/실루엣/조명/UI/VFX 언어를 통일한다.',
    '배경은 세계관·지역·서사 맥락에 맞고 몬스터는 생태·전투 역할이 읽히는 실루엣과 표현을 가져야 한다.',
    '액션·전투 캐릭터는 Web부터 IDLE/MOVE/ATTACK/HIT/DEATH 상태를 실제 게임 상태와 연결하고 표현 런타임을 통과한 뒤 native 플랫폼으로 이어간다.',
    plan.companyGraphicsLibrary?.enabled?'바이브 자체 제작물은 연습 전용이다. 품질 점수나 런타임 QA 통과 여부와 관계없이 게임 사용·공용 라이브러리 등록·승격·재사용을 금지한다. 기존 GRAPHICS_PRODUCTION·ASSET_DEVELOPMENT 책임 작업에서 연습 종료 직후 연습 파일·미리보기·원장 등록을 영구 삭제하고 비자산 학습 결과와 삭제 경로 증거만 남긴다. 실제 게임은 검증된 CC0 원본을 수정한 파생 자산만 사용한다. 이미 게임이 사용하는 공유 파일은 소비처 확인과 안전한 교체 전에 삭제하지 않는다.':'',
    plan.companyGraphicsLibrary?.enabled?`캐릭터 플랫폼 프로필=${plan.companyGraphicsLibrary.platformProfile}; Unity/Roblox 바이너리·리그는 직접 공유하지 않고 공통 실루엣/체형/장비 의미만 공유한 뒤 네이티브 재authoring한다.`:'',
    plan.companyGraphicsLibrary?.enabled?`액션 모션 최소 커버리지=${JSON.stringify(plan.companyGraphicsLibrary.motionMinimums)}; weaponPacks=${plan.companyGraphicsLibrary.weaponPacks.join('|')}`:'',
    plan.companyGraphicsLibrary?.survivalWildlife?.enabled?`생존 야생동물 자산팩: species=${plan.companyGraphicsLibrary.survivalWildlife.species.join('|')}; skins=${plan.companyGraphicsLibrary.survivalWildlife.playerSkins.join('|')}; 목표=${plan.companyGraphicsLibrary.survivalWildlife.visualQuality.style||'POLISHED_STYLIZED_LOW_POLY'}`:'',
    plan.companyGraphicsLibrary?.survivalWildlife?.requested?`이번 작업은 생존형 캐릭터/야생동물 그래픽·스킨·모션 자산을 실제 게임에 적용한다. 대상 동물=${plan.companyGraphicsLibrary.survivalWildlife.requestedSpecies||'ALL_FOREST_WILDLIFE'}. 플레이어는 가속/제동/회전/점프착지/도구그립까지 관절 모션을 사용하고, 동물은 종별 보행·달리기·먹이행동·경계·공격·피격·사망을 별도 리그 모션으로 만든다. 최종 동물은 primitive-only 금지, 종 실루엣/해부학/스킨 재질 차이를 확보하고 Roblox에서는 Animator/AnimationController+Motor6D/Bone, 가능하면 IKControl로 발 접촉을 보정한다. 레퍼런스의 품질·가독성은 맞추되 제3자 원본 메시/텍스처/스킨/애니메이션을 추출하거나 복제하지 않는다.`:'',
    plan.companyGraphicsLibrary?.duelCombatMotion?.enabled?`결투형 전투 모션=${plan.companyGraphicsLibrary.duelCombatMotion.target}; 무기=${plan.companyGraphicsLibrary.duelCombatMotion.weaponFamilies.join('|')}; 맨손 격투=${plan.companyGraphicsLibrary.duelCombatMotion.unarmedStyles.join('|')}; 역할=${plan.companyGraphicsLibrary.duelCombatMotion.requiredRoles.join('|')}`:'',
    plan.companyGraphicsLibrary?.duelCombatMotion?.requested?`이번 작업은 결투형 전투 모션을 실제 게임에 적용한다. 우선 무기=${plan.companyGraphicsLibrary.duelCombatMotion.requestedWeaponFamily||'AUTO'}; 맨손 스타일=${plan.companyGraphicsLibrary.duelCombatMotion.requestedMartialStyle||'AUTO'}; 역할=${plan.companyGraphicsLibrary.duelCombatMotion.requestedCombatRole||'LIGHT_COMBO'}. 기존 전투 책임 함수와 리그/Animator를 직접 사용하고, 대기→보법→약공 콤보→강공→대시/공중 공격→가드/패링/카운터→피격/넉다운/기상→피니셔 흐름을 연결한다. authoringPreview의 normalized phases·weaponMechanics·martialMechanics를 실제 관절 키포즈/블렌드/접촉 정렬에 사용한다. 원본 제3자 클립을 추출·재배포하지 말고 동일 역할의 독자 키포즈/타이밍으로 네이티브 구현하며 실제 런타임 검증 전 VERIFIED로 표시하지 않는다.`:'',
    plan.companyGraphicsLibrary?.reusableProductionTarget?.motion?.verifiedReusableClipTarget?`공용 모션 runtime-verified 목표=${plan.companyGraphicsLibrary.reusableProductionTarget.motion.verifiedReusableClipTarget}; base author/acquire=${plan.companyGraphicsLibrary.reusableProductionTarget.motion.baseAuthoringOrAcquisitionTarget}; safe derived=${plan.companyGraphicsLibrary.reusableProductionTarget.motion.safeDerivedVariationTarget}; reuse=${(plan.companyGraphicsLibrary.reusableProductionTarget.motion.crossGenreReuse||[]).join('|')}. PREPARED_SEMANTIC은 목표 달성으로 세지 않는다.`:'',
    plan.companyGraphicsLibrary?.reusableProductionTarget?.fullPresentationFamilies?.length?`공용 자산 전체 범위=${plan.companyGraphicsLibrary.reusableProductionTarget.fullPresentationFamilies.join('|')}; 새 시스템을 만들지 않고 기존 Studio Asset Universe gap-fill/GRAPHICS_PRODUCTION에서 채운다.`:'',

    plan.companyGraphicsLibrary?.enabled?`스튜디오 모션=${plan.companyGraphicsLibrary.studioMotionTarget}; 우선 구축=${plan.companyGraphicsLibrary.studioMotionPriority.join('→')}; 리타겟 클린업=${plan.companyGraphicsLibrary.retargetCleanupRequirements.join('|')}`:'',
    plan.companyGraphicsLibrary?.unarmedCombat?.enabled?`맨손 대전 액션=${plan.companyGraphicsLibrary.unarmedCombat.target}; 스타일=${plan.companyGraphicsLibrary.unarmedCombat.styleFamilies.join('|')}; comboRoles=${plan.companyGraphicsLibrary.unarmedCombat.comboRoles.join('|')}; 모션 메타데이터=${plan.companyGraphicsLibrary.unarmedCombat.motionMetadata.join('|')}`:'',
    plan.companyGraphicsLibrary?.unarmedCombat?.enabled?'맨손 모션은 가드/보법/주먹/팔꿈치/무릎/킥/방어·카운터/잡기·던지기/낙법·기상/무협 판타지/대전 리액션을 계속 확장한다. 애니메이션 타이밍 마커는 표현·동기화 정보이며 데미지·히트박스·쿨다운·콤보 판정 권한을 갖지 않는다.':'',
    plan.companyGraphicsLibrary?.bipedCreature?.enabled?`두발 몬스터=${plan.companyGraphicsLibrary.bipedCreature.target}; 체형=${Object.keys(plan.companyGraphicsLibrary.bipedCreature.taxonomy||{}).join('|')}; 고블린=${plan.companyGraphicsLibrary.bipedCreature.goblinProfile.family||'n/a'}; 미노타우로스=${plan.companyGraphicsLibrary.bipedCreature.minotaurProfile.family||'n/a'}`:'',
    plan.companyGraphicsLibrary?.bipedCreature?.enabled?'두발 몹은 인간형 리그를 재사용할 수 있어도 체형/체중/보폭/회전/공격/피격/사망 모션 정체성을 따로 검증한다. 속도 배율만 바꾼 인간 걷기로 종 차이를 대체하지 않는다.':'',
    plan.companyGraphicsLibrary?.styleVariants?.enabled?`Style Variant=${plan.companyGraphicsLibrary.styleVariants.supportedStyles.join('|')}; cartoon transforms=${(plan.companyGraphicsLibrary.styleVariants.cartoonProfile.allowed||[]).join('|')}; graph=${plan.companyGraphicsLibrary.styleVariants.interLibraryBindings.join('→')}`:'',
    plan.companyGraphicsLibrary?.styleVariants?.enabled?'카툰 등 컨셉 변형은 비율·실루엣·키포즈·anticipation·squash/stretch·반동·표정·재질·VFX를 변형하되 이동속도/히트박스/데미지/쿨다운/authoritative root movement와 contact marker 의미를 보존한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.enabled?`Motion Director=${plan.companyGraphicsLibrary.motionDirector.target}; channels=${plan.companyGraphicsLibrary.motionDirector.compositionChannels.join('|')}; libraries=${plan.companyGraphicsLibrary.motionDirector.libraryGraphNodes.join('→')}`:'',
    plan.companyGraphicsLibrary?.motionDirector?.enabled?'Motion DNA와 호환성 그래프를 기준으로 상체/하체/사지/머리/꼬리/날개/VFX/오디오/카메라를 조합하고, 거리·방향·속도·지형·벽·이전 모션을 Context Selector에 넣어 가장 맞는 표현을 선택한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.enabled?'스킬은 PREPARE→CHARGE/CHANNEL→AIM→RELEASE→IMPACT_RESPONSE→RECOVERY 문법을 사용하고, 피격은 방향/높이/강도/현재자세/벽/공중상태로 Reaction Matcher가 표현을 고른다. Pair Motion은 잡기·던지기·피니셔 등 2인 정렬을 플랫폼별로 검증한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.enabled?'Motion Mutation과 Variation Memory로 Mirror/stance/pose/anticipation/style 파생과 반복 억제를 수행하되 데미지·히트박스·쿨다운·콤보/캔슬·이동 권한은 게임플레이가 유지한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.transitionDirector?.enabled?'Transition Director가 locomotion/combat/skill/reaction/traversal 전환의 pose/root velocity/angular/contact/event sync를 점수화하고 hard pop·접촉 snap·event desync를 FAIL 처리한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.automaticContactQa?.enabled?'Automatic Contact QA가 발 미끄러짐/발고정/손-무기/입·뿔·발톱·꼬리 접촉/2인 정렬/메시 관통/impact event offset을 측정하며 실패 시 검증 승격을 막는다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.gameplayEventMotionBinding?.enabled?'Gameplay event가 추가되면 필요한 motion grammar를 자동 매핑하고 없는 role은 PREPARED_SEMANTIC gap으로 생성하되 실제 판정 권한은 게임플레이가 유지한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.proceduralMotionLayer?.enabled?'Procedural Motion Layer가 foot IK/경사/계단/골반/척추/시선/손그립/꼬리·날개 균형을 플랫폼 예산 안에서 보정한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.groupMotionDirector?.enabled?'Group/Multi-Actor Motion은 pack surround/formation/swarm/보스+소환수/잡기·협동 피니셔 등을 actor spacing·phase offset·contact alignment로 조정하며 AI 의사결정을 침범하지 않는다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.emotionIntentLayer?.enabled?'Emotion/Intent Layer는 calm/alert/aggressive/afraid/confident/enraged/injured/exhausted 등을 자세·호흡·시선·척추·손/발톱 긴장·idle/recovery에 additive 표현한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.motionLod?.enabled?'Motion LOD는 NEAR/MID/FAR에서 layering/IK/시선/secondary/facial/VFX 수준만 줄이고 hit/collision/gameplay 의미는 바꾸지 않는다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.motionLineage?.enabled?'Motion Lineage는 source→cleanup→semantic parent→archetype→style→platform→target-game verification 계보와 hash/provenance를 보존하고 부모 개선 시 파생본을 재검증 대상으로 표시한다.':'',
    plan.companyGraphicsLibrary?.motionDirector?.runtimeMotionLearning?.enabled?'Runtime Motion Learning은 실제 검증 PASS/FAIL만 기존 LIVING_MOTION·ANIMATION_FEEL 학습 모터에 공급한다. PREPARED_SEMANTIC과 raw telemetry는 positive mastery/직접 training 근거가 아니다.':'',
    plan.companyGraphicsLibrary?.motionBootstrap?.setCount?`모션 시드 세트=${plan.companyGraphicsLibrary.motionBootstrap.setCount}개; archetypes=${plan.companyGraphicsLibrary.motionBootstrap.archetypes.join('|')}; 상태=${plan.companyGraphicsLibrary.motionBootstrap.status}. PREPARED_SEMANTIC은 실제 네이티브 클립 PASS가 아니며 실게임 런타임 검증 후에만 승격한다.`:'',
    plan.companyGraphicsLibrary?.motionAutoGapFill?.enabled?`자동 모션 Gap Fill: auditSets=${plan.companyGraphicsLibrary.motionAutoGapFill.auditedSetCount}; incomplete=${plan.companyGraphicsLibrary.motionAutoGapFill.incompleteSetCount}; semanticSeeds=${plan.companyGraphicsLibrary.motionAutoGapFill.plannedSemanticSeedCount}; fillOrder=${plan.companyGraphicsLibrary.motionAutoGapFill.fillOrder.join('→')}`:'',
    plan.companyGraphicsLibrary?.motionAutoGapFill?.enabled?'빈칸은 호환 검증 모션 재사용→안전한 파생→저장소/외부 검증 후보→PREPARED_SEMANTIC 시드→네이티브 신규 제작 순으로 자동 계획한다. 의미 시드는 자동 생성해도 VERIFIED로 승격하지 않는다.':'',
    plan.companyGraphicsLibrary?.motionAutoGapFill?.sharedGenreKits?.state==='PREPARED_SEMANTIC_RUNTIME_UNVERIFIED'
      ?`공용 직업/몬스터 모션 선택: 장르=${plan.companyGraphicsLibrary.motionAutoGapFill.sharedGenreKits.genre}; 직업=${plan.companyGraphicsLibrary.motionAutoGapFill.sharedGenreKits.career?.id||'NONE'}; 종족=${plan.companyGraphicsLibrary.motionAutoGapFill.sharedGenreKits.monster?.id||'NONE'}. 캐릭터 역할 상속과 기술 시전/반격/회복/제작 동작, 몬스터 종별 관절·컨택트 곡선은 제작 시드이며 실제 3D 리그 대응·키프레임·장비 접촉·엔진 런타임 검증 후에만 승인한다. 게임별 스타일·장르·기존 밸런스/저장/전투 판정을 유지한다.`
      :'',
    plan.companyGraphicsLibrary?.motionAutoGapFill?.sharedGenreKits?.state==='GENRE_MAPPING_REQUIRED'
      ?'공용 모션이 요청됐지만 지원하는 장르 식별이 빠졌다. 기존 게임 장르를 유지하며 매핑 요청을 남기고 기본 RPG로 덮지 않는다.':'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.enabled?`Studio Asset Universe=${plan.companyGraphicsLibrary.studioAssetUniverse.target}; families=${plan.companyGraphicsLibrary.studioAssetUniverse.families.join('|')}; creatureBodyPlans=${plan.companyGraphicsLibrary.studioAssetUniverse.creatureBodyPlans.length}; species=${plan.companyGraphicsLibrary.studioAssetUniverse.creatureSpecies.length}; biomes=${plan.companyGraphicsLibrary.studioAssetUniverse.biomes.length}`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.baseMaterialLibrary?.atomCount?`Composable Base Materials=${plan.companyGraphicsLibrary.studioAssetUniverse.baseMaterialLibrary.atomCount}; families=${Object.keys(plan.companyGraphicsLibrary.studioAssetUniverse.baseMaterialLibrary.families||{}).join('|')}; mutationAxes=${plan.companyGraphicsLibrary.studioAssetUniverse.baseMaterialLibrary.mutationAxes.join('|')}`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.variantRecipeTemplates?.length?`Variant Recipes=${plan.companyGraphicsLibrary.studioAssetUniverse.variantRecipeTemplates.map(row=>row.id+':'+row.mutationStrength).join('|')}; 일반/지역/세력/정예/보스/히어로 변형은 색상 변경만으로 구분하지 말고 identity budget을 충족한다.`:'',
    plan.baseMaterialLoadout?.selectedAtomCount?`Game Base Material Loadout recipe=${plan.baseMaterialLoadout.recipe?.id||'NORMAL_VARIANT'}; atoms=${Object.entries(plan.baseMaterialLoadout.families||{}).map(([family,atoms])=>family+':'+atoms.join(',')).join('|')}`:'',
    plan.allGameDynamicLibraryBinding?.required?`[ALL GAME DYNAMIC INTERNAL LIBRARY] target=${String(plan.target||'').toUpperCase()}; libraryVersion=${plan.allGameDynamicLibraryBinding.libraryVersion}; registryScanned=${plan.allGameDynamicLibraryBinding.evaluatedAssetCount}/${plan.allGameDynamicLibraryBinding.registryAssetCount}; compatibleCandidates=${plan.allGameDynamicLibraryBinding.compatibleCandidateCount}; baseAtoms=${plan.allGameDynamicLibraryBinding.baseMaterialAtomCount}; fingerprint=${plan.allGameDynamicLibraryBinding.fingerprint}; platformOrder=ROBLOX>UNITY>WEB. 모든 registry asset을 매 BUILD_UP 재평가하고 안전/권리/플랫폼/역할 호환 후보는 점수나 개수 제한으로 제외하지 않는다. 상세 source context rotation은 읽기 최적화일 뿐 현재 BUILD_UP eligibility를 줄이지 않는다.`:'',
    plan.allGameDynamicLibraryBinding?.required?'기존 게임 시스템이 있는 family는 동적 family registry를 실제 책임 소스가 소비해야 한다. 선택표/상수/마커/manifest만 추가한 상태는 적용이 아니다. 시스템이 없을 때만 근거 있는 NOT_APPLICABLE이 가능하다. 플랫폼이 다르면 바이너리를 그대로 복사하지 말고 같은 내부 자산 계보를 플랫폼 네이티브 표현으로 적응한다.':'',
    plan.target==='web'&&plan.allGameDynamicLibraryBinding?.required?'[WEB GAME INTERNAL MODULE BINDING] 웹 빌드업도 공용 자산 12계열(CHARACTER/CREATURE/BUILDING/ENVIRONMENT/WEAPON/SKILL/MATERIAL/AUDIO/VFX/UI/MOTION/PROP)을 매 회차 전부 검토한다. 현재 웹게임 소스에 실제 존재하는 책임 시스템에 한해서 검증된 권리·역할·스타일·웹 런타임 호환 자산을 기존 렌더러, 3D 메시, 애니메이션, WebAudio, DOM/UI 소비 코드에 직접 연결한다. 웹 대상 코드의 각 계열은 실제 APPLIED 소스 증거 또는 해당 게임에 시스템이 없다는 NOT_APPLICABLE 근거를 남긴다. 타 플랫폼 바이너리 복사, 임의 생물·파츠·도형 생성, 메타데이터만 추가하는 적용, 기존 저장·밸런스 변경을 금지한다. 정확한 변경 소스와 웹 브라우저 모바일·렌더·입력·저장 런타임 증거가 없으면 완료가 아니며, 누락/실패는 기존 게임·단계별 자산 복구와 인과 재시도로 환원한다. 별도 제작 파이프라인이나 전역 작업 중단을 만들지 않는다.':'',
    plan.target==='roblox'&&plan.baseMaterialLoadout?.robloxSelectionHandoff?.handoffRequired?'[ROBLOX STUDIO ASSET SELECTION HANDOFF] Roblox 자산 선택 원본은 company-development-roblox-bootstrap.mjs#buildRobloxStudioAssetBootstrapPlan 하나만 사용한다. BUILD_UP baseMaterialLoadout과 shared GameConfig.StudioAssets는 같은 libraryVersion/selectionFingerprint/family atom 목록이어야 한다. 플래너는 소스를 수정하지 않는다. CHARACTER/CREATURE/BUILDING/ENVIRONMENT/WEAPON/SKILL/MATERIAL/AUDIO/VFX/UI/MOTION/PROP 12개 계열을 모두 평가하고 선택 결과를 Vibe2/Vibe3에 전달한다. Vibe2/Vibe3는 현재 게임에 존재하는 각 시스템을 APPLIED 또는 근거가 있는 NOT_APPLICABLE로 판정하고 APPLIED 계열을 기존 책임 소스의 실제 네이티브 표현에 바인딩한다. Roblox 적용 증거는 local STUDIO_ASSET_BINDING_VERSION = 2, local STUDIO_ASSET_SELECTION = {...}, local STUDIO_ASSET_FAMILY_STATUS = { CHARACTER = "APPLIED" 또는 "NOT_APPLICABLE", ... } 형태로 12개 계열을 전부 기록한다. 이 증거 테이블은 실제 Instance/Model/MeshPart/Material/Sound/Particle/Trail/UI/Animator 바인딩을 대신할 수 없다. 배경·지형·마을·집·학교·상점·건물·랜드마크·나무·바위·가구·표지판 등 맵 구성도 ENVIRONMENT/BUILDING/PROP 자산을 실제 사용한다. 마커/선택 목록만 추가하는 no-op, 단순 Part 반복, 색상 변경만으로 업그레이드 완료 처리하는 것은 금지한다. 게임에 없는 시스템은 에셋 조건 때문에 새로 만들지 말고 NOT_APPLICABLE 근거를 기록한다. 게임 규칙·데미지·쿨다운·저장·진행·네트워크 권한은 바꾸지 않는다.':'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.baseMaterialRotation?.policy?.status==='ACTIVE_AUTOMATIC_ROTATION'?`Base Material Rotation=AUTO; retire=${plan.companyGraphicsLibrary.studioAssetUniverse.baseMaterialRotation.current.retireCount||0}; graduate=${plan.companyGraphicsLibrary.studioAssetUniverse.baseMaterialRotation.current.graduateCount||0}; refill=${plan.companyGraphicsLibrary.studioAssetUniverse.baseMaterialRotation.current.refillCount||0}; 중복/검증실패/반복 호환실패/장기 미사용 재료는 제작 활성 풀에서 제외하고, 마스터 재료는 제작 재사용은 유지한 채 학습·확장 풀에서 졸업시켜 기존 24H Gap Fill이 새 다양성 슬롯을 같은 사이클에 채운다.`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.enabled?`Universal Coverage=${plan.companyGraphicsLibrary.studioAssetUniverse.coverage.overallCoveragePercent||0}%; missingSlots=${plan.companyGraphicsLibrary.studioAssetUniverse.coverage.missingSlotCount||0}; preparedSeeds=${plan.companyGraphicsLibrary.studioAssetUniverse.plannedSemanticSeedCount}; highestGap=${plan.companyGraphicsLibrary.studioAssetUniverse.highestPriorityGap?.family||'none'}:${plan.companyGraphicsLibrary.studioAssetUniverse.highestPriorityGap?.subfamily||'none'}`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.conceptDirector?.enabled?`Concept Director=${(plan.companyGraphicsLibrary.studioAssetUniverse.conceptDirector.requested?.weightedStyles||[]).map(x=>x.family+':'+Math.round(x.weight*100)).join('|')||'adaptive'}; 자유 혼합 컨셉은 캐릭터·몬스터·무기·모션·VFX·오디오·건축·바이옴·조명·UI·서사 표현에 함께 전파하고 게임별 Style Lock이 최종 우선한다.`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.gameVisualDna?.fingerprint?`Game Visual DNA=${plan.companyGraphicsLibrary.studioAssetUniverse.gameVisualDna.fingerprint}; 이후 업데이트는 이 게임 고유 스타일/월드 언어를 먼저 읽고 유지한다.`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.loadout?`Asset Loadout unresolved=${plan.companyGraphicsLibrary.studioAssetUniverse.loadout.unresolved?.length||0}; 검증 회사 자산과 호환/사용 이력 우선으로 자동 선택하고 잠금 선택은 보존한다.`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.loadout?`Low-quality fallback=${plan.companyGraphicsLibrary.studioAssetUniverse.loadout.lowQualityFallbackCount||0}; 품질 점수는 바인딩 차단선이 아니다. 더 좋은 안전·호환 대안이 없으면 현재 선택 자산을 실제 연결하고 quality debt를 유지하며 worst-part-first로 개선한다.`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.worldGenerationStudio?.enabled?`World Generation Studio는 허용된 이미지/내부 게임/다중 레퍼런스에서 지형·길·밀도·시야·랜드마크 위계 같은 추상 구조만 학습한다. 특정 보호 작품의 맵/랜드마크/장면을 그대로 복제하지 않는다. Map DNA→macro terrain→route graph→zone→micro props→initial prewarm→chunk/LOD streaming→reachability/mobile QA 순으로 연결한다. referenceImages=${plan.companyGraphicsLibrary.studioAssetUniverse.worldGenerationStudio.referenceImageStudies?.length||0}, verifiedObservations=${plan.companyGraphicsLibrary.studioAssetUniverse.worldGenerationStudio.verifiedObservationCount||0}.`:'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.enabled?'의복은 layer/clipping/theme grammar, 건물은 modular/interior/navigation grammar, 환경은 Biome DNA/Prop Density, 몬스터는 body-plan/species/mutation/signature identity, 무기-모션과 스킬 표현은 cross-asset compatibility로 자동 검사한다.':'',
    plan.companyGraphicsLibrary?.studioAssetUniverse?.enabled?'24H Gap Fill은 검증 회사 자산→저장소→안전 파생→라이선스 검증 외부→PREPARED_SEMANTIC→신규 네이티브 제작 순으로 우선순위를 채운다. Semantic seed는 실제 Unity/Roblox 런타임 PASS 전 VERIFIED가 아니다.':'',
    plan.target==='roblox'&&Number(plan.summary?.discoveredSameGameRobloxAssets||0)>0?`현재 Roblox 게임 소스에서 기존 Asset ID ${plan.summary.discoveredSameGameRobloxAssets}개를 발견했다. REUSE_SAME_GAME_EXISTING_ROBLOX_ASSET는 현재 게임 바인딩을 보존하는 후보지만 SOURCE_BOUND_UNVERIFIED 상태에서는 호환되는 VERIFIED_COMPANY_ASSET보다 우선하지 않고 회사 공용 VERIFIED로도 승격하지 않는다.`:'',
    '선택 순서: company-asset-library.json에 등록되고 권리·보안 검증을 통과한 내부 자산만 게임에 직접 사용한다. 캐릭터·몬스터·지형·건물·무기·소품 등 공간 개체는 실제 3D 모델 원본이 있는 자산만 최종 후보로 선택한다. 2D·2.5D 그림이나 스프라이트를 최종 3D 게임 개체로 인정하지 않는다. RPG·생존·디펜스 등 게임 장르나 이전 소비 게임에 따른 공용 사용 제한을 두지 않는다. 컨셉이 맞으면 다른 플랫폼의 내부 3D 원본도 네이티브 재제작·파츠·재질·비율·실루엣·모션 변형 후 적용한다. 외부 에셋은 기존 내부 라이브러리 수급·검증 단계에서만 참고하고, 미등록 상태로 게임에 직접 연결하지 않는다. 적합한 내부 자산이 없으면 기존 GRAPHICS_PRODUCTION 제작 루프에서 3D 자산을 등록한 뒤 선택한다. 전투·경제·저장·진행도는 바꾸지 않는다.',
    'Web에서 SVG/CSS/Canvas/절차적 JavaScript/WebAudio/Motion Engine으로 최종 품질을 만들 수 있으면 Vibe가 직접 제작한다.',
    '이모지/단순 도형/검증용 임시 그래픽/임시 모형 몹/무맥락 배경을 최종 에셋으로 사용하지 않는다.',
    'PNG/WebP 스프라이트시트, 고품질 음원, 3D 모델처럼 binary authoring이 필요한데 현재 worker가 만들 수 없으면 가짜 파일을 쓰지 말고 authoring generator 요청으로 분리한다.',
    '에셋 이유로 게임 규칙, 세이브 의미, 진행, 경제 수치를 바꾸지 않는다.',
    `preset=${clean(plan.presetId)||'none'}; reuseCandidateTypes=${plan.summary?.reuseCandidateTypes||0}; directAuthorableTypes=${plan.summary?.directAuthorableTypes||0}; missingTypes=${(plan.missingTypes||[]).join(',')||'none'}`
  ];
  for(const item of plan.assetCustomization?.items||[]){
    lines.push(`커마 제작 대상=${item.id}; family=${item.family}; base=${item.baseAssetId||'미선정'}; state=${item.status}; locked=${item.lockedParameters.join(',')||'없음'}; parameters=${JSON.stringify(item.parameters)}; operations=${JSON.stringify(item.operations)}; remaining=${item.issues.join(',')||'실제 적용·런타임 검증'}. 선언된 연결은 실제 제작 완료나 품질 PASS가 아니다.`);
  }
  for(const row of (plan.decisions||[]).slice(0,12)){
    const reuse=(row.reuseCandidates||[]).slice(0,4).map(x=>x.robloxAssetId?`${x.id}@roblox-asset-id:${x.robloxAssetId}`:x.path?`${x.id}@${x.path}`:x.id).join('|')||'none';
    const external=(row.externalCandidates||[]).slice(0,4).map(x=>x.id).join('|')||'none';
    const direct=(row.directAuthoring||[]).join('|')||'none';
    lines.push(`- type=${row.type}; reuse=${reuse}; external=${external}; direct=${direct}; order=${(row.decisionOrder||[]).join('>')}`);
    if(row.postDownloadComparison?.required){
      const cmp=row.postDownloadComparison;
      lines.push(`다운로드 후 내부자산 비교=${cmp.status}; external=${cmp.externalCandidateIds.join('|')||'none'}; internal=${cmp.internalBaselineCandidateIds.join('|')||'none'}. 외부 다운로드본은 sourceHash·라이선스·타깃 플랫폼 import를 통과한 뒤 내부 기준 자산과 같은 카메라·조명·거리·행동으로 A/B 비교한다. 컨셉은 강제 탈락 게이트가 아니라 변형 목표다. 외부 다운로드본이 현재 Style Bible/Game Visual DNA와 달라도 후보 브랜치/테스트 장면에 먼저 적용해 보고, 차이가 변형 가능한지 판단한다. 가능하면 팔레트·명도→재질/셰이더→장식→실루엣/비율→시대·기술 디테일→리그/접촉→모션 성격→UI 문법→LOD 순으로 필요한 축만 수정한 뒤 같은 조건으로 재비교한다. 변형 후 핵심 품질축 하나 이상을 개선하면서 보호 품질축을 후퇴시키지 않으면 전체 자산으로 채택할 수 있다. 전체가 안 맞아도 좋은 파츠/리그/재질/모션/디테일은 도너로 재조합할 수 있다. 동급이면 내부자산을 유지하고, 둘 다 부족하면 부분 파생 수정 후 신규 제작을 마지막에 사용한다.`);
    }
    if(row.type==='animation')lines.push(`모션 품질 비교 필수=${(row.qualitySelection?.requiredChecks||[]).join(',')}; 품질 미달 후보를 적용하지 말고 비교 결과와 선택 이유를 남긴다.`);
    if(row.motionReusePlan){
      const studio=row.motionReusePlan.studioProduction;
      if(studio)lines.push(`스튜디오 제작 단계=${studio.stages.join('>')}. 성격·의도·무게·몸 구조·무기·실루엣 기준을 정하고 주요 자세부터 검수한다. 시선→머리→중심 이동→행동→관성→정착 순서를 몸 구조에 맞게 적용한다. 호흡·귀·꼬리·날개는 존재하는 부위만 연기한다. 10초 대표 장면(관찰→이동→발견→행동→반응→회복)을 같은 게임 카메라·속도로 기준 영상과 비교하고 실패 프레임을 지정해 수정한다. 소스·클립 버전이 일치하는 영상, 모바일 성능, 실제 2인 이상 실행 증거가 없으면 검증 등록 금지. 비전투 캐릭터에 공격을 새로 추가하지 않는다.`);
      lines.push(`동작별 재사용 후보(실행 통과 아님): ${row.motionReusePlan.stateBindings.map(item=>`${item.state}=${item.candidateIds.slice(0,4).join('|')||'unresolved'}`).join('; ')}`);
      lines.push(`동작 확인 필요=${row.motionReusePlan.unresolvedStates.join(',')||'none'}; 동작 목록 미확인 후보=${row.motionReusePlan.coverageUnknownCandidateIds.slice(0,4).join('|')||'none'}. 먼저 기존 클립 목록을 확인하고 부족한 동작만 권한·라이선스·무료 제공 조건이 확인된 외부 자산으로 보충한다. 무료 여부를 라이선스만으로 추정하거나 Asset ID를 지어내지 않는다. 적합한 후보가 없을 때만 새 제작한다.`);
      lines.push(`모션 적용 검수=${row.motionReusePlan.requiredChecks.join(',')}. R6/R15/커스텀 골격과 관절을 확인하고 기존 공격 판정·쿨다운·이동 속도·저장 규칙을 모션 길이에 맞춰 바꾸지 않는다. 중단·사망·재생성 후 전환과 실제 멀티 동기화를 검사하기 전에는 검증 자산으로 승격하지 않는다.`);
    }
  }
  return lines.join('\n');
}

// [CC0 원본 확보·실제 제작] 기존 Blender→공용 원장 동기화 책임의 직접 실행 경로.
// 사용자가 지정한 실제 모델 ID/게임/역할만 가공하며, 검증 없는 자동 승격·게임 코드 교체는 하지 않는다.
export async function produceRegisteredCc0Asset({
  repoRoot=process.cwd(),assetId='',gameId='',target='web',role='',
  blender='blender',fetchImpl=globalThis.fetch,
  reconstruction=null,styleFamily='STYLIZED_FANTASY'
}={}){
  const publicHttps=value=>{
    try{
      const uri=new URL(clean(value));
      return uri.protocol==='https:'&&!uri.username&&!uri.password
        &&!/(^localhost$|\.localhost$|\.local$|\.internal$)/i.test(uri.hostname)
        &&!/^(\d{1,3}\.){3}\d{1,3}$/.test(uri.hostname)
        &&!uri.hostname.includes(':');
    }catch{return false;}
  };
  const type=clean(role).toLowerCase(),platform=clean(target).toLowerCase();
  const game=clean(gameId),id=clean(assetId);
  const style=clean(styleFamily).toUpperCase();
  if(!/^[A-Z][A-Z0-9_]{2,63}$/.test(style))throw new Error('CC0_STYLE_FAMILY_INVALID');
  const recipe=reconstruction===null?null:reconstruction;
  if(recipe!==null&&(!recipe||typeof recipe!=='object'||Array.isArray(recipe)
      ||JSON.stringify(recipe).length>950||!['WORLD','HUMANOID','CREATURE'].includes(recipe.bodyPlan)
      ||(recipe.bodyPlan==='WORLD'&&!['environment','building','prop','weapon'].includes(clean(role).toLowerCase()))))
    throw new Error('CC0_RECONSTRUCTION_RECIPE_INVALID');
  const expectedFamilies={character:'CHARACTER',creature:'CREATURE',building:'BUILDING',
    weapon:'WEAPON',environment:'ENVIRONMENT',prop:'PROP'};
  if(!/^[a-z0-9][a-z0-9._-]{1,63}$/.test(game)
    ||!['web','roblox','unity'].includes(platform)
    ||!Object.hasOwn(expectedFamilies,type)
    ||!/^[a-zA-Z0-9][a-zA-Z0-9._-]{1,159}$/.test(id))
    throw new Error('CC0_PRODUCTION_INPUT_INVALID');
  const registryPath=path.resolve(repoRoot,'company-asset-library.json');
  const registry=readJson(registryPath,{});
  const parent=(registry.assets||[]).find(asset=>clean(asset.id)===id);
  if(!parent || parent.parentSourceId || parent.derivedFromAssetId
    ||clean(parent.family||parent.category).toUpperCase()!==expectedFamilies[type]
    ||parent.securityBlocked===true || parent.quarantined===true
    ||parent.gameUseForbidden===true
    ||!/^CC0(?:-1\.0)?$/i.test(clean(parent.license))
    ||!publicHttps(parent.sourceUrl)||!publicHttps(parent.licenseEvidenceUrl))
    throw new Error('CC0_PRODUCTION_VERIFIED_PARENT_REQUIRED');
  const sourcePath=clean(parent.masterGlb||parent.path).replace(/^\/+/,'');
  const declaredHash=clean(parent.masterGlbHash||parent.sourceHash).toLowerCase();
  if(!/^assets\/[a-z0-9_.\/-]+\.glb$/i.test(sourcePath)
    ||sourcePath.split('/').includes('..')||!/^[a-f0-9]{64}$/.test(declaredHash))
    throw new Error('CC0_PRODUCTION_SOURCE_PIN_REQUIRED');
  const root=fs.realpathSync(repoRoot);
  const assetsRoot=fs.realpathSync(path.join(root,'assets'));
  const full=path.resolve(root,sourcePath);
  if(!full.startsWith(assetsRoot+path.sep))throw new Error('CC0_SOURCE_PATH_INVALID');
  const exactHash=file=>crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');
  const localSource=()=>{
    try{
      const real=fs.realpathSync(full),stat=fs.lstatSync(full);
      return real.startsWith(assetsRoot+path.sep) && stat.isFile()&&!stat.isSymbolicLink()
        &&stat.size>=20&&stat.size<=64*1024*1024&&exactHash(real)===declaredHash;
    }catch{return false;}
  };
  let acquired=false;
  if(!localSource()){
    // [다운로드] 미검증 후보 URL이 아닌, 기존 원장에 해시로 고정된 직접 파일만 가져온다.
    // 원본 파일이 존재하지만 해시가 달라졌다면 다운로드로 덮어쓰지 않는다.
    if(fs.existsSync(full))throw new Error('CC0_ORIGINAL_HASH_MISMATCH_KEEP_SOURCE');
    const originalUrl=clean(parent.downloadUrl||parent.sourceDownloadUrl);
    if(!publicHttps(originalUrl))throw new Error('CC0_PINNED_DOWNLOAD_URL_REQUIRED');
    const url=new URL(originalUrl);
    if(!['opengameart.org','raw.githubusercontent.com','github.com','kenney.nl','quaternius.com'].includes(url.hostname)
      ||!/\.(?:glb)$/i.test(url.pathname))throw new Error('CC0_DOWNLOAD_HOST_OR_FORMAT_BLOCKED');
    if(typeof fetchImpl!=='function')throw new Error('CC0_DOWNLOAD_UNAVAILABLE');
    const response=await fetchImpl(url.href,{signal:AbortSignal.timeout(120000),redirect:'error'});
    if(!response.ok)throw new Error('CC0_DOWNLOAD_HTTP_'+response.status);
    if(Number(response.headers?.get('content-length')||0)>64*1024*1024)throw new Error('CC0_DOWNLOAD_TOO_LARGE');
    const chunks=[];let size=0,hash=crypto.createHash('sha256');
    for await(const part of response.body){
      size+=part.byteLength;
      if(size>64*1024*1024)throw new Error('CC0_DOWNLOAD_TOO_LARGE');
      const bytes=Buffer.from(part);hash.update(bytes);chunks.push(bytes);
    }
    if(size<20||hash.digest('hex')!==declaredHash)throw new Error('CC0_DOWNLOAD_HASH_MISMATCH');
    const bytes=Buffer.concat(chunks);
    if(bytes.toString('ascii',0,4)!=='glTF'||bytes.readUInt32LE(4)!==2
      ||bytes.readUInt32LE(8)!==size)throw new Error('CC0_DOWNLOAD_GLB_INVALID');
    fs.mkdirSync(path.dirname(full),{recursive:true});
    const realParent=fs.realpathSync(path.dirname(full));
    if(!realParent.startsWith(assetsRoot+path.sep))throw new Error('CC0_DOWNLOAD_DIRECTORY_ESCAPE');
    const temp=full+'.cc0-download-'+process.pid;
    try{
      fs.writeFileSync(temp,bytes,{flag:'wx'});
      fs.renameSync(temp,full);acquired=true;
    }finally{try{fs.unlinkSync(temp);}catch{}}
  }
  // [다중 원본·변형 제작] 기존 종류별 단일 슬롯은 서로 다른 건물·지형·소품을 덮어쓸 수 있었다.
  // 원본 ID/스타일/재구성 레시피를 결정론적으로 분리하되, 기존 검증 파생본은 그 경로 그대로 보존한다.
  const recipeIdentity=JSON.stringify({sourceAssetId:id,styleFamily:style,reconstruction:recipe});
  const fingerprint=crypto.createHash('sha256').update(recipeIdentity).digest('hex').slice(0,12);
  const label=id.toLowerCase().slice(0,36);
  const slot=type+'-'+label+'-'+fingerprint;
  const legacyPath='assets/generated/'+platform+'/'+game+'/'+type;
  const legacyEvidence=readJson(path.join(root,legacyPath,'evidence.json'),{});
  const legacyApplication=readJson(path.join(root,legacyPath,'application.json'),{});
  const legacyMatches=fs.existsSync(path.join(root,legacyPath,'asset.glb'))
    &&clean(legacyEvidence?.sourceMesh?.libraryParentAssetId)===id
    &&clean(legacyEvidence?.sourceMesh?.sourceSha256)===declaredHash
    &&clean(legacyApplication?.style?.sourceStyleFamily).toUpperCase()===style
    &&(recipe===null?legacyEvidence?.meshReconstruction==null:
      JSON.stringify({bodyPlan:legacyEvidence?.meshReconstruction?.bodyPlan,
        morph:legacyEvidence?.meshReconstruction?.morph||{},
        detail:legacyEvidence?.meshReconstruction?.detail||'KEEP',
        additions:legacyEvidence?.meshReconstruction?.additions?.map(row=>({
          kind:row.kind,mode:row.mode,sourceAssetId:row.sourceAssetId,sourceSha256:row.sourceSha256,
          attachmentBone:row.attachmentBone
        }))||[],removals:legacyEvidence?.meshReconstruction?.removals||[]})
      ===JSON.stringify({bodyPlan:recipe.bodyPlan,morph:recipe.morph||{},
        detail:recipe.detail||'KEEP',additions:recipe.add||[],removals:recipe.remove||[]}));
  const derivedPath=legacyMatches?legacyPath:'assets/generated/'+platform+'/'+game+'/'+slot;
  const output=path.resolve(root,derivedPath);
  const producedFiles=['asset.glb','master.glb','preview.png','evidence.json','application.json'];
  const registeredId='derived-'+platform+'-'+game+'-'+(legacyMatches?type:slot);
  // [검증 후 반영] 신규 제작은 임시 출력물에서 원본·GLB·미리보기를 확인한 뒤만 승격한다.
  // 이미 있는 파생본도 매번 동일한 검사를 수행하며 변조 시 원본이나 등록부를 건드리지 않는다.
  let authored=false,stagedOutput=null;
  if(!fs.existsSync(output)){
    const staging=output+'.cc0-stage-'+process.pid;
    if(fs.existsSync(staging))throw new Error('CC0_DERIVED_STAGE_BUSY');
    try{
      fs.mkdirSync(path.dirname(output),{recursive:true});
      const args=['-b','--python','assets/native-authoring/build-game-visual.py','--',
        '--output',staging,'--asset-id',game+'-'+slot,'--profile',type,
        '--target',platform,'--source-model',sourcePath,'--module','object',
        '--source-license',parent.license,'--source-credit',clean(parent.sourceUrl),
        '--library-parent-id',id,'--library-source-sha256',declaredHash,
        '--style-json',JSON.stringify({sourceStyleFamily:style}),
        ...(recipe?['--reconstruct-json',JSON.stringify(recipe)]:[])];
      execFileSync(blender,args,{cwd:root,stdio:'pipe',timeout:240000,maxBuffer:4*1024*1024});
      stagedOutput=staging;
    }catch(error){
      if(fs.existsSync(staging))fs.rmSync(staging,{recursive:true,force:true});
      throw error;
    }
  }
  try{
    const candidateOutput=stagedOutput||output;
    const evidence=readJson(path.join(candidateOutput,'evidence.json'),{});
    const application=readJson(path.join(candidateOutput,'application.json'),{});
    const prior=evidence?.meshReconstruction;
    if(clean(application?.style?.sourceStyleFamily).toUpperCase()!==style
      ||Boolean(prior)!==Boolean(recipe)
      ||(recipe&&JSON.stringify({bodyPlan:prior?.bodyPlan,morph:prior?.morph,detail:prior?.detail})
        !==JSON.stringify({bodyPlan:recipe.bodyPlan,morph:recipe.morph||{},detail:recipe.detail||'KEEP'})))
      throw new Error('CC0_DERIVED_OUTPUT_RECIPE_CHANGED_KEEP_FOR_REVIEW');
    if(producedFiles.some(file=>!fs.existsSync(path.join(candidateOutput,file)))
      ||clean(evidence?.sourceMesh?.sourceSha256)!==declaredHash
      ||clean(evidence?.sourceMesh?.libraryParentAssetId)!==id
      ||evidence?.pbrMeshQa?.pass!==true
      ||Boolean(prior)!==Boolean(recipe)
      ||(recipe&&(prior?.meshStaticQaPass!==true||prior?.sourceGeometryActuallyChanged!==true))
      ||clean(evidence?.artifactHash)!==exactHash(path.join(candidateOutput,'asset.glb'))
      ||clean(evidence?.previewHash)!==exactHash(path.join(candidateOutput,'preview.png'))
      ||clean(application?.masterSha256)!==clean(evidence?.artifactHash))
      throw new Error('CC0_DERIVED_OUTPUT_STALE_KEEP_FOR_REVIEW');
    const relativeCandidate=path.relative(root,candidateOutput).replaceAll('\\','/');
    const assetHash=exactHash(path.join(candidateOutput,'asset.glb'));
    const masterHash=exactHash(path.join(candidateOutput,'master.glb'));
    const assetInspection=inspectVibeSourceGlb({repoRoot:root,source:{
      path:relativeCandidate+'/asset.glb',sourceHash:assetHash}});
    const masterInspection=inspectVibeSourceGlb({repoRoot:root,source:{
      path:relativeCandidate+'/master.glb',sourceHash:masterHash}});
    if(assetInspection.status!=='INSPECTED_RECONSTRUCTION_INPUT'
      ||masterInspection.status!=='INSPECTED_RECONSTRUCTION_INPUT'
      ||!/^[a-f0-9]{64}$/.test(clean(assetInspection.inventory?.visibleGeometrySha256))
      ||assetInspection.inventory.visibleGeometrySha256!==masterInspection.inventory?.visibleGeometrySha256)
      throw new Error('CC0_DERIVED_GLB_STATIC_QA_FAILED');
    if(recipe){
      const originalInspection=inspectVibeSourceGlb({repoRoot:root,source:{
        path:sourcePath,sourceHash:declaredHash}});
      if(originalInspection.status!=='INSPECTED_RECONSTRUCTION_INPUT'
        ||originalInspection.inventory?.visibleGeometrySha256===assetInspection.inventory.visibleGeometrySha256)
        throw new Error('CC0_DERIVED_GEOMETRY_RECONSTRUCTION_NOT_OBSERVED');
    }
    if(stagedOutput){
      fs.renameSync(stagedOutput,output);
      stagedOutput=null;
      authored=true;
    }
  }finally{
    if(stagedOutput&&fs.existsSync(stagedOutput))
      fs.rmSync(stagedOutput,{recursive:true,force:true});
  }
  // [원장·실사용 추적] 원본·파생본은 건드리지 않고 기존 동기화 함수만 호출한다.
  const sync=synchronizeCompanyCommonAssetRegistry({repoRoot:root,persist:true,consumerGameIds:[game]});
  const entry=sync.registry.assets.find(asset=>clean(asset.id)===registeredId);
  if(!entry||clean(entry.parentSourceId)!==id
    ||entry.productionVerified===true||entry.verifiedCompanyReusable===true)
    throw new Error('CC0_DERIVATIVE_REGISTRATION_UNVERIFIED');
  // [기존 게임 바인딩 전달] 해시로 고정된 새 GLB만 기존 개발 워커에 전달한다.
  // 제작·원장 등록을 Roblox 네이티브 import, 소스 바인딩 또는 런타임 PASS로 오인하지 않는다.
  const artifactPath=derivedPath+'/asset.glb';
  const artifactSha256=exactHash(path.join(output,'asset.glb'));
  const catalog=readJson(path.join(root,'game-catalog.json'),{games:[]});
  const catalogGame=(catalog.games||[]).find(row=>clean(row.id||row.gameId)===game);
  const nativeGamePath=platform==='roblox'?clean(catalogGame?.robloxProjectPath||catalogGame?.canonical?.sources?.roblox?.projectPath):
    platform==='unity'?clean(catalogGame?.unityProjectPath||catalogGame?.canonical?.sources?.unity?.projectPath):null;
  return Object.freeze({assetId:entry.id,sourcePath,sourceHash:declaredHash,
    output:derivedPath,sourceAssetId:id,variantFingerprint:fingerprint,acquired,authored,registered:true,
    artifactPath,artifactSha256,sourceBoundConsumerGameIds:entry.sourceBoundConsumerGameIds||[],
    nativeApplication:Object.freeze({gameId:game,platform:platform.toUpperCase(),nativeGamePath:nativeGamePath||null,
      masterGlbPath:derivedPath+'/master.glb',assetGlbPath:artifactPath,artifactSha256,
      previewPath:derivedPath+'/preview.png',applicationPath:derivedPath+'/application.json',
      sourceRevision:null,candidateRevision:null,
      stage:'EXISTING_GAME_SOURCE_BINDING_AND_NATIVE_RUNTIME_QA_REQUIRED',
      sourceMutationPerformed:false,nativeImportVerified:false,runtimeVerified:false,
      gameplayAndSaveMutationAllowed:false}),
    runtimeVerified:false,productionVerified:false,gameAutoApplied:false,
    nextAction:'EXISTING_GAME_SOURCE_WORKER_NATIVE_IMPORT_BIND_THEN_RUNTIME_VISUAL_MOBILE_QA'});
}

if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
  const args=Object.fromEntries(process.argv.slice(2).filter(x=>x.startsWith('--')&&x.includes('=')).map(x=>{const [k,...v]=x.slice(2).split('=');return[k,v.join('=')]}));
  const repoRoot=clean(args.root)||process.cwd();
  if(args['produce-cc0']){
    produceRegisteredCc0Asset({repoRoot,assetId:args['produce-cc0'],
      gameId:args.game,target:args.target||'web',role:args.role||'creature',
      blender:clean(args.blender)||'blender',
      styleFamily:clean(args.style)||'STYLIZED_FANTASY',
      reconstruction:args.reconstruct?JSON.parse(args.reconstruct):null}).then(result=>console.log(JSON.stringify(result,null,2)))
      .catch(error=>{console.error('CC0_PRODUCTION_FAILED='+clean(error?.message));process.exitCode=1;});
  }else{
  const task={gameId:clean(args.game),goal:clean(args.goal),target:clean(args.target)||'web'};
  const result=buildVibeAssetProductionPlan({task,target:task.target,repoRoot});
  console.log(JSON.stringify({registrySync:result.registrySync,plan:result},null,2));
  }
}

