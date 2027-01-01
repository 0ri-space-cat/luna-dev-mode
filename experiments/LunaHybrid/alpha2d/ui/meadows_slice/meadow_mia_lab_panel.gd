extends CenterContainer
## Exact approved Quiet Shelf (pastel and glass), with the real brewing contract.
signal recipe_changed(elements: Array[String])
signal brew_requested(elements: Array[String])
signal dismissed

const Art = preload("res://alpha2d/ui/meadows_slice/meadow_lab_quiet_art.gd")
const FONT = preload("res://alpha2d/assets/meadows_slice/ui/font/Pixel.ttf")
const INK := Color("#244966")
const BASE := Color("#edf6fc")
const EDGE := Color("#9bbdd5")
const LINE := Color("#bad7eb")
const ACCENT := Color("#719ec0")
const TILE := Color("#e4f1fb")
const SELECTED := Color("#d2e8fa")
const HOVER := Color("#f3faff")
const CIRCLE := Color("#e9f4fc")

var _picks: Array[String] = []
var _seats: Array[String] = ["","",""]
var _elements := {}
var _choices: Control
var _altar: Altar
var _result: Label
var _note: Label
var _brew: Button
var _mixing := false
var _can_brew := false
var _chamber: FlaskLight
var _slots: Array[RuneButton] = []
var _runes: Array[RuneButton] = []

func _draw()->void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#16365650"))

class RuneButton extends Button:
	var owner_panel: Control
	var seat := -1
	var rune_id := ""
	var entry := {}
	var hover := false
	var lit := false

	func _ready() -> void:
		flat = true
		texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		mouse_entered.connect(func(): hover = true; queue_redraw())
		mouse_exited.connect(func(): hover = false; queue_redraw())
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _draw() -> void:
		var style:Dictionary=Art.STYLES.get(rune_id.to_lower(),{})
		var c:=size*.5 if seat>=0 or size.x<80 else Vector2(31.5 if rune_id=="Odio" else 19.,size.y*.5)
		if seat>=0:
			var r:=size.x*.5-1.0
			var cup:Array=style.get("cup",[])
			var fill:=Color(cup[0]) if not cup.is_empty() else CIRCLE
			var edge:=Color(cup[1]) if not cup.is_empty() else ACCENT
			var glimmer:=Color(cup[3]) if not cup.is_empty() else LINE
			if hover:fill=fill.lerp(Color.WHITE,.08)
			draw_circle(c,r,fill,true,-1,true)
			draw_arc(c,r-1,0.,TAU,96,edge,2.,true)
			draw_arc(c,r-5,0.,TAU,96,glimmer,1.,true)
			if rune_id.is_empty():
				for i in 16:
					var a:float=TAU*i/16.
					draw_arc(c,9.,a,a+.09,4,ACCENT,1.,true)
				draw_line(c-Vector2(6.5,0),c+Vector2(6.5,0),ACCENT,1.35,true)
				draw_line(c-Vector2(0,6.5),c+Vector2(0,6.5),ACCENT,1.35,true)
				return
		elif size.x>=80 and (hover or lit):
			var bg:=StyleBoxFlat.new()
			bg.bg_color=SELECTED
			bg.border_color=LINE
			bg.set_border_width_all(1)
			bg.set_corner_radius_all(10)
			draw_style_box(bg,Rect2(Vector2.ZERO,size))
		if rune_id.is_empty() or style.is_empty():return
		var n:=63.0 if seat>=0 else (26.0 if size.x>=80 else minf(50.,size.x))
		var at:=Rect2(c-Vector2.ONE*n*.5,Vector2.ONE*n)
		draw_texture_rect_region(Art.RUNES,at,Art.rune_rect(rune_id,seat>=0))

	func _get_drag_data(_where: Vector2) -> Variant:
		if rune_id.is_empty() or owner_panel._mixing:return null
		var preview:=RuneButton.new()
		preview.custom_minimum_size=Vector2(59,59)
		preview.size=Vector2(59,59)
		preview.rune_id=rune_id
		preview.entry=entry
		preview.position=Vector2(-29,-29)
		var cursor:=Control.new()
		cursor.add_child(preview)
		set_drag_preview(cursor)
		return {"lab_rune":rune_id,"seat":seat,"owner":owner_panel}

	func _can_drop_data(_where: Vector2,data: Variant) -> bool:
		return seat>=0 and not owner_panel._mixing and data is Dictionary \
			and data.get("owner")==owner_panel and owner_panel._elements.has(data.get("lab_rune",""))

	func _drop_data(_where: Vector2,data: Variant) -> void:
		owner_panel._place(data["lab_rune"],seat)

class Altar extends Control:
	const ANCHORS := [Vector2(435,149),Vector2(345.5,304.018547),Vector2(524.5,304.018547)]
	var charge := 0.0
	var brew := -1.0
	func _draw()->void:
		draw_texture_rect(Art.ALTAR,Rect2(Vector2.ZERO,size),false)

class FlaskLight extends Control:
	const FLUID = preload("res://alpha2d/assets/meadows_slice/ui/tools/lab_quiet_shelf/fluid.gdshader")
	const LEVELS := [191.0,143.0,95.0,47.0]
	var progress := -1.0
	var count := 0
	var surface_y := 191.0
	var wave_amp:=0.0
	var phase:=0.0
	var dye:=Color("#e9add1")
	var _material:ShaderMaterial
	var _motion:Tween

	func _ready()->void:
		_material=ShaderMaterial.new()
		_material.shader=FLUID
		var body:=_glass(Art.BODY)
		body.material=_material
		add_child(body)
		add_child(_glass(Art.FRONT))
		_paint()

	func _glass(texture:Texture2D)->TextureRect:
		var glass:=TextureRect.new()
		glass.texture=texture
		glass.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		glass.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		glass.mouse_filter=Control.MOUSE_FILTER_IGNORE
		glass.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		return glass

	func reset()->void:
		if is_instance_valid(_motion):_motion.kill()
		count=0
		surface_y=LEVELS[0]
		wave_amp=0.
		phase=0.
		_paint()

	func set_fill(next:int,tint:Color)->void:
		dye=tint
		if next==count:
			_paint()
			return
		if is_instance_valid(_motion):_motion.kill()
		var from:=surface_y
		count=clampi(next,0,3)
		var target:float=LEVELS[count]
		_motion=create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_motion.tween_method(func(t:float):
			var ease:=1.-pow(1.-t,3.)
			var bob:=signf(from-target)*2.1*sin(t*PI*2.7)*sin(t*PI)
			surface_y=lerpf(from,target,ease)-bob
			wave_amp=1.45+5.7*sin(t*PI)*pow(1.-t,.55) if count>0 else 2.4*(1.-t)
			phase=t*5.4
			_paint(),0.,1.,.51)

	func _paint()->void:
		if _material==null:return
		_material.set_shader_parameter("level",surface_y)
		_material.set_shader_parameter("liquid",dye)
		_material.set_shader_parameter("wave_amp",wave_amp)
		_material.set_shader_parameter("phase",phase)
		_material.set_shader_parameter("bubble_lift",count*2.+9.)
		_material.set_shader_parameter("filled",surface_y<190.7 or count>0)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	process_mode=Node.PROCESS_MODE_ALWAYS
	# The frame and all offsets come from the accepted 1280x800 source.
	var frame:=Panel.new()
	frame.custom_minimum_size=Vector2(870,530)
	frame.add_theme_stylebox_override("panel",_skin(BASE,EDGE,24,2))
	add_child(frame)
	var inset:=Panel.new()
	inset.position=Vector2(8,8)
	inset.size=Vector2(854,514)
	inset.mouse_filter=Control.MOUSE_FILTER_IGNORE
	inset.add_theme_stylebox_override("panel",_skin(Color.TRANSPARENT,LINE,17,1))
	frame.add_child(inset)
	var title:=_label("Лаборатория",19)
	title.position=Vector2(28,31)
	frame.add_child(title)
	var cross:=_button("×")
	cross.position=Vector2(821,21)
	cross.size=Vector2(34,34)
	cross.pressed.connect(func():dismissed.emit())
	frame.add_child(cross)
	_choices=Control.new()
	_choices.position=Vector2(27,73)
	_choices.size=Vector2(211,383)
	_choices.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(_choices)
	_altar=Altar.new()
	_altar.size=Vector2(870,530)
	_altar.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(_altar)
	for i in 3:
		var socket:=RuneButton.new()
		socket.owner_panel=self
		socket.seat=i
		socket.size=Vector2(85,85)
		socket.pressed.connect(_remove.bind(i))
		_altar.add_child(socket)
		_slots.append(socket)
	_altar.resized.connect(_move_sockets)
	_chamber=FlaskLight.new()
	_chamber.position=Vector2(620,77)
	_chamber.size=Vector2(219,330)
	_chamber.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(_chamber)
	_result=_label("",9)
	_result.position=Vector2(620,357)
	_result.size=Vector2(219,25)
	_result.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_result.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(_result)
	_note=_label("",8)
	_note.position=Vector2(620,380)
	_note.size=Vector2(219,37)
	_note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_note.mouse_filter=Control.MOUSE_FILTER_IGNORE
	frame.add_child(_note)
	_brew=_button("Создать",true)
	_brew.position=Vector2(352,469)
	_brew.size=Vector2(166,41)
	frame.add_child(_brew)
	_brew.pressed.connect(func():
		if not _brew.disabled:brew_requested.emit(_picks.duplicate()))
	hide()

func present(elements:Array[Dictionary],selected:Array[String]=[])->void:
	_elements.clear()
	_seats=["","",""]
	for supplied in elements:
		var id:=str(supplied.get("id",""))
		if id.is_empty() or _elements.has(id):continue
		var entry:Dictionary=supplied.duplicate()
		entry["label"]=Art.STYLES.get(id.to_lower(),{}).get("name",entry.get("label",id))
		_elements[id]=entry
	var index:=0
	for id in selected:
		if index<3 and _elements.has(id) and id not in _seats:
			_seats[index]=id
			index+=1
	_chamber.reset()
	_rebuild_shelf()
	_sync()
	show()
	_move_sockets()

func _rebuild_shelf()->void:
	_runes.clear()
	for child in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()
	for id:String in _elements:
		var entry:Dictionary=_elements[id]
		var index:=_runes.size()
		var rune:=RuneButton.new()
		rune.owner_panel=self
		rune.rune_id=id
		rune.entry=entry
		rune.tooltip_text=str(entry.get("label",id))
		rune.position=Vector2(54.25 if index==14 else (index%2)*108.5,floori(index/2.0)*48.625)
		rune.size=Vector2(102.5,42.625)
		rune.pressed.connect(_change.bind(id))
		_choices.add_child(rune)
		_runes.append(rune)
		var name:=_label(rune.tooltip_text,8)
		name.position=Vector2(51.5 if id=="Odio" else 39.,0)
		name.size=Vector2(51.0 if id=="Odio" else 63.5,42.625)
		name.clip_text=true
		name.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
		name.mouse_filter=Control.MOUSE_FILTER_IGNORE
		rune.add_child(name)

func _move_sockets()->void:
	for i:int in _slots.size():
		_slots[i].position=Altar.ANCHORS[i]-_slots[i].size*.5
	_altar.queue_redraw()

func _change(id:String)->void:
	if _mixing or not _elements.has(id):return
	var old:=_seats.find(id)
	if old>=0:_remove(old)
	else:
		var free_index:=_seats.find("")
		if free_index>=0:_place(id,free_index)

func _place(id:String,seat:int)->void:
	if _mixing or seat<0 or seat>=3 or not _elements.has(id) or _seats[seat]==id:return
	var from:=_seats.find(id)
	if from>=0:_seats[from]=_seats[seat]
	_seats[seat]=id
	_sync()

func _remove(i:int)->void:
	if _mixing or _seats[i].is_empty():return
	_seats[i]=""
	_sync()

func _sync()->void:
	_picks.assign(_seats.filter(func(id):return not id.is_empty()))
	for i:int in _slots.size():
		var socket:=_slots[i]
		socket.rune_id=_seats[i]
		socket.entry=_elements.get(_seats[i],{})
		socket.tooltip_text=str(socket.entry.get("label",""))
		socket.queue_redraw()
	for rune in _runes:
		rune.lit=rune.rune_id in _picks
		rune.queue_redraw()
	_altar.charge=float(_picks.size())/3.
	_altar.queue_redraw()
	set_result("")
	recipe_changed.emit(_picks.duplicate())

func set_result(label:String,_portrait:Texture2D=null,can_brew:=false)->void:
	_result.text=label
	_result.add_theme_font_size_override("font_size",8 if label.length()>24 else 9)
	_note.text=""
	var tint:=Color("#e9add1")
	if not _picks.is_empty() and label!="Зелье лечения":
		var style:Dictionary=Art.STYLES.get(_picks.back().to_lower(),{})
		tint=Color(style.get("profile",["#266388","#9edffb","#82c8e2"])[2])
	_chamber.set_fill(_picks.size(),tint)
	_can_brew=can_brew and not _picks.is_empty()
	_brew.disabled=not _can_brew or _mixing

func set_note(words:String)->void:
	_note.text=words

func set_mixing(on:bool)->void:
	_mixing=on
	_brew.disabled=on or not _can_brew
	if not on:
		_chamber.progress=-1.
		_altar.brew=-1.
		_chamber.modulate=Color.WHITE

func set_brew_progress(progress:float)->void:
	_chamber.progress=progress
	_altar.brew=progress
	_chamber.modulate=Color.WHITE.lerp(Color(1.,1.,1.,.72),sin(progress*PI))

func _label(words:String,pts:int)->Label:
	var label:=Label.new()
	label.text=words
	label.add_theme_font_override("font",FONT)
	label.add_theme_font_size_override("font_size",pts)
	label.add_theme_color_override("font_color",INK)
	return label

func _button(words:String,primary:=false)->Button:
	var button:=Button.new()
	button.text=words
	button.custom_minimum_size.y=34
	button.add_theme_font_override("font",FONT)
	button.add_theme_font_size_override("font_size",10 if primary else 11)
	for state:String in ["normal","hover","pressed","disabled"]:
		var fill:Color={"normal":SELECTED if primary else TILE,"hover":HOVER,"pressed":SELECTED,"disabled":TILE}[state]
		button.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",INK if state!="disabled" else INK.lerp(BASE,.3))
		button.add_theme_stylebox_override(state,_skin(fill,ACCENT if state!="disabled" else LINE,9,1))
	return button

func _skin(fill:Color,edge:Color,radius:int,border:int)->StyleBoxFlat:
	var skin:=StyleBoxFlat.new()
	skin.bg_color=fill
	skin.border_color=edge
	skin.set_border_width_all(border)
	skin.set_corner_radius_all(radius)
	return skin
