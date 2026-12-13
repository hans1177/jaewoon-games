#!/usr/bin/env python3
"""지식카드 그림 프롬프트 목록 생성. 사용: python3 tools/gen_card_prompts.py > docs/card_art_prompts.csv
KnowledgeCards.luau 의 카드(id, 이름, 분야, 설명)를 읽어 카드마다 복붙용 프롬프트를 만든다."""
import csv, re, sys, pathlib
ROOT = pathlib.Path(__file__).resolve().parent.parent
src = (ROOT / "src/ReplicatedStorage/Shared/KnowledgeCards.luau").read_text(encoding="utf-8")
rows = re.findall(r'\{ "(\w+)", "([^"]+)", "(\w+)", "(\w+)", "([^"]*)"', src)
HINT = {
    "Botany": "식물 도감 도판처럼, 꽃·잎·열매가 또렷한 식물 한 종",
    "Zoology": "동물과 생태 주제가 선명한 독립 원화, 핵심 대상의 종 특징과 행동이 또렷하게",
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
STYLE = ("17세기 동판화 도판 느낌의 세피아 톤 그림, 가는 선 음영, 세로 7:10 (1400×2000픽셀), 32비트 RGBA PNG 실제 알파 투명 배경, 대상 하나의 전신 또는 전체 형태를 중앙에 배치하고 잘리지 않도록 여백 확보, 양피지·풍경·체크무늬 배경·글자·숫자·서명·워터마크·테두리 없음. "+
         "인물이 등장할 때 미남·미녀로 획일화하거나 미화하지 않는다. 나이·직업·생활환경에 맞는 얼굴형, 체형, 피부 결, 주름, 비대칭, 머리와 손, 자연스러운 표정과 자세를 사실적으로 묘사한다. 현대 모델 같은 외모·보정 피부·과장된 미형·문화권 고정관념을 피하고 인물마다 개성을 살린다. 기존 역사 고증·회화 화풍·실존 인물 얼굴 제한을 지키며 인물이 없는 소재에는 사람을 억지로 추가하지 않는다.")
ZOO_STYLE = STYLE.replace("17세기 동판화 도판 느낌의 세피아 톤 그림, 가는 선 음영", "실사 수준의 자연색 동물 원화, 종 고유의 실제 색상·해부학·털·피부·깃털·비늘·눈·발톱·부리·뿔 질감과 자연스러운 입체 명암, 걷기·질주·도약·선회·유영·비행 등 종에 맞는 역동적인 자세, 먹이 섭취·사냥·비행·유영·번식·생활사·관찰 실험 등 주제에 맞는 상황 연출과 먹이·관련 개체·식물·바위·나뭇가지·물보라·서식지 일부 묘사를 허용, 한 카드 한 주제를 유지하고 핵심 대상과 종 특징을 가리지 않으며 잔혹한 표현 없이 실제 알파 투명 배경 유지, 세피아·갈색 단색 필터·동판화 금지").replace("대상 하나의 전신 또는 전체 형태를 중앙에 배치하고 잘리지 않도록 여백 확보, 양피지·풍경·체크무늬 배경", "핵심 주제의 전체 형태를 중심으로 배치하고 잘리지 않도록 여백 확보, 제한된 생태 장면은 허용하되 전체 캔버스를 채우는 불투명 풍경·양피지·체크무늬 배경")
w = csv.writer(sys.stdout)
w.writerow(["card_id", "name", "field", "prompt"])
for cid, name, field, rarity, desc in rows:
    w.writerow([cid, name, field, f"{name}. {desc} {HINT.get(field, '')}. {ZOO_STYLE if field == 'Zoology' else STYLE}"])
