--!nonstrict
-- Site/card-specific visual references; never grants a hunting or capture permit.
local AssetIds=require(script.Parent.AssetIds)
local Proof=require(script.Parent.AnimalRegisteredProof)
local profiles=table.freeze({
	table.freeze({site="stockholm_woods",port="stockholm",card="zoo_elk",model="am_moose",assetId=117711360330044,terrainId=86609262322778,size=7.7,count=1,behavior="retreat",retreat=9}),
	table.freeze({site="bergen_kelp_coast",port="bergen",card="zoo_arctic_fox",model="zoo_arctic_fox",assetId=117727496042259,terrainId=117873577504119,size=2.1,count=1,behavior="retreat",retreat=11}),
	table.freeze({site="calcutta_delta",port="calcutta",card="zoo_bengal_tiger",model="zoo_bengal_tiger",assetId=134344321845436,terrainId=117554109574591,size=6.7,count=1,behavior="watch",retreat=0}),
	table.freeze({site="gothenburg_beaver_lake",port="gothenburg",card="zoo_beaver",model="zoo_beaver",assetId=123377037929275,terrainId=127178956813823,size=2.5,count=1,behavior="retreat",retreat=7}),
	table.freeze({site="gibraltar_rock",port="seville",card="zoo_barbary_ape",model="zoo_barbary_ape",assetId=82486924268701,terrainId=130543895331222,size=3,count=2,behavior="watch",retreat=0}),
	table.freeze({site="canton_tea",port="canton",card="zoo_macaque",model="zoo_macaque",assetId=107218073490543,terrainId=131982103467954,size=2.6,count=2,behavior="watch",retreat=0}),
	table.freeze({site="canton_tea",port="canton",card="zoo_giant_panda",model="zoo_giant_panda",assetId=84602172891490,terrainId=131982103467954,size=5,count=1,behavior="watch",retreat=0}),
	table.freeze({site="cape_good_hope",port="cape_town",card="zoo_ostrich",model="zoo_ostrich",assetId=70470089204693,terrainId=96108857392743,size=5.8,count=2,behavior="retreat",retreat=12}),
})
local M={}
function M.resolve(site,port,card)
	for _,p in profiles do
		if p.site==site and p.port==port and p.card==card then
			local key="Animals/"..p.model
			local rec=Proof[key]
			local terrain=AssetIds["Terrain/field_"..site]
			local available=rec and rec.assetId==p.assetId and rec.usePermissionGranted==true
				and type(rec.sourceSha256)=="string" and #rec.sourceSha256==64
				and AssetIds[key]==p.assetId and terrain==p.terrainId
			return p,available==true
		end
	end
	return nil,false
end
return table.freeze(M)
