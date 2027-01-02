--!strict
-- Fact-based setting for the actual 1517 start. No game bonus, reward, quest,
-- ownership, or port-availability changes. "route" describes period trade links,
-- not an unlocked in-game route. Sources are retained for editorial verification.
local History = {}
export type Entry = { short: string, title: string, text: string, route: string, source: string, bonusSummary: string? }
History.By1517 = {
	england = {
		short = "튜더 왕조", title = "헨리 8세 시대 · 템스강",
		text = "튜더 왕조의 헨리 8세가 다스리는 잉글랜드. 런던의 템스강에는 선박이 오가고 상인 길드가 활동해요. 양모 직물은 중요한 수출품이에요.",
		route = "템스강 · 영국해협 · 저지대", source = "https://www.gresham.ac.uk/watch-now/livery-companies-tudor-london",
	},
	netherlands = {
		short = "합스부르크령", title = "합스부르크령 저지대 · 암스테르담",
		text = "아직 독립 네덜란드 공화국은 없어요. 카를의 합스부르크령 저지대에서 홀란트의 도시들은 해상 운송과 발트해 교역을 발전시키고 있어요.",
		route = "암스테르담 · 북해 · 발트해", source = "https://publishing.cdlib.org/ucpressebooks/public/book/holland-under-habsburg-rule-1506-1566-the-formation-of-a-body-politic.html",
	},
	france = {
		short = "프랑수아 1세", title = "프랑수아 1세 시대 · 센강",
		text = "프랑수아 1세가 다스리는 프랑스. 루앙은 센강 수운을 통해 바다로 이어져요. 왕은 1517년 센강 하구에 새 항구 르아브르를 세우도록 했어요.",
		route = "루앙 · 센강 하구 · 영국해협", source = "https://lehavre.fr/que-faire-au-havre/lh-culture/panorama/1517-et-plus",
	},
	-- Juana retained the title without effective power: https://pares.cultura.gob.es/ParesBusquedas20/catalogo/autoridad/46503/imprimir
	spain = {
		short = "카를과 후아나", title = "카스티야·아라곤 왕권 · 세비야",
		bonusSummary = "인디아스 항해 교역 (시작 코인 +150, 전투 경험 +10%)",
		text = "카를 1세가 왕위에 올랐고 어머니 후아나는 여왕 칭호를 유지했지만 실권은 없었어요. 과달키비르강의 세비야에는 아메리카 항해와 무역을 관장하는 인디아스 무역 관리소가 자리하고 있어요.",
		route = "세비야 · 카나리아 제도 · 카리브해", source = "https://pares.cultura.gob.es/ParesBusquedas20/catalogo/autoridad/46426/imprimir",
	},
	portugal = {
		short = "마누엘 1세", title = "마누엘 1세 시대 · 테주강 하구",
		text = "마누엘 1세가 다스리는 포르투갈. 인도양으로 이어지는 희망봉 항로를 통해 후추와 향신료가 리스본 부두에 도착해요.",
		route = "리스본 · 희망봉 · 인도양", source = "https://www.dhm.de/archiv/ausstellungen/neue-welten/en/portugal_im_sechzehnten_jahrhundert.html",
	},
	denmark = {
		short = "크리스티안 2세", title = "크리스티안 2세 시대 · 외레순",
		text = "덴마크와 노르웨이를 다스리는 크리스티안 2세는 스웨덴 왕권을 주장해요. 코펜하겐 곁 외레순 해협은 발트해로 가는 선박의 통행세와 교역으로 중요했어요.",
		route = "코펜하겐 · 외레순 · 북해와 발트해", source = "https://media.unesco.org/sites/default/files/webform/mow001/danemark_sound_toll_registers.pdf",
	},
	sweden = {
		short = "스텐 스투레(소)", title = "스텐 스투레(연소자) 섭정 · 스톡홀름",
		text = "스웨덴은 스텐 스투레(연소자)가 섭정하며 칼마르 연합의 크리스티안 2세 지지파와 대립해요. 1517년 스톡홀름 회의에도 이 갈등이 드러나요.",
		route = "스톡홀름 · 발트해", source = "https://stockholmskallan.stockholm.se/post/28096",
	},
	venice = {
		short = "상업 공화국", title = "베네치아 공화국 · 아드리아해",
		text = "베네치아는 석호에 자리한 상업 공화국이에요. 상인과 선박은 지중해 항구를 잇고, 동방 상품이 유럽의 시장으로 전해져요.",
		route = "베네치아 · 아드리아해 · 지중해", source = "https://www.cambridge.org/core/books/abs/italian-renaissance-state/venice-and-the-terraferma/498C1203078F9EEE3572AC42721F3D40",
	},
	ottoman = {
		short = "셀림 1세", title = "셀림 1세 시대 · 보스포루스",
		text = "오스만의 셀림 1세는 1517년 맘루크 왕조의 이집트를 정복했어요. 수도 이스탄불은 흑해와 지중해를 잇고, 기존 동지중해 교역권의 이집트가 오스만 통치 아래 들어가요.",
		route = "이스탄불 · 동지중해 · 이집트", source = "https://www.metmuseum.org/essays/the-art-of-the-ottomans-before-1600",
	},
	swahili = {
		short = "해안 도시들", title = "스와힐리 해안 · 잔지바르",
		text = "하나의 근대 국가가 아니라 여러 스와힐리 해안 공동체가 인도양을 통해 교역하던 곳이에요. 16세기 초에는 포르투갈 세력도 동아프리카 해안에 들어왔어요.",
		route = "잔지바르 · 동아프리카 해안 · 인도양", source = "https://whc.unesco.org/en/list/173",
	},
	malabar = {
		short = "자모린의 항구", title = "자모린의 칼리컷 · 말라바르",
		text = "칼리컷은 자모린이 다스리는 무역항이에요. 후추와 향신료를 거래하던 인도양 상인들 곁으로 포르투갈 선박도 들어와 경쟁하는 시대예요.",
		route = "칼리컷 · 아라비아해 · 홍해와 인도양", source = "https://kozhikode.nic.in/en/about-district/history/",
	},
	china = {
		short = "명나라 정덕제", title = "명나라 정덕제 시대 · 광저우",
		text = "명나라 정덕제의 시대예요. 해상 무역은 명의 규제를 받았지만 광저우에 외국 상인들이 드나들었어요. 1517년 포르투갈 사절도 광둥에 왔어요.",
		route = "광저우 · 남중국해 · 동남아시아", source = "https://resources.metmuseum.org/resources/metpublications/pdf/China_Trade_Porcelain_Patterns_of_Exchange.pdf",
	},
	korea = {
		short = "조선 중종", title = "조선 중종 시대 · 부산포",
		bonusSummary = "남해 수군과 항해 (전투 경험 +15%, 항해 속도 +2%) · 극동 시작",
		text = "조선 중종의 시대예요. 1510년 삼포왜란 뒤 1512년 임신약조로 제포만 대일 교역을 재개했어요. 게임 시작지 부산포는 당시 해안 방어의 요충지로, 실제 재개항은 1521년이에요.",
		route = "부산포 · 대한해협 · 쓰시마", source = "https://contents.history.go.kr/mobile/kc/view.do?code=kc_age_30&levelId=kc_i302810",
	},
	japan = {
		short = "전국시대", title = "무로마치 막부 말기 · 오사카만",
		text = "일본은 전국시대에 들어선 무로마치 막부의 말기예요. 오사카만 일대와 사카이의 상인들은 국내외 해상 교역으로 활기를 띠었어요.",
		route = "오사카만 · 사카이 · 세토 내해", source = "https://www.sakai-tcb.or.jp/en/about-sakai/history/",
	},
	-- INAH: Veracruz 1519, viceroyalty 1535. UNESCO: south-coast settlement c.1515, present Old Havana c.1519.
	-- https://www.difusion.inah.gob.mx/images/guias/01_san-juan-ulua.pdf ; https://whc.unesco.org/en/list/204
	new_spain = {
		short = "카리브해 공동체", title = "카리브해 · 쿠바의 초기 식민 거점",
		text = "베라크루스(1519)와 누에바 에스파냐 부왕령(1535)은 아직 없어요. 원주민과 식민 세력이 마주한 쿠바가 대체 시작지예요. 아바나는 1515년경 남해안 정착지였고 현 북서 항구는 1519년경 형성돼요.",
		route = "쿠바 연안 · 카리브해 (현대 아바나 항만은 후대 형성)", source = "https://www.unesco.org/en/articles/enchanted-seashell-portrait-old-havana-0",
	},
} :: { [string]: Entry }

function History.get(id: string, year: number): Entry?
	if year ~= 1517 then return nil end
	return History.By1517[id]
end

return History
