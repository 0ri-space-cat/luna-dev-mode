# Requires Python 3, numpy, scipy and Pillow. Use the same camera scale in both captures.
from pathlib import Path
from PIL import Image
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates, distance_transform_edt
grid=np.arange(-4,4.01,.125)
def get(folder, name): return np.asarray(Image.open(folder/(name+'.png')).convert('RGBA'),dtype=float)/255
def signal(im): return im[:,:,:3]@np.array([.2126,.7152,.0722])
def samples(im, loc):
    yy,xx,dy,dx=loc
    return map_coordinates(im,[yy[:,None]+dy[:,None]*grid,xx[:,None]+dx[:,None]*grid],order=1,mode='nearest')
def field(im,mask):
    dy,dx=np.gradient(gaussian_filter(im,.65))
    yy,xx=np.nonzero(mask)
    norm=np.maximum(np.hypot(dy[yy,xx],dx[yy,xx]),.00001)
    return yy,xx,dy[yy,xx]/norm,dx[yy,xx]/norm
def widths(rows,*,internal=False):
    lo=np.median(rows[:,:5],axis=1) if internal else np.zeros(len(rows))
    hi=np.median(rows[:,-5:],axis=1) if internal else np.ones(len(rows))
    contrast=hi-lo
    n=(rows-lo[:,None])/np.maximum(contrast[:,None],.0001)
    # Restrict to single ordered transitions without conflicting edges.
    variation=np.abs(np.diff(n,axis=1)).sum(axis=1)
    which=(contrast>=.16)&(n[:,0]<.16)&(n[:,-1]>.84)&(variation<1.38)
    norm=np.maximum.accumulate(n,axis=1)
    def cross(level):
        i=np.minimum((norm<level).sum(axis=1),norm.shape[1]-1)
        a,b=norm[np.arange(len(i)),np.maximum(0,i-1)],norm[np.arange(len(i)),i]
        return grid[np.maximum(0,i-1)]+(level-a)/np.maximum(.00001,b-a)*.125
    t0,t1=cross(.1),cross(.9)
    which &= (t1>t0)&(t0>-3.85)&(t1<3.85)
    return t1-t0, which
def alpha_loc(im):
    a=im[:,:,3]
    return field(a,(a>.27)&(a<.73))
def ink_loc(im):
    x=signal(im)
    dy,dx=np.gradient(gaussian_filter(x,.65))
    return field(x,(np.hypot(dx,dy)>.08)&(distance_transform_edt(im[:,:,3]>.985)>5))
def result(ims,kind):
    i=ims[0]
    loc=alpha_loc(i) if kind=='silhouette' else ink_loc(i)
    sets=[widths(samples(im[:,:,3] if kind=='silhouette' else signal(im),loc),internal=kind!='silhouette') for im in ims]
    valid=np.logical_and.reduce([k for _,k in sets])
    return np.array([a[valid] for a,_ in sets]).T
def main():
    import argparse
    parser = argparse.ArgumentParser(description="Measure rendered Luna edge spread in game pixels.")
    parser.add_argument("current", type=Path)
    parser.add_argument("--baseline", type=Path, help="Optional same-scale, same-phase previous capture.")
    args = parser.parse_args()
    for kind in ("silhouette", "ink"):
        campaign, standing = [], []
        for direction in (0, 4):
            standing.append(result([get(args.current, f"{direction}-idle")], kind))
            for slot in range(4):
                name = f"{direction}-run{slot}"
                images = [get(args.current, name)]
                if args.baseline:
                    images.insert(0, get(args.baseline, name))
                campaign.append(result(images, kind))
        data = np.concatenate(campaign)
        idle_px = float(np.median(np.concatenate(standing)))
        median = np.median(data, axis=0)
        if not len(data) or not np.isfinite(idle_px) or not np.all(np.isfinite(median)):
            raise SystemExit(f"No reliable {kind} matches; review the original captures.")
        names = ["baseline", "current"] if args.baseline else ["current"]
        print(f"{kind}: {len(data)} samples, idle median {idle_px:.2f} px")
        for i, name in enumerate(names):
            print(f"  {name}: {median[i]:.2f} px median; {np.percentile(data,80,axis=0)[i]:.2f} px p80")
        if kind == "silhouette" and median[-1] > idle_px + 0.25:
            print("  FLAG: sprint has a softer edge than matching idle; inspect captures.")
    print("Measurements flag differences; they don't judge line weight or art style.")

if __name__ == "__main__":
    main()
