// 파일명: tools/robloxai_life_orders.mjs
// [생활 콘텐츠 3D 연출 2026-12-23 오너 "생활컨텐츠 시각적 오브젝트 제작 3디 연출 자산 필요"]
// 조업·요리·사냥·공방·농사·과수원·목장 새 소품(Life/*)과 생활 동작을 로블록스 AI 주문으로 만든다.
// 새 자산이라 원래 자산(ORIG)이 없다 → 크기는 주문의 목표 높이로 맞춘다. 결과는 후보(robloxai-model-candidates.json)로만 쌓인다.
//   node tools/robloxai_life_orders.mjs
import fs from 'node:fs';
import path from 'node:path';
const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..');
const GAME = path.join(ROOT, 'roblox-games/mare-essentia');
const SCRIPTS = path.join(GAME, 'tools/devloop/studio-scripts');
const ERA = 'Age of Sail era (1500-1700)';
// [그룹, 키, 설명, 높이(스터드)]  튜토리얼에 먼저 나오는 순서
const P = [
  ['fishing', 'fishing_net_spread', 'a large hand-woven fishing net spread out with cork floats and lead weights', 0.6],
  ['fishing', 'fishing_net_bundle', 'a bundled wet fishing net with cork floats', 1.2],
  ['fishing', 'fishing_rod', 'a long wooden fishing rod with line and hook', 5],
  ['fishing', 'lobster_pot', 'a wicker lobster trap pot', 1.5],
  ['fishing', 'fish_crate', 'a wooden crate full of fresh fish on ice', 1.4],
  ['fishing', 'salt_barrel', 'an open wooden barrel of salted fish with coarse salt', 2.5],
  ['fishing', 'fish_drying_rack', 'a wooden drying rack with split cod hanging to dry', 5],
  ['fishing', 'fish_cod', 'a single large Atlantic cod fish', 1.2],
  ['fishing', 'fish_herring', 'a small bundle of silver herring fish', 0.6],
  ['fishing', 'fish_tuna', 'a single large tuna fish', 2.4],
  ['fishing', 'oyster_basket', 'a woven basket of oysters', 1],
  ['cooking', 'hearth_stove', 'a stone tavern cooking hearth with fire and iron hook', 5],
  ['cooking', 'iron_cauldron', 'a black iron cooking cauldron with bubbling stew', 2],
  ['cooking', 'cutting_board', 'a wooden cutting board with a knife and chopped vegetables', 0.4],
  ['cooking', 'spice_jars', 'a group of clay spice jars', 1],
  ['cooking', 'dish_salt_fish', 'a plate of salted fish with olive oil, Portuguese tavern dish', 0.5],
  ['cooking', 'dish_fish_porridge', 'a bowl of rice porridge with fish, Korean dish', 0.5],
  ['cooking', 'dish_pepper_curry', 'a bowl of peppery fish curry with rice, Malabar dish', 0.5],
  ['cooking', 'dish_cocoa_maize', 'steamed corn tamales with cocoa sauce on a clay plate', 0.5],
  ['cooking', 'dish_tea_fish', 'a steamed fish on tea leaves in a bamboo steamer, Cantonese dish', 0.6],
  ['cooking', 'dish_cheese_soup', 'a bowl of milk and cheese soup with bread, Dutch dish', 0.5],
  ['cooking', 'dish_wine_fish', 'a clay pot of fish stewed in wine, French dish', 0.6],
  ['cooking', 'dish_pickled_fish', 'a plate of pickled herring with rye bread, Danish dish', 0.4],
  ['cooking', 'dish_saffron_rice', 'a copper tray of golden saffron rice pilaf, Ottoman dish', 0.5],
  ['cooking', 'dish_rice_ball', 'salted fish rice balls on a wooden tray, Japanese dish', 0.4],
  ['hunting', 'hunting_bow', 'a wooden hunting longbow with arrow quiver', 4.5],
  // [사냥·조업 도구 2026-12-24 오너 "그물·작살·활·석궁·총 표현 허접"] 1인칭 손에 드는 도구
  ['hunting', 'hunting_musket', 'a 16th century matchlock arquebus musket with wooden stock and brass fittings, held horizontally', 1.2],
  ['hunting', 'hunting_crossbow', 'a medieval wooden hunting crossbow with steel bow arms and a loaded bolt, held horizontally', 1],
  ['hunting', 'hunting_longbow_drawn', 'a wooden longbow held vertically with an arrow nocked on the string', 4.5],
  ['fishing', 'whaling_harpoon', 'a long wooden whaling harpoon with iron barbed head and coiled rope tied to it', 6],
  ['fishing', 'cast_net_throw', 'a round hand-thrown cast net spread open in the air with lead weights around the edge', 0.5],
  ['hunting', 'snare_trap', 'a rope snare trap on a wooden stake', 1],
  ['hunting', 'animal_tracks', 'a flat patch of mud with deer hoof tracks', 0.2],
  ['hunting', 'hide_rack', 'a wooden frame stretching an animal hide to dry', 5],
  ['hunting', 'smoking_rack', 'a meat smoking rack over a small fire', 4],
  ['workshop', 'glass_furnace', 'a Venetian glassblowing furnace with glowing opening', 6],
  ['workshop', 'weaving_loom', 'a wooden weaving loom with half-woven cloth', 6],
  ['workshop', 'tanning_vat', 'a wooden tanning vat with leather hides', 3],
  ['workshop', 'pottery_kiln', 'a brick pottery kiln with ceramic vases', 6],
  ['workshop', 'potters_wheel', 'a wooden potter wheel with a clay pot', 3],
  ['workshop', 'lacquer_bench', 'a Japanese lacquer workbench with lacquered boxes', 2.5],
  ['workshop', 'copper_still', 'a copper distillation still', 4],
  ['workshop', 'cloth_bolts', 'a stack of colored cloth bolts', 2],
  ['workshop', 'glassware_set', 'a set of fine Venetian glass goblets', 0.8],
  ['farming', 'wooden_plow', 'a wooden ox plow', 3],
  ['farming', 'seed_sack', 'an open burlap sack of seed grain', 1.5],
  ['farming', 'water_bucket', 'a wooden water bucket with a dipper', 1.2],
  ['farming', 'crop_sprout', 'a small patch of green crop sprouts in tilled soil', 0.6],
  ['farming', 'crop_growing', 'a patch of half-grown wheat in tilled soil', 2],
  ['farming', 'crop_ripe', 'a patch of ripe golden wheat ready to harvest', 3.5],
  ['farming', 'hay_bale', 'a stack of tied straw sheaves', 3],
  ['farming', 'scarecrow', 'a rustic scarecrow with straw hat', 6],
  ['orchard', 'fruit_tree_blossom', 'an apple tree in spring blossom', 14],
  ['orchard', 'fruit_tree_ripe', 'an apple tree heavy with red apples', 14],
  ['orchard', 'orchard_ladder', 'a tall wooden orchard ladder', 9],
  ['orchard', 'fruit_basket', 'a wicker basket full of apples', 1.2],
  ['orchard', 'grape_trellis', 'a wooden grape vine trellis with purple grapes', 6],
  ['orchard', 'wine_press', 'a wooden screw wine press', 5],
  ['ranch', 'wooden_fence', 'a section of rustic split-rail wooden fence', 3.5],
  ['ranch', 'feed_trough', 'a wooden animal feed trough with hay', 1.5],
  ['ranch', 'hay_stack', 'a large round haystack', 6],
  ['ranch', 'wool_pile', 'a pile of freshly sheared sheep wool', 1.2],
  ['ranch', 'milk_pail', 'a wooden milk pail with a milking stool', 1.2],
  ['ranch', 'chicken_coop', 'a small wooden chicken coop with nesting box', 4],
];
const M = [
  ['gut_fish', 'cleaning and gutting a fish on a table with a knife, loopable'],
  ['hang_fish', 'reaching up to hang fish on a drying rack, loopable'],
  ['net_throw', 'throwing a fishing net overhand from a boat'],
  ['bow_shoot', 'drawing a longbow and releasing an arrow, then lowering the bow'],
  ['set_trap', 'kneeling and setting a snare trap on the ground'],
  ['track_kneel', 'kneeling to inspect animal tracks on the ground, looking around'],
  ['plow_push', 'pushing a heavy plow forward while walking slowly, loopable'],
  ['pick_fruit', 'reaching up to pick fruit from a tree branch and putting it in a basket, loopable'],
  ['prune_branch', 'cutting tree branches with shears at chest height, loopable'],
  ['grape_stomp', 'stomping grapes in a vat, stepping in place, loopable'],
  ['shear_sheep', 'bending over and shearing wool with hand shears, loopable'],
  ['feed_scatter', 'scattering feed from a bag with one hand, loopable'],
  ['herd_staff', 'walking slowly while waving a shepherd staff to herd animals, loopable'],
  ['glass_blow', 'blowing into a long glassblowing pipe and turning it, loopable'],
  ['scrape_hide', 'scraping an animal hide on a frame with a two-handed tool, loopable'],
  ['chop_board', 'chopping food on a cutting board with a knife, loopable'],
  ['stir_pot', 'stirring a large cooking pot with a ladle, loopable'],
  ['light_fire', 'crouching and blowing on a small fire to light it'],
  ['serve_plate', 'carrying a plate forward with both hands and setting it down on a table'],
  ['taste_spoon', 'tasting food from a spoon and nodding happily'],
  ['eat_bowl', 'sitting and eating from a bowl with a spoon, loopable'],
  ['hoe_till', 'tilling soil with a hoe, loopable'],
  ['hammer_anvil', 'hammering metal on an anvil, loopable'],
  ['carry_basket', 'walking while carrying a heavy basket on the hip, loopable'],
];
const ORDERS = path.join(GAME, 'docs/assets/robloxai-life-orders.json');
fs.writeFileSync(ORDERS, JSON.stringify({ schema: 1, note: '생활 콘텐츠 새 3D 소품(Life/*) 로블록스 AI 주문. 후보로만 쌓이고 게임 연결은 별도.',
  props: P.map(([group, key, desc, h]) => ({ key: 'Life/' + key, group, height: h, prompt: `${desc}, ${ERA}, game-ready prop, realistic proportions, under 4000 triangles` })) }, null, 1) + '\n');
// 메시 묶음 (6개씩)
for (const f of fs.readdirSync(SCRIPTS).filter(f => /^mare-robloxai-life-\d+\.json$/.test(f))) fs.unlinkSync(path.join(SCRIPTS, f));
const code = (key, h) => `-- [로블록스 AI 생활 소품] ${key}\nlocal KEY="${key}"\nlocal ORIG=0\nlocal H=${h}\nlocal SS=game:GetService('ServerStorage') local HS=game:GetService('HttpService')\nlocal kids=workspace:GetChildren() local m=kids[#kids]\nif not (m and m:IsA('Model')) then return 'NO_MODEL' end\nfor _,o in ipairs(workspace:GetChildren()) do if o~=m and o:GetAttribute('RobloxAiShot') then o.Parent=SS end end\nm:SetAttribute('RobloxAiShot',true)\nlocal cf,size=m:GetBoundingBox() if size.Y>0.01 then m:ScaleTo(m:GetScale()*H/size.Y) end\ncf,size=m:GetBoundingBox() m:PivotTo(m:GetPivot()-cf.Position+Vector3.new(0,size.Y/2,0))\ncf,size=m:GetBoundingBox() local d=math.max(size.X,size.Y,size.Z)*1.15+2\nworkspace.CurrentCamera.CFrame=CFrame.lookAt(cf.Position+Vector3.new(d*0.75,d*0.35,d*0.75),cf.Position)\nlocal piv=m:GetPivot() local parts={} for _,p in ipairs(m:GetDescendants()) do if p:IsA('MeshPart') and #parts<16 then local rel=piv:ToObjectSpace(p.CFrame) local rx,ry,rz=rel:ToEulerAnglesXYZ() table.insert(parts,{mesh=p.MeshId,tex=p.TextureID,size={p.Size.X,p.Size.Y,p.Size.Z},pos={rel.X,rel.Y,rel.Z},rot={rx,ry,rz}}) end end\nreturn 'ROBLOX_AI_MODEL='..HS:JSONEncode({key=KEY,size={size.X,size.Y,size.Z},parts=parts})`;
let lb = 0;
for (let i = 0; i < P.length; i += 6) {
  const steps = [{ type: 'wait', ms: 20000 }];
  for (const [group, key, desc, h] of P.slice(i, i + 6)) {
    steps.push({ type: 'mcp_tool', tool: 'generate_mesh', label: 'robloxai_life_' + key, optional: true, timeoutMs: 300000, args: { segmentation: 'none' }, prompt: `${desc}, ${ERA}, game-ready prop, realistic proportions, under 4000 triangles` });
    steps.push({ type: 'wait', ms: 2000 });
    steps.push({ type: 'luau', ctx: 'Edit', code: code('Life/' + key, h) });
    steps.push({ type: 'wait', ms: 6000 });
    steps.push({ type: 'capture', name: 'life_' + key });
  }
  fs.writeFileSync(path.join(SCRIPTS, `mare-robloxai-life-${String(++lb).padStart(2, '0')}.json`), JSON.stringify(steps) + '\n');
}
// 동작: 기존 주문서에 없는 것만 더하고 묶음(6개씩) 생성
const MO = path.join(GAME, 'docs/assets/robloxai-motion-orders.json');
const mo = JSON.parse(fs.readFileSync(MO, 'utf8'));
const have = new Set(mo.orders.map(o => o.id));
const added = M.filter(([id]) => !have.has(id));
for (const [id, prompt] of added) mo.orders.push({ id, prompt });
fs.writeFileSync(MO, JSON.stringify(mo, null, 1) + '\n');
let mb = fs.readdirSync(SCRIPTS).filter(f => /^mare-robloxai-motion-\d+\.json$/.test(f)).length;
for (let i = 0; i < added.length; i += 6) {
  const steps = [{ type: 'wait', ms: 20000 }];
  for (const [id, prompt] of added.slice(i, i + 6)) {
    steps.push({ type: 'mcp_tool', tool: 'generate_animation', label: 'motion_' + id, optional: true, timeoutMs: 300000, prompt });
    steps.push({ type: 'wait', ms: 2000 });
  }
  fs.writeFileSync(path.join(SCRIPTS, `mare-robloxai-motion-${String(++mb).padStart(2, '0')}.json`), JSON.stringify(steps) + '\n');
}
console.log('ROBLOXAI_LIFE_ORDERS=' + JSON.stringify({ props: P.length, meshBatches: lb, motionsAdded: added.length }));
