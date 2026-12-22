"""One icon per shop item, named by its Config item id, in assets/ui/icons/items. Same camera, lights, outline and size as
the menu icons (render_icons.py), so the two sets match. Racks, servers, coolers, axes and walls are the game's own models
(assets/models); generators and roof pieces have no model file, so they're built here with the faceted stud kit, roofs in
the shapes BuildingService draws. gen_diesel keeps the menu's generator icon.

Needs facet_kit.py (the faceted-stud-models skill's scripts folder) on PYTHONPATH:
  blender -b --factory-startup --python-use-system-env --python tools/ui/render_item_icons.py -- [id prefix ...]
then: py tools/ui/render_item_icons.py --sheet
"""
import math
import os
import sys
import tempfile

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import render_icons as R

OUT = os.path.join(R.OUT, "items")
MODELS = os.path.join(R.ROOT, "assets", "models")

# item id -> (model file, turn in degrees about x, y, z so its front faces the camera)
MODEL = {
    "rack_frame": ("TwigServerRack", (0, 0, 0)),
    "rack_small": ("Tier2_SmallRack", (0, 0, 0)),
    "rack_standard": ("Tier3_StandardRack", (0, 0, 0)),
    "rack_dense": ("Tier4_HighDensityRack", (0, 0, 0)),
    "rack_quantum": ("Tier5_QuantumRack", (0, 0, 0)),
    "srv_basic": ("Basic_1", (25, 0, 0)),  # tipped forward: its slot and lights are on top
    "srv_blade": ("Blade_2", (0, 0, 0)),
    "srv_gpu": ("GPU_Cluster_3", (0, 0, 0)),
    "srv_ai": ("AI_Supercomputer_4", (0, 0, 0)),
    "srv_quantum": ("Quantum_Core_5", (0, 0, 0)),
    "cool_fan": ("Cooler_BoxFan", (90, 0, 0)),  # it lies flat on a rack: stood up here to show the blades
    "cool_ac": ("Cooler_AirConditioner", (0, 0, -90)),
    "cool_immersion": ("Cooler_ImmersionTank", (0, 0, 180)),
    "cool_liquid": ("Cooler_LiquidLoop", (0, 0, -90)),
    "cool_thermo": ("Cooler_Thermonuclear", (0, 0, 180)),
    "axe_hand": ("Tool_HandAxe", (0, 30, -90)),
    "axe_steel": ("Tool_SteelAxe", (0, 30, -90)),
    "chainsaw": ("Tool_Chainsaw", (0, 50, -90)),
}
WALL_HEIGHT = {"wood": 32, "stone": 40, "industrial": 52}
for _tier, _height in WALL_HEIGHT.items():
    for _kind in ("solid", "window", "doorway", "loading"):
        MODEL[f"wall_{_tier}_{_kind}"] = (f"Wall_{_tier}_{_kind}", (0, 0, 0))
NEON = ("Glow", "Lights", "Coolant")  # meshes that are Neon in the game


def wall_slice(item):
    """The part of a tall wall that shows what it is: 16 studs round the window, or its foot (a loading door needs 20)."""
    _, tier, kind = item.split("_")
    if kind == "window":
        low = WALL_HEIGHT[tier] * 0.6 - 4
        return low, low + 16
    return 0, 20 if kind == "loading" else 16


def cut(obj, low, high):
    """Keep obj between two heights, closing the cuts in the colours beside them."""
    import bmesh

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.transform(obj.matrix_world)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    uv = bm.loops.layers.uv.active
    for z, up in ((low, -1), (high, 1)):
        geom = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, z), plane_no=(0, 0, up), clear_outer=True)["geom_cut"]
        edges = [g for g in geom if isinstance(g, bmesh.types.BMEdge)]
        colour = {v: loop[uv].uv.copy() for e in edges for f in e.link_faces for loop in f.loops for v in (loop.vert,)}
        for face in [g for g in bmesh.ops.triangle_fill(bm, edges=edges, use_beauty=True, normal=(0, 0, up))["geom"] if isinstance(g, bmesh.types.BMFace)]:
            face_uv = colour[face.verts[0]]
            for loop in face.loops:
                loop[uv].uv = face_uv
    bm.transform(obj.matrix_world.inverted())
    bm.to_mesh(obj.data)
    bm.free()


def drop_colour(obj, index, count):
    """Delete the faces painted with one colour of the model's palette (count colours, sorted by key)."""
    import bmesh

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    uv = bm.loops.layers.uv.active
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if int(f.loops[0][uv].uv.x * count) == index], context="FACES")
    bm.to_mesh(obj.data)
    bm.free()


def outline(obj, width, material):
    """The kit's black line: a copy pushed outwards and turned inside out."""
    import bmesh
    import bpy

    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.transform(obj.matrix_world)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bm.normal_update()
    moves = {}
    for v in bm.verts:  # voxels are boxes: move each corner by width along every axis it faces
        moves[v] = [width * ((max((f.normal[i] for f in v.link_faces), default=0) > 0.3) - (min((f.normal[i] for f in v.link_faces), default=0) < -0.3)) for i in range(3)]
    for v, move in moves.items():
        v.co += type(v.co)(move)
    bmesh.ops.reverse_faces(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(obj.name + "_line")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.clear()
    mesh.materials.append(material)
    for poly in mesh.polygons:
        poly.material_index = 0
    line = bpy.data.objects.new(mesh.name, mesh)
    line.visible_shadow = False
    bpy.context.scene.collection.objects.link(line)
    return line


def from_model(F, item):
    import bpy
    from mathutils import Euler, Matrix, Vector

    name, turn = MODEL[item]
    stage = F.Model(STAGE, "Icon_" + item, {}, bg="1e2235")
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(MODELS, name + ".fbx"))
    meshes = [o for o in set(bpy.data.objects) - before if o.type == "MESH"]
    bpy.context.view_layer.update()
    if item.startswith("wall_"):
        for o in meshes:
            cut(o, *wall_slice(item))
    if item == "cool_fan":
        drop_colour(meshes[0], 2, 6)  # the grille's bars hide the blades at icon size
    pts = [o.matrix_world @ v.co for o in meshes for v in o.data.vertices]
    low, high = (Vector([pick(p[i] for p in pts) for i in range(3)]) for pick in (min, max))
    size = max(high - low)
    material = next(m for k, m in stage._mats().items() if k == "line")
    lines = [outline(o, 0.06 / 4 * size, material) for o in meshes]
    spin = Matrix.Scale(4 / size, 4) @ Euler([math.radians(a) for a in turn]).to_matrix().to_4x4() @ Matrix.Translation(-(low + high) / 2)
    for o in meshes + lines:
        o.matrix_world = spin @ o.matrix_world
    for o in meshes:
        if any(word in o.name for word in NEON):
            for slot in o.material_slots:
                nodes, links = slot.material.node_tree.nodes, slot.material.node_tree.links
                shader, image = nodes["Principled BSDF"], next(n for n in nodes if n.type == "TEX_IMAGE")
                links.new(image.outputs["Color"], shader.inputs["Emission Color"])
                shader.inputs["Emission Strength"].default_value = 0.6
    stage.lo, stage.S = Vector((0, 0, -9)), 1
    stage._scene()
    return stage, meshes + lines


# ---------------------------------------------------------------- generators
def generator(F, item):
    M = F.Model(STAGE, "Icon_" + item, game_height=4, pitch=.5, outline=.06, bg="1e2235", palette=dict(
        steel="9aa3b2", dark="3b4560", panel="2b5fb8", cell="3f86e0", frame="d9dce3", hot="f2822e", tower="d9dce3", green="6cc93e", yellow="f2b22e"),
        glow=dict(glow="8dff5a"))
    if item == "gen_solar":
        M.box("base", "dark", (0, .3, .15), (2.6, 1.8, .3), bevel=.04, studs=False)
        M.path("post", "steel", [(0, .3, .2), (0, .3, 1.9)], [.4, .4], studs=False)
        with M.at((0, 0, 2.3), (-40, 0, 0)):
            M.box("frame", "frame", (0, 0, 0), (4.4, .25, 3.0), bevel=.04, studs=False)
            for i in range(3):
                for j in range(2):
                    M.box(f"cell {i} {j}", "cell" if (i + j) % 2 else "panel", ((i - 1) * 1.4, -.14, (j - .5) * 1.36), (1.26, .14, 1.22), bevel=.02, studs=False)
    elif item == "gen_gas":
        M.box("bed", "dark", (0, 0, .25), (4.2, 1.6, .5), bevel=.05, studs=False)
        for x in (-1.0, 1.0):
            M.box(f"mount {x}", "dark", (x, 0, .8), (.4, 1.2, .8), bevel=.03, studs=False)
        M.path("body", "steel", [(-1.2, 0, 1.9), (.9, 0, 1.9)], [2.0, 1.7], sides=8)
        M.path("intake", "frame", [(-1.95, 0, 1.9), (-1.15, 0, 1.9)], [2.5, 2.0], sides=8, studs=False)
        M.path("mouth", "dark", [(-2.02, 0, 1.9), (-1.9, 0, 1.9)], [2.0, 2.0], sides=8, studs=False)
        M.path("hub", "yellow", [(-2.3, 0, 1.9), (-2.0, 0, 1.9)], [.2, .8], sides=8, studs=False)
        M.path("band", "yellow", [(.1, 0, 1.9), (.4, 0, 1.9)], [2.0, 2.0], sides=8, studs=False)
        M.path("nozzle", "dark", [(.85, 0, 1.9), (1.6, 0, 1.9)], [1.6, 1.1], sides=8, studs=False)
        M.path("flame", "hot", [(1.55, 0, 1.9), (1.9, 0, 1.9), (2.7, 0, 1.9)], [.8, .9, 0], sides=6, studs=False)
    else:  # gen_nuclear
        M.box("pad", "dark", (0, 0, .15), (4.4, 2.8, .3), bevel=.05, studs=False)
        M.lathe("tower", "tower", [(1.25, .25), (.95, 1.5), (.8, 2.5), (.95, 3.5)], sides=10, at=(-.85, .2, 0))
        M.lathe("tower band", "green", [(1.0, 2.95), (1.04, 3.25)], sides=10, at=(-.85, .2, 0), studs=False)
        M.lathe("steam", "glow", [(.75, 3.45), (.75, 3.55)], sides=10, at=(-.85, .2, 0), studs=False)
        M.lathe("reactor", "green", [(.9, .25), (.9, 1.2), (.65, 1.75), (.25, 2.0)], sides=8, at=(1.15, -.2, 0))
        M.box("door", "dark", (1.15, -1.08, .65), (.5, .12, .7), bevel=.02, studs=False)
        M.box("core", "glow", (1.15, -1.1, 1.2), (.7, .12, .2), bevel=.02, studs=False)
    return M


# ---------------------------------------------------------------- roof pieces: 4 wide, low side to the front
ROOFS = ("flat", "skylight", "slope", "ridge", "outer", "inner", "gable", "eave")
ROOF_COLOUR = {  # BuildingService's WALL_COLOUR (roofs use it too), and a darker partner
    "wood": ("a8733f", "85572f"), "stone": ("8e97a4", "717b8a"), "industrial": ("de703c", "b85629")}


def roof(F, item):
    from mathutils import Vector

    _, tier, kind = item.split("_")
    main, dark = ROOF_COLOUR[tier]
    M = F.Model(STAGE, "Icon_" + item, game_height=4, pitch=.5, outline=.06, bg="1e2235",
                palette=dict(main=main, dark=dark, glass="a9dcf0", shade="3b4560"))
    H = 2.4

    def cover(tag, a, b, c, d):
        """The tier's roofing over a face: a-b its low edge, d-c its high one. Planks, slates or corrugated ribs."""
        a, b, c, d = map(Vector, (a, b, c, d))
        out = (b - a).cross(d - a).normalized() * .16
        def at(u, v):
            return a.lerp(b, u).lerp(d.lerp(c, u), v)
        def tile(name, colour, u0, u1, v0, v1):
            corners = [at(u, v) for u in (u0, u1) for v in (v0, v1)]
            M.hull(name, colour, corners + [p + out for p in corners], bevel=0, studs=tier != "industrial")
        if tier == "industrial":
            tile(f"{tag} sheet", "dark", 0, 1, 0, 1)
            out *= 2
            for i in range(5):
                tile(f"{tag} rib {i}", "main", i / 5 + .04, i / 5 + .15, 0, .97)
            return
        for r in range(4):
            columns = 1 if tier == "wood" else 3
            cuts = [0] + [(i + (.5 if r % 2 else 0)) / columns for i in range(columns + 1)] + [1]
            cuts = sorted({min(1, x) for x in cuts}) if columns > 1 else [0, 1]
            for i, (u0, u1) in enumerate(zip(cuts, cuts[1:])):
                tile(f"{tag} {r} {i}", "main" if (r + i) % 2 else "dark", u0 + .008, u1 - .008, r / 4 + .01, (r + 1) / 4 - .01)

    def wedge(name, colour, low="front", h=H, y0=-2., y1=2.):
        top = [(-2, y1, h), (2, y1, h)] if low == "front" else [(2, y0, h), (2, y1, h)]
        M.hull(name, colour, [(x, y, z) for x in (-2, 2) for y in (y0, y1) for z in (-.3, 0)] + top, bevel=0, studs=False)

    if kind == "flat":
        M.box("slab", "dark", (0, 0, -.2), (4, 4, .4), bevel=.03, studs=False)
        cover("top", (-2, -2, 0), (2, -2, 0), (2, 2, 0), (-2, 2, 0))
    elif kind == "skylight":
        for name, colour, at, size in (("front", "main", (0, -1.6, 0), (4, .8, .5)), ("back", "main", (0, 1.6, 0), (4, .8, .5)),
                                       ("left", "dark", (-1.6, 0, 0), (.8, 2.4, .5)), ("right", "dark", (1.6, 0, 0), (.8, 2.4, .5))):
            M.box(name, colour, at, size, bevel=.03)
        M.box("glass", "glass", (0, 0, .02), (2.5, 2.5, .3), bevel=0, studs=False)
        for s in (-1, 1):
            M.hull(f"shine {s}", "main" if tier != "stone" else "dark", [(x, y, z) for x in (-.06, .06) for y in (-1.2, 1.2) for z in (.1, .26)] if s > 0 else [(x, y, z) for x in (-1.2, 1.2) for y in (-.06, .06) for z in (.1, .25)], bevel=0, studs=False)
    elif kind == "slope":
        wedge("body", "dark")
        cover("front", (-2, -2, 0), (2, -2, 0), (2, 2, H), (-2, 2, H))
    elif kind == "ridge":
        M.hull("body", "dark", [(x, y, z) for x in (-2, 2) for y in (-2, 2) for z in (-.3, 0)] + [(-2, 0, 1.8), (2, 0, 1.8)], bevel=0, studs=False)
        cover("front", (-2, -2, 0), (2, -2, 0), (2, 0, 1.8), (-2, 0, 1.8))
        cover("back", (2, 2, 0), (-2, 2, 0), (-2, 0, 1.8), (2, 0, 1.8))
    elif kind == "outer":
        M.hull("body", "dark", [(x, y, z) for x in (-2, 2) for y in (-2, 2) for z in (-.3, 0)] + [(2, 2, H)], bevel=0, studs=False)
        cover("front", (-2, -2, 0), (2, -2, 0), (2, 2, H), (1.9, 1.9, H * .97))
        cover("side", (-2, 2, 0), (-2, -2, 0), (1.9, 1.9, H * .97), (2, 2, H))
    elif kind == "inner":
        wedge("body front", "dark")
        wedge("body side", "dark", low="left")
        cover("front", (-2, -2, 0), (-1.9, -1.9, .06), (2, 2, H), (-2, 2, H))
        cover("side", (-1.9, -1.9, .06), (2, -2, H), (2, 2, H), (1.9, 1.9, H * .97))
    elif kind == "gable":
        M.hull("body", "dark", [(x, y, 0) for x in (-2.2, 2.2) for y in (0, .5)] + [(0, 0, 2.6), (0, .5, 2.6)], bevel=0, studs=False)
        cover("front", (-2.2, 0, 0), (2.2, 0, 0), (.1, 0, 2.5), (-.1, 0, 2.5))
    else:  # eave: the trim, lit up along the low edge of a roof in shadow
        wedge("roof", "shade", h=1.6, y0=-1.2, y1=1.6)
        for i in range(4):
            M.box(f"trim {i}", "main" if i % 2 else "dark", (-1.65 + i * 1.1, -1.7, 0), (1.04, 1.1, .5), bevel=.04)
    return M


def ids():
    return list(MODEL) + ["gen_solar", "gen_gas", "gen_nuclear"] + [f"roof_{t}_{k}" for t in ROOF_COLOUR for k in ROOFS]


STAGE = os.path.join(tempfile.gettempdir(), "item_icons", "stage.py")  # the kit writes its working files beside this


def render(prefixes):
    import bpy
    import facet_kit as F

    os.makedirs(OUT, exist_ok=True)
    for item in ids():
        if prefixes and not item.startswith(tuple(prefixes)):
            continue
        if item in MODEL:
            M, meshes = from_model(F, item)
        else:
            M = generator(F, item) if item.startswith("gen_") else roof(F, item)
            M.build()
            M._scene()
            meshes = M.obs
        M.ground.hide_render = True
        R.shoot(meshes, os.path.join(OUT, item + ".png"))
        print("ICON", item)


if __name__ == "__main__":
    if "--sheet" in sys.argv:
        R.sheet(OUT)
    else:
        render(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
