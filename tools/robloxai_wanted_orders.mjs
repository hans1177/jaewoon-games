// 파일명: tools/robloxai_wanted_orders.mjs
// [미등록 자산 자동 채우기 2026-12-23 오너 "자동입고 후 우선 미등록자산 채우기 자동연결"]
// 부족 자산 장부(assets-wanted.json + assets-wanted.auto.json)에서 이름이 정해진 3D 빈자리
// (inboxPath 가 assets/inbox/<Kind>/<이름>.glb)를 골라 로블록스 AI(generate_mesh) 주문 묶음을 만든다.
// 결과는 하베스트가 수거 → 질감 있으면 승인(RobloxAiModels) → AssetLoader 가 MareAssets/<Kind>/<이름> 으로 조립 → 게임이 이름으로 찾아 자동 배치.
// 이미 등록(AssetIds)됐거나 승인된 키는 건너뛴다. 하베스트는 이 묶음을 동작·다른 3D 보다 먼저 돌린다.
//   node tools/robloxai_wanted_orders.mjs
import fs from 'node:fs';
import path from 'node:path';
import { officialTail, TRI_CAP } from './robloxai_order_rules.mjs';
const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..');
const GAME = path.join(ROOT, 'roblox-games/mare-essentia');
const SCRIPTS = path.join(GAME, 'tools/devloop/studio-scripts');
const ORDERS = path.join(GAME, 'docs/assets/robloxai-wanted-orders.json');
const ERA = 'Age of Sail era (1500-1700)';
const KINDS = new Set(['Town', 'Animals', 'Relics', 'Naval', 'Cargo', 'Terrain', 'Interior', 'Castle']);
// 종류별 목표 높이(스터드)와 문장 꼬리
const HEIGHT = { Town: 22, Castle: 30, Interior: 4, Terrain: 10, Cargo: 2.5, Relics: 3, Naval: 6, Animals: 3 };
const TAIL = { Town: 'historically accurate architecture, complete building, game-ready', Animals: 'realistic animal, natural pose, game-ready',
  Relics: 'historical artifact, game-ready prop', Naval: 'historical ship part, game-ready', Cargo: 'trade goods prop, game-ready' };

// Split only top-level separators: a translated category or species label may contain middle dots.
function purposeFields(value) {
  const fields = [];
  let field = '', depth = 0;
  for (const ch of String(value || '')) {
    if (ch === '·' && depth === 0) {
      fields.push(field.trim()); field = ''; continue;
    }
    if (ch === '(' || ch === '（') depth++;
    if ((ch === ')' || ch === '）') && depth > 0) depth--;
    field += ch;
  }
  fields.push(field.trim());
  return fields.filter(Boolean);
}
const ANIMAL_DESCRIPTION = {
  sea_lion: 'true sea lion (eared seal, Otariidae), sleek brown fur, long tapered doglike muzzle, black nose, small visible external ear flaps, fine flexible whiskers, long flat front flippers, paired short rear flippers, closed mouth without protruding canines or tusks',
  eider: 'adult male common eider (Somateria mollissima), long straight wedge-shaped bill continuing the sloping forehead from near the crown to the tip, no rounded forehead or upturned spatula bill, black cap, white chest and back, black belly, pale green nape, greenish to yellow-orange bill, webbed feet',
  sea_bream: 'gilthead seabream (Sparus aurata), silver oval body, gold band between eyes, black patch above gill cover',
  anchovy: 'anchovy, slender silver fish, pointed snout and large mouth',
  skipjack: 'skipjack tuna, streamlined blue silver fish, dark longitudinal stripes on lower belly',
  eel: 'eel, long slender brown olive body, continuous dorsal and anal fins',
  silkworm: 'silkworm larva, cream segmented cylindrical body',
  cochineal: 'cochineal scale insect, small oval segmented body with pale wax coating',
  anaconda: 'green anaconda, olive scales with dark oval spots',
  octopus: 'common octopus, reddish brown skin, eight distinct sucker-lined arms',
  chameleon: 'chameleon, green scales, turret eyes, opposing toes and prehensile tail',
  sea_snake: 'banded sea krait, black and pale blue bands and flattened paddle tail',
  pearl_oyster: 'pearl oyster, partly open two hinged valves with iridescent inner nacre',
  manowar_jelly: 'Portuguese man-of-war colonial siphonophore, blue purple gas float and trailing tentacles',
};
function animalDescription(species, purpose) {
  const name = species.replace(/^(zoo|am|pac)_/, '');
  if (ANIMAL_DESCRIPTION[name]) return ANIMAL_DESCRIPTION[name];
  const fields = purposeFields(purpose);
  // The authored English descriptor is the third field, not the translated task label.
  const descriptor = fields[2] || '';
  if (/^지식카드 실물/.test(fields[0] || '') && /^[A-Za-z]/.test(descriptor)) {
    return descriptor.replace(/,?\s*rigged skeleton for animation\.?\s*$/i, '').trim();
  }
  return name.replace(/_/g, ' ');
}

const read = f => { try { return JSON.parse(fs.readFileSync(path.join(GAME, f), 'utf8')); } catch { return null; } };
const wanted = [...((read('assets-wanted.json') || {}).wanted || []), ...(read('assets-wanted.auto.json') || [])].filter(x => x && typeof x === 'object');
const ids = fs.readFileSync(path.join(GAME, 'src/ReplicatedStorage/Shared/AssetIds.luau'), 'utf8');
const ai = fs.readFileSync(path.join(GAME, 'src/ReplicatedStorage/Shared/RobloxAiModels.luau'), 'utf8');
const seen = new Set();
const orders = [];
const materialTownKeys = new Set();
for (const w of wanted) {
  if (!/^missing/.test(String(w.status || ''))) continue;
  const m = String(w.inboxPath || '').match(/^assets\/inbox\/(\w+)\/([a-z0-9_\-]+)\.glb$/);
  if (!m || !KINDS.has(m[1])) continue;
  const key = `${m[1]}/${m[2]}`;
  if (seen.has(key) || ids.includes(`"${key}"`) || ai.includes(`"${key}"`)) continue;
  seen.add(key);
  // purpose 예: "항구 자동 배치 · alexandria 알렉산드리아 · 대표 경관 완성형(4단계 이상) · 필요 슬롯 1개"
  const bits = String(w.purpose || '').split('·').map(s => s.trim()).filter(Boolean);
  const what = bits.slice(1, 3).join(', ') || m[2].replace(/_/g, ' ');
  const en = m[2].replace(/_/g, ' ');
  // Material-separated architectural components are not complete single-mesh buildings.
  const materialTown = m[1] === 'Town' && bits[0] === '재질 분리 신규 제작';
  if (materialTown) materialTownKeys.add(key);
  // Authored dimensions are width × depth × height; do not inflate a wall or lamp to 22 studs.
  const dimensions = materialTown ? what.match(/(\d+(?:\.\d+)?)\s*[x×]\s*(\d+(?:\.\d+)?)\s*[x×]\s*(\d+(?:\.\d+)?)\s*studs/i) : null;
  const wantedHeight = dimensions && Number(dimensions[3]) > 0 ? Number(dimensions[3]) : (HEIGHT[m[1]] || 4);
  const prompt = m[1] === 'Animals'
    ? `${animalDescription(m[2], w.purpose)}, realistic animal anatomy, natural unadorned wild animal, no clothing, hats, jewelry, accessories, humanoid or pirate costume, game-ready animal mesh, realistic proportions, ${officialTail(m[1], '', null, null, key)}`
    : materialTown
      ? `${en} (${what}), ${/\bc\.\s*1517\b/i.test(what) ? 'early Age of Sail, c.1517' : ERA}, historically accurate architectural asset, model only the named component or complete house as specified, physically distinct roof, wall, window and trim material regions where applicable, UV mapped, front facing -Z, upright and grounded at base, realistic proportions, under ${TRI_CAP.Town} triangles, opaque game-ready textures, no transparency cutouts, no extra scenery`
      : `${en} (${what}), ${ERA}, ${TAIL[m[1]] || 'game-ready prop'}, realistic proportions, ${officialTail(m[1], '', null, null, key)}`;
  orders.push({ key, kind: m[1], height: wantedHeight, prompt });
}
fs.writeFileSync(ORDERS, JSON.stringify({ schema: 1, note: '부족 자산 장부의 이름 있는 3D 빈자리 → 로블록스 AI 주문. 하베스트가 먼저 돌린다.', orders }, null, 1) + '\n');
for (const f of fs.readdirSync(SCRIPTS).filter(f => /^mare-robloxai-wanted-\d+\.json$/.test(f))) fs.unlinkSync(path.join(SCRIPTS, f));
const code = (key, h) => `-- [로블록스 AI 미등록 자산] ${key}\nlocal KEY="${key}"\nlocal ORIG=0\nlocal H=${h}\nlocal SS=game:GetService('ServerStorage') local HS=game:GetService('HttpService')\nlocal kids=workspace:GetChildren() local m=kids[#kids]\nif not (m and m:IsA('Model')) then return 'NO_MODEL' end\nfor _,o in ipairs(workspace:GetChildren()) do if o~=m and o:GetAttribute('RobloxAiShot') then o.Parent=SS end end\nm:SetAttribute('RobloxAiShot',true)\nlocal cf,size=m:GetBoundingBox() if size.Y>0.01 then m:ScaleTo(m:GetScale()*H/size.Y) end\ncf,size=m:GetBoundingBox() m:PivotTo(m:GetPivot()-cf.Position+Vector3.new(0,size.Y/2,0))\ncf,size=m:GetBoundingBox() local d=math.max(size.X,size.Y,size.Z)*1.15+2\nworkspace.CurrentCamera.CFrame=CFrame.lookAt(cf.Position+Vector3.new(d*0.75,d*0.35,${key.startsWith('Animals/') ? '-d*0.75' : 'd*0.75'}),cf.Position)\nlocal piv=m:GetPivot() local parts={} for _,p in ipairs(m:GetDescendants()) do if p:IsA('MeshPart') and #parts<16 then local rel=piv:ToObjectSpace(p.CFrame) local rx,ry,rz=rel:ToEulerAnglesXYZ() table.insert(parts,{mesh=p.MeshId,tex=p.TextureID,size={p.Size.X,p.Size.Y,p.Size.Z},pos={rel.X,rel.Y,rel.Z},rot={rx,ry,rz}}) end end\nreturn 'ROBLOX_AI_MODEL='..HS:JSONEncode({key=KEY,size={size.X,size.Y,size.Z},parts=parts})`;
let n = 0;
// Keep the prior partial batch intact: new architecture orders start a fresh batch,
// rather than entering an already-tried Studio run name.
const normalOrders = orders.filter(o=>!materialTownKeys.has(o.key));
const materialOrders = orders.filter(o=>materialTownKeys.has(o.key));
const batches = [normalOrders,materialOrders].flatMap(list => Array.from({length:Math.ceil(list.length/6)},(_,i)=>list.slice(i*6,i*6+6)));
for (const batch of batches) {
  const steps = [{ type: 'wait', ms: 20000 }];
  for (const o of batch) {
    steps.push({ type: 'mcp_tool', tool: 'generate_mesh', label: 'robloxai_wanted_' + o.key.replace('/', '_'), optional: true, timeoutMs: 300000, args: { segmentation: 'none' }, prompt: o.prompt });
    steps.push({ type: 'wait', ms: 2000 });
    steps.push({ type: 'luau', ctx: 'Edit', code: code(o.key, o.height) });
    steps.push({ type: 'wait', ms: 6000 });
    steps.push({ type: 'capture', name: 'wanted_' + o.key.replace('/', '_') });
  }
  fs.writeFileSync(path.join(SCRIPTS, `mare-robloxai-wanted-${String(++n).padStart(2, '0')}.json`), JSON.stringify(steps) + '\n');
}
// Explicit, isolated retry of the 31 actual visual holds from six reviewed Studio runs.
const ANIMAL_REWORK_KEYS = ['Animals/zoo_puffin','Animals/zoo_stork','Animals/zoo_sea_lion','Animals/zoo_eider','Animals/zoo_octopus','Animals/zoo_chameleon','Animals/zoo_crane','Animals/zoo_sea_snake','Animals/zoo_parrot','Animals/zoo_indian_elephant','Animals/zoo_pearl_oyster','Animals/zoo_koi','Animals/zoo_bird_paradise','Animals/zoo_cormorant','Animals/zoo_lobster_blue','Animals/zoo_skate','Animals/zoo_seahorse','Animals/zoo_blue_whale','Animals/zoo_manta','Animals/zoo_giant_clam','Animals/zoo_cuttlefish','Animals/zoo_sea_cucumber','Animals/zoo_nautilus','Animals/am_iguana','Animals/am_piranha','Animals/am_llama','Animals/am_manowar_jelly','Animals/am_lobster_spiny','Animals/pac_giant_tortoise','Animals/pac_humpback','Animals/pac_birdwing'];
const preRework = key => `local KEY="${key}"
for _, child in ipairs(workspace:GetChildren()) do
 if child:IsA("Model") then child:SetAttribute("MareAiReworkBefore", KEY) end
end
return "MareAiReworkBefore="..KEY`;
const guardedReworkCode = (key,h) => code(key,h).replace(
  "local kids=workspace:GetChildren() local m=kids[#kids]\nif not (m and m:IsA('Model')) then return 'NO_MODEL' end",
  `local candidates={}
for _, child in ipairs(workspace:GetChildren()) do
 if child:IsA("Model") then
  if child:GetAttribute("MareAiReworkBefore") ~= KEY and child:FindFirstChildWhichIsA("MeshPart",true) then table.insert(candidates,child) end
  if child:GetAttribute("MareAiReworkBefore")==KEY then child:SetAttribute("MareAiReworkBefore",nil) end
 end
end
if #candidates~=1 then return "REWORK_NO_UNIQUE_MODEL:"..#candidates end
local m=candidates[1]
m:SetAttribute("MareAiReworkKey",KEY)`);
const sideRework = key => `local KEY="${key}"
local m
for _,child in ipairs(workspace:GetChildren()) do
 if child:IsA("Model") and child:GetAttribute("MareAiReworkKey")==KEY then
  if m then return "REWORK_SIDE_AMBIGUOUS" end
  m=child
 end
end
if not m then return "REWORK_SIDE_MISSING" end
local cf,size=m:GetBoundingBox()
local d=math.max(size.X,size.Y,size.Z)*1.15+2
workspace.CurrentCamera.CFrame=CFrame.lookAt(cf.Position+Vector3.new(d,0,0),cf.Position)
return "MareAiReworkSide="..KEY`;
for (const [index,key] of ANIMAL_REWORK_KEYS.entries()) {
  const o=orders.find(row=>row.key===key);
  if (!o || !o.prompt.includes('no clothing, hats') || o.prompt.includes('Age of Sail')) continue;
  const label='robloxai_animal_rework_'+key.replace('/','_');
  const capture='animal_rework_'+key.replace('/','_');
  const after=guardedReworkCode(key,o.height);
  if (!after.includes('REWORK_NO_UNIQUE_MODEL')) throw Error('rework model selector not installed');
  // One asset per retry script: no duplicate generation of successfully audited siblings.
  const steps=[{type:'wait',ms:10000},{type:'luau',ctx:'Edit',code:preRework(key)},
    {type:'mcp_tool',tool:'generate_mesh',label,optional:true,timeoutMs:300000,args:{segmentation:'none'},prompt:o.prompt},
    {type:'wait',ms:2000},{type:'luau',ctx:'Edit',code:after},{type:'wait',ms:6000},{type:'capture',name:capture},
    {type:'luau',ctx:'Edit',code:sideRework(key)},{type:'wait',ms:2500},{type:'capture',name:capture+'_side'}];
  fs.writeFileSync(path.join(SCRIPTS,`mare-robloxai-animal-rework-${String(index+1).padStart(2,'0')}.json`),JSON.stringify(steps)+'\n');
}
console.log('ROBLOXAI_WANTED_ORDERS=' + JSON.stringify({ orders: orders.length, batches: n, keys: orders.map(o => o.key) }));
