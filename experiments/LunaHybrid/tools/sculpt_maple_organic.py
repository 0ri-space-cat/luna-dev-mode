"""Sculpt a genuine volumetric cartoon maple; no projected artwork or cards.

The trunk and roots are a connected smooth union of tapering woody forms.
Five irregular rounded crowns have independent, deeply volumetric silhouettes.
Marching tetrahedra extracts closed surface meshes from authored SDFs. The
optional tree playground uses the baked, compressed Godot meshes directly.
"""
from pathlib import Path
from collections import Counter
from math import ceil
import numpy as np
from scipy.ndimage import map_coordinates

ROOT=Path(__file__).resolve().parents[1]
ART=ROOT/'art'
STEP=.061

def smooth_min(a,b,k):
 h=np.maximum(k-np.abs(a-b),0)/k
 return np.minimum(a,b)-h*h*k*.25

def capsule(x,y,z,a,b,r0,r1):
 a=np.asarray(a);b=np.asarray(b);ab=b-a
 px=x-a[0];py=y-a[1];pz=z-a[2]
 t=np.clip((px*ab[0]+py*ab[1]+pz*ab[2])/np.dot(ab,ab),0,1)
 return np.sqrt((px-t*ab[0])**2+(py-t*ab[1])**2+(pz-t*ab[2])**2)-(r0+(r1-r0)*t)

def ellipsoid(x,y,z,center,radii):
 p=[x-center[0],y-center[1],z-center[2]];r=np.asarray(radii)
 q=np.sqrt(sum((p[i]/r[i])**2 for i in range(3)))
 return (q-1)*min(r)

def woody(x,y,z):
 # Wide, asymmetrically curved trunk and four low flared roots. Each fork
 # graduates into the main stem; the entire woody body is a single manifold.
 paths=[
  ([(-.02,.15,.02),(.13,.41,.02),(.18,.70,.02),(.10,1.02,.01),(-.08,1.34,.0),(-.20,1.64,.01),(-.22,2.14,.04)],[.22,.21,.19,.16,.135,.112,.075]),
  ([(.0,.16,.03),(-.20,.12,.17),(-.42,.07,.29),(-.58,.04,.39)],[.19,.13,.084,.027]),
  ([(.10,.14,.01),(.30,.10,.06),(.50,.055,.15),(.56,.03,.20)],[.17,.105,.07,.025]),
  ([(.0,.15,-.03),(-.13,.09,-.26),(-.28,.04,-.42)],[.18,.12,.038]),
  ([(.10,.14,.03),(.20,.095,-.25),(.40,.04,-.47)],[.16,.11,.035]),
  ([(-.03,1.22,.02),(-.10,1.46,.01),(-.44,1.75,.02),(-.83,2.07,.04)],[.135,.098,.073,.043]),
  ([(-.13,1.49,.0),(.09,1.71,.01),(.49,1.92,.06),(.83,2.23,.10)],[.115,.091,.065,.038]),
  ([(-.15,1.52,-.02),(.02,1.77,-.27),(.29,2.31,-.42)],[.105,.078,.035]),
  ([(-.18,1.62,.02),(-.29,2.12,.20),(-.30,2.40,.24)],[.105,.071,.036]),
 ]
 field=np.full(np.broadcast_shapes(x.shape,y.shape,z.shape),100.,np.float32)
 for points,r in paths:
  for i in range(len(points)-1):field=smooth_min(field,capsule(x,y,z,points[i],points[i+1],r[i],r[i+1]),.073)
 return field

# Main five crowns, each with a unique cluster of small rounded outgrowths
# rather than spheres stuck together or a uniform scalloped plate. The depth
# offsets are deliberate and give the 41-degree side views real volume.
CLUSTERS=[
 ((-.12,2.79,-.17),(.61,.55,.60),[((-.56,.38,-.04),(.70,.56,.63)),((.57,.06,-.17),(.63,.65,.66)),((-.12,-.45,.38),(.62,.54,.56))]),
 ((-.82,2.23,.03),(.51,.46,.51),[((-.52,.34,.12),(.72,.60,.63)),((.32,.08,.50),(.64,.60,.58)),((-.24,-.35,-.35),(.68,.57,.64))]),
 ((.79,2.24,.04),(.54,.46,.54),[((.52,.34,.02),(.72,.59,.65)),((-.26,-.32,.47),(.68,.62,.56)),((-.18,.13,-.52),(.60,.61,.65))]),
 ((.31,2.55,-.49),(.51,.49,.50),[((.43,.34,-.24),(.64,.66,.63)),((-.29,-.23,.42),(.63,.55,.69))]),
 ((-.28,2.57,.34),(.60,.51,.57),[((-.47,.40,.11),(.63,.66,.63)),((.38,.05,.42),(.65,.59,.64)),((-.04,-.43,.32),(.68,.54,.63))]),
]

def canopy_sdf(spec):
 center,rad,lobes=spec
 def f(x,y,z):
  field=ellipsoid(x,y,z,center,rad)
  for offset,lobe in lobes:
   c=tuple(center[i]+offset[i]*rad[i] for i in range(3));r=tuple(rad[i]*lobe[i] for i in range(3))
   field=smooth_min(field,ellipsoid(x,y,z,c,r),.087)
  # Quiet irregularity on the surface, just enough to feel sculpted.
  field+=.012*np.sin(10.3*x+4.1*y)*np.sin(8.7*z-2.0*y)*np.cos(8.3*y+2.7*x)
  return field
 return f

# Six tetrahedra sharing the 0--7 diagonal, with conforming cube faces.
CUBE=np.array([(0,0,0),(1,0,0),(0,1,0),(1,1,0),(0,0,1),(1,0,1),(0,1,1),(1,1,1)])
TETS=[(0,1,3,7),(0,3,2,7),(0,2,6,7),(0,6,4,7),(0,4,5,7),(0,5,1,7)]

def extract(sdf,bounds,name):
 lo=np.asarray(bounds[0]);hi=np.asarray(bounds[1]);n=np.ceil((hi-lo)/STEP).astype(int)+1
 axes=[lo[i]+np.arange(n[i])*STEP for i in range(3)]
 x,y,z=np.meshgrid(*axes,indexing='ij',sparse=True)
 f=sdf(x,y,z).astype(np.float32)
 corners=[f[i:i+n[0]-1,j:j+n[1]-1,k:k+n[2]-1] for i,j,k in CUBE]
 active=np.argwhere((np.minimum.reduce(corners)<0)&(np.maximum.reduce(corners)>0))
 verts=[];ids={};faces=[]
 def add(p,key):
  if key not in ids:ids[key]=len(verts);verts.append(p)
  return ids[key]
 for cell in active:
  ix=cell+CUBE;vv=f[ix[:,0],ix[:,1],ix[:,2]]
  for tet in TETS:
   inside=[i for i in tet if vv[i]<0];outside=[i for i in tet if vv[i]>=0]
   if not inside or not outside:continue
   points=[]
   for a in inside:
    for b in outside:
     t=vv[a]/(vv[a]-vv[b]);points.append((lo+(ix[a]+t*(ix[b]-ix[a]))*STEP,tuple(sorted((tuple(ix[a]),tuple(ix[b]))))))
   center=np.mean([p[0] for p in points],axis=0);outward=np.mean(ix[outside],axis=0)-np.mean(ix[inside],axis=0)
   normal=outward/np.linalg.norm(outward)
   u=points[0][0]-center;u/=np.linalg.norm(u);v=np.cross(normal,u)
   points.sort(key=lambda p:np.arctan2(np.dot(p[0]-center,v),np.dot(p[0]-center,u)))
   indices=[add(p,key) for p,key in points]
   for i in range(1,len(indices)-1):
    a,b,c=(indices[0],indices[i],indices[i+1]);faces.append((a,b,c))
 # Numerical gradient yields smooth skin across every smooth union; no seams.
 verts=np.asarray(verts);g=np.gradient(f,STEP)
 coords=((verts-lo)/STEP).T
 normals=np.stack([map_coordinates(field,coords,order=1,mode='nearest') for field in g],axis=1)
 normals/=np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-8)
 # Enforce winding against outward field normal (OBJ conventional CCW).
 clean=[]
 for a,b,c in faces:
  cross=np.cross(verts[b]-verts[a],verts[c]-verts[a])
  if np.linalg.norm(cross)<1e-15:continue
  clean.append((a,b,c) if np.dot(cross,normals[a]+normals[b]+normals[c])>0 else (a,c,b))
 edge_count=Counter(tuple(sorted((face[i],face[(i+1)%3]))) for face in clean for i in range(3))
 assert set(edge_count.values())=={2},(name,Counter(edge_count.values()))
 with (ART/f'{name}.obj').open('w') as stream:
  stream.write(f'o {name}\ns 1\n')
  for p in verts:stream.write('v %.6f %.6f %.6f\n'%tuple(p))
  for p in normals:stream.write('vn %.6f %.6f %.6f\n'%tuple(p))
  for a,b,c in clean:stream.write(f'f {a+1}//{a+1} {b+1}//{b+1} {c+1}//{c+1}\n')
 print(name,len(verts),len(clean),'closed triangles')

extract(woody,((-1.15,-.35,-.80),(1.15,2.50,.85)),'organic-maple-trunk')
for i,spec in enumerate(CLUSTERS):
 c,r,_=spec;lo=tuple(c[j]-r[j]*1.45-.05 for j in range(3));hi=tuple(c[j]+r[j]*1.45+.05 for j in range(3))
 extract(canopy_sdf(spec),(lo,hi),f'organic-maple-canopy-{i}')

# Second user-reference silhouette: quiet tapered tree with three broad rounded
# upright tiers and a little crown tip. Same true volume technique, no cards.
def tiered_trunk(x,y,z):
 paths=[
  ([(-.02,.08,.0),(.04,.40,.01),(.09,.76,.02),(.10,1.10,.01),(.06,1.43,.0),(-.02,1.82,.01)],[.10,.086,.075,.069,.061,.035]),
  ([(.07,.95,.0),(-.05,1.25,.04),(-.27,1.62,.02)],[.068,.054,.03]),
  ([(-.02,.06,.0),(-.13,.025,.06),(-.22,.015,.11)],[.10,.062,.025]),
  ([(.01,.07,-.01),(.16,.025,-.04),(.22,.012,-.08)],[.09,.055,.022]),
 ]
 field=np.full(np.broadcast_shapes(x.shape,y.shape,z.shape),100.,np.float32)
 for points,r in paths:
  for i in range(len(points)-1):field=smooth_min(field,capsule(x,y,z,points[i],points[i+1],r[i],r[i+1]),.038)
 return field

def tier_sdf(c,r,phase):
 def f(x,y,z):
  py=(y-c[1])/r[1]
  # The width is largest just below the tier's shoulder, but its base and top
  # are both rounded. The taper and lean vary with height, never a cone stack.
  taper=1.+.18*np.sin(py*1.6)+.10*np.cos(py*2.7)
  px=(x-c[0]-.08*py*np.sin(phase))/r[0]/taper
  pz=(z-c[2]-.04*py*np.cos(phase))/r[2]/taper
  phi=np.arctan2(pz,px)
  radial=np.sqrt(px*px+pz*pz)*(1.+.06*np.cos(3.*phi+phase)+.035*np.sin(5.*phi-phase))
  return ((radial**2.5+np.abs(py)**2.4)**(1/2.5)-1.)*min(r)
 return f

extract(tiered_trunk,((-.55,-.24,-.38),(.48,2.0,.38)),'tiered-maple-trunk')
for i,(c,r,ph) in enumerate([
 ((.02,1.74,.01),(.67,.42,.55),.45),
 ((-.03,2.22,-.015),(.53,.43,.47),1.7),
 ((-.09,2.66,-.02),(.42,.38,.38),2.1),
 ((-.12,2.96,-.01),(.25,.23,.25),.8),
]):
 lo=tuple(c[j]-r[j]*1.6-.05 for j in range(3));hi=tuple(c[j]+r[j]*1.6+.05 for j in range(3))
 extract(tier_sdf(c,r,ph),(lo,hi),f'tiered-maple-canopy-{i}')
