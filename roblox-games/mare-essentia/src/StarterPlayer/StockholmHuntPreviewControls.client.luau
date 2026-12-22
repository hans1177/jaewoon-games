-- Studio-only controls for a server-created, owner-only preview.
if not game:GetService("RunService"):IsStudio() then return end
local playerGui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
local function bind(screen)
	if screen.Name ~= "StockholmPrivateHuntPreview" then return end
	local remote = screen:FindFirstChild("StockholmPrivatePreviewMove")
	if not remote or not remote:IsA("RemoteEvent") or screen:FindFirstChild("PreviewMoveNorth") then return end
	for i, info in ipairs({{"North","앞"},{"West","왼쪽"},{"South","뒤"},{"East","오른쪽"}}) do
		local button = Instance.new("TextButton")
		button.Name, button.Text = "PreviewMove" .. info[1], info[2]
		button.TextSize = 16
		button.Size = UDim2.fromOffset(58, 44)
		button.Position = UDim2.new(0.5, -126+(i-1)*64, 0.89, 0)
		button.Activated:Connect(function()
			if screen.Parent == playerGui and remote.Parent == screen then remote:FireServer(info[1]) end
		end)
		button.Parent = screen
	end
end
local function whenScreenAdded(screen)
	if screen.Name ~= "StockholmPrivateHuntPreview" then return end
	bind(screen)
	screen.ChildAdded:Connect(function(child)
		if child.Name == "StockholmPrivatePreviewMove" then bind(screen) end
	end)
end
playerGui.ChildAdded:Connect(whenScreenAdded)
for _, screen in playerGui:GetChildren() do whenScreenAdded(screen) end
