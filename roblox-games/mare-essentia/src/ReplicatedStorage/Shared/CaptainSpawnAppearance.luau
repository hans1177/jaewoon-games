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
	captain_source_edo_f={id=74602038251488,colors=palette({
		{{153,115,144},{"cut sleeve -1","cut sleeve -1.002","cut sleeve 1","cut sleeve 1.002","cut garment body edo-f","straight overlapping kosode"}},
		{{130,97,122},{"sleeve facing -1","sleeve facing -1.002","sleeve facing 1","sleeve facing 1.002"}},
		{{202,172,126},{"woven obi broad sash"}},
		{{197,168,126},{"obi back knot"}},
		{{115,85,108},{"kosode front overlap"}},
		{{227,215,192},{"cloth collar line","cloth collar line.001","inner collar","inner collar.001"}},
	})},
	captain_source_edo_m={id=114182035150475,colors=palette({
		{{101,132,149},{"cut sleeve -1","cut sleeve -1.011","cut sleeve 1","cut sleeve 1.011","cut garment body edo-m"}},
		{{85,112,126},{"sleeve facing -1","sleeve facing -1.011","sleeve facing 1","sleeve facing 1.011"}},
		{{111,124,134},{"hakama divided pleats","hakama divided pleats.001"}},
		{{75,99,112},{"narrow kosode waist sash"}},
		{{227,215,192},{"cloth collar line","inner collar"}},
	})},
	captain_source_joseon_f={id=78009114964556,colors=palette({
		{{164,105,82},{"cut sleeve -1","cut sleeve -1.001","cut sleeve 1","cut sleeve 1.001","cut garment body joseon-f"}},
		{{139,88,69},{"sleeve facing -1","sleeve facing -1.001","sleeve facing 1","sleeve facing 1.001"}},
		{{132,149,124},{"high gathered chima"}},
		{{227,215,192},{"jeogori folded collar","jeogori folded collar.001"}},
		{{123,78,60},{"goreum ribbon","goreum ribbon.001","goreum second tail","goreum second tail.001"}},
	})},
	captain_source_joseon_m={id=88493660844325,colors=palette({
		{{192,170,147},{"cut sleeve -1","cut sleeve -1.013","cut sleeve 1","cut sleeve 1.013","cut garment body joseon-m"}},
		{{164,144,124},{"sleeve facing -1","sleeve facing -1.013","sleeve facing 1","sleeve facing 1.013"}},
		{{181,158,132},{"roomy baji leg","roomy baji leg.001"}},
		{{211,191,160},{"daenim ankle tie","daenim ankle tie.001"}},
		{{227,215,192},{"jeogori folded collar"}},
		{{146,128,110},{"goreum ribbon","goreum second tail"}},
	})},
	captain_source_ming_f={id=82842833478468,colors=palette({
		{{184,134,111},{"cut sleeve -1","cut sleeve -1.003","cut sleeve 1","cut sleeve 1.003","cut garment body ming-f"}},
		{{157,114,94},{"sleeve facing -1","sleeve facing -1.003","sleeve facing 1","sleeve facing 1.003"}},
		{{129,155,166},{"flat-front pleated skirt"}},
		{{227,215,192},{"skirt flat panel edge","skirt flat panel edge.001","cloth collar line","cloth collar line.002","inner collar","inner collar.002"}},
	})},
	captain_source_ming_m={id=70807694306079,colors=palette({
		{{121,147,166},{"cut sleeve -1","cut sleeve -1.012","cut sleeve 1","cut sleeve 1.012","cut garment body ming-m","long robe hem and side flare"}},
		{{102,124,141},{"sleeve facing -1","sleeve facing -1.012","sleeve facing 1","sleeve facing 1.012"}},
		{{90,110,125},{"narrow woven belt","discreet wrap seam"}},
		{{227,215,192},{"round-collar yuanlingpao"}},
	})},
	captain_source_denmark={id=95614580750458,colors=palette({
		{{75,106,93},{"denmark silhouette","cut sleeve -1","cut sleeve -1.003","cut sleeve 1","cut sleeve 1.003","mariner breeches-1","mariner breeches-1.003","mariner breeches1","mariner breeches1.003"}},
		{{223,208,179},{"tailored linen front","tailored linen front.003"}},
		{{166,139,105},{"finished facing","finished facing.006","finished facing.001","finished facing.007","sleeve facing -1","sleeve facing -1.003","sleeve facing 1","sleeve facing 1.003","standing collar","standing collar.002","sphere","sphere.011","sphere.001","sphere.012","sphere.002","sphere.013","sphere.003","sphere.014","deep winter shoulder mantle"}},
	})},
	captain_source_england={id=124989100497093,colors=palette({
		{{60,89,129},{"england silhouette","cut sleeve -1","cut sleeve 1"}},
		{{223,208,179},{"tailored linen front","mariner breeches-1","mariner breeches1"}},
		{{221,188,105},{"finished facing","finished facing.001","sleeve facing -1","sleeve facing 1","standing collar","sphere","sphere.001","sphere.002","sphere.003","welt pocket seam","welt pocket seam.001"}},
	})},
	captain_source_france={id=113423509095571,colors=palette({
		{{60,97,129},{"france silhouette","cut sleeve -1","cut sleeve -1.002","cut sleeve 1","cut sleeve 1.002"}},
		{{223,208,179},{"tailored linen front","tailored linen front.002","mariner breeches-1","mariner breeches-1.002","mariner breeches1","mariner breeches1.002"}},
		{{205,173,97},{"finished facing","finished facing.004","finished facing.001","finished facing.005","sleeve facing -1","sleeve facing -1.002","sleeve facing 1","sleeve facing 1.002","standing collar","standing collar.001","sphere","sphere.007","sphere.001","sphere.008","sphere.002","sphere.009","sphere.003","sphere.010","braided jacket closure","braided jacket closure.001","braided jacket closure.002","braided jacket closure.003","braided jacket closure.004","braided jacket closure.005"}},
	})},
	captain_source_malabar={id=136289980268980,colors=palette({
		{{230,214,180},{"malabar silhouette","cut sleeve -1","cut sleeve -1.010","cut sleeve 1","cut sleeve 1.010","overlapping lower wrap"}},
		{{209,168,111},{"crossed cloth opening","crossed cloth opening.002","woven closure","woven closure.002","sleeve facing -1","sleeve facing -1.010","sleeve facing 1","sleeve facing 1.010","woven lower wrap border"}},
		{{223,208,179},{"wide pleated trouser-1","wide pleated trouser1"}},
	})},
	captain_source_netherlands={id=79745783159794,colors=palette({
		{{89,93,101},{"netherlands silhouette","cut sleeve -1","cut sleeve -1.001","cut sleeve 1","cut sleeve 1.001","mariner breeches-1","mariner breeches-1.001","mariner breeches1","mariner breeches1.001"}},
		{{223,208,179},{"tailored linen front","tailored linen front.001","pleated linen ruff"}},
		{{219,212,194},{"finished facing","finished facing.002","finished facing.001","finished facing.003","sleeve facing -1","sleeve facing -1.001","sleeve facing 1","sleeve facing 1.001","sphere","sphere.004","sphere.001","sphere.005","sphere.002","sphere.006"}},
	})},
	captain_source_new_spain={id=135721709295514,colors=palette({
		{{155,113,88},{"new_spain silhouette","cut sleeve -1","cut sleeve -1.011","cut sleeve 1","cut sleeve 1.011","mariner breeches-1","mariner breeches-1.010","mariner breeches1","mariner breeches1.010"}},
		{{223,208,179},{"tailored linen front","tailored linen front.008"}},
		{{69,103,129},{"finished facing","finished facing.016","finished facing.001","finished facing.017","sleeve facing -1","sleeve facing -1.011","sleeve facing 1","sleeve facing 1.011","sphere","sphere.034","sphere.001","sphere.035","sphere.002","sphere.036","separate doublet shoulder wing","separate doublet shoulder wing.002","separate doublet shoulder wing.001","separate doublet shoulder wing.003"}},
	})},
	captain_source_ottoman={id=86241351649144,colors=palette({
		{{61,127,111},{"ottoman silhouette","cut sleeve -1","cut sleeve -1.008","cut sleeve 1","cut sleeve 1.008"}},
		{{205,153,101},{"crossed cloth opening","woven closure","sleeve facing -1","sleeve facing -1.008","sleeve facing 1","sleeve facing 1.008","sphere","sphere.030","sphere.001","sphere.031","sphere.002","sphere.032","sphere.003","sphere.033","kaftan loop closure","kaftan loop closure.001","kaftan loop closure.002","kaftan loop closure.003","kaftan loop closure.004"}},
		{{223,208,179},{"mariner breeches-1","mariner breeches-1.008","mariner breeches1","mariner breeches1.008"}},
	})},
	captain_source_portugal={id=75242179806235,colors=palette({
		{{56,110,107},{"portugal silhouette","cut sleeve -1","cut sleeve -1.007","cut sleeve 1","cut sleeve 1.007"}},
		{{223,208,179},{"tailored linen front","tailored linen front.007","mariner breeches-1","mariner breeches-1.007","mariner breeches1","mariner breeches1.007"}},
		{{211,189,126},{"finished facing","finished facing.014","finished facing.001","finished facing.015","sleeve facing -1","sleeve facing -1.007","sleeve facing 1","sleeve facing 1.007","standing collar","standing collar.005","sphere","sphere.026","sphere.001","sphere.027","sphere.002","sphere.028","sphere.003","sphere.029","welt pocket seam","welt pocket seam.002","welt pocket seam.001","welt pocket seam.003"}},
	})},
	captain_source_swahili={id=83079663312087,colors=palette({
		{{209,194,166},{"swahili silhouette","cut sleeve -1","cut sleeve -1.009","cut sleeve 1","cut sleeve 1.009"}},
		{{82,115,139},{"crossed cloth opening","crossed cloth opening.001","woven closure","woven closure.001","sleeve facing -1","sleeve facing -1.009","sleeve facing 1","sleeve facing 1.009","tunic lower woven stripe","tunic lower woven stripe.001","tunic lower woven stripe.002"}},
		{{223,208,179},{"mariner breeches-1","mariner breeches-1.009","mariner breeches1","mariner breeches1.009"}},
	})},
	captain_source_sweden={id=121531811419632,colors=palette({
		{{93,111,129},{"sweden silhouette","cut sleeve -1","cut sleeve -1.004","cut sleeve 1","cut sleeve 1.004","mariner breeches-1","mariner breeches-1.004","mariner breeches1","mariner breeches1.004"}},
		{{223,208,179},{"tailored linen front","tailored linen front.004"}},
		{{199,151,111},{"finished facing","finished facing.008","finished facing.001","finished facing.009","sleeve facing -1","sleeve facing -1.004","sleeve facing 1","sleeve facing 1.004","standing collar","standing collar.003","sphere","sphere.015","sphere.001","sphere.016","sphere.002","sphere.017","sphere.003","sphere.018","wool panels topstitch","wool panels topstitch.001"}},
	})},
	captain_source_venice={id=109472626052479,colors=palette({
		{{113,62,97},{"venice silhouette","cut sleeve -1","cut sleeve -1.005","cut sleeve 1","cut sleeve 1.005","mariner breeches-1","mariner breeches-1.005","mariner breeches1","mariner breeches1.005"}},
		{{223,208,179},{"tailored linen front","tailored linen front.005"}},
		{{221,170,132},{"finished facing","finished facing.010","finished facing.001","finished facing.011","sleeve facing -1","sleeve facing -1.005","sleeve facing 1","sleeve facing 1.005","standing collar","standing collar.004","sphere","sphere.019","sphere.001","sphere.020","sphere.002","sphere.021","sphere.003","sphere.022","deep coat facing","deep coat facing.001"}},
	})},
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
