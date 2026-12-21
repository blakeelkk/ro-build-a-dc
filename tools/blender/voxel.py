"""Voxel model helper for Blender 5.x, meant to be run through the Blender MCP execute tool.

    exec(open(r"C:/Users/Blake/Documents/RobloxGames/BuildADC/tools/blender/voxel.py").read())
    g = {}
    box(g, 0, 0, 0, 5, 3, 7, "B")             # inclusive corners, palette key
    layers(g, ["..RR..", ".RRRR."], z=8)      # one string per row (y), one char per voxel (x)
    mirror_x(g, 12)                           # copy x -> 11 - x for symmetric models
    obj = build("Frog", g, {"B": "#2e86de", "R": "#c0392b"})
    export_fbx(obj, r"C:/path/Frog.fbx")      # writes Frog.fbx and Frog_palette.png

Multi-part (for rigging): build each part with center=False and the same palette, then
    export_fbx(join("Frog", [head, body]), path)

The mesh keeps only exposed faces and is UV-mapped onto a 1-pixel-per-colour palette image,
so it imports into Roblox as one MeshPart with one texture.
"""
import os
import bpy

# (neighbour offset, quad corners in counter-clockwise order seen from outside)
_FACES = [
    ((1, 0, 0), [(1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)]),
    ((-1, 0, 0), [(0, 0, 0), (0, 0, 1), (0, 1, 1), (0, 1, 0)]),
    ((0, 1, 0), [(0, 1, 0), (0, 1, 1), (1, 1, 1), (1, 1, 0)]),
    ((0, -1, 0), [(0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)]),
    ((0, 0, 1), [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)]),
    ((0, 0, -1), [(0, 0, 0), (0, 1, 0), (1, 1, 0), (1, 0, 0)]),
]


def box(g, x0, y0, z0, x1, y1, z1, c):
    for x in range(min(x0, x1), max(x0, x1) + 1):
        for y in range(min(y0, y1), max(y0, y1) + 1):
            for z in range(min(z0, z1), max(z0, z1) + 1):
                g[(x, y, z)] = c


def layers(g, rows, z=0, x=0, y=0):
    """rows: list of strings for one z slice; '.' or ' ' is empty, any other char is a palette key."""
    for dy, row in enumerate(rows):
        for dx, c in enumerate(row):
            if c not in ". ":
                g[(x + dx, y + dy, z)] = c


def mirror_x(g, width):
    for (x, y, z), c in list(g.items()):
        g[(width - 1 - x, y, z)] = c


def _hex(c):
    c = c.lstrip("#")
    return [int(c[i:i + 2], 16) / 255 for i in (0, 2, 4)] + [1.0]


def _greedy(cells):
    """Cover a set of (u, v) -> colour cells with as few same-colour rectangles as it greedily can.
    Returns (u0, v0, u1, v1, colour) with inclusive bounds."""
    left, rects = dict(cells), []
    for u, v in sorted(cells):
        if (u, v) not in left:
            continue
        c = left[(u, v)]
        u1 = u
        while left.get((u1 + 1, v)) == c:
            u1 += 1
        v1 = v
        while all(left.get((uu, v1 + 1)) == c for uu in range(u, u1 + 1)):
            v1 += 1
        for uu in range(u, u1 + 1):
            for vv in range(v, v1 + 1):
                del left[(uu, vv)]
        rects.append((u, v, u1, v1, c))
    return rects


def _geometry(g, size, center=True, merge=False):
    """merge=True joins neighbouring exposed faces of one colour on one plane into a single quad (greedy meshing):
    far fewer triangles for big flat models like walls. Off by default so existing models build exactly as before."""
    xs, ys, zs = zip(*g)
    # origin at bottom centre, or at grid (0,0,0) so separately built parts line up
    off = ((min(xs) + max(xs) + 1) / 2, (min(ys) + max(ys) + 1) / 2, min(zs)) if center else (0, 0, 0)
    verts, index, faces, face_keys = [], {}, [], []

    def corner(p):
        if p not in index:
            index[p] = len(verts)
            verts.append(tuple((p[i] - off[i]) * size for i in range(3)))
        return index[p]

    if not merge:
        for (x, y, z), c in g.items():
            for (dx, dy, dz), corners in _FACES:
                if (x + dx, y + dy, z + dz) in g:
                    continue  # hidden face
                faces.append([corner((x + cx, y + cy, z + cz)) for cx, cy, cz in corners])
                face_keys.append(c)
        return verts, faces, face_keys

    planes = {}  # (face index, plane coordinate) -> {(u, v): colour}
    for (x, y, z), c in g.items():
        p = (x, y, z)
        for f, ((dx, dy, dz), _) in enumerate(_FACES):
            if (x + dx, y + dy, z + dz) in g:
                continue
            n = (dx, dy, dz).index(next(d for d in (dx, dy, dz) if d))  # the face's normal axis
            a, b = [i for i in range(3) if i != n]
            planes.setdefault((f, p[n]), {})[(p[a], p[b])] = c
    for (f, level), cells in planes.items():
        normal, corners = _FACES[f]
        n = [i for i in range(3) if normal[i]][0]
        a, b = [i for i in range(3) if i != n]
        for u0, v0, u1, v1, c in _greedy(cells):
            quad = []
            for cc in corners:  # stretch the unit face's corners over the rectangle, keeping its winding
                p = [0, 0, 0]
                p[n] = level + cc[n]
                p[a] = u0 if cc[a] == 0 else u1 + 1
                p[b] = v0 if cc[b] == 0 else v1 + 1
                quad.append(corner(tuple(p)))
            faces.append(quad)
            face_keys.append(c)
    return verts, faces, face_keys


def build(name, g, palette, size=1.0, center=True, merge=False):
    """Build (or rebuild) one mesh object from grid g. size = edge length of one voxel.
    For multi-part models pass center=False and the same palette to every part, then join().
    merge=True joins flat same-colour faces (see _geometry) for big models."""
    missing = {c for c in g.values()} - palette.keys()
    assert not missing, f"palette has no colour for {missing}"
    keys = sorted(palette)
    verts, faces, face_keys = _geometry(g, size, center, merge)

    old = bpy.data.objects.get(name)
    if old:
        bpy.data.objects.remove(old, do_unlink=True)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    uv = mesh.uv_layers.new(name="UVMap")
    for poly, c in zip(mesh.polygons, face_keys):
        u = (keys.index(c) + 0.5) / len(keys)
        for li in poly.loop_indices:
            uv.data[li].uv = (u, 0.5)
    mesh.update()

    img_name = f"{name}_palette"
    if img_name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[img_name])
    img = bpy.data.images.new(img_name, len(keys), 1)
    img.pixels = [v for k in keys for v in _hex(palette[k])]

    mat = bpy.data.materials.get(img_name) or bpy.data.materials.new(img_name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    tex = nodes.get("Palette") or nodes.new("ShaderNodeTexImage")
    tex.name, tex.image, tex.interpolation = "Palette", img, "Closest"
    bsdf = nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 1.0
    mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    mesh.materials.append(mat)

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def join(name, parts):
    """Join copies of parts (built with the same palette) into one mesh with one material; parts are kept."""
    old = bpy.data.objects.get(name)
    if old:
        bpy.data.objects.remove(old, do_unlink=True)
    copies = []
    for p in parts:
        c = p.copy()
        c.data = p.data.copy()
        bpy.context.scene.collection.objects.link(c)
        copies.append(c)
    bpy.ops.object.select_all(action="DESELECT")
    for c in copies:
        c.select_set(True)
    bpy.context.view_layer.objects.active = copies[0]
    bpy.ops.object.join()
    obj = copies[0]
    obj.name = obj.data.name = name
    mat = obj.data.materials[0]  # same palette, so every part's UVs fit the first part's image
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    for poly in obj.data.polygons:
        poly.material_index = 0
    return obj


def export_fbx(obj, path):
    """Save each palette PNG beside the FBX, then export only obj (or a list of objects, one MeshPart each
    in Roblox) with the textures embedded."""
    objs = obj if isinstance(obj, list) else [obj]
    folder = os.path.dirname(path)
    os.makedirs(folder, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        img = o.data.materials[0].node_tree.nodes["Palette"].image
        img.filepath_raw = os.path.join(folder, img.name + ".png")
        img.file_format = "PNG"
        img.save()
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, object_types={"MESH", "ARMATURE"},
                             path_mode="COPY", embed_textures=True, apply_scale_options="FBX_SCALE_ALL")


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


def finish(name, palette, parts, size, merge=False):
    """Build each part of a model (dict of part name -> grid) as "<name>_<part>", centre=False.
    A voxel belongs to the last part that set it, so parts never overlap. Returns the part objects."""
    seen = {}
    for p, pg in parts.items():
        for v in pg:
            seen[v] = p
    for p, pg in parts.items():
        for v in [v for v in pg if seen[v] != p]:
            del pg[v]
    return [build(f"{name}_{p}", pg, palette, size, center=False, merge=merge) for p, pg in parts.items() if pg]


def export_all(folder, models, split=None):
    """For each name -> part objects in models: join the parts (kept, hidden) into one mesh, plus one mesh per
    part named in split[name] (for Neon, or Roblox's 20k-triangle cap), and export <folder>/<name>.fbx."""
    for name, objs in models.items():
        own = [o for o in objs if o.name in {f"{name}_{p}" for p in (split or {}).get(name, ())}]
        rest = [o for o in objs if o not in own]
        meshes = [join(name, rest)] + [join(o.name + "Mesh", [o]) for o in own]
        for o in objs:
            o.hide_set(True)
        export_fbx(meshes, f"{folder}/{name}.fbx")


def _selfcheck():
    verts, faces, _ = _geometry({(0, 0, 0): "a", (1, 0, 0): "a"}, 1.0)
    assert (len(verts), len(faces)) == (12, 10), (len(verts), len(faces))  # shared wall culled
    verts, faces, _ = _geometry({(0, 0, 0): "a"}, 1.0)
    assert (len(verts), len(faces)) == (8, 6)
    _, faces, _ = _geometry({(0, 0, 0): "a", (1, 0, 0): "a"}, 1.0, merge=True)
    assert len(faces) == 6, len(faces)  # the four long sides merge into one quad each
    _, faces, keys = _geometry({(0, 0, 0): "a", (1, 0, 0): "b"}, 1.0, merge=True)
    assert len(faces) == 10 and sorted(keys).count("a") == 5, (len(faces), keys)  # different colours never merge
    return "ok"
