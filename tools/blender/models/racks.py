"""Tier 2-5 racks. All 24 voxels tall, feet at z=0, centred on x=0,y=0, front (slot openings) facing -y.
Footprints follow the game's rack sizes: tier 2 is 12x8 like tier 1, tiers 3-4 are 12 wide x 36 deep (1x2),
tier 5 is 30x30 (2x2). Flat colours only; Roblox does the shading.
Run after loading tools/blender/voxel.py. Set ONLY = "<model name>" first to build one model; else all four.
Then export_all("C:/.../assets/models") writes one FBX per model.
MODELS maps each name to its part objects; SLOTS gives each slot's shelf-top z, slot 1 (the top) first,
for the Slot<n> attachments in the Roblox templates.
"""
SIZE = 0.25
MODELS, SLOTS = {}, {}


def line(g, a, b, c, thick=1):
    """Stepped straight line; thick > 1 stacks voxels upward so steep steps join up."""
    n = max(abs(b[i] - a[i]) for i in range(3)) or 1
    for t in range(n + 1):
        x, y, z = (round(a[i] + (b[i] - a[i]) * t / n) for i in range(3))
        for dz in range(thick):
            g[(x, y, z + dz)] = c


def fill(g, x0, y0, z0, x1, y1, z1, f):
    """Like box(), but the colour comes from f(x, y, z)."""
    for x in range(x0, x1 + 1):
        for y in range(y0, y1 + 1):
            for z in range(z0, z1 + 1):
                g[(x, y, z)] = f(x, y, z)


def perimeter(g, x0, x1, y0, y1, z0, z1, front, side):
    """Beams round the outside at heights z0..z1: front and back along x, sides along y."""
    for y in (y0, y1):
        fill(g, x0, y, z0, x1, y, z1, front if callable(front) else lambda *_: front)
    for x in (x0, x1):
        fill(g, x, y0, z0, x, y1, z1, side if callable(side) else lambda *_: side)


def finish(name, palette, parts):
    """A voxel belongs to the last part that set it, so parts never overlap; then build each part."""
    seen = {}
    for p, pg in parts.items():
        for v in pg:
            seen[v] = p
    for p, pg in parts.items():
        for v in [v for v in pg if seen[v] != p]:
            del pg[v]
    MODELS[name] = [build(f"{name}_{p}", pg, palette, SIZE, center=False) for p, pg in parts.items() if pg]


def tier2():
    """Small Rack: hewn timber, planks over four posts, X braces on sides and back, dark pegs."""
    name, X0, X1, Y0, Y1 = "Tier2_SmallRack", -6, 5, -4, 3
    beams = [(0, 1), (11, 12), (22, 23)]
    sections = [(2, 10), (13, 21)]
    P = {"A": "#5A3824", "B": "#79502F", "C": "#95653C", "D": "#B17E4C", "E": "#C99A65", "F": "#E0B986",
         "G": "#382719"}
    parts = {k: {} for k in ("Shelves", "Braces", "Supports", "Beams", "Details")}
    for z0, z1 in beams[:-1]:  # plank floors, rows in two tones
        fill(parts["Shelves"], X0 + 1, Y0 + 1, z1, X1 - 1, Y1 - 1, z1, lambda x, y, z: "E" if y % 2 else "D")
    g = parts["Braces"]
    for s0, s1 in sections:
        line(g, (X0 + 2, Y1, s0), (X1 - 2, Y1, s1 - 1), "D", 2)
        line(g, (X1 - 2, Y1, s0), (X0 + 2, Y1, s1 - 1), "D", 2)
        for x in (X0, X1):  # post to post, so the X isn't squeezed into the narrow gap
            line(g, (x, Y0 + 1, s0), (x, Y1 - 1, s1 - 1), "D", 2)
            line(g, (x, Y1 - 1, s0), (x, Y0 + 1, s1 - 1), "D", 2)
    for x in (X0, X1 - 1):
        for y in (Y0, Y1 - 1):
            box(parts["Supports"], x, y, 0, x + 1, y + 1, 23, "B")
    for z0, z1 in beams:  # planks pass over the posts and poke out a voxel at the ends
        perimeter(parts["Beams"], X0, X1, Y0, Y1, z0, z1, "C", "C")
        for y in (Y0, Y1):
            box(parts["Beams"], X0 - 1, y, z0, X1 + 1, y, z1, "C")
            parts["Details"][(X0, y, z0)] = parts["Details"][(X1, y, z0)] = "G"  # pegs
    finish(name, P, parts)
    SLOTS[name] = [b[1] + 1 for b in reversed(beams[:-1])]


def brick(x, y, z):
    """Running bond: two-voxel bricks, every other course shifted by one, a few darker bricks."""
    i = (x + y + z % 2) // 2
    return "A" if i % 5 == 0 else "B" if i % 2 else "C"


def tier3():
    """Standard Rack: brick columns and beams, pale stone at the joints, caps and feet, brick braces."""
    name, X0, X1, Y0, Y1 = "Tier3_StandardRack", -6, 5, -18, 17
    posts_y = [Y0, -7, 5, Y1 - 1]  # corner and middle columns along the long sides
    bays = [(Y0 + 2, -8), (-5, 4), (7, Y1 - 2)]
    beams = [(0, 1), (7, 8), (14, 15), (22, 23)]
    P = {"A": "#873E2C", "B": "#A94F38", "C": "#C16B4C", "D": "#D18A65", "E": "#593A30", "F": "#A99B85",
         "G": "#C2B6A0", "H": "#D8CEBB"}
    parts = {k: {} for k in ("Shelves", "Braces", "Beams", "Supports", "Details")}
    for z0, z1 in beams[:-1]:
        box(parts["Shelves"], X0 + 1, Y0 + 1, z1, X1 - 1, Y1 - 1, z1, "G")
    g = parts["Braces"]
    line(g, (X0 + 2, Y1, 9), (X1 - 2, Y1, 13), "A")  # X on the back, middle level
    line(g, (X1 - 2, Y1, 9), (X0 + 2, Y1, 13), "A")
    for x in (X0, X1):
        for ya, yb in bays:  # one diagonal per bay, bottom and top levels
            line(g, (x, ya, 2), (x, yb, 6), "A")
            line(g, (x, yb, 16), (x, ya, 21), "A")
    for z0, z1 in beams:
        perimeter(parts["Beams"], X0, X1, Y0, Y1, z0, z1, brick, brick)
    for x in (X0, X1 - 1):
        for y in posts_y:
            fill(parts["Supports"], x, y, 0, x + 1, y + 1, 23, brick)
            for z0, z1 in beams:
                box(parts["Details"], x, y, z0, x + 1, y + 1, z1, "G")  # stone joint blocks
            box(parts["Details"], x, y, 23, x + 1, y + 1, 23, "H")  # caps
            box(parts["Details"], x, y, 0, x + 1, y + 1, 0, "F")  # feet
    finish(name, P, parts)
    SLOTS[name] = [b[1] + 1 for b in reversed(beams[:-1])]


def tier4():
    """High-Density Rack: steel posts and four levels of crossbars, light bands at joints, pale brackets."""
    name, X0, X1, Y0, Y1 = "Tier4_HighDensityRack", -6, 5, -18, 17
    posts_y = [Y0, -7, 5, Y1 - 1]
    beams = [(0, 1), (6, 6), (11, 11), (16, 16), (22, 23)]
    P = {"A": "#202A35", "B": "#303D4A", "C": "#43515F", "D": "#596775", "E": "#758391", "F": "#9AA7B2",
         "G": "#BEC7CD"}
    parts = {k: {} for k in ("Shelves", "Beams", "Supports", "Details")}
    for z0, z1 in beams[:-1]:
        box(parts["Shelves"], X0 + 1, Y0 + 1, z1, X1 - 1, Y1 - 1, z1, "B")
    for z0, z1 in beams:
        perimeter(parts["Beams"], X0, X1, Y0, Y1, z0, z1, "D", "D")
    for x in (X0, X1 - 1):
        for y in posts_y:
            box(parts["Supports"], x, y, 0, x + 1, y + 1, 23, "C")
            ox = x - 1 if x == X0 else x + 2  # outward faces of this post
            oy = y - 1 if y == Y0 else y + 2 if y == Y1 - 1 else None
            for z0, z1 in beams:  # pale brackets wrap each joint and stand out on the outer faces
                box(parts["Details"], x, y, z0, x + 1, y + 1, z1, "G" if z1 - z0 else "F")
                box(parts["Details"], ox, y, z0, ox, y + 1, z1, "G")
                if oy is not None:
                    box(parts["Details"], x, oy, z0, x + 1, oy, z1, "G")
    finish(name, P, parts)
    SLOTS[name] = [b[1] + 1 for b in reversed(beams[:-1])]


def tier5():
    """Quantum Rack: a solid casing with a central five-shelf bay, cyan channels in their own Lights part
    (one MeshPart in Roblox, set to Neon)."""
    name, X0, X1, Y0, Y1 = "Tier5_QuantumRack", -15, 14, -15, 14
    BX0, BX1 = -7, 6  # the open bay, between inner walls at x=-8 and x=7
    shelves = [5, 9, 13, 17]  # plus the base top at z=1
    P = {"A": "#18232D", "B": "#263541", "C": "#354957", "D": "#496170", "E": "#087F91", "F": "#00B9CE",
         "G": "#55F5FF"}
    parts = {k: {} for k in ("Casing", "Shelves", "Lights")}
    g = parts["Casing"]
    box(g, X0, Y0, 0, X1, Y1, 23, "B")  # solid, then carve the bay so no hidden faces are left inside
    for v in [v for v in g if BX0 <= v[0] <= BX1 and v[1] < Y1 - 1 and 2 <= v[2] <= 20]:
        del g[v]  # bay stops 2 short of the back, so the back panel's lights don't show inside it
    for v in g:
        if v[2] <= 1 or v[2] >= 21:
            g[v] = "C"  # base and top cap
        elif v[0] in (BX0 - 1, BX1 + 1) and v[1] < Y1 - 1:
            g[v] = "A"  # dark bay walls
    for x in (X0, X1 - 2):
        for y in (Y0, Y1 - 2):
            box(g, x, y, 2, x + 2, y + 2, 20, "C")  # corner supports
    for z in shelves:
        box(parts["Shelves"], BX0, Y0, z, BX1, Y1 - 2, z, "D")
    g = parts["Lights"]
    box(g, BX0 - 1, Y0, 1, BX0 - 1, Y0, 21, "F")  # frame round the bay
    box(g, BX1 + 1, Y0, 1, BX1 + 1, Y0, 21, "F")
    box(g, BX0 - 1, Y0, 21, BX1 + 1, Y0, 21, "F")
    for z in shelves:
        box(g, BX0, Y0, z, BX1, Y0, z, "F")  # glowing shelf edges
    for x in (-12, 11):
        box(g, x, Y0, 4, x, Y0, 18, "F")  # channels on the front panels
    for x in (X0, X1):  # side panels: an outlined panel split in two
        for z in (4, 11, 18):
            box(g, x, Y0 + 4, z, x, Y1 - 4, z, "F")
        box(g, x, Y0 + 4, 4, x, Y0 + 4, 18, "F")
        box(g, x, Y1 - 4, 4, x, Y1 - 4, 18, "F")
    for z in (4, 11, 18):  # the same on the back
        box(g, X0 + 4, Y1, z, X1 - 4, Y1, z, "F")
    box(g, X0 + 4, Y1, 4, X0 + 4, Y1, 18, "F")
    box(g, X1 - 4, Y1, 4, X1 - 4, Y1, 18, "F")
    finish(name, P, parts)
    SLOTS[name] = [z + 1 for z in reversed([1] + shelves)]


SPLIT = {"Tier5_QuantumRack": ("Shelves", "Lights")}  # own meshes: Roblox's 20k-triangle cap, and Neon lights


def export_all(folder):
    """Join each model's parts (kept, hidden) into one mesh, plus one per SPLIT part, and export <name>.fbx."""
    for name, objs in MODELS.items():
        split = SPLIT.get(name, ())
        rest = [o for o in objs if o.name.rsplit("_", 1)[1] not in split]
        meshes = [join(name, rest)] + [join(f"{name}_{o.name.rsplit('_', 1)[1]}Mesh", [o]) for o in objs if o not in rest]
        for o in objs:
            o.hide_set(True)
        export_fbx(meshes, f"{folder}/{name}.fbx")


for _name, _builder in (("Tier2_SmallRack", tier2), ("Tier3_StandardRack", tier3),
                        ("Tier4_HighDensityRack", tier4), ("Tier5_QuantumRack", tier5)):
    if not globals().get("ONLY") or ONLY == _name:
        _builder()
