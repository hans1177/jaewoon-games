--!nonstrict
-- Registered garment fitting shared by existing server wear and detached preview.
local Fit = {}
local function captainSourceFront(Vector3, anchor, garment, x, y, front)
	if not garment or not garment:IsA("Model") then return front end
	local limit = front + anchor.Size.Z * 0.45
	local origin = anchor.CFrame:PointToWorldSpace(Vector3.new(x, y, 0))
	for _, part in garment:GetDescendants() do
		if not part:IsA("MeshPart") or part.MeshId == "" or part.Transparency >= 0.95 then continue end
		local weld = part:FindFirstChildOfClass("WeldConstraint")
		if not weld or weld.Part0 ~= anchor or weld.Part1 ~= part then continue end
		local p = part.CFrame:PointToObjectSpace(origin)
		local direction = part.CFrame:VectorToObjectSpace(anchor.CFrame.LookVector)
		local half = part.Size * 0.5
		local near, far = 0, math.huge
		for _, axis in { "X", "Y", "Z" } do
			local d, o, h = direction[axis], p[axis], half[axis]
			if math.abs(d) < 1e-5 then
				if math.abs(o) > h then far = -1; break end
			else
				local a, b = (-h - o) / d, (h - o) / d
				near, far = math.max(near, math.min(a, b)), math.min(far, math.max(a, b))
				if near > far then break end
			end
		end
		if near <= far and near <= limit then front = math.max(front, math.min(far, limit)) end
	end
	return front
end
-- Exact 12 registered female headwear GLBs: the low veil/tie is not the fitted cap rim.
-- Source geometry and SHA matched against the current register. Seat only known actual meshes.
local FEMALE_HAT_SEAT = {
 [71296845024151]={ key="captain_source_captain_venice_hat_f_v2", seat="Hood cap", meshes=12, rim=0.3 }, -- SHA256 f391d2afc3a18e0e62a3614892bb4a8c3a932fd688d595f9c149a80eda4a0054
 [84446960629885]={ key="captain_source_captain_sweden_hat_f_v2", seat="Linen coif", meshes=3, rim=0.14 }, -- SHA256 f88aba4341f40b4ea518ce564686fd97f8622681a8d4c60e74bb85bba62c9e70
 [77406765638502]={ key="captain_source_captain_swahili_hat_f_v2", seat="Head scarf", meshes=3, rim=0.14 }, -- SHA256 acfe65e483f77909f7b11690d85674b60e338f5753c58f30c46604abb31c328d
 [104527853724306]={ key="captain_source_captain_spain_hat_f_v2", seat="Hood cap", meshes=12, rim=0.3 }, -- SHA256 ba3c7c147c374533b8832cfc67e7cfaebc88692a57a925d23268e3f980baac8e
 [92302894934339]={ key="captain_source_captain_ottoman_hat_f_v2", seat="Head scarf", meshes=3, rim=0.14 }, -- SHA256 66e6c2d42c06fd012f03c6d05e9523ab03c07a931398856bf9d502dc2453f301
 [85956576682362]={ key="captain_source_captain_portugal_hat_f_v2", seat="Hood cap", meshes=12, rim=0.3 }, -- SHA256 f60f7e6d793f5762f13b7d7209d823e530fd93ee34e616f53a759cf1f612e20d
 [125995071205590]={ key="captain_source_captain_new_spain_hat_f_v2", seat="Head scarf", meshes=3, rim=0.14 }, -- SHA256 6809088837ea6f1f37b941c946cc87748fcdeff23cd85eae1b8294f6f5a35e62
 [122184117624519]={ key="captain_source_captain_netherlands_hat_f_v2", seat="Linen coif", meshes=3, rim=0.14 }, -- SHA256 ffeec491fd168c802847de97d32078b709aca3c0bbb1b743d80c4f9c83245abe
 [140087320237304]={ key="captain_source_captain_malabar_hat_f_v2", seat="Head scarf", meshes=3, rim=0.14 }, -- SHA256 bffcacdea848e505f7364d490607063795696fa737fa88a00ba555693fcfa163
 [96833784555142]={ key="captain_source_captain_france_hat_f_v2", seat="Hood cap", meshes=12, rim=0.3 }, -- SHA256 e350c3e7a18eb60b07cda7256615ca9b68b2864acafc1cd2fbf42eec4c6aec71
 [87532293820392]={ key="captain_source_captain_england_hat_f_v2", seat="Hood cap", meshes=3, rim=0.32 }, -- SHA256 dc7afe72602fb5f681aecac0ba00c8bee7b55599f64dd7df6126781b145955f6
 [98416776629204]={ key="captain_source_captain_denmark_hat_f_v2", seat="Linen coif", meshes=3, rim=0.14 }, -- SHA256 47035b9956f8d2b588f4c7c1e8a511b5ac6cd80c7e4174cb929262ffffa5d3cb
}
function Fit.femaleHatSeat(key,id,parts,head)
 local rule=FEMALE_HAT_SEAT[id]
 if not rule or rule.key~=key then return nil,false end
 local seat, count=nil,0
 for _,part in parts do
  if part:IsA("MeshPart") and part.MeshId~="" and part.Transparency<.95 then
   count+=1
   if part.Name==rule.seat then
    if seat then return nil,true end
    seat=part
   end
  end
 end
 if not seat or count~=rule.meshes then return nil,true end
 local cf=head.CFrame:ToObjectSpace(seat.CFrame)
 local extent=(math.abs(cf.RightVector.Y)*seat.Size.X+math.abs(cf.UpVector.Y)*seat.Size.Y+math.abs(cf.LookVector.Y)*seat.Size.Z)*.5
 local offset=head.Size.Y*rule.rim-(cf.Position.Y-extent)
 if offset~=offset or math.abs(offset)>head.Size.Y*1.6 then return nil,true end
 return offset,true
end

-- Source-specific footprint fit, not a new shoe shape. Keep sole Y seat/height.
-- Studio 51519960567: foot .79 x .26 x 1.27, sole .61 x .08 x 1.10.
function Fit.edoSoleFootprint(soleWidth, soleDepth, footWidth, footDepth, centerX, centerZ)
 if soleWidth<=0 or soleDepth<=0 or footWidth<=0 or footDepth<=0 then return nil end
 local fitX=math.max(1,footWidth*1.02/soleWidth)
 local fitZ=math.max(1,footDepth*1.02/soleDepth)
 if fitX~=fitX or fitZ~=fitZ or fitX>1.40 or fitZ>1.30 then return nil end
 -- Minimum measured center correction: preserve existing offset whenever the
 -- fitted sole can still contain the foot. Never shift the sole vertically here.
 local maxX=math.max(0,(soleWidth*fitX-footWidth)*.5)
 local maxZ=math.max(0,(soleDepth*fitZ-footDepth)*.5)
 return fitX,fitZ,math.clamp(centerX,-maxX,maxX),math.clamp(centerZ,-maxZ,maxZ)
end

-- Exact Edo original binding meshes are thin instep pads. After the measured sole
-- seat, their tops can be buried below the native foot's upper plane.
-- Keep half of each pad embedded, never suspend it above the foot, and do not move
-- an already visible pad or resize/hide the native body.
function Fit.edoInstepLift(footWidth, footHeight, footDepth, x, y, z, width, height, depth)
 for _, n in {footWidth,footHeight,footDepth,x,y,z,width,height,depth} do
  if type(n)~="number" or n~=n or math.abs(n)==math.huge then return nil end
 end
 if math.min(footWidth,footHeight,footDepth,width,height,depth)<=0
  or height>footHeight*.45 or width<footWidth*.45 or width>footWidth
  or math.abs(x)+width*.5>footWidth*.5+.01
  or math.abs(z)+depth*.5>footDepth*.5+.01 then return nil end
 local top=footHeight*.5
 if y+height*.5>=top then return nil end
 local lift=top-y
 return if lift>0 and lift<=footHeight*.60 then lift else nil
end

-- The approved harbor evening GLB (Git blob 9bb6f3dea8dce6d2b8aebfe63edccbe47a970f68,
-- asset 119691195530713) has six untextured forest-wool pieces. A correctly imported
-- original green is not a gray/white import failure, but an explicit room dye still
-- needs to change it. No trim, unknown source, texture, variant or arbitrary color is eligible.
local HARBOR_OUTER_WOOL = {
	wardrobe_lowertorso_forest_wool = true, wardrobe_uppertorso_forest_wool = true,
	wardrobe_leftupperarm_forest_wool = true, wardrobe_leftlowerarm_forest_wool = true,
	wardrobe_rightupperarm_forest_wool = true, wardrobe_rightlowerarm_forest_wool = true,
}
local function harborOriginalWoolDye(key, id, partName, raw, explicitDye)
	if not explicitDye or key ~= "captain_source_itembox_harbor_evening" or id ~= 119691195530713
		or not HARBOR_OUTER_WOOL[partName:lower()] then return false end
	local function near(r, g, b)
		return math.abs(raw.R-r)<=1/255 and math.abs(raw.G-g)<=1/255 and math.abs(raw.B-b)<=1/255
	end
	-- Preserve both possible source importer representations; the current original
	-- recovery table uses RGB(55,81,56), within the sRGB quantization tolerance.
	return near(.038,.084,.040) or near(55/255,82/255,56/255) or near(55/255,81/255,56/255)
end

function Fit.source(D, ReplicatedStorage, CaptainSpawnAppearance, rt, character, key, name, bodyName, wardrobeSpec, garment)
	local CFrame, Vector3, Color3, Enum, Instance = rt.CFrame, rt.Vector3, rt.Color3, rt.Enum, rt.Instance
	local id = D.AssetIds["People/" .. key]
	local library = ReplicatedStorage:FindFirstChild("MareAssets")
	local shelf = library and library:FindFirstChild("People")
	local source = id and shelf and shelf:FindFirstChild(key)
	local root = character:FindFirstChild("HumanoidRootPart")
	local head = character:FindFirstChild("Head")
	local function recordWholeFit(stage)
		if not bodyName then character:SetAttribute("CaptainGarmentFitStage", stage) end
	end
	if not source or not source:IsA("Model") then recordWholeFit("SOURCE_NOT_READY"); return nil end
	if not (root and root:IsA("BasePart") and head and head:IsA("BasePart")) then recordWholeFit("BODY_NOT_READY"); return nil end
	local copy = source:Clone()
	copy.Name = name
	copy:SetAttribute("RegisteredAssetId", id)
	copy:SetAttribute("CaptainSourceKey", key)
	local parts = {}
	for _, child in copy:GetDescendants() do
		if child:IsA("LuaSourceContainer") or child:IsA("JointInstance") or child:IsA("Constraint")
			or child:IsA("Humanoid") or child:IsA("Animator") or child:IsA("Bone")
			or child:IsA("WrapLayer") or child:IsA("WrapTarget") then child:Destroy()
		elseif child:IsA("BasePart") and child.Transparency < 0.99 then table.insert(parts, child) end
	end
	local hasMesh = false
	for _, part in parts do
		if part:IsA("MeshPart") and part.MeshId ~= "" and part.Transparency < 0.95 then hasMesh = true; break end
	end
	if not hasMesh then recordWholeFit("SOURCE_WITHOUT_VISIBLE_MESH"); copy:Destroy(); return nil end
	for _,part in parts do
		CaptainSpawnAppearance.restoreFlatColor(part,key,id,Color3.fromRGB)
	end
	-- New item-box sources have exact named mesh pieces, not arbitrary CFrames from the client.
	local wardrobePieces = {}
	if wardrobeSpec then
		if #parts < 8 or #parts > 45 then copy:Destroy(); return nil end
		local chest, waist, hood
		for _, part in parts do
			local joint, rgb = D.MareWardrobe.resolvePiece(part.Name)
			local chosenDye = D.MareWardrobe.pieceDye(part.Name, character:GetAttribute("MareOutfitDye"))
			rgb = chosenDye or rgb
			if not joint or not part:IsA("MeshPart") then copy:Destroy(); return nil end
			wardrobePieces[part] = { joint = joint, rgb = rgb, explicitDye = chosenDye ~= nil }
			chest = chest or joint == "UpperTorso"
			waist = waist or joint == "LowerTorso"
			hood = hood or joint == "Head"
		end
		if not chest or not waist or (wardrobeSpec.hideHat and not hood) then copy:Destroy(); return nil end
	end
	local bounds, size = copy:GetBoundingBox()
	if size.X <= 0 or size.Y <= 0 or size.Z <= 0 then copy:Destroy(); return nil end
	local anchor = bodyName and character:FindFirstChild(bodyName) or root
	if not anchor or not anchor:IsA("BasePart") then copy:Destroy(); return nil end
	local dest
	local scale
	-- 현재 걷기/회전 자세 대신 기존 R15 Motor6D의 중립 관절 좌표를 사용한다.
	-- 실제 의상 메시만 변환하며 캐릭터 관절과 애니메이션은 수정하지 않는다.
	local rest = { [root] = CFrame.identity }
	if not bodyName then
		local motors = {}
		local function neutralAttachment(attachment)
			if not attachment then return nil, nil end
			local frame = attachment.CFrame
			local parent = attachment.Parent
			-- Native R15 endpoints can be inside Spine/Chest bones. CFrame is the
			-- authored rest offset; Transform would bake the current animation into the fit.
			while parent and parent:IsA("Bone") do
				frame = parent.CFrame * frame
				parent = parent.Parent
			end
			if parent and parent:IsA("BasePart") and parent.Parent == character then
				return parent, frame
			end
			return nil, nil
		end
		for _, joint in character:GetDescendants() do
			if joint:IsA("Motor6D") and joint.Part0 and joint.Part1
				and joint.Part0.Parent == character and joint.Part1.Parent == character then
				table.insert(motors, joint)
			-- The enabled avatar joint upgrade also applies to default national outfits.
			-- Use the actual neutral attachments for either garment path.
			elseif joint:IsA("AnimationConstraint") then
				local p0, c0 = neutralAttachment(joint.Attachment0)
				local p1, c1 = neutralAttachment(joint.Attachment1)
				if p0 and p1 and p0 ~= p1 then
					table.insert(motors, { Part0 = p0, Part1 = p1, C0 = c0, C1 = c1 })
				end
			end
		end
		local function resolveNeutral()
			for _ = 1, #motors do
				local changed = false
				for _, joint in motors do
					if rest[joint.Part0] and not rest[joint.Part1] then
						rest[joint.Part1] = rest[joint.Part0] * joint.C0 * joint.C1:Inverse()
						changed = true
					elseif rest[joint.Part1] and not rest[joint.Part0] then
						rest[joint.Part0] = rest[joint.Part1] * joint.C1 * joint.C0:Inverse()
						changed = true
					end
				end
				if not changed then break end
			end
		end
		resolveNeutral()
		-- Missing live joint objects must not discard a complete national outfit
		-- when the same real R15 body still has the exact paired neutral attachments.
		-- This reads existing anchors only; it never edits the character or uses its animated pose as rest.
		if not rest[head] or not rest[character:FindFirstChild("LeftLowerLeg")]
			or not rest[character:FindFirstChild("RightLowerLeg")] or not rest[character:FindFirstChild("RightLowerArm")]
			or not rest[character:FindFirstChild("LeftLowerArm")] then
			for _, pair in {
				{ "HumanoidRootPart", "LowerTorso", "Root" },
				{ "LowerTorso", "UpperTorso", "Waist" },
				{ "UpperTorso", "Head", "Neck" },
				{ "UpperTorso", "LeftUpperArm", "LeftShoulder" },
				{ "UpperTorso", "RightUpperArm", "RightShoulder" },
				{ "LeftUpperArm", "LeftLowerArm", "LeftElbow" },
				{ "RightUpperArm", "RightLowerArm", "RightElbow" },
				{ "LowerTorso", "LeftUpperLeg", "LeftHip" },
				{ "LowerTorso", "RightUpperLeg", "RightHip" },
				{ "LeftUpperLeg", "LeftLowerLeg", "LeftKnee" },
				{ "RightUpperLeg", "RightLowerLeg", "RightKnee" },
			} do
				local p0, p1 = character:FindFirstChild(pair[1]), character:FindFirstChild(pair[2])
				local key = pair[3] .. "RigAttachment"
				if p0 and p0:IsA("BasePart") and p1 and p1:IsA("BasePart") and not (rest[p0] and rest[p1]) then
					local a0, a1 = p0:FindFirstChild(key), p1:FindFirstChild(key)
					if a0 and a0.ClassName == "Attachment" and a1 and a1.ClassName == "Attachment" then
						table.insert(motors, { Part0 = p0, Part1 = p1, C0 = a0.CFrame, C1 = a1.CFrame })
					end
				end
			end
			resolveNeutral()
		end
		if not rest[head] then recordWholeFit("R15_NECK_NEUTRAL_NOT_READY"); copy:Destroy(); return nil end
	end
	if bodyName == "Head" then
		scale = head.Size.X * 1.38 / size.X
		dest = head.CFrame * CFrame.new(0, (head.Size.Y + size.Y * scale) * 0.5 - head.Size.Y * 0.16, 0)
	elseif bodyName == "LeftFoot" or bodyName == "RightFoot" then
		-- [신발 2026-12-24 오너 실게임 사진] 1.15/1.20배는 발보다 넓적한 배 모양으로 보였다 → 발 크기에 딱 맞추고 높이도 발 높이 1.4배로 제한.
		scale = math.min(anchor.Size.X * 1.0 / size.X, anchor.Size.Z * 1.05 / size.Z, anchor.Size.Y * 1.4 / size.Y)
		dest = anchor.CFrame * CFrame.new(0, (size.Y * scale - anchor.Size.Y) * 0.5, -anchor.Size.Z * 0.06)
	elseif bodyName == "UpperTorso" or bodyName == "LowerTorso" then
		local waist = bodyName == "LowerTorso"
		local point = anchor:FindFirstChild(if waist then "WaistFrontAttachment" else "BodyFrontAttachment")
		local seat = if point and point:IsA("Attachment") then point.Position else Vector3.zero
		scale = anchor.Size.X * 0.29 / size.X
		local x = seat.X + (if waist then anchor.Size.X * 0.22 else 0)
		local y = seat.Y - (if waist then size.Y * scale * 0.25 else 0)
		local front = captainSourceFront(Vector3, anchor, garment, x, y, math.max(-seat.Z, anchor.Size.Z * 0.5))
		-- Seat the back of the original prop, rather than its centre, on the cloth.
		dest = anchor.CFrame * CFrame.new(x, y, -front - size.Z * scale * 0.5)
	else
		-- 신발은 별도 슬롯이므로 옷자락의 끝은 실제 중립 자세의 종아리 하단으로 맞춘다.
		local left = character:FindFirstChild("LeftLowerLeg")
		local right = character:FindFirstChild("RightLowerLeg")
		if not left or not right or not rest[left] or not rest[right] then
			recordWholeFit("R15_LEG_NEUTRAL_NOT_READY"); copy:Destroy(); return nil
		end
		local bottom = math.min(rest[left].Position.Y - left.Size.Y * 0.5, rest[right].Position.Y - right.Size.Y * 0.5)
		local top = rest[head].Position.Y - head.Size.Y * 0.36
		if top <= bottom then copy:Destroy(); return nil end
		if wardrobeSpec then
			-- A high hood/low coat hem is not the body height. Fit the documented
			-- real collar-to-shin coordinates, then keep that extra drape/space.
			local frame = wardrobeSpec.frame
			local lo, hi = frame.lo, frame.hi
			local sx, sy, sz = hi[1] - lo[1], hi[2] - lo[2], hi[3] - lo[3]
			local body = frame.bodyTop - frame.bodyBottom
			scale = (top - bottom) * sy / (size.Y * body)
			local offX = (lo[1] + hi[1]) * 0.5 * size.X * scale / sx
			local offY = bottom + ((lo[2] + hi[2]) * 0.5 - frame.bodyBottom) * (top - bottom) / body
			local offZ = (lo[3] + hi[3]) * 0.5 * size.Z * scale / sz
			dest = root.CFrame * CFrame.new(offX, offY, offZ)
		else
			scale = (top - bottom) / size.Y
			dest = root.CFrame * CFrame.new(0, (top + bottom) * 0.5, 0)
		end
	end
	if scale ~= scale or scale <= 0 or scale == math.huge then copy:Destroy(); return nil end
	copy:ScaleTo(copy:GetScale() * scale)
	bounds, size = copy:GetBoundingBox()
	local modelFrame = copy:GetPivot()
	-- Imported GLBs preserve their relative rotations. Use world-aligned bounds centre to avoid a rotated primary-part offset.
	copy:PivotTo(dest * CFrame.new(modelFrame.Position - bounds.Position) * modelFrame.Rotation)
	-- The registered Edo sandals are open footwear: their sole top belongs under
	-- the native foot, not halfway through it. The single straw hat seats on
	-- the head crown. Use only the exact regional source pieces verified in Studio.
	local edoLeft = bodyName == "LeftFoot" and key == "captain_source_captain_japan_shoe_left" and id == 94496862499408
	local edoRight = bodyName == "RightFoot" and key == "captain_source_captain_japan_shoe_right" and id == 88174656520582
	local edoShoe = edoLeft or edoRight
	local edoHat = bodyName == "Head" and key == "captain_source_captain_japan_hat"
	if edoShoe or edoHat then
		local named = if edoShoe then "Footwear sole" else "Tapered straw hat"
		-- Both exact registered node and mesh names are in the approved source GLBs.
		-- Roblox import may retain either name; do not accept an arbitrary suffix or other source.
		local meshAlias = if edoLeft then "Footwear sole.022" elseif edoRight then "Footwear sole.023" else nil
		local seatPart
		local instepParts
		local duplicateSeat = false
		local meshCount = 0
		for _, part in parts do
			if part:IsA("MeshPart") and part.MeshId ~= "" then
				meshCount += 1
				if part.Name == named or (meshAlias and part.Name == meshAlias) then
					if seatPart then duplicateSeat = true else seatPart = part end
				end
			end
		end
		if seatPart and not duplicateSeat and meshCount == (if edoShoe then 4 else 1) then
			if edoShoe then
				-- Exact source GLBs have untextured warm brown material factors.
				-- Roblox can import them as default grey/white; restore only a complete
				-- identified four-piece matching source, and preserve any real texture or variant.
				local slots = {
					{ node="Footwear sole", mesh=if edoLeft then "Footwear sole.022" else "Footwear sole.023", rgb={143,121,86} },
					{ node="Footwear upper", mesh=if edoLeft then "Footwear upper.022" else "Footwear upper.023", rgb={177,151,108} },
					{ node="Woven instep binding", mesh=if edoLeft then "Woven instep binding.026" else "Woven instep binding.028", rgb={189,162,116} },
					{ node="Woven instep binding.001", mesh=if edoLeft then "Woven instep binding.027" else "Woven instep binding.029", rgb={143,121,86} },
				}
				local identified, valid = {}, true
				for _, piece in parts do
					if not (piece:IsA("MeshPart") and piece.MeshId ~= "") then continue end
					local found
					for i, slot in slots do
						if piece.Name == slot.node or piece.Name == slot.mesh then
							if identified[i] then valid = false end
							identified[i] = piece; found = true; break
						end
					end
					if not found then valid = false end
				end
				if valid then
					for i = 1, #slots do if not identified[i] then valid = false; break end end
				end
				if valid then
					for i, piece in identified do
						local raw = piece.Color
						local gray = math.abs(raw.R - 163/255) <= 1/255 and math.abs(raw.G - 162/255) <= 1/255 and math.abs(raw.B - 165/255) <= 1/255
						local white = raw.R >= .94 and raw.G >= .94 and raw.B >= .94
						if (gray or white) and piece.TextureID == "" and piece.MaterialVariant == "" and not piece:FindFirstChildOfClass("SurfaceAppearance") then
							local rgb = slots[i].rgb
							piece.Color = Color3.fromRGB(rgb[1],rgb[2],rgb[3])
						end
					end
				end
				local soleFrame=anchor.CFrame:ToObjectSpace(seatPart.CFrame)
				local function axisAligned(v)
					return math.max(math.abs(v.X),math.abs(v.Y),math.abs(v.Z))>=.999
				end
				local function extent(frame, size, axis)
					return math.abs(frame.RightVector[axis])*size.X+math.abs(frame.UpVector[axis])*size.Y+math.abs(frame.LookVector[axis])*size.Z
				end
				local sx,sz,newX,newZ=Fit.edoSoleFootprint(extent(soleFrame,seatPart.Size,"X"),extent(soleFrame,seatPart.Size,"Z"),
					anchor.Size.X,anchor.Size.Z,soleFrame.X,soleFrame.Z)
				local frames={}
				if sx then
					for _,piece in parts do
						if piece:IsA("MeshPart") and piece.MeshId~="" then
							local frame=anchor.CFrame:ToObjectSpace(piece.CFrame)
							if not (axisAligned(frame.RightVector) and axisAligned(frame.UpVector) and axisAligned(frame.LookVector)) then table.clear(frames); break end
							table.insert(frames,{piece=piece,frame=frame})
						end
					end
				end
				if #frames==4 then
					if valid then instepParts={identified[3],identified[4]} end
					local function factor(v) return math.abs(v.X)*sx+math.abs(v.Y)+math.abs(v.Z)*sz end
					for _,row in frames do
						local piece,frame=row.piece,row.frame
						piece.Size=piece.Size*Vector3.new(factor(frame.RightVector),factor(frame.UpVector),factor(frame.LookVector))
						local x=newX+(frame.X-soleFrame.X)*sx
						local z=newZ+(frame.Z-soleFrame.Z)*sz
						piece.CFrame=anchor.CFrame*CFrame.new(x,frame.Y,z)*frame.Rotation
					end
				end
			end
			local cf = anchor.CFrame:ToObjectSpace(seatPart.CFrame)
			local extentY = (math.abs(cf.RightVector.Y) * seatPart.Size.X
				+ math.abs(cf.UpVector.Y) * seatPart.Size.Y
				+ math.abs(cf.LookVector.Y) * seatPart.Size.Z) * 0.5
			local delta = if edoShoe then -anchor.Size.Y * 0.5 - (cf.Position.Y + extentY)
				else anchor.Size.Y * 0.5 - 0.02 - (cf.Position.Y - extentY)
			if delta == delta and math.abs(delta) <= 0.35 then
				copy:PivotTo(copy:GetPivot() + anchor.CFrame.UpVector * delta)
				if instepParts and anchor:IsA("MeshPart") and anchor.MeshId~="" then
					-- Both original binding pads must have a measured in-foot footprint
					-- and bounded burial depth. Move them together or retain the prior fit.
					local lifts={}
					for i,piece in instepParts do
						local frame=anchor.CFrame:ToObjectSpace(piece.CFrame)
						local function localExtent(axis)
							return math.abs(frame.RightVector[axis])*piece.Size.X+math.abs(frame.UpVector[axis])*piece.Size.Y+math.abs(frame.LookVector[axis])*piece.Size.Z
						end
						lifts[i]=Fit.edoInstepLift(anchor.Size.X,anchor.Size.Y,anchor.Size.Z,frame.X,frame.Y,frame.Z,
							localExtent("X"),localExtent("Y"),localExtent("Z"))
					end
					if lifts[1] and lifts[2] then
						for i,piece in instepParts do piece.CFrame+=anchor.CFrame.UpVector*lifts[i] end
						copy:SetAttribute("MareEdoInstepLift",string.format("%.3f/%.3f",lifts[1],lifts[2]))
					end
				end
			end
		end
	end
	-- Move the actual cap/coif/scarf rim to the crown, not the low veil or chin tie.
	if bodyName=="Head" then
		local delta,known=Fit.femaleHatSeat(key,id,parts,head)
		if known then
			if delta==nil then copy:Destroy();return nil end
			copy:PivotTo(copy:GetPivot()+head.CFrame.UpVector*delta)
			copy:SetAttribute("MareCaptainHatSeat",true)
		end
	end
	for _, part in parts do
		if not part.Parent then continue end
		if not part:IsA("MeshPart") then part.Transparency = 1 end
		local target = anchor
		if wardrobeSpec then
			local slot = wardrobePieces[part]
			target = slot and character:FindFirstChild(slot.joint)
			if not (target and target:IsA("BasePart") and rest[target]) then copy:Destroy(); return nil end
			part.CFrame = target.CFrame * (root.CFrame * rest[target]):ToObjectSpace(part.CFrame)
			local rgb = slot.rgb
			local raw = part.Color
			local appearance = part:FindFirstChildOfClass("SurfaceAppearance")
			if not copy:GetAttribute("MareOutfitPieceDiag") then
				-- Studio 진단: 흰색 원인(재질·텍스처·SurfaceAppearance·수입 색)을 첫 조각에서 기록한다.
				copy:SetAttribute("MareOutfitPieceDiag", string.format("%s mat=%s tex=%s sa=%s mv=%s rgb=%d,%d,%d", part.Name, part.Material.Name,
					tostring(part.TextureID ~= ""), tostring(appearance ~= nil), tostring(part.MaterialVariant ~= ""),
					math.floor(raw.R * 255 + .5), math.floor(raw.G * 255 + .5), math.floor(raw.B * 255 + .5)))
			end
			if rgb and appearance and part.TextureID == "" then
				-- 수입기가 흰 SurfaceAppearance를 붙인 경우: 바탕 지도에 원래 천색을 곱한다(지도는 그대로).
				local sc = appearance.Color
				if sc.R >= 0.94 and sc.G >= 0.94 and sc.B >= 0.94 then appearance.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3]) end
			end
			if rgb and part.TextureID == "" and part.MaterialVariant == "" and not appearance then
				-- Studio 실측(run 50837643142): 색 배율만 있는 원본(텍스처 없음)이 기본 회색이 아니라 흰색으로 수입돼
				-- 연회복이 하얗게 보였다. 기본 회색과 흰색 둘 다 원래 천색으로 복원한다.
				local defaultGray = math.abs(raw.R - 163/255) <= 1/255 and math.abs(raw.G - 162/255) <= 1/255 and math.abs(raw.B - 165/255) <= 1/255
				local importedWhite = raw.R >= 0.94 and raw.G >= 0.94 and raw.B >= 0.94
				if defaultGray or importedWhite or harborOriginalWoolDye(key, id, part.Name, raw, slot.explicitDye) then
					part.Color = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
				end
				part.Material = if rgb[4] then Enum.Material.Metal else Enum.Material.Fabric
				part.Reflectance = if rgb[4] then 0.025 else 0
			end
		elseif not bodyName then
			local rel = root.CFrame:PointToObjectSpace(part.Position)
			local word = part.Name:lower()
			local limb
			-- 원본 재단 이름으로 부위를 분리하고 좌우는 실제 R15 관절 위치로 결정한다.
			local segment
			if word:find("sleeve") or word:find("cuff") or word:find("shoulder wing") then
				segment = if word:find("facing") or word:find("cuff") then "LowerArm" else "UpperArm"
			elseif word:find("ankle tie") or word:find("daenim") then
				segment = "LowerLeg"
			elseif word:find("trouser") or word:find("breeches") or word:find("baji") then
				segment = "UpperLeg"
			elseif word:find("skirt") or word:find("chima") or word:find("hakama") or word:find("hem")
				or word:find("obi") or word:find("lower wrap") or word:find("waist") or word:find("belt")
				or word:find("woven closure") then
				limb = "LowerTorso"
			else
				limb = "UpperTorso"
			end
			if segment then
				local left = character:FindFirstChild("Left" .. segment)
				local right = character:FindFirstChild("Right" .. segment)
				if not left or not right or not rest[left] or not rest[right] then copy:Destroy(); return nil end
				target = if math.abs(rel.X - rest[left].Position.X) <= math.abs(rel.X - rest[right].Position.X) then left else right
			else
				target = character:FindFirstChild(limb)
			end
			if not target or not rest[target] then copy:Destroy(); return nil end
			-- 중립 착용 위치에서 현재 실제 관절 자세로 옮겨 움직이는 중에도 어긋나지 않게 한다.
			part.CFrame = target.CFrame * (root.CFrame * rest[target]):ToObjectSpace(part.CFrame)
		end
		if target:IsA("BasePart") then
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, false, true
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1, weld.Parent = target, part, part
		end
	end
	copy.Parent = character
	recordWholeFit("REGISTERED_MODEL_MOUNTED")
	-- 이미 맞춘 단일 고정형 원본은 주민과 같은 공식 Accessory 구조로 전환한다.
	if bodyName then
		local wearableKey = key:gsub("^captain_source_", "")
		local converted = D.OfficialAdvancedRig.convertWearable(copy, wearableKey, anchor, character, Instance.new, Enum.AccessoryType)
		if converted then copy:Destroy(); return converted end
	end
	return copy
end

return Fit
