"""Warehouse walls in voxel style (v0.5 trial): 3 tiers x 4 kinds, for comparing with the part-and-material walls.
One wall covers one 12-stud tile edge: 24 voxels wide (x), 2 deep (y, front -y), tier height tall (z), voxel SIZE 0.5
studs, so one voxel is half a stud. Openings match BuildingService: window band from 60% of the height, 8 studs tall;
doorway 4 x 7 studs; loading opening 10 wide, 14 tall.
  wood       32 studs: horizontal boards 1.5 studs tall of mixed lengths in four browns, a darker post at each end
  stone      40 studs: grey bricks in running bond, mortar set back a voxel
  industrial 52 studs: corrugated ribs, teal below 8 studs and orange-red above, dark steel at the ends
Loading doors stand open: a sliding barn door slid aside on its rail (wood), a grey roller shutter rolled up (stone),
the same with a hazard strip (industrial). Run after loading tools/blender/voxel.py; MODELS maps "Wall_<tier>_<kind>" to its part objects.
"""
SIZE = 0.5
W = 24  # voxels across one tile
HEIGHT = {"wood": 64, "stone": 80, "industrial": 104}  # voxels: 32, 40, 52 studs
KINDS = ("solid", "window", "doorway", "loading")
MODELS = {}

P = {
    # wood
    "a": "#6B4429", "b": "#82552F", "c": "#996A3D", "d": "#B07F4E", "e": "#4A2F1D",
    # stone
    "s": "#7E8794", "t": "#8E97A4", "u": "#6F7885", "m": "#B9BEC6",
    # industrial
    "o": "#D9703C", "p": "#C2602F", "q": "#3F8C86", "r": "#337873", "k": "#3B3733",
    # shared details
    "g": "#9CC3D4", "f": "#3E4C59", "h": "#E3A512", "x": "#2B2B2B", "w": "#A9AEB5", "v": "#8D9299",
}


def _hash(*n):
    """A small repeatable pseudo-random number from integers (no random module, so every run builds the same)."""
    h = 0x9E3779B9
    for v in n:
        h = (h ^ ((v + 0x7F4A7C15) * 0x85EBCA6B)) & 0xFFFFFFFF
        h = ((h ^ (h >> 13)) * 0xC2B2AE35) & 0xFFFFFFFF  # mix well, so neighbouring rows don't line up
    return h ^ (h >> 16)


def wood(x, y, z):
    if x in (0, W - 1):
        return "e"  # corner posts
    row = z // 3
    if z % 3 == 2 and y == 0:
        return None  # a shadow line between board rows
    # boards of 8..16 voxels (4..8 studs), joints moved along each row
    start, i = -(_hash(row) % 12), 0
    while True:
        length = 8 + _hash(row, i) % 9
        if x < start + length:
            return "abcd"[_hash(row, i, 7) % 4]
        start += length
        i += 1


def stone(x, y, z):
    course = z // 3
    if z % 3 == 2 or (x + 2 * (course % 2)) % 4 == 3:
        return None if y == 0 else "m"  # mortar, a voxel behind the brick face
    return "stu"[_hash(course, (x + 2 * (course % 2)) // 4) % 3]


def industrial(x, y, z):
    if x in (0, W - 1):
        return "k"  # steel columns
    if x % 2 == 1 and y == 0:
        return None  # corrugation: ribs on even columns stand a voxel proud
    band = z < 16
    rib = x % 2 == 0
    return ("q" if rib else "r") if band else ("o" if rib else "p")


SKIN = {"wood": wood, "stone": stone, "industrial": industrial}


def opening(kind, tier):
    """The hole a wall kind leaves, as (x0, x1, z0, z1) inclusive, or None for a solid wall."""
    H = HEIGHT[tier]
    if kind == "window":
        sill = round(H * 0.6)
        return 1, W - 2, sill, sill + 15
    if kind == "doorway":
        return 8, 15, 0, 13
    if kind == "loading":
        return 2, 21, 0, 27
    return None


def wall(tier, kind):
    name = f"Wall_{tier}_{kind}"
    H = HEIGHT[tier]
    body, detail = {}, {}
    hole = opening(kind, tier)
    skin = SKIN[tier]
    for x in range(W):
        for y in range(2):
            for z in range(H):
                if hole and hole[0] <= x <= hole[1] and hole[2] <= z <= hole[3]:
                    continue
                c = skin(x, y, z)
                if c:
                    body[(x, y, z)] = c
    if kind == "window":
        x0, x1, z0, z1 = hole
        for x in range(x0, x1 + 1):
            for z in range(z0, z1 + 1):
                edge = x in (x0, x1) or z in (z0, z1) or (x - x0) % 6 == 0 or (z - z0) % 5 == 0
                detail[(x, 1, z)] = "f" if edge else "g"  # steel glazing bars, pale glass panes
        for x in range(x0 - 1, x1 + 2):
            detail[(x, -1, z0 - 1)] = "w"  # sill sticking out in front
    elif kind == "doorway":
        x0, x1, z0, z1 = hole
        for z in range(0, z1 + 2):
            detail[(x0 - 1, -1, z)] = detail[(x1 + 1, -1, z)] = "f"
        for x in range(x0 - 1, x1 + 2):
            detail[(x, -1, z1 + 1)] = "f"
    elif kind == "loading":
        x0, x1, z0, z1 = hole
        if tier == "wood":  # barn door slid to the left over the wall, on a dark rail
            for x in range(x0 - 1, x1 + 2):
                detail[(x, -1, z1 + 2)] = "x"
            for x in range(x0, x0 + 11):
                for z in range(0, z1 + 1):
                    detail[(x, -1, z)] = "e" if x in (x0, x0 + 10) or z in (0, z1) or x - x0 == round((z / z1) * 10) else "c"
        else:  # roller shutter rolled up (the loading door stands open), a housing box on top
            bottom = z1 - 5  # the raised shutter's lower edge: the opening below it is clear to walk through
            for x in range(x0, x1 + 1):
                for z in range(bottom, z1 + 1):
                    slat = "w" if (z // 2) % 2 else "v"
                    if tier == "industrial" and z == bottom:
                        slat = "h" if (x // 2) % 2 else "x"  # hazard strip along the shutter's edge
                    detail[(x, 1, z)] = slat
                detail[(x, -1, z1 + 1)] = detail[(x, -1, z1 + 2)] = "f"
    MODELS[name] = finish(name, P, {"Body": body, "Detail": detail}, SIZE, merge=True)  # flat walls: merge faces


for _tier in HEIGHT:
    for _kind in KINDS:
        wall(_tier, _kind)
