// 파일명: tools/free_ai_wiki_draft.mjs
// [무료 AI 백과 초안 2026-12-23 오너 "무료 AI 적극 활용, Claude 는 감독자로 한도 아끼기"]
// 무료 등급이 확인된 외부 AI(OpenRouter 무료 모델 → NVIDIA → Gemini)를 돌아가며 써서
// docs/knowledge/wiki-todo.md 의 **아래쪽부터** 카드 해설 초안을 만들고 KnowledgeWikiGpt.luau 에 넣는다.
// ChatGPT 는 위쪽부터 채우고, 사실 검수는 ChatGPT 가 PR 단계에서 한다. 형식 검사는 tests/knowledge_wiki_gpt.test.luau.
//   node tools/free_ai_wiki_draft.mjs --count 8
import fs from 'node:fs';
import path from 'node:path';

const ROOT = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..');
const GAME = path.join(ROOT, 'roblox-games/mare-essentia');
const TODO = path.join(GAME, 'docs/knowledge/wiki-todo.md');
const OUT = path.join(GAME, 'src/ReplicatedStorage/Shared/KnowledgeWikiGpt.luau');
const count = Number(process.argv[process.argv.indexOf('--count') + 1]) || 8;
const env = process.env;

const providers = [
  // GitHub Models 추론 API는 2026-07-30 종료(ChatGPT 검수 #20742) → 제외.
  // 로컬 AI(검사 PC 등 자체 실행기의 Ollama 같은 OpenAI 호환 주소). 주소가 주어질 때만.
  { name: 'local-llm', ok: !!env.LOCAL_LLM_URL,
    url: env.LOCAL_LLM_URL, key: env.LOCAL_LLM_KEY || 'local', model: env.LOCAL_LLM_MODEL || 'qwen2.5:14b', kind: 'openai' },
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
].filter(p => p.ok).sort((a, b) => (a.name === 'local-llm') - (b.name === 'local-llm'));

const ulen = s => [...String(s || '')].length;
const REQ = ['개요', '역사', '대항해시대 속 의미', '교역과 생활'];

function todoRows() {
  return fs.readFileSync(TODO, 'utf8').split('\n').filter(l => /^\| \d+ \| `/.test(l)).map(l => {
    const c = l.split('|').map(x => x.trim());
    return { n: Number(c[1]), id: c[2].replace(/`/g, ''), name: c[3], field: c[4], rarity: c[5], year: c[6], topic: c[8] || '' };
  });
}

function existingIds() {
  const src = fs.readFileSync(OUT, 'utf8');
  return new Set([...src.matchAll(/^\t([a-z0-9_]+) = \{/gm)].map(m => m[1]));
}

function prompt(card) {
  return `너는 대항해시대(1500~1700년) 게임의 백과사전 작가다. 아래 지식카드의 해설을 한국어 평서문("~다")으로 직접 써라. 위키백과 문장을 복사하지 말고 사실만 참고해 새 문장으로 써라. 확실하지 않은 연도·수치는 쓰지 마라. 신화·전설이면 실제로 있었다고 쓰지 말고 전설로 써라.
카드 id: ${card.id}
이름: ${card.name}
분야: ${card.field}
연도 힌트: ${card.year || '없음'}
영문 위키 제목 힌트: ${card.topic || '없음(가장 알맞은 영문 위키백과 제목을 정해라)'}

반드시 아래 JSON 하나만 출력해라(설명·마크다운 금지):
{"topic":"English_Wikipedia_Title","summary":"20~90자 한 줄 요약","sections":[{"title":"개요","body":"150~500자"},{"title":"역사","body":"150~500자"},{"title":"대항해시대 속 의미","body":"150~500자, 1500~1700년 바다·교역·탐험과 연결"},{"title":"교역과 생활","body":"150~500자"}],"quiz":[{"tier":"basic","q":"본문 사실 질문","options":["보기1","보기2","보기3","보기4"],"answer":1,"explanation":"10자 이상"},{"tier":"applied","q":"...","options":["","","",""],"answer":2,"explanation":"..."},{"tier":"advanced","q":"...","options":["","","",""],"answer":3,"explanation":"..."}]}
본문에 링크 금지. 정답 번호는 1~4, 정답 위치를 섞어라.`;
}

async function ask(p, text) {
  const ctrl = AbortSignal.timeout(p.name === 'local-llm' ? 240000 : p.name === 'nvidia-nemotron' ? 150000 : 60000);
  if (p.kind === 'gemini') {
    const r = await fetch(`${p.url}?key=${p.key}`, { method: 'POST', signal: ctrl, headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ contents: [{ parts: [{ text }] }], generationConfig: { temperature: 0.4, responseMimeType: 'application/json' } }) });
    if (!r.ok) throw new Error(`${p.name} HTTP ${r.status}`);
    const j = await r.json();
    return j.candidates?.[0]?.content?.parts?.map(x => x.text).join('') || '';
  }
  const r = await fetch(p.url, { method: 'POST', signal: ctrl, headers: { 'content-type': 'application/json', authorization: `Bearer ${p.key}` },
    body: JSON.stringify({ model: p.model, temperature: 0.4, messages: [{ role: 'user', content: text }] }) });
  if (!r.ok) throw new Error(`${p.name} HTTP ${r.status}`);
  const j = await r.json();
  return j.choices?.[0]?.message?.content || '';
}

function parse(raw) {
  const s = raw.indexOf('{'), e = raw.lastIndexOf('}');
  if (s < 0 || e < s) throw new Error('NO_JSON');
  return JSON.parse(raw.slice(s, e + 1));
}

// tests/knowledge_wiki_gpt.test.luau 와 같은 규칙 (미리 걸러 PR 실패를 줄인다)
function check(e) {
  const bad = [];
  if (typeof e.topic !== 'string' || !e.topic) bad.push('topic');
  if (ulen(e.summary) < 20 || ulen(e.summary) > 90) bad.push('summary');
  if (!Array.isArray(e.sections) || e.sections.length < 4 || e.sections.length > 6) bad.push('sections');
  else {
    REQ.forEach((t, i) => { if (e.sections[i]?.title !== t) bad.push('title' + i); });
    e.sections.forEach((x, i) => { const b = x?.body || ''; if (ulen(b) < 120 || ulen(b) > 700 || b.includes('http')) bad.push('body' + i); });
  }
  if (!Array.isArray(e.quiz) || e.quiz.length !== 3) bad.push('quiz');
  else {
    const tiers = new Set();
    e.quiz.forEach((q, i) => {
      if (ulen(q.q) < 8 || !Array.isArray(q.options) || q.options.length !== 4 || q.options.some(o => !o)) bad.push('q' + i);
      if (!Number.isInteger(q.answer) || q.answer < 1 || q.answer > 4) bad.push('a' + i);
      if (ulen(q.explanation) < 10) bad.push('x' + i);
      tiers.add(q.tier);
    });
    if (!['basic', 'applied', 'advanced'].every(t => tiers.has(t))) bad.push('tiers');
  }
  return bad;
}

const lua = s => JSON.stringify(String(s).replace(/[\u0000-\u0009\u000b-\u001f]/g, ' ').replace(/\n+/g, ' '));
function toLuau(id, e, provider) {
  const topic = String(e.topic).trim().replace(/ /g, '_');
  const sec = e.sections.map(x => `\t\t\t{ title = ${lua(x.title)}, body = ${lua(x.body)} },`).join('\n');
  const quiz = e.quiz.map(q => `\t\t\t{ tier = ${lua(q.tier)}, q = ${lua(q.q)}, options = { ${q.options.map(lua).join(', ')} }, answer = ${q.answer}, explanation = ${lua(q.explanation)} },`).join('\n');
  return `\t-- 초안: 무료 AI(${provider}) · 사실 검수 대기\n\t${id} = {\n\t\ttopic = ${lua(topic)},\n\t\tsummary = ${lua(e.summary)},\n\t\tsections = {\n${sec}\n\t\t},\n`
    + `\t\tquizSources = { { label = ${lua('Wikipedia: ' + topic)}, url = ${lua('https://en.wikipedia.org/wiki/' + encodeURIComponent(topic))} } },\n\t\tquiz = {\n${quiz}\n\t\t},\n\t},\n`;
}

if (!providers.length) { console.log('FREE_AI_WIKI=' + JSON.stringify({ skipped: 'NO_VERIFIED_FREE_PROVIDER' })); process.exit(0); }
const have = existingIds();
// 열린 백과 PR(GPT·무료AI)에 이미 있는 카드는 건너뛴다(같은 카드 중복 작성 방지). 워크플로가 SKIP_IDS_FILE에 모아 준다.
if (process.env.SKIP_IDS_FILE && fs.existsSync(process.env.SKIP_IDS_FILE)) {
  for (const id of fs.readFileSync(process.env.SKIP_IDS_FILE, 'utf8').split(/\s+/)) if (id) have.add(id);
}
// 시간 예산: 이 시간이 지나면 새 카드는 시작하지 않고, 이미 만든 것만 PR로 올린다.
const budgetMs = (Number(process.argv[process.argv.indexOf('--budget-min') + 1]) || 22) * 60000;
const t0 = Date.now();
// 여러 러너가 나눠 쓰기: --shard i --shards n 이면 i번째 몫만(같은 카드 중복 없음).
const arg = (k, d) => { const i = process.argv.indexOf(k); return i > 0 ? process.argv[i + 1] : d; };
const shards = Math.max(1, Number(arg('--shards', 1)) || 1), shard = Number(arg('--shard', 0)) || 0;
const rows = todoRows().filter(r => !have.has(r.id)).sort((a, b) => b.n - a.n)
  .filter((_, i) => i % shards === shard).slice(0, count * 2);
const made = [], failed = [];
// 제공자마다 일꾼 하나씩 병렬로 돌린다(한도 걱정 없이 처리량 우선). 한 제공자가 실패한 카드는 다음 제공자가 다시 시도.
const queue = rows.map(card => ({ card, tried: new Set() }));
const dead = new Set();
async function worker(p) {
  while (made.length < count && Date.now() - t0 < budgetMs && !dead.has(p.name)) {
    const i = queue.findIndex(q => !q.tried.has(p.name));
    if (i < 0) return;
    const job = queue.splice(i, 1)[0];
    job.tried.add(p.name);
    let ok = false;
    try {
      const e = parse(await ask(p, prompt(job.card)));
      const bad = check(e);
      if (bad.length) failed.push(`${job.card.id}:${p.name}:${bad.slice(0, 4).join(',')}`);
      else if (made.length < count) { made.push(toLuau(job.card.id, e, p.name)); ok = true; }
    } catch (err) {
      const msg = String(err.message || err);
      failed.push(`${job.card.id}:${p.name}:${msg.slice(0, 60)}`);
      if (/\b(401|403|404|410)\b/.test(msg)) dead.add(p.name); // 인증·종료된 제공자는 이번 실행에서 제외
    }
    if (!ok && job.tried.size < providers.length) queue.push(job);
  }
}
await Promise.all(providers.map(worker));
const emit = arg('--emit', '');
if (emit) { fs.writeFileSync(emit, made.join('')); }
else if (made.length) {
  const src = fs.readFileSync(OUT, 'utf8');
  const at = src.lastIndexOf('\n}\n\nreturn Entries');
  if (at < 0) throw new Error('KnowledgeWikiGpt end marker missing');
  fs.writeFileSync(OUT, src.slice(0, at + 1) + made.join('') + src.slice(at + 1));
}
console.log('FREE_AI_WIKI=' + JSON.stringify({ providers: providers.map(p => p.name), made: made.length, failed }));
