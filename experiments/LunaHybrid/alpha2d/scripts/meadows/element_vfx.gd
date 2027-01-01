extends Node2D
## Visual-only. The caller supplies phases, actual flight/contact and optional
## world-space target contour. Nothing here changes mana, thermal state or bodies.
enum Element { FIRE, ICE, BOLT, WIND, WATER, LOVE=12 }
const INK := Color("#4c2456")
const MAGENTA := Color("#d33f8c")
const ORANGE := Color("#ff8449")
const HONEY := Color("#ffd15f")
const WHITE_HOT := Color("#fff9d2")
const MINT := Color("#75ddbd")
const MILK := Color("#e8ffe9")
const ICE_DARK := Color("#5766ae")
const ICE_A := Color("#7ae8f0")
const ICE_B := Color("#8499f7")
const ICE_C := Color("#d4afff")
const BOLT_EDGE := Color("#8d52c9")
const BOLT_GOLD := Color("#ffdf51")
const SAMPLES := 28
const SHORT_BANK:="res://alpha2d/assets/meadows_slice/fx/wand_projectiles/"
const WIND_BANK:="res://alpha2d/assets/meadows_slice/fx/wand_wind/"
const ICE_STORM_BANK:="res://alpha2d/assets/meadows_slice/fx/wand_ice_storm/"
const ICE_STORM_COUNT:=30
const ICE_CHANNEL_BANK:="res://alpha2d/assets/meadows_slice/fx/wand_ice_channel/"
const FIRE_CHANNEL_BANK:="res://alpha2d/assets/meadows_slice/fx/wand_fire_channel/"
const FIRE_ROUND_BANK:=FIRE_CHANNEL_BANK+"rounded/"
const BOLT_CHANNEL_BANK:="res://alpha2d/assets/meadows_slice/fx/wand_bolt_channel/"
const FIRE_SMOKE_COUNT:=12
const LOVE_CHANNEL_BANK:="res://alpha2d/assets/meadows_slice/fx/love_spell/"
const LoveArt=preload("res://alpha2d/scripts/meadows/meadow_love_spell_art.gd")

# Creature casts share the palette with the wand but fit the emitting body.
var emitter_scale:=0.0
var element: int
var start := Vector2.ZERO
var contact := Vector2.ZERO
var lane := Vector2.RIGHT
var charge := 0.0
var flight := 0.0
var impact := -1.0 # seconds since confirmed contact; negative during flight
var drawable := false
var hit := true
var target_outline := PackedVector2Array() # optional and already projected
var target_ground := Vector2.ZERO
var _live_reach := INF
var _root := Vector2.ZERO
var _small_contact := false
var _frozen_shell := false
var _channel:=false
var _channel_age:=0.0
var _crystal_shell:=false
var _crystal_bounds:=Rect2()
var _shell_width := 0.0
var _shell_remaining := 0.0
var _short_sprite:Sprite2D
var _short_bank:Dictionary={}
var _short_cels:Dictionary={}
var short_frame:=-1
var _wind_sprite:Sprite2D
var _wind_cels:Array[Texture2D]=[]
var _wind_anchors:Array[Vector2]=[]
var _wind_fps:=12.0
var _wind_half_height:=0.0
var wind_frame:=-1
var _wind_clip_point:=Vector2.ZERO
var _wind_clip_direction:=Vector2.RIGHT
var _wind_visual_end:=Vector2.INF
var _ice_storm_textures:Array[Texture2D]=[]
var _ice_storm_kinds:Array[String]=[]
var _ice_storm_sprites:Array[Sprite2D]=[]
var _ice_storm_material:ShaderMaterial
var _ice_storm_active:=false
var _ice_storm_clip_point:=Vector2.ZERO
var _ice_storm_clip_direction:=Vector2.RIGHT
var _ice_storm_visual_end:=Vector2.INF
# General registered whole-cel bank for a held wand ray; no pool on
# creatures or short projectile/impact renderers.
var _held_art_sprite:Sprite2D
var _held_art_banks:Dictionary={}
var held_art_frame:=-1
var held_art_kind:=-1
var _held_art_clip_point:=Vector2.ZERO
var _held_art_clip_direction:=Vector2.RIGHT
var _held_art_visual_end:=Vector2.INF
var _fire_smoke_textures:Array[Texture2D]=[]
var _fire_smoke_sprites:Array[Sprite2D]=[]
var _fire_smoke_active:=false
var _love_art:Node2D



func present(kind: int, from: Vector2, to: Vector2, windup: float,
		progress: float, impact_time: float, landed: bool = true,keep_storm:=false,keep_held_art:=false) -> void:
	element = kind
	if is_instance_valid(_love_art):_love_art.clear()
	_hide_short_sprite()
	_hide_wind_sprite()
	if not keep_storm:_hide_ice_storm()
	if not keep_held_art:_hide_held_art()
	_channel=false
	_frozen_shell = false
	_crystal_shell=false
	_live_reach = INF
	_small_contact = false
	start = from
	contact = to
	lane = from.direction_to(to) if from.distance_to(to)>0.01 else Vector2.RIGHT
	charge = clampf(windup,0.,1.)
	flight = clampf(progress,0.,1.)
	impact = impact_time
	hit = landed
	drawable = true
	queue_redraw()

# Live motion supplies the already projected head and tangent. Flight age
# animates the flame profile; it does not interpolate a synthetic position.
func present_projectile(kind: int, muzzle: Vector2, head: Vector2, heading: Vector2, age: float, authored_short:=false) -> void:
	present(kind, head, head, 0.0, age, -1.0)
	_root = muzzle
	_live_reach = head.distance_to(muzzle)
	if not heading.is_zero_approx():
		lane = heading.normalized()
	if authored_short:_present_short_sprite(kind,head,age)

# A short spell has authored, compact cels, unlike a sustained channel.
# Preload only in Luna's wand effect, not on every frozen or burning body.
func preload_short_projectiles()->void:
	if is_instance_valid(_short_sprite):return
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(SHORT_BANK+"manifest.json"))
	if not data is Dictionary:return
	for key:String in data.get("banks",{}):
		var row:Variant=data.banks[key]
		if not row is Dictionary or not row.get("frames",[]) is Array or row.frames.size()!=3:continue
		if float(row.get("drawn_width",0.0))<=0.0 or float(row.get("world_width",0.0))<=0.0:continue
		var art:Array[Texture2D]=[]
		var good:=true
		for cel:Variant in row.frames:
			if not cel is Dictionary or not cel.get("head",[]) is Array or cel.head.size()!=2:
				good=false
				break
			var tex:=load(SHORT_BANK+str(cel.get("file",""))) as Texture2D
			if tex==null:
				good=false
				break
			art.append(tex)
		if good:
			_short_bank[key]=row
			_short_cels[key]=art
	_short_sprite=Sprite2D.new()
	_short_sprite.centered=false
	_short_sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var material:=ShaderMaterial.new()
	material.shader=preload("res://alpha2d/assets/meadows_slice/fx/native_world_sampling.gdshader")
	_short_sprite.material=material
	add_child(_short_sprite)
	_short_sprite.hide()

func _hide_short_sprite()->void:
	if is_instance_valid(_short_sprite):_short_sprite.hide()
	short_frame=-1

func _present_short_sprite(kind:int,head:Vector2,age:float)->void:
	var key:=str(kind)
	if not is_instance_valid(_short_sprite) or not _short_bank.has(key) or _live_reach<=1.0:return
	var row:Dictionary=_short_bank[key]
	var slot:=posmod(floori(age*7.0),3)
	var cel:Dictionary=row.frames[slot]
	var anchor:=Vector2(float(cel.head[0]),float(cel.head[1]))
	# The leading artwork point is the true projectile head. At ignition,
	# the tail cannot extend back through the wizard or ahead through a wall.
	var f:=minf(float(row.world_width)/float(row.drawn_width),_live_reach/maxf(anchor.x,1.0))
	_short_sprite.texture=_short_cels[key][slot]
	_short_sprite.position=head
	_short_sprite.rotation=lane.angle()
	_short_sprite.offset=-anchor
	_short_sprite.scale=Vector2.ONE*f
	short_frame=slot
	_short_sprite.show()
	queue_redraw()

# The drawn vortex is only loaded by the two wand renderers. Creature
# emissions, elemental armor and legacy effects retain their own art.
func preload_wind_cels()->void:
	if is_instance_valid(_wind_sprite):return
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(WIND_BANK+"manifest.json"))
	if not data is Dictionary or data.get("version")!=1 or not data.get("frames",[]) is Array or data.frames.size()!=4:return
	var half:=float(data.get("half_height",0.))
	var fps:=float(data.get("fps",0.))
	if not is_finite(half) or half<=0. or not is_finite(fps) or fps<=0. or fps>60.:return
	for row:Variant in data.frames:
		if not row is Dictionary:
			_wind_cels.clear();_wind_anchors.clear()
			return
		var art:=load(WIND_BANK+str(row.get("file",""))) as Texture2D
		var anchor:=Vector2(float(row.get("anchor_x",-1.)),float(row.get("anchor_y",-1.)))
		if art==null or not anchor.is_finite() or anchor.x<0. or anchor.y<0. or anchor.x>=art.get_width() or anchor.y>=art.get_height() or half+.01<maxf(anchor.y,art.get_height()-anchor.y):
			_wind_cels.clear();_wind_anchors.clear()
			return
		if row.get("width")!=art.get_width() or row.get("height")!=art.get_height():
			_wind_cels.clear();_wind_anchors.clear()
			return
		_wind_cels.append(art)
		_wind_anchors.append(anchor)
	_wind_fps=fps
	_wind_half_height=half
	_wind_sprite=Sprite2D.new()
	_wind_sprite.name="DrawnWind"
	_wind_sprite.centered=false
	_wind_sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var material:=ShaderMaterial.new()
	material.shader=preload("res://alpha2d/assets/meadows_slice/fx/wand_wind_sampling.gdshader")
	_wind_sprite.material=material
	add_child(_wind_sprite)
	_wind_sprite.hide()

func _hide_wind_sprite()->void:
	if is_instance_valid(_wind_sprite):_wind_sprite.hide()
	wind_frame=-1
	_wind_visual_end=Vector2.INF

# The visual root is the actual registered wand tip. The generated cel's
# far edge never advances beyond the live projected collision endpoint.
# A wall closer than that tip must not create a backwards blowing cone.
func _held_straight_endpoint(muzzle:Vector2,endpoint:Vector2,physical_origin:Vector2,proposed:Vector2)->Vector2:
	var physical_axis:=physical_origin.direction_to(endpoint)
	var axis:=proposed.normalized() if proposed.length_squared()>.01 else physical_axis
	var alignment:=axis.dot(physical_axis)
	if alignment<.35:
		axis=physical_axis
		alignment=1.
	return muzzle+axis*maxf(0.,(endpoint-muzzle).dot(physical_axis)/alignment)

func present_wand_wind(muzzle:Vector2,endpoint:Vector2,physical_origin:Vector2,progress:float,age:float,sustained:=false,aim_axis:=Vector2.ZERO)->void:
	present(Element.WIND,muzzle,endpoint,0.,1. if sustained else progress,-1. if sustained else age)
	if sustained:
		_channel=true
		_channel_age=age
	var ray:=endpoint-physical_origin
	var forward_axis:=ray.normalized()
	var forward:float=(endpoint-muzzle).dot(forward_axis)
	if ray.length_squared()<=.01 or forward<=1.:
		drawable=false
		queue_redraw()
		return
	if not is_instance_valid(_wind_sprite):return
	# A floor-level impulse is low for collision, not a string falling
	# down from the horizontal wand. Depict the upper volume of its
	# flowing air: begin in the actual force direction, descend gently
	# toward the affected layer, and end on the same physical stop plane.
	# In particular, a close wall shortens the tube instead of producing
	# a nearly vertical dangling vortex. Contact remains the real ray end.
	var straight_end:=muzzle+forward_axis*forward
	var elevation_correction:Vector2=(endpoint-straight_end).limit_length(forward*.38)
	_wind_visual_end=_held_straight_endpoint(muzzle,endpoint,physical_origin,aim_axis) if sustained else straight_end+elevation_correction
	var span:=_wind_visual_end-muzzle
	lane=span.normalized()
	var growth:=smoothstep(0.,.13,age) if sustained else clampf(progress,0.,1.)
	var visible_span:=span.length()*growth
	var life:=1. if sustained else 1.-smoothstep(0.,.40,age)
	if visible_span<=1. or life<=.001:
		drawable=false
		queue_redraw()
		return
	var frame:=posmod(floori(maxf(age,0.)*_wind_fps),_wind_cels.size())
	var art:=_wind_cels[frame]
	var anchor:=_wind_anchors[frame]
	_wind_sprite.texture=art
	_wind_sprite.position=muzzle
	_wind_sprite.rotation=span.angle()
	_wind_sprite.offset=-anchor
	# Use the actual force reach to set the width of the moving air,
	# bounded by the remaining distance from the tip. It is not a skinny
	# beam or a wide stationary sail when obstructed at short range.
	var half_width:=minf(minf(ray.length()*.19,42.),forward*.38)*growth
	_wind_sprite.scale=Vector2(visible_span/maxf(1.,art.get_width()-anchor.x),half_width/_wind_half_height)
	_wind_sprite.modulate=Color(1.,1.,1.,life*.84)
	# The pictured tube is tapered around the tip-to-end diagonal, while
	# obstruction is measured along the actual projected force ray.
	_wind_clip_point=to_global(endpoint)
	_wind_clip_direction=to_global(physical_origin).direction_to(_wind_clip_point)
	var material:=_wind_sprite.material as ShaderMaterial
	material.set_shader_parameter("wind_clip_point",_wind_clip_point)
	material.set_shader_parameter("wind_clip_direction",_wind_clip_direction)
	wind_frame=frame
	_wind_sprite.show()
	queue_redraw()

# Sustained ice is hand-painted snow and crystal particles, not repeated
# copies of the short ice dart. Its pool exists only on Luna's held cast.
func _ice_particle_index(slot:int)->int:
	return 5 if slot%7==0 else slot%6

func preload_ice_storm()->void:
	if not _ice_storm_sprites.is_empty():return
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(ICE_STORM_BANK+"manifest.json"))
	if not data is Dictionary or data.get("version")!=1 or not data.get("particles",[]) is Array or data.particles.size()!=6:return
	for row:Variant in data.particles:
		if not row is Dictionary or row.get("kind") not in ["flake","shard"]:
			_ice_storm_textures.clear();_ice_storm_kinds.clear()
			return
		var art:=load(ICE_STORM_BANK+str(row.get("file",""))) as Texture2D
		if art==null or row.get("width")!=art.get_width() or row.get("height")!=art.get_height():
			_ice_storm_textures.clear();_ice_storm_kinds.clear()
			return
		_ice_storm_textures.append(art)
		_ice_storm_kinds.append(row.kind)
	# Same physical forward-plane clipping as the directed air volume,
	# independent shader instance since wind and frost can have other aims.
	_ice_storm_material=ShaderMaterial.new()
	_ice_storm_material.shader=preload("res://alpha2d/assets/meadows_slice/fx/wand_wind_sampling.gdshader")
	for index in ICE_STORM_COUNT:
		var particle:=Sprite2D.new()
		particle.name="DrawnFrost_%d"%index
		particle.texture=_ice_storm_textures[_ice_particle_index(index)]
		particle.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		particle.material=_ice_storm_material
		add_child(particle)
		particle.hide()
		_ice_storm_sprites.append(particle)

func _hide_ice_storm()->void:
	if not _ice_storm_active:return
	for particle in _ice_storm_sprites:particle.hide()
	_ice_storm_active=false
	_ice_storm_visual_end=Vector2.INF

func present_wand_ice_storm(muzzle:Vector2,endpoint:Vector2,physical_origin:Vector2,age:float,aim_axis:=Vector2.ZERO)->void:
	# A complete drawn snowstorm cel gives the held spell a continuous
	# silhouette. Independently transported flakes and shards supply
	# motion, not the entire mass of the storm.
	var drawn:=_held_art_banks.has(Element.ICE)
	if drawn:
		present_wand_held_art(Element.ICE,muzzle,endpoint,physical_origin,age,aim_axis,true)
		if not drawable:
			_hide_ice_storm()
			return
	else:
		present(Element.ICE,muzzle,endpoint,0.,1.,-1.,true,true)
		_channel=true
		_channel_age=age
	if _ice_storm_sprites.is_empty():return
	var ray:=endpoint-physical_origin
	var axis:=ray.normalized()
	var forward:float=(endpoint-muzzle).dot(axis)
	if ray.length_squared()<=.01 or forward<=1.:
		_hide_ice_storm()
		drawable=false
		queue_redraw()
		return
	var growth:=smoothstep(0.,.13 if drawn else .16,age)
	_ice_storm_visual_end=_held_art_visual_end if drawn else _held_straight_endpoint(muzzle,endpoint,physical_origin,aim_axis)
	lane=muzzle.direction_to(_ice_storm_visual_end)
	var span:=muzzle.distance_to(_ice_storm_visual_end)*growth
	# Widen transverse to the actual force axis, not the slightly
	# lowered visual spine; even particle centres must stay on the
	# near side before the shader clips their outer crystal pixels.
	var normal:=Vector2(-lane.y,lane.x)
	var width:=minf(minf(ray.length()*(.23 if drawn else .18),48. if drawn else 38.),forward*.40)*growth
	_ice_storm_clip_point=to_global(endpoint)
	_ice_storm_clip_direction=to_global(physical_origin).direction_to(_ice_storm_clip_point)
	_ice_storm_material.set_shader_parameter("wind_clip_point",_ice_storm_clip_point)
	_ice_storm_material.set_shader_parameter("wind_clip_direction",_ice_storm_clip_direction)
	_ice_storm_active=true
	for i in ICE_STORM_COUNT:
		var particle:=_ice_storm_sprites[i]
		var index:=_ice_particle_index(i)
		var flake:=_ice_storm_kinds[index]=="flake"
		# Low-discrepancy phase spacing: independently drifting crystals
		# stream out from the wand, with no global randomness or state save.
		var u:=fposmod(age*2.45+float(i)/float(ICE_STORM_COUNT)+.017*sin(i*7.3),1.)
		# With the complete core, these independent bits skim its edge
		# and leave the large crystal silhouettes legible.
		var envelope:=u*width
		var wobble:=sin(age*10.+float(i)*4.3+u*5.0)
		var side:=1. if i%2==0 else -1.
		var transverse:=((.63*side+.37*wobble) if drawn else wobble)*envelope
		var center:=muzzle+lane*(span*u)+normal*transverse
		# Transverse drift is measured around the visible ray; keep
		# centers on the real unblocked side of its physical stop-plane.
		center-=axis*maxf(0.,(center-endpoint).dot(axis))
		var diameter:float=(30.+float(i%3)*3. if index==5 else (18.+float(i%4)*2.4 if flake else 17.+float(i%4)*2.9))
		diameter=minf(diameter*growth*(.80+.20*u)*(.68 if drawn else 1.),minf(2.*span*u,forward*.55))
		var fade:=smoothstep(0.,.10,u)*(1.-smoothstep(.84,1.,u))*growth
		if diameter<1. or fade<.025:
			particle.hide()
			continue
		particle.position=center
		particle.rotation=age*(3.4 if i%2==0 else -2.6)+float(i)*.7 if flake else lane.angle()+wobble*.46
		particle.scale=Vector2.ONE*diameter/maxf(particle.texture.get_width(),particle.texture.get_height())
		particle.modulate=Color(1.,1.,1.,fade*(.77 if drawn else .98))
		particle.z_index=1 if drawn else 0
		particle.show()
	queue_redraw()

# Whole-cel held art is opt-in for the actual wand. The generic
# procedural channel remains available to other renderers/fallbacks.
func preload_held_art(kind:int,folder:String)->void:
	if _held_art_banks.has(kind):return
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(folder+"manifest.json"))
	if not data is Dictionary or data.get("version")!=1 or not data.get("frames",[]) is Array or data.frames.size()!=4:return
	var half:=float(data.get("half_height",0.))
	var fps:=float(data.get("fps",0.))
	var ratio:=float(data.get("width_ratio",0.))
	var cap:=float(data.get("width_cap",0.))
	var forward_width:=float(data.get("forward_width",0.))
	var sag:=float(data.get("sag",0.))
	if not is_finite(half) or half<=0. or not is_finite(fps) or fps<=0. or fps>60.:return
	if not is_finite(ratio) or ratio<=0. or ratio>1. or not is_finite(cap) or cap<=0. or cap>140.:return
	if not is_finite(forward_width) or forward_width<=0. or forward_width>1. or not is_finite(sag) or sag<0. or sag>1.:return
	var cels:Array[Texture2D]=[]
	var anchors:Array[Vector2]=[]
	var ends:Array[Vector2]=[]
	for row:Variant in data.frames:
		if not row is Dictionary:return
		var art:=load(folder+str(row.get("file",""))) as Texture2D
		var anchor:=Vector2(float(row.get("anchor_x",-1.)),float(row.get("anchor_y",-1.)))
		if art==null or not anchor.is_finite() or anchor.x<0. or anchor.y<0. or anchor.x>=art.get_width() or anchor.y>=art.get_height():return
		if row.get("width")!=art.get_width() or row.get("height")!=art.get_height() or half+.01<maxf(anchor.y,art.get_height()-anchor.y):return
		# A flame volume may register just its horizontal leading edge,
		# but a drawn lightning arc registers both actual painted tips.
		var end:=Vector2(float(row.get("end_x",art.get_width())),float(row.get("end_y",anchor.y)))
		if not end.is_finite() or end.x<=anchor.x or end.x>art.get_width() or end.y<0. or end.y>=art.get_height():return
		cels.append(art)
		anchors.append(anchor)
		ends.append(end)
	_held_art_banks[kind]={"cels":cels,"anchors":anchors,"ends":ends,"half":half,"fps":fps,"ratio":ratio,"cap":cap,"forward_width":forward_width,"sag":sag}
	if not is_instance_valid(_held_art_sprite):
		_held_art_sprite=Sprite2D.new()
		_held_art_sprite.name="DrawnHeldChannel"
		_held_art_sprite.centered=false
		_held_art_sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		var material:=ShaderMaterial.new()
		material.shader=preload("res://alpha2d/assets/meadows_slice/fx/wand_wind_sampling.gdshader")
		_held_art_sprite.material=material
		add_child(_held_art_sprite)
		_held_art_sprite.hide()

# Independently drawn, subdued curling smoke, only behind the held
# flame. The spark/thermal state and short fire stay unchanged.
func preload_fire_smoke()->void:
	if not _fire_smoke_sprites.is_empty() or not is_instance_valid(_held_art_sprite):return
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(FIRE_CHANNEL_BANK+"smoke.json"))
	if not data is Dictionary or data.get("version")!=1 or not data.get("particles",[]) is Array or data.particles.size()!=4:return
	for row:Variant in data.particles:
		if not row is Dictionary:
			_fire_smoke_textures.clear()
			return
		var art:=load(FIRE_CHANNEL_BANK+str(row.get("file",""))) as Texture2D
		if art==null or row.get("width")!=art.get_width() or row.get("height")!=art.get_height():
			_fire_smoke_textures.clear()
			return
		_fire_smoke_textures.append(art)
	for index in FIRE_SMOKE_COUNT:
		var particle:=Sprite2D.new()
		particle.name="DrawnFireSmoke_%d"%index
		particle.texture=_fire_smoke_textures[index%_fire_smoke_textures.size()]
		particle.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		particle.material=_held_art_sprite.material
		# Behind the painted fire, with the same physical stop plane.
		particle.z_index=-1
		add_child(particle)
		particle.hide()
		_fire_smoke_sprites.append(particle)

func _hide_fire_smoke()->void:
	if not _fire_smoke_active:return
	for particle in _fire_smoke_sprites:particle.hide()
	_fire_smoke_active=false

func _present_fire_smoke(muzzle:Vector2,endpoint:Vector2,axis:Vector2,visible_span:float,forward:float,growth:float,age:float)->void:
	if _fire_smoke_sprites.is_empty():return
	_fire_smoke_active=true
	var normal:=Vector2(-lane.y,lane.x)
	var reach_scale:=clampf(forward/120.,0.,1.)
	for i in FIRE_SMOKE_COUNT:
		var particle:=_fire_smoke_sprites[i]
		var u:=fposmod(age*1.45+float(i)/float(FIRE_SMOKE_COUNT)+.019*sin(i*5.7),1.)
		var fade:=smoothstep(.10,.30,u)*(1.-smoothstep(.70,1.,u))*growth
		var diameter:=minf((26.+64.*u)*growth,minf(forward*.72,2.*visible_span*u))
		if diameter<1. or fade<.025:
			particle.hide()
			continue
		# Smoke drifts upward while the sides roll around the true stream.
		# Keep the entire rolling lobe mostly inside the stop plane,
		# not a stack of abruptly chopped smoke rectangles. The exact
		# shader clip is still a safety net for the irregular edge.
		var side:=1. if i%2==0 else -1.
		var wobble:=sin(age*7.0+i*4.1)
		var center:=muzzle+lane*(visible_span*u)+normal*(side*(6.+24.*u)+wobble*6.)*growth*reach_scale+Vector2(0.,-19.*u*growth*reach_scale)
		center-=axis*maxf(0.,(center-endpoint).dot(axis)+diameter*.58)
		particle.position=center
		particle.rotation=lane.angle()+wobble*.46+side*u*.30
		particle.scale=Vector2.ONE*diameter/maxf(particle.texture.get_width(),particle.texture.get_height())
		particle.modulate=Color(1.,1.,1.,fade*.85)
		particle.show()

func _hide_held_art()->void:
	_hide_fire_smoke()
	if is_instance_valid(_held_art_sprite):_held_art_sprite.hide()
	held_art_frame=-1
	held_art_kind=-1
	_held_art_visual_end=Vector2.INF

func present_wand_held_art(kind:int,muzzle:Vector2,endpoint:Vector2,physical_origin:Vector2,age:float,aim_axis:=Vector2.ZERO,keep_storm:=false)->void:
	if not _held_art_banks.has(kind):
		present_channel(kind,muzzle,endpoint,age)
		return
	present(kind,muzzle,endpoint,0.,1.,-1.,true,keep_storm,true)
	_channel=true
	_channel_age=age
	var ray:=endpoint-physical_origin
	var axis:=ray.normalized()
	var forward:float=(endpoint-muzzle).dot(axis)
	if ray.length_squared()<=.01 or forward<=1.:
		_hide_held_art()
		drawable=false
		queue_redraw()
		return
	var bank:Dictionary=_held_art_banks[kind]
	# Straight projected stream from the registered wand tip. The
	# collision stop-plane remains exact even at a diagonal elevation.
	_held_art_visual_end=_held_straight_endpoint(muzzle,endpoint,physical_origin,aim_axis)
	var span:=_held_art_visual_end-muzzle
	lane=span.normalized()
	var growth:=smoothstep(0.,.13,age)
	var visible_span:=span.length()*growth
	if visible_span<=1.:
		_hide_held_art()
		drawable=false
		queue_redraw()
		return
	var frame:=posmod(floori(maxf(age,0.)*float(bank.fps)),bank.cels.size())
	var art:Texture2D=bank.cels[frame]
	var anchor:Vector2=bank.anchors[frame]
	var half_width:=minf(minf(ray.length()*float(bank.ratio),float(bank.cap)),forward*float(bank.forward_width))*growth
	var local_delta:Vector2=bank.ends[frame]-anchor
	var sy:=half_width/float(bank.half)
	var dy:=local_delta.y*sy
	# Both endpoints remain registered while the irregular lightning
	# backbone changes. Solve the longitudinal scale after the common
	# transverse scale instead of letting the far tip jump with the cel.
	if absf(dy)>=visible_span:sy*=visible_span*.8/absf(dy);dy=local_delta.y*sy
	var sx:=sqrt(maxf(.0001,visible_span*visible_span-dy*dy))/local_delta.x
	var drawn_axis:=Vector2(local_delta.x*sx,dy)
	_held_art_sprite.texture=art
	_held_art_sprite.position=muzzle
	_held_art_sprite.rotation=span.angle()-drawn_axis.angle()
	_held_art_sprite.offset=-anchor
	_held_art_sprite.scale=Vector2(sx,sy)
	_held_art_clip_point=to_global(endpoint)
	_held_art_clip_direction=to_global(physical_origin).direction_to(_held_art_clip_point)
	var material:=_held_art_sprite.material as ShaderMaterial
	material.set_shader_parameter("wind_clip_point",_held_art_clip_point)
	material.set_shader_parameter("wind_clip_direction",_held_art_clip_direction)
	held_art_kind=kind
	held_art_frame=frame
	_held_art_sprite.show()
	if kind==Element.FIRE:_present_fire_smoke(muzzle,endpoint,axis,visible_span,forward,growth,age)
	else:_hide_fire_smoke()
	queue_redraw()


func preload_love_art()->void:
	if is_instance_valid(_love_art):return
	_love_art=LoveArt.new()
	add_child(_love_art)

func present_love_charge(point:Vector2,progress:float)->void:
	present(Element.LOVE,point,point,progress,0.,-1.)
	if is_instance_valid(_love_art):_love_art.charge(point,progress)

func present_love_projectile(muzzle:Vector2,head:Vector2,heading:Vector2,age:float,which:int)->void:
	present(Element.LOVE,head,head,0.,1.,-1.)
	if is_instance_valid(_love_art):_love_art.projectile(muzzle,head,heading,age,which)

func present_love_impact(point:Vector2,age:float,heading:Vector2,blocked:bool)->void:
	present(Element.LOVE,point,point,0.,1.,age)
	if is_instance_valid(_love_art):_love_art.impact(point,age,heading,blocked)

func present_fire_contact(point: Vector2, seconds: float, ignited: bool) -> void:
	present(Element.FIRE, point, point, 0.0, 1.0, seconds)
	_small_contact = not ignited


func present_frozen_shell(base: Vector2, shape: PackedVector2Array, width: float, age: float, remaining: float) -> void:
	_hide_short_sprite()
	_hide_wind_sprite()
	_hide_ice_storm()
	_hide_held_art()
	_frozen_shell = true
	_crystal_shell=false
	target_ground = base
	target_outline = shape
	_shell_width = width
	_shell_remaining = remaining
	impact = age
	drawable = true
	queue_redraw()


# Crystalline armor follows the existing cel bounds, with independent facets;
# unlike a frozen statue it neither tints nor covers the full creature.
func present_crystal_shell(bounds:Rect2,age:float,remaining:float)->void:
	_hide_short_sprite()
	_hide_wind_sprite()
	_hide_ice_storm()
	_hide_held_art()
	_crystal_shell=true
	_frozen_shell=false
	_crystal_bounds=bounds
	impact=age
	_shell_remaining=remaining
	drawable=bounds.has_area()
	queue_redraw()

func _draw_crystal_shell()->void:
	var bounds:=_crystal_bounds
	var grow:=smoothstep(0.0,.13,impact)
	var fade:=smoothstep(0.0,.28,_shell_remaining)
	var amount:=grow*fade
	if amount<=0.0:return
	var width:=bounds.size.x
	var height:=bounds.size.y
	var size:=clampf(minf(width,height)/70.0,.42,3.8)
	# Reuse the same faceted crystal drawing already used by the ice effect.
	# Short outward-facing facets frame the cel while leaving its face visible.
	for i in 4:
		var uv:Vector2=[Vector2(.16,.78),Vector2(.82,.78),Vector2(.04,.54),Vector2(.96,.54)][i]
		var point:=bounds.position+bounds.size*uv
		_crystal(point,(19.0+i%2*4.0)*size*grow,7.0*size*grow,[-.48,.48,-.78,.78][i],i,amount*.82)
	var shine:=1.0-smoothstep(.04,.28,impact)
	if shine>0.0:
		_spark(bounds.get_center()+Vector2(width*.34,-height*.23),10.0*size*shine,Color("#e9ffff",shine))

func present_channel(kind:int,from:Vector2,to:Vector2,age:float)->void:
	present(kind,from,to,0.0,1.0,-1.0)
	_channel=true
	_channel_age=age
	queue_redraw()

func _draw_channel()->void:
	var span:=start.distance_to(contact)
	if span<1.0:return
	var age:=floorf(_channel_age*18.0)/18.0
	var growth:=smoothstep(0.0,.13,_channel_age)
	var basis:=_basis()
	match element:
		Element.FIRE:
			# Larger overlapping tongues, a pale hot core and rolling smoke,
			# with the silhouette carried outward instead of a static cone.
			for i in range(10,0,-1):
				var u:=fposmod(age*2.7+float(i)/10.0,1.0)
				var p:=start.lerp(contact,u*growth)+basis*sin(u*TAU*1.5+i)*u*13.0
				var radius:=(6.0+15.0*u)*growth*(1.0-smoothstep(.78,1.0,u))
				var path:=PackedVector2Array()
				for j in 17:
					var a:=TAU*float(j)/17.0
					var r:=radius*(1.0+.19*sin(a*3.0+age*12.0+i))
					path.append(p+lane*cos(a)*r*1.75+basis*sin(a)*r)
				_poly(path,Color("#d44e62",.86))
				_poly(PackedVector2Array([p-lane*radius,p+basis*radius*.7,p+lane*radius*1.65,p-basis*radius*.72]),ORANGE)
				_disc(p+lane*radius*.10,radius*.68,HONEY)
				_disc(p-lane*radius*.18,radius*.39,WHITE_HOT)
				if u>.66:
					_disc(p+basis*radius*.9,radius*.40,Color("#5f596d",.33))
		Element.BOLT:
			# Quantised irregular facets, branching along a readable backbone.
			var path:=PackedVector2Array([start])
			var widths:=PackedFloat32Array([3.0*growth])
			for i in 12:
				var u:=float(i+1)/12.0
				var offset:=sin(i*7.7+age*37.0)*minf(span*.07,13.0)*sin(PI*u)
				path.append(start.lerp(contact,u*growth)+basis*offset)
				widths.append((3.0+2.7*absf(sin(i*3.1+age*30.0)))*growth)
			var halo:=widths.duplicate()
			for i in halo.size():halo[i]*=2.75
			_ribbon(path,halo,Color(BOLT_EDGE,.27))
			_ribbon(path,widths,Color("#fff6b8",.86))
			for i in widths.size():widths[i]*=.48
			_ribbon(path,widths,Color("#ffffff",.98))
			for i in [3,6,9]:
				var p:=path[i]
				var branch:=PackedVector2Array([p,p+lane*9.+basis*sin(i+age*22.0)*13.,p+lane*19.+basis*sin(i+age*22.0)*21.])
				_stroke(branch,Color("#fff9d8",.8),2.0)
		Element.ICE:
			# Distinct ice shards travel in a widening stream; a few large
			# faceted crystals make the cold visible against bright scenery.
			for i in range(19,-1,-1):
				var u:=fposmod(age*2.2+i*.113,1.0)
				var flutter:=sin(i*4.2+age*8.)
				var p:=start.lerp(contact,u*growth)+basis*flutter*minf(32.,span*.15)*u
				var r:=(4.+float(i%5)*2.1)*growth*(1.0-.65*smoothstep(.76,1.,u))
				_shard(p,lane.rotated(flutter*.29),r,[ICE_A,ICE_B,ICE_C][i%3],.90)
				if i%4==0:_spark(p+basis*5.,r*.68,Color("#f4ffff",.72))
		Element.WIND:
			_wind_cone(contact,age,growth,1.0)

func clear() -> void:
	if is_instance_valid(_love_art):_love_art.clear()
	_hide_short_sprite()
	_hide_wind_sprite()
	_hide_ice_storm()
	_hide_held_art()
	drawable = false
	target_outline.clear()
	queue_redraw()

func _draw() -> void:
	if not drawable:return
	if is_instance_valid(_short_sprite) and _short_sprite.visible:return
	if is_instance_valid(_wind_sprite) and _wind_sprite.visible:return
	if _ice_storm_active:return
	if is_instance_valid(_held_art_sprite) and _held_art_sprite.visible:return
	if _channel:
		_draw_channel()
		return
	if _crystal_shell:
		_draw_crystal_shell()
		return
	if _frozen_shell:
		_draw_frozen_shell()
		return
	var head := start.lerp(contact,flight)
	if emitter_scale>0.0 and flight>0.0:
		if element==Element.WIND:
			_breeze(head)
			return
		if element==Element.ICE and impact>=0.0:
			# The thermal system owns the lasting shell.
			var pulse:=1.0-smoothstep(.0,.22,impact)
			for i in 5:
				var dir:=Vector2.from_angle(i*TAU/5.0+.4)
				_spark(contact+dir*(1.0-pulse)*22.0*emitter_scale,4.5*pulse*emitter_scale,MILK)
			return
		if element in [Element.FIRE,Element.ICE] and impact<0.0:
			_breath(head)
			return
	match element:
		Element.FIRE:_fire(head)
		Element.ICE:_ice(head)
		Element.BOLT:_electric(head)
		Element.WIND:_wind(head)
		Element.WATER:_water_stream(head)

func _basis() -> Vector2:
	return Vector2(-lane.y,lane.x)

func _stroke(a: PackedVector2Array, col: Color, width: float) -> void:
	if a.size()>=2:draw_polyline(a,col,width,true)

func _poly(a: PackedVector2Array,col: Color) -> void:
	if a.size()<3:return
	# Tiny polygons in distant authored spaces lose their area when
	# triangulated in large absolute world coordinates. Draw local
	# geometry at its actual translated position instead.
	if a[0].length_squared()>8192.0*8192.0:
		var origin:=a[0]
		var local:=PackedVector2Array()
		for point in a:local.append(point-origin)
		if Geometry2D.triangulate_polygon(local).is_empty():return
		draw_set_transform(origin)
		draw_colored_polygon(local,col)
		draw_set_transform(Vector2.ZERO)
	else:draw_colored_polygon(a,col)

func _spark(p: Vector2, radius: float, col: Color, angle: float = 0.) -> void:
	if radius<0.7:return
	var a := PackedVector2Array()
	for i in 8:
		a.append(p + Vector2.from_angle(angle+PI*i/4.)*radius*(1. if i%2==0 else .30))
	_poly(a,col)

func _disc(p: Vector2,r: float,c: Color) -> void:
	if r>=0.5:draw_circle(p,r,c,true,-1,true)

func _ribbon(a: PackedVector2Array, sizes: PackedFloat32Array, col: Color) -> void:
	if a.size()<2:return
	var p := PackedVector2Array()
	var q := PackedVector2Array()
	for i in a.size():
		var tangent := a[maxi(0,i-1)].direction_to(a[mini(a.size()-1,i+1)])
		var normal := Vector2(-tangent.y,tangent.x)
		p.append(a[i]+normal*sizes[i])
		q.append(a[i]-normal*sizes[i])
	# Use a triangle strip rather than trying to triangulate a twisting outline.
	var tint := PackedColorArray([col])
	for i in range(1,p.size()):
		draw_primitive(PackedVector2Array([p[i-1],q[i-1],p[i]]),tint,PackedVector2Array())
		draw_primitive(PackedVector2Array([q[i-1],q[i],p[i]]),tint,PackedVector2Array())

func _fire(head: Vector2) -> void:
	if impact >= 0.0:
		if not hit:return
		if _small_contact:
			var brief := clampf(1.0 - impact / 0.24, 0.0, 1.0)
			if brief > 0.0:
				_spark(contact, 17.0 * brief, Color(HONEY, brief), .28)
				for i in 4:
					var spray := Vector2.from_angle(-PI + float(i) * .75)
					_spark(contact + spray * impact * 160.0, 3.8 * brief, Color(ORANGE, brief))
			return
		var decay := maxf(0.,1.-impact/.48)
		if decay<=0.:return
		var pop := (1.-pow(1.-clampf(impact/.11,0.,1.),3.))*decay
		var ellipse := 18.+60.*smoothstep(0.,.26,impact)
		draw_set_transform(contact+Vector2(0.,15.),0.,Vector2(1.,.34))
		draw_arc(Vector2.ZERO,ellipse,0.,TAU,48,Color(ORANGE,.60*decay),5.*decay,true)
		draw_set_transform(Vector2.ZERO)
		_disc(contact,32.*pop,Color(MAGENTA,.28*decay))
		_disc(contact,18.*pop,Color(ORANGE,.85*decay))
		_spark(contact,30.*pop,Color(WHITE_HOT,decay),.28)
		for j in 6:
			var d := Vector2.from_angle(-PI+float(j)*.58)
			var p := contact+d*(14.+float(j%3)*13.)*impact*5.
			_spark(p,(3.+float(j%3))*decay,Color(HONEY,decay),float(j))
		return
	if flight<=0.0:
		# A compact ember charges IN the star, not on a detached overhead arc.
		var r := 2.2 + 5.0*charge
		_disc(start,r*1.6,Color(ORANGE,.23*charge))
		_spark(start,r,Color(HONEY,.91*charge),charge*.8)
		_disc(start,r*.37,Color(WHITE_HOT,charge))
		return
	var reach := minf(_live_reach,minf(224.,72.+166.*flight))
	var live := is_finite(_live_reach)
	var growth := lerpf(.20,1.0,smoothstep(0.0,39.0,_live_reach)) if live else 1.0
	var tail := head - lane*reach
	if live and reach >= _live_reach-.1:
		tail = _root
	for l in 3:
		var path := PackedVector2Array()
		var widths := PackedFloat32Array()
		for i in SAMPLES:
			var u := float(i)/float(SAMPLES-1)
			var k := float(l)-1.
			var flow := sin(u*TAU*(.86+.17*k)-flight*9.+k)*29.*sin(PI*u)
			path.append(head.lerp(tail,u)+_basis()*(flow + k*sin(PI*u)*28.)*growth)
			var thickness := (26. + 7.*sin(u*9.+flight*13.+k))*growth
			widths.append(maxf(.6,pow(1.-u,.85)*thickness*(1. if l==1 else .58)))
		_ribbon(path,widths,[MAGENTA,ORANGE,MAGENTA.lightened(.13)][l])
		if l==1:
			for i in widths.size():widths[i]*=.55
			_ribbon(path,widths,HONEY)
	_disc(head,29.*growth,Color(ORANGE,.20))
	_disc(head,19.*growth,ORANGE)
	_disc(head+lane*2.*growth,17.*growth,HONEY)
	_disc(head+lane*4.*growth,12.5*growth,WHITE_HOT)
	if not live or _live_reach > 46.0:
		_spark(head-lane*minf(58.0,_live_reach)+_basis()*12.,4.,ORANGE,flight*7.)

func _shard(p: Vector2, axis: Vector2, r: float, color: Color, alpha: float) -> void:
	if alpha<.04 or r<2.:return
	var n := Vector2(-axis.y,axis.x)
	var a := p+axis*r
	var b := p+axis*r*.16+n*r*.34
	var c := p-axis*r*.50+n*r*.28
	var d := p-axis*r*.84-n*r*.12
	var e := p-axis*r*.08-n*r*.40
	var corner := p+axis*r*.15-n*r*.01
	var shape := PackedVector2Array([a,b,c,d,e])
	_poly(shape,Color(color,alpha))
	_poly(PackedVector2Array([a,corner,d,e]),Color(color.lightened(.42),alpha))
	_poly(PackedVector2Array([a,b,c,corner]),Color(color.darkened(.13),alpha))
	shape.append(a)
	_stroke(shape,Color(ICE_DARK,.77*alpha),1.25)
	_stroke(PackedVector2Array([d.lerp(corner,.24),corner,a.lerp(corner,.15)]),Color("#f4ffff",.93*alpha),1.5)

func _crystal(p: Vector2, height: float, radius: float, angle: float, hue: int, alpha: float) -> void:
	if height<3.:return
	var axis := Vector2.UP.rotated(angle)
	var n := Vector2(-axis.y,axis.x)
	var tip := p+axis*height+n*radius*.23
	var shoulder := p+axis*height*.73
	var left := shoulder-n*radius
	var right := shoulder+n*radius+axis*height*.04
	var low_left := p-n*radius*.70+axis*height*.08
	var low_right := p+n*radius*.68+axis*height*.11
	var ridge := shoulder+n*radius*.08+axis*height*.15
	var bottom := p+n*radius*.07
	var glass: Color = [ICE_A,ICE_B,ICE_C][hue%3]
	var shape := PackedVector2Array([low_left,left,tip,right,low_right,bottom])
	_poly(shape,Color(glass,alpha))
	_poly(PackedVector2Array([low_left,left,ridge,bottom]),Color(glass.lightened(.31),alpha))
	_poly(PackedVector2Array([bottom,ridge,right,low_right]),Color(glass.darkened(.22),alpha))
	_poly(PackedVector2Array([left,tip,ridge]),Color("#ebfdff",.97*alpha))
	_poly(PackedVector2Array([tip,right,ridge]),Color(glass.lightened(.20),alpha))
	# Reflected bands follow the planes; don't draw noisy lines across all faces.
	_poly(PackedVector2Array([low_left.lerp(left,.33),low_left.lerp(left,.46),
		bottom.lerp(ridge,.65),bottom.lerp(ridge,.52)]),Color("#efffff",.60*alpha))
	_poly(PackedVector2Array([bottom.lerp(ridge,.24),low_right.lerp(right,.38),
		low_right.lerp(right,.56),bottom.lerp(ridge,.38)]),Color(glass.lightened(.50),.50*alpha))
	var edge := shape.duplicate()
	edge.append(low_left)
	_stroke(edge,Color(ICE_DARK,.93*alpha),2.65)
	_stroke(PackedVector2Array([bottom,ridge,tip]),Color("#e6feff",.95*alpha),2.2)
	_stroke(PackedVector2Array([left.lerp(tip,.13),left.lerp(tip,.72)]),Color("#fcffff",.95*alpha),2.2)
	_stroke(PackedVector2Array([low_right.lerp(right,.15),low_right.lerp(right,.59)]),Color(glass.lightened(.53),.78*alpha),1.3)

func _ice(head: Vector2) -> void:
	if flight<=0.0 and impact<0.0:
		_spark(start,11.*charge,ICE_A,PI*.25)
		return
	# One jagged, visibly crystalline stream, not a colored flight ribbon.
	if impact<0.0 or impact<.095:
		var decay := 1. if impact<0. else 1.-smoothstep(.0,.095,impact)
		var span := minf(187., _live_reach if is_finite(_live_reach) else start.distance_to(head) + 13.0)
		for i in 12:
			var u := float(i)/11.
			var off := sin(float(i)*2.399 + flight*3.)*(9.+32.*u) * smoothstep(0.0,44.0,span)
			var pos := head-lane*u*span+_basis()*off
			var spin := lane.rotated(sin(i*1.35+flight*4.)*.52)
			var col: Color = [ICE_A,ICE_B,ICE_C][i%3]
			_shard(pos,spin,(11.+float((i*3)%7)*2.)*(1.-u*.40),col,decay*(1.-u*.40))
		_shard(head+lane*4.,lane,25.,ICE_A,decay)
	if impact<0.0:return
	if not hit:return
	var living := not target_outline.is_empty()
	var base := target_ground if living else contact
	var fade := 1.-smoothstep(.88,1.33,impact)
	if fade<=0.:return
	var growth := 1.-pow(1.-clampf(impact/.23,0.,1.),3.)
	var width := (78. if living else 75.)*growth
	draw_set_transform(base,0.,Vector2(1.,.34))
	draw_circle(Vector2.ZERO,width,Color(ICE_A,.43*fade),true,-1,true)
	draw_arc(Vector2.ZERO,width,0.,TAU,36,Color("#e4faff",.9*fade),3.0,true)
	draw_set_transform(Vector2.ZERO)
	if living and growth>.14:
		_poly(target_outline,Color(ICE_A,.25*fade*growth))
		var outline := target_outline.duplicate()
		outline.append(outline[0])
		_stroke(outline,Color("#c5f8ff",.85*fade*growth),3.)
	for j in [0,4,1,3,2,5,6]:
		var data: Array = [[-46.,-7.,46.,10.,-.54],[-34.,-4.,89.,15.,-.34],[0.,-13.,123.,20.,.11],[27.,-8.,91.,16.,.48],[47.,-2.,56.,10.,.79],[-22.,12.,44.,11.,-.56],[17.,13.,38.,9.,.48]][j]
		var phase := clampf((impact-.022*float(j%4))/.26,0.,1.)
		var g := 1.-pow(1.-phase,3.)
		var glaze := .62 if living and j in [2,3] else .95
		var sizing := .71 if living and j in [2,5,6] else 1.27
		_crystal(base+Vector2(data[0],data[1])*growth*1.22,data[2]*g*sizing,data[3]*g*(1.20 if living else 1.43),data[4],j,fade*glaze)
	for i in 4:
		var point := base+Vector2(-67.+i*43.,-96.+i%2*28.)*growth
		_spark(point,8.*sin(clampf((impact-.05*i)/.52,0.,1.)*PI)*fade,Color("#f1ffff",fade))

	for i in 7:
		var t := minf(impact,.37)
		var amp := 1.-smoothstep(.09,.40,impact)
		var axis := Vector2.from_angle(-PI+float(i)*.46)
		_shard(base+axis*(20.+float(i%3)*16.)*t*5.,axis,7.+i%3*2.,ICE_A,amp)
	# A finite crystal impact finishes with a little shatter, not merely
	# a static decal fading. Direction and world clock are deterministic.
	if impact>.88:_ice_break(base,clampf((impact-.88)/.45,0.,1.),1.0)

func _ice_break(base:Vector2,t:float,size:float)->void:
	var opacity:=1.0-smoothstep(.35,1.0,t)
	if opacity<=.0:return
	for i in 9:
		var side:=float(i-4)/4.0
		var distance:=(18.+float((i*5)%4)*7.)*t
		var p:=base+Vector2(side*(25.+distance),-float(i%3)*11.-sin(PI*t)*(14.+float(i%4)*6.))*size
		var dir:=Vector2.from_angle(float(i)*1.71+t*(.85 if i%2==0 else -.75))
		_shard(p,dir,(4.+float(i%4)*2.1)*size,[ICE_A,ICE_B,ICE_C][i%3],opacity)

func _draw_frozen_shell() -> void:
	var base := target_ground
	var size := clampf(_shell_width / 85.0,.45,2.1)
	var fade := smoothstep(0.0,.45,_shell_remaining)
	var grow := 1.0 - pow(1.0 - clampf(impact/.19,0.0,1.0),3.0)
	if grow <= 0.0 or fade <= 0.0:
		return
	if target_outline.size() >= 3:
		_poly(target_outline,Color(ICE_A,.23*fade*grow))
		var edge := target_outline.duplicate()
		edge.append(edge[0])
		_stroke(edge,Color(ICE_B,.53*fade*grow),5.0)
		_stroke(edge,Color("#d9fdff",.82*fade*grow),2.1)
	for i in 5:
		var x := [-41.,-26.,16.,36.,-1.][i] as float
		var y := [-6.,0.,1.,-5.,8.][i] as float
		var h := [56.,36.,31.,54.,22.][i] as float
		var angle := [-.35,-.19,.25,.38,.08][i] as float
		_crystal(base + Vector2(x,y) * size,h*size*grow,(8.0+i%2*3.0)*size*grow,angle,i,fade*.81)
	# The shared thermal lease, not an arbitrary effect timer, controls
	# when frost loosens. Stopping time stops this final shatter as well.
	if _shell_remaining<.45:_ice_break(base,1.0-clampf(_shell_remaining/.45,0.,1.),size)


func _electric(head: Vector2) -> void:
	if impact<0.0 and flight<=0.0:
		_spark(start,11.*charge,BOLT_GOLD)
		return
	# Built like a tapered lance: a violent extension on release, then a short
	# thinner residual discharge. No bright global strobe or regular zigzag train.
	var length := start.distance_to(contact)
	var reach := minf(length,maxf(start.distance_to(head),12.))
	var fade := 1.-smoothstep(.032,.13,impact) if impact>=0.0 else 1.
	if fade>0.:
		var a := PackedVector2Array()
		var widths := PackedFloat32Array()
		var side := _basis()
		var weight:=clampf(reach/195.,.18,.46)*emitter_scale if emitter_scale>0. else 1.0
		var bends := [0.,-13.,15.,-34.,25.,-18.,24.,-16.,0.]
		if impact > .049:
			bends = [0.,-9.,21.,-26.,17.,-24.,29.,-8.,0.]
		var fractions := [0.,.13,.21,.38,.48,.65,.74,.91,1.]
		for i in bends.size():
			var u: float = fractions[i]
			a.append(start+lane*reach*u+side*bends[i]*minf(1.,reach/170.)*sqrt(weight))
			widths.append(maxf(.5,weight*fade*(4.+19.*sin(PI*u)*(1.-u*.55))))
		_stroke(a,Color(BOLT_EDGE,.13*fade),27.*weight)
		_ribbon(a,widths,Color("#633195",.95*fade))
		for i in widths.size():widths[i]*=.74
		_ribbon(a,widths,Color(BOLT_GOLD,fade))
		for i in widths.size():widths[i]*=.46
		_ribbon(a,widths,Color("#fffce1",fade))
		if reach>length*.7:
			for i in [3,6]:
				var sign_of := -1. if i==3 else 1.
				var branch := PackedVector2Array([a[i],a[i]+lane*22.+side*26.*sign_of*weight,a[i]+lane*16.+side*42.*sign_of*weight])
				_stroke(branch,Color(BOLT_EDGE,.75*fade),5.2*sqrt(weight))
				_stroke(branch,Color(BOLT_GOLD,.9*fade),2.5*sqrt(weight))
	if impact<0.0 or not hit:return
	var life := 1.-smoothstep(.20,.64,impact)
	if life<=0.:return
	_spark(contact,(13.0*emitter_scale if emitter_scale>0.0 else 38.0)*pow(life,2.)*(1.-smoothstep(.0,.27,impact)),Color(BOLT_GOLD,life),.42)
	if target_outline.size()<3:return
	var outline := target_outline.duplicate()
	outline.append(outline[0])
	_stroke(outline,Color(BOLT_GOLD,.28*life),18.)
	_stroke(outline,Color(BOLT_GOLD,.94*life),5.8)
	var along := fposmod(impact*2.7+.26,1.)*float(target_outline.size())
	var segment := floori(along)
	var point := outline[segment].lerp(outline[segment+1],fposmod(along,1.))
	_spark(point,6.*life,Color(WHITE_HOT,life),.31)

func _wind_cone(head:Vector2,age:float,growth:float,life:float)->void:
	var span:=start.distance_to(head)
	if span<1.0:return
	var normal:=_basis()
	# Expanding rolling gust: consecutive tapered leaves twist around the
	# same central axis, all rooted in the wand, with no detached spirals.
	for strand in 4:
		var path:=PackedVector2Array()
		var sizes:=PackedFloat32Array()
		for i in SAMPLES:
			var u:=float(i)/float(SAMPLES-1)
			var width:=minf(span*.19,42.0)*u*growth
			var wave:=sin(u*TAU*1.38-age*14.0+strand*TAU/4.0)
			path.append(start.lerp(head,u*growth)+normal*wave*width)
			sizes.append(maxf(.12,(1.2+10.0*u)*sin(PI*u)*life))
		_ribbon(path,sizes,Color(MINT,.62*life))
		for i in sizes.size():sizes[i]*=.57
		_ribbon(path,sizes,Color(MILK,.88*life))
	for i in 10:
		var u:=fposmod(age*2.3+i*.193,1.0)
		var p:=start.lerp(head,u*growth)+normal*sin(i*3.8)*minf(span*.17,35.0)*u
		_stroke(PackedVector2Array([p-lane*(6.+10.*u),p+lane*(3.+7.*u)]),Color(MILK,.7*life*sin(PI*u)),1.6)

func _wind(head: Vector2) -> void:
	if flight<=0.0 and impact<0.0:
		_spark(start,8.*charge,MILK)
		return
	var life:=1.-smoothstep(.0,.40,impact) if impact>=0.0 else 1.
	if life>0.0:_wind_cone(head,maxf(0.0,impact),1.0,life)

func _breeze(head:Vector2)->void:
	var life:=1.0-smoothstep(.06,.40,impact)
	var span:=head.distance_to(start)
	if life<=0.0 or span<1.0:return
	var spread:=minf(span*.14,20.0*emitter_scale)
	for strand in 3:
		var path:=PackedVector2Array()
		var widths:=PackedFloat32Array()
		for i in SAMPLES:
			var t:=float(i)/(SAMPLES-1)
			var envelope:=sin(PI*t)
			var sway:=sin(t*TAU-impact*11.0+strand*.7)*.44
			path.append(start.lerp(head,t)+_basis()*spread*(strand-1+sway)*t*(2.0-t))
			widths.append((.12+envelope*(2.8 if strand==1 else 1.5))*emitter_scale*life)
		_ribbon(path,widths,Color(MINT,.68*life))
		for i in widths.size():widths[i]*=.45
		_ribbon(path,widths,Color(MILK,.94*life))

func _breath(head:Vector2)->void:
	var span:=minf(_live_reach,135.0*emitter_scale)
	if span<.1:return
	var scale_fx:=minf(emitter_scale,span/32.0)
	if element==Element.ICE:
		for i in 7:
			var t:=float(i)/7.0
			var wave:=sin(i*2.4+flight*12.0)
			var p:=head-lane*t*span+_basis()*wave*sin(t*PI)*9.0*scale_fx
			_shard(p,lane.rotated(wave*.24),(10.5-7.0*t)*scale_fx,[ICE_A,ICE_C,ICE_B][i%3],1.0-t*.65)
		return
	for l in 3:
		var path:=PackedVector2Array()
		var widths:=PackedFloat32Array()
		for i in SAMPLES:
			var t:=float(i)/(SAMPLES-1)
			var curl:=sin(t*TAU*1.4-flight*23.0+l*.4)*sin(t*PI)
			path.append(head-lane*span*t+(_basis()*curl*5.0+Vector2.UP*t*t*6.0)*scale_fx)
			widths.append((10.0-l*3.0)*scale_fx*pow(1.0-t,.78))
		var tint:Color=[Color("#e65757"),ORANGE,HONEY][l]
		_ribbon(path,widths,tint)
		_disc(head,(10.0-l*3.0)*scale_fx,tint)
	_disc(head+lane*2.0*scale_fx,2.8*scale_fx,WHITE_HOT)

# Water follows the actual swept endpoint. No full creature overlay, ice
# statue or synthetic target; a modest spray disperses after impact.
func _water_stream(head:Vector2)->void:
	var scale_now:=maxf(.65,emitter_scale)
	var fade:=1.0 if impact<0.0 else 1.0-smoothstep(.0,.24,impact)
	var span:=start.distance_to(head)
	if span>1.0 and fade>.0:
		var path:=PackedVector2Array()
		var widths:=PackedFloat32Array()
		var normal:=lane.orthogonal()
		for i in 15:
			var t:=float(i)/14.0
			path.append(start.lerp(head,t)+normal*sin(t*TAU*1.7)*1.5*scale_now*sin(t*PI))
			widths.append(lerpf(1.4,4.0,t)*scale_now*fade)
		_ribbon(path,widths,Color("#7fdce9",.86*fade))
		var narrow:=PackedFloat32Array()
		for width in widths:narrow.append(width*.37)
		_ribbon(path,narrow,Color("#d7faff",.92*fade))
		for i in 6:
			var t:=float(i+1)/7.0
			var shift:=normal*float((-1 if i%2==0 else 1))*(2.0+t*6.0)*scale_now
			_disc(start.lerp(head,t)+shift,(1.8-t*.7)*scale_now*fade,Color("#a6e8ff",.85*fade))
	if impact>=0.0:
		var decay:=1.0-smoothstep(.02,.36,impact)
		for i in 7:
			var heading:=lane.rotated((float(i)-3.0)*.45)
			_disc(contact+heading*(3.0+impact*65.0)*scale_now,2.5*decay*scale_now,Color("#c3f6fa",decay*.87))
