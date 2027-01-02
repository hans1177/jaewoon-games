# Original translation strings; the card definitions and rules remain immutable.
extends RefCounted

const LANGS = ["ko","en","ja","zh_CN"]
const TITLES = ["한국어","English","日本語","简体中文"]
const FONTS = ["res://assets/fonts/Pretendard-Medium.otf","res://assets/fonts/NotoSansKR-Medium-sub.otf","res://assets/fonts/Triwar-JA.otf","res://assets/fonts/Triwar-ZH.otf"]
const PREF = "user://language.cfg"
const DATA = {
  "방어": {
    "en": "Defense",
    "ja": "防御",
    "zh_CN": "防御"
  },
  "창병": {
    "en": "Spearman",
    "ja": "槍兵",
    "zh_CN": "枪兵"
  },
  "원거리": {
    "en": "Ranged",
    "ja": "遠距離",
    "zh_CN": "远程"
  },
  "근접": {
    "en": "Melee",
    "ja": "近接",
    "zh_CN": "近战"
  },
  "치유": {
    "en": "Healing",
    "ja": "回復",
    "zh_CN": "治疗"
  },
  "지휘": {
    "en": "Command",
    "ja": "指揮",
    "zh_CN": "指挥"
  },
  "돌격": {
    "en": "Charge",
    "ja": "突撃",
    "zh_CN": "冲锋"
  },
  "역병": {
    "en": "Plague",
    "ja": "疫病",
    "zh_CN": "瘟疫"
  },
  "영혼": {
    "en": "Soul",
    "ja": "魂",
    "zh_CN": "灵魂"
  },
  "소환": {
    "en": "Summon",
    "ja": "召喚",
    "zh_CN": "召唤"
  },
  "보호막": {
    "en": "Shield",
    "ja": "障壁",
    "zh_CN": "护盾"
  },
  "강화": {
    "en": "Buff",
    "ja": "強化",
    "zh_CN": "强化"
  },
  "광역 피해": {
    "en": "Area damage",
    "ja": "範囲ダメージ",
    "zh_CN": "范围伤害"
  },
  "독": {
    "en": "Poison",
    "ja": "毒",
    "zh_CN": "中毒"
  },
  "정화": {
    "en": "Cleanse",
    "ja": "浄化",
    "zh_CN": "净化"
  },
  "부활": {
    "en": "Revive",
    "ja": "復活",
    "zh_CN": "复活"
  },
  "진영": {
    "en": "Faction",
    "ja": "陣営",
    "zh_CN": "阵营"
  },
  "진영 선택": {
    "en": "Choose faction",
    "ja": "陣営選択",
    "zh_CN": "选择阵营"
  },
  "메인": {
    "en": "Home",
    "ja": "ホーム",
    "zh_CN": "主页"
  },
  "카드 도감": {
    "en": "Codex",
    "ja": "カード図鑑",
    "zh_CN": "卡牌图鉴"
  },
  "덱 편성": {
    "en": "Deck",
    "ja": "デッキ編成",
    "zh_CN": "牌组"
  },
  "전투 시작": {
    "en": "Battle",
    "ja": "戦闘開始",
    "zh_CN": "开始战斗"
  },
  "게임 시작": {
    "en": "Play",
    "ja": "ゲーム開始",
    "zh_CN": "开始游戏"
  },
  "순서 교환": {
    "en": "Swap",
    "ja": "入替",
    "zh_CN": "交换顺序"
  },
  "기본 덱": {
    "en": "Default",
    "ja": "基本デッキ",
    "zh_CN": "默认牌组"
  },
  "다시 시도": {
    "en": "Retry",
    "ja": "再試行",
    "zh_CN": "重试"
  },
  "다시 전투": {
    "en": "Rematch",
    "ja": "再戦",
    "zh_CN": "再战"
  },
  "내 덱": {
    "en": "My deck",
    "ja": "自分のデッキ",
    "zh_CN": "我的牌组"
  },
  "상대 덱": {
    "en": "Enemy deck",
    "ja": "敵デッキ",
    "zh_CN": "敌方牌组"
  },
  "일시정지": {
    "en": "Pause",
    "ja": "一時停止",
    "zh_CN": "暂停"
  },
  "속도 1배": {
    "en": "Speed 1x",
    "ja": "速度1倍",
    "zh_CN": "速度1倍"
  },
  "전장 전체": {
    "en": "Full field",
    "ja": "戦場全体",
    "zh_CN": "全战场"
  },
  "뒤로": {
    "en": "Back",
    "ja": "戻る",
    "zh_CN": "返回"
  },
  "선택 슬롯 교체": {
    "en": "Replace",
    "ja": "スロット交換",
    "zh_CN": "替换卡槽"
  },
  "인간 유닛": {
    "en": "Human units",
    "ja": "人間ユニット",
    "zh_CN": "人类单位"
  },
  "언데드 유닛": {
    "en": "Undead units",
    "ja": "不死者ユニット",
    "zh_CN": "亡灵单位"
  },
  "주문 전체": {
    "en": "All spells",
    "ja": "全呪文",
    "zh_CN": "全部法术"
  },
  "기본 동작": {
    "en": "Idle",
    "ja": "待機",
    "zh_CN": "待机"
  },
  "공격 모션": {
    "en": "Attack",
    "ja": "攻撃",
    "zh_CN": "攻击"
  },
  "방어 모션": {
    "en": "Guard",
    "ja": "防御",
    "zh_CN": "防御"
  },
  "준비 중": {
    "en": "Coming soon",
    "ja": "準備中",
    "zh_CN": "筹备中"
  },
  "삼막전쟁": {
    "en": "Three Act War",
    "ja": "三幕戦争",
    "zh_CN": "三幕战争"
  },
  "인간": {
    "en": "Human",
    "ja": "人間",
    "zh_CN": "人类"
  },
  "언데드": {
    "en": "Undead",
    "ja": "不死者",
    "zh_CN": "亡灵"
  },
  "%d막": {
    "en": "Act %d",
    "ja": "第%d幕",
    "zh_CN": "第%d幕"
  },
  "전열 구축": {
    "en": "Formation",
    "ja": "陣形構築",
    "zh_CN": "构建阵型"
  },
  "전력 증강": {
    "en": "Reinforce",
    "ja": "増援",
    "zh_CN": "增援"
  },
  "결전": {
    "en": "Final assault",
    "ja": "決戦",
    "zh_CN": "决战"
  },
  "카드 정보 · 원화 터치 상세": {
    "en": "Card info · Tap art",
    "ja": "カード情報・タップで詳細",
    "zh_CN": "卡牌信息·点击原画"
  },
  "체력": {
    "en": "HP",
    "ja": "体力",
    "zh_CN": "生命"
  },
  "공격": {
    "en": "ATK",
    "ja": "攻撃",
    "zh_CN": "攻击"
  },
  "병력": {
    "en": "Units",
    "ja": "兵力",
    "zh_CN": "兵力"
  },
  "선택 슬롯 카드 교체": {
    "en": "Replace slot",
    "ja": "スロット交換",
    "zh_CN": "替换卡槽"
  },
  "세 번의 전장, 하나의 승리": {
    "en": "Three acts, one victory",
    "ja": "三幕、一つの勝利",
    "zh_CN": "三幕，一场胜利"
  },
  "15장 편성 · 90초 자동 전투": {
    "en": "15 cards · 90s auto battle",
    "ja": "15枚編成・90秒自動戦闘",
    "zh_CN": "15张卡·90秒自动战斗"
  },
  "개발 중인 테스트 버전": {
    "en": "Development preview",
    "ja": "開発中テスト版",
    "zh_CN": "开发测试版"
  },
  "삼막전쟁  /  오프라인 전투 프로토타입": {
    "en": "Three Act War / Offline prototype",
    "ja": "三幕戦争 / オフライン試作版",
    "zh_CN": "三幕战争 / 离线测试版"
  },
  "전장을 준비합니다": {
    "en": "Preparing battle",
    "ja": "戦場準備中",
    "zh_CN": "正在准备战场"
  },
  "카드 리소스 불러오는 중": {
    "en": "Loading cards",
    "ja": "カード読込中",
    "zh_CN": "正在加载卡牌"
  },
  "3막마다 편성한 5장의 카드가 전장에 투입됩니다.": {
    "en": "Five cards deploy in each act.",
    "ja": "各幕で5枚のカードを投入します。",
    "zh_CN": "每幕部署5张卡牌。"
  },
  "카드 준비 %d / %d    ·    %d%%": {
    "en": "Cards %d / %d · %d%%",
    "ja": "カード %d / %d・%d%%",
    "zh_CN": "卡牌 %d / %d · %d%%"
  },
  "불러오기 실패 %d종 · 다시 시도": {
    "en": "%d failed · Retry",
    "ja": "%d種の読込失敗・再試行",
    "zh_CN": "%d项加载失败·重试"
  },
  "삼막전쟁 · 진영 선택": {
    "en": "Three Act War · Factions",
    "ja": "三幕戦争・陣営選択",
    "zh_CN": "三幕战争·阵营选择"
  },
  "전장에 함께할 진영을 선택하세요": {
    "en": "Choose your faction",
    "ja": "陣営を選択してください",
    "zh_CN": "请选择阵营"
  },
  "수호": {
    "en": "Protect",
    "ja": "守護",
    "zh_CN": "守护"
  },
  "%d종 유닛 · 15장 기본 덱": {
    "en": "%d units · 15 cards",
    "ja": "%d種ユニット・15枚デッキ",
    "zh_CN": "%d种单位·15张卡"
  },
  "엘프": {
    "en": "Elf",
    "ja": "エルフ",
    "zh_CN": "精灵"
  },
  "드워프": {
    "en": "Dwarf",
    "ja": "ドワーフ",
    "zh_CN": "矮人"
  },
  "야수": {
    "en": "Beast",
    "ja": "獣族",
    "zh_CN": "兽族"
  },
  "악마": {
    "en": "Demon",
    "ja": "悪魔",
    "zh_CN": "恶魔"
  },
  " · 준비 중": {
    "en": " · Soon",
    "ja": "・準備中",
    "zh_CN": "·筹备中"
  },
  "현재 인간·언데드 전투 가능 · 나머지 네 진영은 개발 예정": {
    "en": "Human and Undead available · Four more planned",
    "ja": "人間・不死者が利用可能・他4陣営は開発予定",
    "zh_CN": "人类与亡灵可用·其余四个阵营待开发"
  },
  "삼막전쟁 · 전투 결과": {
    "en": "Three Act War · Results",
    "ja": "三幕戦争・戦闘結果",
    "zh_CN": "三幕战争·战斗结果"
  },
  "90초 자동전투": {
    "en": "90s auto battle",
    "ja": "90秒自動戦闘",
    "zh_CN": "90秒自动战斗"
  },
  "전투 종료": {
    "en": "Battle ended",
    "ja": "戦闘終了",
    "zh_CN": "战斗结束"
  },
  "진영 대표 원화": {
    "en": "Faction concept art",
    "ja": "陣営代表原画",
    "zh_CN": "阵营代表原画"
  },
  "막별 전력 기록": {
    "en": "Act power record",
    "ja": "各幕の戦力",
    "zh_CN": "各幕战力记录"
  },
  "전력 = 생존 병력 체력 + 보호막의 절반": {
    "en": "Power = living HP + half shield",
    "ja": "戦力 = 生存HP + 障壁の半分",
    "zh_CN": "战力 = 存活生命 + 一半护盾"
  },
  "무승부": {
    "en": "Draw",
    "ja": "引き分け",
    "zh_CN": "平局"
  },
  "승리": {
    "en": "Victory",
    "ja": "勝利",
    "zh_CN": "胜利"
  },
  "패배": {
    "en": "Defeat",
    "ja": "敗北",
    "zh_CN": "失败"
  },
  "%s 진영 · %s · %d초 종료": {
    "en": "%s · %s · %ds",
    "ja": "%s陣営・%s・%d秒終了",
    "zh_CN": "%s阵营·%s·%d秒结束"
  },
  " 승리": {
    "en": " victory",
    "ja": " 勝利",
    "zh_CN": " 胜利"
  },
  "전력 %.0f": {
    "en": "Power %.0f",
    "ja": "戦力 %.0f",
    "zh_CN": "战力 %.0f"
  },
  "생존 %d명": {
    "en": "%d alive",
    "ja": "生存 %d人",
    "zh_CN": "存活 %d人"
  },
  "%d막  ·  인간 전력 %.0f  :  언데드 전력 %.0f": {
    "en": "Act %d · Human %.0f : Undead %.0f",
    "ja": "第%d幕・人間 %.0f : 不死者 %.0f",
    "zh_CN": "第%d幕·人类 %.0f : 亡灵 %.0f"
  },
  "전력 0": {
    "en": "Power 0",
    "ja": "戦力 0",
    "zh_CN": "战力 0"
  },
  "병력 0명": {
    "en": "Units 0",
    "ja": "兵力 0人",
    "zh_CN": "兵力 0人"
  },
  "1막 · 00초 / 90": {
    "en": "Act 1 · 00s / 90",
    "ja": "第1幕・00秒 / 90",
    "zh_CN": "第1幕·00秒 / 90"
  },
  "%d막 —": {
    "en": "Act %d —",
    "ja": "第%d幕 -",
    "zh_CN": "第%d幕 -"
  },
  "전투 준비": {
    "en": "Ready",
    "ja": "戦闘準備",
    "zh_CN": "战斗准备"
  },
  "· 모델 적용 대기": {
    "en": "· Models pending",
    "ja": "・モデル待ち",
    "zh_CN": "·模型待接入"
  },
  "아직 기록 없음": {
    "en": "No events yet",
    "ja": "記録なし",
    "zh_CN": "暂无记录"
  },
  "현재 막 카드": {
    "en": "Act cards",
    "ja": "現在のカード",
    "zh_CN": "当前幕卡牌"
  },
  "접기": {
    "en": "Fold",
    "ja": "閉じる",
    "zh_CN": "收起"
  },
  "카드와 전투 기록 접기": {
    "en": "Fold cards and events",
    "ja": "カードと記録を閉じる",
    "zh_CN": "收起卡牌和战斗记录"
  },
  "정지": {
    "en": "Pause",
    "ja": "停止",
    "zh_CN": "暂停"
  },
  "1배": {
    "en": "1x",
    "ja": "1倍",
    "zh_CN": "1倍"
  },
  "전체": {
    "en": "Full",
    "ja": "全体",
    "zh_CN": "全景"
  },
  "조작": {
    "en": "Controls",
    "ja": "操作",
    "zh_CN": "控制"
  },
  "추가 조작 펼치기": {
    "en": "Open controls",
    "ja": "操作を開く",
    "zh_CN": "展开控制"
  },
  "추가 조작 접기": {
    "en": "Close controls",
    "ja": "操作を閉じる",
    "zh_CN": "收起控制"
  },
  "%d막 · %s · %s": {
    "en": "Act %d · %s · %s",
    "ja": "第%d幕・%s・%s",
    "zh_CN": "第%d幕·%s·%s"
  },
  "삼막전쟁 · 카드 도감": {
    "en": "Three Act War · Codex",
    "ja": "三幕戦争・カード図鑑",
    "zh_CN": "三幕战争·卡牌图鉴"
  },
  "카드를 터치해 상세 보기 · 카드 그림은 3D 외형 확정 전 시안": {
    "en": "Tap for details · Art is provisional",
    "ja": "タップで詳細・原画は仮案",
    "zh_CN": "点击查看详情·原画为暂定稿"
  },
  "삼막전쟁 · 카드 상세": {
    "en": "Three Act War · Card details",
    "ja": "三幕戦争・カード詳細",
    "zh_CN": "三幕战争·卡牌详情"
  },
  "3D 캐릭터 미리보기": {
    "en": "3D preview",
    "ja": "3Dプレビュー",
    "zh_CN": "3D角色预览"
  },
  "기본 능력치": {
    "en": "Stats",
    "ja": "能力値",
    "zh_CN": "基础属性"
  },
  "사거리": {
    "en": "Range",
    "ja": "射程",
    "zh_CN": "射程"
  },
  "공격 간격": {
    "en": "Interval",
    "ja": "攻撃間隔",
    "zh_CN": "攻击间隔"
  },
  "현재 구현 효과": {
    "en": "Effect",
    "ja": "効果",
    "zh_CN": "当前效果"
  },
  "%d종 / 전체 %d종": {
    "en": "%d / %d cards",
    "ja": "%d種 / 全%d種",
    "zh_CN": "%d种 / 共%d种"
  },
  "편성 비용 %d / 90": {
    "en": "Cost %d / 90",
    "ja": "編成コスト %d / 90",
    "zh_CN": "编组费用 %d / 90"
  },
  "원화 시안 · 실제 3D 외형 확정 후 반영": {
    "en": "Concept art · Final 3D pending",
    "ja": "原画案・3D確定後反映",
    "zh_CN": "概念原画·待3D定稿"
  },
  "원화 미입고": {
    "en": "Art pending",
    "ja": "原画未登録",
    "zh_CN": "原画待接入"
  },
  "주문 · 병력 없음": {
    "en": "Spell · No units",
    "ja": "呪文・兵力なし",
    "zh_CN": "法术·无兵力"
  },
  "주문 카드\n별도 출전 캐릭터 없음": {
    "en": "Spell card\nNo deployable character",
    "ja": "呪文カード\n出撃キャラなし",
    "zh_CN": "法术卡\n无独立出战角色"
  },
  "병력 %d명": {
    "en": "Units %d",
    "ja": "兵力 %d人",
    "zh_CN": "兵力 %d人"
  },
  "체력 %.0f": {
    "en": "HP %.0f",
    "ja": "体力 %.0f",
    "zh_CN": "生命 %.0f"
  },
  "공격 %.0f": {
    "en": "ATK %.0f",
    "ja": "攻撃 %.0f",
    "zh_CN": "攻击 %.0f"
  },
  "사거리 %.1fm": {
    "en": "Range %.1fm",
    "ja": "射程 %.1fm",
    "zh_CN": "射程 %.1fm"
  },
  "간격 %.1f초": {
    "en": "Interval %.1fs",
    "ja": "間隔 %.1f秒",
    "zh_CN": "间隔 %.1f秒"
  },
  "%s\n실제 외형·모션 승인 대기": {
    "en": "%s\nModel and motion pending",
    "ja": "%s\n外見・モーション承認待ち",
    "zh_CN": "%s\n外观与动作待审核"
  },
  "현재 덱과 진영이 다릅니다.": {
    "en": "Different faction.",
    "ja": "陣営が異なります。",
    "zh_CN": "阵营不同。"
  },
  "이미 선택 슬롯에 있는 카드": {
    "en": "Already selected",
    "ja": "選択済みカード",
    "zh_CN": "已选卡牌"
  },
  "%d막 · %d번 슬롯 교체 가능": {
    "en": "Act %d · Slot %d can replace",
    "ja": "第%d幕・スロット%d交換可",
    "zh_CN": "第%d幕·可替换%d号卡槽"
  },
  "중립": {
    "en": "Neutral",
    "ja": "中立",
    "zh_CN": "中立"
  },
  "주문": {
    "en": "Spell",
    "ja": "呪文",
    "zh_CN": "法术"
  },
  "받는 피해 22% 감소.": {
    "en": "22% less damage taken.",
    "ja": "被ダメージ22%減少。",
    "zh_CN": "受到伤害减少22%。"
  },
  "돌격 병과 우선 공격, 돌격 대상 피해 40% 증가.": {
    "en": "Targets chargers first, +40% damage to them.",
    "ja": "突撃兵を優先・対突撃ダメージ40%増加。",
    "zh_CN": "优先攻击冲锋单位，对其伤害增加40%。"
  },
  "5m 내 인간 아군 공격력 15% 증가.": {
    "en": "+15% attack for human allies within 5m.",
    "ja": "5m内の人間味方の攻撃15%増加。",
    "zh_CN": "5米内人类友军攻击增加15%。"
  },
  "지휘 병과. 고유 지휘 효과는 추가 구현 예정.": {
    "en": "Command unit. Unique effect planned.",
    "ja": "指揮兵・固有効果は開発予定。",
    "zh_CN": "指挥单位·专属效果待开发。"
  },
  "원거리·치유·소환 병과 우선 공격.": {
    "en": "Prioritizes ranged, healing, and summoning units.",
    "ja": "遠距離・回復・召喚兵を優先。",
    "zh_CN": "优先攻击远程、治疗、召唤单位。"
  },
  "범위 내 생명력이 낮은 아군 치유.": {
    "en": "Heals nearby allies with low HP.",
    "ja": "範囲内の低HP味方を回復。",
    "zh_CN": "治疗范围内低生命友军。"
  },
  "공격 적중 시 4초 동안 독 피해.": {
    "en": "Hits poison for 4s.",
    "ja": "命中時4秒間の毒ダメージ。",
    "zh_CN": "命中后造成4秒毒伤害。"
  },
  "영혼 2개로 쓰러진 언데드 1명 부활.": {
    "en": "Spend 2 souls to revive 1 undead.",
    "ja": "魂2個で不死者1体を復活。",
    "zh_CN": "消耗2个灵魂复活1名亡灵。"
  },
  "아군 보호막 부여. 최대 60.": {
    "en": "Grants allies shields, up to 60.",
    "ja": "味方に最大60の障壁。",
    "zh_CN": "为友军提供最多60护盾。"
  },
  "아군 3명 이상일 때 8초 동안 공격력 20% 증가.": {
    "en": "With 3+ allies, +20% attack for 8s.",
    "ja": "味方3体以上で8秒間攻撃20%増加。",
    "zh_CN": "友军至少3名时，8秒内攻击增加20%。"
  },
  "적 2명 이상일 때 범위 피해.": {
    "en": "Area damage with 2+ enemies.",
    "ja": "敵2体以上で範囲ダメージ。",
    "zh_CN": "至少2名敌人时造成范围伤害。"
  },
  "적에게 6초 동안 독 부여.": {
    "en": "Poisons enemies for 6s.",
    "ja": "敵に6秒間の毒。",
    "zh_CN": "使敌人中毒6秒。"
  },
  "아군의 독 상태 제거.": {
    "en": "Cleanses ally poison.",
    "ja": "味方の毒を解除。",
    "zh_CN": "清除友军中毒状态。"
  },
  "영혼을 사용해 쓰러진 언데드 최대 3명 부활.": {
    "en": "Uses souls to revive up to 3 undead.",
    "ja": "魂で不死者を最大3体復活。",
    "zh_CN": "消耗灵魂，最多复活3名亡灵。"
  },
  "영혼 병과. 개별 고유 효과는 추가 구현 예정.": {
    "en": "Soul unit. Unique effect planned.",
    "ja": "魂兵・固有効果は開発予定。",
    "zh_CN": "灵魂单位·专属效果待开发。"
  },
  "사거리 내 적을 자동으로 공격.": {
    "en": "Automatically attacks enemies in range.",
    "ja": "射程内の敵を自動攻撃。",
    "zh_CN": "自动攻击射程内敌人。"
  },
  "15/15  ·  비용 %d/90": {
    "en": "15/15 · Cost %d/90",
    "ja": "15/15・コスト %d/90",
    "zh_CN": "15/15·费用 %d/90"
  },
  "주문 · 비용 %d": {
    "en": "Spell · Cost %d",
    "ja": "呪文・コスト %d",
    "zh_CN": "法术·费用 %d"
  },
  "%d명": {
    "en": "%d",
    "ja": "%d人",
    "zh_CN": "%d人"
  },
  "중립 %d/5 · %s": {
    "en": "Neutral %d/5 · %s",
    "ja": "中立 %d/5・%s",
    "zh_CN": "中立 %d/5·%s"
  },
  "편성 가능": {
    "en": "Valid deck",
    "ja": "編成可",
    "zh_CN": "可编组"
  },
  "교환할 슬롯 선택": {
    "en": "Select slot",
    "ja": "交換先を選択",
    "zh_CN": "选择交换卡槽"
  },
  "3D 모델 %d/%d · %s": {
    "en": "3D models %d/%d · %s",
    "ja": "3Dモデル %d/%d・%s",
    "zh_CN": "3D模型 %d/%d·%s"
  },
  "미입고 모델 있음": {
    "en": "Models pending",
    "ja": "未登録あり",
    "zh_CN": "部分模型待接入"
  },
  "구조 확인": {
    "en": "Structure checked",
    "ja": "構造確認済み",
    "zh_CN": "结构已确认"
  },
  "%d막  —": {
    "en": "Act %d —",
    "ja": "第%d幕 -",
    "zh_CN": "第%d幕 -"
  },
  "전투 진행 중": {
    "en": "Battle live",
    "ja": "戦闘中",
    "zh_CN": "战斗中"
  },
  "%d막 · %02d초 / 90": {
    "en": "Act %d · %02ds / 90",
    "ja": "第%d幕・%02d秒 / 90",
    "zh_CN": "第%d幕·%02d秒 / 90"
  },
  "%d막 · %s": {
    "en": "Act %d · %s",
    "ja": "第%d幕・%s",
    "zh_CN": "第%d幕·%s"
  },
  "진행": {
    "en": "Live",
    "ja": "進行",
    "zh_CN": "进行"
  },
  "대기": {
    "en": "Wait",
    "ja": "待機",
    "zh_CN": "等待"
  },
  "%d막  %.0f : %.0f": {
    "en": "Act %d %.0f : %.0f",
    "ja": "第%d幕 %.0f : %.0f",
    "zh_CN": "第%d幕 %.0f : %.0f"
  },
  "투입": {
    "en": "Deploy",
    "ja": "投入",
    "zh_CN": "部署"
  },
  "발동": {
    "en": "Cast",
    "ja": "発動",
    "zh_CN": "施放"
  },
  "만료": {
    "en": "Expire",
    "ja": "終了",
    "zh_CN": "结束"
  },
  "%02d초  %s %s": {
    "en": "%02ds %s %s",
    "ja": "%02d秒 %s %s",
    "zh_CN": "%02d秒 %s %s"
  },
  "%s 승리": {
    "en": "%s wins",
    "ja": "%s 勝利",
    "zh_CN": "%s 胜利"
  },
  "확대": {
    "en": "Zoom",
    "ja": "拡大",
    "zh_CN": "放大"
  },
  "교전 확대": {
    "en": "Focus fight",
    "ja": "交戦拡大",
    "zh_CN": "聚焦交战"
  },
  "재생": {
    "en": "Play",
    "ja": "再生",
    "zh_CN": "播放"
  },
  "계속": {
    "en": "Resume",
    "ja": "再開",
    "zh_CN": "继续"
  },
  "%d배": {
    "en": "%dx",
    "ja": "%d倍",
    "zh_CN": "%d倍"
  },
  "대기 · 90초": {
    "en": "Ready · 90s",
    "ja": "待機・90秒",
    "zh_CN": "等待·90秒"
  },
  "전투 시작을 누르면 자동 계산": {
    "en": "Press battle to begin",
    "ja": "戦闘開始で自動計算",
    "zh_CN": "点击开始战斗"
  },
  "방패병": {
    "en": "Shieldbearer",
    "ja": "盾兵",
    "zh_CN": "盾兵"
  },
  "궁수": {
    "en": "Archer",
    "ja": "弓兵",
    "zh_CN": "弓兵"
  },
  "검병": {
    "en": "Swordsman",
    "ja": "剣兵",
    "zh_CN": "剑兵"
  },
  "전투사제": {
    "en": "Battle Cleric",
    "ja": "戦闘司祭",
    "zh_CN": "战斗祭司"
  },
  "전투기수": {
    "en": "Standard",
    "ja": "旗手",
    "zh_CN": "旗手"
  },
  "경기병": {
    "en": "Light Cavalry",
    "ja": "軽騎兵",
    "zh_CN": "轻骑兵"
  },
  "왕실근위대": {
    "en": "Royal Guard",
    "ja": "王室近衛兵",
    "zh_CN": "皇家卫队"
  },
  "성기사": {
    "en": "Paladin",
    "ja": "聖騎士",
    "zh_CN": "圣骑士"
  },
  "황금기사 레온": {
    "en": "Knight Leon",
    "ja": "黄金騎士レオン",
    "zh_CN": "黄金骑士雷昂"
  },
  "신성축복": {
    "en": "Divine Blessing",
    "ja": "聖なる祝福",
    "zh_CN": "神圣祝福"
  },
  "총공격": {
    "en": "All-Out Attack",
    "ja": "総攻撃",
    "zh_CN": "总攻"
  },
  "화염구": {
    "en": "Fireball",
    "ja": "火球",
    "zh_CN": "火球"
  },
  "해골검병": {
    "en": "Skeleton Sword",
    "ja": "骸骨剣兵",
    "zh_CN": "骷髅剑兵"
  },
  "해골방패병": {
    "en": "Skeleton Shield",
    "ja": "骸骨盾兵",
    "zh_CN": "骷髅盾兵"
  },
  "좀비": {
    "en": "Zombie",
    "ja": "ゾンビ",
    "zh_CN": "僵尸"
  },
  "해골궁수": {
    "en": "Skeleton Archer",
    "ja": "骸骨弓兵",
    "zh_CN": "骷髅弓手"
  },
  "구울": {
    "en": "Ghoul",
    "ja": "グール",
    "zh_CN": "食尸鬼"
  },
  "영혼수집가": {
    "en": "Soul Collector",
    "ja": "魂の収集者",
    "zh_CN": "灵魂收集者"
  },
  "강령술사": {
    "en": "Necromancer",
    "ja": "死霊術師",
    "zh_CN": "亡灵法师"
  },
  "죽음의 기사": {
    "en": "Death Knight",
    "ja": "死の騎士",
    "zh_CN": "死亡骑士"
  },
  "리치": {
    "en": "Lich",
    "ja": "リッチ",
    "zh_CN": "巫妖"
  },
  "해골왕 모르덴": {
    "en": "King Morden",
    "ja": "骸骨王モルデン",
    "zh_CN": "骷髅王莫登"
  },
  "집단부활": {
    "en": "Mass Revival",
    "ja": "集団復活",
    "zh_CN": "群体复活"
  },
  "부패의 안개": {
    "en": "Rotting Mist",
    "ja": "腐敗の霧",
    "zh_CN": "腐朽迷雾"
  },
  "종족 또는 카드 수 오류": {
    "en": "Invalid faction or card count",
    "ja": "陣営または枚数エラー",
    "zh_CN": "阵营或卡牌数量错误"
  },
  "미등록 카드": {
    "en": "Unknown card",
    "ja": "未登録カード",
    "zh_CN": "未注册卡牌"
  },
  "종족 혼합 금지": {
    "en": "Faction mixing prohibited",
    "ja": "陣営混合禁止",
    "zh_CN": "禁止混合阵营"
  },
  "중복 제한": {
    "en": "Duplicate limit",
    "ja": "重複制限",
    "zh_CN": "重复限制"
  },
  "막당 유닛 최소 2장": {
    "en": "At least 2 units per act",
    "ja": "各幕ユニット2枚以上",
    "zh_CN": "每幕至少2张单位"
  },
  "편성 비용 또는 중립 제한 초과": {
    "en": "Cost or neutral limit exceeded",
    "ja": "コストまたは中立制限超過",
    "zh_CN": "费用或中立上限超出"
  },
  "원화 준비 중": {
    "en": "Art pending",
    "ja": "原画準備中",
    "zh_CN": "原画筹备中"
  },
  "유닛 카드 아님": {
    "en": "Not a unit card",
    "ja": "ユニットではない",
    "zh_CN": "非单位卡"
  },
  "실제 베이크 모델 없음": {
    "en": "3D model pending",
    "ja": "3Dモデル未登録",
    "zh_CN": "3D模型待接入"
  },
  "모델 로드 실패": {
    "en": "Model load failed",
    "ja": "モデル読込失敗",
    "zh_CN": "模型加载失败"
  },
  "메시 또는 골격 미확인": {
    "en": "Mesh or rig unverified",
    "ja": "メッシュ・骨格未確認",
    "zh_CN": "网格或骨骼未确认"
  },
  "필수 모션 누락: ": {
    "en": "Missing required motion: ",
    "ja": "必須モーション不足: ",
    "zh_CN": "缺少必要动作: "
  },
  "구조 로드 확인": {
    "en": "Structure loaded",
    "ja": "構造読込確認",
    "zh_CN": "结构加载已确认"
  }
}
static var installed:=false
static func install()->void:
	if installed:return
	for locale in LANGS:
		var tx:=Translation.new()
		tx.locale=locale
		for key in DATA:tx.add_message(key,key if locale=="ko" else DATA[key][locale])
		TranslationServer.add_translation(tx)
	installed=true

static func selected()->String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ui-locale="):
			var value:=arg.trim_prefix("--ui-locale=")
			if value in LANGS:return value
	if "--smoke" in OS.get_cmdline_user_args() or "--capture-ui" in OS.get_cmdline_user_args():return "ko"
	var cfg:=ConfigFile.new()
	if cfg.load(PREF)==OK:
		var value:String=str(cfg.get_value("ui","language","ko"))
		if value in LANGS:return value
	return "ko"

static func save(locale:String)->bool:
	if not locale in LANGS:return false
	var cfg:=ConfigFile.new()
	cfg.set_value("ui","language",locale)
	return cfg.save(PREF)==OK

static func font(locale:String)->Font:
	var i:=LANGS.find(locale)
	return load(FONTS[maxi(0,i)]) as Font


static var rounded_cache:Font
static var korean_display:Font
static func display_font(locale:String)->Font:
	if locale=="ko":
		if korean_display==null:korean_display=load("res://assets/fonts/Pretendard-Bold.otf") as Font
		return korean_display
	if locale!="en":return font(locale)
	if rounded_cache==null:
		rounded_cache=load("res://assets/fonts/Triwar-Rounded.ttf") as Font
		rounded_cache.fallbacks=[font("en")]
	return rounded_cache
