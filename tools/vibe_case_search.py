#!/usr/bin/env python3
"""작업 사례 자동 학습(사람 손 없음): Claude·GPT·무료 AI 가 main 에 병합한 작업 기록 자체를 기억 창고로 쓴다.
따로 적거나 승인할 필요가 없다 — 병합되는 순간 다음 검색부터 바로 나온다. 원문을 복사해 쌓지 않고 git 기록에서 그때그때 읽는다.
  python3 tools/vibe_case_search.py "llama 받기 404 실패" [--n=5] [--fix] [--json]
  --fix  : 실패→원인→해결이 적힌 작업만
구분: '병합됨'은 검사 통과 뒤 들어갔다는 뜻일 뿐 내용이 옳다는 보증이 아니다. 뒤에 '정정·되돌림'된 작업은 표시하고 점수를 낮춘다.
모델 가중치를 훈련하지 않는다(찾아 읽는 기억). 다른 회사 AI 결과로 경쟁 모델을 훈련하는 약관 문제를 피하기 위함."""
import json, math, re, subprocess, sys
from collections import Counter

FIX = re.compile(r'수정|실패|버그|오류|원인|복구|정정|막히|깨[지진뜨]|fix|bug|error|revert', re.I)
KEY = re.compile(r'원인|실패|버그|문제|수정|고침|해결|한계|정정|충돌|누락|cause|because|fix', re.I)
STOP = set('claude opus noreply anthropic com session https code the and for with 오너 2026 co authored by'.split())


def toks(t):
    t = t.lower(); out = [w for w in re.findall(r'[a-z0-9_.]{2,}', t) if w not in STOP]
    for w in re.findall(r'[가-힣]{2,}', t):   # 한국어는 두 글자씩(조사 차이 흡수)
        out += [w[i:i + 2] for i in range(len(w) - 1)]
    return out


def cases(limit=1500):
    raw = subprocess.run(['git', 'log', f'-{limit}', '--no-merges', '--name-only', '--format=%x1e%h%x1f%ad%x1f%s%x1f%b%x1f', '--date=short'], capture_output=True, text=True, errors='replace').stdout
    for rec in raw.split('\x1e')[1:]:
        p = rec.split('\x1f')
        if len(p) < 5:
            continue
        h, day, sub, body, files = p[0], p[1], p[2], p[3], [f for f in p[4].split('\n') if f.strip()]
        lines = [l.strip(' -*•') for l in body.split('\n') if l.strip() and not re.match(r'(Co-Authored|Claude-Session|Signed-off|🤖|-{5,}|\* )', l.strip(), re.I)]
        yield {'id': h, 'day': day, 'title': sub, 'pr': (re.findall(r'#(\d+)\)', sub) or [None])[-1], 'files': files[:12], 'lines': lines,
               'by': 'Claude' if re.search('claude', body, re.I) else '그 밖(GPT·자동·사람)', 'fix': bool(FIX.search(sub + body))}


def search(q, n=5, fix=False, limit=1500):
    C = [c for c in cases(limit)]
    corrected = Counter()
    for c in C:
        if re.search(r'정정|되돌|revert|빼기', c['title'], re.I):
            for r in re.findall(r'#(\d+)', c['title'] + ' ' + ' '.join(c['lines'])):
                if r != c['pr']:
                    corrected[r] += 1
    docs = [Counter(toks(c['title']) * 3 + toks(' '.join(c['lines'])) + toks(' '.join(c['files']))) for c in C]
    df = Counter(t for d in docs for t in d); N = max(1, len(C)); avg = sum(sum(d.values()) for d in docs) / N or 1
    qt = set(toks(q)); out = []
    for c, d in zip(C, docs):
        if fix and not c['fix']:
            continue
        L = sum(d.values())
        s = sum(math.log(1 + (N - df[t] + .5) / (df[t] + .5)) * d[t] * 2.2 / (d[t] + 1.2 * (.25 + .75 * L / avg)) for t in qt if t in d)
        if c['pr'] and corrected[c['pr']]:
            s *= 0.6; c['corrected_later'] = True
        if s > 0:
            out.append((s, c))
    out.sort(key=lambda x: -x[0]); res = []
    for s, c in out[:n]:
        k = [l for l in c['lines'] if KEY.search(l)] or c['lines']
        k = sorted(k, key=lambda l: -len(qt & set(toks(l))))[:3]
        res.append({'score': round(s, 1), 'pr': c['pr'], 'id': c['id'], 'day': c['day'], 'by': c['by'], 'title': c['title'], 'lesson': [l[:220] for l in k], 'files': c['files'][:4], 'corrected_later': c.get('corrected_later', False)})
    return res


if __name__ == '__main__':
    q = ' '.join(a for a in sys.argv[1:] if not a.startswith('--')); n = next((int(a[4:]) for a in sys.argv if a.startswith('--n=')), 5)
    r = search(q, n, '--fix' in sys.argv)
    if '--json' in sys.argv:
        print(json.dumps(r, ensure_ascii=False)); sys.exit()
    for c in r:
        print(f"[{c['day']} {c['by']}{' · 나중에 정정됨' if c['corrected_later'] else ''}] {c['title']}")
        for l in c['lesson']:
            print('   -', l)
    if not r:
        print('비슷한 사례 없음')
