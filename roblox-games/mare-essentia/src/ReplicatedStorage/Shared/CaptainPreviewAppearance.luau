--!nonstrict
-- Only the current player's genuinely installed, registered outfit belongs in the captain portrait.
-- This module observes the existing server appearance pipeline; it never equips or replaces a character.
local Preview = {}
local slots = {
	CaptainOutfit=true, CaptainHair=true, CaptainBeard=true, CaptainHat=true, CaptainAccessory=true,
	CaptainLeftShoe=true, CaptainRightShoe=true,
}
local body = {Head=true, UpperTorso=true, LowerTorso=true, HumanoidRootPart=true}
local states = {registered_whole_garment=true, registered_game_mesh=true}
local function visibleMesh(piece)
	for _, node in piece:GetDescendants() do
		if node:IsA("MeshPart") and node.MeshId ~= "" and node.Transparency < 0.95 then
			return true
		end
		if node:IsA("SpecialMesh") and node.MeshId ~= "" and node.Parent:IsA("BasePart") and node.Parent.Transparency < 0.95 then
			return true
		end
	end
	return false
end

function Preview.ready(character, portrait, approvedOutfits, ids, r15RigType, detachedCopy)
	if not character or not detachedCopy and not character.Parent or type(portrait)~="string" or portrait=="" then return nil end
	local humanoid=character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.RigType~=r15RigType then return nil end
	for name in body do
		local part=character:FindFirstChild(name)
		if not part or not part:IsA("BasePart") then return nil end
	end
	if character:GetAttribute("CaptainPortraitLook")~=portrait or not states[character:GetAttribute("CaptainWearableStatus")] then return nil end
	local outfit=character:FindFirstChild("CaptainOutfit")
	if not outfit or not outfit:IsA("Model") and not outfit:IsA("Accessory") then return nil end
	if not approvedOutfits[outfit:GetAttribute("RegisteredAssetId")] or not visibleMesh(outfit) then return nil end
	-- Do not display a bald intermediate clone when the server has selected an approved separate hairstyle.
	local hairKey=character:GetAttribute("MareSharedHairKey")
	local expectedHair=type(hairKey)=="string" and ids["People/"..hairKey]
	if expectedHair then
		local hair=character:FindFirstChild("CaptainHair")
		if not hair or hair:GetAttribute("MareCaptainSlot")~=true or hair:GetAttribute("CaptainSlotKey")~=hairKey
			or hair:GetAttribute("RegisteredAssetId")~=expectedHair or not visibleMesh(hair) then return nil end
	end
	return outfit
end

local function disconnectAll(list)
	for _, connection in list do connection:Disconnect() end
	table.clear(list)
end

function Preview.watch(player, frame, ids, getPortrait, draw, defer, r15RigType)
	local approvedOutfits={}
	for key,id in ids do
		if type(id)=="number" and id>0 and (string.match(key,"^People/outfit_captain_") or string.match(key,"^People/captain_source_")) then
			approvedOutfits[id]=true
		end
	end
	local frameSignals, characterSignals, pieceSignals = {}, {}, {}
	local character=nil
	local living,queued=true,false
	local previous=nil
	local function refresh()
		if not living or not frame.Parent then return end
		local portrait=getPortrait()
		local outfit=Preview.ready(character,portrait,approvedOutfits,ids,r15RigType)
		local snapshot={portrait or false, outfit and character or false, outfit or false}
		if outfit then
			-- Models can replicate their descendants after their parent. A later part must not leave a partial clone frozen.
			table.insert(snapshot,#outfit:GetDescendants())
			for _,name in {"CaptainHair","CaptainBeard","CaptainHat","CaptainAccessory","CaptainLeftShoe","CaptainRightShoe"} do
				local piece=character:FindFirstChild(name)
				table.insert(snapshot,piece or false)
				table.insert(snapshot,if piece then #piece:GetDescendants() else 0)
			end
		end
		local changed=not previous or #previous~=#snapshot
		if not changed then
			for i,v in snapshot do if v~=previous[i] then changed=true; break end end
		end
		if changed then
			previous=snapshot
			draw(outfit and character or nil,portrait,function(copy)
				-- Roblox may omit an unarchivable nested outfit even when the character itself clones.
				return Preview.ready(copy,portrait,approvedOutfits,ids,r15RigType,true)~=nil
			end)
		end
	end
	local function schedule()
		if not living or queued then return end
		queued=true
		defer(function()
			queued=false
			refresh()
		end)
	end
	local function watchPieces()
		disconnectAll(pieceSignals)
		if not character then return end
		for name in slots do
			local piece=character:FindFirstChild(name)
			if piece then
				for _,attr in {"RegisteredAssetId","CaptainSlotKey","MareCaptainSlot"} do
					table.insert(pieceSignals,piece:GetAttributeChangedSignal(attr):Connect(schedule))
				end
			end
		end
	end
	local function bind(nextCharacter)
		disconnectAll(characterSignals)
		disconnectAll(pieceSignals)
		character=nextCharacter
		if character then
			for _,attr in {"CaptainPortraitLook","CaptainWearableStatus","MareWardrobeEquipped","MareSharedHairKey"} do
				table.insert(characterSignals,character:GetAttributeChangedSignal(attr):Connect(schedule))
			end
			local current=character
			local function childChanged(child)
				if slots[child.Name] then watchPieces(); schedule()
				elseif body[child.Name] or child:IsA("Humanoid") then schedule() end
			end
			table.insert(characterSignals,current.ChildAdded:Connect(childChanged))
			table.insert(characterSignals,current.ChildRemoved:Connect(childChanged))
			local function meshChanged(child)
				if child:IsA("MeshPart") or child:IsA("SpecialMesh") then
					local at=child.Parent
					while at and at.Parent~=current do at=at.Parent end
					if at and slots[at.Name] then schedule() end
				end
			end
			table.insert(characterSignals,current.DescendantAdded:Connect(meshChanged))
			table.insert(characterSignals,current.DescendantRemoving:Connect(meshChanged))
			watchPieces()
		end
		refresh()
	end
	table.insert(frameSignals,frame.Destroying:Connect(function()
		living=false
		disconnectAll(frameSignals)
		disconnectAll(characterSignals)
		disconnectAll(pieceSignals)
	end))
	table.insert(frameSignals,player.CharacterAdded:Connect(bind))
	table.insert(frameSignals,player.CharacterRemoving:Connect(function(old)
		if character==old then bind(nil) end
	end))
	bind(player.Character)
end
return Preview
