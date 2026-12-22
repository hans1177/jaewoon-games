--!strict
-- CardTheme.luau
local CardMonoAtlas = require(script.Parent:WaitForChild("CardMonoAtlas"))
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

-- Use registered portrait art and one current power value. Names and owner quantities are outside the artwork.
local function addOriginalFace(parent: GuiObject, ids: any, artId: number?, prefix: string?, tier: number?, power: number?, z: number)
	local art = Instance.new("ImageLabel")
	art.Name = "ExactCardArtwork"
	art.Size, art.Position = UDim2.fromScale(0.974, 0.976), UDim2.fromScale(0.013, 0.012)
	art.BackgroundTransparency = 1
	local fallback = ids["CardArt/ui_card_back_decks"] or ids["CardArt/battle_card_back"]
	local original = artId or fallback
	art.Image = if original then "rbxassetid://" .. tostring(original) else ""
	art.ScaleType = if artId then Enum.ScaleType.Crop else Enum.ScaleType.Fit
	art.ZIndex, art.Parent = z, parent
	local hasTier = applyTierFrame(parent, ids, tier, z + 1)
	local cultures: {[string]: string} = {
		eu = "europe", ea = "east_asia", me = "middle_east", af = "africa", nw = "new_world", sa = "southeast_asia", lo = "legend",
	}
	local culture = prefix and cultures[prefix] or nil
	local renderPowerFrame = power ~= nil and culture and ids["CardArt/ui_frame_power_" .. culture]
	local borderId = renderPowerFrame or (culture and ids[if culture == "legend" then "CardArt/ui_frame_legend" else "CardArt/ui_frame_collection_" .. culture])
		or (culture and ids["CardArt/ui_frame_" .. culture]) or ids["CardArt/ui_frame_card"]
	local inset = if hasTier then 0.018 else 0
	if borderId then
		local frame = Instance.new("ImageLabel")
		frame.Name = "RegisteredCultureFrame"
		frame.Size, frame.Position = UDim2.fromScale(1 - inset * 2, 1 - inset * 2), UDim2.fromScale(inset, inset)
		frame.BackgroundTransparency = 1
		frame.ScaleType = Enum.ScaleType.Stretch
		frame.Image = "rbxassetid://" .. tostring(borderId)
		frame.ZIndex, frame.Parent = z + 2, parent
	end
	if power ~= nil then
		local badge = Instance.new("TextLabel")
		badge.Name = "CurrentUnitPower"
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		badge.Position = if renderPowerFrame then UDim2.fromScale(0.106 + inset * 0.78, 0.058 + inset * 0.88)
			else UDim2.fromScale(0.114, 0.074)
		badge.Size = UDim2.fromScale(if renderPowerFrame then 0.143 else 0.15, if renderPowerFrame then 0.095 else 0.107)
		badge.BackgroundColor3 = Color3.fromRGB(29, 37, 39)
		badge.BackgroundTransparency = if renderPowerFrame then 1 else 0
		badge.BorderSizePixel = 0
		badge.Font, badge.TextScaled = Enum.Font.Antique, true
		badge.Text = tostring(power)
		badge.TextColor3 = Color3.fromRGB(255, 237, 194)
		badge.TextStrokeColor3, badge.TextStrokeTransparency = Color3.fromRGB(30, 19, 15), 0.33
		badge.ZIndex, badge.Parent = z + 3, parent
		if not renderPowerFrame then
			local round = Instance.new("UICorner")
			round.CornerRadius, round.Parent = UDim.new(1, 0), badge
			local line = Instance.new("UIStroke")
			line.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			line.Color, line.Thickness, line.Parent = Color3.fromRGB(190, 148, 86), 1, badge
		end
	end
	return art
end

local function displayedPower(bc: any, book: any, id: string, def: any): number?
	if not def.power or def.special then return nil end
	local deck = bc.playerDeck(nil, bc.seeded(1), book.faction, { ids = { id }, tier = book.tier, leader = book.leader })
	local card = deck[1]
	if not card or not card.power then return nil end
	return card.power + (if not card.hero then ((book.bonus or {})[card.row] or 0) else 0)
end

-- Same semantic sprite cells as the existing battle inspection, used with CardBattleInspect.describe.
local inspectSprite: {[string]: number} = {
	move = 0, sword = 1, shield = 2, clean = 3, lock = 4, pin = 5, no = 6, pig = 7,
	returnCard = 8, wait = 9, up = 10, down = 11,
	chain = 100, draw = 101, recall = 102, fire = 103, weather = 104,
}
local timingSprite: {[string]: number} = { hold = 0, turn = 1, react = 2, tactic = 3, manual = 4 }
local specificGlyph: {[string]: string} = {
	deploy = "CardArt/ui_card_trigger_deploy", turn = "CardArt/ui_icon_hourglass", wait = "CardArt/ui_icon_hourglass",
	shield = "CardArt/ui_icon_shield", horn = "CardArt/ui_card_effect_horn", heal = "CardArt/ui_card_effect_heal",
	steal = "CardArt/ui_card_effect_steal",
}
local function addDetailGlyph(parent: GuiObject, ids: any, key: string?, size: number, z: number): GuiObject?
	if not key then return nil end
	if key == "target" then
		local mark = Instance.new("Frame")
		mark.Name, mark.BackgroundTransparency, mark.Size = "InspectTargetReticle", 1, UDim2.fromOffset(size, size)
		mark.ZIndex, mark.Parent = z, parent
		local ring = Instance.new("Frame")
		ring.AnchorPoint, ring.Position, ring.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.57, 0.57)
		ring.BackgroundTransparency, ring.ZIndex, ring.Parent = 1, z + 1, mark
		local corners = Instance.new("UICorner")
		corners.CornerRadius, corners.Parent = UDim.new(1, 0), ring
		local outline = Instance.new("UIStroke")
		outline.Color, outline.Thickness, outline.Parent = Color3.fromRGB(216, 167, 108), 1, ring
		for _, p in { { 0.5, 0.11, 0.05, 0.23 }, { 0.5, 0.89, 0.05, 0.23 }, { 0.11, 0.5, 0.23, 0.05 }, { 0.89, 0.5, 0.23, 0.05 } } do
			local tick = Instance.new("Frame")
			tick.AnchorPoint, tick.Position, tick.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(p[1], p[2]), UDim2.fromScale(p[3], p[4])
			tick.BorderSizePixel, tick.BackgroundColor3, tick.ZIndex, tick.Parent = 0, outline.Color, z + 1, mark
		end
		return mark
	end
	local cell: number? = timingSprite[key]
	local cols, assetId = 5, if cell ~= nil then ids["CardArt/ui_card_trigger_family"] else nil
	if not assetId then
		cell = inspectSprite[key]
		if cell ~= nil then
			if cell >= 100 then
				cell, cols, assetId = cell - 100, 3, ids["CardArt/ui_card_tactics_clear"] or ids["CardArt/ui_card_tactics"]
			else
				cols, assetId = 4, ids["CardArt/ui_card_symbols_clear"] or ids["CardArt/ui_card_symbols"]
			end
		end
	end
	if not assetId then
		cell = nil
		local idKey = specificGlyph[key]
		assetId = idKey and ids[idKey]
	end
	if not assetId then return nil end
	local icon = Instance.new("ImageLabel")
	icon.Name, icon.BackgroundTransparency, icon.ScaleType = "CardRuleGlyph_" .. key, 1, Enum.ScaleType.Fit
	icon.Size, icon.Image, icon.ZIndex = UDim2.fromOffset(size, size), "rbxassetid://" .. tostring(assetId), z
	if cell ~= nil then
		icon.ImageRectSize, icon.ImageRectOffset = Vector2.new(128, 128), Vector2.new((cell % cols) * 128, math.floor(cell / cols) * 128)
	end
	icon.Parent = parent
	return icon
end

-- Only reference verified grayscale assets; missing sheet IDs intentionally never fall back to color.
local function addMonoSlice(parent: GuiObject, ids: any, spec: CardMonoAtlas.Slice?, z: number, deferTexture: boolean?): ImageLabel?
	if not spec then return nil end
	local k, x, y, w, h = spec[1], spec[2], spec[3], spec[4], spec[5]
	if type(k) ~= "string" or type(x) ~= "number" or type(y) ~= "number" or type(w) ~= "number" or type(h) ~= "number" then return nil end
	local id = ids[k]
	if not id then return nil end
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	local uri = "rbxassetid://" .. tostring(id)
	if deferTexture then image:SetAttribute("MareGrayscaleAssetUri", uri) else image.Image = uri end
	image.ImageRectOffset, image.ImageRectSize = Vector2.new(x, y), Vector2.new(w, h)
	image.ScaleType, image.ZIndex = Enum.ScaleType.Stretch, z
	image.Parent = parent
	return image
end

local function addMonochromeFace(parent: GuiObject, ids: any, kind: string, cardId: string, currentKey: string?, prefix: string?, power: number?, z: number, deferTexture: boolean?)
	local sourceKey = CardMonoAtlas.cards[kind .. ":" .. cardId]
	-- Match the live art selector, not the open ledger key alone. This honors later approvals and fallback changes.
	local spec = if sourceKey and sourceKey == currentKey then CardMonoAtlas.art[sourceKey] else nil
	local art = addMonoSlice(parent, ids, spec, z, deferTexture)
	local hasArt = art ~= nil
	if art then
		art.Name = "RegisteredGrayscaleArtwork"
		art.Size, art.Position = UDim2.fromScale(0.974, 0.976), UDim2.fromScale(0.013, 0.012)
	else
		local plate = Instance.new("Frame")
		plate.Name = "NeutralUnownedSilhouette"
		plate.Size, plate.Position = UDim2.fromScale(0.94, 0.95), UDim2.fromScale(0.03, 0.025)
		plate.BackgroundColor3, plate.BorderSizePixel = Color3.fromRGB(40, 40, 40), 0
		plate.ZIndex, plate.Parent = z, parent
		local shade = Instance.new("UIGradient")
		shade.Color = ColorSequence.new(Color3.fromRGB(184, 184, 184), Color3.fromRGB(82, 82, 82))
		shade.Rotation, shade.Parent = 90, plate
		local hollow = Instance.new("UIStroke")
		hollow.Color, hollow.Transparency, hollow.Parent = Color3.fromRGB(120, 120, 120), 0.42, plate
		local circle = Instance.new("UICorner")
		circle.CornerRadius, circle.Parent = UDim.new(0, 7), plate
	end
	local cultureNames: {[string]: string} = {
		eu = "europe", ea = "east_asia", me = "middle_east", af = "africa", nw = "new_world", sa = "southeast_asia",
	}
	local integrated = prefix == "eu" and power ~= nil
	local name = prefix and cultureNames[prefix]
	local frameKey = if integrated then "CardArt/ui_frame_power_europe" elseif prefix == "lo" then "CardArt/ui_frame_legend"
		elseif name then "CardArt/ui_frame_collection_" .. name else "CardArt/ui_frame_card"
	local border = addMonoSlice(parent, ids, CardMonoAtlas.frames[frameKey], z + 1, deferTexture)
	if border then
		border.Name, border.Size = "RegisteredGrayscaleFrame", UDim2.fromScale(1, 1)
	end
	if power ~= nil then
		local powerBadge = Instance.new("TextLabel")
		powerBadge.Name, powerBadge.AnchorPoint = "UnownedUnitBasePower", Vector2.new(0.5, 0.5)
		powerBadge.Position, powerBadge.Size = UDim2.fromScale(0.106, 0.058), UDim2.fromScale(0.153, 0.104)
		powerBadge.BackgroundTransparency = if integrated and border then 1 else 0
		powerBadge.BackgroundColor3, powerBadge.BorderSizePixel = Color3.fromRGB(26, 26, 26), 0
		powerBadge.TextColor3, powerBadge.TextStrokeTransparency = Color3.fromRGB(245, 245, 245), 0.36
		powerBadge.Text, powerBadge.Font, powerBadge.TextScaled = tostring(power), Enum.Font.Antique, true
		powerBadge.ZIndex, powerBadge.Parent = z + 2, parent
		if powerBadge.BackgroundTransparency == 0 then
			local round = Instance.new("UICorner")
			round.CornerRadius, round.Parent = UDim.new(1, 0), powerBadge
			local outline = Instance.new("UIStroke")
			outline.Color, outline.Parent = Color3.fromRGB(166, 166, 166), powerBadge
		end
	end
	return art, hasArt
end

return {
	addMonochromeFace = addMonochromeFace,
	addDetailGlyph = addDetailGlyph,
	addOriginalFace = addOriginalFace,
	displayedPower = displayedPower,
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
