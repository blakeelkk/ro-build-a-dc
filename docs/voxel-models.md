# Voxel models with Claude + Blender

Based on kel's video "How To Make INSANE VOXEL Models with AI" (youtube.com/watch?v=hgGt8KfL-jQ).
The video uses RoPilot and paid Discord prompts. Here the same loop runs on Claude Code's Blender MCP
and Roblox Studio MCP, with our own prompt and helper (`tools/blender/voxel.py`).

## One-time setup

1. Blender 5.3 → Edit → Preferences → Get Extensions → Repositories (the ▾ menu) → **+ Add Remote Repository**,
   URL `https://lab.blender.org/` (the Blender Lab repository).
2. Search **MCP**, install it and enable it. Start its server if the add-on panel has a start button
   (it listens on `localhost:9876`).
3. Ask Claude to "check the Blender connection". It should list the scene objects.

## Making a model

1. **Reference sheet.** Ask an image model (ChatGPT etc.) for one:
   > Voxel-art character reference sheet of <idea>. Front, side, back and 3/4 views on a plain white background,
   > same scale in every view, chunky cube voxels, limited flat palette of about 8 colours, no shading or outlines.
   > Make the proportions readable as a block grid about 24 voxels tall.
2. **Build.** Attach the sheet in Claude Code and send the build prompt below.
3. **Animate (optional).** "Rig it with an armature, parent the parts by vertex groups, add a 6-second looping idle."
   Building from separate part objects (head, torso, arms) makes rigging easy.
4. **Import to Roblox.** Ask Claude to "import assets/models/<Name>.fbx into Studio" (it uses the `rbx-import-asset`
   skill: Open Cloud upload → insert → fix). One-time: approve `assets\models` under Studio's
   Assistant Settings → MCP Permissions → upload directories. Each upload is a permanent asset on your account.
   What to expect (tested 2026-12-16 with a test frog, asset 96663967007376):
   - One MeshPart; the palette texture arrives on its own as `TextureID`, crisp.
   - Scale lands at 1 m = 1 stud, so scale by 1 / 0.28 ≈ 3.57 for real size.
   - It arrives unanchored and turned at a random yaw: anchor it and square it to the axes.
   - Model the front facing Blender −Y; it then faces Roblox −Z (forward).
   - It inserts as a package, so fixes made in Studio live only on that copy.

## Build prompt

> Build a voxel model in Blender from the attached reference sheet using the helper in `tools/blender/voxel.py`
> (load it with `exec(open(...).read())` in the Blender MCP execute tool; read its docstring first).
> - Model name: <Name>. Height about <24> voxels; voxel `size` <0.25>.
> - Pick a palette of at most 12 hex colours sampled from the sheet; one letter key per colour.
> - Work in one shared grid: feet at z=0, centred on x=0, y=0. Build each body part as its own object
>   (`build("<Name>_Head", g, PALETTE, size, center=False)` etc., same palette for every part) so it can be
>   rigged later. Use `box()` for the bulk, `layers()` for faces and details, `mirror_x()` for symmetry.
> - After each part, screenshot the viewport from front and side, compare with the sheet, and fix
>   proportions or colours before moving on.
> - When done, `join("<Name>", parts)` (the parts are kept) and `export_fbx()` the result to
>   `assets/models/<Name>.fbx`.
