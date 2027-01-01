extends "res://alpha2d/ui/meadows_slice/meadow_hack_selection.gd"
## Reuses the approved V42 selection geometry, cursor timeline and split faces.
## The rear layer is inserted before the actual live sprite, not drawn over it.
## No sprite replacement, shader or visibility mutation; selection stays cosmetic.
const Runes=preload("res://alpha2d/scripts/runtime2d/latin_runes_2d.gd")
const YUKI_POINTER=preload("res://alpha2d/assets/ui/cursor/yuki-pointer.svg")
const HOT:=Color("#ff67bd")
const CORE:=Color("#fff5fd")
const PINK:=Color("#ffb1df")
var active_id:=""
var phase:=0.0
var opacity:=0.0

func _ready() -> void:
	super._ready()
	pointer.texture=YUKI_POINTER
	pointer.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	ghost.hide()
	for layer in [rear,front]:
		var unlit:=CanvasItemMaterial.new()
		unlit.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
		layer.material=unlit

func aim(id:String,rect:Rect2,art:Sprite2D=null) -> void:
	if id.is_empty() or not rect.has_area() or not is_instance_valid(art):
		cancel()
		return
	if active_id!=id or source!=art:
		start(rect,art)
		active_id=id
	else:
		relocate(rect)

func cancel() -> void:
	stop()
	active_id=""

func stop() -> void:
	# Leave the actual world sprite untouched. Bring the rear layer home.
	if is_instance_valid(rear):
		rear.hide()
		if rear.get_parent()!=self and is_instance_valid(rear.get_parent()):
			rear.reparent(self,false)
			rear.transform=Transform2D.IDENTITY
			rear.z_index=0
			rear.z_as_relative=true
			rear.show_behind_parent=false
			move_child(rear,0)
	source=null
	hud_source=null
	ghost.hide()
	hud_face.hide()
	pointer.hide()
	opacity=0.0
	hide()

func _sync_sprite() -> void:
	if not is_instance_valid(source) or not is_instance_valid(source.get_parent()):return
	var parent:=source.get_parent() as CanvasItem
	if parent==null:return
	if not is_instance_valid(rear):
		rear=Node2D.new()
		add_child(rear)
		rear.draw.connect(_rear)
		var unlit:=CanvasItemMaterial.new()
		unlit.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
		rear.material=unlit
	if rear.get_parent()!=parent:
		rear.reparent(parent,false)
		parent.move_child(rear,source.get_index())
	rear.z_index=source.z_index
	rear.z_as_relative=source.z_as_relative
	rear.show_behind_parent=source.show_behind_parent
	# Original V42 vertices are expressed in screen coordinates. Inverse
	# current canvas motion places the rear plane at exactly those pixels.
	rear.transform=parent.get_global_transform_with_canvas().affine_inverse()
	rear.show()

func step(delta:float) -> void:
	if not visible:return
	if not is_instance_valid(source):
		cancel()
		return
	phase=fposmod(phase+delta,100.0)
	opacity=smoothstep(0.0,CURSOR_IN+.08,elapsed+delta)
	super.step(delta)
	pointer.scale*=1.65

func _exit_tree() -> void:
	# Rear may outlive the HUD if its world parent is removed separately.
	if is_instance_valid(rear) and rear.get_parent()!=self:
		rear.queue_free()

func _edge(layer:Node2D,a:Vector2,b:Vector2,near:bool) -> void:
	var alpha:=opacity*(1.0 if near else .65)
	var width:=1.0 if near else .82
	layer.draw_line(a,b,Color(HOT,.09*alpha),18.0*width,true)
	layer.draw_line(a,b,Color(HOT,.18*alpha),12.0*width,true)
	layer.draw_line(a,b,Color("#de2e99",.36*alpha),7.5*width,true)
	layer.draw_line(a,b,Color(HOT,.87*alpha),5.4*width,true)
	layer.draw_line(a,b,Color(PINK,.98*alpha),3.8*width,true)
	layer.draw_line(a,b,Color(CORE,.99*alpha),2.0*width,true)
	layer.draw_circle(a,2.4*width,Color(CORE,alpha),true,-1,true)

func _rain_column(layer:Node2D,x:float,top:float,bottom:float,index:int,glyph_scale:float,strength:float) -> void:
	if bottom-top<10.0:return
	# Deliberately separated glyphs: read as individual moving marks,
	# not a flickering texture. Column positions and glyph identity
	# advance together, so a given mark does not mutate mid-fall.
	var spacing:=maxf(27.0*glyph_scale,23.0)
	var travel:=phase*(19.0+float(index%5)*1.7)+float(index)*11.0
	var scroll:=fposmod(travel,spacing)
	var cycle:=floori(travel/spacing)
	var count:=ceili((bottom-top)/spacing)+1
	for row in count:
		var y:=top+float(row)*spacing+scroll-spacing
		if y<top or y+14.0*glyph_scale>bottom:continue
		var token:=posmod(index*17+(row-cycle)*11,Runes.GLYPHS.size())
		var pulse:=smoothstep(.0,.56,fposmod(float(row)*.22-phase*.8+index*.34,1.0))
		var alpha:float=opacity*strength*lerpf(.50,.84,pulse)
		Runes.glyph(layer,token,Vector2(x+.8,y+.8),Color("#8b2469",alpha*.38),glyph_scale)
		Runes.glyph(layer,token,Vector2(x,y),Color(CORE,alpha),glyph_scale)

# Project the entire rune geometry with both local axes, not merely its
# position. Side glyphs shear, and roof glyphs foreshorten with their plane.
func _face_runes(layer:Node2D,origin:Vector2,u:Vector2,v:Vector2,index:int,scale_hint:float,strength:float,max_columns:int=3,edges_only:bool=false) -> void:
	var w:=u.length()
	var h:=v.length()
	if w<10.0 or h<10.0:return
	var glyph_scale:=scale_hint*clampf(w/24.0,.62,1.0)
	var columns:=mini(max_columns,maxi(1,floori((w-7.0)/(24.0*glyph_scale))))
	layer.draw_set_transform_matrix(Transform2D(u/w,v/h,origin))
	for c in columns:
		var x:float=3.0+(w-7.0-10.0*glyph_scale)*(float(c)+.5)/float(columns)
		if edges_only and columns==2:
			x=5.0 if c==0 else w-5.0-10.0*glyph_scale
		_rain_column(layer,x,2.0,h-2.0,index*11+c,glyph_scale,strength)
	layer.draw_set_transform_matrix(Transform2D.IDENTITY)

func _rear() -> void:
	var t:=elapsed-CURSOR_IN
	if t<=0.0 or not is_instance_valid(rear):return
	var p:=points(t)
	_face(rear,p,0,1,2,3,Color(HOT,.19*opacity))
	_face(rear,p,3,2,6,7,Color(PINK,.15*opacity))
	_face(rear,p,0,1,5,4,Color(PINK,.18*opacity))
	_face(rear,p,0,4,7,3,Color(HOT,.16*opacity))
	var glyph_scale:=clampf(bounds.size.y/155.0,.76,1.04)
	_face_runes(rear,p[0],p[1]-p[0],p[3]-p[0],0,glyph_scale,.72,3)
	_face_runes(rear,p[0],p[4]-p[0],p[3]-p[0],1,glyph_scale,.80,1)
	_face_runes(rear,p[0],p[1]-p[0],p[4]-p[0],2,glyph_scale*.79,.72,3)
	for i in range(4):
		_edge(rear,p[EDGES[i][0]],p[EDGES[i][1]],false)

func _front() -> void:
	var t:=elapsed-CURSOR_IN
	if t<=0.0:return
	var p:=points(t)
	_face(front,p,4,5,6,7,Color(HOT,.10*opacity))
	_face(front,p,1,5,6,2,Color(PINK,.18*opacity))
	var glyph_scale:=clampf(bounds.size.y/155.0,.76,1.04)
	_face_runes(front,p[4],p[5]-p[4],p[7]-p[4],3,glyph_scale,.37,2,true)
	_face_runes(front,p[1],p[5]-p[1],p[2]-p[1],4,glyph_scale,.80,1)
	for i in range(4,12):
		_edge(front,p[EDGES[i][0]],p[EDGES[i][1]],true)
