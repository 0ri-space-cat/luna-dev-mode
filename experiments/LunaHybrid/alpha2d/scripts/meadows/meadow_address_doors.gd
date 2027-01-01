extends RefCounted
## One actual portable root and an ordered chain of temporary physical
## thresholds. The common LocationRouter owns all address values; no guessed
## address can manufacture a scene. The old isolated pocket remains separate.
const ROOT:="LUNA_ROOM_DOOR"
const PREFIX:="LUNA_TEMP_DOOR_"
const MAX_ENDS:=12
const WALK_IN:=.55
const CROSS:=.22
const WALK_OUT:=.63
const WALK_SPEED:=165.0
const OPENING_X:=-5.0
const FRONT=preload("res://alpha2d/assets/meadows_slice/fx/door_foreground.gdshader")
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Motion=preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
const Appearance=preload("res://alpha2d/scripts/meadows/meadow_door_appearance.gd")
const Glitch=preload("res://alpha2d/scripts/meadows/meadow_wand_glitch.gd")
var door:Node
var view:Node
var ends:Array[Dictionary]=[]
var trip:Dictionary={}
var age:=0.0
var committed:=false
var _vanishing:Array[Dictionary]=[]
var _root_icon:Sprite2D
var _root_texture:Texture2D
var _root_scale:=Vector2.ONE
var _foreground:Sprite2D

func setup(owner:Node,world:Node)->void:
	door=owner
	view=world

func active()->bool:return not ends.is_empty()
func busy()->bool:return not trip.is_empty()
func root_target()->String:return str(view.route.door_destinations.get(ROOT,door.ROOM_ID))
func root_row()->Dictionary:
	var item:Dictionary=door.ground_door()
	if item.is_empty():return {}
	return {"id":ROOT,"point":item.point,"height":item.drop.elevation,"location":view._entity_location(item.point),"icon":item.icon}

func row_for(id:String)->Dictionary:
	if id==ROOT:return root_row()
	for row in ends:
		if row.id==id:return row
	return {}

func _index(id:String)->int:
	if id==ROOT:return 0
	for i in ends.size():
		if ends[i].id==id:return i+1
	return -1

func _row_at(index:int)->Dictionary:
	return root_row() if index==0 else (ends[index-1] if index>0 and index<=ends.size() else {})

func _registered_target(id:String)->String:
	return str(view.route.door_destinations.get(id,""))

func known_address(address:String,allow_pocket:=false)->bool:
	if address.is_empty() or not address.is_valid_identifier() or address.length()>96:return false
	if address==door.ROOM_ID:return allow_pocket and view.route.locations.has(address)
	if view.passenger_routes.is_internal(address):return false
	var resolved:Dictionary=view.spatial.resolve_entry(view.route,address,view.access.avatar_access_level)
	return resolved.get("ok",false) and resolved.position.is_finite() and view._entity_location(resolved.position)==address and view.spatial.contains(resolved.position)

func can_edit(id:String)->bool:
	var row:=row_for(id)
	return not busy() and not door.in_room and not row.is_empty() and _near(row) and view.can_pick_advanced()

func spec(id:String)->Dictionary:
	if not can_edit(id):return {}
	return {"title":"Дверь Луны","tabs":{"Общее":[{"id":"TARGET_LOCATION","label":"TARGET_LOCATION","kind":"address","value":_registered_target(id),"caption_ru":"Адрес назначения"}]}}

func set_target(id:String,value:Variant)->bool:
	if not value is String or not can_edit(id) or not known_address(value,id==ROOT):return false
	var index:=_index(id)
	# A middle endpoint can select either existing neighbor. A new
	# address extends the last end; editing the root configures its next
	# session, not a secretly overwritten active link.
	if index>0 and index<ends.size():
		var previous:=_row_at(index-1)
		var next:=_row_at(index+1)
		if value!=previous.location and value!=next.location:return false
	return view.route.redirect_door(id,value,view.access.wand_mode)

func _near(row:Dictionary)->bool:
	if row.is_empty() or not is_instance_valid(view.actor) or view.actor.stowed or not view.actor.motion.grounded:return false
	if row.location!=view.actor.location_id or not is_equal_approx(float(row.height),view.actor.motion.elevation):return false
	if view.actor.motion._support_exit(view.actor.position,row.point,view._decks)<1.0:return false
	if row.id==ROOT:return door.near_home()
	return view.actor.position.distance_to(row.point)<=door.REACH+view.actor.foot_radius() and view._ground_tool_reachable(row.point,row.height)

func nearest()->String:
	var best:=""
	var distance:=INF
	for row in [root_row()]+ends:
		if _near(row):
			var gap:float=view.actor.position.distance_to(row.point)
			if gap<distance:
				best=row.id
				distance=gap
	return best

func owns_near()->bool:
	var id:=nearest()
	return not id.is_empty() and (id!=ROOT or active() or root_target()!=door.ROOM_ID)

func target_at(screen:Vector2,include_root:=true)->String:
	if not screen.is_finite() or not view.hud.hit(screen).is_empty():return ""
	for row in [root_row()]+ends:
		if row.is_empty() or (not include_root and row.id==ROOT) or not _near(row):continue
		var art:Sprite2D=row.icon
		if is_instance_valid(art) and art.is_visible_in_tree() and (art.get_global_transform_with_canvas()*art.get_rect()).has_point(screen):
			return row.id
	return ""

func visual_for(id:String)->Sprite2D:
	var row:=row_for(id)
	return row.get("icon")

func _solid_threshold(point:Vector2,height:float,location:String)->bool:
	var motion:=Motion.new()
	motion.safe_margin=7.0
	motion.elevation=height
	for offset:Vector2 in [Vector2.ZERO,Vector2(-door.HALF_THRESHOLD,0),Vector2(door.HALF_THRESHOLD,0)]:
		var at:=point+offset
		if not view.spatial.contains(at) or view._entity_location(at)!=location or not motion._has_support(at,height,view._decks,true) or not Body.clears_walls(at,height,7.0,view._walls) or not view.actor._is_dry(at,height):return false
	return motion._support_exit(point-Vector2(door.HALF_THRESHOLD,0),point+Vector2(door.HALF_THRESHOLD,0),view._decks)>=1.0

func _opening(row:Dictionary)->Vector2:
	return Vector2(row.point)+Vector2(OPENING_X,0.)

## The entrance is the front face of the frame. Never choose a side
## or rear landing and present a sideways crossing as a doorway passage.
func _front_points(row:Dictionary)->Array[Vector2]:
	var result:Array[Vector2]=[]
	for depth:float in [103.,84.,66.,48.]:
		result.append(_opening(row)+Vector2(0.,depth))
	return result

func _entry_front(row:Dictionary)->Vector2:
	var a:Body=view.actor
	for point in _front_points(row):
		if not view.spatial.contains(point) or view._entity_location(point)!=row.location:continue
		if _walk_safe(a,a.position,point,row.height) and _walk_safe(a,point,_opening(row),row.height):return point
	return Vector2.INF

func _arrival_near(row:Dictionary)->Vector3:
	var a:Body=view.actor
	for point in _front_points(row):
		if point.distance_to(a.position)<a.foot_radius()+4.0:continue
		var closer:=false
		for other in [root_row()]+ends:
			if not other.is_empty() and other.id!=row.id and other.location==row.location and is_equal_approx(float(other.height),float(row.height)) and point.distance_to(other.point)<=point.distance_to(row.point)+5.0:
				closer=true
				break
		if closer:continue
		if not view.utility_artifacts.portals._arrival_safe(a,point,row.height,1.0,0.0,row.location):continue
		if _walk_safe(a,point,_opening(row),row.height):return Vector3(point.x,point.y,row.height)
	return Vector3.INF

func _spaced(point:Vector2,location:String,existing:Array,height:=0.0)->bool:
	# The two authored geographical exits remain usable on their own;
	# a temporary door must not cover the natural interaction zone.
	if not view.spatial.gate_near(location,point,136.0,height).is_empty():return false
	for row in existing:
		if not row.is_empty() and row.location==location and is_equal_approx(float(row.height),height) and Vector2(row.point).distance_to(point)<116.0:return false
	return true

func _new_end(address:String)->Dictionary:
	var resolved:Dictionary=view.spatial.resolve_entry(view.route,address,view.access.avatar_access_level)
	if not resolved.get("ok",false) or ends.size()>=MAX_ENDS:return {}
	var point:Vector2=resolved.position
	var height:float=resolved.height
	var id:=PREFIX+str(ends.size()+1)
	var existing:Array=[root_row()]+ends
	# Start near this real address, search only within its actual dry
	# threshold geometry. Never make a room out of a coordinate typed in UI.
	for radius:float in [0.0,76.0,118.0,168.0,228.0,320.0,440.0]:
		for direction:Vector2 in [Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP,Vector2(1,1).normalized(),Vector2(-1,1).normalized(),Vector2(1,-1).normalized(),Vector2(-1,-1).normalized()]:
			var at:=point+direction*radius
			if not _spaced(at,address,existing,height) or not _solid_threshold(at,height,address):continue
			if not view.utility_artifacts.portals._arrival_safe(view.actor,at,height,1.0,8.0,address):continue
			var row:Dictionary={"id":id,"point":at,"height":height,"location":address}
			if _arrival_near(row).is_finite():return row
	return {}

func use(id:String)->bool:
	var source:=row_for(id)
	if not _near(source) or not door._available() or not view.actor._can_act() or busy():return false
	var index:=_index(id)
	var destination:=_registered_target(id)
	# A redirected, contaminated physical root is a one-way anomaly.
	# Ordinary intentional address chains retain their normal return door.
	var rift_row:Dictionary=view.rift.states.get(view.rift.tool_key(door.ID),{})
	var vanish:bool=id==ROOT and not active() and not view.rift.ground_source(door.ID).is_empty() and rift_row.get("door_target","")==destination and destination in view.spatial.rift_destinations()
	var target:Dictionary={}
	var new_end:=false
	if index==0 and active():
		target=ends[0]
	elif index>0:
		var previous:=_row_at(index-1)
		var next:=_row_at(index+1)
		if previous.location==destination:target=previous
		elif not next.is_empty() and next.location==destination:target=next
	if target.is_empty():
		if not known_address(destination) or (index>0 and index!=ends.size()):return false
		target=_new_end(destination)
		if target.is_empty():return false
		new_end=true
	if not _solid_threshold(target.point,target.height,target.location):return false
	var landing:=_arrival_near(target)
	var front:=_entry_front(source)
	if not landing.is_finite() or not front.is_finite():return false
	var approach_duration:float=view.actor.position.distance_to(front)/WALK_SPEED
	trip={"source_id":id,"target":target,"arrival":landing,"new_end":new_end,
		"source_location":source.location,"body":view.actor,"physics":view.actor.is_physics_processing(),"vanish_exit":vanish and new_end,"arrived":false,
		"source":source,"origin":view.actor.position,"front":front,"approach_duration":approach_duration,"base_scale":view.moon.scale,"base_alpha":view.moon.modulate.a,"base_z":view.actor.z_index,"movement":Vector2.ZERO,"distance":0.0,"visual_alpha":1.0}
	age=0.0
	committed=false
	view.fire.cancel_windup()
	view._clear_target_preview()
	view._cancel_pointer_gesture()
	view.utility_artifacts.rewind_motion.discard_interval()
	view.utility_artifacts.portals.reset_traveler_trace()
	if is_instance_valid(view.click_walk):view.click_walk.cancel()
	door._stop_actor()
	view.actor.z_index=int(trip.base_z)+1
	if id==ROOT:_open_root()
	door._fade.modulate.a=0.0
	door._fade.show()
	door._hint.hide()
	return true

func _mount(row:Dictionary,previous_location:String)->bool:
	if not view.route.register_door(row.id,previous_location):return false
	var node:=Node2D.new()
	node.name=row.id
	node.position=row.point-Vector2(0,row.height)
	var icon:=Sprite2D.new()
	icon.texture=door.OPEN
	icon.scale=Appearance.open_scale(icon.texture)
	icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.add_child(icon)
	var shape:=Appearance.new()
	node.add_child(shape)
	view.layer.add_child(node)
	shape.bind_sprite(icon,true)
	row.node=node
	row.icon=icon
	row.appearance=shape
	ends.append(row)
	_open_root()
	return true

func _open_root()->void:
	if is_instance_valid(_root_icon):return
	var root:=root_row()
	if root.is_empty():return
	_root_icon=root.icon
	_root_texture=_root_icon.texture
	_root_scale=_root_icon.scale
	_root_icon.texture=door.OPEN
	_root_icon.scale=Appearance.open_scale(door.OPEN)

func _close_root()->void:
	if is_instance_valid(_root_icon):
		_root_icon.texture=_root_texture
		_root_icon.scale=_root_scale
	_root_icon=null
	_root_texture=null

func close()->bool:
	if busy() or not active():return false
	for row in ends:
		view.route.door_destinations.erase(row.id)
		if is_instance_valid(row.get("node")):
			row.node.hide()
			row.node.queue_free()
	ends.clear()
	_close_root()
	return true

func _commit()->bool:
	var body:Body=trip.body
	if not is_instance_valid(body) or body!=view.actor or body.location_id!=trip.source_location or body.stowed or body.is_attached() or body.has_passenger() or not body._can_act() or not _near(row_for(trip.source_id)):return false
	var target:Dictionary=trip.target
	if not _solid_threshold(target.point,target.height,target.location):return false
	var at:=_arrival_near(target)
	if not at.is_finite():return false
	if trip.new_end and not _mount(target,trip.source_location):return false
	var a:Body=view.actor
	var old:=a.location_id
	trip.arrival=at
	a.position=_opening(target)
	a.location_id=target.location
	a.motion.reset_on_surface(a.position,at.z)
	a.velocity=Vector2.ZERO
	a._impulse_velocity=Vector2.ZERO
	a.direction=Vector2.ZERO
	a._sync_projection()
	view.sync_location_recovery(a)
	view.reset_player_travel_trace()
	if old!=a.location_id:
		if not view.duplication_lake.inside():view.duplication_lake._leave_camera()
		view.reset_camera_for_location()
	else:view._update_camera()
	return true

# Deregister the actual exit at arrival, leaving only its short approved
# silhouette glitch presentation. It cannot be used, targeted, or saved
# as a live return threshold during the disappearing cel.
func _vanish_end(row:Dictionary)->void:
	if not ends.has(row):return
	view.route.door_destinations.erase(row.id)
	ends.erase(row)
	_close_root()
	var art:Sprite2D=row.icon
	if not is_instance_valid(art) or not is_instance_valid(row.node):return
	var glitch:=Glitch.new()
	glitch.trigger(art,3.8)
	_vanishing.append({"node":row.node,"art":art,"glitch":glitch,"age":0.})

func _tick_vanishing(dt:float)->void:
	for i in range(_vanishing.size()-1,-1,-1):
		var fx:Dictionary=_vanishing[i]
		fx.age+=maxf(0.,dt)
		if is_instance_valid(fx.art):fx.glitch.present(fx.art,dt)
		if fx.age>=.46 or not is_instance_valid(fx.node):
			fx.glitch.clear()
			if is_instance_valid(fx.node):
				fx.node.hide()
				fx.node.queue_free()
			_vanishing.remove_at(i)


func _walk_safe(body:Body,from:Vector2,to:Vector2,height:float)->bool:
	for t:float in [0.,.25,.5,.75,1.]:
		var point:=from.lerp(to,t)
		if not body.motion._has_support(point,height,view._decks,true) or not body.fits_walls_at(point,height,body.foot_radius()) or not body._is_dry(point,height):return false
	return true

func _front(row:Dictionary,enabled:bool)->void:
	if is_instance_valid(_foreground):
		_foreground.hide()
		_foreground.queue_free()
		_foreground=null
	if not enabled:return
	var art:Sprite2D=row.get("icon")
	if not is_instance_valid(art):return
	_foreground=Sprite2D.new()
	_foreground.texture=door.OPEN
	_foreground.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_foreground.material=ShaderMaterial.new()
	_foreground.material.shader=FRONT
	view.layer.add_child(_foreground)
	_foreground.global_transform=art.global_transform
	_foreground.z_index=6

func _walk(point:Vector2,facing:Vector2,alpha:float)->void:
	var body:Body=trip.body
	var previous:=body.position
	body.position=point
	body.motion.reset_on_surface(point,body.motion.elevation)
	body._sync_projection()
	trip.movement=facing
	trip.distance=previous.distance_to(point)
	trip.visual_alpha=alpha

# Called after the normal locomotion painter so the real authored walk cels
# follow the threshold motion without allowing input or changing body size.
func present_walk()->void:
	if not busy():return
	view.moon.show_pose(trip.movement,trip.distance,false,view.actor.motion.elevation)
	view.moon.scale=trip.base_scale
	view.moon.modulate.a=float(trip.base_alpha)*float(trip.visual_alpha)
	view.moon._hide_contact=true
	view.moon.queue_redraw()

func _finish_walk(abort:=false)->void:
	_front({},false)
	if abort and is_instance_valid(trip.body):
		var body:Body=trip.body
		body.position=trip.origin
		body.motion.reset_on_surface(body.position,trip.source.height)
		body._sync_projection()
		if not active():_close_root()
	view.moon.scale=trip.base_scale
	view.moon.modulate.a=trip.base_alpha
	if is_instance_valid(trip.body):trip.body.z_index=trip.base_z
	view.moon._hide_contact=false
	view.moon.queue_redraw()
	view._prev=view.actor.position
	door._fade.hide()
	if is_instance_valid(trip.body):trip.body.set_physics_process(trip.physics)
	if not abort and trip.get("vanish_exit",false) and trip.get("arrived",false):_vanish_end(trip.target)
	trip.clear()

func tick(dt:float)->void:
	_tick_vanishing(dt)
	if not busy():
		for row in ends:
			if is_instance_valid(row.appearance):row.appearance.tick(dt)
		return
	age+=dt
	var body:Body=trip.body
	if not is_instance_valid(body):_finish_walk(true);return
	var source:Dictionary=trip.source
	var front:Vector2=trip.front
	var opening:=_opening(source)
	var approach_time:float=trip.approach_duration
	var entry_time:=approach_time+WALK_IN
	if age<entry_time:
		if not _walk_safe(body,trip.origin,front,source.height) or not _walk_safe(body,front,opening,source.height):_finish_walk(true);return
		if age<approach_time:
			var p:=clampf(age/maxf(approach_time,.001),0.,1.)
			_walk(Vector2(trip.origin).lerp(front,p),(front-Vector2(trip.origin)).normalized(),1.)
			return
		var t:=clampf((age-approach_time)/WALK_IN,0.,1.)
		_walk(front.lerp(opening,t),Vector2.UP,1.-smoothstep(.76,1.,t))
		if t>.57 and not is_instance_valid(_foreground):_front(source,true)
		door._fade.modulate.a=smoothstep(.86,1.,t)*.9
		return
	if not committed:
		_front({},false)
		committed=true
		trip.arrived=_commit()
		if not trip.arrived:_finish_walk(true);return
		_front(trip.target,true)
		_walk(_opening(trip.target),Vector2.DOWN,0.)
	var elapsed:=age-entry_time
	if elapsed<CROSS:
		door._fade.modulate.a=(1.-smoothstep(0.,1.,clampf(elapsed/CROSS,0.,1.)))*.9
		return
	door._fade.modulate.a=0.
	var t:=clampf((elapsed-CROSS)/WALK_OUT,0.,1.)
	var at:Vector3=trip.arrival
	var target:Dictionary=trip.target
	var end:=Vector2(at.x,at.y)
	var point:Vector2=_opening(target).lerp(end,t)
	_walk(point,Vector2.DOWN,smoothstep(0.,.26,t))
	if t>.40:_front({},false)
	if elapsed>=CROSS+WALK_OUT:
		_finish_walk()
		view.sync_location_recovery(body)
		view.reset_player_travel_trace()

func snapshot()->Dictionary:
	var rows:Array=[]
	for row in ends:
		rows.append({"id":row.id,"point":[row.point.x,row.point.y],"height":row.height,"location":row.location,"target":_registered_target(row.id)})
	return {"root_target":root_target(),"ends":rows}

func restore(data:Variant)->bool:
	if not data is Dictionary:return false
	if data.is_empty():return true
	var root:Variant=data.get("root_target")
	var rows:Variant=data.get("ends")
	if not root is String or not known_address(root,true) or not rows is Array or rows.size()>MAX_ENDS:return false
	if not rows.is_empty() and root_row().is_empty():return false
	if door.in_room or busy():return false
	var validated:Array[Dictionary]=[]
	for i in rows.size():
		var saved:Variant=rows[i]
		var expected:=PREFIX+str(i+1)
		if not saved is Dictionary or saved.get("id")!=expected or not saved.get("location") is String or not saved.get("target") is String:return false
		if not known_address(saved.location) or not known_address(saved.target):return false
		var pair:Variant=saved.get("point")
		var height:Variant=saved.get("height")
		if not pair is Array or pair.size()!=2 or not (height is int or height is float) or not is_finite(float(height)) or float(height)<0.0 or float(height)>180.0:return false
		for v in pair:
			if not (v is int or v is float) or not is_finite(float(v)) or absf(float(v))>10000.0:return false
		var point:=Vector2(pair[0],pair[1])
		if not _spaced(point,saved.location,[root_row()]+validated,float(height)) or not _solid_threshold(point,height,saved.location):return false
		validated.append({"id":expected,"point":point,"height":float(height),"location":saved.location,"target":saved.target})
	for i in validated.size()-1:
		var previous:String=root_row().location if i==0 else validated[i-1].location
		if validated[i].target!=previous and validated[i].target!=validated[i+1].location:return false
	# The entire array was checked before touching any live route or art.
	view.route.door_destinations[ROOT]=root
	for i in validated.size():
		var row:Dictionary=validated[i]
		var target:String=row.target
		var previous:String=root_row().location if i==0 else validated[i-1].location
		row.erase("target")
		if not _mount(row,previous):return false
		view.route.door_destinations[row.id]=target
	return true
