# 파일명: assets/native-authoring/build-game-visual.py
# 기존 GRAPHICS_PRODUCTION의 원본 보존 제작·분석·최적화 책임.
# This is an asset recipe inside the existing pipeline, not a separate graphics pipeline.
import argparse
from array import array
import colorsys
import hashlib
import json
import math
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parent
PARSER = argparse.ArgumentParser()
PARSER.add_argument('--output', type=Path, required=True)
PARSER.add_argument('--asset-id', required=True)
PARSER.add_argument('--profile', choices=['background','environment','prop','item','weapon','character','creature','building'], required=True)
PARSER.add_argument('--target', choices=['web','roblox','unity'], required=True)
PARSER.add_argument('--subject', choices=['generic','rock','crate'], default='generic')
PARSER.add_argument('--style-json', default='{}')
PARSER.add_argument('--garment-measurements-json', default='')
PARSER.add_argument('--garment-pattern', choices=['SHIRT','TUNIC','FLARED_TUNIC','COAT','CAPE','TROUSERS'], default='SHIRT')
PARSER.add_argument('--garment-fabric', choices=['DEFAULT','LINEN','WOOL','SILK','LEATHER'], default='DEFAULT')
PARSER.add_argument('--garment-trim', choices=['NONE','TAILORED','BELTED'], default='NONE')
PARSER.add_argument('--hair-spec-json', default='')
PARSER.add_argument('--genre', default='')
PARSER.add_argument('--source-image', default='')
PARSER.add_argument('--source-license', default='')
PARSER.add_argument('--source-credit', default='')
PARSER.add_argument('--module', choices=['auto','mesh-ai','human','clothing','hair','object','design','medical','animation','video'], default='auto')
PARSER.add_argument('--source-model', default='')
# Explicit, reviewed source material names only; never guess opacity for transparent assets.
PARSER.add_argument('--opaque-material', action='append', default=[])
PARSER.add_argument('--library-parent-id', default='')
PARSER.add_argument('--library-source-sha256', default='')
PARSER.add_argument('--object-kind', choices=['generic','rock','crate','chair','table','door','tree','machine','weapon','lamp'], default='generic')
PARSER.add_argument('--motion-kind', choices=['sway','turntable','bounce'], default='sway')
PARSER.add_argument('--mesh-model', choices=['auto','trellis2','triposr'], default='auto')
PARSER.add_argument('--cinematic-style', choices=['studio','dramatic'], default='studio')
PARSER.add_argument('--cinematic-quality', choices=['preview','high'], default='preview')
PARSER.add_argument('--source-sanitized', choices=['yes','no'], default='no')
# [무모델 2D 파생] 검증된 CC0 메시만 실제 4방향 RGBA 스프라이트로 렌더한다.
PARSER.add_argument('--sprite-atlas', action='store_true')
# Same CC0 Blender source-authoring lane; no remote model or separately trusted generator.
PARSER.add_argument('--reconstruct-json', default='')
PARSER.add_argument('--building-spec-json', default='')
# 이전 비공개 제작 폴더의 실제 결과와 기존 검증 경험만 선택적으로 재사용.
PARSER.add_argument('--building-learning-source', type=Path, default=None)
ARGV = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
ARGS = PARSER.parse_args(ARGV)
# 기존 제작기에서 마레 전용 자체 건축 후보만 허용. 공개·등록·런타임 승격과 분리한다.
BUILDING_SPEC = None
BUILDING_LEARNING = None
if ARGS.building_learning_source is not None and not ARGS.building_spec_json:
    raise RuntimeError('BUILDING_LEARNING_REQUIRES_BUILDING_SPEC')
if ARGS.building_spec_json:
    if (len(ARGS.building_spec_json)>950 or ARGS.profile!='building'
            or ARGS.target!='roblox' or ARGS.module!='auto'
            or not re.fullmatch(r'mare-essentia-[a-z0-9][a-z0-9-]{0,100}',ARGS.asset_id)
            or ARGS.source_model or ARGS.source_image or ARGS.library_parent_id
            or ARGS.library_source_sha256 or ARGS.reconstruct_json or ARGS.sprite_atlas
            or ARGS.hair_spec_json or ARGS.garment_measurements_json or ARGS.opaque_material):
        raise RuntimeError('BUILDING_NATIVE_MARE_SPEC_REQUIRED')
    repo=ROOT.parents[1]
    policy=json.loads((repo/'company-learning'/'platform-release-roadmap.json').read_text(encoding='utf-8'))
    rule=policy['ownerCanonicalRules']['rule5']['ownerMareOriginalProductionException']
    if (rule.get('enabled') is not True or rule.get('scope',{}).get('gameId')!='mare-essentia'
            or rule.get('scope',{}).get('platform')!='ROBLOX'
            or rule.get('scope',{}).get('assetFamilies')!='ALL_GAME_PRODUCTION_ASSET_FAMILIES'
            or rule.get('license')!='PROJECT_ORIGINAL_ART'
            or rule.get('productionAssetsOnly') is not True
            or rule.get('practiceArtifactPromotionForbidden') is not True
            or rule.get('existingSecurityAndPromotionGatesPreserved') is not True):
        raise RuntimeError('BUILDING_OWNER_POLICY_REQUIRED')
    dst=ARGS.output.resolve()
    if dst==repo or repo in dst.parents or (dst.exists() and (not dst.is_dir() or any(dst.iterdir()))):
        raise RuntimeError('BUILDING_PRIVATE_NEW_OUTPUT_REQUIRED')
    BUILDING_SPEC=json.loads(ARGS.building_spec_json)
    if (not isinstance(BUILDING_SPEC,dict)
            or not {'style','width','depth','wallHeight'}<=set(BUILDING_SPEC)
            or set(BUILDING_SPEC)-{'style','width','depth','wallHeight','entrance','columns','storeys','regionalDetails','purpose','detailLevel','interiorLayout','roofForm','structuralBracing','terrainFoundation','annex','fortCompound','palaceCompound','weathering'}):
        raise RuntimeError('BUILDING_SPEC_FIELDS_INVALID')
    if BUILDING_SPEC['style'] not in ('IBERIAN_TERRACOTTA','NORTH_SEA_BRICK','JOSEON_HANOK','OTTOMAN_TIMBER','SWAHILI_CORAL',
                                      'MING_BRICK','EDO_MACHIYA','MALABAR_LATERITE','MALAY_STILT',
                                      'OMANI_EARTH','MAGHREB_COURTYARD','CARIBBEAN_COLONIAL'):
        raise RuntimeError('BUILDING_STYLE_UNSUPPORTED')
    if BUILDING_SPEC.get('entrance','RECTANGULAR') not in ('RECTANGULAR','ROUND_ARCH'):
        raise RuntimeError('BUILDING_ENTRANCE_UNSUPPORTED')
    if type(BUILDING_SPEC.get('columns',False)) is not bool:
        raise RuntimeError('BUILDING_COLUMNS_BOOLEAN_REQUIRED')
    if BUILDING_SPEC.get('columns',False) and BUILDING_SPEC.get('entrance')!='ROUND_ARCH':
        raise RuntimeError('BUILDING_COLUMNS_REQUIRE_ARCH')
    for field,minimum,maximum in (('width',5.4,12.),('depth',5.,16.),('wallHeight',2.8,4.5)):
        value=BUILDING_SPEC[field]
        if not isinstance(value,(int,float)) or isinstance(value,bool) or not math.isfinite(value) or not minimum<=value<=maximum:
            raise RuntimeError('BUILDING_DIMENSION_OUT_OF_RANGE:'+field)
    if type(BUILDING_SPEC.get('regionalDetails',False)) is not bool:
        raise RuntimeError('BUILDING_REGIONAL_DETAILS_BOOLEAN_REQUIRED')
    storeys=BUILDING_SPEC.get('storeys',1)
    if type(storeys) is not int or not 1<=storeys<=3:
        raise RuntimeError('BUILDING_STOREYS_OUT_OF_RANGE')
    if BUILDING_SPEC['style'] in ('JOSEON_HANOK','SWAHILI_CORAL','MING_BRICK','EDO_MACHIYA','MALABAR_LATERITE','MALAY_STILT','OMANI_EARTH','MAGHREB_COURTYARD','CARIBBEAN_COLONIAL') and storeys!=1:
        raise RuntimeError('BUILDING_STYLE_SINGLE_STOREY_REQUIRED')
    if BUILDING_SPEC['style'] in ('JOSEON_HANOK','MING_BRICK','EDO_MACHIYA','MALABAR_LATERITE','MALAY_STILT') and BUILDING_SPEC.get('entrance','RECTANGULAR')!='RECTANGULAR':
        raise RuntimeError('BUILDING_STYLE_RECTANGULAR_ENTRANCE_REQUIRED')
    if BUILDING_SPEC.get('detailLevel','NEAR') not in ('NEAR','MID','FAR'):
        raise RuntimeError('BUILDING_DETAIL_LEVEL_UNSUPPORTED')
    weathering=BUILDING_SPEC.get('weathering',0.)
    if (not isinstance(weathering,(int,float)) or isinstance(weathering,bool)
            or not math.isfinite(weathering) or not 0.<=weathering<=1.):
        raise RuntimeError('BUILDING_WEATHERING_INVALID')
    purpose=BUILDING_SPEC.get('purpose','HOUSE')
    if purpose not in ('HOUSE','SHOP','WAREHOUSE','CIVIC_HALL','FORT_GATEHOUSE','VAULTED_HALL'):
        raise RuntimeError('BUILDING_PURPOSE_UNSUPPORTED')
    roof_form=BUILDING_SPEC.get('roofForm','AUTO')
    if roof_form not in ('AUTO','DOME','BARREL_VAULT'):
        raise RuntimeError('BUILDING_ROOF_FORM_UNSUPPORTED')
    if purpose=='VAULTED_HALL':
        if (storeys!=1 or BUILDING_SPEC.get('interiorLayout','OPEN')!='OPEN'
                or BUILDING_SPEC['style'] not in ('IBERIAN_TERRACOTTA','OTTOMAN_TIMBER')
                or roof_form=='AUTO' or (roof_form=='DOME' and BUILDING_SPEC['style']!='OTTOMAN_TIMBER')
                or BUILDING_SPEC['width']<7.2 or BUILDING_SPEC['depth']<6.0
                or BUILDING_SPEC['wallHeight']<3.4):
            raise RuntimeError('BUILDING_VAULTED_HALL_SPEC_UNSUPPORTED')
    elif roof_form!='AUTO':
        raise RuntimeError('BUILDING_CUSTOM_ROOF_REQUIRES_VAULTED_HALL')
    if purpose not in ('HOUSE','VAULTED_HALL'):
        # 지원하지 않는 역사적 시설을 주거 모델로 대신 생성하지 않는다.
        allowed=('IBERIAN_TERRACOTTA','NORTH_SEA_BRICK','OMANI_EARTH') if purpose=='FORT_GATEHOUSE' else ('IBERIAN_TERRACOTTA','NORTH_SEA_BRICK')
        if BUILDING_SPEC['style'] not in allowed or storeys!=1:
            raise RuntimeError('BUILDING_PURPOSE_STYLE_OR_STOREYS_UNSUPPORTED')
        if BUILDING_SPEC.get('entrance','RECTANGULAR')!='RECTANGULAR':
            raise RuntimeError('BUILDING_PURPOSE_RECTANGULAR_ENTRANCE_REQUIRED')
        if BUILDING_SPEC['width']< (7.2 if purpose in ('WAREHOUSE','CIVIC_HALL','FORT_GATEHOUSE') else 6.4):
            raise RuntimeError('BUILDING_PURPOSE_WIDTH_INSUFFICIENT')
        if BUILDING_SPEC['wallHeight']< (3.4 if purpose in ('WAREHOUSE','FORT_GATEHOUSE') else 3.0):
            raise RuntimeError('BUILDING_PURPOSE_HEIGHT_INSUFFICIENT')
    # 실내 평면은 기존 층수 규격을 만족하는 주거 양식에만 명시적으로 적용한다.
    interior=BUILDING_SPEC.get('interiorLayout','OPEN')
    if interior not in ('OPEN','TWO_ROOMS'):
        raise RuntimeError('BUILDING_INTERIOR_LAYOUT_UNSUPPORTED')
    if interior=='TWO_ROOMS' and (purpose!='HOUSE'
            or BUILDING_SPEC['style'] not in ('IBERIAN_TERRACOTTA','NORTH_SEA_BRICK','OTTOMAN_TIMBER')):
        raise RuntimeError('BUILDING_INTERIOR_STYLE_OR_STOREYS_UNSUPPORTED')
    terrain=BUILDING_SPEC.get('terrainFoundation')
    if terrain is not None:
        if (not isinstance(terrain,dict) or not {'frontDrop','backDrop'}<=set(terrain)
                or set(terrain)-{'frontDrop','backDrop','crossGrade','sampleDrops','retainingWalls',
                                  'terraceDrops','terraceBreaks','approachGrade','cliffArcade',
                                  'approachDrop','approachDistance'}
                or any(not isinstance(terrain[key],(int,float)) or isinstance(terrain[key],bool)
                       or not math.isfinite(terrain[key])
                       for key in ('frontDrop','backDrop','crossGrade','approachGrade') if key in terrain)
                or type(terrain.get('retainingWalls',False)) is not bool
                or type(terrain.get('cliffArcade',False)) is not bool
                or abs(terrain.get('crossGrade',0.))>.12
                or ('terraceDrops' not in terrain and (
                    abs(terrain['frontDrop']-terrain['backDrop'])/BUILDING_SPEC['depth']>.18
                    or any(not .26<=terrain[key]+sign*terrain.get('crossGrade',0.)*BUILDING_SPEC['width']/2<=1.8
                           for key in ('frontDrop','backDrop') for sign in (-1,1))))
                or BUILDING_SPEC['style'] not in ('IBERIAN_TERRACOTTA','NORTH_SEA_BRICK','OTTOMAN_TIMBER')
                or purpose!='HOUSE' or BUILDING_SPEC.get('columns',False)):
            raise RuntimeError('BUILDING_TERRAIN_FOUNDATION_UNSUPPORTED')
        terraces=terrain.get('terraceDrops')
        breaks=terrain.get('terraceBreaks')
        if any(key in terrain for key in ('terraceDrops','terraceBreaks','approachGrade')):
            # 실측된 정면→후면 3개 수평 대지, 경계는 전체 깊이의 비율이다.
            # 출입 쪽 지면 경사는 단차와 독립 입력이며 횡경사/비평면과 혼합하지 않는다.
            if (not isinstance(terraces,list) or len(terraces)!=3
                    or any(not isinstance(v,(int,float)) or isinstance(v,bool)
                           or not math.isfinite(v) or not .26<=v<=3. for v in terraces)
                    or not isinstance(breaks,list) or len(breaks)!=2
                    or any(not isinstance(v,(int,float)) or isinstance(v,bool)
                           or not math.isfinite(v) for v in breaks)
                    or not .2<=breaks[0] or breaks[1]>.8 or breaks[1]-breaks[0]<.2
                    or min(breaks[0],breaks[1]-breaks[0],1.-breaks[1])*BUILDING_SPEC['depth']<1.
                    or not .26<=terrain['frontDrop']<=1.8
                    or abs(terraces[0]-terrain['frontDrop'])>1e-6
                    or abs(terraces[-1]-terrain['backDrop'])>1e-6
                    or any(not .12<=abs(a-b)<=1.4 for a,b in zip(terraces,terraces[1:]))
                    or terrain.get('crossGrade',0.)!=0. or terrain.get('sampleDrops') is not None
                    or 'approachGrade' not in terrain or abs(terrain['approachGrade'])>.18):
                raise RuntimeError('BUILDING_TERRACE_FOUNDATION_UNSUPPORTED')
        if terrain.get('cliffArcade',False):
            if (terraces is None or not 2.1<=terraces[2]<=3.
                    or terraces[2]-terraces[1]<.55
                    or not 1.8<=BUILDING_SPEC['depth']*(1.-breaks[1])<=4.8
                    or storeys!=1):
                raise RuntimeError('BUILDING_CLIFF_ARCADE_UNSUPPORTED')
        samples=terrain.get('sampleDrops')
        if any(key in terrain for key in ('approachDrop','approachDistance')):
            # Footprint samples and the centerline of the measured apron are independent.
            # Cross-slope/terraces keep their existing models; do not infer missing side measurements.
            if samples is None or terraces is not None or terrain.get('crossGrade',0.)!=0.:
                raise RuntimeError('BUILDING_TERRAIN_MEASURED_APPROACH_REQUIRES_GRID')
            for key,low,high in (('approachDrop',.20,2.5),('approachDistance',1.5,6.)):
                value=terrain.get(key)
                if (not isinstance(value,(int,float)) or isinstance(value,bool)
                        or not math.isfinite(value) or not low<=value<=high):
                    raise RuntimeError('BUILDING_TERRAIN_MEASURED_APPROACH_INVALID')
            if abs(terrain['approachDrop']-terrain['frontDrop'])/terrain['approachDistance']>.18:
                raise RuntimeError('BUILDING_TERRAIN_MEASURED_APPROACH_GRADE_UNSUPPORTED')
        if samples is not None:
            # 정면에서 후면 순서로 3행, 각 행은 좌→우. 출입 방향 실측은 별도 옵션이다.
            if (not isinstance(samples,list) or len(samples)!=9
                    or any(not isinstance(v,(int,float)) or isinstance(v,bool)
                           or not math.isfinite(v) or not .26<=v<=1.8 for v in samples)):
                raise RuntimeError('BUILDING_TERRAIN_SAMPLE_GRID_INVALID')
            width,depth=BUILDING_SPEC['width'],BUILDING_SPEC['depth']
            for i,value in enumerate(samples):
                row,col=divmod(i,3)
                expected=terrain['frontDrop']+(terrain['backDrop']-terrain['frontDrop'])*row/2+terrain.get('crossGrade',0.)*(col-1)*width/2
                if abs(value-expected)>(1e-6 if row==0 else .45):
                    raise RuntimeError('BUILDING_TERRAIN_SAMPLE_DEVIATION_UNSUPPORTED')
                if ((col>0 and abs(value-samples[i-1])/(width/2)>.35)
                        or (row>0 and abs(value-samples[i-3])/(depth/2)>.35)):
                    raise RuntimeError('BUILDING_TERRAIN_SAMPLE_GRADE_UNSUPPORTED')
    bracing=BUILDING_SPEC.get('structuralBracing',False)
    if type(bracing) is not bool or (bracing and (
            storeys!=1 or interior!='OPEN' or purpose not in ('HOUSE','VAULTED_HALL')
            or BUILDING_SPEC['style'] not in ('IBERIAN_TERRACOTTA','NORTH_SEA_BRICK','OTTOMAN_TIMBER'))):
        raise RuntimeError('BUILDING_STRUCTURAL_BRACING_UNSUPPORTED')
    palace=BUILDING_SPEC.get('palaceCompound')
    if palace is not None:
        if (not isinstance(palace,dict) or set(palace)!={'wingWidth','wingDepth','galleryDepth'}
                or any(not isinstance(v,(int,float)) or isinstance(v,bool)
                       or not math.isfinite(v) for v in palace.values())
                or purpose!='CIVIC_HALL' or interior!='OPEN' or BUILDING_SPEC['wallHeight']<3.6
                or not 3.2<=palace['wingWidth']<=4.2 or not 6.3<=palace['wingDepth']<=7.2
                or not 2.0<=palace['galleryDepth']<=3.0
                or palace['wingWidth']>.40*BUILDING_SPEC['width']
                or .60*BUILDING_SPEC['width']-palace['wingWidth']<2.4):
            raise RuntimeError('BUILDING_PALACE_COMPOUND_UNSUPPORTED')
    compound=BUILDING_SPEC.get('fortCompound')
    if compound is not None:
        if (not isinstance(compound,dict) or not {'yardDepth','towerWidth'}<=set(compound)
                or set(compound)-{'yardDepth','towerWidth','wallWalk','wallCircuit','towerRoofAccess'}
                or type(compound.get('towerRoofAccess',False)) is not bool
                or (compound.get('towerRoofAccess',False) and not compound.get('wallCircuit',False))
                or type(compound.get('wallWalk',False)) is not bool
                or type(compound.get('wallCircuit',False)) is not bool
                or (compound.get('wallCircuit',False) and not compound.get('wallWalk',False))
                or any(not isinstance(compound[k],(int,float)) or isinstance(compound[k],bool)
                       or not math.isfinite(compound[k]) for k in ('yardDepth','towerWidth'))
                or purpose!='FORT_GATEHOUSE' or not 6.<=compound['yardDepth']<=(16. if compound.get('towerRoofAccess',False) else 12.)
                or not (4.95<=compound['towerWidth']<=5.0 if compound.get('towerRoofAccess',False) else 2.4<=compound['towerWidth']<=3.4)
                or BUILDING_SPEC['width']-2*compound['towerWidth']<2.
                or BUILDING_SPEC['style'] not in ('IBERIAN_TERRACOTTA','NORTH_SEA_BRICK')):
            raise RuntimeError('BUILDING_FORT_COMPOUND_UNSUPPORTED')
        if compound.get('wallWalk',False):
            walk_height=BUILDING_SPEC['wallHeight']-.45
            walk_steps=math.ceil(walk_height/.18)
            if (BUILDING_SPEC['width']<9. or compound['towerWidth']<2.8
                    or compound['yardDepth']-compound['towerWidth']<walk_steps*.28+2.2):
                raise RuntimeError('BUILDING_FORT_WALL_WALK_DIMENSIONS_UNSUPPORTED')
    annex=BUILDING_SPEC.get('annex')
    if annex is not None:
        if (not isinstance(annex,dict) or not {'width','depth','corridorLength'}<=set(annex)
                or set(annex)-{'width','depth','corridorLength','layout'}
                or annex.get('layout','SINGLE') not in ('SINGLE','TWIN_COURTYARD')
                or any(not isinstance(annex[key],(int,float)) or isinstance(annex[key],bool)
                       or not math.isfinite(annex[key]) for key in ('width','depth','corridorLength'))
                or not 2.8<=annex['width']<=4.8 or not 2.8<=annex['depth']<=5.
                or not 1.5<=annex['corridorLength']<=3.
                or storeys!=1 or purpose!='HOUSE' or interior!='OPEN' or terrain is not None
                or BUILDING_SPEC['wallHeight']<3.5 or BUILDING_SPEC['width']<6.4
                or BUILDING_SPEC['style'] not in ('IBERIAN_TERRACOTTA','NORTH_SEA_BRICK')
                or BUILDING_SPEC.get('columns',False)):
            raise RuntimeError('BUILDING_ANNEX_UNSUPPORTED')
        if annex.get('layout','SINGLE')=='TWIN_COURTYARD':
            main_width=BUILDING_SPEC['width']
            if (annex['width']>.40*main_width
                    or .60*main_width-annex['width']<2.0
                    or annex['corridorLength']<1.8):
                raise RuntimeError('BUILDING_ANNEX_COURTYARD_CLEARANCE_UNSUPPORTED')
    if storeys>1:
        wall_t=.30 if BUILDING_SPEC['style']=='NORTH_SEA_BRICK' else .38
        step_count=math.ceil(BUILDING_SPEC['wallHeight']/.18)
        if BUILDING_SPEC['depth']-2*wall_t<step_count*.26+2.20:
            raise RuntimeError('BUILDING_DEPTH_INSUFFICIENT_FOR_STAIRS_AND_LANDINGS')
# [주민 외형] 자체 원본 허용 범위 및 명시 치수만 사용한다.
if ARGS.module == 'hair' or ARGS.hair_spec_json:
    if (ARGS.module != 'hair' or not ARGS.hair_spec_json
            or ARGS.target != 'roblox' or ARGS.profile not in ('item','prop')
            or not ARGS.asset_id.startswith('mare-essentia-')
            or ARGS.source_image or ARGS.source_model or ARGS.reconstruct_json
            or ARGS.sprite_atlas or len(ARGS.hair_spec_json)>950):
        raise RuntimeError('HAIR_NATIVE_MARE_SPEC_REQUIRED')
# [내부 라이브러리] 실제 파일·부모 ID·원본 해시가 함께 고정된 자동 파생만 허용한다.
if bool(ARGS.library_parent_id) != bool(ARGS.library_source_sha256) or (ARGS.library_parent_id and not ARGS.source_model):
    raise RuntimeError('LIBRARY_DERIVATIVE_PARENT_AND_SOURCE_REQUIRED')
if ARGS.library_parent_id and (not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9._-]{0,159}', ARGS.library_parent_id)
                               or not re.fullmatch(r'[0-9a-fA-F]{64}', ARGS.library_source_sha256)):
    raise RuntimeError('LIBRARY_DERIVATIVE_SOURCE_IDENTITY_INVALID')
# [기존 CC0 원본 재제작] 임의 파츠·도형 대신 고정된 실제 원본 메시만 허용.
if ARGS.profile in ('character','creature','building') and BUILDING_SPEC is None and (
    not ARGS.source_model or not ARGS.library_parent_id
    or ARGS.source_license.strip().lower() not in ('cc0','cc0-1.0')
):
    raise RuntimeError('NATIVE_CC0_PROFILE_REQUIRES_VERIFIED_LIBRARY_SOURCE')
if ARGS.sprite_atlas and (
    not ARGS.source_model or not ARGS.library_parent_id
    or ARGS.source_license.strip().lower() not in ('cc0','cc0-1.0')
    or ARGS.module == 'medical'
):
    raise RuntimeError('SPRITE_ATLAS_VERIFIED_CC0_LIBRARY_MESH_REQUIRED')
if len(ARGS.reconstruct_json)>950:
    raise RuntimeError('RECONSTRUCTION_RECIPE_SIZE_LIMIT')
RECONSTRUCTION = json.loads(ARGS.reconstruct_json) if ARGS.reconstruct_json else None
if RECONSTRUCTION is not None and (
    not isinstance(RECONSTRUCTION,dict) or not ARGS.library_parent_id
    or ARGS.source_license.strip().lower() not in ('cc0','cc0-1.0')
    or ARGS.module in ('medical','mesh-ai') or ARGS.source_image
):
    raise RuntimeError('RECONSTRUCTION_VERIFIED_CC0_PARENT_REQUIRED')
ARGS.output.mkdir(parents=True, exist_ok=True)
STYLE = json.loads(ARGS.style_json)
# [건축 학습] 기존 커밋된 경험 장부를 읽기만 한다. 제작 증빙만으로 XP/승격을 만들지 않는다.
if BUILDING_SPEC is not None and ARGS.building_learning_source is not None:
    source=ARGS.building_learning_source.absolute()
    if (source.resolve()!=source or not source.is_dir() or source==repo or repo in source.parents
            or source==dst or source in dst.parents or dst in source.parents):
        raise RuntimeError('BUILDING_LEARNING_PRIVATE_SOURCE_REQUIRED')
    # 단일 증빙 폴더 또는 같은 설계의 검증 후보 폴더 묶음(최대 12개).
    # 실제 검증된 동일 설계 후보끼리만 비교하며 명시 상세도와 문화권·치수는 바꾸지 않는다.
    if (source/'evidence.json').exists() or (source/'asset.glb').exists():
        candidate_dirs=[source]
    else:
        candidate_dirs=sorted(source.iterdir())
        if not 1<=len(candidate_dirs)<=12 or any(
                item.resolve()!=item or not item.is_dir() or item.is_symlink()
                or not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_-]{0,80}',item.name) for item in candidate_dirs):
            raise RuntimeError('BUILDING_LEARNING_CANDIDATE_DIRECTORY_INVALID')
    revision=subprocess.check_output(['git','rev-parse','refs/heads/main'],cwd=repo,text=True,timeout=15).strip()
    if not re.fullmatch(r'[0-9a-f]{40}',revision):
        raise RuntimeError('BUILDING_LEARNING_MAIN_REVISION_INVALID')
    memory=json.loads(subprocess.check_output(['git','show',revision+':.vibe2/experience.json'],cwd=repo,timeout=20))
    source_hashes={}
    eligible=[];rejected_ids=set();evaluated=0
    for source in candidate_dirs:
        receipt_path=source/'evidence.json'
        model_path=source/'asset.glb'
        for file,limit in ((receipt_path,1024*1024),(model_path,40*1024*1024)):
            if (file.resolve()!=file or not file.is_file() or file.is_symlink()
                    or not 0<file.stat().st_size<=limit):
                raise RuntimeError('BUILDING_LEARNING_SOURCE_FILE_INVALID')
        receipt_bytes=receipt_path.read_bytes()
        model_bytes=model_path.read_bytes()
        receipt_sha=hashlib.sha256(receipt_bytes).hexdigest()
        asset_sha=hashlib.sha256(model_bytes).hexdigest()
        receipt=json.loads(receipt_bytes)
        previous=receipt.get('openSourceModule') or {}
        prior_spec=previous.get('buildingSpec')
        if (len(model_bytes)<20 or model_bytes[:4]!=b'glTF'
                or receipt.get('artifactHash')!=asset_sha
                or receipt.get('assetId')!=ARGS.asset_id or receipt.get('profile')!='building'
                or receipt.get('targetPlatforms')!=['ROBLOX']
                or receipt.get('license')!='project-original' or receipt.get('styleExpression')!=STYLE
                or receipt.get('pbrMeshQa',{}).get('pass') is not True
                or previous.get('kind')!='design' or previous.get('sourceRights')!='PROJECT_ORIGINAL_ART'
                or previous.get('generatedGeometry') is not True or previous.get('externalInputs')!=[]
                or not isinstance(prior_spec,dict)):
            raise RuntimeError('BUILDING_LEARNING_RECEIPT_MISMATCH')
        # 동일 자산·문화권·치수·용도·통행 구조만 허용하고 명시된 값을 덮지 않는다.
        defaults={'entrance':'RECTANGULAR','columns':False,'storeys':1,
                  'regionalDetails':False,'purpose':'HOUSE','detailLevel':'NEAR','interiorLayout':'OPEN','roofForm':'AUTO','structuralBracing':False,'terrainFoundation':None,'annex':None,'fortCompound':None,'palaceCompound':None,'weathering':0.}
        for key in ('style','width','depth','wallHeight','entrance','columns','storeys','regionalDetails','purpose','interiorLayout','roofForm','structuralBracing','terrainFoundation','annex','fortCompound','palaceCompound','weathering'):
            if BUILDING_SPEC.get(key,defaults.get(key))!=prior_spec.get(key,defaults.get(key)):
                raise RuntimeError('BUILDING_LEARNING_DESIGN_MISMATCH')
        prior_lod=prior_spec.get('detailLevel','NEAR')
        prior_texture=previous.get('surfaceTextureSize')
        if (prior_lod not in ('NEAR','MID','FAR')
                or type(prior_texture) is not int
                or prior_texture not in {'NEAR':(256,512),'MID':(256,),'FAR':(128,)}[prior_lod]):
            raise RuntimeError('BUILDING_LEARNING_DETAIL_MISMATCH')
        if 'detailLevel' in BUILDING_SPEC and BUILDING_SPEC['detailLevel']!=prior_lod:
            if len(candidate_dirs)==1:raise RuntimeError('BUILDING_LEARNING_DETAIL_MISMATCH')
            continue
        triangles=receipt.get('triangleCount')
        if type(triangles) is not int or not 4<=triangles<=450000:
            raise RuntimeError('BUILDING_LEARNING_TRIANGLE_COUNT_INVALID')
        evaluated+=1
        matches=[];rejected=set()
        for record in memory.get('records',[]):
            if (not isinstance(record,dict) or record.get('verified') is not True
                    or record.get('reusable') is not True or record.get('retrievalEligible') is False
                    or record.get('gameId')!='mare-essentia' or str(record.get('engine','')).lower()!='roblox'
                    or record.get('quarantineReason') or record.get('infrastructureFailure') is True):
                continue
            ident=record.get('id')
            if not isinstance(ident,str) or not re.fullmatch(r'[A-Za-z0-9_.:-]{1,160}',ident):continue
            proof={v for v in record.get('evidence',[]) if isinstance(v,str)}
            if ('asset-sha256:'+asset_sha not in proof
                    or any(re.fullmatch(r'(?:infrastructure|infra)[ _-]?failure\s*[:=]\s*(?:true|yes|1)',v,re.I) for v in proof)):
                continue
            outcome=str(record.get('outcome','')).upper()
            if outcome=='FAIL' and (record.get('failureCause') or record.get('avoidPatterns')):
                rejected.add(ident);continue
            if (outcome!='PASS' or 'asset-authoring-evidence-sha256:'+receipt_sha not in proof
                    or not {'ROBLOX_OPEN_CLOUD_ASSET_RUNTIME_BINDING_PASS','roblox-open-cloud-runtime:PASS',
                            'roblox-open-cloud-exact-candidate:PASS','provider:ROBLOX_OFFICIAL_CLOUD_API_ONLY',
                            'roblox-independent-qa:PASS','roblox-regression:PASS'}<=proof
                    or proof&{'VERIFIED_BUILDING_GRAMMAR_FAILURE','verified-marker:VERIFIED_BUILDING_GRAMMAR_FAILURE'}
                    or not any(re.fullmatch(r'(?:actions-run|qa-run|artifact-run-id):[1-9][0-9]*',v) for v in proof)
                    or not any(re.fullmatch(r'(?:runtime-evidence-ref|qa-evidence-ref):\S+',v) for v in proof)):
                continue
            revisions=[v.split(':',1)[1] for v in proof if re.fullmatch(r'source-revision:[0-9a-f]{40}',v)]
            if len(revisions)!=1:continue
            old_revision=revisions[0]
            if subprocess.run(['git','merge-base','--is-ancestor',old_revision,revision],cwd=repo,
                              stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=15).returncode!=0:continue
            if old_revision not in source_hashes:
                old_source=subprocess.check_output(['git','show',old_revision+':assets/native-authoring/build-game-visual.py'],cwd=repo,timeout=15)
                source_hashes[old_revision]=hashlib.sha256(old_source).hexdigest()
            if source_hashes[old_revision]!=receipt.get('sourceHash'):continue
            matches.append((ident,old_revision))
        if rejected:
            rejected_ids.update(rejected)
            continue
        if matches:
            ident,old_revision=sorted(matches)[0]
            eligible.append({'id':ident,'revision':old_revision,'lod':prior_lod,'texture':prior_texture,
                'assetSha':asset_sha,'receiptSha':receipt_sha,'bytes':len(model_bytes),'triangles':triangles})
    if not eligible and rejected_ids:
        raise RuntimeError('BUILDING_LEARNING_VERIFIED_FAILURE_REUSE_BLOCKED')
    if eligible:
        # 상세도가 명시되지 않으면 검증된 가장 높은 상세도를 유지하고 같은 상세도에서만 비용을 줄인다.
        selected=min(eligible,key=lambda row:({'NEAR':0,'MID':1,'FAR':2}[row['lod']],row['bytes'],row['triangles'],row['assetSha'],row['id']))
        applied=[]
        if 'detailLevel' not in BUILDING_SPEC:
            BUILDING_SPEC['detailLevel']=selected['lod']
            applied.append('detailLevel')
        BUILDING_LEARNING={'status':'VERIFIED_RECIPE_REUSED','experienceId':selected['id'],
            'memoryRevision':revision,'sourceRevision':selected['revision'],'sourceAssetSha256':selected['assetSha'],
            'sourceReceiptSha256':selected['receiptSha'],'sourceTextureSize':selected['texture'],'appliedKeys':applied,
            'evaluatedCandidateCount':evaluated,'verifiedCandidateCount':len(eligible),'rejectedExperienceIds':sorted(rejected_ids),
            'selectionRule':'HIGHEST_VERIFIED_DETAIL_THEN_SMALLEST_ACTUAL_BYTES_THEN_TRIANGLES',
            'selectedPriorBytes':selected['bytes'],'selectedPriorTriangles':selected['triangles'],
            'newExperienceAwarded':False,'runtimeVerified':False,'automaticPromotionAllowed':False}
    else:
        BUILDING_LEARNING={'status':'NO_VERIFIED_MATCH','memoryRevision':revision,'evaluatedCandidateCount':evaluated,
            'verifiedCandidateCount':0,'newExperienceAwarded':False,'runtimeVerified':False,'automaticPromotionAllowed':False}
AXES = STYLE.get('axes', {})
FAMILY = str(STYLE.get('sourceStyleFamily', 'STYLIZED_FANTASY')).upper()
SOFT = AXES.get('SHAPE_TEMPER') == 'ROUND' or any(v in FAMILY for v in ('COZY','CARTOON','CHIBI'))
LOW_POLY = 'LOW_POLY' in FAMILY or 'VOXEL' in FAMILY or 'PAPER' in FAMILY
TECH = any(v in FAMILY for v in ('SCI_FI','CYBERPUNK','MECHANICAL','SPACE_OPERA'))
MUTED = AXES.get('COLOR_ENERGY') in ('MUTED','NATURAL')
WORN = AXES.get('DAMAGE_WEAR') in ('HEAVY_WORN','LIGHT_WORN')
DETAIL = 2 if LOW_POLY else 3 if SOFT else 4

bpy.ops.wm.read_factory_settings(use_empty=True)
SCENE = bpy.context.scene
SCENE.render.resolution_x = 512
SCENE.render.resolution_y = 512
SCENE.render.resolution_percentage = 100
SCENE.render.image_settings.file_format = 'PNG'
SCENE.render.film_transparent = False
SCENE.unit_settings.system = 'METRIC'
SCENE.unit_settings.scale_length = 1.0
try:
    SCENE.render.engine = 'BLENDER_EEVEE_NEXT'
except Exception:
    try:
        SCENE.render.engine = 'BLENDER_EEVEE'
    except Exception:
        pass

seed = hashlib.sha256(f'{ARGS.asset_id}|{ARGS.profile}|{ARGS.subject}'.encode()).digest()
hue = seed[0] / 255.0
accent_hue = (hue + 0.34 + (seed[1] / 255.0) * 0.18) % 1.0

def rgb(h, s, v):
    return colorsys.hsv_to_rgb(h, s, v)

def material(name, color, roughness=.48, metallic=.0, emission=None):
    mat = bpy.data.materials.new(name)
    if MUTED:
        gray=sum(color)/3; color=tuple(gray*.5+c*.5 for c in color)
    if SOFT: color=tuple(c*.75+.12 for c in color)
    if not TECH and name != 'Game_Metal': metallic=0.0
    if SOFT or LOW_POLY: roughness=max(.65,roughness)
    mat.diffuse_color = (*color, 1.0)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value = (*color, 1.0)
    bsdf.inputs['Roughness'].default_value = roughness
    bsdf.inputs['Metallic'].default_value = metallic
    if emission and TECH:
        socket = bsdf.inputs.get('Emission Color') or bsdf.inputs.get('Emission')
        strength = bsdf.inputs.get('Emission Strength')
        if socket: socket.default_value = (*emission, 1.0)
        if strength: strength.default_value = 2.4
    return mat

BASE = material('Game_Base', rgb(hue, .46, .34), .62, .05)
MID = material('Game_Mid', rgb(hue, .54, .58), .46, .08)
ACCENT = material('Game_Accent', rgb(accent_hue, .72, .88), .35, .16)
DARK = material('Game_Dark', rgb((hue+.04)%1, .38, .15), .72, .02)
METAL = material('Game_Metal', (.28,.31,.35), .28, .72)
GLOW_RGB = rgb(accent_hue, .62, 1.0)
GLOW = material('Game_Glow', tuple(v*.55 for v in GLOW_RGB), .30, .18, GLOW_RGB)

ASSET_OBJECTS = []
IMAGE_PROVENANCE = None
MODULE_PROVENANCE = None
SOURCE_PROVENANCE = None
SOURCE_ENHANCEMENTS = []
ASSET_ARMATURES = []
# 기존 실행기 안에서만 사용하는 오픈소스 기능. 설치되지 않은 외부 엔진의 PASS를 만들지 않는다.
OPEN_SOURCE_MODULES = {
    'mesh-ai': {'source': 'https://github.com/microsoft/TRELLIS.2', 'baselineSource': 'https://github.com/VAST-AI-Research/TripoSR', 'engine': 'TRELLIS.2_4B_OR_TRIPOSR', 'license': 'MIT'},
    'human': {'source': 'https://github.com/makehumancommunity/mpfb2', 'engine': 'MPFB2', 'license': 'GPL-3.0-or-later', 'assetLicense': 'CC0'},
    'object': {'source': 'https://github.com/blender/blender', 'engine': 'BlenderNativeGeometry', 'license': 'GPL-2.0-or-later'},
    'clothing': {'source': 'https://github.com/blender/blender', 'engine': 'BlenderMeshAndCloth', 'license': 'GPL-2.0-or-later'},
    'hair': {'source': 'https://github.com/blender/blender', 'engine': 'BlenderNativeHairMesh', 'license': 'GPL-2.0-or-later'},
    'design': {'source': 'https://github.com/blender/blender', 'engine': 'BlenderParametricGeometry', 'license': 'GPL-2.0-or-later'},
    'medical': {'source': 'https://github.com/Slicer/Slicer', 'engine': 'SlicerCompatibleSurfaceImportAndBlender', 'license': 'BSD-style-Slicer-GPL-Blender'},
    'animation': {'source': 'https://github.com/blender/blender', 'engine': 'BlenderKeyframesAndNLA', 'license': 'GPL-2.0-or-later'},
    'video': {'source': 'https://ffmpeg.org', 'engine': 'BlenderFramesAndFFmpeg', 'license': 'LGPL-2.1-or-later-or-GPL-depending-on-build'},
}
if ARGS.module == 'medical' and (ARGS.source_image or not ARGS.source_model):
    raise RuntimeError('MEDICAL_SOURCE_SURFACE_MODEL_REQUIRED')
if ARGS.module == 'mesh-ai' and not ARGS.source_image:
    raise RuntimeError('IMAGE_TO_MESH_LOCAL_IMAGE_REQUIRED')
if ARGS.source_image and ARGS.source_model:
    raise RuntimeError('SOURCE_IMAGE_MODEL_MUTUALLY_EXCLUSIVE')

def finish(obj, mat, bevel=.06):
    obj.data.materials.append(mat)
    if bevel > 0:
        mod = obj.modifiers.new('AuthoredEdge','BEVEL')
        mod.width = bevel*(1.4 if SOFT else .6 if LOW_POLY else 1)
        mod.segments = 1 if LOW_POLY else 3 if SOFT else 2
    ASSET_OBJECTS.append(obj)
    return obj

def box(name, loc, scale, mat, rot=(0,0,0), bevel=.06):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    obj=bpy.context.object; obj.name=name; obj.scale=scale
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return finish(obj,mat,bevel)

def cylinder(name, loc, radius, depth, mat, vertices=20, rot=(0,0,0), bevel=.035):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc, rotation=rot)
    obj=bpy.context.object; obj.name=name
    return finish(obj,mat,bevel)

def cone(name, loc, r1, r2, depth, mat, vertices=20, rot=(0,0,0), bevel=.025):
    bpy.ops.mesh.primitive_cone_add(vertices=vertices, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot)
    obj=bpy.context.object; obj.name=name
    return finish(obj,mat,bevel)

def torus(name, loc, major, minor, mat, rot=(0,0,0)):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor, major_segments=28, minor_segments=10, location=loc, rotation=rot)
    obj=bpy.context.object; obj.name=name
    return finish(obj,mat,0)

def environment_asset():
    box('Foundation',(0,0,.22),(2.45,1.55,.22),DARK,bevel=.12)
    box('RaisedDeck',(0,0,.55),(2.12,1.28,.16),BASE,bevel=.11)
    for sx in (-1,1):
        x=sx*1.62
        box(f'Pylon_{sx}',(x,0,1.72),(.30,.46,1.10),MID,bevel=.10)
        box(f'PylonInset_{sx}',(x,-.47,1.72),(.18,.06,.74),ACCENT,bevel=.025)
        cylinder(f'Lamp_{sx}',(x,-.58,2.35),.15,.28,GLOW,18,rot=(math.radians(90),0,0),bevel=.018)
    box('CrossBeam',(0,0,2.62),(1.88,.36,.22),MID,bevel=.11)
    box('SignPanel',(0,-.43,2.56),(1.02,.08,.34),DARK,bevel=.05)
    torus('IdentityRing',(0,-.54,2.56),.35,.055,GLOW,rot=(math.radians(90),0,0))
    for sx in (-1,1):
        box(f'CanopyWing_{sx}',(sx*.98,.18,3.02),(.92,.82,.09),ACCENT,rot=(0,sx*math.radians(10),sx*math.radians(4)),bevel=.08)
    cylinder('CenterMast',(0,.20,2.86),.10,1.00,METAL,20,bevel=.025)
    cone('TopMarker',(0,.20,3.58),.34,.04,.72,ACCENT,20,bevel=.025)
    for i in range(4):
        a=math.tau*i/4
        cylinder(f'Bollard_{i}',(math.cos(a)*1.98,math.sin(a)*1.02,.72),.12,.66,METAL,16,bevel=.025)
        torus(f'BollardGlow_{i}',(math.cos(a)*1.98,math.sin(a)*1.02,.96),.13,.025,GLOW)

def prop_asset():
    box('Foot',(0,0,.16),(1.08,.88,.16),DARK,bevel=.12)
    box('Housing',(0,0,.86),(.82,.66,.62),BASE,bevel=.16)
    box('FrontInset',(0,-.68,.92),(.58,.06,.36),MID,bevel=.06)
    box('ControlFace',(0,-.77,1.05),(.34,.035,.20),DARK,bevel=.025)
    for sx in (-1,1):
        cylinder(f'SidePost_{sx}',(sx*.73,0,.96),.10,1.28,METAL,16,bevel=.02)
        torus(f'SideRing_{sx}',(sx*.73,0,1.45),.17,.04,ACCENT,rot=(math.radians(90),0,0))
    cylinder('Core',(0,0,1.60),.34,.54,ACCENT,24,bevel=.04)
    torus('CoreHalo',(0,-.38,1.60),.36,.055,GLOW,rot=(math.radians(90),0,0))
    cone('TopCap',(0,0,2.02),.48,.22,.42,MID,24,bevel=.04)
    for i in range(3):
        box(f'FunctionalTrim_{i}',((-0.46+i*.46),-.75,.58),(.15,.04,.07),GLOW,bevel=.015)

def weapon_asset():
    cylinder('Grip',(0,0,.25),.13,1.18,DARK,18,bevel=.025)
    torus('Pommel',(0,0,-.34),.18,.055,ACCENT)
    box('Guard',(0,0,.83),(.72,.13,.10),METAL,bevel=.06)
    box('BladeCore',(0,0,1.86),(.18,.07,.98),MID,rot=(0,0,math.radians(2)),bevel=.07)
    box('BladeEdge',(0,-.08,1.92),(.08,.018,.88),ACCENT,bevel=.018)
    cone('BladeTip',(0,0,3.02),.22,.025,.62,ACCENT,18,bevel=.025)
    for z in (1.18,1.72,2.26):
        torus(f'EnergyBand_{z}',(0,0,z),.21,.025,GLOW)
    box('IdentityPlate',(0,-.16,.54),(.24,.04,.16),GLOW,bevel=.025)

def rock_asset():
    # Primary silhouette before secondary fracture planes. No random per-vertex noise.
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=DETAIL, radius=1)
    obj=bpy.context.object; obj.name='Rock_PrimaryMass'
    phase=seed[2]/255*math.tau
    for vertex in obj.data.vertices:
        x,y,z=vertex.co
        broad=1+.13*math.sin(x*2.1+y*1.8+phase)+.08*math.cos(y*3.2-z*1.7)
        strata=.025*math.sin(z*12+phase) if WORN and not SOFT else 0
        vertex.co=Vector((x*broad*1.25,y*(broad+strata)*.9,max(z*(.65 if SOFT else .85),-.55)))
    stone=material('Stone_Substrate',(.32,.29,.25) if not SOFT else (.46,.43,.38),.88,0)
    sediment=material('Stone_ExposedStrata',(.43,.39,.32),.92,0)
    finish(obj,stone,0);obj.data.materials.append(sediment)
    for face in obj.data.polygons:
        center=sum((obj.data.vertices[i].co for i in face.vertices),Vector())/len(face.vertices)
        face.material_index=1 if WORN and -.16<center.z<-.04 else 0
        face.use_smooth=SOFT
    # Detail exists in a supported glTF texture, not an unexportable procedural shader.
    size=128 if LOW_POLY else 256
    image=bpy.data.images.new('Stone_Color',width=size,height=size)
    pixels=[]
    for y in range(size):
        for x in range(size):
            u=x/size;v=y/size
            band=math.sin(v*math.tau*5+.45*math.sin(u*math.tau*2))
            fine=math.sin(u*math.tau*37)*math.sin(v*math.tau*29)
            detail=(.012 if SOFT or LOW_POLY else .035)*band+(0 if LOW_POLY else .008)*fine
            base=stone.diffuse_color
            pixels.extend([max(0,min(1,base[c]+detail)) for c in range(3)]+[1])
    image.pixels.foreach_set(pixels);image.pack()
    node=stone.node_tree.nodes.new('ShaderNodeTexImage');node.image=image
    stone.node_tree.links.new(node.outputs['Color'],stone.node_tree.nodes['Principled BSDF'].inputs['Base Color'])

def crate_asset():
    wood=material('Wood_GrainDirection',(.31,.19,.09),.86,0)
    edge=material('Wood_EndGrain',(.19,.115,.05),.91,0)
    for i in range(5):
        z=.12+i*.22
        for side in (-1,1):
            box(f'LongPlank_{i}_{side}',(0,side*.5,z),(1.1,.09,.19),wood,bevel=.015)
            box(f'EndPlank_{i}_{side}',(side*.54,0,z),(.09,.95,.19),edge,bevel=.015)
    for side in (-1,1):
        box(f'ContactRunner_{side}',(side*.37,0,-.04),(.16,1.04,.16),edge,bevel=.025)
        for face in (-1,1):
            box(f'Brace_{side}_{face}',(side*.38,face*.56,.55),(.10,.06,1.15),METAL if TECH else edge,bevel=.01)
    for i in range(5):box(f'Lid_{i}',(-.44+i*.22,0,1.14),(.19,1.08,.08),wood,bevel=.012)

# 메인: 기존 GRAPHICS_PRODUCTION Blender 제작기에 오픈소스 TripoSR 추론을 직접 연결한다.
# 실제 추론이 불가능하면 기존 형상으로 대체하지 않고 실패 처리한다.
def image_mesh_asset():
    global IMAGE_PROVENANCE
    source = Path(ARGS.source_image).resolve()
    source_license = ARGS.source_license.strip()
    if not source.is_file() or source.suffix.lower() not in ('.png', '.jpg', '.jpeg', '.webp'):
        raise RuntimeError('IMAGE_TO_MESH_LOCAL_IMAGE_REQUIRED')
    if source.stat().st_size <= 0 or source.stat().st_size > 25 * 1024 * 1024:
        raise RuntimeError('IMAGE_TO_MESH_IMAGE_SIZE_INVALID')
    if source_license.lower() not in ('project-original', 'cc0', 'cc0-1.0', 'cc-by'):
        raise RuntimeError('IMAGE_TO_MESH_SOURCE_RIGHTS_REQUIRED')
    if source_license.lower() == 'cc-by' and not ARGS.source_credit.strip():
        raise RuntimeError('IMAGE_TO_MESH_ATTRIBUTION_REQUIRED')

    # [라이선스 검증] 공개 TRELLIS.2 자체는 MIT지만 필수 nvdiffrast/nvdiffrec는
    # 별도 NVIDIA Source Code License(비상업 용도)다. GAME GRAPHICS_PRODUCTION은
    # 상업 이용 증빙 없는 고급 경로를 실행/자동 승격하지 않는다.
    # 출처: github.com/NVlabs/nvdiffrast/blob/main/LICENSE.txt (3.3 Use Limitation)
    # 출처: github.com/NVlabs/nvdiffrec/blob/main/LICENSE.txt
    requested = ARGS.mesh_model
    trellis_env = ('VIBE_TRELLIS2_HOME', 'VIBE_TRELLIS2_MODEL_DIR')
    trellis_requested = requested == 'trellis2'
    if trellis_requested:
        raise RuntimeError('IMAGE_TO_MESH_TRELLIS2_NVIDIA_COMMERCIAL_RIGHTS_UNVERIFIED')
    # 자동 선택은 상업 이용 가능한 것으로 확인된 TripoSR(MIT)를 유지한다.
    # 향후 상업 라이선스 증빙과 보안/법무 승인 게이트가 구현되면 해당 직접 함수에서 복구한다.
    model_engine = 'VAST-AI-Research/TripoSR'
    source_file_hash = ''
    weights_sha = ''
    model_license = 'MIT'
    with tempfile.TemporaryDirectory(prefix='vibe-image-mesh-') as temporary:
        result_mesh = Path(temporary) / 'mesh.glb'
        offline_environment = dict(os.environ)
        offline_environment.update({
            'HF_HUB_OFFLINE': '1',
            'TRANSFORMERS_OFFLINE': '1',
            'HF_DATASETS_OFFLINE': '1',
            'HF_HUB_DISABLE_TELEMETRY': '1',
            'OPENCV_IO_ENABLE_OPENEXR': '1',
        })
        if trellis_requested:
            if not all(os.environ.get(k) for k in trellis_env):
                raise RuntimeError('IMAGE_TO_MESH_TRELLIS2_LOCAL_CONFIG_REQUIRED')
            engine_home = Path(os.environ['VIBE_TRELLIS2_HOME']).expanduser().resolve()
            model_home = Path(os.environ['VIBE_TRELLIS2_MODEL_DIR']).expanduser().resolve()
            entry = engine_home / 'example.py'
            pipeline = engine_home / 'trellis2' / 'pipelines' / 'trellis2_image_to_3d.py'
            license_file = engine_home / 'LICENSE'
            config = model_home / 'pipeline.json'
            if not entry.is_file() or not pipeline.is_file() or not license_file.is_file():
                raise RuntimeError('IMAGE_TO_MESH_TRELLIS2_SOURCE_REQUIRED')
            if 'MIT License' not in license_file.read_text(encoding='utf-8'):
                raise RuntimeError('IMAGE_TO_MESH_TRELLIS2_LICENSE_UNVERIFIED')
            if not config.is_file():
                raise RuntimeError('IMAGE_TO_MESH_TRELLIS2_OFFLINE_WEIGHTS_REQUIRED')
            # 모든 로컬 체크포인트를 스트림으로 해시해 승인된 정확한 모델 스냅샷만 실행한다.
            checkpoints = sorted(f for f in model_home.rglob('*') if f.is_file()
                                 and f.suffix.lower() in ('.safetensors', '.bin', '.ckpt', '.pt'))
            if not checkpoints or len(checkpoints) > 96:
                raise RuntimeError('IMAGE_TO_MESH_TRELLIS2_WEIGHTS_INCOMPLETE')
            expected_source = os.environ.get('VIBE_TRELLIS2_EXPECTED_SOURCE_SHA256', '').lower()
            expected_weights = os.environ.get('VIBE_TRELLIS2_EXPECTED_WEIGHTS_SHA256', '').lower()
            for pin in (expected_source, expected_weights):
                if len(pin) != 64 or any(char not in '0123456789abcdef' for char in pin):
                    raise RuntimeError('IMAGE_TO_MESH_TRELLIS2_PIN_REQUIRED')
            source_file_hash = hashlib.sha256(entry.read_bytes()).hexdigest()
            if source_file_hash != expected_source:
                raise RuntimeError('IMAGE_TO_MESH_TRELLIS2_SOURCE_HASH_MISMATCH')
            manifest = hashlib.sha256()
            for checkpoint in checkpoints:
                manifest.update(checkpoint.relative_to(model_home).as_posix().encode('utf-8') + b'\0')
                with checkpoint.open('rb') as stream:
                    for chunk in iter(lambda: stream.read(8 * 1024 * 1024), b''):
                        manifest.update(chunk)
            weights_sha = manifest.hexdigest()
            if weights_sha != expected_weights:
                raise RuntimeError('IMAGE_TO_MESH_TRELLIS2_WEIGHTS_HASH_MISMATCH')
            # 외부 서비스를 호출하지 않고 공개된 TRELLIS.2 원본 파이프라인을 그대로 실행한다.
            inference = """
import sys, torch
from PIL import Image
import o_voxel
from trellis2.pipelines import Trellis2ImageTo3DPipeline
if not torch.cuda.is_available():
    raise RuntimeError('TRELLIS2_NVIDIA_CUDA_GPU_REQUIRED')
if torch.cuda.get_device_properties(0).total_memory < 24 * 1024 ** 3:
    raise RuntimeError('TRELLIS2_24G_GPU_REQUIRED')
pipeline = Trellis2ImageTo3DPipeline.from_pretrained(sys.argv[1])
pipeline.cuda()
mesh = pipeline.run(Image.open(sys.argv[2]).convert('RGBA'))[0]
mesh.simplify(16777216)
glb = o_voxel.postprocess.to_glb(
    vertices=mesh.vertices, faces=mesh.faces, attr_volume=mesh.attrs,
    coords=mesh.coords, attr_layout=mesh.layout, voxel_size=mesh.voxel_size,
    aabb=[[-0.5,-0.5,-0.5],[0.5,0.5,0.5]],
    decimation_target=180000, texture_size=2048, remesh=True,
    remesh_band=1, remesh_project=0, verbose=False)
glb.export(sys.argv[3], extension_webp=False)
"""
            cmd = [os.environ.get('VIBE_TRELLIS2_PYTHON', 'python3'), '-c',
                   inference, str(model_home), str(source), str(result_mesh)]
            offline_environment['PYTHONPATH'] = str(engine_home) + os.pathsep + offline_environment.get('PYTHONPATH', '')
            error_marker = 'IMAGE_TO_MESH_TRELLIS2_INFERENCE_FAILED'
            chosen_model = 'microsoft/TRELLIS.2-4B'
            module_source = 'https://github.com/microsoft/TRELLIS.2'
        else:
            engine_var = os.environ.get('VIBE_TRIPOSR_HOME')
            model_var = os.environ.get('VIBE_TRIPOSR_MODEL_DIR')
            if not engine_var or not model_var:
                raise RuntimeError('IMAGE_TO_MESH_TRIPOSR_LOCAL_INSTALL_REQUIRED')
            engine_home = Path(engine_var).expanduser().resolve()
            model_home = Path(model_var).expanduser().resolve()
            entry = engine_home / 'run.py'
            engine_source = engine_home / 'tsr' / 'system.py'
            license_file = engine_home / 'LICENSE'
            config = model_home / 'config.yaml'
            weights = model_home / 'model.ckpt'
            if not entry.is_file() or not engine_source.is_file() or not license_file.is_file():
                raise RuntimeError('IMAGE_TO_MESH_TRIPOSR_ENGINE_NOT_INSTALLED')
            if 'MIT License' not in license_file.read_text(encoding='utf-8'):
                raise RuntimeError('IMAGE_TO_MESH_ENGINE_LICENSE_UNVERIFIED')
            if not config.is_file() or not weights.is_file():
                raise RuntimeError('IMAGE_TO_MESH_TRIPOSR_LOCAL_WEIGHTS_REQUIRED')
            expected_source = os.environ.get('VIBE_TRIPOSR_EXPECTED_SOURCE_SHA256', '').lower()
            expected_weights = os.environ.get('VIBE_TRIPOSR_EXPECTED_WEIGHTS_SHA256', '').lower()
            for pin in (expected_source, expected_weights):
                if len(pin) != 64 or any(char not in '0123456789abcdef' for char in pin):
                    raise RuntimeError('IMAGE_TO_MESH_PINNED_SOURCE_AND_WEIGHTS_REQUIRED')
            source_file_hash = hashlib.sha256(entry.read_bytes()).hexdigest()
            if source_file_hash != expected_source:
                raise RuntimeError('IMAGE_TO_MESH_ENGINE_SOURCE_HASH_MISMATCH')
            with weights.open('rb') as stream:
                weights_sha = hashlib.file_digest(stream, 'sha256').hexdigest()
            if weights_sha != expected_weights:
                raise RuntimeError('IMAGE_TO_MESH_MODEL_WEIGHTS_HASH_MISMATCH')
            output_dir = Path(temporary) / 'triposr'
            cmd = [os.environ.get('VIBE_TRIPOSR_PYTHON', 'python3'), str(entry),
                   str(source), '--output-dir', str(output_dir), '--model-save-format', 'glb',
                   '--mc-resolution', '256', '--pretrained-model-name-or-path', str(model_home)]
            error_marker = 'IMAGE_TO_MESH_TRIPOSR_INFERENCE_FAILED'
            chosen_model = 'stabilityai/TripoSR'
            module_source = 'https://github.com/VAST-AI-Research/TripoSR'
        try:
            subprocess.run(cmd, cwd=str(engine_home), env=offline_environment, check=True,
                           stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, timeout=480)
        except (OSError, subprocess.CalledProcessError, subprocess.TimeoutExpired) as exc:
            raise RuntimeError(error_marker) from exc
        if not trellis_requested:
            result_mesh = output_dir / '0' / 'mesh.glb'
        if not result_mesh.is_file() or result_mesh.stat().st_size <= 1024:
            raise RuntimeError('IMAGE_TO_MESH_GENERATED_GLB_MISSING')
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(result_mesh))
        imported = [obj for obj in bpy.data.objects if obj not in before and obj.type == 'MESH']
        triangles = sum(sum(len(face.vertices) - 2 for face in obj.data.polygons) for obj in imported)
        if not imported or triangles < 8 or triangles > 450000:
            raise RuntimeError('IMAGE_TO_MESH_GENERATED_GEOMETRY_INVALID')
        for obj in imported:
            if not obj.data.materials:
                obj.data.materials.append(MID)
            ASSET_OBJECTS.append(obj)

    IMAGE_PROVENANCE = {
        'engine': model_engine,
        'engineLicense': model_license,
        'engineSource': module_source,
        'engineSourceSha256': source_file_hash,
        'model': chosen_model,
        'modelWeightSha256': weights_sha,
        'offlineInference': True,
        'modelTier': 'HIGH_FIDELITY' if trellis_requested else 'BASELINE',
        'inputPath': ARGS.source_image,
        'inputSha256': hashlib.sha256(source.read_bytes()).hexdigest(),
        'sourceLicense': source_license,
        'sourceCredit': ARGS.source_credit.strip() or None,
        'generatedGeometry': True,
        'rigged': False,
        'originalImageImmutable': True,
        'runtimeVerified': False,
    }

# 메인: 블렌더 오픈소스 패턴을 사용해 실제 입체 의류 패널과 소매를 제작한다.
# 메인: MPFB2의 CC0 인체 베이스와 실제 아마추어 리그를 사용한다. 애드온이 없으면 실패한다.
def human_asset():
    global MODULE_PROVENANCE
    addon_home=os.environ.get('VIBE_MPFB_HOME','')
    home=Path(addon_home).expanduser().resolve() if addon_home else None
    if home is None or not (home/'src'/'mpfb'/'__init__.py').is_file():
        raise RuntimeError('HUMAN_MPFB_ADDON_NOT_INSTALLED')
    code_file=home/'LICENSE.CODE.md'
    assets_file=home/'LICENSE.ASSETS.md'
    if not code_file.is_file() or not assets_file.is_file():
        raise RuntimeError('HUMAN_MPFB_LICENSE_FILES_REQUIRED')
    if 'gnu general public license' not in code_file.read_text(encoding='utf-8',errors='replace').lower() or 'cc0' not in assets_file.read_text(encoding='utf-8',errors='replace').lower():
        raise RuntimeError('HUMAN_MPFB_SOURCE_LICENSE_UNVERIFIED')
    if str(home/'src') not in sys.path:sys.path.insert(0,str(home/'src'))
    try:
        from mpfb.services.humanservice import HumanService
        body=HumanService.create_human(scale=.1,feet_on_ground=True)
        rig=HumanService.add_builtin_rig(body,'game_engine')
    except Exception as exc:
        raise RuntimeError('HUMAN_MPFB_REAL_MODEL_AND_RIG_FAILED') from exc
    if not body or body.type!='MESH' or not rig or rig.type!='ARMATURE':
        raise RuntimeError('HUMAN_MPFB_ARMATURE_REQUIRED')
    if not any(mod.type=='ARMATURE' for mod in body.modifiers):
        raise RuntimeError('HUMAN_MPFB_WEIGHT_BINDING_REQUIRED')
    body.name='VibeHumanBody'
    rig.name='VibeHumanRig'
    if not body.data.materials:body.data.materials.append(BASE)
    ASSET_OBJECTS.append(body)
    ASSET_ARMATURES.append(rig)
    human_motion(rig)
    MODULE_PROVENANCE={'kind':'human','source':OPEN_SOURCE_MODULES['human'],
        'method':'MPFB2_CC0_BASE_MESH_AND_GAME_RIG_WITH_BONE_ANIMATION',
        'generatedGeometry':True,'hasRig':True,'clinicalUseApproved':False,'runtimeVerified':False}


# 헬퍼: 인체 스킨 뼈에 직접 시각적 기본 모션 키를 기록한다. 게임 판정·체력·저장과 무관하다.
def human_motion(rig):
    bones=list(rig.pose.bones)
    if len(bones)<10:raise RuntimeError('HUMAN_RIG_BONE_COUNT_INVALID')
    groups={
        'arm':[b for b in bones if any(v in b.name.lower() for v in ('arm','shoulder'))],
        'leg':[b for b in bones if any(v in b.name.lower() for v in ('thigh','leg','calf'))],
        'spine':[b for b in bones if any(v in b.name.lower() for v in ('spine','chest','torso'))],
        'head':[b for b in bones if any(v in b.name.lower() for v in ('head','neck'))],
    }
    movers=groups['arm'][:2]+groups['leg'][:2]+groups['spine'][:1]+groups['head'][:1]
    if not movers:raise RuntimeError('HUMAN_RIG_ANIMATABLE_BONES_REQUIRED')
    scene=bpy.context.scene
    clips={'IDLE':(.028,0,.025),'WALK':(.26,.48,.06),'ATTACK':(.48,.07,.18),
           'HIT':(-.20,.04,.17),'DEATH':(.38,.26,.42)}
    rig.animation_data_create()
    for clip,axes in clips.items():
        rig.animation_data.action=None
        action=bpy.data.actions.new(clip)
        rig.animation_data.action=action
        for frame,sign in ((1,-1),(13,1),(25,-1)):
            scene.frame_set(frame)
            for idx,bone in enumerate(movers):
                bone.rotation_mode='XYZ'
                direction=sign*(1 if idx%2==0 else -1)
                value=axes[0] if bone in groups['arm'] else axes[1] if bone in groups['leg'] else axes[2]
                bone.rotation_euler=(value*direction,value*.28,0)
                bone.keyframe_insert(data_path='rotation_euler',frame=frame,group=bone.name)
        track=rig.animation_data.nla_tracks.new()
        track.name=clip
        track.strips.new(clip,1,action)
    rig.animation_data.action=None
    scene.frame_set(1)


def clothing_asset():
    global MODULE_PROVENANCE
    # [재봉 패턴] 기준 치수 또는 호출자가 명시한 치수로 연속된 몸통/소매 표면을 만든다.
    # 실측 인체 연결과 공식 케이지/스킨은 후속 기존 피팅 책임에서 검증한다.
    reference={'torsoHeight':1.66,'chestWidth':1.16,'waistWidth':.92,
        'hipWidth':1.12,'chestDepth':.72,'waistDepth':.64,'hipDepth':.74,
        'neckWidth':.55,'neckDepth':.39,'sleeveLength':.55,
        'upperArmDiameter':.37,'cuffDiameter':.27,'ease':.045,'fabricThickness':.012}
    if ARGS.garment_measurements_json and 'garmentMeasurements' in STYLE:
        raise RuntimeError('GARMENT_MEASUREMENTS_AMBIGUOUS')
    supplied=json.loads(ARGS.garment_measurements_json) if ARGS.garment_measurements_json else STYLE.get('garmentMeasurements')
    pattern=ARGS.garment_pattern; fabric=ARGS.garment_fabric; tailoring=ARGS.garment_trim
    if pattern in ('COAT','CAPE','TROUSERS') and tailoring!='NONE':
        raise RuntimeError('GARMENT_PATTERN_TRIM_NOT_SUPPORTED')
    if supplied is not None and (not isinstance(supplied,dict) or set(supplied)!=set(reference)):
        raise RuntimeError('GARMENT_MEASUREMENTS_COMPLETE_REQUIRED')
    dims=reference if supplied is None else dict(supplied)
    if any(type(v) not in (float,int) or not math.isfinite(v) or v<=0 for v in dims.values()):
        raise RuntimeError('GARMENT_MEASUREMENTS_INVALID')
    h=dims['torsoHeight']; ease=dims['ease']; thickness=dims['fabricThickness']
    if not .05<=h<=5 or not all(.08*h<=dims[k]<=1.2*h for k in
        ('chestWidth','waistWidth','hipWidth','chestDepth','waistDepth','hipDepth',
         'neckWidth','neckDepth','sleeveLength','upperArmDiameter','cuffDiameter')):
        raise RuntimeError('GARMENT_MEASUREMENT_PROPORTION_INVALID')
    if (dims['neckWidth']>=dims['chestWidth'] or dims['neckDepth']>=dims['chestDepth']
        or dims['upperArmDiameter']>=min(dims['chestDepth'],h*.42)
        or dims['cuffDiameter']>dims['upperArmDiameter']*1.2
        or ease>.1*h or thickness>min(ease*.6,h*.025)):
        raise RuntimeError('GARMENT_SEAM_PROPORTION_INVALID')
    verts=[];faces=[];trim=[];weights={};sleeve_axes={};face_uv=[]
    # Smooth cubic transition, with at most three nonzero weights at a seam.
    def ease_weight(t):
        t=max(0.,min(1.,t));return t*t*(3.-2.*t)
    segments=24
    hip=(dims['hipWidth']/2+ease,dims['hipDepth']/2+ease)
    waist=(dims['waistWidth']/2+ease,dims['waistDepth']/2+ease)
    chest=(dims['chestWidth']/2+ease,dims['chestDepth']/2+ease)
    neck=(dims['neckWidth']/2+ease*.4,dims['neckDepth']/2+ease*.4)
    sections=[(0.,hip),(.045,hip),(.20,hip),(.39,waist),(.55,waist),
        (.69,chest),(.80,chest),(.91,chest),(1.,neck)]
    # Keep the shoulder openings and rig frame identical; extend and flare only the hem.
    extension,flare={'SHIRT':(0.,0.),'TUNIC':(.18,.08),'FLARED_TUNIC':(.30,.28),
        'COAT':(.42,.15),'CAPE':(.30,.24),'TROUSERS':(0.,0.)}[pattern]
    fold_strength={'DEFAULT':.025,'LINEN':.018,'WOOL':.032,'SILK':.014,'LEATHER':.009}[fabric]
    # [패턴별 실제 구조] 상의와 외투는 기존 소매 봉제 구조, 망토와 바지는
    # 각각 별도 표면 위상을 사용하되 재질·두께·스킨·내보내기는 같은 흐름을 사용한다.
    leg_axes={}
    if pattern=='CAPE':
        # Open-front back/shoulder panel: no sealed torso or fake sleeves.
        cols=25
        cape_rows=[(-.30,1.24,1.15),(-.24,1.23,1.15),(.04,1.20,1.12),(.38,1.15,1.08),
            (.66,1.10,1.04),(.84,1.06,1.02),(.94,.88,.84),(1.,0.,0.)]
        for z,rx,ry in cape_rows:
            for i in range(cols):
                angle=-.12*math.pi+1.24*math.pi*i/(cols-1)
                xrad=chest[0]*rx if z<1. else neck[0]
                yrad=chest[1]*ry if z<1. else neck[1]
                pleat=1+fold_strength*1.8*(1-ease_weight((z+.3)/1.3))*math.cos(angle*9)
                weights[len(verts)]={'UpperTorso':.75+.25*ease_weight((z+.3)/1.3),
                    'LowerTorso':.25*(1-ease_weight((z+.3)/1.3))}
                verts.append((xrad*pleat*math.cos(angle),yrad*pleat*math.sin(angle),z*h))
        for row in range(len(cape_rows)-1):
            for i in range(cols-1):
                if row in (0,len(cape_rows)-2) or i in (0,cols-2):trim.append(len(faces))
                faces.append((row*cols+i,row*cols+i+1,(row+1)*cols+i+1,(row+1)*cols+i))
                u0=i/(cols-1)*8;u1=(i+1)/(cols-1)*8
                v0=cape_rows[row][0]*8;v1=cape_rows[row+1][0]*8
                face_uv.append(((u0,v0),(u1,v0),(u1,v1),(u0,v1)))
    elif pattern=='TROUSERS':
        # One waistband/seat, shared crotch seam, two independently moving legs.
        # Leg dimensions are derived reference proportions until real leg measurements
        # are supplied by the existing official-body measurement lane.
        leg_length=h*1.05
        def leg_join(previous,ring,u_scale,prev_z,next_z):
            n=len(previous)
            for i in range(n):
                j=(i+1)%n
                faces.append((previous[i],ring[i],ring[j],previous[j]))
                u0=i/n*u_scale;u1=(i+1)/n*u_scale
                face_uv.append(((u0,prev_z/h*8),(u0,next_z/h*8),(u1,next_z/h*8),(u1,prev_z/h*8)))
        previous=None;last_z=0.
        for fraction,rx,ry in ((1.28,waist[0],waist[1]),(1.24,waist[0],waist[1]),
                (1.13,hip[0],hip[1]),(1.,hip[0],hip[1])):
            ring=[];z=leg_length+(fraction-1.)*h
            for i in range(segments):
                angle=i*math.tau/segments;ring.append(len(verts))
                x=rx*math.cos(angle);y=ry*math.sin(angle)
                side='Left' if x>=0 else 'Right'
                leg_weight=.40*(1-ease_weight((fraction-1.)/.24))*abs(math.cos(angle))
                weights[len(verts)]={'LowerTorso':1-leg_weight,side+'UpperLeg':leg_weight}
                verts.append((x,y,z))
            if previous is not None:
                if fraction==1.24:trim.extend(range(len(faces),len(faces)+segments))
                leg_join(previous,ring,8.,last_z,z)
            previous=ring;last_z=z
        seat=previous;center=len(verts)
        verts.append((0.,0.,leg_length+.025*h))
        weights[center]={'LowerTorso':.60,'LeftUpperLeg':.20,'RightUpperLeg':.20}
        for sign,side,arc in ((1,'Left',range(18,31)),(-1,'Right',range(6,19))):
            seam=[seat[i%segments] for i in arc]+[center]
            cx=sign*hip[0]*.52
            upper=side+'UpperLeg';lower=side+'LowerLeg'
            leg_axes[side]=((cx,0.,leg_length),(cx,0.,leg_length*.52),(cx,0.,0.))
            angles=[math.atan2(verts[i][1],verts[i][0]-cx) for i in seam]
            previous=seam;last_z=leg_length
            for t,scale in ((.10,.94),(.26,.85),(.40,.75),(.48,.73),(.56,.68),(.72,.62),(.90,.55),(1.,.52)):
                ring=[];z=leg_length*(1-t)
                for angle in angles:
                    knee=math.exp(-((t-.48)/.15)**2)
                    fold=1+fold_strength*(.5*math.sin(math.pi*t)*math.cos(angle*5)+.65*knee*math.cos(angle*2))
                    radius_x=hip[0]*.44*scale;radius_y=hip[1]*.82*scale
                    hip_weight=.32*(1-ease_weight(t/.25));knee_weight=ease_weight((t-.34)/.30)
                    weights[len(verts)]={'LowerTorso':hip_weight,upper:(1-hip_weight)*(1-knee_weight),
                        lower:(1-hip_weight)*knee_weight}
                    ring.append(len(verts))
                    verts.append((cx+radius_x*fold*math.cos(angle),radius_y*fold*math.sin(angle),z))
                if t==1.:trim.extend(range(len(faces),len(faces)+len(ring)))
                leg_join(previous,ring,4.,last_z,z)
                previous=ring;last_z=z
    else:
        for z,(rx,ry) in sections:
            drape=1-ease_weight(z/.39)
            for i in range(segments):
                angle=i*math.tau/segments
                # Hem and neckline keep clean seams; restrained folds follow the vertical cloth.
                # A woven/stitched garment uses bounded relief rather than intersecting seam objects.
                seam_relief=0. if fabric=='DEFAULT' else .004*math.sin(math.pi*z)**2*math.cos(angle*2)**12
                fold=1+fold_strength*math.sin(math.pi*z)**2*math.cos(angle*7)+seam_relief
                upper=ease_weight((z-.30)/.40)
                weights[len(verts)]={'LowerTorso':1-upper,'UpperTorso':upper}
                verts.append((rx*(1+flare*drape)*fold*math.cos(angle),ry*(1+flare*drape)*fold*math.sin(angle),h*(z-extension*drape)))
        # Shoulder openings remove exact torso quads. Their oriented boundaries become
        # sleeve seam vertices; no overlapping cylinders, disconnected cuff or collar.
        holes={1:[], -1:[]}
        for row in range(len(sections)-1):
            for i in range(segments):
                nxt=(i+1)%segments
                f=(row*segments+i,row*segments+nxt,(row+1)*segments+nxt,(row+1)*segments+i)
                side=1 if i in (22,23,0,1) else -1 if i in (10,11,12,13) else 0
                if pattern=='COAT' and i in (17,18):continue
                if row in (5,6) and side:holes[side].append(f)
                else:
                    if row in (0,len(sections)-2) or (pattern=='COAT' and i in (16,19)):trim.append(len(faces))
                    faces.append(f)
                    # Cylindrical sewing panel: unwrap the last face across the
                    # seam with an independent loop coordinate, not a stretched 0..1 jump.
                    u0=i/segments;u1=(i+1)/segments
                    v0=verts[f[0]][2]/h;v1=verts[f[3]][2]/h
                    # One repeat per approximately 1/8 torso height; keep equal scale on both axes.
                    circum=math.tau*(chest[0]+chest[1])*.5/h*8
                    face_uv.append(((u0*circum,v0*8),(u1*circum,v0*8),
                        (u1*circum,v1*8),(u0*circum,v1*8)))
        for side,removed in holes.items():
            boundary={}
            for f in removed:
                for i,v in enumerate(f):
                    edge=(v,f[(i+1)%len(f)])
                    if edge[::-1] in boundary:del boundary[edge[::-1]]
                    else:boundary[edge]=True
            next_vertex=dict(boundary)
            first=min(next_vertex);seam=[first]
            while next_vertex[seam[-1]]!=first:
                seam.append(next_vertex[seam[-1]])
                if len(seam)>len(boundary):raise RuntimeError('GARMENT_SEAM_LOOP_INVALID')
            if len(seam)!=len(boundary):raise RuntimeError('GARMENT_SEAM_LOOP_INVALID')
            n=len(seam)
            cy=sum(verts[i][1] for i in seam)/n
            cz=sum(verts[i][2] for i in seam)/n
            root=max(side*verts[i][0] for i in seam)
            angles=[math.atan2(verts[i][2]-cz,verts[i][1]-cy) for i in seam]
            previous=seam
            length=dims['sleeveLength']
            arm='Left' if side>0 else 'Right'
            upper_arm=arm+'UpperArm';lower_arm=arm+'LowerArm'
            sleeve_axes[arm]=((side*root,cy,cz),(side*(root+length*.52),cy,cz-length*.18*.52),
                (side*(root+length),cy,cz-length*.18))
            # Shared shoulder vertices blend with the torso; do not infer limb
            # membership from object names or move the opposite sleeve.
            for idx in seam:
                weights[idx]={k:w*.55 for k,w in weights[idx].items()}
                weights[idx][upper_arm]=.45
            prior_t=0.
            for t in (.12,.28,.40,.48,.56,.65,.78,.91,1.):
                radius=((1-t)*dims['upperArmDiameter']+t*dims['cuffDiameter'])/2+ease*.65
                ring=[]
                for angle in angles:
                    # Local compression folds at the elbow, tension fading toward the wrist.
                    elbow=math.exp(-((t-.52)/.17)**2)
                    bend_relief=0. if fabric=='DEFAULT' else fold_strength*.42*elbow*math.cos(angle*2+.4)*math.sin(t*math.tau*4)
                    fold=1+fold_strength*math.sin(math.pi*t)*math.cos(angle*5)+bend_relief
                    ring.append(len(verts))
                    torso=.45*(1-ease_weight(t/.28))
                    lower=ease_weight((t-.36)/.32)
                    weights[len(verts)]={'UpperTorso':torso,upper_arm:(1-torso)*(1-lower),lower_arm:(1-torso)*lower}
                    verts.append((side*(root+length*t),cy+radius*fold*math.cos(angle),
                        cz-length*.18*t+radius*fold*math.sin(angle)))
                for i in range(n):
                    j=(i+1)%n
                    if t==1.:trim.append(len(faces))
                    faces.append((previous[i],previous[j],ring[j],ring[i]))
                    circum=math.pi*(dims['upperArmDiameter']+ease*1.3)/h*8
                    v0=prior_t*length/h*8;v1=t*length/h*8
                    u0=i/n*circum;u1=(i+1)/n*circum
                    face_uv.append(((u0,v0),(u1,v0),(u1,v1),(u0,v1)))
                previous=ring;prior_t=t
    # Remove unused interior opening vertices; preserve shared sewing edges.
    used=sorted({i for f in faces for i in f})
    remap={v:i for i,v in enumerate(used)}
    mesh=bpy.data.meshes.new('ClothingPatternMesh')
    mesh.from_pydata([verts[i] for i in used],[],[tuple(remap[i] for i in f) for f in faces])
    mesh.update()
    obj=bpy.data.objects.new('TailoredGarment',mesh)
    SCENE.collection.objects.link(obj)
    # Dedicated fabric material preserves the existing palette without altering shared materials.
    cloth=MID
    if fabric!='DEFAULT':
        cloth=MID.copy();cloth.name='GarmentFabric_'+fabric
        roughness={'LINEN':.82,'WOOL':.90,'SILK':.36,'LEATHER':.57}[fabric]
        cloth.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value=roughness
        bsdf=cloth.node_tree.nodes.get('Principled BSDF')
        bsdf.inputs['Metallic'].default_value=0.
        # [직물 결] Exportable, periodic procedural texels in actual glTF
        # base-color / tangent normal / roughness channels. No external images.
        size=128 if LOW_POLY else 256
        from array import array
        height=array('f');colors=array('f');rough=array('f');normals=array('f')
        frequency={'LINEN':8,'WOOL':6,'SILK':10,'LEATHER':5}[fabric]
        base=tuple(cloth.diffuse_color[:3])
        for iy in range(size):
            for ix in range(size):
                u=(ix+.5)/size;v=(iy+.5)/size
                x=u*frequency;y=v*frequency
                warp=math.sin(x*math.tau);weft=math.sin(y*math.tau)
                if fabric=='LINEN':
                    grain=.55*warp**2+.45*weft**2+.14*warp*weft
                elif fabric=='WOOL':
                    grain=.34*warp**2+.30*weft**2+.36*math.sin((x+y)*math.tau*.5)**2
                elif fabric=='SILK':
                    grain=.76*warp**2+.24*math.sin((y+x*.5)*math.tau)**2
                else:
                    grain=.5+.24*math.sin((x+.25*math.sin(y*math.tau))*math.tau)*math.sin(y*math.tau)+.12*math.cos((x-y)*math.tau)
                height.append(grain)
                contrast={'LINEN':.10,'WOOL':.13,'SILK':.055,'LEATHER':.085}[fabric]
                # Convert the palette's linear RGB into an sRGB image buffer.
                for c in base:
                    value=max(0.,min(1.,c*(1+contrast*(grain-.5))))
                    colors.append(12.92*value if value<=.0031308 else 1.055*value**(1/2.4)-.055)
                colors.append(1.)
                value=max(0.,min(1.,roughness+(grain-.5)*.10))
                # glTF roughness is green; zero metalness in blue.
                rough.extend((1.,value,0.,1.))
        gain={'LINEN':.70,'WOOL':1.05,'SILK':.35,'LEATHER':.55}[fabric]
        for iy in range(size):
            for ix in range(size):
                dx=(height[iy*size+(ix+1)%size]-height[iy*size+(ix-1)%size])*gain
                dy=(height[((iy+1)%size)*size+ix]-height[((iy-1)%size)*size+ix])*gain
                length=math.sqrt(1.+dx*dx+dy*dy)
                normals.extend((.5-.5*dx/length,.5-.5*dy/length,.5+.5/length,1.))
        nodes=cloth.node_tree.nodes;links=cloth.node_tree.links
        for name,pixels,space in (('Color',colors,'sRGB'),('Normal',normals,'Non-Color'),('Roughness',rough,'Non-Color')):
            image=bpy.data.images.new('Garment_'+fabric+'_'+name,width=size,height=size,alpha=False)
            image.colorspace_settings.name=space
            image.pixels.foreach_set(pixels);image.update();image.pack()
            node=nodes.new('ShaderNodeTexImage');node.image=image;node.extension='REPEAT'
            if name=='Color':
                links.new(node.outputs['Color'],bsdf.inputs['Base Color'])
            elif name=='Normal':
                normal=nodes.new('ShaderNodeNormalMap');normal.space='TANGENT'
                links.new(node.outputs['Color'],normal.inputs['Color'])
                links.new(normal.outputs['Normal'],bsdf.inputs['Normal'])
            else:
                channel=nodes.new('ShaderNodeSeparateColor');channel.mode='RGB'
                links.new(node.outputs['Color'],channel.inputs['Color'])
                links.new(channel.outputs['Green'],bsdf.inputs['Roughness'])
        # Face-loop UVs preserve thread direction through the torso and sleeves.
        uv=mesh.uv_layers.new(name='GarmentSewingUV')
        for poly,coords in zip(mesh.polygons,face_uv):
            for loop_idx,coord in zip(poly.loop_indices,coords):
                uv.data[loop_idx].uv=coord
    finish(obj,cloth,0)
    mesh.materials.append(ACCENT)
    for i in trim:mesh.polygons[i].material_index=1
    for poly in mesh.polygons:poly.use_smooth=not LOW_POLY
    # [관절 변형] 연결된 재봉 메시의 정점 가중치를 먼저 기록한다.
    # 두께 생성 시 원본과 안쪽 면이 동일한 가중치를 물려받도록 한 뒤
    # 기존 스킨 GLB 경로에 전달한다. 공식 인체 리그가 아닌 제작용 기준 리그다.
    limb_names=tuple(side+part for side in sleeve_axes for part in ('UpperArm','LowerArm'))+tuple(side+part for side in leg_axes for part in ('UpperLeg','LowerLeg'))
    groups={name:obj.vertex_groups.new(name=name) for name in ('LowerTorso','UpperTorso',*limb_names)}
    for old_idx,new_idx in remap.items():
        valid={k:w for k,w in weights[old_idx].items() if w>1e-8}
        total=sum(valid.values())
        for name,w in valid.items():groups[name].add([new_idx],w/total,'REPLACE')
    thick=obj.modifiers.new('GarmentFabricThickness','SOLIDIFY')
    thick.thickness=thickness
    thick.offset=-1.
    bpy.ops.object.select_all(action='DESELECT');obj.select_set(True)
    bpy.context.view_layer.objects.active=obj
    bpy.ops.object.modifier_apply(modifier=thick.name)
    rig_data=bpy.data.armatures.new('GarmentPatternRestBones')
    rig=bpy.data.objects.new('GarmentPatternRestRig',rig_data)
    SCENE.collection.objects.link(rig)
    bpy.ops.object.select_all(action='DESELECT');rig.select_set(True)
    bpy.context.view_layer.objects.active=rig
    bpy.ops.object.mode_set(mode='EDIT')
    bones=rig_data.edit_bones
    pelvis_z=leg_length if pattern=='TROUSERS' else 0.
    pelvis=bones.new('LowerTorso');pelvis.head=(0,0,pelvis_z);pelvis.tail=(0,0,pelvis_z+.40*h)
    torso=bones.new('UpperTorso');torso.head=pelvis.tail;torso.tail=(0,0,pelvis_z+.91*h)
    torso.parent=pelvis;torso.use_connect=True
    for side,(shoulder,elbow,wrist) in sleeve_axes.items():
        upper=bones.new(side+'UpperArm');upper.head=shoulder;upper.tail=elbow;upper.parent=torso
        lower=bones.new(side+'LowerArm');lower.head=elbow;lower.tail=wrist;lower.parent=upper;lower.use_connect=True
    for side,(hip_joint,knee,ankle) in leg_axes.items():
        upper=bones.new(side+'UpperLeg');upper.head=hip_joint;upper.tail=knee;upper.parent=pelvis
        lower=bones.new(side+'LowerLeg');lower.head=knee;lower.tail=ankle;lower.parent=upper;lower.use_connect=True
    bpy.ops.object.mode_set(mode='OBJECT')
    # No invented body fitting result: this is the garment's own rest skeleton.
    obj.parent=rig
    deform=obj.modifiers.new('GarmentJointDeformation','ARMATURE')
    deform.object=rig;deform.use_deform_preserve_volume=True
    ASSET_ARMATURES.append(rig)
    # [재봉 장식] 기존 몸통 정점에서 위치와 스킨을 함께 보간한다.
    # 의상 외부에 부착된 별도 재질의 실제 메시이며, 기존 기본형은 유지한다.
    detail_triangles=0;button_count=0;stitch_count=0
    if tailoring!='NONE':
        dv=[];df=[];dm=[];dw=[]
        detail_materials=[MID,ACCENT,DARK,METAL]
        def add_vertex(pos,w):
            idx=len(dv);dv.append(tuple(pos));dw.append(w);return idx
        def add_face(indices,material_index):
            df.append(tuple(indices));dm.append(material_index)
        def surface(z,angle,offset=0.):
            row=next(i for i in range(len(sections)-1) if z<=sections[i+1][0]+1e-9)
            t=(z-sections[row][0])/(sections[row+1][0]-sections[row][0])
            t=max(0.,min(1.,t))
            a=(angle%math.tau)*segments/math.tau
            i=int(a)%segments;u=a-int(a);j=(i+1)%segments
            samples=((row*segments+i,(1-t)*(1-u)),(row*segments+j,(1-t)*u),
                ((row+1)*segments+i,t*(1-u)),((row+1)*segments+j,t*u))
            point=Vector((0.,0.,0.));w={}
            for idx,factor in samples:
                point+=Vector(verts[idx])*factor
                for key,value in weights[idx].items():w[key]=w.get(key,0.)+value*factor
            outward=Vector((point.x,point.y,0.)).normalized()
            return point+outward*offset,w
        def panel(levels,angles,offset,depth,material_index,closed=False):
            # Thin closed seam/band patch follows the original cloth, including
            # the hem flare. Intermediate levels include existing ring breaks.
            start=len(dv);cols=len(angles);rows=len(levels);count=cols*rows
            for layer in (offset,offset-depth):
                for z in levels:
                    for angle in angles:
                        point,w=surface(z,angle,layer);add_vertex(point,w)
            edges={}
            for row in range(rows-1):
                for i in range(cols if closed else cols-1):
                    j=(i+1)%cols
                    f=(start+row*cols+i,start+row*cols+j,start+(row+1)*cols+j,start+(row+1)*cols+i)
                    add_face(f,material_index)
                    add_face(tuple(v+count for v in reversed(f)),material_index)
                    for k,v in enumerate(f):
                        edge=(v,f[(k+1)%4])
                        if edge[::-1] in edges:del edges[edge[::-1]]
                        else:edges[edge]=True
            for a,b in edges:add_face((b,a,a+count,b+count),material_index)
        def levels(lo,hi):
            return [lo,*[z for z,_ in sections if lo<z<hi],hi]
        lift=max(thickness*.6,h*.002)
        angles=[i*math.tau/segments for i in range(segments)]
        front=math.tau*.75
        # Neck facing is raised above the same neckline, not a floating torus.
        panel(levels(.955,1.),angles,lift*1.4,lift*1.8,1,True)
        placket_half=.065
        panel(levels(.26,.965),[front-placket_half,front,front+placket_half],lift,lift*1.3,0)
        # Double rows of short raised stitches follow the placket edges.
        for sign in (-1,1):
            a=front+sign*(placket_half-.012)
            for k in range(18):
                z=.285+k*.035
                panel(levels(z,z+.013),[a-.004,a+.004],lift*1.7,lift*.55,1)
                stitch_count+=1
        # Lathed rimmed buttons, front facing, with a recessed center.
        # The whole button shares the skin of its attachment so it cannot
        # stretch independently of the underlying placket.
        for z in (.33,.46,.59,.72,.85):
            point,w=surface(z,front,lift)
            radius=min(h*.018,waist[0]*.09)
            depth=radius*.46
            n=12;start=len(dv)
            for scale,advance in ((.75,0.),(1.,depth*.35),(1.,depth*.80),(.68,depth),(.60,depth*.65)):
                for i in range(n):
                    a=i*math.tau/n
                    add_vertex(point+Vector((radius*scale*math.cos(a),-advance,radius*scale*math.sin(a))),w)
            for row in range(4):
                for i in range(n):
                    j=(i+1)%n
                    add_face((start+row*n+i,start+row*n+j,start+(row+1)*n+j,start+(row+1)*n+i),3)
            add_face(tuple(start+i for i in reversed(range(n))),3)
            add_face(tuple(start+4*n+i for i in range(n)),3)
            button_count+=1
        if tailoring=='BELTED':
            panel(levels(.405,.465),angles,lift*2.0,lift*2.4,2,True)
            # Buckle frame follows the belt surface; it has an open center.
            for lo,hi,aa in ((.398,.411,[front-.115,front+.115]),(.459,.472,[front-.115,front+.115]),
                    (.411,.459,[front-.115,front-.09]),(.411,.459,[front+.09,front+.115])):
                panel(levels(lo,hi),aa,lift*3.2,lift*1.4,3)
        detail_mesh=bpy.data.meshes.new('GarmentTailoringMesh')
        detail_mesh.from_pydata(dv,[],df);detail_mesh.update()
        detail=bpy.data.objects.new('GarmentTailoring',detail_mesh);SCENE.collection.objects.link(detail)
        finish(detail,detail_materials[0],0)
        for mat in detail_materials[1:]:detail_mesh.materials.append(mat)
        for poly,index in zip(detail_mesh.polygons,dm):poly.material_index=index
        for name in groups:detail.vertex_groups.new(name=name)
        for idx,w in enumerate(dw):
            valid={k:v for k,v in w.items() if v>1e-8};total=sum(valid.values())
            for key,value in valid.items():detail.vertex_groups[key].add([idx],value/total,'REPLACE')
        detail.parent=rig
        binding=detail.modifiers.new('GarmentTailoringDeformation','ARMATURE')
        binding.object=rig;binding.use_deform_preserve_volume=True
        detail_triangles=sum(len(face)-2 for face in df)
    MODULE_PROVENANCE={'kind':'clothing','source':OPEN_SOURCE_MODULES['clothing'],
        'method':'BLENDER_MEASUREMENT_PATTERN_CONNECTED_SEAMS_SOLIDIFY',
        'generatedGeometry':True,'measurementOrigin':'REFERENCE_DIMENSIONS' if supplied is None else 'CALLER_DIMENSIONS_UNVERIFIED',
        'garmentMeasurements':dims,'connectedSleeves':bool(sleeve_axes),'hasRig':True,
        'connectedTrouserLegs':pattern=='TROUSERS','openFront':pattern in ('COAT','CAPE'),
        'legMeasurementOrigin':'TORSO_RELATIVE_REFERENCE_ONLY' if pattern=='TROUSERS' else None,
        'garmentPattern':pattern,'garmentFabric':fabric,'hemExtensionRatio':extension,
        'hemFlareRatio':flare,'fabricTreatment':'GEOMETRIC_FOLD_AND_ROUGHNESS_ONLY' if fabric=='DEFAULT' else 'PERIODIC_TEXTILE_COLOR_NORMAL_ROUGHNESS_AND_SEWING_UV',
        'fabricTextureResolution':0 if fabric=='DEFAULT' else size,
        'garmentTrim':tailoring,'tailoringTriangles':detail_triangles,'buttonCount':button_count,
        'stitchCount':stitch_count,'beltGenerated':tailoring=='BELTED','tailoringWearVerified':False,
        'rigKind':'GENERATED_GARMENT_REST_RIG_NOT_OFFICIAL_BODY','boneCount':len(groups),
        'weightMethod':'CONNECTED_CROTCH_AND_KNEE_SMOOTHSTEP' if leg_axes else 'TORSO_DRAPE_SMOOTHSTEP' if pattern=='CAPE' else 'CONNECTED_SEAM_AND_ELBOW_SMOOTHSTEP','officialBodyBindingVerified':False,
        'nativeWearVerified':False,'runtimeVerified':False}


# 메인: 블렌더 형상·베벨·재질을 활용한 파라메트릭 설계용 입체 메시.
# [헤어·수염] 두상/턱 기준 곡면과 방향성 모발 다발을 단일 메시로 제작한다.
def hair_asset():
    global MODULE_PROVENANCE
    spec=json.loads(ARGS.hair_spec_json)
    keys={'headWidth','headDepth','headHeight','style','color','density','length'}
    if not isinstance(spec,dict) or set(spec)!=keys:
        raise RuntimeError('HAIR_SPEC_INVALID')
    ranges={'headWidth':(.05,3.),'headDepth':(.05,3.),'headHeight':(.05,3.),
            'density':(.5,1.5),'length':(.1,2.)}
    for key,(minimum,maximum) in ranges.items():
        value=spec[key]
        if type(value) not in (int,float) or not math.isfinite(value) or not minimum<=value<=maximum:
            raise RuntimeError('HAIR_DIMENSION_INVALID:'+key)
    style=spec['style']
    palette={'BLACK':(.035,.025,.019),'BROWN':(.16,.078,.035),
             'CHESTNUT':(.27,.10,.045),'BLOND':(.48,.32,.14),'GRAY':(.38,.35,.31)}
    if style not in ('SHORT','LONG','WAVY','BEARD','MUSTACHE') or spec['color'] not in palette:
        raise RuntimeError('HAIR_STYLE_OR_COLOR_INVALID')
    rx,ry,rz=(spec[k]/2 for k in ('headWidth','headDepth','headHeight'))
    scale=min(rx,ry,rz)
    density=spec['density']; length=spec['length']
    facial=style in ('BEARD','MUSTACHE')
    verts=[]; faces=[]; face_uv=[]
    # Each closed swept lock has an independent root-to-tip UV strip. No alpha cards.
    def sweep(points,widths,depths,sides=6):
        base=len(verts); count=len(points); previous_normal=None
        for j,p in enumerate(points):
            direction=points[min(j+1,count-1)]-points[max(0,j-1)]
            if direction.length<1e-8 and j>0:
                direction=p-points[j-1]
            if direction.length<1e-8 and j+1<count:
                direction=points[j+1]-p
            if direction.length<1e-8:
                raise RuntimeError('HAIR_LOCK_DEGENERATE_PATH')
            tangent=direction.normalized()
            axis=Vector((p.x/(rx*rx),p.y/(ry*ry),p.z/(rz*rz)))
            normal=axis-tangent*axis.dot(tangent)
            # 머리 표면의 바깥 방향을 유지하되 끝단의 접선이 뒤집혀도
            # 인접 단면의 방향을 연속적으로 운반해 모발 메시가 꼬이지 않게 한다.
            transported=None if previous_normal is None else previous_normal-tangent*previous_normal.dot(tangent)
            if normal.length<1e-8:
                if transported is not None and transported.length>=1e-8:
                    normal=transported
                else:
                    axis=Vector((1,0,0)) if abs(tangent.x)<.9 else Vector((0,1,0))
                    normal=axis-tangent*axis.dot(tangent)
            normal.normalize()
            if transported is not None and transported.length>=1e-8:
                transported.normalize()
                if normal.dot(transported)<0:
                    normal=-normal
                normal=(normal*.55+transported*.45).normalized()
            previous_normal=normal.copy()
            lateral=tangent.cross(normal).normalized()
            for k in range(sides):
                a=2*math.pi*k/sides
                v=p+normal*(depths[j]*math.cos(a))+lateral*(widths[j]*math.sin(a))
                verts.append(tuple(v))
        for j in range(count-1):
            for k in range(sides):
                a=base+j*sides+k; b=base+j*sides+(k+1)%sides
                faces.append((a,b,b+sides,a+sides))
                face_uv.append(((k/sides,j/(count-1)),((k+1)/sides,j/(count-1)),
                                ((k+1)/sides,(j+1)/(count-1)),(k/sides,(j+1)/(count-1))))
        faces.append(tuple(base+k for k in reversed(range(sides))))
        faces.append(tuple(base+(count-1)*sides+k for k in range(sides)))
        capuv=tuple((.5+.45*math.cos(2*math.pi*k/sides),.5+.45*math.sin(2*math.pi*k/sides)) for k in range(sides))
        face_uv.extend((tuple(reversed(capuv)),capuv))
    def scalp(theta,phi,lift):
        return Vector(((rx+lift)*math.sin(theta)*math.sin(phi),
                       -(ry+lift)*math.sin(theta)*math.cos(phi),(rz+lift)*math.cos(theta)))
    # Front hairline remains above the brow; the back follows the nape.
    def edge(phi):
        return 1.00+.98*(1-math.cos(phi))/2
    if not facial:
        count=round(36*density)
        for i in range(count):
            phi=2*math.pi*i/count
            points=[]; widths=[]; depths=[]
            for j in range(11):
                t=j/10
                angle=phi+(.18 if style=='SHORT' else .12)*math.sin(math.pi*t)
                if style=='WAVY': angle+=.13*math.sin(t*math.pi*3+i*.39)*t
                limit=edge(phi)
                back=(1-math.cos(phi))/2
                hanging=back if style in ('LONG','WAVY') else 0.
                # 짧은 머리와 앞머리는 끝까지 두피를 따라 진행한다.
                # 긴 뒷머리만 두피를 벗어나며 부드럽게 아래로 이어진다.
                scalp_end=1.-.26*hanging
                progress=min(1.,t/scalp_end)
                theta=.10+(limit-.10)*progress
                drop=max(0.,(t-scalp_end)/(1.-scalp_end)) if scalp_end<1. else 0.
                drop=drop*drop*(3.-2.*drop)
                lift=scale*(.035+.10*math.sin(math.pi*t))
                p=scalp(theta,angle,lift)
                if style in ('LONG','WAVY'):
                    p.z-=rz*.80*length*drop*hanging
                    p.y+=ry*.15*drop*hanging
                else:
                    p+=p.normalized()*(scale*.045*length*math.sin(math.pi*t))
                points.append(p)
                # 타원형 두상의 실제 옆 방향 호 길이로 각 다발 너비를 계산.
                # 최소 반경 하나로 계산하면 넓거나 긴 두상에서 두피가 비친다.
                arc_radius=math.hypot((rx+lift)*math.cos(angle),(ry+lift)*math.sin(angle))
                w=max(.004,math.sin(theta))*math.pi*arc_radius/count
                widths.append(w*(1.55 if j<9 else 1.55*(1-.42*(j-8))))
                depths.append(scale*(.055+.035*math.sin(math.pi*t))*(1-.72*t))
            sweep(points,widths,depths)
        # Crown closure: short overlapping locks across the part without a full-head primitive.
        for i in range(8):
            phi=2*math.pi*i/8
            points=[scalp(.025+.38*j/6,phi+.22*j/6,scale*(.085+.025*math.sin(math.pi*j/6))) for j in range(7)]
            sweep(points,[scale*(.045+.04*math.sin(math.pi*j/6)) for j in range(7)],
                  [scale*(.055-.04*j/6) for j in range(7)])
    else:
        count=round((24 if style=='BEARD' else 18)*density)
        for i in range(count):
            u=-1+2*(i+.5)/count
            points=[]; widths=[]; depths=[]
            for j in range(9):
                t=j/8
                if style=='BEARD':
                    x=rx*u*(.82-.35*t)
                    z=-rz*(.30+.55*t+.40*length*t*(1-abs(u)*.65))
                    # Follow the front jaw, extending outward instead of through the skin.
                    y=-ry*math.sqrt(max(.03,1-(x/rx)**2-min(.97,abs(z/rz))**2))-scale*(.09+.22*t)
                else:
                    x=rx*u*(.27+.44*t)
                    z=-rz*(.16+.13*t*length+.08*abs(u))
                    y=-ry*math.sqrt(max(.03,1-(x/rx)**2-(z/rz)**2))-scale*(.055+.07*t)
                points.append(Vector((x,y,z)))
                widths.append(scale*(.09 if style=='BEARD' else .055)*(1-.80*t))
                depths.append(scale*(.045 if style=='BEARD' else .033)*(1-.75*t))
            sweep(points,widths,depths)
    mesh=bpy.data.meshes.new('VibeHairFlowMesh')
    mesh.from_pydata(verts,[],faces)
    mesh.update()
    obj=bpy.data.objects.new('VibeFacialHair' if facial else 'VibeScalpHair',mesh)
    bpy.context.collection.objects.link(obj)
    uv=mesh.uv_layers.new(name='HairRootToTip')
    for polygon,coords in zip(mesh.polygons,face_uv):
        polygon.use_smooth=True
        for loop,coord in zip(polygon.loop_indices,coords):
            uv.data[loop].uv=coord
    # Packed full-color directional texture; standard glTF base-color material.
    mat=bpy.data.materials.new('VibeHairNaturalColor')
    mat.use_nodes=True
    bsdf=mat.node_tree.nodes.get('Principled BSDF')
    color=palette[spec['color']]
    mat.diffuse_color=(*color,1)
    bsdf.inputs['Base Color'].default_value=(*color,1)
    bsdf.inputs['Roughness'].default_value=.60
    size=1024
    tex=bpy.data.images.new('VibeHairColor',width=size,height=size,alpha=False)
    pixels=array('f')
    for y in range(size):
        t=y/(size-1)
        for x in range(size):
            u=x/(size-1)
            grain=.78+.17*math.sin(2*math.pi*(u*48+.035*math.sin(t*8)))+.09*math.sin(2*math.pi*(u*113+t*.23))
            shade=grain*(.82+.30*t)
            pixels.extend((*[min(1,c*shade) for c in color],1.))
    tex.pixels.foreach_set(pixels); tex.pack()
    node=mat.node_tree.nodes.new('ShaderNodeTexImage'); node.image=tex
    mat.node_tree.links.new(node.outputs['Color'],bsdf.inputs['Base Color'])
    mesh.materials.append(mat)
    # These coordinates are authoring references, not official R15 attachment measurements.
    obj['vibeHairAttachmentIntent']='FaceFrontAttachment' if facial else 'HairAttachment'
    obj['vibeHairHeadDimensions']=[rx*2,ry*2,rz*2]
    obj['vibeHairReferenceCenter']=[0.,0.,0.]
    ASSET_OBJECTS.append(obj)
    MODULE_PROVENANCE={'kind':'hair','source':OPEN_SOURCE_MODULES['hair'],
        'method':'MEASURED_INPUT_SCALP_JAW_SWEPT_LOCKS_UV_COLOR',
        'lockFrame':'CONTINUOUS_SURFACE_TRANSPORT','scalpSpacing':'ELLIPTIC_LOCAL_ARC',
        'generatedGeometry':True,'hairSpec':spec,'textureSize':size,
        'attachmentIntent':obj['vibeHairAttachmentIntent'],
        'officialHeadFitVerified':False,'runtimeVerified':False}


def design_asset():
    global MODULE_PROVENANCE
    box('DesignMainFrame',(0,0,.78),(1.15,.85,.60),BASE,bevel=.14)
    box('DesignTopPanel',(0,0,1.44),(1.0,.74,.12),MID,bevel=.075)
    box('DesignInset',(0,-.865,.92),(.75,.035,.32),ACCENT,bevel=.04)
    for side in (-1,1):
        cylinder(f'DesignSupport_{side}',(side*.92,0,.80),.12,1.22,METAL,vertices=32)
        torus(f'DesignMount_{side}',(side*.92,-.02,1.41),.20,.045,ACCENT)
    box('DesignHandle',(0,-.98,1.14),(.39,.18,.08),DARK,bevel=.035)
    for index in range(5):
        cylinder(f'DesignDial_{index}',(-.55+index*.28,-.94,.77),.075,.035,GLOW,vertices=16,
                 rot=(math.pi/2,0,0),bevel=.012)
    MODULE_PROVENANCE={'kind':'design','source':OPEN_SOURCE_MODULES['design'],
                       'method':'BLENDER_PARAMETRIC_BEVEL_UV_AND_MATERIAL',
                       'generatedGeometry':True,'runtimeVerified':False}


# 메인: FreeCAD 또는 3D Slicer의 비민감 메시 산출물을 원본 보존 방식으로 가져온다.
# 영상·의료진단·환자 메타데이터는 읽거나 생성하지 않는다.
# 메인: 기존 Blender 메쉬 제작 책임에서 게임 오브젝트를 유형별로 자동 조립한다.
def object_asset():
    global MODULE_PROVENANCE
    kind=ARGS.object_kind
    if kind=='rock':rock_asset()
    elif kind=='crate':crate_asset()
    elif kind=='weapon':weapon_asset()
    elif kind=='machine':design_asset()
    elif kind=='tree':
        cylinder('TreeTrunk',(0,0,.93),.26,1.86,BASE,24)
        for level,side in enumerate((-1,1,0)):
            cone(f'TreeFoliage_{level}',(side*.34,0,1.82+level*.30),
                 .85-.11*level,.04,1.34,MID,24)
    elif kind=='table':
        box('TableTop',(0,0,1.07),(1.50,.86,.12),MID,bevel=.045)
        for x in (-.58,.58):
            for y in (-.32,.32):box(f'TableLeg_{x}_{y}',(x,y,.52),(.12,.12,.52),BASE)
    elif kind=='chair':
        box('ChairSeat',(0,0,.64),(.68,.66,.12),MID)
        box('ChairBack',(0,.31,1.12),(.68,.10,.55),BASE)
        for x in (-.28,.28):
            for y in (-.28,.28):box(f'ChairLeg_{x}_{y}',(x,y,.28),(.09,.09,.28),DARK)
    elif kind=='door':
        box('DoorFrame',(0,0,1.04),(.83,.18,1.04),DARK)
        box('DoorPanel',(0,-.13,1.04),(.67,.10,.89),BASE,bevel=.03)
        cylinder('DoorKnob',(.49,-.26,1.00),.065,.12,METAL,16,rot=(math.pi/2,0,0))
    elif kind=='lamp':
        cylinder('LampBase',(0,0,.10),.40,.20,BASE)
        cylinder('LampStem',(0,0,.98),.08,1.63,METAL)
        cone('LampShade',(0,0,1.89),.55,.16,.54,ACCENT)
        cylinder('LampLight',(0,0,1.71),.20,.08,GLOW)
    else:design_asset()
    MODULE_PROVENANCE={'kind':'object','source':OPEN_SOURCE_MODULES['object'],
        'method':'BLENDER_NATIVE_AUTHORED_'+kind.upper(),'generatedGeometry':True,
        'runtimeVerified':False}


# 건축 재질 생성의 단일 책임: 자체 제작과 승인 원본 가공에서 동일한 PBR 표면 사용.
def architecture_surface_maps(surfaces,surface_size,weathering=0.):
    for mat,kind,period,roughness in surfaces:
        # One response table reused by authored buildings and existing material reconstruction.
        crack_gain,erosion_gain,moss_gain,bleach_gain,stain_gain={
            'BRICK':(.85,1.,.8,.55,.85),'STONE':(.72,1.,1.,.55,.8),
            'CORAL':(.7,1.,.85,.4,.9),'LATERITE':(.65,1.,.75,.5,.8),
            'EARTH':(1.,1.,0.,.85,.85),'PLASTER':(1.,.9,.75,.9,1.),
            'TIMBER':(.8,.8,0.,1.,.75),'SLATE':(.5,.8,.85,.4,.7),
            'TERRACOTTA':(.65,.8,.95,.55,.8),'AZULEJO':(.2,.35,0.,.2,.5)
        }.get(kind,(1.,1.,1.,1.,1.))
        height=array('f');colors=array('f');rough=array('f');normals=array('f')
        base=tuple(mat.diffuse_color[:3])
        for iy in range(surface_size):
            for ix in range(surface_size):
                u=(ix+.5)/surface_size;v=(iy+.5)/surface_size
                grain=(math.sin(math.tau*(13*u+19*v))+
                       math.sin(math.tau*(31*u-23*v))+
                       math.cos(math.tau*(47*u+41*v)))/3
                joint=0.;variation=0.
                if kind in ('BRICK','STONE','SLATE','TERRACOTTA'):
                    cols,rows={'BRICK':(4,12),'STONE':(4,6),'SLATE':(5,8),'TERRACOTTA':(6,4)}[kind]
                    row=math.floor(v*rows)
                    x=u*cols+.5*(row%2);y=v*rows
                    col=math.floor(x)%cols
                    fu=x%1.;fv=y%1.
                    variation=math.sin(math.tau*((col*13+row*7)%29)/29)
                    margin=.045 if kind in ('BRICK','STONE') else .025
                    edge=min(fu,1-fu,fv,1-fv)
                    joint=1-max(0.,min(1.,edge/margin))
                    relief=.54+.14*grain+.06*variation-.37*joint
                    if kind=='TERRACOTTA':
                        relief+=.20*math.sin(math.pi*fu)**2
                    elif kind=='SLATE':
                        relief+=.08*math.sin(math.tau*fv)
                elif kind=='EARTH':
                    # 햇볕에 말린 흙벽돌, 마모된 줄눈과 회반죽 아래 흙의 불균일한 결.
                    x=u*3+.5*(math.floor(v*8)%2);y=v*8
                    fu=x%1.;fv=y%1.
                    joint=1-max(0.,min(1.,min(fu,1-fu,fv,1-fv)/.035))
                    pores=max(0.,math.sin(math.tau*(19*u+31*v))*math.cos(math.tau*(37*u-17*v)))**3
                    relief=.58+.16*grain-.17*joint-.12*pores
                    variation=-pores
                elif kind=='LATERITE':
                    # 다공질 적갈색 라테라이트의 블록 경계와 작은 풍화 구멍.
                    x=u*4+.5*(math.floor(v*6)%2);y=v*6
                    fu=x%1.;fv=y%1.
                    joint=1-max(0.,min(1.,min(fu,1-fu,fv,1-fv)/.045))
                    pores=max(0.,math.sin(math.tau*(31*u+27*v))*math.cos(math.tau*(43*u-21*v)))**3
                    relief=.62+.13*grain-.33*pores-.26*joint
                    variation=-pores
                elif kind=='CORAL':
                    # 석회질 산호석의 미세 다공질과 거친 줄눈. 색상만 교체하지 않는다.
                    x=u*4+.5*(math.floor(v*6)%2);y=v*6
                    fu=x%1.;fv=y%1.
                    joint=1-max(0.,min(1.,min(fu,1-fu,fv,1-fv)/.035))
                    pores=max(0.,math.sin(math.tau*(37*u+29*v))*math.sin(math.tau*(23*u-41*v)))**5
                    relief=.62+.10*grain-.30*pores-.24*joint
                    variation=-pores
                elif kind=='AZULEJO':
                    fu=(u*4)%1.;fv=(v*4)%1.
                    edge=min(fu,1-fu,fv,1-fv)
                    joint=1-max(0.,min(1.,edge/.035))
                    # 반복되는 청색 꽃잎 문양과 테두리. 외부 그림 복제 없음.
                    px=fu-.5;py=fv-.5
                    radius=math.hypot(px,py)
                    angle=math.atan2(py,px)
                    petal=.19+.075*math.cos(4*angle)
                    variation=1. if abs(radius-petal)<.035 or abs(radius-.06)<.027 or .065<edge<.10 else 0.
                    relief=.60-.24*joint+.025*grain
                elif kind=='TIMBER':
                    x=u*5;fu=x%1.
                    joint=1-max(0.,min(1.,min(fu,1-fu)/.025))
                    fiber=math.sin(math.tau*(u*37+.28*math.sin(math.tau*3*v)))
                    variation=.65*fiber+.35*math.sin(math.tau*(u*11+v))
                    relief=.54+.15*variation+.08*grain-.30*joint
                else:
                    relief=.55+.12*grain+.08*math.sin(math.tau*(5*u+7*v))
                crack=erosion=moss=bleach=stain=0.
                if weathering>0.:
                    # 주기적 좌표를 사용해 반복 텍스처 경계에서 균열과 풍화가 끊어지지 않는다.
                    wave=math.sin(math.tau*(3*u+2*v)+.48*math.sin(math.tau*5*v))
                    branch=math.sin(math.tau*(5*u-3*v)+.30*math.cos(math.tau*4*u))
                    patch=(math.sin(math.tau*(2*u+v))+math.cos(math.tau*(u-3*v))+
                           math.sin(math.tau*(4*u-2*v)))/3
                    masonry=kind in ('BRICK','STONE','CORAL','LATERITE','EARTH','PLASTER')
                    if masonry:
                        crack=weathering*max(0.,1.-abs(wave)/.065)*max(0.,min(1.,(patch+.30)*2.))
                        crack=max(crack,weathering*.65*max(0.,1.-abs(branch)/.045)*max(0.,min(1.,patch*3.)))
                        erosion=weathering*max(0.,patch)*(.45+.55*joint)
                        if kind in ('STONE','CORAL','BRICK','PLASTER','LATERITE'):
                            moss=weathering*max(0.,min(1.,(patch-.20)*2.4))*(.30+.70*joint)
                    elif kind in ('TIMBER','SLATE','TERRACOTTA'):
                        erosion=weathering*max(0.,patch)*.65
                        crack=weathering*.6*max(0.,1.-abs(wave)/.045)*max(0.,patch)
                        if kind=='TIMBER':
                            # Wood cracks follow the grain, not the diagonal masonry pattern.
                            split=math.sin(math.tau*(u*5+.08*math.sin(math.tau*2*v)))
                            crack=weathering*max(0.,1.-abs(split)/.08)*max(0.,patch)
                        else:
                            moss=weathering*.55*max(0.,min(1.,(patch-.25)*2.))
                    elif kind=='AZULEJO':
                        # Tile wear lives on the grout, not on unbroken glaze.
                        erosion=weathering*joint*max(0.,patch)
                        crack=weathering*joint*max(0.,1.-abs(branch)/.065)
                    crack*=crack_gain;erosion*=erosion_gain;moss*=moss_gain
                    bleach=weathering*max(0.,-patch)*.28*bleach_gain
                    stain=weathering*max(0.,math.sin(math.tau*(7*u)+.18*math.sin(math.tau*v)))*max(0.,patch)*.22*stain_gain
                    relief-=(.16*crack+.10*erosion) if masonry else (.09*crack+.08*erosion)
                    relief=max(0.,min(1.,relief))
                height.append(relief)
                mortar=(.40,.36,.29) if kind=='STONE' else (.43,.37,.31)
                for channel,b in enumerate(base):
                    value=b*(1+.16*grain+.14*variation)
                    if kind=='AZULEJO':
                        blue=(.035,.12,.30)[channel]
                        value=(value*(1-variation)+blue*variation)*(1-joint)+mortar[channel]*joint
                    elif kind in ('BRICK','STONE','CORAL','LATERITE','EARTH'):
                        value=value*(1-joint)+mortar[channel]*joint
                    elif kind in ('TIMBER','SLATE','TERRACOTTA'):
                        value*=1-.34*joint
                    if weathering>0.:
                        # 재질에 맞춰 탈색·물때·이끼 색을 합성하고 균열은 높이/색상에 함께 반영한다.
                        value=value*(1.-bleach)+(.65,.61,.54)[channel]*bleach
                        value*=1.-min(.72,.55*crack+.16*erosion+stain)
                        value=value*(1.-moss*.65)+(.13,.19,.075)[channel]*moss*.65
                    value=max(0.,min(1.,value))
                    colors.append(12.92*value if value<=.0031308 else 1.055*value**(1/2.4)-.055)
                colors.append(1.)
                rv=max(.70,min(.98,roughness+.04*grain+.04*joint+.09*erosion+.06*crack+.04*moss))
                rough.extend((1.,rv,0.,1.))
        gain=.85 if kind in ('STONE','BRICK','TERRACOTTA') else .55
        for iy in range(surface_size):
            for ix in range(surface_size):
                dx=(height[iy*surface_size+(ix+1)%surface_size]-height[iy*surface_size+(ix-1)%surface_size])*gain
                dy=(height[((iy+1)%surface_size)*surface_size+ix]-height[((iy-1)%surface_size)*surface_size+ix])*gain
                length=math.sqrt(1.+dx*dx+dy*dy)
                normals.extend((.5-.5*dx/length,.5-.5*dy/length,.5+.5/length,1.))
        nodes=mat.node_tree.nodes;links=mat.node_tree.links
        bsdf=nodes.get('Principled BSDF')
        for name,pixels,space in (('Color',colors,'sRGB'),('Normal',normals,'Non-Color'),('Roughness',rough,'Non-Color')):
            image=bpy.data.images.new('Architecture_'+kind+'_'+name,width=surface_size,height=surface_size,alpha=False)
            image.colorspace_settings.name=space
            image.pixels.foreach_set(pixels);image.update();image.pack()
            node=nodes.new('ShaderNodeTexImage');node.image=image;node.extension='REPEAT'
            if name=='Color':
                links.new(node.outputs['Color'],bsdf.inputs['Base Color'])
            elif name=='Normal':
                normal=nodes.new('ShaderNodeNormalMap');normal.space='TANGENT'
                links.new(node.outputs['Color'],normal.inputs['Color'])
                links.new(normal.outputs['Normal'],bsdf.inputs['Normal'])
            else:
                channel=nodes.new('ShaderNodeSeparateColor');channel.mode='RGB'
                links.new(node.outputs['Color'],channel.inputs['Color'])
                links.new(channel.outputs['Green'],bsdf.inputs['Roughness'])

def building_asset():
    global MODULE_PROVENANCE
    # 실제 벽 두께·개구부·지붕 단면을 가진 닫힌 건축 메시. 기본 도형 대체 금지.
    spec=BUILDING_SPEC
    w,d,level_h=(float(spec[key]) for key in ('width','depth','wallHeight'))
    storeys=spec.get('storeys',1)
    h=level_h*storeys
    hw,hd=w/2,d/2
    style=spec['style']
    purpose=spec.get('purpose','HOUSE')
    lod=spec.get('detailLevel','NEAR')
    # 상세도별 동일 설계 입력을 별도 비공개 출력으로 제작한다. 기존 내보내기/검증 경로 유지.
    arch_steps={'NEAR':24,'MID':16,'FAR':8}[lod]
    arch_stones={'NEAR':12,'MID':8,'FAR':4}[lod]
    column_sides={'NEAR':16,'MID':12,'FAR':8}[lod]
    roof_steps={'NEAR':12,'MID':8,'FAR':4}[lod]
    # 거리별 외곽 오차 허용값(미터). 개구부와 벽 두께는 상세도와 무관하다.
    silhouette_limit={'NEAR':.005,'MID':.012,'FAR':.025}[lod]
    silhouette_evidence={'limitMeters':silhouette_limit,'curvedRoofSectionErrorBoundMeters':None,
                         'archInnerChordSagittaMeters':None,'columnChordSagittaMeters':None}
    shop=purpose=='SHOP'
    warehouse=purpose=='WAREHOUSE'
    civic=purpose=='CIVIC_HALL'
    fort=purpose=='FORT_GATEHOUSE'
    north=style=='NORTH_SEA_BRICK'
    iberian=style=='IBERIAN_TERRACOTTA'
    hanok=style=='JOSEON_HANOK'
    ottoman=style=='OTTOMAN_TIMBER'
    swahili=style=='SWAHILI_CORAL'
    ming=style=='MING_BRICK'
    edo=style=='EDO_MACHIYA'
    malabar=style=='MALABAR_LATERITE'
    malay=style=='MALAY_STILT'
    omani=style=='OMANI_EARTH'
    maghreb=style=='MAGHREB_COURTYARD'
    caribbean=style=='CARIBBEAN_COLONIAL'
    regional=spec.get('regionalDetails',False) or not (north or iberian)
    hip=((regional and iberian) or ottoman or malabar or caribbean) and not fort
    wall_color={'NORTH_SEA_BRICK':(.42,.16,.09),'IBERIAN_TERRACOTTA':(.78,.61,.39),
                'JOSEON_HANOK':(.80,.77,.69),'OTTOMAN_TIMBER':(.58,.51,.41),
                'SWAHILI_CORAL':(.80,.77,.66),'MING_BRICK':(.36,.37,.36),
                'EDO_MACHIYA':(.83,.80,.72),'MALABAR_LATERITE':(.49,.26,.15),
                'MALAY_STILT':(.31,.21,.13),'OMANI_EARTH':(.67,.48,.30),
                'MAGHREB_COURTYARD':(.73,.55,.35),'CARIBBEAN_COLONIAL':(.83,.77,.55)}[style]
    roof_color=(.15,.20,.23) if north else (.15,.16,.18) if (hanok or ming or edo) else (.69,.65,.52) if (swahili or omani or maghreb) else (.48,.17,.075)
    wall=material('Architecture_Wall',wall_color,.89,0.)
    roof=material('Architecture_Roof',roof_color,.86,0.)
    stone=material('Architecture_Stone',(.49,.46,.40) if north else (.62,.53,.39),.91,0.)
    timber=material('Architecture_Timber',(.32,.09,.045) if ming else (.20,.12,.07),.82,0.)
    # [건축 재질] 기존 제작기의 직물과 동일한 실제 이미지/PBR 내보내기 방식.
    # 원본 가공 경로에는 적용하지 않으며 외부 텍스처·유료 도구가 필요 없다.
    surface_size=min(256 if LOW_POLY else 512,{'NEAR':512,'MID':256,'FAR':128}[lod])
    if BUILDING_LEARNING and BUILDING_LEARNING['status']=='VERIFIED_RECIPE_REUSED':
        surface_size=min(surface_size,BUILDING_LEARNING['sourceTextureSize'])
        BUILDING_LEARNING['appliedTextureSize']=surface_size
        BUILDING_LEARNING['appliedKeys'].append('surfaceTextureSize')
    surfaces=((wall,'BRICK' if (north or ming) else 'CORAL' if swahili else 'LATERITE' if malabar else 'TIMBER' if malay else 'EARTH' if (omani or maghreb) else 'STONE' if ottoman else 'PLASTER',1.20,.89),
              (roof,'SLATE' if north else 'PLASTER' if (swahili or omani or maghreb) else 'TERRACOTTA',1.20,.86),
              (stone,'STONE',1.60,.91),(timber,'TIMBER',1.20,.82))
    if regional and iberian:
        ceramic=material('Architecture_Azulejo',(.68,.75,.81),.76,0.)
        surfaces+=((ceramic,'AZULEJO',.80,.76),)
    surface_periods={mat.name:period for mat,kind,period,roughness in surfaces}
    if regional:
        iron=material('Architecture_WroughtIron',(.055,.063,.064),.65,0.)
        iron.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value=.65
        surface_periods[iron.name]=1.
    weathering=float(spec.get('weathering',0.))
    architecture_surface_maps(surfaces,surface_size,weathering)
    thickness=.65 if fort else .30 if north else .38
    opening_h=min(2.75 if warehouse or fort else 2.45 if civic else 2.22,level_h-.42)
    arched=spec.get('entrance','RECTANGULAR')=='ROUND_ARCH'
    columns=spec.get('columns',False)
    arch_radius=1.15 if warehouse else .95 if fort else .80 if civic else .55
    arch_spring=opening_h-arch_radius
    opening_cut_top=opening_h+.10 if arched else opening_h
    window_top=level_h-.48
    window_bottom=level_h-.96 if (warehouse or fort) else 1.52 if omani else 1.38 if maghreb else .82 if shop else 1.02
    openings=[('FRONT',-arch_radius,arch_radius,0.,opening_cut_top)]
    palace=spec.get('palaceCompound')
    compound=spec.get('fortCompound')
    if compound is not None:
        openings.append(('BACK',-arch_radius,arch_radius,0.,opening_h))
    annex=spec.get('annex')
    twin_annex=annex is not None and annex.get('layout','SINGLE')=='TWIN_COURTYARD'
    if annex is not None and not twin_annex:
        # 본채 뒤 중앙 통로를 기존 벽체 셀에서 실제로 제거한다.
        openings.append(('BACK',-.60,.60,0.,2.16))
    balconies=set()
    # 층별 개구부를 동일 책임 벽체 메시에서 빼낸다. 외벽 및 창대 연속성을 유지한다.
    for floor in range(storeys):
        z=floor*level_h
        for side in ('FRONT','BACK'):
            for t in (-.30,.30):
                cx=w*t; half=min(.16 if fort else .32 if warehouse or omani else .38 if maghreb else .80 if shop and side=='FRONT' else .55,w*.12 if shop else w*.085)
                if (twin_annex or palace is not None) and side=='BACK' and floor==0:
                    door_half=.70 if palace is not None else .60
                    openings.append((side,cx-door_half,cx+door_half,0.,2.16))
                    continue
                balcony=regional and (iberian or ottoman) and floor>0 and side=='FRONT' and t<0
                openings.append((side,cx-half,cx+half,z if balcony else z+window_bottom,z+window_top))
                if balcony: balconies.add(len(openings)-1)
        for side in ('LEFT','RIGHT'):
            for t in (-.23,.23):
                cy=d*t; half=min(.16 if fort else .32 if warehouse or omani else .38 if maghreb else .55,d*.085)
                openings.append((side,cy-half,cy+half,z+window_bottom,z+window_top))
    xs={-hw,-hw+thickness,hw-thickness,hw}
    ys={-hd,-hd+thickness,hd-thickness,hd}
    zs={0.,h}
    for side,a,b,z0,z1 in openings:
        (xs if side in ('FRONT','BACK') else ys).update((a,b))
        zs.update((z0,z1))
    xs,ys,zs=sorted(xs),sorted(ys),sorted(zs)
    solid=set()
    for i in range(len(xs)-1):
        for j in range(len(ys)-1):
            for k in range(len(zs)-1):
                x,y,z=((xs[i]+xs[i+1])/2,(ys[j]+ys[j+1])/2,(zs[k]+zs[k+1])/2)
                sides=[]
                if y<-hd+thickness:sides.append(('FRONT',x))
                if y>hd-thickness:sides.append(('BACK',x))
                if x<-hw+thickness:sides.append(('LEFT',y))
                if x>hw-thickness:sides.append(('RIGHT',y))
                if sides and not any(s==face and a<u<b and z0<z<z1
                        for face,u in sides for s,a,b,z0,z1 in openings):
                    solid.add((i,j,k))
    vertices,faces,index=[],[],{}
    def mesh_object(name,verts,polys,mat):
        mesh=bpy.data.meshes.new(name+'Mesh')
        mesh.from_pydata(verts,[],polys)
        mesh.update()
        if name=='Architecture_OpeningsWallShell' and lod!='NEAR':
            # 같은 평면에 있는 벽체 셀의 내부 분할선만 제거한다. 모서리·출입구 경계는 유지.
            import bmesh
            bm=bmesh.new()
            try:
                bm.from_mesh(mesh)
                bm.normal_update()
                bmesh.ops.dissolve_limit(bm,angle_limit=1e-6,use_dissolve_boundaries=False,
                                         verts=list(bm.verts),edges=list(bm.edges),
                                         delimit={'NORMAL','MATERIAL'})
                bm.to_mesh(mesh)
            finally:
                bm.free()
            mesh.update()
        # 실제 미터 단위의 반복 UV. 인접 벽 셀의 줄눈과 재질 크기가 끊기지 않는다.
        uv=mesh.uv_layers.new(name='ArchitectureMetricUV')
        period=surface_periods[mat.name]
        for poly in mesh.polygons:
            normal=poly.normal
            axis=max(range(3),key=lambda a:abs(normal[a]))
            if mat==roof and abs(normal.z)>.20 and abs(normal.y)<.80:
                u_axis=Vector((0.,1.,0.))
                v_axis=normal.cross(u_axis).normalized()
            else:
                u_axis=Vector((0.,1.,0.)) if axis==0 else Vector((1.,0.,0.))
                n_axis=Vector(tuple((1. if normal[axis]>=0 else -1.) if a==axis else 0. for a in range(3)))
                v_axis=n_axis.cross(u_axis)
            for li in poly.loop_indices:
                point=mesh.vertices[mesh.loops[li].vertex_index].co
                uv.data[li].uv=(point.dot(u_axis)/period,point.dot(v_axis)/period)
        obj=bpy.data.objects.new(name,mesh)
        obj['vibeUvMode']='GENERATED_ARCHITECTURE_METRIC_UV'
        SCENE.collection.objects.link(obj)
        return finish(obj,mat,0)
    def vi(p):
        if p not in index:
            index[p]=len(vertices)
            vertices.append((xs[p[0]],ys[p[1]],zs[p[2]]))
        return index[p]
    directions=(
        ((-1,0,0),((0,0,0),(0,0,1),(0,1,1),(0,1,0))),
        ((1,0,0),((1,0,0),(1,1,0),(1,1,1),(1,0,1))),
        ((0,-1,0),((0,0,0),(1,0,0),(1,0,1),(0,0,1))),
        ((0,1,0),((0,1,0),(0,1,1),(1,1,1),(1,1,0))),
        ((0,0,-1),((0,0,0),(0,1,0),(1,1,0),(1,0,0))),
        ((0,0,1),((0,0,1),(1,0,1),(1,1,1),(0,1,1))))
    for i,j,k in sorted(solid):
        for (di,dj,dk),corners in directions:
            if (i+di,j+dj,k+dk) not in solid:
                faces.append(tuple(vi((i+a,j+b,k+c)) for a,b,c in corners))
    mesh_object('Architecture_OpeningsWallShell',vertices,faces,wall)
    # 단면을 압출해 실제 면과 두께를 가진 박공지붕·기초·창대·테두리 제작.
    # front/back caps use opposite winding; all profiles are counterclockwise in X/Z.
    def prism(name,profile,y0,y1,mat,rotate=False):
        signed_area=sum(x*profile[(i+1)%len(profile)][1]-z*profile[(i+1)%len(profile)][0]
                        for i,(x,z) in enumerate(profile))
        if signed_area<0: profile=list(reversed(profile))
        n=len(profile)
        verts=[(x,y,z) if not rotate else (y,-x,z) for y in (y0,y1) for x,z in profile]
        faces=[tuple(range(n)),tuple(reversed(range(n,2*n)))]
        faces.extend((i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n))
        return mesh_object(name,verts,faces,mat)
    terrain=spec.get('terrainFoundation')
    terrain_evidence=None
    if terrain is None:
        prism('Architecture_Foundation',[(-hw,-.26),(hw,-.26),(hw,0.),(-hw,0.)],-hd,hd,timber if malay else stone)
    else:
        # 전후·좌우 경사, 실측 9점 또는 세 구간의 단차 대지에 대응한다.
        # 벽·지붕·실내 바닥은 수평으로 유지하고 기초 하부만 지형에 맞춘다.
        front_drop=float(terrain['frontDrop'])
        back_drop=float(terrain['backDrop'])
        terraces=terrain.get('terraceDrops')
        approach_distance=terrain.get('approachDistance')
        if approach_distance is not None:
            slope=(float(terrain['approachDrop'])-front_drop)/approach_distance
        elif terraces is not None:
            slope=float(terrain['approachGrade'])
        else:
            slope=(front_drop-back_drop)/d
        cross_grade=float(terrain.get('crossGrade',0.))
        embed=.12
        corners=[(-hw,-hd),(hw,-hd),(hw,hd),(-hw,hd)]
        corner_drops=[(front_drop if y<0 else back_drop)+cross_grade*x for x,y in corners]
        samples=terrain.get('sampleDrops')
        terrace_lengths=None
        cliff_arcade_evidence=None
        if terraces is not None:
            boundaries=[hd]+[hd-d*fraction for fraction in terrain['terraceBreaks']]+[-hd]
            terrace_lengths=[boundaries[i]-boundaries[i+1] for i in range(3)]
            # 하나의 폐합된 기초 메시: 일반 단차 또는 뒤쪽 아치 지지 바닥판.
            cliff_arcade=terrain.get('cliffArcade',False)
            foundation_profile=[(hd,0.)]
            for i,drop in enumerate(terraces):
                bottom=-.26 if cliff_arcade and i==2 else -drop-embed
                foundation_profile.extend(((boundaries[i],bottom),(boundaries[i+1],bottom)))
            foundation_profile.append((-hd,0.))
            prism('Architecture_Foundation',foundation_profile,-hw,hw,stone,True)
            if cliff_arcade:
                # 후면의 낮은 실측 대지에 접지하는 2열 석조 아치.
                # 빈 아치 공간을 실제 단면으로 만들어 바닥판을 연결한다.
                pier=.45
                bays=math.ceil((w-pier)/2.8)
                opening=(w-(bays+1)*pier)/bays
                radius=opening/2
                rise=min(radius,.75)
                deck_bottom=-.26
                crown=deck_bottom-.32
                spring=crown-rise
                base=-terraces[2]-embed
                if opening<1. or spring-base<.55:
                    raise RuntimeError('BUILDING_CLIFF_ARCADE_CLEARANCE_UNSUPPORTED')
                segments=12 if lod=='NEAR' else 8 if lod=='MID' else 6
                arcade_profile=[(-hw,base)]
                for i in range(bays):
                    left=-hw+pier+i*(opening+pier)
                    center=left+radius
                    right=left+opening
                    arcade_profile.extend(((left,base),(left,spring)))
                    for j in range(1,segments):
                        angle=math.pi*(1.-j/segments)
                        arcade_profile.append((center+radius*math.cos(angle),spring+rise*math.sin(angle)))
                    arcade_profile.extend(((right,spring),(right,base)))
                arcade_profile.extend(((hw,base),(hw,deck_bottom),(-hw,deck_bottom)))
                rear_start=-boundaries[2]
                rear_length=terrace_lengths[2]
                for row,fraction in enumerate((.25,.75)):
                    center_y=rear_start+rear_length*fraction
                    prism('Architecture_CliffArcade_%d'%row,arcade_profile,
                          center_y-.20,center_y+.20,stone)
                cliff_arcade_evidence={'rows':2,'baysPerRow':bays,'piersPerRow':bays+1,
                    'clearOpeningMeters':opening,'archRiseMeters':rise,'archSegments':segments,
                    'minimumSpringClearanceMeters':spring-base,'deckThicknessMeters':.26,
                    'pierWidthMeters':pier,'groundEmbedMeters':embed,
                    'rearGroundDropMeters':terraces[2],'geometricConnectionOnly':True,
                    'loadCapacityVerified':False,'runtimeVerified':False}
        elif samples is not None:
            grid=[(x,y) for y in (-hd,0.,hd) for x in (-hw,0.,hw)]
            foundation_vertices=[(x,y,-drop-embed) for (x,y),drop in zip(grid,samples)]
            foundation_vertices.extend((x,y,0.) for x,y in grid)
            foundation_faces=[]
            for row in range(2):
                for col in range(2):
                    a=row*3+col
                    b,c,e=a+1,a+4,a+3
                    # 비평면 하부는 삼각 분할하고 수평 상부와 바깥 둘레를 폐합한다.
                    foundation_faces.extend(((c,b,a),(e,c,a),(a+9,b+9,c+9),(a+9,c+9,e+9)))
            perimeter=(0,1,2,5,8,7,6,3)
            for i,a in enumerate(perimeter):
                b=perimeter[(i+1)%len(perimeter)]
                foundation_faces.append((a,b,b+9,a+9))
            mesh_object('Architecture_Foundation',foundation_vertices,foundation_faces,stone)
            corner_drops=[samples[i] for i in (0,2,8,6)]
        elif cross_grade==0.:
            prism('Architecture_Foundation',
                  [(-hd,-back_drop-embed),(hd,-front_drop-embed),(hd,0.),(-hd,0.)],
                  -hw,hw,stone,True)
        else:
            foundation_vertices=[(x,y,-drop-embed) for (x,y),drop in zip(corners,corner_drops)]
            foundation_vertices.extend((x,y,0.) for x,y in corners)
            mesh_object('Architecture_Foundation',foundation_vertices,
                        [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],stone)
        landing=.85
        tread=.28
        half_width=arch_radius+.15
        cross_delta=abs(cross_grade)*half_width
        chosen=None
        for count in range(1,17):
            run=landing+count*tread
            if approach_distance is not None and run>approach_distance:
                break # do not extrapolate past the end of the measured apron
            approach_drop=front_drop+slope*run
            riser=approach_drop/(count+1)
            # 양쪽 최종 단높이와 모든 수평 디딤판의 가장 높은 지면을 확인한다.
            min_clearance=min(front_drop+min(0.,slope*landing)-cross_delta,
                min(front_drop+min(slope*(landing+(k-1)*tread),slope*(landing+k*tread))
                    -cross_delta-k*riser for k in range(1,count+1)))
            if (.10<=riser-cross_delta and riser+cross_delta<=.18
                    and .20<=approach_drop-cross_delta and approach_drop+cross_delta<=2.5
                    and min_clearance>=.02 and embed-cross_delta>=.02):
                chosen=(count,run,approach_drop,riser,min_clearance)
                break
        if chosen is None:
            raise RuntimeError('BUILDING_TERRAIN_ENTRANCE_STAIR_UNSUPPORTED')
        count,run,approach_drop,riser,min_clearance=chosen
        end=hd+run
        profile=[(hd,-front_drop-embed),(end,-approach_drop-embed)]
        for k in range(count,0,-1):
            x=hd+landing+k*tread
            profile.extend(((x,-k*riser),(x-tread,-k*riser)))
        profile.extend(((hd+landing,0.),(hd,0.)))
        prism('Architecture_TerrainEntranceStairs',profile,-half_width,half_width,stone,True)
        # 지정된 현장에서 높은 계단의 바깥쪽에 낮은 석재 측벽을 만든다.
        # 계단 상부 형상을 따라가며 보행 폭을 침범하지 않는다. 실제 토압 설계는 별도다.
        retaining_count=0
        if terrain.get('retainingWalls',False) and approach_drop+cross_delta>.60:
            wall_width=.16
            coping=.12
            for sign in (-1,1):
                x0,x1=(half_width,half_width+wall_width) if sign>0 else (-half_width-wall_width,-half_width)
                extra_embed=max(0.,cross_grade*x0,cross_grade*x1)
                wall_profile=[(p,z-extra_embed) for p,z in profile[:2]]
                wall_profile.extend((p,z+coping) for p,z in profile[2:])
                prism('Architecture_TerrainStairSideWall_%d'%sign,wall_profile,x0,x1,stone,True)
                retaining_count+=1
        # 난간은 보행 폭 바깥으로 배치하여 정면 출입구를 가리지 않는다.
        if approach_drop+cross_delta>.60:
            for sign in (-1,1):
                x=sign*(half_width-.035)
                for k in range(count+1):
                    p=hd+landing-.14 if k==0 else hd+landing+(k-.5)*tread
                    z=-k*riser
                    prism('Architecture_TerrainRailPost_%d_%d'%(sign,k),
                          [(p-.025,z),(p+.025,z),(p+.025,z+.92),(p-.025,z+.92)],
                          x-.025,x+.025,timber,True)
                prism('Architecture_TerrainHandrail_%d'%sign,
                      [(hd+landing-.14,.87),(end-.14,-count*riser+.87),
                       (end-.14,-count*riser+.97),(hd+landing-.14,.97)],
                      x-.035,x+.035,timber,True)
        terrain_evidence={'method':'SUPPLIED_THREE_TERRACE_PROFILE' if terraces is not None else
                ('SUPPLIED_TRIANGULATED_3X3_GRID' if samples is not None else
                ('SUPPLIED_COMPOUND_PLANAR_GRADE' if cross_grade else 'SUPPLIED_LONGITUDINAL_GRADE')),
            'frontDropMeters':front_drop,'backDropMeters':back_drop,
            'foundationEmbedMeters':embed,'grade':slope,'crossGrade':cross_grade,
            'foundationCornerDropMeters':dict(zip(('FRONT_LEFT','FRONT_RIGHT','BACK_RIGHT','BACK_LEFT'),corner_drops)),
            'foundationSampleDropsMeters':samples,'foundationSampleCount':len(samples) if samples is not None else (0 if terraces is not None else 4),
            'terraceDropsMeters':terraces,'terraceSegmentLengthsMeters':terrace_lengths,
            'terraceBreakFractions':terrain.get('terraceBreaks'),'terraceStepCount':2 if terraces is not None else 0,
            'cliffArcadeEvidence':cliff_arcade_evidence,
            'stairSideWallCount':retaining_count,'stairSideWallGeometricOnly':True,
            'approachTerrainModel':'SUPPLIED_MEASURED_APPROACH' if approach_distance is not None else
                ('SUPPLIED_APPROACH_GRADE' if terraces is not None else 'EXTRAPOLATED_FRONT_PLANE'),
            'approachMeasuredDistanceMeters':approach_distance,
            'approachMeasuredEndDropMeters':terrain.get('approachDrop'),
            'soilPressureVerified':False,
            'floorElevationMeters':0.,'minimumTreadClearanceMeters':min_clearance,
            'approachRiserRangeMeters':[riser-cross_delta,riser+cross_delta],
            'entranceRunMeters':run,'entranceRiserCount':count+1,'entranceTreadCount':count,
            'entranceRiserMeters':riser,'entranceTreadMeters':tread,
            'entranceLandingMeters':landing,'approachDropMeters':approach_drop,
            'terrainSamplesRequired':True,'terrainRuntimeVerified':False,
            'loadCapacityVerified':False}
    # [별관 증축] 본채 뒤쪽에 지붕 있는 통로와 독립실을 연결한다.
    annex_evidence=None
    if annex is not None:
        aw,ad,cl=(float(annex[key]) for key in ('width','depth','corridorLength'))
        ahw=aw/2
        corridor_half=.60
        t=.22
        start=hd+cl
        end=start+ad
        room_h=2.50
        corridor_h=2.24
        # 동일 바닥 높이의 단일 또는 복수 별관. 기존 압출·재질·내보내기 경로를 공유한다.
        centers=(-.30*w,.30*w) if twin_annex else (0.,)
        rx=corridor_half+t+.10
        rise_annex=min(.90,ahw*.42)
        outer=ahw+.22
        edge=room_h-.10
        for wing,cx in enumerate(centers):
            suffix=('_%d'%wing) if twin_annex else ''
            prism('Architecture_AnnexCorridorFoundation'+suffix,
                  [(cx-corridor_half-t,-.26),(cx+corridor_half+t,-.26),
                   (cx+corridor_half+t,0.),(cx-corridor_half-t,0.)],hd,start,stone)
            prism('Architecture_AnnexFoundation'+suffix,
                  [(cx-ahw,-.26),(cx+ahw,-.26),(cx+ahw,0.),(cx-ahw,0.)],start,end,stone)
            for side,x0,x1 in (('Left',cx-corridor_half-t,cx-corridor_half),
                                ('Right',cx+corridor_half,cx+corridor_half+t)):
                inward=twin_annex and ((cx<0. and side=='Right') or (cx>0. and side=='Left'))
                if inward:
                    # 안뜰을 향한 폭 1m·높이 2.10m의 실제 옆문.
                    mid=(hd+start)/2
                    for part,y0,y1,z0,z1 in (
                            ('Front',hd,mid-.50,0.,corridor_h),
                            ('Back',mid+.50,start,0.,corridor_h),
                            ('Lintel',mid-.50,mid+.50,2.10,corridor_h)):
                        prism('Architecture_AnnexCourtyardDoor_'+side+'_'+part+suffix,
                              [(x0,z0),(x1,z0),(x1,z1),(x0,z1)],y0,y1,wall)
                else:
                    prism('Architecture_AnnexCorridorWall_'+side+suffix,
                          [(x0,0.),(x1,0.),(x1,corridor_h),(x0,corridor_h)],hd,start,wall)
            prism('Architecture_AnnexCorridorRoof'+suffix,
                  [(cx-rx,corridor_h),(cx,corridor_h+.22),(cx+rx,corridor_h),
                   (cx+rx,corridor_h+.10),(cx,corridor_h+.32),(cx-rx,corridor_h+.10)],hd,start,roof)
            prism('Architecture_AnnexFrontWall'+suffix,
                  [(cx-ahw,0.),(cx-corridor_half,0.),(cx-corridor_half,2.16),(cx+corridor_half,2.16),
                   (cx+corridor_half,0.),(cx+ahw,0.),(cx+ahw,room_h),(cx-ahw,room_h)],start,start+t,wall)
            for side,x0,x1 in (('Left',cx-ahw,cx-ahw+t),('Right',cx+ahw-t,cx+ahw)):
                prism('Architecture_AnnexSideWall_'+side+suffix,
                      [(x0,0.),(x1,0.),(x1,room_h),(x0,room_h)],start+t,end-t,wall)
            window_half=.42
            for name,x0,x1,z0,z1 in (
                    ('Left',cx-ahw,cx-window_half,0.,room_h),('Right',cx+window_half,cx+ahw,0.,room_h),
                    ('Sill',cx-window_half,cx+window_half,0.,1.0),('Lintel',cx-window_half,cx+window_half,1.90,room_h)):
                prism('Architecture_AnnexBackWall_'+name+suffix,
                      [(x0,z0),(x1,z0),(x1,z1),(x0,z1)],end-t,end,wall)
            prism('Architecture_AnnexRoof'+suffix,[(cx-outer,edge),(cx,room_h+rise_annex),(cx+outer,edge),
                  (cx+outer,edge+.12),(cx,room_h+rise_annex+.12),(cx-outer,edge+.12)],start,end+.22,roof)
            for side,y0,y1 in (('Front',start,start+t),('Back',end-t,end)):
                prism('Architecture_AnnexGable_'+side+suffix,
                      [(cx-ahw,room_h),(cx+ahw,room_h),(cx,room_h+rise_annex)],y0,y1,wall)
        courtyard_width=None
        if twin_annex:
            courtyard_width=centers[1]-centers[0]-aw
            # 앞쪽 통로 사이와 뒤쪽 별관 사이의 바닥을 같은 높이로 연결한다.
            for name,x0,x1,y0,y1 in (
                    ('Approach',centers[0]+corridor_half+t,centers[1]-corridor_half-t,hd,start),
                    ('Open',centers[0]+ahw,centers[1]-ahw,start,end)):
                prism('Architecture_AnnexCourtyard_'+name,
                      [(x0,-.12),(x1,-.12),(x1,0.),(x0,0.)],y0,y1,stone)
        annex_evidence={'rearAnnexCount':len(centers),'layout':'TWIN_COURTYARD' if twin_annex else 'SINGLE',
            'corridorLengthMeters':cl,'corridorClearWidthMeters':1.20,
            'doorClearHeightMeters':2.16,'annexWidthMeters':aw,'annexDepthMeters':ad,
            'annexClearFloorAreaSquareMeters':(aw-2*t)*(ad-2*t),
            'courtyardClearWidthMeters':courtyard_width,
            'courtyardRoofClearWidthMeters':courtyard_width-.44 if twin_annex else None,
            'courtyardOpenAreaSquareMeters':courtyard_width*ad if twin_annex else None,
            'courtyardSideDoorCount':2 if twin_annex else 0,
            'floorElevationMeters':0.,'rearWindowOpeningMeters':[.84,.90],
            'runtimeTraversalVerified':False,'collisionVerified':False}
    # [연결부 보강] 기초에 닿는 네 모서리 부재와 처마 아래 연속 둘레 띠.
    # 벽 안쪽 접합면만 사용하고 원래 외곽과 문·창의 빈 공간을 유지한다.
    bracing_evidence=None
    if spec.get('structuralBracing',False):
        ix,iy=hw-thickness,hd-thickness
        projection=.18
        beam_height=.22
        beam_bottom=h-beam_height
        clearance=[]
        for side,a,b,z0,z1 in openings:
            span=ix if side in ('FRONT','BACK') else iy
            gap=min(a+span-projection,span-projection-b)
            if gap<=.02 or beam_bottom-z1<=.02:
                raise RuntimeError('BUILDING_BRACING_OPENING_CLEARANCE')
            clearance.append(min(gap,beam_bottom-z1))
        brace_mat=timber if spec.get('roofForm','AUTO')=='AUTO' else stone
        # 앞뒤 띠와 양 측면 띠는 모서리에서 면으로 맞닿도록 길이를 분리한다.
        for side,y0,y1 in (('Front',-iy,-iy+projection),('Back',iy-projection,iy)):
            prism('Architecture_TieBeam_'+side,
                  [(-ix,beam_bottom),(ix,beam_bottom),(ix,h),(-ix,h)],y0,y1,brace_mat)
        for side,x0,x1 in (('Left',-ix,-ix+projection),('Right',ix-projection,ix)):
            prism('Architecture_TieBeam_'+side,
                  [(-iy+projection,beam_bottom),(iy-projection,beam_bottom),
                   (iy-projection,h),(-iy+projection,h)],x0,x1,brace_mat,True)
        for sx in (-1,1):
            x0,x1=(-ix,-ix+projection) if sx<0 else (ix-projection,ix)
            for sy in (-1,1):
                y0,y1=(-iy,-iy+projection) if sy<0 else (iy-projection,iy)
                prism('Architecture_CornerBrace_%d_%d'%(sx,sy),
                      [(x0,0.),(x1,0.),(x1,beam_bottom),(x0,beam_bottom)],y0,y1,brace_mat)
        bracing_evidence={'method':'CONNECTED_INTERIOR_PERIMETER_TIE_AND_CORNER_POSTS',
            'tieBeamCount':4,'cornerPostCount':4,'projectionMeters':projection,
            'tieHeightMeters':beam_height,'minimumOpeningClearanceMeters':min(clearance),
            'foundationContactZ':0.,'tieContactZ':beam_bottom,'eaveContactZ':h,
            'geometricConnectionOnly':True,'loadCapacityVerified':False,'runtimeVerified':False}
    # [실내 평면] 앞쪽 공용 홀, 뒤쪽 독립 방 두 개와 실제 벽체 개구부.
    # 동일한 닫힌 메시·미터 UV·재질을 모든 거리 단계에서 사용한다.
    interior=spec.get('interiorLayout','OPEN')
    interior_door_width=.96
    interior_door_height=2.10
    partition_half=.08
    interior_stair_clearance=None
    interior_route_evidence=None
    if interior=='TWO_ROOMS' and storeys==1:
        ix=hw-thickness
        iy=hd-thickness
        centers=(-ix/2,ix/2)
        # 두 출입구가 뚫린 하나의 연속 벽 단면(바닥까지 열린 문).
        profile=[(-ix,0.)]
        for center in centers:
            a=center-interior_door_width/2
            b=center+interior_door_width/2
            profile.extend(((a,0.),(a,interior_door_height),
                            (b,interior_door_height),(b,0.)))
        profile.extend(((ix,0.),(ix,level_h),(-ix,level_h)))
        prism('Architecture_InteriorDoorWall',profile,-partition_half,partition_half,wall)
        # 회전 압출은 X/Z 단면의 X를 -Y로 변환한다. 기존 외벽 안쪽까지만 연결.
        prism('Architecture_InteriorRoomDivider',
              [(-iy,0.),(-partition_half,0.),(-partition_half,level_h),(-iy,level_h)],
              -partition_half,partition_half,wall,True)
    stair_count=math.ceil(level_h/.18) if storeys>1 else 0
    stair_width=1.10
    if interior=='TWO_ROOMS' and storeys>1:
        # 계단은 기존 우측 위치를 그대로 사용. 좌측 두 방과 층별 공용 통로를 분리한다.
        ix=hw-thickness
        iy=hd-thickness
        divider_x=-.75  # 정면 중앙 출입구와 우측 계단을 침범하지 않는다.
        # 기존 계단 왼쪽 난간 바깥부터 칸막이까지의 유효 폭.
        stair_left=ix-.12-stair_width
        interior_stair_clearance=stair_left-.09-(divider_x+partition_half)
        for floor in range(storeys):
            z=floor*level_h
            top=z+level_h-(.18 if floor<storeys-1 else 0.)
            # 회전 압출의 단면 X는 실제 -Y. 양쪽 방 문은 각 층 바닥에서 시작한다.
            profile=[(-iy,z)]
            for center in (-iy/2,iy/2):
                a=center-interior_door_width/2
                b=center+interior_door_width/2
                profile.extend(((a,z),(a,z+interior_door_height),
                                (b,z+interior_door_height),(b,z)))
            profile.extend(((iy,z),(iy,top),(-iy,top)))
            prism('Architecture_InteriorCorridorWall_%d'%floor,profile,
                  divider_x-partition_half,divider_x+partition_half,wall,True)
            prism('Architecture_InteriorRoomDivider_%d'%floor,
                  [(-ix,z),(divider_x-partition_half,z),
                   (divider_x-partition_half,top),(-ix,top)],
                  -partition_half,partition_half,wall)
    if storeys>1:
        # 동일한 층고에서 계단 상하 공간을 연속 확보한다. 바닥은 실제 개구부가 있는 링 메시.
        step_run=.26
        step_rise=level_h/stair_count
        run=stair_count*step_run
        ix0,ix1=-hw+thickness,hw-thickness
        iy0,iy1=-hd+thickness,hd-thickness
        sx1=ix1-.12; sx0=sx1-stair_width
        sy1=run/2; sy0=-run/2
        outer_xy=[(ix0,iy0),(ix1,iy0),(ix1,iy1),(ix0,iy1)]
        hole_xy=[(sx0,sy0),(sx1,sy0),(sx1,sy1),(sx0,sy1)]
        for level in range(1,storeys):
            top_z=level*level_h
            base_z=top_z-level_h
            verts=[(x,y,z) for z in (top_z-.18,top_z) for x,y in outer_xy+hole_xy]
            polys=[]
            for i in range(4):
                j=(i+1)%4
                # 인덱스 0~3 외측 하단, 4~7 내측 하단, 8~11 외측 상단, 12~15 내측 상단.
                polys.extend(((i,i+4,j+4,j),(i+8,j+8,j+12,i+12),
                              (i,j,j+8,i+8),(i+4,i+12,j+12,j+4)))
            mesh_object('Architecture_StoreyFloor_%d'%level,verts,polys,timber)
            # 계단은 1개의 톱니 단면 메시. 경사진 하부로 바로 아래 층의 머리 공간 확보.
            x0=-sy1; x1=-sy0
            profile=[(x0,base_z-.10)]
            for step in range(stair_count):
                x=x0+step*step_run
                z=base_z+(step+1)*step_rise
                profile.extend(((x,z),(x+step_run,z)))
            profile[-1]=(x1,top_z)
            profile.append((x1,top_z-.30))
            prism('Architecture_StairFlight_%d'%level,profile,sx0,sx1,timber,True)
            # 개구부 긴 측면 난간과 경사진 계단 손잡이. 시작/도착 양쪽 통로는 열린 상태.
            for side in (sx0-.045,sx1+.045):
                for i in range(5):
                    x=x0+.10+(run-.20)*i/4
                    prism('Architecture_LandingPost_%d_%s_%d'%(level,'L' if side<sx0 else 'R',i),
                          [(x-.035,top_z),(x+.035,top_z),(x+.035,top_z+.95),(x-.035,top_z+.95)],
                          side-.035,side+.035,timber,True)
                prism('Architecture_LandingRail_%d_%s'%(level,'L' if side<sx0 else 'R'),
                      [(x0,top_z+.90),(x1,top_z+.90),(x1,top_z+.98),(x0,top_z+.98)],
                      side-.045,side+.045,timber,True)
            rail_x=sx0+.045
            # 계단 자체의 난간은 열린 면에만 두고 유효 보행 폭을 보존한다.
            for i in range(5):
                x=x0+.12+(run-.24)*i/4
                step=min(stair_count-1,int((x-x0)/step_run))
                tread_z=base_z+(step+1)*step_rise
                rail_z=base_z+(x-x0)*level_h/run+.96
                prism('Architecture_StairPost_%d_%d'%(level,i),
                      [(x-.025,tread_z),(x+.025,tread_z),(x+.025,rail_z),(x-.025,rail_z)],
                      rail_x-.025,rail_x+.025,timber,True)
            prism('Architecture_StairHandrail_%d'%level,
                  [(x0,base_z+.91),(x1,top_z+.91),(x1,top_z+.99),(x0,base_z+.99)],
                  rail_x-.04,rail_x+.04,timber,True)
    # 기존 실내 벽/문/계단 단면에서 이동 후보 좌표를 자동 산출한다.
    # 실제 메시 충돌이나 Roblox 경로 탐색 결과로 간주하지 않는다.
    if purpose=='HOUSE' and interior=='TWO_ROOMS':
        ix,iy=hw-thickness,hd-thickness
        nodes=[]
        edges=[]
        for floor in range(storeys):
            z=floor*level_h
            prefix='F%d_'%floor
            if storeys==1:
                nodes.append({'id':prefix+'Hall','pointMeters':[0.,-iy/2,z]})
                for tag,x in (('Left',-ix/2),('Right',ix/2)):
                    nodes.extend(({'id':prefix+tag+'Door','pointMeters':[x,0.,z]},
                                  {'id':prefix+tag+'Room','pointMeters':[x,iy/2,z]}))
                    edges.extend(({'from':prefix+'Hall','to':prefix+tag+'Door','widthMeters':interior_door_width},
                                  {'from':prefix+tag+'Door','to':prefix+tag+'Room','widthMeters':interior_door_width}))
            else:
                corridor_x=(divider_x+partition_half+sx0-.09)/2
                front_y=(iy0+sy0)/2
                rear_y=(iy1+sy1)/2
                stair_x=(sx0+sx1)/2
                nodes.extend(({'id':prefix+'Front','pointMeters':[corridor_x,front_y,z]},
                              {'id':prefix+'Rear','pointMeters':[corridor_x,rear_y,z]},
                              {'id':prefix+'StairFront','pointMeters':[stair_x,front_y,z]},
                              {'id':prefix+'StairRear','pointMeters':[stair_x,rear_y,z]}))
                edges.extend(({'from':prefix+'Front','to':prefix+'StairFront','widthMeters':sy0-iy0},
                              {'from':prefix+'Rear','to':prefix+'StairRear','widthMeters':iy1-sy1}))
                for tag,y in (('Front',-iy/2),('Rear',iy/2)):
                    room_x=(-ix+divider_x-partition_half)/2
                    nodes.extend(({'id':prefix+tag+'Junction','pointMeters':[corridor_x,y,z]},
                                  {'id':prefix+tag+'Door','pointMeters':[divider_x,y,z]},
                                  {'id':prefix+tag+'Room','pointMeters':[room_x,y,z]}))
                    edges.extend(({'from':prefix+tag,'to':prefix+tag+'Junction','widthMeters':interior_stair_clearance},
                                  {'from':prefix+tag+'Junction','to':prefix+tag+'Door','widthMeters':min(interior_stair_clearance,interior_door_width)},
                                  {'from':prefix+tag+'Door','to':prefix+tag+'Room','widthMeters':interior_door_width}))
                edges.append({'from':prefix+'FrontJunction','to':prefix+'RearJunction','widthMeters':interior_stair_clearance})
                if floor>0:
                    # 기존 회전 압출은 +Y 후면에서 -Y 정면으로 상승한다.
                    edges.append({'from':'F%d_StairRear'%(floor-1),'to':prefix+'StairFront',
                                  'widthMeters':stair_width-.085,'kind':'STAIR',
                                  'riserMeters':step_rise,'treadMeters':step_run})
        interior_route_evidence={'method':'AUTHORED_PARTITION_DOOR_STAIR_GEOMETRY',
            'nodes':nodes,'undirectedEdges':edges,
            'minimumNominalWidthMeters':min(edge['widthMeters'] for edge in edges),
            'runtimeTraversalVerified':False,'collisionVerified':False,
            'coordinateSpace':'BUILDING_LOCAL_METERS'}
    rise=hw*(.95 if north else .48)
    overhang=.24 if north else .36
    outer=hw+overhang
    edge=h-rise*overhang/hw
    t=.13 if north else .18
    roof_form=spec.get('roofForm','AUTO')
    roof_type=roof_form if roof_form!='AUTO' else (
        'GATEHOUSE_PARAPET' if fort else 'CURVED_GABLE' if (hanok or ming or edo)
        else 'OPEN_COURTYARD' if maghreb else 'FLAT_PARAPET' if (swahili or omani) else 'HIP' if hip else 'GABLE')
    if roof_form=='DOME':
        # 복합 지붕: 직사각형 석조 슬래브의 원형 개구부와 속이 빈 돔을 정확히 연결.
        # 실존 사원이나 특정 시설의 복제품으로 승인하지 않는다.
        r=min(hw,hd)*.78
        t=.18
        ri=r-t
        dome_h=r*.72
        spring=h+t
        rise=t+dome_h
        count=roof_steps*4
        # 꼭짓점 각도까지 포함하여 직사각 외곽이 거리 단계마다 잘리지 않도록 한다.
        angles=sorted(set([2*math.pi*k/count for k in range(count)]+
                          [math.atan2(y,x)%(2*math.pi) for x in (-hw,hw) for y in (-hd,hd)]))
        # 정사각 또는 축 방향의 사실상 동일 각은 한 점으로 합친다.
        angles=[a for i,a in enumerate(angles) if i==0 or a-angles[i-1]>1e-8]
        n=len(angles)
        rays=[(math.cos(a),math.sin(a)) for a in angles]
        perimeter=[(u*min(hw/max(abs(u),1e-12),hd/max(abs(v),1e-12)),
                    v*min(hw/max(abs(u),1e-12),hd/max(abs(v),1e-12))) for u,v in rays]
        inner=[(ri*u,ri*v) for u,v in rays]
        verts=[(x,y,z) for z in (h,spring) for x,y in perimeter+inner]
        polys=[]
        for i in range(n):
            j=(i+1)%n
            polys.extend(((i,i+n,j+n,j),(i+2*n,j+2*n,j+3*n,i+3*n),
                          (i,j,j+2*n,i+2*n),(i+n,i+3*n,j+3*n,j+n)))
        mesh_object('Architecture_DomeSupportRoof',verts,polys,stone)
        # 양쪽 곡면과 하나씩의 꼭짓점, 하단 연결 띠로 닫힌 돔 셸을 만든다.
        rings=roof_steps
        verts=[];polys=[]
        for radius,height in ((r,dome_h),(ri,dome_h-t)):
            for k in range(rings):
                a=math.pi*k/(2*rings)
                verts.extend((radius*math.cos(a)*u,radius*math.cos(a)*v,
                              spring+height*math.sin(a)) for u,v in rays)
            verts.append((0.,0.,spring+height))
        stride=rings*n+1
        for layer in range(2):
            off=layer*stride
            for k in range(rings-1):
                for i in range(n):
                    j=(i+1)%n
                    face=(off+k*n+i,off+k*n+j,off+(k+1)*n+j,off+(k+1)*n+i)
                    polys.append(face if layer==0 else tuple(reversed(face)))
            for i in range(n):
                face=(off+(rings-1)*n+i,off+(rings-1)*n+(i+1)%n,off+stride-1)
                polys.append(face if layer==0 else tuple(reversed(face)))
        for i in range(n):
            j=(i+1)%n
            polys.append((i,stride+i,stride+j,j))
        mesh_object('Architecture_HollowDomeRoof',verts,polys,stone)
    elif roof_form=='BARREL_VAULT':
        # 연속 아치 단면을 건물 깊이만큼 압출. 양쪽 끝벽과 내부 천장 공간을 유지.
        t=.18
        rise=hw*.65
        steps=roof_steps*2
        arc=[(hw*math.cos(math.pi*(1-k/steps)),
              h+rise*math.sin(math.pi*(1-k/steps))) for k in range(steps+1)]
        arc[0]=(-hw,h);arc[-1]=(hw,h)
        profile=arc+[(x,z+t) for x,z in reversed(arc)]
        prism('Architecture_BarrelVaultRoof',profile,-hd,hd,stone)
        gable=[(-hw,h),(hw,h)]+list(reversed(arc[1:-1]))
        for side,y0,y1 in (('Front',-hd,-hd+thickness),('Back',hd-thickness,hd)):
            prism('Architecture_VaultEndWall_'+side,gable,y0,y1,wall)
    elif fort:
        # 방어용 관문 건축의 두꺼운 외벽, 상부 석조 슬래브, 연속 흉벽과 개별 치형.
        rise=.18
        prism('Architecture_GatehouseRoof',[(-hw,h-.12),(hw,h-.12),(hw,h+.18),(-hw,h+.18)],-hd,hd,stone)
        for side,y0,y1 in (('Front',-hd,-hd+.36),('Back',hd-.36,hd)):
            prism('Architecture_GatehouseParapet_'+side,[(-hw,h+.18),(hw,h+.18),(hw,h+.58),(-hw,h+.58)],y0,y1,stone)
            n=max(3,math.floor(w/.95))
            for k in range(n):
                x=-hw+(k+.5)*w/n
                half=min(.26,w/n*.28)
                prism('Architecture_GatehouseCoping_'+side+'_'+str(k),[(x-half,h+.58),(x+half,h+.58),(x+half-.035,h+.94),(x-half+.035,h+.94)],y0,y1,stone)
        for side,x0,x1 in (('Left',-hw,-hw+.36),('Right',hw-.36,hw)):
            prism('Architecture_GatehouseParapet_'+side,[(-hd+.36,h+.18),(hd-.36,h+.18),(hd-.36,h+.58),(-hd+.36,h+.58)],x0,x1,stone,True)
            n=max(2,math.floor((d-.72)/.95))
            for k in range(n):
                x=-hd+.36+(k+.5)*(d-.72)/n
                half=min(.26,(d-.72)/n*.28)
                prism('Architecture_GatehouseCoping_'+side+'_'+str(k),[(x-half,h+.58),(x+half,h+.58),(x+half-.035,h+.94),(x-half+.035,h+.94)],x0,x1,stone,True)
    elif hanok or ming or edo:
        # 기와의 연속 곡면 단면: 처마 끝에서 들림, 중앙 용마루, 측면 처마 연장.
        overhang=.85 if ming else .44 if edo else .68
        outer=hw+overhang
        rise=hw*(.64 if ming else .50 if edo else .52)
        curve=1.55 if ming else 1.10 if edo else 1.35
        corner_lift=.34 if ming else .025 if edo else .16
        eave_lift=.24 if ming else .025 if edo else .19
        t=.14
        def roof_z(x):
            q=abs(x)/hw
            return h+rise*(max(0.,1-q)**curve)+eave_lift*(max(0.,q-1)*hw/overhang)**2
        section=sorted(set([-outer,-hw,0.,hw,outer]+[outer*i/roof_steps for i in range(-roof_steps,roof_steps+1)]))
        # 각 구간은 볼록 곡선이다. 중점 현 오차의 두 배는 구간 최대 현 오차의 상한이다.
        # 지붕 단면 및 처마 모서리 곡률에 각각 허용값 절반을 배정한다.
        def section_error(a,b):
            mid=(a+b)*.5
            return 2.*max(abs((roof_z(a)+roof_z(b))*.5-roof_z(mid)),
                          abs((roof_z(a)+roof_z(b))*.5-roof_z(mid)+corner_lift*(b-a)**2/(4*outer*outer)))
        for _ in range(10):
            refine=[(a+b)*.5 for a,b in zip(section,section[1:]) if section_error(a,b)>silhouette_limit*.5]
            if not refine:break
            section=sorted(set(section+refine))
            if len(section)>257:raise RuntimeError('BUILDING_LOD_ROOF_SECTION_BUDGET')
        x_error=max(section_error(a,b) for a,b in zip(section,section[1:]))
        # 처마 연장부의 y 방향 이차 곡선도 같은 오차 한도로 분할한다.
        edge_segments=max(1,math.ceil(math.sqrt(corner_lift/silhouette_limit)))
        if edge_segments>32:raise RuntimeError('BUILDING_LOD_ROOF_EDGE_BUDGET')
        rows=sorted(set([-hd-overhang*i/edge_segments for i in range(edge_segments+1)]+[0.]+
                        [hd+overhang*i/edge_segments for i in range(edge_segments+1)]))
        y_error=corner_lift/(4*edge_segments**2)
        if x_error+y_error>silhouette_limit+1e-9:
            raise RuntimeError('BUILDING_LOD_ROOF_SILHOUETTE_LIMIT')
        silhouette_evidence.update(curvedRoofSectionErrorBoundMeters=x_error+y_error,
            curvedRoofSectionSamples=len(section),curvedRoofRowSamples=len(rows))
        # 실제 지붕 두께를 유지하며 외측 처마 모서리만 위로 들어 올린다.
        base=[(x,y,roof_z(x)+corner_lift*(max(0.,abs(y)-hd)/overhang)**2*(abs(x)/outer)**2)
              for y in rows for x in section]
        m=len(section);n=len(base)
        verts=base+[(x,y,z+t) for x,y,z in base]
        polys=[]
        for j in range(len(rows)-1):
            for i in range(m-1):
                k=j*m+i
                face=(k,k+1,k+m+1,k+m)
                polys.extend((tuple(reversed(face)),tuple(q+n for q in face)))
        rim=list(range(m))+[j*m+m-1 for j in range(1,len(rows))]+list(range(n-2,n-m-1,-1))+[j*m for j in range(len(rows)-2,0,-1)]
        polys.extend((a,b,b+n,a+n) for a,b in zip(rim,rim[1:]+rim[:1]))
        mesh_object('Architecture_RegionalCurvedRoof',verts,polys,roof)
        inner=[x for x in section if -hw<=x<=hw]
        gable=[(-hw,h),(hw,h)]+[(x,roof_z(x)) for x in reversed(inner[1:-1])]
        for side,y0,y1 in (('Front',-hd,-hd+thickness),('Back',hd-thickness,hd)):
            prism('Architecture_HanokGable_'+side,gable,y0,y1,wall)
        # 처마 밑 서까래와 보: 실제 길이 및 위치, 문과 창 개구부 보존.
        rafter_count=max(4,math.ceil(d/{'NEAR':.55,'MID':.82,'FAR':1.10}[lod]))
        for i in range(rafter_count):
            y=-hd+.20+(d-.40)*i/(rafter_count-1)
            for sign in (-1,1):
                a,b=sorted((sign*(hw-.24),sign*outer))
                prism('Architecture_Rafter_%d_%s'%(i,'L' if sign<0 else 'R'),
                      [(a,roof_z(a)-.13),(b,roof_z(b)-.13),(b,roof_z(b)),(a,roof_z(a))],
                      y-.045,y+.045,timber)
    elif maghreb:
        # 지붕을 닫지 않은 중앙 중정: 안쪽으로 경사진 네 구역의 연속 링 메시.
        cx=min(hw*.40,hw-thickness-1.05)
        cy=min(hd*.40,hd-thickness-1.05)
        rise=.12
        outer_xy=[(-hw,-hd),(hw,-hd),(hw,hd),(-hw,hd)]
        inner_xy=[(-cx,-cy),(cx,-cy),(cx,cy),(-cx,cy)]
        base=[(x,y,h) for x,y in outer_xy]+[(x,y,h-.10) for x,y in inner_xy]
        verts=base+[(x,y,z+.16) for x,y,z in base]
        polys=[]
        for i in range(4):
            j=(i+1)%4
            polys.extend(((i,i+4,j+4,j),(i+8,j+8,j+12,i+12),
                          (i,j,j+8,i+8),(i+4,i+12,j+12,j+4)))
        mesh_object('Architecture_OpenCourtyardRoof',verts,polys,roof)
        # 안쪽 아케이드의 받침 기둥과 아치: 중앙 중정과 둘레 보행 공간은 열린 상태.
        span=2*cx;spring=h-.78;radius=min(span/4,.55)
        for sign in (-1,1):
            y=sign*cy
            for i,x in enumerate((-cx,0.,cx)):
                prism('Architecture_CourtyardPier_%s_%d'%(sign,i),
                      [(x-.11,0.),(x+.11,0.),(x+.11,spring),(x-.11,spring)],
                      y-.11,y+.11,stone)
            for i,x in enumerate((-cx/2,cx/2)):
                half=cx/2
                # 반타원 곡선으로 기둥 안쪽부터 연속된 아치 개구부.
                a=half-.11
                if a<=.04:continue
                courtyard_steps={'NEAR':16,'MID':12,'FAR':8}[lod]
                arc=[(x+a*math.cos(math.pi*(1-k/courtyard_steps)),spring+radius*math.sin(math.pi*(1-k/courtyard_steps))) for k in range(courtyard_steps+1)]
                arc[0]=(x-a,spring);arc[-1]=(x+a,spring)
                prism('Architecture_CourtyardArcade_%s_%d'%(sign,i),
                      [(x-half,spring)]+arc+[(x+half,spring),(x+half,h-.10),(x-half,h-.10)],y-.11,y+.11,stone)
        for sign in (-1,1):
            x=sign*cx
            prism('Architecture_CourtyardSideBeam_'+str(sign),
                  [(-cy,h-.34),(cy,h-.34),(cy,h-.10),(-cy,h-.10)],x-.11,x+.11,stone,True)
        for side,y0,y1 in (('Front',-hd,-hd+.22),('Back',hd-.22,hd)):
            prism('Architecture_CourtyardParapet_'+side,[(-hw,h+.16),(hw,h+.16),(hw,h+.66),(-hw,h+.66)],y0,y1,wall)
        for side,x0,x1 in (('Left',-hw,-hw+.22),('Right',hw-.22,hw)):
            prism('Architecture_CourtyardParapet_'+side,[(-hd+.22,h+.16),(hd-.22,h+.16),(hd-.22,h+.66),(-hd+.22,h+.66)],x0,x1,wall,True)
    elif swahili or omani:
        # 평지붕은 배수 경사가 있는 슬래브와 열린 배수구, 낮은 석조 난간.
        rise=.10
        prism('Architecture_FlatRoof',[(-hd,h-.04),(hd,h-.04),(hd,h+.10),(-hd,h+.20)],-hw,hw,roof,True)
        for side,y0,y1 in (('Front',-hd,-hd+.23),('Back',hd-.23,hd)):
            spans=[(-hw,hw)] if side=='Back' else [(-hw,-.14),(.14,hw)]
            for k,(a,b) in enumerate(spans):
                prism('Architecture_Parapet_'+side+'_'+str(k),[(a,h+.06),(b,h+.06),(b,h+.68),(a,h+.68)],y0,y1,wall)
        for side,x0,x1 in (('Left',-hw,-hw+.23),('Right',hw-.23,hw)):
            prism('Architecture_Parapet_'+side,[(-hd+.23,h+.06),(hd-.23,h+.06),(hd-.23,h+.68),(-hd+.23,h+.68)],x0,x1,wall,True)
    elif hip:
        # 네 방향 경사와 실제 지붕 두께. 정사각 평면은 단일 꼭짓점으로 수렴.
        overhang=.85 if malabar else 1.05 if caribbean else overhang
        ox,oy=hw+overhang,hd+overhang
        pitch=.78 if malabar else .45 if caribbean else .48
        short=min(hw,hd);rise=short*pitch;edge=h-overhang*pitch
        ridge_half=abs(hw-hd)
        perimeter=[(-ox,-oy,edge),(ox,-oy,edge),(ox,oy,edge),(-ox,oy,edge)]
        if ridge_half<1e-7:
            base=perimeter+[(0.,0.,h+rise)]
            slopes=[(0,1,4),(1,2,4),(2,3,4),(3,0,4)]
        elif hd>hw:
            base=perimeter+[(0.,-ridge_half,h+rise),(0.,ridge_half,h+rise)]
            slopes=[(0,1,4),(1,2,5,4),(2,3,5),(3,0,4,5)]
        else:
            base=perimeter+[(-ridge_half,0.,h+rise),(ridge_half,0.,h+rise)]
            slopes=[(0,1,5,4),(1,2,5),(2,3,4,5),(3,0,4)]
        n=len(base)
        verts=base+[(x,y,z+t) for x,y,z in base]
        polys=[tuple(reversed(face)) for face in slopes]
        polys.extend(tuple(i+n for i in face) for face in slopes)
        polys.extend((i,(i+1)%4,(i+1)%4+n,i+n) for i in range(4))
        mesh_object('Architecture_HippedRoof',verts,polys,roof)
    else:
        if malay:
            overhang=.92;outer=hw+overhang;rise=hw*.82;edge=h-overhang*.82
        prism('Architecture_PitchedRoof',[(-outer,edge),(0.,h+rise),(outer,edge),
                 (outer,edge+t),(0.,h+rise+t),(-outer,edge+t)],-hd-overhang,hd+overhang,roof)
        for side,y0,y1 in (('Front',-hd,-hd+thickness),('Back',hd-thickness,hd)):
            prism('Architecture_Gable_'+side,[(-hw,h),(hw,h),(0.,h+rise)],y0,y1,wall)
    # 창대는 배수 경사와 드립 단면을 갖는 석재. 창의 빈 공간은 막지 않는다.
    for i,(side,a,b,z0,z1) in enumerate(openings):
        if z0==0. or i in balconies:continue
        if side=='FRONT':
            prism('Architecture_Sill_'+str(i),[(a-.055,z0-.12),(b+.055,z0-.12),(b+.055,z0),(a-.055,z0)],-hd-.11,-hd,stone)
        elif side=='BACK':
            prism('Architecture_Sill_'+str(i),[(a-.055,z0-.12),(b+.055,z0-.12),(b+.055,z0),(a-.055,z0)],hd,hd+.11,stone)
        else:
            y0,y1=(-hw-.11,-hw) if side=='LEFT' else (hw,hw+.11)
            prism('Architecture_Sill_'+str(i),[(-b-.055,z0-.12),(-a+.055,z0-.12),(-a+.055,z0),(-b-.055,z0)],y0,y1,stone,True)
    # [문화권 장식] 개구부에 맞춘 창틀과 실제 상층 출입 가능한 발코니.
    if regional and purpose=='HOUSE':
        for i,(side,a,b,z0,z1) in enumerate(openings):
            if z0==0.:continue
            rotate=side in ('LEFT','RIGHT')
            if rotate:
                a,b=-b,-a
                y0,y1=(-hw-.06,-hw+.045) if side=='LEFT' else (hw-.045,hw+.06)
            else:
                y0,y1=(-hd-.06,-hd+.045) if side=='FRONT' else (hd-.045,hd+.06)
            trim=timber if (north or hanok or ottoman or swahili or ming or edo or malabar or malay) else stone
            pieces=[(a-.045,a+.045,z0,z1),(b-.045,b+.045,z0,z1),
                    (a-.045,b+.045,z1-.045,z1+.045)]
            if i not in balconies:
                pieces.extend(((a,b,z0-.045,z0+.045),((a+b)/2-.026,(a+b)/2+.026,z0,z1)))
            if (hanok or ottoman or swahili or ming or edo or malabar or malay) and i not in balconies:
                divisions=8 if edo else 6 if ming else 4
                if lod=='MID':divisions=max(2,divisions-2)
                elif lod=='FAR':divisions=2
                for k in range(1,divisions):
                    if k==divisions//2:continue
                    x=a+(b-a)*k/divisions
                    pieces.append((x-.017,x+.017,z0,z1))
                crossbars=2 if edo or lod=='FAR' else 3 if lod=='MID' else 4
                for k in range(1,crossbars):
                    z=z0+(z1-z0)*k/crossbars
                    pieces.append((a,b,z-.017,z+.017))
            for k,(x0,x1,lo,hi) in enumerate(pieces):
                prism('Architecture_WindowFrame_%d_%d'%(i,k),
                      [(x0,lo),(x1,lo),(x1,hi),(x0,hi)],y0,y1,trim,rotate)
            if (north or caribbean) and side=='FRONT':
                # 철제 창 난간. 창 위쪽 채광부를 보존한다.
                for k in range(5):
                    x=a+(b-a)*k/4
                    prism('Architecture_WindowIron_%d_%d'%(i,k),
                          [(x-.012,z0),(x+.012,z0),(x+.012,z0+.48),(x-.012,z0+.48)],
                          -hd-.13,-hd-.10,iron)
                prism('Architecture_WindowIronTop_%d'%i,[(a,z0+.45),(b,z0+.45),(b,z0+.49),(a,z0+.49)],-hd-.14,-hd-.09,iron)
            if i in balconies:
                left,right=a-.22,b+.22
                front=-hd-.85
                railing=timber if ottoman else iron
                prism('Architecture_BalconyDeck_%d'%i,[(left,z0-.16),(right,z0-.16),(right,z0),(left,z0)],front,-hd,stone)
                for k in range(math.ceil((right-left)/.15)+1):
                    x=left+(right-left)*k/math.ceil((right-left)/.15)
                    prism('Architecture_BalconyIron_%d_%d'%(i,k),[(x-.014,z0),(x+.014,z0),(x+.014,z0+1.0),(x-.014,z0+1.0)],front,front+.035,railing)
                prism('Architecture_BalconyFrontRail_%d'%i,[(left,z0+.96),(right,z0+.96),(right,z0+1.01),(left,z0+1.01)],front-.01,front+.05,railing)
                for x in (left,right):
                    for k in range(1,6):
                        y=front+(-hd-front)*k/6
                        prism('Architecture_BalconySidePost_%d_%s_%d'%(i,'L' if x==left else 'R',k),
                              [(-y-.014,z0),(-y+.014,z0),(-y+.014,z0+1.0),(-y-.014,z0+1.0)],x-.017,x+.017,railing,True)
                    prism('Architecture_BalconySideRail_%d_%s'%(i,'L' if x==left else 'R'),
                          [(hd,z0+.96),(-front,z0+.96),(-front,z0+1.01),(hd,z0+1.01)],x-.025,x+.025,railing,True)
                for x in (left+.16,right-.16):
                    prism('Architecture_BalconyBracket_%d_%s'%(i,'L' if x<0 else 'R'),
                          [(hd,z0-.46),(-front+.12,z0-.16),(hd,z0-.16)],x-.07,x+.07,stone,True)
        if north:
            # 굴뚝은 속이 빈 석조 단면으로 제작. 실내 계단과 분리된 후면 외측.
            cx=hw*.57;cy=hd+.20;zbase=h-.65;ztop=h+rise+.42
            corners=[(cx-.24,cy-.30),(cx+.24,cy-.30),(cx+.24,cy+.30),(cx-.24,cy+.30)]
            inner=[(cx-.12,cy-.18),(cx+.12,cy-.18),(cx+.12,cy+.18),(cx-.12,cy+.18)]
            verts=[(x,y,z) for z in (zbase,ztop) for x,y in corners+inner]
            polys=[]
            for i in range(4):
                j=(i+1)%4
                polys.extend(((i,i+4,j+4,j),(i+8,j+8,j+12,i+12),
                              (i,j,j+8,i+8),(i+4,i+12,j+12,j+4)))
            mesh_object('Architecture_HollowChimney',verts,polys,wall)
        elif hanok or ottoman or ming or edo or malabar or malay:
            # 목조 입면: 기둥은 출입구·창 영역 밖, 상부 보의 연결을 실제 메시로 구성.
            for i,x in enumerate((-hw+.13,hw-.13,-w*.15,w*.15)):
                prism('Architecture_FacadePost_'+str(i),
                      [(x-.075,0.),(x+.075,0.),(x+.075,h),(x-.075,h)],-hd-.075,-hd+.045,timber)
            for level in range(1,storeys+1):
                z=level*level_h
                prism('Architecture_FacadeBeam_'+str(level),[(-hw,z-.20),(hw,z-.20),(hw,z),( -hw,z)],-hd-.09,-hd+.06,timber)
            if ming:
                # 무문자 현판과 지붕 받침의 층층이 연결된 목조 브래킷.
                z=min(h-.30,opening_h+.26)
                prism('Architecture_Plaque',[(-.65,z-.12),(.65,z-.12),(.65,z+.12),(-.65,z+.12)],-hd-.13,-hd-.06,timber)
                for i,x in enumerate((-hw+.25,-w*.15,w*.15,hw-.25)):
                    prism('Architecture_Bracket_'+str(i),
                          [(x-.10,h-.36),(x+.10,h-.36),(x+.10,h-.24),(x+.23,h-.12),(x+.23,h),(x-.23,h),(x-.23,h-.12),(x-.10,h-.24)],
                          -hd-.26,-hd+.035,timber)
            elif edo:
                # 처마를 받치는 가로 들보와 촘촘한 상점 격자창은 별개 구조로 유지.
                z=h-.23
                prism('Architecture_EdoEaveBeam',[(-hw-.18,z-.06),(hw+.18,z-.06),(hw+.18,z+.06),(-hw-.18,z+.06)],-hd-.30,-hd-.10,timber)
                for i,x in enumerate((-hw+.15,hw-.15)):
                    prism('Architecture_EdoSidePost_'+str(i),[(x-.075,0.),(x+.075,0.),(x+.075,z),(x-.075,z)],-hd-.28,-hd-.12,timber)
            elif malabar:
                # 깊은 현관 처마 아래의 회랑, 계단 없는 지상 출입구 확보.
                for i,x in enumerate((-hw+.22,-w*.16,w*.16,hw-.22)):
                    prism('Architecture_MalabarVerandaPost_'+str(i),[(x-.09,0.),(x+.09,0.),(x+.09,h-.30),(x-.09,h-.30)],-hd-.69,-hd-.51,timber)
                prism('Architecture_MalabarVerandaBeam',[(-hw,h-.37),(hw,h-.37),(hw,h-.22),(-hw,h-.22)],-hd-.72,-hd-.47,timber)
                prism('Architecture_MalabarVerandaFloor',[(-hw,-.13),(hw,-.13),(hw,0.),(-hw,0.)],-hd-.78,-hd,stone)
        elif omani:
            # 오만 주거의 깊은 돌출 창 격자와 문 양쪽 흙벽 보강 띠.
            for i,(side,a,b,z0,z1) in enumerate(openings):
                if side!='FRONT' or z0==0.:continue
                for k in range(1,4):
                    x=a+(b-a)*k/4
                    prism('Architecture_OmaniScreen_%d_%d'%(i,k),
                          [(x-.02,z0),(x+.02,z0),(x+.02,z1),(x-.02,z1)],-hd-.16,-hd-.08,timber)
                for z in (z0+(z1-z0)/3,z0+2*(z1-z0)/3):
                    prism('Architecture_OmaniScreenBeam_%d_%d'%(i,round(z*100)),
                          [(a,z-.02),(b,z-.02),(b,z+.02),(a,z+.02)],-hd-.17,-hd-.07,timber)
            for sign in (-1,1):
                x=sign*.73
                prism('Architecture_OmaniPortalPier_'+str(sign),
                      [(x-.10,0.),(x+.10,0.),(x+.085,opening_h+.10),(x-.085,opening_h+.10)],
                      -hd-.18,-hd+.015,stone)
        elif caribbean:
            # 열대 식민지 주택의 넓은 처마 아래 실제 현관 회랑 및 개방형 출입.
            veranda_y=-hd-.80
            beam_z=h-.45*.80-.13
            for i,x in enumerate((-hw+.18,-w*.16,w*.16,hw-.18)):
                prism('Architecture_CaribbeanGalleryPost_'+str(i),
                      [(x-.085,0.),(x+.085,0.),(x+.085,beam_z),(x-.085,beam_z)],
                      veranda_y-.085,veranda_y+.085,timber)
            prism('Architecture_CaribbeanGalleryBeam',[(-hw,beam_z),(hw,beam_z),(hw,beam_z+.13),(-hw,beam_z+.13)],veranda_y-.10,veranda_y+.10,timber)
            prism('Architecture_CaribbeanGalleryFloor',[(-hw,-.15),(hw,-.15),(hw,0.),(-hw,0.)],-hd-.95,-hd,stone)
            for i,(side,a,b,z0,z1) in enumerate(openings):
                if side!='FRONT' or z0==0.:continue
                # 벽면을 따라 열린 두 짝 판재 셔터. 창 개구부는 남긴다.
                half=(b-a)/2
                for sign in (-1,1):
                    x0,x1=(a-half,a-.035) if sign<0 else (b+.035,b+half)
                    prism('Architecture_CaribbeanShutter_%d_%s'%(i,sign),
                          [(x0,z0),(x1,z0),(x1,z1),(x0,z1)],-hd-.075,-hd-.035,timber)
        elif swahili:
            # 조각 문틀을 둘러싼 작은 연속 양각. 실제 출입구는 열린 상태로 유지.
            for sign in (-1,1):
                x=sign*.69
                for i in range(8):
                    z=.16+i*.22
                    prism('Architecture_CarvedDoor_%s_%d'%('L' if sign<0 else 'R',i),
                          [(x-.085,z),(x,z-.075),(x+.085,z),(x,z+.075)],-hd-.07,-hd-.015,timber)
            for sign in (-1,1):
                x=sign*.69
                prism('Architecture_CarvedDoorJamb_'+str(sign),[(x-.10,0.),(x+.10,0.),(x+.10,opening_h),(x-.10,opening_h)],-hd-.035,-hd+.015,timber)
        elif iberian:
            # 출입구 양옆의 장식 타일 판. 창이나 통로와 겹치지 않는 하단 여유 공간.
            for sign in (-1,1):
                cx=sign*1.33
                prism('Architecture_AzulejoPanel_'+str(sign),
                      [(cx-.23,.18),(cx+.23,.18),(cx+.23,.83),(cx-.23,.83)],-hd-.025,-hd,ceramic)
    # 실제 공간을 비워둔 출입구 위의 보. 다른 창과 실내를 막지 않는다.
    if arched:
        # 실제 원호 개구부: 절개 상부만 벽과 동일 두께의 곡선 단면으로 채운다.
        # 출입구 원호와 쐐기석의 안쪽 현이 통로에 과도하게 침범하지 않도록 한다.
        arch_steps=max(arch_steps,math.ceil(math.pi/(2*math.acos(1-min(.5,silhouette_limit/arch_radius)))))
        arch_stones=max(arch_stones,math.ceil(math.pi/(2*math.acos(1-min(.5,silhouette_limit/arch_radius)))))
        silhouette_evidence['archInnerChordSagittaMeters']=max(
            arch_radius*(1-math.cos(math.pi/(2*arch_steps))),
            arch_radius*(1-math.cos(math.pi/(2*arch_stones))))
        angles=[math.pi*(1-i/arch_steps) for i in range(arch_steps+1)]
        arc=[(arch_radius*math.cos(a),arch_spring+arch_radius*math.sin(a)) for a in angles]
        arc[0],arc[-1]=(-arch_radius,arch_spring),(arch_radius,arch_spring)
        prism('Architecture_ArchSpandrel',arc+[(arch_radius,opening_cut_top),(-arch_radius,opening_cut_top)],
              -hd,-hd+thickness,wall)
        # 석재 아치 띠: 방사형 줄눈이 있는 쐐기석. 통로는 비워 둔다.
        outer_radius=.72
        for i in range(arch_stones):
            a0=math.pi*(1-i/arch_stones)-.006
            a1=math.pi*(1-(i+1)/arch_stones)+.006
            profile=[(r*math.cos(a),arch_spring+r*math.sin(a))
                     for r,a in ((arch_radius,a0),(arch_radius,a1),(outer_radius,a1),(outer_radius,a0))]
            prism('Architecture_ArchVoussoir_%02d'%i,profile,-hd-.17,-hd+.005,stone)
        if columns:
            # 주초, 테이퍼 몸체, 주두가 이어지는 회전 단면 메시.
            rings=((0.,.17),(.075,.17),(.11,.145),(.18,.115),
                   (arch_spring-.20,.095),(arch_spring-.13,.125),
                   (arch_spring-.07,.16),(arch_spring,.17))
            for sign in (-1,1):
                cx=sign*outer_radius; cy=-hd-.085
                count=max(column_sides,math.ceil(math.pi/math.acos(1-min(.5,silhouette_limit/.17))))
                column_sides=count
                silhouette_evidence['columnChordSagittaMeters']=.17*(1-math.cos(math.pi/count))
                verts=[(cx+r*math.cos(2*math.pi*i/count),cy+r*math.sin(2*math.pi*i/count),z)
                       for z,r in rings for i in range(count)]
                polys=[tuple(reversed(range(count)))]
                for j in range(len(rings)-1):
                    polys.extend((j*count+i,j*count+(i+1)%count,(j+1)*count+(i+1)%count,(j+1)*count+i)
                                 for i in range(count))
                polys.append(tuple(range((len(rings)-1)*count,len(rings)*count)))
                mesh_object('Architecture_ArchColumn_'+('Left' if sign<0 else 'Right'),verts,polys,stone)
    else:
        lintel_half=arch_radius+.09
        prism('Architecture_DoorLintel',[(-lintel_half,opening_h),(lintel_half,opening_h),(lintel_half,opening_h+.13),(-lintel_half,opening_h+.13)],-hd-.045,-hd,stone if fort else timber)
    # [용도별 구조] 주거 기본값과 문화권을 보존하며 실제 개구부/공간을 다르게 제작한다.
    if shop:
        for i,(side,a,b,z0,z1) in enumerate(openings):
            if side!='FRONT' or z0==0.:continue
            # 넓은 판매창에 맞춘 경사진 차양과 두 끝 받침.
            prism('Architecture_ShopCanopy_'+str(i),[(-.02,z1+.10),(.85,z1-.08),(.85,z1+.025),(-.02,z1+.205)],
                  a-.09,b+.09,timber,True)
            # 회전 압출의 가로 단면은 -Y 방향이므로 건물 정면으로 옮긴다.
            ASSET_OBJECTS[-1].location.y=-hd
            prism('Architecture_ShopCounter_'+str(i),[(a-.055,z0-.10),(b+.055,z0-.10),(b+.055,z0+.035),(a-.055,z0+.035)],-hd-.28,-hd+thickness+.20,timber)
            for x in (a+.09,b-.09):
                prism('Architecture_ShopCounterSupport_%d_%d'%(i,round(x*100)),[(x-.045,0.),(x+.045,0.),(x+.045,z0-.10),(x-.045,z0-.10)],-hd+.05,-hd+thickness+.15,timber)
    elif warehouse:
        # 하역구 중앙 동선을 비우고 좌우 벽에 붙은 높이별 적재 선반.
        for sign in (-1,1):
            x=sign*(hw-thickness-.42)
            for i,z in enumerate((.40,1.12,1.84)):
                prism('Architecture_WarehouseShelf_%s_%d'%(sign,i),[(x-.38,z-.07),(x+.38,z-.07),(x+.38,z),(x-.38,z)],-hd+thickness+.60,hd-thickness-.60,timber)
            for y in (-hd+thickness+.65,0.,hd-thickness-.65):
                for xx in (x-.33,x+.33):
                    prism('Architecture_WarehouseRack_%s_%d_%d'%(sign,round(y*100),round(xx*100)),[(xx-.045,0.),(xx+.045,0.),(xx+.045,1.92),(xx-.045,1.92)],y-.045,y+.045,timber)
        for x in (-arch_radius-.10,arch_radius+.10):
            prism('Architecture_LoadingJamb_'+str(x),[(x-.065,0.),(x+.065,0.),(x+.065,opening_h),(x-.065,opening_h)],-hd-.10,-hd+.02,timber)
    elif civic:
        # 일반 공공 회관의 독립 현관과 기둥·연속 보, 단일 내부 홀.
        y=-hd-.90
        z=h-.42
        for i,x in enumerate((-hw+.28,-w*.22,w*.22,hw-.28)):
            prism('Architecture_CivicPorticoPier_'+str(i),[(x-.14,0.),(x+.14,0.),(x+.115,z),(x-.115,z)],y-.14,y+.14,stone)
        prism('Architecture_CivicPorticoBeam',[(-hw,z),(hw,z),(hw,z+.20),(-hw,z+.20)],y-.16,-hd,stone)
        prism('Architecture_CivicPorticoRoof',[(hd,z+.20),(hd+1.12,z+.08),(hd+1.12,z+.20),(hd,z+.32)],-hw,hw,roof,True)
        prism('Architecture_CivicPorticoFloor',[(-hw,-.14),(hw,-.14),(hw,0.),(-hw,0.)],y-.23,-hd,stone)
        # 특정 국가 관청·실존 궁전으로 등록하는 것은 별도 역사/실물 증빙이 필요하다.
    elif fort:
        for x in (-arch_radius-.15,arch_radius+.15):
            prism('Architecture_GatehousePortalPier_'+str(x),[(x-.10,0.),(x+.10,0.),(x+.10,opening_h),(x-.10,opening_h)],-hd-.12,-hd+.06,stone)
    if malay:
        # 기존 외피와 바닥 전체를 올린 후, 독립 하중 지지 목조 기둥과 현관 계단을 연결한다.
        lift=1.24
        for obj in ASSET_OBJECTS:
            obj.location.z+=lift
        for i,x in enumerate((-hw+.32,0.,hw-.32)):
            for j,y in enumerate((-hd+.32,0.,hd-.32)):
                prism('Architecture_Stilt_%d_%d'%(i,j),
                      [(x-.105,0.),(x+.105,0.),(x+.085,lift-.20),(x-.085,lift-.20)],
                      y-.105,y+.105,timber)
        # 정면 중앙 현관 플랫폼과 여덟 단 연속 계단, 입구까지의 끊김 없는 연결.
        prism('Architecture_StiltLanding',[(-.67,lift-.15),(.67,lift-.15),(.67,lift),(-.67,lift)],-hd-.75,-hd,timber)
        count=8;run=.26;step_h=lift/count
        start=hd+.75+count*run
        profile=[(hd+.75,0.),(start,0.)]
        for k in range(count):
            x=start-k*run
            z=(k+1)*step_h
            profile.extend(((x,z),(x-run,z)))
        prism('Architecture_StiltEntranceStairs',profile,-.60,.60,timber,True)
        for sign in (-1,1):
            x=sign*.63
            for k in range(4):
                y=hd+.75+k*count*run/3
                z=lift*(1-(y-hd-.75)/(count*run))
                prism('Architecture_StiltStairPost_%s_%d'%(sign,k),
                      [(y-.025,z),(y+.025,z),(y+.025,z+.92),(y-.025,z+.92)],x-.025,x+.025,timber,True)
            prism('Architecture_StiltStairRail_'+str(sign),
                  [(hd+.75,lift+.87),(start,.87),(start,.97),(hd+.75,lift+.97)],x-.04,x+.04,timber,True)
    palace_evidence=None
    if palace is not None:
        # 기존 대전 뒤쪽의 개방 회랑과 두 개의 2층 별궁. 동일 기초 및 재질 사용.
        ww,wd,gd=(float(palace[key]) for key in ('wingWidth','wingDepth','galleryDepth'))
        centers=(-.30*w,.30*w)
        start=hd+gd
        end=start+wd
        t=.24
        floor_h=2.50
        upper_h=2*floor_h
        gallery_h=2.52
        gap=.60*w-ww
        prism('Architecture_PalaceGalleryFoundation',
              [(-hw,-.26),(hw,-.26),(hw,0.),(-hw,0.)],hd,start,stone)
        prism('Architecture_PalaceGalleryRoof',
              [(-start,gallery_h),(-hd,gallery_h+.30),(-hd,gallery_h+.44),(-start,gallery_h+.14)],
              -hw,hw,roof,True)
        for i,x in enumerate((-hw+.15,-gap/2-.12,gap/2+.12,hw-.15)):
            prism('Architecture_PalaceGalleryPier_%d'%i,
                  [(x-.10,0.),(x+.10,0.),(x+.10,gallery_h),(x-.10,gallery_h)],start-.30,start-.10,stone)
        prism('Architecture_PalaceCourtyardFloor',
              [(-gap/2,-.12),(gap/2,-.12),(gap/2,0.),(-gap/2,0.)],start,end,stone)
        stair_count=14
        stair_rise=floor_h/stair_count
        stair_start=start+t+1.0
        stair_end=end-t-1.10
        tread=(stair_end-stair_start)/(stair_count-1)
        for wing,cx in enumerate(centers):
            x0,x1=cx-ww/2,cx+ww/2
            ix0,ix1=x0+t,x1-t
            stair_left=ix1-1.05
            suffix='_%d'%wing
            prism('Architecture_PalaceWingFoundation'+suffix,
                  [(x0,-.26),(x1,-.26),(x1,0.),(x0,0.)],start,end,stone)
            # 정면 출입구와 상층 창을 연속 단면의 실제 빈 공간으로 제작.
            prism('Architecture_PalaceWingEntrance'+suffix,
                  [(x0,0.),(cx-.70,0.),(cx-.70,2.16),(cx+.70,2.16),(cx+.70,0.),
                   (x1,0.),(x1,upper_h),(x0,upper_h)],start,start+t,wall)
            for side,a,b in (('Left',x0,ix0),('Right',ix1,x1)):
                prism('Architecture_PalaceWingSide_'+side+suffix,
                      [(a,0.),(b,0.),(b,upper_h),(a,upper_h)],start+t,end-t,wall)
            for part,a,b,lo,hi in (
                    ('Left',x0,cx-.48,0.,upper_h),('Right',cx+.48,x1,0.,upper_h),
                    ('Base',cx-.48,cx+.48,0.,1.0),('Middle',cx-.48,cx+.48,1.90,3.50),
                    ('Top',cx-.48,cx+.48,4.40,upper_h)):
                prism('Architecture_PalaceWingRear_'+part+suffix,
                      [(a,lo),(b,lo),(b,hi),(a,hi)],end-t,end,wall)
            # 상층 슬래브의 계단 통로를 실제로 비우고 상단 착지 공간을 연결한다.
            for part,a,b,ya,yb in (
                    ('Main',ix0,stair_left,start+t,end-t),
                    ('Front',stair_left,ix1,start+t,stair_start),
                    ('Landing',stair_left,ix1,stair_end,end-t)):
                prism('Architecture_PalaceUpperFloor_'+part+suffix,
                      [(a,floor_h-.16),(b,floor_h-.16),(b,floor_h),(a,floor_h)],ya,yb,stone)
            # 회전 압출의 단면 좌표는 실제 -Y. 14개 단높이와 13개 디딤판.
            profile=[(-stair_start,0.),(-stair_end,0.),(-stair_end,floor_h)]
            for k in range(stair_count-1,0,-1):
                ya=stair_start+(k-1)*tread
                yb=stair_start+k*tread
                profile.extend(((-yb,k*stair_rise),(-ya,k*stair_rise)))
            prism('Architecture_PalaceWingStairs'+suffix,profile,stair_left,ix1,stone,True)
            # 위층 개구부의 열린 측면 및 앞쪽에 난간 설치, 상단 출구는 비운다.
            for i in range(5):
                y=stair_start+(stair_end-stair_start)*i/4
                prism('Architecture_PalaceUpperRailPost_%d'%i+suffix,
                      [(stair_left-.045,floor_h),(stair_left+.015,floor_h),
                       (stair_left+.015,floor_h+.95),(stair_left-.045,floor_h+.95)],y-.025,y+.025,timber)
            prism('Architecture_PalaceUpperSideRail'+suffix,
                  [(stair_left-.055,floor_h+.90),(stair_left+.025,floor_h+.90),
                   (stair_left+.025,floor_h+.97),(stair_left-.055,floor_h+.97)],stair_start,stair_end,timber)
            prism('Architecture_PalaceUpperFrontRail'+suffix,
                  [(stair_left,floor_h+.90),(ix1,floor_h+.90),(ix1,floor_h+.97),(stair_left,floor_h+.97)],
                  stair_start-.06,stair_start,timber)
            for x in (stair_left+.06,ix1-.06):
                prism('Architecture_PalaceUpperFrontPost_%d'%round(x*100)+suffix,
                      [(x-.025,floor_h),(x+.025,floor_h),(x+.025,floor_h+.95),(x-.025,floor_h+.95)],
                      stair_start-.06,stair_start-.01,timber)
            rise_wing=min(.95,ww*.24)
            outer=ww/2+.20
            edge=upper_h-.10
            prism('Architecture_PalaceWingRoof'+suffix,
                  [(cx-outer,edge),(cx,upper_h+rise_wing),(cx+outer,edge),
                   (cx+outer,edge+.12),(cx,upper_h+rise_wing+.12),(cx-outer,edge+.12)],start,end+.20,roof)
            for side,ya,yb in (('Front',start,start+t),('Rear',end-t,end)):
                prism('Architecture_PalaceWingGable_'+side+suffix,
                      [(x0,upper_h),(x1,upper_h),(cx,upper_h+rise_wing)],ya,yb,wall)
        palace_evidence={'centralHallCount':1,'galleryCount':1,'wingCount':2,'wingStoreys':2,
            'courtyardClearWidthMeters':gap,'galleryDepthMeters':gd,'wingFloorHeightMeters':floor_h,
            'wingStairRisers':stair_count,'wingStairRiserMeters':stair_rise,'wingStairTreadMeters':tread,
            'wingStairWidthMeters':1.05,'wingUpperLandingMeters':1.10,
            'runtimeTraversalVerified':False,'collisionVerified':False,'loadCapacityVerified':False}
    compound_evidence=None
    if compound is not None:
        # 관문 후면에서 연결되는 세 성벽과 두 모서리 탑. 안뜰과 탑 내부는 비운다.
        yd,tw=(float(compound[key]) for key in ('yardDepth','towerWidth'))
        rear=hd+yd
        tower_start=rear-tw
        tower_h=h+.65
        curtain_h=h-.45
        ct=.55
        tt=.38
        walk=compound.get('wallWalk',False)
        circuit=compound.get('wallCircuit',False)
        roof_access=compound.get('towerRoofAccess',False)
        if circuit:tower_h=curtain_h+2.35
        walk_evidence=None
        # 안뜰 바닥은 외부 지형과 독립된 기존 기초 높이로 유지.
        prism('Architecture_FortCourtyardFoundation',
              [(-hw,-.26),(hw,-.26),(hw,0.),(-hw,0.)],hd,rear,stone)
        curtain_spans=(('Left',-hw,-hw+ct,hd,tower_start),
                       ('Right',hw-ct,hw,hd,tower_start),
                       ('Rear',-hw+tw,hw-tw,rear-ct,rear))
        merlons=0
        for side,x0,x1,y0,y1 in curtain_spans:
            prism('Architecture_FortCurtain_'+side,
                  [(x0,0.),(x1,0.),(x1,curtain_h),(x0,curtain_h)],y0,y1,stone)
            merlon_base=curtain_h
            protected_walk=(walk and side=='Left') or circuit
            if protected_walk:
                # 보행판과 외측 흉벽을 분리하고 외곽 치형을 흉벽 위로 올린다.
                merlon_base+=.95
                pa,pb=(x1-.22,x1) if side=='Right' else (x0,x0+.22) if side=='Left' else (x0,x1)
                ya,yb=(y1-.22,y1) if side=='Rear' else (y0,y1)
                prism('Architecture_FortWalkOuterParapet'+('' if side=='Left' else '_'+side),
                      [(pa,curtain_h),(pb,curtain_h),(pb,merlon_base),(pa,merlon_base)],ya,yb,stone)
            along_y=side!='Rear'
            lo,hi=(y0,y1) if along_y else (x0,x1)
            n=max(2,math.floor((hi-lo)/.95))
            for k in range(n):
                center=lo+(k+.5)*(hi-lo)/n
                half=min(.25,(hi-lo)/n*.28)
                a,b=center-half,center+half
                if along_y:
                    ax,bx,ay,by=x0,x1,a,b
                else:
                    ax,bx,ay,by=a,b,y0,y1
                if protected_walk:
                    if side=='Left':ax,bx=x0,x0+.22
                    elif side=='Right':ax,bx=x1-.22,x1
                    else:ay,by=y1-.22,y1
                prism('Architecture_FortCurtainMerlon_%s_%d'%(side,k),
                      [(ax,merlon_base),(bx,merlon_base),(bx,merlon_base+.36),(ax,merlon_base+.36)],ay,by,stone)
                merlons+=1
        for side,x0,x1 in (('Left',-hw,-hw+tw),('Right',hw-tw,hw)):
            cx=(x0+x1)/2
            door=.45
            # 지상 출입구 보존, 순환 모드에서만 상층 개구부 생성.
            lower_top=curtain_h if circuit else tower_h
            prism('Architecture_FortTowerFront_'+side,
                  [(x0,0.),(cx-door,0.),(cx-door,2.10),(cx+door,2.10),
                   (cx+door,0.),(x1,0.),(x1,lower_top),(x0,lower_top)],tower_start,tower_start+tt,stone)
            if circuit:
                da,db=(x0+ct,x0+ct+1.10) if side=='Left' else (x1-ct-1.10,x1-ct)
                for tag,a,b,z0,z1 in (('Outer',x0,da,curtain_h,tower_h),
                        ('Inner',db,x1,curtain_h,tower_h),
                        ('Lintel',da,db,curtain_h+2.15,tower_h)):
                    prism('Architecture_FortTowerUpperFront_'+side+'_'+tag,
                          [(a,z0),(b,z0),(b,z1),(a,z1)],tower_start,tower_start+tt,stone)
                prism('Architecture_FortTowerWalkFloor_'+side,
                      [(x0,curtain_h-.18),(x1,curtain_h-.18),(x1,curtain_h),(x0,curtain_h)],tower_start,rear,stone)
            for edge,ax,bx,ay,by in (
                    ('Left',x0,x0+tt,tower_start+tt,rear-tt),
                    ('Right',x1-tt,x1,tower_start+tt,rear-tt),
                    ('Back',x0,x1,rear-tt,rear)):
                if circuit and ((side=='Left' and edge=='Right') or (side=='Right' and edge=='Left')):
                    da,db=rear-ct-1.10,rear-ct
                    for tag,ya,yb,z0,z1 in (('Front',ay,da,0.,tower_h),
                            ('Rear',db,by,0.,tower_h),('Base',da,db,0.,curtain_h),
                            ('Lintel',da,db,curtain_h+2.15,tower_h)):
                        prism('Architecture_FortTowerWall_'+side+'_'+edge+'_'+tag,
                              [(ax,z0),(bx,z0),(bx,z1),(ax,z1)],ya,yb,stone)
                else:
                    prism('Architecture_FortTowerWall_'+side+'_'+edge,
                          [(ax,0.),(bx,0.),(bx,tower_h),(ax,tower_h)],ay,by,stone)
            if roof_access:
                # 넓은 탑의 상층에서 지붕까지 두 직선 계단을 U자로 연결한다.
                # 상층 바닥과 기존 성벽 통과 동선은 보존하고 지붕 개구부만 분할한다.
                roof_z=tower_h+.18
                # 두 탑 모두 계단을 외벽 쪽에 두어 안쪽 성벽 출입구까지
                # 연속된 상층 보행 공간을 남긴다. 오른쪽 탑은 좌우 반전한다.
                a=x0+tt+.20 if side=='Left' else x1-tt-.20-1.88
                m=a+.94
                b=m+.94
                lower_a,lower_b=(a,m) if side=='Left' else (m,b)
                upper_a,upper_b=(m,b) if side=='Left' else (a,m)
                ya=tower_start+tt+1.05
                yb=ya+2.08
                yc=yb+1.05
                for tag,xa,xb,ys,ye in (('West',x0,a,tower_start,rear),
                        ('East',b,x1,tower_start,rear),
                        ('Front',a,b,tower_start,ya),('Back',a,b,yc,rear)):
                    prism('Architecture_FortTowerRoof_'+side+'_'+tag,
                          [(xa,tower_h),(xb,tower_h),(xb,roof_z),(xa,roof_z)],ys,ye,stone)
                rise_step=(roof_z-curtain_h)/15
                mid_z=curtain_h+7*rise_step
                # 첫 계단은 후면, 두 번째는 정면을 향해 올라간다.
                for flight,xa,xb,begin,end,z0,steps in (
                        ('Lower',lower_a,lower_b,ya,yb,curtain_h,7),
                        ('Upper',upper_a,upper_b,yb,ya,mid_z,8)):
                    profile=[(-begin,z0-.16),(-end,z0-.16),(-end,z0+steps*rise_step)]
                    for k in range(steps,0,-1):
                        y=begin+(end-begin)*(k-1)/steps
                        profile.append((-y,z0+k*rise_step))
                        if k>1:profile.append((-y,z0+(k-1)*rise_step))
                    prism('Architecture_FortTowerStair_'+side+'_'+flight,profile,xa,xb,stone,True)
                    # 양쪽 경사 난간은 착지 공간을 가로막지 않는다.
                    for i,x in enumerate((xa,xb)):
                        for k in (0,steps//2,steps-1):
                            y=begin+(end-begin)*(k+.5)/steps
                            z=z0+(k+1)*rise_step
                            prism('Architecture_FortTowerRailPost_%s_%s_%d_%d'%(side,flight,i,k),
                                  [(x-.025,z),(x+.025,z),(x+.025,z+.98),(x-.025,z+.98)],y-.025,y+.025,timber)
                        prism('Architecture_FortTowerStairRail_%s_%s_%d'%(side,flight,i),
                              [(-begin,z0+rise_step+.90),(-end,z0+steps*rise_step+.90),
                               (-end,z0+steps*rise_step+.98),(-begin,z0+rise_step+.98)],x-.035,x+.035,timber,True)
                prism('Architecture_FortTowerStairTurn_'+side,
                      [(a,mid_z-.18),(b,mid_z-.18),(b,mid_z),(a,mid_z)],yb,yc,stone)
                for tag,xa,xb,ys,ye in (('Left',a-.06,a,yb,yc),('Right',b,b+.06,yb,yc),
                        ('Back',a,b,yc-.06,yc)):
                    prism('Architecture_FortTowerTurnGuard_'+side+'_'+tag,
                          [(xa,mid_z),(xb,mid_z),(xb,mid_z+.95),(xa,mid_z+.95)],ys,ye,timber)
                # 지붕의 개구부 둘레 난간. 두 번째 계단의 정면 출구는 비워 둔다.
                for tag,xa,xb,ys,ye in (('Left',a-.06,a,ya,yc),('Right',b,b+.06,ya,yc),
                        ('Rear',a,b,yc,yc+.06),('Front',lower_a,lower_b,ya-.06,ya)):
                    prism('Architecture_FortTowerRoofOpeningGuard_'+side+'_'+tag,
                          [(xa,roof_z),(xb,roof_z),(xb,roof_z+.95),(xa,roof_z+.95)],ys,ye,stone)
            else:
                prism('Architecture_FortTowerRoof_'+side,
                      [(x0,tower_h),(x1,tower_h),(x1,tower_h+.18),(x0,tower_h+.18)],tower_start,rear,stone)
            for edge,ax,bx,ay,by in (
                    ('Front',x0,x1,tower_start,tower_start+tt),('Back',x0,x1,rear-tt,rear),
                    ('Left',x0,x0+tt,tower_start+tt,rear-tt),('Right',x1-tt,x1,tower_start+tt,rear-tt)):
                prism('Architecture_FortTowerParapet_'+side+'_'+edge,
                      [(ax,tower_h+.18),(bx,tower_h+.18),(bx,tower_h+(.18+.95 if roof_access else .58)),(ax,tower_h+(.18+.95 if roof_access else .58))],ay,by,stone)
                along_y=edge in ('Left','Right')
                lo,hi=(ay,by) if along_y else (ax,bx)
                n=max(2,math.floor((hi-lo)/.9))
                for k in range(n):
                    center=lo+(k+.5)*(hi-lo)/n
                    half=min(.22,(hi-lo)/n*.28)
                    xa,xb,ya,yb=(ax,bx,center-half,center+half) if along_y else (center-half,center+half,ay,by)
                    top=tower_h+(.18+.95 if roof_access else .58)
                    prism('Architecture_FortTowerMerlon_%s_%s_%d'%(side,edge,k),
                          [(xa,top),(xb,top),(xb,top+.36),(xa,top+.36)],ya,yb,stone)
                    merlons+=1
        if walk:
            # 순환 모드에서 좌우 동일 계단을 생성한다. 기존 단일 성벽 기본값은 보존한다.
            for wing in (('Left','Right') if circuit else ('Left',)):
                x0=-hw+ct if wing=='Left' else hw-ct
                direction=1 if wing=='Left' else -1
                x1=x0+direction*1.10
                x2=x1+direction*1.10
                suffix='' if wing=='Left' else '_Right'
                n=math.ceil(curtain_h/.18)
                riser=curtain_h/n
                y0=hd+1.10
                y1=tower_start-1.10
                tread=(y1-y0)/n
                prism('Architecture_FortWalkDeck'+suffix,
                      [(x0,curtain_h-.18),(x1,curtain_h-.18),(x1,curtain_h),(x0,curtain_h)],hd,tower_start,stone)
                for i in range(math.ceil((tower_start-hd)/1.5)):
                    y=hd+(i+.5)*(tower_start-hd)/math.ceil((tower_start-hd)/1.5)
                    prism('Architecture_FortWalkCorbel_%d'%i+suffix,
                          [(x0,curtain_h-.70),(x1-direction*.06,curtain_h-.18),(x0,curtain_h-.18)],y-.12,y+.12,stone)
                prism('Architecture_FortWalkLanding'+suffix,
                      [(x1,curtain_h-.18),(x2,curtain_h-.18),(x2,curtain_h),(x1,curtain_h)],y1,tower_start,stone)
                profile=[(-y0,0.),(-y1,0.),(-y1,curtain_h)]
                for k in range(n,0,-1):
                    ya=y0+(k-1)*tread
                    profile.append((-ya,k*riser))
                    if k>1:profile.append((-ya,(k-1)*riser))
                prism('Architecture_FortWalkStairs'+suffix,profile,min(x1,x2),max(x1,x2),stone,True)
                # 통로 난간은 계단 착지 쪽을 비우고, 계단 양측에는 경사 난간을 둔다.
                for k,(x,ya,yb) in enumerate(((x1,hd,y1),(x2,y1,tower_start))):
                    prism('Architecture_FortWalkGuard_%d'%k+suffix,
                          [(x-.04,curtain_h),(x+.04,curtain_h),(x+.04,curtain_h+.95),(x-.04,curtain_h+.95)],ya,yb,stone)
                # 상단 출구의 후면 개방부도 막되, 착지판과 성벽 사이의 횡단은 남긴다.
                prism('Architecture_FortWalkLandingRearGuard'+suffix,
                      [(x1,curtain_h),(x2,curtain_h),(x2,curtain_h+.95),(x1,curtain_h+.95)],tower_start-.08,tower_start,stone)
                for side,x in enumerate((x1,x2)):
                    for k in range(n):
                        if k%3 and k!=n-1:continue
                        y=y0+(k+.5)*tread
                        z=(k+1)*riser
                        prism('Architecture_FortWalkStairPost_%d_%d'%(side,k)+suffix,
                              [(x-.025,z),(x+.025,z),(x+.025,z+1.04),(x-.025,z+1.04)],y-.025,y+.025,timber)
                    prism('Architecture_FortWalkStairRail_%d'%side+suffix,
                          [(-y0,riser+.94),(-y1,curtain_h+.94),(-y1,curtain_h+1.02),(-y0,riser+1.02)],x-.035,x+.035,timber,True)
            if circuit:
                a,b=-hw+tw,hw-tw
                ya,yb=rear-ct-1.10,rear-ct
                prism('Architecture_FortRearWalkDeck',
                      [(a,curtain_h-.18),(b,curtain_h-.18),(b,curtain_h),(a,curtain_h)],ya,yb,stone)
                prism('Architecture_FortRearWalkGuard',
                      [(a,curtain_h),(b,curtain_h),(b,curtain_h+.95),(a,curtain_h+.95)],ya-.08,ya,stone)
                count=max(1,math.ceil((b-a)/1.5))
                for i in range(count):
                    x=a+(i+.5)*(b-a)/count
                    prism('Architecture_FortRearWalkCorbel_%d'%i,
                          [(-yb,curtain_h-.70),(-ya-.06,curtain_h-.18),(-yb,curtain_h-.18)],x-.12,x+.12,stone,True)
            walk_evidence={'accessibleCurtainCount':3 if circuit else 1,'connectedTowerCount':2 if circuit else 0,
                'courtyardStairCount':2 if circuit else 1,'towerUpperDoorHeightMeters':2.15 if circuit else None,
                'walkDeckWidthMeters':1.10,
                'stairWidthMeters':1.10,'stairRisers':n,'stairRiserMeters':riser,
                'stairTreadMeters':tread,'landingLengthMeters':1.10,
                'runtimeTraversalVerified':False,'collisionVerified':False,'loadCapacityVerified':False}
        compound_evidence={'towerCount':2,'curtainWallCount':3,'merlonCount':merlons,
            'courtyardDepthMeters':yd,'courtyardClearWidthMeters':w-2*tw,
            'towerClearWidthMeters':tw-2*tt,'towerDoorWidthMeters':.90,
            'towerDoorHeightMeters':2.10,'gatePassageWidthMeters':2*arch_radius,
            'roofAccessProvided':roof_access,'roofStairEvidence':({'towerCount':2,'risers':15,
                'riserMeters':2.53/15,'flightTreadMeters':[2.08/7,2.08/8],
                'stairWidthMeters':.94,'nominalStairClearWidthMeters':.87,'turnLandingMeters':1.05,
                'stairLayout':'MIRRORED_OUTER_WALL',
                'nominalInnerPassageWidthMeters':tw-2*tt-.20-1.88-.06,
                'frontApproachDepthMeters':1.05,'runtimeTraversalVerified':False}
                if roof_access else None),'wallWalkEvidence':walk_evidence,'runtimeTraversalVerified':False,'loadCapacityVerified':False}
    MODULE_PROVENANCE={'kind':'design','source':OPEN_SOURCE_MODULES['design'],
        'method':'NATIVE_ARCHITECTURAL_WALL_OPENINGS_AND_ROOF_SECTION',
        'buildingSpec':spec,'openingCount':len(openings),'wallThicknessMeters':thickness,
        'roofRiseMeters':rise,'roofType':roof_type,'roofForm':roof_form,
        'purpose':purpose,'entranceWidthMeters':2*arch_radius,
        'raisedFloorMeters':1.24 if malay else 0.,
        'courtyardOpenAreaM2':4*min(hw*.40,hw-thickness-1.05)*min(hd*.40,hd-thickness-1.05) if maghreb else 0.,
        'regionalDetails':regional,'balconyCount':len(balconies),
        'storeys':storeys,'storeyHeightMeters':level_h,
        'interiorLayout':interior,'interiorRoomCount':2*storeys if interior=='TWO_ROOMS' else 0,
        'interiorDoorCount':2*storeys if interior=='TWO_ROOMS' else 0,
        'interiorCorridorCount':storeys if interior=='TWO_ROOMS' and storeys>1 else 0,
        'interiorStairClearanceMeters':interior_stair_clearance,
        'interiorRouteEvidence':interior_route_evidence,
        'interiorDoorWidthMeters':interior_door_width if interior=='TWO_ROOMS' else None,
        'interiorDoorHeightMeters':interior_door_height if interior=='TWO_ROOMS' else None,
        'stairFlights':storeys-1,'stepsPerFlight':stair_count,
        'stairWidthMeters':stair_width if stair_count else None,
        'detailLevel':lod,'surfaceTextureSize':surface_size,
        'verifiedRecipeReuse':BUILDING_LEARNING,
        'detailSampling':{'roofHalfSegments':roof_steps,'archSegments':arch_steps,
                          'columnRadialSegments':column_sides},
        'authoredTriangleCount':sum(len(poly.vertices)-2 for obj in ASSET_OBJECTS for poly in obj.data.polygons),
        'authoredMeshCount':len(ASSET_OBJECTS),
        'detailCollisionPolicy':'INDEPENDENT_COLLISION_AND_RUNTIME_REVIEW_REQUIRED',
        'structuralBracingEvidence':bracing_evidence,
        'annexEvidence':annex_evidence,
        'fortCompoundEvidence':compound_evidence,
        'palaceCompoundEvidence':palace_evidence,
        'terrainFoundationEvidence':terrain_evidence,
        'weatheringIntensity':weathering,
        'weatheringMode':'MATERIAL_SPECIFIC_COLOR_NORMAL_ROUGHNESS' if weathering>0. else 'NONE',
        'weatheringGeometryChanged':False,
        'detailSilhouetteEvidence':silhouette_evidence,
        'openingGeometrySource':openings,
        'openingAndWallDimensionsIndependentOfDetail':True,
        'surfaceMaterials':[{'kind':kind,'repeatMeters':period,'maps':['BASE_COLOR','NORMAL','ROUGHNESS']}
                            for mat,kind,period,roughness in surfaces],
        'entrance':spec.get('entrance','RECTANGULAR'),
        'archSegments':arch_stones if arched else 0,'columnCount':2 if columns else 0,
        'generatedGeometry':True,'externalInputs':[],
        'sourceRights':'PROJECT_ORIGINAL_ART','visualQualityApproved':False,
        'registrationApproved':False,'runtimeVerified':False}


def import_source_surface():
    global MODULE_PROVENANCE, SOURCE_PROVENANCE
    src=Path(ARGS.source_model).resolve()
    rights=ARGS.source_license.strip().lower()
    if not src.is_file() or src.suffix.lower() not in ('.obj','.stl','.glb','.fbx'):
        raise RuntimeError('OPEN_SOURCE_SURFACE_MODEL_REQUIRED')
    if src.suffix.lower()=='.fbx' and ARGS.module not in ('animation','video'):
        raise RuntimeError('NATIVE_MOCAP_FBX_REQUIRES_ANIMATION_MODULE')
    if src.stat().st_size<=0 or src.stat().st_size>64*1024*1024:
        raise RuntimeError('OPEN_SOURCE_SURFACE_MODEL_SIZE_INVALID')
    if rights not in ('project-original','cc0','cc0-1.0','cc-by'):
        raise RuntimeError('OPEN_SOURCE_SURFACE_RIGHTS_REQUIRED')
    if rights=='cc-by' and not ARGS.source_credit.strip():
        raise RuntimeError('OPEN_SOURCE_SURFACE_ATTRIBUTION_REQUIRED')
    if ARGS.library_parent_id and hashlib.sha256(src.read_bytes()).hexdigest() != ARGS.library_source_sha256.lower():
        raise RuntimeError('LIBRARY_DERIVATIVE_SOURCE_HASH_CHANGED')
    if ARGS.module=='medical' and ARGS.source_sanitized!='yes':
        raise RuntimeError('MEDICAL_SOURCE_SANITIZED_CONFIRMATION_REQUIRED')
    before=set(bpy.data.objects)
    if src.suffix.lower()=='.glb':
        bpy.ops.import_scene.gltf(filepath=str(src))
    elif src.suffix.lower()=='.fbx':
        bpy.ops.import_scene.fbx(filepath=str(src))
    elif src.suffix.lower()=='.stl':
        if hasattr(bpy.ops.wm,'stl_import'): bpy.ops.wm.stl_import(filepath=str(src))
        else: bpy.ops.import_mesh.stl(filepath=str(src))
    else:
        if hasattr(bpy.ops.wm,'obj_import'): bpy.ops.wm.obj_import(filepath=str(src))
        else: bpy.ops.import_scene.obj(filepath=str(src))
    imported=[obj for obj in bpy.data.objects if obj not in before and obj.type=='MESH']
    rigs=[obj for obj in bpy.data.objects if obj not in before and obj.type=='ARMATURE']
    faces=sum(sum(max(0,len(poly.vertices)-2) for poly in obj.data.polygons) for obj in imported)
    if not imported or not 4<=faces<=450000:
        raise RuntimeError('OPEN_SOURCE_SURFACE_GEOMETRY_INVALID')
    # 검증된 모캡 FBX는 실제 스키닝과 키를 요구한다. 리그 없는 파일은 모션으로 승격하지 않는다.
    if src.suffix.lower()=='.fbx':
        if not rigs or not any(mod.type=='ARMATURE' and mod.object in rigs for obj in imported for mod in obj.modifiers):
            raise RuntimeError('NATIVE_MOCAP_SKINNED_RIG_REQUIRED')
        if not any(rig.animation_data and (rig.animation_data.action or rig.animation_data.nla_tracks) for rig in rigs):
            raise RuntimeError('NATIVE_MOCAP_CLIP_REQUIRED')
    # 모든 검증된 GLB/FBX/OBJ 자산은 내부 라이브러리 후보로 동일한 재질·리그 검증을 거친다.
    # 외부 원본 파일은 손대지 않으며 재질 복제본만 현재 게임 Style Lock에 맞춰 조정한다.
    material_copies={}
    for index,obj in enumerate(imported):
        if ARGS.module=='medical':
            # 수입한 표면에서 민감해질 수 있는 문자열과 텍스처 정보를 제거한다.
            obj.name=f'MedicalSurface_{index}'
            obj.data.name=f'MedicalSurfaceGeometry_{index}'
            for key in list(obj.keys()): del obj[key]
            for key in list(obj.data.keys()): del obj.data[key]
            # 원본 GLB의 상위 Empty/노드 이름이 다시 출력되지 않도록 메시 계층을 분리한다.
            world_matrix=obj.matrix_world.copy()
            obj.parent=None
            obj.matrix_world=world_matrix
            obj.data.materials.clear()
            obj.data.materials.append(MID)
        elif not obj.data.materials:
            obj.data.materials.append(MID)
            if ARGS.library_parent_id:
                SOURCE_ENHANCEMENTS.append({'kind':'PBR_BASE_COLOR_STYLE_REAUTHOR',
                                            'material':MID.name,'reason':'MISSING_SOURCE_MATERIAL',
                                            'texturePreserved':True})
        if ARGS.module!='medical':
            for slot in obj.material_slots:
                source_mat=slot.material
                if not source_mat:
                    continue
                if source_mat not in material_copies:
                    derivative=source_mat.copy()
                    derivative.name='Vibe_'+source_mat.name
                    if derivative.use_nodes:
                        shader=next((node for node in derivative.node_tree.nodes if node.type=='BSDF_PRINCIPLED'),None)
                        if shader:
                            if source_mat.name in ARGS.opaque_material:
                                alpha=shader.inputs.get('Alpha')
                                if not alpha or alpha.is_linked:
                                    raise RuntimeError('OPAQUE_OVERRIDE_LINKED_ALPHA_FORBIDDEN')
                                original_alpha=float(alpha.default_value)
                                alpha.default_value=1.0
                                SOURCE_ENHANCEMENTS.append({'kind':'PBR_BASE_COLOR_STYLE_REAUTHOR',
                                    'material':source_mat.name,'channel':'ALPHA',
                                    'from':original_alpha,'to':1.0,'reason':'EXPLICIT_REVIEWED_OPAQUE_SOURCE'})
                            roughness=shader.inputs.get('Roughness')
                            if roughness and not roughness.is_linked and (SOFT or LOW_POLY or WORN or TECH):
                                original=float(roughness.default_value)
                                if SOFT or WORN or LOW_POLY:
                                    target_value=.72 if SOFT else .68 if WORN else .64
                                    corrected=original+.35*(max(original,target_value)-original)
                                else:
                                    corrected=original+.35*(min(original,.42)-original)
                                corrected=max(0.,min(1.,corrected))
                                if abs(original-corrected)>1e-6:
                                    roughness.default_value=corrected
                                    SOURCE_ENHANCEMENTS.append({'kind':'PBR_ROUGHNESS_STYLE_REAUTHOR',
                                                                'material':source_mat.name,'from':original,'to':corrected})
                            base_color=shader.inputs.get('Base Color')
                            if MUTED and base_color and not base_color.is_linked:
                                original=list(base_color.default_value)
                                gray=sum(original[:3])/3
                                corrected=[.85*value+.15*gray for value in original[:3]]+[original[3]]
                                if any(abs(a-b)>1e-6 for a,b in zip(original,corrected)):
                                    base_color.default_value=corrected
                                    SOURCE_ENHANCEMENTS.append({'kind':'PBR_BASE_COLOR_STYLE_REAUTHOR',
                                                                'material':source_mat.name,'texturePreserved':True})
                            # 스타일 축이 중립이어도 실제 소폭 PBR 보정을 남겨 자산화를 가능하게 한다.
                            # 텍스처가 연결된 소켓은 건드리지 않으며 원본 머티리얼은 복제만 한다.
                            if ARGS.library_parent_id and not any(
                                    row.get('material') == source_mat.name for row in SOURCE_ENHANCEMENTS):
                                basic_roughness=shader.inputs.get('Roughness')
                                if basic_roughness and not basic_roughness.is_linked:
                                    original=float(basic_roughness.default_value)
                                    if math.isfinite(original) and 0. <= original <= 1.:
                                        corrected=max(0.,min(1.,original + (.035 if original < .6 else -.035)))
                                        if abs(corrected-original)>1e-6:
                                            basic_roughness.default_value=corrected
                                            SOURCE_ENHANCEMENTS.append({'kind':'PBR_ROUGHNESS_STYLE_REAUTHOR',
                                                                        'material':source_mat.name,
                                                                        'from':original,'to':corrected,
                                                                        'scope':'SUBTLE_LIBRARY_STYLE_FALLBACK'})
                    material_copies[source_mat]=derivative
                slot.material=material_copies[source_mat]
        ASSET_OBJECTS.append(obj)
    if ARGS.module=='human':
        if not rigs or not any(mod.type=='ARMATURE' for obj in imported for mod in obj.modifiers):
            raise RuntimeError('HUMAN_IMPORTED_RIG_AND_WEIGHTS_REQUIRED')
        ASSET_ARMATURES.extend(rigs)
        for rig in rigs:
            if not rig.animation_data or not rig.animation_data.nla_tracks:
                human_motion(rig)
    if ARGS.module in ('animation','video') and rigs:
        if any(mod.type=='ARMATURE' and mod.object in rigs for obj in imported for mod in obj.modifiers):
            for rig in rigs:
                animation=rig.animation_data
                if not animation or (not animation.action and not animation.nla_tracks):
                    if src.suffix.lower()=='.fbx':
                        raise RuntimeError('NATIVE_MOCAP_CLIP_REQUIRED')
                    continue
                if animation.action and not animation.nla_tracks:
                    clip=animation.action
                    track=animation.nla_tracks.new()
                    track.name='SOURCE_MOCAP'
                    track.strips.new(clip.name,int(clip.frame_range[0]),clip)
                    animation.action=None
                ASSET_ARMATURES.append(rig)
    # [캐릭터·몬스터] 원본 리그/스킨을 재사용하되 실제 클립이 없는 정적 모델을 완성된 배우로 승격하지 않는다.
    if ARGS.profile in ('character','creature'):
        if not rigs or not any(
                mod.type=='ARMATURE' and mod.object in rigs
                for obj in imported for mod in obj.modifiers):
            raise RuntimeError('CC0_ACTOR_RIG_AND_SKIN_REQUIRED')
        if not any(rig.animation_data and (
                rig.animation_data.action or len(rig.animation_data.nla_tracks)>0)
                for rig in rigs):
            raise RuntimeError('CC0_ACTOR_SOURCE_MOTION_REQUIRED')
    # GLB 자산은 제작 모듈이 'object'여도 이미 있는 스키닝/모션을 없애지 않는다.
    # 내부 라이브러리 원본의 연결된 리그만 그대로 내보내고 게임 판정은 수정하지 않는다.
    for rig in rigs:
        if rig not in ASSET_ARMATURES and any(
                modifier.type=='ARMATURE' and modifier.object==rig
                for obj in imported for modifier in obj.modifiers):
            ASSET_ARMATURES.append(rig)
    SOURCE_PROVENANCE={
        'sourcePath':ARGS.source_model,'sourceSha256':hashlib.sha256(src.read_bytes()).hexdigest(),
        'libraryParentAssetId':ARGS.library_parent_id or None,
        'license':ARGS.source_license,'attribution':ARGS.source_credit.strip() or None,
        'sourceFormat':src.suffix.lower(),
        'transformHistory':SOURCE_ENHANCEMENTS,'sourceFileImmutable':True,
        'sanitizedAsserted':ARGS.source_sanitized=='yes'
    }
    kind=ARGS.module if ARGS.module!='auto' else 'design'
    MODULE_PROVENANCE={
        'kind':kind,'source':OPEN_SOURCE_MODULES[kind],
        'method':'LICENSE_VERIFIED_INTERNAL_ASSET_SOURCE_REAUTHOR',
        'sourcePlatform':'VIBE_INTERNAL_STUDIO_ASSET_LIBRARY',
        'generatedGeometry':False,'deidentifiedAssertionOnly':kind=='medical',
        'clinicalUseApproved':False,'clinicalDiagnosisAllowed':False,'runtimeVerified':False
    }



# 3D reconstruction is derivative editing of rights-verified source topology, not
# creation of an independently authored primitive or a claim of generative AI.
RECONSTRUCTION_EVIDENCE = None
def reconstruct_verified_source():
    global RECONSTRUCTION_EVIDENCE
    import bmesh
    if not SOURCE_PROVENANCE or SOURCE_PROVENANCE['libraryParentAssetId']!=ARGS.library_parent_id:
        raise RuntimeError('RECONSTRUCTION_SOURCE_NOT_BOUND')
    recipe=RECONSTRUCTION
    permitted={'bodyPlan','morph','add','remove','detail','architecture'}
    if set(recipe)-permitted: raise RuntimeError('RECONSTRUCTION_UNKNOWN_FIELD')
    body_plan=recipe.get('bodyPlan','HUMANOID')
    if body_plan not in ('HUMANOID','CREATURE','WORLD'):
        raise RuntimeError('RECONSTRUCTION_BODY_PLAN_UNSUPPORTED')
    if body_plan=='WORLD' and (ARGS.profile not in ('environment','building','prop','weapon') or ASSET_ARMATURES):
        raise RuntimeError('RECONSTRUCTION_WORLD_REQUIRES_STATIC_WORLD_SOURCE')
    architecture=recipe.get('architecture')
    variant_plan=None
    if isinstance(architecture,dict) and 'variantIndex' in architecture:
        # 동일 원본의 12개 재현 가능한 구조 변형. 문화권/용도와 평면은 그대로 유지한다.
        index=architecture['variantIndex']
        if (set(architecture)!={'variantIndex'} or type(index) is not int or not 0<=index<12
                or ARGS.profile!='building' or body_plan!='WORLD'):
            raise RuntimeError('BUILDING_RECONSTRUCTION_VARIANT_SPEC_INVALID')
        wall_scale=(.94,1.,1.06)[index//4]
        roof_scale=(.80,.90,1.12,1.25)[index%4]
        variant_plan={'index':index,'family':'FIXED_FOOTPRINT_WALL_AND_ROOF',
                      'sourceSha256':SOURCE_PROVENANCE['sourceSha256'],
                      'wallHeightScaleRequested':wall_scale,'roofRiseScaleRequested':roof_scale,
                      'footprintPreserved':True,'runtimeVerified':False}
        architecture={'autoEave':True,'riseScale':roof_scale,'wallHeightScale':wall_scale,'scope':'COMPONENTS'}
    culture_plan=None
    if isinstance(architecture,dict) and 'culture' in architecture:
        # 기존 마레 제작기의 지역 양식 이름과 원본 지붕 재구축 경로를 재사용한다.
        # 시대/용도는 지원 가능한 대표형의 범위를 제한하며, 원본 용도 자체를 자동 변경하지 않는다.
        culture=architecture['culture']
        if (not isinstance(culture,dict) or not {'style','year','purpose'}<=set(culture) or set(culture)-{'style','year','purpose','surfaces','facade','extensions','weathering'}
                or type(culture['year']) is not int or not 1500<=culture['year']<=1800
                or 'targetRoof' in architecture or 'rebuildRoof' in architecture):
            raise RuntimeError('BUILDING_RECONSTRUCTION_CULTURE_SPEC_INVALID')
        styles={
            'IBERIAN_TERRACOTTA':('HIP',.25,1500,1800),
            'NORTH_SEA_BRICK':('GABLE',.46,1500,1800),
            'JOSEON_HANOK':('HIP_GABLE',.29,1500,1800),
            'OTTOMAN_TIMBER':('HIP',.24,1500,1800),
            'SWAHILI_CORAL':('FLAT',.015,1500,1800),
            'MING_BRICK':('HIP_GABLE',.32,1500,1644),
            'EDO_MACHIYA':('GABLE',.26,1603,1800),
            'MALABAR_LATERITE':('HIP',.39,1500,1800),
            'OMANI_EARTH':('FLAT',.015,1500,1800),
            'CARIBBEAN_COLONIAL':('HIP',.23,1500,1800)}
        if any(type(culture.get(key,False)) is not bool for key in ('surfaces','facade')):
            raise RuntimeError('BUILDING_RECONSTRUCTION_CULTURE_SURFACES_INVALID')
        age=culture.get('weathering',0.)
        if (not isinstance(age,(int,float)) or isinstance(age,bool) or not math.isfinite(age)
                or not 0.<=age<=1. or (age>0. and not culture.get('surfaces',False))):
            raise RuntimeError('BUILDING_RECONSTRUCTION_WEATHERING_INVALID')
        extensions=culture.get('extensions',[])
        if (not isinstance(extensions,list) or len(extensions)>5
                or any(not isinstance(item,str) or item not in ('LATTICE','CHIMNEY','BALCONY_RAIL','BALCONY','GALLERY') for item in extensions)
                or len(set(extensions))!=len(extensions)
                or ('BALCONY' in extensions and 'BALCONY_RAIL' in extensions)
                or (extensions and not culture.get('facade',False))):
            raise RuntimeError('BUILDING_RECONSTRUCTION_CULTURE_EXTENSIONS_INVALID')
        style=culture['style']
        purpose=culture['purpose']
        if (not isinstance(style,str) or style not in styles
                or purpose not in ('HOUSE','SHOP','WAREHOUSE','CIVIC_HALL')):
            raise RuntimeError('BUILDING_RECONSTRUCTION_CULTURE_UNSUPPORTED')
        target,pitch,first,last=styles[style]
        if not first<=culture['year']<=last:
            raise RuntimeError('BUILDING_RECONSTRUCTION_CULTURE_ERA_UNSUPPORTED')
        if purpose!='HOUSE' and style not in ('IBERIAN_TERRACOTTA','NORTH_SEA_BRICK'):
            raise RuntimeError('BUILDING_RECONSTRUCTION_CULTURE_PURPOSE_REVIEW_REQUIRED')
        if purpose=='WAREHOUSE':
            target='GABLE'
            pitch*=.85
        elif purpose=='SHOP':
            pitch*=.92
        elif purpose=='CIVIC_HALL':
            pitch*=1.08
        architecture=dict(architecture,targetRoof=target,rebuildRoof=True)
        culture_plan={'style':style,'year':culture['year'],'purpose':purpose,
                      'roofTarget':target,'riseToShortSpan':pitch,'replaceSurfaces':culture.get('surfaces',False),'facadeDetails':culture.get('facade',False),'extensions':extensions,'weathering':float(age),
                      'originalUseMustMatchRequestedUse':True,
                      'historicalVisualReviewRequired':True}
    if architecture is not None:
        if (ARGS.profile!='building' or body_plan!='WORLD' or not isinstance(architecture,dict)
                or 'riseScale' not in architecture or ('eaveRatio' in architecture)==('autoEave' in architecture)
                or set(architecture)-{'eaveRatio','autoEave','riseScale','scope','wallHeightScale','sourceRoof','targetRoof','ridgeAxis','rebuildRoof','storeys','interior','culture','repairHoles','autoRepairHoles','damage','fortification','restoreParts','autoRestoreParts'}
                or architecture.get('scope','HEIGHT') not in ('HEIGHT','COMPONENTS')
                or recipe.get('detail','KEEP')!='KEEP' or recipe.get('add') or recipe.get('remove')):
            raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_SPEC_INVALID')
        # 자동 처마는 단순 지붕 높이 가공 전용이며 다른 구조 변경과 혼합하지 않는다.
        if 'autoEave' in architecture and (architecture['autoEave'] is not True
                or set(architecture)-({'autoEave','riseScale','scope','wallHeightScale'} if variant_plan is not None else {'autoEave','riseScale','scope'})):
            raise RuntimeError('BUILDING_AUTO_EAVE_SPEC_INVALID')
        for key,minimum,maximum in (('eaveRatio',.55,.98 if architecture.get('rebuildRoof') is True else .88),('riseScale',.75,1.30)):
            if key not in architecture:continue
            value=architecture[key]
            if not isinstance(value,(int,float)) or isinstance(value,bool) or not math.isfinite(value) or not minimum<=value<=maximum:
                raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_SPEC_INVALID:'+key)
        wall_scale=architecture.get('wallHeightScale',1.)
        if (not isinstance(wall_scale,(int,float)) or isinstance(wall_scale,bool)
                or not math.isfinite(wall_scale) or not .85<=wall_scale<=1.15
                or (wall_scale!=1. and architecture.get('scope','HEIGHT')!='COMPONENTS')):
            raise RuntimeError('BUILDING_RECONSTRUCTION_WALL_HEIGHT_INVALID')
        rebuild_roof=architecture.get('rebuildRoof',False)
        if type(rebuild_roof) is not bool:
            raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_REBUILD_INVALID')
        roof_types=('GABLE','HIP','CURVED_GABLE','CURVED_HIP','LOW_SLOPE_HIP')+ (('FLAT','DOME','HIP_GABLE') if rebuild_roof else ())
        shape_keys={'sourceRoof','targetRoof','ridgeAxis'} & set(architecture)
        if shape_keys and (shape_keys!={'sourceRoof','targetRoof','ridgeAxis'}
                or architecture.get('scope')!='COMPONENTS'
                or architecture['sourceRoof'] not in roof_types
                or architecture['targetRoof'] not in roof_types
                or (architecture['sourceRoof']==architecture['targetRoof'] and culture_plan is None)
                or architecture['ridgeAxis'] not in ('X','Y')):
            raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_SHAPE_INVALID')
        if rebuild_roof and (not shape_keys or architecture['targetRoof'] not in ('GABLE','HIP','FLAT','DOME','HIP_GABLE') or wall_scale!=1.):
            raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_REBUILD_INVALID')
        storeys=architecture.get('storeys',1)
        if (type(storeys) is not int or storeys not in (1,2,3,4)
                or (storeys>1 and (architecture.get('scope')!='COMPONENTS' or rebuild_roof or shape_keys
                                   or wall_scale!=1. or architecture['riseScale']!=1.))):
            raise RuntimeError('BUILDING_RECONSTRUCTION_STOREYS_INVALID')
        if architecture.get('interior','OPEN') not in ('OPEN','ROOMS') or (architecture.get('interior','OPEN')!='OPEN' and storeys==1):
            raise RuntimeError('BUILDING_RECONSTRUCTION_INTERIOR_INVALID')
        repair_names=architecture.get('repairHoles',[])
        if (not isinstance(repair_names,list) or len(repair_names)>16
                or any(not isinstance(name,str) or not name or len(name)>128 for name in repair_names)
                or len(set(repair_names))!=len(repair_names)
                or (repair_names and (culture_plan is not None or rebuild_roof or shape_keys or storeys!=1
                                      or wall_scale!=1. or architecture['riseScale']!=1.))):
            raise RuntimeError('BUILDING_RECONSTRUCTION_REPAIR_SPEC_INVALID')
        auto_repair=architecture.get('autoRepairHoles',False)
        if (type(auto_repair) is not bool or (auto_repair and (
                repair_names or culture_plan is not None or rebuild_roof or shape_keys or storeys!=1
                or architecture.get('scope','HEIGHT')!='HEIGHT'
                or architecture.get('damage') is not None or architecture.get('fortification') is not None
                or architecture.get('restoreParts') or wall_scale!=1. or architecture['riseScale']!=1.))):
            raise RuntimeError('BUILDING_RECONSTRUCTION_AUTO_REPAIR_SPEC_INVALID')
        restore_parts=architecture.get('restoreParts',[])
        if (not isinstance(restore_parts,list) or len(restore_parts)>8
                or any(not isinstance(row,dict) or set(row)!={'source','axis'}
                       or not isinstance(row['source'],str) or not row['source'] or len(row['source'])>128
                       or row['axis'] not in ('X','Y') for row in restore_parts)
                or len({(row['source'],row['axis']) for row in restore_parts})!=len(restore_parts)
                or (restore_parts and (culture_plan is not None or rebuild_roof or shape_keys or storeys!=1
                    or repair_names or architecture.get('damage') is not None or architecture.get('fortification') is not None
                    or wall_scale!=1. or architecture['riseScale']!=1.))):
            raise RuntimeError('BUILDING_RECONSTRUCTION_RESTORE_PARTS_SPEC_INVALID')
        auto_restore=architecture.get('autoRestoreParts',False)
        if (type(auto_restore) is not bool or (auto_restore and (
                restore_parts or repair_names or auto_repair or culture_plan is not None or rebuild_roof
                or shape_keys or storeys!=1 or architecture.get('scope','HEIGHT')!='HEIGHT'
                or architecture.get('damage') is not None or architecture.get('fortification') is not None
                or wall_scale!=1. or architecture['riseScale']!=1.))):
            raise RuntimeError('BUILDING_RECONSTRUCTION_AUTO_RESTORE_SPEC_INVALID')
        damage=architecture.get('damage')
        if damage is not None:
            if (not isinstance(damage,dict) or not {'stage','parts'}<=set(damage) or set(damage)-{'stage','parts','debris'}
                    or type(damage.get('debris',False)) is not bool
                    or damage['stage'] not in ('DAMAGED','COLLAPSED')
                    or not isinstance(damage['parts'],list) or not 1<=len(damage['parts'])<=32
                    or any(not isinstance(name,str) or not name or len(name)>128 for name in damage['parts'])
                    or len(set(damage['parts']))!=len(damage['parts'])
                    or culture_plan is not None or rebuild_roof or shape_keys or storeys!=1
                    or repair_names or wall_scale!=1. or architecture['riseScale']!=1.):
                raise RuntimeError('BUILDING_RECONSTRUCTION_DAMAGE_SPEC_INVALID')
        fortification=architecture.get('fortification')
        if fortification is not None:
            if (not isinstance(fortification,dict)
                    or set(fortification)!={'purpose','wall','tower','direction','segments'}
                    or fortification['purpose']!='FORT_GATEHOUSE'
                    or any(not isinstance(fortification[key],str) or not fortification[key]
                           or len(fortification[key])>128 for key in ('wall','tower'))
                    or fortification['wall']==fortification['tower']
                    or fortification['direction'] not in ('X+','X-','Y+','Y-')
                    or type(fortification['segments']) is not int or not 1<=fortification['segments']<=3
                    or culture_plan is not None or rebuild_roof or shape_keys or storeys!=1
                    or repair_names or damage is not None or wall_scale!=1. or architecture['riseScale']!=1.
                    or architecture.get('scope','HEIGHT')!='HEIGHT'):
                raise RuntimeError('BUILDING_RECONSTRUCTION_FORTIFICATION_SPEC_INVALID')
    morph=recipe.get('morph',{})
    allowed_morph={'width','depth','height'} if body_plan=='WORLD' else {'head','torso','arms','legs','muscle','monster'}
    if not isinstance(morph,dict) or set(morph)-allowed_morph:
        raise RuntimeError('RECONSTRUCTION_MORPH_INVALID')
    for value in morph.values():
        if not isinstance(value,(int,float)) or isinstance(value,bool) or not math.isfinite(value):
            raise RuntimeError('RECONSTRUCTION_MORPH_INVALID')
    if any(not (.85 if body_plan=='WORLD' else .65)<=float(value)<=(1.15 if body_plan=='WORLD' else 1.45)
           for key,value in morph.items() if key not in ('muscle','monster')):
        raise RuntimeError('RECONSTRUCTION_MORPH_OUT_OF_BOUNDS')
    if any(not 0<=float(morph[key])<=1 for key in ('muscle','monster') if key in morph):
        raise RuntimeError('RECONSTRUCTION_MORPH_OUT_OF_BOUNDS')
    if architecture is not None and (architecture.get('rebuildRoof') or architecture.get('storeys',1)>1) and any(value!=1. for value in morph.values()):
        raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_REBUILD_REQUIRES_FIXED_WALLS')
    if architecture is not None and (architecture.get('repairHoles') or architecture.get('autoRepairHoles') or architecture.get('damage') or architecture.get('fortification') or architecture.get('restoreParts') or architecture.get('autoRestoreParts')) and any(value!=1. for value in morph.values()):
        raise RuntimeError('BUILDING_RECONSTRUCTION_REPAIR_REQUIRES_FIXED_SOURCE')
    detail=recipe.get('detail','KEEP')
    if detail not in ('KEEP','LOW_POLY','SMOOTH','EDGE_BEVEL'):
        raise RuntimeError('RECONSTRUCTION_DETAIL_UNSUPPORTED')
    additions=recipe.get('add',[])
    removals=recipe.get('remove',[])
    if not isinstance(additions,list) or len(additions)>4 or not isinstance(removals,list) or len(removals)>4:
        raise RuntimeError('RECONSTRUCTION_PART_COUNT_LIMIT')
    allowed_parts={'HORN','WING','TAIL','ARMOR','CLAW'}
    if any(not isinstance(kind,str) or kind not in allowed_parts for kind in removals):
        raise RuntimeError('RECONSTRUCTION_REMOVE_ROLE_INVALID')
    for row in additions:
        if not isinstance(row,dict) or row.get('kind') not in allowed_parts:
            raise RuntimeError('RECONSTRUCTION_PART_ROLE_INVALID')
        if row.get('mode') not in ('EXTRUDE','CC0_PART'):
            raise RuntimeError('RECONSTRUCTION_PART_MODE_INVALID')
        if row['mode']=='CC0_PART' and set(row)-{'kind','mode','path','sha256','assetId','attach'}:
            raise RuntimeError('RECONSTRUCTION_PART_UNKNOWN_FIELD')
        if row['mode']=='EXTRUDE' and set(row)-{'kind','mode'}:
            raise RuntimeError('RECONSTRUCTION_EXTRUSION_UNKNOWN_FIELD')
    if any(row['mode']=='EXTRUDE' for row in additions) and ASSET_ARMATURES:
        # Adding arbitrary topology to a skinned actor without weight provenance
        # could create detached geometry; use a verified CC0 bone-compatible part instead.
        raise RuntimeError('RECONSTRUCTION_RIGGED_EXTRUSION_UNSAFE')
    if detail!='KEEP' and ASSET_ARMATURES:
        raise RuntimeError('RECONSTRUCTION_RIGGED_LOD_REQUIRES_REVIEW')
    original_meshes=list(ASSET_OBJECTS)
    if not original_meshes: raise RuntimeError('RECONSTRUCTION_SOURCE_GEOMETRY_MISSING')
    points=[obj.matrix_world @ vert.co for obj in original_meshes for vert in obj.data.vertices]
    lo=Vector(tuple(min(p[i] for p in points) for i in range(3)))
    hi=Vector(tuple(max(p[i] for p in points) for i in range(3)))
    size=hi-lo
    if min(size)<1e-6: raise RuntimeError('RECONSTRUCTION_SOURCE_BOUNDS_INVALID')
    center=(lo+hi)/2
    # 실제 세계 좌표 삼각면과 지지 벽으로 처마 후보를 추정한다.
    # 기존 연결 부품 분류를 그대로 사용하여 후보 위 미분류 정점도 별도로 거부한다.
    auto_eave_evidence=None
    if architecture is not None and architecture.get('autoEave'):
        if any(obj.data.shape_keys or obj.modifiers for obj in original_meshes):
            raise RuntimeError('BUILDING_AUTO_EAVE_DYNAMIC_SOURCE_UNSUPPORTED')
        if any(value!=1. for value in morph.values()):
            raise RuntimeError('BUILDING_AUTO_EAVE_FIXED_SOURCE_REQUIRED')
        sloped=[];vertical=[];flat=[]
        footprint=size.x*size.y
        for obj in original_meshes:
            mesh=obj.data
            coords=[obj.matrix_world @ v.co for v in mesh.vertices]
            mesh.calc_loop_triangles()
            for tri in mesh.loop_triangles:
                a,b,d=(coords[i] for i in tri.vertices)
                normal=(b-a).cross(d-a)
                area=normal.length*.5
                if area<=1e-12:continue
                nz=abs(normal.z)/normal.length
                low=(min(a.z,b.z,d.z)-lo.z)/size.z
                high=(max(a.z,b.z,d.z)-lo.z)/size.z
                mid=(a.z+b.z+d.z-3*lo.z)/(3*size.z)
                if .22<=nz<=.97 and low>=.48 and high>=.73:
                    sloped.append((low,high,area*nz))
                elif nz<=.18:
                    vertical.append((low,high,area))
                elif nz>=.98:
                    flat.append((mid,area*nz))
        projected=sum(item[2] for item in sloped)
        detected=None
        running=0.
        for low,high,area in sorted(sloped,key=lambda item:item[0]):
            running+=area
            if running>=projected*.15:
                detected=low
                break
        supporting=0. if detected is None else sum(area for low,high,area in vertical
                if low<detected-.18 and abs(high-detected)<=.12)
        top_flat=sum(area for mid,area in flat if mid>=.70)
        high_slope=0. if detected is None else sum(area for low,high,area in sloped if low>detected+.18)
        if (detected is None or not .55<=detected<=.88
                or not .28<=projected/footprint<=2.6
                or supporting<.12*size.z*(size.x+size.y)
                or top_flat>=projected*.75 or high_slope>=projected*.55):
            raise RuntimeError('BUILDING_AUTO_EAVE_GEOMETRY_AMBIGUOUS')
        architecture=dict(architecture,eaveRatio=detected)
        auto_eave_evidence={'method':'WORLD_TRIANGLE_SLOPE_AND_SUPPORT_GEOMETRY',
            'detectedEaveRatio':detected,'roofProjectionToFootprint':projected/footprint,
            'supportingWallArea':supporting,'upperFlatArea':top_flat,
            'upperSlopeArea':high_slope,'semanticReviewRequired':True,'runtimeVerified':False}
    # 건축 원본의 연결 부품 분류: 원본 메시, UV, 재질 인덱스는 분리/재작성하지 않는다.
    # 이름과 실제 치수의 교차 증거만 사용한다. 합쳐진 벽/지붕 등은 UNKNOWN으로 보류한다.
    structural_evidence=None
    structural_roles={}
    foundation_top=0.
    roof_shape=None
    roof_rebuild=None
    storey_plan=None
    if body_plan=='WORLD' and ARGS.profile=='building':
        eave=(architecture['eaveRatio'] if architecture is not None else .72)*size.z
        label_patterns={
            'ROOF':r'\b(?:roof|roofs|rafter|rafters|eave|eaves|roofing)\b',
            'GABLE':r'\b(?:gable|gables)\b',
            'WALL':r'\b(?:wall|walls|wallshell|facade|masonry)\b',
            'COLUMN':r'\b(?:column|columns|pillar|pillars|pier|piers|post|posts)\b',
            'WINDOW':r'\b(?:window|windows|shutter|shutters|glazing|sill)\b',
            'DOOR':r'\b(?:door|doors|doorway|entrance|jamb|lintel)\b',
            'FOUNDATION':r'\b(?:foundation|foundations|plinth|footing|footings)\b',
            'FLOOR':r'\b(?:floor|floors|storeyfloor|slab)\b',
            'STAIRS':r'\b(?:stairs|stair|staircase|stairflight|steps|landing)\b',
            'EXTENSION':r'\b(?:balcony|chimney|veranda|portico|arcade|tower|parapet|railing|rail)\b'}
        counts={}
        samples=[]
        high_unresolved=0
        high_roof=0
        total_components=0
        support_bounds=[]
        foundation_bounds=[]
        roof_points=[]
        space_candidates=[]
        space_candidate_counts={}
        for obj in original_meshes:
            mesh=obj.data
            coords=[obj.matrix_world @ v.co for v in mesh.vertices]
            parents=list(range(len(coords)))
            def root(index):
                while parents[index]!=index:
                    parents[index]=parents[parents[index]]
                    index=parents[index]
                return index
            for edge in mesh.edges:
                a,b=edge.vertices
                a,b=root(a),root(b)
                if a!=b:
                    parents[max(a,b)]=min(a,b)
            groups={}
            for index in range(len(coords)):
                groups.setdefault(root(index),[]).append(index)
            # 연결 부품별 실제 면의 방향과 수평면 높이를 한 번만 누적한다.
            # 이름이 없는 원본도 후보를 추출하되 확정 역할이나 가공 허가로 승격하지 않는다.
            surface_stats={}
            height_bin=max(size.z*.002,1e-7)
            mesh.calc_loop_triangles()
            for tri in mesh.loop_triangles:
                ia,ib,ic=tri.vertices
                a,b,p=coords[ia],coords[ib],coords[ic]
                normal=(b-a).cross(p-a)
                area=normal.length*.5
                if area<=1e-12:continue
                group=root(ia)
                stat=surface_stats.setdefault(group,{'horizontal':0.,'vertical':0.,'total':0.,'levels':{}})
                stat['total']+=area
                nz=abs(normal.z)/normal.length
                if nz>=.98:
                    stat['horizontal']+=area
                    # 위를 향하는 면만 디딤판 후보로 기록한다.
                    if normal.z>0:
                        key=round(((a.z+b.z+p.z)/3-lo.z)/height_bin)
                        stat['levels'][key]=stat['levels'].get(key,0.)+area
                elif nz<=.18:stat['vertical']+=area
            # Blender/glTF 이름은 단서일 뿐이며 이름이 없는 모델도 위치·형상 후보를 기록한다.
            name=re.sub(r'([a-z0-9])([A-Z])',r'\1 \2',obj.name)
            name=re.sub(r'[^A-Za-z0-9]+',' ',name).lower()
            labels=[role for role,pattern in label_patterns.items() if re.search(pattern,name)]
            if 'GABLE' in labels and 'ROOF' in labels:
                labels.remove('ROOF')
            # 혼합 이름과 여러 연결 부품을 가진 메시에는 이름을 일괄 전파하지 않는다.
            roles=['UNKNOWN']*len(coords)
            for indices in groups.values():
                low=[min(coords[i][axis] for i in indices) for axis in range(3)]
                high=[max(coords[i][axis] for i in indices) for axis in range(3)]
                dx,dy,dz=(high[a]-low[a] for a in range(3))
                z0,z1=low[2]-lo.z,high[2]-lo.z
                broad=max(dx/size.x,dy/size.y)>=.35
                thin_z=dz<=.12*size.z
                near_base=z0<=.08*size.z
                top=z0>=eave-.12*size.z and z1>eave+1e-7
                candidate='UNKNOWN'
                if near_base and thin_z and broad:
                    candidate='FOUNDATION'
                elif top and broad and z1-z0<=.50*size.z:
                    candidate='ROOF'
                elif dz>=.35*size.z and max(dx/size.x,dy/size.y)<=.12:
                    candidate='COLUMN'
                elif dz>=.35*size.z and broad and min(dx/size.x,dy/size.y)<=.12:
                    candidate='WALL'
                role='UNKNOWN'
                confidence='UNRESOLVED'
                if len(labels)==1 and len(groups)==1:
                    proposed=labels[0]
                    plausible=(top if proposed in ('ROOF','GABLE') else
                               near_base if proposed=='FOUNDATION' else
                               dz>=.15*size.z if proposed in ('COLUMN','WALL') else
                               len(indices)>=4)
                    if plausible and len(indices)>=4:
                        role=proposed
                        confidence='NAMED_GEOMETRY'
                if confidence=='UNRESOLVED' and candidate!='UNKNOWN':
                    confidence='GEOMETRY_CANDIDATE'
                stat=surface_stats.get(root(indices[0]),{'horizontal':0.,'vertical':0.,'total':0.,'levels':{}})
                total=max(stat['total'],1e-12)
                horizontal=stat['horizontal']/total
                vertical=stat['vertical']/total
                # 미세 장식과 수치 잡음은 높이 단계에서 제외한다.
                levels=sorted(key*height_bin for key,area in stat['levels'].items()
                              if area>=max(stat['horizontal']*.018,dx*dy*.015))
                gaps=[b-a for a,b in zip(levels,levels[1:])]
                regular_steps=(len(levels)>=4 and min(gaps)>height_bin*2
                               and max(gaps)<=min(gaps)*1.45)
                space_role=None
                if regular_steps and horizontal>=.25 and vertical>=.08 and dz>=.12*size.z:
                    space_role='STAIR_TREAD_CANDIDATE'
                elif thin_z and broad and horizontal>=.55 and levels:
                    space_role='FLOOR_SURFACE_CANDIDATE'
                elif role=='DOOR' and vertical>=.45 and dz>=.18*size.z and min(dx,dy)<=max(dx,dy)*.35:
                    space_role='DOOR_COMPONENT_CANDIDATE'
                elif candidate=='WALL' and vertical>=.55:
                    space_role='WALL_BARRIER_CANDIDATE'
                if space_role:
                    space_candidate_counts[space_role]=space_candidate_counts.get(space_role,0)+1
                    if len(space_candidates)<256:
                        space_candidates.append({'mesh':obj.name,'component':indices[0],
                            'candidate':space_role,'boundsSourceUnits':[low,high],
                            'horizontalAreaRatio':horizontal,'verticalAreaRatio':vertical,
                            'upwardSurfaceLevelsSourceUnits':[lo.z+z for z in levels[:64]],
                            'levelsTruncated':len(levels)>64,
                            'semanticReviewRequired':True})
                for i in indices:
                    roles[i]=role
                affected=sum(coords[i].z-lo.z>eave+1e-7 for i in indices)
                if role in ('ROOF','GABLE'):
                    high_roof+=affected
                    if role=='ROOF':
                        roof_points.extend(coords[i] for i in indices)
                else:
                    high_unresolved+=affected
                if role=='FOUNDATION':
                    foundation_bounds.append((z0,z1))
                elif role in ('WALL','COLUMN'):
                    support_bounds.append((z0,z1,role))
                counts[role]=counts.get(role,0)+1
                total_components+=1
                if len(samples)<128:
                    samples.append({'mesh':obj.name,'component':indices[0],'role':role,
                                    'candidate':candidate,'confidence':confidence,
                                    'vertexCount':len(indices),'bounds':[low,high]})
            structural_roles[obj]=roles
        scope=architecture.get('scope','HEIGHT') if architecture is not None else 'NONE'
        if (scope=='COMPONENTS' or auto_eave_evidence is not None) and (not high_roof or high_unresolved):
            raise RuntimeError('BUILDING_STRUCTURAL_ROOF_AMBIGUOUS')
        foundation_top=max((upper for lower,upper in foundation_bounds),default=0.)
        wall_scale=architecture.get('wallHeightScale',1.) if architecture is not None else 1.
        if wall_scale!=1.:
            # 기초의 상단과 처마 사이만 변형. 벽체·기둥과 개구부는 같은 연속 좌표계를 공유한다.
            # 임의의 기초 또는 구조 높이를 추측하지 않고 실제 인식된 지지 부품을 요구한다.
            if not support_bounds or foundation_top>=eave-.15*size.z:
                raise RuntimeError('BUILDING_RECONSTRUCTION_SUPPORT_AMBIGUOUS')
            if not any(lower<=foundation_top+.08*size.z and upper>=eave-.12*size.z
                       for lower,upper,role in support_bounds):
                raise RuntimeError('BUILDING_RECONSTRUCTION_SUPPORT_SPAN_AMBIGUOUS')
            if any(obj.data.shape_keys for obj in original_meshes):
                raise RuntimeError('BUILDING_RECONSTRUCTION_DYNAMIC_STRUCTURE_UNSUPPORTED')
        # 바닥 후보 높이에서 실제 원본 삼각면을 표본 광선으로 읽는다.
        # 닫힌 공간/통과 후보만 산출하며 원본 형상이나 확정 부품 역할은 바꾸지 않는다.
        room_scan={'status':'NO_FLOOR_CANDIDATES','levels':[],
                   'doorOpeningVerified':False,'roomConnectivityVerified':False,
                   'navigationVerified':False,'sourceGeometryModified':False}
        floor_levels=sorted(z for row in space_candidates
                            if row['candidate']=='FLOOR_SURFACE_CANDIDATE'
                            for z in row['upwardSurfaceLevelsSourceUnits'])
        unique_levels=[]
        for z in floor_levels:
            if not unique_levels or z-unique_levels[-1]>size.z*.012:
                unique_levels.append(z)
        if unique_levels and not any(obj.modifiers or obj.data.shape_keys for obj in original_meshes):
            from mathutils.bvhtree import BVHTree
            vertices=[]
            triangles=[]
            for obj in original_meshes:
                offset=len(vertices)
                vertices.extend(obj.matrix_world @ v.co for v in obj.data.vertices)
                obj.data.calc_loop_triangles()
                triangles.extend(tuple(offset+i for i in tri.vertices) for tri in obj.data.loop_triangles)
            tree=BVHTree.FromPolygons(vertices,triangles,all_triangles=True)
            cell=max(size.x,size.y)/48.
            nx=max(1,math.ceil(size.x/cell))
            ny=max(1,math.ceil(size.y/cell))
            dx=size.x/nx
            dy=size.y/ny
            eps=max(size.z*.004,1e-7)
            room_scan['status']='SAMPLED_CANDIDATES'
            room_scan['gridSize']=[nx,ny]
            room_scan['cellSizeSourceUnits']=[dx,dy]
            room_scan['levelSampleTruncated']=len(unique_levels)>8
            room_scan['inputCandidateSampleTruncated']=sum(space_candidate_counts.values())>len(space_candidates)
            dirs=((1,0),(-1,0),(0,1),(0,-1))
            for level_index,z in enumerate(unique_levels[:8]):
                # 절대 미터 단위를 가정하지 않는다. 실제 높이 간격에서 상대 탐침 높이를 산출한다.
                next_z=next((v for v in unique_levels if v>z+size.z*.12),None)
                clearance=min(size.z*.5,next_z-z) if next_z is not None else min(size.z*.5,hi.z-z)
                if clearance<size.z*.12:continue
                cells={}
                for ix in range(nx):
                    for iy in range(ny):
                        x=lo.x+(ix+.5)*dx
                        y=lo.y+(iy+.5)*dy
                        hit,normal,_,_=tree.ray_cast(Vector((x,y,z+eps*3)),Vector((0.,0.,-1.)),eps*6)
                        if hit is None or normal.z<.95 or abs(hit.z-z)>eps*2:continue
                        ceiling,_,_,_=tree.ray_cast(Vector((x,y,hit.z+eps)),Vector((0.,0.,1.)),clearance*1.5)
                        if ceiling is None or ceiling.z-hit.z<clearance*.65:continue
                        cells[(ix,iy)]=(x,y,hit.z)
                links={key:set() for key in cells}
                # 수평 광선으로 셀 사이 실제 벽을 확인한다. 두 높이 모두 비어 있어야 연결한다.
                for key,(x,y,ground) in cells.items():
                    for sx,sy in ((1,0),(0,1)):
                        other=(key[0]+sx,key[1]+sy)
                        if other not in cells:continue
                        ox,oy,og=cells[other]
                        if abs(ground-og)>eps*2:continue
                        direction=Vector((ox-x,oy-y,0.))
                        distance=direction.length
                        direction.normalize()
                        blocked=False
                        for fraction in (.22,.52):
                            start_z=max(ground,og)+clearance*fraction
                            hit,_,_,_=tree.ray_cast(Vector((x,y,start_z)),direction,distance)
                            if hit is not None:
                                blocked=True
                                break
                        if not blocked:
                            links[key].add(other)
                            links[other].add(key)
                # 두 격자 폭의 여유를 가진 중심부를 분리해 방 후보를 얻고 좁은 연결부는 따로 보관한다.
                core={key for key in cells if len(links[key])==4
                      and all(len(links[n])==4 for n in links[key])}
                remaining=set(core)
                rooms=[]
                room_ids={}
                while remaining:
                    seed=min(remaining)
                    remaining.remove(seed)
                    stack=[seed]
                    region=[seed]
                    while stack:
                        key=stack.pop()
                        for n in sorted(links[key]&remaining):
                            remaining.remove(n)
                            stack.append(n)
                            region.append(n)
                    if len(region)<4:continue
                    rid=len(rooms)
                    for key in region:room_ids[key]=rid
                    rooms.append({'id':rid,'coreCellCount':len(region),
                        'centerSourceUnits':[sum(cells[k][axis] for k in region)/len(region) for axis in range(3)],
                        'coreBoundsXYSourceUnits':[[min(cells[k][0] for k in region)-dx/2,min(cells[k][1] for k in region)-dy/2],
                                                   [max(cells[k][0] for k in region)+dx/2,max(cells[k][1] for k in region)+dy/2]]})
                # 여러 방 중심부에 접하는 좁은 연결 영역을 별도로 보고한다.
                remaining=set(cells)-set(room_ids)
                connections=[]
                while remaining:
                    seed=min(remaining)
                    remaining.remove(seed)
                    stack=[seed]
                    region=[seed]
                    touched=set()
                    while stack:
                        key=stack.pop()
                        touched.update(room_ids[n] for n in links[key] if n in room_ids)
                        for n in sorted(links[key]&remaining):
                            remaining.remove(n)
                            stack.append(n)
                            region.append(n)
                    if len(touched)>=2:
                        connections.append({'roomIds':sorted(touched),'connectorCellCount':len(region),
                            'centerSourceUnits':[sum(cells[k][axis] for k in region)/len(region) for axis in range(3)],
                            'kind':'SAMPLED_OPEN_SPACE_CONNECTION_CANDIDATE'})
                room_scan['levels'].append({'floorHeightSourceUnits':z,'sampleClearanceSourceUnits':clearance,
                    'supportedEnclosedCellCount':len(cells),'roomCoreCount':len(rooms),
                    'roomCores':rooms[:64],'roomSampleTruncated':len(rooms)>64,
                    'connectionCandidates':connections[:64],'connectionSampleTruncated':len(connections)>64})
        elif unique_levels:
            room_scan['status']='DYNAMIC_SOURCE_REQUIRES_REVIEW'
        structural_evidence={'method':'CONNECTED_MESH_COMPONENTS_NAME_AND_BOUNDS',
            'autoEave':auto_eave_evidence,
            'variant':variant_plan,
            'componentCount':total_components,'roleCounts':counts,'sampleComponents':samples,
            'sampleTruncated':total_components>len(samples),'eaveHeightSourceUnits':eave,
            'roofScope':scope,'roofVerticesAboveEave':high_roof,
            'foundationTopSourceUnits':foundation_top,
            'wallHeightScaleRequested':wall_scale,
            'supportComponentCount':len(support_bounds),
            'foundationComponentCount':len(foundation_bounds),
            'attachmentMapping':'CONTINUOUS_FOUNDATION_EAVE_ROOF' if wall_scale!=1. else 'ORIGINAL_EAVE_MAPPING',
            'otherVerticesAboveEave':high_unresolved,
            'spaceRecognition':{'method':'CONNECTED_COMPONENT_WORLD_TRIANGLE_SURFACES',
                'candidateCounts':space_candidate_counts,'candidates':space_candidates,
                'sampleTruncated':sum(space_candidate_counts.values())>len(space_candidates),
                'coordinateSpace':'SOURCE_WORLD_UNITS','doorOpeningVerified':False,
                'roomConnectivityVerified':False,'navigationVerified':False,
                'sourceGeometryModifiedByRecognition':False,'semanticReviewRequired':True,
                'roomSpaceSampling':room_scan},
            'logicalSegmentationOnly':True,'sourceTopologyPreserved':True,
            'runtimeVerified':False}
    if architecture is not None and architecture.get('storeys',1)>1:
        # 기존 1층 외벽·창호·기초를 보존한다. 혼합 메시와 내부 장애물은 자동 확장하지 않는다.
        allowed={'ROOF','GABLE','WALL','WINDOW','DOOR','FOUNDATION','FLOOR'}
        if any(not roles or len(set(roles))!=1 or set(roles)-allowed or obj.data.shape_keys
               for obj,roles in structural_roles.items()):
            raise RuntimeError('BUILDING_RECONSTRUCTION_STOREYS_AMBIGUOUS_PARTS')
        walls=[obj for obj,roles in structural_roles.items() if roles[0]=='WALL']
        foundations=[obj for obj,roles in structural_roles.items() if roles[0]=='FOUNDATION']
        if not walls or not foundations:
            raise RuntimeError('BUILDING_RECONSTRUCTION_STOREYS_SUPPORT_REQUIRED')
        wall_points=[obj.matrix_world @ v.co for obj in walls for v in obj.data.vertices]
        ground=lo.z+foundation_top
        top=max(p.z for p in wall_points)
        level_h=top-ground
        xmin,xmax=min(p.x for p in wall_points),max(p.x for p in wall_points)
        ymin,ymax=min(p.y for p in wall_points),max(p.y for p in wall_points)
        w,d=xmax-xmin,ymax-ymin
        if not (2.8<=level_h<=4.5 and 5.4<=w<=12. and 5.<=d<=16.
                and abs(top-lo.z-eave)<=.025*size.z):
            raise RuntimeError('BUILDING_RECONSTRUCTION_STOREYS_DIMENSIONS_UNSUPPORTED')
        tol=.015
        top_points=[p for p in wall_points if abs(p.z-top)<=tol]
        corners=[(xmin,ymin),(xmax,ymin),(xmax,ymax),(xmin,ymax)]
        if any(not any(abs(p.x-x)<=tol and abs(p.y-y)<=tol for p in top_points) for x,y in corners):
            raise RuntimeError('BUILDING_RECONSTRUCTION_STOREYS_RECTANGULAR_SUPPORT_REQUIRED')
        # 실제 벽 상단의 내부 모서리로 벽 두께를 추정한다.
        candidates=sorted({round(p.x-xmin,3) for p in top_points if .15<=p.x-xmin<=.65})
        thickness=next((t for t in candidates if all(
            any(abs(p.x-x)<=tol and abs(p.y-y)<=tol for p in top_points)
            for x,y in ((xmin+t,ymin+t),(xmax-t,ymin+t),(xmax-t,ymax-t),(xmin+t,ymax-t)))),None)
        if thickness is None:
            raise RuntimeError('BUILDING_RECONSTRUCTION_STOREYS_WALL_THICKNESS_AMBIGUOUS')
        wall_mats={slot.material for obj in walls for slot in obj.material_slots if slot.material}
        floor_mats={slot.material for obj in foundations for slot in obj.material_slots if slot.material}
        if len(wall_mats)!=1 or len(floor_mats)!=1:
            raise RuntimeError('BUILDING_RECONSTRUCTION_STOREYS_MATERIAL_AMBIGUOUS')
        ix0,ix1=xmin+thickness,xmax-thickness
        iy0,iy1=ymin+thickness,ymax-thickness
        steps=math.ceil(level_h/.18)
        run=steps*.26
        sx1=ix1-.20; sx0=sx1-1.10
        sy0=(iy0+iy1-run)*.5; sy1=sy0+run
        if sx0-ix0<1.10 or sy0-iy0<1.10 or iy1-sy1<1.10:
            raise RuntimeError('BUILDING_RECONSTRUCTION_STOREYS_STAIRS_SPACE_INSUFFICIENT')
        # 계단과 양쪽 착지 영역에 원본 벽/창호/천장 등이 침범하는지 보수적으로 확인한다.
        for obj,roles in structural_roles.items():
            if roles[0] in ('ROOF','GABLE'):
                continue
            coords=[obj.matrix_world @ v.co for v in obj.data.vertices]
            for poly in obj.data.polygons:
                pts=[coords[i] for i in poly.vertices]
                if (max(p.x for p in pts)>sx0 and min(p.x for p in pts)<sx1
                        and max(p.y for p in pts)>sy0-1.10 and min(p.y for p in pts)<sy1+1.10
                        and max(p.z for p in pts)>ground+.025 and min(p.z for p in pts)<top+.025):
                    raise RuntimeError('BUILDING_RECONSTRUCTION_STOREYS_INTERIOR_OBSTRUCTION')
        for obj,roles in structural_roles.items():
            if roles[0]=='FLOOR' and max((obj.matrix_world @ v.co).z for v in obj.data.vertices)>ground+.15:
                raise RuntimeError('BUILDING_RECONSTRUCTION_STOREYS_SOURCE_LEVEL_AMBIGUOUS')
        interior=architecture.get('interior','OPEN')
        corridor_width=1.25
        partition_x=sx0-corridor_width
        if interior=='ROOMS' and (partition_x-ix0<2.35 or (iy1-iy0)*.5<2.35):
            raise RuntimeError('BUILDING_RECONSTRUCTION_INTERIOR_ROOM_SPACE_INSUFFICIENT')
        storey_plan={'bounds':(xmin,xmax,ymin,ymax,ground,top),'wallThickness':thickness,
                     'storeys':architecture['storeys'],'interior':interior,'partitionX':partition_x,
                     'inner':(ix0,ix1,iy0,iy1),'shaft':(sx0,sx1,sy0,sy1),
                     'steps':steps,'height':level_h,'wallMat':next(iter(wall_mats)),
                     'floorMat':next(iter(floor_mats))}
        structural_evidence['storeyExpansion']={'sourceStoreys':1,'targetStoreys':storey_plan['storeys'],
            'interiorLayout':interior,'corridorWidthSourceUnits':corridor_width if interior=='ROOMS' else None,
            'sourceStoreysAssumption':'SINGLE_LEVEL_APPROVED_RECTANGULAR_SOURCE',
            'levelHeightSourceUnits':level_h,'wallThicknessSourceUnits':thickness,
            'stairSteps':steps,'stairWidthSourceUnits':1.10,'stairRunSourceUnits':run,
            'stairRiseSourceUnits':level_h/steps,'landingMinimumSourceUnits':1.10,
            'originalGroundFloorPreserved':True,'runtimeVerified':False}
    # 지붕 원형의 좌표별 높이 함수. 기존 지붕 재질/두께를 보존하며 같은 지지 경계의
    # 형태끼리 변환한다. 박공 끝벽을 무너뜨리는 교차 계열 변환은 재구축 단계에서 처리한다.
    def roof_profile(kind,u,v):
        across=max(0.,1.-min(1.,abs(u)))
        along=max(0.,1.-min(1.,abs(v)))
        if kind=='GABLE':
            return across
        if kind=='CURVED_GABLE':
            return math.sqrt(max(0.,1.-min(1.,abs(u))**2))
        if kind=='HIP':
            return min(across,2.*along)
        if kind=='CURVED_HIP':
            return math.sqrt(max(0.,1.-min(1.,abs(u))**2))*math.sqrt(max(0.,1.-min(1.,abs(v))**2))
        if kind=='LOW_SLOPE_HIP':
            return .18*min(across,2.*along)
        raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_PROFILE_INVALID')
    if architecture is not None and architecture.get('rebuildRoof'):
        # 승인 원본의 벽체·창호·기초를 그대로 사용하고 분리된 지붕/박공만 재구축한다.
        # 혼합 메시, 다중 재질 지붕, 비직사각 지지 구조는 자동 대체하지 않는다.
        roof_objects=[obj for obj,roles in structural_roles.items() if roles and set(roles)=={'ROOF'}]
        gable_objects=[obj for obj,roles in structural_roles.items() if roles and set(roles)=={'GABLE'}]
        wall_objects=[obj for obj,roles in structural_roles.items() if roles and set(roles)=={'WALL'}]
        if len(roof_objects)!=1 or not wall_objects or any(obj.data.shape_keys for obj in original_meshes):
            raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_REBUILD_PARTS_UNSUPPORTED')
        old_roof=roof_objects[0]
        roof_mats={slot.material for slot in old_roof.material_slots if slot.material}
        wall_mats={slot.material for obj in wall_objects+gable_objects for slot in obj.material_slots if slot.material}
        if len(roof_mats)!=1 or len(wall_mats)!=1:
            raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_REBUILD_MATERIAL_AMBIGUOUS')
        wall_points=[obj.matrix_world @ v.co for obj in wall_objects for v in obj.data.vertices]
        top=max(p.z for p in wall_points)
        xmin,xmax=min(p.x for p in wall_points),max(p.x for p in wall_points)
        ymin,ymax=min(p.y for p in wall_points),max(p.y for p in wall_points)
        w,d=xmax-xmin,ymax-ymin
        tol=.018*min(w,d)
        if min(w,d)<=1e-6 or abs(top-lo.z-eave)>.035*size.z:
            raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_REBUILD_EAVE_MISMATCH')
        corners=[(xmin,ymin),(xmax,ymin),(xmax,ymax),(xmin,ymax)]
        if any(not any(abs(p.x-x)<=tol and abs(p.y-y)<=tol and abs(p.z-top)<=tol
                       for p in wall_points) for x,y in corners):
            raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_REBUILD_RECTANGULAR_SUPPORT_REQUIRED')
        roof_min=[min(p[i] for p in roof_points) for i in range(3)]
        roof_max=[max(p[i] for p in roof_points) for i in range(3)]
        if (roof_min[0]>xmin+tol or roof_max[0]<xmax-tol or roof_min[1]>ymin+tol or roof_max[1]<ymax-tol
                or abs(roof_min[2]-top)>.12*size.z):
            raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_REBUILD_SOURCE_FOOTPRINT_MISMATCH')
        source_peak=roof_max[2]-top
        if source_peak<=1e-6:
            raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_REBUILD_SOURCE_RISE_INVALID')
        target=architecture['targetRoof']
        if culture_plan is not None:
            purpose=culture_plan['purpose']
            if purpose!='HOUSE' and (w< (7.2 if purpose in ('WAREHOUSE','CIVIC_HALL') else 6.4)
                    or top-lo.z-foundation_top<(3.4 if purpose=='WAREHOUSE' else 3.0)):
                raise RuntimeError('BUILDING_RECONSTRUCTION_CULTURE_PURPOSE_DIMENSIONS_UNSUPPORTED')
            rise=min(.65*min(w,d),max(.015*min(w,d),
                min(w,d)*culture_plan['riseToShortSpan']*architecture['riseScale']))
            culture_plan['appliedRiseSourceUnits']=rise
            structural_evidence['cultureConversion']=culture_plan
        else:
            rise=min(.65*min(w,d),max(.18*min(w,d),source_peak*architecture['riseScale']))
        if target=='FLAT':
            rise=.015*min(w,d)
        if culture_plan is not None:
            culture_plan['appliedRiseSourceUnits']=rise
        if target=='DOME' and max(w,d)/min(w,d)>1.25:
            raise RuntimeError('BUILDING_RECONSTRUCTION_DOME_SUPPORT_TOO_ELONGATED')
        thick=.025*min(w,d)
        roof_rebuild={'objects':roof_objects+gable_objects,'roofMat':next(iter(roof_mats)),
                      'wallMat':next(iter(wall_mats)),'bounds':(xmin,xmax,ymin,ymax,top),
                      'rise':rise,'thickness':thick,'target':target,'axis':architecture['ridgeAxis']}
        if culture_plan is not None and culture_plan['replaceSurfaces']:
            # 승인 원본은 그대로 두고 새 파생본의 벽/지붕/기초 재질만 교체한다.
            # 유리·문·장식 등 복합 재질의 의미를 추측하지 않는다.
            palette={
                'IBERIAN_TERRACOTTA':('PLASTER',(.78,.61,.39),'TERRACOTTA',(.48,.17,.075)),
                'NORTH_SEA_BRICK':('BRICK',(.42,.16,.09),'SLATE',(.15,.20,.23)),
                'JOSEON_HANOK':('PLASTER',(.80,.77,.69),'SLATE',(.15,.16,.18)),
                'OTTOMAN_TIMBER':('STONE',(.58,.51,.41),'TERRACOTTA',(.48,.17,.075)),
                'SWAHILI_CORAL':('CORAL',(.80,.77,.66),'PLASTER',(.69,.65,.52)),
                'MING_BRICK':('BRICK',(.36,.37,.36),'SLATE',(.15,.16,.18)),
                'EDO_MACHIYA':('TIMBER',(.31,.21,.13),'SLATE',(.15,.16,.18)),
                'MALABAR_LATERITE':('LATERITE',(.49,.26,.15),'TERRACOTTA',(.48,.17,.075)),
                'OMANI_EARTH':('EARTH',(.67,.48,.30),'PLASTER',(.69,.65,.52)),
                'CARIBBEAN_COLONIAL':('PLASTER',(.83,.77,.55),'TERRACOTTA',(.48,.17,.075))}
            wk,wc,rk,rc=palette[culture_plan['style']]
            wall_new=material('Architecture_ConvertedWall',wc,.89,0.)
            roof_new=material('Architecture_ConvertedRoof',rc,.86,0.)
            foundation_objects=[obj for obj,roles in structural_roles.items() if roles and set(roles)=={'FOUNDATION'}]
            foundation_new=None
            surface_specs=[(wall_new,wk,1.20,.89),(roof_new,rk,1.20,.86)]
            if foundation_objects:
                foundation_new=material('Architecture_ConvertedFoundation',(.62,.53,.39),.91,0.)
                surface_specs.append((foundation_new,'STONE',1.60,.91))
            architecture_surface_maps(surface_specs,256,culture_plan['weathering'])
            # 원본 UV 층과 면/정점은 보존한다. 새 반복 재질에는 별도 미터 단위 UV를 지정한다.
            for obj,mat,period in [(obj,wall_new,1.20) for obj in wall_objects]+[(obj,foundation_new,1.60) for obj in foundation_objects]:
                if obj.data.users>1:
                    obj.data=obj.data.copy()
                mesh=obj.data
                mesh.materials.append(mat)
                slot=len(mesh.materials)-1
                for poly in mesh.polygons:
                    poly.material_index=slot
                uv=mesh.uv_layers.new(name='ArchitectureConvertedMetricUV')
                mesh.uv_layers.active=uv
                uv.active_render=True
                normal_matrix=obj.matrix_world.to_3x3().inverted_safe().transposed()
                for poly in mesh.polygons:
                    normal=normal_matrix @ poly.normal
                    normal_axis=max(range(3),key=lambda axis:abs(normal[axis]))
                    axes=[axis for axis in range(3) if axis!=normal_axis]
                    for li in poly.loop_indices:
                        p=obj.matrix_world @ mesh.vertices[mesh.loops[li].vertex_index].co
                        uv.data[li].uv=(p[axes[0]]/period,p[axes[1]]/period)
                obj['vibeUvMode']='GENERATED_ARCHITECTURE_METRIC_UV'
            roof_rebuild['roofMat']=roof_new
            roof_rebuild['wallMat']=wall_new
            roof_rebuild['surfacePeriod']=1.20
            culture_plan['surfaceConversion']={'wall':wk,'roof':rk,'foundation':'STONE' if foundation_objects else None,
                'textureSize':256,'maps':['BASE_COLOR','NORMAL','ROUGHNESS'],
                'convertedWallObjects':len(wall_objects),'convertedFoundationObjects':len(foundation_objects),
                'sourceUvLayerRetained':True,'windowDoorMaterialsPreserved':True,
                'weatheringIntensity':culture_plan['weathering'],
                'weatheringMode':'SURFACE_COLOR_NORMAL_ROUGHNESS' if culture_plan['weathering']>0. else 'NONE',
                'structuralDamageAdded':False}
        structural_evidence['roofFormConversion']={'source':architecture['sourceRoof'],'target':target,
            'ridgeAxis':architecture['ridgeAxis'],'topologyRebuild':True,'rectangularSupportCorners':4,
            'roofMaterialReused':not (culture_plan and culture_plan['replaceSurfaces']),
            'wallMaterialReused':not (culture_plan and culture_plan['replaceSurfaces']),'originalRoofUvPreserved':False,
            'newRoofUvMode':'METRIC_REPEAT' if 'surfacePeriod' in roof_rebuild else 'PLANAR_WORLD','supportBoundaryPreservedByProfile':True}
    elif architecture is not None and 'targetRoof' in architecture:
        source_kind,target_kind=architecture['sourceRoof'],architecture['targetRoof']
        gable_types=('GABLE','CURVED_GABLE')
        if (source_kind in gable_types)!=(target_kind in gable_types):
            raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_SUPPORT_REBUILD_REQUIRED')
        if any(obj.data.shape_keys for obj in original_meshes) or len(roof_points)<16:
            raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_SAMPLING_INSUFFICIENT')
        axis=0 if architecture['ridgeAxis']=='Y' else 1
        along_axis=1-axis
        cross_min=min(p[axis] for p in roof_points)
        cross_max=max(p[axis] for p in roof_points)
        along_min=min(p[along_axis] for p in roof_points)
        along_max=max(p[along_axis] for p in roof_points)
        half_cross=(cross_max-cross_min)*.5
        half_along=(along_max-along_min)*.5
        if min(half_cross,half_along)<1e-6:
            raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_FOOTPRINT_INVALID')
        cross_center=(cross_min+cross_max)*.5
        along_center=(along_min+along_max)*.5
        peak=max(p.z-lo.z for p in roof_points)-eave
        amplitude=peak/(.18 if source_kind=='LOW_SLOPE_HIP' else 1.)
        if peak<=1e-6 or amplitude>.65*size.z:
            raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_RISE_INVALID')
        normalized=[((p[axis]-cross_center)/half_cross,(p[along_axis]-along_center)/half_along,
                     (p.z-lo.z-eave)/amplitude) for p in roof_points]
        # 표면의 X/Y 표본 및 원형 적합도가 낮으면 단순 사각 지붕으로 오인하지 않는다.
        if len({round(u,2) for u,v,z in normalized})<5 or len({round(v,2) for u,v,z in normalized})<3:
            raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_SAMPLING_INSUFFICIENT')
        errors=sorted(abs(z-roof_profile(source_kind,u,v)) for u,v,z in normalized)
        if errors[len(errors)//2]>.12 or errors[-1]>.35:
            raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_SOURCE_FORM_MISMATCH')
        if max(abs(roof_profile(target_kind,u,v)-roof_profile(source_kind,u,v))
               for u,v,z in normalized)<.06:
            raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_TARGET_SAMPLING_INSUFFICIENT')
        roof_shape=(axis,along_axis,cross_center,along_center,half_cross,half_along,amplitude,source_kind,target_kind)
        structural_evidence['roofFormConversion']={'source':source_kind,'target':target_kind,
            'ridgeAxis':architecture['ridgeAxis'],'sourceSampleCount':len(normalized),
            'sourceMedianRelativeDeviation':errors[len(errors)//2],
            'sourceMaxRelativeDeviation':errors[-1],
            'supportBoundaryPreservedByProfile':True,'topologyRebuild':False}
    def smooth(t):
        t=max(0.,min(1.,t))
        return t*t*(3-2*t)
    def transform(pos,intensity,role=None):
        if body_plan=='WORLD':
            width=1+(float(morph.get('width',1))-1)*intensity
            depth=1+(float(morph.get('depth',1))-1)*intensity
            height=1+(float(morph.get('height',1))-1)*intensity
            z=pos.z-lo.z
            if storey_plan is not None and role in ('ROOF','GABLE'):
                return Vector((pos.x,pos.y,pos.z+storey_plan['height']*(storey_plan['storeys']-1)))
            if architecture is not None and roof_rebuild is None and (architecture.get('scope','HEIGHT')=='HEIGHT' or role in ('ROOF','GABLE')):
                # 연속 단조 높이 변형: 처마 아래는 그대로, 지붕과 박공을 함께 변형한다.
                eave=architecture['eaveRatio']*size.z
                roof_delta=max(0.,z-eave)*(architecture['riseScale']-1)*intensity
                if roof_shape is not None:
                    axis,along_axis,cx,cy,hx,hy,amplitude,source_kind,target_kind=roof_shape
                    u=(pos[axis]-cx)/hx
                    v=(pos[along_axis]-cy)/hy
                    before=roof_profile(source_kind,u,v)
                    after=roof_profile(target_kind,u,v)
                    # 지붕의 같은 수평 좌표에 있는 상하 표면은 동일량 이동해 두께를 보존한다.
                    # 박공 벽체는 처마 고정, 상단 프로필에 비례해 변환한다.
                    displacement=(after-before)*amplitude
                    if role=='GABLE':
                        displacement*=max(0.,min(1.,(z-eave)/max(1e-7,before*amplitude)))
                    roof_delta=displacement*intensity+max(0.,z-eave+displacement)*(architecture['riseScale']-1)*intensity
            else:
                roof_delta=0.
            if architecture is not None:
                # 모든 부품에 동일한 기초~처마 좌표 매핑을 적용한다.
                # 처마 위 지붕은 벽체 높이 변화량만큼 함께 이동한 후 자체 경사를 변형한다.
                wall_delta=max(0.,min(z,architecture['eaveRatio']*size.z)-foundation_top)
                z+=wall_delta*(architecture.get('wallHeightScale',1.)-1)*intensity+roof_delta
            return Vector((center.x+(pos.x-center.x)*width,
                           center.y+(pos.y-center.y)*depth,
                           lo.z+z*height))
        height=(pos.z-lo.z)/size.z
        side=abs((pos.x-center.x)/(size.x*.5))
        head=smooth((height-.66)/.23)
        legs=1-smooth((height-.23)/.22)
        torso=smooth((height-.22)/.19)*(1-smooth((height-.68)/.16))
        arms=torso*smooth((side-.45)/.40)
        torso*=1-arms
        weights={'head':head,'torso':torso,'arms':arms,'legs':legs}
        blend=sum((float(morph.get(key,1.))-1)*weight for key,weight in weights.items())
        muscle=float(morph.get('muscle',0))*intensity
        monster=float(morph.get('monster',0))*intensity
        lateral=1+intensity*blend+muscle*(.19*torso+.12*arms)
        depth=1+intensity*blend*.72+monster*.22*head
        x=center.x+(pos.x-center.x)*(lateral+monster*.11*head)
        y=center.y+(pos.y-center.y)*depth
        z=pos.z+intensity*((float(morph.get('head',1))-1)*head*(pos.z-(lo.z+size.z*.81))
             +(float(morph.get('legs',1))-1)*legs*(pos.z-(lo.z+size.z*.26)))
        return Vector((x,y,z))
    # Retry degraded amplitudes, always regenerating from original source vertices.
    # This checks static geometry only; neither render quality nor native runtime passes.
    # 공유 메시 인스턴스는 세계 좌표가 다르므로 변형 전에 개별 데이터로 분리한다.
    # 표정/형태 키 역시 원본 좌표에서 함께 변형해 재시도마다 누적되지 않게 한다.
    original_coords=[]
    for obj in original_meshes:
        if obj.data.users>1:
            obj.data=obj.data.copy()
        keys=obj.data.shape_keys
        shape_coords=[]
        if keys:
            if detail!='KEEP' or any(row['mode']=='EXTRUDE' for row in additions):
                raise RuntimeError('RECONSTRUCTION_SHAPE_KEY_TOPOLOGY_REQUIRES_REVIEW')
            for key in keys.key_blocks:
                shape_coords.append((key.name,[point.co.copy() for point in key.data]))
        original_coords.append((obj,[v.co.copy() for v in obj.data.vertices],shape_coords))
    max_face_count=450000
    selected_factor=None
    trials=[]
    for factor in ((1.,) if roof_shape is not None or roof_rebuild is not None or storey_plan is not None else (1.,.8,.6)):
        for obj,positions,shape_coords in original_coords:
            inv=obj.matrix_world.inverted_safe()
            for vert,point in zip(obj.data.vertices,positions):
                role=structural_roles[obj][vert.index] if obj in structural_roles else None
                vert.co=inv @ transform(obj.matrix_world @ point,factor,role)
            for name,points in shape_coords:
                key=obj.data.shape_keys.key_blocks[name]
                for index,(vertex,point) in enumerate(zip(key.data,points)):
                    role=structural_roles[obj][index] if obj in structural_roles else None
                    vertex.co=inv @ transform(obj.matrix_world @ point,factor,role)
            obj.data.update()
        valid=True;triangles=0
        for obj in original_meshes:
            mesh=obj.data
            mesh.calc_loop_triangles()
            triangles+=len(mesh.loop_triangles)
            if any(not all(math.isfinite(v) for v in vert.co) for vert in mesh.vertices):
                valid=False
            if mesh.shape_keys and any(
                    not all(math.isfinite(v) for v in point.co)
                    for key in mesh.shape_keys.key_blocks for point in key.data):
                valid=False
            if any(tri.area<=1e-11 for tri in mesh.loop_triangles):
                valid=False
        trials.append({'factor':factor,'staticGeometryPass':valid and 4<=triangles<=max_face_count,
                       'triangles':triangles})
        if valid and 4<=triangles<=max_face_count:
            selected_factor=factor;break
    if selected_factor is None: raise RuntimeError('RECONSTRUCTION_MORPH_STATIC_QA_FAILED')
    if structural_evidence is not None and architecture is not None:
        structural_evidence['wallHeightScaleApplied']=1.+(architecture.get('wallHeightScale',1.)-1.)*selected_factor
        structural_evidence['roofRiseScaleApplied']=1.+(architecture['riseScale']-1.)*selected_factor
        structural_evidence['eaveDisplacementSourceUnits']=(architecture['eaveRatio']*size.z-foundation_top)*(structural_evidence['wallHeightScaleApplied']-1.)
        if variant_plan is not None:
            # 축소 재시도 결과는 요청한 변형과 동일하다고 기록하지 않는다.
            variant_plan['wallHeightScaleApplied']=structural_evidence['wallHeightScaleApplied']
            variant_plan['roofRiseScaleApplied']=structural_evidence['roofRiseScaleApplied']
            variant_plan['requestedAmplitudeRetained']=abs(selected_factor-1.)<1e-9
            if not variant_plan['requestedAmplitudeRetained']:
                raise RuntimeError('BUILDING_RECONSTRUCTION_VARIANT_AMPLITUDE_HELD')
    rig_adjusted=0
    if ASSET_ARMATURES and morph:
        for rig in ASSET_ARMATURES:
            if rig.type!='ARMATURE': raise RuntimeError('RECONSTRUCTION_INVALID_RIG')
            originals=[(bone.name,rig.matrix_world @ bone.head_local,
                        rig.matrix_world @ bone.tail_local) for bone in rig.data.bones]
            bpy.ops.object.select_all(action='DESELECT')
            rig.select_set(True);bpy.context.view_layer.objects.active=rig
            bpy.ops.object.mode_set(mode='EDIT')
            try:
                inverse=rig.matrix_world.inverted_safe()
                for name,head,tail in originals:
                    edit=rig.data.edit_bones.get(name)
                    if not edit: raise RuntimeError('RECONSTRUCTION_RIG_BONE_LOST')
                    new_head=inverse @ transform(head,selected_factor)
                    new_tail=inverse @ transform(tail,selected_factor)
                    if (new_tail-new_head).length<1e-5:
                        raise RuntimeError('RECONSTRUCTION_RIG_BONE_COLLAPSED')
                    edit.head=new_head;edit.tail=new_tail
                    rig_adjusted+=1
            finally:
                bpy.ops.object.mode_set(mode='OBJECT')
    removed=[]
    for kind in removals:
        candidates=[obj for obj in ASSET_OBJECTS if
                    re.search(r'(^|[_ .-])'+re.escape(kind)+r'($|[_ .-])',obj.name,re.I)]
        if not candidates or len(candidates)==len(ASSET_OBJECTS):
            raise RuntimeError('RECONSTRUCTION_REMOVAL_NO_SEPARATE_SOURCE_PART:'+kind)
        for obj in candidates:
            source_name=obj.name
            ASSET_OBJECTS.remove(obj)
            bpy.data.objects.remove(obj,do_unlink=True)
            removed.append({'kind':kind,'sourceMesh':source_name})
    derived=[]
    parts=[]
    swap=False
    if architecture is not None and architecture.get('damage'):
        # 게임용 정적 손상 파생본: 검토 지정 독립 부재만 제거한다.
        # 실제 구조의 파괴 물리나 재난 안전 판단을 추정하지 않는다.
        damage=architecture['damage']
        names=set(damage['parts'])
        by_name={obj.name:obj for obj in original_meshes}
        if not names<=set(by_name):
            raise RuntimeError('BUILDING_RECONSTRUCTION_DAMAGE_PART_NOT_FOUND')
        targets=[by_name[name] for name in damage['parts']]
        def single_role(obj):
            roles=structural_roles.get(obj,[])
            return roles[0] if roles and len(set(roles))==1 else 'UNKNOWN'
        if any(single_role(obj) not in ('ROOF','GABLE','WALL','EXTENSION') or obj.data.shape_keys
               for obj in targets) or any(single_role(obj)=='UNKNOWN' for obj in original_meshes):
            raise RuntimeError('BUILDING_RECONSTRUCTION_DAMAGE_PART_AMBIGUOUS')
        remaining=[obj for obj in original_meshes if obj not in targets]
        original_walls=[obj for obj in original_meshes if single_role(obj)=='WALL']
        roof_objects=[obj for obj in original_meshes if single_role(obj) in ('ROOF','GABLE')]
        removed_walls=[obj for obj in targets if single_role(obj)=='WALL']
        if not any(single_role(obj)=='FOUNDATION' for obj in remaining) or not any(single_role(obj)=='WALL' for obj in remaining):
            raise RuntimeError('BUILDING_RECONSTRUCTION_DAMAGE_BASE_OR_WALL_REQUIRED')
        if damage['stage']=='DAMAGED':
            if len(targets)>max(1,len(original_meshes)//3) or len(removed_walls)>1:
                raise RuntimeError('BUILDING_RECONSTRUCTION_DAMAGE_EXCESSIVE')
        elif not roof_objects or not all(obj in targets for obj in roof_objects) or not removed_walls or len(original_walls)<2:
            raise RuntimeError('BUILDING_RECONSTRUCTION_COLLAPSE_REQUIRES_SEPARATE_ROOF_AND_WALL')
        # 제거할 부재는 폐합 메시만 허용하며 남은 부재의 원본 면에는 손대지 않는다.
        for obj in targets:
            bm=bmesh.new()
            try:
                bm.from_mesh(obj.data)
                if not bm.faces or any(not edge.is_manifold for edge in bm.edges):
                    raise RuntimeError('BUILDING_RECONSTRUCTION_DAMAGE_OPEN_SOURCE_PART')
            finally:
                bm.free()
        debris_rows=[]
        debris_held=[]
        if damage.get('debris',False):
            # 실제 원본 폐합 부재를 정적 잔해로 옮긴다. 임의 축소·파쇄나 물리 시뮬레이션은 하지 않는다.
            from mathutils import Matrix
            from mathutils.bvhtree import BVHTree
            foundations=[obj for obj in remaining if single_role(obj)=='FOUNDATION']
            if len(foundations)!=1:
                raise RuntimeError('BUILDING_RECONSTRUCTION_DEBRIS_SINGLE_SUPPORT_REQUIRED')
            slab=foundations[0]
            if slab.modifiers or slab.data.shape_keys:
                raise RuntimeError('BUILDING_RECONSTRUCTION_DEBRIS_DYNAMIC_SUPPORT')
            slab_points=[slab.matrix_world @ v.co for v in slab.data.vertices]
            if not slab_points:
                raise RuntimeError('BUILDING_RECONSTRUCTION_DEBRIS_EMPTY_SUPPORT')
            xmin,xmax=min(v.x for v in slab_points),max(v.x for v in slab_points)
            ymin,ymax=min(v.y for v in slab_points),max(v.y for v in slab_points)
            ground=max(v.z for v in slab_points)
            if xmax-xmin<.5 or ymax-ymin<.5:
                raise RuntimeError('BUILDING_RECONSTRUCTION_DEBRIS_SUPPORT_TOO_SMALL')
            slab.data.calc_loop_triangles()
            support=BVHTree.FromPolygons(slab_points,[tuple(t.vertices) for t in slab.data.loop_triangles],all_triangles=True)
            occupied=[]
            for obj in remaining:
                if obj==slab:continue
                vertices=[obj.matrix_world @ v.co for v in obj.data.vertices]
                if vertices:
                    occupied.append(([min(v[i] for v in vertices) for i in range(3)],
                                     [max(v[i] for v in vertices) for i in range(3)]))
            # 작은 부재부터 최대 8개를 배치하고 큰 부재 또는 빈 공간 부족은 명시적으로 보류한다.
            ordered=sorted(targets,key=lambda obj:(len(obj.data.vertices),obj.name))
            for obj in ordered:
                if len(debris_rows)>=8 or obj.modifiers or obj.constraints or obj.animation_data:
                    debris_held.append(obj.name)
                    continue
                world=[obj.matrix_world @ v.co for v in obj.data.vertices]
                if not world:
                    debris_held.append(obj.name)
                    continue
                origin=Vector(tuple((min(v[i] for v in world)+max(v[i] for v in world))*.5 for i in range(3)))
                orientations=(('X',math.pi/2),('Y',math.pi/2),('X',-math.pi/2),('Y',-math.pi/2),('Z',0.))
                # 가장 낮은 정착 자세를 먼저 시도한다. 원본 정점·UV·재질은 그대로 유지한다.
                poses=[]
                for axis,angle in orientations:
                    matrix=Matrix.Translation(origin) @ Matrix.Rotation(angle,4,axis) @ Matrix.Translation(-origin) @ obj.matrix_world
                    pts=[matrix @ v.co for v in obj.data.vertices]
                    low=[min(v[i] for v in pts) for i in range(3)]
                    high=[max(v[i] for v in pts) for i in range(3)]
                    poses.append((high[2]-low[2],matrix,low,high,axis,angle))
                chosen=None
                for h,matrix,low,high,axis,angle in sorted(poses,key=lambda pose:pose[0]):
                    width,depth=high[0]-low[0],high[1]-low[1]
                    if min(width,depth,h)<=1e-6 or h>1.2 or width+.10>xmax-xmin or depth+.10>ymax-ymin:
                        continue
                    for iy in range(5):
                        for ix in range(5):
                            x=xmin+.05+width*.5+(xmax-xmin-width-.10)*ix/4
                            y=ymin+.05+depth*.5+(ymax-ymin-depth-.10)*iy/4
                            delta=Vector((x-(low[0]+high[0])*.5,y-(low[1]+high[1])*.5,ground-low[2]+.005))
                            a=[low[i]+delta[i] for i in range(3)]
                            b=[high[i]+delta[i] for i in range(3)]
                            if any(all(min(b[i],q[i])-max(a[i],p[i])>.005 for i in range(3)) for p,q in occupied):
                                continue
                            # 기초의 실제 표면을 9점 확인한다. 지형·플레이어 통행 검증을 대신하지 않는다.
                            supported=True
                            for u in (0.,.5,1.):
                                for v in (0.,.5,1.):
                                    hit,normal,_,_=support.ray_cast(Vector((a[0]+width*u,a[1]+depth*v,ground+.1)),Vector((0.,0.,-1.)),.2)
                                    if hit is None or abs(hit.z-ground)>.025 or abs(normal.z)<.95:
                                        supported=False
                            if supported:
                                chosen=(matrix,delta,a,b,axis,angle)
                                break
                        if chosen is not None:break
                    if chosen is not None:break
                if chosen is None:
                    debris_held.append(obj.name)
                    continue
                matrix,delta,a,b,axis,angle=chosen
                duplicate=obj.copy()
                duplicate.data=obj.data.copy()
                duplicate.parent=None
                matrix.translation+=delta
                duplicate.matrix_world=matrix
                duplicate.name='CollapsedDebris_'+obj.name
                bpy.context.collection.objects.link(duplicate)
                ASSET_OBJECTS.append(duplicate)
                occupied.append((a,b))
                derived.append({'kind':'FALLEN_BUILDING_COMPONENT','sourceMesh':obj.name,
                                'sourceAssetId':ARGS.library_parent_id,'runtimeVerified':False})
                debris_rows.append({'sourceMesh':obj.name,'derivedMesh':duplicate.name,
                                    'rotationAxis':axis,'rotationRadians':angle,'bounds':[a,b]})
            if not debris_rows:
                raise RuntimeError('BUILDING_RECONSTRUCTION_DEBRIS_NO_SUPPORTED_PLACEMENT')
        rows=[]
        for obj in targets:
            name=obj.name
            role=single_role(obj)
            ASSET_OBJECTS.remove(obj)
            bpy.data.objects.remove(obj,do_unlink=True)
            removed.append({'kind':'BUILDING_DAMAGE_'+role,'sourceMesh':name})
            rows.append({'mesh':name,'role':role})
        structural_evidence['damageVariant']={'stage':damage['stage'],'removedParts':rows,
            'remainingObjectCount':len(remaining),'foundationRetained':True,'remainingGeometryRetained':True,
            'mode':'REVIEWED_SEPARATE_PART_REMOVAL','physicsSimulated':False,
            'debrisGenerated':bool(debris_rows),'debrisParts':debris_rows,'debrisHeldParts':debris_held,
            'debrisMode':'SOURCE_COMPONENT_FALLEN_STATIC' if debris_rows else 'NONE',
            'debrisFractureSimulated':False,'terrainAndTraversalVerified':False,'runtimeVerified':False}
        structural_evidence['sourceTopologyPreserved']=False
    if architecture is not None and architecture.get('fortification'):
        # 승인된 성곽의 독립 성벽·망루 모듈을 원본 형상 그대로 연장한다.
        # 민간 건축을 성곽으로 추정하거나 임의 기본 도형으로 망루를 대체하지 않는다.
        plan=architecture['fortification']
        source_by_name={obj.name:obj for obj in original_meshes}
        wall=source_by_name.get(plan['wall'])
        tower=source_by_name.get(plan['tower'])
        if wall is None or tower is None or not foundation_bounds:
            raise RuntimeError('BUILDING_RECONSTRUCTION_FORTIFICATION_MODULES_REQUIRED')
        if (not structural_roles.get(wall) or set(structural_roles[wall])!={'WALL'}
                or not structural_roles.get(tower) or set(structural_roles[tower])!={'EXTENSION'}
                or not re.search(r'(?i)(?:tower|watchtower|bastion)',tower.name)
                or any(obj.data.shape_keys or obj.modifiers for obj in (wall,tower))):
            raise RuntimeError('BUILDING_RECONSTRUCTION_FORTIFICATION_MODULE_AMBIGUOUS')
        for obj in (wall,tower):
            bm=bmesh.new()
            try:
                bm.from_mesh(obj.data)
                if not bm.faces or any(not edge.is_manifold for edge in bm.edges):
                    raise RuntimeError('BUILDING_RECONSTRUCTION_FORTIFICATION_MODULE_OPEN')
            finally:
                bm.free()
        bounds={}
        for obj in original_meshes:
            pts=[obj.matrix_world @ v.co for v in obj.data.vertices]
            bounds[obj]=([min(p[i] for p in pts) for i in range(3)],
                         [max(p[i] for p in pts) for i in range(3)])
        a,b=bounds[wall];ta,tb=bounds[tower]
        axis=0 if plan['direction'][0]=='X' else 1
        across=1-axis
        sign=1 if plan['direction'][1]=='+' else -1
        length=b[axis]-a[axis]
        thickness=b[across]-a[across]
        height=b[2]-a[2]
        tower_width=tb[across]-ta[across]
        ground=lo.z
        if (not 2.<=length<=20. or not .3<=thickness<=3. or length<2.5*thickness
                or not 1.8<=height<=12. or tower_width<thickness
                or tb[2]<b[2]+.30 or abs(a[2]-ground)>.15 or abs(ta[2]-ground)>.15):
            raise RuntimeError('BUILDING_RECONSTRUCTION_FORTIFICATION_DIMENSIONS_UNSUPPORTED')
        # 원본 벽 반대쪽 끝에 실제 망루 접합 증거가 있어야 한다.
        near=a[axis] if sign>0 else b[axis]
        far=b[axis] if sign>0 else a[axis]
        tower_face=tb[axis] if sign>0 else ta[axis]
        gap=sign*(near-tower_face)
        if (not -.18<=gap<=.06 or ta[across]>a[across]+.04 or tb[across]<b[across]-.04):
            raise RuntimeError('BUILDING_RECONSTRUCTION_FORTIFICATION_SOURCE_JOINT_AMBIGUOUS')
        # 벽 모듈에 원래 출입구/창호가 부착되어 있으면 독립 복제하지 않는다.
        for obj,(p,q) in bounds.items():
            if obj in (wall,tower):
                continue
            roles=structural_roles.get(obj,[])
            if any(role in ('WINDOW','DOOR','STAIRS','UNKNOWN') for role in roles) and all(
                    min(b[i]+.06,q[i])-max(a[i]-.06,p[i])>0. for i in range(3)):
                raise RuntimeError('BUILDING_RECONSTRUCTION_FORTIFICATION_ATTACHED_PARTS_AMBIGUOUS')
        planned=[]
        for index in range(1,plan['segments']+1):
            offset=sign*length*index
            delta=Vector(tuple(offset if i==axis else 0. for i in range(3)))
            planned.append((wall,'ExtendedWall_'+str(index),delta))
        new_end=far+sign*length*plan['segments']
        # 원본의 벽-망루 접합 간격을 연장 끝에 재사용한다.
        target_face=new_end+sign*gap
        source_face=ta[axis] if sign>0 else tb[axis]
        delta=Vector(tuple(target_face-source_face if i==axis else 0. for i in range(3)))
        planned.append((tower,'ExtendedWatchtower',delta))
        occupied=list(bounds.values())
        new_bounds=[]
        for obj,label,delta in planned:
            p,q=bounds[obj]
            low=[p[i]+delta[i] for i in range(3)]
            high=[q[i]+delta[i] for i in range(3)]
            # 원본 또는 먼저 생성한 모듈의 부피 침범 금지. 모듈 접합선만 허용.
            for k,(other_low,other_high) in enumerate(occupied+new_bounds):
                overlap=[min(high[i],other_high[i])-max(low[i],other_low[i]) for i in range(3)]
                allowance=.18 if obj==tower and k==len(occupied)+len(new_bounds)-1 else .025
                if overlap[axis]>allowance and all(overlap[i]>.025 for i in range(3)):
                    raise RuntimeError('BUILDING_RECONSTRUCTION_FORTIFICATION_OCCUPIED_SPACE')
            new_bounds.append((low,high))
        for obj,label,delta in planned:
            duplicate=obj.copy()
            duplicate.data=obj.data.copy()
            duplicate.parent=None
            matrix=obj.matrix_world.copy()
            matrix.translation+=delta
            duplicate.matrix_world=matrix
            duplicate.name=label
            bpy.context.collection.objects.link(duplicate)
            ASSET_OBJECTS.append(duplicate)
            derived.append({'kind':label,'mode':'VERIFIED_FORTIFICATION_MODULE_REPEAT',
                            'sourceMesh':obj.name,'sourceAssetId':ARGS.library_parent_id,
                            'translationSourceUnits':list(delta),'runtimeVerified':False})
        structural_evidence['fortificationExpansion']={'purpose':plan['purpose'],
            'direction':plan['direction'],'wallSegments':plan['segments'],'watchtowers':1,
            'sourceWall':wall.name,'sourceTower':tower.name,'wallLengthSourceUnits':length,
            'originalJointGapSourceUnits':gap,'sourceMaterialsAndUvRetained':True,
            'sourcePartsRetained':True,'sourceTopologyPreserved':True,
            'terrainSupportVerified':False,'towerTraversalVerified':False,'runtimeVerified':False}
        structural_evidence['sourceTopologyPreserved']=False
    if roof_rebuild is not None:
        xmin,xmax,ymin,ymax,top=roof_rebuild['bounds']
        rise,thick=roof_rebuild['rise'],roof_rebuild['thickness']
        target=roof_rebuild['target']
        # 로컬 지붕 좌표 X=경사 방향, Y=용마루 방향. 기존 지지 사각형에 정확히 맞춘다.
        swap=roof_rebuild['axis']=='X'
        ax,bx,ay,by=(ymin,ymax,xmin,xmax) if swap else (xmin,xmax,ymin,ymax)
        cx,cy=(ax+bx)*.5,(ay+by)*.5
        hx,hy=(bx-ax)*.5,(by-ay)*.5
        base=[(ax,ay,top),(bx,ay,top),(bx,by,top),(ax,by,top)]
        gable_sections=[]
        if target=='DOME':
            # 정방형 벽체에서 원형 스프링 링까지 이어지는 전이 지붕과 반타원 돔.
            # 하부가 열린 이중 표면이며 방을 채우는 고체 구체를 사용하지 않는다.
            segments=32
            rings=8
            radius=.88*min(hx,hy)
            spring=top+rise*.18
            base=[]
            for k in range(segments):
                angle=2*math.pi*k/segments
                ux,uy=math.cos(angle),math.sin(angle)
                m=max(abs(ux),abs(uy))
                base.append((cx+hx*ux/m,cy+hy*uy/m,top))
            for j in range(rings):
                phi=math.pi*j/(2*rings)
                for k in range(segments):
                    angle=2*math.pi*k/segments
                    base.append((cx+radius*math.cos(phi)*math.cos(angle),
                                 cy+radius*math.cos(phi)*math.sin(angle),
                                 spring+rise*.82*math.sin(phi)))
            apex=len(base)
            base.append((cx,cy,top+rise))
            slopes=[]
            for j in range(rings):
                for k in range(segments):
                    a=j*segments+k
                    b=j*segments+(k+1)%segments
                    slopes.append((a,b,b+segments,a+segments))
            last=rings*segments
            slopes.extend((last+k,last+(k+1)%segments,apex) for k in range(segments))
            n=len(base)
            verts=base+[(x,y,z+thick) for x,y,z in base]
            faces=[tuple(reversed(face)) for face in slopes]+[tuple(i+n for i in face) for face in slopes]
            faces.extend((k,(k+1)%segments,(k+1)%segments+n,k+n) for k in range(segments))
        elif target=='FLAT':
            # 배수 경사를 가진 낮은 상부 슬래브; 하부는 벽 상단과 완전히 맞닿는다.
            verts=base+[(x,y,z+thick+(rise if y==ay else 0.)) for x,y,z in base]
            faces=[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
        else:
            if target=='GABLE':
                base.extend(((cx,ay,top+rise),(cx,by,top+rise)))
                slopes=[(0,4,5,3),(4,1,2,5)]
                rim=[0,4,1,2,5,3]
            elif target=='HIP_GABLE':
                if hy<hx:
                    raise RuntimeError('BUILDING_RECONSTRUCTION_HIP_GABLE_RIDGE_AXIS_MISMATCH')
                # 팔작: 네 방향 하부 지붕과 상부 박공지붕, 양 끝 합각벽을 별도로 닫는다.
                shoulder=top+rise*.48
                sx,sy=hx*.58,hy*.62
                rx0,rx1=cx-sx,cx+sx
                ry0,ry1=cy-sy,cy+sy
                base.extend(((rx0,ry0,shoulder),(rx1,ry0,shoulder),
                             (rx1,ry1,shoulder),(rx0,ry1,shoulder),
                             (cx,ry0,top+rise),(cx,ry1,top+rise)))
                # 벽 상단 지지 링은 그대로 유지하고 외부 처마 링을 별도로 확장한다.
                # 하부 지붕·합각·용마루에 같은 분할점을 사용하여 이음매를 공유한다.
                overhang=.10*min(hx,hy)
                base.extend(((ax-overhang,ay-overhang,top),(bx+overhang,ay-overhang,top),
                             (bx+overhang,by+overhang,top),(ax-overhang,by+overhang,top)))
                patches=[(10,11,1,0),(11,12,2,1),(12,13,3,2),(13,10,0,3),
                         (0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),
                         (4,8,9,7),(8,5,6,9)]
                corners=base
                base=[]
                upper_relief=[]
                lookup={}
                slopes=[]
                steps=12
                for face_index,patch in enumerate(patches):
                    grid=[]
                    for j in range(steps+1):
                        v=j/steps
                        row=[]
                        for i in range(steps+1):
                            u=i/steps
                            weights=((1-u)*(1-v),u*(1-v),u*v,(1-u)*v)
                            x,y,z=(sum(corners[patch[k]][axis]*weights[k] for k in range(4)) for axis in range(3))
                            key=tuple(round(value,10) for value in (x,y,z))
                            # 처마 외곽은 중앙에서 내려가고 모서리에서 올라간다.
                            # 지지 링은 변위 0으로 고정하여 기존 벽과 떨어지지 않게 한다.
                            ex=abs(x-cx)/hx
                            ey=abs(y-cy)/hy
                            extension=max(0.,min(1.,max((ex-1.)*hx/overhang,(ey-1.)*hy/overhang)))
                            corner=min(1.,min(abs(x-cx)/(hx+overhang),abs(y-cy)/(hy+overhang)))
                            z+=extension*rise*(.12*corner**3-.055)
                            interior=math.sin(math.pi*u)*math.sin(math.pi*v) if 0<i<steps and 0<j<steps else 0.
                            if 4<=face_index<8:
                                z-=rise*.065*interior
                            elif face_index>=8:
                                z-=rise*.035*interior
                            # 기와 골을 상부에만 부여한다. 경계에서 0으로 수렴하여 공유 면을 보존한다.
                            tile_axis=v if face_index>=8 else u
                            relief=thick*.22*(.5+.5*math.cos(2*math.pi*tile_axis*4))*interior
                            if key not in lookup:
                                lookup[key]=len(base)
                                base.append((x,y,z))
                                upper_relief.append(relief)
                            row.append(lookup[key])
                        grid.append(row)
                    for j in range(steps):
                        for i in range(steps):
                            slopes.append((grid[j][i],grid[j][i+1],grid[j+1][i+1],grid[j+1][i]))
                rim=[]
                structural_evidence['roofFormConversion']['curvedEaveOverhangSourceUnits']=overhang
                structural_evidence['roofFormConversion']['roofSurfaceTileRelief']='INTEGRATED_GEOMETRIC_CHANNELS'
                structural_evidence['roofFormConversion']['surfacePatchSubdivisions']=steps
                gable_sections=[('Front',rx0,rx1,ry0,ry0+min(.06*hy,.12*sy),shoulder),
                                ('Back',rx0,rx1,ry1-min(.06*hy,.12*sy),ry1,shoulder)]
            elif hy>=hx:
                offset=hy-hx
                if offset<=1e-7:
                    base.append((cx,cy,top+rise))
                    slopes=[(0,1,4),(1,2,4),(2,3,4),(3,0,4)]
                else:
                    base.extend(((cx,cy-offset,top+rise),(cx,cy+offset,top+rise)))
                    slopes=[(0,1,4),(1,2,5,4),(2,3,5),(3,0,4,5)]
                rim=[0,1,2,3]
            else:
                raise RuntimeError('BUILDING_RECONSTRUCTION_HIP_RIDGE_AXIS_MISMATCH')
            n=len(base)
            verts=base+[(x,y,z+thick+(upper_relief[i] if target=='HIP_GABLE' else 0.))
                        for i,(x,y,z) in enumerate(base)]
            faces=[tuple(reversed(face)) for face in slopes]+[tuple(i+n for i in face) for face in slopes]
            if target=='HIP_GABLE':
                # 열린 합각 삼각 경계까지 두께를 마감한다. 공통 모서리는 중복 생성하지 않는다.
                edges={}
                for face in slopes:
                    for a,b in zip(face,face[1:]+face[:1]):
                        key=tuple(sorted((a,b)))
                        edges[key]=edges.get(key,0)+1
                faces.extend((a,b,b+n,a+n) for (a,b),count in edges.items() if count==1)
            else:
                faces.extend((a,b,b+n,a+n) for a,b in zip(rim,rim[1:]+rim[:1]))
        parts=[('RebuiltRoof',verts,faces,roof_rebuild['roofMat'])]
        if target=='GABLE':
            # 양쪽 박공 벽을 삼각 프리즘으로 닫고, 안쪽 공간은 그대로 유지한다.
            wall_t=min(.045*min(hx*2,hy*2),hy*.15)
            gable_sections=[('Front',ax,bx,ay,ay+wall_t,top),
                            ('Back',ax,bx,by-wall_t,by,top)]
        for label,x0,x1,y0,y1,z0 in gable_sections:
            gv=[(x0,y0,z0),(x1,y0,z0),(cx,y0,top+rise),
                (x0,y1,z0),(x1,y1,z0),(cx,y1,top+rise)]
            gf=[(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)]
            parts.append(('RebuiltGable_'+label,gv,gf,roof_rebuild['wallMat']))
    if storey_plan is not None:
        xmin,xmax,ymin,ymax,ground,top=storey_plan['bounds']
        ix0,ix1,iy0,iy1=storey_plan['inner']
        sx0,sx1,sy0,sy1=storey_plan['shaft']
        h=storey_plan['height']
        mat=storey_plan['wallMat']
        floor_mat=storey_plan['floorMat']
        # 상층은 네 면에 창문 개구부를 둔 연속 벽체 셀로 생성한다.
        cx,cy=(xmin+xmax)*.5,(ymin+ymax)*.5
        wx=min(.65,(ix1-ix0)*.15)
        wy=min(.65,(iy1-iy0)*.15)
        xs=sorted({xmin,ix0,cx-wx,cx+wx,ix1,xmax})
        ys=sorted({ymin,iy0,cy-wy,cy+wy,iy1,ymax})
        zs=[top,top+.85,top+min(2.15,h-.35),top+h]
        solid=set()
        for i in range(len(xs)-1):
            for j in range(len(ys)-1):
                for k in range(len(zs)-1):
                    x=(xs[i]+xs[i+1])*.5
                    y=(ys[j]+ys[j+1])*.5
                    xwall=x<ix0 or x>ix1
                    ywall=y<iy0 or y>iy1
                    if not (xwall or ywall):
                        continue
                    if k==1 and ((ywall and abs(x-cx)<wx) or (xwall and abs(y-cy)<wy)):
                        continue
                    solid.add((i,j,k))
        verts=[];faces=[];index={}
        directions=(((-1,0,0),((0,0,0),(0,0,1),(0,1,1),(0,1,0))),
                    ((1,0,0),((1,0,0),(1,1,0),(1,1,1),(1,0,1))),
                    ((0,-1,0),((0,0,0),(1,0,0),(1,0,1),(0,0,1))),
                    ((0,1,0),((0,1,0),(0,1,1),(1,1,1),(1,1,0))),
                    ((0,0,-1),((0,0,0),(0,1,0),(1,1,0),(1,0,0))),
                    ((0,0,1),((0,0,1),(1,0,1),(1,1,1),(0,1,1))))
        for i,j,k in sorted(solid):
            for (di,dj,dk),corners in directions:
                if (i+di,j+dj,k+dk) in solid:
                    continue
                face=[]
                for a,b,e in corners:
                    key=(i+a,j+b,k+e)
                    if key not in index:
                        index[key]=len(verts)
                        verts.append((xs[key[0]],ys[key[1]],zs[key[2]]))
                    face.append(index[key])
                faces.append(tuple(face))
        parts.append(('ExpandedStoreyWall',verts,faces,mat))
        # 실제 계단 구멍이 있는 층간 슬래브. 바닥을 메운 채 계단을 덧붙이지 않는다.
        outer=[(ix0,iy0),(ix1,iy0),(ix1,iy1),(ix0,iy1)]
        hole=[(sx0,sy0),(sx1,sy0),(sx1,sy1),(sx0,sy1)]
        verts=[(x,y,z) for z in (top-.18,top) for x,y in outer+hole]
        faces=[]
        for i in range(4):
            j=(i+1)%4
            faces.extend(((i,i+4,j+4,j),(i+8,j+8,j+12,i+12),
                          (i,j,j+8,i+8),(i+4,i+12,j+12,j+4)))
        parts.append(('ExpandedStoreyFloor',verts,faces,floor_mat))
        # 연속 톱니 단면 계단과 경사진 하부. 끝 디딤판은 위층 바닥과 같은 높이.
        profile=[(sy0,ground-.08)]
        for i in range(storey_plan['steps']):
            y=sy0+i*.26
            z=ground+(i+1)*h/storey_plan['steps']
            profile.extend(((y,z),(y+.26,z)))
        profile[-1]=(sy1,top)
        profile.append((sy1,top-.28))
        n=len(profile)
        verts=[(x,y,z) for x in (sx0,sx1) for y,z in profile]
        faces=[tuple(range(n)),tuple(reversed(range(n,2*n)))]
        faces.extend((i,i+n,(i+1)%n+n,(i+1)%n) for i in range(n))
        parts.append(('ExpandedStoreyStairFlight',verts,faces,floor_mat))
        # 개구부 긴 두 변의 난간. 계단 시작/도착 통로는 막지 않는다.
        for side,x in (('Left',sx0-.045),('Right',sx1+.045)):
            for i in range(5):
                y=sy0+.10+(sy1-sy0-.20)*i/4
                box=[(x-.035,y-.035),(x+.035,y-.035),(x+.035,y+.035),(x-.035,y+.035)]
                verts=[(a,b,z) for z in (top,top+.95) for a,b in box]
                faces=[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
                parts.append(('ExpandedLandingPost_'+side+'_'+str(i),verts,faces,floor_mat))
            box=[(x-.04,sy0),(x+.04,sy0),(x+.04,sy1),(x-.04,sy1)]
            verts=[(a,b,z) for z in (top+.90,top+.98) for a,b in box]
            parts.append(('ExpandedLandingRail_'+side,verts,faces,floor_mat))
        # 동일 계단 축을 층별로 정렬한다. 층간 바닥의 구멍과 시작·도착 착지 영역을 일치시킨다.
        # 원본 1층은 손대지 않으며 다음 층은 완성된 첫 상층 구조를 그대로 수직 반복한다.
        template=list(parts)
        for level in range(2,storey_plan['storeys']):
            dz=(level-1)*h
            for name,verts,faces,material in template:
                parts.append((name+'_'+str(level),[(x,y,z+dz) for x,y,z in verts],faces,material))
        if storey_plan['interior']=='ROOMS':
            # 복도는 계단 측면을 따라 연속 확보. 각 방의 출입구는 슬래브 위 2.05 높이로 개방한다.
            px=storey_plan['partitionX']
            cy=(iy0+iy1)*.5
            door_centers=((iy0+cy)*.5,(cy+iy1)*.5)
            door_half=.48
            t=.12
            for level in range(1,storey_plan['storeys']):
                z0=top+(level-1)*h
                z1=z0+h-.18
                segments=[]
                cursor=iy0
                for door in door_centers:
                    segments.extend(((px-t,px,cursor,door-door_half,z0,z1),
                                     (px-t,px,door-door_half,door+door_half,z0+2.05,z1)))
                    cursor=door+door_half
                segments.extend(((px-t,px,cursor,iy1,z0,z1),
                                 (ix0,px-t,cy-t*.5,cy+t*.5,z0,z1)))
                for part,(a,b,c,d,e,f) in enumerate(segments):
                    verts=[(x,y,z) for z in (e,f) for x,y in ((a,c),(b,c),(b,d),(a,d))]
                    faces=[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
                    parts.append(('ExpandedRoomPartition_%d_%d'%(level,part),verts,faces,mat))
        structural_evidence['storeyExpansion']['generatedPartCount']=len(parts)
        structural_evidence['storeyExpansion']['upperWindowOpenings']=4*(storey_plan['storeys']-1)
        structural_evidence['storeyExpansion']['stairFlights']=storey_plan['storeys']-1
        structural_evidence['storeyExpansion']['generatedRooms']=2*(storey_plan['storeys']-1) if storey_plan['interior']=='ROOMS' else 0
        structural_evidence['storeyExpansion']['alignedShafts']=True
        structural_evidence['storeyExpansion']['stairHandrailRuntimeReviewed']=False
        structural_evidence['sourceTopologyPreserved']=False
    if roof_rebuild is not None and culture_plan is not None and culture_plan['facadeDetails']:
        # 실측된 창호 주변 외벽에만 장식을 붙인다. 기존 창호, 개구부, 출입 동선은 변경하지 않는다.
        xmin,xmax,ymin,ymax,top=roof_rebuild['bounds']
        style=culture_plan['style']
        trim_specs={
            'IBERIAN_TERRACOTTA':('STONE',(.62,.53,.39),.12,.065,'ARCH'),
            'NORTH_SEA_BRICK':('STONE',(.49,.46,.40),.10,.055,'HEADER'),
            'JOSEON_HANOK':('TIMBER',(.32,.15,.07),.085,.055,'BEAM'),
            'OTTOMAN_TIMBER':('TIMBER',(.36,.20,.11),.09,.065,'BEAM'),
            'SWAHILI_CORAL':('STONE',(.77,.72,.61),.12,.07,'ARCH'),
            'MING_BRICK':('TIMBER',(.32,.09,.045),.09,.055,'BEAM'),
            'EDO_MACHIYA':('TIMBER',(.32,.18,.09),.075,.05,'BEAM'),
            'MALABAR_LATERITE':('TIMBER',(.35,.18,.075),.10,.065,'BEAM'),
            'OMANI_EARTH':('EARTH',(.74,.57,.36),.11,.065,'HEADER'),
            'CARIBBEAN_COLONIAL':('PLASTER',(.83,.77,.55),.105,.06,'HEADER')}
        kind,color,trim,depth,form=trim_specs[style]
        mat=material('Architecture_ConvertedFacade',color,.87,0.)
        architecture_surface_maps([(mat,kind,1.20,.87)],256,culture_plan['weathering'])
        wall_planes=(('FRONT',1,ymin,-1,xmin,xmax),('BACK',1,ymax,1,xmin,xmax),
                     ('LEFT',0,xmin,-1,ymin,ymax),('RIGHT',0,xmax,1,ymin,ymax))
        openings=[]
        for obj,roles in structural_roles.items():
            if not roles or len(set(roles))!=1 or roles[0] not in ('WINDOW','DOOR'):
                continue
            points=[obj.matrix_world @ v.co for v in obj.data.vertices]
            low=[min(p[i] for p in points) for i in range(3)]
            high=[max(p[i] for p in points) for i in range(3)]
            matches=[]
            for side,axis,plane,sign,edge0,edge1 in wall_planes:
                along=1-axis
                a,b=low[along],high[along]
                z0,z1=low[2],high[2]
                if (low[axis]-.20<=plane<=high[axis]+.20 and high[axis]-low[axis]<=.75
                        and .40<=b-a<=3. and .45<=z1-z0<=3.5
                        and a>=edge0+2*trim and b<=edge1-2*trim and z1+trim<=top):
                    matches.append((side,axis,plane,sign,a,b,z0,z1,roles[0]))
            if len(matches)==1:
                openings.append(matches[0])
        accepted=0
        skipped=0
        start_count=len(parts)
        lattice_count=0
        balcony_rail_count=0
        balcony_count=0
        gallery_count=0
        chimney_count=0
        extension_skips=[]
        extensions=culture_plan['extensions']
        lattice_styles={'JOSEON_HANOK','MING_BRICK','EDO_MACHIYA','OTTOMAN_TIMBER','MALABAR_LATERITE','SWAHILI_CORAL'}
        balcony_styles={'IBERIAN_TERRACOTTA','NORTH_SEA_BRICK','OTTOMAN_TIMBER','SWAHILI_CORAL','CARIBBEAN_COLONIAL'}
        timber_trim=None
        if 'LATTICE' in extensions and style in lattice_styles:
            timber_trim=material('Architecture_LatticeTimber',(.26,.13,.055),.84,0.)
            architecture_surface_maps([(timber_trim,'TIMBER',1.20,.84)],256,culture_plan['weathering'])
        rail_mat=mat
        if ('BALCONY_RAIL' in extensions or 'BALCONY' in extensions) and style in balcony_styles and style not in ('OTTOMAN_TIMBER','SWAHILI_CORAL'):
            rail_mat=material('Architecture_FacadeIron',(.09,.085,.075),.68,0.)
        ground=lo.z+foundation_top
        existing_extension=any('EXTENSION' in roles for roles in structural_roles.values())
        for i,(side,axis,plane,sign,a,b,z0,z1,role) in enumerate(openings):
            arch_r=min((b-a)*.5,.45) if form=='ARCH' else 0.
            upper=z1+trim+arch_r+(trim*.5 if form=='ARCH' else trim if form=='BEAM' else 0.)
            if upper>top or any(j!=i and other[0]==side and
                    a-1.5*trim<other[5]+1.5*trim and b+1.5*trim>other[4]-1.5*trim and
                    z0-trim<other[7]+trim and upper>other[6]-trim
                    for j,other in enumerate(openings)):
                skipped+=1
                continue
            # 장식은 창호 원본 범위의 바깥만 차지한다. 문 하단에는 문턱을 만들지 않는다.
            profiles=[('JambL',[(a-trim,z0),(a,z0),(a,z1),(a-trim,z1)]),
                      ('JambR',[(b,z0),(b+trim,z0),(b+trim,z1),(b,z1)]),
                      ('Lintel',[(a-trim,z1),(b+trim,z1),(b+trim,z1+trim),(a-trim,z1+trim)])]
            if role=='WINDOW':
                profiles.append(('Sill',[(a-trim,z0-trim),(b+trim,z0-trim),(b+trim,z0),(a-trim,z0)]))
            if form=='ARCH':
                # 실제 개구부를 좁히지 않는 상부 장식 아치(반원 세그먼트).
                center=(a+b)*.5
                radius=(b-a)*.5
                for k in range(8):
                    angle0=math.pi*k/8
                    angle1=math.pi*(k+1)/8
                    profiles.append(('Arch'+str(k),[(center+radius*math.cos(angle0),z1+trim+arch_r*math.sin(angle0)),
                        (center+(radius+trim)*math.cos(angle0),z1+trim+(arch_r+trim*.5)*math.sin(angle0)),
                        (center+(radius+trim)*math.cos(angle1),z1+trim+(arch_r+trim*.5)*math.sin(angle1)),
                        (center+radius*math.cos(angle1),z1+trim+arch_r*math.sin(angle1))]))
            elif form=='BEAM':
                if z1+2*trim<=top:
                    profiles.append(('UpperBeam',[(a-trim*1.5,z1+trim),(b+trim*1.5,z1+trim),
                        (b+trim*1.5,z1+2*trim),(a-trim*1.5,z1+2*trim)]))
            if timber_trim is not None and role=='WINDOW' and .65<=b-a<=2.4 and .65<=z1-z0<=2.5:
                # 격자는 창 외부의 별도 얇은 부재로 제작한다. 기존 창 유리 및 문은 보존.
                # 교차점은 수평 부재를 분절해 같은 공간에 중복 메시를 만들지 않는다.
                bars=max(2,min(6,math.ceil((b-a)/.24)-1))
                rows=max(1,min(5,math.ceil((z1-z0)/.30)-1))
                half=.016
                xs=[a+(b-a)*k/(bars+1) for k in range(1,bars+1)]
                gaps=[a]+[v for x in xs for v in (x-half,x+half)]+[b]
                lattice_profiles=[('LatticeV'+str(k),[(x-half,z0),(x+half,z0),(x+half,z1),(x-half,z1)])
                                  for k,x in enumerate(xs)]
                for k in range(1,rows+1):
                    z=z0+(z1-z0)*k/(rows+1)
                    for j in range(0,len(gaps)-1,2):
                        l,r=gaps[j],gaps[j+1]
                        lattice_profiles.append(('LatticeH%d_%d'%(k,j),[(l,z-half),(r,z-half),(r,z+half),(l,z+half)]))
                profiles.extend(lattice_profiles)
                lattice_count+=1
            if (('BALCONY_RAIL' in extensions or 'BALCONY' in extensions) and style in balcony_styles and role=='DOOR'
                    and not existing_extension and foundation_bounds and z0-ground>=2.30 and b-a>=.80):
                # 돌출 바닥이 없는 프렌치식 외부 난간. 내부 바닥 지지 증거가 있는 문만 허용.
                floor_support=False
                for support,sroles in structural_roles.items():
                    if not sroles or set(sroles)!={'FLOOR'}:
                        continue
                    pts=[support.matrix_world @ v.co for v in support.data.vertices]
                    if abs(max(p.z for p in pts)-z0)<=.08 and min(p[1-axis] for p in pts)<=a and max(p[1-axis] for p in pts)>=b:
                        inner=plane-sign*.20
                        if min(p[axis] for p in pts)<=inner<=max(p[axis] for p in pts):
                            floor_support=True
                if floor_support and z1-z0>=1.10 and 'BALCONY_RAIL' in extensions:
                    for k in range(1,max(3,math.ceil((b-a)/.12))):
                        x=a+(b-a)*k/max(3,math.ceil((b-a)/.12))
                        profiles.append(('RailV'+str(k),[(x-.012,z0),(x+.012,z0),(x+.012,z0+.95),(x-.012,z0+.95)]))
                    profiles.append(('RailTop',[(a-trim,z0+.95),(b+trim,z0+.95),(b+trim,z0+1.0),(a-trim,z0+1.0)]))
                    balcony_rail_count+=1
                if floor_support and 'BALCONY' in extensions and z1-z0>=1.90 and b-a>=.90:
                    # 실제 문 높이와 바닥 접점에 맞춘 외부 플랫폼. 인접 창호나 원본 외부 부재와 충돌하면 보류.
                    margin=.25
                    left,right=a-margin,b+margin
                    projection=1.05
                    edge0,edge1=next((e0,e1) for s,ax_,p,sg,e0,e1 in wall_planes if s==side)
                    clear=left>=edge0+.10 and right<=edge1-.10 and z0-ground>=2.60
                    clear=clear and not any(j!=i and other[0]==side
                        and left-.08<other[5] and right+.08>other[4]
                        and z0-.72<other[7] and z0+1.05>other[6] for j,other in enumerate(openings))
                    for source,sroles in structural_roles.items():
                        if source in roof_rebuild['objects'] or not sroles or set(sroles)<= {'WALL','FLOOR','FOUNDATION'}:
                            continue
                        if not ('UNKNOWN' in sroles or 'EXTENSION' in sroles or 'COLUMN' in sroles):
                            continue
                        pts=[source.matrix_world @ v.co for v in source.data.vertices]
                        outward=[sign*(p[axis]-plane) for p in pts]
                        if (max(outward)>.015 and min(outward)<projection+.08
                                and min(p[1-axis] for p in pts)<right and max(p[1-axis] for p in pts)>left
                                and min(p.z for p in pts)<z0+1.05 and max(p.z for p in pts)>z0-.72):
                            clear=False
                            break
                    if clear:
                        # 각 부재는 실제 닫힌 단면. 바닥과 삼각 받침, 3면 난간을 같은 축으로 맞춘다.
                        # 아래층 출입구와 충돌하지 않는 위치만 허용한다.
                        pieces=[('Deck',[(left,z0-.16),(right,z0-.16),(right,z0),(left,z0)],-.06,projection,mat)]
                        for k in range(2):
                            u=left+.12+(right-left-.24)*k
                            pieces.append(('Bracket'+str(k),[(u-.06,z0-.66),(u+.06,z0-.66),
                                (u+.06,z0-.16),(u-.06,z0-.16)],-.04,.13,mat))
                            # 대각 받침: 외향 깊이와 높이의 단면을 직접 압출한다.
                            profile=[(.02,z0-.66),(.12,z0-.66),(.88,z0-.16),(.72,z0-.16)]
                            verts=[]
                            for t in (u-.06,u+.06):
                                for out,z in profile:
                                    normal=plane+sign*out
                                    x,y=(t,normal) if axis==1 else (normal,t)
                                    verts.append((y,x,z) if swap else (x,y,z))
                            faces=[(0,1,2,3),(7,6,5,4),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)]
                            parts.append(('Facade_%s_%d_BalconyBrace%d'%(side,i,k),verts,faces,mat))
                        rail_height=.98
                        rail_half=.025
                        posts=max(3,math.ceil((right-left)/.12))
                        for k in range(posts+1):
                            u=left+.025+(right-left-.05)*k/posts
                            pieces.append(('FrontPost'+str(k),[(u-rail_half,z0),(u+rail_half,z0),
                                (u+rail_half,z0+rail_height),(u-rail_half,z0+rail_height)],
                                projection-.065,projection-.015,rail_mat))
                        pieces.append(('FrontRail',[(left-.025,z0+rail_height),(right+.025,z0+rail_height),
                            (right+.025,z0+rail_height+.045),(left-.025,z0+rail_height+.045)],
                            projection-.075,projection,rail_mat))
                        for end,u in (('Left',left+.025),('Right',right-.025)):
                            pieces.append((end+'Rail',[(u-.025,z0+rail_height),(u+.025,z0+rail_height),
                                (u+.025,z0+rail_height+.045),(u-.025,z0+rail_height+.045)],.04,projection,rail_mat))
                            for k in range(1,9):
                                out=projection*k/9
                                pieces.append((end+'Post'+str(k),[(u-.025,z0),(u+.025,z0),
                                    (u+.025,z0+rail_height),(u-.025,z0+rail_height)],
                                    out-.022,out+.022,rail_mat))
                        for label,profile,near,far,part_mat in pieces:
                            verts=[]
                            for outward in (near,far):
                                for u,z in profile:
                                    normal=plane+sign*outward
                                    x,y=(u,normal) if axis==1 else (normal,u)
                                    verts.append((y,x,z) if swap else (x,y,z))
                            n=len(profile)
                            faces=[tuple(range(n)),tuple(reversed(range(n,2*n)))]
                            faces.extend((k,k+n,(k+1)%n+n,(k+1)%n) for k in range(n))
                            parts.append(('Facade_%s_%d_Balcony%s'%(side,i,label),verts,faces,part_mat))
                        balcony_count+=1
            for label,profile in profiles:
                # 면별 좌표를 실제 외벽 면으로 매핑한다. 공통 출력의 축 교환을 상쇄한다.
                n=len(profile)
                verts=[]
                is_lattice=label.startswith('Lattice')
                is_rail=label.startswith('Rail')
                offsets=(depth-.015,depth+.025) if is_lattice else (depth-.015,depth+.035) if is_rail else (-.008,depth)
                for outward in offsets:
                    for u,z in profile:
                        normal=plane+sign*outward
                        x,y=(u,normal) if axis==1 else (normal,u)
                        verts.append((y,x,z) if swap else (x,y,z))
                faces=[tuple(range(n)),tuple(reversed(range(n,2*n)))]
                faces.extend((k,k+n,(k+1)%n+n,(k+1)%n) for k in range(n))
                parts.append(('Facade_%s_%d_%s'%(side,i,label),verts,faces,timber_trim if is_lattice else rail_mat if is_rail else mat))
            accepted+=1
        if 'GALLERY' in extensions:
            # 지면 출입구를 기준으로 한 면의 지붕 있는 회랑만 확장한다.
            # 기존 기초 윗면과 문턱이 맞고, 문·창 앞 및 외부 점유가 분명할 때만 허용.
            gallery_styles={'IBERIAN_TERRACOTTA','OTTOMAN_TIMBER','SWAHILI_CORAL','MALABAR_LATERITE','CARIBBEAN_COLONIAL'}
            if style in gallery_styles and not existing_extension and foundation_bounds and not balcony_count:
                for side,axis,plane,sign,edge0,edge1 in wall_planes:
                    doors=[o for o in openings if o[0]==side and o[8]=='DOOR' and abs(o[6]-ground)<=.08]
                    if len(doors)!=1:
                        continue
                    _,_,_,_,a,b,z0,z1,_=doors[0]
                    left,right=a-1.05,b+1.05
                    projection=1.65
                    column_w=.22
                    eave_z=max(z1+.35,ground+2.45)
                    high_z=eave_z+.34
                    if (b-a<.85 or left<edge0+.10 or right>edge1-.10 or high_z+.12>top
                            or ground-lo.z>.24):
                        continue
                    clear=True
                    # 지붕 접합 띠가 다른 창문을 가리면 회랑을 만들지 않는다.
                    for o in openings:
                        if o[0]==side and left<o[5] and right>o[4] and eave_z-.12<o[7] and high_z+.12>o[6]:
                            clear=False
                    # 건물 외측 원본 메시의 범위와 대조한다. 지붕 교체 대상과 기초만 제외.
                    for source,sroles in structural_roles.items():
                        if source in roof_rebuild['objects'] or (sroles and set(sroles)=={'FOUNDATION'}):
                            continue
                        pts=[source.matrix_world @ v.co for v in source.data.vertices]
                        outward=[sign*(p[axis]-plane) for p in pts]
                        if (max(outward)>.10 and min(outward)<projection+.14
                                and min(p[1-axis] for p in pts)<right+.10 and max(p[1-axis] for p in pts)>left-.10
                                and min(p.z for p in pts)<high_z+.12 and max(p.z for p in pts)>ground-.20):
                            clear=False
                            break
                    if not clear:
                        continue
                    # 바닥·기둥 받침·주두·보·경사 지붕을 실제 폐합 부재로 작성한다.
                    # 가운데 통행로와 기존 문 앞을 비워 둔다. 외부 지형 접지는 별도 런타임 검증 대상.
                    gallery_boxes=[('Floor',left,right,-.04,projection,ground-.16,ground,mat)]
                    for label,u in (('Left',left+.18),('Right',right-.18)):
                        gallery_boxes.extend(((label+'Base',u-.16,u+.16,projection-.36,projection-.04,ground,ground+.14,mat),
                            (label+'Column',u-column_w*.5,u+column_w*.5,projection-.31,projection-.09,ground+.14,eave_z-.22,mat),
                            (label+'Capital',u-.15,u+.15,projection-.35,projection-.05,eave_z-.22,eave_z-.10,mat)))
                    gallery_boxes.append(('Beam',left,right,projection-.33,projection-.05,eave_z-.10,eave_z,mat))
                    faces=[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]
                    for label,l,r,near,far,bottom,upper,part_mat in gallery_boxes:
                        verts=[]
                        for z in (bottom,upper):
                            for u,out in ((l,near),(r,near),(r,far),(l,far)):
                                normal=plane+sign*out
                                x,y=(u,normal) if axis==1 else (normal,u)
                                verts.append((y,x,z) if swap else (x,y,z))
                        parts.append(('Facade_Gallery_'+label,verts,faces,part_mat))
                    verts=[]
                    for offset in (0.,.12):
                        for u,out,z in ((left-.08,-.035,high_z),(right+.08,-.035,high_z),
                                        (right+.08,projection+.08,eave_z),(left-.08,projection+.08,eave_z)):
                            normal=plane+sign*out
                            x,y=(u,normal) if axis==1 else (normal,u)
                            verts.append((y,x,z+offset) if swap else (x,y,z+offset))
                    parts.append(('Facade_Gallery_Roof',verts,faces,roof_rebuild['roofMat']))
                    gallery_count=1
                    break
            if not gallery_count:
                extension_skips.append('GALLERY_NO_CLEAR_GROUND_DOOR_OR_STYLE')
        if 'CHIMNEY' in extensions:
            # 지붕 중앙 용마루의 시각용 속 빈 굴뚝. 내부 연도는 임의로 뚫지 않는다.
            # 원본 지붕에 이미 확장 부품이 있거나 비대상 문화권이면 추가하지 않는다.
            if style in ('IBERIAN_TERRACOTTA','NORTH_SEA_BRICK','CARIBBEAN_COLONIAL') and not existing_extension and target in ('GABLE','HIP'):
                hx=(bx-ax)*.5;hy=(by-ay)*.5
                half=min(.26,hx*.09,hy*.09)
                rim_half=half+.055
                inner_half=half*.60
                zbase=top+rise-.16
                zcap=top+rise+max(.55,min(.95,rise*.48))
                # 지붕 위쪽 두께보다 충분히 높은 열린 상단과 지붕 위로 솟은 연통.
                # 시작점은 지붕 경사 위 최대/최소 높이에 따라 아래쪽에 겹쳐 붙인다.
                zbase-=rise*min(1.,half/max(1e-6,min(hx,hy)))
                rings=[]
                for z,extent in ((zbase,half),(zcap-.10,half),(zcap-.10,rim_half),(zcap,rim_half),(zcap,inner_half),(zbase,inner_half)):
                    rings.extend(((cx-extent,cy-extent,z),(cx+extent,cy-extent,z),
                                  (cx+extent,cy+extent,z),(cx-extent,cy+extent,z)))
                faces=[]
                for row in range(6):
                    nxt=(row+1)%6
                    for j in range(4):
                        k=(j+1)%4
                        faces.append((row*4+j,row*4+k,nxt*4+k,nxt*4+j))
                parts.append(('Facade_RidgeChimney',rings,faces,mat))
                chimney_count=1
            else:
                extension_skips.append('CHIMNEY_STYLE_OR_SOURCE_UNSUPPORTED')
        if 'LATTICE' in extensions and not lattice_count:
            extension_skips.append('LATTICE_NO_COMPATIBLE_WINDOW')
        if 'BALCONY_RAIL' in extensions and not balcony_rail_count:
            extension_skips.append('BALCONY_RAIL_NO_VERIFIED_UPPER_DOOR_FLOOR')
        if 'BALCONY' in extensions and not balcony_count:
            extension_skips.append('BALCONY_NO_CLEAR_SUPPORTED_UPPER_DOOR')
        culture_plan['facadeConversion']={'style':style,'trimKind':kind,'ornament':form,
            'recognizedOpenings':len(openings),'decoratedOpenings':accepted,'overlapOrHeightSkipped':skipped,
            'generatedPartCount':len(parts)-start_count,'originalOpeningGeometryPreserved':True,
            'latticeWindows':lattice_count,'balconyRails':balcony_rail_count,'chimneys':chimney_count,
            'extensionSkips':extension_skips,'galleryCount':gallery_count,'galleryTraversalVerified':False,
            'balconyPlatforms':balcony_count,'walkableBalconyAdded':balcony_count>0,
            'balconyTraversalVerified':False,'chimneyFlueCut':False,'runtimeVerified':False}
    if parts:
        for label,verts,faces,mat in parts:
            if swap:
                verts=[(y,x,z) for x,y,z in verts]
                faces=[tuple(reversed(face)) for face in faces]
            mesh=bpy.data.meshes.new(label)
            mesh.from_pydata(verts,[],faces)
            mesh.update()
            # 각 폐곡면의 법선을 일관되게 정리하고 UV는 새 표면 좌표로 작성한다.
            bm=bmesh.new()
            try:
                bm.from_mesh(mesh)
                bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
                if any(not edge.is_manifold for edge in bm.edges):
                    raise RuntimeError('BUILDING_RECONSTRUCTION_ROOF_REBUILD_OPEN_SURFACE')
                bm.to_mesh(mesh)
            finally:
                bm.free()
            mesh.update()
            mesh.materials.append(mat)
            uv=mesh.uv_layers.new(name='RebuiltRoofUV')
            for poly in mesh.polygons:
                normal_axis=max(range(3),key=lambda axis:abs(poly.normal[axis]))
                uv_axes=[axis for axis in range(3) if axis!=normal_axis]
                for loop_id in poly.loop_indices:
                    p=mesh.vertices[mesh.loops[loop_id].vertex_index].co
                    period=1.20 if label.startswith('Facade_') else roof_rebuild.get('surfacePeriod',1.) if roof_rebuild is not None else 1.
                    uv.data[loop_id].uv=(p[uv_axes[0]]/period,p[uv_axes[1]]/period)
            obj=bpy.data.objects.new(label,mesh)
            if (roof_rebuild is not None and 'surfacePeriod' in roof_rebuild) or label.startswith('Facade_'):
                obj['vibeUvMode']='GENERATED_ARCHITECTURE_METRIC_UV'
            bpy.context.collection.objects.link(obj)
            ASSET_OBJECTS.append(obj)
            derived.append({'kind':label,'mode':'VERIFIED_BUILDING_STOREY_EXPANSION' if storey_plan is not None else 'VERIFIED_BUILDING_SUPPORT_REBUILD',
                            'sourceAssetId':ARGS.library_parent_id,'runtimeVerified':False})
    if roof_rebuild is not None:
        for obj in roof_rebuild['objects']:
            removed.append({'kind':'REPLACED_ROOF_OR_GABLE','sourceMesh':obj.name})
            ASSET_OBJECTS.remove(obj)
            bpy.data.objects.remove(obj,do_unlink=True)
        structural_evidence['sourceTopologyPreserved']=False
        structural_evidence['roofFormConversion']['rebuiltPartCount']=sum(not name.startswith('Facade_') for name,_,_,_ in parts)
        structural_evidence['roofFormConversion']['newRiseSourceUnits']=rise
    for row in additions:
        kind=row['kind']
        if row['mode']=='CC0_PART':
            relative=row.get('path','')
            sha=row.get('sha256','')
            asset_id=row.get('assetId','')
            if not isinstance(relative,str) or not re.fullmatch(r'assets/[A-Za-z0-9_./-]+\.glb',relative) or '..' in relative.split('/'):
                raise RuntimeError('RECONSTRUCTION_CC0_PART_PATH_INVALID')
            if not isinstance(asset_id,str) or not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9._-]{0,159}',asset_id):
                raise RuntimeError('RECONSTRUCTION_CC0_PART_ID_INVALID')
            if not isinstance(sha,str) or not re.fullmatch(r'[a-f0-9]{64}',sha):
                raise RuntimeError('RECONSTRUCTION_CC0_PART_HASH_REQUIRED')
            part_file=Path(relative).resolve()
            owned_root=Path.cwd().resolve()
            if not part_file.is_relative_to(owned_root) or Path(relative).is_symlink():
                raise RuntimeError('RECONSTRUCTION_CC0_PART_OUTSIDE_REPOSITORY')
            if not part_file.is_file() or not 0<part_file.stat().st_size<=64*1024*1024 or hashlib.sha256(part_file.read_bytes()).hexdigest()!=sha:
                raise RuntimeError('RECONSTRUCTION_CC0_PART_SOURCE_CHANGED')
            seen=set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=str(part_file))
            meshes=[obj for obj in bpy.data.objects if obj not in seen and obj.type=='MESH']
            if any(mod.type=='ARMATURE' for obj in meshes for mod in obj.modifiers):
                raise RuntimeError('RECONSTRUCTION_RIGGED_PART_NEEDS_RETARGET_REVIEW')
            if not meshes or sum(len(obj.data.polygons) for obj in meshes)>max_face_count:
                raise RuntimeError('RECONSTRUCTION_CC0_PART_GEOMETRY_INVALID')
            if ASSET_ARMATURES:
                if len(ASSET_ARMATURES)!=1: raise RuntimeError('RECONSTRUCTION_MULTIRIG_PART_UNSUPPORTED')
                rig=ASSET_ARMATURES[0]
                name=clean_attach=row.get('attach','')
                if not isinstance(name,str) or not name or name not in rig.data.bones:
                    raise RuntimeError('RECONSTRUCTION_PART_RIG_BONE_NOT_FOUND')
            else:
                rig=None
            target={'HORN':Vector((center.x,center.y,hi.z)),
                    'WING':Vector((center.x,hi.y,lo.z+size.z*.66)),
                    'TAIL':Vector((center.x,hi.y,lo.z+size.z*.35)),
                    'ARMOR':Vector((center.x,center.y,lo.z+size.z*.56)),
                    'CLAW':Vector((center.x,center.y,lo.z+size.z*.30))}[kind]
            part_points=[obj.matrix_world@v.co for obj in meshes for v in obj.data.vertices]
            part_center=sum(part_points,Vector((0,0,0)))/len(part_points)
            shift=target-part_center
            for obj in meshes:
                original_world=obj.matrix_world.copy()
                original_world.translation+=shift
                if rig:
                    obj.parent=rig
                    obj.parent_type='BONE'
                    obj.parent_bone=name
                obj.matrix_world=original_world
                obj.name=f'Vibe_{kind}_{asset_id}_{len(derived)}_{len(ASSET_OBJECTS)}'
                obj.data.name='VibeVerifiedPartMesh_'+kind
                if not obj.data.materials:
                    obj.data.materials.append(MID)
                else:
                    for slot in obj.material_slots:
                        if not slot.material: continue
                        derivative=slot.material.copy()
                        derivative.name='VibePart_'+slot.material.name
                        shader=next((n for n in derivative.node_tree.nodes
                                     if n.type=='BSDF_PRINCIPLED'),None) if derivative.use_nodes else None
                        if shader:
                            roughness=shader.inputs.get('Roughness')
                            if roughness and not roughness.is_linked and (LOW_POLY or SOFT or WORN):
                                roughness.default_value=max(.62,float(roughness.default_value))
                            base_color=shader.inputs.get('Base Color')
                            if MUTED and base_color and not base_color.is_linked:
                                old=list(base_color.default_value)
                                gray=sum(old[:3])/3
                                base_color.default_value=tuple(.85*v+.15*gray for v in old[:3])+(old[3],)
                        slot.material=derivative
                ASSET_OBJECTS.append(obj)
                obj['vibeDerivedPartSourceId']=asset_id
                obj['vibeDerivedPartSourceSha256']=sha
            derived.append({'kind':kind,'mode':'CC0_PART','sourceAssetId':asset_id,
                            'sourceSha256':sha,'attachmentBone':name if rig else None,
                            'meshCount':len(meshes),'runtimeVerified':False})
        else:
            # Create requested appendages from actual licensed mesh faces.
            # Never substitute a fresh cube, cone, plane, or other standalone primitive.
            mesh_obj=next((obj for obj in ASSET_OBJECTS if obj.type=='MESH' and
                          len(obj.data.polygons)>=6),None)
            if not mesh_obj: raise RuntimeError('RECONSTRUCTION_EXTRUSION_SOURCE_FACES_MISSING')
            mesh_obj.data=mesh_obj.data.copy()
            bm=bmesh.new()
            try:
                bm.from_mesh(mesh_obj.data)
                bm.faces.ensure_lookup_table()
                if len(bm.faces)<6: raise RuntimeError('RECONSTRUCTION_EXTRUSION_SOURCE_FACES_MISSING')
                count=2 if kind in ('HORN','WING','CLAW') else 1
                for side in range(count):
                    sign=-1 if side==0 else 1
                    anchor={'HORN':Vector((center.x+sign*size.x*.20,center.y,hi.z)),
                            'WING':Vector((center.x+sign*size.x*.40,hi.y,lo.z+size.z*.68)),
                            'TAIL':Vector((center.x,hi.y,lo.z+size.z*.34)),
                            'ARMOR':Vector((center.x,center.y,hi.z-size.z*.42)),
                            'CLAW':Vector((center.x+sign*size.x*.35,center.y,lo.z+size.z*.30))}[kind]
                    normal={'HORN':Vector((0,0,1)), 'WING':Vector((sign,.5,.1)),
                            'TAIL':Vector((0,1,-.35)), 'ARMOR':Vector((0,1,.25)),
                            'CLAW':Vector((sign,.2,-.2))}[kind].normalized()
                    eligible=[face for face in bm.faces if face.is_valid and face.calc_area()>1e-10]
                    if not eligible: raise RuntimeError('RECONSTRUCTION_EXTRUSION_SOURCE_FACES_MISSING')
                    face=min(eligible,key=lambda face:
                             (mesh_obj.matrix_world@face.calc_center_median()-anchor).length
                             +(.28*size.length)*(1-max(-1.,min(1.,face.normal.dot(normal)))))
                    depth=.21*max(size.x,size.y,size.z)
                    for stage,taper in enumerate((.80,.58,.40)):
                        result=bmesh.ops.extrude_discrete_faces(bm,faces=[face])
                        if not result['faces']: raise RuntimeError('RECONSTRUCTION_EXTRUSION_FAILED')
                        face=result['faces'][0]
                        center_local=face.calc_center_median()
                        direction=mesh_obj.matrix_world.inverted_safe().to_3x3()@normal
                        for vert in face.verts:
                            vert.co=center_local+(vert.co-center_local)*taper+direction*(depth/3)
                    derived.append({'kind':kind,'mode':'SOURCE_FACE_EXTRUSION',
                                    'sourceAssetId':ARGS.library_parent_id,'side':sign,
                                    'staticGeometryOnly':True,'runtimeVerified':False})
                bm.to_mesh(mesh_obj.data)
                mesh_obj.data.update()
            finally:
                bm.free()
    if detail!='KEEP':
        for obj in ASSET_OBJECTS:
            bpy.ops.object.select_all(action='DESELECT')
            obj.select_set(True);bpy.context.view_layer.objects.active=obj
            if detail=='LOW_POLY':
                modifier=obj.modifiers.new('VibeSourceTopologyLOD','DECIMATE')
                modifier.ratio=.55
            elif detail=='EDGE_BEVEL':
                if len(obj.data.polygons)>18000:
                    raise RuntimeError('RECONSTRUCTION_BEVEL_SOURCE_TRIANGLE_BUDGET')
                modifier=obj.modifiers.new('VibeSourceEdgeFinish','BEVEL')
                modifier.width=.006*min(size.x,size.y,size.z)
                modifier.segments=1
                modifier.limit_method='ANGLE'
                modifier.angle_limit=math.radians(38)
            else:
                modifier=obj.modifiers.new('VibeSourceSurfaceSmoothing','SUBSURF')
                modifier.subdivision_type='CATMULL_CLARK'
                modifier.levels=1
                modifier.render_levels=1
            bpy.ops.object.modifier_apply(modifier=modifier.name)
    if architecture is not None and (architecture.get('repairHoles') or architecture.get('autoRepairHoles')):
        # 실제 경계가 확인된 작은 표면 결손만 닫는다. 전체 벽/창/지붕 누락의 추정 복원은 금지.
        # 원본 메시의 나머지 면·정점·UV·재질을 그대로 보존한다.
        auto_repair=architecture.get('autoRepairHoles',False)
        repair_names=architecture.get('repairHoles',[])
        if auto_repair:
            # 이름과 실제 치수가 일치하는 독립 구조만 대상. 이름 없는 부재나 창호는 추정하지 않는다.
            repair_names=[]
            for obj in sorted(original_meshes,key=lambda item:item.name):
                roles=structural_roles.get(obj,[])
                if (not roles or len(set(roles))!=1 or roles[0] not in ('WALL','ROOF','GABLE','FOUNDATION')
                        or obj.data.shape_keys or obj.modifiers or obj.data.has_custom_normals):
                    continue
                probe=bmesh.new()
                try:
                    probe.from_mesh(obj.data)
                    if any(edge.is_boundary for edge in probe.edges) and all(
                            edge.is_boundary or edge.is_manifold for edge in probe.edges):
                        repair_names.append(obj.name)
                finally:
                    probe.free()
            if len(repair_names)>16:
                raise RuntimeError('BUILDING_RECONSTRUCTION_AUTO_REPAIR_TARGET_LIMIT')
        candidates={obj.name:obj for obj in original_meshes if obj.name in repair_names}
        if set(candidates)!=set(repair_names):
            raise RuntimeError('BUILDING_RECONSTRUCTION_REPAIR_TARGET_NOT_FOUND')
        repair_rows=[]
        total_filled=0
        max_diameter=min(.30,.08*min(size.x,size.y,size.z))
        for name,obj in candidates.items():
            roles=structural_roles.get(obj,[])
            if (not roles or len(set(roles))!=1 or roles[0] not in ('WALL','ROOF','GABLE','FOUNDATION')
                    or obj.data.shape_keys or obj.modifiers):
                raise RuntimeError('BUILDING_RECONSTRUCTION_REPAIR_TARGET_AMBIGUOUS:'+name)
            if obj.data.users>1:
                obj.data=obj.data.copy()
            mesh=obj.data
            bm=bmesh.new()
            filled=0
            skipped=0
            before_faces=len(mesh.polygons)
            try:
                bm.from_mesh(mesh)
                bm.normal_update()
                # 열린 경계 중 분기 없이 닫힌 독립 루프만 처리한다.
                boundary={edge for edge in bm.edges if edge.is_boundary}
                # 자동 가공에서는 하나의 독립된 작은 결손만 허용한다.
                # 서로 떨어진 열린 경계는 통풍구/양면 개구부/원본 분리 가능성이 있어 보류한다.
                pending=set(boundary)
                while pending:
                    first=pending.pop()
                    component={first}
                    todo=[first]
                    while todo:
                        edge=todo.pop()
                        for vert in edge.verts:
                            for neighbor in vert.link_edges:
                                if neighbor in pending:
                                    pending.remove(neighbor)
                                    component.add(neighbor)
                                    todo.append(neighbor)
                    verts={v for edge in component for v in edge.verts}
                    if auto_repair and (pending or component!=boundary):
                        skipped+=1
                        continue
                    if not 3<=len(component)<=8 or len(verts)!=len(component) or any(
                            sum(edge in component for edge in v.link_edges)!=2 for v in verts):
                        skipped+=1
                        continue
                    # 인접 원본 면의 방향을 역으로 따라 새 면이 공유 모서리 방향을 보존하게 한다.
                    first=next(iter(component))
                    adjacent=first.link_loops[0]
                    ordered=[adjacent.link_loop_next.vert,adjacent.vert]
                    while len(ordered)<len(verts):
                        nxt=[edge.other_vert(ordered[-1]) for edge in ordered[-1].link_edges
                             if edge in component and edge.other_vert(ordered[-1])!=ordered[-2]]
                        if len(nxt)!=1 or nxt[0] in ordered:
                            break
                        ordered.append(nxt[0])
                    if len(ordered)!=len(verts) or any(not any(
                            edge in component and edge.other_vert(ordered[k])==ordered[(k+1)%len(ordered)]
                            and edge.link_loops[0].vert==ordered[(k+1)%len(ordered)]
                            for edge in ordered[k].link_edges) for k in range(len(ordered))):
                        skipped+=1
                        continue
                    points=[obj.matrix_world @ v.co for v in ordered]
                    diameter=max((a-b).length for a in points for b in points)
                    normal=Vector((0.,0.,0.))
                    origin=points[0]
                    for k in range(1,len(points)-1):
                        normal+=(points[k]-origin).cross(points[k+1]-origin)
                    if (diameter>max_diameter or diameter<1e-5 or normal.length<1e-8):
                        skipped+=1
                        continue
                    normal.normalize()
                    # 평면/볼록 결손만 자동 복원한다. 휘어진 파단면과 비볼록 구멍은 검토로 남긴다.
                    if any(abs((p-origin).dot(normal))>max(1e-5,.015*diameter) for p in points) or any(
                            (points[(k+1)%len(points)]-points[k]).cross(
                                points[(k+2)%len(points)]-points[(k+1)%len(points)]).dot(normal)<=1e-10
                            for k in range(len(points))):
                        skipped+=1
                        continue
                    adjacent_faces={edge.link_faces[0] for edge in component}
                    if auto_repair:
                        # 모든 경계 인접 면이 동일 평면·동일 방향이어야 한다.
                        # 모서리 파손, 문틀/관통 구멍, 겹친 면은 자동 폐쇄하지 않는다.
                        basis=obj.matrix_world.to_3x3()
                        determinant=basis.determinant()
                        if abs(determinant)<1e-12:
                            skipped+=1
                            continue
                        normal_matrix=basis.inverted().transposed()
                        sign=1. if determinant>0. else -1.
                        planar_tolerance=max(1e-5,.005*diameter)
                        if any((normal_matrix @ face.normal).normalized().dot(normal)*sign<.995
                               or any(abs((obj.matrix_world @ v.co-origin).dot(normal))>planar_tolerance
                                      for v in face.verts) for face in adjacent_faces):
                            skipped+=1
                            continue
                    materials={face.material_index for face in adjacent_faces}
                    if len(materials)!=1:
                        skipped+=1
                        continue
                    # 원본 UV 경계가 연속된 경우에만 복원. 아틀라스 이음매를 추측하지 않는다.
                    uv_layers=list(bm.loops.layers.uv.values())
                    uv_by_layer=[]
                    consistent=True
                    for layer in uv_layers:
                        layer_values={}
                        for vert in ordered:
                            values=[loop[layer].uv.copy() for loop in vert.link_loops]
                            if not values or any((uv-values[0]).length>1e-5 for uv in values[1:]):
                                consistent=False
                                break
                            layer_values[vert]=values[0]
                        if not consistent:
                            break
                        uv_by_layer.append((layer,layer_values))
                    if not consistent:
                        skipped+=1
                        continue
                    smooth=all(face.smooth for face in adjacent_faces)
                    face=bm.faces.new(ordered)
                    face.material_index=next(iter(materials))
                    face.smooth=smooth
                    for loop in face.loops:
                        for layer,values in uv_by_layer:
                            loop[layer].uv=values[loop.vert]
                    if any(not edge.is_manifold for edge in component):
                        raise RuntimeError('BUILDING_RECONSTRUCTION_REPAIR_BOUNDARY_NOT_CLOSED')
                    filled+=1
                    if filled>=32:
                        break
                if filled:
                    bm.normal_update()
                    bm.to_mesh(mesh)
                    mesh.update()
            finally:
                bm.free()
            if filled:
                derived.append({'kind':'REPAIRED_SURFACE_BOUNDARY','sourceMesh':name,
                                'filledFaces':filled,'runtimeVerified':False})
            total_filled+=filled
            repair_rows.append({'mesh':name,'filledFaces':filled,'unresolvedBoundaryGroups':skipped,
                                'sourceFaces':before_faces,'resultFaces':len(mesh.polygons)})
        structural_evidence['surfaceRepair']={'targets':repair_rows,'filledFaces':total_filled,
            'maxHoleDiameterSourceUnits':max_diameter,'requiresExplicitReviewedTargets':not auto_repair,
            'selectionMode':'NAMED_SINGLE_PLANAR_SURFACE_BOUNDARY' if auto_repair else 'EXPLICIT_REVIEWED_TARGETS',
            'candidateCount':len(repair_names),'semanticVisualReviewRequired':True,
            'originalVerticesRetained':True,'missingWholePartsInferred':False,'runtimeVerified':False}
        if total_filled:
            structural_evidence['sourceTopologyPreserved']=False
        if not total_filled:
            raise RuntimeError('BUILDING_RECONSTRUCTION_REPAIR_NO_ELIGIBLE_HOLES')
    if architecture is not None and (architecture.get('restoreParts') or architecture.get('autoRestoreParts')):
        # 검토 지정 부재 또는 반복 대칭 근거가 충분한 후보를 실제 위치에 복원한다.
        # 임의 벽체 생성 및 창문/출입구의 추정 폐쇄를 금지한다.
        from mathutils import Matrix
        from mathutils.bvhtree import BVHTree
        source_by_name={obj.name:obj for obj in original_meshes}
        roles={obj:values[0] if values and len(set(values))==1 else 'UNKNOWN'
               for obj,values in structural_roles.items()}
        foundations=[obj for obj in original_meshes if roles.get(obj)=='FOUNDATION']
        if len(foundations)!=1 or any(obj.modifiers or obj.data.shape_keys for obj in original_meshes):
            raise RuntimeError('BUILDING_RECONSTRUCTION_RESTORE_SUPPORT_AMBIGUOUS')
        bounds={}
        for obj in original_meshes:
            pts=[obj.matrix_world @ v.co for v in obj.data.vertices]
            if not pts:
                raise RuntimeError('BUILDING_RECONSTRUCTION_RESTORE_EMPTY_PART')
            bounds[obj]=([min(v[i] for v in pts) for i in range(3)],[max(v[i] for v in pts) for i in range(3)])
        slab=foundations[0]
        fa,fb=bounds[slab]
        tolerance=.025
        if min(fb[0]-fa[0],fb[1]-fa[1])<1.:
            raise RuntimeError('BUILDING_RECONSTRUCTION_RESTORE_SMALL_FOUNDATION')
        slab.data.calc_loop_triangles()
        support=BVHTree.FromPolygons([slab.matrix_world @ v.co for v in slab.data.vertices],
                                    [tuple(t.vertices) for t in slab.data.loop_triangles],all_triangles=True)
        occupied=list(bounds.values())
        restored=[]
        auto_restore=architecture.get('autoRestoreParts',False)
        restore_rows=architecture.get('restoreParts',[])
        automatic_witnesses=[]
        if auto_restore:
            # 기존 기초 중심 대칭에서 반복된 동일 계열의 부재 쌍을 확인한다.
            # 한 번에 단일 확실한 결손만 후보로 선정하고 여러 해석이 가능하면 중단한다.
            if len(original_meshes)>128:
                raise RuntimeError('BUILDING_RECONSTRUCTION_AUTO_RESTORE_SEARCH_LIMIT')
            members=[obj for obj in original_meshes if roles.get(obj) in ('WALL','COLUMN','ROOF','GABLE')
                     and not obj.constraints and not obj.animation_data and not obj.data.has_custom_normals]
            signatures={obj:(roles[obj],len(obj.data.vertices),len(obj.data.polygons),
                        tuple(slot.material.name if slot.material else None for slot in obj.material_slots))
                        for obj in members}
            possible=[]
            for axis in (0,1):
                plane=(fa[axis]+fb[axis])*.5
                reflected={}
                for obj in members:
                    a,b=bounds[obj]
                    if a[axis]<=plane+tolerance and b[axis]>=plane-tolerance:
                        continue
                    low=a.copy();high=b.copy()
                    low[axis],high[axis]=2*plane-b[axis],2*plane-a[axis]
                    reflected[obj]=(low,high)
                pairs={}
                for obj,(low,high) in reflected.items():
                    a,b=bounds[obj]
                    matches=[other for other in reflected if other!=obj and signatures[other]==signatures[obj]
                             and all(abs(low[i]-bounds[other][0][i])<=tolerance
                                     and abs(high[i]-bounds[other][1][i])<=tolerance for i in range(3))]
                    pairs[obj]=matches
                for obj,(low,high) in reflected.items():
                    if pairs[obj]:continue
                    a,b=bounds[obj]
                    # 기초 밖/기존 부재가 점유하는 위치는 복원 후보에서 제거한다.
                    margin=.15 if roles[obj] in ('ROOF','GABLE') else tolerance
                    if any(low[i]<fa[i]-margin or high[i]>fb[i]+margin for i in (0,1)):
                        continue
                    if any(all(min(high[i],q[i])-max(low[i],p[i])>tolerance for i in range(3))
                           for p,q in occupied):
                        continue
                    witnesses=[]
                    used=set()
                    for left in members:
                        if left==obj or left in used or signatures[left]!=signatures[obj] or len(pairs.get(left,[]))!=1:
                            continue
                        right=pairs[left][0]
                        if right==obj or right in used or pairs.get(right)!=[left]:
                            continue
                        p,q=bounds[left]
                        if any(abs((q[i]-p[i])-(b[i]-a[i]))>tolerance for i in range(3)):
                            continue
                        witnesses.append([left.name,right.name])
                        used.update((left,right))
                    if len(witnesses)>=2:
                        possible.append(({'source':obj.name,'axis':'X' if axis==0 else 'Y'},witnesses))
            if len(possible)!=1:
                raise RuntimeError('BUILDING_RECONSTRUCTION_AUTO_RESTORE_AMBIGUOUS_OR_NO_MATCH')
            row,automatic_witnesses=possible[0]
            restore_rows=[row]
        for row in restore_rows:
            obj=source_by_name.get(row['source'])
            role=roles.get(obj)
            if (obj is None or role not in ('WALL','COLUMN','ROOF','GABLE')
                    or obj.constraints or obj.animation_data or obj.data.has_custom_normals):
                raise RuntimeError('BUILDING_RECONSTRUCTION_RESTORE_TEMPLATE_AMBIGUOUS')
            axis=0 if row['axis']=='X' else 1
            plane=(fa[axis]+fb[axis])*.5
            a,b=bounds[obj]
            if a[axis]<=plane+tolerance and b[axis]>=plane-tolerance:
                raise RuntimeError('BUILDING_RECONSTRUCTION_RESTORE_TEMPLATE_CROSSES_AXIS')
            # 별도 부재 쌍에서 기초 중심 대칭을 교차 확인한다.
            witnesses=[]
            for left,(p,q) in bounds.items():
                if left in (obj,slab) or roles[left] not in ('WALL','COLUMN','ROOF','GABLE','WINDOW','DOOR') or q[axis]>=plane-tolerance:
                    continue
                low=p.copy();high=q.copy()
                low[axis],high[axis]=2*plane-q[axis],2*plane-p[axis]
                for right,(u,v) in bounds.items():
                    if right in (left,obj,slab) or roles[right]!=roles[left]:
                        continue
                    if all(abs(low[i]-u[i])<=tolerance and abs(high[i]-v[i])<=tolerance for i in range(3)):
                        witnesses.append([left.name,right.name])
                        break
            if not witnesses:
                raise RuntimeError('BUILDING_RECONSTRUCTION_RESTORE_SYMMETRY_UNCONFIRMED')
            low=a.copy();high=b.copy()
            low[axis],high[axis]=2*plane-b[axis],2*plane-a[axis]
            margin=.15 if role in ('ROOF','GABLE') else tolerance
            if any(low[i]<fa[i]-margin or high[i]>fb[i]+margin for i in (0,1)):
                raise RuntimeError('BUILDING_RECONSTRUCTION_RESTORE_OUTSIDE_FOUNDATION')
            if any(all(min(high[i],q[i])-max(low[i],p[i])>tolerance for i in range(3)) for p,q in occupied):
                raise RuntimeError('BUILDING_RECONSTRUCTION_RESTORE_TARGET_OCCUPIED')
            # 원형의 부착 창호 또는 문을 독립 복제하지 않는다.
            if any(roles[other] in ('WINDOW','DOOR','STAIRS','UNKNOWN') and all(
                    min(b[i]+tolerance,q[i])-max(a[i]-tolerance,p[i])>0. for i in range(3))
                    for other,(p,q) in bounds.items() if other!=obj):
                raise RuntimeError('BUILDING_RECONSTRUCTION_RESTORE_ATTACHED_PARTS_AMBIGUOUS')
            if role in ('WALL','COLUMN'):
                if abs(low[2]-fb[2])>tolerance or abs(a[2]-fb[2])>tolerance:
                    raise RuntimeError('BUILDING_RECONSTRUCTION_RESTORE_BASE_UNSUPPORTED')
                for x in (low[0],(low[0]+high[0])*.5,high[0]):
                    for y in (low[1],(low[1]+high[1])*.5,high[1]):
                        hit,normal,_,_=support.ray_cast(Vector((x,y,fb[2]+.1)),Vector((0.,0.,-1.)),.2)
                        if hit is None or abs(hit.z-fb[2])>tolerance or abs(normal.z)<.95:
                            raise RuntimeError('BUILDING_RECONSTRUCTION_RESTORE_BASE_UNSUPPORTED')
            else:
                # 지붕 후보는 남아 있는 실제 벽/기둥의 상단과 접해야 한다.
                supporting=[other.name for other,(p,q) in bounds.items()
                            if roles[other] in ('WALL','COLUMN') and abs(q[2]-low[2])<=tolerance
                            and all(min(high[i],q[i])-max(low[i],p[i])>tolerance for i in (0,1))]
                if not supporting:
                    raise RuntimeError('BUILDING_RECONSTRUCTION_RESTORE_ROOF_SUPPORT_REQUIRED')
            bm=bmesh.new()
            try:
                bm.from_mesh(obj.data)
                if not bm.faces or any(not edge.is_manifold for edge in bm.edges):
                    raise RuntimeError('BUILDING_RECONSTRUCTION_RESTORE_OPEN_TEMPLATE')
            finally:
                bm.free()
            reflect=Matrix.Identity(4)
            reflect[axis][axis]=-1.
            reflect[axis][3]=2*plane
            # 원본의 월드 좌표를 대칭 복제하되 음수 오브젝트 스케일을 남기지 않는다.
            duplicate=obj.copy()
            duplicate.data=obj.data.copy()
            duplicate.parent=None
            transform=reflect @ obj.matrix_world
            duplicate.data.transform(transform)
            if transform.to_3x3().determinant()<0.:
                duplicate.data.flip_normals()
            duplicate.data.update()
            duplicate.matrix_world=Matrix.Identity(4)
            duplicate.name='Restored_'+obj.name+'_'+row['axis']
            bpy.context.collection.objects.link(duplicate)
            ASSET_OBJECTS.append(duplicate)
            occupied.append((low,high))
            derived.append({'kind':'SYMMETRIC_BUILDING_COMPONENT_RESTORE','sourceMesh':obj.name,
                            'sourceAssetId':ARGS.library_parent_id,'runtimeVerified':False})
            restored.append({'sourceMesh':obj.name,'derivedMesh':duplicate.name,'role':role,
                             'axis':row['axis'],'planeSourceUnits':plane,'targetBounds':[low,high],
                             'symmetryWitnesses':witnesses[:8]})
        structural_evidence['missingPartRestore']={'parts':restored,'sourceTopologyPreserved':True,
            'sourceMaterialsAndUvRetained':True,'reviewedTemplatesRequired':not auto_restore,
            'selectionMode':'UNIQUE_REPEATED_SYMMETRIC_COMPONENT' if auto_restore else 'EXPLICIT_REVIEWED_TEMPLATE',
            'automaticWitnessPairs':automatic_witnesses,'semanticVisualReviewRequired':True,
            'arbitraryMissingPartsInferred':False,'runtimeVerified':False}
        structural_evidence['sourceTopologyPreserved']=False
    final_triangles=0
    for obj in ASSET_OBJECTS:
        obj.data.calc_loop_triangles()
        final_triangles+=len(obj.data.loop_triangles)
        if not obj.data.vertices or any(not all(math.isfinite(n) for n in v.co) for v in obj.data.vertices):
            raise RuntimeError('RECONSTRUCTION_NONFINITE_OR_EMPTY_GEOMETRY')
        if any(tri.area<=1e-11 for tri in obj.data.loop_triangles):
            raise RuntimeError('RECONSTRUCTION_DEGENERATE_GEOMETRY')
    if not 4<=final_triangles<=max_face_count:
        raise RuntimeError('RECONSTRUCTION_TRIANGLE_BUDGET_EXCEEDED')
    # [실제 제작 보증] 레시피만 받아 원본과 동일한 메시를 재출력한 경우를 고도화로 기록하지 않는다.
    geometry_changed=bool(derived or removed) or any(
        len(obj.data.vertices)!=len(positions) or
        any((v.co-original).length>1e-7 for v,original in zip(obj.data.vertices,positions))
        for obj,positions,_ in original_coords if obj in ASSET_OBJECTS)
    if not geometry_changed:
        raise RuntimeError('RECONSTRUCTION_VISUAL_CHANGE_REQUIRED')
    SOURCE_ENHANCEMENTS.append({'kind':'VERIFIED_SOURCE_MESH_RECONSTRUCTION',
                                'morph':morph,'additions':len(derived),'removals':len(removed),
                                'detail':detail,'staticQa':True})
    RECONSTRUCTION_EVIDENCE={'method':'OFFLINE_CC0_SOURCE_MESH_RECONSTRUCTION',
        'parentId':ARGS.library_parent_id,'parentSha256':SOURCE_PROVENANCE['sourceSha256'],
        'bodyPlan':body_plan,'morph':morph,'architecture':architecture,'structuralRecognition':structural_evidence,'detail':detail,'morphRetries':trials,
        'selectedMorphIntensity':selected_factor,'adjustedRigBoneCount':rig_adjusted,
        'sourceGeometryActuallyChanged':geometry_changed,
        'additions':derived,'removals':removed,'finalTriangleCount':final_triangles,
        'sourceFileImmutable':True,'externalAiModelUsed':False,
        'meshStaticQaPass':True,'rigRuntimeVerified':False,'runtimeVerified':False}

if BUILDING_SPEC is not None:
    building_asset()
elif ARGS.source_model:
    import_source_surface()
    if RECONSTRUCTION is not None:
        reconstruct_verified_source()
elif ARGS.source_image:
    image_mesh_asset()
    if ARGS.module in ('clothing','design'):
        MODULE_PROVENANCE={'kind':ARGS.module,'source':OPEN_SOURCE_MODULES[ARGS.module],
                           'method':'LICENSE_VERIFIED_OFFLINE_3D_MODEL_THEN_BLENDER_RECONSTRUCTION',
                           'generatedGeometry':True,'runtimeVerified':False}
    else:
        MODULE_PROVENANCE={'kind':'mesh-ai','source':OPEN_SOURCE_MODULES['mesh-ai'],
                           'method':'LOCAL_TRELLIS2_INFERENCE' if IMAGE_PROVENANCE['modelTier']=='HIGH_FIDELITY' else 'LOCAL_TRIPOSR_INFERENCE',
                           'model':IMAGE_PROVENANCE['model'],'modelTier':IMAGE_PROVENANCE['modelTier'],
                           'generatedGeometry':True,
                           'runtimeVerified':False}
elif ARGS.module == 'human':
    human_asset()
elif ARGS.module == 'clothing':
    clothing_asset()
elif ARGS.module == 'hair':
    hair_asset()
elif ARGS.module == 'object':
    object_asset()
elif ARGS.module == 'design':
    design_asset()
elif ARGS.module in ('animation','video'):
    object_asset()
elif ARGS.subject=='rock':
    rock_asset()
elif ARGS.subject=='crate' or ARGS.profile=='prop' and not TECH:
    crate_asset()
elif ARGS.profile in ('background','environment'):
    environment_asset()
elif ARGS.profile in ('item','weapon'):
    weapon_asset()
else:
    prop_asset()

# 애니메이션·영상 내장 모듈: 실제 메시/관절에 프레임별 키를 넣고 GLB에 포함한다.
# 포즈 이동은 시각 표현으로만 사용하고 게임의 데미지·물리 판정을 변경하지 않는다.
# Apply authored geometry before measuring it. Smart UVs include bevel faces.
for obj in ASSET_OBJECTS:
    bpy.ops.object.select_all(action='DESELECT');obj.select_set(True);bpy.context.view_layer.objects.active=obj
    # 인체 리그 바인딩을 유지하며 기존 정적 메쉬의 모디파이어 처리만 유지한다.
    if not ASSET_ARMATURES:
        for modifier in list(obj.modifiers):bpy.ops.object.modifier_apply(modifier=modifier.name)
    # 메시 생성기·외부 FBX/GLB의 원본 텍스처 좌표를 덮어쓰지 않는다.
    if obj.data.uv_layers:
        if not all(math.isfinite(v) for layer in obj.data.uv_layers for loop in layer.data for v in loop.uv):
            raise RuntimeError('NATIVE_SOURCE_UV_INVALID')
        if obj.get('vibeUvMode')!='GENERATED_ARCHITECTURE_METRIC_UV':
            obj['vibeUvMode']='SOURCE_UV_PRESERVED'
    else:
        bpy.ops.object.mode_set(mode='EDIT');bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.uv.smart_project(angle_limit=math.radians(66),island_margin=.025)
        bpy.ops.object.mode_set(mode='OBJECT')
        obj['vibeUvMode']='GENERATED_SMART_UV'
bpy.context.view_layer.update()
# Match the GLB inspector: rotated bounding-box corners are not mesh contact.
points=[obj.matrix_world@vertex.co for obj in ASSET_OBJECTS for vertex in obj.data.vertices]
lo=Vector(tuple(min(p[i] for p in points) for i in range(3)))
hi=Vector(tuple(max(p[i] for p in points) for i in range(3)))
shift=Vector((-(lo.x+hi.x)/2,-(lo.y+hi.y)/2,-lo.z))
for obj in ASSET_OBJECTS:
    if obj.parent not in ASSET_ARMATURES:obj.location+=shift
for rig in ASSET_ARMATURES:rig.location+=shift
bpy.context.view_layer.update()
BOUNDS_SIZE=list(hi-lo)

# 모션 키는 지면 피벗·크기 정규화가 끝난 뒤 기록한다. 이동 키프레임은 정규화 전 좌표로 되돌아가면 안 된다.
MOTION_CLIPS=[]
if ARGS.module in ('animation','video'):
    if ARGS.module=='video' and ARGS.source_sanitized=='yes':
        raise RuntimeError('MEDICAL_VIDEO_EXPORT_NOT_SUPPORTED')
    if not ASSET_ARMATURES:
        for mesh in ASSET_OBJECTS:
            mesh.rotation_mode='XYZ'
            original_rotation=tuple(mesh.rotation_euler)
            original_height=float(mesh.location.z)
            action=bpy.data.actions.new('ASSET_SHOWCASE_'+ARGS.motion_kind.upper())
            mesh.animation_data_create()
            mesh.animation_data.action=action
            for frame,phase in ((1,0),(13,1),(25,0)):
                if ARGS.motion_kind=='turntable':
                    mesh.rotation_euler.z=original_rotation[2]+math.tau*(frame-1)/24
                    mesh.keyframe_insert(data_path='rotation_euler',frame=frame)
                elif ARGS.motion_kind=='bounce':
                    mesh.location.z=original_height+phase*.11
                    mesh.keyframe_insert(data_path='location',frame=frame)
                else:
                    mesh.rotation_euler.y=original_rotation[1]+phase*.10
                    mesh.keyframe_insert(data_path='rotation_euler',frame=frame)
            track=mesh.animation_data.nla_tracks.new()
            track.name='SHOWCASE'
            track.strips.new('SHOWCASE',1,action)
            mesh.animation_data.action=None
            mesh.rotation_euler=original_rotation
            mesh.location.z=original_height
        MOTION_CLIPS.append('SHOWCASE')
    else:
        for rig in ASSET_ARMATURES:
            if not rig.animation_data or not rig.animation_data.nla_tracks:
                human_motion(rig)
            MOTION_CLIPS.extend([track.name for track in rig.animation_data.nla_tracks])
    MODULE_PROVENANCE={'kind':ARGS.module,'source':OPEN_SOURCE_MODULES[ARGS.module],
        'method':'BLENDER_KEYFRAMED_NATIVE_GLTF_PLUS_FFMPEG_MP4_PREVIEW',
        'generatedGeometry':not bool(SOURCE_PROVENANCE),
        'clipNames':MOTION_CLIPS,
        'videoEncoding':'FFMPEG_MPEG4_LGPL_PATH' if ARGS.module=='video' else None,
        'runtimeVerified':False}


# Deterministic metadata on actual exported objects.
for obj in ASSET_OBJECTS:
    obj['vibeAssetId']=ARGS.asset_id
    obj['vibeProfile']=ARGS.profile
    obj['vibeStyleFamily']=FAMILY
    obj['vibeGenre']=ARGS.genre
    obj['vibeUnit']='meter'
    obj['vibePivot']='ground-centered'
    obj['vibeProjectOriginal']=(IMAGE_PROVENANCE['sourceLicense'].lower()=='project-original') if IMAGE_PROVENANCE else (SOURCE_PROVENANCE['license'].lower()=='project-original' if SOURCE_PROVENANCE else not (MODULE_PROVENANCE and MODULE_PROVENANCE['kind']=='human'))
    if IMAGE_PROVENANCE:
        obj['vibeSourceImageSha256']=IMAGE_PROVENANCE['inputSha256']
        obj['vibeSourceLicense']=IMAGE_PROVENANCE['sourceLicense']
    if SOURCE_PROVENANCE:
        obj['vibeSourceMeshSha256']=obj.get('vibeDerivedPartSourceSha256',SOURCE_PROVENANCE['sourceSha256'])
        obj['vibeSourceLicense']=SOURCE_PROVENANCE['license']

# Export only authored asset objects.
bpy.ops.object.select_all(action='DESELECT')
for obj in ASSET_OBJECTS:
    obj.select_set(True)
for rig in ASSET_ARMATURES:
    rig.select_set(True)
if ASSET_OBJECTS:
    bpy.context.view_layer.objects.active=ASSET_OBJECTS[0]

# 원본 GLB를 먼저 보존한 뒤 동일한 메시 데이터만 공유한다.
# 스케일·피벗·재질·UV·스무딩·노드 이름은 바꾸지 않는다.
master=ARGS.output/'master.glb'
bpy.ops.export_scene.gltf(filepath=str(master),export_format='GLB',use_selection=True,
    export_materials='EXPORT',export_extras=True,export_yup=True)
original_meshes=[obj.data for obj in ASSET_OBJECTS]
mesh_cache={}
reused_meshes=0
for obj in ([] if ASSET_ARMATURES else ASSET_OBJECTS):
    mesh=obj.data
    # 수치가 같은 기본 메시라도 표정, 정점 색상, 법선, 특수 속성이 다르면
    # GLB 결과가 달라진다. 검증하지 않은 채널은 합치지 않고 원본을 유지한다.
    if (mesh.shape_keys or mesh.has_custom_normals or len(mesh.color_attributes)
            or len(obj.vertex_groups) or any(slot.link!='DATA' for slot in obj.material_slots)):
        continue
    uv_names={layer.name for layer in mesh.uv_layers}
    if any(not attr.is_internal and attr.name not in uv_names
           and attr.name not in {'position','sharp_edge','sharp_face','material_index'}
           for attr in mesh.attributes):
        continue
    signature=json.dumps({
        'vertices':[list(v.co) for v in mesh.vertices],
        'edges':[(list(e.vertices),e.use_edge_sharp) for e in mesh.edges],
        'polygons':[(list(f.vertices),f.material_index,f.use_smooth) for f in mesh.polygons],
        'uv':[(layer.name,layer.active_render, [list(v.uv) for v in layer.data]) for layer in mesh.uv_layers],
        'activeUv':mesh.uv_layers.active.name if mesh.uv_layers.active else None,
        'materials':[m.name if m else None for m in mesh.materials]
    },sort_keys=True,separators=(',',':'))
    key=hashlib.sha256(signature.encode()).hexdigest()
    if key in mesh_cache:
        if mesh!=mesh_cache[key]:
            obj.data=mesh_cache[key]
            reused_meshes+=1
    else: mesh_cache[key]=mesh
optimized_meshes=[obj.data for obj in ASSET_OBJECTS]
glb=ARGS.output/'asset.glb'
bpy.ops.export_scene.gltf(filepath=str(glb),export_format='GLB',use_selection=True,
    export_materials='EXPORT',export_extras=True,export_yup=True)
# 압축이 이익이 없으면 원본 바이트를 유지한다. 품질을 낮춰 크기를 맞추지 않는다.
if ASSET_ARMATURES or glb.stat().st_size>master.stat().st_size:
    glb.write_bytes(master.read_bytes())
    for obj,mesh in zip(ASSET_OBJECTS,original_meshes): obj.data=mesh
    optimized_meshes=original_meshes[:]
    reused_meshes=0

# 통계물리 입력: 균일 표면 껍질의 면적 분포·관성. 정점 개수 가중치 금지.
# 실제 재료 밀도/마찰/복원계수 및 동적 안정성은 별도 관찰·실행 검증 대상이다.
def surface_distribution():
    area=0.;first=[0.,0.,0.];second=[0.]*9;orientation=[0.]*3;count=0;degenerate=0
    origin=[-BOUNDS_SIZE[0]/2,0.,-BOUNDS_SIZE[1]/2]
    for obj in ASSET_OBJECTS:
        obj.data.calc_loop_triangles()
        for triangle in obj.data.loop_triangles:
            points=[obj.matrix_world@obj.data.vertices[i].co for i in triangle.vertices]
            points=[[p.x,p.z,-p.y] for p in points]
            p=[[v[i]-origin[i] for i in range(3)] for v in points]
            a=[p[1][i]-p[0][i] for i in range(3)];b=[p[2][i]-p[0][i] for i in range(3)]
            cross=[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]]
            length=math.sqrt(sum(x*x for x in cross));weight=length/2
            if not weight>0: degenerate+=1;continue
            area+=weight;count+=1;total=[sum(v[i] for v in p) for i in range(3)]
            for i in range(3):
                first[i]+=weight*total[i]/3;orientation[i]+=weight*(cross[i]/length)**2
                for j in range(3): second[i*3+j]+=weight*(total[i]*total[j]+sum(v[i]*v[j] for v in p))/12
    if not area>0: raise RuntimeError('NATIVE_GLB_EMPTY_TRIANGLE_SURFACE')
    center=[v/area for v in first]
    covariance=[v/area-center[i//3]*center[i%3] for i,v in enumerate(second)]
    trace=covariance[0]+covariance[4]+covariance[8]
    return {'version':1,'status':'MEASURED_GEOMETRY','method':'EXACT_TRIANGLE_AREA_MOMENTS',
        'coordinateSystem':'GLTF_RIGHT_HANDED_Y_UP_METERS','massModel':'UNIFORM_SURFACE_SHELL_ONLY',
        'surfaceAreaM2':area,'centroidMeters':[v+origin[i] for i,v in enumerate(center)],
        'covarianceM2':covariance,'inertiaPerUnitMassM2':[(trace if i//3==i%3 else 0)-v for i,v in enumerate(covariance)],
        'normalAxisSecondMoment':[v/area for v in orientation],'triangleCount':count,'degenerateCount':degenerate,
        'physicalDensityKgM3':None,'friction':None,'restitution':None,'dynamicStabilityVerified':False}
physical_analysis=surface_distribution()


# 플랫폼 재질은 내보낸 GLB 값과 동기화한다. 텍스처 입력에 가려진
# Blender 소켓 기본색을 다시 곱하면 원본보다 어두워진다.
glb_bytes=glb.read_bytes()
glb_document=json.loads(glb_bytes[20:20+int.from_bytes(glb_bytes[12:16],'little')])
# 3D 제작 참고: Hunyuan3D 2.1 논문(arXiv:2506.15442)의 PBR 품질 검증 원리만 응용한다.
# 모델 가중치/코드/출력은 사용하지 않는다. 원본 라이선스는 대한민국 사용을 제외한다.
# 데이터 구조는 실제 내보낸 GLB에서 확인하며 임의로 완성된 3D 모델을 합성하지 않는다.
mesh_primitives=[part for mesh in glb_document.get('meshes',[]) for part in mesh.get('primitives',[])]
pbr_mesh_qa={
    'method':'EXPORTED_GLTF_GEOMETRY_AND_PBR_CHANNEL_INSPECTION',
    'meshCount':len(glb_document.get('meshes',[])),
    'primitiveCount':len(mesh_primitives),
    'normalAndUvPresent':all(all(k in p.get('attributes',{}) for k in ('POSITION','NORMAL','TEXCOORD_0')) for p in mesh_primitives),
    'materialIndexValid':all(isinstance(p.get('material'),int) and 0<=p['material']<len(glb_document.get('materials',[])) for p in mesh_primitives),
    'materialFactorsFinite':all(
        all(isinstance(v,(int,float)) and math.isfinite(v) and 0<=v<=1 for v in
            [*m.get('pbrMetallicRoughness',{}).get('baseColorFactor',[1,1,1,1]),
             m.get('pbrMetallicRoughness',{}).get('roughnessFactor',1),
             m.get('pbrMetallicRoughness',{}).get('metallicFactor',1)])
        for m in glb_document.get('materials',[])),
    'textureIndicesValid':all(isinstance(slot.get('index'),int)
        and 0<=slot['index']<len(glb_document.get('textures',[]))
        for m in glb_document.get('materials',[])
        for slot in (m.get('normalTexture'),m.get('occlusionTexture'),m.get('emissiveTexture'),
                     m.get('pbrMetallicRoughness',{}).get('baseColorTexture'),
                     m.get('pbrMetallicRoughness',{}).get('metallicRoughnessTexture')) if slot is not None),
    'sourceUvPreserved':all(obj.get('vibeUvMode')!='SOURCE_UV_PRESERVED' or bool(obj.data.uv_layers)
        for obj in ASSET_OBJECTS),
    'uvModes':{obj.name:obj.get('vibeUvMode') for obj in ASSET_OBJECTS},
    'sourceOriginalPreserved':True,
    'runtimeVerified':False
}
pbr_mesh_qa['visibleMaterialPresent']=any(m.get('alphaMode','OPAQUE')=='OPAQUE' or m.get('pbrMetallicRoughness',{}).get('baseColorFactor',[1,1,1,1])[3]>.01 for m in glb_document.get('materials',[]))
pbr_mesh_qa['pass']=pbr_mesh_qa['meshCount']>0 and pbr_mesh_qa['primitiveCount']>0 and all(
    pbr_mesh_qa[k] for k in ('normalAndUvPresent','materialIndexValid','materialFactorsFinite','textureIndicesValid','sourceUvPreserved','visibleMaterialPresent'))
if not pbr_mesh_qa['pass']:
    raise RuntimeError('NATIVE_GLB_PBR_GEOMETRY_CHANNELS_INVALID')
materials=[]
for index,mat in enumerate(glb_document.get('materials',[])):
    pbr=mat.get('pbrMetallicRoughness',{})
    rough=pbr.get('roughnessFactor',1);metal=pbr.get('metallicFactor',1)
    materials.append({'sourceMaterialIndex':index,'name':mat.get('name',f'material-{index}'),'baseColorFactor':pbr.get('baseColorFactor',[1,1,1,1]),
        'roughnessFactor':rough,'metallicFactor':metal,
        'web':{'metalness':metal,'roughness':rough,'colorSpace':'SRGB_BASE_COLOR_LINEAR_DATA'},
        'unity':{'metallic':metal,'smoothness':1-rough,'texturePacking':'METALLIC_R_SMOOTHNESS_A'},
        'roblox':{'metalness':metal,'roughness':rough,'texturePacking':'SEPARATE_GRAYSCALE_METALNESS_AND_ROUGHNESS','requires':'MeshPart_SurfaceAppearance_supported_import'}})
# 기존 geometrySurface와 2차 surfaceDistribution은 같은 삼각형 적분 결과를 공유한다.
# 모델 표면은 물리 질량·충돌 판정의 권위가 아니다.
geometry_surface={
    'areaSquareMeters':physical_analysis['surfaceAreaM2'],
    'centroidMeters':physical_analysis['centroidMeters'],
    'nonAuthoritative':True
}

application={'version':1,'masterSha256':hashlib.sha256(glb.read_bytes()).hexdigest(),
    'sourceUnits':'METERS','sourceUp':'Y','boundsSizeMeters':[BOUNDS_SIZE[0],BOUNDS_SIZE[2],BOUNDS_SIZE[1]],
    'pivot':'GROUND_CENTER','surfaceDistribution':physical_analysis,'style':STYLE,'genre':ARGS.genre,'subject':ARGS.subject,'materials':materials,'geometrySurface':geometry_surface,
    'imageToMesh':IMAGE_PROVENANCE,
    'openSourceModule':MODULE_PROVENANCE,
    'sourceMesh':SOURCE_PROVENANCE,
    'internalAsset':{'library':'VIBE_STUDIO_ASSET_UNIVERSE','assetId':ARGS.asset_id,
        'state':'PREPARED_NATIVE_QA_PENDING','providerPartitioned':False,
        'reauthoringAxes':['MESH','PBR_MATERIAL','RIG','MOTION','LOD'],
        'actualMaterialTransforms':sum(row['kind'].startswith('PBR_') for row in SOURCE_ENHANCEMENTS),
        'actualGeometryTransforms':sum(row['kind']=='VERIFIED_SOURCE_MESH_RECONSTRUCTION' for row in SOURCE_ENHANCEMENTS),
        'sourceProvenancePreserved':True,'originalImmutable':True,
        'nativeRuntimePromotionRequired':True},
    'pbrMeshQa':pbr_mesh_qa,
    'researchApplication':{
        'rigMo':{'reference':'https://openaccess.thecvf.com/content/CVPR2026/html/Zhang_RigMo_Unifying_Rig_and_Motion_Learning_for_Generative_Animation_CVPR_2026_paper.html','usedFor':'SKINNED_GLTF_HIERARCHY_REVIEW','modelRan':False},
        'physSkin':{'reference':'https://openaccess.thecvf.com/content/CVPR2026/html/Lei_PhysSkin_Real-Time_and_Generalizable_Physics-Based_Animation_via_Self-Supervised_Neural_Skinning_CVPR_2026_paper.html','usedFor':'RIG_AND_WEIGHT_VALIDATION','modelRan':False},
        'motionMaster':{'reference':'https://openaccess.thecvf.com/content/CVPR2026/html/Jiang_MotionMaster_Generalizable_Text-Driven_Motion_Generation_and_Editing_CVPR_2026_paper.html','usedFor':'NATIVE_CLIP_INVENTORY_AND_ACTION_SEQUENCE','modelRan':False},
        'phyMotion':{'reference':'https://arxiv.org/abs/2605.14269','usedFor':'SURFACE_PHYSICS_AND_CONTACT_REVIEW','modelRan':False},
        'hunyuan3d21':{'reference':'https://arxiv.org/abs/2506.15442','usedFor':'GLTF_PBR_MATERIAL_REVIEW_ONLY','modelRan':False,'modelLicenseRegionBlocked':'SOUTH_KOREA'},
        'trellis2':{'reference':'https://arxiv.org/abs/2512.14692','usedFor':'STRUCTURED_GEOMETRY_PBR_REFERENCE_ONLY','modelRan':False},
        'kaininja':{'reference':'https://arxiv.org/abs/2609.15659','usedFor':'MESH_PART_AND_RIG_PREPARATION_REFERENCE_ONLY','modelRan':False},
        'morph':{'reference':'https://openaccess.thecvf.com/content/ICCV2025/html/Li_Morph_A_Motion-free_Physics_Optimization_Framework_for_Human_Motion_Generation_ICCV_2025_paper.html','usedFor':'PHYSICS_CONTACT_QA_REFERENCE_ONLY','modelRan':False}
    },
    'target':ARGS.target,'nativeRuntimeVerified':False,'automaticPromotionAllowed':False,
    'importRequirements':['EXPLICIT_PROJECT_UNITS_PER_METER','PRESERVE_PIVOT_AND_HANDEDNESS_ONCE','MATERIAL_SLOT_NAME_MATCH','NATIVE_LIGHTING_AND_GAME_CAMERA_REVIEW','INDEPENDENT_COLLISION_AND_SPAWN_CONTACT']}
if not ASSET_ARMATURES and not MOTION_CLIPS:
    application['optimization']={'method':'EXACT_MESH_DATA_REUSE','originalFile':'master.glb',
        'originalSha256':hashlib.sha256(master.read_bytes()).hexdigest(),'originalBytes':master.stat().st_size,
        'deploymentBytes':glb.stat().st_size,'byteMeasurementScope':'SELECTED_GLB_PAYLOAD_ONLY',
        'deploymentBundleBytes':None,'reusedMeshCount':reused_meshes,'runtimeMemoryBytes':None,
        'loadingTimeMs':None,'drawCalls':None,'runtimeVerified':False}
(ARGS.output/'application.json').write_text(json.dumps(application,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')

# Preview stage is not part of the exported model.
bpy.ops.object.select_all(action='DESELECT')
bpy.ops.mesh.primitive_plane_add(size=18, location=(0,0,0))
floor=bpy.context.object
floor.name='PreviewFloor'
floor.data.materials.append(material('PreviewFloorMat',(.025,.03,.04),.82,.0))

world=bpy.data.worlds.new('PreviewWorld')
world.use_nodes=True
world.node_tree.nodes['Background'].inputs[0].default_value=(.018,.022,.03,1)
world.node_tree.nodes['Background'].inputs[1].default_value=.35
SCENE.world=world

def area(name, loc, energy, size, color):
    data=bpy.data.lights.new(name,'AREA'); data.energy=energy; data.shape='DISK'; data.size=size; data.color=color
    obj=bpy.data.objects.new(name,data); SCENE.collection.objects.link(obj); obj.location=loc
    direction=Vector((0,0,1.2))-obj.location
    obj.rotation_euler=direction.to_track_quat('-Z','Y').to_euler()

area('Key',(4.8,-5.0,6.4),950,5.2,(1.0,.82,.68))
area('Fill',(-4.2,-2.0,3.6),620,4.0,(.50,.68,1.0))
area('Rim',(0,4.3,5.0),720,3.0,(.65,.80,1.0))

cam_data=bpy.data.cameras.new('PreviewCamera')
cam=bpy.data.objects.new('PreviewCamera',cam_data); SCENE.collection.objects.link(cam)
target=Vector((0,0,BOUNDS_SIZE[2]*.5))
cam.location=target+Vector((1.5,-1.9,1.25))*max(BOUNDS_SIZE)
cam.rotation_euler=(target-Vector(cam.location)).to_track_quat('-Z','Y').to_euler()
cam_data.lens=52
SCENE.camera=cam

# GLB를 각각 다시 수입해 실제 내보내기 결과를 같은 카메라로 비교한다.
# Blender 내부 원본 씬만 비교하면 익스포터의 재질/좌표 손실을 놓칠 수 있다.
for obj in ASSET_OBJECTS: obj.hide_render=True
SCENE.render.image_settings.color_mode='RGBA'
SCENE.render.image_settings.color_depth='8'
preview_master=ARGS.output/'preview-master.png'
preview=ARGS.output/'preview.png'
rendered_pixels=[]
for source,destination in [(master,preview_master),(glb,preview)]:
    existing=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(source))
    imported=[obj for obj in bpy.data.objects if obj not in existing]
    try:
        bpy.context.view_layer.update()
        SCENE.render.filepath=str(destination)
        bpy.ops.render.render(write_still=True)
        image=bpy.data.images.load(str(destination),check_existing=False)
        pixels=array('f',[0.])*len(image.pixels)
        image.pixels.foreach_get(pixels)
        rendered_pixels.append(pixels)
        bpy.data.images.remove(image)
    finally:
        for obj in imported: bpy.data.objects.remove(obj,do_unlink=True)
# Reject an empty, fully transparent or out-of-camera asset even if both previews match.
existing=set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=str(glb))
coverage_objects=[obj for obj in bpy.data.objects if obj not in existing]
old_transparent=SCENE.render.film_transparent
old_floor_hidden=floor.hide_render
try:
    floor.hide_render=True
    SCENE.render.film_transparent=True
    coverage_path=ARGS.output/'preview-silhouette.png'
    SCENE.render.filepath=str(coverage_path)
    bpy.ops.render.render(write_still=True)
    coverage_image=bpy.data.images.load(str(coverage_path),check_existing=False)
    coverage_pixels=array('f',[0.])*len(coverage_image.pixels)
    coverage_image.pixels.foreach_get(coverage_pixels)
    foreground=sum(value>.05 for value in coverage_pixels[3::4])
    foreground_ratio=foreground/(len(coverage_pixels)//4)
    bpy.data.images.remove(coverage_image)
    application['imageVisibilityQa']={'method':'REIMPORTED_GLB_TRANSPARENT_FOREGROUND_MASK',
        'path':'preview-silhouette.png','sha256':hashlib.sha256(coverage_path.read_bytes()).hexdigest(),
        'foregroundPixels':foreground,'foregroundRatio':foreground_ratio,
        'pass':foreground_ratio>=.005,'runtimeVerified':False}
    if foreground_ratio<.005:
        raise RuntimeError('NATIVE_ASSET_PREVIEW_EMPTY_OR_INVISIBLE')
finally:
    floor.hide_render=old_floor_hidden
    SCENE.render.film_transparent=old_transparent
    for obj in coverage_objects: bpy.data.objects.remove(obj,do_unlink=True)
before_pixels,after_pixels=rendered_pixels
if not before_pixels or len(before_pixels)!=len(after_pixels): raise RuntimeError('OPTIMIZATION_RENDER_COMPARISON_MISSING')
max_pixel_error=max(abs(a-b) for a,b in zip(before_pixels,after_pixels))
render_comparison={'method':'REIMPORTED_GLB_SAME_CAMERA_RGBA','before':'preview-master.png','after':'preview.png','maxPixelError':max_pixel_error,'sampleCount':len(after_pixels)}
if 'optimization' in application:
    application['optimization']['previewComparison']=render_comparison
else:
    application['visualComparison']=render_comparison
if max_pixel_error>1e-5: raise RuntimeError('LOSSLESS_OPTIMIZATION_CHANGED_RENDER')
(ARGS.output/'application.json').write_text(json.dumps(application,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')

# 렌더: 이미지 기반 자산은 실제 GLB의 네 방향을 동일한 조명에서 추가 촬영한다.
# 이는 Blender 정적 증거이며 플랫폼 런타임 QA로 간주하지 않는다.
IMAGE_VIEW_OUTPUTS = []
SPRITE_ATLAS_EXPORT = None
if MODULE_PROVENANCE:
    old_camera = Vector(cam.location)
    existing = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(glb))
    imported = [obj for obj in bpy.data.objects if obj not in existing]
    try:
        for angle in (0, 90, 180, 270):
            radians = math.radians(angle)
            cam.location = target + Vector((1.8 * math.cos(radians), 1.8 * math.sin(radians), 1.20)) * max(BOUNDS_SIZE)
            cam.rotation_euler = (target - cam.location).to_track_quat('-Z', 'Y').to_euler()
            destination = ARGS.output / f'preview-angle-{angle:03d}.png'
            SCENE.render.filepath = str(destination)
            bpy.ops.render.render(write_still=True)
            if not destination.is_file() or destination.stat().st_size == 0:
                raise RuntimeError('IMAGE_TO_MESH_VIEW_RENDER_MISSING')
            IMAGE_VIEW_OUTPUTS.append(destination.name)
        # [기존 네이티브 제작기] 실제 CC0 3D 원본에서 모델 추론 없이 방향별 2D 시트를 생성.
        # 새 도형이나 가짜 레이어를 합성하지 않고 GLB 내보내기 결과를 재수입해 촬영한다.
        if ARGS.sprite_atlas:
            cell = 64 if 'PIXEL' in FAMILY or 'VOXEL' in FAMILY else 192
            padding = 4
            tile = cell + 2 * padding
            sheet_width, sheet_height = tile * 2, tile * 2
            pixels = array('f', [0.]) * (sheet_width * sheet_height * 4)
            old_resolution = (SCENE.render.resolution_x, SCENE.render.resolution_y)
            old_floor_hidden = floor.hide_render
            old_transparency = SCENE.render.film_transparent
            view_evidence = []
            try:
                SCENE.render.resolution_x = cell
                SCENE.render.resolution_y = cell
                SCENE.render.film_transparent = True
                floor.hide_render = True
                with tempfile.TemporaryDirectory(prefix='vibe-sprite-views-') as temp:
                    for index,angle in enumerate((0, 90, 180, 270)):
                        radians = math.radians(angle)
                        cam.location = target + Vector((1.8 * math.cos(radians), 1.8 * math.sin(radians), 1.20)) * max(BOUNDS_SIZE)
                        cam.rotation_euler = (target - cam.location).to_track_quat('-Z', 'Y').to_euler()
                        render_file = Path(temp) / f'view-{angle:03d}.png'
                        SCENE.render.filepath = str(render_file)
                        bpy.ops.render.render(write_still=True)
                        if not render_file.is_file() or render_file.stat().st_size < 100:
                            raise RuntimeError('SPRITE_ATLAS_VIEW_RENDER_MISSING')
                        frame_image = bpy.data.images.load(str(render_file), check_existing=False)
                        try:
                            if tuple(frame_image.size) != (cell, cell):
                                raise RuntimeError('SPRITE_ATLAS_VIEW_SIZE_INVALID')
                            frame = array('f', [0.]) * len(frame_image.pixels)
                            frame_image.pixels.foreach_get(frame)
                        finally:
                            bpy.data.images.remove(frame_image)
                        visible = sum(a > .05 for a in frame[3::4])
                        ratio = visible / (cell * cell)
                        if ratio < .005 or ratio > .97:
                            raise RuntimeError('SPRITE_ATLAS_VIEW_INVISIBLE_OR_FULL_FRAME')
                        x0 = (index % 2) * tile + padding
                        y0 = (index // 2) * tile + padding
                        for y in range(cell):
                            source = 4 * y * cell
                            destination = 4 * ((y0 + y) * sheet_width + x0)
                            pixels[destination:destination + 4 * cell] = frame[source:source + 4 * cell]
                        view_evidence.append({'angleDegrees':angle,'cell':[x0,y0,cell,cell],
                                              'foregroundRatio':ratio,
                                              'sourceImageSha256':hashlib.sha256(render_file.read_bytes()).hexdigest()})
                atlas_path = ARGS.output / 'sprite-atlas.png'
                atlas = bpy.data.images.new('VibeVerifiedSourceSpriteAtlas',
                                            width=sheet_width,height=sheet_height,alpha=True)
                try:
                    atlas.pixels.foreach_set(pixels)
                    atlas.file_format = 'PNG'
                    atlas.filepath_raw = str(atlas_path)
                    atlas.save()
                finally:
                    bpy.data.images.remove(atlas)
                if not atlas_path.is_file() or atlas_path.stat().st_size < 256:
                    raise RuntimeError('SPRITE_ATLAS_EXPORT_MISSING')
                SPRITE_ATLAS_EXPORT = {
                    'path':atlas_path.name,'sha256':hashlib.sha256(atlas_path.read_bytes()).hexdigest(),
                    'sourceGlbSha256':hashlib.sha256(glb.read_bytes()).hexdigest(),
                    'sourceMeshSha256':SOURCE_PROVENANCE['sourceSha256'],
                    'sourceLibraryAssetId':ARGS.library_parent_id,
                    'sourceLicense':SOURCE_PROVENANCE['license'],
                    'styleFamily':FAMILY,'size':[sheet_width,sheet_height],
                    'tileSize':[tile,tile],'cellSize':[cell,cell],
                    'sampling':'NEAREST' if cell == 64 else 'BILINEAR_WITH_ALPHA',
                    'frames':view_evidence,'animationClips':[],
                    'productionMethod':'REIMPORTED_CC0_GLB_FOUR_VIEW_BLENDER_RENDER',
                    'externalAiModelUsed':False,'sourceFileImmutable':True,
                    'engineRuntimeBound':False,'runtimeVerified':False
                }
            finally:
                SCENE.render.resolution_x, SCENE.render.resolution_y = old_resolution
                SCENE.render.film_transparent = old_transparency
                floor.hide_render = old_floor_hidden

    finally:
        cam.location = old_camera
        cam.rotation_euler = (target - cam.location).to_track_quat('-Z', 'Y').to_euler()
        for obj in imported:
            bpy.data.objects.remove(obj, do_unlink=True)

# 영상: Blender로 실제 생성한 연속 프레임을 별도 FFmpeg 프로세스로 MP4로 인코딩한다.
# 영상과 NLA/키프레임은 모두 시각 연출이다. 게임 플랫폼의 런타임 애니 QA로 승격하지 않는다.
VIDEO_EXPORT = None
if ARGS.module in ('video','animation'):
    output_video=ARGS.output/'preview-motion.mp4'
    old_resolution=(SCENE.render.resolution_x,SCENE.render.resolution_y)
    old_frame=SCENE.frame_current
    old_camera=Vector(cam.location)
    old_focal_length=cam_data.lens
    shot_quality=ARGS.cinematic_quality
    video_resolution=640 if shot_quality=='high' else 320
    video_style=ARGS.cinematic_style
    # 인트로 월드 소개 → 동작 연출 → 클로즈업. 세 컷 모두 실제 GLB를 재수입해 렌더한다.
    SHOT_PLAN=[
        {'name':'ESTABLISHING','start':0,'end':8,'focal':38,'radius':2.8,'elevation':1.35,'key':920},
        {'name':'ACTION_REVEAL','start':8,'end':16,'focal':56,'radius':2.05,'elevation':1.05,'key':1080},
        {'name':'SIGNATURE_CLOSEUP','start':16,'end':24,'focal':76,'radius':1.60,'elevation':0.90,'key':1190},
    ]
    old_key_energy=bpy.data.objects['Key'].data.energy
    imported=[]
    try:
        SCENE.render.resolution_x=video_resolution
        SCENE.render.resolution_y=video_resolution
        SCENE.render.image_settings.file_format='PNG'
        existing=set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(glb))
        imported=[obj for obj in bpy.data.objects if obj not in existing]
        if not any(obj.type=='MESH' for obj in imported):
            raise RuntimeError('VIDEO_REIMPORTED_SOURCE_GLB_MISSING_MESH')
        with tempfile.TemporaryDirectory(prefix='vibe-video-frames-') as video_work:
            frames_dir=Path(video_work)
            for idx in range(24):
                frame=idx+1
                SCENE.frame_set(frame)
                shot=next(plan for plan in SHOT_PLAN if plan['start']<=idx<plan['end'])
                t=(idx-shot['start'])/max(1,shot['end']-shot['start']-1)
                smooth=t*t*(3-2*t)
                base_angle=(0.16 if shot['name']=='ESTABLISHING' else 1.05 if shot['name']=='ACTION_REVEAL' else -0.48)
                angle=base_angle+smooth*(0.30 if shot['name']=='ESTABLISHING' else 0.68 if shot['name']=='ACTION_REVEAL' else 0.18)
                cam_data.lens=shot['focal']
                cam.location=target+Vector((shot['radius']*math.cos(angle),
                    shot['radius']*math.sin(angle),shot['elevation']))*max(BOUNDS_SIZE)
                cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
                bpy.data.objects['Key'].data.energy=shot['key']*(1.20 if video_style=='dramatic' else 1.0)
                SCENE.render.filepath=str(frames_dir/f'frame-{idx:03d}.png')
                bpy.ops.render.render(write_still=True)
                if not Path(SCENE.render.filepath).is_file() or Path(SCENE.render.filepath).stat().st_size<=1024:
                    raise RuntimeError('VIDEO_BLENDER_FRAME_RENDER_MISSING')
            ffmpeg=os.environ.get('VIBE_FFMPEG_BINARY','ffmpeg')
            command=[ffmpeg,'-hide_banner','-loglevel','error','-nostdin','-y',
                     '-framerate','12','-i',str(frames_dir/'frame-%03d.png'),
                     '-frames:v','24','-c:v','mpeg4','-qscale:v','3',
                     '-pix_fmt','yuv420p','-movflags','+faststart',str(output_video)]
            try:
                subprocess.run(command,check=True,stdout=subprocess.DEVNULL,
                               stderr=subprocess.PIPE,timeout=65)
            except (OSError,subprocess.CalledProcessError,subprocess.TimeoutExpired) as exc:
                raise RuntimeError('VIDEO_FFMPEG_ENCODER_EXECUTION_FAILED') from exc
        if not output_video.is_file() or output_video.stat().st_size<1024:
            raise RuntimeError('VIDEO_FFMPEG_MP4_OUTPUT_MISSING')
        VIDEO_EXPORT={'source':'https://ffmpeg.org',
            'license':'LGPL-2.1-or-later-or-GPL-depending-on-build',
            'path':'preview-motion.mp4','sha256':hashlib.sha256(output_video.read_bytes()).hexdigest(),
            'frames':24,'fps':12,'resolution':[video_resolution,video_resolution],
            'cinematicStyle':video_style,'cinematicQuality':shot_quality,
            'shotPlan':[{'name':row['name'],'frameStart':row['start'],'frameEnd':row['end']-1,
                         'focalLengthMm':row['focal']} for row in SHOT_PLAN],
            'format':'MP4','codec':'MPEG4',
            'sourceGlbSha256':hashlib.sha256(glb.read_bytes()).hexdigest(),
            'motionClips':MOTION_CLIPS,'actualFramesRendered':True,'runtimeVerified':False}
    finally:
        SCENE.render.resolution_x,SCENE.render.resolution_y=old_resolution
        SCENE.frame_set(old_frame)
        bpy.data.objects['Key'].data.energy=old_key_energy
        cam_data.lens=old_focal_length
        cam.location=old_camera
        cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
        for obj in imported:
            bpy.data.objects.remove(obj,do_unlink=True)

source_hash=hashlib.sha256(Path(__file__).read_bytes()).hexdigest()
artifact_hash=hashlib.sha256(glb.read_bytes()).hexdigest()
preview_hash=hashlib.sha256(preview.read_bytes()).hexdigest()
evidence={
    'version':1,
    'assetId':ARGS.asset_id,
    'profile':ARGS.profile,
    'subject':ARGS.subject,
    'styleFamily':FAMILY,
    'styleExpression':STYLE,
    'genre':ARGS.genre,
    'boundsSizeMeters':application['boundsSizeMeters'],
    'geometrySurface':geometry_surface,
    'triangleCount':sum(sum(len(face.vertices)-2 for face in obj.data.polygons) for obj in ASSET_OBJECTS),
    'uvLayersVerified':all(bool(obj.data.uv_layers) for obj in ASSET_OBJECTS),
    'materialApplicationFile':'application.json',
    'family':('CHARACTER' if ARGS.profile=='character' or MODULE_PROVENANCE and MODULE_PROVENANCE['kind']=='human'
              else 'CREATURE' if ARGS.profile=='creature' else 'BUILDING' if ARGS.profile=='building'
              else 'ENVIRONMENT' if ARGS.profile in ('background','environment')
              else 'WEAPON' if ARGS.profile in ('item','weapon') else 'PROP'),
    'generator':'assets/native-authoring/build-game-visual.py',
    'sourceHash':source_hash,
    'artifactHash':artifact_hash,
    'previewHash':preview_hash,
    'license':IMAGE_PROVENANCE['sourceLicense'] if IMAGE_PROVENANCE else SOURCE_PROVENANCE['license'] if SOURCE_PROVENANCE else 'CC0' if MODULE_PROVENANCE and MODULE_PROVENANCE['kind']=='human' else 'project-original',
    'imageToMesh':IMAGE_PROVENANCE,
    'openSourceModule':MODULE_PROVENANCE,
    'sourceMesh':SOURCE_PROVENANCE,
    'meshReconstruction':RECONSTRUCTION_EVIDENCE,
    'internalAsset':application['internalAsset'],
    'pbrMeshQa':pbr_mesh_qa,
    'researchApplication':application['researchApplication'],
    'multiViewPreview':IMAGE_VIEW_OUTPUTS,
    'spriteAtlas':SPRITE_ATLAS_EXPORT,
    'videoExport':VIDEO_EXPORT,
    'motionClips':MOTION_CLIPS,
    'targetPlatforms':[ARGS.target.upper()],
    'runtimeVerificationState':'STATIC_BLENDER_QA_PASS_NATIVE_RUNTIME_PENDING',
    'productionVerified':False,
    'companyPromotionEligible':False,
    'meshObjectCount':len(ASSET_OBJECTS),
    'surfaceDistribution':physical_analysis,
    **({'optimization':application['optimization']} if 'optimization' in application else {}),
    'outputs':['asset.glb','master.glb','preview.png','preview-master.png','preview-silhouette.png','application.json','evidence.json',*IMAGE_VIEW_OUTPUTS,*(['sprite-atlas.png'] if SPRITE_ATLAS_EXPORT else []),*(['preview-motion.mp4'] if VIDEO_EXPORT else [])]
}
(ARGS.output/'evidence.json').write_text(json.dumps(evidence,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print('VIBE_NATIVE_GAME_ASSET='+ARGS.asset_id)
print('VIBE_NATIVE_GAME_ASSET_PROFILE='+ARGS.profile)
print('VIBE_NATIVE_GAME_ASSET_TARGET='+ARGS.target)
if BUILDING_SPEC is not None:
    # 기존 독립 QA가 원본과 영수증을 연결할 때 사용할 후보 해시. PASS 표식이 아니다.
    print('VIBE_BUILDING_CANDIDATE_ASSET_SHA256='+artifact_hash)
    print('VIBE_BUILDING_CANDIDATE_RECEIPT_SHA256='+hashlib.sha256((ARGS.output/'evidence.json').read_bytes()).hexdigest())
