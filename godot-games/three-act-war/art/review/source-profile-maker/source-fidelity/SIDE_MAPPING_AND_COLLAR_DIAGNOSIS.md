# Fixed head-map sensitivity and neckline occlusion
Actual source a664ea43…, V10 cbc9b5…, neutral candidate 504d159c… from shield.profile.json. No new art, mesh files or runtime change.

Run `side_mapping_sensitivity.py` with the same pinned source/profile and exact `--v10`, `--neutral` inputs plus a new `--receipt`. It compares fixed recipe mappings, without calibration optimization:
- body lower armor x=750+333Z
- original V10 head UV x=756+1.18*333Z
- neutral head UV x=768+333Z

Actual original V10 on its own head mapping nose/mouth/chin row rightmost delta -7/-3/-33px. Neutral candidate on its own head mapping -1/+1/-21px. These are not physical calibrated cameras or semantic feature tracking. Neutral source head trace at jaw rows85–102 matches to within 0–4px on its own mapping, then abruptly falls short ~22px at row103 because the lower jaw ends and neck begins. Front-center x325 actual triangle ray shows head closest until y100 (depth27.17 source px); chest outer ring begins occluding at101 (39.48 vs head26.35), reaches 46.87 vs head3.7 at108. Source traced head extends to108; source central gold V lip at around134.

One bounded, **failed** closed-cap V cut is reproducibly tested in `collar_v_cut_trial.py` with pinned source/profile/neutral + a new receipt. It uses measured approximate source front gold lip at x offsets 0,7,14,20,25,30,35 px and y134,122,116,113,111,107,101. Existing outer ring profile radii and rear/other mesh arrays retained, 66 vertices moved (max33px=.099m), triangle area ratio .556–4.341, rest-normal cosine .230. Actual front rays reveal chin through104, but the old **solid cap** still slopes back and occludes neck from105. No actual model export, no render, no registration or approval; no candidate promoted.

A source-driven hollow collar/neck-seat is the unresolved topology problem. Existing V10 collar source is a solid ringpart with both caps, no outer-inner wall thickness measurement. Exact actual underlying head/spine cross-section bounds are useful for a future clearance envelope, but neither the source visible gold edge in profile nor the solid geometry proves a hidden radial thickness. Do not fake a simple chin extrusion or collar cavity. HOLD remains. No full face, hidden surfaces, material, animated fit or commercial quality claim.
