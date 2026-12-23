"""UI sprites for the style guide (docs/ui-style-guide.md): slanted shapes and tiling textures, drawn white so that
Roblox tints them with ImageColor3. Run: py tools/ui/make_sprites.py  ->  assets/ui/*.png and assets/ui/preview.png

Slanted shapes lean right by SLANT degrees: the top edge sits further right than the bottom. Each is drawn at 4x and
scaled down for clean edges. Their 9-slice SliceCenter (printed below, and copied into Theme.Sprite) keeps the
slanted ends whole and stretches only the straight middle: horizontally, never vertically, because stretching a
slanted corner's rows would kink its edge. The full height scales evenly instead, which keeps every edge straight.
"""
import math
import os
from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui")
SS = 4  # supersampling
SLANT = 10  # degrees
WHITE, BEVEL = (255, 255, 255, 255), (179, 179, 179, 255)  # bevel: 70% grey, so it tints to a darker shade


def slant_offset(h):
    return h * math.tan(math.radians(SLANT))


def shape(w, h, bevel=0, inset=0):
    """A right-leaning parallelogram w x h; bevel = height in px of a darker strip along the bottom."""
    W, H, s = w * SS, h * SS, slant_offset(h) * SS
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    pts = [(s, 0), (W, 0), (W - s, H), (0, H)]
    d.polygon(pts, fill=BEVEL if bevel else WHITE)
    if bevel:  # the face sits above the bevel: the same parallelogram, shorter
        top = H - bevel * SS
        k = top / H
        d.polygon([(s, 0), (W, 0), (W - s + s * (1 - k), top), (s * (1 - k), top)], fill=WHITE)
    return img.resize((w, h), Image.LANCZOS)


def slice_center(w, h):
    m = math.ceil(slant_offset(h)) + 2  # the slanted end plus antialiasing
    return (m, 0, w - m, h)


def stripes(size=64, period=16, width=7, alpha=64):
    img = Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))
    px = img.load()
    for y in range(size * SS):
        for x in range(size * SS):
            if ((x + y) // SS) % period < width:  # 45 degrees; period divides size, so the tile repeats seamlessly
                px[x, y] = (255, 255, 255, alpha)
    return img.resize((size, size), Image.LANCZOS)


def studs(size=64):
    """One stud per tile: a soft shadow, a rim, a top face and a highlight. Grey and white, so a tint shows through."""
    S = size * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c, r = S / 2, S * 0.30
    d.ellipse((c - r + 3 * SS, c - r + 4 * SS, c + r + 3 * SS, c + r + 4 * SS), fill=(0, 0, 0, 70))  # shadow
    d.ellipse((c - r, c - r, c + r, c + r), fill=(200, 200, 200, 150))  # rim
    rt = r * 0.82
    d.ellipse((c - rt, c - rt - SS, c + rt, c + rt - SS), fill=(255, 255, 255, 120))  # top face
    rh = r * 0.35
    d.ellipse((c - r * 0.55 - rh, c - r * 0.55 - rh, c - r * 0.55 + rh, c - r * 0.55 + rh), fill=(255, 255, 255, 170))
    return img.resize((size, size), Image.LANCZOS)


def dashes(w=32, h=16):
    W, H = w * SS, h * SS
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((3 * SS, 4 * SS, (w - 9) * SS, (h - 4) * SS), radius=2 * SS, fill=(255, 255, 255, 60))
    return img.resize((w, h), Image.LANCZOS)


def badge(size=64):
    S = size * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((0, 0, S - 1, S - 1), fill=(255, 255, 255, 255))  # white ring
    ring = 6 * SS
    d.ellipse((ring, ring, S - 1 - ring, S - 1 - ring), fill=(0xE8, 0x3B, 0x3B, 255))
    return img.resize((size, size), Image.LANCZOS)


def frost(size=64):
    """Two snowflakes per tile, for the Ice theme."""
    S = size * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for cx, cy, r, alpha in ((20, 20, 15, 120), (47, 46, 11, 90)):
        cx, cy, r = cx * SS, cy * SS, r * SS
        ink, w = (255, 255, 255, alpha), max(2, int(r * 0.17))
        for k in range(6):
            a = math.radians(30 + 60 * k)
            tip = (cx + r * math.cos(a), cy + r * math.sin(a))
            d.line([(cx, cy), tip], fill=ink, width=w)
            fork = (cx + r * 0.55 * math.cos(a), cy + r * 0.55 * math.sin(a))
            for turn in (-50, 50):
                b = a + math.radians(turn)
                d.line([fork, (fork[0] + r * 0.36 * math.cos(b), fork[1] + r * 0.36 * math.sin(b))], fill=ink, width=w)
    return img.resize((size, size), Image.LANCZOS)


def bolts(size=64):
    """Two lightning bolts per tile, for the Volt theme: the power icon's shape."""
    S = size * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    shape_ = [(.35, 4.0), (-1.1, 1.6), (.05, 1.6), (-.55, 0), (1.25, 2.55), (.05, 2.55), (.85, 4.0)]
    for cx, cy, k, alpha in ((20, 20, 8.0, 120), (47, 46, 5.8, 90)):
        d.polygon([((cx + x * k) * SS, (cy + (2 - y) * k) * SS) for x, y in shape_], fill=(255, 255, 255, alpha))
    return img.resize((size, size), Image.LANCZOS)


def icicles(w=64, h=16):
    """Ice hanging from a top edge; repeats sideways."""
    W, H = w * SS, h * SS
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle((0, 0, W, 3 * SS), fill=(255, 255, 255, 235))
    for x, wide, long in ((0, 12, 13), (12, 8, 8), (20, 13, 16), (33, 9, 9), (42, 12, 14), (54, 10, 7)):
        d.polygon([(x * SS, 2 * SS), ((x + wide) * SS, 2 * SS), ((x + wide / 2) * SS, long * SS)], fill=(255, 255, 255, 235))
    return img.resize((w, h), Image.LANCZOS)


def arc(w=64, h=16):
    """A crackling electric line with a soft glow; repeats sideways (it leaves and enters at the same height)."""
    W, H = w * SS, h * SS
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    pts = [(0, 7), (9, 3), (15, 11), (24, 5), (30, 13), (39, 3), (46, 10), (54, 4), (64, 7)]
    run = [(x * SS, y * SS) for x, y in [(54 - 64, 4)] + pts + [(9 + 64, 3)]]
    for width, alpha in ((6, 60), (4, 110), (2, 255)):
        d.line(run, fill=(255, 255, 255, alpha), width=width * SS, joint="curve")
    return img.resize((w, h), Image.LANCZOS)


SPRITES = {  # name: (image, 9-slice centre or None for tiles and fixed images)
    "slant_button": (shape(128, 64, bevel=6), slice_center(128, 64)),
    "slant_ribbon": (shape(256, 64), slice_center(256, 64)),
    "slant_bar": (shape(256, 48), slice_center(256, 48)),
    "slant_chip": (shape(64, 24), slice_center(64, 24)),
    "slant_square": (shape(64, 64), slice_center(64, 64)),
    "stripes": (stripes(), None),
    "studs": (studs(), None),
    "dashes": (dashes(), None),
    "badge": (badge(), None),
    "frost": (frost(), None),
    "bolts": (bolts(), None),
    "icicles": (icicles(), None),
    "arc": (arc(), None),
}


def check(name, img):
    """Every sprite has see-through and solid pixels, and the shapes reach full white for an exact tint."""
    alphas = img.getchannel("A").getextrema()
    assert alphas[0] == 0, f"{name}: no transparent pixels"
    assert alphas[1] > 40, f"{name}: nothing visible"
    if name.startswith("slant_"):
        assert alphas[1] == 255 and max(img.getchannel("R").getextrema()) == 255, f"{name}: not solid white"


def tint(img, hex_colour):
    r, g, b = (int(hex_colour[i:i + 2], 16) for i in (1, 3, 5))
    out = img.copy()
    px = out.load()
    for y in range(out.height):
        for x in range(out.width):
            pr, pg, pb, pa = px[x, y]
            px[x, y] = (pr * r // 255, pg * g // 255, pb * b // 255, pa)
    return out


def preview(path):
    """Each slanted sprite tinted in three Theme colours, stretched as Roblox would (ends whole, middle wider), and
    each tile repeated over a coloured block, on the panel navy."""
    bg = Image.new("RGBA", (1720, 560), (0x1E, 0x22, 0x35, 255))
    y = 16
    for name in ("slant_button", "slant_ribbon", "slant_bar", "slant_chip", "slant_square"):
        img, sc = SPRITES[name]
        x = 16
        for colour in ("#6CC93E", "#E5484D", "#F2B22E"):
            wide = nine_slice(img, sc, img.width + 80 if name != "slant_square" else img.width)
            t = tint(wide, colour)
            bg.alpha_composite(t, (x, y))
            x += t.width + 16
        y += img.height + 14
    x = 16
    for name, colour in (("stripes", "#3A4160"), ("studs", "#4AB4F0"), ("dashes", "#151827"), ("frost", "#5CCBEF"), ("bolts", "#F7C31C"),
                         ("icicles", "#262B42"), ("arc", "#262B42")):
        img = SPRITES[name][0]
        block = Image.new("RGBA", (192, 96), tuple(int(colour[i:i + 2], 16) for i in (1, 3, 5)) + (255,))
        for ty in range(0, 96, img.height):
            for tx in range(0, 192, img.width):
                block.alpha_composite(img, (tx, ty))
        bg.alpha_composite(block, (x, y))
        x += 208
    bg.alpha_composite(SPRITES["badge"][0], (x + 16, y + 16))
    bg.save(path)


def nine_slice(img, sc, width):
    """Stretch only the middle columns to the given width, as Roblox's SliceCenter would."""
    left, _, right, _ = sc
    mid = img.crop((left, 0, right, img.height)).resize((width - left - (img.width - right), img.height), Image.LANCZOS)
    out = Image.new("RGBA", (width, img.height), (0, 0, 0, 0))
    out.alpha_composite(img.crop((0, 0, left, img.height)), (0, 0))
    out.alpha_composite(mid, (left, 0))
    out.alpha_composite(img.crop((right, 0, img.width, img.height)), (width - (img.width - right), 0))
    return out


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, (img, sc) in SPRITES.items():
        check(name, img)
        img.save(os.path.join(OUT, f"{name}.png"))
        print(f"{name:13s} {img.width}x{img.height}  SliceCenter {'Rect.new' + str(sc) if sc else '(tiles / fixed)'}")
    preview(os.path.join(OUT, "preview.png"))
    print("preview", os.path.abspath(os.path.join(OUT, "preview.png")))
