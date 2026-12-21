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

## References

Look for references in the VoxelAI Studio community gallery, https://voxelai.studio/gallery, before you build.
- **Search:** by word (`/gallery?q=oak`, `?q=computer`) or by category (`?category=nature`, `?category=scifi`).
  - Each model page shows a preview image, the voxel count and the number of colours. The 3D view needs a sign-in.
- **Coverage, checked 2026-12-18:**
  - Many trees, plants, rocks and grass.
  - No servers or racks. The nearest are retro computers, terminals and neon rooms.
- **Retro and future tech is welcome** (Dee, 2026-12-18). For servers, racks and other tech, borrow ideas where they fit: from retro computers (beige cases, CRTs, chunky keys and switches, tape reels) or from futuristic tech (holograms, neon trim, glowing panels). Give the ideas our palettes and voxel size.
- **Look only:**
  - The licence is "free to view and remix under the VoxelAI Studio Terms".
  - Take shape, outline and detail ideas from it.
  - Never download, import or upload its models or colours.
- **Keep our style:** build the model with the steps below, at voxel size 0.25, in flat colours with no outlines.
  - Trees share the palette in `tools/blender/models/trees.py`.
  - Racks keep their palette for each tier (`racks.py`).
  - Servers stay grey and black with small status lights (`servers.py`).
  - Coolers (`coolers.py`) sit on a rack: retro beige for the fan and air conditioner, dark steel and cyan Neon
    for the immersion tank and liquid loop, violet plasma and hazard bands for the Thermonuclear reactor. Roblox
    scales each one evenly to its item's `unit` size, so match those proportions.
    Templates: `ServerStorage.CoolerModels` (`cool_fan` 94102612599271, `cool_ac` 97587468265591,
    `cool_immersion` 109226900407486, `cool_liquid` 139141743746320, `cool_thermo` 123604205027082), centred, glow meshes set to Neon,
    outer face +X for side coolers and +Z for back coolers.
  - Animals (`animals.py`) follow the owner's voxel reference: chunky bodies in two or three tones of fur, a lighter
    muzzle and belly, black eyes and noses. Front towards -y, feet at z = 0. Built headless
    (`blender.exe -b --factory-startup --python <runner>` that loads `voxel.py` and `animals.py`, then `export_all`).
    Each moving part (LegFL/FR/BL/BR, Head, Tail, WingL/WingR, Ears, Antlers) is its own mesh, exported as its own
    MeshPart (`export_fbx(parts, path)`), so the game can animate them.
    Templates: `ServerStorage.AnimalModels`, a Body (PrimaryPart, pivot at the feet) plus its parts, each moving part
    with a `Joint` attachment (hip, neck, tail root, wing shoulder); Antlers and Ears have `Follow = "Head"`. Scaled to
    studs next to a 5-stud player; Body and Head collide, nothing queries. Asset IDs (height in studs):
    Moose 97094999309927 (12), Bear 76003497624196 (7), Deer 82860118680802 (8), Boar 120443818630661 (3.5),
    Wolf 124113189837933 (4), Owl 92983371885027 (2.2), Squirrel 138991019484227 (1.4), Fox 125681798673112 (2.6),
    Raccoon 100990268007288 (2.2), Rabbit 136462585717788 (1.8). (The first, single-mesh uploads of 2026-12-21 are
    unused.)
    **The importer sets each MeshPart's `PivotOffset` turned 90° and off-centre**: reset it
    (`PivotOffset = CFrame.new(0, -Size.Y / 2, 0)`) or every `PivotTo` tips the model over.
  - Gallery models are often far denser (2k–60k voxels, up to 15 colours). Simplify them to our grid with about 12 colours or fewer.

## Making a model

1. **Reference sheet.** Use the gallery references above, or ask an image model (ChatGPT etc.) for one:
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
   - Model the front facing Blender −Y; it then faces Roblox −Z (forward). Blender +X then lands on Roblox −X
     (seen 2026-12-18 with the coolers), so check a one-sided detail and turn the model half round if needed.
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
