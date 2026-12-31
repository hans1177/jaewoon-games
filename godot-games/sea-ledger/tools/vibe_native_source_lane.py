#!/usr/bin/env python3
"""Existing common native source lane, exact canonical folder receipts and immutable HOLD memory.
No AI provider, no new recurring schedule, no live asset copy, no token in producers.
"""
import argparse,hashlib,json,os,re,shutil,subprocess,sys,time
from pathlib import Path
import vibe_native_batch as batch
import vibe_native_job as native
ROOT=native.ROOT
GAME=native.GAME
TARGET43=native.TURKEY_TARGET43_SHA
PLANNED_DEPS={"numpy":"2.3.5","scipy":"1.17.0","Pillow":"13.0.0"}
SCHEMA="sea-ledger-vibe-source-terminal-v2"
MAX_BLOB=8*1024*1024
MAX_JOB_BYTES=16*1024*1024
MAX_RUN_BYTES=32*1024*1024
# Exact measured specialist bundles fit these conservative per-lineage caps.
# Unknown families retain the full existing per-job cap.
CAP_MIB={"turkey":16,"stingray":8,"dolphin":8,"orca":8,"oyster":8,"lobster":12,"manta":8,"quail":8,"skate":12,"pearl_oyster":8,"barracuda":4,"swordfish":4,"flying_fish":4,"piranha":8,"koi":8,"seaeagle":8,"bald_eagle":8,"condor":8,"gull":8,"gannet":8,"frigatebird":8,"ostrich":8,"emu":8,"kiwi":8,"crane":8,"eider":8,"penguin":8,"peafowl":8}
def durable_cap(species):return CAP_MIB.get(species,16)*1024*1024
BLOB=re.compile(r"^vibe-native-blob-([0-9a-f]{64})\.(glb|json|log|png|jpg)$")
TERMINAL=re.compile(r"^vibe-native-v2-[0-9a-f]{64}\.json$")
CATEGORY_TERMINAL=re.compile(r"^vibe-native-category-[0-9a-f]{64}\.json$")
ROLE_TEXTURE_TERMINAL=re.compile(r"^vibe-native-role-[0-9a-f]{64}\.json$")
INTERIOR_TERMINAL=re.compile(r"^vibe-native-interior-[0-9a-f]{64}\.json$")
INTERIOR_SCENE_BLOB=re.compile(r"^vibe-native-interior-scene-([0-9a-f]{64})\.scn$")
COMPACT_UV_TERMINAL=re.compile(r"^vibe-native-uv-[0-9a-f]{64}\.json$")
VISUAL_TERMINAL=re.compile(r"^vibe-native-visual-[0-9a-f]{64}\.json$")
MOTION_TERMINAL=re.compile(r"^vibe-native-motion-[0-9a-f]{64}\.json$")
EXPERIENCE_BACKFILL=re.compile(r"^vibe-correction-experience-[0-9a-f]{64}-[0-9a-f]{64}\.json$")
TAG="sea-ledger-concepts"
HEX=re.compile(r"^[0-9a-f]{64}$")
SHA=re.compile(r"^[0-9a-f]{40}$")
SOURCE_CHANGE=re.compile(r"^godot-games/sea-ledger/tools/(birds|fish|beasts)/references/[a-z][a-z0-9_]{0,79}_(?:reference|dorsal_corrected_v2|dorsal_front_corrected_v1|ventral_reference)(?:\.png|\.png\.receipt\.json|\.receipt\.json|_receipt\.json)$")
RECIPE_CHANGES={"godot-games/sea-ledger/"+p for p in (
 "tools/vibe_concept_outfit_restore.py",
 "assets/people/dockhand_concept_m.glb","assets/people/human_f.glb","assets/people/human_m.glb","assets/people/merchant_concept_m.glb","assets/people/tex/bake_coat_skirt_m_dif.jpg","assets/people/tex/bake_coat_skirt_m_nor.jpg","assets/people/tex/bake_dockhand_hem_skirt_m_dif.jpg","assets/people/tex/bake_dockhand_hem_skirt_m_nor.jpg","assets/people/tex/bake_dockhand_shirt_m_dif.jpg","assets/people/tex/bake_dockhand_shirt_m_nor.jpg","assets/people/tex/bake_dockhand_trousers_m_dif.jpg","assets/people/tex/bake_dockhand_trousers_m_nor.jpg","assets/people/tex/bake_dockhand_vest_m_dif.jpg","assets/people/tex/bake_dockhand_vest_m_nor.jpg","assets/people/tex/bake_doublet_f_linen_dif.jpg","assets/people/tex/bake_doublet_f_linen_nor.jpg","assets/people/tex/bake_doublet_m_dif.jpg","assets/people/tex/bake_doublet_m_nor.jpg","assets/people/tex/bake_jerkin_f_dif.jpg","assets/people/tex/bake_jerkin_f_nor.jpg","assets/people/tex/bake_jerkin_m_dif.jpg","assets/people/tex/bake_jerkin_m_nor.jpg","assets/people/tex/bake_jerkin_m_rou.jpg","assets/people/tex/bake_jerkin_skirt_f_dif.jpg","assets/people/tex/bake_jerkin_skirt_f_nor.jpg","assets/people/tex/bake_jerkin_skirt_m_dif.jpg","assets/people/tex/bake_jerkin_skirt_m_nor.jpg","assets/people/tex/bake_jerkin_skirt_m_rou.jpg","assets/people/tex/bake_merchant_jacket_m_dif.jpg","assets/people/tex/bake_merchant_jacket_m_nor.jpg","assets/people/tex/bake_merchant_peplum_skirt_m_dif.jpg","assets/people/tex/bake_merchant_peplum_skirt_m_nor.jpg","assets/people/tex/bake_shirt_m_linen_dif.jpg","assets/people/tex/bake_shirt_m_linen_nor.jpg","assets/people/tex/bake_shirt_m_linen_rou.jpg","assets/people/tex/bake_voyager_blouse_f_dif.jpg","assets/people/tex/bake_voyager_blouse_f_nor.jpg","assets/people/tex/bake_voyager_jacket_f_dif.jpg","assets/people/tex/bake_voyager_jacket_f_nor.jpg","assets/people/tex/bake_voyager_panel_skirt_f_dif.jpg","assets/people/tex/bake_voyager_panel_skirt_f_nor.jpg","assets/people/tex/bake_wide_m_linen_dif.jpg","assets/people/tex/bake_wide_m_linen_nor.jpg","assets/people/tex/bake_wide_m_linen_rou.jpg","assets/people/voyager_concept_f.glb","tools/people/dockhand_bake_receipt.json","tools/people/dockhand_prior_palette.json","tools/people/merchant_bake_receipt.json","tools/people/merchant_baker.py","tools/people/voyager_bake_receipt.json","tools/vibe_concept_outfit_profiles.json","tools/vibe_concept_outfit_queue.py",
 "tools/vibe_native_job.py","tools/vibe_native_batch.py","tools/vibe_native_source_lane.py",
 "tools/vibe_female_merchant_stage.py","tools/people/female_merchant_pose_probe.gd","tools/people/merchant_baker_exact_surface.py","tools/people/merchant_baker.py","tools/people/ref/active_garment_bake/female_merchant_reference.png","tools/people/ref/active_garment_bake/female_merchant_reference.receipt.json","assets/people/tex/bake_coat_f_dif.jpg","assets/people/tex/bake_coat_skirt_f_dif.jpg",
 "tools/vibe_female_merchant_preview.py","tools/people/female_merchant_review_capture.gd",
 "tools/interiors/vibe_interior_queue.py","tools/interiors/vibe_interior_adapter.py","tools/interiors/vibe_interior_stage.py","tools/interiors/interior_producer.gd","tools/interiors/stage_native.gd","tools/interiors/project.godot",
 "tools/vibe_category_source_lane.py","tools/vibe_goods_queue.py","tools/vibe_goods_adapter.py","tools/vibe_goods_container_adapter.py","tools/vibe_goods_feather_adapter.py","tools/goods3d/feather_profile.py","tools/goods3d/feather_depth_check.py","tools/goods3d/feather_import_probe.gd","tools/goods3d/feather_source_observation.json","tools/goods3d/references/feathers_side_rear_top_reference.png","tools/goods3d/references/feathers_side_rear_top_reference.png.receipt.json","assets/goods3d_glb/feathers.glb","assets/goods3d_glb/feathers.json","assets/goods/feathers.png","assets/goods3d_ai/feathers.png","tools/vibe_goods_vanilla_bundle_adapter.py","tools/goods3d/vanilla_bundle_profile.py","tools/goods3d/vanilla_bundle_check.py","tools/goods3d/vanilla_bundle_import_probe.gd","tools/goods3d/vanilla_bundle_source_observation.json","tools/goods3d/references/vanilla_side_rear_top_reference.png","tools/goods3d/references/vanilla_side_rear_top_reference.png.receipt.json","assets/goods3d_glb/vanilla.glb","assets/goods3d_glb/vanilla.json","assets/goods/vanilla.png","assets/goods3d_ai/vanilla.png","tools/vibe_goods_clove_cluster_adapter.py","tools/goods3d/clove_cluster_profile.py","tools/goods3d/clove_cluster_check.py","tools/goods3d/clove_cluster_import_probe.gd","tools/goods3d/clove_cluster_source_observation.json","tools/goods3d/references/cloves_side_rear_top_reference.png","tools/goods3d/references/cloves_side_rear_top_reference.png.receipt.json","assets/goods3d_glb/cloves.glb","assets/goods3d_glb/cloves.json","assets/goods/cloves.png","assets/goods3d_ai/cloves.png","tools/vibe_goods_specimen_tray_adapter.py","tools/goods3d/specimen_tray_profile.py","tools/goods3d/specimen_tray_check.py","tools/goods3d/specimen_tray_import_probe.gd","tools/goods3d/specimen_tray_source_observation.json","tools/goods3d/references/nitrate_side_rear_top_reference.png","tools/goods3d/references/nitrate_side_rear_top_reference.png.receipt.json","assets/goods3d_glb/nitrate.glb","assets/goods3d_glb/nitrate.json","assets/goods/nitrate.png","assets/goods3d_ai/nitrate.png","tools/vibe_goods_jewelry_relief_adapter.py","tools/goods3d/jewelry_relief_profile.py","tools/goods3d/jewelry_relief_check.py","tools/goods3d/jewelry_relief_import_probe.gd","tools/goods3d/jewelry_relief_source_observation.json","tools/goods3d/references/p_jewelry_side_rear_top_reference.png","tools/goods3d/references/p_jewelry_side_rear_top_reference.png.receipt.json","assets/goods3d_glb/p_jewelry.glb","assets/goods3d_glb/p_jewelry.json","assets/goods/p_jewelry.png","assets/goods3d_ai/p_jewelry.png","tools/goods3d/jewelry_direct_route_probe.gd","assets/people/dockhand_concept_m.glb","tools/vibe_layer_fit_retention.py","tools/people/fit/dockhand_interlayer_fit_observation.json","tools/people/fit/dockhand_interlayer_position_patch.json","tools/people/garment_layer_fit.py","tools/people/garment_fit.py","tools/people/fit_pose_capture_dockhand.gd","tools/vibe_role_outfit_stage.py","tools/vibe_uv_repack_stage.py","tools/people/garment_uv_repack.py","tools/people/garment_uv_repack_probe.gd","tools/people/fishwife_apron_compact_uv_proof.json","assets/people/tex/fab_linen_dif.jpg","assets/people/tex/fab_linen_nor.jpg","assets/people/tex/fab_linen_rou.jpg","tools/vibe_outfit_stage.py","tools/people/role_fabric_profile.py","tools/people/active_garment_female_sailor.py","scripts/human.gd","assets/people/human_m.glb","assets/people/human_f.glb","assets/people/tex/fab_wool_dif.jpg","assets/people/tex/fab_wool_nor.jpg","assets/people/tex/fab_wool_rou.jpg","tools/people/ref/active_garment_bake/roles/m_farmer_reference.png","tools/people/ref/active_garment_bake/roles/m_farmer_reference.png.receipt.json","tools/people/ref/active_garment_bake/roles/f_fishwife_reference.png","tools/people/ref/active_garment_bake/roles/f_fishwife_reference.png.receipt.json","tools/goods3d/container_profile.py","tools/goods3d/whale_oil_closed_container_proof.json","tools/goods3d/references/whale_oil_side_rear_top_reference.png","tools/goods3d/references/whale_oil_side_rear_top_reference.png.receipt.json","assets/goods3d_glb/whale_oil.glb","assets/goods3d_glb/whale_oil.json","tools/vibe_active_stage.py",
 "tools/goods3d/cargo_material_profile.py","ASSET_SOURCES.md","data/ports.json","data/goods3d.json","scripts/good_icon.gd",
 "assets/goods3d_glb/apple.glb","assets/goods3d_glb/apple.json","assets/goods3d_glb/potato.glb","assets/goods3d_glb/potato.json",
 "assets/goods3d_glb/milk.glb","assets/goods3d_glb/milk.json","assets/goods3d_glb/gum_arabic.glb","assets/goods3d_glb/gum_arabic.json",
 "tools/vibe_native_visual_lane.py","tools/vibe_native_render.gd","tools/vibe_native_dispatch_compat.json",
 "tools/vibe_image_ingress.py","tools/vibe_authenticated_upload.py","tools/vibe_github_source_intake.py",
 "tools/fish/marine_closed_loop_stage.py","tools/fish/crustacean_generator.py","tools/fish/crustacean_auto_repair.py","tools/fish/crustacean_motion_probe.gd",
 "tools/fish/manta_profile.py","tools/fish/manta_motion_probe.gd","tools/vibe_specialist_repair.py","tools/vibe_correction_memory.py","tools/fish/vibe_correction_memory_live.py","tools/fish/vibe_dolphin_motion_recheck.py","tools/fish/vibe_dolphin_texture_lane.py","tools/fish/vibe_dolphin_registered_identity.py","tools/fish/vibe_dolphin_texture_transfer.py","tools/fish/dolphin_ventral_texture_repair.py",
 "tools/vibe_native_registration.py","tools/vibe_native_registration_probe.gd","tools/vibe_native_registration_policy.json","tools/fish/vibe_asset_only_registration.py",
 "data/native_knowledge_models.json","scripts/model_view.gd",
 "tools/vibe_missing_source_inventory.py","tools/vibe_pending_source_evidence.json",
 "tools/birds/supplements/cormorant_folded_side_front.png","tools/birds/supplements/cormorant_folded_side_front.receipt.json",
 "tools/birds/supplements/albatross_folded_side_front.png","tools/birds/supplements/albatross_folded_side_front.receipt.json",
 "tools/birds/alcid_family_source.py","tools/birds/alcid_family_stage.py","tools/birds/alcid_family_profiles.json","tools/birds/alcid_family_check.py","tools/birds/alcid_motion_probe.gd","tools/birds/supplements/puffin_spread_dorsal.png","tools/birds/supplements/puffin_spread_dorsal.receipt.json",
 "tools/birds/toucan_family_stage.py","tools/birds/toucan_family_source.py","tools/birds/toucan_family_profile.json","tools/birds/supplements/toucan_dorsal_wingspread.png","tools/birds/supplements/toucan_dorsal_wingspread.receipt.json",
 "tools/birds/wildduck_closed_registration.py","tools/birds/wildduck_closed_revision_source.py","tools/birds/wildduck_closed_revision_profile.json","assets/vibe_review/zoo_wildduck_review.glb","assets/vibe_review/zoo_wildduck_review_closed_v1.glb",
 "tools/birds/cormorant_motion_revision.py","tools/birds/cormorant_motion_probe.gd","tools/birds/cormorant_review_registration.py","assets/vibe_review/zoo_cormorant_review.glb","assets/vibe_review/zoo_cormorant_review_swim_v1.glb","assets/vibe_review/zoo_cormorant_review_swim_v1.glb.import","tools/birds/raptor_review_revision.py","tools/birds/compact_galliform_stage.py","tools/birds/compact_galliform_source.py","tools/birds/compact_galliform_quail_profile.json","tools/birds/compact_galliform_motion_probe.gd",
 "tools/birds/compact_galliform_guineafowl_profile.json","tools/birds/compact_galliform_pheasant_profile.json",
 "tools/beasts/quadruped_family_stage.py","tools/beasts/quadruped_family_profiles.json","tools/beasts/equid_family_stage.py","tools/beasts/equid_family_profiles.json","tools/beasts/camelid_family_profiles.json","tools/beasts/camelid_family_stage.py","tools/beasts/llama_camelid_stage.py","tools/beasts/llama_ear_seating.py","tools/beasts/llama_source_probe.py","tools/beasts/evidence/llama_independent_source_observation.json","tools/beasts/evidence/llama_ear_seating_observation.json","tools/beasts/source_surface_sliver_repair.py","tools/beasts/camelid_source_probe.py","tools/beasts/camelid_source_hold_profiles.json","tools/beasts/evidence/camel_padded_source_observation.json","tools/beasts/evidence/camel_source_surface_sliver_observation.json","tools/beasts/evidence/equid_mule_fixture_receipt.json","tools/beasts/evidence/tiger_independent_source_observation.json","scripts/port_country.gd","scripts/port_traffic.gd","tools/beasts/quadruped_family_motion_probe.gd","tools/beasts/beast.py","tools/beasts/auto.py","tools/beasts/heads.py","scripts/beast.gd","shaders/beast_fur.gdshader",
 "tools/birds/wading_family_stage.py","tools/birds/wading_family_profiles.json","tools/birds/wading_family_source.py","tools/birds/raptor_family_stage.py","tools/birds/raptor_family_profiles.json","tools/birds/raptor_family_source.py","tools/birds/seabird_family_stage.py","tools/birds/seabird_family_profiles.json","tools/birds/seabird_family_source.py","tools/birds/ratite_family_stage.py","tools/birds/ratite_family_profiles.json","tools/birds/ratite_family_source.py","tools/birds/ratite_motion_probe.gd","tools/birds/crane_wading_stage.py","tools/birds/crane_wading_profile.json","tools/birds/eider_family_stage.py","tools/birds/eider_family_source.py","tools/birds/eider_family_check.py","tools/birds/eider_family_profiles.json","tools/birds/penguin_family_stage.py","tools/birds/penguin_family_source.py","tools/birds/penguin_family_check.py","tools/birds/penguin_family_profiles.json","tools/birds/penguin_motion_probe.gd","tools/birds/peafowl_family_stage.py","tools/birds/peafowl_family_source.py","tools/birds/peafowl_family_check.py","tools/birds/peafowl_family_profiles.json","tools/birds/peafowl_motion_probe.gd","tools/birds/tern_seabird_stage.py","tools/birds/tern_seabird_source.py","tools/birds/tern_seabird_check.py","tools/birds/tern_seabird_profiles.json","tools/birds/psittacine_family_stage.py","tools/birds/psittacine_family_source.py","tools/birds/psittacine_family_profiles.json","tools/birds/hummingbird_family_stage.py","tools/birds/hummingbird_family_source.py","tools/birds/hummingbird_family_profiles.json","tools/birds/hummingbird_motion_probe.gd","tools/beasts/evidence/arctic_fox_independent_source_observation.json","tools/beasts/cervid_source.py","tools/beasts/evidence/moose_independent_cervid_observation.json","tools/beasts/ref/moose_side.png","tools/beasts/ref/moose_side.receipt.json","tools/beasts/ref/moose_front_rear.png","tools/beasts/ref/moose_front_rear.receipt.json",
 "tools/birds/waterfowl_family_stage.py","tools/birds/waterfowl_source_profiles.json","tools/birds/waterfowl_retry_policy.json","tools/birds/requirements.txt","tools/birds/build_birds.py","tools/birds/native_avian.py","tools/birds/native_proof.gd",
 "tools/beasts/ref/duck_side.png","tools/beasts/ref/goose_side.png",
 "tools/beasts/ref/guineafowl_side.png","tools/beasts/ref/pheasant_side.png",
 "tools/fish/crustacean_family_stage.py","tools/fish/crustacean_family_generator.py","tools/fish/crustacean_family_profiles.json","tools/fish/crustacean_family_motion_probe.gd",
 "tools/fish/sirenian_family_stage.py","tools/fish/sirenian_family.py","tools/fish/sirenian_family_profiles.json","tools/fish/sirenian_motion_probe.gd",
 "tools/fish/cephalopod_family_stage.py","tools/fish/cephalopod_family_generator.py","tools/fish/cephalopod_motion_probe.gd",
 "tools/fish/narwhal_stage.py","tools/fish/narwhal_source.py","tools/fish/narwhal_profile.json",
 "tools/fish/elongate_family_profiles.json","tools/fish/elongate_family_stage.py","tools/fish/elongate_family_generator.py","tools/fish/elongate_family_check.py","tools/fish/sperm_whale_profile.json","tools/fish/sperm_whale_motion_probe.gd","tools/fish/sperm_whale_stage.py","tools/fish/sperm_whale_source.py","tools/fish/benthic_soft_family_profiles.json","tools/fish/benthic_soft_family_generator.py","tools/fish/benthic_soft_family_stage.py","tools/fish/benthic_soft_family_check.py","tools/fish/benthic_soft_motion_probe.gd","tools/fish/pinniped_family_profiles.json","tools/fish/pinniped_motion_probe.gd","tools/fish/upright_marine_family_check.py","tools/fish/upright_marine_family_stage.py","tools/fish/upright_marine_family_profiles.json","tools/fish/upright_marine_motion_probe.gd","tools/fish/upright_marine_family_generator.py","tools/fish/pinniped_family_stage.py","tools/fish/pinniped_family.py","tools/fish/walrus_family_stage.py","tools/fish/walrus_family.py","tools/fish/walrus_family_profile.json","tools/fish/sea_otter_family_stage.py","tools/fish/sea_otter_family.py","tools/fish/sea_otter_family_profile.json","tools/fish/sea_otter_motion_probe.gd","tools/fish/otariid_family_stage.py","tools/fish/otariid_family.py","tools/fish/otariid_family_profile.json","tools/fish/green_turtle_family_stage.py","tools/fish/green_turtle_family.py","tools/fish/green_turtle_profile.json","tools/fish/green_turtle_motion_probe.gd","tools/fish/references/green_turtle_reference.png","tools/fish/references/green_turtle_reference_receipt.json","tools/fish/references/green_turtle_ventral_reference.png","tools/fish/references/green_turtle_ventral_reference_receipt.json","tools/fish/references/sea_lion_aligned_swim_side_dorsal.png","tools/fish/references/sea_lion_aligned_swim_side_dorsal_receipt.json","tools/fish/references/sea_lion_reference.png","tools/fish/references/sea_lion_reference_receipt.json","tools/fish/references/sea_snake_neutral_straight_side_dorsal.png","tools/fish/references/sea_snake_neutral_straight_side_dorsal_receipt.json",
 "tools/fish/whale_shark_stage.py","tools/fish/whale_shark_profile.py","tools/fish/baleen_family_stage.py","tools/fish/baleen_family.py","tools/fish/baleen_family_profiles.json",
 "tools/fish/flat_ray_family.py","tools/fish/flat_ray_family_profiles.json","tools/fish/bivalve_family_stage.py","tools/fish/bivalve_family_generator.py","tools/fish/bivalve_family_profiles.json","tools/fish/fusiform_stage.py","tools/fish/fusiform_generator.py","tools/fish/freshwater_family_stage.py","tools/fish/freshwater_family_profiles.py",
 "tools/birds/galliform_turkey.py","tools/birds/turkey_native_mesh.py","tools/birds/turkey_motion_observation.json",
 "tools/birds/turkey_native_motion.gd","tools/birds/turkey_contact_repair.py","tools/fish/flat_ray_stage.py","tools/fish/flat_ray_generator.py",
 "tools/fish/flat_ray_motion_probe.gd","tools/fish/fish_gltf.py","tools/fish/swim_motion.py",
 "tools/fish/marine_native_stage.py","tools/fish/cetacean_generator.py","tools/fish/cetacean_motion_probe.gd",
 "tools/fish/bivalve_generator.py","tools/fish/bivalve_motion_probe.gd","tools/fish/orca_profile.py",
 "tools/birds/pelican_family_stage.py","tools/birds/pelican_family_source.py","tools/birds/pelican_family_profile.json","tools/birds/pelican_motion_probe.gd",
 "tools/birds/evidence/source_archive/pelican_replacement_dorsal.png","tools/birds/evidence/source_archive/pelican_replacement_dorsal.receipt.json",
 "tools/fish/marine_iguana_family_stage.py","tools/fish/marine_iguana_family.py","tools/fish/marine_iguana_profile.json","tools/fish/marine_iguana_motion_probe.gd",
 "tools/fish/float_tentacle_family_stage.py","tools/fish/float_tentacle_family.py","tools/fish/float_tentacle_profile.json","tools/fish/float_tentacle_motion_probe.gd",
 "tools/fish/aperture_carrier_family_stage.py","tools/fish/aperture_carrier_family.py","tools/fish/aperture_carrier_profile.json","tools/fish/aperture_carrier_motion_probe.gd",
 "tools/fish/coiled_shell_cephalopod_family_stage.py","tools/fish/coiled_shell_cephalopod_family.py","tools/fish/coiled_shell_cephalopod_profile.json","tools/fish/coiled_shell_cephalopod_motion_probe.gd",
 "tools/fish/decapod_cephalopod_family_stage.py","tools/fish/decapod_cephalopod_family.py","tools/fish/decapod_cephalopod_profiles.json","tools/fish/decapod_cephalopod_motion_probe.gd","tools/fish/references/squid_giant_front_ventral_supplement.png","tools/fish/references/squid_giant_front_ventral_supplement_receipt.json","tools/fish/source_archive/cuttlefish_front_ventral_supplement.png","tools/fish/source_archive/cuttlefish_front_ventral_supplement.receipt.json",
 "tools/fish/giant_clam_stage.py","tools/fish/giant_clam_generator.py","tools/fish/giant_clam_motion_probe.gd",
 "tools/fish/evidence/source_archive/giant_clam_closed_lip.png","tools/fish/evidence/source_archive/giant_clam_closed_lip_observation.json","tools/fish/evidence/source_archive/giant_clam_rear_hinge.png","tools/fish/evidence/source_archive/giant_clam_rear_hinge_observation.json",
 "data/life.json","data/knowledge.json","data/sea_cards.json","data/explore.json","data/story.json")}
def git(*args):
    return subprocess.check_output(["git","-C",str(ROOT),*args],text=True,timeout=30).strip()
def external(p):
    p=p.resolve()
    if p.is_relative_to(ROOT.resolve()):raise ValueError("external lane workspace required")
    return p
def dump(path,obj):
    with path.open("x",encoding="utf-8") as f:json.dump(obj,f,ensure_ascii=False,sort_keys=True,separators=(",",":"))
def relevant(before,after):
    if not SHA.fullmatch(before or "") or not SHA.fullmatch(after or ""):return False
    if after!=git("rev-parse","HEAD"):raise ValueError("source diff must match exact checked-out main head")
    files=git("diff","--name-only",before,after,"--","godot-games/sea-ledger").splitlines()
    return any(SOURCE_CHANGE.fullmatch(p) or p in RECIPE_CHANGES for p in files)
def reverified_external_jobs(queue,out,commit):
    """Reverify only the existing trusted workflow output before enqueue.
    No anonymous raw, arbitrary job path, or persistent local authority.
    """
    if queue is None:return [],[]
    import vibe_github_source_intake as ingress
    expected=Path(os.environ.get("RUNNER_TEMP","/invalid"))/"vibe-inbox-intake"/"external_queue.json"
    if (os.environ.get("GITHUB_ACTIONS")!="true" or os.environ.get("GITHUB_JOB")!="native_source" or os.environ.get("GITHUB_REPOSITORY_ID")!=str(ingress.REPO_ID)
        or os.environ.get("GITHUB_REF")!=ingress.REF or not os.environ.get("GH_TOKEN") or queue.is_symlink() or queue.resolve()!=expected.resolve()):
        return [],[{"status":"HOLD","reason":"TRUSTED_INBOX_WORKFLOW_CONTEXT_REQUIRED"}]
    try:
        d=native.read_json(queue)
        if d.get("schema")!=batch.QUEUE_SCHEMA or len(d.get("jobs",[]))>batch.MAX_JOBS:raise ValueError("invalid exact inbox queue")
        if not d["jobs"]:return [],[]
        inventory=ingress.inventory();verified=[];results=[];seen=set()
        for j in d["jobs"]:
            try:
                raw=Path(j["job"]);old=raw.resolve()
                if raw.is_symlink() or not old.is_relative_to(queue.parent.resolve()) or old.name!="candidate_job.json":raise ValueError("invalid external candidate job path")
                job=native.read_json(old)
                if job.get("species") not in {"wildduck","duck"} or job.get("candidate_only") is not True or job.get("production_activation") is not False or job.get("visual_approval") is not False:raise ValueError("invalid candidate-only scope")
                receipt=native.read_json(native.within(old.parent,"provisional_intake.json"))
                path=ingress.PFX+receipt["canonical_path"];_,source=ingress.exact_current(ROOT,GAME,commit,path)
                if source["source_sha256"]!=job["reference_sha256"]:raise ValueError("current exact source changed")
                k=ingress.source_key(source);names=sorted(n for n in inventory if n.startswith("vibe-native-inbox-"+k+"-"))
                if not 0<len(names)<=8:raise ValueError("verified durable intake absent or ambiguous")
                matched=False
                for name in names:
                    rec=ingress.fetch_record(inventory[name],name)
                    # Remote actor/run/commit/owner-original revalidated, then
                    # transport calls validate_handoff on exact restored bytes.
                    result=ingress.restored_record(GAME,out/"verified_inbox",rec,name,ingress.run_api,ingress.commit_api)
                    if result.get("queue_mode")!="EXTERNAL_CANDIDATE_JOB" or result.get("job_sha256")!=native.digest(old):continue
                    new=native.within(out/"verified_inbox",result["job"])
                    if native.digest(new)!=result["job_sha256"]:raise ValueError("restored external job changed")
                    identity=(job["species"],job["reference_sha256"])
                    if identity not in seen:
                        seen.add(identity);verified.append({"job":new.relative_to(out).as_posix()})
                    results.append({"species":job["species"],"status":"VERIFIED_AUTHENTICATED_INBOX_ATTEMPT_ONLY"});matched=True;break
                if not matched:raise ValueError("trusted origin or current authoritative receipt changed")
            except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError) as e:results.append({"status":"HOLD","reason":"INBOX_REVERIFY: "+str(e)[:180]})
        return verified,results
    except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError) as e:
        return [],[{"status":"HOLD","reason":"INBOX_REVERIFY: "+str(e)[:180]}]
def discover_land_sources(commit,run,jobs):
    """Read-only committed source detection, including sparse checkouts.
    No producer authorization from a filename, and no existing asset remake.
    """
    prefix="godot-games/sea-ledger/tools/beasts/references/"
    listed=git("ls-tree","-r","--name-only",commit,"--",prefix).splitlines()
    paths=set(listed);rows=[]
    life=native.read_json(GAME/"data/life.json").get("species",{})
    knowledge={n["id"] for n in native.read_json(GAME/"data/knowledge.json").get("nodes",[])
               if n.get("disc")=="zoology" and isinstance(n.get("id"),str)}
    for path in sorted(paths):
        m=re.fullmatch(re.escape(prefix)+r"([a-z][a-z0-9_]{0,79})_reference\.png",path)
        if not m:continue
        sp=m.group(1);row={"family":"beasts","species":sp,"source":path.removeprefix(prefix),"status":"HOLD"}
        if len(rows)>=256:
            rows.append({"family":"beasts","status":"DEFERRED","reason":"BOUNDED_FOLDER_SCAN"});break
        try:
            existing=["assets/beasts/"+sp+".glb","assets/animals/"+sp+".glb","assets/animals/zoo_"+sp+"_original.glb"]
            if not batch.land_independent_review(sp) and any(git("ls-tree",commit,"--","godot-games/sea-ledger/"+x) for x in existing):
                row.update(status="SKIP_EXISTING_RUNTIME",reason="EXACT_RUNTIME_ASSET_EXISTS");rows.append(row);continue
            sidecars=[path[:-4]+suffix for suffix in (".receipt.json","_receipt.json") if path[:-4]+suffix in paths]
            if batch.land_custom_receipt(sp):
                exact="godot-games/sea-ledger/"+batch.land_receipt_path(sp)
                if exact!=path+".receipt.json":raise ValueError("trusted land custom receipt suffix mismatch")
                if exact in paths:sidecars.append(exact)
            if len(sidecars)!=1:raise ValueError("EXACT_LAND_SOURCE_RECEIPT_REQUIRED")
            receipt=sidecars[0];blob=git("rev-parse",commit+":"+path);rb=git("rev-parse",commit+":"+receipt)
            n=int(git("cat-file","-s",blob));rn=int(git("cat-file","-s",rb))
            if not SHA.fullmatch(blob) or not 0<n<=32*1024*1024 or not 0<rn<=65536:raise ValueError("LAND_SOURCE_BYTE_CAP")
            data=json.loads(git("show",commit+":"+receipt))
            prepared_job=None
            if batch.land_custom_receipt(sp):
                # Only explicit installed adapter knows this schema/path and
                # actual canonical traffic slot. Verify exact current origin,
                # committed bytes and existing scripts before queueing anything.
                src=ROOT/path;rc=ROOT/receipt
                if not src.is_file() or not rc.is_file() or src.is_symlink() or rc.is_symlink():raise ValueError("EXACT_LAND_PROFILE_SOURCE_NOT_MATERIALIZED")
                prepared_job=batch.land_source_job(sp,src,rc,commit)
                source_sha=prepared_job["reference_sha256"];card=None
                slot={"life_species":None,"card_id":None,"traffic_species":sp}
                if not HEX.fullmatch(source_sha):raise ValueError("LAND_SOURCE_DIGEST")
            else:
                if (data.get("schema")!="sea-ledger-beast-reference-intake-v1" or data.get("platform")!="godot"
                    or data.get("species")!=sp or data.get("reference")!=row["source"] or data.get("reference_git_blob")!=blob
                    or data.get("bytes")!=n or not HEX.fullmatch(data.get("reference_sha256",""))
                    or data.get("reference_review")!="SOURCE_AVAILABLE_HOLD" or data.get("status")!="SOURCE_ONLY_HOLD"
                    or data.get("layout",{}).get("kind") not in ("quadruped_side_front_rear","quadruped_side_front_dorsal")
                    or data.get("reference_origin") not in ("generated_original","user_original","CC0","generated_original_composite")
                    or any(data.get(k) is not False for k in ("visual_approval","production_activation"))):
                    raise ValueError("LAND_SOURCE_RECEIPT_IDENTITY_HOLD")
                mapping=data.get("canonical_mapping") or {};card=mapping.get("card_id") or data.get("target_asset_key")
                if batch.LAND_SPECIALISTS.get(sp)==("beasts","llama_camelid_stage") and data.get("canonical_knowledge_card")==batch.land_asset_key(sp):card=data["canonical_knowledge_card"]
                if card==sp and card not in knowledge:card=None
                if mapping.get("runtime_key") not in (None,sp):raise ValueError("LAND_RUNTIME_MAPPING_MISMATCH")
                if card is not None and (not isinstance(card,str) or card not in knowledge or not (card==sp or card=="zoo_"+sp or card.endswith("_"+sp))):
                    raise ValueError("LAND_CARD_MAPPING_MISMATCH")
                if card is None and "zoo_"+sp in knowledge:card="zoo_"+sp
                if sp not in life and not card:raise ValueError("LAND_CANONICAL_SLOT_NOT_PROVEN")
                # Explicitly not a source-approved construction. Verify committed
                # image bytes before any future family hook may enqueue.
                raw=subprocess.check_output(["git","-C",str(ROOT),"cat-file","blob",blob],timeout=30)
                if len(raw)!=n or hashlib.sha256(raw).hexdigest()!=data["reference_sha256"]:raise ValueError("LAND_SOURCE_BYTES_MISMATCH")
                source_sha=data["reference_sha256"];slot={"life_species":sp if sp in life else None,"card_id":card}
            registered=batch.registered_review_state(sp,source_sha,commit)
            if registered:row.update(registered);rows.append(row);continue
            row.update(status="HOLD",reason="TRUSTED_LAND_MAKER_NOT_CONNECTED",source_sha256=source_sha,
                       source_receipt_git_blob=rb,canonical_land_slot=slot)
            if sp in batch.FAMILY_BEASTS:
                if len(jobs)>=batch.MAX_JOBS:row.update(status="DEFERRED",reason="BOUNDED_QUEUE_CAP")
                else:
                    src=ROOT/path;rc=ROOT/receipt
                    if not src.is_file() or not rc.is_file() or src.is_symlink() or rc.is_symlink():raise ValueError("EXACT_LAND_PROFILE_SOURCE_NOT_MATERIALIZED")
                    job=prepared_job or batch.land_source_job(sp,src,rc,commit)
                    name="beasts_"+sp+".json";dump(run/name,job);jobs.append({"job":name})
                    row.update(status="QUEUED_ATTEMPT_ONLY",reason="EXACT_TRUSTED_LAND_PROFILE",reference_receipt_sha256=job["reference_receipt_sha256"])
        except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as e:
            row.update(status="HOLD",reason=str(e)[:220])
        rows.append(row)
    return rows

def plan(out,external_queue=None):
    out=external(out);out.mkdir(parents=True,exist_ok=False)
    commit=git("rev-parse","HEAD")
    external_jobs,external_scan=reverified_external_jobs(external_queue,out,commit)
    # Token is used only for trusted metadata/reverification, not canonical
    # planner, native batch, local producer or artifact generation.
    os.environ.pop("GH_TOKEN",None);os.environ.pop("GITHUB_TOKEN",None)
    q,jobs,scan=batch.discover_reference_jobs(out,commit)
    seen={(native.read_json(out/j["job"])["species"],native.read_json(out/j["job"])["reference_sha256"]) for j in jobs}
    for j in external_jobs:
        item=native.read_json(out/j["job"]);k=(item["species"],item["reference_sha256"])
        if k not in seen and len(jobs)<batch.MAX_JOBS:jobs.append(j);seen.add(k)
    scan.extend(external_scan)
    # Exact owner-requested inactive bald-eagle revision, no generic existing-asset override.
    from birds import raptor_review_revision
    raptor_review_revision.queue(batch,native,commit,out,jobs,scan)
    scan.extend(discover_land_sources(commit,out,jobs))
    # First live registered viewer: preserve exact existing model and classify
    # any source/recipe/registry drift as an explicit revision hold, never
    # silently skip changed input or enqueue an overwrite.
    from fish import vibe_dolphin_registered_identity as registered
    state=registered.registered_state(GAME,ROOT,commit)
    jobs=[j for j in jobs if native.read_json(out/j["job"]).get("species")!="dolphin"]
    scan=[x for x in scan if x.get("species") not in ("dolphin","dolphin_ventral")]
    scan.append(state)
    if state.get("status")=="SKIP_REGISTERED_EXACT":
        scan.append({"family":"fish","species":"dolphin_ventral","source":"dolphin_ventral_reference.png","status":"SKIP_LINKED_REGISTERED_SUPPLEMENT","reason":"EXACT_LINKED_SOURCE_ALREADY_REGISTERED"})
    rows=[]
    for job in jobs:
        path=out/job["job"];data=native.read_json(path)
        try:
            _,identity=batch.job_key(data,path,commit)
            # The lane uses an exact official engine fetched only after an
            # unmatched source/recipe is known. Normalize the planning key to
            # that expected runner; actual execution must reproduce this key.
            if "target_43_sha256" in identity:identity["target_43_sha256"]=TARGET43
            if "dependencies" in identity:identity["dependencies"]=PLANNED_DEPS
            key=batch.h(batch.encoded(identity))
            rows.append({"key":key,"job":job["job"],"species":data["species"],"source_sha256":data["reference_sha256"],
                         "terminal_name":"vibe-native-v2-"+key+".json","durable_cap_bytes":durable_cap(data["species"]),"recipe_family":identity.get("recipe_family"),
                         **({"review_revision":raptor_review_revision.REVISION} if data.get("species")==raptor_review_revision.SPECIES and data.get("review_revision")==raptor_review_revision.REVISION else {})})
        except (ValueError,OSError,KeyError,subprocess.SubprocessError) as e:
            scan.append({"species":data.get("species"),"status":"HOLD","reason":"SPECIALIST_IDENTITY_REFUSED: "+str(e)[:220]})
    from birds import cormorant_review_registration as cormorant
    from birds import wildduck_closed_registration as wildduck
    doc={"schema":"sea-ledger-vibe-source-plan-v1","source_commit":commit,"rows":rows,"discovery":scan,
         "cormorant_motion_revision_ready":cormorant.readiness(ROOT,GAME,commit),
         "wildduck_closed_revision_ready":wildduck.readiness(ROOT,GAME,commit)}
    dump(out/"plan.json",doc)
    # Bound source-lane diagnostics in the existing job logs. No new check.
    holds=[{"species":x.get("species"),"reason":str(x.get("reason",""))[:180]} for x in scan if x.get("status")=="HOLD" and x.get("species") in batch.FAMILY_BIRDS|batch.FAMILY_FISH|batch.FAMILY_BEASTS]
    print("Vibe trusted family discovery holds: "+json.dumps(holds[:32],ensure_ascii=False),file=sys.stderr)
    return doc
def plan_read(path):
    d=native.read_json(path)
    if d.get("schema")!="sea-ledger-vibe-source-plan-v1" or d.get("source_commit")!=git("rev-parse","HEAD") or len(d.get("rows",[]))>batch.MAX_JOBS:
        raise ValueError("invalid source plan or checked-out source changed")
    for row in d["rows"]:
        if not HEX.fullmatch(row["key"]) or row["terminal_name"]!="vibe-native-v2-"+row["key"]+".json" or row.get("durable_cap_bytes")!=durable_cap(row["species"]):
            raise ValueError("invalid exact terminal name")
    return d
def terminal_valid(row,p):
    try:
        if p.is_symlink() or not p.is_file() or not 0<p.stat().st_size<=16384:return False
        d=native.read_json(p)
        return (d.get("schema")==SCHEMA and d.get("key")==row["key"] and d.get("source_sha256")==row["source_sha256"]
            and d.get("species")==row["species"] and d.get("status") in ("REVIEW_HOLD","HOLD")
            and (row.get("review_revision") is None or d.get("review_revision")==row["review_revision"])
            and (d.get("review_revision") is None or (d.get("species")=="bald_eagle" and d.get("review_revision")=="bald_eagle_soaring_v1"))
            and d.get("production_activation") is False and d.get("visual_approval") is False
            and HEX.fullmatch(d.get("job_receipt_sha256","")) is not None
            and (d["status"]=="HOLD" or bool(d.get("candidate_sha256s")))
            and manifest_valid(d)
            and all(HEX.fullmatch(x) for x in d.get("candidate_sha256s",[])))
    except (ValueError,OSError,TypeError,KeyError):return False
def manifest_valid(d):
    files=d.get("artifacts",[])
    if not isinstance(files,list) or len(files)>20:return False
    names=set();total=0;hashes=set()
    for f in files:
        if not isinstance(f,dict):return False
        name=f.get("name","");m=BLOB.fullmatch(name)
        if not m or m.group(1)!=f.get("sha256") or name in names:return False
        n=f.get("bytes")
        if type(n)!=int or not 0<n<=MAX_BLOB:return False
        names.add(name);hashes.add(f["sha256"]);total+=n
    return total<=MAX_JOB_BYTES and set(d.get("candidate_sha256s",[]))<=hashes and d.get("job_receipt_sha256") in hashes

def matches_remote(item,record):
    return (item.get("state")=="uploaded" and item.get("size")==record["bytes"]
        and item.get("digest")=="sha256:"+record["sha256"])

def collect_blob(out,path,expected,kind,rel):
    if path.is_symlink() or not path.is_file() or native.digest(path)!=expected:raise ValueError("candidate bytes changed")
    ext=path.suffix.lower()
    if ext not in (".glb",".json",".log",".png",".jpg") or not 0<path.stat().st_size<=MAX_BLOB:raise ValueError("candidate byte/type cap")
    if ext==".jpg":
        with path.open("rb") as f:
            if f.read(2)!=b"\xff\xd8":raise ValueError("invalid exact source JPEG proof")
    name="vibe-native-blob-"+expected+ext
    dest=out/name
    if not dest.exists():shutil.copyfile(path,dest)
    if native.digest(dest)!=expected:raise ValueError("artifact digest mismatch")
    return {"name":name,"sha256":expected,"bytes":dest.stat().st_size,"kind":kind,"source_artifact":rel}

def _gh(*args):
    # OAuth token provided by the workflow step only; never serialize it.
    return subprocess.check_output(["gh",*args],timeout=45)

INBOX_TERMINAL=re.compile(r"^vibe-native-inbox-[0-9a-f]{64}-([0-9a-f]{64})\.json$")
SHARD_TAG=re.compile(r"^sea-ledger-concepts-vibe-([0-9]{6})$")
RELEASE_ASSET_SOFT_CAP=900  # GitHub hard limit 1000, reserve concurrent/non-native headroom

def _repo(repo):
    if not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+",repo) or repo!=os.environ.get("GITHUB_REPOSITORY"):
        raise ValueError("expected current repository only")

def _retained_name(name):
    return any(p.fullmatch(name) for p in (TERMINAL,CATEGORY_TERMINAL,ROLE_TEXTURE_TERMINAL,COMPACT_UV_TERMINAL,INTERIOR_TERMINAL,INTERIOR_SCENE_BLOB,VISUAL_TERMINAL,BLOB,EXPERIENCE_BACKFILL,MOTION_TERMINAL,INBOX_TERMINAL))

def _shard_number(tag):
    m=SHARD_TAG.fullmatch(tag)
    return int(m.group(1)) if m else 0

def _shard_tag(n):
    if not 1<=n<=999999:raise ValueError("native release shard namespace exhausted")
    return TAG+"-vibe-"+f"{n:06d}"

def _validate_shard(item,tag):
    if (_shard_number(tag)<=0 or not isinstance(item,dict) or item.get("tag_name")!=tag
        or type(item.get("id")) is not int or item["id"]<=0
        or item.get("draft") is not False or item.get("prerelease") is not True):
        raise ValueError("invalid exact native release shard metadata")
    return item["id"]

def _direct_shard(repo,tag,*,allow_missing=False,attempts=3):
    """Exact tag read; a bounded retry of confirmed 404 after creation is safe."""
    _repo(repo)
    if not SHARD_TAG.fullmatch(tag) or not 1<=attempts<=4:raise ValueError("invalid native shard tag lookup")
    for i in range(attempts):
        r=subprocess.run(["gh","api","repos/"+repo+"/releases/tags/"+tag],capture_output=True,timeout=45)
        if r.returncode==0:return _validate_shard(json.loads(r.stdout),tag)
        code=re.search(r"\(HTTP (\d{3})\)\s*$",r.stderr.decode(errors="replace").strip())
        try:body=json.loads(r.stdout)
        except (ValueError,TypeError):body={}
        if not (code.group(1)=="404" if code else isinstance(body,dict) and str(body.get("status"))=="404"):
            raise ValueError("exact native release tag lookup failed")
        if i+1<attempts:time.sleep(i+1)
    if allow_missing:return None
    raise ValueError("native release shard creation not verified by exact tag")

def _release_snapshot(repo,*,required_shards=None):
    """Read complete old and new shards, including exact successor during list lag."""
    _repo(repo)
    primary=json.loads(_gh("api","repos/"+repo+"/releases/tags/"+TAG))
    if primary.get("tag_name")!=TAG or type(primary.get("id")) is not int or primary["id"]<=0:raise ValueError("primary release identity mismatch")
    releases={TAG:primary["id"]}
    def add(tag,rid):
        if tag in releases:
            if releases[tag]!=rid:raise ValueError("native release shard id conflict")
        elif rid in releases.values():raise ValueError("ambiguous native release shard")
        else:releases[tag]=rid
    raw=_gh("api","--paginate","repos/"+repo+"/releases?per_page=100","--jq",'.[] | select(.tag_name | startswith("sea-ledger-concepts-vibe-")) | {tag_name,id,draft,prerelease}').decode()
    for line in raw.splitlines():
        item=json.loads(line);tag=item.get("tag_name","")
        if not SHARD_TAG.fullmatch(tag):continue
        if tag in releases:raise ValueError("ambiguous native release shard listing")
        add(tag,_validate_shard(item,tag))
    for tag,expected in (required_shards or {}).items():
        if _direct_shard(repo,tag)!=expected:raise ValueError("required native release shard id changed")
        add(tag,expected)
    highest=max(_shard_number(t) for t in releases)
    if highest-(len(releases)-1)>4:raise ValueError("native release listing gap exceeds bounded recovery")
    for n in range(1,highest+1):
        tag=_shard_tag(n)
        if tag not in releases:add(tag,_direct_shard(repo,tag))
    assets={};counts={}
    def read_assets(tag,rid):
        raw=_gh("api","--paginate","repos/"+repo+"/releases/"+str(rid)+"/assets?per_page=100","--jq",".[] | {name,id,size,digest,state,uploader}").decode()
        items=[json.loads(line) for line in raw.splitlines()]
        if len({x.get("id") for x in items})!=len(items) or len({x.get("name") for x in items})!=len(items):raise ValueError("ambiguous release asset page")
        counts[tag]=len(items)
        for item in items:
            name=item.get("name","")
            if _retained_name(name):
                if name in assets:raise ValueError("ambiguous immutable receipt inventory")
                assets[name]=item
    for tag,rid in sorted(releases.items()):read_assets(tag,rid)
    # A full shard's exact successor may already contain terminals before the
    # paginated listing sees it. Recover it before planning any new bake.
    for _ in range(4):
        tag=max(counts,key=_shard_number)
        if counts[tag]<RELEASE_ASSET_SOFT_CAP or _shard_number(tag)==999999:break
        successor=_shard_tag(_shard_number(tag)+1)
        rid=_direct_shard(repo,successor,allow_missing=True)
        if rid is None:break
        add(successor,rid);read_assets(successor,rid)
    else:raise ValueError("native release successor recovery exceeds bounded limit")
    return assets,counts

def release_inventory(repo):
    return _release_snapshot(repo)[0]

def _upload_matches(item,path):
    return item.get("state")=="uploaded" and item.get("size")==path.stat().st_size and item.get("digest")=="sha256:"+native.digest(path)

def _release_upload(repo,paths):
    """Rollover only the existing native durable upload transport. Never
    clobber, delete, move or rewrite a primary/shard receipt or proof."""
    _repo(repo);pending={}
    for raw in paths:
        p=Path(raw)
        if not _retained_name(p.name) or p.is_symlink() or not p.is_file():raise ValueError("unsupported native release asset")
        content=BLOB.fullmatch(p.name) or INTERIOR_SCENE_BLOB.fullmatch(p.name) or INBOX_TERMINAL.fullmatch(p.name)
        if content and content.group(1)!=native.digest(p):raise ValueError("immutable native blob filename mismatch")
        if p.name in pending:raise ValueError("duplicate local native upload name")
        pending[p.name]=p
    result=[];required_shards={}
    # Existing source/visual/category callers retain their artifact-first
    # publication and terminal validation. A failed partial upload leaves no
    # false terminal and all exact successfully uploaded blobs reusable.
    while pending:
        assets,counts=_release_snapshot(repo,required_shards=required_shards)
        for name,p in list(pending.items()):
            if name in assets:
                if not _upload_matches(assets[name],p):raise ValueError("immutable native release name conflict")
                del pending[name]
        if not pending:break
        tag=max(counts,key=lambda t:int(SHARD_TAG.fullmatch(t).group(1)) if SHARD_TAG.fullmatch(t) else 0)
        if counts[tag]>=RELEASE_ASSET_SOFT_CAP:
            n=_shard_number(tag)+1;next_tag=_shard_tag(n)
            create_error=None
            try:
                _gh("release","create",next_tag,"--repo",repo,"--target",git("rev-parse","HEAD"),"--title","Sea Ledger Vibe durable shard "+str(n),"--notes","Immutable content-addressed native Vibe review proofs and receipts; not a game release.","--prerelease","--latest=false")
            except subprocess.CalledProcessError as exc:create_error=exc
            # Verify exact published tag directly even if listing lags.
            # One create only; never pick an alternate tag on auth failure.
            try:rid=_direct_shard(repo,next_tag,attempts=4)
            except (ValueError,subprocess.SubprocessError):
                if create_error is not None:raise create_error
                raise
            if next_tag in required_shards and required_shards[next_tag]!=rid:raise ValueError("native release shard identity changed")
            required_shards[next_tag]=rid
            continue
        selected=list(pending.values())[:RELEASE_ASSET_SOFT_CAP-counts[tag]]
        try:
            result.append(_gh("release","upload",tag,*map(str,selected),"--repo",repo))
        except subprocess.CalledProcessError:
            # Exact partial progress is retained, but unrelated errors stop
            # here. Capacity races alone may roll to the next shard.
            observed,latest=_release_snapshot(repo,required_shards=required_shards)
            if any(p.name in observed and not _upload_matches(observed[p.name],p) for p in selected):raise ValueError("immutable native release name conflict")
            if not all(p.name in observed for p in selected) and latest.get(tag,0)<RELEASE_ASSET_SOFT_CAP:raise
        checked,latest=_release_snapshot(repo,required_shards=required_shards)
        for p in selected:
            if p.name in checked:
                if not _upload_matches(checked[p.name],p):raise ValueError("immutable native release upload not verified")
                del pending[p.name]
        # If GitHub said success but returned no assets, this is not progress.
        if all(p.name in pending for p in selected):
            if latest.get(tag,0)>=RELEASE_ASSET_SOFT_CAP:continue
            raise ValueError("native release upload made no verified progress")
    return b"".join(result)

def gh(*args):
    # Narrow compatibility transport for every existing native/category/
    # visual publisher; all other gh calls retain the exact previous behavior.
    if len(args)>=6 and args[:3]==("release","upload",TAG) and args[-2]=="--repo":
        return _release_upload(args[-1],args[3:-2])
    return _gh(*args)
def lobster_teacher_bundle(stage,report):
    """Exact existing stage outcome only; no user-provided measurements."""
    from fish import vibe_correction_memory_live as memory
    if (report.get("recipe_family")!="clawed_crustacean" or report.get("status")!="REVIEW_HOLD"
        or report.get("production_activation") is not False or report.get("visual_approval") is not False):
        raise ValueError("untrusted correction teacher scope")
    source=batch.resolved_file(stage,report["original_reference_copy"])
    manifest=batch.resolved_file(stage,report["stage_manifest"])
    if native.digest(manifest)!=report["stage_manifest_sha256"]:raise ValueError("teacher stage manifest changed")
    m=native.read_json(manifest);paths={rel:sha for rel,sha in batch.candidate_records(stage,report)}
    base=manifest.parent;lods={}
    for row in m["rows"]:
        lod=row["lod"];files={}
        for label,field in (("before","baseline"),("after","selected"),("receipt","repair_receipt")):
            p=native.within(base,row[field]);rel=p.relative_to(stage).as_posix()
            if native.digest(p)!=paths.get(rel):raise ValueError("teacher artifact not in exact verified candidate list")
            files[label]=p
        lods[lod]=files
    return {"source":source,"controller":GAME/"tools/fish/crustacean_auto_repair.py","recipe":GAME/"tools/fish/crustacean_generator.py",
        "observation":GAME/"tools/fish/crustacean_auto_repair_observation.json","lods":lods,"live_receipts":True}

def learn_completed_lobster(stage,report,store):
    """Actual current source loop contributes a content-addressed HOLD teacher."""
    from fish import vibe_correction_memory_live as memory
    bundle=lobster_teacher_bundle(stage,report)
    teacher=memory.learn("lobster",bundle,store,repo=ROOT)
    # Current exact source already had its one repair attempt. Make the same
    # authoritative selection path explicitly reject a duplicate, rather than
    # misreport learning as another successful production attempt.
    check=memory.select_and_claim("lobster",bundle,store,source=bundle["source"],baseline_glb=bundle["lods"]["pc"]["before"],
        family=teacher["family"],species=teacher["species"],lod="pc",measure_current=None,repo=ROOT)
    if check.get("reason")!="KNOWN_SOURCE_REPAIR_ALREADY_ATTEMPTED":raise ValueError("current source memory dedup failed")
    return Path(store)/teacher["record"],check

def verify_remote_experience(record,raw,artifact):
    """Compact recovery is not recipe authority: full artifacts still required
    by select_and_claim before a different calibrated source may use it."""
    from fish import vibe_correction_memory_live as memory
    doc=json.loads(raw);hashes={a["sha256"] for a in record["artifacts"]}
    if (artifact.get("kind")!="correction_experience" or artifact["sha256"]!=memory.sha(raw)
        or doc.get("schema")!=memory.SCHEMA or doc.get("family")!="clawed_crustacean" or doc.get("species")!="lobster"
        or doc.get("source_sha256")!=record["source_sha256"] or doc.get("status")!="MEASURED_REPAIR_HYPOTHESIS_REVIEW_HOLD"
        or doc.get("requires_new_source_measurement") is not True or doc.get("max_attempts_per_identity")!=1
        or any(doc.get(k) is not False for k in ("visual_approval","production_activation","game_accepted","native_render_verified"))
        or sorted(doc.get("lods",{}))!=["mobile","pc"]):raise ValueError("invalid compact correction experience")
    for lod in doc["lods"].values():
        if any(lod.get(k) not in hashes for k in ("baseline_sha256","candidate_sha256","receipt_sha256")):raise ValueError("teacher proof artifacts absent")
    return doc

def recover_or_backfill_lobster(record,terminal,receipt_dir,repo,assets):
    """Retain proof from the first completed exact job if it preceded this
    retention hook; never rewrite its terminal or rerun its maker."""
    from fish import vibe_correction_memory_live as memory
    if record.get("species")!="lobster" or record.get("status")!="REVIEW_HOLD":return None
    key=record["key"];prefix="vibe-correction-experience-"+key+"-"
    names=sorted(n for n in assets if n.startswith(prefix))
    def validate(raw,name):
        env=json.loads(raw);digest=memory.sha(raw)
        if (name!=prefix+digest+".json" or env.get("schema")!="sea-ledger-vibe-correction-backfill-v1"
            or env.get("terminal_name")!=terminal.name or env.get("terminal_sha256")!=native.digest(terminal)):
            raise ValueError("immutable experience backfill identity mismatch")
        body=memory.enc(env["teacher"]);art={"kind":"correction_experience","sha256":memory.sha(body)}
        doc=verify_remote_experience(record,body,art)
        return {"record":name,"family":doc["family"],"status":doc["status"],"fresh_claim":False}
    if names:
        if len(names)!=1:raise ValueError("ambiguous immutable experience backfill")
        name=names[0];a=assets[name]
        if a.get("state")!="uploaded" or not 0<a["size"]<=16384:raise ValueError("invalid backfill size/state")
        raw=gh("api","--header","Accept: application/octet-stream","repos/"+repo+"/releases/assets/"+str(a["id"]))
        if len(raw)!=a["size"] or a["digest"]!="sha256:"+memory.sha(raw):raise ValueError("backfill remote digest mismatch")
        return validate(raw,name)
    # Only already validated terminal IDs may reconstruct the exact prior stage;
    # bounded source and proof bytes, no arbitrary download or generated replay.
    import tempfile
    with tempfile.TemporaryDirectory(prefix="vibe-correction-backfill-",dir=receipt_dir) as tmp:
        base=Path(tmp);stage=base/"stage";stage.mkdir();total=0;receipt=None
        for f in record["artifacts"]:
            if f.get("kind")=="correction_experience":continue
            name=f["name"];a=assets[name]
            rel=Path(f["source_artifact"])
            if rel.is_absolute() or ".." in rel.parts or not rel.parts:raise ValueError("unsafe teacher artifact path")
            if not matches_remote(a,f) or total+f["bytes"]>durable_cap("lobster"):raise ValueError("teacher proof cap/digest")
            data=gh("api","--header","Accept: application/octet-stream","repos/"+repo+"/releases/assets/"+str(a["id"]))
            if len(data)!=f["bytes"] or memory.sha(data)!=f["sha256"]:raise ValueError("teacher artifact download mismatch")
            dest=stage/rel;dest.parent.mkdir(parents=True,exist_ok=True)
            if dest.exists():raise ValueError("ambiguous teacher artifact path")
            dest.write_bytes(data);total+=len(data)
            if f.get("kind")=="job_receipt":receipt=dest
        if receipt is None or native.digest(receipt)!=record["job_receipt_sha256"]:raise ValueError("teacher producer receipt absent")
        report=native.read_json(receipt)
        if report.get("source_commit")!=record["source_commit"] or report.get("reference_sha256")!=record["source_sha256"]:raise ValueError("teacher original source identity mismatch")
        source=GAME/"tools/fish/references/lobster_reference.png"
        rel=Path(report["original_reference_copy"])
        if rel.is_absolute() or ".." in rel.parts or native.digest(source)!=record["source_sha256"]:raise ValueError("teacher canonical source changed")
        dest=stage/rel;dest.parent.mkdir(parents=True,exist_ok=True)
        if not dest.exists():shutil.copyfile(source,dest)
        if native.digest(dest)!=record["source_sha256"]:raise ValueError("teacher source copy mismatch")
        teacher,_=learn_completed_lobster(stage,report,base/"memory")
        env={"schema":"sea-ledger-vibe-correction-backfill-v1","terminal_name":terminal.name,
            "terminal_sha256":native.digest(terminal),"teacher":native.read_json(teacher)}
        raw=memory.enc(env);name=prefix+memory.sha(raw)+".json"
        if len(raw)>16384:raise ValueError("backfill envelope too large")
        result=validate(raw,name);path=base/name;path.write_bytes(raw)
        gh("release","upload",TAG,str(path),"--repo",repo)
        remote=release_inventory(repo).get(name,{})
        if remote.get("state")!="uploaded" or remote.get("size")!=len(raw) or remote.get("digest")!="sha256:"+memory.sha(raw):raise ValueError("backfill durable upload not verified")
        return result

def fetch(plan_path,receipt_dir,repo):
    d=plan_read(plan_path);receipt_dir=external(receipt_dir);receipt_dir.mkdir(exist_ok=False)
    assets=release_inventory(repo);learned=[]
    for row in d["rows"]:
        name=row["terminal_name"];item=assets.get(name)
        if not item:continue
        try:
            if item.get("state")!="uploaded" or not 0<int(item["size"])<=16384:raise ValueError("invalid remote size/state")
            raw=gh("api","--header","Accept: application/octet-stream","repos/"+repo+"/releases/assets/"+str(item["id"]))
            if len(raw)!=item["size"] or item.get("digest")!="sha256:"+hashlib.sha256(raw).hexdigest():raise ValueError("remote hash mismatch")
            p=receipt_dir/name;p.write_bytes(raw)
            if not terminal_valid(row,p):raise ValueError("remote terminal identity mismatch")
            manifest=native.read_json(p)
            if any(not matches_remote(assets.get(f["name"],{}),f) for f in manifest["artifacts"]):
                raise ValueError("candidate missing or remote digest mismatch")
            for artifact in manifest["artifacts"]:
                if artifact.get("kind")!="correction_experience":continue
                remote=assets[artifact["name"]]
                if artifact["bytes"]>16384:raise ValueError("experience record exceeds cap")
                data=gh("api","--header","Accept: application/octet-stream","repos/"+repo+"/releases/assets/"+str(remote["id"]))
                if len(data)!=artifact["bytes"]:raise ValueError("experience record size mismatch")
                verified=verify_remote_experience(manifest,data,artifact)
                name="vibe-correction-experience-"+artifact["sha256"]+".json"
                dest=receipt_dir/name
                if dest.exists() and dest.read_bytes()!=data:raise ValueError("immutable experience collision")
                if not dest.exists():dest.write_bytes(data)
                learned.append({"record":name,"family":verified["family"],"status":verified["status"],"fresh_claim":False})
            if row["species"]=="lobster" and not any(f.get("kind")=="correction_experience" for f in manifest["artifacts"]):
                try:
                    recovered=recover_or_backfill_lobster(manifest,p,receipt_dir,repo,assets)
                    if recovered:learned.append(recovered)
                except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError) as e:
                    learned.append({"species":"lobster","status":"HOLD","reason":str(e)[:180],"fresh_claim":False})
        except (ValueError,OSError,subprocess.SubprocessError):
            (receipt_dir/(name+".invalid")).write_text("existing immutable receipt could not be verified; no duplicate execution")
    return {"remote_candidates":sum((receipt_dir/r["terminal_name"]).is_file() and not (receipt_dir/(r["terminal_name"]+".invalid")).exists() for r in d["rows"]),"recovered_correction_experience":learned}
def restore(plan_path,receipts,out,repo):
    """Materialize verified previous candidate bytes only in an external
    workspace. This is a proof handoff, never a runtime asset copy."""
    d=plan_read(plan_path);out=external(out);out.mkdir(exist_ok=False)
    assets=release_inventory(repo);total=0;restored=[]
    for row in d["rows"]:
        p=receipts/row["terminal_name"]
        if not p.exists():continue
        if (receipts/(row["terminal_name"]+".invalid")).exists() or not terminal_valid(row,p):raise ValueError("invalid exact receipt")
        record=native.read_json(p)
        for f in record["artifacts"]:
            name=f["name"];dest=out/name
            if dest.exists():continue
            item=assets.get(name,{})
            if not matches_remote(item,f) or total+f["bytes"]>MAX_RUN_BYTES:raise ValueError("proof restoration cap or remote digest mismatch")
            raw=gh("api","--header","Accept: application/octet-stream","repos/"+repo+"/releases/assets/"+str(item["id"]))
            if len(raw)!=f["bytes"] or hashlib.sha256(raw).hexdigest()!=f["sha256"]:raise ValueError("candidate download mismatch")
            with dest.open("xb") as h:h.write(raw)
            total+=f["bytes"];restored.append(name)
    return {"restored":restored,"bytes":total,"production_activation":False}
def select(plan_path,receipts,out):
    d=plan_read(plan_path);out=external(out);rows=[];decisions=[];reserved=0
    # Explicit current owner priority for new measured repair specialists;
    # existing exact persisted candidates skip before consuming budget.
    ordered=sorted(enumerate(d["rows"]),key=lambda x:(0 if x[1]["species"] in ("lobster","manta") else 1,x[0]))
    for _,row in ordered:
        p=receipts/row["terminal_name"]
        if (receipts/(row["terminal_name"]+".invalid")).exists() or (p.exists() and not terminal_valid(row,p)):
            decisions.append({"key":row["key"],"species":row["species"],"status":"HOLD_INVALID_TERMINAL"});continue
        if p.exists():
            # One exact retained llama HOLD diagnostic. The verified terminal is
            # already present; no new download, recipe identity or retry.
            if (row["species"]=="llama"
                and row["key"]=="8f4ec43a6c855254468c842bd2f38b242b29fd4cd5e774dcc78d0d3980da6217"):
                try:
                    held=native.read_json(p)
                    if (native.digest(p)=="60a91e8b043d974b5a8894b6d39a3f060a000fed6cc1039625ee6110972f072e"
                        and held.get("status")=="HOLD"
                        and held.get("job_receipt_sha256")=="39945dccaeabdd73a3aa6defa3f38bb25d4b6bc8611eac416b1f31a9ca030862"):
                        raw=str(held.get("reason",""))[:500]
                        # Only known owned producer codes or a whitelisted
                        # exception class; never expose paths, raw stderr or secrets.
                        known={
                            "exact independent llama source/ear attachment stage refused; no repeat":"LLAMA_STAGE_REFUSED_GENERIC_NO_RETRY",
                            "exact observed baseline bytes changed; no repeat":"LLAMA_BASELINE_BYTES_CHANGED",
                            "actual sampled deforming ear root separation remains":"LLAMA_EAR_ATTACHMENT_REFUSED",
                            "exact llama baseline maker refused":"LLAMA_BASELINE_MAKER_REFUSED",
                        }
                        cls=re.match(r"^(ValueError|RuntimeError|FileNotFoundError|ModuleNotFoundError|ImportError|KeyError|TypeError|AssertionError|OSError|TimeoutError|AttributeError)(?=[: ]|$)",raw)
                        code=known.get(raw,"RETAINED_EXCEPTION_"+cls.group(1) if cls else "RETAINED_REASON_NOT_CLASSIFIED")
                        print("Vibe retained exact llama HOLD diagnostic: "+json.dumps({"species":"llama","key":row["key"],"reason_code":code,"underlying_child_log_retained":False,"retry":False}),file=sys.stderr)
                except (ValueError,OSError,TypeError,KeyError):
                    # The existing terminal decision remains fail-closed.
                    pass
            decisions.append({"key":row["key"],"species":row["species"],"status":"SKIP_PERSISTED_EXACT_HOLD"});continue
        cap=row["durable_cap_bytes"]
        if reserved+cap>MAX_RUN_BYTES:
            decisions.append({"key":row["key"],"species":row["species"],"status":"DEFERRED_DURABLE_CAP","reason":"exact candidate storage reservation; next existing recovery after prior receipt","reserved_bytes":reserved,"required_bytes":cap});continue
        reserved+=cap
        rows.append({"job":str((plan_path.parent/row["job"]).resolve())})
        decisions.append({"key":row["key"],"species":row["species"],"status":"PENDING","reserved_bytes":cap,"recipe_family":row.get("recipe_family")})
    dump(out,{"schema":batch.QUEUE_SCHEMA,"jobs":rows})
    print("Vibe source queue decisions: "+json.dumps([{"species":x["species"],"status":x["status"]} for x in decisions],ensure_ascii=False),file=sys.stderr)
    return {"pending":len(rows),"decisions":decisions,"reserved_bytes":reserved}
def adoption_decision(report):
    """Callable fail-closed gate for existing candidate publisher; no auto-positive
    path until a real independent source/visual/native/render verifier exists."""
    blockers=[]
    if report.get("status")!="READY_FOR_NATIVE_VISUAL_REVIEW":blockers.append("COMMON_PRODUCER_HOLD")
    if report.get("source_semantics_verified") is not True:blockers.append("EXACT_SOURCE_SEMANTICS_NOT_VERIFIED")
    if report.get("native_render_verified") is not True:blockers.append("ACTUAL_NATIVE_RENDER_NOT_VERIFIED")
    if report.get("visual_approval") is not True:blockers.append("VISUAL_QUALITY_NOT_VERIFIED")
    if ((report.get("native_contact_repair") or {}).get("native_43_motion_proof") or report.get("native_43_motion_proof",{})).get("status")!="NATIVE43_TECHNICAL_MOTION_PASS":blockers.append("NATIVE43_MOTION_NOT_FULLY_VERIFIED")
    # No existing calibrated bird/ray positive visual publisher contract:
    # never turn supplied booleans into permission to copy an asset.
    blockers.append("INDEPENDENT_VERIFIED_BIRD_RAY_PROMOTION_CONTRACT_NOT_INSTALLED")
    return {"status":"HOLD","reasons":blockers,"production_activation":False,"visual_approval":False}
def finish(plan_path,batch_path,history,out):
    d=plan_read(plan_path);doc=native.read_json(batch_path);history=external(history);out=external(out);out.mkdir(exist_ok=False)
    rows={r["key"]:r for r in d["rows"]};made=[];quarantined=[];run_bytes=0
    for event in doc.get("results",[]):
        row=rows.get(event.get("key"))
        if not row or event.get("event")!="completed":continue
        report={}
        try:
            stage,report=batch.event_receipt(history,event)
            if (report.get("source_commit")!=d["source_commit"] or report.get("reference_sha256")!=row["source_sha256"]
                or report.get("production_activation") is not False or report.get("visual_approval") is not False):
                raise ValueError("native batch result source or activation mismatch")
        except (ValueError,OSError,TypeError,KeyError) as e:
            # Invalid/incomplete identity is never a terminal or uploadable
            # model, but it must not discard neighboring exact completed jobs.
            quarantined.append({"species":row["species"],"key":row["key"],"status":"HOLD_RESULT_IDENTITY","reason":str(e)[:220],"producer_reason":str(report.get("reason",""))[:220]})
            continue
        status=report.get("status")
        output_hashes=[]
        if status in ("REVIEW_HOLD","READY_FOR_NATIVE_VISUAL_REVIEW"):
            if not batch.reusable_artifacts(stage,report):continue
            output_hashes=[x["sha256"] for x in report.get("outputs",[]) if x.get("candidate")]
            output_hashes.extend(x["sha256"] for x in (report.get("native_contact_repair") or {}).get("outputs",[]))
            if not output_hashes:continue
            status="REVIEW_HOLD"
        elif status=="HOLD" and report.get("retry_same_identity") is False:
            if "timeout" in str(report.get("reason","")).lower():continue
        else:continue
        # Persist exact verified job receipt plus candidate/proof records, never
        # an unlisted generated file or imported cache. Native renders must be
        # explicitly present in the producer's verified candidate records.
        paths=[(str(Path(event["job_receipt"]).name),event["job_receipt_sha256"],"job_receipt")]
        if status=="REVIEW_HOLD":
            paths.extend((rel,sha,"candidate_or_proof") for rel,sha in batch.candidate_records(stage,report))
        artifacts={};job_bytes=0
        for rel,expected,kind in paths:
            path=batch.resolved_file(stage,rel)
            name="vibe-native-blob-"+expected+path.suffix.lower()
            if name in artifacts:continue
            size=path.stat().st_size
            if job_bytes+size>row["durable_cap_bytes"] or run_bytes+size>MAX_RUN_BYTES:raise ValueError("durable native candidate byte cap")
            f=collect_blob(out,path,expected,kind,rel);artifacts[name]=f
            job_bytes+=size;run_bytes+=size
        learning=None
        if status=="REVIEW_HOLD" and row["species"]=="lobster":
            try:
                teacher,decision=learn_completed_lobster(stage,report,out/"correction_memory")
                size=teacher.stat().st_size
                if job_bytes+size>row["durable_cap_bytes"] or run_bytes+size>MAX_RUN_BYTES or size>16384:raise ValueError("correction memory durable cap")
                f=collect_blob(out,teacher,native.digest(teacher),"correction_experience",teacher.name)
                artifacts[f["name"]]=f;run_bytes+=size;job_bytes+=size
                learning={"record":teacher.name,"same_source_selection":decision,"fresh_claim":False}
            except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError) as e:
                learning={"status":"HOLD","reason":str(e)[:180],"fresh_claim":False}
        record={"schema":SCHEMA,"key":row["key"],"source_sha256":row["source_sha256"],"species":row["species"],
                "source_commit":d["source_commit"],"status":status,"job_receipt_sha256":event["job_receipt_sha256"],
                "candidate_sha256s":output_hashes,"artifacts":list(artifacts.values()),"reason":str(report.get("reason",""))[:500],"adoption":adoption_decision(report),
                **({"review_revision":row["review_revision"]} if row.get("review_revision") else {}),
                "production_activation":False,"visual_approval":False}
        if learning is not None:record["correction_experience"]=learning
        p=out/row["terminal_name"];dump(p,record)
        if not terminal_valid(row,p):raise ValueError("terminal schema failed")
        made.append(p.name)
    return {"terminal_receipts":made,"quarantined":quarantined,"production_activation":False}
def upload(out,repo):
    assets=release_inventory(repo);uploaded=[]
    for p in sorted(out.glob("vibe-native-v2-*.json")):
        d=native.read_json(p);row={"key":d["key"],"source_sha256":d["source_sha256"],"species":d["species"]}
        if p.name!="vibe-native-v2-"+row["key"]+".json" or not terminal_valid(row,p):raise ValueError("unsafe terminal upload")
        # Artifact-first publication. A partial failure never publishes a
        # terminal marker; retry can reuse already-uploaded exact blobs.
        pending_blobs=[]
        for f in d["artifacts"]:
            blob=out/f["name"]
            if blob.is_symlink() or not blob.is_file() or blob.stat().st_size!=f["bytes"] or native.digest(blob)!=f["sha256"]:
                raise ValueError("local candidate digest mismatch")
            prior=assets.get(f["name"])
            if prior:
                if not matches_remote(prior,f):raise ValueError("immutable candidate name conflict")
                continue
            pending_blobs.append(blob)
        if pending_blobs:
            gh("release","upload",TAG,*map(str,pending_blobs),"--repo",repo)
            assets=release_inventory(repo)
            if any(not matches_remote(assets.get(f["name"],{}),f) for f in d["artifacts"]):raise ValueError("candidate upload not verified")
            uploaded.extend(x.name for x in pending_blobs)
        before=assets.get(p.name)
        if before:
            if before.get("digest")!="sha256:"+native.digest(p) or before.get("size")!=p.stat().st_size or before.get("state")!="uploaded":raise ValueError("immutable receipt name conflict")
            continue
        gh("release","upload",TAG,str(p),"--repo",repo)
        uploaded.append(p.name)
        assets=release_inventory(repo)
    if uploaded:
        checked=release_inventory(repo)
        for name in uploaded:
            item=checked.get(name,{})
            if item.get("state")!="uploaded" or item.get("size")!=(out/name).stat().st_size or item.get("digest")!="sha256:"+native.digest(out/name):
                raise ValueError("immutable terminal upload not verified")
    return {"uploaded":uploaded}
def main():
    p=argparse.ArgumentParser(description=__doc__);sub=p.add_subparsers(dest="mode",required=True)
    r=sub.add_parser("relevant");r.add_argument("--before");r.add_argument("--after");r.add_argument("--scheduled",action="store_true")
    r=sub.add_parser("plan");r.add_argument("--out",type=Path,required=True);r.add_argument("--external-queue",type=Path)
    r=sub.add_parser("fetch");r.add_argument("--plan",type=Path,required=True);r.add_argument("--receipts",type=Path,required=True);r.add_argument("--repo",required=True)
    r=sub.add_parser("restore");r.add_argument("--plan",type=Path,required=True);r.add_argument("--receipts",type=Path,required=True);r.add_argument("--out",type=Path,required=True);r.add_argument("--repo",required=True)
    r=sub.add_parser("select");r.add_argument("--plan",type=Path,required=True);r.add_argument("--receipts",type=Path,required=True);r.add_argument("--out",type=Path,required=True)
    r=sub.add_parser("finish");r.add_argument("--plan",type=Path,required=True);r.add_argument("--batch",type=Path,required=True);r.add_argument("--history",type=Path,required=True);r.add_argument("--out",type=Path,required=True)
    r=sub.add_parser("upload");r.add_argument("--out",type=Path,required=True);r.add_argument("--repo",required=True)
    a=p.parse_args()
    if a.mode=="relevant":result={"relevant":a.scheduled or relevant(a.before,a.after)}
    elif a.mode=="plan":result=plan(a.out,a.external_queue)
    elif a.mode=="fetch":result=fetch(a.plan,a.receipts,a.repo)
    elif a.mode=="restore":result=restore(a.plan,a.receipts,a.out,a.repo)
    elif a.mode=="select":result=select(a.plan,a.receipts,a.out)
    elif a.mode=="finish":result=finish(a.plan,a.batch,a.history,a.out)
    else:result=upload(a.out,a.repo)
    print(json.dumps(result,ensure_ascii=False,sort_keys=True))
if __name__=="__main__":main()
