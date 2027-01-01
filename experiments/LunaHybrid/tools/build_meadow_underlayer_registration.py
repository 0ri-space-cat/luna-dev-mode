"""Build the technical inverse UV registration for generated Meadow outpaint.
The authored generated bitmap is never modified. No physics is derived from it.
"""
from pathlib import Path
import json
import numpy as np
from scipy.interpolate import RBFInterpolator
from PIL import Image
ROOT = Path(__file__).resolve().parents[1]
CONFIG = ROOT / 'world/levels/meadow_underlayer_extended_registration.json'
cfg = json.loads(CONFIG.read_text())
a = np.array([p[0] for p in cfg['landmarks']], float)
b = np.array([p[1] for p in cfg['landmarks']], float)
left, top, width, height = cfg['reserve_bounds']
right, bottom = left+width, top+height
canvas = np.array(cfg['generated_canvas'], float)
W, stacked_h = cfg['texture_size']; H = stacked_h//2
# Anchor real outpaint boundaries; unlike clamped sampling, this displays the
# added border artwork continuously at every admissible camera position.
coef = np.linalg.lstsq(np.c_[a,np.ones(len(a))],b,rcond=None)[0]
corners = np.array([[left,top],[0,top],[640,top],[1280,top],[right,top],
 [left,0],[left,360],[left,bottom],[right,0],[right,360],[right,bottom],
 [640,bottom],[0,bottom],[1280,bottom]],float)
cb = np.clip(np.c_[corners,np.ones(len(corners))]@coef, 0, canvas)
cb[corners[:,0]==left,0]=0; cb[corners[:,0]==right,0]=canvas[0]
cb[corners[:,1]==top,1]=0; cb[corners[:,1]==bottom,1]=canvas[1]
cfg['regularizers']=list(zip(corners.tolist(),cb.tolist()))
CONFIG.write_text(json.dumps(cfg,indent=2)+'\n')
model=RBFInterpolator(np.vstack([a,corners]),np.vstack([b,cb]),kernel='thin_plate_spline',smoothing=cfg['smoothing'])
gx,gy=np.meshgrid(np.linspace(left,right,W),np.linspace(top,bottom,H))
q=model(np.c_[gx.ravel(),gy.ravel()]).reshape(H,W,2)
q=np.clip(q/canvas,0,1)
# Two stacked RGB 16-bit maps avoid alpha-border processing. GPU linear
# interpolation preserves the encoded high/low channel sum.
v=np.round(q*65535).astype(np.uint16)
channels=[np.stack([v[:,:,i]>>8,v[:,:,i]&255,np.full_like(v[:,:,i],255)],axis=-1).astype(np.uint8) for i in [0,1]]
Image.fromarray(np.concatenate(channels,axis=0),'RGB').save(ROOT/'art/meadow-underlayer-extended-registration.png')
