"""Render the existing Yuki case with a 0.43 multiplier on all physical Z dimensions."""
import argparse
from pathlib import Path
import sys
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("archive_dir", type=Path, help="Extracted original Yuki pastel-sticker source archive")
parser.add_argument("--proof", type=Path, required=False, help="Optional output PNG for the before/after model")
args = parser.parse_args()
sys.path.insert(0,str(args.archive_dir.resolve()))
from geometry import BACK_ART, keyboard, front_art, padded_slab, Image, ImageDraw, math, W, H
ORIGINAL_FRAMES = [
	None,
	None,
	None,
	None,
	None,
	None,
	None,
	None,
	[0, 0, 0, 238, 135, 360, 584, 238, 135],
	[0, 240, 0, 284, 159, 360, 545, 284, 159],
	[0, 526, 0, 324, 182, 360, 514, 324, 182],
	[0, 852, 0, 360, 209, 360, 484, 360, 209],
	[0, 1214, 0, 390, 227, 358, 465, 390, 227],
	[0, 0, 229, 414, 238, 360, 454, 414, 238],
	[0, 416, 229, 433, 256, 359, 440, 433, 256],
	[0, 851, 229, 450, 260, 360, 434, 450, 260],
	[0, 1303, 229, 464, 268, 360, 428, 464, 268],
	[0, 0, 499, 480, 272, 360, 424, 480, 272],
	[0, 482, 499, 492, 280, 360, 418, 492, 280],
	[0, 976, 499, 500, 281, 360, 416, 500, 281],
	[0, 0, 782, 502, 280, 360, 416, 502, 280],
	[0, 504, 782, 507, 280, 360, 416, 507, 280],
	[0, 1013, 782, 507, 282, 360, 416, 507, 282],
	[0, 0, 1066, 507, 282, 360, 416, 507, 282],
	[0, 509, 1066, 507, 277, 360, 421, 507, 277],
	[0, 1018, 1066, 507, 278, 360, 420, 507, 278],
	[0, 0, 1350, 507, 279, 360, 419, 507, 279],
	[0, 509, 1350, 509, 275, 358, 419, 509, 275],
	[0, 1020, 1350, 507, 275, 360, 418, 507, 275],
	[1, 0, 0, 508, 271, 360, 418, 508, 271],
	[1, 510, 0, 505, 268, 362, 420, 505, 268],
	[1, 1017, 0, 503, 264, 364, 418, 503, 264],
	[1, 0, 273, 499, 270, 368, 408, 499, 270],
	[1, 501, 273, 498, 294, 370, 380, 498, 294],
	[1, 1001, 273, 498, 319, 370, 351, 498, 319],
	[1, 0, 594, 496, 341, 372, 324, 496, 341],
	[1, 498, 594, 496, 362, 372, 298, 496, 362],
	[1, 996, 594, 498, 380, 374, 276, 498, 380],
	[1, 0, 976, 498, 396, 376, 258, 498, 396],
	[1, 500, 976, 497, 406, 377, 244, 497, 406],
	[1, 999, 976, 498, 408, 378, 234, 498, 408],
	[1, 0, 1386, 494, 414, 380, 228, 494, 414],
	[1, 496, 1386, 494, 413, 380, 225, 494, 413],
	[1, 992, 1386, 492, 411, 382, 224, 492, 411],
	[2, 0, 0, 490, 405, 382, 225, 490, 405],
	[2, 492, 0, 488, 404, 382, 226, 488, 404],
	[2, 982, 0, 486, 402, 384, 226, 486, 402],
	[2, 0, 407, 486, 398, 384, 228, 486, 398],
	[2, 488, 407, 486, 400, 384, 226, 486, 400],
	[2, 976, 407, 486, 400, 384, 226, 486, 400],
	[2, 0, 809, 486, 400, 384, 226, 486, 400],
	[2, 488, 809, 486, 399, 384, 227, 486, 399],
	[2, 976, 809, 486, 399, 384, 227, 486, 399],
	[2, 0, 1211, 486, 402, 384, 224, 486, 402],
	[2, 488, 1211, 490, 404, 382, 226, 490, 404],
	[2, 980, 1211, 516, 428, 366, 218, 516, 428],
	[3, 0, 0, 578, 482, 332, 202, 578, 482],
	[3, 580, 0, 666, 543, 282, 176, 666, 543],
	[3, 0, 545, 760, 559, 220, 150, 774, 569],
	[3, 762, 545, 760, 532, 184, 118, 858, 601],
	[3, 0, 1106, 760, 520, 158, 80, 934, 639],
	[3, 762, 1106, 760, 522, 148, 43, 984, 676],
	[4, 0, 0, 760, 551, 148, 6, 984, 713],
]
CASE=.43
BODY=[(-.252,.071),(-.176,.010),(-.056,.008),(.011,.046)]
LID=[(0.,.047),(.043,.008),(.133,.008),(.179,.049)]
PAL=('#ed88b9','#bc93dc','#92bce8','#8cdacb','#f4bd94')
KEYS=keyboard()
def smooth(x):
 x=min(1,max(0,x)); return x*x*(3-2*x)
def lerp(a,b,t):return a+(b-a)*t
def screen(i,wall):
 f=front_art();d=ImageDraw.Draw(f)
 # Original geometry, with the old pose clip's star appearing before the wallpaper.
 d.rounded_rectangle((73,69,827,491),radius=27,fill='#382438')
 boot=Image.new('RGBA',(755,423),'#f8ddeb');g=ImageDraw.Draw(boot)
 for y in range(423):
  t=y/422; g.line((0,y,755,y),fill=tuple(round(lerp(a,b,t)) for a,b in zip((255,245,251),(244,210,231))))
 x,y=377,166
 pts=[(x,y-24),(x+6,y-5),(x+20,y),(x+6,y+5),(x,y+24),(x-6,y+5),(x-20,y),(x-6,y-5)]
 g.polygon(pts,fill='#b45d99')
 g.rounded_rectangle((280,209,474,225),radius=8,fill='#fff5fc',outline='#c996c1',width=2)
 frac=smooth((i-39)/14)
 for j,c in enumerate(PAL):
  lo=284+37*j;hi=min(lo+36,284+185*frac)
  if hi>lo: g.rectangle((lo,213,hi,221),fill=c)
 p=smooth((i-38)/6)
 canvas=Image.blend(Image.new('RGBA',boot.size,'#382438'),boot,p)
 z=smooth((i-55)/9)
 canvas=Image.blend(canvas,wall.resize(boot.size).convert('RGBA'),z*.90)
 mask=Image.new('L',canvas.size); ImageDraw.Draw(mask).rounded_rectangle((0,0,754,422),radius=28,fill=255)
 f.paste(canvas,(73,69),mask)
 return f
def view(angle,ya,pi,thickness,i,wall):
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
 lid=padded_slab(2.82,1.61,.245,scales(LID),form,pose,0 if inner else 3,screen(i,wall) if inner else BACK_ART,inner)
 base.alpha_composite(lid)
 return base
def stage(i):
 h=smooth((i-26)/(42-26))
 zoom=smooth((i-54)/9)
 return lerp(109*h,92,zoom), lerp(lerp(-13,-12,h),0,zoom), lerp(lerp(49,25,h),0,zoom)
def layout(original,large,thin):
 # Use the old clip's camera travel to place old and thin renders with one
 # transform. We never normalize the new silhouette back to old thickness.
 x,y,w,h=original[5:]
 old=large.getbbox(); now=thin.getbbox()
 z=min(w/(old[2]-old[0]),h/(old[3]-old[1]))
 ox=x+(w-z*(old[2]-old[0]))/2-old[0]*z
 oy=y+(h-z*(old[3]-old[1]))/2-old[1]*z
 target=[round(now[0]*z+ox),round(now[1]*z+oy),max(1,round((now[2]-now[0])*z)),max(1,round((now[3]-now[1])*z))]
 im=thin.crop(now)
 # Retain resolution for the screen zoom; small sprites never grow beyond this without cropping.
 im.thumbnail((min(1120,round(target[2]*1.18)),min(740,round(target[3]*1.18))),Image.Resampling.LANCZOS)
 return im,target
if __name__=='__main__':
 root=Path(__file__).resolve().parents[1]
 script=root/'ui/meadows_slice/meadow_yuki_opening.gd'
 s=script.read_text()
 old=ORIGINAL_FRAMES
 out=root/'assets/meadows_slice/ui/notebook/restored'
 wall=Image.open(out/'wall-1.webp')
 frames=[]; info=[]
 for i,coords in enumerate(old):
  if coords is None:
   frames.append(None);continue
  a,y,p=stage(i)
  thick=view(a,y,p,1,i,wall)
  thin=view(a,y,p,CASE,i,wall)
  frames.append(layout(coords,thick,thin))
  if i in (18,44,60):
   info.append((i,thick,thin))
 side=1860; page=Image.new('RGBA',(side,side)); pages=[]; timeline=[]; u=v=row=0
 for frame in frames:
  if frame is None: timeline.append(None);continue
  im,rect=frame
  if u+im.width+3>side:u=0;v+=row+3;row=0
  if v+im.height+3>side:
   pages.append(page);page=Image.new('RGBA',(side,side));u=v=row=0
  page.alpha_composite(im,(u,v))
  timeline.append([len(pages),u,v,im.width,im.height]+rect)
  u+=im.width+3;row=max(row,im.height)
 pages.append(page)
 for j,page in enumerate(pages):
  box=page.getbbox()
  page.crop((0,0,box[2],box[3])).save(out/f'thin-opening-{j}.webp',quality=78,method=4)
 preloads='\n'.join(f'\tpreload("res://assets/meadows_slice/ui/notebook/restored/thin-opening-{i}.webp"),' for i in range(len(pages)))
 before=s.split('const ATLAS :=')[0]
 after=s.split('const SHADE :=',1)[1]
 table='\n'.join('\t'+str(r).replace('None','null')+',' for r in timeline)
 script.write_text(before+'const ATLAS := [\n'+preloads+'\n]\nconst FRAMES := [\n'+table+'\n]\nconst SHADE :='+after)
 chart=Image.new('RGB',(960,858),'#f3dae8')
 for j,(i,thick,thin) in enumerate(info):
  merged=Image.new('RGBA',(W,H))
  for col,im in enumerate((thick,thin)):
   bb=thick.getbbox(); box=(bb[0]-5,bb[1]-5,bb[2]+5,bb[3]+5)
   tile=im.crop(box);tile.thumbnail((460,274),Image.Resampling.LANCZOS)
   chart.paste(tile,(col*480+(480-tile.width)//2,j*286+(286-tile.height)//2),tile)
 if args.proof: chart.save(args.proof)
 print(len(pages),'pages and',len(frames),'frames')
