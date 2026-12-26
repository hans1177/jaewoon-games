#!/usr/bin/env python3
"""번역부 결과 합치기: python3 translate_merge.py <shard json...> → data/quests_i18n.json 에 없는 것만 추가(사람이 고친 번역은 덮지 않음)."""
import json, os, sys
proj = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
hp = os.path.join(proj, 'data/quests_i18n.json')
have = json.load(open(hp)) if os.path.isfile(hp) else {}
n = 0
for f in sys.argv[1:]:
    for qid, langs in json.load(open(f)).items():
        for lang, fields in langs.items():
            for k, v in fields.items():
                slot = have.setdefault(qid, {}).setdefault(lang, {})
                if k not in slot:
                    slot[k] = v; n += 1
json.dump(dict(sorted(have.items())), open(hp, 'w'), ensure_ascii=False, indent=0)
print('TRANSLATE_MERGED', n, 'quests', len(have))
