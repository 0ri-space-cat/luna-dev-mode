extends RefCounted
## A paired floor aperture can intercept part of an existing moving water
## volume at its rim. Its outlet is a derived, finite surface jet, not a
## second pool or an independently generated resource.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Motion=preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
const Portion=preload("res://alpha2d/scripts/skeleton/flask_portion_2d.gd")
const Thermal=preload("res://alpha2d/scripts/skeleton/thermal_reactions_2d.gd")
const Effect=preload("res://alpha2d/scripts/meadows/element_vfx.gd")
const MAX_FLOW_SPEED:=145.0
const MAX_FORCE:=520.0
const WET_SECONDS:=5
var world:Node
var pair:Node
var effects:Array[Effect]=[]
var intakes:Array[Effect]=[]
# Derived diagnostics for the current tick; never a source of saved water.
var streams:Dictionary={}

func setup(owner:Node,portals:Node)->void:
	world=owner
	pair=portals
	for slot in 2:
		var fx:=Effect.new()
		fx.z_index=2
		world.layer.add_child(fx)
		effects.append(fx)
		var intake:=Effect.new()
		intake.z_index=1
		world.layer.add_child(intake)
		intakes.append(intake)

func clear()->void:
	streams.clear()
	for fx in effects+intakes:
		if is_instance_valid(fx) and fx.drawable:fx.clear()

static func _xy(p:Vector3)->Vector2:return Vector2(p.x,p.y)
static func _project(p:Vector3)->Vector2:return Vector2(p.x,p.y-p.z)

func _clear_line(a:Vector3,b:Vector3)->bool:
	var corridor:=Rect2(_xy(a),Vector2.ZERO).expand(_xy(b)).grow(.25)
	var walls:Array[Dictionary]=[]
	for wall:Dictionary in world._walls:
		if corridor.intersects(wall.bounds):walls.append(wall)
	return Body.segment_clears_walls(a,b,walls)

func _terrain_end(a:Vector3,b:Vector3)->Vector3:
	var corridor:=Rect2(_xy(a),Vector2.ZERO).expand(_xy(b)).grow(.25)
	var walls:Array[Dictionary]=[]
	for wall:Dictionary in world._walls:
		if corridor.intersects(wall.bounds):walls.append(wall)
	if Body.segment_clears_walls(a,b,walls):return b
	var clear_fraction:=0.0
	var blocked:=1.0
	for i in 12:
		var probe:=(clear_fraction+blocked)*.5
		if Body.segment_clears_walls(a,a.lerp(b,probe),walls):clear_fraction=probe
		else:blocked=probe
	return a.lerp(b,clear_fraction)

# Actual physical rim radius, matching the body's crossing radius. A dry
# center can accept a partial inflow only where the aperture intersects the
# real water at its elevation and water is moving TOWARD the rim. Frozen
# inlet, static water, wrong elevation, obstruction or outgoing current fail.
func _inlet(slot:int)->Dictionary:
	if pair._wall_ends[slot]:return {}
	var p:Vector3=pair._points[slot]
	var scope:String=pair.endpoint_location(slot)
	if scope.is_empty():return {}
	var center:=_xy(p)
	var radius:float=pair.MOUTH*pair._sizes[slot]
	var best:Dictionary={}
	for volume in world._water_volumes:
		if volume.flow.length_squared()<.25 or p.z<volume.bottom or p.z>=volume.surface:continue
		var inner:Rect2=volume.bounds.grow(-.02)
		if not inner.has_area():continue
		var sample:=center.clamp(inner.position,inner.end)
		var heading:Vector2=volume.flow.normalized()
		if sample.is_equal_approx(center):
			# A formerly dry mouth can become submerged by real world water.
			sample=(center-heading*minf(8.,radius*.5)).clamp(inner.position,inner.end)
		var approach:=center-sample
		var gap:=approach.length()
		var effective_radius:float=pair.inlet_radius(slot,approach)
		if gap>=effective_radius or world._entity_location(sample)!=scope or world.ice_support.frozen_at(sample):continue
		var alignment:=1.0 if gap<.02 else approach.normalized().dot(heading)
		if alignment<=.2:continue
		var intake_height:=minf(volume.surface-.01,p.z+2.)
		if not _clear_line(Vector3(sample.x,sample.y,intake_height),Vector3(p.x,p.y,p.z+.05)):continue
		# Bounded fraction of a real current; strength is zero at the edge,
		# never a duplicate full-water volume.
		var strength:=minf(MAX_FLOW_SPEED,volume.flow.length()*(1.0-gap/effective_radius)*alignment)
		if strength<.5 or strength<=float(best.get("strength",0.0)):continue
		best={"sample":sample,"intake_height":intake_height,"heading":heading,"strength":strength}
	return best

func _outlet_supported(slot:int)->bool:
	if pair._wall_ends[slot]:return false
	var p:Vector3=pair._points[slot]
	if pair.endpoint_location(slot).is_empty() or not world.spatial.contains(_xy(p)):return false
	# Placement already checked the owner's footprint. The derived flow
	# now needs the actual supporting plane, not a second fixed-size actor.
	for support:Dictionary in world._decks:
		if support.get("safe",true) and is_equal_approx(Motion.surface_height(support,_xy(p)),p.z) and Motion.surface_contains(support,_xy(p)):return true
	return false

func _solid_body(body:Body,scope:String)->bool:
	return is_instance_valid(body) and not body.stowed and not body.ghost_phased and not body.vortex_captured and not body.is_queued_for_deletion() and (body.is_visible_in_tree() or body.has_meta(&"antimemetic_physical")) and body.get_world_location_id()==scope

func _push(body:Body,heading:Vector2,speed:float,pressure:float,dt:float)->void:
	if dt<=0.0 or body.world_motion_scale<=0.0 or body.magic_stasis_remaining>0.0 or body.has_meta(&"temporal_discrete") or body.has_meta(&"antimemetic_fixed"):return
	var previous:String=body.thermal_state.get("mode","")
	if body.get_parameter("alive") or Thermal.accepts_inactive(body,"HYDRO"):
		Thermal.apply(body,"HYDRO",WET_SECONDS)
	if previous=="frozen" or body.root_remaining>0.0 or body.squeeze_jammed() or not (body.get_parameter("alive") or body.get_parameter("pickable")):return
	# Match fluid velocity with bounded pressure. A heavier target receives
	# less acceleration; a fast body cannot gain speed without limit.
	var mass:=body._total_mass()
	var room:=maxf(0.,speed-body._impulse_velocity.dot(heading))
	var impulse:=minf(minf(MAX_FORCE,pressure)*dt,room*mass)
	if impulse>0.0:body.apply_impulse(heading*impulse)

func refresh(dt:float)->void:
	clear()
	if not is_instance_valid(world) or not is_instance_valid(pair) or pair.pair_mask()!=3:return
	if not world.pause_world.mode.is_empty():dt=0.0
	for source in 2:
		var target:=1-source
		var inlet:=_inlet(source)
		if inlet.is_empty() or not _outlet_supported(source) or not _outlet_supported(target):continue
		var mouth:Vector3=pair._points[target]
		var heading:Vector2=inlet.heading
		# Same orientation for the two floor apertures. Smaller exits can
		# concentrate flow, but cannot create extra force/energy.
		var ratio:float=pair._sizes[source]/maxf(pair.MIN_SCALE,pair._sizes[target])
		var speed:=minf(MAX_FLOW_SPEED,float(inlet.strength)*clampf(ratio,.5,1.8))
		var reach:=clampf(35.+speed*.9,35.,145.)
		var from:=mouth+Vector3(0,0,3.)
		var end:=_terrain_end(from,from+Vector3(heading.x,heading.y,0.)*reach)
		if _xy(from).distance_to(_xy(end))<.5:continue
		var scope:String=pair.endpoint_location(target)
		var contact:Body=null
		var distance:=INF
		for id:String in world.entities.list_ids():
			var body:=world.entities.get_entity(id) as Body
			if not _solid_body(body,scope):continue
			var along:=Portion.body_contact_distance(body,from,end)
			if along<distance:
				# The narrow contact tolerance may touch a footprint behind
				# the truncated wall ray. Confirm actual unobstructed access.
				var center:=Vector3(body.position.x,body.position.y,from.z)
				if not _clear_line(from,center):continue
				distance=along
				contact=body
		if is_instance_valid(contact):
			var length:=_xy(from).distance_to(_xy(end))
			end=from.lerp(end,clampf(distance/maxf(length,.001),0.,1.))
			_push(contact,heading,speed,float(inlet.strength)*5.,dt)
		streams[source]={"start":from,"end":end,"source_point":inlet.sample,"speed":speed,"contact":contact.entity_id if is_instance_valid(contact) else ""}
		# Reuse the water ability's real segment ribbon; no new pool or
		# newly invented texture. Positions are local even far from camera.
		var fx:Effect=effects[target]
		fx.position=_project(from)
		fx.emitter_scale=clampf(speed/60.,.65,1.3)
		fx.present(Effect.Element.WATER,Vector2.ZERO,_project(end)-_project(from),0.,1.,-1.)
		var incoming:Effect=intakes[source]
		var start:=Vector3(inlet.sample.x,inlet.sample.y,inlet.intake_height)
		incoming.position=_project(start)
		incoming.emitter_scale=clampf(float(inlet.strength)/60.,.65,1.3)
		incoming.present(Effect.Element.WATER,Vector2.ZERO,_project(pair._points[source])-_project(start),0.,1.,-1.)
