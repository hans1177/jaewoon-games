# Captain wearables: Roblox Studio import candidates

18 FBX files stored with lossless gzip. Expand each .fbx.gz before Studio import. Render mesh and cloth skinning plus matched UV inner/outer cage topology from the official [Roblox cage reference](https://github.com/Roblox/creator-docs/blob/main/content/en-us/avatar/layered-accessories/project-files.md) (template FBX SHA-256 607b9f630555e89ee0403623b397cf5ab0f4089244253c6481f9bd7d6ecd260f). Cages are conformed to the game's source pose and have not been validated for dynamic fit. Blender re-import: 18/18 with UVs, skin groups and matched cage topology. Studio import, fit and generated Accessory/WrapLayer, moderation, IDs, and actual game use are not yet verified. Nothing in this pack alters legacy equip keys or uploads anything.

Rebuild with MARE_ROBLOX_CAGE_FBX pointing to the extracted official FBX: blender -b --python-exit-code 1 -P convert.py. The existing sibling fit.py, east-six and national-v2 original files are used.
