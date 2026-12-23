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
    outer face +Y for the fan, +X for the air conditioner and liquid loop, +Z for the tank and reactor
    (`modelFace` in Config; PlotService turns that face out from the rack's back).
  - Generators (`power.py`) take the shapes and colours of their shop icons, built with `merge=True`: Diesel 258 triangles,
    Solar 538, Gas 866, Reactor 1,022. They stand 6.5 studs apart with racks in front, so keep each within 5.5 x 4 studs.
    Templates: `ServerStorage.PowerModels` (`gen_diesel` 94146512582752, `gen_solar` 109089558505834, `gen_gas` 122299374270796,
    `gen_nuclear` 74912415949361), pivot at the base, front -Z, box collision on `Body`; `Glow` is Neon and doesn't collide.
    PlotService draws a plain block for a generator without one.
  - Animals (`animals.py`) follow the owner's voxel reference and the trees' rule (simple and smooth: one flat colour
    per region, no per-voxel speckle or single-voxel trim; big rounded bodies built from 2x2x2 blocks): chunky bodies, a lighter
    muzzle and belly, black eyes and noses. Front towards -y, feet at z = 0. Built headless
    (`blender.exe -b --factory-startup --python <runner>` that loads `voxel.py` and `animals.py`, then `export_all`).
    Each moving part (LegFL/FR/BL/BR, Head, Tail, WingL/WingR, Ears, Antlers) is its own mesh, exported as its own
    MeshPart (`export_fbx(parts, path)`), so the game can animate them.
    Templates: `ServerStorage.AnimalModels`, a Body (PrimaryPart, pivot at the feet) plus its parts, each moving part
    with a `Joint` attachment (hip, neck, tail root, wing shoulder); Antlers and Ears have `Follow = "Head"`. Scaled to
    studs next to a 5-stud player; Body and Head collide, nothing queries. Asset IDs (height in studs):
    Moose 114027866576771 (12), Bear 130453895511234 (7), Deer 132040146586501 (8), Boar 128539162289402 (3.5),
    Wolf 119376551456904 (4), Owl 104235849006588 (2.2), Squirrel 73759081993088 (1.4), Fox 106077914560626 (2.6),
    Raccoon 136253557070842 (2.2), Rabbit 72504188463971 (1.8): the simplified set of 2026-12-21, swapped into the
    templates in place (same joints). (The earlier speckled set and the first single-mesh uploads are
    unused.)
    **The importer sets each MeshPart's `PivotOffset` turned 90° and off-centre**: reset it
    (`PivotOffset = CFrame.new(0, -Size.Y / 2, 0)`) or every `PivotTo` tips the model over.
  - Gallery models are often far denser (2k–60k voxels, up to 15 colours). Simplify them to our grid with about 12 colours or fewer.
  - Tree-cutting tools (`tools.py`, Hand Axe, Steel Axe, Chainsaw): one mesh each, the shaft up z and the blade or bar
    towards +y. Templates: `ServerStorage.ToolModels.<tool id>` (`axe_hand`, `axe_steel`, `chainsaw`), a MeshPart
    with a `Grip` CFrame attribute (where the hand holds it, from `GRIP` in `tools.py`); ForestService clones it as
    the Tool's Handle and falls back to a plain part axe without one. Asset IDs: Hand Axe 92433890562025, Steel Axe
    130716867918538 (both with slim one-voxel handles), Chainsaw 107776825870782 (with teeth and a front handle); all three
    are scaled to 0.7 in Studio, Grip and attachments scaled to match. Each template also has a `Hold` attribute (`Shoulder` for the axes,
    `TwoHanded` for the chainsaw; poses in `Config.ToolHolds`) and a `RightHandGrip` Attachment, plus `LeftHandGrip` on
    the chainsaw (from `GRIP` and `FRONT_GRIP` in `tools.py`, in the mesh's own frame, times 0.7): the
    server welds `RightHandGrip` to the root in the rest pose, and ToolHoldController reaches the hands to the grips and
    plays the axe swing and the chainsaw's cutting pose.
  - Warehouse walls (v0.5, `walls.py`): all 12 walls (3 tiers x 4 kinds) are voxel models, one MeshPart each, built with
    `finish(..., merge=True)`: `voxel.py`'s greedy merging joins flat same-colour faces, which cut each wall from
    7,600-15,500 triangles to 370-2,960. Voxel 0.5 studs; 24 wide, 2 deep, 64/80/104 tall; openings match
    BuildingService (window band from 60% of the height, 8 studs; doorway 4 x 7; loading 10 x 14, its door standing
    open). Templates `ServerStorage.BuildingModels.wall_<tier>_<kind>`, scaled to exactly 12 wide, pivot at the
    bottom centre of the wall body (sills and frames stand 0.5 proud in front), CollisionFidelity
    PreciseConvexDecomposition so doorways can be walked through. BuildingService draws a wall from its template and
    falls back to parts only without one. Asset IDs: wood solid 126707758098354, window 95497072460085, doorway
    93060649978494, loading 101798190374794; stone solid 135348705808489, window 76661937125276, doorway
    75168300957896, loading 94452291450106 (revision 2: shutter raised); industrial solid 93314649597610, window
    89177321562250, doorway 92154065309031, loading 134425192039754 (revision 2). A fixed model can go up as a new
    revision of the same asset (PATCH /assets/v1/assets/<id>) instead of a new asset.
  - Warehouse building details (v0.5), in `ServerStorage.BuildingModels`, each a Model with an invisible `Pivot` part
    as PrimaryPart (BuildingService places a template by it, then deletes it). Openings take their size from the
    template (`templateSize` in BuildingShapes); a missing template is drawn as plain parts instead.
    - **Our own models**, built with the faceted stud skill (clean prop finish, studs at pitch 0.5), not `voxel.py`:
      sources in `tools/blender/models/building/*.py`, GLBs in `assets/models/Building_*.glb`. One MeshPart each, scale
      1 unit = 1 stud. Pivot at the bottom centre, except the truss and beam, which hang from their top centre.
      Asset IDs: window_band 73442117170856 (a frame only: the glass is a part), doorway_frame 95619549070923,
      pillar_cap_stone 139300437581908 and pillar_cap_industrial 109829808559089 (both unused since the walls were
      restyled: pillars have no caps), truss_industrial 107773414326227,
      beam_timber 74032250620346. The importer turned each one by a random angle about the vertical axis: it was
      squared up in Studio.
    - **Wood stand** (`building/wood_stand.py`, `Building_wood_stand.glb`, 95183754214104): a studded market stall, 1,696 triangles,
      the same from both sides. Template `ServerStorage.WoodStand`, pivot at its base, no collision: ForestService puts it
      inside the invisible `WoodStand` part, which is the collider and holds the sell prompt. Without it, a plain block.
      The importer adds a Bone, an AnimationController and `InitialPoses`: delete them.
    - **Store models**: door_wood is *Rural Sliding Door* (8219872065, by bbsflare), scaled to 10 wide (the opening is
      as tall as the door), merged by material and colour from 31 parts to 3 (the original is kept at
      `ServerStorage.door_wood_original`). lamp_industrial is *Hanging Industrial Ceiling Light* (13407781492, by LeFishe22), merged into one
      union per material and colour (12 parts to 4, so a full Industrial plot stays under 1,200 parts), with its
      SurfaceLight at Brightness 1 with shadows on (so light stays inside the walls). Its glowing strip was remade on 2026-12-23 as
      a union of three plain boxes, 36 triangles instead of 10,812: the store's cost 2 ms a copy. The unmerged original is kept
      at `ServerStorage.lamp_industrial_original`. The two cube3D shutters (129982592563384, 84938476411189) are
      procedural models that only build with their scripts, so they aren't used: Stone and Industrial loading doors
      are a plain metal part.
    - **Materials** in MaterialService (in `AssistantMaterials` subfolders), made with `generate_material`:
      only RustedMetal (Industrial roofs) and CorrugatedWall (Industrial walls, tinted orange-red and teal) are used.
      Wood and Stone walls and every floor use Roblox's built-in materials instead (WoodPlanks, grey Brick, Concrete):
      the generated ones looked photoreal next to the game's style. CrackedConcrete, GrimyBrick, LogCabin,
      RubbleStone, FieldStone and ReclaimedPlanks are earlier tries, now unused. Generate materials only in Edit mode: one made
      during a playtest is lost when it stops. Each run also left three numbered alternatives
      (`CrackedConcrete1`..`3` and so on), which nothing uses.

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
