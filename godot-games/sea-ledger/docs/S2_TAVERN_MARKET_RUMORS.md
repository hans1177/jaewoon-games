# S2 — Tavern market rumours / 주점의 교역 소문

Status: **localized UX and dialogue design draft; no runtime implementation or verification**. Scope: Steam PC and Android, Godot 4 SEA LEDGER · 1517. Coordination: [#20742](https://github.com/hans1177/jaewoon-games/issues/20742). This is game dialogue, not an account of historical market prices.

## 1. Tone / 말투

A fictional tavern keeper, sailor, merchant or clerk may pass on a lead, not certify a destination price. Use plain, warm, slightly maritime period colour: captain, market, cargo, ledger, chart, merchant. Avoid invented historical characters, real person's quotations, modern stock exchange jargon, contemporary financial advice, exaggerated pseudo-archaic spelling, stereotypes, and guaranteed profits. The four lines for each ID mean the same thing in Korean, English, Japanese and Simplified Chinese. A snippet belongs to the same existing report or observation in every language; changing language must not generate a new report.

## 2. Meaning of placeholders (design contract; not new economic or save fields)

| Placeholder | Meaning / provenance |
|---|---|
| `{port}`, `{origin}` | Localized display name resolved from existing port ID; no invented route. Use origin only where the existing data/route supports the lead. |
| `{goods}` | Display name of an existing goods ID. Never substitute another product. |
| `{source}` | Localized name/role of an actual existing in-game report/observation source. Anonymous tavern chatter may be explicitly anonymous; no invented named authorities or fabricated eyewitness. |
| `{time}` | Actual in-game time of the underlying observation/report, localized; when unknown show “확인 기록 없음” equivalent rather than a made-up time. Report time and observation time must not be conflated. |
| `{freshness}` | Localized elapsed age derived only from the actual recorded timestamp and game clock. If timestamp absent, unknown; older information is not current. No invented freshness threshold or hidden timer. |
| `{availability}` | The actual observed stock/availability for the specified port/goods, with the observation time. Missing observation = unknown, not zero; an observed zero is not a promise of remaining sold out. |
| `{reputation}` | Existing, evidence-backed source record based on confirmed observations only, if available in runtime. Otherwise omit R13 and show no record/unknown. No arbitrary star ratings, invented confidence or new reputation mechanic. |
| `{profit}`, `{loss}` | Actual realized result of a completed sale from the authoritative ledger/transaction accounting, localized amount with existing currency/unit. Profit uses only recorded proceeds and costs attributed by the existing economy; loss is positive magnitude of a negative result. Never estimate or hardcode. If actual cost basis or confirmed result is absent, do not present a profit/loss line. Zero uses the dedicated label. |

All inserted terms are display strings only; no unresolved placeholder visible. Render with text escaping and locale-safe amount/date formats. Use localized names (or established localized fallback) without changing IDs or parsing labels to alter mechanics. A game-generated lead has no historical fact status.

## 3. Reusable short dialogue (15 IDs × 4 languages)

The **condition** describes when wording is appropriate, not a new mechanic. R01–R03 are unverified leads only; R04–R06 need the stated report facts; R07–R08 require an actual observation; R09 only known freshness; R10 only an existing valid route lead; R11 is the absence of special demand evidence, not no buyers; R12 only if the existing report list really has no new confirmed observation; R13 requires confirmed source history; R14–R15 only after a completed ledger transaction. If an input is absent, use the shorter neutral state/unknown label; do not invent it.

| ID | Condition | KO | EN | JA | zh-Hans |
|---|---|---|---|---|---|
| R01 | lead | 선장님, {port}에서는 {goods} 구하는 손님이 있다는군요. 장터에서 확인해 보시죠. | Captain, word is that buyers in {port} seek {goods}. Best ask at the market. | 船長、{port}では{goods}を求める声があるそうです。市で確かめてみては。 | 船长，听说{port}有人求购{goods}。不妨到市集问问。 |
| R02 | lead | {port}에서 {goods} 구할 수 있다는군요. 아직 직접 본 것은 아닙니다. | I've heard {goods} may be had in {port}, though I haven't seen them myself. | {port}で{goods}が手に入るそうですが、私はまだ見ていません。 | 听说在{port}或许能买到{goods}，不过我还没亲眼见过。 |
| R03 | source | {source}에게 {port}의 {goods} 이야기를 들었습니다. 확인은 아직입니다. | I heard from {source} about {goods} in {port}. The tale is yet unverified. | {source}から{port}の{goods}の話を聞きました。真偽はまだ不明です。 | {source}提起了{port}的{goods}，消息尚未证实。 |
| R04 | aged | {port}의 {goods} 소식은 {time} 무렵 이야기입니다. 지금은 다를 수 있지요. | The word on {goods} in {port} dates to {time}. Things may have changed. | {port}の{goods}の話は{time}頃のものです。今は違うかもしれません。 | 关于{port}的{goods}，那是{time}的消息，如今未必一样。 |
| R05 | availability unknown | {port} 장터의 {goods} 재고는 아직 모르겠습니다. | Whether {goods} remain at the market in {port}, I cannot say. | {port}の市に{goods}がまだ残っているかは、分かりません。 | {port}的市集还有没有{goods}，我可说不准。 |
| R06 | conflicting reports | {port}의 {goods} 이야기는 서로 다릅니다. 한쪽 말만 믿지는 마시죠. | Accounts of {goods} in {port} don't agree. Trust neither without a look. | {port}の{goods}については話が食い違っています。片方の言い分だけは信じぬことです。 | 关于{port}的{goods}，众说不一。可别只信一面之词。 |
| R07 | observed stock only | {time}, {port}에서 확인한 {goods} 재고는 {availability}입니다. | As observed in {port} at {time}, {goods}: {availability}. | {time}に{port}で確認した{goods}の在庫は、{availability}です。 | {time}在{port}查到的{goods}存货：{availability}。 |
| R08 | observed direction only | {time}에 {port}에서 확인한 {goods} 거래 조건입니다. 다시 값을 살피세요. | These terms for {goods} were observed in {port} at {time}. Ask the price anew. | {port}の{goods}の取引条件は{time}に確認したものです。値を改めて確かめましょう。 | 这是{time}在{port}查到的{goods}交易条件，价格还得重新问过。 |
| R09 | freshness | {port}의 {goods} 소식은 {freshness}입니다. 지금 값은 장터에서 확인하세요. | News of {goods} in {port}: {freshness}. Ask at the market for today's price. | {port}の{goods}の情報は{freshness}です。今の値は市でお確かめください。 | {port}的{goods}消息：{freshness}。眼下的价格，请到市集核实。 |
| R10 | route lead | {origin}에서 {goods} 싣고 {port}로 가는 길을 알아보시죠. 남는 장사일지는 두고 봐야 합니다. | Look into carrying {goods} from {origin} to {port}. Whether it pays remains to be seen. | {origin}で{goods}を積み、{port}へ運ぶ道を調べましょう。儲かるかどうかはまだ分かりません。 | 不妨打听从{origin}装载{goods}运往{port}的航路。能否赚钱，还难说。 |
| R11 | no special demand | {port}의 {goods} 특별 수요는 아직 확인되지 않았습니다. | We have no word that {goods} are specially sought in {port}. | {port}で{goods}が特に求められているという確かな情報はありません。 | 尚无可靠消息说{port}特别需要{goods}。 |
| R12 | no news | 오늘은 {port}의 {goods}에 관해 새로 확인된 소식이 없습니다. | No new word has been confirmed today about {goods} in {port}. | 今日は{port}の{goods}について新たな確認情報はありません。 | 今日还没有关于{port}的{goods}的新确切消息。 |
| R13 | reputation observed | {source}에게서 들은 말은 {reputation}입니다. 그래도 장터에서 확인하세요. | The record of {source} is {reputation}. Even so, check at the market. | {source}のこれまでの情報の確かさは{reputation}です。それでも市で確かめましょう。 | {source}过往消息的可靠程度：{reputation}。即便如此，也请到市集核实。 |
| R14 | transaction observed | {goods} 거래가 끝났습니다. 장부에 남은 실제 이익: {profit} | The deal in {goods} is done. Actual profit entered in the ledger: {profit}. | {goods}の取引が済みました。帳簿に記した実際の利益：{profit}。 | {goods}交易已结清。账本记载的实际利润：{profit}。 |
| R15 | transaction negative | {goods} 거래가 끝났습니다. 장부에 남은 실제 손실: {loss} | The deal in {goods} is done. Actual loss entered in the ledger: {loss}. | {goods}の取引が済みました。帳簿に記した実際の損失：{loss}。 | {goods}交易已结清。账本记载的实际亏损：{loss}。 |

## 4. Compact UX labels

| Key / meaning | KO | EN | JA | zh-Hans |
|---|---|---|---|---|
| Market rumours | 장터 소문 | Market rumours | 市の噂 | 市集传闻 |
| Unverified | 미확인 | Unverified | 未確認 | 未经证实 |
| Last observed | 마지막 확인 | Last observed | 最終確認 | 最近核实 |
| Source | 출처 | Source | 情報元 | 消息来源 |
| Freshness | 소식의 시점 | Age of news | 情報の新しさ | 消息时效 |
| Availability | 재고 | Stock | 在庫 | 存货 |
| Unknown | 알 수 없음 | Unknown | 不明 | 未知 |
| No previous observation | 확인 기록 없음 | No prior observation | 確認記録なし | 无核实记录 |
| Source reputation | 출처 신뢰 기록 | Source's record | 情報元の実績 | 消息来源过往记录 |
| Open market | 장터 열기 | Open market | 市を開く | 查看市集 |
| View chart | 해도 보기 | View chart | 海図を見る | 查看海图 |
| Close | 닫기 | Close | 閉じる | 关闭 |
| Zero profit | 이익·손실 없음 | No profit or loss | 損益なし | 不盈不亏 |

## 5. Game UI proposal (Claude owns runtime)

- Open the existing tavern menu or side panel. One headline line, followed by port, goods, source, **unverified or last observed**, actual observation timestamp (or no record), age and stock (or unknown). Source reputation is shown only when confirmed history exists. Use words in addition to colour to distinguish these states.
- The same unverified lead stays unverified even if it sounds persuasive. An actual market observation identifies the observed port/goods/time and changes only its factual presentation. Unknown current prices remain unknown; if existing data exposes a historical observed price, clearly label it “last observed” with timestamp (not a current executable quote). No sample price displayed as live.
- Buttons: market/chart navigation and close in the existing UI, visible and touch-friendly. Market button means local market or selects destination on an existing chart; never instantly relocates or executes an order. Follow canonical landscape layouts 1280×720 and 800×360, 64px target in 1280 reference, no fixed bottom button or hover-only interaction. Keep content scrollable and long localized strings wrap; retain readable timestamp and availability labels.
- Reopening, switching language, dismissing or reading a rumour is presentation only. No hidden RNG draw, automatic reroll, changed demand/supply, time advance, inventory, money, reward, dialogue farming, extra gossip payout, new persistence or economy/state changes. No purchase button guaranteeing a return. Price/stock are established by the existing market and ledger, not by rumours. If no real observation/reputation data exists, render unknown, not a simulated record.

## 6. Exact examples from exported game data, not historical claims

Verified on main `17ab44a1561fa1206af8eb53acdf75ff7ae8c65b`, `data/ports.json` blob `9e85501f710e286a7f024a1d40972584a861563d`: `Ports.lisbon.produces` includes `pepper`, `spice`, `porcelain`, `salt`. `Ports.london.demands` includes `pepper`, `spice`, `porcelain` but **not `salt`**. The exported produces field is a game supply category, not evidence that Lisbon manufactured or grew these goods in 1517. These are static category examples, not current stock, price, availability, travel feasibility or profit guarantees.

| Product ID | KO | EN | JA | zh-Hans | Lisbon supply category | London demand category |
|---|---|---|---|---|---|---|
| pepper | 후추 | Pepper | 胡椒 | 胡椒 | yes | yes |
| spice | 향신료 | Spices | 香辛料 | 香料 | yes | yes |
| porcelain | 도자기 | Porcelain | 磁器 | 瓷器 | yes | yes |
| salt | 소금 | Salt | 塩 | 盐 | yes | **not listed** |

Port labels: Lisbon / 리스본 / リスボン / 里斯本; London / 런던 / ロンドン / 伦敦. For a hypothetical report tied to a real in-game source about pepper, spices or porcelain, R01 may express an unverified London demand lead, and R10 a Lisbon-to-London lead only if the existing route model supports it. Salt must not use an asserted London special-demand lead from this dataset: R11 is appropriate when there is no other confirmed demand evidence; a normal market may still accept it. Do not infer stock or margin from the categories. The first profit is computed from the actual successful buy/sell transactions and recorded cost basis, not fixed by the tutorial, and may instead be zero or negative.

## 7. Handoff boundaries

No changes to rules, data, scripts, state, RNG, gates, assets, release or Steam page. This document is a localized writing and UI proposal; the existing market accounting remains authoritative. Actual runtime, two screen sizes and trade receipts remain unverified in this document.
