# Seville native rig fitting

Working artwork and local binding only. Nothing in this directory should be automatically imported or enabled for player spawning.

- The 15 original clothing pieces and original colors are preserved, with an opaque three-swatch texture set and a 12-bone garment armature matched to the 52-joint Mare rig.
- The Studio-local fixture matched all 12 garment bones (including both elbows and knees) to the true neutral Mare body. The same synthetic walk-like pose sequence made both sleeves and trousers visibly follow. It exposed a small triangular gray patch on the bent knee and a waist seam; the revised trousers removed both gray spots in the observed front bent pose.
- `SevilleSkinBinding.luau` is the capture/apply logic used in the local preview. It accepts a BasePart skeleton carrier (not just MeshPart), takes an unchanged root-relative neutral map, and applies parent-to-child. Client-side live usage is required because [Bone.Transform does not replicate](https://create.roblox.com/docs/reference/engine/classes/Bone#Transform). Do not weld weighted sleeves or trousers separately to limbs.
- Not established: authorized published asset ID, runtime hookup in the Seville spawn path, production walk animation, full camera-angle pass, other outfits or live deployment.
