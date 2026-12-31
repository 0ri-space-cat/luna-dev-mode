extends Node3D
## Five-real-second scouting projection. No actor, collider, inventory,
## observer, damage immunity or save state. The original physical Luna stays
## in the world and any actual displacement ends this temporary transaction.
const Model=preload("res://luna/luna.gd")
const Stage=preload("res://world/hybrid_stage.gd")
const ID:=9
const COST:=15.
const COOLDOWN:=8.
const REACH:=200.*Stage.UNIT
const SPEED:=100.*Stage.UNIT
const BODY_TOLERANCE:=2.*Stage.UNIT
const KEYS:={KEY_W:Vector2.UP,KEY_UP:Vector2.UP,KEY_S:Vector2.DOWN,KEY_DOWN:Vector2.DOWN,KEY_A:Vector2.LEFT,KEY_LEFT:Vector2.LEFT,KEY_D:Vector2.RIGHT,KEY_RIGHT:Vector2.RIGHT}
var game:Node
var remaining:=0.
var point:=Vector3.INF
var origin:=Vector3.INF
var actor:CharacterBody3D
var address:Node3D
var reset_id:=0
var visual:Node3D
var held:Dictionary={}
var last_real_usec:=0
var age:=0.
var old_camera_pan:=Vector2.ZERO
var visual_phase:=0.
func setup(g:Node):game=g;process_mode=Node.PROCESS_MODE_ALWAYS;set_process(false)
func active()->bool:return remaining>0.
func authorized()->bool:
	return game.wands.duplicate_exists and game.active_tool=="wand" and game.inventory.physical_carried(game.wands.retained_body) and game.wands.modes.get(game.wands.hack_wand_token()) in ["DEVELOPER","PLAYFUL"] and game.wands.magic.slots.has(ID) and game.wands.magic.selected==ID and not game.wands.legacy_preview
func cast()->bool:
	var w:Node=game.world
	if active() or not authorized() or not game.eyes_open() or game.modal() or game.portals.player_transit.active() or game.get_tree().paused or not w.player.is_on_floor() or w.portal_flight>0. or game.health<=0. or game.mana<COST or game.cooldowns.get(ID,0.)>0. or not game.inventory.dragging_id.is_empty() or not game.hud.hud.dragged_item.is_empty():return false
	if not w.stage.is_walkable(w.player.global_position):return false
	var seconds:=clampf(float(game.wands.magic.power(ID)),1.,5.)
	actor=w.player;origin=actor.global_position;point=origin;address=w.stage;reset_id=w.reset_count;remaining=seconds;age=0.;visual_phase=0.;old_camera_pan=w.camera_pan
	last_real_usec=Time.get_ticks_usec();held.clear()
	for key:Key in KEYS:
		if Input.is_physical_key_pressed(key):held[key]=true
	game.click_goal=Vector3.INF;game.click_run=false;game.cancel_pointer();game.magic_held=false;w.jump_queued=false;w.magic_jump_kind=-1
	actor.velocity.x=0.;actor.velocity.z=0.
	visual=Model.new();add_child(visual);visual.global_position=origin;visual.scale=w.girl.scale;visual.rotation.y=w.girl.rotation.y
	var paint:=ShaderMaterial.new();paint.shader=preload("res://mechanics/phantom_paint_3d.gdshader")
	var ink:=ShaderMaterial.new();ink.shader=preload("res://mechanics/phantom_ink_3d.gdshader");paint.next_pass=ink
	for mesh:MeshInstance3D in visual.rig.find_children("*","MeshInstance3D",true,false):mesh.material_override=paint
	game.mana-=COST;game.cooldowns[ID]=COOLDOWN;game.releases+=1
	set_process(true)
	return true
func route(event:InputEvent)->bool:
	if not active():return false
	if event is InputEventKey:
		var key:Key=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		if key==KEY_ESCAPE and event.pressed and not event.echo:end()
		elif KEYS.has(key):
			if event.pressed:held[key]=true
			else:held.erase(key)
	return true
func _direction()->Vector2:
	var d:=Vector2.ZERO
	for key in held:d+=KEYS[key]
	return d.limit_length()
func _path(from:Vector3,to:Vector3)->bool:
	if (to.x>20.)!=(origin.x>20.) or not address.is_walkable(to) or to.distance_to(origin)>REACH:return false
	# Only explicitly authored ordinary static obstacles are permeable. The
	# physical-only layer 8 perimeter cannot be bypassed even if mistagged.
	# Dynamic creatures are not barriers or observers for a non-entity.
	var excluded:Array[RID]=[actor.get_rid()]
	for i in 16:
		var q:=PhysicsRayQueryParameters3D.create(from+Vector3.UP*(8.*Stage.UNIT),to+Vector3.UP*(8.*Stage.UNIT),1|8)
		q.exclude=excluded
		var hit:=get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():return true
		var obstacle:Variant=hit.collider
		if not obstacle is StaticBody3D or obstacle.collision_layer!=1 or not obstacle.get_meta(&"phantom_permeable",false) is bool or obstacle.get_meta(&"phantom_permeable",false)!=true or obstacle.get_meta(&"native_boundary_band",false)==true:return false
		# Floor/deck meshes are never designated as ordinary pass-through walls.
		if "Floor" in obstacle.name or "Barrier" in obstacle.name or "Boundary" in obstacle.name:return false
		var owner_id:int=obstacle.shape_find_owner(int(hit.shape))
		var ordinary_shape:Shape3D=obstacle.shape_owner_get_shape(owner_id,0) if obstacle.shape_owner_get_shape_count(owner_id)==1 else null
		if not ordinary_shape is BoxShape3D:return false
		excluded.append(obstacle.get_rid())
	return false
func tick(real_dt:float):
	if not active():return
	var w:Node=game.world
	if not is_instance_valid(actor) or actor!=w.player or not actor.is_on_floor() or actor.global_position.distance_to(origin)>BODY_TOLERANCE or w.stage!=address or w.reset_count!=reset_id or game.modal() or game.get_tree().paused or game.portals.player_transit.active() or game.health<=0. or not game.eyes_open():
		end();return
	var now:=Time.get_ticks_usec()
	var elapsed:=maxf(real_dt,float(now-last_real_usec)/1000000.)
	last_real_usec=now
	var available:=minf(elapsed,remaining)
	var d:=_direction();var start:=point
	while available>.000001 and not d.is_zero_approx():
		var step:=minf(available,.05)
		var next:=point+Vector3(d.x,0.,d.y)*SPEED*step
		if not _path(point,next):break
		point=next;available-=step
	remaining=maxf(0.,remaining-elapsed);age+=elapsed
	if remaining<=0.:end();return
	if is_instance_valid(visual):
		visual.global_position=point
		var travel:Vector3=point-start
		if travel.length()>.001:
			visual.rotation.y=lerp_angle(visual.rotation.y,atan2(travel.x,travel.z),1.-exp(-minf(elapsed,.1)*12.))
			visual_phase=fposmod(visual_phase+travel.length()/.60,1.)
		visual.motion_pose(visual_phase,clampf(travel.length()/maxf(.001,elapsed*SPEED),0.,1.),age,0.,0.,0.,minf(elapsed,.05),travel/maxf(elapsed,.001),true)
func _process(_dt:float):
	if active() and game.get_tree().paused:end()
func _notification(what:int):
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT and active():end()
func end():
	if not active() and not is_instance_valid(visual):return
	remaining=0.;last_real_usec=0;point=Vector3.INF;origin=Vector3.INF;held.clear();actor=null;address=null
	if is_instance_valid(visual):visual.hide();visual.queue_free()
	visual=null;set_process(false)
	if is_instance_valid(game) and is_instance_valid(game.world):
		if "camera_runtime" in game and is_instance_valid(game.get("camera_runtime")) and not game.camera_runtime.allows_phantom_focus():return
		game.world.camera_pan=old_camera_pan
		game.world._update_camera(1.)
