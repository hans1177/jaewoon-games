# Exact campaign chapter/dialogue and opponent fixtures from reviewed #23769 HEAD d8355a57.
# Source CAMPAIGN_PILOT.md d3b54f6f... and CAMPAIGN_PILOT_FIXTURES.json d9402ecd...
extends RefCounted
const STAGE_IDS=["H01","H02","H03","H04","H05","U01","U02","U03","U04","U05"]
const STAGES={
  "H01": {
    "id": "H01",
    "title": "피난길의 첫 방패",
    "arena": "왕국 평원",
    "campaign_name": "무너지는 왕국",
    "chapter_title": "불탄 서약",
    "player_faction": 0,
    "chapter": 1,
    "order": 1,
    "opponent_faction": 1,
    "opponent_leader": "immortal",
    "opponent_deck": [
      "bones",
      "bone_shield",
      "bone_archer",
      "zombie",
      "fire",
      "bones",
      "ghoul",
      "soul",
      "mist",
      "bone_shield",
      "zombie",
      "ghoul",
      "necromancer",
      "revive",
      "cleanse"
    ],
    "cost": 63,
    "act_costs": [
      19,
      20,
      24
    ],
    "unit_cards_per_act": [
      4,
      4,
      3
    ],
    "concept": "해골·좀비 혼합",
    "before": [
      {
        "speaker": "전투기수",
        "text": "성채에서 불길이 보여. 피난 행렬이 강을 건너려면 이 길을 지켜야 해."
      },
      {
        "speaker": "레온",
        "text": "깃발을 보이는 곳에 세워라. 먼저 살아 있는 이들을 보내겠다."
      }
    ],
    "victory": [
      {
        "speaker": "전투기수",
        "text": "첫 행렬이 떠났습니다. 쓰러진 망자들이 다시 일어나는 것도 보았습니다."
      },
      {
        "speaker": "레온",
        "text": "적을 무작정 쫓지 마라. 왜 그들이 이 길에 모였는지 알아보자."
      }
    ],
    "defeat": "피난로는 아직 열리지 않았다. 전열을 다시 편성하자.",
    "previous": "",
    "next": "H02",
    "dialogue_skippable": true
  },
  "H02": {
    "id": "H02",
    "title": "검은 나루",
    "arena": "왕국 평원",
    "campaign_name": "무너지는 왕국",
    "chapter_title": "불탄 서약",
    "player_faction": 0,
    "chapter": 1,
    "order": 2,
    "opponent_faction": 1,
    "opponent_leader": "arch_necro",
    "opponent_deck": [
      "bones",
      "bone_shield",
      "soul",
      "mist",
      "bone_archer",
      "bones",
      "necromancer",
      "bone_archer",
      "soul",
      "revive",
      "zombie",
      "necromancer",
      "ghoul",
      "bone_shield",
      "revive"
    ],
    "cost": 67,
    "act_costs": [
      20,
      24,
      23
    ],
    "unit_cards_per_act": [
      4,
      4,
      4
    ],
    "concept": "부활·영혼 증원",
    "before": [
      {
        "speaker": "전투사제",
        "text": "나루에서 사람의 이름이 적힌 젖은 종이를 주웠습니다. 망자도 이것을 찾는 모양입니다."
      },
      {
        "speaker": "레온",
        "text": "먼저 나루의 병력을 물리쳐라. 되살아나는 적을 경계하되, 남은 병력을 허비하지 말자."
      }
    ],
    "victory": [
      {
        "speaker": "전투사제",
        "text": "물길이 열렸습니다. 이 기록은 북쪽 성채에서 흘러왔습니다."
      },
      {
        "speaker": "레온",
        "text": "그곳에 남은 기록을 확인한다."
      }
    ],
    "defeat": "강령술사의 군세가 나루를 막았다. 부활과 증원을 고려해 다시 편성하자.",
    "previous": "H01",
    "next": "H03",
    "dialogue_skippable": true
  },
  "H03": {
    "id": "H03",
    "title": "재의 들판",
    "arena": "무너진 성채 외곽",
    "campaign_name": "무너지는 왕국",
    "chapter_title": "불탄 서약",
    "player_faction": 0,
    "chapter": 1,
    "order": 3,
    "opponent_faction": 1,
    "opponent_leader": "plague",
    "opponent_deck": [
      "zombie",
      "zombie",
      "bone_shield",
      "mist",
      "bone_archer",
      "ghoul",
      "bone_shield",
      "lich",
      "mist",
      "cleanse",
      "ghoul",
      "bones",
      "knight",
      "soul",
      "fire"
    ],
    "cost": 70,
    "act_costs": [
      20,
      25,
      25
    ],
    "unit_cards_per_act": [
      4,
      3,
      4
    ],
    "concept": "역병",
    "before": [
      {
        "speaker": "전투사제",
        "text": "안개 속에서 쓰러진 자들의 숨결이 뒤따릅니다. 전열을 잃으면 뒤도 위험합니다."
      },
      {
        "speaker": "전투기수",
        "text": "기수 곁에 모여 버티되, 적이 한곳에 몰리게 두지는 않겠습니다."
      }
    ],
    "victory": [
      {
        "speaker": "레온",
        "text": "안개가 걷히니 성채 벽에 왕실 봉인 흔적이 보이는구나."
      },
      {
        "speaker": "전투사제",
        "text": "누군가 기록을 성채 밖으로 옮기려 했던 것 같습니다."
      }
    ],
    "defeat": "안개 속에서 전열을 잃었다. 치료와 정화의 순서를 다시 생각하자.",
    "previous": "H02",
    "next": "H04",
    "dialogue_skippable": true
  },
  "H04": {
    "id": "H04",
    "title": "두 번째 종소리",
    "arena": "무너진 성채",
    "campaign_name": "무너지는 왕국",
    "chapter_title": "불탄 서약",
    "player_faction": 0,
    "chapter": 1,
    "order": 4,
    "opponent_faction": 1,
    "opponent_leader": "arch_necro",
    "opponent_deck": [
      "bones",
      "bone_shield",
      "ghoul",
      "mist",
      "fire",
      "bones",
      "necromancer",
      "soul",
      "revive",
      "bone_archer",
      "knight",
      "necromancer",
      "bone_archer",
      "soul",
      "revive"
    ],
    "cost": 73,
    "act_costs": [
      20,
      24,
      29
    ],
    "unit_cards_per_act": [
      3,
      4,
      4
    ],
    "concept": "강령술사·증원",
    "before": [
      {
        "speaker": "전투기수",
        "text": "종이 두 번 울렸습니다. 성채 안쪽에서 새로운 망자들이 나타납니다."
      },
      {
        "speaker": "레온",
        "text": "첫 교전에서 모든 정예를 잃지 마라. 남은 병력이 다음 막을 결정한다."
      }
    ],
    "victory": [
      {
        "speaker": "전투사제",
        "text": "성채 안쪽으로 길이 이어집니다. 명단의 오른쪽 끝이 잘려 있습니다."
      },
      {
        "speaker": "레온",
        "text": "누가 죽었는지뿐 아니라, 누가 사라졌는지를 알아야 한다."
      }
    ],
    "defeat": "성채의 증원을 막지 못했다. 초반과 후반 병력을 다시 나누자.",
    "previous": "H03",
    "next": "H05",
    "dialogue_skippable": true
  },
  "H05": {
    "id": "H05",
    "title": "봉인된 이름",
    "arena": "무너진 성채",
    "campaign_name": "무너지는 왕국",
    "chapter_title": "불탄 서약",
    "player_faction": 0,
    "chapter": 1,
    "order": 5,
    "opponent_faction": 1,
    "opponent_leader": "immortal",
    "opponent_deck": [
      "bones",
      "bone_shield",
      "soul",
      "mist",
      "bone_archer",
      "bones",
      "necromancer",
      "bone_shield",
      "revive",
      "zombie",
      "morden",
      "knight",
      "soul",
      "lich",
      "revive"
    ],
    "cost": 80,
    "act_costs": [
      20,
      22,
      38
    ],
    "unit_cards_per_act": [
      4,
      4,
      4
    ],
    "concept": "후반 정예·부활",
    "before": [
      {
        "speaker": "레온",
        "text": "해골왕의 군세가 기록을 옮기려 한다. 이 종이에는 우리가 찾는 이름들이 있다."
      },
      {
        "speaker": "전투사제",
        "text": "이곳의 싸움이 끝나도 모든 답을 얻지는 못할 겁니다. 그래도 남은 이들을 지켜야 합니다."
      }
    ],
    "victory": [
      {
        "speaker": "레온",
        "text": "우리가 지킨 기록에는 이름이 적혔다 지워진 흔적이 있다."
      },
      {
        "speaker": "전투사제",
        "text": "사라진 이름의 행방을 찾는 것이 다음 싸움입니다."
      }
    ],
    "defeat": "기록을 지킬 전열이 무너졌다. 모르덴의 증원과 후반 정예를 고려해 다시 도전하자.",
    "previous": "H04",
    "next": "",
    "dialogue_skippable": true
  },
  "U01": {
    "id": "U01",
    "title": "깨어난 이름",
    "arena": "저주받은 묘지",
    "campaign_name": "죽음의 왕좌",
    "chapter_title": "침묵한 이름들",
    "player_faction": 1,
    "chapter": 1,
    "order": 1,
    "opponent_faction": 0,
    "opponent_leader": "marshal",
    "opponent_deck": [
      "sword",
      "spear",
      "archer",
      "shield",
      "order",
      "sword",
      "spear",
      "cavalry",
      "standard",
      "fire",
      "shield",
      "archer",
      "cavalry",
      "priest",
      "bless"
    ],
    "cost": 66,
    "act_costs": [
      20,
      22,
      24
    ],
    "unit_cards_per_act": [
      4,
      4,
      4
    ],
    "concept": "보병·기병·총공격",
    "before": [
      {
        "speaker": "영혼수집가",
        "text": "오래 잠든 우리가 깨어났지만, 몇몇 영혼은 자기 이름조차 기억하지 못합니다."
      },
      {
        "speaker": "강령술사",
        "text": "묘지 밖에서 인간 병력이 다가온다. 먼저 우리 곁의 영혼을 지키자."
      }
    ],
    "victory": [
      {
        "speaker": "영혼수집가",
        "text": "망자들의 표식에 인간의 문자가 새겨져 있습니다."
      },
      {
        "speaker": "강령술사",
        "text": "저 표식이 어디서 왔는지를 찾는다."
      }
    ],
    "defeat": "묘지 입구를 빼앗겼다. 다시 모을 수 있는 병력을 남겨두자.",
    "previous": "",
    "next": "U02",
    "dialogue_skippable": true
  },
  "U02": {
    "id": "U02",
    "title": "비석 없는 길",
    "arena": "저주받은 묘지",
    "campaign_name": "죽음의 왕좌",
    "chapter_title": "침묵한 이름들",
    "player_faction": 1,
    "chapter": 1,
    "order": 2,
    "opponent_faction": 0,
    "opponent_leader": "ironwall",
    "opponent_deck": [
      "shield",
      "spear",
      "archer",
      "bless",
      "sword",
      "shield",
      "spear",
      "priest",
      "standard",
      "cleanse",
      "royal",
      "paladin",
      "priest",
      "archer",
      "bless"
    ],
    "cost": 69,
    "act_costs": [
      19,
      21,
      29
    ],
    "unit_cards_per_act": [
      4,
      4,
      4
    ],
    "concept": "철벽 수비",
    "before": [
      {
        "speaker": "강령술사",
        "text": "비석에서 사라진 이름들이 강 너머로 이어진다. 인간의 방패대가 그 길에 있다."
      },
      {
        "speaker": "영혼수집가",
        "text": "방패가 서로를 가릴 때에는 조급하게 병력을 쏟아부으면 안 됩니다."
      }
    ],
    "victory": [
      {
        "speaker": "영혼수집가",
        "text": "낡은 종이에 우리의 표식이 남아 있습니다. 아직 완전히 지워지지 않았습니다."
      },
      {
        "speaker": "강령술사",
        "text": "기록을 만든 곳이 북쪽 성채라는군."
      }
    ],
    "defeat": "철벽의 전열을 넘지 못했다. 영혼과 부활의 기회를 보존하자.",
    "previous": "U01",
    "next": "U03",
    "dialogue_skippable": true
  },
  "U03": {
    "id": "U03",
    "title": "강 건너의 불빛",
    "arena": "역병 늪지",
    "campaign_name": "죽음의 왕좌",
    "chapter_title": "침묵한 이름들",
    "player_faction": 1,
    "chapter": 1,
    "order": 3,
    "opponent_faction": 0,
    "opponent_leader": "high_priest",
    "opponent_deck": [
      "shield",
      "priest",
      "sword",
      "cleanse",
      "archer",
      "shield",
      "priest",
      "spear",
      "bless",
      "cleanse",
      "royal",
      "paladin",
      "standard",
      "archer",
      "fire"
    ],
    "cost": 70,
    "act_costs": [
      20,
      21,
      29
    ],
    "unit_cards_per_act": [
      4,
      3,
      4
    ],
    "concept": "신성 치유·정화",
    "before": [
      {
        "speaker": "영혼수집가",
        "text": "인간의 사제들이 안개를 걷고 있습니다. 길을 지나려면 전열을 바꿔야 합니다."
      },
      {
        "speaker": "강령술사",
        "text": "역병이 모든 문제의 답은 아니다. 적의 정화와 회복도 살펴라."
      }
    ],
    "victory": [
      {
        "speaker": "영혼수집가",
        "text": "사라진 이름의 일부를 되찾았습니다. 이 이름들은 인간이었을 때의 것입니다."
      },
      {
        "speaker": "강령술사",
        "text": "잊지 마라. 우리의 영혼은 누구의 소유도 아니다."
      }
    ],
    "defeat": "정화와 치유에 군세가 흩어졌다. 다른 특수 카드와 병력을 준비하자.",
    "previous": "U02",
    "next": "U04",
    "dialogue_skippable": true
  },
  "U04": {
    "id": "U04",
    "title": "부러진 깃발",
    "arena": "죽음의 성채 외곽",
    "campaign_name": "죽음의 왕좌",
    "chapter_title": "침묵한 이름들",
    "player_faction": 1,
    "chapter": 1,
    "order": 4,
    "opponent_faction": 0,
    "opponent_leader": "marshal",
    "opponent_deck": [
      "cavalry",
      "spear",
      "standard",
      "order",
      "archer",
      "cavalry",
      "sword",
      "standard",
      "order",
      "fire",
      "leon",
      "shield",
      "royal",
      "priest",
      "bless"
    ],
    "cost": 80,
    "act_costs": [
      24,
      25,
      31
    ],
    "unit_cards_per_act": [
      4,
      3,
      4
    ],
    "concept": "기병 돌격",
    "before": [
      {
        "speaker": "강령술사",
        "text": "왕실 기병대가 강을 돌아온다. 빠른 첫 교전을 버틸 방법부터 찾아야 한다."
      },
      {
        "speaker": "해골왕 모르덴",
        "text": "망자를 소모품으로만 여기지 마라. 살아남은 자가 다음 전열을 이끌 것이다."
      }
    ],
    "victory": [
      {
        "speaker": "영혼수집가",
        "text": "떨어진 왕실 깃발 아래서 잘린 기록 조각을 찾았습니다."
      },
      {
        "speaker": "모르덴",
        "text": "누군가 인간과 망자의 이름을 함께 지우고 있다."
      }
    ],
    "defeat": "기병의 첫 돌격을 막지 못했다. 전열을 다시 구성하자.",
    "previous": "U03",
    "next": "U05",
    "dialogue_skippable": true
  },
  "U05": {
    "id": "U05",
    "title": "이름을 돌려받다",
    "arena": "죽음의 성채",
    "campaign_name": "죽음의 왕좌",
    "chapter_title": "침묵한 이름들",
    "player_faction": 1,
    "chapter": 1,
    "order": 5,
    "opponent_faction": 0,
    "opponent_leader": "ironwall",
    "opponent_deck": [
      "shield",
      "spear",
      "sword",
      "bless",
      "archer",
      "shield",
      "priest",
      "standard",
      "cleanse",
      "spear",
      "leon",
      "royal",
      "paladin",
      "cavalry",
      "fire"
    ],
    "cost": 76,
    "act_costs": [
      19,
      21,
      36
    ],
    "unit_cards_per_act": [
      4,
      4,
      4
    ],
    "concept": "철벽·후반 정예",
    "before": [
      {
        "speaker": "모르덴",
        "text": "우리의 이름이 적힌 기록 일부가 성채 입구에 있다. 인간의 정예가 지키고 있군."
      },
      {
        "speaker": "영혼수집가",
        "text": "기록을 되찾더라도 살아 있는 자들의 모든 이름을 가져가지는 맙시다."
      }
    ],
    "victory": [
      {
        "speaker": "모르덴",
        "text": "남은 이름을 지키겠다. 누구도 영혼의 주인이 될 수는 없다."
      },
      {
        "speaker": "강령술사",
        "text": "이 조각은 원본이 아닙니다. 다음 길에서 기록을 지운 자를 찾아야 합니다."
      }
    ],
    "defeat": "이름을 되찾는 길이 멈췄다. 마지막 막에 맞설 병력을 다시 마련하자.",
    "previous": "U04",
    "next": "",
    "dialogue_skippable": true
  }
}

