extends Node2D
## F6 authored anomaly. The geometry is a vertical tear, not a portal:
## physical head/held art enters it, then the same identity gets a finite
## corrupting lease. This lease is entirely in the common profile/history.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Sockets=preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd")
const Travel=preload("res://alpha2d/scripts/meadows/meadow_travel.gd")
const WandPair=preload("res://alpha2d/scripts/skeleton/wand_pair_2d.gd")
const Tools=preload("res://alpha2d/scripts/meadows/meadow_tool_showcase.gd")
const Editor=preload("res://alpha2d/ui/meadows_slice/meadow_editor.gd")
const Glitch=preload("res://alpha2d/scripts/meadows/meadow_wand_glitch.gd")
const TearShader=preload("res://alpha2d/assets/meadows_slice/fx/rift_noise.gdshader")
const Puddles=preload("res://alpha2d/scripts/meadows/meadow_potion_puddles.gd")
const ColorStates=preload("res://alpha2d/scripts/meadows/meadow_color_states.gd")
var puddles:=Puddles.new()
const DURATION:=60.0
const LIMIT:=24
const DELAY_MIN:=2.0
const DELAY_MAX:=5.0
const HEAD_UV:=Vector2(.5,.27)
const BODY_PREFIX:="B:"
const TOOL_PREFIX:="T:"
# Each sequence has a semantic arc; the seed chooses only its details.
const SCENES:={"compass":5,"gravity-gun":6,"hourglass":7,"camera":5,"prism":6,"laptop":3,"catalog":5,"portal-gun":6,"remote":4,"flute":5,"mia-lab":4,"tamagotchi":8}
var world:Node
var geometry:Dictionary={}
var states:Dictionary={}
var _tears:Dictionary={}
var _tear_art:Dictionary={}
var _tear_rear:Dictionary={}
var _bursts:Dictionary={}
var _affected_bursts:Dictionary={}
var _hud_bursts:Dictionary={}
var _hud_last_pulse:Dictionary={}
var _hack_panels:Array[Dictionary]=[]
const HACK_ECHO_HUES:=[.98,.065,.145,.37,.49,.61,.74,.87]
var _hack_echo_next_color:=0
const PRISM_PULSE_SECONDS:=0.5
const PRISM_TWITCH_UV:=Vector2(.009,.012)
var _last_pulse:Dictionary={}
var _head_inside:={}
var _lean_owner:Node2D
var _dip_frame: int = -1
var _dip_id:=""
var _dip_phase:=""
var _dip_side:=0.
var _dip_timer:=0.
var _dip_retry:=0.
var _dip_origin:=Vector2.ZERO
var _dip_anchor:=Vector2.ZERO
var _dip_previous_distance:=INF
var _dip_align_timer:=0.
var _dip_noise:=0.
var _drag_inside:=""
var _drag_rift:=""
var _clock:=0.0
var _rng:=RandomNumberGenerator.new()
var actions:Dictionary={} # diagnostic actual mutations, not game state

func setup(owner:Node)->void:
	world=owner
	world.layer.add_child(puddles)
	puddles.setup(world)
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
	_tear_art[spec.id]=root
	var shape:=outline(spec)
	for tint:Color in [Color("#56d7e9"),Color("#e874ce"),Color.WHITE]:
		var poly:=Polygon2D.new()
		poly.polygon=shape
		poly.color=tint
		if tint!=Color.WHITE:
			var outline_material:=CanvasItemMaterial.new()
			outline_material.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
			poly.material=outline_material
			poly.position=Vector2(-2.2,-.8) if tint==Color("#56d7e9") else Vector2(2.2,.9)
		else:
			var mat:=ShaderMaterial.new()
			mat.shader=TearShader
			poly.material=mat
			_tears[spec.id]=mat
		root.add_child(poly)
	# A second depth plane leaves Luna's shoulders and feet in front of
	# the tear during a physical head dip, without changing its outline.
	var rear:Array[Polygon2D]=[]
	for i in 3:
		var part:Polygon2D=root.get_child(i).duplicate()
		part.z_index=-2
		part.hide()
		root.add_child(part)
		rear.append(part)
	_tear_rear[spec.id]=rear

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

static func valid_state(raw:Variant,ids:Dictionary,rifts:Dictionary,available:Array,size_limits:Dictionary,lake:Dictionary,addresses:Array=[],public_destinations:Array=[])->bool:
	if not raw is Dictionary or raw.size()>LIMIT:return false
	for key in raw:
		var row:Variant=raw[key]
		if not key is String or not row is Dictionary:return false
		var required:=["kind","rift","remaining","delay","seed","pulse","original_size"]
		if not required.all(func(k):return row.has(k)):return false
		var allowed:=required+["gravity_active","lift_remaining"] if key==tool_key("compass") else required.duplicate()
		var scene_id:String=key.trim_prefix(TOOL_PREFIX)
		if key.begins_with(TOOL_PREFIX) and SCENES.has(scene_id):allowed.append("sequence")
		if key==tool_key("luna-door"):
			allowed.append_array(["door_base","door_target"])
			if row.has("door_base")!=row.has("door_target"):return false
			if row.has("door_base") and (not row.door_base is String or not row.door_base in addresses or not row.door_target is String or not row.door_target in public_destinations):return false
		if row.has("sequence"):
			var seq:Variant=row.sequence
			if not SCENES.has(scene_id) or not seq is Dictionary or seq.size()!=(5 if scene_id=="hourglass" else 4) or not _number(seq.get("step"),1.,float(SCENES[scene_id]-1)) or int(seq.step)!=float(seq.step):return false
			if not _number(seq.get("base"),0.,8.) or not _number(seq.get("owned"),0.,8.):return false
			if scene_id=="hourglass" and not seq.get("luna") is bool:return false
			if scene_id=="laptop" and (int(seq.base)!=float(seq.base) or seq.base>3.):return false
			if scene_id=="camera" and (seq.base not in [0.,1.] or seq.owned not in [0.,1.]):return false
			if scene_id=="prism" and (not _number(seq.base,1.,6.6) or not _number(seq.owned,1.,6.6)):return false
			var uv:Variant=seq.get("uv")
			if not uv is Array or uv.size()!=2 or not uv.all(func(n):return _number(n,.12,.89)):return false
		if not row.keys().all(func(k):return k in allowed):return false
		if row.has("gravity_active")!=row.has("lift_remaining"):return false
		if row.has("gravity_active") and not row.gravity_active is bool:return false
		if row.has("lift_remaining") and (not _number(row.lift_remaining,0.,.44) or (row.lift_remaining>0. and not row.gravity_active)):return false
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
	_cancel_dip()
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
	row.delay=lerpf(1.,2.5,_rand(row)) if kind=="luna" else lerpf(DELAY_MIN,DELAY_MAX,_rand(row))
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
	var pin:Vector2=Sockets.art_pin(art,"rift_head",HEAD_UV)
	if body==world.actor and dip_busy() and _dip_frame>=0:pin=world.moon.peek_pin(_dip_frame,_dip_side,body.motion.elevation)
	var head:Vector2=world.layer.to_local(pin)
	for id:String in geometry:
		var spec:Dictionary=geometry[id]
		if body.location_id!=spec.location or not spec.footprint.grow_individual(108.*body.body_size,0.,108.*body.body_size,0.).has_point(body.position):continue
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
		if spec.location!=world.actor.location_id or world.actor.position.distance_to(spec.point)>world.WandPolicy.REACH_PX:continue
		# A held drawing can enter the visible vertical face above its foot.
		# When the hand is already alongside the tear, the direct cursor
		# position may be on its face rather than on the floor beneath it.
		# Keep the real depth requirement for ordinary ground-address drags.
		var face:=_projected_polygon(spec)
		var cursor_world:Vector2=inverse*hud.drag_screen
		var face_reach:bool=absf(world.actor.position.y-spec.point.y)<=spec.depth+5. and Geometry2D.is_point_in_polygon(cursor_world,face)
		if absf(ground.y-spec.point.y)>spec.depth+5. and not face_reach:continue
		var reach_from:=Vector3(world.actor.position.x,world.actor.position.y,world.actor.motion.elevation+13.)
		var reach_to:=Vector3(spec.point.x,spec.point.y,spec.bottom+10.)
		if not Body.segment_clears_walls(reach_from,reach_to,world._walls):continue
		if not Geometry2D.intersect_polygons(projected,face).is_empty():return id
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
		if point.distance_to(body.position)<50.:continue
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
	if dip_busy() or not _body_available(body) or world.bag_traveler.active() or world.utility_artifacts.portals.has_pending_routes() or not world._drag_id.is_empty() or world.utility_artifacts.pull_held() or world.luna_door.running() or world.player_life.active():return false
	var base:=float(row.original_size)
	# Each jump and resize is a single physical commit, with alternating size extremes.
	var size:=base*lerpf(.45,.85,_rand(row)) if float(body.get_parameter("size"))>=base else base*lerpf(1.25,2.1,_rand(row))
	var limits:Dictionary=body.record.registry.get_spec(body.record.category,"size")
	size=clampf(size,float(limits.min),float(limits.max))
	return _teleport(body,row,size) or _place_size(body,size)

func _restore_luna(body:Body,row:Dictionary)->bool:
	if not is_instance_valid(body):return true
	var size:=float(row.original_size)
	if is_equal_approx(float(body.get_parameter("size")),size):return true
	return _place_size(body,size) or _teleport(body,row,size)

func ground_source(id:String,allow_airborne:=false)->Dictionary:
	# Return the exact physical identity, never an inventory icon or a
	# preview. The non-retained lake wand has its own projection and motion.
	if not is_instance_valid(world.actor) or not contaminated_identity(id) or not world._drag_id.is_empty():return {}
	var point:Vector2
	var height:float
	var art:Sprite2D
	var airborne:=false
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
		if item.is_empty() or (not item.drop.grounded and not allow_airborne):return {}
		airborne=not item.drop.grounded
		if item.has("appearance") and not item.appearance.ready_to_use():return {}
		point=item.point
		height=item.drop.elevation
		art=item.icon
	if world._entity_location(point)!=world.actor.location_id or not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture==null:return {}
	if not world.get_viewport_rect().intersects(art.get_global_transform_with_canvas()*Sockets.visible_bounds(art)):return {}
	return {"id":id,"point":point,"height":height,"location":world.actor.location_id,"in_flight":airborne}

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
	var live:=ground_source(source.id,source.get("in_flight",false))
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
	if SCENES.has(id):return _scene_pulse(id,row,source)
	match id:
		"wand","wand-copy":return _wand_chaos(row,source)
		"time-button":return _time_chaos(row,true)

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
		"luna-door":return _door_ground_chaos(row,source)
	return false

# An episode remains bound to its real selected/loose artifact. A dormant
# slot does not execute or retain a reversible camera/time/gravity lease.
func _scene_available(id:String)->bool:
	if not held_source(id).is_empty():return true
	if world.tool_is_carried(id):return false
	var item:Dictionary=world._showcase_ground.get(id,{})
	return not item.is_empty() and world._entity_location(item.point)==world.actor.location_id and _visible_art(item.icon)

func _finish_scene(id:String,row:Dictionary)->void:
	var seq:Dictionary=row.get("sequence",{})
	if seq.is_empty():return
	if id=="compass":
		row.gravity_active=false
		row.lift_remaining=0.
	elif id=="hourglass":
		if not world.world_clock.superposition_active() and is_equal_approx(world.world_clock.scale(),float(seq.owned)):
			world.world_clock.set_pace_scale(float(seq.base))
		if world.world_clock.affects_luna:world.world_clock.affects_luna=bool(seq.get("luna",false))
	elif id=="camera" and world.utility_artifacts.camera_locked==bool(seq.owned):
		if world.utility_artifacts.camera_locked!=bool(seq.base):world.utility_artifacts._toggle_camera_effect()
	row.erase("sequence")

func _scene_pulse(id:String,row:Dictionary,source:Dictionary)->bool:
	if not world.rift.source_live(source):return false
	var u=world.utility_artifacts
	var seq:Dictionary=row.get("sequence",{})
	if seq.is_empty():
		var base:float=0.
		match id:
			"hourglass":base=world.world_clock.scale()
			"camera":base=float(u.camera_locked)
			"prism":base=world._prism_zoom_target
			"laptop":base=floorf(_rand(row)*4.)
		seq={"step":0,"base":base,"owned":base,"uv":[.50,.52]}
		if id=="hourglass":seq.luna=world.world_clock.affects_luna
	var phase:=int(seq.step)
	var delay:=1.
	var changed:=true
	match id:
		"compass":
			if phase==4:
				_finish_scene(id,row)
				return true
			row.gravity_active=true
			# Two full lift/fall arcs, never random permanent compass setting.
			row.lift_remaining=.40 if phase%2==0 else 0.
			if phase%2==0:
				for identity:String in world.entities.list_ids():
					var body:Body=world.entities.get_entity(identity) as Body
					if not is_instance_valid(body) or body.stowed or not body.get_parameter("alive") or body.record.category not in ["player","fox","turtle","cat"]:continue
					if world._entity_location(body.position)==source.location and world.get_viewport_rect().grow(12.).has_point(world.get_viewport().get_canvas_transform()*(body.position-Vector2(0,body.motion.elevation))):
						affected_body(identity,true)
			delay=.40 if phase%2==0 else 1.18
			u.compass_feedback=1.25
		"gravity-gun":
			# pull-pull-throw, then again. The same real targets can return
			# from a previous impulse; reject only ineligible world bodies.
			var spread:=phase%3==2
			changed=_gravity_wave(row,source,spread)
			delay=.66 if spread else .19
		"hourglass":
			if world.world_clock.superposition_active() or u.hourglass_dragging:return false
			if phase==6:
				_finish_scene(id,row)
				return true
			var speed:float=.18 if phase==0 or phase==5 else 7.
			changed=world.world_clock.set_pace_scale(speed)
			world.world_clock.affects_luna=true
			seq.owned=speed
			if phase in [1,2,3,4]:
				# A corrupted calendar stutters through actual daylight phases,
				# not a false overlay; the physics clock still advances normally.
				var times:=[400.,785.,1120.,60.]
				world.world_clock.set_time_of_day(times[phase-1]+_rand(row)*25.)
			delay=.72 if phase==0 or phase==5 else .38
		"camera":
			if phase==4:
				_finish_scene(id,row)
				return true
			changed=u.corrupt_camera(source)
			seq.owned=float(u.camera_locked)
			delay=lerpf(.82,1.08,_rand(row))
		"prism":
			# A fixed optical center, little registration twitches, three
			# half-second pulses with a real rest between. No zoom lease.
			if not source.get("held",false) and source.get("in_flight",false):return false
			if phase==5:
				_finish_scene(id,row)
				return true
			var directions:=[Vector2.LEFT,Vector2(1.,-.6),Vector2(.25,1.)]
			var dir:Vector2=directions[int(phase/2.)] if phase%2==0 else Vector2.ZERO
			var uv:=Vector2(.50,.52)+dir*PRISM_TWITCH_UV*lerpf(.72,1.,_rand(row))
			seq.uv=[uv.x,uv.y]
			seq.owned=seq.base
			delay=PRISM_PULSE_SECONDS if phase%2==0 else lerpf(.55,.82,_rand(row))
		"laptop":
			changed=_notebook_chaos(row,source,(int(seq.base)+phase)%4)
			delay=lerpf(.45,.72,_rand(row))
		"portal-gun":
			if phase in [3,5]:
				changed=_portal_under_scene(row,source,phase==5)
				delay=.22 # next phase waits for the real crossing/landing
			else:
				changed=_portal_relocate(row,source,phase%2)
				delay=lerpf(.18,.32,_rand(row))
		"tamagotchi":
			# Physical ball alternates the same capture/release transaction
			# with a real bouncy supported leap across the visible region.
			var held:bool=source.get("held",false)
			var exchange:=held or phase%2==0
			if exchange and not held:world.loose_tools.velocities.erase("tamagotchi")
			changed=_capsule_ground_chaos(row,source) if exchange else _capsule_hop(row,source,phase)
			if not changed and not held:changed=_capsule_hop(row,source,phase)
			delay=.28 if exchange else .85
		"mia-lab":
			changed=_lab_chaos(row,source,phase)
			delay=lerpf(.43,.68,_rand(row))
		"remote":
			changed=_remote_ground_chaos(row,source,phase)
			delay=.30 # the rain/print transaction owns its own completion
		"flute":
			match phase:
				0,2,4:
					var phrase:=""
					var glyphs:="UDLR"
					for i in 3:phrase+=glyphs[floori(_rand(row)*4.)]
					changed=world.flute.rift_phrase(source,phrase)
					delay=lerpf(.52,.75,_rand(row))
				1:
					changed=world.flute.rift_phrase(source,world.flute.Music.PHRASES.M02)
					delay=2.15 # a sustained actual attraction around the source
				3:
					changed=world.flute.rift_phrase(source,world.flute.Music.PHRASES.M11)
					if changed:world.flute.perform_ground(source)
					delay=.90
		"catalog":
			changed=_catalog_chaos(row,source)
			# The real printer owns its transaction, the next print waits
			# until actual completion instead of fabricating a creature.
			delay=.25
	if not changed:return false
	seq.step=phase+1
	if seq.step>=int(SCENES[id]):
		row.erase("sequence")
	else:
		row.sequence=seq
		row.delay=delay
	return changed

# Pulse phase comes from the same saved world-time sequence and delay.
# An inactive inventory slot or airborne/remote prism never reveals text.
func prism_pulse_progress()->float:
	var row:Dictionary=states.get(tool_key("prism"),{})
	var seq:Dictionary=row.get("sequence",{})
	if seq.is_empty() or int(seq.step)%2==0 or float(row.remaining)<=0.:return -1.
	if row.delay<=0. or row.delay>PRISM_PULSE_SECONDS:return -1.
	if held_source("prism").is_empty() and ground_source("prism").is_empty():return -1.
	return clampf(1.-float(row.delay)/PRISM_PULSE_SECONDS,0.,1.)

func prism_scene_center()->Vector2:
	var progress:=prism_pulse_progress()
	if progress<0. or held_source("prism").is_empty():return Vector2.INF
	var seq:Dictionary=states[tool_key("prism")].sequence
	var delta:=Vector2(seq.uv[0],seq.uv[1])-Vector2(.50,.52)
	# Discrete little steps around the current center, returning to it;
	# never mutate the pane's drag target or camera.
	var beats:=[0.,1.,.55,0.,-.35,.4,.18,0.]
	return Vector2(.50,.52)+delta*beats[mini(7,floori(progress*8.))]

func prism_ground_pulse()->Dictionary:
	var progress:=prism_pulse_progress()
	if progress<0.:return {}
	var source:=ground_source("prism")
	if source.is_empty():return {}
	source.progress=progress
	return source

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

func compass_multiplier()->float:
	var row:Dictionary=states.get(tool_key("compass"),{})
	if row.has("sequence"):return -.85 if compass_lifting() else 1.65
	# Legacy saves with an old one-shot inversion retain their original law.
	return -.5 if compass_lifting() else float(world.utility_artifacts.FIELD_STRENGTHS[world.utility_artifacts.gravity_index])

func _portal_relocate(row:Dictionary,source:Dictionary,slot:int)->bool:
	var portals=world.utility_artifacts.portals
	var size:=lerpf(1.02,1.30,_rand(row))
	for i in 28:
		if portals.place_ground_corruption(source,_ground_point(row,source),slot,size):return true
	return false

func _portal_under_scene(row:Dictionary,source:Dictionary,prefer_luna:bool)->bool:
	var portals=world.utility_artifacts.portals
	var targets:Array[Body]=[]
	for body in _nearby(row,source):
		if body.record.category in ["player","fox","turtle","cat"]:targets.append(body)
	if prefer_luna:targets.push_front(world.actor)
	else:targets.append(world.actor)
	# Two tries with the existing actual pair, then relocate a free exit if
	# something now occupies it. Even in a crowd, no forced invalid spawn.
	for attempt in 2:
		for body:Body in targets:
			if portals.place_under_corruption(source,body,1):return true
			if portals.place_under_corruption(source,body,0):return true
		if not _portal_relocate(row,source,0):break
	return false

func _time_chaos(row:Dictionary,ground:bool=false)->bool:
	var backward:=_rand(row)<.5
	# Full hour remains possible. Other motifs actually simulate or restore
	# a random interval inside that hour, not a local animation or position snap.
	var span:float=60. if _rand(row)>=.40 else lerpf(12.,48.,_rand(row))
	var phase:int=world.world_clock.phase()
	var moments:=[400.,780.,1120.,60.]
	var calendar:float=moments[(phase+1+floori(_rand(row)*3.))%4]+_rand(row)*25.
	if backward:
		for requested:float in [span,60.]:
			var previous:Dictionary=world.world_history.selection(requested)
			if previous.is_empty() or previous.state.get("rift_states",{}).has(tool_key("time-button")):continue
			world.utility_artifacts.time_direction="REWIND"
			return world.request_history_jump(ground,requested,true,calendar)
		# No real uninfected checkpoint exists (e.g. just started the level):
		# choose a real future interval rather than fake a rewind.
	world.utility_artifacts.time_direction="FORWARD"
	return world.utility_artifacts.time_forward.begin(ground,span,true,calendar)

func _remote_ground_chaos(row:Dictionary,source:Dictionary,phase:=-1)->bool:
	if not is_instance_valid(world.remote) or is_instance_valid(world.remote.fx) or is_instance_valid(world.remote.pending_spawn):return false
	# Print, paint twice in alternating parts of the visible screen, print.
	# Each real print rolls its own size; hue/paint rain remain the real adapter.
	if phase in [0,3] or (phase<0 and _rand(row)<.35):
		for item:String in ["DONUT","ALC-R12"] if _rand(row)<.5 else ["ALC-R12","DONUT"]:
			for i in 12:
				var point:=_ground_point(row,source)
				var factor:=lerpf(.75,1.7,_rand(row))
				if world.remote.corrupted_ground_print(item,point,source,factor):return true
	var candidates:=_nearby(row,source)
	if phase in [1,2]:
		candidates.sort_custom(func(a:Body,b:Body):return a.position.x<b.position.x if phase==1 else a.position.x>b.position.x)
	for body in candidates:
		if world.remote.corrupted_ground_color(body,source):
			affected_body(body.entity_id,true)
			return true
	return false

## No alternate entity, no hidden attraction timer: the same saved episode
## determines whether this real physical flute currently attracts creatures.
func flute_attraction_source()->Dictionary:
	var row:Dictionary=states.get(tool_key("flute"),{})
	if float(row.get("remaining",0.))<=0. or int(row.get("sequence",{}).get("step",0))!=2:return {}
	var source:=held_source("flute")
	if source.is_empty():source=ground_source("flute")
	return source


## A hop changes the real loose-tool trajectory, not just an overlay.
## Every candidate keeps a dry fallback and clears intervening walls.
func capsule_scene_active()->bool:
	var row:Dictionary=states.get(tool_key("tamagotchi"),{})
	return float(row.get("remaining",0.))>0. and not row.get("sequence",{}).is_empty() and world._showcase_ground.has("tamagotchi")

func _capsule_hop(row:Dictionary,source:Dictionary,phase:int)->bool:
	if source.get("held",false) or not source_live(source) or world.utility_artifacts.capsule.busy():return false
	var loose=world.loose_tools
	var items:Dictionary=loose.physical(world)
	if not items.has("tamagotchi"):return false
	var origin:Vector2=source.point
	var height:float=source.height
	var dest:=_ground_point(row,source)
	var heading:=origin.direction_to(dest)
	if heading.is_zero_approx():heading=Vector2.RIGHT
	# Alternate screen directions, without dictating candidate targets.
	var viewport:Rect2=world.get_viewport_rect()
	var at:Vector2=world.get_viewport().get_canvas_transform()*origin
	var toward:=1. if at.x<viewport.get_center().x else -1.
	if phase%4==3:toward=-toward
	heading=Vector2(toward,clampf(heading.y,-.7,.7)).normalized()
	for i in 16:
		var offset:=float(i/2+1)*.31*(1. if i%2==0 else -1.) if i>0 else 0.
		var axis:=heading.rotated(offset)
		var clear:=true
		for distance:float in [20.,45.,70.,95.]:
			var target:=origin+axis*distance
			if not viewport.grow(-14.).has_point(world.get_viewport().get_canvas_transform()*target) or not loose._clear(world,"tamagotchi",origin,target,height,source.location,items):
				clear=false
				break
		if not clear:continue
		var changed:bool=loose.push(world,"tamagotchi",axis*lerpf(210.,250.,_rand(row))-Vector2(loose.velocities.get("tamagotchi",Vector2.ZERO)),lerpf(175.,205.,_rand(row)))
		if changed:return true
	# A tight but valid nook may only allow a vertical bounce.
	return loose.push(world,"tamagotchi",-Vector2(loose.velocities.get("tamagotchi",Vector2.ZERO)),170.)

func _capsule_ground_chaos(row:Dictionary,source:Dictionary)->bool:
	var capsule=world.utility_artifacts.capsule
	if capsule.occupied():
		for i in 12:
			if capsule.use_ground(source,null,_ground_point(row,source)):return true
		return false
	for body in _nearby(row,source):
		if capsule.use_ground(source,body,Vector2.INF):
			affected_body(body.entity_id,true)
			return true
	return false

func _random_screen(row:Dictionary)->Vector2:
	var point:Vector2=_screen_world_point(row,world.actor.motion.elevation)
	return world.get_viewport().get_canvas_transform()*(point-Vector2(0,world.actor.motion.elevation))

func _tool_pulse(id:String,row:Dictionary)->bool:
	# A physical field or local presentation must not wait for an unrelated
	# print/cast/landing on the other side of the screen. Actual transactions
	# still enforce their own source leases and save gates.
	var independent:bool=id in ["compass","hourglass","gravity-gun","camera","prism","bestiary","mia-lab","wand","wand-copy","remote","laptop","catalog","scanner","stamp","flute"]
	if not world.player_is_present() or not world._profile_quiet(false,false,false,false,independent) or world.history_jump_pending or world.actor.stowed or not world.actor.get_parameter("alive") or world.hud.map_large or world.hud.catalog_open:return false
	if world.utility_artifacts.has_window() or world.luna_door.running() or (is_instance_valid(world.notebook) and world.notebook.has_focus_mode()):return false
	var source:=ground_source(id,id in ["compass","gravity-gun","hourglass","camera","catalog","laptop","wand","wand-copy","scanner","stamp","flute","remote","mia-lab"])
	# Physical ground emitters keep acting during a jump and a normal open
	# bag; only a true modal/transaction or a different screen prevents them.
	if not source.is_empty():return _ground_pulse(id,row,source)
	if SCENES.has(id) and row.has("sequence") and not world.hud.bag_open and not world.hud.wheel_open:
		var selected:=held_source(id)
		if not selected.is_empty():return _scene_pulse(id,row,selected)
	if not world._can_use_scene_controls() or world.hud.bag_open or world.hud.wheel_open or world._selected_pocket() or not world.observer.luna_eyes_open:return false
	if id in ["wand","wand-copy"]:
		if tool_identity("wand")!=id:return false
		id="wand"
	# The actual tool retains identity and permissions. Never open modal
	# editors or perform recursive time jumps as an unattended side effect.
	if not world.tool_is_carried(id) or world.hud.active_tool()!=id:return false
	var hand:=held_source(tool_identity(id))
	if hand.is_empty():return false
	if SCENES.has(id):return _scene_pulse(id,row,hand)
	match id:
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
		if not is_instance_valid(body) or body==world.actor or body==world.utility_artifacts.capsule.transfer_body or body.stowed or body.is_attached() or body.has_passenger():continue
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

func _notebook_chaos(row:Dictionary,source:Dictionary={},scene:=-1)->bool:
	if not is_instance_valid(world.notebook):return false
	# Independent, authored one-shot sequences: no dependence on user bank
	# or saved scripts. Every operation uses the actual language adapter.
	var language=world.notebook._language
	var bodies:=_nearby(row,source)
	var mode:=scene if scene>=0 else floori(_rand(row)*4.)
	var changed:=0
	var count:=mini(bodies.size(),8)
	for i in count:
		var body:Body=bodies[i]
		var operations:Array=[]
		match mode:
			0:operations=[["asleep",false],["color",_rand(row)],["hop",true]]
			1:operations=[["speed",lerpf(.12,.40,_rand(row))],["asleep",true]]
			2:operations=[["asleep",false],["speed",lerpf(2.,4.5,_rand(row))],["color",_rand(row)]]
			3:operations=[["size",lerpf(.55,1.8,_rand(row))],["gravity_scale",lerpf(.3,1.6,_rand(row))],["hop",true]]
		var applied:=false
		for op:Array in operations:
			var key:String=op[0]
			if not language.supports(world,body,key):continue
			var value:Variant=op[1]
			if key in ["speed","size","gravity_scale"]:
				var field:Dictionary=world.parameters.get_spec(body.record.category,key)
				value=clampf(float(value),float(field.min),float(field.max))
			if key=="size" and not body.can_set_size(value):continue
			if key=="asleep" and bool(body.get_parameter(key))==value:continue
			if language.apply(world,body,key,value):
				if key=="color":ColorStates.apply_rift_rainbow(world,body,"RIFT_NOTEBOOK")
				world.notebook.runs+=1
				applied=true
		if applied:
			affected_body(body.entity_id)
			changed+=1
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
		if u.summons.rift_print(form,color,point,{"size":size,"speed":lerpf(.6,3.8,_rand(row))},tokens,source):return true
	return false

func _lab_chaos(row:Dictionary,source:Dictionary={},phase:=-1)->bool:
	var brew=world.utility_artifacts.brewing
	if (source.is_empty() and not brew.held()) or brew._serial>=1000000 or brew._mix!=null or not puddles.capacity_available():return false
	# No more than the finite pool capacity, counting vials already in flight.
	var incoming:=1 if is_instance_valid(world.reflected_cast) and world.reflected_cast.potion_in_flight() else 0
	for id:String in world._pending_item_landings:
		var vial:Node=world.entities.get_entity(id)
		if is_instance_valid(vial) and vial.has_meta(Puddles.SHATTER_META):incoming+=1
	if incoming+puddles.rows.size()>=Puddles.LIMIT or incoming>=2:return false
	# Mix, launch a real closed vial, then break only on physical landing.
	# Bias two of the four throws towards real nearby creatures without
	# spawning inside bodies; the remaining throws scatter across the field.
	var candidates:=_nearby(row,source)
	var targets:Array[Body]=[]
	for body in candidates:
		if body.record.category in Puddles.CATEGORIES:targets.append(body)
	for i in 22:
		var height:float=world.actor.motion.elevation if source.is_empty() else source.height
		var point:Vector2=_ground_point(row,source) if not source.is_empty() else world.get_viewport().get_canvas_transform().affine_inverse()*_random_screen(row)+Vector2(0,height)
		if phase in [0,2] and not targets.is_empty() and i<12:
			var body:Body=targets[i%targets.size()]
			height=body.motion.elevation
			var direction:Vector2=Vector2.from_angle(_rand(row)*TAU)
			point=body.position+Vector2(direction.x,direction.y*Puddles.ELONGATION)*lerpf(36.,49.,_rand(row))
		# A corrupted lab tossed by the compass or gravity gun is still
		# an active loose tool. Choose a real landing support, not its
		# temporary airborne elevation (or that of a flying target).
		# A floor-bound lab keeps the existing same-level preference.
		if source.get("in_flight",false) or not world.actor.motion._has_support(point,height,world._decks,true):
			height=world.spatial.top_height(point)
		if source.is_empty():
			if not world._can_drop_at(world.actor,point,height) or world._spawn_is_occupied(point,height):continue
		elif not ground_drop_safe(source,point,height):continue
		var id:="BREWED_VIAL_%d"%(brew._serial+1)
		var effect:Array=[{"id":"COLOR","hue":_rand(row),"value":18.}] if phase%2==0 or (phase<0 and _rand(row)<.5) else [{"id":"RAINBOW","value":12.}]
		var item:Body=world.create_meadow_consumable(id,"COLOR_VIAL",point,height,-1,effect)
		if is_instance_valid(item):
			brew._serial+=1
			item.set_meta(Puddles.SHATTER_META,true)
			world._launch_pocket_drop(item,point,height,world.get_viewport().get_canvas_transform()*(point-Vector2(0,height)),52.)
			affected_body(item.entity_id)
			return true
	return false

func _door_chaos(row:Dictionary,source:Dictionary={})->bool:
	if not world.luna_door.held() or not world.luna_door._available():return false
	for i in 12:
		var screen:=_random_screen(row)
		if not world.get_viewport_rect().has_point(screen) or not world.hud.hit(screen).is_empty():continue
		var point:Vector2=world.get_viewport().get_canvas_transform().affine_inverse()*screen+Vector2(0,world.actor.motion.elevation if source.is_empty() else source.height)
		var height:float=world.actor.motion.elevation if source.is_empty() else float(source.height)
		if source.is_empty():
			var at:Vector3=world._tool_floor_address("luna-door",screen)
			if not at.is_finite():continue
			point=Vector2(at.x,at.y)
			height=at.z
		if point.is_finite() and world._place_showcase_tool("luna-door",point,height,Vector2.ZERO,0.,false,source):
			row.delay=1.05
			return true
	return false

func _restore_door_target(row:Dictionary)->void:
	if not row.has("door_base"):return
	var addresses=world.luna_door.addresses
	# A player's intentional edit wins. An existing real return endpoint
	# is not removed: root_target only configures the next session.
	if addresses.root_target()==row.door_target:
		world.route.redirect_door(addresses.ROOT,row.door_base if addresses.known_address(row.door_base,true) else world.luna_door.ROOM_ID,"DEVELOPER")
	row.erase("door_base")
	row.erase("door_target")

func _door_ground_chaos(row:Dictionary,source:Dictionary)->bool:
	var door=world.luna_door
	var addresses=door.addresses
	if not source_live(source) or door.running() or addresses.active():return false
	var candidates:Array[String]=world.spatial.rift_destinations()
	candidates.erase(source.location)
	if candidates.size()>1:candidates.erase(addresses.root_target())
	while not candidates.is_empty():
		var destination:String=candidates.pop_at(floori(_rand(row)*candidates.size()))
		# Use the actual public address registry and the same safe endpoint
		# search as ordinary doors. No guessed/leaked secret address.
		if not addresses.known_address(destination) or addresses._new_end(destination).is_empty():continue
		var prior:String=addresses.root_target()
		if not world.route.redirect_door(addresses.ROOT,destination,"PLAYFUL"):continue
		if not row.has("door_base") or prior!=row.door_target:row.door_base=prior
		row.door_target=destination
		if door.near_home() and door._available():
			# Actual threshold and address-door transition with a physical
			# return endpoint; no forced trip when Luna is across the screen.
			if addresses.use(addresses.ROOT):return true
		# Otherwise it still becomes a real newly addressed door, ready for
		# a player to approach. Existing shared glitch accompanies the pulse.
		world._showcase_ground["luna-door"].appearance.begin(false)
		return true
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

func _care_chaos(_row:Dictionary,_source:Dictionary={})->bool:
	# Presentation-only: no action from an unopened Tamagotchi.
	return false


# Every physically eligible participant receives a random compatible
# implemented module from the full runtime catalog, not the held inventory.
func _stamp_chaos(row:Dictionary,source:Dictionary={})->bool:
	var stamp=world.utility_artifacts.reality_stamp
	var abilities:Array=stamp.Runtime.IMPLEMENTED.keys()
	abilities.sort()
	var count:=0
	for body in _nearby(row,source):
		if count>=8:break
		var choices:Array=abilities.duplicate()
		while not choices.is_empty():
			var ability:String=choices.pop_at(floori(_rand(row)*choices.size()))
			if stamp.apply_rift(body,source,ability):
				affected_body(body.entity_id)
				count+=1
				break
	return count>0

func _scanner_chaos(row:Dictionary,source:Dictionary={})->bool:
	var bank=world.utility_artifacts.module_bank
	var abilities:Array=bank.Runtime.IMPLEMENTED.keys()
	abilities.sort()
	var count:=0
	for body in _nearby(row,source):
		if count>=8:break
		var choices:Array=abilities.duplicate()
		while not choices.is_empty():
			var ability:String=choices.pop_at(floori(_rand(row)*choices.size()))
			if bank.grant_rift_instance(world,source,body.entity_id,ability):
				affected_body(body.entity_id)
				count+=1
				break
	return count>0

func _bestiary_chaos(_row:Dictionary,_ground:=false)->bool:
	return false # never spawn a second book out in the world

func _clear_book()->void:
	if is_instance_valid(world.utility_artifacts):
		world.utility_artifacts.field_guide.set_rift_visual(false,0.)
		world.utility_artifacts.tama_shell.set_rift_visual(false,0.,[])

func _present_book(dt:float)->void:
	var u=world.utility_artifacts
	if not is_instance_valid(u):return
	var guide_active:bool=u.field_guide.visible and world.hud.active_tool()=="bestiary" and world.tool_is_carried("bestiary") and contaminated_identity("bestiary")
	var tama_active:bool=u._tama_open and u.tama_shell.visible and world.hud.active_tool()=="tamagotchi-care" and world.tool_is_carried("tamagotchi-care") and contaminated_identity("tamagotchi-care")
	u.field_guide.set_rift_visual(guide_active,dt)
	u.tama_shell.set_rift_visual(tama_active,dt,u._encountered.values() if tama_active else [])

# A glitched wand uses the real parameter gateway, not a bypass of
# permissions or an invisible UI mutation. Short half-scale editor echoes
# show the actual fields changed without seizing pointer, focus or pause.
func _wand_chaos(row:Dictionary,source:Dictionary={})->bool:
	var candidates:Array[Body]=[]
	for identity:String in world.entities.list_ids():
		var body:=world.entities.get_entity(identity) as Body
		if not is_instance_valid(body) or body==world.actor or body==world.utility_artifacts.capsule.transfer_body or body.is_attached() or body.has_passenger() or body.stowed:continue
		if not (world._hack_body_reachable(body) if source.is_empty() else world._hack_body_visible(body) and ground_line(source,body.position,body.motion.elevation,world.MEADOW_HACK_REACH)):continue
		if body.record.category not in ["player","fox","turtle","cat","food","drink","prop"]:continue
		if world._hack_pick_rect(body).has_area():candidates.append(body)
	var changed:=0
	var count:=mini(candidates.size(),clampi(ceili(candidates.size()*.58)+floori(_rand(row)*2.),2,5))
	for k in count:
		var index:=mini(candidates.size()-1,floori(_rand(row)*candidates.size()))
		if k==0:
			for j in candidates.size():
				if candidates[j].record.category in ["food","drink"]:
					index=j
					break
		var body:Body=candidates.pop_at(index)
		var consumable:bool=body.record.category in ["food","drink"]
		var keys:Array=["size","mass","gravity_scale","bounciness"] if body.record.category in ["food","drink","prop"] else ["size","mass","speed","gravity_scale","bounciness"]
		while not keys.is_empty():
			var key:String=keys.pop_at(0 if consumable and keys[0]=="size" else mini(keys.size()-1,floori(_rand(row)*keys.size())))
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
			if consumable and is_instance_valid(world.remote):
				# Color changes belong to the same actual persistent item;
				# this approved anomaly is not a fake overlay or Remote rain.
				world.remote.apply_color(body,_rand(row))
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
	var hue:float=HACK_ECHO_HUES[_hack_echo_next_color]
	_hack_echo_next_color=(_hack_echo_next_color+1)%HACK_ECHO_HUES.size()
	panel.open_target(body.entity_id,{"rift_echo_hue":hue,"title":title,"subtitle":"%.2f → %.2f"%[before,after],"portrait":art.texture,"tabs":{"Физика":[field]},"rift_preview":true},Vector2.ZERO,world.get_viewport_rect().size)
	panel.scale=Vector2.ONE*.5
	# This is a brief opaque echo, not a fading copy of the live editor.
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
	# The world actor is not a corrupted-wand target, but small cards
	# should not obscure her face merely because another body is nearby.
	if not _hack_panels.is_empty() and _visible_art(world.moon._sprite):
		var hero:Sprite2D=world.moon._sprite
		targets.append(hero.get_global_transform_with_canvas()*Sockets.visible_bounds(hero))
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

# A corrupted gravity gun emits a wide physical field: on alternating
# pulses all visible, loose movable objects pull inward or scatter outward.
# The same wall, body, mass and impulse rules still govern every object.
func _gravity_wave(row:Dictionary,source:Dictionary={},spread:=false)->bool:
	if world.world_clock.scale()<=0.:return false
	if source.is_empty() and (not world.observer.luna_eyes_open or world.actor.is_attached() or world.actor.has_passenger()):return false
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
		var desired:=heading*lerpf(240.,390.,_rand(row))
		var impulse:Vector2=(desired-body._impulse_velocity).limit_length(460.)*minf(mass,2.4)
		var vertical:=lerpf(58.,105.,_rand(row))*minf(mass,2.4) if spread else lerpf(23.,45.,_rand(row))*minf(mass,2.4)
		if body.apply_impulse(impulse,vertical):
			affected_body(body.entity_id,true)
			fired=true
	# Artifacts have their own physical identities, not Entity records.
	# Inert carried tools and the anchored door cannot become targets.
	var tools:Dictionary=world.loose_tools.physical(world)
	var ids:Array=tools.keys()
	ids.sort()
	for id:String in ids:
		if id==source.get("id","gravity-gun") or (id=="tamagotchi" and world.utility_artifacts.capsule.busy()):continue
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
		if world.loose_tools.push(world,id,heading*lerpf(190.,260.,_rand(row))-Vector2(world.loose_tools.velocities.get(id,Vector2.ZERO)),lerpf(115.,165.,_rand(row))):
			_affected_bursts[tool_key(id)]=true
			_trigger_burst(tool_key(id),art)
			fired=true
	return fired

# E initiates an authored braced peek; locomotion alone never does.
func dip_busy()->bool:return not _dip_phase.is_empty()

func _cancel_dip()->void:
	if is_instance_valid(_lean_owner):_lean_owner.set_braced_peek(-1,_dip_side,world.actor.motion.elevation if is_instance_valid(world.actor) else 0.)
	_dip_frame=-1
	_dip_noise=0.
	_lean_owner=null
	_dip_id=""
	_dip_phase=""
	_dip_timer=0.

func _dip_valid(body:Body)->bool:
	return _body_available(body) and body==world.actor and not world.luna_door.running() and not world.bag_traveler.active() and not world.player_life.active() and world._drag_id.is_empty() and not world.utility_artifacts.pull_held() and world._can_use_scene_controls() and not world.hud.bag_open and world.moon.can_braced_peek()

# Find the near contour crossing at an actual artist-authored hand height.
func _near_edge(spec:Dictionary,y:float,side:float)->float:
	var polygon:=_projected_polygon(spec)
	var edges:Array[float]=[]
	for i in polygon.size():
		var a:Vector2=polygon[i]
		var b:Vector2=polygon[(i+1)%polygon.size()]
		if minf(a.y,b.y)<=y and y<=maxf(a.y,b.y) and not is_equal_approx(a.y,b.y):
			edges.append(lerpf(a.x,b.x,(y-a.y)/(b.y-a.y)))
	if edges.is_empty():return spec.point.x
	return edges.min() if side>0. else edges.max()

func filter_head_dip(body:Body,intended:Vector2)->Vector2:
	if not dip_busy():return intended
	var spec:Dictionary=geometry.get(_dip_id,{})
	if spec.is_empty() or not _dip_valid(body) or body.location_id!=spec.location:
		_cancel_dip()
		return intended
	if _dip_phase=="ALIGN":
		# Deliberate body motion only once before the hands plant, never a visual teleport.
		var gap:=_dip_anchor.x-body.position.x
		if intended.x*_dip_side<-.15:
			_cancel_dip()
			return intended
		return Vector2(clampf(gap*.10,-.62,.62),0.)
	if body.position.distance_to(_dip_origin)>12. or intended.x*_dip_side<-.15:
		_cancel_dip()
		return intended
	return Vector2.ZERO

func head_dip_candidate()->Dictionary:
	var body:Body=world.actor
	if dip_busy():return {"busy":true}
	if _dip_retry>0. or geometry.is_empty() or not _dip_valid(body) or contaminated(body.entity_id):return {}
	var visual:Node2D=world.moon
	if not is_zero_approx(visual.rotation):return {}
	var best:float=INF
	var target:=""
	var side:=0.
	var anchor:=Vector2.ZERO
	for id:String in geometry:
		var spec:Dictionary=geometry[id]
		if body.location_id!=spec.location or absf(body.position.y-spec.point.y)>spec.depth:continue
		var dx:float=spec.point.x-body.position.x
		if absf(dx)<spec.width*.33 or absf(dx)>spec.width*.31+120.*body.body_size:continue
		var grip_world:Vector2=visual.peek_grip(signf(dx),body.motion.elevation)
		var head_world:Vector2=visual.peek_pin(3,signf(dx),body.motion.elevation)
		if not grip_world.is_finite() or not head_world.is_finite():continue
		var grip:Vector2=world.layer.to_local(grip_world)
		var delta:=_near_edge(spec,grip.y,signf(dx))-grip.x+signf(dx)*2.
		if absf(delta)>36.*body.body_size:continue
		var position:=body.position+Vector2(delta,0.)
		var head:Vector2=world.layer.to_local(head_world)+Vector2(delta,0.)
		if not Geometry2D.is_point_in_polygon(head,_projected_polygon(spec)):continue
		if not Body.segment_clears_walls(Vector3(body.position.x,body.position.y,body.motion.elevation+12.),Vector3(position.x,position.y,body.motion.elevation+12.),world._walls):continue
		if absf(delta)<best:
			best=absf(delta)
			target=id
			side=signf(dx)
			anchor=position
	if target.is_empty():return {}
	return {"id":target,"side":side,"anchor":anchor}

func interact_head_dip()->bool:
	var candidate:=head_dip_candidate()
	if candidate.is_empty():return false
	if candidate.get("busy",false):return true
	var body:Body=world.actor
	var visual:Node2D=world.moon
	_dip_id=candidate.id
	_dip_side=candidate.side
	_dip_origin=body.position
	_dip_anchor=candidate.anchor
	_dip_previous_distance=INF
	_dip_align_timer=0.
	_dip_phase="ALIGN"
	_dip_timer=0.
	_dip_noise=0.
	_lean_owner=visual
	_dip_frame=-1
	visual.peek_align_side=_dip_side
	visual.direction=&"east" if _dip_side>0. else &"west"
	visual.show_pose(Vector2.ZERO,0.,false,body.motion.elevation,Vector2(_dip_side,0.))
	return true

func _update_head_lean(dt:float)->void:
	if not dip_busy():return
	var body:Body=world.actor
	var visual:Node2D=world.moon
	if not _dip_valid(body) or visual!=_lean_owner:
		_cancel_dip()
		return
	_dip_timer+=dt
	if _dip_phase=="ALIGN":
		_dip_align_timer+=dt
		var gap:float=absf(_dip_anchor.x-body.position.x)
		if gap<=2.5 or (gap>_dip_previous_distance and _dip_previous_distance<6.):
			# One final planted stance; remove residual walking momentum.
			body.velocity=Vector2.ZERO
			body.direction=Vector2.ZERO
			_dip_origin=body.position
			_dip_phase="LEAN"
			_dip_timer=0.
			_dip_frame=0
			visual.set_braced_peek(0,_dip_side,body.motion.elevation)
		elif _dip_align_timer>.75:
			_cancel_dip()
		_dip_previous_distance=gap
		return
	if body.position.distance_to(_dip_origin)>12.:
		_cancel_dip()
		return
	match _dip_phase:
		"LEAN":
			_dip_frame=clampi(floori(_dip_timer/.105),0,3)
			_dip_noise=smoothstep(.10,.37,_dip_timer)
			visual.set_braced_peek(_dip_frame,_dip_side,body.motion.elevation)
			if _dip_timer>=.39:
				_dip_phase="HOLD" if _head_rift(body)==_dip_id else "RETURN"
				_dip_timer=0.
		"HOLD":
			_dip_noise=1.
			if _dip_timer>=.34 or _head_rift(body)!=_dip_id:
				_dip_phase="RETURN"
				_dip_timer=0.
		"RETURN":
			_dip_noise=1.-smoothstep(0.,.29,_dip_timer)
			_dip_frame=maxi(0,3-floori(_dip_timer/.100))
			visual.set_braced_peek(_dip_frame,_dip_side,body.motion.elevation)
			if _dip_frame==0:_cancel_dip()

func tick(dt:float)->void:
	if geometry.is_empty() and states.is_empty() and puddles.rows.is_empty():return
	if not is_instance_valid(world.actor) or not world.pause_world.mode.is_empty():return
	var clock:float=world.world_clock.sim_delta(dt)
	puddles.tick(clock)
	var personal:float=world.world_clock.luna_delta(dt)
	if clock<=0. and personal<=0.:return
	_clock+=maxf(clock,personal)
	if not geometry.is_empty():
		var id:String=world.actor.entity_id
		_dip_retry=maxf(0.,_dip_retry-personal)
		_update_head_lean(personal)
		var head:=_head_rift(world.actor)
		if dip_busy() and _dip_phase=="HOLD" and not head.is_empty() and not contaminated(id):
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
		var id:=key.trim_prefix(TOOL_PREFIX) if row.kind=="tool" else ""
		if row.has("sequence") and not _scene_available(id):_finish_scene(id,row)
		if id=="luna-door" and row.has("door_base") and not _scene_available(id):_restore_door_target(row)
		if row.kind=="luna" and body==world.actor:elapsed=personal*body.local_time_scale()
		if elapsed<=0.:continue
		row.remaining=maxf(0.,float(row.remaining)-elapsed)
		if row.has("lift_remaining"):row.lift_remaining=maxf(0.,float(row.lift_remaining)-elapsed)
		if float(row.remaining)<=0.:
			if id=="luna-door":_restore_door_target(row)
			if row.has("sequence"):_finish_scene(id,row)
			if row.kind!="luna" or _restore_luna(body,row):states.erase(key)
			continue
		row.delay=maxf(0.,float(row.delay)-(dt if id=="hourglass" and row.has("sequence") else elapsed))
		if row.delay>0.:continue
		var pacing:=_rand(row)
		row.delay=lerpf(1.0,2.5,pacing) if row.kind=="luna" else lerpf(1.0,2.4,pacing) if row.kind=="tool" else lerpf(DELAY_MIN,DELAY_MAX,pacing)
		row.pulse=int(row.pulse)+1
		var changed:=false
		if row.kind=="luna":changed=_luna_pulse(body,row)
		elif row.kind=="tool":changed=_tool_pulse(key.trim_prefix(TOOL_PREFIX),row)
		if changed:actions[key]=int(actions.get(key,0))+1
		elif row.has("sequence"):row.delay=.22 # Retry a briefly busy physical emitter, preserving the phase.
		if world.history_jump_pending:break

func affected_body(identity:String,preserve_colors:=true)->void:
	var art:Sprite2D=world.moon._sprite if world.actor.entity_id==identity else world._visual_for_target(identity)
	if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture==null:return
	_affected_bursts[body_key(identity)]=true
	_trigger_burst(body_key(identity),art,preserve_colors and not states.has(body_key(identity)))

func _trigger_burst(key:String,art:Sprite2D,preserve_colors:=false)->void:
	if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture==null:return
	if not _bursts.has(key):_bursts[key]=Glitch.new()
	var burst:Glitch=_bursts[key]
	if burst.art==art and (burst.duration>0. or burst._warm_frames>0):return
	if art.self_modulate.a<=.01:return
	burst.trigger(art,2.6,preserve_colors)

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
		if tool_identity("wand")==id:return world._ground_wand if not world.projection.carried and not world.wand_custody.active() else null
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

func _present_dip_depth(id:String,root:Node2D)->void:
	var spec:Dictionary=geometry[id]
	var shape:=outline(spec)
	var rear:Array=_tear_rear[id]
	var actor:Body=world.actor
	var dip:bool=is_instance_valid(actor) and actor.location_id==spec.location and id==_dip_id and _dip_frame>=0
	# Keep the entire aperture behind the sprite during the authored gesture. The
	# head shader converts its entering pixels to matching white noise progressively.
	for i in 3:
		var front:Polygon2D=root.get_child(i)
		var behind:Polygon2D=rear[i]
		behind.position=front.position
		behind.hide()
		front.polygon=shape
		if dip:
			front.hide()
			behind.polygon=shape
			behind.show()
		else:front.show()
	if not dip:return
	var upper:float=spec.point.y-spec.top+1.
	var neck_global:Vector2=world.moon.peek_pin(_dip_frame,_dip_side,actor.motion.elevation,true)
	var neck:float=world.layer.to_local(neck_global).y
	var ys:=Vector4(upper,lerpf(upper,neck,.38),lerpf(upper,neck,.72),neck)
	var xs:=Vector4(_near_edge(spec,ys.x,_dip_side),_near_edge(spec,ys.y,_dip_side),_near_edge(spec,ys.z,_dip_side),_near_edge(spec,ys.w,_dip_side))
	var layer_offset:Vector2=world.layer.global_position
	xs+=Vector4.ONE*layer_offset.x
	ys+=Vector4.ONE*layer_offset.y
	world.moon.set_peek_noise(_dip_side,_dip_noise,ys,xs,neck_global.y,_clock)

func present(dt:float)->void:
	_present_hack_panels(dt)
	_present_book(dt)
	if geometry.is_empty() and states.is_empty() and _bursts.is_empty() and _hud_bursts.is_empty():return
	for id:String in _tears:
		var material:ShaderMaterial=_tears[id]
		material.set_shader_parameter("tick",_clock)
		var art:Node2D=_tear_art[id]
		var index:=int(floor(_clock*14.))%23
		var burst:=index in [3,4,5,12,13,19] and id!=_dip_id
		var offsets:=[Vector2(3,-1),Vector2(-4,1),Vector2(1,-3),Vector2(-2,2)]
		art.position=geometry[id].point+(offsets[index%offsets.size()] if burst else Vector2.ZERO)
		art.get_child(0).position=Vector2(-4.2,-1.2) if burst else Vector2(-1.6,-.6)
		art.get_child(1).position=Vector2(3.8,1.6) if burst else Vector2(1.6,.6)
		_present_dip_depth(id,art)
	# The tear is the only white-noise surface. Actual bodies retain their
	# original art and transform, except for the brief shared cel capture.
	for key:String in _bursts.keys():
		var burst:Glitch=_bursts[key]
		if (key==tool_key("luna-door") and world.luna_door.addresses.busy()) or not world.pause_world.mode.is_empty() or not _visible_art(burst.art) or (not states.has(key) and not _affected_bursts.has(key)):
			burst.clear()
			_bursts.erase(key)
			_last_pulse.erase(key)
			_affected_bursts.erase(key)
	for key:String in states:
		var row:Dictionary=states[key]
		if float(row.remaining)<=0. or (key==tool_key("luna-door") and world.luna_door.addresses.busy()) or (row.kind=="luna" and dip_busy()):continue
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
		if world.pause_world.mode.is_empty() and _visible_art(art):
			if key!=tool_key("prism") or not prism_ground_pulse().is_empty():_state_burst(key,art,row)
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
