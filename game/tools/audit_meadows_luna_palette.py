from pathlib import Path
from PIL import Image,ImageDraw
import json,numpy as np
B=Path(__file__).resolve().parents[1]/'assets/meadows_slice/characters/luna'
import argparse
cli=argparse.ArgumentParser(description='Measure the canonical palette without writing source cels')
cli.add_argument('output', type=Path)
O=cli.parse_args().output
O.mkdir(parents=True,exist_ok=True)
M=json.loads((B/'manifest.json').read_text())
D=['east','south_east','south','south_west','west','north_west','north','north_east']
def read(p):return Image.open(B/p).convert('RGBA')
imgs={}
for d,f in M['idle']['files'].items():imgs['empty/idle/'+d,0]=read(f)
for k,c in M['banks'].items():
 a=read(c['atlas'])
 for i,f in enumerate(c['frames']):
  x,y,w,h=f['rect'];imgs[k,i]=a.crop((x,y,x+w,y+h))
for p in (B/'wand/cast_inbetweens').glob('*.webp'):
 name=p.stem;d,i=name.rsplit('-',1);imgs['review/cast_inbetween/'+d,int(i)]=read(p.relative_to(B))
for p in (B/'review/wand/walk_east_v48').glob('*.webp'):
 i=int(p.stem.rsplit('-',1)[1]);imgs['review/wand_walk_v48/east',i]=read(p.relative_to(B))
def smooth(lo,hi,x):
 f=np.clip((x-lo)/(hi-lo),0.,1.);return f*f*(3-2*f)
def span(x,a,b,c,d):return smooth(a,b,x)*(1-smooth(c,d,x))
def region(im):
 a=np.asarray(im)
 solid=(a[:,:,3]>225)
 y=np.where(np.sum(solid,axis=1)>=4)[0]
 y0,y1=int(y[0]),int(y[-1]+1)
 # Use the per-cel ink bounds so both trimmed idles and padded atlas frames share bands.
 py=np.clip((np.arange(a.shape[0])-y0)/max(y1-y0,1),0.,1.)[:,None]
 r,g,b=a[:,:,:3].astype(float).transpose(2,0,1)
 vio=span(r,46,87,195,222)*span(b-r,7,23,75,103)*smooth(18,44,b-g)*smooth(67,121,b)
 rose=smooth(152,189,r)*smooth(4,11,r-b)*smooth(9,24,b-g)*smooth(110,153,b)*(1-smooth(213,241,g))
 top=1-smooth(.26,.39,py)
 pants=smooth(.56,.66,py)*(1-smooth(.75,.85,py))
 trim=rose*(1-smooth(.235,.31,py))*(1-smooth(148,175,g))
 hair=rose*smooth(.17,.28,py)*(1-smooth(.51,.62,py))*smooth(132,168,g)
 shorts=rose*pants
 skin=smooth(172,221,r)*smooth(6,16,r-g)*span(g-b,5,14,54,75)*smooth(117,147,b)
 ink=(1-smooth(44,79,r))*(1-smooth(28,48,g))*(1-smooth(64,96,b))*smooth(-2,8,b-r)
 return a, np.stack((vio*top, vio*(1-top), trim, hair, shorts, skin, ink),axis=-1), (y0/a.shape[0],y1/a.shape[0])
def sample(a,w,i):
 y,x=np.where((w[:,:,i]>.76)&(a[:,:,3]>229))
 if len(y)<15:return None,0
 p=a[y,x,:3].astype(float);g=p[:,1]
 if i in (0,1,2,3,4,5): 
  middle=(g>=np.quantile(g,.26))&(g<=np.quantile(g,.77))
  p=p[middle]
 return np.median(p,axis=0),len(p)
raw={}
for k,im in imgs.items():
 a,w,h=region(im);raw[k]=([sample(a,w,i) for i in range(7)],h)
def median(rows):
 result=[]
 for i in range(7):
  vals=[s[i][0] for s in rows if s[i][0] is not None]
  result.append(np.median(vals,axis=0) if vals else np.full(3,np.nan))
 return result
def cat(k):return k[0].rsplit('/',1)[0]
# Fixed majority reference from the original walk/run audit (d48757b).
# Archived hand states may change status, but must not change the art direction.
canonical=np.array([[162,98,194],[155,93,187.5],[243.25,131,195],[249,177,221],
                    [242.5,125,194],[247,205.25,186],[44,4,57.75]])
print('canonical',np.array(canonical))
for cat0 in sorted(set(map(cat,raw))):
 rows=[s for k,(s,h) in raw.items() if cat(k)==cat0]
 m=median(rows)
 print(cat0,len(rows),'\n ',np.round(np.array(m),1).tolist(),'\n delta ',np.round(np.array(canonical)-m,1).tolist())
def linear_w(a,w):
 # Match the GLSL alpha gate; strongest changes are confined to opaque fill.
 return w*smooth(.37,.80,a[:,:,3:4]/255.)
keys={}; family={}; direction={}
for category in sorted(set(map(cat,raw))):
 family[category]=median([s for k,(s,h) in raw.items() if cat(k)==category])
for k in set(k[0] for k in raw):
 direction[k]=median([s for x,(s,h) in raw.items() if x[0]==k])
def mutate(k,clip_deltas,mode='pixel'):
 a,w,h=region(imgs[k]);w=linear_w(a,w)
 deltas=np.einsum('yxk,kc->yxc',w,clip_deltas)
 norm=np.maximum(1.,np.sum(w,axis=-1))
 ar=a.copy(); ar[:,:,:3]=np.clip(np.round(a[:,:,:3].astype(float)+deltas/norm[:,:,None]),0,255).astype('uint8')
 assert np.array_equal(a[:,:,3],ar[:,:,3])
 return Image.fromarray(ar)
off={}; final={}
for k,(s,h) in raw.items():
 group=family[cat(k)]; d=direction[k[0]]
 adj=[]
 for i,(tag,n) in enumerate(s):
  if not np.all(np.isfinite(group[i])):
   adj.append([0.,0.,0.]);continue
  directional=d[i] if np.all(np.isfinite(d[i])) else group[i]
  frame=tag if tag is not None else directional
  if len([x for x in raw if x[0]==k[0]])==1:
   measured=.30*group[i]+.7*directional
  else:
   measured=.6*group[i]+.31*directional+.09*frame
  limit=33 if cat(k)=='empty/idle' else (16 if 'inbetween' in k[0] else 11)
  value=np.clip((canonical[i]-measured)*.98,-limit,limit)
  if i==6:value*=.68
  adj.append([round(float(i),2) if abs(i)>=1.0 else 0 for i in value])
 # Store the absolute y range in the underlying source atlas, or the whole texture for idle/review.
 y_offset=M['banks'][k[0]]['frames'][k[1]]['rect'][1] if k[0] in M['banks'] else 0
 hh=imgs[k].height
 row={'y':[round(y_offset+u*hh,1) for u in h],'rgb':adj}
 off.setdefault(k[0],{})[str(k[1])]=row
 im=mutate(k,adj);a,w,hh=region(im)
 final[k]=([sample(a,w,i) for i in range(7)],hh)
probe={}
for group in sorted(family.keys()):
 a=np.array(family[group]);b=np.array(median([s for k,(s,h) in final.items() if cat(k)==group]))
 probe[group]={'frames':sum(cat(k)==group for k in raw),'median_rgb_error_before':round(float(np.abs(a-canonical).mean()),2),'median_rgb_error_after':round(float(np.abs(b-canonical).mean()),2)}
print('probe',json.dumps(probe,indent=2))
bundle={'reference':'Median fabric/skin/line samples of non-review empty walk and run banks, weighted by cel.', 'families':['crown','fabric','trim','hair','shorts','skin','ink'],'reference_rgb':np.round(canonical,2).tolist(),'audit':probe,'poses':off}
(O/'luna_palette.json').write_text(json.dumps(bundle,separators=(',',':'),ensure_ascii=False)+'\n')
def sprite(im):
 a=im.crop(im.getchannel('A').getbbox());a.thumbnail((155,229),Image.Resampling.LANCZOS);return a
grid=Image.new('RGB',(960,520),'#98b453')
draw=ImageDraw.Draw(grid)
for j,k in enumerate([('empty/idle/east',0),('empty/run/east',0),('empty/idle/north_west',0),('empty/walk/north_west',0),('wand/cast/east',1),('item/prism/south',0)]):
 for row,im in enumerate([imgs[k],mutate(k,off[k[0]][str(k[1])]['rgb'])]):
  q=sprite(im);grid.paste(q,(j*160+(160-q.width)//2,row*260+16),q)
  draw.text((j*160+5,row*260+4),k[0],fill='#282742')
grid.save(O/'compare54.png')
