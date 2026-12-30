extends "res://grove/puffs.gd"
const Land=preload("res://grove/relief.gd")
func build(root):
	var center=Vector3(Land.DROP,Land.LEVEL,Land.LIP+.80)
	# Two rolling crests. The swept section turns from the face of the
	# waterfall over its white rim into the flat of the pool.
	for layer in 2:
		grid_start()
		for i in 145:
			var u=i/144.
			var x=(u-.5)*(2.38+.32*layer)
			var falloff=pow(maxf(.0,sin(u*PI)),.44)
			var arc=sin((17.+layer*7.)*u+layer*2.35+1.12*cos(9.*u)+.37*sin(17.*u))
			var peak=pow(absf(arc),.56)
			var swell=sin(u*8.1+layer)
			var h=(.19+.127*peak+.096*swell*swell+.033*sin(39.*u))*falloff*(1.-layer*.57)
			var z=.019+layer*.291+.066*sin(13.*u)+.062*cos(25.*u)
			for k in 13:
				var t=k/12.
				var a=t*PI
				var pos=center+Vector3(x+.06*h*cos(26.*u),h*(.98*sin(a)+.11*sin(2.*a))-.045,z+t*falloff*(.62-.14*layer))
				point(pos,Color.WHITE,Vector2(u,t))
			stitch(13)
	var rng=RandomNumberGenerator.new()
	rng.seed = 208
	for i in 15:
		var p = Vector3(rng.randf_range(-1.19,1.19),-.105,rng.randf_range(.02,.31))
		var tag=Vector2(2.+rng.randf_range(.0,5.),rng.randf_range(.32,.73))
		lobe(center+p,Vector3.ONE*rng.randf_range(.012,.036),Color.WHITE,.0,.0,10,tag)
	surface(root,"Foam",material(preload("res://grove/foam.gdshader")),center)
