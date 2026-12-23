"""The generators (Config's Power items), in the shop icons' shapes and colours.
Voxel SIZE 0.25 = studs in the game (never scaled there). Front faces -y, feet at z = 0.
Generators stand 6.5 studs apart with racks in front, so each stays within 22 x 16 voxels (5.5 x 4 studs).
Built with merge=True (joined flat faces): a full server can show 96 generators. A Glow part is its own mesh, Neon in Roblox.
Run after loading tools/blender/voxel.py. Set ONLY = "<model name>" to build one.
"""
SIZE = 0.25
MODELS = {}
NAVY, NAVY_LIGHT, STEEL, WHITE, YELLOW = "#3B4560", "#56617F", "#9AA3B2", "#E4E8EE", "#F2B22E"


def disc_x(g, x0, x1, cy, cz, r, c):
    """A round slab across x: every voxel within r of the axis (cy, cz)."""
    for x in range(x0, x1 + 1):
        for y in range(int(cy - r) - 1, int(cy + r) + 2):
            for z in range(int(cz - r) - 1, int(cz + r) + 2):
                if (y - cy) ** 2 + (z - cz) ** 2 <= r * r:
                    g[(x, y, z)] = c


def disc_z(g, z0, z1, cx, cy, r, c):
    for z in range(z0, z1 + 1):
        for x in range(int(cx - r) - 1, int(cx + r) + 2):
            for y in range(int(cy - r) - 1, int(cy + r) + 2):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r * r:
                    g[(x, y, z)] = c


def diesel():
    """A yellow box on two skids: louvred vent and white bolt in front, exhaust and red fuel cap on top."""
    name = "Gen_Diesel"
    P = {"N": NAVY, "L": NAVY_LIGHT, "Y": YELLOW, "D": "#D08F1C", "W": WHITE, "R": "#D04A3A", "S": STEEL}
    g = {}
    for x in (2, 15):
        box(g, x, 1, 0, x + 2, 14, 1, "N")  # skids
    box(g, 0, 2, 2, 19, 13, 12, "Y")
    box(g, 0, 2, 2, 19, 13, 3, "D")  # darker sill
    box(g, 1, 3, 13, 18, 12, 13, "Y")  # stepped lid
    box(g, 2, 1, 4, 9, 1, 11, "N")  # vent...
    for z in (5, 7, 9):
        box(g, 3, 1, z, 8, 1, z, "L")  # ...and its slats
    for row, z in (("..###", 11), (".###.", 10), ("###..", 9), ("#####", 8), ("..###", 7), (".##..", 6), ("##...", 5)):
        for i, c in enumerate(row):
            if c == "#":
                g[(12 + i, 1, z)] = "W"  # the power bolt
    box(g, 14, 6, 14, 16, 8, 18, "N")  # exhaust
    box(g, 13, 5, 19, 17, 9, 19, "S")  # rain cap
    box(g, 4, 6, 14, 6, 8, 14, "R")  # fuel cap
    for y0 in (4, 9):
        box(g, 20, y0, 6, 20, y0 + 2, 10, "N")  # side vents
    MODELS[name] = finish(name, P, {"Body": g}, SIZE, merge=True)


def solar():
    """Six blue cells in a white frame, leaning back on a post and two struts."""
    name = "Gen_Solar"
    P = {"N": NAVY, "L": NAVY_LIGHT, "S": STEEL, "W": WHITE, "A": "#3F86F0", "B": "#62B4FF"}
    g = {}
    box(g, 4, 3, 0, 17, 15, 1, "N")  # base
    box(g, 5, 4, 2, 16, 14, 2, "L")
    box(g, 9, 8, 2, 12, 10, 12, "S")  # post
    for x in (6, 15):
        line(g, (x, 14, 2), (x, 11, 14), "S", 2)  # back struts
    for i in range(18):  # up the panel: two voxels up for each one back
        y, z = 2 + i // 2, 4 + i
        for x in range(22):
            edge = x in (0, 7, 14, 21) or i in (0, 17) or i in (8, 9)
            cell = "A" if (min(x // 7, 2) + (i > 8)) % 2 else "B"
            g[(x, y, z)] = "W" if edge else cell
            g[(x, y + 1, z)] = "W" if x in (0, 21) or i in (0, 17) else "S"
    MODELS[name] = finish(name, P, {"Body": g}, SIZE, merge=True)


def gas():
    """A jet turbine lying on its bed: white intake with fan blades, yellow band, orange exhaust flame (Glow)."""
    name = "Gen_Gas"
    P = {"N": NAVY, "L": NAVY_LIGHT, "S": STEEL, "D": "#7F899B", "W": WHITE, "Y": YELLOW, "F": "#F2822E", "H": "#FFD257"}
    parts = {"Body": {}, "Glow": {}}
    g, cy, cz = parts["Body"], 7.5, 10.5
    box(g, 0, 1, 0, 20, 14, 1, "N")  # bed
    for x in (4, 12):
        box(g, x, 3, 2, x + 2, 12, 6, "N")  # mounts
    disc_x(g, 1, 4, cy, cz, 7.2, "W")  # intake ring
    disc_x(g, 1, 1, cy, cz, 5.6, "N")  # its mouth
    for y in range(1, 15):
        for z in range(4, 18):
            dy, dz = y - cy, z - cz
            if dy * dy + dz * dz <= 5.6 ** 2 and min(abs(dy), abs(dz)) < 1:
                g[(1, y, z)] = "L"  # fan blades
    disc_x(g, 0, 1, cy, cz, 1.6, "Y")  # hub
    disc_x(g, 5, 14, cy, cz, 6, "S")
    for x in (6, 13):
        disc_x(g, x, x, cy, cz, 6, "D")  # panel seams
    disc_x(g, 9, 10, cy, cz, 6.6, "Y")
    disc_x(g, 15, 16, cy, cz, 5, "N")
    disc_x(g, 17, 18, cy, cz, 4, "N")
    box(g, 7, 6, 17, 12, 9, 18, "N")  # gearbox on top
    box(g, 8, 7, 19, 8, 8, 19, "S")
    g = parts["Glow"]
    disc_x(g, 19, 19, cy, cz, 3, "F")
    disc_x(g, 20, 20, cy, cz, 2.2, "F")
    disc_x(g, 21, 21, cy, cz, 1, "H")
    MODELS[name] = finish(name, P, parts, SIZE, merge=True)


def nuclear():
    """A white cooling tower with a green band beside a green reactor dome; the tower's top, window and lamp glow."""
    name = "Gen_Nuclear"
    P = {"N": NAVY, "L": NAVY_LIGHT, "W": WHITE, "D": "#C5CCD8", "G": "#6CC93E", "E": "#4F9F2B", "Y": YELLOW, "K": "#22283A",
         "X": "#A8FF7A"}
    parts = {"Body": {}, "Glow": {}}
    g = parts["Body"]
    box(g, 0, 0, 0, 21, 15, 1, "N")  # pad
    cx, cy = 6.5, 8.5
    for z in range(2, 23):  # the waisted tower
        t = (z - 2) / 20
        r = round(6 - 4.4 * t + 2.9 * t * t) + 0.3  # whole steps, so the rings stay clean
        r = 5.3 if z > 19 else r  # the flared rim
        disc_z(g, z, z, cx, cy, r, "G" if z in (18, 19) else "D" if z in (2, 8, 13) else "W")
    disc_z(g, 21, 22, cx, cy, 3.8, "K")  # its dark throat
    dx, dy = 16.5, 8.5
    for z in range(2, 11):  # reactor dome
        r = 4.6 if z < 7 else (4.6 ** 2 - (z - 6) ** 2) ** 0.5
        disc_z(g, z, z, dx, dy, r, "E" if z in (2, 6) else "G")
    box(g, 15, 3, 2, 18, 5, 6, "L")  # porch...
    box(g, 16, 3, 2, 17, 3, 5, "K")  # ...and door
    for x in range(22):
        g[(x, 0, 1)] = "Y" if x // 2 % 2 else "K"  # hazard strip along the pad's front
    g = parts["Glow"]
    disc_z(g, 22, 22, cx, cy, 3.8, "X")
    box(g, 15, 3, 7, 18, 4, 7, "X")
    box(g, 16, 8, 11, 17, 9, 12, "X")
    MODELS[name] = finish(name, P, parts, SIZE, merge=True)


SPLIT = {"Gen_Gas": ("Glow",), "Gen_Nuclear": ("Glow",)}

for _name, _builder in (("Gen_Diesel", diesel), ("Gen_Solar", solar), ("Gen_Gas", gas), ("Gen_Nuclear", nuclear)):
    if not globals().get("ONLY") or ONLY == _name:
        _builder()
