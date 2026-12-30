# Original Godot fish production engine

Six independently authored source profiles and exact original generated multi-view references. No imported/external/Roblox geometry or animation. Source artwork AI disclosure required.
Run a bounded parallel, staging-only production pass:
```sh
python tools/fish/batch_original_fish.py --output /tmp/fish-rebuilt --jobs 6 --geometry-report
# Optional actual native motion playback:
python tools/fish/batch_original_fish.py --output /tmp/fish-motion --jobs 3 --native-godot /path/to/Godot-4.3
```
No workflow, CI, game-file overwrite or publication. Exact six CPU-generated model hashes reproduced byte-for-byte. All six use the shared `fish_gltf.py` deterministic GLB exporter and `swim_motion.py` parametric bone rotation producer (species timing, axial stiffness, 13 clips each). Clip generation is not scene displacement; optional `native_motion_report.gd` calls real AnimationPlayer.advance at 20 time steps and measures global bone displacement: 78/78 actual clip playback pass. Exact fishing model loader fixture six kinds passed. Physical device, APK, and full scene movement performance not claimed.

Reusable `head_cap.py` closed radial head dome/mouth relief and blended true frontal atlas, `multiview_infer.py` foreground-connected components, bounded visible profile/fin correction and actual geometry projected silhouettes; `mesh_repair.py` deterministic numeric repair; `body_master_check.py` optional closed-body seam-welded edge/winding/components/signed volume report. Six bodies pass, separate thin animated fins/eyes not certified printable. Tuna 53/80, mahi39/84 visible body anchors accepted, uncertain priors retained; mahi40/40 ribbon outline measured. Source panels have inconsistent aspect/fin pose, no full image-only/hidden-anatomy reconstruction claim. Existing aliases remain until their independent authentic species are ready.

Review images are actual Blender renders, including normalized legacy-comparison framing solely for audit, never used as new model input. Exact references and review reports are .gdignore, existing tools/* export exclusions. Earlier actual three-platform PCK proof excludes source references, includes runtime models; no full APK claim. 
