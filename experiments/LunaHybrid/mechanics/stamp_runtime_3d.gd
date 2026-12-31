extends Node3D
## The physical Stamp reserves one original bank instance, then grants only
## temporary compatible projections. The recipient's ABILITY_SET is never
## edited by a mark, and the original template remains locked until expiry.
const Picker=preload("res://ui/meadows_slice/meadow_stamp_picker.gd")
const Properties=preload("res://ui/meadows_slice/meadow_scanner_properties.gd")
const DURATION:=90.
const HOLD:=3.2
const SLOP:=16.
const HERO:="LUNA"
var game:Node
var bank:RefCounted
var panel:Control
var marks:Dictionary={}
var owns_pause:=false
var former_hud:=true
var stage_id:=0
var hold_elapsed:=-1.
var hold_point:=Vector2.INF
var hold_token:=""
var hold_source:=0
var hold_reset:=0
var outline:ShaderMaterial
var hud_plate:StyleBoxFlat
func setup(owner:Node,service:RefCounted):
	game=owner;bank=service;process_mode=Node.PROCESS_MODE_ALWAYS
	outline=ShaderMaterial.new();outline.shader=preload("res://mechanics/stamp_hologram_3d.gdshader")
	hud_plate=StyleBoxFlat.new();hud_plate.bg_color=Color("#53376d");hud_plate.border_color=Color("#b8e4ef");hud_plate.set_border_width_all(1);hud_plate.set_corner_radius_all(12)
	panel=Picker.new();panel.name="StampPicker";panel.preview_art=game.hud.tool_preview_texture("stamp");game.hud.add_child(panel);game.hud.stamp_panel=panel
	panel.template_requested.connect(_load_template);panel.return_requested.connect(_unload_template);panel.dismissed.connect(close)
	game.hud.utility_artifacts.reality_stamp=self
func current()->Dictionary:
	var slot:Dictionary=bank.stamp_slot()
	if slot.is_empty():return {}
	var token:String=slot.keys()[0];var row:Dictionary=slot[token].duplicate(true);row.id=token;return row
func rows()->Array[Dictionary]:
	var result:Array[Dictionary]=[];var data:Dictionary=bank.stock()
	for token:String in data:
		var row:Dictionary=data[token].duplicate(true);row.id=token;row.available=bank.can_reserve_stamp(token);result.append(row)
	return result
func _custody()->bool:
	return game.active_tool=="stamp" and game.tool_is_carried("stamp") and game.eyes_open() and not game.portals.player_transit.active() and not game.phantom_wand.active() and not game.camera_runtime.released_luna and not game.door_runtime.busy()
func _controls()->bool:
	return _custody() and not game.modal() and not game.get_tree().paused and game.inventory.dragging_id.is_empty() and game.hud.hud.dragged_item.is_empty() and game.health>0.
func open()->bool:
	if not _controls():return false
	game.cancel_pointer();game.click_goal=Vector3.INF;game.click_run=false
	former_hud=game.hud.hud.visible;stage_id=game.world.stage.get_instance_id();_present()
	game.hud.hud.hide();owns_pause=true;game.get_tree().paused=true
	return true
func _present():panel.present(rows(),current(),marks.is_empty() and not current().is_empty())
func can_transfer()->bool:
	return owns_pause and panel.visible and game.get_tree().paused and _custody() and stage_id==game.world.stage.get_instance_id()
func _load_template(token:String):
	if can_transfer():bank.stamp_transfer(token,true);_present()
func _unload_template():
	if can_transfer() and marks.is_empty() and not current().is_empty():bank.stamp_transfer(current().id,false);_present()
func close():
	if is_instance_valid(panel):panel.hide()
	if owns_pause:
		game.hud.hud.visible=former_hud;owns_pause=false;game.get_tree().paused=false
func _input(e:InputEvent):
	if owns_pause and e is InputEventKey and e.pressed and not e.echo and e.keycode==KEY_ESCAPE:close();get_viewport().set_input_as_handled()
	if e is InputEventMouseButton and not e.pressed and e.button_index==MOUSE_BUTTON_LEFT and hold_source==1:cancel_hold()
	if e is InputEventKey and not e.pressed and e.physical_keycode==KEY_E and hold_source==2:cancel_hold()
func _process(_dt:float):
	if hold_elapsed>=0. and not _controls():cancel_hold()
	if owns_pause and (not _custody() or stage_id!=game.world.stage.get_instance_id()):close()
func _notification(what:int):
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:cancel_hold()
func self_target(screen:Vector2)->bool:
	if not screen.is_finite() or not get_viewport().get_visible_rect().has_point(screen) or game.hud.is_pointer_over_ui(screen):return false
	var w:Node=game.world
	var pos:Vector3=w.player.global_position;var size:float=w.physical_size
	var feet:Vector2=w.camera.unproject_position(pos)
	var top:Vector2=w.camera.unproject_position(pos+Vector3.UP*1.35*size)
	var spread:float=absf(w.camera.unproject_position(pos+Vector3.RIGHT*.3*size).x-feet.x)
	if not Rect2(Vector2(feet.x-spread,top.y-5.),Vector2(spread*2.,maxf(1.,feet.y-top.y+10.))).has_point(screen):return false
	var from:Vector3=w.camera.project_ray_origin(screen);var direction:Vector3=w.camera.project_ray_normal(screen)
	var q:=PhysicsRayQueryParameters3D.create(from,from+direction*70.,1|2|4)
	var hit:=get_world_3d().direct_space_state.intersect_ray(q)
	# Actual front living body wins the overlapping silhouette, even if it
	# already has a mark or would otherwise reject this ability.
	if not hit.is_empty() and hit.collider!=w.player and hit.collider is RigidBody3D:return false
	return true
func _self_eligible(screen:Vector2)->bool:
	var row:=current()
	return _controls() and not row.is_empty() and bool(row.enabled) and not bool(row.protected) and bank.supports(row.ability_id) and not marks.has(HERO) and self_target(screen)
func start_hold(screen:Vector2,source:int)->bool:
	cancel_hold()
	if not _self_eligible(screen):return false
	game.cancel_pointer();game.click_goal=Vector3.INF;game.click_run=false
	hold_elapsed=0.;hold_point=screen;hold_token=current().id;hold_source=source;hold_reset=game.world.reset_count
	return true
func cancel_hold():hold_elapsed=-1.;hold_point=Vector2.INF;hold_token="";hold_source=0
func pointed_use(screen:Vector2,source:int)->bool:
	if not _custody():return false
	# The self intent consumes an ordinary click even without a loaded
	# template; never start the gate or a creature stamp behind Luna.
	if self_target(screen):start_hold(screen,source);return true
	var body:RigidBody3D=game.target_fox(screen)
	if is_instance_valid(body):apply(body);return true
	return false
func route_key(e:InputEvent)->bool:
	if not e is InputEventKey or not e.pressed or e.echo or not _custody() or game.modal():return false
	if e.physical_keycode==KEY_ENTER:return open()
	if e.physical_keycode==KEY_E:return pointed_use(game.mouse_pos,2)
	return false
func temp_active(identity:String,ability:String)->bool:
	var mark:Dictionary=marks.get(identity,{})
	return not mark.is_empty() and mark.ability==ability and float(mark.remaining)>0.
func apply(body:Node)->bool:
	var row:=current()
	if not _controls() or row.is_empty() or not bool(row.enabled) or bool(row.protected) or not bank.compatible(body,row.ability_id) or not game._near(body) or not body.is_visible_in_tree() or body.hp<=0:return false
	if (body.global_position.x>20.)!=(game.world.player.global_position.x>20.) or marks.has(body.entity_id) or bank.has_permanent(body,row.ability_id):return false
	game.cancel_pointer();game.click_goal=Vector3.INF;game.click_run=false;game.show_tool(body.global_position+Vector3.UP*.35*body.size_current)
	return _mark(body,body.entity_id,row)
func _mark(body:Node,id:String,row:Dictionary)->bool:
	if marks.has(id) or row.get("id","")!=current().get("id","") or not bank.supports(row.ability_id):return false
	marks[id]={"body":weakref(body),"remaining":DURATION,"token":row.id,"ability":row.ability_id,"overlay":{},"icon":null}
	_present_mark(id);return true
func _clear_overlay(mark:Dictionary):
	for entry in mark.overlay.values():
		var mesh:MeshInstance3D=entry[0].get_ref()
		if is_instance_valid(mesh) and mesh.material_overlay==outline:mesh.material_overlay=entry[1]
	mark.overlay.clear()
func _remove(id:String):
	var mark:Dictionary=marks.get(id,{})
	if mark.is_empty():return
	_clear_overlay(mark)
	if is_instance_valid(mark.icon):mark.icon.queue_free()
	marks.erase(id);bank.phases.erase(id)
func _present_mark(id:String):
	var mark:Dictionary=marks[id];var body:Node=mark.body.get_ref()
	if not is_instance_valid(body):return
	var hero:bool=id==HERO
	var visible_now:bool=game.eyes_open() and body.is_visible_in_tree() and (body.global_position.x>20.)==(game.world.player.global_position.x>20.) and (hero or not body.stored and not body.portal_pending())
	if not visible_now:
		_clear_overlay(mark)
		if is_instance_valid(mark.icon):mark.icon.hide()
		return
	var model:Node3D=game.world.girl if hero else body.model
	for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if mesh.is_queued_for_deletion() or mark.overlay.has(mesh.get_instance_id()):continue
		mark.overlay[mesh.get_instance_id()]=[weakref(mesh),mesh.material_overlay];mesh.material_overlay=outline
	if not is_instance_valid(mark.icon):
		var icon:=Sprite3D.new();icon.name="TemporaryRegeneration";icon.texture=Properties.icon(mark.ability);icon.billboard=BaseMaterial3D.BILLBOARD_ENABLED;icon.pixel_size=.0018;icon.shaded=false;icon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(icon);mark.icon=icon
	var size:float=game.world.physical_size if hero else body.size_current
	var cam:Camera3D=game.world.camera
	var viewport_size:Vector2=get_viewport().get_visible_rect().size
	var world_per_pixel:float=cam.size/maxf(1.,viewport_size.y)
	var scale_px:float=game.hud.hud.vitals_scale(viewport_size)
	var half_icon:float=mark.icon.texture.get_height()*mark.icon.pixel_size*.5
	var vertical:float=maxf(.1,absf(cam.global_basis.y.dot(Vector3.UP)))
	if hero:
		# The hat extends above the collision capsule. Anchor to the actual
		# model's projected bounds (not a fixed body-size approximation),
		# including a small reserve for its secondary-motion sway.
		var anchor:Vector3=body.global_position+Vector3.UP*(1.5*size+.12)
		var top:float=cam.unproject_position(anchor).y
		for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
			if not mesh.is_visible_in_tree() or mesh.mesh==null:continue
			var bounds:AABB=mesh.get_aabb()
			for corner in 8:
				top=minf(top,cam.unproject_position(mesh.global_transform*bounds.get_endpoint(corner)).y)
		var target_y:float=top-half_icon/world_per_pixel-8.*scale_px
		var rise:float=maxf(0.,cam.unproject_position(anchor).y-target_y)*world_per_pixel/vertical
		mark.icon.global_position=anchor+Vector3.UP*rise
	else:
		# Use the same physical pin as HybridHUD's creature health label.
		# Reserve its upper text row, icon half-height and a small visual gap
		# at any camera zoom/viewport, whether injured or currently full.
		var pin:Vector3=body.collider.global_position+Vector3.UP*(body.collider.shape.height*.5+.10)
		var clearance:float=(28.*scale_px*world_per_pixel+half_icon)/vertical
		mark.icon.global_position=pin+Vector3.UP*clearance
	mark.icon.show()
func tick(real_dt:float,sim_dt:float):
	if hold_elapsed>=0.:
		if not _self_eligible(game.mouse_pos) or game.mouse_pos.distance_to(hold_point)>SLOP or current().get("id","")!=hold_token or game.world.reset_count!=hold_reset:cancel_hold()
		else:
			hold_elapsed+=real_dt
			if hold_elapsed>=HOLD:
				cancel_hold();_mark(game.world.player,HERO,current())
	var row:=current()
	for id:String in marks.keys():
		var mark:Dictionary=marks[id];var body:Node=mark.body.get_ref();var alive:bool=is_instance_valid(body) and (game.health>0. if id==HERO else body.hp>0 and bool(body.get_parameter("alive")) and game.foxes.get(id)==body)
		mark.remaining=maxf(0.,float(mark.remaining)-sim_dt)
		if not alive or mark.remaining<=0. or row.get("id","")!=mark.token or not row.get("enabled",false) or row.get("protected",true) or row.get("ability_id","")!=mark.ability:
			_remove(id)
		else:_present_mark(id)
func draw_self_status(hud:Control):
	if not marks.has(HERO):return
	var mark:Dictionary=marks[HERO];var seconds:=ceili(mark.remaining);var caption:="%d:%02d"%[seconds/60,seconds%60]
	hud.draw_style_box(hud_plate,Rect2(126,107,86,32));hud.draw_texture_rect(Properties.icon(mark.ability),Rect2(130,110,26,26),false,Color("#d9faff"));hud.draw_string(ThemeDB.fallback_font,Vector2(161,129),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#fff5e0") if seconds>5 else Color("#ffcf9f"))
