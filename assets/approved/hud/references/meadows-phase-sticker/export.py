"""Export four alpha silhouettes from the generated Meadows day-phase atlas."""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage

root = Path(__file__).resolve().parent
repo = root.parents[4]
dest = repo / "game/assets/meadows_slice/ui/clock/map_stickers"
dest.mkdir(parents=True, exist_ok=True)
master = Image.open(root / "master.png").convert("RGBA")
width, height = master.size

# Match the minimap at the base HUD scale: roughly 2.6px of cream and
# 2.0px of plum. The exported texture uses 4 samples per logical pixel.
CREAM = np.array([252., 249., 244.])
PLUM = np.array([75., 13., 71.])
CREAM_WIDTH = 10.6
INK_WIDTH = 8.0


def smoothstep(low, high, values):
    t = np.clip((values-low)/(high-low), 0.0, 1.0)
    return t*t*(3-2*t)


def coat_like_map(frame):
    art = np.asarray(frame).copy()
    solid = art[...,3] >= 128
    inside = ndimage.distance_transform_edt(solid)-.5
    outside = .5-ndimage.distance_transform_edt(~solid)
    # Gain a fraction of a logical pixel outward; the remaining contour grows inward.
    # This preserves the scalloped outline and leaves room inside for the word.
    distance = np.where(solid, inside, outside) + 1.5
    inner = smoothstep(CREAM_WIDTH-.8, CREAM_WIDTH+.8, distance)[...,None]
    art_weight = smoothstep(CREAM_WIDTH+INK_WIDTH-1.0, CREAM_WIDTH+INK_WIDTH+1.25, distance)[...,None]
    colors = CREAM*(1-inner)+PLUM*inner
    art[...,:3] = np.rint(colors*(1-art_weight)+art[...,:3]*art_weight).astype(np.uint8)
    art[...,3] = np.rint(smoothstep(-1.0, 1.0, distance)*255).astype(np.uint8)
    art[art[...,3] == 0] = 0
    assert not (art[0,:,3].any() or art[-1,:,3].any() or art[:,0,3].any() or art[:,-1,3].any())
    return Image.fromarray(art)


for i, phase in enumerate(("morning", "day", "evening", "night")):
    row, col = divmod(i, 2)
    cell = master.crop((col*width//2,row*height//2,(col+1)*width//2,(row+1)*height//2))
    arr = np.array(cell)
    alpha = arr[...,3]
    clean = np.clip((alpha.astype(float)-13)/(252-13),0,1)
    arr[...,3] = np.rint(clean*255).astype("uint8")
    labels, _ = ndimage.label(arr[...,3]>110)
    counts = np.bincount(labels.ravel())
    counts[0] = 0
    assert counts.max() > 0.60 * alpha.size
    hull = ndimage.binary_dilation(labels == counts.argmax(), iterations=3)
    arr[...,3][~hull] = 0
    art = Image.fromarray(arr)
    art = art.crop(art.getchannel("A").getbbox())
    # Keep the sun/moon/star proportions. Normalize only the quiet cloud tail.
    frame = Image.new("RGBA",(560,160))
    h, w = 154, 552
    cut = round(art.width * .42)
    edge = round(art.width * .11)
    left = round(cut * h/art.height)
    right = round(edge * h/art.height)
    parts = [(0,cut,left),(cut,art.width-edge,w-left-right),(art.width-edge,art.width,right)]
    x = 4
    for a,b,out_w in parts:
        piece = art.crop((a,0,b,art.height)).resize((out_w,h),Image.Resampling.LANCZOS)
        frame.alpha_composite(piece,(x,3))
        x += out_w
    coat_like_map(frame).save(dest / f"{phase}.webp", lossless=True, method=6, exact=True)
