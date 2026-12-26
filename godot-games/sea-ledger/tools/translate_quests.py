#!/usr/bin/env python3
"""번역부(무료 AI, 키·요금 없음): 퀘스트 이름·사연·결말을 영·일·중으로. 고도판에서 열리는 퀘스트부터, 이미 번역된 것은 건너뜀(쌓임).
llama.cpp llama-server(OpenAI 호환)로 공개 모델을 빌드 서버 CPU 에서. 자동 채점: 숫자·고유 표기 보존, 길이 비율, 한글 남음 여부 → 통과분만 저장.
python3 translate_quests.py <llama-server 주소> <out.json> [제한 초]   (SHARD/SHARDS 로 나눔)"""
import json, os, re, sys, time, urllib.request

url, out = sys.argv[1], sys.argv[2]
budget = float(sys.argv[3]) if len(sys.argv) > 3 else 5400
proj = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
d = json.load(open(os.path.join(proj, 'data/quests.json')))
have = {}
hp = os.path.join(proj, 'data/quests_i18n.json')
if os.path.isfile(hp):
    have = json.load(open(hp))
LANGS = {'en': 'English', 'ja': 'Japanese', 'zh_CN': 'Simplified Chinese'}
KINDS = {'deliver', 'visit', 'win', 'order_patrol', 'discover'}
NEEDS = ['exploreSite', 'cardId', 'companionId', 'starterGiver', 'cardAcquisitionRegion', 'cardAcquisitionGoal', 'needChoice', 'needNewWorld', 'storyEventAfter', 'courtLetter', 'discoveryClue', 'chapter']
def playable(q):
    return q['kind'] in KINDS and not any(q.get(k) for k in NEEDS)
qs = sorted(d['quests'], key=lambda q: (not playable(q), q.get('strand') != 'main', q['id']))
shard, shards = int(os.environ.get('SHARD', '0')), int(os.environ.get('SHARDS', '1'))
qs = [q for i, q in enumerate(qs) if i % shards == shard]


def ask(text, lang):
    body = {'messages': [
        {'role': 'system', 'content': f'You translate Korean game text set in the 16th-century Age of Sail into natural {LANGS[lang]}. Keep numbers, names and line breaks. Output only the translation.'},
        {'role': 'user', 'content': text}], 'temperature': 0.2, 'max_tokens': 700}
    r = urllib.request.Request(url + '/v1/chat/completions', data=json.dumps(body).encode(), headers={'Content-Type': 'application/json'})
    return json.load(urllib.request.urlopen(r, timeout=300))['choices'][0]['message']['content'].strip()


def check(src, dst, lang):
    """자동 채점: 숫자 같은지, 한글이 남지 않았는지(일·중은 한자 허용), 길이 비율이 상식 범위인지."""
    if not dst:
        return 'empty'
    if sorted(re.findall(r'\d+', src)) != sorted(re.findall(r'\d+', dst)):
        return 'numbers'
    if re.search(r'[가-힣]', dst):
        return 'hangul-left'
    ratio = len(dst) / max(1, len(src))
    lo, hi = (0.8, 4.0) if lang == 'en' else (0.4, 2.5)
    if not lo <= ratio <= hi:
        return f'length {ratio:.2f}'
    return ''


t0 = time.time(); res = {}; stats = {'ok': 0, 'rejected': 0, 'skipped': 0}; why = {}
for q in qs:
    for lang in LANGS:
        for field in ('name', 'hook', 'ending'):
            src = q.get(field)
            if not src or have.get(q['id'], {}).get(lang, {}).get(field):
                stats['skipped'] += 1; continue
            if time.time() - t0 > budget:
                break
            try:
                dst = ask(src, lang)
            except Exception as e:
                why['error'] = why.get('error', 0) + 1; continue
            bad = check(src, dst, lang)
            if bad:
                stats['rejected'] += 1; why[bad.split()[0]] = why.get(bad.split()[0], 0) + 1; continue
            res.setdefault(q['id'], {}).setdefault(lang, {})[field] = dst
            stats['ok'] += 1
json.dump(res, open(out, 'w'), ensure_ascii=False, indent=0)
print('TRANSLATE', json.dumps({**stats, 'why': why, 'seconds': int(time.time() - t0), 'quests': len(res)}, ensure_ascii=False))
