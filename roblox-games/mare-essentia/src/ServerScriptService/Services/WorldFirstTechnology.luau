--!nonstrict
-- A city adopts in the authoritative economy transaction. A personal first discovery
-- is reserved in a separate key of that same world's existing DataStore, so ordinary
-- older economy snapshots cannot overwrite an already reserved scholarship.
local F = {}
F.SCHEMA = 1
F.DISCOVERY_KEY = "technology_first_discovery_v1"
F.COLLABORATION_KEY = "named_first_collaboration_v1"

local MAX_DAY = 365000

local function natural(n, limit)
	return type(n) == "number" and n >= 0 and n <= limit and n % 1 == 0
end

local function identity(userId, campaignId)
	return natural(userId, 9007199254740991) and userId > 0
		and type(campaignId) == "string" and #campaignId >= 8 and #campaignId <= 80
		and string.match(campaignId, "^[%w_%-]+$") ~= nil
end

local function townHas(snap, portId, techId)
	if type(snap) ~= "table" or type(snap.towns) ~= "table" then return false end
	local town = snap.towns[portId]
	return type(town) == "table" and type(town.civTech) == "table" and town.civTech[techId] == true
end

-- Merge only as part of accepting the actual city state, never in a UI or local preview.
-- Old or untracked installations establish a neutral "already known" floor, not a winner.
function F.commitAdoptions(current: any, nextSnap: any, attempts: any, nodes: any, ports: any, supply: any): any
	local previous = current and current.firstTechnologyAdoptions
	local rows = {}
	local priorTowns = current and current.towns
	for techId in pairs(nodes) do
		local old = type(previous) == "table" and previous.schema == F.SCHEMA and type(previous.rows) == "table"
			and previous.rows[techId]
		if type(old) == "table" and old.legacy == true then
			rows[techId] = { legacy = true }
		elseif type(old) == "table" and ports[old.portId] and townHas(current, old.portId, techId)
			and natural(old.day, current.day) then
			local validated = supply and old.supply and supply.restore(old.supply, techId, old.portId, old.day, current.day)
			rows[techId] = { portId = old.portId, day = old.day, supply = validated or nil,
				supplyUnavailable = (old.supplyUnavailable == true or (old.supply ~= nil and not validated)) or nil }
		else
			if type(priorTowns) == "table" then
				for portId in pairs(priorTowns) do
					if ports[portId] and townHas(current, portId, techId) then
						rows[techId] = { legacy = true }
						break
					end
				end
			end
			local fresh = attempts[techId]
			if not rows[techId] and type(fresh) == "table" and ports[fresh.portId]
				and natural(fresh.day, nextSnap.day) and fresh.day >= (current and current.day or 0)
				and townHas(nextSnap, fresh.portId, techId) then
				local validated = supply and fresh.supply
					and supply.restore(fresh.supply, techId, fresh.portId, fresh.day, nextSnap.day)
				rows[techId] = { portId = fresh.portId, day = fresh.day, supply = validated or nil }
			end
		end
	end
	return { schema = F.SCHEMA, rows = rows }
end

-- Unlike an adoption, a discovery winner is linked to the authenticated player and
-- exact campaign. Neither value is returned from publicView. Unknown/ill-formed
-- storage is an error (not an invitation to invent a new winner).
function F.readDiscoveries(raw: any, byStudy: any, nations: any): any
	if raw == nil then return { schema = F.SCHEMA, rows = {} } end
	if type(raw) ~= "table" or raw.schema ~= F.SCHEMA or type(raw.rows) ~= "table" then return nil end
	local result = { schema = F.SCHEMA, rows = {} }
	for techId, row in pairs(raw.rows) do
		local route = type(row) == "table" and byStudy[row.studyId]
		if not route or route.techId ~= techId or row.portId ~= route.portId or not nations[row.nationId]
			or not identity(row.userId, row.campaignId) or not natural(row.day, MAX_DAY) then
			return nil
		end
		result.rows[techId] = {
			studyId = row.studyId, portId = row.portId, day = row.day, nationId = row.nationId,
			userId = row.userId, campaignId = row.campaignId,
		}
	end
	return result
end

function F.discover(raw: any, request: any, byStudy: any, nations: any): any
	local clean = F.readDiscoveries(raw, byStudy, nations)
	if not clean then return nil end
	if clean.rows[request.techId] then return clean end
	local route = byStudy[request.studyId]
	if not route or route.techId ~= request.techId or request.portId ~= route.portId or not nations[request.nationId]
		or not identity(request.userId, request.campaignId) or not natural(request.day, MAX_DAY) then
		return nil
	end
	clean.rows[request.techId] = {
		studyId = request.studyId, portId = route.portId, day = request.day, nationId = request.nationId,
		userId = request.userId, campaignId = request.campaignId,
	}
	return clean
end

function F.status(record: any, userId: number, campaignId: string): string
	if not record then return "pending" end
	return if record.userId == userId and record.campaignId == campaignId then "owned" else "other"
end

function F.publicView(adoptions: any, discoveries: any, nodes: any, ports: any): {any}
	local result = {}
	local installed = type(adoptions) == "table" and adoptions.schema == F.SCHEMA and adoptions.rows
	local found = discoveries and discoveries.rows
	for techId, node in pairs(nodes) do
		local a = type(installed) == "table" and installed[techId]
		if type(a) == "table" and ports[a.portId] and natural(a.day, MAX_DAY) then
			table.insert(result, { kind = "adoption", techId = techId, name = node.name, portId = a.portId, day = a.day })
		end
		local d = found and found[techId]
		if d then
			table.insert(result, { kind = "discovery", techId = techId, name = node.name, portId = d.portId,
				day = d.day, nationId = d.nationId })
		end
	end
	table.sort(result, function(a, b)
		if a.day ~= b.day then return a.day > b.day end
		if a.techId ~= b.techId then return a.techId < b.techId end
		return a.kind < b.kind
	end)
	return result
end

return F
