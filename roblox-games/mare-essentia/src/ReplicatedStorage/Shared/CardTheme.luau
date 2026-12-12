--!strict
-- CardTheme.luau
-- 카드 전투와 보관함에서 공유하는 재질 색. 카드 지역색과 희귀도는 각 화면에서 표시한다.
local shortSpecial: {[string]: {string}} = {
	clear = {"날씨 제거", "Clear weather"}, wind = {"날씨 제거 · 1장 뽑기", "Clear weather · draw 1"},
	horn = {"가장 강한 내 줄 ×2", "Best allied row ×2"}, weather = {"해당 열 일반 카드 1점", "Matching non-heroes to 1"},
	scorch = {"가장 강한 비영웅 제거", "Remove strongest non-heroes"},
	decoy = {"약한 내 카드 1장 회수", "Return a weak allied card"},
}
local function cardLine(card: any, lane: string?, power: number?, english: boolean?): string
	local short = card.special and shortSpecial[card.special]
	if short then return short[if english then 2 else 1] end
	if card.special then return if english then "Tactic · see effect" else "전술 · 효과 보기" end
	local row = if lane == "melee" then (if english then "Front" else "전열")
		elseif lane == "ranged" then (if english then "Rear" else "후열")
		else (if english then "Unit" else "부대")
	if power == nil then return row end
	return row .. " · " .. tostring(power) .. (if english then " pts" else "점")
end
local function collectionColumns(width: number, large: boolean?): number
	if large then
		if width >= 700 then return 4 elseif width >= 440 then return 3 elseif width >= 230 then return 2 end
		return 1
	end
	if width >= 452 then return 4 elseif width >= 330 then return 3 elseif width >= 220 then return 2 end
	return 1
end

local tierFrames = { "CardArt/ui_frame_tier_bronze", "CardArt/ui_frame_tier_silver", "CardArt/ui_frame_tier_gold" }
local function applyTierFrame(parent: GuiObject, ids: any, tier: number?, z: number): boolean
	local key = if tier then tierFrames[tier] else nil
	local asset = key and ids[key]
	if not asset then return false end
	local rim = Instance.new("ImageLabel")
	rim.Name = "CardTierFrame"
	rim.Size = UDim2.fromScale(1, 1)
	rim.BackgroundTransparency = 1
	rim.Image = "rbxassetid://" .. tostring(asset)
	rim.ScaleType = Enum.ScaleType.Stretch
	rim.ZIndex = z
	rim.Parent = parent
	return true
end

return {
	cardLine = cardLine,
	applyTierFrame = applyTierFrame,
	collectionColumns = collectionColumns,
	-- The registered original for this card is square. Crop lightly inside the book aperture, never stretch.
	useApertureCrop = function(id: string): boolean return id == "ea_03" end,
	cardRatio = 7 / 10,
	artHeight = 0.74,
	regionFrames = {
		lo = "CardArt/ui_frame_card",
		eu = "CardArt/ui_frame_europe", ea = "CardArt/ui_frame_east_asia",
		me = "CardArt/ui_frame_middle_east", nw = "CardArt/ui_frame_new_world",
		af = "CardArt/ui_frame_africa", sa = "CardArt/ui_frame_southeast_asia",
	},
	collectionFrames = {
		eu = "CardArt/ui_frame_collection_europe",
		ea = "CardArt/ui_frame_collection_east_asia",
		me = "CardArt/ui_frame_collection_middle_east",
		af = "CardArt/ui_frame_collection_africa",
		nw = "CardArt/ui_frame_collection_new_world",
		sa = "CardArt/ui_frame_collection_southeast_asia",
		lo = "CardArt/ui_frame_legend",
	},
	leather = Color3.fromRGB(21, 29, 39),
	panel = Color3.fromRGB(30, 42, 54),
	inset = Color3.fromRGB(13, 22, 32),
	brass = Color3.fromRGB(169, 129, 75),
	parchment = Color3.fromRGB(224, 205, 163),
	ink = Color3.fromRGB(45, 33, 25),
	cream = Color3.fromRGB(250, 236, 200),
	gold = Color3.fromRGB(241, 207, 144),
	allied = Color3.fromRGB(27, 57, 64),
	rival = Color3.fromRGB(71, 42, 39),
	confirm = Color3.fromRGB(45, 76, 67),
	danger = Color3.fromRGB(112, 57, 48),
}
