# Mare global material upgrade

Source-output batch: 108 upgraded models and 277 material slots. Contains fourteen directly inspectable example GLBs. The manifest lists the whole generated batch; rows without a matching file in samples/ were not uploaded here. This source package is not proof of Roblox registration or gameplay.

- Port architecture: preserve prior colors; limestone, slate, tile, brick, timber, copper and brass use separate surface recipes. Add UVs only to unwrapped architectural primitives. Existing geometry bytes remain unchanged.
- Hair: directionally different profiles for braided, coiled, straight, and wavy styles. Preserve original masks, albedo, and mesh placement; skip explicitly named skin and accessories.
- Clothing: retain the original dyes, trims and rig. Ship Malabar, Swahili Coast and New Spain captain examples with their existing separate pieces untouched. Included Joseon and Swahili resident examples use their original silhouette.

Use the repo assets/ paths in the manifest, keeping filenames when staging the GLB inputs. The two manually authored building sources without repo paths are English Stone House and Creole House. Input hashes are pinned individually. Run python upgrade.py INPUT OUTPUT, then python verify.py INPUT OUTPUT. Source generation needs Pillow and NumPy. No deployment action is performed by either script.
