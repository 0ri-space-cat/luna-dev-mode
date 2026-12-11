"""Bake the approved painted glyphs into flat HUD colors, preserving their outlines.

The small interior knockouts are chosen for recognition at the editor's 24 px
display size. Run with Pillow; the original painted atlas is kept unchanged.
"""
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw

ART = Path(__file__).resolve().parents[1] / "assets/meadows_slice/ui/hack"
PITCH = 64
SOURCE = ART / "parameter-icons-painted.webp"
DESTINATION = ART / "parameter-icons-silhouette.png"
PALETTE = (
    "#fa8cac", "#91e5a7", "#c5a9ff", "#c5a8ff", "#f2a4de", "#b2a1ed",
    "#a9c8ff", "#ffd387", "#f7a4cf", "#a3e392", "#ffba97", "#edabf9",
    "#91ebd4", "#c5afff", "#9ae4fd", "#ffc68a", "#e5acf4", "#b0c5ff",
    "#91e9d8", "#ffaacb", "#99e7ff", "#ffdd83", "#d0b4ff", "#ffe4a3",
    "#bfa8ff", "#a9c6ff", "#e8b3fb", "#f8ad84", "#ffafc8",
)


def with_cutouts(index, alpha):
    """Use transparent interior marks only where a solid blob would lose meaning."""
    n = 4
    clear = Image.new("L", (PITCH*n, PITCH*n))
    pen = ImageDraw.Draw(clear)
    def line(coords, width=5):
        points = [(round(x*n),round(y*n)) for x,y in coords]
        pen.line(points, fill=255, width=round(width*n), joint="curve")
        rad = width*n/2
        for x,y in (points[0],points[-1]):
            pen.ellipse((x-rad,y-rad,x+rad,y+rad), fill=255)
    def dot(x,y,r):
        pen.ellipse(((x-r)*n,(y-r)*n,(x+r)*n,(y+r)*n),fill=255)
    if index == 1: # living eye
        dot(32,32,8)
    elif index == 3: # resize
        pen.rounded_rectangle((23*n,22*n,41*n,41*n),radius=2*n,fill=255)
    elif index == 4: # palette paint dabs
        dot(37,18,4); dot(21,27,4); dot(23,43,4)
    elif index == 10: # two portions, separate lower contours
        line([(14,32),(25,29)],3); line([(37,46),(47,43)],3)
    elif index == 11: # bounce spring turns
        line([(18,39),(40,35),(43,38),(23,45)],3)
    elif index == 12: # autonomy robot eyes
        dot(24,36,3.8); dot(40,36,3.8)
    elif index == 13: # control pad
        line([(19,29),(19,41)],4); line([(13,35),(25,35)],4)
        dot(42,33,3); dot(49,39,2.7)
    elif index == 15: # speedometer needle
        line([(31,44),(43,31)],4)
    elif index == 17: # target group spacing
        line([(21,35),(18,46)],3); line([(43,35),(47,46)],3)
    elif index == 19: # two hearts
        line([(28,29),(36,33),(40,40)],4)
    elif index == 20: # mana gem facets
        line([(32,8),(32,34),(14,30)],3); line([(32,34),(44,41)],3)
    elif index == 22: # zoom plus
        line([(29,20),(29,36)],5); line([(21,28),(37,28)],5)
    elif index == 23: # clock hands
        line([(32,19),(32,31),(42,37)],4.5)
    elif index == 25: # solid cube facets
        line([(10,23),(32,33),(54,23)],3.5); line([(32,33),(32,57)],3.5)
    elif index == 27: # spell power core
        line([(32,22),(32,42)],4); line([(22,32),(42,32)],4)
    elif index == 28: # location pin
        dot(32,26,8)
    return ImageChops.multiply(alpha, ImageChops.invert(clear.resize(alpha.size,Image.Resampling.LANCZOS)))


def main():
    source = Image.open(SOURCE).convert("RGBA")
    result = Image.new("RGBA",source.size)
    for i,color in enumerate(PALETTE):
        x,y = (i%8)*PITCH,(i//8)*PITCH
        cell = source.crop((x,y,x+PITCH,y+PITCH))
        mark = Image.new("RGBA",cell.size,color)
        mark.putalpha(with_cutouts(i,cell.getchannel("A")))
        result.alpha_composite(mark,(x,y))
    result.save(DESTINATION,optimize=True)


if __name__ == "__main__":
    main()
