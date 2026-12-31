"""Bake the existing authored maple into an actual closed front/back relief.

This generator uses the source alpha strictly for the contour (including roots)
and image-space distance for the canopy and trunk thickness. The camera-aligned
pigment is projected on the volume; it is not a flat card or pasted box.
"""
from pathlib import Path
from collections import Counter
from math import cos,sin,pi,sqrt
import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
from PIL import Image

root=Path(__file__).resolve().parents[1]
source=root/'art/meadow-maple-relief.webp'
im=Image.open(source).convert('RGBA')
w,h=im.size
alpha=gaussian_filter(np.asarray(im,dtype=np.float32)[:,:,3]/255,.42)
inside=alpha>=.51
# Separate depth behavior for branches/crown. Leaf lobes keep a broad rounded
# canopy; the roots and individual trunks taper at their own silhouettes.
dist=gaussian_filter(distance_transform_edt(inside),.7)
step=2
pitch=25*pi/180
coords=[]; ids={}; tris=[]
def vertex(p):
    p=tuple(round(float(v),5) for v in p)
    if p not in ids: ids[p]=len(coords);coords.append(p)
    return ids[p]
def face(pts):
    poly=[]
    for i,a in enumerate(pts):
        b=pts[(i+1)%3]; va=alpha[a[1],a[0]];vb=alpha[b[1],b[0]]
        if va>=.51: poly.append(a)
        if (va>=.51)!=(vb>=.51):
            f=(.51-va)/(vb-va);poly.append((a[0]+(b[0]-a[0])*f,a[1]+(b[1]-a[1])*f))
    if len(poly)<3:return
    out=[vertex(p) for p in poly]
    for i in range(1,len(out)-1):
        if len(set((out[0],out[i],out[i+1])))==3:tris.append((out[0],out[i],out[i+1]))
xs=list(range(0,w-1,step))+[w-1];ys=list(range(0,h-1,step))+[h-1]
for j,y in enumerate(ys[:-1]):
    for i,x in enumerate(xs[:-1]):
        x1,y1=xs[i+1],ys[j+1]
        a=(x,y);b=(x1,y);c=(x1,y1);d=(x,y1)
        face((a,c,b));face((a,d,c))
N=len(coords);edges=Counter(tuple(sorted((f[i],f[(i+1)%3]))) for f in tris for i in range(3))
# Convert pixels into the fixed camera's projected world scale. Depth is along
# camera normal, leaving the authored silhouette unchanged at the default view.
# Camera angle is 25 degrees (hybrid_stage.gd), height chosen to match lore.
unit=.0106;center_x=104.;ground_y=h-1.
p3=[]
for sign in [1,-1]:
    for x,y in coords:
        dd=max(0.,float(map_coordinates(dist,[[y],[x]],order=1,mode='nearest')[0])-.85)
        radius=23. if y<140 else 12.
        cap=.66 if y<140 else .30
        depth=sign*cap*sqrt(max(0.,min(1.,dd/radius)))
        # Narrow root thickness near contact floor, to avoid protrusion below it.
        depth*=min(1.,max(.08,(ground_y-y)/18.))
        p3.append(((x-center_x)*unit,(ground_y-y)*unit/cos(pitch)+depth*sin(pitch),depth*cos(pitch)))
faces=tris+[(c+N,b+N,a+N) for a,b,c in tris]
for f in tris:
    for i in range(3):
        a,b=f[i],f[(i+1)%3]
        if edges[tuple(sorted((a,b)))]==1:
            faces.extend([(b,a,a+N),(b,a+N,b+N)])
# All edges of the final shape must have exactly two faces: true closed geometry.
finaledges=Counter(tuple(sorted((f[i],f[(i+1)%3]))) for f in faces for i in range(3))
assert set(finaledges.values())=={2},Counter(finaledges.values())
obj=root/'art/meadow-maple-relief.obj'
with obj.open('w') as stream:
    stream.write('# closed rounded relief of source maple.webp\no MeadowMapleRelief\ns 1\n')
    for p in p3:stream.write('v %.6f %.6f %.6f\n'%p)
    for i in range(2*N):
        x,y=coords[i%N];stream.write('vt %.6f %.6f\n'%((x+.5)/w,1-(y+.5)/h))
    for f in faces:stream.write('f '+' '.join(f'{i+1}/{i+1}' for i in f)+'\n')
print(f'Closed mesh: {len(p3)} vertices and {len(faces)} faces')
