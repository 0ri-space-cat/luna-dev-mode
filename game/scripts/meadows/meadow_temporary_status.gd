extends Node2D
## Derived presentation only: a thin white spectral contour and one compact
## badge per actually active timed effect. No new timers or saved properties.
const Contour=preload("res://scripts/meadows/meadow_target_preview.gd")
const Properties=preload("res://ui/meadows_slice/meadow_scanner_properties.gd")
const YukiIcons=preload("res://scripts/meadows/yuki_icons.gd")
const HEART=preload("res://assets/meadows_slice/ui/vitals/icons/health.webp")
const ENERGY=preload("res://assets/meadows_slice/ui/vitals/icons/stamina.webp")
const FIRE=preload("res://assets/meadows_slice/ui/spells/fire.svg")
var _icons:=YukiIcons.new()
static var _trimmed:Dictionary={}
var contour:Contour
var states:Array[String]=[]
var badge_radius:=14.0
var local_badge_center:=Vector2.ZERO

func _ready() -> void:
	z_index=13
	var unlit:=CanvasItemMaterial.new()
	unlit.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material=unlit
	contour=Contour.new()
	add_child(contour)

# Only genuine, distinct body timers are represented, not permanent modules,
# instant cures, normal sleep, or not-yet-executed potion recipes.
static func active_states(body:Node) -> Array[String]:
	var result:Array[String]=[]
	if not body.temporary_ability.is_empty():result.append(body.temporary_ability)
	var timed:Dictionary={
		"REGEN":body.alchemy_regen_remaining,
		"FLY":body.consumable_flight_remaining,
		"JET":body.jet_remaining,
		"SLOW_FALL":body.glide_remaining,
		"STONE":body.stone_remaining,
		"TITAN":body.titan_remaining,
		"GLOW":body.consumable_glow_remaining,
		"TEMPO_FAST" if body.tempo_fast else "TEMPO_SLOW":body.tempo_remaining,
		"ENERGY":body.energy_remaining,
		"GHOST":body.ghost_remaining,
		"ROOTS":body.root_remaining,
		"MAGNET":body.magnet_remaining,
		"ANGEL_AURA":body.angel_remaining,
	}
	if not body.potion_size_mode.is_empty():timed[body.potion_size_mode]=body.potion_size_remaining
	for id:String in timed:
		if float(timed[id])>0.0 and id not in result:result.append(id)
	return result

func _texture(id:String) -> Texture2D:
	var texture:Texture2D=Properties.icon(id)
	if texture==null:
		match id:
			"REGEN":texture=HEART
			"ENERGY":texture=ENERGY
			"JET":texture=FIRE
			"STONE":texture=Properties.icon("STONE_BIND")
			"TITAN","COSMO","GROW","SHRINK":texture=_icons.parameter("size")
			"TEMPO_FAST","TEMPO_SLOW":texture=_icons.parameter("time")
			"ANGEL_AURA":texture=Properties.icon("WINGS")
	if texture==null:return null
	var key:=str(texture.get_instance_id())
	if not _trimmed.has(key):
		var pixels:=texture.get_image()
		if pixels!=null and not pixels.is_empty():
			if pixels.is_compressed():pixels.decompress()
			var used:=pixels.get_used_rect()
			if used.has_area():_trimmed[key]=ImageTexture.create_from_image(pixels.get_region(used))
		if not _trimmed.has(key):_trimmed[key]=texture
	return _trimmed[key]

func present(body:Node,art:Sprite2D,paint:Rect2,active:Array[String],zoom:Vector2) -> void:
	if active.is_empty() or not is_instance_valid(art) or not art.is_visible_in_tree() or not paint.has_area():
		hide_status()
		return
	var placed:Rect2=(body.global_transform.affine_inverse()*art.global_transform)*paint
	position=Vector2(placed.get_center().x,placed.position.y-20.0/maxf(zoom.y,.05))
	scale=Vector2(1.0/maxf(zoom.x,.05),1.0/maxf(zoom.y,.05))
	states=active.duplicate()
	local_badge_center=position
	contour.present_spectral(art)
	show()
	queue_redraw()

func hide_status() -> void:
	hide()
	if is_instance_valid(contour):contour.hide()

func dispose() -> void:
	if is_instance_valid(contour):
		contour.hide()
		contour.queue_free()
	hide()
	queue_free()

func _draw_specific_glyph(id:String,c:Vector2) -> void:
	match id:
		"GHOST":
			var ghost:=PackedVector2Array([c+Vector2(-7,6),c+Vector2(-7,-3),c+Vector2(-4,-7),c+Vector2(3,-7),c+Vector2(7,-3),c+Vector2(7,6),c+Vector2(3,3),c,c+Vector2(-3,3)])
			draw_colored_polygon(ghost,Color("#dce8ff"))
			draw_circle(c+Vector2(-2.2,-2.5),1.0,Color("#514462"))
			draw_circle(c+Vector2(2.2,-2.5),1.0,Color("#514462"))
		"MAGNET":
			draw_arc(c+Vector2(0,-1),5.2,0.0,PI,24,Color("#f5a5bf"),3.7,true)
			draw_line(c+Vector2(-5.2,-1),c+Vector2(-5.2,-7),Color("#f5a5bf"),4.0,true)
			draw_line(c+Vector2(5.2,-1),c+Vector2(5.2,-7),Color("#a1dfff"),4.0,true)
		"ROOTS":
			draw_polyline(PackedVector2Array([c+Vector2(0,-8),c+Vector2(0,0),c+Vector2(-7,6)]),Color("#9fe1af"),2.0,true)
			draw_polyline(PackedVector2Array([c+Vector2(0,0),c+Vector2(6,5),c+Vector2(7,8)]),Color("#9fe1af"),2.0,true)
			draw_line(c,c+Vector2(0,8),Color("#9fe1af"),2.0,true)

func _draw() -> void:
	var r:=badge_radius
	var pitch:=r*2.0+4.0
	for i in states.size():
		var row:=floori(float(i)/4.0)
		var columns:=mini(4,states.size()-row*4)
		var c:=Vector2((float(i%4)-float(columns-1)/2.0)*pitch,-row*pitch)
		draw_circle(c+Vector2(0,1.4),r+1.6,Color("#37214465"),true,-1,true)
		draw_circle(c,r,Color("#43304fef"),true,-1,true)
		draw_arc(c,r,0.0,TAU,48,Color("#f9f8ff"),1.8,true)
		var icon:=_texture(states[i])
		if is_instance_valid(icon):
			var fit:=r*1.55/maxf(icon.get_width(),icon.get_height())
			var dim:=icon.get_size()*fit
			draw_texture_rect(icon,Rect2(c-dim*.5,dim),false)
		else:_draw_specific_glyph(states[i],c)
		if states[i]=="REGEN":
			var plus:=c+Vector2(6,-6)
			draw_line(plus-Vector2(2.5,0),plus+Vector2(2.5,0),Color.WHITE,1.7,true)
			draw_line(plus-Vector2(0,2.5),plus+Vector2(0,2.5),Color.WHITE,1.7,true)
		# Distinguish opposite size and time states using a simple directional
		# sign on the existing glyph, not a second floating UI element.
		if states[i] in ["SHRINK","GROW","TITAN","COSMO","TEMPO_FAST","TEMPO_SLOW"]:
			var fast:=states[i] in ["GROW","TITAN","TEMPO_FAST"]
			var p:=c+Vector2(6.5,5.5)
			var direction:float=-1.0 if fast else 1.0
			draw_line(p-Vector2(0,3.8)*direction,p+Vector2(0,3.8)*direction,Color.WHITE,1.6,true)
			draw_polyline(PackedVector2Array([p+Vector2(-2.8,-1.0)*direction,p+Vector2(0,3.8)*direction,p+Vector2(2.8,-1.0)*direction]),Color.WHITE,1.6,true)
