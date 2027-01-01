extends RefCounted
## Authored, ground-level breakable terrain. No guessed material-name rule:
## only registered geometry can be opened by the transferable landing effect.
signal rock_broken(id:String,location:String,point:Vector2)
const Motion=preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const HEIGHT:=44.0
const LAYER:=1 << 9 # Dedicated shared height band; never the meadow boundary.
var world:Node
var entries:Dictionary={}

func setup(owner:Node)->void:
	world=owner

# Level authors choose stable IDs, physical footprints and existing art.
# All entries share one collision height band, independent of ordinary walls.
func register_rock(id:String,location:String,bounds:Rect2,texture:Texture2D)->bool:
	if id.length()>96 or not id.is_valid_identifier() or entries.has(id) or texture==null or not bounds.has_area() or not bounds.position.is_finite() or not bounds.size.is_finite():return false
	# Only dry ground in this authored location. Reject overlapping
	# geometry instead of accidentally removing a different terrain record.
	for point:Vector2 in [bounds.position,bounds.end,Vector2(bounds.position.x,bounds.end.y),Vector2(bounds.end.x,bounds.position.y),bounds.get_center()]:
		if world._entity_location(point)!=location:return false
		if not world._decks.any(func(surface:Dictionary):return is_zero_approx(Motion.surface_height(surface,point)) and Motion.surface_contains(surface,point)):return false
		if not world.actor._is_dry(point,0.0):return false
	for other:Dictionary in world._walls:
		if bounds.intersects(other.bounds):return false
	var wall:Dictionary={"bounds":bounds,"height":HEIGHT,"layer":LAYER,"breakable_id":id}
	world._walls.append(wall)
	world.invalidate_native_mask_rules()
	var solid:StaticBody2D=world._build_wall(wall)
	# _build_wall adds the same walkable-top record used by all terrain.
	var top:Dictionary=world._surfaces[-1]
	var visual_root:=Node2D.new()
	visual_root.position=bounds.get_center()
	world.layer.add_child(visual_root)
	var art:=Sprite2D.new()
	art.texture=texture
	art.scale=Vector2.ONE*(bounds.size.x/maxf(1.0,texture.get_width()*.9))
	art.position=Vector2(0,-HEIGHT*.48)
	visual_root.add_child(art)
	entries[id]={"location":location,"wall":wall,"top":top,"solid":solid,"art":art,"visual_root":visual_root,"broken":false,"fade":-1.0}
	return true

func snapshot()->Dictionary:
	var result:Dictionary={}
	for id in entries:
		if entries[id].broken:result[id]=true
	return result

func valid_snapshot(state:Variant)->bool:
	if not state is Dictionary:return false
	for id in state:
		if not id is String or not entries.has(id) or not state[id] is bool or state[id]!=true:return false
	return true

# Restore before body validation: a save may now stand on the opened path.
# The profile loader uses a fresh instance, never resurrects terrain under an
# existing live body. Missing field in old saves means intact terrain.
func restore(state:Variant)->bool:
	if not valid_snapshot(state):return false
	for id in entries:
		if entries[id].broken and not state.has(id):return false
	for id in state:
		if not entries[id].broken:_break(id,false)
	return true

func impact(source:Body,contact:Vector3,radius:float)->int:
	if not is_instance_valid(source) or not contact.is_finite() or not is_finite(radius) or radius<=0.0 or not source.uses_module("STOMP"):return 0
	var reached:Array[String]=[]
	var center:=Vector2(contact.x,contact.y)
	for id in entries:
		var entry:Dictionary=entries[id]
		if entry.broken or entry.location!=source.get_world_location_id():continue
		var bounds:Rect2=entry.wall.bounds
		# Ground wave, or direct landing on this particular rock's top.
		var on_top:=absf(contact.z-HEIGHT)<=1.0 and bounds.grow(source.foot_radius()).has_point(center)
		if not on_top and absf(contact.z)>9.0:continue
		var nearest:=center.clamp(bounds.position,bounds.end)
		if nearest.distance_to(center)>radius:continue
		var occluders:Array[Dictionary]=source.walls.filter(func(wall:Dictionary):return wall!=entry.wall)
		if not Body.segment_clears_walls(Vector3(center.x,center.y,contact.z+12.0),Vector3(nearest.x,nearest.y,contact.z+12.0),occluders):continue
		reached.append(id)
	# Evaluate against the original geometry so a wave cannot open a path
	# through a shielded second wall during the same physics tick.
	for id in reached:_break(id,true)
	return reached.size()

func _break(id:String,animate:bool)->void:
	var entry:Dictionary=entries[id]
	entry.broken=true
	world._walls.erase(entry.wall)
	world.invalidate_native_mask_rules()
	world._surfaces.erase(entry.top)
	if animate:
		var removed:Array[Dictionary]=[entry.top]
		world.observation_surfaces._release_unsupported(removed)
	var solid:StaticBody2D=entry.solid
	# Disable the physical shape before the following body-motion tick; avoid
	# changing physics server state during a collision-query flush.
	if animate:solid.set_deferred("collision_layer",0)
	else:solid.collision_layer=0
	solid.queue_free()
	var art:Sprite2D=entry.art
	if animate:
		# Existing artwork, a brief settling/fade alongside the actual stomp
		# wave. Final authored rubble artwork can replace this test presentation.
		entry.fade=0.0
		rock_broken.emit(id,entry.location,entry.wall.bounds.get_center())
	else:
		art.hide()
		entry.visual_root.queue_free()
	if is_instance_valid(world.click_walk):world.click_walk.cancel()
	if is_instance_valid(world.utility_artifacts):world.utility_artifacts.rewind_motion.discard_interval()

# Presentation follows world time, exactly like the real terrain state.
func tick(dt:float)->void:
	if dt<=0.0:return
	for entry:Dictionary in entries.values():
		if entry.fade<0.0:continue
		entry.fade=minf(.22,entry.fade+dt)
		var t:float=entry.fade/.22
		entry.art.modulate.a=1.0-t
		entry.art.position.y=-HEIGHT*.48+9.0*t*t
		if t>=1.0:
			entry.fade=-1.0
			entry.visual_root.queue_free()
