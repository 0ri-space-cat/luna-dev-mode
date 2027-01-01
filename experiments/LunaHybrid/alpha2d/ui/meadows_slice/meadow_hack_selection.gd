extends Control
## Depth projection and timings from selection_v42_reference.py, normalized
## around the live target instead of the offline tree coordinates.
const CURSOR = preload("res://alpha2d/assets/meadows_slice/ui/hack/cursor-v42.png")
const PIXEL = preload("res://alpha2d/assets/meadows_slice/ui/font/Pixel.ttf")
const SILHOUETTE = preload("res://alpha2d/assets/meadows_slice/fx/hack_selection_target.gdshader")
const EDGES := [[0,1],[1,2],[2,3],[3,0],[4,5],[5,6],[6,7],[7,4],[0,4],[1,5],[2,6],[3,7]]
const GROW := 0.16
const CURSOR_IN := 0.14
const CURSOR_HOLD := 0.24
const CURSOR_OUT := 0.15
const PANEL_AFTER := 0.22
var elapsed := 0.0
var bounds := Rect2()
var source: Sprite2D
var hud_source: TextureRect
var hud_face := TextureRect.new()
var ghost := Sprite2D.new()
var rear := Node2D.new()
var front := Node2D.new()
var pointer := Sprite2D.new()
var target_material := ShaderMaterial.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rear)
	add_child(ghost)
	hud_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hud_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_face.material = target_material
	hud_face.hide()
	add_child(hud_face)
	add_child(front)
	add_child(pointer)
	rear.draw.connect(_rear)
	front.draw.connect(_front)
	target_material.shader = SILHOUETTE
	ghost.material = target_material
	pointer.texture = CURSOR
	pointer.centered = false
	pointer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hide()

func start(rect: Rect2, sprite: Sprite2D = null, art: TextureRect = null) -> void:
	stop()
	hud_source = art
	source = sprite
	bounds = rect
	_sync_sprite()
	elapsed = 0.0
	pointer.show()
	show()
	step(0.0)

func stop() -> void:
	if is_instance_valid(source):
		source.show()
	hud_face.hide()
	hud_source = null
	source = null
	ghost.hide()
	pointer.hide()
	hide()

func relocate(rect: Rect2) -> void:
	bounds = rect
	_sync_sprite()

func _sync_sprite() -> void:
	if is_instance_valid(hud_source):
		hud_face.texture = hud_source.texture
		hud_face.position = bounds.position
		hud_face.size = bounds.size
		target_material.set_shader_parameter("sprite_tint",Color.WHITE)
		target_material.set_shader_parameter("size_in_pixels",bounds.size)
		hud_face.show()
		return
	if not is_instance_valid(source) or source.texture == null:
		return
	ghost.texture = source.texture
	ghost.centered = source.centered
	ghost.offset = source.offset
	ghost.flip_h = source.flip_h
	ghost.flip_v = source.flip_v
	ghost.hframes = source.hframes
	ghost.vframes = source.vframes
	ghost.frame = source.frame
	ghost.region_enabled = source.region_enabled
	ghost.region_rect = source.region_rect
	ghost.transform = source.get_global_transform_with_canvas()
	target_material.set_shader_parameter("sprite_tint",source.modulate)
	target_material.set_shader_parameter("size_in_pixels",Vector2(maxf(bounds.size.x,1.0),maxf(bounds.size.y,1.0)))
	source.hide()
	ghost.show()

func step(delta: float) -> void:
	if not visible: return
	elapsed += delta
	var t := elapsed-CURSOR_IN
	var vertices := points(t)
	target_material.set_shader_parameter("time_in_selection",maxf(t,0.0))
	target_material.set_shader_parameter("progress",smoothstep(0.0,0.32,t))
	pointer.position = vertices[0].lerp(vertices[6],smoothstep(0.0,GROW,t))
	var k := smoothstep(0.0,CURSOR_IN,elapsed) if t < 0.0 else 1.0-smoothstep(CURSOR_HOLD,CURSOR_HOLD+CURSOR_OUT,t)
	pointer.scale = Vector2.ONE * 0.5 * maxf(k,.001)
	pointer.visible = k > .001
	rear.queue_redraw()
	front.queue_redraw()

func panel_opacity() -> float:
	return smoothstep(CURSOR_IN+PANEL_AFTER,CURSOR_IN+PANEL_AFTER+.085,elapsed)

func points(t: float) -> PackedVector2Array:
	var rect := bounds.grow_individual(11.0,10.0,11.0,8.0)
	var a := rect.position
	var b := rect.end
	var d := Vector2(clampf(rect.size.x*.13,8.0,32.0),clampf(rect.size.y*.13,9.0,38.0))
	if is_instance_valid(hud_source):
		# Near the screen edge, keep the rear edge and the full front face in view.
		var margin := Vector2.ONE * 4.0
		a = bounds.position.max(margin)
		b = (bounds.end + margin).min(get_viewport_rect().size - margin)
		d.x = minf(d.x, a.x - margin.x)
		d.y = minf(d.y, bounds.size.y * .07)
	var final := PackedVector2Array([a-d,Vector2(b.x-d.x,a.y-d.y),Vector2(b.x-d.x,b.y-d.y),Vector2(a.x-d.x,b.y-d.y),a,Vector2(b.x,a.y),b,Vector2(a.x,b.y)])
	var seed := final[0]
	var q := smoothstep(0.0,GROW,t)
	for i in final.size():
		final[i] = seed.lerp(final[i],q)
	return final

func _face(layer: Node2D, p: PackedVector2Array, a: int,b: int,c: int,d: int,hue: Color) -> void:
	layer.draw_colored_polygon(PackedVector2Array([p[a],p[b],p[c],p[d]]),hue)

func _rear() -> void:
	var t := elapsed-CURSOR_IN
	if t <= 0.0: return
	var p := points(t)
	_face(rear,p,0,1,2,3,Color(112.0/255,229.0/255,253.0/255,27.0/255))
	_face(rear,p,3,2,6,7,Color(106.0/255,223.0/255,248.0/255,55.0/255))
	_face(rear,p,0,1,5,4,Color(194.0/255,253.0/255,1,36.0/255))
	_face(rear,p,0,4,7,3,Color(128.0/255,236.0/255,1,32.0/255))
	for i in range(1,4):
		var q := i*.25
		rear.draw_line(p[3].lerp(p[2],q),p[7].lerp(p[6],q),Color("#8edeff66"),.8,true)
	for i in range(1,3):
		var q := i/3.0
		rear.draw_line(p[3].lerp(p[7],q),p[2].lerp(p[6],q),Color("#8edeff51"),.8,true)
	_bits(rear,p,Vector4i(0,1,2,3),t,8,24.0,82.0,.62)
	_bits(rear,p,Vector4i(0,4,7,3),t+.18,2,24.0,97.0,.35)
	for i in range(4):
		_edge(rear,p[EDGES[i][0]],p[EDGES[i][1]],false)

func _front() -> void:
	var t := elapsed-CURSOR_IN
	if t <= 0.0: return
	var p := points(t)
	_face(front,p,4,5,6,7,Color(164.0/255,243.0/255,1,10.0/255))
	_face(front,p,1,5,6,2,Color(129.0/255,233.0/255,1,34.0/255))
	_bits(front,p,Vector4i(4,5,6,7),t+.27,4,36.0,101.0,.23)
	for i in range(4,12):
		_edge(front,p[EDGES[i][0]],p[EDGES[i][1]],true)

func _edge(layer: Node2D, a: Vector2,b: Vector2, near: bool) -> void:
	var key := Color("#48ecff")
	for j in range(3,-1,-1):
		key.a = (.035 + (3-j)*.025) * (1.0 if near else .65)
		layer.draw_line(a,b,key,6.0+float(j)*3.0,true)
	layer.draw_line(a,b,Color("#48b6dbd0"),2.6,true)
	layer.draw_line(a,b,Color("#dbffffff" if near else "#b2f0ffda"),1.55,true)
	layer.draw_rect(Rect2(a-Vector2.ONE*1.35,Vector2.ONE*2.7),Color("#c6f7ff"))

func _bits(layer: Node2D, p: PackedVector2Array,q: Vector4i,t: float,cols: int,step_y: float,speed: float,opacity: float) -> void:
	var h := p[q.w].y-p[q.x].y
	var w := p[q.y].x-p[q.x].x
	if h < 17.0 or w < 13.0: return
	var n := mini(cols, floori(w/11.0))
	for j in range(n):
		var x := float(j+1)/float(n+1)
		var upper := p[q.x].lerp(p[q.y],x)
		var lower := p[q.w].lerp(p[q.z],x)
		var travel := t*speed*(.85+.08*(j%3))+31*j+7*(j*j%3)
		var offset := fposmod(travel,step_y)
		for index in range(-1,int(h/step_y)+1):
			var dist := float(index)*step_y+offset
			if dist < 8.0 or dist > h-8.0: continue
			var value := "1" if posmod(j*7+index*3+int(travel/step_y),5)>=2 else "0"
			var c := Color(0.81,.98,1.0,opacity*(.57+.14*posmod(index+j*3,4)))
			var pt := upper.lerp(lower,dist/h)
			layer.draw_string(PIXEL,pt+Vector2(-3,4),value,HORIZONTAL_ALIGNMENT_LEFT,-1,8,c)
