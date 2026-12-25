extends Node2D
## A temporary stamp's holographic seal floats around the actual body.
## The authored character palette and sprite remain untouched.
var radius:=32.0
var phase:=0.0
var life:=1.0
var _height:=36.0

func _ready() -> void:
	z_index=8

func present(body: Node,remaining: float,dt: float) -> void:
	phase=fposmod(phase+dt,30.0)
	life=smoothstep(0.0,3.0,remaining)
	radius=clampf(body.foot_radius()*1.25,24.0,128.0)
	_height=maxf(body.body_height()*.28,12.0)
	position=Vector2(0,-body.motion.elevation-_height)
	visible=not body.stowed and body.get_parameter("alive")
	queue_redraw()

func _draw() -> void:
	var ink:=Color(.50,.94,1.0,.62*life)
	var pale:=Color(.85,.96,1.0,.36*life)
	draw_set_transform(Vector2.ZERO,0,Vector2(1.0,.34))
	for i in 3:
		var start:=phase*.85+float(i)*TAU/3.0
		draw_arc(Vector2.ZERO,radius,start,start+1.24,32,ink,2.1,true)
		draw_arc(Vector2.ZERO,radius+4.0,start+.14,start+.72,20,pale,1.0,true)
	draw_set_transform(Vector2.ZERO)
	for i in 4:
		var angle:=phase*.64+float(i)*TAU/4.0
		var point:=Vector2(cos(angle)*radius,sin(angle)*radius*.34)
		draw_circle(point,1.7,pale,true,-1.0,true)
