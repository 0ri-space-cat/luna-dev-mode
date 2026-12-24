#!/usr/bin/env python3
"""Generate technical distance masks from the approved RGBA creature cels.
No drawing or changes to the source assets. Runtime fallback handles other
sprites and atlas subregions. Keep constants aligned with meadow_glow_distance.
Requires Pillow, NumPy, SciPy.
"""
from pathlib import Path
from math import floor
from PIL import Image
import numpy as np
from scipy.ndimage import distance_transform_edt

GAME = Path(__file__).resolve().parents[1]
ART = GAME / "assets/meadows_slice/characters"
OUT = GAME / "assets/meadows_slice/fx/glow-fields"
OUT.mkdir(parents=True, exist_ok=True)
files = sorted([*ART.joinpath("fox").glob("*.webp"),
                *ART.joinpath("turtle").glob("*.webp"),
                *ART.joinpath("knockdown").glob("fox-*.webp"),
                *ART.joinpath("knockdown").glob("turtle-*.webp")])
lines = ["extends RefCounted", "# Generated technical distance masks; source art is unchanged.",
         "const MAPS := {"]
for source in files:
    alpha = Image.open(source).convert("RGBA").getchannel("A")
    ratio = min(1.0, 128.0 / max(alpha.size))
    size = tuple(max(1, floor(i * ratio + .5)) for i in alpha.size)
    alpha = np.asarray(alpha.resize(size, Image.Resampling.BILINEAR))
    inside = np.pad(alpha > .32 * 255, 96, constant_values=False)
    dist = distance_transform_edt(~inside)
    byte = np.clip(np.floor(dist * 255 / 128 + .5), 0, 255).astype(np.uint8)
    target = OUT / f"{source.parent.name}-{source.stem}.png"
    Image.fromarray(byte).save(target, optimize=True)
    a = source.relative_to(GAME).as_posix()
    b = target.relative_to(GAME).as_posix()
    lines.append(f'\t"res://{a}": preload("res://{b}"),')
lines.append("}")
(GAME / "scripts/meadows/meadow_glow_baked.gd").write_text("\n".join(lines)+"\n")
print(f"Baked {len(files)} approved creature cels")
