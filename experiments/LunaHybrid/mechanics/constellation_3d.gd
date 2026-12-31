extends MeshInstance3D
## A small, reusable batch of solid tapered strokes and four-point stars.
## Coordinates are in the effect's local frame. The owner supplies game time.
const INK=preload("res://mechanics/constellation_3d.gdshader")
const PEARL=Color("fff8df")
var brush:=ImmediateMesh.new()
var used:=false

func _init():
	mesh=brush
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m:=ShaderMaterial.new()
	m.shader=INK
	material_override=m
	hide()

func begin():
	brush.clear_surfaces()
	used=false

func vertex(p:Vector3,c:Color):
	if not used:
		brush.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		used=true
	brush.surface_set_color(c)
	brush.surface_add_vertex(p)

func finish():
	if used:brush.surface_end()
	visible=used

func star(center:Vector3,axes:Basis,r:float,hue:Color,turn:=0.,width:=.79):
	if r<.003:return
	var x:=axes.x*cos(turn)+axes.y*sin(turn)
	var y:=axes.y*cos(turn)-axes.x*sin(turn)
	var front:=center+axes.z*r*.31
	var back:=center-axes.z*r*.31
	var a:=center+x*r*width
	for i in range(1,9):
		var angle:=i*PI*.25
		var b:=center+(x*width*cos(angle)+y*sin(angle))*r*(.315 if i%2 else 1.)
		var edge:=hue.lerp(PEARL,.31 if i%2 else .02)
		vertex(front,PEARL);vertex(a,edge);vertex(b,edge)
		vertex(back,hue);vertex(b,edge);vertex(a,edge)
		a=b

func stroke(points:PackedVector3Array,r:float,ink:Color,light:Color):
	if points.size()<3 or r<.0004:return
	var last:=PackedVector3Array()
	var side:=Vector3.ZERO
	var previous:=ink
	for i in points.size():
		var t:=float(i)/(points.size()-1.)
		var tangent:=(points[mini(points.size()-1,i+1)]-points[maxi(i-1,0)]).normalized()
		if i==0:side=tangent.cross(Vector3.UP if absf(tangent.y)<.9 else Vector3.RIGHT).normalized()
		var up:=tangent.cross(side).normalized()
		side=up.cross(tangent).normalized()
		var w:=r*pow(maxf(0.,sin(PI*t)),.71)*(.57+.65*t)
		var row:=PackedVector3Array()
		var color:=ink.lerp(light,smoothstep(.03,.94,t))
		for j in 6:
			var a:=TAU*j/6.
			row.append(points[i]+(side*cos(a)+up*sin(a))*w)
		if i:
			for j in 6:
				var k:=(j+1)%6
				vertex(last[j],previous);vertex(row[j],color);vertex(last[k],previous)
				vertex(last[k],previous);vertex(row[j],color);vertex(row[k],color)
		last=row
		previous=color

func arc(radius:float,y:float,offset:float,span:float,thickness:float,hue:Color,tilt:=.0):
	var pts:=PackedVector3Array()
	for i in 23:
		var t:=i/22.
		var a:=offset+t*span
		pts.append(Vector3(cos(a)*radius,y+tilt*sin(a),sin(a)*radius))
	stroke(pts,thickness,hue,PEARL)

func pulse(progress:float,view:Basis,hue:Color,kind:int):
	begin()
	var u:=clampf(progress,0.,1.)
	var slope:=1.-pow(1.-u,3.)
	var r:=.045+.40*slope
	var w:=1.-smoothstep(.42,1.,u)
	match kind:
		4:
			# Blink leaves a single crescent, open towards a travelling star.
			var arc_points:=PackedVector3Array()
			var pivot:=Vector3.UP*(.24+.32*slope)
			for i in 29:
				var a:=.79+4.49*i/28.+.72*u
				arc_points.append(pivot+(view.x*cos(a)+view.y*sin(a))*r*1.07)
			stroke(arc_points,.075*w,hue,PEARL)
			star(pivot+view.x*r*.78+view.y*r*.09,view,.181*w,Color("ffd469"),u*.46)
		5:
			# A pair of warm and cool trails trade places.
			for i in 2:
				var color:=hue if i==0 else Color("ff90c6")
				var path:=PackedVector3Array()
				for j in 23:
					var v:=j/22.
					var a:=PI*i+u*2.7+v*3.47
					path.append(Vector3(cos(a)*r*1.14,.73*v-.17+.18*u,sin(a)*r*1.14))
				stroke(path,.037*w,color,PEARL)
				star(path[-1],view,.117*w,color)
		6:
			# Time Echo runs the dial backwards and draws the dust inward.
			r=.59-.38*u
			for i in 4:
				var a:=PI*.50*i
				arc(r,.02,a+.085,1.40,.028*w,hue)
			var hand:=Vector3(cos(-TAU*u),.0,sin(-TAU*u))*r
			stroke(PackedVector3Array([Vector3.ZERO,hand*.44,hand]),.031*w,PEARL,hue)
		_:
			for i in 2:
				arc(r*(1.-i*.13),-.02+.09*u,PI*i+slope*1.71,2.52,.022*w,hue,.082)
	for i in 6:
		var a:=TAU*i/6.+.38
		var s:=1. if i%2==0 else .60
		var center:=Vector3(cos(a)*r,.47*u+.09*s,sin(a)*r)
		star(center,view,.084*s*w,hue,a*.23)
	finish()
