// GLB 미리보기 렌더(바이브 엔진 v8 · 2026-11-29). glb_preview.py 가 부른다. 직접 쓸 때:
//   node glb_render.mjs <glb> <출력폴더> [--views front,side,back,top] [--anim 이름|all] [--frames 12] [--far] [--size 512]
// three.js(캐시 폴더 MARE_THREE_DIR)를 작은 웹서버로 띄우고 헤드리스 크로미움에서 그린다. Studio 를 기다리지 않는다.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
// playwright 는 전역 설치 → CommonJS require(NODE_PATH 를 따름)로 찾는다
const { chromium } = createRequire(import.meta.url)('playwright');

const [glbPath, outDir, ...rest] = process.argv.slice(2);
const opt = (k, d) => { const i = rest.indexOf(k); return i >= 0 ? rest[i + 1] : d; };
const views = (opt('--views', 'front,side,back,top')).split(',');
const anim = opt('--anim', '');
const frames = Number(opt('--frames', '12'));
const far = rest.includes('--far');
const quality = rest.includes('--quality');
const parts = rest.includes('--parts');
const size = Number(opt('--size', '512'));
const THREE_DIR = process.env.MARE_THREE_DIR;
if (!glbPath || !outDir || !THREE_DIR) { console.error('사용: MARE_THREE_DIR=... node glb_render.mjs <glb> <out>'); process.exit(2); }
fs.mkdirSync(outDir, { recursive: true });

const page = `<!doctype html><html><body style="margin:0;background:#d8d4cc">
<canvas id="c" width="${size}" height="${size}"></canvas>
<script type="importmap">{"imports":{"three":"/three/build/three.module.js","three/addons/":"/three/examples/jsm/"}}</script>
<script type="module">
import * as THREE from 'three';
import { GLTFLoader } from 'three/addons/loaders/GLTFLoader.js';
import { RoomEnvironment } from 'three/addons/environments/RoomEnvironment.js';
const canvas = document.getElementById('c');
const renderer = new THREE.WebGLRenderer({ canvas, antialias: true, preserveDrawingBuffer: true, alpha: ${quality} });
renderer.setSize(${size}, ${size}, false);
renderer.outputColorSpace = THREE.SRGBColorSpace;
const scene = new THREE.Scene();
scene.background = ${quality} ? null : new THREE.Color(0xd8d4cc);
// [품질 촬영] 동일한 무료 내장 반사 환경을 원본·후보에 적용한다. 재질·형상은 변경하지 않는다.
if (${quality}) {
  const room = new RoomEnvironment();
  const pmrem = new THREE.PMREMGenerator(renderer);
  const reflection = pmrem.fromScene(room, 0.04);
  scene.environment = reflection.texture;
  room.dispose();
  pmrem.dispose();
}
scene.add(new THREE.HemisphereLight(0xffffff, 0x8a7a66, 2.2));
const sun = new THREE.DirectionalLight(0xffffff, 2.0); sun.position.set(3, 5, 4); scene.add(sun);
const cam = new THREE.PerspectiveCamera(35, 1, 0.01, 5000);
const gltf = await new GLTFLoader().loadAsync('/model.glb');
const root = gltf.scene; scene.add(root);
const box = new THREE.Box3().setFromObject(root);
const c = box.getCenter(new THREE.Vector3()); const s = box.getSize(new THREE.Vector3());
const R = Math.max(s.x, s.y, s.z) * 0.5 || 1;
// 바닥 격자(1칸 = 1스터드 = 0.28m) — 크기 감을 잡게
const grid = new THREE.GridHelper(Math.ceil(R * 4 / 0.28) * 0.28, Math.ceil(R * 4 / 0.28), 0x8a7f70, 0xb8b0a4);
grid.position.set(c.x, box.min.y, c.z); scene.add(grid); grid.visible = !${quality};
const mixer = new THREE.AnimationMixer(root);
// [부품 진단] 별도 무조명/비안티앨리어싱 식별 색상. 실제 품질 렌더러는 변경하지 않는다.
const partMeshes = [];
const partNames = {};
let partRenderer = null;
if (${parts}) {
  partRenderer = new THREE.WebGLRenderer({antialias:false, preserveDrawingBuffer:true, alpha:true});
  partRenderer.setSize(${size}, ${size}, false);
  partRenderer.outputColorSpace = THREE.SRGBColorSpace;
  root.traverse(o => {
    if (!o.isMesh) return;
    const id = partMeshes.length + 1;
    if (id > 0xffffff) throw new Error('PART_ID_LIMIT');
    const color = new THREE.Color().setRGB((id & 255)/255, ((id >> 8)&255)/255, ((id >> 16)&255)/255, THREE.SRGBColorSpace);
    const original = o.material;
    const materials = (Array.isArray(original) ? original : [original]).map(m => new THREE.MeshBasicMaterial({color,side:m.side,toneMapped:false,fog:false}));
    partMeshes.push({mesh:o,original,diagnostic:Array.isArray(original)?materials:materials[0]});
    partNames[id] = o.name || o.parent?.name || '';
  });
}
function partShot(dir) {
  const d = new THREE.Vector3(...dir).normalize();
  cam.position.copy(c).addScaledVector(d,R*(${quality}?5.8:3.2));
  cam.up.set(0,1,0); if(Math.abs(d.y)>0.99)cam.up.set(0,0,-1);
  cam.lookAt(c);
  const bg=scene.background, showGrid=grid.visible;
  try {
    scene.background=null; grid.visible=false;
    for(const p of partMeshes)p.mesh.material=p.diagnostic;
    partRenderer.render(scene,cam);
    return partRenderer.domElement.toDataURL('image/png');
  } finally {
    for(const p of partMeshes)p.mesh.material=p.original;
    scene.background=bg;grid.visible=showGrid;
  }
}
function shot(dir, dist) {
  const d = new THREE.Vector3(...dir).normalize();
  cam.position.copy(c).addScaledVector(d, dist || R * (${quality} ? 5.8 : 3.2));
  cam.up.set(0, 1, 0); if (Math.abs(d.y) > 0.99) cam.up.set(0, 0, -1);
  cam.lookAt(c); renderer.render(scene, cam); return canvas.toDataURL('image/png');
}
const DIRS = { front: [0, 0.25, 1], side: [1, 0.25, 0], back: [0, 0.25, -1], top: [0, 1, 0.001], three: [1, 0.6, 1], left: [-1, 0.25, 0], frontLeft: [-1, 0.25, 1], frontRight: [1, 0.25, 1], backLeft: [-1, 0.25, -1], backRight: [1, 0.25, -1], highFront: [0, 1, 1], highBack: [0, 1, -1], lowFront: [0, -0.25, 1] };
window.MARE = {
  info: () => ({ size: [s.x, s.y, s.z], anims: gltf.animations.map(a => [a.name, a.duration]) }),
  views: (list) => list.map(v => [v, shot(DIRS[v] || DIRS.three)]),
  parts: (list) => ({names:partNames,views:list.map(v=>[v,partShot(DIRS[v]||DIRS.three)])}),
  anim: (name, n) => {
    const clip = gltf.animations.find(a => a.name === name); if (!clip) return [];
    mixer.stopAllAction(); const act = mixer.clipAction(clip); act.play();
    const out = [];
    for (let i = 0; i < n; i++) { mixer.setTime(clip.duration * i / n); out.push(shot([1, 0.35, 1.2])); }
    return out;
  },
  far: () => {
    // 60스터드 거리, 시야 70도 화면(720 높이)에서 보이는 크기로 검은 실루엣
    root.traverse(o => { if (o.isMesh) o.material = new THREE.MeshBasicMaterial({ color: 0x111111 }); });
    scene.background = new THREE.Color(0xffffff); grid.visible = false;
    cam.fov = 70; cam.updateProjectionMatrix();
    return shot([1, 0.15, 1], 60 * 0.28);
  },
};
window.READY = true;
</script></body></html>`;

const server = http.createServer((req, res) => {
  const u = decodeURIComponent(req.url.split('?')[0]);
  let f = null;
  if (u === '/' || u === '/index.html') { res.writeHead(200, { 'content-type': 'text/html' }); return res.end(page); }
  if (u === '/model.glb') f = glbPath;
  else if (u.startsWith('/three/')) f = path.join(THREE_DIR, 'node_modules', 'three', u.slice(7));
  if (!f || !fs.existsSync(f)) { res.writeHead(404); return res.end(); }
  const type = f.endsWith('.js') ? 'text/javascript' : 'application/octet-stream';
  res.writeHead(200, { 'content-type': type }); fs.createReadStream(f).pipe(res);
});
await new Promise(r => server.listen(0, '127.0.0.1', r));
const port = server.address().port;
const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
const pg = await browser.newPage({ viewport: { width: size, height: size } });
const errs = [];
pg.on('pageerror', e => errs.push(String(e)));
pg.on('console', m => { if (m.type() === 'error') errs.push(m.text()); });
await pg.goto(`http://127.0.0.1:${port}/`);
try { await pg.waitForFunction(() => window.READY === true, null, { timeout: 60000 }); }
catch { console.log(JSON.stringify({ error: 'load-timeout', errs })); await browser.close(); server.close(); process.exit(1); }
const save = (name, url) => { const p = path.join(outDir, name); fs.writeFileSync(p, Buffer.from(url.split(',')[1], 'base64')); return p; };
const info = await pg.evaluate(() => window.MARE.info());
const out = { info, views: [], anim: [], far: null, errs };
for (const [v, url] of await pg.evaluate((l) => window.MARE.views(l), views)) out.views.push(save(`view_${v}.png`, url));
if (parts) {
  const data = await pg.evaluate(l => window.MARE.parts(l),views);
  out.partNames=data.names;
  out.partViews=data.views.map(([v,url])=>save(`parts_${v}.png`,url));
}
if (anim) {
  const names = anim === 'all' ? info.anims.map(a => a[0]) : anim.split(',');
  for (const n of names.slice(0, 12)) {
    const urls = await pg.evaluate(([n, k]) => window.MARE.anim(n, k), [n, frames]);
    const safe = n.replace(/[^\w.-]+/g, '_');
    out.anim.push({ name: n, frames: urls.map((u, i) => save(`anim_${safe}_${String(i).padStart(2, '0')}.png`, u)) });
  }
}
if (far) out.far = save('far60.png', await pg.evaluate(() => window.MARE.far()));
console.log(JSON.stringify(out));
await browser.close();
server.close();
