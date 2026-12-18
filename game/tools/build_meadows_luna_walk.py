"""Bake whole walking cels from the verified gait drawings and standing masters.

Run from repository root with Pillow, NumPy, SciPy and opencv-python-headless.
Registration transfers only matching high-frequency ink detail in opaque paint.
The articulated pose, transparency, and all overlaps come from ONE walking drawing.
No runtime joins, generated anatomy, or borrowed hands/shoes.
"""
from pathlib import Path
import cv2 as cv
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter
import json
cv.setNumThreads(1)
p=Path('game/assets/meadows_slice/characters/luna')
m=json.loads((p/'manifest.json').read_text())
# Fixed crop in the padded working canvas. All cels share the same ground point.
CROP=(95,34,337,353)
W,H=CROP[2]-CROP[0],CROP[3]-CROP[1]
N=432; step=1.72; master=1.43; foot=332
LUMA=np.array([.25,.60,.15],dtype=np.float32)
y,x=np.mgrid[:N,:N].astype('float32')
s8=['east','south_east','south','south_west','west','north_west','north','north_east']
def resize_remap(im,mapx,mapy):
    src=np.array(im,dtype=np.float32)/255
    src[:,:,:3]*=src[:,:,3:]
    a=cv.remap(src,mapx.astype('float32'),mapy.astype('float32'),cv.INTER_CUBIC)
    a=np.clip(a,0,1)
    a[:,:,:3]=np.clip(a[:,:,:3]/np.maximum(.00001,a[:,:,3:]),0,1)
    return a
def gray(a):
    return np.uint8(np.clip((a[:,:,:3]@LUMA)*a[:,:,3]+.36*(1-a[:,:,3]),0,1)*255)
def reg(base, ref):
    b,r=map(gray,(base,ref))
    # Head is independently aligned from its actual position; vector field only
    # supplies local photometric correspondence, never silhouette or pixels by height.
    d=cv.DISOpticalFlow.create(cv.DISOPTICAL_FLOW_PRESET_MEDIUM)
    d.setFinestScale(0)
    f=d.calc(b,r,None)
    v=d.calc(r,b,None)
    warp=lambda a: cv.remap(a,x+f[:,:,0],y+f[:,:,1],cv.INTER_LINEAR)
    err=np.linalg.norm(f+warp(v),axis=2)
    ref_fit=warp(ref)
    inside=distance_transform_edt(base[:,:,3]>.98)
    # Share only high-frequency details at matching opaque ink/fill, not
    # entire pixels from the static pose; both alpha and anatomy stay posed.
    def blur(a,s):return cv.GaussianBlur(a,(0,0),s)
    low_b=blur(base[:,:,:3],1.28); low_r=blur(ref_fit[:,:,:3],1.28)
    mismatch=np.linalg.norm(low_b-low_r,axis=2)
    confidence=np.exp(-err**2/10-mismatch**2/.065)
    confidence*=np.clip((inside-2)*.34,0,1)*np.clip((ref_fit[:,:,3]-.94)*20,0,1)
    # No correction on solid skin or flat cloth; only transitions.
    return ref_fit,confidence,low_b,low_r
def build(name,frame):
    clip=m['banks']['empty/walk/'+name]
    sheet=Image.open(p/clip.get('art_source',clip['atlas'])).convert('RGBA')
    w,h=294,217
    xx,yy=frame%2*w,frame//2*h
    im=sheet.crop((xx,yy,xx+w,yy+h))
    cx,cy=147,192.5
    if name in ['west','south_west','north_west']:im=im.transpose(Image.Transpose.FLIP_LEFT_RIGHT);cx=w-cx
    idle=Image.open(p/'empty/idle'/f'{name}.webp').convert('RGBA')
    base=resize_remap(im,(x-N/2)/step+cx,(y-foot)/step+cy)
    ref=resize_remap(idle,(x-N/2)/master+idle.width/2,(y-foot)/master+idle.height)
    rr,confidence,low_b,low_r=reg(base,ref)
    rgb=base[:,:,:3]
    high=rgb-low_b; detail=rr[:,:,:3]-low_r
    rgb[:]=np.clip(rgb+np.clip(high*.46 + confidence[:,:,None]*(detail-high)*.88,-.14,.14),0,1)
    a=base[:,:,3]
    # Tighten transitions along the local ink normal, using only existing
    # opaque tones. Flat colors and the dark core of a line are unchanged.
    def sample(data,dx,dy):
        return cv.remap(data,x+dx,y+dy,cv.INTER_LINEAR)
    tone=rgb@LUMA
    dy,dx=np.gradient(cv.GaussianBlur(tone,(0,0),.7))
    speed=np.maximum(np.hypot(dx,dy),.0001)
    nx,ny=dx/speed,dy/speed
    lo=sample(rgb,-2.05*nx,-2.05*ny)
    hi=sample(rgb,2.05*nx,2.05*ny)
    dark,light=lo@LUMA,hi@LUMA
    span=light-dark
    pos=np.clip((tone-dark)/np.maximum(.001,span),0,1)
    sigmoid=pos**2/(np.maximum(.001,pos**2+(1-pos)**2))
    t=(sigmoid-pos)*np.clip((span-.14)/.32,0,1)
    safe=np.minimum(sample(a,-2.05*nx,-2.05*ny),sample(a,2.05*nx,2.05*ny))
    t*=np.clip((safe-.94)*20,0,1)
    rgb[:]=np.clip(rgb + t[:,:,None]*(hi-lo)*.76,0,1)
    # A heavier outer band needs relief on its inward shoulder, not a
    # weaker internal line. Never move the silhouette or lighten all ink.
    iy,ix=np.gradient(cv.GaussianBlur(a,(0,0),1.25))
    length=np.maximum(np.hypot(ix,iy),.0001)
    nx,ny=ix/length,iy/length
    outer=sample(a,-1.23*nx,-1.23*ny)
    reach=2.65 if name in ('east','west') else 1.95
    fill=sample(rgb,reach*nx,reach*ny)
    v=rgb@LUMA
    rise=(fill@LUMA)-v
    take=(np.clip((length-.045)/.11,0,1)*np.clip((outer-.74)/.26,0,1)
          *np.clip((a-.94)*20,0,1)*np.clip((.46-v)/.24,0,1)
          *np.clip((rise-.11)/.23,0,1))
    relief={'east':.8,'west':.8,'south':.65,'north':.43,
            'south_east':.37,'south_west':.37,'north_east':.27,'north_west':.27}
    rgb[:]+=take[:,:,None]*relief[name]*(fill-rgb)
    # Keep the alpha=.5 boundary fixed; steepen only the sampling shoulder.
    # This makes the same contour read at native play size without widening it.
    a[:]=np.clip((a-.5)*1.70+.5,0,1)
    # Use nearest solid ink color on the least opaque surviving texels.
    iy,ix=distance_transform_edt(a<.97,return_distances=False,return_indices=True)
    fringe=(a>0)&(a<.32)
    rgb[fringe]=rgb[iy[fringe],ix[fringe]]
    u=np.round(base*255).astype('uint8')
    original=Image.fromarray(u)
    box=original.getchannel('A').point(lambda k:255 if k>=12 else 0).getbbox()
    assert box and all((box[0]>=CROP[0],box[1]>=CROP[1],box[2]<=CROP[2],box[3]<=CROP[3])), (name,frame,box)
    return original.crop(CROP)
if __name__=='__main__':
    dest=p/'empty/walk/registered'
    dest.mkdir(exist_ok=True)
    for name in s8:
        atlas=Image.new('RGBA',(W*2,H*2))
        for slot in range(4):
            atlas.paste(build(name,slot),(slot%2*W,slot//2*H))
        atlas.save(dest/(name+'.webp'),lossless=True,method=6,exact=True)
