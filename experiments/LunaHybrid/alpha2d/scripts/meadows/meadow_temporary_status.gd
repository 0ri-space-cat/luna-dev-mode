extends Node2D
## Derived presentation only: a thin white spectral contour and one compact
## badge per actually active timed effect. No new timers or saved properties.
const Contour=preload("res://alpha2d/scripts/meadows/meadow_target_preview.gd")
const Properties=preload("res://alpha2d/ui/meadows_slice/meadow_scanner_properties.gd")
const YukiIcons=preload("res://alpha2d/scripts/meadows/yuki_icons.gd")
const HEART=preload("res://alpha2d/assets/meadows_slice/ui/vitals/icons/health.webp")
const ENERGY=preload("res://alpha2d/assets/meadows_slice/ui/vitals/icons/stamina.webp")
const FIRE=preload("res://alpha2d/assets/meadows_slice/ui/spells/fire.svg")
var _icons:=YukiIcons.new()
static var _trimmed:Dictionary={}
var contour:Contour
var states:Array[String]=[]
var badge_radius:=14.0
var local_badge_center:=Vector2.ZERO
# A consistent color language across properties and body potion states.
# Hue belongs to the effect, not to the carrier or to the source instrument.
const BADGE_TINTS:Dictionary={
	"STOMP":"#ffbd83","REGEN":"#ffb9d1","REGENERATION":"#ffb9d1","FLY":"#b3e4fc","SWIM":"#74dedb",
	"SLOW_FALL":"#d6c1fc","BOUNCY_BACK":"#a8edca","GLOW":"#fff19c",
	"SHADOW":"#c3b9dd","SEEKER":"#c9dd91","CALL_FOR_HELP":"#f8c7a2",
	"CHAMELEON":"#b5eadc","SLIDE":"#b9d8f7","PARALYSIS":"#f4d78d",
	"STRONG_HUG":"#f5bbcf","TURNING_RED":"#ffafad","DUPLICATE":"#cad1ff",
	"CLAW_GRIP":"#ffaab7","INK_CLOUD":"#b6b5e5","CRYSTAL_ARMOR":"#aee5ed",
	"AFTERIMAGE":"#bdbcf4","TIME_JUMP":"#ccb5ed","FROM_ASHES":"#ffc598",
	"WINGS":"#dde7ff","FAIRY_MAGIC":"#efd3ff","PERCEPTION_FILTER":"#d5e0e9",
	"WATER_BUBBLE":"#9de2f3","GUST":"#d3eed5","FIRE_BREATH":"#ffb19a",
	"STONE_BIND":"#d7c5ad","FROST":"#c1ecff","ELECTRICITY":"#ffe792",
	"ABSORPTION":"#d1b3df","STICKY_TONGUE":"#f5b2bf","WEB":"#e7d5f8",
	"ECHOLOCATION":"#bae2de","WATER_STREAM":"#a8d6ff","STAR_BRIDGE":"#c5caff",
	"JET":"#ffc2a3","STONE":"#e8cdb5","TITAN":"#f9b9a2",
	"TEMPO_FAST":"#ffe0a2","TEMPO_SLOW":"#c5d3fb","ENERGY":"#fce5a0",
	"GHOST":"#dee5fc","ROOTS":"#c1e39b","MAGNET":"#e9b9d8","ANGEL_AURA":"#f4d9f9",
	"GROW":"#d1eba9","SHRINK":"#c4b8fa","COSMO":"#e3c2f6",
}

static func badge_tint(id:String) -> Color:return Color(BADGE_TINTS.get(id,"#ddd0f1"))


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
		"PARALYSIS":body.paralysis_remaining if body.get_parameter("alive") else 0.0,
		"TURNING_RED":body.turning_red_remaining if body.turning_red_factor>1.0 and body.get_parameter("alive") else 0.0,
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
	contour.present_spectral(art,body.body_size)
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
		var tint:=badge_tint(states[i])
		draw_circle(c+Vector2(0,1.4),r+1.4,Color("#5a3d7460"),true,-1,true)
		draw_circle(c,r,tint,true,-1,true)
		draw_circle(c-Vector2(0,r*.17),r*.78,tint.lightened(.21),true,-1,true)
		draw_arc(c,r,0.0,TAU,48,tint.darkened(.37),1.2,true)
		draw_arc(c,r-1.6,-2.62,-.54,24,Color("#ffffffd9"),1.3,true)
		var icon:=_texture(states[i])
		if is_instance_valid(icon):
			var fit:=r*1.55/maxf(icon.get_width(),icon.get_height())
			var dim:=icon.get_size()*fit
			draw_texture_rect(icon,Rect2(c-dim*.5,dim),false)
		else:_draw_specific_glyph(states[i],c)
		if states[i]=="REGEN":
			var plus:=c+Vector2(6,-6)
			draw_line(plus-Vector2(2.5,0),plus+Vector2(2.5,0),Color("#a43b71"),1.7,true)
			draw_line(plus-Vector2(0,2.5),plus+Vector2(0,2.5),Color("#a43b71"),1.7,true)
		# Distinguish opposite size and time states using a simple directional
		# sign on the existing glyph, not a second floating UI element.
		if states[i] in ["SHRINK","GROW","TITAN","COSMO","TEMPO_FAST","TEMPO_SLOW"]:
			var fast:=states[i] in ["GROW","TITAN","TEMPO_FAST"]
			var p:=c+Vector2(6.5,5.5)
			var direction:float=-1.0 if fast else 1.0
			draw_line(p-Vector2(0,3.8)*direction,p+Vector2(0,3.8)*direction,Color("#684b87"),1.6,true)
			draw_polyline(PackedVector2Array([p+Vector2(-2.8,-1.0)*direction,p+Vector2(0,3.8)*direction,p+Vector2(2.8,-1.0)*direction]),Color("#684b87"),1.6,true)
