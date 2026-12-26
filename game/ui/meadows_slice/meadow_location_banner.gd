extends Label
## Public names and addresses are the same registered data used by travel.
## An occasional, repeatable flicker reveals the real address, not a random
## fake string. No hidden or unstated location is ever advertised.
const PIXEL=preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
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

func setup()->void:
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	add_theme_font_override("font",PIXEL)
	add_theme_color_override("font_color",Color("#fff6ff"))
	add_theme_color_override("font_outline_color",Color("#39254d"))
	add_theme_constant_override("outline_size",3)
	add_theme_color_override("font_shadow_color",Color(.17,.09,.24,.48))
	add_theme_constant_override("shadow_offset_y",2)
	hide()

func tick(w:Node,dt:float)->void:
	var actual:String=w.actor.location_id
	var entry:Dictionary=w.route.locations.get(actual,{})
	# A secret / isolated temporary scene does not inherit the previous
	# public name or reveal its internal address.
	if w.actor.stowed or w._entity_location(w.actor.position)!=actual or not w.route.locations.has(actual) or str(entry.get("display_name","")).is_empty():
		address=""
		age=END
		hide()
		return
	if address!=actual:
		address=actual
		display_name=entry.display_name
		age=0.0
		visits[actual]=int(visits.get(actual,0))+1
		# Second visit and every third after it guarantee an opportunity
		# through observation rather than random bad luck.
		flash_id=entry.get("reveal_address",false) and int(visits[actual])%3==2
	if age>=END:
		hide()
		return
	age=minf(END,age+dt)
	if w.hud.map_large or w.hud.bag_open or w.hud.wheel_open or w.hud.catalog_open or w.editor.visible or w._underside_figure_active \
			or (is_instance_valid(w.notebook) and w.notebook.has_focus_mode()) \
			or (is_instance_valid(w.remote) and w.remote.has_focus_mode()) \
			or (is_instance_valid(w.diary) and w.diary.opened) or w.tool_window.visible:
		hide()
		return
	var showing_id:=flash_id and age>=ID_START and age<ID_END
	text=address if showing_id else display_name
	var edge:=flash_id and (absf(age-ID_START)<.095 or absf(age-ID_END)<.095)
	var extent:=get_viewport_rect().size
	var k:=clampf(extent.y/800.0,.78,1.35)
	add_theme_font_size_override("font_size",roundi((17 if showing_id else 23)*k))
	size=Vector2(extent.x*.68,46*k)
	position=Vector2((extent.x-size.x)*.5,extent.y-67*k)+Vector2((1 if int(age*54)%2==0 else -1)*3*k if edge else 0,0)
	modulate=Color("#bdeaff") if edge else Color.WHITE
	modulate.a=smoothstep(0.0,IN,age)*(1.0-smoothstep(OUT,END,age))
	show()
