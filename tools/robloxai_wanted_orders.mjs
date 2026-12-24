// 파일명: tools/robloxai_wanted_orders.mjs
// [미등록 자산 자동 채우기 2026-12-23 오너 "자동입고 후 우선 미등록자산 채우기 자동연결"]
// 부족 자산 장부(assets-wanted.json + assets-wanted.auto.json)에서 이름이 정해진 3D 빈자리
// (inboxPath 가 assets/inbox/<Kind>/<이름>.glb)를 골라 로블록스 AI(generate_mesh) 주문 묶음을 만든다.
// 결과는 하베스트가 수거 → 질감 있으면 승인(RobloxAiModels) → AssetLoader 가 MareAssets/<Kind>/<이름> 으로 조립 → 게임이 이름으로 찾아 자동 배치.
// 이미 등록(AssetIds)됐거나 승인된 키는 건너뛴다. 하베스트는 이 묶음을 동작·다른 3D 보다 먼저 돌린다.
//   node tools/robloxai_wanted_orders.mjs
import fs from 'node:fs';
import path from 'node:path';
import { officialTail } from './robloxai_order_rules.mjs';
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

const read = f => { try { return JSON.parse(fs.readFileSync(path.join(GAME, f), 'utf8')); } catch { return null; } };
const wanted = [...((read('assets-wanted.json') || {}).wanted || []), ...(read('assets-wanted.auto.json') || [])].filter(x => x && typeof x === 'object');
const ids = fs.readFileSync(path.join(GAME, 'src/ReplicatedStorage/Shared/AssetIds.luau'), 'utf8');
const ai = fs.readFileSync(path.join(GAME, 'src/ReplicatedStorage/Shared/RobloxAiModels.luau'), 'utf8');
const seen = new Set();
const orders = [];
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
  orders.push({ key, kind: m[1], height: HEIGHT[m[1]] || 4,
    // [공식 규칙] docs/ROBLOX_AI_USAGE.md — 정면·접지·삼각형 상한·질감 1장 자동 부착
    prompt: `${en} (${what}), ${ERA}, ${TAIL[m[1]] || 'game-ready prop'}, realistic proportions, ${officialTail(m[1], '', null, null, key)}` });
}
fs.writeFileSync(ORDERS, JSON.stringify({ schema: 1, note: '부족 자산 장부의 이름 있는 3D 빈자리 → 로블록스 AI 주문. 하베스트가 먼저 돌린다.', orders }, null, 1) + '\n');
for (const f of fs.readdirSync(SCRIPTS).filter(f => /^mare-robloxai-wanted-\d+\.json$/.test(f))) fs.unlinkSync(path.join(SCRIPTS, f));
const code = (key, h) => `-- [로블록스 AI 미등록 자산] ${key}\nlocal KEY="${key}"\nlocal ORIG=0\nlocal H=${h}\nlocal SS=game:GetService('ServerStorage') local HS=game:GetService('HttpService')\nlocal kids=workspace:GetChildren() local m=kids[#kids]\nif not (m and m:IsA('Model')) then return 'NO_MODEL' end\nfor _,o in ipairs(workspace:GetChildren()) do if o~=m and o:GetAttribute('RobloxAiShot') then o.Parent=SS end end\nm:SetAttribute('RobloxAiShot',true)\nlocal cf,size=m:GetBoundingBox() if size.Y>0.01 then m:ScaleTo(m:GetScale()*H/size.Y) end\ncf,size=m:GetBoundingBox() m:PivotTo(m:GetPivot()-cf.Position+Vector3.new(0,size.Y/2,0))\ncf,size=m:GetBoundingBox() local d=math.max(size.X,size.Y,size.Z)*1.15+2\nworkspace.CurrentCamera.CFrame=CFrame.lookAt(cf.Position+Vector3.new(d*0.75,d*0.35,d*0.75),cf.Position)\nlocal piv=m:GetPivot() local parts={} for _,p in ipairs(m:GetDescendants()) do if p:IsA('MeshPart') and #parts<16 then local rel=piv:ToObjectSpace(p.CFrame) local rx,ry,rz=rel:ToEulerAnglesXYZ() table.insert(parts,{mesh=p.MeshId,tex=p.TextureID,size={p.Size.X,p.Size.Y,p.Size.Z},pos={rel.X,rel.Y,rel.Z},rot={rx,ry,rz}}) end end\nreturn 'ROBLOX_AI_MODEL='..HS:JSONEncode({key=KEY,size={size.X,size.Y,size.Z},parts=parts})`;
let n = 0;
for (let i = 0; i < orders.length; i += 6) {
  const steps = [{ type: 'wait', ms: 20000 }];
  for (const o of orders.slice(i, i + 6)) {
    steps.push({ type: 'mcp_tool', tool: 'generate_mesh', label: 'robloxai_wanted_' + o.key.replace('/', '_'), optional: true, timeoutMs: 300000, args: { segmentation: 'none' }, prompt: o.prompt });
    steps.push({ type: 'wait', ms: 2000 });
    steps.push({ type: 'luau', ctx: 'Edit', code: code(o.key, o.height) });
    steps.push({ type: 'wait', ms: 6000 });
    steps.push({ type: 'capture', name: 'wanted_' + o.key.replace('/', '_') });
  }
  fs.writeFileSync(path.join(SCRIPTS, `mare-robloxai-wanted-${String(++n).padStart(2, '0')}.json`), JSON.stringify(steps) + '\n');
}
console.log('ROBLOXAI_WANTED_ORDERS=' + JSON.stringify({ orders: orders.length, batches: n, keys: orders.map(o => o.key) }));
