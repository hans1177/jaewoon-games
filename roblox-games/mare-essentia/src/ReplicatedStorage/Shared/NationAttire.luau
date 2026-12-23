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

return N
