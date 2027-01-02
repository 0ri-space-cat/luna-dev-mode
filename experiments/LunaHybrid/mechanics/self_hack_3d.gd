extends Node
## Screen gesture follows Luna's live skinned silhouette; no extra collider.
const HOLD:=3.2
const WINDUP:=.22
var game:Node
var envelopes:Array[Dictionary]=[]
var elapsed:=-1.
var windup:=-1.
var point:=Vector2.INF
var anchor:=Vector3.INF
var sprint:=false
var token:=""
var stage_id:=0
var reset_id:=0
var release_owned:=false
func setup(owner:Node):
	game=owner;process_mode=Node.PROCESS_MODE_ALWAYS
	rebind_native()
func rebind_native():
	cancel();envelopes.clear()
	# Mesh vertices are in skeleton rest space. Group weighted vertices by
	# bind and use posed per-bind bounds, a conservative projection of the
	# skinned silhouette. Only the original built meshes, not held tools.
	var rig:Skeleton3D=game.world.girl.rig
	for child in rig.get_children():
		if not child is MeshInstance3D or child.skin==null or child.mesh==null or child.name=="Wand":continue
		var boxes:Dictionary={}
		for i in child.mesh.get_surface_count():
			var a:Array=child.mesh.surface_get_arrays(i)
			var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var bones:PackedInt32Array=a[Mesh.ARRAY_BONES]
			var weights:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
			if vertices.is_empty() or bones.is_empty():continue
			var stride:=int(bones.size()/vertices.size())
			for j in vertices.size():
				for k in stride:
					var v:=j*stride+k
					if weights[v]<=.0001:continue
					var b:int=bones[v]
					if b<0 or b>=child.skin.get_bind_count():continue
					var box:AABB=boxes.get(b,AABB(vertices[j],Vector3.ZERO))
					boxes[b]=box.expand(vertices[j])
		for bind in boxes:
			var bone:int=child.skin.get_bind_bone(bind)
			if bone<0:bone=rig.find_bone(child.skin.get_bind_name(bind))
			if bone<0:continue
			envelopes.append({"mesh":child,"bone":bone,"bind":child.skin.get_bind_pose(bind),"box":boxes[bind]})
func bounds()->Rect2:
	var girl:Node3D=game.world.girl
	if not girl.is_visible_in_tree():return Rect2()
	var rig:Skeleton3D=girl.rig
	var cam:Camera3D=game.world.camera
	rig.force_update_all_bone_transforms()
	var result:=Rect2()
	var first:=true
	for item in envelopes:
		if not is_instance_valid(item.mesh) or not item.mesh.is_visible_in_tree():continue
		var t:Transform3D=rig.global_transform*rig.get_bone_global_pose(item.bone)*item.bind
		for i in 8:
			var p:Vector3=t*item.box.get_endpoint(i)
			if cam.is_position_behind(p):continue
			var xy:=cam.unproject_position(p)
			if first:result=Rect2(xy,Vector2.ZERO);first=false
			else:result=result.expand(xy)
	return result
func zone(screen:Vector2)->bool:
	var rect:=bounds()
	return screen.is_finite() and rect.has_area() and screen.distance_to(rect.get_center())<=maxf(14.,rect.size.y*.51)
func authority()->bool:
	return game.active_tool=="wand" and game.tool_is_carried("wand") and game.wands.hack_wand_developer()
func controls(carried_wand_only:=false)->bool:
	return (game.wands.hack_wand_developer() if carried_wand_only else authority()) and common_controls()
func common_controls()->bool:
	return not game.world.player_outside and not game.world.window_slide.knockdown.active() and not game.modal() and not game.get_tree().paused and game.eyes_open() and not game.magic_held and not Input.is_key_pressed(KEY_SHIFT) and not game.portals.player_transit.active() and not game.camera_runtime.released_luna and not game.phantom_wand.active() and not game.door_runtime.busy() and not game.world.stage.underlayer_visible and not (is_instance_valid(game.hand_carry) and game.hand_carry.busy()) and not game.pockets.selected() and not game.pockets.busy() and game.inventory.dragging_id.is_empty() and game.hud.hud.dragged_item.is_empty() and game.health>0.
func other_target(screen:Vector2)->bool:
	# A front/lateral physical target must win; don't rely on the player's
	# collision capsule, which excludes tall hat/hair from the visible zone.
	var hit:Dictionary=game.cursor_ray(screen,1|2|4)
	if is_instance_valid(game.direct_hack) and game.registered_hack_tree(game.direct_hack._pointed_body(screen)):return true
	if not hit.is_empty() and (hit.collider is RigidBody3D or hit.collider is CharacterBody3D):return true
	return not game.inventory.pointed_tool(screen).is_empty() or not game.pockets.pointed(screen).is_empty()
func can_hold(screen:Vector2)->bool:
	return controls() and game.get_viewport().get_visible_rect().has_point(screen) and not game.hud.is_pointer_over_ui(screen) and zone(screen) and not other_target(screen)
func start(screen:Vector2,double_click:bool)->bool:
	if not can_hold(screen):return false
	game.cancel_pointer();game.click_goal=Vector3.INF;game.click_run=false
	elapsed=0.;windup=-1.;point=screen;anchor=game.world.player.global_position;sprint=double_click
	token=game.wands.hack_wand_token();stage_id=game.world.stage.get_instance_id();reset_id=game.world.reset_count;release_owned=true
	return true
func cancel():
	elapsed=-1.;windup=-1.;point=Vector2.INF;anchor=Vector3.INF
func _same()->bool:
	return token==game.wands.hack_wand_token() and stage_id==game.world.stage.get_instance_id() and reset_id==game.world.reset_count
func route(e:InputEvent)->bool:
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and release_owned and elapsed<0. and windup<0.:release_owned=false
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and not e.pressed and release_owned:
		release_owned=false
		if elapsed>=0.:
			var walk:bool=not e.canceled and can_hold(e.position) and not bounds().has_point(e.position)
			cancel()
			if walk:
				var p:Vector3=game.floor_point(game.aim_point(e.position))
				if p.is_finite():game.click_goal=p;game.click_run=sprint;game.last_click=p;game.last_click_time=game.physics_clock
		return true
	if elapsed<0. and windup<0.:return false
	if e is InputEventMouseMotion:
		point=e.position
		if elapsed>=0. and (not (e.button_mask&MOUSE_BUTTON_MASK_LEFT) or not can_hold(point)):cancel()
	elif e is InputEventKey and e.pressed and not e.echo:cancel()
	elif e is InputEventMouseButton and e.pressed:cancel();release_owned=false
	return false
func _process(_dt:float):
	# A paused modal can prevent physical ticks entirely. Invalidate the
	# captured gesture while paused rather than resume an old countdown.
	if (elapsed>=0. or windup>=0.) and (game.get_tree().paused or game.modal() or not authority()):cancel()
func tick(dt:float):
	if elapsed<0. and windup<0.:return
	if not controls() or not _same() or game.world.player.global_position.distance_to(anchor)>.12 or Input.get_vector("walk_left","walk_right","walk_forward","walk_back").length_squared()>.01:
		cancel();return
	if elapsed>=0.:
		if not can_hold(point):cancel();return
		elapsed+=dt
		if elapsed<HOLD:return
		elapsed=-1.;windup=0.;return
	if windup>=0.:
		game.show_tool(game.world.player.global_position+game.world.girl.global_basis.z*.55+Vector3.UP*.65*game.world.physical_size)
		windup+=dt
		if windup<WINDUP:return
		cancel();open_now()
func open_now()->bool:
	if not controls():return false
	game.click_goal=Vector3.INF;game.click_run=false
	game.hud.show_hack(game.direct_hack.self_id(),game._luna_spec(),bounds().get_center())
	return true
