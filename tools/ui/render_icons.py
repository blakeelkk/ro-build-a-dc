"""Render each icon model (tools/blender/models/icons/out_<name>/*.blend, built by the faceted stud skill) as a 512 px
transparent PNG in assets/ui/icons, plus a contact sheet. Same three-quarter view as the skill's front34 (35 degrees to
the model's right, 16 up), orthographic, framed so the object fills FILL of the square. Keeps each .blend's own lights.

Run headless, from anywhere:
  blender -b --factory-startup --python tools/ui/render_icons.py
then: py tools/ui/render_icons.py --sheet   (makes assets/ui/icons/sheet.png with Pillow, outside Blender)
"""
import glob
import math
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SRC = os.path.join(ROOT, "tools", "blender", "models", "icons")
OUT = os.path.join(ROOT, "assets", "ui", "icons")
SIZE, FILL, AZ, EL = 512, 0.85, -35, 16


def shoot(meshes, path):
    """Frame meshes in the open scene with the icon camera and render them to path."""
    import bpy
    from mathutils import Vector

    sc = bpy.context.scene
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ v.co for o in meshes for v in o.data.vertices]
    centre = sum(pts, Vector()) / len(pts)
    a, e = math.radians(AZ), math.radians(EL)
    d = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    cam_data = bpy.data.cameras.new("IconCam")
    cam_data.type = "ORTHO"
    cam = bpy.data.objects.new("IconCam", cam_data)
    sc.collection.objects.link(cam)
    cam.location = centre + d * 50
    cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    bpy.context.view_layer.update()
    # project every vertex onto the camera's right and up axes to find the object's size on screen
    rot = cam.matrix_world.to_3x3()
    right, up = rot.col[0], rot.col[1]
    xs = [(p - centre).dot(right) for p in pts]
    ys = [(p - centre).dot(up) for p in pts]
    span = max(max(xs) - min(xs), max(ys) - min(ys))
    cam_data.ortho_scale = span / FILL
    cam.location = centre + d * 50 + right * (max(xs) + min(xs)) / 2 + up * (max(ys) + min(ys)) / 2
    cam_data.clip_end = 200
    sc.camera = cam
    sc.render.engine = "BLENDER_EEVEE"
    sc.render.film_transparent = True
    sc.render.resolution_x = sc.render.resolution_y = SIZE
    sc.render.resolution_percentage = 100
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def render_all():
    import bpy

    os.makedirs(OUT, exist_ok=True)
    for blend in sorted(glob.glob(os.path.join(SRC, "out_*", "*.blend"))):
        name = os.path.basename(os.path.dirname(blend))[len("out_"):]
        bpy.ops.wm.open_mainfile(filepath=blend)
        ground = bpy.context.scene.objects.get("Ground")  # the skill's stage: never rendered in an icon
        if ground:
            ground.hide_render = True
        shoot([o for o in bpy.context.scene.objects if o.type == "MESH" and o.name != "Ground"], os.path.join(OUT, f"{name}.png"))
        print("ICON", name)


def sheet(folder=OUT):
    from PIL import Image, ImageDraw

    icons = sorted(glob.glob(os.path.join(folder, "*.png")))
    icons = [p for p in icons if not p.endswith("sheet.png")]
    cell, cols = 136, 8
    rows = math.ceil(len(icons) / cols)
    out = Image.new("RGBA", (cols * cell, rows * (cell + 54)), (0x1E, 0x22, 0x35, 255))
    d = ImageDraw.Draw(out)
    for i, p in enumerate(icons):
        im = Image.open(p).convert("RGBA")
        x, y = (i % cols) * cell, (i // cols) * (cell + 54)
        out.alpha_composite(im.resize((112, 112), Image.LANCZOS), (x + 12, y + 8))
        out.alpha_composite(im.resize((32, 32), Image.LANCZOS), (x + 12, y + 124))  # the smallest size the guide uses
        d.text((x + 52, y + 132), os.path.basename(p)[:-4], fill=(255, 255, 255, 255))
    out.save(os.path.join(folder, "sheet.png"))
    print("SHEET", os.path.join(folder, "sheet.png"), len(icons))


if __name__ == "__main__":
    if "--sheet" in sys.argv:
        sheet()
    else:
        render_all()
