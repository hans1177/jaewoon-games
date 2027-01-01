# TripoSR face generation — CPU review adapter

Purpose: generate an **independent** watertight 3D head mesh from a source front view rather than merely projecting colors onto a generic scalp. This is a manual review stage, not game registration, rigging, approved face quality, or a replacement for existing humanoid motion. The single-view model infers hidden shape; it does not verify the source side/back. Original raw artwork remains immutable and local. No external inference API is called.

Upstream model/code: [TripoSR](https://github.com/VAST-AI-Research/TripoSR/tree/107cefdc244c39106fa830359024f6a2f1c78871), MIT; source code commit `107cefdc244c39106fa830359024f6a2f1c78871`. [Weights](https://huggingface.co/stabilityai/TripoSR/tree/5b521936b01fbe1890f6f9baed0254ab6351c04a), MIT, 1,677,246,742 bytes; exact LFS SHA-256 is pinned in adapter. DINO config only (no separate weights): `facebook/dino-vitb16` revision `f205d5d8e640a89a2b8ef0369670dfc37cc07fc2`, `config.json` stored as `dino_config.json`. Prepare the upstream directory from the pinned archive, with `tsr/` intact; no upstream binaries or weights are stored in this repository. Preserve upstream license notices. This adapter checks all upstream Python files and three model/config hashes, then operates offline with tensor-only load. It uses a local scikit-image CPU marching-cubes adapter to avoid a CUDA/torchmcubes build. Input must be a whole, neutral gray source crop. Clipped/ambiguous background sources are held.

Tested environment: Python 3.12, PyTorch 2.6.0+cpu, NumPy 2.3.5, SciPy 1.17.0, Pillow 13.0.0, scikit-image 0.26.0, trimesh 4.0.5, transformers 4.35.2, huggingface-hub 0.36.2, OmegaConf 2.3.0, einops 0.7.0, imageio 2.39.0. The scoped exporter compatibility patch handles NumPy 2.x `ptp` removal. Use an isolated environment; do not modify global dependencies.

Example (from this directory):

```sh
python reconstruct_face.py --source /local/shield_face_neutral_reference.png \
  --source-sha 92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd \
  --crop 0 0 724 724 --upstream /local/TripoSR --weights /local/weights \
  --out /local/shield_face_review --resolution 128 --threads 5
```

`--resolution 256` increases mesh resolution. Identical source/crop/model/code/resolution and verified output/input hashes skip regeneration. A different candidate needs a new output directory. Shape is stored in model coordinates; Blender glTF orientation must be corrected for review or retargeting. No asset approval or API credentials are requested by this tool.

Actual result: independent 128 crop from the approved raw reference produced 17,713 vertices / 35,422 triangles, watertight, exact GLB SHA `cffd3e9c8909f88fc617066e71ee3c6420fade09583b32541d723da8c79bba47`, 24.49s CPU in final portable call. Earlier independent replay verified byte-identical output. 256 exploratory run (same pinned model, cached latent) 73,655 vertices / 147,298 triangles, watertight. Soft-light actual render had real hair locks and clearer silhouette but still visible face texture artifacts; original source texture projected only on evidenced frontal vertices in a separate review trial. **Not commercial quality, not rigged, not game-ready.** Source-oriented atlas, face morphology, retargeting and low-poly near/far variants remain separate work.
