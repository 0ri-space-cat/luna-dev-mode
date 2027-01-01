"""Original feline silhouette generated as a smooth signed-distance iso-surface.
No external model, image or mesh asset. Binary arrays consumed by Godot ArrayMesh.
"""
from pathlib import Path
import struct
import numpy as np

STEP=.019

def ell(p,c,r):
    p=p-np.asarray(c,dtype=np.float32); r=np.asarray(r,dtype=np.float32)
    q=np.linalg.norm(p/r,axis=-1); w=np.linalg.norm(p/(r*r),axis=-1)
    return np.where(w>1e-6,q*(q-1)/np.maximum(w,1e-6),-min(r))

def capsule(p,a,b,ra,rb):
    a=np.asarray(a,dtype=np.float32); b=np.asarray(b,dtype=np.float32)
    h=np.clip(np.sum((p-a)*(b-a),axis=-1)/np.dot(b-a,b-a),0,1)
    return np.linalg.norm(p-a-h[...,None]*(b-a),axis=-1)-(ra+(rb-ra)*h)

def join(a,b,k):
    h=np.maximum(k-np.abs(a-b),0)/k
    return np.minimum(a,b)-.25*k*h*h

def field(p):
    # Low, plump quadruped. Four distinct soft legs and four real paws.
    v=ell(p,(0,.34,-.14),(.264,.265,.368))
    v=join(v,ell(p,(0,.41,.13),(.23,.25,.24)),.115)
    v=join(v,ell(p,(0,.57,.30),(.326,.296,.278)),.112)
    v=join(v,ell(p,(0,.467,.49),(.187,.105,.106)),.05)
    for s in (-1,1):
        for f in (-1,1):
            z=.13 if f==1 else -.34
            v=join(v,ell(p,(s*.185,.205,z),(.102,.156,.118 if f==1 else .141)),.079)
            v=join(v,ell(p,(s*.191,.079,z+.055),(.11,.076,.126)),.045)
        # Broad three-dimensional, rounded-triangle ear: tapered base to tip.
        # Two overlapping tapered paths give a thick, opaque wedge, not cards.
        ear= capsule(p,(s*.171,.728,.30),(s*.261,1.010,.283),.143,.031)
        ear=join(ear,capsule(p,(s*.218,.734,.285),(s*.261,1.010,.283),.107,.025),.026)
        v=join(v,ear,.060)
    # Connected, tapered, gently crooked raised tail with continuous curve.
    path=[((0,.388,-.433),.098),((.015,.46,-.57),.086),((.031,.60,-.65),.075),((.041,.76,-.665),.067),((.03,.875,-.632),.060),((.006,.965,-.565),.050),((-.008,1.00,-.50),.044)]
    # Interpolate centerline and taper with Catmull-Rom. The continuous
    # tube field has no smooth-min bulges at segment joins: use minimum
    # distance to many short, tangent-continuous tapered segments.
    guides=np.array([(*a,r) for a,r in path],dtype=np.float32)
    curve=[]
    for j in range(len(guides)-1):
        a,b,c,d=guides[max(j-1,0)],guides[j],guides[j+1],guides[min(j+2,len(guides)-1)]
        for k in range(5):
            u=k/5
            curve.append(.5*((2*b)+(-a+c)*u+(2*a-5*b+4*c-d)*u*u+(-a+3*b-3*c+d)*u*u*u))
    curve.append(guides[-1]);t=np.full(p.shape[:-1],100.,dtype=np.float32)
    # Only points close enough to the curve need the additional distance
    # evaluation, reducing offline bake time without changing the surface.
    mask=(p[...,2]<-.35)&(p[...,1]>.22)&(np.abs(p[...,0])<.24)
    cp=p[mask];dist=np.full(cp.shape[:-1],100.,dtype=np.float32)
    for a,b in zip(curve[:-1],curve[1:]):dist=np.minimum(dist,capsule(cp,a[:3],b[:3],a[3],b[3]))
    t[mask]=dist;v=join(v,t,.055)
    return v

def main():
    axes=[np.arange(-.50,.501,STEP,dtype=np.float32),np.arange(-.075,1.121,STEP,dtype=np.float32),np.arange(-.78,.681,STEP,dtype=np.float32)]
    x,y,z=np.meshgrid(*axes,indexing='ij'); v=field(np.stack([x,y,z],axis=-1))
    off=np.array([[0,0,0],[1,0,0],[0,1,0],[1,1,0],[0,0,1],[1,0,1],[0,1,1],[1,1,1]])
    corners=np.stack([v[i:len(axes[0])-1+i,j:len(axes[1])-1+j,k:len(axes[2])-1+k] for i,j,k in off],axis=-1)
    active=np.argwhere((corners.min(-1)<0)&(corners.max(-1)>=0)); vals=corners[tuple(active.T)]
    pos=(active[:,None,:]+off[None,:,:])*STEP+np.array([a[0] for a in axes]); triangles=[]
    for tet in [[0,1,3,7],[0,3,2,7],[0,2,6,7],[0,6,4,7],[0,4,5,7],[0,5,1,7]]:
        tp=pos[:,tet]; tv=vals[:,tet]; bits=((tv<0)*np.array([1,2,4,8])).sum(-1)
        for case in range(1,15):
            i=[k for k in range(4) if (case>>k)&1]; o=[k for k in range(4) if not(case>>k)&1]
            mask=bits==case
            if not np.any(mask): continue
            ps=tp[mask]; vs=tv[mask]
            def interp(a,b):
                if tet[a]>tet[b]: a,b=b,a
                k=vs[:,a]/(vs[:,a]-vs[:,b]); return ps[:,a]+k[:,None]*(ps[:,b]-ps[:,a])
            if len(i)==1:tr=[np.stack([interp(i[0],j) for j in o],axis=1)]
            elif len(o)==1:tr=[np.stack([interp(o[0],j) for j in i],axis=1)]
            else:
                a,b,c,d=interp(i[0],o[0]),interp(i[0],o[1]),interp(i[1],o[0]),interp(i[1],o[1]);tr=[np.stack([a,b,c],axis=1),np.stack([b,d,c],axis=1)]
            triangles.extend(tr)
    raw=np.concatenate(triangles).reshape((-1,3)); verts,inds=np.unique(raw,axis=0,return_inverse=True); verts=verts.astype(np.float32); faces=inds.reshape((-1,3)).astype(np.int32)
    # Outward smooth normals directly from the continuous field, independent
    # of marching triangle tessellation. Godot expects clockwise front faces.
    bump=np.eye(3,dtype=np.float32)*.001
    n=np.stack([(field(verts+d)-field(verts-d)) for d in bump],axis=-1); n=n/np.maximum(np.linalg.norm(n,axis=-1,keepdims=True),1e-9)
    vi=verts[faces]; gs=n[faces].mean(1); cross=np.cross(vi[:,1]-vi[:,0],vi[:,2]-vi[:,0]); flip=(cross*gs).sum(-1)>0
    faces[flip]=faces[flip][:,[0,2,1]]
    valid=(faces[:,0]!=faces[:,1])&(faces[:,1]!=faces[:,2])&(faces[:,0]!=faces[:,2]); faces=faces[valid]
    path=Path(__file__).with_name('sdf_cat.meshbin'); path.write_bytes(struct.pack('<II',len(verts),len(faces)*3)+verts.astype('<f4').tobytes()+n.astype('<f4').tobytes()+faces.astype('<i4').tobytes())
    print(f'{len(verts)} vertices / {len(faces)} faces, {path.stat().st_size} bytes, bounds {verts.min(0)}, {verts.max(0)}')
    edges=np.sort(np.concatenate([faces[:,[0,1]],faces[:,[1,2]],faces[:,[2,0]]]),axis=1); _,counts=np.unique(edges,axis=0,return_counts=True);print('nonmanifold edges:',np.count_nonzero(counts!=2),'total edges',len(counts))
if __name__=='__main__':main()
