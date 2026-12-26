--!strict
-- 카드 그림. 카드 id마다 이미지 에셋을 연결한다. 비어 있으면 분야 색의 임시 일러스트가 나온다.
-- image: "rbxassetid://숫자" / credit: 출처·작가 / license: 이용 조건 (예: "Public Domain", "CC0", "CC BY 4.0")
-- 출처와 이용 조건은 반드시 기록한다 (docs/CARD_ART_GUIDE.md 참고).

export type Art = { image: string, credit: string, license: string }

local Art: { [string]: Art } = {
	-- bot_oak = { image = "rbxassetid://0", credit = "작가 / 출처 URL", license = "Public Domain" },
}

-- 자동 수집·등록된 Image 카드 그림(AssetIds 의 CardArt/<카드id>)과 출처(CardArtCredits)를 합친다.
local AssetIds = (require(script.Parent.AssetIds) :: any) :: { [string]: number }
local Credits = require(script.Parent.CardArtCredits)
local Held = require(script.Parent.CardArtHeld) :: { [string]: boolean }
type RegistrationProof = { assetId: number, kind: string }
local RegisteredProof = (require(script.Parent.CardArtRegisteredProof) :: any) :: { [string]: RegistrationProof }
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
-- 사용 허가된 신규 유럽 전투 카드: 등록·승인 장부와 원본 SHA-256을 대조한 목록.
local ApprovedRecentEuropeanOriginal: { [string]: boolean } = {
	eu_50 = true,
	eu_51 = true,
	eu_52 = true,
	eu_53 = true,
	eu_54 = true,
	eu_55 = true,
	eu_56 = true,
	eu_57 = true,
	eu_58 = true,
	eu_59 = true,
	eu_60 = true,
}
-- 직접 제작한 의뢰 지식 원화. 기존 위키 자동 수집 출처와 혼동하지 않는다.
local OriginalQuestArt: { [string]: boolean } = {
	nav_portolan = true,
	zoo_surinam_insects = true,
	ast_halley_prediction = true,
	bot_systema_naturae = true,
	bot_herbarium = true,
	geo_pirate_waters = true,
	relic_lostchart = true,
	relic_ship_log = true,
	phy_lens_grinding = true,
	che_air_pump = true,
	phy_safety_valve = true,
}
-- 지역 Dropbox 원화 중 기존 등록 번호와 실제 검수 원본이 일치하는 출처 표기 보정.
-- 번호가 바뀌면 이전 원본의 출처를 자동으로 물려주지 않는다. 표시 허용 여부는 바꾸지 않는다.
local ExactReviewedRegionalCreditIds: { [string]: number } = {
	me_42 = 100328717730775,
	nw_32 = 140016853318792,
	nw_33 = 111749790174701,
	sa_37 = 85441723798000,
	sa_38 = 118434745685292,
	sa_39 = 120328182968586,
}
for key, assetId in AssetIds do
	local cardId = string.match(key, "^CardArt/(.+)$")
	local proof = cardId and RegisteredProof[cardId] or nil
	local proofKind = if proof and proof.assetId == assetId then proof.kind else nil
	local reviewedReplacement = proofKind == "europeReplacement"
	local reviewedOriginal = proofKind == "europeOriginal"
	if cardId and not Held[cardId] and not Art[cardId] and (not string.match(cardId, "^eu_%d%d$") or ApprovedEuropeanArt[cardId] or ApprovedRecentEuropeanOriginal[cardId] or reviewedReplacement or reviewedOriginal) then
		local exactProjectProof = reviewedReplacement or reviewedOriginal or proofKind == "zoologyOriginal"
			or ExactReviewedRegionalCreditIds[cardId] == assetId
		local c = Credits[cardId]
		-- [5대륙 카드 원화] 기존 원본 SVG에서 제작·승인된 이미지에 위키백과 출처를 잘못 붙이지 않는다.
		local region, digits = string.match(cardId, "^(%a%a)_(%d%d)$")
		local cardNumber = tonumber(digits or "")
		local originalRegional = (region == "eu" or region == "ea" or region == "me" or region == "nw" or region == "af" or region == "sa")
			and cardNumber ~= nil and cardNumber >= 1 and cardNumber <= 30
		Art[cardId] = {
			-- 등록된 Image는 사용 권한이 부여된 게임에서 직접 읽는다. 공개 썸네일은
			-- 비공개 원화에 공통 자리 이미지를 반환하므로 원본 로딩에 쓰지 않는다.
			image = "rbxassetid://" .. tostring(assetId),
			credit = if exactProjectProof or OriginalQuestArt[cardId] or ApprovedRecentEuropeanOriginal[cardId] then "Mare Essentia 프로젝트 자체 제작 원화"
				elseif c then c.credit .. " (" .. c.license .. ")"
				elseif originalRegional then "Mare Essentia 자체 제작 5대륙 카드 원화"
				else "위키백과 (수정함)",
			license = if exactProjectProof or OriginalQuestArt[cardId] or ApprovedRecentEuropeanOriginal[cardId] or (originalRegional and not c) then "PROJECT_ORIGINAL_ART" elseif c then c.license else "see credit",
		}
	end
end

-- The exact face is available only while the approved image and Game ID agree.
local function battleKey(cardId: any): (string?, string?)
	if type(cardId) ~= "string" or cardId == "" then return nil, "missing" end
	local key = "CardArt/" .. cardId
	local id = AssetIds[key]
	local approved = Art[cardId]
	if type(id) ~= "number" or id < 1 then return nil, "missing" end
	if not approved or approved.image ~= "rbxassetid://" .. tostring(id) then return nil, "held" end
	return key, nil
end

return {
	Art = Art,
	battleKey = battleKey,
}
