// 파일명: assets/jaewoon-graphics-engine.js
// 역할: Graphics DNA, 시각 성능예산, A/B/C 후보검증, 다중게임 승격과 실제 그래픽 구현 범위 계획을 위한 공통 그래픽 진화 코어
// 원칙: 렌더/표현 계층만 다루며 authoritative gameplay state를 변경하지 않는다.
(function (root, factory) {
  const api = factory();
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  if (root) root.JaewoonGraphicsEngine = api;
})(typeof globalThis !== 'undefined' ? globalThis : this, function () {
  'use strict';

  const VERSION = 2;
  const STRATEGIES = Object.freeze(['KEEP','ENHANCE','COMBINE','REPLACE']);
  const TIERS = Object.freeze(['LOW','MID','HIGH']);
  const DNA_LEVELS = Object.freeze(['ASSET','CHARACTER','ARCHETYPE','ENVIRONMENT','GAME','COMPANY']);
  const SCORE_WEIGHTS = Object.freeze({
    readability:15,
    identity:15,
    actors:10,
    environment:10,
    uiHud:10,
    combatVfx:10,
    signatureScene:10,
    motionStyleMatch:5,
    mobilePerformance:10,
    licenseRegressionSafety:5,
  });
  const PROTECTED_KEYS = new Set([
    'hp','health','damage','attack','attackPower','cooldown','spawn','spawnRate','spawnCount','reward','rewards',
    'dropRate','dropRates','save','saveData','saveMeaning','progression','collision','hitbox','hitboxes','questReward',
    'economy','price','prices','combatResult','gameplayFlow'
  ].map((key) => key.toLowerCase()));
  const BLOCKED_LICENSE = ['NC','NON_COMMERCIAL','UNKNOWN','UNVERIFIED','ND','NO_DERIVATIVES','LOST_PROVENANCE'];
  const VISUAL_ANOMALY_PATTERNS = Object.freeze([
    ['SPRITE_CLIPPED',/(?:sprite.{0,20}clip|clipped.{0,20}sprite|스프라이트.{0,12}(?:잘림|클리핑))/i],
    ['ALPHA_BACKGROUND_ERROR',/(?:alpha.{0,20}(?:background|error)|투명.{0,10}(?:배경|오류))/i],
    ['ABNORMAL_SCALE',/(?:abnormal.{0,12}scale|scale.{0,12}(?:wrong|broken)|비정상.{0,10}(?:크기|스케일))/i],
    ['BLUR_OR_PIXEL_BREAK',/(?:blur|pixel.{0,10}(?:break|broken)|뭉개|픽셀.{0,10}(?:깨|손상))/i],
    ['UI_OUTSIDE_SAFE_AREA',/(?:safe.?area|ui.{0,16}(?:outside|overflow)|화면.{0,10}(?:밖|넘침)|안전.?영역)/i],
    ['LOW_CONTRAST',/(?:low.?contrast|대비.{0,10}(?:낮|부족))/i],
    ['COLOR_ONLY_ENEMY_DUPLICATE',/(?:color.?only.{0,20}(?:enemy|duplicate)|색만.{0,12}(?:다른|바꾼).{0,12}(?:적|몬스터))/i],
    ['VFX_HIDES_TELEGRAPH',/(?:vfx.{0,20}(?:hide|cover).{0,20}telegraph|이펙트.{0,16}(?:전조|공격).{0,16}(?:가림|숨김))/i],
    ['PARTICLE_EXPLOSION',/(?:particle.{0,16}(?:explosion|too many|overflow)|파티클.{0,16}(?:과다|폭증))/i],
    ['SUBJECT_LOST_IN_BACKGROUND',/(?:subject.{0,20}(?:lost|hidden).{0,20}background|배경.{0,16}(?:캐릭터|주체).{0,16}(?:묻|안 보))/i],
    ['MOBILE_ENEMY_UNREADABLE',/(?:mobile.{0,20}(?:enemy|actor).{0,20}unreadable|모바일.{0,16}(?:적|몬스터).{0,16}(?:안 보|식별|가독))/i],
    ['FONT_ICON_BLUR',/(?:font|icon).{0,16}blur|(?:폰트|아이콘).{0,16}(?:뭉개|흐림)/i],
    ['ASSET_LOAD_FAILURE',/(?:asset.{0,20}(?:load|missing|404)|(?:에셋|이미지|스프라이트).{0,16}(?:로드|누락|404|안 뜸))/i],
    ['LICENSE_LEDGER_MISSING',/(?:license.{0,16}(?:missing|ledger)|라이선스.{0,16}(?:누락|없음))/i],
    ['STYLE_DNA_MISMATCH',/(?:style.?dna.{0,16}mismatch|스타일.{0,16}(?:불일치|안 맞))/i],
    ['RIG_JOINT_MOTION_MISSING',/(?:rig.{0,20}(?:static|no joint)|관절.{0,16}(?:안 움직|고정|누락)|마네킹.{0,16}움직)/i],
    ['FOOT_CONTACT_SLIDING',/(?:foot.{0,12}(?:slid|skate)|발.{0,12}(?:미끄|접지))/i],
    ['ANIMATION_TRANSITION_POP',/(?:animation.{0,20}(?:pop|snap)|동작.{0,16}(?:끊김|튀|급변))/i],
    ['MOBILE_FRAME_BUDGET_EXCEEDED',/(?:mobile.{0,20}(?:fps|frame).{0,14}(?:drop|slow|low)|모바일.{0,18}(?:프레임|성능).{0,12}(?:하락|저하|끊))/i],
    ['LOD_TRANSITION_POP',/(?:lod.{0,20}(?:pop|flicker)|거리.{0,12}(?:모델|디테일).{0,12}(?:튀|깜빡))/i],
    ['RUNTIME_VISUAL_REGRESSION',/(?:visual.{0,20}regression|화면.{0,18}(?:회귀|역행)|이전.{0,12}(?:화면|그래픽).{0,12}(?:악화|퇴보))/i],
    // [상용급 실제 결함] 관측된 화면/소스에서 확인된 문제만 기존 그래픽 책임 함수로 보낸다.
    ['MODEL_UV_MATERIAL_FAILURE',/(?:uv.{0,16}(?:seam|broken|missing)|normal.?map.{0,16}(?:missing|broken)|텍스처.{0,12}(?:늘어|찢어|이음)|법선.{0,12}(?:오류|반전))/i],
    ['PBR_SURFACE_MISMATCH',/(?:roughness.{0,16}(?:wrong|broken)|metalness.{0,16}(?:wrong|broken)|재질.{0,12}(?:플라스틱|광택|금속성).{0,12}(?:오류|과도|부자연)|pbr.{0,12}(?:오류|불일치))/i],
    ['LIGHTING_EXPOSURE_FAILURE',/(?:over.?expos|under.?expos|lighting.{0,12}(?:blown|flat)|조명.{0,12}(?:과다|어두|날아)|노출.{0,12}(?:과다|부족))/i],
    ['CAMERA_SUBJECT_OCCLUDED',/(?:camera.{0,20}(?:occlud|block)|카메라.{0,12}(?:가림|시야)|시점.{0,12}(?:가림|차단))/i],
    ['EVENT_VFX_AUDIO_DESYNC',/(?:vfx.{0,20}(?:desync|late)|audio.{0,20}desync|타격.{0,12}(?:효과|음향).{0,12}(?:불일치|늦|안 맞)|이펙트.{0,12}(?:타이밍|싱크).{0,10}(?:오류|불일치))/i],
  ]);
  const ANOMALY_FILE_HINTS = Object.freeze({
    SPRITE_CLIPPED:['sprite','render','visual','ui'],ALPHA_BACKGROUND_ERROR:['sprite','render','visual','asset'],ABNORMAL_SCALE:['ui','hud','render','visual'],
    BLUR_OR_PIXEL_BREAK:['sprite','ui','render','visual'],UI_OUTSIDE_SAFE_AREA:['ui','hud','style','css','canvas'],LOW_CONTRAST:['ui','hud','style','css','material'],
    COLOR_ONLY_ENEMY_DUPLICATE:['sprite','visual','render','asset'],VFX_HIDES_TELEGRAPH:['vfx','effect','render','visual'],PARTICLE_EXPLOSION:['vfx','effect','particle','render'],
    SUBJECT_LOST_IN_BACKGROUND:['render','visual','environment','camera'],MOBILE_ENEMY_UNREADABLE:['sprite','render','visual','ui'],FONT_ICON_BLUR:['font','icon','ui','hud','style'],
    ASSET_LOAD_FAILURE:['asset','sprite','render','ui'],LICENSE_LEDGER_MISSING:['asset'],STYLE_DNA_MISMATCH:['visual','render','style','ui','vfx'],
    RIG_JOINT_MOTION_MISSING:['animation','animator','motion','rig','visual'],
    FOOT_CONTACT_SLIDING:['animation','animator','motion','visual'],
    ANIMATION_TRANSITION_POP:['animation','animator','motion','visual'],
    MOBILE_FRAME_BUDGET_EXCEEDED:['render','visual','effect','vfx','particle','camera'],
    LOD_TRANSITION_POP:['render','visual','camera','environment','motion'],
    RUNTIME_VISUAL_REGRESSION:['render','visual','camera','ui','hud'],
    MODEL_UV_MATERIAL_FAILURE:['material','texture','mesh','uv','model','render','visual'],
    PBR_SURFACE_MISMATCH:['material','shader','texture','surface','render','visual'],
    LIGHTING_EXPOSURE_FAILURE:['lighting','light','environment','camera','render','visual'],
    CAMERA_SUBJECT_OCCLUDED:['camera','render','visual','environment'],
    EVENT_VFX_AUDIO_DESYNC:['vfx','effect','audio','presentation','animation','visual'],
  });

  // 유틸: 렌더링 계측 실패(Infinity/NaN)를 최고 점수로 취급하지 않는다.
  const clamp = (value, min, max) => {
    const measured = Number(value);
    return Number.isFinite(measured) ? Math.max(min, Math.min(max, measured)) : min;
  };
  const own = (object, key) => Object.prototype.hasOwnProperty.call(object, key);
  const clean = value => String(value ?? '').replace(/\s+/g, ' ').trim();
  const posix = value => String(value ?? '').replaceAll('\\','/').replace(/^\.\//,'');

  function findProtectedKeys(value, found = new Set(), seen = new Set()) {
    if (!value || typeof value !== 'object' || seen.has(value)) return found;
    seen.add(value);
    for (const [key, child] of Object.entries(value)) {
      if (PROTECTED_KEYS.has(String(key).toLowerCase())) found.add(key);
      findProtectedKeys(child, found, seen);
    }
    return found;
  }

  function validateVisualCandidate(candidate = {}) {
    const touched = [...findProtectedKeys(candidate)].sort();
    const stableTarget = candidate.target === 'stable' || candidate.target === 'public' || candidate.target === 'main';
    const selfPromote = candidate.selfPromote === true || candidate.promote === true;
    const blockers = [];
    if (touched.length) blockers.push('GAMEPLAY_AUTHORITY_MUTATION');
    if (stableTarget) blockers.push('STABLE_OR_MAIN_DIRECT_MUTATION');
    if (selfPromote) blockers.push('UNVERIFIED_SELF_PROMOTE');
    return Object.freeze({ pass:blockers.length === 0, blockers:Object.freeze(blockers), protectedKeys:Object.freeze(touched), authority:'CANDIDATE_ONLY' });
  }

  function validateAssetLicense(entry = {}) {
    const license = String(entry.license ?? '').trim().toUpperCase();
    const source = String(entry.source ?? '').trim();
    const author = String(entry.author ?? entry.creator ?? '').trim();
    const checkedAt = String(entry.checkedAt ?? entry.verifiedAt ?? '').trim();
    const gameId = String(entry.gameId ?? entry.targetGame ?? '').trim();
    const use = String(entry.use ?? entry.purpose ?? '').trim();
    const blocked = BLOCKED_LICENSE.some((token) => license.includes(token));
    const commercial = entry.commercialUse !== false;
    const derivativeNeeded = entry.modified === true || Boolean(entry.derivativeFile);
    const modificationAllowed = entry.modificationUse !== false && !license.includes('ND');
    const pass = Boolean(source && author && license && checkedAt && gameId && use && !blocked && commercial && (!derivativeNeeded || modificationAllowed));
    return Object.freeze({ pass, blocked, license, commercial, modificationAllowed });
  }

  function classifyAsset({ currentQuality=1, readability=1, identityFit=1, licensePass=true, needsParts=false, externalReplacementReady=false } = {}) {
    if (!licensePass) return 'REPLACE';
    if (currentQuality >= 0.8 && readability >= 0.8 && identityFit >= 0.8 && !needsParts) return 'KEEP';
    if (needsParts && identityFit >= 0.55) return 'COMBINE';
    if (currentQuality >= 0.45 && readability >= 0.4 && identityFit >= 0.5) return 'ENHANCE';
    return externalReplacementReady ? 'REPLACE' : 'ENHANCE';
  }

  // [메인: 무모델 2D 그래픽] 실제 CC0 원본 픽셀만 게임별 잠긴 팔레트로 재가공한다.
  // 외부 추론, 임의 도형 생성, 원본 덮어쓰기, 게임플레이 변경은 수행하지 않는다.
  function harmonizeSourceRaster({width,height,pixels,source={},style={}}={}) {
    if(!Number.isInteger(width)||!Number.isInteger(height)||width<1||height<1
       ||width*height>2048*2048||!(pixels instanceof Uint8Array || pixels instanceof Uint8ClampedArray)
       ||pixels.length!==width*height*4)throw new Error('GRAPHICS_SOURCE_RGBA_INVALID');
    const sourceHash=String(source.sha256||source.sourceSha256||'').toLowerCase();
    const license=String(source.license||'').toUpperCase();
    if(!/^([a-f0-9]{64})$/.test(sourceHash)||!['CC0','CC0-1.0'].includes(license)
       ||source.quarantined===true||source.practiceOnly===true)
      throw new Error('GRAPHICS_VERIFIED_CC0_SOURCE_REQUIRED');
    const inputPalette=style.palette;
    if(!Array.isArray(inputPalette)||inputPalette.length<2||inputPalette.length>32
       ||inputPalette.some(rgb=>!Array.isArray(rgb)||rgb.length!==3
         ||rgb.some(value=>!Number.isInteger(value)||value<0||value>255)))
      throw new Error('GRAPHICS_STYLE_LOCK_PALETTE_REQUIRED');
    const grid=style.pixelGrid===undefined?1:style.pixelGrid;
    if(!Number.isInteger(grid)||grid<1||grid>8)
      throw new Error('GRAPHICS_PIXEL_GRID_INVALID');
    // [재질 디테일] 실제 원본의 명암·마모·입체감 보존 비율. 0은 기존 픽셀 팔레트 모드.
    const detailRetention=style.detailRetention===undefined?0.55:style.detailRetention;
    if(typeof detailRetention!=='number'||!Number.isFinite(detailRetention)||
       detailRetention<0||detailRetention>1)
      throw new Error('GRAPHICS_DETAIL_RETENTION_INVALID');
    const palette=inputPalette.map(rgb=>rgb.slice());
    const styleKey=JSON.stringify({palette,grid,detailRetention});
    const lum=rgb=>rgb[0]*.2126+rgb[1]*.7152+rgb[2]*.0722;
    const paletteLuma=palette.map(lum);
    const original=new Uint8ClampedArray(pixels);
    const result=new Uint8ClampedArray(original.length);
    let visible=0,changes=0;
    for(let y=0;y<height;y+=grid)for(let x=0;x<width;x+=grid){
      let red=0,green=0,blue=0,weight=0;
      const endY=Math.min(height,y+grid),endX=Math.min(width,x+grid);
      for(let yy=y;yy<endY;yy++)for(let xx=x;xx<endX;xx++){
        const i=(yy*width+xx)*4,a=original[i+3]/255;
        red+=original[i]*a;green+=original[i+1]*a;blue+=original[i+2]*a;weight+=a;
      }
      if(weight<=0)continue;
      const mean=[red/weight,green/weight,blue/weight],light=lum(mean);
      let best=0,distance=Infinity;
      for(let k=0;k<palette.length;k++){
        const p=palette[k],brightness=light-paletteLuma[k];
        const error=(mean[0]-p[0])**2*.27+(mean[1]-p[1])**2*.52
          +(mean[2]-p[2])**2*.21+brightness**2*.8;
        if(error<distance){distance=error;best=k;}
      }
      const color=palette[best];
      for(let yy=y;yy<endY;yy++)for(let xx=x;xx<endX;xx++){
        const i=(yy*width+xx)*4,a=original[i+3];
        result[i+3]=a;
        if(a===0)continue;
        visible++;
        // 기존 물체의 실제 텍스처 밝기를 활용한다. 새 도형/재질을 임의 생성하지 않는다.
        const originalLuma=original[i]*.2126+original[i+1]*.7152+original[i+2]*.0722;
        // 명암을 먼저 보존하고 색역을 넘는 채도만 줄인다. 채널별 클리핑은
        // 밝은 금속·어두운 나무 등의 원본 명암과 색상 균형을 손상시킨다.
        const baseLuma=paletteLuma[best];
        const targetLuma=baseLuma+(originalLuma-baseLuma)*detailRetention;
        const lower=baseLuma-Math.min(...color);
        const upper=Math.max(...color)-baseLuma;
        const chromaScale=Math.max(0,Math.min(1,
          lower>0?targetLuma/lower:1,
          upper>0?(255-targetLuma)/upper:1));
        for(let channel=0;channel<3;channel++){
          result[i+channel]=Math.max(0,Math.min(255,Math.round(
            targetLuma+(color[channel]-baseLuma)*chromaScale)));
          if(result[i+channel]!==original[i+channel])changes++;
        }
      }
    }
    if(visible===0)throw new Error('GRAPHICS_SOURCE_FULLY_TRANSPARENT');
    return Object.freeze({width,height,pixels:result,styleKey,sourceHash,
      detailRetention,materialDetailSource:'ORIGINAL_CC0_PIXEL_LUMINANCE',
      visiblePixels:visible,changedChannels:changes,modelFree:true,sourceImmutable:true,
      license,productionVerified:false,runtimeVerified:false,
      authority:'GRAPHICS_CC0_SOURCE_DERIVATIVE_CANDIDATE'});
  }

  // [메인: 아틀라스] 같은 Style Lock으로 변환한 실제 스프라이트만 시트에 정렬한다.
  function composeSourceSpriteAtlas({frames=[],columns=4,padding=2,edgeBleed=true}={}){
    if(!Array.isArray(frames)||!frames.length||frames.length>64
       ||!Number.isInteger(columns)||columns<1||columns>8
       ||!Number.isInteger(padding)||padding<0||padding>8
       ||typeof edgeBleed!=='boolean')
      throw new Error('GRAPHICS_ATLAS_LAYOUT_INVALID');
    const first=frames[0],w=first?.width,h=first?.height,key=first?.styleKey;
    if(!Number.isInteger(w)||!Number.isInteger(h)||!key
       ||frames.some(frame=>frame?.modelFree!==true||frame?.styleKey!==key
         ||frame?.width!==w||frame?.height!==h
         ||!(frame.pixels instanceof Uint8Array || frame.pixels instanceof Uint8ClampedArray)
         ||frame.pixels.length!==w*h*4
         ||!/^([a-f0-9]{64})$/.test(frame.sourceHash||'')))
      throw new Error('GRAPHICS_ATLAS_SOURCE_OR_STYLE_MISMATCH');
    const cols=Math.min(columns,frames.length),rows=Math.ceil(frames.length/cols);
    const strideX=w+padding*2,strideY=h+padding*2;
    const width=cols*strideX,height=rows*strideY;
    if(width>4096||height>4096||width*height>4096*4096)
      throw new Error('GRAPHICS_ATLAS_SIZE_LIMIT');
    const pixels=new Uint8ClampedArray(width*height*4),cells=[];
    frames.forEach((frame,index)=>{
      const x=(index%cols)*strideX+padding,y=Math.floor(index/cols)*strideY+padding;
      for(let yy=0;yy<h;yy++){
        const offset=4*((yy+y)*width+x);
        pixels.set(frame.pixels.subarray(yy*w*4,(yy+1)*w*4),offset);
      }
      // [경계 색 보존] 원본 내부의 투명 여백에는 손대지 않는다.
      // 아틀라스 패딩 RGB는 인접한 실제 불투명 픽셀에서 가져오고 alpha=0을 유지한다.
      if(edgeBleed&&padding){
        const pixelCount=w*h,distance=new Int32Array(pixelCount),nearest=new Int32Array(pixelCount);
        const unreachable=w+h+1;
        for(let i=0;i<pixelCount;i++){
          const visible=frame.pixels[i*4+3]>0;
          distance[i]=visible?0:unreachable;
          nearest[i]=visible?i:-1;
        }
        const propagate=(index,adjacent)=>{
          if(adjacent>=0&&adjacent<pixelCount&&nearest[adjacent]>=0
            &&distance[adjacent]+1<distance[index]){
            nearest[index]=nearest[adjacent];
            distance[index]=distance[adjacent]+1;
          }
        };
        for(let yy=0;yy<h;yy++)for(let xx=0;xx<w;xx++){
          const i=yy*w+xx;
          if(xx>0)propagate(i,i-1);
          if(yy>0)propagate(i,i-w);
        }
        for(let yy=h-1;yy>=0;yy--)for(let xx=w-1;xx>=0;xx--){
          const i=yy*w+xx;
          if(xx+1<w)propagate(i,i+1);
          if(yy+1<h)propagate(i,i+w);
        }
        for(let yy=-padding;yy<h+padding;yy++)for(let xx=-padding;xx<w+padding;xx++){
          if(xx>=0&&xx<w&&yy>=0&&yy<h)continue;
          const sourceX=Math.max(0,Math.min(w-1,xx));
          const sourceY=Math.max(0,Math.min(h-1,yy));
          const closest=nearest[sourceY*w+sourceX];
          if(closest<0)continue;
          const from=closest*4,to=((y+yy)*width+x+xx)*4;
          pixels[to]=frame.pixels[from];
          pixels[to+1]=frame.pixels[from+1];
          pixels[to+2]=frame.pixels[from+2];
        }
      }
      cells.push(Object.freeze({index,x,y,width:w,height:h,sourceHash:frame.sourceHash}));
    });
    return Object.freeze({width,height,pixels,frames:Object.freeze(cells),
      styleKey:key,transparentPaddingRgbBleed:edgeBleed,modelFree:true,
      productionVerified:false,runtimeVerified:false,
      authority:'GRAPHICS_SOURCE_ONLY_SPRITE_ATLAS_CANDIDATE'});
  }

  function createGraphicsProfile(options = {}) {
    const tier = String(options.deviceTier ?? 'MID').toUpperCase();
    if (!TIERS.includes(tier)) throw new Error(`unknown device tier: ${tier}`);
    return Object.freeze({
      engineVersion:VERSION,
      profileVersion:Number(options.profileVersion ?? 1),
      styleDnaVersion:Number(options.styleDnaVersion ?? 1),
      gameId:options.gameId ?? null,
      deviceTier:tier,
      strategy:STRATEGIES.includes(options.strategy) ? options.strategy : 'ENHANCE',
      dna:Object.freeze({
        asset:options.dna?.asset ?? null,
        character:options.dna?.character ?? null,
        archetype:options.dna?.archetype ?? null,
        environment:options.dna?.environment ?? null,
        game:options.dna?.game ?? null,
        company:options.dna?.company ?? null,
      }),
      target:'candidate',
      selfPromote:false,
    });
  }

  // [모바일 성능] 검증된 프레임 관찰이 있을 때만 장식 예산을 축소한다.
  // 실루엣·공격 전조·HUD·플레이어 피드백은 성능 문제로도 감축하지 않는다.
  // [모바일 프레임] 실제 프레임 지연 표본을 받으면 90백분위 꼬리 지연으로
  // 장식 예산을 보수적으로 계산한다. 미확인·손상된 표본은 자동 감축 근거가 아니다.
  // [모바일 실측 제어] 실제 프레임 꼬리 지연·메모리·드로콜이 확인된 경우에만 장식 비용을 줄인다.
  // 재질/모델의 원본, 조작계, 공격 전조와 판정은 절대 바꾸지 않는다.
  function deviceVisualBudget(tier='MID', telemetry={}) {
    const key=String(tier).toUpperCase();
    const profiles={
      LOW:{decorativeParticles:0.30,postFx:0.20,distantEffects:0.35,environmentMotion:0.45,coreSilhouette:1,attackReadability:1,uiHud:1,playerFeedback:1},
      MID:{decorativeParticles:0.65,postFx:0.55,distantEffects:0.70,environmentMotion:0.75,coreSilhouette:1,attackReadability:1,uiHud:1,playerFeedback:1},
      HIGH:{decorativeParticles:1,postFx:1,distantEffects:1,environmentMotion:1,coreSilhouette:1,attackReadability:1,uiHud:1,playerFeedback:1}
    };
    if(!profiles[key])throw new Error('unknown device tier: '+tier);
    const trace=telemetry?.frameTimesMs,hasTrace=trace!==undefined;
    const traceValid=Array.isArray(trace)&&trace.length>=30&&trace.length<=240
      &&trace.every(value=>typeof value==='number'&&Number.isFinite(value)&&value>=1&&value<=1000);
    const ordered=traceValid?[...trace].sort((a,b)=>a-b):[];
    const p90FrameMs=traceValid?ordered[Math.ceil(ordered.length*.90)-1]:null;
    const p99FrameMs=traceValid?ordered[Math.ceil(ordered.length*.99)-1]:null;
    const observed=Number(telemetry?.observedFps),target=Number(telemetry?.targetFps);
    const samples=Number(telemetry?.samples);
    const eligible=telemetry?.runtimeVerified===true&&Number.isFinite(target)&&target>=24&&target<=120
      &&(hasTrace?traceValid&&samples===trace.length
        :Number.isFinite(observed)&&observed>0&&Number.isInteger(samples)&&samples>=30);
    const measured=hasTrace?(traceValid?1000/p90FrameMs:null):observed;
    // 보조 측정값도 동일 런타임 관측을 명시한 경우에만 사용. 불완전한 값은 성능 PASS 근거가 아니다.
    const resources=telemetry?.resources||{};
    const resourceObserved=eligible&&resources.observed===true&&resources.source==='native-runtime-telemetry'
      &&typeof resources.deviceId==='string'&&resources.deviceId.length>0
      &&typeof resources.captureHash==='string'&&/^[a-f0-9]{64}$/i.test(resources.captureHash);
    const validNumber=name=>typeof resources[name]==='number'&&Number.isFinite(resources[name])&&resources[name]>=0;
    const memoryMb=resourceObserved&&validNumber('memoryPeakMb')?resources.memoryPeakMb:null;
    const drawCalls=resourceObserved&&validNumber('drawCalls')?resources.drawCalls:null;
    const visibleTriangles=resourceObserved&&validNumber('visibleTriangles')?resources.visibleTriangles:null;
    const limits={LOW:{memoryPeakMb:320,drawCalls:175,visibleTriangles:150000},
      MID:{memoryPeakMb:448,drawCalls:250,visibleTriangles:240000},
      HIGH:{memoryPeakMb:512,drawCalls:300,visibleTriangles:300000}}[key];
    const overload=Math.max(1,...[
      memoryMb===null?1:memoryMb/limits.memoryPeakMb,
      drawCalls===null?1:drawCalls/limits.drawCalls,
      visibleTriangles===null?1:visibleTriangles/limits.visibleTriangles
    ]);
    const ratio=eligible?clamp(measured/target,0.35,1):1;
    const resourceRatio=resourceObserved?clamp(1/overload,0.35,1):1;
    const pressure=Math.min(ratio,resourceRatio);
    const chosen={...profiles[key]};
    for(const name of ['decorativeParticles','postFx','distantEffects','environmentMotion'])
      chosen[name]=Math.round(chosen[name]*pressure*1000)/1000;
    return Object.freeze({tier:key,...chosen,adaptive:eligible&&pressure<1,
      performanceRatio:pressure,validatedRuntimeSample:eligible,
      telemetryMethod:eligible?(hasTrace?'P90_FRAME_TIME':'AGGREGATE_FPS'):'NONE',
      p90FrameMs:eligible&&hasTrace?p90FrameMs:null,
      p99FrameMs:eligible&&hasTrace?p99FrameMs:null,
      measuredFps:eligible?Math.round(measured*100)/100:null,
      resourceObserved,resourcePressure:resourceObserved?resourceRatio:null,
      resourceMetrics:Object.freeze({memoryPeakMb:memoryMb,drawCalls,visibleTriangles}),
      resourceLimits:Object.freeze(limits),
      presentationOnly:true,actualRendererMutationPerformed:false,
      telemetryEvidence:'CALLER_REPORTED_NOT_INDEPENDENTLY_VERIFIED',
      gameplayAndCriticalReadabilityPreserved:true});
  }

  function graphicsScore(evidence = {}) {
    const parts = {};
    let total = 0;
    for (const [key, weight] of Object.entries(SCORE_WEIGHTS)) {
      const normalized = clamp(evidence[key], 0, 1);
      const points = normalized * weight;
      parts[key] = points;
      total += points;
    }
    return Object.freeze({ total:Math.round(total * 100) / 100, parts:Object.freeze(parts), max:100 });
  }

  function detectVisualAnomalies(observation = {}) {
    const checks = {
      SPRITE_CLIPPED: observation.spriteClipped,
      ALPHA_BACKGROUND_ERROR: observation.alphaBackgroundError,
      ABNORMAL_SCALE: observation.abnormalScale,
      BLUR_OR_PIXEL_BREAK: observation.blurOrPixelBreak,
      UI_OUTSIDE_SAFE_AREA: observation.uiOutsideSafeArea,
      LOW_CONTRAST: observation.lowContrast,
      COLOR_ONLY_ENEMY_DUPLICATE: observation.colorOnlyEnemyDuplicate,
      VFX_HIDES_TELEGRAPH: observation.vfxHidesTelegraph,
      PARTICLE_EXPLOSION: observation.particleExplosion,
      SUBJECT_LOST_IN_BACKGROUND: observation.subjectLostInBackground,
      MOBILE_ENEMY_UNREADABLE: observation.mobileEnemyUnreadable,
      FONT_ICON_BLUR: observation.fontIconBlur,
      ASSET_LOAD_FAILURE: observation.assetLoadFailure,
      LICENSE_LEDGER_MISSING: observation.licenseLedgerMissing,
      STYLE_DNA_MISMATCH: observation.styleDnaMismatch,
      RIG_JOINT_MOTION_MISSING: observation.rigJointMotionMissing,
      FOOT_CONTACT_SLIDING: observation.footContactSliding,
      ANIMATION_TRANSITION_POP: observation.animationTransitionPop,
      MOBILE_FRAME_BUDGET_EXCEEDED: observation.mobileFrameBudgetExceeded,
      LOD_TRANSITION_POP: observation.lodTransitionPop,
      RUNTIME_VISUAL_REGRESSION: observation.runtimeVisualRegression,
      MODEL_UV_MATERIAL_FAILURE: observation.modelUvMaterialFailure,
      PBR_SURFACE_MISMATCH: observation.pbrSurfaceMismatch,
      LIGHTING_EXPOSURE_FAILURE: observation.lightingExposureFailure,
      CAMERA_SUBJECT_OCCLUDED: observation.cameraSubjectOccluded,
      EVENT_VFX_AUDIO_DESYNC: observation.eventVfxAudioDesync,
    };
    return Object.freeze(Object.entries(checks).filter(([, active]) => active === true).map(([name]) => name));
  }

  function inferVisualAnomalies(text='') {
    const source=clean(text);
    return Object.freeze(VISUAL_ANOMALY_PATTERNS.filter(([,pattern])=>pattern.test(source)).map(([name])=>name));
  }

  function visualFileAuthority(file='') {
    const rel=posix(file),lower=rel.toLowerCase();
    if(!rel)return Object.freeze({file:rel,safe:false,reason:'EMPTY_PATH'});
    // 메인: 시각 책임 후보여도 절대 경로·상위 폴더·URI로 저장소 범위를 벗어나면 거부한다.
    if(rel.startsWith('/')||rel.startsWith('~')||/^[a-z][a-z0-9+.-]*:/i.test(rel)||rel.split('/').includes('..')||rel.includes('\0'))return Object.freeze({file:rel,safe:false,reason:'UNSAFE_VISUAL_PATH'});
    if(lower.startsWith('.github/')||lower.startsWith('.autonomous/')||lower.startsWith('company-learning/')||/\.(?:md|txt)$/.test(lower))return Object.freeze({file:rel,safe:false,reason:'NON_VISUAL_META'});
    const strongVisual=/\.(?:css|svg|shader|mat|anim|controller|prefab|unity)$/.test(lower)
      ||/(?:^|[\/_-])(?:ui|hud|render|visual|sprite|animation|animator|effect|vfx|particle|shader|material|camera|environment)(?:[\/_\-.]|$)/.test(lower)
      ||/(?:animator|animation|motion|visual|renderer|render|vfx|hud|camera)(?:controller|view|manager)?\.cs$/.test(lower);
    const strongGameplay=/(?:gamecore|game-state|gamestate|playerstate|save|economy|balance|combat|quest|inventory|reward|damage|health|spawn)/.test(lower);
    if(!strongVisual)return Object.freeze({file:rel,safe:false,reason:'NO_VISUAL_IMPLEMENTATION_SIGNAL'});
    if(strongGameplay&&!/(?:ui|hud|render|visual|sprite|animation|animator|effect|vfx)/.test(lower))return Object.freeze({file:rel,safe:false,reason:'GAMEPLAY_AUTHORITY_RISK'});
    return Object.freeze({file:rel,safe:true,reason:'VISUAL_PRESENTATION_SCOPE'});
  }

  // [그래픽 직접 수정] 실제 스크린샷-소스 결함만 우선 배정한다. 알 수 없는 원본은 임의 모델로 대체하지 않는다.
  function planGraphicsImplementation({anomalies=[],files=[],goal='',deviceTier='MID',deviceTelemetry={},
    leasedFiles=[],maxFiles=2,observedFindings=[],candidateRevision=''}={}) {
    const visualBudget=deviceVisualBudget(deviceTier,deviceTelemetry);
    const revision=clean(candidateRevision);
    const validFindings=[],rejectedFindings=[],findingIds=new Set();
    for(const finding of Array.isArray(observedFindings)?observedFindings:[]){
      const id=clean(finding?.id),path=posix(finding?.sourcePath||'');
      const authority=visualFileAuthority(path),region=finding?.region||{};
      const rectValid=['x','y','width','height'].every(k=>typeof region[k]==='number'&&Number.isFinite(region[k]))
        &&region.x>=0&&region.y>=0&&region.width>0&&region.height>0
        &&region.x+region.width<=1.000001&&region.y+region.height<=1.000001;
      const hash=String(finding?.imageSha256||'').toLowerCase(),sourceHash=String(finding?.sourceHash||'').toLowerCase();
      const severity=String(finding?.severity||'').toUpperCase();
      const valid=Boolean(id&&!findingIds.has(id)&&authority.safe&&rectValid
        &&/^[a-f0-9]{64}$/.test(hash)&&/^[a-f0-9]{64}$/.test(sourceHash)
        &&revision&&clean(finding?.candidateRevision)===revision
        &&finding?.observed===true&&finding?.reviewed===true
        &&['BLOCKER','HIGH','MEDIUM','LOW'].includes(severity)
        &&clean(finding?.observation)&&clean(finding?.targetId)&&clean(finding?.property));
      if(id)findingIds.add(id);
      if(!valid){rejectedFindings.push(id||'UNKNOWN');continue;}
      validFindings.push(Object.freeze({id,sourcePath:path,region:Object.freeze({...region}),
        imageSha256:hash,sourceHash,severity,observation:clean(finding.observation),
        targetId:clean(finding.targetId),property:clean(finding.property),candidateRevision:revision}));
    }
    const explicit=[...new Set([...(Array.isArray(anomalies)?anomalies:[]),...inferVisualAnomalies(goal)])];
    const actionText=clean(goal);
    const actionable=validFindings.length>0||explicit.length>0
      ||(/(?:그래픽|화면|ui|hud|render|sprite|animation|effect|vfx|스타일|애니메이션|이펙트)/i.test(actionText)
        &&/(?:수정|구현|추가|개선|연결|고치|fix|implement|improve|update|adjust)/i.test(actionText));
    const base={anomalies:Object.freeze(explicit),deviceBudget:visualBudget,
      acceptedFindings:Object.freeze(validFindings),rejectedFindings:Object.freeze(rejectedFindings),
      visualRuntimePass:false,productionVerified:false,gameplayMutationAllowed:false};
    if(!actionable)return Object.freeze({run:false,scope:Object.freeze([]),tasks:Object.freeze([]),
      reason:'NO_ACTIONABLE_VISUAL_EVIDENCE',...base});
    const leased=new Set((leasedFiles||[]).map(posix));
    const rankedFindings=[...validFindings].sort((a,b)=>['BLOCKER','HIGH','MEDIUM','LOW'].indexOf(a.severity)
      -['BLOCKER','HIGH','MEDIUM','LOW'].indexOf(b.severity)||a.id.localeCompare(b.id));
    const candidates=(files||[]).map(item=>typeof item==='string'?{path:item}:{...item,path:item.path}).map((item,index)=>{
      const authority=visualFileAuthority(item.path);if(!authority.safe||leased.has(posix(item.path)))return null;
      const lower=posix(item.path).toLowerCase(),direct=rankedFindings.find(row=>row.sourcePath===posix(item.path));
      let score=(Number.isFinite(Number(item.score))?Number(item.score):0)+4;
      if(direct)score+=100-['BLOCKER','HIGH','MEDIUM','LOW'].indexOf(direct.severity)*10;
      for(const anomaly of explicit)for(const hint of ANOMALY_FILE_HINTS[anomaly]||[])if(lower.includes(hint))score+=6;
      if(/\.(?:css|svg)$/.test(lower))score+=3;
      return {...item,path:posix(item.path),authority,score,index};
    }).filter(Boolean).sort((a,b)=>b.score-a.score||a.index-b.index||a.path.localeCompare(b.path));
    const limit=Math.max(1,Math.min(2,Number(maxFiles)||2)),scope=candidates.slice(0,limit).map(row=>row.path);
    if(!scope.length)return Object.freeze({run:false,scope:Object.freeze([]),tasks:Object.freeze([]),
      reason:'NO_SAFE_VISUAL_SCOPE',...base});
    const primary=explicit[0]||'VISUAL_QUALITY';
    const tasks=scope.map(file=>{
      const matched=rankedFindings.filter(row=>row.sourcePath===file);
      return Object.freeze({path:file,
        action:matched.length?'수정 대상 영역의 기존 렌더링 책임 함수 직접 수정 후 동일 카메라 재촬영'
          :`${primary} 시각 문제를 이 표현 계층에서 최소 수정`,
        findings:Object.freeze(matched),recaptureRequired:matched.length>0,
        evidenceRequired:'SAME_REVISION_SOURCE_AND_SCREENSHOT_BOUND_BEFORE_AFTER',
        authority:'GAMEPLAY_STATE_READ_ONLY'});
    });
    return Object.freeze({run:true,scope:Object.freeze(scope),tasks:Object.freeze(tasks),
      reason:'ACTIONABLE_VISUAL_SCOPE',maxChangedFiles:2,...base});
  }

  function graphicsImplementationImpact({changedFiles=[]}={}) {
    const rows=(changedFiles||[]).map(visualFileAuthority),safe=rows.filter(row=>row.safe).map(row=>row.file),blocked=rows.filter(row=>!row.safe);
    return Object.freeze({pass:safe.length>0&&blocked.length===0,implementationCredit:safe.length>0,visualFiles:Object.freeze(safe),blocked:Object.freeze(blocked),authority:'PRESENTATION_ONLY'});
  }

  function sameConditions(conditions = {}) {
    return ['sameDevice','sameScene','sameCharacter','sameInput','samePerformanceLimit'].every((key) => conditions[key] === true);
  }

  // [실제 화면 비교] 기본 후보 평가는 유지하고, 네이티브 품질 승격을 요구하는
  // 호출에는 동일 기기/장면의 서로 다른 캡처와 독립 QA를 필수로 요구한다.
  function evaluateGraphicsExperiment({ baseline, candidates=[], conditions={} } = {}) {
    if (!sameConditions(conditions)) return Object.freeze({ pass:false, reason:'CONDITIONS_MISMATCH', winner:null, comparisons:[] });
    const baseScore = graphicsScore(baseline?.evidence ?? {}).total;
    const requiredRuntime=conditions.requireRuntimeEvidence===true;
    const requiredStyleLock=conditions.requireStyleLock===true;
    const comparisons = candidates.map((candidate) => {
      const validation = validateVisualCandidate(candidate);
      const anomalies = detectVisualAnomalies(candidate.observation ?? {});
      const score = graphicsScore(candidate.evidence ?? {}).total;
      const performancePass = candidate.performancePass !== false;
      const inputPass = candidate.inputPass !== false;
      const licenses = (candidate.externalAssets ?? []).map(validateAssetLicense);
      const licensePass = licenses.every((item) => item.pass);
      const before=baseline?.runtimeCapture??{},after=candidate.runtimeCapture??{};
      const runtimeEvidencePass=!requiredRuntime || (
        candidate.runtimeVerified===true && candidate.independentQaPassed===true
        &&candidate.beforeAfterVisualRegressionPass===true
        &&/^[a-f0-9]{64}$/i.test(before.sha256??'')&&/^[a-f0-9]{64}$/i.test(after.sha256??'')
        &&before.sha256.toLowerCase()!==after.sha256.toLowerCase()
        &&typeof before.id==='string'&&before.id.length>0&&typeof after.id==='string'&&after.id.length>0&&before.id!==after.id
        &&typeof before.sourceRevision==='string'&&before.sourceRevision.length>0
        &&typeof after.sourceRevision==='string'&&after.sourceRevision.length>0
        &&before.sourceRevision!==after.sourceRevision
        &&typeof before.sceneId==='string'&&before.sceneId.length>0&&before.sceneId===after.sceneId
        &&typeof before.deviceId==='string'&&before.deviceId.length>0&&before.deviceId===after.deviceId
        // [화면 비교 정확도] 장면·기기가 같아도 시점/해상도가 다르면 시각 개선 근거가 아니다.
        &&typeof before.cameraId==='string'&&before.cameraId.length>0&&before.cameraId===after.cameraId
        &&Number.isInteger(before.viewportWidth)&&before.viewportWidth>=64&&before.viewportWidth<=16384
        &&Number.isInteger(before.viewportHeight)&&before.viewportHeight>=64&&before.viewportHeight<=16384
        &&before.viewportWidth===after.viewportWidth&&before.viewportHeight===after.viewportHeight
      );
      const styleLockPass=!requiredStyleLock||(typeof baseline?.styleDnaHash==='string'
        &&baseline.styleDnaHash.length>0&&candidate.styleDnaHash===baseline.styleDnaHash);
      const pass = validation.pass && anomalies.length === 0 && performancePass
        && inputPass && licensePass && score > baseScore && runtimeEvidencePass && styleLockPass;
      return Object.freeze({ id:candidate.id ?? null, variant:candidate.variant ?? null, score,
        delta:Math.round((score-baseScore)*100)/100, pass, validation, anomalies,
        performancePass, inputPass, licensePass, runtimeEvidencePass,styleLockPass,
        runtimeVerified:requiredRuntime&&runtimeEvidencePass,
        evidenceScope:requiredRuntime?'EXACT_NATIVE_CAPTURE_COMPARISON':'CANDIDATE_SCORE_ONLY' });
    }).sort((a,b) => Number(b.pass)-Number(a.pass) || b.score-a.score);
    const winner = comparisons.find(({ pass }) => pass) ?? null;
    return Object.freeze({ pass:Boolean(winner), reason:winner ? 'CANDIDATE_IMPROVED' : 'NO_VERIFIED_IMPROVEMENT',
      baselineScore:baseScore, winner, comparisons:Object.freeze(comparisons),
      nativeRuntimeEvidenceRequired:requiredRuntime,styleLockRequired:requiredStyleLock });
  }

  function graphicsDnaPromotion(records = []) {
    const successful = records.filter((record) => record?.verified === true && record?.regressionPass === true && record?.performancePass === true);
    const games = new Set(successful.map(({ gameId }) => gameId).filter(Boolean));
    const contexts = new Set(successful.map((record) => record.context ?? record.genre ?? record.archetype ?? null).filter(Boolean));
    const eligible = games.size >= 3 && contexts.size >= 2;
    return Object.freeze({
      stage:eligible ? 'MULTI_GAME_VERIFIED' : games.size > 0 ? 'GAME_VERIFIED' : 'PROPOSED',
      companyStandardEligible:eligible,
      uniqueGames:games.size,
      uniqueContexts:contexts.size,
      selfPromoteAllowed:false,
      requiresJayVerdict:true,
    });
  }

  function createStyleDna({ graphics=null, motion=null, palette=null, silhouette=null, vfx=null, ui=null, camera=null, soundTiming=null, signatureScene=null } = {}) {
    return Object.freeze({ graphics, motion, palette, silhouette, vfx, ui, camera, soundTiming, signatureScene });
  }


  // Web overlay for confirmed presentation events; the game retains its renderer.
  function createWebPresentationController({
    host,documentRef=(typeof document!=='undefined'?document:null),
    reducedMotion=false,maxDamagePopups=36,maxToasts=3,maxVfxSprites=36,
    onCameraShake=null,safeInsets={},skin={}
  }={}){
    if(!host||!documentRef||typeof documentRef.createElement!=='function'
      ||typeof host.appendChild!=='function')return Object.freeze({ready:false,reason:'EXISTING_DOM_HOST_REQUIRED'});
    const doc=documentRef,changedHostPosition=!host.style.position;
    const ink=typeof skin.ink==='string'?skin.ink:'#f4f6fa';
    const panel=typeof skin.panel==='string'?skin.panel:'rgba(19,23,34,.95)';
    const edge=typeof skin.edge==='string'?skin.edge:'rgba(188,199,220,.68)';
    const corner=Number.isFinite(Number(skin.corner))?Math.max(0,Math.min(24,Number(skin.corner))):9;
    if(changedHostPosition)host.style.position='relative';
    const stage=doc.createElement('div');
    Object.assign(stage.style,{position:'absolute',inset:'0',zIndex:'120',pointerEvents:'none',
      overflow:'hidden',fontFamily:'inherit',contain:'layout style'});
    stage.setAttribute('data-vibe-presentation-overlay','true');
    host.appendChild(stage);
    const damage=new Map(),toasts=[],timers=new Set(),icons=new Map(),seen=new Map();
    const impactSprites=new Map(),impactSeen=new Map(),shakeSeen=new Map();
    let activeImpactSprites=0;
    let tooltip=null,destroyed=false;
    const timer=(fn,ms)=>{const id=setTimeout(()=>{timers.delete(id);if(!destroyed)fn();},ms);timers.add(id);return id;};
    const dimensions=()=>({width:host.clientWidth||host.offsetWidth||1,height:host.clientHeight||host.offsetHeight||1});
    const clampTo=(v,lo,hi)=>Math.max(lo,Math.min(hi,Number(v)||0));
    const make=(name,css,textValue='')=>{
      const node=doc.createElement(name);Object.assign(node.style,css);
      node.textContent=String(textValue);stage.appendChild(node);return node;
    };
    const remove=node=>{if(node&&node.parentNode)node.parentNode.removeChild(node);};
    const colorFor=kind=>({
      CRITICAL:'#ffe79e',HEAL:'#81f4bc',SHIELD:'#8bddff',DOT:'#dac7ff',
      MISS:'#f5f4ee',BLOCK:'#c3d5ff',DAMAGE:'#fff6ee'
    })[String(kind||'DAMAGE').toUpperCase()]||'#fff6ee';
    const animate=(node,keyframes,duration,onDone)=>{
      if(!reducedMotion&&typeof node.animate==='function'){
        const a=node.animate(keyframes,{duration,fill:'forwards',easing:'cubic-bezier(.16,.78,.26,1)'});
        a.onfinish=onDone;return a;
      }
      timer(onDone,reducedMotion?200:duration);return null;
    };
    function showDamage({eventId,amount,x,y,kind='DAMAGE',confirmed=false}={}){
      if(destroyed||confirmed!==true||!eventId||!Number.isFinite(Number(amount)))return false;
      const now=Date.now();
      for(const [id,expiry] of seen)if(expiry<=now)seen.delete(id);
      if(seen.has(eventId))return false;
      const view=dimensions(),px=Number(x),py=Number(y);
      if(!Number.isFinite(px)||!Number.isFinite(py)||px<0||py<0||px>view.width||py>view.height)return false;
      if(damage.size>=Math.max(1,Math.floor(maxDamagePopups)))return false;
      seen.set(eventId,now+4500);
      if(seen.size>300)seen.delete(seen.keys().next().value);
      const type=String(kind).toUpperCase(),isCrit=type==='CRITICAL',dx=((damage.size%5)-2)*17;
      const safeX=clampTo(px+dx,Math.min(65,view.width/2),Math.max(view.width/2,view.width-65));
      const safeY=clampTo(py,Math.min(26,view.height/2),Math.max(view.height/2,view.height-26));
      const pos='translate('+String(safeX)+'px,'+String(safeY)+'px) translate(-50%,-50%)';
      const node=make('span',{
        position:'absolute',left:'0',top:'0',transform:pos,
        fontSize:isCrit?'27px':'19px',fontWeight:'900',lineHeight:'1',
        color:colorFor(type),letterSpacing:'.02em',textShadow:'0 2px 2px #10121e, 0 0 5px #14151c',
        whiteSpace:'nowrap',userSelect:'none',willChange:'transform, opacity',pointerEvents:'none'
      },type==='MISS'?'MISS':(type==='HEAL'?'+':'')+Math.round(Number(amount)).toLocaleString('en-US'));
      damage.set(eventId,node);
      const end=()=>{if(damage.get(eventId)===node)damage.delete(eventId);remove(node);};
      if(reducedMotion){timer(end,280);return true;}
      const move=(x,y,scale)=>'translate('+x+'px,'+y+'px) translate(-50%,-50%) scale('+scale+')';
      animate(node,[
        {opacity:0,transform:move(safeX,safeY+9,.75)},
        {opacity:1,offset:.18,transform:move(safeX,safeY-16,isCrit?1.38:1.06)},
        {opacity:0,transform:move(safeX+Math.min(12,Math.max(0,view.width-safeX-65)),Math.max(18,safeY-65),1)}
      ],isCrit?940:740,end);
      timer(end,1300);return true;
    }
    // [VFX: 공통 이미지 근거] 프로젝트 내부의 승인된 실제 이미지만 허용한다.
    const localImagePath=value=>{
      const name=String(value||'');
      return /^(?:\.\/|\/assets\/|\/web-games\/|assets\/|web-games\/)[a-zA-Z0-9_./-]+\.(?:png|webp|svg|avif)(?:\?[a-zA-Z0-9_=&-]+)?$/.test(name)
        &&!name.split(/[?#]/)[0].split('/').includes('..');
    };
    // [VFX: 이미지] 확정된 타격 이벤트에만 원본 이미지 파편을 짧게 렌더링한다.
    // 임의 도형/원형 모델은 생성하지 않으며 최대 수량과 화면 범위를 제한한다.
    function showImpactVfx({eventId,x,y,spriteUrl='',spriteApproved=false,
      confirmed=false,count=6}={}){
      if(destroyed||confirmed!==true||!String(eventId||'').trim()||
        spriteApproved!==true||!localImagePath(spriteUrl))return false;
      const px=Number(x),py=Number(y),view=dimensions(),now=Date.now();
      if(!Number.isFinite(px)||!Number.isFinite(py)||px<0||py<0||
        px>view.width||py>view.height)return false;
      for(const [id,expiry] of impactSeen)if(expiry<=now)impactSeen.delete(id);
      if(impactSeen.has(eventId))return false;
      const cap=Math.max(0,Math.min(72,Math.floor(Number(maxVfxSprites)||0)));
      const requested=Math.max(1,Math.min(8,Math.floor(Number(count)||1)));
      const quantity=reducedMotion?1:requested;
      if(activeImpactSprites+quantity>cap)return false;
      const nodes=[],duration=reducedMotion?140:550,spread=Math.min(42,Math.max(16,view.width*.08));
      for(let i=0;i<quantity;i++){
        const angle=Math.PI*2*i/quantity,dx=Math.cos(angle)*spread,dy=Math.sin(angle)*spread;
        const node=make('img',{position:'absolute',left:px+'px',top:py+'px',
          width:'18px',height:'18px',objectFit:'contain',pointerEvents:'none',
          transform:'translate(-50%,-50%)',filter:'drop-shadow(0 0 5px rgba(255,205,132,.65))',
          willChange:'transform, opacity',opacity:'1'});
        node.setAttribute('src',spriteUrl);node.setAttribute('alt','');
        node.setAttribute('aria-hidden','true');nodes.push(node);
        if(!reducedMotion)animate(node,[
          {opacity:1,transform:'translate(-50%,-50%) scale(.85)'},
          {opacity:0,transform:'translate(calc(-50% + '+dx.toFixed(1)+'px), calc(-50% + '+dy.toFixed(1)+'px)) scale(.35)'}
        ],duration,()=>{});
      }
      impactSeen.set(eventId,now+4000);
      if(impactSeen.size>250)impactSeen.delete(impactSeen.keys().next().value);
      impactSprites.set(eventId,nodes);activeImpactSprites+=nodes.length;
      timer(()=>{
        if(impactSprites.get(eventId)!==nodes)return;
        for(const node of nodes)remove(node);
        activeImpactSprites-=nodes.length;impactSprites.delete(eventId);
      },duration+40);
      return true;
    }
    // [카메라] 렌더러가 제공한 화면 전용 함수에만 진동 신호를 넘긴다.
    // 실제 카메라 좌표/충돌/터치 좌표는 기존 게임 렌더러가 소유한다.
    function requestCameraShake({eventId,confirmed=false,intensity=1,durationMs=140}={}){
      if(destroyed||confirmed!==true||reducedMotion||
        !String(eventId||'').trim()||typeof onCameraShake!=='function')return false;
      const now=Date.now();
      for(const [id,expiry] of shakeSeen)if(expiry<=now)shakeSeen.delete(id);
      if(shakeSeen.has(eventId))return false;
      const n=Number(intensity),d=Number(durationMs);
      if(!Number.isFinite(n)||!Number.isFinite(d)||n<=0||d<=0)return false;
      const args=Object.freeze({eventId:String(eventId).slice(0,96),
        pixels:Math.max(.5,Math.min(5,n)),durationMs:Math.max(60,Math.min(220,d)),
        presentationOnly:true});
      if(onCameraShake(args)===false)return false;
      shakeSeen.set(eventId,now+3000);
      if(shakeSeen.size>250)shakeSeen.delete(shakeSeen.keys().next().value);
      return true;
    }
    function hideTooltip(){if(tooltip){remove(tooltip);tooltip=null;}}
    function showTooltip({text='',anchorRect,width=270,kind='INFO'}={}){
      if(destroyed||!anchorRect)return false;
      const x=Number(anchorRect.x),y=Number(anchorRect.y),
        aw=Number(anchorRect.width),ah=Number(anchorRect.height);
      if(![x,y,aw,ah].every(Number.isFinite))return false;
      hideTooltip();
      const v=dimensions(),w=clampTo(width,120,Math.max(120,v.width-16)),
        left=clampTo(x+aw/2-w/2,Number(safeInsets.left)||8,
          Math.max(0,v.width-w-(Number(safeInsets.right)||8)));
      const hasBelow=y+ah+130<v.height-(Number(safeInsets.bottom)||8);
      const top=hasBelow?y+ah+8:Math.max(Number(safeInsets.top)||8,y-134);
      const node=make('div',{
        position:'absolute',left:left+'px',top:top+'px',width:w+'px',
        maxHeight:Math.max(60,v.height-top-8)+'px',overflowY:'auto',boxSizing:'border-box',
        padding:'12px 14px',background:panel,
        border:'1px solid '+edge,borderRadius:corner+'px',
        color:ink,fontSize:'14px',lineHeight:'1.45',textShadow:'0 1px 1px #151515',
        boxShadow:'0 10px 30px rgba(0,0,0,.32)',whiteSpace:'pre-wrap',
        overflowWrap:'anywhere',pointerEvents:'none'
      },String(text).slice(0,2200));
      node.setAttribute('role','tooltip');node.setAttribute('data-kind',String(kind).slice(0,24));
      tooltip=node;
      if(!reducedMotion)animate(node,[{opacity:0},{opacity:1}],160,()=>{});
      return true;
    }
    function notify({id,text='',kind='INFO',durationMs=2400}={}){
      if(destroyed||!id||toasts.some(row=>row.id===id))return false;
      const v=dimensions(),node=make('div',{
        position:'absolute',right:(Number(safeInsets.right)||8)+'px',
        top:'0',width:Math.min(310,v.width-16)+'px',
        maxWidth:'calc(100% - 16px)',boxSizing:'border-box',padding:'10px 12px',
        borderLeft:'3px solid '+colorFor(kind),background:panel,
        color:ink,fontSize:'14px',fontWeight:'600',borderRadius:corner+'px',
        boxShadow:'0 4px 18px rgba(0,0,0,.25)',whiteSpace:'pre-wrap',overflowWrap:'anywhere'
      },String(text).slice(0,500));
      toasts.push({id,node});
      if(!reducedMotion)animate(node,[
        {opacity:0,transform:'translateX(16px)'},
        {opacity:1,transform:'translateX(0)'}
      ],230,()=>{});
      const maximum=Math.max(1,Math.floor(maxToasts));
      while(toasts.length>maximum){const old=toasts.shift();remove(old.node);}
      reflowRichHud();
      timer(()=>{const index=toasts.findIndex(row=>row.id===id);if(index>=0){
        remove(toasts[index].node);toasts.splice(index,1);
        reflowRichHud();
      }},clampTo(durationMs,300,8000));
      return true;
    }
    function animateIcon(element,state='READY'){
      if(destroyed||!element||typeof element.animate!=='function')return false;
      const previous=icons.get(element);if(previous&&previous.cancel)previous.cancel();
      const type=String(state).toUpperCase();
      const frames=type==='ACTIVATE'?[{transform:'scale(.88) rotate(-6deg)'},{transform:'scale(1.18) rotate(5deg)'},{transform:'scale(1) rotate(0)'}]:
        type==='COOLDOWN'?[{opacity:1,filter:'grayscale(0)'},{opacity:.55,filter:'grayscale(.7)'}]:
        type==='READY'?[{transform:'scale(.92)',opacity:.8},{transform:'scale(1)',opacity:1}]:
        type==='ALERT'?[{transform:'translateX(-3px)'},{transform:'translateX(3px)'},{transform:'translateX(0)'}]:null;
      if(!frames)return false;
      const a=element.animate(reducedMotion?[{opacity:1},{opacity:1}]:frames,{
        duration:reducedMotion?1:260,fill:'forwards',easing:'ease-out'});
      icons.set(element,a);return true;
    }
    function updateStatusIcon(element,{remaining=0,total=0,stacks=0}={}){
      if(destroyed||!element||!element.style)return false;
      const ratio=total>0?clampTo(remaining/total,0,1):0,stackCount=Math.max(0,Math.floor(Number(stacks)||0));
      element.style.setProperty('--vibe-status-ratio',String(ratio));
      element.setAttribute('data-vibe-stacks',String(stackCount));
      element.setAttribute('aria-label','Effect '+Math.round(ratio*100)+'% remaining, stacks '+stackCount);
      return true;
    }

    // Read-only commercial HUD: every state comes from confirmed game events.
    // These elements never own hit, quest, skill, save, or network decisions.
    const rich={player:null,actions:null,uiSurface:null,boss:null,objective:null,status:null,warnings:new Map(),warningSeen:new Map()};
    const topInset=()=>Math.max(0,Number(safeInsets.top)||0)+8;
    const outerInset=side=>Math.max(0,Number(safeInsets[side])||0)+8;
    function reflowRichHud(){
      const v=dimensions(),narrow=v.width<600,top=topInset();
      if(rich.boss)rich.boss.node.style.top=top+'px';
      const playerTop=top+(rich.boss?82:0);
      if(rich.player){
        rich.player.node.style.top=playerTop+'px';
        rich.player.node.style.left=outerInset('left')+'px';
      }
      const objectiveTop=playerTop+(rich.player?72:0);
      if(rich.objective){
        rich.objective.node.style.top=objectiveTop+'px';
        rich.objective.node.style.left=outerInset('left')+'px';
      }
      const statusTop=objectiveTop+(rich.objective?72:0);
      if(rich.status){
        rich.status.style.top=statusTop+'px';
        rich.status.style.left=outerInset('left')+'px';
      }
      let toastTop=narrow?statusTop+(rich.status?Math.max(54,Number(rich.status.offsetHeight)||54):0)+(rich.objective||rich.boss?8:0)
        :top+(rich.boss?82:0);
      for(const row of toasts){
        row.node.style.top=toastTop+'px';
        toastTop+=Math.max(62,Number(row.node.offsetHeight)||68)+6;
      }
    }
    // [HUD] 기존 게임이 확인한 체력 수치만 표시한다. 체력·피해 계산과 저장은 게임 소유다.
    function updatePlayerHud({current,max,label='HP',confirmed=false,visible=true}={}){
      if(destroyed||confirmed!==true)return false;
      if(visible===false){
        if(!rich.player)return false;
        remove(rich.player.node);rich.player=null;reflowRichHud();return true;
      }
      const hp=Number(current),limit=Number(max);
      if(!Number.isFinite(hp)||!Number.isFinite(limit)||hp<0||limit<=0)return false;
      if(!rich.player){
        const node=make('div',{position:'absolute',top:topInset()+'px',left:outerInset('left')+'px',
          width:'min(220px, calc(100% - 24px))',boxSizing:'border-box',padding:'9px 11px',
          background:panel,border:'1px solid '+edge,borderRadius:corner+'px',color:ink,
          boxShadow:'0 5px 18px rgba(0,0,0,.3)',pointerEvents:'none'});
        node.setAttribute('data-vibe-player-hud','true');node.setAttribute('role','status');
        const info=doc.createElement('div'),track=doc.createElement('div'),fill=doc.createElement('div');
        Object.assign(info.style,{fontWeight:'800',fontSize:'13px',lineHeight:'18px',whiteSpace:'nowrap',
          overflow:'hidden',textOverflow:'ellipsis'});
        Object.assign(track.style,{height:'10px',marginTop:'6px',overflow:'hidden',borderRadius:'5px',
          background:'rgba(0,0,0,.5)',border:'1px solid '+edge});
        Object.assign(fill.style,{height:'100%',width:'0%',background:'linear-gradient(90deg,#b42a50,#f77b82)',
          transition:reducedMotion?'none':'width 180ms ease-out'});
        track.appendChild(fill);node.appendChild(info);node.appendChild(track);
        rich.player={node,info,fill};reflowRichHud();
      }
      const ratio=Math.min(1,hp/limit);
      rich.player.info.textContent=String(label).slice(0,48)+'  '+Math.round(hp)+' / '+Math.round(limit);
      rich.player.fill.style.width=(ratio*100).toFixed(2)+'%';
      rich.player.node.setAttribute('aria-label',String(label).slice(0,48)+' '+Math.round(ratio*100)+'%');
      return true;
    }
    // [HUD 입력] 실제 게임이 바인딩한 액션만 배치한다. 키 입력·쿨타임·게임 판정은 원본에 남긴다.
    function updateActionHud({actions=[],onAction,visible=true}={}){
      if(destroyed)return false;
      if(visible===false){
        if(!rich.actions)return false;
        remove(rich.actions.node);rich.actions=null;return true;
      }
      if(!Array.isArray(actions)||!actions.length||actions.length>8||typeof onAction!=='function')
        return false;
      const ids=actions.map(row=>String(row?.id||'').trim());
      if(ids.some(id=>!id||id.length>64)||new Set(ids).size!==ids.length)return false;
      if(rich.actions)remove(rich.actions.node);
      const node=make('div',{position:'absolute',left:'50%',bottom:outerInset('bottom')+'px',
        transform:'translateX(-50%)',width:'max-content',maxWidth:'calc(100% - 20px)',
        display:'flex',justifyContent:'center',flexWrap:'wrap',gap:'6px',pointerEvents:'none'});
      node.setAttribute('data-vibe-action-hud','true');
      node.setAttribute('role','toolbar');node.setAttribute('aria-label','Game actions');
      for(let i=0;i<actions.length;i++){
        const action=actions[i],id=ids[i],name=String(action.label||id).slice(0,54);
        const button=doc.createElement('button');
        button.setAttribute('type','button');button.setAttribute('data-vibe-action-id',id);
        button.setAttribute('aria-label',name);
        button.title=name+(action.shortcut?' ('+String(action.shortcut).slice(0,12)+')':'');
        Object.assign(button.style,{position:'relative',width:'48px',height:'52px',minWidth:'44px',
          minHeight:'44px',padding:'5px',boxSizing:'border-box',display:'flex',
          alignItems:'center',justifyContent:'center',flexDirection:'column',
          gap:'2px',border:'1px solid '+edge,borderRadius:corner+'px',
          background:panel,color:ink,fontSize:'11px',fontWeight:'700',lineHeight:'1.15',
          boxShadow:'0 4px 14px rgba(0,0,0,.3)',cursor:'pointer',
          touchAction:'manipulation',pointerEvents:'auto',userSelect:'none'});
        const path=String(action.iconUrl||'');
        // 호출자가 명시적으로 승인한 프로젝트 내부 원본 아이콘만 사용한다. 도형 대체 없음.
        const localPath=localImagePath(path);
        if(action.iconApproved===true&&localPath){
          const icon=doc.createElement('img');
          icon.setAttribute('src',path);icon.setAttribute('alt','');
          Object.assign(icon.style,{width:'25px',height:'25px',objectFit:'contain',
            pointerEvents:'none'});
          button.appendChild(icon);
        }else button.textContent=name.slice(0,12);
        if(action.shortcut){
          const caption=doc.createElement('span');
          caption.textContent=String(action.shortcut).slice(0,8);
          Object.assign(caption.style,{fontSize:'9px',opacity:'.86',pointerEvents:'none'});
          button.appendChild(caption);
        }
        if(action.enabled===false){
          button.disabled=true;button.style.opacity='.45';
          button.setAttribute('aria-disabled','true');
        }
        button.onclick=()=>{if(!destroyed&&rich.actions?.node===node&&action.enabled!==false)onAction(id);};
        node.appendChild(button);
      }
      rich.actions={node,count:actions.length};
      return true;
    }
    // [실제 UI] 배치·폰트·버튼은 공통 설계안을 사용하고, 게임 소유 onAction 외에는 동작하지 않는다.
    function updateUiSurface({craft,components=[],onAction,visible=true}={}){
      if(destroyed)return false;
      if(visible===false){if(!rich.uiSurface)return false;
        remove(rich.uiSurface.node);rich.uiSurface=null;return true;}
      const view=dimensions(),slots=craft?.layout?.placements;
      if(!craft?.layout?.pass||!Number.isFinite(craft?.score?.score)||
        craft.score.score<92||craft.score.authority!=='SYNTHETIC_UI_DESIGN_AND_BINDING_CONTRACT'||
        !Array.isArray(craft.score.issues)||craft.score.issues.length||
        craft.viewport?.width!==view.width||craft.viewport?.height!==view.height||
        !Array.isArray(slots)||!Array.isArray(components)||!Array.isArray(craft.controls)||
        slots.length!==components.length||craft.controls.length!==components.length)return false;
      const positions=new Map(slots.map(p=>[p.id,p]));
      const declared=new Map(craft.controls.map(c=>[c.id,c]));
      const actions=new Set();
      if(positions.size!==components.length||declared.size!==components.length)return false;
      for(const c of components){
        const p=positions.get(c?.id),b=declared.get(c?.id),actionId=String(c?.actionId||'');
        if(!p||!b||p.unresolved||b.label!==String(c.label||c.id)||b.actionId!==actionId||
          (actionId&&(actions.has(actionId)||p.width<44||p.height<44)))return false;
        if(actionId)actions.add(actionId);
      }
      if(actions.size&&typeof onAction!=='function')return false;
      const tokens=craft.design?.tokens||{},validColor=x=>/^#[0-9a-fA-F]{6}$/.test(String(x||''));
      const bg=validColor(tokens.background)?tokens.background:panel,
        fg=validColor(tokens.foreground)?tokens.foreground:ink,
        accent=validColor(tokens.accent)?tokens.accent:edge;
      const family=tokens.fontFamily==='system-ui, sans-serif'?tokens.fontFamily:'inherit';
      const root=make('div',{position:'absolute',inset:'0',pointerEvents:'none',fontFamily:family});
      root.setAttribute('data-vibe-ui-surface',String(craft.surface).slice(0,32));
      root.setAttribute('role','group');
      for(const c of components){
        const p=positions.get(c.id),interactive=Boolean(c.actionId);
        const node=doc.createElement(interactive?'button':'div');
        node.textContent=String(c.label||c.id).slice(0,140);
        node.setAttribute('data-vibe-ui-id',String(c.id).slice(0,64));
        if(interactive){node.setAttribute('type','button');node.setAttribute('aria-label',node.textContent);}
        else node.setAttribute('role','status');
        Object.assign(node.style,{position:'absolute',left:p.x+'px',top:p.y+'px',width:p.width+'px',
          height:p.height+'px',boxSizing:'border-box',padding:interactive?'6px':'9px',
          border:'1px solid '+(interactive?accent:edge),borderRadius:corner+'px',
          background:bg,color:fg,fontFamily:family,
          fontSize:(interactive?Number(tokens.fontButtonPx)||14:Number(tokens.fontBodyPx)||15)+'px',
          lineHeight:String(Number(tokens.lineHeight)||1.4),fontWeight:interactive?'700':'500',
          textAlign:'center',display:'flex',alignItems:'center',justifyContent:'center',
          overflow:'hidden',overflowWrap:'anywhere',
          pointerEvents:interactive?'auto':'none',touchAction:'manipulation'});
        if(interactive){
          if(c.enabled===false){node.disabled=true;node.style.opacity='.45';node.setAttribute('aria-disabled','true');}
          node.onclick=()=>{if(!destroyed&&rich.uiSurface?.node===root&&c.enabled!==false)onAction(c.actionId,c.id,craft.surface);};
        }
        root.appendChild(node);
      }
      if(rich.uiSurface)remove(rich.uiSurface.node);
      rich.uiSurface={node:root,surface:craft.surface,actions:actions.size};
      return true;
    }
    function clearBossHud(){
      if(destroyed||!rich.boss)return false;
      remove(rich.boss.node);rich.boss=null;reflowRichHud();return true;
    }
    function updateBossHud({
      id,name='',current,max,phase='',telegraph='',confirmed=false,visible=true
    }={}){
      if(destroyed||confirmed!==true||!String(id||'').trim())return false;
      if(visible===false)return clearBossHud();
      const hp=Number(current),limit=Number(max);
      if(!Number.isFinite(hp)||!Number.isFinite(limit)||limit<=0||hp<0)return false;
      if(!rich.boss||rich.boss.id!==id){
        if(rich.boss)remove(rich.boss.node);
        const node=make('div',{
          position:'absolute',left:'50%',transform:'translateX(-50%)',top:topInset()+'px',
          width:'min(440px, calc(100% - 24px))',maxWidth:'calc(100% - 24px)',
          boxSizing:'border-box',padding:'9px 13px 10px',background:panel,
          border:'1px solid '+edge,borderRadius:corner+'px',
          boxShadow:'0 5px 22px rgba(0,0,0,.34)',color:ink,textAlign:'center',
          userSelect:'none',pointerEvents:'none'
        });
        node.setAttribute('role','status');node.setAttribute('data-vibe-boss-hud','true');
        const title=doc.createElement('div');
        Object.assign(title.style,{fontSize:'14px',fontWeight:'800',whiteSpace:'nowrap',overflow:'hidden',textOverflow:'ellipsis'});
        const barTrack=doc.createElement('div');
        Object.assign(barTrack.style,{height:'12px',marginTop:'6px',overflow:'hidden',
          borderRadius:'5px',background:'rgba(0,0,0,.55)',border:'1px solid '+edge});
        const bar=doc.createElement('div');
        Object.assign(bar.style,{height:'100%',width:'0%',background:'linear-gradient(90deg,#b42546,#f46b62)',
          transition:reducedMotion?'none':'width 180ms ease-out'});
        barTrack.appendChild(bar);
        const detail=doc.createElement('div');
        Object.assign(detail.style,{fontSize:'11px',opacity:'.94',marginTop:'5px',
          whiteSpace:'nowrap',overflow:'hidden',textOverflow:'ellipsis'});
        node.appendChild(title);node.appendChild(barTrack);node.appendChild(detail);
        rich.boss={id,node,title,bar,detail,phase:null};reflowRichHud();
      }
      const b=rich.boss,changedPhase=b.phase!==null&&String(phase)!==b.phase;
      b.phase=String(phase);
      b.title.textContent=String(name||id).slice(0,90);
      b.bar.style.width=(Math.max(0,Math.min(1,hp/limit))*100).toFixed(2)+'%';
      b.detail.textContent=(phase!==''?'PHASE '+String(phase).slice(0,18)+'  •  ':'')
        +Math.round(hp).toLocaleString('en-US')+' / '+Math.round(limit).toLocaleString('en-US')
        +(telegraph?'  •  '+String(telegraph).slice(0,46):'');
      b.node.setAttribute('aria-label',b.title.textContent+', '+Math.round(hp/limit*100)+'% HP');
      b.node.setAttribute('data-vibe-boss-phase',String(phase).slice(0,24));
      if(changedPhase&&!reducedMotion)animate(b.node,[
        {opacity:.72,filter:'brightness(1.8)'},{opacity:1,filter:'brightness(1)'}
      ],360,()=>{});
      return true;
    }
    function updateObjectiveHud({
      id,title='',detail='',completed=0,total=0,confirmed=false,visible=true
    }={}){
      if(destroyed||confirmed!==true||!String(id||'').trim())return false;
      if(visible===false){
        if(!rich.objective)return false;
        remove(rich.objective.node);rich.objective=null;reflowRichHud();return true;
      }
      const progress=Number(completed),maximum=Number(total);
      if(!Number.isFinite(progress)||!Number.isFinite(maximum)||progress<0||maximum<0)return false;
      if(!rich.objective){
        const node=make('div',{
          position:'absolute',left:outerInset('left')+'px',top:topInset()+'px',
          width:'min(230px, calc(100% - 24px))',boxSizing:'border-box',
          padding:'9px 11px',background:panel,border:'1px solid '+edge,
          borderRadius:corner+'px',color:ink,
          boxShadow:'0 5px 15px rgba(0,0,0,.25)',pointerEvents:'none'
        });
        node.setAttribute('role','status');node.setAttribute('data-vibe-objective-hud','true');
        const header=doc.createElement('div'),body=doc.createElement('div');
        const track=doc.createElement('div'),fill=doc.createElement('div');
        Object.assign(header.style,{fontSize:'13px',fontWeight:'800',whiteSpace:'nowrap',overflow:'hidden',textOverflow:'ellipsis'});
        Object.assign(body.style,{fontSize:'11px',opacity:'.9',marginTop:'4px',whiteSpace:'nowrap',overflow:'hidden',textOverflow:'ellipsis'});
        Object.assign(track.style,{height:'4px',background:'rgba(255,255,255,.2)',borderRadius:'3px',marginTop:'6px',overflow:'hidden'});
        Object.assign(fill.style,{height:'100%',width:'0%',background:'#80cfff',
          transition:reducedMotion?'none':'width 200ms ease-out'});
        track.appendChild(fill);node.appendChild(header);node.appendChild(body);node.appendChild(track);
        rich.objective={node,header,body,fill};reflowRichHud();
      }
      rich.objective.header.textContent=String(title||id).slice(0,90);
      rich.objective.body.textContent=String(detail).slice(0,130)
        +(maximum>0?'  '+Math.min(Math.round(progress),Math.round(maximum))+'/'+Math.round(maximum):'');
      rich.objective.fill.style.width=(maximum>0?Math.min(100,progress/maximum*100):0).toFixed(1)+'%';
      return true;
    }
    function updateStatusTray({effects=[],confirmed=false}={}){
      if(destroyed||confirmed!==true||!Array.isArray(effects))return false;
      const limit=dimensions().width<600?6:10,items=[],ids=new Set();
      for(const effect of effects){
        const id=String(effect?.id||'').trim(),remaining=Number(effect?.remaining),total=Number(effect?.total);
        if(!id||ids.has(id)||!Number.isFinite(remaining)||!Number.isFinite(total)
          ||remaining<=0||total<=0)continue;
        ids.add(id);items.push({id,name:String(effect.name||id).slice(0,32),
          remaining:Math.max(0,remaining),total,stacks:Math.max(0,Math.floor(Number(effect.stacks)||0))});
        if(items.length>=limit)break;
      }
      if(!items.length){
        if(rich.status)remove(rich.status);
        rich.status=null;reflowRichHud();return true;
      }
      if(!rich.status){
        rich.status=make('div',{position:'absolute',left:outerInset('left')+'px',
          display:'flex',flexWrap:'wrap',gap:'4px',maxWidth:'min(310px, calc(100% - 24px))',
          color:ink,pointerEvents:'none'});
        rich.status.setAttribute('data-vibe-status-tray','true');reflowRichHud();
      }
      while(rich.status.firstChild)rich.status.removeChild(rich.status.firstChild);
      for(const item of items){
        const node=doc.createElement('span'),ratio=Math.min(1,item.remaining/item.total);
        Object.assign(node.style,{display:'inline-block',padding:'4px 7px',fontSize:'11px',
          fontWeight:'700',borderRadius:'6px',border:'1px solid '+edge,background:panel,
          boxShadow:'inset 0 -3px 0 '+(ratio<.2?'#f2a562':'#80cfff'),
          maxWidth:'118px',overflow:'hidden',textOverflow:'ellipsis',whiteSpace:'nowrap'});
        node.textContent=item.name+' '+Math.ceil(item.remaining)+'s'+(item.stacks>1?' ×'+item.stacks:'');
        node.setAttribute('aria-label',item.name+' '+Math.ceil(item.remaining)+' seconds remaining');
        node.setAttribute('data-vibe-effect-id',item.id.slice(0,80));
        rich.status.appendChild(node);
      }
      return true;
    }
    function showDirectionWarning({
      eventId,angle,kind='DANGER',durationMs=1100,confirmed=false
    }={}){
      if(destroyed||confirmed!==true||!eventId||!Number.isFinite(Number(angle)))return false;
      const now=Date.now();
      for(const [id,expires] of rich.warningSeen)if(expires<=now)rich.warningSeen.delete(id);
      if(rich.warningSeen.has(eventId)||rich.warnings.size>=4)return false;
      const v=dimensions(),radians=Number(angle)*Math.PI/180;
      const px=clampTo(v.width/2+Math.cos(radians)*Math.max(0,v.width/2-34),
        outerInset('left')+17,Math.max(outerInset('left')+17,v.width-outerInset('right')-17));
      const py=clampTo(v.height/2+Math.sin(radians)*Math.max(0,v.height/2-34),
        topInset()+17,Math.max(topInset()+17,v.height-outerInset('bottom')-17));
      const node=make('div',{
        position:'absolute',left:px+'px',top:py+'px',transform:'translate(-50%,-50%) rotate('+(Number(angle)+90)+'deg)',
        fontSize:'29px',fontWeight:'900',lineHeight:'1',color:colorFor(kind),
        textShadow:'0 0 8px #0c0f19, 0 0 13px #9b2e23',
        pointerEvents:'none',userSelect:'none'
      },'▲');
      node.setAttribute('role','img');node.setAttribute('aria-label','Incoming threat direction');
      node.setAttribute('data-vibe-threat-event',String(eventId).slice(0,96));
      rich.warningSeen.set(eventId,now+3500);
      if(rich.warningSeen.size>150)rich.warningSeen.delete(rich.warningSeen.keys().next().value);
      rich.warnings.set(eventId,node);
      if(!reducedMotion)animate(node,[
        {opacity:.35,filter:'brightness(1)'},{opacity:1,offset:.4,filter:'brightness(1.6)'},
        {opacity:0,filter:'brightness(1)'}
      ],clampTo(durationMs,250,2200),()=>{});
      timer(()=>{if(rich.warnings.get(eventId)===node){rich.warnings.delete(eventId);remove(node);}},
        reducedMotion?300:clampTo(durationMs,250,2200));
      return true;
    }
    function destroy(){
      if(destroyed)return;destroyed=true;
      for(const id of timers)clearTimeout(id);timers.clear();
      for(const animation of icons.values())if(animation&&animation.cancel)animation.cancel();
      icons.clear();damage.clear();seen.clear();impactSprites.clear();impactSeen.clear();
      shakeSeen.clear();activeImpactSprites=0;toasts.length=0;tooltip=null;
      rich.warnings.clear();rich.warningSeen.clear();rich.player=null;rich.actions=null;rich.uiSurface=null;
      rich.boss=null;rich.objective=null;rich.status=null;remove(stage);
      if(changedHostPosition&&host.style.position==='relative')host.style.position='';
    }
    return Object.freeze({ready:true,showDamage,showImpactVfx,requestCameraShake,
      showTooltip,hideTooltip,notify,animateIcon,
      updateStatusIcon,updatePlayerHud,updateActionHud,updateUiSurface,
      updateBossHud,clearBossHud,updateObjectiveHud,updateStatusTray,
      showDirectionWarning,destroy,
      stats:()=>Object.freeze({activeDamage:damage.size,activeVfxSprites:activeImpactSprites,
        activeNotices:toasts.length,
        activeWarnings:rich.warnings.size,bossVisible:Boolean(rich.boss),
        objectiveVisible:Boolean(rich.objective),playerVisible:Boolean(rich.player),
        actionButtons:rich.actions?.count||0,uiSurface:rich.uiSurface?.surface||null,uiButtons:rich.uiSurface?.actions||0,
        activeStatusEffects:rich.status?rich.status.children.length:0,
        tooltipVisible:Boolean(tooltip),destroyed}),
      authority:'WEB_PRESENTATION_ONLY_NO_GAMEPLAY_MUTATION'});
  }

  return Object.freeze({
    version:VERSION,
    STRATEGIES,
    TIERS,
    DNA_LEVELS,
    SCORE_WEIGHTS,
    createGraphicsProfile,
    harmonizeSourceRaster,
    composeSourceSpriteAtlas,
    classifyAsset,
    validateAssetLicense,
    validateVisualCandidate,
    deviceVisualBudget,
    graphicsScore,
    detectVisualAnomalies,
    inferVisualAnomalies,
    visualFileAuthority,
    planGraphicsImplementation,
    graphicsImplementationImpact,
    evaluateGraphicsExperiment,
    graphicsDnaPromotion,
    createStyleDna,
    createWebPresentationController,
  });
});
