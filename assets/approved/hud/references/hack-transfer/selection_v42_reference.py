"""Orthographic prism treatment for the current 2D meadow, rendered as depth layers."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFilter,ImageChops,ImageFont
import numpy as np
import math
P=Path(__file__).parent
S=2
L,T,R,B=984,230,1280,575
SIZE=((R-L)*S,(B-T)*S)
FONT=ImageFont.truetype(str(P.parent/'hack-neon-v1/Pixel.ttf'),16)
RES=Image.Resampling.LANCZOS
def empty(mode='RGBA'):
 return Image.new(mode,SIZE)
def loc(xy):
 return round((xy[0]-L)*S),round((xy[1]-T)*S)
def poly(a,pts,fill):
 ImageDraw.Draw(a).polygon([loc(x) for x in pts],fill=fill)
def line(a,pts,fill,w=1):
 ImageDraw.Draw(a).line([loc(x) for x in pts],fill=fill,width=max(1,round(w*S)),joint='curve')
def clip(a,m):
 a.putalpha(ImageChops.multiply(a.getchannel('A'),m));return a
def fade(p):
 p=max(0.,min(1.,p));return p*p*(3-2*p)
def lerp(a,b,f):
 return a[0]+(b[0]-a[0])*f,a[1]+(b[1]-a[1])*f
def base_vertices(t):
 # Same motion as author ref: the whole prism grows from a fixed back corner.
 q=fade(t/.22)
 # Wider and lower near face, smaller lifted rear face: depth is not a second flat label.
 F0=(1008.,241.)
 F1=(1008+31+187*q,241-1.6*q)
 F2=(1008+33+189*q,241+25+231*q)
 F3=(1008+2*q,241+27+233*q)
 N0=lerp((1016,248),(1036,279),q)
 N1=lerp((1048,248),(1274,280),q)
 N2=lerp((1048,271),(1274,554),q)
 N3=lerp((1016,271),(1035,554),q)
 return F0,F1,F2,F3,N0,N1,N2,N3
def actual_vertices(t):
 final=base_vertices(1.)
 seed=final[0]
 f=fade(t/.16)
 return tuple(lerp(seed,v,f) for v in final)
EDGES=((0,1),(1,2),(2,3),(3,0),(4,5),(5,6),(6,7),(7,4),(0,4),(1,5),(2,6),(3,7))
assert len(EDGES)==len(set(tuple(sorted(e)) for e in EDGES))==12
def bits(dest,face,t,cols,step,speed,opacity):
 p0,p1,p2,p3=face
 mask=empty('L')
 poly(mask,face,255)
 code=empty();d=ImageDraw.Draw(code)
 h=p3[1]-p0[1]
 if h<14:return
 for j in range(cols):
  v=(j+1)/(cols+1)
  top=lerp(p0,p1,v);bottom=lerp(p3,p2,v)
  lane=31*j+7*(j*j%3)
  slide=t*speed*(.85+.08*(j%3))+lane
  offset=slide%step
  for k in range(-1,int(h/step)+1):
   dist=k*step+offset
   if dist<3 or dist>h-3:continue
   x,y=lerp(top,bottom,dist/h)
   value=str(int((j*7+k*3+int(slide/step))%5>=2))
   alpha=int(opacity*(.57+.14*((k+j*3)%4)))
   d.text(loc((x,y)),value,font=FONT,fill=(207,250,255,alpha),anchor='mm',
    stroke_width=1,stroke_fill=(46,111,169,round(alpha*.32)))
 dest.alpha_composite(clip(code,mask))
def cold_tree(original,t,alpha,enable_glitch=True):
 tree=np.asarray(original).copy()
 yy,xx=np.indices(tree.shape[:2])
 rgb=tree[:,:,:3].astype(float)
 lum=.24*rgb[:,:,0]+.62*rgb[:,:,1]+.14*rgb[:,:,2]
 blue=np.stack((np.clip(45+.59*lum,0,255),np.clip(118+.57*lum,0,255),np.clip(170+.44*lum,0,255)),axis=-1)
 row=(t*.59)%1.12*tree.shape[0]
 scan=np.exp(-((yy-row)/(tree.shape[0]*.059))**2)
 mix=(.43+.09*scan)*alpha
 tree[:,:,:3]=np.uint8(np.round(rgb*(1-mix[:,:,None])+blue*mix[:,:,None]))
 a=Image.fromarray(tree,'RGBA')
 # Short, local 2–5 px channel offsets, staggered rather than repeated full-area flashes.
 for start,length,at,sgn in [(0.23,.155,.20,1),(.41,.14,.56,-1),(.92,.10,.41,1),(1.2,.125,.79,-1),(1.9,.12,.34,1)]:
  wave=t%2.32
  if not enable_glitch or not start<=wave<start+length:continue
  strength=math.sin(math.pi*(wave-start)/length)
  y=round(at*a.height);h=round((3+4*strength)*S);d=round((1+3*strength)*S)*sgn
  strip=Image.new('RGBA',(a.width,h))
  original_strip=a.crop((0,y,a.width,y+h))
  strip.alpha_composite(original_strip,(d,0))
  under=original_strip.copy();under.alpha_composite(strip);strip=under
  light=Image.new('RGBA',strip.size,'#b7f6ff')
  light.putalpha(strip.getchannel('A').point(lambda k:round(k*.56*strength)))
  strip.alpha_composite(light)
  a.paste(strip,(0,y))
 # The original silhouette is the absolute effect boundary.
 # Offset stripes may alter RGB inside it, but never move alpha or affect the cube.
 silhouette=original.getchannel('A')
 if .15<t<.56:
  edge=ImageChops.subtract(silhouette,silhouette.filter(ImageFilter.MinFilter(7)))
  field=xx/max(1,a.width-1)*.52+yy/max(1,a.height-1)*.48
  p=(t-.15)/.41
  pulse=np.exp(-((field-(p*1.35-.16))/.095)**2)*math.sin(math.pi*p)**.40
  m=Image.fromarray(np.uint8(np.asarray(edge)*pulse*.88))
  violet=Image.new('RGBA',a.size,'#ffd9fb');violet.putalpha(m)
  a.alpha_composite(violet)
 a.putalpha(silhouette)
 return a
def apply(world,clean,tree,tree_xy,t):
 pts=actual_vertices(t)
 f0,f1,f2,f3,n0,n1,n2,n3=pts
 mask=empty('L');poly(mask,[f0,f1,n1,n2,n3,f3],255)
 layer=clean.crop((L,T,R,B)).resize(SIZE,RES)
 # All planes are projected from one actual solid: the rear wall, floor and lid
 # are painted behind the subject. Their three different opacity levels define the volume.
 back=empty()
 poly(back,(f0,f1,f2,f3),(112,229,253,27))
 poly(back,(f3,f2,n2,n3),(106,223,248,55))
 poly(back,(f0,f1,n1,n0),(194,253,255,36))
 poly(back,(f0,n0,n3,f3),(128,236,255,32))
 for j in (1,2,3):
  u=j*.25
  line(back,[lerp(f3,f2,u),lerp(n3,n2,u)],(142,222,255,78),.8)
 for j in (1,2):
  u=j/3
  line(back,[lerp(f3,n3,u),lerp(f2,n2,u)],(142,222,255,67),.8)
 bits(back,(f0,f1,f2,f3),t,8,24,82,164)
 bits(back,(f0,n0,n3,f3),t+.18,2,24,97,100)
 # Rear frame passes *behind* the object. No overprint on the canopy.
 rear=empty();rear_halo=empty()
 for u,v in EDGES[:4]:
  line(rear_halo,[pts[u],pts[v]],(88,217,247,165),5)
  line(rear,[pts[u],pts[v]],(68,160,209,211),2.6)
  line(rear,[pts[u],pts[v]],(178,240,255,234),1.45)
 for x,y in pts[:4]:
  d=1.6;poly(rear,[(x-d,y-d),(x+d,y-d),(x+d,y+d),(x-d,y+d)],'#c6f7ff')
 back.alpha_composite(rear_halo.filter(ImageFilter.GaussianBlur(2.2*S)))
 back.alpha_composite(rear)
 layer.alpha_composite(clip(back,mask))
 # Local contact on the projected grid, under the roots and in front of the rear edge.
 contact=empty()
 xy=loc((tree_xy[0]+tree.width/2,tree_xy[1]+tree.height-4))
 ImageDraw.Draw(contact).ellipse((xy[0]-round(tree.width*.42)*S,xy[1]-5*S,xy[0]+round(tree.width*.42)*S,xy[1]+5*S),fill=(64,155,201,60))
 layer.alpha_composite(clip(contact.filter(ImageFilter.GaussianBlur(1.7*S)),mask))
 # Tree stands at the middle depth of the floor, no levitation. Only the part
 # of the trunk/crown covered by the expanding cube changes, preserving alpha.
 clean_tree=tree.resize((tree.width*S,tree.height*S),RES)
 pos=loc(tree_xy)
 layer.alpha_composite(clean_tree,pos)
 scene_override=empty();scene_override.alpha_composite(cold_tree(clean_tree,t,fade(t/.32)),pos)
 layer.alpha_composite(clip(scene_override,mask))
 front=empty()
 poly(front,(n0,n1,n2,n3),(164,243,255,10))
 poly(front,(f1,n1,n2,f2),(129,233,255,34))
 bits(front,(n0,n1,n2,n3),t+.27,4,36,101,58)
 layer.alpha_composite(clip(front,mask))
 # Every edge is continuous. Rear ones are deliberately translucent yet legible
 # even through the tree, providing the same X-ray reading as the reference.
 glow=empty();beam=empty()
 for j,(u,v) in enumerate(EDGES[4:],4):
  far=False;near=4<=j<8
  line(glow,[pts[u],pts[v]],(72,236,255,182 if far else 238),4.7 if far else 6.5)
  line(beam,[pts[u],pts[v]],(51,195,222,158 if far else 198),2.7 if near else 2.2)
  line(beam,[pts[u],pts[v]],(180,237,255,218) if far else (219,255,255,255),1.2 if far else 1.65)
 for j,(x,y) in enumerate(pts[4:],4):
  d=1.6 if j<4 else 2.05
  poly(beam,[(x-d,y-d),(x+d,y-d),(x+d,y+d),(x-d,y+d)],(180,244,255,238) if j<4 else '#efffff')
 bloom=glow.filter(ImageFilter.GaussianBlur(3.0*S))
 layer.alpha_composite(bloom)
 layer.alpha_composite(beam)
 coverage=ImageChops.lighter(mask,ImageChops.lighter(beam.getchannel('A'),bloom.getchannel('A')))
 coverage=ImageChops.lighter(coverage,rear.getchannel('A'))
 world.paste(layer.resize((R-L,B-T),RES),(L,T),coverage.resize((R-L,B-T),RES))
