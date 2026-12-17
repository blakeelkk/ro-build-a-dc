"""Trees: Set A (block) BasicTree_Normal/Tall, Set B (voxel clusters) VoxelTree_Large/Small/Tilted,
Set C (bushy) BushyTree_Normal/Tall/Large/Small/Tilted. Feet at z=0, centred on x=0,y=0.
All ten share one palette and one trunk style (1-voxel bark trunk and branches, slim once scaled up to forest height, short dark roots or a one-step base),
so they read as one family; each set keeps its own canopy shape: square clusters (A), rounded-square
clusters with small bumps (B), round clusters (C). Each foliage cluster gets one green, so the canopy
shows depth by cluster without per-voxel shading.
Run after loading tools/blender/voxel.py; set ONLY = "<model name>" first to build one, else all ten.
Then export_all("C:/.../assets/models", MODELS) writes one FBX per tree.
"""
SIZE = 0.25
MODELS = {}
PALETTE = {
    "A": "#16783B", "B": "#219B35", "C": "#31B83B", "D": "#55C957",  # leaves, dark to light
    "E": "#563820", "F": "#75472A", "G": "#96603A",  # bark: roots and base, trunk, branches
}
LEAVES = "BCAD"  # cluster colours in turn: main, bright, dark, light


def bark(g, a, b, w=1):
    """A w x w limb from point a to point b."""
    for dx in range(w):
        for dy in range(w):
            line(g, (a[0] + dx, a[1] + dy, a[2]), (b[0] + dx, b[1] + dy, b[2]), "F")


def trunk(g, top, w, lean=0):
    """A w x w trunk from the ground to z=top, centred on x=0,y=0, leaning `lean` voxels along x."""
    o = -(w // 2)
    bark(g, (o, o, 0), (o + lean, o, top), w)


def roots(g, w, x=0):
    """Short dark roots, one voxel out from a trunk's foot in four directions. Kept small: the game
    scales trees up several times, and wide roots crowd the forest floor."""
    o = x - (w // 2)
    for x0, y0, x1, y1 in ((o - 1, o, o - 1, o + w - 1), (o + w, o, o + w, o + w - 1),
                           (o, o - 1, o + w - 1, o - 1), (o, o + w, o + w - 1, o + w)):
        box(g, x0, y0, 0, x1, y1, 0, "E")


def base(g, w):
    """Set A's square base: one dark step under the trunk."""
    o = -(w // 2)
    box(g, o - 1, o - 1, 0, o + w, o + w, 0, "E")


def blob(g, c, r, colour, power=2, bumps=False):
    """Foliage cluster: an ellipsoid around c with radii r (power 2 round, 3 rounded-square).
    bumps adds single leaf voxels on its upper surface, for Set B's leafy look."""
    rx, ry, rz = r
    for x in range(int(c[0] - rx), int(c[0] + rx) + 1):
        for y in range(int(c[1] - ry), int(c[1] + ry) + 1):
            for z in range(int(c[2] - rz), int(c[2] + rz) + 1):
                d = abs((x - c[0]) / rx) ** power + abs((y - c[1]) / ry) ** power + abs((z - c[2]) / rz) ** power
                if d <= 1:
                    g[(x, y, z)] = colour
    if bumps:
        for (x, y, z) in [v for v in g if v[2] >= c[2]]:
            if (x, y, z + 1) not in g and (x * 7 + y * 13 + z * 3) % 5 == 0:
                g[(x, y, z + 1)] = colour


def tree(name, build_trunk, clusters, power=2, bumps=False, cubes=False):
    """clusters: list of (centre, radii); cubes makes them boxes of those half-sizes (Set A)."""
    parts = {"Trunk": {}}
    build_trunk(parts["Trunk"])
    for i, (c, r) in enumerate(clusters):
        g = parts[f"Canopy_{i + 1:02d}"] = {}
        colour = LEAVES[i % len(LEAVES)]
        if cubes:
            lo = [round(c[k] - r[k]) for k in range(3)]  # centres may be half-voxels
            hi = [round(c[k] + r[k]) for k in range(3)]
            box(g, *lo, *hi, colour)
        else:
            blob(g, c, r, colour, power, bumps)
    MODELS[name] = finish(name, PALETTE, parts, SIZE)


# ----- Set A: block trees -----

def basic_normal():
    def t(g):
        trunk(g, 8, 1)
        base(g, 1)
    tree("BasicTree_Normal", t, [  # a chunky cube canopy about as tall as it is wide, blocks jutting out
        ((0, 0, 12), (5, 5, 4)), ((-4, -2, 13), (3, 3, 3)), ((4, 2, 11), (3, 3, 3)),
        ((-1, 1, 16), (3, 3, 1)), ((2, -4, 14), (2, 2, 2)), ((-3, 4, 10), (2, 2, 2)),
        ((6, -1, 14), (1, 2, 1)), ((-7, 1, 11), (1, 2, 2)),
    ], cubes=True)


def basic_tall():
    def t(g):
        trunk(g, 3, 1)
        base(g, 1)
    tiers = [(3, 3, 6), (3, 7, 10), (2, 11, 13), (2, 14, 16), (1, 17, 19), (0, 20, 21)]  # half-width, from z, to z
    tree("BasicTree_Tall", t, [((0, 0, (z0 + z1) / 2), (hw, hw, (z1 - z0) / 2)) for hw, z0, z1 in tiers], cubes=True)


# ----- Set B: voxel cluster trees -----

def voxel_large():
    def t(g):
        trunk(g, 12, 1)
        roots(g, 1)
        bark(g, (0, 0, 9), (-8, 0, 15))
        bark(g, (0, 0, 9), (7, 1, 15))
        bark(g, (0, 0, 10), (0, 3, 16))
    tree("VoxelTree_Large", t, [
        ((-6, 0, 16), (6, 5, 5)), ((6, 1, 16), (6, 5, 5)), ((0, -1, 17), (5, 5, 4.5)), ((0, 4, 15), (4, 4, 4)),
    ], power=3, bumps=True)


def voxel_small():
    def t(g):
        trunk(g, 7, 1)
        roots(g, 1)
        bark(g, (0, 0, 5), (-4, 0, 9))
        bark(g, (0, 0, 5), (4, 0, 9))
    tree("VoxelTree_Small", t, [
        ((-4, 0, 10), (4, 4, 4)), ((4, 0, 10), (4, 4, 4)), ((0, 1, 11), (3.5, 3.5, 3.5)),
    ], power=3, bumps=True)


def voxel_tilted():
    def t(g):
        trunk(g, 10, 1, lean=5)
        roots(g, 1)
        bark(g, (4, 0, 8), (-1, 0, 12))
        bark(g, (5, 0, 9), (9, 0, 12))
    tree("VoxelTree_Tilted", t, [
        ((4, 0, 13), (6, 5, 4.5)), ((10, 0, 12), (3.5, 4, 4)), ((-2, 0, 12), (3.5, 4, 4)),
    ], power=3, bumps=True)


# ----- Set C: bushy trees -----

def bushy_normal():
    def t(g):
        trunk(g, 6, 1)
        trunk(g, 11, 1)
        roots(g, 1)
        bark(g, (0, 0, 9), (-5, 0, 13))
        bark(g, (0, 0, 9), (5, 0, 13))
        bark(g, (0, 0, 10), (0, 3, 14))
    tree("BushyTree_Normal", t, [
        ((-5, 0, 13), (4, 4, 4)), ((5, 0, 13), (4, 4, 4)), ((0, 0, 16), (4, 4, 4)), ((-3, 3, 16), (3.5, 3.5, 3.5)),
        ((3, -3, 16), (3.5, 3.5, 3.5)), ((0, -3, 13), (3.5, 3.5, 3.5)), ((2, 3, 13), (3, 3, 3)),
    ])


def bushy_tall():
    def t(g):
        trunk(g, 3, 1)
        trunk(g, 15, 1)
        roots(g, 1)
        bark(g, (0, 0, 13), (-4, 0, 16))
        bark(g, (0, 0, 13), (4, 0, 16))
    tree("BushyTree_Tall", t, [
        ((-4, 0, 17), (3.5, 3.5, 3.5)), ((4, 0, 17), (3.5, 3.5, 3.5)), ((0, 0, 21), (4, 4, 4)),
        ((0, 3, 18), (3, 3, 3)), ((0, -3, 18), (3, 3, 3)),
    ])


def bushy_large():
    def t(g):
        trunk(g, 10, 1)
        roots(g, 1)
        bark(g, (0, 0, 8), (-8, 0, 13))
        bark(g, (0, 0, 8), (8, 0, 13))
        bark(g, (0, 0, 9), (-3, 4, 14))
        bark(g, (0, 0, 9), (3, -4, 14))
    tree("BushyTree_Large", t, [
        ((-8, 0, 15), (5, 5, 5)), ((8, 0, 15), (5, 5, 5)), ((0, 0, 18), (5, 5, 5)), ((-4, 4, 17), (4, 4, 4)),
        ((4, -4, 17), (4, 4, 4)), ((-4, -4, 14), (4, 4, 4)), ((4, 4, 14), (4, 4, 4)), ((0, 0, 13), (4, 4, 4)),
    ])


def bushy_small():
    def t(g):
        trunk(g, 6, 1)
        roots(g, 1)
    tree("BushyTree_Small", t, [
        ((-3, 0, 9), (3.5, 3.5, 3.5)), ((3, 0, 9), (3.5, 3.5, 3.5)), ((0, 0, 11), (3, 3, 3)), ((0, 2, 9), (3, 3, 3)),
    ])


def bushy_tilted():
    def t(g):
        trunk(g, 9, 1, lean=-5)
        roots(g, 1)
        bark(g, (-5, 0, 8), (-9, 0, 12))
        bark(g, (-4, 0, 8), (-1, 0, 13))
    tree("BushyTree_Tilted", t, [
        ((-6, 0, 14), (5, 5, 5)), ((-11, 0, 13), (4, 4, 4)), ((-1, 0, 15), (4, 4, 4)),
        ((-6, 3, 12), (3.5, 3.5, 3.5)), ((-6, -3, 15), (3.5, 3.5, 3.5)),
    ])


for _name, _builder in (("BasicTree_Normal", basic_normal), ("BasicTree_Tall", basic_tall),
                        ("VoxelTree_Large", voxel_large), ("VoxelTree_Small", voxel_small),
                        ("VoxelTree_Tilted", voxel_tilted), ("BushyTree_Normal", bushy_normal),
                        ("BushyTree_Tall", bushy_tall), ("BushyTree_Large", bushy_large),
                        ("BushyTree_Small", bushy_small), ("BushyTree_Tilted", bushy_tilted)):
    if not globals().get("ONLY") or ONLY == _name:
        _builder()
