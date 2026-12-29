#!/usr/bin/env python3
"""Reusable marine family evidence planning; never grants visual or activation approval.

A single accepted dolphin is a same-source anchor, not a cross-species threshold.
Different anatomy families request distinct views before expensive repair.
All rows use exact authenticated immutable source/terminal metadata.
"""
import math

FAMILIES = {
    "cetacean": {"species": ("dolphin", "orca"), "source_views": ("side","front","dorsal","ventral"),
        "native_views": ("side","front","dorsal","ventral","iso","motion"),
        "quality_axes": ("body_and_fin_shape","source_color_pattern","fin_root_seams","fluke_motion"),
        "family_calibration": "SINGLE_EXACT_DOLPHIN_POSITIVE_NOT_TRANSFERABLE"},
    "flat_ray": {"species": ("stingray","manta","skate"), "source_views": ("side","front","dorsal","ventral"),
        "native_views": ("side","front","dorsal","ventral","iso","motion"),
        "quality_axes": ("wing_continuity","ventral_oral_shape","tail_attachment","swim_deformation"),
        "family_calibration": "NO_INDEPENDENT_FAMILY_POSITIVE"},
    "bivalve": {"species": ("oyster",), "source_views": ("closed_dorsal","side","interior","hinge"),
        "native_views": ("dorsal","side","front","iso","motion"),
        "quality_axes": ("valve_fit","hinge_articulation","interior_material","opening_contact"),
        "family_calibration": "NO_INDEPENDENT_FAMILY_POSITIVE"},
    "clawed_crustacean": {"species": ("lobster",), "source_views": ("side","front","dorsal","ventral"),
        "native_views": ("side","front","dorsal","ventral","iso","motion"),
        "quality_axes": ("appendage_count","appendage_roots","surface_projection","joint_motion"),
        "family_calibration": "NO_INDEPENDENT_FAMILY_POSITIVE"},
}
# Only declaration aliases from exact current producer schemas; these are
# not observed/semantic approvals. Never extract a view from an arbitrary note.
DECLARED_LAYOUTS = {
    "side/top/front; tail angled in side": ("side","dorsal","front"),
    "side/top/front": ("side","dorsal","front"),
    "dorsal upper, side lower-left, front lower-right": ("dorsal","side","front"),
}


def family_of(species):
    return next((k for k,v in FAMILIES.items() if species in v["species"]), None)


def finite(x):
    return type(x) in (int,float) and math.isfinite(x)


def readiness(species, source, native_terminal=None, visual_terminal=None, job=None,
              canonical_route=False, calibrated=False, registered=False, linked_views=()):
    """Data-driven evidence/repair plan. A declared view is not observed QA.
    Existing registration evaluate() remains the only positive authority.
    """
    family = family_of(species)
    result = {"species":species,"family":family,"status":"HOLD",
              "production_activation":False,"visual_approval":False}
    if family is None:
        return {**result,"actions":["SPECIALIZED_FAMILY_PROFILE_REQUIRED"]}
    p=FAMILIES[family]
    result.update(family_calibration=p["family_calibration"], required_source_views=list(p["source_views"]),
                  required_native_views=list(p["native_views"]), required_quality_axes=list(p["quality_axes"]))
    if registered:
        return {**result,"status":"SKIP_REGISTERED_EXISTING","actions":[]}
    if (source.get("schema")!="sea-ledger-original-source-art-v1" or source.get("platform")!="godot"
        or source.get("target_asset_key")!="zoo_"+species or source.get("project_original") is not True
        or source.get("source_origin") not in ("generated_original","user_original","CC0")
        or any(source.get(x) is not False for x in ("visual_approval","production_activation"))):
        return {**result,"actions":["EXACT_ORIGINAL_SOURCE_REQUIRED"]}
    layout=source.get("layout")
    declared=set(layout) if isinstance(layout,dict) else set(DECLARED_LAYOUTS.get(layout,()))
    observed=set(source.get("observed_views",{})) if source.get("source_semantics_verified") is True else set()
    supplied=(declared|observed|set(linked_views))&set(p["source_views"])
    missing=sorted(set(p["source_views"])-supplied)
    verified=sorted(observed&set(p["source_views"]))
    result.update(source_sha256=source.get("source_sha256"),declared_views=sorted(supplied),semantic_observed_views=verified,
                  missing_source_views=missing,source_semantics_verified=source.get("source_semantics_verified") is True)
    actions=[]
    if missing:actions.append("ACQUIRE_ONLY_MISSING_SOURCE_VIEWS")
    if len(verified)!=len(p["source_views"]):actions.append("INDEPENDENT_FAMILY_SOURCE_SEMANTICS_REQUIRED")
    if native_terminal is None:
        actions.append("EXACT_NATIVE_STAGE_RESULT_REQUIRED")
    else:
        result["native_stage_status"]=native_terminal.get("status")
        if job is None:
            actions.append("EXACT_NATIVE_MOTION_RECEIPT_REQUIRED")
        else:
            proof=job.get("native_43_motion_proof") or {}
            result["native_motion_status"]=proof.get("status")
            if proof.get("status")!="NATIVE43_TECHNICAL_MOTION_PASS" or job.get("technical_motion_verified") is not True:
                actions.append("INDEPENDENT_CLEAN_NATIVE_MOTION_PROOF_REQUIRED")
    if visual_terminal is None:
        actions.append("ACTUAL_NATIVE_RENDER_RECEIPT_REQUIRED")
    else:
        captured=visual_terminal.get("native_renderer_capture") is True and visual_terminal.get("native_render_verified") is True
        rows=visual_terminal.get("artifacts",[])
        views={r.get("source_artifact") for r in rows if r.get("kind")=="native_color_frame"}
        result.update(actual_render_verified=captured, actual_render_views=sorted(views-{None}),
                      native_render_reasons=visual_terminal.get("repair_reasons",[]))
        if not captured:actions.append("ACTUAL_NATIVE_RENDER_REQUIRED")
        if set(p["native_views"])-views:
            result["missing_native_views"]=sorted(set(p["native_views"])-views)
            actions.append("CAPTURE_ONLY_MISSING_NATIVE_VIEWS")
        diagnostic={}
        for v,x in visual_terminal.get("source_projection_diagnostics",{}).items():
            if isinstance(x,dict) and finite(x.get("iou")) and finite(x.get("aspect_difference")):
                diagnostic[v]={"iou":x["iou"],"aspect_difference":x["aspect_difference"],
                               "major_components":x.get("render_major_components")}
        result["measured_projection_diagnostics"]=diagnostic
        # Preserve actual thresholds/repair reasons; never infer anatomy or
        # color quality from silhouettes, or force geometry to a bad camera.
        if visual_terminal.get("repair_reasons"):
            actions.append("RESOLVE_EXISTING_MEASURED_VISUAL_REASONS")
    if not canonical_route:actions.append("EXISTING_GAME_REGISTRATION_ROUTE_REQUIRED")
    if not calibrated:actions.append("INDEPENDENT_FAMILY_CALIBRATION_REQUIRED")
    result.update(actions=actions, status="EXACT_EVIDENCE_READY_FOR_EXISTING_GATE" if not actions else "HOLD")
    return result
