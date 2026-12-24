--!nonstrict
-- Existing registered captain appearance: bounded spawn readiness and exact flat-color recovery.
-- Pure runtime adapter; the caller provides Roblox values so the same logic runs headless.
local Appearance={}
-- [2026-12-24] 12국 스킨 의상·장신구 v2 원색 표(자동 생성). 고정 번호 표(sources)에 없는 키만 쓴다.
local Generated=require(script.Parent.CaptainGeneratedPalettes)
local function palette(rows)
	local colors={}
	for _,row in rows do
		for _,name in row[2] do colors[name:lower()]=row[1] end
	end
	return colors
end
local fabric, linen, trim = {124,61,72}, {223,208,179}, {211,173,124}
local leather, welt, braid = {140,103,74}, {173,129,93}, {185,138,100}
-- sRGB conversions of the actual approved GLB baseColorFactor. Both exact node and mesh names
-- are accepted; there is no fuzzy matching or replacing existing texture/SurfaceAppearance data.
local sources={
	captain_source_edo_f={id=74431032609272,colors=palette({
		{{153,115,144},{"cut sleeve -1","cut sleeve -1.002","cut sleeve 1","cut sleeve 1.002","cut garment body edo-f","straight overlapping kosode"}},
		{{130,97,122},{"sleeve facing -1","sleeve facing -1.002","sleeve facing 1","sleeve facing 1.002"}},
		{{202,172,126},{"woven obi broad sash"}},
		{{197,168,126},{"obi back knot"}},
		{{115,85,108},{"kosode front overlap"}},
		{{227,215,192},{"cloth collar line","cloth collar line.001","inner collar","inner collar.001"}},
	})},
	captain_source_edo_m={id=122527791720580,colors=palette({
		{{101,132,149},{"cut sleeve -1","cut sleeve -1.011","cut sleeve 1","cut sleeve 1.011","cut garment body edo-m"}},
		{{85,112,126},{"sleeve facing -1","sleeve facing -1.011","sleeve facing 1","sleeve facing 1.011"}},
		{{111,124,134},{"hakama divided pleats","hakama divided pleats.001"}},
		{{75,99,112},{"narrow kosode waist sash"}},
		{{227,215,192},{"cloth collar line","inner collar"}},
	})},
	captain_source_joseon_f={id=92763089687628,colors=palette({
		{{164,105,82},{"cut sleeve -1","cut sleeve -1.001","cut sleeve 1","cut sleeve 1.001","cut garment body joseon-f"}},
		{{139,88,69},{"sleeve facing -1","sleeve facing -1.001","sleeve facing 1","sleeve facing 1.001"}},
		{{132,149,124},{"high gathered chima"}},
		{{227,215,192},{"jeogori folded collar","jeogori folded collar.001"}},
		{{123,78,60},{"goreum ribbon","goreum ribbon.001","goreum second tail","goreum second tail.001"}},
	})},
	captain_source_joseon_m={id=78314310193844,colors=palette({
		{{192,170,147},{"cut sleeve -1","cut sleeve -1.013","cut sleeve 1","cut sleeve 1.013","cut garment body joseon-m"}},
		{{164,144,124},{"sleeve facing -1","sleeve facing -1.013","sleeve facing 1","sleeve facing 1.013"}},
		{{181,158,132},{"roomy baji leg","roomy baji leg.001"}},
		{{211,191,160},{"daenim ankle tie","daenim ankle tie.001"}},
		{{227,215,192},{"jeogori folded collar"}},
		{{146,128,110},{"goreum ribbon","goreum second tail"}},
	})},
	captain_source_ming_f={id=138723677109704,colors=palette({
		{{184,134,111},{"cut sleeve -1","cut sleeve -1.003","cut sleeve 1","cut sleeve 1.003","cut garment body ming-f"}},
		{{157,114,94},{"sleeve facing -1","sleeve facing -1.003","sleeve facing 1","sleeve facing 1.003"}},
		{{129,155,166},{"flat-front pleated skirt"}},
		{{227,215,192},{"skirt flat panel edge","skirt flat panel edge.001","cloth collar line","cloth collar line.002","inner collar","inner collar.002"}},
	})},
	captain_source_ming_m={id=81093976476253,colors=palette({
		{{121,147,166},{"cut sleeve -1","cut sleeve -1.012","cut sleeve 1","cut sleeve 1.012","cut garment body ming-m","long robe hem and side flare"}},
		{{102,124,141},{"sleeve facing -1","sleeve facing -1.012","sleeve facing 1","sleeve facing 1.012"}},
		{{90,110,125},{"narrow woven belt","discreet wrap seam"}},
		{{227,215,192},{"round-collar yuanlingpao"}},
	})},
	captain_source_denmark={id=132888059223680,colors=palette({
		{{75,106,93},{"denmark silhouette","cut sleeve -1","cut sleeve -1.003","cut sleeve 1","cut sleeve 1.003","mariner breeches-1","mariner breeches-1.003","mariner breeches1","mariner breeches1.003"}},
		{{223,208,179},{"tailored linen front","tailored linen front.003"}},
		{{166,139,105},{"finished facing","finished facing.006","finished facing.001","finished facing.007","sleeve facing -1","sleeve facing -1.003","sleeve facing 1","sleeve facing 1.003","standing collar","standing collar.002","sphere","sphere.011","sphere.001","sphere.012","sphere.002","sphere.013","sphere.003","sphere.014","deep winter shoulder mantle"}},
	})},
	captain_source_england={id=86059953344256,colors=palette({
		{{60,89,129},{"england silhouette","cut sleeve -1","cut sleeve 1"}},
		{{223,208,179},{"tailored linen front","mariner breeches-1","mariner breeches1"}},
		{{221,188,105},{"finished facing","finished facing.001","sleeve facing -1","sleeve facing 1","standing collar","sphere","sphere.001","sphere.002","sphere.003","welt pocket seam","welt pocket seam.001"}},
	})},
	captain_source_france={id=115735014841652,colors=palette({
		{{60,97,129},{"france silhouette","cut sleeve -1","cut sleeve -1.002","cut sleeve 1","cut sleeve 1.002"}},
		{{223,208,179},{"tailored linen front","tailored linen front.002","mariner breeches-1","mariner breeches-1.002","mariner breeches1","mariner breeches1.002"}},
		{{205,173,97},{"finished facing","finished facing.004","finished facing.001","finished facing.005","sleeve facing -1","sleeve facing -1.002","sleeve facing 1","sleeve facing 1.002","standing collar","standing collar.001","sphere","sphere.007","sphere.001","sphere.008","sphere.002","sphere.009","sphere.003","sphere.010","braided jacket closure","braided jacket closure.001","braided jacket closure.002","braided jacket closure.003","braided jacket closure.004","braided jacket closure.005"}},
	})},
	captain_source_malabar={id=95652598768322,colors=palette({
		{{230,214,180},{"malabar silhouette","cut sleeve -1","cut sleeve -1.010","cut sleeve 1","cut sleeve 1.010","overlapping lower wrap"}},
		{{209,168,111},{"crossed cloth opening","crossed cloth opening.002","woven closure","woven closure.002","sleeve facing -1","sleeve facing -1.010","sleeve facing 1","sleeve facing 1.010","woven lower wrap border"}},
		{{223,208,179},{"wide pleated trouser-1","wide pleated trouser1"}},
	})},
	captain_source_netherlands={id=107723394901191,colors=palette({
		{{89,93,101},{"netherlands silhouette","cut sleeve -1","cut sleeve -1.001","cut sleeve 1","cut sleeve 1.001","mariner breeches-1","mariner breeches-1.001","mariner breeches1","mariner breeches1.001"}},
		{{223,208,179},{"tailored linen front","tailored linen front.001","pleated linen ruff"}},
		{{219,212,194},{"finished facing","finished facing.002","finished facing.001","finished facing.003","sleeve facing -1","sleeve facing -1.001","sleeve facing 1","sleeve facing 1.001","sphere","sphere.004","sphere.001","sphere.005","sphere.002","sphere.006"}},
	})},
	captain_source_new_spain={id=93149877827582,colors=palette({
		{{155,113,88},{"new_spain silhouette","cut sleeve -1","cut sleeve -1.011","cut sleeve 1","cut sleeve 1.011","mariner breeches-1","mariner breeches-1.010","mariner breeches1","mariner breeches1.010"}},
		{{223,208,179},{"tailored linen front","tailored linen front.008"}},
		{{69,103,129},{"finished facing","finished facing.016","finished facing.001","finished facing.017","sleeve facing -1","sleeve facing -1.011","sleeve facing 1","sleeve facing 1.011","sphere","sphere.034","sphere.001","sphere.035","sphere.002","sphere.036","separate doublet shoulder wing","separate doublet shoulder wing.002","separate doublet shoulder wing.001","separate doublet shoulder wing.003"}},
	})},
	captain_source_ottoman={id=94449977467083,colors=palette({
		{{61,127,111},{"ottoman silhouette","cut sleeve -1","cut sleeve -1.008","cut sleeve 1","cut sleeve 1.008"}},
		{{205,153,101},{"crossed cloth opening","woven closure","sleeve facing -1","sleeve facing -1.008","sleeve facing 1","sleeve facing 1.008","sphere","sphere.030","sphere.001","sphere.031","sphere.002","sphere.032","sphere.003","sphere.033","kaftan loop closure","kaftan loop closure.001","kaftan loop closure.002","kaftan loop closure.003","kaftan loop closure.004"}},
		{{223,208,179},{"mariner breeches-1","mariner breeches-1.008","mariner breeches1","mariner breeches1.008"}},
	})},
	captain_source_portugal={id=118955042525345,colors=palette({
		{{56,110,107},{"portugal silhouette","cut sleeve -1","cut sleeve -1.007","cut sleeve 1","cut sleeve 1.007"}},
		{{223,208,179},{"tailored linen front","tailored linen front.007","mariner breeches-1","mariner breeches-1.007","mariner breeches1","mariner breeches1.007"}},
		{{211,189,126},{"finished facing","finished facing.014","finished facing.001","finished facing.015","sleeve facing -1","sleeve facing -1.007","sleeve facing 1","sleeve facing 1.007","standing collar","standing collar.005","sphere","sphere.026","sphere.001","sphere.027","sphere.002","sphere.028","sphere.003","sphere.029","welt pocket seam","welt pocket seam.002","welt pocket seam.001","welt pocket seam.003"}},
	})},
	captain_source_swahili={id=99322204845817,colors=palette({
		{{209,194,166},{"swahili silhouette","cut sleeve -1","cut sleeve -1.009","cut sleeve 1","cut sleeve 1.009"}},
		{{82,115,139},{"crossed cloth opening","crossed cloth opening.001","woven closure","woven closure.001","sleeve facing -1","sleeve facing -1.009","sleeve facing 1","sleeve facing 1.009","tunic lower woven stripe","tunic lower woven stripe.001","tunic lower woven stripe.002"}},
		{{223,208,179},{"mariner breeches-1","mariner breeches-1.009","mariner breeches1","mariner breeches1.009"}},
	})},
	captain_source_sweden={id=110004497004249,colors=palette({
		{{93,111,129},{"sweden silhouette","cut sleeve -1","cut sleeve -1.004","cut sleeve 1","cut sleeve 1.004","mariner breeches-1","mariner breeches-1.004","mariner breeches1","mariner breeches1.004"}},
		{{223,208,179},{"tailored linen front","tailored linen front.004"}},
		{{199,151,111},{"finished facing","finished facing.008","finished facing.001","finished facing.009","sleeve facing -1","sleeve facing -1.004","sleeve facing 1","sleeve facing 1.004","standing collar","standing collar.003","sphere","sphere.015","sphere.001","sphere.016","sphere.002","sphere.017","sphere.003","sphere.018","wool panels topstitch","wool panels topstitch.001"}},
	})},
	captain_source_venice={id=97898968973466,colors=palette({
		{{113,62,97},{"venice silhouette","cut sleeve -1","cut sleeve -1.005","cut sleeve 1","cut sleeve 1.005","mariner breeches-1","mariner breeches-1.005","mariner breeches1","mariner breeches1.005"}},
		{{223,208,179},{"tailored linen front","tailored linen front.005"}},
		{{221,170,132},{"finished facing","finished facing.010","finished facing.001","finished facing.011","sleeve facing -1","sleeve facing -1.005","sleeve facing 1","sleeve facing 1.005","standing collar","standing collar.004","sphere","sphere.019","sphere.001","sphere.020","sphere.002","sphere.021","sphere.003","sphere.022","deep coat facing","deep coat facing.001"}},
	})},
	-- 8f7eda1b16921cc431de9f055176ad7b640df099ebd558dfa9dadaceb8d9775b
	captain_source_spain={id=124115461340851,colors=palette({
		{fabric,{"spain silhouette","cut sleeve -1","cut sleeve -1.006","cut sleeve 1","cut sleeve 1.006","mariner breeches-1","mariner breeches-1.006","mariner breeches1","mariner breeches1.006"}},
		{linen,{"tailored linen front","tailored linen front.006"}},
		{trim,{"finished facing","finished facing.001","finished facing.012","finished facing.013","sleeve facing -1","sleeve facing -1.006",
			"sleeve facing 1","sleeve facing 1.006","Sphere","Sphere.001","Sphere.002","Sphere.023","Sphere.024","Sphere.025",
			"Separate doublet shoulder wing","Separate doublet shoulder wing.001"}},
	})},
	-- 9886d7cd42b780d0ecd64c63aec6291767259474e2f3f2b39df9c84ffbed55c0
	captain_source_captain_spain_hat={id=73408276447487,colors=palette({
		{leather,{"Separate brim","Separate brim.004"}},{welt,{"Headwear crown","Headwear crown.006"}},
	})},
	-- b2f397d7033ecf3f67b60fea3a94064b73c49ad57e4d307a7f8ff940f2c7a462
	captain_source_captain_spain_accessory={id=123496851737664,colors=palette({
		{leather,{"Separate belt pouch","Separate belt pouch.006"}},{welt,{"Pouch flap","Pouch flap.006"}},
	})},
	-- 6bf466ed50dd6159957369523e290abe1b757ee6fd7995fbca178e3eb0d1b372
	captain_source_captain_spain_shoe_left={id=133247214625661,colors=palette({
		{leather,{"Footwear sole","Footwear sole.012"}},{welt,{"Footwear upper","Footwear upper.012"}},
		{braid,{"Woven instep binding","Woven instep binding.012"}},
	})},
	-- 7b639f22c4ec2304927bcc84304718be56751feb9cec4fd5c7bb3d471796d26f
	captain_source_captain_spain_shoe_right={id=73056076649827,colors=palette({
		{leather,{"Footwear sole","Footwear sole.013"}},{welt,{"Footwear upper","Footwear upper.013"}},
		{braid,{"Woven instep binding","Woven instep binding.013"}},
	})},
	-- Exact separate equipment palettes, restored from the registered GLB source bytes.
	-- 69ea4470066bbe2e41a1c0aec913e7dcebde4d5a503c5c3b4024be7fe07bd064
	captain_source_captain_china_accessory={id=110941436966739,colors=palette({
		{{158,129,105},{"Separate trade charm","Separate trade charm.004"}},
		{{184,162,115},{"Charm inset","Charm inset.004"}},
	})},
	-- 46073a216ee8bfc929bb4b8b2e4330df0902e8866998b8bd9a6ca3885e820c42
	captain_source_captain_china_hat={id=103184798876815,colors=palette({
		{{158,129,105},{"Headwear crown","Headwear crown.011"}},
		{{127,103,83},{"Bound headwear band","Bound headwear band.014","Bound headwear band.001","Bound headwear band.015"}},
	})},
	-- 3bfb13a7cb7b06df538c0c0f42c4cce896b427839483b7f1900528001f16f6e3
	captain_source_captain_china_shoe_left={id=133369304197817,colors=palette({
		{{127,103,83},{"Footwear sole","Footwear sole.024"}},
		{{158,129,105},{"Footwear upper","Footwear upper.024"}},
		{{169,138,112},{"Woven instep binding","Woven instep binding.030"}},
	})},
	-- 7be1111bf78995cfa2eb8e76ab77ef7b9293fd0945140157bc305dd64acf64c0
	captain_source_captain_china_shoe_right={id=133968899813337,colors=palette({
		{{127,103,83},{"Footwear sole","Footwear sole.025"}},
		{{158,129,105},{"Footwear upper","Footwear upper.025"}},
		{{169,138,112},{"Woven instep binding","Woven instep binding.031"}},
	})},
	-- 14b0eed957cc8443b85d0b14eb9f5082be2d9aafdb6a6d3c76f300906793eb8d
	captain_source_captain_denmark_accessory={id=97318044502356,colors=palette({
		{{112,94,74},{"Separate belt pouch","Separate belt pouch.003"}},
		{{139,118,93},{"Pouch flap","Pouch flap.003"}},
	})},
	-- 099ae29c3accfb0433c282297da7dfbc74d1ebe300430ec1446613c84b43d1a6
	captain_source_captain_denmark_hat={id=125569422324835,colors=palette({
		{{139,118,93},{"Headwear crown","Headwear crown.003"}},
		{{112,94,74},{"Bound headwear band","Bound headwear band.001"}},
	})},
	-- 95dd7b0db64c96446ca9575d1ce79f9be76ebb0cf2cc5d3719fe09056555f885
	captain_source_captain_denmark_shoe_left={id=90723052352865,colors=palette({
		{{112,94,74},{"Footwear sole","Footwear sole.006"}},
		{{139,118,93},{"Footwear upper","Footwear upper.006"}},
		{{149,126,100},{"Woven instep binding","Woven instep binding.006"}},
	})},
	-- 5196b66690fe4e7889e2dbd4b3e1f3c0cdab169eb2a5a5eb2d3c9c6b10926245
	captain_source_captain_denmark_shoe_right={id=136741613436250,colors=palette({
		{{112,94,74},{"Footwear sole","Footwear sole.007"}},
		{{139,118,93},{"Footwear upper","Footwear upper.007"}},
		{{149,126,100},{"Woven instep binding","Woven instep binding.007"}},
	})},
	-- 96ae93ea975a36d3a5588e09547d2520823491e0af00de76b01ad40c40b3c400
	captain_source_captain_england_accessory={id=73513116256822,colors=palette({
		{{123,99,77},{"Separate belt pouch"}},
		{{153,124,97},{"Pouch flap"}},
	})},
	-- 07dca613cf2ee4a6e8d39612b1fd81cff165ccf22cb3c5b1b31712fc5e86a91e
	captain_source_captain_england_hat={id=79205069336676,colors=palette({
		{{123,99,77},{"Separate brim"}},
		{{153,124,97},{"Headwear crown"}},
	})},
	-- 2215b7ad11f9ad305d23daeb9e25f3cb015e1e6f8ffd9cfe1a2bd103e73b4ca6
	captain_source_captain_england_shoe_left={id=116076173150881,colors=palette({
		{{123,99,77},{"Footwear sole"}},
		{{153,124,97},{"Footwear upper"}},
		{{164,132,104},{"Woven instep binding"}},
	})},
	-- e5bc8c05c6e28fbe2f16a76f02817916eb044df603d868ecec31eeb609d2479e
	captain_source_captain_england_shoe_right={id=129957806117742,colors=palette({
		{{123,99,77},{"Footwear sole","Footwear sole.001"}},
		{{153,124,97},{"Footwear upper","Footwear upper.001"}},
		{{164,132,104},{"Woven instep binding","Woven instep binding.001"}},
	})},
	-- d318f1c2fb3353c00a62d0567bb355e34bc1c966edf7a162d41bf220920b243e
	captain_source_captain_france_accessory={id=80803471055514,colors=palette({
		{{127,96,74},{"Separate belt pouch","Separate belt pouch.002"}},
		{{158,121,93},{"Pouch flap","Pouch flap.002"}},
	})},
	-- 34da66c9f69ab41f06a8a14da8daf04bf6b5c462dcce7c77e4e2196cf3b1ec5e
	captain_source_captain_france_hat={id=135365798758025,colors=palette({
		{{127,96,74},{"Separate brim","Separate brim.002"}},
		{{158,121,93},{"Headwear crown","Headwear crown.002"}},
	})},
	-- f0f091c1650680ba217191fb7950f324bb92a6161951468905f0867581f0e285
	captain_source_captain_france_shoe_left={id=98628547121274,colors=palette({
		{{127,96,74},{"Footwear sole","Footwear sole.004"}},
		{{158,121,93},{"Footwear upper","Footwear upper.004"}},
		{{169,129,100},{"Woven instep binding","Woven instep binding.004"}},
	})},
	-- be6b1cee6c429a472b933f93056dddde1725e80f0518f100d79a4fb626af9fbf
	captain_source_captain_france_shoe_right={id=133976450347487,colors=palette({
		{{127,96,74},{"Footwear sole","Footwear sole.005"}},
		{{158,121,93},{"Footwear upper","Footwear upper.005"}},
		{{169,129,100},{"Woven instep binding","Woven instep binding.005"}},
	})},
	-- 12bc77530843ec47f37e6a1aa3764d0f50c136f279a5e8fd21dc8cb735ac6f5d
	captain_source_captain_japan_accessory={id=128885898352281,colors=palette({
		{{177,151,108},{"Separate trade charm","Separate trade charm.003"}},
		{{184,162,115},{"Charm inset","Charm inset.003"}},
	})},
	-- 48879c00d7ec5b26963fafa031e3018f18f14145dca6f88a3ae5f6ad265c46a6
	captain_source_captain_japan_hat={id=74334570509170,colors=palette({
		{{177,151,108},{"Tapered straw hat"}},
	})},
	-- f40d3e436b5dbaae761dda96a7559f4745244ccd2ceed775d4f1028302651b4d
	captain_source_captain_japan_shoe_left={id=94496862499408,colors=palette({
		{{143,121,86},{"Footwear sole","Footwear sole.022","Woven instep binding.001","Woven instep binding.027"}},
		{{177,151,108},{"Footwear upper","Footwear upper.022"}},
		{{189,162,116},{"Woven instep binding","Woven instep binding.026"}},
	})},
	-- c90271c1af91e48e620a21c0cd69bda81833a5407708750ee2bb6b3244c0667e
	captain_source_captain_japan_shoe_right={id=88174656520582,colors=palette({
		{{143,121,86},{"Footwear sole","Footwear sole.023","Woven instep binding.001","Woven instep binding.029"}},
		{{177,151,108},{"Footwear upper","Footwear upper.023"}},
		{{189,162,116},{"Woven instep binding","Woven instep binding.028"}},
	})},
	-- 83770019b9c712646e00ee45886fa0639b1c2dfdb913e95ae21d05198b5efda3
	captain_source_captain_korea_accessory={id=137406314273195,colors=palette({
		{{135,114,80},{"Separate belt pouch","Separate belt pouch.008"}},
		{{168,142,101},{"Pouch flap","Pouch flap.008"}},
	})},
	-- ad1e82843c3496aac6c9428a743ee55a884f619973dc78684309cd4060727261
	captain_source_captain_korea_hat={id=72671141339857,colors=palette({
		{{135,114,80},{"Separate brim","Separate brim.006"}},
		{{168,142,101},{"Headwear crown","Headwear crown.012"}},
	})},
	-- cc82bbe8fd64022701a245a7d2e44c06b8e45da84236e4e600a56cd6fb82a6e3
	-- [조선 갖신 2026-12-24 오너: 짚신색이 일본 조리 같다] 검은 가죽 갖신 + 흰 버선 테두리 색으로.
	captain_source_captain_korea_shoe_left={id=111835628845915,colors=palette({
		{{46,40,36},{"Footwear sole","Footwear sole.026","Woven instep binding.001","Woven instep binding.033"}},
		{{34,32,32},{"Footwear upper","Footwear upper.026"}},
		{{226,221,206},{"Woven instep binding","Woven instep binding.032"}},
	})},
	-- 399731cddd3c3401d4564a8df34b40e520fe0d745bee8fc4d03da4087a3b019d
	-- [조선 갖신 2026-12-24 오너: 짚신색이 일본 조리 같다] 검은 가죽 갖신 + 흰 버선 테두리 색으로.
	captain_source_captain_korea_shoe_right={id=94249561481380,colors=palette({
		{{46,40,36},{"Footwear sole","Footwear sole.027","Woven instep binding.001","Woven instep binding.035"}},
		{{34,32,32},{"Footwear upper","Footwear upper.027"}},
		{{226,221,206},{"Woven instep binding","Woven instep binding.034"}},
	})},
	-- f3793be5aacf261781cd4add490d499c843df4370667d0ac133f5e1610eea406
	captain_source_captain_malabar_accessory={id=81293855591160,colors=palette({
		{{203,179,134},{"Separate trade charm","Separate trade charm.002"}},
		{{184,162,115},{"Charm inset","Charm inset.002"}},
	})},
	-- ac102529479208750fe25b020cb86f22b1c690daec8a2594f17a066526d9442f
	captain_source_captain_malabar_hat={id=124526936001949,colors=palette({
		{{203,179,134},{"Headwear crown","Headwear crown.010"}},
		{{164,144,108},{"Bound headwear band","Bound headwear band.010","Bound headwear band.001","Bound headwear band.011","Bound headwear band.002","Bound headwear band.012","Bound headwear band.003","Bound headwear band.013"}},
	})},
	-- aeb2fd6fb20243c63587f35142bd7464a0445af27248a9199cecebdea4c833d6
	captain_source_captain_malabar_shoe_left={id=101806892274710,colors=palette({
		{{164,144,108},{"Footwear sole","Footwear sole.020","Woven instep binding.001","Woven instep binding.023"}},
		{{203,179,134},{"Footwear upper","Footwear upper.020"}},
		{{217,191,144},{"Woven instep binding","Woven instep binding.022"}},
	})},
	-- 43ce925a0c645cc31fdc0993bb253b4796546f7ea7c8e2133a60fcd56528ff3b
	captain_source_captain_malabar_shoe_right={id=137975686607261,colors=palette({
		{{164,144,108},{"Footwear sole","Footwear sole.021","Woven instep binding.001","Woven instep binding.025"}},
		{{203,179,134},{"Footwear upper","Footwear upper.021"}},
		{{217,191,144},{"Woven instep binding","Woven instep binding.024"}},
	})},
	-- 570a568efd65a90ed05fb982ec85b74889260c4fe0eb9e3044bc62340f81c0e0
	captain_source_captain_netherlands_accessory={id=94506447150803,colors=palette({
		{{91,83,70},{"Separate belt pouch","Separate belt pouch.001"}},
		{{115,105,89},{"Pouch flap","Pouch flap.001"}},
	})},
	-- 9d3b36cba9e96c119ea225a5f4b1a0af9e1c83175ff7e8265f6330fd584bb45c
	captain_source_captain_netherlands_hat={id=92150995153163,colors=palette({
		{{91,83,70},{"Separate brim","Separate brim.001"}},
		{{115,105,89},{"Headwear crown","Headwear crown.001"}},
	})},
	-- b579dcfb2237c963d11386b093cd332733af15b0a814d0ab827c995904234363
	captain_source_captain_netherlands_shoe_left={id=112647271799123,colors=palette({
		{{91,83,70},{"Footwear sole","Footwear sole.002"}},
		{{115,105,89},{"Footwear upper","Footwear upper.002"}},
		{{123,112,96},{"Woven instep binding","Woven instep binding.002"}},
	})},
	-- 0c16d4a953882f96f04aa82110b0e80a3819ee6b4c899b1293a5eda597bb6d36
	captain_source_captain_netherlands_shoe_right={id=127045019880114,colors=palette({
		{{91,83,70},{"Footwear sole","Footwear sole.003"}},
		{{115,105,89},{"Footwear upper","Footwear upper.003"}},
		{{123,112,96},{"Woven instep binding","Woven instep binding.003"}},
	})},
	-- c97b3fba66c7207c4e29d3cb3223301220aa347d97ee33f2c06f600bb8f15447
	captain_source_captain_new_spain_accessory={id=120024012805136,colors=palette({
		{{132,103,89},{"Separate belt pouch","Separate belt pouch.009"}},
		{{164,129,111},{"Pouch flap","Pouch flap.009"}},
	})},
	-- 8a666c45d6e41044564d9aff50c0f5712a7b04baf6709c06dde4dd7a23f48cb2
	captain_source_captain_new_spain_hat={id=122656370881982,colors=palette({
		{{132,103,89},{"Separate brim","Separate brim.007"}},
		{{164,129,111},{"Headwear crown","Headwear crown.013"}},
	})},
	-- 982faabb39714ab9c487c731507bcdb84b2249764a674dba5a705a747b5d4f8b
	captain_source_captain_new_spain_shoe_left={id=103781696568154,colors=palette({
		{{132,103,89},{"Footwear sole","Footwear sole.028"}},
		{{164,129,111},{"Footwear upper","Footwear upper.028"}},
		{{175,138,119},{"Woven instep binding","Woven instep binding.036"}},
	})},
	-- 43b34d4a6033de76409b0d012c85eb0ffa533440e51e2f77ce988e79e183b3c9
	captain_source_captain_new_spain_shoe_right={id=139423581510439,colors=palette({
		{{132,103,89},{"Footwear sole","Footwear sole.029"}},
		{{164,129,111},{"Footwear upper","Footwear upper.029"}},
		{{175,138,119},{"Woven instep binding","Woven instep binding.037"}},
	})},
	-- 050d13602a06b0132feb221ea805c79b8c98419e6b65c1bd331953457fb2852b
	captain_source_captain_ottoman_accessory={id=102118834043126,colors=palette({
		{{218,203,170},{"Separate trade charm"}},
		{{184,162,115},{"Charm inset"}},
	})},
	-- fe958b1639300e054f1aa2c5a371bb18869071be2668ba33f923283dd81c1e84
	captain_source_captain_ottoman_hat={id=85885998768091,colors=palette({
		{{218,203,170},{"Headwear crown","Headwear crown.008"}},
		{{176,164,136},{"Bound headwear band","Bound headwear band.004","Bound headwear band.001","Bound headwear band.005","Bound headwear band.002","Bound headwear band.006","Bound headwear band.003","Bound headwear band.007"}},
	})},
	-- e4d53b90930b4bb6f02f4550e6ae23ba65bac95b52f4e4fec0a0d2fc4dc69c34
	captain_source_captain_ottoman_shoe_left={id=81263276001910,colors=palette({
		{{176,164,136},{"Footwear sole","Footwear sole.016"}},
		{{218,203,170},{"Footwear upper","Footwear upper.016"}},
		{{233,217,181},{"Woven instep binding","Woven instep binding.016"}},
	})},
	-- 5053f43aa9603d8f08ace884c2b4f96d6796fe4f79e93fa8267d18e1f0a3ad94
	captain_source_captain_ottoman_shoe_right={id=103586120358465,colors=palette({
		{{176,164,136},{"Footwear sole","Footwear sole.017"}},
		{{218,203,170},{"Footwear upper","Footwear upper.017"}},
		{{233,217,181},{"Woven instep binding","Woven instep binding.017"}},
	})},
	-- 01e938d8c5cd42f9077a74d3908d83eaa55ac08fed1242019bbf0928c4e3cc07
	captain_source_captain_portugal_accessory={id=117419779001751,colors=palette({
		{{119,105,77},{"Separate belt pouch","Separate belt pouch.007"}},
		{{149,132,97},{"Pouch flap","Pouch flap.007"}},
	})},
	-- 21a57f02beb835629c77879f8a426d74def70f3a2a18410e7c531e7676b42be7
	captain_source_captain_portugal_hat={id=78033879507618,colors=palette({
		{{119,105,77},{"Separate brim","Separate brim.005"}},
		{{149,132,97},{"Headwear crown","Headwear crown.007"}},
	})},
	-- f918f99230bc0f5a2942f94fca2c4021b4f0ae1262d0e99926ed5fbc64c11498
	captain_source_captain_portugal_shoe_left={id=74564427094516,colors=palette({
		{{119,105,77},{"Footwear sole","Footwear sole.014"}},
		{{149,132,97},{"Footwear upper","Footwear upper.014"}},
		{{159,141,104},{"Woven instep binding","Woven instep binding.014"}},
	})},
	-- de3bba778a596e334e4a353e699d2e235ed324469afd95b8d1e79cbc2760ebec
	captain_source_captain_portugal_shoe_right={id=119740253211563,colors=palette({
		{{119,105,77},{"Footwear sole","Footwear sole.015"}},
		{{149,132,97},{"Footwear upper","Footwear upper.015"}},
		{{159,141,104},{"Woven instep binding","Woven instep binding.015"}},
	})},
	-- e4ff63bccbb69099e2b3e02d1331164f60edba0a6ba6910f2f7e375f5ef4021f
	captain_source_captain_swahili_accessory={id=116275979275662,colors=palette({
		{{153,134,118},{"Separate trade charm","Separate trade charm.001"}},
		{{184,162,115},{"Charm inset","Charm inset.001"}},
	})},
	-- 93f20c057dc2f53ba15784786b2cee16c269d00ac1e53760bac78f677dcb62c1
	captain_source_captain_swahili_hat={id=114650704469392,colors=palette({
		{{153,134,118},{"Headwear crown","Headwear crown.009"}},
		{{123,108,94},{"Bound headwear band","Bound headwear band.008","Bound headwear band.001","Bound headwear band.009"}},
	})},
	-- cfb62551e17bb23e55850bb02cfc1d64ecc0d80064ea5c238fbe1252a1a199cc
	captain_source_captain_swahili_shoe_left={id=97211346849458,colors=palette({
		{{123,108,94},{"Footwear sole","Footwear sole.018","Woven instep binding.001","Woven instep binding.019"}},
		{{153,134,118},{"Footwear upper","Footwear upper.018"}},
		{{164,144,126},{"Woven instep binding","Woven instep binding.018"}},
	})},
	-- 1690e4f2ec83d8e52051e11e07d2391a9bdb0140a4e308511f732681e6ca2ed7
	captain_source_captain_swahili_shoe_right={id=109375416165490,colors=palette({
		{{123,108,94},{"Footwear sole","Footwear sole.019","Woven instep binding.001","Woven instep binding.021"}},
		{{153,134,118},{"Footwear upper","Footwear upper.019"}},
		{{164,144,126},{"Woven instep binding","Woven instep binding.020"}},
	})},
	-- 43c849692cafdfa731482d90d7ec073a7d075c411724f1af2273b41d2792ead4
	captain_source_captain_sweden_accessory={id=104675776381524,colors=palette({
		{{110,101,89},{"Separate belt pouch","Separate belt pouch.004"}},
		{{137,126,111},{"Pouch flap","Pouch flap.004"}},
	})},
	-- 19cfae66cb9bbe159717a6b61ec92ef737d4181bc63b5046b733fcc227c7db43
	captain_source_captain_sweden_hat={id=87036346954719,colors=palette({
		{{137,126,111},{"Headwear crown","Headwear crown.004"}},
		{{110,101,89},{"Bound headwear band","Bound headwear band.002","Bound headwear band.001","Bound headwear band.003"}},
	})},
	-- 6f58e101bb2974fd98107334ad094ed53014463f443f57f06dc0a96b4d13c105
	captain_source_captain_sweden_shoe_left={id=94120560848204,colors=palette({
		{{110,101,89},{"Footwear sole","Footwear sole.008"}},
		{{137,126,111},{"Footwear upper","Footwear upper.008"}},
		{{147,135,119},{"Woven instep binding","Woven instep binding.008"}},
	})},
	-- 6bf42180cb12d618642ffaed99b249b3da9c388f4274466cb6609d0eb407f7fa
	captain_source_captain_sweden_shoe_right={id=120944292262647,colors=palette({
		{{110,101,89},{"Footwear sole","Footwear sole.009"}},
		{{137,126,111},{"Footwear upper","Footwear upper.009"}},
		{{147,135,119},{"Woven instep binding","Woven instep binding.009"}},
	})},
	-- e67b06f1db795b98ba277c9c56bfe526b94a9eefb5394615d9b841591573a2c4
	captain_source_captain_venice_accessory={id=139303449553430,colors=palette({
		{{135,99,70},{"Separate belt pouch","Separate belt pouch.005"}},
		{{168,124,89},{"Pouch flap","Pouch flap.005"}},
	})},
	-- 85f3dd5c9864302a58118c8b7008f183fa168c81c00120d4889685cb0420affb
	captain_source_captain_venice_hat={id=108286780861707,colors=palette({
		{{135,99,70},{"Separate brim","Separate brim.003"}},
		{{168,124,89},{"Headwear crown","Headwear crown.005"}},
	})},
	-- 9dff6b09e0b183ddcb15a35711a3950a7e7369547ae2ad7368f6fec52452a5ae
	captain_source_captain_venice_shoe_left={id=135184159223624,colors=palette({
		{{135,99,70},{"Footwear sole","Footwear sole.010"}},
		{{168,124,89},{"Footwear upper","Footwear upper.010"}},
		{{179,132,96},{"Woven instep binding","Woven instep binding.010"}},
	})},
	-- 31d14931c180fe824395aebdf9c9e356e3d47e437e45485c4308cff597ffc380
	captain_source_captain_venice_shoe_right={id=93990202918639,colors=palette({
		{{135,99,70},{"Footwear sole","Footwear sole.011"}},
		{{168,124,89},{"Footwear upper","Footwear upper.011"}},
		{{179,132,96},{"Woven instep binding","Woven instep binding.011"}},
	})},
}
function Appearance.restoreFlatColor(part,key,id,fromRGB)
	local src=sources[key]
	local westKey=type(key)=="string" and string.match(key,"^captain_source_[%a_]+_skin[23]?_[mf]$") ~= nil
	local gen=if src then nil elseif westKey then Generated[key.."__asset_"..tostring(id)] else Generated[key]
	if gen then
		-- 등록 번호는 호출 쪽(AssetIds 일치 검사)에서 확인한다. 가져오기 기본 회색/흰색인 조각만 원색으로.
		if not part:IsA("MeshPart") or part.MeshId=="" or part.Transparency>=0.95 then return false end
		local rgb=gen[part.Name:lower()] or gen[(part.Name:lower():gsub("%.%d+$",""))]
		if not rgb or part.TextureID~="" or part.MaterialVariant~="" or part:FindFirstChildOfClass("SurfaceAppearance") then return false end
		local c=part.Color
		local gray=math.abs(c.R-163/255)<0.002 and math.abs(c.G-162/255)<0.002 and math.abs(c.B-165/255)<0.002
		local white=c.R>0.998 and c.G>0.998 and c.B>0.998
		if not (gray or white) then return false end
		part.Color=fromRGB(rgb[1],rgb[2],rgb[3])
		return true
	end
	if not src or id~=src.id or not part:IsA("MeshPart") or part.MeshId=="" or part.Transparency>=0.95 then return false end
	local rgb=src.colors[part.Name:lower()]
	if not rgb or part.TextureID~="" or part.MaterialVariant~="" or part:FindFirstChildOfClass("SurfaceAppearance") then return false end
	local c=part.Color
	local function matches(r,g,b)
		return math.abs(c.R-r/255)<0.5/255 and math.abs(c.G-g/255)<0.5/255 and math.abs(c.B-b/255)<0.5/255
	end
	-- The exact Spanish garment GLB defines every listed fabric color as a flat
	-- material factor. Imports need not use either of the two historic gray/white
	-- defaults. Restore this garment from its own source palette even on those
	-- imports. Other assets keep the existing stricter recovery.
	local neutralEnglandImport=false
	if key=="captain_source_england" then
		-- The approved English parts mapped above are blue, linen or gold.
		-- Recover only neutral imports, without repainting already colored fabric.
		neutralEnglandImport=math.max(c.R,c.G,c.B)-math.min(c.R,c.G,c.B)<=0.035
	end
	if key~="captain_source_spain" and not (neutralEnglandImport or matches(163,162,165) or matches(255,255,255)) then return false end
	part.Color=fromRGB(rgb[1],rgb[2],rgb[3])
	return true
end

-- The shared block body has no authored skin. Without this the captain's head and hands stay the
-- plain gray of the unpainted rig (residents get theirs in Pose.createR15). Same four tones as residents,
-- picked by a stable hash of the saved portrait so the same captain always keeps the same tone.
local SKIN_TONES={{242,205,170},{214,165,125},{176,125,90},{128,88,62}}
local BARE_CLOTH={196,184,160}
local SKIN_PARTS={"Head","LeftHand","RightHand","LeftLowerLeg","RightLowerLeg","LeftFoot","RightFoot"}
local CLOTH_PARTS={"UpperTorso","LowerTorso","LeftUpperArm","RightUpperArm","LeftLowerArm","RightLowerArm","LeftUpperLeg","RightUpperLeg"}
-- [복장 2단계 2026-12-24] 피부 톤은 나라(초상 키 hv2:<나라>:)에 맞는 범위 안에서만 고른다.
-- Studio 조선 선장 촬영에서 해시만으로 가장 짙은 톤이 나와 지역과 맞지 않았다. 범위 밖 나라·형식은 기존 4톤 그대로.
local NATION_TONES={
	korea={1,2}, china={1,2}, japan={1,2},
	england={1,2}, france={1,2}, netherlands={1,2}, sweden={1,2}, venice={1,2}, spain={1,2}, portugal={1,2},
	ottoman={2,3}, new_spain={2,3}, malabar={3,4}, swahili={3,4},
}
function Appearance.skinToneIndex(seed)
	local text=tostring(seed or "")
	local h=0
	for i=1,#text do h=(h*31+string.byte(text,i))%2147483647 end
	local nation=string.match(text,"^hv2:([%w_]+):")
	local allowed=nation and NATION_TONES[nation]
	if allowed then return allowed[h%#allowed+1] end
	return h%#SKIN_TONES+1
end
-- Colors only the rig's own parts. Skin where the body shows through any garment (head, hands, shins,
-- feet); a neutral undyed cloth tone under it so a late or failed garment never leaves a gray body.
-- Returns the tone index and how many parts were painted. Parts that are not there yet are skipped.
function Appearance.paintBody(character,seed,fromRGB)
	if not character or not fromRGB then return 0,0 end
	local index=Appearance.skinToneIndex(seed)
	local skin,painted=SKIN_TONES[index],0
	local function paint(names,rgb)
		for _,name in names do
			local part=character:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				part.Color=fromRGB(rgb[1],rgb[2],rgb[3])
				painted+=1
			end
		end
	end
	paint(SKIN_PARTS,skin)
	paint(CLOTH_PARTS,BARE_CLOTH)
	return index,painted
end

-- Narrow source-exact Ottoman male pilot. Actual run 51538237340 showed gray hands
-- beneath the gold authored cuffs; the exact garment contains no hand mesh.
-- Creator Hub HipToBeSquare reference ZIP SHA256
-- 659373d72d4ef2486daaee4b0ebdda4421b57acf0fd3134b0ec65ab00a61a25f:
-- the authored LeftHand/RightHand have no TextureID/SurfaceAppearance and
-- default RGB 163,162,165. Repair only this default on matching live meshes.
function Appearance.restoreOttomanNativeBareHands(character,people,assetIds,fromRGB)
	local bodyKey="official_hip_to_be_square_hiptobesquare_211e9bb3"
	local garmentKey="captain_source_ottoman_skin3_m"
	if not character or not people or not assetIds or not fromRGB
		or character:GetAttribute("MareOfficialRigJoints")~=52
		or character:GetAttribute("MareOfficialRigSource")~=bodyKey
		or character:GetAttribute("CaptainDesiredSource")~=garmentKey
		or character:GetAttribute("CaptainDesiredAsset")~=114464367942426
		or character:GetAttribute("CaptainResolvedGender")~="male"
		or assetIds["People/"..garmentKey]~=114464367942426
		or assetIds["People/"..bodyKey]~=119583858949353 then return 0,"ROUTE_MISMATCH" end
	local portrait=character:GetAttribute("CaptainDesiredPortrait")
	local tone=character:GetAttribute("CaptainSkinTone")
	if type(portrait)~="string" or not portrait:match("^hv2:ottoman:0[456]$")
		or type(tone)~="number" or not SKIN_TONES[tone]
		or Appearance.skinToneIndex(portrait)~=tone then return 0,"PALETTE_NOT_CURRENT" end
	local source=people:FindFirstChild(bodyKey)
	if not source or not source:IsA("Model") then return 0,"BODY_SOURCE_MISSING" end
	local rgb=SKIN_TONES[tone]
	local target=fromRGB(rgb[1],rgb[2],rgb[3])
	local default=fromRGB(163,162,165)
	local function sameColor(a,b)
		return math.abs(a.R-b.R)<0.5/255 and math.abs(a.G-b.G)<0.5/255 and math.abs(a.B-b.B)<0.5/255
	end
	local function originalUntextured(part,id)
		if not part or not part:IsA("MeshPart") or part.MeshId:match("%d+$")~=id
			or part.TextureID~="" or part.MaterialVariant~=""
			or part:FindFirstChildOfClass("SurfaceAppearance") then return false end
		for _,d in part:GetDescendants() do
			if d:IsA("Decal") or d:IsA("Texture") or d:IsA("SurfaceAppearance") then return false end
		end
		return true
	end
	local changed=0
	local receipt={}
	for _,row in {{"LeftHand","127333897977678"},{"RightHand","129847514819721"}} do
		local name,id=row[1],row[2]
		local live=character:FindFirstChild(name)
		local original=source:FindFirstChild(name,true)
		local result="SOURCE_OR_LIVE_DIFFERENT"
		if originalUntextured(original,id) and sameColor(original.Color,default)
			and originalUntextured(live,id) and live.Transparency<.95 and live.LocalTransparencyModifier<.95 then
			if sameColor(live.Color,default) then
				live.Color=target
				changed+=1
				result="SOURCE_DEFAULT_RESTORED"
			elseif sameColor(live.Color,target) then result="ALREADY_PALETTE"
			else result="OTHER_COLOR_PRESERVED" end
		end
		table.insert(receipt,name..":"..result)
	end
	return changed,table.concat(receipt,"|")
end

-- Roblox may parent an Accessory without connecting it. A real matching Attachment creates an AccessoryWeld
-- inside the Handle. Trust only a linkage to this same current character, not a stale source template weld.
function Appearance.isAttached(accessory,character)
	local handle=accessory and accessory:FindFirstChild("Handle")
	if not handle or accessory.Parent~=character then return false end
	local weld=handle:FindFirstChild("AccessoryWeld")
	if not weld or not weld:IsA("Weld") then return false end
	local target=if weld.Part0==handle then weld.Part1 elseif weld.Part1==handle then weld.Part0 else nil
	return target~=nil and target.Parent==character and target:IsA("BasePart")
end

local retryDelays={0.20,0.8,2,4}
function Appearance.newQueue(defer,delay,isCurrent,tryAppearance)
	local entries=setmetatable({},{__mode="k"})
	local function current(player,work)
		return entries[player]==work and isCurrent(player,work.character)
	end
	local function execute(player,work)
		work.queued=false
		if not current(player,work) then return end
		local verdict=tryAppearance(player,work.character)
		if not current(player,work) then return end
		if verdict~="RIG_PENDING" and verdict~="OUTFIT_PENDING" then
			work.attempts=0
			return
		end
		work.attempts+=1
		local interval=retryDelays[work.attempts]
		if not interval then return end
		work.ticket+=1
		local ticket=work.ticket
		delay(interval,function()
			if current(player,work) and work.ticket==ticket then execute(player,work) end
		end)
	end
	local function request(player,character)
		if not character or not isCurrent(player,character) then return end
		local work=entries[player]
		if not work or work.character~=character then
			work={character=character,queued=false,attempts=0,ticket=0}
			entries[player]=work
		end
		if work.queued then return end
		-- A genuinely new spawn/appearance/registered shelf event may wake a failed fit once more.
		if work.attempts>#retryDelays then work.attempts=0 end
		work.ticket+=1
		work.queued=true
		defer(function() execute(player,work) end)
	end
	local function cancel(player,character)
		local work=entries[player]
		if work and (not character or work.character==character) then entries[player]=nil end
	end
	return {request=request,cancel=cancel}
end
return Appearance
