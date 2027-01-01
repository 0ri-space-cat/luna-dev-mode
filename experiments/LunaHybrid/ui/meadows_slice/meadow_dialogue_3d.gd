extends Control
## A native 3D-world dialogue presentation. The portraits are illustrations
## of existing world participants; they never create or replace bodies.
const Portraits=preload("res://ui/meadows_slice/meadow_dialogue_portraits.gd")
const Pixel=preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
# Reuse the exact approved F6 hack chrome rather than an imitation.
const CHROME=preload("res://assets/meadows_slice/ui/hack/chrome-soft-violet.png")
const WAIST_DIR:="res://assets/dialogue/portraits/luna/waist/"
const WAIST_FILES={"smile":"01-smile.webp","delighted":"02-delighted.webp","sad":"03-sad.webp","shock":"04-shock.webp","surprised":"05-surprised.webp","angry":"06-angry.webp"}
enum PortraitStyle { HEAD, WAIST }
const EXTRA:Dictionary={"sad":"06-sad.webp","shock":"07-shock.webp","angry":"08-angry.webp"}
const LUNA_EXPRESSIONS:=[&"smile",&"delighted",&"sad",&"shock",&"surprised",&"angry"]
const PALETTES:Dictionary={
	"LUNA":[Color("#492e6e"),Color("#482b6b"),Color("#e7b1ff")],
	"YUKI":[Color("#482a3d"),Color("#2a192b"),Color("#ffb9c9")],
	"ORI":[Color("#294455"),Color("#192b3a"),Color("#b9e8ff")],
}
const PAPER:=Color("#f8eeff")
var portraits:Array[TextureRect]=[]
var speaker_label:=Label.new()
var words:=Label.new()
var panel:=Rect2()
var last_size:=Vector2.ZERO
var speaker_id:=""
var colors:Array=PALETTES.LUNA
var shown:Array[String]=["",""]
var face_art:Dictionary={}
var reveal:=0.
var age:=0.
var speaker_side:=0
var portrait_style:=PortraitStyle.WAIST
var current_line:Dictionary={}

static func palette_for(id:String)->Array:
	if PALETTES.has(id):return PALETTES[id]
	if Portraits.COLORS.has(id):
		var raw:Array=Portraits.COLORS[id]
		var base:=Color(raw[0])
		return [base,base.darkened(.38),Color(raw[1])]
	return PALETTES.LUNA

static func has_expression(id:String,expression:String)->bool:
	return (id=="LUNA" and EXTRA.has(expression)) or Portraits.has_expression(id,expression)

static func expression(id:String,emotion:String)->Texture2D:
	if id=="LUNA" and EXTRA.has(emotion):return load(Portraits.BASE+"luna/"+EXTRA[emotion]) as Texture2D
	return Portraits.expression(id,emotion)

static func waist_expression(id:String,emotion:String)->Texture2D:
	if id=="LUNA" and WAIST_FILES.has(emotion):
		var path:String=WAIST_DIR+WAIST_FILES[emotion]
		if ResourceLoader.exists(path):return load(path) as Texture2D
	return expression(id,emotion)

func set_portrait_style(value:int):
	portrait_style=clampi(value,PortraitStyle.HEAD,PortraitStyle.WAIST)
	if visible and not current_line.is_empty():
		var reveal_before:=reveal;show_line(current_line);reveal=reveal_before;words.visible_characters=floori(reveal)

func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	z_index=50
	for i in 2:
		var face:=TextureRect.new()
		face.name="LunaPortrait" if i==0 else "InterlocutorPortrait"
		face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		face.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		face.mouse_filter=Control.MOUSE_FILTER_IGNORE
		face.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		add_child(face);portraits.append(face)
	speaker_label.name="SpeakerName"
	speaker_label.add_theme_font_override("font",Pixel)
	speaker_label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(speaker_label)
	words.name="DialogueWords"
	words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_color_override("font_color",PAPER)
	words.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(words)
	hide()

func open(left:String,right:String)->void:
	shown=[left,right];face_art.clear()
	for face in portraits:face.texture=null;face.hide()
	age=0.
	show();_layout()

func show_line(line:Dictionary)->void:
	current_line=line.duplicate(true)
	speaker_id=line.speaker;speaker_side=0 if speaker_id==shown[0] else 1
	colors=palette_for(speaker_id)
	face_art[speaker_id]=waist_expression(speaker_id,line.emotion) if portrait_style==PortraitStyle.WAIST else expression(speaker_id,line.emotion)
	for i in 2:
		var face:TextureRect=portraits[i]
		face.texture=face_art.get(shown[i])
		face.visible=face.texture!=null
		face.modulate=Color.WHITE if i==speaker_side else Color(.77,.74,.80,1.)
		face.z_index=-1 if portrait_style==PortraitStyle.WAIST else 1
	speaker_label.text=Portraits.NAMES[speaker_id]
	speaker_label.add_theme_color_override("font_color",colors[2])
	words.text=line.text
	reveal=0.;words.visible_characters=0
	_layout();queue_redraw()

func close():
	hide();face_art.clear();current_line.clear()
	for face in portraits:face.texture=null
	words.text=""

func complete()->bool:return words.visible_characters>=words.text.length()
func reveal_all():
	reveal=float(words.text.length());words.visible_characters=words.text.length();queue_redraw()

func _layout():
	var v:=get_viewport_rect().size;last_size=v
	var width:=minf(1080.,v.x-48.)
	var h:=clampf(v.y*.255,150.,205.)
	var margin:=clampf(v.y*.047,22.,34.)
	panel=Rect2(Vector2((v.x-width)*.5,v.y-h-margin),Vector2(width,h))
	var portrait_size:=minf(h+45.,width*.23)
	for i in 2:
		var face:=portraits[i]
		if portrait_style==PortraitStyle.WAIST:
			var face_height:=minf(v.y*.55,panel.position.y-20.)
			var face_width:=minf(width*.35,face_height*.98)
			face.size=Vector2(face_width,face_height)
			face.position=Vector2(panel.position.x+8. if i==0 else panel.end.x-face_width-8.,panel.position.y-face_height+35.)
		else:
			face.size=Vector2.ONE*portrait_size
			face.position=Vector2(panel.position.x+13. if i==0 else panel.end.x-portrait_size-13.,panel.end.y-portrait_size-9.)
	var left_pad:=portrait_size+25. if not shown[0].is_empty() and portrait_style==PortraitStyle.HEAD else 35.
	var right_pad:=portrait_size+25. if not shown[1].is_empty() and portrait_style==PortraitStyle.HEAD else 35.
	var tw:=width-left_pad-right_pad
	speaker_label.position=panel.position+Vector2(left_pad,20.)
	speaker_label.size=Vector2(tw,27.)
	speaker_label.add_theme_font_size_override("font_size",22 if v.x>=900. else 18)
	words.position=panel.position+Vector2(left_pad,57.)
	words.size=Vector2(tw,h-74.)
	words.add_theme_font_size_override("font_size",21 if v.x>=900. else 17)
	queue_redraw()

func _process(dt:float):
	if not visible:return
	if last_size!=get_viewport_rect().size:_layout()
	age+=dt
	if not complete():
		reveal=minf(float(words.text.length()),reveal+clampf(dt,0.,.1)*46.)
		words.visible_characters=floori(reveal)
	modulate.a=minf(1.,age/.14)
	queue_redraw()

# This is a true stepped pixel contour, independent of portraits and text.
func _steps(r:Rect2,s:float=4.)->PackedVector2Array:
	var p:=r.position;var w:=r.size.x;var h:=r.size.y
	return PackedVector2Array([p+Vector2(s*3,0),p+Vector2(w-s*3,0),p+Vector2(w-s*3,s),p+Vector2(w-s,s),p+Vector2(w-s,s*3),p+Vector2(w,s*3),p+Vector2(w,h-s*3),p+Vector2(w-s,h-s*3),p+Vector2(w-s,h-s),p+Vector2(w-s*3,h-s),p+Vector2(w-s*3,h),p+Vector2(s*3,h),p+Vector2(s*3,h-s),p+Vector2(s,h-s),p+Vector2(s,h-s*3),p+Vector2(0,h-s*3),p+Vector2(0,s*3),p+Vector2(s,s*3),p+Vector2(s,s),p+Vector2(s*3,s)])

# Destination border vertices are exact native art pixels. Every corner is
# sampled unscaled from the approved chrome and the four edge strips contain
# no buttons, text or icons. The 14px glow is outside the interactive panel.
func _draw_luna_chrome():
	var r:=panel.grow(14.)
	var k:=28.
	var dw:=r.size.x-2.*k;var dh:=r.size.y-2.*k
	var body:=Rect2(r.position+Vector2(k,k),Vector2(dw,dh))
	var base:=Color("#492e6e") # dominant opaque RGB sampled directly from chrome-soft-violet.png
	# A subdued continuous fill in the original hack palette, no separate shader.
	# Keep the edge strips exact; the inner tone is bounded by the native row colours.
	draw_rect(body,base)
	var middle:=body.grow(-8.)
	var p:=middle.position;var e:=middle.end
	draw_polygon(PackedVector2Array([p,Vector2(e.x,p.y),e,Vector2(p.x,e.y)]),PackedColorArray([base,base,Color("#482b6b"),Color("#482b6b")]))
	for x in 2:
		for y in 2:
			var dest:=Rect2(r.position+Vector2(0. if x==0 else r.size.x-k,0. if y==0 else r.size.y-k),Vector2(k,k))
			var src:=Rect2(Vector2(0. if x==0 else 318.-k,0. if y==0 else 410.-k),Vector2(k,k))
			draw_texture_rect_region(CHROME,dest,src)
	for y in 2:
		var d:=Rect2(r.position+Vector2(k,0. if y==0 else r.size.y-k),Vector2(dw,k))
		draw_texture_rect_region(CHROME,d,Rect2(159.,0. if y==0 else 410.-k,1.,k))
	for x in 2:
		var d:=Rect2(r.position+Vector2(0. if x==0 else r.size.x-k,k),Vector2(k,dh))
		draw_texture_rect_region(CHROME,d,Rect2(0. if x==0 else 318.-k,205.,k,1.))

func _draw():
	if not visible or panel.size.x<=0.:return
	if speaker_id=="LUNA":
		_draw_luna_chrome()
	else:
		_draw_generic_frame()
	var line_x:=speaker_label.position.x
	draw_rect(Rect2(Vector2(line_x,panel.position.y+47.),Vector2(minf(speaker_label.size.x,90.),2.)),Color(colors[2],.54))
	if complete():
		var c:=Vector2(speaker_label.position.x+speaker_label.size.x-11.,panel.end.y-18.)
		for i in 3:draw_rect(Rect2(c+Vector2(i*3,i*2),Vector2(15.-i*6,2)),colors[2])

func _draw_generic_frame():
	draw_colored_polygon(_steps(Rect2(panel.position+Vector2(0,5),panel.size)),Color("#170f244f"))
	draw_colored_polygon(_steps(panel),Color("#161122"))
	var rim:=panel.grow(-2.);draw_colored_polygon(_steps(rim),colors[2])
	var inside:=panel.grow(-4.)
	var pts:=_steps(inside);var tones:=PackedColorArray()
	for point in pts:
		tones.append((colors[0] as Color).lerp(colors[1],clampf((point.y-inside.position.y)/inside.size.y,0.,1.)))
	draw_polygon(pts,tones)
