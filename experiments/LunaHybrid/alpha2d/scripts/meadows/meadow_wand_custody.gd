extends RefCounted
## Scripted one-wand custody: the retained physical wand follows a real
## illustrated NPC, not an inventory copy. No player or clone receives magic.
const Heroes=preload("res://alpha2d/scripts/meadows/meadow_named_heroes.gd")
const META:=&"meadow_real_wand_holder"
var holder_id:=""
var safe:=Vector3.INF
var _decoys:Dictionary={}

func active()->bool:return not holder_id.is_empty()

func _candidate(w:Node,id:String)->Node:
	var b:Node=w.entities.get_entity(id)
	if not is_instance_valid(b) or b.is_queued_for_deletion() or b.stowed or not b.get_parameter("alive") or b.accepts_player_input() or b.record.category!="hero_chibi":return null
	return b

func _safe_at(w:Node,b:Node)->Vector3:
	var p:Vector2=b.position
	var h:float=b.motion.elevation
	if b.motion.grounded and w.loose_tools.anchor_valid(w,p,h) and w._clear_of_ground_tools("wand",p):return Vector3(p.x,p.y,h)
	return Vector3.INF

func claim(w:Node,id:String)->bool:
	# Only the authored original can steal. A world with an intentionally
	# duplicated lake wand must resolve to one wand before using this event.
	if active() or w.world_clock.scale()<=0. or id!=Heroes.base_id("chibi") or not w.projection.carried or w.wand_pair.duplicate!=null or not w._profile_quiet() or not w._can_use_scene_controls():return false
	var b:=_candidate(w,id)
	if b==null or b.location_id!=w.actor.location_id or not w._ground_tool_reachable(b.position,b.motion.elevation):return false
	var fallback:=_safe_at(w,b)
	if not fallback.is_finite():return false
	if not w.projection.drop_at(b.position,b.location_id):return false
	holder_id=id
	safe=fallback
	w.wand_pair.held=""
	w.fire.cancel_windup()
	w.loose_tools.velocities.erase(w.loose_tools.wand_identity(w))
	w._ground_wand.hide()
	w._wand_contact.hide()
	b.set_meta(META,true)
	_sync_decoys(w)
	return true

# Copies may look exactly like the source without creating a real second
# wand. This derived pose carries no projection, ownership, or spell slot.
func _sync_decoys(w:Node)->void:
	var next:Dictionary={}
	if active() and w.delayed_echo.groups.has(holder_id):
		for id:String in w.delayed_echo.groups[holder_id].followers:
			var b:=_candidate(w,id)
			if b!=null:
				b.set_meta(&"meadow_echo_wand_pose",true)
				next[id]=true
	for id:String in _decoys:
		if next.has(id):continue
		var b:Node=w.entities.get_entity(id)
		if is_instance_valid(b) and b.has_meta(&"meadow_echo_wand_pose"):b.remove_meta(&"meadow_echo_wand_pose")
	_decoys=next

# The quest may request this event; there is no automatic self-copy in
# the ordinary prototype nor any replay of a physical ownership change.
func create_echo(w:Node,id:String,delay:=-1.)->String:
	if not active() or holder_id!=id or not w.pause_world.mode.is_empty() or w.world_clock.scale()<=0.:return ""
	var copy:String=w.delayed_echo.spawn_copy(w,id,delay)
	if not copy.is_empty():_sync_decoys(w)
	return copy

func clear(w:Node)->void:
	var old:Node=w.entities.get_entity(holder_id) if active() else null
	if is_instance_valid(old) and old.has_meta(META):
		old.remove_meta(META)
		var art:Variant=old.get_meta(&"named_hero_visual",null)
		if is_instance_valid(art) and is_instance_valid(art._custody_art):art._custody_art.hide()
	holder_id=""
	safe=Vector3.INF
	_sync_decoys(w)

func _return_to_ground(w:Node)->bool:
	var p:=Vector2(safe.x,safe.y)
	var h:=safe.z
	if not safe.is_finite() or not w.loose_tools.anchor_valid(w,p,h) or not w._clear_of_ground_tools("wand",p):
		# A removed temporary floor or an occupied fallback must never
		# permanently lose the only wand. Recover it to the player.
		clear(w)
		w.projection.carried=true
		w.wand_pair.held=w.wand_pair.retained
		w._ground_wand.hide()
		return true
	clear(w)
	w.projection.ground_position=p
	w.projection.ground_location_id=w._entity_location(p)
	w._restore_ground_wand(p,h)
	return true

func drop(w:Node,id:String)->bool:
	if not active() or holder_id!=id:return false
	var b:=_candidate(w,id)
	if b!=null:
		var at:=_safe_at(w,b)
		if at.is_finite():safe=at
	return _return_to_ground(w)

func reclaim(w:Node,id:String)->bool:
	if not active() or holder_id!=id or not w._can_use_scene_controls() or not w._profile_quiet():return false
	var b:=_candidate(w,id)
	if b==null or b.location_id!=w.actor.location_id or not b.motion.grounded or not w._ground_tool_reachable(b.position,b.motion.elevation):return false
	clear(w)
	w.projection.carried=true
	w.wand_pair.held=w.wand_pair.retained
	w._ground_wand.hide()
	w.hud.activate_tool("wand")
	return true

func sync(w:Node)->void:
	if not active():return
	var b:=_candidate(w,holder_id)
	if b==null or not w.spatial.contains(b.position):
		_return_to_ground(w)
		return
	w.projection.ground_position=b.position
	w.projection.ground_location_id=b.location_id
	var at:=_safe_at(w,b)
	if at.is_finite():safe=at
	_sync_decoys(w)

func snapshot()->Dictionary:
	return {"holder":holder_id,"safe":[safe.x,safe.y,safe.z]} if active() else {}

static func valid_state(w:Node,d:Dictionary,rows:Array)->bool:
	var value:Variant=d.get("wand_custody",{})
	if not value is Dictionary:return false
	if value.is_empty():return true
	if value.size()!=2 or value.get("holder")!=Heroes.base_id("chibi") or not value.get("safe") is Array or value.safe.size()!=3:return false
	if not value.safe.all(func(n):return (n is float or n is int) and is_finite(float(n)) and absf(float(n))<100000.):return false
	if value.safe[2]<0 or value.safe[2]>1000 or not w.spatial.contains(Vector2(value.safe[0],value.safe[1])):return false
	var wand:Variant=d.get("wand")
	var lake:Variant=d.get("duplication_lake",{})
	if not wand is Dictionary or wand.get("carried")!=false or not lake is Dictionary or lake.get("base")!=wand or not lake.get("pair") is Dictionary or lake.pair.get("retained")!=w.WandPair.ORIGINAL or lake.pair.get("duplicate")!={} or lake.pair.get("held")!="" or d.get("wand_motion",{})!={} or d.get("wand_height")!=0:return false
	var velocities:Variant=d.get("loose_tool_velocity",{})
	if not velocities is Dictionary or velocities.has("wand") or velocities.has("wand-copy"):return false
	for row:Variant in rows:
		if row is Dictionary and row.get("id")==value.holder:
			var life:Variant=row.get("life")
			var control:Variant=row.get("control")
			return row.get("category")=="hero_chibi" and row.get("stowed")==false and life is Dictionary and life.get("alive")==true and control is Dictionary and control.get("control_source")!="PLAYER" and row.get("position")==wand.get("position") and row.get("location_id")==wand.get("location_id")
	return false

func restore(w:Node,value:Dictionary)->bool:
	clear(w)
	if value.is_empty():return true
	var b:=_candidate(w,value.holder)
	if b==null or w.projection.carried or w.wand_pair.duplicate!=null:return false
	var at:=Vector3(value.safe[0],value.safe[1],value.safe[2])
	if not w.spatial.contains(Vector2(at.x,at.y)):return false
	holder_id=value.holder
	safe=at
	b.set_meta(META,true)
	w._ground_wand.hide()
	w._wand_contact.hide()
	_sync_decoys(w)
	return true
