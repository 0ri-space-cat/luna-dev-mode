extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Third:="QA_SPATIAL_TEMPLATE"
const Fixture:="res://tests/fixtures/meadow_loaf_catalog.json"
var host:Node
var w:Node
var hz:=30
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(a:Body,p:Vector2,h:=0.):
	a.position=p
	a.location_id=Third
	a.motion.reset_on_surface(p,h)
	a.velocity=Vector2.ZERO
	a._impulse_velocity=Vector2.ZERO
	a.direction=Vector2.ZERO
	a.refresh_squeeze()
	a._sync_projection()
	if a==w.actor:w.reset_player_travel_trace()
func edit_size(fox:Body,raw:float):
	# Same numeric giant dial and painted body selection as ordinary F6.
	var point:Vector2=w.get_viewport().get_canvas_transform()*fox.global_position
	assert(w._open_ordinary_item(point) and w._target==fox.entity_id,str(point," ",w._target))
	w.editor.show_tab("Физика")
	var field:=w.editor.controls["size"].get_parent().get_node("ValueInput") as LineEdit
	field.text=str(int(raw))
	field.text_changed.emit(field.text)
	w.editor.submitted.emit(fox.entity_id,w.editor.pending.duplicate())
	assert(not w.editor.visible,str(w.editor.validation_error))
func _test():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://loaf_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(9)
	w=host.world
	var a:Body=w.actor
	var fox:Body=w._fox
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	assert(Travel.move_to_address(w,fox,Third,"entry"))
	place(fox,Vector2(5330,520))
	assert(Travel.move_to_address(w,a,Third,"entry"))
	place(a,Vector2(5230,520))
	w.cam.position_smoothing_enabled=false
	await frames(6)
	assert(not fox._can_resize(2.) and fox.can_set_size(2.) and not fox.can_set_size(7.5))
	# Intentional giant edit gets the greatest actual fitting compressed size.
	edit_size(fox,1000000.)
	await frames(hz*3)
	print("loaf body ",fox.body_size," height ",fox.body_height()," pose ",w._fox_cel.pose," scale ",w._fox_cel.scale)
	assert(fox.body_size>=2.5 and fox.body_size<4. and fox.is_squeezed() and fox.squeeze_jammed() and is_equal_approx(fox.body_height(),48.))
	var size:float=fox.body_size
	assert(not fox.can_set_size(size+.1))
	assert(w._fox_cel.pose=="loaf" and w._fox_cel.texture==w._fox_cel.LOAF_ART and w._fox_cel.texture.get_width()>1000)
	assert(w._fox_cel.material.get_shader_parameter("coat_mask")==w._fox_cel.LOAF_MASK)
	assert(w._fox_cel.set_coat_palette(&"glacier"))
	var start:Vector2=fox.position
	var physical_radius:=fox.foot_radius()
	assert(fox.set_parameter("control_source","PLAYER"))
	w.set_test_input(Vector2.RIGHT)
	fox.jump()
	fox._impulse_velocity=Vector2(900,180)
	await frames(hz)
	w.set_test_input(Vector2.ZERO)
	assert(fox.position.distance_to(start)<.1 and fox.motion.grounded and fox.motion.elevation==0.)
	assert(is_equal_approx(fox.foot_radius(),physical_radius))
	# Shared persistence, history and explicit malformed state rejection.
	assert(w.save_meadow_profile())
	var snapshot:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w,false),"",true,true))
	var row:Dictionary=snapshot.world.entities.filter(func(r):return r.id==fox.entity_id)[0]
	assert(is_equal_approx(float(row.squeeze_height),48.))
	var chosen:Dictionary=w.world_history.selection(.1)
	assert(not chosen.is_empty() and chosen.state.world.entities.any(func(r):return r.id==fox.entity_id and r.has("squeeze_height")))
	var bad:Dictionary=snapshot.duplicate(true)
	for r in bad.world.entities:
		if r.id==fox.entity_id:r.squeeze_height=41.
	assert(not w.restore_meadow_profile(bad))
	assert(w.restore_meadow_profile(snapshot))
	a=w.actor
	fox=w._fox
	await frames(5)
	assert(fox.is_squeezed() and fox.squeeze_jammed() and w._fox_cel.pose=="loaf" and is_equal_approx(fox.body_size,size))
	assert(w._fox_cel.coat_palette==&"glacier")
	# The capsule is an alternate physical escape: it holds the same body
	# at its old support, then only releases it where the normal giant
	# fits. Compression ends in free space, not while stowed.
	place(a,Vector2(5230,520))
	await frames(3)
	assert(fox.set_parameter("control_source","NONE"))
	var capsule=w.utility_artifacts.capsule
	assert(capsule._capture(fox) and capsule.occupied() and fox.is_squeezed())
	var captured:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w,false),"",true,true))
	assert(w.restore_meadow_profile(captured))
	a=w.actor
	fox=w._fox
	capsule=w.utility_artifacts.capsule
	assert(capsule.occupied() and capsule.body==fox and fox.is_squeezed())
	assert(capsule._release(fox,Vector2(5155,520),0.))
	assert(not capsule.occupied() and not fox.is_squeezed() and is_equal_approx(fox.body_size,size))
	assert(w.restore_meadow_profile(snapshot))
	a=w.actor
	fox=w._fox
	await frames(3)
	# Shrink through the same visible editor; the original body and art
	# return, not a replacement spawned when compression ends.
	place(a,Vector2(5230,520))
	await frames(3)
	assert(fox.set_parameter("control_source","NONE"))
	edit_size(fox,1.)
	await frames(hz*3)
	assert(not fox.is_squeezed() and w._fox_cel.pose!="loaf" and is_equal_approx(fox.body_size,1.))
	assert(fox.entity_id==row.id and w.entities.get_entity(row.id)==fox)
	assert(fox.set_parameter("control_source","PLAYER"))
	w.set_test_input(Vector2.RIGHT)
	await frames(hz)
	w.set_test_input(Vector2.ZERO)
	assert(fox.position.x>start.x+10.)
	# Another living body uses the same compression without the fox art.
	# An authored species-specific loaf can later replace this generic pose.
	place(a,Vector2(5330,520))
	place(fox,Vector2(5570,520))
	await frames(3)
	assert(a.set_parameter("size",2.) and a.is_squeezed())
	assert(a.squeeze_jammed() and is_equal_approx(a.body_height(),48.))
	assert(a.set_parameter("size",1.) and not a.is_squeezed())
	place(a,Vector2(5230,520))
	var turtle:Body=w.entities.get_entity("LEVEL_QA_LOAF_TURTLE")
	assert(is_instance_valid(turtle))
	turtle.set_parameter("behavior_mode","IDLE")
	turtle.set_parameter("ai_enabled",false)
	place(turtle,Vector2(5330,520))
	await frames(3)
	assert(turtle.set_parameter("size",3.) and turtle.is_squeezed())
	await frames(hz)
	var turtle_art=w._visual_for_target(turtle.entity_id)
	assert(turtle_art.pose=="loaf" and turtle_art.texture!=w._fox_cel.LOAF_ART)
	assert(turtle_art.scale.y<turtle_art.scale.x and turtle.squeeze_jammed())
	assert(turtle.set_parameter("size",1.) and not turtle.is_squeezed())
	# A lower ceiling leaves a discontinuity between normal sizes and a
	# very narrow but valid giant-loaf range. The real dial finds it.
	place(a,Vector2(5450,520))
	place(fox,Vector2(5600,520))
	await frames(3)
	assert(fox.set_parameter("control_source","NONE"))
	assert(not fox.can_set_size(1.5) and fox.can_set_size(2.) and not fox.can_set_size(2.2))
	edit_size(fox,1000000.)
	await frames(hz)
	assert(fox.is_squeezed() and fox.body_size>=2. and fox.body_size<2.1 and is_equal_approx(fox.body_height(),32.))
	# A genuine hour of world history and the player's actual Time Button
	# restore the loaf; not a separate effect-only rewind path.
	assert(w.world_clock.set_pace_scale(2.))
	await frames(hz*2)
	var history:RefCounted=w.world_history
	var checkpoint:Dictionary=history.selection(.10)
	assert(not checkpoint.is_empty() and checkpoint.state.world.entities.any(func(r):return r.id==fox.entity_id and r.has("squeeze_height")))
	var stamp:float=checkpoint.stamp
	edit_size(fox,1.)
	assert(not fox.is_squeezed())
	assert(w.hud.activate_tool("time-button"))
	while history.now<stamp+60.25:await physics_frame
	var target:Dictionary=history.selection()
	assert(not target.is_empty() and target.state.world.entities.any(func(r):return r.id==fox.entity_id and r.has("squeeze_height")))
	w.utility_artifacts.time_direction="REWIND"
	for down:bool in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=KEY_Q
		e.physical_keycode=KEY_Q
		e.pressed=down
		root.push_input(e,true)
	await frames(hz)
	assert(current_scene!=host)
	host=current_scene
	w=host.world
	fox=w._fox
	assert(fox.is_squeezed() and fox.squeeze_jammed() and w._fox_cel.pose=="loaf" and is_equal_approx(fox.body_height(),32.))
	var path:String=host.profile_path
	host.queue_free()
	await process_frame
	for file in [path,path+".bak",path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("MEADOWS FOREST LOAF OK ",hz," giant edit, real jam, high-res authored pose, color, profile, history, shrink and universal body")
	quit(0)
