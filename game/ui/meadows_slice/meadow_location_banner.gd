extends Label
## Public names and addresses are the same registered data used by travel.
## An occasional, repeatable flicker reveals the real address, not a random
## fake string. No hidden or unstated location is ever advertised.
const PIXEL=preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const Glitch=preload("res://scripts/meadows/meadow_wand_glitch.gd")
const BURST_SECONDS:=.38
const STRENGTH:=.55
var _captures:Dictionary={}
var _capture_key:=Vector3i.ZERO
var _overlay:=Sprite2D.new()
var _wave:ShaderMaterial
var _warm_frames:=0
const IN:=.22
const ID_START:=1.00
const ID_END:=1.94
const OUT:=2.62
const END:=3.05
var address:=""
var age:=END
var visits:Dictionary={}
var flash_id:=false
var display_name:=""

func _style(label:Label)->void:
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font",PIXEL)
	label.add_theme_color_override("font_color",Color("#fff6ff"))
	label.add_theme_color_override("font_outline_color",Color("#39254d"))
	label.add_theme_constant_override("outline_size",3)
	label.add_theme_color_override("font_shadow_color",Color(.17,.09,.24,.48))
	label.add_theme_constant_override("shadow_offset_y",2)

func setup()->void:
	_style(self)
	_overlay.name="LocationGlyphWave"
	_overlay.centered=false
	_overlay.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_overlay.hide()
	add_child(_overlay)
	hide()

func _exit_tree()->void:
	_release_glitch()

func _clear_burst()->void:
	self_modulate=Color.WHITE
	if is_instance_valid(_overlay):_overlay.hide()

func _release_glitch()->void:
	_clear_burst()
	if is_instance_valid(_overlay):
		_overlay.material=null
		_overlay.texture=null
	if is_instance_valid(_wave):_wave.set_shader_parameter("sprite_tex",null)
	for source:SubViewport in _captures.values():
		if is_instance_valid(source):
			source.render_target_update_mode=SubViewport.UPDATE_DISABLED
			source.queue_free()
	_captures.clear()
	_capture_key=Vector3i.ZERO
	_wave=null
	_warm_frames=0

func _capture_caption(content:String,font_size:int,height:int)->SubViewport:
	var bounds:=PIXEL.get_string_size(content,HORIZONTAL_ALIGNMENT_CENTER,-1,font_size)
	# Render the whole word/ID, not individual font atlas UVs. Keep a small
	# transparent margin around the authored font outline and shadow.
	var source:=SubViewport.new()
	source.transparent_bg=true
	source.disable_3d=true
	source.world_2d=World2D.new()
	source.size=Vector2i(maxi(2,ceili(bounds.x)+16),maxi(height,ceili(bounds.y)+14))
	source.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS
	source.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(source)
	var copy:=Label.new()
	_style(copy)
	copy.add_theme_font_size_override("font_size",font_size)
	copy.text=content
	copy.size=Vector2(source.size)
	source.add_child(copy)
	return source

func _prepare_glitch(name_size:int,id_size:int,height:int)->void:
	var key:=Vector3i(name_size,id_size,height)
	if key==_capture_key and _captures.size()==2:return
	_release_glitch()
	_capture_key=key
	_captures[false]=_capture_caption(display_name,name_size,height)
	_captures[true]=_capture_caption(address,id_size,height)
	_wave=ShaderMaterial.new()
	_wave.shader=Glitch.Wave
	_wave.set_shader_parameter("layout",1.0+float(abs(hash(address+str(visits.get(address,0))))%169))
	_wave.set_shader_parameter("strength",STRENGTH)
	_wave.set_shader_parameter("phase",-1.0)
	_overlay.material=_wave
	_warm_frames=2

func _present_glitch(showing_id:bool,k:float)->void:
	if not flash_id or age<ID_START-BURST_SECONDS:
		_clear_burst()
		return
	_prepare_glitch(roundi(23*k),roundi(17*k),ceili(46*k))
	if _warm_frames>0:
		_warm_frames-=1
		if _warm_frames>0:
			_clear_burst()
			return
	var center:=ID_START if age<ID_START+BURST_SECONDS*.5 else ID_END
	var t:float=(age-center+BURST_SECONDS*.5)/BURST_SECONDS
	if t<0.0 or t>=1.0:
		_clear_burst()
		return
	var capture:SubViewport=_captures[showing_id]
	var painted_size:=Vector2(capture.size)
	_overlay.texture=capture.get_texture()
	_wave.set_shader_parameter("sprite_tex",capture.get_texture())
	var cel:=mini(Glitch.GLITCH_CELS-1,floori(t*Glitch.GLITCH_CELS))
	_wave.set_shader_parameter("phase",(float(cel)+.5)/Glitch.GLITCH_CELS)
	var jitter:=Vector2(sin(cel*4.1),sin(cel*5.3))*Vector2(.019,.013)
	_overlay.position=(size-painted_size)*.5+painted_size*jitter
	self_modulate.a=0.0
	_overlay.show()

func tick(w:Node,dt:float)->void:
	var actual:String=w.actor.location_id
	var entry:Dictionary=w.route.locations.get(actual,{})
	# A secret / isolated temporary scene does not inherit the previous
	# public name or reveal its internal address.
	if w.actor.stowed or w._entity_location(w.actor.position)!=actual or not w.route.locations.has(actual) or str(entry.get("display_name","")).is_empty():
		address=""
		age=END
		_release_glitch()
		hide()
		return
	if address!=actual:
		_release_glitch()
		address=actual
		display_name=entry.display_name
		age=0.0
		visits[actual]=int(visits.get(actual,0))+1
		# Second visit and every third after it guarantee an opportunity
		# through observation rather than random bad luck.
		flash_id=entry.get("reveal_address",false) and int(visits[actual])%3==2
	if age>=END:
		if not _captures.is_empty():_release_glitch()
		hide()
		return
	age=minf(END,age+dt)
	if w.hud.map_large or w.hud.bag_open or w.hud.wheel_open or w.hud.catalog_open or w.editor.visible or w._underside_figure_active \
			or (is_instance_valid(w.notebook) and w.notebook.has_focus_mode()) \
			or (is_instance_valid(w.remote) and w.remote.has_focus_mode()) \
			or (is_instance_valid(w.diary) and w.diary.opened) or w.tool_window.visible:
		_clear_burst()
		hide()
		return
	var showing_id:=flash_id and age>=ID_START and age<ID_END
	text=address if showing_id else display_name
	var extent:=get_viewport_rect().size
	var k:=clampf(extent.y/800.0,.78,1.35)
	add_theme_font_size_override("font_size",roundi((17 if showing_id else 23)*k))
	size=Vector2(extent.x*.68,46*k)
	position=Vector2((extent.x-size.x)*.5,extent.y-67*k)
	modulate=Color.WHITE
	modulate.a=smoothstep(0.0,IN,age)*(1.0-smoothstep(OUT,END,age))
	_present_glitch(showing_id,k)
	show()
