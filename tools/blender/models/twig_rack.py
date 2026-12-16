"""Tier 1 rack: TwigServerRack. 12 wide (x -6..5), 8 deep (y -4..3), 24 tall (z 0..23); front faces -y.
Empty: players place their own server on the shelf. Flat colours only; Roblox does the shading.
Run through the Blender MCP execute tool after loading tools/blender/voxel.py:
    exec(open(r".../tools/blender/voxel.py").read()); exec(open(r".../tools/blender/models/twig_rack.py").read())
"""
NAME, SIZE = "TwigServerRack", 0.25
PALETTE = {"B": "#8B5B3C", "C": "#A8754C", "D": "#E6C18A"}  # wood, shelf wood, twine

X0, X1, Y0, Y1, TOP = -6, 5, -4, 3, 23
POSTS = [(x, y) for x in (X0, X1 - 1) for y in (Y0, Y1 - 1)]  # each post is 2x2, anchored at its low corner
SHELF_Z = 11


def line(g, a, b, c):
    """Stepped diagonal, two voxels tall so the steps join into one branch instead of loose dots."""
    n = max(abs(b[i] - a[i]) for i in range(3)) or 1
    for t in range(n + 1):
        x, y, z = (round(a[i] + (b[i] - a[i]) * t / n) for i in range(3))
        g[(x, y, z)] = g[(x, y, z + 1)] = c


def ring(g, z, c):
    """Beams joining the four posts at height z."""
    box(g, X0 + 2, Y0, z, X1 - 2, Y0, z, c)
    box(g, X0 + 2, Y1, z, X1 - 2, Y1, z, c)
    box(g, X0, Y0 + 2, z, X0, Y1 - 2, z, c)
    box(g, X1, Y0 + 2, z, X1, Y1 - 2, z, c)


parts = {}

g = parts["Posts"] = {}
for px, py in POSTS:
    box(g, px, py, 0, px + 1, py + 1, TOP, "B")

g = parts["Frame"] = {}
ring(g, 1, "B")
ring(g, TOP - 1, "B")
for x in (-3, 2):  # two crossbars on top
    box(g, x, Y0, TOP, x, Y1, TOP, "B")
line(g, (X0 + 2, Y1, 2), (X1 - 2, Y1, SHELF_Z - 2), "B")  # one X on the back; front and sides stay open
line(g, (X1 - 2, Y1, 2), (X0 + 2, Y1, SHELF_Z - 2), "B")

g = parts["Shelf"] = {}
box(g, X0 + 2, Y0, SHELF_Z, X1 - 2, Y1, SHELF_Z, "C")
box(g, X0, Y0 + 2, SHELF_Z, X0, Y1 - 2, SHELF_Z, "C")
box(g, X1, Y0 + 2, SHELF_Z, X1, Y1 - 2, SHELF_Z, "C")

g = parts["Bindings"] = {}
for px, py in POSTS:
    for z in (1, SHELF_Z, TOP - 1):
        box(g, px, py, z, px + 1, py + 1, z, "D")

# a voxel belongs to the last part that set it, so parts never overlap
seen = {}
for pname, pg in parts.items():
    for v in pg:
        seen[v] = pname
for pname, pg in parts.items():
    for v in [v for v in pg if seen[v] != pname]:
        del pg[v]

objs = [build(f"{NAME}_{p}", pg, PALETTE, SIZE, center=False) for p, pg in parts.items() if pg]
