extends Control
## Stable readable dialogue, with three deliberately drawn edge cycles.
## The text and illustration never jitter with the outline. Quest scripts
## own words, precise emotion, and the outcome of an interaction.
signal ended(completed:bool)
const Portraits=preload("res://alpha2d/ui/meadows_slice/meadow_dialogue_portraits.gd")
const LETTERS_PER_SECOND:=46.
const EDGE_SECONDS:=.125
const MAX_LINE:=240
const MAX_LINES:=32
const PAPER:=Color("#fff5f9")
const FONT=preload("res://alpha2d/assets/meadows_slice/ui/font/Pixel.ttf")
var world:Node
var registered:Dictionary={}
var lines:Array[Dictionary]=[]
var line_index:=0
var _revealed:=0.
var _edge_age:=0.
var edge_frame:=0
var _panel:=Rect2()
var _face:=TextureRect.new()
var _speaker:=Label.new()
var _words:=Label.new()
var _back:=Color("#453257")
var _accent:=Color("#e6b9f4")
var _source:=""
var _last_size:=Vector2.ZERO

func setup(w:Node)->void:
	world=w
	process_mode=Node.PROCESS_MODE_ALWAYS
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index=24
	_face.name="DialoguePortrait"
	_face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_face.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_face.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(_face)
	_speaker.name="DialogueSpeaker"
	_speaker.add_theme_font_override("font",FONT)
	_speaker.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(_speaker)
	_words.name="DialogueWords"
	_words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_words.add_theme_color_override("font_color",PAPER)
	_words.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(_words)
	hide()

func active()->bool:return visible

static func valid_lines(raw:Variant)->bool:
	if not raw is Array or raw.is_empty() or raw.size()>MAX_LINES:return false
	for row:Variant in raw:
		if not row is Dictionary or not row.get("speaker") is String or not row.get("emotion") is String or not row.get("text") is String or row.text.strip_edges().is_empty() or row.text.length()>MAX_LINE:return false
		if not Portraits.has_expression(row.speaker,row.emotion):return false
	return true

# Register only actual authored scripts; no invented default banter.
func register_lines(id:String,raw:Array)->bool:
	if not id.is_valid_identifier() or not valid_lines(raw):return false
	registered[id]=raw.duplicate(true)
	return true

func _reachable(id:String)->bool:
	var b:Node=world.entities.get_entity(id)
	var a:Node=world.actor
	return is_instance_valid(b) and is_instance_valid(a) and b!=a and not b.stowed and b.is_visible_in_tree() and b.get_parameter("alive") and b.motion.grounded and a.motion.grounded and not a.is_attached() and not a.has_passenger() and a.location_id==b.location_id and absf(a.motion.elevation-b.motion.elevation)<8. and a.position.distance_to(b.position)<=112. and a._clear_step(b.position,a.motion.elevation,b)

func candidate(screen:Vector2)->String:
	if active() or world.hud.bag_open or world.hud.catalog_open or not world.observer.luna_eyes_open or not screen.is_finite() or not world.get_viewport_rect().has_point(screen) or not world.hud.hit(screen).is_empty():return ""
	var nearest:=""
	var distance:=INF
	for id:String in registered:
		if not _reachable(id):continue
		var b:Node=world.entities.get_entity(id)
		if not world._hack_pick_rect(b).has_point(screen):continue
		var d:float=b.position.distance_to(world.actor.position)
		if d<distance:
			distance=d
			nearest=id
	return nearest

func begin(id:String)->bool:
	if active() or world.hud.bag_open or world.hud.catalog_open or not registered.has(id) or not _reachable(id) or not world._profile_quiet() or not world._can_use_scene_controls() or not world.observer.luna_eyes_open:return false
	if not world.pause_world.begin(world.Pause.DIALOGUE,world.layer,world.actor):return false
	world.click_walk.cancel()
	world._end_magic_gesture(true)
	world._magic_shift=false
	_source=id
	lines.assign(registered[id].duplicate(true))
	line_index=0
	_edge_age=0.
	edge_frame=0
	show()
	_render_line()
	return true

func _render_line()->void:
	var line:Dictionary=lines[line_index]
	var speaker:String=line.speaker
	_face.texture=Portraits.expression(speaker,line.emotion)
	_speaker.text=Portraits.NAMES[speaker]
	var palette:Array=Portraits.COLORS[speaker]
	_back=Color(palette[0])
	_accent=Color(palette[1])
	_speaker.add_theme_color_override("font_color",_accent)
	_words.text=line.text
	_revealed=0.
	_words.visible_characters=0
	_layout()
	queue_redraw()

func _layout()->void:
	var viewport:=get_viewport_rect().size
	_last_size=viewport
	var width:=minf(940.,viewport.x-48.)
	# Large dialogue portraits are crisp at gameplay size; the shorter
	# 1024×640 layout still uses the same full illustrated masters.
	var h:=clampf(viewport.y*.258,166.,208.)
	var margin:=clampf(viewport.y*.055,26.,44.)
	_panel=Rect2(Vector2((viewport.x-width)*.5,viewport.y-h-margin),Vector2(width,h))
	var portrait_size:=minf(h-18.,width*.24)
	_face.position=_panel.position+Vector2(12.,8.)
	_face.size=Vector2.ONE*portrait_size
	var text_x:=_panel.position.x+portrait_size+28.
	var text_width:=_panel.end.x-text_x-26.
	_speaker.position=Vector2(text_x,_panel.position.y+15.)
	_speaker.size=Vector2(text_width,27.)
	_speaker.add_theme_font_size_override("font_size",18)
	_words.position=Vector2(text_x,_panel.position.y+48.)
	_words.size=Vector2(text_width,h-68.)
	_words.add_theme_font_size_override("font_size",19 if viewport.x>=900. else 16)

func complete_text()->bool:return active() and _words.visible_characters>=_words.text.length()

func advance()->void:
	if not active():return
	if not complete_text():
		_revealed=float(_words.text.length())
		_words.visible_characters=_words.text.length()
		queue_redraw()
		return
	if line_index+1>=lines.size():
		finish(true)
		return
	line_index+=1
	_render_line()

func finish(completed:=false)->void:
	if not active():return
	hide()
	lines.clear()
	_source=""
	if world.pause_world.mode==world.Pause.DIALOGUE:world.pause_world.finish()
	ended.emit(completed)

func route(event:InputEvent)->bool:
	if not active():return false
	if event is InputEventKey and event.pressed and not event.echo:
		var key:Key=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		if key==KEY_ESCAPE:finish()
		elif key in [KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:advance()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and _panel.has_point(event.position):advance()
	return true

func _process(dt:float)->void:
	if not active():return
	if world.pause_world.mode!=world.Pause.DIALOGUE:
		finish(false)
		return
	if _last_size!=get_viewport_rect().size:_layout()
	if not complete_text():
		_revealed=minf(float(_words.text.length()),_revealed+clampf(dt,0.,.1)*LETTERS_PER_SECOND)
		_words.visible_characters=floori(_revealed)
	_edge_age+=dt
	var frame:int=[0,1,2,1][posmod(floori(_edge_age/EDGE_SECONDS),4)]
	if frame!=edge_frame:
		edge_frame=frame
		queue_redraw()

# Authored uneven rounded contour. Only edge control points change at 8 fps;
# this is not random flicker, a moving panel, or an animated text surface.
func _contour(rect:Rect2,frame:int)->PackedVector2Array:
	var p:=rect.position
	var w:=rect.size.x
	var h:=rect.size.y
	var wave:float=[0.,1.4,-1.2][frame]
	var a:=[Vector2(16,2),Vector2(w*.30,1+wave),Vector2(w*.68,2-wave),Vector2(w-19,1),Vector2(w-4,9),Vector2(w-1,h*.34+wave),Vector2(w-2,h*.67-wave),Vector2(w-6,h-10),Vector2(w-20,h-2),Vector2(w*.68,h-1+wave),Vector2(w*.31,h-2-wave),Vector2(18,h-2),Vector2(5,h-10),Vector2(2,h*.66+wave),Vector2(1,h*.33-wave),Vector2(4,11)]
	var result:=PackedVector2Array()
	# Short curves with tangent control near corners prevent the long edges
	# from changing shape or overshooting the screen.
	for i in a.size():
		var here:Vector2=a[i]
		var next:Vector2=a[(i+1)%a.size()]
		var before:Vector2=a[posmod(i-1,a.size())]
		var after:Vector2=a[(i+2)%a.size()]
		var t0:Vector2=(next-before).limit_length(minf(here.distance_to(next),here.distance_to(before))*1.6)*.5
		var t1:Vector2=(after-here).limit_length(minf(here.distance_to(next),next.distance_to(after))*1.6)*.5
		for j in 8:
			var t:=float(j)/8.
			var t2:=t*t
			var t3:=t2*t
			result.append(p+here*(2*t3-3*t2+1)+t0*(t3-2*t2+t)+next*(-2*t3+3*t2)+t1*(t3-t2))
	return result

func _draw()->void:
	if not active() or _panel.size.x<=0.:return
	var contour:=_contour(_panel,edge_frame)
	draw_colored_polygon(_contour(Rect2(_panel.position+Vector2(0,5),_panel.size),edge_frame),Color("#211b2e66"))
	draw_colored_polygon(contour,_back)
	contour.append(contour[0])
	draw_polyline(contour,_accent,2.4,true)
	if complete_text():
		var c:=_panel.end-Vector2(25.,20.)
		draw_polyline(PackedVector2Array([c+Vector2(-6,-3),c+Vector2(0,3),c+Vector2(6,-3)]),_accent,2.4,true)
