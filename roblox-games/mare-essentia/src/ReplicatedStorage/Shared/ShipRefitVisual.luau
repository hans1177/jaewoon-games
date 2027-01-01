-- Cosmetic, client-only swap for the shipyard viewport. Common hull stays in place.
local Visual = {}

local function rolePart(node, ship, slot)
	if not node:IsA("MeshPart") then return nil end
	local prefix = ship .. "_"
	for _, label in { node.Name, node.Parent and node.Parent.Name or "" } do
		label = string.lower(label)
		if string.sub(label, 1, #prefix) == prefix then
			local role, material = string.match(string.sub(label, #prefix + 1), "^([%w]+)_([%w]+)$")
			if role == slot then return label end
		end
	end
	return nil
end

local function parts(model, ship, role)
	local result = {}
	for _, node in model:GetDescendants() do
		local key = rolePart(node, ship, role)
		if key then
			if result[key] then return nil end -- importer ambiguity: leave the original intact
			result[key] = node
		end
	end
	return result
end

local function sameSize(a, b)
	return (a.Size - b.Size).Magnitude <= math.max(a.Size.Magnitude * .005, .0005)
end

function Visual.swap(model, donor, ship, slot, create)
	if slot ~= "armor" and slot ~= "cannons" then return nil end
	local original, replacement = parts(model, ship, slot), parts(donor, ship, slot)
	if not original or not replacement or next(replacement) == nil then return nil end
	local hull, donorHull = parts(model, ship, "hull"), parts(donor, ship, "hull")
	if not hull or not donorHull then return nil end
	local align
	local jointCount = 0
	for name, ref in hull do
		local match = donorHull[name]
		if match and sameSize(ref, match) then
			local frame = ref.CFrame * match.CFrame:Inverse()
			if not align then align = frame end
			local delta = align:ToObjectSpace(frame)
			local x, y, z = delta:ToOrientation()
			if delta.Position.Magnitude > .015 or math.max(math.abs(x),math.abs(y),math.abs(z)) > .015 then return nil end
			jointCount += 1
		end
	end
	if not align or jointCount < 2 then return nil end
	local staged = create("Folder")
	staged.Name = "Refit_" .. slot
	local count = 0
	for name, part in replacement do
		local clone = part:Clone()
		if not clone then staged:Destroy(); return nil end
		clone.Name = name
		clone.CFrame = align * part.CFrame
		clone.Anchored = true
		clone.CanCollide = false
		clone.CanTouch = false
		clone.CanQuery = false
		clone.Parent = staged
		count += 1
	end
	if count == 0 then staged:Destroy(); return nil end
	local previous = model:FindFirstChild(staged.Name)
	for _, part in original do part:Destroy() end
	if previous then previous:Destroy() end
	staged.Parent = model
	return staged
end

local function focus(world, targets, reducedMotion, runtime)
	if not targets or not next(targets) then return end
	local lo, hi
	for _, part in targets do
		local mid = part.Position
		local ext = part.Size * .5
		local mn, mx = mid - ext, mid + ext
		lo = if lo then lo:Min(mn) else mn
		hi = if hi then hi:Max(mx) else mx
	end
	local pointer = runtime.create("Part")
	pointer.Name = "RefitPartFocus"
	pointer.Size = hi - lo + runtime.vector(.12, .12, .12)
	pointer.Position = (lo + hi) * .5
	pointer.Transparency = 1
	pointer.Anchored = true
	pointer.CanCollide = false
	pointer.CanTouch = false
	pointer.CanQuery = false
	pointer.Parent = world
	local box = runtime.create("SelectionBox")
	box.Adornee = pointer
	box.Color3 = runtime.color(245, 198, 94)
	box.LineThickness = .025
	box.SurfaceTransparency = 1
	box.Parent = pointer
	if not reducedMotion then
		runtime.delay(2.4, function() pointer:Destroy() end)
	end
end

function Visual.mark(world, model, ship, slot, staged, reducedMotion, runtime)
	local targets = if staged then staged:GetChildren() else parts(model, ship, slot)
	focus(world, targets, reducedMotion, runtime)
end

return Visual
