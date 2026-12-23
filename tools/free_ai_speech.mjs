// 파일명: tools/free_ai_speech.mjs
// [무료 AI 주민 대사 2026-12-23 오너 "무료 AI 적극 활용, 전체 게임 구현 속도"]
// 15개국 × 말풍선 동작(gossip·talk·bargain…)별로 1517년 그 나라 항구 주민다운 짧은 한마디를 무료 AI(로컬 Ollama 등)로 채운다.
// 원본 저장: docs/free-ai/resident-speech.json → 게임 데이터 생성: Shared/ResidentSpeechNation.luau (ResidentLife.speechLine이 나라별로 섞어 씀).
//   node tools/free_ai_speech.mjs --count 30 [--shard i --shards n] [--emit out.json] [--merge dir]
import fs from 'node:fs';
import path from 'node:path';

const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..');
const GAME = path.join(ROOT, 'roblox-games/mare-essentia');
const STORE = path.join(GAME, 'docs/free-ai/resident-speech.json');
const LUAU = path.join(GAME, 'src/ReplicatedStorage/Shared/ResidentSpeechNation.luau');
const arg = (k, d) => { const i = process.argv.indexOf(k); return i > 0 ? process.argv[i + 1] : d; };
const env = process.env;

const NATIONS = {
  england: '잉글랜드(런던·브리스톨, 헨리 8세 초기, 양모 교역)', netherlands: '네덜란드(암스테르담, 합스부르크 지배, 청어·곡물 교역)',
  france: '프랑스(루앙·마르세유, 프랑수아 1세)', portugal: '포르투갈(리스본, 마누엘 1세, 인도 항로·향신료)',
  spain: '카스티야·스페인(세비야, 카를 1세 즉위, 신대륙 소식)', venice: '베네치아 공화국(석호·갤리선·향신료 중계)',
  sweden: '스웨덴(칼마르 동맹 갈등, 구리·철)', denmark: '덴마크(코펜하겐, 외레순 통행세)',
  ottoman: '오스만 제국(이스탄불, 셀림 1세 이집트 정복 해)', swahili: '스와힐리 해안(잔지바르·킬와, 인도양 계절풍 교역, 포르투갈 침입)',
  malabar: '말라바르(캘리컷, 후추 교역, 자모린)', china: '명나라(광저우, 해금령, 포르투갈 첫 내항)',
  korea: '조선(부산포, 중종 시대, 왜관 교역)', japan: '일본(센고쿠 시대 사카이·하카타, 무로마치 막부)',
  new_spain: '메시카 해안 토착 사회(베라크루스 일대, 1519 스페인 도착 직전, 토착민 시점)',
};
const KINDS = {
  gossip: '이웃 소문 수다', talk: '가벼운 인사·안부 대화', bargain: '시장 흥정(사는 쪽)', offer: '물건 권하기(파는 쪽)',
  wave: '반가운 인사', cheer: '주점·잔치 건배', pray: '그 문화의 짧은 기도·기원', serve: '음식 내어 주기', yawn: '졸리거나 지친 한마디',
};
const BANNED = /(OK|오케이|스마트|폰|컴퓨터|인터넷|달러|커피숍|버스|기차|자동차|비행기|사진|TV|ㅋㅋ|ㅎㅎ)/;
const ulen = s => [...String(s || '')].length;

const providers = [
  { name: 'local-llm', ok: !!env.LOCAL_LLM_URL, url: env.LOCAL_LLM_URL, key: env.LOCAL_LLM_KEY || 'local', model: env.LOCAL_LLM_MODEL || 'qwen3:4b', kind: 'openai' },
  { name: 'openrouter-gemma', ok: env.OPENROUTER_API_KEY && env.OPENROUTER_DESIGN_FREE_TIER_VERIFIED === 'YES',
    url: 'https://openrouter.ai/api/v1/chat/completions', key: env.OPENROUTER_API_KEY, model: 'google/gemma-4-31b-it:free', kind: 'openai' },
  { name: 'nvidia-nemotron', ok: env.NVIDIA_API_KEY && env.NVIDIA_FREE_TIER_VERIFIED === 'YES',
    url: 'https://integrate.api.nvidia.com/v1/chat/completions', key: env.NVIDIA_API_KEY, model: 'nvidia/nemotron-3.5-super-vl-120b-a12b', kind: 'openai' },
  // 빠른 무료 등급(오너 가입): Groq·Cerebras. 키와 *_FREE_TIER_VERIFIED=YES 가 있을 때만.
  { name: 'groq', ok: env.GROQ_API_KEY && env.GROQ_FREE_TIER_VERIFIED === 'YES',
    url: 'https://api.groq.com/openai/v1/chat/completions', key: env.GROQ_API_KEY, model: env.GROQ_MODEL || 'llama-3.3-70b-versatile', kind: 'openai' },
  { name: 'cerebras', ok: env.CEREBRAS_API_KEY && env.CEREBRAS_FREE_TIER_VERIFIED === 'YES',
    url: 'https://api.cerebras.ai/v1/chat/completions', key: env.CEREBRAS_API_KEY, model: env.CEREBRAS_MODEL || 'llama-3.3-70b', kind: 'openai' },
  { name: 'gemini-flash', ok: env.GEMINI_API_KEY && env.GEMINI_DESIGN_FREE_TIER_VERIFIED === 'YES',
    url: 'https://generativelanguage.googleapis.com/v1beta/models/gemini-3.8-flash:generateContent', key: env.GEMINI_API_KEY, kind: 'gemini' },
].filter(p => p.ok);

async function ask(p, text) {
  const signal = AbortSignal.timeout(p.name === 'local-llm' ? 180000 : p.name === 'nvidia-nemotron' ? 150000 : 60000);
  if (p.kind === 'gemini') {
    const r = await fetch(`${p.url}?key=${p.key}`, { method: 'POST', signal, headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ contents: [{ parts: [{ text }] }], generationConfig: { temperature: 0.8, responseMimeType: 'application/json' } }) });
    if (!r.ok) throw new Error(`${p.name} HTTP ${r.status}`);
    return (await r.json()).candidates?.[0]?.content?.parts?.map(x => x.text).join('') || '';
  }
  const r = await fetch(p.url, { method: 'POST', signal, headers: { 'content-type': 'application/json', authorization: `Bearer ${p.key}` },
    body: JSON.stringify({ model: p.model, temperature: 0.8, messages: [{ role: 'user', content: text }] }) });
  if (!r.ok) throw new Error(`${p.name} HTTP ${r.status}`);
  return (await r.json()).choices?.[0]?.message?.content || '';
}

const prompt = (nation, kind) => `너는 대항해시대 게임의 대사 작가다. 1517년 ${NATIONS[nation]} 항구 마을 주민이 머리 위 말풍선으로 하는 한마디를 써라.
상황: ${KINDS[kind]}.
규칙: 한국어, 한 줄 6~22자, 8개, 서로 다른 내용. 그 나라·시대의 물건·음식·종교·소문(실제 있었던 것)을 자연스럽게 넣어라. 현대 단어·이모지·외설·혐오 금지. 실존 인물 비방 금지.
반드시 JSON 하나만 출력: {"lines":["...","...","...","...","...","...","...","..."]}`;

function clean(raw) {
  const s = raw.indexOf('{'), e = raw.lastIndexOf('}');
  if (s < 0 || e < s) throw new Error('NO_JSON');
  const lines = JSON.parse(raw.slice(s, e + 1)).lines;
  if (!Array.isArray(lines)) throw new Error('NO_LINES');
  const seen = new Set();
  return lines.map(x => String(x).trim().replace(/["\\\n\r]/g, '')).filter(x => {
    if (ulen(x) < 4 || ulen(x) > 26 || BANNED.test(x) || /[a-zA-Z]{3,}/.test(x) || !/[가-힣]/.test(x) || seen.has(x)) return false;
    seen.add(x); return true;
  });
}

function load() { try { return JSON.parse(fs.readFileSync(STORE, 'utf8')); } catch { return {}; } }
function writeLuau(store) {
  const q = s => JSON.stringify(s);
  let out = '--!strict\n-- 자동 생성: tools/free_ai_speech.mjs (원본 docs/free-ai/resident-speech.json). 손으로 고치면 원본 JSON을 고쳐라.\n'
    + '-- 1517년 나라별 주민 말풍선 한마디(무료 AI 초안 · ChatGPT 검수 대기). ResidentLife.speechLine이 기본 대사와 섞어 쓴다.\nreturn {\n';
  for (const n of Object.keys(NATIONS)) {
    if (!store[n]) continue;
    out += `\t${n} = {\n`;
    for (const k of Object.keys(KINDS)) if (store[n][k]?.length) out += `\t\t${k} = { ${store[n][k].map(q).join(', ')} },\n`;
    out += '\t},\n';
  }
  fs.writeFileSync(LUAU, out + '}\n');
}

const merge = arg('--merge', '');
if (merge) { // 여러 러너 결과 합치기
  const store = load();
  let added = 0;
  for (const f of fs.readdirSync(merge, { recursive: true }).filter(f => String(f).endsWith('speech-shard.json'))) {
    const part = JSON.parse(fs.readFileSync(path.join(merge, String(f)), 'utf8'));
    for (const [n, kinds] of Object.entries(part)) for (const [k, lines] of Object.entries(kinds)) {
      store[n] ??= {};
      const cur = new Set(store[n][k] || []);
      for (const l of lines) if (!cur.has(l) && cur.size < 16) { cur.add(l); added++; }
      store[n][k] = [...cur];
    }
  }
  fs.mkdirSync(path.dirname(STORE), { recursive: true });
  fs.writeFileSync(STORE, JSON.stringify(store, null, 1) + '\n');
  writeLuau(store);
  console.log('FREE_AI_SPEECH_MERGED=' + added);
  process.exit(0);
}

if (!providers.length) { console.log('FREE_AI_SPEECH=' + JSON.stringify({ skipped: 'NO_VERIFIED_FREE_PROVIDER' })); process.exit(0); }
const store = load();
const shards = Math.max(1, Number(arg('--shards', 1)) || 1), shard = Number(arg('--shard', 0)) || 0;
const count = Number(arg('--count', 30)) || 30;
const budgetMs = (Number(arg('--budget-min', 20)) || 20) * 60000, t0 = Date.now();
const jobs = [];
for (const n of Object.keys(NATIONS)) for (const k of Object.keys(KINDS)) if ((store[n]?.[k]?.length || 0) < 8) jobs.push([n, k]);
const mine = jobs.filter((_, i) => i % shards === shard).slice(0, count);
const result = {}, failed = [];
const queue = mine.map(j => ({ j, tried: new Set() }));
async function worker(p) {
  while (Date.now() - t0 < budgetMs) {
    const i = queue.findIndex(q => !q.tried.has(p.name));
    if (i < 0) return;
    const job = queue.splice(i, 1)[0];
    job.tried.add(p.name);
    const [n, k] = job.j;
    try {
      const lines = clean(await ask(p, prompt(n, k)));
      if (lines.length >= 4) { (result[n] ??= {})[k] = lines; continue; }
      failed.push(`${n}.${k}:${p.name}:few`);
    } catch (err) { failed.push(`${n}.${k}:${p.name}:${String(err.message || err).slice(0, 50)}`); }
    if (job.tried.size < providers.length) queue.push(job);
  }
}
await Promise.all(providers.map(worker));
const emit = arg('--emit', '');
fs.writeFileSync(emit || path.join(GAME, 'speech-shard.json'), JSON.stringify(result));
console.log('FREE_AI_SPEECH=' + JSON.stringify({ providers: providers.map(p => p.name), jobs: mine.length, done: Object.values(result).reduce((a, x) => a + Object.keys(x).length, 0), failed: failed.slice(0, 20) }));
