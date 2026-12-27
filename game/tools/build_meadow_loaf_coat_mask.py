"""Color-data mask for the independently painted fox loaf cel."""
from pathlib import Path
from PIL import Image
from build_meadow_fox_coat_masks import smooth

ROOT = Path(__file__).resolve().parents[1] / "assets/meadows_slice/characters/fox"
def build():
    source=Image.open(ROOT/"loaf.webp").convert("RGBA")
    w,h=source.size
    def mask_pixel(p,i):
        r,g,b,a=p
        if a<=3:return (0,0,0)
        x,y=(i%w)/w,(i//w)/h
        light=.2126*r+.7152*g+.0722*b
        ink=smooth(110,150,light)
        coat=smooth(23,45,r-b)*smooth(9,20,g-b)*ink
        tail=1-smooth(.23,.30,x)
        ear=1-smooth(.31,.39,y)
        accent=max(tail,ear)*smooth(11,24,min(r,b)-g)*smooth(0,17,b-g)*ink*(1-coat)
        total=coat+accent
        shade=(coat*smooth(137,234,light)+accent*smooth(127,210,light))/total if total else 0
        return tuple(round(v*255) for v in (coat,accent,shade))
    mask=Image.new("RGB",source.size)
    mask.putdata([mask_pixel(p,i) for i,p in enumerate(source.getdata())])
    mask.save(ROOT/"coat-mask-loaf.png",optimize=True)
if __name__=="__main__":build()
