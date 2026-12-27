extends Node2D
## F6 authored anomaly. The geometry is a vertical tear, not a portal:
## physical head/held art enters it, then the same identity gets a finite
## corrupting lease. This lease is entirely in the common profile/history.
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Sockets=preload("res://scripts/meadows/meadow_ability_sockets.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const WandPair=preload("res://scripts/skeleton/wand_pair_2d.gd")
const Tools=preload("res://scripts/meadows/meadow_tool_showcase.gd")
const Editor=preload("res://ui/meadows_slice/meadow_editor.gd")
const Bestiary=preload("res://ui/meadows_slice/meadow_bestiary_panel.gd")
const Glitch=preload("res://scripts/meadows/meadow_wand_glitch.gd")
const TearShader=preload("res://assets/meadows_slice/fx/rift_noise.gdshader")
const DURATION:=60.0
const LIMIT:=24
const DELAY_MIN:=2.0
const DELAY_MAX:=5.0
const HEAD_UV:=Vector2(.5,.27)
const BODY_PREFIX:="B:"
const TOOL_PREFIX:="T:"
var world:Node
var geometry:Dictionary={}
var states:Dictionary={}
var _tears:Dictionary={}
var _bursts:Dictionary={}
var _affected_bursts:Dictionary={}
var _hud_bursts:Dictionary={}
var _hud_last_pulse:Dictionary={}
var _hack_panels:Array[Dictionary]=[]
var _book_echo:Control
var _book_age:=0.0
var _book_ground:=false
var prism_echo:Dictionary={}
var prism_echo_remaining:=0.0
var _last_pulse:Dictionary={}
var _head_inside:={}
var _drag_inside:=""
var _drag_rift:=""
var _clock:=0.0
var _rng:=RandomNumberGenerator.new()
var actions:Dictionary={} # diagnostic actual mutations, not game state

func setup(owner:Node)->void:
	world=owner
	_rng.randomize()
	geometry=world.spatial.rifts
	z_index=2
	for spec:Dictionary in geometry.values():_mount_tear(spec)

static func outline(spec:Dictionary)->PackedVector2Array:
	var x:float=spec.width*.5
	var mid:float=(spec.top+spec.bottom)*.5
	var extent:float=(spec.top-spec.bottom)*.5
	var result:=PackedVector2Array()
	# Staggered silhouette like a tear in the actual canvas, not an oval gate.
	for p:Vector2 in [Vector2(.16,-1),Vector2(.40,-.68),Vector2(.72,-.66),Vector2(.57,-.45),Vector2(1.,-.39),Vector2(.78,-.14),Vector2(.93,.04),Vector2(.53,.19),Vector2(.65,.39),Vector2(.25,.57),Vector2(.09,1.),Vector2(-.22,.71),Vector2(-.43,.57),Vector2(-.37,.37),Vector2(-.86,.27),Vector2(-.68,.04),Vector2(-1.,-.10),Vector2(-.68,-.31),Vector2(-.56,-.56),Vector2(-.23,-.71)]:
		result.append(Vector2(p.x*x,p.y*extent-mid))
	return result

func _mount_tear(spec:Dictionary)->void:
	var root:=Node2D.new()
	root.position=spec.point
	add_child(root)
	var shape:=outline(spec)
	for tint:Color in [Color("#56d7e9"),Color("#e874ce"),Color.WHITE]:
		var poly:=Polygon2D.new()
		poly.polygon=shape
		poly.color=tint
		if tint!=Color.WHITE:
			poly.position=Vector2(-2.2,-.8) if tint==Color("#56d7e9") else Vector2(2.2,.9)
		else:
			var mat:=ShaderMaterial.new()
			mat.shader=TearShader
			poly.material=mat
			_tears[spec.id]=mat
		root.add_child(poly)

static func body_key(id:String)->String:return BODY_PREFIX+id
static func tool_key(id:String)->String:return TOOL_PREFIX+id
static func _valid_tool(id:String)->bool:return id=="remote" or id in Tools.IDs
func tool_identity(id:String)->String:
	return "wand-copy" if id=="wand" and is_instance_valid(world.wand_pair) and world.wand_pair.retained==WandPair.DUPLICATE else id
func hud_key(id:String)->String:return tool_key(tool_identity(id))
static func _number(v:Variant,lo:float,hi:float)->bool:return (v is int or v is float) and is_finite(float(v)) and float(v)>=lo and float(v)<=hi

func snapshot()->Dictionary:
	var result:Dictionary={}
	for key:String in states:
		if key.begins_with(BODY_PREFIX) and world.entities.get_entity(key.trim_prefix(BODY_PREFIX))==null:continue
		result[key]=states[key].duplicate(true)
	return result

static func valid_state(raw:Variant,ids:Dictionary,rifts:Dictionary,available:Array,size_limits:Dictionary,lake:Dictionary)->bool:
	if not raw is Dictionary or raw.size()>LIMIT:return false
	for key in raw:
		var row:Variant=raw[key]
		if not key is String or not row is Dictionary:return false
		var required:=["kind","rift","remaining","delay","seed","pulse","original_size"]
		if not required.all(func(k):return row.has(k)):return false
		var allowed:=required+["gravity_active","lift_remaining"] if key==tool_key("compass") else required
		if not row.keys().all(func(k):return k in allowed):return false
		if row.has("gravity_active")!=row.has("lift_remaining"):return false
		if row.has("gravity_active") and not row.gravity_active is bool:return false
		if row.has("lift_remaining") and (not _number(row.lift_remaining,0.,.36) or (row.lift_remaining>0. and not row.gravity_active)):return false
		if not row.rift is String or not rifts.has(row.rift) or not _number(row.remaining,0.,DURATION) or not _number(row.delay,0.,DELAY_MAX) or not _number(row.seed,1.,2147483646.) or int(row.seed)!=float(row.seed) or not _number(row.pulse,0.,1000.) or int(row.pulse)!=float(row.pulse):return false
		if key.begins_with(BODY_PREFIX):
			var id:String=key.trim_prefix(BODY_PREFIX)
			var body:Dictionary=ids.get(id,{})
			if body.is_empty():return false
			if row.kind=="luna":
				if body.category!="player" or not _number(row.original_size,float(size_limits.get("min",1.)),float(size_limits.get("max",1.))):return false
			elif row.kind=="item":
				if body.category not in ["food","drink","prop"] or row.original_size!=0 or row.remaining<=0.:return false
			else:return false
		elif key.begins_with(TOOL_PREFIX):
			var id:String=key.trim_prefix(TOOL_PREFIX)
			if row.kind!="tool" or row.original_size!=0 or row.remaining<=0.:return false
			if id=="wand-copy":
				var pair:Variant=lake.get("pair",{})
				if "wand" not in available or not pair is Dictionary or not pair.get("duplicate",{}) is Dictionary or pair.get("duplicate",{}).is_empty():return false
			elif not _valid_tool(id) or id not in available:return false
		else:return false
	return true

func restore(raw:Dictionary)->void:
	prism_echo.clear()
	prism_echo_remaining=0.
	_clear_hack_panels()
	_clear_book()
	for glitch in _bursts.values():glitch.clear()
	_bursts.clear()
	_affected_bursts.clear()
	_clear_hud_bursts()
	_last_pulse.clear()
	states={}
	for key:String in raw:
		var row:Dictionary=raw[key].duplicate(true)
		row.seed=int(row.seed)
		row.pulse=int(row.pulse)
		row.remaining=float(row.remaining)
		row.delay=float(row.delay)
		row.original_size=float(row.original_size)
		states[key]=row
	_head_inside.clear()
	# Restore the true present contact without generating a new exposure.
	if is_instance_valid(world.actor):_head_inside[world.actor.entity_id]=not _head_rift(world.actor).is_empty()
	_drag_inside=""
	_drag_rift=""

func _rand(row:Dictionary)->float:
	row.seed=(int(row.seed)*48271)%2147483647
	return float(row.seed)/2147483647.

func _add(key:String,kind:String,identity:String,size:=0.)->bool:
	if states.has(key) or states.size()>=LIMIT or not geometry.has(identity):return false
	var row:Dictionary={"kind":kind,"rift":identity,"remaining":DURATION,"delay":0.0,"seed":_rng.randi_range(1,2147483646),"pulse":0,"original_size":size}
	row.delay=lerpf(DELAY_MIN,DELAY_MAX,_rand(row))
	states[key]=row
	return true

func contaminated(id:String,tool:=false)->bool:
	return float(states.get(hud_key(id) if tool else body_key(id),{}).get("remaining",0.0))>0.

func _projected_polygon(spec:Dictionary)->PackedVector2Array:
	var result:=PackedVector2Array()
	for p in outline(spec):result.append(spec.point+p)
	return result

func _head_rift(body:Body)->String:
	if not is_instance_valid(body) or body.record.category!="player" or body.stowed or not body.get_parameter("alive") or body.ghost_phased or body.vortex_captured or body.is_attached() or body.has_passenger():return ""
	var art:Sprite2D=world.moon._sprite if body==world.actor else world._visual_for_target(body.entity_id)
	if not is_instance_valid(art) or art.texture==null:return ""
	var head:Vector2=world.layer.to_local(Sockets.art_pin(art,"rift_head",HEAD_UV))
	for id:String in geometry:
		var spec:Dictionary=geometry[id]
		if body.location_id!=spec.location or not spec.footprint.has_point(body.position):continue
		if Geometry2D.is_point_in_polygon(head,_projected_polygon(spec)):return id
	return ""

# The actual held image is projected at its live height, tilt and scale.
# A matching cursor position by itself is not a physical dip.
func _held_rift()->String:
	var hud=world.hud
	if not is_instance_valid(world.actor) or world._drag_id.is_empty() or hud.dragged_item.is_empty() or hud.drag_world_tex==null or hud.drag_world_blend<.65 or not hud.hit(hud.drag_screen).is_empty():return ""
	var tex:Texture2D=hud.drag_world_tex
	var inverse:=world.get_viewport().get_canvas_transform().affine_inverse()
	var center:Vector2=hud.drag_screen-Vector2(0,hud.drag_world_lift*hud.drag_world_blend)
	var rotation:float=hud.drag_tilt+hud.drag_world_rotation*hud.drag_world_blend
	var edge:float=lerpf(34.*hud.vitals_scale(world.get_viewport_rect().size),hud.drag_world_edge,hud.drag_world_blend)
	var size:=tex.get_size()*edge/maxf(tex.get_width(),tex.get_height())
	var projected:=PackedVector2Array()
	for p:Vector2 in [Vector2(-.5,-.5),Vector2(.5,-.5),Vector2(.5,.5),Vector2(-.5,.5)]:
		projected.append(inverse*(center+(p*size).rotated(rotation)))
	var ground:Vector2=inverse*hud.drag_screen+Vector2(0,world.actor.motion.elevation)
	for id:String in geometry:
		var spec:Dictionary=geometry[id]
		if spec.location!=world.actor.location_id or absf(ground.y-spec.point.y)>spec.depth+5.0 or world.actor.position.distance_to(spec.point)>world.WandPolicy.REACH_PX:continue
		var reach_from:=Vector3(world.actor.position.x,world.actor.position.y,world.actor.motion.elevation+13.)
		var reach_to:=Vector3(spec.point.x,spec.point.y,spec.bottom+10.)
		if not Body.segment_clears_walls(reach_from,reach_to,world._walls):continue
		if not Geometry2D.intersect_polygons(projected,_projected_polygon(spec)).is_empty():return id
	return ""

func observe_drag()->void:
	var held:=_held_rift()
	if held.is_empty():
		_drag_inside=""
		_drag_rift=""
		return
	if _drag_inside==world._drag_id and _drag_rift==held:return
	var id:String=world._drag_id
	var key: String
	var kind: String
	if id==world.DRAG_WAND:
		key=hud_key("wand")
		kind="tool"
	elif id.begins_with(world.DRAG_PREVIEW_PREFIX):
		var tool:=id.trim_prefix(world.DRAG_PREVIEW_PREFIX)
		if _valid_tool(tool):
			key=tool_key(tool)
			kind="tool"
	else:
		var body:=world.entities.get_entity(id) as Body
		if is_instance_valid(body) and body.record.category in ["food","drink","prop"] and id!="MAP":
			key=body_key(id)
			kind="item"
	# Unsupported bodies and exhausted capacity must not intercept normal
	# dropping. Existing active infections cannot be extended by dipping.
	if key.is_empty() or (not states.has(key) and not _add(key,kind,held)):
		_drag_inside=""
		_drag_rift=""
		return
	_drag_inside=id
	_drag_rift=held

# Release onto the rupture is a completed dip, not a floor drop. Keep the
# original inventory slot or ground item's previous physical address.
func release_dip()->bool:
	if geometry.is_empty():return false
	observe_drag()
	return not _drag_rift.is_empty() and _drag_inside==world._drag_id

func end_drag()->void:
	_drag_inside=""
	_drag_rift=""

# Deterministically choose existing dose effects while the item's lease is
# active. The dose is selected BEFORE consuming a portion, so it travels
# with the existing projectile and no phantom bottle is needed.
func dose(body:Body)->Array:
	var effects:=body.food_effects.duplicate(true)
	var row:Dictionary=states.get(body_key(body.entity_id),{})
	if row.is_empty() or float(row.remaining)<=0.:return effects
	var pick:=floori(_rand(row)*4.)
	match pick:
		0:return [{"id":"RAINBOW","value":12.0}]
		1:return [{"id":"COLOR","hue":_rand(row),"value":18.0}]
		2:return [{"id":"HEAL","value":5}]
		_:return [{"id":"REGEN","value":8}]
	return effects

func forget_body(id:String)->void:
	if states.has(body_key(id)) and world.entities.get_entity(id)==null:states.erase(body_key(id))

func _body_available(body:Body)->bool:
	return is_instance_valid(body) and body.get_parameter("alive") and body.motion.grounded and not body.stowed and not body.is_attached() and not body.has_passenger() and not body.ghost_phased and not body.vortex_captured and not body.has_meta(&"temporal_discrete") and body.magic_stasis_remaining<=0. and world.spatial.regions.has(body.location_id) and world._entity_location(body.position)==body.location_id

func _place_size(body:Body,size:float)->bool:
	if not body.valid_precise_size(size) or not _body_available(body):return false
	var actual:=body._active_body_size(size)
	if not body._can_resize(actual):return false
	body.squeeze_height=INF
	body.apply_precise_size(size)
	body._sync_projection()
	if body==world.actor:world.moon.body_visual_size=size
	return true

func _teleport(body:Body,row:Dictionary,size:=-1.)->bool:
	if not _body_available(body):return false
	var region:Dictionary=world.spatial.regions[body.location_id]
	var bounds:Rect2=region.bounds
	var height:=body.motion.elevation
	var ratio:=body._active_body_size(size)/body.body_size if size>0. else 1.0
	for i in 30:
		var point:=_screen_world_point(row,height)
		if not bounds.has_point(point):continue
		if size<0. and point.distance_to(body.position)<50.:continue
		if not world.utility_artifacts.portals._arrival_safe(body,point,height,ratio,1.,body.location_id,false):continue
		if size>0.:
			body.position=point
			body.motion.reset_on_surface(point,height)
			body.squeeze_height=INF
			body.apply_precise_size(size)
			if body==world.actor:world.moon.body_visual_size=size
		return Travel._place(world,body,point,height,body.location_id)
	return false

func _luna_pulse(body:Body,row:Dictionary)->bool:
	if not _body_available(body) or world.bag_traveler.active() or world.utility_artifacts.portals.has_pending_routes() or not world._drag_id.is_empty() or world.utility_artifacts.pull_held() or world.luna_door.running() or world.player_life.active():return false
	var pick:=_rand(row)
	if pick<.50:return _teleport(body,row)
	var base:=float(row.original_size)
	var size:=base*lerpf(.45,2.1,_rand(row))
	if absf(size-float(body.get_parameter("size")))<.08:size=base*.55
	var limits:Dictionary=body.record.registry.get_spec(body.record.category,"size")
	size=clampf(size,float(limits.min),float(limits.max))
	return _place_size(body,size)

func _restore_luna(body:Body,row:Dictionary)->bool:
	if not is_instance_valid(body):return true
	var size:=float(row.original_size)
	if is_equal_approx(float(body.get_parameter("size")),size):return true
	return _place_size(body,size) or _teleport(body,row,size)

func ground_source(id:String)->Dictionary:
	# Return the exact physical identity, never an inventory icon or a
	# preview. The non-retained lake wand has its own projection and motion.
	if not is_instance_valid(world.actor) or not contaminated_identity(id) or not world._drag_id.is_empty():return {}
	var point:Vector2
	var height:float
	var art:Sprite2D
	if id in ["wand","wand-copy"]:
		var field=world.projection if tool_identity("wand")==id else (world.wand_pair.duplicate if id=="wand-copy" else world.wand_pair.original)
		if field==null or field.carried or field.ground_location_id!=world.actor.location_id:return {}
		var motion=world._wand_drop_motion if tool_identity("wand")==id else world.duplication_lake.other_motion
		if not motion.grounded:return {}
		point=field.ground_position
		height=motion.elevation
		art=_tool_art(id)
	else:
		var item:Dictionary=world._showcase_ground.get(id,{})
		if item.is_empty() or not item.drop.grounded:return {}
		if item.has("appearance") and not item.appearance.ready_to_use():return {}
		point=item.point
		height=item.drop.elevation
		art=item.icon
	if world._entity_location(point)!=world.actor.location_id or not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture==null:return {}
	if not world.get_viewport_rect().intersects(art.get_global_transform_with_canvas()*Sockets.visible_bounds(art)):return {}
	return {"id":id,"point":point,"height":height,"location":world.actor.location_id}

func contaminated_identity(id:String)->bool:
	return float(states.get(tool_key(id),{}).get("remaining",0.))>0.

func held_source(id:String)->Dictionary:
	if not is_instance_valid(world.actor) or not contaminated_identity(id) or not world._drag_id.is_empty():return {}
	var tool:="wand" if id in ["wand","wand-copy"] else id
	if tool=="wand" and tool_identity("wand")!=id:return {}
	if not world.tool_is_carried(tool) or world.hud.active_tool()!=tool or world.actor.stowed:return {}
	return {"id":id,"point":world.actor.position,"height":world.actor.motion.elevation,"location":world.actor.location_id,"held":true}

func source_live(source:Dictionary)->bool:
	if source.is_empty():return false
	if source.get("held",false):
		var hand:=held_source(source.id)
		return not hand.is_empty() and hand.location==source.location
	var live:=ground_source(source.id)
	return not live.is_empty() and live.location==source.location and live.point.distance_to(source.point)<14. and absf(live.height-source.height)<3.

# Corruption is screen-wide, not a normal tool reach extension. Every
# caller is a verified infected physical source; walls and real room still apply.
func ground_line(source:Dictionary,point:Vector2,height:float,_reach:float=160.)->bool:
	if source.is_empty() or world._entity_location(point)!=source.location:return false
	var projected:Vector2=world.get_viewport().get_canvas_transform()*(point-Vector2(0,height))
	if not world.get_viewport_rect().grow(12.).has_point(projected):return false
	var origin:=Vector3(source.point.x,source.point.y,source.height+13.)
	var target:=Vector3(point.x,point.y,height+13.)
	return Body.segment_clears_walls(origin,target,world._walls)

func ground_drop_safe(source:Dictionary,point:Vector2,height:float,reach:float=160.,ratio:=1.)->bool:
	if not ground_line(source,point,height,reach) or not world.get_viewport_rect().has_point(world.get_viewport().get_canvas_transform()*(point-Vector2(0,height))):return false
	if world._spawn_is_occupied(point,height) or world.actor.position.distance_to(point)<world.actor.foot_radius()+Body.FOOT_RADIUS*ratio:return false
	return world.utility_artifacts.portals._arrival_safe(world.actor,point,height,ratio,0.,source.location,false)

func _screen_world_point(row:Dictionary,height:float)->Vector2:
	var visible:Rect2=world.get_viewport_rect().grow(-32.)
	var screen:=visible.position+Vector2(_rand(row),_rand(row))*visible.size
	return world.get_viewport().get_canvas_transform().affine_inverse()*screen+Vector2(0,height)

func _ground_point(row:Dictionary,source:Dictionary)->Vector2:
	return _screen_world_point(row,float(source.height))

func _ground_pulse(id:String,row:Dictionary,source:Dictionary)->bool:
	var u=world.utility_artifacts
	match id:
		"wand","wand-copy":return _wand_chaos(row,source)
		"gravity-gun":return _gravity_wave(row,source)
		"compass":return _compass_chaos(row,source)
		"camera":return u.corrupt_camera(source)
		"hourglass":return _clock_chaos(row)
		"time-button":return _time_chaos(row,true)
		"portal-gun":
			var slot:=0 if _rand(row)<.5 else 1
			for i in 12:
				if u.portals.place_ground_corruption(source,_ground_point(row,source),slot):return true
			return false
		"prism":
			prism_echo=source.duplicate()
			prism_echo.zoom=lerpf(.32,.55,_rand(row))
			prism_echo_remaining=1.3
			return true
		"laptop":return _notebook_chaos(row,source)
		"catalog":return _catalog_chaos(row,source)
		"mia-lab":return _lab_chaos(row,source)
		"tamagotchi":return _capsule_ground_chaos(row,source)
		"tamagotchi-care":return _care_chaos(row,source)
		"stamp":return _stamp_chaos(row,source)
		"scanner":return _scanner_chaos(row,source)
		"bestiary":return _bestiary_chaos(row,true)
		"remote":return _remote_ground_chaos(row,source)
		"flute":return world.flute.perform_ground(source)
		"luna-door":
			if world.luna_door.running() or world.luna_door.addresses.active():return false
			# Physical door has already been deployed; replay its actual
			# emergence rather than taking control / forcing entry.
			world._showcase_ground[id].appearance.begin(false)
			return true
	return false

# Only a real corrupted compass pulse may change the field. Its
# short inverted interval uses the normal vertical integrator, then returns
# to a randomly chosen ordinary gravity so nothing can accelerate upwards
# forever. The floor emitter may itself rise briefly and settle again.
func _compass_chaos(row:Dictionary,source:Dictionary)->bool:
	var u=world.utility_artifacts
	var count:int=u.Mountain.STRENGTHS.size()
	var choice:=(int(u.gravity_index)+1+floori(_rand(row)*float(count-1)))%count
	if not u.corrupt_compass(source,choice):return false
	row.gravity_active=true
	row.lift_remaining=.34 if _rand(row)<.70 else 0.
	return true

func compass_field(point:Vector2=Vector2.INF,height:=0.)->bool:
	var row:Dictionary=states.get(tool_key("compass"),{})
	if row.is_empty() or row.remaining<=0. or not row.get("gravity_active",false):return false
	if world.tool_is_carried("compass"):
		if world.hud.active_tool()!="compass" or world.actor.stowed:return false
	else:
		# A brief actual lift must not cancel its own field on the first frame.
		var item:Dictionary=world._showcase_ground.get("compass",{})
		if item.is_empty() or world._entity_location(item.point)!=world.actor.location_id:return false
		if not _visible_art(item.icon):return false
	if not point.is_finite():return true
	return world._entity_location(point)==world.actor.location_id and world.get_viewport_rect().grow(12.).has_point(world.get_viewport().get_canvas_transform()*(point-Vector2(0,height)))

func compass_lifting()->bool:
	return float(states.get(tool_key("compass"),{}).get("lift_remaining",0.))>0.

func _clock_chaos(row:Dictionary)->bool:
	if world.world_clock.superposition_active() or world.utility_artifacts.hourglass_dragging:return false
	var paces:=[.35,.65,1.,1.5,2.4,3.2]
	var pace:float=paces[mini(paces.size()-1,floori(_rand(row)*paces.size()))]
	if is_equal_approx(pace,world.world_clock.scale()):pace=1. if pace!=1. else 2.
	return world.world_clock.set_pace_scale(pace)

func _time_chaos(row:Dictionary,ground:bool=false)->bool:
	if _rand(row)<.5:
		var previous:Dictionary=world.world_history.selection()
		if not previous.is_empty() and not previous.state.get("rift_states",{}).has(tool_key("time-button")):
			world.utility_artifacts.time_direction="REWIND"
			return world.request_history_jump(ground)
		return false
	world.utility_artifacts.time_direction="FORWARD"
	return world.utility_artifacts.time_forward.begin(ground)

func _remote_ground_chaos(row:Dictionary,source:Dictionary)->bool:
	if not is_instance_valid(world.remote):return false
	if _rand(row)<.35:
		for item:String in ["DONUT","ALC-R12"] if _rand(row)<.5 else ["ALC-R12","DONUT"]:
			for i in 8:
				var point:=_ground_point(row,source)
				if world.remote.corrupted_ground_print(item,point,source):return true
	for body in _nearby(row,source):
		if world.remote.corrupted_ground_color(body,source):
			affected_body(body.entity_id)
			return true
	return false

func _capsule_ground_chaos(row:Dictionary,source:Dictionary)->bool:
	var capsule=world.utility_artifacts.capsule
	if capsule.occupied():
		for i in 12:
			if capsule.use_ground(source,null,_ground_point(row,source)):return true
		return false
	for body in _nearby(row,source):
		if capsule.use_ground(source,body,Vector2.INF):
			affected_body(body.entity_id)
			return true
	return false

func _random_screen(row:Dictionary)->Vector2:
	var point:Vector2=_screen_world_point(row,world.actor.motion.elevation)
	return world.get_viewport().get_canvas_transform()*(point-Vector2(0,world.actor.motion.elevation))

func _tool_pulse(id:String,row:Dictionary)->bool:
	# A physical field or local presentation must not wait for an unrelated
	# print/cast/landing on the other side of the screen. Actual transactions
	# still enforce their own source leases and save gates.
	var independent:bool=id in ["compass","hourglass","gravity-gun","camera","prism","bestiary"]
	if not world.player_is_present() or not world._profile_quiet(false,false,false,false,independent) or world.history_jump_pending or world.actor.stowed or not world.actor.get_parameter("alive") or world.hud.map_large or world.hud.catalog_open:return false
	if world.utility_artifacts.has_window() or world.luna_door.running() or (is_instance_valid(world.notebook) and world.notebook.has_focus_mode()):return false
	var source:=ground_source(id)
	# Physical ground emitters keep acting during a jump and a normal open
	# bag; only a true modal/transaction or a different screen prevents them.
	if not source.is_empty():return _ground_pulse(id,row,source)
	if not world._can_use_scene_controls() or world.hud.bag_open or world.hud.wheel_open or world._selected_pocket() or not world.observer.luna_eyes_open:return false
	if id in ["wand","wand-copy"]:
		if tool_identity("wand")!=id:return false
		id="wand"
	# The actual tool retains identity and permissions. Never open modal
	# editors or perform recursive time jumps as an unattended side effect.
	if not world.tool_is_carried(id) or world.hud.active_tool()!=id:return false
	var hand:=held_source(tool_identity(id))
	if hand.is_empty():return false
	match id:
		"prism":
			if world._pane_motion.dragging:return false
			var before:float=world._prism_zoom_target
			world._prism_zoom_target=lerpf(world.PRISM_ZOOM_MIN,world.PRISM_ZOOM_MAX,_rand(row))
			if absf(before-world._prism_zoom_target)<.5:world._prism_zoom_target=world.PRISM_ZOOM_MIN if before>2. else world.PRISM_ZOOM_MAX
			return true
		"laptop":return _notebook_chaos(row,hand)
		"catalog":return _catalog_chaos(row,hand)
		"mia-lab":return _lab_chaos(row,hand)
		"luna-door":return _door_chaos(row,hand)
		"tamagotchi":return _capsule_ground_chaos(row,hand)
		"tamagotchi-care":return _care_chaos(row,hand)
		"bestiary":return _bestiary_chaos(row)
		"stamp":return _stamp_chaos(row,hand)
		"scanner":return _scanner_chaos(row,hand)
		"wand":return _wand_chaos(row,hand)
		"portal-gun":return _ground_pulse(id,row,hand)
		"gravity-gun":return _gravity_wave(row,hand)
		"camera":return world.utility_artifacts.toggle_camera()
		"compass":return world.utility_artifacts.cycle_compass()
		"hourglass":return _clock_chaos(row)
		"flute":return world.flute.perform_ground(hand) if _rand(row)<.5 else world.flute.perform("M02")
		"time-button":return _time_chaos(row)
		"remote":return _remote_ground_chaos(row,hand)
	return false

# Choose from actual nearby visible bodies; avoid HUD, hidden ecology, and
# bodies currently carried, stowed, or using a transition.
func _nearby(row:Dictionary,source:Dictionary={})->Array[Body]:
	var candidates:Array[Body]=[]
	for identity:String in world.entities.list_ids():
		var body:=world.entities.get_entity(identity) as Body
		if not is_instance_valid(body) or body==world.actor or body.stowed or body.is_attached() or body.has_passenger():continue
		if body.record.category in ["fox","turtle","cat"] and not body.get_parameter("alive"):continue
		if not (world._hack_body_reachable(body) if source.is_empty() else world._hack_body_visible(body) and ground_line(source,body.position,body.motion.elevation)):continue
		if body.record.category not in ["fox","turtle","cat","food","drink","prop"]:continue
		var art:Sprite2D=world._visual_for_target(identity)
		if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture==null:continue
		if not world.get_viewport_rect().intersects(art.get_global_transform_with_canvas()*Sockets.visible_bounds(art)):continue
		candidates.append(body)
	# Stable deterministic order over the registered identities, no global RNG.
	for i in range(candidates.size()-1,0,-1):
		var j:=floori(_rand(row)*float(i+1))
		var tmp:=candidates[i]
		candidates[i]=candidates[j]
		candidates[j]=tmp
	return candidates

func _notebook_chaos(row:Dictionary,source:Dictionary={})->bool:
	if not is_instance_valid(world.notebook):return false
	# Execute one-shot real supported language operations. Do not alter the
	# player's saved scripts, grant new access, or script the HUD.
	var language=world.notebook._language
	var bodies:=_nearby(row,source)
	var changed:=0
	var count:=mini(bodies.size(),1+floori(_rand(row)*3.))
	for body in bodies:
		var actions:Array=["hop","asleep","color","speed","gravity_scale"]
		while not actions.is_empty():
			var key:String=actions.pop_at(floori(_rand(row)*actions.size()))
			if not language.supports(world,body,key):continue
			var value:Variant=true
			match key:
				"asleep":value=not bool(body.get_parameter(key))
				"color":value=_rand(row)
				"speed","gravity_scale":
					var field:Dictionary=world.parameters.get_spec(body.record.category,key)
					value=clampf(lerpf(.25,2.4,_rand(row)),float(field.min),float(field.max))
					if is_equal_approx(float(body.get_parameter(key)),float(value)):continue
			if language.apply(world,body,key,value):
				world.notebook.runs+=1
				affected_body(body.entity_id)
				changed+=1
				break
		if changed>=count:break
	return changed>0

func _catalog_chaos(row:Dictionary,source:Dictionary={})->bool:
	var u=world.utility_artifacts
	if not u.summons.allowed(source):return false
	u._observe_fauna()
	var forms:Array=u.summons.forms(u._encountered)
	while not forms.is_empty():
		var form:Dictionary=forms.pop_at(floori(_rand(row)*forms.size()))
		var size:=snappedf(lerpf(.55,1.8,_rand(row)),.1)
		var point:Vector2=u.summons.find_support(size) if source.is_empty() else u.summons.find_ground_support(source,size,row)
		if not point.is_finite():continue
		var colors:Array=form.get("colors",[])
		var color:String=colors[floori(_rand(row)*colors.size())].id if not colors.is_empty() else "original"
		var tokens:Array[String]=[]
		if _rand(row)<.35:
			var stock:Array=u._catalog_bank_rows()
			while not stock.is_empty():
				var token:Dictionary=stock.pop_at(floori(_rand(row)*stock.size()))
				if token.available:
					tokens.append(token.id)
					break
		if u.summons.begin(form,color,point,{"size":size,"speed":lerpf(.4,2.5,_rand(row))},tokens,source):return true
	return false

func _lab_chaos(row:Dictionary,source:Dictionary={})->bool:
	var brew=world.utility_artifacts.brewing
	if (source.is_empty() and not brew.held()) or brew._serial>=1000000:return false
	# Real registered potions; chaos prints onto nearby dry free ground,
	# never overwrites a backpack cell. Original alchemy recipe stays intact.
	for i in 12:
		var screen:=_random_screen(row)
		var height:float=world.actor.motion.elevation if source.is_empty() else source.height
		var point:Vector2=world.get_viewport().get_canvas_transform().affine_inverse()*screen+Vector2(0,height) if source.is_empty() else _ground_point(row,source)
		if source.is_empty():
			if not world._can_drop_at(world.actor,point,height) or world._spawn_is_occupied(point,height):continue
		elif not ground_drop_safe(source,point,height):continue
		var id:="BREWED_VIAL_%d"%(brew._serial+1)
		var effect:Array=[{"id":"COLOR","hue":_rand(row),"value":18.}] if _rand(row)<.5 else [{"id":"RAINBOW","value":12.}]
		var item:Body=world.create_meadow_consumable(id,"COLOR_VIAL",point,height,-1,effect)
		if is_instance_valid(item):
			brew._serial+=1
			world._launch_pocket_drop(item,point,height,world.get_viewport().get_canvas_transform()*(point-Vector2(0,height)))
			affected_body(item.entity_id)
			return true
	return false

func _door_chaos(row:Dictionary,source:Dictionary={})->bool:
	if not world.luna_door.held() or not world.luna_door._available():return false
	for i in 12:
		var screen:=_random_screen(row)
		if not world.get_viewport_rect().has_point(screen) or not world.hud.hit(screen).is_empty():continue
		var point:Vector2=world._tool_floor_point("luna-door",screen) if source.is_empty() else world.get_viewport().get_canvas_transform().affine_inverse()*screen+Vector2(0,source.height)
		if point.is_finite() and world._place_showcase_tool("luna-door",point,world.actor.motion.elevation,Vector2.ZERO,0.,false,source):return true
	return false

func _capsule_chaos(row:Dictionary,screen:Vector2)->bool:
	var capsule=world.utility_artifacts.capsule
	if capsule.occupied():
		for i in 12:
			if capsule.use(screen):return true
			screen=_random_screen(row)
		return false
	for body in _nearby(row):
		if not capsule._can_capture(body):continue
		var aim:Vector2=world._hack_pick_rect(body).get_center()
		if capsule.use(aim):return true
	return false

func _care_chaos(row:Dictionary,source:Dictionary={})->bool:
	var u=world.utility_artifacts
	var actions:Array=["play","wash","sleep","treat"]
	while not actions.is_empty():
		var action:String=actions.pop_at(floori(_rand(row)*actions.size()))
		if u.apply_pet_care(action,source):return true
	return false

func _stamp_chaos(row:Dictionary,source:Dictionary={})->bool:
	var stamp=world.utility_artifacts.reality_stamp
	if stamp.current().is_empty():
		var tokens:Array=stamp.rows()
		while not tokens.is_empty():
			var token:Dictionary=tokens.pop_at(floori(_rand(row)*tokens.size()))
			if token.available and stamp.load_template(token.id):return true
		return false
	for body in _nearby(row,source):
		if (stamp.apply(body) if source.is_empty() else stamp.apply_ground(body,source)):
			affected_body(body.entity_id)
			return true
	# No duplication of the template and never remove an active mark.
	return stamp.unload_template()

func _scanner_chaos(row:Dictionary,source:Dictionary={})->bool:
	var bank=world.utility_artifacts.module_bank
	var holder:Node=world.ability_owner()
	var stock:Dictionary=holder.record.get_component("ABILITY_BANK").get("instances",{})
	for body in _nearby(row,source):
		if not world.utility_artifacts.reality_stamp.Runtime.living(body) and body.entity_id!=world.utility_artifacts.reality_stamp.LAMP_ID:continue
		var installed:Dictionary=body.record.get_component("ABILITY_SET").get("instances",{})
		var directions:Array=[true,false] if _rand(row)<.5 else [false,true]
		for extracting:bool in directions:
			var tokens:Array=(installed if extracting else stock).keys()
			while not tokens.is_empty():
				var token:String=tokens.pop_at(floori(_rand(row)*tokens.size()))
				if bank.move_instance(holder.entity_id,body.entity_id,token,extracting):
					affected_body(body.entity_id)
					return true
	return false

func _bestiary_chaos(row:Dictionary,ground:=false)->bool:
	var u=world.utility_artifacts
	u._observe_fauna()
	var records:Array=u._encountered.values()
	if records.is_empty():return false
	_clear_book()
	var book:=Bestiary.new()
	u.field_guide.get_parent().add_child(book)
	book.present(records,false)
	var known:Array=book._records
	if known.is_empty():
		book.queue_free()
		return false
	book._selected_id=known[floori(_rand(row)*known.size())].id
	book._refresh()
	book._close.release_focus()
	book.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	book.size=world.get_viewport_rect().size
	book.scale=Vector2.ONE*.5
	book.modulate.a=.78
	book.z_index=8
	_disable_panel_input(book,false)
	book.process_mode=Node.PROCESS_MODE_DISABLED
	_book_echo=book
	_book_ground=ground
	_book_age=0.
	_position_book()
	return true

func _position_book()->void:
	if not is_instance_valid(_book_echo):return
	var viewport:Vector2=world.get_viewport_rect().size
	var extent:Vector2=_book_echo._book.size*_book_echo.scale
	var origin:Vector2=world.luna_screen()
	if _book_ground:
		var source:=ground_source("bestiary")
		if not source.is_empty():origin=world.get_viewport().get_canvas_transform()*(Vector2(source.point)-Vector2(0,source.height+30.))
	# Keep the real book off the top vitals, minimap and bottom tool slot.
	# Anchor beside the source, not on top of Luna's face.
	var hero_rect:Rect2=world._hack_pick_rect(world.actor)
	var left:=minf(origin.x-extent.x-38.,hero_rect.position.x-extent.x-20.)
	var right:=maxf(origin.x+52.,hero_rect.end.x+20.)
	var x:=right if right+extent.x<viewport.x-15. else left
	var y:=clampf(origin.y-extent.y*.42,155.,maxf(155.,viewport.y-extent.y-108.))
	var top:=Vector2(clampf(x,12.,maxf(12.,viewport.x-extent.x-12.)),y)
	_book_echo.position=top-_book_echo._book.position*_book_echo.scale

func _clear_book()->void:
	if is_instance_valid(_book_echo):_book_echo.queue_free()
	_book_echo=null

func _present_book(dt:float)->void:
	if not is_instance_valid(_book_echo):return
	_book_age+=dt
	if _book_age>1.3 or not world.pause_world.mode.is_empty() or (not _book_ground and world.hud.active_tool()!="bestiary") or (_book_ground and ground_source("bestiary").is_empty()):
		_clear_book()
		return
	_position_book()
	_book_echo.modulate.a=.78*(1.-smoothstep(.85,1.3,_book_age))

# A glitched wand uses the real parameter gateway, not a bypass of
# permissions or an invisible UI mutation. Short half-scale editor echoes
# show the actual fields changed without seizing pointer, focus or pause.
func _wand_chaos(row:Dictionary,source:Dictionary={})->bool:
	var candidates:Array[Body]=[]
	for identity:String in world.entities.list_ids():
		var body:=world.entities.get_entity(identity) as Body
		if not is_instance_valid(body) or body==world.actor or body.is_attached() or body.has_passenger() or body.stowed:continue
		if not (world._hack_body_reachable(body) if source.is_empty() else world._hack_body_visible(body) and ground_line(source,body.position,body.motion.elevation,world.MEADOW_HACK_REACH)):continue
		if body.record.category not in ["player","fox","turtle","cat","food","drink","prop"]:continue
		if world._hack_pick_rect(body).has_area():candidates.append(body)
	var changed:=0
	var count:=mini(candidates.size(),clampi(ceili(candidates.size()*.58)+floori(_rand(row)*2.),2,5))
	for k in count:
		var body:Body=candidates.pop_at(mini(candidates.size()-1,floori(_rand(row)*candidates.size())))
		var keys:Array=["size","mass","gravity_scale","bounciness"] if body.record.category in ["food","drink","prop"] else ["size","mass","speed","gravity_scale","bounciness"]
		while not keys.is_empty():
			var key:String=keys.pop_at(mini(keys.size()-1,floori(_rand(row)*keys.size())))
			if not body.can_edit_parameter(key):continue
			if source.is_empty() and not world.wand_policy.authorize(world.actor,body,world.actor.location_id,world.projection,world.access,world.parameters,key,world.MEADOW_HACK_REACH):continue
			var field:Dictionary=world.parameters.get_spec(body.record.category,key).duplicate()
			if field.is_empty() or field.get("readonly",false) or not field.has("min") or not field.has("max"):continue
			var before:=float(body.get_parameter(key))
			var v:=before*lerpf(.55,1.8,_rand(row))
			if key=="gravity_scale":v=lerpf(.25,2.4,_rand(row))
			elif key=="bounciness":v=lerpf(.12,.95,_rand(row))
			v=clampf(v,float(field.min),float(field.max))
			if absf(v-before)<.05:v=clampf(before+.3,float(field.min),float(field.max))
			if key=="size" and not body.can_set_size(v):continue
			if not (world.request_wand_parameter_edit(body.entity_id,key,v) if source.is_empty() else world.rift_ground_wand_edit(source,body,key,v)):continue
			var after:=float(body.get_parameter(key))
			if is_equal_approx(before,after):continue
			if key=="size":world._retarget_wand_size(body,after,before)
			field.value=after
			_show_hack_panel(body,field,before,after,changed)
			changed+=1
			break
	return changed>0

func _disable_panel_input(node:Node,dim_buttons:=true)->void:
	if node is Control:
		node.mouse_filter=Control.MOUSE_FILTER_IGNORE
		node.focus_mode=Control.FOCUS_NONE
	if dim_buttons and node is BaseButton:node.disabled=true
	for child in node.get_children():_disable_panel_input(child,dim_buttons)

func _show_hack_panel(body:Body,field:Dictionary,before:float,after:float,slot:int)->void:
	var art:Sprite2D=world._visual_for_target(body.entity_id)
	if not is_instance_valid(art) or art.texture==null:return
	for i in range(_hack_panels.size()-1,-1,-1):
		if _hack_panels[i].id==body.entity_id:_remove_hack_panel(i)
	while _hack_panels.size()>=6:_remove_hack_panel(0)
	var panel:=Editor.new()
	world.editor.get_parent().add_child(panel)
	var title:String=body.record.display_name
	panel.open_target(body.entity_id,{"title":title,"subtitle":"%.2f → %.2f"%[before,after],"portrait":art.texture,"tabs":{"Физика":[field]},"rift_preview":true},Vector2.ZERO,world.get_viewport_rect().size)
	panel.scale=Vector2.ONE*.5
	panel.modulate.a=.69
	panel.z_index=8
	_disable_panel_input(panel)
	panel.process_mode=Node.PROCESS_MODE_DISABLED
	affected_body(body.entity_id)
	_hack_panels.append({"id":body.entity_id,"panel":panel,"age":0.0,"slot":slot})

func _remove_hack_panel(i:int)->void:
	var row:Dictionary=_hack_panels.pop_at(i)
	if is_instance_valid(row.panel):row.panel.queue_free()

func _clear_hack_panels()->void:
	while not _hack_panels.is_empty():_remove_hack_panel(_hack_panels.size()-1)

func _present_hack_panels(dt:float)->void:
	var occupied:Array[Rect2]=[]
	var targets:Array[Rect2]=[]
	for entry:Dictionary in _hack_panels:
		var art:Sprite2D=world._visual_for_target(entry.id)
		if is_instance_valid(art) and art.is_visible_in_tree() and art.texture!=null:targets.append(art.get_global_transform_with_canvas()*Sockets.visible_bounds(art))
	for i in range(_hack_panels.size()-1,-1,-1):
		var row:Dictionary=_hack_panels[i]
		var art:Sprite2D=world._visual_for_target(row.id)
		row.age=float(row.age)+dt
		if row.age>1.0 or not is_instance_valid(art) or not art.is_visible_in_tree() or not world.pause_world.mode.is_empty():
			_remove_hack_panel(i)
			continue
		var panel:Control=row.panel
		var rect:Rect2=art.get_global_transform_with_canvas()*Sockets.visible_bounds(art)
		var extent:=panel.size*panel.scale
		var screen_size:Vector2=world.get_viewport_rect().size
		var lower:=Vector2(12.,125.)
		var upper:=(screen_size-extent-Vector2(12.,112.)).max(lower)
		var right:=Vector2(rect.end.x+12.,rect.get_center().y-extent.y*.5)
		var left:=Vector2(rect.position.x-extent.x-12.,right.y)
		var above:=Vector2(rect.get_center().x-extent.x*.5,rect.position.y-extent.y-10.)
		var below:=Vector2(above.x,rect.end.y+10.)
		var candidates:Array[Vector2]=[right,left,above,below,right-Vector2(0,extent.y+10.),right+Vector2(0,extent.y+10.),left-Vector2(0,extent.y+10.),left+Vector2(0,extent.y+10.)]
		var best:=right.clamp(lower,upper)
		var best_score:=INF
		for point:Vector2 in candidates:
			point=point.clamp(lower,upper)
			var card:=Rect2(point,extent)
			var score:=point.distance_to(right)*.05
			for avoid:Rect2 in targets:score+=card.intersection(avoid.grow(4.)).get_area()*2.
			for avoid:Rect2 in occupied:score+=card.intersection(avoid.grow(5.)).get_area()*3.
			if score<best_score:
				best_score=score
				best=point
		panel.position=best
		occupied.append(Rect2(best,extent))
		panel.modulate.a=.69*(1.-smoothstep(.72,1.0,float(row.age)))

# A corrupted gravity gun emits a wide physical field: on alternating
# pulses all visible, loose movable objects pull inward or scatter outward.
# The same wall, body, mass and impulse rules still govern every object.
func _gravity_wave(row:Dictionary,source:Dictionary={})->bool:
	if world.world_clock.scale()<=0.:return false
	if source.is_empty() and (not world.observer.luna_eyes_open or world.actor.is_attached() or world.actor.has_passenger()):return false
	var spread:=int(row.seed)%2==0
	var fired:=false
	var actor:Body=world.actor
	var viewport:Rect2=world.get_viewport_rect()
	for identity:String in world.entities.list_ids():
		var body:=world.entities.get_entity(identity) as Body
		if not is_instance_valid(body) or body==actor or body.record.category not in ["food","drink","prop"] or not body.get_parameter("pickable") or not world.utility_artifacts._pullable(body,actor):continue
		if not (world.utility_artifacts._pull_line(body,actor) if source.is_empty() else ground_line(source,body.position,body.motion.elevation,450.)):continue
		var art:Sprite2D=world._visual_for_target(identity)
		if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture==null:continue
		if not viewport.intersects(art.get_global_transform_with_canvas()*Sockets.visible_bounds(art)):continue
		var origin:Vector2=actor.position if source.is_empty() else source.point
		var outward:=origin.direction_to(body.position)
		if outward.is_zero_approx():outward=Vector2.from_angle(_rand(row)*TAU)
		var heading:=outward.rotated(lerpf(-.55,.55,_rand(row))) if spread else -outward
		var mass:=body._total_mass()
		var impulse:=heading*lerpf(93.,170.,_rand(row))*minf(mass,2.4)
		var vertical:=lerpf(23.,45.,_rand(row))*minf(mass,2.4)
		if body.apply_impulse(impulse,vertical):
			affected_body(body.entity_id)
			fired=true
	# Artifacts have their own physical identities, not Entity records.
	# Inert carried tools and the anchored door cannot become targets.
	var tools:Dictionary=world.loose_tools.physical(world)
	var ids:Array=tools.keys()
	ids.sort()
	for id:String in ids:
		if id==source.get("id","gravity-gun"):continue
		var item:Dictionary=tools[id]
		var art:Sprite2D=item.art
		if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture==null:continue
		if not viewport.intersects(art.get_global_transform_with_canvas()*Sockets.visible_bounds(art)):continue
		var origin:Vector2=actor.position if source.is_empty() else source.point
		if source.is_empty():
			if world._entity_location(item.point)!=actor.location_id or not Body.segment_clears_walls(Vector3(origin.x,origin.y,actor.motion.elevation+26.),Vector3(item.point.x,item.point.y,item.height+10.),world._walls):continue
		elif not ground_line(source,item.point,item.height):continue
		var outward:Vector2=origin.direction_to(item.point)
		if outward.is_zero_approx():outward=Vector2.from_angle(_rand(row)*TAU)
		var heading:=outward.rotated(lerpf(-.55,.55,_rand(row))) if spread else -outward
		if world.loose_tools.push(world,id,heading*lerpf(93.,170.,_rand(row)),lerpf(115.,165.,_rand(row))):
			_affected_bursts[tool_key(id)]=true
			_trigger_burst(tool_key(id),art)
			fired=true
	return fired

func tick(dt:float)->void:
	if geometry.is_empty() and states.is_empty():return
	if not is_instance_valid(world.actor) or not world.pause_world.mode.is_empty():return
	var clock:float=world.world_clock.sim_delta(dt)
	var personal:float=world.world_clock.luna_delta(dt)
	if clock<=0. and personal<=0.:return
	_clock+=maxf(clock,personal)
	if not geometry.is_empty():
		var id:String=world.actor.entity_id
		var head:=_head_rift(world.actor)
		if not head.is_empty() and not bool(_head_inside.get(id,false)):
			_add(body_key(id),"luna",head,float(world.actor.get_parameter("size")))
		_head_inside[id]=not head.is_empty()
		observe_drag()
	for key:String in states.keys():
		var row:Dictionary=states[key]
		var body:Body=world.entities.get_entity(key.trim_prefix(BODY_PREFIX)) as Body if key.begins_with(BODY_PREFIX) else null
		if key.begins_with(BODY_PREFIX) and not is_instance_valid(body):
			states.erase(key)
			continue
		var elapsed:=clock
		if row.kind=="luna" and body==world.actor:elapsed=personal*body.local_time_scale()
		if elapsed<=0.:continue
		row.remaining=maxf(0.,float(row.remaining)-elapsed)
		if row.has("lift_remaining"):row.lift_remaining=maxf(0.,float(row.lift_remaining)-elapsed)
		if float(row.remaining)<=0.:
			if row.kind!="luna" or _restore_luna(body,row):states.erase(key)
			continue
		row.delay=maxf(0.,float(row.delay)-elapsed)
		if row.delay>0.:continue
		var pacing:=_rand(row)
		row.delay=lerpf(1.05,2.15,pacing/.32) if row.kind=="tool" and pacing<.32 else lerpf(DELAY_MIN,DELAY_MAX,pacing)
		row.pulse=int(row.pulse)+1
		var changed:=false
		if row.kind=="luna":changed=_luna_pulse(body,row)
		elif row.kind=="tool":changed=_tool_pulse(key.trim_prefix(TOOL_PREFIX),row)
		if changed:actions[key]=int(actions.get(key,0))+1
		if world.history_jump_pending:break

func affected_body(identity:String)->void:
	var art:Sprite2D=world.moon._sprite if world.actor.entity_id==identity else world._visual_for_target(identity)
	if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture==null:return
	_affected_bursts[body_key(identity)]=true
	_trigger_burst(body_key(identity),art)

func _trigger_burst(key:String,art:Sprite2D)->void:
	if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture==null:return
	if not _bursts.has(key):_bursts[key]=Glitch.new()
	var burst:Glitch=_bursts[key]
	if burst.art==art and (burst.duration>0. or burst._warm_frames>0):return
	if art.self_modulate.a<=.01:return
	burst.trigger(art,2.6)

func _state_burst(key:String,art:Sprite2D,row:Dictionary)->void:
	if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture==null:return
	if _last_pulse.get(key,-1)!=row.pulse or (_bursts.has(key) and _bursts[key].art!=art):
		_last_pulse[key]=row.pulse
		_trigger_burst(key,art)

func _clear_hud_bursts()->void:
	for key:String in _hud_bursts:
		var data:Dictionary=_hud_bursts[key]
		data.glitch.clear()
		if is_instance_valid(data.art):data.art.queue_free()
	_hud_bursts.clear()
	_hud_last_pulse.clear()

func _tool_art(id:String)->Sprite2D:
	if id in ["wand","wand-copy"]:
		if tool_identity("wand")==id:return world._ground_wand if not world.projection.carried else null
		var physical:=WandPair.DUPLICATE if id=="wand-copy" else WandPair.ORIGINAL
		return world.duplication_lake.visual_for(physical)

	var row:Dictionary=world._showcase_ground.get(id,{})
	return row.get("icon") as Sprite2D

# HUD/drag captures use the same approved cel as physical sprites. The
# original HUD is drawn normally between bursts; never coat it in TV static.
func _present_hud(dt:float)->void:
	var hud=world.hud
	if not is_instance_valid(hud) or not hud.is_visible_in_tree() or hud.map_large or hud.surveying or not world.pause_world.mode.is_empty():
		_clear_hud_bursts()
		return
	var used:Dictionary={}
	for i in hud.rift_icon_calls.size():
		var call:Dictionary=hud.rift_icon_calls[i]
		var row:Dictionary=states.get(call.key,{})
		if row.is_empty() or float(row.remaining)<=0.:continue
		var active:bool=call.get("drag",false) or (row.kind=="tool" and hud_key(hud.active_tool())==call.key and world.tool_is_carried(hud.active_tool()))
		if not active:continue
		var slot:String=str(call.key)+":"+str(i)
		used[slot]=true
		if not _hud_bursts.has(slot):
			var proxy:=Sprite2D.new()
			proxy.name="RiftIconCel"
			proxy.centered=false
			proxy.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
			proxy.hide()
			hud.add_child(proxy)
			_hud_bursts[slot]={"art":proxy,"glitch":Glitch.new()}
		var data:Dictionary=_hud_bursts[slot]
		var proxy:Sprite2D=data.art
		var burst:Glitch=data.glitch
		proxy.texture=call.texture
		proxy.modulate=call.get("tint",Color.WHITE)
		var rect:Rect2=call.rect
		proxy.transform=call.transform*Transform2D(0.,rect.size/call.texture.get_size(),0.,rect.position)
		proxy.z_index=9 if call.get("drag",false) else 3
		if _hud_last_pulse.get(slot,-1)!=row.pulse:
			_hud_last_pulse[slot]=row.pulse
			proxy.show()
			burst.trigger(proxy,2.4)
		if burst.duration>0. or burst._warm_frames>0:
			proxy.show()
			burst.present(proxy,dt)
		else:proxy.hide()
	for slot:String in _hud_bursts.keys():
		if used.has(slot):continue
		var data:Dictionary=_hud_bursts[slot]
		data.glitch.clear()
		if is_instance_valid(data.art):data.art.queue_free()
		_hud_bursts.erase(slot)
		_hud_last_pulse.erase(slot)

func _visible_art(art:Variant)->bool:
	return is_instance_valid(art) and art is Sprite2D and art.is_visible_in_tree() and art.texture!=null and world.get_viewport_rect().grow(12.).intersects(art.get_global_transform_with_canvas()*Sockets.visible_bounds(art))

func present(dt:float)->void:
	prism_echo_remaining=maxf(0.,prism_echo_remaining-dt)
	_present_hack_panels(dt)
	_present_book(dt)
	if geometry.is_empty() and states.is_empty() and _bursts.is_empty() and _hud_bursts.is_empty():return
	for material:ShaderMaterial in _tears.values():material.set_shader_parameter("tick",_clock)
	# The tear is the only white-noise surface. Actual bodies retain their
	# original art and transform, except for the brief shared cel capture.
	for key:String in _bursts.keys():
		var burst:Glitch=_bursts[key]
		if not world.pause_world.mode.is_empty() or not _visible_art(burst.art) or (not states.has(key) and not _affected_bursts.has(key)):
			burst.clear()
			_bursts.erase(key)
			_last_pulse.erase(key)
			_affected_bursts.erase(key)
	for key:String in states:
		var row:Dictionary=states[key]
		if float(row.remaining)<=0.:continue
		var art:Sprite2D
		if row.kind=="luna":
			var identity:=key.trim_prefix(BODY_PREFIX)
			art=world.moon._sprite if world.actor.entity_id==identity else world._visual_for_target(identity)
		elif row.kind=="item":
			var body:=world.entities.get_entity(key.trim_prefix(BODY_PREFIX)) as Body
			if is_instance_valid(body) and not body.stowed:art=world._visual_for_target(body.entity_id)
		elif row.kind=="tool":
			var tool:=key.trim_prefix(TOOL_PREFIX)
			if tool in ["wand","wand-copy"] or not world.tool_is_carried(tool):art=_tool_art(tool)
		if world.pause_world.mode.is_empty() and _visible_art(art):_state_burst(key,art,row)
	for key:String in _bursts.keys():
		var burst:Glitch=_bursts[key]
		if burst.duration>0. or burst._warm_frames>0:
			burst.present(burst.art,dt)
		else:
			_affected_bursts.erase(key)
			if not states.has(key):
				burst.clear()
				_bursts.erase(key)
	if not states.is_empty():_present_hud(dt)
	else:_clear_hud_bursts()
