extends RefCounted
## Reusable, real indexed meshes. Colors are part of the sculpt material,
## not cutouts of the reference. Mesh triangles are also the collision source.
var verts:=PackedVector3Array()
var ns:=PackedVector3Array()
var colors:=PackedColorArray()
var uv:=PackedVector2Array()
var indices:=PackedInt32Array()
func vertex(p:Vector3,c:Color,ink:=Vector2.ZERO,normal:=Vector3.ZERO)->int:
	var i:=verts.size()
	verts.append(p);colors.append(c);uv.append(ink);ns.append(normal)
	return i
func tri(a:int,b:int,c:int):
	# Candidate indices can refer to the next vertex in a ring. Filter
	# degenerate pole/leaf-tip triangles after the entire mesh exists.
	indices.append_array(PackedInt32Array([a,c,b]))
func face(a:Vector3,b:Vector3,c:Vector3,col:Color,ink:=Vector2.ZERO):
	var n:Vector3=(b-a).cross(c-a).normalized()
	var i:=vertex(a,col,ink,n)
	vertex(b,col,ink,n);vertex(c,col,ink,n);tri(i,i+1,i+2)
func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color,ink:=Vector2.ZERO):
	face(a,b,c,col,ink);face(a,c,d,col,ink)
func append_surface(other:RefCounted):
	var start:=verts.size()
	verts.append_array(other.verts);ns.append_array(other.ns);colors.append_array(other.colors);uv.append_array(other.uv)
	for i:int in other.indices:indices.append(start+i)
func mesh()->ArrayMesh:
	# Solve smooth normals on every parametric shape. Flat facets retain
	# their authored explicit normals. Distinct leaf folds stay intentional.
	var summed:=PackedVector3Array();summed.resize(verts.size())
	var cleaned:=PackedInt32Array()
	for i in range(0,indices.size(),3):
		var a:=indices[i];var b:=indices[i+2];var c:=indices[i+1]
		var cross:Vector3=(verts[b]-verts[a]).cross(verts[c]-verts[a])
		if not cross.is_finite() or cross.length_squared()<1e-14:continue
		cleaned.append_array(PackedInt32Array([a,c,b]))
		var normal:Vector3=cross.normalized()
		for j:int in [a,b,c]:summed[j]+=normal
	indices=cleaned
	for i in ns.size():
		if ns[i].is_zero_approx():ns[i]=summed[i].normalized() if summed[i].is_finite() and not summed[i].is_zero_approx() else Vector3.UP
	var arr:=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=verts;arr[Mesh.ARRAY_NORMAL]=ns;arr[Mesh.ARRAY_COLOR]=colors;arr[Mesh.ARRAY_TEX_UV]=uv;arr[Mesh.ARRAY_INDEX]=indices
	var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return m
# Rounded, scalloped leaf/canopy volume. A systematic silhouette rather
# than many disconnected spheres. Lobe spacing and size are adjustable.
func lobe(center:Vector3,r:Vector3,col:Color,ink:=Vector2(.8,1.),lobes:=7,phase:=0.,detail:=24,rings:=10):
	var start:=verts.size()
	for j in range(rings+1):
		var phi:=PI*float(j)/float(rings)
		var dy:=cos(phi)
		var rad:=maxf(0.,sin(phi))
		for k in detail:
			var a:=TAU*float(k)/detail
			var w:=1.+.095*cos(a*lobes+phase)*pow(rad,.95)+.025*sin(a*(lobes-2)-phase)
			var p:=center+Vector3(cos(a)*r.x*rad*w,dy*r.y,sin(a)*r.z*rad*w)
			vertex(p,col,ink)
			if j:
				var p0:=start+(j-1)*detail+k
				var p1:=start+(j-1)*detail+(k+1)%detail
				var p2:=start+j*detail+(k+1)%detail
				var p3:=start+j*detail+k
				tri(p0,p1,p3);tri(p1,p2,p3)
# Curved leaf as a closed sculpted lens whose midrib is lifted. At rest
# broad leaf silhouettes stay thick under oblique projection and outline.
func leaf(root:Vector3,tip:Vector3,width:float,c:Color,ink:=Vector2(.65,1.)):
	var axis:=tip-root
	var side:=axis.cross(Vector3.UP).normalized()
	if side.length_squared()<.01:side=Vector3.RIGHT
	var start:=verts.size();const N:=10;const R:=8
	for j in range(N+1):
		var t:=float(j)/N
		var center:=root.lerp(tip,t)+Vector3.UP*(.20*axis.length()*sin(PI*t))
		var envelope:=pow(maxf(0.,sin(PI*t)),.78)
		for k in R:
			var a:=TAU*float(k)/R
			var p:=center+side*width*envelope*cos(a)+Vector3.UP*(width*.20*envelope*sin(a))
			vertex(p,c,ink)
			if j:
				var b:=start+(j-1)*R+k;var n:=start+(j-1)*R+(k+1)%R;var m:=start+j*R+(k+1)%R;var k2:=start+j*R+k
				tri(b,k2,n);tri(n,k2,m)
func branch(a:Vector3,b:Vector3,rad_a:float,rad_b:float,palette:Array,segments:=9,angle:=0.):
	var up:=(b-a).normalized()
	var side:=up.cross(Vector3.FORWARD).normalized()
	if side.length_squared()<.01:side=Vector3.RIGHT
	var cross:=side.cross(up).normalized()
	var aa:=PackedVector3Array();var bb:=PackedVector3Array()
	for i in segments:
		var t:=TAU*float(i)/segments+angle
		var v:=side*cos(t)+cross*sin(t)
		aa.append(a+v*rad_a);bb.append(b+v*rad_b)
	for i in segments:
		var j:=(i+1)%segments
		var color:Color=palette[i%palette.size()]
		quad(aa[i],bb[i],bb[j],aa[j],color,Vector2(.75,0.))
	for i in range(1,segments-1):
		face(a,aa[i],aa[i+1],palette[0],Vector2.ZERO)
		face(b,bb[i+1],bb[i],palette[0],Vector2.ZERO)
# Angular crystal with lower prismatic body, bright ridge and pointed tip.
func crystal(base:Vector3,radius:float,height:float,tilt:Vector3,phase:float):
	var axis:=Vector3.UP+tilt
	var shoulder:=base+axis*height*.73
	var top:=base+axis*height
	var pal:=[Color("#b44cee"),Color("#e874ff"),Color("#802bd4"),Color("#d15dfa"),Color("#ed9dff"),Color("#9235dd")]
	var a:=PackedVector3Array();var b:=PackedVector3Array()
	for i in 6:
		var u:=TAU*float(i)/6.+phase
		var off:=Vector3(cos(u),0.,sin(u))*radius
		a.append(base+off*.60);b.append(shoulder+off)
	for i in 6:
		var j:=(i+1)%6;var c:Color=pal[i]
		quad(a[i],b[i],b[j],a[j],c,Vector2(.54,0.))
		face(b[i],top,b[j],c.lightened(.18),Vector2(.52,0.))
		# Thin bright mineral ridge is an actual facet inset, not a duplicate outline.
		var v0:=a[i].lerp(a[j],.055);var v1:=b[i].lerp(b[j],.045)
		quad(a[i].lerp(v0,.2),b[i].lerp(v1,.2),v1,v0,Color("#f8caff"),Vector2.ZERO)
	for i in range(1,5):face(a[0],a[i],a[i+1],pal[2],Vector2.ZERO)
