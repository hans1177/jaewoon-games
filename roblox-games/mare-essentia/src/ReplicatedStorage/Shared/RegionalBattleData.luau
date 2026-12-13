-- Authored regional chapters share a read-only registry. Routes receive their quest ID in CardAcquisition.
local rows = {}
for _, pack in {
	require(script.Parent.RegionalBattleStories),
	require(script.Parent.RegionalBattleEastAsia),
	require(script.Parent.RegionalBattlePersia),
	require(script.Parent.RegionalBattleSouthAmerica),
	require(script.Parent.RegionalBattleNature),
	require(script.Parent.RegionalBattleSoutheastAsia),
	require(script.Parent.RegionalBattleNeutralIntro),
} do
	for _, route in pack do table.insert(rows, route) end
end
return rows
