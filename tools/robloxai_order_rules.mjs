// 파일명: tools/robloxai_order_rules.mjs
// [로블록스 AI 주문 공식 규칙 2026-12-23 오너 "제작기에도 자동 적용, 로블 문서 제작 시"]
// 정본: roblox-games/mare-essentia/docs/ROBLOX_AI_USAGE.md (공식 문서 근거)
// - GenerationService: 크기·삼각형 상한을 주면 비율·품질이 안정되지만 크기는 근사치 → 생성 후 ScaleTo(제작기 스크립트가 이미 함)
// - Avatar Auto Setup 입력 규격: 정면 -Z, 좌우 대칭, 닫힌 메시, 질감 1장 베이크,
//   삼각형 한도 머리 4,000·팔/다리 각 1,248·몸통 1,750, 머리카락·수염 등은 몸과 분리
// 주문 문장 끝에 붙일 공통 꼬리를 만든다. 이미 같은 말이 있으면 중복하지 않는다.

// 종류별 삼각형 상한(원본 수치가 없을 때만 사용)
export const TRI_CAP = {
  hair: 4000, acc: 4000, outfit: 4000,
  Town: 6000, Castle: 6000, Naval: 6000, Interior: 3000, Terrain: 3000,
  Cargo: 2000, Relics: 2500, Animals: 5000, Monsters: 5000, Life: 3000,
};

const PEOPLE = {
  hair: 'separate hair accessory mesh only (no head, face or body), fits a standard Roblox R15 head, front facing -Z, symmetric',
  acc: 'separate rigid accessory mesh only (no head or body), fits a standard Roblox R15 head or body attachment, front facing -Z, symmetric',
  outfit: 'layered clothing mesh only (no body underneath), shaped to wrap a standard Roblox R15 humanoid in A-pose, front facing -Z, symmetric, closed watertight surfaces',
};

// kind: 'hair'|'acc'|'outfit'|'Town'|'Animals'|...  size: [x,y,z] 스터드(선택) tris: 원본 삼각형 수(선택)
// Species-specific rest poses prevent fish/insects being generated as upright humanoids.
// Canonical key only: do not infer from translated descriptions.
const AQUATIC = new Set(['sardine','anchovy','skipjack','eel','carp','sea_bream','sea_bass','yellow_croaker','herring','cod','cod_grand','mackerel','salmon','tuna','mahi','swordfish','flying_fish','koi','piranha']);
const MARINE_MAMMALS = new Set(['blue_whale','humpback','manatee_carib','manatee','narwhal','whale','dolphin']);
const RAYS = new Set(['skate','manta','ray','stingray']);
const BIRDS = new Set(['puffin','stork','eider','parrot','crane','bird_paradise','cormorant','tern']);
const BIVALVES = new Set(['pearl_oyster','giant_clam']);
const LOBSTERS = new Set(['lobster_blue','lobster_spiny','lobster']);
function animalPose(kind, key) {
  if (kind !== 'Animals') return null;
  const species = String(key || '').split('/').pop().replace(/^(zoo|am|pac)_/, '');
  if (AQUATIC.has(species)) return ['single connected fish body, horizontal neutral swimming pose, dorsal side up, snout facing -Z, no stand or water plane', 'tail straight behind body, fins separated and visible, no legs, no boat or other props'];
  if (MARINE_MAMMALS.has(species)) return ['single animal, horizontal neutral swimming pose, dorsal side up, head facing -Z', 'pectoral flippers separated from body, no legs, tail fluke or paddle free, no water plane, boat or props'];
  if (RAYS.has(species)) return ['single ray, flat horizontal neutral swimming pose, dorsal side up, head facing -Z', 'broad pectoral fins spread, long tail free, no legs, no water plane, boat or props'];
  if (species === 'seahorse') return ['single seahorse in natural upright swimming posture, head facing -Z, armored ringed trunk', 'free curved prehensile tail, small visible fins, no legs, no water plane or props'];
  if (species === 'sea_snake') return ['single connected sea krait, horizontal swimming pose, gentle uncoiled curvature, head facing -Z', 'flattened paddle tail free, no legs, no water plane, boat or props'];
  if (species === 'sea_lion') return ['single real sea lion in low neutral belly-down resting pose, natural raised tapered muzzle facing -Z, visible small external ears', 'two long separate foreflippers and paired hind flippers visible, no tusks, no walrus face, no human feet or legs, no rock, water plane or props'];
  if (species === 'octopus') return ['single octopus, mantle upright naturally with arm bases below, front facing -Z', 'eight sucker-lined arms gently spread without crossings, tips free, no legs, no water plane, rock or props'];
  if (species === 'cuttlefish') return ['single cuttlefish, horizontal neutral swimming pose, mantle behind head, head facing -Z', 'eight short arms and two distinct longer feeding tentacles, lateral mantle fins, no legs, no water plane or props'];
  if (species === 'nautilus') return ['single chambered nautilus, natural vertical spiral shell in neutral swimming pose, opening facing -Z', 'fine tentacles distinct at shell opening, no legs, no stand, water plane or props'];
  if (BIVALVES.has(species)) return ['single bivalve in natural resting orientation, partly open hinged shell and visible mantle', 'paired valves distinct for later articulation, no legs, no separate display base or props'];
  if (LOBSTERS.has(species)) return ['single lobster, horizontal anatomical resting pose, head facing -Z', 'walking legs, swimmerets, antennae and tail distinct; preserve species-specific claw anatomy, no water plane or props'];
  if (species === 'sea_cucumber') return ['single sea cucumber, natural horizontal elongated body, oral end facing -Z', 'tube feet and surface papillae, no paired legs, no stand, water plane or props'];
  if (species === 'manowar_jelly') return ['single man-of-war colony, gas float above, natural suspended orientation', 'long trailing tentacles separated without knots, no legs, no water plane, ship, stand or props'];
  if (species === 'eider') return ['single common eider with horizontal heavy sea-duck body in neutral resting posture on webbed feet, wedge forehead to bill facing -Z', 'both feet visible and separated, wings folded naturally against body with defined wing roots and visible tail, no spread or raised wings, no perch, water plane or props'];
  if (BIRDS.has(species)) return ['single identifiable bird, natural upright resting pose, head facing -Z', 'both feet visible and separated, wings slightly separated from torso for later rigging, tail feathers visible, no perch or props'];
  if (species === 'birdwing') return ['single birdwing butterfly, horizontal body, head facing -Z, four separated wings spread symmetrically in neutral flight pose', 'six distinct legs and two antennae, no flower, stand or props'];
  if (species === 'chameleon' || species === 'iguana') return ['single reptile in natural low quadrupedal rest pose, head facing -Z', 'four distinct feet, tail gently curved and free with no crossings, no branch, rock or props'];
  if (species === 'giant_tortoise') return ['single tortoise grounded naturally, shell dorsal side up, head facing -Z', 'four distinct feet, extended visible neck, tail free, no pedestal or props'];
  if (species === 'anaconda' || species === 'python' || species === 'snake') return ['single connected snake body, horizontal uncoiled neutral pose with gentle curvature, head facing -Z, belly grounded', 'tail free, no legs, no pedestal or props'];
  if (species === 'honeybee') return ['single bee, natural horizontal body, head facing -Z, six distinct legs and four separated wings in neutral flight pose', 'three body segments, two antennae, no hive or props'];
  if (species === 'silkworm') return ['single silkworm larva, pale segmented cylindrical body on a horizontal belly, head facing -Z', 'short true legs and abdominal prolegs, straight or gently curved neutral crawling pose, no leaf or pedestal'];
  if (species === 'cochineal') return ['single cochineal scale insect, flattened oval segmented body, natural low horizontal pose', 'short legs, no giant wings, no cactus or pedestal'];
  return null;
}

export function officialTail(kind, prompt = '', size = null, tris = null, key = '') {
  const p = String(prompt).toLowerCase();
  const bits = [];
  const people = PEOPLE[kind];
  const pose = animalPose(kind, key);
  bits.push(people || (pose ? pose[0] : 'single connected model, front facing -Z, upright, grounded at the base'));
  // [뼈대 기본 2026-12-24 오너 "동물·몬스터는 뼈대 기본"] 자동 리그(템플릿 뼈대 맞춤)가 되도록 자세를 고정한다.
  if (pose) bits.push(pose[1]);
  else if (kind === 'Animals' || kind === 'Monsters') bits.push('neutral standing pose for auto-rigging: legs straight and separated, tail and limbs not touching the body, mouth closed, no base or ground plate');
  if (size && !/\bunits\b|\bstuds\b/.test(p)) bits.push(`about ${size.map(v => Number(v).toFixed(2)).join(' x ')} studs`);
  if (!/triangles/.test(p)) {
    const cap = tris ? Math.max(800, Math.round(tris * 1.2 / 100) * 100) : (TRI_CAP[kind] || 4000);
    bits.push(`under ${Math.min(cap, TRI_CAP[kind] || cap)} triangles`);
  }
  if (!/single baked texture/.test(p)) bits.push('single baked color texture, no transparency cutouts');
  return bits.join(', ');
}
