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
def outline_widths(im, loc):
    # Start on the alpha edge, walk along the inward normal through dark
    # ink into the brighter fill. Ignore dark garments, overlaps and narrow
    # slivers with no distinct ink/fill transition.
    alpha = samples(im[:,:,3],loc)
    g = np.arange(-3,8.01,.125)
    yy,xx,dy,dx=loc
    coords=[yy[:,None]+dy[:,None]*g,xx[:,None]+dx[:,None]*g]
    opa=map_coordinates(im[:,:,3],coords,order=1,mode="nearest")
    luma=map_coordinates(signal(im),coords,order=1,mode="nearest")
    edge_ok=(alpha[:,0]<.16)&(alpha[:,-1]>.84)&(np.abs(np.diff(alpha,axis=1)).sum(axis=1)<1.36)
    done=np.zeros(len(yy),bool)
    result=np.zeros(len(yy))
    # Half-pixel transition interpolation, rather than counting a binary mask.
    def cross(a, ix, thresh):
        q=max(1,int(ix))
        old,new=a[q-1],a[q]
        return g[q-1]+.125*np.clip((thresh-old)/max(.000001,new-old),0,1)
    for i in np.flatnonzero(edge_ok):
        a,y=opa[i],luma[i]
        mid=np.argmax(a>=.50)
        start=np.argmax(a>=.94)
        if start<=mid or start+14>=len(g) or not np.all(a[start:start+9]>.88):
            continue
        band=y[start:start+11]
        dark_pos=start+int(np.argmin(band))
        dark=y[dark_pos]
        if dark>.38:
            continue
        fill_segment=y[dark_pos+6:]
        if len(fill_segment)<8:
            continue
        bright=float(np.percentile(fill_segment,80))
        if bright<.45 or bright-dark<.16:
            continue
        t=(dark+bright)*.5
        end=next((k for k in range(dark_pos+1,len(g)-5) if np.all(y[k:k+6]>t)),0)
        if not end or not np.all(a[start:end+6]>.85):
            continue
        w=cross(y,end,t)-cross(a,mid,.50)
        if .25 < w < 7.5:
            result[i]=w; done[i]=True
    return result,done

def outline_result(ims):
    loc=alpha_loc(ims[0])
    sets=[outline_widths(im,loc) for im in ims]
    valid=np.logical_and.reduce([k for _,k in sets])
    return np.array([a[valid] for a,_ in sets]).T

def compare(ims, kind):
    return outline_result(ims) if kind == "outline" else result(ims,kind)

def quant(rows, q):
    return float(np.percentile(rows,q)) if len(rows) else float("nan")

def summary(folder,baseline=None, verbose=False):
    import re
    poses=sorted((p.stem for p in folder.glob("*.png") if re.fullmatch(r"[0-7]-(?:idle|walk\d+|run\d+|cast\d+)",p.stem) and not p.stem.endswith("-idle")))
    cache={}
    flags=[]
    for name in poses:
        direction=name[0]
        if direction not in cache:
            i=get(folder,direction+"-idle")
            cache[direction]=[compare([i],kind)[:,0] for kind in ("silhouette","outline","ink")]
        image=get(folder,name)
        ims=[get(baseline,name),image] if baseline else [image]
        edge, ink_band, inner = [compare(ims,k) for k in ("silhouette","outline","ink")]
        refs=cache[direction]
        q=[quant(val[:, -1],p) for val,p in [(edge,50),(ink_band,80),(inner,50)]]
        a=[quant(val,p) for val,p in zip(refs,(50,80,50))]
        before=[quant(val[:,0],p) for val,p in [(edge,50),(ink_band,80),(inner,50)]] if baseline else None
        reasons=[]
        if len(edge)>80 and q[0]>a[0]+.25: reasons.append("soft")
        if len(ink_band)>45 and q[1]>a[1]+.45: reasons.append("heavy")
        if len(inner)>65 and q[2]>a[2]+.35: reasons.append("soft-inside")
        if reasons: flags.append(name+":"+",".join(reasons))
        if verbose or reasons:
            vals=lambda x:'/'.join(f"{z:.2f}" for z in x)
            print(f"{name:<9} {'before '+vals(before)+' → ' if before else ''}{vals(q)}; idle {vals(a)}; counts {len(edge)}/{len(ink_band)}/{len(inner)} {' '.join(reasons)}")
    if not poses:
        raise SystemExit("No production pose captures found.")
    print(f"{len(poses)} frames, {len(flags)} flagged: {', '.join(flags) or 'none'}")
    print("In each triple: outer 10–90% spread / outer dark-stroke p80 / internal edge spread.")
    print("Flags are a review list, not automatic grounds for replacement.")

def self_test():
    from scipy.special import ndtr
    xx = np.arange(96) - 25.2
    def render(boundary_blur, line_width):
        a = ndtr(xx/boundary_blur)
        fill = 0.12 + 0.63 * ndtr((xx-line_width)/.42)
        row = np.stack((fill, fill, fill, a),axis=1)
        return np.tile(row[np.newaxis,:,:], (44,1,1))
    sharp, soft, thick = render(.55,2.4), render(1.0,2.4), render(.55,4.0)
    outer = [quant(compare([im],"silhouette")[:,0],50) for im in (sharp,soft,thick)]
    ink_w = [quant(compare([im],"outline")[:,0],80) for im in (sharp,soft,thick)]
    assert outer[1]-outer[0]>.6 and abs(outer[2]-outer[0])<.01, outer
    assert ink_w[2]-ink_w[0]>.9, ink_w
    print("Synthetic calibration OK: blur widens the alpha transition; thicker ink doesn't.")


def main():
    import argparse
    parser = argparse.ArgumentParser(description="Measure silhouette softness and outline thickness in rendered pixels.")
    parser.add_argument("current", type=Path, nargs="?")
    parser.add_argument("--self-test", action="store_true")
    parser.add_argument("--baseline", type=Path, help="Optional same-scale, same-phase previous capture.")
    parser.add_argument("--verbose", action="store_true", help="Print all measured cels, not only flags.")
    args = parser.parse_args()
    if args.self_test:
        self_test()
    else:
        if args.current is None:
            parser.error("capture directory is required")
        summary(args.current,args.baseline,args.verbose)

if __name__ == "__main__":
    main()
