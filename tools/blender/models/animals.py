"""Forest animals: moose, bear, deer, boar, wolf, owl, squirrel, fox, raccoon and rabbit, after the owner's voxel
reference (chunky bodies, a lighter muzzle and belly, black eyes and noses).
Our style: voxel SIZE 0.25, flat colours, no outlines, at most about 10 colours each. As with the trees, each
region (body, back, belly, head, muzzle) is one flat colour: no per-voxel speckle, no single-voxel trim.
Grid: x across (centred), y along the body with the FRONT towards -y (it faces Roblox -Z), z up, feet at z = 0.
Every moving part is its own mesh, exported as its own MeshPart, so the game can animate them: LegFL, LegFR, LegBL,
LegBR (front/back, left = smaller x), Head, Tail, WingL/WingR, Ears; Body holds the rest. Legs come first in each
parts dict, so where a leg reaches into the body the body keeps those voxels and the leg's top is the hip.
Run after loading tools/blender/voxel.py (box, line, finish). Set ONLY = "<model name>" to build one.
"""
SIZE = 0.25
MODELS = {}
LEGS = ("LegFL", "LegFR", "LegBL", "LegBR")


def ell(g, cx, cy, cz, rx, ry, rz, c):
    """Fills an ellipsoid; c is a palette key or f(x, y, z) -> key. Big ones (every radius 4.5 or more) are built
    from 2x2x2 blocks on an even grid, so their curves step in fewer, larger blocks: the simple, smooth look."""
    s = 2 if min(rx, ry, rz) >= 4.5 else 1
    for bx in range((int(cx - rx) - 2) // s * s, int(cx + rx) + 2, s):
        for by in range((int(cy - ry) - 2) // s * s, int(cy + ry) + 2, s):
            for bz in range(max(0, (int(cz - rz) - 2) // s * s), int(cz + rz) + 2, s):
                m = (s - 1) / 2  # test the block's centre
                if ((bx + m - cx) / rx) ** 2 + ((by + m - cy) / ry) ** 2 + ((bz + m - cz) / rz) ** 2 <= 1:
                    for x in range(bx, bx + s):
                        for y in range(by, by + s):
                            for z in range(bz, bz + s):
                                g[(x, y, z)] = c(x, y, z) if callable(c) else c


def recolour(g, keep, c):
    """Recolours the voxels of g that keep(x, y, z) accepts."""
    for v in [v for v in g if keep(*v)]:
        g[v] = c


def pair(g, cx, x, y, z, c):
    """Sets a voxel and its mirror across x = cx (eyes, ears, nostrils)."""
    g[(x, y, z)] = c
    g[(round(2 * cx - x), y, z)] = c


def legs(parts, xs, ys, top, c, foot, foot_h=1, sock=None, sock_h=0, w=2):
    """Four straight legs, each its own part: corner (x, y) for each, w wide, from the ground to z = top."""
    for xi, x in enumerate(xs):
        for yi, y in enumerate(ys):
            g = parts["Leg" + "FB"[yi] + "LR"[xi]]
            box(g, x, y, 0, x + w - 1, y + w - 1, top, c)
            if sock:
                box(g, x, y, foot_h, x + w - 1, y + w - 1, foot_h + sock_h - 1, sock)
            box(g, x, y, 0, x + w - 1, y + w - 1, foot_h - 1, foot)


def moose():
    name = "Animal_Moose"
    P = {"B": "#5A4632", "M": "#7A6146", "L": "#9C8262", "T": "#C9AE84", "A": "#DCCB9C", "a": "#BFAE80",
         "W": "#E8E4DA", "K": "#1E1A16", "Y": "#D9A520"}
    cx = 8
    parts = {k: {} for k in (*LEGS, "Body", "Head", "Antlers")}
    legs(parts, (4, 11), (8, 24), 20, "M", "K", 2, "W", 4)  # tops inside the body, so they join it
    g = parts["Body"]
    ell(g, cx, 17, 22, 6, 12, 6.5, "L")
    recolour(g, lambda x, y, z: z >= 27, "M")  # darker back
    ell(g, cx, 10, 28, 5, 5.5, 4.5, "M")  # shoulder hump
    ell(g, cx, 5, 28, 3.5, 4, 5.5, "M")  # neck
    box(g, cx, 2, 22, cx, 3, 26, "B")  # the bell under the throat
    g = parts["Head"]
    ell(g, cx, -1, 33, 3.5, 6, 3.5, "M")
    ell(g, cx, -6, 31, 3, 3.5, 3, "T")  # long pale muzzle
    pair(g, cx, cx - 1, -9, 32, "K")  # nostrils
    pair(g, cx, cx - 3, -1, 35, "Y")  # yellow eyes...
    pair(g, cx, cx - 3, -2, 35, "K")  # ...with a dark front
    for s in (-1, 1):
        box(g, cx + 4 * s, 2, 36, cx + 4 * s, 3, 38, "M")  # ears
    g = parts["Antlers"]
    for s in (-1, 1):
        box(g, cx + 2 * s, 1, 37, cx + 3 * s, 2, 38, "a")  # bases
        for d in range(4, 14):
            x = cx + d * s
            top = 38 + min(4, (d - 3) // 2)
            box(g, x, 0, 38, x, 2, top, "A")  # a broad flat palm, rising outwards
    MODELS[name] = finish(name, P, parts, SIZE)


def bear():
    name = "Animal_Bear"
    P = {"D": "#5E4630", "M": "#7B5E40", "L": "#957454", "T": "#D8C2A0", "K": "#1B1512", "W": "#F2EEE6",
         "R": "#3A1E14"}
    cx = 13
    parts = {k: {} for k in (*LEGS, "Body", "Head")}
    legs(parts, (4, 18), (4, 26), 10, "M", "D", 2, w=5)
    for x in (4, 6, 8):
        parts["LegFL"][(x, 3, 0)] = "K"  # claws on the front paws
        parts["LegFR"][(x + 14, 3, 0)] = "K"
    g = parts["Body"]

    def banded(x, y, z):
        return "L" if z < 9 and y < 10 else "M"  # a lighter chest, the rest one brown
    ell(g, cx, 18, 15, 11.5, 15, 11, banded)
    ell(g, cx, 10, 22, 9, 7, 6, banded)  # the shoulder hump
    g = parts["Head"]
    ell(g, cx, 0, 16, 8, 7, 7, banded)
    ell(g, cx, -6, 13, 4, 3, 3, "T")  # pale muzzle
    box(g, cx - 1, -9, 14, cx + 1, -9, 15, "K")  # nose
    pair(g, cx, cx - 4, -6, 18, "K")  # eyes
    for s in (-1, 1):
        ell(g, cx + 6 * s, 1, 22, 2, 1.5, 2, "D")  # round ears
    MODELS[name] = finish(name, P, parts, SIZE)


def deer():
    name = "Animal_Deer"
    P = {"M": "#B9794A", "D": "#8E5A34", "L": "#E8D5B8", "K": "#2A1C14", "A": "#4A2E1E", "W": "#F4EEE4"}
    cx = 5
    parts = {k: {} for k in (*LEGS, "Body", "Head", "Antlers")}
    legs(parts, (3, 7), (4, 16), 15, "M", "K", 1, w=1)
    g = parts["Body"]
    ell(g, cx, 10, 17, 3.5, 8, 3.5, "M")
    recolour(g, lambda x, y, z: z <= 15, "L")  # pale belly
    for i in range(7):
        ell(g, cx, 4 - i * 0.5, 19 + i, 2, 2, 1.5, "M")  # neck, rising forward
    box(g, cx, 2, 18, cx, 3, 21, "L")  # pale throat
    box(g, cx, 18, 17, cx, 19, 18, "W")  # white tail
    g = parts["Head"]
    ell(g, cx, 0, 27, 2.5, 3.5, 2.5, "M")
    box(g, cx - 1, -4, 26, cx + 1, -3, 27, "D")  # muzzle
    g[(cx, -5, 27)] = "K"  # nose
    box(g, cx - 1, -3, 25, cx + 1, -2, 25, "L")  # pale chin
    pair(g, cx, cx - 2, -1, 28, "K")  # eyes
    for s in (-1, 1):
        box(g, cx + 3 * s, 1, 29, cx + 3 * s, 1, 31, "M")  # ears
        g[(cx + 3 * s, 0, 30)] = "L"
    g = parts["Antlers"]
    for s in (-1, 1):
        line(g, (cx + s, 1, 30), (cx + 4 * s, 0, 37), "A")
        line(g, (cx + 3 * s, 1, 34), (cx + 2 * s, -1, 37), "A")  # tines
        line(g, (cx + 4 * s, 0, 37), (cx + 6 * s, 1, 39), "A")
        line(g, (cx + 4 * s, 0, 37), (cx + 3 * s, 0, 40), "A")
    MODELS[name] = finish(name, P, parts, SIZE)


def boar():
    name = "Animal_Boar"
    P = {"D": "#4A3426", "M": "#5E4331", "L": "#77583F", "S": "#B07A66", "T": "#EFE6D0", "K": "#1A120D",
         "R": "#2E2018"}
    cx = 6
    parts = {k: {} for k in (*LEGS, "Body", "Head")}
    legs(parts, (2, 9), (6, 17), 5, "D", "K")
    g = parts["Body"]
    ell(g, cx, 12, 9, 5.5, 9, 6, "M")
    recolour(g, lambda x, y, z: z >= 13, "D")  # a dark back
    g = parts["Head"]
    ell(g, cx, 1, 9, 5.5, 5, 5.5, "L")
    box(g, cx - 2, -7, 5, cx + 2, -3, 9, "L")  # snout
    box(g, cx - 2, -8, 5, cx + 2, -8, 9, "S")  # the flat nose disc
    pair(g, cx, cx - 1, -8, 7, "K")  # nostrils
    for s in (-1, 1):
        box(g, cx + 3 * s, -6, 5, cx + 3 * s, -6, 8, "T")  # tusks curling up
        g[(cx + 3 * s, -7, 8)] = "T"
        box(g, cx + 4 * s, 4, 13, cx + 4 * s, 4, 15, "D")  # pointed ears
    pair(g, cx, cx - 3, -1, 11, "K")  # eyes
    MODELS[name] = finish(name, P, parts, SIZE)


def wolf():
    name = "Animal_Wolf"
    P = {"G": "#6E7378", "D": "#4A4F55", "L": "#A7ACB1", "W": "#EEF0F2", "K": "#1A1C1F", "Y": "#E3A21A"}
    cx = 5
    parts = {k: {} for k in (*LEGS, "Body", "Head", "Tail")}
    legs(parts, (2, 7), (4, 19), 9, "G", "K", 1, "W", 4)
    g = parts["Body"]
    ell(g, cx, 12, 12, 4, 10, 4.5, "G")
    recolour(g, lambda x, y, z: z >= 15, "D")  # dark saddle
    recolour(g, lambda x, y, z: z <= 9, "W")  # pale belly
    ell(g, cx, 3, 12, 4, 3, 4.5, "W")  # white chest
    g = parts["Head"]
    ell(g, cx, -3, 12, 3.5, 4, 3, "G")  # head held low, prowling
    box(g, cx - 1, -8, 10, cx + 1, -6, 12, "W")  # muzzle
    g[(cx, -9, 12)] = "K"  # nose
    pair(g, cx, cx - 2, -6, 13, "Y")  # amber eyes
    for s in (-1, 1):
        box(g, cx + 2 * s, -2, 15, cx + 2 * s, -2, 17, "D")  # pointed ears
        g[(cx + 2 * s, -1, 15)] = "G"
    g = parts["Tail"]
    line(g, (cx, 22, 14), (cx, 28, 8), "G", thick=2)
    line(g, (cx, 28, 7), (cx, 29, 6), "K", thick=2)
    MODELS[name] = finish(name, P, parts, SIZE)


def owl():
    name = "Animal_Owl"
    P = {"T": "#C9A877", "D": "#9C7D52", "W": "#F4F1EA", "P": "#E5A59A", "K": "#1A1612", "G": "#3A3330"}
    cx = 5
    parts = {k: {} for k in ("Body", "Head", "WingL", "WingR")}
    g = parts["Body"]
    ell(g, cx, 5, 7, 4.5, 3.5, 6, "T")
    recolour(g, lambda x, y, z: y <= 3, "W")  # white front
    for x in (cx - 2, cx - 1, cx + 1, cx + 2):
        g[(x, 3, 0)] = "G"  # talons
    g = parts["Head"]
    ell(g, cx, 4, 15, 4.5, 3.5, 3.5, "T")
    recolour(g, lambda x, y, z: y <= 2 and abs(x - cx) <= 3, "W")  # heart-shaped face
    pair(g, cx, cx - 2, 1, 15, "K")  # eyes
    g[(cx, 0, 14)] = "P"  # beak
    for s in (-1, 1):
        g = parts["WingL" if s < 0 else "WingR"]
        box(g, cx + 5 * s, 3, 4, cx + 5 * s, 8, 13, "D")  # folded wings
        box(g, cx + 5 * s, 4, 13, cx + 5 * s, 7, 13, "T")
    MODELS[name] = finish(name, P, parts, SIZE)


def squirrel():
    name = "Animal_Squirrel"
    P = {"M": "#8A6440", "D": "#6A4A2E", "L": "#E2CBA2", "K": "#1A120C"}
    cx = 4
    parts = {k: {} for k in ("Body", "Head", "Tail")}
    g = parts["Body"]
    ell(g, cx, 4, 5, 3, 3, 4.5, "M")
    recolour(g, lambda x, y, z: y <= 2 and abs(x - cx) <= 1, "L")  # pale belly
    pair(g, cx, cx - 1, 1, 6, "L")  # paws held up
    box(g, cx - 2, 2, 0, cx + 2, 3, 0, "D")  # feet
    g = parts["Head"]
    ell(g, cx, 2, 11, 2.5, 2.5, 2.5, "M")
    pair(g, cx, cx - 2, 0, 12, "K")  # eyes
    g[(cx, -1, 11)] = "K"  # nose
    pair(g, cx, cx - 2, 3, 14, "D")  # ears
    g = parts["Tail"]
    ell(g, cx, 9, 8, 2.5, 2.5, 6, "D")  # big bushy tail up the back
    ell(g, cx, 11, 14, 2, 3, 2, "D")  # curled over at the top
    MODELS[name] = finish(name, P, parts, SIZE)


def fox():
    name = "Animal_Fox"
    P = {"O": "#E58A1F", "o": "#F2A93B", "W": "#F6F2EA", "K": "#1C1612"}
    cx = 5
    parts = {k: {} for k in ("LegFL", "LegFR", "Body", "Head", "Tail")}
    g = parts["Body"]
    ell(g, cx, 5, 6, 4, 4, 6, "O")
    recolour(g, lambda x, y, z: y <= 3 and abs(x - cx) <= 1 and z >= 4, "W")  # white chest
    for s in (-1, 1):
        g = parts["LegFL" if s < 0 else "LegFR"]
        box(g, cx + 2 * s, 1, 0, cx + 2 * s, 2, 5, "O")  # front legs...
        box(g, cx + 2 * s, 1, 0, cx + 2 * s, 2, 2, "K")  # ...in black socks
    g = parts["Head"]
    ell(g, cx, 3, 15, 4, 3.5, 3.5, "O")
    box(g, cx - 1, -1, 12, cx + 1, 0, 14, "W")  # muzzle
    recolour(g, lambda x, y, z: z <= 13 and abs(x - cx) >= 2, "W")  # white cheeks
    g[(cx, -2, 14)] = "K"  # nose
    pair(g, cx, cx - 2, 0, 16, "K")  # eyes
    for s in (-1, 1):
        box(g, cx + 3 * s, 3, 18, cx + 3 * s, 4, 19, "O")  # ears...
        g[(cx + 3 * s, 3, 20)] = "K"  # ...with black tips
    g = parts["Tail"]
    ell(g, cx + 3, 9, 3, 2, 4, 2, "O")
    ell(g, cx + 3, 12, 3, 1.5, 1.5, 1.5, "W")  # white tip
    MODELS[name] = finish(name, P, parts, SIZE)


def raccoon():
    name = "Animal_Raccoon"
    P = {"G": "#7C7F84", "D": "#55585D", "L": "#B7BABE", "W": "#EEEEEE", "K": "#1B1C1E"}
    cx = 5
    parts = {k: {} for k in ("Body", "Head", "Tail")}
    g = parts["Body"]
    ell(g, cx, 5, 6, 4.5, 4, 6, "G")
    recolour(g, lambda x, y, z: y <= 3 and abs(x - cx) <= 2, "L")  # pale belly
    pair(g, cx, cx - 2, 1, 0, "K")  # feet
    pair(g, cx, cx - 2, 2, 0, "K")
    g = parts["Head"]
    ell(g, cx, 3, 15, 4, 3.5, 3.5, "G")
    recolour(g, lambda x, y, z: y <= 1 and 15 <= z <= 16, "K")  # the bandit mask
    recolour(g, lambda x, y, z: y <= 1 and z == 17 and abs(x - cx) <= 3, "W")  # white brows
    box(g, cx - 1, -1, 12, cx + 1, 0, 14, "W")  # muzzle
    g[(cx, -2, 14)] = "K"  # nose
    pair(g, cx, cx - 2, -1, 15, "W")  # eye glints in the mask
    for s in (-1, 1):
        box(g, cx + 3 * s, 4, 18, cx + 3 * s, 4, 19, "D")  # ears
        g[(cx + 3 * s, 3, 19)] = "W"
    g = parts["Tail"]
    for y in range(8, 15):
        box(g, cx - 1, y, 1, cx + 1, y, 3, "K" if (y // 2) % 2 else "L")  # ringed tail lying out behind, broad rings
    MODELS[name] = finish(name, P, parts, SIZE)


def rabbit():
    name = "Animal_Rabbit"
    P = {"W": "#DADDE0", "G": "#B3B8BD", "D": "#8E9399", "P": "#E6B3B8", "K": "#222222", "w": "#F4F5F6"}
    cx = 4
    parts = {k: {} for k in ("Body", "Head", "Ears")}
    g = parts["Body"]
    ell(g, cx, 5, 5, 3.5, 4.5, 5, "W")
    recolour(g, lambda x, y, z: y <= 2 and abs(x - cx) <= 1, "w")  # white chest
    box(g, cx - 2, 2, 0, cx + 2, 3, 0, "D")  # front feet
    ell(g, cx, 10, 4, 1.5, 1.5, 1.5, "w")  # cotton tail
    g = parts["Head"]
    ell(g, cx, 1, 11, 3, 3, 3, "W")
    pair(g, cx, cx - 3, 0, 12, "K")  # eyes on the sides
    g[(cx, -2, 11)] = "P"  # nose
    g = parts["Ears"]
    for s in (-1, 1):
        box(g, cx + s, 2, 13, cx + s, 3, 20, "G")  # tall ears
        box(g, cx + s, 1, 14, cx + s, 1, 19, "P")  # pink inside, facing forwards
    MODELS[name] = finish(name, P, parts, SIZE)


BUILDERS = [moose, bear, deer, boar, wolf, owl, squirrel, fox, raccoon, rabbit]
for b in BUILDERS:
    if "ONLY" not in globals() or ONLY in (b.__name__, f"Animal_{b.__name__.title()}"):
        b()
