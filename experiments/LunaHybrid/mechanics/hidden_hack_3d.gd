extends Node3D
## Private spell transport. Slot/access/custody belongs to the physical wand
## profile; a contact never grants rights or opens an editor by itself.
const Fox=preload("res://mechanics/fox_body.gd")
const Visual=preload("res://mechanics/hidden_signal_art_3d.gd")
const ID:=11
const COST:=12.
const COOLDOWN:=2.
const WINDUP:=.22
const REACH:=7.4
const LEASE_REACH:=8.
const SPEED:=8.5
var game:Node
# Test-only fixture dependency; shipping profile is obtained from game.wands.
var profile_fixture:Node
var windup:=-1.
var aim:=Vector3.INF
var shot:Node3D
var heading:=Vector3.ZERO
var remaining:=0.
var bounced:=false
var token:=""
var stage_id:=0
var reset_id:=0
var caster_instance:=0
var launch_developer:=false
var authority_lost:=false
var lease:Dictionary={}
var last_receiver:=""
var last_reflections:=0
func setup(owner:Node):game=owner
func _profile()->Node:
	return profile_fixture if is_instance_valid(profile_fixture) else (game.get("wands") if "wands" in game else null)
func authorized()->bool:
	var p:=_profile()
	return is_instance_valid(p) and p.has_method("can_cast_hidden_hack") and p.can_cast_hidden_hack() and game.active_tool=="wand" and game.tool_is_carried("wand")
func _token()->String:
	var p:=_profile()
	return str(p.hack_wand_token()) if is_instance_valid(p) and p.has_method("hack_wand_token") else ""
func _developer()->bool:
	var p:=_profile()
	return is_instance_valid(p) and p.has_method("hack_wand_developer") and p.hack_wand_developer()
func _same_caster()->bool:
	return game.world.player.get_instance_id()==caster_instance and game.world.stage.get_instance_id()==stage_id and game.world.reset_count==reset_id and not game.portals.player_transit.active()
func _controls()->bool:
	return game.eyes_open() and not game.modal() and not game.get_tree().paused and not game.portals.player_transit.active() and game.hud.hud.dragged_item.is_empty() and (not is_instance_valid(game.inventory) or game.inventory.dragging_id.is_empty())
func _authority()->bool:
	return authorized() and not token.is_empty() and _token()==token and _same_caster()
func begin(target:Vector3)->bool:
	if not authorized() or not _controls() or game.spell!=ID or windup>=0. or is_instance_valid(shot) or game.mana<COST or float(game.cooldowns.get(ID,0.))>0. or not target.is_finite():return false
	lease.clear();token=_token();stage_id=game.world.stage.get_instance_id();reset_id=game.world.reset_count;caster_instance=game.world.player.get_instance_id()
	launch_developer=_developer();authority_lost=false
	aim=target;windup=0.;last_receiver="";last_reflections=0;bounced=false
	game.click_goal=Vector3.INF;game.show_tool(aim);return true
func cancel_authority():
	windup=-1.
	if is_instance_valid(shot):authority_lost=true
	if not lease.is_empty() and game.hud.editor.visible and game.hud.editor.id==lease.target:game.hud.close_hack()
	lease.clear()
func _launch():
	if not _authority() or not _controls() or game.spell!=ID or game.mana<COST or float(game.cooldowns.get(ID,0.))>0.:return
	game.mana-=COST;game.cooldowns[ID]=COOLDOWN;game.releases+=1;game.last_spell_contact=""
	launch_developer=launch_developer and _developer()
	var origin:Vector3=game._muzzle(aim)
	heading=game.wand_axis(aim)
	if heading.is_zero_approx():return
	remaining=REACH
	shot=_signal(origin,.0)
	_signal(origin,Visual.MUZZLE)
func _signal(at:Vector3,seconds:float,normal:=Vector3.ZERO)->Node3D:
	var spark:=Visual.new()
	add_child(spark);spark.global_position=at
	spark.start(heading,game.world.camera,seconds,normal)
	return spark
func _id(body:Node)->String:
	var id:String=game.world.hero_identity(body)
	return id if not id.is_empty() else str(body.entity_id) if is_instance_valid(body) and "entity_id" in body else ""
func _valid_body(body:Node)->bool:
	if body==game.world.player:return false
	if not is_instance_valid(body) or body.is_queued_for_deletion() or not body.is_visible_in_tree() or (body.global_position.x>20.)!=(game.world.player.global_position.x>20.):return false
	if body==game.world.canonical_luna:return launch_developer and _developer() and game.world.hero_state_for(body)!=null and game.world.canonical_luna_state.health>0. and not game.world.hero_in_transit(body)
	if body is Fox:return not body.stored and not body.portal_pending() and not ("earth_encased" in body and bool(body.earth_encased)) and game.foxes.get(body.entity_id)==body
	return game.registered_hack_tree(body) or (launch_developer and _developer() and game.registered_hack_clone(body) and not body.portal_in_transit)
func _leased_body(id:String)->Node:
	if id=="LUNA":return game.world.canonical_luna
	var b:Node=game.foxes.get(id)
	if is_instance_valid(b):return b
	b=game.world.lake.clones.get(id)
	return b if is_instance_valid(b) else game.world.maples.get(id)
func lease_valid(body:Node)->bool:
	return not lease.is_empty() and not authority_lost and _authority() and _valid_body(body) and body.get_instance_id()==int(lease.get("instance",0)) and not bool(lease.get("self",false)) and _id(body)==str(lease.get("target","")) and body.global_position.distance_to(game.world.player.global_position)<=LEASE_REACH and is_instance_valid(game.hud.editor) and game.hud.editor.visible and game.hud.editor.id==_id(body)
func self_lease_valid()->bool:
	return not lease.is_empty() and bool(lease.get("self",false)) and lease.get("target","")==_id(game.world.player) and int(lease.get("instance",0))==game.world.player.get_instance_id() and not authority_lost and _authority() and launch_developer and _developer() and game.hud.editor.visible and game.hud.editor.id==_id(game.world.player)
func owns_editor(id:String)->bool:return not lease.is_empty() and lease.get("target","")==id
func _dispatch(body:Node,instance:int,reflected:bool):
	if authority_lost or not _authority() or not _controls() or not is_instance_valid(body) or body.get_instance_id()!=instance:return
	if body==game.world.player:
		if not reflected or not launch_developer or not _developer():return
		lease={"target":_id(body),"instance":instance,"self":true}
		game.click_goal=Vector3.INF;game.hud.show_hack(_id(body),game._luna_spec(),game.world.camera.unproject_position(body.global_position+Vector3.UP*.8))
	elif _valid_body(body) and body.global_position.distance_to(game.world.player.global_position)<=LEASE_REACH:
		lease={"target":_id(body),"instance":instance}
		var clone:bool=game.registered_hack_clone(body) or body==game.world.canonical_luna
		var spec:Dictionary=game._hero_spec(body) if body==game.world.canonical_luna else game.world.lake.clone_spec(body) if clone else body.target_schema()
		if clone:
			spec.tabs.erase("Разум")
			spec["hide_identity_actions"]=true
		# Ordinary field reach is leased, not remote ownership/copy/delete.
		if not game.ordinary_hack_reachable(body):spec["can_copy"]=false;spec["can_delete"]=false;spec["hide_identity_actions"]=true
		game.click_goal=Vector3.INF;var collider:CollisionShape3D=game.world.canonical_luna_state.collider_for(body) if body==game.world.canonical_luna else body.collider
		game.hud.show_hack(_id(body),spec,game.world.camera.unproject_position(body.global_position+Vector3.UP*collider.shape.height*.72))
func _end(at:Vector3,body:Node=null,normal:=Vector3.ZERO):
	_signal(at,Visual.CONTACT,normal if body is StaticBody3D else Vector3.ZERO)
	if is_instance_valid(shot):shot.queue_free();shot=null
	if is_instance_valid(body):
		last_receiver=_id(body) if body==game.world.player or _valid_body(body) else ""
		if not last_receiver.is_empty():_dispatch.call_deferred(body,body.get_instance_id(),bounced)
func _flight(dt:float):
	if not is_instance_valid(shot):return
	if not _authority():authority_lost=true
	if not _developer():launch_developer=false
	if not _same_caster():shot.queue_free();shot=null;return
	if dt<=0.:return
	var a:Vector3=shot.global_position
	var length:=minf(remaining,SPEED*dt)
	var b:=a+heading*length
	var mask:int=game.world.hero_pick_mask(game.BODY_MASK|16|(2 if bounced else 0))
	var ray:=PhysicsRayQueryParameters3D.create(a,b,mask)
	ray.collide_with_areas=true
	if not bounced:ray.exclude=[game.world.player.get_rid()]
	var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		remaining-=length;shot.global_position=b
		if remaining<=.001:_end(b)
		return
	var point:Vector3=hit.position;var normal:Vector3=hit.normal
	var body:Node=hit.collider
	if body is Area3D and game.registered_hack_tree(body.get_parent()):body=body.get_parent()
	remaining-=a.distance_to(point)
	# Only explicitly authored reflective wall contacts may rebound; floor,
	# invisible scene borders and the second wall contact are terminal.
	if not bounced and body is StaticBody3D and bool(body.get_meta("reflects_projectiles",false)) and absf(normal.y)<.45 and remaining>.05:
		_signal(point,Visual.BOUNCE,normal)
		bounced=true;last_reflections=1;heading=heading.bounce(normal).normalized();shot.global_position=point+normal*.025;shot.redirect(heading);remaining-=.025
		return
	_end(point,body,normal)
func tick(real_dt:float,sim_dt:float):
	if not lease.is_empty() and (not game.hud.editor.visible or game.hud.editor.id!=lease.target):lease.clear()
	if not lease.is_empty() and (not _authority() or (bool(lease.get("self",false)) and not self_lease_valid()) or (not bool(lease.get("self",false)) and not lease_valid(_leased_body(lease.target)))):
		game.hud.close_hack();lease.clear()
	if windup>=0.:
		if not _authority() or not _controls() or game.spell!=ID:windup=-1.
		else:
			game.show_tool(aim);windup+=real_dt
			if windup>=WINDUP:windup=-1.;_launch()
	_flight(sim_dt)
	if sim_dt>0. and get_child_count()>0:
		for signal_fx in get_children():
			if signal_fx is Visual and not signal_fx.is_queued_for_deletion():
				if _same_caster():signal_fx.advance(sim_dt)
				else:signal_fx.queue_free()
