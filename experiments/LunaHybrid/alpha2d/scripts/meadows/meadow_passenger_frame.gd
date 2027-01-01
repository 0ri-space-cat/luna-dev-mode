extends Node2D
## Presentation of the loading screen's physical boundary. The actor is
## always the real Luna body beneath this UI outline; no duplicate sprite.
var bounds:=Rect2()
var progress:=0.0
const INK:=Color("#efbaff")
const HALO:=Color(.67,.42,1.,.18)

func present(frame:Rect2,crack:float)->void:
	bounds=frame
	progress=clampf(crack,0.,1.)
	show()
	queue_redraw()

func _at(uv:Vector2)->Vector2:return bounds.position+uv*bounds.size

func _draw()->void:
	if not bounds.has_area():return
	var fade:=1.0-smoothstep(.57,1.0,progress)
	if fade>0.:
		draw_rect(bounds,Color(HALO,HALO.a*fade),false,11.,true)
		draw_rect(bounds,Color(INK,fade),false,2.4,true)
	if progress<=0.0:return
	# Cracks are an interface effect only; only the real outward crossing
	# can progress them. The painted buffer backdrop belongs to level art.
	var lines:Array[PackedVector2Array]=[
		PackedVector2Array([_at(Vector2(0.,.28)),_at(Vector2(.24,.38)),_at(Vector2(.46,.22)),_at(Vector2(.62,.54)),_at(Vector2(.85,.42)),_at(Vector2(1.,.7))]),
		PackedVector2Array([_at(Vector2(.46,.22)),_at(Vector2(.55,.12)),_at(Vector2(.53,0.))]),
		PackedVector2Array([_at(Vector2(.62,.54)),_at(Vector2(.71,.81)),_at(Vector2(.66,1.))])]
	for i in mini(lines.size(),1+floori(progress*4.)):
		draw_polyline(lines[i],Color(INK,fade),2.,true)
