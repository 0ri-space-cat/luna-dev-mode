"""Rebuild plum-and-cream silhouette mattes from their existing transparent HUD art.

Run with Python, Pillow, NumPy, and SciPy. Original art is never rewritten.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter
from scipy.ndimage import maximum_filter, minimum_filter

ROOT = Path(__file__).resolve().parents[1] / "assets/meadows_slice/ui"
DEST = ROOT / "sticker_mattes"
SCALE = 4
PAD = 6
RIM = "#fef9f6"  # Warm exterior highlight of the approved minimap.
INK = "#3f154e"  # Deep plum on the interior edge of that same plate.


def smoothstep(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def write_matte(name, art_path, width, height, inner_ink, outer_light, *, trim_baked_ink=False):
    with Image.open(ROOT / art_path) as source:
        art = source.convert("RGBA").resize((width * SCALE, height * SCALE), Image.Resampling.LANCZOS)
    alpha = art.getchannel("A")
    if trim_baked_ink:
        # Match the backpack shader's visible silhouette before dilating; otherwise
        # cream fills the whole removed ink rim plus an extra exterior border.
        pixels = np.asarray(art) / 255.0
        a = pixels[..., 3]
        reach = round(5.1 * SCALE)
        by, bx = np.ogrid[-reach:reach + 1, -reach:reach + 1]
        proximity = minimum_filter(a, footprint=(bx * bx + by * by <= reach * reach), mode="constant")
        ink = 1 - smoothstep(.30, .47, np.maximum(pixels[..., 0], pixels[..., 1]))
        exterior = 1 - smoothstep(.11, .82, proximity)
        alpha = Image.fromarray(np.rint(a * (1 - ink * exterior) * 255).astype("uint8"))
    expanded = Image.new("L", ((width + 2 * PAD) * SCALE, (height + 2 * PAD) * SCALE))
    expanded.paste(alpha, (PAD * SCALE, PAD * SCALE))
    def coating(color, thickness):
        radius = round(thickness * SCALE)
        yy, xx = np.ogrid[-radius:radius + 1, -radius:radius + 1]
        disk = xx * xx + yy * yy <= radius * radius
        edge = maximum_filter(np.asarray(expanded), footprint=disk, mode="constant")
        mask = Image.fromarray(edge).filter(ImageFilter.GaussianBlur(SCALE * .16))
        pass_image = Image.new("RGBA", expanded.size, color)
        pass_image.putalpha(mask)
        return pass_image

    # Composite the dark inner silhouette over the wider, thinner light edge.
    # Both are obscured by the real art; the effect never paints its details.
    rgba = Image.alpha_composite(coating(RIM, inner_ink + outer_light), coating(INK, inner_ink))
    rgba.resize(((width + 2 * PAD) * 2, (height + 2 * PAD) * 2), Image.Resampling.LANCZOS).save(
        DEST / f"{name}.png", optimize=True
    )


def write_slot_face():
    # The approved bag sets the range: its purple pocket, lid and deep seam ink.
    # This transfer preserves the slot's bevels and alpha; loot art is separate.
    with Image.open(ROOT / "inventory/slots/5.webp") as source:
        pixels = np.array(source.convert("RGBA"))
    source_green = (0, 32, 38, 65, 90, 123, 129, 154, 181, 224, 255)
    target_palette = np.array([
        (29, 0, 47), (42, 9, 65), (60, 16, 85), (101, 35, 142),
        (138, 47, 181), (174, 70, 225), (184, 79, 235), (219, 113, 250),
        (238, 165, 252), (251, 220, 255), (255, 251, 255),
    ])
    tone = pixels[..., 1].copy()
    for channel in range(3):
        pixels[..., channel] = np.rint(np.interp(tone, source_green, target_palette[:, channel]))
    Image.fromarray(pixels).save(DEST / "inventory_slot_face.png", optimize=True)


if __name__ == "__main__":
    DEST.mkdir(parents=True, exist_ok=True)
    for phase in ("morning", "day", "evening", "night"):
        write_matte(f"clock_{phase}", f"clock/meadows_signal/{phase}.webp", 194, 69, 2.65, 1.65)
    write_matte("backpack_closed", "inventory/backpack_closed.webp", 127, 137, 2.35, 1.55, trim_baked_ink=True)
    write_matte("backpack_open", "inventory/backpack_open.webp", 127, 156, 2.35, 1.55, trim_baked_ink=True)
    # Match the backpack edge while leaving a gap between adjacent cards.
    # The HUD insets the drawn slot face without shrinking the hit target.
    write_matte("inventory_slot", "inventory/slots/5.webp", 53, 59, .65, 1.55)
    write_slot_face()
    for tool in ("prism", "camera", "compass", "hourglass", "scroll"):
        write_matte(f"tool_{tool}", f"tools/radial/{tool}.webp", 130, 130, 2.25, 1.55)
