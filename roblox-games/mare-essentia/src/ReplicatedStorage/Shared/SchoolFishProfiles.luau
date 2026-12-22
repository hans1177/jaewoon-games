--!nonstrict
-- Conservative visual assignment to an authored native sea route.
-- Ordinary nets still yield the existing generic fish cargo or supplies.
-- No species-specific catch, discovery card, permission or reward is minted.
local M={}
local profiles=table.freeze({
	table.freeze({id="zoo_herring",key="Animals/zoo_herring",name="북해 청어",size=2.6,surface=true,minLat=48,maxLat=65,minLon=-16,maxLon=32}),
	table.freeze({id="zoo_mackerel",key="Animals/zoo_mackerel",name="고등어",size=3.2,surface=true,minLat=30,maxLat=58,minLon=-30,maxLon=20}),
	table.freeze({id="zoo_flying_fish",key="Animals/zoo_flying_fish",name="날치",size=2.4,surface=false,minLat=-26,maxLat=26,minLon=-180,maxLon=180}),
})
function M.get(id)
	for _,p in profiles do if p.id==id then return p end end
	return nil
end
function M.eligible(D,from,to,p)
	if not p or not D.SeaRoutes or not D.SeaRoutes.hasNativeRoute(from,to) or not D.Ports.Ports[from] or not D.Ports.Ports[to] then return false end
	local path=D.SeaRoutes.path(from,to,D.Ports.Ports)
	if type(path)~="table" or #path<2 then return false end
	for _,point in path do
		local lat,lon=point[1],point[2]
		if lat<p.minLat or lat>p.maxLat or lon<p.minLon or lon>p.maxLon then return false end
	end
	return true
end
function M.choose(D,from,to,ready)
	if type(ready)~="function" then return nil end
	for _,p in profiles do
		local id=D.AssetIds and D.AssetIds[p.key]
		local rec=D.AnimalRegisteredProof and D.AnimalRegisteredProof[p.key]
		local card=D.Cards and D.Cards.ById[p.id]
		if type(id)=="number" and rec and card and card.field=="Zoology" and rec.assetId==id and rec.usePermissionGranted==true
			and type(rec.sourceSha256)=="string" and #rec.sourceSha256==64 and M.eligible(D,from,to,p) then
			local ok,available=pcall(ready,p.key,id)
			if ok and available==true then return p end
		end
	end
	return nil
end
return table.freeze(M)
