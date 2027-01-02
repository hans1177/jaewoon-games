#!/usr/bin/env python3
"""지식카드 그림 프롬프트 목록 생성. 사용: python3 tools/gen_card_prompts.py > docs/card_art_prompts.csv
KnowledgeCards.luau 의 카드(id, 이름, 분야, 설명)를 읽어 카드마다 복붙용 프롬프트를 만든다."""
import csv, re, sys, pathlib
ROOT = pathlib.Path(__file__).resolve().parent.parent
src = (ROOT / "src/ReplicatedStorage/Shared/KnowledgeCards.luau").read_text(encoding="utf-8")
rows = re.findall(r'\{ "(\w+)", "([^"]+)", "(\w+)", "(\w+)", "([^"]*)"', src)
HINT = {
    "Botany": "식물 도감 도판처럼, 꽃·잎·열매가 또렷한 식물 한 종",
    "Zoology": "동물 도감 도판처럼, 몸 전체가 보이는 동물 한 마리",
    "Mineral": "광물 표본 한 점, 질감이 또렷하게",
    "Relic": "박물관 유물 한 점, 정면에서",
    "Site": "유적·건축물 전경, 옛 여행기 삽화처럼",
    "Astronomy": "천체 관측 도판처럼, 천체 자체만 묘사",
    "Chemistry": "옛 연금술·실험 도구와 물질",
    "Physics": "옛 과학 실험 장치",
    "Geography": "옛 지도·지형 도판",
    "Philosophy": "고전 학자의 서재 장면",
    "Medicine": "옛 의학 도판, 약초·도구",
}
STYLE = ("배틀카드와 같은 품질의 실사풍 풀컬러 역사 회화, 자연스러운 광원·원근과 실제에 가까운 형태·재질 묘사, 세로 7:10 (1400×2000픽셀 권장, 1049×1499 이상), 8비트 RGBA PNG, 시대와 지역에 맞는 배경이 화면 끝까지 이어지는 완성 원화 한 장, 주제는 모바일에서도 읽히도록 크게 배치. 투명 여백·단색 바탕·체크무늬·글자·숫자·서명·워터마크·테두리 없음. "+
         "인물이 등장하는 원화는 사실적인 얼굴·피부·복식 위에 자연스러운 붓결과 물감 질감이 살아 있는 컬러 역사 유화풍으로 마감한다. 인물이 등장할 때 미남·미녀로 획일화하거나 미화하지 않는다. 나이·직업·생활환경에 맞는 얼굴형, 체형, 피부 결, 주름, 비대칭, 머리와 손, 자연스러운 표정과 자세를 사실적으로 묘사한다. 현대 모델 같은 외모·보정 피부·과장된 미형·문화권 고정관념을 피하고 인물마다 개성을 살린다. 기존 역사 고증·회화 화풍·실존 인물 얼굴 제한을 지키며 인물이 없는 소재에는 사람을 억지로 추가하지 않는다.")
w = csv.writer(sys.stdout)
w.writerow(["card_id", "name", "field", "prompt"])
for cid, name, field, rarity, desc in rows:
    w.writerow([cid, name, field, f"{name}. {desc} {HINT.get(field, '')}. {STYLE}"])
