--!nonstrict
-- New-voyage badges only. Legacy flags and sail designs are deliberately untouched.
local StartFlags = {}

local verified = {
	venice = {shape="lion", kind="civic_emblem", label="베네치아 · 산마르코 날개 사자"},
	korea = {shape="seal", kind="royal_object", label="조선 · 거북 손잡이 어보"},
	china = {shape="dragon", kind="court_motif", label="명 · 궁정 용무늬"},
	spain = {shape="saltire", kind="dynastic_emblem", label="부르고뉴 십자 · 왕가 문장 약식"},
	england = {shape="legacy", kind="flag", label="성 조지 십자"},
	denmark = {shape="legacy", kind="flag", label="단네브로그"},
	france = {shape="fleurs", kind="royal_arms", label="프랑수아 1세 왕실 문장 · 약식"},
	sweden = {shape="crowns", kind="heraldic_device", label="스웨덴 세 왕관 문장 · 약식"},
	portugal = {shape="christ_cross", kind="maritime_emblem", label="마누엘 1세 시대 왕실·항해 문장 · 그리스도 기사단 십자"},
}
local identifiers = table.freeze({
	england="잉글랜드", denmark="덴마크", france="프랑스", sweden="스웨덴", portugal="포르투갈",
	spain="에스파냐", netherlands="네덜란드", venice="베네치아", ottoman="오스만",
	swahili="스와힐리", malabar="말라바르", china="명", japan="일본", korea="조선", new_spain="베라크루스",
})
local newSpain = {shape="none", kind="not_established", label="누에바 에스파냐 부왕령 수립 이전"}
local unavailable = {shape="none", kind="unverified", label="당대 표식 미확인"}
for _, record in pairs(verified) do table.freeze(record) end
table.freeze(newSpain)
table.freeze(unavailable)

function StartFlags.resolve(nationId, year)
	-- Core currently starts every new voyage in 1517. Do not silently claim era coverage for old rooms.
	if year ~= 1517 then return unavailable end
	if nationId == "new_spain" then return newSpain end
	return verified[nationId] or unavailable
end

-- Runtime UI primitives are bound by the title screen; source analysis can load resolve independently.
function StartFlags.bindRenderer(api)
	local Instance, Color3, UDim2, UDim, Vector2, Enum, Flags = api.Instance, api.Color3, api.UDim2, api.UDim, api.Vector2, api.Enum, api.Flags
	local IVORY = Color3.fromRGB(248, 245, 233)
	local MARK = Color3.fromRGB(101, 81, 55)
	local RED = Color3.fromRGB(178, 37, 48)
	local GOLD = Color3.fromRGB(236, 186, 58)
	local AZURE = Color3.fromRGB(29, 63, 127)

	local function rect(parent, x, y, w, h, color)
		local item = Instance.new("Frame")
		item.BorderSizePixel = 0
		item.BackgroundColor3 = color
		item.Position = UDim2.fromScale(x, y)
		item.Size = UDim2.fromScale(w, h)
		item.Parent = parent
		return item
	end

	local function square(parent, x, y, size)
		local field = Instance.new("Frame")
		field.AnchorPoint = Vector2.new(0.5, 0.5)
		field.Position = UDim2.fromScale(x, y)
		field.Size = UDim2.fromOffset(size, size)
		field.BackgroundTransparency = 1
		field.BorderSizePixel = 0
		field.Parent = parent
		return field
	end

	-- Scan-convert the small heraldic silhouette into non-interactive UI geometry.
	-- Pixel budget follows the icon size (the 34 x 24 grid badge is the smallest).
	local function polygon(parent, points, rows, color)
		for row = 0, rows - 1 do
			local y = (row + 0.5) / rows
			local crosses = {}
			for i, a in ipairs(points) do
				local b = points[i % #points + 1]
				if (a[2] <= y and y < b[2]) or (b[2] <= y and y < a[2]) then
					table.insert(crosses, a[1] + (y - a[2]) * (b[1] - a[1]) / (b[2] - a[2]))
				end
			end
			table.sort(crosses)
			for i = 1, #crosses - 1, 2 do
				rect(parent, crosses[i], row / rows, crosses[i + 1] - crosses[i], 1 / rows, color)
			end
		end
	end

	-- Royal France: azure with three gold fleurs-de-lis, two over one.
	-- The device is reduced for UI; no later French state or naval flag shown.
	local fleur = {
		{.50,.00},{.59,.13},{.64,.29},{.58,.53},{.66,.40},{.77,.28},{.88,.27},{.98,.35},
		{1,.50},{.94,.62},{.86,.52},{.77,.51},{.69,.58},{.65,.66},{.77,.66},{.77,.74},
		{.59,.74},{.62,.86},{.71,.91},{.60,.95},{.50,1},{.40,.95},{.29,.91},{.38,.86},
		{.41,.74},{.23,.74},{.23,.66},{.35,.66},{.31,.58},{.23,.51},{.14,.52},{.06,.62},
		{0,.50},{.02,.35},{.12,.27},{.23,.28},{.34,.40},{.42,.53},{.36,.29},{.41,.13},
	}
	-- Medieval Swedish tre kronor: open gold crowns, two over one, not the later yellow cross flag.
	local crown = {
		{.04,.23},{.18,.34},{.28,.26},{.40,.44},{.50,.09},{.60,.44},{.72,.26},
		{.82,.34},{.96,.23},{.90,.52},{.82,.73},{.82,.85},{.18,.85},{.18,.73},{.10,.52},
	}
	-- Maritime Order of Christ device: red flared Latin cross carrying a straight white inset.
	-- Not a reconstruction or claim about a single Portuguese flag field.
	local christ = {
		{.33,.02},{.67,.02},{.56,.34},{.97,.25},{.97,.58},{.56,.49},
		{.67,.98},{.33,.98},{.44,.49},{.03,.58},{.03,.25},{.44,.34},
	}

	-- Original UI silhouettes, not source artwork, national flags or exact reconstructions.
	-- Historical motifs: Carpaccio (1516), Sejong's royal seal (1450), Ming court dragon.
	-- Other motifs are geographic identifiers only. Each point uses integer tenths.
	local outlines = {
		lion = {0,5,1,3,2,2,3,4,4,4,3,1,4,0,5,2,7,1,6,3,7,4,7,5,8,5,9,4,9,2,10,4,9,6,8,7,8,9,6,9,6,7,4,7,4,9,3,9,3,6,1,7,1,9,0,9,0,6,2,5},
		seal = {0,7,2,7,2,6,1,6,2,4,4,3,6,4,7,5,9,4,10,5,9,6,8,6,7,7,10,7,10,9,0,9},
		dragon = {10,1,8,2,8,0,7,2,6,1,5,2,4,3,5,4,7,3,7,4,6,5,4,5,3,4,1,5,0,6,0,8,2,9,5,9,7,7,5,8,3,8,2,7,2,6,4,6,5,7,5,6,7,6,8,5,9,5,9,3},
		netherlands = {3,9,4,5,1,3,2,2,4,3,6,0,7,1,6,4,9,5,8,6,6,5,5,9,7,9,7,10,2,10,2,9},
		ottoman = {0,2,1,0,2,2,2,8,3,8,3,5,4,4,5,3,6,4,7,5,7,8,8,8,8,2,9,0,10,2,10,9,0,9},
		swahili = {5,0,9,6,6,6,6,7,10,6,9,8,7,9,3,9,1,8,0,7,5,7,5,6,1,6},
		malabar = {5,0,6,0,6,2,8,1,9,2,8,3,6,4,6,5,9,4,10,5,8,6,6,6,6,7,8,7,9,8,7,9,6,8,6,10,5,10,5,8,3,9,1,8,2,7,5,7,5,6,2,6,0,5,1,4,5,5,5,4,2,3,1,2,2,1,5,2},
		japan = {0,1,3,2,7,2,10,1,10,3,8,3,8,4,9,4,9,5,8,5,7,9,6,9,7,5,3,5,4,9,3,9,2,5,1,5,1,4,2,4,2,3,0,3},
		new_spain = {0,2,2,2,2,4,3,4,3,2,4,2,4,4,6,4,6,2,7,2,7,4,8,4,8,2,10,2,10,9,6,9,6,7,5,6,4,7,4,9,0,9},
	}
	local locatorInk = {
		netherlands = Color3.fromRGB(128, 72, 41), ottoman = Color3.fromRGB(29, 97, 91),
		swahili = Color3.fromRGB(26, 80, 127), malabar = Color3.fromRGB(53, 101, 48),
		japan = Color3.fromRGB(132, 42, 31), new_spain = Color3.fromRGB(102, 69, 132),
	}
	local silhouettes = {}
	for key, flat in pairs(outlines) do
		local points = {}
		for i = 1, #flat, 2 do
			points[#points + 1] = {flat[i] / 10, flat[i + 1] / 10}
		end
		silhouettes[key] = points
	end

	local function annotate(root, mark)
		root:SetAttribute("HistoricalBadgeKind", mark.kind)
		root:SetAttribute("HistoricalBadgeLabel", mark.label)
		root:SetAttribute("HistoricalBadgeYear", (mark.shape ~= "none" or mark.kind == "not_established") and 1517 or nil)
	end

	local function build(parent, nationId, year, w, h)
		local mark = StartFlags.resolve(nationId, year)
		if mark.shape == "legacy" then
			local root = Flags.build(parent, nationId, w, h)
			annotate(root, mark)
			return root
		end

		local root = Instance.new("Frame")
		root.Name = "NationFlag"
		root.Size = UDim2.fromOffset(w, h)
		root.BorderSizePixel = 0
		root.ClipsDescendants = true
		root.BackgroundColor3 = (mark.shape == "fleurs" or mark.shape == "crowns") and AZURE or IVORY
		local rounded = Instance.new("UICorner")
		rounded.CornerRadius = UDim.new(0, 6)
		rounded.Parent = root
		local rim = Instance.new("UIStroke")
		rim.Color = Color3.fromRGB(172, 139, 84)
		rim.Thickness = 1
		rim.Parent = root

		if mark.shape == "fleurs" then
			local size = math.min(w * 0.24, h * 0.37)
			for _, at in ipairs({{.31,.31},{.69,.31},{.50,.70}}) do
				local silhouette = square(root, at[1], at[2], size)
				silhouette.Name = "RoyalFleur"
				polygon(silhouette, fleur, math.clamp(math.floor(size), 7, 14), GOLD)
			end
		elseif mark.shape == "crowns" then
			local size = math.min(w * 0.27, h * 0.39)
			for _, at in ipairs({{.30,.33},{.70,.33},{.50,.72}}) do
				local silhouette = square(root, at[1], at[2], size)
				silhouette.Name = "MedievalSwedishCrown"
				polygon(silhouette, crown, math.clamp(math.floor(size), 7, 14), GOLD)
			end
		elseif mark.shape == "christ_cross" then
			local size = math.min(w, h) * 0.83
			local cross = square(root, 0.5, 0.5, size)
			cross.Name = "MaritimeCrossOfChrist"
			polygon(cross, christ, math.clamp(math.floor(size), 14, 22), RED)
			rect(cross, 0.445, 0.08, 0.11, 0.84, IVORY)
			rect(cross, 0.10, 0.36, 0.80, 0.11, IVORY)
		elseif mark.shape == "saltire" then
			-- Spanish naval history records the red Burgundian device from 1506.
			-- Ivory is the badge background, not a claim about a historical flag field.
			local size = math.min(w, h) * 0.93
			for _, angle in ipairs({-45,45}) do
				local arm = square(root, 0.5, 0.5, size)
				arm.Rotation = angle
				rect(arm, 0, 0.44, 1, 0.12, RED)
				for i = 1, 3 do
					local x = i * 0.20
					rect(arm, x, 0.28, 0.11, 0.23, RED).Rotation = -26
					rect(arm, x + 0.08, 0.50, 0.11, 0.23, RED).Rotation = -26
				end
			end
		elseif silhouettes[mark.shape] or locatorInk[nationId] then
			local regional = silhouettes[mark.shape] == nil
			local size = math.min(w * 0.84, h * 0.85)
			local icon = square(root, 0.5, 0.5, size)
			icon.Name = regional and "RegionalLocator" or "HistoricalMotif"
			if regional then
				root:SetAttribute("RegionalLocatorLabel", identifiers[nationId])
			else
				root.BackgroundColor3 = mark.shape == "seal" and Color3.fromRGB(28, 75, 67) or Color3.fromRGB(125, 32, 46)
			end
			polygon(icon, silhouettes[mark.shape] or silhouettes[nationId],
				math.clamp(math.floor(size), 14, 28), regional and locatorInk[nationId] or GOLD)
		else
			local text = Instance.new("TextLabel")
			text.Name = "HistoricalBadgeUnavailable"
			text.Text = identifiers[nationId] or "지역"
			text.TextColor3 = MARK
			text.Font = Enum.Font.GothamSemibold
			text.TextScaled = true
			local limit = Instance.new("UITextSizeConstraint")
			limit.MinTextSize = 6
			limit.MaxTextSize = w >= 52 and 14 or 11
			limit.Parent = text
			text.BackgroundTransparency = 1
			text.Position = UDim2.fromOffset(2, 1)
			text.Size = UDim2.new(1, -4, 1, -2)
			text.Parent = root
		end
		annotate(root, mark)
		root.Parent = parent
		return root
	end
	return build
end

return StartFlags
