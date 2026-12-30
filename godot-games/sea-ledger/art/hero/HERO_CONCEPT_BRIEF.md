# SEA LEDGER · 1517 | 주인공 남녀 콘셉트 시트 제작 브리프

> 상태: **텍스트 설계안 · 회화 원화/모델/리그/착용 미제작·미검증** (2026-12-25). 스팀·Godot 판의 S5 인물 제작을 위한 인계 자료. 이 문서는 게임 규칙, 국가별 해금, 초상 선택, 저장 데이터를 바꾸지 않는다.
>
> 두 예시는 1517년 포르투갈 상선의 남성 선장과 스와힐리 연안의 여성 상인 선장이라는 **가상의 플레이어 인물**이다. 국가 선택마다 같은 서양 얼굴을 강요하지 않는다. 각각의 기본 몸체는 15국 × 3계층 × 남녀의 복장/헤어/피부색/얼굴 다양화를 지원하기 위한 출발점이지, 실제 역사 인구의 평균이나 고정 기본 국가가 아니다. 최종 인물명·출신·스토리는 오너가 정한다.

## 1. 공통 아트 기준

- 회화풍 사실주의. 16세기 초 인물화의 관찰력과 절제된 명암을 참고하되, 특정 화가의 얼굴·그림·현대 게임 캐릭터를 복제하지 않는다. 피부는 피부결, 자연스러운 주근깨나 햇빛에 그을린 부분, 눈 밑의 현실적인 명암을 살리고 과한 미용 보정·플라스틱 광택·현대 화장을 피한다.
- 따뜻한 호박색/황토색/낡은 목재, 억제된 짙은 청록·남색 그림자. 실루엣과 주요 재질이 작은 화면에서도 구별되어야 한다. 신발의 밑창·갑피, 모자의 챙·정수리, 머리카락의 헤어라인, 옷의 겹과 여밈이 실제 별개 형태로 읽혀야 한다.
- 단순 사각 몸통·구형 머리·막대 팔·장난감 비율이 아닌 실제 관절과 체적을 가진 약 7등신 성인. 남녀 차이를 과장하지 않는다. 피부색·얼굴 폭·코·머리 형태는 개인의 설계 선택이며 나라나 문화권 전체를 대표한다고 주장하지 않는다.
- **상의는 예외 없이 불투명하게 상체를 가린다.** 목둘레는 닫혀 있고 긴 소매(또는 긴 소매 튜닉), 옷자락 아래의 착용 상태도 안전하다. 옷이 젖거나 움직일 때 투명해지지 않는다. 수영복, 웃통 벗은 참고 시트, 허리 천만 두른 모습, 신체를 드러낸 리그 참고도는 제작하지 않는다. 카메라를 낮춰 노출시키거나 얇은 천으로 우회하지 않는다.
- 스팀판과 모바일판 동일한 정체성. 1280×720 및 800×360 가로 화면의 작은 캐릭터에서도 얼굴, 색 덩어리, 모자·머리, 신발의 형태가 읽히도록 한다. 아주 가는 자수·장식은 확대 초상용 디테일로만 쓰며 기본 실루엣을 맡기지 않는다. 배경/초상 원화와 3D에서 선명도는 다르더라도 색과 형태가 바뀌지 않는다.
- 참조 시트는 실제 모델링용: 평평한 무늬·상표 없는 중간 회갈색 바탕, 선명한 가장자리와 중립적인 확산광. 게임 조명의 따뜻한 색조는 별도 3/4 렌더에만 적용하여 원본 색 견본을 왜곡하지 않는다.

## 2. 기본 몸체 기준 (공용, 옷을 입은 상태의 설계만)

몸 높이 H는 신발 바닥부터 머리 정수리까지의 정규화 높이다. 모자·두건의 꼭대기는 H에 포함하지 않는다. 아래 값은 콘셉트 제작 목표이지 인체의 고정 규칙이나 실제 역사 계측 자료가 아니다.

| 지점 (바닥에서 위로) | 목표 H 비율 |
|---|---:|
| 정수리 / 턱 | 1.00 / 0.857 |
| 쇄골·어깨 기준 | 0.81 / 0.80 |
| 팔꿈치 / 손목 | 0.61 / 0.48 |
| 골반 중심 / 가랑이 기준 | 0.54 / 0.48 |
| 무릎 / 발목 | 0.28 / 0.045 |
| 발바닥 | 0.00 |

- A(남성) 예시 높이 1.73 m, B(여성) 1.66 m. 양쪽 모두 약 7등신. 각자의 H로 환산한 공용 관절 지점은 비슷하게 두되, A는 중간 체격과 약간 넓은 어깨, B는 중간 체격과 자연스러운 둥근 어깨, 두 사람 모두 생활 노동을 하는 성인의 체형이다. 과장된 근육·허리·성적 체형을 만들지 않는다. 한 신체 모델에 다른 사람의 머리를 단순 얹는 방식도 지양한다.
- 정면·옆면·후면에서 정수리, 어깨, 팔꿈치, 골반, 무릎과 발바닥을 같은 수평 눈금에 맞춘다. 좌우 비대칭을 일관되게 유지: 옆면은 **인물 왼쪽**(얼굴은 화면 왼쪽), 후면에서 인물 오른쪽은 화면 오른쪽. 시트에는 자산 이름/좌우 방향을 제작자가 외부에서 표기하므로 AI가 임의 글자를 만들지 않는다.
- 발은 바닥에 닿고 무릎은 잠그지 않음. 팔은 몸통에서 약 20° 편안하게 떨어진 A형 중립 자세, 손가락은 자연스러운 간격, 손에는 아무것도 쥐지 않는다. 시트의 A형 자세와 이후 리타깃의 실제 기준 자세(T형 등)는 별개; 엔진 담당자가 실제 SkeletonProfile 기준 자세를 설정한다.
- 옷 매무새는 움직임을 상정한다. 팔꿈치·겨드랑이·골반·무릎에서 재단 여유가 있어야 하고, 바짓단/치맛단이 신발 밑으로 끌리지 않는다. 복장이 빠져 보이지 않도록 불투명 기본 속옷/내의와 외의의 겹을 설계한다. 겉옷을 들거나 본체를 숨겨 착용 오류를 흉내 내지 않는다.

## 3. A — 포르투갈, 리스본의 가상 상선 남성 선장 (SL-HERO-A)

**개인:** 34세 성인, 중간 체격, 긴 항해에 익숙한 손과 어깨. 햇빛에 익숙한 따뜻한 중간 피부톤, 짙은 갈색 눈, 완만하게 굽은 콧등, 오른쪽 눈썹 끝이 살짝 비어 보이는 자연스러운 비대칭, 턱선을 따라 짧게 정리한 수염. 짙은 밤색 물결 머리와 낮은 옆가르마. 실제 역사 인물의 초상, 특정 배우, 영화 해적의 외형을 복제하지 않는다.

**1517 상인 복장 설계.** 착용 가능한 선장 기본 세트의 하나로, 귀족 궁정복이나 후대 해군 제복이 아니다.

| 구성 | 앞·옆·뒤에서 일관되는 형태 |
|---|---|
| 안쪽 | 목이 드러나지 않게 닫은 밝은 리넨 셔츠. 목 단추/끈 여밈, 끝까지 오는 소매와 얇은 소맷부리, 가슴이나 등 노출 없음. |
| 겉옷 | 짙은 청회색 울 더블릿(doublet, 짧은 재단 겉옷). 어깨에서 팔꿈치까지 차분한 구조, 자연스러운 손목 주름; 앞 정중앙 단추/끈 여밈은 한쪽으로 갑자기 이동하지 않는다. 옆면은 허리와 골반 사이로 떨어지는 짧은 옷자락, 뒷면은 중앙 등솔기와 양측 재단 솔기. 트임이 벌어져 피부를 드러내지 않는다. |
| 하의 | 흙갈색/숯색의 호즈와 단정한 상부 바지, 불투명하다. 골반 뒤·무릎에서 자연스러운 재단, 과도한 부풀림·성적 강조 없음. |
| 머리 | 부드럽고 낮은 울 캡(짙은 갈색). 검은 챙이나 삼각모가 아닌 둥근 천 모자; 모자 앞·옆의 솔기와 헤어라인이 후면에서도 일치. 귀·얼굴에 머리카락 조각이 겹치지 않는다. |
| 신발 | 낮은 검갈색 가죽 구두, 얇고 명확한 밑창, 발등의 단순 여밈, 자연스러운 둥근 앞코. 좌우 대칭처럼 보여도 서로 다른 발에 맞는 형태. 높은 뒤축·현대 운동화 밑창·고무 부츠 금지. |
| 장신구 | 인물 왼쪽 허리에 작은 가죽 장부 주머니(어깨끈 없음), 인물 오른쪽 허리 단순 천/가죽 띠. 앞/옆/뒤 호환성을 위해 주머니 걸이와 벨트의 연결을 묘사한다. 무기, 계급장, 플라스틱 장식, 갑옷 금지. |

**제작 색 견본(sRGB, 설계용 근삿값).** NationAttire의 `portugal.merchant.m` 실제 기존 색 중 겉옷 #495A64, 하의 #51473D, 모자 #302E2C를 사용한다. 보조 셔츠 #E3D4B9, 가죽 #5C4534, 금속(작은 연결부) #A58A58, 머리 #3A2C26, 예시 피부 #B3815F. 보조·피부값은 아트 설계값이지 특정 지역 고증용 실측 염료/피부값이 아니다.

**얼굴 정체성 잠금:** 눈썹의 작은 비대칭·콧등·턱 폭·헤어라인·수염 색을 다섯 표정에서도 유지한다. 표정 때문에 나이나 코/턱 길이, 피부색이 바뀌면 다른 인물이다.

## 4. B — 스와힐리 연안, 잔지바르의 가상 여성 상인 선장 (SL-HERO-B)

**개인:** 32세 성인, 중간 체격, 선상 작업과 장부 거래에 익숙한 자세. 깊고 따뜻한 갈색 피부, 짙은 갈색 눈, 자연스러운 넓이의 콧방울과 부드럽게 선명한 광대, 약간 올라간 왼쪽 눈썹. 얼굴에 보이는 작은 주근깨와 피부결은 장식이나 얼룩처럼 과장하지 않는다. 짙은 흑갈색 머리의 낮게 땋은 뒷매듭. 현대 미인 보정, 획일적 아프리카 고정관념, 서양 얼굴의 단순 피부색 변경을 피한다.

**1517 연안 도시 상인 복장 설계.** 면·비단·금속 장신구가 교역된 역사적 상황에 근거하지만, 1517년 잔지바르 여성의 완전한 실물 복식/여성 선장 직함을 그대로 복원했다고 주장하지 않는다. 놀이를 위한 적법한 가상 재단, 상체·목둘레·등을 불투명하게 가리는 안전한 해석이다.

| 구성 | 앞·옆·뒤에서 일관되는 형태 |
|---|---|
| 안쪽 | 밝은 면/리넨풍 불투명 긴 소매 튜닉. 목둘레를 단정히 닫고 가슴·등·복부를 완전히 덮음. 어깨·팔꿈치·손목에 실제 주름. |
| 겉옷 | 청록빛 면 긴 튜닉에 부드러운 천 겹. 몸에 밀착되거나 깊이 파이지 않고 어깨에서 골반까지 자연스레 내려온다. 앞의 작은 옆여밈을 등면의 봉제와 연결; 겹의 모서리와 두께가 각각 읽히도록. |
| 하의 | 모래빛의 긴 직조 천을 허리에서 겹쳐 발목 위에 안정적으로 정리한다. 허리 매듭은 인물 오른쪽. 앞쪽 겹은 옆면과 뒤에서 같은 위치/여밈 유지. 걸을 때 다리가 보이더라도 허벅지나 허리가 드러나지 않게 불투명 속단을 둔다. 현대 기성복의 커다란 지퍼·현대 민족복의 특정 브랜드를 피한다. |
| 헤어/머리쓰개 | 낮게 땋은 뒷머리 묶음, 연한 모래색 천을 정수리·뒤로 가볍게 두르고 목 뒤에서 안정적으로 고정. 앞 얼굴과 헤어라인이 보이고 눈/뺨/입에 머리나 천이 붙지 않는다. 옆면에서 매듭 곡률, 후면에서 천 끝과 낮은 땋은 머리 위치가 일치. 머리쓰개가 수영 후드/유럽 보닛/후대 오만 궁정 의상으로 보이지 않게 한다. 구체적 접기/매듭 형식은 게임용 해석. |
| 신발 | 자연스러운 발에 맞는 소박한 가죽 샌들, 얇은 둥근 밑창과 발등 끈, 작은 금속/직조 연결부를 보이게 함. 시대에 맞는 소박한 형태; 발꿈치가 뜨거나 끈이 피부 속에 묻히지 않는 재단. 이 판은 다른 체형이므로 앞선 블록 발 전용 원본이나 후보를 옮기지 않는다. |
| 장신구 | 작은 둥근 금속 귀고리(두 개, 과도한 왕실 보석 없음), 인물 왼쪽 허리에 작은 직조 주머니. 손목은 작은 얇은 팔찌 한 개(인물 왼쪽). 시트에서 크기와 위치 일관; 옷 안으로 묻히거나 공중에 뜨지 않는다. |

**제작 색 견본(sRGB, 설계용 근삿값).** NationAttire `swahili.merchant.f`의 겉옷 #58888D, 하의 #C3B092, 머리 천 #DDD1B4. 안쪽 #D9CAAF. 보조 가죽 #6A4D36, 작은 금속 #AA8B55, 머리 #2C211D, 예시 피부 #80533B. 이 값은 인물 개인의 색 선택이며 실제 피부/염료 측정이나 국적 판정이 아니다.

**얼굴 정체성 잠금:** 눈썹 비대칭, 코와 광대 실루엣, 눈 크기·간격·머리 선·뒷매듭 유지. 표현 변화에서 회색 패치, 얼굴 윤곽 중첩, 수염이나 현대 화장, 갑작스러운 다른 피부톤이 생기지 않는다.

## 5. 납품 시트와 표정 (두 인물 공통)

| 요청할 그림 | 설계 내용 |
|---|---|
| 기본 3면 시트 | 한 장에 정면 · 왼쪽 측면 90° · 후면 180° (정투영/동일 크기/같은 의복/같은 자세). 전신 발바닥까지 자르지 않고, 얼굴·헤어·좌우 신발·주머니 확인. 모자/머리쓰개를 벗긴 **별도 완전 착의** 얼굴 보조컷도 가능. |
| 표정 시트 | 정면 같은 카메라·광원·헤어·목둘레로 중립 기준과 웃음·놀람·화남·슬픔 4개. 모두 성인, 옷 상체와 어깨가 보이는 흉상 크롭. |
| 자료 표기 | 제작자는 이미지 바깥의 설명 파일에서 이름, 관찰 방향, 색 견본, 생성 일시/도구/원본 해시를 기록한다. 이미지 안에 AI 글자/물자 번호/워터마크/상표를 생성하지 않는다. |

| 표정 | 동작 지시 (스케치 → 이후 모프 인계) |
|---|---|
| Neutral | 양 입술을 자연스럽게 닫고 눈과 눈썹 이완. 얼굴 정체성과 피부색의 기준. |
| Smile | 양 입꼬리와 광대가 조금 올라가고 눈가가 부드러워진다. 신체/헤어색 변화 없음. |
| Surprise | 눈썹 상승, 윗눈꺼풀 약간 열림, 입술만 자연스럽게 벌어짐. 큰 과장이나 공포 연출 아님. |
| Anger | 미간이 살짝 좁아지고 아래 눈꺼풀이 긴장, 입술을 가볍게 다묾. 흉터·핏자국 추가 금지. |
| Sadness | 눈썹 안쪽이 살짝 올라가고 시선/입꼬리가 낮아짐. 과한 눈물·미용 연출 없이 같은 얼굴 유지. |

표정은 정체성 변형이 아니다. 각 인물의 중립 얼굴을 기준으로 같은 얼굴의 눈·광대·입 주변만 변화시킨다. 추후 모프 대상 예시 이름은 `expr_smile`, `expr_surprise`, `expr_anger`, `expr_sadness`; 실제 블렌드셰이프/애니메이션은 아직 미제작.

## 6. 이미지 생성용 복사 프롬프트 (시트 원본은 승인·검수 이후 사용)

**A: 정면/옆/뒤**

```text
Original character-development turnaround for SEA LEDGER · 1517, fictional 34-year-old adult Portuguese merchant sailing captain from Lisbon. Historical painterly realism, approximately seven head-tall natural human anatomy, medium build, weathered warm mid-tone skin, dark brown eyes, gently curved nose bridge, subtly uneven right eyebrow tip, short trimmed beard, dark chestnut wavy side-parted hair. A modest early-16th-century dark blue-grey wool doublet over a completely closed cream linen long-sleeved shirt; charcoal-brown opaque hose/trousers, low plain wool cap, low dark-brown leather shoes with a distinct thin sole and simple closure, left-waist leather ledger pouch attached to the belt, no weapons. Muted swatches: 495A64, 51473D, 302E2C, E3D4B9, 5C4534. Fully clothed, covered torso, long sleeves or tunic. Display the SAME character full body in three equal orthographic views: front, character's left side at 90 degrees, and back at 180 degrees; same neutral relaxed A-pose, same body proportions, same ground line, eyes neutral, both feet visible, identical seam/closure/hat/hair/belt/pouch/footwear geometry in every view. Natural matte wool texture, soft slightly weathered skin, restrained deep teal/indigo shadows and warm amber highlights, neutral diffuse reference illumination and plain medium warm-grey background allowing silhouettes and materials to be inspected. 16:9 wide design sheet, no labels or text. Original fictional face, not copied from a painting or celebrity.

NEGATIVE: shirtless, bare chest, loincloth, swimwear, transparent or revealing garments, exposed torso or midriff, naked anatomy chart, exaggerated sex characteristics or muscles, glamor retouching, anachronistic tricorn, 17th-century pirate coat, modern shoes, labels, text, logo, watermark, oversized cartoon head, block/toy body, pose or wardrobe changes across views, distorted anatomy, extra limbs, floating accessories, intersecting hair or shoes.
```

**B: 정면/옆/뒤**

```text
Original character-development turnaround for SEA LEDGER · 1517, fictional 32-year-old adult Swahili coastal merchant sailing captain from Zanzibar. Historical painterly realism and plausible game adaptation inspired by early Indian Ocean textile exchange, not a documented portrait. Approximately seven head-tall natural human proportions, medium build, deep warm brown skin with subtle natural texture, dark brown eyes, distinct cheekbones and naturally asymmetric left brow, dark tightly braided low nape knot. A completely opaque muted teal long-sleeved cotton tunic with closed light inner collar, a sand-coloured wrapped long lower cloth with secured knot on her right, opaque inner underlayer, a light sand-coloured head cloth securely wrapped back leaving clear face and hairline, modest small metal earrings, left wrist plain bracelet, left waist woven purse attached to the sash, practical thin rounded leather-soled sandals with visible fitted straps. Muted swatches: 58888D, C3B092, DDD1B4, D9CAAF, 6A4D36, AA8B55. Fully clothed, covered torso, long sleeves or tunic. Display the SAME character full body in three equal orthographic views: front, character's left side at 90 degrees, back at 180 degrees; same neutral relaxed A-pose, both feet and floor visible, identical head-cloth wrap, braided knot, seam placement, sash knot, purse and sandal construction. Warm amber highlights and restrained deep teal/indigo shadows in painterly realism, matte cloth and subtle leather, neutral diffuse reference lighting on a plain medium warm-grey background. 16:9 wide design sheet, no labels or text.

NEGATIVE: shirtless, bare chest, loincloth, swimwear, transparent or revealing clothing, exposed torso or midriff, naked anatomy chart, modern makeup and glamor retouching, caricature or stereotyped ethnicity, European face recoloured, modern costume designs, later-period court costume, inappropriate ornaments, clothes changing between views, pasted face/hair overlay, grey face patches, floating cloth or sandals, distorted anatomy, oversized cartoon head, block/toy body, extra limbs, logo, labels, watermark, text.
```

**각 인물 표정 시트** (A/B 각각 승인된 자기 중립 초상을 참조로 사용. 참조 이미지가 없으면 이전 인물과 같다고 주장하지 않음.)

```text
Create a five-panel expression reference sheet for the exact same adult fictional SEA LEDGER · 1517 character in the approved identity reference: front-facing neutral, restrained genuine smile, surprised, angry, sad. Same eye colour, eye spacing, nose and cheekbone shape, jaw, complexion, hairline, hairstyle/head covering, brow asymmetry and outfit in all five panels. Same straight-on camera height, same soft neutral diffuse lighting, same head size and framing, shoulders and completely closed top visible in every panel. Fully clothed, covered torso, long sleeves or tunic. Natural believable facial muscles, expressive yet realistic, subtle painterly skin texture and maritime warm/teal palette. No text, no labels, no extra decorative or weapon props. Use only the supplied character identity; do not substitute a different face or skin colour.

NEGATIVE: shirtless, bare chest, loincloth, swimwear, exposed or translucent torso, low neckline, naked anatomy chart, modern makeup, exaggerated sexual features, different identity across panels, altered age, pasted facial patches, caricature, horror/gore, deformed eyes or mouth, logo, watermark, text.
```

파일명 인계 예시(아직 없음): `hero_a_portugal_turnaround.png`, `hero_a_portugal_expressions.png`, `hero_b_swahili_turnaround.png`, `hero_b_swahili_expressions.png`. PNG는 원본 종횡비·색을 보존하고 강제 확대/다운샘플 이미지를 원본이라고 부르지 않는다. 색 견본은 이 문서와 비교한다.

## 7. Godot 4·Blender 인계 (설계 제안만)

- 모델 담당자는 두 기본 성인 몸체를 같은 관절 비율 체계로 만들되 각 국가의 얼굴·헤어·복장이 독립 선택되도록 한다. 실제 골격, 3D 메쉬, 애니메이션, 텍스처, 리타깃은 이 브리프의 산출물이 아니다.
- 표준 관절 이름의 예: `Root` → `Hips` → `Spine` → `Chest` → `UpperChest` → `Neck` → `Head`. 양팔 `LeftShoulder` / `LeftUpperArm` / `LeftLowerArm` / `LeftHand`, 오른쪽 대응 이름. 양다리 `LeftUpperLeg` / `LeftLowerLeg` / `LeftFoot` / `LeftToes`, 오른쪽 대응 이름. 눈·턱·손가락은 별도 얼굴/손 관절. Godot 4.3 이상 설치된 `SkeletonProfileHumanoid`와 BoneMap을 실제 모델에서 대조한다. 원본 모델의 축/리타깃 기준 자세를 엔진 문서에 맞춰 실제 확인한다.
- 여밈 부위/헤어/머리쓰개/신발 좌우/벨트 장신구/안쪽옷/겉옷을 명확히 분리하는 시트. 걸을 때 발바닥이 붙고 신발이 발 관절을 따르고, 옷·머리·손이 관절과 충돌하지 않는지 나중에 실제 게임 화면에서 확인한다. 얼굴 텍스처와 헤어 텍스처는 분리하며 머리 모델이 얼굴 메쉬/표정 레이어를 덮지 않게 설계한다.
- 실제 재질의 후보 기준은 원화 색을 따르는 무광 직물/가죽의 결 및 작은 금속의 구별, 프로젝트가 지정한 2K 원본 텍스처와 모바일용 품질 단계. 이것은 렌더러·해상도·성능 설정 변경 지시가 아니다.
- S5의 완성은 **실제 항구를 걷는 남녀 주인공 영상/화면**이고, 최신 모바일 규칙에 따라 1280×720 및 800×360 화면에서 확인한다. 원화/모델 원본 보유, 시트 작성, 컴파일/기존 CI 성공만으로 착용 또는 S5 완료라고 보고하지 않는다.

## 8. 고증·기술 참고 (참조 설명만, 이미지 복제 없음)

| 자료 | 이 작업에서 참고한 범위와 한계 |
|---|---|
| [Musée du Louvre, The Golden Age of the Portuguese Renaissance](https://www.louvre.fr/en/exhibitions-and-events/exhibitions/the-golden-age-of-the-portuguese-renaissance) | 1495–1521 마누엘 시대 리스본 그림·장식·직물의 역사적 시각 맥락. 궁정/종교화의 화려한 의복을 실제 상인복이라고 주장하지 않음. |
| [The Met, Titian, Portrait of a Man, ca. 1515](https://www.metmuseum.org/art/collection/search/437825) | 동시대 유럽 인물화의 절제된 현실적 얼굴/명암. 포르투갈 선장 실물이나 특정 얼굴을 복제하는 참고가 아님. |
| [National Gallery of Art, Bartolomeo Veneto, Portrait of a Gentleman, ca. 1520](https://www.nga.gov/artworks/398-portrait-gentleman) | 1517에 근접한 유럽의 천 모자와 겹쳐 입은 셔츠/겉옷 시각 자료. 이탈리아 상류층 옷 자체는 포르투갈 상인복으로 옮기지 않는다. |
| [The Met, Historic Towns of Kilwa Kisiwani and Songo Mnara](https://www.metmuseum.org/de/perspectives/kilwa-kisiwani-songo-mnara) | 1498 전후부터 알려진 스와힐리 연안 도시/교역 직물의 역사적 맥락. 1517 잔지바르 개인의 정확한 의복 재단을 입증하지 않음. |
| [The Book of Duarte Barbosa, Cambridge University Press reprint excerpt](https://assets.cambridge.org/97811080/10412/excerpt/9781108010412_excerpt.pdf) | 16세기 초 인도양 항해 기록의 동아프리카 연안 면·비단·구슬 교역 정보. 기록자의 시점과 편견을 감안하고 파편적인 복장 기록을 완전한 복원 도안으로 쓰지 않음. |
| [The Met, Beadwork in the Arts of Africa and Beyond](https://www.metmuseum.org/es/perspectives/beadwork-in-arts-of-africa-and-beyond) | 인도양 교역을 통해 동아프리카에 유리 구슬·금속 장식이 전해진 맥락. 특정 개인의 장식 위치나 부의 수준을 확정하지 않는다. |
| [Godot 4.3, SkeletonProfileHumanoid](https://docs.godotengine.org/en/4.3/classes/class_skeletonprofilehumanoid.html), [Retargeting 3D Skeletons](https://docs.godotengine.org/en/4.3/tutorials/assets_pipeline/retargeting_3d_skeletons.html) | 관절 이름 및 리타깃 기준. 실제 설치 버전과 모델에 대한 BoneMap/리타깃 검사는 별도. |

저장소 복식 색 기준: `roblox-games/mare-essentia/src/ReplicatedStorage/Shared/NationAttire.luau` (ffa1e0abfb033198d10a399bd0af9f968c61167e). 국가별 팔레트 및 기존 고증 [결과 3]은 수정하지 않음. 인물 공통 정본: `roblox-games/mare-essentia/docs/STEAM_GODOT_EDITION.md`, `roblox-games/mare-essentia/docs/ART_EXPOSURE_RULE.md`.

## 9. 작업 범위와 출처 기록

이 문서는 ChatGPT의 텍스트 디자인/프롬프트 브리프이다. 실제 이미지와 3D 생성은 하지 않았다. 실제로 생성한 자산이 나중에 사용될 때에는 `godot-games/sea-ledger/ASSET_SOURCES.md` 릴리스 공개 기록에 원본 파일명, 사용 권리, 생성 도구/AI 여부(실제), 해시, 출처, 생성/검수 상태를 정확히 추가한다. 파일이 없는 상태로 자산 등록/사용 성공을 기록하지 않는다. 외부 참고 이미지의 픽셀이나 타 플랫폼 전용 모델은 이 파일에 포함하지 않는다.

현재 상태: **두 인물 콘셉트·회화 시트 지시안 작성, 역사적 불확실성 명시. 실제 원화·표정 이미지·리그/모션·복장 모델·Godot 착용·모바일 장면 미검증.** 기존 자동 검사·권한·라이선스·오너 출시 승인 조건은 그대로.
