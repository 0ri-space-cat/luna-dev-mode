"""Render the existing Yuki case with a 0.43 multiplier on all physical Z dimensions."""
import argparse
from pathlib import Path
import sys
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("archive_dir", type=Path, help="Extracted original Yuki pastel-sticker source archive")
args = parser.parse_args()
sys.path.insert(0,str(args.archive_dir.resolve()))
from geometry import BACK_ART, keyboard, front_art, padded_slab, Image, ImageDraw, math, W, H
CASE=.43
BODY=[(-.252,.071),(-.176,.010),(-.056,.008),(.011,.046)]
LID=[(0.,.047),(.043,.008),(.133,.008),(.179,.049)]
PAL=('#ed88b9','#bc93dc','#92bce8','#8cdacb','#f4bd94')
KEYS=keyboard()
def smooth(x):
 x=min(1,max(0,x)); return x*x*(3-2*x)
def lerp(a,b,t):return a+(b-a)*t
def screen(t):
 f=front_art()
 d=ImageDraw.Draw(f)
 lane=(73,69,827,491)
 d.rounded_rectangle(lane,radius=27,fill='#382438')
 boot=Image.new('RGBA',(755,423),'#f8ddeb');g=ImageDraw.Draw(boot)
 for y in range(423):
  u=y/422
  g.line((0,y,755,y),fill=tuple(round(lerp(a,b,u)) for a,b in zip((255,245,251),(244,210,231))))
 x,y=377,166
 pts=[(x,y-24),(x+6,y-5),(x+20,y),(x+6,y+5),(x,y+24),(x-6,y+5),(x-20,y),(x-6,y-5)]
 g.polygon(pts,fill='#b45d99')
 g.rounded_rectangle((280,209,474,225),radius=8,fill='#ffeffb',outline='#c996c1',width=2)
 frac=smooth((t-1.11)/.55)
 for j,c in enumerate(PAL):
  lo=284+37*j;hi=min(lo+36,284+185*frac)
  if hi>lo: g.rectangle((lo,213,hi,221),fill=c)
 canvas=Image.blend(Image.new('RGBA',boot.size,'#382438'),boot,smooth((t-1.05)/.23))
 mask=Image.new('L',canvas.size); ImageDraw.Draw(mask).rounded_rectangle((0,0,754,422),radius=27,fill=255)
 f.paste(canvas,(73,69),mask)
 return f
def view(angle,ya,pi,thickness,t):
 ang=math.radians(angle); yaw,p=map(math.radians,(ya,pi))
 ca,sa,cy,sy,cp,sp=math.cos(ang),math.sin(ang),math.cos(yaw),math.sin(yaw),math.cos(p),math.sin(p)
 def depth(v):x,y,z=v;return (-sy*x+cy*y)*cp+z*sp
 def pos(v):
  x,y,z=v;y0=-sy*x+cy*y;pers=1/(1-depth(v)*.105);scale=226
  return (630+scale*(cy*x+sy*y)*pers,425+scale*(y0*sp-z*cp)*pers)
 pose=(pos,depth)
 scales=lambda rings:[(z*thickness,k) for z,k in rings]
 base=padded_slab(2.84,1.62,.26,scales(BODY),lambda x,y,z:(x,y,z),pose,3,KEYS)
 if angle>1:
  draw=ImageDraw.Draw(base);a,b=pos((-1.02,.022,.069*thickness)),pos((1.02,.022,.069*thickness))
  draw.line((a,b),fill='#b4548d',width=max(2,round(34*thickness)))
  draw.line((a,b),fill='#ed83b8',width=max(2,round(28*thickness)))
  draw.line([(x,y-8*thickness) for x,y in (a,b)],fill='#ffb9dc',width=max(1,round(5*thickness)))
 def form(x,v,off):return (x,v*ca-off*sa,.056*thickness+v*sa+off*ca)
 inner=math.sin(ang-p)>.01
 lid=padded_slab(2.82,1.61,.245,scales(LID),form,pose,0 if inner else 3,screen(t) if inner else BACK_ART,inner)
 base.alpha_composite(lid)
 return base
def stage(t):
 hinge=smooth((t-.52)/.67)
 face=smooth((t-1.37)/.34)
 return lerp(105*hinge,90,face),lerp(-13+4*hinge,0,face),lerp(49-22*hinge,0,face)

def frame(t):
 picture=view(*stage(t),CASE,t)
 # Off-screen rise and camera travel share one anchor; no silhouette matching.
 rise=smooth(t/.60)
 z=lerp(.49,.82,rise)
 x=lerp(573,629,rise)
 y=lerp(804,538,rise)
 if t>=1.72:
  # Analytically derive the aperture of the same view at the front-facing pose.
  # At 90° / 0° / 0° its vertical edges have constant camera depth.
  k=.047
  x0,x1=-2.82/2+k,2.82/2-k
  v0,v1=k,1.61-k
  start=(x0+(x1-x0)*73/899, v1-(v1-v0)*69/559)
  end=(x0+(x1-x0)*827/899, v1-(v1-v0)*491/559)
  xy=lambda p:(630+226*p[0],425-226*(.056*CASE+p[1]))
  tl,br=xy(start),xy(end)
  m=[(u-630)*z+x if i%2==0 else (u-425)*z+y for i,u in enumerate((*tl,*br))]
  return picture,(z,x,y),m
 return picture,(z,x,y),None

if __name__=='__main__':
 root=Path(__file__).resolve().parents[1]
 out=root/'assets/meadows_slice/ui/notebook/restored'
 script=root/'ui/meadows_slice/meadow_yuki_opening.gd'
 side=1850; page=Image.new('RGBA',(side,side)); pages=[]; timeline=[]; u=v=row=0
 for n in range(105):
  im,(z,x,y),aperture=frame(n/60)
  bb=im.getbbox()
  rect=[round((bb[0]-630)*z+x,3),round((bb[1]-425)*z+y,3),
        round((bb[2]-bb[0])*z,3),round((bb[3]-bb[1])*z,3)]
  if rect[1]>=720:
   timeline.append(None); continue
  im=im.crop(bb)
  # Preserve extra texels on the last frame for the screen zoom.
  if n<104: im.thumbnail((round(rect[2]*1.09),round(rect[3]*1.09)),Image.Resampling.LANCZOS)
  if u+im.width+3>side:u=0;v+=row+3;row=0
  if v+im.height+3>side:
   pages.append(page);page=Image.new('RGBA',(side,side));u=v=row=0
  page.alpha_composite(im,(u,v))
  timeline.append([len(pages),u,v,im.width,im.height]+rect)
  u+=im.width+3;row=max(row,im.height)
 pages.append(page)
 for j,page in enumerate(pages):
  box=page.getbbox()
  page.crop((0,0,box[2],box[3])).save(out/f'glide-opening-{j}.webp',quality=84,method=4)
 preloads='\n'.join(f'\tpreload("res://assets/meadows_slice/ui/notebook/restored/glide-opening-{i}.webp"),' for i in range(len(pages)))
 table='\n'.join('\t'+str(r).replace('None','null')+',' for r in timeline)
 s=script.read_text()
 after=s.split('var _frame',1)[1]
 a,b,c,d=aperture
 script.write_text(s.split('const ATLAS :=')[0]+f'const APERTURE := Rect2({a:.3f}, {b:.3f}, {c-a:.3f}, {d-b:.3f})\n'+
                   'const ATLAS := [\n'+preloads+'\n]\nconst FRAMES := [\n'+table+'\n]\n\nvar _frame'+after)
 print(len(pages),'pages and',len(timeline),'frames')
