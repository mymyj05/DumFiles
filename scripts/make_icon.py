#!/usr/bin/env python3
"""Generate the Dum Files app icon set (default, dark and tinted)."""
from PIL import Image, ImageDraw, ImageFilter, ImageFont
import math, os

S = 4096
W = H = S
OUT = os.path.join(os.path.dirname(__file__), "..", "icons")
os.makedirs(OUT, exist_ok=True)


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def gradient(size, top, bottom, left=None, right=None, angle=0.55):
    """Linear gradient with optional diagonal blend."""
    w, h = size
    img = Image.new("RGB", (w, h))
    px = img.load()
    for y in range(h):
        for x in range(0, w, 4):
            tx = x / max(1, w - 1)
            ty = y / max(1, h - 1)
            t = min(1.0, max(0.0, tx * angle + ty * (1 - angle)))
            c = lerp(top, bottom, t)
            if left is not None and right is not None:
                side = lerp(left, right, tx)
                c = tuple(int(c[i] * 0.72 + side[i] * 0.28) for i in range(3))
            for k in range(4):
                if x + k < w:
                    px[x + k, y] = c
    return img


def soft_glow(img, box, color, radius=300):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.ellipse(box, fill=color)
    layer = layer.filter(ImageFilter.GaussianBlur(radius))
    img.alpha_composite(layer)


def make_default(dark=False, tinted=False):
    if tinted:
        base = gradient((W, H), (28, 28, 28), (72, 72, 72))
    elif dark:
        base = gradient((W, H), (5, 16, 38), (3, 48, 78), (40, 18, 92), (8, 44, 80))
    else:
        base = gradient((W, H), (4, 72, 128), (8, 190, 224), (88, 56, 214), (10, 128, 184))
    img = base.convert("RGBA")

    if tinted:
        soft_glow(img, (450, 200, 3650, 3400), (255, 255, 255, 48), 420)
    elif dark:
        soft_glow(img, (450, 200, 3650, 3400), (28, 168, 255, 110), 520)
        soft_glow(img, (2600, 600, 4200, 2200), (150, 84, 255, 90), 420)
    else:
        soft_glow(img, (350, 100, 3750, 3500), (110, 236, 255, 135), 520)
        soft_glow(img, (2600, 400, 4300, 2100), (170, 104, 255, 110), 460)
        soft_glow(img, (200, 2500, 2000, 4300), (0, 250, 210, 80), 480)

    # Folder body and tab, at 4x resolution.
    folder = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(folder)
    left, top, right, bottom = 610, 1090, 3486, 3180
    tab_left, tab_top, tab_right = 610, 760, 1700
    tab = [(tab_left, 1090), (tab_left, tab_top + 150), (820, tab_top), (tab_right - 120, tab_top), (tab_right, 1090)]
    d.polygon(tab, fill=(255, 255, 255, 42))
    d.rounded_rectangle((left, top, right, bottom), radius=330, fill=(255, 255, 255, 36))
    # glass inner sheen
    inner = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    di = ImageDraw.Draw(inner)
    di.rounded_rectangle((left + 44, top + 44, right - 44, bottom - 44), radius=292, fill=(160, 238, 255, 42))
    mask = Image.new("L", (W, H), 0)
    dm = ImageDraw.Draw(mask)
    dm.rounded_rectangle((left + 44, top + 44, right - 44, bottom - 44), radius=292, fill=255)
    inner.putalpha(Image.composite(inner.getchannel("A"), Image.new("L", (W, H), 0), mask))
    folder.alpha_composite(inner)

    # Outlines / edge highlights.
    edge = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    de = ImageDraw.Draw(edge)
    de.rounded_rectangle((left, top, right, bottom), radius=330, outline=(255, 255, 255, 125), width=14)
    de.line([(tab_left + 30, 1040), (tab_left + 30, tab_top + 150)], fill=(255, 255, 255, 90), width=12)
    de.polygon(tab, outline=(255, 255, 255, 105))
    edge = edge.filter(ImageFilter.GaussianBlur(2))
    folder.alpha_composite(edge)
    img.alpha_composite(folder)

    # A liquid-glass droplet inside the folder.
    drop = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dd = ImageDraw.Draw(drop)
    cx, cy, r = 2048, 2130, 560
    # Droplet silhouette: round bottom plus a tapered point.
    dd.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(245, 255, 255, 210) if not tinted else (230, 230, 230, 220))
    dd.polygon([(cx, cy - r - 470), (cx - 300, cy - 130), (cx + 300, cy - 130)], fill=(245, 255, 255, 210) if not tinted else (230, 230, 230, 220))
    # soften the seam between ellipse and point
    drop = drop.filter(ImageFilter.GaussianBlur(8))
    dd = ImageDraw.Draw(drop)
    # inner specular highlight
    dd.ellipse((cx - 360, cy - 280, cx + 50, cy + 60), fill=(255, 255, 255, 120) if not tinted else (255, 255, 255, 90))
    dd.ellipse((cx - 120, cy - 430, cx + 60, cy - 260), fill=(255, 255, 255, 120) if not tinted else (255, 255, 255, 80))
    if not tinted:
        dd.arc((cx - r + 120, cy - r + 120, cx + r - 120, cy + r - 120), 200, 330, fill=(30, 150, 220, 120), width=36)
    img.alpha_composite(drop)

    # A small glass shine across the folder top edge.
    shine = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ds = ImageDraw.Draw(shine)
    ds.rounded_rectangle((left + 90, top + 90, right - 90, top + 420), radius=220, fill=(255, 255, 255, 42))
    shine = shine.filter(ImageFilter.GaussianBlur(24))
    img.alpha_composite(shine)

    # Subtle dark vignette at the bottom for depth.
    vign = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dv = ImageDraw.Draw(vign)
    dv.rectangle((0, 3000, W, H), fill=(0, 0, 0, 60))
    vign = vign.filter(ImageFilter.GaussianBlur(400))
    img.alpha_composite(vign)

    return img.convert("RGB")


def save(img, name):
    out = img.resize((1024, 1024), Image.LANCZOS)
    path = os.path.join(OUT, name)
    out.save(path, "PNG", optimize=True)
    print("wrote", path, os.path.getsize(path))


if __name__ == "__main__":
    save(make_default(dark=False), "AppIcon1024.png")
    save(make_default(dark=True), "AppIcon1024-dark.png")
    save(make_default(tinted=True), "AppIcon1024-tinted.png")
