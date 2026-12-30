extends "res://grove/puffs.gd"
const Land=preload("res://grove/relief.gd")
func build(root):
	var rng=RandomNumberGenerator.new()
	rng.seed = 208
	var center=Vector3(Land.DROP,Land.LEVEL,Land.LIP+.80)
	for j in 2:
		for i in 17:
			var t = i/16.
			var r = rng.randf_range(.078,.186)*(.78+.46*sin(PI*t))
			var p = Vector3((t-.5)*2.14,-.024+r*.42,.10+j*.24+.09*sin(t*PI)+.06*sin(t*17.))
			var col = Color("e9ffff") if j else Color("b4faff")
			lobe(center+p,r*Vector3(1.1,rng.randf_range(.74,1.64),1.),col,0.,.062,14,Vector2(i+j,0))
	for i in 29:
		var p = Vector3(rng.randf_range(-1.05,1.05),-.109,rng.randf_range(.02,.31))
		var tag = Vector2(rng.randf_range(.0,5.),rng.randf_range(.34,.85))
		lobe(center+p,Vector3.ONE*rng.randf_range(.013,.046),Color("f7ffff"),.0,.0,10,tag)
	surface(root,"Foam",material(preload("res://grove/foam.gdshader")),center)
