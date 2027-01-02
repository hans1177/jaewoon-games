"""서막의 마을 한 바퀴 「그날 밤」 → data/village.json. 여덟 이웃의 일을 거들며 배가 불탄 밤을 캔다.
{mentor} {ship} {keeper} {creditor} {rival} {keepsake} 는 나라마다 바뀐다(saga.fill). 수확·돈·새 보상은 없다. 단서는 '배에 남은 사람의 생사'를 단정하지 않는다(서막 끝에서 밝혀진다).
who = [이름, 얼굴 고르는 말, 성별 말]"""
import json
def P(who, text, **k): return dict({"who": who, "text": text}, **k)
ME = ""            # 지문
S = [
 {"id": "catch", "who": ["늙은 어부", "늙은 어부", ""], "place": "새벽 부두", "title": "그물에 걸린 것", "mood": "dawn",
  "do": "그물을 던져 물고기를 건져요.",
  "before": [P("keeper", "배는 있는데 먹을 게 없다. 바다에 나가기 전에 마을부터 돌자꾸나. {mentor}에게 신세 진 사람이 한둘이 아니니 모른 척하지는 않을 거야."),
             P("npc", "{ship} 일은… 할 말이 없구나. 그날 뒤로 저 앞바다에는 아무도 그물을 안 내린다. 무서워서.\n\n너라면 던질 자격이 있지. 이리 온. 고기 떼가 가는 쪽보다 한 발 앞에 던지는 거야.")],
  "after": [P(ME, "마지막 그물이 유난히 무겁다. 물고기 사이에 검게 그을린 널이 하나 끼어 있다. {ship}의 널이다.", sfx="flop"),
            P("npc", "이상하군. 바깥은 멀쩡한데 안쪽만 탔어. 밖에서 던진 불이 아니야. 불은 배 안에서 났다.\n\n생선은 가져가거라. 주점 안주인이 그날 저녁 {mentor}를 봤다더라.")],
  "clue": "그을린 널: 불은 배 안에서 시작됐다"},
 {"id": "cook", "who": ["주점 안주인", "주점 주인", "그녀"], "place": "주점 부엌", "title": "두 사람 몫 더", "mood": "calm",
  "do": "냄비에 재료를 넣고 저어 한 솥 끓여요.",
  "before": [P("npc", "그 생선, 이리 줘. 빈속으로 울면 못 써. 손이 비었으면 냄비나 저어라. 눌어붙으면 네가 다 먹어야 해.")],
  "after": [P("npc", "한 숟갈 떠 봐라. …그날 {mentor}도 꼭 그 자리에 앉아 있었지. 그런데 나가면서 도시락을 두 사람 몫이나 더 싸 달라더라. 선원들 저녁은 벌써 보냈는데 말이야."),
            P("npc", "누가 먹을 거냐고 물었더니 웃기만 했어. 그날 내 바구니도 안 돌아왔지. 밭 하는 양반이 어디서 주웠다던데."),
            ],
  "clue": "두 사람 몫의 도시락: 배에 손님이 둘 있었다"},
 {"id": "farm", "who": ["밭 주인", "농부", ""], "place": "바닷가 밭", "title": "밟힌 이랑", "mood": "calm",
  "do": "망가진 이랑에 씨를 다시 심어요.",
  "before": [P("npc", "바구니? 저기 있다. 근데 바구니보다 이 이랑 좀 봐라. 그날 밤에 누가 밭을 가로질러 뛰었어. 애써 심은 걸 다 밟아 놓고!\n\n미안하면 같이 심자. 박자에 맞춰 꾹, 꾹.")],
  "after": [P(ME, "허리를 펴니 흙에 남은 발자국이 눈에 들어온다. 바다 쪽에서 올라온 것이 둘. 하나는 깊다. 무언가 무거운 것을 졌거나, 누군가를 업었다."),
            P("npc", "불이 나기 전이야. 내가 종소리 듣고 뛰어나왔을 때는 벌써 밟혀 있었거든. 그러니까 이놈들은 불을 보고 도망친 게 아니라, 불이 날 걸 알고 내린 거지.\n\n과수원집 막내한테 가 봐라. 밤마다 나무 위에서 별을 센다더라.")],
  "clue": "발자국 둘: 불이 나기 전에 배에서 내렸다"},
 {"id": "orchard", "who": ["과수원집 막내", "아이", ""], "place": "언덕 과수원", "title": "나무 위의 증인", "mood": "calm",
  "do": "떨어지는 열매를 때맞춰 받아요.",
  "before": [P("npc", "나 봤어! 그날 밤에 다 봤어! 근데 공짜는 안 돼. 할머니가 오늘 안에 열매 다 따랬단 말이야. 내가 흔들 테니까 받아. 떨어뜨리면 멍들어."),
             P("rival", "이게 누구야. 빚쟁이가 과일이나 줍고 있네? 바다는 저쪽이야. …그리고 애들 말은 믿지 마. 다치기 전에.")],
  "after": [P("npc", "{ship} 옆에 쪼그만 배가 딱 붙어 있었어. 등불을 천으로 가렸는데, 천에 빨간 닻이 그려져 있어서 빨간 닻이 물 위에 둥둥 떠 있는 것 같았어. 예뻤어."),
            P("npc", "그 배, 양 치는 언덕 밑으로 갔어. 다음 날 양들이 종이를 먹고 있더라? 양은 바보야.")],
  "clue": "붉은 닻의 작은 배: 불이 나기 전부터 곁에 있었다"},
 {"id": "herd", "who": ["양치기", "늙은 목동", ""], "place": "바람 부는 언덕", "title": "종이 먹은 녀석", "mood": "dusk",
  "do": "개를 움직여 흩어진 가축을 우리로 몰아요.",
  "before": [P("npc", "종이? 허허, 먹은 녀석이 있긴 하지. 귀에 검은 점 있는 놈인데 저 흩어진 꼴을 봐라. 우리에 몰아넣어야 입을 벌려 보지.\n\n내 개를 빌려주마. 뒤에서 살살 밀어. 덤비면 사방으로 튄다.")],
  "after": [P(ME, "녀석의 입에서 침 범벅이 된 종잇조각이 나온다. 글씨는 거의 씹혔고 한 줄만 남았다.\n\n「…그믐밤 안에, 해도와 함께 넘길 것.」", sfx="paper"),
            P("npc", "넘기라니, 뭘? 해도 말고도 뭘 넘기란 소리 같은데. 끝에 붙은 밀랍 좀 봐라. 도장 자국이 반쯤 남았어. 대장장이가 이런 걸 잘 알지.")],
  "clue": "씹힌 쪽지: 「그믐밤 안에, 해도와 함께 넘길 것」"},
 {"id": "craft", "who": ["대장장이", "대장장이", ""], "place": "대장간", "title": "왼손잡이의 도장", "mood": "fire",
  "do": "불꽃이 맞춰지는 순간 망치를 내리쳐요.",
  "before": [P("npc", "{mentor}가 맡긴 등불 고리가 아직 여기 있다. 찾으러 온다더니… 네가 마저 두드려라. 쇠는 식으면 끝이야. 망설이지 말고, 딱 그때.")],
  "after": [P("npc", "잘 두드렸다. 그 등불은 네 배에 달아라.\n\n그 밀랍 말이지? 닻 모양 도장이다. 달포 전에 웬 손님이 똑같은 걸 들고 와서 이 빠진 데를 고쳐 달랬지. 내가 고쳤으니 틀림없어."),
            P("npc", "얼굴은 모자로 가렸는데 돈을 왼손으로 세더군. 그리고 산길을 묻더라. 배 타는 놈이 산길은 왜 묻나 했지. 사냥꾼이 산에서 뭘 봤다던데.")],
  "clue": "닻 도장의 주인: 왼손잡이, 산길을 물었다"},
 {"id": "hunt", "who": ["사냥꾼", "퇴역 사냥꾼 파수", ""], "place": "뒷산", "title": "꺼진 모닥불", "mood": "dusk",
  "do": "숨을 고르고 한 마리만 겨눠 잡아요.",
  "before": [P("npc", "산에 올라가려면 조용히 걷는 법부터 배워. 겨눌 때는 숨을 참고. 한 마리만 잡아서 내려가자. 그만큼만 가져가는 게 산의 법이다.")],
  "after": [P(ME, "내려오는 길, 바위 뒤에 꺼진 모닥불이 있다. 앉은 자리가 셋. 하나는 나무에 기대어 있고, 그 밑에 끊어진 끈이 떨어져 있다."),
            P(ME, "끈의 매듭이 낯익다. 어릴 때 {mentor}에게 배운 그 매듭이다. 흔한 매듭일 수도 있다. 그래도 손끝이 떨린다."),
            P("npc", "셋이 올라왔다가 셋이 내려갔어. 그날 밤 배가 타는 동안에 말이야. 누군지는 나도 모른다. 하지만 하나는 걷고 싶어서 걷는 걸음이 아니었어.")],
  "clue": "끊어진 끈: 그날 밤 산에 세 사람이 있었다"},
 {"id": "cards", "who": ["떠돌이 노름꾼", "떠돌이 행상", ""], "place": "주점 구석 자리", "title": "입이 가벼운 사람", "mood": "night",
  "do": "두 장 승부로 상대의 허풍을 읽어요.",
  "before": [P("npc", "산에서 내려온 셋? 글쎄, 술 한 잔에는 기억이 안 나는데. 카드 몇 판이면 또 모르지. 돈은 됐어. 나는 심심한 게 제일 무섭거든.\n\n얼굴 말고 촛불을 봐. 거짓말할 때 흔들리니까.")],
  "after": [P("npc", "하하, 재미있는 친구네. 좋아, 약속은 약속이지. 셋이 새벽 배를 탔어. 붉은 닻이 어디로 갔는지는 몰라. 하지만 그 표식이라면 이 항구 하나만의 것이 아니야. 가는 항구마다 있더군."),
            P("npc", "그리고 하나 더. 그중 하나가 {keepsake} 얘기를 했어. 「나머지 반쪽은 그 집 아이에게 있다」고. 아이라면… 너지?")],
  "clue": "새벽 배: 붉은 닻은 다른 항구들에도 있다"},
]
END = {"title": "마을의 배웅", "mood": "dawn", "pages": [
  P("keeper", "들었지? 여기 앉아 있으면 아무것도 못 찾는다. 배도, 답도, 갚을 돈도 전부 바다 건너에 있어."),
  P(ME, "부두에 이웃들이 하나둘 나와 있다. 어부는 매듭을 다시 묶어 주고, 안주인은 도시락을 건넨다. 이번에는 딱 한 사람 몫이다."),
  P(ME, "과수원집 막내가 멀리서 소리친다. \"빨간 닻 보면 꼭 말해 줘!\"\n대장장이의 등불이 뱃머리에서 흔들린다."),
  P("keeper", "돛을 올려라. 먼저 빚부터 갚고, 그다음엔 붉은 닻을 쫓는다.")]}
UI = {"book": "그날 밤", "sub": "{ship}가 불탄 밤을 캐는 수첩", "go": "거들러 간다", "skip": "이 일은 건너뛴다", "leave": "마을은 여기까지, 바로 출항", "next": "다음 이웃", "blank": "아직 모르는 일", "done": "거들었어요", "again": "돌아가서 이야기를 듣는다", "learned": "{do}\n손에 익었어요. 이 일은 나중에 생활 탭에서 언제든 할 수 있어요."}
# 얼굴: 문화권마다 정한 사람(assets/portraits/npc). assets/portraits/village/<문화권>_<id>.webp 가 있으면 그것이 먼저다
F = {"europe": "jobs_europe_12 event_europe_15 event_europe_05 event_europe_med_bg_08 jobs_europe_11 event_europe_med_bg_06 event_europe_10 event_europe_12",
 "middle_east": "jobs_middle_east_17 jobs_middle_east_13 event_middle_east_05 jobs_middle_east_04 jobs_middle_east_18 event_middle_east_14 event_middle_east_02 event_middle_east_12",
 "africa": "jobs_africa_17 jobs_africa_12 event_africa_09 jobs_africa_04 jobs_africa_13 jobs_africa_07 event_africa_02 event_africa_12",
 "east_asia": "jobs_east_asia_17 jobs_east_asia_18 event_east_asia_04 jobs_east_asia_04 jobs_east_asia_12 event_east_asia_14 event_east_asia_02 event_east_asia_12",
 "new_world": "jobs_new_world_12 jobs_new_world_13 jobs_new_world_19 jobs_new_world_14 jobs_new_world_17 jobs_new_world_02 event_new_world_bg_04 event_new_world_bg_12"}
END["pages"][-1]["cine"] = "dawn"   # 마지막 말은 배가 나가는 그림 위에서
import os
F = {c: dict(zip([x["id"] for x in S], v.split())) for c, v in F.items()}
for c in F.values():
    assert len(c) == 8
    for f in c.values(): assert os.path.exists(f"assets/portraits/npc/{f}.webp"), f
json.dump({"faces": F, "note": __doc__, "steps": S, "end": END, "ui": UI}, open("data/village.json", "w"), ensure_ascii=False, indent=1)
print(len(S), sum(len(x["before"]) + len(x["after"]) for x in S))
