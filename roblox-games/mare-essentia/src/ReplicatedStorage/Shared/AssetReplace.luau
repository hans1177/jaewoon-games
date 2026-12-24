--!strict
-- [통짜 건물 교체 2026-12-24 오너 "통짜 재질·창문·지붕 구분 안 되는 건물은 제거, 다시 제작, 절대 재사용 금지, 자산에서 삭제"]
-- 삭제한 옛 이름 → 새로 제작하는 이름(재질 분리: 지붕·벽·창·장식 따로). 새 모델이 선반에 오면 그 이름을 쓴다.
local M = {}
M.Replace = table.freeze({
	["Town/gate_double_left"] = "town_gate_double_v2", ["Town/gate_double_right"] = "town_gate_double_v2",
	["Town/observatory-dome-source"] = "observatory_dome_v2",
	["Town/quaternius_large_simple_tower"] = "castle_tower_france_v2",
	["Town/quaternius_pointy_tower"] = "castle_tower_britain_v2",
	["Town/quaternius_lg_sq_tower_brick"] = "castle_tower_brick_v2",
	["Town/quaternius_watch_tower_wroof"] = "castle_tower_nordic_v2",
	["Town/quaternius_watchtower"] = "watchtower_britain_v2",
	["Town/quaternius_small_square_tower"] = "small_square_tower_v2",
	["Town/quaternius_small_tower"] = "small_tower_stone_v2",
	["Town/quaternius_wall_bricks"] = "town_wall_bricks_v2",
	["Town/quaternius_wall_entrance_bricks"] = "town_wall_gate_bricks_v2",
} :: { [string]: string })
function M.name(kind: string, asset: string): string
	return M.Replace[kind .. "/" .. asset] or asset
end
return M
