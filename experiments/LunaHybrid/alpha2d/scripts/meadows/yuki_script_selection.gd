extends Node2D
## Script editor selection 05: code brackets and circuit traces in two
## dimensions. No dark drop-shadow, no filled face and no sprite mutation.
const HOT:=Color("#ed69b8")
const PEARL:=Color("#dfb2ec")
const WHITE:=Color("#f7d9f4")
const CYAN:=Color("#83e0f1")
const TRACE:=Color("#c192e3")
var active_id:=""
var bounds:=Rect2()
var phase:=0.0
var opacity:=0.0
var age:=0.0
var _bloom:=Node2D.new()
func _ready() -> void:
	show_behind_parent=true
	var unlit:=CanvasItemMaterial.new()
	unlit.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material=unlit
	# Additive radiance brightens the grass instead of blending complementary
	# pink and green into a brown/black-looking halo.
	var additive:=CanvasItemMaterial.new()
	additive.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
	additive.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	_bloom.material=additive
	_bloom.show_behind_parent=true
	add_child(_bloom)
	_bloom.draw.connect(_draw_bloom)
	hide()
func aim(id:String,rect:Rect2,_art:Sprite2D=null) -> void:
	if id.is_empty() or not rect.has_area():
		cancel()
		return
	if active_id!=id:
		age=0.0
		opacity=0.0
	active_id=id
	bounds=rect
	show()
func cancel() -> void:
	active_id=""
	opacity=0.0
	age=0.0
	hide()
func step(delta:float) -> void:
	if not visible:return
	phase=fposmod(phase+delta,100.0)
	age+=delta
	opacity=move_toward(opacity,1.0,delta*8.0)
	queue_redraw()
	_bloom.queue_redraw()
func _geometry()->Array[Dictionary]:
	var p:=bounds.grow(10.0)
	var c:=p.get_center()
	var open:=lerpf(.72,1.0,smoothstep(0.0,.18,age))
	p=Rect2(c-p.size*open*.5,p.size*open)
	var lip:=clampf(p.size.x*.16,12.0,23.0)
	var top:=p.position.y
	var bottom:=p.end.y
	var paths:Array[Dictionary]=[]
	for direction:float in [-1.0,1.0]:
		var x:=p.position.x if direction<0.0 else p.end.x
		var inside:float=-direction
		paths.append({"p":PackedVector2Array([Vector2(x+inside*lip,top),Vector2(x,top),Vector2(x,bottom),Vector2(x+inside*lip,bottom)]),"c":HOT,"w":3.2})
		for y:float in [lerpf(top,bottom,.25),lerpf(top,bottom,.75)]:
			var rise:= -5.0 if y<c.y else 5.0
			var start:=Vector2(x,y)
			var end:=Vector2(x+direction*13.0,y+rise)
			paths.append({"p":PackedVector2Array([start,Vector2(x+direction*7.0,y),end]),"c":TRACE,"w":1.5,"dot":end})
	for direction:float in [-1.0,1.0]:
		var y:=top if direction<0.0 else bottom
		var inset:float=-direction*4.0
		var x1:=p.position.x+lip+4.0
		var x2:=p.end.x-lip-4.0
		var center_width:=clampf(p.size.x*.15,9.0,15.0)
		if x2-x1>center_width*2.0+8.0:
			paths.append({"p":PackedVector2Array([Vector2(x1,y),Vector2(c.x-center_width-5,y),Vector2(c.x-center_width,y+inset),Vector2(c.x+center_width,y+inset),Vector2(c.x+center_width+5,y),Vector2(x2,y)]),"c":PEARL,"w":1.45})
			paths.append({"p":PackedVector2Array([Vector2(c.x-center_width*.72,y+inset),Vector2(c.x+center_width*.72,y+inset)]),"c":CYAN,"w":2.1})
	return paths
func _draw_bloom() -> void:
	if active_id.is_empty() or not bounds.has_area():return
	var pulse:=.71+.29*(.5+.5*sin(phase*4.0))
	for item in _geometry():
		var path:PackedVector2Array=item.p
		var tone:Color=item.c
		var weight:float=item.w
		var a:=opacity*pulse
		_bloom.draw_polyline(path,Color(tone,.014*a),weight+8.0,true)
		_bloom.draw_polyline(path,Color(tone,.033*a),weight+4.5,true)
		_bloom.draw_polyline(path,Color(tone,.070*a),weight+2.5,true)
		if item.has("dot"):_bloom.draw_circle(item.dot,6.0,Color(CYAN,.035*a),true,-1,true)
func _draw() -> void:
	if active_id.is_empty() or not bounds.has_area():return
	for item in _geometry():
		var path:PackedVector2Array=item.p
		var tone:Color=item.c
		var weight:float=item.w
		draw_polyline(path,Color(tone,.94*opacity),weight+.55,true)
		draw_polyline(path,Color(tone.lightened(.36),.76*opacity),maxf(.65,weight*.44),true)
		if item.has("dot"):
			draw_circle(item.dot,2.9,Color(CYAN,opacity),true,-1,true)
			draw_circle(item.dot,1.15,Color(PEARL,.85*opacity),true,-1,true)
