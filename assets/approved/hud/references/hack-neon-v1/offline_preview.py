from pathlib import Path
from PIL import Image,ImageDraw,ImageFont,ImageFilter,ImageColor
import numpy as np
import math,sys,subprocess
P=Path(__file__).parent
S=1.5
W,H=1280,720
CW,CH=int(W*S),int(H*S)
def z(x):return round(x*S)
def box(b):return tuple(z(i) for i in b)
def R(b,r,fill=None,outline=None,w=1,ctx=None):ctx.rounded_rectangle(box(b),radius=z(r),fill=fill,outline=outline,width=max(1,z(w)))
def E(b,fill=None,outline=None,w=1,ctx=None):ctx.ellipse(box(b),fill=fill,outline=outline,width=max(1,z(w)))
def L(coords,c,w,ctx=None):ctx.line([box(x) for x in coords],fill=c,width=max(1,z(w)),joint="curve")
fonts={}
def F(n,b=False):
 k=(n,b)
 if k not in fonts:fonts[k]=ImageFont.truetype(str(P/('NotoSans-Bold.ttf' if b else 'NotoSans-Regular.ttf')),z(n))
 return fonts[k]
def T(d,x,y,s,n,color='#f8eeff',bold=False,anchor=None):d.text(box((x,y)),s,font=F(n,bold),fill=color,anchor=anchor)
def TP(d,x,y,s,n,color='#f8eeff',anchor=None):
 k=('pixel',n)
 if k not in fonts:fonts[k]=ImageFont.truetype(str(P/'Pixel.ttf'),z(n))
 d.text(box((x,y)),s,font=fonts[k],fill=color,anchor=anchor)
def imalpha():
 return Image.new('RGBA',(CW,CH),(0,0,0,0))
def layershift(layer,x,y):return ImageChops.offset(layer,z(x),z(y))
def glow(im,b,r,c,blur,thick=2,solid=False):
 if isinstance(c,str):c=ImageColor.getrgb(c)+(255,)
 x0,y0,x1,y1=b;ext=int(blur*3+2)
 a=Image.new('RGBA',box((x1-x0+2*ext,y1-y0+2*ext)))
 R((ext,ext,ext+x1-x0,ext+y1-y0),r,c if solid else None,None if solid else c,thick,ImageDraw.Draw(a))
 a=a.filter(ImageFilter.GaussianBlur(z(blur)))
 im.alpha_composite(a,box((x0-ext,y0-ext)))
def grad(im,b,r,c0,c1,outline=None,w=1):
 a0=np.array(ImageColor.getrgb(c0));a1=np.array(ImageColor.getrgb(c1))
 x0,y0,x1,y1=box(b);h=y1-y0+1;ww=x1-x0+1
 pix=np.round(np.linspace(a0,a1,h)).astype('uint8')[:,None,:].repeat(ww,axis=1)
 mask=Image.new('L',(ww,h))
 ImageDraw.Draw(mask).rounded_rectangle((0,0,ww-1,h-1),radius=z(r),fill=255)
 layer=Image.fromarray(pix).convert('RGBA');layer.putalpha(mask)
 im.alpha_composite(layer,(x0,y0))
 if outline:R(b,r,None,outline,w,ImageDraw.Draw(im))
icons={}
def ico(im,id,x,y,side,alpha=1.):
 if id not in icons:
  f=P/'icons'/f'{id}.png'
  icons[id]=Image.open(f).convert('RGBA') if f.exists() else None
 img=icons[id]
 if img is None:return
 im2=img.resize((z(side),z(side)),Image.Resampling.LANCZOS)
 if alpha<1:im2.putalpha(im2.getchannel('A').point(lambda k:round(k*alpha)))
 im.alpha_composite(im2,box((x,y)))
def star(d,x,y,r,c):
 p=[(x,y-r),(x+r*.23,y-r*.25),(x+r,y),(x+r*.23,y+r*.25),(x,y+r),(x-r*.23,y+r*.25),(x-r,y),(x-r*.23,y-r*.25)]
 d.polygon([box(q) for q in p],fill=c)
Y,X=np.mgrid[:CH,:CW]
arr=np.zeros((CH,CW,3),float);arr[:]=[21,15,34]
def wash(x,y,w,h,tone):
 arr[:]+=np.array(tone)*np.exp(-(((X-z(x))/z(w))**2+((Y-z(y))/z(h))**2)/2)[...,None]
wash(364,290,300,225,[34,21,59]);wash(1130,630,360,330,[20,10,37]);wash(170,685,190,192,[14,2,43])
back=Image.fromarray(np.uint8(arr)).convert('RGBA')
d=ImageDraw.Draw(back)
for x,y,s in [(72,620,6),(605,288,9),(617,558,4),(1189,675,7),(1169,42,5),(548,115,5),(550,443,4),(1227,154,6),(660,667,5),(48,206,3),(610,150,4),(291,609,3),(1214,350,4),(1107,669,4),(554,566,5)]:
 star(d,x,y,s,(205,162,251,120))
L([(78,76),(111,76)],'#be99ff',2,d);T(d,127,68,'L U N A   /   В И З У А Л Ь Н А Я   П Р О Б А',11,'#cfb5ee',True)
T(d,77,99,'Магический',52,bold=True);T(d,77,151,'интерфейс',52,bold=True);T(d,79,222,'Гладкая графика · пиксельный шрифт',17,'#d7c5e1')
T(d,78,281,'01  /  РЕСУРСЫ ЛУНЫ',12,'#c7a8e8',True)
T(d,671,52,'02  /  ОКНО ВЗЛОМА',12,'#c7a8e8',True)
L([(848,61),(1197,61)],(163,115,204,82),1,d)
glow(back,(77,321,219,463),71,(182,91,254,229),11,7)
glow(back,(77,321,219,463),71,(228,134,255,255),4,4)
d=ImageDraw.Draw(back)
E((77,321,219,463),'#48265f','#e3b5ff',2,d)
E((83,327,213,457),'#351c53','#f8e6ff',1,d)
src=Image.open(P/'portrait.webp').convert('RGBA')
portrait=src.resize((z(170),z(170)),Image.Resampling.LANCZOS)
sq=Image.new('RGBA',box((128,128)))
sq.alpha_composite(portrait,(-z(21),z(0)))
mask=Image.new('L',sq.size)
ImageDraw.Draw(mask).ellipse((0,0,sq.width-1,sq.height-1),fill=255)
sq.putalpha(Image.fromarray((np.array(sq.getchannel('A')).astype(float)*np.array(mask)/255).astype('uint8')))
back.alpha_composite(sq,box((84,328)))
metrics=[('Здоровье','100 / 100','health',1.0,'#ffb5ec','#da2da8','#ffd8f5',(250,65,191,213)),('Мана','68 / 80','mana',.85,'#a5efff','#087fd9','#c9fbff',(47,202,255,209)),('Выносливость','92 / 100','stamina',.92,'#ffde87','#e79229','#fff0b0',(255,178,61,208))]
for i,(label,val,id,siz,hi,lo,edge,halo) in enumerate(metrics):
 y=322+i*46
 glow(back,(275,y+28,275+258*siz,y+38),5,halo,13,3,True)
 glow(back,(275,y+28,275+258*siz,y+38),5,halo,4,3,True)
 ico(back,id,237,y+5,28)
 d=ImageDraw.Draw(back);TP(d,276,y+4,label,10);TP(d,532,y+4,val,10,anchor='ra')
 R((275,y+28,533,y+38),5,'#2b1d3f','#c4a4e459',1,d)
 grad(back,(275,y+28,275+258*siz,y+38),5,hi,lo,edge,1)
 glow(back,(275,y+28,275+258*siz,y+38),5,halo,4,1)
d=ImageDraw.Draw(back)
L([(78,495),(560,495)],(173,125,221,92),1,d)
T(d,78,523,'Свет за шкалами',21,bold=True)
T(d,78,559,'Мягкий цветной ореол и чёткий контур.',16,'#d6c3e4')
T(d,78,588,'Пиксельный шрифт остаётся.',16,'#d6c3e4')
