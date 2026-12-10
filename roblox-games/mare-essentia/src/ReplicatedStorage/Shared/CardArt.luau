--!strict
-- 카드 그림. 카드 id마다 이미지 에셋을 연결한다. 비어 있으면 분야 색의 임시 일러스트가 나온다.
-- image: "rbxassetid://숫자" / credit: 출처·작가 / license: 이용 조건 (예: "Public Domain", "CC0", "CC BY 4.0")
-- 출처와 이용 조건은 반드시 기록한다 (docs/CARD_ART_GUIDE.md 참고).

export type Art = { image: string, credit: string, license: string }

local Art: { [string]: Art } = {
	-- bot_oak = { image = "rbxassetid://0", credit = "작가 / 출처 URL", license = "Public Domain" },
}

-- 자동 수집·등록된 카드 그림(AssetIds 의 CardArt/<카드id>)과 출처(CardArtCredits)를 합친다.
local AssetIds = (require(script.Parent.AssetIds) :: any) :: { [string]: number }
local Credits = require(script.Parent.CardArtCredits)
-- [유럽 전투카드 원화 품질] 실제 세로 7:10 RGB 원본·동일 컬러 회화 검수와 등록 해시·권한이
-- 모두 확인된 카드만 화면에 연결한다. 나머지 원본·등록번호·저장된 카드 소유권은 보존한다.
local ApprovedEuropeanArt: { [string]: boolean } = {
	eu_01 = true,
	eu_04 = true,
	eu_05 = true,
	eu_06 = true,
	eu_07 = true,
	eu_08 = true,
	eu_09 = true,
	eu_10 = true,
	eu_11 = true,
	eu_12 = true,
	eu_13 = true,
	eu_14 = true,
	eu_15 = true,
	eu_16 = true,
	eu_17 = true,
	eu_18 = true,
	eu_19 = true,
	eu_20 = true,
	eu_21 = true,
	eu_22 = true,
	eu_23 = true,
	eu_28 = true,
	eu_29 = true,
	eu_30 = true,
	eu_31 = true,
	eu_32 = true,
	eu_33 = true,
	eu_43 = true,
}
-- [승인된 기존 원화] 새 세로 원화 기준을 우회하지 않고, 검수된 9장의 기존 번호만 허용한다.
local ApprovedLegacyEuropeanArt: { [string]: number } = {
	eu_02 = 114011439419362,
	eu_03 = 108123992109157,
	eu_24 = 120884527313899,
	eu_25 = 114076190690083,
	eu_26 = 137445389080483,
	eu_27 = 129708511722826,
	eu_34 = 104662439275776,
	eu_35 = 105436186135498,
	eu_45 = 92661745127683,
}
for key, assetId in AssetIds do
	local cardId = string.match(key, "^CardArt/(.+)$")
	if cardId and not Art[cardId] and (not string.match(cardId, "^eu_%d%d$") or ApprovedEuropeanArt[cardId]
		or ApprovedLegacyEuropeanArt[cardId] == assetId) then
		local c = Credits[cardId]
		-- [5대륙 카드 원화] 기존 원본 SVG에서 제작·승인된 이미지에 위키백과 출처를 잘못 붙이지 않는다.
		local region, digits = string.match(cardId, "^(%a%a)_(%d%d)$")
		local cardNumber = tonumber(digits or "")
		local originalRegional = (region == "eu" or region == "ea" or region == "me" or region == "nw" or region == "af" or region == "sa")
			and cardNumber ~= nil and cardNumber >= 1 and cardNumber <= 30
		Art[cardId] = {
			image = "rbxthumb://type=Asset&id=" .. tostring(assetId) .. "&w=420&h=420",
			credit = if c then c.credit .. " (" .. c.license .. ")"
				elseif originalRegional then "Mare Essentia 자체 제작 5대륙 카드 원화"
				else "위키백과 (수정함)",
			license = if c then c.license elseif originalRegional then "PROJECT_ORIGINAL_ART" else "see credit",
		}
	end
end

return {
	Art = Art,
	LegacyFit = ApprovedLegacyEuropeanArt,
}
