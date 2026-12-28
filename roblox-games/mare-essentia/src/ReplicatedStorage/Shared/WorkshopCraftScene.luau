--!nonstrict
-- Client-only workshop presentation. No remotes, rewards, cargo or saved quality.
-- Success merely asks the caller to submit the existing WorkshopProcess selection.
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local M = {}

local MODES = {
	r_cloth_wool = { "양모 실 정리", "날실 맞추기", "씨실 오가기", "직물 검사", "sfx_sail_fabric" },
	r_cloth_cotton = { "면사 정리", "날실 맞추기", "씨실 오가기", "직물 검사", "sfx_sail_fabric" },
	r_fine_glass = { "유리 소재 확인", "틀 위치 맞추기", "표면 고르기", "유리 세공 검사", "sfx_workshop_chop" },
	r_leather = { "가죽 펼치기", "표면 손질", "가장자리 정리", "가죽 검사", "sfx_workshop_chop" },
	r_fur_goods = { "모피 정리", "재료 맞추기", "마감 정렬", "제품 검사", "sfx_workshop_chop" },
	r_dye = { "염료 준비", "직물 위치 맞추기", "염색 상태 확인", "직물 검사", "sfx_sail_fabric" },
}
local DEFAULT = { "소재 준비", "가공 위치 맞추기", "마감 정리", "제품 검사", "sfx_workshop_chop" }
local INK, PAPER = Color3.fromRGB(255, 239, 210), Color3.fromRGB(54, 36, 26)
local GOLD, GREEN = Color3.fromRGB(218, 170, 95), Color3.fromRGB(88, 157, 113)
local DARK = Color3.fromRGB(32, 25, 22)

local function block(parent, class, name, pos, size, color)
	local obj = Instance.new(class)
	obj.Name, obj.Position, obj.Size = name, pos, size
	obj.BorderSizePixel = 0
	obj.BackgroundColor3 = color
	obj.Parent = parent
	return obj
end

local function rounded(obj, radius)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = obj
end

local function label(parent, name, text, pos, size, maxSize)
	local l = block(parent, "TextLabel", name, pos, size, DARK)
	l.BackgroundTransparency = 1
	l.Font, l.Text, l.TextColor3 = Enum.Font.GothamBold, text, INK
	l.TextScaled, l.TextWrapped = true, true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize, limit.MaxTextSize = 12, maxSize
	limit.Parent = l
	return l
end

local function button(parent, name, text, pos, size)
	local b = block(parent, "TextButton", name, pos, size, GOLD)
	b.Font, b.Text, b.TextColor3 = Enum.Font.GothamBold, text, DARK
	b.TextScaled, b.TextWrapped = true, true
	rounded(b, 10)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize, limit.MaxTextSize = 12, 23
	limit.Parent = b
	return b
end

local MODEL_KEYS = { wool = true, cotton = true, leather = true, glass = true, p_fine_glass = true }
local function art(parent, name, asset, pos, size, id)
	if id and MODEL_KEYS[id] then
		local lib = ReplicatedStorage:FindFirstChild("MareAssets")
		local cargo = lib and lib:FindFirstChild("Cargo")
		local template = cargo and cargo:FindFirstChild(id)
		if template and template:IsA("Model") and template:FindFirstChildWhichIsA("MeshPart", true) then
			local viewport = block(parent, "ViewportFrame", name, pos, size, PAPER)
			viewport.BackgroundTransparency = 1
			local ok = pcall(function()
				local world = Instance.new("WorldModel")
				world.Parent = viewport
				local model = template:Clone()
				for _, node in model:GetDescendants() do
					if node:IsA("LuaSourceContainer") then node:Destroy()
					elseif node:IsA("BasePart") then
						node.Anchored, node.CanCollide, node.CanTouch, node.CanQuery = true, false, false, false
					end
				end
				model.Parent = world
				local cf, extent = model:GetBoundingBox()
				local radius = math.max(extent.X, extent.Y, extent.Z)
				assert(radius > 0 and radius < 1000, "invalid cargo bounds")
				local camera = Instance.new("Camera")
				camera.FieldOfView = 35
				camera.CFrame = CFrame.lookAt(cf.Position + Vector3.new(1.6, 0.9, 1.7) * radius, cf.Position)
				camera.Parent = viewport
				viewport.CurrentCamera = camera
			end)
			if ok then return viewport end
			viewport:Destroy()
		end
	end
	if not asset then return nil end
	local image = block(parent, "ImageLabel", name, pos, size, PAPER)
	image.BackgroundTransparency = 1
	image.ScaleType = Enum.ScaleType.Fit
	image.Image = if type(asset) == "number" or tonumber(asset) then "rbxassetid://" .. tostring(asset) else tostring(asset)
	return image
end

function M.run(opts)
	if opts.playerGui:FindFirstChild("WorkshopCraftScene") then return false end
	local gui = Instance.new("ScreenGui")
	gui.Name = "WorkshopCraftScene"
	gui.ResetOnSpawn, gui.DisplayOrder = true, 75
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local connections = {}
	local finished, accepted = false, false
	local function bind(signal, fn)
		table.insert(connections, signal:Connect(fn))
	end
	local function finish(result)
		if finished then return end
		finished, accepted = true, result == true
	end
	local ok, err = pcall(function()
		local profile = MODES[opts.recipeId] or DEFAULT
		local backdrop = block(gui, "Frame", "Backdrop", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), DARK)
		backdrop.Active = true
		local panel = block(backdrop, "Frame", "Worktop", UDim2.fromScale(0.04, 0.03), UDim2.fromScale(0.92, 0.94), PAPER)
		rounded(panel, 14)
		local grad = Instance.new("UIGradient")
		grad.Rotation = 90
		grad.Color = ColorSequence.new(Color3.fromRGB(109, 78, 48), Color3.fromRGB(51, 33, 25))
		grad.Parent = panel
		label(panel, "Title", "공방 · " .. tostring(opts.outputName or "가공품"), UDim2.fromScale(0.035, 0.015), UDim2.fromScale(0.68, 0.10), 25)
		local timer = label(panel, "Time", "90초", UDim2.fromScale(0.76, 0.015), UDim2.fromScale(0.21, 0.10), 18)
		local phaseLabel = label(panel, "Phase", "", UDim2.fromScale(0.04, 0.12), UDim2.fromScale(0.92, 0.085), 22)
		local mat = block(panel, "Frame", "MaterialBoard", UDim2.fromScale(0.06, 0.215), UDim2.fromScale(0.88, 0.28), DARK)
		rounded(mat, 12)
		local input = art(mat, "InputArt", opts.inputArt, UDim2.fromScale(0.04, 0.04), UDim2.fromScale(0.40, 0.65), opts.inputId)
		local output = art(mat, "OutputArt", opts.outputArt, UDim2.fromScale(0.56, 0.04), UDim2.fromScale(0.40, 0.65), opts.outputId)
		if output then
			if output:IsA("ImageLabel") then output.ImageTransparency = 0.65 else output.Visible = false end
		end
		label(mat, "Arrow", "→", UDim2.fromScale(0.44, 0.1), UDim2.fromScale(0.12, 0.55), 25)
		label(mat, "Input", tostring(opts.inputLabel or "소재"), UDim2.fromScale(0.035, 0.70), UDim2.fromScale(0.41, 0.26), 16)
		label(mat, "Output", tostring(opts.outputName or "가공품"), UDim2.fromScale(0.555, 0.70), UDim2.fromScale(0.41, 0.26), 16)
		local hint = label(panel, "Hint", "", UDim2.fromScale(0.055, 0.51), UDim2.fromScale(0.89, 0.09), 18)
		local track = block(panel, "Frame", "AlignmentTrack", UDim2.fromScale(0.08, 0.61), UDim2.fromScale(0.84, 0.11), DARK)
		track.Active = true; rounded(track, 9)
		local zone = block(track, "Frame", "Target", UDim2.fromScale(0.4, 0.12), UDim2.fromScale(0.22, 0.76), GREEN)
		rounded(zone, 6)
		local marker = block(track, "Frame", "MaterialMarker", UDim2.fromScale(0.1, 0.02), UDim2.fromScale(0.055, 0.96), INK)
		marker.AnchorPoint = Vector2.new(0.5, 0); rounded(marker, 6)
		local progress = block(panel, "Frame", "ProgressTrack", UDim2.fromScale(0.08, 0.74), UDim2.fromScale(0.84, 0.035), DARK)
		local fill = block(progress, "Frame", "ProgressFill", UDim2.fromScale(0, 0), UDim2.fromScale(0, 1), GREEN)
		local quit = button(panel, "Cancel", "취소", UDim2.fromScale(0.055, 0.825), UDim2.fromScale(0.30, 0.135))
		local work = button(panel, "Work", "가공", UDim2.fromScale(0.39, 0.825), UDim2.fromScale(0.555, 0.135))
		quit.BackgroundColor3 = Color3.fromRGB(153, 112, 95)

		local stage, pos, aligned = 1, 0.13, 0
		local stageTime = os.clock()
		local target, radius = 0.5, 0.12
		local durations = { 10, 16, 20 }
		local drag, startX, startPos
		local canAdvance = false
		local ready = false
		local function sound(key)
			if opts.Sfx then pcall(opts.Sfx.play, key, 0.45) end
		end
		local function updateStage()
			phaseLabel.Text = string.format("%d/4 · %s", stage, profile[stage])
			canAdvance, aligned, stageTime = false, 0, os.clock()
			drag = nil
			if output then
				if output:IsA("ImageLabel") then output.ImageTransparency = math.max(0, 0.75 - stage * 0.20)
				else output.Visible = stage >= 3 end
			end
			if input then
				if input:IsA("ImageLabel") then input.ImageTransparency = math.max(0, (stage - 1) * 0.14)
				else input.Visible = stage < 4 end
			end
			work.Text = if stage == 4 then "완료 · 장부 확인" else "가공"
			ready = stage == 4
			track.Visible = not ready
			if ready then
				fill.Size = UDim2.fromScale(1, 1)
				hint.Text = "작업 동작 완료. 실제 가공 결과는 서버 장부에서 확인한다."
				work.BackgroundColor3 = GREEN
			else
				pos = if stage == 2 then 0.8 else 0.13
				fill.Size = UDim2.fromScale(0, 1)
				work.BackgroundColor3 = Color3.fromRGB(126, 111, 91)
			end
		end
		bind(track.InputBegan, function(io)
			if finished or ready or drag then return end
			if io.UserInputType == Enum.UserInputType.Touch or io.UserInputType == Enum.UserInputType.MouseButton1 then
				drag, startX, startPos = io, io.Position.X, pos
			end
		end)
		bind(UserInputService.InputChanged, function(io)
			if not drag or finished or ready then return end
			if io == drag or (drag.UserInputType == Enum.UserInputType.MouseButton1 and io.UserInputType == Enum.UserInputType.MouseMovement) then
				pos = math.clamp(startPos + (io.Position.X - startX) / math.max(1, track.AbsoluteSize.X), 0.03, 0.97)
			end
		end)
		bind(UserInputService.InputEnded, function(io)
			if io == drag or (drag and drag.UserInputType == Enum.UserInputType.MouseButton1 and io.UserInputType == Enum.UserInputType.MouseButton1) then drag = nil end
		end)
		bind(UserInputService.WindowFocusReleased, function() drag = nil end)
		local me = game:GetService("Players").LocalPlayer
		if me then bind(me.CharacterAdded, function() finish(false) end) end
		bind(UserInputService.InputBegan, function(io, consumed)
			if finished or consumed then return end
			if io.KeyCode == Enum.KeyCode.Escape then finish(false)
			elseif not ready and io.KeyCode == Enum.KeyCode.Left then pos = math.max(0.03, pos - 0.055)
			elseif not ready and io.KeyCode == Enum.KeyCode.Right then pos = math.min(0.97, pos + 0.055) end
		end)
		bind(quit.Activated, function() finish(false) end)
		bind(work.Activated, function()
			if finished then return end
			if ready then
				-- [성공 연출] 제작 완성 카드(표시만)
				pcall(function() require(script.Parent:WaitForChild("LifeSuccessFx")).summary(gui.Parent, "제작 완성! ★", { "공방 작업을 마쳤다", "완성품은 교역·장식에 쓸 수 있다" }, 3) end)
				finish(true); return
			end
			if canAdvance then
				sound(profile[5])
				stage += 1
				updateStage()
			end
		end)
		bind(gui.Destroying, function() finish(false) end)
		updateStage()
		gui.Parent = opts.playerGui
		local started, last = os.clock(), os.clock()
		while not finished do
			local now = os.clock()
			local remaining = 90 - (now - started)
			if remaining <= 0 or not gui.Parent then finish(false); break end
			timer.Text = tostring(math.ceil(remaining)) .. "초"
			local dt = math.clamp(now - last, 0, 0.15)
			last = now
			if not ready then
				target = if stage == 1 then 0.48 elseif stage == 2 then 0.54 + math.sin((now - stageTime) * 0.65) * 0.16
					else 0.48 + math.sin((now - stageTime) * 0.88) * 0.21
				radius = if stage == 1 then 0.15 else 0.13
				zone.Position, zone.Size = UDim2.fromScale(target - radius, 0.12), UDim2.fromScale(radius * 2, 0.76)
				marker.Position = UDim2.fromScale(pos, 0.02)
				local inside = math.abs(pos - target) <= radius
				if inside then aligned = math.min(durations[stage], aligned + dt)
				else aligned = math.max(0, aligned - dt * 0.45) end
				canAdvance = aligned >= durations[stage] and inside
				fill.Size = UDim2.fromScale(aligned / durations[stage], 1)
				work.BackgroundColor3 = if canAdvance then GOLD else Color3.fromRGB(126, 111, 91)
				hint.Text = if canAdvance then "정렬 완료 · 가공을 누르세요"
					elseif inside then "좋아요. 초록 구간 안을 유지하세요."
					else "막대를 좌우로 끌어 초록 구간에 맞추세요."
			end
			task.wait(0.06)
		end
	end)
	for _, c in connections do c:Disconnect() end
	gui:Destroy()
	if not ok then warn("[WorkshopCraftScene]", err); return false end
	return accepted
end

return M
