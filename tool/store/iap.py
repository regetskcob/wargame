"""Artwork of the in-app purchase "Kommandeur", without text and branding:
the tank in the dusk violet of the supporter pack on the battle ground, with
an amber star (the commander's mark) on the turret.

    python3 tool/store/iap.py

Writes store/graphics/iap/kommandeur_promo_1024.png (App Store promotional
image) and kommandeur_icon_512.png (Google Play product icon, 32-bit PNG).
Needs Pillow.
"""

import math
from pathlib import Path

from PIL import Image, ImageDraw

import app_icon

ROOT = Path(__file__).resolve().parents[2]
AMBER = (255, 179, 0)
VIOLET = (0x4A, 0x3F, 0x6B)


def shade(c, f):
    return tuple(max(0, min(255, round(v * f))) for v in c)


def star(draw, cx, cy, r):
    pts = []
    for i in range(10):
        rad = r if i % 2 == 0 else r * 0.42
        a = -math.pi / 2 + i * math.pi / 5
        pts.append((cx + rad * math.cos(a), cy + rad * math.sin(a)))
    draw.polygon(pts, fill=AMBER, outline=app_icon.OUTLINE)


def art():
    base = app_icon.terrain().convert("RGBA")
    base.alpha_composite(
        app_icon.tank(
            hull=VIOLET,
            turret=shade(VIOLET, 1.25),
            barrel=shade(VIOLET, 0.8),
            muzzle=shade(VIOLET, 0.6),
        )
    )
    # Turret centre of the icon tank, after its SHIFT.
    cx = (338 + 542) / 2 + app_icon.SHIFT[0]
    cy = (410 + 614) / 2 + app_icon.SHIFT[1]
    star(ImageDraw.Draw(base), cx, cy, 70)
    return base


if __name__ == "__main__":
    out = ROOT / "store" / "graphics" / "iap"
    out.mkdir(parents=True, exist_ok=True)
    img = art()
    img.convert("RGB").save(out / "kommandeur_promo_1024.png")
    img.resize((512, 512), Image.LANCZOS).save(out / "kommandeur_icon_512.png")
