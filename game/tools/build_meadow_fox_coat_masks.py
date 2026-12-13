"""Rebuild registered RGB data masks for the four authored meadow fox cels.

Requires Pillow. R = main fur coverage, G = accent coverage, B = paint shade.
No generated RGB sprite is used by the game. Eye/nose/contour ink, cream
markings, and the light tail tip deliberately pass through from the original.
"""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1] / "assets/meadows_slice/characters/fox"


def smooth(lo, hi, x):
    t = min(1., max(0., (x - lo) / (hi - lo)))
    return t * t * (3. - 2. * t)


def zones(r, g, b, a, x, y):
    if not a:
        return 0, 0, 0
    value = max(r, g, b)
    light = .2126 * r + .7152 * g + .0722 * b
    # Match the ochre paint family, not the cream and pink muzzle/vest/paw markings.
    ink_protection = smooth(110., 153., light)
    coat = smooth(26., 48., r - b) * smooth(10., 23., g - b) * ink_protection
    # Preserve the tail tip, color its pink/lilac shadows and the painted inner ears.
    tail = (1. - smooth(112., 132., x)) * smooth(101., 119., y)
    ear = 1. - smooth(85., 116., y)
    pink = smooth(13., 28., min(r, b) - g) * smooth(0., 19., b - g)
    accent = max(tail, ear) * pink * ink_protection * (1. - coat)
    # Off-white eye glints and dark pupils/contours are unchanged.
    shade_fur = smooth(137., 234., light)
    shade_accent = smooth(127., 210., light)
    total = coat + accent
    shade = (coat * shade_fur + accent * shade_accent) / total if total > 0 else 0.
    return round(coat*255), round(accent*255), round(shade*255)


def build():
    for index in range(4):
        source = Image.open(ROOT / f"fox-{index}.webp").convert("RGBA")
        mask = Image.new("RGB", source.size)
        mask.putdata([
            zones(*pixel, i % source.width, i // source.width)
            for i, pixel in enumerate(source.getdata())
        ])
        mask.save(ROOT / f"coat-mask-{index}.png", optimize=True)


if __name__ == "__main__":
    build()
