extends Node2D
## Yuki's 3D projection language; screen-space, cosmetic only. Reusable
## for a future playable Yuki wand without changing target authorization.
const Runes=preload("res://scripts/runtime2d/latin_runes_2d.gd")
const HOT:=Color("#ff67bd")
const CORE:=Color("#fff5fd")
const PINK:=Color("#ffb1df")
var active_id:=""
var bounds:=Rect2()
var age:=0.0
var phase:=0.0
var opacity:=0.0

func _ready() -> void:
	show_behind_parent=true
	var unlit:=CanvasItemMaterial.new()
	unlit.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material=unlit
	hide()

func aim(id:String,rect:Rect2) -> void:
	if id.is_empty() or not rect.has_area():
		active_id=""
		return
	if active_id!=id:
		active_id=id
		age=0.0
	bounds=rect
	show()

func cancel() -> void:
	active_id=""
	opacity=0.0
	hide()

func step(dt:float) -> void:
	if not visible:return
	phase=fposmod(phase+dt,100.0)
	age=minf(age+dt,1.0)
	opacity=move_toward(opacity,0.0 if active_id.is_empty() else 1.0,dt*10.0)
	if opacity<=0.0 and active_id.is_empty():
		hide()
		return
	queue_redraw()

func _edge(a:Vector2,b:Vector2,strength:float,width:=1.0) -> void:
	# Several tight, anti-aliased passes make a real neon tube rather than
	# an outline fattened uniformly in the source art. Faces remain clear.
	var alpha:=strength*opacity
	draw_line(a,b,Color(HOT,.075*alpha),11.0*width,true)
	draw_line(a,b,Color(HOT,.18*alpha),7.0*width,true)
	draw_line(a,b,Color(HOT,.44*alpha),3.8*width,true)
	draw_line(a,b,Color(PINK,.95*alpha),2.1*width,true)
	draw_line(a,b,Color(CORE,.97*alpha),1.0*width,true)

func _joint(p:Vector2,strength:float) -> void:
	draw_circle(p,5.0,Color(HOT,.16*opacity*strength),true,-1,true)
	draw_circle(p,2.1,Color(PINK,.92*opacity*strength),true,-1,true)
	draw_circle(p,1.0,Color(CORE,opacity*strength),true,-1,true)

func _rain_column(x:float,top:float,bottom:float,index:int,glyph_scale:float,strength:float) -> void:
	if bottom-top<20.0:return
	var spacing:=16.5*glyph_scale
	var scroll:=fposmod(phase*(29.0+index*5.0)+float(index)*11.0,spacing)
	var count:=ceili((bottom-top)/spacing)+1
	for row in count:
		var y:=top+float(row)*spacing+scroll-spacing
		if y<top+2.0 or y+14.0*glyph_scale>bottom-2.0:continue
		var token:=posmod(index*17+row*11+floori(phase*5.0+index*.8),Runes.GLYPHS.size())
		var streak:=fposmod(float(row)*.22-phase*.8+index*.34,1.0)
		var pulse:=smoothstep(.0,.56,streak)
		var alpha:float=opacity*strength*lerpf(.18,.84,pulse)
		Runes.glyph(self,token,Vector2(x,y),Color(HOT,alpha*.30),glyph_scale)
		Runes.glyph(self,token,Vector2(x,y),Color(PINK,alpha),glyph_scale)
		if pulse>.88:Runes.glyph(self,token,Vector2(x,y),Color(CORE,alpha*.78),glyph_scale)

func _draw() -> void:
	if opacity<=0.0 or not bounds.has_area():return
	# Projection depth is calibrated in screen pixels and relative to the
	# registered painted bounds, including any physical resize.
	var extent:=bounds.grow(11.0)
	var unfold:=lerpf(.79,1.0,1.0-pow(1.0-clampf(age/.17,0.0,1.0),3.0))
	var front:=Rect2(extent.get_center()-extent.size*unfold*.5,extent.size*unfold)
	var depth:=clampf(minf(front.size.x,front.size.y)*.23,13.0,34.0)
	var shift:=Vector2(depth,-depth*.69)
	var f:PackedVector2Array=PackedVector2Array([front.position,Vector2(front.end.x,front.position.y),front.end,Vector2(front.position.x,front.end.y)])
	var back:=PackedVector2Array()
	for p in f:back.append(p+shift)
	# Very faint translucent side and roof planes, never a color wash over
	# the subject itself.
	draw_colored_polygon(PackedVector2Array([f[0],f[1],back[1],back[0]]),Color(HOT,.075*opacity))
	draw_colored_polygon(PackedVector2Array([f[1],f[2],back[2],back[1]]),Color(HOT,.085*opacity))
	for i in 4:
		_edge(back[i],back[(i+1)%4],.46,.75)
	for i in 4:
		_edge(f[i],back[i],.82,.9)
	for i in 4:
		_edge(f[i],f[(i+1)%4],1.0,1.0)
		_joint(f[i],1.0)
	_joint(back[0],.48)
	_joint(back[1],.82)
	_joint(back[2],.70)
	var glyph_scale:=clampf(front.size.y/175.0,.62,.9)
	_rain_column(front.position.x+5.0,front.position.y,front.end.y,0,glyph_scale,.72)
	_rain_column(front.end.x-11.0*glyph_scale,front.position.y,front.end.y,1,glyph_scale,.72)
	_rain_column(front.end.x+depth*.46-3.0,front.position.y-depth*.32,front.end.y-depth*.32,2,glyph_scale,.76)
