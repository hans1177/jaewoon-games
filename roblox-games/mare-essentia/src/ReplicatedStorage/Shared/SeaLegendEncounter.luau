--!nonstrict
-- Native at-sea legend candidate. Registration alone is NOT a visual approval.
-- The first production offer remains held until a separate actual Studio evidence
-- review explicitly adds the exact asset/source receipt below.
local M = {}
M.key = "Monsters/umibozu_apparition"
M.name = "umibozu_apparition"
M.assetId = 107467941979647
M.sourceSha256 = "d418bf4926d89573d0f0cb4c861623352304012b4f2ea87f61fee3cd3027416d"
M.approvals = table.freeze({})

function M.approved(ids)
	local receipt = M.approvals.umibozu
	return ids ~= nil and ids[M.key] == M.assetId and type(receipt) == "table"
		and receipt.assetId == M.assetId and receipt.sourceSha256 == M.sourceSha256
		and receipt.usePermissionGranted == true and receipt.visualQualityApproved == true
		and receipt.productionVerified == true
end

-- Approved existing native routes in Japan/East China Sea, all direction-independent.
-- Osaka-Busan/Ningbo/Shanghai already open in 1517; other ports must pass era checks.
local routes = table.freeze({
	["busan>osaka"] = true, ["ningbo>osaka"] = true, ["osaka>shanghai"] = true,
	["nagasaki>osaka"] = true, ["edo>osaka"] = true, ["edo>nagasaki"] = true,
	["busan>nagasaki"] = true, ["nagasaki>ningbo"] = true, ["nagasaki>shanghai"] = true,
})
function M.routeAllowed(D, fromId, toId, year)
	local key = if fromId < toId then fromId .. ">" .. toId else toId .. ">" .. fromId
	return routes[key] == true and D.SeaRoutes ~= nil and type(D.SeaRoutes.hasNativeRoute) == "function"
		and D.SeaRoutes.hasNativeRoute(fromId, toId) and D.PortEras ~= nil
		and D.PortEras.isOpen(fromId, year) and D.PortEras.isOpen(toId, year)
end

-- An accepted two-day-or-longer voyage necessarily includes an overnight passage.
-- Use only the calm narrative weather and no overlapping event. The existing boss
-- level/cooldown/hull requirement remains authoritative; there is no sea danger scalar.
function M.offer(D, fromId, toId, year, days, weatherId, events, campaignId, departureDay)
	if not M.approved(D.AssetIds) or type(days) ~= "number" or days < 2
		or (weatherId ~= "clear" and weatherId ~= "calm")
		or type(events) ~= "table" or #events ~= 1
		or (events[1].kind ~= "none" and events[1].kind ~= "calm")
		or type(campaignId) ~= "string" or campaignId == "" or type(departureDay) ~= "number"
		or not M.routeAllowed(D, fromId, toId, year)
		or not D.RoomClock or type(D.RoomClock.hash01) ~= "function" then return false end
	-- A separate deterministic roll does not consume the ordinary sailing/combat RNG.
	return D.RoomClock.hash01(0, "umibozu:" .. campaignId .. ":" .. fromId .. ">" .. toId, departureDay) < 0.07
end

function M.source(library)
	local monsters = library and library:FindFirstChild("Monsters")
	return monsters and monsters:FindFirstChild(M.name)
end

-- Runtime native identity comes only from the normal AssetLoader InsertService path.
-- One visible mesh, a real bone, and exact original clip binding are all necessary.
-- Binding is read-only until the caller explicitly plays the original animation.
function M.bind(model, ids, animator)
	if not M.approved(ids) or not model or not model:IsA("Model")
		or model:GetAttribute("MareNativeSourceAssetKey") ~= M.key
		or model:GetAttribute("MareNativeSourceAssetId") ~= M.assetId
		or not model:FindFirstChildWhichIsA("Bone", true)
		or not animator or type(animator.attach) ~= "function" then return nil end
	local visible = false
	for _, part in model:GetDescendants() do
		if part:IsA("MeshPart") and part.MeshId ~= "" and part.Transparency < 0.95 then visible = true; break end
	end
	if not visible then return nil end
	local ok, adapter = pcall(animator.attach, model, M.name)
	if not ok or not adapter or not adapter.data or not adapter.data.idle
		or not adapter.data.surfacerise or not adapter.data.dissolve then return nil end
	return adapter
end
return M
