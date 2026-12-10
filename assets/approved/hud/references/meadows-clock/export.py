"""Export four generated Signal artworks with the light orbital text treatment."""
from pathlib import Path
import sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops
atlas=Image.open(sys.argv[1]).convert("RGB")
out=Path(sys.argv[2]);out.mkdir(parents=True,exist_ok=True)
phase=("morning","day","evening","night")
W,H=194,69; S=4
scale=lambda r:tuple(round(v*S) for v in r)
colors=("#4f2163","#162a72","#3d2068","#292046")
edges=("#fdcaac","#9cfff0","#ffc5ed","#9cdcff")
for j,name in enumerate(phase):
 y0,y1=round(atlas.height*j/4),round(atlas.height*(j+1)/4)
 cel=atlas.crop((0,y0,atlas.width,y1)).resize(scale((191,64)),Image.Resampling.LANCZOS)
 frame=Image.new("RGBA",scale((W,H)))
 frame.alpha_composite(cel.convert("RGBA"),scale((1.5,1.5)))
 # Time stays dynamic in Godot; use only a subtle elliptical backing from 05.
 shadow=Image.new("RGBA",frame.size)
 d=ImageDraw.Draw(shadow)
 color=tuple(bytes.fromhex(colors[j][1:]))+(146,)
 d.ellipse(scale((111,8,189,62)),fill=color)
 frame.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(10*S)))
 a=Image.new("L",frame.size); d=ImageDraw.Draw(a)
 d.rounded_rectangle(scale((1.5,1.5,192.5,65.5)),radius=14*S,fill=255)
 frame.putalpha(ImageChops.multiply(a,frame.getchannel("A")))
 d=ImageDraw.Draw(frame)
 d.rounded_rectangle(scale((1.9,1.9,192.1,65.1)),radius=14*S,outline=edges[j]+"b5",width=2)
 d.line(scale((130,53.0,170,53.0)),fill=edges[j]+"85",width=3)
 frame.save(out/(name+".webp"),lossless=True,method=6,exact=True)
