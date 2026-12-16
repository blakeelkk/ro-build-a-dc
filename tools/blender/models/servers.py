"""Server models, tiers 1-5. Feet at z=0, centred on x=0,y=0, front facing -y. Flat colours only.
Sizes (width x depth x height in voxels) follow the build prompts: Basic 24x24x12, Blade 24x22x16,
GPU Cluster 26x24x20, AI Supercomputer 26x24x26, Quantum Core 28x26x28.
Tiers 4 and 5 put their main cyan glow in a "Glow" part, exported as its own mesh to set to Neon in Roblox.
Run after loading tools/blender/voxel.py; set ONLY = "<model name>" first to build one model, else all five.
Then export_all("C:/.../assets/models", MODELS, SPLIT) writes one FBX per model.
"""
SIZE = 0.25
MODELS = {}
SPLIT = {"AI_Supercomputer_4": ("Glow",), "Quantum_Core_5": ("Glow",)}


def carve(g, x0, y0, z0, x1, y1, z1):
    for v in [v for v in g if x0 <= v[0] <= x1 and y0 <= v[1] <= y1 and z0 <= v[2] <= z1]:
        del g[v]


def feet(g, X0, X1, Y0, Y1, size, height, c):
    """Four square feet, inset one voxel from the corners."""
    for x in (X0 + 1, X1 - size):
        for y in (Y0 + 1, Y1 - size):
            box(g, x, y, 0, x + size - 1, y + size - 1, height - 1, c)


def slats(g, x0, y0, z0, x1, y1, z1, on, off, axis=2):
    """A vent or fin block: alternating colours along x (0), y (1) or z (2)."""
    fill(g, x0, y0, z0, x1, y1, z1, lambda *v: on if v[axis] % 2 else off)


def basic1():
    name, X0, X1, Y0, Y1, H = "Basic_1", -12, 11, -12, 11, 12
    P = {"A": "#D0D3D4", "B": "#B2B5B7", "C": "#1A1C1E", "D": "#F4C430", "E": "#E03C31", "F": "#8A8D90"}
    parts = {k: {} for k in ("Chassis", "FrontSlot", "IndicatorLights")}
    g = parts["Chassis"]
    box(g, X0, Y0, 1, X1, Y1, H - 1, "A")
    box(g, X0 + 1, Y0 + 1, 0, X1 - 1, Y1 - 1, 0, "F")  # recessed base rim
    for x in (X0, X1):  # seam round the lower band
        box(g, x, Y0, 4, x, Y1, 4, "B")
    for y in (Y0, Y1):
        box(g, X0, y, 4, X1, y, 4, "B")
    box(parts["FrontSlot"], -9, Y0 + 2, H - 1, 5, Y0 + 2, H - 1, "C")  # dark slot on the top, near the front
    g = parts["IndicatorLights"]
    g[(7, Y0 + 2, H - 1)] = "D"
    box(g, 9, Y0 + 2, H - 1, 10, Y0 + 2, H - 1, "E")
    MODELS[name] = finish(name, P, parts, SIZE)


def blade2():
    name, X0, X1, Y0, Y1, H = "Blade_2", -12, 11, -11, 10, 16
    P = {"A": "#CFD2D5", "B": "#9AA0A6", "C": "#5F6368", "D": "#202124", "E": "#4285F4", "F": "#FBBC05",
         "G": "#EA4335", "H": "#A5A8AB", "I": "#70757A"}
    parts = {k: {} for k in ("Chassis", "BladeArray", "SideHandles", "RearPorts")}
    g = parts["Chassis"]
    box(g, X0 + 1, Y0, 1, X1 - 1, Y1, H - 1, "A")
    box(g, X0 + 2, Y0 + 1, 0, X1 - 2, Y1 - 1, 0, "B")
    box(g, X0 + 1, Y0, 1, X1 - 1, Y0, 1, "B")  # front border
    box(g, X0 + 1, Y0, H - 1, X1 - 1, Y0, H - 1, "B")
    for x in (X0 + 1, X1 - 1):
        box(g, x, Y0, 1, x, Y0, H - 1, "B")
        box(g, x, Y0 + 3, 3, x, Y1 - 3, 3, "B")  # outlined side panel
        box(g, x, Y0 + 3, 13, x, Y1 - 3, 13, "B")
        box(g, x, Y0 + 3, 3, x, Y0 + 3, 13, "B")
        box(g, x, Y1 - 3, 3, x, Y1 - 3, 13, "B")
        for y in range(Y1 - 8, Y1 - 3, 2):  # vent dots
            for z in (5, 7):
                g[(x, y, z)] = "D"
    for x0, y in ((-10, Y0 + 2), (6, Y0 + 2)):  # vent marks on the top
        box(g, x0, y, H - 1, x0 + 3, y, H - 1, "B")
    g = parts["BladeArray"]
    box(g, -10, Y0, 2, 9, Y0, 14, "D")  # dark bay
    for i in range(10):
        x = -10 + 2 * i
        box(g, x, Y0, 3, x, Y0, 13, "C")
        g[(x, Y0, 12)] = "GFE"[i % 3]  # status light
        g[(x, Y0, 4)] = "B"  # pull tab
    g = parts["SideHandles"]
    for x in (X0, X1):  # rack ears with handles
        box(g, x, Y0, 2, x, Y0 + 1, 14, "H")
        box(g, x, Y0 - 1, 6, x, Y0 - 1, 10, "H")
    for x in (X0 + 1, X1 - 1):
        for y0 in (-6, 2):
            box(g, x, y0, 10, x, y0 + 3, 11, "C")
    g = parts["RearPorts"]
    slats(g, -9, Y1, 10, -1, Y1, 12, "I", "D")
    slats(g, 3, Y1, 10, 9, Y1, 12, "D", "I", 0)
    box(g, -9, Y1, 4, -7, Y1, 6, "D")  # power inlet
    box(g, -5, Y1, 4, -4, Y1, 5, "D")
    for x0 in (3, 7):
        slats(g, x0, Y1, 3, x0 + 2, Y1, 6, "D", "I", 0)
    MODELS[name] = finish(name, P, parts, SIZE)


def gpu3():
    name, X0, X1, Y0, Y1, H = "GPU_Cluster_3", -13, 12, -12, 11, 20
    P = {"A": "#4A5158", "B": "#343A40", "C": "#212529", "D": "#40A4FF", "E": "#7E868C", "F": "#A0AAB2",
         "G": "#5A626A", "H": "#1B1E21"}
    parts = {k: {} for k in ("MainCase", "FanArray", "Heatsinks", "Conduits", "RearI_O")}
    g = parts["MainCase"]
    box(g, X0, Y0, 2, X1, Y1, H - 1, "A")
    feet(g, X0, X1, Y0, Y1, 3, 2, "H")
    box(g, X0 + 2, Y0, 3, X1 - 2, Y0, H - 2, "B")  # front bay
    for x in (X0, X1 - 1):  # corner brackets
        for z in (2, H - 2):
            box(g, x, Y0, z, x + 1, Y0, z + 1, "F")
    for x in (X0 + 1, X1 - 1):  # top panel outline
        box(g, x, Y0 + 1, H - 1, x, Y1 - 1, H - 1, "G")
    g = parts["FanArray"]
    for x0 in (-11, -4):
        for z0 in (4, 11):
            box(g, x0, Y0, z0, x0 + 5, Y0, z0 + 5, "C")
            for dx, dz in ((0, 0), (5, 0), (0, 5), (5, 5)):
                g[(x0 + dx, Y0, z0 + dz)] = "G"  # frame corners
            box(g, x0 + 2, Y0, z0 + 2, x0 + 3, Y0, z0 + 3, "D")  # hub
    slats(parts["Heatsinks"], 3, Y0, 4, 7, Y0, 9, "E", "C", 0)
    slats(parts["Heatsinks"], 3, Y0, 11, 7, Y0, 16, "E", "C", 0)
    g = parts["Conduits"]
    for z in (15, 13):
        g[(9, Y0, z)] = "D"  # status lights
    box(g, 9, Y0, 5, 9, Y0, 6, "G")
    for x in (X0, X1):  # front handles
        box(g, x, Y0 - 1, 6, x, Y0 - 1, 15, "F")
    box(g, X1, Y0 + 4, 7, X1, Y0 + 10, 7, "G")  # pipe on the side
    box(g, X1, Y0 + 10, 7, X1, Y0 + 10, 13, "G")
    box(g, X1, Y0 + 3, 13, X1, Y0 + 4, 14, "E")
    slats(g, X1, Y1 - 8, 4, X1, Y1 - 3, 10, "C", "A")
    box(g, X0, Y0 + 3, 8, X0, Y0 + 3, 14, "F")  # side grab handle
    g = parts["RearI_O"]
    box(g, -10, Y1, 4, -6, Y1, 7, "C")  # power inlet
    box(g, -9, Y1, 5, -7, Y1, 6, "H")
    box(g, -4, Y1, 4, -3, Y1, 6, "C")
    slats(g, -8, Y1, 11, -3, Y1, 16, "C", "A")
    slats(g, 1, Y1, 11, 6, Y1, 16, "A", "C", 0)
    for z in (13, 16):
        box(g, 9, Y1, z, 10, Y1, z + 1, "C")
    for x0 in (2, 5, 8):
        box(g, x0, Y1, 5, x0 + 1, Y1, 5, "C")
    MODELS[name] = finish(name, P, parts, SIZE)


def ai4():
    name, X0, X1, Y0, Y1, H = "AI_Supercomputer_4", -13, 12, -12, 11, 26
    P = {"A": "#3C4249", "B": "#2D3136", "C": "#1E2124", "D": "#00E5FF", "E": "#6C757D", "F": "#A1A8B0",
         "G": "#545B62", "H": "#00838F", "I": "#25282C"}
    parts = {k: {} for k in ("Chassis", "AI_Nodes", "CoolingVent", "Pipes_Conduits", "RearModule", "Glow")}
    g = parts["Chassis"]
    box(g, X0, Y0, 2, X1, Y1, H - 1, "A")
    feet(g, X0, X1, Y0, Y1, 3, 2, "I")
    box(g, X0 + 1, Y0, 3, X1 - 1, Y0, H - 2, "B")  # front bay
    for x in range(-11, 12, 2):  # ribbed top with a plate
        box(g, x, Y0 + 2, H - 1, x, Y1 - 2, H - 1, "E")
    box(g, -6, Y0 + 5, H - 1, 4, Y1 - 5, H - 1, "F")
    g = parts["AI_Nodes"]
    for x0 in (-11, -3):  # two fans
        box(g, x0, Y0, 15, x0 + 6, Y0, 21, "C")
        line(g, (x0 + 1, Y0, 16), (x0 + 5, Y0, 20), "E")
        line(g, (x0 + 5, Y0, 16), (x0 + 1, Y0, 20), "E")
        g[(x0 + 3, Y0, 18)] = "F"
    slats(g, -11, Y0, 12, 3, Y0, 12, "E", "C", 0)  # port row
    for x0 in (-11, -4):  # drive trays
        for z0 in (4, 8):
            box(g, x0, Y0, z0, x0 + 5, Y0, z0 + 2, "E")
            box(g, x0 + 1, Y0, z0 + 1, x0 + 4, Y0, z0 + 1, "C")
    box(g, 5, Y0, 4, 11, Y0, 23, "H")  # cyan backing column
    g = parts["CoolingVent"]
    slats(g, X1, Y1 - 9, 15, X1, Y1 - 3, 22, "E", "C", 1)  # fin block on the side
    slats(g, X1, Y1 - 10, 4, X1, Y1 - 3, 9, "E", "C")  # lower grille
    g = parts["Pipes_Conduits"]
    box(g, X1, Y0 + 4, 19, X1, Y1 - 10, 19, "G")  # S-shaped pipe on the side
    box(g, X1, Y0 + 4, 7, X1, Y0 + 4, 19, "G")
    box(g, X1, Y0 + 4, 7, X1, Y0 + 8, 7, "G")
    box(g, X0, Y0 + 6, 9, X0, Y0 + 6, 18, "F")  # handle on the other side
    for z in (9, 18):
        g[(X0, Y0 + 5, z)] = "F"
    g = parts["RearModule"]
    for z0 in (4, 10, 18):  # power inlets
        box(g, -10, Y1, z0, -6, Y1, z0 + 3, "C")
        box(g, -9, Y1, z0 + 1, -7, Y1, z0 + 2, "I")
    slats(g, -3, Y1, 15, 3, Y1, 22, "C", "E")
    slats(g, 5, Y1, 15, 10, Y1, 22, "C", "E")
    slats(g, 5, Y1, 4, 10, Y1, 12, "E", "C", 0)  # expansion cards
    for x0 in (-3, 0):
        box(g, x0, Y1, 6, x0 + 1, Y1, 7, "C")
    g = parts["Glow"]
    box(g, 6, Y0, 21, 10, Y0, 22, "D")
    for z in (17, 15):
        box(g, 6, Y0, z, 7, Y0, z, "D")
    box(g, 10, Y0, 5, 10, Y0, 14, "D")
    box(g, 6, Y0, 6, 7, Y0, 7, "D")
    for z in (H - 3, 4):  # accents on the side, front corner
        box(g, X1, Y0 + 2, z, X1, Y0 + 4, z, "D")
    for x in (X1 - 6, X1 - 4, X1 - 2):
        box(g, x, Y0 + 1, H - 1, x, Y0 + 2, H - 1, "D")
    MODELS[name] = finish(name, P, parts, SIZE)


def quantum5():
    name, X0, X1, Y0, Y1, H = "Quantum_Core_5", -14, 13, -13, 12, 28
    P = {"A": "#2C3238", "B": "#1B1F23", "C": "#00F0FF", "D": "#48D1E0", "E": "#727D86", "F": "#A4B0BA",
         "G": "#525C65", "H": "#008B9B", "I": "#14171A"}
    parts = {k: {} for k in ("Chassis", "CoreShield_Window", "CryoPipes", "PowerDistribution", "QuantumCore", "Glow")}
    g = parts["Chassis"]
    box(g, X0, Y0, 3, X1, Y1, H - 1, "A")
    feet(g, X0, X1, Y0, Y1, 4, 3, "I")
    for z in (7, H - 6):  # braces round the body
        for y in (Y0, Y1):
            box(g, X0, y, z, X1, y, z, "E")
        for x in (X0, X1):
            box(g, x, Y0, z, x, Y1, z, "E")
    box(g, -8, Y0 + 4, H - 1, 7, Y1 - 4, H - 1, "E")  # top plates
    box(g, -4, Y0 + 6, H - 1, 3, Y0 + 10, H - 1, "F")
    box(g, -4, Y1 - 9, H - 1, 3, Y1 - 6, H - 1, "F")
    carve(g, -7, Y0, 9, 6, Y0 + 3, 21)  # the core window
    g = parts["CoreShield_Window"]
    box(g, -8, Y0, 8, 7, Y0 + 4, 22, "B")  # dark recess walls
    carve(g, -7, Y0, 9, 6, Y0 + 3, 21)
    box(g, -7, Y0 + 4, 9, 6, Y0 + 4, 21, "H")  # glowing backing
    for z in (8, 22):  # window frame
        box(g, -9, Y0, z, 8, Y0, z, "F")
    for x in (-9, 8):
        box(g, x, Y0, 8, x, Y0, 22, "F")
    g = parts["QuantumCore"]
    for z in range(11, 20):  # the crystal, in the medium cyan; its bright core is in Glow
        w = 3 - abs(z - 15) // 2
        box(g, -1 - w, Y0 + 3, z, w, Y0 + 3, z, "D")
    g = parts["Glow"]
    for z in range(12, 19):
        w = 2 - abs(z - 15) // 2
        box(g, -1 - w, Y0 + 2, z, w, Y0 + 2, z, "C")
    box(g, -1, Y0 + 2, 10, 0, Y0 + 2, 10, "C")
    box(g, -1, Y0 + 2, 20, 0, Y0 + 2, 20, "C")
    for x0 in (X0 + 2, X1 - 3):  # corner lights and top and bottom bars
        for z0 in (4, H - 4):
            box(g, x0, Y0, z0, x0 + 1, Y0, z0 + 1, "C")
    box(g, -3, Y0, H - 3, 2, Y0, H - 3, "C")
    box(g, -3, Y0, 5, 2, Y0, 5, "C")
    for x in (X0, X1):
        box(g, x, Y0 + 2, 14, x, Y0 + 2, 16, "C")
    g = parts["CryoPipes"]
    for x in (X0, X1):  # both sides: intake, two heat sinks and pipes between them
        box(g, x, Y0 + 2, 11, x, Y0 + 6, 19, "E")
        slats(g, x, Y0 + 3, 12, x, Y0 + 5, 18, "D", "E")
        slats(g, x, 2, 16, x, 8, 21, "F", "B")
        slats(g, x, 2, 9, x, 8, 14, "F", "B")
        box(g, x, Y0 + 7, 15, x, -2, 15, "G")
        box(g, x, -2, 11, x, -2, 19, "G")
        box(g, x, -2, 19, x, 1, 19, "G")
        box(g, x, -2, 11, x, 1, 11, "G")
    g = parts["PowerDistribution"]
    for x0, z0 in ((-11, 18), (-11, 6)):  # modules
        box(g, x0, Y1, z0, x0 + 4, Y1, z0 + 4, "F")
        slats(g, x0 + 1, Y1, z0 + 1, x0 + 3, Y1, z0 + 3, "B", "F")
    for x0 in (-2, 3):  # capsules
        box(g, x0, Y1, 17, x0 + 2, Y1, 22, "E")
    box(g, 3, Y1, 6, 8, Y1, 10, "I")
    for x in (4, 6):
        g[(x, Y1, 9)] = g[(x, Y1, 7)] = "G"
    box(g, -6, Y1, 20, -3, Y1, 20, "G")  # pipes between them
    box(g, -9, Y1, 11, -9, Y1, 17, "G")
    box(g, -6, Y1, 8, 2, Y1, 8, "G")
    box(g, 0, Y1, 8, 0, Y1, 16, "G")
    MODELS[name] = finish(name, P, parts, SIZE)


for _name, _builder in (("Basic_1", basic1), ("Blade_2", blade2), ("GPU_Cluster_3", gpu3),
                        ("AI_Supercomputer_4", ai4), ("Quantum_Core_5", quantum5)):
    if not globals().get("ONLY") or ONLY == _name:
        _builder()
