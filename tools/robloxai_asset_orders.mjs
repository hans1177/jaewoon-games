// 파일명: tools/robloxai_wardrobe_orders.mjs
// [로블록스 AI 주문서 2026-12-23 오너 "모든 복장 악세 헤어도 수치에 맞게 제작"]
// 등록된 복장(outfit_)·헤어(hair_)·악세(acc_)의 원본 GLB에서 실제 크기(경계 상자)와 삼각형 수를 읽어
// 로블록스 AI(Studio generate_mesh) 주문 문장을 만들고, 6개씩 묶은 Studio 검사 스크립트를 쓴다.
// 결과물은 바이브 제작기 결과와 비교 채점하는 후보일 뿐이며, 등록·교체는 하지 않는다.
//   node tools/robloxai_wardrobe_orders.mjs            # 주문서 + 스크립트 생성
import fs from 'node:fs';
import path from 'node:path';
import { officialTail } from './robloxai_order_rules.mjs';

const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..');
const GAME = path.join(ROOT, 'roblox-games/mare-essentia');
const reg = JSON.parse(fs.readFileSync(path.join(GAME, 'assets-registered.json'), 'utf8')).assets;
const OUT = path.join(GAME, 'docs/assets/robloxai-asset-orders.json');
const SCRIPT_DIR = path.join(GAME, 'tools/devloop/studio-scripts');
const BATCH = 6;

// GLB 의 POSITION min/max 와 삼각형 수만 읽는다(형태 변경 없음).
function glbStats(file) {
  const b = fs.readFileSync(file);
  if (b.readUInt32LE(0) !== 0x46546c67) return null;
  const len = b.readUInt32LE(12);
  const json = JSON.parse(b.subarray(20, 20 + len).toString('utf8'));
  const lo = [Infinity, Infinity, Infinity], hi = [-Infinity, -Infinity, -Infinity];
  let tris = 0;
  for (const mesh of json.meshes || []) for (const prim of mesh.primitives || []) {
    const pos = json.accessors?.[prim.attributes?.POSITION];
    if (pos?.min && pos?.max) for (let i = 0; i < 3; i++) { lo[i] = Math.min(lo[i], pos.min[i]); hi[i] = Math.max(hi[i], pos.max[i]); }
    const count = prim.indices !== undefined ? json.accessors?.[prim.indices]?.count : pos?.count;
    if ((prim.mode ?? 4) === 4 && count) tris += Math.floor(count / 3);
  }
  if (!Number.isFinite(lo[0])) return null;
  return {size: hi.map((v, i) => +(v - lo[i]).toFixed(3)), tris};
}

const words = {
  male: "men's", female: "women's",
  apron: 'work apron', coat: 'long coat', doublet: 'doublet', cloak: 'cloak', robe: 'robe', vest: 'vest', shirt: 'shirt',
  dress: 'dress', kimono: 'kimono', hanbok: 'hanbok', armor: 'armor', cuirass: 'breastplate', tunic: 'tunic', sash: 'sash',
  ponytail: 'ponytail', braid: 'braided', bun: 'hair bun', topknot: 'topknot', long: 'long', short: 'short', curly: 'curly', wig: 'powdered wig',
  hat: 'hat', tricorn: 'tricorn hat', turban: 'turban', feather: 'feathered', crown: 'crown', helmet: 'helmet', gat: 'Korean gat hat',
  guanmao: 'Chinese official hat', ring: 'ring', necklace: 'necklace', earring: 'earring', belt: 'belt', sword: 'sword', pouch: 'pouch',
};
const cultures = {
  china: 'Ming Chinese', korea: 'Joseon Korean', japan: 'Edo Japanese', spain: 'Spanish', england: 'English', france: 'French',
  ottoman: 'Ottoman', venice: 'Venetian', dutch: 'Dutch', india: 'Mughal Indian', arab: 'Arab', africa: 'West African', portugal: 'Portuguese',
  wafrica: 'West African', swahili: 'Swahili coast', nordic: 'Scandinavian', desert: 'North African desert', malabar: 'Malabar Indian',
  edo: 'Edo Japanese', seville: 'Spanish', iberia: 'Iberian', hanse: 'Hanseatic German', aztec: 'Aztec', inca: 'Inca', caribbean: 'Caribbean',
};

// [1517 Joseon] Retain the exact registered-size budget; prompt silhouette, not later fashion.
const KOREA_1517 = {
  "People/acc_korea_gat": "Early Joseon Korea circa 1517 black heungnip (gat), low tapered cylindrical crown with broad flat circular woven bamboo brim, subtle black horsehair appearance, thin chin cord if modeled, no tall top hat, no western fedora, no wide late-19th-century brim. Circular brim width and depth each about 2.6 times total height",
  "People/acc_korea_sakkat": "Early Joseon Korea circa 1517 rural sakkat, simple shallow CONICAL woven bamboo/straw rain hat, broad circular brim sloping continuously to a single pointed apex, no separate raised cylindrical crown, no flat western hat brim, muted natural straw tone. Width and depth each about 2.6 times total height",
  "People/hair_korea_male": "Early Joseon Korea circa 1517 adult male sangtu topknot hair accessory: dark full-scalp parted/swept hair gathered neatly into compact tied crown topknot, restrained profile, no shaved chonmage, no western curls, no head/face or hat included",
  "People/hair_korea_female": "Early Joseon Korea circa 1517 adult woman hair accessory: dark smoothly parted hair gathered into restrained low tied braid/updo, natural scalp coverage, no elaborate later-era gache, no western crown or loose bangs, no head/face or clothing included",
  "People/outfit_korea_vest_male": "Early Joseon Korea circa 1517 male jeogori upper-body garment torso component, loose straight-sided wrap front with crossed collar and restrained tie, plain ivory/pale muted blue cotton or hemp appearance, straight waist-to-upper-thigh hem, no western waistcoat lapels or buttons, no armor, no mannequin or full body, fitting separate body and sleeves",
  "People/outfit_korea_vest_female": "Early Joseon Korea circa 1517 female long loose waist-covering jeogori upper-body garment torso component, straight generous silhouette with crossed collar, distinct restrained collar facing and tie, muted pale blue-green or off-white textile, no short exposed-midriff late-Joseon jacket, no western bodice, no armor, no mannequin, no skirt mesh, fitting separate body and sleeves"
};

function promptFor(key, kind, stats) {
  const tokens = key.split('/')[1].replace(/^(outfit|hair|acc|zoo|am|pac|discovery|official)_/, '').replace(/_?[0-9a-f]{8}$/, '').split(/[_-]+/).filter(t => !/^(bld|v\d|r\d|\d+)$/.test(t));
  const culture = tokens.map(t => cultures[t]).find(Boolean) || '17th century European';
  const desc = tokens.map(t => words[t] || (cultures[t] ? '' : t)).filter(Boolean).join(' ').replace(/^(\S+) \1\b/, '$1');
  const slot = kind === 'hair' ? 'hair accessory for a humanoid avatar head'
    : kind === 'acc' ? 'accessory for a humanoid avatar' : kind === 'outfit' ? 'clothing for a humanoid avatar body' : GROUP_SLOT[kind];
  const size = stats ? `, about ${stats.size.map(v => v.toFixed(2)).join(' x ')} units` : '';
  const budget = stats?.tris ? `, under ${Math.max(800, Math.round(stats.tris * 1.2 / 100) * 100)} triangles` : '';
  const regional = KOREA_1517[key];
  const base = regional ? `${regional}, ${slot}${size}${budget}, game-ready, realistic proportions`
    : `${culture} ${desc}, Age of Sail era (1500-1700), ${slot}${size}${budget}, game-ready, realistic proportions`;
  // [공식 규칙] docs/ROBLOX_AI_USAGE.md — Auto Setup 입력 규격·크기·삼각형 상한 자동 부착
  return `${base}, ${officialTail(kind, base, null, stats?.tris || null, key)}`;
}

// [모든 3D 자산 2026-12-23 오너 "교역품 무기 등 기존 모든 3D 자산"] 원화(2D 그림: CardArt·Portraits·Menu·Goods 아이콘·Materials)는 제외.
const GROUP_SLOT = {
  Town: 'game-ready building or town prop', Naval: 'game-ready sailing ship or ship part, accurate rigging',
  Terrain: 'game-ready nature or terrain prop', Cargo: 'game-ready trade goods cargo prop (crates, barrels, sacks, bales)',
  Animals: 'game-ready animal, realistic anatomy', Relics: 'game-ready historical weapon or relic prop',
  Castle: 'game-ready castle or fortification piece', Interior: 'game-ready interior furniture prop', Monsters: 'game-ready creature',
};
const onlyGroup = process.argv.includes('--group') ? process.argv[process.argv.indexOf('--group') + 1] : null;
const orders = [];
for (const [key, row] of Object.entries(reg)) {
  const group = key.split('/')[0];
  const wm = key.match(/^People\/(outfit|hair|acc)_/);
  const m = wm ? wm : (GROUP_SLOT[group] ? [null, group] : null);
  if (!m || (onlyGroup && (wm ? 'People' : group) !== onlyGroup)) continue;
  const src = row.source && !/^https?:/.test(row.source) ? path.join(ROOT, row.source) : null;
  const stats = src && src.endsWith('.glb') && fs.existsSync(src) ? glbStats(src) : null;
  orders.push({key, kind: m[1], size: stats?.size || null, tris: stats?.tris || null, prompt: promptFor(key, m[1], stats)});
}
orders.sort((a, b) => a.kind.localeCompare(b.kind) || a.key.localeCompare(b.key));
fs.mkdirSync(path.dirname(OUT), {recursive: true});
fs.writeFileSync(OUT, JSON.stringify({schema: 1, note: '로블록스 AI 비교 제작 주문서(등록·교체 아님)', orders}, null, 1) + '\n');

// Studio 스크립트: 6개씩 생성 → 원점 단독 배치 → 가까이 촬영 → 부품 기록.
const focus = "local SS=game:GetService('ServerStorage') local HS=game:GetService('HttpService')\n"
  + "local kids=workspace:GetChildren() local m=kids[#kids]\nif not (m and m:IsA('Model')) then return 'NO_MODEL' end\n"
  + "for _,o in ipairs(workspace:GetChildren()) do if o~=m and o:GetAttribute('RobloxAiShot') then o.Parent=SS end end\n"
  + "m:SetAttribute('RobloxAiShot',true)\nlocal cf,size=m:GetBoundingBox() m:PivotTo(m:GetPivot()-cf.Position+Vector3.new(0,size.Y/2,0))\n"
  + "local orig=nil if ORIG and ORIG>0 then local okL,c=pcall(function() return game:GetService('InsertService'):LoadAsset(ORIG) end) if okL and c then local om=c:FindFirstChildWhichIsA('Model') or c local okE,e=pcall(function() return om:GetExtentsSize() end) if okE then orig=e end c:Destroy() end end\n"
  + "cf,size=m:GetBoundingBox() if orig and size.Y>0.01 then m:ScaleTo(m:GetScale()*orig.Y/size.Y) m:PivotTo(m:GetPivot()-m:GetBoundingBox().Position+Vector3.new(0,orig.Y/2,0)) end\n"
  // [방향 맞춤] 생성본의 가로·세로(X·Z) 길이 순서가 원본과 다르면 90도 돌려 원본과 같은 방향으로 둔다 (복장·모자 착용 방향).
  + "cf,size=m:GetBoundingBox() if orig and ((size.X>size.Z)~=(orig.X>orig.Z)) and math.abs(orig.X-orig.Z)>0.05*math.max(orig.X,orig.Z) then m:PivotTo(m:GetPivot()*CFrame.Angles(0,math.pi/2,0)) end\n"
  + "cf,size=m:GetBoundingBox() local d=math.max(size.X,size.Y,size.Z)*1.15+2\n"
  + "workspace.CurrentCamera.CFrame=CFrame.lookAt(cf.Position+Vector3.new(d*0.75,d*0.35,d*0.75),cf.Position)\n"
  + "local piv=m:GetPivot() local parts={} for _,p in ipairs(m:GetDescendants()) do if p:IsA('MeshPart') and #parts<16 then local rel=piv:ToObjectSpace(p.CFrame) local rx,ry,rz=rel:ToEulerAnglesXYZ() table.insert(parts,{mesh=p.MeshId,tex=p.TextureID,size={p.Size.X,p.Size.Y,p.Size.Z},pos={rel.X,rel.Y,rel.Z},rot={rx,ry,rz}}) end end\n"
  + "return 'ROBLOX_AI_MODEL='..HS:JSONEncode({key=KEY,size={size.X,size.Y,size.Z},orig=orig and {orig.X,orig.Y,orig.Z} or nil,parts=parts})";
let batches = 0;
const byGroup = {};
for (const o of orders) (byGroup[o.kind === 'outfit' || o.kind === 'hair' || o.kind === 'acc' ? 'wardrobe' : o.kind.toLowerCase()] ||= []).push(o);
for (const f of fs.readdirSync(SCRIPT_DIR)) if (/^mare-robloxai-(wardrobe|town|naval|terrain|cargo|animals|relics|castle|interior|monsters)-\d+\.json$/.test(f)) fs.rmSync(path.join(SCRIPT_DIR, f));
for (const [gname, list] of Object.entries(byGroup)) for (let i = 0, n = 0; i < list.length; i += BATCH) {
  const steps = [{type: 'wait', ms: 20000}];
  for (const o of list.slice(i, i + BATCH)) {
    const tag = o.key.split('/')[1].slice(0, 40);
    steps.push({type: 'mcp_tool', tool: 'generate_mesh', label: 'robloxai_' + tag, optional: true, timeoutMs: 300000, args: {segmentation: 'none'}, prompt: o.prompt},
      {type: 'wait', ms: 2000},
      {type: 'luau', ctx: 'Edit', code: `-- [로블록스 AI 비교 제작] ${o.key}\nlocal KEY=${JSON.stringify(o.key)}\nlocal ORIG=${Number(reg[o.key]?.assetId || 0)}\n` + focus},
      {type: 'wait', ms: 6000}, {type: 'capture', name: 'robloxai_' + tag});
  }
  batches++; n++;
  fs.writeFileSync(path.join(SCRIPT_DIR, `mare-robloxai-${gname}-${String(n).padStart(2, '0')}.json`), JSON.stringify(steps, null, 1) + '\n');
}
const tally = orders.reduce((t, o) => (t[o.kind] = (t[o.kind] || 0) + 1, t), {});
console.log('ROBLOXAI_ASSET_ORDERS=' + JSON.stringify({total: orders.length, ...tally, withStats: orders.filter(o => o.size).length, batches}));
