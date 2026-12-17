"""Rack coolers, one per Cooling item. Each is stretched in Roblox into its mount box (PlotService.coolerBoxes),
so the grid's proportions roughly match that box: Blender x -> Roblox X, z -> Y, y -> Z (front -y faces -Z).
The gallery had no coolers (2026-12-18), so the looks come from retro and futuristic tech, in our style:
voxel SIZE 0.25, flat colours, no outlines.
Run after loading tools/blender/voxel.py and racks.py's helpers (fill, finish, export_all).
Set ONLY = "<model name>" first to build one model; else all four.
"""
SIZE = 0.25
MODELS = {}


def box_fan():
    """Box Fan (top of the rack, blowing up): a beige square frame, a grey grille over pale blades, dark hub."""
    name = "Cooler_BoxFan"
    P = {"A": "#D9CFB4", "B": "#B8AC8C", "C": "#8A8F96", "D": "#B9DDF0", "E": "#2B2F35", "F": "#E8E2D0"}
    parts = {k: {} for k in ("Frame", "Blades", "Grille")}
    g = parts["Frame"]
    box(g, 0, 0, 0, 13, 13, 4, "A")
    for v in [v for v in g if 1 <= v[0] <= 12 and 1 <= v[1] <= 12 and v[2] >= 1]:
        del g[v]  # hollow: the floor stays as the base plate
    for x, y in ((0, 0), (13, 0), (0, 13), (13, 13)):
        box(g, x, y, 0, x, y, 4, "B")  # darker corners
    box(g, 0, 0, 4, 13, 0, 4, "F")  # pale top lip on the front edge
    g = parts["Blades"]
    cx, cy = 6.5, 6.5
    for x in range(1, 13):
        for y in range(1, 13):
            dx, dy = x - cx, y - cy
            r = (dx * dx + dy * dy) ** 0.5
            if r < 1.6:
                g[(x, y, 3)] = "E"  # hub
            elif r < 5.6 and (dx > 0) == (dy > 0) and abs(abs(dx) - abs(dy)) < 2.5:
                g[(x, y, 3)] = "D"  # two blades on one diagonal...
            elif r < 5.6 and (dx > 0) != (dy > 0) and abs(abs(dx) - abs(dy)) < 1.5:
                g[(x, y, 3)] = "D"  # ...and two thinner on the other
    g = parts["Grille"]
    for i in (2, 6, 10):
        box(g, i, 1, 4, i + 1, 12, 4, "C")  # three bars across the top, blades showing between
    MODELS[name] = finish(name, P, parts, SIZE)


def air_conditioner():
    """Air Conditioner (side of the rack, facing out along +x): a retro beige box, horizontal grille slats,
    a dark intake, a small panel with a red and a green button."""
    name = "Cooler_AirConditioner"
    P = {"A": "#E3D6B2", "B": "#C9BA92", "C": "#9E9270", "D": "#3A3D42", "E": "#5C6168", "F": "#D04A3A",
         "G": "#5DBB63"}
    parts = {k: {} for k in ("Case", "Grille", "Panel")}
    g = parts["Case"]
    box(g, 0, 0, 0, 3, 15, 11, "A")
    box(g, 0, 0, 0, 3, 15, 0, "C")  # base
    box(g, 0, 0, 11, 3, 15, 11, "B")  # lid
    g = parts["Grille"]
    for z in range(5, 11, 2):
        box(g, 4, 1, z, 4, 10, z, "E")  # slats on the outer face
    box(g, 4, 1, 1, 4, 10, 3, "D")  # intake
    g = parts["Panel"]
    box(g, 4, 12, 2, 4, 14, 10, "B")
    g[(4, 13, 8)] = "F"
    g[(4, 13, 6)] = "G"
    box(g, 4, 13, 3, 4, 13, 4, "C")  # dial
    MODELS[name] = finish(name, P, parts, SIZE)


def immersion_tank():
    """Immersion Tank (behind the rack; the rack is towards -y): a dark steel tank on feet, a cyan coolant
    window facing out (+y), bands, a pump on top and two pipes running to the rack."""
    name = "Cooler_ImmersionTank"
    P = {"A": "#1E2A33", "B": "#2E3D49", "C": "#4A5B68", "D": "#8C9BA6", "E": "#00B9CE", "F": "#55F5FF",
         "G": "#14191E"}
    parts = {k: {} for k in ("Tank", "Pipes", "Coolant")}
    g = parts["Tank"]
    box(g, 1, 3, 1, 15, 11, 11, "B")
    for z in (3, 9):
        box(g, 1, 3, z, 15, 11, z, "C")  # steel bands
    for x in (1, 15):
        box(g, x, 3, 0, x, 3, 0, "G")  # feet
        box(g, x, 11, 0, x, 11, 0, "G")
    box(g, 5, 6, 12, 10, 9, 13, "A")  # pump on top
    box(g, 7, 7, 14, 8, 8, 14, "D")
    g = parts["Pipes"]
    for x in (3, 13):
        box(g, x, 0, 6, x, 2, 6, "D")  # out of the tank's rack side, into the rack
        box(g, x, 0, 6, x, 0, 9, "D")
    box(g, 9, 0, 13, 9, 5, 13, "C")  # pump line to the rack
    g = parts["Coolant"]
    box(g, 3, 12, 4, 13, 12, 8, "E")  # window on the outer face
    box(g, 4, 12, 7, 12, 12, 7, "F")  # bright surface line
    MODELS[name] = finish(name, P, parts, SIZE)


def liquid_loop():
    """Liquid Cooling (one side of the rack, outer face +x): a gaming-PC coolant loop, dark fittings and
    brackets holding glowing tubes that run up, across and back down. The tubes are their own Glow mesh,
    set to Neon in Roblox."""
    name = "Cooler_LiquidLoop"
    P = {"A": "#1B1F23", "B": "#2C3238", "C": "#727D86", "D": "#00E5FF", "E": "#7DF9FF"}
    parts = {k: {} for k in ("Brackets", "Glow")}
    g = parts["Glow"]
    for y in (2, 7, 12, 17):
        box(g, 1, y, 1, 1, y, 21, "D")  # four vertical runs
    for y0, y1, z in ((2, 7, 21), (12, 17, 21), (7, 12, 1)):
        box(g, 1, y0, z, 1, y1, z, "D")  # joined into one snaking loop
    for y in (2, 7, 12, 17):
        g[(1, y, 11)] = "E"  # bright flow marks
    g = parts["Brackets"]
    for y in (2, 7, 12, 17):
        for z in (1, 6, 16, 21):
            box(g, 0, y, z, 0, y, z, "A")  # clips against the rack
        box(g, 2, y, 0, 2, y, 0, "C")  # fittings at the bottom
    box(g, 2, 8, 9, 2, 11, 13, "B")  # reservoir block in the middle
    box(g, 2, 9, 10, 2, 10, 12, "D")
    MODELS[name] = finish(name, P, parts, SIZE)


SPLIT = {"Cooler_LiquidLoop": ("Glow",), "Cooler_ImmersionTank": ("Coolant",)}  # own meshes, so Roblox can set them to Neon

for _name, _builder in (("Cooler_BoxFan", box_fan), ("Cooler_AirConditioner", air_conditioner),
                        ("Cooler_ImmersionTank", immersion_tank), ("Cooler_LiquidLoop", liquid_loop)):
    if not globals().get("ONLY") or ONLY == _name:
        _builder()
