"""Regenerate the two rest-pose data masks from the authored SVG sprites."""
from pathlib import Path
from subprocess import run
from tempfile import TemporaryDirectory
from PIL import Image, ImageDraw, ImageFilter
from build_meadow_fox_coat_masks import smooth

ART = Path(__file__).resolve().parents[1] / "assets/meadows_slice/characters"


def mask_for(kind, sprite):
    shell = Image.new("L", sprite.size)
    rim = Image.new("L", sprite.size)
    ImageDraw.Draw(shell).polygon([(17,153),(35,114),(63,90),(102,74),(138,76),
        (174,92),(199,120),(217,157),(179,176),(129,184),(83,179),(54,173)], fill=255)
    ImageDraw.Draw(rim).polygon([(16,152),(57,171),(103,179),(140,179),(180,169),
        (215,153),(227,156),(226,174),(196,192),(155,205),(94,207),(55,198),(18,179)], fill=255)
    if kind == "fox":
        return [
            tuple(round(ch * 255) for ch in fox(r, g, b, a, i % sprite.width, i // sprite.width))
            for i, (r, g, b, a) in enumerate(sprite.getdata())
        ]
    result = []
    for (r, g, b, a), s, t in zip(sprite.getdata(), shell.filter(ImageFilter.GaussianBlur(1.3)).getdata(), rim.filter(ImageFilter.GaussianBlur(1.3)).getdata()):
        v = .2126*r + .7152*g + .0722*b
        gate = smooth(100, 147, v)*smooth(8, 24, g-b) if a else 0
        s, t = s/255, t/255*(1-s/255)
        result.append(tuple(round(zone*gate*255) for zone in ((1-s-t), s, t)))
    return result


def fox(r, g, b, a, x, y):
    if not a:
        return 0., 0., 0.
    light = .2126*r + .7152*g + .0722*b
    ink = smooth(110, 150, light)
    coat = smooth(23, 45, r-b) * smooth(9, 20, g-b) * ink
    tail = 1 - smooth(95, 131, x)
    ear = (1 - smooth(191, 212, y)) * smooth(150, 172, x)
    accent = max(tail, ear) * smooth(12, 26, min(r,b)-g) * smooth(0, 19, b-g) * ink * (1-coat)
    total = coat + accent
    shade = (coat*smooth(137,234,light) + accent*smooth(127,210,light))/total if total else 0.
    return coat, accent, shade


if __name__ == "__main__":
    with TemporaryDirectory() as tmp:
        for species in ("fox", "turtle"):
            directory = ART / species
            target = Path(tmp) / f"{species}.png"
            run(["inkscape", str(directory / "sleep.svg"), f"--export-filename={target}"], check=True)
            sprite = Image.open(target).convert("RGBA")
            mask = Image.new("RGB", sprite.size)
            mask.putdata(mask_for(species, sprite))
            mask.save(directory / "coat-mask-sleep.png", optimize=True)
