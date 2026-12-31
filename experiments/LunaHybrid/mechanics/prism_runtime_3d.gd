extends Node
## Imported F6 Prism optics, with canonical inscriptions bound to actual
## rendered/physical support in the 3D stage. No generic hidden-layer access.
const Stage=preload("res://world/hybrid_stage.gd")
const LensMotion=preload("res://scripts/meadows/prism_pane_motion.gd")
const Record=preload("res://mechanics/prism_record_3d.gd")
const Glass=preload("res://assets/meadows_slice/fx/prism_glass.gdshader")
const PaneArt=preload("res://assets/meadows_slice/fx/prism_lens_generated.webp")
const PaneWindow=preload("res://assets/meadows_slice/fx/prism_lens_window.svg")
# Exact F6 interface_demo.tscn coordinates/parameters. No new story text.
# WaterfallFace is rejected by the current 3D rock-face mask; EastLedge maps.
const MEADOW_MARKS=[["WaterfallFace","BODY_SIZE",Vector2(730,92),.88],["EastLedge","IS_ALIVE",Vector2(1078,131),.90]]
var game:Node
var meadow:Node3D
var glass:ColorRect
var layer:CanvasLayer
var pane:=LensMotion.new()
var strength:=0.
var zoom:=1.
var target_zoom:=1.
var hit_image:Image
var records:Dictionary={}
var resolved:=false
func setup(owner:Node):
	game=owner;meadow=game.world.stage;process_mode=Node.PROCESS_MODE_ALWAYS
	layer=CanvasLayer.new();layer.layer=3;add_child(layer)
	glass=ColorRect.new();glass.mouse_filter=Control.MOUSE_FILTER_IGNORE;glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);layer.add_child(glass)
	var mat:=ShaderMaterial.new();mat.shader=Glass;mat.set_shader_parameter("pane_art",PaneArt);mat.set_shader_parameter("pane_window",PaneWindow);mat.set_shader_parameter("lens_strength",0.);glass.material=mat;glass.hide()
	hit_image=PaneArt.get_image()
	if hit_image.is_compressed():hit_image.decompress()
func held()->bool:
	return is_instance_valid(game) and game.active_tool=="prism" and game.tool_is_carried("prism") and game.eyes_open() and not game.modal() and not game.get_tree().paused and not game.portals.player_transit.active() and not game.door_runtime.busy() and not game.camera_runtime.released_luna and game.hud.hud.dragged_item.is_empty() and not game.hud._selected_pocket() and not game.hud.hud.surveying
func _resolve():
	if resolved:return
	resolved=true
	var space:PhysicsDirectSpaceState3D=meadow.get_world_3d().direct_space_state
	for mark:Array in MEADOW_MARKS:
		var front:=Stage.billboard_point(mark[2],Stage.DISTANCE)
		var rear:=Stage.billboard_point(mark[2],-19.)
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(front,rear,8))
		if hit.is_empty() or hit.collider!=meadow.get_node_or_null("NaturalEdgeBarriers") or not meadow.portal_wall_visible(hit.position):continue
		var point:Vector3=hit.position;var normal:Vector3=hit.normal
		if absf(normal.y)>.2:continue
		if not meadow.is_walkable(point+normal*.13):normal=-normal
		if not meadow.is_walkable(point+normal*.13):continue
		var r:=Record.new();r.name=mark[0];layer.add_child(r)
		r.setup(mark[1],point,point+normal*.055,hit.collider,mark[3]);records[mark[0]]=r
func _line_clear(r:Node2D)->bool:
	if not is_instance_valid(r.surface) or r.surface.is_queued_for_deletion() or r.surface.get_parent()!=meadow:return false
	if game.world.stage!=meadow or meadow.underlayer_visible or not meadow.portal_wall_visible(r.point):return false
	var world:Node3D=game.world
	var origin:Vector3=world.player.global_position+Vector3.UP*.43*world.physical_size
	var query:=PhysicsRayQueryParameters3D.create(origin,r.sight,1|8);query.exclude=[world.player.get_rid()]
	var space:PhysicsDirectSpaceState3D=world.get_world_3d().direct_space_state
	if not space.intersect_ray(query).is_empty():return false
	# Both the viewer's optical path and Luna's sight path must be clear.
	var screen:Vector2=world.camera.unproject_position(r.point)
	var cam_start:Vector3=world.camera.project_ray_origin(screen)
	var optical:=PhysicsRayQueryParameters3D.create(cam_start,r.point,1|8)
	optical.exclude=[world.player.get_rid()]
	var hit:=space.intersect_ray(optical)
	return hit.is_empty() or (hit.collider==r.surface and (hit.position as Vector3).distance_to(r.point)<.08)
func _process(dt:float):
	# A paused/modal/closed-eye state must hide the optical layer immediately.
	var active:=held()
	glass.visible=active
	if not active:
		strength=0.;pane.reset()
		for r in records.values():r.hide();r.age=0.
		return
	pane.advance(dt);strength=move_toward(strength,1.,dt/.19);zoom=move_toward(zoom,target_zoom,dt*7.)
	glass.material.set_shader_parameter("lens_strength",smoothstep(0.,1.,strength))
	glass.material.set_shader_parameter("lens_zoom",zoom);glass.material.set_shader_parameter("lens_center",pane.center);glass.material.set_shader_parameter("lens_tilt",pane.tilt)
	var viewport:Vector2=game.world.get_viewport().get_visible_rect().size
	var camera:Camera3D=game.world.camera
	for r in records.values():
		var screen:Vector2=camera.unproject_position(r.point)
		var shown:bool=game.world.stage==meadow and not camera.is_position_behind(r.point) and Rect2(Vector2.ZERO,viewport).grow(10.).has_point(screen) and _line_clear(r)
		r.present(shown,dt,screen,zoom,pane.center,pane.tilt,Stage.HEIGHT/camera.size*viewport.y/720.)
func tick():
	# Physics-space queries only after the actual stage is live.
	_resolve()
func route(event:InputEvent)->bool:
	if not held():
		pane.release();return false
	if event is InputEventMouseMotion and pane.dragging:
		if event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			pane.track(event.position/game.world.get_viewport().get_visible_rect().size)
		else:pane.release()
		return true
	if not event is InputEventMouseButton:return false
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN] and event.pressed and not game.hud.is_pointer_over_ui(event.position):
		target_zoom=clampf(target_zoom*pow(1.22,clampf(event.factor,-12.,12.)*(1. if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1.)),1.,6.6)
		return true
	if event.button_index!=MOUSE_BUTTON_LEFT:return false
	if pane.dragging:
		if not event.pressed:pane.release()
		return true
	if not event.pressed or not glass.visible or game.hud.is_pointer_over_ui(event.position):return false
	var size:Vector2=game.world.get_viewport().get_visible_rect().size
	var art:=Vector2(hit_image.get_size())
	var uv:=pane.pane_uv(event.position,size,art.aspect(),zoom)
	if not Rect2(Vector2.ZERO,Vector2.ONE).has_point(uv) or hit_image.get_pixelv(Vector2i(uv*art)).a<.45:return false
	pane.grab(event.position/size);game.click_goal=Vector3.INF;game.cancel_pointer()
	return true
