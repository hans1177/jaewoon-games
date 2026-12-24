--!nonstrict
-- Render-only finishes for placed, registered architecture. No geometry, collision or asset-ID changes.
local BuildingFinish = {}

-- Roblox-specific color and material values come from the scene entry point.
function BuildingFinish.create(C, Material)
	local Finish = {}

	-- 원본 GLB의 재질 이름·선형 RGB를 대조한 등록 원본에만 적용한다. 기존 ColorMap이 있는 재질은 포함하지 않는다.
	local sourceProfiles = {}
	local function profile(keys, entries)
	 for _, k in keys do sourceProfiles[k] = entries end
	end
	profile({ "havana_house_1" }, {
	 window = { "window", C(255, 255, 255) },
	})
	profile({ "london_bld_tannery", "london_house_3" }, {
	 plaster = { "plaster", C(158, 154, 119) },
	 rooftiles = { "roof", C(33, 88, 96) },
	 stone = { "stone", C(79, 81, 87) },
	 stone_dark = { "stone", C(99, 107, 118) },
	 stone_light = { "stone", C(117, 127, 132) },
	 windows = { "window", C(47, 47, 47) },
	 wood = { "timber", C(98, 66, 38) },
	 wood_light = { "timber", C(127, 86, 50) },
	 wood_side = { "timber", C(151, 131, 89) },
	})
	profile({ "london_construction_kit" }, {
	 brick_wheelbarrow = { "brick", C(142, 111, 82) },
	 foundation_stone = { "stone", C(191, 182, 168) },
	 lime_mortar = { "stone", C(191, 182, 168) },
	 oak_beam_stack = { "timber", C(142, 111, 82) },
	 oak_plan_table = { "timber", C(142, 111, 82) },
	 old_dark_oak = { "timber", C(93, 62, 48) },
	 three_level_oak_scaffold = { "timber", C(142, 111, 82) },
	 weathered_oak_scaffold = { "timber", C(142, 111, 82) },
	})
	profile({ "london_diplomacy_1", "london_diplomacy_2" }, {
	 horizontal_window_leading = { "window", C(93, 62, 48) },
	 lead_window_glazing = { "glass", C(115, 144, 153) },
	 oak_entrance = { "entry", C(93, 62, 48) },
	 old_dark_oak = { "timber", C(93, 62, 48) },
	 pale_stone_trim = { "stone", C(208, 197, 177) },
	 portland_stone_door_surround = { "entry", C(208, 197, 177) },
	 recessed_leaded_glass = { "glass", C(115, 144, 153) },
	 stone_entrance_canopy = { "entry", C(208, 197, 177) },
	 stone_entry_step = { "entry", C(208, 197, 177) },
	 stone_facade_stringcourse = { "stone", C(208, 197, 177) },
	 stone_flag_foot = { "stone", C(208, 197, 177) },
	 stone_plinth = { "stone", C(208, 197, 177) },
	 stone_window_surround = { "window", C(208, 197, 177) },
	 vertical_window_leading = { "window", C(93, 62, 48) },
	})
	profile({ "london_diplomacy_3" }, {
	 central_stone_approach = { "stone", C(208, 197, 177) },
	 horizontal_window_leading = { "window", C(93, 62, 48) },
	 lead_window_glazing = { "glass", C(115, 144, 153) },
	 oak_entrance = { "entry", C(93, 62, 48) },
	 old_dark_oak = { "timber", C(93, 62, 48) },
	 pale_stone_trim = { "stone", C(208, 197, 177) },
	 portland_stone_door_surround = { "entry", C(208, 197, 177) },
	 recessed_leaded_glass = { "glass", C(115, 144, 153) },
	 stone_entrance_canopy = { "entry", C(208, 197, 177) },
	 stone_entry_step = { "entry", C(208, 197, 177) },
	 stone_facade_stringcourse = { "stone", C(208, 197, 177) },
	 stone_flag_foot = { "stone", C(208, 197, 177) },
	 stone_plinth = { "stone", C(208, 197, 177) },
	 stone_window_surround = { "window", C(208, 197, 177) },
	 vertical_window_leading = { "window", C(93, 62, 48) },
	})
	profile({ "london_house_1" }, {
	 stone = { "stone", C(79, 81, 87) },
	 stone_dark = { "stone", C(99, 107, 118) },
	 stone_light = { "stone", C(117, 127, 132) },
	 wood = { "timber", C(98, 66, 38) },
	 wood_side = { "timber", C(151, 131, 89) },
	})
	profile({ "london_house_2" }, {
	 stone = { "stone", C(79, 81, 87) },
	 stone_dark = { "stone", C(99, 107, 118) },
	 stone_light = { "stone", C(117, 127, 132) },
	 wood = { "timber", C(98, 66, 38) },
	 wood_light = { "timber", C(127, 86, 50) },
	 wood_side = { "timber", C(151, 131, 89) },
	})
	profile({ "london_landmark_base" }, {
	 lightwood = { "timber", C(209, 209, 209) },
	 stone = { "stone", C(221, 242, 245) },
	})
	profile({ "london_landmark_full" }, {
	 bridge_stone_arch = { "stone", C(170, 166, 158) },
	 horizontal_window_leading = { "window", C(93, 62, 48) },
	 lead_window_glazing = { "glass", C(115, 144, 153) },
	 mottled_river_stone = { "stone", C(170, 166, 158) },
	 oak_entrance = { "entry", C(93, 62, 48) },
	 old_dark_oak = { "timber", C(93, 62, 48) },
	 pale_stone_trim = { "stone", C(208, 197, 177) },
	 pier_stone_collar = { "stone", C(208, 197, 177) },
	 portland_stone_door_surround = { "entry", C(208, 197, 177) },
	 recessed_leaded_glass = { "glass", C(115, 144, 153) },
	 stone_entrance_canopy = { "entry", C(208, 197, 177) },
	 stone_entry_step = { "entry", C(208, 197, 177) },
	 stone_facade_stringcourse = { "stone", C(208, 197, 177) },
	 stone_parapet = { "stone", C(208, 197, 177) },
	 stone_plinth = { "stone", C(208, 197, 177) },
	 stone_window_surround = { "window", C(208, 197, 177) },
	 vertical_window_leading = { "window", C(93, 62, 48) },
	})
	profile({ "london_palace" }, {
	 arch_springing_post = { "timber", C(208, 197, 177) },
	 black_iron = { "metal", C(68, 70, 72) },
	 ceremonial_stone_arch = { "stone", C(208, 197, 177) },
	 gatehouse_stone_lintel = { "entry", C(208, 197, 177) },
	 horizontal_window_leading = { "window", C(93, 62, 48) },
	 lead_window_glazing = { "glass", C(115, 144, 153) },
	 oak_entrance = { "entry", C(93, 62, 48) },
	 old_dark_oak = { "timber", C(93, 62, 48) },
	 pale_stone_trim = { "stone", C(208, 197, 177) },
	 portland_stone_door_surround = { "entry", C(208, 197, 177) },
	 processional_stone_pavement = { "stone", C(208, 197, 177) },
	 recessed_leaded_glass = { "glass", C(115, 144, 153) },
	 stone_entrance_canopy = { "entry", C(208, 197, 177) },
	 stone_entry_step = { "entry", C(208, 197, 177) },
	 stone_facade_stringcourse = { "stone", C(208, 197, 177) },
	 stone_flag_foot = { "stone", C(208, 197, 177) },
	 stone_plinth = { "stone", C(208, 197, 177) },
	 stone_window_surround = { "window", C(208, 197, 177) },
	 tudor_turret_central_lead_mullion = { "window", C(68, 70, 72) },
	 tudor_turret_continuous_stone_band = { "stone", C(208, 197, 177) },
	 tudor_turret_dark_leaded_glazing = { "glass", C(115, 144, 153) },
	 tudor_turret_stone_mullion_surround = { "window", C(208, 197, 177) },
	 vertical_window_leading = { "window", C(93, 62, 48) },
	})
	profile({ "london_scholar_3" }, {
	 copper_observatory_dome = { "metal", C(136, 160, 147) },
	 horizontal_window_leading = { "window", C(93, 62, 48) },
	 iron_railing_upright = { "metal", C(73, 76, 79) },
	 lead_window_glazing = { "glass", C(115, 144, 153) },
	 oak_entrance = { "entry", C(93, 62, 48) },
	 old_dark_oak = { "timber", C(93, 62, 48) },
	 pale_stone_trim = { "stone", C(208, 197, 177) },
	 portland_stone_door_surround = { "entry", C(208, 197, 177) },
	 recessed_leaded_glass = { "glass", C(115, 144, 153) },
	 stone_academy_approach = { "stone", C(208, 197, 177) },
	 stone_entrance_canopy = { "entry", C(208, 197, 177) },
	 stone_entry_step = { "entry", C(208, 197, 177) },
	 stone_facade_stringcourse = { "stone", C(208, 197, 177) },
	 stone_plinth = { "stone", C(208, 197, 177) },
	 stone_window_surround = { "window", C(208, 197, 177) },
	 vertical_window_leading = { "window", C(93, 62, 48) },
	 weathered_observatory_copper = { "metal", C(136, 160, 147) },
	 wrought_iron = { "metal", C(73, 76, 79) },
	})


	-- Source-only colors for these exact registered IDs. Derived from verified GLB
	-- baseColorFactor (linear to sRGB); existing color maps and unmatched pieces are not recolored.
	local sourcePaletteAssetIds = { london_tavern_1 = 111642528908288, london_trade_1 = 87545128480507, london_harbor_1 = 84876850065467, london_harbor_2 = 71949319300721, london_tavern_2 = 99385286354344, london_trade_2 = 100169963455421, london_harbor_3 = 109565785053251, london_bank_1 = 77780231402520, london_bank_2 = 71270721360822, london_bank_3 = 122877720541400, london_scholar_1 = 94171489394867, london_scholar_2 = 130330625022197, london_tavern_3 = 139482504092805, istanbul_trade_1 = 95323395974901, istanbul_trade_2 = 131506150406072, istanbul_trade_3 = 113856088088876 }
	local original = {
		timber_98_66_38 = { "timber", C(98, 66, 38) },
		roof_96_40_29 = { "roof", C(96, 40, 29) },
		plaster_158_154_119 = { "plaster", C(158, 154, 119) },
		window_47_47_47 = { "window", C(47, 47, 47) },
		timber_127_86_50 = { "timber", C(127, 86, 50) },
		stone_99_107_118 = { "stone", C(99, 107, 118) },
		stone_117_127_132 = { "stone", C(117, 127, 132) },
		timber_151_131_89 = { "timber", C(151, 131, 89) },
		roof_33_88_96 = { "roof", C(33, 88, 96) },
		stone_79_81_87 = { "stone", C(79, 81, 87) },
		timber_243_204_168 = { "timber", C(243, 204, 168) },
		plaster_143_134_114 = { "plaster", C(143, 134, 114) },
		stone_177_170_158 = { "stone", C(177, 170, 158) },
		timber_121_81_50 = { "timber", C(121, 81, 50) },
		plaster_222_208_182 = { "plaster", C(222, 208, 182) },
		roof_182_96_65 = { "roof", C(182, 96, 65) },
		roof_158_74_49 = { "roof", C(158, 74, 49) },
		fabric_216_181_129 = { "fabric", C(216, 181, 129) },
		fabric_188_118_89 = { "fabric", C(188, 118, 89) },
		foundation_177_170_158 = { "foundation", C(177, 170, 158) },
	}
	-- Verified opaque GLB material slots of the complete gables selected for London.
	-- Leave the same shared asset's treatment in all other ports unchanged.
	local londonGableIds = {
		["village-house-1"] = 76752313201188, ["village-house-2"] = 119114534574697,
		london_house_3 = 77351499969916, london_house_merchant = 134047132057610,
	}
	local londonGableProfile = {
		wood = original.timber_98_66_38, wood_side = original.timber_151_131_89,
		wood_light = original.timber_127_86_50, plaster = original.plaster_158_154_119,
		beige = original.plaster_158_154_119, windows = original.window_47_47_47,
		roof_tiles = original.roof_33_88_96, rooftiles = original.roof_33_88_96,
		stone = original.stone_79_81_87, stone_dark = original.stone_99_107_118,
		stone_light = original.stone_117_127_132,
	}
	local rawSourceProfiles = {}

	-- These exact registered London meshes used opaque colors without color/PBR maps.
	-- Keep scene-authored texture slots, the chapel's pale stone and the dock shed untouched.
	sourcePaletteAssetIds.london_bld_house_row = 127241906445547
	sourceProfiles.london_bld_house_row = {
		stone_dark = { "stone", C(99, 107, 118) },
		stone = { "stone", C(79, 81, 87) },
		wood = { "timber", C(98, 66, 38) },
		wood_side = { "timber", C(151, 131, 89) },
		wood_light = { "timber", C(127, 86, 50) },
		stone_light = { "stone", C(117, 127, 132) },
	}
	sourcePaletteAssetIds.london_house_worker = 70906313449502
	sourceProfiles.london_house_worker = {
		stone_light = { "stone", C(117, 127, 132) },
		stone_dark = { "stone", C(99, 107, 118) },
		stone = { "stone", C(79, 81, 87) },
		wood = { "timber", C(98, 66, 38) },
		wood_side = { "timber", C(151, 131, 89) },
		roof_tiles_red = { "roof", C(96, 40, 29) },
	}
	sourcePaletteAssetIds.london_house_artisan = 80920532905031
	sourceProfiles.london_house_artisan = {
		stone_dark = { "stone", C(99, 107, 118) },
		stone = { "stone", C(79, 81, 87) },
		wood = { "timber", C(98, 66, 38) },
		wood_side = { "timber", C(151, 131, 89) },
		wood_light = { "timber", C(127, 86, 50) },
		stone_light = { "stone", C(117, 127, 132) },
		roof_tiles_red = { "roof", C(96, 40, 29) },
		beige = { "plaster", C(158, 154, 119) },
	}
	sourcePaletteAssetIds.london_house_mansion = 97705506488330
	sourceProfiles.london_house_mansion = {
		stone_dark = { "stone", C(99, 107, 118) },
		stone = { "stone", C(79, 81, 87) },
		wood = { "timber", C(98, 66, 38) },
		wood_side = { "timber", C(151, 131, 89) },
		wood_light = { "timber", C(127, 86, 50) },
		stone_light = { "stone", C(117, 127, 132) },
	}
	sourcePaletteAssetIds.london_house_merchant = 134047132057610
	sourceProfiles.london_house_merchant = {
		wood = { "timber", C(98, 66, 38) },
		wood_side = { "timber", C(151, 131, 89) },
		plaster = { "plaster", C(158, 154, 119) },
		wood_light = { "timber", C(127, 86, 50) },
		windows = { "window", C(47, 47, 47) },
		roof_tiles = { "roof", C(33, 88, 96) },
		stone_light = { "stone", C(117, 127, 132) },
		stone_dark = { "stone", C(99, 107, 118) },
		stone = { "stone", C(79, 81, 87) },
	}
	sourcePaletteAssetIds.london_house_villa = 84272723983141
	sourceProfiles.london_house_villa = {
		stone_light = { "stone", C(117, 127, 132) },
		stone_dark = { "stone", C(99, 107, 118) },
		stone = { "stone", C(79, 81, 87) },
		wood = { "timber", C(98, 66, 38) },
		wood_side = { "timber", C(151, 131, 89) },
	}
	sourcePaletteAssetIds.london_bld_carpenter = 85407427704272
	sourceProfiles.london_bld_carpenter = {
		roof_tiles_red = { "roof", C(96, 40, 29) },
		wood = { "timber", C(98, 66, 38) },
		wood_side = { "timber", C(151, 131, 89) },
		dark_wood = { "timber", C(75, 50, 29) },
		metal = { "metal", C(79, 81, 87) },
		windows = { "window", C(47, 47, 47) },
		wood_light = { "timber", C(127, 86, 50) },
		stone_dark = { "stone", C(99, 107, 118) },
		plaster = { "plaster", C(158, 154, 119) },
		stone_light = { "stone", C(117, 127, 132) },
	}
	sourcePaletteAssetIds.london_bld_smithy = 139203468999044
	sourceProfiles.london_bld_smithy = {
		plaster = { "plaster", C(158, 154, 119) },
		wood_light = { "timber", C(127, 86, 50) },
		wood_side = { "timber", C(151, 131, 89) },
		stone_light = { "stone", C(117, 127, 132) },
		stone_dark = { "stone", C(99, 107, 118) },
		wood = { "timber", C(98, 66, 38) },
		roof_tiles_red = { "roof", C(96, 40, 29) },
		windows = { "window", C(47, 47, 47) },
	}
	sourcePaletteAssetIds.london_bld_hut = 100751804526644
	sourceProfiles.london_bld_hut = {
		stone_light = { "stone", C(117, 127, 132) },
		stone_dark = { "stone", C(99, 107, 118) },
		stone = { "stone", C(79, 81, 87) },
		wood = { "timber", C(98, 66, 38) },
		wood_side = { "timber", C(151, 131, 89) },
	}
	sourceProfiles.london_tavern_1 = { wood = original.timber_98_66_38, roof_tiles_red = original.roof_96_40_29, rooftiles_red = original.roof_96_40_29, plaster = original.plaster_158_154_119, windows = original.window_47_47_47, wood_light = original.timber_127_86_50, stone_dark = original.stone_99_107_118, stone_light = original.stone_117_127_132 }
	sourceProfiles.london_trade_1 = { wood = original.timber_98_66_38, wood_side = original.timber_151_131_89, plaster = original.plaster_158_154_119, wood_light = original.timber_127_86_50, windows = original.window_47_47_47, roof_tiles = original.roof_33_88_96, rooftiles = original.roof_33_88_96, stone_light = original.stone_117_127_132, stone_dark = original.stone_99_107_118, stone = original.stone_79_81_87, roof_tiles_red = original.roof_96_40_29, rooftiles_red = original.roof_96_40_29, beige = original.plaster_158_154_119 }
	sourceProfiles.london_harbor_1 = { stone_light = original.stone_117_127_132, stone_dark = original.stone_99_107_118, stone = original.stone_79_81_87, wood = original.timber_98_66_38, wood_side = original.timber_151_131_89 }
	sourceProfiles.london_harbor_2 = { stone_dark = original.stone_99_107_118, wood = original.timber_98_66_38, beige = original.plaster_158_154_119, wood_light = original.timber_127_86_50, windows = original.window_47_47_47, roof_tiles = original.roof_33_88_96, rooftiles = original.roof_33_88_96, wood_side = original.timber_151_131_89, stone = original.stone_79_81_87, stone_light = original.stone_117_127_132 }
	sourceProfiles.london_tavern_2 = { wood = original.timber_98_66_38, roof_tiles_red = original.roof_96_40_29, rooftiles_red = original.roof_96_40_29, plaster = original.plaster_158_154_119, windows = original.window_47_47_47, wood_light = original.timber_127_86_50, stone_dark = original.stone_99_107_118, stone_light = original.stone_117_127_132, wood_side = original.timber_151_131_89, roof_tiles = original.roof_33_88_96, rooftiles = original.roof_33_88_96, beige = original.plaster_158_154_119 }
	sourceProfiles.london_trade_2 = { roof_tiles_red = original.roof_96_40_29, rooftiles_red = original.roof_96_40_29, wood = original.timber_98_66_38, beige = original.plaster_158_154_119, wood_side = original.timber_151_131_89 }
	sourceProfiles.london_harbor_3 = { wood = original.timber_98_66_38, wood_side = original.timber_151_131_89, plaster = original.plaster_158_154_119, wood_light = original.timber_127_86_50, windows = original.window_47_47_47, roof_tiles = original.roof_33_88_96, rooftiles = original.roof_33_88_96, stone_light = original.stone_117_127_132, stone_dark = original.stone_99_107_118, stone = original.stone_79_81_87, roof_tiles_red = original.roof_96_40_29, rooftiles_red = original.roof_96_40_29 }
	sourceProfiles.london_bank_1 = { stone_dark = original.stone_99_107_118, stone = original.stone_79_81_87, wood_side = original.timber_151_131_89, wood_light = original.timber_127_86_50, stone_light = original.stone_117_127_132, roof_tiles_red = original.roof_96_40_29, rooftiles_red = original.roof_96_40_29 }
	sourceProfiles.london_bank_2 = { stone_dark = original.stone_99_107_118, stone = original.stone_79_81_87, wood_side = original.timber_151_131_89, wood_light = original.timber_127_86_50, stone_light = original.stone_117_127_132, roof_tiles_red = original.roof_96_40_29, rooftiles_red = original.roof_96_40_29 }
	sourceProfiles.london_bank_3 = { stone_dark = original.stone_99_107_118, beige = original.plaster_158_154_119, wood_light = original.timber_127_86_50, windows = original.window_47_47_47, roof_tiles = original.roof_33_88_96, rooftiles = original.roof_33_88_96, wood_side = original.timber_151_131_89, stone = original.stone_79_81_87, stone_light = original.stone_117_127_132, roof_tiles_red = original.roof_96_40_29, rooftiles_red = original.roof_96_40_29 }
	sourceProfiles.london_scholar_1 = { stone_light = original.stone_117_127_132, stone_dark = original.stone_99_107_118, stone = original.stone_79_81_87, wood_side = original.timber_151_131_89, roof_tiles_red = original.roof_96_40_29, rooftiles_red = original.roof_96_40_29, beige = original.plaster_143_134_114 }
	sourceProfiles.london_scholar_2 = { stone_dark = original.stone_99_107_118, wood_light = original.timber_127_86_50, windows = original.window_47_47_47, roof_tiles = original.roof_33_88_96, rooftiles = original.roof_33_88_96, wood_side = original.timber_151_131_89, stone = original.stone_79_81_87, stone_light = original.stone_117_127_132, roof_tiles_red = original.roof_96_40_29, rooftiles_red = original.roof_96_40_29 }
	sourceProfiles.london_tavern_3 = { wood = original.timber_98_66_38, roof_tiles_red = original.roof_96_40_29, rooftiles_red = original.roof_96_40_29, plaster = original.plaster_158_154_119, windows = original.window_47_47_47, wood_light = original.timber_127_86_50, stone_dark = original.stone_99_107_118, stone_light = original.stone_117_127_132 }
	rawSourceProfiles.istanbul_trade_1 = {
		["따뜻한 회색 석조"] = original.stone_177_170_158,
		["짙은 호두나무"] = original.timber_121_81_50,
		["옅은 석회 마감"] = original.plaster_222_208_182,
		["붉은 테라코타"] = original.roof_182_96_65,
		["구운 기와 그늘"] = original.roof_158_74_49,
		["바랜 황갈색 차양"] = original.fabric_216_181_129,
		["붉은 천 차양 띠"] = original.fabric_188_118_89,
		["석조 기단"] = original.foundation_177_170_158,
		["석조 뒷벽"] = original.stone_177_170_158,
		["석조 하부 측벽"] = original.stone_177_170_158,
		["측벽 장식 띠"] = original.timber_121_81_50,
		["목조 격자 창벽"] = original.plaster_222_208_182,
		["입구 석조 기둥"] = original.stone_177_170_158,
		["입구 석조 기둥.001"] = original.stone_177_170_158,
		["입구 석조 기둥.002"] = original.stone_177_170_158,
		["석조 하부 측벽.001"] = original.stone_177_170_158,
		["측벽 장식 띠.001"] = original.timber_121_81_50,
		["목조 격자 창벽.001"] = original.plaster_222_208_182,
		["입구 석조 기둥.003"] = original.stone_177_170_158,
		["입구 석조 기둥.004"] = original.stone_177_170_158,
		["입구 석조 기둥.005"] = original.stone_177_170_158,
		["전면의 목조 인방"] = original.timber_121_81_50,
		["붉은 기와 지붕 단면"] = original.roof_182_96_65,
		["붉은 기와 지붕 단면.001"] = original.roof_158_74_49,
		["붉은 기와 지붕 단면.002"] = original.roof_182_96_65,
		["붉은 기와 지붕 단면.003"] = original.roof_158_74_49,
		["붉은 기와 지붕 단면.004"] = original.roof_158_74_49,
		["붉은 기와 지붕 단면.005"] = original.roof_182_96_65,
		["붉은 기와 지붕 단면.006"] = original.roof_158_74_49,
		["붉은 기와 지붕 단면.007"] = original.roof_182_96_65,
		["목조 용마루"] = original.timber_121_81_50,
		["직조 천 차양"] = original.fabric_216_181_129,
		["직조 천 차양.001"] = original.fabric_188_118_89,
		["직조 천 차양.002"] = original.fabric_216_181_129,
		["직조 천 차양.003"] = original.fabric_188_118_89,
		["직조 천 차양.004"] = original.fabric_216_181_129,
		["직조 천 차양.005"] = original.fabric_188_118_89,
		["직조 천 차양.006"] = original.fabric_216_181_129,
		["직조 천 차양.007"] = original.fabric_188_118_89,
		["직물 견본 판매대"] = original.timber_243_204_168,
		["직물 견본 판매대.001"] = original.timber_243_204_168,
		["직물 견본 판매대.002"] = original.timber_243_204_168,
		["직물 견본 판매대.003"] = original.timber_243_204_168,
		["시장 안쪽 석조 상인 업무대"] = original.plaster_222_208_182,
	}
	rawSourceProfiles.istanbul_trade_2 = {
		["따뜻한 회색 석조"] = original.stone_177_170_158,
		["짙은 호두나무"] = original.timber_121_81_50,
		["옅은 석회 마감"] = original.plaster_222_208_182,
		["붉은 테라코타"] = original.roof_182_96_65,
		["구운 기와 그늘"] = original.roof_158_74_49,
		["바랜 황갈색 차양"] = original.fabric_216_181_129,
		["붉은 천 차양 띠"] = original.fabric_188_118_89,
		["석조 기단"] = original.foundation_177_170_158,
		["석조 뒷벽"] = original.stone_177_170_158,
		["석조 하부 측벽"] = original.stone_177_170_158,
		["측벽 장식 띠"] = original.timber_121_81_50,
		["목조 격자 창벽"] = original.plaster_222_208_182,
		["입구 석조 기둥"] = original.stone_177_170_158,
		["입구 석조 기둥.001"] = original.stone_177_170_158,
		["입구 석조 기둥.002"] = original.stone_177_170_158,
		["돌출 상층 목조 격자창"] = original.timber_121_81_50,
		["상층 격자 세로살"] = original.plaster_222_208_182,
		["상층 격자 세로살.001"] = original.plaster_222_208_182,
		["상층 격자 세로살.002"] = original.plaster_222_208_182,
		["상층 격자 세로살.003"] = original.plaster_222_208_182,
		["상층 격자 세로살.004"] = original.plaster_222_208_182,
		["상층 격자 세로살.005"] = original.plaster_222_208_182,
		["상층 격자 세로살.006"] = original.plaster_222_208_182,
		["상층 격자 세로살.007"] = original.plaster_222_208_182,
		["상층 격자 가로살"] = original.plaster_222_208_182,
		["상층 격자 가로살.001"] = original.plaster_222_208_182,
		["상층 격자 가로살.002"] = original.plaster_222_208_182,
		["창 밑의 돌출 받침"] = original.plaster_222_208_182,
		["석조 하부 측벽.001"] = original.stone_177_170_158,
		["측벽 장식 띠.001"] = original.timber_121_81_50,
		["목조 격자 창벽.001"] = original.plaster_222_208_182,
		["입구 석조 기둥.003"] = original.stone_177_170_158,
		["입구 석조 기둥.004"] = original.stone_177_170_158,
		["입구 석조 기둥.005"] = original.stone_177_170_158,
		["돌출 상층 목조 격자창.001"] = original.timber_121_81_50,
		["상층 격자 세로살.008"] = original.plaster_222_208_182,
		["상층 격자 세로살.009"] = original.plaster_222_208_182,
		["상층 격자 세로살.010"] = original.plaster_222_208_182,
		["상층 격자 세로살.011"] = original.plaster_222_208_182,
		["상층 격자 세로살.012"] = original.plaster_222_208_182,
		["상층 격자 세로살.013"] = original.plaster_222_208_182,
		["상층 격자 세로살.014"] = original.plaster_222_208_182,
		["상층 격자 세로살.015"] = original.plaster_222_208_182,
		["상층 격자 가로살.003"] = original.plaster_222_208_182,
		["상층 격자 가로살.004"] = original.plaster_222_208_182,
		["상층 격자 가로살.005"] = original.plaster_222_208_182,
		["창 밑의 돌출 받침.001"] = original.plaster_222_208_182,
		["전면의 목조 인방"] = original.timber_121_81_50,
		["붉은 기와 지붕 단면"] = original.roof_182_96_65,
		["붉은 기와 지붕 단면.001"] = original.roof_158_74_49,
		["붉은 기와 지붕 단면.002"] = original.roof_182_96_65,
		["붉은 기와 지붕 단면.003"] = original.roof_158_74_49,
		["붉은 기와 지붕 단면.004"] = original.roof_158_74_49,
		["붉은 기와 지붕 단면.005"] = original.roof_182_96_65,
		["붉은 기와 지붕 단면.006"] = original.roof_158_74_49,
		["붉은 기와 지붕 단면.007"] = original.roof_182_96_65,
		["목조 용마루"] = original.timber_121_81_50,
		["직조 천 차양"] = original.fabric_216_181_129,
		["직조 천 차양.001"] = original.fabric_188_118_89,
		["직조 천 차양.002"] = original.fabric_216_181_129,
		["직조 천 차양.003"] = original.fabric_188_118_89,
		["직조 천 차양.004"] = original.fabric_216_181_129,
		["직조 천 차양.005"] = original.fabric_188_118_89,
		["직조 천 차양.006"] = original.fabric_216_181_129,
		["직조 천 차양.007"] = original.fabric_188_118_89,
		["직물 견본 판매대"] = original.timber_243_204_168,
		["직물 견본 판매대.001"] = original.timber_243_204_168,
		["직물 견본 판매대.002"] = original.timber_243_204_168,
		["직물 견본 판매대.003"] = original.timber_243_204_168,
		["시장 안쪽 석조 상인 업무대"] = original.plaster_222_208_182,
	}
	rawSourceProfiles.istanbul_trade_3 = {
		["따뜻한 회색 석조"] = original.stone_177_170_158,
		["짙은 호두나무"] = original.timber_121_81_50,
		["옅은 석회 마감"] = original.plaster_222_208_182,
		["붉은 테라코타"] = original.roof_182_96_65,
		["구운 기와 그늘"] = original.roof_158_74_49,
		["바랜 황갈색 차양"] = original.fabric_216_181_129,
		["붉은 천 차양 띠"] = original.fabric_188_118_89,
		["석조 기단"] = original.foundation_177_170_158,
		["석조 뒷벽"] = original.stone_177_170_158,
		["석조 하부 측벽"] = original.stone_177_170_158,
		["측벽 장식 띠"] = original.timber_121_81_50,
		["목조 격자 창벽"] = original.plaster_222_208_182,
		["입구 석조 기둥"] = original.stone_177_170_158,
		["입구 석조 기둥.001"] = original.stone_177_170_158,
		["입구 석조 기둥.002"] = original.stone_177_170_158,
		["돌출 상층 목조 격자창"] = original.timber_121_81_50,
		["상층 격자 세로살"] = original.plaster_222_208_182,
		["상층 격자 세로살.001"] = original.plaster_222_208_182,
		["상층 격자 세로살.002"] = original.plaster_222_208_182,
		["상층 격자 세로살.003"] = original.plaster_222_208_182,
		["상층 격자 세로살.004"] = original.plaster_222_208_182,
		["상층 격자 세로살.005"] = original.plaster_222_208_182,
		["상층 격자 세로살.006"] = original.plaster_222_208_182,
		["상층 격자 세로살.007"] = original.plaster_222_208_182,
		["상층 격자 가로살"] = original.plaster_222_208_182,
		["상층 격자 가로살.001"] = original.plaster_222_208_182,
		["상층 격자 가로살.002"] = original.plaster_222_208_182,
		["창 밑의 돌출 받침"] = original.plaster_222_208_182,
		["석조 하부 측벽.001"] = original.stone_177_170_158,
		["측벽 장식 띠.001"] = original.timber_121_81_50,
		["목조 격자 창벽.001"] = original.plaster_222_208_182,
		["입구 석조 기둥.003"] = original.stone_177_170_158,
		["입구 석조 기둥.004"] = original.stone_177_170_158,
		["입구 석조 기둥.005"] = original.stone_177_170_158,
		["돌출 상층 목조 격자창.001"] = original.timber_121_81_50,
		["상층 격자 세로살.008"] = original.plaster_222_208_182,
		["상층 격자 세로살.009"] = original.plaster_222_208_182,
		["상층 격자 세로살.010"] = original.plaster_222_208_182,
		["상층 격자 세로살.011"] = original.plaster_222_208_182,
		["상층 격자 세로살.012"] = original.plaster_222_208_182,
		["상층 격자 세로살.013"] = original.plaster_222_208_182,
		["상층 격자 세로살.014"] = original.plaster_222_208_182,
		["상층 격자 세로살.015"] = original.plaster_222_208_182,
		["상층 격자 가로살.003"] = original.plaster_222_208_182,
		["상층 격자 가로살.004"] = original.plaster_222_208_182,
		["상층 격자 가로살.005"] = original.plaster_222_208_182,
		["창 밑의 돌출 받침.001"] = original.plaster_222_208_182,
		["전면의 목조 인방"] = original.timber_121_81_50,
		["붉은 기와 지붕 단면"] = original.roof_182_96_65,
		["붉은 기와 지붕 단면.001"] = original.roof_158_74_49,
		["붉은 기와 지붕 단면.002"] = original.roof_182_96_65,
		["붉은 기와 지붕 단면.003"] = original.roof_158_74_49,
		["붉은 기와 지붕 단면.004"] = original.roof_158_74_49,
		["붉은 기와 지붕 단면.005"] = original.roof_182_96_65,
		["붉은 기와 지붕 단면.006"] = original.roof_158_74_49,
		["붉은 기와 지붕 단면.007"] = original.roof_182_96_65,
		["목조 용마루"] = original.timber_121_81_50,
		["직조 천 차양"] = original.fabric_216_181_129,
		["직조 천 차양.001"] = original.fabric_188_118_89,
		["직조 천 차양.002"] = original.fabric_216_181_129,
		["직조 천 차양.003"] = original.fabric_188_118_89,
		["직조 천 차양.004"] = original.fabric_216_181_129,
		["직조 천 차양.005"] = original.fabric_188_118_89,
		["직조 천 차양.006"] = original.fabric_216_181_129,
		["직조 천 차양.007"] = original.fabric_188_118_89,
		["넓은 홀의 안쪽 열주"] = original.plaster_222_208_182,
		["넓은 홀의 안쪽 열주.001"] = original.plaster_222_208_182,
		["직물 견본 판매대"] = original.timber_243_204_168,
		["직물 견본 판매대.001"] = original.timber_243_204_168,
		["직물 견본 판매대.002"] = original.timber_243_204_168,
		["직물 견본 판매대.003"] = original.timber_243_204_168,
		["시장 안쪽 석조 상인 업무대"] = original.plaster_222_208_182,
	}

	local function normalName(name)
		return name:gsub("(%l)(%u)", "%1_%2"):lower():gsub("[^%w]+", "_"):gsub("^_+", ""):gsub("_+$", "")
	end

	-- The registered Tudor palace's nine exterior roofs share a map-free GLB Slate tile
	-- material. These exact node families are not the brick facade or lead windows.
	local londonPalaceSlate = C(83, 98, 108) -- GLB linear [0.086, 0.121, 0.151] converted to sRGB.
	local londonPalaceRoofNodes = {
		steep_slate_gable = true,
		tudor_turret_lead_octagonal_roof = true,
		gatehouse_black_slate_roof = true,
		slate_tile = true, -- importer may expose the shared material name instead of its node.
	}

	local function contains(name, tokens)
		for _, token in tokens do
			if name:find(token, 1, true) then return true end
		end
		return false
	end

	local glassNames = { "glazing", "leaded_glass", "windowpane", "window_pane", "glass_panel", "window_glass", "glass" }
	local frameNames = { "shutter", "mullion", "window_trim", "window_frame", "window_sill", "window_leading",
		"window_surround", "door_trim", "door_jamb", "door_frame", "lintel", "sash", "louver", "jalousie" }
	local metalNames = { "hinge", "latch", "iron", "metal", "bronze", "copper", "hardware", "brass", "wrought", "doorknob" }
	local entryNames = { "door_panel", "door_leaf", "door_frame", "doorway", "entrance", "entry", "door", "gate" }
	local roofNames = { "roof_tile", "rooftile", "roof", "shingle", "terracotta", "eaves", "ridge_cap", "slate_tile" }
	local timberNames = { "timber", "wood", "plank", "beam", "oak", "railing", "rafter", "joist", "half_timber", "woodwork" }
	local stoneNames = { "stone", "masonry", "foundation", "plinth", "column", "pillar", "stair", "architrave", "arch", "granite", "marble", "quoin", "buttress" }
	local plasterNames = { "plaster", "stucco", "limewash", "wall_white", "wall_cream", "beige" }
	local brickNames = { "brick", "english_bond" }
	local windowNames = { "window" }
	local fabricNames = { "awning", "canvas", "cloth", "fabric" }

	local function roleFor(name)
		if contains(name, fabricNames) then return "fabric" end
		if contains(name, glassNames) then return "glass" end
		if contains(name, metalNames) then return "metal" end
		if contains(name, frameNames) then
			return if contains(name, stoneNames) then "stone_frame" else "frame"
		end
		-- Stone architraves/entry lintels are not wooden doors.
		if name:find("foundation", 1, true) or name:find("plinth", 1, true) then return "foundation" end
		-- 지붕과 외벽에 붙은 목조 구조재는 기와나 회벽과 구분한다.
		if name:find("rafter", 1, true) or name:find("joist", 1, true) or name:find("half_timber", 1, true) then
			return "timber"
		end
		if contains(name, roofNames) and not contains(name, timberNames) then return "roof" end
		if contains(name, plasterNames) then return "plaster" end
		if contains(name, brickNames) then return "brick" end
		if contains(name, stoneNames) and not contains(name, timberNames) then return "stone" end
		if contains(name, entryNames) then return "entry" end
		if contains(name, windowNames) then return "window" end
		if contains(name, timberNames) then return "timber" end
		if name:match("^wall_") or name:match("_wall$") or name == "wall" or name == "facade" or name == "exterior_wall" or name == "wall_panel" then return "wall" end
		return nil
	end

	function Finish.isBuilding(kind, asset)
		if kind ~= "Town" and kind ~= "Castle" then return false end
		local name = normalName(asset)
		if kind == "Castle" then
			return not contains(name, { "flag", "banner", "ground", "rock", "tree", "plant", "cargo", "cart" })
		end
		if sourceProfiles[asset] then return true end
		return contains(name, { "house", "church", "temple", "palace", "guild", "landmark", "tower", "civic", "_bld_",
			"_bank_", "_trade_", "_tavern_", "_diplomacy_", "_scholar_", "wall", "roof", "window", "door", "arch",
			"fort", "gate", "bridge", "column", "stairs", "chapel", "eastasia_", "windmill", "market_stall", "warehouse", "lighthouse", "shrine" })
	end

	local function exactEntry(profile, name)
		local base = name:gsub("_%d+$", "")
		local hit = profile[name] or profile[base]
		if hit then return hit end
		-- Importer can prefix a material name with its owning mesh/node. Only unique suffixes count.
		local found
		for alias, value in profile do
			if name:sub(-#alias - 1) == "_" .. alias or base:sub(-#alias - 1) == "_" .. alias then
				if found and found ~= value then return nil end
				found = value
			end
		end
		return found
	end

	local function resolve(model, p, asset, profile, rawProfile)
		local name = normalName(p.Name)
		local base = name:gsub("_%d+$", "")
		local annotated = roleFor(base)
		local entry = profile and exactEntry(profile, name)
		if rawProfile then
			entry = rawProfile[p.Name] or rawProfile[p.Name:gsub("_Node$", "")] or entry
			local owner = p.Parent
			if not entry and owner and owner ~= model and #owner:GetChildren() == 1 then
				entry = rawProfile[owner.Name] or rawProfile[owner.Name:gsub("_Node$", "")]
			end
		end
		if entry then
			-- Explicit shape names override the surface's role, e.g. oak used by a door leaf.
			return annotated or entry[1], entry[2], true
		end
		local parent = p.Parent
		-- A name-only fallback never supplies permission to tint protected PBR.
		-- Do not treat an arbitrary part of a whole house as the same material.
		if annotated then return annotated, nil, false end
		if parent and parent ~= model then
			local partContainer = normalName(parent.Name):gsub("_%d+$", "")
			local matched = profile and exactEntry(profile, partContainer)
			-- A multi-piece parent can have inherited material names of its own. Use its name only when it owns one part.
			if matched and #parent:GetChildren() == 1 then return matched[1], matched[2], true end
		end
		if asset == "house" and (base == "house" or base == "meshpart" or base == "part") then
			return "wall", nil, false -- registered generic one-material house shell only
		end
		return nil, nil, false
	end

	local function neutral(c)
		local low = math.min(c.R, c.G, c.B)
		return low >= 0.33 and math.max(c.R, c.G, c.B) - low <= 0.11
	end

	-- These registered Kenney panels are two real masonry slots, not wood or glass.
	-- The single flat wall, recessed reveal, and projecting surround receive separate finishes.
	local kitFaces = {
		kenney_grey_wall_01 = "wall",
		kenney_grey_arch_01 = "stone_frame",
		kenney_grey_window_round_01 = "stone_frame",
		kenney_grey_window_round_long_01 = "stone_frame",
		kenney_grey_window_round_sill_01 = "stone_frame",
		kenney_grey_window_narrow_01 = "stone_frame",
		kenney_grey_window_square_01 = "stone_frame",
		kenney_grey_door_round_01 = "stone_frame",
		kenney_grey_door_square_01 = "stone_frame",
	}
	local function kitRole(asset, name)
		local role = kitFaces[asset]
		if not role then return nil end
		local part = normalName(name):gsub("_%d+$", "")
		if part == "dark_stone" or part:sub(-11) == "_dark_stone" then return "stone_reveal" end
		return role
	end

	local function finishStyle(role, original, wall, roof, climate, material)
		if role == "foundation" then
			return (original or wall):Lerp(if climate == "dry" then C(151,112,75) else C(73,78,85), 0.72), Material.Cobblestone
		elseif role == "stone_frame" or role == "stone_reveal" then
			local recessed = role == "stone_reveal"
			local stone = if climate == "dry" then C(221, 185, 140)
				elseif climate == "clay" then C(230, 210, 177) else C(204, 201, 190)
			local shade = if climate == "north" then C(101, 103, 105) else C(115, 90, 69)
			return if recessed then shade:Lerp(wall, 0.11) else stone:Lerp(wall, 0.14),
				if climate == "dry" then Material.Sandstone else Material.Limestone
		elseif role == "glass" then
			return original or C(122, 154, 164), Material.Glass
		elseif role == "window" or role == "frame" then
			-- Keep an opaque painted shutter opaque; only explicit glass/glazing uses Glass.
			return if role == "window" then (original or C(62, 77, 81)):Lerp(C(61, 85, 91), 0.48)
				else original or C(101, 71, 48):Lerp(roof, 0.36), Material.Wood
		elseif role == "entry" then
			return original or C(104, 60, 36):Lerp(roof, 0.24), Material.WoodPlanks
		elseif role == "roof" then
			local tile = if climate == "north" then C(56, 73, 86) elseif climate == "clay" then C(151, 63, 38) else C(173, 121, 79)
			return (original or roof):Lerp(roof, 0.42):Lerp(tile, if math.abs(wall.R-roof.R)+math.abs(wall.G-roof.G)+math.abs(wall.B-roof.B) < 0.36 then 0.62 else 0.12),
				if climate == "clay" then Material.ClayRoofTiles
				elseif climate == "dry" then Material.Sandstone else Material.RoofShingles
		elseif role == "timber" then
			return original or C(125, 89, 57):Lerp(wall, 0.12), Material.WoodPlanks
		elseif role == "brick" then
			return (original or C(146, 82, 60)):Lerp(C(160, 91, 67), 0.30):Lerp(wall, 0.18), Material.Brick
		elseif role == "plaster" then
			return (original or wall):Lerp(wall, 0.40), Material.Plaster
		elseif role == "stone" then
			local surrounding = if climate == "dry" then C(191, 159, 117)
				elseif climate == "clay" then C(183, 151, 115) else C(161, 139, 110)
			return (original or surrounding):Lerp(surrounding, 0.34):Lerp(wall, 0.12),
				if climate == "dry" then Material.Sandstone else Material.Limestone
		elseif role == "wall" then
			return wall, if climate == "north" then Material.Brick else Material.Plaster
		elseif role == "metal" then
			return original or C(87, 78, 66), Material.Metal
		elseif role == "fabric" then
			return original or C(174, 101, 62):Lerp(roof, 0.48), Material.Fabric
		end
		return original or wall, material
	end

	function Finish.apply(model, p, kind, asset, wall, roof, climate, assemblyTint, registeredAssetId, portId)
		if p.Transparency >= 0.95 or p.Material == Material.Neon or p.MaterialVariant ~= "" then return false end
		if p:IsA("MeshPart") and p.TextureID ~= "" then return false end
		for _, child in p:GetChildren() do
			if (child:IsA("SpecialMesh") and child.TextureId ~= "")
				or ((child:IsA("Decal") or child:IsA("Texture")) and child.Texture ~= "") then return false end
		end
		local surface = p:FindFirstChildOfClass("SurfaceAppearance")
		local sourceId = sourcePaletteAssetIds[asset]
		local pinned = kind == "Town" and sourceId ~= nil and sourceId == registeredAssetId
		local profile = if kind == "Town" and (not sourceId or pinned) then sourceProfiles[asset] else nil
		local londonGableId = if portId == "london" and kind == "Town" then londonGableIds[asset] else nil
		if londonGableId and londonGableId == registeredAssetId then
			profile, pinned = londonGableProfile, true
		end
		local role, original, exact = resolve(model, p, asset, profile, if pinned then rawSourceProfiles[asset] else nil)
		-- Match the existing registered source and exact normalized node (including numbered copies).
		-- Never infer roof color for the palace's unrelated geometry or an unverified replacement.
		local exactPalaceRoof = kind == "Town" and asset == "london_palace" and registeredAssetId == 135954128448514
			and londonPalaceRoofNodes[normalName(p.Name):gsub("_%d+$", ""):gsub("_node$", ""):gsub("_%d+$", "")] == true
		if exactPalaceRoof then
			if not neutral(p.Color) then return false end -- leave intact authored color and material untouched.
			role, original, exact = "roof", londonPalaceSlate, true
		end
		-- An existing authored PBR map wins, including texture slots baked by the importer.
		local panel = if kind == "Town" and not surface then kitRole(asset, p.Name) else nil
		if panel then
			role, original = panel, nil
			wall = assemblyTint or wall
		end
		if not role then return false end
		-- If an ordinary game script cannot read a map, preserve it unless the exact registered
		-- source and exact part name prove it had no authored color map. Never remove/write a map.
		if surface then
			local ok, hasColorMap = pcall(function() return surface.ColorMap ~= "" end)
			if (ok and hasColorMap) or (not ok and not exact) or not neutral(surface.Color) then return false end
		else
			-- Named legacy parts can arrive as gray stone, slate, glass or concrete rather than plastic.
			-- Don't override an already authored brown/green/blue finish or a dark shadow lining.
			if not neutral(p.Color) and not (p.Color == wall or p.Color == roof) then
				-- 색만 남은 수입 부재는 원색과 반사율을 유지하고 바탕 재질만 복구한다.
				if p.Material ~= Material.Plastic and p.Material ~= Material.SmoothPlastic then return false end
				if role == "glass" or role == "stone_reveal" then return false end
				local _, base = finishStyle(role, original, wall, roof, climate, p.Material)
				if base == p.Material then return false end
				p.Material = base
				return true
			end
			local material = p.Material
			if material == Material.Glass and role ~= "glass" then return false end
			if material == Material.Metal and role ~= "metal" then return false end
		end
		local paint, material = finishStyle(role, original, wall, roof, climate, p.Material)
		if (pinned or exactPalaceRoof) and exact and original then
			paint = original
			local name = normalName(p.Name):gsub("_%d+$", "")
			if role == "roof" and (name:match("roof_tiles_red$") or name:match("rooftiles_red$")) then
				material = Material.ClayRoofTiles
			end
		end
		p.Color = paint
		p.Reflectance = if material == Material.Glass then 0.035 elseif material == Material.Metal then 0.018 else 0
		if surface then
			surface.Color = paint -- all normal/roughness/metalness maps and opacity remain unchanged
		else
			p.Material = material
		end
		return true
	end

	return Finish
end

return BuildingFinish
