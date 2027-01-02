#!/usr/bin/env python3
"""글자 빠짐 검사: 화면에 나올 수 있는 모든 글(문구 CSV·용어집·도감·스크립트 안 기호)이 들어 있는 글꼴에 있는지 본다.
없는 글자는 네모(□)로 나온다(✔ 가 그랬다). 하나라도 없으면 종료코드 1.
사용: python3 glyph_check.py"""
import csv, json, os, re, sys
from fontTools.ttLib import TTFont

proj = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
cmap = set()
for f in os.listdir(os.path.join(proj, 'assets/fonts')):
    if f.endswith(('.otf', '.ttf')):
        cmap |= set(TTFont(os.path.join(proj, 'assets/fonts', f)).getBestCmap())
texts = []
# 화면에 나오는 언어 칸만 본다(메모·출처 칸은 화면에 안 나옴)
LANG_COLS = {'ko', 'en', 'ja', 'zh_cn', 'zh-hans', 'zh'}
for path in ('i18n/ui.csv', 'store/glossary.csv'):
    p = os.path.join(proj, path)
    if os.path.exists(p):
        rows = list(csv.reader(open(p, encoding='utf-8')))
        cols = [i for i, h in enumerate(rows[0]) if h.strip().lower() in LANG_COLS]
        for row in rows[1:]:
            texts.extend(row[i] for i in cols if i < len(row))
for path in ('data/sea_cards.json', 'data/combat.json', 'data/story.json', 'data/quests.json', 'data/explore.json', 'data/post.json', 'data/letters.json', 'data/wiki.json', 'data/house.json', 'data/post_i18n.json', 'data/tongues.json', 'data/village.json', 'data/study_sites.json', 'data/chart_names.json', 'data/life_detail_i18n.json'):
    p = os.path.join(proj, path)
    if os.path.exists(p):
        texts.append(open(p, encoding='utf-8').read())
for d, _, fs in os.walk(os.path.join(proj, 'scripts')):
    for f in fs:
        if f.endswith('.gd'):
            for s in re.findall(r'"([^"\n]*)"', open(os.path.join(d, f), encoding='utf-8').read()):
                texts.append(s)
missing = {}
for t in texts:
    for ch in t:
        o = ord(ch)
        if o > 127 and o not in cmap and not (0xFE00 <= o <= 0xFE0F) and ch not in '\u200b\u200d':
            missing[ch] = missing.get(ch, 0) + 1
print('GLYPH_CHECK', 'missing=%d' % len(missing), ' '.join('%s(U+%04X)' % (c, ord(c)) for c in sorted(missing)[:30]))
sys.exit(1 if missing else 0)
