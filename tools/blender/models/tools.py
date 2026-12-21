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
FRONT_GRIP = {}  # where a two-handed tool's other hand holds it, in voxels


def hand_axe():
    name = "Tool_HandAxe"
    P = {"W": "#8A5E36", "D": "#5E3E22", "I": "#7C8288", "E": "#B9C0C6"}
    g = {}
    box(g, 0, 0, 0, 0, 0, 10, "W")  # a slim wooden shaft, one voxel thick
    box(g, 0, 0, 0, 0, 0, 0, "D")  # dark butt
    box(g, -1, -1, 8, 1, 1, 10, "I")  # the iron eye, wider than the shaft it wraps...
    box(g, 0, 2, 7, 0, 3, 11, "I")  # ...a thin cheek flaring forward...
    box(g, 0, 4, 6, 0, 4, 12, "E")  # ...and a bright cutting edge
    MODELS[name] = [build(name, g, P, SIZE, center=False)]
    GRIP[name] = (0.5, 0.5, 1.5)  # near the butt: the axe rests on the shoulder from here


def steel_axe():
    name = "Tool_SteelAxe"
    P = {"W": "#6B4428", "G": "#2B2D31", "S": "#A9B1B9", "E": "#E3E8EC", "R": "#B8402E"}
    g = {}
    box(g, 0, 0, 0, 0, 0, 13, "W")  # a longer, darker slim shaft
    box(g, 0, 0, 0, 0, 0, 3, "G")  # rubber grip
    box(g, -1, -1, 11, 1, 1, 13, "S")  # steel eye
    box(g, 0, -2, 11, 0, -2, 13, "R")  # a red-painted poll at the back
    box(g, 0, 2, 10, 0, 3, 14, "S")  # cheek...
    box(g, 0, 4, 9, 0, 5, 15, "S")  # ...a broad bearded blade
    box(g, 0, 6, 8, 0, 6, 16, "E")  # polished edge
    MODELS[name] = [build(name, g, P, SIZE, center=False)]
    GRIP[name] = (0.5, 0.5, 1.5)


def chainsaw():
    name = "Tool_Chainsaw"
    P = {"O": "#E8781E", "K": "#24262A", "B": "#8E959C", "C": "#4A4E54", "W": "#F2F2F2", "T": "#D5DADF"}
    g = {}
    box(g, 0, 0, 0, 1, 1, 3, "K")  # the rear handle (right hand), behind the body
    box(g, -1, -1, 4, 2, 3, 9, "O")  # orange engine body
    box(g, -1, -1, 6, -1, 3, 7, "W")  # a white stripe down each side...
    box(g, 2, -1, 6, 2, 3, 7, "W")
    box(g, -1, 4, 6, 2, 4, 9, "K")  # ...and a black front guard
    for x in (-1, 2):
        box(g, x, -3, 8, x, -2, 9, "K")  # the front handle's posts...
    box(g, -1, -3, 8, 2, -3, 9, "K")  # ...and its bar across the top (left hand)
    box(g, 0, 0, 10, 1, 2, 23, "B")  # the guide bar
    box(g, 0, 3, 10, 1, 3, 23, "C")  # chain along the cutting edge...
    box(g, 0, 0, 24, 1, 3, 24, "C")  # ...and over the tip
    for z in range(11, 24, 2):
        box(g, 0, 4, z, 1, 4, z, "T")  # metal teeth along the cutting edge...
    for y in (0, 2):
        box(g, 0, y, 25, 1, y, 25, "T")  # ...and round the tip
    MODELS[name] = [build(name, g, P, SIZE, center=False)]
    GRIP[name] = (1, 1, 2)  # the rear handle; held with the bar forward and the cutting edge (+y) down
    FRONT_GRIP[name] = (1, -2.5, 9)  # the middle of the front handle's bar


BUILDERS = [hand_axe, steel_axe, chainsaw]
for b in BUILDERS:
    if "ONLY" not in globals() or ONLY in (b.__name__, f"Tool_{b.__name__.title().replace('_', '')}"):
        b()
