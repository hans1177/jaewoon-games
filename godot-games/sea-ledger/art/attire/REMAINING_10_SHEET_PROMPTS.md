# SEA LEDGER · 1517 — 나머지 10개국 복장 원화 생성 지시서

> **PROMPT SPECIFICATIONS ONLY / 아직 원화 생성·검수·입고 전.**
> 2026-12-25 오너 재확인: 15국 × 3계층 × 남녀 = 총 90복장. #21806의 `attire_1517.csv`가 복장 설계 정본이다. 이 파일은 우선 5국(포르투갈·영국·조선·일본·명나라)과 중복하지 않고 나머지 10국 × 6복장 = 60복장(각 앞/뒤 2뷰, **총 120뷰**)의 한 나라 한 시트 프롬프트를 준비한다. 이미지 생성·업로드·승인·등록은 수행하지 않았다.
>
> 근거: `attire_1517.csv` blob `ced71ee1b4592a45b66aea52be5180ba56e5d2e8`, 최신 main `0a52cc68c0a51cd7f70da163b95afb5c8a719ab5`; Godot 정본 `STEAM_GODOT_EDITION.md`, `ART_EXPOSURE_RULE.md`. 역사적 불확실성과 노출 방지용 각색은 출력 후에도 검수 대상이며, 이 문서가 역사적 사실·완성된 자산·실착을 승인하지 않는다.

## 제작 공통

- 각 섹션의 코드블록 전체가 **독립 이미지 생성 프롬프트 1개**다. 나라별 별도 이미지 10장, 각 장 동일 인물 6명 × 정확한 전신 정면·후면 2뷰. 두 줄 × 여섯 칸(윗줄 남성, 아랫줄 여성, 왼쪽부터 서민→상인→귀족/상층, 각각 정면·후면). 사람 12명으로 보이더라도 실제 복장은 6종이다.
- 가로 **최소 2048px**, 권장 3072×1728 이상. 동일한 전신 스케일과 카메라, 맨 위 머리쓰개·아래 신발까지 여백 확보. 봉제·주름·재질을 실제 제작자가 판독 가능해야 한다. 후면은 같은 복장·색·장신구·헤어를 유지하고 진짜 후면이다.
- CSV의 `front/back/head/foot/material` 한국어 원문을 보존하고, 대표색은 각 컬러 후보의 첫 번째 값을 시트의 기본값으로 지정한다. 다른 HEX 후보는 원본 선택지 기록이며 이번 시트 안에서 무작위로 섞지 않는다. `hat=none` 또는 사료상 조건부 모자 미선택이면 모자색을 적용하지 않는다. 천·가죽·금은 등 자연적 소재는 원문 범위 안에서만 표현한다.
- `elite`는 상층의 직물·재단 고급화이지 직책·종교·계급장 자동 승인 아니다. 기록이 없는 터번·왕관·공식 휘장·대형 장신구는 만들지 않는다.
- 생성 결과는 나라당 6복장·12전신뷰, 정면/후면 일치, 노출 금지, CSV 색/머리쓰개/뒤판·발 착용 검수 후 별도 승인한다. 어떤 단계도 이 문서 작성만으로 완료 처리하지 않는다.

## 네덜란드 — Netherlands

- 원본 6행: `netherlands_commoner_m`, `netherlands_commoner_f`, `netherlands_merchant_m`, `netherlands_merchant_f`, `netherlands_elite_m`, `netherlands_elite_f`
- 고증 신뢰도: **중간** · 주의: 1520 초상 흰 리넨 머리쓰개 근거. 17C 검정+대형 러프 복제 금지. 신분별 뒷판/신발 추정.
- 염료 근사/제한: 자연 모직 회·갈색, 식물성 청색과 짙은 검정 대비; 17세기 러프·검정 규범 소급 금지
- 사료·비교 근거(원본 CSV 링크): [자료 1](https://www.rijksmuseum.nl/en/collection/object/A-Woman--ddd27578727dd8dc7f8aeccb00c1e92e) · [자료 2](https://www.metmuseum.org/art/collection/search/436986)

```text
Production costume concept sheet for SEA LEDGER · 1517: Netherlands, 1517, Amsterdam (game starting port; neutral studio background, not a city reconstruction). Create ONE landscape canvas (3072×1728 or larger preferred; at least 2048 px wide), two rows of six equally sized full-body panels, exactly 12 full-body figures representing exactly six outfits. Top row men, bottom row women; columns 1–2 commoner front/back, 3–4 merchant front/back, 5–6 elite (noble/upper-class, not an official uniform) front/back. Same seven-head approximately realistic human proportions, adult bodies with naturally varied faces and physiques, same neutral pose and camera distance, frontal orthographic and true 180-degree rear views, identical character, silhouette, garment layers, materials, hair and colors within each pair. Headwear and shoes entirely inside the frame; generous separators and margins, arms naturally slightly away from torso, fingers unobstructed. Clean light-neutral background, soft warm diffuse studio light and realistic matte woven texture, painterly historical concept-art treatment, crisp garment seam and drape information for subsequent 3D modeling. No text, letters, labels, logo, watermark, frame UI, collage overlap, extra figure, side view, duplicate limbs, clipped feet, modern clothing, fantasy armor, glamour idealization or national stereotypes. No Roblox block bodies. Every figure: fully clothed, covered torso, long sleeves or tunic; no shirtless, bare chest, loincloth; front and back, matching full-body scale. Opaque upper garments cover chest, shoulders and torso from both views. Use conservative historical reconstruction rather than inventing status markers.

Use these six exact source outfit specifications, Korean garment descriptions are authoritative:
TOP 1–2 | commoner male | netherlands_commoner_m
Front: 리넨 셔츠 위 모직 재킷, 호스·허리띠. Back: 등판 두 솔기와 옆에 내려오는 주머니 끈. Head/hair: 부드러운 낮은 캡. Footwear: 가죽구두. Material/accessories: 거친 울·리넨; 가죽띠.
Exact selected outer color #756552 (CSV alternatives #756552;#5D6464;#586B55); lower color #655749 (CSV alternatives #655749;#77716A); CSV hat category cap; selected headwear color #514B40 (CSV headwear alternatives #514B40;#736B60). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

TOP 3–4 | merchant male | netherlands_merchant_m
Front: 짙은 더블릿·짧은 가운, 작은 흰 셔츠 깃. Back: 가운의 뒤 주름과 벨트선. Head/hair: 검은 낮은 캡. Footwear: 가죽구두. Material/accessories: 촘촘한 울; 장부주머니.
Exact selected outer color #3D3A35 (CSV alternatives #3D3A35;#52575A;#5C4B42); lower color #363533 (CSV alternatives #363533;#504B43); CSV hat category cap; selected headwear color #2E2D29 (CSV headwear alternatives #2E2D29;#544B40). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

TOP 5–6 | elite male | netherlands_elite_m
Front: 짙은 벨벳 가운과 모피 안감, 흰 작은 깃. Back: 무거운 뒤 주름과 어깨선. Head/hair: 낮은 넓은 챙 캡; 17C 대형 금지. Footwear: 고급 가죽화. Material/accessories: 울·벨벳; 인장반지.
Exact selected outer color #2E2B2B (CSV alternatives #2E2B2B;#474D51;#583D43;#6B5947); lower color #29282A (CSV alternatives #29282A;#424244); CSV hat category wide; selected headwear color #292827 (CSV headwear alternatives #292827;#50443A). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 1–2 | commoner female | netherlands_commoner_f
Front: 닫힌 보디스형 키틀·긴치마·앞치마. Back: 뒤 허리주름과 앞치마 묶음. Head/hair: 흰 리넨 캡. Footwear: 낮은 가죽구두. Material/accessories: 모직·리넨; 핀.
Exact selected outer color #8B794F (CSV alternatives #8B794F;#596F77;#A18A6B); lower color #615446 (CSV alternatives #615446;#4B585F); CSV hat category bonnet; selected headwear color #E9E0CC (CSV headwear alternatives #E9E0CC;#C5BBA7). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 3–4 | merchant female | netherlands_merchant_f
Front: 짙은 가운·목가리개, 긴 소매와 대비 리넨. Back: 치마 뒤주름과 캡 뒤 천. Head/hair: 리넨 코이프·뒤 늘어진 천. Footwear: 가죽구두. Material/accessories: 좋은 울·리넨; 은핀.
Exact selected outer color #494340 (CSV alternatives #494340;#52646F;#846B54); lower color #3E3937 (CSV alternatives #3E3937;#5C5750); CSV hat category bonnet; selected headwear color #E8DEC8 (CSV headwear alternatives #E8DEC8;#3E3735). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 5–6 | elite female | netherlands_elite_f
Front: 긴 가운·닫힌 리넨 가슴가리개, 절제 모피 소매. Back: 가운의 뒤 솔기·자연 치마폭·캡 천. Head/hair: 린넨 캡·버건디식 후드 후보. Footwear: 가죽화. Material/accessories: 실크·벨벳; 목걸이 소량.
Exact selected outer color #373134 (CSV alternatives #373134;#564451;#38505B;#746451); lower color #343032 (CSV alternatives #343032;#51453A); CSV hat category bonnet; selected headwear color #E6D9C0 (CSV headwear alternatives #E6D9C0;#352F30). Use this selected palette consistently on the front/back pair; alternate swatches are reference only. Use a plain white linen cap as the conservative choice; the Burgundian-style hood is only a candidate. Do not invent a court headdress.

Historical qualification (not a visual label): 1520 초상 흰 리넨 머리쓰개 근거. 17C 검정+대형 러프 복제 금지. 신분별 뒷판/신발 추정. Dye guidance: 자연 모직 회·갈색, 식물성 청색과 짙은 검정 대비; 17세기 러프·검정 규범 소급 금지. Do not turn uncertain materials, hairstyles, headdress, social position, or footwear into a claim of direct historical evidence. No text or captions in the image itself.
```

## 프랑스 — France

- 원본 6행: `france_commoner_m`, `france_commoner_f`, `france_merchant_m`, `france_merchant_f`, `france_elite_m`, `france_elite_f`
- 고증 신뢰도: **중간-낮음** · 주의: 1525 전후 왕실 자료는 비교 근거; 상인·서민은 서유럽 공통 초기형 재구성. 가슴 노출 그대로 재현하지 않음.
- 염료 근사/제한: 자연 모직, 쪽 계열 청색과 절제된 적·갈색; 염료 배합과 신분 규정 미확인
- 사료·비교 근거(원본 CSV 링크): [자료 1](https://collections.louvre.fr/en/ark%3A/53355/cl010062746) · [자료 2](https://collections.louvre.fr/en/ark:/53355/cl010055940)

```text
Production costume concept sheet for SEA LEDGER · 1517: France, 1517, Rouen. Create ONE landscape canvas (3072×1728 or larger preferred; at least 2048 px wide), two rows of six equally sized full-body panels, exactly 12 full-body figures representing exactly six outfits. Top row men, bottom row women; columns 1–2 commoner front/back, 3–4 merchant front/back, 5–6 elite (noble/upper-class, not an official uniform) front/back. Same seven-head approximately realistic human proportions, adult bodies with naturally varied faces and physiques, same neutral pose and camera distance, frontal orthographic and true 180-degree rear views, identical character, silhouette, garment layers, materials, hair and colors within each pair. Headwear and shoes entirely inside the frame; generous separators and margins, arms naturally slightly away from torso, fingers unobstructed. Clean light-neutral background, soft warm diffuse studio light and realistic matte woven texture, painterly historical concept-art treatment, crisp garment seam and drape information for subsequent 3D modeling. No text, letters, labels, logo, watermark, frame UI, collage overlap, extra figure, side view, duplicate limbs, clipped feet, modern clothing, fantasy armor, glamour idealization or national stereotypes. No Roblox block bodies. Every figure: fully clothed, covered torso, long sleeves or tunic; no shirtless, bare chest, loincloth; front and back, matching full-body scale. Opaque upper garments cover chest, shoulders and torso from both views. Use conservative historical reconstruction rather than inventing status markers.

Use these six exact source outfit specifications, Korean garment descriptions are authoritative:
TOP 1–2 | commoner male | france_commoner_m
Front: 푸르푸앵(더블릿) 앞 여밈·호스·리넨 셔츠. Back: 짧은 재킷 등 중심선과 옆 자락. Head/hair: 부드러운 모직 캡. Footwear: 가죽구두. Material/accessories: 울·리넨; 실용띠.
Exact selected outer color #7A6553 (CSV alternatives #7A6553;#76736A;#52645F); lower color #534334 (CSV alternatives #534334;#777269); CSV hat category cap; selected headwear color #6A5D4B (CSV headwear alternatives #6A5D4B;#444846). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

TOP 3–4 | merchant male | france_merchant_m
Front: 좋은 푸르푸앵·짧은 망토·작은 깃. Back: 등판 절개와 망토 여유. Head/hair: 펠트 캡. Footwear: 가죽구두. Material/accessories: 고급 울·리넨; 주머니.
Exact selected outer color #485363 (CSV alternatives #485363;#6D454A;#61584B); lower color #373D44 (CSV alternatives #373D44;#51483C); CSV hat category cap; selected headwear color #37343A (CSV headwear alternatives #37343A;#615444). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

TOP 5–6 | elite male | france_elite_m
Front: 벨벳 푸르푸앵·긴소매·호스·단정한 어깨망토. Back: 정돈된 망토 등판과 소매 연결. Head/hair: 낮은 캡; 깃털 격식용. Footwear: 고급 가죽화. Material/accessories: 실크·벨벳; 장갑·반지.
Exact selected outer color #39496E (CSV alternatives #39496E;#843F4A;#72604A;#435A50); lower color #333842 (CSV alternatives #333842;#6C5644); CSV hat category plume; selected headwear color #34313D (CSV headwear alternatives #34313D;#6F5145). Use this selected palette consistently on the front/back pair; alternate swatches are reference only. Use a low cap; the formal plume is conditional and may be omitted.

BOTTOM 1–2 | commoner female | france_commoner_f
Front: 리넨 슈미즈 위 긴소매 키틀·긴치마·앞치마. Back: 뒤 허리 솔기·앞치마 매듭. Head/hair: 흰 천 코이프. Footwear: 가죽화. Material/accessories: 울·리넨; 핀.
Exact selected outer color #8C765F (CSV alternatives #8C765F;#657B82;#9E896C); lower color #6A533F (CSV alternatives #6A533F;#5B6464); CSV hat category bonnet; selected headwear color #E6DCC6 (CSV headwear alternatives #E6DCC6;#CBBDA6). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 3–4 | merchant female | france_merchant_f
Front: 맞춤 가운·닫힌 목가리개·긴 소매. Back: 치마 허리주름 및 숄의 등 흐름. Head/hair: 화이트 캡. Footwear: 가죽화. Material/accessories: 울·실크 소량; 은핀.
Exact selected outer color #536B74 (CSV alternatives #536B74;#7D5460;#776549); lower color #434650 (CSV alternatives #434650;#685744); CSV hat category bonnet; selected headwear color #E5D9C0 (CSV headwear alternatives #E5D9C0;#504437). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 5–6 | elite female | france_elite_f
Front: 가운의 닫힌 앞판·풍성한 소매·이른 후드. Back: 뒤 중심 솔기와 치마폭·후드 베일. Head/hair: 이른 프랑스 후드 후보. Footwear: 가죽화. Material/accessories: 실크·브로케이드; 진주.
Exact selected outer color #6B445E (CSV alternatives #6B445E;#884A46;#436C75;#C19A66); lower color #55364C (CSV alternatives #55364C;#72604F); CSV hat category bonnet; selected headwear color #E8D8B8 (CSV headwear alternatives #E8D8B8;#654451). Use this selected palette consistently on the front/back pair; alternate swatches are reference only. Use a modest early linen hood/coif silhouette as a reconstruction candidate, not a later court headdress.

Historical qualification (not a visual label): 1525 전후 왕실 자료는 비교 근거; 상인·서민은 서유럽 공통 초기형 재구성. 가슴 노출 그대로 재현하지 않음. Dye guidance: 자연 모직, 쪽 계열 청색과 절제된 적·갈색; 염료 배합과 신분 규정 미확인. Do not turn uncertain materials, hairstyles, headdress, social position, or footwear into a claim of direct historical evidence. No text or captions in the image itself.
```

## 에스파냐 — Spain

- 원본 6행: `spain_commoner_m`, `spain_commoner_f`, `spain_merchant_m`, `spain_merchant_f`, `spain_elite_m`, `spain_elite_f`
- 고증 신뢰도: **중간-낮음** · 주의: 이베리아 공유형. 초기 베르두가도 세부는 미검증; 1620 골리야/1656 과르다인판테 금지.
- 염료 근사/제한: 짙은 검정/갈색·흰 리넨; 후기 아메리카 코치닐 색을 1517 기본값에 소급하지 않음
- 사료·비교 근거(원본 CSV 링크): [자료 1](https://boletin.museodelprado.es/index.php/bmp/es/article/download/1542/1542/1542#page=2) · [자료 2](https://www.metmuseum.org/art/collection/search/229417)

```text
Production costume concept sheet for SEA LEDGER · 1517: Spain, 1517, Seville. Create ONE landscape canvas (3072×1728 or larger preferred; at least 2048 px wide), two rows of six equally sized full-body panels, exactly 12 full-body figures representing exactly six outfits. Top row men, bottom row women; columns 1–2 commoner front/back, 3–4 merchant front/back, 5–6 elite (noble/upper-class, not an official uniform) front/back. Same seven-head approximately realistic human proportions, adult bodies with naturally varied faces and physiques, same neutral pose and camera distance, frontal orthographic and true 180-degree rear views, identical character, silhouette, garment layers, materials, hair and colors within each pair. Headwear and shoes entirely inside the frame; generous separators and margins, arms naturally slightly away from torso, fingers unobstructed. Clean light-neutral background, soft warm diffuse studio light and realistic matte woven texture, painterly historical concept-art treatment, crisp garment seam and drape information for subsequent 3D modeling. No text, letters, labels, logo, watermark, frame UI, collage overlap, extra figure, side view, duplicate limbs, clipped feet, modern clothing, fantasy armor, glamour idealization or national stereotypes. No Roblox block bodies. Every figure: fully clothed, covered torso, long sleeves or tunic; no shirtless, bare chest, loincloth; front and back, matching full-body scale. Opaque upper garments cover chest, shoulders and torso from both views. Use conservative historical reconstruction rather than inventing status markers.

Use these six exact source outfit specifications, Korean garment descriptions are authoritative:
TOP 1–2 | commoner male | spain_commoner_m
Front: 후본·리넨 셔츠·호스, 짧은 카파. Back: 등 솔기와 카파 끝. Head/hair: 낮은 펠트 캡. Footwear: 낮은 가죽구두. Material/accessories: 울·리넨; 띠.
Exact selected outer color #78624C (CSV alternatives #78624C;#777368;#605C4E); lower color #534638 (CSV alternatives #534638;#696354); CSV hat category cap; selected headwear color #5A4D3D (CSV headwear alternatives #5A4D3D;#48443D). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

TOP 3–4 | merchant male | spain_merchant_m
Front: 짙은 후본·카파·작은 깃, 호스. Back: 카파 뒤 등 절개와 허리 주머니. Head/hair: 낮은 펠트 캡. Footwear: 가죽구두. Material/accessories: 좋은 울; 반지.
Exact selected outer color #3D3431 (CSV alternatives #3D3431;#5D4C3C;#60464D); lower color #302F2D (CSV alternatives #302F2D;#554538); CSV hat category cap; selected headwear color #292725 (CSV headwear alternatives #292725;#554034). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

TOP 5–6 | elite male | spain_elite_m
Front: 각진 후본·격식 카파·호스, 작은 깃. Back: 카파 뒤 주름, 절제된 어깨선. Head/hair: 낮은 캡; 깃털 격식용. Footwear: 고급 가죽화. Material/accessories: 벨벳·실크; 인장반지.
Exact selected outer color #27262A (CSV alternatives #27262A;#563738;#6F4E3F;#4C5661); lower color #27262A (CSV alternatives #27262A;#44352E); CSV hat category plume; selected headwear color #282729 (CSV headwear alternatives #282729;#6C5036). Use this selected palette consistently on the front/back pair; alternate swatches are reference only. Use a low cap; the formal plume is conditional and may be omitted.

BOTTOM 1–2 | commoner female | spain_commoner_f
Front: 긴소매 키틀·치마·가슴까지 덮은 만토. Back: 만토 뒤 주름과 치마 중심. Head/hair: 흰 리넨 두건. Footwear: 가죽화. Material/accessories: 울·리넨; 핀.
Exact selected outer color #8C775E (CSV alternatives #8C775E;#93846D;#5B6C73); lower color #675340 (CSV alternatives #675340;#51585A); CSV hat category bonnet; selected headwear color #E6DBBA (CSV headwear alternatives #E6DBBA;#C5B598). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 3–4 | merchant female | spain_merchant_f
Front: 긴 가운·단정한 목가리개·베일. Back: 가운 뒤 주름, 만토 어깨선. Head/hair: 리넨 토카. Footwear: 낮은 가죽화. Material/accessories: 고급 울·리넨; 작은 금 장식.
Exact selected outer color #403537 (CSV alternatives #403537;#74514A;#536471); lower color #352F31 (CSV alternatives #352F31;#665044); CSV hat category bonnet; selected headwear color #DBCBAE (CSV headwear alternatives #DBCBAE;#45342C). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 5–6 | elite female | spain_elite_f
Front: 가운 긴 소매·닫힌 보디스·완만한 치마. Back: 뒤판·보강된 치마폭, 베일 끝. Head/hair: 이른 토카·베일. Footwear: 가죽화. Material/accessories: 실크·벨벳; 금·진주 소량.
Exact selected outer color #2B282D (CSV alternatives #2B282D;#6F3945;#3D536B;#A58252); lower color #30262D (CSV alternatives #30262D;#624335); CSV hat category bonnet; selected headwear color #E0CAA4 (CSV headwear alternatives #E0CAA4;#352D2E). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

Historical qualification (not a visual label): 이베리아 공유형. 초기 베르두가도 세부는 미검증; 1620 골리야/1656 과르다인판테 금지. Dye guidance: 짙은 검정/갈색·흰 리넨; 후기 아메리카 코치닐 색을 1517 기본값에 소급하지 않음. Do not turn uncertain materials, hairstyles, headdress, social position, or footwear into a claim of direct historical evidence. No text or captions in the image itself.
```

## 베네치아 — Venice

- 원본 6행: `venice_commoner_m`, `venice_commoner_f`, `venice_merchant_m`, `venice_merchant_f`, `venice_elite_m`, `venice_elite_f`
- 고증 신뢰도: **중간** · 주의: Bellini 이전 1516 검은 베레타·도시복 근거. 1525 상원 적색/표식은 실제 직위만, 일반 엘리트 금지.
- 염료 근사/제한: 울과 실크의 갈·테라코타·올리브 대비; 특정 직위 적색은 권한 확인 후
- 사료·비교 근거(원본 CSV 링크): [자료 1](https://www.nga.gov/artworks/395-portrait-venetian-gentleman) · [자료 2](https://www.metmuseum.org/art/collection/search/435860)

```text
Production costume concept sheet for SEA LEDGER · 1517: Venice, 1517, Venice. Create ONE landscape canvas (3072×1728 or larger preferred; at least 2048 px wide), two rows of six equally sized full-body panels, exactly 12 full-body figures representing exactly six outfits. Top row men, bottom row women; columns 1–2 commoner front/back, 3–4 merchant front/back, 5–6 elite (noble/upper-class, not an official uniform) front/back. Same seven-head approximately realistic human proportions, adult bodies with naturally varied faces and physiques, same neutral pose and camera distance, frontal orthographic and true 180-degree rear views, identical character, silhouette, garment layers, materials, hair and colors within each pair. Headwear and shoes entirely inside the frame; generous separators and margins, arms naturally slightly away from torso, fingers unobstructed. Clean light-neutral background, soft warm diffuse studio light and realistic matte woven texture, painterly historical concept-art treatment, crisp garment seam and drape information for subsequent 3D modeling. No text, letters, labels, logo, watermark, frame UI, collage overlap, extra figure, side view, duplicate limbs, clipped feet, modern clothing, fantasy armor, glamour idealization or national stereotypes. No Roblox block bodies. Every figure: fully clothed, covered torso, long sleeves or tunic; no shirtless, bare chest, loincloth; front and back, matching full-body scale. Opaque upper garments cover chest, shoulders and torso from both views. Use conservative historical reconstruction rather than inventing status markers.

Use these six exact source outfit specifications, Korean garment descriptions are authoritative:
TOP 1–2 | commoner male | venice_commoner_m
Front: 주보네·파르세토형 앞여밈·호스. Back: 짧은 등판 솔기와 띠 연결. Head/hair: 낮은 베레타. Footwear: 가죽화. Material/accessories: 모직·리넨; 띠.
Exact selected outer color #886A53 (CSV alternatives #886A53;#9A604A;#717A58); lower color #64503B (CSV alternatives #64503B;#576047); CSV hat category cap; selected headwear color #6D5341 (CSV headwear alternatives #6D5341;#434735). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

TOP 3–4 | merchant male | venice_merchant_m
Front: 주보네 위 무릎 아래 도시 가운, 작은 목깃. Back: 가운 뒤 세로주름과 어깨선. Head/hair: 낮은 검은 베레타. Footwear: 가죽구두. Material/accessories: 좋은 울; 지갑·반지.
Exact selected outer color #403A34 (CSV alternatives #403A34;#574C47;#6A5950); lower color #3B3630 (CSV alternatives #3B3630;#4E4941); CSV hat category cap; selected headwear color #2F2C29 (CSV headwear alternatives #2F2C29;#5B4D40). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

TOP 5–6 | elite male | venice_elite_m
Front: 길고 닫힌 도시 로브와 긴 소매; 관복은 직위 확인 후. Back: 긴 등 주름, 망토·로브의 자연 낙하. Head/hair: 검은 베레타. Footwear: 고급 가죽화. Material/accessories: 벨벳·실크; 인장반지.
Exact selected outer color #393233 (CSV alternatives #393233;#794044;#5B5264;#95713E); lower color #362D31 (CSV alternatives #362D31;#594B3D); CSV hat category cap; selected headwear color #26262B (CSV headwear alternatives #26262B;#514637). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 1–2 | commoner female | venice_commoner_f
Front: 카미차를 덮는 긴 소매 키틀·긴치마. Back: 앞치마 뒤매듭·치마 주름. Head/hair: 리넨 두건. Footwear: 가죽화. Material/accessories: 모직·리넨; 핀.
Exact selected outer color #9D8061 (CSV alternatives #9D8061;#758161;#B08B61); lower color #765548 (CSV alternatives #765548;#66634B); CSV hat category bonnet; selected headwear color #E5D6B7 (CSV headwear alternatives #E5D6B7;#C6B59A). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 3–4 | merchant female | venice_merchant_f
Front: 가슴 덮은 카미차·긴소매 맞춤 가운. Back: 가운 뒤판 및 자연 치마주름. Head/hair: 베일·머리천. Footwear: 가죽화. Material/accessories: 실크·울; 진주 소량.
Exact selected outer color #66706B (CSV alternatives #66706B;#824D48;#9A7852); lower color #4C4E47 (CSV alternatives #4C4E47;#6D5140); CSV hat category bonnet; selected headwear color #E2CEAC (CSV headwear alternatives #E2CEAC;#514134). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 5–6 | elite female | venice_elite_f
Front: 긴 소매 가운·닫힌 카미차·넓은 치마. Back: 풍성한 뒤 주름과 머리망. Head/hair: 머리망·낮은 땋음(모자 없음). Footwear: 가죽화; 높이는 자료 검수. Material/accessories: 브로케이드·실크; 진주.
Exact selected outer color #9E5E4B (CSV alternatives #9E5E4B;#4F6972;#79576F;#B69558); lower color #754940 (CSV alternatives #754940;#61504F); CSV hat category none; NO HAT: do not use hat colors (CSV headwear alternatives #E0CAA2;#6F493A). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

Historical qualification (not a visual label): Bellini 이전 1516 검은 베레타·도시복 근거. 1525 상원 적색/표식은 실제 직위만, 일반 엘리트 금지. Dye guidance: 울과 실크의 갈·테라코타·올리브 대비; 특정 직위 적색은 권한 확인 후. Do not turn uncertain materials, hairstyles, headdress, social position, or footwear into a claim of direct historical evidence. No text or captions in the image itself.
```

## 스웨덴 — Sweden

- 원본 6행: `sweden_commoner_m`, `sweden_commoner_f`, `sweden_merchant_m`, `sweden_merchant_f`, `sweden_elite_m`, `sweden_elite_f`
- 고증 신뢰도: **중간-낮음** · 주의: 1517 칼마르 연합기; 1567/1628 자료는 소재 비교만. 현대 국민 민속복·뿔투구 금지. 모피는 계절 검수 후.
- 염료 근사/제한: 자연 양모 회·갈색, 제한된 식물성 청·적색; 근거 없는 현대 국민복 색 조합 금지
- 사료·비교 근거(원본 CSV 링크): [자료 1](https://www.vasamuseet.se/utforska/forskning/draktforskning) · [자료 2](https://www.churchofsweden.org/uppsaladomkyrka/the-treasury)

```text
Production costume concept sheet for SEA LEDGER · 1517: Sweden, 1517, Gothenburg (game port label only; no claim that the later city existed in 1517). Create ONE landscape canvas (3072×1728 or larger preferred; at least 2048 px wide), two rows of six equally sized full-body panels, exactly 12 full-body figures representing exactly six outfits. Top row men, bottom row women; columns 1–2 commoner front/back, 3–4 merchant front/back, 5–6 elite (noble/upper-class, not an official uniform) front/back. Same seven-head approximately realistic human proportions, adult bodies with naturally varied faces and physiques, same neutral pose and camera distance, frontal orthographic and true 180-degree rear views, identical character, silhouette, garment layers, materials, hair and colors within each pair. Headwear and shoes entirely inside the frame; generous separators and margins, arms naturally slightly away from torso, fingers unobstructed. Clean light-neutral background, soft warm diffuse studio light and realistic matte woven texture, painterly historical concept-art treatment, crisp garment seam and drape information for subsequent 3D modeling. No text, letters, labels, logo, watermark, frame UI, collage overlap, extra figure, side view, duplicate limbs, clipped feet, modern clothing, fantasy armor, glamour idealization or national stereotypes. No Roblox block bodies. Every figure: fully clothed, covered torso, long sleeves or tunic; no shirtless, bare chest, loincloth; front and back, matching full-body scale. Opaque upper garments cover chest, shoulders and torso from both views. Use conservative historical reconstruction rather than inventing status markers.

Use these six exact source outfit specifications, Korean garment descriptions are authoritative:
TOP 1–2 | commoner male | sweden_commoner_m
Front: 긴소매 모직 재킷·리넨 셔츠·호스. Back: 겹옷 등 솔기와 보온 자락. Head/hair: 낮은 울 캡. Footwear: 가죽구두. Material/accessories: 울·리넨; 가죽띠.
Exact selected outer color #756B59 (CSV alternatives #756B59;#77756B;#52647B); lower color #554C40 (CSV alternatives #554C40;#686B66); CSV hat category cap; selected headwear color #6E5E4F (CSV headwear alternatives #6E5E4F;#4C5658). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

TOP 3–4 | merchant male | sweden_merchant_m
Front: 모직 더블릿·짧은 보온 망토·작은 깃. Back: 망토 등판과 벨트 연결. Head/hair: 낮은 울 캡. Footwear: 가죽화. Material/accessories: 좋은 울; 주머니·은장식.
Exact selected outer color #4A5563 (CSV alternatives #4A5563;#655747;#72504E); lower color #3E4751 (CSV alternatives #3E4751;#554B3C); CSV hat category cap; selected headwear color #413F3B (CSV headwear alternatives #413F3B;#6C604D). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

TOP 5–6 | elite male | sweden_elite_m
Front: 고급 울·벨벳 더블릿/망토·호스. Back: 망토 뒤 주름 및 보온 안감. Head/hair: 낮은 캡; 격식 깃털 선택. Footwear: 고급 가죽화. Material/accessories: 실크·울; 반지·장갑.
Exact selected outer color #394A62 (CSV alternatives #394A62;#723F42;#4A594D;#846B44); lower color #343D46 (CSV alternatives #343D46;#524737); CSV hat category plume; selected headwear color #33343A (CSV headwear alternatives #33343A;#5E5142). Use this selected palette consistently on the front/back pair; alternate swatches are reference only. Use a low cap. The CSV 'plume' is a conditional formal option; do not add a plume without occasion evidence.

BOTTOM 1–2 | commoner female | sweden_commoner_f
Front: 긴소매 상의·긴 모직치마·앞치마. Back: 뒤 주름과 앞치마 매듭. Head/hair: 흰 리넨 코이프. Footwear: 가죽화. Material/accessories: 울·리넨; 핀.
Exact selected outer color #97836A (CSV alternatives #97836A;#757D6C;#8C665B); lower color #675747 (CSV alternatives #675747;#67716A); CSV hat category bonnet; selected headwear color #E7DECA (CSV headwear alternatives #E7DECA;#C7BCA8). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 3–4 | merchant female | sweden_merchant_f
Front: 가운·닫힌 리넨 목가리개·앞치마. Back: 치마 뒤 솔기·코이프 뒤끈. Head/hair: 리넨 캡. Footwear: 가죽화. Material/accessories: 좋은 울·리넨; 브로치.
Exact selected outer color #5D6D71 (CSV alternatives #5D6D71;#795650;#8C7C61); lower color #4D5657 (CSV alternatives #4D5657;#68564A); CSV hat category bonnet; selected headwear color #E5DAC2 (CSV headwear alternatives #E5DAC2;#524D47). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 5–6 | elite female | sweden_elite_f
Front: 긴소매 고급 가운·목가리개·긴치마. Back: 뒤 가운 솔기와 모자천. Head/hair: 리넨 후드(장식 제한). Footwear: 가죽화. Material/accessories: 좋은 울·실크; 은핀.
Exact selected outer color #526476 (CSV alternatives #526476;#7D484D;#72644C;#A78B63); lower color #495260 (CSV alternatives #495260;#654347); CSV hat category bonnet; selected headwear color #E5D3B2 (CSV headwear alternatives #E5D3B2;#675549). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

Historical qualification (not a visual label): 1517 칼마르 연합기; 1567/1628 자료는 소재 비교만. 현대 국민 민속복·뿔투구 금지. 모피는 계절 검수 후. Dye guidance: 자연 양모 회·갈색, 제한된 식물성 청·적색; 근거 없는 현대 국민복 색 조합 금지. Do not turn uncertain materials, hairstyles, headdress, social position, or footwear into a claim of direct historical evidence. No text or captions in the image itself.
```

## 덴마크 — Denmark

- 원본 6행: `denmark_commoner_m`, `denmark_commoner_f`, `denmark_merchant_m`, `denmark_merchant_f`, `denmark_elite_m`, `denmark_elite_f`
- 고증 신뢰도: **중간-낮음** · 주의: 초기 북유럽 공유 실용복. 1536~1660 귀족복 자료는 후대 비교로, 1585 스페인 궁정형을 1517에 소급하지 않음.
- 염료 근사/제한: 보온 모직 자연색과 짙은 청/갈색; 금사는 상층 선택, 1585 이후 형태는 소급 금지
- 사료·비교 근거(원본 CSV 링크): [자료 1](https://natmus.dk/historisk-viden/danmark/renaessance-1536-1660/adelsliv-i-renaessancen/den-gode-stil-kunst-og-mode/) · [자료 2](https://www.vasamuseet.se/utforska/forskning/draktforskning)

```text
Production costume concept sheet for SEA LEDGER · 1517: Denmark, 1517, Copenhagen. Create ONE landscape canvas (3072×1728 or larger preferred; at least 2048 px wide), two rows of six equally sized full-body panels, exactly 12 full-body figures representing exactly six outfits. Top row men, bottom row women; columns 1–2 commoner front/back, 3–4 merchant front/back, 5–6 elite (noble/upper-class, not an official uniform) front/back. Same seven-head approximately realistic human proportions, adult bodies with naturally varied faces and physiques, same neutral pose and camera distance, frontal orthographic and true 180-degree rear views, identical character, silhouette, garment layers, materials, hair and colors within each pair. Headwear and shoes entirely inside the frame; generous separators and margins, arms naturally slightly away from torso, fingers unobstructed. Clean light-neutral background, soft warm diffuse studio light and realistic matte woven texture, painterly historical concept-art treatment, crisp garment seam and drape information for subsequent 3D modeling. No text, letters, labels, logo, watermark, frame UI, collage overlap, extra figure, side view, duplicate limbs, clipped feet, modern clothing, fantasy armor, glamour idealization or national stereotypes. No Roblox block bodies. Every figure: fully clothed, covered torso, long sleeves or tunic; no shirtless, bare chest, loincloth; front and back, matching full-body scale. Opaque upper garments cover chest, shoulders and torso from both views. Use conservative historical reconstruction rather than inventing status markers.

Use these six exact source outfit specifications, Korean garment descriptions are authoritative:
TOP 1–2 | commoner male | denmark_commoner_m
Front: 울 저킨·닫힌 셔츠·호스. Back: 등판 솔기·짧은 저킨 자락. Head/hair: 낮은 양모 캡. Footwear: 가죽구두. Material/accessories: 울·리넨; 띠.
Exact selected outer color #7F6E57 (CSV alternatives #7F6E57;#777775;#586B77); lower color #5B5143 (CSV alternatives #5B5143;#636866); CSV hat category cap; selected headwear color #696254 (CSV headwear alternatives #696254;#45545B). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

TOP 3–4 | merchant male | denmark_merchant_m
Front: 고급 모직 더블릿·짧은 망토·작은 흰 깃. Back: 뒤 절개와 망토 흐름. Head/hair: 낮은 캡. Footwear: 가죽구두. Material/accessories: 울·리넨; 지갑.
Exact selected outer color #414749 (CSV alternatives #414749;#655A50;#4F6173); lower color #373B3B (CSV alternatives #373B3B;#50483D); CSV hat category cap; selected headwear color #302F2F (CSV headwear alternatives #302F2F;#5D5244). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

TOP 5–6 | elite male | denmark_elite_m
Front: 벨벳 더블릿·호스·보온 망토. Back: 등판 주름 및 소매솔기. Head/hair: 낮은 캡; 깃털 격식용. Footwear: 고급 가죽구두. Material/accessories: 실크·울; 금사슬 소량.
Exact selected outer color #302D2F (CSV alternatives #302D2F;#674147;#526375;#8D7148); lower color #2C2C30 (CSV alternatives #2C2C30;#51443B); CSV hat category plume; selected headwear color #292929 (CSV headwear alternatives #292929;#685638). Use this selected palette consistently on the front/back pair; alternate swatches are reference only. Use a low cap; the formal plume is a conditional option, not a compulsory rank symbol.

BOTTOM 1–2 | commoner female | denmark_commoner_f
Front: 긴소매 키틀·긴치마·리넨 앞치마. Back: 뒤 주름 및 앞치마 매듭. Head/hair: 리넨 코이프. Footwear: 가죽화. Material/accessories: 울·리넨; 핀.
Exact selected outer color #947F65 (CSV alternatives #947F65;#747B70;#9B7063); lower color #6B5745 (CSV alternatives #6B5745;#637373); CSV hat category bonnet; selected headwear color #E8DECB (CSV headwear alternatives #E8DECB;#CBBBA6). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 3–4 | merchant female | denmark_merchant_f
Front: 긴 모직 가운·닫힌 리넨 목가리개. Back: 뒤 솔기·코이프 끈. Head/hair: 흰 리넨 캡. Footwear: 가죽화. Material/accessories: 좋은 울; 작은 은장식.
Exact selected outer color #58656D (CSV alternatives #58656D;#704B51;#87735A); lower color #44494D (CSV alternatives #44494D;#695243); CSV hat category bonnet; selected headwear color #E1D5BE (CSV headwear alternatives #E1D5BE;#4F403A). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 5–6 | elite female | denmark_elite_f
Front: 고급 가운·닫힌 보디스·긴 소매. Back: 자연 치마폭과 후드 천. Head/hair: 리넨 후드. Footwear: 낮은 가죽화. Material/accessories: 울·실크; 작은 금장식.
Exact selected outer color #4A3C45 (CSV alternatives #4A3C45;#75484D;#53697C;#B09065); lower color #3D303A (CSV alternatives #3D303A;#684D43); CSV hat category bonnet; selected headwear color #E5D1AE (CSV headwear alternatives #E5D1AE;#473A35). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

Historical qualification (not a visual label): 초기 북유럽 공유 실용복. 1536~1660 귀족복 자료는 후대 비교로, 1585 스페인 궁정형을 1517에 소급하지 않음. Dye guidance: 보온 모직 자연색과 짙은 청/갈색; 금사는 상층 선택, 1585 이후 형태는 소급 금지. Do not turn uncertain materials, hairstyles, headdress, social position, or footwear into a claim of direct historical evidence. No text or captions in the image itself.
```

## 오스만 — Ottoman

- 원본 6행: `ottoman_commoner_m`, `ottoman_commoner_f`, `ottoman_merchant_m`, `ottoman_merchant_f`, `ottoman_elite_m`, `ottoman_elite_f`
- 고증 신뢰도: **중간** · 주의: 16C 카프탄/비단 근거. 1657 Rålamb은 후대 비교. 공동체·종교·직위 미확인 터번/표식 금지, 현대 페즈 금지.
- 염료 근사/제한: 면·울 자연색, 비단 진홍·청·황토 계열의 근사; 실제 염료/직위 규정은 자료 검수
- 사료·비교 근거(원본 CSV 링크): [자료 1](https://www.metmuseum.org/art/collection/search/451095) · [자료 2](https://www.metmuseum.org/fr/essays/silks-from-ottoman-turkey) · [자료 3](https://www.loc.gov/resource/gdcwdl.wdl_17190/?sp=1&st=grid)

```text
Production costume concept sheet for SEA LEDGER · 1517: Ottoman, 1517, Istanbul. Create ONE landscape canvas (3072×1728 or larger preferred; at least 2048 px wide), two rows of six equally sized full-body panels, exactly 12 full-body figures representing exactly six outfits. Top row men, bottom row women; columns 1–2 commoner front/back, 3–4 merchant front/back, 5–6 elite (noble/upper-class, not an official uniform) front/back. Same seven-head approximately realistic human proportions, adult bodies with naturally varied faces and physiques, same neutral pose and camera distance, frontal orthographic and true 180-degree rear views, identical character, silhouette, garment layers, materials, hair and colors within each pair. Headwear and shoes entirely inside the frame; generous separators and margins, arms naturally slightly away from torso, fingers unobstructed. Clean light-neutral background, soft warm diffuse studio light and realistic matte woven texture, painterly historical concept-art treatment, crisp garment seam and drape information for subsequent 3D modeling. No text, letters, labels, logo, watermark, frame UI, collage overlap, extra figure, side view, duplicate limbs, clipped feet, modern clothing, fantasy armor, glamour idealization or national stereotypes. No Roblox block bodies. Every figure: fully clothed, covered torso, long sleeves or tunic; no shirtless, bare chest, loincloth; front and back, matching full-body scale. Opaque upper garments cover chest, shoulders and torso from both views. Use conservative historical reconstruction rather than inventing status markers.

Use these six exact source outfit specifications, Korean garment descriptions are authoritative:
TOP 1–2 | commoner male | ottoman_commoner_m
Front: 긴소매 튜닉·짧은 겉옷, 넓은 샬바르와 띠. Back: 등판의 길고 단순한 재단. Head/hair: 작은 천모; 공동체별. Footwear: 가죽 슬립온. Material/accessories: 면·울; 실용 띠.
Exact selected outer color #AD997A (CSV alternatives #AD997A;#667D82;#9A6953); lower color #70583E (CSV alternatives #70583E;#5E6768); CSV hat category cap; selected headwear color #D8C9AC (CSV headwear alternatives #D8C9AC;#B69F7B). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

TOP 3–4 | merchant male | ottoman_merchant_m
Front: 긴 카프탄·좁은 목·넓은 띠, 샬바르. Back: 긴 뒤판·옆트임과 자연 주름. Head/hair: 공동체 확인된 터번; 아니면 천모. Footwear: 가죽화. Material/accessories: 고급 면·울; 반지.
Exact selected outer color #963F43 (CSV alternatives #963F43;#3F6679;#A48045;#4D745B); lower color #514B41 (CSV alternatives #514B41;#594B5B); CSV hat category turban; selected headwear color #E8DCC2 (CSV headwear alternatives #E8DCC2;#B6A481). Use this selected palette consistently on the front/back pair; alternate swatches are reference only. Community unconfirmed: use the CSV's small plain cloth-cap fallback instead of a turban. No religion/rank-specific insignia.

TOP 5–6 | elite male | ottoman_elite_m
Front: 긴 카프탄과 겹옷·샬바르, 제한된 직물 무늬. Back: 길고 넓은 등판과 옆트임. Head/hair: 공동체/직위 검증된 터번. Footwear: 부드러운 가죽화. Material/accessories: 실크·직금; 직위 표식 보류.
Exact selected outer color #9A383B (CSV alternatives #9A383B;#335B72;#547B60;#C29C4F); lower color #47393A (CSV alternatives #47393A;#5B5C48); CSV hat category turban; selected headwear color #EFE3D0 (CSV headwear alternatives #EFE3D0;#E0C69B). Use this selected palette consistently on the front/back pair; alternate swatches are reference only. Community and office unconfirmed: keep a modest cloth-cap candidate rather than a rank- or faith-specific turban. No official insignia or modern fez.

BOTTOM 1–2 | commoner female | ottoman_commoner_f
Front: 상체를 덮은 엔타리형 긴소매 로브·넓은 바지. Back: 긴 뒤판과 머리천의 흐름. Head/hair: 머릿수건, 얼굴 가림 강제 없음. Footwear: 가죽 슬립온. Material/accessories: 면·울; 작은 장식.
Exact selected outer color #9A7765 (CSV alternatives #9A7765;#6F9390;#C3A47F); lower color #755B55 (CSV alternatives #755B55;#657571); CSV hat category bonnet; selected headwear color #E6D9C0 (CSV headwear alternatives #E6D9C0;#B7A185). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 3–4 | merchant female | ottoman_merchant_f
Front: 닫힌 긴소매 엔타리·외출 페라제 후보. Back: 로브 뒤판의 자연 주름·머리천. Head/hair: 천 스카프/베일. Footwear: 슬립온. Material/accessories: 면·실크; 팔찌.
Exact selected outer color #A45657 (CSV alternatives #A45657;#527A80;#B29352); lower color #73544D (CSV alternatives #73544D;#576E6F); CSV hat category bonnet; selected headwear color #E6D5B3 (CSV headwear alternatives #E6D5B3;#9E6A59). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 5–6 | elite female | ottoman_elite_f
Front: 긴소매 로브와 넓은 겉옷, 가슴 닫힘. Back: 긴 등판·베일 뒤 천. Head/hair: 머릿천·절제된 장식. Footwear: 가죽 슬립온. Material/accessories: 실크·직금; 금 장식.
Exact selected outer color #B45359 (CSV alternatives #B45359;#557D84;#81608A;#C7A45F); lower color #6E3E52 (CSV alternatives #6E3E52;#646C75); CSV hat category bonnet; selected headwear color #E8DCC5 (CSV headwear alternatives #E8DCC5;#A57658). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

Historical qualification (not a visual label): 16C 카프탄/비단 근거. 1657 Rålamb은 후대 비교. 공동체·종교·직위 미확인 터번/표식 금지, 현대 페즈 금지. Dye guidance: 면·울 자연색, 비단 진홍·청·황토 계열의 근사; 실제 염료/직위 규정은 자료 검수. Do not turn uncertain materials, hairstyles, headdress, social position, or footwear into a claim of direct historical evidence. No text or captions in the image itself.
```

## 스와힐리 — Swahili Coast

- 원본 6행: `swahili_commoner_m`, `swahili_commoner_f`, `swahili_merchant_m`, `swahili_merchant_f`, `swahili_elite_m`, `swahili_elite_f`
- 고증 신뢰도: **낮음(봉제/신발)** · 주의: Barbosa 1510년대 두름천·장신구 기록. 실제 기록의 맨상체 대신 긴소매 상의/튜닉을 추가한 게임용 불투명 각색. 터번·코피아 형상은 공동체별 미검증. 현대 칸가·오만 제복 금지.
- 염료 근사/제한: 밝은 면포·청·황토색 및 좋은 직물의 다색; 염료·봉제법은 미확인, 현대 칸가 문양 금지
- 사료·비교 근거(원본 CSV 링크): [자료 1](https://www.gutenberg.org/files/38253/38253-h/38253-h.htm) · [자료 2](https://www.tandfonline.com/doi/full/10.1080/0067270X.2024.2412942)

```text
Production costume concept sheet for SEA LEDGER · 1517: Swahili Coast, 1517, Zanzibar. Create ONE landscape canvas (3072×1728 or larger preferred; at least 2048 px wide), two rows of six equally sized full-body panels, exactly 12 full-body figures representing exactly six outfits. Top row men, bottom row women; columns 1–2 commoner front/back, 3–4 merchant front/back, 5–6 elite (noble/upper-class, not an official uniform) front/back. Same seven-head approximately realistic human proportions, adult bodies with naturally varied faces and physiques, same neutral pose and camera distance, frontal orthographic and true 180-degree rear views, identical character, silhouette, garment layers, materials, hair and colors within each pair. Headwear and shoes entirely inside the frame; generous separators and margins, arms naturally slightly away from torso, fingers unobstructed. Clean light-neutral background, soft warm diffuse studio light and realistic matte woven texture, painterly historical concept-art treatment, crisp garment seam and drape information for subsequent 3D modeling. No text, letters, labels, logo, watermark, frame UI, collage overlap, extra figure, side view, duplicate limbs, clipped feet, modern clothing, fantasy armor, glamour idealization or national stereotypes. No Roblox block bodies. Every figure: fully clothed, covered torso, long sleeves or tunic; no shirtless, bare chest, loincloth; front and back, matching full-body scale. Opaque upper garments cover chest, shoulders and torso from both views. Use conservative historical reconstruction rather than inventing status markers.

Use these six exact source outfit specifications, Korean garment descriptions are authoritative:
TOP 1–2 | commoner male | swahili_commoner_m
Front: 가슴·어깨를 덮은 긴소매 면 튜닉과 두름천. Back: 두름천 끝이 뒤로 감기고 튜닉 덮음. Head/hair: 작은 천모 후보. Footwear: 단순 샌들(추정). Material/accessories: 수입/현지 면; 구슬 소량.
Exact selected outer color #D5C9AE (CSV alternatives #D5C9AE;#B79E71;#718D93); lower color #B9A98C (CSV alternatives #B9A98C;#7D7770); CSV hat category cap; selected headwear color #DDD0B3 (CSV headwear alternatives #DDD0B3;#A18C6A). Use this selected palette consistently on the front/back pair; alternate swatches are reference only. Small plain cloth-cap reconstruction candidate only; do not depict a modern kofia pattern or assert a particular community identity.

TOP 3–4 | merchant male | swahili_merchant_m
Front: 긴소매 면 로브·허리 두름천. Back: 로브 뒤판, 두름천 겹침. Head/hair: 천모 후보. Footwear: 단순 샌들(추정). Material/accessories: 좋은 면·실크 일부; 반지.
Exact selected outer color #E4DCC6 (CSV alternatives #E4DCC6;#698796;#B58751;#9C6B4A); lower color #D0BE9C (CSV alternatives #D0BE9C;#6F8B93); CSV hat category cap; selected headwear color #E4D7BD (CSV headwear alternatives #E4D7BD;#AA926C). Use this selected palette consistently on the front/back pair; alternate swatches are reference only. Plain cloth-cap reconstruction candidate; do not stylize it as a modern kofia.

TOP 5–6 | elite male | swahili_elite_m
Front: 닫힌 긴 로브·좋은 면/비단 겹옷. Back: 긴 로브 뒤판·자연 주름. Head/hair: 공동체 검증 터번; 미확인 천모. Footwear: 단순 샌들(추정). Material/accessories: 실크·직물 장식; 금 소량.
Exact selected outer color #DAD2B9 (CSV alternatives #DAD2B9;#356D75;#A55D43;#C39854); lower color #BCA784 (CSV alternatives #BCA784;#567B7C); CSV hat category turban; selected headwear color #E3D7BA (CSV headwear alternatives #E3D7BA;#C3AC83). Use this selected palette consistently on the front/back pair; alternate swatches are reference only. Community unconfirmed: choose the plain cloth-cap fallback rather than a specific turban. No modern Omani uniform.

BOTTOM 1–2 | commoner female | swahili_commoner_f
Front: 긴소매 면 상의·발목 두름치마. Back: 겹친 치마 뒤판과 상의 덮음. Head/hair: 머리 묶음, 모자 없음. Footwear: 단순 샌들(추정). Material/accessories: 면; 구슬.
Exact selected outer color #E0D0B2 (CSV alternatives #E0D0B2;#8FA5A0;#B78253); lower color #B7A48A (CSV alternatives #B7A48A;#6B8D88); CSV hat category none; NO HAT: do not use hat colors (CSV headwear alternatives #D5C5A7;#7B7062). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 3–4 | merchant female | swahili_merchant_f
Front: 가슴을 덮은 긴소매 면 상의·실크 숄·긴 두름치마. Back: 숄 뒤 낙하와 치마 겹침. Head/hair: 머릿천. Footwear: 단순 샌들(추정). Material/accessories: 면·실크; 귀걸이.
Exact selected outer color #D9CAAF (CSV alternatives #D9CAAF;#58888D;#C08A5F;#9A6451); lower color #C3B092 (CSV alternatives #C3B092;#927A5E); CSV hat category bonnet; selected headwear color #DDD1B4 (CSV headwear alternatives #DDD1B4;#B48768). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 5–6 | elite female | swahili_elite_f
Front: 가슴·어깨를 완전히 덮은 긴소매 실크 상의·두름치마. Back: 긴 숄 뒤판과 겹친 치마. Head/hair: 머릿천 또는 낮은 묶음. Footwear: 샌들(추정). Material/accessories: 고급 면·실크; 금은 팔찌.
Exact selected outer color #B87B49 (CSV alternatives #B87B49;#4E8586;#A95052;#D3BC7A); lower color #9E7251 (CSV alternatives #9E7251;#6D8783); CSV hat category bonnet; selected headwear color #E4D4B2 (CSV headwear alternatives #E4D4B2;#A27556). Use this selected palette consistently on the front/back pair; alternate swatches are reference only. Use a plain headcloth from the listed options; no modern kanga pattern.

Historical qualification (not a visual label): Barbosa 1510년대 두름천·장신구 기록. 실제 기록의 맨상체 대신 긴소매 상의/튜닉을 추가한 게임용 불투명 각색. 터번·코피아 형상은 공동체별 미검증. 현대 칸가·오만 제복 금지. Dye guidance: 밝은 면포·청·황토색 및 좋은 직물의 다색; 염료·봉제법은 미확인, 현대 칸가 문양 금지. Do not turn uncertain materials, hairstyles, headdress, social position, or footwear into a claim of direct historical evidence. No text or captions in the image itself.
```

## 말라바르 — Malabar Coast

- 원본 6행: `malabar_commoner_m`, `malabar_commoner_f`, `malabar_merchant_m`, `malabar_merchant_f`, `malabar_elite_m`, `malabar_elite_f`
- 고증 신뢰도: **낮음(봉제/신발)** · 주의: Barbosa 기록의 두름천 및 면직물을 중심으로 상체 덮는 튜닉을 추가한 각색. 공동체/직위 단정 금지. 현대 카사부 금테와 표준 사리·현대 블라우스 소급 금지.
- 염료 근사/제한: 자연색 밝은 면포·청록/황토 근사; 현대 카사부 금테, 후대 규격 문양 금지
- 사료·비교 근거(원본 CSV 링크): [자료 1](https://www.gutenberg.org/files/38253/38253-h/38253-h.htm) · [자료 2](https://www.metmuseum.org/essays/indian-textiles-trade-and-production)

```text
Production costume concept sheet for SEA LEDGER · 1517: Malabar Coast, 1517, Calicut. Create ONE landscape canvas (3072×1728 or larger preferred; at least 2048 px wide), two rows of six equally sized full-body panels, exactly 12 full-body figures representing exactly six outfits. Top row men, bottom row women; columns 1–2 commoner front/back, 3–4 merchant front/back, 5–6 elite (noble/upper-class, not an official uniform) front/back. Same seven-head approximately realistic human proportions, adult bodies with naturally varied faces and physiques, same neutral pose and camera distance, frontal orthographic and true 180-degree rear views, identical character, silhouette, garment layers, materials, hair and colors within each pair. Headwear and shoes entirely inside the frame; generous separators and margins, arms naturally slightly away from torso, fingers unobstructed. Clean light-neutral background, soft warm diffuse studio light and realistic matte woven texture, painterly historical concept-art treatment, crisp garment seam and drape information for subsequent 3D modeling. No text, letters, labels, logo, watermark, frame UI, collage overlap, extra figure, side view, duplicate limbs, clipped feet, modern clothing, fantasy armor, glamour idealization or national stereotypes. No Roblox block bodies. Every figure: fully clothed, covered torso, long sleeves or tunic; no shirtless, bare chest, loincloth; front and back, matching full-body scale. Opaque upper garments cover chest, shoulders and torso from both views. Use conservative historical reconstruction rather than inventing status markers.

Use these six exact source outfit specifications, Korean garment descriptions are authoritative:
TOP 1–2 | commoner male | malabar_commoner_m
Front: 상체 덮는 긴소매 면 튜닉과 허리 두름천. Back: 두름천 뒤 겹침, 튜닉 아래 덮음. Head/hair: 모자 없음. Footwear: 단순 샌들(추정). Material/accessories: 면; 실용 끈.
Exact selected outer color #E2D6BD (CSV alternatives #E2D6BD;#BEAD8F;#84918B); lower color #D4C4A4 (CSV alternatives #D4C4A4;#B9AA91); CSV hat category none; NO HAT: do not use hat colors (CSV headwear alternatives #D9CBB0;#AEA48D). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

TOP 3–4 | merchant male | malabar_merchant_m
Front: 닫힌 긴소매 상체 로브·허리 두름천. Back: 로브 뒤판과 두름천 매듭. Head/hair: 공동체 확인된 터번; 없으면 맨머리. Footwear: 샌들(추정). Material/accessories: 좋은 면; 작은 반지.
Exact selected outer color #E2D2AE (CSV alternatives #E2D2AE;#B98F55;#6E8C89); lower color #C8B589 (CSV alternatives #C8B589;#A6A38C); CSV hat category turban; NO HAT: do not use hat colors (CSV headwear alternatives #DED2B4;#B29060). Use this selected palette consistently on the front/back pair; alternate swatches are reference only. Community unconfirmed: no hat (bare head with culturally modest natural hairstyle). The turban is a conditional CSV candidate only; omit its color swatches in the rendered headwear.

TOP 5–6 | elite male | malabar_elite_m
Front: 고급 천의 긴소매 상의/로브와 두름천. Back: 긴 등판·천의 뒤 곡선. Head/hair: 공동체 확인된 터번; 미확인 머리노출. Footwear: 샌들(추정). Material/accessories: 면·실크; 금 장식.
Exact selected outer color #E9D9B7 (CSV alternatives #E9D9B7;#BB934D;#95444A;#658C80); lower color #D4BF96 (CSV alternatives #D4BF96;#B19B71); CSV hat category turban; NO HAT: do not use hat colors (CSV headwear alternatives #E6D4AD;#BA934E). Use this selected palette consistently on the front/back pair; alternate swatches are reference only. Community unconfirmed: no hat. The turban is a conditional CSV candidate only; omit its color swatches in the rendered headwear.

BOTTOM 1–2 | commoner female | malabar_commoner_f
Front: 긴소매 면 상의·두름치마·어깨천. Back: 뒤 치마 겹침·어깨천 낙하. Head/hair: 묶은 머리, 모자 없음. Footwear: 샌들(추정). Material/accessories: 면; 귀걸이 소량.
Exact selected outer color #DCCEB0 (CSV alternatives #DCCEB0;#D5B58A;#9BAA99); lower color #C9B895 (CSV alternatives #C9B895;#B2A17F); CSV hat category none; NO HAT: do not use hat colors (CSV headwear alternatives #D9CEB4;#AEA08B). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 3–4 | merchant female | malabar_merchant_f
Front: 긴소매 면 상의와 두름옷·어깨 숄. Back: 숄 뒤판·두름치마 겹침. Head/hair: 낮은 묶음, 모자 없음. Footwear: 샌들(추정). Material/accessories: 면·실크; 팔찌.
Exact selected outer color #D6BD94 (CSV alternatives #D6BD94;#C17A57;#78A09A); lower color #C0A583 (CSV alternatives #C0A583;#8E9C8B); CSV hat category none; NO HAT: do not use hat colors (CSV headwear alternatives #DED0B1;#B39B7A). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 5–6 | elite female | malabar_elite_f
Front: 긴소매 고급 면/비단 상의·긴 두름치마. Back: 어깨천 뒤 낙하와 치마 겹침. Head/hair: 낮은 묶음·장식 필요시 자료 검수. Footwear: 샌들(추정). Material/accessories: 면·실크; 금목걸이.
Exact selected outer color #DCCA9A (CSV alternatives #DCCA9A;#B86F52;#8E565D;#709990); lower color #D1B789 (CSV alternatives #D1B789;#917F63); CSV hat category none; NO HAT: do not use hat colors (CSV headwear alternatives #E0CDA5;#B1966A). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

Historical qualification (not a visual label): Barbosa 기록의 두름천 및 면직물을 중심으로 상체 덮는 튜닉을 추가한 각색. 공동체/직위 단정 금지. 현대 카사부 금테와 표준 사리·현대 블라우스 소급 금지. Dye guidance: 자연색 밝은 면포·청록/황토 근사; 현대 카사부 금테, 후대 규격 문양 금지. Do not turn uncertain materials, hairstyles, headdress, social position, or footwear into a claim of direct historical evidence. No text or captions in the image itself.
```

## 누에바 에스파냐 — New Spain (game region label only; indigenous coastal communities in 1517)

- 원본 6행: `new_spain_commoner_m`, `new_spain_commoner_f`, `new_spain_merchant_m`, `new_spain_merchant_f`, `new_spain_elite_m`, `new_spain_elite_f`
- 고증 신뢰도: **낮음(지역·봉제)** · 주의: 1517년 현지 토착 해안 공동체, 1535 부왕령 아님. 16C 후반 중앙 멕시코 Florentine Codex는 비교 근거이지 1517 해안 직접 사료 아님. 후이필형/틸마형 상체를 반드시 가린 게임 각색; 스페인 복장·모리온·현대 솜브레로 금지.
- 염료 근사/제한: 면·마게이 자연색과 직조 기하색 근사; 특정 염료/문양/신분 표지는 지역·연도 검수
- 사료·비교 근거(원본 CSV 링크): [자료 1](https://florentinecodex.getty.edu/book/10/folio/45r) · [자료 2](https://florentinecodex.getty.edu/book/9/folio/7r) · [자료 3](https://florentinecodex.getty.edu/book/10/folio/52v)

```text
Production costume concept sheet for SEA LEDGER · 1517: New Spain (game region label only; indigenous coastal communities in 1517), 1517, Veracruz (game port label only; no colonial city or viceroyalty claimed). Create ONE landscape canvas (3072×1728 or larger preferred; at least 2048 px wide), two rows of six equally sized full-body panels, exactly 12 full-body figures representing exactly six outfits. Top row men, bottom row women; columns 1–2 commoner front/back, 3–4 merchant front/back, 5–6 elite (noble/upper-class, not an official uniform) front/back. Same seven-head approximately realistic human proportions, adult bodies with naturally varied faces and physiques, same neutral pose and camera distance, frontal orthographic and true 180-degree rear views, identical character, silhouette, garment layers, materials, hair and colors within each pair. Headwear and shoes entirely inside the frame; generous separators and margins, arms naturally slightly away from torso, fingers unobstructed. Clean light-neutral background, soft warm diffuse studio light and realistic matte woven texture, painterly historical concept-art treatment, crisp garment seam and drape information for subsequent 3D modeling. No text, letters, labels, logo, watermark, frame UI, collage overlap, extra figure, side view, duplicate limbs, clipped feet, modern clothing, fantasy armor, glamour idealization or national stereotypes. No Roblox block bodies. Every figure: fully clothed, covered torso, long sleeves or tunic; no shirtless, bare chest, loincloth; front and back, matching full-body scale. Opaque upper garments cover chest, shoulders and torso from both views. Use conservative historical reconstruction rather than inventing status markers.

Use these six exact source outfit specifications, Korean garment descriptions are authoritative:
TOP 1–2 | commoner male | new_spain_commoner_m
Front: 토착 면의 긴소매 상체 튜닉과 두름천, 어깨망토. Back: 망토 뒤 낙하·두름천 겹침. Head/hair: 모자 없음. Footwear: 섬유 샌들(추정). Material/accessories: 면·마게이; 끈.
Exact selected outer color #D2C8AA (CSV alternatives #D2C8AA;#B8A27A;#B57D56); lower color #BCA78A (CSV alternatives #BCA78A;#897A63); CSV hat category none; NO HAT: do not use hat colors (CSV headwear alternatives #B4A07C;#7C6D56). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

TOP 3–4 | merchant male | new_spain_merchant_m
Front: 좋은 면 튜닉·목 가림·틸마형 어깨망토. Back: 망토의 길이·묶음 뒤 착지. Head/hair: 모자 없음. Footwear: 섬유 샌들(추정). Material/accessories: 좋은 면; 작은 장부 대신 교역 주머니.
Exact selected outer color #D7C6A1 (CSV alternatives #D7C6A1;#738D91;#B16C4D;#C09655); lower color #C0AB84 (CSV alternatives #C0AB84;#877C68); CSV hat category none; NO HAT: do not use hat colors (CSV headwear alternatives #BBA07A;#78654D). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

TOP 5–6 | elite male | new_spain_elite_m
Front: 닫힌 톤의 긴소매 튜닉·장식 직조 망토. Back: 긴 망토 뒤 문양, 신분 표식은 검수. Head/hair: 모자 없음. Footwear: 섬유 샌들(추정). Material/accessories: 고급 면; 금·옥색 장식은 출처 확인.
Exact selected outer color #CFBE94 (CSV alternatives #CFBE94;#8E4C47;#456E7D;#B78C4D); lower color #B3A17B (CSV alternatives #B3A17B;#735B49); CSV hat category none; NO HAT: do not use hat colors (CSV headwear alternatives #AC895D;#705843). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 1–2 | commoner female | new_spain_commoner_f
Front: 가슴을 덮는 긴소매 후이필형 상의·두름치마. Back: 직조 등판·치마 겹침. Head/hair: 땋은 머리, 모자 없음. Footwear: 섬유 샌들(추정). Material/accessories: 면; 구슬.
Exact selected outer color #DACBAD (CSV alternatives #DACBAD;#BC8D68;#77958E); lower color #AC8567 (CSV alternatives #AC8567;#7E928A); CSV hat category none; NO HAT: do not use hat colors (CSV headwear alternatives #9E8B6E;#685F52). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 3–4 | merchant female | new_spain_merchant_f
Front: 정교한 긴소매 후이필형 상의·긴 치마. Back: 직조 등판·겹쳐 감은 치마. Head/hair: 땋은 머리, 모자 없음. Footwear: 섬유 샌들(추정). Material/accessories: 면; 구슬·핀.
Exact selected outer color #D7C4A4 (CSV alternatives #D7C4A4;#9B5851;#58868B;#C59D67); lower color #9A6F52 (CSV alternatives #9A6F52;#687E74); CSV hat category none; NO HAT: do not use hat colors (CSV headwear alternatives #AC8961;#745B49). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

BOTTOM 5–6 | elite female | new_spain_elite_f
Front: 가슴 덮는 긴소매 후이필형 상의·풍성한 두름치마. Back: 직조 등판과 치마 겹침, 신분별 문양은 검수. Head/hair: 낮은 땋음, 모자 없음. Footwear: 섬유 샌들(추정). Material/accessories: 고급 면; 구슬·금 장식 자료 확인.
Exact selected outer color #CDBA99 (CSV alternatives #CDBA99;#B06652;#688D8A;#C7A065); lower color #8E5850 (CSV alternatives #8E5850;#79958A); CSV hat category none; NO HAT: do not use hat colors (CSV headwear alternatives #AC8159;#755B47). Use this selected palette consistently on the front/back pair; alternate swatches are reference only.

Historical qualification (not a visual label): 1517년 현지 토착 해안 공동체, 1535 부왕령 아님. 16C 후반 중앙 멕시코 Florentine Codex는 비교 근거이지 1517 해안 직접 사료 아님. 후이필형/틸마형 상체를 반드시 가린 게임 각색; 스페인 복장·모리온·현대 솜브레로 금지. Dye guidance: 면·마게이 자연색과 직조 기하색 근사; 특정 염료/문양/신분 표지는 지역·연도 검수. Do not turn uncertain materials, hairstyles, headdress, social position, or footwear into a claim of direct historical evidence. No text or captions in the image itself.
```

## 후속 작업 상태

| 범위 | 원본 행 | 시트 프롬프트 | 전신뷰 설계 | 이미지 상태 |
|---|---:|---:|---:|---|
| 이 파일의 나머지 10국 | 60 | 10 | 120 | 미생성·미검수 |
| 우선 5국(별도 작업) | 30 | 이 파일에 없음 | 60 | 별도 상태 확인 |
| 전체 15국 목표 | 90 | 15 | 180 | 생성·검수는 별도 |
