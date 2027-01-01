extends Node3D
## F6 local return to the same process-instance from the shared world history.
## No rollback of other entities, parameters, resources or world clock.
const Stage=preload("res://world/hybrid_stage.gd")
const Magic=preload("res://scripts/skeleton/wand_magic_2d.gd")
const Fox=preload("res://mechanics/fox_body.gd")
const Clone=preload("res://mechanics/luna_clone.gd")
const FX=preload("res://mechanics/spatial_fx.gd")
const ID:=6
const TARGET_REACH:=150.
const ECHO_REACH:=200.
var gameplay:Node
var world:Node3D
var request:Dictionary={}
var last_rejection:=""
var last_result:Dictionary={}
func setup(g:Node):
	gameplay=g;world=g.world;name="TimeEcho"
func supports_echo()->bool:return is_instance_valid(gameplay.world_history)
func authorized()->bool:
	return supports_echo() and gameplay.wands.can_cast_profile_spell(ID) and gameplay.spell==ID and gameplay.eyes_open() and not gameplay.modal() and not gameplay.portals.player_transit.active()
func begin(screen:Vector2):
	if not authorized() or not request.is_empty():return
	if not screen.is_finite() or not get_viewport().get_visible_rect().has_point(screen) or gameplay.hud.is_pointer_over_ui(screen):return
	if gameplay.mana<float(Magic.SPELLS[ID].mana) or float(gameplay.cooldowns.get(ID,0.))>0.:return
	request={"screen":screen,"wand":gameplay.wands.hack_wand_token()}
func cancel():request.clear()
func _reject(cause:String):last_rejection=cause
func _compatible(b:Node3D)->bool:
	if not is_instance_valid(b) or not b.is_visible_in_tree() or b.is_queued_for_deletion() or not b.has_method("in_stasis") or b.in_stasis():return false
	if b is Fox:
		if not b.window_brace.is_zero_approx() or b.window_knockdown.active() or gameplay.foxes.get(b.entity_id)!=b or not bool(b.get_parameter("alive")) or b.stored or b.held or b.portal_pending() or b.freeze or b._local_pending.is_finite() or gameplay.capsule_flight.get("body")==b:return false
	elif b is Clone:
		if world.lake.clones.get(b.entity_id)!=b or b.portal_in_transit or b.action=="BIRTH" or b.window_slide.active():return false
	else:return false
	var p:Vector3=b.global_position
	return (p.x>20.)==world.lake.inside and world.stage.is_walkable(p) and not world.stage.in_water(p)
func _local(a:Vector3,b:Vector3,reach:float,excluded:Array[RID])->bool:
	if not a.is_finite() or not b.is_finite() or (a.x>20.)!=(b.x>20.) or (b.x>20.)!=world.lake.inside or not world.stage.is_walkable(b) or a.distance_to(b)>reach*Stage.UNIT:return false
	var q:=PhysicsRayQueryParameters3D.create(a+Vector3.UP*.12,b+Vector3.UP*.12,1|2|8)
	q.exclude=excluded
	return world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func tick():
	if request.is_empty():return
	var r:=request.duplicate();request.clear()
	if not authorized() or gameplay.wands.hack_wand_token()!=r.wand:return
	if gameplay.mana<float(Magic.SPELLS[ID].mana) or float(gameplay.cooldowns.get(ID,0.))>0.:return
	last_result={};last_rejection=""
	var ray:Dictionary=gameplay.cursor_ray(r.screen,1|2|4)
	var b:Node3D=ray.get("collider") as Node3D
	if not _compatible(b):_reject("target");return
	var current:Vector3=b.global_position
	var exclusions:Array[RID]=[b.get_rid(),world.player.get_rid()]
	if not _local(world.player.global_position,current,TARGET_REACH,exclusions):_reject("range_or_wall");return
	var past:Vector3=gameplay.world_history.echo_position(b,float(gameplay.wands.magic.power(ID)))
	if not past.is_finite():_reject("history");return
	if current.distance_to(past)<.08 or not _local(current,past,ECHO_REACH,exclusions):_reject("return_range_or_wall");return
	var spatial:Node=gameplay.spatial_wand
	var shape:CapsuleShape3D=b.collider.shape
	var dest:Vector3=past+Vector3.UP*spatial.CLEARANCE
	# Luna is not excluded at arrival: unlike SWAP she does not move.
	var body_only:Array[RID]=[b.get_rid()]
	if not spatial._dry_support(shape,past,body_only):_reject("support");return
	if not spatial._space(shape,dest,body_only):_reject("occupied");return
	if b is Fox:b.relocate_local(dest)
	else:
		b.global_position=dest;b.velocity=Vector3.ZERO;b.roaming_goal=Vector3.INF;b.birth_exit=dest;b.portal_flight=0.;b.girl.reset_motion();b.reset_physics_interpolation()
	gameplay.portals.locks[b.get_instance_id()]=b
	gameplay.mana-=float(Magic.SPELLS[ID].mana);gameplay.cooldowns[ID]=Magic.SPELLS[ID].cooldown
	gameplay.releases+=1;gameplay.last_spell_contact=b.entity_id;gameplay.click_goal=Vector3.INF
	gameplay.show_tool(current)
	last_result={"id":ID,"origin":current,"destination":dest,"target":b.entity_id}
	for point:Vector3 in [current,dest]:
		var flash:=FX.new();add_child(flash);flash.burst(ID,point+Vector3.UP*.25)
