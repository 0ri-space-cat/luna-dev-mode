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
    frame.save(dest / f"{phase}.webp", lossless=True, method=6, exact=True)
