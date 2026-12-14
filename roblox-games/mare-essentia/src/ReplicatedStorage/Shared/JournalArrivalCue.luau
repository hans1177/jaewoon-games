--!nonstrict
-- Read-only animation input: an authored sea path on an already calibrated registered chart.
local SeaRoutes=require(script.Parent.SeaRoutes)
local R={}
local CHARTS={"CardArt/event_chart_north_america","CardArt/event_chart_oceania","CardArt/event_chart_cape_indian_ocean"}
local function finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
function R.project(selected,ports,assets,project)
	local arrival=selected and selected.status=="done" and selected.arrival
	if type(arrival)~="table" or arrival.kind~="sea" or type(arrival.from)~="string" or type(arrival.to)~="string"
		or arrival.from==arrival.to or not ports[arrival.from] or not ports[arrival.to] then return nil end
	local route=SeaRoutes.path(arrival.from,arrival.to,ports)
	-- SeaRoutes returns two endpoints for fallback, not an authored path.
	if #route<3 or #route>80 then return nil end
	for _,key in CHARTS do
		local asset=assets[key]
		if type(asset)~="number" or asset<=0 then continue end
		local points={}
		for _,p in route do
			if not finite(p[1]) or not finite(p[2]) then break end
			local x,y=project(key,p[1],p[2])
			if not finite(x) or not finite(y) or x<=0 or x>=1 or y<=0 or y>=1 then break end
			table.insert(points,{x,y})
		end
		if #points==#route then
			return {id=selected.id..":"..arrival.from..">"..arrival.to, points=points,asset=asset,
				fromName=ports[arrival.from].name,toName=ports[arrival.to].name}
		end
	end
	return nil
end
return R
