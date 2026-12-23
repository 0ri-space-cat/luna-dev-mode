"""Slice original generated pose sheets; retain alpha and derive coat-mask UV data.
No poses are redrawn here. Registration values describe one common body scale.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree
ROOT=Path(__file__).resolve().parents[2]
SRC=ROOT/'docs/design/media/knockdown'
OUT=ROOT/'game/assets/meadows_slice/characters/knockdown'
CHAR=OUT.parent
OUT.mkdir(exist_ok=True)
def extract(image,rect):
    ar=np.array(image.crop(rect).convert('RGBA'))
    # The generation has faint isolated matte specks. Preserve the actual
    # antialias fringe of the largest complete painted character.
    alpha=ar[:,:,3]
    labels,n=ndimage.label(alpha>64)
    counts=np.bincount(labels.ravel());counts[0]=0
    region=ndimage.binary_dilation(labels==counts.argmax(),iterations=3)
    ar[~region]=0
    im=Image.fromarray(ar)
    bbox=im.getbbox()
    return im.crop(bbox)
def mask_species(kind):
    colors=[]; weights=[]
    for i in range(4):
        for prefix in [kind,'settle']:
            index=i if prefix==kind else i+1
            base=Image.open(CHAR/kind/f'{prefix}-{index}.webp').convert('RGBA')
            mask=Image.open(CHAR/kind/f'coat-mask-{index}.png' if prefix==kind else CHAR/kind/f'coat-mask-settle-{index}.png').convert('RGB')
            a=np.array(base)
            valid=a[:,:,3]>230
            colors.append(a[:,:,:3][valid][::3])
            weights.append(np.array(mask)[valid][::3])
    return cKDTree(np.concatenate(colors)),np.concatenate(weights)
def write_pose(im,kind,i,mask=None):
    im.save(OUT/f'{kind}-{i}.webp',lossless=True)
    if mask:
        tree,values=mask
        ar=np.array(im)
        rgb=ar[:,:,:3].astype(float)
        dist,idx=tree.query(rgb.reshape(-1,3),k=8)
        weight=1/(dist+2)**2
        data=(values[idx]*weight[:,:,None]).sum(1)/weight.sum(1)[:,None]
        data=np.rint(data).clip(0,255).astype('uint8').reshape(ar.shape[0],ar.shape[1],3)
        data[ar[:,:,3]==0]=0
        Image.fromarray(data).save(OUT/f'{kind}-mask-{i}.png')
    print(kind,i,im.size)
luna=Image.open(SRC/'luna-source.png')
for i,r in enumerate([(0,0,710,700),(710,0,1269,700),(0,700,730,1240),(730,700,1269,1240)]):
    write_pose(extract(luna,r),'luna',i)
fauna=Image.open(SRC/'fauna-source.png')
w,h=fauna.size
for j,kind in enumerate(['fox','turtle']):
    m=mask_species(kind)
    for i in range(4):
        write_pose(extract(fauna,(w*i//4,h*j//2,w*(i+1)//4,h*(j+1)//2)),kind,i,m)
if (SRC/'cat-source.png').exists():
    cat=Image.open(SRC/'cat-source.png');w,h=cat.size
    for i,(a,b) in enumerate([(0,510),(510,980),(980,1640),(1640,2172)]):
        write_pose(extract(cat,(a,0,b,h)),'cat',i)
