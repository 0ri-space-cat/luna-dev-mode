extends Node3D
## F6 local spatial law: no address travel, no object reconstruction, no
## fallback to an invisible lower surface and no mutation before validation.
const Magic=preload("res://scripts/skeleton/wand_magic_2d.gd")
const Stage=preload("res://world/hybrid_stage.gd")
const Fox=preload("res://mechanics/fox_body.gd")
const Clone=preload("res://mechanics/luna_clone.gd")
const FX=preload("res://mechanics/spatial_fx.gd")
const BLINK:=4
const SWAP:=5
const MASK:=1|2|4|8
const PICK_MASK:=1|2|4 # Invisible perimeter walls constrain bodies, not the camera ray.
const CLEARANCE:=.045
var gameplay:Node
var world:Node3D
var request:Dictionary={}
var last_rejection:=""
var last_result:Dictionary={}

func setup(g:Node):
	gameplay=g;world=g.world;name="LocalSpatialWand"

func authorized(id:int)->bool:
	return not world.player.has_meta("alchemy_sink_active") and not world.player.has_meta("alchemy_ghost_active") and id in [BLINK,SWAP] and gameplay.wands.can_cast_profile_spell(id) and gameplay.spell==id and gameplay.eyes_open() and not gameplay.modal() and not gameplay.portals.player_transit.active()

func begin(screen:Vector2):
	var id:int=gameplay.spell
	if not authorized(id) or not request.is_empty():return
	if not screen.is_finite() or not get_viewport().get_visible_rect().has_point(screen) or gameplay.hud.is_pointer_over_ui(screen):return
	if gameplay.mana<float(Magic.SPELLS[id].mana) or float(gameplay.cooldowns.get(id,0.))>0.:return
	request={"id":id,"screen":screen,"wand":gameplay.wands.hack_wand_token()}

func cancel():request.clear()

func tick():
	if request.is_empty():return
	var r:=request.duplicate();request.clear()
	var id:int=r.id
	if not authorized(id) or gameplay.wands.hack_wand_token()!=r.wand:return
	if gameplay.mana<float(Magic.SPELLS[id].mana) or float(gameplay.cooldowns.get(id,0.))>0.:return
	last_result={};last_rejection=""
	var origin:Vector3=world.player.global_position
	var ray:Dictionary=gameplay.cursor_ray(r.screen,PICK_MASK)
	if ray.is_empty():_reject("surface");return
	if id==BLINK:
		if not ray.collider is StaticBody3D or (ray.normal as Vector3).y<cos(world.player.floor_max_angle):_reject("surface");return
		var point:Vector3=ray.position
		var target:=point+Vector3.UP*CLEARANCE
		if not _local(origin,target,id):return
		var exclusions:Array[RID]=[world.player.get_rid()]
		if not _dry_support(world.collider.shape,target,exclusions):_reject("support");return
		if not _space(world.collider.shape,target,exclusions):_reject("occupied");return
		if not _clear_path(world.collider.shape,origin,target,exclusions):_reject("path");return
		_move_player(target)
		_commit(id,origin,target)
	else:
		var b:Node3D=ray.collider as Node3D
		if not _compatible(b):_reject("target");return
		var dest:Vector3=b.global_position
		if not _local(origin,dest,id):return
		var excluded:Array[RID]=[world.player.get_rid(),b.get_rid()]
		var player_shape:CapsuleShape3D=world.collider.shape
		var body_shape:CapsuleShape3D=b.collider.shape
		# Current roster has no authored flying ability. Do not equate an
		# ordinary airborne jump or a gravity-gun throw with true flight.
		if not _dry_support(player_shape,dest,excluded) or not _dry_support(body_shape,origin,excluded):_reject("support");return
		var luna_dest:=dest+Vector3.UP*CLEARANCE
		var body_dest:=origin+Vector3.UP*CLEARANCE
		if not _space(player_shape,luna_dest,excluded) or not _space(body_shape,body_dest,excluded):_reject("occupied");return
		if Vector2(luna_dest.x-body_dest.x,luna_dest.z-body_dest.z).length()<player_shape.radius+body_shape.radius+.015:_reject("overlap");return
		if not _clear_path(player_shape,origin,luna_dest,excluded) or not _clear_path(body_shape,dest,body_dest,excluded):_reject("path");return
		# Both tested with both present bodies excluded. No failure branches
		# after the first move; identity, record and physical capsule survive.
		if b is Fox:b.relocate_local(body_dest)
		else:
			b.window_slide.clear(b,true);b.global_position=body_dest;b.velocity=Vector3.ZERO;b.roaming_goal=Vector3.INF;b.birth_exit=body_dest;b.portal_flight=0.;b.girl.reset_motion();b.reset_physics_interpolation()
		gameplay.portals.locks[b.get_instance_id()]=b
		_move_player(luna_dest)
		_commit(id,origin,luna_dest,b.entity_id)

func _reject(cause:String):last_rejection=cause

func _local(a:Vector3,b:Vector3,id:int)->bool:
	if not b.is_finite() or (a.x>20.)!=(b.x>20.) or (b.x>20.)!=world.lake.inside or not world.stage.is_walkable(b):_reject("region");return false
	var d:=a.distance_to(b)
	if d<.08 or d>float(gameplay.wands.magic.power(id))*Stage.UNIT:_reject("range");return false
	return true

func _compatible(body:Node3D)->bool:
	if not is_instance_valid(body) or body.has_meta("alchemy_sink_active") or body.has_meta("alchemy_ghost_active") or not body.is_visible_in_tree() or body.is_queued_for_deletion():return false
	if body.has_method("in_stasis") and body.in_stasis():return false
	if body is Fox:
		return gameplay.foxes.get(body.entity_id)==body and bool(body.get_parameter("alive")) and not body.stored and not body.held and not body.portal_pending() and not body.freeze and absf(body.sim_velocity().y)<.7
	if body is Clone:
		return world.lake.clones.get(body.entity_id)==body and not body.portal_in_transit and body.action!="BIRTH" and absf(body.velocity.y)<.7
	return false

func _query(shape:CapsuleShape3D,at:Vector3,excluded:Array[RID])->PhysicsShapeQueryParameters3D:
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=shape;q.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*(shape.height*.5+.018))
	q.collision_mask=MASK;q.exclude=excluded;q.margin=.004
	return q

func _space(shape:CapsuleShape3D,at:Vector3,excluded:Array[RID])->bool:
	var q:=_query(shape,at,excluded)
	if not world.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():return false
	for k in gameplay.portals.reservations:
		var o:Dictionary=gameplay.portals.reservations[k]
		var p:Vector3=o.position
		if Vector2(at.x-p.x,at.z-p.z).length()<shape.radius+float(o.radius)+.05 and at.y<p.y+float(o.height) and p.y<at.y+shape.height:return false
	return true

func _clear_path(shape:CapsuleShape3D,a:Vector3,b:Vector3,excluded:Array[RID])->bool:
	# A capsule sweep, not just a ray from two center points. The very
	# slight lift is the same clearance as a normal snapped body.
	var q:=_query(shape,a+Vector3.UP*CLEARANCE,excluded)
	q.motion=b-a
	var sweep:=world.get_world_3d().direct_space_state.cast_motion(q)
	return sweep.size()==2 and sweep[0]>.997

func _dry_support(shape:CapsuleShape3D,feet:Vector3,excluded:Array[RID])->bool:
	# Support under center and capsule footprint; reject lip/water, moving
	# bodies and lower surfaces hidden below the actually selected one.
	for offset:Vector3 in [Vector3.ZERO,Vector3.RIGHT*shape.radius*.80,Vector3.LEFT*shape.radius*.80,Vector3.FORWARD*shape.radius*.80,Vector3.BACK*shape.radius*.80]:
		var p:=feet+offset
		if not world.stage.is_walkable(p):return false
		var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.13,p-Vector3.UP*.17,1|2|8)
		q.exclude=excluded
		var support:=world.get_world_3d().direct_space_state.intersect_ray(q)
		if support.is_empty() or not support.collider is StaticBody3D or support.collider.has_meta("temporary_alchemy_support") or (support.normal as Vector3).y<cos(world.player.floor_max_angle) or world.stage.in_water(support.position):return false
		if absf(float(support.position.y)-feet.y)>.15:return false
	return true

func _move_player(at:Vector3):
	var p:CharacterBody3D=world.player
	world.window_slide.clear(p,true)
	p.global_position=at;p.velocity=Vector3.ZERO;p.reset_physics_interpolation()
	world.portal_flight=0.;world.magic_jump_kind=-1;world.jump_queued=false
	world.amount=0.;world.sprint=0.;world.air=0.;world.last_input=Vector2.ZERO
	world.girl.reset_motion()
	gameplay.click_goal=Vector3.INF;gameplay.click_run=false;gameplay.last_click=Vector3.INF;gameplay.last_click_time=-10.
	gameplay.portals.locks[p.get_instance_id()]=p

func _commit(id:int,origin:Vector3,dest:Vector3,target:=""):
	gameplay.mana-=float(Magic.SPELLS[id].mana);gameplay.cooldowns[id]=Magic.SPELLS[id].cooldown
	gameplay.releases+=1;gameplay.last_spell_contact=target
	gameplay.show_tool(dest)
	last_result={"id":id,"origin":origin,"destination":dest,"target":target}
	# Existing neutral transport burst, no extra damage or speculative art.
	for point:Vector3 in [origin,dest]:
		var flash:=FX.new();add_child(flash);flash.burst(id,point+Vector3.UP*.25)
