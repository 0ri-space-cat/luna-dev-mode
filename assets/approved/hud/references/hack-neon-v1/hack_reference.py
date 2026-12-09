from pathlib import Path
src=Path(__file__).with_name('offline_preview.py')
exec(compile(src.read_text().split('# Panels are independent presentation assets, not an actual meadow scene.')[0],str(src),'exec'))
def c_rgb(s):return ImageColor.getrgb(s)
def rgba(s,a):return c_rgb(s)+(a,)
X0,Y0,X1,Y1=744,71,1180,644
def stepped(b,t=5,n=3):
 x,y,u,v=b
 corner=[(n*t,0)]
 for i in range(n):
  corner += [((n-i)*t,(i+1)*t),((n-i-1)*t,(i+1)*t)]
 return ([(u-a,y+b) for a,b in corner]+[(u-a,v-b) for a,b in reversed(corner)]
        +[(x+a,v-b) for a,b in corner]+[(x+a,y+b) for a,b in reversed(corner)])
def chamfer(b,t=8):
 x,y,u,v=b
 return [(x+t,y),(u-t,y),(u,y+t),(u,v-t),(u-t,v),(x+t,v),(x,v-t),(x,y+t)]
def drawpoly(im,points,fill=None,outline=None,width=1):
 q=[box(p) for p in points];d=ImageDraw.Draw(im)
 if fill is not None:d.polygon(q,fill=fill)
 if outline is not None:d.line(q+[q[0]],fill=outline,width=max(1,z(width)),joint='curve')
def polyglow(im,pts,halo,radius,w,fill=False):
 x0,y0=min(x for x,y in pts),min(y for x,y in pts)
 x1,y1=max(x for x,y in pts),max(y for x,y in pts)
 P0=round(radius*3+w+4);tile=Image.new('RGBA',box((x1-x0+2*P0,y1-y0+2*P0)))
 q=[(x-x0+P0,y-y0+P0) for x,y in pts]
 drawpoly(tile,q,halo if fill else None,None if fill else halo,w)
 a=tile.getchannel('A').filter(ImageFilter.GaussianBlur(z(radius)))
 tile=Image.new('RGBA',tile.size,halo[:3]);tile.putalpha(a)
 im.alpha_composite(tile,box((x0-P0,y0-P0)))
def lineglow(im,points,color,core,width=3):
 x,y=points[0];u,v=points[-1]
 polyglow(im,[(x,y-2),(u,v-2),(u,v+2),(x,y+2)],rgba(color,215),4,5,True)
 L(points,core,width,ImageDraw.Draw(im))
def chip(im,b,palette,lit=True,t=6):
 face,edge,halo=palette
 p=chamfer(b,t)
 if lit: polyglow(im,p,rgba(halo,220),5,7)
 drawpoly(im,p,face,edge,2 if lit else 1.5)
 return p
surface='#3a225b'
row_alt='#482b6b'
neon_core='#f8f8fb'
neon_bright='#af41f8'
neon_halo='#871dda'
spectrum=['#f63c6c', '#fa735b', '#fcd058', '#e9f157', '#7de577', '#70e8e0', '#85bdfb', '#bf50fd', '#f660fa', '#f52ae0', '#f92ec3']
rose,amber,citrus,mint,aqua,iris,magenta=spectrum[0],spectrum[2],spectrum[3],spectrum[4],spectrum[5],spectrum[6],spectrum[9]
panel=imalpha()
outer=stepped((X0,Y0,X1,Y1),10,2)
assert (X1-X0)>2*20 and (Y1-Y0)>2*20
polyglow(panel,outer,rgba(neon_halo,174),14,11)
polyglow(panel,outer,rgba(neon_bright,245),5,7)
drawpoly(panel,outer,surface,neon_bright,5)
drawpoly(panel,outer,None,neon_core,2.1)
d=ImageDraw.Draw(panel)
avatar_b=(767,96,837,165)
avatar=chamfer(avatar_b,9)
drawpoly(panel,avatar,'#27183f','#ae88c9',1.8)
fox=Image.open(P/'ref/fox-portrait-demo.png').convert('RGBA')
fox.thumbnail(box((64,59)),Image.Resampling.LANCZOS)
avatar_art=Image.new('RGBA',box((70,69)),'#27183f')
avatar_art.alpha_composite(fox,(int((avatar_art.width-fox.width)/2),int((avatar_art.height-fox.height)/2)))
a_mask=Image.new('L',avatar_art.size)
ImageDraw.Draw(a_mask).polygon([box((x-767,y-96)) for x,y in chamfer((769,98,835,163),8)],fill=255)
avatar_art.putalpha(a_mask)
panel.alpha_composite(avatar_art,box((767,96)))
drawpoly(panel,avatar,None,'#b592d2',1.6)
d=ImageDraw.Draw(panel)
TP(d,852,107,'ЛИСИЧКА',18)
TP(d,852,133,'Луговая фауна',9,'#eedcf8')
TP(d,852,151,'ID: meadowfox',10,'#c7a6df')
# Solid pixel grid, no thin diagonal type glyph.
close_area=(1115,100,1157,142)
drawpoly(panel,chamfer(close_area,5),row_alt,'#e1c4f1',1.7)
d=ImageDraw.Draw(panel)
pixelx=('##...##','###.###','.#####.','..###..','.#####.','###.###','##...##')
for j,row in enumerate(pixelx):
 for i,cell in enumerate(row):
  if cell=='#':d.rectangle(box((1125.5+i*3,110.5+j*3,1125.5+(i+1)*3,110.5+(j+1)*3)),fill='#fdf0ff')
L([(768,559),(1155,559)],'#784c91',1,d)
blue=(surface,'#9edff8','#6bcff2')
red=(surface,'#ff9eb5','#ff8ca9')
green=(surface,'#bdf1c8','#a6f5bc')
violet=('#8627c4','#f2d5ff',neon_bright)
muted=(surface,'#ae88c9',neon_halo)
for b,pal in [((768,580,823,624),blue),((835,580,890,624),red),((973,580,1158,624),green)]:chip(panel,b,pal,False,8)
detail_art={p.stem:Image.open(p).convert('RGBA') for p in (P/'detail-icons').glob('*.png')}
def detail(im,name,x,y,n):
 pic=detail_art[name].resize(box((n,n)),Image.Resampling.LANCZOS)
 im.alpha_composite(pic,box((x-n/2,y-n/2)))
def label_art(value,n,color):
 font=ImageFont.truetype(str(P/'Pixel.ttf'),z(n))
 l,t,r,b=font.getbbox(value)
 pic=Image.new('RGBA',(r-l+6,b-t+6))
 ImageDraw.Draw(pic).text((3-l,3-t),value,font=font,fill=color)
 return pic.crop(pic.getbbox())
def place_center(im,b,pic):
 x0,y0,x1,y1=box(b)
 im.alpha_composite(pic,(round((x0+x1-pic.width)/2),round((y0+y1-pic.height)/2)))
detail(panel,'action_copy',796,602,32)
detail(panel,'action_delete',862,602,32)
save_bounds=(973,580,1158,624)
sym=detail_art['action_save'].resize(box((32,32)),Image.Resampling.LANCZOS)
sym=sym.crop(sym.getbbox())
word=label_art('СОХРАНИТЬ',11,'#ddf8e1')
gap=z(9)
save_art=Image.new('RGBA',(sym.width+gap+word.width,max(sym.height,word.height)))
save_art.alpha_composite(sym,(0,(save_art.height-sym.height)//2))
save_art.alpha_composite(word,(sym.width+gap,(save_art.height-word.height)//2))
place_center(panel,save_bounds,save_art)
# Section assets: same stepped outline, repeated size units.
icons6=['sliders','appearance','physics','mind','behavior','relationships']
tab_names=['Общее','Облик','Физика','Разум','Поведение','Отношения']
tab_keys=['general','appearance','physics','mind','behavior','relationships']
tab_art={k:Image.open(P/'tabs'/f'{k}.png').convert('RGBA') for k in tab_keys}
def painted_icon(im,i,x,y,n):
 if i==2:return detail(im,'atom',x,y,n)
 pic=tab_art[tab_keys[i]].resize(box((n,n)),Image.Resampling.LANCZOS)
 im.alpha_composite(pic,box((x-n/2,y-n/2)))
def paint_switch(im,x,y,progress):
 w,h=62,30
 p=max(0.,min(1.,progress))
 def mix(a,b):return tuple(round(i+(j-i)*p) for i,j in zip(c_rgb(a),c_rgb(b)))
 if p>0.001:
  for halo,luma,sigma,width in ((neon_halo,150,9,6),(neon_bright,222,4.5,5)):
   ext=28
   size=box((w+2*ext,h+2*ext))
   mask=Image.new('L',size)
   R((ext,ext,ext+w,ext+h),h/2,None,round(p*luma),width,ImageDraw.Draw(mask))
   mask=mask.filter(ImageFilter.GaussianBlur(z(sigma)))
   layer=Image.new('RGBA',size,halo)
   layer.putalpha(mask);im.alpha_composite(layer,box((x-ext,y-ext)))
 d=ImageDraw.Draw(im)
 R((x,y,x+w,y+h),h/2,mix('#403057','#9726d8'),mix('#8d72a8','#edc4ff'),1.8,d)
 dx=x+15+(w-30)*p
 E((dx-10,y+5,dx+10,y+25),mix('#b9a2c9','#fff1ff'),None,1,d)
def state(tab,level=0.,alive=1.):
 app=tab==1
 im=imalpha()
 for i,ic in enumerate(icons6):
  x=767+65*i
  b=(x,182,x+55,233);active=i==tab
  chip(im,b,violet if active else muted,active,7)
  painted_icon(im,i,x+27.5,207,37)
 d=ImageDraw.Draw(im)
 TP(d,768,250,tab_names[tab].upper(),12)
 L([(768,274),(1157,274)],'#d1b3e4',1.2,d)
 rows=[('SCALE','param_scale'),('BASE_COLOR','param_tint')] if app else [('HEALTH','param_health'),('IS_ALIVE','param_alive'),('ASLEEP','param_sleep')]
 if tab==2: rows=[('MASS','param_mass'),('GRAVITY_SCALE','param_gravity')]
 for i,(name,ic) in enumerate(rows):
  y=288+i*57
  if i%2: R((769,y,1155,y+46),0,row_alt,None,1,d)
  else: R((769,y,1155,y+46),0,surface,None,1,d)
  detail(im,ic,791,y+23,32)
  d=ImageDraw.Draw(im);TP(d,815,y+17,name,10 if len(name)>11 else 11)
  if name in ['HEALTH','SCALE','MASS','GRAVITY_SCALE']:
   x1=970;x2=1073;cy=y+24
   if name=='HEALTH':v=.87; value='100'
   elif name=='SCALE':v=.40;value='1.00'
   else:v=.50 if name=='MASS' else .65;value='1.00'
   L([(x1,cy),(x2,cy)],'#9f87b6',4,d)
   x=x1+(x2-x1)*v
   lineglow(im,[(x1,cy),(x,cy)],neon_bright,neon_core,4)
   polyglow(im,[(x-5,cy-5),(x+5,cy-5),(x+5,cy+5),(x-5,cy+5)],rgba('#dd92ff',240),4,5,True)
   d=ImageDraw.Draw(im);E((x-6,cy-6,x+6,cy+6),'#fff4ff','#dc9aef',1,d)
   number_bounds=(1092,y+9,1151,y+38)
   chip(im,number_bounds,muted,False,4)
   place_center(im,number_bounds,label_art(value,9,'#f8eeff'))
  elif name=='BASE_COLOR':
   x1,x2=966,1115;cy=y+24
   colors=spectrum
   p=chamfer((x1,cy-8,x2,cy+8),4)
   polyglow(im,p,rgba('#da47d7',125),7,5)
   xx,yy,uu,vv=box((x1,cy-8,x2,cy+8))
   lut=np.array([c_rgb(c) for c in colors])
   t=np.linspace(0,len(colors)-1,uu-xx+1)
   g=np.array([np.interp(t,np.arange(len(colors)),lut[:,i]) for i in range(3)]).T.astype('uint8')
   image=Image.fromarray(g[None,...].repeat(vv-yy+1,axis=0)).convert('RGBA')
   ma=Image.new('L',image.size);ImageDraw.Draw(ma).rounded_rectangle((0,0,image.width-1,image.height-1),radius=z(8),fill=255)
   image.putalpha(ma);im.alpha_composite(image,(xx,yy))
   hue=.35+.33*level
   dx=x1+(x2-x1)*hue
   
   d=ImageDraw.Draw(im);E((dx-7,cy-7,dx+7,cy+7),None,'#fff0ff',2,d)
   col=tuple(np.interp(hue*(len(colors)-1),np.arange(len(colors)),lut[:,i]).round().astype(int) for i in range(3))
   R((1125,y+10,1151,y+37),4,col,'#fde1ff',1.3,d)
  else:
   paint_switch(im,1089,y+8,alive if name=='IS_ALIVE' else 0.)
  d=ImageDraw.Draw(im)
 return im
general=[state(0,alive=i/8) for i in range(9)]
appearance=[state(1,level=i/20) for i in range(21)]
physics=state(2)
def ease(x):x=max(0.,min(1.,x));return x*x*(3-2*x)
clean=Image.open(P/'portrait-luna-clean-v1.webp').convert('RGBA')
def hud_portrait(n,off):
 p=Image.new('RGBA',box((128,128)),clean.getpixel((0,0)))
 inner=clean.resize(box((n,n)),Image.Resampling.LANCZOS)
 p.alpha_composite(inner,box((off[0],off[1])))
 mask=Image.new('L',p.size)
 ImageDraw.Draw(mask).ellipse((0,0,p.width-1,p.height-1),fill=255)
 p.putalpha(mask)
 return p
after=hud_portrait(135,(-4,1))
back.alpha_composite(after,box((84,328)))
def cursor(picture,x,y):
 d=ImageDraw.Draw(picture)
 corners=[(x,y),(x,y+20),(x+5,y+14),(x+9,y+22),(x+12,y+20),(x+8,y+13),(x+15,y+13)]
 d.polygon([box(q) for q in corners],fill='#fff5ff',outline='#362542',width=z(1))
def snapshot(mode,step,point=None):
 picture=back.copy()
 layer=general[step] if mode==0 else appearance[step] if mode==1 else physics
 picture.alpha_composite(panel);picture.alpha_composite(layer)
 if point:cursor(picture,*point)
 d=ImageDraw.Draw(picture)
 T(d,78,661,'Эталон оформления · без запуска игровой сцены',12,'#bea6d5')
 return picture.convert('RGB').resize((W,H),Image.Resampling.LANCZOS)
def frame(t):
 if t<4.0:
  if t<1.38:p=8
  elif t<1.56:p=round(8*(1-ease((t-1.38)/.18)))
  elif t<2.64:p=0
  elif t<2.82:p=round(8*ease((t-2.64)/.18))
  else:p=8
  xy=None
  if t>=.46:
   if t<3.12:
    q=ease((t-.46)/.6);xy=(1009+112*q,431-63*q)
   else:
    q=ease((t-3.12)/.66);xy=(1121-262*q,368-161*q)
  return snapshot(0,p,xy)
 q=ease((t-5.22)/1.50);step=round(20*q)
 if t<4.20:xy=(859,207)
 elif t<5.22:
  u=ease((t-4.20)/.63);xy=(859+(1018-859)*u,207+160*u)
 elif t<7.0:xy=(966+149*(.35+.33*(step/20)),367)
 else:xy=None
 return snapshot(1,step,xy)
snapshot(0,8).save(P/'general-switches.webp')
snapshot(0,0).save(P/'general-switches-off.webp')
snapshot(1,20).save(P/'appearance-color.webp')
snapshot(2,0).save(P/'physics.webp')
if '--still' not in sys.argv:
 out=P/'preview.mp4'
 f=subprocess.Popen(['ffmpeg','-hide_banner','-loglevel','error','-y','-f','rawvideo','-pix_fmt','rgb24','-s','1280x720','-r','30','-i','-','-c:v','libx264','-preset','fast','-threads','4','-crf','15','-pix_fmt','yuv420p','-movflags','+faststart',str(out)],stdin=subprocess.PIPE)
 for i in range(243):f.stdin.write(frame(i/30).tobytes())
 f.stdin.close()
 assert f.wait()==0
 subprocess.check_call(['ffmpeg','-v','error','-i',str(out),'-f','null','-'])
