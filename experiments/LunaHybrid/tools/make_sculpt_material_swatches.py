"""Recreate independent tileable material swatches from approved meadow art.

Optional authoring tool only. Needs Pillow, numpy, scipy; game runtime uses
the already committed WebP images. No scene silhouette, tree or backdrop is
projected onto gameplay geometry.
"""
from pathlib import Path
from PIL import Image
import numpy as np
from scipy.ndimage import distance_transform_edt
ROOT=Path(__file__).resolve().parents[1]
im=Image.open(ROOT/"art/meadow.webp").convert("RGB")
def tile(p):
    t=np.concatenate([p,p[:,::-1]],axis=1)
    return np.concatenate([t,t[::-1]],axis=0)
for name,box in [("rock-swatch",(348,74,471,149)),("fall-swatch",(515,61,561,124))]:
    Image.fromarray(tile(np.array(im.crop(box)))).save(ROOT/f"art/{name}.webp",quality=96)
p=np.array(im)[300:493,390:647,:].astype(np.int32)
mask=(p[:,:,1]>125)&(p[:,:,0]>82)&(p[:,:,2]<100)&(p[:,:,1]>p[:,:,2]*1.7)
ix=distance_transform_edt(~mask,return_distances=False,return_indices=True)
p[~mask]=p[ix[0][~mask],ix[1][~mask]]
Image.fromarray(tile(p.astype("uint8"))).save(ROOT/"art/turf-swatch.webp",quality=96)
