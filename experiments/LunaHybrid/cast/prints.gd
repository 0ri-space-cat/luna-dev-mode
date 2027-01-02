extends "res://cast/wardrobe.gd"
## Ink is skinned with the sweatshirt. Subdivide long edges before bending
## them around the same chest sections used by pullover().
func cloth_z(x:float,y:float)->float:
	for i in range(2,CHEST.size()-1):
		var a:Array=CHEST[i-1]
		var b:Array=CHEST[i]
		if y>b[0]:continue
		var t:=inverse_lerp(a[0],b[0],y)
		var width:=lerpf(a[1],b[1],t)
		return lerpf(a[2],b[2],t)*sqrt(maxf(.01,1.-x*x/(width*width)))
	return 0.

func ink_triangle(a:Vector2,b:Vector2,c:Vector2,col:Color,layer:float):
	var ab:=a.distance_squared_to(b)
	var bc:=b.distance_squared_to(c)
	var ca:=c.distance_squared_to(a)
	if maxf(ab,maxf(bc,ca))>16.:
		if bc>=ab and bc>=ca:
			ink_triangle(b,(b+c)*.5,a,col,layer)
			ink_triangle((b+c)*.5,c,a,col,layer)
		elif ca>=ab and ca>=bc:
			ink_triangle(c,(c+a)*.5,b,col,layer)
			ink_triangle((c+a)*.5,a,b,col,layer)
		else:
			ink_triangle(a,(a+b)*.5,c,col,layer)
			ink_triangle((a+b)*.5,b,c,col,layer)
		return
	var start:=verts.size()
	for p:Vector2 in [a,b,c]:
		verts.append(point(Vector3(p.x,p.y,cloth_z(p.x,p.y)+layer)))
		colors.append(col)
	tri(start,start+1,start+2)

func print_shape(path:Array,c:String,layer:float):
	var pts:=PackedVector2Array()
	for p in path:pts.append(Vector2(p[0],115.+p[1]))
	var faces:=Geometry2D.triangulate_polygon(pts)
	assert(not faces.is_empty())
	var start:=verts.size()
	var col:=Color(Color(c),0.)
	for i in range(0,faces.size(),3):
		ink_triangle(pts[faces[i]],pts[faces[i+1]],pts[faces[i+2]],col,layer)
	mark(start,0.,.04)

func print_line(path:Array,c:String,layer:float):
	var knots:=[]
	for p in path:knots.append([p[0],115.+p[1],layer,p[2]])
	var start:=verts.size()
	sweep(knots,c,-1.,0.,.02,.16,4,8)
	for i in range(start,verts.size()):
		verts[i].z+=cloth_z(verts[i].x*100.,verts[i].y*100.)*.01

# Natural Earth, QGIS world_map.gpkg. Simplified orthographic projection
# centred on 76°W. Keep the isthmus legible on a 30 cm print.
const LAND=[
	[[-8.63,12.26],[-6.06,13.72],[-2.85,14.46],[-2.22,13.88],[-.11,14.89],[.33,14.81],[-.7,14.41],[1.51,13.77],[.23,13.53],[-.97,13.69],[-2.36,13.05],[-.65,11.7],[-.26,13.29],[1.49,13.03],[4.02,10.93],[2.99,11.73],[1.53,11.49],[2.74,10.66],[.42,9.79],[-1.18,7.85],[-1.04,6.38],[-1.79,7.51],[-4.05,7.43],[-4.86,6.9],[-5.06,5.29],[-4.48,4.68],[-2.67,5.52],[-3.28,4.16],[-1.85,3.94],[-1.18,2.52],[-.34,2.28],[-1.25,1.97],[-3.04,3.6],[-6.57,4.72],[-7.84,7.83],[-7.71,5.83],[-8.36,6.98],[-8.64,9.42],[-6.71,12.77]],
	[[-1.1,2.13],[-.25,2.24],[1.1,3.24],[3.6,2.8],[6.23,1.14],[6.47,0],[9.74,-1.43],[7.98,-5.62],[6.44,-6.31],[3.72,-9.27],[2.15,-9.83],[1.13,-11.65],[1.59,-12.28],[.61,-12.24],[.05,-10.93],[.58,-10.54],[1.4,-4.75],[.02,-3.79],[-1.39,-1.22],[-.39,1.72]],
	[[2.31,14.32],[6.43,13.47],[4.55,13.1],[3.65,12.86]],
	[[12.8,2.95],[13.9,1.14],[14.7,1.65],[14.94,-1.32],[14.04,-5.28],[12.25,-8.57],[13.54,-1.56],[12.19,2.9]]
]

func earth_print():
	var disc:=[]
	for i in 64:
		var a:=i*TAU/64.
		disc.append([15.3*cos(a),15.3*sin(a)])
	print_shape(disc,"79bdfa",.34)
	for i in LAND.size():
		print_shape(LAND[i],"83d995" if i<2 else "8ed994",.73)
	print_line([[-2.4,5.7,.1],[-1,5.4,.28],[.4,5.1,.04]],"8ed994",.86)

func cosmo_print():
	var ice:="baf9ff"
	var blue:="65ddfa"
	# Twin flukes, arched back, rounded forehead and swept-up mouth.
	print_shape([[-16,9],[-13.4,8.7],[-11.8,7.8],[-10.9,6],[-10,7.5],[-8.8,8.15],[-7,8.3],[-7.5,6.1],[-8.7,5],[-10,4.8],[-9.1,2.4],[-7.6,1.6],[-5.4,2.6],[-2.5,5.5],[.4,7.4],[3.6,8.6],[7,8.5],[10.4,7.4],[13.4,5.3],[15.2,2.4],[15.65,-.6],[15.2,-2.5],[16,-2.2],[15.2,-4.4],[12.6,-6.5],[9.2,-7.95],[5,-8.45],[1,-8.1],[-4,-6.9],[-8,-5.2],[-11,-2.6],[-12.3,.4],[-12.3,4.75],[-14.3,5.65],[-15.6,7.1]],blue,.36)
	print_shape([[-10,-3],[-6,-4.55],[-1,-5.5],[5,-5.8],[10,-5],[13.6,-3.3],[16,-2.2],[15.2,-4.4],[12.6,-6.5],[9.2,-7.95],[5,-8.45],[1,-8.1],[-4,-6.9],[-8,-5.2]],ice,.71)
	print_shape([[-.9,-4.3],[4,-4.7],[2.8,-7.85],[.4,-9.7],[-2.45,-10.6],[-2,-8]],"54c7ef",.99)
	print_line([[8.4,.3,.06],[9.85,1.53,.55],[11.3,.6,.07]],"20599c",.92)
	print_line([[11.2,-2.2,.06],[13,-3.1,.39],[15.6,-2.1,.06]],"20599c",.94)
	print_line([[-4.9,.45,.05],[-2,1.1,.33],[.4,3.9,.48],[3,4.5,.44],[4.45,3,.43],[3.6,1.3,.41],[2.16,1.36,.41],[2,2.5,.13]],ice,.81)
	for p in [[6,4,.63],[6.9,2.2,.39],[4.8,5.8,.34],[-4,7.4,1.05],[-1.6,9.9,.71]]:
		oval(p[0],115+p[1],cloth_z(p[0],115+p[1])+1.,p[2],p[2],.1,ice,0.,0.)
