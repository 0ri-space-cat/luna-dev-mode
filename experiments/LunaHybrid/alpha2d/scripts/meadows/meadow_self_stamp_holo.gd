extends Node2D
## An unshaded holographic orbit tracks Luna's painted silhouette (not the
## much smaller physics body). No character texture or pigment is altered.
var radius:=32.0
var orbit_height:=12.0
var phase:=0.0
var life:=1.0
var badge_offset:=Vector2.ZERO

func _ready() -> void:
	z_index=12
	var unlit:=CanvasItemMaterial.new()
	unlit.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material=unlit

func present(body: Node,art: Sprite2D,bounds: Rect2,remaining: float,dt: float) -> void:
	phase=fposmod(phase+dt,30.0)
	life=smoothstep(0.0,3.0,remaining)
	visible=not body.stowed and body.get_parameter("alive") and is_instance_valid(art) and art.is_visible_in_tree() and bounds.has_area()
	if not visible:return
	# Transform the alpha-cropped active cel into the actual body-local frame.
	# Its painted height is ~228 world px; body_height is collision only.
	var top_left: Vector2=body.to_local(art.to_global(bounds.position))
	var bottom_right: Vector2=body.to_local(art.to_global(bounds.end))
	var painted:=Rect2(top_left,bottom_right-top_left).abs()
	position=painted.position+painted.size*Vector2(.5,.71)
	radius=clampf(painted.size.x*.53,22.0,220.0)
	orbit_height=clampf(painted.size.y*.060,9.0,42.0)
	badge_offset=position+Vector2(radius+13.0,-orbit_height-9.0)
	queue_redraw()

func _draw() -> void:
	var ink:=Color(.50,.96,1.0,.95*life)
	var pale:=Color(.90,.99,1.0,.84*life)
	var halo:=Color(.25,.78,1.0,.25*life)
	# Front/back are different opacities, not a thick white outline.
	# Thin, rotating segments leave most of the cel unobstructed.
	for i in 3:
		var start:=phase*.85+float(i)*TAU/3.0
		var points:=PackedVector2Array()
		for j in 35:
			var a:=start+float(j)/34.0*1.52
			points.append(Vector2(cos(a)*radius,sin(a)*orbit_height))
		var front:=sin(start+.76)>0.0
		draw_polyline(points,halo,4.0,true)
		var tone:=ink if front else Color(.60,.93,1.0,.47*life)
		draw_polyline(points,tone,1.9,true)
		var marker:=points[0]
		draw_circle(marker,2.4,pale,true,-1.0,true)
		var tip:=points[-1]
		draw_circle(tip,1.6,pale,true,-1.0,true)
