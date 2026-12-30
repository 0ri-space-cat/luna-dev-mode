extends "res://grove/mesh.gd"
# Small distant silhouette visible between the hills, as in meadow.webp.
func tower(base:Vector3,h:float,r:float,hue:Color):
	grid_start()
	for row0 in [[0.,1.,.04],[.58,1.,.03],[.61,1.08,.14],[.64,1.08,.0],[.65,1.34,.0],[1.,.028,.45]]:
		for i in 8:
			var a = TAU*i/8.
			var p = base+Vector3(cos(a)*r*row0[1],h*row0[0],sin(a)*r*row0[1])
			var col=hue if row0[0]<.65 else Color("8c58de")
			point(p,col.lightened(row0[2]).darkened(.18*(.5+.5*cos(a))))
		stitch(8,true)
	for j in 2:
		var b=base+Vector3(.0,h*(.22+.24*j),r*1.03)
		var x=Vector3.RIGHT*r*.19
		var y=Vector3.UP*.084*h
		var start=v.size()
		for q in [b-x-y,b+x-y,b+x+y,b-x+y]:
			point(q,Color("ffe7a4"))
		quad(start,start+1,start+2,start+3)
func build(parent):
	var base=Vector3(2.28,-.639,-10.65)
	grid_start()
	for j in 5:
		for i in 11:
			var a=TAU*i/11.
			var r = [.017,.249,.457,.49,.0][j]*(1.+.094*sin(3.*a))
			var h = [-.52,-.274,-.091,.0,.0][j]
			var col = Color(["8153af","9861d1","bb72e9","81ca98","c6e779"][j])
			point(base+Vector3(r*cos(a),h,r*sin(a)),col.darkened(.17*sin(a*4.)+.06))
		stitch(11,true)
	tower(base+Vector3(.02,0,-.074),.583,.099,Color("ffbaff"))
	tower(base+Vector3(-.175,.0,.03),.405,.076,Color("e89aff"))
	tower(base+Vector3(.197,.0,.017),.343,.068,Color("edaaff"))
	tower(base+Vector3(.027,.0,.097),.302,.086,Color("c27ff0"))
	for j in 2:
		grid_start()
		for i in 96:
			var a = TAU*i/96.
			var axis = Vector3(.662*cos(a),.011+.083*cos(a),.423*sin(a))
			for sign0 in [-1,1]:
				var w = (.035 if j==0 else .014)*sign0
				point(base+axis+Vector3.UP*w+Vector3.BACK*j*.002,Color("53ebff") if not j else Color("efffff"))
			stitch(2)
	surface(parent,"Islet",material(preload("res://grove/paint.gdshader")),base)
