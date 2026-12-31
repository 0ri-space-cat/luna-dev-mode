extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn") # isolated snapshot restore
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var m: Node
var host:Node
var hz:=60

func _initialize()->void:call_deferred("_test")
func frames(n:int)->void:
	for i in ceili(float(n)*hz/60.):await physics_frame
	await process_frame
func mouse(point:Vector2,button:MouseButton,down:bool)->void:
	var e:=InputEventMouseButton.new()
	e.position=host.game_rect().position+point
	e.button_index=button
	e.pressed=down
	root.push_input(e,true)
func key(code:Key,down:bool)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	root.push_input(e,true)
func move(b:Node,p:Vector2)->void:
	b.position=p
	b.location_id=m._entity_location(p)
	b.motion.reset_on_surface(p,0)
	b.velocity=Vector2.ZERO
	b._sync_projection()
func self_point()->Vector2:
	return m._hack_pick_rect(m.actor).get_center()
func hold_self(dt:float)->void:
	var p:=self_point()
	var move:=InputEventMouseMotion.new()
	move.position=host.game_rect().position+p
	root.push_input(move,true)
	key(KEY_E,true)
	for i in ceili(dt*hz):await physics_frame
	await process_frame
	key(KEY_E,false)
func capture(suffix:String)->void:
	var prefix:=OS.get_environment("MEADOWS_SELF_STAMP_CAPTURE")
	if not prefix.is_empty() and DisplayServer.get_name()!="headless":
		for i in 12:await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(prefix+"-"+suffix+".png")==OK)

func _test()->void:
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" or "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://self_stamp_live_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(12);m=host.world
	var service=m.utility_artifacts.module_bank
	var stamp=m.utility_artifacts.reality_stamp
	var lamp=stamp.lamp
	var original:Node=m.actor
	# The real self silhouette selects the stamp even alongside the rift.
	# A missing template is a deliberate no-op, not an accidental head dip.
	assert(m.hud.activate_tool("stamp"))
	move(original,Vector2(610,444));m.cam.position_smoothing_enabled=false
	await frames(6)
	assert(not m.rift.head_dip_candidate().is_empty(),"Use the real overlapping threshold")
	assert(m._interaction_context(self_point())=="SELF_HOLD" and not stamp._can_self_hold(self_point()))
	await hold_self(.28)
	assert(not m.rift.dip_busy() and original.temporary_ability.is_empty())
	# Physical donor to bank and stamp slot. No pre-seeded player ability.
	assert(service.move_instance(m.ENTITY_ID,lamp.entity_id,"MEADOWS_LAMP_GLOW",true))
	assert(stamp.load_template("MEADOWS_LAMP_GLOW"))
	assert(m.hud.activate_tool("stamp"))
	move(original,Vector2(610,444))
	m.cam.position_smoothing_enabled=false
	await frames(6)
	# Ordinary click and early interrupted hold are denied.
	mouse(self_point(),MOUSE_BUTTON_LEFT,true)
	mouse(self_point(),MOUSE_BUTTON_LEFT,false)
	assert(original.temporary_ability.is_empty() and not stamp.apply(original))
	await hold_self(1.0)
	assert(original.temporary_ability.is_empty())
	key(KEY_V,true)
	await frames(4)
	assert(not m.observer.luna_eyes_open)
	await hold_self(3.21)
	assert(original.temporary_ability.is_empty())
	key(KEY_V,false)
	await frames(4)
	assert(m.observer.luna_eyes_open)
	await hold_self(3.45)
	assert(original.temporary_ability=="GLOW" and original.emits_local_light())
	assert(original.record.get_component("ABILITY_SET").is_empty())
	assert(stamp.current().id=="MEADOWS_LAMP_GLOW" and stamp.rows().is_empty())
	assert(not service.accepts(original.entity_id,"GLOW"),"hero's permanent bank path is still forbidden")
	assert(stamp.marks.size()==1 and original.has_meta(&"temporary_status_visual"))
	var remaining:float=stamp.marks[original.entity_id].remaining
	await hold_self(4.0)
	assert(stamp.marks[original.entity_id].remaining < remaining-3.5 and stamp.marks[original.entity_id].remaining > remaining-5.,"elapsed real hold does not renew the mark")
	assert(not stamp.unload_template())
	m.world_clock.set_time_of_day(70)
	await frames(8)
	assert(is_instance_valid(original.get_meta(&"meadow_world_glow")) and original.get_meta(&"meadow_world_glow").enabled)
	var status:Node=original.get_meta(&"temporary_status_visual")
	var art:Sprite2D=m._visual_for_target(original.entity_id)
	var paint:Rect2=stamp._visible_light_bounds(art)
	var projected:Rect2=art.get_global_transform_with_canvas()*paint
	var anchor:Vector2=status.get_global_transform_with_canvas().origin
	assert(status.is_visible_in_tree() and status.states==["GLOW"])
	assert(anchor.y<=projected.position.y-12.0 and absf(anchor.x-projected.get_center().x)<4.0)
	assert(status.contour.is_visible_in_tree() and status.contour.material.get_shader_parameter("spectral_mode"))
	assert(status.contour.get_parent()==art and status.material.light_mode==CanvasItemMaterial.LIGHT_MODE_UNSHADED)
	# Luna's unshaded authored palette uses an explicit ambient uniform.
	# Glow restores source colors in darkness, never adds or clips pigments.
	var glow_ambient:Vector3=art.material.get_shader_parameter("meadow_ambient")
	var night_color:Color=m.daylight.ambient.color
	var base_ambient:=Vector3(night_color.r,night_color.g,night_color.b)
	assert(glow_ambient.x>base_ambient.x+.20 and glow_ambient.y>base_ambient.y+.20)
	assert(glow_ambient.z>base_ambient.z and glow_ambient.x<=1.0 and glow_ambient.y<=1.0 and glow_ambient.z<=1.0)
	assert(glow_ambient.x>=.95 and glow_ambient.y>=.95 and glow_ambient.z>=.95,"strong local emission nearly restores the source palette")
	assert(art.material.shader.resource_path.ends_with("canonical_palette.gdshader"))
	m.world_clock.set_time_of_day(720)
	m.daylight.present()
	assert(art.material.get_shader_parameter("meadow_ambient")==Vector3.ONE,"daylight unchanged by glow")
	m.world_clock.set_time_of_day(70)
	m.daylight.present()
	await capture("glow")
	# The stamp slot and one temporary mark survive a real save/load.
	var profile:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(m)))
	var fresh:Node=Entry.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(profile))
	assert(fresh.actor.temporary_ability=="GLOW" and fresh.actor.emits_local_light())
	assert(fresh.utility_artifacts.reality_stamp.marks.size()==1)
	assert(fresh.actor.record.get_component("ABILITY_SET").is_empty())
	fresh.free()
	m.cam.make_current()
	# Switching or dropping a tool preserves a stamped body, as ordinary stamps do.
	assert(m.hud.activate_tool("wand"))
	await frames(3)
	assert(original.temporary_ability=="GLOW")
	assert(m.hud.activate_tool("stamp"))
	assert(m._place_showcase_tool("stamp",Vector2(650,490),0.0))
	assert(original.temporary_ability=="GLOW")
	stamp.tick(91.0)
	assert(original.temporary_ability.is_empty() and not original.emits_local_light() and stamp.marks.is_empty())
	m.daylight.present()
	var expired_ambient:Vector3=art.material.get_shader_parameter("meadow_ambient")
	assert(expired_ambient.is_equal_approx(base_ambient),"expiration immediately restores ordinary night shading")
	assert(m._pick_showcase_tool("stamp"))
	assert(stamp.unload_template())
	# FLY uses the existing real physics; the test donor is a fixture, not a free gift in gameplay.
	assert(lamp.record.set_component("ABILITY_SET",{"instances":{"TEST_WING":{"ability_id":"FLY","enabled":true,"protected":false}}}))
	assert(service.move_instance(m.ENTITY_ID,lamp.entity_id,"TEST_WING",true))
	assert(stamp.load_template("TEST_WING"))
	assert(m.hud.activate_tool("stamp"))
	move(original,Vector2(610,444))
	await frames(5)
	await hold_self(3.45)
	assert(original.temporary_ability=="FLY" and original.can_fly())
	key(KEY_SPACE,true)
	await frames(55)
	assert(original.motion.elevation>25.0 and not original.motion.grounded,"held space gives real physics flight")
	await capture("fly")
	var air_profile:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(m)))
	var restored_air:Node=Entry.instantiate()
	root.add_child(restored_air)
	assert(restored_air.restore_meadow_profile(air_profile))
	assert(restored_air.actor.temporary_ability=="FLY" and restored_air.actor.can_fly() and restored_air.actor.motion.elevation>25.0)
	assert(not restored_air.actor.thrust_requested,"held input is transient, never serialized")
	restored_air.free()
	m.cam.make_current()
	var high:float=original.motion.elevation
	key(KEY_SPACE,false)
	await frames(50)
	assert(original.motion.elevation<high,"release descends under gravity")
	await frames(60)
	assert(original.motion.grounded)
	key(KEY_SPACE,true)
	await frames(55)
	assert(original.motion.elevation>25.0)
	var pos:Vector2=original.position
	stamp.tick(91.0)
	assert(not original.can_fly() and original.temporary_ability.is_empty() and not original.thrust_requested and original.glide_remaining>0)
	assert(original.position==pos and not original.motion.grounded,"expiry is a physical descent, not a teleport")
	key(KEY_SPACE,false)
	await frames(240)
	assert(original.motion.grounded and original.get_parameter("alive") and stamp.marks.is_empty())
	assert(stamp.unload_template())
	assert(stamp.rows().size()==2 and original.record.get_component("ABILITY_SET").is_empty())
	print("MEADOWS SELF STAMP OK: actual hidden hold, one token, real glow, profile, drop/switch, controlled physics flight, expiry glide and landing")
	host.queue_free()
	await process_frame
	quit(0)
