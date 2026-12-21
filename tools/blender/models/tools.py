"""Tree-cutting tools, one per tier (Config items axe_hand, axe_steel, chainsaw; design doc: Hand Axe -> Steel Axe
-> Chainsaw). Each is one mesh, used as the Tool's Handle. Same rules as the trees and animals: voxel SIZE 0.25,
flat colours, one colour per piece, no single-voxel trim, at most about 6 colours each.
Grid: the shaft runs up z (Roblox +Y), the blade or bar faces +y (Roblox +Z), x across (centred on x = 0).
GRIP[name] is where the hand holds, in voxels from the grid origin; tools/README steps turn it into the Tool's Grip.
Run after loading tools/blender/voxel.py (box, build). Set ONLY = "<model name>" to build one.
"""
SIZE = 0.25
MODELS = {}
GRIP = {}


def hand_axe():
    name = "Tool_HandAxe"
    P = {"W": "#8A5E36", "D": "#5E3E22", "I": "#7C8288", "E": "#B9C0C6"}
    g = {}
    box(g, 0, 0, 0, 1, 1, 11, "W")  # a plain wooden shaft, 2 x 2 x 12
    box(g, 0, 0, 0, 1, 1, 0, "D")  # dark butt
    box(g, 0, -1, 8, 1, 3, 10, "I")  # the iron head round the shaft's top...
    box(g, 0, 4, 7, 1, 4, 11, "I")  # ...flaring to the blade
    box(g, 0, 5, 7, 1, 5, 11, "E")  # a bright cutting edge, the full height of the blade
    MODELS[name] = [build(name, g, P, SIZE, center=False)]
    GRIP[name] = (1, 1, 2.5)


def steel_axe():
    name = "Tool_SteelAxe"
    P = {"W": "#6B4428", "G": "#2B2D31", "S": "#A9B1B9", "E": "#E3E8EC", "R": "#B8402E"}
    g = {}
    box(g, 0, 0, 0, 1, 1, 14, "W")  # a longer, darker shaft
    box(g, 0, 0, 0, 1, 1, 3, "G")  # rubber grip
    box(g, 0, -2, 10, 1, 3, 13, "S")  # steel head, with a poll at the back
    box(g, 0, 4, 9, 1, 5, 14, "S")  # a broad bearded blade
    box(g, 0, 6, 8, 1, 6, 15, "E")  # polished edge
    box(g, 0, -2, 12, 1, -2, 13, "R")  # a red-painted poll
    MODELS[name] = [build(name, g, P, SIZE, center=False)]
    GRIP[name] = (1, 1, 2)


def chainsaw():
    name = "Tool_Chainsaw"
    P = {"O": "#E8781E", "K": "#24262A", "B": "#8E959C", "C": "#4A4E54", "W": "#F2F2F2"}
    g = {}
    box(g, 0, 0, 0, 1, 1, 3, "K")  # the rear handle, held like an axe shaft
    box(g, -1, -1, 4, 2, 3, 9, "O")  # orange engine body
    box(g, -1, -1, 6, -1, 3, 7, "W")  # a white stripe down each side...
    box(g, 2, -1, 6, 2, 3, 7, "W")
    box(g, -1, 4, 6, 2, 4, 9, "K")  # ...and a black front guard
    box(g, 0, 0, 10, 1, 2, 23, "B")  # the guide bar, straight up
    box(g, 0, 3, 10, 1, 3, 23, "C")  # chain up the cutting (front) edge...
    box(g, 0, 0, 24, 1, 3, 24, "C")  # ...and over the tip
    MODELS[name] = [build(name, g, P, SIZE, center=False)]
    GRIP[name] = (1, 1, 2)


BUILDERS = [hand_axe, steel_axe, chainsaw]
for b in BUILDERS:
    if "ONLY" not in globals() or ONLY in (b.__name__, f"Tool_{b.__name__.title().replace('_', '')}"):
        b()
