"""Rebuild the translucent HUD textures (requires Pillow and NumPy)."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFilter
import numpy as np
S=4
root=Path(__file__).resolve().parents[1]/"assets/meadows_slice/ui/vitals/light"
root.mkdir(parents=True,exist_ok=True)
def box(b):return tuple(round(x*S) for x in b)
def poly(d, shape, color): d.polygon([box(x) for x in shape],fill=color)
def stroke(d,shape,color,w=1.0,closed=True):
    points=[box(x) for x in shape]
    d.line(points+[points[0]] if closed else points,fill=color,width=round(w*S),joint="curve")
def overlay(m,col):
    p=Image.new("RGBA",m.size,col)
    p.putalpha(m)
    return p
def scalea(m,a):
    return m.point(lambda x: round(x*a))
def emit(im,n): im.save(root/f"{n}.png",optimize=True)
def soft_fringe(boundary,weights=((1.05,.44),(2.8,.61),(5.0,.38))):
    glow=Image.new("RGBA",boundary.size)
    for radius, strength in reversed(weights):
        glow.alpha_composite(overlay(scalea(boundary.filter(ImageFilter.GaussianBlur(radius*S)),strength),"#ffffff"))
    return glow
# The shadow is the smooth union of two generalized ellipses, with a continuous
# edge falloff. At the texture boundary every alpha is zero, including the top.
w,h=400,142
y,x=np.mgrid[0:h*S,0:w*S].astype(np.float32)/S
def spot(cx,cy,rx,ry,p,inner):
    d=np.power(np.power(abs(x-cx)/rx,p)+np.power(abs(y-cy)/ry,p),1/p)
    f=np.clip((1-d)/(1-inner),0,1)
    return f*f*(3-2*f)
a=spot(63,66,63,64,2.25,.39)*.58
b=spot(227,59,170,59,3.8,.61)*.59
mask=Image.fromarray(((1-(1-a)*(1-b))*255).round().astype(np.uint8))
emit(overlay(mask,"#20142f").resize((w*2,h*2),Image.Resampling.LANCZOS),"backing")
# Monochrome glow mask for the white/lavender portrait ring.
m=Image.new("L",(120*S,120*S))
ImageDraw.Draw(m).ellipse(box((11.3,11.3,108.7,108.7)),outline=255,width=round(4.0*S))
emit(soft_fringe(m,((1.1,.68),(2.9,.86),(5.6,.59))).resize((240,240),Image.Resampling.LANCZOS),"ring-halo")
# Monochrome 9-slice bar glow. Width includes 10 pixels padding at each end.
m=Image.new("L",(82*S,32*S))
poly(ImageDraw.Draw(m),[(10,16),(15,11),(67,11),(72,16),(67,21),(15,21)],255)
emit(soft_fringe(m).resize((164,64),Image.Resampling.LANCZOS),"bar-halo")
# Faceted pictograms in the same bright materials as their bars.
icons={
"heart":([(21,32.5),(9,20.5),(8,15.2),(11.5,10.4),(17,10.1),(21,14.1),(25,10.1),(30.5,10.4),(34,15.2),(33,20.5)],
         "#ff60cd","#ffb5f0","#cff2ff",
         [(10,15),(13,11.8),(17,11.7),(21,15.8),(25,11.7),(29.2,11.8),(32,15.4)]),
"gem":([(21,7.3),(29.5,15),(29.5,27),(21,35),(12.5,27),(12.5,15)],
       "#36dcfa","#95fbff","#e1fbff",
       [(14,16),(21,9.5),(28,16)]),
"bolt":([(18,7.9),(32,7.9),(25.7,18.3),(32.4,18.3),(14.6,35),(18.7,23),(11.1,23)],
        "#ffca48","#ffe887","#fff4d8",
        [(13.3,21),(19.3,9.6),(29,9.6)]),
}
for name,(shape,c,light,top,gleam) in icons.items():
    m=Image.new("L",(42*S,42*S))
    poly(ImageDraw.Draw(m),shape,255)
    halo=soft_fringe(m)
    im=overlay(halo.getchannel("A"),c)
    d=ImageDraw.Draw(im)
    poly(d,shape,c)
    stroke(d,shape,top,1.35)
    stroke(d,gleam,light,1.2,False)
    if name=="gem":
        poly(d,[(21,10),(28,16),(21,21),(14,16)],light)
        poly(d,[(21,21),(28,16),(28,26.5),(21,33)],"#30c4fb")
        stroke(d,[(15.7,18),(15.7,24.5)],"#d0fbff",.85,False)
    elif name=="heart":
        stroke(d,[(11.5,18),(13.1,15),(15.4,14.9)],"#ffe3f8",1.3,False)
        stroke(d,[(20.5,29),(30.5,19)],"#ff91e3",.78,False)
    else:
        stroke(d,[(20,10.5),(16,19.5),(20,19.5),(17.2,28.7)],"#fff4c4",.9,False)
    emit(im.resize((84,84),Image.Resampling.LANCZOS),name)
