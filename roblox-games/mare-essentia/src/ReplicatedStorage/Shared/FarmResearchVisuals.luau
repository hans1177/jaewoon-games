--!nonstrict
-- Visual-only exact farm study lookup. The server owns discoveries, permits and harvest.
local Sites = require(script.Parent.Sites)
local V = {}
local profiles = table.freeze({
	wool = table.freeze({kind="Animals",asset="sheep",size=0}),
	milk = table.freeze({kind="Animals",asset="cow",size=0}),
	rice = table.freeze({kind="Terrain",asset="veg_rice_mature",size=3.8,spacing=5}),
	maize = table.freeze({kind="Terrain",asset="crops-cornstagec",size=3.8,spacing=5}),
	orange = table.freeze({kind="Terrain",asset="veg_orange_tree",size=8,spacing=12,orchard=true}),
	coconut = table.freeze({kind="Terrain",asset="veg_coconut_palm_3",size=11,spacing=15,orchard=true}),
})
function V.resolve(siteId,portId)
	if type(siteId)~="string" or type(portId)~="string" then return nil end
	local site
	for _,row in Sites.Sites do
		if row.id==siteId and row.portId==portId then site=row; break end
	end
	if not site then return nil end
	for _,route in Sites.FarmResearchRoutes or {} do
		if route.siteId==siteId and table.find(site.pool,route.cardId) then
			local profile=profiles[route.product]
			if not profile then return nil end
			local out=table.clone(profile)
			out.product=route.product
			out.cardId=route.cardId
			out.dedicated=route.product=="rice" or route.product=="maize" or profile.kind=="Animals" or siteId:match("_orchard$")~=nil
			return out
		end
	end
	return nil
end
return V
