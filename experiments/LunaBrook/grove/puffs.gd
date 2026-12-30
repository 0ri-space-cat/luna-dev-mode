extends "res://grove/mesh.gd"

# Curved cross-sections, slightly asymmetric lobes. Join neighboring lobes
# in one draw call, keeping each named plant or foam group movable.
func lobe(center:Vector3,r:Vector3,col:Color,lean:=0.,lobes:=0.,n:=18,tag:=Vector2.ZERO,rot:=Basis.IDENTITY):
	grid_start()
	var m = maxi(6,n/2)
	for j in m+1:
		var lat = PI*(j/float(m)-.5)
		var y = sin(lat)
		for i in n:
			var a = TAU*i/n
			var wave = 1.+lobes*(.67*sin(a*3.+y*1.8)+.33*cos(a*5.-y))
			var d = cos(lat)*wave
			var p = Vector3(d*cos(a)+y*lean,y,d*sin(a))*r
			point(center+rot*p,col,tag)
		stitch(n,true)
