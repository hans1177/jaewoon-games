#!/usr/bin/env python3
"""나라별 기술 자료(data/nation_tech.json). science_tree.json 의 기술 92개에 나라 15곳의 출발점(1517년)·이웃·건물이 서는 곳·네 언어 이름을 붙인다.
출발점은 큰 줄기만 맞춘 고증 추정이다(베네치아 유리, 조선 금속활자, 오스만 이즈니크 가마 따위). 돈 숫자는 없다."""
import json, os
P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
S = json.load(open(P + '/data/science_tree.json')); G = json.load(open(P + '/data/ports.json'))
FIELD = {'agri': 'husbandry grafting hunting watermill granary manure press curing ferment brew distill salt sugar polder', 'craft': 'mining papermaking clockwork logging loom sericulture dye tanning frame masonry cabinet furnace forge refine glass lens kiln',
 'commerce': 'caravan insurance spice leafcure ledger port_law crane perfume', 'sea': 'fishing rigging cannon diving carvel sawmill beacon oil_lamp star_nav projection powder squadron marine signal', 'medicine': 'midwifery seahealth herbgarden apothecary anatomy hygiene waterwork', 'politics': 'watch drill cavalry supply civil_exam fortress village_pact council city_ledger embassy charter', 'art': 'instrument song pigment carving perspective jewel engraving stagecraft', 'culture': 'costume rites feast dome collection exposition', 'learning': 'calendar letters academy translation printing experiment society'}
NAME = {l.split('|')[0]: l.split('|')[1:] for l in '''watermill|Water mills|水車製粉|水力磨坊
granary|Granaries|穀倉|谷仓
manure|Manuring|施肥|施肥
press|Screw press|ねじ圧搾機|螺旋压榨机
curing|Salting and drying|塩漬けと乾燥|腌制与风干
ferment|Fermentation|発酵と熟成|发酵与熟成
brew|Brewing|醸造|酿造
distill|Distilling|蒸留と樽熟成|蒸馏与桶陈
salt|Salt pans|塩田|盐田
sugar|Sugar refining|砂糖精製|炼糖
spice|Spice grading|香辛料の目利き|香料鉴别
leafcure|Tea and coffee curing|茶葉の焙煎|炒茶与烘焙
loom|Spinning and weaving|紡ぎと機織り|纺纱与织布
sericulture|Silk farming|養蚕|养蚕
dye|Mordant dyeing|媒染染色|媒染染色
tanning|Tanning|皮なめし|鞣革
frame|Timber and tile|木組みと瓦|木构与瓦
masonry|Brick and lime|煉瓦と石灰|砖与石灰
dome|Arches and domes|アーチとドーム|拱与穹顶
carving|Stone carving|石彫|石雕
waterwork|Aqueducts and pumps|水路とポンプ|水渠与水泵
polder|Windmill drainage|風車干拓|风车排水造田
sawmill|Wind sawmills|風車製材|风车锯木
cabinet|Cabinet making|家具細工|家具木工
carvel|Carvel hulls|平張り船体|平接船壳
crane|Treadwheel cranes|踏み車クレーン|踏轮起重机
beacon|Lighthouses and buoys|灯台と浮標|灯塔与浮标
forge|Forging|鍛造|锻造
furnace|Blast furnace|溶鉱炉|高炉
refine|Gold and silver refining|金銀精錬|金银精炼
jewel|Gem and ivory work|宝石と牙の細工|珠宝与牙雕
powder|Corned gunpowder|粒状火薬|颗粒火药
glass|Glassblowing|吹きガラス|吹制玻璃
lens|Lens grinding|レンズ研磨|磨制透镜
kiln|High-fire kilns|高温窯|高温窑
perfume|Perfume distilling|香料蒸留|香料蒸馏
apothecary|Apothecary|薬の調合|药剂调配
anatomy|Anatomy and surgery|解剖と外科|解剖与外科
hygiene|Quarantine and baths|検疫と浴場|检疫与浴场
oil_lamp|Lamp oil refining|灯油精製|灯油提炼
printing|Movable type|活版印刷|活字印刷
academy|Schools and academies|学校と書院|学校与书院
ledger|Double-entry books|複式簿記|复式记账
port_law|Port law and measures|港法と度量衡|港口法与度量衡
council|City councils|市政制度|市政制度
star_nav|Celestial navigation|天文航法|天文航海
projection|Chart projection|海図投影法|海图投影法
squadron|Fleet formations|艦隊陣形|舰队阵形
village_pact|Village compact|村の約束|乡约
city_ledger|City accounts|都市の帳簿|城市账目
embassy|Diplomatic letters|外交文書|外交文书
charter|Assembly and charter|議会と憲章|议会与宪章
song|Song and dance|歌と踊り|歌舞
pigment|Pigments|絵具づくり|颜料制作
perspective|Perspective|遠近法|透视法
engraving|Engraving|版画|版画
stagecraft|Stage and theatre|舞台と劇場|舞台与剧场
rites|Feast days and rites|祭日と儀礼|节庆与仪礼
feast|Banquets|宴の膳|宴席
collection|Collecting curiosities|博物収集|博物收藏
exposition|Expositions|博覧会|博览会
letters|Letters and numbers|読み書きそろばん|识字与算术
translation|Translation and copying|翻訳と筆写|翻译与抄写
experiment|Experiment and observation|実験と観察|实验与观察
society|Learned society|学術院|学术院
husbandry|Animal breeding|牧畜と品種|畜牧与育种
grafting|Grafting and greenhouses|接ぎ木と温室|嫁接与温室
mining|Mine galleries|坑道採掘|坑道采掘
papermaking|Papermaking|紙すき|造纸
clockwork|Clockwork|時計とぜんまい|钟表与发条
caravan|Roads and way stations|道と宿駅|道路与驿站
insurance|Marine insurance and banks|海上保険と銀行|海上保险与银行
fishing|Nets and longlines|網と延縄|渔网与延绳钓
rigging|Ropes and sails|綱と帆|绳索与船帆
cannon|Cannon founding|大砲鋳造|铸炮
diving|Diving and salvage|潜水と引き揚げ|潜水与打捞
midwifery|Midwifery|産婆と育児|接生与育婴
seahealth|Health at sea|船乗りの健康|水手保健
watch|Night watch and fire brigade|夜回りと火消し|巡夜与消防
fortress|Fortification|築城|筑城
instrument|Instrument making|楽器づくり|乐器制作
costume|Regional dress|土地の装い|地方服饰
calendar|Calendar and observatory|暦と天文台|历法与天文台
hunting|Hunting and traps|狩りと罠|狩猎与陷阱
logging|Felling and forestry|伐採と育林|伐木与育林
herbgarden|Physic gardens|薬草園|药草园
drill|Pike and shot|槍と銃の陣|枪矛与火器阵
cavalry|Horsemanship at arms|騎兵の調練|骑兵操练
supply|Army supply wagons|兵站の荷車|辎重车队
marine|Deck fighting drill|船上の戦い稽古|甲板战训练
signal|Fleet signals|艦隊の信号旗|舰队旗号
civil_exam|Choosing officials|役人えらび|选拔官吏'''.split('\n')}
BASE = 'husbandry fishing rigging hunting logging herbgarden mining papermaking midwifery watch costume caravan village_pact song pigment rites feast letters granary curing ferment brew salt frame masonry loom forge tanning apothecary ledger waterwork'
EU = 'supply cavalry marine fortress cannon watermill press dome carving furnace refine powder printing academy port_law council carvel crane'
START = {'portugal': EU + ' star_nav beacon sugar', 'spain': EU + ' star_nav sugar', 'england': EU + ' translation', 'france': EU + ' glass translation perspective', 'netherlands': EU + ' polder dye', 'denmark': 'cavalry marine watermill dome furnace refine powder council beacon carvel',
 'sweden': 'cavalry marine watermill dome furnace refine powder council carvel', 'venice': EU + ' glass beacon jewel spice dye hygiene insurance perspective translation embassy city_ledger', 'ottoman': 'drill cavalry supply marine watermill press dome carving furnace refine powder dye spice hygiene fortress cannon calendar academy jewel kiln glass perfume port_law translation city_ledger embassy',
 'china': 'civil_exam cavalry supply watermill press dome carving furnace refine powder printing academy port_law council crane kiln sericulture dye leafcure cabinet sawmill jewel translation city_ledger embassy collection', 'korea': 'civil_exam cavalry supply marine signal watermill press dome carving furnace refine powder printing academy council kiln sericulture dye leafcure cabinet instrument calendar fortress translation city_ledger embassy',
 'japan': 'cavalry marine watermill dome carving furnace refine sericulture dye leafcure kiln council port_law hygiene', 'malabar': 'calendar press dome carving furnace refine jewel spice dye port_law', 'swahili': 'dome carving spice furnace refine jewel star_nav', 'new_spain': 'calendar dome carving dye council port_law furnace refine jewel'}
LEAN = {'portugal': 'sea', 'spain': 'sea', 'england': 'sea', 'france': 'craft', 'netherlands': 'commerce', 'denmark': 'sea', 'sweden': 'craft', 'venice': 'commerce', 'ottoman': 'medicine', 'china': 'craft', 'korea': 'learning', 'japan': 'craft', 'malabar': 'commerce', 'swahili': 'commerce', 'new_spain': 'agri'}
W = 'portugal spain england france netherlands denmark sweden venice'; E = 'china korea japan'; ALL = W + ' ottoman ' + E + ' malabar swahili new_spain'
WHERE = {'유럽': W, '네덜란드': 'netherlands', '전 지역': ALL, '동아시아': E, '북유럽·북해': 'denmark sweden england netherlands', '북유럽': 'denmark sweden', '지중해·프랑스': 'france spain venice portugal', '북유럽·독일': 'denmark sweden netherlands', '지중해': 'spain venice ottoman portugal',
 '서유럽': 'england france netherlands spain portugal', '인도양·동남아': 'malabar swahili', '대서양 섬·카리브': 'portugal spain new_spain', '동·동남아시아': E + ' malabar', '아메리카': 'new_spain', '지중해·대서양 연안': 'portugal spain france venice ottoman', '서아프리카': '', '유럽·서아시아': W + ' ottoman', '이슬람권': 'ottoman swahili',
 '영국·플랑드르': 'england netherlands', '유럽·인도': W + ' malabar', '인도': 'malabar', '중국·페르시아·이탈리아': 'china venice', '지중해·이슬람권': 'spain venice ottoman swahili portugal', '북유럽·북미': 'denmark sweden', '서유럽·지중해': 'england france netherlands spain portugal venice', '아프리카·서아시아': 'swahili ottoman',
 '네덜란드·북독': 'netherlands denmark', '지중해·영국': 'england venice spain ottoman portugal', '북유럽·네덜란드': 'netherlands denmark sweden', '스웨덴·영국·독일·안데스': 'sweden england new_spain', '베네치아': 'venice', '중국·일본': 'china japan korea', '유럽·동아시아': W + ' ' + E, '해양 도시': ALL, '유럽 도시': W, '암스테르담 등': 'netherlands england venice',
 '모든 항구': ALL, '항구': ALL, '이슬람권·로마 문화권·일본': 'ottoman swahili venice japan', '목조 도시': E + ' ' + 'denmark sweden england', '유럽·이슬람권(와크프)': W + ' ottoman swahili', '유럽·동아시아·이슬람권': W + ' ' + E + ' ottoman swahili', '학술 도시': W + ' ottoman china korea'}
CULT = dict(zip(['c_%02d' % i for i in range(1, 36)], ['ottoman swahili', 'japan', 'venice spain portugal france', 'malabar', 'china', 'england netherlands france', E, 'ottoman swahili', W, 'china korea', 'ottoman swahili', 'malabar', W, 'ottoman swahili', E, W, 'ottoman', 'malabar china korea', 'japan', 'new_spain', 'swahili', 'ottoman', '', 'swahili malabar ottoman', 'malabar', E,
 'denmark sweden', 'venice', 'netherlands', 'spain venice portugal france', E + ' malabar', 'new_spain', 'swahili malabar', 'new_spain japan', 'portugal spain new_spain']))
f_of = {t: f for f, l in FIELD.items() for t in l.split()}
T = {t['id']: t for t in S['techs']}
assert set(f_of) == set(T) == set(NAME), set(T) ^ set(f_of) | set(T) ^ set(NAME)
def tier(i): return 1 + max((tier(a) for a in T[i]['after']), default=0)
def close(l):
    out = set()
    def add(i):
        if i not in out: out.add(i); [add(a) for a in T[i]['after']]
    [add(i) for i in l]; return [t for t in T if t in out]
PORTS = {n: [p for p, v in G['Ports'].items() if v['country'] == n] for n in START}
# 기술이 오가는 길: 그때 실제로 배가 다니던 이웃
near = {k: v.split() for k, v in {'portugal': 'spain malabar swahili netherlands', 'spain': 'portugal new_spain venice netherlands', 'england': 'netherlands france denmark', 'france': 'england spain venice netherlands', 'netherlands': 'england france denmark spain', 'denmark': 'sweden netherlands england', 'sweden': 'denmark netherlands',
 'venice': 'ottoman france spain', 'ottoman': 'venice malabar swahili', 'china': 'korea japan malabar', 'korea': 'china japan', 'japan': 'korea china', 'malabar': 'swahili ottoman china portugal', 'swahili': 'malabar ottoman portugal', 'new_spain': 'spain portugal'}.items()}
out = {'note': __doc__, 'fields': list(FIELD), 'techs': [], 'nations': {}, 'buildings': {}}
for i, t in T.items():
    out['techs'].append({'id': i, 'field': f_of[i], 'tier': tier(i), 'after': t['after'], 'needs': t['needs'], 'name': dict(zip(['ko', 'en', 'ja', 'zh_CN'], [t['name']] + NAME[i])), 'line': t['line'], 'buildings': t['buildings'], 'goods': t['goods']})
for n in START: out['nations'][n] = {'know': close((BASE + ' ' + START[n]).split()), 'lean': LEAN[n], 'near': near[n], 'ports': PORTS[n]}
for b in S['buildings']: out['buildings'][b['id']] = {'name': b['name'], 'min': b['minLevel'], 'tech': b['tech'], 'at': (CULT[b['id']] if b['id'] in CULT else WHERE[b['where'].replace('(양식 스킨)', '')]).split()}
out['goods'] = {g['id']: {'name': g['name'], 'from': g['from'], 'building': g['building'], 'min': g['minLevel']} for g in S['goods']}
# 통치자: 나라|시작 해|이름|영어 이름|미는 분야. 널리 알려진 재위 연도만 썼다. 표가 끝난 뒤는 이름 없이 '지금 통치자'
R = '''portugal|1495|마누엘 1세|Manuel I|sea
portugal|1521|주앙 3세|João III|commerce
portugal|1557|세바스티앙 1세|Sebastião I|sea
portugal|1580|필리프 1세(에스파냐 왕)|Filipe I (King of Spain)|sea
spain|1516|카를로스 1세|Carlos I|politics
spain|1556|펠리페 2세|Felipe II|sea
spain|1598|펠리페 3세|Felipe III|craft
england|1509|헨리 8세|Henry VIII|sea
england|1547|에드워드 6세|Edward VI|politics
england|1553|메리 1세|Mary I|politics
england|1558|엘리자베스 1세|Elizabeth I|sea
france|1515|프랑수아 1세|François I|art
france|1547|앙리 2세|Henri II|politics
france|1560|샤를 9세|Charles IX|politics
france|1574|앙리 3세|Henri III|craft
france|1589|앙리 4세|Henri IV|agri
netherlands|1506|카를 5세(저지대 영주)|Charles V (Lord of the Netherlands)|commerce
netherlands|1555|펠리페 2세(저지대 영주)|Philip II (Lord of the Netherlands)|commerce
netherlands|1572|오라녀 공 빌럼|William of Orange|sea
netherlands|1585|마우리츠 판 나사우|Maurice of Nassau|craft
denmark|1513|크리스티안 2세|Christian II|commerce
denmark|1523|프레데리크 1세|Frederik I|politics
denmark|1534|크리스티안 3세|Christian III|politics
denmark|1559|프레데리크 2세|Frederik II|sea
denmark|1588|크리스티안 4세|Christian IV|sea
sweden|1512|섭정 스텐 스투레|Regent Sten Sture the Younger|politics
sweden|1520|크리스티안 2세|Christian II|commerce
sweden|1521|구스타브 바사|Gustav Vasa|craft
sweden|1560|에리크 14세|Erik XIV|sea
sweden|1568|요한 3세|Johan III|craft
venice|1501|도제 레오나르도 로레단|Doge Leonardo Loredan|commerce
venice|1521|도제 안토니오 그리마니|Doge Antonio Grimani|commerce
venice|1523|도제 안드레아 그리티|Doge Andrea Gritti|craft
venice|1539|도제 피에트로 란도|Doge Pietro Lando|commerce
venice|1545|도제 프란체스코 도나|Doge Francesco Donà|craft
ottoman|1512|셀림 1세|Selim I|sea
ottoman|1520|쉴레이만 1세|Suleiman I|politics
ottoman|1566|셀림 2세|Selim II|craft
ottoman|1574|무라트 3세|Murad III|craft
china|1505|정덕제|Zhengde Emperor|commerce
china|1521|가정제|Jiajing Emperor|medicine
china|1567|융경제|Longqing Emperor|commerce
china|1572|만력제|Wanli Emperor|craft
korea|1506|중종|King Jungjong|learning
korea|1544|인종|King Injong|politics
korea|1545|명종|King Myeongjong|medicine
korea|1567|선조|King Seonjo|politics
japan|1508|쇼군 아시카가 요시타네|Shogun Ashikaga Yoshitane|art
japan|1521|쇼군 아시카가 요시하루|Shogun Ashikaga Yoshiharu|culture
japan|1546|쇼군 아시카가 요시테루|Shogun Ashikaga Yoshiteru|sea
malabar|1500|캘리컷의 자모린|The Zamorin of Calicut|commerce
swahili|1500|킬와의 술탄|The Sultan of Kilwa|commerce
new_spain|1502|모크테수마 2세|Moctezuma II|agri
new_spain|1521|에르난 코르테스|Hernán Cortés|craft
new_spain|1535|부왕 안토니오 데 멘도사|Viceroy Antonio de Mendoza|politics
new_spain|1550|부왕 루이스 데 벨라스코|Viceroy Luis de Velasco|agri'''
END = {'japan': 1565, 'venice': 1553, 'sweden': 1592, 'new_spain': 1564}
for n in START: out['nations'][n]['rulers'] = [[int(q[1]), q[2], q[3], q[4]] for q in (l.split('|') for l in R.split('\n')) if q[0] == n] + ([[END.get(n, 1610), '', '', LEAN[n]]] if n not in ('malabar', 'swahili') else [])
# 주민 직업 56가지(원본 resident_job_profiles)에 그 일을 열어 주는 기술을 잇는다. 빈 칸 = 처음부터 있는 일
JT = dict(q.split(':') for q in 'shepherd:husbandry fisher:fishing oyster:diving watchman:watch washer:hygiene teacher:letters healer:anatomy apothecary:apothecary scholar:translation painter:pigment musician:song priest:rites clerk:village_pact carpenter:frame smith:forge potter:kiln weaver:loom cooper:brew tailor:costume cobbler:tanning glass:glass printer:printing clock:clockwork miller:watermill beekeeper:ferment vintner:brew gardener:herbgarden netmaker:fishing salter:curing gatekeeper:watch musketeer:powder officer:fortress water:waterwork mason:masonry carter:caravan lamplighter:watch baker:ferment butcher:curing innkeeper:brew spice:spice cloth:loom banker:insurance jeweler:jewel tax:port_law harbor:port_law notary:port_law judge:council ropemaker:rigging shipwright:frame navigator:star_nav sailmaker:rigging cartographer:projection'.split())
EN = dict(q.split(':') for q in 'glass:Glassblower|water:Water seller|spice:Spice merchant|cloth:Cloth merchant|clock:Clockmaker|tax:Tax collector|harbor:Harbor officer|oyster:Oyster gatherer|salter:Fish salter|healer:Physician|cooper:Cooper|officer:Garrison officer|washer:Launderer'.split('|'))
JB = json.load(open(P + '/data/resident_job_profiles.json'))['jobs']
out['jobs'] = {j['id']: {'name': {'ko': j['name'], 'en': EN.get(j['id'], j['id'].capitalize())}, 'stage': j['stage'], 'group': g, 'tech': JT.get(j['id'], ''), 'dye': j['appearance']['dye'], 'acts': [a for p in j['phases'] for a in p[1]]} for g, l in JB.items() for j in l}
assert all(v in T for v in JT.values()) and set(JT) <= set(out['jobs']) and len(out['jobs']) == 56
json.dump(out, open(P + '/data/nation_tech.json', 'w'), ensure_ascii=False, separators=(',', ':'))
for n, v in out['nations'].items(): print(n, len(v['know']), v['near'])
