--!nonstrict
-- Existing registered captain appearance: bounded spawn readiness and exact flat-color recovery.
-- Pure runtime adapter; the caller provides Roblox values so the same logic runs headless.
local Appearance={}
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
	-- 8f7eda1b16921cc431de9f055176ad7b640df099ebd558dfa9dadaceb8d9775b
	captain_source_spain={id=70900542964633,colors=palette({
		{fabric,{"spain silhouette","cut sleeve -1","cut sleeve -1.006","cut sleeve 1","cut sleeve 1.006","mariner breeches-1","mariner breeches-1.006","mariner breeches1","mariner breeches1.006"}},
		{linen,{"tailored linen front","tailored linen front.006"}},
		{trim,{"finished facing","finished facing.001","finished facing.012","finished facing.013","sleeve facing -1","sleeve facing -1.006",
			"sleeve facing 1","sleeve facing 1.006","Sphere","Sphere.001","Sphere.002","Sphere.023","Sphere.024","Sphere.025",
			"Separate doublet shoulder wing","Separate doublet shoulder wing.001"}},
	})},
	-- 9886d7cd42b780d0ecd64c63aec6291767259474e2f3f2b39df9c84ffbed55c0
	captain_source_captain_spain_hat={id=128462357218052,colors=palette({
		{leather,{"Separate brim","Separate brim.004"}},{welt,{"Headwear crown","Headwear crown.006"}},
	})},
	-- b2f397d7033ecf3f67b60fea3a94064b73c49ad57e4d307a7f8ff940f2c7a462
	captain_source_captain_spain_accessory={id=126934966010183,colors=palette({
		{leather,{"Separate belt pouch","Separate belt pouch.006"}},{welt,{"Pouch flap","Pouch flap.006"}},
	})},
	-- 6bf466ed50dd6159957369523e290abe1b757ee6fd7995fbca178e3eb0d1b372
	captain_source_captain_spain_shoe_left={id=123382888297287,colors=palette({
		{leather,{"Footwear sole","Footwear sole.012"}},{welt,{"Footwear upper","Footwear upper.012"}},
		{braid,{"Woven instep binding","Woven instep binding.012"}},
	})},
	-- 7b639f22c4ec2304927bcc84304718be56751feb9cec4fd5c7bb3d471796d26f
	captain_source_captain_spain_shoe_right={id=119558713041527,colors=palette({
		{leather,{"Footwear sole","Footwear sole.013"}},{welt,{"Footwear upper","Footwear upper.013"}},
		{braid,{"Woven instep binding","Woven instep binding.013"}},
	})},
}
function Appearance.restoreFlatColor(part,key,id,fromRGB)
	local src=sources[key]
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
	if key~="captain_source_spain" and not (matches(163,162,165) or matches(255,255,255)) then return false end
	part.Color=fromRGB(rgb[1],rgb[2],rgb[3])
	return true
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
