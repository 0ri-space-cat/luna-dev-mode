extends Label
## Public names and addresses are the same registered data used by travel.
## An occasional, repeatable flicker reveals the real address, not a random
## fake string. No hidden or unstated location is ever advertised.
const PIXEL=preload("res://alpha2d/assets/meadows_slice/ui/font/Pixel.ttf")
const Glitch=preload("res://alpha2d/scripts/meadows/meadow_wand_glitch.gd")
const ID_CHROMATIC=preload("res://alpha2d/assets/meadows_slice/fx/location_id_chromatic.gdshader")
const ID_CELS_PER_SECOND:=4.8
const BURST_SECONDS:=.38
const STRENGTH:=.55
var _captures:Dictionary={}
var _capture_key:=Vector4i.ZERO
var _overlay:=Sprite2D.new()
var _art:=TextureRect.new()
var _presentation:Dictionary={}
var _title_texture:Texture2D
var _public_id:=""
var _unknown:=false
const UNKNOWN_BURST_AT:=.28
var _wave:ShaderMaterial
var _id_ink:ShaderMaterial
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
	_art.name="AuthoredLocationTitle"
	_art.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_art.hide()
	add_child(_art)
	_overlay.name="LocationGlyphWave"
	_overlay.centered=false
	_overlay.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	_overlay.hide()
	add_child(_overlay)
	hide()

func _exit_tree()->void:
	_release_glitch()

func _clear_burst()->void:
	self_modulate=Color.WHITE if not _art.visible else Color(1,1,1,0)
	if is_instance_valid(_overlay):_overlay.hide()
	if is_instance_valid(_art):_art.modulate=Color.WHITE

func _release_glitch()->void:
	_clear_burst()
	if is_instance_valid(_overlay):
		_overlay.material=null
		_overlay.texture=null
	if is_instance_valid(_wave):_wave.set_shader_parameter("sprite_tex",null)
	if is_instance_valid(_id_ink):_id_ink.set_shader_parameter("sprite_tex",null)
	for source:SubViewport in _captures.values():
		if is_instance_valid(source):
			source.render_target_update_mode=SubViewport.UPDATE_DISABLED
			source.queue_free()
	_captures.clear()
	_capture_key=Vector4i.ZERO
	_wave=null
	_id_ink=null
	_warm_frames=0

func _capture_caption(content:String,font_size:int,height:int,texture:Texture2D=null,glyph_only:=false)->SubViewport:
	var bounds:=PIXEL.get_string_size(content,HORIZONTAL_ALIGNMENT_CENTER,-1,font_size)
	# Render the whole word/ID, not individual font atlas UVs. Keep a small
	# transparent margin around the authored font outline and shadow.
	var source:=SubViewport.new()
	source.transparent_bg=true
	source.disable_3d=true
	source.world_2d=World2D.new()
	var painted:=Vector2(maxi(2,ceili(bounds.x)+16),maxi(height,ceili(bounds.y)+14))
	if texture!=null:
		var native:=texture.get_size()
		var ratio:=minf(_art.size.x/native.x,_art.size.y/native.y)
		painted=native*ratio
	source.size=Vector2i(painted.ceil())
	source.render_target_clear_mode=SubViewport.CLEAR_MODE_ALWAYS
	source.render_target_update_mode=SubViewport.UPDATE_ONCE
	add_child(source)
	if texture!=null:
		var image:=TextureRect.new()
		image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		image.texture=texture
		image.size=Vector2(source.size)
		source.add_child(image)
	else:
		var copy:=Label.new()
		_style(copy)
		copy.add_theme_color_override("font_color",_ink() if _unknown else Color("#fff6ff"))
		if glyph_only:
			copy.add_theme_color_override("font_color",Color.WHITE)
			copy.add_theme_constant_override("outline_size",0)
			copy.add_theme_color_override("font_shadow_color",Color.TRANSPARENT)
		copy.add_theme_font_size_override("font_size",font_size)
		copy.text=content
		copy.size=Vector2(source.size)
		source.add_child(copy)
	return source

func _prepare_glitch(name_size:int,id_size:int,height:int)->void:
	var key:=Vector4i(name_size,id_size,height,roundi(_art.size.x))
	if key==_capture_key and _captures.size()==(1 if _unknown else 2):return
	_release_glitch()
	_capture_key=key
	_captures[false]=_capture_caption(display_name,name_size,height,_title_texture)
	if not _unknown:_captures[true]=_capture_caption(_public_id,id_size,height,null,true)
	_wave=ShaderMaterial.new()
	_wave.shader=Glitch.Wave
	_wave.set_shader_parameter("layout",1.0+float(abs(hash(address+str(visits.get(address,0))))%169))
	_wave.set_shader_parameter("strength",STRENGTH)
	_wave.set_shader_parameter("phase",-1.0)
	_id_ink=ShaderMaterial.new()
	_id_ink.shader=ID_CHROMATIC
	_overlay.material=_wave
	_warm_frames=2

func _present_glitch(showing_id:bool,k:float,id_size:int)->void:
	if (not flash_id and not _unknown) or (not _unknown and age<ID_START-BURST_SECONDS):
		_clear_burst()
		return
	_prepare_glitch(roundi(23*k),id_size,ceili(46*k))
	if _warm_frames>0:
		_warm_frames-=1
		if _warm_frames>0:
			_clear_burst()
			return
	# The actual address always keeps a complete readable text core. The
	# shared silhouette glitch remains on the public caption/transition.
	if showing_id:
		var capture:SubViewport=_captures[true]
		_overlay.texture=capture.get_texture()
		_overlay.material=_id_ink
		_id_ink.set_shader_parameter("sprite_tex",capture.get_texture())
		_id_ink.set_shader_parameter("cel",float(posmod(floori((age-ID_START)*ID_CELS_PER_SECOND),8)))
		_id_ink.set_shader_parameter("ui_scale",float(id_size)/17.0)
		_overlay.position=(size-Vector2(capture.size))*.5
		self_modulate.a=0.0
		_overlay.show()
		return
	var center:=UNKNOWN_BURST_AT if _unknown else (ID_START if age<ID_START+BURST_SECONDS*.5 else ID_END)
	var t:float=(age-center+BURST_SECONDS*.5)/BURST_SECONDS
	if t<0.0 or t>=1.0:
		_clear_burst()
		return
	var capture:SubViewport=_captures[showing_id]
	var painted_size:=Vector2(capture.size)
	_overlay.texture=capture.get_texture()
	_overlay.material=_wave
	_wave.set_shader_parameter("sprite_tex",capture.get_texture())
	var cel:=mini(Glitch.GLITCH_CELS-1,floori(t*Glitch.GLITCH_CELS))
	_wave.set_shader_parameter("phase",(float(cel)+.5)/Glitch.GLITCH_CELS)
	var jitter:=Vector2(sin(cel*4.1),sin(cel*5.3))*Vector2(.019,.013)
	_overlay.position=(size-painted_size)*.5+painted_size*jitter
	self_modulate.a=0.0
	_art.modulate.a=0.0
	_overlay.show()

func _ink()->Color:
	match _presentation.get("palette","WHITE"):
		"VOID":return Color("#140c22")
		"LILAC":return Color("#d9afff")
		_:return Color("#fff6ff")


func tick(w:Node,dt:float)->void:
	var actual:String=w.actor.location_id
	var entry:Dictionary=w.location_title_for(actual) if w.has_method("location_title_for") else w.route.title_for(actual)
	# A secret / isolated temporary scene does not inherit the previous
	# public name or reveal its internal address.
	if w.actor.stowed or w._entity_location(w.actor.position)!=actual or entry.get("mode","NONE")=="NONE":
		address=""
		display_name=""
		text=""
		_public_id=""
		_unknown=false
		_title_texture=null
		_art.texture=null
		_art.hide()
		_presentation={}
		flash_id=false
		age=END
		_release_glitch()
		hide()
		return
	if address!=actual or _presentation!=entry:
		var arriving:=address!=actual
		_release_glitch()
		address=actual
		_presentation=entry
		_unknown=entry.mode=="UNKNOWN"
		display_name=entry.caption
		_public_id=entry.get("id","")
		_title_texture=load(entry.art) as Texture2D if not str(entry.art).is_empty() else null
		_art.texture=_title_texture
		add_theme_color_override("font_color",_ink() if _unknown else Color("#fff6ff"))
		age=0.0
		if arriving:visits[actual]=int(visits.get(actual,0))+1
		# Second visit and every third after it guarantee an opportunity
		# through observation rather than random bad luck.
		flash_id=not _public_id.is_empty() and int(visits[actual])%3==2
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
	text=_public_id if showing_id else display_name
	var extent:=get_viewport_rect().size
	var k:=clampf(extent.y/800.0,.78,1.35)
	var id_size:=_fit_id_size(_public_id,roundi(17*k),extent.x)
	add_theme_font_size_override("font_size",id_size if showing_id else roundi(23*k))
	size=Vector2(extent.x*.68,46*k)
	position=Vector2((extent.x-size.x)*.5,extent.y-67*k)
	_art.size=size
	_art.position=Vector2.ZERO
	_art.visible=_title_texture!=null and not showing_id
	self_modulate.a=0.0 if _art.visible else 1.0
	modulate=Color.WHITE
	modulate.a=smoothstep(0.0,IN,age)*(1.0-smoothstep(OUT,END,age))
	_present_glitch(showing_id,k,id_size)
	show()


## Keep even the longest valid authored address inside the visible viewport.
## The whole string is rendered, never shortened or split into fake IDs.
func _fit_id_size(content:String,nominal:int,viewport_width:float)->int:
	var result:=maxi(1,nominal)
	while result>1 and PIXEL.get_string_size(content,HORIZONTAL_ALIGNMENT_CENTER,-1,result).x+24.0>viewport_width*.94:
		result-=1
	return result
