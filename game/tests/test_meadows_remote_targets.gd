extends SceneTree
const Scene=preload("res://scenes/meadows/interface_demo.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const TargetPaint=preload("res://scripts/meadows/meadow_remote_paint.gd")
const Turtle=preload("res://scripts/meadows/turtle_coat_profile.gd")
const Visual=preload("res://scripts/meadows/meadow_fox_visual.gd")
var w:Node
var remote:Node
var proof:=OS.get_environment("REMOTE_TARGETS_CAPTURE")
func _initialize()->void:call_deferred("_test")
func frames(n:int)->void:
	for i in n:await physics_frame
	await process_frame
func point(body:Node,p:Vector2)->void:
	body.position=p
	body.location_id=w._entity_location(p)
	body.motion.reset_on_surface(p,0.0)
	body.velocity=Vector2.ZERO
	body._sync_projection()
func key(code:Key,down:bool)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=down
	w._input(e)
var left_down:=false
func motion(p:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if left_down else 0
	w._input(e)
func mouse(p:Vector2,down:bool)->void:
	left_down=down
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=p
	e.pressed=down
	w._input(e)
func aim(body:Node)->Vector2:
	var art:Sprite2D=w._visual_for_target(body.entity_id)
	return art.get_global_transform_with_canvas()*art.get_rect().get_center()
func capture(name:String)->void:
	if proof.is_empty():return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func open_color(body:Node)->void:
	var p:=aim(body)
	motion(p)
	assert(remote.preview_target(p)==body,"actual selected registry body is targeted")
	key(KEY_E,true)
	key(KEY_E,false)
	assert(remote.mode=="appearance" and remote._target_body==body and remote.ui.visible)
func apply(h:float)->void:
	remote.ui._change_hue(h)
	remote.ui.submit.pressed.emit()
	assert(remote.mode.is_empty())
	remote.fx.advance(remote.fx.paint_time()+.01)
	remote.fx.advance(2.0)
	await frames(3)
func free_aim()->Vector2:
	for radius in [60.0,75.0,90.0,105.0]:
		for i in 32:
			var p:Vector2=w.actor.position+Vector2.from_angle(i*TAU/32)*radius
			var projected:Vector2=w.get_viewport().get_canvas_transform()*p
			if remote._free_aim(projected):return projected
	return Vector2.INF
func _test()->void:
	root.size=Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	w=Scene.instantiate()
	w.qa_turtle_enabled=true
	root.add_child(w)
	current_scene=w
	await frames(8)
	remote=w.remote
	assert(is_instance_valid(w._turtle) and not is_instance_valid(w._turtle_palette_panel), "Live turtle fixture has no debug palette overlay.")
	w.cam.position_smoothing_enabled=false
	point(w.actor,Vector2(650,506))
	point(w._fox,Vector2(555,440))
	point(w._turtle,Vector2(735,448))
	for b in [w._fox,w._turtle]:
		b.set_parameter("behavior_mode","IDLE")
		b.set_parameter("ai_enabled",false)
	await frames(8)
	assert(w.hud.activate_tool("remote"))
	# A real pocket item is placed with the normal drag gesture.
	var sp:=free_aim()
	assert(sp.is_finite(),"find real dry placement for dropped donut")
	var at:Vector2=remote._location(sp)
	assert(w._can_drop_at(w.actor,at,0.0))
	w.hud.bag_open=true
	var slot:int=w.hud.items.find("DONUT")
	var pocket:Vector2=w.hud.screen(w.hud.slot_rect(slot).get_center())
	mouse(pocket,true)
	motion(sp)
	mouse(sp,false)
	var donut:Node=w.entities.get_entity("DONUT")
	for i in 170:
		await physics_frame
		if donut.motion.grounded:break
	assert(not donut.stowed and donut.motion.grounded and remote._seen_props.has("DONUT"))
	w.hud.bag_open=false
	var art:Sprite2D=w._visual_for_target("DONUT")
	var original:Texture2D=art.texture
	var before:float=donut.get_parameter("size")
	open_color(donut)
	assert(remote.ui._paint_kind=="pigment" and remote.ui._sample.shader==TargetPaint.SPRITE)
	remote.ui._change_hue(.6)
	assert(remote.ui._sample.get_shader_parameter("remote_pigment_enabled"))
	await capture("01-donut-wheel")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	await frames(3)
	assert(not remote.painted_hues.has(donut.entity_id) and not art.material.get_shader_parameter("remote_pigment_enabled"),"cancel preserves authentic object")
	open_color(donut)
	await apply(.6)
	assert(remote.painted_hues[donut.entity_id]==.6 and art.texture==original and art.material.get_shader_parameter("remote_pigment_enabled") and float(donut.get_parameter("size"))==before)
	await capture("02-painted-donut")
	point(w.actor,Vector2(680,491))
	await frames(4)
	open_color(w._turtle)
	assert(remote.ui._paint_kind=="turtle" and remote.ui._sample.get_shader_parameter("coat_mask_has_trim"))
	remote.ui._change_hue(.8)
	await capture("03-turtle-wheel")
	await apply(.8)
	var shell:Sprite2D=w._turtle_cel
	assert(remote.painted_hues[w._turtle.entity_id]==.8)
	for i in 9:assert(shell.material.get_shader_parameter(Visual.COAT_SLOTS[i]).is_equal_approx(Turtle.swatches_at(.8)[i]),"all actual turtle channels are authored, including trim")
	# Actual second fox, independent palette and no original-only lookup.
	var copied:Node=w.spawn_entity({"id":"QA_REMOTE_SECOND_FOX","category":"fox","label":"Лисичка","material":"FABRIC"},Vector2(665,563),0.0)
	assert(is_instance_valid(copied))
	copied.reparent(w.layer,true)
	copied.set_parameter("behavior_mode","IDLE")
	copied.set_parameter("ai_enabled",false)
	copied.set_meta(&"meadow_ground_contact",w._soft_contact(copied,Vector2(50,14)))
	copied._marker.hide()
	copied.self_modulate.a=0.0
	var second:Sprite2D=w._add_fauna_visual(copied,"fox")
	await frames(4)
	open_color(copied)
	await apply(.3)
	assert(remote.painted_hues[copied.entity_id]==.3 and second.coat_palette!=&"original" and w._fox_cel.coat_palette==&"original")
	# The true invisible resident cannot be aimed at until its established sight.
	var emot:Node=w.entities.get_entity(w.utility_artifacts.antimemetic.EMOT)
	var emot_at:=free_aim()
	assert(emot_at.is_finite(),"find actual reachable dry Emot position")
	point(emot,remote._location(emot_at))
	emot.set_parameter("ai_enabled",false)
	w.actor.set_parameter("see_invisible",false)
	await frames(4)
	assert(remote.preview_target(aim(emot))!=emot)
	w.actor.set_parameter("see_invisible",true)
	await frames(4)
	assert(remote.preview_target(aim(emot))==emot)
	open_color(emot)
	var emot_art:Sprite2D=w._visual_for_target(emot.entity_id)
	var shader:Shader=emot_art.material.shader
	assert(remote.ui._sample.shader==shader,"Emot preview uses the same iridescence and pigment shader")
	remote.ui._change_hue(.7)
	await capture("03b-emot-wheel")
	await apply(.7)
	assert(emot_art.material.shader==shader and emot_art.material.get_shader_parameter("remote_pigment_enabled") and remote.painted_hues[emot.entity_id]==.7)
	# A real body is available near the aim: a held Q can never become printer.
	var near:=Vector2.INF
	for b in [donut,copied,w._turtle,emot]:
		var cell:Sprite2D=w._visual_for_target(b.entity_id)
		if not remote._available(b,cell):continue
		var bounds:Rect2=cell.get_global_transform_with_canvas()*cell.get_rect()
		for edge in [4.0,10.0,16.0,20.0]:
			for candidate in [Vector2(bounds.end.x+edge,bounds.get_center().y),Vector2(bounds.position.x-edge,bounds.get_center().y),Vector2(bounds.get_center().x,bounds.end.y+edge),Vector2(bounds.get_center().x,bounds.position.y-edge)]:
				var at_world:Vector2=remote._location(candidate)
				if remote._target_at(candidate)==null and is_instance_valid(remote._target_at(candidate,remote.FREE_AIM_SLOP)) and w._can_drop_at(w.actor,at_world,0.0) and not w._spawn_is_occupied(at_world,0.0):near=candidate;break
			if near.is_finite():break
		if near.is_finite():break
	assert(near.is_finite() and not remote._free_aim(near),"a nearby available creature or object blocks otherwise legal empty printing without an exact click")
	motion(near)
	key(KEY_ENTER,true)
	key(KEY_ENTER,false)
	assert(remote.mode=="spawner")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	assert(remote.mode.is_empty())
	var p:=aim(copied)
	motion(p)
	key(KEY_ENTER,true)
	key(KEY_ENTER,false)
	assert(remote.mode=="spawner")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	assert(remote.mode.is_empty())
	# One shared renderer for Luna, including material swaps across poses.
	point(w.actor,Vector2(780,480))
	point(w._turtle,Vector2(915,430))
	point(emot,Vector2(930,520))
	point(copied,Vector2(620,560))
	await frames(8)
	var free:=free_aim()
	assert(free.is_finite(),"find actual unobstructed reachable empty space")
	var unpainted:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	motion(free)
	key(KEY_Q,true)
	key(KEY_Q,false)
	assert(remote.mode.is_empty() and is_instance_valid(remote.fx))
	remote.fx.advance(remote.fx.paint_time()+.01)
	assert(remote.painted_hues.has(w.actor.entity_id))
	assert(w.moon._sprite.material.get_shader_parameter("remote_pigment_enabled"))
	remote.fx.advance(2.0)
	await frames(3)
	open_color(w.actor)
	await apply(.35)
	assert(remote.painted_hues[w.actor.entity_id]==.35)
	for mat in [w.moon.palette.pose_material,w.moon._fall_palette,w.moon._native_pose]:
		assert(mat.get_shader_parameter("remote_pigment_enabled"))
		assert(is_equal_approx(mat.get_shader_parameter("remote_pigment_hue"),TargetPaint.wheel_hue(.35)))
	assert(not w._hack_tv and w._wand_glitch.art==null)
	motion(free)
	key(KEY_ENTER,true)
	key(KEY_ENTER,false)
	assert(remote.mode=="spawner" and remote.unlocked_props().size()==1 and remote.unlocked_props()[0].id=="DONUT")
	await capture("04-hidden-printer")
	key(KEY_ESCAPE,true)
	key(KEY_ESCAPE,false)
	assert(remote.mode.is_empty() and remote.created==0)
	# All painted identities and actual shader/palette state survive a save.
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	var fresh:Node=Scene.instantiate()
	fresh.qa_turtle_enabled=true
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(data),"save/restore retains separate paint cache")
	assert(fresh.remote.paint_snapshot()==data.remote.painted)
	assert(fresh.moon._sprite.material.get_shader_parameter("remote_pigment_enabled"))
	assert(fresh.restore_meadow_profile(unpainted),"restore previous world state without Luna dye")
	assert(not fresh.moon._sprite.material.get_shader_parameter("remote_pigment_enabled"))
	assert(fresh.restore_meadow_profile(data))
	assert(fresh.moon._sprite.material.get_shader_parameter("remote_pigment_enabled"))
	assert(fresh.remote.apply_color(fresh.actor,-1.0))
	assert(not fresh.moon._sprite.material.get_shader_parameter("remote_pigment_enabled"))
	assert(not fresh.remote.painted_hues.has(fresh.actor.entity_id))
	assert(fresh._visual_for_target("DONUT").material.get_shader_parameter("remote_pigment_enabled"))
	assert(fresh._visual_for_target(emot.entity_id).material.shader==shader)
	assert(fresh._visual_for_target(copied.entity_id).coat_palette!=&"original")
	fresh.free()
	print("MEADOWS REMOTE TARGETS OK: actual object, independent fox, authored turtle, visible Emot, Enter independent of aim, self Q and exact color, reset and profile")
	quit()
