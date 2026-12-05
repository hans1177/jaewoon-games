// 파일명: assets/vibe-motion-director.js
// 역할: GRAPHICS_PRODUCTION 내부에서 모션 부품을 조합·선택·변형·검증한다.
// 주의: 데미지/히트박스/쿨다운/콤보 판정/이동 권한은 게임플레이 시스템 소유다.

// 임포트: 자산과 모션이 같은 스타일 원본을 사용한다.
import {ASSET_STYLE_PROFILES,createStyleBible} from './vibe-studio-asset-universe.js';

const freezeList = value => Object.freeze([...(Array.isArray(value) ? value : [])]);
const text = value => String(value ?? '').trim();
const upper = value => text(value).toUpperCase();
const unique = values => [...new Set((values || []).map(text).filter(Boolean))];
const clamp = (value,min,max) => Math.max(min,Math.min(max,Number(value)||0));

export const MOTION_DIRECTOR_TARGET='HIGH_END_COMPOSABLE_MOTION_DIRECTOR';
// 작성자가 제공한 연습용 교재다. 런타임에서 검증된 학습 기록이나 모델 가중치가 아니다.
export function createRobloxWalkTeachingRecipe(unit={}){
  if(!unit||typeof unit!=='object')return null;
  const objectId=text(unit.objectId),slug=objectId.replace(/^roblox-world-ghost-/,'');
  if(unit.scope!=='INTERNAL_ASSET_LIBRARY'||!objectId.startsWith('roblox-world-ghost-')||
    !/^[a-z0-9]+(?:-[a-z0-9]+)*$/.test(slug)||unit.clipId!=='walk'||unit.sourcePath!=='init.luau')return null;
  return Object.freeze({
    id:'ROBLOX_WALK_TEACHER_V1',provenance:'TEACHER_AUTHORED',status:'PRACTICE_ONLY',
    runtimeVerified:false,productionVerified:false,gameplayAuthority:false,
    objectId,clipId:'walk',
    use:'Adapt only applicable lessons inside the bound Motion.walk sourceWindow. Keep lockedSource, preservedAxes, existing rate/duration, rig names and non-target form branches. Diagnose from source first; visual improvement still needs native observation.',
    lessons:freezeList([
      Object.freeze({axis:'POSE_AND_STAGING',cause:'Equal motion on every joint hides the support leg and silhouette.',repair:'Keep the existing form and pose helper. Stage torso lean over the support side; use a smaller opposing shoulder rotation. Keep the head readable. Preserve floating, wheel, bound, serpent and multi-leg behavior; never paste a biped gait over them.'}),
      Object.freeze({axis:'WEIGHT_AND_BALANCE',cause:'Independent bob frequencies drift away from the stepping rhythm.',repair:'Derive gait-related sway and bob from the existing phase. A two-step bob uses cos(2*phase); torso sway uses sin(phase). These are visual cues, not a center-of-mass or ground-contact solution. Keep separate breathing only if the existing blend/loop contract allows it.'}),
      Object.freeze({axis:'JOINT_ARCS_AND_SPACING',cause:'A clipped sine lift has a velocity corner at contact.',repair:'For a compatible swing envelope use max(0,sin(phase)) squared: height and first derivative meet zero at either contact boundary. Opposite legs use phase+pi. Fit amplitude and local axis to the existing rig; do not add unknown knee bones.'}),
      Object.freeze({axis:'CONTACT_AND_CONSTRAINTS',cause:'A local foot offset cannot lock a foot in world space.',repair:'Use the zero-lift half-cycle as an intended stance interval only. Measure world-space foot drift and floor penetration on the actual moving rig. Let the existing root/IK owner resolve contact; never change root movement or claim planting from this envelope alone.'}),
      Object.freeze({axis:'OVERLAP_AND_SETTLE',cause:'All joints reversing together looks rigid.',repair:'Use a small bounded phase delay for an existing tail, sleeve or head channel; reduce distal amplitude as needed. Delay means phase-lag in radians, not an accumulating offset. Keep sampling a pure function of time so frame order cannot change the result.'}),
      Object.freeze({axis:'LOOP_AND_TRANSITION',cause:'Position matching alone can still leave a velocity snap.',repair:'For periodic gait channels compare poses and finite-difference velocities at 0 and T=2*pi/rate, including nearby samples. Do not modulo Euler angles into a discontinuity. Inspect the existing idle/walk transition and blends in-engine; source continuity alone is not native QA.'})
    ]),
    example:Object.freeze({
      contract:'Luau scalar example; phase is the EXISTING time*rate in radians. Insert selected expressions in the existing function, then feed only compatible existing pose channels. Coefficients are starting points, not verified rig values. No shared helper, new file, root edit or replacement of the entire motion is required.',
      source:[
        'local leftSwing = math.max(0, math.sin(phase))',
        'local rightSwing = math.max(0, math.sin(phase + math.pi))',
        'local leftLift = 0.06 * leftSwing * leftSwing',
        'local rightLift = 0.06 * rightSwing * rightSwing',
        'local torsoSway = 0.025 * math.sin(phase)',
        'local torsoBob = 0.015 * (1 - math.cos(2 * phase))',
        'local shoulderCounter = -0.6 * torsoSway',
        'local followThrough = 0.035 * math.sin(phase - 0.25)'
      ].join('\n')
    }),
    exercise:'Choose the weakest applicable axis; make a real executable before/after edit in its responsible pose channel. Use the existing six-axis motionRepairReport; preserve only predeclared sound axes. Renaming constants, adding unused helpers, or returning this lesson text is not a source refinement.',
    checks:freezeList(['Sample the full existing cycle and contact boundaries; all original bones retain finite bounded x/y/z/rx/ry/rz and Root stays unchanged.','Sample times in reverse order too: identical inputs must yield identical poses.','On native same-camera/speed before-after captures inspect silhouette, support, foot drift, penetration, overlap and the loop/transition. Record uncertainty; do not self-promote to VERIFIED.'])
  });
}

export const ROBLOX_CHARACTER_MOTION_FAILURE='CHARACTER_MOTION_MANNEQUIN';
export const ROBLOX_ACTOR_CLASSES=Object.freeze(['PLAYER','HUMANOID_NPC','CREATURE']);
export const ROBLOX_MOTION_SOURCE_PRIORITY=Object.freeze([
  'VERIFIED_SAME_GAME_SAME_ARCHETYPE_MOTION',
  'VERIFIED_COMPATIBLE_COMPANY_MOTION_LIBRARY',
  'LICENSE_VERIFIED_REPOSITORY_MOTION',
  'LICENSE_VERIFIED_EXTERNAL_MOTION_WITH_PROVENANCE',
  'SAFE_RETARGET_AND_CLEANUP',
  'VERIFIED_CC0_SOURCE_NATIVE_ADAPTATION_REQUIRED'
]);

export const DUEL_COMBAT_MOTION_TARGET='RESPONSIVE_DUEL_ARENA_COMBAT';

export const DUEL_COMBAT_REQUIRED_ROLES=Object.freeze([
  'READY_STANCE','COMBAT_LOCOMOTION','LIGHT_COMBO','HEAVY_ATTACK','GAP_CLOSER','AERIAL_ATTACK',
  'GUARD','PARRY_OR_COUNTER','DODGE','HIT_REACTION','KNOCKDOWN','GET_UP','FINISHER'
]);

const freezeCombatPack=pack=>Object.freeze(Object.fromEntries(
  Object.entries(pack).map(([key,value])=>[key,Array.isArray(value)?freezeList(value):value])
));

const DUEL_REACTION_MOTIONS=freezeList([
  'HIT_FRONT_LIGHT','HIT_LEFT_LIGHT','HIT_RIGHT_LIGHT','HIT_BACK_LIGHT',
  'HIT_FRONT_HEAVY','COUNTER_HIT','GUARD_BREAK','LAUNCH_REACTION',
  'WALL_HIT','KNOCKDOWN'
]);

const DUEL_RECOVERY_MOTIONS=freezeList([
  'COMBAT_GET_UP','TECH_ROLL_LEFT','TECH_ROLL_RIGHT','WALL_RECOVERY'
]);

export const WEAPON_COMBAT_MOTION_PACKS=Object.freeze({
  UNARMED:freezeCombatPack({
    stance:['FIGHT_IDLE','ORTHODOX_GUARD','SOUTHPAW_GUARD'],
    footwork:['COMBAT_STEP_FORWARD','COMBAT_STEP_BACK','CIRCLE_LEFT','CIRCLE_RIGHT','DASH_FORWARD','DASH_BACK'],
    lightCombo:['JAB','CROSS','HOOK'],
    heavy:['UPPERCUT','OVERHAND','SPINNING_BACK_KICK'],
    gapCloser:['BURST_STEP_PUNCH','FLYING_KNEE'],
    aerial:['JUMP_FRONT_KICK','AERIAL_PUNCH'],
    defense:['HIGH_GUARD','LOW_GUARD','SLIP_LEFT','SLIP_RIGHT','PARRY_COUNTER'],
    finisher:['UNARMED_COMBO_ENDER','UNARMED_FINISHER']
  }),
  KATANA:freezeCombatPack({
    stance:['KATANA_CHUDAN_READY','KATANA_HIGH_READY','KATANA_DRAW_READY'],
    footwork:['KATANA_STEP_FORWARD','KATANA_STEP_BACK','KATANA_CIRCLE_LEFT','KATANA_CIRCLE_RIGHT'],
    lightCombo:['KATANA_DIAGONAL_CUT_R','KATANA_DIAGONAL_CUT_L','KATANA_HORIZONTAL_CUT'],
    heavy:['KATANA_OVERHEAD_CUT','KATANA_DRAW_CUT'],
    gapCloser:['KATANA_DASH_CUT','KATANA_LUNGE_THRUST'],
    aerial:['KATANA_AERIAL_CUT','KATANA_FALLING_CUT'],
    defense:['KATANA_GUARD','KATANA_DEFLECT','KATANA_PARRY_COUNTER'],
    finisher:['KATANA_COMBO_ENDER','KATANA_FINISHER']
  }),
  ONE_HAND_SWORD:freezeCombatPack({
    stance:['SWORD_READY','SWORD_HIGH_GUARD'],
    footwork:['SWORD_STEP_FORWARD','SWORD_STEP_BACK','SWORD_STRAFE_LEFT','SWORD_STRAFE_RIGHT'],
    lightCombo:['SWORD_SLASH_R','SWORD_SLASH_L','SWORD_THRUST'],
    heavy:['SWORD_HEAVY_SLASH','SWORD_OVERHEAD_CHOP'],
    gapCloser:['SWORD_DASH_SLASH','SWORD_LUNGE'],
    aerial:['SWORD_AERIAL_SLASH','SWORD_FALLING_THRUST'],
    defense:['SWORD_GUARD','SWORD_PARRY','SWORD_RIPOSTE'],
    finisher:['SWORD_COMBO_ENDER','SWORD_FINISHER']
  }),
  DUAL_BLADE:freezeCombatPack({
    stance:['DUAL_BLADE_READY','DUAL_BLADE_CROSS_GUARD'],
    footwork:['DUAL_BLADE_RUSH','DUAL_BLADE_BACKSTEP','DUAL_BLADE_CIRCLE'],
    lightCombo:['DUAL_BLADE_SLASH_R','DUAL_BLADE_SLASH_L','DUAL_BLADE_CROSS_CUT'],
    heavy:['DUAL_BLADE_SPIN_CUT','DUAL_BLADE_HEAVY_CROSS'],
    gapCloser:['DUAL_BLADE_DASH_CROSS','DUAL_BLADE_RUSH_STAB'],
    aerial:['DUAL_BLADE_AERIAL_CROSS','DUAL_BLADE_DIVE_CUT'],
    defense:['DUAL_BLADE_CROSS_BLOCK','DUAL_BLADE_DEFLECT','DUAL_BLADE_COUNTER'],
    finisher:['DUAL_BLADE_COMBO_ENDER','DUAL_BLADE_FINISHER']
  }),
  TWO_HAND_SWORD:freezeCombatPack({
    stance:['GREATSWORD_READY','GREATSWORD_SHOULDER_READY'],
    footwork:['GREATSWORD_STEP_FORWARD','GREATSWORD_STEP_BACK','GREATSWORD_PIVOT'],
    lightCombo:['GREATSWORD_SWEEP_R','GREATSWORD_SWEEP_L','GREATSWORD_RISING_CUT'],
    heavy:['GREATSWORD_OVERHEAD_SMASH','GREATSWORD_CHARGED_CLEAVE'],
    gapCloser:['GREATSWORD_RUNNING_CLEAVE','GREATSWORD_LUNGE'],
    aerial:['GREATSWORD_JUMP_SMASH','GREATSWORD_FALLING_CLEAVE'],
    defense:['GREATSWORD_BLOCK','GREATSWORD_BRACE','GREATSWORD_COUNTER_CLEAVE'],
    finisher:['GREATSWORD_COMBO_ENDER','GREATSWORD_FINISHER']
  }),
  DAGGER:freezeCombatPack({
    stance:['DAGGER_READY','DAGGER_REVERSE_GRIP_READY'],
    footwork:['DAGGER_QUICK_STEP','DAGGER_BACKSTEP','DAGGER_SIDE_STEP'],
    lightCombo:['DAGGER_STAB_R','DAGGER_SLASH_L','DAGGER_DOUBLE_STAB'],
    heavy:['DAGGER_HEAVY_STAB','DAGGER_SPIN_SLASH'],
    gapCloser:['DAGGER_DASH_STAB','DAGGER_LUNGE'],
    aerial:['DAGGER_AERIAL_STAB','DAGGER_DIVE_STAB'],
    defense:['DAGGER_DEFLECT','DAGGER_EVADE','DAGGER_COUNTER_STAB'],
    finisher:['DAGGER_COMBO_ENDER','DAGGER_FINISHER']
  }),
  SPEAR:freezeCombatPack({
    stance:['SPEAR_READY','SPEAR_LOW_READY'],
    footwork:['SPEAR_STEP_FORWARD','SPEAR_STEP_BACK','SPEAR_CIRCLE'],
    lightCombo:['SPEAR_THRUST','SPEAR_SWEEP','SPEAR_REVERSE_SWEEP'],
    heavy:['SPEAR_HEAVY_THRUST','SPEAR_OVERHEAD_SLAM'],
    gapCloser:['SPEAR_DASH_THRUST','SPEAR_VAULT_STRIKE'],
    aerial:['SPEAR_AERIAL_THRUST','SPEAR_FALLING_STAB'],
    defense:['SPEAR_GUARD','SPEAR_DEFLECT','SPEAR_COUNTER_THRUST'],
    finisher:['SPEAR_COMBO_ENDER','SPEAR_FINISHER']
  }),
  AXE:freezeCombatPack({
    stance:['AXE_READY','AXE_HIGH_READY'],
    footwork:['AXE_STEP_FORWARD','AXE_STEP_BACK','AXE_PIVOT'],
    lightCombo:['AXE_CHOP_R','AXE_CHOP_L','AXE_HOOK_CUT'],
    heavy:['AXE_OVERHEAD_CHOP','AXE_HEAVY_CLEAVE'],
    gapCloser:['AXE_RUNNING_CHOP','AXE_LUNGE_CLEAVE'],
    aerial:['AXE_JUMP_CHOP','AXE_FALLING_CLEAVE'],
    defense:['AXE_BLOCK','AXE_HOOK_PARRY','AXE_COUNTER_CHOP'],
    finisher:['AXE_COMBO_ENDER','AXE_FINISHER']
  }),
  HAMMER:freezeCombatPack({
    stance:['HAMMER_READY','HAMMER_SHOULDER_READY'],
    footwork:['HAMMER_STEP_FORWARD','HAMMER_STEP_BACK','HAMMER_HEAVY_PIVOT'],
    lightCombo:['HAMMER_SWING_R','HAMMER_SWING_L','HAMMER_BODY_SMASH'],
    heavy:['HAMMER_OVERHEAD_SMASH','HAMMER_GROUND_SMASH'],
    gapCloser:['HAMMER_RUSH_SMASH','HAMMER_LEAP_SMASH'],
    aerial:['HAMMER_AERIAL_SMASH','HAMMER_FALLING_CRUSH'],
    defense:['HAMMER_BRACE','HAMMER_BLOCK','HAMMER_COUNTER_SMASH'],
    finisher:['HAMMER_COMBO_ENDER','HAMMER_FINISHER']
  }),
  STAFF_OR_WAND:freezeCombatPack({
    stance:['STAFF_READY','STAFF_CAST_READY'],
    footwork:['STAFF_STEP_FORWARD','STAFF_STEP_BACK','STAFF_CIRCLE'],
    lightCombo:['STAFF_STRIKE_R','STAFF_STRIKE_L','STAFF_THRUST'],
    heavy:['STAFF_HEAVY_SWEEP','STAFF_GROUND_SLAM'],
    gapCloser:['STAFF_DASH_THRUST','STAFF_SPIN_ENTRY'],
    aerial:['STAFF_AERIAL_SWEEP','STAFF_FALLING_STRIKE'],
    defense:['STAFF_GUARD','STAFF_DEFLECT','STAFF_COUNTER'],
    finisher:['STAFF_COMBO_ENDER','STAFF_FINISHER']
  }),
  SHIELD_SWORD:freezeCombatPack({
    stance:['SHIELD_SWORD_READY','SHIELD_HIGH_GUARD'],
    footwork:['SHIELD_ADVANCE','SHIELD_RETREAT','SHIELD_CIRCLE'],
    lightCombo:['SWORD_SHORT_SLASH','SHIELD_BASH','SWORD_SHORT_THRUST'],
    heavy:['SHIELD_HEAVY_BASH','SWORD_SHIELD_HEAVY_CUT'],
    gapCloser:['SHIELD_CHARGE','SWORD_SHIELD_LUNGE'],
    aerial:['SWORD_SHIELD_AERIAL_CUT'],
    defense:['SHIELD_BLOCK','SHIELD_PARRY','SHIELD_COUNTER_BASH'],
    finisher:['SHIELD_SWORD_COMBO_ENDER','SHIELD_SWORD_FINISHER']
  }),
  BOW:freezeCombatPack({
    stance:['BOW_READY','BOW_AIM_IDLE'],
    footwork:['BOW_STRAFE_LEFT','BOW_STRAFE_RIGHT','BOW_BACKSTEP'],
    lightCombo:['BOW_QUICK_DRAW','BOW_QUICK_SHOT'],
    heavy:['BOW_POWER_DRAW','BOW_CHARGED_SHOT'],
    gapCloser:['BOW_SLIDE_SHOT','BOW_DASH_SHOT'],
    aerial:['BOW_JUMP_SHOT','BOW_FALLING_SHOT'],
    defense:['BOW_EVADE_LEFT','BOW_EVADE_RIGHT','BOW_COUNTER_SHOT'],
    finisher:['BOW_FINISHER_SHOT']
  }),
  FIREARM:freezeCombatPack({
    stance:['FIREARM_READY','FIREARM_AIM_IDLE'],
    footwork:['FIREARM_STRAFE_LEFT','FIREARM_STRAFE_RIGHT','FIREARM_BACKSTEP'],
    lightCombo:['FIREARM_QUICK_SHOT','FIREARM_DOUBLE_TAP'],
    heavy:['FIREARM_AIMED_SHOT','FIREARM_POWER_SHOT'],
    gapCloser:['FIREARM_SLIDE_SHOT','FIREARM_DASH_SHOT'],
    aerial:['FIREARM_JUMP_SHOT','FIREARM_FALLING_SHOT'],
    defense:['FIREARM_EVADE_LEFT','FIREARM_EVADE_RIGHT','FIREARM_COUNTER_SHOT'],
    finisher:['FIREARM_FINISHER_SHOT']
  }),
  // 무기별 실제 리그 클립이 아닌 동작 의미·접촉 부위 원본 슬롯.
  RAPIER:freezeCombatPack({
    stance:['RAPIER_DUEL_POINT','RAPIER_ALERT_READY'],
    footwork:['RAPIER_ADVANCE','RAPIER_RETREAT','RAPIER_PIVOT'],
    lightCombo:['RAPIER_FEINT_STAB','RAPIER_STRAIGHT_THRUST','RAPIER_WRIST_CUT'],
    heavy:['RAPIER_PIERCING_LUNGE','RAPIER_PRECISION_FLECHE'],
    gapCloser:['RAPIER_ENTRY_FEINT_STAB','RAPIER_ENTRY_STRAIGHT_THRUST'],
    aerial:['RAPIER_AIR_STRAIGHT_THRUST','RAPIER_FALLING_PIERCING_LUNGE'],
    defense:['RAPIER_POINT_DEFLECT','RAPIER_DUEL_PARRY','RAPIER_EVADE'],
    finisher:['RAPIER_CHAIN_ENDER','RAPIER_FINISHER']
  }),
  SABER:freezeCombatPack({
    stance:['SABER_CURVED_GUARD','SABER_ALERT_READY'],
    footwork:['SABER_ADVANCE','SABER_RETREAT','SABER_PIVOT'],
    lightCombo:['SABER_DRAW_CUT','SABER_RISING_SLASH','SABER_REVERSE_SLASH'],
    heavy:['SABER_HEAVY_CRESCENT','SABER_FALLING_CRESCENT'],
    gapCloser:['SABER_ENTRY_DRAW_CUT','SABER_ENTRY_RISING_SLASH'],
    aerial:['SABER_AIR_RISING_SLASH','SABER_FALLING_HEAVY_CRESCENT'],
    defense:['SABER_BLADE_DEFLECT','SABER_SABER_PARRY','SABER_EVADE'],
    finisher:['SABER_CHAIN_ENDER','SABER_FINISHER']
  }),
  SCYTHE:freezeCombatPack({
    stance:['SCYTHE_HOOK_GUARD','SCYTHE_ALERT_READY'],
    footwork:['SCYTHE_ADVANCE','SCYTHE_RETREAT','SCYTHE_PIVOT'],
    lightCombo:['SCYTHE_HOOK_SWEEP','SCYTHE_REVERSE_REAP','SCYTHE_HAFT_STRIKE'],
    heavy:['SCYTHE_WIDE_REAP','SCYTHE_OVERHEAD_REAP'],
    gapCloser:['SCYTHE_ENTRY_HOOK_SWEEP','SCYTHE_ENTRY_REVERSE_REAP'],
    aerial:['SCYTHE_AIR_REVERSE_REAP','SCYTHE_FALLING_WIDE_REAP'],
    defense:['SCYTHE_HAFT_BRACE','SCYTHE_HOOK_DEFLECT','SCYTHE_EVADE'],
    finisher:['SCYTHE_CHAIN_ENDER','SCYTHE_FINISHER']
  }),
  HALBERD:freezeCombatPack({
    stance:['HALBERD_POLE_GUARD','HALBERD_ALERT_READY'],
    footwork:['HALBERD_ADVANCE','HALBERD_RETREAT','HALBERD_PIVOT'],
    lightCombo:['HALBERD_AXE_HEAD_CUT','HALBERD_SHAFT_THRUST','HALBERD_REVERSE_HOOK'],
    heavy:['HALBERD_POLE_CLEAVE','HALBERD_HEAD_DROP'],
    gapCloser:['HALBERD_ENTRY_AXE_HEAD_CUT','HALBERD_ENTRY_SHAFT_THRUST'],
    aerial:['HALBERD_AIR_SHAFT_THRUST','HALBERD_FALLING_POLE_CLEAVE'],
    defense:['HALBERD_SHAFT_BLOCK','HALBERD_HOOK_PARRY','HALBERD_EVADE'],
    finisher:['HALBERD_CHAIN_ENDER','HALBERD_FINISHER']
  }),
  LANCE:freezeCombatPack({
    stance:['LANCE_COUCHED_GUARD','LANCE_ALERT_READY'],
    footwork:['LANCE_ADVANCE','LANCE_RETREAT','LANCE_PIVOT'],
    lightCombo:['LANCE_LEVEL_THRUST','LANCE_RECOVERY_THRUST','LANCE_SHAFT_CHECK'],
    heavy:['LANCE_COUCHED_CHARGE','LANCE_HEAVY_PIERCE'],
    gapCloser:['LANCE_ENTRY_LEVEL_THRUST','LANCE_ENTRY_RECOVERY_THRUST'],
    aerial:['LANCE_AIR_RECOVERY_THRUST','LANCE_FALLING_COUCHED_CHARGE'],
    defense:['LANCE_SHAFT_BRACE','LANCE_SHAFT_DEFLECT','LANCE_EVADE'],
    finisher:['LANCE_CHAIN_ENDER','LANCE_FINISHER']
  }),
  TRIDENT:freezeCombatPack({
    stance:['TRIDENT_THREE_PRONG_READY','TRIDENT_ALERT_READY'],
    footwork:['TRIDENT_ADVANCE','TRIDENT_RETREAT','TRIDENT_PIVOT'],
    lightCombo:['TRIDENT_LINE_THRUST','TRIDENT_PRONG_SWEEP','TRIDENT_SHAFT_STRIKE'],
    heavy:['TRIDENT_HEAVY_PRONG_STAB','TRIDENT_VAULT_STRIKE'],
    gapCloser:['TRIDENT_ENTRY_LINE_THRUST','TRIDENT_ENTRY_PRONG_SWEEP'],
    aerial:['TRIDENT_AIR_PRONG_SWEEP','TRIDENT_FALLING_HEAVY_PRONG_STAB'],
    defense:['TRIDENT_PRONG_GUARD','TRIDENT_SHAFT_DEFLECT','TRIDENT_EVADE'],
    finisher:['TRIDENT_CHAIN_ENDER','TRIDENT_FINISHER']
  }),
  FLAIL:freezeCombatPack({
    stance:['FLAIL_CHAIN_READY','FLAIL_ALERT_READY'],
    footwork:['FLAIL_ADVANCE','FLAIL_RETREAT','FLAIL_PIVOT'],
    lightCombo:['FLAIL_ORBIT_STRIKE','FLAIL_SIDE_SWING','FLAIL_REVERSE_WRAP'],
    heavy:['FLAIL_HEAVY_CHAIN_CRUSH','FLAIL_OVERHEAD_ORBIT'],
    gapCloser:['FLAIL_ENTRY_ORBIT_STRIKE','FLAIL_ENTRY_SIDE_SWING'],
    aerial:['FLAIL_AIR_SIDE_SWING','FLAIL_FALLING_HEAVY_CHAIN_CRUSH'],
    defense:['FLAIL_CHAIN_BRACE','FLAIL_HEAD_REDIRECT','FLAIL_EVADE'],
    finisher:['FLAIL_CHAIN_ENDER','FLAIL_FINISHER']
  }),
  MACE:freezeCombatPack({
    stance:['MACE_BLUNT_READY','MACE_ALERT_READY'],
    footwork:['MACE_ADVANCE','MACE_RETREAT','MACE_PIVOT'],
    lightCombo:['MACE_SIDE_CRUSH','MACE_BACKHAND_CRUSH','MACE_BODY_CHECK'],
    heavy:['MACE_OVERHEAD_CRUSH','MACE_HEAVY_BASH'],
    gapCloser:['MACE_ENTRY_SIDE_CRUSH','MACE_ENTRY_BACKHAND_CRUSH'],
    aerial:['MACE_AIR_BACKHAND_CRUSH','MACE_FALLING_OVERHEAD_CRUSH'],
    defense:['MACE_HAFT_BLOCK','MACE_MACE_COUNTER','MACE_EVADE'],
    finisher:['MACE_CHAIN_ENDER','MACE_FINISHER']
  }),
  WHIP:freezeCombatPack({
    stance:['WHIP_COIL_READY','WHIP_ALERT_READY'],
    footwork:['WHIP_ADVANCE','WHIP_RETREAT','WHIP_PIVOT'],
    lightCombo:['WHIP_FRONT_CRACK','WHIP_SIDE_CRACK','WHIP_RETRACT_STRIKE'],
    heavy:['WHIP_HEAVY_LASH','WHIP_WIDE_LASH'],
    gapCloser:['WHIP_ENTRY_FRONT_CRACK','WHIP_ENTRY_SIDE_CRACK'],
    aerial:['WHIP_AIR_SIDE_CRACK','WHIP_FALLING_HEAVY_LASH'],
    defense:['WHIP_DISTANCE_EVADE','WHIP_WHIP_DEFLECT','WHIP_EVADE'],
    finisher:['WHIP_CHAIN_ENDER','WHIP_FINISHER']
  }),
  CHAIN_BLADE:freezeCombatPack({
    stance:['CHAIN_BLADE_CHAIN_GUARD','CHAIN_BLADE_ALERT_READY'],
    footwork:['CHAIN_BLADE_ADVANCE','CHAIN_BLADE_RETREAT','CHAIN_BLADE_PIVOT'],
    lightCombo:['CHAIN_BLADE_CHAIN_CUT','CHAIN_BLADE_EXTEND_SLASH','CHAIN_BLADE_REEL_CUT'],
    heavy:['CHAIN_BLADE_CHAIN_WIDE_SWEEP','CHAIN_BLADE_HOOKED_BLADE_DROP'],
    gapCloser:['CHAIN_BLADE_ENTRY_CHAIN_CUT','CHAIN_BLADE_ENTRY_EXTEND_SLASH'],
    aerial:['CHAIN_BLADE_AIR_EXTEND_SLASH','CHAIN_BLADE_FALLING_CHAIN_WIDE_SWEEP'],
    defense:['CHAIN_BLADE_CHAIN_RECOVER','CHAIN_BLADE_CHAIN_DEFLECT','CHAIN_BLADE_EVADE'],
    finisher:['CHAIN_BLADE_CHAIN_ENDER','CHAIN_BLADE_FINISHER']
  }),
  TONFA:freezeCombatPack({
    stance:['TONFA_CLOSE_BRACE','TONFA_ALERT_READY'],
    footwork:['TONFA_ADVANCE','TONFA_RETREAT','TONFA_PIVOT'],
    lightCombo:['TONFA_FOREARM_STRIKE','TONFA_HANDLE_PUNCH','TONFA_SPIN_RETURN'],
    heavy:['TONFA_DOUBLE_ARM_SWEEP','TONFA_HEAVY_TONFA_BASH'],
    gapCloser:['TONFA_ENTRY_FOREARM_STRIKE','TONFA_ENTRY_HANDLE_PUNCH'],
    aerial:['TONFA_AIR_HANDLE_PUNCH','TONFA_FALLING_DOUBLE_ARM_SWEEP'],
    defense:['TONFA_FOREARM_GUARD','TONFA_TONFA_COUNTER','TONFA_EVADE'],
    finisher:['TONFA_CHAIN_ENDER','TONFA_FINISHER']
  }),
  NUNCHAKU:freezeCombatPack({
    stance:['NUNCHAKU_ROTATING_READY','NUNCHAKU_ALERT_READY'],
    footwork:['NUNCHAKU_ADVANCE','NUNCHAKU_RETREAT','NUNCHAKU_PIVOT'],
    lightCombo:['NUNCHAKU_SIDE_FLURRY','NUNCHAKU_OVER_SHOULDER','NUNCHAKU_CROSS_BODY_STRIKE'],
    heavy:['NUNCHAKU_HEAVY_ROTATION','NUNCHAKU_DOUBLE_HAND_FINISH'],
    gapCloser:['NUNCHAKU_ENTRY_SIDE_FLURRY','NUNCHAKU_ENTRY_OVER_SHOULDER'],
    aerial:['NUNCHAKU_AIR_OVER_SHOULDER','NUNCHAKU_FALLING_HEAVY_ROTATION'],
    defense:['NUNCHAKU_CHAIN_RECOVERY','NUNCHAKU_HANDLE_DEFLECT','NUNCHAKU_EVADE'],
    finisher:['NUNCHAKU_CHAIN_ENDER','NUNCHAKU_FINISHER']
  }),
  GAUNTLETS:freezeCombatPack({
    stance:['GAUNTLETS_ARMORED_FISTS','GAUNTLETS_ALERT_READY'],
    footwork:['GAUNTLETS_ADVANCE','GAUNTLETS_RETREAT','GAUNTLETS_PIVOT'],
    lightCombo:['GAUNTLETS_METAL_JAB','GAUNTLETS_DOUBLE_PUNCH','GAUNTLETS_ELBOW_SMASH'],
    heavy:['GAUNTLETS_HAMMER_FIST','GAUNTLETS_RISING_FIST'],
    gapCloser:['GAUNTLETS_ENTRY_METAL_JAB','GAUNTLETS_ENTRY_DOUBLE_PUNCH'],
    aerial:['GAUNTLETS_AIR_DOUBLE_PUNCH','GAUNTLETS_FALLING_HAMMER_FIST'],
    defense:['GAUNTLETS_FOREARM_GUARD','GAUNTLETS_PUNCH_COUNTER','GAUNTLETS_EVADE'],
    finisher:['GAUNTLETS_CHAIN_ENDER','GAUNTLETS_FINISHER']
  }),
  CROSSBOW:freezeCombatPack({
    stance:['CROSSBOW_BOLT_READY','CROSSBOW_ALERT_READY'],
    footwork:['CROSSBOW_ADVANCE','CROSSBOW_RETREAT','CROSSBOW_PIVOT'],
    lightCombo:['CROSSBOW_SNAP_AIM','CROSSBOW_QUICK_BOLT','CROSSBOW_STOCK_CHECK'],
    heavy:['CROSSBOW_AIMED_BOLT','CROSSBOW_POWER_BOLT'],
    gapCloser:['CROSSBOW_ENTRY_SNAP_AIM','CROSSBOW_ENTRY_QUICK_BOLT'],
    aerial:['CROSSBOW_AIR_QUICK_BOLT','CROSSBOW_FALLING_AIMED_BOLT'],
    defense:['CROSSBOW_STOCK_COVER','CROSSBOW_BACKSTEP_AIM','CROSSBOW_EVADE'],
    finisher:['CROSSBOW_CHAIN_ENDER','CROSSBOW_FINISHER']
  }),
  PISTOL:freezeCombatPack({
    stance:['PISTOL_ONE_HAND_AIM','PISTOL_ALERT_READY'],
    footwork:['PISTOL_ADVANCE','PISTOL_RETREAT','PISTOL_PIVOT'],
    lightCombo:['PISTOL_QUICK_TRIGGER','PISTOL_DOUBLE_SHOT','PISTOL_CLOSE_CHECK'],
    heavy:['PISTOL_FOCUSED_SHOT','PISTOL_HEAVY_RECOIL'],
    gapCloser:['PISTOL_ENTRY_QUICK_TRIGGER','PISTOL_ENTRY_DOUBLE_SHOT'],
    aerial:['PISTOL_AIR_DOUBLE_SHOT','PISTOL_FALLING_FOCUSED_SHOT'],
    defense:['PISTOL_COVER_AIM','PISTOL_COUNTER_SHOT','PISTOL_EVADE'],
    finisher:['PISTOL_CHAIN_ENDER','PISTOL_FINISHER']
  }),
  RIFLE:freezeCombatPack({
    stance:['RIFLE_SHOULDER_AIM','RIFLE_ALERT_READY'],
    footwork:['RIFLE_ADVANCE','RIFLE_RETREAT','RIFLE_PIVOT'],
    lightCombo:['RIFLE_SINGLE_SHOT','RIFLE_TWO_SHOT','RIFLE_BUTTSTOCK_CHECK'],
    heavy:['RIFLE_PRECISION_SHOT','RIFLE_CONTROLLED_BURST'],
    gapCloser:['RIFLE_ENTRY_SINGLE_SHOT','RIFLE_ENTRY_TWO_SHOT'],
    aerial:['RIFLE_AIR_TWO_SHOT','RIFLE_FALLING_PRECISION_SHOT'],
    defense:['RIFLE_SHOULDER_BRACE','RIFLE_COVER_FIRE','RIFLE_EVADE'],
    finisher:['RIFLE_CHAIN_ENDER','RIFLE_FINISHER']
  }),
  SHOTGUN:freezeCombatPack({
    stance:['SHOTGUN_BRACED_AIM','SHOTGUN_ALERT_READY'],
    footwork:['SHOTGUN_ADVANCE','SHOTGUN_RETREAT','SHOTGUN_PIVOT'],
    lightCombo:['SHOTGUN_SNAP_SHOT','SHOTGUN_PUMP_SHOT','SHOTGUN_STOCK_CHECK'],
    heavy:['SHOTGUN_CLOSE_SPREAD_SHOT','SHOTGUN_HEAVY_RECOIL_SHOT'],
    gapCloser:['SHOTGUN_ENTRY_SNAP_SHOT','SHOTGUN_ENTRY_PUMP_SHOT'],
    aerial:['SHOTGUN_AIR_PUMP_SHOT','SHOTGUN_FALLING_CLOSE_SPREAD_SHOT'],
    defense:['SHOTGUN_STOCK_BRACE','SHOTGUN_BACKSTEP_SHOT','SHOTGUN_EVADE'],
    finisher:['SHOTGUN_CHAIN_ENDER','SHOTGUN_FINISHER']
  })
});

export const UNARMED_MARTIAL_ARTS_STYLES=Object.freeze({
  BOXING:freezeCombatPack({
    stance:['BOXING_ORTHODOX','BOXING_SOUTHPAW'],
    footwork:['BOXING_SHUFFLE_FORWARD','BOXING_SHUFFLE_BACK','BOXING_PIVOT_LEFT','BOXING_PIVOT_RIGHT'],
    lightCombo:['BOXING_JAB','BOXING_CROSS','BOXING_LEAD_HOOK'],
    heavy:['BOXING_REAR_HOOK','BOXING_UPPERCUT','BOXING_OVERHAND'],
    defense:['BOXING_HIGH_GUARD','BOXING_SLIP_LEFT','BOXING_SLIP_RIGHT','BOXING_WEAVE'],
    grapple:[]
  }),
  KICKBOXING:freezeCombatPack({
    stance:['KICKBOXING_GUARD'],
    footwork:['KICKBOXING_STEP','KICKBOXING_PIVOT'],
    lightCombo:['KICKBOXING_JAB','KICKBOXING_CROSS','KICKBOXING_LOW_KICK'],
    heavy:['KICKBOXING_HIGH_ROUND_KICK','KICKBOXING_SPINNING_BACK_KICK'],
    defense:['KICKBOXING_CHECK','KICKBOXING_SWAY','KICKBOXING_COUNTER_CROSS'],
    grapple:['KICKBOXING_CLINCH_BREAK']
  }),
  MUAY_THAI:freezeCombatPack({
    stance:['MUAY_THAI_HIGH_GUARD'],
    footwork:['MUAY_THAI_STEP','MUAY_THAI_CIRCLE'],
    lightCombo:['MUAY_THAI_JAB','MUAY_THAI_CROSS','MUAY_THAI_ELBOW'],
    heavy:['MUAY_THAI_KNEE','MUAY_THAI_ROUND_KICK','MUAY_THAI_SPINNING_ELBOW'],
    defense:['MUAY_THAI_LEG_CHECK','MUAY_THAI_LONG_GUARD','MUAY_THAI_COUNTER_ELBOW'],
    grapple:['MUAY_THAI_CLINCH_ENTRY','MUAY_THAI_CLINCH_KNEE']
  }),
  KARATE:freezeCombatPack({
    stance:['KARATE_KAMAE'],
    footwork:['KARATE_SLIDE_STEP','KARATE_PIVOT'],
    lightCombo:['KARATE_STRAIGHT_PUNCH','KARATE_REVERSE_PUNCH','KARATE_FRONT_KICK'],
    heavy:['KARATE_SIDE_KICK','KARATE_ROUND_KICK','KARATE_SPIN_BACK_KICK'],
    defense:['KARATE_HIGH_BLOCK','KARATE_LOW_BLOCK','KARATE_COUNTER_PUNCH'],
    grapple:['KARATE_SWEEP']
  }),
  TAEKWONDO:freezeCombatPack({
    stance:['TAEKWONDO_GUARD'],
    footwork:['TAEKWONDO_BOUNCE_STEP','TAEKWONDO_SWITCH_STEP'],
    lightCombo:['TAEKWONDO_FRONT_KICK','TAEKWONDO_SIDE_KICK','TAEKWONDO_ROUND_KICK'],
    heavy:['TAEKWONDO_AXE_KICK','TAEKWONDO_SPINNING_HOOK_KICK','TAEKWONDO_JUMP_ROUND_KICK'],
    defense:['TAEKWONDO_BACKSTEP','TAEKWONDO_SIDE_EVADE','TAEKWONDO_COUNTER_KICK'],
    grapple:[]
  }),
  SANDA:freezeCombatPack({
    stance:['SANDA_GUARD'],
    footwork:['SANDA_STEP','SANDA_ANGLE_STEP'],
    lightCombo:['SANDA_JAB','SANDA_CROSS','SANDA_SIDE_KICK'],
    heavy:['SANDA_SPIN_KICK','SANDA_PUSH_KICK'],
    defense:['SANDA_CATCH_KICK','SANDA_PARRY','SANDA_COUNTER'],
    grapple:['SANDA_BODY_LOCK','SANDA_TRIP','SANDA_SIDE_THROW']
  }),
  WUSHU_KUNG_FU:freezeCombatPack({
    stance:['WUSHU_OPEN_HAND_GUARD'],
    footwork:['WUSHU_CIRCLE_STEP','WUSHU_BURST_STEP'],
    lightCombo:['WUSHU_PALM','WUSHU_BACKFIST','WUSHU_LOW_SWEEP'],
    heavy:['WUSHU_SPINNING_KICK','WUSHU_DOUBLE_PALM'],
    defense:['WUSHU_DEFLECT','WUSHU_SPIN_EVADE','WUSHU_COUNTER_PALM'],
    grapple:['WUSHU_ARM_REDIRECT','WUSHU_TRIP']
  }),
  WRESTLING:freezeCombatPack({
    stance:['WRESTLING_LOW_STANCE'],
    footwork:['WRESTLING_LEVEL_CHANGE','WRESTLING_SHUFFLE'],
    lightCombo:['WRESTLING_HAND_FIGHT','WRESTLING_SHOULDER_CHECK'],
    heavy:['WRESTLING_DOUBLE_LEG','WRESTLING_BODY_SLAM'],
    defense:['WRESTLING_SPRAWL','WRESTLING_FRAME_ESCAPE'],
    grapple:['WRESTLING_SINGLE_LEG','WRESTLING_DOUBLE_LEG','WRESTLING_BODY_LOCK','WRESTLING_GAME_SUPLEX']
  }),
  JUDO_THROWING:freezeCombatPack({
    stance:['JUDO_READY'],
    footwork:['JUDO_CIRCLE_STEP','JUDO_ENTRY_STEP'],
    lightCombo:['JUDO_GRIP_ENTRY','JUDO_FOOT_SWEEP'],
    heavy:['JUDO_HIP_THROW','JUDO_SHOULDER_THROW'],
    defense:['JUDO_GRIP_BREAK','JUDO_COUNTER_THROW'],
    grapple:['JUDO_REAP_THROW','JUDO_HIP_THROW','JUDO_SHOULDER_THROW','JUDO_BREAKFALL']
  }),
  JIU_JITSU_GRAPPLING:freezeCombatPack({
    stance:['JIU_JITSU_READY'],
    footwork:['JIU_JITSU_ENTRY_STEP','JIU_JITSU_LEVEL_CHANGE'],
    lightCombo:['JIU_JITSU_GRIP_ENTRY','JIU_JITSU_TRIP'],
    heavy:['JIU_JITSU_TAKEDOWN','JIU_JITSU_SWEEP'],
    defense:['JIU_JITSU_FRAME_ESCAPE','JIU_JITSU_TECH_ROLL'],
    grapple:['JIU_JITSU_BODY_LOCK','JIU_JITSU_TAKEDOWN','JIU_JITSU_REVERSAL','JIU_JITSU_GRAB_ESCAPE']
  }),
  MMA_HYBRID:freezeCombatPack({
    stance:['MMA_GUARD'],
    footwork:['MMA_STEP','MMA_ANGLE_STEP','MMA_LEVEL_CHANGE'],
    lightCombo:['MMA_JAB','MMA_CROSS','MMA_LOW_KICK'],
    heavy:['MMA_HIGH_KICK','MMA_FLYING_KNEE','MMA_TAKEDOWN'],
    defense:['MMA_HIGH_GUARD','MMA_SLIP','MMA_SPRAWL','MMA_COUNTER_CROSS'],
    grapple:['MMA_CLINCH','MMA_DOUBLE_LEG','MMA_BODY_LOCK','MMA_TRIP']
  }),
  STREET_BRAWLER:freezeCombatPack({
    stance:['BRAWLER_READY'],
    footwork:['BRAWLER_STEP','BRAWLER_RUSH'],
    lightCombo:['BRAWLER_JAB','BRAWLER_HOOK','BRAWLER_BODY_SHOT'],
    heavy:['BRAWLER_OVERHAND','BRAWLER_HEADBUTT','BRAWLER_SHOULDER_CHECK'],
    defense:['BRAWLER_COVER','BRAWLER_SWAY','BRAWLER_COUNTER_HOOK'],
    grapple:['BRAWLER_GRAB','BRAWLER_PUSH_THROW']
  }),
  WUXIA_UNARMED_FANTASY:freezeCombatPack({
    stance:['WUXIA_OPEN_HAND_READY'],
    footwork:['WUXIA_GLIDE_STEP','WUXIA_AFTERIMAGE_STEP','WUXIA_SPIN_EVADE'],
    lightCombo:['WUXIA_PALM_CHAIN','WUXIA_FINGER_CHAIN','WUXIA_CLAW_CHAIN'],
    heavy:['WUXIA_DOUBLE_PALM','WUXIA_LAUNCH_STRIKE','WUXIA_AERIAL_KICK'],
    defense:['WUXIA_DEFLECT','WUXIA_COUNTER_PALM','WUXIA_SPIN_EVADE'],
    grapple:['WUXIA_REDIRECT_THROW','WUXIA_SWEEP_THROW']
  })
});

export const DUEL_COMBAT_AUTHORING_PHASES=Object.freeze({
  READY_STANCE:Object.freeze([
    Object.freeze({t:0,phase:'BASE_GUARD'}),
    Object.freeze({t:.5,phase:'BREATH_WEIGHT_SHIFT'}),
    Object.freeze({t:1,phase:'BASE_GUARD'})
  ]),
  COMBAT_LOCOMOTION:Object.freeze([
    Object.freeze({t:0,phase:'PLANT'}),
    Object.freeze({t:.25,phase:'PUSH'}),
    Object.freeze({t:.5,phase:'PASS'}),
    Object.freeze({t:.75,phase:'CATCH'}),
    Object.freeze({t:1,phase:'PLANT'})
  ]),
  LIGHT_COMBO:Object.freeze([
    Object.freeze({t:0,phase:'NEUTRAL'}),
    Object.freeze({t:.10,phase:'ANTICIPATION'}),
    Object.freeze({t:.30,phase:'STARTUP'}),
    Object.freeze({t:.48,phase:'ACTIVE_CONTACT'}),
    Object.freeze({t:.64,phase:'FOLLOW_THROUGH'}),
    Object.freeze({t:1,phase:'RECOVERY'})
  ]),
  HEAVY_ATTACK:Object.freeze([
    Object.freeze({t:0,phase:'NEUTRAL'}),
    Object.freeze({t:.18,phase:'ANTICIPATION'}),
    Object.freeze({t:.42,phase:'STARTUP'}),
    Object.freeze({t:.62,phase:'ACTIVE_CONTACT'}),
    Object.freeze({t:.80,phase:'RECOIL'}),
    Object.freeze({t:1,phase:'RECOVERY'})
  ]),
  GAP_CLOSER:Object.freeze([
    Object.freeze({t:0,phase:'LOAD'}),
    Object.freeze({t:.18,phase:'LAUNCH'}),
    Object.freeze({t:.46,phase:'TRAVEL'}),
    Object.freeze({t:.62,phase:'ACTIVE_CONTACT'}),
    Object.freeze({t:.78,phase:'BRAKE'}),
    Object.freeze({t:1,phase:'RECOVERY'})
  ]),
  AERIAL_ATTACK:Object.freeze([
    Object.freeze({t:0,phase:'TAKEOFF_OR_ENTRY'}),
    Object.freeze({t:.28,phase:'AIR_PREPARE'}),
    Object.freeze({t:.52,phase:'ACTIVE_CONTACT'}),
    Object.freeze({t:.72,phase:'FALL_OR_SETTLE'}),
    Object.freeze({t:1,phase:'LAND_RECOVERY'})
  ]),
  GUARD:Object.freeze([
    Object.freeze({t:0,phase:'NEUTRAL'}),
    Object.freeze({t:.18,phase:'GUARD_RAISE'}),
    Object.freeze({t:.5,phase:'GUARD_HOLD'}),
    Object.freeze({t:1,phase:'GUARD_RETURN'})
  ]),
  PARRY_OR_COUNTER:Object.freeze([
    Object.freeze({t:0,phase:'READ'}),
    Object.freeze({t:.20,phase:'DEFLECT_PREPARE'}),
    Object.freeze({t:.38,phase:'CONTACT'}),
    Object.freeze({t:.58,phase:'COUNTER_OPTION'}),
    Object.freeze({t:1,phase:'RECOVERY'})
  ]),
  DODGE:Object.freeze([
    Object.freeze({t:0,phase:'LOAD'}),
    Object.freeze({t:.20,phase:'EVADE_ENTRY'}),
    Object.freeze({t:.48,phase:'CLEAR'}),
    Object.freeze({t:.72,phase:'REPLANT'}),
    Object.freeze({t:1,phase:'RECOVERY'})
  ]),
  HIT_REACTION:Object.freeze([
    Object.freeze({t:0,phase:'IMPACT'}),
    Object.freeze({t:.22,phase:'RECOIL'}),
    Object.freeze({t:.62,phase:'STAGGER'}),
    Object.freeze({t:1,phase:'RECOVERY'})
  ]),
  KNOCKDOWN:Object.freeze([
    Object.freeze({t:0,phase:'IMPACT'}),
    Object.freeze({t:.25,phase:'BALANCE_BREAK'}),
    Object.freeze({t:.62,phase:'GROUND_CONTACT'}),
    Object.freeze({t:1,phase:'DOWN'})
  ]),
  GET_UP:Object.freeze([
    Object.freeze({t:0,phase:'DOWN'}),
    Object.freeze({t:.28,phase:'POST_HAND_OR_KNEE'}),
    Object.freeze({t:.58,phase:'RISE'}),
    Object.freeze({t:.82,phase:'REPLANT'}),
    Object.freeze({t:1,phase:'READY'})
  ]),
  FINISHER:Object.freeze([
    Object.freeze({t:0,phase:'NEUTRAL'}),
    Object.freeze({t:.16,phase:'SIGNATURE_ANTICIPATION'}),
    Object.freeze({t:.44,phase:'COMMIT'}),
    Object.freeze({t:.62,phase:'ACTIVE_CONTACT'}),
    Object.freeze({t:.82,phase:'SIGNATURE_FOLLOW_THROUGH'}),
    Object.freeze({t:1,phase:'RECOVERY'})
  ])
});

export const DUEL_COMBAT_WEAPON_MECHANICS=Object.freeze({
  UNARMED:Object.freeze({stance:'MOBILE_GUARD',grip:'OPEN_OR_CLOSED_HAND',pelvisYaw:12,torsoCounterYaw:8,leadFootPlant:true,contact:'FIST_ELBOW_KNEE_FOOT',arc:'BODY_DRIVEN_STRIKE'}),
  KATANA:Object.freeze({stance:'SIDE_ON_TWO_HAND',grip:'TWO_HAND_OFFSET',pelvisYaw:18,torsoCounterYaw:12,leadFootPlant:true,contact:'BLADE_EDGE_OR_TIP',arc:'DIAGONAL_OR_HORIZONTAL_THROUGH_TARGET'}),
  ONE_HAND_SWORD:Object.freeze({stance:'BALANCED_ONE_HAND',grip:'ONE_HAND_WITH_FREE_GUARD',pelvisYaw:16,torsoCounterYaw:10,leadFootPlant:true,contact:'BLADE_EDGE_OR_TIP',arc:'SLASH_THRUST_MIX'}),
  DUAL_BLADE:Object.freeze({stance:'OPEN_DUAL_GUARD',grip:'BOTH_HANDS_SEPARATE',pelvisYaw:20,torsoCounterYaw:14,leadFootPlant:true,contact:'ALTERNATING_BLADES',arc:'ALTERNATING_CROSS_ARCS'}),
  TWO_HAND_SWORD:Object.freeze({stance:'HEAVY_TWO_HAND',grip:'WIDE_TWO_HAND',pelvisYaw:24,torsoCounterYaw:16,leadFootPlant:true,contact:'BLADE_MASS_THROUGH_TARGET',arc:'LARGE_COMMITTED_CLEAVE'}),
  DAGGER:Object.freeze({stance:'CLOSE_FAST_GUARD',grip:'FORWARD_OR_REVERSE',pelvisYaw:14,torsoCounterYaw:10,leadFootPlant:true,contact:'TIP_OR_SHORT_EDGE',arc:'SHORT_STAB_AND_CUT'}),
  SPEAR:Object.freeze({stance:'LONG_LINE_GUARD',grip:'TWO_HAND_SLIDE',pelvisYaw:14,torsoCounterYaw:8,leadFootPlant:true,contact:'SPEAR_TIP_OR_SHAFT',arc:'LINEAR_THRUST_AND_SWEEP'}),
  AXE:Object.freeze({stance:'HEAVY_HEAD_READY',grip:'ONE_OR_TWO_HAND',pelvisYaw:22,torsoCounterYaw:14,leadFootPlant:true,contact:'AXE_HEAD',arc:'COMMITTED_CHOP_AND_HOOK'}),
  HAMMER:Object.freeze({stance:'HEAVY_SHOULDER_READY',grip:'TWO_HAND_POWER',pelvisYaw:24,torsoCounterYaw:16,leadFootPlant:true,contact:'HAMMER_HEAD',arc:'CRUSHING_SWING_OR_VERTICAL_SMASH'}),
  STAFF_OR_WAND:Object.freeze({stance:'CENTERLINE_CAST_OR_STAFF',grip:'STAFF_TWO_HAND_OR_WAND_ONE_HAND',pelvisYaw:12,torsoCounterYaw:8,leadFootPlant:true,contact:'STAFF_END_OR_CAST_HAND',arc:'THRUST_SWEEP_CAST'}),
  SHIELD_SWORD:Object.freeze({stance:'SHIELD_LEAD',grip:'SHIELD_PLUS_ONE_HAND_SWORD',pelvisYaw:12,torsoCounterYaw:6,leadFootPlant:true,contact:'SHIELD_FACE_OR_BLADE',arc:'COVERED_SHORT_ARC'}),
  BOW:Object.freeze({stance:'SIDE_ON_RANGED',grip:'BOW_AND_DRAW_HAND',pelvisYaw:8,torsoCounterYaw:4,leadFootPlant:true,contact:'STRING_RELEASE',arc:'DRAW_RELEASE_RECOIL'}),
  FIREARM:Object.freeze({stance:'SQUARE_OR_BLaded_AIM',grip:'TWO_HAND_AIM',pelvisYaw:6,torsoCounterYaw:4,leadFootPlant:true,contact:'TRIGGER_RECOIL',arc:'AIM_RECOIL_RECOVER'}),
  RAPIER:Object.freeze({stance:'RAPIER_READY',grip:'ONE_HAND_POINT',pelvisYaw:13,torsoCounterYaw:7,leadFootPlant:true,contact:'TIP_PIERCE',arc:'LINEAR_FEINT_THRUST'}),
  SABER:Object.freeze({stance:'SABER_READY',grip:'ONE_HAND_CURVE',pelvisYaw:17,torsoCounterYaw:10,leadFootPlant:true,contact:'CURVED_EDGE',arc:'FLOWING_SWEEP'}),
  SCYTHE:Object.freeze({stance:'SCYTHE_READY',grip:'TWO_HAND_REACH',pelvisYaw:21,torsoCounterYaw:12,leadFootPlant:true,contact:'INNER_BLADE',arc:'HOOK_PULL_ARC'}),
  HALBERD:Object.freeze({stance:'HALBERD_READY',grip:'TWO_HAND_POLE',pelvisYaw:20,torsoCounterYaw:12,leadFootPlant:true,contact:'BLADE_SPIKE',arc:'CHOP_HOOK_THRUST'}),
  LANCE:Object.freeze({stance:'LANCE_READY',grip:'TWO_HAND_LINE',pelvisYaw:11,torsoCounterYaw:6,leadFootPlant:true,contact:'LANCE_TIP',arc:'COMMITTED_LINEAR_THRUST'}),
  TRIDENT:Object.freeze({stance:'TRIDENT_READY',grip:'TWO_HAND_SPACED',pelvisYaw:13,torsoCounterYaw:7,leadFootPlant:true,contact:'TRIDENT_PRONGS',arc:'FORK_CONTROL_THRUST'}),
  FLAIL:Object.freeze({stance:'FLAIL_READY',grip:'ONE_HAND_CHAIN',pelvisYaw:18,torsoCounterYaw:10,leadFootPlant:true,contact:'FLAIL_HEAD',arc:'MOMENTUM_ORBIT'}),
  MACE:Object.freeze({stance:'MACE_READY',grip:'ONE_HAND_BLUNT',pelvisYaw:20,torsoCounterYaw:12,leadFootPlant:true,contact:'MACE_HEAD',arc:'SHORT_MASS_ARC'}),
  WHIP:Object.freeze({stance:'WHIP_READY',grip:'ONE_HAND_FLEXIBLE',pelvisYaw:13,torsoCounterYaw:7,leadFootPlant:true,contact:'WHIP_TIP',arc:'FLEXIBLE_LINE_RELEASE'}),
  CHAIN_BLADE:Object.freeze({stance:'CHAIN_BLADE_READY',grip:'FLEXIBLE_BLADE',pelvisYaw:19,torsoCounterYaw:11,leadFootPlant:true,contact:'CHAIN_EDGE',arc:'EXTEND_REEL_CUT'}),
  TONFA:Object.freeze({stance:'TONFA_READY',grip:'DUAL_FOREARM',pelvisYaw:16,torsoCounterYaw:9,leadFootPlant:true,contact:'TONFA_END',arc:'ROTATING_SHORT_ARC'}),
  NUNCHAKU:Object.freeze({stance:'NUNCHAKU_READY',grip:'DUAL_CHAIN_HANDLES',pelvisYaw:19,torsoCounterYaw:11,leadFootPlant:true,contact:'NUNCHAKU_HANDLE',arc:'CONTROLLED_CHAIN_ROTATION'}),
  GAUNTLETS:Object.freeze({stance:'GAUNTLETS_READY',grip:'CLOSED_FIST_PAIR',pelvisYaw:18,torsoCounterYaw:10,leadFootPlant:true,contact:'FIST_KNUCKLES',arc:'CLOSE_BODY_CHAIN'}),
  CROSSBOW:Object.freeze({stance:'CROSSBOW_READY',grip:'TWO_HAND_CROSSBOW',pelvisYaw:7,torsoCounterYaw:4,leadFootPlant:true,contact:'BOLT_RELEASE',arc:'LOAD_AIM_RELEASE'}),
  PISTOL:Object.freeze({stance:'PISTOL_READY',grip:'ONE_HAND_FIREARM',pelvisYaw:5,torsoCounterYaw:3,leadFootPlant:true,contact:'MUZZLE_FLASH',arc:'WRIST_RECOIL_RESET'}),
  RIFLE:Object.freeze({stance:'RIFLE_READY',grip:'TWO_HAND_SHOULDER',pelvisYaw:7,torsoCounterYaw:4,leadFootPlant:true,contact:'MUZZLE_RECOIL',arc:'SHOULDER_RECOIL_RESET'}),
  SHOTGUN:Object.freeze({stance:'SHOTGUN_READY',grip:'TWO_HAND_HEAVY_FIREARM',pelvisYaw:7,torsoCounterYaw:4,leadFootPlant:true,contact:'MUZZLE_RECOIL',arc:'HEAVY_SHOULDER_RESET'})
});

export const UNARMED_MARTIAL_MECHANICS=Object.freeze({
  BOXING:Object.freeze({guard:'HIGH_COMPACT',footwork:'SHUFFLE_PIVOT',hipRotation:24,shoulderChain:28,kickBias:0,clinchBias:4}),
  KICKBOXING:Object.freeze({guard:'HIGH_BALANCED',footwork:'STEP_PIVOT',hipRotation:28,shoulderChain:24,kickBias:24,clinchBias:8}),
  MUAY_THAI:Object.freeze({guard:'HIGH_LONG',footwork:'PLANTED_STEP',hipRotation:30,shoulderChain:22,kickBias:28,clinchBias:24}),
  KARATE:Object.freeze({guard:'BLaded_KAMAE',footwork:'SLIDE_ENTRY',hipRotation:26,shoulderChain:24,kickBias:20,clinchBias:6}),
  TAEKWONDO:Object.freeze({guard:'MOBILE_KICK_GUARD',footwork:'BOUNCE_SWITCH',hipRotation:28,shoulderChain:14,kickBias:34,clinchBias:2}),
  SANDA:Object.freeze({guard:'BALANCED_STRIKE_THROW',footwork:'ANGLE_STEP',hipRotation:28,shoulderChain:22,kickBias:24,clinchBias:22}),
  WUSHU_KUNG_FU:Object.freeze({guard:'OPEN_HAND_FLOW',footwork:'CIRCLE_BURST',hipRotation:30,shoulderChain:26,kickBias:22,clinchBias:14}),
  WRESTLING:Object.freeze({guard:'LOW_HAND_FIGHT',footwork:'LEVEL_CHANGE_SHUFFLE',hipRotation:18,shoulderChain:18,kickBias:0,clinchBias:34}),
  JUDO_THROWING:Object.freeze({guard:'UPRIGHT_GRIP_READY',footwork:'CIRCLE_ENTRY',hipRotation:22,shoulderChain:20,kickBias:0,clinchBias:34}),
  JIU_JITSU_GRAPPLING:Object.freeze({guard:'LOW_GRAPPLE_READY',footwork:'LEVEL_CHANGE_ENTRY',hipRotation:18,shoulderChain:18,kickBias:0,clinchBias:34}),
  MMA_HYBRID:Object.freeze({guard:'HIGH_MIXED',footwork:'ANGLE_LEVEL_CHANGE',hipRotation:28,shoulderChain:24,kickBias:22,clinchBias:24}),
  STREET_BRAWLER:Object.freeze({guard:'LOOSE_POWER_GUARD',footwork:'PRESSURE_STEP',hipRotation:30,shoulderChain:30,kickBias:10,clinchBias:18}),
  WUXIA_UNARMED_FANTASY:Object.freeze({guard:'OPEN_HAND_FLOW',footwork:'GLIDE_SPIN',hipRotation:34,shoulderChain:30,kickBias:28,clinchBias:14})
});

export function createDuelCombatAuthoringRecipe({
  weaponFamily='UNARMED',
  martialStyle='MMA_HYBRID',
  role='LIGHT_COMBO',
  motionId='',
  platform='ROBLOX'
}={}){
  const loadout=createDuelCombatMotionLoadout({weaponFamily,martialStyle,platform});
  const normalizedRole=upper(role)||'LIGHT_COMBO';
  const groupByRole=Object.freeze({
    READY_STANCE:'stance',
    COMBAT_LOCOMOTION:'footwork',
    LIGHT_COMBO:'lightCombo',
    HEAVY_ATTACK:'heavy',
    GAP_CLOSER:'gapCloser',
    AERIAL_ATTACK:'aerial',
    GUARD:'defense',
    PARRY_OR_COUNTER:'defense',
    DODGE:'defense',
    HIT_REACTION:'reactions',
    KNOCKDOWN:'reactions',
    GET_UP:'recovery',
    FINISHER:'finisher',
    GRAPPLE:'grapple'
  });
  const group=groupByRole[normalizedRole]||'lightCombo';
  const candidates=loadout.groups[group]||[];
  const selectedMotion=text(motionId)||candidates[0]||null;
  const weaponMechanics=DUEL_COMBAT_WEAPON_MECHANICS[loadout.weaponFamily]||DUEL_COMBAT_WEAPON_MECHANICS.UNARMED;
  const martialMechanics=loadout.weaponFamily==='UNARMED'
    ?(UNARMED_MARTIAL_MECHANICS[loadout.martialStyle]||UNARMED_MARTIAL_MECHANICS.MMA_HYBRID)
    :null;
  const phases=DUEL_COMBAT_AUTHORING_PHASES[normalizedRole]||DUEL_COMBAT_AUTHORING_PHASES.LIGHT_COMBO;
  return Object.freeze({
    target:DUEL_COMBAT_MOTION_TARGET,
    platform:upper(platform),
    role:normalizedRole,
    motionId:selectedMotion,
    candidates:freezeList(candidates),
    phases,
    weaponMechanics,
    martialMechanics,
    jointPriority:Object.freeze(['FEET','HIPS','SPINE','SHOULDERS','ARMS_OR_WEAPON','HEAD_GAZE']),
    authoredMotionRequirements:Object.freeze({
      fullBodyWeightTransfer:true,
      plantedFootDuringCommittedContact:true,
      pelvisStartsMotionBeforeOrWithShoulder:true,
      torsoCounterRotation:true,
      handWeaponOrStrikeContactAligned:true,
      guardReturnsAfterRecovery:true,
      transitionCrossFadeRequired:true,
      directionMatchedHitReactionRequired:true,
      rootTranslationOwnedByGameplay:true
    }),
    nativePath:upper(platform)==='ROBLOX'
      ?Object.freeze({primary:'ANIMATOR_ANIMATIONTRACK',cleanup:'MOTOR6D_OR_BONE_TRANSFORM',contact:'IKCONTROL_WHEN_AVAILABLE',rootOnlyForbidden:true})
      :Object.freeze({primary:'ANIMATOR_CLIP',cleanup:'HUMANOID_RETARGET_AVATAR_MASK',contact:'ANIMATION_RIGGING_OR_IK',rootOnlyForbidden:true}),
    timingPolicy:'NORMALIZED_PHASES_MUST_FIT_EXISTING_GAMEPLAY_ATTACK_WINDOWS',
    exactThirdPartyClipCopy:false,
    nativeRuntimeVerificationRequired:true,
    gameplayAuthority:false
  });
}


export const HERO_STANDARD_RIG_TARGET='HIGH_END_SHARED_HERO_STANDARD_RIG';

export const HERO_STANDARD_RIG_MOTION_PACK=Object.freeze({
  locomotion:freezeList([
    'HERO_IDLE_RELAXED','HERO_IDLE_ALERT','HERO_WALK_FORWARD','HERO_RUN','HERO_SPRINT',
    'HERO_START','HERO_STOP','HERO_TURN_90','HERO_TURN_180','HERO_BACKWARD'
  ]),
  movementAction:freezeList([
    'HERO_JUMP_START','HERO_JUMP_AIR','HERO_LAND','HERO_DODGE_LEFT',
    'HERO_DODGE_RIGHT','HERO_DODGE_BACK','HERO_DASH','HERO_CROUCH'
  ]),
  combatCore:freezeList([
    'HERO_ATTACK_1','HERO_ATTACK_2','HERO_ATTACK_3','HERO_ATTACK_4',
    'HERO_HEAVY_ATTACK_1','HERO_HEAVY_ATTACK_2','HERO_DASH_ATTACK','HERO_AERIAL_ATTACK',
    'HERO_GUARD','HERO_PARRY','HERO_FINISHER','HERO_SKILL_CAST'
  ]),
  reaction:freezeList([
    'HERO_HIT_FRONT','HERO_HIT_BACK','HERO_HIT_LEFT','HERO_HIT_RIGHT','HERO_STUN','HERO_KNOCKDOWN'
  ]),
  recovery:freezeList([
    'HERO_DEATH_FRONT','HERO_DEATH_BACK','HERO_GET_UP','HERO_SPAWN'
  ])
});

// 파일 내 공용 모션: 실제 클립 생성 없이 이족 리그에서 재사용할 30개 동작 역할.
export const SHARED_BIPED_COMBAT_30=freezeList([
  'HERO_IDLE_RELAXED','HERO_IDLE_ALERT','HERO_WALK_FORWARD','HERO_RUN','HERO_SPRINT',
  'HERO_START','HERO_STOP','HERO_TURN_90','HERO_TURN_180','HERO_BACKWARD',
  'HERO_JUMP_START','HERO_JUMP_AIR','HERO_LAND','HERO_DODGE_LEFT','HERO_DODGE_RIGHT',
  'HERO_DODGE_BACK','HERO_DASH','HERO_CROUCH','HERO_ATTACK_1','HERO_ATTACK_2',
  'HERO_ATTACK_3','HERO_ATTACK_4','HERO_HEAVY_ATTACK_1','HERO_HEAVY_ATTACK_2',
  'HERO_GUARD','HERO_PARRY','HERO_HIT_FRONT','HERO_HIT_BACK','HERO_GET_UP','HERO_DEATH_FRONT'
]);

export const HERO_SURVIVAL_WEAPON_FAMILIES=freezeList([
  'ONE_HAND_SWORD','SPEAR','AXE','HAMMER','DAGGER','BOW'
]);

export const SURVIVAL_PLAYER_MOTION_PACK=Object.freeze({
  locomotion:freezeList([
    'SURVIVAL_IDLE_RELAXED','SURVIVAL_IDLE_WEIGHT_SHIFT','SURVIVAL_WALK_FORWARD','SURVIVAL_WALK_BACK',
    'SURVIVAL_STRAFE_LEFT','SURVIVAL_STRAFE_RIGHT','SURVIVAL_JOG','SURVIVAL_RUN','SURVIVAL_SPRINT',
    'SURVIVAL_START','SURVIVAL_STOP','SURVIVAL_TURN_45','SURVIVAL_TURN_90','SURVIVAL_TURN_180',
    'SURVIVAL_JUMP_START','SURVIVAL_JUMP_AIR','SURVIVAL_LAND','SURVIVAL_CROUCH_IDLE','SURVIVAL_CROUCH_WALK'
  ]),
  tool:freezeList([
    'SURVIVAL_TOOL_EQUIP','SURVIVAL_TOOL_UNEQUIP','SURVIVAL_AXE_CHOP_R','SURVIVAL_AXE_CHOP_L',
    'SURVIVAL_PICKAXE_SWING','SURVIVAL_HAMMER_SWING','SURVIVAL_SPEAR_THRUST','SURVIVAL_TOOL_READY'
  ]),
  interaction:freezeList([
    'SURVIVAL_PICKUP_GROUND','SURVIVAL_GATHER_LOW','SURVIVAL_INTERACT_FORWARD','SURVIVAL_OPEN_CONTAINER',
    'SURVIVAL_CARRY_LIGHT','SURVIVAL_PLACE_OBJECT','SURVIVAL_CRAFT','SURVIVAL_EAT','SURVIVAL_DRINK',
    'SURVIVAL_BANDAGE','SURVIVAL_CARRY_HEAVY','SURVIVAL_PUSH','SURVIVAL_PULL','SURVIVAL_LADDER_CLIMB',
    'SURVIVAL_SWIM','SURVIVAL_EXHAUSTED_IDLE'
  ]),
  reaction:freezeList([
    'SURVIVAL_HIT_FRONT','SURVIVAL_HIT_BACK','SURVIVAL_HIT_LEFT','SURVIVAL_HIT_RIGHT',
    'SURVIVAL_STAGGER','SURVIVAL_KNOCKDOWN','SURVIVAL_GET_UP'
  ]),
  death:freezeList(['SURVIVAL_DEATH_FRONT','SURVIVAL_DEATH_BACK','SURVIVAL_DEATH_SIDE'])
});


export const MOUNT_RIDER_MOTION_PACKS=Object.freeze({
  HORSE:Object.freeze({
    pair:freezeList([
      'HORSE_MOUNT','HORSE_DISMOUNT','HORSE_RIDER_IDLE','HORSE_WALK','HORSE_RUN','HORSE_SPRINT',
      'HORSE_TURN_LEFT','HORSE_TURN_RIGHT','HORSE_HARD_STOP','HORSE_JUMP','HORSE_LAND','HORSE_HIT'
    ]),
    signature:freezeList(['HORSE_REAR','HORSE_STARTLE'])
  }),
  WOLF:Object.freeze({
    pair:freezeList([
      'WOLF_MOUNT','WOLF_DISMOUNT','WOLF_RIDER_IDLE','WOLF_WALK','WOLF_RUN','WOLF_SPRINT',
      'WOLF_TURN_LEFT','WOLF_TURN_RIGHT','WOLF_HARD_STOP','WOLF_JUMP','WOLF_LAND','WOLF_HIT'
    ]),
    signature:freezeList(['WOLF_GROWL','WOLF_POUNCE','WOLF_BITE'])
  }),
  mountedCombat:freezeList([
    'MOUNTED_SWORD_ATTACK','MOUNTED_SPEAR_THRUST','MOUNTED_BOW_SHOT'
  ])
});

const wildlifePack=pack=>Object.freeze(Object.fromEntries(
  Object.entries(pack).map(([key,value])=>[key,Array.isArray(value)?freezeList(value):value])
));

export const SURVIVAL_WILDLIFE_MOTION_PACKS=Object.freeze({
  HEAVY_QUADRUPED:wildlifePack({
    idle:['WILDLIFE_HEAVY_IDLE','WILDLIFE_HEAVY_BREATH','WILDLIFE_HEAVY_LOOK'],
    locomotion:['WILDLIFE_HEAVY_WALK','WILDLIFE_HEAVY_TROT','WILDLIFE_HEAVY_RUN','WILDLIFE_HEAVY_CHARGE','WILDLIFE_HEAVY_TURN_L','WILDLIFE_HEAVY_TURN_R','WILDLIFE_HEAVY_STOP'],
    acting:['WILDLIFE_HEAVY_SNIFF','WILDLIFE_HEAVY_GRAZE_OR_FORAGE','WILDLIFE_HEAVY_ALERT','WILDLIFE_HEAVY_THREAT'],
    attack:['WILDLIFE_HEAVY_BITE','WILDLIFE_HEAVY_SWIPE','WILDLIFE_HEAVY_RAM'],
    reaction:['WILDLIFE_HEAVY_HIT_FRONT','WILDLIFE_HEAVY_HIT_SIDE','WILDLIFE_HEAVY_STAGGER','WILDLIFE_HEAVY_KNOCKDOWN'],
    death:['WILDLIFE_HEAVY_DEATH_FRONT','WILDLIFE_HEAVY_DEATH_SIDE']
  }),
  LOW_HEAVY_QUADRUPED:wildlifePack({
    idle:['BOAR_IDLE','BOAR_SNIFF_IDLE'],
    locomotion:['BOAR_WALK','BOAR_TROT','BOAR_RUN','BOAR_CHARGE','BOAR_TURN_L','BOAR_TURN_R','BOAR_STOP'],
    acting:['BOAR_ROOT_GROUND','BOAR_SNIFF','BOAR_ALERT','BOAR_THREAT'],
    attack:['BOAR_TUSK_UPPERCUT','BOAR_SIDE_GORE','BOAR_CHARGE_RAM'],
    reaction:['BOAR_HIT_FRONT','BOAR_HIT_SIDE','BOAR_STAGGER','BOAR_KNOCKDOWN'],
    death:['BOAR_DEATH_SIDE','BOAR_DEATH_FORWARD']
  }),
  HOOFED_LIGHT:wildlifePack({
    idle:['HOOFED_IDLE','HOOFED_EAR_FLICK','HOOFED_LOOK'],
    locomotion:['HOOFED_WALK','HOOFED_TROT','HOOFED_RUN','HOOFED_SPRINT','HOOFED_TURN_L','HOOFED_TURN_R','HOOFED_BRAKE'],
    acting:['HOOFED_GRAZE','HOOFED_HEAD_RAISE','HOOFED_ALERT','HOOFED_STARTLE'],
    attack:['HOOFED_FRONT_KICK','HOOFED_REAR_KICK','HOOFED_SHOVE'],
    reaction:['HOOFED_HIT_FRONT','HOOFED_HIT_SIDE','HOOFED_STUMBLE'],
    death:['HOOFED_DEATH_SIDE','HOOFED_DEATH_FORWARD']
  }),
  HOOFED_HEAVY:wildlifePack({
    idle:['HOOFED_HEAVY_IDLE','HOOFED_HEAVY_BREATH','HOOFED_HEAVY_LOOK'],
    locomotion:['HOOFED_HEAVY_WALK','HOOFED_HEAVY_TROT','HOOFED_HEAVY_RUN','HOOFED_HEAVY_CHARGE','HOOFED_HEAVY_TURN_L','HOOFED_HEAVY_TURN_R','HOOFED_HEAVY_STOP'],
    acting:['HOOFED_HEAVY_GRAZE','HOOFED_HEAVY_ALERT','HOOFED_HEAVY_THREAT'],
    attack:['HOOFED_HEAVY_ANTLER_SHOVE','HOOFED_HEAVY_FRONT_KICK','HOOFED_HEAVY_CHARGE'],
    reaction:['HOOFED_HEAVY_HIT_FRONT','HOOFED_HEAVY_HIT_SIDE','HOOFED_HEAVY_STAGGER'],
    death:['HOOFED_HEAVY_DEATH_SIDE','HOOFED_HEAVY_DEATH_FORWARD']
  }),
  CANINE:wildlifePack({
    idle:['CANINE_IDLE','CANINE_BREATH','CANINE_LOOK'],
    locomotion:['CANINE_WALK','CANINE_TROT','CANINE_RUN','CANINE_SPRINT','CANINE_TURN_L','CANINE_TURN_R','CANINE_STOP','CANINE_STALK'],
    acting:['CANINE_SNIFF','CANINE_ALERT','CANINE_GROWL','CANINE_HOWL_OR_BARK'],
    attack:['CANINE_BITE','CANINE_LUNGE_BITE','CANINE_SIDE_BITE'],
    reaction:['CANINE_HIT_FRONT','CANINE_HIT_SIDE','CANINE_STAGGER','CANINE_KNOCKDOWN','CANINE_GET_UP'],
    death:['CANINE_DEATH_SIDE','CANINE_DEATH_FORWARD']
  }),
  CANINE_LIGHT:wildlifePack({
    idle:['CANINE_LIGHT_IDLE','CANINE_LIGHT_EAR_TWITCH','CANINE_LIGHT_LOOK'],
    locomotion:['CANINE_LIGHT_WALK','CANINE_LIGHT_TROT','CANINE_LIGHT_RUN','CANINE_LIGHT_SPRINT','CANINE_LIGHT_TURN_L','CANINE_LIGHT_TURN_R','CANINE_LIGHT_STOP'],
    acting:['CANINE_LIGHT_SNIFF','CANINE_LIGHT_ALERT','CANINE_LIGHT_FLEE_LOOK'],
    attack:['CANINE_LIGHT_BITE','CANINE_LIGHT_LUNGE'],
    reaction:['CANINE_LIGHT_HIT','CANINE_LIGHT_STUMBLE'],
    death:['CANINE_LIGHT_DEATH_SIDE','CANINE_LIGHT_DEATH_FORWARD']
  }),
  SMALL_MAMMAL:wildlifePack({
    idle:['SMALL_MAMMAL_IDLE','SMALL_MAMMAL_LOOK','SMALL_MAMMAL_GROOM'],
    locomotion:['SMALL_MAMMAL_WALK','SMALL_MAMMAL_SCURRY','SMALL_MAMMAL_RUN','SMALL_MAMMAL_TURN','SMALL_MAMMAL_STOP'],
    acting:['SMALL_MAMMAL_FORAGE','SMALL_MAMMAL_SNIFF','SMALL_MAMMAL_ALERT','SMALL_MAMMAL_FLEE'],
    attack:['SMALL_MAMMAL_BITE_OR_SCRATCH'],
    reaction:['SMALL_MAMMAL_HIT','SMALL_MAMMAL_STUN'],
    death:['SMALL_MAMMAL_DEATH']
  }),
  HOPPER:wildlifePack({
    idle:['RABBIT_IDLE','RABBIT_EAR_TWITCH','RABBIT_LOOK'],
    locomotion:['RABBIT_HOP_SLOW','RABBIT_HOP_FAST','RABBIT_SPRINT_HOP','RABBIT_TURN','RABBIT_STOP'],
    acting:['RABBIT_GRAZE','RABBIT_ALERT','RABBIT_FREEZE','RABBIT_FLEE'],
    attack:[],
    reaction:['RABBIT_HIT','RABBIT_STUMBLE'],
    death:['RABBIT_DEATH']
  }),
  HOOFED_CLIMBER:wildlifePack({
    idle:['GOAT_IDLE','GOAT_LOOK','GOAT_HOOF_SHIFT'],
    locomotion:['GOAT_WALK','GOAT_TROT','GOAT_RUN','GOAT_CLIMB_STEP','GOAT_TURN','GOAT_STOP'],
    acting:['GOAT_GRAZE','GOAT_ALERT','GOAT_BALANCE'],
    attack:['GOAT_HEADBUTT','GOAT_REAR_KICK'],
    reaction:['GOAT_HIT','GOAT_STAGGER'],
    death:['GOAT_DEATH_SIDE']
  }),
  GROUND_BIRD:wildlifePack({
    idle:['GROUND_BIRD_IDLE','GROUND_BIRD_HEAD_BOB','GROUND_BIRD_LOOK'],
    locomotion:['GROUND_BIRD_WALK','GROUND_BIRD_RUN','GROUND_BIRD_TURN','GROUND_BIRD_FLAP_HOP','GROUND_BIRD_STOP'],
    acting:['GROUND_BIRD_PECK','GROUND_BIRD_ALERT','GROUND_BIRD_DISPLAY','GROUND_BIRD_FLEE'],
    attack:['GROUND_BIRD_PECK_ATTACK'],
    reaction:['GROUND_BIRD_HIT'],
    death:['GROUND_BIRD_DEATH']
  }),
  BIRD:wildlifePack({
    idle:['BIRD_PERCH_IDLE','BIRD_HEAD_LOOK','BIRD_WING_ADJUST'],
    locomotion:['BIRD_TAKEOFF','BIRD_FLAP_FLY','BIRD_GLIDE','BIRD_BANK_L','BIRD_BANK_R','BIRD_LAND','BIRD_HOP'],
    acting:['BIRD_PECK','BIRD_ALERT','BIRD_CALL','BIRD_FLEE_TAKEOFF'],
    attack:[],
    reaction:['BIRD_AIR_HIT','BIRD_GROUND_HIT'],
    death:['BIRD_FALL_DEATH']
  })
});

const SURVIVAL_WILDLIFE_SPECIES_MOTION=Object.freeze({
  BEAR:'HEAVY_QUADRUPED',
  BOAR:'LOW_HEAVY_QUADRUPED',
  DEER:'HOOFED_LIGHT',
  ELK:'HOOFED_HEAVY',
  MOOSE:'HOOFED_HEAVY',
  BISON:'HEAVY_QUADRUPED',
  WOLF:'CANINE',
  COYOTE:'CANINE_LIGHT',
  FOX:'CANINE_LIGHT',
  RABBIT:'HOPPER',
  RACCOON:'SMALL_MAMMAL',
  SQUIRREL:'SMALL_MAMMAL',
  BEAVER:'SMALL_MAMMAL',
  BADGER:'SMALL_MAMMAL',
  MOUNTAIN_GOAT:'HOOFED_CLIMBER',
  TURKEY:'GROUND_BIRD',
  CROW:'BIRD'
});


export function createMountRiderMotionProfile({mountType='HORSE',platform='ROBLOX'}={}){
  const requested=upper(mountType)||'HORSE';
  const resolved=MOUNT_RIDER_MOTION_PACKS[requested]?requested:'HORSE';
  const pack=MOUNT_RIDER_MOTION_PACKS[resolved];
  return Object.freeze({
    target:'HIGH_END_SHARED_MOUNT_RIDER_PAIR_MOTION',
    platform:upper(platform),
    mountType:resolved,
    groups:Object.freeze({
      pair:pack.pair,
      signature:pack.signature,
      mountedCombat:MOUNT_RIDER_MOTION_PACKS.mountedCombat
    }),
    riderContact:Object.freeze({
      pelvisFollowsMountMass:true,
      handsMaintainReinOrWeaponContact:true,
      feetMaintainStirrupOrBodyContact:true,
      spineCounterMotion:true,
      headGazeIndependentWithinLimits:true,
      jumpAndLandingCompressionShared:true,
      turnLeanAndRecoveryShared:true
    }),
    mountMotion:Object.freeze({
      articulatedGaitRequired:true,
      plantedFootContactRequired:true,
      bodyArcTurnRequired:true,
      accelerationDecelerationRequired:true,
      hardRootSnapForbidden:true,
      riderMayNotRemainRigidWhileMountMoves:true
    }),
    pairAlignment:Object.freeze({
      rootOffsetRequired:true,
      facingRequired:true,
      contactPointsRequired:true,
      heightOffsetRequired:true,
      timingMarkersRequired:true,
      safeSeparationExitRequired:true
    }),
    nativePath:upper(platform)==='ROBLOX'
      ?Object.freeze({rider:'R15_OR_CUSTOM_RIG_ANIMATOR',mount:'CUSTOM_RIG_ANIMATOR',joints:'MOTOR6D_OR_BONES',contact:'IKCONTROL_WHEN_SUPPORTED'})
      :Object.freeze({rider:'HUMANOID_OR_GENERIC_ANIMATOR',mount:'GENERIC_ANIMATOR',joints:'RIG_BONES',contact:'ANIMATION_RIGGING_OR_IK'}),
    gameplayMovementAuthority:false,
    nativeRuntimeVerificationRequired:true,
    productionVerified:false
  });
}

export function createHeroStandardMotionProfile({
  platform='ROBLOX',
  weaponFamily='ONE_HAND_SWORD',
  includeSurvival=true,
  mountType=''
}={}){
  const weapon=upper(weaponFamily)||'ONE_HAND_SWORD';
  const resolvedWeapon=HERO_SURVIVAL_WEAPON_FAMILIES.includes(weapon)?weapon:'ONE_HAND_SWORD';
  const baseMotionIds=freezeList(unique(Object.values(HERO_STANDARD_RIG_MOTION_PACK).flat()));
  const survivalMotionIds=includeSurvival
    ?freezeList(unique([
      ...SURVIVAL_PLAYER_MOTION_PACK.tool,
      ...SURVIVAL_PLAYER_MOTION_PACK.interaction
    ]))
    :freezeList([]);
  const weaponProfile=createDuelCombatMotionLoadout({weaponFamily:resolvedWeapon,platform});
  const mountProfile=mountType?createMountRiderMotionProfile({mountType,platform}):null;
  return Object.freeze({
    target:HERO_STANDARD_RIG_TARGET,
    platform:upper(platform),
    rigProfile:upper(platform)==='ROBLOX'?'R15_OR_COMPATIBLE_CUSTOM_RIG':'HUMANOID_OR_GENERIC',
    basePack:HERO_STANDARD_RIG_MOTION_PACK,
    baseMotionIds,
    baseMotionCount:baseMotionIds.length,
    survivalMotionIds,
    weaponFamily:resolvedWeapon,
    weaponProfile,
    mountProfile,
    quality:Object.freeze({
      fullBodyWeightTransfer:true,
      plantedFootContact:true,
      accelerationDeceleration:true,
      turnFootPlantAndBodyFollow:true,
      speedSynchronizedLocomotion:true,
      transitionCrossFade:true,
      secondaryMotion:true,
      directionalHitReaction:true,
      nonMechanicalIdleVariation:true,
      attackImpactEventSync:true,
      rootOnlyVisibleMotionForbidden:true
    }),
    sharedSourcePolicy:'ONE_SHARED_MOTION_INTENT_AND_REFERENCE_WITH_PLATFORM_NATIVE_RETARGET_VARIANTS',
    directCrossPlatformBinaryReuseForbidden:true,
    nativeRuntimeVerificationRequired:true,
    gameplayAuthority:false,
    productionVerified:false
  });
}

export function createSurvivalPlayerMotionProfile({platform='ROBLOX',tool='AXE'}={}){
  const toolKey=upper(tool)||'AXE';
  const toolMotion={
    AXE:'SURVIVAL_AXE_CHOP_R',
    PICKAXE:'SURVIVAL_PICKAXE_SWING',
    HAMMER:'SURVIVAL_HAMMER_SWING',
    SPEAR:'SURVIVAL_SPEAR_THRUST',
    NONE:'SURVIVAL_TOOL_READY'
  }[toolKey]||'SURVIVAL_TOOL_READY';
  // [모션] 모든 후보는 기존 CC0 GLB 안의 클립을 조회하는 이름일 뿐이다.
  // 실제 원본 파일에 없는 동작을 만들거나 다른 도구의 공격을 임의로 대체하지 않는다.
  const attackName=toolKey==='SPEAR'?'1H_Melee_Attack_Stab'
    :toolKey==='NONE'?'Unarmed_Melee_Attack_Punch_A':'1H_Melee_Attack_Chop';
  const cc0Clips=Object.freeze({
    idle:'Idle',walk:'Walking_A',run:'Running_A',hit:'Hit_A',death:'Death_A',
    dodge:'Dodge_Forward',block:'Block',interact:'Interact',attack:attackName
  });
  const cc0ClipCandidates=Object.freeze({
    idle:freezeList([cc0Clips.idle,'Idle_A','Idle_B']),
    walk:freezeList([cc0Clips.walk,'Walking_B','Walking']),
    run:freezeList([cc0Clips.run,'Running_B','Running']),
    hit:freezeList([cc0Clips.hit,'Hit_B']),
    death:freezeList([cc0Clips.death,'Death_B']),
    dodge:freezeList([cc0Clips.dodge]),
    block:freezeList([cc0Clips.block]),
    interact:freezeList([cc0Clips.interact]),
    attack:freezeList([attackName])
  });
  return Object.freeze({
    target:'POLISHED_STYLIZED_SURVIVAL_CHARACTER_MOTION',
    platform:upper(platform),
    tool:toolKey,
    primaryToolMotion:toolMotion,
    // 시각 상태만 고르고 기존 게임의 스탯/공격시각/저장 구조는 유지한다.
    cc0Clips,
    cc0ClipCandidates,
    clipSelection:Object.freeze({
      verifiedSourceClipsOnly:true,
      incompatibleWeaponFallbackForbidden:true,
      missingAttackMayNotBorrowIdleOrWalk:true,
      oneShotReplayOnAuthoritativeAttackTimestamp:true,
      locomotionTransitionKeepsGameplayRoot:true,
      actualRigAndMobileQualityMustBeVerified:true
    }),
    groups:SURVIVAL_PLAYER_MOTION_PACK,
    mechanics:Object.freeze({
      accelerationBodyLean:true,
      startStopWeightShift:true,
      turnFootPlant:true,
      sprintArmDrive:true,
      crouchCenterOfMassLowered:true,
      jumpLandCompression:true,
      toolGripAlignment:true,
      toolStrikeUsesHipsSpineShoulders:true,
      interactionHandsReachTarget:true
    }),
    nativePath:upper(platform)==='ROBLOX'
      ?Object.freeze({primary:'ANIMATOR_ANIMATIONTRACK',cleanup:'MOTOR6D_OR_BONE_TRANSFORM',contact:'IKCONTROL_WHEN_AVAILABLE',rootOnlyForbidden:true})
      :Object.freeze({primary:'ANIMATOR_CLIP',cleanup:'HUMANOID_RETARGET_AVATAR_MASK',contact:'ANIMATION_RIGGING_OR_IK',rootOnlyForbidden:true}),
    rootTranslationOwnedByGameplay:true,
    nativeRuntimeVerificationRequired:true,
    productionVerified:false
  });
}

export function createSurvivalWildlifeMotionProfile({species='BEAR',platform='ROBLOX'}={}){
  const key=upper(species)||'BEAR';
  const family=SURVIVAL_WILDLIFE_SPECIES_MOTION[key]||'HEAVY_QUADRUPED';
  const groups=SURVIVAL_WILDLIFE_MOTION_PACKS[family];
  return Object.freeze({
    target:'POLISHED_STYLIZED_SURVIVAL_WILDLIFE_MOTION',
    platform:upper(platform),
    species:SURVIVAL_WILDLIFE_SPECIES_MOTION[key]?key:'BEAR',
    family,
    groups,
    motionIds:freezeList(unique(Object.values(groups).flat())),
    mechanics:Object.freeze({
      fourLimbOrSpeciesSpecificGait:true,
      spineCompressionAndExtension:true,
      headCounterBalance:true,
      plantedFootContact:true,
      accelerationAndBrakingVisible:true,
      turnUsesBodyArcNotRootSnap:true,
      attackStartsFromBodyWeightShift:true,
      hitReactionMatchesImpactDirection:true,
      deathUsesMassAndGroundContact:true,
      tailEarWingSecondaryMotionWhenApplicable:true
    }),
    nativePath:upper(platform)==='ROBLOX'
      ?Object.freeze({primary:'ANIMATIONCONTROLLER_OR_HUMANOID_ANIMATOR',joints:'MOTOR6D_OR_BONES',contact:'IKCONTROL_WHEN_SUPPORTED',rootOnlyForbidden:true})
      :Object.freeze({primary:'GENERIC_OR_HUMANOID_ANIMATOR',joints:'RIG_BONES',contact:'ANIMATION_RIGGING_OR_IK',rootOnlyForbidden:true}),
    runtimeQuality:Object.freeze({
      noFootSlide:true,
      noRigidBodyGlide:true,
      noInstantRootTurn:true,
      gaitSpeedSynced:true,
      mobileSilhouetteReadable:true
    }),
    nativeRuntimeVerificationRequired:true,
    productionVerified:false
  });
}

export const MOTION_COMPOSITION_CHANNELS=Object.freeze([
  'ROOT','LOCOMOTION','LOWER_BODY','PELVIS_SPINE','UPPER_BODY','LEFT_ARM','RIGHT_ARM','HEAD_GAZE',
  'TAIL','WINGS','EXTRA_LIMBS','BODY_WAVE','TENTACLES','SWARM_FORMATION','SECONDARY_MOTION','PROCEDURAL_CORRECTION',
  'VFX_PRESENTATION','AUDIO_PRESENTATION','CAMERA_PRESENTATION'
]);

export const MOTION_DNA_FIELDS=Object.freeze([
  'MOTION_ID','BODY_PLAN','RIG_PROFILE','SPECIES_OR_ARCHETYPE','STANCE','STYLE_FAMILY','WEAPON_FAMILY',
  'LEAD_SIDE','HAND_USAGE','DIRECTION','SPEED_CLASS','WEIGHT_CLASS','AIRBORNE_STATE','HEIGHT_CLASS',
  'COMBAT_ROLE','SKILL_ROLE','DEFENSE_ROLE','REACTION_ROLE','INTERACTION_ROLE','TRAVERSAL_ROLE',
  'CONTACT_LIMB','CONTACT_PHASE','STARTUP_CLASS','RECOVERY_CLASS','TRAVEL_VECTOR','ROOT_MOTION_MODE',
  'MIRROR_SAFE','LOOPABLE','PAIR_ROLE','ENVIRONMENT_TAGS','COMPATIBILITY_TAGS','EXCLUSION_TAGS',
  'PLATFORM_VARIANT','SOURCE_PROVENANCE','STYLE_VARIANT_PARENT','RUNTIME_VERIFICATION_STATE'
]);

export const MOTION_GRAMMARS=Object.freeze({
  attack:Object.freeze(['NEUTRAL','ANTICIPATION','STARTUP','ACTIVE_CONTACT','RECOIL','RECOVERY']),
  defense:Object.freeze(['NEUTRAL','READ','BLOCK_OR_EVADE','CONTACT_OR_CLEAR','COUNTER_OPTION','RECOVERY']),
  skill:Object.freeze(['PREPARE','CHARGE_OR_CHANNEL','AIM_OR_TARGET','RELEASE','IMPACT_RESPONSE','RECOVERY']),
  traversal:Object.freeze(['PREPARE','TAKEOFF_OR_ENTRY','TRAVEL','CONTACT_OR_EXIT','RECOVERY']),
  pair:Object.freeze(['ALIGN','LOCK','EXECUTE','IMPACT','SEPARATE','RECOVERY'])
});

export const MOTION_LIBRARY_GRAPH_NODES=Object.freeze([
  'CHARACTER_ARCHETYPE_LIBRARY','CREATURE_RIG_LIBRARY','ACTION_MOTION_LIBRARY','WEAPON_MOTION_LIBRARY',
  'SKILL_MOTION_LIBRARY','REACTION_MOTION_LIBRARY','PAIR_MOTION_LIBRARY','VFX_LIBRARY',
  'ENVIRONMENT_KIT_LIBRARY','UI_PRESENTATION_LIBRARY'
]);

export const MOTION_MUTATIONS=Object.freeze([
  'MIRROR','STANCE_SWAP','LEAD_SIDE_SWAP','POSE_EXAGGERATION','ANTICIPATION_SCALE','RECOVERY_CURVE',
  'OVERSHOOT_SETTLE','STRIDE_PRESENTATION','ATTACK_ARC_PRESENTATION','WEIGHT_PRESENTATION','STYLE_MODIFIER'
]);

export const MOTION_MUTATION_FORBIDDEN=Object.freeze([
  'DAMAGE_CHANGE','HITBOX_CHANGE','COOLDOWN_CHANGE','UNAPPROVED_MOVEMENT_SPEED_CHANGE',
  'CONTACT_MARKER_DESYNC','RIG_BREAKAGE'
]);

export function createDuelCombatMotionLoadout({
  weaponFamily='UNARMED',
  martialStyle='MMA_HYBRID',
  platform='ROBLOX',
  bodyPlan='HUMANOID',
  actorClass='PLAYER'
}={}){
  const aliases=Object.freeze({
    SWORD:'ONE_HAND_SWORD',
    GREAT_SWORD:'TWO_HAND_SWORD',
    GREATSWORD:'TWO_HAND_SWORD',
    DUAL_SWORD:'DUAL_BLADE',
    DUAL_BLADES:'DUAL_BLADE',
    KATANA_SWORD:'KATANA',
    STAFF:'STAFF_OR_WAND',
    WAND:'STAFF_OR_WAND',
    SHIELD:'SHIELD_SWORD'
  });
  if(!['HUMANOID','HUMANOID_UNDEAD','HEAVY_BIPED','BOSS_BIPED','BIPED','R15','R6'].includes(upper(bodyPlan)))
    throw Error('BIPED_COMBAT_RIG_REQUIRED:'+upper(bodyPlan));
  const requested=upper(weaponFamily)||'UNARMED';
  const resolvedWeapon=aliases[requested]||requested;
  const activeWeapon=WEAPON_COMBAT_MOTION_PACKS[resolvedWeapon]?resolvedWeapon:'UNARMED';
  const weaponPack=WEAPON_COMBAT_MOTION_PACKS[activeWeapon];
  const styleKey=activeWeapon==='UNARMED'
    ?(UNARMED_MARTIAL_ARTS_STYLES[upper(martialStyle)]?upper(martialStyle):'MMA_HYBRID')
    :null;
  const martialPack=styleKey?UNARMED_MARTIAL_ARTS_STYLES[styleKey]:null;
  const merge=(...groups)=>freezeList(unique(groups.flatMap(value=>Array.isArray(value)?value:[])));
  const groups=Object.freeze({
    stance:merge(weaponPack.stance,martialPack?.stance),
    footwork:merge(weaponPack.footwork,martialPack?.footwork),
    lightCombo:merge(weaponPack.lightCombo,martialPack?.lightCombo),
    heavy:merge(weaponPack.heavy,martialPack?.heavy),
    gapCloser:merge(weaponPack.gapCloser,martialPack?.gapCloser),
    aerial:merge(weaponPack.aerial,martialPack?.aerial),
    defense:merge(weaponPack.defense,martialPack?.defense),
    grapple:merge(weaponPack.grapple,martialPack?.grapple),
    finisher:merge(weaponPack.finisher,martialPack?.finisher),
    reactions:DUEL_REACTION_MOTIONS,
    recovery:DUEL_RECOVERY_MOTIONS
  });
  const motionIds=freezeList(unique(Object.values(groups).flat()));
  // 기존 무기 동작을 30가지의 서로 다른 연계로 결합한다.
  // 각 단계의 판정·취소·타격 시각은 게임플레이가 소유하며, 이것은 모션 편집·선택 정보다.
  const patterns=Object.freeze([
    ['lightCombo','lightCombo','heavy'],['footwork','lightCombo','heavy'],
    ['defense','lightCombo','lightCombo'],['gapCloser','lightCombo','finisher'],
    ['aerial','lightCombo','heavy'],['lightCombo','heavy','finisher']
  ]);
  const weaponChains=Object.freeze(Array.from({length:30},(_,slot)=>{
    const pattern=patterns[Math.floor(slot/5)],variation=slot%5;
    const steps=pattern.map((group,index)=>{
      const options=groups[group].length?groups[group]:groups.lightCombo;
      return Object.freeze({
        group,motionId:options[(variation+index*2+Math.floor(slot/5))%options.length],
        sourceClipRequired:true,rigAndContactCompatibilityRequired:true
      });
    });
    return Object.freeze({
      id:activeWeapon+'_CHAIN_'+String(slot+1).padStart(2,'0'),
      weaponFamily:activeWeapon,steps:Object.freeze(steps),
      blend:Object.freeze({crossFadeSeconds:.12,poseVelocityMatching:true,footPlantAware:true,
        gripContinuity:true,inertialRecovery:true}),
      contactMarkerUnchanged:true,comboGameplayWindowUnchanged:true,
      runtimeVerified:false,productionVerified:false,gameplayAuthority:false
    });
  }));

  return Object.freeze({
    target:DUEL_COMBAT_MOTION_TARGET,
    platform:upper(platform),
    weaponFamily:activeWeapon,
    martialStyle:styleKey,
    groups,
    motionIds,
    actorClass:upper(actorClass),bodyPlan:upper(bodyPlan),
    sharedBaseMotions:SHARED_BIPED_COMBAT_30,
    weaponChains,composableMotionSlotCount:SHARED_BIPED_COMBAT_30.length+weaponChains.length,
    bipedNpcSharesCharacterActionRoles:true,
    roleReuseRequiresCompatibleArticulatedRig:true,
    motionPlansRequireNativeClipAndRuntimeEvidence:true,
    requiredRoles:DUEL_COMBAT_REQUIRED_ROLES,
    comboGrammar:Object.freeze(['NEUTRAL','STARTUP','ACTIVE_CONTACT','RECOVERY','LINK_OR_END']),
    referencePolicy:'MATCH_RESPONSIVE_DUEL_FEEL_WITH_ORIGINAL_OR_LICENSE_VERIFIED_MOTION',
    exactThirdPartyClipCopy:false,
    nativeRuntimeVerificationRequired:true,
    productionVerified:false,
    gameplayAuthority:false
  });
}


// 공용 직업·스킬·몬스터 제작: 장르 중립 모션 원본 규칙이며 게임 판정과 무관하다.
const splitMotionRoles=value=>freezeList(text(value).split(/\s+/).filter(Boolean));
const careerMotionNode=(parent,gear,stance,locomotion,attacks,defense,skills,interactions,signature)=>Object.freeze({
  parent:upper(parent)||null,
  weaponFamilies:splitMotionRoles(gear),
  roles:Object.freeze({
    stance:splitMotionRoles(stance),locomotion:splitMotionRoles(locomotion),
    attacks:splitMotionRoles(attacks),defense:splitMotionRoles(defense),
    interactions:splitMotionRoles(interactions),signature:splitMotionRoles(signature)
  }),
  skills:splitMotionRoles(skills)
});

// 공통→계열→직업→상위 직업. 직업을 늘리는 대신 상속된 실동작 요구·전용 실루엣을 보존한다.
export const COMMON_CAREER_MOTION_HIERARCHY=Object.freeze({
  ADVENTURER:careerMotionNode('','UNARMED','NEUTRAL_READY','IDLE WALK RUN START STOP TURN JUMP LAND','BASIC_STRIKE','BRACE EVADE','', 'PICKUP OPEN CARRY INTERACT','ADVENTURER_READY'),
  MARTIAL:careerMotionNode('ADVENTURER','ONE_HAND_SWORD','MARTIAL_READY','COMBAT_STEP PIVOT BACKSTEP','WEAPON_LIGHT WEAPON_HEAVY','WEAPON_GUARD PARRY','BATTLE_FOCUS:BUFF','','MARTIAL_WEIGHT_TRANSFER'),
  SWORDSMAN:careerMotionNode('MARTIAL','ONE_HAND_SWORD TWO_HAND_SWORD','SWORD_GUARD','SWORD_FOOTWORK','SWORD_SLASH_R SWORD_SLASH_L SWORD_THRUST','SWORD_PARRY','SWORD_CRESCENT:CHARGE SWORD_COUNTER:COUNTER','','SWORD_EDGE_CONTROL'),
  SAMURAI:careerMotionNode('SWORDSMAN','KATANA','KATANA_CHUDAN KATANA_SHEATH_READY','KATANA_SLIDING_STEP KATANA_PIVOT','KATANA_DRAW_CUT KATANA_DIAGONAL_CUT KATANA_RISING_CUT','KATANA_DEFLECT','IAI_DRAW:CHARGE MOON_CUT:COMBO SHEATH_COUNTER:COUNTER','','SAMURAI_DRAW_AND_SHEATH'),
  KENSEI:careerMotionNode('SAMURAI','KATANA','KENSEI_STILLNESS','KENSEI_ONE_STEP','KENSEI_INSTANT_CUT KENSEI_CHAIN_CUT','KENSEI_BLADE_PARRY','KENSEI_FIVE_CUTS:COMBO KENSEI_FINAL_DRAW:ULTIMATE','','KENSEI_SILENT_FINISH'),
  RONIN:careerMotionNode('SAMURAI','KATANA','RONIN_LOW_GUARD','RONIN_UNEVEN_STEP','RONIN_LOW_SWEEP RONIN_REVERSAL_CUT','RONIN_DODGE_PARRY','RONIN_COUNTER_DASH:DASH RONIN_WIND_CUT:CHARGE','','RONIN_BROKEN_RHYTHM'),
  KNIGHT:careerMotionNode('MARTIAL','ONE_HAND_SWORD SHIELD_SWORD','SHIELD_FORWARD','KNIGHT_PLANTED_STEP KNIGHT_CHARGE','KNIGHT_SHIELD_BASH KNIGHT_SWORD_THRUST','SHIELD_WALL KNIGHT_PARRY','SHIELD_WALL:GUARD KNIGHT_LUNGE:DASH','','KNIGHT_WEIGHT_BRACE'),
  PALADIN:careerMotionNode('KNIGHT','SHIELD_SWORD','PALADIN_OATH_STANCE','PALADIN_GROUND_ADVANCE','PALADIN_LIGHT_CLEAVE','PALADIN_BLOCK','RADIANT_GUARD:GUARD OATH_BURST:AREA LIGHT_RESTORE:HEAL','','PALADIN_SHIELD_RAISE'),
  BERSERKER:careerMotionNode('MARTIAL','AXE TWO_HAND_SWORD HAMMER','BERSERKER_WIDE_STANCE','HEAVY_STOMP_STEP','BERSERKER_WILD_SWING BERSERKER_OVERHEAD','BERSERKER_BRACE','WAR_CRY:CHANNEL GROUND_BREAKER:AREA','','BERSERKER_SHOULDER_INERTIA'),
  LANCER:careerMotionNode('MARTIAL','SPEAR','SPEAR_LOW_READY','SPEAR_PIVOT SPRINT_LUNGE','SPEAR_TRIPLE_THRUST SPEAR_UPSWEEP','SPEAR_SHAFT_GUARD','PIERCING_LUNGE:DASH SPEAR_WHIRL:COMBO','','SPEAR_EXTENDED_SILHOUETTE'),
  DRAGOON:careerMotionNode('LANCER','SPEAR','DRAGOON_AIR_READY','DRAGOON_LEAP DRAGOON_AERIAL_TURN','DRAGOON_FALLING_THRUST','DRAGOON_AIR_EVADE','DRAGOON_DIVE:DASH DRAGOON_SKY_BREAK:ULTIMATE','','DRAGOON_AIR_CONTACT'),
  MONK:careerMotionNode('MARTIAL','UNARMED STAFF_OR_WAND','MONK_OPEN_PALM','MONK_CENTERED_STEP','MONK_PALM_CHAIN MONK_SPIN_KICK','MONK_CATCH_COUNTER','PALM_WAVE:AREA INNER_FOCUS:CHANNEL','','MONK_HIP_SHOULDER_CHAIN'),
  DUELIST:careerMotionNode('SWORDSMAN','ONE_HAND_SWORD DAGGER','DUELIST_SIDE_GUARD','DUELIST_LUNGE DUELIST_PIVOT','DUELIST_RIPOSTE DUELIST_FEINT','DUELIST_DEFLECT','DUELIST_FLASH_STEP:DASH DUELIST_FINAL_THRUST:CHARGE','','DUELIST_BLADE_POINT'),
  RANGED:careerMotionNode('ADVENTURER','BOW','RANGED_READY','AIM_STRAFE RETREAT_STEP','AIM_RELEASE','EVADE_SHOT','TARGET_FOCUS:CHANNEL','','RANGED_STABLE_AIM'),
  ARCHER:careerMotionNode('RANGED','BOW','BOW_HALF_DRAW','ARCHER_SIDE_STEP','BOW_DRAW_RELEASE BOW_ARC_SHOT','BOW_BACKSTEP','PIERCING_ARROW:PROJECTILE ARROW_RAIN:AREA','','ARCHER_STRING_RELEASE'),
  RANGER:careerMotionNode('ARCHER','BOW DAGGER','RANGER_FOREST_READY','RANGER_SILENT_WALK RANGER_ROLL','RANGER_TRACKING_SHOT RANGER_DAGGER','RANGER_EVADE','RANGER_SNARE:TRAP RANGER_MARK:CHANNEL','','RANGER_TERRAIN_READ'),
  SNIPER:careerMotionNode('RANGED','FIREARM BOW','SNIPER_BRACED_AIM','SNIPER_CROUCH_STEP','SNIPER_PRECISION_FIRE','SNIPER_ROLL_BACK','SNIPER_FOCUS:CHANNEL SNIPER_BREAK_SHOT:PROJECTILE','','SNIPER_RECOIL_RECENTER'),
  GUNSLINGER:careerMotionNode('RANGED','FIREARM','GUNSLINGER_HIP_READY','GUNSLINGER_CIRCLE_STEP','GUNSLINGER_QUICK_DRAW GUNSLINGER_RELOAD','GUNSLINGER_DODGE_SHOT','GUNSLINGER_BURST:COMBO GUNSLINGER_ROLL_SHOT:DASH','','GUNSLINGER_DRAW_SPIN'),
  STEALTH:careerMotionNode('ADVENTURER','DAGGER','STEALTH_LOW_READY','SNEAK CROUCH_MOVE SIDE_SLIP','STEALTH_STRIKE','STEALTH_EVADE','VANISH:STANCE','','LOW_SILHOUETTE'),
  ROGUE:careerMotionNode('STEALTH','DAGGER','ROGUE_REVERSE_GRIP','ROGUE_TUMBLE ROGUE_FAST_PIVOT','ROGUE_DOUBLE_STAB ROGUE_FEINT','ROGUE_SLIP','ROGUE_SMOKE:TRAP ROGUE_DASH:DASH','','ROGUE_ASYMMETRIC_GUARD'),
  ASSASSIN:careerMotionNode('ROGUE','DAGGER','ASSASSIN_STILL_READY','ASSASSIN_BLIND_SIDE_STEP','ASSASSIN_NECK_LEVEL_STRIKE ASSASSIN_SILENT_CHAIN','ASSASSIN_PARRY','ASSASSIN_SHADOW_STEP:DASH ASSASSIN_EXECUTION:CHARGE','','ASSASSIN_DELIBERATE_STILLNESS'),
  NINJA:careerMotionNode('ROGUE','DAGGER KATANA','NINJA_LOW_STANCE','NINJA_WALL_ENTRY NINJA_ROLL','NINJA_CROSS_SLASH NINJA_SHURIKEN_THROW','NINJA_AIR_DODGE','NINJA_SMOKE:TRAP NINJA_AFTERIMAGE:DASH','','NINJA_WALL_CONTACT'),
  SHADOW_DANCER:careerMotionNode('NINJA','DAGGER KATANA','SHADOW_DANCER_BLENDED_GUARD','SHADOW_DANCER_SPIN_EVADE','SHADOW_DANCER_CROSS_CUT','SHADOW_DANCER_COUNTER','SHADOW_DANCER_CHAIN:COMBO SHADOW_DANCER_FINISH:ULTIMATE','','SHADOW_DANCER_SILHOUETTE'),
  ARCANE:careerMotionNode('ADVENTURER','STAFF_OR_WAND','ARCANE_FOCUS_READY','CAST_WALK CAST_PIVOT','ARCANE_RELEASE','ARCANE_WARD','MAGIC_FOCUS:CHANNEL','','ARCANE_HAND_GESTURE'),
  MAGE:careerMotionNode('ARCANE','STAFF_OR_WAND','MAGE_STAFF_BRACE','MAGE_CAST_STEP','MAGE_BOLT_CAST','MAGE_MAGIC_GUARD','ARCANE_BOLT:PROJECTILE ARCANE_RING:AREA','','MAGE_STAFF_CONTACT'),
  ELEMENTALIST:careerMotionNode('MAGE','STAFF_OR_WAND','ELEMENTAL_FOCUS','ELEMENTAL_RITUAL_STEP','ELEMENTAL_PROJECTILE','ELEMENTAL_BARRIER','ELEMENTAL_BURST:AREA ELEMENTAL_BEAM:BEAM','','ELEMENTAL_HAND_CONDUCTION'),
  BATTLEMAGE:careerMotionNode('MAGE','STAFF_OR_WAND ONE_HAND_SWORD','BATTLEMAGE_SPELL_BLADE','BATTLEMAGE_CAST_DASH','BATTLEMAGE_SPELL_SLASH','BATTLEMAGE_PARRY','ARCANE_EDGE:COMBO ARCANE_BLINK:DASH','','BATTLEMAGE_SWORD_CAST_CHAIN'),
  SUMMONER:careerMotionNode('MAGE','STAFF_OR_WAND','SUMMONER_COMMAND_READY','SUMMON_CIRCLE_STEP','SUMMONER_STAFF_GESTURE','SUMMONER_RETREAT','SPIRIT_CALL:SUMMON SUMMONER_LINK:CHANNEL','','SUMMONER_FOCUS_HANDS'),
  NECROMANCER:careerMotionNode('SUMMONER','STAFF_OR_WAND','NECROMANCER_CROOKED_STANCE','NECROMANCER_HEAVY_STEP','NECROMANCER_CURSE_GESTURE','NECROMANCER_SHROUD','BONE_CALL:SUMMON DARK_SIGIL:AREA','','NECROMANCER_UNDEAD_SILHOUETTE'),
  FAITH:careerMotionNode('ADVENTURER','STAFF_OR_WAND','FAITH_PRAYER_READY','FAITH_GENTLE_STEP','FAITH_STRIKE','FAITH_WARD','BLESSING:BUFF','','FAITH_HAND_RAISE'),
  CLERIC:careerMotionNode('FAITH','STAFF_OR_WAND HAMMER','CLERIC_SHIELD_PRAYER','CLERIC_PROTECT_STEP','CLERIC_MACE_SWING','CLERIC_GUARD','RESTORE:HEAL SANCTUARY:AREA','','CLERIC_CARE_GESTURE'),
  PRIEST:careerMotionNode('CLERIC','STAFF_OR_WAND','PRIEST_BLESSING','PRIEST_CIRCLE_STEP','PRIEST_LIGHT_CAST','PRIEST_PROTECT','GREATER_RESTORE:HEAL PURIFY:AREA','','PRIEST_LIGHT_HANDS'),
  NATURE:careerMotionNode('ADVENTURER','STAFF_OR_WAND','NATURE_READY','NATURE_TRAIL_STEP','NATURE_STRIKE','NATURE_EVADE','NATURE_LISTEN:CHANNEL','','NATURE_BODY_FLOW'),
  DRUID:careerMotionNode('NATURE','STAFF_OR_WAND','DRUID_ROOTED_STANCE','DRUID_WILD_STEP','DRUID_VINE_CAST','DRUID_BARK_GUARD','VINE_BIND:TRAP WILD_FORM:TRANSFORM','','DRUID_TRANSFORM_STAGING'),
  BEASTMASTER:careerMotionNode('NATURE','BOW STAFF_OR_WAND','BEASTMASTER_COMMAND_READY','BEASTMASTER_COMPANION_STEP','BEASTMASTER_BOW_STRIKE','BEASTMASTER_BACKSTEP','BEAST_COMMAND:COMMAND PACK_CALL:SUMMON','','BEASTMASTER_ANIMAL_EYE_LINE'),
  ENGINEERING:careerMotionNode('ADVENTURER','GADGET','ENGINEER_TOOL_READY','ENGINEER_WORK_STEP','GADGET_USE','ENGINEER_DUCK','ASSEMBLE:REPAIR','','ENGINEER_TOOL_GRIP'),
  MECHANIST:careerMotionNode('ENGINEERING','GADGET FIREARM','MECHANIST_STABLE_BRACE','MECHANIST_REPAIR_STEP','MECHANIST_GADGET_FIRE','MECHANIST_COVER','DEPLOY_TURRET:SUMMON MECHANICAL_BURST:PROJECTILE','','MECHANIST_RECOIL_TOOL'),
  ALCHEMIST:careerMotionNode('ENGINEERING','GADGET','ALCHEMIST_FLASK_READY','ALCHEMIST_MEASURED_STEP','ALCHEMIST_FLASK_THROW','ALCHEMIST_DUCK','THROW_FLASK:PROJECTILE ALCHEMY_MIX:REPAIR','','ALCHEMIST_GLASS_HANDLING'),
  ARTISAN:careerMotionNode('ADVENTURER','TOOL','CRAFT_WORK_READY','CRAFT_STEP','TOOL_SWING','TOOL_BRACE','WORK_FOCUS:CHANNEL','CRAFT USE_TOOL','ARTISAN_HAND_TOOL_CONTACT'),
  BLACKSMITH:careerMotionNode('ARTISAN','HAMMER TOOL','FORGE_HAMMER_READY','FORGE_ANVIL_STEP','FORGE_HAMMER_SWING','FORGE_SHIELD_FACE','FORGE_METAL:REPAIR QUENCH:INTERACT','FORGE HEAT_METAL','BLACKSMITH_IMPACT_SETTLE'),
  BUILDER:careerMotionNode('ARTISAN','TOOL HAMMER','BUILDER_WEIGHTED_STANCE','BUILDER_CARRY_STEP','BUILDER_HAMMER_SWING','BUILDER_SUPPORT_BRACE','PLACE_STRUCTURE:INTERACT REPAIR_STRUCTURE:REPAIR','CARRY BUILD REPAIR','BUILDER_TWO_HAND_CARRY'),
  FARMER:careerMotionNode('ARTISAN','TOOL','FARMER_HARVEST_READY','FARMER_FIELD_WALK','FARMER_HOE_SWING','FARMER_STEP_BACK','HARVEST:INTERACT PLANT_SEED:INTERACT','WATER CARRY GATHER','FARMER_GROUND_REACH'),
  CHEF:careerMotionNode('ARTISAN','TOOL','CHEF_BOARD_READY','CHEF_KITCHEN_STEP','CHEF_KNIFE_CHOP','CHEF_HEAT_REACT','COOK_DISH:INTERACT SERVE_MEAL:INTERACT','CHOP STIR SERVE','CHEF_REPETITIVE_HAND_CRAFT'),
  MERCHANT:careerMotionNode('ADVENTURER','UNARMED','MERCHANT_SOCIAL_READY','MERCHANT_MARKET_WALK','','MERCHANT_STEP_BACK','BARTER:INTERACT SHOW_GOODS:INTERACT','TRADE INSPECT OFFER','MERCHANT_HAND_SHOWCASE'),
  PERFORMER:careerMotionNode('ADVENTURER','UNARMED','PERFORMER_STAGE_READY','PERFORMER_RHYTHM_STEP','PERFORMER_SPIN','PERFORMER_GRACE_STEP','PERFORMANCE:PERFORM','','PERFORMER_DYNAMIC_GESTURE'),
  BARD:careerMotionNode('PERFORMER','INSTRUMENT','BARD_MUSIC_READY','BARD_RHYTHM_WALK','BARD_INSTRUMENT_ACCENT','BARD_COVER','BARD_SONG:CHANNEL ENCORE:PERFORM','PLAY_INSTRUMENT','BARD_FINGER_RHYTHM'),
  DANCER:careerMotionNode('PERFORMER','UNARMED','DANCER_BALANCED_STANCE','DANCER_SPIN DANCER_LEAP','DANCER_SWEEP','DANCER_EVADE','DANCE_CHAIN:COMBO DANCE_FINISH:PERFORM','','DANCER_FOOT_AND_ARM_ARCS'),
  COMMAND:careerMotionNode('ADVENTURER','ONE_HAND_SWORD','COMMAND_READY','COMMAND_STEP','COMMAND_STRIKE','COMMAND_GUARD','COMMAND_SIGNAL:COMMAND','','COMMAND_ARM_GESTURE'),
  COMMANDER:careerMotionNode('COMMAND','ONE_HAND_SWORD','COMMANDER_BANNER_READY','COMMANDER_ADVANCE','COMMANDER_SWORD_SIGNAL','COMMANDER_DEFLECT','RALLY_BANNER:COMMAND HOLD_LINE:GUARD','','COMMANDER_FIELD_READ'),
  TACTICIAN:careerMotionNode('COMMANDER','GADGET ONE_HAND_SWORD','TACTICIAN_MAP_READY','TACTICIAN_STEP_BACK','TACTICIAN_DIRECT','TACTICIAN_EVADE','TACTICAL_SIGNAL:COMMAND DEPLOY_MARKER:TRAP','POINT MAP_READ','TACTICIAN_FINGER_POINT'),
  SAILOR:careerMotionNode('ADVENTURER','TOOL ONE_HAND_SWORD','SAILOR_ROPE_READY','SAILOR_DECK_BALANCE','SAILOR_CUTLASS_SWING','SAILOR_ROLL','ANCHOR_PULL:INTERACT SAIL_SIGNAL:COMMAND','ROPE_PULL OAR_ROW','SAILOR_DECK_WEIGHT_SHIFT')
});

// 공용 캐릭터 계층이 실제 3D 스킨 마스터를 빌려 쓰는 경로. 게임별 외형/장비 적응 필요.
export const COMMON_CAREER_VISUAL_MASTERS=Object.freeze({
 ADVENTURER:'traveler',MARTIAL:'guardian',SWORDSMAN:'samurai',SAMURAI:'samurai',
 KNIGHT:'guardian',PALADIN:'guardian',BERSERKER:'guardian',LANCER:'lancer',
 RANGED:'archer',ARCHER:'archer',RANGER:'archer',SNIPER:'archer',GUNSLINGER:'rogue',
 STEALTH:'rogue',ROGUE:'rogue',ASSASSIN:'rogue',NINJA:'rogue',
 ARCANE:'mage',MAGE:'mage',ELEMENTALIST:'mage',SUMMONER:'mage',NECROMANCER:'mage',
 FAITH:'mage',CLERIC:'mage',PRIEST:'mage',NATURE:'archer',DRUID:'mage',BEASTMASTER:'archer',
 ENGINEERING:'blacksmith',MECHANIST:'blacksmith',ALCHEMIST:'mage',
 ARTISAN:'blacksmith',BLACKSMITH:'blacksmith',BUILDER:'blacksmith',FARMER:'traveler',CHEF:'blacksmith',
 MERCHANT:'traveler',PERFORMER:'traveler',BARD:'traveler',DANCER:'traveler',
 COMMAND:'guardian',COMMANDER:'guardian',TACTICIAN:'guardian',SAILOR:'traveler'
});
export const COMMON_CAREER_NATIVE_SOURCE_ACTION=Object.freeze({
 samurai:'SAMURAI_IAI_DRAW',archer:'ARCHER_DRAW_RELEASE',
 mage:'MAGE_AREA_CAST',rogue:'ROGUE_BACKSTEP_CUT',
 lancer:'LANCER_SPEAR_THRUST',blacksmith:'BLACKSMITH_FORGE_HAMMER'
});

export const COMMON_GENRE_MOTION_CONTEXTS=Object.freeze({
  ACTION_RPG:freezeList(['stance','locomotion','attacks','defense','skills','signature']),
  // 그래픽/모션만 투영한다. 턴 순서·스킬 비용·퍼즐 판정은 기존 게임이 소유한다.
  JRPG:freezeList(['stance','locomotion','attacks','defense','skills','interactions','signature']),
  TRADITIONAL_RPG:freezeList(['stance','attacks','defense','skills','interactions','signature']),
  ACTION_PUZZLE:freezeList(['locomotion','defense','interactions','skills','signature']),
  CASUAL:freezeList(['stance','locomotion','interactions','skills','signature']),
  MMORPG:freezeList(['stance','locomotion','attacks','defense','skills','interactions','signature']),
  ROGUELIKE:freezeList(['locomotion','attacks','defense','skills','signature']),
  FIGHTING:freezeList(['stance','locomotion','attacks','defense','skills','signature']),
  MOBA:freezeList(['locomotion','attacks','defense','skills','signature']),
  TACTICAL_RPG:freezeList(['stance','attacks','defense','skills','interactions','signature']),
  SURVIVAL:freezeList(['locomotion','defense','attacks','interactions','skills','signature']),
  SANDBOX:freezeList(['locomotion','interactions','skills','signature']),
  SIMULATION:freezeList(['locomotion','interactions','skills','signature']),
  TYCOON:freezeList(['locomotion','interactions','skills','signature']),
  STRATEGY:freezeList(['stance','locomotion','attacks','skills','signature']),
  TOWER_DEFENSE:freezeList(['stance','attacks','skills','signature']),
  SHOOTER:freezeList(['stance','locomotion','attacks','defense','skills','signature']),
  STEALTH:freezeList(['stance','locomotion','defense','interactions','skills','signature']),
  PLATFORMER:freezeList(['locomotion','attacks','defense','skills','signature']),
  HORROR:freezeList(['locomotion','defense','interactions','skills','signature']),
  SOCIAL:freezeList(['stance','locomotion','interactions','skills','signature']),
  FARMING:freezeList(['locomotion','interactions','skills','signature']),
  CITY_BUILDER:freezeList(['locomotion','interactions','skills','signature']),
  EXPLORATION:freezeList(['locomotion','defense','interactions','skills','signature']),
  COZY:freezeList(['stance','locomotion','interactions','skills','signature']),
  PUZZLE:freezeList(['stance','locomotion','interactions','skills','signature']),
  RHYTHM:freezeList(['stance','locomotion','interactions','skills','signature']),
  RACING:freezeList(['stance','locomotion','defense','interactions','skills','signature']),
  SPORTS:freezeList(['stance','locomotion','defense','interactions','skills','signature']),
  EDUCATION:freezeList(['locomotion','interactions','skills','signature']),
  CARD_BATTLER:freezeList(['stance','attacks','defense','skills','interactions','signature'])
});

// 공통 시전-전투 기술군: 피해·쿨타임·명중·자원 소모는 게임에서만 결정한다.
// 게임별 장르 명칭을 공통 동작 투영 계약 하나로 정규화한다.
export function resolveCommonMotionGenre(value=''){
  const requested=upper(value).replace(/[\s-]+/g,'_');
  const aliases=Object.freeze({
    RPG:'ACTION_RPG',ARPG:'ACTION_RPG',ACTION:'ACTION_RPG',HACK_AND_SLASH:'ACTION_RPG',
    JAPANESE_RPG:'JRPG',JRPG_TURN_BASED:'JRPG',
    CLASSIC_RPG:'TRADITIONAL_RPG',CRPG:'TRADITIONAL_RPG',TURN_BASED_RPG:'TRADITIONAL_RPG',
    CASUAL_GAME:'CASUAL',HYPER_CASUAL:'CASUAL',ACTION_PUZZLE_GAME:'ACTION_PUZZLE',
    ONLINE:'MMORPG',ONLINE_RPG:'MMORPG',ROG:'ROGUELIKE',ROGUE:'ROGUELIKE',
    ROGUELITE:'ROGUELIKE',ROGUE_LITE:'ROGUELIKE',
    TOWERDEFENSE:'TOWER_DEFENSE',DEFENSE:'TOWER_DEFENSE',
    AUTO_CHESS:'STRATEGY',RTS:'STRATEGY',TURN_BASED_STRATEGY:'TACTICAL_RPG',
    SIM:'SIMULATION',LIFE_SIM:'SIMULATION',FARMING_SIM:'SIMULATION',
    SCHOOL_TYCOON:'TYCOON',PARK_TYCOON:'TYCOON',
    SURVIVAL_CRAFTING:'SURVIVAL',COOP_SURVIVAL:'SURVIVAL',
    PVP_FIGHTING:'FIGHTING',HORROR_SURVIVAL:'HORROR',
    MMO:'MMORPG',ONLINE_RPG:'MMORPG',
    STORY_COMPLETE_RPG:'ACTION_RPG',IDLE_GROWTH_RPG:'ACTION_RPG',
    DEFENSE_STRATEGY:'TOWER_DEFENSE',BASE_BUILDING:'CITY_BUILDER',
    CITYBUILDING:'CITY_BUILDER',CONSTRUCTION:'CITY_BUILDER',
    FARMING_GAME:'FARMING',FARM_SIM:'FARMING',FISHING:'FARMING',
    COZY_GAME:'COZY',LIFE_SIMULATION:'SIMULATION',
    RHYTHM_GAME:'RHYTHM',RACING_GAME:'RACING',SPORTS_GAME:'SPORTS',
    DECK_BUILDER:'CARD_BATTLER',CARD_GAME:'CARD_BATTLER',
    EXPLORATION_ADVENTURE:'EXPLORATION',PUZZLE_ADVENTURE:'PUZZLE'
  });
  const id=aliases[requested]||requested;
  return COMMON_GENRE_MOTION_CONTEXTS[id]?id:null;
}

export const COMMON_SKILL_MOTION_GRAMMAR=Object.freeze({
  CHARGE:Object.freeze({charge:'CHARGE',aim:'AIM',impact:'IMPACT_RESPONSE',vfx:'WEAPON_TRAIL',contact:'WEAPON'}),
  COUNTER:Object.freeze({hold:'COUNTER_WAIT',impact:'IMPACT_RESPONSE',vfx:'COUNTER_FLASH',contact:'WEAPON_OR_HAND'}),
  COMBO:Object.freeze({charge:'STARTUP',impact:'IMPACT_RESPONSE',vfx:'MOTION_TRAIL',contact:'ACTIVE_LIMB'}),
  DASH:Object.freeze({charge:'DASH_ANTICIPATION',aim:'TARGET_ALIGN',impact:'IMPACT_RESPONSE',vfx:'DASH_STREAK',contact:'ACTIVE_LIMB'}),
  PROJECTILE:Object.freeze({charge:'CAST_CHARGE',aim:'AIM',impact:'IMPACT_RESPONSE',vfx:'PROJECTILE_TRAIL',contact:'RELEASE_POINT'}),
  BEAM:Object.freeze({charge:'BEAM_CHARGE',hold:'CHANNEL',aim:'AIM',impact:'IMPACT_RESPONSE',vfx:'BEAM_VISUAL',contact:'RELEASE_POINT'}),
  AREA:Object.freeze({charge:'AREA_TELEGRAPH',impact:'IMPACT_RESPONSE',vfx:'AREA_RING',contact:'AREA_ORIGIN'}),
  GUARD:Object.freeze({hold:'GUARD_HOLD',impact:'GUARD_CONTACT',vfx:'GUARD_GLOW',contact:'GUARD_SURFACE'}),
  CHANNEL:Object.freeze({hold:'CHANNEL',vfx:'FOCUS_AURA',contact:'HANDS_OR_TOOL'}),
  SUMMON:Object.freeze({charge:'SUMMON_RITUAL',hold:'CHANNEL',impact:'SUMMON_PRESENTATION',vfx:'SUMMON_RING',contact:'SUMMON_ANCHOR'}),
  HEAL:Object.freeze({hold:'CHANNEL',impact:'HEAL_VISUAL',vfx:'HEAL_GLOW',contact:'HEAL_TARGET'}),
  BUFF:Object.freeze({charge:'BUFF_READY',impact:'AURA_RESPONSE',vfx:'BUFF_AURA',contact:'BODY_AURA'}),
  TRAP:Object.freeze({charge:'TRAP_PREPARE',aim:'PLACE_AIM',impact:'TRAP_PRESENTATION',vfx:'TRAP_MARK',contact:'GROUND_CONTACT'}),
  TRANSFORM:Object.freeze({charge:'TRANSFORM_PREPARE',impact:'FORM_SHIFT',vfx:'TRANSFORM_SILHOUETTE',contact:'BODY_RIG'}),
  REPAIR:Object.freeze({hold:'TOOL_WORK',impact:'WORK_SPARK',vfx:'CRAFT_SPARK',contact:'TOOL_CONTACT'}),
  INTERACT:Object.freeze({hold:'INTERACTION_HOLD',vfx:'INTERACTION_ACCENT',contact:'HAND_CONTACT'}),
  COMMAND:Object.freeze({hold:'SIGNAL_HOLD',vfx:'COMMAND_SIGNAL',contact:'HAND_OR_PROP'}),
  PERFORM:Object.freeze({hold:'PERFORMANCE_LOOP',vfx:'PERFORMANCE_ACCENT',contact:'BODY_OR_INSTRUMENT'}),
  STANCE:Object.freeze({hold:'STANCE_HOLD',vfx:'STANCE_ACCENT',contact:'BODY_CENTER'}),
  ULTIMATE:Object.freeze({charge:'ULTIMATE_WINDUP',hold:'ULTIMATE_HOLD',aim:'AIM',impact:'IMPACT_RESPONSE',vfx:'ULTIMATE_ACCENT',contact:'SIGNATURE_CONTACT'})
});

function commonSkillMotionCue(value,{bodyPlan='HUMANOID',rigProfile='HUMANOID',weaponFamily='UNARMED',platform='SHARED'}={}){
  const [skillId,kind,...extra]=upper(value).split(':');
  const spec=COMMON_SKILL_MOTION_GRAMMAR[kind];
  if(!skillId||!spec||extra.length)throw Error('UNSUPPORTED_COMMON_SKILL_MOTION:'+value);
  const sequence=buildSkillMotionSequence({prepare:'PREPARE',charge:spec.charge||null,hold:spec.hold||null,aim:spec.aim||null,
    release:'RELEASE',impact:spec.impact||null,recovery:'RECOVERY'});
  return Object.freeze({
    id:skillId,kind,sequence,contactPart:spec.contact,
    vfxPresentationSlot:spec.vfx,audioPresentationSlot:kind+'_AUDIO',cameraPresentationSlot:kind+'_CAMERA',
    dna:createMotionDNA({motionId:skillId,bodyPlan,rigProfile,weaponFamily,platformVariant:platform,
      skillRole:kind,runtimeVerificationState:'PREPARED_SEMANTIC'}),
    actualJointClipRequired:true,sourceProvenanceRequired:true,nativeRigBindingRequired:true,
    runtimeVerified:false,productionVerified:false,gameplayAuthority:false
  });
}

export function createCommonCareerMotionLoadout({
  careerId='SAMURAI',genre='ACTION_RPG',platform='SHARED',bodyPlan='HUMANOID',
  rigProfile='HUMANOID',weaponFamily='',styleFamily='STYLIZED_FANTASY'
}={}){
  const id=upper(careerId),requestedGenre=resolveCommonMotionGenre(genre),platformId=upper(platform);
  if(!COMMON_CAREER_MOTION_HIERARCHY[id])throw Error('UNKNOWN_COMMON_CAREER:'+id);
  if(!requestedGenre)throw Error('UNSUPPORTED_COMMON_GENRE:'+upper(genre));
  if(!['SHARED','UNITY','ROBLOX','WEB'].includes(platformId))throw Error('UNSUPPORTED_COMMON_PLATFORM:'+platformId);
  if(!['HUMANOID','SMALL_HUMANOID_BIPED','STANDARD_HUMANOID_MONSTER'].includes(upper(bodyPlan)))
    throw Error('INCOMPATIBLE_COMMON_CAREER_BODY_PLAN:'+upper(bodyPlan));
  const ancestors=[],visited=new Set();
  for(let cursor=id;cursor;cursor=COMMON_CAREER_MOTION_HIERARCHY[cursor]?.parent){
    if(visited.has(cursor)||!COMMON_CAREER_MOTION_HIERARCHY[cursor])throw Error('INVALID_COMMON_CAREER_HIERARCHY:'+id);
    visited.add(cursor);ancestors.unshift(cursor);
  }
  const nodes=ancestors.map(name=>COMMON_CAREER_MOTION_HIERARCHY[name]);
  const allowedWeapons=nodes.at(-1).weaponFamilies.length?nodes.at(-1).weaponFamilies:nodes.findLast(row=>row.weaponFamilies.length)?.weaponFamilies||['UNARMED'];
  const weapon=upper(weaponFamily)||allowedWeapons[0];
  if(!allowedWeapons.includes(weapon))throw Error('INCOMPATIBLE_COMMON_CAREER_WEAPON:'+id+':'+weapon);
  const groups=Object.freeze(Object.fromEntries(['stance','locomotion','attacks','defense','interactions','signature']
    .map(group=>[group,freezeList(unique(nodes.flatMap(node=>node.roles[group]||[])))])));
  const skills=Object.freeze(unique(nodes.flatMap(node=>node.skills)).map(value=>commonSkillMotionCue(value,{
    bodyPlan:upper(bodyPlan),rigProfile:upper(rigProfile),weaponFamily:weapon,platform:platformId
  })));
  const requiredGroups=COMMON_GENRE_MOTION_CONTEXTS[requestedGenre];
  // 장르가 달라도 동일한 부모 동작을 공유하되, 실제 동작의 출처 계층을 잃지 않는다.
  const sourceCareerForRole=(group,role)=>[...ancestors].reverse().find(name=>{
    const node=COMMON_CAREER_MOTION_HIERARCHY[name];
    return group==='skills'
      ?node.skills.some(value=>value.split(':')[0]===role)
      :(node.roles[group]||[]).includes(role);
  })||ancestors[0];
  const compositionLayers=Object.freeze(ancestors.map((name,index)=>Object.freeze({
    sourceCareerId:name,parentCareerId:nodes[index].parent,layerIndex:index,
    inherited:index<ancestors.length-1,weaponFamilies:nodes[index].weaponFamilies,
    genreRoles:Object.freeze(Object.fromEntries(requiredGroups.map(group=>[
      group,group==='skills'?freezeList(nodes[index].skills.map(value=>value.split(':')[0]))
        :(nodes[index].roles[group]||freezeList([]))
    ]))),
    nativeRigRetargetRequired:true,productionVerified:false
  })));
  const roleRequests=Object.freeze(requiredGroups.flatMap(group=>{
    if(group==='skills')return skills.map(row=>{
      const owner=sourceCareerForRole(group,row.id);
      return Object.freeze({
        id:row.id,group:'skills',sourceCareerId:owner,sourceLayerIndex:ancestors.indexOf(owner),
        dna:row.dna,preparedSemanticOnly:true
      });
    });
    return (groups[group]||[]).map(role=>{
      const owner=sourceCareerForRole(group,role);
      return Object.freeze({
        id:role,group,sourceCareerId:owner,sourceLayerIndex:ancestors.indexOf(owner),
        dna:createMotionDNA({motionId:role,bodyPlan,rigProfile,weaponFamily:weapon,
          styleFamily,platformVariant:platformId,runtimeVerificationState:'PREPARED_SEMANTIC'}),
        preparedSemanticOnly:true
      });
    });
  }));
  const masterFamily=[...ancestors].reverse().map(name=>COMMON_CAREER_VISUAL_MASTERS[name]).find(Boolean)||'traveler';
  // [CC0 교체] 자체 제작 공유 리그 대신 확보된 CC0 원본을 게임별로 수정한다.
  const cc0Model={traveler:'rogue',guardian:'knight',samurai:'knight',archer:'rogue',mage:'mage',rogue:'rogue-hooded',lancer:'knight',blacksmith:'barbarian'}[masterFamily];
  const master=Object.freeze({
    assetId:'external-actor-'+cc0Model,
    path:'assets/roblox/actors/native/'+cc0Model+'.glb',
    license:'CC0-1.0',rig:'KAYKIT_HUMANOID',
    sourceRoleActionClip:null,sourceHasActualSkinnedMesh:true,
    gameSpecificRigAndStyleAdaptationRequired:true,
    sourceStructureIsNotNativeRuntimeVerification:true,
    runtimeVerified:false,productionVerified:false
  });
  const actionSource=Object.freeze({
    assetId:master.assetId,path:master.path,sourceMasterPath:master.path,
    authoringSource:null,clipCount:76,additionalAuthoredClipCount:0,
    hasSkinnedJointChannels:true,platformNativeAdaptationRequired:true,
    sourceState:'CC0_ORIGINAL_ROLE_MAPPING_REQUIRED',
    productionVerified:false,runtimeVerified:false,gameplayAuthority:false
  });
  // 웹·로블록스는 CC0 출처만 공유한다. GLB를 Roblox에서 직접 재생 가능한 네이티브 클립으로 오인하지 않는다.
  const cc0PlatformReuse=Object.freeze({
    assetId:master.assetId,sourcePath:master.path,license:master.license,
    targetPlatform:platformId,sourceProvenanceRequired:true,
    originalModelPreserved:true,cacheAssetById:true,cacheAnimationClipsBySource:true,
    platformBinding:platformId==='WEB'
      ?'WEB_GLTF_SKINNED_MESH_ANIMATION_MIXER_REUSE'
      :platformId==='ROBLOX'
        ?'ROBLOX_STUDIO_NATIVE_RIG_RETARGET_AND_ANIMATOR_IMPORT_REQUIRED'
        :'SEPARATE_NATIVE_PLATFORM_ADAPTER_REQUIRED',
    mobilePresentation: Object.freeze({
      near:'FULL_VERIFIED_ARTICULATED_MOTION',
      mid:'REDUCED_SECONDARY_MOTION_AND_VFX',
      far:'NO_AFTERIMAGES_OR_OFFSCREEN_PARTICLE_EMISSION',
      keepGameplayUpdateUnchanged:true,keepRootMovementGameOwned:true
    }),
    crossPlatformNativeBinaryReuseAllowed:false,
    actualConvertedClipCountVerified:0,
    runtimeBindingVerified:false,performanceVerified:false,
    releaseRequired:freezeList(['SOURCE_AND_LICENSE_SHA256','PLATFORM_NATIVE_RIG_AND_CLIP_BIND','ACTUAL_MOBILE_FPS','SAVE_AND_GAMEPLAY_REGRESSION'])
  });
  return Object.freeze({
    id,careerPath:freezeList(ancestors),genre:requestedGenre,platform:platformId,
    master,actionSource,cc0PlatformReuse,
    bodyPlan:upper(bodyPlan),rigProfile:upper(rigProfile),styleFamily:upper(styleFamily),
    weaponFamily:weapon,allowedWeapons:freezeList(allowedWeapons),
    groups,skills,genreGroups:requiredGroups,compositionLayers,roleRequests,
    combatSourcePack:WEAPON_COMBAT_MOTION_PACKS[weapon]
      ?createDuelCombatMotionLoadout({weaponFamily:weapon,platform:platformId}):null,
    sourceStatus:'PREPARED_SEMANTIC_RUNTIME_UNVERIFIED',
    actualJointCurvesAndSourceMasterRequired:true,platformNativeAdaptationRequired:true,
    genreProjectionOnly:true,combatAndSkillTimingAuthority:false,gameplayAuthority:false,
    productionVerified:false,runtimeVerified:false
  });
}

// 체형과 부위별 컨택트를 보존하는 몬스터 전문 액션 데이터. 이름만 다른 인간형 모션 재사용 금지.
const monsterMotionSpecies=(bodyPlan,contact,travel,attacks,defense,skills,signature,specialParts)=>Object.freeze({
  bodyPlan:upper(bodyPlan),contactLimbs:splitMotionRoles(contact),specialParts:splitMotionRoles(specialParts),
  locomotion:splitMotionRoles(travel),attacks:splitMotionRoles(attacks),defense:splitMotionRoles(defense),
  skills:splitMotionRoles(skills),signature:splitMotionRoles(signature)
});

export const COMMON_MONSTER_ACTION_SPECIES=Object.freeze({
  WOLF:monsterMotionSpecies('QUADRUPED_CANINE','JAWS FOREPAWS','WOLF_PACK_CIRCLE WOLF_SILENT_STALK WOLF_POUNCE_LAND','WOLF_FEINT_BITE WOLF_NECK_LUNGE WOLF_FLANK_CLAW WOLF_RUSH_BITE','WOLF_GROUND_SIDESTEP','PACK_HOWL:CHANNEL WOLF_LEAP:DASH','WOLF_HOWL_BODY_ARC WOLF_PACK_STALK_SIGNATURE','SPINE NECK TAIL FORELEGS HINDLEGS'),
  FOX:monsterMotionSpecies('QUADRUPED_CANINE','JAWS FOREPAWS','FOX_ZIGZAG FOX_CROUCH_STALK FOX_SPRINT_STOP','FOX_QUICK_BITE FOX_SIDE_POUNCE FOX_FEINT','FOX_SPIN_EVADE','FOX_DISTRACTION:PERFORM FOX_BURST:DASH','FOX_TAIL_COUNTERWEIGHT FOX_LOW_POUNCE_SIGNATURE','SPINE EARS TAIL FORELEGS HINDLEGS'),
  BEAR:monsterMotionSpecies('QUADRUPED_HEAVY','FOREPAWS JAWS','BEAR_HEAVY_START BEAR_STAND_UP BEAR_PLANTED_TURN','BEAR_DOUBLE_SWIPE BEAR_STANDING_SLAM BEAR_BITE_CLAMP BEAR_WEIGHT_CHARGE','BEAR_SHOULDER_BRACE','BEAR_ROAR:CHANNEL BEAR_EARTH_SLAM:AREA','BEAR_REAR_UP_WEIGHT BEAR_FALLING_IMPACT','SHOULDERS FORELEGS HINDLEGS SPINE JAWS'),
  BOAR:monsterMotionSpecies('QUADRUPED_HEAVY','TUSKS FRONT_HEAD','BOAR_ROOT_GROUND BOAR_LOWER_HEAD BOAR_BRAKING_TURN','BOAR_TUSK_SCOOP BOAR_SIDE_GORE BOAR_BURST_CHARGE','BOAR_BRACE','BOAR_RUSH:DASH BOAR_GROUND_KICK:AREA','BOAR_TUSK_LEAN BOAR_CHARGE_BRAKE_SIGNATURE','NECK TUSKS FORELEGS HINDLEGS'),
  SPIDER:monsterMotionSpecies('ARACHNID','FANGS FRONT_LEGS','SPIDER_WALL_DROP SPIDER_EIGHT_LEG_PIVOT SPIDER_SILK_DESCENT','SPIDER_FANG_LUNGE SPIDER_TWO_LEG_STAB SPIDER_WEB_JAB SPIDER_POUNCE_PIN','SPIDER_SIDE_SCUTTLE','WEB_TRAP:TRAP SPIDER_VENOM:PROJECTILE','SPIDER_PEDIPALP_THREAT SPIDER_SILK_AMBUSH','EIGHT_LEGS PEDIPALPS ABDOMEN FANGS SPINNERETS'),
  SCORPION:monsterMotionSpecies('ARACHNID_SCORPION','STINGER CLAWS','SCORPION_STINGER_ARCH SCORPION_SAND_BURROW','SCORPION_OVERHEAD_STING SCORPION_CLAW_GRAB SCORPION_DOUBLE_PIN','SCORPION_CLAW_DEFLECT','VENOM_TAIL:PROJECTILE SAND_EMERGE:DASH','SCORPION_TAIL_AIM SCORPION_TWIN_CLAW_THREAT','TAIL_STINGER CLAWS EIGHT_LEGS PEDIPALPS'),
  ANT:monsterMotionSpecies('HEXAPOD_INSECT','MANDIBLES FRONT_LEGS','ANT_TRIPOD_WALK ANT_ANTENNA_TRACK ANT_CLIMB','ANT_MANDIBLE_BITE ANT_MANDIBLE_LOCK ANT_FRONT_LEG_SWIPE','ANT_SHELL_BRACE','ANT_ALARM_SIGNAL:COMMAND ANT_SWARM_RUSH:DASH','ANT_TRIPOD_SIGNATURE ANT_PHEROMONE_SCAN','SIX_LEGS ANTENNAE MANDIBLES THORAX ABDOMEN'),
  BEETLE:monsterMotionSpecies('HEXAPOD_INSECT','HORN CARAPACE','BEETLE_WEIGHTED_WALK BEETLE_SHELL_RAISE BEETLE_WING_UNFOLD','BEETLE_HORN_LIFT BEETLE_RAM BEETLE_SHELL_BODY_SMASH','BEETLE_SHELL_GUARD','BEETLE_CHARGE:DASH BEETLE_WING_BURST:AREA','BEETLE_HORN_LEVER BEETLE_ELYTRA_OPEN','SIX_LEGS HORN ELYTRA WINGS SHELL'),
  MANTIS:monsterMotionSpecies('HEXAPOD_INSECT','FOREARMS MANDIBLES','MANTIS_PRAYER_IDLE MANTIS_STALK MANTIS_SIDE_HOP','MANTIS_FOREARM_CUT MANTIS_CROSS_SCYTHE MANTIS_GRAB','MANTIS_ARM_DEFLECT','MANTIS_SCYTHE_CHAIN:COMBO MANTIS_AMBUSH:DASH','MANTIS_HEAD_TRACK MANTIS_FOREARM_FOLD','SIX_LEGS SCYTHE_ARMS ANTENNAE NECK'),
  SERPENT:monsterMotionSpecies('REPTILE_OR_SERPENT','JAWS TAIL','SERPENT_S_COIL SERPENT_RAISE_NECK SERPENT_FAST_SLITHER','SERPENT_FANG_STRIKE SERPENT_WRAP_GRAB SERPENT_TAIL_WHIP','SERPENT_COIL_EVADE','VENOM_SPIT:PROJECTILE CONSTRICT:CHANNEL','SERPENT_BODY_WAVE SERPENT_COIL_THREAT','SPINE_CHAIN NECK JAWS TAIL'),
  WYVERN:monsterMotionSpecies('FLYING','WINGS CLAWS JAWS','WYVERN_BANK_DIVE WYVERN_HOVER_BRAKE WYVERN_WINGFOLD_LAND','WYVERN_TALON_DIVE WYVERN_AIR_BITE WYVERN_TAIL_SWEEP','WYVERN_ROLL_EVADE','WYVERN_BREATH:BEAM WYVERN_WING_GUST:AREA','WYVERN_WING_GATHER WYVERN_TALON_CONTACT','WINGS TAIL NECK CLAWS'),
  BAT:monsterMotionSpecies('FLYING','WINGS JAWS','BAT_CEILING_HANG BAT_FLUTTER BAT_ECHO_TURN','BAT_DIVE_BITE BAT_WING_BASH','BAT_SONAR_DODGE','BAT_SCREECH:AREA BAT_DIVE:DASH','BAT_HANG_RELEASE BAT_WING_MEMBRANE','WINGS EARS CLAWS NECK'),
  SHARK:monsterMotionSpecies('AQUATIC','JAWS TAIL','SHARK_CRUISE_SHALLOW SHARK_WIDE_TURN SHARK_BREACH','SHARK_JAW_BITE SHARK_SIDE_RAM SHARK_TAIL_BURST','SHARK_DIVE_ROLL','SHARK_CIRCLE:CHANNEL SHARK_BREACH:DASH','SHARK_TAIL_PROPULSION SHARK_JAW_OPEN','TAIL FIN_SPINE JAWS FINS'),
  GOLEM:monsterMotionSpecies('HEAVY_GOLEM_OR_BOSS','FISTS FEET','GOLEM_PLANTED_WALK GOLEM_TORSO_ROTATE GOLEM_CORE_WAKE','GOLEM_OVERHEAD_BREAK GOLEM_TWO_FIST_SLAM GOLEM_STONE_SWEEP','GOLEM_GROUNDED_BRACE','GOLEM_SHOCKWAVE:AREA GOLEM_CORE_BEAM:BEAM','GOLEM_MASS_SHIFT GOLEM_CORE_CHARGE','FISTS FEET SHOULDERS CORE STONE_PLATES'),
  SLIME:monsterMotionSpecies('AMORPHOUS','BODY_SURFACE','SLIME_SQUASH_WALK SLIME_WOBBLE_STOP SLIME_SPRING_HOP','SLIME_JELLY_SLAP SLIME_BLOB_PUNCH SLIME_ENGULF','SLIME_SPLIT_EVADE','SLIME_SPLIT:SUMMON SLIME_BURST:AREA','SLIME_STRETCH_RETURN SLIME_VOLUME_WAVE','SURFACE LOBES CORE'),
  GHOST:monsterMotionSpecies('FLOATING_GHOST','ETHEREAL_HANDS','GHOST_HOVER_SINE GHOST_FLOAT_TURN GHOST_PHASE_APPEAR','GHOST_REACH GHOST_SWEEP GHOST_BLINK_ATTACK','GHOST_DISPERSE_EVADE','GHOST_CURSE:PROJECTILE GHOST_PHASE_SHIFT:STANCE','GHOST_APPARITION GHOST_VEIL_REFORM','ETHEREAL_ARMS HEAD VEIL BODY_MIST'),
  CENTAUR:monsterMotionSpecies('CENTAUR','SPEAR HOOVES','CENTAUR_HEAVY_GALLOP CENTAUR_REAR CENTAUR_GALLOP_PIVOT','CENTAUR_SPEAR_LUNGE CENTAUR_REAR_KICK CENTAUR_TURN_CLEAVE','CENTAUR_UPPER_GUARD','CENTAUR_CHARGE:DASH CENTAUR_WAR_CRY:CHANNEL','CENTAUR_FOUR_HOOF_TURN CENTAUR_UPPER_LOWER_SYNC','FOUR_LEGS HOOF_CONTACT HUMAN_SPINE ARMS'),
  TENTACLE_BEAST:monsterMotionSpecies('TENTACLED','TENTACLE_TIPS','TENTACLE_ANCHOR_SLIDE TENTACLE_WAVE_MOVE','TENTACLE_MULTI_GRAB TENTACLE_WRAP_STRIKE TENTACLE_WHIP_CROSS','TENTACLE_RETRACT','TENTACLE_REACH:CHANNEL TENTACLE_STORM:AREA','TENTACLE_DELAYED_WAVE TENTACLE_PAIR_CONTACT','TENTACLES BODY_CORE ANCHORS'),
  SWARM:monsterMotionSpecies('SWARM','SWARM_FRONT','SWARM_SPLIT_FLOW SWARM_PIVOT SWARM_REFORM','SWARM_SURROUND_WAVE SWARM_DIVE_TORRENT SWARM_FOCUS_LUNGE','SWARM_SCATTER_DEFENSE','SWARM_SPLIT:STANCE SWARM_STRIKE:AREA','SWARM_PARTICLE_FORMATION SWARM_CORE_PATTERN','MEMBERS FORMATION_VOLUME FRONT'),
  DEMON_LORD:monsterMotionSpecies('BOSS_BIPED','HORNS CLAWS FISTS','DEMON_BOSS_INTRO DEMON_BOSS_TURN DEMON_BOSS_CHARGE','DEMON_CLAW_CHAIN DEMON_GROUND_FISSURE DEMON_AERIAL_SMASH','DEMON_GUARD_BREAK_RESPONSE','DEMON_SUMMON:SUMMON DEMON_PHASE_BURST:ULTIMATE','DEMON_PHASE_CHANGE_POSE DEMON_ENRAGE_POSE DEMON_BOSS_DEATH','HORN_MASS ARMS WINGS_SPARE SPINE FEET')
});

// 공용 몬스터 관절·신체 변형 시드: 종족과 공격 유형마다 다른 움직임을 생성한다.
// 물리 루트·충돌·히트 판정의 주도권은 항상 게임 로직에 둔다.
const monsterJointPose=(counterPart,supportPart,coil,hit,counterWeight,groundWeight)=>Object.freeze({
  counterPart:upper(counterPart),supportPart:upper(supportPart),
  coil:freezeList(coil).map(Number),hit:freezeList(hit).map(Number),
  counterWeight:Number(counterWeight),groundWeight:Number(groundWeight)
});
export const COMMON_MONSTER_SPECIES_JOINT_POSES=Object.freeze({
  WOLF:monsterJointPose('SPINE','FORELEGS',[-.18,.12,-.08],[.41,-.13,.08],.78,.72),
  FOX:monsterJointPose('TAIL','HINDLEGS',[-.23,.18,.11],[.38,.25,-.13],1.10,.53),
  BEAR:monsterJointPose('SHOULDERS','FORELEGS',[-.35,-.05,.06],[.68,.12,-.11],.58,1.28),
  BOAR:monsterJointPose('NECK','HINDLEGS',[-.25,.06,.03],[.50,-.12,.12],.72,1.19),
  SPIDER:monsterJointPose('ABDOMEN','EIGHT_LEGS',[-.16,.21,-.13],[.47,-.30,.15],.91,.88),
  SCORPION:monsterJointPose('TAIL_STINGER','EIGHT_LEGS',[.41,-.17,.03],[-.72,.30,-.08],.81,.94),
  ANT:monsterJointPose('THORAX','SIX_LEGS',[-.17,.24,-.04],[.35,-.28,.07],.57,.64),
  BEETLE:monsterJointPose('ELYTRA','SIX_LEGS',[-.37,.05,.05],[.56,-.08,.15],.72,1.12),
  MANTIS:monsterJointPose('NECK','SCYTHE_ARMS',[-.15,.29,.12],[.58,-.34,-.18],.69,.51),
  SERPENT:monsterJointPose('SPINE_CHAIN','TAIL',[-.30,.35,.17],[.50,-.47,-.15],1.35,.44),
  WYVERN:monsterJointPose('WINGS','TAIL',[-.35,.27,.09],[.63,-.31,-.15],1.22,.63),
  BAT:monsterJointPose('WINGS','NECK',[-.39,-.22,.14],[.55,.37,-.16],1.41,.31),
  SHARK:monsterJointPose('TAIL','FINS',[-.25,.33,-.07],[.40,-.51,.14],1.20,.22),
  GOLEM:monsterJointPose('SHOULDERS','FEET',[-.41,.03,.05],[.73,-.09,-.05],.46,1.47),
  SLIME:monsterJointPose('LOBES','CORE',[-.50,.08,.14],[.76,-.10,-.12],1.32,.36),
  GHOST:monsterJointPose('VEIL','BODY_MIST',[-.37,.16,.19],[.61,-.27,-.11],1.42,.24),
  CENTAUR:monsterJointPose('HUMAN_SPINE','FOUR_LEGS',[-.26,.28,-.07],[.46,-.32,.12],.88,1.03),
  TENTACLE_BEAST:monsterJointPose('TENTACLES','ANCHORS',[-.46,.37,.21],[.67,-.42,-.15],1.35,.42),
  SWARM:monsterJointPose('FORMATION_VOLUME','MEMBERS',[-.19,.43,-.12],[.36,-.55,.26],1.54,.24),
  DEMON_LORD:monsterJointPose('SPINE','FEET',[-.40,.24,.13],[.72,-.36,-.18],.90,1.45)
});
const COMMON_MONSTER_ATTACK_MOTIFS=Object.freeze({
  BITE:Object.freeze({before:[-.12,.05,0],contact:[.25,-.11,0]}),
  POUNCE:Object.freeze({before:[-.23,-.09,.06],contact:[.31,.14,-.13]}),
  CHARGE:Object.freeze({before:[-.27,0,.04],contact:[.39,-.08,-.11]}),
  SWIPE:Object.freeze({before:[.07,.24,-.17],contact:[-.16,-.38,.22]}),
  STING:Object.freeze({before:[.25,-.14,.07],contact:[-.49,.19,-.09]}),
  PROJECTILE:Object.freeze({before:[-.14,.06,.18],contact:[.20,-.10,-.24]}),
  GRAB:Object.freeze({before:[.14,-.25,.06],contact:[-.29,.37,-.08]}),
  SLAM:Object.freeze({before:[-.37,.03,.07],contact:[.52,-.02,-.17]}),
  STRIKE:Object.freeze({before:[-.09,.16,.03],contact:[.26,-.22,-.12]})
});
function monsterAttackMotif(name=''){
  const id=upper(name);
  if(/BITE|FANG|JAWS|MAW/.test(id))return 'BITE';
  if(/POUNCE|DIVE|LEAP|LUNGE|JUMP/.test(id))return 'POUNCE';
  if(/CHARGE|RUSH|RAM|BASH/.test(id))return 'CHARGE';
  if(/SWEEP|SWIPE|CLAW|CUT|WHIP/.test(id))return 'SWIPE';
  if(/STING|VENOM|SPIKE|HORN/.test(id))return 'STING';
  if(/WEB|PROJECTILE|SHOT|SPIT|BLAST/.test(id))return 'PROJECTILE';
  if(/GRAB|PIN|WRAP|ENGULF/.test(id))return 'GRAB';
  if(/SLAM|SMASH|BREAK|CRUSH|STOMP|BURST/.test(id))return 'SLAM';
  return 'STRIKE';
}
function monsterPoseFrames(part,wind,contact,poseBefore,poseAfter,{holdEnd=false,detail=false,followDelay=0,collapseSide=0}={}){
  // 메인: 실제 공격 접촉 프레임은 건드리지 않고, 앞뒤 관절은 단계별 준비·반동으로 잇는다.
  // 고정된 포즈 키를 샘플링한 설계 원본이며 네이티브 Animator 보간·접지 검증은 별도로 필요하다.
  const frame=(phase,angle)=>Object.freeze({
    phase:Number(phase.toFixed(5)),
    rotation:Object.freeze(angle.map(v=>Number(v.toFixed(5))))
  });
  const windTime=clamp(wind+followDelay,0,contact-.06);
  const settle=poseAfter.map(v=>-v*.12);
  const collapse=poseAfter.map((v,axis)=>v*.8+(axis===2?collapseSide*.075:0));
  const frames=detail
    ?[
      frame(0,[0,0,0]),
      frame(windTime*.53,poseBefore.map(v=>v*.42)),
      frame(windTime,poseBefore),
      frame(contact,poseAfter),
      frame(Math.min(.95,contact+.105),holdEnd?poseAfter.map(v=>v*.94):poseAfter.map(v=>v*.24)),
      frame(Math.min(.97,contact+.21),holdEnd?poseAfter.map(v=>v*.84):settle),
      frame(1,holdEnd?collapse:[0,0,0])
    ]
    :[
      frame(0,[0,0,0]),frame(wind,poseBefore),
      frame(contact,poseAfter),frame(Math.min(.95,contact+.18),holdEnd?poseAfter.map(v=>v*.85):settle),
      frame(1,holdEnd?poseAfter.map(v=>v*.8):[0,0,0])
    ];
  return Object.freeze({
    part:upper(part),frames:Object.freeze(frames),
    interpolation:'CUBIC_EASE_WITH_ZERO_ENDPOINT_VELOCITY',
    poseAndVelocityContinuityRequired:true,
    contactAtFixedPhase:contact,
    holdsFinalPose:holdEnd,rigJointBindingRequired:true,semanticChannelsOnly:true
  });
}
// 자체 제작 공유 몬스터는 영구 제거했다. 검증된 CC0 원본 연결 전까지 공백을 유지한다.
export const COMMON_MONSTER_SKINNED_MASTERS=Object.freeze({});
// 대응 CC0 모델은 기존 원장에서 취득·수정·리타게팅한 뒤에만 등록한다.

// 체형 기본형→종족 특수동작→일반/정예/보스 연출 계층. 전투 수치와 접촉 시각은 변경하지 않는다.
export const COMMON_MONSTER_MOTION_TIERS=Object.freeze({
  NORMAL:Object.freeze({
    poseIdentity:'SPECIES_BASE',windScale:1,contactScale:1,counterScale:1,supportScale:1,
    variants:freezeList(['BASE']),acting:freezeList([]),signature:freezeList([])
  }),
  ELITE:Object.freeze({
    poseIdentity:'HEAVY_BRACED_SPECIES',windScale:1.12,contactScale:1.1,counterScale:1.08,supportScale:1.12,
    variants:freezeList(['BASE','COUNTER_LEAD']),
    acting:freezeList(['ELITE_THREAT','ELITE_BRACE']),
    signature:freezeList(['ELITE_ATTACK_READ'])
  }),
  BOSS:Object.freeze({
    poseIdentity:'SIGNATURE_PHASE_SPECIES',windScale:1.24,contactScale:1.18,counterScale:1.15,supportScale:1.25,
    variants:freezeList(['BASE','COUNTER_LEAD','CROSS_BODY']),
    acting:freezeList(['BOSS_INTRO_POSE','BOSS_PHASE_POSE','BOSS_EXHAUSTED_POSE']),
    signature:freezeList(['BOSS_SIGNATURE_TELL','BOSS_RECOVERY_SIGNATURE'])
  })
});
export function createCommonMonsterActionLoadout({
  speciesId='WOLF',genre='ACTION_RPG',platform='SHARED',bodyPlan='',
  rigProfile='',styleFamily='STYLIZED_FANTASY',tier='NORMAL'
}={}){
  const id=upper(speciesId),species=COMMON_MONSTER_ACTION_SPECIES[id],platformId=upper(platform);
  if(!species)throw Error('UNKNOWN_COMMON_MONSTER_SPECIES:'+id);
  const motionTier=upper(tier)||'NORMAL',tierProfile=COMMON_MONSTER_MOTION_TIERS[motionTier];
  if(!tierProfile)throw Error('UNKNOWN_COMMON_MONSTER_MOTION_TIER:'+motionTier);
  const requestedGenre=resolveCommonMotionGenre(genre);
  if(!requestedGenre)throw Error('UNSUPPORTED_COMMON_GENRE:'+upper(genre));
  if(!['SHARED','UNITY','ROBLOX','WEB'].includes(platformId))throw Error('UNSUPPORTED_COMMON_PLATFORM:'+platformId);
  if(bodyPlan&&resolveMonsterBodyPlanMotionDetail(bodyPlan)!==resolveMonsterBodyPlanMotionDetail(species.bodyPlan))
    throw Error('INCOMPATIBLE_COMMON_MONSTER_BODY_PLAN:'+id+':'+upper(bodyPlan));
  if(upper(rigProfile)==='HUMANOID'&&!['HUMANOID_UNDEAD','BOSS_BIPED'].includes(species.bodyPlan))
    throw Error('INCOMPATIBLE_COMMON_MONSTER_RIG:'+id+':HUMANOID');
  const detail=resolveMonsterBodyPlanMotionDetail(species.bodyPlan);
  if(!detail)throw Error('COMMON_MONSTER_BODY_PLAN_MISSING:'+species.bodyPlan);
  const master=COMMON_MONSTER_SKINNED_MASTERS[id]||null;
  // [CC0 취득 대기] 삭제된 자체 제작 클립을 다시 원본으로 제시하지 않는다.
  const actionSource=null;
  if(master&&master.bodyPlan!==species.bodyPlan)throw Error('COMMON_MONSTER_MASTER_BODY_PLAN_MISMATCH:'+id);
  const tierActing=tierProfile.acting.map(role=>id+'_'+role);
  const tierSignature=tierProfile.signature.map(role=>id+'_'+role);
  const profile=createCreatureMotionSetProfile({
    id:'common-'+id.toLowerCase(),archetype:id,bodyPlan:species.bodyPlan,
    rigProfile:upper(rigProfile)||master?.rigProfile||'SPECIES_RIG_AUTHORING_REQUIRED',
    locomotion:unique([...detail.roles.locomotion,...species.locomotion]),
    attacks:unique([...detail.roles.attacks,...species.attacks]),
    defense:unique([...detail.roles.defense,...species.defense]),
    reactions:detail.roles.reactions,acting:unique([...detail.roles.acting,...tierActing]),deaths:detail.roles.deaths,
    skill:unique([...detail.roles.skill,...species.skills.map(row=>row.split(':')[0])]),
    signature:unique([...detail.roles.signature,...species.signature,...tierSignature]),
    verificationState:'PREPARED_SEMANTIC'
  });
  const cues=Object.freeze(species.skills.map(value=>commonSkillMotionCue(value,{
    bodyPlan:species.bodyPlan,rigProfile:profile.rigProfile,platform:platformId
  })));
  const kinematic=COMMON_MONSTER_SPECIES_JOINT_POSES[id];
  if(!kinematic||kinematic.coil.length!==3||kinematic.hit.length!==3)
    throw Error('COMMON_MONSTER_JOINT_PROFILE_MISSING:'+id);
  if(!species.specialParts.includes(kinematic.counterPart)||!species.specialParts.includes(kinematic.supportPart))
    throw Error('COMMON_MONSTER_JOINT_PROFILE_ANATOMY_MISMATCH:'+id);
  // 종족 관절과 접촉 부위는 공유하되 정예/보스는 다른 선행 포즈와 팔·다리 균형을 사용한다.
  // 변형은 별도 준비 후보이며, 새로운 피해 판정·콤보·스킬 사용 권한이 아니다.
  const choreography=Object.freeze(species.attacks.flatMap((attackId,index)=>
    tierProfile.variants.map(variantId=>{
      const motif=monsterAttackMotif(attackId),shape=COMMON_MONSTER_ATTACK_MOTIFS[motif];
      const heavy=/SLAM|CRUSH|OVERHEAD|BREAK|CHARGE|RAM|BURST/.test(attackId);
      const phaseTimes=heavy?[0,.15,.40,.63,.84,1]:[0,.12,.29,.46,.75,1];
      const wind=phaseTimes[2],contact=phaseTimes[3];
      const primaryPart=species.contactLimbs[(index+(variantId==='COUNTER_LEAD'?1:0))%species.contactLimbs.length];
      const direction=variantId==='COUNTER_LEAD'?-1:1;
      const cross=variantId==='CROSS_BODY'?[.12,-.16,.11]:[0,0,0];
      const before=kinematic.coil.map((v,i)=>(v+shape.before[i]*direction)*tierProfile.windScale+cross[i]);
      const after=kinematic.hit.map((v,i)=>(v+shape.contact[i]*direction)*tierProfile.contactScale-cross[i]*.55);
      const joints=[
        monsterPoseFrames(primaryPart,wind,contact,before,after),
        monsterPoseFrames(kinematic.counterPart,wind,contact,
          before.map(v=>-v*kinematic.counterWeight*tierProfile.counterScale),
          after.map(v=>-v*kinematic.counterWeight*tierProfile.counterScale)),
        monsterPoseFrames(kinematic.supportPart,wind,contact,
          before.map(v=>v*kinematic.groundWeight*tierProfile.supportScale*.52),
          after.map(v=>-v*kinematic.groundWeight*tierProfile.supportScale*.31))
      ];
      return Object.freeze({
        id:variantId==='BASE'?attackId:attackId+'_'+variantId,
        sourceAttackId:attackId,variantId,presentationTier:motionTier,
        grammar:MOTION_GRAMMARS.attack,motif,
        poseKeyTimes:Object.freeze(phaseTimes),contactMarkerUnchanged:true,
        weightTransfer:detail.presentationVariation.limbPhase,
        primaryContactLimb:primaryPart,
        secondaryRigParts:species.specialParts,
        jointTracks:Object.freeze(joints),
        animationChannelsContainDistinctArticulatedCurves:true,
        sourceType:'SHARED_SEMANTIC_JOINT_CURVES_REQUIRES_NATIVE_RIG_ADAPTATION',
        authoritativeRootMovement:false,
        handoffToGameplayContactMarker:true,authoritativeHitboxAndMovementUnchanged:true,
        rigSpecificCurvesAndContactsRequired:true,verified:false
      });
    })
  ));
  // 임포트/메인: 종족별 기존 관절 정의로 스킬·방어·피격·연기·죽음까지 서로 다른 키포즈를 준비한다.
  // 플랫폼별 GLB/애니메이터 적용과 실제 재생 검증 전에는 모션 클립이라고 주장하지 않는다.
  const expressiveGroups=Object.freeze({
    skills:species.skills.map(value=>value.split(':')[0]),
    defense:profile.groups.defense,
    reactions:profile.groups.reactions,
    acting:profile.groups.acting,
    deaths:profile.groups.deaths,
    signature:profile.groups.signature
  });
  const expressiveChoreography=Object.freeze(Object.entries(expressiveGroups).flatMap(([group,roles])=>
    unique(roles).map((role,index)=>{
      const motif=monsterAttackMotif(role),shape=COMMON_MONSTER_ATTACK_MOTIFS[motif];
      const intensity={skills:1.08,defense:.56,reactions:.85,acting:.43,deaths:1.21,signature:1.16}[group];
      const phaseTimes=group==='skills'?[0,.12,.35,.60,.84,1]
        :group==='deaths'?[0,.15,.39,.73,.93,1]:[0,.16,.37,.64,.86,1];
      const wind=phaseTimes[2],contact=phaseTimes[3],side=index%2===0?1:-1;
      const rolePart=species.specialParts.find(part=>
        (part==='SPINNERETS'&&/WEB|SILK/.test(role))
        ||(part==='WINGS'&&/WING|FLY|HOVER/.test(role))
        ||(part==='TAIL'&&/TAIL|COIL/.test(role))
        ||(part==='CORE'&&/CORE/.test(role))
        ||(part==='ELYTRA'&&/SHELL|ELYTRA/.test(role))
        ||(part==='ANTENNAE'&&/ANTENNA|SIGNAL/.test(role)));
      const primaryPart=rolePart||(group==='defense'||group==='reactions'
        ?kinematic.counterPart:species.contactLimbs[index%species.contactLimbs.length]);
      const supportPart=primaryPart===kinematic.supportPart?kinematic.counterPart:kinematic.supportPart;
      const before=kinematic.coil.map((v,i)=>(v+shape.before[i]*side)*tierProfile.windScale*intensity);
      const after=kinematic.hit.map((v,i)=>(v+shape.contact[i]*side)*tierProfile.contactScale*intensity);
      const jointTracks=Object.freeze([
        monsterPoseFrames(primaryPart,wind,contact,before,after),
        monsterPoseFrames(supportPart,wind,contact,
          before.map(v=>-v*kinematic.counterWeight*tierProfile.counterScale),
          after.map(v=>-v*kinematic.groundWeight*tierProfile.supportScale))
      ]);
      return Object.freeze({
        id:role,group,presentationTier:motionTier,bodyPlan:species.bodyPlan,
        sourceHierarchyLevel:tierActing.includes(role)||tierSignature.includes(role)
          ?'PRESENTATION_TIER':species.skills.some(value=>value.startsWith(role+':'))
          ||species.defense.includes(role)||species.signature.includes(role)?'SPECIES':'BODY_PLAN',
        motif,primaryContactLimb:primaryPart,secondaryRigParts:species.specialParts,
        poseKeyTimes:Object.freeze(phaseTimes),jointTracks,
        animationChannelsContainDistinctArticulatedCurves:true,
        sourceType:'SHARED_SEMANTIC_JOINT_CURVES_REQUIRES_NATIVE_RIG_ADAPTATION',
        contactMarkerUnchanged:true,rigSpecificCurvesAndContactsRequired:true,
        authoritativeRootMovement:false,authoritativeHitboxAndMovementUnchanged:true,
        gameplayAuthority:false,verified:false
      });
    })
  ));
  // 네발 전용 60동작: 전·후지 지지, 관절 반동, 상황별 피격과 사망 잔류 자세.
  // 원본 관절 의미 레시피이며, 실제 모션 에셋/보간 구현은 리그별 네이티브 연결이 필요하다.
  const quadrupedQuota=Object.freeze({
    locomotion:12,attacks:15,defense:6,reactions:7,acting:7,deaths:6,skill:4,signature:3
  });
  const quadruped60=/^QUADRUPED_/.test(species.bodyPlan)
    ?Object.freeze(Object.entries(quadrupedQuota).flatMap(([group,count])=>{
      const roles=profile.groups[group];
      if(!roles?.length)throw Error('QUADRUPED_ACTION_GROUP_MISSING:'+id+':'+group);
      const groupStart=Object.keys(quadrupedQuota).slice(0,Object.keys(quadrupedQuota).indexOf(group))
        .reduce((sum,key)=>sum+quadrupedQuota[key],0);
      return Array.from({length:count},(_,index)=>{
        const role=roles[index%roles.length],variant=Math.floor(index/roles.length);
        const side=index%2===0?1:-1,dying=group==='deaths',moving=group==='locomotion';
        const slot=groupStart+index+1;
        const weight={locomotion:.72,attacks:1.12,defense:.76,reactions:.95,acting:.48,deaths:1.16,skill:1.04,signature:1.17}[group];
        const level=weight*(1+variant*.065+slot*.0017),lean=side*(.03+slot*.0013);
        const phaseTimes=dying?[0,.12,.30,.52,.76,1]
          :moving?[0,.14,.30,.55,.77,1]:[0,.12,.34,.58,.80,1];
        const before=kinematic.coil.map((v,axis)=>(v+(axis===0?lean:axis===1?-.025*side:.012*slot/60))*level);
        const after=kinematic.hit.map((v,axis)=>(v+(axis===1?lean:axis===2?.018*side:.009*slot/60))*level*(dying?1.3:1));
        const fore=monsterPoseFrames('FORELEGS',phaseTimes[2],phaseTimes[3],before,after,
          {holdEnd:dying,detail:true,collapseSide:dying?side:0});
        const hind=monsterPoseFrames('HINDLEGS',phaseTimes[2],phaseTimes[3],
          before.map(v=>-v*.7),after.map(v=>-v*(dying?.82:.48)),
          {holdEnd:dying,detail:true,followDelay:.018,collapseSide:dying?-side:0});
        const spinePart=species.specialParts.find(part=>/SPINE|NECK|SHOULDERS|TAIL/.test(part))||kinematic.counterPart;
        const expression=monsterPoseFrames(spinePart,phaseTimes[2],phaseTimes[3],
          before.map(v=>v*.35),after.map(v=>v*(dying?1.1:.48)),
          {holdEnd:dying,detail:true,followDelay:.035,collapseSide:dying?side:0});
        return Object.freeze({
          id:id+'_Q60_'+upper(group)+'_'+String(index+1).padStart(2,'0'),
          sourceMotionId:role,group,variation:variant,bodyPlan:species.bodyPlan,
          poseKeyTimes:freezeList(phaseTimes),jointTracks:Object.freeze([fore,hind,expression]),
          semanticLegChannels:freezeList(['FRONT_LEFT','FRONT_RIGHT','HIND_LEFT','HIND_RIGHT']),
          diagonalGaitPhase:freezeList(moving?[0,.5,.5,0]:[0,0,0,0]),
          supportContactRequired:true,groundProbeAndFootLockRequired:true,
          deathStage:dying?['STAGGER','FRONT_COLLAPSE','LEFT_COLLAPSE','RIGHT_COLLAPSE','REAR_COLLAPSE','SETTLE'][index]:null,
          deathEndPoseHeld:dying,headNeckSpineFollowThrough:true,
          gazeEarsTailFacialChannelsOnlyWhenAnatomyExists:true,
          interpolation:'CUBIC_EASE_WITH_POSE_VELOCITY_MATCH',
          handoffToExistingHitDeathAndMoveEvents:true,rootAndHitboxUnchanged:true,
          sourceType:'SHARED_SEMANTIC_JOINT_CURVES_REQUIRES_NATIVE_RIG_ADAPTATION',
          runtimeVerified:false,productionVerified:false,gameplayAuthority:false
        });
      });
    }))
    :Object.freeze([]);
  // 메인: 무척추·곤충·비행·마법·수중·뱀형·촉수형을 실제 해부학 의미에 맞춰 60개씩 준비한다.
  // 기존 네발 60개는 재사용하고, 사람형 캐릭터의 모션·새 게임플레이 명령으로 오인하지 않는다.
  const nonHumanoidKind=/^QUADRUPED_/.test(species.bodyPlan)?'QUADRUPED'
    :/ARACHNID|HEXAPOD/.test(species.bodyPlan)?'ARTHROPOD'
    :species.bodyPlan==='FLYING'?'FLIGHT'
    :species.bodyPlan==='FLOATING_GHOST'?'ETHEREAL_MAGIC'
    :species.bodyPlan==='AMORPHOUS'?'AMORPHOUS_MAGIC'
    :species.bodyPlan==='HEAVY_GOLEM_OR_BOSS'?'CONSTRUCT_MAGIC'
    :species.bodyPlan==='AQUATIC'?'AQUATIC'
    :species.bodyPlan==='REPTILE_OR_SERPENT'?'SERPENT'
    :species.bodyPlan==='CENTAUR'?'HYBRID_QUADRUPED'
    :species.bodyPlan==='TENTACLED'?'TENTACLE'
    :species.bodyPlan==='SWARM'?'SWARM'
    :null;
  const motion60=nonHumanoidKind==='QUADRUPED'?quadruped60
    :!nonHumanoidKind?Object.freeze([])
    :Object.freeze(Object.entries(quadrupedQuota).flatMap(([group,count])=>{
      const roles=profile.groups[group];
      if(!roles?.length)throw Error('NON_HUMANOID_ACTION_GROUP_MISSING:'+id+':'+group);
      const groupStart=Object.keys(quadrupedQuota).slice(0,Object.keys(quadrupedQuota).indexOf(group))
        .reduce((sum,key)=>sum+quadrupedQuota[key],0);
      const isDeath=group==='deaths',isLocomotion=group==='locomotion';
      const aerial=nonHumanoidKind==='FLIGHT'||nonHumanoidKind==='ETHEREAL_MAGIC';
      const floating=aerial||nonHumanoidKind==='AQUATIC'||nonHumanoidKind==='SWARM';
      const originParts=species.specialParts;
      // 관절·변형 체인은 등록된 실제 종족 부위만 사용. 다른 체형의 팔다리는 생성하지 않는다.
      const leadPart=kinematic.supportPart,followingPart=kinematic.counterPart;
      const expressivePart=originParts.find(part=>part!==leadPart&&part!==followingPart
        &&/WINGS|ANTENNAE|ELYTRA|TAIL|NECK|HEAD|CORE|SPINNERETS|ABDOMEN|VEIL|LOBES|FINS|TENTACLES|FORMATION/.test(part))
        ||originParts.find(part=>part!==leadPart&&part!==followingPart)||leadPart;
      return Array.from({length:count},(_,index)=>{
        const sourceMotionId=roles[index%roles.length],variation=Math.floor(index/roles.length);
        const side=index%2===0?1:-1;
        const slot=groupStart+index+1;
        const emphasis={locomotion:.7,attacks:1.08,defense:.75,reactions:.92,acting:.42,deaths:1.19,skill:1.06,signature:1.13}[group];
        const amplitude=emphasis*(1+variation*.062+slot*.0019);
        const timing=isDeath?[0,.11,.32,.56,.78,1]
          :isLocomotion?[0,.16,.34,.56,.81,1]:[0,.13,.32,.57,.83,1];
        const phaseSign=nonHumanoidKind==='SERPENT'||nonHumanoidKind==='TENTACLE'?-1:1;
        const coil=kinematic.coil.map((value,axis)=>(value+side*(axis===0?.07+slot*.0009:.02)) *amplitude);
        const release=kinematic.hit.map((value,axis)=>
          (value+phaseSign*side*(axis===1?.065+slot*.0008:axis===2?.025:.016))*amplitude*(isDeath?1.19:1));
        const tracks=Object.freeze([
          monsterPoseFrames(leadPart,timing[2],timing[3],coil,release,
            {holdEnd:isDeath,detail:true,collapseSide:isDeath?side:0}),
          monsterPoseFrames(followingPart,timing[2],timing[3],
            coil.map(v=>-v*kinematic.counterWeight*.68),
            release.map(v=>-v*kinematic.counterWeight*.54),
            {holdEnd:isDeath,detail:true,followDelay:.019,collapseSide:isDeath?-side:0}),
          monsterPoseFrames(expressivePart,timing[2],timing[3],
            coil.map(v=>v*.36),release.map(v=>v*(isDeath?.78:.43)),
            {holdEnd:isDeath,detail:true,followDelay:.038,collapseSide:isDeath?side:0})
        ]);
        const isArthropod=nonHumanoidKind==='ARTHROPOD';
        const isMagic=nonHumanoidKind.includes('MAGIC');
        return Object.freeze({
          id:id+'_M60_'+upper(group)+'_'+String(index+1).padStart(2,'0'),
          sourceMotionId,group,variation,bodyPlan:species.bodyPlan,
          bodyPlanFamily:nonHumanoidKind,poseKeyTimes:freezeList(timing),
          jointTracks:tracks,articulationParts:freezeList([leadPart,followingPart,expressivePart]),
          phaseRelationship:detail.presentationVariation.limbPhase,
          supportLimbCount:nonHumanoidKind==='HYBRID_QUADRUPED'?4
            :isArthropod?(species.bodyPlan==='HEXAPOD_INSECT'?6:8):0,
          gaitPhaseOffsets:isArthropod
            ?freezeList(species.bodyPlan==='HEXAPOD_INSECT'?[0,.5,0,.5,0,.5]:[0,.5,.25,.75,.5,0,.75,.25])
            :freezeList([]),
          locomotionStyle:nonHumanoidKind==='FLIGHT'?'WING_BEAT_BANK_HOVER'
            :nonHumanoidKind==='AQUATIC'?'FINS_AND_TAIL_PROPULSION'
            :nonHumanoidKind==='SERPENT'?'DELAYED_SPINAL_BODY_WAVE'
            :nonHumanoidKind==='TENTACLE'?'ANCHOR_AND_DELAYED_TENTACLE_WAVE'
            :nonHumanoidKind==='SWARM'?'MEMBER_FORMATION_FLOW'
            :isArthropod?'STAGGERED_SUPPORT_AND_BODY_COUNTERWEIGHT'
            :nonHumanoidKind==='AMORPHOUS_MAGIC'?'SQUASH_STRETCH_VOLUME_PRESERVATION'
            :nonHumanoidKind==='ETHEREAL_MAGIC'?'VEIL_AND_HOVER_DRIFT'
            :nonHumanoidKind==='CONSTRUCT_MAGIC'?'WEIGHTED_CORE_AND_PLATE_RECOIL'
            :'ANATOMY_DEPENDENT',
          groundContactRequired:!floating&&nonHumanoidKind!=='SERPENT'&&nonHumanoidKind!=='AMORPHOUS_MAGIC',
          flightRootAndAltitudeOwnedByGameplay:aerial,
          magicCuesOnlyForExistingApprovedSkill:isMagic,
          facialOrSensoryFollowThroughOnlyWhenRigHasChannel:true,
          deathStage:isDeath?freezeList([
            'IMPACT_STAGGER','SUPPORT_LOSS','SIDE_COLLAPSE',
            'FULL_BODY_SETTLE','SPECIES_SIGNATURE_FALL','FINAL_REST'
          ])[index]:null,
          deathEndPoseHeld:isDeath,
          blend:Object.freeze({method:'POSE_AND_VELOCITY_MATCH',curve:'CUBIC_EASE',
            contactAware:!floating,secondaryFollowThrough:true}),
          existingEventRequired:true,newAttackOrSkillGranted:false,
          nativeRigOrDeformerBindingRequired:true,
          rootAndHitboxUnchanged:true,
          sourceType:'SHARED_SEMANTIC_JOINT_CURVES_REQUIRES_NATIVE_RIG_ADAPTATION',
          runtimeVerified:false,productionVerified:false,gameplayAuthority:false
        });
      });
    }));
  // 정예·보스: 기존 행동 이벤트에서만 선택 가능한 10개 안무×5개 표현 변주=50개.
  // 새 AI 패턴·쿨타임·페이즈 조건을 만들지 않고 기존 실제 행동을 접합한다.
  const tierMotifs=Object.freeze([
    ['acting','attacks','defense'],['locomotion','attacks','attacks'],
    ['defense','attacks','reactions'],['skill','attacks','signature'],
    ['signature','attacks','defense'],['attacks','defense','attacks'],
    ['acting','skill','reactions'],['locomotion','defense','attacks'],
    ['attacks','skill','signature'],['defense','acting','attacks']
  ]);
  const tierActionPatterns=motionTier==='NORMAL'?Object.freeze([])
    :Object.freeze(tierMotifs.flatMap((groups,motifIndex)=>
      Array.from({length:5},(_,styleIndex)=>{
        const steps=Object.freeze(groups.map((group,stepIndex)=>{
          const options=profile.groups[group];
          if(!options?.length)throw Error('TIER_PATTERN_GROUP_MISSING:'+id+':'+group);
          const motionId=options[(motifIndex+styleIndex+stepIndex)%options.length];
          return Object.freeze({group,motionId,requiresExistingAuthorizedEvent:true,
            mustNotAdvanceCombatOrPhaseState:true});
        }));
        const lead=species.contactLimbs[(motifIndex+styleIndex)%species.contactLimbs.length];
        // 접촉 부위명(턱/발끝/뿔/무기 등)은 실제 관절명이 아닐 수 있으므로
        // 종족이 선언한 관절·변형 부위에만 리타게팅한다.
        const compatiblePart=species.specialParts.find(part=>part===lead||part.includes(lead)||lead.includes(part));
        const anatomyHint=/JAWS|FANG|BITE/.test(lead)?/JAWS|NECK|HEAD|FANG/
          :/FOREPAWS|FRONT_LEG/.test(lead)?/FORELEGS|FRONT_LEGS|SIX_LEGS|EIGHT_LEGS/
          :/HANDS|FIST|SPEAR/.test(lead)?/ARMS|FISTS|SCYTHE_ARMS|ETHEREAL_ARMS/
          :/HOOVES/.test(lead)?/HOOF_CONTACT|FOUR_LEGS/
          :/TENTACLE/.test(lead)?/TENTACLES/
          :/STINGER/.test(lead)?/TAIL_STINGER|TAIL/
          :/SURFACE/.test(lead)?/SURFACE|LOBES/
          :/SWARM/.test(lead)?/FRONT|MEMBERS/
          :null;
        const leadPart=compatiblePart||(anatomyHint&&species.specialParts.find(part=>anatomyHint.test(part)))
          ||kinematic.supportPart;
        const other=kinematic.counterPart===leadPart?kinematic.supportPart:kinematic.counterPart;
        const accent=species.specialParts.find(part=>part!==leadPart&&part!==other)||null;
        const wind=motionTier==='BOSS'?.37:.34,contact=motionTier==='BOSS'?.62:.57;
        const bias=(styleIndex-2)*.045,tierIntensity=motionTier==='BOSS'?1.15:1.06;
        const prep=kinematic.coil.map((value,axis)=>(value+(axis===0?bias:-bias*.45))*tierIntensity);
        const strike=kinematic.hit.map((value,axis)=>(value+(axis===1?bias:-bias*.35))*tierIntensity);
        return Object.freeze({
          id:id+'_'+motionTier+'_PATTERN_'+String(motifIndex*5+styleIndex+1).padStart(2,'0'),
          tier:motionTier,motifIndex,styleIndex,steps,
          contactLimb:lead,contactRigPart:leadPart,counterPart:other,
          poseKeyTimes:freezeList([0,.12,wind,contact,.83,1]),
          jointTracks:Object.freeze([
            monsterPoseFrames(leadPart,wind,contact,prep,strike,{detail:true}),
            monsterPoseFrames(other,wind,contact,
              prep.map(v=>-v*kinematic.counterWeight),
              strike.map(v=>-v*kinematic.counterWeight*.72),{detail:true,followDelay:.022}),
            ...(accent?[monsterPoseFrames(accent,wind,contact,
              prep.map(v=>v*.26),strike.map(v=>v*.39),{detail:true,followDelay:.044})]:[])
          ]),
          telegraphFromExistingActingOrSignature:true,
          variantPurpose:freezeList(['COUNTERBALANCE','GUARD_SHIFT','DISTANCE_READ',
            'RECOVERY_OVERLAP','SIGNATURE_ACCENT'])[styleIndex],
          entryRequiresGameApprovedActionSequence:true,
          aiLogicAndBossPhaseUnchanged:true,
          comboContactAndCancelWindowsUnchanged:true,
          continuity:Object.freeze({poseMatch:true,velocityMatch:true,gripOrContactLock:true,
            phaseMarkersImmutable:true,rootMotionGameplayOwned:true}),
          actualClipAndRigBindingRequired:true,
          runtimeVerified:false,productionVerified:false,gameplayAuthority:false
        });
      })
    ));
  const bipedSync=['HUMANOID_UNDEAD','BOSS_BIPED'].includes(species.bodyPlan)
    ?createDuelCombatMotionLoadout({
      weaponFamily:'UNARMED',platform:platformId,actorClass:'HUMANOID_NPC',
      bodyPlan:species.bodyPlan
    })
    :null;
  // 장르별 요청 슬롯만 투영한다. 다른 장르로 전용된 원본 동작은 삭제하지 않는다.
  const requestedGroups=COMMON_GENRE_MOTION_CONTEXTS[requestedGenre];
  const semanticOrigin=new Set([...species.locomotion,...species.attacks,...species.defense,
    ...species.skills.map(value=>value.split(':')[0]),...species.signature]);
  const tierRoles=new Set([...tierActing,...tierSignature]);
  const profileGroupForRole=Object.freeze({
    stance:'acting',locomotion:'locomotion',attacks:'attacks',defense:'defense',
    skills:'skill',interactions:'acting',signature:'signature'
  });
  const roleRequests=Object.freeze(requestedGroups.flatMap(group=>{
    const sourceGroup=profileGroupForRole[group];
    const ids=group==='attacks'
      ?unique([...(profile.groups.attacks||[]),...choreography.filter(row=>row.variantId!=='BASE').map(row=>row.id)])
      :(profile.groups[sourceGroup]||[]);
    return ids.map(role=>Object.freeze({
      id:role,group,sourceGroup,
      sourceHierarchyLevel:tierRoles.has(role)||role.endsWith('_COUNTER_LEAD')||role.endsWith('_CROSS_BODY')
        ?'PRESENTATION_TIER':semanticOrigin.has(role)?'SPECIES':'BODY_PLAN',
      dna:createMotionDNA({
        motionId:role,bodyPlan:species.bodyPlan,rigProfile:profile.rigProfile,
        speciesOrArchetype:id,styleFamily,platformVariant:platformId,
        runtimeVerificationState:'PREPARED_SEMANTIC'
      }),
      preparedSemanticOnly:true,nativeRigBindingRequired:true
    }));
  }));
  const coverage=auditMotionCoverage(profile);
  return Object.freeze({
    id,species,profile,genre:requestedGenre,platform:platformId,
    master,actionSource,masterActuallyExistsInSharedRepository:!!master,
    bodyPlan:species.bodyPlan,rigProfile:profile.rigProfile,styleFamily:upper(styleFamily),
    presentationTier:motionTier,tierPoseIdentity:tierProfile.poseIdentity,
    speciesHierarchy:freezeList(['BODY_PLAN:'+species.bodyPlan,'SPECIES:'+id,'PRESENTATION_TIER:'+motionTier]),
    genreGroups:requestedGroups,roleRequests,
    choreography,expressiveChoreography,quadruped60,motion60,nonHumanoidKind,tierActionPatterns,bipedSync,cues,coverage,candidates:motionSetToCandidates(profile,platformId,styleFamily),
    contextSpecificSpeciesSignatureRequired:true,bodyPlanRigAndLimbBindingRequired:true,
    sourceStatus:'PREPARED_SEMANTIC_RUNTIME_UNVERIFIED',
    platformNativeAdaptationRequired:true,runtimeVerified:false,productionVerified:false,
    gameplayAuthority:false
  });
}

export function createMotionDNA(input={}) {
  const dna={
    MOTION_ID:text(input.MOTION_ID||input.motionId||input.id),
    BODY_PLAN:upper(input.BODY_PLAN||input.bodyPlan||'HUMANOID'),
    RIG_PROFILE:upper(input.RIG_PROFILE||input.rigProfile||'HUMANOID'),
    SPECIES_OR_ARCHETYPE:upper(input.SPECIES_OR_ARCHETYPE||input.speciesOrArchetype),
    STANCE:upper(input.STANCE||input.stance),
    STYLE_FAMILY:upper(input.STYLE_FAMILY||input.styleFamily),
    WEAPON_FAMILY:upper(input.WEAPON_FAMILY||input.weaponFamily),
    LEAD_SIDE:upper(input.LEAD_SIDE||input.leadSide),
    HAND_USAGE:upper(input.HAND_USAGE||input.handUsage),
    DIRECTION:upper(input.DIRECTION||input.direction),
    SPEED_CLASS:upper(input.SPEED_CLASS||input.speedClass),
    WEIGHT_CLASS:upper(input.WEIGHT_CLASS||input.weightClass),
    AIRBORNE_STATE:upper(input.AIRBORNE_STATE||input.airborneState),
    HEIGHT_CLASS:upper(input.HEIGHT_CLASS||input.heightClass),
    COMBAT_ROLE:upper(input.COMBAT_ROLE||input.combatRole),
    SKILL_ROLE:upper(input.SKILL_ROLE||input.skillRole),
    DEFENSE_ROLE:upper(input.DEFENSE_ROLE||input.defenseRole),
    REACTION_ROLE:upper(input.REACTION_ROLE||input.reactionRole),
    INTERACTION_ROLE:upper(input.INTERACTION_ROLE||input.interactionRole),
    TRAVERSAL_ROLE:upper(input.TRAVERSAL_ROLE||input.traversalRole),
    CONTACT_LIMB:upper(input.CONTACT_LIMB||input.contactLimb),
    CONTACT_PHASE:upper(input.CONTACT_PHASE||input.contactPhase),
    STARTUP_CLASS:upper(input.STARTUP_CLASS||input.startupClass),
    RECOVERY_CLASS:upper(input.RECOVERY_CLASS||input.recoveryClass),
    TRAVEL_VECTOR:upper(input.TRAVEL_VECTOR||input.travelVector),
    ROOT_MOTION_MODE:upper(input.ROOT_MOTION_MODE||input.rootMotionMode||'IN_PLACE_OR_GAME_OWNED'),
    MIRROR_SAFE:input.MIRROR_SAFE===true||input.mirrorSafe===true,
    LOOPABLE:input.LOOPABLE===true||input.loopable===true,
    PAIR_ROLE:upper(input.PAIR_ROLE||input.pairRole),
    ENVIRONMENT_TAGS:freezeList(unique(input.ENVIRONMENT_TAGS||input.environmentTags)),
    COMPATIBILITY_TAGS:freezeList(unique(input.COMPATIBILITY_TAGS||input.compatibilityTags)),
    EXCLUSION_TAGS:freezeList(unique(input.EXCLUSION_TAGS||input.exclusionTags)),
    PLATFORM_VARIANT:upper(input.PLATFORM_VARIANT||input.platformVariant),
    SOURCE_PROVENANCE:text(input.SOURCE_PROVENANCE||input.sourceProvenance),
    STYLE_VARIANT_PARENT:text(input.STYLE_VARIANT_PARENT||input.styleVariantParent),
    RUNTIME_VERIFICATION_STATE:upper(input.RUNTIME_VERIFICATION_STATE||input.runtimeVerificationState||'PREPARED_ONLY')
  };
  return Object.freeze(dna);
}

function overlapScore(a=[],b=[],weight=1){
  if(!a.length||!b.length)return 0;
  const set=new Set(a.map(upper));
  return b.map(upper).filter(x=>set.has(x)).length*weight;
}

function hardMismatch(candidate={},context={}){
  const dna=candidate.dna||candidate;
  const requiredBody=upper(context.bodyPlan);
  const requiredRig=upper(context.rigProfile);
  const requiredPlatform=upper(context.platform);
  const weapon=upper(context.weaponFamily);
  if(requiredBody&&dna.BODY_PLAN&&dna.BODY_PLAN!==requiredBody&&!dna.COMPATIBILITY_TAGS?.includes(requiredBody))return 'BODY_PLAN';
  if(requiredRig&&dna.RIG_PROFILE&&dna.RIG_PROFILE!==requiredRig&&!dna.COMPATIBILITY_TAGS?.includes(requiredRig))return 'RIG_PROFILE';
  if(requiredPlatform&&dna.PLATFORM_VARIANT&&dna.PLATFORM_VARIANT!==requiredPlatform)return 'PLATFORM';
  if(weapon&&dna.WEAPON_FAMILY&&dna.WEAPON_FAMILY!=='UNARMED'&&dna.WEAPON_FAMILY!==weapon)return 'WEAPON_FAMILY';
  const exclusions=(dna.EXCLUSION_TAGS||[]).map(upper);
  const contextTags=[
    requiredBody,requiredRig,requiredPlatform,weapon,upper(context.stance),upper(context.airborneState),
    ...(context.environmentTags||[]).map(upper)
  ].filter(Boolean);
  if(contextTags.some(tag=>exclusions.includes(tag)))return 'EXCLUSION_TAG';
  return null;
}

export function scoreMotionCandidate(candidate={},context={},recentMotionIds=[]){
  const dna=candidate.dna||candidate;
  const mismatch=hardMismatch(candidate,context);
  if(mismatch)return Object.freeze({id:text(dna.MOTION_ID||candidate.id),valid:false,score:-Infinity,rejectedBy:mismatch});
  let score=0;
  const exact=[
    ['BODY_PLAN','bodyPlan',18],['RIG_PROFILE','rigProfile',16],['STANCE','stance',8],['STYLE_FAMILY','styleFamily',8],
    ['WEAPON_FAMILY','weaponFamily',12],['DIRECTION','direction',7],['SPEED_CLASS','speedClass',6],
    ['WEIGHT_CLASS','weightClass',6],['AIRBORNE_STATE','airborneState',10],['COMBAT_ROLE','combatRole',12],
    ['SKILL_ROLE','skillRole',12],['DEFENSE_ROLE','defenseRole',10],['REACTION_ROLE','reactionRole',10],
    ['TRAVERSAL_ROLE','traversalRole',10]
  ];
  for(const [dnaKey,contextKey,weight] of exact){
    const want=upper(context[contextKey]);
    if(want&&upper(dna[dnaKey])===want)score+=weight;
  }
  score+=overlapScore(dna.ENVIRONMENT_TAGS||[],context.environmentTags||[],3);
  score+=overlapScore(dna.COMPATIBILITY_TAGS||[],context.compatibilityTags||[],2);
  const id=text(dna.MOTION_ID||candidate.id);
  const recent=recentMotionIds.map(text);
  if(recent[recent.length-1]===id)score-=100;
  else if(recent.includes(id))score-=25;
  if(candidate.family&&context.previousFamily&&upper(candidate.family)===upper(context.previousFamily))score-=20;
  if(dna.RUNTIME_VERIFICATION_STATE==='VERIFIED_RUNTIME')score+=10;
  if(candidate.companyVerified===true)score+=8;
  return Object.freeze({id,valid:true,score,rejectedBy:null});
}

export function selectContextMotion({candidates=[],context={},recentMotionIds=[]}={}){
  const scored=(candidates||[]).map(candidate=>({candidate,result:scoreMotionCandidate(candidate,context,recentMotionIds)}))
    .filter(row=>row.result.valid)
    .sort((a,b)=>b.result.score-a.result.score||a.result.id.localeCompare(b.result.id));
  return Object.freeze({
    selected:scored[0]?.candidate||null,
    selectedId:scored[0]?.result.id||null,
    score:scored[0]?.result.score??null,
    ranked:Object.freeze(scored.map(row=>Object.freeze({id:row.result.id,score:row.result.score}))),
    deterministic:true,
    gameplayAuthority:false
  });
}

export function composeMotionStack({layers={},dna={},styleVariant=null,presentation={}}={}){
  const normalized={};
  for(const channel of MOTION_COMPOSITION_CHANNELS){
    const value=layers[channel]??layers[channel.toLowerCase()];
    if(value!==undefined&&value!==null&&value!=='')normalized[channel]=value;
  }
  const conflicts=[];
  const lower=normalized.LOWER_BODY||normalized.LOCOMOTION;
  const root=normalized.ROOT;
  if(root&&lower&&typeof root==='object'&&typeof lower==='object'&&root.ownsTranslation===true&&lower.ownsTranslation===true){
    conflicts.push('ROOT_TRANSLATION_DOUBLE_AUTHORITY');
  }
  if(normalized.LEFT_ARM&&normalized.UPPER_BODY&&normalized.LEFT_ARM.exclusive===true&&normalized.UPPER_BODY.exclusiveLeftArm===true){
    conflicts.push('LEFT_ARM_MASK_CONFLICT');
  }
  if(normalized.RIGHT_ARM&&normalized.UPPER_BODY&&normalized.RIGHT_ARM.exclusive===true&&normalized.UPPER_BODY.exclusiveRightArm===true){
    conflicts.push('RIGHT_ARM_MASK_CONFLICT');
  }
  return Object.freeze({
    target:MOTION_DIRECTOR_TARGET,
    dna:createMotionDNA(dna),
    layers:Object.freeze(normalized),
    styleVariant:styleVariant?Object.freeze({...styleVariant}):null,
    presentation:Object.freeze({...presentation}),
    conflicts:Object.freeze(conflicts),
    valid:conflicts.length===0,
    gameplayAuthority:false
  });
}

export function createMotionCompatibilityGraph({nodes=[],edges=[]}={}){
  const safeNodes=(nodes||[]).map(node=>Object.freeze({id:text(node.id),kind:upper(node.kind),tags:freezeList(unique(node.tags))})).filter(n=>n.id);
  const ids=new Set(safeNodes.map(n=>n.id));
  const safeEdges=(edges||[]).map(edge=>Object.freeze({
    from:text(edge.from),to:text(edge.to),type:upper(edge.type),verified:edge.verified===true
  })).filter(e=>ids.has(e.from)&&ids.has(e.to));
  const unresolved=(edges||[]).filter(edge=>!ids.has(text(edge.from))||!ids.has(text(edge.to))).map(edge=>Object.freeze({...edge}));
  return Object.freeze({
    nodes:Object.freeze(safeNodes),
    edges:Object.freeze(safeEdges),
    unresolved:Object.freeze(unresolved),
    valid:unresolved.length===0,
    requiredLibraryNodes:MOTION_LIBRARY_GRAPH_NODES
  });
}

export function buildSkillMotionSequence({prepare='PREPARE',charge='CHARGE',aim='AIM',release='RELEASE',impact='IMPACT_RESPONSE',recovery='RECOVERY',hold=null,cancel=null}={}){
  const phases=[prepare,charge,hold,aim,release,impact,recovery,cancel].filter(Boolean).map(upper);
  return Object.freeze({
    grammar:'SKILL',
    phases:Object.freeze(phases),
    requiredCore:Object.freeze(['PREPARE','RELEASE','RECOVERY']),
    valid:['PREPARE','RELEASE','RECOVERY'].every(required=>phases.includes(required)),
    gameplayTimingAuthority:false
  });
}

export function createReactionMatch({impactDirection='FRONT',impactHeight='MID',impactStrength='LIGHT',attackType='GENERIC',contactLimb='',bodyRegion='TORSO',stance='NEUTRAL',weightClass='STANDARD',airborneState='GROUNDED',wallProximity='CLEAR',groundState='STABLE',partialPhysics=true}={}){
  const strength=upper(impactStrength);
  const airborne=upper(airborneState);
  const wall=upper(wallProximity);
  let output='LOCAL_RECOIL';
  if(airborne!=='GROUNDED')output='AIR_HIT';
  else if(wall!=='CLEAR'&&['HEAVY','LAUNCH'].includes(strength))output='WALL_HIT';
  else if(strength==='LAUNCH')output='LAUNCH';
  else if(strength==='HEAVY')output='FULL_BODY_HIT';
  else if(strength==='KNOCKDOWN')output='KNOCKDOWN';
  const partialRagdollEnabled=partialPhysics!==false&&['HEAVY','LAUNCH','KNOCKDOWN'].includes(strength);
  return Object.freeze({
    output,
    tags:Object.freeze({
      direction:upper(impactDirection),height:upper(impactHeight),strength,
      attackType:upper(attackType),contactLimb:upper(contactLimb),bodyRegion:upper(bodyRegion),stance:upper(stance),
      weightClass:upper(weightClass),airborneState:airborne,wallProximity:wall,groundState:upper(groundState)
    }),
    directionalReactionRequired:true,
    bodyRegionReactionRequired:true,
    partialRagdoll:Object.freeze({
      enabled:partialRagdollEnabled,
      mode:partialRagdollEnabled?'IMPACT_CHAIN_ONLY':'NONE',
      maxBlendSeconds:partialRagdollEnabled?.22:0,
      recoverToAuthoredPose:true,
      authoritativeRootAndColliderImmutable:true,
      visualPhysicsOnly:true
    }),
    gameplayHitResultAuthoritative:true
  });
}

export function createPairMotionContract({id='',family='GRAB',attackerMotion='',receiverMotion='',rootOffset=[0,0,0],facing='FACE_TARGET',contactPoints=[],heightOffset=0,timingMarkers=[],escapeExit=null}={}){
  return Object.freeze({
    id:text(id),
    family:upper(family),
    roles:Object.freeze({
      ATTACKER:text(attackerMotion),
      RECEIVER:text(receiverMotion)
    }),
    alignment:Object.freeze({
      rootOffset:Object.freeze((rootOffset||[0,0,0]).map(Number)),
      facing:upper(facing),
      contactPoints:freezeList(unique(contactPoints)),
      heightOffset:Number(heightOffset)||0,
      timingMarkers:freezeList(unique(timingMarkers)),
      escapeExit:text(escapeExit)||null
    }),
    gameplayApprovedEnvelopeRequired:true,
    perPlatformReauthoringAndRuntimeVerificationRequired:true,
    gameplayAuthority:false
  });
}

export function deriveMotionStyleVariant({parentId='',style='CARTOON',styles=[],modifiers={},preserve={}}={}){
  const normalizedStyle=upper(style);
  const profileKey=createStyleBible({styleFamily:normalizedStyle,styles}).profileKey;
  const defaults=ASSET_STYLE_PROFILES[profileKey]?.motion||{};
  const safeModifiers={
    poseExaggeration:clamp(modifiers.poseExaggeration??defaults.poseExaggeration??1,0.5,2),
    anticipationScale:clamp(modifiers.anticipationScale??defaults.anticipationScale??1,0.5,2),
    overshootScale:clamp(modifiers.overshootScale??defaults.overshootScale??1,0,2),
    squashStretch:clamp(modifiers.squashStretch??defaults.squashStretch??0,0,1),
    secondaryMotion:clamp(modifiers.secondaryMotion??defaults.secondaryMotion??1,0,2),
    recoveryPresentation:clamp(modifiers.recoveryPresentation??defaults.recoveryPresentation??1,0.5,2)
  };
  return Object.freeze({
    parentId:text(parentId),
    style:normalizedStyle,
    profileKey,
    modifiers:Object.freeze(safeModifiers),
    preserve:Object.freeze({
      ...preserve,
      gameplaySpeed:true,
      hitboxSemantics:true,
      damage:true,
      cooldown:true,
      authoritativeRootMovement:true,
      contactMarkerSync:true
    }),
    application:Object.freeze({
      actualJointCurvesRequired:true,rigSpecificRetargetRequired:true,
      anatomyAndJointLimitsRequired:true,adjacentClothingAndPropContactRequired:true,
      gazeHeadWeightActionFollowThroughOrder:true,
      preserveAuthoredImpactAndClipDuration:true,
      phaseScalingMeansPoseAndCurveRedistributionWithinLockedEvents:true,
      unsupportedSquashUsesPoseOnly:true,
      generatedClip:false
    }),
    originalImmutable:true,
    runtimeVerificationRequired:true
  });
}

export function mutateMotionVariant({parentId='',mutation='',value=null,provenance=''}={}){
  const kind=upper(mutation);
  if(MOTION_MUTATION_FORBIDDEN.includes(kind)){
    return Object.freeze({allowed:false,parentId:text(parentId),mutation:kind,reason:'GAMEPLAY_OR_INTEGRITY_MUTATION_FORBIDDEN'});
  }
  const allowed=MOTION_MUTATIONS.includes(kind);
  return Object.freeze({
    allowed,
    parentId:text(parentId),
    mutation:kind,
    value,
    provenance:text(provenance),
    requiresCompatibilityQa:allowed,
    requiresRuntimeQa:allowed,
    gameplayAuthority:false
  });
}

export function createVariationMemory({history=[],maxSize=8}={}){
  const size=Math.max(1,Math.floor(Number(maxSize)||8));
  let rows=(history||[]).map(text).filter(Boolean).slice(-size);
  return Object.freeze({
    get history(){return Object.freeze([...rows]);},
    push(id){
      const value=text(id);
      if(value)rows=[...rows,value].slice(-size);
      return Object.freeze([...rows]);
    },
    penalty(id,family='',recentFamilies=[]){
      const value=text(id);
      if(rows[rows.length-1]===value)return 100;
      if(rows.includes(value))return 25;
      if(family&&(recentFamilies||[]).map(upper).includes(upper(family)))return 20;
      return 0;
    },
    maxSize:size
  });
}


export const MONSTER_BODY_PLAN_MOTION_DETAILS=Object.freeze({
  HUMANOID_UNDEAD:Object.freeze({
    aliases:Object.freeze(['HUMANOID','SMALL_HUMANOID_BIPED','UNDEAD_HUMANOID']),
    coverage:Object.freeze({locomotion:7,attacks:5,defense:3,reactions:6,acting:4,deaths:3,skill:3,signature:3}),
    requiredRoles:Object.freeze(['START','STOP','TURN','KNOCKDOWN','GET_UP']),
    presentationVariation:Object.freeze({weightScale:1,strideScale:1,torsoLean:1,anticipationPoseScale:1,recoilPoseScale:1,recoveryPoseScale:1,limbPhase:'BIPED_OPPOSED',visualLimbCount:4,tailFollow:0,wingFollow:0,tentacleFollow:0}),
    roles:Object.freeze({
      locomotion:Object.freeze(['IDLE_BREATH','LIMP_IDLE','WALK','RUN','START','STOP','TURN_L','TURN_R']),
      attacks:Object.freeze(['LIGHT_ATTACK_A','LIGHT_ATTACK_B','LIGHT_ATTACK_C','HEAVY_ATTACK','SHOVE']),
      defense:Object.freeze(['GUARD','DODGE_L','DODGE_R']),
      reactions:Object.freeze(['HIT_FRONT','HIT_BACK','HIT_LEFT','HIT_RIGHT','STAGGER','KNOCKDOWN','GET_UP']),
      acting:Object.freeze(['BREATH_IDLE','ALERT','THREAT_DISPLAY','SEARCH']),
      deaths:Object.freeze(['DEATH_FRONT','DEATH_BACK','DEATH_SIDE']),
      skill:Object.freeze(['SKILL_PREPARE','SKILL_RELEASE','SKILL_RECOVERY']),
      signature:Object.freeze(['IDLE_SIGNATURE','ATTACK_SIGNATURE','DEATH_SIGNATURE'])
    })
  }),
  HEAVY_BIPED:Object.freeze({
    aliases:Object.freeze([]),
    coverage:Object.freeze({locomotion:7,attacks:5,defense:3,reactions:5,acting:3,deaths:3,skill:3,signature:4}),
    requiredRoles:Object.freeze(['HEAVY_START','HEAVY_STOP','HEAVY_TURN','HEAVY_RECOVERY']),
    presentationVariation:Object.freeze({weightScale:1.45,strideScale:.9,torsoLean:.8,anticipationPoseScale:1.25,recoilPoseScale:1.3,recoveryPoseScale:1.35,limbPhase:'HEAVY_BIPED_OPPOSED',visualLimbCount:4,tailFollow:0,wingFollow:0,tentacleFollow:0}),
    roles:Object.freeze({
      locomotion:Object.freeze(['HEAVY_IDLE','HEAVY_WALK','HEAVY_RUN','HEAVY_START','HEAVY_STOP','HEAVY_TURN_L','HEAVY_TURN_R','HEAVY_RECOVERY']),
      attacks:Object.freeze(['OVERHEAD_SLAM','SWEEP_ATTACK','DOUBLE_HAND_SMASH','CHARGE_ATTACK','BODY_SHOVE']),
      defense:Object.freeze(['HEAVY_GUARD','BRACE','SIDESTEP']),
      reactions:Object.freeze(['HEAVY_HIT','HIT_SIDE','STAGGER','KNOCKDOWN','GET_UP']),
      acting:Object.freeze(['HEAVY_BREATH','THREAT_DISPLAY','ROAR']),
      deaths:Object.freeze(['HEAVY_DEATH_FRONT','HEAVY_DEATH_SIDE','HEAVY_COLLAPSE']),
      skill:Object.freeze(['SKILL_PREPARE','GROUND_SLAM_RELEASE','SKILL_RECOVERY']),
      signature:Object.freeze(['IDLE_SIGNATURE','LOCOMOTION_SIGNATURE','ATTACK_SIGNATURE','DEATH_SIGNATURE'])
    })
  }),
  BOSS_BIPED:Object.freeze({
    aliases:Object.freeze([]),
    coverage:Object.freeze({locomotion:7,attacks:6,defense:3,reactions:5,acting:5,deaths:2,skill:4,signature:6}),
    requiredRoles:Object.freeze(['INTRO','PHASE_CHANGE','ENRAGE','FAILED_ATTACK_RECOVERY','BOSS_DEATH_SEQUENCE']),
    presentationVariation:Object.freeze({weightScale:1.5,strideScale:1,torsoLean:1.05,anticipationPoseScale:1.4,recoilPoseScale:1.35,recoveryPoseScale:1.45,limbPhase:'BOSS_BIPED_WEIGHTED',visualLimbCount:4,tailFollow:.25,wingFollow:.25,tentacleFollow:.25}),
    roles:Object.freeze({
      locomotion:Object.freeze(['BOSS_IDLE','BOSS_WALK','BOSS_RUN','BOSS_START','BOSS_STOP','BOSS_TURN_L','BOSS_TURN_R']),
      attacks:Object.freeze(['LIGHT_ATTACK_A','LIGHT_ATTACK_B','HEAVY_ATTACK_A','GAP_CLOSER','AOE_ATTACK','SIGNATURE_ATTACK']),
      defense:Object.freeze(['BOSS_GUARD','BOSS_DODGE','BOSS_REVERSAL']),
      reactions:Object.freeze(['BOSS_HIT_LIGHT','BOSS_HIT_HEAVY','BOSS_STAGGER','BOSS_KNOCKDOWN','BOSS_GET_UP']),
      acting:Object.freeze(['INTRO','TAUNT','PHASE_CHANGE','ENRAGE','FAILED_ATTACK_RECOVERY']),
      deaths:Object.freeze(['BOSS_DEATH_SEQUENCE','BOSS_DEATH_ALTERNATE']),
      skill:Object.freeze(['SKILL_PREPARE','SKILL_RELEASE','ULTIMATE','SKILL_RECOVERY']),
      signature:Object.freeze(['INTRO_SIGNATURE','PHASE_SIGNATURE','ENRAGE_SIGNATURE','ATTACK_SIGNATURE','HIT_SIGNATURE','DEATH_SIGNATURE'])
    })
  }),
  HEAVY_GOLEM_OR_BOSS:Object.freeze({
    aliases:Object.freeze(['GOLEM','HEAVY_GOLEM']),
    coverage:Object.freeze({locomotion:7,attacks:5,defense:3,reactions:5,acting:3,deaths:3,skill:3,signature:4}),
    requiredRoles:Object.freeze(['HEAVY_START','HEAVY_STOP','HEAVY_TURN','HEAVY_RECOVERY']),
    presentationVariation:Object.freeze({weightScale:1.75,strideScale:.75,torsoLean:.55,anticipationPoseScale:1.3,recoilPoseScale:1.5,recoveryPoseScale:1.55,limbPhase:'RIGID_MASS_DELAYED',visualLimbCount:4,tailFollow:0,wingFollow:0,tentacleFollow:0}),
    roles:Object.freeze({
      locomotion:Object.freeze(['GOLEM_IDLE','GOLEM_WALK','GOLEM_RUN','HEAVY_START','HEAVY_STOP','HEAVY_TURN_L','HEAVY_TURN_R','HEAVY_RECOVERY']),
      attacks:Object.freeze(['GOLEM_OVERHEAD_SLAM','GOLEM_SWEEP','GOLEM_DOUBLE_SMASH','GOLEM_CHARGE','GOLEM_STOMP']),
      defense:Object.freeze(['GOLEM_BRACE','GOLEM_GUARD','GOLEM_DEFLECT']),
      reactions:Object.freeze(['GOLEM_HIT','GOLEM_CRACK_RECOIL','GOLEM_STAGGER','GOLEM_KNEEL','GOLEM_RECOVER']),
      acting:Object.freeze(['GOLEM_POWER_IDLE','GOLEM_THREAT','GOLEM_CORE_PULSE']),
      deaths:Object.freeze(['GOLEM_COLLAPSE','GOLEM_SHATTER','GOLEM_KNEEL_DEATH']),
      skill:Object.freeze(['GOLEM_SKILL_PREPARE','GOLEM_AOE_RELEASE','GOLEM_SKILL_RECOVERY']),
      signature:Object.freeze(['IDLE_SIGNATURE','STOMP_SIGNATURE','CORE_SIGNATURE','DEATH_SIGNATURE'])
    })
  }),
  QUADRUPED_CANINE:Object.freeze({
    aliases:Object.freeze(['CANINE','WOLF_QUADRUPED']),
    coverage:Object.freeze({locomotion:8,attacks:4,defense:2,reactions:5,acting:4,deaths:2,skill:2,signature:4}),
    requiredRoles:Object.freeze(['STALK','SPRINT','LUNGE_BITE','GET_UP']),
    presentationVariation:Object.freeze({weightScale:.9,strideScale:1.2,torsoLean:1.15,anticipationPoseScale:1.1,recoilPoseScale:.9,recoveryPoseScale:.9,limbPhase:'QUADRUPED_TROT_GALLOP',visualLimbCount:4,tailFollow:1,wingFollow:0,tentacleFollow:0}),
    roles:Object.freeze({
      locomotion:Object.freeze(['CANINE_IDLE','CANINE_WALK','CANINE_TROT','CANINE_RUN','CANINE_SPRINT','CANINE_STALK','CANINE_TURN_L','CANINE_TURN_R','CANINE_STOP']),
      attacks:Object.freeze(['CANINE_BITE','CANINE_LUNGE_BITE','CANINE_SIDE_BITE','CANINE_POUNCE']),
      defense:Object.freeze(['CANINE_DODGE_SIDE','CANINE_BACKSTEP']),
      reactions:Object.freeze(['CANINE_HIT_FRONT','CANINE_HIT_SIDE','CANINE_STAGGER','CANINE_KNOCKDOWN','CANINE_GET_UP']),
      acting:Object.freeze(['CANINE_SNIFF','CANINE_ALERT','CANINE_GROWL','CANINE_HOWL_OR_BARK']),
      deaths:Object.freeze(['CANINE_DEATH_SIDE','CANINE_DEATH_FORWARD']),
      skill:Object.freeze(['CANINE_SKILL_PREPARE','CANINE_SKILL_RELEASE']),
      signature:Object.freeze(['STALK_SIGNATURE','POUNCE_SIGNATURE','HOWL_SIGNATURE','DEATH_SIGNATURE'])
    })
  }),
  QUADRUPED_HEAVY:Object.freeze({
    aliases:Object.freeze(['HEAVY_QUADRUPED','BEAR_QUADRUPED']),
    coverage:Object.freeze({locomotion:7,attacks:5,defense:2,reactions:5,acting:4,deaths:3,skill:2,signature:4}),
    requiredRoles:Object.freeze(['CHARGE','HEAVY_TURN','KNOCKDOWN','GET_UP']),
    presentationVariation:Object.freeze({weightScale:1.4,strideScale:.9,torsoLean:.8,anticipationPoseScale:1.25,recoilPoseScale:1.25,recoveryPoseScale:1.3,limbPhase:'QUADRUPED_HEAVY_WALK_GALLOP',visualLimbCount:4,tailFollow:.65,wingFollow:0,tentacleFollow:0}),
    roles:Object.freeze({
      locomotion:Object.freeze(['HEAVY_QUAD_IDLE','HEAVY_QUAD_WALK','HEAVY_QUAD_TROT','HEAVY_QUAD_RUN','HEAVY_QUAD_CHARGE','HEAVY_TURN_L','HEAVY_TURN_R','HEAVY_QUAD_STOP']),
      attacks:Object.freeze(['HEAVY_QUAD_BITE','HEAVY_QUAD_SWIPE','HEAVY_QUAD_RAM','HEAVY_QUAD_BODY_SLAM','HEAVY_QUAD_CHARGE_ATTACK']),
      defense:Object.freeze(['HEAVY_QUAD_BRACE','HEAVY_QUAD_EVADE']),
      reactions:Object.freeze(['HEAVY_QUAD_HIT_FRONT','HEAVY_QUAD_HIT_SIDE','HEAVY_QUAD_STAGGER','HEAVY_QUAD_KNOCKDOWN','HEAVY_QUAD_GET_UP']),
      acting:Object.freeze(['HEAVY_QUAD_SNIFF','HEAVY_QUAD_ALERT','HEAVY_QUAD_THREAT','HEAVY_QUAD_ROAR']),
      deaths:Object.freeze(['HEAVY_QUAD_DEATH_FRONT','HEAVY_QUAD_DEATH_SIDE','HEAVY_QUAD_COLLAPSE']),
      skill:Object.freeze(['HEAVY_QUAD_SKILL_PREPARE','HEAVY_QUAD_SKILL_RELEASE']),
      signature:Object.freeze(['LOCOMOTION_SIGNATURE','ROAR_SIGNATURE','ATTACK_SIGNATURE','DEATH_SIGNATURE'])
    })
  }),
  ARACHNID:Object.freeze({
    aliases:Object.freeze(['SPIDER_ARACHNID']),
    coverage:Object.freeze({locomotion:8,attacks:4,defense:3,reactions:4,acting:3,deaths:2,skill:3,signature:4}),
    requiredRoles:Object.freeze(['CRAWL','STRAFE','WALL_CRAWL_OR_EQUIVALENT','CEILING_CRAWL']),
    presentationVariation:Object.freeze({weightScale:.75,strideScale:1.15,torsoLean:.25,anticipationPoseScale:1.05,recoilPoseScale:.85,recoveryPoseScale:.8,limbPhase:'EIGHT_LEG_ALTERNATING_WAVE',visualLimbCount:8,tailFollow:0,wingFollow:0,tentacleFollow:0}),
    roles:Object.freeze({
      locomotion:Object.freeze(['IDLE_LEG_SHIFT','CRAWL','RUN','STRAFE_L','STRAFE_R','WALL_CRAWL','CEILING_CRAWL','TURN']),
      attacks:Object.freeze(['FANG_BITE','FRONT_LEG_STAB','POUNCE_ATTACK','WEB_OR_BODY_ATTACK']),
      defense:Object.freeze(['LEG_BRACE','SIDE_SCUTTLE','BACKSTEP']),
      reactions:Object.freeze(['HIT_FRONT','HIT_SIDE','LEG_STAGGER','KNOCKDOWN']),
      acting:Object.freeze(['PEDIPALP_TWITCH','THREAT_RAISE','SEARCH_LEG_TAP']),
      deaths:Object.freeze(['LEGS_CURL_DEATH','FLIP_COLLAPSE_DEATH']),
      skill:Object.freeze(['BURROW_PREPARE','BURROW_EMERGE','WEB_CAST']),
      signature:Object.freeze(['LEG_SHIFT_SIGNATURE','WALL_CRAWL_SIGNATURE','POUNCE_SIGNATURE','DEATH_SIGNATURE'])
    })
  }),
  ARACHNID_SCORPION:Object.freeze({
    aliases:Object.freeze(['SCORPION']),
    coverage:Object.freeze({locomotion:8,attacks:5,defense:3,reactions:4,acting:3,deaths:2,skill:3,signature:4}),
    requiredRoles:Object.freeze(['CRAWL','STRAFE','TAIL_STING','BURROW']),
    presentationVariation:Object.freeze({weightScale:.9,strideScale:1,torsoLean:.2,anticipationPoseScale:1.15,recoilPoseScale:1,recoveryPoseScale:.95,limbPhase:'EIGHT_LEG_SCORPION_ALTERNATING',visualLimbCount:8,tailFollow:1.4,wingFollow:0,tentacleFollow:0}),
    roles:Object.freeze({
      locomotion:Object.freeze(['SCORPION_IDLE','SCORPION_CRAWL','SCORPION_RUN','SCORPION_STRAFE_L','SCORPION_STRAFE_R','SCORPION_TURN_L','SCORPION_TURN_R','SCORPION_BURROW_MOVE']),
      attacks:Object.freeze(['CLAW_PINCH','DOUBLE_CLAW','TAIL_STING','TAIL_SWEEP','POUNCE_STING']),
      defense:Object.freeze(['CLAW_GUARD','SIDE_SCUTTLE','TAIL_GUARD']),
      reactions:Object.freeze(['HIT_FRONT','HIT_SIDE','TAIL_RECOIL','STAGGER']),
      acting:Object.freeze(['TAIL_AIM_IDLE','CLAW_THREAT','SAND_PROBE']),
      deaths:Object.freeze(['SCORPION_LEGS_CURL_DEATH','SCORPION_TAIL_COLLAPSE_DEATH']),
      skill:Object.freeze(['BURROW','BURROW_EMERGE','VENOM_STING_SKILL']),
      signature:Object.freeze(['TAIL_SIGNATURE','BURROW_SIGNATURE','STING_SIGNATURE','DEATH_SIGNATURE'])
    })
  }),
  HEXAPOD_INSECT:Object.freeze({
    aliases:Object.freeze(['INSECT','SIX_LEG_INSECT']),
    coverage:Object.freeze({locomotion:8,attacks:4,defense:3,reactions:4,acting:4,deaths:2,skill:3,signature:4}),
    requiredRoles:Object.freeze(['SIX_LEG_WALK','ANTENNA_SCAN','FLIP_RECOVER']),
    presentationVariation:Object.freeze({weightScale:.6,strideScale:1.1,torsoLean:.2,anticipationPoseScale:1,recoilPoseScale:.75,recoveryPoseScale:.8,limbPhase:'SIX_LEG_TRIPOD_GAIT',visualLimbCount:6,tailFollow:.2,wingFollow:.8,tentacleFollow:0}),
    roles:Object.freeze({
      locomotion:Object.freeze(['INSECT_IDLE','SIX_LEG_WALK','SIX_LEG_RUN','INSECT_TURN_L','INSECT_TURN_R','INSECT_SCUTTLE','WING_TAKEOFF','WING_LAND']),
      attacks:Object.freeze(['MANDIBLE_BITE','HORN_RAM','FORELEG_STRIKE','FLYING_DIVE']),
      defense:Object.freeze(['SHELL_BRACE','SIDE_SCUTTLE','WING_EVADE']),
      reactions:Object.freeze(['INSECT_HIT','SHELL_RECOIL','FLIP_OVER','FLIP_RECOVER']),
      acting:Object.freeze(['ANTENNA_SCAN','WING_FLUTTER','MANDIBLE_CLICK','THREAT_DISPLAY']),
      deaths:Object.freeze(['INSECT_COLLAPSE','INSECT_FLIP_DEATH']),
      skill:Object.freeze(['WING_CHARGE','BURST_RELEASE','SKILL_RECOVERY']),
      signature:Object.freeze(['ANTENNA_SIGNATURE','WING_SIGNATURE','HORN_OR_MANDIBLE_SIGNATURE','DEATH_SIGNATURE'])
    })
  }),
  REPTILE_OR_SERPENT:Object.freeze({
    aliases:Object.freeze(['SERPENT','SNAKE']),
    coverage:Object.freeze({locomotion:6,attacks:4,defense:2,reactions:4,acting:3,deaths:2,skill:3,signature:4}),
    requiredRoles:Object.freeze(['SLITHER_OR_BODY_PLAN_EQUIVALENT','TURN_COIL','RAISE_HEAD']),
    presentationVariation:Object.freeze({weightScale:.8,strideScale:1,torsoLean:0,anticipationPoseScale:1.1,recoilPoseScale:.9,recoveryPoseScale:.9,limbPhase:'BODY_WAVE_TRAVEL',visualLimbCount:0,tailFollow:1.5,wingFollow:0,tentacleFollow:0}),
    roles:Object.freeze({
      locomotion:Object.freeze(['IDLE_COIL','SLITHER_SLOW','SLITHER_FAST','TURN_COIL','RAISE_HEAD','LOWER_HEAD']),
      attacks:Object.freeze(['BITE','COIL_GRAB','TAIL_WHIP','VENOM_SPIT']),
      defense:Object.freeze(['COIL_GUARD','SLITHER_EVADE']),
      reactions:Object.freeze(['HEAD_RECOIL','BODY_WAVE_HIT','KNOCKBACK_COIL','RECOVER_COIL']),
      acting:Object.freeze(['TONGUE_FLICK','HEAD_TRACK','THREAT_COIL']),
      deaths:Object.freeze(['SERPENT_TWIST_DEATH','SERPENT_UNCOIL_DEATH']),
      skill:Object.freeze(['VENOM_PREPARE','VENOM_RELEASE','VENOM_RECOVERY']),
      signature:Object.freeze(['COIL_SIGNATURE','SLITHER_SIGNATURE','BITE_SIGNATURE','DEATH_SIGNATURE'])
    })
  }),
  FLYING:Object.freeze({
    aliases:Object.freeze(['BIRD','FLYING_CREATURE','WINGED']),
    coverage:Object.freeze({locomotion:8,attacks:4,defense:3,reactions:4,acting:3,deaths:2,skill:3,signature:4}),
    requiredRoles:Object.freeze(['TAKEOFF','FLY','BANK','HOVER','LAND_FROM_FLIGHT']),
    presentationVariation:Object.freeze({weightScale:.7,strideScale:1.25,torsoLean:1.1,anticipationPoseScale:1,recoilPoseScale:.8,recoveryPoseScale:.85,limbPhase:'WING_BEAT_WITH_BODY_LAG',visualLimbCount:2,tailFollow:.7,wingFollow:1.5,tentacleFollow:0}),
    roles:Object.freeze({
      locomotion:Object.freeze(['PERCH_IDLE','TAKEOFF','FLY','FAST_FLY','BANK_L','BANK_R','HOVER','LAND_FROM_FLIGHT']),
      attacks:Object.freeze(['DIVE_ATTACK','CLAW_STRIKE','BEAK_OR_BITE_ATTACK','AIR_PROJECTILE_ATTACK']),
      defense:Object.freeze(['AIR_DODGE_L','AIR_DODGE_R','WING_GUARD']),
      reactions:Object.freeze(['AIR_HIT','WING_STAGGER','SPIN_RECOVER','GROUND_HIT']),
      acting:Object.freeze(['WING_ADJUST','AIR_ALERT','CALL_DISPLAY']),
      deaths:Object.freeze(['FALL_DEATH','WING_COLLAPSE_DEATH']),
      skill:Object.freeze(['SKILL_HOVER_PREPARE','SKILL_DIVE_RELEASE','SKILL_AIR_RECOVERY']),
      signature:Object.freeze(['TAKEOFF_SIGNATURE','HOVER_SIGNATURE','DIVE_SIGNATURE','DEATH_SIGNATURE'])
    })
  }),
  AQUATIC:Object.freeze({
    aliases:Object.freeze(['FISH','EEL','AQUATIC_CREATURE']),
    coverage:Object.freeze({locomotion:8,attacks:4,defense:3,reactions:4,acting:3,deaths:2,skill:3,signature:4}),
    requiredRoles:Object.freeze(['CRUISE','ASCEND','DIVE','TURN_SWIM']),
    presentationVariation:Object.freeze({weightScale:.8,strideScale:1.2,torsoLean:.9,anticipationPoseScale:1,recoilPoseScale:.8,recoveryPoseScale:.75,limbPhase:'AQUATIC_BODY_WAVE',visualLimbCount:0,tailFollow:1.6,wingFollow:.5,tentacleFollow:.4}),
    roles:Object.freeze({
      locomotion:Object.freeze(['AQUATIC_IDLE','CRUISE','FAST_SWIM','TURN_SWIM','ASCEND','DIVE','BRAKE_SWIM','SURFACE_OR_BOTTOM_TRANSITION']),
      attacks:Object.freeze(['AQUATIC_BITE','AQUATIC_CHARGE','TAIL_STRIKE','AQUATIC_LUNGE']),
      defense:Object.freeze(['DIVE_EVADE','ROLL_EVADE','FIN_GUARD']),
      reactions:Object.freeze(['AQUATIC_HIT','BODY_RECOIL','SPIN_STAGGER','RECOVER_SWIM']),
      acting:Object.freeze(['FIN_IDLE','SCAN_SWIM','THREAT_DISPLAY']),
      deaths:Object.freeze(['SINK_DEATH','FLOAT_DEATH']),
      skill:Object.freeze(['AQUATIC_SKILL_PREPARE','AQUATIC_SKILL_RELEASE','AQUATIC_SKILL_RECOVERY']),
      signature:Object.freeze(['SWIM_SIGNATURE','TAIL_SIGNATURE','ATTACK_SIGNATURE','DEATH_SIGNATURE'])
    })
  }),
  AMORPHOUS:Object.freeze({
    aliases:Object.freeze(['SLIME','OOZE','AMORPHOUS_CREATURE']),
    coverage:Object.freeze({locomotion:6,attacks:4,defense:3,reactions:4,acting:3,deaths:2,skill:4,signature:4}),
    requiredRoles:Object.freeze(['SQUASH','STRETCH','RECOMBINE']),
    presentationVariation:Object.freeze({weightScale:.65,strideScale:.8,torsoLean:0,anticipationPoseScale:1.2,recoilPoseScale:1.4,recoveryPoseScale:1.2,limbPhase:'VOLUME_DEFORMATION',visualLimbCount:0,tailFollow:0,wingFollow:0,tentacleFollow:.5}),
    roles:Object.freeze({
      locomotion:Object.freeze(['AMORPHOUS_IDLE','STRETCH_MOVE','HOP_MOVE','SQUASH_STOP','TURN_FLOW','SLIDE_MOVE']),
      attacks:Object.freeze(['BODY_SLAM','STRETCH_STRIKE','ENGULF_ATTACK','SPLASH_ATTACK']),
      defense:Object.freeze(['SQUASH_DODGE','SPLIT_EVADE','HARDEN_GUARD']),
      reactions:Object.freeze(['SQUASH_HIT','STRETCH_RECOIL','SPLIT_REACTION','RECOMBINE']),
      acting:Object.freeze(['BUBBLE_IDLE','PULSE_ALERT','WOBBLE_THREAT']),
      deaths:Object.freeze(['MELT_DEATH','BURST_DEATH']),
      skill:Object.freeze(['SPLIT_PREPARE','SPLIT_RELEASE','ABSORB','RECOMBINE']),
      signature:Object.freeze(['WOBBLE_SIGNATURE','SPLIT_SIGNATURE','ENGULF_SIGNATURE','DEATH_SIGNATURE'])
    })
  }),
  FLOATING_GHOST:Object.freeze({
    aliases:Object.freeze(['GHOST','SPIRIT','FLOATING']),
    coverage:Object.freeze({locomotion:7,attacks:4,defense:3,reactions:4,acting:4,deaths:2,skill:4,signature:4}),
    requiredRoles:Object.freeze(['FLOAT','TELEPORT_TELEGRAPH','TELEPORT_RETURN']),
    presentationVariation:Object.freeze({weightScale:.35,strideScale:1.15,torsoLean:.5,anticipationPoseScale:1.1,recoilPoseScale:.9,recoveryPoseScale:.7,limbPhase:'FLOATING_TRAIL_LAG',visualLimbCount:2,tailFollow:.8,wingFollow:0,tentacleFollow:.7}),
    roles:Object.freeze({
      locomotion:Object.freeze(['FLOAT_IDLE','FLOAT_MOVE','FLOAT_FAST','FLOAT_TURN','FLOAT_ASCEND','FLOAT_DESCEND','FLOAT_STOP']),
      attacks:Object.freeze(['REACH_ATTACK','DASH_ATTACK','SCREAM_ATTACK','ETHEREAL_SWIPE']),
      defense:Object.freeze(['PHASE_EVADE','FLOAT_DODGE','DISPERSE_GUARD']),
      reactions:Object.freeze(['DISTORT_HIT','PHASE_RECOIL','DISPERSE_HIT','REFORM']),
      acting:Object.freeze(['HOVER_SWAY','STARE','WHISPER','THREAT_FLOAT']),
      deaths:Object.freeze(['DISSOLVE_DEATH','DISPERSE_DEATH']),
      skill:Object.freeze(['TELEPORT_TELEGRAPH','TELEPORT_OUT','TELEPORT_RETURN','CURSE_CAST']),
      signature:Object.freeze(['FLOAT_SIGNATURE','TELEPORT_SIGNATURE','SCREAM_SIGNATURE','DEATH_SIGNATURE'])
    })
  }),
  CENTAUR:Object.freeze({
    aliases:Object.freeze(['CENTAUROID','RIDERLESS_CENTAUR']),
    coverage:Object.freeze({locomotion:8,attacks:5,defense:3,reactions:5,acting:3,deaths:2,skill:3,signature:4}),
    requiredRoles:Object.freeze(['GALLOP','RUN_ATTACK','UPPER_LOWER_BODY_LAYERING']),
    presentationVariation:Object.freeze({weightScale:1.2,strideScale:1.2,torsoLean:1,anticipationPoseScale:1.15,recoilPoseScale:1.05,recoveryPoseScale:1.1,limbPhase:'QUADRUPED_LOWER_HUMANOID_UPPER',visualLimbCount:6,tailFollow:1,wingFollow:0,tentacleFollow:0}),
    roles:Object.freeze({
      locomotion:Object.freeze(['CENTAUR_IDLE','CENTAUR_WALK','CENTAUR_TROT','CENTAUR_GALLOP','CENTAUR_START','CENTAUR_STOP','CENTAUR_TURN_L','CENTAUR_TURN_R']),
      attacks:Object.freeze(['UPPER_BODY_SLASH','UPPER_BODY_THRUST','RUN_ATTACK','REAR_KICK','TURN_SWEEP_ATTACK']),
      defense:Object.freeze(['UPPER_BODY_GUARD','SIDESTEP','REAR_BACKSTEP']),
      reactions:Object.freeze(['UPPER_HIT','LOWER_HIT','STAGGER','KNOCKDOWN','GET_UP']),
      acting:Object.freeze(['HORSE_SHIFT','UPPER_ALERT','THREAT_DISPLAY']),
      deaths:Object.freeze(['CENTAUR_COLLAPSE','CENTAUR_SIDE_DEATH']),
      skill:Object.freeze(['CHARGE_PREPARE','CHARGE_RELEASE','CHARGE_RECOVERY']),
      signature:Object.freeze(['GALLOP_SIGNATURE','RUN_ATTACK_SIGNATURE','TURN_SIGNATURE','DEATH_SIGNATURE'])
    })
  }),
  TENTACLED:Object.freeze({
    aliases:Object.freeze(['TENTACLE_CREATURE','MULTI_APPENDAGE']),
    coverage:Object.freeze({locomotion:6,attacks:6,defense:3,reactions:5,acting:4,deaths:2,skill:4,signature:5}),
    requiredRoles:Object.freeze(['TENTACLE_SEARCH','MULTI_STRIKE','GRAB']),
    presentationVariation:Object.freeze({weightScale:1.1,strideScale:.7,torsoLean:.45,anticipationPoseScale:1.25,recoilPoseScale:1.1,recoveryPoseScale:1.2,limbPhase:'TENTACLE_CASCADE',visualLimbCount:8,tailFollow:.5,wingFollow:0,tentacleFollow:1.7}),
    roles:Object.freeze({
      locomotion:Object.freeze(['TENTACLE_IDLE','BODY_CRAWL','BODY_GLIDE','TURN_BODY','ANCHOR_SHIFT','TENTACLE_DRAG_MOVE']),
      attacks:Object.freeze(['TENTACLE_SWIPE','TENTACLE_STAB','MULTI_STRIKE','GRAB','SLAM_GRAB','RANGED_TENTACLE_STRIKE']),
      defense:Object.freeze(['TENTACLE_SHIELD','RETRACT_EVADE','ANCHOR_BRACE']),
      reactions:Object.freeze(['BODY_HIT','TENTACLE_HIT','TENTACLE_RECOIL','STAGGER','RECOVER']),
      acting:Object.freeze(['TENTACLE_SEARCH','TENTACLE_TASTE_AIR','THREAT_SPREAD','FOCUS_TARGET']),
      deaths:Object.freeze(['TENTACLE_COLLAPSE_DEATH','TENTACLE_WITHER_DEATH']),
      skill:Object.freeze(['MULTI_ATTACK_PREPARE','MULTI_ATTACK_RELEASE','GRAB_SKILL','SKILL_RECOVERY']),
      signature:Object.freeze(['TENTACLE_SEARCH_SIGNATURE','MULTI_STRIKE_SIGNATURE','GRAB_SIGNATURE','BODY_WAVE_SIGNATURE','DEATH_SIGNATURE'])
    })
  }),
  SWARM:Object.freeze({
    aliases:Object.freeze(['OBJECT_SWARM','INSECT_SWARM','MICRO_CREATURE_SWARM']),
    coverage:Object.freeze({locomotion:7,attacks:4,defense:3,reactions:4,acting:3,deaths:2,skill:4,signature:4}),
    requiredRoles:Object.freeze(['EXPAND','CONTRACT','SURROUND','REGROUP']),
    presentationVariation:Object.freeze({weightScale:.25,strideScale:1.4,torsoLean:0,anticipationPoseScale:1,recoilPoseScale:1.25,recoveryPoseScale:.8,limbPhase:'SWARM_PHASE_OFFSET',visualLimbCount:0,tailFollow:0,wingFollow:1,tentacleFollow:0}),
    roles:Object.freeze({
      locomotion:Object.freeze(['SWARM_IDLE','SWARM_DRIFT','SWARM_FAST_MOVE','SWARM_TURN','EXPAND','CONTRACT','REGROUP']),
      attacks:Object.freeze(['SWARM_DIVE','SWARM_SURROUND','SWARM_BURST_ATTACK','SWARM_FOCUS_ATTACK']),
      defense:Object.freeze(['SWARM_SCATTER','SWARM_SPLIT','SWARM_EVADE']),
      reactions:Object.freeze(['SWARM_HIT_SCATTER','SWARM_HOLE_REACTION','SWARM_DISPERSE','REGROUP']),
      acting:Object.freeze(['SWARM_ORBIT','SWARM_ALERT','SWARM_THREAT']),
      deaths:Object.freeze(['SWARM_DISPERSE_DEATH','SWARM_COLLAPSE_DEATH']),
      skill:Object.freeze(['SURROUND','SWARM_CHARGE','SWARM_RELEASE','REGROUP']),
      signature:Object.freeze(['FORMATION_SIGNATURE','SURROUND_SIGNATURE','BURST_SIGNATURE','DEATH_SIGNATURE'])
    })
  })
});

const MONSTER_BODY_PLAN_ALIAS=Object.freeze(Object.fromEntries(
  Object.entries(MONSTER_BODY_PLAN_MOTION_DETAILS).flatMap(([bodyPlan,detail])=>
    [bodyPlan,...detail.aliases].map(alias=>[upper(alias),bodyPlan])
  )
));

export function resolveMonsterBodyPlanMotionDetail(bodyPlan=''){
  const requested=upper(bodyPlan);
  const resolved=MONSTER_BODY_PLAN_ALIAS[requested]||requested;
  return MONSTER_BODY_PLAN_MOTION_DETAILS[resolved]||null;
}

export const COMMON_R15_MONSTER_RETARGET_SOURCES=Object.freeze({
  locomotion:freezeList(['IDLE_RELAXED','WALK','RUN','START','STOP','TURN_90']),
  attacks:freezeList(['LIGHT_ATTACK_1','HEAVY_ATTACK_1','GATHER_SWING']),
  defense:freezeList(['BLOCK_HOLD','DODGE_LEFT','DODGE_RIGHT','PARRY_PERFECT']),
  reactions:freezeList(['HIT_FRONT','HIT_BACK','DOWNED_IDLE','REVIVE_HELP']),
  acting:freezeList(['IDLE_RELAXED','EMOTE_WAVE','TALK_GESTURE']),
  deaths:freezeList(['DEATH_FRONT']),
  skill:freezeList(['CAST_BURST','CHANNEL_LOOP','RANGED_DRAW_SHOT']),
  signature:freezeList([])
});

export function createMonsterCommonActionRetargetPlan({bodyPlan='',archetype='',group='',count=1}={}){
  const requestedBodyPlan=upper(bodyPlan);
  const detail=resolveMonsterBodyPlanMotionDetail(requestedBodyPlan);
  const family=text(group);
  const sources=COMMON_R15_MONSTER_RETARGET_SOURCES[family]||Object.freeze([]);
  if(!detail||!sources.length||family==='signature')return null;
  const canonicalBodyPlan=MONSTER_BODY_PLAN_ALIAS[requestedBodyPlan]||requestedBodyPlan;
  const amount=Math.max(1,Math.floor(Number(count)||1));
  return Object.freeze({
    sourcePack:'roblox-common-motion-v1',
    sourceAtomIds:freezeList(sources),
    sourceProductionVerified:false,
    bodyPlan:canonicalBodyPlan,
    archetype:upper(archetype),
    group:family,
    targetRoleIds:freezeList((detail.roles?.[family]||[]).slice(0,amount)),
    mode:canonicalBodyPlan==='HUMANOID_UNDEAD'?'R15_DIRECT_WHEN_COMPATIBLE_ELSE_RETARGET':'BODY_PLAN_SEMANTIC_RETARGET',
    adaptation:detail.presentationVariation,
    preserve:Object.freeze({
      gameplayMovementAuthority:true,
      damage:true,
      hitbox:true,
      cooldown:true,
      saveProgressionEconomy:true,
      networkAuthority:true,
      authoredContactTiming:true
    }),
    directCrossBodyPlanBinaryReuseForbidden:canonicalBodyPlan!=='HUMANOID_UNDEAD',
    runtimeVerificationRequired:true,
    promotionBlockedUntilRuntimeQa:true,
    productionVerified:false,
    gameplayAuthority:false
  });
}

export function createCreatureMotionSetProfile({
  id='',archetype='',bodyPlan='HUMANOID',rigProfile='HUMANOID',weightClass='STANDARD',
  locomotion=[],attacks=[],defense=[],reactions=[],acting=[],deaths=[],skill=[],signature=[],compatibleStyles=[],
  verificationState='PREPARED_SEMANTIC'
}={}){
  const resolvedBodyPlan=upper(bodyPlan);
  const motionDetailProfile=resolveMonsterBodyPlanMotionDetail(resolvedBodyPlan);
  const groups={
    locomotion:unique(locomotion),attacks:unique(attacks),defense:unique(defense),reactions:unique(reactions),
    acting:unique(acting),deaths:unique(deaths),skill:unique(skill),signature:unique(signature)
  };
  const all=unique(Object.values(groups).flat());
  return Object.freeze({
    id:text(id),
    archetype:upper(archetype),
    bodyPlan:resolvedBodyPlan,
    rigProfile:upper(rigProfile),
    weightClass:upper(weightClass),
    groups:Object.freeze(Object.fromEntries(Object.entries(groups).map(([k,v])=>[k,Object.freeze(v)]))),
    motionIds:Object.freeze(all),
    compatibleStyles:Object.freeze(unique(compatibleStyles).map(upper)),
    motionDetailProfile,
    presentationVariation:motionDetailProfile?.presentationVariation||null,
    commonSemanticRoles:motionDetailProfile?.roles||null,
    verificationState:upper(verificationState),
    productionVerified:upper(verificationState)==='VERIFIED_RUNTIME',
    gameplayAuthority:false
  });
}

export function motionSetToCandidates(profile={},platform='UNITY',styleFamily='STYLIZED_FANTASY'){
  const p=profile.groups?profile:createCreatureMotionSetProfile(profile);
  const rows=[];
  const roleMap={
    locomotion:['TRAVERSAL_ROLE','LOCOMOTION'],
    attacks:['COMBAT_ROLE','ATTACK'],
    defense:['DEFENSE_ROLE','DEFENSE'],
    reactions:['REACTION_ROLE','REACTION'],
    acting:['INTERACTION_ROLE','ACTING'],
    deaths:['REACTION_ROLE','DEATH'],
    skill:['SKILL_ROLE','SKILL'],
    signature:['COMBAT_ROLE','SIGNATURE']
  };
  for(const [group,ids] of Object.entries(p.groups||{})){
    const [field,value]=roleMap[group]||['COMBAT_ROLE',upper(group)];
    for(const id of ids){
      const dnaInput={
        motionId:id,
        bodyPlan:p.bodyPlan,
        rigProfile:p.rigProfile,
        speciesOrArchetype:p.archetype,
        styleFamily,
        weightClass:p.weightClass,
        platformVariant:platform,
        runtimeVerificationState:p.verificationState
      };
      dnaInput[field]=value;
      rows.push(Object.freeze({
        id,
        family:group,
        signature:(p.groups.signature||[]).includes(id),
        dna:createMotionDNA(dnaInput),
        preparedSemanticOnly:p.productionVerified!==true
      }));
    }
  }
  const dedup=new Map(rows.map(row=>[row.id,row]));
  return Object.freeze([...dedup.values()]);
}

export function estimateMotionCombinationSpace({layers={},styleVariants=[],skillPhases=[],reactionVariants=[],pairVariants=[]}={}){
  const counts=[];
  for(const value of Object.values(layers||{})){
    const count=Array.isArray(value)?value.length:(value?1:0);
    if(count>0)counts.push(count);
  }
  if((styleVariants||[]).length)counts.push(styleVariants.length);
  if((skillPhases||[]).length)counts.push(skillPhases.length);
  if((reactionVariants||[]).length)counts.push(reactionVariants.length);
  if((pairVariants||[]).length)counts.push(pairVariants.length);
  const theoretical=counts.length?counts.reduce((a,b)=>a*b,1):0;
  return Object.freeze({
    theoreticalCombinationCount:theoretical,
    dimensionCounts:Object.freeze(counts),
    artificialCapApplied:false,
    note:'THEORETICAL_SPACE_ONLY_REAL_RUNTIME_SELECTION_STILL_REQUIRES_COMPATIBILITY_CONTEXT_AND_QA'
  });
}


export const DEFAULT_MOTION_COVERAGE_MINIMUMS=Object.freeze({
  locomotion:5,
  attacks:3,
  defense:2,
  reactions:4,
  acting:2,
  deaths:2,
  skill:2,
  signature:3
});

export const BODY_PLAN_MOTION_COVERAGE=Object.freeze(Object.fromEntries(
  Object.entries(MONSTER_BODY_PLAN_MOTION_DETAILS).map(([bodyPlan,detail])=>[
    bodyPlan,
    Object.freeze({...detail.coverage,requiredRoles:detail.requiredRoles})
  ])
));

const SEMANTIC_GAP_ROLE_TEMPLATES=Object.freeze({
  locomotion:Object.freeze(['IDLE','WALK','RUN','START','STOP','TURN_L','TURN_R','STRAFE_L','STRAFE_R','BACKSTEP','DASH']),
  attacks:Object.freeze(['LIGHT_ATTACK_A','LIGHT_ATTACK_B','HEAVY_ATTACK_A','GAP_CLOSER','AOE_ATTACK','AIR_ATTACK','SIGNATURE_ATTACK']),
  defense:Object.freeze(['GUARD','DODGE_L','DODGE_R','PARRY_OR_DEFLECT','COUNTER','REVERSAL']),
  reactions:Object.freeze(['LIGHT_HIT','HEAVY_HIT','HIT_LEFT','HIT_RIGHT','KNOCKBACK','KNOCKDOWN','GET_UP','WALL_HIT']),
  acting:Object.freeze(['BREATH_IDLE','ALERT','THREAT_DISPLAY','TAUNT','SEARCH','ENRAGE']),
  deaths:Object.freeze(['DEATH_FRONT','DEATH_BACK','DEATH_SIDE','HEAVY_DEATH','SIGNATURE_DEATH']),
  skill:Object.freeze(['SKILL_PREPARE','SKILL_RELEASE','SKILL_RECOVERY','BUFF_OR_ENRAGE','PROJECTILE_OR_AOE','ULTIMATE']),
  signature:Object.freeze(['IDLE_SIGNATURE','LOCOMOTION_SIGNATURE','ATTACK_SIGNATURE','HIT_SIGNATURE','DEATH_SIGNATURE','SPECIAL_BODY_PART_SIGNATURE'])
});

function bodyPlanSemanticRoles(bodyPlan='',group=''){
  const key=text(group);
  const detail=resolveMonsterBodyPlanMotionDetail(bodyPlan);
  return detail?.roles?.[key]||SEMANTIC_GAP_ROLE_TEMPLATES[key]||Object.freeze([]);
}

export function resolveMotionCoverageRequirements(profile={},overrides={}){
  const bodyPlan=upper(profile.bodyPlan||profile.BODY_PLAN);
  const detail=resolveMonsterBodyPlanMotionDetail(bodyPlan);
  const canonicalBodyPlan=detail?(MONSTER_BODY_PLAN_ALIAS[bodyPlan]||bodyPlan):bodyPlan;
  const specific=BODY_PLAN_MOTION_COVERAGE[canonicalBodyPlan]||{};
  const merged={...DEFAULT_MOTION_COVERAGE_MINIMUMS,...specific,...overrides};
  const requiredRoles=unique([...(specific.requiredRoles||[]),...(overrides.requiredRoles||[])]);
  delete merged.requiredRoles;
  return Object.freeze({
    bodyPlan,
    minimums:Object.freeze(merged),
    requiredRoles:Object.freeze(requiredRoles)
  });
}

export function auditMotionCoverage(profile={},requirements={}){
  const p=profile.groups?profile:createCreatureMotionSetProfile(profile);
  const resolved=resolveMotionCoverageRequirements(p,requirements);
  const groups={};
  const gaps=[];
  for(const [group,minimum] of Object.entries(resolved.minimums)){
    if(typeof minimum!=='number')continue;
    const current=(p.groups?.[group]||[]).length;
    const missing=Math.max(0,minimum-current);
    groups[group]=Object.freeze({current,minimum,missing,complete:missing===0});
    if(missing>0)gaps.push(Object.freeze({group,current,minimum,missing}));
  }
  const normalizedMotions=(p.motionIds||[]).map(upper);
  const roleGaps=resolved.requiredRoles.filter(role=>{
    const tokens=upper(role).split('_OR_').filter(Boolean);
    return !normalizedMotions.some(id=>tokens.some(token=>id.includes(token.replace('_EQUIVALENT',''))));
  });
  return Object.freeze({
    profileId:p.id,
    archetype:p.archetype,
    bodyPlan:p.bodyPlan,
    groups:Object.freeze(groups),
    gaps:Object.freeze(gaps),
    requiredRoleGaps:Object.freeze(roleGaps),
    complete:gaps.length===0&&roleGaps.length===0,
    verifiedComplete:gaps.length===0&&roleGaps.length===0&&p.productionVerified===true,
    productionVerified:p.productionVerified===true
  });
}

export function motionSemanticFingerprint(input={}){
  const dna=input.dna||input;
  const fields=[
    upper(dna.BODY_PLAN||dna.bodyPlan),
    upper(dna.RIG_PROFILE||dna.rigProfile),
    upper(dna.COMBAT_ROLE||dna.combatRole||dna.SKILL_ROLE||dna.skillRole||dna.REACTION_ROLE||dna.reactionRole||dna.role),
    upper(dna.WEAPON_FAMILY||dna.weaponFamily),
    upper(dna.STANCE||dna.stance),
    upper(dna.STYLE_FAMILY||dna.styleFamily),
    upper(dna.CONTACT_LIMB||dna.contactLimb),
    upper(dna.TRAVEL_VECTOR||dna.travelVector)
  ];
  return fields.join('|');
}

export function findNearDuplicateMotionCandidates({candidate={},library=[]}={}){
  const fingerprint=motionSemanticFingerprint(candidate);
  return Object.freeze((library||[])
    .map(row=>Object.freeze({id:text(row.id||row.dna?.MOTION_ID),fingerprint:motionSemanticFingerprint(row),verified:(row.dna?.RUNTIME_VERIFICATION_STATE||row.RUNTIME_VERIFICATION_STATE)==='VERIFIED_RUNTIME'}))
    .filter(row=>row.id&&row.fingerprint===fingerprint)
    .sort((a,b)=>Number(b.verified)-Number(a.verified)||a.id.localeCompare(b.id)));
}

function donorCompatibilityScore(target={},donor={},group=''){
  const t=target.groups?target:createCreatureMotionSetProfile(target);
  const d=donor.groups?donor:createCreatureMotionSetProfile(donor);
  if(text(group)==='signature'&&t.archetype!==d.archetype)return -Infinity;
  // 같은 체형 이름만으로 다른 관절 구조의 모션을 직접 재사용하지 않는다.
  if(t.bodyPlan!==d.bodyPlan||!t.rigProfile||t.rigProfile!==d.rigProfile)return -Infinity;
  let score=40;
  if(t.rigProfile===d.rigProfile)score+=25;
  if(t.archetype===d.archetype)score+=30;
  if(t.weightClass===d.weightClass)score+=10;
  if((t.compatibleStyles||[]).some(style=>(d.compatibleStyles||[]).includes(style)))score+=10;
  if(d.productionVerified===true)score+=50;
  return score;
}

export function findCompatibleMotionDonors({targetProfile={},librarySets=[],group='locomotion'}={}){
  const target=targetProfile.groups?targetProfile:createCreatureMotionSetProfile(targetProfile);
  return Object.freeze((librarySets||[])
    .map(row=>row.groups?row:createCreatureMotionSetProfile(row))
    .filter(row=>row.id&&row.id!==target.id&&(row.groups?.[group]||[]).length>0)
    .map(row=>Object.freeze({
      id:row.id,
      archetype:row.archetype,
      bodyPlan:row.bodyPlan,
      rigProfile:row.rigProfile,
      group:text(group),
      motionIds:Object.freeze(unique(row.groups?.[group]||[]).filter(id=>!(target.motionIds||[]).some(used=>upper(used)===upper(id)))),
      productionVerified:row.productionVerified===true,
      score:donorCompatibilityScore(target,row,group)
    }))
    .filter(row=>Number.isFinite(row.score)&&row.motionIds.length>0)
    .sort((a,b)=>b.score-a.score||a.id.localeCompare(b.id)));
}

export function scoreMotionGapPriority({gap={},usage={}}={}){
  let score=0;
  if(usage.brokenOrMissingRuntimeMotion===true)score+=50;
  if(usage.activeGameConsumer===true)score+=40;
  if(usage.heroOrBoss===true)score+=30;
  score+=Math.min(25,Math.max(0,Number(usage.gameConsumerCount)||0)*5);
  if(usage.playerVisibleFrequencyHigh===true)score+=20;
  if(usage.combatCritical===true||['attacks','defense','reactions','signature'].includes(text(gap.group)))score+=20;
  if(usage.mobileReadabilityDefect===true)score+=15;
  if(usage.externalSourceReady===true)score+=10;
  score+=Math.min(20,Math.max(0,Number(gap.missing)||0)*4);
  return score;
}

function semanticSeedIds(profile={},group='',count=0){
  const p=profile.groups?profile:createCreatureMotionSetProfile(profile);
  const roles=bodyPlanSemanticRoles(p.bodyPlan,group);
  const existing=new Set((p.groups?.[group]||[]).map(upper));
  const prefix=upper(p.archetype||p.id||'CREATURE').replace(/[^A-Z0-9]+/g,'_');
  const result=[];
  for(const role of roles){
    if(result.length>=count)break;
    if(![...existing].some(id=>id.includes(upper(role))))result.push(prefix+'_'+upper(role));
  }
  let n=1;
  while(result.length<count){
    const id=prefix+'_'+upper(group)+'_AUTO_'+String(n).padStart(2,'0');
    if(!existing.has(id))result.push(id);
    n+=1;
  }
  return Object.freeze(result.slice(0,count));
}

export function buildAutomaticMotionGapFillPlan({
  profile={},
  librarySets=[],
  externalSources=[],
  usage={},
  requirements={},
  platform='SHARED'
}={}){
  const target=profile.groups?profile:createCreatureMotionSetProfile(profile);
  const audit=auditMotionCoverage(target,requirements);
  const externalMotionSources=(externalSources||[]).filter(row=>upper(row.category)==='MOTION'
    &&upper(row.status)==='LICENSE_VERIFIED_EXTERNAL_CANDIDATE'
    &&/^(?:CC0(?:-1\.0)?|CC0 1\.0 UNIVERSAL)$/.test(upper(row.license))
    &&row.gameUseForbidden!==true&&row.securityBlocked!==true&&row.quarantined!==true
    &&row.practiceOnly!==true&&row.automaticAcquisitionWhenSelected!==false
    &&row.commercialUseAllowed!==false&&row.derivativesAllowed!==false
    &&(!row.bodyPlan||upper(row.bodyPlan)===target.bodyPlan)
    &&(!row.rigProfile||upper(row.rigProfile)===target.rigProfile)
    &&(upper(platform)==='SHARED'||!Array.isArray(row.platformTargets)||row.platformTargets.map(upper).includes(upper(platform))));
  const actions=[];
  for(const gap of audit.gaps){
    const donors=findCompatibleMotionDonors({targetProfile:target,librarySets,group:gap.group});
    const verifiedDonor=donors.find(row=>row.productionVerified===true);
    const preparedDonor=donors.find(row=>row.productionVerified!==true);
    const commonRetarget=upper(platform)==='ROBLOX'?createMonsterCommonActionRetargetPlan({
      bodyPlan:target.bodyPlan,archetype:target.archetype,group:gap.group,count:gap.missing
    }):null;
    const priority=scoreMotionGapPriority({gap,usage});
    let route='PREPARE_SEMANTIC_MOTION_SEED';
    let sourceId=null;
    if(verifiedDonor){
      route=verifiedDonor.archetype===target.archetype?'REUSE_VERIFIED_SAME_ARCHETYPE_MOTION':'REUSE_VERIFIED_COMPATIBLE_BODY_PLAN_MOTION';
      sourceId=verifiedDonor.id;
    }else if(externalMotionSources.length){
      route='ACQUIRE_LICENSE_VERIFIED_EXTERNAL_MOTION';
      sourceId=text(externalMotionSources[0].id);
    }else if(preparedDonor){
      route='REFERENCE_COMPATIBLE_PREPARED_SEMANTIC_DONOR';
      sourceId=preparedDonor.id;
    }else if(commonRetarget){
      route='RETARGET_COMPANY_COMMON_R15_MOTION';
      sourceId=commonRetarget.sourcePack;
    }
    actions.push(Object.freeze({
      group:gap.group,
      missing:gap.missing,
      priority,
      route,
      sourceId,
      commonRetarget,
      sourceMotionIds:Object.freeze((verifiedDonor||(!externalMotionSources.length?preparedDonor:null))?.motionIds?.slice(0,gap.missing)||[]),
      semanticSeeds:semanticSeedIds(target,gap.group,gap.missing),
      // 기존 원본의 검증은 새 게임/배우의 실제 클립 바인딩 검증을 대신하지 않는다.
      verifiedFill:false,
      promotionBlockedUntilRuntimeQa:true
    }));
  }
  for(const role of audit.requiredRoleGaps){
    actions.push(Object.freeze({
      group:'requiredRole',
      requiredRole:role,
      missing:1,
      priority:scoreMotionGapPriority({gap:{group:'signature',missing:1},usage})+10,
      route:externalMotionSources.length?'ACQUIRE_LICENSE_VERIFIED_EXTERNAL_MOTION':'PREPARE_SEMANTIC_MOTION_SEED',
      sourceId:externalMotionSources.length?text(externalMotionSources[0].id):null,
      semanticSeeds:Object.freeze([upper(target.archetype||target.id||'CREATURE')+'_'+upper(role).replace(/_OR_EQUIVALENT/g,'')]),
      verifiedFill:false,
      promotionBlockedUntilRuntimeQa:true
    }));
  }
  actions.sort((a,b)=>b.priority-a.priority||a.group.localeCompare(b.group));
  return Object.freeze({
    targetId:target.id,
    archetype:target.archetype,
    audit,
    actions:Object.freeze(actions),
    externalMotionSourceIds:Object.freeze(externalMotionSources.map(row=>text(row.id)).filter(Boolean)),
    semanticPreparationCanClosePlanningGap:true,
    semanticPreparationCannotCreateVerifiedCoverage:true,
    runtimeVerificationRequired:true,
    gameplayAuthority:false
  });
}

export function applySemanticGapPreparation({profile={},gapPlan={}}={}){
  const p=profile.groups?profile:createCreatureMotionSetProfile(profile);
  const groups=Object.fromEntries(Object.entries(p.groups||{}).map(([k,v])=>[k,[...v]]));
  const added=[];
  for(const action of gapPlan.actions||[]){
    if(!action.semanticSeeds?.length||action.group==='requiredRole')continue;
    if(!groups[action.group])groups[action.group]=[];
    for(const id of action.semanticSeeds){
      if(!groups[action.group].includes(id)){
        groups[action.group].push(id);
        added.push(id);
      }
    }
  }
  return Object.freeze({
    profile:createCreatureMotionSetProfile({
      id:p.id,archetype:p.archetype,bodyPlan:p.bodyPlan,rigProfile:p.rigProfile,weightClass:p.weightClass,
      ...groups,compatibleStyles:p.compatibleStyles,verificationState:'PREPARED_SEMANTIC'
    }),
    added:Object.freeze(added),
    productionVerified:false,
    state:'PREPARED_SEMANTIC',
    runtimeVerificationRequired:true
  });
}


// 실제 시간/좌표 표본에서 연속성 문제를 계산한다. 미적 품질·게임 판정 검증은 별도다.
export function auditMotionContinuityTrace({sourceHash='',expectedSourceHash='',clipId='',durationSeconds,characterHeightMeters,frames=[],limits={},requiredDetailChannels={},loop=false}={}){
  const thresholds={maxSampleGapSeconds:1/15,maxRootAcceleration:80,maxRootJerk:5000,maxJointSpeed:12,maxJointAcceleration:80,maxJointJerk:5000,maxLoopJointPosition:.005,maxLoopJointVelocity:.15,maxYawSpeed:20,maxPlantedDrift:.015,maxStaticBalanceOutsideNormalized:.06,
    maxAttachmentOffset:.02,maxPenetrationDepth:.005,maxGazeErrorRadians:.26,maxGazeAngularSpeed:20,maxExpressionRate:12,...limits};
  const issues=[],violations=[],metrics={maxRootAcceleration:0,maxRootJerk:0,maxJointSpeed:0,maxJointAcceleration:0,maxJointJerk:0,maxYawSpeed:0,maxPlantedDrift:0,...(loop===true?{maxLoopJointPosition:0,maxLoopJointVelocity:0}:{})};
  const finite=value=>typeof value==='number'&&Number.isFinite(value);
  const vec=value=>Array.isArray(value)&&value.length===3&&value.every(finite);
  const record=value=>value!==null&&typeof value==='object'&&!Array.isArray(value);
  const direction=value=>vec(value)&&Number.isFinite(Math.hypot(...value))&&Math.hypot(...value)>0;
  const distance=(a,b)=>Math.hypot(...a.map((value,index)=>value-b[index]));
  const angle=(a,b)=>Math.acos(Math.max(-1,Math.min(1,a.reduce((sum,value,index)=>sum+value/Math.hypot(...a)*(b[index]/Math.hypot(...b)),0))));
  if(!text(sourceHash)||sourceHash!==expectedSourceHash)issues.push('CURRENT_SOURCE_HASH_REQUIRED');
  if(!text(clipId))issues.push('CLIP_ID_REQUIRED');
  if(typeof loop!=='boolean')issues.push('LOOP_CONTRACT_BOOLEAN_REQUIRED');
  if(!finite(durationSeconds)||durationSeconds<=0||!finite(characterHeightMeters)||characterHeightMeters<=0)issues.push('DURATION_AND_BODY_SCALE_REQUIRED');
  if(Object.values(thresholds).some(value=>!finite(value)||value<=0))issues.push('POSITIVE_FINITE_LIMITS_REQUIRED');
  if(!Array.isArray(frames)||frames.length<3)issues.push('CONTINUOUS_FRAME_SAMPLES_REQUIRED');
  const samples=Array.isArray(frames)?frames:[];
  const jointKeys=Object.keys(samples[0]?.jointPositions||{}),contactKeys=Object.keys(samples[0]?.contacts||{});
  const groups=['attachments','penetrations','gaze','expressions','supportedContacts'];
  const declared=record(requiredDetailChannels)?requiredDetailChannels:{};
  if(!record(requiredDetailChannels)||Object.entries(declared).some(([group,keys])=>group==='staticBalance'?typeof keys!=='boolean':!groups.includes(group)||!Array.isArray(keys)||keys.some(key=>typeof key!=='string'||!key.trim())||new Set(keys).size!==keys.length))issues.push('INVALID_DETAIL_CHANNEL_REQUIREMENTS');
  const staticBalanceMeasured=declared.staticBalance===true||samples.some(frame=>frame&&Object.hasOwn(frame,'balance'));
  const staticBalanceSampleCount=samples.filter(frame=>frame?.balance?.mode==='STATIC_SUPPORT').length;
  if(staticBalanceMeasured)metrics.maxStaticBalanceOutsideNormalized=0;
  const channels=Object.fromEntries(groups.map(group=>[group,[...new Set([
    ...(Array.isArray(declared[group])?declared[group]:[]),
    ...(group==='supportedContacts'?contactKeys.filter(key=>samples[0].contacts[key]?.supportId!==undefined||samples[0].contacts[key]?.supportLocalPosition!==undefined):Object.keys(samples[0]?.[group]||{}))
  ])]]));
  if(channels.attachments.length)metrics.maxAttachmentOffset=0;
  if(channels.penetrations.length)metrics.maxPenetrationDepth=0;
  if(channels.gaze.length){metrics.maxGazeErrorRadians=0;metrics.maxGazeAngularSpeed=0;}
  if(channels.expressions.length)metrics.maxExpressionRate=0;
  if(!jointKeys.length||!contactKeys.length)issues.push('TRACKED_JOINTS_AND_CONTACTS_REQUIRED');
  for(let index=0;index<samples.length;index++){
    const frame=samples[index];
    if(!frame||!finite(frame.timeSeconds)||!vec(frame.rootPosition)||!finite(frame.rootYawRadians)||!record(frame.jointPositions)||!record(frame.contacts)
      ||jointKeys.some(key=>!vec(frame.jointPositions?.[key]))||Object.keys(frame.jointPositions||{}).length!==jointKeys.length
      ||contactKeys.some(key=>typeof frame.contacts?.[key]?.planted!=='boolean'||!vec(frame.contacts?.[key]?.worldPosition))||Object.keys(frame.contacts||{}).length!==contactKeys.length){issues.push('INVALID_FRAME:'+index);continue;}
    if(staticBalanceMeasured&&(!record(frame.balance)||!vec(frame.balance?.centerOfMassWorldPosition)||!['STATIC_SUPPORT','DYNAMIC'].includes(frame.balance?.mode)))
      issues.push('INVALID_BALANCE_SAMPLE:'+index);
    if(staticBalanceMeasured&&frame.balance?.mode==='STATIC_SUPPORT'&&!contactKeys.some(key=>frame.contacts?.[key]?.planted===true))
      issues.push('STATIC_BALANCE_SUPPORT_REQUIRED:'+index);
    if(frame.timeSeconds<0||frame.timeSeconds>durationSeconds)issues.push('FRAME_OUTSIDE_CLIP:'+index);
    if(index&&(frame.timeSeconds<=samples[index-1]?.timeSeconds||frame.timeSeconds-samples[index-1]?.timeSeconds>thresholds.maxSampleGapSeconds+1e-9))issues.push('FRAME_GAP_OR_ORDER:'+index);
    for(const group of groups.filter(group=>group!=='supportedContacts')){
      const values=frame[group]??{};
      if(!record(values)||Object.keys(values).length!==channels[group].length||channels[group].some(key=>!Object.hasOwn(values,key)))issues.push('DETAIL_CHANNEL_SET_MISMATCH:'+group+':'+index);
      for(const key of channels[group]){
        const value=values[key];
        const valid=group==='attachments'?typeof value?.active==='boolean'&&vec(value.effectorWorldPosition)&&vec(value.targetWorldPosition)
          :group==='penetrations'?finite(value?.depthMeters)&&value.depthMeters>=0
          :group==='gaze'?typeof value?.tracking==='boolean'&&direction(value.forwardWorld)&&direction(value.targetDirectionWorld)
          :finite(value)&&value>=0&&value<=1;
        if(!valid)issues.push('INVALID_DETAIL_SAMPLE:'+group+':'+key+':'+index);
      }
    }
    for(const key of contactKeys){
      const contact=frame.contacts[key],supported=channels.supportedContacts.includes(key);
      if(supported?typeof contact.supportId!=='string'||!contact.supportId.trim()||!vec(contact.supportLocalPosition):contact.supportId!==undefined||contact.supportLocalPosition!==undefined)issues.push('INVALID_SUPPORT_SAMPLE:'+key+':'+index);
      const previous=samples[index-1]?.contacts?.[key];
      if(supported&&contact.planted&&previous?.planted&&contact.supportId!==previous.supportId)issues.push('PLANTED_SUPPORT_CHANGED:'+key+':'+index);
    }
  }
  if(channels.supportedContacts.some(key=>!contactKeys.includes(key)))issues.push('REQUIRED_SUPPORT_CONTACT_MISSING');
  if(samples[0]?.timeSeconds!==0||!finite(samples.at(-1)?.timeSeconds)||Math.abs(samples.at(-1).timeSeconds-durationSeconds)>1e-6)issues.push('FULL_CLIP_BOUNDARIES_REQUIRED');
  if(issues.length)return Object.freeze({verdict:'UNVERIFIED',sourceHash:text(sourceHash),clipId:text(clipId),issues:freezeList(issues),violations:freezeList([]),metrics:null,blocksVerifiedPromotion:true,runtimeVerified:false});
  const anchors=new Map(),openViolations=new Map(),jointVelocities=new Map(),jointAccelerations=new Map();
  let previousVelocity=null,previousRootAcceleration=null,previousDt=null;
  const report=(kind,index,value,limit,region,startIndex=Math.max(0,index-1))=>{
    metrics[kind]=Math.max(metrics[kind],value);
    const key=kind+':'+region,open=openViolations.get(key);
    if(value<=limit){openViolations.delete(key);return;}
    if(open&&open.frameRange[1]===index-1){
      open.frameRange[1]=index;open.normalizedTimeRange[1]=samples[index].timeSeconds/durationSeconds;
      if(value>open.value){open.value=value;open.peakFrame=index;}
    }else{
      const finding={kind,region,value,limit,peakFrame:index,frameRange:[startIndex,index],normalizedTimeRange:[samples[startIndex].timeSeconds/durationSeconds,samples[index].timeSeconds/durationSeconds]};
      violations.push(finding);openViolations.set(key,finding);
    }
  };
  // 발판 이동·회전을 제거한 동일 지지물의 로컬 좌표를 계측 측에서 미터로 기록한다.
  const contactPosition=(frame,key)=>channels.supportedContacts.includes(key)?frame.contacts[key].supportLocalPosition:frame.contacts[key].worldPosition;
  // Cascadeur AutoPhysics와 ICCV 2025 Morph의 접지·균형 원리를 실제 측정값의 기하 검사로 응용한다.
  // 정적 지지 상태에만 적용한다. 동적 도약/달리기는 모션 물리 엔진이 따로 검증한다.
  const outsideSupportDistance=(center,contactPoints)=>{
    const projected=contactPoints.map(point=>[point[0],point[2]]);
    const cross=(o,a,b)=>(a[0]-o[0])*(b[1]-o[1])-(a[1]-o[1])*(b[0]-o[0]);
    const points=[...new Map(projected.map(point=>[point.join(','),point])).values()]
      .sort((a,b)=>a[0]-b[0]||a[1]-b[1]);
    if(!points.length)return Infinity;
    const lower=[],upper=[];
    for(const point of points){while(lower.length>=2&&cross(lower.at(-2),lower.at(-1),point)<=0)lower.pop();lower.push(point);}
    for(const point of [...points].reverse()){while(upper.length>=2&&cross(upper.at(-2),upper.at(-1),point)<=0)upper.pop();upper.push(point);}
    const hull=points.length===1?points:lower.slice(0,-1).concat(upper.slice(0,-1));
    const position=[center[0],center[2]];
    if(hull.length>=3&&hull.every((point,index)=>cross(point,hull[(index+1)%hull.length],position)>=-1e-9))return 0;
    const segmentDistance=(a,b)=>{
      const dx=b[0]-a[0],dy=b[1]-a[1],lengthSquared=dx*dx+dy*dy;
      const t=lengthSquared>0?Math.max(0,Math.min(1,((position[0]-a[0])*dx+(position[1]-a[1])*dy)/lengthSquared)):0;
      return Math.hypot(position[0]-a[0]-t*dx,position[1]-a[1]-t*dy);
    };
    return Math.min(...hull.map((point,index)=>segmentDistance(point,hull[(index+1)%hull.length])));
  };
  for(const key of contactKeys)if(samples[0].contacts[key].planted)anchors.set(key,contactPosition(samples[0],key));
  for(let index=0;index<samples.length;index++){
    const frame=samples[index],previous=samples[index-1];
    if(staticBalanceMeasured&&frame.balance.mode==='STATIC_SUPPORT'){
      const supports=contactKeys.filter(key=>frame.contacts[key].planted).map(key=>frame.contacts[key].worldPosition);
      const outside=outsideSupportDistance(frame.balance.centerOfMassWorldPosition,supports)/characterHeightMeters;
      report('maxStaticBalanceOutsideNormalized',index,outside,thresholds.maxStaticBalanceOutsideNormalized,'CENTER_OF_MASS',index);
    }
    for(const key of channels.attachments){
      const value=frame.attachments[key];
      report('maxAttachmentOffset',index,value.active?distance(value.effectorWorldPosition,value.targetWorldPosition)/characterHeightMeters:0,thresholds.maxAttachmentOffset,key,index);
    }
    for(const key of channels.penetrations)report('maxPenetrationDepth',index,frame.penetrations[key].depthMeters/characterHeightMeters,thresholds.maxPenetrationDepth,key,index);
    for(const key of channels.gaze){
      const value=frame.gaze[key],before=previous?.gaze[key];
      report('maxGazeErrorRadians',index,value.tracking?angle(value.forwardWorld,value.targetDirectionWorld):0,thresholds.maxGazeErrorRadians,key,index);
      if(previous)report('maxGazeAngularSpeed',index,value.tracking&&before.tracking?angle(value.forwardWorld,before.forwardWorld)/(frame.timeSeconds-previous.timeSeconds):0,thresholds.maxGazeAngularSpeed,key);
    }
    if(previous)for(const key of channels.expressions)report('maxExpressionRate',index,Math.abs(frame.expressions[key]-previous.expressions[key])/(frame.timeSeconds-previous.timeSeconds),thresholds.maxExpressionRate,key);
  }
  for(let index=1;index<samples.length;index++){
    const before=samples[index-1],after=samples[index],dt=after.timeSeconds-before.timeSeconds;
    const velocity=after.rootPosition.map((value,axis)=>(value-before.rootPosition[axis])/dt/characterHeightMeters);
    if(previousVelocity){
      const accelDt=(dt+previousDt)/2,acceleration=velocity.map((v,i)=>(v-previousVelocity[i])/accelDt);
      report('maxRootAcceleration',index,Math.hypot(...acceleration),thresholds.maxRootAcceleration,'ROOT');
      if(previousRootAcceleration)report('maxRootJerk',index,distance(acceleration,previousRootAcceleration)/accelDt,thresholds.maxRootJerk,'ROOT',Math.max(0,index-3));
      previousRootAcceleration=acceleration;
    }
    previousVelocity=velocity;
    const yawDelta=after.rootYawRadians-before.rootYawRadians;
    report('maxYawSpeed',index,Math.abs(Math.atan2(Math.sin(yawDelta),Math.cos(yawDelta)))/dt,thresholds.maxYawSpeed,'ROOT_YAW');
    for(const key of jointKeys){
      const jointVelocity=after.jointPositions[key].map((value,axis)=>(value-before.jointPositions[key][axis])/dt/characterHeightMeters);
      report('maxJointSpeed',index,Math.hypot(...jointVelocity),thresholds.maxJointSpeed,key);
      if(jointVelocities.has(key)){
        const accelDt=(dt+previousDt)/2,acceleration=jointVelocity.map((v,i)=>(v-jointVelocities.get(key)[i])/accelDt);
        report('maxJointAcceleration',index,Math.hypot(...acceleration),thresholds.maxJointAcceleration,key,Math.max(0,index-2));
        if(jointAccelerations.has(key))report('maxJointJerk',index,distance(acceleration,jointAccelerations.get(key))/accelDt,thresholds.maxJointJerk,key,Math.max(0,index-3));
        jointAccelerations.set(key,acceleration);
      }
      jointVelocities.set(key,jointVelocity);
    }
    previousDt=dt;
    for(const key of contactKeys){
      const contact=after.contacts[key];
      if(!contact.planted){anchors.delete(key);openViolations.delete('maxPlantedDrift:'+key);continue;}
      if(!anchors.has(key))anchors.set(key,contactPosition(after,key));
      report('maxPlantedDrift',index,distance(contactPosition(after,key),anchors.get(key))/characterHeightMeters,thresholds.maxPlantedDrift,key);
    }
  }
  if(loop){
    const last=samples.length-1,first=samples[0],end=samples[last];
    // 루트의 전진 거리는 보존하고, 루트 로컬 관절의 닫힘과 속도만 비교한다.
    const boundaryVelocity=(key,endIndex,neighbor,other)=>{
      const t1=samples[neighbor].timeSeconds-samples[endIndex].timeSeconds,t2=samples[other].timeSeconds-samples[endIndex].timeSeconds;
      return samples[endIndex].jointPositions[key].map((value,axis)=>(-(t1+t2)/(t1*t2)*value+t2/(t1*(t2-t1))*samples[neighbor].jointPositions[key][axis]-t1/(t2*(t2-t1))*samples[other].jointPositions[key][axis])/characterHeightMeters);
    };
    for(const key of jointKeys){
      report('maxLoopJointPosition',last,distance(first.jointPositions[key],end.jointPositions[key])/characterHeightMeters,thresholds.maxLoopJointPosition,key,0);
      report('maxLoopJointVelocity',last,distance(boundaryVelocity(key,0,1,2),boundaryVelocity(key,last,last-1,last-2)),thresholds.maxLoopJointVelocity,key,0);
    }
    for(const key of contactKeys)if(first.contacts[key].planted!==end.contacts[key].planted)violations.push({kind:'LOOP_CONTACT_STATE_MISMATCH',region:key,frameRange:[0,last],normalizedTimeRange:[0,1],peakFrame:last});
  }
  return Object.freeze({verdict:violations.length?'FAIL':'PASS',sourceHash,clipId,issues:freezeList([]),metrics:Object.freeze(metrics),violations:freezeList(violations),thresholds:Object.freeze(thresholds),
    frameCount:samples.length,coordinateContract:'ROOT_AND_CONTACT_WORLD_METERS_JOINTS_ROOT_LOCAL_METERS_YAW_RADIANS',
    detailCoordinateContract:'ATTACHMENTS_WORLD_METERS_PENETRATION_METERS_GAZE_WORLD_DIRECTIONS_EXPRESSION_WEIGHTS_0_TO_1_SUPPORT_LOCAL_METERS',
    measurementCoverage:Object.freeze({channels,requiredDetailChannels:declared,unmeasuredGroups:groups.filter(group=>!channels[group].length),staticBalanceMeasured,staticBalanceSampleCount,staticBalanceAlgorithm:staticBalanceMeasured?'CONVEX_SUPPORT_POLYGON_CENTER_OF_MASS_DISTANCE':null,jointAccelerationMeasured:true,jointJerkMeasured:true,rootJerkMeasured:true,loopBoundaryMeasured:loop}),
    blocksVerifiedPromotion:violations.length>0,traceChecksOnly:true,runtimeVerified:false});
}

export function evaluateMotionTransition({
  from={},
  to={},
  metrics={},
  continuityTrace=null,
  blendDurationSeconds=null,
  proposeSmoothing=true
}={}){
  const required=['poseDiscontinuity','rootVelocityDelta','angularVelocityDelta','footContactBreak','handContactBreak','contactMarkerOffset','blendDurationPenalty','silhouettePop'];
  const missing=required.filter(key=>typeof metrics[key]!=='number'||!Number.isFinite(metrics[key])||metrics[key]<0||metrics[key]>100);
  const pose=Math.max(0,100-Number(metrics.poseDiscontinuity||0));
  const root=Math.max(0,100-Number(metrics.rootVelocityDelta||0));
  const angular=Math.max(0,100-Number(metrics.angularVelocityDelta||0));
  const foot=Math.max(0,100-Number(metrics.footContactBreak||0));
  const hand=Math.max(0,100-Number(metrics.handContactBreak||0));
  const marker=Math.max(0,100-Number(metrics.contactMarkerOffset||0));
  const blend=Math.max(0,100-Number(metrics.blendDurationPenalty||0));
  const silhouette=Math.max(0,100-Number(metrics.silhouettePop||0));
  const hardFailures=[];
  if(metrics.teleportPop===true)hardFailures.push('TELEPORT_POP');
  if(metrics.doubleRootAuthority===true)hardFailures.push('DOUBLE_ROOT_AUTHORITY');
  if(Number(metrics.footContactBreak||0)>=80)hardFailures.push('FOOT_CONTACT_SNAP');
  if(metrics.pairAlignmentBreak===true)hardFailures.push('PAIR_ALIGNMENT_BREAK');
  if(metrics.gameplayEventDesync===true)hardFailures.push('GAMEPLAY_EVENT_DESYNC');
  // 동일 모션 디렉터의 연속 프레임 실측 검사에 전환 구간을 연결한다.
  const continuity=continuityTrace===null?null:auditMotionContinuityTrace(continuityTrace);
  const blendSpecified=blendDurationSeconds!==null;
  const blendMeasured=blendSpecified&&typeof blendDurationSeconds==='number'&&Number.isFinite(blendDurationSeconds)&&blendDurationSeconds>0;
  const minBlendSeconds=.08;
  if(continuity?.verdict==='FAIL')hardFailures.push('MEASURED_TRANSITION_DISCONTINUITY');
  if(blendMeasured&&blendDurationSeconds<minBlendSeconds&&continuity?.verdict==='FAIL')hardFailures.push('SHORT_BLEND_WITH_MEASURED_POP');
  const shortBlendReview=blendMeasured&&blendDurationSeconds<minBlendSeconds;
  // 원본 타이밍·이벤트·루트 이동은 건드리지 않는다. 시각 관절 키만 제한적으로 재배치한 후보를 반환한다.
  const corrections=[];
  let correctionTrace=null;
  if(continuity?.verdict==='FAIL'&&proposeSmoothing===true&&Array.isArray(continuityTrace?.frames)){
    const original=continuityTrace.frames;
    const candidate=original.map(frame=>({...frame,jointPositions:{...frame.jointPositions}}));
    const bodyScale=Number(continuityTrace.characterHeightMeters);
    const maxCorrection=bodyScale*.025;
    const touched=new Set();
    for(const finding of continuity.violations.filter(row=>['maxJointSpeed','maxJointAcceleration'].includes(row.kind))){
      const joint=finding.region;
      for(let index=Math.max(1,finding.frameRange[0]);index<=Math.min(original.length-2,finding.frameRange[1]);index++){
        const before=original[index-1]?.jointPositions?.[joint],center=original[index]?.jointPositions?.[joint],after=original[index+1]?.jointPositions?.[joint];
        const frame=original[index];
        if(!Array.isArray(before)||!Array.isArray(center)||!Array.isArray(after)
          ||frame?.contacts?.[joint]?.planted===true||frame?.attachments?.[joint]?.active===true)continue;
        // 프레임 간격이 달라도 실제 시간 비율로 목표 자세를 계산한다.
        // 접지와 무기/소품 결합 중인 관절은 원래 위치를 보존한다.
        const leftTime=original[index-1].timeSeconds,rightTime=original[index+1].timeSeconds;
        const t=(frame.timeSeconds-leftTime)/(rightTime-leftTime);
        if(!Number.isFinite(t)||t<=0||t>=1)continue;
        const desired=center.map((value,axis)=>before[axis]+(after[axis]-before[axis])*t-value);
        const distance=Math.hypot(...desired);
        if(!Number.isFinite(distance)||distance<=0)continue;
        const weight=Math.min(.5,maxCorrection/distance);
        const corrected=center.map((value,axis)=>value+desired[axis]*weight);
        candidate[index].jointPositions[joint]=corrected;
        const key=index+':'+joint;
        if(!touched.has(key)){
          corrections.push(Object.freeze({frame:index,joint,original:Object.freeze([...center]),proposed:Object.freeze(corrected),
            displacementMeters:Math.hypot(...corrected.map((value,axis)=>value-center[axis]))}));
          touched.add(key);
        }
      }
    }
    if(corrections.length)correctionTrace=auditMotionContinuityTrace({...continuityTrace,frames:candidate});
  }
  const score=missing.length?null:Math.round((pose+root+angular+foot+hand+marker+blend+silhouette)/8);
  let verdict=hardFailures.length?'FAIL':missing.length?'UNVERIFIED':score>=85?'PASS':score>=70?'WARN':'FAIL';
  if(continuity?.verdict==='UNVERIFIED'||(continuity&&blendSpecified&&!blendMeasured))verdict=hardFailures.length?'FAIL':'UNVERIFIED';
  if(verdict==='PASS'&&shortBlendReview)verdict='WARN';
  return Object.freeze({
    fromId:text(from.id||from.MOTION_ID),
    toId:text(to.id||to.MOTION_ID),
    score,
    verdict,
    missingMeasurements:freezeList(missing),
    blocksVerifiedPromotion:verdict!=='PASS',
    hardFailures:Object.freeze(hardFailures),
    metrics:Object.freeze({pose,root,angular,foot,hand,marker,blend,silhouette}),
    measuredContinuity:continuity,
    blendDuration:Object.freeze({measured:blendMeasured,seconds:blendMeasured?blendDurationSeconds:null,
      reviewBelowSeconds:minBlendSeconds,shortBlendReview}),
    smoothingProposal:Object.freeze({generated:corrections.length>0,corrections:freezeList(corrections),
      correctedTraceVerdict:correctionTrace?.verdict||null,nativeReplayRequired:true,
      authoredOriginalUntouched:true,gameplayTimingUnchanged:true,
      automaticAssetPromotionAllowed:false}),
    runtimeVerified:false,
    gameplayWindowAuthority:false
  });
}

// 연구 적용: RigMo(2026) 리그 정합성, PhysSkin(2026) 스킨 정규화,
// PhyMotion(2026) 물리·접촉 검사, DeepMotion 발 고정, Cascadeur 지지중심.
// 논문·제품의 신경망을 실행했다는 뜻이 아니며 실제 관측치만 검증한다.
export function auditMotionContact(input={}){
  const {footSlideNormalized,footPlantDriftNormalized,handWeaponOffsetNormalized,
    attackContactOffsetNormalized,pairContactOffsetNormalized,impactEventNormalizedTimeOffset,
    groundPenetration,meshIntersection,thresholds={},notApplicable={},rigPhysics=null}=input;
  const limits={
    footSlideNormalizedMax:Number(thresholds.footSlideNormalizedMax??0.035),
    handWeaponNormalizedMax:Number(thresholds.handWeaponNormalizedMax??0.04),
    attackContactNormalizedMax:Number(thresholds.attackContactNormalizedMax??0.06),
    pairContactNormalizedMax:Number(thresholds.pairContactNormalizedMax??0.05),
    impactEventNormalizedTimeMax:Number(thresholds.impactEventNormalizedTimeMax??0.04),
    balanceOutsideSupportNormalizedMax:Number(thresholds.balanceOutsideSupportNormalizedMax??0.025),
    jointJerkNormalizedMax:Number(thresholds.jointJerkNormalizedMax??35),
    skinWeightSumErrorMax:Number(thresholds.skinWeightSumErrorMax??0.002),
    boneLengthDriftNormalizedMax:Number(thresholds.boneLengthDriftNormalizedMax??0.015),
    restPoseAlignmentErrorNormalizedMax:Number(thresholds.restPoseAlignmentErrorNormalizedMax??0.05)
  };
  const failures=[];
  const numeric=['footSlideNormalized','footPlantDriftNormalized','handWeaponOffsetNormalized','attackContactOffsetNormalized','pairContactOffsetNormalized','impactEventNormalizedTimeOffset'];
  const required=[...numeric,'groundPenetration','meshIntersection'];
  // 해당 없음은 몸 구조·동작에 따른 이유가 있어야 하며, 제공된 실패 측정을 숨길 수 없다.
  const exempt=required.filter(key=>input[key]===undefined&&typeof notApplicable[key]==='string'&&text(notApplicable[key]));
  const missing=required.filter(key=>!exempt.includes(key)&&(numeric.includes(key)
    ?typeof input[key]!=='number'||!Number.isFinite(input[key])||input[key]<0
    :typeof input[key]!=='boolean'));
  const invalidLimits=Object.entries(limits).filter(([,value])=>!Number.isFinite(value)||value<0).map(([key])=>key);
  failures.push(...invalidLimits.map(key=>'INVALID_THRESHOLD:'+key));
  if(Number(footSlideNormalized)>limits.footSlideNormalizedMax)failures.push('FOOT_SLIDE_DISTANCE');
  if(Number(footPlantDriftNormalized)>limits.footSlideNormalizedMax)failures.push('FOOT_PLANT_DRIFT');
  if(Number(handWeaponOffsetNormalized)>limits.handWeaponNormalizedMax)failures.push('HAND_WEAPON_OFFSET');
  if(Number(attackContactOffsetNormalized)>limits.attackContactNormalizedMax)failures.push('ATTACK_CONTACT_OFFSET');
  if(Number(pairContactOffsetNormalized)>limits.pairContactNormalizedMax)failures.push('PAIR_CONTACT_POINT_DRIFT');
  if(Number(impactEventNormalizedTimeOffset)>limits.impactEventNormalizedTimeMax)failures.push('IMPACT_EVENT_OFFSET');
  if(groundPenetration===true)failures.push('GROUND_PENETRATION');
  if(meshIntersection===true)failures.push('MESH_INTERSECTION');
  const rigFields=[
    ['balanceOutsideSupportNormalized','balanceOutsideSupportNormalizedMax','CENTER_OF_MASS_OUTSIDE_SUPPORT'],
    ['jointJerkNormalized','jointJerkNormalizedMax','POSE_JERK_EXCESS'],
    ['skinWeightSumError','skinWeightSumErrorMax','SKIN_WEIGHT_NOT_NORMALIZED'],
    ['boneLengthDriftNormalized','boneLengthDriftNormalizedMax','BONE_LENGTH_DRIFT'],
    ['restPoseAlignmentErrorNormalized','restPoseAlignmentErrorNormalizedMax','RETARGET_REST_POSE_MISMATCH']
  ];
  if(rigPhysics!==null){
    if(!rigPhysics||typeof rigPhysics!=='object'||Array.isArray(rigPhysics))missing.push('RIG_PHYSICS_OBJECT_REQUIRED');
    else for(const [field,limit,failure]of rigFields){
      const value=rigPhysics[field];
      if(typeof value!=='number'||!Number.isFinite(value)||value<0)missing.push('RIG_PHYSICS_MEASUREMENT_REQUIRED:'+field);
      else if(value>limits[limit])failures.push(failure);
    }
  }
  const observedCount=required.length-missing.length-exempt.length;
  if(!observedCount)missing.push('ACTUAL_CONTACT_OBSERVATION_REQUIRED');
  const score=missing.length?null:Math.max(0,100-failures.length*18);
  const pass=failures.length===0&&missing.length===0;
  return Object.freeze({
    pass,
    verdict:failures.length?'FAIL':missing.length?'UNVERIFIED':'PASS',
    score,
    missingMeasurements:freezeList(missing),
    notApplicable:Object.freeze(Object.fromEntries(exempt.map(key=>[key,text(notApplicable[key])]))),
    failures:Object.freeze(failures),
    limits:Object.freeze(limits),
    rigPhysics:rigPhysics===null?null:Object.freeze({measurementRequired:true,measuredKeys:Object.freeze(Object.keys(rigPhysics&&typeof rigPhysics==='object'?rigPhysics:{})),runtimeVerified:false}),
    blocksVerifiedPromotion:!pass
  });
}

const GAMEPLAY_EVENT_MOTION_MAP=Object.freeze({
  MOVE:Object.freeze(['LOCOMOTION']),
  JUMP:Object.freeze(['PREPARE','TAKEOFF_OR_ENTRY','TRAVEL','CONTACT_OR_EXIT','RECOVERY']),
  LAND:Object.freeze(['CONTACT_OR_EXIT','RECOVERY']),
  DODGE:Object.freeze(['READ','BLOCK_OR_EVADE','RECOVERY']),
  BLOCK:Object.freeze(['READ','BLOCK_OR_EVADE','CONTACT_OR_CLEAR','RECOVERY']),
  PARRY:Object.freeze(['READ','BLOCK_OR_EVADE','CONTACT_OR_CLEAR','COUNTER_OPTION','RECOVERY']),
  COUNTER:Object.freeze(['READ','COUNTER_OPTION','RECOVERY']),
  MELEE_ATTACK:Object.freeze(['ANTICIPATION','STARTUP','ACTIVE_CONTACT','RECOIL','RECOVERY']),
  RANGED_ATTACK:Object.freeze(['PREPARE','AIM_OR_TARGET','RELEASE','RECOVERY']),
  BITE:Object.freeze(['ANTICIPATION','STARTUP','ACTIVE_CONTACT','RECOIL','RECOVERY']),
  CLAW:Object.freeze(['ANTICIPATION','STARTUP','ACTIVE_CONTACT','RECOIL','RECOVERY']),
  HORN_CHARGE:Object.freeze(['PREPARE','TRAVEL','ACTIVE_CONTACT','RECOIL','RECOVERY']),
  GRAB:Object.freeze(['ALIGN','LOCK','EXECUTE','SEPARATE','RECOVERY']),
  THROW:Object.freeze(['ALIGN','LOCK','EXECUTE','IMPACT','SEPARATE','RECOVERY']),
  KNOCKDOWN:Object.freeze(['HIT_REACTION','KNOCKDOWN','RECOVERY']),
  GET_UP:Object.freeze(['PREPARE','RECOVERY']),
  CAST:Object.freeze(['PREPARE','AIM_OR_TARGET','RELEASE','RECOVERY']),
  CHANNEL:Object.freeze(['PREPARE','CHARGE_OR_CHANNEL','HOLD','RELEASE','RECOVERY']),
  PROJECTILE:Object.freeze(['PREPARE','AIM_OR_TARGET','RELEASE','RECOVERY']),
  BEAM:Object.freeze(['PREPARE','CHARGE_OR_CHANNEL','AIM_OR_TARGET','RELEASE','RECOVERY']),
  AOE:Object.freeze(['PREPARE','CHARGE_OR_CHANNEL','RELEASE','RECOVERY']),
  BUFF:Object.freeze(['PREPARE','CHARGE_OR_CHANNEL','RELEASE','RECOVERY']),
  DEBUFF:Object.freeze(['PREPARE','CHARGE_OR_CHANNEL','RELEASE','RECOVERY']),
  HEAL:Object.freeze(['PREPARE','CHARGE_OR_CHANNEL','RELEASE','RECOVERY']),
  TELEPORT:Object.freeze(['PREPARE','RELEASE','RECOVERY']),
  TRANSFORM:Object.freeze(['PREPARE','CHARGE_OR_CHANNEL','RELEASE','RECOVERY']),
  SUMMON:Object.freeze(['PREPARE','CHARGE_OR_CHANNEL','RELEASE','RECOVERY']),
  PHASE_CHANGE:Object.freeze(['PREPARE','RELEASE','RECOVERY']),
  ENRAGE:Object.freeze(['PREPARE','RELEASE','RECOVERY']),
  DEATH:Object.freeze(['ACTIVE_CONTACT','RECOVERY'])
});

export function bindGameplayEventToMotion({event='',availableRoles=[]}={}){
  const normalized=upper(event);
  const required=[...(GAMEPLAY_EVENT_MOTION_MAP[normalized]||[])];
  const available=(availableRoles||[]).map(upper);
  const missing=required.filter(role=>!available.includes(role));
  return Object.freeze({
    event:normalized,
    requiredRoles:Object.freeze(required),
    missingRoles:Object.freeze(missing),
    complete:missing.length===0,
    preparedSemanticSeeds:Object.freeze(missing.map(role=>normalized+'_'+role)),
    state:missing.length?'PREPARED_SEMANTIC':'BOUND',
    gameplayEventAuthority:true,
    motionAuthority:false
  });
}

export function createProceduralMotionProfile({
  footIk=true,
  footLock=true,
  multiLimbContact=true,
  groundNormal=true,
  pelvisHeight=true,
  spineLean=true,
  headGaze=true,
  lookAtTarget=true,
  handGrip=true,
  handContact=true,
  weaponGripLock=true,
  contactCorrection=true,
  aimOffset=true,
  tailBalance=false,
  wingBalance=false,
  slopeAdaptation=true,
  stairContact=true,
  ledgeContact=true,
  wallProximityPose=true,
  limbCount=2,
  platformBudget='MOBILE'
}={}){
  const limbs=Math.max(2,Math.floor(Number(limbCount)||2));
  return Object.freeze({
    corrections:Object.freeze({
      FOOT_IK:footIk===true,
      FOOT_PLANT_LOCK:footLock===true,
      MULTI_LIMB_CONTACT:multiLimbContact===true&&limbs>2,
      GROUND_NORMAL_ALIGNMENT:groundNormal===true,
      PELVIS_HEIGHT:pelvisHeight===true,
      SPINE_LEAN:spineLean===true,
      HEAD_GAZE:headGaze===true,
      LOOK_AT_TARGET:lookAtTarget===true,
      HAND_GRIP:handGrip===true,
      HAND_WORLD_CONTACT:handContact===true,
      WEAPON_GRIP_LOCK:weaponGripLock===true,
      CONTACT_CORRECTION:contactCorrection===true,
      AIM_OFFSET:aimOffset===true,
      TAIL_BALANCE:tailBalance===true,
      WING_BALANCE:wingBalance===true,
      SLOPE_BODY_ADAPTATION:slopeAdaptation===true,
      STAIR_CONTACT:stairContact===true,
      LEDGE_CONTACT:ledgeContact===true,
      WALL_PROXIMITY_POSE:wallProximityPose===true
    }),
    limbCount:limbs,
    contactPolicy:Object.freeze({
      plantedLimbWorldLock:true,
      predictiveGroundProbe:true,
      perLimbSurfaceNormal:true,
      handAndWeaponTargetConstraint:true,
      bodyPlanSpecificSolverRequired:limbs>2
    }),
    platformBudget:upper(platformBudget),
    visualOnly:true,
    gameplayColliderAndMovementAuthorityImmutable:true
  });
}

export function createGroupMotionPlan({
  pattern='PACK_SURROUND',
  actors=[],
  targetPosition=null,
  recentGroupActions=[],
  spacing=1
}={}){
  const normalizedActors=(actors||[]).map((actor,index)=>Object.freeze({
    id:text(actor.id||('actor-'+index)),
    role:upper(actor.role||'MEMBER'),
    slot:index
  }));
  const recent=(recentGroupActions||[]).map(upper);
  const patternName=upper(pattern);
  const staggered=normalizedActors.map((actor,index)=>Object.freeze({
    actorId:actor.id,
    phaseOffset:index%Math.max(1,Math.min(4,normalizedActors.length)),
    attackSuppressed:recent[recent.length-1]===upper(actor.id)
  }));
  return Object.freeze({
    pattern:patternName,
    actors:Object.freeze(normalizedActors),
    targetPosition,
    spacing:Number(spacing)||1,
    staggered:Object.freeze(staggered),
    exactSynchronizedAttackSpamForbidden:true,
    gameplayAiDecisionAuthorityImmutable:true
  });
}

export function createMultiActorMotionContract({
  id='',
  pattern='PAIR_GRAB',
  actors=[],
  platformProfile='MOBILE',
  alignment={}
}={}){
  const maxActors=upper(platformProfile)==='DESKTOP'?8:4;
  const rows=(actors||[]).map((actor,index)=>Object.freeze({
    id:text(actor.id||('actor-'+index)),
    role:upper(actor.role||('ROLE_'+index)),
    motionId:text(actor.motionId)
  }));
  return Object.freeze({
    id:text(id),
    pattern:upper(pattern),
    actors:Object.freeze(rows),
    actorCount:rows.length,
    maxActors,
    requiresExplicitPerformanceEvidence:rows.length>maxActors,
    alignment:Object.freeze({
      roots:alignment.roots!==false,
      facing:alignment.facing!==false,
      contactPoints:freezeList(unique(alignment.contactPoints)),
      phaseMarkers:freezeList(unique(alignment.phaseMarkers)),
      safeSeparationExit:text(alignment.safeSeparationExit)||null
    }),
    gameplayAuthority:false
  });
}

export function createEmotionIntentLayer({
  intent='CALM',
  intensity=1,
  channels={}
}={}){
  const normalized=upper(intent);
  return Object.freeze({
    intent:normalized,
    intensity:clamp(intensity,0,2),
    channels:Object.freeze({
      STANCE:channels.stance!==false,
      BREATHING:channels.breathing!==false,
      HEAD_GAZE:channels.headGaze!==false,
      SHOULDER_SPINE:channels.shoulderSpine!==false,
      HAND_OR_CLAW_TENSION:channels.handOrClawTension!==false,
      IDLE_VARIATION:channels.idleVariation!==false,
      RECOVERY_STYLE:channels.recoveryStyle!==false
    }),
    additiveWhenCompatible:true,
    emotionMayNotChangeGameplayStats:true
  });
}

// [모션 세부 묘사] 단말·거리 변화가 경계값을 오갈 때 렌더링 계층만 안정적으로 유지한다.
// 모션 프레임 예산과 전환 메타데이터는 게임플레이 피해·히트박스·이동 권한을 바꾸지 않는다.
export function selectMotionLod({
  cameraDistance=0,
  screenSize=0,
  deviceClass='MOBILE',
  actorImportance='STANDARD',
  combatRelevant=true,
  visible=true,
  previousTier=null,
  hysteresisMeters=3,
  blendSeconds=.18
}={}){
  const importance=upper(actorImportance);
  const device=upper(deviceClass);
  const distance=Number(cameraDistance),size=Number(screenSize);
  const safeDistance=Number.isFinite(distance)?Math.max(0,distance):Infinity;
  const safeSize=Number.isFinite(size)?Math.max(0,size):0;
  const protectedActor=importance==='HERO'||importance==='BOSS';
  let tier='FAR';
  if(visible===false)tier='OFFSCREEN';
  else if(protectedActor||safeDistance<12||safeSize>0.2)tier='NEAR';
  else if(safeDistance<35||combatRelevant===true)tier='MID';
  if(device==='LOW_END_MOBILE'&&tier==='NEAR'&&!protectedActor)tier='MID';
  // [거리 진동 억제] 중요 캐릭터/전투 판독 조건과 화면 밖 판정이 거리 히스테리시스보다 우선한다.
  const prior=upper(previousTier||'');
  const margin=clamp(hysteresisMeters,0,8);
  if(visible!==false&&!protectedActor&&combatRelevant!==true&&safeSize<=0.2){
    if(prior==='NEAR'&&tier==='MID'&&safeDistance<12+margin&&device!=='LOW_END_MOBILE')tier='NEAR';
    else if(prior==='MID'&&tier==='NEAR'&&safeDistance>=12-margin&&safeSize<=0.2)tier='MID';
    else if(prior==='MID'&&tier==='FAR'&&safeDistance<35+margin)tier='MID';
    else if(prior==='FAR'&&tier==='MID'&&safeDistance>=35-margin)tier='FAR';
  }
  const features=tier==='NEAR'
    ?['FULL_BODY_LAYERING','POSE_MATCHING','IK_CONTACT','FULL_IK_CONTACT','HEAD_GAZE','SECONDARY_MOTION','FACIAL_WHEN_AVAILABLE','FULL_VFX_SYNC']
    :tier==='MID'
      ?['CORE_LAYERING','POSE_MATCHING','SIMPLIFIED_IK','HEAD_GAZE','LIMITED_SECONDARY']
      :tier==='FAR'
        ?['BASE_LOCOMOTION','PRIMARY_ACTION','CRITICAL_REACTION_ONLY']
        :['CRITICAL_STATE_ONLY'];
  const budget=tier==='NEAR'
    ?{animationHz:60,ikHz:60,secondaryHz:30,facialHz:30}
    :tier==='MID'
      ?{animationHz:30,ikHz:20,secondaryHz:15,facialHz:10}
      :tier==='FAR'
        ?{animationHz:15,ikHz:0,secondaryHz:0,facialHz:0}
        :{animationHz:5,ikHz:0,secondaryHz:0,facialHz:0};
  return Object.freeze({
    tier,
    features:Object.freeze(features),
    budget:Object.freeze(budget),
    transition:Object.freeze({from:['NEAR','MID','FAR','OFFSCREEN'].includes(prior)?prior:null,to:tier,
      changed:Boolean(prior)&&prior!==tier,blendSeconds:clamp(blendSeconds,0,.5),
      presentationOnly:true,gameplayEventTimingUnchanged:true}),
    offscreenMayReducePoseEvaluation:tier==='OFFSCREEN',
    heroAndBossNeverLoseCriticalReaction:true,
    gameplayHitAndCollisionUnaffected:true,
    mobileBudgetFirst:true
  });
}

export function createMotionLineage({
  assetId='',
  parentId='',
  sourceId='',
  sourceHash='',
  derivedHash='',
  transformHistory=[],
  licenseEvidence='',
  rigProfile='',
  styleFamily='',
  platform='',
  gameId='',
  verificationSha='',
  runtimeEvidenceId=''
}={}){
  return Object.freeze({
    assetId:text(assetId),
    parentId:text(parentId)||null,
    sourceId:text(sourceId)||null,
    sourceHash:text(sourceHash)||null,
    derivedHash:text(derivedHash)||null,
    transformHistory:freezeList(unique(transformHistory)),
    licenseEvidence:text(licenseEvidence)||null,
    rigProfile:upper(rigProfile),
    styleFamily:upper(styleFamily),
    platform:upper(platform),
    gameId:text(gameId)||null,
    verificationSha:text(verificationSha)||null,
    runtimeEvidenceId:text(runtimeEvidenceId)||null,
    originalImmutable:true,
    revalidateDerivedWhenParentImproves:true,
    complete:Boolean(assetId&&sourceId&&derivedHash&&platform)
  });
}

export function aggregateRuntimeMotionSignals(samples=[]){
  const rows=(samples||[]).filter(Boolean);
  const n=Math.max(1,rows.length);
  const avg=key=>rows.reduce((sum,row)=>sum+Number(row[key]||0),0)/n;
  const count=key=>rows.filter(row=>row[key]===true).length;
  const usage=new Map();
  for(const row of rows){
    const id=text(row.motionId);
    if(id)usage.set(id,(usage.get(id)||0)+1);
  }
  const immediateRepeatRate=rows.length?count('immediateRepeat')/rows.length:0;
  const sameFamilyRepeatRate=rows.length?count('sameFamilyRepeat')/rows.length:0;
  const verifiedPassCount=rows.filter(row=>row.runtimeVerified===true&&row.pass===true).length;
  const verifiedFailureCount=rows.filter(row=>row.runtimeVerified===true&&row.pass===false&&text(row.failureReason)).length;
  // [빌드업 경험] 게임의 실제 GLB 클립 누락을 기록하되 검증 전에는 학습 권한을 부여하지 않는다.
  const missingSourceClips=new Map(),verifiedMissingSourceClips=new Map();
  for(const row of rows){
    const role=upper(row.missingMotionRole);
    if(!['IDLE','WALK','RUN','ATTACK','HIT','DEATH','DODGE','BLOCK','INTERACT'].includes(role))continue;
    missingSourceClips.set(role,(missingSourceClips.get(role)||0)+1);
    if(row.runtimeVerified===true&&row.pass===false&&text(row.failureReason))
      verifiedMissingSourceClips.set(role,(verifiedMissingSourceClips.get(role)||0)+1);
  }
  return Object.freeze({
    sampleCount:rows.length,
    usageByMotion:Object.freeze(Object.fromEntries([...usage.entries()])),
    missingSourceClipRoles:Object.freeze(Object.fromEntries(missingSourceClips)),
    verifiedFailureClipRoles:Object.freeze(Object.fromEntries(verifiedMissingSourceClips)),
    transitionQualityScore:avg('transitionQualityScore'),
    contactQaScore:avg('contactQaScore'),
    pairAlignmentScore:avg('pairAlignmentScore'),
    motionLodFrameCost:avg('motionLodFrameCost'),
    frameStabilityScore:avg('frameStabilityScore'),
    mobileReadabilityScore:avg('mobileReadabilityScore'),
    immediateRepeatRate,
    sameFamilyRepeatRate,
    verifiedPassCount,
    verifiedFailureCount,
    rawTelemetryAuthority:false
  });
}

export function buildRuntimeMotionLearningCandidate({
  gameId='',
  platform='',
  signals={},
  samples=[]
}={}){
  const summary=signals.sampleCount!==undefined?signals:aggregateRuntimeMotionSignals(samples);
  const verifiedSamples=(samples||[]).filter(row=>row.runtimeVerified===true);
  const positive=verifiedSamples.some(row=>row.pass===true);
  const negative=verifiedSamples.some(row=>row.pass===false&&text(row.failureReason));
  const lessons=unique(verifiedSamples.filter(row=>row.pass===false&&text(row.failureReason)).map(row=>upper(row.failureReason)));
  return Object.freeze({
    gameId:text(gameId),
    platform:upper(platform),
    domains:Object.freeze(['LIVING_MOTION','ANIMATION_FEEL','ASSET_ADAPTATION','VFX','CAMERA_LANGUAGE']),
    summary,
    positiveMasteryEligible:positive,
    negativeAvoidPatternEligible:negative,
    verifiedFailureLessons:Object.freeze(lessons),
    // 원본의 클립 부재를 학습/교체 후보로 활용하는 것도 기존 런타임 QA 검증이 필수다.
    observedSourceClipGaps:summary.missingSourceClipRoles||Object.freeze({}),
    verifiedFailureClipGaps:summary.verifiedFailureClipRoles||Object.freeze({}),
    preparedSemanticEligible:false,
    rawTelemetryDirectTraining:false,
    feedsExistingCanonicalLearningChain:positive||negative,
    requiresExistingDistillationThresholdHoldoutAndCanary:true,
    platformEvidenceIndependent:true
  });
}


export function selectRobloxCharacterMotionSource({
  candidates=[],
  context={},
  gameId='',
  archetype='',
  recentMotionIds=[]
}={}){
  const targetGame=text(gameId||context.gameId);
  const targetArchetype=upper(archetype||context.speciesOrArchetype||context.archetype);
  const rows=(candidates||[]).map(candidate=>{
    const dna=candidate.dna||candidate;
    // 모션 원본: 소유·품질 점수·리타게팅 표시는 CC0 출처를 대신하지 못한다.
    const sourceLicense=text(candidate.license||dna.SOURCE_LICENSE);
    const sourceHash=text(candidate.sourceHash||candidate.sourceSha256||dna.SOURCE_HASH);
    const sourcePath=text(candidate.sourceUrl||candidate.sourcePath||candidate.path||dna.SOURCE_PATH);
    if(candidate.practiceOnly===true||candidate.securityBlocked===true||candidate.quarantined===true||!/^(?:CC0(?:-1\.0)?|CC0 1\.0 Universal)$/i.test(sourceLicense)||!/^[0-9a-f]{64}$/i.test(sourceHash)||!sourcePath)
      return Object.freeze({candidate,id:text(candidate.id||dna.MOTION_ID),valid:false,score:-Infinity,sourceClass:'CC0_SOURCE_REQUIRED',rejectedBy:'CC0_SOURCE_EVIDENCE_REQUIRED'});
    const base=scoreMotionCandidate(candidate,{...context,platform:'ROBLOX'},recentMotionIds);
    if(!base.valid||candidate.qualityReview?.verdict==='FAIL')return Object.freeze({candidate,id:base.id,valid:false,score:-Infinity,sourceClass:'INCOMPATIBLE',rejectedBy:base.rejectedBy||'QUALITY_REVIEW_FAILED'});
    const verified=upper(dna.RUNTIME_VERIFICATION_STATE||candidate.runtimeVerificationState)==='VERIFIED_RUNTIME'||candidate.companyVerified===true;
    const sameGame=targetGame&&text(candidate.gameId||candidate.GAME_ID)===targetGame;
    const sameArchetype=targetArchetype&&upper(dna.SPECIES_OR_ARCHETYPE||candidate.archetype)===targetArchetype;
    const provenance=upper(dna.SOURCE_PROVENANCE||candidate.sourceProvenance||candidate.sourceType);
    let sourceClass='VERIFIED_CC0_SOURCE_NATIVE_ADAPTATION_REQUIRED',bonus=0;
    if(verified&&sameGame&&sameArchetype){sourceClass='VERIFIED_SAME_GAME_SAME_ARCHETYPE_MOTION';bonus=500;}
    else if(verified&&candidate.companyVerified===true){sourceClass='VERIFIED_COMPATIBLE_COMPANY_MOTION_LIBRARY';bonus=400;}
    else if(/REPOSITORY|CC0/.test(provenance)){sourceClass='LICENSE_VERIFIED_REPOSITORY_MOTION';bonus=300;}
    else if(/EXTERNAL/.test(provenance)){sourceClass='LICENSE_VERIFIED_EXTERNAL_MOTION_WITH_PROVENANCE';bonus=200;}
    else if(candidate.retargeted===true||/RETARGET/.test(provenance)){sourceClass='SAFE_RETARGET_AND_CLEANUP';bonus=100;}
    return Object.freeze({candidate,id:base.id,valid:true,score:base.score,sourcePreference:bonus,sourceClass,rejectedBy:null});
  }).filter(row=>row.valid).sort((a,b)=>b.score-a.score||b.sourcePreference-a.sourcePreference||a.id.localeCompare(b.id));
  return Object.freeze({
    selected:rows[0]?.candidate||null,
    selectedId:rows[0]?.id||null,
    sourceClass:rows[0]?.sourceClass||'VERIFIED_CC0_MOTION_REQUIRED',
    ranked:Object.freeze(rows.map(row=>Object.freeze({id:row.id,score:row.score,sourceClass:row.sourceClass}))),
    priority:ROBLOX_MOTION_SOURCE_PRIORITY,
    libraryFirst:true,
    sourcePreferenceOnlyBreaksCompatibilityScoreTies:true,
    selectionRequiresTargetGameVisualReview:true,
    newKeyframeAuthoringLast:false,
    cc0SourceRequired:true,
    gameplayAuthority:false
  });
}

export function createRobloxMotionBlendProfile({
  crossFadeSeconds=.16,
  walkSpeed=8,
  jogSpeed=12,
  runSpeed=16,
  sprintSpeed=22,
  turnBlendSeconds=.14,
  attackRecoveryBlendSeconds=.12,
  poseMatchWindowFrames=12,
  speedSync=true,
  upperLowerBodyLayering=true,
  inertialization=true,
  additiveLayers=true
}={}){
  return Object.freeze({
    crossFadeSeconds:clamp(crossFadeSeconds,.08,.35),
    speedThresholds:Object.freeze({
      WALK:Math.max(0,Number(walkSpeed)||8),
      JOG:Math.max(0,Number(jogSpeed)||12),
      RUN:Math.max(0,Number(runSpeed)||16),
      SPRINT:Math.max(0,Number(sprintSpeed)||22)
    }),
    turnBlendSeconds:clamp(turnBlendSeconds,.08,.35),
    attackRecoveryBlendSeconds:clamp(attackRecoveryBlendSeconds,.08,.35),
    poseMatching:Object.freeze({
      required:true,
      candidateWindowFrames:Math.max(4,Math.min(30,Math.floor(Number(poseMatchWindowFrames)||12))),
      compare:Object.freeze(['POSE','ROOT_VELOCITY','ANGULAR_VELOCITY','FOOT_PHASE','CONTACT_STATE'])
    }),
    inertializationRequired:inertialization!==false,
    footPhaseAwareBlendRequired:true,
    animationTrackCrossFadeRequired:true,
    adjustWeightPreferred:true,
    playbackSpeedSyncRequired:speedSync!==false,
    accelerationDecelerationContinuityRequired:true,
    upperLowerBodyLayeringPreferred:upperLowerBodyLayering!==false,
    additiveLayersRequired:additiveLayers!==false,
    layerMasks:Object.freeze({
      LOWER_BODY:'LOCOMOTION_AND_FOOT_CONTACT',
      UPPER_BODY:'AIM_ATTACK_RELOAD_INTERACTION',
      ADDITIVE:'BREATH_RECOIL_HIT_EMOTION_SECONDARY'
    }),
    hardStatePopForbidden:true,
    gameplayTimingAuthority:false
  });
}

const STUDIO_MOTION_TEACHER_LESSONS=Object.freeze({
  READY_STANCE:"Readable rest silhouette, controlled breathing and gaze, stable contact and subtle asymmetry. Preserve species/body-plan identity and the authored idle loop; a combat guard is not appropriate for every creature.",
  COMBAT_LOCOMOTION:"Stage load, push, swing and catch using the existing speed and support pattern. Match pose and contact phase at start/stop/turn boundaries; preserve multi-leg, floating and rolling locomotion instead of imposing biped footwork.",
  LIGHT_COMBO:"Block clear anticipation, fast committed strike, confirmed contact and recovery poses. Drive the chain from support/pelvis through torso to the actual striking limb. Fit these visual phases to existing hit/cancel/combo markers, never the example percentages.",
  HEAVY_ATTACK:"Show mass through preparation, a supported committed arc and controlled follow-through. Keep the hand/weapon grip and contact silhouette readable. Heavy presentation does not grant longer startup, extra damage, new hit-stop or slower gameplay.",
  GAP_CLOSER:"Pose load, launch, controlled travel and braking against the existing root trajectory; match arrival contact without changing distance, speed, invulnerability or the active window.",
  AERIAL_ATTACK:"Maintain clear airborne preparation, attack contact and recovery silhouettes along the authoritative jump/fall trajectory. Inspect weapon/body intersections and the actual landing transition; do not invent flight or suspension time.",
  GUARD:"Move through readable guard raise/hold/return using compatible upper-body ownership; retain support and gaze. Preserve block state, shield collision and movement timing.",
  PARRY_OR_COUNTER:"Align deflection and optional counter visuals to existing confirmed parry/counter events. Keep the contact limb/weapon readable and recovery connected; poses never create a successful parry.",
  DODGE:"Show load, evade, replant and recovery over the existing displacement. Preserve dodge direction, distance, invulnerability and cancel windows; visible foot sliding needs native measurement.",
  HIT_REACTION:"Use the confirmed impact direction, body region and existing strength tier. Recoil through a plausible joint chain while preserving hit-stun duration; blend back with compatible pose/velocity. Add no ragdoll authority.",
  KNOCKDOWN:"Stage impact, balance loss, supported ground contact and the authored down pose. Check penetration and settling against native contact; preserve knockback, collision and down-state timing.",
  GET_UP:"Support the body with its actual hands/knees/limbs before rising and replanting. Connect the down pose to the existing ready pose, preserving recovery timing and interruption rules.",
  FINISHER:"Use a distinctive anticipation, commit/contact and signature follow-through within the existing single clip. Preserve target pairing, contact events and recovery; dramatic camera/audio remain within existing presentation ownership.",
  AIRBORNE_LOCOMOTION:"Separate takeoff compression, airborne balance and landing absorption using existing events and root physics. Inspect clearance, grounded transitions and foot/body contact. A land clip cannot change jump height, airtime or movement authority."
});

export function createStudioMotionActionProfile({
  platform='UNITY',
  actorClass='HUMANOID_NPC',
  bodyPlan='HUMANOID',
  archetype='',
  weaponFamily='UNARMED',
  weightClass='STANDARD',
  combat=true,
  mobile=true,
  limbCount=2,
  teachingClip=''
}={}){
  const weight=upper(weightClass)||'STANDARD';
  const limbs=Math.max(2,Math.floor(Number(limbCount)||2));
  const weightTuning=weight==='HEAVY'
    ?{anticipation:1.3,followThrough:1.35,hitStopMs:70,cameraImpulse:1.25}
    :weight==='LIGHT'
      ?{anticipation:.82,followThrough:.8,hitStopMs:28,cameraImpulse:.7}
      :{anticipation:1,followThrough:1,hitStopMs:45,cameraImpulse:1};
  const profile=Object.freeze({
    version:1,
    systems:freezeList([
      'POSE_MATCHING','UPPER_LOWER_BODY_LAYERING','ADDITIVE_MOTION','MOTION_WARPING','COMBAT_CONTACT_SOLVER',
      'WEIGHTED_ATTACK_PRESENTATION','INERTIALIZATION','PROCEDURAL_FOOT_HAND_IK','DIRECTIONAL_BODY_REGION_HIT_REACTION',
      'PARTIAL_RAGDOLL','ATTACK_TELEGRAPH','SPECIES_MOTION_DNA','GAZE_HEAD_TRACKING','EMOTION_COMBAT_STATE',
      'COMBO_RHYTHM','CONTEXTUAL_HIT_STOP','CAMERA_IMPULSE','MOTION_AUDIO_SYNC','ANIMATION_LOD','MOBILE_FRAME_BUDGET','AUTOMATED_MOTION_QA'
    ]),
    poseMatching:Object.freeze({
      enabled:true,candidateWindowFrames:12,
      compare:Object.freeze(['POSE','ROOT_VELOCITY','ANGULAR_VELOCITY','FOOT_PHASE','CONTACT_STATE']),
      preserveCurrentVelocity:true,hardPopForbidden:true
    }),
    layering:Object.freeze({
      lowerBody:'LOCOMOTION_AND_FOOT_CONTACT',upperBody:'AIM_ATTACK_RELOAD_INTERACTION',
      additive:Object.freeze(['BREATHING','RECOIL','HIT_REACTION','EMOTION','SECONDARY_MOTION']),
      compatibleMasksRequired:true
    }),
    motionWarping:Object.freeze({
      enabled:combat===true,translationClampNormalized:.12,yawClampDegrees:18,
      targets:Object.freeze(['HAND','WEAPON_TIP','FOOT_OR_CLAW','PAIR_CONTACT']),
      activeContactWindowImmutable:true,authoritativeRootMovementImmutable:true
    }),
    contactSolver:Object.freeze({
      continuousSweep:true,sampleHz:mobile?60:120,
      resolveOnlyInsideAuthoritativeActiveWindow:true,
      contactPointDrives:Object.freeze(['HIT_REACTION_DIRECTION','CONTACT_VFX','CONTACT_AUDIO','CAMERA_IMPULSE']),
      damageAndHitboxAuthority:false
    }),
    weightedAttack:Object.freeze({...weightTuning,weightClass:weight,weaponFamily:upper(weaponFamily),gameplayAttackWindowImmutable:true}),
    inertialization:Object.freeze({
      enabled:true,channels:Object.freeze(['ROOT_VELOCITY_VISUAL','PELVIS','SPINE','HEAD','LIMBS','EQUIPMENT']),
      startStopTurnAndInterrupt:true,authoritativeVelocityImmutable:true
    }),
    proceduralIk:Object.freeze({
      footPlantLock:true,handAndWeaponContact:true,multiLimbContact:limbs>2,limbCount:limbs,
      slopeAndStairAdaptation:true,predictiveGroundProbe:true,bodyPlanSpecific:true
    }),
    hitReaction:Object.freeze({
      directional:true,bodyRegion:true,strengthTiered:true,
      partialRagdoll:Object.freeze({enabled:true,mode:'IMPACT_CHAIN_ONLY',maxBlendSeconds:.22,recoverToAuthoredPose:true,visualPhysicsOnly:true})
    }),
    telegraph:Object.freeze({
      order:Object.freeze(['GAZE','HEAD','TORSO_WEIGHT_SHIFT','WEAPON_OR_LIMB_PREPARE','COMMIT']),
      strongAttackReadabilityRequired:true,redOverlayAloneInsufficient:true
    }),
    identity:Object.freeze({
      actorClass:upper(actorClass),bodyPlan:upper(bodyPlan),archetype:upper(archetype),
      speciesMotionDnaRequired:true,genericMotionCopyAcrossDistinctBodyPlansForbidden:true
    }),
    stateLayers:Object.freeze({
      gazeHeadTracking:true,emotionCombatState:true,
      states:Object.freeze(['CALM','ALERT','AGGRESSIVE','INJURED','FEAR_OR_RETREAT_WHEN_APPLICABLE'])
    }),
    comboRhythm:Object.freeze({
      defaultCadence:Object.freeze(['QUICK','QUICK','HEAVY']),
      inputBufferPresentationAware:true,authoritativeComboWindowImmutable:true,recoveryPoseMatchRequired:true
    }),
    impact:Object.freeze({
      hitStopMs:weightTuning.hitStopMs,cameraImpulse:weightTuning.cameraImpulse,
      contactFrameSyncRequired:true,criticalMayScaleWithinExistingPresentationEnvelope:true
    }),
    motionAudio:Object.freeze({
      footstepsFromActualFootContact:true,weaponWhooshFromEffectorVelocity:true,
      impactAudioFromConfirmedContact:true,surfaceMaterialMaySelectPresentationOnly:true
    }),
    animationLod:Object.freeze({
      NEAR:Object.freeze({animationHz:60,ikHz:60,secondaryHz:30}),
      MID:Object.freeze({animationHz:30,ikHz:20,secondaryHz:15}),
      FAR:Object.freeze({animationHz:15,ikHz:0,secondaryHz:0}),
      OFFSCREEN:Object.freeze({animationHz:5,ikHz:0,secondaryHz:0}),
      gameplayCollisionUnaffected:true
    }),
    mobilePerformance:Object.freeze({
      targetFps:60,hardFloorFps:30,p95FrameTargetMs:16.7,p95FrameHardCeilingMs:33.4,
      degradePresentationBeforeGameplay:true,heroBossCriticalMotionPreserved:true
    }),
    automatedQa:Object.freeze({
      requiredMetrics:Object.freeze([
        'POSE_DISCONTINUITY','ROOT_VELOCITY_DELTA','FOOT_SLIDE','FOOT_PLANT_DRIFT','HAND_WEAPON_OFFSET',
        'ATTACK_CONTACT_OFFSET','IMPACT_EVENT_OFFSET','IK_CONTACT_ERROR','DIRECTIONAL_HIT_MATCH','PARTIAL_RAGDOLL_RECOVERY',
        'AUDIO_CONTACT_OFFSET','MOBILE_P95_FRAME_MS'
      ]),
      nativeRuntimeEvidenceRequired:true,staticMarkersAloneInsufficient:true
    }),
    platform:upper(platform),
    gameplayAuthority:false
  });
  if(!teachingClip)return profile;
  const clip=upper(teachingClip).replace(/-/g,'_');
  const aliases={IDLE:'READY_STANCE',WALK:'COMBAT_LOCOMOTION',JOG:'COMBAT_LOCOMOTION',RUN:'COMBAT_LOCOMOTION',SPRINT:'COMBAT_LOCOMOTION',START:'COMBAT_LOCOMOTION',STOP:'COMBAT_LOCOMOTION',TURN:'COMBAT_LOCOMOTION',TURN_90:'COMBAT_LOCOMOTION',ATTACK:'LIGHT_COMBO',LIGHT_ATTACK_1:'LIGHT_COMBO',LIGHT_ATTACK_2:'LIGHT_COMBO',LIGHT_ATTACK_3:'LIGHT_COMBO',HEAVY_ATTACK_1:'HEAVY_ATTACK',HIT:'HIT_REACTION',HIT_FRONT:'HIT_REACTION',EVADE:'DODGE',JUMP:'AIRBORNE_LOCOMOTION',JUMP_START:'AIRBORNE_LOCOMOTION',JUMP_AIR:'AIRBORNE_LOCOMOTION',FALL:'AIRBORNE_LOCOMOTION',LAND:'AIRBORNE_LOCOMOTION',LANDING:'AIRBORNE_LOCOMOTION'};
  const role=aliases[clip]||clip;
  const roles=clip==='ALL'?Object.keys(STUDIO_MOTION_TEACHER_LESSONS):STUDIO_MOTION_TEACHER_LESSONS[role]?[role]:[];
  return Object.freeze({...profile,teaching:Object.freeze({
    id:'STUDIO_MOTION_ACTION_TEACHER_V1',provenance:'TEACHER_AUTHORED',status:'PRACTICE_ONLY',runtimeVerified:false,productionVerified:false,gameplayAuthority:false,
    version:2,
    clipId:text(teachingClip),needsSpecificClipBrief:roles.length===0,
    performanceStudy:Object.freeze({
      actorClass:upper(actorClass),bodyPlan:upper(bodyPlan),archetype:upper(archetype),weaponFamily:upper(weaponFamily),weightClass:weight,
      preparation:"Read real joints, body mass, supports and event markers. Unknown anatomy stays unknown; never invent humanoid bones.",
      timing:"Within locked phases mark key/breakdown poses, speed peaks and support changes. Hold, accelerate, contact, follow through, recover; do not synchronize all joints.",
      forcePath:"Use the actual load path: support to body mass to torso/effector. Name leading, following and stable joints; counterbalance compatible masses.",
      contact:"At locked contact inspect sole/palm/weapon orientation, grip and penetration. Preserve root, impact and cancel authority.",
      secondary:"Delay existing head/tail/cloth/equipment channels behind primary motion; decay amplitude into a readable rest.",
      review:"Inspect normal/quarter speed and exact joint intervals at contact, reversal and loop seams. Measure position, velocity and acceleration plus endpoint contact state. Smoothness is not weight or appeal."
    }),
    lessons:freezeList(roles.map(id=>Object.freeze({role:id,phases:freezeList((DUEL_COMBAT_AUTHORING_PHASES[id]||[]).map(row=>row.phase)),lesson:STUDIO_MOTION_TEACHER_LESSONS[id]}))),
    craft:'Inspect the exact rig/clip and weak axis first. Block silhouette and intent at the game camera, refine arcs and spacing, then contacts/grips, secondary overlap and transitions. Use compatible authored source and preserve strong axes. Hermite segments can match endpoint pose and velocity; C1 continuity alone does not prove contact or appeal.',
    timing:'Phase names are staging references only. Read existing seconds/event markers, active/cancel/recovery windows and locks from the target source. Never substitute generic normalized timestamps, default speed, hit-stop, camera or LOD numbers. No new combo, gameplay event or root trajectory is authorized.',
    nativeReview:Object.freeze({conditions:'Same rig, camera, root speed, clip, event timestamps and lighting before/after; inspect normal speed and slow/frame stepping, including interruption, loop and mobile conditions.',metrics:profile.automatedQa.requiredMetrics,acceptance:'Use existing target-native thresholds and captures. Declare inapplicable or unmeasured axes explicitly; source math, flags and teacher text cannot certify studio quality.'})
  })});
}

const STUDIO_MOTION_PRODUCTION=Object.freeze({
      status:'PLANNED_NOT_VERIFIED',
      baseWorkSession:Object.freeze({
        defaultMinutes:60,
        budgetMeaning:'ESTIMATED_ACTIVE_MODIFICATION_EFFORT_NOT_WALL_CLOCK',
        scope:'ONE_EXISTING_OBJECT_ONE_EXISTING_MOTION_PER_WORK_UNIT',
        objectCount:1,motionCount:1,
        preparationAndQaIncludedInModificationBudget:false,
        sameTargetUntilReviewResolved:true,separateWorkerRequired:false,
        priority:'EXISTING_BASIC_MOTION_AND_ACTION_QUALITY_FIRST',
        stageMinutes:Object.freeze({POSE_AND_WEIGHT_REFINEMENT:15,JOINT_ARCS_CONTACT_REFINEMENT:20,OVERLAP_SETTLE_LOOP_REFINEMENT:15,SAME_MOTION_DETAIL_REPAIR:10}),
        existingModelsAndRigRequired:true,
        preserveClipDurationAndExistingEventTimes:true,
        elapsedTimeIsNotQualityEvidence:true,
        noIdlePaddingToFillBudget:true,
        ownerOrChatgptPresenceRequired:false,
        nativeRuntimeAndBeforeAfterRequiredForQualityPass:true
      }),
      stages:Object.freeze(['ACTING_BRIEF','RIG_DEFORMATION','KEY_POSES','LOCOMOTION','COMBAT_CONTACT','TRANSITIONS','SECONDARY_ACTING','GAME_CAMERA_REVIEW','MOBILE_MULTIPLAYER_REVIEW']),
      actingBriefFields:Object.freeze(['PERSONALITY','INTENT','WEIGHT','BODY_PLAN','WEAPON','SILHOUETTE','STYLE_REFERENCE']),
      performanceBeatOrder:Object.freeze(['EYE_TARGET','HEAD_ORIENT','BODY_WEIGHT_SHIFT','PRIMARY_ACTION','FOLLOW_THROUGH','SETTLE']),
      bodyPlanSpecific:true,
      representativeScene:Object.freeze({durationSeconds:10,beats:Object.freeze(['OBSERVE','TRAVEL','NOTICE_TARGET','ACT','REACT','RECOVER']),combatOnlyWhenApplicable:true}),
      reviewCapture:Object.freeze({sameCamera:true,samePlaybackSpeed:true,referenceAndCandidate:true,frameAddressedFindings:true,sourceAndClipVersionBound:true}),
      secondaryMotion:Object.freeze(['BREATH','GAZE','EARS_TAIL_WINGS_WHEN_PRESENT','INERTIA_AND_SETTLE']),
      studioGradeSystems:createStudioMotionActionProfile().systems,
      gameplayTimingChangesForbidden:true,
      failedStageRepairThenRegression:true,
      promotionRequiresActualNativeEvidence:true
    });

export function createRobloxCharacterMotionPlan({
  actorClass='HUMANOID_NPC',
  bodyPlan='HUMANOID',
  rigProfile='R15',
  gameId='',
  archetype='',
  motionCandidates=[],
  context={},
  recentMotionIds=[],
  blend={},
  procedural={},
  studio={}
}={}){
  const actor=upper(actorClass);
  const normalizedActor=ROBLOX_ACTOR_CLASSES.includes(actor)?actor:'HUMANOID_NPC';
  const source=selectRobloxCharacterMotionSource({
    candidates:motionCandidates,
    context:{...context,bodyPlan,rigProfile,platform:'ROBLOX'},
    gameId,
    archetype,
    recentMotionIds
  });
  // rigProfile=R15만으로 거미·비행·수중 생물까지 사람형으로 분류하지 않는다.
  // 실질적인 이족 신체 구조가 선언된 경우에만 30+30 공통 연계에 연결한다.
  const humanoid=['HUMANOID','HUMANOID_UNDEAD','HEAVY_BIPED','BOSS_BIPED','BIPED','R15','R6'].includes(upper(bodyPlan));
  const limbCount=studio.limbCount||procedural.limbCount||(/QUADRUPED/.test(upper(bodyPlan))?4:2);
  const requiredStates=humanoid
    ?['IDLE','WALK','JOG','RUN','START','STOP','TURN','ATTACK','HIT','DEATH']
    :['IDLE_ACTING','BODY_PLAN_LOCOMOTION','TURN','ATTACK','HIT','DEATH'];
  return Object.freeze({
    actorClass:normalizedActor,
    bodyPlan:upper(bodyPlan),
    rigProfile:upper(rigProfile),
    requiredRig:Object.freeze(humanoid
      ?['MOTOR6D_OR_BONES','HUMANOID_OR_ANIMATION_CONTROLLER','ANIMATOR']
      :['BODY_PLAN_SPECIFIC_ARTICULATED_JOINT_CHAIN','ANIMATOR']),
    requiredStates:Object.freeze(requiredStates),
    bipedActionSync:humanoid?createDuelCombatMotionLoadout({weaponFamily:studio.weaponFamily||context.weaponFamily||'UNARMED',actorClass:normalizedActor,bodyPlan:/HUMANOID|BIPED/.test(upper(bodyPlan))?bodyPlan:'HUMANOID',platform:'ROBLOX'}):null,
    fourLegMotionRetargetRequired:/QUADRUPED/.test(upper(bodyPlan)),
    studioProduction:STUDIO_MOTION_PRODUCTION,
    motionSource:source,
    blend:createRobloxMotionBlendProfile(blend),
    studioGrade:createStudioMotionActionProfile({
      platform:'ROBLOX',actorClass:normalizedActor,bodyPlan,archetype,
      weaponFamily:studio.weaponFamily||context.weaponFamily||'UNARMED',
      weightClass:studio.weightClass||context.weightClass||'STANDARD',
      combat:studio.combat!==false,mobile:studio.mobile!==false,
      limbCount
    }),
    procedural:createProceduralMotionProfile({
      footIk:procedural.footIk!==false,
      footLock:procedural.footLock!==false,
      multiLimbContact:procedural.multiLimbContact!==false,
      groundNormal:procedural.groundNormal!==false,
      pelvisHeight:procedural.pelvisHeight!==false,
      spineLean:procedural.spineLean!==false,
      headGaze:procedural.headGaze!==false,
      lookAtTarget:procedural.lookAtTarget!==false,
      handGrip:procedural.handGrip!==false,
      handContact:procedural.handContact!==false,
      weaponGripLock:procedural.weaponGripLock!==false,
      contactCorrection:procedural.contactCorrection!==false,
      aimOffset:procedural.aimOffset!==false,
      slopeAdaptation:procedural.slopeAdaptation!==false,
      limbCount,
      platformBudget:procedural.platformBudget||'MOBILE'
    }),
    runtimeScenario:Object.freeze(['IDLE_5_SECONDS','WALK_10_SECONDS','TURN_LEFT_RIGHT','RUN_AND_STOP','ATTACK_THREE_TIMES_WHEN_COMBATANT','HIT_REACTION_WHEN_DAMAGEABLE','DEATH_WHEN_MORTAL','RESPAWN_WHEN_SUPPORTED']),
    weldConstraintOnlyArticulatedActorForbidden:true,
    rootTransformOnlyVisualLocomotionForbidden:true,
    officialStudioRuntimeEvidenceRequired:true,
    gameplayAuthority:false
  });
}

export function auditRobloxCharacterMotionEvidence({
  actorClass='HUMANOID_NPC',
  articulatedExpected=true,
  hasAnimator=false,
  hasHumanoid=false,
  hasAnimationController=false,
  hasMotor6D=false,
  hasBones=false,
  visibleLocomotion=false,
  rootTransformChanges=false,
  jointTransformChanges=false,
  weldConstraintOnly=false,
  hardStatePop=false,
  playbackSpeedSynced=true,
  footSlideNormalized=0,
  attackRecoverySnap=false,
  officialStudioRuntimeObserved=false,
  sourceRevision='',
  clipVersion='',
  combatant=true,
  studioReview=null
}={}){
  const failures=[];
  const articulated=hasMotor6D===true||hasBones===true;
  const controller=hasHumanoid===true||hasAnimationController===true;
  if(articulatedExpected===true&&!articulated)failures.push('RIG_ARTICULATION_MISSING');
  if(articulatedExpected===true&&hasAnimator!==true)failures.push('ANIMATOR_MISSING');
  if(articulatedExpected===true&&controller!==true)failures.push('ANIMATION_CONTROLLER_MISSING');
  if(weldConstraintOnly===true&&articulatedExpected===true)failures.push('WELD_CONSTRAINT_ONLY_ARTICULATED_BODY');
  if(visibleLocomotion===true&&rootTransformChanges===true&&jointTransformChanges!==true)failures.push('ROOT_ONLY_VISIBLE_LOCOMOTION');
  if(visibleLocomotion===true&&jointTransformChanges!==true)failures.push('JOINT_ACTIVITY_MISSING');
  if(hardStatePop===true)failures.push('HARD_MOTION_STATE_POP');
  if(playbackSpeedSynced!==true)failures.push('LOCOMOTION_PLAYBACK_SPEED_DESYNC');
  if(!Number.isFinite(Number(footSlideNormalized))||Number(footSlideNormalized)<0)failures.push('FOOT_SLIDE_MEASUREMENT_INVALID');
  else if(Number(footSlideNormalized)>.035)failures.push('FOOT_SLIDE_DISTANCE');
  if(attackRecoverySnap===true)failures.push('ATTACK_RECOVERY_SNAP');
  if(officialStudioRuntimeObserved!==true)failures.push('OFFICIAL_STUDIO_RUNTIME_EVIDENCE_MISSING');
  const review=studioReview||{};
  if(!text(sourceRevision)||!text(clipVersion)||review.sourceRevision!==sourceRevision||review.clipVersion!==clipVersion)failures.push('STUDIO_REVIEW_VERSION_BINDING_MISSING');
  if(!text(review.referenceCapture)||!text(review.candidateCapture)||review.sameCamera!==true||review.samePlaybackSpeed!==true)failures.push('STUDIO_COMPARISON_CAPTURE_MISSING');
  for(const stage of ['ACTING_BRIEF','RIG_DEFORMATION','KEY_POSES','LOCOMOTION','COMBAT_CONTACT','TRANSITIONS','SECONDARY_ACTING','GAME_CAMERA_REVIEW','MOBILE_MULTIPLAYER_REVIEW']){
    const row=review.stages?.[stage];
    if(stage==='COMBAT_CONTACT'&&combatant===false&&row?.applicable===false&&text(row.reason)&&text(row.evidence))continue;
    if(row?.pass!==true||!text(row.evidence))failures.push('STUDIO_STAGE_UNVERIFIED:'+stage);
  }
  if(!Number.isInteger(review.playerCount)||review.playerCount<2||!text(review.runtimeRunId))failures.push('STUDIO_MULTIPLAYER_EVIDENCE_MISSING');
  if(review.gameplayTimingPreserved!==true)failures.push('GAMEPLAY_TIMING_PRESERVATION_UNVERIFIED');
  const mannequin=failures.some(value=>[
    'RIG_ARTICULATION_MISSING','ANIMATOR_MISSING','ANIMATION_CONTROLLER_MISSING',
    'WELD_CONSTRAINT_ONLY_ARTICULATED_BODY','ROOT_ONLY_VISIBLE_LOCOMOTION','JOINT_ACTIVITY_MISSING'
  ].includes(value));
  return Object.freeze({
    actorClass:upper(actorClass),
    pass:failures.length===0,
    mannequin,
    failureCode:mannequin?ROBLOX_CHARACTER_MOTION_FAILURE:null,
    failures:Object.freeze(failures),
    articulated,
    animatorBound:hasAnimator===true,
    controllerBound:controller,
    jointActivity:jointTransformChanges===true,
    runtimeObserved:officialStudioRuntimeObserved===true,
    blocksVerifiedPromotion:failures.length>0,
    gameplayAuthority:false
  });
}

export function createSpeciesSignature({archetype='',idle='',locomotion='',attack='',defense='',hit='',death='',specialBodyPart=''}={}){
  return Object.freeze({
    archetype:upper(archetype),
    slots:Object.freeze({
      IDLE_SIGNATURE:text(idle),
      LOCOMOTION_SIGNATURE:text(locomotion),
      ATTACK_SIGNATURE:text(attack),
      DEFENSE_SIGNATURE:text(defense),
      HIT_SIGNATURE:text(hit),
      DEATH_SIGNATURE:text(death),
      SPECIAL_BODY_PART_SIGNATURE:text(specialBodyPart)
    }),
    importantCreatureRequiresNonGenericSignature:true
  });
}

export function createMotionDirectorPlan({
  platform='UNITY',bodyPlan='HUMANOID',rigProfile='HUMANOID',styleFamily='STYLIZED_FANTASY',
  motionCandidates=[],context={},layers={},skill={},pair=null,reaction={},recentMotionIds=[],
  transition=null,contactQa=null,gameplayEvent=null,procedural=null,group=null,multiActor=null,
  emotion=null,lod=null,lineage=null,runtimeSignals=[],robloxCharacterMotion=null,combat=null,studio={},styles=[],styleModifiers={},continuityTrace=null,
  career=null,monster=null,genre='ACTION_RPG'
}={}){
  const selector=selectContextMotion({
    candidates:motionCandidates,
    context:{...context,platform,bodyPlan,rigProfile,styleFamily},
    recentMotionIds
  });
  const selectedDNA=selector.selected?.dna||selector.selected||{BODY_PLAN:bodyPlan,RIG_PROFILE:rigProfile,STYLE_FAMILY:styleFamily,PLATFORM_VARIANT:platform};
  const composition=composeMotionStack({layers,dna:selectedDNA,styleVariant:deriveMotionStyleVariant({parentId:selectedDNA.MOTION_ID||selectedDNA.id,style:styleFamily,styles,modifiers:styleModifiers})});
  const careerMotion=career?createCommonCareerMotionLoadout({...career,platform,bodyPlan,rigProfile,styleFamily,genre:career.genre||genre}):null;
  const monsterMotion=monster?createCommonMonsterActionLoadout({...monster,platform,bodyPlan,rigProfile,styleFamily,genre:monster.genre||genre}):null;
  return Object.freeze({
    version:2,
    target:MOTION_DIRECTOR_TARGET,
    studioProduction:Object.freeze({...STUDIO_MOTION_PRODUCTION,targetPlatform:upper(platform)}),
    platform:upper(platform),
    motionDNA:createMotionDNA(selectedDNA),
    selector,
    composition,
    studioGrade:createStudioMotionActionProfile({
      platform,bodyPlan,
      actorClass:studio.actorClass||context.actorClass||'HUMANOID_NPC',
      archetype:studio.archetype||context.archetype||selectedDNA.SPECIES_OR_ARCHETYPE,
      weaponFamily:studio.weaponFamily||context.weaponFamily||selectedDNA.WEAPON_FAMILY||'UNARMED',
      weightClass:studio.weightClass||context.weightClass||selectedDNA.WEIGHT_CLASS||'STANDARD',
      combat:studio.combat!==false,mobile:studio.mobile!==false,
      limbCount:studio.limbCount||context.limbCount||2
    }),
    continuityAudit:continuityTrace?auditMotionContinuityTrace(continuityTrace):null,
    continuity:Object.freeze({
      startFromCurrentPoseAndVelocity:true,footPhaseAndContactAwareLocomotion:true,
      turnStartStopAndInterruptedRecoveryRequired:true,poseVelocityContinuityAtEveryTransition:true,
      idleLifeChannels:freezeList(['BREATHING','GAZE','BLINK','WEIGHT_SHIFT','HAND_TENSION']),
      secondaryMotionOrder:freezeList(['BODY_ACCELERATION','HEAD_AND_LIMBS','HAIR_CLOTH_STRAPS_EQUIPMENT','DAMPED_SETTLE']),
      compatibleAdditiveMasksRequired:true,styleProfile:composition.styleVariant?.profileKey||deriveMotionStyleVariant({style:styleFamily,styles}).profileKey,
      authoritativeActionWindowsAndRootMovementImmutable:true,
      measuredTransitionQa:transition?evaluateMotionTransition(transition).verdict:'UNVERIFIED',
      runtimeVerified:false
    }),
    careerMotion,monsterMotion,
    skillSequence:buildSkillMotionSequence(skill),
    reaction:createReactionMatch(reaction),
    pairMotion:pair?createPairMotionContract(pair):null,
    transition:transition?evaluateMotionTransition(transition):null,
    contactQa:contactQa?auditMotionContact(contactQa):null,
    researchAlgorithmSources:Object.freeze({
      rigAndMotion:'https://openaccess.thecvf.com/content/CVPR2026/html/Zhang_RigMo_Unifying_Rig_and_Motion_Learning_for_Generative_Animation_CVPR_2026_paper.html',
      neuralSkinning:'https://openaccess.thecvf.com/content/CVPR2026/html/Lei_PhysSkin_Real-Time_and_Generalizable_Physics-Based_Animation_via_Self-Supervised_Neural_Skinning_CVPR_2026_paper.html',
      composableAction:'https://openaccess.thecvf.com/content/CVPR2026/html/Jiang_MotionMaster_Generalizable_Text-Driven_Motion_Generation_and_Editing_CVPR_2026_paper.html',
      physicsTrace:'https://arxiv.org/abs/2605.14269',
      staticBalancePhysics:'https://openaccess.thecvf.com/content/ICCV2025/html/Li_Morph_A_Motion-free_Physics_Optimization_Framework_for_Human_Motion_Generation_ICCV_2025_paper.html',
      contactGuidance:'https://openaccess.thecvf.com/content/ICCV2025/html/Yang_SMGDiff_Soccer_Motion_Generation_using_Diffusion_Probabilistic_Models_ICCV_2025_paper.html',
      mocapReference:'https://www.deepmotion.com/animate-3d-api',
      autoPhysicsReference:'https://cascadeur.com/help/tools/physics_tools/autophysics',
      pbrMaterial:'https://arxiv.org/abs/2506.15442',
      modelInferenceRan:false,applied:'PAPER_INSPIRED_DETERMINISTIC_QA_ONLY'
    }),
    gameplayEventBinding:gameplayEvent?bindGameplayEventToMotion(gameplayEvent):null,
    proceduralMotion:procedural?createProceduralMotionProfile(procedural):null,
    groupMotion:group?createGroupMotionPlan(group):null,
    multiActorMotion:multiActor?createMultiActorMotionContract(multiActor):null,
    emotionIntent:emotion?createEmotionIntentLayer(emotion):null,
    motionLod:lod?selectMotionLod(lod):null,
    lineage:lineage?createMotionLineage(lineage):null,
    runtimeLearning:runtimeSignals?.length?buildRuntimeMotionLearningCandidate({platform,signals:aggregateRuntimeMotionSignals(runtimeSignals),samples:runtimeSignals}):null,
    robloxCharacterMotion:upper(platform)==='ROBLOX'?createRobloxCharacterMotionPlan({
      bodyPlan,rigProfile,motionCandidates,context,recentMotionIds,
      ...(robloxCharacterMotion||{})
    }):null,
    combatLoadout:combat?createDuelCombatMotionLoadout({platform,...combat}):null,
    systems:Object.freeze([
      'MOTION_DNA','COMPATIBILITY_GRAPH','BODY_LAYER_COMPOSER','CONTEXT_SELECTOR','MOTION_GRAMMAR',
      'REACTION_MATCHER','PAIR_MOTION','SPECIES_SIGNATURE','STYLE_MODIFIER','MOTION_MUTATION','VARIATION_MEMORY',
      'TRANSITION_DIRECTOR','POSE_MATCH_TRANSITION','MOTION_WARPING','AUTOMATIC_CONTACT_QA','COMBAT_CONTACT_SOLVER',
      'GAMEPLAY_EVENT_MOTION_BINDING','PROCEDURAL_MOTION_LAYER','PARTIAL_RAGDOLL','MOTION_AUDIO_SYNC',
      'GROUP_MOTION_DIRECTOR','MULTI_ACTOR_MOTION','EMOTION_INTENT_LAYER','MOTION_LOD','MOBILE_FRAME_BUDGET','MOTION_LINEAGE','RUNTIME_MOTION_LEARNING',
      ...(upper(platform)==='ROBLOX'?['ROBLOX_SMOOTH_CHARACTER_MOTION']:[]),
      ...(career?['COMMON_CAREER_MOTION_LIBRARY']:[]),
      ...(monster?['COMMON_SPECIES_ACTION_LIBRARY']:[]),
      ...(combat?['DUEL_COMBAT_MOTION_KIT']:[])
    ]),
    libraryGraphNodes:MOTION_LIBRARY_GRAPH_NODES,
    continuousExpansion:true,
    noArtificialCombinationCap:true,
    gameplayAuthority:false
  });
}


// [Vibe Web 3D] 승인된 GLB 원본 클립의 상체 트랙을 재사용해 이동/공격을 분리한다.
// 애니메이션을 임의 제작하거나 루트 이동·게임플레이 피해 상태를 변형하지 않는다.
export function createVibeUpperBodyAnimationClip(THREE,sourceClip){
  if(!sourceClip?.tracks?.length||typeof THREE?.AnimationClip!=='function')return null;
  const upper=sourceClip.tracks.filter(track=>
    /(?:spine|chest|clavicle|shoulder|upperarm|lowerarm|forearm|wrist|hand|neck|head)/i.test(track?.name||'')
    && !/(?:root|hips|pelvis)/i.test(track.name));
  if(!upper.length)return null; // 원본에 상체 본이 없으면 허위 모션을 생성하지 않는다.
  return new THREE.AnimationClip(sourceClip.name+'__upper',sourceClip.duration,upper.map(track=>track.clone()));
}

export function auditVibeAuthoredAnimationClips(clips=[],candidates={}){
  const available=(Array.isArray(clips)?clips:[]).map(clip=>String(clip?.name||'')).filter(Boolean);
  const names=new Set(available);
  const resolved={},missing=[];
  for(const [role,options] of Object.entries(candidates)){
    const source=(Array.isArray(options)?options:[options]).find(name=>names.has(name));
    if(source)resolved[role]=source;else missing.push(role);
  }
  return {available,resolved,missing,sourceClipCount:available.length,sourceVerified:missing.length===0};
}
