extends SceneTree
const Meadow=preload("res://meadow.tscn")
const Daylight=preload("res://world/daylight_3d.gd")
var w:Node
var g:Node
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func tap(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;root.push_input(e,true)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;RenderingServer.force_draw();await process_frame;DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func shade(mat:ShaderMaterial)->Vector3:return mat.get_shader_parameter("daylight_ambient")
func phase(minute:float,title:String):
	assert(g.world_clock.set_time_of_day(minute));await frames(3)
	var s:=Daylight.at_minute(g.world_clock.precise_minute_of_day());var c:Color=s.ambient;var v:=Vector3(c.r,c.g,c.b)
	assert(w.daylight.outside_ambient.is_equal_approx(c))
	assert(is_equal_approx(w.daylight.night_mix,s.night) and is_equal_approx(w.daylight.warmth,s.warmth))
	assert(shade(w.girl.rig.get_node("body").material_override).is_equal_approx(v))
	assert(shade(w.lake.meadow.alternative_grade).is_equal_approx(v))
	if is_instance_valid(w.lake.meadow.curtain):
		var m:ShaderMaterial=w.lake.meadow.curtain_grade
		assert(shade(m).is_equal_approx(v) and is_equal_approx(m.get_shader_parameter("daylight_night"),s.night) and is_equal_approx(m.get_shader_parameter("daylight_warmth"),s.warmth))
		assert(m.get_shader_parameter("plate")==w.lake.meadow.curtain_material.albedo_texture)
	for m:ShaderMaterial in w.lake.meadow.falls:assert(is_equal_approx(m.get_shader_parameter("daylight_night"),s.night) and shade(m).is_equal_approx(v))
	await shot(title)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_DAYLIGHT_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;g=w.gameplay
	for b in g.foxes.values():b.apply_changes({"ai_enabled":false})
	await frames(12)
	assert(w.daylight.ambient==Color.WHITE and w.stage.alternative_plate.material_override==w.stage.alternative_material)
	if is_instance_valid(w.stage.curtain):assert(w.stage.curtain.material_override==w.stage.curtain_material)
	assert(shade(w.girl.rig.get_node("body").material_override)==Vector3.ONE)
	await shot("01-day")
	var texture:Texture2D=w.stage.alternative_material.albedo_texture
	var fabric:Variant=w.girl.rig.get_node("body").material_override.get_shader_parameter("fabric_tint")
	var fox:RigidBody3D=g.foxes["MEADOWS_FOX"];var fur:Color=fox.paint_color
	var positions:Dictionary={}
	assert(Daylight.at_minute(0.)==Daylight.at_minute(1440.))
	for row:Array in Daylight.KEYS:
		var t:float=row[0]
		var a:Color=Daylight.at_minute(t-.01).ambient;var b:Color=Daylight.at_minute(t+.01).ambient
		assert(Vector3(a.r,a.g,a.b).distance_to(Vector3(b.r,b.g,b.b))<.004)
	assert(not g.world_clock.set_time_of_day(-1.) and not g.world_clock.set_time_of_day(1440.))
	await phase(360.,"02-dawn")
	await phase(1140.,"03-dusk")
	await phase(1200.,"04-twilight")
	await phase(30.,"05-night")
	assert(w.stage.alternative_plate.material_override==w.stage.alternative_grade and w.stage.alternative_material.albedo_texture==texture)
	assert(w.girl.rig.get_node("body").material_override.get_shader_parameter("fabric_tint")==fabric and fox.paint_color==fur)
	assert(w.daylight.night_mix>.8)
	# Actual art-switch key reveals the original plate with its native
	# animated waterfall sheets, all graded through the same law.
	tap(KEY_F9);await frames(2);assert(not w.stage.adapted_art)
	await shot("06-night-original-waterfalls")
	for i in 3:tap(KEY_F9);await frames(1)
	assert(w.stage.art_variant==3)
	await phase(800.,"07-day-return")
	assert(w.stage.alternative_plate.material_override==w.stage.alternative_material)
	# WorldClock advances across midnight and morning under real physics.
	assert(g.world_clock.set_time_of_day(1439.8));await frames(hz/2)
	assert(g.world_clock.precise_minute_of_day()<2. and w.daylight.night_mix>.8)
	assert(g.world_clock.set_time_of_day(539.5));await frames(hz)
	assert(w.daylight.ambient==Color.WHITE and w.daylight.warmth==0.)
	# Actual gate interaction enters existing luminous cave. Its unshaded
	# authored plate never changes with outdoor time, only physical bodies
	# receive canonical cool cave ambient. Clock continues in both regions.
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/3);tap(KEY_E);await frames(hz/3);assert(w.lake.inside)
	var cave_art:Texture2D=w.lake.cave.paint.get_shader_parameter("plate")
	var cave_color:=Daylight.CAVE_AMBIENT;var cave_v:=Vector3(cave_color.r,cave_color.g,cave_color.b)
	assert(g.world_clock.set_time_of_day(800.));await frames(5)
	assert(w.daylight.ambient==cave_color and shade(w.girl.rig.get_node("body").material_override)==cave_v)
	await shot("08-lake-day-clock")
	assert(g.world_clock.set_time_of_day(30.));await frames(5)
	assert(w.lake.cave.paint.get_shader_parameter("plate")==cave_art and w.daylight.ambient==cave_color and shade(w.girl.rig.get_node("body").material_override)==cave_v)
	await shot("09-lake-night-clock")
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/3);tap(KEY_E);await frames(hz/3);assert(not w.lake.inside and w.daylight.night_mix>.8)
	await shot("10-meadow-night-return")
	print("PASS real continuous F6 daylight, original day asset identity, same palette on actual characters, waterfall grade, clock rollover, real lake gate and fixed luminous cave ",hz)
	quit()
