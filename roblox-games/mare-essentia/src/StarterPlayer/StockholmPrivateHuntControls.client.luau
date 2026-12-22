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
	local exit=Instance.new("TextButton")
	exit.Name="HuntControlExit";exit.Text="나가기"
	exit.Size=UDim2.new(.29,0,0,32);exit.Position=UDim2.new(.66,0,.02,0)
	exit.BackgroundColor3=Color3.fromRGB(76,65,50);exit.TextColor3=Color3.fromRGB(248,234,208);exit.TextScaled=true
	exit.Parent=screen
	exit.Activated:Connect(function()
		if screen.Parent~=playerGui then return end
		if screen:GetAttribute("HuntNativePresentation")==true then
			local bridge=playerGui:FindFirstChild("MarePrivateHuntMenuReturn")
			if bridge and bridge:IsA("BindableEvent") then bridge:Fire(screen,"leave",screen:GetAttribute("HuntEncounterId")) end
		else remote:FireServer("ExitPreview") end
	end)
	local results=Instance.new("TextButton")
	results.Name="HuntControlResults";results.Text="결과 확인"
	results.Size=UDim2.new(.29,0,0,32);results.Position=UDim2.new(.35,0,.02,0)
	results.BackgroundColor3=Color3.fromRGB(49,92,81);results.TextColor3=Color3.fromRGB(248,234,208);results.TextScaled=true
	results.Parent=screen
	local function refresh()
		local phase=screen:GetAttribute("HuntPlayPhase")
		local done=phase=="success" or phase=="expired"
		results.Visible=done and screen:GetAttribute("HuntNativePresentation")==true
		for _,info in ipairs(actions) do
			local b=screen:FindFirstChild("HuntControl"..info[1])
			if b then b.Visible=not done end
		end
	end
	results.Activated:Connect(function()
		local bridge=playerGui:FindFirstChild("MarePrivateHuntMenuReturn")
		if results.Visible and bridge and bridge:IsA("BindableEvent") then bridge:Fire(screen,"status",screen:GetAttribute("HuntEncounterId")) end
	end)
	screen:GetAttributeChangedSignal("HuntPlayPhase"):Connect(refresh)
	refresh()
end
local function observe(screen)
	if screen.Name~="StockholmPrivateHuntScene" then return end
	bind(screen)
	screen.ChildAdded:Connect(function(child) if child.Name=="StockholmPrivateHuntInput" then bind(screen) end end)
end
playerGui.ChildAdded:Connect(observe)
for _,child in playerGui:GetChildren() do observe(child) end
