-- Controls for the server-created private hunt scene. No gameplay result,
-- model ID, position or reward is supplied by the client.
local playerGui=game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
local function bind(screen)
	if screen.Name~="StockholmPrivateHuntScene" or screen.Parent~=playerGui then return end
	local remote=screen:FindFirstChild("StockholmPrivateHuntInput")
	if not remote or not remote:IsA("RemoteEvent") or screen:FindFirstChild("HuntControlNorth") then return end
	local actions={{"North","↑"},{"West","←"},{"South","↓"},{"East","→"},{"Secure","포획"}}
	for index,info in ipairs(actions) do
		local button=Instance.new("TextButton")
		button.Name,button.Text="HuntControl"..info[1],info[2]
		button.Size=UDim2.new(.17,-5,0,46);button.Position=UDim2.new(.075+(index-1)*.17,0,.86,0)
		button.TextScaled=true;button.BackgroundColor3=Color3.fromRGB(55,69,50)
		button.TextColor3=Color3.fromRGB(252,245,218)
		button.Activated:Connect(function()
			if screen.Parent==playerGui and remote.Parent==screen then remote:FireServer(info[1]) end
		end)
		button.Parent=screen
	end
end
local function observe(screen)
	if screen.Name~="StockholmPrivateHuntScene" then return end
	bind(screen)
	screen.ChildAdded:Connect(function(child) if child.Name=="StockholmPrivateHuntInput" then bind(screen) end end)
end
playerGui.ChildAdded:Connect(observe)
for _,child in playerGui:GetChildren() do observe(child) end
