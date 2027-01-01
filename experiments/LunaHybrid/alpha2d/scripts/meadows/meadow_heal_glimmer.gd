extends Node2D
## Short potion cue; never changes life, equipment or the body palette.
const DURATION := .65
var elapsed := 0.0

func _ready() -> void:
	z_index = 7

func _process(dt: float) -> void:
	elapsed += dt
	if elapsed >= DURATION:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	var t := elapsed/DURATION
	var mint := Color("#89e4da")
	var blue := Color("#a5c9ff")
	for i: int in 8:
		var wait := float(i%4)*.085
		var k := clampf((t-wait)/(1.0-wait),0,1)
		var side := 1.0 if i%2 == 0 else -1.0
		var p := Vector2(side*(29+(i%4)*6+10*k),-15-k*(63+(i%3)*16))
		var r := (1.45+float(i%3)*.65)*sin(k*PI)
		if r < .05: continue # Subpixel degenerate diamonds have no visible contribution.
		var c := mint if i%2 == 0 else blue
		c.a = .88*sin(k*PI)
		draw_circle(p,r*2.35,Color(c.r,c.g,c.b,c.a*.22),true,-1,true)
		draw_colored_polygon(PackedVector2Array([p+Vector2(0,-r*1.6),p+Vector2(r,0),
			p+Vector2(0,r*1.6),p+Vector2(-r,0)]),c)
