"""Technical region masks, traced from final artwork. No scenery is generated.
R cliff, G water, B level ground. Lake optical rim registration is sampled
from the actual generated bright shoreline, with authored approximate guide.
"""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFilter
import json,numpy as np
ROOT=Path(__file__).resolve().parents[1]
layout=json.loads((ROOT/'world/levels/underlayer_art_regions.json').read_text())
def smooth_profile(x,points):
 """Monotone cubic interpolation, no straight-segment kinks or overshoot."""
 p=np.asarray(points,float); xx,yy=p[:,0],p[:,1]; h=np.diff(xx); d=np.diff(yy)/h
 slope=np.zeros_like(yy);slope[0]=d[0];slope[-1]=d[-1]
 for k in range(1,len(yy)-1):
  if d[k-1]*d[k]>0:
   w1=2*h[k]+h[k-1];w2=h[k]+2*h[k-1];slope[k]=(w1+w2)/(w1/d[k-1]+w2/d[k])
 idx=np.clip(np.searchsorted(xx,x,side='right')-1,0,len(h)-1);t=np.clip((x-xx[idx])/h[idx],0,1)
 return (2*t**3-3*t**2+1)*yy[idx]+(t**3-2*t**2+t)*h[idx]*slope[idx]+(-2*t**3+3*t**2)*yy[idx+1]+(t**3-t**2)*h[idx]*slope[idx+1]
def registration(screen,w,h):
 cfg=screen.get('shore_registration')
 if not cfg:return
 a=np.asarray(Image.open(ROOT/cfg['source']).convert('RGB')).astype(np.float32); sh,sw=a.shape[:2]; xx=np.linspace(0,1,w); coarse=np.asarray(cfg['approx_source_profile']); phys=np.asarray(cfg['physical_profile']); seed=np.interp(xx,coarse[:,0],coarse[:,1]); physical=np.interp(xx,phys[:,0],phys[:,1]); actual=smooth_profile(xx,cfg['visual_profile']) if cfg.get('visual_profile') else physical; detected=[]
 for x,y in zip(xx,seed):
  x0=min(sw-1,max(0,int(x*(sw-1)))); lo=max(0,int((y-.09)*sh));hi=min(sh,int((y+.09)*sh)); v=a[lo:hi,max(0,x0-2):min(sw,x0+3),:]
  if not v.size:detected.append(y);continue
  score=(v[:,:,1]+.8*v[:,:,2]-.5*v[:,:,0]).mean(1)
  if cfg.get('sampling')=='ridge':
   # Bright center, not the lower halo. Constrain sampling near the
   # authored 16:10 reference so the decorative S-curl cannot switch to
   # an unrelated reflection. This never changes physical coordinates.
   local=np.arange(len(score))+lo;distance=abs(local-y*sh)
   eligible=np.flatnonzero((score>max(300.,score.max()*.94))&(distance<.042*sh))
   if eligible.size:
    peak=eligible[np.argmin(distance[eligible])];near=eligible[abs(eligible-peak)<=5]
    detected.append(float(np.average(lo+near,weights=score[near]))/sh)
   else:detected.append(y)
  else:
   eligible=np.flatnonzero(score>max(350.,score.max()*.90))
   detected.append((lo+int(eligible[-1]))/sh if eligible.size else y)
 detected=np.asarray(detected); padded=np.pad(detected,4,mode='edge');smooth=np.convolve(padded,np.ones(9)/9.,mode='valid');smooth=np.clip(smooth,0,1)
 a16=np.round(actual*65535).astype(np.uint16);b16=np.round(smooth*65535).astype(np.uint16)
 reg=np.stack([np.stack([a16>>8,a16&255,np.full(w,255)],axis=1),np.stack([b16>>8,b16&255,np.full(w,255)],axis=1)],axis=0).astype(np.uint8)
 # RGB two-row encoding avoids alpha-border import processing.
 Image.fromarray(reg,'RGB').save(ROOT/cfg['output'])
 top=[(round(x*w),round(y*h)) for x,y in cfg['top_water_profile']];front=[(int(x),round(float(y)*h)) for x,y in enumerate(smooth)]
 screen['regions']['water']=[top+front[::-1]]
 screen['regions']['ground']=[front+[(w,round(.79*h)),(round(.91*w),round(.855*h)),(round(.83*w),round(.94*h)),(round(.75*w),h),(round(.17*w),h),(round(.08*w),round(.91*h)),(0,round(.80*h))]]
 print('registered shoreline samples',w,'max art mismatch before warp',round(float(np.max(abs(actual-smooth)))*h,1),'px');print('visual/physical central max discrepancy',round(float(np.max(abs(actual[167:1114]-physical[167:1114])))*h,1),'px')
for screen in layout['screens']:
 w,h=screen['canvas']; registration(screen,w,h); masks=[]
 for role in ['rock','water','ground']:
  m=Image.new('L',(w,h),0);d=ImageDraw.Draw(m)
  for poly in screen['regions'].get(role,[]): d.polygon([tuple(pt) for pt in poly],fill=255)
  masks.append(np.asarray(m,dtype=np.float32)/255.)
 rock,water,ground=masks;rock*=1-water;ground*=(1-water)*(1-rock)
 rgb=[Image.fromarray((a*255).astype('uint8'),'L').filter(ImageFilter.GaussianBlur(2.0)) for a in (rock,water,ground)]
 Image.merge('RGB',tuple(rgb)).save(ROOT/screen['output'])
 print(screen['id'],screen['output'],(w,h))
