--!nonstrict
-- New-voyage badges only. Legacy flags and sail designs are deliberately untouched.
local StartFlags = {}

local verified = {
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
