"""Fit jump and aerial casting artwork to the actual approved Luna palette.
Only RGB display-grade parameters are emitted; source cels/alpha/geometry remain untouched.
"""
from pathlib import Path
from PIL import Image,ImageDraw
import json,numpy as np,argparse
B=Path(__file__).resolve().parents[1]/"assets/meadows_slice/characters/luna"
cli=argparse.ArgumentParser()
cli.add_argument("output",type=Path)
O=cli.parse_args().output
O.mkdir(parents=True,exist_ok=True)
reference=json.loads((B/"luna_palette.json").read_text())
canonical=np.array(reference["reference_rgb"],dtype=float)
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
def grade(a,w,delta):
 # Same per-cel palette family mapping plus the shared vivid pass; this
 # is a static audit, not a substitute for the real engine shader.
 raw=a[:,:,:3].astype(float)
 gate=smooth(.37,.80,a[:,:,3:4]/255.)
 weights=w*gate
 norm=np.maximum(1.,np.sum(weights,axis=-1))
 base=np.clip(raw+np.einsum("yxk,kc->yxc",weights,delta)/norm[:,:,None],0,255)
 r,g,b=base.transpose(2,0,1)
 vio=span(r,54,96,206,233)*smooth(6,23,b-r)*smooth(27,55,np.minimum(r,b)-g)*smooth(85,144,b)
 pink=smooth(160,219,r)*span(r-b,-2,12,70,95)*smooth(10,33,b-g)*(1-smooth(212,241,g))
 skin=smooth(186,226,r)*span(r-g,10,26,69,94)*span(g-b,3,12,40,58)*smooth(132,176,b)
 lift=vio[:,:,None]*[9,5,16]+pink[:,:,None]*[3,-4,7]+skin[:,:,None]*[3,1,6]
 rgb=np.clip(base+lift*smooth(.40,.90,a[:,:,3:4]/255.),0,255)
 result=a.copy();result[:,:,:3]=np.round(rgb).astype("uint8")
 return Image.fromarray(result)
def med(rows,i):
 xs=[v[i][0] for v in rows if v[i][0] is not None]
 return np.median(xs,axis=0) if xs else canonical[i]
def sample_all(im):
 a,w,y=region(im)
 return a,w,y,[sample(a,w,i) for i in range(7)]
poses={};audit={};review=[]
for bank in ["jump","air_cast"]:
 root=B/"interactions"/bank
 manifest=json.loads((root/"manifest.json").read_text())["banks"]
 raw={}
 for direction,row in manifest.items():
  for i,frame in enumerate(row["frames"]):
   im=Image.open(root/frame["file"]).convert("RGBA")
   a,w,y,vals=sample_all(im)
   raw[direction,i]=(im,vals,y)
 allv=[v[1] for v in raw.values()]
 fam=np.array([med(allv,i) for i in range(7)])
 direction_means={d:np.array([med([v[1] for k,v in raw.items() if k[0]==d],i) for i in range(7)]) for d in manifest}
 before=[];after=[]
 for (d,i),(im,vals,y) in raw.items():
  md=direction_means[d]
  cur=np.array([v[0] if v[0] is not None else md[j] for j,v in enumerate(vals)])
  measured=.50*fam+.40*md+.10*cur
  delta=np.clip(canonical-measured,-40,40)
  # Preserve deep ink and avoid changing hard outlines radically.
  delta[6]*=.66
  delta=np.round(delta,2)
  key=f"interactions/{bank}/{d}"
  poses.setdefault(key,{})[str(i)]={"y":[round(v*im.height,2) for v in y],"rgb":delta.tolist()}
  a,w,_=region(im)
  corrected=grade(a,w,delta)
  _,_,_,vals2=sample_all(corrected)
  before.append(vals);after.append(vals2)
  review.append((bank,d,i,im,corrected))
 before_med=np.array([med(before,i) for i in range(7)])
 after_med=np.array([med(after,i) for i in range(7)])
 # Comparison to canonical base reference plus existing vivid grade,
 # so report base input discrepancy and display-color result separately.
 audit[bank]={"frames":len(raw),"raw_medians":np.round(before_med,1).tolist(),"display_medians":np.round(after_med,1).tolist()}
 print(bank,"raw",np.round(before_med,1).tolist(),"display",np.round(after_med,1).tolist())
doc={"reference":"Approved Luna walk/run reference RGB; existing canonical shader family grade for full aired cels","families":reference["families"],"audit":audit,"poses":poses}
(O/"air_pose_palette.json").write_text(json.dumps(doc,ensure_ascii=False,indent=2)+"\n")
# Contact sheets for every cel, same alpha and original geometry.
for bank in ["jump","air_cast"]:
 rows=[r for r in review if r[0]==bank]
 for offset in range(0,len(rows),8):
  group=rows[offset:offset+8]
  grid=Image.new("RGBA",(8*170,2*220),(155,185,94,255)); d=ImageDraw.Draw(grid)
  for n,(b,f,k,orig,matched) in enumerate(group):
   for j,im in enumerate([orig,matched]):
    im=im.copy();im.thumbnail((162,196),Image.Resampling.LANCZOS)
    grid.alpha_composite(im,(n*170+(170-im.width)//2,j*220+18))
    d.text((n*170+4,j*220+3),f"{f} {k} "+("grade" if j else "raw"),fill=(30,33,40))
  grid.save(O/f"{bank}-{offset//8}.png")
