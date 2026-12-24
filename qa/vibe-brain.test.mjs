// 파일명: qa/vibe-brain.test.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import crypto from 'node:crypto';
import { execFileSync } from 'node:child_process';
import { pickGeminiModels, askChain, buildProviders, openaiCompatCall, geminiCall, LlmError } from '../tools/vibe-llm.mjs';
import { rankProviders, updateProviderStats, signature, similarity, playbookReplay, examplesFor, addCandidate, labelOutcomes, sanitize, datasetLine, emptyPlaybook, pickOrder, gate, findContext, buildPrompt, parseEdits, validateEdits, applyEdits, runBrain, recordAttempt, recordMerged, emptyBrainLedger, LIMITS, measureStudioFrames, diagnoseStudioFrames, localStudioCandidate } from '../tools/vibe-brain.mjs';

import { verifyLocalCaptureRepair } from '../tools/company-nemotron-design-review.mjs';

const mkRoot = files => {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'brain-'));
  for (const [f, c] of Object.entries(files)) { fs.mkdirSync(path.dirname(path.join(root, f)), { recursive: true }); fs.writeFileSync(path.join(root, f), c); }
  return root;
};
const GAME = 'roblox-games/fantasy-survival/client/Game.client.luau';
const SRC = 'local x = 1\nlocal function arrow()\n\tlocal p = ui.target.AbsolutePosition\n\treturn p\nend\nreturn arrow\n';
const order = { game: 'fantasy-survival', kind: 'error', fingerprint: 'fantasy-survival:console-errors', text: "콘솔 오류 3건. 첫 오류: Game:3: attempt to index nil with 'AbsolutePosition'", seen: 4 };

test('Gemini 모델 고르기: 무료 Flash 계열만, 최신 버전 먼저, 음성·이미지·라이브 제외', () => {
  const list = ['gemini-3.8-flash', 'gemini-3.6-flash', 'gemini-3.5-flash-lite', 'gemini-3.8-flash-tts', 'gemini-3.8-live', 'gemini-3.1-flash-image', 'gemini-2.5-pro', 'text-embedding-004']
    .map(n => ({ name: 'models/' + n, supportedGenerationMethods: ['generateContent'] }));
  assert.deepEqual(pickGeminiModels(list), ['gemini-3.8-flash', 'gemini-3.6-flash', 'gemini-3.5-flash-lite']);
  assert.deepEqual(pickGeminiModels([{ name: 'models/gemini-3.8-flash', supportedGenerationMethods: ['embedContent'] }]), []);
});

test('공급자 순서: Gemini(무료 확인 시) → Codestral → GitHub Models → Groq → OpenRouter, 키 없으면 건너뜀, 무료 확인이 없으면 Gemini 제외', async () => {
  const fetchFn = async () => ({ ok: true, json: async () => ({ models: [{ name: 'models/gemini-3.8-flash', supportedGenerationMethods: ['generateContent'] }] }) });
  const env = { GEMINI_API_KEY: 'k', MISTRAL_CODESTRAL_API_KEY: 'k', GITHUB_MODELS_TOKEN: 't', GROQ_API_KEY: 'k', OPENROUTER_API_KEY: 'k' };
  const all = (await buildProviders({ env, fetchFn })).map(p => p.name.split(':')[0]);
  assert.deepEqual(all, ['gemini', 'codestral', 'github-models', 'groq', 'openrouter']);
  const noG = (await buildProviders({ env, allowGemini: false, fetchFn })).map(p => p.name.split(':')[0]);
  assert.deepEqual(noG, ['codestral', 'github-models', 'groq', 'openrouter']);
  assert.deepEqual((await buildProviders({ env: { GITHUB_MODELS_TOKEN: 't' }, fetchFn })).map(p => p.name.split(':')[0]), ['github-models']);
  assert.deepEqual(await buildProviders({ env: {}, fetchFn }), []);
});

test('무료 한도가 끝나(429) 앞 모델이 실패하면 다음 모델로 넘어가고, 전부 실패하면 이유를 모아 알린다', async () => {
  const seen = [];
  const providers = [
    { name: 'a', call: async () => { seen.push('a'); throw new LlmError('HTTP_429', { status: 429, retryable: true }); } },
    { name: 'b', call: async () => { seen.push('b'); throw new LlmError('HTTP_503'); } },
    { name: 'c', call: async () => { seen.push('c'); return '{"ok":1}'; } },
    { name: 'd', call: async () => { seen.push('d'); return 'never'; } }
  ];
  const r = await askChain({ prompt: 'x', providers });
  assert.equal(r.provider, 'c');
  assert.deepEqual(seen, ['a', 'b', 'c']);
  assert.equal(r.errors.length, 2);
  await assert.rejects(() => askChain({ prompt: 'x', providers: providers.slice(0, 2) }), /ALL_PROVIDERS_FAILED.*a:HTTP_429.*b:HTTP_503/);
});

test('지시서 고르기: 코드로 고칠 수 있는 것만, 오류 먼저, 시도 4번이면 포기, 45분 간격', () => {
  const now = Date.now();
  const orders = [
    { game: 'fantasy-survival', kind: 'asset_link', fingerprint: 'a', text: 'x', seen: 9 },
    { game: 'fantasy-survival', kind: 'background', fingerprint: 'b', text: 'sky', seen: 5 },
    { game: 'fantasy-survival', kind: 'error', fingerprint: 'c', text: 'boom', seen: 1 },
    { game: 'fantasy-survival', kind: 'error', fingerprint: 'd', text: 'old', seen: 1, resolvedAt: 1 }
  ];
  assert.equal(pickOrder(orders, emptyBrainLedger(), now).fingerprint, 'c');
  const L = emptyBrainLedger(); L.attempts.c = { n: 1, lastAt: now - 10 * 60000 };
  assert.equal(pickOrder(orders, L, now).fingerprint, 'b');            // 방금 시도한 c 는 45분 쉼
  L.attempts.c = { n: 4, lastAt: now - 99 * 3600000 };
  assert.equal(pickOrder(orders, L, now).fingerprint, 'b');            // 네 번 실패한 c 는 포기
});

test('하루 12번·병합 간격 20분 제한', () => {
  const now = Date.parse('2026-11-11T12:00:00Z');
  assert.equal(gate(emptyBrainLedger(), now), '');
  let L = recordMerged(emptyBrainLedger(), { order: { fingerprint: 'x' }, files: [] }, 1, now - 40 * 60000);
  assert.equal(gate(L, now), '');
  L = recordMerged(L, { order: { fingerprint: 'y' }, files: [] }, 2, now - 5 * 60000);
  assert.match(gate(L, now), /분이 안 지났다/);
  L = { ...L, merged: [], day: { date: '2026-11-11', count: 12 } };
  assert.match(gate(L, now), /다 썼다/);
});

test('수정안 검증: 정확히 한 번 나오는 글만, 허용 폴더·확장자만, 위험 API·새 에셋 ID·큰 변경은 거부', () => {
  const root = mkRoot({ [GAME]: SRC, 'roblox-games/fantasy-survival/shared/Common/Kit.luau': 'x', 'roblox-games/fantasy-survival/tools/a.luau': 'x', 'roblox-games/fantasy-survival/client/b.client.luau': 'local a="rbxassetid://111"\nlocal b=2\nlocal b=2\n' });
  const ok = { edits: [{ file: GAME, search: 'local p = ui.target.AbsolutePosition', replace: 'if not ui.target then return nil end\n\tlocal p = ui.target.AbsolutePosition' }] };
  assert.deepEqual(validateEdits(root, order, ok), []);
  const bad = (edits, re) => assert.match(validateEdits(root, order, { edits }).join(','), re);
  bad([{ file: GAME, search: 'nothing here', replace: 'x' }], /SEARCH_MATCHES_0/);
  bad([{ file: 'roblox-games/fantasy-survival/client/b.client.luau', search: 'local b=2', replace: 'x' }], /SEARCH_MATCHES_2/);
  bad([{ file: 'roblox-games/fantasy-survival/shared/Common/Kit.luau', search: 'x', replace: 'y' }], /FILE_NOT_ALLOWED/);
  bad([{ file: 'roblox-games/fantasy-survival/tools/a.luau', search: 'x', replace: 'y' }], /FILE_NOT_ALLOWED/);
  bad([{ file: '.github/workflows/x.yml', search: 'x', replace: 'y' }], /FILE_NOT_ALLOWED/);
  bad([{ file: 'roblox-games/mare-essentia/src/A.luau', search: 'x', replace: 'y' }], /FILE_NOT_ALLOWED/);   // 다른 게임
  bad([{ file: GAME, search: 'local x = 1', replace: 'local h = game:GetService("HttpService")' }], /FORBIDDEN_API/);
  bad([{ file: GAME, search: 'local x = 1', replace: 'local i = "rbxassetid://999999"' }], /NEW_ASSET_ID/);
  bad([{ file: GAME, search: SRC.trim(), replace: 'x'.repeat(300).split('').join('\n') }], /TOO_MANY_LINES/);
  assert.deepEqual(validateEdits(root, order, { edits: [] }), ['BRAIN_NO_EDITS']);
});

test('LLM 응답 해석: 코드 울타리와 앞뒤 글이 붙어도 JSON 을 읽고, 모양이 틀리면 거부', () => {
  const r = parseEdits('설명입니다\n```json\n{"summary":"nil 방어","edits":[{"file":"a","search":"s","replace":"r"}]}\n```');
  assert.equal(r.edits[0].replace, 'r');
  assert.throws(() => parseEdits('no json'), /BRAIN_NO_JSON/);
  assert.throws(() => parseEdits('{"summary":"x"}'), /BRAIN_BAD_SHAPE/);
});

test('한 바퀴: 관련 코드를 찾아 가짜 LLM 수정안을 검증·적용하고, 거부되면 파일을 건드리지 않는다', async () => {
  const root = mkRoot({ [GAME]: SRC });
  const ctx = findContext(root, order);
  assert.equal(ctx[0].file, GAME);
  assert.match(buildPrompt(order, ctx), /AbsolutePosition/);
  const good = async () => ({ provider: 'fake', text: JSON.stringify({ summary: 'nil 방어', edits: [{ file: GAME, search: 'local p = ui.target.AbsolutePosition', replace: 'if not ui.target then return nil end\n\tlocal p = ui.target.AbsolutePosition' }] }) });
  const r = await runBrain({ orders: [order], ledger: emptyBrainLedger(), root, llm: good });
  assert.equal(r.ok, true);
  assert.match(fs.readFileSync(path.join(root, GAME), 'utf8'), /if not ui\.target then return nil end/);
  const root2 = mkRoot({ [GAME]: SRC });
  const evil = async () => ({ provider: 'fake', text: JSON.stringify({ summary: 'x', edits: [{ file: GAME, search: 'local x = 1', replace: 'loadstring("x")()' }] }) });
  const r2 = await runBrain({ orders: [order], ledger: emptyBrainLedger(), root: root2, llm: evil });
  assert.equal(r2.ok, false);
  assert.equal(fs.readFileSync(path.join(root2, GAME), 'utf8'), SRC);
  const L = recordAttempt(emptyBrainLedger(), r2);
  assert.equal(L.attempts[order.fingerprint].n, 1);
  assert.equal(L.attempts[order.fingerprint].last, 'REJECTED');
  const r3 = await runBrain({ orders: [order], ledger: emptyBrainLedger(), root: mkRoot({ [GAME]: SRC }), llm: async () => { throw new Error('quota'); } });
  assert.match(r3.skipped, /LLM 실패/);
});

test('워크플로: 10분 주기, 끄는 변수, Gemini 는 무료 확인 변수가 있을 때만, 검증 통과 뒤에만 PR, 병합은 VIBE_BRAIN_MERGE=on 일 때만', () => {
  const y = fs.readFileSync('.github/workflows/vibe-brain.yml', 'utf8');
  assert.match(y, /cron: '3-53\/10 \* \* \* \*'/);
  assert.match(y, /vars\.VIBE_BRAIN != 'off'/);
  assert.match(y, /GEMINI_API_KEY: \$\{\{ vars\.VIBE2_GEMINI_FREE_TIER_VERIFIED == 'YES' && secrets\.GEMINI_API_KEY \|\| '' \}\}/);
  assert.match(y, /GITHUB_MODELS_TOKEN: \$\{\{ github\.token \}\}/);
  assert.match(y, /models: read/);
  assert.match(y, /if: \$\{\{ steps\.verify\.outputs\.verified == 'yes' \}\}/);
  assert.match(y, /MERGE_ON:-off\}" = "on"/);
  assert.match(y, /SyntaxError before=/);
  assert.match(y, /branch=vibe-gym-data/);
  assert.doesNotMatch(y, /roblox-games\/\*\)\s*;;\s*\n\s*\*\.github/);
});

const edit = { file: GAME, search: 'local p = ui.target.AbsolutePosition', replace: 'if not ui.target then return nil end\n\tlocal p = ui.target.AbsolutePosition' };

test('무료 한도: 429 면 6시간 그 모델을 쉬게 하고, 계속 실패하는 모델은 맨 뒤로 보내며, 나머지는 원래 우선순위를 지킨다', () => {
  const now = Date.now();
  const P = ['gemini:a', 'gemini:b', 'codestral:c', 'groq:d'].map(name => ({ name }));
  let st = updateProviderStats({}, [{ name: 'gemini:a', ok: false, status: 429, message: 'GEMINI_a_HTTP_429' }, { name: 'gemini:b', ok: true }], 'gemini:b', now);
  assert.ok(st['gemini:a'].quotaUntil > now + 5 * 3600000);
  assert.deepEqual(rankProviders(P, st, now).map(p => p.name), ['gemini:b', 'codestral:c', 'groq:d']);          // a 는 쉼
  assert.deepEqual(rankProviders(P, st, now + 7 * 3600000).map(p => p.name), ['gemini:a', 'gemini:b', 'codestral:c', 'groq:d']);   // 6시간 뒤 복귀
  const bad = { 'gemini:b': { ok: 0, fail: 5 } };
  assert.deepEqual(rankProviders(P, bad, now).map(p => p.name), ['gemini:a', 'codestral:c', 'groq:d', 'gemini:b']);
  const out = updateProviderStats({}, [{ name: 'groq:d', ok: false, status: 503, message: 'GROQ_d_HTTP_503' }], null, now);
  assert.ok(out['groq:d'].quotaUntil > now && out['groq:d'].quotaUntil < now + 3600000);                         // 장애는 짧게
  const q = updateProviderStats({}, [{ name: 'x', ok: true }], '', now);                                          // 응답은 왔지만 수정안이 검증에서 거부됨 → 실패로 센다
  assert.equal(q.x.fail, 1);
});

test('문제의 모양(signature): 숫자·ID 가 달라도 같은 종류면 같고, 비슷한 문제는 유사도가 높다', () => {
  const a = { kind: 'error', fingerprint: 'fantasy-survival:console-errors', text: "콘솔 오류 3건. 첫 오류: Game:12462: attempt to index nil with 'AbsolutePosition'" };
  const b = { kind: 'error', fingerprint: 'mare-essentia:console-errors', text: "콘솔 오류 90건. 첫 오류: Game:77: attempt to index nil with 'AbsolutePosition'" };
  const c = { kind: 'background', fingerprint: 'fantasy-survival:sky-missing', text: '배경 연출 약함: 대기 있음, 하늘 없음' };
  assert.equal(signature(a), signature(b));
  assert.notEqual(signature(a), signature(c));
  assert.ok(similarity(signature(a), signature(b)) > 0.9);
  assert.ok(similarity(signature(a), signature(c)) < 0.2);
});

test('학습 전체 흐름: 처음엔 모델이 고치고 → 병합 뒤 해결이 확인되면 proven → 같은 문제가 다시 나오면 모델 없이 플레이북이 고친다', async () => {
  const now = Date.now();
  // 1) 처음: 모델이 고친다
  const root1 = mkRoot({ [GAME]: SRC });
  const llm = async () => ({ provider: 'fake', trace: [{ name: 'fake', ok: true }], text: JSON.stringify({ summary: 'nil 방어', edits: [edit] }) });
  const r1 = await runBrain({ orders: [order], ledger: emptyBrainLedger(), root: root1, llm, playbook: emptyPlaybook(), now });
  assert.equal(r1.ok, true);
  assert.ok(!r1.replayed);
  let { playbook, key } = addCandidate(emptyPlaybook(), { order, parsed: { summary: r1.summary, edits: r1.edits }, provider: r1.provider, now });
  assert.equal(playbook.entries[key].state, 'candidate');
  assert.equal(playbookReplay({ order, playbook, root: mkRoot({ [GAME]: SRC }) }), null);          // 아직 확인 전이라 재적용하지 않는다
  // 2) 병합 기록 → 지시서가 닫히면 RESOLVED, 항목은 proven
  let ledger = recordMerged(emptyBrainLedger(), { order, files: r1.files, provider: 'fake', sig: signature(order), pbKey: key }, 5, now);
  const closed = { ...order, resolvedAt: now + 1000 };
  const lab = labelOutcomes({ ledger, playbook, orders: [closed], now: now + 3600000 });
  assert.equal(lab.ledger.merged[0].label, 'RESOLVED');
  assert.equal(lab.playbook.entries[key].state, 'proven');
  assert.equal(lab.playbook.entries[key].successes, 1);
  // 3) 같은 모양의 문제가 다시 나오면 모델을 부르지 않는다
  const again = { ...order, text: "콘솔 오류 8건. 첫 오류: Game:99: attempt to index nil with 'AbsolutePosition'" };
  const root3 = mkRoot({ [GAME]: SRC });
  const noLlm = async () => { throw new Error('모델을 부르면 안 된다'); };
  const r3 = await runBrain({ orders: [again], ledger: emptyBrainLedger(), root: root3, llm: noLlm, playbook: lab.playbook, now });
  assert.equal(r3.ok, true);
  assert.equal(r3.replayed, true);
  assert.equal(r3.provider, 'playbook');
  assert.match(fs.readFileSync(path.join(root3, GAME), 'utf8'), /if not ui\.target then return nil end/);
  // 코드가 달라져 그 문장이 없으면 재적용하지 않고 모델로 넘어간다
  assert.equal(playbookReplay({ order: again, playbook: lab.playbook, root: mkRoot({ [GAME]: 'local y = 2\n' }) }), null);
});

test('해결이 안 된 병합은 NOT_RESOLVED 로 라벨하고, 실패가 쌓이면 그 방법은 bad 가 되어 다시 쓰지 않는다', () => {
  const now = Date.now();
  let { playbook, key } = addCandidate(emptyPlaybook(), { order, parsed: { summary: 's', edits: [edit] }, provider: 'fake', now });
  playbook.entries[key].state = 'proven'; playbook.entries[key].successes = 0;
  const ledger = { ...emptyBrainLedger(), merged: [{ at: now - 7 * 3600000, fp: order.fingerprint, pbKey: key }, { at: now - 8 * 3600000, fp: order.fingerprint, pbKey: key }] };
  const lab = labelOutcomes({ ledger, playbook, orders: [{ ...order, lastAt: now - 60000 }], now });
  assert.deepEqual(lab.ledger.merged.map(m => m.label), ['NOT_RESOLVED', 'NOT_RESOLVED']);
  assert.equal(lab.playbook.entries[key].failures, 2);
  assert.equal(lab.playbook.entries[key].state, 'bad');
  assert.equal(playbookReplay({ order, playbook: lab.playbook, root: mkRoot({ [GAME]: SRC }) }), null);
  // 6시간 안에는 아직 판단하지 않는다
  const early = labelOutcomes({ ledger: { ...emptyBrainLedger(), merged: [{ at: now - 3600000, fp: order.fingerprint, pbKey: key }] }, playbook, orders: [order], now });
  assert.equal(early.changed, 0);
});

test('성공 사례는 비슷한 문제를 모델에게 물을 때 예시로 붙고, 학습용 기록에서는 키가 지워진다', () => {
  const now = Date.now();
  let { playbook, key } = addCandidate(emptyPlaybook(), { order, parsed: { summary: 's', edits: [edit] }, provider: 'fake', now });
  playbook.entries[key].state = 'proven';
  const similar = { ...order, game: 'mare-essentia', fingerprint: 'mare-essentia:console-errors', text: "콘솔 오류 2건. 첫 오류: Menu:5: attempt to index nil with 'AbsolutePosition'" };
  assert.equal(examplesFor(similar, playbook).length, 1);
  assert.match(buildPrompt(similar, [{ file: 'f', from: 1, to: 2, body: '1| x' }], examplesFor(similar, playbook)), /PAST FIXES THAT WERE CONFIRMED/);
  assert.equal(examplesFor({ ...order, kind: 'background', fingerprint: 'g:sky-missing', text: '하늘 없음' }, playbook).length, 0);
  const key1 = 'AIza' + 'A'.repeat(35), tok = 'ghp_' + 'b'.repeat(30);
  const line = JSON.parse(datasetLine({ order, prompt: `key ${key1} and ${tok} and Bearer abcdefghijklmnopqrstuvwx`, responseText: 'ok', provider: 'p', outcome: 'APPLIED', now }));
  assert.doesNotMatch(JSON.stringify(line), /AIza|ghp_|abcdefghijklmnopqrstuvwx/);
  assert.equal(line.outcome, 'APPLIED');
  assert.equal(line.sig, signature(order));
  assert.ok(sanitize('x'.repeat(50000)).length === 20000);
});

test('워크플로: 플레이북·학습용 기록을 데이터 브랜치에서 가져오고 저장한다(main 아님, 2MB 상한)', () => {
  const y = fs.readFileSync('.github/workflows/vibe-brain.yml', 'utf8');
  assert.match(y, /brain-playbook\.json\?ref=vibe-gym-data/);
  assert.match(y, /brain-dataset\.jsonl\?ref=vibe-gym-data/);
  assert.match(y, /--playbook build\/brain-playbook\.json --dataset build\/brain-dataset\.jsonl/);
  assert.match(y, /-gt 2000000/);
  assert.equal((y.match(/git push/g) || []).length, 1);            // 푸시는 브랜치 한 곳뿐
  assert.ok(y.includes('origin "$branch"'));
  assert.ok(!y.includes('--force'));
});

test('모델 이름이 바뀌어도 목록에서 쓸 모델을 스스로 고른다(Groq·OpenRouter)', async () => {
  const { pickGroqModels, pickOpenRouterModels } = await import('../tools/vibe-llm.mjs');
  const g = pickGroqModels(['whisper-large-v3', 'llama-3.1-8b-instant', 'openai/gpt-oss-120b', 'llama-3.3-70b-versatile', 'meta-llama/llama-guard-4-12b']);
  assert.deepEqual(g.slice(0, 2), ['openai/gpt-oss-120b', 'llama-3.3-70b-versatile']);
  assert.ok(!g.some(x => /whisper|guard/.test(x)));
  const free = { prompt: '0', completion: '0' };
  const o = pickOpenRouterModels([
    { id: 'google/lyria-3-pro-preview', pricing: free }, { id: 'cohere/north-mini-code:free', pricing: free },
    { id: 'paid/model', pricing: { prompt: '0.1', completion: '0.1' } }, { id: 'openrouter/free', pricing: free },
    { id: 'nvidia/nemotron-3-ultra-550b-a55b:free', pricing: free }]);
  assert.equal(o[0], 'cohere/north-mini-code:free');
  assert.equal(o.at(-1), 'openrouter/free');
  assert.ok(!o.includes('paid/model') && !o.some(x => /lyria/.test(x)));
});

test('수정안의 검색 문구가 어긋나면 오류를 알려 주고 한 번 다시 받아 적용한다', async () => {
  const root = mkRoot({ [GAME]: SRC });
  const calls = [];
  const llm = async prompt => {
    calls.push(prompt);
    const search = calls.length === 1 ? '12| local p = ui.target.AbsolutePosition' : 'local p = ui.target.AbsolutePosition';
    return { provider: 'fake', trace: [], text: JSON.stringify({ summary: 'nil 방어', edits: [{ file: GAME, search, replace: 'if not ui.target then return nil end\n\tlocal p = ui.target.AbsolutePosition' }] }) };
  };
  const r = await runBrain({ orders: [order], ledger: emptyBrainLedger(), root, llm });
  assert.equal(r.ok, true);
  assert.equal(calls.length, 2);
  assert.match(calls[1], /PREVIOUS ANSWER WAS REJECTED: SEARCH_MATCHES_0/);
  assert.ok(LIMITS.contextChars <= 12000);
});

test('검증·커밋은 두뇌가 실제로 고친 파일만 대상으로 한다(LFS 때문에 섞인 파일 무시)', () => {
  const y = fs.readFileSync('.github/workflows/vibe-brain.yml', 'utf8');
  assert.doesNotMatch(y, /git diff --name-only/);
  assert.doesNotMatch(y, /git add -A/);
  assert.match(y, /brain-result\.json'\)\.files/);
});

test('수동 실행의 retry_now 는 쉬는 시간을 건너뛰지만 평소엔 지킨다', () => {
  const o = { fingerprint: 'g:x', kind: 'background' };
  const L = { attempts: { 'g:x': { n: 1, lastAt: Date.now() - 60000 } } };
  delete process.env.BRAIN_RETRY_NOW;
  assert.equal(pickOrder([o], L), null);
  process.env.BRAIN_RETRY_NOW = '1';
  try { assert.equal(pickOrder([o], L).fingerprint, 'g:x'); } finally { delete process.env.BRAIN_RETRY_NOW; }
  assert.match(fs.readFileSync('.github/workflows/vibe-brain.yml', 'utf8'), /BRAIN_RETRY_NOW: \$\{\{ github\.event\.inputs\.retry_now/);
});

test('Studio frames go only to an image-capable provider', async () => {
  const images = [{ mimeType: 'image/png', data: 'AA==' }];
  const requests = [];
  const providers = await buildProviders({
    env: { GEMINI_API_KEY: 'fake', VIBE_BRAIN_GEMINI_MODELS: 'gemini-3.8-flash', GITHUB_MODELS_TOKEN: 'fake' },
    fetchFn: async (url, init) => {
      requests.push({ url, body: JSON.parse(init.body) });
      return { ok: true, json: async () => ({ candidates: [{ content: { parts: [{ text: '{}' }] } }] }) };
    }
  });
  await askChain({ prompt: 'inspect', images, providers: providers.reverse() });
  assert.equal(requests.length, 1);
  assert.match(requests[0].url, /generativelanguage\.googleapis\.com/);
  assert.deepEqual(requests[0].body.contents[0].parts, [{ text: 'inspect' }, { inlineData: images[0] }]);
});

// [스튜디오] 매 회차 같은 시작 화면 3장만 보지 않고 아직 확인하지 않은 화면으로 순회한다.
test('무료 외부 AI는 10분마다 다른 Studio 스크린샷을 분석하고 확인된 장면을 소스별로 기억한다', () => {
  const source = fs.readFileSync('tools/vibe-brain.mjs', 'utf8');
  const workflow = fs.readFileSync('.github/workflows/vibe-brain.yml', 'utf8');
  for (const needle of [
    "readStudioVisualOrder(arg('studio-ref'), ledger.visualCoverage, arg('studio-dir'), localState)",
    'coverage.sourceRevision === revision',
    'reviewed.has(label)',
    'STUDIO_VISUAL_REVIEWED=',
    'visual.labels',
    "b.kind === 'visual'",
    'minGapMin: 10'
  ]) assert.ok(source.includes(needle), '필수 기능 누락: ' + needle);
  for (const needle of [
    "cron: '3-53/10 * * * *'",
    "workflows: ['Vibe Autopilot', 'Devloop Studio Capture',", "'Company Security Immune System'", "'Main Write Guard'", "'Owner Roblox Dedicated Private Experiences'",
    'for frames_branch in mare-essentia-studio-frames mare-essentia-autopilot-report',
    'STUDIO_SCREENSHOT_SOURCE_MATCH=',
    "github.event.workflow_run.path == '.github/workflows/devloop-studio.yml'",
    "vars.VIBE_BRAIN != 'off'",
    "VIBE2_GEMINI_FREE_TIER_VERIFIED == 'YES'"
  ]) assert.ok(workflow.includes(needle), '예약·무료 보장 누락: ' + needle);
});

test('스튜디오 실존 파일만 수정하고 다른 실제 파일·가짜 경로는 원자적으로 거부한다', async () => {
  const other = 'roblox-games/fantasy-survival/client/Other.client.luau';
  const missing = 'roblox-games/fantasy-survival/client/Ghost.client.luau';
  const root = mkRoot({ [GAME]: SRC, [other]: 'local another = 1\n' });
  const excerpt = findContext(root, { ...order, sourceFile: GAME });
  assert.equal(excerpt[0].file, GAME);
  const goodEdit = { file: GAME, search: 'local x = 1', replace: 'local x = 2' };
  const invalidExtra = { file: missing, search: 'local a = 1', replace: 'local a = 2' };
  const original = fs.readFileSync(path.join(root, GAME), 'utf8');
  assert.match(validateEdits(root, order, { edits: [invalidExtra] }).join(','), /FILE_MISSING/);
  assert.match(validateEdits(root, order, { edits: [{ file: other, search: 'local another = 1', replace: 'local another = 2' }] }, [GAME]).join(','), /FILE_NOT_IN_EVIDENCE/);
  assert.throws(() => applyEdits(root, { edits: [goodEdit, invalidExtra] }, order, [GAME, missing]), /BRAIN_EDIT_PREFLIGHT/);
  assert.equal(fs.readFileSync(path.join(root, GAME), 'utf8'), original);
  let calls = 0;
  const fake = async () => {
    calls++;
    return { provider: 'fake', trace: [{ name: 'fake', ok: true }], text: JSON.stringify({ summary: '가짜 파일', edits: [invalidExtra] }) };
  };
  const failed = await runBrain({ orders: [order], ledger: emptyBrainLedger(), root, llm: fake });
  assert.equal(failed.ok, false);
  assert.equal(calls, 2);
  assert.ok(failed.rejected.some(x => /FILE_NOT_IN_EVIDENCE/.test(x)));
  assert.equal(fs.readFileSync(path.join(root, GAME), 'utf8'), original);
});

test('무료 AI 역할별 배치는 실제 검수 성공만 학습하고 할당 시 무료·화면 제약을 유지한다', () => {
  const providers = [
    { name: 'gemini:flash', acceptsImages: true },
    { name: 'codestral:code' },
    { name: 'groq:code' }
  ];
  assert.deepEqual(rankProviders(providers, {}, 0, 'VISUAL').map(p => p.name), ['gemini:flash']);
  assert.equal(rankProviders(providers, {}, 0, 'CODE')[0].name, 'codestral:code');
  const now = Date.now();
  let ledger = recordMerged(emptyBrainLedger(), {
    order: { fingerprint: order.fingerprint, kind: 'error' },
    files: [GAME], provider: 'groq:code', sig: signature(order)
  }, 42, now - 60000);
  const outcomes = labelOutcomes({
    ledger, playbook: emptyPlaybook(),
    orders: [{ ...order, resolvedAt: now - 30000 }], now
  });
  assert.deepEqual(outcomes.ledger.providers['groq:code'].verified.DEBUG, { ok: 1, fail: 0 });
  assert.equal(rankProviders(providers, outcomes.ledger.providers, now, 'DEBUG')[0].name, 'groq:code');
  const repeat = labelOutcomes({ ...outcomes, orders: [{ ...order, resolvedAt: now - 30000 }], now: now + 1000 });
  assert.equal(repeat.ledger.providers['groq:code'].verified.DEBUG.ok, 1);
  const quota = { ...outcomes.ledger.providers, 'groq:code': { ...outcomes.ledger.providers['groq:code'], quotaUntil: now + 3600000 } };
  assert.notEqual(rankProviders(providers, quota, now, 'DEBUG')[0].name, 'groq:code');
});


test('Studio 사진 참조는 뒤이은 원본 fetch 에 의해 바뀌지 않는다', () => {
  const workflow = fs.readFileSync('.github/workflows/vibe-brain.yml', 'utf8');
  const capture = workflow.indexOf('frames_sha=$(git rev-parse --verify "FETCH_HEAD^{commit}"');
  const sourceFetch = workflow.indexOf('git fetch --no-tags --depth=1 origin "$source_sha"');
  const pin = workflow.indexOf('git update-ref refs/vibe/brain-studio-report "$frames_sha"');
  assert.ok(capture >= 0 && sourceFetch > capture && pin > sourceFetch,
    'Studio 증거 SHA 를 코드 SHA 재조회 전에 고정해야 한다');
  assert.match(workflow, /git show "\$frames_sha:report\.json"/);
  assert.match(workflow, /gh run download "\$capture_run"/);
  assert.match(workflow, /captureArtifact\.runId/);
  assert.match(workflow, /STUDIO_SCREENSHOT_EVIDENCE_COMMIT=/);
  assert.doesNotMatch(workflow, /git update-ref refs\/vibe\/brain-studio-report FETCH_HEAD/);
});


// [실제 호출 경로 보안] 기존 무료 모델은 유지하되 강제 비무료 모델·비용 발생 응답만 차단한다.
test('자동 개발 두뇌는 비무료 강제 모델을 제외하고 결제 요구 후 모델 교대를 멈춘다',async()=>{
  const fetchFn=async()=>({ok:true,json:async()=>({models:[]})});
  const logs=[];
  const providers=await buildProviders({env:{
    GEMINI_API_KEY:'fake', VIBE_BRAIN_GEMINI_MODELS:'gemini-3.8-pro,gemini-3.8-flash',
    OPENROUTER_API_KEY:'fake',
    VIBE_BRAIN_OPENROUTER_MODEL:'paid/model,google/gemma-4-31b-it:free'
  },fetchFn,log:x=>logs.push(x)});
  assert.deepEqual(providers.map(p=>p.name),
    ['gemini:gemini-3.8-flash','openrouter:google/gemma-4-31b-it:free']);
  assert.ok(logs.includes('GEMINI_NONFREE_FORCED_MODEL_BLOCKED'));
  assert.ok(logs.includes('OPENROUTER_NONFREE_FORCED_MODEL_BLOCKED'));
  let nextCalls=0;
  await assert.rejects(()=>askChain({prompt:'bounded',providers:[
    {name:'only-free',call:async()=>{throw new LlmError('HTTP_402',{status:402});}},
    {name:'other-free',call:async()=>{nextCalls++;return '{}';}}
  ]}),/FREE_AI_BILLING_BLOCKED_NO_FALLBACK/);
  assert.equal(nextCalls,0,'결제 요청이 나오면 다른 무료 공급자로 우회하지 않는다');
  const respondCost=async()=>({ok:true,json:async()=>({usage:{cost:0.01},
    choices:[{message:{content:'{}'}}],
    candidates:[{content:{parts:[{text:'{}'}]}}]})});
  await assert.rejects(()=>openaiCompatCall({
    url:'https://fixture.invalid',key:'fixture',model:'safe:free',prompt:'x',
    fetchFn:respondCost,name:'OPENROUTER'
  }),/NONZERO_COST_RESPONSE_BLOCKED/);
  await assert.rejects(()=>geminiCall({
    key:'fixture',model:'gemini-3.8-flash',prompt:'x',fetchFn:respondCost
  }),/NONZERO_COST_RESPONSE_BLOCKED/);
});


// [무료 모델 자동 순환] 무효한 출력 뒤에는 같은 모델을 반복하지 않고 다른 승인 모델을 우선한다.
test('무효 수정안 재시도는 다른 무료 공급자를 우선한다', async () => {
  const providers = [{name: 'groq:free-code'}, {name: 'openrouter:free-code'}];
  const now = Date.now();
  assert.deepEqual(rankProviders(providers, {}, now, 'DEBUG').map(p => p.name),
    ['groq:free-code', 'openrouter:free-code']);
  assert.deepEqual(rankProviders(providers, {}, now, 'DEBUG', 'groq:free-code').map(p => p.name),
    ['openrouter:free-code', 'groq:free-code']);
  assert.deepEqual(rankProviders(providers.slice(0, 1), {}, now, 'DEBUG', 'groq:free-code')
    .map(p => p.name), ['groq:free-code'], '다른 무료 모델이 없으면 기존 모델을 유지');
  const attempts = [];
  const llm = async (_prompt, _images, {role = '', retryAfterInvalid = ''} = {}) => {
    const selected = rankProviders(providers, {}, now, role, retryAfterInvalid)[0].name;
    attempts.push({selected, retryAfterInvalid});
    return {provider: selected, trace: [{name: selected, ok: true}],
      text: attempts.length === 1 ? 'invalid-json' : JSON.stringify({summary: 'nil 방어',
        edits: [{file: GAME, search: 'local p = ui.target.AbsolutePosition',
          replace: 'if not ui.target then return nil end\n\tlocal p = ui.target.AbsolutePosition'}]})};
  };
  const root = mkRoot({[GAME]: SRC});
  const result = await runBrain({orders: [order], ledger: emptyBrainLedger(), root, llm});
  assert.equal(result.ok, true);
  assert.deepEqual(attempts.map(row => row.selected), ['groq:free-code', 'openrouter:free-code']);
  assert.equal(attempts[1].retryAfterInvalid, 'groq:free-code');
  assert.equal(result.provider, 'openrouter:free-code');
  assert.match(fs.readFileSync(path.join(root, GAME), 'utf8'), /if not ui\.target then return nil end/);
});

test('증거가 준 책임 함수 줄을 중심으로 큰 파일 발췌를 만든다', () => {
  const body = Array.from({ length: 300 }, (_, i) => i === 199 ? 'function Pose.work(model)' : 'local filler' + i + ' = ' + i).join('\n') + '\n';
  const root = mkRoot({ [GAME]: body });
  const ctx = findContext(root, { ...order, sourceFile: GAME, sourceLine: 200 });
  assert.equal(ctx[0].file, GAME);
  assert.ok(ctx[0].from <= 200 && ctx[0].to >= 200, '책임 함수 줄이 발췌에 포함되어야 한다');
  assert.match(ctx[0].body, /function Pose\.work/);
});

test('Studio 촬영 장면을 실제 책임 함수의 파일·줄로 연결한다', async () => {
  const { captureSource } = await import('../tools/vibe-brain.mjs');
  const cases = {
    tab_trade: /openTradeHall/, ui_yard_inline: /renderYard/, qa_click_codex_to_tech: /RENDERERS\.tech/,
    harbor_motion_walk: /Pose\.makeR15Action/, harbor_npc_face_front: /drawFace/, field_entry: /FieldScene\.start/,
    v1_start: /VoyageScene\.play/, b2_mid: /NavalBattle\.play/,
    london_top: /PortScene\.build/, cape_town_oblique_sea: /PortScene\.build/,
    london_houses: /local function house/, london_resident: /spawnJobs/,
    london_animal_side: /local function animal/, london_animal_front: /local function animal/
  };
  for (const [label, re] of Object.entries(cases)) {
    const src = captureSource(process.cwd(), label);
    assert.ok(src, label + ' 책임 코드 없음');
    const line = fs.readFileSync(src.sourceFile, 'utf8').split('\n')[src.sourceLine - 1];
    assert.match(line, re, label);
  }
  assert.equal(captureSource(process.cwd(), 'c00_start'), null, '알 수 없는 장면은 추측하지 않는다');
  assert.equal(captureSource(process.cwd(), 'nonexistent_port_top'), null);
  assert.equal(captureSource(process.cwd(), 'cape_town_oblique_sea').portId, 'cape_town');
});

test('촬영본 분석 수정은 실제 화면 속성을 바꿀 때만 채택한다', async () => {
  const { visualDelta } = await import('../tools/vibe-brain.mjs');
  // 실제 사례(PR #14071): 화면 렌더러 안의 nil 보호만 추가 → 화면 변화 없음
  const nilGuard = ['return mkLabel(content, string.format("특산: %s", table.concat(h.produces, ", ")), 16, COLORS.text, true)',
    'return mkLabel(content, string.format("특산: %s", table.concat(h.produces or {}, ", ")), 16, COLORS.text, true)'];
  assert.equal(visualDelta(nilGuard[0], nilGuard[1]), false);
  assert.equal(visualDelta('frame.Size = UDim2.fromOffset(200, 40)', 'frame.Size = UDim2.fromOffset(240, 48)'), true);
  assert.equal(visualDelta('label.TextSize = 14', 'label.TextSize = 18'), true);
  assert.equal(visualDelta('local n = count + 1', 'local n = (count or 0) + 1'), false);
});

// [실물 화면 보관] 원본은 Git 기록에 추가하지 않고 1일 결과물로만 전달한다.
test('Studio screenshot artifact expires in one day and visual review verifies exact hashes', () => {
  const studio = fs.readFileSync('.github/workflows/devloop-studio.yml', 'utf8');
  const brain = fs.readFileSync('tools/vibe-brain.mjs', 'utf8');
  assert.match(studio, /retention-days: 1/);
  assert.match(studio, /filter: file => !imageExt\.test\(file\)/);
  assert.match(studio, /entry\.isFile\(\) && !imageExt\.test\(entry\.name\)/);
  assert.match(studio, /steps\.studio_photo_artifact\.outcome == 'success'/);
  assert.doesNotMatch(studio, /residentReviewFrames/);
  assert.match(brain, /checks\.sourceRevision !== revision/);
  assert.match(brain, /digest\('hex'\) !== hashes\.get\(file\)/);
});

// [항구 촬영] 정본 181곳을 10개씩 나누고 11개 구도를 모두 기록한다.
test('Mare port survey covers 181 unique ports without replacing primary QA reports', () => {
  const workflow = fs.readFileSync('.github/workflows/devloop-studio.yml', 'utf8');
  const generator = fs.readFileSync('roblox-games/mare-essentia/tools/devloop/generate_studio_survey.cjs','utf8');
  const root = 'roblox-games/mare-essentia/tools/devloop/studio-scripts/';
  const qa = JSON.parse(fs.readFileSync(root + 'mare-qa-click.json', 'utf8'));
  const town = JSON.parse(fs.readFileSync(root + 'mare-town.json', 'utf8'));
  const ports = qa.map(row => row.code?.match(/^-- \[항구 위치\] ([a-z0-9_]+)/)?.[1]).filter(Boolean);
  assert.equal(ports.length, 181);
  assert.equal(new Set(ports).size, 181);
  const names = ['01_top','02_plaza','03_street','04_dock','05_aerial','06_backstreet','07_wall','09_rural','10_economy','11_npc_front','12_npc_hair'];
  for (const name of names) {
    const i = town.findIndex(row => row.type === 'capture' && row.name === name);
    assert.ok(i >= 2);
    assert.equal(town[i-2].type, 'luau');
    assert.equal(town[i-1].type, 'wait');
  }
  assert.match(generator, /ports\.slice\(\(batch - 1\) \* 10, batch \* 10\)/);
  assert.match(generator, /CityPortVisualIdentity/);
  assert.match(workflow, /if \(!portBatch && !staleSource\) \{/);
  assert.match(workflow, /latest: \(portBatch \|\| staleSource\) \? \(prior\.latest \|\| null\) : record/);
  assert.match(workflow, /STUDIO_PORT_SURVEY_MAIN_CHANGED_RESTART_REQUIRED/);
  assert.match(workflow, /retention-days: 1/);
});

// [전체 지형] 원본 593 탐험과 27 해역을 기존 실제 장면으로 촬영한다.
test('Mare world survey binds exact site and sea identities and preserves manual controls', () => {
  const workflow=fs.readFileSync('.github/workflows/devloop-studio.yml','utf8');
  const generator = fs.readFileSync('roblox-games/mare-essentia/tools/devloop/generate_studio_survey.cjs','utf8');
  const base='roblox-games/mare-essentia/';
  const sites=fs.readFileSync(base+'src/ReplicatedStorage/Shared/Sites.luau','utf8');
  const ids=[...sites.matchAll(/^\s*\{\s*id\s*=\s*"([a-z0-9_]+)",\s*name\s*=\s*"[^"]+",\s*portId\s*=\s*"([a-z0-9_]+)"/gm)];
  assert.ok(ids.length>590);
  assert.equal(new Set(ids.map(m=>m[1])).size,ids.length);
  const seaDocs=fs.readdirSync(base+'docs/battle_backdrops/naval').filter(n=>n.endsWith('.md') && n!=='WORK_MID_FAR_BRIEF.md').map(n=>n.slice(0,-3)).sort();
  const seaSource=fs.readFileSync(base+'src/ReplicatedStorage/Shared/SeaAreas.luau','utf8');
  const seaBlock=seaSource.match(/SeaAreas\.PORTS = \{([\s\S]*?)\n\s*\}/)?.[1] || '';
  const seaIds=[...seaBlock.matchAll(/^\s*([a-z_]+) = "[a-z0-9_ ]+",/gm)].map(m=>m[1]).sort();
  assert.equal(seaIds.length,27);
  assert.deepEqual(seaDocs,seaIds);
  const manual=JSON.parse(fs.readFileSync(base+'tools/devloop/studio-scripts/mare-voyage-manual.json','utf8'));
  assert.ok(manual.some(row=>row.code?.includes('rings=true,firstVisit=true')));
  assert.ok(manual.some(row=>row.code?.includes('MANUAL_MODE_WRONG')));
  assert.match(generator,/FIELD_SURVEY_WRONG_SCENE/);
  assert.match(generator,/NAVAL_SURVEY_WRONG_SEA/);
  assert.match(generator,/MareNavalSurveyExit/);
  assert.match(workflow,/STUDIO_WORLD_SURVEY_LAST_BATCH_FINISHED/);
  assert.match(workflow,/generate_studio_survey\.cjs/);
  const temp=fs.mkdtempSync(path.join(os.tmpdir(),'mare-survey-tail-'));
  try {
    const root=path.resolve(base+'tools/devloop/studio-scripts');
    for(const [batch,start,end,climate] of [[79,590,ids.length,false],[474,584,588,true],[475,588,ids.length,true]]){
      const out=path.join(temp,String(batch)+'.json');
      execFileSync(process.execPath,[path.resolve('roblox-games/mare-essentia/tools/devloop/generate_studio_survey.cjs'),root,out,String(batch)],{encoding:'utf8'});
      const steps=JSON.parse(fs.readFileSync(out,'utf8'));
      const frames=steps.filter(x=>x.type==='capture');
      assert.ok(steps.some(x=>x.code?.includes('assert(#S=='+ids.length+',"FIELD_SURVEY_CATALOG_COUNT")')));
      assert.equal(frames.length,(end-start)*(climate?8:5));
      for(const id of ids.slice(start,end).map(x=>x[1]))assert.equal(frames.filter(x=>x.name.startsWith('field_'+id+'_')).length,climate?8:5,id);
      assert.equal(new Set(frames.map(x=>x.name)).size,frames.length);
    }
  } finally {fs.rmSync(temp,{recursive:true,force:true});}
});

// [항구 변형 촬영] 게임 정본의 발전 단계와 반구별 계절을 실제 장면 속성으로 검증한다.
test('Mare port variant survey checks display tier, season and weather without changing saves', () => {
  const workflow=fs.readFileSync('.github/workflows/devloop-studio.yml','utf8');
  const generator = fs.readFileSync('roblox-games/mare-essentia/tools/devloop/generate_studio_survey.cjs','utf8');
  assert.match(generator,/const variantStart = 107 \+ scenarios\.length/);
  assert.match(generator,/Array\.from\(\{length:6\}/);
  assert.match(generator,/PORT_SURVEY_SOURCE_TIER/);
  assert.match(generator,/PORT_SURVEY_WRONG_SEASON/);
  assert.match(generator,/PORT_SURVEY_WRONG_WEATHER/);
  assert.match(generator,/PORT_SURVEY_SEASON_DAY/);
  assert.match(workflow,/\$batch -eq \$end[\s\S]*STUDIO_WORLD_SURVEY_LAST_BATCH_FINISHED=\$end/);
  assert.match(workflow, /default: '525'/);
});

test('Mare field climate survey uses real seasonal weather and lighting in Studio only', () => {
  const workflow=fs.readFileSync('.github/workflows/devloop-studio.yml','utf8');
  const generator = fs.readFileSync('roblox-games/mare-essentia/tools/devloop/generate_studio_survey.cjs','utf8');
  const field=fs.readFileSync('roblox-games/mare-essentia/src/ReplicatedStorage/Shared/FieldScene.luau','utf8');
  assert.match(field,/local month = os\.date\("!\*t"\)\.month/);
  assert.match(field,/RunService:IsStudio\(\) and type\(opts\.studioCaptureMonth\)/);
  assert.match(field,/if RunService:IsStudio\(\) then\s+if type\(opts\.studioCaptureWeather\)/);
  assert.match(field,/table\.find\(weatherOptions, wanted\)/);
  assert.match(field,/biome\.clock = opts\.studioCaptureHour/);
  assert.match(field,/local clock = \(biome\.clock \+ \(now - clockStart\)/);
  assert.match(generator,/FIELD_SURVEY_WRONG_MONTH/);
  assert.match(generator,/FIELD_SURVEY_WRONG_PHASE/);
  assert.match(generator,/FIELD_SURVEY_PRECIPITATION_WRONG/);
  assert.match(generator,/FIELD_SURVEY_CLOCK_MISMATCH/);
});

test('Mare voyage weather and story survey use existing scenes without choosing or rewarding', () => {
  const workflow=fs.readFileSync('.github/workflows/devloop-studio.yml','utf8');
  const generator = fs.readFileSync('roblox-games/mare-essentia/tools/devloop/generate_studio_survey.cjs','utf8');
  const base='roblox-games/mare-essentia/src/';
  const game=fs.readFileSync(base+'StarterPlayer/Game.client.luau','utf8');
  const voyage=fs.readFileSync(base+'ReplicatedStorage/Shared/VoyageScene.luau','utf8');
  assert.match(game,/if not game:GetService\("RunService"\):IsStudio\(\) then return end\n\tlocal id = workspace:GetAttribute\("DevStory"\)/);
  assert.match(game,/preview\.submit = function\(\)/);
  assert.match(game,/StudioStoryChoices/);
  assert.match(voyage,/precip\.Name = "VoyagePrecipitation"/);
  assert.match(generator,/VOYAGE_SURVEY_WEATHER_NOT_RENDERED/);
  assert.match(generator,/STORY_SURVEY_RUNTIME_COUNT/);
  assert.match(generator,/STORY_SURVEY_CLOSED_NO_CHOICE/);
});

test('병합 후 실제 재검사 기록이 없으면 시간이 지나도 실패 학습하지 않는다', () => {
  const now = Date.now(), at = now - 8 * 3600000;
  const ledger = { ...emptyBrainLedger(), merged: [{ at, fp: order.fingerprint, provider: 'fake', kind: 'error' }] };
  const playbook = emptyPlaybook();
  for (const orders of [[], [{...order, lastAt: at - 1}], [{...order, resolvedAt: at - 1}]]) {
    const result = labelOutcomes({ledger, playbook, orders, now});
    assert.equal(result.changed, 0);
    assert.equal(result.ledger.merged[0].label, undefined);
  }
  const found = labelOutcomes({ledger, playbook, orders:[{...order,lastAt:at+1}],now});
  assert.equal(found.ledger.merged[0].label,'NOT_RESOLVED');
  const fixed = labelOutcomes({ledger,playbook,orders:[{...order,resolvedAt:at+1}],now});
  assert.equal(fixed.ledger.merged[0].label,'RESOLVED');
});
test('자동 수정기는 한 원장의 열린 작업과 해결 기록을 분리해서 사용한다', () => {
  const workflow = fs.readFileSync('.github/workflows/vibe-brain.yml','utf8');
  const brain = fs.readFileSync('tools/vibe-brain.mjs','utf8');
  assert.ok(workflow.includes('contents/autopilot-ledger.json?ref=vibe-gym-data'));
  assert.ok(workflow.includes('[.orders[] | select(.resolvedAt | not)]'));
  assert.ok(workflow.includes('--autopilot-ledger build/autopilot-ledger.json'));
  assert.ok(brain.includes('labelOutcomes({ ledger, playbook, orders: evidenceOrders })'));
});

test('visual repair preserves source scenario and reuses canonical Studio dispatch after merge',()=>{
  const brain=fs.readFileSync('tools/vibe-brain.mjs','utf8');
  const workflow=fs.readFileSync('.github/workflows/vibe-brain.yml','utf8');
  const dispatch=fs.readFileSync('.github/workflows/studio-autoqa.yml','utf8');
  assert.ok(brain.includes('path: checks.scriptPath, sha256: checks.scriptSha256'));
  assert.ok(brain.includes('!checks.portBatch'));
  assert.ok(workflow.includes('STUDIO_RETEST='));
  assert.ok(dispatch.includes('.merge_commit_sha == $sha'));
  assert.ok(dispatch.includes('.head.repo.full_name == $repo'));
  assert.ok(dispatch.includes('"$current_hash" == "$retest_hash"'));
  assert.ok(dispatch.includes('script="$retest_path"'));
  assert.ok(dispatch.includes('STUDIO_RELEASE_REGRESSION=FULL'));
  const calls=dispatch.split('\n').filter(line=>line.includes('gh workflow run devloop-studio.yml'));
  assert.equal(calls.length,2);
  assert.equal(calls.filter(line=>line.includes('script=$script')).length,1);
  assert.equal(calls.filter(line=>line.includes('-f backup_only=true')).length,1);
});

test('exact Studio retest hashes an inert local file and validates archived original checks',()=>{
  const dispatch=fs.readFileSync('.github/workflows/studio-autoqa.yml','utf8');
  assert.ok(dispatch.includes('base64 --decode "$retest_file.b64" > "$retest_file"'));
  assert.ok(dispatch.includes('sha256sum "$retest_file"'));
  assert.ok(dispatch.includes('contents/runs/$retest_run/checks.json?ref=mare-essentia-studio-frames'));
  assert.ok(dispatch.includes('.scriptPath == $path and .scriptSha256 == $hash'));
  assert.ok(dispatch.includes('STUDIO_EXACT_RETEST_UNVERIFIED=ORIGINAL_EVIDENCE_MISSING'));
});

test('병합기 경량 QA: 정확한 단독 변경만 허용하고 보호 검사를 유지한다', () => {
  const workflow = fs.readFileSync('.github/workflows/vibe-qa.yml','utf8');
  const block = workflow.split('      - name: Resolve exact development QA scope\n')[1].split('\n      - name:')[0];
  const script = block.split('        run: |\n')[1].split('\n').map(line=>line.replace(/^          /,'')).join('\n');
  const runnerPath = 'roblox-games/mare-essentia/tests/run.sh';
  const known = 'tools/devloop/merge_train.py';
  const root = mkRoot({[runnerPath]:fs.readFileSync(runnerPath,'utf8'),[known]:'original\n','qa/vibe-brain.test.mjs':'original\n','.github/workflows/vibe-qa.yml':'original\n','.github/workflows/vibe-brain.yml':'original\n','assets/game-session.js':'original\n'});
  const git = (...args)=>execFileSync('git',args,{cwd:root,stdio:['ignore','pipe','pipe']}).toString().trim();
  try {
    git('init','-q'); git('config','user.email','qa@example.invalid'); git('config','user.name','QA');
    git('add','.'); git('commit','-qm','base');
    const base=git('rev-parse','HEAD');
    const temp=path.join(root,'.git','qa-tmp'); fs.mkdirSync(temp);
    const output=path.join(temp,'output');
    function verify(changes, expected, invalid=false, event='push') {
      git('checkout','--detach',base);
      for (const [name,content] of Object.entries(changes)) {
        const file=path.join(root,name);
        if(content===null) fs.unlinkSync(file); else {fs.mkdirSync(path.dirname(file),{recursive:true});fs.writeFileSync(file,content);}
      }
      git('add','.');git('commit','-qm','candidate');
      const candidate=git('rev-parse','HEAD');
      if(event==='pull_request') {
        git('checkout','--detach',base);
        git('merge','--no-ff','-m','synthetic',candidate);
      }
      const head=git('rev-parse','HEAD');
      fs.writeFileSync(output,'');
      execFileSync('bash',['-c',script],{cwd:root,env:{...process.env,GITHUB_EVENT_NAME:event,PR_HEAD:event==='pull_request'?candidate:'',PR_BASE:invalid?'0'.repeat(40):base,PUSH_BEFORE:invalid?'0'.repeat(40):base,EVENT_SHA:head,RUNNER_TEMP:temp,GITHUB_OUTPUT:output},stdio:'pipe'});
      const actual=Object.fromEntries(fs.readFileSync(output,'utf8').trim().split('\n').map(line=>line.split('=')));
      assert.equal(actual.mode,expected);
      assert.equal(actual.content_only,'false');
    }
    verify({[known]:'changed\n'},'maintenance');
    verify({[known]:'changed\n','qa/vibe-brain.test.mjs':'changed\n'},'maintenance',false,'pull_request');
    verify({'.github/workflows/vibe-brain.yml':'changed\n'},'maintenance');
    verify({[known]:'changed\n','assets/game-session.js':'changed\n'},'full');
    verify({[known]:'changed\n','.github/workflows/vibe-qa.yml':'changed\n'},'full');
    verify({[known]:null},'full');
    verify({[known]:'changed\n','tools/unknown.py':'new\n'},'full');
    verify({'qa/vibe-brain.test.mjs':'changed\n'},'full');
    verify({[known]:'changed\n'},'full',true);
    verify({[known]:'changed\n'},'full',true,'pull_request');
    verify({[known]:'changed\n'},'full',false,'workflow_dispatch');
  } finally {fs.rmSync(root,{recursive:true,force:true});}
  for(const name of ['Test recursive development AI protection','Test game kit and session restore','Run integrated regression','Repository hygiene','Test art asset rights gate','Validate changed Roblox source synchronization and package binding']){
    const step=workflow.split('      - name: '+name+'\n')[1].split('\n      - name:')[0];
    assert.doesNotMatch(step,/^        if:.*maintenance/m);
  }
  assert.match(workflow,/grep -Fxq .*tools\/devloop\/merge_train\.py/);
});

test('병합 대기 신호는 하나로 합치고 기존 열린 후보 검색을 유지한다', () => {
  const flow=fs.readFileSync('.github/workflows/vibe-brain.yml','utf8');
  const job=flow.split('  maintenance:\n')[1].split('  sync:\n')[0];
  assert.match(job,/group: vibe-brain-maintenance\s+cancel-in-progress: false\s+queue: single/);
  assert.doesNotMatch(job,/queue: max|maintenance_event\.outputs\.skip/);
  assert.ok(job.includes('github.event.workflow_run.pull_requests[0].number > 0'));
  assert.ok(job.includes('MAINTENANCE_EVENT_HEAD: ${{ github.event_name == \'workflow_run\' && github.event.workflow_run.head_sha'));
  assert.ok(job.includes('toJSON(github.event.workflow_run.pull_requests.*.number)'));
  const train=fs.readFileSync('tools/devloop/merge_train.py','utf8');
  assert.ok(train.includes('page_size = 10'));
  assert.ok(train.includes('pages = min(100, (total + page_size - 1) // page_size)'));
  assert.match(job,/node tools\/company-shared-context\.mjs/);
  assert.match(job,/python3 tools\/devloop\/merge_train\.py --maintenance-ready/);
  assert.match(flow,/cron: '3-53\/10 \* \* \* \*'/);
  const code=String.raw`
import importlib.util,os
spec=importlib.util.spec_from_file_location("merge_train","tools/devloop/merge_train.py")
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
repo="hans1177/jaewoon-games";base="b"*40;old="f"*40
os.environ["MAINTENANCE_EVENT_HEAD"]=""
os.environ["MAINTENANCE_EVENT_PRS"]="[]"
os.environ["MAINTENANCE_VALIDATED_MAIN"]=base
os.environ["MARE_MAINTENANCE_REFRESH_TOKEN"]="test-app-token"
heads={1:"a"*40,2:"c"*40,3:"d"*40,4:"e"*40}
def simulate(mode):
    calls=[]
    def gh(path,method="GET",fields=None,*,token=None):
        if path.startswith("search/issues?"):
            assert "author%3Ahans1177" in path
            return 0,{"items":[{"number":n} for n in (1,2,3,4)]}
        if path.endswith("/git/ref/heads/main"):return 0,{"object":{"sha":base}}
        if path.endswith("/files?per_page=100"):return 0,[{"filename":"roblox-games/test/src/Example.luau","status":"modified"}]
        if "/actions/runs?" in path:
            sha=path.split("head_sha=")[1].split("&")[0]
            n=next(k for k,v in heads.items() if v==sha)
            b=old if n in (2,4) else base
            pending=n==3 and mode=="pending"
            failed=n==3 and mode=="refresh"
            return 0,{"workflow_runs":[{"id":i,"path":".github/workflows/"+p,"event":"pull_request","head_sha":sha,"head_repository":{"full_name":repo},"pull_requests":[{"number":n,"head":{"sha":sha},"base":{"sha":b}}],"status":"in_progress" if pending else "completed","conclusion":None if pending else "failure" if failed else "success"} for i,p in enumerate(["game-development-sync.yml","vibe-qa.yml"],1)]}
        if "/compare/" in path:return 0,{"behind_by":1}
        if path.endswith("/update-branch"):
            assert fields=={"expected_head_sha":heads[2]} and token=="test-app-token"
            calls.append("refresh");return 0,{}
        if path.endswith("/merge"):
            assert path.endswith("/pulls/3/merge") and fields=={"merge_method":"squash","sha":heads[3]}
            calls.append("merge");return 0,{"merged":True,"sha":"e"*40}
        if path.endswith("/dispatches"):
            assert "company-roblox-source-drift-sync.yml" in path
            calls.append("dispatch");return 0,{}
        if "/pulls/" in path:
            n=int(path.rsplit("/",1)[1])
            return 0,{"state":"closed" if n==1 else "open","draft":False,"mergeable_state":"clean","user":{"login":"hans1177"},"head":{"sha":heads[n],"repo":{"full_name":repo}},"base":{"sha":old if n in (2,4) else base,"ref":"main","repo":{"full_name":repo}},"changed_files":1}
        raise AssertionError(path)
    m.gh=gh
    assert m.maintenance_ready(repo)==0
    assert calls==({"merge":["merge","dispatch"],"pending":[],"refresh":["refresh"]}[mode]),(mode,calls)
for mode in ("merge","pending","refresh"):simulate(mode)
`;
  execFileSync('python3',['-c',code],{stdio:'pipe'});
});

// 기존 자동 화면 순환의 실제 후보 검증 및 안전 조건.
test('바이브 자동 병합: 수동 승인 없이 검사 결과·범위·최신 본판으로 결정', () => {
  const brain = fs.readFileSync('.github/workflows/vibe-brain.yml','utf8');
  assert.ok(brain.includes('python3 tools/devloop/merge_train.py --maintenance-ready'));
  assert.doesNotMatch(brain,/^concurrency:/m);
  const maintenance = brain.split('  maintenance:\n')[1].split('  sync:\n')[0];
  assert.match(maintenance,/group: vibe-brain-maintenance\s+cancel-in-progress: false\s+queue: single/);
  assert.match(maintenance,/MAINTENANCE_EVENT_HEAD:/);
  assert.match(maintenance,/MAINTENANCE_EVENT_PRS:/);
  assert.match(brain.split('  sync:\n')[1],/group: vibe-brain\s+cancel-in-progress: false/);
  const code = "import importlib.util\nspec = importlib.util.spec_from_file_location(\"merge_train\", \"tools/devloop/merge_train.py\")\nm = importlib.util.module_from_spec(spec)\nspec.loader.exec_module(m)\nrepo = \"hans1177/jaewoon-games\"\nsha, base = \"a\"*40, \"b\"*40\npr = {\"state\":\"open\",\"draft\":False,\"mergeable_state\":\"clean\",\"user\":{\"login\":\"hans1177\"},\"head\":{\"sha\":sha,\"repo\":{\"full_name\":repo}},\"base\":{\"sha\":base,\"ref\":\"main\",\"repo\":{\"full_name\":repo}},\"body\":\"\",\"changed_files\":2}\nfiles = [{\"filename\":p,\"status\":\"modified\"} for p in [\"tools/vibe-brain.mjs\",\"qa/vibe-brain.test.mjs\"]]\nruns = [{\"id\":i,\"path\":\".github/workflows/\"+p,\"event\":\"pull_request\",\"head_sha\":sha,\"head_repository\":{\"full_name\":repo},\"pull_requests\":[{\"number\":1,\"head\":{\"sha\":sha},\"base\":{\"sha\":base}}],\"status\":\"completed\",\"conclusion\":\"success\"} for i,p in enumerate([\"vibe-qa.yml\",\"vibe-regression.yml\",\"game-development-sync.yml\", \"company-security-immune.yml\", \"main-write-guard.yml\"],1)]\ndef simulate(mode):\n    calls=[]\n    design = mode in (\"design\", \"design_missing\")\n    design_file = {\"filename\":\"tools/company-nemotron-design-review.mjs\",\"status\":\"modified\"}\n    def gh(path, method=\"GET\", fields=None):\n        if path.startswith(\"search/issues?\"):\n            assert \"OWNER_AUTO_MERGE\" not in path\n            return 0,{\"items\":[{\"number\":1}],\"total_count\":648}\n        if path.endswith(\"/files?per_page=100\"):\n            return 0, files + ([design_file] if design else [{\"filename\":\".github/workflows/bad.yml\",\"status\":\"modified\"}] if mode==\"scope\" else [])\n        if \"/actions/runs?\" in path:\n            rows = runs[:-1] if mode==\"missing\" else [r for r in runs if not r[\"path\"].endswith(\"company-security-immune.yml\")] if mode==\"security_missing\" else [r for r in runs if not r[\"path\"].endswith(\"main-write-guard.yml\")] if mode==\"guard_missing\" else [dict(r, conclusion=\"skipped\") if r[\"path\"].endswith(\"company-security-immune.yml\") else r for r in runs] if mode==\"security_skipped\" else runs\n            if mode==\"design\":\n                rows = rows + [dict(runs[0], id=6, path=\".github/workflows/devloop-gates.yml\")]\n            return 0,{\"workflow_runs\":rows}\n        if path.endswith(\"/git/ref/heads/main\"): return 0,{\"object\":{\"sha\":base if mode!=\"stale\" else \"c\"*40}}\n        if path.endswith(\"/merge\"):\n            assert fields=={\"merge_method\":\"squash\",\"sha\":sha}\n            calls.append(\"merge\"); return 0,{\"merged\":True,\"sha\":\"d\"*40}\n        if path.endswith(\"/dispatches\"): calls.append(\"dispatch\"); return 0,{}\n        if path.endswith(\"/pulls/1\"):\n            row=dict(pr)\n            if design or mode==\"scope\": row[\"changed_files\"]=3\n            if mode==\"bot\": row[\"user\"]={\"login\":\"github-actions[bot]\"}\n            if mode==\"draft\": row[\"draft\"]=True\n            if mode==\"foreign\": row[\"head\"]={\"sha\":sha,\"repo\":{\"full_name\":\"foreign/fork\"}}\n            return 0,row\n        raise AssertionError(path)\n    m.gh=gh\n    assert m.maintenance_ready(repo)==0\n    assert calls==([\"merge\",\"dispatch\"] if mode in (\"ok\",\"design\") else []), (mode,calls)\nfor mode in [\"ok\",\"missing\",\"security_missing\",\"guard_missing\",\"security_skipped\",\"stale\",\"scope\",\"bot\",\"draft\",\"foreign\",\"design\",\"design_missing\"]: simulate(mode)\nruns[0][\"conclusion\"]=\"failure\"\nsimulate(\"failure\")\nruns[0][\"conclusion\"]=\"success\"\nruns[0][\"status\"]=\"in_progress\"\nsimulate(\"pending\")\n";
  execFileSync('python3',['-c',code],{stdio:'pipe'});
});

test('마레 자동 병합: 브랜치 갱신 실패 상태만 기록하고 응답 비공개 유지', () => {
  const code = String.raw`
import contextlib, importlib.util, io, subprocess
from unittest.mock import patch
spec=importlib.util.spec_from_file_location('merge_train','tools/devloop/merge_train.py')
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
path='repos/hans1177/jaewoon-games/pulls/17040/update-branch'
for rc,err,expected in [(1,'gh: denied private-response (HTTP 403)','403'),(1,'gh: conflict private-response (HTTP 422)','422'),(1,'private-response network failure','UNKNOWN'),(0,'','')]:
    stream=io.StringIO()
    with patch.object(m.subprocess,'run',return_value=subprocess.CompletedProcess([],rc,'{}',err)):
        with contextlib.redirect_stdout(stream):
            result=m.gh(path,'PUT',{'expected_head_sha':'a'*40},token='private-token')
    assert result==(rc,{}),result
    assert stream.getvalue()==('MAINTENANCE_AUTO_MERGE_REFRESH_HTTP=17040:'+expected+'\n' if expected else ''),stream.getvalue()
    assert 'private-response' not in stream.getvalue() and 'private-token' not in stream.getvalue()
with patch.object(m.subprocess,'run',return_value=subprocess.CompletedProcess([],1,'{}','gh: denied (HTTP 403)')):
    stream=io.StringIO()
    with contextlib.redirect_stdout(stream):m.gh(path,'GET')
    assert not stream.getvalue()
`;
  execFileSync('python3',['-c',code],{stdio:'pipe'});
});

test('마레 자동 병합: 신뢰된 원본 수정 범위와 독립 검사 전부 필요', () => {
  const code = String.raw`
import importlib.util, os
spec=importlib.util.spec_from_file_location("merge_train","tools/devloop/merge_train.py")
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
repo="hans1177/jaewoon-games";sha="a"*40;base="b"*40
paths=["game-development-sync.yml","company-security-immune.yml","main-write-guard.yml","owner-roblox-dedicated-private-experiences.yml"]
def simulate(mode):
    calls=[]; main_reads=[]
    validated = mode in ("stale_validated", "approval_stale_validated")
    if validated: os.environ["MAINTENANCE_VALIDATED_MAIN"]=base
    else: os.environ.pop("MAINTENANCE_VALIDATED_MAIN",None)
    os.environ["MARE_MAINTENANCE_REFRESH_TOKEN"] = "" if mode=="stale_noauth" else "test-app-token"
    os.environ["MAINTENANCE_EVENT_HEAD"] = ("c"*40 if mode=="event_stale" else sha) if mode.startswith("event_") else ""
    os.environ["MAINTENANCE_EVENT_PRS"] = "[1,1]" if mode!="event_invalid" else "[true]"
    files=["tools/devloop/assets_wanted.py","qa/company-roblox-dedicated-experience.test.mjs"]
    if mode in ("visual","visual_missing","visual_noqa"):
        files+=["tools/devloop/studio_report.py","roblox-games/mare-essentia/docs/ASSET_MANAGEMENT.md"]
    if mode=="visual_noqa":files.remove("qa/company-roblox-dedicated-experience.test.mjs")
    if mode=="noqa":files=files[:1]
    if mode=="unrelated":files+=["roblox-games/mare-essentia/src/ServerScriptService/Combat.server.luau"]
    pr={"state":"open","draft":False,"mergeable_state":"clean","user":{"login":"hans1177"},"head":{"sha":sha,"repo":{"full_name":repo}},"base":{"sha":base,"ref":"main","repo":{"full_name":repo}},"changed_files":len(files)}
    if mode in ("unstable","unstable_pending","approval_stale","approval_current","approval_failure","approval_foreign"):pr["mergeable_state"]="unstable"
    def gh(path,method="GET",fields=None,*,token=None):
        if not path.endswith("/update-branch"): assert token is None
        if path.startswith("search/issues?"):
            assert not mode.startswith("event_")
            assert "base%3Amain" in path and "draft%3Afalse" in path
            return 0,{"items":[{"number":1},{"number":2}] if validated else [{"number":1}]}
        if path.endswith("/files?per_page=100"):
            assert mode!="large_scope"
            return 0,[{"filename":p,"status":"modified"} for p in files]
        if "/actions/runs?" in path:
            rows=[{"id":i,"path":".github/workflows/"+p,"event":"pull_request","head_sha":sha,"head_repository":{"full_name":repo},"pull_requests":[{"number":1,"head":{"sha":sha},"base":{"sha":base}}],"status":"completed","conclusion":"success"} for i,p in enumerate(paths,1)]
            if mode in ("visual","visual_missing","visual_noqa"):
                for path in (["devloop-gates.yml","vibe-qa.yml"] if mode!="visual_missing" else ["vibe-qa.yml"]):
                    rows.append(dict(rows[0],id=len(rows)+1,path=".github/workflows/"+path))
            if mode=="missing":rows=rows[:-1]
            if mode.startswith("approval_"):
                for row in rows:
                    row.update(conclusion="action_required",actor={"login":"github-actions[bot]"})
                if mode=="approval_failure": rows[1]["conclusion"]="failure"
                if mode=="approval_foreign": rows[1]["actor"]={"login":"other"}
            if mode=="failure":rows[1]["conclusion"]="failure"
            if mode in ("pending","unstable_pending","stale_pending"):rows[2]["status"]="in_progress"
            return 0,{"workflow_runs":rows}
        if path.endswith("/git/ref/heads/main"):
            main_reads.append(path)
            return 0,{"object":{"sha":"c"*40 if (validated and len(main_reads)>1) or mode in ("stale","stale_pending","stale_noauth","approval_stale","approval_failure","approval_foreign","event_refresh") else base}}
        if "/compare/" in path:
            assert path.endswith(("b" if mode=="approval_current" else "c")*40+"..."+sha)
            return 0,{"behind_by":0 if mode=="approval_current" else 1}
        if path.endswith("/update-branch"):
            assert method=="PUT" and fields=={"expected_head_sha":sha} and token=="test-app-token"
            calls.append("refresh");return 0,{}
        if path.endswith("/pulls/1"):
            assert mode!="event_invalid"
            return 0,dict(pr,changed_files=101) if mode=="large_scope" else pr
        if path.endswith("/merge"):calls.append("merge");return 0,{"merged":True,"sha":"c"*40}
        if path.endswith("/dispatches"):assert "owner-mare-essentia-assets.yml" in path;calls.append("dispatch");return 0,{}
        raise AssertionError(path)
    m.gh=gh
    assert m.maintenance_ready(repo)==0
    assert calls==(["merge","dispatch"] if mode in ("ok","visual","event_ok") else ["refresh"] if mode in ("stale","approval_stale") else []),(mode,calls)
    if validated: assert len(main_reads)==2,(mode,main_reads)
    os.environ.pop("MAINTENANCE_VALIDATED_MAIN",None)
for mode in ("ok","noqa","unrelated","missing","failure","pending","visual","visual_missing","visual_noqa","unstable","unstable_pending","stale","stale_pending","stale_noauth","approval_stale","approval_current","approval_failure","approval_foreign","event_ok","event_stale","event_invalid","event_refresh","large_scope","stale_validated","approval_stale_validated"):simulate(mode)
`;
  execFileSync('python3',['-c',code],{stdio:'pipe'});
});

test('자동병합: 동일 head·동일 전체 트리의 성공 증빙만 재사용', () => {
  const code = String.raw`
import importlib.util, os
spec=importlib.util.spec_from_file_location("merge_train","tools/devloop/merge_train.py")
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
repo="hans1177/jaewoon-games";sha="a"*40;base="b"*40;old="c"*40
os.environ.pop("MAINTENANCE_EVENT_HEAD",None)
os.environ.pop("MAINTENANCE_VALIDATED_MAIN",None)
os.environ["MARE_MAINTENANCE_REFRESH_TOKEN"]=""
paths=["vibe-qa.yml","vibe-regression.yml","game-development-sync.yml","company-security-immune.yml","main-write-guard.yml"]
def simulate(mode):
    calls=[]
    pr={"state":"open","draft":False,"mergeable_state":"clean","user":{"login":"hans1177"},"head":{"sha":sha,"repo":{"full_name":repo}},"base":{"sha":base,"ref":"main","repo":{"full_name":repo}},"changed_files":2}
    def gh(path,method="GET",fields=None,*,token=None):
        if path.startswith("search/issues?"):return 0,{"items":[{"number":1}]}
        if path.endswith("/pulls/1"):return 0,pr
        if path.endswith("/files?per_page=100"):return 0,[{"filename":p,"status":"modified"} for p in ["tools/devloop/merge_train.py","qa/vibe-brain.test.mjs"]]
        if "/actions/runs?" in path:
            rows=[{"id":i,"path":".github/workflows/"+p,"event":"pull_request","head_sha":sha,"head_repository":{"full_name":repo},"pull_requests":[{"number":1,"head":{"sha":sha},"base":{"sha":old}}],"status":"completed","conclusion":"success"} for i,p in enumerate(paths,1)]
            if mode in ("pending","failure","skipped","mixed"):
                rows.append(dict(rows[0],id=100,pull_requests=[{"number":1,"head":{"sha":sha},"base":{"sha":base}}],status="in_progress" if mode=="pending" else "completed",conclusion="failure" if mode=="failure" else "skipped" if mode=="skipped" else "success"))
            return 0,{"workflow_runs":rows}
        if "/git/commits/" in path:
            ref=path.rsplit("/",1)[-1];calls.append("tree")
            return 0,{"sha":ref,"tree":{"sha":"d"*40 if mode!="different" or ref==old else "e"*40}}
        if path.endswith("/git/ref/heads/main"):return 0,{"object":{"sha":base}}
        if "/compare/" in path:return 0,{"behind_by":1}
        if path.endswith("/merge"):calls.append("merge");return 0,{"merged":True,"sha":"f"*40}
        if path.endswith("/dispatches"):calls.append("dispatch");return 0,{}
        raise AssertionError(path)
    m.gh=gh
    assert m.maintenance_ready(repo)==0
    assert calls==(["tree","tree","merge","dispatch"] if mode=="same" else ["tree","tree"] if mode=="different" else []),(mode,calls)
for mode in ("same","different","pending","failure","skipped","mixed"):simulate(mode)
`;
  execFileSync('python3',['-c',code],{stdio:'pipe'});
});

test('마레 경량화와 주민 등록의 정확한 파일 조합만 기존 자동 병합 대상', () => {
  const code = String.raw`
import importlib.util, os
spec=importlib.util.spec_from_file_location("merge_train","tools/devloop/merge_train.py")
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
repo="hans1177/jaewoon-games";sha="a"*40;base="b"*40
os.environ.pop("MAINTENANCE_EVENT_HEAD",None)
light=[".github/workflows/devloop-gates.yml","qa/mare-essentia-datastore-name.test.mjs","roblox-games/mare-essentia/tests/run.sh"]
resident=[".github/workflows/devloop-gates.yml",".github/workflows/owner-mare-essentia-assets.yml","qa/vibe-engine-v8.test.mjs","tools/devloop/register_asset.py","tools/devloop/glb_preview.py","tools/mare-essentia-upload-assets.mjs"]
intake=[".github/workflows/vibe-qa.yml","qa/vibe-brain.test.mjs","roblox-games/mare-essentia/tests/run.sh"]
intake_existing_qa=[p for p in intake if not p.startswith("qa/")]
checks=["game-development-sync.yml","company-security-immune.yml","main-write-guard.yml","devloop-gates.yml","vibe-qa.yml"]
def simulate(scope,mode):
    calls=[]
    files=list(scope)
    if mode=="extra": files.append("company-learning/platform-release-roadmap.json")
    if mode=="partial": files=[p for p in files if p!="roblox-games/mare-essentia/tests/run.sh"] if scope in (intake,intake_existing_qa) else [p for p in files if not p.startswith("qa/")]
    required=checks+(["vibe-regression.yml"] if scope in (resident,intake) else [])
    pr={"state":"open","draft":False,"mergeable_state":"clean","user":{"login":"hans1177"},"head":{"sha":sha,"repo":{"full_name":repo}},"base":{"sha":base,"ref":"main","repo":{"full_name":repo}},"changed_files":len(files)}
    def gh(path,method="GET",fields=None,*,token=None):
        if path.startswith("search/issues?"):return 0,{"items":[{"number":1}]}
        if path.endswith("/files?per_page=100"):return 0,[{"filename":p,"status":"modified"} for p in files]
        if "/actions/runs?" in path:
            rows=[{"id":i,"path":".github/workflows/"+p,"event":"pull_request","head_sha":sha,"head_repository":{"full_name":repo},"pull_requests":[{"number":1,"head":{"sha":sha},"base":{"sha":base}}],"status":"completed","conclusion":"success"} for i,p in enumerate(required,1)]
            if mode=="missing":rows.pop()
            if mode=="failed":rows[1]["conclusion"]="failure"
            if mode=="pending":rows[3]["status"]="in_progress"
            return 0,{"workflow_runs":rows}
        if path.endswith("/git/ref/heads/main"):return 0,{"object":{"sha":base}}
        if path.endswith("/pulls/1"):return 0,pr
        if path.endswith("/merge"):
            assert fields=={"merge_method":"squash","sha":sha}
            calls.append("merge");return 0,{"merged":True,"sha":"c"*40}
        if path.endswith("/dispatches"):
            assert scope==resident and "owner-mare-essentia-assets.yml" in path
            calls.append("dispatch");return 0,{}
        raise AssertionError(path)
    m.gh=gh
    assert m.maintenance_ready(repo)==0
    assert calls==((["merge","dispatch"] if scope==resident else ["merge"]) if mode=="ok" else []),(scope,mode,calls)
for scope in (light,resident,intake,intake_existing_qa):
    for mode in ("ok","extra","partial","missing","failed","pending"):simulate(scope,mode)
`;
  execFileSync('python3',['-c',code],{stdio:'pipe'});
});

test('일반 게임 개발 범위 자동병합과 보호 대상', () => {
  const code = String.raw`
import importlib.util,os
spec=importlib.util.spec_from_file_location("merge_train","tools/devloop/merge_train.py")
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
repo="hans1177/jaewoon-games";sha="a"*40;base="b"*40
os.environ.pop("MAINTENANCE_EVENT_HEAD",None)
os.environ["MARE_MAINTENANCE_REFRESH_TOKEN"]="test-app-token"
sync="game-development-sync.yml";security="company-security-immune.yml";vibe="vibe-qa.yml";gates="devloop-gates.yml";guard="main-write-guard.yml";reg="vibe-regression.yml"
def simulate(files,checks,expected,mode="ok"):
    calls=[]
    pr={"state":"open","draft":False,"mergeable_state":"behind" if mode=="behind" else "clean","user":{"login":"hans1177"},"head":{"sha":sha,"repo":{"full_name":repo}},"base":{"sha":base,"ref":"main","repo":{"full_name":repo}},"changed_files":len(files)}
    def gh(path,method="GET",fields=None,*,token=None):
        if path.startswith("search/issues?"):return 0,{"items":[{"number":1}]}
        if path.endswith("/files?per_page=100"):return 0,[f if isinstance(f,dict) else {"filename":f,"status":"modified"} for f in files]
        if "/actions/runs?" in path:
            rows=[{"id":i,"path":".github/workflows/"+p,"event":"pull_request","head_sha":sha,"head_repository":{"full_name":repo},"pull_requests":[{"number":1,"head":{"sha":sha},"base":{"sha":base}}],"status":"completed","conclusion":"success"} for i,p in enumerate(checks,1)]
            if mode=="failed":rows[0]["conclusion"]="failure"
            if mode=="pending":rows[0]["status"]="in_progress"
            if mode=="missing":rows.pop()
            return 0,{"workflow_runs":rows}
        if path.endswith("/git/ref/heads/main"):return 0,{"object":{"sha":base}}
        if path.endswith("/pulls/1"):return 0,pr
        if "/compare/" in path:return 0,{"behind_by":1}
        if path.endswith("/update-branch"):
            assert fields=={"expected_head_sha":sha} and token=="test-app-token"
            calls.append("refresh");return 0,{}
        if path.endswith("/merge"):
            assert fields=={"merge_method":"squash","sha":sha}
            calls.append("merge");return 0,{"merged":True,"sha":"c"*40}
        if path.endswith("/dispatches"):
            workflow=path.split("/")[-2]
            assert fields==({"ref":"main","inputs":{"merged_pr_number":"1"}} if workflow=="company-roblox-source-drift-sync.yml" else {"ref":"main"}),fields
            calls.append(workflow);return 0,{}
        raise AssertionError(path)
    m.gh=gh
    assert m.maintenance_ready(repo)==0
    assert calls==expected,(files,mode,calls,expected)
native="company-roblox-source-drift-sync.yml"
web=[{"filename":"web-games/new-game/src/new-ui.js","status":"added"}]
rb=["roblox-games/fantasy-survival/src/NewCombat.luau"]
mare=["roblox-games/mare-essentia/src/ServerScriptService/NewQuest.luau"]
simulate(web,[sync],[])
simulate(rb+web,[sync,vibe],[])
simulate(["qa/vibe-browser-smoke.mjs"],[sync,vibe,reg],[])
simulate(rb,[sync,vibe],["merge",native])
simulate(mare,[sync,vibe,gates],["merge","studio-autoqa.yml",native])
simulate(["assets/shared/characters/new.glb"],[sync,vibe],["merge",native])
simulate(["tools/devloop/new_game_validator.py","qa/vibe-new-game.test.mjs"],[sync,security,vibe,reg],["merge",native])
simulate(["tools/devloop/merge_train.py","qa/vibe-brain.test.mjs"],[sync,security,vibe,reg,guard],["merge",native])
simulate(rb,[sync,vibe],["refresh"],"behind")
for mode in ("missing","failed","pending"):simulate(rb,[sync,vibe],[],mode)
simulate(rb,[sync,security,vibe],[],"failed")
for bad in ("company-learning/platform-release-roadmap.json","tools/company-security-steward.mjs",".github/workflows/owner-new-experience.yml","unity-games/test/main.cs","web-games/test/.env","assets/vibe-company-development-flow.js","qa/company-security-steward.test.mjs"):
    simulate(rb+[bad],[sync,security,vibe,gates,guard,reg],[])
simulate([{"filename":"roblox-games/test/src/new.luau","previous_filename":"roblox-games/test/src/old.luau","status":"renamed"}],[sync,security,vibe],["merge",native])
simulate([{"filename":"roblox-games/test/src/new.luau","previous_filename":"roblox-games/other/src/old.luau","status":"renamed"}],[sync,security,vibe],[])
simulate([{"filename":"roblox-games/test/src/save.luau","status":"removed"}],[sync,security,vibe],[])
simulate(["tools/devloop/new_game_validator.py"],[sync,security,vibe],[])
# 실제 #17267 형태: 검수 보류 폴더로 동일 원본과 증빙만 이동.
uploader="tools/mare-essentia-upload-assets.mjs"
root="roblox-games/mare-essentia/assets/"
hold=root+"inbox-hold/Town/"
inbox=root+"inbox/Town/"
moves=[{"filename":hold+p,"previous_filename":inbox+p,"status":"renamed","additions":0,"deletions":0,"changes":0}
       for p in ("london_bld_bakery.glb","london_bld_bakery.glb.license.json")]
register="owner-mare-essentia-assets.yml"
required=[sync,security,vibe,gates]
simulate([uploader]+moves,required,["merge",register,native])
for mode in ("missing","failed","pending"):simulate([uploader]+moves,required,[],mode)
simulate([uploader]+moves,[sync,vibe,gates],[])
simulate([uploader],required,[])
simulate([uploader]+moves[:1],required,[])
simulate([uploader]+[dict(moves[0],changes=1),moves[1]],required,[])
simulate([uploader]+[dict(moves[0],previous_filename=inbox+"different.glb"),moves[1]],required,[])
simulate([uploader]+moves+["tools/devloop/new_game_validator.py"],required,[])
simulate([uploader]+moves+["company-learning/security-immune-system.json"],required+[guard],[])
simulate([root+"inbox/Town/new.glb"],[sync,vibe,gates],["merge",register,native])

`;
  execFileSync('python3',['-c',code],{stdio:'pipe'});
  const brain=fs.readFileSync('.github/workflows/vibe-brain.yml','utf8');
  assert.doesNotMatch(brain.split('  maintenance:\n')[1].split('  sync:\n')[0],/startsWith\(github.event.workflow_run.head_branch, 'mare-'\)/);
  assert.match(brain,/node tools\/company-shared-context\.mjs/);
});

test('visual brain candidate uses existing QA, exact Studio and guarded merge', () => {
  const brain = fs.readFileSync('.github/workflows/vibe-brain.yml', 'utf8');
  const studio = fs.readFileSync('.github/workflows/devloop-studio.yml', 'utf8');
  assert.ok(brain.includes('BRAIN_VISUAL_STUDIO_RECHECK=DISPATCHED'));
  assert.ok(brain.includes('BRAIN_VISUAL_AUTO_MERGE=OWNER_SWITCH_OFF'));
  assert.ok(brain.includes('BRAIN_VISUAL_QA_DISPATCHED'));
  assert.ok(studio.includes('BRAIN_VISUAL_BASELINE_UNVERIFIED'));
  assert.ok(studio.includes('BRAIN_VISUAL_CANDIDATE_PARENT_MISMATCH'));
  assert.ok(studio.includes('BRAIN_VISUAL_DIFF_NOT_VISUAL_ONLY'));
  assert.ok(studio.includes('BRAIN_VISUAL_QA_UNVERIFIED'));
  assert.ok(studio.includes('DESIGN_AUTO_MERGE=BLOCKED_VISUAL_QA'));
  assert.ok(studio.includes('--match-head-commit'));
  assert.ok(studio.includes('BRAIN_VISUAL_POST_MERGE_RECHECK=DISPATCHED'));
});
test('automatic visual diff rejects incomplete, protected and nonvisual changes', async () => {
  const {validateBrainVisualDiff} = await import('../tools/company-nemotron-design-review.mjs');
  const check = (patch, additions=1, deletions=1) => validateBrainVisualDiff([{status:'modified', patch, additions, deletions}]);
  assert.equal(check('@@ -1 +1 @@\n-frame.TextSize = 14\n+frame.TextSize = 18'), true);
  assert.equal(check('@@ -1 +1,2 @@\n-frame.TextSize = 14\n+frame.TextSize = 18\n+reward = 100',2), false);
  assert.equal(check('@@ -1 +1 @@\n-Humanoid.Health = 10\n+Humanoid.Health = 20'), false);
  assert.equal(check('@@ -1 +1 @@\n-local x = 1\n+local x = 2'), false);
  assert.equal(check('@@ -1 +1 @@\n-frame.TextSize = 14\n+frame.TextSize = 18',2,2), false);
});

test('무료 이미지 모델 없이 기존 Studio 자체 측정·동일 근거 재사용·이전 회차 비교를 수행한다', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'vibe-local-visual-'));
  try {
    const generate = (value) => execFileSync('python3', ['-c',
      'from PIL import Image; import sys; Image.new("RGB",(32,18),(int(sys.argv[2]),)*3).save(sys.argv[1])',
      path.join(dir,'tab_trade-0.png'), String(value)]);
    const manifest = () => {
      const file = path.join(dir,'tab_trade-0.png');
      fs.copyFileSync(file, path.join(dir,'tab_harbor-0.png'));
      const sha256 = crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');
      return ['tab_trade-0.png','tab_harbor-0.png'].map(name=>({name,sha256,width:32,height:18}));
    };
    const checks = (runId, rows) => ({runId,sourceRevision:'a'.repeat(40),scriptSha256:'b'.repeat(64),
      result:'PASS',errors:[],captureArtifact:{runId,retentionDays:1},screenshotComparison:rows,
      screenshotFrameAudit:{checked:rows.length,invalid:0},summary:{capturedFrames:rows.length}});
    generate(10);
    const rows = manifest(), first = measureStudioFrames(checks('12345', rows),dir);
    assert.equal(first.status,'MEASURED_NOT_SEMANTIC');
    assert.equal(first.uniqueImages,1);
    assert.equal(first.flags,2);
    assert.equal(first.frames[rows[0].name].mean,10);
    assert.equal(first.frames[rows[0].name].contrast,0);
    assert.equal(first.frames[rows[0].name].flat,1);
    assert.equal(first.frames[rows[0].name].flatBorders,4);
    assert.equal(measureStudioFrames(checks('12345',rows),dir,first),first);
    generate(90);
    const next = manifest().map((row,i)=>({...row,baseline:{runId:'12345',name:rows[i].name,sha256:rows[i].sha256}}));
    const second = measureStudioFrames(checks('12346',next),dir,first);
    assert.equal(second.compared,2);
    assert.equal(second.frames[rows[0].name].delta.pixelDifference,80);
    assert.equal(second.frames[rows[0].name].delta.mean,80);
    const mismatch = next.map(row=>({...row,baseline:{...row.baseline,sha256:'f'.repeat(64)}}));
    assert.equal(measureStudioFrames(checks('12347',mismatch),dir,first).compared,0);
    assert.equal(measureStudioFrames(checks('12348',rows),dir),null,'변조된 실제 이미지 거부');
    assert.equal(measureStudioFrames({...checks('12349',next),screenshotFrameAudit:{checked:2,invalid:1}},dir),null);
    assert.equal(measureStudioFrames(checks('12350',[{...next[0],name:'../tab_trade-0.png'}]),dir),null);
    const ledger = recordAttempt({...emptyBrainLedger(),localVisual:second},{ok:false,skipped:'무료 모델 없음'});
    assert.deepEqual(ledger.localVisual,second);
    assert.equal(ledger.visualCoverage,undefined,'수치 분석을 외부 의미 판정으로 기록하지 않는다');
    const code = fs.readFileSync('tools/vibe-brain.mjs','utf8');
    assert.match(code,/const studioVisual = arg\('studio-ref'\) \? readStudioVisualOrder/);
    assert.match(code,/const visual = ranked\.some\(p => p\.acceptsImages\) \? studioVisual : null/);
    assert.match(code,/if \(localState\.result\) ledger\.localVisual = localState\.result/);
  } finally { fs.rmSync(dir,{recursive:true,force:true}); }
});

test('자체 시각 단서는 실제 모델 키·각도·해시를 대조하고 외부 모델 없이 격리 카메라 후보를 생성한다',async()=>{
  const file='roblox-games/mare-essentia/src/ReplicatedStorage/Shared/DevChecks.luau';
  const source='function C.stageShip(name,groupName,view)\n\tif groupName then\n\t\tassert(game:GetService("RunService"):IsStudio(), "REVIEW_STUDIO_ONLY")\n\t\tworkspace:SetAttribute("ShotCF", CFrame.lookAt(cf.Position + direction * distance, cf.Position))\n\tend\nend\n';
  const root=mkRoot({[file]:source});
  try {
    const report={sourceRevision:'a'.repeat(40),log:[]};
    const measured={status:'MEASURED_NOT_SEMANTIC',sourceRevision:report.sourceRevision,baselinePassed:true,runId:'12345',scriptSha256:'b'.repeat(64),frames:{}};
    for(const [i,animal] of ['chicken','horse'].entries()) for(const [j,angle] of ['front','side'].entries()){
      const step=10+i*10+j*2,label='review_animals_'+animal+'_'+angle;
      report.log.push({step,out:'REVIEW_REGISTERED_ONLY Animals/'+animal+' '+angle+' size=22.0, 33, 44\ntext'},{step:step+1,capture:label});
      measured.frames[label+'-0.jpg']={sha256:(j?'d':'c').repeat(64),mean:90,contrast:40,flag:''};
    }
    const scenario={path:'roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-qa-click.json',runId:'12345',sha256:'b'.repeat(64)};
    measured.findings=diagnoseStudioFrames(measured,report,root);
    assert.equal(measured.findings.length,2);
    assert.ok(measured.findings.every(x=>x.kind==='CROSS_SUBJECT_IDENTICAL_FRAME'&&x.semantic==='CAPTURE_IDENTITY_SUSPECT'&&x.sourceFile===file));
    assert.equal(localStudioCandidate({...measured,baselinePassed:false},report,root,scenario),null);
    assert.equal(localStudioCandidate(measured,report,root,{...scenario,runId:'12346'}),null);
    assert.equal(localStudioCandidate({...measured,findings:measured.findings.slice(0,1)},report,root,scenario),null);
    // 두 각도에 공통인 닭/말 외에 각도별로 다른 대상이 같은 이미지에 섞인 실제 다중 그룹.
    const multi = measured.findings.map((finding,i)=>({...finding,rows:[
      {...finding.rows[0],key:'Animals/'+(i?'sheep':'cow'),label:'review_animals_'+(i?'sheep':'cow')+'_'+finding.rows[0].angle},
      ...finding.rows
    ]}));
    const multiCandidate=localStudioCandidate({...measured,findings:multi},report,root,scenario);
    assert.ok(multiCandidate?.localCandidate);
    assert.deepEqual(new Set(multiCandidate.labels),new Set(['review_animals_chicken_front','review_animals_horse_front','review_animals_chicken_side','review_animals_horse_side']));
    const reordered=localStudioCandidate({...measured,findings:multi.slice().reverse().map(f=>({...f,rows:f.rows.slice().reverse()}))},report,root,scenario);
    assert.equal(reordered.order.fingerprint,multiCandidate.order.fingerprint,'그룹·대상 순서와 무관한 후보 식별자');
    const disjoint=multi.map((f,i)=>i?{...f,rows:f.rows.map((row,j)=>({...row,key:'Animals/other'+j,label:'review_animals_other'+j+'_'+row.angle}))}:f);
    assert.equal(localStudioCandidate({...measured,findings:disjoint},report,root,scenario),null,'각도 사이 공통 대상 쌍이 없으면 후보 금지');
    const candidate=localStudioCandidate(measured,report,root,scenario);
    assert.ok(candidate.localCandidate);
    assert.equal(candidate.parsed.edits.length,1);
    assert.equal(fs.readFileSync(path.join(root,file),'utf8'),source,'후보 생성만으로 원본 변경 금지');
    const result=await runBrain({orders:[],ledger:emptyBrainLedger(),root,visual:candidate,llm:async()=>{throw Error('외부 호출 금지');}});
    assert.equal(result.ok,true);
    assert.equal(result.provider,'vibe-local');
    assert.match(fs.readFileSync(path.join(root,file),'utf8'),/camera\.Focus = CFrame\.new\(cf\.Position\)/);
    assert.equal(localStudioCandidate(measured,report,root,scenario),null,'같은 코드 재수정 금지');
    const wrong={...report,sourceRevision:'e'.repeat(40)};
    assert.deepEqual(diagnoseStudioFrames(measured,wrong,root),[]);
  }finally{fs.rmSync(root,{recursive:true,force:true});}
});

test('주민 사진의 실제 프로필·자세 로그와 동일 이미지 대조는 진단만 하고 카메라 후보로 승격하지 않는다',()=>{
  const root=mkRoot({});
  try {
    const revision='a'.repeat(40), sha='c'.repeat(64);
    const report={sourceRevision:revision,log:[
      {step:1,out:'REVIEW_RESIDENT_REGISTERED_ONLY korea_female actualHair=bun'},
      {step:2,out:'REVIEW_MOTION_APPLIED korea_female attack'},
      {step:3,out:'REVIEW_RESIDENT_VIEW front hair=bun'},
      {step:4,capture:'review_resident_korea_female_attack'},
      {step:5,out:'REVIEW_MOTION_APPLIED korea_female hurt'},
      {step:6,out:'REVIEW_RESIDENT_VIEW front hair=bun'},
      {step:7,capture:'review_resident_korea_female_hurt'},
      {step:8,out:'REVIEW_RESIDENT_REGISTERED_ONLY nordic_female actualHair=braid'},
      {step:9,out:'REVIEW_RESIDENT_VIEW front hair=braid'},
      {step:10,capture:'review_resident_nordic_female_front'},
      {step:11,capture:'review_resident_fake_front'}
    ]};
    const frames=Object.fromEntries(report.log.filter(x=>x.capture).map(x=>[x.capture+'-0.jpg',{sha256:sha}]));
    const measured={status:'MEASURED_NOT_SEMANTIC',sourceRevision:revision,frames,baselinePassed:true,runId:'12345',scriptSha256:'b'.repeat(64)};
    measured.findings=diagnoseStudioFrames(measured,report,root);
    assert.equal(measured.findings.length,1);
    assert.equal(measured.findings[0].kind,'RESIDENT_IDENTICAL_FRAME');
    assert.equal(measured.findings[0].rows.length,3);
    assert.equal(localStudioCandidate(measured,report,root,{runId:'12345',sha256:measured.scriptSha256}),null);
  } finally {fs.rmSync(root,{recursive:true,force:true});}
});

test('공통 카메라 수정은 선택 네 장 외 다른 등록 모델의 중복이 남아도 승인하지 않는다',()=>{
  const beforeRevision='a'.repeat(40),candidateRevision='b'.repeat(40),scriptSha='c'.repeat(64),baseRun='12345';
  const sourceFile='roblox-games/mare-essentia/src/ReplicatedStorage/Shared/DevChecks.luau';
  const subjects=['chicken','horse','cow','sheep'],angles=['front','side'];
  const labels=['review_animals_chicken_front','review_animals_horse_front','review_animals_chicken_side','review_animals_horse_side'];
  function sample(revision,runId,after,residual){
    const log=[],screenshotComparison=[],frames={};
    for(const [i,key] of subjects.entries()) for(const [j,angle] of angles.entries()){
      const label='review_animals_'+key+'_'+angle,name=label+'-0.jpg',step=10+i*10+j*2;
      const sha256=crypto.createHash('sha256').update(after&&!(residual&&i>=2)?label:'shared:'+j).digest('hex');
      const frame={name,sha256,width:100,height:100};
      log.push({step,out:'REVIEW_REGISTERED_ONLY Animals/'+key+' '+angle+' size=1, 2, 3'},{step:step+1,capture:label});
      screenshotComparison.push(frame);
      frames[name]={...frame,layout:(after?['20','a0','40','c0'][i]:'50').repeat(576),flag:'',contrast:50,flat:0.2};
    }
    const summary={capturedFrames:8,plannedFrames:8,plannedSteps:16,completedSteps:16,plannedClicks:0,successfulClicks:0};
    return {report:{sourceRevision:revision,errors:[],consoleCapture:{errorCount:0},log,summary},
      checks:{sourceRevision:revision,runId,result:'PASS',scriptSha256:scriptSha,scriptPath:'roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-qa-click.json',errors:[],summary,screenshotComparison,screenshotFrameAudit:{invalid:0,checked:8}},
      metrics:{status:'MEASURED_NOT_SEMANTIC',frames}};
  }
  const before=sample(beforeRevision,baseRun,false,false);
  const proofSha=crypto.createHash('sha256').update(beforeRevision+':'+sourceFile+':'+labels.join(',')).digest('hex');
  const verify=after=>verifyLocalCaptureRepair({beforeReport:before.report,afterReport:after.report,beforeChecks:before.checks,afterChecks:after.checks,beforeRevision,candidateRevision,labels,scriptSha,baseRun,proofSha,beforeMetrics:before.metrics,afterMetrics:after.metrics});
  assert.equal(verify(sample(candidateRevision,'12346',true,true)),null);
  const fixed=verify(sample(candidateRevision,'12346',true,false));
  assert.ok(fixed);
  assert.equal(fixed.afterDuplicatePairs,0);
  assert.equal(fixed.beforeDuplicatePairs,12);
});
