extends Node2D
## Transient presentation only: a contact ripple and the copied silhouette
## materializing on the bank. No duplicated collision, item, light or state.
const Geometry = preload("res://alpha2d/scripts/meadows/meadow_lake_geometry.gd")
const MATERIALIZE = preload("res://alpha2d/assets/meadows_slice/fx/lake_copy_materialize.gdshader")
const DURATION := .83
var elapsed := 0.0
var source_point := Vector2.ZERO
var destination := Vector2.ZERO
var target: Sprite2D
var silhouette: Sprite2D
var success := false

func begin(contact: Vector2, birth: Vector2, art: Sprite2D) -> void:
	global_position=contact
	source_point=contact
	destination=birth
	target=art
	success=birth.is_finite()
	z_index=2
	if success and is_instance_valid(target) and target.texture!=null:
		silhouette=Sprite2D.new()
		var material:=ShaderMaterial.new()
		material.shader=MATERIALIZE
		silhouette.material=material
		silhouette.z_index=1
		add_child(silhouette)
		_sync_silhouette()
		material.set_shader_parameter("progress",0.0)

func _process(dt: float) -> void:
	elapsed+=maxf(0.0,dt)
	if elapsed>=DURATION:
		queue_free()
		return
	if is_instance_valid(silhouette):
		if is_instance_valid(target) and target.is_visible_in_tree() and target.texture!=null:
			_sync_silhouette()
			silhouette.material.set_shader_parameter("progress",clampf(elapsed/.55,0.0,1.0))
		else:
			silhouette.hide()
	queue_redraw()

func _sync_silhouette() -> void:
	silhouette.texture=target.texture
	silhouette.hframes=target.hframes
	silhouette.vframes=target.vframes
	silhouette.frame=target.frame
	silhouette.region_enabled=target.region_enabled
	silhouette.region_rect=target.region_rect
	silhouette.centered=target.centered
	silhouette.offset=target.offset
	silhouette.flip_h=target.flip_h
	silhouette.flip_v=target.flip_v
	silhouette.texture_filter=target.texture_filter
	silhouette.global_transform=target.global_transform
	silhouette.visible=target.is_visible_in_tree()

func _draw() -> void:
	for i in 2:
		var t := (elapsed-float(i)*.12)/.65
		if t<=0.0 or t>=1.0:continue
		var r:=lerpf(9.0,67.0,1.0-pow(1.0-t,1.65))
		var a:=sin(t*PI)*(.50 if i==0 else .30)
		var points := PackedVector2Array()
		for j in range(97):
			var angle:=TAU*float(j)/96.0
			var p:=Vector2(cos(angle)*r,sin(angle)*r*.35)
			var world:=source_point+p
			# Water-only arc: the same shoreline as the physics, no floating ring on dry ground.
			if world.y<=Geometry.shore_y(world.x)+2.0 and Geometry.ART.has_point(world):
				points.append(p)
			elif points.size()>1:
				_draw_ripple(points,a)
				points.clear()
		if points.size()>1:_draw_ripple(points,a)
	if not success: return
	# The real copy's palette remains untouched. Just a few pale flecks settle at its feet.
	var t:=elapsed/.70
	if t>=1.0:return
	var alpha:=sin(t*PI)*.58
	var p:=destination-source_point
	for i in 6:
		var phase:=TAU*float(i)/6.0+.45
		var offset:=Vector2(cos(phase)*lerpf(12.0,34.0,t),sin(phase)*lerpf(4.0,11.0,t)-sin(t*PI)*19.0)
		var c:=Color(.50,.90,1.0,alpha)
		draw_circle(p+offset,1.4+(i%2)*.6,c,true,-1,true)

func _draw_ripple(points: PackedVector2Array, alpha: float) -> void:
	draw_polyline(points,Color(.16,.72,1.0,alpha*.24),5.0,true)
	draw_polyline(points,Color(.60,.95,1.0,alpha),1.6,true)
