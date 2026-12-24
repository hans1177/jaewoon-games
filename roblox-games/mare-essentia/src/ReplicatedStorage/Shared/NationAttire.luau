--!strict
-- [나라별 주민 복식 팔레트 2026-12-23] ChatGPT 고증 [결과 3] (#20742 댓글 7978004261). 1517 초기형, 15국 × 3계층 × 남녀.
-- 근사 제작색(측정 견본 아님). 같은 문화권(iberia·nordic 등)을 쓰는 나라도 서로 다르게 보이게 겉옷·바지·모자색만 정한다.
-- hat: cap/bonnet/plume/wide/none 등 분류. 실제 모자 메시는 기존 Pose 경로가 정한다(여기선 색만 쓴다).
local N = {}

N.Palette = {
	england = {
		commoner = {
			m = { outer = { "#75614D", "#7D7770", "#46594D" }, lower = { "#554535", "#77726B" }, hat = "cap", hatColors = { "#594C42", "#454545" } },
			f = { outer = { "#9A8A75", "#747A79", "#385A68" }, lower = { "#5D4C3D", "#77685A" }, hat = "bonnet", hatColors = { "#E4DCC8", "#C9BDA5" } },
		},
		merchant = {
			m = { outer = { "#343130", "#405167", "#72564B" }, lower = { "#34302D", "#4D5357" }, hat = "cap", hatColors = { "#302F2B", "#554939" } },
			f = { outer = { "#4C515B", "#754C54", "#53665D" }, lower = { "#353638", "#6F6154" }, hat = "bonnet", hatColors = { "#DDD3BE", "#3C3532" } },
		},
		elite = {
			m = { outer = { "#2F323A", "#723C39", "#284E52", "#795D36" }, lower = { "#2D2930", "#574532" }, hat = "plume", hatColors = { "#252329", "#69503D" } },
			f = { outer = { "#6F3946", "#34556E", "#52623F", "#9D784F" }, lower = { "#49303B", "#735848" }, hat = "bonnet", hatColors = { "#E7D9BE", "#4C3635" } },
		},
	},
	netherlands = {
		commoner = {
			m = { outer = { "#756552", "#5D6464", "#586B55" }, lower = { "#655749", "#77716A" }, hat = "cap", hatColors = { "#514B40", "#736B60" } },
			f = { outer = { "#8B794F", "#596F77", "#A18A6B" }, lower = { "#615446", "#4B585F" }, hat = "bonnet", hatColors = { "#E9E0CC", "#C5BBA7" } },
		},
		merchant = {
			m = { outer = { "#3D3A35", "#52575A", "#5C4B42" }, lower = { "#363533", "#504B43" }, hat = "cap", hatColors = { "#2E2D29", "#544B40" } },
			f = { outer = { "#494340", "#52646F", "#846B54" }, lower = { "#3E3937", "#5C5750" }, hat = "bonnet", hatColors = { "#E8DEC8", "#3E3735" } },
		},
		elite = {
			m = { outer = { "#2E2B2B", "#474D51", "#583D43", "#6B5947" }, lower = { "#29282A", "#424244" }, hat = "wide", hatColors = { "#292827", "#50443A" } },
			f = { outer = { "#373134", "#564451", "#38505B", "#746451" }, lower = { "#343032", "#51453A" }, hat = "bonnet", hatColors = { "#E6D9C0", "#352F30" } },
		},
	},
	france = {
		commoner = {
			m = { outer = { "#7A6553", "#76736A", "#52645F" }, lower = { "#534334", "#777269" }, hat = "cap", hatColors = { "#6A5D4B", "#444846" } },
			f = { outer = { "#8C765F", "#657B82", "#9E896C" }, lower = { "#6A533F", "#5B6464" }, hat = "bonnet", hatColors = { "#E6DCC6", "#CBBDA6" } },
		},
		merchant = {
			m = { outer = { "#485363", "#6D454A", "#61584B" }, lower = { "#373D44", "#51483C" }, hat = "cap", hatColors = { "#37343A", "#615444" } },
			f = { outer = { "#536B74", "#7D5460", "#776549" }, lower = { "#434650", "#685744" }, hat = "bonnet", hatColors = { "#E5D9C0", "#504437" } },
		},
		elite = {
			m = { outer = { "#39496E", "#843F4A", "#72604A", "#435A50" }, lower = { "#333842", "#6C5644" }, hat = "plume", hatColors = { "#34313D", "#6F5145" } },
			f = { outer = { "#6B445E", "#884A46", "#436C75", "#C19A66" }, lower = { "#55364C", "#72604F" }, hat = "bonnet", hatColors = { "#E8D8B8", "#654451" } },
		},
	},
	portugal = {
		commoner = {
			m = { outer = { "#79664F", "#5A6F76", "#756F61" }, lower = { "#58483B", "#67675B" }, hat = "cap", hatColors = { "#62533F", "#44413A" } },
			f = { outer = { "#89775D", "#6B747D", "#A39176" }, lower = { "#6B5745", "#595851" }, hat = "bonnet", hatColors = { "#DFD3B8", "#C7B9A1" } },
		},
		merchant = {
			m = { outer = { "#3D3834", "#495A64", "#76504A" }, lower = { "#37322E", "#51473D" }, hat = "cap", hatColors = { "#302E2C", "#5A4C3B" } },
			f = { outer = { "#514A48", "#596C77", "#835450" }, lower = { "#433B38", "#6B5750" }, hat = "bonnet", hatColors = { "#DECFB6", "#4D3C34" } },
		},
		elite = {
			m = { outer = { "#2E292D", "#653E42", "#35576D", "#8A704B" }, lower = { "#2E2A2D", "#50453B" }, hat = "plume", hatColors = { "#2D2728", "#6F4F36" } },
			f = { outer = { "#46353B", "#86504D", "#3E6679", "#A78355" }, lower = { "#373035", "#734E43" }, hat = "bonnet", hatColors = { "#E4D1B0", "#453B34" } },
		},
	},
	spain = {
		commoner = {
			m = { outer = { "#78624C", "#777368", "#605C4E" }, lower = { "#534638", "#696354" }, hat = "cap", hatColors = { "#5A4D3D", "#48443D" } },
			f = { outer = { "#8C775E", "#93846D", "#5B6C73" }, lower = { "#675340", "#51585A" }, hat = "bonnet", hatColors = { "#E6DBBA", "#C5B598" } },
		},
		merchant = {
			m = { outer = { "#3D3431", "#5D4C3C", "#60464D" }, lower = { "#302F2D", "#554538" }, hat = "cap", hatColors = { "#292725", "#554034" } },
			f = { outer = { "#403537", "#74514A", "#536471" }, lower = { "#352F31", "#665044" }, hat = "bonnet", hatColors = { "#DBCBAE", "#45342C" } },
		},
		elite = {
			m = { outer = { "#27262A", "#563738", "#6F4E3F", "#4C5661" }, lower = { "#27262A", "#44352E" }, hat = "plume", hatColors = { "#282729", "#6C5036" } },
			f = { outer = { "#2B282D", "#6F3945", "#3D536B", "#A58252" }, lower = { "#30262D", "#624335" }, hat = "bonnet", hatColors = { "#E0CAA4", "#352D2E" } },
		},
	},
	venice = {
		commoner = {
			m = { outer = { "#886A53", "#9A604A", "#717A58" }, lower = { "#64503B", "#576047" }, hat = "cap", hatColors = { "#6D5341", "#434735" } },
			f = { outer = { "#9D8061", "#758161", "#B08B61" }, lower = { "#765548", "#66634B" }, hat = "bonnet", hatColors = { "#E5D6B7", "#C6B59A" } },
		},
		merchant = {
			m = { outer = { "#403A34", "#574C47", "#6A5950" }, lower = { "#3B3630", "#4E4941" }, hat = "cap", hatColors = { "#2F2C29", "#5B4D40" } },
			f = { outer = { "#66706B", "#824D48", "#9A7852" }, lower = { "#4C4E47", "#6D5140" }, hat = "bonnet", hatColors = { "#E2CEAC", "#514134" } },
		},
		elite = {
			m = { outer = { "#393233", "#794044", "#5B5264", "#95713E" }, lower = { "#362D31", "#594B3D" }, hat = "cap", hatColors = { "#26262B", "#514637" } },
			f = { outer = { "#9E5E4B", "#4F6972", "#79576F", "#B69558" }, lower = { "#754940", "#61504F" }, hat = "none", hatColors = { "#E0CAA2", "#6F493A" } },
		},
	},
	sweden = {
		commoner = {
			m = { outer = { "#756B59", "#77756B", "#52647B" }, lower = { "#554C40", "#686B66" }, hat = "cap", hatColors = { "#6E5E4F", "#4C5658" } },
			f = { outer = { "#97836A", "#757D6C", "#8C665B" }, lower = { "#675747", "#67716A" }, hat = "bonnet", hatColors = { "#E7DECA", "#C7BCA8" } },
		},
		merchant = {
			m = { outer = { "#4A5563", "#655747", "#72504E" }, lower = { "#3E4751", "#554B3C" }, hat = "cap", hatColors = { "#413F3B", "#6C604D" } },
			f = { outer = { "#5D6D71", "#795650", "#8C7C61" }, lower = { "#4D5657", "#68564A" }, hat = "bonnet", hatColors = { "#E5DAC2", "#524D47" } },
		},
		elite = {
			m = { outer = { "#394A62", "#723F42", "#4A594D", "#846B44" }, lower = { "#343D46", "#524737" }, hat = "plume", hatColors = { "#33343A", "#5E5142" } },
			f = { outer = { "#526476", "#7D484D", "#72644C", "#A78B63" }, lower = { "#495260", "#654347" }, hat = "bonnet", hatColors = { "#E5D3B2", "#675549" } },
		},
	},
	denmark = {
		commoner = {
			m = { outer = { "#7F6E57", "#777775", "#586B77" }, lower = { "#5B5143", "#636866" }, hat = "cap", hatColors = { "#696254", "#45545B" } },
			f = { outer = { "#947F65", "#747B70", "#9B7063" }, lower = { "#6B5745", "#637373" }, hat = "bonnet", hatColors = { "#E8DECB", "#CBBBA6" } },
		},
		merchant = {
			m = { outer = { "#414749", "#655A50", "#4F6173" }, lower = { "#373B3B", "#50483D" }, hat = "cap", hatColors = { "#302F2F", "#5D5244" } },
			f = { outer = { "#58656D", "#704B51", "#87735A" }, lower = { "#44494D", "#695243" }, hat = "bonnet", hatColors = { "#E1D5BE", "#4F403A" } },
		},
		elite = {
			m = { outer = { "#302D2F", "#674147", "#526375", "#8D7148" }, lower = { "#2C2C30", "#51443B" }, hat = "plume", hatColors = { "#292929", "#685638" } },
			f = { outer = { "#4A3C45", "#75484D", "#53697C", "#B09065" }, lower = { "#3D303A", "#684D43" }, hat = "bonnet", hatColors = { "#E5D1AE", "#473A35" } },
		},
	},
	ottoman = {
		commoner = {
			m = { outer = { "#AD997A", "#667D82", "#9A6953" }, lower = { "#70583E", "#5E6768" }, hat = "cap", hatColors = { "#D8C9AC", "#B69F7B" } },
			f = { outer = { "#9A7765", "#6F9390", "#C3A47F" }, lower = { "#755B55", "#657571" }, hat = "bonnet", hatColors = { "#E6D9C0", "#B7A185" } },
		},
		merchant = {
			m = { outer = { "#963F43", "#3F6679", "#A48045", "#4D745B" }, lower = { "#514B41", "#594B5B" }, hat = "turban", hatColors = { "#E8DCC2", "#B6A481" } },
			f = { outer = { "#A45657", "#527A80", "#B29352" }, lower = { "#73544D", "#576E6F" }, hat = "bonnet", hatColors = { "#E6D5B3", "#9E6A59" } },
		},
		elite = {
			m = { outer = { "#9A383B", "#335B72", "#547B60", "#C29C4F" }, lower = { "#47393A", "#5B5C48" }, hat = "turban", hatColors = { "#EFE3D0", "#E0C69B" } },
			f = { outer = { "#B45359", "#557D84", "#81608A", "#C7A45F" }, lower = { "#6E3E52", "#646C75" }, hat = "bonnet", hatColors = { "#E8DCC5", "#A57658" } },
		},
	},
	swahili = {
		commoner = {
			m = { outer = { "#D5C9AE", "#B79E71", "#718D93" }, lower = { "#B9A98C", "#7D7770" }, hat = "cap", hatColors = { "#DDD0B3", "#A18C6A" } },
			f = { outer = { "#E0D0B2", "#8FA5A0", "#B78253" }, lower = { "#B7A48A", "#6B8D88" }, hat = "none", hatColors = { "#D5C5A7", "#7B7062" } },
		},
		merchant = {
			m = { outer = { "#E4DCC6", "#698796", "#B58751", "#9C6B4A" }, lower = { "#D0BE9C", "#6F8B93" }, hat = "cap", hatColors = { "#E4D7BD", "#AA926C" } },
			f = { outer = { "#D9CAAF", "#58888D", "#C08A5F", "#9A6451" }, lower = { "#C3B092", "#927A5E" }, hat = "bonnet", hatColors = { "#DDD1B4", "#B48768" } },
		},
		elite = {
			m = { outer = { "#DAD2B9", "#356D75", "#A55D43", "#C39854" }, lower = { "#BCA784", "#567B7C" }, hat = "turban", hatColors = { "#E3D7BA", "#C3AC83" } },
			f = { outer = { "#B87B49", "#4E8586", "#A95052", "#D3BC7A" }, lower = { "#9E7251", "#6D8783" }, hat = "bonnet", hatColors = { "#E4D4B2", "#A27556" } },
		},
	},
	malabar = {
		commoner = {
			m = { outer = { "#E2D6BD", "#BEAD8F", "#84918B" }, lower = { "#D4C4A4", "#B9AA91" }, hat = "none", hatColors = { "#D9CBB0", "#AEA48D" } },
			f = { outer = { "#DCCEB0", "#D5B58A", "#9BAA99" }, lower = { "#C9B895", "#B2A17F" }, hat = "none", hatColors = { "#D9CEB4", "#AEA08B" } },
		},
		merchant = {
			m = { outer = { "#E2D2AE", "#B98F55", "#6E8C89" }, lower = { "#C8B589", "#A6A38C" }, hat = "turban", hatColors = { "#DED2B4", "#B29060" } },
			f = { outer = { "#D6BD94", "#C17A57", "#78A09A" }, lower = { "#C0A583", "#8E9C8B" }, hat = "none", hatColors = { "#DED0B1", "#B39B7A" } },
		},
		elite = {
			m = { outer = { "#E9D9B7", "#BB934D", "#95444A", "#658C80" }, lower = { "#D4BF96", "#B19B71" }, hat = "turban", hatColors = { "#E6D4AD", "#BA934E" } },
			f = { outer = { "#DCCA9A", "#B86F52", "#8E565D", "#709990" }, lower = { "#D1B789", "#917F63" }, hat = "none", hatColors = { "#E0CDA5", "#B1966A" } },
		},
	},
	china = {
		commoner = {
			m = { outer = { "#657A88", "#8C8372", "#666A57" }, lower = { "#5F6262", "#80735D" }, hat = "cap", hatColors = { "#464845", "#706658" } },
			f = { outer = { "#8C9BA0", "#C4AFA0", "#9BA994" }, lower = { "#807D79", "#868B72" }, hat = "none", hatColors = { "#746B60", "#B2A598" } },
		},
		merchant = {
			m = { outer = { "#52697A", "#6D7772", "#826353" }, lower = { "#515C61", "#6C5E50" }, hat = "cap", hatColors = { "#303E47", "#625344" } },
			f = { outer = { "#718F98", "#B98D80", "#879C80" }, lower = { "#586E71", "#8A776B" }, hat = "none", hatColors = { "#76604F", "#A68F7B" } },
		},
		elite = {
			m = { outer = { "#556F86", "#6F3E45", "#415F57", "#9E784E" }, lower = { "#4D5A65", "#68534A" }, hat = "guanmao", hatColors = { "#27272A", "#35333A" } },
			f = { outer = { "#8F5459", "#648C91", "#B58C5B", "#75856A" }, lower = { "#754857", "#6E7270" }, hat = "none", hatColors = { "#83624B", "#B38F69" } },
		},
	},
	korea = {
		commoner = {
			m = { outer = { "#E0DCCD", "#C9C6B7", "#A8B9BC" }, lower = { "#D4CEB8", "#B9BCB6" }, hat = "straw", hatColors = { "#BFB18F", "#9C8865" } },
			f = { outer = { "#E1DDCA", "#C6D2C1", "#C9BEC1" }, lower = { "#D2CBB8", "#A2B5AE" }, hat = "none", hatColors = { "#B5A78C", "#6B6156" } },
		},
		merchant = {
			m = { outer = { "#CDD2BF", "#8EAAB4", "#B6B195" }, lower = { "#C6C5B3", "#9CA6A4" }, hat = "gat", hatColors = { "#3B3632", "#554A3C" } },
			f = { outer = { "#C3D0C0", "#A7B8C5", "#D2B8AD" }, lower = { "#91A9A7", "#C4B6A4" }, hat = "none", hatColors = { "#6B5E54", "#B8A589" } },
		},
		elite = {
			m = { outer = { "#A4B7AB", "#658F9F", "#546C84", "#9D7965" }, lower = { "#C5C2AD", "#778C92" }, hat = "guanmao", hatColors = { "#29292D", "#3C383A" } },
			f = { outer = { "#B3C4AE", "#7E9CA7", "#B78D89", "#C6AA7C" }, lower = { "#839F9B", "#B18F8B" }, hat = "none", hatColors = { "#6B5549", "#AE8D68" } },
		},
	},
	japan = {
		commoner = {
			m = { outer = { "#475977", "#745E4C", "#86907A" }, lower = { "#565A56", "#655444" }, hat = "kasa", hatColors = { "#C6B18A", "#A28B67" } },
			f = { outer = { "#7A8792", "#A68B70", "#8E9980" }, lower = { "#5D6563", "#786B52" }, hat = "none", hatColors = { "#524F47", "#A08A6C" } },
		},
		merchant = {
			m = { outer = { "#3F516C", "#805E4D", "#927B56" }, lower = { "#3F494B", "#61574B" }, hat = "kasa", hatColors = { "#BCA47B", "#8B7454" } },
			f = { outer = { "#71879B", "#A27A64", "#8C9A7F" }, lower = { "#5B6872", "#78634C" }, hat = "none", hatColors = { "#514840", "#9B7755" } },
		},
		elite = {
			m = { outer = { "#344B63", "#79544A", "#667B64", "#9C774C" }, lower = { "#303E4D", "#625346" }, hat = "none", hatColors = { "#4E443A", "#8D7755" } },
			f = { outer = { "#657F91", "#A76958", "#93866B", "#B39C70" }, lower = { "#5C6573", "#806151" }, hat = "none", hatColors = { "#5D4639", "#9D7852" } },
		},
	},
	new_spain = {
		commoner = {
			m = { outer = { "#D2C8AA", "#B8A27A", "#B57D56" }, lower = { "#BCA78A", "#897A63" }, hat = "none", hatColors = { "#B4A07C", "#7C6D56" } },
			f = { outer = { "#DACBAD", "#BC8D68", "#77958E" }, lower = { "#AC8567", "#7E928A" }, hat = "none", hatColors = { "#9E8B6E", "#685F52" } },
		},
		merchant = {
			m = { outer = { "#D7C6A1", "#738D91", "#B16C4D", "#C09655" }, lower = { "#C0AB84", "#877C68" }, hat = "none", hatColors = { "#BBA07A", "#78654D" } },
			f = { outer = { "#D7C4A4", "#9B5851", "#58868B", "#C59D67" }, lower = { "#9A6F52", "#687E74" }, hat = "none", hatColors = { "#AC8961", "#745B49" } },
		},
		elite = {
			m = { outer = { "#CFBE94", "#8E4C47", "#456E7D", "#B78C4D" }, lower = { "#B3A17B", "#735B49" }, hat = "none", hatColors = { "#AC895D", "#705843" } },
			f = { outer = { "#CDBA99", "#B06652", "#688D8A", "#C7A065" }, lower = { "#8E5850", "#79958A" }, hat = "none", hatColors = { "#AC8159", "#755B47" } },
		},
	},
}

-- 섬 영토는 본국 팔레트를 쓴다.
N.ALIAS = { madeira = "portugal", azores = "portugal" }

local ELITE = { official = true, banker = true, noble = true, governor = true, scholar = true, royal = true, lord = true, harbor_master = true }
local MERCHANT = { merchant = true, trader = true, shopkeeper = true, innkeeper = true, tavern = true, craftsman = true, guild = true, broker = true }

function N.classFor(profession: string?): string
	local p = string.lower(profession or "")
	if ELITE[p] or string.find(p, "royal", 1, true) or string.find(p, "official", 1, true) then return "elite" end
	if MERCHANT[p] or string.find(p, "merchant", 1, true) then return "merchant" end
	return "commoner"
end

-- country(Ports.country) · 직업 · 성별 · 해시 → 겉옷/바지/모자색 hex. 해당 나라가 없으면 nil.
function N.pick(country: string?, profession: string?, female: boolean, hash: number): any
	local key = country and (N.ALIAS[country] or country)
	local nat = key and (N.Palette :: any)[key]
	if not nat then return nil end
	local row = nat[N.classFor(profession)][if female then "f" else "m"]
	local h = math.abs(math.floor(hash))
	return {
		outer = row.outer[(h // 7) % #row.outer + 1],
		lower = row.lower[(h // 11) % #row.lower + 1],
		hat = row.hat,
		hatColor = row.hatColors[(h // 17) % #row.hatColors + 1],
	}
end

-- [1517 headwear/hair research: #20742] 15 nations, 3 classes, 2 sexes.
-- Asset names are existing People/ keys without prefix. Candidates are descriptions, not IDs.
type HeadRow = {hat: string, hair: string, hatAsset: string?, hairAsset: string?, hatCandidate: string?, hairCandidate: string?}
local function head(hat: string, hair: string, ha: string?, hr: string?, hc: string?, rc: string?): HeadRow
	return {hat=hat, hair=hair, hatAsset=ha, hairAsset=hr, hatCandidate=hc, hairCandidate=rc}
end
-- The following templates are immutable; headwear() always returns a clone.
local function europe(m: HeadRow, f: HeadRow, em: HeadRow, ef: HeadRow): any
	return {commoner={m=m,f=f}, merchant={m=m,f=f}, elite={m=em,f=ef}}
end
local function cap(hair: string, asset: string): HeadRow
	return head("cap",hair,nil,asset,"low round felt cap (1517)")
end
local function coif(hair: string, asset: string, style: string?): HeadRow
	return head("bonnet",hair,nil,asset,style or "plain linen coif (not mob cap)")
end
local function plume(hair: string, asset: string): HeadRow
	return head("plume",hair,nil,asset,"flat Renaissance feathered bonnet; existing acc_feather_hat silhouette unverified")
end
local short = "hair_simpleparted"
local bun = "hair_low_bun"
local crown = "hair_braided_crown"
local hm = "hair_hanse_male"
local hf = "hair_hanse_female"
local im = "hair_iberia_male"
local iw = "hair_iberia_female"
local vm = "hair_italy_male"
local vf = "hair_italy_female"
local HEAD1517: {[string]: any} = {
	england=europe(cap("short",short),coif("low_bun",bun),plume("short",short),coif("low_bun",bun,"early English gable hood")),
	netherlands=europe(cap("neck_length",hm),coif("braided_bun",hf),head("wide","neck_length",nil,hm,"low broad felt hat"),coif("braided_bun",hf,"Burgundian-style hood")),
	france=europe(cap("short",short),coif("low_bun",bun),plume("short",short),coif("braided_bun",crown,"early French hood")),
	portugal=europe(cap("short",im),coif("low_bun",iw),plume("short",im),coif("low_bun",iw,"Iberian cloth head covering")),
	spain=europe(cap("short",im),coif("low_bun",iw),plume("short",im),coif("low_bun",iw,"early Iberian toca / coif")),
	venice=europe(cap("short_curled",vm),coif("braided_bun",vf),head("cap","short_curled",nil,vm,"black Venetian bonnet"),head("none","braided_bun",nil,vf)),
	sweden=europe(cap("short",short),coif("low_bun",bun),plume("short",short),coif("low_bun",bun,"northern European cloth hood")),
	denmark=europe(cap("short",short),coif("low_bun",bun),plume("short",short),coif("low_bun",bun,"northern European cloth hood")),
	ottoman={
		commoner={m=head("cap","cropped",nil,"hair_ottoman_male","small cloth cap"),f=head("headscarf","low_braid",nil,"hair_ottoman_female","Ottoman cloth veil")},
		merchant={m=head("turban","cropped","acc_ottoman_turban","hair_ottoman_male"),f=head("headscarf","low_braid",nil,"hair_ottoman_female","Ottoman cloth veil")},
		elite={m=head("turban","cropped","acc_ottoman_turban","hair_ottoman_male"),f=head("headscarf","low_braid",nil,"hair_ottoman_female","Ottoman court head covering")},
	},
	swahili={
		commoner={m=head("none","short_coils",nil,"hair_swahili_male"),f=head("none","braided_bun",nil,nil,nil,"local braided hair; existing hair_swahili_female period fit uncertain")},
		merchant={m=head("cap","short_coils",nil,"hair_swahili_male","early coast cloth cap; existing acc_swahili_kofia silhouette unverified"),f=head("headscarf","braided_bun",nil,nil,"local cloth wrap","local braided hair")},
		elite={m=head("cap","short_coils",nil,"hair_swahili_male","early coast cloth cap; not generic Ottoman turban"),f=head("headscarf","braided_bun",nil,nil,"local cloth wrap","local braided hair")},
	},
	malabar={
		commoner={m=head("none","short",nil,"hair_malabar_male"),f=head("none","low_bun",nil,bun)},
		merchant={m=head("none","short",nil,"hair_malabar_male"),f=head("none","low_bun",nil,bun)},
		elite={m=head("none","topknot",nil,nil,nil,"Malabar tied crown hair; not universal turban"),f=head("none","low_bun",nil,"hair_malabar_female")},
	},
	china={
		commoner={m=head("cap","topknot",nil,nil,"Ming cloth cap","Ming full-scalp topknot"),f=head("none","updo",nil,"hair_china_female")},
		merchant={m=head("cap","topknot",nil,nil,"Ming merchant cloth cap","Ming full-scalp topknot"),f=head("none","updo",nil,"hair_china_female")},
		elite={m=head("cap","topknot",nil,nil,"Ming nonofficial scholar hat","Ming full-scalp topknot"),f=head("none","updo",nil,"hair_china_female")},
	},
	korea={
		commoner={m=head("sakkat","sangtu","acc_korea_sakkat","hair_korea_male"),f=head("none","jjok",nil,"hair_korea_female")},
		merchant={m=head("gat","sangtu",nil,"hair_korea_male","early low/narrow gat; existing acc_korea_gat shape unverified"),f=head("none","jjok",nil,"hair_korea_female")},
		elite={m=head("gat","sangtu",nil,"hair_korea_male","early low/narrow gat"),f=head("none","jjok",nil,"hair_korea_female")},
	},
	japan={
		commoner={m=head("kasa","tied","acc_japan_kasa",nil,nil,"early Muromachi tied hair"),f=head("none","tied_long",nil,nil,nil,"Muromachi tied long hair, not Shimada")},
		merchant={m=head("kasa","tied","acc_japan_kasa",nil,nil,"early Muromachi tied hair"),f=head("none","tied_long",nil,nil,nil,"Muromachi tied long hair, not Shimada")},
		elite={m=head("none","tied",nil,nil,nil,"Muromachi tied hair; warrior-specific form only when known"),f=head("none","tied_long",nil,nil,nil,"Muromachi tied long hair, not Shimada")},
	},
	new_spain={
		commoner={m=head("none","short",nil,nil,nil,"local Nahua short/cropped hair"),f=head("none","nahua_tied",nil,nil,nil,"local Nahua tied hair")},
		merchant={m=head("none","short",nil,nil,nil,"local Nahua short/cropped hair"),f=head("none","nahua_tied",nil,nil,nil,"local Nahua tied hair")},
		elite={m=head("none","nahua_tied",nil,nil,nil,"local Nahua rank-specific hair"),f=head("none","nahua_tied",nil,nil,nil,"local Nahua rank-specific hair")},
	},
}
-- Hard era denials, not a whitelist. For prefixed asset keys accept People/ and strip it.
local NEVER: {[string]: boolean} = {knit=true, sailorcap=true, baseballcap=true, beanie=true, fez=true, sombrero=true, acc_modern_knit=true, acc_modern_sailorcap=true, acc_ottoman_fez=true}
local MIN_YEAR: {[string]: number} = {tricorn=1680, acc_europe_tricorn=1680, bicorne=1790, hair_france_male=1660, hair_france_female=1680, hair_court_curls=1660, hair_britain_male=1650, hair_japan_female=1650, hair_japan_male=1600, hair_china_male=1645}
local function yearValue(year: number?): number
	if type(year) ~= "number" or year ~= year or year == math.huge or year == -math.huge then return 1517 end
	return math.floor(year)
end
function N.isEraAllowed(country: string?, year: number?, asset: string?): boolean
	if type(asset) ~= "string" or asset == "" then return false end
	local key = string.lower(asset):gsub("^people/", "")
	-- Age variants inherit the historical era of their base asset.
	key = key:gsub("_old$", ""):gsub("_child$", "")
	local nation = if type(country) == "string" then ((N.ALIAS :: any)[country] or country) else nil
	local y = yearValue(year)
	if NEVER[key] or (MIN_YEAR[key] and y < MIN_YEAR[key]) then return false end
	if key == "acc_china_guanmao" and (nation ~= "china" or y >= 1645) then return false end
	if key == "hair_china_male" and nation ~= "china" then return false end
	if nation == "new_spain" and y < 1519 and (key == "hair_colonial_male" or key == "hair_colonial_female") then return false end
	return true
end
-- Only the new headwear resolver uses job overrides; the existing palette/classFor stays byte-identical.
local JOB_COMMON: {[string]: boolean} = {
	sailor=true, boatswain=true, fisher=true, docker=true, laborer=true, farmer=true, herder=true,
	craftsman=true, tailor=true, baker=true, smith=true, carpenter=true, shipwright=true, industry_artisan=true,
	construction_foreman=true, construction_carpenter=true, construction_mason=true, construction_porter=true,
	construction_worker=true, guard=true, royal_guard=true, royal_gate_guard=true, royal_ceremonial_guard=true,
	royal_light_cavalry=true, royal_servant=true, royal_messenger=true, royal_stablehand=true, royal_gardener=true,
	teacher=true, clerk=true,
}
local function headClass(profession: string): string
	if JOB_COMMON[profession] then return "commoner" end
	if profession == "banker" then return "merchant" end
	return N.classFor(profession)
end

export type HeadOptions = {age: string?, married: boolean?, winter: boolean?, outdoors: boolean?, muslim: boolean?, warrior: boolean?, spanishSettler: boolean?}
-- Default year is 1517. Conservative initial-period design, not a claim that fashion never changed.
-- Unspecified ethnicity/religion/marital status never grants a restricted headwear choice.
function N.headwear(country: string?, profession: string?, female: boolean, year: number?, options: HeadOptions?): HeadRow?
	if type(country) ~= "string" or type(female) ~= "boolean" then return nil end
	local key = (N.ALIAS :: any)[country] or country
	local y = yearValue(year)
	local nation = HEAD1517[key]
	if not nation or y < 1500 or y > 1700 then return nil end
	local opt: HeadOptions = options or {}
	local p = string.lower(profession or "")
	local job = headClass(p)
	local sex = if female then "f" else "m"
	local row: HeadRow = table.clone(nation[job][sex])
	local worker = JOB_COMMON[p] == true and p ~= "guard" and not string.find(p,"guard",1,true)
		and p ~= "royal_light_cavalry" and p ~= "teacher" and p ~= "clerk"
	local official = p == "official" or p == "governor" or p == "harbor_master" or p == "royal_administrator"
	local nordic = key == "sweden" or key == "denmark"
	if key == "china" then
		if not female and official and y < 1645 and opt.age ~= "child" then row.hat="guanmao"; row.hatAsset="acc_china_guanmao"; row.hatCandidate=nil end
		if y >= 1645 then row.hat="none"; row.hatAsset=nil; row.hatCandidate="post-1645 Qing / surviving Ming community distinction required"; row.hairAsset=nil; row.hairCandidate="community-specific Qing/Ming style required" end
	elseif key == "korea" then
		if not female and official then row.hat="samogwan"; row.hatAsset=nil; row.hatCandidate="Joseon samo, not Chinese guanmao" end
		if worker and opt.outdoors ~= false then row.hat="sakkat"; row.hatAsset="acc_korea_sakkat"; row.hatCandidate=nil end
		if opt.married == false then row.hair="braid"; row.hairAsset=nil; row.hairCandidate="Joseon unmarried braid" end
	elseif key == "japan" then
		if worker and opt.outdoors ~= false then row.hat="kasa"; row.hatAsset="acc_japan_kasa"; row.hatCandidate=nil end
		if not female and opt.warrior == true then row.hair="early_warrior_tie"; row.hairCandidate="Muromachi early warrior tie, not universal Edo chonmage" end
	elseif key == "malabar" and not female and opt.muslim == true and job == "merchant" then
		row.hat="turban"; row.hatAsset="acc_malabar_turban"; row.hatCandidate=nil
	elseif key == "ottoman" and not female and opt.muslim ~= true then
		-- Do not infer a person's religion from the port. Preserve regional turban as a candidate only.
		if opt.muslim == false then
			row.hat="cap"; row.hatAsset=nil; row.hatCandidate="community-specific Ottoman cap"
		elseif row.hatAsset == "acc_ottoman_turban" then
			row.hatAsset=nil; row.hatCandidate="Ottoman turban candidate; religious/community context unconfirmed"
		end
	elseif key == "new_spain" then
		if y >= 1519 and opt.spanishSettler == true then row=table.clone(HEAD1517.spain[job][sex])
		elseif female and opt.married == true then row.hair="neaxtlahualli"; row.hairAsset=nil; row.hairCandidate="Nahua married female upturned forehead locks" end
	elseif nordic and opt.winter == true and opt.age ~= "child" then
		row.hat="furhat"; row.hatAsset="acc_nordic_furhat"; row.hatCandidate=nil
	elseif worker and opt.outdoors ~= false and (key == "england" or key == "netherlands" or key == "france" or key == "spain" or key == "portugal" or key == "venice" or nordic) and p == "farmer" then
		row.hat="straw"; row.hatAsset=nil; row.hatCandidate="period woven field hat, not modern straw boater"
	end
	if opt.outdoors == false and (row.hat == "sakkat" or row.hat == "kasa" or row.hat == "straw") then row.hat="none"; row.hatAsset=nil; row.hatCandidate=nil end
	if opt.age == "child" then
		row.hat="none"; row.hatAsset=nil; row.hatCandidate=nil
		row.hair="child"; row.hairAsset=nil; row.hairCandidate="age-specific local child hairstyle"
	end
	if row.hatAsset and not N.isEraAllowed(key,y,row.hatAsset) then row.hatAsset=nil end
	if row.hairAsset and not N.isEraAllowed(key,y,row.hairAsset) then row.hairAsset=nil end
	return row
end

-- Compatibility alias: this is the same denial predicate, not a historical whitelist.
N.isHeadwearAllowed = N.isEraAllowed

return N
