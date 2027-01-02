extends Node3D
const RestBody=preload("res://mechanics/item_rest_body_3d.gd")
const StopMotion=preload("res://mechanics/hourglass_stop_motion_3d.gd")
## Physical artifact custody. A lazy, persistent body AND approved model
## belong to each unique artifact; only their attachment/ownership changes.
const Tools=preload("res://tools3d/held_tools.gd")
const DropPuff=preload("res://mechanics/physical_drop_puff_3d.gd")
const Grip=preload("res://tools3d/tool_grip.gd")
const Stage=preload("res://world/hybrid_stage.gd")
const DRAG_SLOP:=12.
const REACH:=1.6
const LEGACY_WAND_MIN_HEIGHT:=.20
const WAND_MIN_HEIGHT:=.34
# The deployed dimensional door and capsule's captured-body contract
# need their own dedicated transfer. They remain carried, never faked.
const DROPPABLE:Array[String]=["wand","remote","compass","gravity-gun","portal-gun","camera","prism","hourglass","time-button","flute","scanner","stamp","laptop","catalog","bestiary","mia-lab","tamagotchi-care","luna-door"]
var world:Node3D
var gameplay:Node
var ui:Node
var records:Dictionary={}
var candidate_id:=""
var candidate_start:=Vector2.INF
var candidate_menu:=""
var dragging_id:=""
var last_rejection:=""
func setup(owner:Node3D,mechanics:Node):
	world=owner;gameplay=mechanics;ui=gameplay.hud;name="PhysicalArtifactCustody"

func physical_id(id:String)->String:
	return gameplay.wands.physical(id) if is_instance_valid(gameplay.wands) else id
func physical_carried(id:String)->bool:
	return (id in Tools.IDS or (id=="wand-copy" and is_instance_valid(gameplay.wands) and gameplay.wands.duplicate_exists)) and (not records.has(id) or records[id].carried)
func carried(id:String)->bool:
	return physical_carried(physical_id(id))

func record(id:String)->Dictionary:
	if records.has(id):return records[id]
	if not id in Tools.IDS and not (id=="wand-copy" and is_instance_valid(gameplay.wands) and gameplay.wands.duplicate_exists):return {}
	var body:=RestBody.new();body.name="Artifact_"+id.replace("-","_")
	body.set_meta("artifact_id",id)
	body.freeze=true;body.collision_layer=0;body.collision_mask=0
	body.contact_monitor=true;body.max_contacts_reported=8;body.continuous_cd=true
	body.linear_damp_mode=RigidBody3D.DAMP_MODE_REPLACE;body.angular_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
	body.linear_damp=.55;body.angular_damp=1.5
	var mat:=PhysicsMaterial.new();mat.friction=.85;mat.bounce=.08
	body.physics_material_override=mat
	add_child(body);body.hide()
	var model:=Tools.make("wand" if id=="wand-copy" else id);body.add_child(model);model.hide()
	model.set_meta("artifact_id",id)
	if is_instance_valid(gameplay.tama_runtime):gameplay.tama_runtime.apply_model(id,model)
	var local_bounds:=Tools.bounds(model)
	var factor:float=Grip.HELD_SCALE.get(id,.72)
	# Lay volumes against the real floor rather than stand them on an
	# arbitrary origin. Box is an invisible physics envelope, not art.
	var legacy_orientation:Basis=(Basis(Vector3.UP,.76)*Basis(Vector3.RIGHT,-PI*.5)).scaled(Vector3.ONE*factor)
	var orientation:Basis=RestBody.artifact_basis(id,factor)
	body.rest_enabled=id!="tamagotchi"
	var placed:=Transform3D(orientation,Vector3.ZERO)*local_bounds
	var shape:=BoxShape3D.new();shape.size=placed.size.max(Vector3.ONE*.045)
	# Long flat wands need the stronger native support envelope verified
	# at both solver rates; the independently verified remote retains its
	# own .20 minimum. Visible art bottoms, original mass and reach stay.
	if id in ["wand","wand-copy"]:shape.size.y=maxf(WAND_MIN_HEIGHT,shape.size.y)
	elif id=="remote":shape.size.y=maxf(.20,shape.size.y)
	var collider:=CollisionShape3D.new();collider.shape=shape;body.add_child(collider)
	var legacy_size:Vector3=(Transform3D(legacy_orientation,Vector3.ZERO)*local_bounds).size.max(Vector3.ONE*.045)
	if id in ["wand","wand-copy"]:legacy_size.y=maxf(LEGACY_WAND_MIN_HEIGHT,legacy_size.y)
	body.mass=clampf(legacy_size.length()*.7,.10,1.3)
	var local_transform:=Transform3D(orientation,-placed.get_center()+Vector3.DOWN*(shape.size.y-placed.size.y)*.5)
	records[id]={"body":body,"model":model,"collider":collider,"floor_transform":local_transform,"carried":true,"pace":1.}
	if id in ["wand","wand-copy"]:records[id].legacy_wand_height=maxf(LEGACY_WAND_MIN_HEIGHT,placed.size.y)
	return records[id]

func equip(id:String,parent:Node3D)->Node3D:
	if not carried(id):return null
	var r:=record(physical_id(id))
	if r.is_empty():return null
	var model:Node3D=r.model
	if model.get_parent()!=parent:model.reparent(parent,false)
	model.transform=Transform3D.IDENTITY;model.hide()
	return model

func park(id:String,model:Node3D):
	if not is_instance_valid(model):return
	id=model.get_meta("artifact_id",id)
	if not records.has(id):return
	var r:Dictionary=records[id]
	if model.get_parent()!=r.body:model.reparent(r.body,false)
	model.transform=r.floor_transform
	model.visible=not r.carried

func sync_field():
	for id in records:
		var r:Dictionary=records[id]
		if r.carried:continue
		var b:RigidBody3D=r.body
		var pace:float=gameplay.world_clock.simulation_scale()
		b.rest_pace=pace
		b.rest_suspended=gameplay.pull_target==b or gameplay.direct_hack.dragging_subject(b)
		if pace<=0.:
			b.reset_rest()
			StopMotion.hold(b,float(r.pace));r.pace=0.;b.gravity_scale=0.;continue
		if float(r.pace)<=0.:
			StopMotion.resume(b,pace);r.pace=pace
		elif not is_equal_approx(pace,float(r.pace)):
			b.linear_velocity*=pace/float(r.pace)
			b.angular_velocity*=pace/float(r.pace)
			r.pace=pace
		b.linear_damp=.55*pace;b.angular_damp=1.5*pace
		var next:float=gameplay.gravity_for("AFFECTS_OBJECTS")*pace*pace
		if not is_equal_approx(b.gravity_scale,next):
			b.gravity_scale=next;b.sleeping=false
		# Current terrain is physically bounded. A real fall through any
		# later hole is not silently converted to a new inventory copy.
		# Keep the identity recoverable at its accepted same-region support.
		if b.global_position.y< -3. and r.has("last_support"):
			b.global_position=r.last_support
			b.linear_velocity=Vector3.ZERO;b.angular_velocity=Vector3.ZERO

func _clear_line(to:Vector3)->bool:
	var from:Vector3=world.player.global_position+Vector3.UP*.43
	var q:=PhysicsRayQueryParameters3D.create(from,to,1|8)
	q.exclude=[world.player.get_rid()]
	return world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _surface(id:String,screen:Vector2)->Vector3:
	if not screen.is_finite() or not get_viewport().get_visible_rect().has_point(screen):return Vector3.INF
	var hud:Control=ui.hud
	if not hud.hit(screen).is_empty() or (ui._compass_allowed() and ui._compass_rect().has_point(screen)):return Vector3.INF
	var start:Vector3=world.camera.project_ray_origin(screen)
	var direction:Vector3=world.camera.project_ray_normal(screen)
	var ray:=PhysicsRayQueryParameters3D.create(start,start+direction*70.,1|4)
	ray.exclude=[world.player.get_rid()]
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or not hit.collider is StaticBody3D or (hit.normal as Vector3).y<.65:return Vector3.INF
	return floor_anchor(physical_id(id),hit.position,REACH)

func floor_anchor(id:String,point:Vector3,reach:float)->Vector3:
	if not point.is_finite() or not world.stage.is_walkable(point) or world.stage.in_water(point) or point.distance_to(world.player.global_position)>reach or not _clear_line(point+Vector3.UP*.08):return Vector3.INF
	var support_ray:=PhysicsRayQueryParameters3D.create(point+Vector3.UP*.20,point-Vector3.UP*.15,1)
	var support:=world.get_world_3d().direct_space_state.intersect_ray(support_ray)
	if support.is_empty() or support.collider.has_meta("temporary_alchemy_support") or (support.normal as Vector3).y<.65 or absf((support.position as Vector3).y-point.y)>.12:return Vector3.INF
	var r:=record(id)
	if r.is_empty():return Vector3.INF
	var half_height:float=r.collider.shape.size.y*.5
	var at:=point+Vector3.UP*(half_height+.075)
	var check:=PhysicsShapeQueryParameters3D.new()
	check.shape=r.collider.shape;check.transform=Transform3D(Basis.IDENTITY,at);check.collision_mask=1|2|4|8
	check.exclude=[r.body.get_rid()]
	if not world.get_world_3d().direct_space_state.intersect_shape(check,1).is_empty():return Vector3.INF
	return at

func drop_at_screen(id:String,screen:Vector2,from_ui:=false)->bool:
	last_rejection=""
	if not id in DROPPABLE or not carried(id) or not gameplay.eyes_open() or gameplay.portals.player_transit.active() or gameplay.modal():
		last_rejection="ownership";return false
	if id=="luna-door":return gameplay.door_runtime.place_from_screen(screen)
	if id=="wand" and is_instance_valid(gameplay.wands) and gameplay.wands.dip(screen):return true
	var at:=_surface(id,screen)
	if not at.is_finite():
		last_rejection="surface";return false
	if from_ui:
		var r:=record(physical_id(id))
		var sweep:=PhysicsShapeQueryParameters3D.new();sweep.shape=r.collider.shape;sweep.transform=Transform3D(Basis.IDENTITY,at);sweep.collision_mask=1|2|4|8;sweep.exclude=[r.body.get_rid()];sweep.motion=Vector3.UP*.16
		var clear:=world.get_world_3d().direct_space_state.cast_motion(sweep)
		if clear.size()!=2 or clear[0]<.997:last_rejection="clearance";return false
	# The original showcase pickup law uses actual reach/elevation, not
	# landing. Never let a self-stopped Luna strand her only clock control
	# at a release lift outside that same physical reach or line.
	if id=="hourglass" and gameplay.world_clock.simulation_scale()<=0. and gameplay.world_clock.luna_scale()<=0.:
		var suspended:=at+Vector3.UP*.16 if from_ui else at
		if suspended.distance_to(world.player.global_position)>REACH or not _clear_line(suspended):
			last_rejection="stopped_reach";return false
	commit_ground(physical_id(id),at,from_ui)
	return true

func commit_ground(id:String,at:Vector3,from_ui:=false):
	var r:=record(id);var body:RigidBody3D=r.body
	# Ownership is committed only after all physical placement tests.
	r.carried=false
	body.reset_rest()
	StopMotion.discard(body)
	if id==physical_id("wand"):gameplay.detach_held_artifact("wand")
	elif id!="wand" and id!="wand-copy":gameplay.detach_held_artifact(id)
	park(id,r.model)
	var spawn:=at
	# UI conversion has a brief actual falling distance. Keep the existing
	# anchor and reject extra lift when the real swept volume hits a ceiling.
	if from_ui:
		var sweep:=PhysicsShapeQueryParameters3D.new();sweep.shape=r.collider.shape;sweep.transform=Transform3D(Basis.IDENTITY,at);sweep.collision_mask=1|2|4|8;sweep.exclude=[body.get_rid()];sweep.motion=Vector3.UP*.16
		var clear:=world.get_world_3d().direct_space_state.cast_motion(sweep)
		if clear.size()==2 and clear[0]>=.997:spawn+=sweep.motion
	body.global_transform=Transform3D(Basis.IDENTITY,spawn)
	r.last_support=at
	body.collision_layer=4;body.collision_mask=1|2|4|8
	body.freeze=false;body.show();body.sleeping=false
	r.model.show();r.pace=gameplay.world_clock.simulation_scale()
	body.linear_velocity=Vector3.ZERO;body.angular_velocity=Vector3.ZERO
	if float(r.pace)<=0.:StopMotion.hold(body,1.)
	sync_field()
	ui.projection.carried=carried("wand")
	ui.hud.queue_redraw()
	if from_ui:DropPuff.new().emit_for(world,body,r.collider.shape.size.length())

func pointed_tool(screen:Vector2)->String:
	if not screen.is_finite() or not get_viewport().get_visible_rect().has_point(screen) or ui.is_pointer_over_ui(screen):return ""
	var hit:Dictionary=gameplay.cursor_ray(screen)
	if hit.is_empty():return ""
	var body:Node=hit.collider
	if not body.has_meta("artifact_id"):return ""
	var id:String=body.get_meta("artifact_id")
	if physical_carried(id) or not records.has(id) or records[id].body!=body:return ""
	return id

func _grounded(r:Dictionary)->bool:
	var body:RigidBody3D=r.body
	if body.get_contact_count()==0 and not StopMotion.owns(body):return false
	var half:Vector3=r.collider.shape.size*.5
	var basis:Basis=body.global_basis
	var extent:=absf(basis.x.y)*half.x+absf(basis.y.y)*half.y+absf(basis.z.y)*half.z
	var ray:=PhysicsRayQueryParameters3D.create(body.global_position,body.global_position-Vector3.UP*(extent+.065),1)
	ray.exclude=[body.get_rid()]
	var contact:=get_world_3d().direct_space_state.intersect_ray(ray)
	return not contact.is_empty() and (contact.normal as Vector3).y>.65

func pick_pointed(screen:Vector2)->bool:
	if not gameplay.eyes_open() or gameplay.modal() or gameplay.portals.player_transit.active():return false
	var id:=pointed_tool(screen)
	if id.is_empty() and is_instance_valid(gameplay.wands):id=gameplay.wands.nearby_body()
	if id.is_empty():return false
	if id=="luna-door":return true # X closes/picks the anchored address threshold.
	if is_instance_valid(gameplay.wands) and gameplay.wands.is_wand_body(id):return gameplay.wands.pickup(id)
	var r:Dictionary=records[id];var body:RigidBody3D=r.body
	# An actual settled body within reach and unobstructed. A point on a
	# far item consumes E in the existing pickup context, not another tool.
	var sim_v:Vector3=StopMotion.linear(body,float(r.pace))
	# F6 _pick_showcase_tool only uses actual physical gap and a clear
	# line. A native clock-held release cannot meet the ordinary landing
	# gate until STOP ends; this authority is never granted to stasis.
	var stopped_reach:bool=gameplay.world_clock.simulation_scale()<=0. and StopMotion.owns(body)
	if body.has_meta("alchemy_rooted") or body.global_position.distance_to(world.player.global_position)>REACH or not _clear_line(body.global_position):return true
	if not stopped_reach and (Vector2(sim_v.x,sim_v.z).length()>.6 or absf(sim_v.y)>1.0 or not _grounded(r)):return true
	take_record(id)
	ui.projection.carried=carried("wand")
	gameplay.select_tool(id)
	ui.hud.queue_redraw()
	return true

func take_record(id:String):
	var r:Dictionary=records[id];var body:RigidBody3D=r.body
	r.carried=true
	body.reset_rest()
	StopMotion.discard(body)
	body.freeze=true;body.collision_layer=0;body.collision_mask=0;body.hide()
	body.linear_velocity=Vector3.ZERO;body.angular_velocity=Vector3.ZERO
	r.model.hide()

var drag_origin:=Vector2.ZERO
var drag_menu:=""
func _return_to_origin():
	if drag_menu=="wheel":ui.hud.wheel_open=true
	elif drag_menu=="catalog":ui.hud.catalog_open=true
	ui.physical_drag.return_flat("tool","TOOL_PREVIEW/"+dragging_id,drag_origin)
func _release_drag(screen:Vector2):
	if is_instance_valid(gameplay.rift_camera) and gameplay.rift_camera.supports(dragging_id) and gameplay.rift_camera.release_dip(screen):
		_return_to_origin();return
	if not drop_at_screen(dragging_id,screen,true):_return_to_origin()

func cancel_drag():
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.rift_camera):gameplay.rift_camera.cancel_dip()
	candidate_id="";candidate_start=Vector2.INF;candidate_menu=""
	dragging_id=""
	if is_instance_valid(ui) and is_instance_valid(ui.physical_drag):ui.physical_drag.finish("tool")
	if not is_instance_valid(ui) or not is_instance_valid(ui.hud):return
	ui.hud.cancel_wheel_press();ui.hud.cancel_catalog_press()
	ui.hud.dragged_item="";ui.hud.drag_world_blend=0.
	ui._owns_click=false;ui.hud.queue_redraw()

func _drag_begin(point:Vector2):
	dragging_id=candidate_id
	var from:=candidate_start;var menu:=candidate_menu
	drag_menu=menu;drag_origin=from
	if menu=="slot":drag_origin=ui.hud.tool_center()
	elif menu=="wheel":
		var hub:Vector2=ui.hud.wheel_center()
		drag_origin=ui.hud.screen(hub)+(ui.hud.wheel_slot(hub,ui.hud.wheel_slot_at(from))-hub)*ui.hud.vitals_scale(get_viewport().get_visible_rect().size)
	elif menu=="catalog":
		var index:int=ui.hud.catalog_tools().find(dragging_id)
		var tile:Rect2=ui.hud.catalog_tile(index)
		var k:float=ui.hud.vitals_scale(get_viewport().get_visible_rect().size)
		drag_origin=get_viewport().get_visible_rect().size*.5+(tile.position+Vector2(tile.size.x*.5,43.)-ui.hud.DESIGN*.5)*k
	candidate_id="";candidate_start=Vector2.INF;candidate_menu=""
	ui.hud.wheel_open=false;ui.hud.catalog_open=false
	ui.hud.cancel_wheel_press();ui.hud.cancel_catalog_press()
	ui._owns_click=false
	gameplay.click_goal=Vector3.INF;gameplay.click_run=false;gameplay.cancel_pointer();gameplay.tool_show=0.
	ui.hud.dragged_item="TOOL_PREVIEW/"+dragging_id;ui.hud.drag_screen=point
	ui.hud.drag_world_blend=0.;ui.hud.queue_redraw()
	var ratio:float=ui.hud.WAND_ICON_TO_RADIUS if dragging_id=="wand" else ui.hud.PRISM_ICON_TO_RADIUS if dragging_id=="prism" else 1.73
	var edge:float=(57. if menu=="catalog" else (51. if menu=="slot" else 43.)*ratio)*ui.hud.vitals_scale(get_viewport().get_visible_rect().size)
	ui.physical_drag.begin_flat("tool",point,from,edge)
	if is_instance_valid(gameplay.rift_camera) and gameplay.rift_camera.supports(dragging_id):gameplay.rift_camera.update_dip(point)

func _drag_allowed()->bool:
	return gameplay.eyes_open() and not ui.editor.visible and not ui.remote.visible and not ui.bestiary.visible and not ui.pause_menu.visible and not ui.hud.map_large and not ui.hud.surveying and not gameplay.portals.player_transit.active()

# The original F6 wheel's press/release ownership is preserved. Moving
# beyond drag slop converts that SAME capture to a physical drop.
func route(event:InputEvent)->bool:
	if not _drag_allowed():
		if not candidate_id.is_empty() or not dragging_id.is_empty():cancel_drag()
		return false
	if not dragging_id.is_empty():
		if event is InputEventKey and event.pressed and not event.echo:
			cancel_drag();return event.keycode==KEY_ESCAPE
		if event is InputEventMouseMotion:
			if not (event.button_mask&MOUSE_BUTTON_MASK_LEFT):cancel_drag()
			else:
				ui.hud.drag_screen=event.position
				ui.physical_drag.retarget("tool",event.position)
				if is_instance_valid(gameplay.rift_camera) and gameplay.rift_camera.supports(dragging_id):gameplay.rift_camera.update_dip(event.position)
			return true
		if event is InputEventMouseButton:
			if event.button_index!=MOUSE_BUTTON_LEFT:return true
			if not event.pressed:
				if not event.canceled:_release_drag(event.position)
				cancel_drag()
			return true
	if not candidate_id.is_empty():
		if event is InputEventKey and event.pressed and not event.echo:
			var menu:=candidate_menu
			cancel_drag()
			if event.keycode==KEY_ESCAPE:
				if menu in ["wheel","slot"]:ui.hud.wheel_open=false
				elif menu=="catalog":ui.hud.catalog_open=false
				return true
			return false
		if event is InputEventMouseMotion:
			if not (event.button_mask&MOUSE_BUTTON_MASK_LEFT):cancel_drag()
			elif event.position.distance_to(candidate_start)>=DRAG_SLOP:_drag_begin(event.position)
			return true
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			if event.canceled:cancel_drag();return true
			if event.position.distance_to(candidate_start)>=DRAG_SLOP:
				_drag_begin(event.position);_release_drag(event.position);cancel_drag()
			else:
				var menu:=candidate_menu
				candidate_id="";candidate_start=Vector2.INF;candidate_menu=""
				if menu in ["wheel","slot"]:ui.hud.mouse_up(event.position)
				else:ui.hud.catalog_button(event.position,false)
				ui._sync_selection();ui._owns_click=false
			return true
	if not (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT):return false
	var id:=""
	if ui.hud.wheel_open:
		id=ui.hud.wheel_tool(ui.hud.wheel_slot_at(event.position))
		if id in DROPPABLE and carried(id):
			candidate_menu="wheel";ui.hud.mouse_down(event.position)
	elif ui.hud.catalog_open:
		var p:Vector2=ui.hud.catalog_ui_point(event.position)
		var entries:Array[String]=ui.hud.catalog_tools()
		for i in entries.size():
			var tile:Rect2=ui.hud.catalog_tile(i)
			if tile.has_point(p) and not ui.hud.catalog_star(tile).has_point(p):
				id=entries[i];break
		if id in DROPPABLE and carried(id):
			candidate_menu="catalog";ui.hud.catalog_button(event.position,true)
	if candidate_menu.is_empty() and not ui.hud.wheel_open and not ui.hud.catalog_open and ui.hud.active_tool()=="wand" and carried("wand") and ui.hud.hit(event.position)=="WAND_SLOT":
		id="wand";candidate_menu="slot";ui.hud.mouse_down(event.position)
	if candidate_menu.is_empty():return false
	candidate_id=id;candidate_start=event.position
	return true

func _notification(what:int):
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT and is_instance_valid(ui):cancel_drag()
