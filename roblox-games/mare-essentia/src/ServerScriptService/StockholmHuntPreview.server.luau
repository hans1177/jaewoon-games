-- Explicit local verification entry only. Studio alone does not opt in.
-- Set both attributes on ServerStorage in the running Studio server after
-- asset load: MareStockholmPreviewUserId and MareStockholmPreviewRequest
-- (a fresh GUID). Set UserId first, then the GUID to start the preview.
-- Clear either attribute to cancel; use a different GUID for a fresh visit.
-- Never creates a remote,
-- gameplay receipt, approval or production route.
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end

local Players = game:GetService("Players")
local Storage = game:GetService("ServerStorage")
local Arena = require(script.Parent.ActionArena)
local USER_ATTR = "MareStockholmPreviewUserId"
local REQUEST_ATTR = "MareStockholmPreviewRequest"
local initialRequest = Storage:GetAttribute(REQUEST_ATTR)
local active, epoch

local function clear()
	if active then
		active.scene.clear()
		active = nil
	end
end

local function reconcile()
	local userId, requestId = Storage:GetAttribute(USER_ATTR), Storage:GetAttribute(REQUEST_ATTR)
	if active and active.userId == userId and active.requestId == requestId then return end
	if epoch and epoch.userId == userId and epoch.requestId == requestId then return end
	clear()
	local ticket = {userId = userId, requestId = requestId}
	epoch = ticket
	if type(userId) ~= "number" or userId <= 0 or userId % 1 ~= 0
		or type(requestId) ~= "string" or #requestId ~= 36 or requestId == initialRequest then return end
	local owner = Players:GetPlayerByUserId(userId)
	if not owner or owner.Parent ~= Players then return end

	local scene = Arena.stageStockholmHuntScene(owner, requestId)
	if not scene then return end
	if epoch ~= ticket or owner.Parent ~= Players
		or Storage:GetAttribute(USER_ATTR) ~= userId or Storage:GetAttribute(REQUEST_ATTR) ~= requestId then
		scene.clear()
		return
	end
	if not scene.presentPreview(owner, requestId) then
		scene.clear()
		return
	end
	active = {owner = owner, userId = userId, requestId = requestId, scene = scene}
end

Storage:GetAttributeChangedSignal(USER_ATTR):Connect(reconcile)
Storage:GetAttributeChangedSignal(REQUEST_ATTR):Connect(reconcile)
Players.PlayerRemoving:Connect(function(player)
	if active and active.owner == player then
		epoch = nil
		clear()
	end
end)
-- Require an in-session opt-in after both connections are registered. Do
-- not honor attributes saved in a Studio file or shipped place.
