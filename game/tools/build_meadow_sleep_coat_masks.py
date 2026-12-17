"""Regenerate the registered data masks for the painted sleep sequences."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
from build_meadow_fox_coat_masks import smooth

ART = Path(__file__).resolve().parents[1] / "assets/meadows_slice/characters"
# Normalized shell/head seams for the new, independently painted poses.
TURTLE_NECK = [.63, .60, .57, .54]


def fox(r, g, b, a, x, y):
    if not a:
        return 0., 0., 0.
    light = .2126*r + .7152*g + .0722*b
    ink = smooth(110, 150, light)
    coat = smooth(23, 45, r-b) * smooth(9, 20, g-b) * ink
    tail = 1 - smooth(.43, .49, x)
    ear = (1 - smooth(.38, .52, y)) * smooth(.30, .41, x)
    accent = max(tail, ear) * smooth(11, 24, min(r,b)-g) * smooth(0, 17, b-g) * ink * (1-coat)
    total = coat + accent
    shade = (coat*smooth(137,234,light) + accent*smooth(127,210,light))/total if total else 0.
    return coat, accent, shade


def turtle_regions(sprite, index):
    mark = Image.new("L", sprite.size)
    neck = TURTLE_NECK[index]
    # The green neck hides the front edge of the rim as it drops.
    # Silhouette and shade remain the authored ones, never drawn from this mask.
    rim = Image.new("L", sprite.size)
    w, h = sprite.size
    def stencil(image, points):
        ImageDraw.Draw(image).polygon([(x*w,y*h) for x,y in points], fill=255)
        return image.filter(ImageFilter.GaussianBlur(1.7))
    base = .61 + index*.025
    return stencil(mark, [(0,0),(.71,0),(.76,.19),(neck,.30),(neck-.04,.46),
        (neck-.03,base-.12),(.45,base),(.30,base+.01),(.13,base-.06),(0,base-.25)]), stencil(rim, [
        (0,base-.17),(.11,base-.10),(.27,base+.015),(.43,base+.015),(neck-.02,base-.13),
        (neck+.025,base-.02),(.45,base+.13),(.25,base+.17),(.07,base+.08),(0,base-.03)])


def mask_for(kind, sprite, index):
    if kind == "fox":
        w, h = sprite.size
        return [tuple(round(ch * 255) for ch in fox(r,g,b,a,i%w/w,i//w/h))
                for i,(r,g,b,a) in enumerate(sprite.getdata())]
    shell, rim = turtle_regions(sprite,index)
    result = []
    for (r,g,b,a), s,t in zip(sprite.getdata(),shell.getdata(),rim.getdata()):
        v = .2126*r + .7152*g + .0722*b
        gate = smooth(100, 147, v)*smooth(8,27,g-b) if a else 0
        s, t = s/255, t/255*(1-s/255)*smooth(9,35,r-g)
        result.append(tuple(round(zone*gate*255) for zone in ((1-s-t), s, t)))
    return result


if __name__ == "__main__":
    for species in ("fox","turtle"):
        directory = ART / species
        for i in range(1,5):
            sprite = Image.open(directory / f"settle-{i}.webp").convert("RGBA")
            mask = Image.new("RGB", sprite.size)
            mask.putdata(mask_for(species,sprite,i-1))
            mask.save(directory / f"coat-mask-settle-{i}.png", optimize=True)
