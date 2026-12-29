"""Generate one registered zone map per authored turtle frame, not per color.

RGB channels: skin, shell plates, rim. Dark ink and neutral marks stay clear.
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1] / "assets/meadows_slice/characters/turtle"
# The shell and rim retain their own origin in these four legacy cels.
# The furthest-right points follow the visible shell/head seam.
DOME = [(7,99),(18,58),(43,30),(74,12),(104,1),(143,5),(179,22),
        (175,31),(162,51),(157,70),(157,88),(161,105),(150,118),
        (132,131),(108,140),(82,138),(51,130),(27,118)]
WHOLE = [(0,91),(26,48),(66,12),(105,0),(147,4),(180,22),
         (165,49),(159,74),(166,103),(177,115),(168,131),(145,143),
         (122,154),(100,163),(54,158),(19,146),(2,123)]
OFFSETS = [(0,0),(1,-1),(0,-1),(-1,0)]


def smooth(lo, hi, x):
    t = min(1.,max(0.,(x-lo)/(hi-lo)))
    return t*t*(3.-2.*t)


def stencil(im, polygon, dx, dy):
    mask = Image.new("L", im.size)
    ImageDraw.Draw(mask).polygon([(x+dx,y+dy) for x,y in polygon], fill=255)
    return mask.filter(ImageFilter.GaussianBlur(1.65))


def build_mask(im, i):
    dx,dy = OFFSETS[i]
    dome = stencil(im,DOME,dx,dy)
    whole = stencil(im,WHOLE,dx,dy)
    mask = Image.new("RGB",im.size)
    pixels = []
    for (r,g,b,a),p,q in zip(im.getdata(),dome.getdata(),whole.getdata()):
        if not a:
            pixels.append((0,0,0))
            continue
        v = .2126*r + .7152*g + .0722*b
        ink_gate = smooth(91,132,v)
        warm = smooth(17,52,r-b)*smooth(8,24,r-g)
        # Cover the lit cheeks and legs as part of the skin zone, not
        # as fixed beige paint. White eye glints below this chroma stay clear.
        olive = smooth(12,48,g-b)*(1.-smooth(21,51,r-g))*(1.-.32*smooth(214,248,v))
        shell = (p/255.) * smooth(20,37,max(r,g)-b) * ink_gate
        rim = max(0.,q/255.-p/255.) * warm * ink_gate
        skin = (1.-max(p,q)/255.) * olive * ink_gate
        pixels.append(tuple(round(255*x) for x in (skin,shell,rim)))
    mask.putdata(pixels)
    # Smooth slight color noise within the source paint, but preserve zero
    # coverage at genuine ink and alpha edges.
    red, green, blue = mask.split()
    soft = red.filter(ImageFilter.GaussianBlur(2.15))
    softened = []
    for value, blur, pixel in zip(red.getdata(), soft.getdata(), im.getdata()):
        r,g,b,a = pixel
        light = .2126*r + .7152*g + .0722*b
        softened.append(round((.25*value + .75*blur)*smooth(87,122,light)) if a else 0)
    red.putdata([min(s,255-g-b) for s,g,b in zip(softened,green.getdata(),blue.getdata())])
    mask = Image.merge("RGB",(red,green,blue))
    return mask


if __name__ == "__main__":
    import argparse
    parser = argparse.ArgumentParser(description="Build registered turtle coat masks")
    parser.add_argument("--aggression",action="store_true",help="only the three approved angry cels; do not overwrite neutral masks")
    args = parser.parse_args()
    directory = ROOT/"aggression" if args.aggression else ROOT
    prefix = "angry" if args.aggression else "turtle"
    for i in range(3 if args.aggression else len(OFFSETS)):
        source = Image.open(directory/f"{prefix}-{i}.webp").convert("RGBA")
        build_mask(source,i).save(directory/f"coat-mask-{i}.png",optimize=True)
